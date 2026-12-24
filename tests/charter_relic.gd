extends 'res://tests/writ_arms.gd'
## Compare the same contact on the same orc, with the original sword as control.
const Skills = preload('res://scripts/skill_paths.gd')
const KIT = {664:'head',665:'weapon',666:'weapon',667:'chest'}
const STATS = {664:'5 armor',665:'14 dmg',666:'16 dmg',667:'12 armor'}

func put_on(panel,id:int):
	var slot:String=KIT[id]
	await click(panel.card.get_node('Slot_'+slot))
	var list:ItemList=panel.card.get_node('Pack')
	var index:=-1
	for i in list.item_count:
		if list.get_item_metadata(i)==id: index=i
	assert(index>=0)
	var row:=list.get_item_text(index)
	var width:=list.get_theme_font('font').get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	print('CHARTER_STAT ',row,' width=',width)
	assert(width<=306 and STATS[id] in row and list.get_item_icon(index)==Items.icon(id))
	list.select(index)
	list.grab_focus()
	await press(KEY_ENTER)
	await process_frame
	var tip:String=panel.card.get_node('Slot_'+slot).tooltip_text
	assert(STATS[id] in tip and Items.item_name(id) in tip)
	if id in [664,665]:
		var saving:String='-2 MP' if id==664 else '-3 MP'
		assert(saving in row and saving+' per cast' in tip)
		if id==665: assert('Rune sword' in tip)
	assert(w._inventory.equipped.get(slot)==id and not w._inventory.has(id))
	assert(panel.portrait.hero.get_children().any(func(p): return p is MeshInstance3D and p.mesh==Gear.model(id)))
	return true

func spell_trial():
	live.state.conjuration={joined=true,level=1}
	assert(live.arcana.learn(live,'heal'))
	live.health=8
	live.mana=14
	assert(not live.arcana.cast(live,'heal') and live.health==8 and live.mana==14)
	live.mana=15
	assert(live.arcana.cast(live,'heal') and live.health==14 and live.mana==0)
	assert(not live.arcana.cast(live,'heal') and live.mana==0)
	assert(Skills.mana_cost(live,0)==0 and Skills.mana_cost(live,5)==1)
	assert(live.conjure.profile(live).mana_cost==30)
	# The equipped sword still discounts a spellbook held in a hotbar slot.
	var inv:PlayerInventory=w._inventory
	assert(inv.add(580)==1 and inv.select_item(580))
	w._magic.tick(live,0.0)
	assert('10 mana' in w._magic.prompt)
	live.mana=10
	assert(w._magic.cast(live,580) and live.mana==0 and w._magic.bolts.size()==1)
	assert(not w._magic.cast(live,580) and w._magic.bolts.size()==1)
	inv.select_slot(8)
	print('CHARTER_HEAL_OK 14 refused; 15 spent; +6 HP; summon 30; Sunfire 10')
	return true

func restart():
	assert(w._save_player())
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	live.set_physics_process(false)

func run():
	root.size=Vector2i(1280,720)
	var missing:=[]
	for id in KIT:
		if not Items.exists(id) or not Gear.model(id) or not Items.icon(id): missing.append(id)
	if missing:
		print('CHARTER_RELIC_ART_MISSING ',missing)
		quit(1)
		return
	await boot()
	live.set_physics_process(false)
	await approach(Vector3(139.5,95,141.5),.5)
	for i in 20: await physics_frame
	var inv:PlayerInventory=w._inventory
	inv._reset_slots()
	inv.select_slot(8)
	assert(inv.add(663)==1 and inv.wear('weapon',663))
	await strike(663,'slash',13,'charter_before')
	for id in KIT: assert(inv.add(id)==1)
	assert(Skills.mana_cost(live,25)==25)
	for id in [664,667]:
		assert(inv.select_item(id))
		for i in 5: await physics_frame
		assert(w._arm_view._held.get_child(0).mesh==Gear.model(id))
		await capture('charter_held_'+str(id))
	inv.select_slot(8)
	await press(Bindings.key('character'))
	var panel=live.get_node('CharacterSheet')
	assert(await put_on(panel,664))
	assert(Skills.mana_cost(live,25)==23 and live.armor_rating()==5 and live.resist(true)==8)
	assert(await put_on(panel,665))
	await capture('charter_mage')
	await press(KEY_ESCAPE)
	assert(inv.has(663) and inv.active_item()==665 and live.attack_power(665)>live.attack_power(663))
	await strike(665,'slash',14,'charter_glyphwake')
	assert(spell_trial())
	await restart()
	inv=w._inventory
	assert(inv.equipped=={head=664,weapon=665} and inv.has(663) and Skills.mana_cost(live,25)==20)
	assert(inv.count_of(666)==1 and inv.count_of(667)==1 and live.armor_rating()==5)
	await press(Bindings.key('character'))
	panel=live.get_node('CharacterSheet')
	assert(await put_on(panel,667))
	assert(await put_on(panel,666))
	await capture('charter_plate')
	await press(KEY_ESCAPE)
	assert(live.armor_rating()==17 and live.resist()==51 and live.resist(true)==20)
	assert(Skills.mana_cost(live,25)==23 and inv.wear('head',0) and Skills.mana_cost(live,25)==25)
	assert(live.armor_rating()==12 and live.resist()==36 and live.resist(true)==12)
	await strike(666,'slash',16,'charter_redress')
	for magic in [false,true]:
		live.health=20
		live.hurt_until=0
		live.damage(15,'Trial',Vector3.INF,magic)
		assert(live.health==(7 if magic else 10))
	await restart()
	inv=w._inventory
	assert(inv.equipped=={chest=667,weapon=666} and inv.count_of(665)==1 and inv.count_of(664)==1)
	assert(live.armor_rating()==12 and live.attack_power(inv.active_item())==16)
	assert(inv.wear('weapon',665) and Skills.mana_cost(live,25)==22)
	assert(inv.wear('head',664) and Skills.mana_cost(live,25)==20)
	live.level=4
	live.state.skill_paths={'4':'Mage'}
	assert(Skills.mana_cost(live,25)==15 and Skills.mana_cost(live,10)==1)
	w.queue_free()
	await process_frame
	await process_frame
	print('CHARTER_RELIC_OK K / equipped LMB / spell cost / armor / two reboots')
	quit()