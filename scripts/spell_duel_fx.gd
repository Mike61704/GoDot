extends RefCounted

static func _shard(parent:Node3D, color:Color, size:Vector3, at:Vector3) -> MeshInstance3D:
	var gem := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	box.material = mat
	gem.mesh = box
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(gem)
	gem.position = at
	return gem

static func charge(sim, color:Color, kind:String, fan:bool) -> Node3D:
	var ring := Node3D.new()
	sim.add_child(ring)
	var count := 8 if kind == "necromancer" else (3 if kind == "witch" else 6)
	for i in count:
		var angle := TAU * i / count
		var shard := _shard(ring, color, Vector3(.065,.155,.065), Vector3.UP.rotated(Vector3.BACK, angle) * .39)
		shard.rotation.z = angle
		_shard(shard, color.lightened(.75), Vector3.ONE * .048, Vector3.UP * .112)
	_shard(ring, color.lightened(.65), Vector3.ONE * .135, Vector3.ZERO).rotation.z = PI / 4
	if fan:
		for side in [-1, 1]:
			_shard(ring, Color("ffae37"), Vector3.ONE * .13, Vector3.RIGHT * side * .62).rotation.z = PI / 4
	return ring

static func focus(ring:Node3D, origin:Vector3, dir:Vector3, progress:float) -> void:
	ring.position = origin + dir * .48
	ring.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < .99 else Vector3.RIGHT).rotated(dir, progress * TAU)
	ring.scale = Vector3.ONE * (.45 + .7 * smoothstep(0, .8, progress) - .68 * smoothstep(.8, 1, progress))

static func bolt(sim, color:Color, origin:Vector3, dir:Vector3) -> Node3D:
	var missile := Node3D.new()
	sim.add_child(missile)
	missile.position = origin
	missile.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < .99 else Vector3.RIGHT)
	for i in 5:
		var size := .27 - i * .05
		var tint := color if i == 0 else color.darkened(i * .1)
		_shard(missile, tint, Vector3(size,size,.21), Vector3.BACK * i * .26).rotation.z = i * .45 + PI / 4
	_shard(missile, color.lightened(.8), Vector3.ONE * .14, Vector3.FORWARD * .105).rotation.z = PI / 4
	return missile

static func burst(sim, point:Vector3, color:Color) -> void:
	var sparks := Node3D.new()
	sim.add_child(sparks)
	sparks.position = point
	var tween := sparks.create_tween().set_parallel()
	for i in 8:
		var dir := Vector3(cos(i * 2.4), i * .25 - .6, sin(i * 2.4))
		var mote := _shard(sparks, color.lightened(.35), Vector3.ONE * .09, Vector3.ZERO)
		tween.tween_property(mote, "position", dir * .52, .22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(mote, "scale", Vector3.ONE * .01, .22)
	tween.chain().tween_callback(sparks.queue_free)
