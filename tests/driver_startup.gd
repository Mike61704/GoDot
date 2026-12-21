extends SceneTree
func _initialize(): run.call_deferred()
func run():
 var gpu='Qualcomm(R) Adreno(TM) X2-85 GPU'
 print('ACTIVE ',RenderingServer.get_current_rendering_driver_name(),' args ',OS.get_cmdline_args())
 if SettingsStore.DEFAULTS.get('graphics/driver')!='auto':
  print('FAIL no startup selection')
  quit(1)
  return
 var cfg='user://invalid-options-'+str(Time.get_ticks_usec())+'.cfg'
 SettingsStore.save_cfg({'graphics/driver':12,'graphics/shaft_strength':[], 'graphics/render_percent':-1},cfg)
 var restored=SettingsStore.load_cfg(cfg)
 DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))
 assert(restored=={'graphics/driver':'auto','graphics/shaft_strength':2,'graphics/render_percent':0})
 var policy=load('res://scripts/graphics_boot.gd')
 assert(policy.choose('auto',gpu)=='d3d12')
 assert(policy.choose('auto','NVIDIA GeForce RTX 5060 Ti')=='vulkan')
 assert(policy.choose('vulkan',gpu)=='vulkan')
 assert(policy.choose('d3d12','NVIDIA')=='d3d12')
 assert(policy.choose('gl_compatibility',gpu)=='gl_compatibility')
 assert(policy.choose(77,gpu)=='d3d12')
 assert(policy.choose('bad driver',gpu)=='d3d12')
 assert(policy.scale(0,gpu,Vector2i(2880,1920))==.7)
 assert(policy.scale(0,gpu,Vector2i(1280,720))==1.0)
 assert(policy.scale(0,'NVIDIA',Vector2i(2880,1920))==1.0)
 for n in [60,70,85,100]: assert(policy.scale(n,'NVIDIA',Vector2i(1600,900))==n/100.0)
 assert(policy.arguments('vulkan','d3d12',[],[]).has('vulkan'))
 assert(policy.arguments('d3d12','d3d12',[],[]).is_empty())
 assert(policy.arguments('vulkan','opengl3',['--rendering-method','gl_compatibility'],[]).is_empty())
 assert(policy.arguments('vulkan','d3d12',[],['--vc-driver']).is_empty())
 assert(policy.arguments('gl_compatibility','vulkan',[],[]).has('opengl3'))
 SettingsStore.current()['graphics/render_percent']=70
 var w=load('res://scenes/world.tscn').instantiate()
 w.world_seed=1
 w.save_root='user://driver_test_'+str(Time.get_ticks_usec())
 w.load_radius=0
 root.add_child(w)
 await process_frame
 if not is_equal_approx(root.scaling_3d_scale,.7):
  print('FAIL scale ',root.scaling_3d_scale)
  quit(1)
  return
 w.queue_free()
 await process_frame
 await process_frame
 assert(is_equal_approx(root.scaling_3d_scale,1.0))
 print('DRIVER_BOOT_OK')
 quit()
