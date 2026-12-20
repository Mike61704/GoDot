extends SceneTree

var player := CharacterBody3D.new()
var world = self
var homes := {}
var state := {}
var saves := 0
var snapshot := ""
var edits := {}
var message := ""

var clear_sight := true

func unobstructed(_from:Vector3,_to:Vector3) -> bool:
	return clear_sight

func save() -> void:
	saves += 1
	snapshot = JSON.stringify(state)

func say(text:String) -> void:
	message = text

func get_block_world(x:int,y:int,z:int) -> int:
	return edits.get(Vector3i(x,y,z), Blocks.Id.STONE if y == 29 else Blocks.Id.AIR)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var path := "res://scripts/royal_beds.gd"
	assert(ResourceLoader.exists(path), "Missing royal bed interaction")
	var beds = load(path)
	var village := Node3D.new()
	root.add_child(village)
	root.add_child(player)
	homes["castle"] = village
	village.position = Vector3(-120.5,24,67.5)
	var guest := Vector3(3,6,-4)
	var king := guest + Vector3.RIGHT * 2
	village.set_meta("royal_beds", {"guest":guest, "king":king})
	assert(beds.hint(self,true) == "" and beds.spawn(self) == null)
	player.position = village.to_global(guest) + Vector3(-1,.85,0)
	clear_sight = false
	assert(beds.hint(self,true) == "", "No claims through castle walls")
	clear_sight = true
	edits[Vector3i(village.to_global(guest).floor())] = Blocks.Id.STONE
	beds.hint(self,true)
	assert(saves == 0 and state.is_empty())
	edits.clear()
	assert(beds.hint(self,false).contains(OS.get_keycode_string(Bindings.key("interact"))))
	assert(state.is_empty() and saves == 0)
	beds.hint(self,true)
	assert(saves == 1 and message.contains("Respawn"))
	state = JSON.parse_string(snapshot)
	assert(beds.spawn(self).is_equal_approx(player.position + Vector3.UP * .01))
	beds.hint(self,true)
	assert(saves == 1)
	var first:Vector3 = beds.spawn(self)
	player.position = village.to_global(king) + Vector3.UP * .85
	assert(beds.hint(self,true).to_lower().contains("king"), "King's bed is reserved")
	assert(saves == 1 and beds.spawn(self) == first)
	var other := guest + Vector3.BACK * 7
	village.get_meta("royal_beds")["guest_west"] = other
	player.position = village.to_global(other) + Vector3(-1,.85,0)
	beds.hint(self,true)
	assert(saves == 2 and beds.spawn(self).is_equal_approx(player.position + Vector3.UP * .01))
	state = JSON.parse_string(snapshot)
	homes.clear() # Town dressing has streamed out, but terrain remains.
	var at := Vector3i(player.position.floor())
	edits[at + Vector3i.UP] = Blocks.Id.STONE
	assert(not beds.spawn(self).is_equal_approx(player.position + Vector3.UP * .01), "Do not respawn into a low ceiling")
	var base := Vector3i(village.to_global(other).floor())
	for x in range(-3,4):
		for z in range(-3,4):
			edits[base + Vector3i(x,0,z)] = Blocks.Id.WATER
	assert(beds.spawn(self) == null)
	edits.clear()
	edits[base + Vector3i.DOWN] = -1
	assert(beds.spawn(self) == null, "Unloaded or missing support")
	edits.clear()
	for bad in [null, [], [1,2,"x"], [INF,30,5], [0,-20,0]]:
		state.royal_bed = bad
		assert(beds.spawn(self) == null)
	state = JSON.parse_string(snapshot)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	wall.position = player.position
	root.add_child(wall)
	await physics_frame
	await physics_frame
	var alternate = beds.spawn(self)
	assert(alternate is Vector3 and not alternate.is_equal_approx(player.position + Vector3.UP * .01), "Avoid physical furniture")
	assert(saves == 2)
	print("ROYAL_BEDS_OK")
	quit()
