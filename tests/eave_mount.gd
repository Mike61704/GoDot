extends SceneTree

const Decor = preload('res://scripts/furnishings.gd')
const Gear = preload('res://scripts/frontier_assets.gd')
const WALL := Vector3i(58,98,94)
const PLAYER := Vector3(55,97,94)

const Arena = preload('res://tests/building_kit.gd').Arena
class Shelter extends Arena:
	var blocks := {WALL: Blocks.Id.PLANKS}
	func get_block_world(x:int,y:int,z:int):
		return blocks.get(Vector3i(x,y,z),Blocks.Id.AIR)

func _initialize(): run.call_deferred()

func run():
	if not Items.exists(721) or Items.item_name(721) != "Slate Eaves":
		push_error("Missing regular Slate Eaves")
		quit(1)
		return
	var groups = preload("res://scripts/craft_groups.gd")
	assert(groups.section(721) == "roofing" and Items.icon(721) != null)
	var recipe := {}
	for row in Recipes.menu_recipes():
		if row.output.id == 721: recipe = row
	assert(not recipe.is_empty() and recipe.station == "hand" and "slate eves" in groups.keywords(recipe))
	var host := Shelter.new()
	root.add_child(host)
	host.add_child(host._inventory)
	var decor := Decor.new()
	host.add_child(decor)
	var state := {'furniture': {str(WALL+Vector3i.UP): [598,58.5,99,94.5,0.]}}
	decor.setup(host,state)
	decor.stream(PLAYER)
	await physics_frame
	var face := Vector3i.LEFT
	var cell := WALL+face
	host._inventory.add(Blocks.Id.PLANKS)
	host._inventory.add(Blocks.Id.STONE)
	assert(Crafting.craft(host._inventory, recipe) == "CRAFTED")
	assert(host._inventory.count_of(721) == 1 and not host._inventory.count_of(Blocks.Id.STONE) and not host._inventory.count_of(Blocks.Id.PLANKS))
	if not decor.preview(721,cell,Vector3.RIGHT,PLAYER,face):
		push_error('West eave rejected beside supported slate roof')
		quit(1)
		return
	var preview := decor.ghost.transform
	assert(decor.place(721,cell,Vector3.RIGHT,PLAYER,face))
	var item:MeshInstance3D = decor.pieces[str(cell)]
	assert(item.transform.is_equal_approx(preview) and item.mesh == decor.ghost.mesh)
	var brace := false
	for v in item.mesh.get_faces():
		var point:Vector3 = item.transform*v
		if is_equal_approx(point.x,58.) and point.y<98.6: brace=true
	assert(brace, 'Need timber seated into the wall below the slate course')
	assert(decor.box_for(decor.records[str(cell)]).is_equal_approx(AABB(Vector3(cell),Vector3.ONE)))
	assert(host._inventory.count_of(721)==0)
	assert(decor.occupied(cell) and not decor.preview(721,cell,Vector3.RIGHT,PLAYER,face))
	var saved = JSON.parse_string(JSON.stringify(state))
	decor.free()
	decor = Decor.new()
	host.add_child(decor)
	decor.setup(host,saved)
	decor.stream(PLAYER)
	assert(decor.pieces[str(cell)].transform.is_equal_approx(preview))
	assert(decor.pieces[str(cell)].mesh.get_aabb().size.is_equal_approx(Vector3.ONE))
	assert(decor.take(str(WALL+Vector3i.UP)))
	assert(decor.supports(WALL))
	assert(not decor.supports(cell+Vector3i.DOWN), 'Wall eave should not lock the air or blocks below it')
	assert(decor.take(str(cell)))
	assert(not decor.supports(WALL) and host._inventory.count_of(721)==1)
	await physics_frame
	await physics_frame
	for id in [721,843,828,833,838]:
		if id!=721: host._inventory.add(id)
		for normal:Vector3i in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
			cell = WALL+normal
			var look := -Vector3(normal)
			decor.turns=0
			assert(decor.preview(id,cell,look,PLAYER,normal))
			assert(decor.eave_snapped())
			preview=decor.ghost.transform
			decor.turns=1
			assert(decor.preview(id,cell,look,PLAYER,normal))
			assert(preview.is_equal_approx(decor.ghost.transform))
			var high := 0.
			var low := 0.
			for v in decor.ghost.mesh.get_faces():
				var point:Vector3 = preview*v-Vector3(WALL)-Vector3(.5,0,.5)
				var run := point.dot(Vector3(normal))
				if run < .51: high=maxf(high,point.y)
				if run > 1.49: low=maxf(low,point.y)
			assert(high>.99 and low<.18 and low>.1)
			host.blocks.erase(WALL)
			assert(not decor.preview(id,cell,look,PLAYER,normal),'Stale ghost after removing wall')
			assert(not decor.place(id,cell,look,PLAYER,normal))
			host.blocks[WALL]=-1
			assert(not decor.place(id,cell,look,PLAYER,normal),'Unloaded support')
			host.blocks[WALL]=Blocks.Id.PLANKS
			host.blocks[cell]=Blocks.Id.STONE
			assert(not decor.place(id,cell,look,PLAYER,normal))
			host.blocks.erase(cell)
			assert(not decor.place(id,cell,look,Vector3(cell),normal))
			assert(host._inventory.count_of(id)==1)
			assert(decor.place(id,cell,look,PLAYER,normal))
			assert(decor.take(str(cell)))
			await physics_frame
			await physics_frame
		cell=WALL+Vector3i.UP
		assert(decor.place(id,cell,Vector3.RIGHT,PLAYER))
		assert(decor.pieces[str(cell)].mesh==Gear.model(id))
		assert(decor.take(str(cell)))
		await physics_frame
		await physics_frame
	print('EAVE_MOUNT_OK')
	quit()
