extends RefCounted

const Homes = preload("res://scripts/village_homes.gd")
const Audio = preload("res://scripts/play_audio.gd")
const IDS = [500,501,513,515,593,594,595]

static func _open(data:Array) -> bool:
	return data.size()>5 and bool(data[5])

# Always rebuild from the authored pivot, never from the last animation frame.
static func _pose(data:Array, fraction:float) -> Transform3D:
	var base := Transform3D(Basis(Vector3.UP,data[4]),Vector3(data[1],data[2],data[3]))
	var angle := fraction*PI*.5
	match int(data[0]):
		500,501:
			# Keep the moving leaf inside a one-cell jamb. Rotating about
			# x=0 pushes the rear half of its thickness through the wall.
			var bounds := preload('res://scripts/frontier_assets.gd').model(int(data[0])).get_aabb()
			var pivot := Vector3(bounds.position.x + bounds.size.z*.5,0,bounds.get_center().z)
			var swing := Transform3D(Basis(Vector3.UP,angle),pivot).translated_local(-pivot)
			# A floating hinge keeps the handles' bounding box centered
			# during the first few degrees when it exceeds jamb width.
			var span := swing*bounds
			swing.origin.x += bounds.position.x-span.position.x + minf(0,bounds.size.x-span.size.x)*.5
			return base*swing
		593: return base.translated_local(Vector3.UP*2.65*fraction)
		515,594:
			# Pivot above the fittings so a raised span clears its supporting wall.
			var hinge := Vector3(0,.469,-1.5) if int(data[0])==594 else Vector3(0,.099,0)
			return base.translated_local(hinge).rotated_local(Vector3.RIGHT,-angle).translated_local(-hinge)
		595:
			var jamb := Vector3.LEFT*1.125
			return base.translated_local(jamb).rotated_local(Vector3.UP,angle).translated_local(-jamb)
	return base.rotated_local(Vector3.UP,angle)

static func mount(item:MeshInstance3D,data:Array) -> void:
	var box := item.mesh.get_aabb()
	# Walk on the planks, not on the raised iron fittings.
	if int(data[0])==594: Homes.collider(item,Vector3(0,.125,0),Vector3(2.25,.25,3))
	elif int(data[0])==515: Homes.collider(item,Vector3(0,0,.5),Vector3(1,.094,1))
	# Collide with the panel, not the protruding handles, for centered passage.
	elif int(data[0]) in [500,501]: Homes.collider(item,box.get_center(),Vector3(box.size.x*.98,box.size.y*.98,.09))
	else: Homes.collider(item,box.get_center(),box.size*.98)
	item.transform = _pose(data,float(_open(data)))

static func _blocked(live,item:MeshInstance3D,data:Array) -> bool:
	var box := item.mesh.get_aabb()
	var feet:Vector3 = live.world.player.global_position-Vector3.UP*.84
	var player := AABB(feet-Vector3(.34,0,.34),Vector3(.68,1.8,.68))
	# A crowd cannot lock the player in. Only reject a final pose that
	# would embed the player in the leaf; gates and bridges still sweep.
	if int(data[0]) in [500,501,595]:
		var size:=box.size*.98
		if int(data[0])!=595: size.z=.09
		var panel:=AABB(box.get_center()-size*.5,size)
		return (_pose(data,float(not _open(data)))*panel).intersects(player)
	var probe:=PhysicsShapeQueryParameters3D.new()
	probe.shape=BoxShape3D.new()
	probe.shape.size=box.size*.95
	var ignore:Array[RID]=[]
	for body in item.find_children('*','StaticBody3D',true,false): ignore.append(body.get_rid())
	probe.exclude=ignore
	for step in range(11):
		var pose:=_pose(data,step*.1)
		var sweep:=pose*box
		probe.transform=pose.translated_local(box.get_center())
		if not item.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty(): return true
		if sweep.intersects(player): return true
		for actor in live.actors.values():
			if sweep.grow(.32).has_point(actor.node.position+Vector3.UP*.7): return true
	return false

static func hint(live,key:String,use:bool) -> String:
	var data:Array = live.decor.records.get(key,[])
	if data.is_empty() or int(data[0]) not in IDS: return ""
	var item:MeshInstance3D = live.decor.pieces.get(key)
	if not is_instance_valid(item): return ""
	var bind := OS.get_keycode_string(Bindings.key("interact"))
	var title := Items.item_name(int(data[0]))
	var opened := _open(data)
	if item.has_meta("moving"): return title+" moving"
	if use and not Input.is_key_pressed(KEY_SHIFT):
		if _blocked(live,item,data):
			var warning := title+" blocked - clear the swing path"
			if live.has_method('say'): live.say(warning)
			return warning
		opened = not opened
		if data.size()==5: data.append(opened)
		else: data[5] = opened
		item.set_meta("moving",true)
		var duration := .76 if int(data[0]) in [593,594,595] else .32
		var motion := item.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
		motion.tween_method(func(t:float): item.transform = _pose(data,t),float(not opened),float(opened),duration)
		motion.tween_callback(item.remove_meta.bind("moving"))
		Audio.emit(item,"village.door" if opened else "village.door_close",item.global_position,.5)
		live.save()
	var verb := "Close " if opened else "Open "
	if int(data[0]) in [593,594]: verb = "Lower " if opened else "Raise "
	return bind+"   "+verb+title+"   Shift+"+bind+"   Pick up"

static func climb(live) -> void:
	var player:CharacterBody3D=live.world.player
	for key in live.decor.pieces:
		if int(live.decor.records[key][0])!=514: continue
		var box:AABB=live.decor.box_for(live.decor.records[key])
		if box.grow(.52).has_point(player.global_position-Vector3.UP*.46):
			player.velocity.y=3.8
			return