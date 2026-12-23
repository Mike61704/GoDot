extends SceneTree

const Living = preload("res://scripts/living_world.gd")
const Sites = preload("res://scripts/realm_sites.gd")
const B = Blocks.Id

class Fixture extends Node3D:
	var _cfg_seed := 1337
	var _day := 1
	var _time := .4
	var regions := {}
	var _inventory := PlayerInventory.new()
	var player := CharacterBody3D.new()
	var player_held_by_stream := false
	var folder := "user://realm_test_"+str(Time.get_ticks_usec())
	func _seed_save_dir() -> String: return folder
	func get_block_world(x:int,y:int,z:int) -> int:
		# Character-only fixtures create an empty arena without calling setup().
		if regions.is_empty(): return B.AIR
		return WorldGen.block_at(regions[Vector2i.ZERO],x,y,z)
	func setup() -> void:
		add_child(_inventory)
		add_child(player)
		regions[Vector2i.ZERO] = WorldGen.generate_region(_cfg_seed,0,0)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w := Fixture.new()
	root.add_child(w)
	w.setup()
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var site := Sites.plan(live.gen,0,0)
	var base := Vector3(site.center)+Vector3(.5,1,.5)
	var h:int = site.center.y
	assert(w.get_block_world(149,h,128)==B.PLANKS)
	assert(w.get_block_world(149,h-1,128)==B.WATER)
	for n in 10:
		assert(w.get_block_world(167+n,h-n,128)==B.COBBLESTONE)
		assert(w.get_block_world(167+n,h-n+1,128)==B.AIR)
	live.populate(base)
	assert(live.actors.size()>=12)
	var merchant = live.actors["(0, 0)/merchant"]
	var inv = w._inventory
	inv.add(B.LOG,12)
	assert(live.economy.trade(live,merchant.key,"merchant",B.LOG,false,12)=="")
	assert(live.economy.trade(live,merchant.key,"merchant",B.GLASS,true,2)=="")
	assert(live.economy.trade(live,merchant.key,"merchant",B.GLASS,true,1)=="")
	assert(inv.count_of(B.GLASS)>=3)
	assert(inv.shops[merchant.key].trust==3)
	w._time = .9
	live.resident(merchant,.1)
	assert(merchant.goal!=merchant.home)
	live.wilderness(base,true)
	var enemies := 0
	for a in live.actors.values():
		if a.group=="enemy": enemies+=1
		if a.group=="animal": live.wildlife(a,base,.016)
	assert(enemies>0)
	var plate := base+Vector3(51,-9,0)
	live.populate(plate)
	assert(live.health==15)
	var chest := plate+Vector3(3,0,0)
	assert("Defeat" in live.interact(chest,true))
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = plate+Vector3(0,1,-2)
	cam.look_at(live.actors["(0, 0)/warden"].node.position+Vector3.UP)
	assert(not live.strike(cam,.2,true))
	assert(live.actors["(0, 0)/warden"].hp>=100)
	for i in 60: live.strike(cam,4,true)
	assert(not live.actors.has("(0, 0)/warden"))
	live.interact(chest,true)
	assert(inv.count_of(B.DIAMOND_ORE)>0)
	live.free()
	live = Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.populate(plate)
	assert(live.health==15 and inv.shops[merchant.key].trust==3)
	assert(not live.actors.has("(0, 0)/loot") and not live.actors.has("(0, 0)/warden"))
	DirAccess.remove_absolute(live.path)
	DirAccess.remove_absolute(w.folder)
	print("REALMS_OK")
	quit()