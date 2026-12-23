extends MultiMeshInstance3D
## One fixed batch per cast. Reconstruct the helix by distance along the
## original ray, not frame count, so turning or dropping frames cannot drag it.
const SPEED := 16.0
const STEP := .23
const LIFE := .58
const START := 1.85
var ice:bool
var distance := 0.0
var fade := 0.0
var stopped := false
var impact := false
var count := 0

func _init(frost:bool):
	ice = frost
	name = "SpellWake"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var box := BoxMesh.new()
	box.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = box
	# The batch starts empty. Supply its full ray bounds before the first
	# upload so the near-camera crown isn't culled on its launch frame.
	multimesh.custom_aabb = AABB(Vector3(-2,-3,-25), Vector3(4,6,26))
	multimesh.instance_count = 128
	multimesh.visible_instance_count = 0

func _piece(pos:Vector3, size:Vector3, angle:float, color:Color, alpha:float) -> void:
	var basis := Basis(Vector3.BACK, angle).scaled_local(size)
	multimesh.set_instance_transform(count, Transform3D(basis, pos))
	multimesh.set_instance_color(count, Color(color.srgb_to_linear(),alpha))
	count += 1

func advance(meters:float, hit:bool) -> void:
	distance = meters
	stopped = hit or meters >= 24.0
	impact = hit
	_draw_wake()

func decay(dt:float) -> bool:
	fade += dt
	if fade >= LIFE:
		queue_free()
		return true
	_draw_wake()
	return false

func _draw_wake() -> void:
	count = 0
	# At most 41 pairs plus 32 impact pieces. Keep the first stretch
	# clear so the oldest flecks don't fill the screen at the eye.
	var first := maxi(0, ceili((distance - (LIFE - fade)*SPEED - START)/STEP))
	var last := floori((distance - START)/STEP)
	for i in range(first, last + 1):
		var depth := START + i*STEP
		var age := (distance - depth)/SPEED + fade
		var t := age/LIFE
		var gain := smoothstep(1.6, 3.4, depth)
		var angle := i*.39 + age*5
		var radial := Vector3(cos(angle), sin(angle), 0)
		var pos := Vector3.FORWARD*depth + radial*(.13 + .23*t)*gain
		var width := (.045 + .022*sin(i*2.3))*gain
		if ice:
			pos.y -= t*t*.53*gain
			var tint := Color("59deff") if i%3 else Color("ebffff")
			_piece(pos, Vector3(width*.63,width*1.6,.16), angle + 4*t, tint, 1-t)
			_piece(pos - radial*.14*gain + Vector3.DOWN*t*.24, Vector3.ONE*width*.54, angle, Color("bdfaff"), 1-t)
		else:
			pos.y += t*t*.48*gain
			var flame := Color("fff398").lerp(Color("ff500a"), minf(1,t*4))
			var smoke := Color("785350").lerp(Color("493c42"),t)
			var w := gain*(.085 + t*.075)
			_piece(pos, Vector3(w,w,.27), angle, flame.lerp(smoke,smoothstep(.19,.55,t)), .85*(1-t)*(1-t))
			var spark := pos + radial*.19*gain*sin(i*2.1) + Vector3.UP*t*.25
			_piece(spark, Vector3(width*.6,width,.07), angle, Color("ffae25") if i%2 else Color("fff196"), 1-t)
	if not stopped and distance > 1.0:
		_crown()
	if impact and distance > .45:
		_burst()
	multimesh.visible_instance_count = count

# Mutually exclusive with impact. Keep the opaque core exposed between
# the rotating tines; small, hot tips flicker independently of the orbit.
func _crown() -> void:
	var center := Vector3.FORWARD*distance
	var gain := lerpf(.72, 1.6, smoothstep(1, 3.5, distance))
	var phase := distance/SPEED*3
	if ice:
		for i in 6:
			var angle := phase + TAU*i/6
			var axis := Vector3.UP.rotated(Vector3.BACK, angle)
			_piece(center + axis*.117*gain, Vector3(.042,.14,.09)*gain, angle, Color("35bcff"), 1)
			_piece(center + axis*.18*gain, Vector3(.046,.046,.055)*gain, angle + PI/4, Color("deffff"), 1)
			for side in [-1,1]:
				var branch:float = angle + side*.78
				var offset := axis*.115 + Vector3.UP.rotated(Vector3.BACK, branch)*.038
				_piece(center + offset*gain, Vector3(.019,.081,.036)*gain, branch, Color("83f8ff"), 1)
	else:
		for i in 10:
			var angle := TAU*i/10 + phase
			var axis := Vector3.UP.rotated(Vector3.BACK, angle)
			var heat := .5 + .5*sin(phase*9 + i*4.2)
			var tint := Color("ff5011").lerp(Color("ffcf24"),heat)
			_piece(center + axis*.094*gain, Vector3(.081,.089,.15)*gain, angle, tint, 1)
			var tip := axis*(.129 + .046*heat) + Vector3.BACK*(.12 + .15*heat)
			_piece(center + tip*gain, Vector3(.043,.082,.21)*gain, angle+.63, Color("ff7621"), .85)

func _burst() -> void:
	var t := fade/LIFE
	var gain := smoothstep(.4, 2.6, distance)
	for i in 32:
		var angle := i*2.4
		var ray := Vector3(cos(angle), sin(angle), 0)
		var pos := ray*(.15 + (1.0 - (1-t)*(1-t))*(.38 + .13*(i%6)))
		pos.z = .08 + t*.13*(i%5)
		pos.y += (-1.15 if ice else .61)*t*t
		var tint := Color("58dcff") if ice else Color("ff7210")
		if i%3 == 0: tint = Color("edffff") if ice else Color("fff092")
		var size := Vector3(.19,.047,.052) if ice else Vector3(.105,.075,.08)
		_piece(Vector3.FORWARD*distance + pos*gain, size*gain*(1-t*.8), angle + t*3, tint, 1-t*t)
