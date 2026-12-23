extends SceneTree

const Living = preload('res://scripts/living_world.gd')
class Guest extends CharacterBody3D:
	var touch_mode := false
	var inventory_open := false
	func release_capture(): pass
	func resume_capture(): pass

class World extends 'res://tests/settlement_variety.gd'.RegionWorld:
	var _lmb_held := false
	func _cancel_world_input(): _lmb_held = false
	var _cols := {}
	var hud := GameHUD.new()
	func _exit_tree(): hud.free()

func _initialize(): run.call_deferred()

func run():
	var gen := WorldGen.new()
	gen._setup(1337)
	var outpost := Vector2i.ZERO
	for i in range(1,3000):
		var candidate := Vector2i(i%51-25,floori(i/51.0)-25)
		var site := Living.Sites.plan(gen,candidate.x,candidate.y)
		if site.get('town',false) and not site.get('city',false):
			outpost = candidate
			break
	if outpost == Vector2i.ZERO:
		quit(1)
		return
	for cell in [Vector2i.ZERO,outpost,Vector2i(-1,-2)]:
		if not await check_site(cell):
			quit(1)
			return
	print('SHOP_SHIFT_OK')
	quit()

func check_site(cell:Vector2i) -> bool:
	var city := cell == Vector2i(-1,-2)
	var w := World.new()
	w._cfg_seed = 72039 if city else 1337
	w.player.free()
	w.player = Guest.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	w.regions[cell] = WorldGen.generate_region(w._cfg_seed,cell.x,cell.y)
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var site := live.Sites.plan(live.gen,cell.x,cell.y)
	var base := Vector3(site.center)+Vector3(cell.x*256+.5,1,cell.y*256+.5)
	w.player.position = base
	live.populate(base)
	var key := str(cell)+'/'
	var roles := ['city/merchant0','city/merchant1','city/merchant2','city/merchant3','city/smith0'] if city else ['merchant','blacksmith','farmer','hunter','healer']
	var merchant:Dictionary = live.actors[key+roles[0]]
	var seen := {}
	for step in range(-1200,9001):
		# Simulate from bedtime through the following 6 pm, at 600 s/day.
		w._time = fposmod(step/12000.0,1.0)
		live.clock += .05
		for role in roles:
			var a:Dictionary = live.actors[key+role]
			live.resident(a,.05)
			var station:Vector3 = a.home if city else base+live.Street.center(live.Street.JOBS.find(a.kind))
			if step >= 3950 and step < 7996 and a.node.position.distance_to(station)>3:
				print('Missing ',role,' at ',roundi(w._time*1440),' min: ',a.node.position-base)
				return false
			if step >= 4000 and step < 7996 and a.has('shop_action'): seen[role+'/'+a.shop_action] = true
			if step == 8800 and a.node.position.distance_to(station)<2.5:
				print('Did not mingle: ',role)
				return false
		if city:
			for i in 6: live.resident(live.actors[key+'city/villager'+str(i)],.05)
			if step == 7900 and not seen.has('city/merchant1/serve') and not seen.has('city/merchant2/serve') and not seen.has('city/merchant3/serve'):
				print('No villagers served in the city')
				return false
		if step in [3990,4000,7990,8000]:
			var hint := live.interact(merchant.node.position,false)
			print(cell,' ',roundi(w._time*1440),' ',hint)
			if ('Trade with' in hint) != (step in [4000,7990]): return false
		if step == 4100:
			w.player.position = merchant.node.position+Vector3.BACK+Vector3.UP*.85
		if step == 4130:
			if (city or cell == Vector2i.ZERO) and DisplayServer.get_name() != 'headless': await render(merchant,city)
			if merchant.get('shop_action') != 'serve': return false
			if cell == Vector2i.ZERO:
				var wall:=Vector3i((merchant.node.position+Vector3.BACK*1.1).floor())
				var rd:Dictionary=w.regions[cell]
				var prior:=[]
				for y in 3:
					prior.append(WorldGen.block_at(rd,wall.x,wall.y+y,wall.z))
					WorldGen.set_block(rd,wall.x,wall.y+y,wall.z,Blocks.Id.STONE)
				if 'Trade with Merchant' in live.interact(merchant.node.position+Vector3.BACK*2.2,false):
					print('FAIL: trade through solid shop wall')
					return false
				for y in 3: WorldGen.set_block(rd,wall.x,wall.y+y,wall.z,prior[y])
			w._inventory.gold = 200
			# Use the same capsule center to feet conversion as the Interact binding.
			live.interact(w.player.global_position-Vector3.UP*.85,true)
			var panel = live.get_child(-1)
			if not panel is Living.Market: return false
			panel.choose(Blocks.Id.GLASS,true)
			panel.transact()
			panel.close()
			if w._inventory.count_of(Blocks.Id.GLASS)<1 or w._inventory.gold>=200: return false
			if w._inventory.shops[merchant.key].trust != 1: return false
			live.alarms[key] = live.clock+2
		if step == 4131:
			if merchant.get('shop_action','') != '' or not 'suspended' in live.interact(merchant.node.position,true): return false
			w.player.position = base
	var meeting:Vector3 = live.actors[key+'city/merchant1'].node.position if city else base+live.CONCERT.bard
	if merchant.node.position.distance_to(meeting)>3: return false
	w._time = .5
	merchant.node.position = merchant.home if city else base+live.Street.center(2)
	w.regions.erase(cell)
	live.resident(merchant,.05)
	if 'Trade with' in live.interact(merchant.node.position,false):
		print('Trade in unloaded shop')
		return false
	print('Actions ',seen.keys())
	for role in roles:
		if not seen.has(role+'/stock') or not seen.has(role+'/craft'): return false
	await create_timer(1.5).timeout
	w.queue_free()
	await process_frame
	await process_frame
	return true

# Generated actors and shop fittings; the region fixture has no terrain renderer.
func render(a:Dictionary,city:bool):
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = BoxMesh.new()
	floor_mesh.scale = Vector3(60,.2,60)
	floor_mesh.position = a.node.position-Vector3.UP*.1
	floor_mesh.material_override = StandardMaterial3D.new()
	floor_mesh.material_override.albedo_color = Color('91836c')
	root.add_child(floor_mesh)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = a.node.position+Vector3(1.45 if city else .16,1.55,3.1)
	camera.look_at(a.node.position+Vector3.UP*.98)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color('bcd7e6')
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = .6
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45,-35,0)
	light.light_energy = .78
	root.add_child(light)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment('APPDATA')+('/shop_city.png' if city else '/shop_town.png')
	assert(root.get_texture().get_image().save_png(path)==OK)
	print(path)
	for node in [camera,floor_mesh,light]: node.queue_free()