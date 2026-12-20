extends RefCounted

const Mechanism = preload("res://scripts/build_mechanisms.gd")
const Audio = preload("res://scripts/play_audio.gd")
const Packs = preload("res://scripts/trail_packs.gd")
const Homes = preload("res://scripts/village_homes.gd")
const REACH := 1.05

# One attacker per leaf; a crowd cannot collapse the warning into a single frame.
# Never put windups or partial damage in living.json.
var assaults := {}

func press(live, a:Dictionary, player:Vector3) -> bool:
	var decor = live.decor
	if live.world._inventory.is_creative() or (decor.pieces.is_empty() and live.homes.is_empty()): return false
	var start:Vector3 = a.node.position + Vector3.UP
	var end := player + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(start,start.move_toward(end,REACH))
	ray.exclude = [live.world.player.get_rid()]
	var hit:Dictionary = live.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty(): return false
	var leaf := hit.collider.get_parent() as MeshInstance3D
	if not leaf or leaf.is_queued_for_deletion(): return false
	var key = null
	var door := {}
	var id := 500
	if leaf.get_parent()==decor:
		key = decor.pieces.find_key(leaf)
		var data:Array = decor.records.get(key,[])
		if data.is_empty() or int(data[0]) not in [500,501]: return false
		if leaf.has_meta("moving") or Mechanism._open(data): return false
		id = int(data[0])
	elif leaf.get_parent() is Homes:
		for entry in leaf.get_parent().doors:
			if entry.node==leaf: door = entry
		if door.is_empty() or door.open or door.manual or door.timer>0: return false
		if not is_equal_approx(leaf.rotation.y,door.yaw): return false
	else: return false
	var center:Vector3 = leaf.global_transform * leaf.mesh.get_aabb().get_center()
	var normal := leaf.global_basis.z
	if normal.dot(start-center)*normal.dot(end-center)>=0: return false
	# Ignore only the struck body. A second panel, wall or furnishing screens the player.
	ray.to = end
	ray.exclude = [live.world.player.get_rid(),hit.rid]
	if not live.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return false
	var steps := ceili(start.distance_to(end)*10)
	for i in range(1,steps+1):
		var c := Vector3i(start.lerp(end,float(i)/steps).floor())
		if Blocks.is_solid(live.world.get_block_world(c.x,c.y,c.z)): return false
	if not assaults.has(leaf):
		assaults[leaf] = {"owner":a.node,"hits":0,"ready":live.clock+.65}
	var siege:Dictionary = assaults[leaf]
	if siege.owner!=a.node: return true
	siege.seen = live.clock
	a.goal = center
	a.erase("waypoints")
	if live.clock < maxf(a.attack,siege.ready) or not live.contact(a,"door"): return true
	a.attack = live.clock+1.45
	siege.hits += 1
	if siege.hits < (9 if id==501 else 5):
		_crack(leaf,siege.hits,id==501)
		Audio.emit(live.field,"combat.plate" if id==501 else "mining.log_hit",center)
		return true
	assaults.erase(leaf)
	if not door.is_empty():
		# Generated homes must retain their indexed doors for residents. Force the
		# latch instead of dropping a renewable item every time the village streams.
		door.manual = true
		leaf.get_node("Cracks").free()
		Audio.emit(live.field,"village.door",center)
		return true
	decor.pieces.erase(key)
	decor.records.erase(key)
	decor.supports_by_key.erase(key)
	leaf.queue_free()
	Packs.leave(live.world._inventory,center-Vector3.UP,{id:1})
	live.save()
	Audio.emit(live.field,"mining.stone_break" if id==501 else "mining.log_break",center)
	return true

func finish_tick(live) -> void:
	for leaf in assaults.keys():
		if assaults[leaf].seen==live.clock: continue
		assaults.erase(leaf)
		if is_instance_valid(leaf):
			var marks = leaf.get_node_or_null("Cracks")
			if marks: marks.free()

# Both models have plank faces at +/- .045, with bands and handles standing proud.
# Draw a splintered edge and a dark core on each face, in one mesh per assault.
const SPLITS = [
	[Vector2(.5,1),Vector2(.41,1.13),Vector2(.44,1.17),Vector2(.32,1.34)],
	[Vector2(.5,1),Vector2(.59,.86),Vector2(.55,.81),Vector2(.66,.59)],
	[Vector2(.41,1.13),Vector2(.27,1.09),Vector2(.23,1.15),Vector2(.11,1.14)],
	[Vector2(.5,1),Vector2(.61,1.15),Vector2(.66,1.14),Vector2(.86,1.36)],
	[Vector2(.32,1.34),Vector2(.35,1.47),Vector2(.25,1.55),Vector2(.29,1.85)],
	[Vector2(.55,.81),Vector2(.38,.7),Vector2(.39,.63),Vector2(.15,.48)],
	[Vector2(.66,.59),Vector2(.62,.47),Vector2(.71,.32),Vector2(.66,.12)],
	[Vector2(.61,1.15),Vector2(.59,1.34),Vector2(.69,1.54),Vector2(.65,1.78)]
]

func _crack(leaf:MeshInstance3D, hits:int, iron:bool) -> void:
	var marks := leaf.get_node_or_null("Cracks") as MeshInstance3D
	if not marks:
		marks = MeshInstance3D.new()
		marks.name = "Cracks"
		marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		marks.material_override = mat
		leaf.add_child(marks)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		st.set_normal(Vector3.BACK*side)
		for core in [false,true]:
			var z:float = side*(.052 if core else .049)
			st.set_color(Color(.012,.008,.005) if core else Color(.72,.53,.31))
			for i in hits*(1 if iron else 2):
				var path:Array = SPLITS[i]
				for j in range(1,path.size()):
					var u:Vector2 = path[j-1]
					var v:Vector2 = path[j]
					var w := (v-u).orthogonal().normalized()*(.014 if core else .021)
					var tip := w if j<path.size()-1 else Vector2.ZERO
					for point in [u-w,u+w,v+tip,u-w,v+tip,v-tip]:
						st.add_vertex(Vector3(point.x,point.y,z))
	marks.mesh = st.commit()
