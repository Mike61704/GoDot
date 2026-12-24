extends 'res://tests/writ_live.gd'

const HELM=660

const ID='royal/beacons'

func audience():
	await approach(king,-1.75)
	for frame in 120:
		if 'King' in live.interact(w.player.position-Vector3.UP*.85,false): break
		await physics_frame
	await press(Bindings.key('interact'))
	return live.get_node('CharacterSheet')

func reboot():
	if paused: await press(KEY_ESCAPE)
	w.queue_free()
	await process_frame
	await process_frame
	await boot()

func run():
	await boot()
	var sheet=await audience()
	await capture('relic_offer')
	if not sheet.card.has_node('Prize') or live.writs.BOOK.beacons.get('item')!=HELM:
		print('RELIC_MISSING King offers only gold and XP')
		quit(1)
		return
	assert(sheet.card.get_node('Prize').texture==Items.icon(HELM))
	check_layout(sheet.card)
	await click(sheet.card.get_node('Accept'))
	await press(KEY_ESCAPE)
	await approach(board,2.1)
	await press(Bindings.key('interact'))
	assert(live.state.writs[ID].stage==1)
	await press(KEY_ESCAPE)
	var inv:PlayerInventory=w._inventory
	var entry:Dictionary=live.writs.BOOK.beacons
	inv.add(B.PLANKS,13)
	inv.add(116,5)
	inv.add(B.STONE,inv.TOTAL_SLOTS*inv.MAX_STACK)
	var slots:=inv.snapshot_slots()
	slots[-1].engraving={names=['Mira','Owen']}
	inv.restore_slots(slots)
	assert(not inv.fits(HELM,1))
	var gold:=inv.gold
	var xp:int=live.xp
	sheet=await audience()
	var packs:=inv.packs.duplicate(true)
	await click(sheet.card.get_node('Deliver'))
	assert('room' in sheet.journal.note and inv.snapshot_slots()==slots)
	assert(sheet.card.get_children().any(func(c): return c is Label and 'under seal' in c.text))
	assert(sheet.journal.receipt.is_empty())
	assert(inv.packs==packs and inv.gold==gold and live.xp==xp and not live.writs.paid(live,ID))
	assert(live.state.writs[ID].stage==1 and sheet.card.has_node('Deliver'))
	await capture('relic_full')
	assert(w._save_player())
	await reboot()
	inv=w._inventory
	assert(inv.snapshot_slots()==slots and inv.gold==gold and live.xp==xp)
	assert(live.state.writs[ID].stage==1 and inv.packs==packs)
	sheet=await audience()
	var src:Dictionary=sheet.journal.source
	var job:Dictionary=live.state.writs[ID]
	# Spend the last plank stack to make the only available slot.
	assert(inv.remove(B.PLANKS,inv.count_of(B.PLANKS)-12) and not inv.fits(HELM,1))
	slots=inv.snapshot_slots()
	w._inv_loaded=false
	var loading:String=live.writs.deliver(live,src,job)
	w._inv_loaded=true
	if not 'loading' in loading:
		print('RELIC_EARLY_HANDIN ',loading)
		quit(1)
		return
	assert(inv.snapshot_slots()==slots and inv.gold==gold and live.xp==xp and not live.writs.paid(live,ID))
	inv.set_creative(true)
	assert('Survival' in live.writs.deliver(live,src,job))
	inv.set_creative(false)
	assert(inv.snapshot_slots()==slots and inv.gold==gold and live.xp==xp and inv.ground_stacks.is_empty())
	var file:=inv._path()
	assert(DirAccess.make_dir_absolute(file+'.tmp')==OK)
	await click(sheet.card.get_node('Deliver'))
	assert('not be saved' in sheet.journal.note and inv.snapshot_slots()==slots)
	assert(inv.gold==gold and live.xp==xp and inv.packs==packs and not live.writs.paid(live,ID))
	assert(DirAccess.remove_absolute(file+'.tmp')==OK)
	# Preserve the pre-payment living file to model a torn pair of saves. Even
	# equipping the new item before a restart must not pay the receipt twice.
	var journal:String=live.path
	assert(live.save_store.read(journal).writs[ID].stage==1)
	live.path=journal+'.newer'
	await click(sheet.card.get_node('Deliver'))
	check_layout(sheet.card)
	await capture('relic_paid')
	assert(sheet.card.has_node('Prize') and not sheet.card.has_node('Deliver'))
	assert('Already' in live.writs.deliver(live,src,job))
	assert(inv.count_of(HELM)==1 and inv.gold==gold+entry.gold and live.xp==xp+entry.xp)
	assert(inv.count_of(B.PLANKS)==0 and inv.packs==packs)
	assert(inv.snapshot_slots()[-1].engraving==slots[-1].engraving)
	if not sheet.card.has_node('EquipPrize'):
		print('RELIC_EQUIP_MISSING')
		quit(1)
		return
	if w.player.touch_mode: await tap(sheet.card.get_node('EquipPrize'))
	else: await pad(JOY_BUTTON_A)
	assert(sheet.page=='Equipment' and inv.equipped.get('head')==HELM and not inv.has(HELM))
	assert(live.armor_rating()==4 and live.resist(true)==6)
	await capture('relic_helm')
	assert(w._save_player())
	assert(live.save_store.read(live.path).writ_done.has(ID))
	assert(live.save_store.read(journal).writs.has(ID))
	await reboot()
	inv=w._inventory
	sheet=await audience()
	assert(live.state.writ_done.has(ID) and not live.state.writs.has(ID))
	assert('Already' in live.writs.deliver(live,sheet.journal.source,job))
	assert(not inv.has(HELM) and inv.equipped.head==HELM and inv.gold==gold+entry.gold and live.xp==xp+entry.xp)
	assert(inv.snapshot_slots()[-1].engraving==slots[-1].engraving)
	await press(KEY_ESCAPE)
	assert(live.armor_rating()==4 and live.resist(true)==6)
	# A damaged journal must not create another claim key for the same prize.
	var stale:=job.duplicate(true)
	stale.id=ID+'/copy'
	if live.writs.valid(stale):
		print('RELIC_DUPLICATE_KEY ',stale.id)
		quit(1)
		return
	stale.id=ID
	stale.stage=2
	assert(not live.writs.valid(stale))
	await reboot()
	inv=w._inventory
	assert(inv.gold==gold+entry.gold and live.xp==xp+entry.xp)
	assert(inv.equipped.head==HELM and not inv.has(HELM) and live.state.writ_done.has(ID))
	print('RELIC_REPLAY_OK older journal / equipped receipt / second reboot')
	w.queue_free()
	await process_frame
	await process_frame
	print('WRIT_RELICS_OK full / save failure / spend to fit / duplicate / reboot')
	quit()
