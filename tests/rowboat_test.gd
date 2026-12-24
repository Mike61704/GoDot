extends SceneTree

# Real voxel DDA, capsule, inventory, physics space and living.json writer;
# replace the streamer with a fixed stretch of river and two low banks.
class River extends WorldRoot:
	func _init():
		player = PLAYER_SCENE.instantiate()
		_inventory = PlayerInventory.new()
	func _ready():
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)
	func _inventory_save_if_dirty() -> void:
		if _inventory.take_dirty():
			_inventory.save_to_disk('user://rowboat-pack.json',player.position)

class Crew extends 'res://scripts/living_world.gd':
	func _ready():
		for node in [field,score,decor,hud]: add_child(node)
		var status := CanvasLayer.new()
		status.name = 'Status'
		add_child(status)
		var hurt := ColorRect.new()
		hurt.name = 'Hurt'
		status.add_child(hurt)
		world = get_parent()
		path = 'user://rowboat-living.json'
		set_physics_process(false)

var river = River.new()
var live = Crew.new()
var player = river.player
var inv = river._inventory
var boat
var failed := false

func check(ok:bool,what:String):
	if not ok:
		failed = true
		push_error(what)

func _initialize():
	run.call_deferred()

func press_use():
	var event := InputEventKey.new()
	event.keycode = Bindings.key('interact')
	event.pressed = true
	live._unhandled_key_input(event)

