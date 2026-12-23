extends SceneTree

const Spells = preload('res://scripts/player_magic.gd').SPELLS

const StableTest = preload('res://tests/castle_stable_test.gd')
const Live = preload('res://scripts/living_world.gd')

func _initialize(): run.call_deferred()

func click(b:Button):
	assert(b.focus_mode==Control.FOCUS_ALL and b.is_visible_in_tree())
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = b.get_global_rect().get_center()
		event.pressed = down
		root.push_input(event,true)

func pad(button:JoyButton, states := [true,false]):
	for down in states:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)

func run():
	var econ = preload('res://scripts/economy.gd').new()
	var guild: Array = econ.data.shops.get('mage', [])
	for id in Spells.keys()+[582,583,585,634,635,636]:
		if float(id) not in guild or float(id) in econ.data.shops.healer:
			push_error('Missing guild equipment or misplaced apothecary spell: '+str(id))
			quit(1)
			return
	for id in [577.0,578.0]: assert(id in econ.data.shops.healer)
	print('GUILD_STOCK_OK')
	var w := StableTest.Fixture.new()
	root.add_child(w)
	w.player.free()
	w.player = StableTest.Guest.new()
	var cam := Camera3D.new()
	cam.name = 'Camera3D'
	w.player.add_child(cam)
	cam.position.y = .72
	w.setup()
	var live = Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	var inv := w._inventory
	var base := Vector3(Live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	var point: Vector3 = base + Vector3(30,0,18.5)
	w.player.position = point + Vector3.UP*.85
	live.populate(point)
	live.mage_hall.tick(live,point)
	await physics_frame
	assert(live.mage_hall.near_master(live))
	assert('Guild' in live.interact(point,false))
	var interact := InputEventKey.new()
	interact.keycode = KEY_F
	interact.pressed = true
	root.push_input(interact,true)
	assert(paused and w.player.inventory_open and not w.player.captured())
	var panel = live.get_node('Merchant')
	live.guild_shop.open(live)
	assert(live.get_node('Merchant')==panel and paused)
	var card: Control = panel.card
	var button := card.get_node('Join') as Button
	assert(not live.conjure.profile(live).joined and not button.disabled)
	inv.gold = 0
	click(card.get_node('Item580'))
	click(card.get_node('Deal'))
	assert(not inv.has(580) and panel.feedback.text=='Not enough gold')
	inv.gold = 5000
	inv.add(1,inv.TOTAL_SLOTS*64)
	click(card.get_node('Deal'))
	assert(not inv.has(580) and inv.gold==5000 and 'pack' in panel.feedback.text)
	inv.remove(1,inv.count_of(1))
	click(card.get_node('Item580'))
	await capture('mage_shop')
	pad(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner()==panel.deal)
	pad(JOY_BUTTON_BACK,[true])
	assert(root.get_node('GraphicsBoot/PadInput/Guide').visible)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_LEFT)
	pad(JOY_BUTTON_BACK,[false])
	assert(not inv.has(580) and inv.gold==5000,'Guide must block purchases')
	assert(root.gui_get_focus_owner()==panel.deal,'Guide must block merchant navigation')
	var cfg := SettingsStore.current()
	var old_key := Bindings.key('interact')
	cfg['keys/interact'] = KEY_ENTER
	pad(JOY_BUTTON_A)
	cfg['keys/interact'] = old_key
	assert(paused and panel.active,'A confirms, not the remapped Interact shortcut')
	assert(inv.has(580) and inv.gold==4725)
	assert('Sold out' in panel.deal.text)
	click(card.get_node('Deal'))
	assert(inv.count_of(580)==1 and inv.gold==4725 and 'stock' in panel.feedback.text)
	click(card.get_node('Armory'))
	click(card.get_node('Item582'))
	click(card.get_node('Deal'))
	assert(inv.has(582) and inv.gold==3775)
	click(button)
	assert(live.conjure.profile(live).joined and 'Grimoire' in button.text)
	await capture('mage_armory')
	w.player.position += Vector3.RIGHT*10
	click(card.get_node('Item583'))
	click(card.get_node('Deal'))
	assert(not inv.has(583) and inv.gold==3775 and not paused and w.player.captured())
	await process_frame
	live.guild_shop.open(live)
	assert(not paused)
	w.player.position = point + Vector3.UP*.85
	# A refund must not remove the bond or allow repeat training against the same foe.
	live.state.conjuration.xp = 1
	live.state.conjuration.trained = ['patrol:42']
	live.state.conjuration.day = w._day
	assert(live.arcana.learn(live,'heal'))
	live.guild_shop.open(live)
	panel = live.get_node('Merchant')
	var reset := panel.card.get_node('Retrain') as Button
	click(reset)
	assert(live.arcana.rank(live,'heal')==1)
	click(reset)
	assert(live.arcana.rank(live,'heal')==1 and not panel.card.get_node('Refund').visible)
	click(reset)
	click(panel.card.get_node('Refund'))
	assert(live.arcana.rank(live,'heal')==0 and live.arcana.points(live)==3 and inv.gold==3775)
	var disk = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	assert(disk.get('arcana',{}).is_empty() and disk.conjuration.joined)
	assert(disk.conjuration.xp==1 and disk.conjuration.trained==['patrol:42'] and disk.conjuration.day==w._day)
	print('GUILD_REFUND_SAVED_OK')
	assert('Grimoire' in panel.card.get_node('Join').text)
	click(panel.card.get_node('Join'))
	await process_frame
	assert(paused and w.player.inventory_open and not live.has_node('Merchant'))
	var back := InputEventKey.new()
	back.keycode = KEY_ESCAPE
	back.pressed = true
	root.push_input(back,true)
	await process_frame
	assert(not paused and w.player.captured())
	live.guild_shop.open(live)
	panel = live.get_node('Merchant')
	old_key = Bindings.key('character')
	cfg['keys/character'] = KEY_ENTER
	if not await buy_and_sell(panel,inv):
		quit(1)
		return
	var key := InputEventKey.new()
	key.keycode = Bindings.key('character')
	key.pressed = true
	root.push_input(key,true)
	cfg['keys/character'] = old_key
	assert(paused and live.has_node('CharacterSheet'))
	var sheet = live.get_node('CharacterSheet')
	assert(sheet.page=='Conjuration')
	sheet.close()
	assert(not paused and not w.player.inventory_open and w.player.captured())
	await process_frame
	live.free()
	var restored = Live.new()
	w.add_child(restored)
	restored.set_physics_process(false)
	assert(restored.conjure.profile(restored).joined)
	print('GUILD_SHOP_OK')
	w.free()
	quit()

