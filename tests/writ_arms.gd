extends 'res://tests/writ_live.gd'
## Use an isolated kit for repeatable hit and resistance measurements. Mission tests
## separately drive the King and check that the grant itself survives a reboot.
const Gear=preload('res://scripts/frontier_assets.gd')
const PRIZES={660:'beacons',661:'bowyers',662:'sealbreak',663:'toll'}
const SLOTS={660:'head',661:'weapon',662:'chest',663:'weapon'}

func guard_catalog():
	var inv:=PlayerInventory.new()
	inv.ensure_ready()
	var ordinary:=Items.common_ids()
	var icons:=[]
	var models:=[]
	var earned:=PRIZES.keys()+[664,665,666,667]
	for id in Items.catalog_ids():
		assert(Items.royal(id)==earned.has(id) and (id in ordinary)==not earned.has(id))
	for row in Recipes.menu_recipes(): assert(not earned.has(int(row.output.id)))
	for id in PRIZES:
		assert(Items.royal(id) and inv.gear_slot(id)==SLOTS[id] and inv.tier(id)==5)
		assert(Items.icon(id) and Items.icon(id) not in icons)
		assert(Gear.model(id) and Gear.model(id) not in models)
		icons.append(Items.icon(id))
		models.append(Gear.model(id))
		var fake:Dictionary={recipe='counterfeit',output={id=id,count=1,label=Items.item_name(id)},inputs=[{id=B.LOG,count=1}]}
		assert('royal' in Recipes.error_for(fake))
		inv.add(B.LOG)
		for mode in [false,true]:
			inv.set_creative(mode)
			var before:=inv.snapshot_slots()
			assert(not Crafting.can_craft(inv,fake) and Crafting.max_batches(inv,fake,0)==0)
			assert(Crafting.craft(inv,fake)=='REFUSED_INPUT' and inv.snapshot_slots()==before)
		inv.pick(202)
		inv.pick(id)
		assert(inv.selected_id()==202)
		var payload:=inv.save_data()
		payload.picks={'0':id}
		inv.load_data(payload)
		assert(inv.selected_id()!=id and not inv.has(id))
		inv.set_creative(false)
		assert(inv.add(id)==1 and not inv.wear('feet',id) and inv.has(id))
		var econ=live.economy
		for role in econ.data.shops:
			assert(id not in econ.sale_ids(inv,role) and not econ.data.shops[role].has(float(id)))
			assert(econ.price({},id,true)==0 and econ.price({},id,false)==0)
	inv.rewards['test']={marks=['one']}
	var copy:=inv.save_data()
	inv.rewards.test.marks.append('two')
	inv.load_data(copy)
	copy.rewards.test.marks.clear()
	assert(inv.rewards.test.marks==['one'])
	inv.free()
	var mirror:=PlayerInventory.new()
	mirror.ensure_ready()
	mirror.add(661)
	mirror.set_creative(true)
	assert(mirror.active_item()==0)
	assert(mirror.hotbar_display()[0]=={id=0,count=0} and mirror.selected_count()==0)
	mirror.pick(202)
	assert(mirror.active_item()==202)
	mirror.reset_pick()
	assert(mirror.active_item()==0)
	mirror.set_creative(false)
	assert(mirror.active_item()==661 and mirror.selected_count()==1)
	assert(mirror.wear('weapon',661))
	mirror.add(B.STONE,mirror.MAX_STACK*mirror.TOTAL_SLOTS)
	var full:=mirror.snapshot_slots()
	assert(not mirror.draw_equipped() and mirror.snapshot_slots()==full and mirror.equipped.weapon==661)
	full[3]={}
	mirror.restore_slots(full)
	mirror.set_creative(true)
	assert(not mirror.draw_equipped() and mirror.selected_index()==0)
	mirror.set_creative(false)
	assert(mirror.draw_equipped() and mirror.selected_index()==3 and mirror.snapshot_slots()==full)
	mirror.free()

func kit(sheet,id:int):
	var slot:String=SLOTS[id]
	await click(sheet.card.get_node('Slot_'+slot))
	var list:ItemList=sheet.card.get_node('Pack')
	var index:=-1
	for i in list.item_count:
		if list.get_item_metadata(i)==id: index=i
	assert(index>=0)
	var row:=list.get_item_text(index)
	var fit:float=list.get_theme_font('font').get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	assert(fit<=306,row)
	var stat:String={660:'4 armor',661:'1.5/s',662:'10 armor',663:'2.0/s'}[id]
	if not stat in row:
		print('RELIC_COMPARE_MISSING ',row)
		quit(1)
		return
	list.select(index)
	list.grab_focus()
	await press(KEY_ENTER)
	await process_frame
	assert(w._inventory.equipped.get(slot)==id and not w._inventory.has(id))

