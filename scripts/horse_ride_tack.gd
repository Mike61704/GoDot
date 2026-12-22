extends RefCounted
## The authored horse faces +X, with its back .36 above the Body pivot.
const HIDE := Color('703d24')
const EDGE := Color('391e19')
const BRASS := Color('d9a356')
const CORD := Color('eac486')

static func _block(parent:Node3D,at:Vector3,size:Vector3,tint:Color) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=size
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=tint
	mesh.material=mat
	part.mesh=mesh
	part.set_meta('exclude_from_body_bounds',true)
	parent.add_child(part)
	part.position=at
	return part

static func halter(horse:Node3D) -> Node3D:
	var neck:=horse.get_node('Body/Neck')
	var loop:=neck.get_node_or_null('Halter') as Node3D
	if loop: return loop
	loop=Node3D.new()
	loop.name='Halter'
	neck.add_child(loop)
	loop.position=Vector3(.11,.22,0)
	loop.rotation.z=-.5
	for side in [-1,1]:
		_block(loop,Vector3(.215*side,0,0),Vector3(.04,.045,.54),CORD)
		_block(loop,Vector3(0,0,.26*side),Vector3(.44,.045,.04),CORD)
		_block(loop,Vector3(0,0,.28*side),Vector3(.075,.07,.04),BRASS)
	return loop

static func saddle(horse:Node3D) -> void:
	if horse.has_node('Body/Saddle'): return
	var pad:=Node3D.new()
	pad.name='Saddle'
	horse.get_node('Body').add_child(pad)
	_block(pad,Vector3(0,.36,0),Vector3(.85,.07,.72),Color('315251'))
	_block(pad,Vector3(0,.42,0),Vector3(.65,.09,.53),HIDE)
	for side in [-1,1]:
		_block(pad,Vector3(side*.29,.48,0),Vector3(.1,.105,.5),EDGE)
		_block(pad,Vector3(0,.17,side*.34),Vector3(.85,.34,.046),Color('315251'))
		_block(pad,Vector3(0,.02,side*.34),Vector3(.86,.045,.055),BRASS)
		_block(pad,Vector3(0,.245,side*.37),Vector3(.56,.27,.05),HIDE)
		_block(pad,Vector3(.08,.115,side*.4),Vector3(.08,.56,.04),EDGE)
		_block(pad,Vector3(.08,.21,side*.425),Vector3(.095,.06,.02),BRASS)
		_block(pad,Vector3(.08,-.165,side*.405),Vector3(.2,.04,.115),BRASS)

static func lead(parent:Node3D) -> Node3D:
	var rope:=Node3D.new()
	parent.add_child(rope)
	for i in 10: _block(rope,Vector3.ZERO,Vector3(.032,.032,1),CORD if i%2 else BRASS)
	return rope

static func stretch(rope:Node3D,start:Vector3,end:Vector3) -> void:
	var prev:=start
	for i in 10:
		var t:=(i+1)*.1
		var next:=start.lerp(end,t)-Vector3.UP*sin(t*PI)*.18
		var part:Node3D=rope.get_child(i)
		part.global_position=(prev+next)*.5
		var diff:=next-prev
		if diff.length()>.001:
			part.look_at(next,Vector3.RIGHT if absf(diff.normalized().y)>.98 else Vector3.UP)
		part.scale.z=diff.length()+.012
		prev=next

static func _stripe(parent:Control,x:float,width:float,tint:Color) -> ColorRect:
	var band:=ColorRect.new()
	parent.add_child(band)
	band.mouse_filter=Control.MOUSE_FILTER_IGNORE
	band.position=Vector2(x,3)
	band.size=Vector2(width,12)
	band.color=tint
	return band

static func meter(parent:Node) -> ColorRect:
	var bar:=ColorRect.new()
	parent.add_child(bar)
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.color=EDGE
	bar.set_anchors_preset(Control.PRESET_CENTER)
	bar.position=bar.get_viewport_rect().size*.5-Vector2(104,64)
	bar.size=Vector2(208,18)
	_stripe(bar,4,200,Color('91653d'))
	_stripe(bar,52,104,Color('27834a'))
	_stripe(bar,4,5,Color.WHITE)
	return bar