func buy_and_sell(panel,inv:PlayerInventory):
	var card: Control = panel.card
	assert(card.has_node('Sell'),'Guild needs a Sell tab for casting items')
	var gold := inv.gold
	var stock: int = panel.stock.stock['581']
	var cost: int = panel.live.economy.price(panel.stock,581,true)
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_A)
	assert(panel.active and inv.count_of(581)==1 and inv.gold==gold-cost)
	assert(panel.stock.stock['581']==stock-1)
	pad(JOY_BUTTON_DPAD_LEFT)
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_DPAD_UP)
	assert(root.gui_get_focus_owner()==card.get_node('Spells'))
	pad(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner()==card.get_node('Armory'))
	pad(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner()==card.get_node('Sell'))
	pad(JOY_BUTTON_A)
	assert(panel.page=='Sell' and panel.rows.size()==6)
	for id in Spells: assert(card.has_node('Item'+str(id)))
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_DPAD_RIGHT)
	assert(panel.selected==581 and panel.deal.text.begins_with('Sell'))
	await capture('mage_sell')
	pad(JOY_BUTTON_A)
	assert(not inv.has(581) and inv.gold==gold-cost+100 and panel.stock.stock['581']==stock)
	pad(JOY_BUTTON_A)
	assert(panel.feedback.text=='Not enough items' and inv.gold==gold-cost+100)
	for id in [574,575]:
		click(card.get_node('Spells'))
		click(card.get_node('Item'+str(id)))
		click(panel.deal)
		assert(inv.count_of(id)==1 and panel.stock.stock[str(id)]==0)
		gold = inv.gold
		click(card.get_node('Sell'))
		click(card.get_node('Item'+str(id)))
		click(panel.deal)
		assert(not inv.has(id) and inv.gold==gold+300 and panel.stock.stock[str(id)]==1)
	return true

func capture(tag:String):
	if DisplayServer.get_name() == 'headless': return
	await RenderingServer.frame_post_draw
	var path := 'user://%s_%d.png' % [tag,root.size.x]
	assert(root.get_texture().get_image().save_png(path)==OK)
	print(ProjectSettings.globalize_path(path))