func run():
	root.add_child(river)
	river.add_child(player)
	player.set_physics_process(false)
	river._living = live
	river.add_child(inv)
	river.add_child(live)
	var blocks := PackedByteArray()
	blocks.resize(256*256*256)
	for x in range(3,38):
		for z in range(3,38):
			blocks[9+(x<<8)+(z<<16)] = Blocks.Id.WATER if z>=8 and z<30 else Blocks.Id.STONE
	WorldRoot.worlds_ref = {Vector2i.ZERO:{'blocks':blocks}}
	river.rd = WorldRoot.worlds_ref[Vector2i.ZERO]
	player.position = Vector3(20.5,10.86,30.5)
	inv.add(15,6)
	inv.add(100,2)
	for recipe in Recipes.hand_recipes():
		if recipe.output.id==643: check(Crafting.craft(inv,recipe)=='CRAFTED','Boat recipe')
	check(inv.selected_id()==643,'Craft from planks and sticks')
	if failed:
		finish()
		return
	await physics_frame
	boat = live.rowboat
	boat.tick(live,player.position)
	press_use()
	check(not boat.mounted and inv.has(643),'Sky must not consume')
	# The crosshair is on the first wet block; a centered stern would hit land.
	var bank_start:Vector3 = player.position
	var camera:Camera3D = player.camera()
	player.view_pitch = -1.0
	camera.rotation.x = player.view_pitch
	var ray := WorldRoot.raycast_voxel(camera.global_position,-camera.global_basis.z,5,false,true,true)
	check(ray.get('block')==Vector3i(20,9,29),'Aim at shore water: '+str(ray))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	# A beam in front of the bow must defeat the whole snap, not be skipped.
	var obstacle := 10+(20<<8)+(28<<16)
	WorldRoot.worlds_ref[Vector2i.ZERO].blocks[obstacle] = Blocks.Id.STONE
	river._unhandled_input(click)
	check(not boat.hull and inv.has(643) and not river._rmb_held,'Blocked Use must not place or spend')
	WorldRoot.worlds_ref[Vector2i.ZERO].blocks[obstacle] = Blocks.Id.AIR
	var preview:String = live.gear_action(player.position,false)
	check('Launch' in preview and inv.has(643),'Shore Use prompt: '+preview+' / '+boat.hint(live,player.position,false))
	check('Launch' in boat.hint(live,player.position,false),'Interact agrees with Use at the bank')
	river._unhandled_input(click)
	check(boat.mounted and not inv.has(643) and not river._rmb_held,'Right-click must launch and debit once')
	if failed:
		finish()
		return
	check(boat.hull.position.z < 28.45 and boat.hull.position.z >= 28 and boat._clear(boat.hull.position,0),'Stern clear, near the aimed block')
	press_use()
	check(not boat.mounted and inv.count_of(643)==1,'Repack on the same bank')
	player.position = bank_start
	player.view_pitch = -1.0
	camera.rotation.x = player.view_pitch
	press_use()
	check(boat.mounted and not inv.has(643), 'Interact launches from the same first wet block')
	press_use()
	check(not boat.mounted and inv.count_of(643)==1, 'Repack after Interact launch')
	player.position = bank_start
	player.view_pitch = -.52
	player.camera().rotation.x = player.view_pitch
	check('Launch' in boat.hint(live,player.position,false) and inv.has(643),'Dry preview')
	press_use()
	check(boat.mounted and not inv.has(643),'Board and debit once')
	var start:Vector3 = player.position
	var pier := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(3,1,.1)
	pier.add_child(shape)
	pier.position = Vector3(20.5,10.3,25.3)
	river.add_child(pier)
	await physics_frame
	Input.action_press('move_forward')
	set_meta('audio_probe',true)
	var audio = preload('res://scripts/play_audio.gd')
	player._physics_process(1.0/60)
	check(not audio.deadlines.has('trail.oar'),'No splash before blade enters water')
	for i in 54: player._physics_process(1.0/60)
	check(audio.deadlines.has('trail.oar'),'Missing positional stroke sound')
	remove_meta('audio_probe')
	check(boat.hull.position.z>26.9 and boat.hull.position.z<27.2,'Static dock blocks bow')
	pier.free()
	await physics_frame
	Input.action_press('move_forward')
	for frame in 70: player._physics_process(1.0/60)
	check(player.position.z<start.z-3,'Forward stroke')
	var cruise:float=boat.speed
	var before:float=boat.hull.phase
	var energy:float=live.stamina
	Input.action_press('sprint')
	for frame in 30: player._physics_process(1.0/60)
	var sprint_speed:float=boat.speed
	var sweep:=fposmod(boat.hull.phase-before,TAU)
	print('ROWBOAT_SPRINT cruise=',cruise,' fast=',sprint_speed,' sweep=',sweep,' stamina=',live.stamina)
	check(is_equal_approx(cruise,5.6) and sprint_speed>cruise*1.3,'Sprint must row faster')
	check(sweep>4 and live.stamina<energy,'Fast strokes and sprint effort')
	Input.action_release('sprint')
	for frame in 24: player._physics_process(1.0/60)
	check(is_equal_approx(boat.speed,cruise),'Release sprint to cruise')
	player.touch_move = Vector2(.5,0)
	for frame in 12: player._physics_process(1.0/60)
	player.touch_move = Vector2.ZERO
	check(player.view_yaw<-.08,'Touch steer')
	press_use()
	check(boat.mounted,'No unsafe exit in deep water')
	var mid:Vector3 = player.position
	check(boat.hull.has_node('Port') and boat.hull.has_node('Starboard') and boat.hull.has_node('Wake'),'Animated model missing')
	if boat.hull.has_node('Port'):
		var old:Basis = boat.hull.get_node('Port').basis
		if DisplayServer.get_name()!='headless': await capture('helm')
		for frame in 12: player._physics_process(1.0/60)
		check(boat.hull.get_node('Port').basis!=old and boat.hull.get_node('Wake').visible,'Moving oars & wake')
		mid = player.position
		if DisplayServer.get_name()!='headless': await capture('side')
	river.flush_dirty()
	boat.hull.free()
	live.state = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	player.position = PlayerInventory.read_saved_transform('user://rowboat-pack.json').pos
	check(inv.load_from_disk('user://rowboat-pack.json') and not inv.has(643),'Inventory reload')
	live.rowboat = preload('res://scripts/rowboat.gd').new()
	boat = live.rowboat
	boat.tick(live,mid)
	check(boat.mounted and player.position.distance_to(mid)<.01,'Resume afloat')
	for frame in 240: player._physics_process(1.0/60)
	Input.action_release('move_forward')
	print('ROWBOAT_TRIP ',start,' -> ',mid,' -> ',player.position)
	check(boat.hull.position.z>9.5 and boat.hull.position.z<10.1,'Stop bow at bank')
	inv.add(Blocks.Id.STONE,100000)
	press_use()
	check(not boat.mounted and boat.hull!=null and player.position.z<8,'Full pack: land and moor')
	boat.hull.free()
	live.state = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	live.rowboat = preload('res://scripts/rowboat.gd').new()
	boat = live.rowboat
	boat.tick(live,player.position)
	check(not boat.mounted and boat.hull!=null,'Moored boat reload')
	player.touch_mode = true
	check('Interact' in boat.hint(live,player.position,false),'Touch prompt')
	var bank:Vector3 = player.position
	inv.remove(Blocks.Id.STONE,inv.count_of(Blocks.Id.STONE))
	live.origin = Vector3(20.5,10.86,30.5)
	for lethal in [false,true]:
		player.position = bank
		press_use()
		check(boat.mounted,'Reboard for interruption')
		if lethal:
			live.damage(999,'Rowing defeat')
			check(not boat.mounted and player.position==live.origin,'Detach immediately on defeat')
			check(not JSON.parse_string(FileAccess.get_file_as_string(live.path)).rowboat.aboard,'Save moored on defeat')
		else:
			player.position = live.origin
		press_use()
		check(not boat.mounted and player.position==live.origin and boat.hull!=null and not inv.has(643),'No remote landing or recovery')
		if failed:
			finish()
			return
	print('ROWBOAT_DETACH_OK')
	player.position = bank
	press_use()
	check(boat.mounted,'Board moored boat')
	press_use()
	check(not boat.mounted and inv.count_of(643)==1 and not live.state.has('rowboat'),'Recover exactly once')
	check(not JSON.parse_string(FileAccess.get_file_as_string(live.path)).has('rowboat'),'Packed boat stays removed on disk')
	live.state.rowboat = {'x':[],'paid':true,'aboard':true}
	live.rowboat = preload('res://scripts/rowboat.gd').new()
	live.rowboat.tick(live,player.position)
	check(not live.rowboat.mounted and live.rowboat.hull==null,'Malformed position ignored')
	await create_timer(.85).timeout
	finish()

func capture(view:String):
	if not river.has_node('Sun'):
		var sun := DirectionalLight3D.new()
		sun.name = 'Sun'
		sun.rotation_degrees = Vector3(-47,-25,0)
		river.add_child(sun)
		var water := MeshInstance3D.new()
		water.mesh = PlaneMesh.new()
		water.mesh.size = Vector2(36,22)
		water.position = Vector3(20,10,19)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color('328a99')
		water.material_override = mat
		river.add_child(water)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color('adcde6')
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = .42
		river.add_child(env)
	var cam := Camera3D.new()
	if view=='side':
		river.add_child(cam)
		cam.global_position = boat.hull.global_position+Vector3(3.4,2.1,-3.0)
		cam.look_at(boat.hull.global_position)
		cam.fov = 44
		cam.make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	var dest := ProjectSettings.globalize_path('user://boat-'+view+'.png')
	print('ROWBOAT_CAPTURE ',dest)
	check(root.get_texture().get_image().save_png(dest)==OK,'PNG write')
	cam.free()

func finish():
	WorldRoot.worlds_ref = {}
	river.free()
	if not failed: print('ROWBOAT_OK')
	quit(int(failed))
