extends RefCounted
# Keep dropped goods in the same save transaction as their owner's slots.
static func leave(inv:PlayerInventory,at:Vector3,items:Dictionary,recovery:=false) -> void:
	var goods:={}
	for key in items:
		if int(items[key])>0: goods[str(key)]=int(items[key])
	if goods.is_empty(): return
	inv.packs.append({'x':at.x,'y':at.y,'z':at.z,'goods':goods,'recovery':recovery})
	inv.mark_dirty()

static func defeat(inv:PlayerInventory,at:Vector3) -> void:
	if inv.is_creative(): return
	var lost:={'gold':floori(inv.gold*.5)}
	inv.gold-=lost.gold
	# Leave equipped gear and weapons alone. Risk one stack of supplies, not the whole bag.
	for slot in inv.snapshot_slots():
		if slot.is_empty() or inv.gear_slot(slot.id)!='': continue
		if inv.remove(slot.id,slot.count):
			lost[str(slot.id)]=slot.count
			break
	leave(inv,at,lost,true)

static func at(pack:Dictionary) -> Vector3:
	return Vector3(pack.x,pack.y,pack.z)

static func take(inv:PlayerInventory,index:int) -> String:
	var goods:Dictionary=inv.packs[index].goods
	var taken:=PackedStringArray()
	for key in goods.keys():
		var n:=int(goods[key])
		if key=='gold':
			inv.gold+=n
			taken.append('%d gold'%n)
		else:
			n=inv.add(int(key),n)
			if n<=0: continue
			taken.append('%d × %s'%[n,PlayerInventory.item_name(int(key))])
		goods[key]-=n
		if goods[key]<=0: goods.erase(key)
	if goods.is_empty(): inv.packs.remove_at(index)
	if not taken.is_empty(): inv.mark_dirty()
	return ', '.join(taken)

static func marker(pack:Dictionary) -> Node3D:
	var anchor:=Node3D.new()
	anchor.position=at(pack)
	var mesh:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=Vector3(.42,.29,.32)
	mesh.mesh=box
	mesh.position.y=.17
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color('965528')
	mesh.material_override=mat
	anchor.add_child(mesh)
	for x in [-.12,.12]:
		var strap:=MeshInstance3D.new()
		var band:=BoxMesh.new()
		band.size=Vector3(.048,.30,.33)
		strap.mesh=band
		strap.position=Vector3(x,.17,0)
		var leather:=StandardMaterial3D.new()
		leather.albedo_color=Color('e3b260')
		strap.material_override=leather
		anchor.add_child(strap)
	var text:=Label3D.new()
	text.text='Your pack' if pack.recovery else 'Spoils'
	text.position.y=.62
	text.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	text.modulate=Color('ffe294')
	text.font_size=34
	anchor.add_child(text)
	return anchor
