extends SceneTree

func _initialize() -> void:
	var p = preload("res://scenes/player.tscn").instantiate()
	p.mouse_sensitivity = .0025
	var size := Vector2(1280,720)
	var center := size*.5
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(100,0)
	motion.relative = Vector2(50,0)
	for i in 60:
		p._unhandled_input(motion)
	var ok := is_equal_approx(p.view_yaw,-15.0)
	p._software_look = true
	p.view_yaw = 0
	p._pointer_last = center
	for i in 16:
		for dx in [100,200,300,400,500]:
			p._look_by(p._pointer_step(center+Vector2(dx,0),size,1.0/60))
		p._warp_from = p._pointer_last
		p._look_by(p._pointer_step(center,size,1.0/60))
	ok = ok and is_equal_approx(p.view_yaw,-20.0)
	var yaw: float = p.view_yaw
	for i in 30:
		p._look_by(p._pointer_step(center,size,1.0/60))
	ok = ok and is_equal_approx(p.view_yaw,yaw)
	p._pointer_last = Vector2(1279,360)
	for i in 60:
		p._warp_from = p._pointer_last
		p._look_by(p._pointer_step(Vector2(1279,360),size,1.0/60))
	ok = ok and absf(p.view_yaw - yaw + 1.6) < .001
	p._warp_from = p._pointer_last
	ok = ok and p._pointer_step(center+Vector2(-10,0),size,1.0/60) == Vector2(-10,0)
	p.release_capture()
	yaw = p.view_yaw
	p._unhandled_input(motion)
	ok = ok and p.view_yaw == yaw
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	p._unhandled_input(click)
	ok = ok and p.captured() and p._software_look and p._pointer_last == Vector2.INF
	p._pointer_last = Vector2(0,360)
	for i in 60:
		p._warp_from = p._pointer_last
		p._look_by(p._pointer_step(Vector2(0,360),size,1.0/60))
	ok = ok and absf(p.view_yaw - yaw - 1.6) < .001
	p.free()
	print("LOOK_OK native=15rad remote=20rad blocked_warp=ok" if ok else "LOOK_FAIL")
	quit(0 if ok else 1)
