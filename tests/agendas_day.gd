extends SceneTree

const Agendas = preload('res://scripts/agendas.gd')
const Living = preload('res://scripts/living_world.gd')
const Life = preload('res://scripts/town_life.gd')
const Fixture = preload('res://tests/realms_test.gd').Fixture
class Yard extends Fixture:
	var wall := false
	var _weather = null
	func get_block_world(x:int,y:int,_z:int) -> int:
		if wall and x == 2 and y < 2: return Blocks.Id.STONE
		return Blocks.Id.GRASS if y < 0 else Blocks.Id.AIR

var live := Living.new()
var yard := Yard.new()
var base := Vector3(.5,0,.5)

func _initialize(): run.call_deferred()

func run():
	root.add_child(yard)
	yard.add_child(yard.player)
	yard.add_child(yard._inventory)
	yard.add_child(live)
	live.set_physics_process(false)
	live.cities['test/'] = live.Homes.new()
	live.cities['test/'].doors.append({'point':Vector3(-7,0,-4)})
	for x in [-1,0]:
		for z in [-1,0]: yard.regions[Vector2i(x,z)] = {'heightmap':true}
	yard.add_child(live.cities['test/'])
	live.add_actor('chilled','enemy','zombie',base)
	var chilled:Dictionary = live.actors.chilled
	chilled.goal = base + Vector3.RIGHT * 4
	chilled.frost_until = live.clock + 3
	live.walk(chilled,.05,2)
	assert(is_equal_approx(chilled.node.position.x,base.x+.05), 'Frost should halve travel')
	live.clock = chilled.frost_until
	live.walk(chilled,.05,2)
	assert(is_equal_approx(chilled.node.position.x,base.x+.15), 'Frost should expire at deadline')
	live.remove_actor('chilled')
	for i in 3:
		Life.recruit(live,'test/',base,'city/villager'+str(i),'villager','Villager',[Vector3(-5,0,i*3-3),Vector3.ZERO])
	Life.recruit(live,'test/',base,'city/merchant0','merchant','Merchant',[Vector3(5,0,0)],2)
	var seen := {}
	var choices := {}
	var arrivals := {}
	for step in 4800:
		yard._time = step/4800.0
		live.clock += .1
		for a in live.actors.values():
			live.resident(a,.1)
			if a.kind == 'merchant': continue
			var action:String = a.get('agenda','')
			seen[action] = true
			if step == 1600: choices[action] = true
			if step == 1730:
				assert(Agendas.LINES.has(action))
				assert(live.interact(a.node.position,true).contains(a.activity))
				assert(live.message.contains(Agendas.LINES[action]))
			if step == 0 and a.goal.distance_to(base+Vector3(-7,0,-4)) > 2.5:
				print('Shelter not at a cottage')
				quit(1)
				return
			if a.node.position.distance_to(a.goal) < .46: arrivals[action] = true
		if step == 1730 and DisplayServer.get_name() != 'headless': await render('market')
	print('day: ',seen,' reached: ',arrivals)
	for action in ['market','visit','errand','meal','shelter']:
		if not arrivals.has(action):
			print('Missing arrival: ',action)
			quit(1)
			return
	assert(choices.size() > 1)
	var walker:Dictionary = live.actors['test/city/villager0']
	yard._time = .34
	yard.wall = true
	for step in 110:
		live.clock += .1
		live.resident(walker,.1)
		assert(walker.node.position.x < 2)
	assert(walker.agenda == 'wait')
	live.remove_actor('test/city/merchant0')
	live.resident(walker,.1)
	assert(not walker.plan.has('peer'))
	live.alarms['test/'] = live.clock + 10
	live.resident(walker,.1)
	assert(not walker.has('agenda'))
	yard.wall = false
	for key in live.actors.keys(): live.remove_actor(key)
	if not check_feed():
		quit(1)
		return
	for i in 3: live.add_actor('flock'+str(i),'animal','sheep',base+Vector3(i*4,0,0))
	var habits := {}
	for step in 4800:
		yard._time = step/4800.0
		live.clock += .1
		for a in live.actors.values():
			live.wildlife(a,yard.player.position,.1)
			assert(a.has('agenda'), 'Wildlife did not select a daily activity')
			if a.node.position.distance_to(a.goal) < .46:
				habits[a.agenda] = true
				assert(Agendas.feed_cue(a) == ('sheep.feed' if a.agenda == 'forage' else ''))
	print('flock reached: ',habits)
	if DisplayServer.get_name() != 'headless': await render('rest')
	for habit in ['herd','rest','forage']:
		if not habits.has(habit):
			print('Missing habit: ',habit)
			quit(1)
			return
	var sheep:Dictionary = live.actors.flock0
	var start:Vector3 = sheep.node.position
	live.add_actor('predator','animal','wolf',start+Vector3.RIGHT*3)
	for i in 12:
		live.clock += .1
		live.wildlife(sheep,yard.player.position,.1)
	assert(sheep.agenda == 'flee' and sheep.node.position.x < start.x-1)
	live.remove_actor('predator')
	live.clock += 3
	live.wildlife(sheep,yard.player.position,.1)
	assert(sheep.agenda == 'rest')
	yard.player.position.x = 100
	live.wildlife(sheep,yard.player.position,.1)
	assert(not sheep.has('agenda'))
	yard.player.position = base
	yard.regions.clear()
	live.wildlife(sheep,base,.1)
	assert(not sheep.has('agenda'))
	if not shop_day():
		quit(1)
		return
	print('AGENDAS_DAY_OK')
	quit()

