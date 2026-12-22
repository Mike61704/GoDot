extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var hud:=GameHUD.new()
	root.add_child(hud)
	hud.set_process(false)
	var compass:Label=hud.get_node('Root2D/TopCompass')
	compass.text='NW    N    [NE]    E    SE\nDay 123   17:42'
	var stats:=preload('res://scripts/character_hud.gd').new()
	root.add_child(stats)
	stats.last=[4,16,20,90,20,100,100,75,100,68,false,'Dark Knight',6,9,Vector2.ZERO,false,'',3]
	stats.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var top:=-1
	for y in range(0,image.get_height()/2):
		var c:=image.get_pixel(image.get_width()/2-65,y)
		if c.r>.68 and c.g<.43 and c.b<.4:
			top=y
			break
	if OS.has_environment('VC_SHOT'): image.save_png(OS.get_environment('VC_SHOT'))
	else:
		image.save_png('res://artifacts/compass_review.png')
		print('CAPTURE_OK res://artifacts/compass_review.png')
	var bottom:=compass.get_global_rect().end.y
	print('compass bottom=',bottom,' health fill=',top)
	if top<bottom+28*stats.scale.y: quit(1)
	else:
		print('COMPASS_OK')
		quit()
