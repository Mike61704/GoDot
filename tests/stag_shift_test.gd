extends SceneTree

const Realms = preload("res://tests/realms_test.gd")
const KEY = "(0, 0)/"

class Guest extends CharacterBody3D:
	var touch_mode := false
	var inventory_open := false
	func release_capture(): pass
	func resume_capture(): pass

class World extends Realms.Fixture:
	var _lmb_held := false
	func _cancel_world_input(): _lmb_held = false
	var blocked := Vector3i.ZERO
	func get_block_world(x:int,y:int,z:int) -> int:
		if Vector3i(x,y,z)==blocked: return Blocks.Id.STONE
		return super.get_block_world(x,y,z)
	var _cols := {}
	var hud := GameHUD.new()

func _initialize():
	run.call_deferred()

func run():
	var w := World.new()
	w.player.free()
	w.player = Guest.new()
	root.add_child(w)
	w.setup()
	w._time = .04
	var live := Realms.Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var base := Vector3(Realms.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	var inn := base+live.Street.center(1)
	w.player.position = inn+Vector3(0,.85,-.64)
	live.populate(inn)
	await physics_frame
	await physics_frame
	var feet := w.player.position-Vector3.UP*.85
	var hint := live.interact(feet,false)
	print("Night: ",hint," actors=",live.actors.size())
	if "Bartender" not in hint:
		push_error("No overnight trade across the Red Stag counter")
		quit(1)
		return
	w.blocked = Vector3i((inn+Vector3(0,1,-1.65)).floor())
	assert("Bartender" not in live.interact(feet,false))
	w.blocked = Vector3i.ZERO
	live.alarms[KEY] = 2.0
	assert("suspended" in live.interact(feet,true) and not paused)
	live.alarms.clear()
	live.interact(feet,true)
	var panel = live.get_child(-1)
	assert(paused and panel.key == KEY+"innkeeper" and panel.role == "innkeeper")
	w._inventory.gold = 1000
	var id:int = panel.selected
	var stock:int = panel.wear.stock[str(id)]
	panel.transact()
	assert(panel.wear.stock[str(id)]==stock-1 and w._inventory.gold<1000)
	panel.close()
	var runner = live.actors[KEY+"server"]
	var bartender = live.actors[KEY+"tap"]
	var captured := false
	var carrying := false
	for hour in [.04,.33,.54,.76,.94]:
		w._time = hour
		assert("Bartender" in live.interact(feet,false))
		var served := {}
		for frame in 400:
			live.clock += .05
			var before:Vector3 = runner.node.position
			for a in live.actors.values():
				if a.has("stag"): live.resident(a,.05)
			assert(runner.node.position.distance_to(before)<.13)
			assert(bartender.node.visible and bartender.node.task==1 and not bartender.sleeping)
			if runner.activity=="Bringing drinks" and runner.get("meal")!=null and runner.meal.visible: carrying = true
			if runner.get("shop_action")=="serve":
				var pos:Vector3 = runner.node.position-inn
				assert(absf(pos.x)>1.4 and pos.z<.7 and pos.z>.1)
				var guest = live.actors[KEY+("dinerWest" if pos.x<0 else "dinerEast")]
				if guest.activity=="Supper" and guest.meal.visible:
					served[signf(pos.x)] = true
					if not captured and DisplayServer.get_name()!="headless":
						await capture(w,live,inn)
						captured = true
		if served.size()!=2:
			push_error("No service at both occupied tables at "+str(hour))
			quit(1)
			return
	assert(carrying,"No drink carried in transit")
	w.blocked = Vector3i((inn+Vector3(1.78,0,.43)).floor())
	for frame in 240:
		live.clock += .05
		live.resident(runner,.05)
		assert(Vector3i(runner.node.position.floor())!=w.blocked)
	w.blocked = Vector3i.ZERO
	# Place stone while serving east: block next pickup, current return, then crossing.
	for offset in [Vector3(-1,0,-.64),Vector3(1,0,-.64),Vector3(0,0,.20)]:
		for frame in 400:
			live.clock += .05
			live.resident(runner,.05)
			if runner.get("shop_action")=="serve" and runner.side==1: break
		assert(runner.get("shop_action")=="serve" and runner.side==1)
		w.blocked = Vector3i((inn+offset).floor())
		var open_side := -1 if offset.x>0 else 1
		if not check_service(live,runner,inn,[open_side]):
			push_error("No fresh service with stone at %s; stalled in %s" % [offset,runner.phase_name])
			quit(1)
			return
		w.blocked = Vector3i.ZERO
		if not check_service(live,runner,inn,[-1,1]):
			push_error("Both tables did not recover after removing stone at "+str(offset))
			quit(1)
			return
	var region = w.regions[Vector2i.ZERO]
	w.regions[Vector2i.ZERO] = null
	live.resident(runner,.05)
	assert(not runner.node.visible)
	w.regions[Vector2i.ZERO] = region
	live.resident(runner,.05)
	assert(runner.node.visible)
	live.populate(base+Vector3.RIGHT*107)
	assert(not live.actors.has(KEY+"server") and not live.actors.has(KEY+"tap"))
	live.populate(inn)
	assert("Bartender" in live.interact(feet,false))
	await create_timer(1.6).timeout
	w.hud.free()
	w.queue_free()
	await process_frame
	await process_frame
	print("STAG_SHIFT_OK")
	quit()

func check_service(live,runner,inn:Vector3,pending:Array) -> bool:
	for frame in 400:
		var before:Vector3 = runner.node.position
		var guest = live.actors[KEY+("dinerEast" if runner.side>0 else "dinerWest")]
		var previous:float = guest.drink_until
		live.clock += .05
		live.resident(runner,.05)
		var pos:Vector3 = runner.node.position
		assert(runner.node.visible and live.clear_body(pos,.29) and pos.distance_to(before)<.09)
		if guest.drink_until>previous:
			assert(pos.distance_to(inn+Vector3(1.78*runner.side,0,.43))<.02)
			pending.erase(runner.side)
			if pending.is_empty(): return true
	return false

func capture(w,live,inn:Vector3):
	live.label.hide()
	for z in range(4,6):
		for x in range(7,9):
			var part := MeshInstance3D.new()
			part.mesh = WorldRoot.build_column_geometry(w.regions[Vector2i.ZERO],x,z).mesh
			root.add_child(part)
	live.homes[KEY].tick(1,.04,inn)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = inn+Vector3(0,1.65,3.85)
	cam.look_at(inn+Vector3(0,1,0))
	for frame in 8: await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("user://stag-service.png")
	assert(root.get_texture().get_image().save_png(path)==OK)
	print(path)