func check_feed():
	set_meta('audio_probe',true)
	yard.regions[Vector2i.ZERO].heightmap = [-1]
	live.add_actor('grazer','animal','cow',base)
	var cow:Dictionary = live.actors.grazer
	yard._time = .1
	live.wildlife(cow,base,.1)
	live.field.listen(live,base,true)
	assert(not cow.has('last_vocal'), 'Resting cow played feeding sound')
	for step in range(24,76):
		yard._time = step*.01
		live.clock += 1
		live.wildlife(cow,base,.05)
		if cow.agenda == 'forage': break
	assert(cow.agenda == 'forage' and cow.node.position.distance_to(cow.goal) > .46)
	live.field.listen(live,base,false)
	assert(not cow.has('last_vocal'), 'Walking cow played feeding sound')
	for step in 160:
		live.clock += .05
		live.wildlife(cow,base,.05)
	live.field.listen(live,base,false)
	assert(cow.get('last_vocal') == 'cow.feed' and cow.next_vocal > live.clock)
	var sound = get_first_node_in_group('field_sound')
	assert(sound is AudioStreamPlayer3D and sound.global_position == cow.node.position+Vector3.UP)
	live.remove_actor('grazer')
	live.clock += 50
	live.add_actor('bird','animal','robin',base+Vector3.RIGHT*6)
	var bird:Dictionary = live.actors.bird
	yard._time = .1
	live.wildlife(bird,base,.05)
	live.field.listen(live,base,true)
	assert(not bird.has('last_vocal'), 'Resting robin played feeding sound at night')
	live.clock += 1
	yard._time = .3
	live.wildlife(bird,base,.05)
	live.field.listen(live,base,false)
	assert(bird.get('last_vocal') == 'robin.dawn_song')
	live.remove_actor('bird')
	remove_meta('audio_probe')
	print('AGENDAS_FEED_OK')
	return true

func render(tag:String):
	var stage := Node3D.new()
	root.add_child(stage)
	var ground := MeshInstance3D.new()
	ground.mesh = BoxMesh.new()
	ground.scale = Vector3(70,.2,70)
	ground.position.y = -.1
	ground.material_override = StandardMaterial3D.new()
	ground.material_override.albedo_color = Color('839c55')
	stage.add_child(ground)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.position = Vector3(5,3,10)
	if tag == 'market':
		camera.position = Vector3(7,2,5)
		var stall := MeshInstance3D.new()
		stall.mesh = live.Gear.model(610)
		stall.position = Vector3(5,0,-2.5)
		ground.add_sibling(stall)
	camera.look_at(Vector3(5,.85,0))
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color('bcd7e6')
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = .6
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45,-35,0)
	light.light_energy = .78
	light.shadow_enabled = true
	root.add_child(light)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment('APPDATA')+'/'+tag+'.png'
	assert(root.get_texture().get_image().save_png(path) == OK)
	print(path)
	for node in [camera,light,stage]: node.queue_free()

func shop_day() -> bool:
	var w := Fixture.new()
	root.add_child(w)
	w.setup()
	var town := Living.new()
	w.add_child(town)
	town.set_physics_process(false)
	var site := town.Sites.plan(town.gen,0,0)
	var square := Vector3(site.center)+Vector3(.5,1,.5)
	w.player.position = square
	town.populate(square)
	var merchant:Dictionary = town.actors['(0, 0)/merchant']
	var served := false
	var slept := false
	var ate := false
	var concert := false
	for step in 12000:
		w._time = fposmod(.24 + step/12000.0,1.0)
		town.clock += .05
		town.resident(merchant,.05)
		if merchant.node.task == 2: served = true
		if merchant.sleeping: slept = true
		if merchant.get('agenda') == 'meal' and merchant.node.position.distance_to(merchant.goal)<.46: ate = true
		if w._time > .59 and w._time < .76 and merchant.node.position.distance_to(square+town.CONCERT.merchant)<.46: concert = true
	print('seed 1337: meal=',ate,' served=',served,' concert=',concert,' asleep=',slept)
	return ate and served and concert and slept
