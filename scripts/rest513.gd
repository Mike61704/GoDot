extends Control
## The clock skips once behind closed eyes. Never put the player body in furniture.
var elapsed := 0.0
var view: Camera3D
var initial: Transform3D
var dawn: Callable
var day: int
var owner_tree: SceneTree

func begin(live, wake: Callable) -> void:
	owner_tree = live.get_tree()
	if owner_tree.paused or live.has_node('NightRest'): return
	var canvas := CanvasLayer.new()
	canvas.name = 'NightRest'
	canvas.layer = 112
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	view = live.world.player.camera()
	initial = view.transform
	day = live.world._day + int(live.world._time > .77)
	dawn = wake
	live.add_child(canvas)
	canvas.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	live.world._cancel_world_input()
	owner_tree.paused = true
	preload('res://scripts/play_audio.gd').emit(canvas, 'rpg.rest')

func _input(event:InputEvent) -> void:
	if event.is_pressed() or event is InputEventScreenTouch: get_viewport().set_input_as_handled()

func _process(delta:float) -> void:
	elapsed += delta
	var tilt := smoothstep(0,.76,elapsed)*(1-smoothstep(1.9,2.62,elapsed))
	view.position = initial.origin - Vector3.UP*.39*tilt
	view.basis = initial.basis * Basis(Vector3.BACK,tilt*.26) * Basis(Vector3.RIGHT,.24*tilt)
	if elapsed >= .85 and dawn.is_valid():
		dawn.call()
		dawn = Callable()
	if elapsed >= 2.65:
		get_parent().queue_free()
	queue_redraw()

func _exit_tree() -> void:
	if is_instance_valid(view): view.transform = initial
	if is_instance_valid(owner_tree): owner_tree.paused = false

func _draw() -> void:
	var shut := smoothstep(.09,.8,elapsed)*(1-smoothstep(1.91,2.63,elapsed))
	var rise := smoothstep(.84,1.68,elapsed)
	var bg := Color('0a1224').lerp(Color('372231'),rise)
	draw_rect(Rect2(Vector2.ZERO,size),Color(bg,shut*.64))
	var h := ceilf(size.y*.51*shut)
	for y in [0.0,size.y-h]: draw_rect(Rect2(0,y,size.x,h),bg)
	var alpha := smoothstep(.48,.89,elapsed)*(1-smoothstep(1.78,2.21,elapsed))
	if alpha <= 0: return
	var scale_px := clampf(size.y/520.0,.75,1.65)
	var c := size*.5-Vector2(0,9)*scale_px
	var ink := Color(Color('ffe9b7'),alpha)
	var moon := c+Vector2(-27,-24+rise*37)*scale_px
	draw_circle(moon,11*scale_px,Color(ink,alpha*(1-rise)))
	draw_circle(moon+Vector2(4,-4)*scale_px,10*scale_px,Color(bg,alpha*(1-rise)))
	var sun := c+Vector2(18,16-rise*30)*scale_px
	for i in 5:
		draw_circle(sun,(32-i*4)*scale_px,Color(1,.65,.24,.058*alpha*rise))
	draw_circle(sun,12*scale_px,Color(ink,alpha*rise))
	for i in range(-6,7):
		var x := i*11*scale_px
		var y := -scale_px*(2+absi((i*7)%5))
		draw_rect(Rect2(c+Vector2(x-5.5*scale_px,y),Vector2(11*scale_px,38*scale_px)),Color(bg,alpha))
		draw_line(c+Vector2(x-5.5*scale_px,y),c+Vector2(x+5.5*scale_px,y),Color(ink,alpha*.65),scale_px)
	draw_string(ThemeDB.fallback_font,Vector2(0,c.y+29*scale_px),'Dawn  ·  Day %d'%day if rise>.48 else 'Resting',HORIZONTAL_ALIGNMENT_CENTER,size.x,roundi(18*scale_px),ink)
