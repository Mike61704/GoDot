extends SceneTree
var failures := 0
func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		failures += 1
		print('FAIL ',label)

func run():
	check(ProjectSettings.get_setting('display/window/handheld/orientation') == DisplayServer.SCREEN_SENSOR, 'Android follows phone rotation')
	var boot = root.get_node('GraphicsBoot')
	check(ProjectSettings.get_setting('rendering/renderer/rendering_method.android') == 'mobile','mobile renderer')
	check(ProjectSettings.get_setting('rendering/rendering_device/driver.android') == 'vulkan','Android override for ARM')
	check(ProjectSettings.get_setting('rendering/rendering_device/driver.arm64') != 'd3d12','avoid sending DirectX to Android ARM64')
	check(ProjectSettings.get_setting('rendering/rendering_device/driver.vc_surface') == 'd3d12','keep Windows Surface override')
	check(boot.has_method('mobile_scale'),'Fold auto resolution')
	if boot.has_method('mobile_scale'):
		for size in [Vector2i(2400,1080),Vector2i(2200,2100),Vector2i(1280,720)]:
			var factor: float = boot.mobile_scale(0,size)
			check(factor <= 1 and factor >= .5 and size.x*size.y*factor*factor <= 1600001,'pixel budget')
			check(is_equal_approx(boot.mobile_scale(85,size),.85),'manual scale')
		boot.setup_mobile()
		check(not quit_on_go_back and root.content_scale_size == Vector2i(900,450) and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND,'adaptive layout')
		await process_frame
		print('Fold logical viewport ',root.get_visible_rect().size)
	if not failures: print('MOBILE_BOOT_OK')
	quit(1 if failures else 0)
