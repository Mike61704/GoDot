extends Node3D
## A camera-space grip; the actual equipped item remains untouched.
const Grip = preload('res://scripts/grip_mesh.gd')
const ICE := Color('5beaff')
const EDGE := Color('dbfff9')
const STEEL := Color('2968b7')
const INK := Color('212055')
const GOLD := Color('ffcc71')
const VIOLET := Color('a873ff')
var camera:Camera3D
var arm:Node3D
var hand := Node3D.new()
var sleeve:MeshInstance3D
var trail:MeshInstance3D
var strings:Array[MeshInstance3D] = []
var nock:MeshInstance3D

# Bake the inlays, facets and runes into one draw per moving piece.
class Forge:
	var st := SurfaceTool.new()
	var cube := BoxMesh.new().get_mesh_arrays()
	func _init(): st.begin(Mesh.PRIMITIVE_TRIANGLES)
	func block(at:Vector3, size:Vector3, color:Color, roll:=0.0):
		var turn := Basis(Vector3.BACK,roll)
		for i in cube[Mesh.ARRAY_INDEX]:
			var n:Vector3 = turn*cube[Mesh.ARRAY_NORMAL][i]
			var shade := .78+.38*n.dot(Vector3(-.35,.68,.64))
			st.set_color(Color(color.srgb_to_linear()*shade,color.a))
			st.add_vertex(at+turn*(cube[Mesh.ARRAY_VERTEX][i]*size))
	func beam(a:Vector3,b:Vector3,width:float,depth:float,color:Color):
		var d := b-a
		block((a+b)*.5,Vector3(width,d.length()+.004,depth),color,atan2(-d.x,d.y))
	func finish(parent:Node3D, alpha:=false) -> MeshInstance3D:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		if alpha: mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		st.set_material(mat)
		st.index()
		var body := MeshInstance3D.new()
		body.mesh = st.commit()
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(body)
		return body

func equip(cam:Camera3D,bow:bool):
	camera = cam
	arm = camera.get_node_or_null('ArmView')
	if arm and arm.visible:
		arm.hide()
		tree_exiting.connect(_restore)
	else: arm = null
	var grip := Grip.new()
	add_child(hand)
	hand.add_child(grip.glove())
	sleeve = grip.sleeve()
	add_child(sleeve)
	if bow: _bow()
	else: _blade()
	pose(0)

func _restore():
	if is_instance_valid(arm): arm.show()
	arm = null

func dismiss():
	_restore()
	hide()
	queue_free()

# Persistent screen-edge armour, not a brief toast. The bright scales pulse
# on a mitigated hit; the number and timer stay legible with sound off.
class Ward extends Control:
	var resistance:int
	var seconds := 15
	var flash := 0.0
	func _init(percent:int):
		resistance = percent
		mouse_filter = MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	func update_time(left:float):
		if ceili(left)!=seconds:
			seconds = ceili(left)
			queue_redraw()
	func pulse():
		flash = 1
		queue_redraw()
	func _process(dt:float):
		if flash>0:
			flash = maxf(0,flash-dt*3)
			queue_redraw()
	func _draw():
		var s := clampf(size.y/720,.8,1.35)
		var at := Vector2(12,size.y*.39)
		draw_set_transform(at,0,Vector2.ONE*s)
		var glow := ICE.lerp(EDGE,flash)
		var crest := PackedVector2Array([Vector2(0,-15),Vector2(16,-21),Vector2(32,-15),Vector2(32,6),Vector2(16,21),Vector2(0,6),Vector2(0,-15)])
		draw_rect(Rect2(19,-15,88,30),Color('14122de5'))
		draw_colored_polygon(crest,INK.lerp(STEEL,flash))
		draw_polyline(crest,glow,2)
		for i in 3:
			var y := 7*i-11
			draw_polyline(PackedVector2Array([Vector2(5,y),Vector2(16,y+8),Vector2(27,y)]),GOLD if i==0 else glow,3)
		draw_string(ThemeDB.fallback_font,Vector2(39,5),'%d%%  %ds'%[resistance,seconds],HORIZONTAL_ALIGNMENT_LEFT,-1,14,EDGE)
		if flash>0:
			for side in [-1,1]:
				for i in 7:
					var pos := Vector2(0 if side<0 else size.x,size.y*.5+s*(i-3)*41)
					pos.x -= s*(16+side*(24+(1-flash)*52))
					if side<0 and absf(pos.y-at.y)<40*s: continue
					draw_set_transform(pos,0,Vector2.ONE*s)
					draw_colored_polygon(crest,Color(STEEL,flash*.32))
					draw_polyline(crest,Color(ICE,flash*.8),2)

