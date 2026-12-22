extends Node
## Godot initializes the renderer before game code. One guarded relaunch
## selects a different backend. Explicit recovery launchers always win.
static func choose(pref:Variant,gpu:String)->String:
	if pref is String and pref in ['vulkan','d3d12','gl_compatibility']: return pref
	return 'd3d12' if 'adreno' in gpu.to_lower() else 'vulkan'

static func scale(percent:Variant,gpu:String,size:Vector2i)->float:
	if (percent is int or percent is float) and percent in [60,70,85,100]: return percent/100.0
	if 'adreno' in gpu.to_lower() and size.x*size.y>2500000: return .7
	return 1.0

static func arguments(target:String,current:String,args:Array,user_args:Array)->PackedStringArray:
	if '--vc-driver' in user_args or '--rendering-method' in args or '--rendering-driver' in args: return []
	var gl := target=='gl_compatibility'
	if target==current or (gl and current.begins_with('opengl3')): return []
	return ['--rendering-method','gl_compatibility' if gl else 'forward_plus','--rendering-driver','opengl3' if gl else target,'--','--vc-driver']

func _enter_tree()->void:
	if OS.has_feature('android') or '--touch' in OS.get_cmdline_user_args():
		setup_mobile()
		return
	if not OS.has_feature('windows') or OS.has_feature('editor') or DisplayServer.get_name()=='headless': return
	var current:=RenderingServer.get_current_rendering_driver_name()
	var gpu:=RenderingServer.get_video_adapter_name()
	var pref:Variant=SettingsStore.current().get('graphics/driver')
	var target:=choose(pref,gpu)
	print('GRAPHICS_BOOT active=',current,' target=',target)
	# Respect Godot's own fallback if the preferred device could not initialize.
	if pref=='auto' and current.begins_with('opengl3'): return
	var args:=arguments(target,current,OS.get_cmdline_args(),OS.get_cmdline_user_args())
	if not args.is_empty():
		OS.set_restart_on_exit(true,args)
		get_tree().quit()

# Install once, including on the Android and editor early-return paths above.
func _ready() -> void:
	var pad := preload("res://scripts/pad_input.gd").new()
	pad.name = "PadInput"
	add_child(pad)

var mobile_enabled := false

func setup_mobile() -> void:
	mobile_enabled = true
	var window := get_window()
	get_tree().quit_on_go_back = false
	window.content_scale_size = Vector2i(900,450)
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if not window.size_changed.is_connected(_resize_mobile):
		window.size_changed.connect(_resize_mobile)
	_resize_mobile()

func _notification(what: int) -> void:
	if not mobile_enabled or not is_inside_tree(): return
	if what not in [NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_APPLICATION_PAUSED]: return
	var scene = get_tree().current_scene
	if not is_instance_valid(scene): return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var controls = scene.get_node_or_null('TouchControls')
		if controls:
			controls.back()
		elif scene.has_method('show_main'):
			if DisplayServer.virtual_keyboard_get_height() > 0:
				DisplayServer.virtual_keyboard_hide()
			elif scene.card.visible:
				scene.show_main()
			else:
				scene._on_quit_pressed()
	elif scene.has_method('flush_dirty') and scene.streaming and scene._inv_loaded and is_instance_valid(scene.player):
		# Android may reclaim the process without sending a close request.
		scene._inventory.mark_dirty()
		scene._inventory_save_if_dirty()
		scene.flush_dirty()

func _resize_mobile() -> void:
	var window := get_window()
	window.scaling_3d_scale = mobile_scale(SettingsStore.current().get('graphics/render_percent',0),window.size)

# Scale only the 3D scene; preserve native text and recompute on unfolding.
static func mobile_scale(percent: Variant, size: Vector2i) -> float:
	if percent in [60,70,85,100]: return percent/100.0
	return clampf(sqrt(1600000.0/maxi(1,size.x*size.y)),.5,1.0)

static func apply_scale(view:Viewport)->void:
	var percent:Variant=SettingsStore.current().get('graphics/render_percent',0)
	if OS.has_feature('android') or '--touch' in OS.get_cmdline_user_args():
		view.scaling_3d_scale = mobile_scale(percent,view.get_window().size)
		return
	var factor:=scale(percent,RenderingServer.get_video_adapter_name(),view.get_window().size)
	view.scaling_3d_scale=factor
