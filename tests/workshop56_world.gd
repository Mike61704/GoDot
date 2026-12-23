extends "res://tests/kiln_world.gd"
## Start with real block drops; place, use, reload, obstruct and recover each station.

func run():
	w.streaming=false
	w._save_base='user://use_'+str(Time.get_ticks_usec())
	w.rd=preload('res://tests/mesher_test.gd')._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	var inv=PlayerInventory.new()
	inv.save_path_override=w._seed_save_dir().path_join('player_save.json')
	w.add_child(inv)
	w._inventory=inv
	w._inv_loaded=true
	inv.ensure_ready()
	w.player=preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive=true
	w.player.position=Vector3(8.5,9.85,9)
	w.add_child(w.player)
	w.hud=GameHUD.new()
	w.hud.setup(w,w.player)
	w.add_child(w.hud)
	w.hud.attach_inventory(inv)
	var live=preload('res://scripts/living_world.gd').new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	preload('res://scripts/mini_map.gd').attach(w)
	var d=live.decor
	var cam=w.player.get_node('Camera3D')
	var key=str(Cell)
	for x in range(5,12):
		for z in range(4,10): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	await physics_frame
	inv.set_creative(false)
	var rows := {}
	for r in Recipes.menu_recipes(): rows[int(r.output.id)] = r
	# Seven logs make 28 planks; three more make the Bloomery and well charcoal.
	inv.add(Blocks.Id.LOG, 10)
	inv.add(Blocks.Id.STONE, 24)
	inv.add(Blocks.Id.IRON_ORE, 7)
	inv.add(307, 2) # two more iron drops with copper byproducts
	inv.add(638, 2)
	inv.add(Blocks.Id.DIAMOND_ORE, 3)
	inv.add(Blocks.Id.COAL_ORE, 5)
	inv.add(Blocks.Id.SAND, 1)
	inv.add(311, 1)
	for i in 7: assert(Crafting.craft(inv, rows[Blocks.Id.PLANKS]) == "CRAFTED")
	for id in [100, 100, 504, 505]: assert(Crafting.craft(inv, rows[id]) == "CRAFTED")
	var before := inv.snapshot_slots()
	for id in [637, 506]:
		assert(Crafting.craft(inv, rows[id]) == "REFUSED_INPUT" and before == inv.snapshot_slots())
	var oven := Vector3i(6,9,6)
	inv.select_item(505)
	assert(d.place(505,oven,Vector3.FORWARD,w.player.position))
	var kiln := preload("res://scripts/kiln.gd")
	for i in 3:
		assert(kiln.start(live,str(oven),Blocks.Id.LOG,Blocks.Id.PLANKS)=="")
		kiln.tick(live,12)
		assert(kiln.claim(live,str(oven))=="")
	for id in [637,540,610,616]: assert(Crafting.craft(inv, rows[id]) == "CRAFTED")
	var bloom := Vector3i(10,9,6)
	inv.select_item(637)
	assert(d.place(637,bloom,Vector3.FORWARD,w.player.position))
	# A fuel smelts four ore, but refining one iron into steel takes its own fuel.
	var batches := {Blocks.Id.IRON_ORE:7, 307:2, 638:2, 302:1}
	for ingredient in batches:
		assert(kiln.start(live,str(bloom),ingredient,Blocks.Id.COAL_ORE,batches[ingredient])=="")
		kiln.tick(live,kiln.duration(ingredient,batches[ingredient]))
		assert(kiln.claim(live,str(bloom))=="")
	assert(inv.count_of(302) == 8 and inv.count_of(309) == 2 and inv.has(310) and not inv.has(Blocks.Id.COAL_ORE))
	assert(Crafting.craft(inv,rows[506]) == "CRAFTED")
	assert(inv.count_of(302) == 3 and not inv.has(Blocks.Id.STONE) and not inv.has(Blocks.Id.PLANKS))
	for id in [504,506,610,616]:
		inv.select_item(id)
		assert(d.place(id,Cell,Vector3.FORWARD,w.player.position))
		await physics_frame
		var item: MeshInstance3D = d.pieces[key]
		cam.look_at(item.global_transform * item.mesh.get_aabb().get_center())
		var panel: CraftPanel = w.hud._craft
		if id in [504,506]:
			press(Bindings.key("interact"))
			assert(panel.is_open() and w.player.inventory_open)
			assert(panel._cards[panel._sel].r.requires == id and not panel._craft_btn.disabled)
			press(KEY_ESCAPE)
			assert(not panel.is_open())
		live.save()
		d.stream(Vector3(200,0,0))
		await physics_frame
		assert(Crafting.Workshop.target(w,inv) == 0)
		live.state = JSON.parse_string(FileAccess.get_file_as_string(live.path))
		d.setup(w,live.state)
		d.stream(w.player.position)
		await physics_frame
		assert(Crafting.Workshop.target(w,inv) == id)
		if id == 504:
			for part in [542,543]: assert(Crafting.craft(inv,rows[part],w) == "CRAFTED")
		if id == 506:
			assert(not rows.has(302), "Anvil must not smelt iron")
			for i in 3: assert(Crafting.craft(inv,rows[304],w) == "CRAFTED")
			assert(Crafting.craft(inv,rows[105],w) == "CRAFTED")
		var product: int = {504:205,506:103,610:556,616:Blocks.Id.WATER}[id]
		for y in range(9,13): WorldGen.set_block(w.rd,8,y,7,Blocks.Id.STONE)
		assert(Crafting.craft(inv,rows[product],w) == "REFUSED_STATION")
		for y in range(9,13): WorldGen.set_block(w.rd,8,y,7,Blocks.Id.AIR)
		if id in [610,616]:
			press(Bindings.key("craft"))
			assert(panel.is_open() and w.player.inventory_open)
			panel._switch_station("all")
			panel._filter.text = Items.item_name(product) + " " + Items.item_name(id)
			panel._apply_filter(panel._filter.text)

			assert(panel._cards[panel._sel].r.output.id == product and not panel._craft_btn.disabled)
			panel._craft_btn.pressed.emit()
			assert(inv.has(product))
			press(KEY_ESCAPE)
		else:
			assert(Crafting.craft(inv,rows[product],w) == "CRAFTED")
		assert(d.take(key))
		assert(Crafting.craft(inv,rows[product],w) == "REFUSED_STATION")
		await physics_frame
	live.save()
	assert(inv.load_from_disk() and inv.has(205) and inv.has(103) and inv.has(105))
	assert(inv.has(556) and inv.has(Blocks.Id.WATER) and inv.count_of(543) == 1)
	assert(not inv.has(302) and not inv.has(309) and not inv.has(310) and not inv.has(301))
	print("WORKSHOP56_WORLD_OK")
	w.free()
	quit()
