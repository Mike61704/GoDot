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

static func apply_scale(view:Viewport)->void:
	var percent:Variant=SettingsStore.current().get('graphics/render_percent',0)
	var factor:=scale(percent,RenderingServer.get_video_adapter_name(),view.get_window().size)
	view.scaling_3d_scale=factor
