extends 'res://tests/writ_field.gd'
## Real Character and board entry, with the game paused. Pass -- --touch for the mobile canvas.
const FILTERS := ['All','Easy','Medium','Hard','Legendary']

func snapshot(tag:String):
	var path:=OS.get_environment('CHARTER_VIEW')
	if path.is_empty() or DisplayServer.get_name()=='headless': return
	for i in 4: await RenderingServer.frame_post_draw
	assert(DirAccess.make_dir_recursive_absolute(path)==OK)
	var image:=root.get_texture().get_image()
	var file:=path.path_join('%s_%d.png'%[tag,image.get_width()])
	assert(image.save_png(file)==OK)
	print('CHARTER_CAPTURE ',file)

func choose(b:Button):
	if w.player.touch_mode: await tap(b)
	else: await click(b)

func board_sheet():
	await visit(board,2.1)
	if w.player.touch_mode: await zone('interact')
	else: await press(Bindings.key('interact'))
	return live.get_node('CharacterSheet')

func shows(card:Control,part:String) -> bool:
	return card.get_children().any(func(c): return c is Label and part in c.text)

func inspect_offer(card:Control,q:Dictionary):
	var entry:Dictionary=live.writs.BOOK[q.kind]
	assert(shows(card,entry.title) and card.has_node('Accept'))
	assert(shows(card,'%d gold'%entry.gold) and shows(card,'%d XP'%entry.xp))
	if entry.has('item'):
		assert(Items.royal(entry.item) and shows(card,Items.item_name(entry.item)), 'Missing earned gear for '+q.id)
		assert(card.has_node('Prize') and card.get_node('Prize').texture!=null, 'Missing reward art for '+q.id)
		assert(shows(card,' dmg') or shows(card,' armor'), 'Missing equipment stats for '+q.id)
	if q.has('channel'):
		assert(shows(card,q.issuer) and shows(card,q.channel.capitalize()))
		if not entry.has('item'): assert(shows(card,'Reward'),'Unlabeled reward for '+q.id)
		assert(shows(card,'Week %d'%(1+int(q.id.get_slice('/',2)))))
		assert(shows(card,FILTERS[int(q.tier)+1]),'Missing difficulty for '+q.id)
	check_layout(card)

func audit(card:Control):
	check_layout(card)
	var controls=w.get_node_or_null('TouchControls')
	for b in card.get_children():
		if not b is Button: continue
		var bounds:Rect2=b.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,b.size)
		assert(root.get_visible_rect().encloses(bounds),str(b.name)+' clipped')
		if controls: assert(not controls.zones.back.intersects(bounds),'Back covers '+str(b.name))
		for other in card.get_children():
			if b==other or not (other is Label or other is Button): continue
			assert(not b.get_rect().intersects(other.get_rect()),str(b.name)+' overlaps '+other.text)

func check_pad(card:Control,source:Dictionary):
	await pad(JOY_BUTTON_DPAD_UP)
	assert(card.get_node('OffersAll').has_focus())
	for level in 4:
		await pad(JOY_BUTTON_DPAD_RIGHT)
		await pad(JOY_BUTTON_A)
		var selected:String='Offers'+FILTERS[level+1]
		assert(card.get_node(selected).has_focus())
		var available:Array=live.writs.offers(live,source,level)
		if available.is_empty():
			assert(not card.has_node('Accept'))
			continue
		inspect_offer(card,available.front())
		await pad(JOY_BUTTON_DPAD_DOWN)
		assert(card.get_node('Accept').has_focus())
		await pad(JOY_BUTTON_DPAD_UP)
		assert(card.get_node(selected).has_focus(),'D-pad lost '+selected)
	await choose(card.get_node('OffersAll'))

const SIZES := [Vector2i(577,360),Vector2i(1920,1080),Vector2i(2880,1920),Vector2i(1280,720)]

func resize(size:Vector2i):
	root.size=size
	for i in 4: await process_frame
	assert(root.size==size)

func sizes(card:Control,source:Dictionary):
	for size in SIZES:
		await resize(size)
		await choose(card.get_node('OffersAll'))
		await pad(JOY_BUTTON_DPAD_DOWN)
		assert(card.get_node('Accept').has_focus())
		audit(card)
		await snapshot('offers')
		await check_pad(card,source)
		for i in FILTERS.size():
			var id:String='Offers'+FILTERS[i]
			await choose(card.get_node(id))
			assert(card.get_node(id).has_focus())
			var filtered:Array=live.writs.offers(live,source,i-1)
			if filtered.is_empty():
				assert(not card.has_node('Accept'))
			else:
				inspect_offer(card,filtered.front())
			audit(card)
			assert(live.writs.active(live).is_empty())
		await snapshot('legendary')
		print('CHARTER_SIZE ',root.size,' logical=',root.get_visible_rect().size,' touch=',w.player.touch_mode)