func strike(id:int,style:String,expected:int,tag:String):
	var inv:PlayerInventory=w._inventory
	assert(inv.active_item()==id)
	var cam:Camera3D=w.player.get_node('Camera3D')
	var at:Vector3=w.player.position+Vector3(0,-.85,-2.45)
	live.add_actor('target','enemy','orc',at)
	var a:Dictionary=live.actors.target
	a.hp=100
	a.max_hp=100
	var aim:Vector3=live.body_bounds(a).get_center()-cam.global_position
	w.player.view_yaw=atan2(-aim.x,-aim.z)
	w.player.view_pitch=asin(aim.normalized().y)
	for i in 6: await physics_frame
	assert(w._arm_view._held_id==id and w._swing.style==style)
	var part:MeshInstance3D=w._arm_view._held.get_child(0)
	assert(part.mesh==Gear.model(id))
	var local:=part.transform
	await capture(tag)
	var press_event:=InputEventMouseButton.new()
	press_event.button_index=MOUSE_BUTTON_LEFT
	press_event.pressed=true
	root.push_input(press_event,true)
	for i in 45:
		await physics_frame
		assert(part.transform==local)
		if a.hp<100: break
	press_event.pressed=false
	root.push_input(press_event,true)
	print('RELIC_STRIKE ',Items.item_name(id),' ',w._swing.style,' ',100-a.hp,' at ',w._swing.elapsed())
	assert(a.hp==100-expected and a.get('guard_assist',false) and w._swing.struck)
	if DisplayServer.get_name()!='headless':
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png('user://'+tag+'_contact.png')==OK)
	for i in 45: await physics_frame
	assert(a.hp==100-expected and not w._swing.is_swinging() and part.transform==local)
	live.remove_actor('target')

func drop_and_return():
	var inv:PlayerInventory=w._inventory
	var index:=-1
	for i in inv.HOTBAR_SIZE:
		if inv.hotbar_display()[i].id==661: index=i
	assert(index>=0)
	inv.select_slot(index)
	w.player.view_yaw=0
	w.player.view_pitch=-.35
	for i in 4: await physics_frame
	await press(Bindings.key('inventory'))
	var move:=InputEventMouseMotion.new()
	move.position=w.hud._panel_slots[27+index].bg.get_global_rect().get_center()
	root.push_input(move,true)
	await process_frame
	await press(Bindings.key('guard'))
	assert(inv.ground_stacks.size()==1 and inv.ground_stacks[0].id==661 and not inv.has(661))
	await press(KEY_ESCAPE)
	assert(w._save_player())
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	inv=w._inventory
	assert(not inv.has(661) and inv.ground_stacks.size()==1 and inv.equipped.weapon==663)
	var drop:ItemDrop=w._drops[0]
	assert(drop.item_id==661 and drop.get_node('ItemMesh').get_child(0).mesh==Gear.model(661))
	await approach(drop.position,.5)
	for i in 180:
		await physics_frame
		if inv.has(661): break
	assert(inv.count_of(661)==1 and inv.ground_stacks.is_empty() and inv.equipped.weapon==663)
	assert(w._save_player())
	print('RELIC_DROP_OK bag Q / reload / pickup')

func run():
	root.size=Vector2i(1280,720)
	await boot()
	for id in PRIZES:
		if live.writs.BOOK[PRIZES[id]].get('item')!=id:
			print('RELIC_CHAIN_GAP ',PRIZES[id])
			quit(1)
			return
	guard_catalog()
	var inv:PlayerInventory=w._inventory
	# Freeze AI to isolate one noncritical LMB hit per target, never a guard assist.
	live.set_physics_process(false)
	await approach(Vector3(139.5,95,141.5),.5)
	for i in 20: await physics_frame
	inv._reset_slots()
	inv.add(660)
	inv.add(661)
	inv.add(662)
	inv.add(663)
	inv.add(B.LOG,3)
	inv.select_slot(8)
	await press(Bindings.key('character'))
	var sheet=live.get_node('CharacterSheet')
	for id in [660,662,661]: await kit(sheet,id)
	await capture('relic_kit')
	await press(KEY_ESCAPE)
	assert(live.armor_rating()==14 and live.resist()==42 and live.resist(true)==16)
	assert(live.attack_power(661)>live.attack_power(565) and live.attack_power(663)>live.attack_power(582))
	await strike(661,'axe',15,'relic_axe')
	await press(Bindings.key('character'))
	sheet=live.get_node('CharacterSheet')
	await kit(sheet,663)
	assert(inv.count_of(661)==1)
	await capture('relic_blade_kit')
	await press(KEY_ESCAPE)
	await strike(663,'slash',13,'relic_blade')
	for magic in [false,true]:
		live.health=20
		live.hurt_until=0
		live.damage(12,'Trial',Vector3.INF,magic)
		assert(live.health==(10 if magic else 13))
	inv.gold=90
	live.hurt_until=0
	live.damage(1000,'Trial')
	assert(inv.packs.size()==1 and inv.packs[0].recovery and inv.gold==45)
	assert(inv.has(661) and inv.equipped.weapon==663 and not inv.has(B.LOG))
	assert(w._save_player())
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	inv=w._inventory
	assert(inv.equipped=={head=660,chest=662,weapon=663} and inv.count_of(661)==1)
	assert(inv.packs.size()==1 and inv.packs[0].recovery and inv.gold==45)
	var location:Vector3=live.Packs.at(inv.packs[0])
	await approach(location,.5)
	await press(Bindings.key('interact'))
	assert(inv.packs.is_empty() and inv.gold==90 and inv.count_of(B.LOG)==3 and inv.count_of(661)==1)
	await drop_and_return()
	w.queue_free()
	await process_frame
	await process_frame
	print('WRIT_ARMS_OK royal only / equipped LMB / plate / ward / recovery')
	quit()
