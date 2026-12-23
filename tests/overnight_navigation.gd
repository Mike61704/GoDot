extends SceneTree
# Edit a flat yard while actors pursue the same goal: no clipping or stale routes.
const Living = preload("res://scripts/living_world.gd")
const Fixture = preload("res://tests/realms_test.gd").Fixture
const START := Vector3(.5, 0, .5)
const END := Vector3(5.5, 0, .5)
const DT := .04

class Yard extends Fixture:
	var edits := {}
	func get_block_world(x:int, y:int, z:int) -> int:
		return Blocks.Id.STONE if y < 0 or edits.has(Vector3i(x,y,z)) else Blocks.Id.AIR

	func wall(height:int, span:int, gap := 999) -> void:
		edits.clear()
		for z in range(-span, span+1):
			if z == gap: continue
			for y in height: edits[Vector3i(2,y,z)] = true

var yard := Yard.new()
var live := Living.new()
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, label:String, evidence:Variant) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label, " ", evidence)

func spawn_actor(kind:String, start := START, goal := END) -> Dictionary:
	var key := "yard/" + kind
	live.add_actor(key, "town" if kind == "merchant" else "animal", kind, start)
	var a:Dictionary = live.actors[key]
	a.goal = goal
	return a

func traverse(a:Dictionary, label:String, mode:String) -> void:
	var radius := .28 if a.group == "town" else .36
	var safe := true
	var crossing := Vector3.INF
	var p:Vector3 = a.node.position
	for i in 200:
		live.clock += DT
		live.walk(a, DT, 3)
		p = a.node.position
		if p.x+radius > 2 and p.x-radius < 3:
			if crossing == Vector3.INF: crossing = p
			for z in range(floori(p.z-radius), floori(p.z+radius)+1):
				if yard.edits.has(Vector3i(2, floori(p.y), z)): safe = false
		if p.distance_to(END) <= .45: break
	var ok := p.distance_to(END) <= .45 and crossing != Vector3.INF
	match mode:
		"blocked": ok = crossing == Vector3.INF and p.x <= 2-radius
		"step": ok = ok and crossing.y == 1
		"around": ok = ok and crossing.y == 0 and (crossing.z < -2 or crossing.z > 3)
		"gate": ok = ok and floori(crossing.z) == 1 and crossing.y == 0
	check(ok and safe, label, ["first overlap", crossing, "end", p, "clear", safe])

func doors() -> void:
	yard.edits.clear()
	live.dress_square("yard", Vector3(32,0,32))
	var house = live.homes.yard
	for index in [0,1]:
		var door:Dictionary = house.doors[index]
		var entry:Vector3 = house.position + door.point
		var inward := Vector3.BACK * signf(door.point.z)
		var plane := entry - inward*.32
		var a := spawn_actor("chicken", plane-inward*1.6, plane+inward*1.6)
		for cycle in 6:
			var direction := inward if cycle%2 == 0 else -inward
			a.goal = plane + direction*1.6
			for opened in [false,true]:
				door.manual = opened
				var ok := true
				for i in 60:
					live.clock += DT
					house.tick(DT,.4,yard.player.position)
					live.walk(a,DT,2)
					var offset:Vector3 = a.node.position-plane
					if door.open != opened or (not opened and offset.dot(direction) > -.419): ok = false
				var pos:Vector3 = a.node.position
				if opened: ok = ok and pos.distance_to(a.goal) <= .45
				check(ok, "door %d cycle %d open=%s" % [index,cycle,opened], pos-plane)
		door.manual = false
		live.remove_actor(a.key)
		for i in 40: house.tick(DT,.4,yard.player.position)
		var seller := spawn_actor("merchant", plane-inward*3, plane+inward*3)
		for cycle in 4:
			var direction := inward if cycle%2 == 0 else -inward
			seller.goal = plane + direction*3
			var valid:bool = not door.open
			var opened_once := false
			for i in 130:
				live.clock += DT
				live.walk(seller,DT,2)
				house.tick(DT,.4,yard.player.position)
				opened_once = opened_once or door.open
				if seller.node.position.distance_to(plane) < .34 and not door.open: valid = false
			var arrived:bool = seller.node.position.distance_to(seller.goal) <= .45
			check(valid and opened_once and arrived and not door.open,
				"merchant auto door %d cycle %d" % [index,cycle], [seller.node.position-plane,door.timer])
		live.remove_actor(seller.key)

func run() -> void:
	yard.folder = "user://overnight_nav_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(yard)
	yard.add_child(yard.player)
	yard.add_child(yard._inventory)
	yard.add_child(live)
	live.set_physics_process(false)
	for kind in ["merchant","dog","deer"]:
		for height in [1,2]:
			yard.wall(height,2)
			var actor := spawn_actor(kind)
			traverse(actor, "%s wall %d" % [kind,height], "step" if height == 1 else "around")
			live.remove_actor(actor.key)
		yard.wall(2,32)
		var a := spawn_actor(kind)
		traverse(a,kind+" sealed","blocked")
		yard.wall(2,32,1)
		traverse(a,kind+" reopened offset gate","gate")
		live.remove_actor(a.key)
	doors()
	var save_path := live.path
	var folder := yard.folder
	yard.free()
	if FileAccess.file_exists(save_path): DirAccess.remove_absolute(save_path)
	if DirAccess.dir_exists_absolute(folder): DirAccess.remove_absolute(folder)
	print("OVERNIGHT_NAV checks=",checks," failures=",failures)
	quit(1 if failures else 0)