func _blade():
	var f := Forge.new()
	f.block(Vector3.ZERO,Vector3(.038,.26,.038),INK)
	for i in 10: f.block(Vector3(0,-.106+i*.023,0),Vector3(.041,.006,.041),VIOLET,.14)
	f.block(Vector3(0,-.139,0),Vector3(.065,.065,.054),GOLD,PI/4)
	f.block(Vector3(0,-.139,.03),Vector3(.042,.042,.014),ICE,PI/4)
	# Stepped point, twin cutting edges, recessed fuller.
	for i in 5:
		var h := .49 if i==0 else .033
		var y := .37 if i==0 else .598+i*.033
		var width := .101-.02*i
		f.block(Vector3(0,y,0),Vector3(width,h,.026),EDGE)
		f.block(Vector3(0,y,0),Vector3(width*.78,h,.034),ICE)
		f.block(Vector3(0,y,0),Vector3(width*.47,h,.039),STEEL)
	for i in 5:
		var y := .262+i*.073
		f.block(Vector3(0,y,.022),Vector3(.019,.019,.006),EDGE,PI/4)
		f.block(Vector3(0,y+.021,.022),Vector3(.005,.026,.006),ICE)
	for side in [-1,1]:
		for i in 3:
			var p := Vector3(side*(.052+i*.047),.113+i*i*.011,0)
			f.block(p,Vector3(.069,.052-i*.009,.055),INK,side*i*.24)
			f.block(p+Vector3.BACK*.03,Vector3(.064,.015,.01),GOLD,side*i*.24)
		f.block(Vector3(side*.173,.191,0),Vector3(.032,.065,.033),ICE,-side*.54)
	f.block(Vector3(0,.134,0),Vector3(.114,.114,.074),GOLD,PI/4)
	f.block(Vector3(0,.134,.039),Vector3(.091,.091,.016),INK,PI/4)
	f.block(Vector3(0,.134,.05),Vector3(.046,.069,.017),VIOLET,PI/4)
	f.block(Vector3(0,.134,.061),Vector3(.028,.028,.01),EDGE,PI/4)
	f.finish(hand)
	var mist := Forge.new()
	for i in 15:
		var angle := -.083*(i+1)
		var center := Vector3.UP.rotated(Vector3.BACK,angle)*.49
		mist.block(center,Vector3(.062,.44-i*.019,.004),Color(ICE,.32-i*.02),angle)
		mist.block(center*1.47,Vector3(.065,.015,.008),Color(EDGE,.87-i*.054),angle)
		mist.block(center*1.33,Vector3(.062,.027,.008),Color(VIOLET,.65-i*.04),angle)
		mist.block(center*(1.52+.08*sin(i*3.6)),Vector3.ONE*.017,Color(ICE,.94-i*.05),angle)
	trail = mist.finish(hand,true)

func _bow():
	# Double recurves with gold bindings and feathered, luminous tips.
	var f := Forge.new()
	f.block(Vector3.ZERO,Vector3(.047,.235,.044),INK)
	for i in 9: f.block(Vector3(0,-.095+.023*i,0),Vector3(.05,.008,.046),VIOLET,.17)
	for side in [-1,1]:
		var prev := Vector3(0,side*.1,0)
		for p in [Vector2(.04,.16),Vector2(.078,.24),Vector2(.06,.31),Vector2(-.045,.422),Vector2(-.055,.47)]:
			var tip := Vector3(p.x,p.y*side,0)
			var w:float = .082-p.y*.12
			f.beam(prev,tip,w,.049,STEEL)
			f.beam(prev+Vector3.LEFT*w*.45,tip+Vector3.LEFT*w*.45,.013,.052,ICE)
			f.beam(prev,tip,w*.4,.054,INK)
			f.block(tip,Vector3(w+.009,.012,.059),GOLD,side*.23)
			prev = tip
		for i in 3:
			var p := Vector3(.078-i*.026,side*(.27+i*.04),0)
			f.beam(p,p+Vector3(.085,side*(.064+i*.02),0),.022,.021,ICE if i==1 else VIOLET)
		f.block(Vector3(.05,side*.17,0),Vector3(.081,.081,.063),GOLD,PI/4)
		f.block(Vector3(.05,side*.17,0),Vector3(.06,.06,.07),INK,PI/4)
		f.block(Vector3(.05,side*.17,0),Vector3(.035,.035,.079),EDGE,PI/4)
		var silk := Forge.new()
		silk.block(Vector3.ZERO,Vector3(.005,.005,1),EDGE)
		strings.append(silk.finish(hand))
	f.finish(hand)
	var shaft := Forge.new()
	shaft.block(Vector3.ZERO,Vector3(.012,.012,1),ICE)
	for i in 4:
		shaft.block(Vector3(0,0,-.49+i*.02),Vector3(.015+i*.009,.015+i*.009,.023),EDGE,PI/4)
		shaft.block(Vector3(0,0,.39+i*.024),Vector3(.028+i*.007,.008,.028),VIOLET,.7)
	nock = shaft.finish(hand)

