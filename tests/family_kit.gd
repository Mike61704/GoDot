extends SceneTree
const Decor = preload("res://scripts/furnishings.gd")
const Arena = preload("res://tests/building_kit.gd").Arena
const BASE = [Blocks.Id.PLANKS, Blocks.Id.STONE, Blocks.Id.COBBLESTONE, Blocks.Id.STONE_BRICKS,
	Blocks.Id.SANDSTONE, Blocks.Id.ASHLAR, Blocks.Id.BRICK, Blocks.Id.SMOOTH_STONE]

func _initialize(): run.call_deferred()

func run():
	var recipes := {}
	for rec in Recipes.hand_recipes(): recipes[int(rec.output.id)] = rec
	var world := Arena.new()
	root.add_child(world)
	var inv = world._inventory
	world.add_child(inv)
	inv.set_creative(false)
	for id in range(1200,1280):
		if not recipes.has(id):
			push_error("Missing recipe %d" % id)
			world.free()
			quit(1)
			return
		assert(Items.icon(id) != null and id in Decor.IDS)
		var recipe: Dictionary = recipes[id]
		var block: int = BASE[floori((id-1200)/10.0)]
		assert(recipe.inputs.size()==1 and int(recipe.inputs[0].id)==block)
		var cost: int = [3,1,1,3,3,4,2,2,2,1][id%10]
		var batch: int = [4,2,2,4,4,4,1,1,2,4][id%10]
		inv.add(block,cost)
		assert(Crafting.craft(inv,recipe)=="CRAFTED" and not inv.has(block) and inv.count_of(id)==batch)
		var state := {}
		var d := Decor.new()
		world.add_child(d)
		d.setup(world,state)
		d.turns = id%4
		assert(d.place(id,Vector3i.ZERO,Vector3.FORWARD,Vector3.ONE*10))
		var key := str(Vector3i.ZERO)
		var before: Transform3D = d.pieces[key].transform
		d.free()
		d = Decor.new()
		world.add_child(d)
		d.setup(world,JSON.parse_string(JSON.stringify(state)))
		d.mount(key)
		assert(before.is_equal_approx(d.pieces[key].transform))
		assert(not d.pieces[key].find_children("*","CollisionShape3D",true,false).is_empty())
		assert(d.take(key) and inv.count_of(id)==batch)
		inv.remove(id,batch)
		d.free()
	world.free()
	print("FAMILY_KIT_OK")
	quit()