func run():
	root.size=Vector2i(1280,720)
	await boot()
	await visit(king,-1.75)
	if w.player.touch_mode: await zone('interact')
	else: await press(Bindings.key('interact'))
	var court=live.get_node('CharacterSheet')
	assert(not court.card.has_node('OffersAll') and court.card.get_node('Accept').has_focus())
	await press(KEY_ESCAPE)
	var sheet=await board_sheet()
	var card:Control=sheet.card
	assert(card.get_node('Accept').has_focus())
	for label in FILTERS:
		if not card.has_node('Offers'+label):
			print('CHARTER_FILTER_MISSING ',label)
			quit(1)
			return
	var source:Dictionary=sheet.journal.source
	var offers:Array=live.writs.offers(live,source)
	assert(offers.size()>1 and offers.front()==live.writs.offer(live,source))
	for q in offers:
		inspect_offer(card,q)
		await choose(card.get_node('Next'))
	await sizes(card,source)
	# Use an actual supply order from the board so the fixture can run with
	# different rotations without assuming a specific tier has stock.
	var supply:Dictionary={}
	for q in offers:
		if q.has('channel') and not q.has('field') and not live.writs.BOOK[q.kind].needs.is_empty():
			supply=q
			break
	assert(not supply.is_empty(),'Need one board supply offer')
	await choose(card.get_node('OffersAll'))
	for i in offers.find(supply): await choose(card.get_node('Next'))
	await choose(card.get_node('Accept'))
	assert(live.writs.active(live).size()==1 and live.wayfinder.tracked(live)=='writ/'+supply.id)
	assert(card.has_node('Deliver') and not card.has_node('Accept'))
	await choose(card.get_node('OffersAll'))
	assert(card.has_node('Accept'),'All should jump to the first remaining offer')
	assert(card.has_node('ActiveJobs'),'One jump back to a local turn-in')
	await choose(card.get_node('ActiveJobs'))
	assert(card.has_node('Deliver') and sheet.journal.selected==supply.id)
	await press(KEY_ESCAPE)
	await reboot()
	if w.player.touch_mode: await zone('character')
	else: await press(Bindings.key('character'))
	sheet=live.get_node('CharacterSheet')
	card=sheet.card
	for size in SIZES:
		await resize(size)
		await snapshot('character')
		assert('1' in card.get_node('Journal').text,'Character must signal active work')
		await choose(card.get_node('Journal'))
		audit(card)
		await snapshot('tracked')
		if size!=SIZES.back(): await choose(card.get_node('Equipment'))
	assert(sheet.journal.selected==supply.id and card.get_node('Track').has_focus())
	assert(not card.has_node('OffersAll') and not card.has_node('Deliver'))
	await press(KEY_ESCAPE)
	var crown:=await open_job('beacons',true)
	if w.player.touch_mode: await zone('character')
	else: await press(Bindings.key('character'))
	sheet=live.get_node('CharacterSheet')
	card=sheet.card
	for i in 4: await pad(JOY_BUTTON_DPAD_RIGHT)
	assert(card.get_node('Journal').has_focus())
	await pad(JOY_BUTTON_A)
	assert(sheet.journal.selected==crown.id)
	await choose(card.get_node('Previous'))
	assert(sheet.journal.selected==supply.id)
	await choose(card.get_node('Equipment'))
	await choose(card.get_node('Journal'))
	assert(sheet.journal.selected==crown.id,'Ordinary entry must return to the tracked writ')
	await press(KEY_ESCAPE)
	sheet=await board_sheet()
	card=sheet.card
	assert(card.has_node('Deliver') and live.state.writs[crown.id].stage==1)
	var other:int=(int(supply.tier)+1)%4
	await choose(card.get_node('Offers'+FILTERS[other+1]))
	if card.has_node('Accept'): await choose(card.get_node('Previous'))
	assert(card.has_node('Deliver') and shows(card,live.writs.BOOK[supply.kind].title))
	var entry:Dictionary=live.writs.BOOK[supply.kind]
	var inv:PlayerInventory=w._inventory
	var gold:int=inv.gold
	for need in entry.needs: inv.remove(need[0],inv.count_of(need[0]))
	await choose(card.get_node('Deliver'))
	assert(card.has_node('Deliver') and inv.gold==gold and not sheet.journal.note.is_empty())
	for need in entry.needs: inv.add(need[0],need[1])
	await pad(JOY_BUTTON_A)
	assert(inv.gold==gold+entry.gold and live.writs.paid(live,supply.id))
	assert(not card.has_node('Deliver') and shows(card,entry.ending))
	audit(card)
	await choose(card.get_node('Chronicle'))
	audit(card)
	assert(shows(card,FILTERS[int(supply.tier)+1]) and shows(card,entry.ending))
	assert(not card.has_node('OffersAll') and not card.has_node('Accept'))
	await snapshot('chronicle')
	await choose(card.get_node('BackToJobs'))
	assert(inv.gold==gold+entry.gold)
	if w.player.touch_mode: await zone('back')
	else: await pad(JOY_BUTTON_B)
	assert(not paused)
	var touch:bool=w.player.touch_mode
	await stop_world()
	print('CHARTER_JOURNAL_OK touch=',touch)
	quit()