func _draw(age:float):
	var release := smoothstep(.12,.16,age)
	var pull := (.16+.095*smoothstep(0,.12,age))*(1-release)
	hand.position = Vector3(.18,-.066-.47*smoothstep(.30,.46,age),-.84+.025*release)
	hand.rotation_degrees = Vector3(0,28,-11+7*release)
	var tail := Vector3(.018-.073*release,.075,pull)
	for i in 2:
		var tip := Vector3(-.055,(-1 if i==0 else 1)*.47,0)
		var string := strings[i]
		string.transform = Transform3D(Basis.looking_at(tip-tail,Vector3.RIGHT),tip.lerp(tail,.5))
		string.scale.z = tip.distance_to(tail)
	nock.visible = age<.125
	var head := Vector3(.03,.095,-.365)
	nock.transform = Transform3D(Basis.looking_at(head-tail),head.lerp(tail,.5))
	nock.scale.z = head.distance_to(tail)

static func sigil(live,spot:Vector3) -> Node3D:
	var f := Forge.new()
	for i in 24:
		var a := TAU*i/24
		var radial := Vector3.UP.rotated(Vector3.BACK,a)
		f.block(radial*.45,Vector3(.119,.028,.018),VIOLET,a)
		f.block(radial*.39,Vector3(.089,.012,.018),EDGE,a)
		if i%3==0:
			f.block(radial*.29,Vector3(.103,.103,.02),ICE,a+PI/4)
			f.block(radial*.29,Vector3(.057,.057,.024),INK,a+PI/4)
			f.block(radial*.424,Vector3(.029,.133,.032),GOLD,a)
	for i in 4:
		var a := TAU*i/4
		f.block(Vector3.UP.rotated(Vector3.BACK,a)*.118,Vector3(.188,.025,.019),ICE,a)
	f.block(Vector3.ZERO,Vector3(.117,.117,.024),EDGE,PI/4)
	var root := Node3D.new()
	root.name = 'RuneTrap'
	live.add_child(root)
	root.global_position = spot
	f.finish(root).rotation.x = -PI/2
	return root

static func erupt(live,spot:Vector3):
	var f := Forge.new()
	for i in 16:
		var a := TAU*i/16
		var ray := Vector3(cos(a),0,sin(a))
		var height := 1.1 if i%2 else .64
		f.block(ray*.67+Vector3.UP*height*.5,Vector3(.081,height,.081),Color(VIOLET,.68),.15*ray.x)
		f.block(ray*.67+Vector3.UP*height,Vector3(.095,.095,.095),EDGE,PI/4)
		f.block(ray*.9+Vector3.UP*.13,Vector3(.055,.19,.055),ICE,PI/4)
	var light := f.finish(live,true)
	light.global_position = spot
	var rise := light.create_tween().set_parallel()
	rise.tween_property(light,'scale',Vector3(1.7,1.36,1.7),.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rise.tween_property(light,'transparency',1.0,.22).set_delay(.05)
	rise.chain().tween_callback(light.queue_free)

static func missile(live,eye:Vector3,aim:Vector3) -> Node3D:
	var f := Forge.new()
	f.block(Vector3(0,0,.42),Vector3(.033,.033,.84),EDGE)
	for i in 4:
		f.block(Vector3(0,0,.023+i*.044),Vector3(.05+.047*i,.05+.047*i,.046),ICE,PI/4)
		f.block(Vector3(0,0,.64+i*.05),Vector3(.14,.026,.052),VIOLET,i*PI/2)
	var bolt := f.finish(live)
	bolt.name = 'SpiritArrow'
	bolt.visible = false
	bolt.global_transform = Transform3D(Basis.looking_at(aim,Vector3.UP if absf(aim.y)<.99 else Vector3.RIGHT),eye)
	var wake := Forge.new()
	for i in 14:
		var a := i*.48
		var r := .045+.006*i
		var p := Vector3(cos(a)*r,sin(a)*r,.38+i*.15)
		wake.block(p,Vector3(.045,.045,.19),Color(ICE,.92-i*.06),a)
		wake.block(Vector3(-p.x,-p.y,p.z),Vector3(.04,.04,.17),Color(VIOLET,.92-i*.06),a)
	wake.finish(bolt,true)
	return bolt

func pose(age:float):
	global_transform = camera.global_transform
	var aspect := camera.get_viewport().get_visible_rect().size.aspect()
	scale = Vector3.ONE*.27
	var arc := smoothstep(.065,.24,age)
	var fade := smoothstep(.31,.46,age)
	if nock: _draw(age)
	else:
		hand.position = Vector3(.29,-.185,-.57).lerp(Vector3(-.085,-.21,-.64),arc)
		hand.position.y -= .42*fade
		hand.rotation_degrees = Vector3(-26-20*arc,8,-26+101*arc)
		trail.visible = age>.096 and age<.31
	if aspect<1.35: hand.position.z -= .34*(1.35-aspect)
	var wrist := hand.position+hand.basis*Vector3(.052,-.045,.04)
	var axis := ArmView.ELBOW-wrist
	sleeve.transform = Transform3D(Basis.looking_at(-axis,Vector3.UP),wrist)
	sleeve.scale.z = axis.length()/.30