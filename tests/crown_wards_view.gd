extends SceneTree
## Mounted districts and real generated terrain. Optional -- --prior uses previously
## captured, unmodified disposable region files for a matched comparison.
const Living = preload('res://scripts/living_world.gd')
const Land = preload('res://tests/wayside_huts_walk.gd').World
const CITY := Vector2i(-1,-3)
const MARCH := Vector2i(8,-7)
var w
var live
var rd:Dictionary
var key:String
var base:Vector3
var plan:Dictionary
var cam:Camera3D
var prior:=false
func _initialize(): run.call_deferred()

func visit(cell:Vector2i,seed_id:=51708):
	w = Land.new()
	w._cfg_seed = seed_id
	root.add_child(w)
	w.player.free()
	w.player = preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive = true
	w.add_child(w.player)
	w.add_child(w._inventory)
	live = Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.get_node('Status').hide()
	plan = live.Sites.plan(live.gen,cell.x,cell.y)
	rd = RegionIO.load_region('user://prior'+str(cell)+'.gdr') if prior else WorldGen.generate_region(seed_id,cell.x,cell.y)
	w.regions[cell] = rd
	key = str(cell)+'/'
	base = Vector3(plan.center)+Vector3(cell.x*256+.5,1,cell.y*256+.5)
	w.player.position = base+Vector3.UP*.86
	var start:=Time.get_ticks_usec()
	live.populate(base)
	print('CROWN_SITE seed=',seed_id,' town=',key,' center=',base,' city=',plan.get('city',false),' populate_us=',Time.get_ticks_usec()-start)

func terrain(x0:int,x1:int,z0:int,z1:int):
	var origin:=base-Vector3(plan.center)-Vector3(.5,1,.5)
	for x in range((plan.center.x+x0)>>4,1+((plan.center.x+x1)>>4)):
		for z in range((plan.center.z+z0)>>4,1+((plan.center.z+z1)>>4)):
			var geo:=WorldRoot.build_column_geometry(rd,x,z)
			var mesh:=MeshInstance3D.new()
			mesh.mesh=geo.mesh
			mesh.position=origin
			w.add_child(mesh)
			var body:=StaticBody3D.new()
			mesh.add_child(body)
			var col:=CollisionShape3D.new()
			col.shape=geo.shape
			body.add_child(col)

func shot(tag:String,eye:Vector3,target:Vector3):
	cam.position=base+eye
	cam.look_at(base+target)
	cam.make_current()
	for i in 5: await RenderingServer.frame_post_draw
	var path:='user://'+('prior-' if prior else 'crown-')+tag+'.png'
	assert(root.get_texture().get_image().save_png(path)==OK)
	print('CAPTURE_OK ',path)

func run():
	assert(DisplayServer.get_name()!='headless')
	prior = '--prior' in OS.get_cmdline_user_args()
	root.size=Vector2i(1280,720)
	cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=66
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=ProceduralSkyMaterial.new()
	env.sky.sky_material.ground_horizon_color=Color('adc1c9')
	env.sky.sky_material.ground_bottom_color=Color('586b65')
	env.fog_enabled=true
	env.fog_light_color=Color('afc7db')
	env.fog_density=.0026
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color('d6e4ff')
	env.ambient_light_energy=.79
	cam.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-39,22,0)
	sun.shadow_enabled=true
	root.add_child(sun)
	visit(Vector2i.ZERO)
	terrain(-68,68,-68,46)
	await shot('castle',Vector3(55,23,-4),Vector3(19,4,-36))
	await shot('street',Vector3(28,1.62,-35),Vector3(37,3.2,-40))
	await shot('west',Vector3(-29,1.62,-37.1),Vector3(-36,2.25,-40))
	await shot('hearth',Vector3(35,1.62,-41),Vector3(34,1.4,-46))
	await shot('stairs',Vector3(32.2,1.73,-41.75),Vector3(38,2.25,-45))
	await shot('loft',Vector3(37.6,9.6,-41.4),Vector3(33,9,-46))
	await shot('ruin',Vector3(-42,5.85,-37),Vector3(-42,.8,-43))
	await shot('cottage',Vector3(-33,1.62,-40.82),Vector3(-33,1,-44))
	await shot('lane',Vector3(-24,1.62,0),Vector3(-24,2.46,6))
	w.free()
	visit(CITY)
	terrain(-78,78,-97,76)
	await shot('city',Vector3(46,43,-75),Vector3(0,5,-16))
	await shot('skyline',Vector3(39,50,-96),Vector3(0,2,-27))
	await shot('gate',Vector3(7.7,1.62,-49),Vector3(21,4,-54))
	w.free()
	print('CROWN_WARDS_VIEW_OK')
	quit()