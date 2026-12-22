extends SceneTree
## Real sheet with disposable profiles; no world, personal saves or service writes.
const Sheet = preload('res://scripts/character_sheet.gd')
const Skills = preload('res://scripts/skill_paths.gd')
const SIZES := [Vector2i(577,360), Vector2i(1280,720), Vector2i(1920,1080)]

class Hero:
	var world := {'player':self,'_inventory':PlayerInventory.new(),'_lmb_held':true}
	var hud := Label.new()
	var label := Label.new()
	var inventory_open := false
	var touch_mode := false
	var state := {}
	var services := {}
	func _get(key): return services.get(key)
	var stats := {}
	var level := 10
	var xp := 182
	var threshold := 350
	var health := 16
	var max_health := 20
	var mana := 80
	var max_mana := 100
	func release_capture(): pass
	func resume_capture(): pass
	func points(): return 0
	func armor_rating(): return 0
	func resist(_spell := false): return 0
	func attack_power(_id): return 1
	func save(): pass

class Companion:
	var data := {}
	var learned := []
	func profile(_live): return data
	func command(_live,mode:String):
		data.stay = mode!='Follow'
		data.guard = mode=='Guard'
		return true
	func learn(_live,key:String):
		if not data.points or key not in ['fangs','hide','spirit']: return false
		learned.append(key)
		data[key] += 1
		data.points -= 1
		return true

func pad(button:JoyButton, states := [true,false]):
	for down in states:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func companions():
	hero.services.horse_ride = Companion.new()
	hero.services.wolf_friend = Companion.new()
	hero.touch_mode = true
	await tap('Companions')
	assert('Stable' in text() and 'Use   Lasso' in text() and 'Use   Offer' in text())
	hero.touch_mode = false
	var horse = hero.services.horse_ride
	var wolf = hero.services.wolf_friend
	horse.data = {'name':'Bracken','level':2,'xp':112,'threshold':240,'speed':8.5,'jump':2,'tied':true,'saddled':true}
	wolf.data = {'name':'Ash','level':4,'xp':43,'threshold':120,'hp':22,'max_hp':28,'armor':3,'points':3,'fangs':1,'hide':0,'spirit':1,'stay':false}
	await tap('Equipment')
	await tap('Slot_head')
	assert(root.gui_get_focus_owner() == sheet.card.get_node('Slot_head'), 'equipment lost focus')
	await tap('Equipment')
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner() == sheet.card.get_node('Companions'))
	await pad(JOY_BUTTON_A)
	if 'Bracken' not in text() or 'Ash' not in text():
		printerr('PARTY_SHEET_FAIL missing owned profiles')
		finish(1)
		return false
	assert('8.5' in text() and '112 / 240' in text() and '22 / 28' in text())
	await pad(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner().name == 'Order_Follow')
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	assert(wolf.data.stay and not wolf.data.guard and wolf.data.points==3)
	await pad(JOY_BUTTON_DPAD_LEFT)
	await pad(JOY_BUTTON_A)
	assert(not wolf.data.stay)
	await pad(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner().name == 'Train_fangs')
	await pad(JOY_BUTTON_BACK,[true])
	assert(root.get_node('GraphicsBoot/PadInput/Guide').visible)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_BACK,[false])
	assert(wolf.learned.is_empty() and wolf.data.points == 3,'Guide must block training')
	assert(root.gui_get_focus_owner().name == 'Train_fangs','Guide must block sheet navigation')
	for i in SIZES.size():
		root.size = SIZES[i]
		await capture('companions')
		if wolf.data.points == 1: assert('1 wolf points' not in text())
		if not i:
			var cfg := SettingsStore.current()
			var old_key := Bindings.key('character')
			cfg['keys/character'] = KEY_ENTER
			await pad(JOY_BUTTON_A)
			cfg['keys/character'] = old_key
			assert(paused and wolf.learned==['fangs'],'A trains, not the remapped Character shortcut')
		else: await tap('Train_' + ['fangs','hide','spirit'][i])
		assert(wolf.learned.size() == i+1 and root.gui_get_focus_owner() != null)
	assert(wolf.learned == ['fangs','hide','spirit'])
	assert(sheet.card.get_node('Train_fangs').disabled)
	await tap('Train_fangs')
	assert(wolf.learned.size() == 3)
	wolf.data.points = 1
	wolf.data.fangs = 3
	horse.data.threshold = 0
	wolf.data.armor = true
	await tap('Companions')
	assert('Max level' in text() and 'On' in text())
	assert(sheet.card.get_node('Train_fangs').disabled and not sheet.card.get_node('Train_hide').disabled)
	assert('damage' in text() and 'recovery' in text() and 'RMB' in text())
	assert('opens its pack' in text())
	hero.world._inventory.set_creative(true)
	await tap('Companions')
	for dim in SIZES:
		root.size = dim
		await capture('creative_pack')
	assert('Wolf pack' in text() and 'Survival only' in text() and 'opens its pack' not in text())
	hero.world._inventory.set_creative(false)
	return true

class Guild:
	var data := {'joined':false,'level':4,'xp':3,'threshold':5,'selected':'Spirit Knight','cooldown':0.0,'mana_cost':35,'duration':22,'unlocked':['Spirit Knight','Spectral Beast','Ghost Monster']}
	var attempts := 0
	var allowed := false
	func profile(_live): return data
	func choose(_live,key:String):
		if key not in data.unlocked: return false
		data.selected = key
		return true
	func cast(live):
		attempts += 1
		if not allowed: return false
		live.mana -= data.mana_cost
		return true

func conjuration():
	var guild := Guild.new()
	hero.services.conjure = guild
	await tap('Conjuration')
	assert('wizard' in text() and not sheet.card.has_node('Cast'))
	guild.data.joined = true
	guild.data.capacity = 2
	guild.data.active = 0
	guild.data.cooldown = 2.5
	await tap('Conjuration')
	if not sheet.card.has_node('Cast'):
		printerr('PARTY_SHEET_FAIL no spell action')
		finish(1)
		return false
	assert(sheet.card.get_node('Cast').disabled and '3s' in text())
	guild.data.cooldown = 0.0
	hero.mana = 34
	await tap('Conjuration')
	assert(sheet.card.get_node('Cast').disabled and '35' in text())
	hero.mana = 35
	guild.data.active = 2
	guild.data.cooldown = 2.0
	await tap('Conjuration')
	assert(sheet.card.get_node('Cast').disabled and 'Cooldown' in text() and '2s • paused' in text())
	guild.data.cooldown = 0.0
	await tap('Conjuration')
	for dim in SIZES:
		root.size = dim
		await capture('cohort_full')
	assert(sheet.card.get_node('Cast').disabled, 'Full cohort must block Cast after cooldown')
	assert('2/2' in text() and 'full' in text() and 'Resume play' in text())
	assert('Ready to cast' not in text() and 'ground' not in text())
	await tap('Cast')
	await tap('Summon_2')
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	assert(guild.attempts == 0 and hero.mana == 35 and paused and '2/2' in text())
	guild.data.active = 1
	await tap('Conjuration')
	assert(not sheet.card.get_node('Cast').disabled and 'Ready to cast' in text())
	for i in SIZES.size():
		root.size = SIZES[i]
		await capture('summon')
		assert('melee' in text() and 'ranged' in text())
		var pick := (i+1)%3
		await tap('Summon_'+str(pick))
		assert(guild.data.selected == guild.data.unlocked[pick] and root.gui_get_focus_owner() != null)
	await tap('Cast')
	assert(guild.attempts == 1 and hero.mana == 35 and paused and hero.inventory_open)
	assert(sheet.feedback != '')
	guild.allowed = true
	await tap('Cast')
	assert(guild.attempts == 2 and hero.mana == 0 and not paused and not hero.inventory_open)
	assert(not is_instance_valid(sheet))
	return true

func skills():
	await tap('Skills')
	var ids := Skills.TALENTS.keys()
	for index in ids.size():
		var key:String = ids[index]
		if not sheet.card.has_node('Learn_'+key):
			printerr('PARTY_SHEET_FAIL missing skill: ', key)
			finish(1)
			return false
		assert(Skills.TALENTS[key].title in text() and Skills.TALENTS[key].hint in text())
	for dim in SIZES:
		root.size = dim
		await capture('talents')
	var buy:String = ids.back()
	await tap('Learn_'+buy)
	assert(Skills.rank(hero,buy) == 1)
	assert(root.gui_get_focus_owner() != null)
	return true

var hero = Hero.new()
var sheet = Sheet.new()

func _initialize(): run.call_deferred()

func tap(id:String):
	var b = sheet.card.get_node(id)
	var pos = b.get_global_transform_with_canvas() * (b.size * .5)
	assert(root.get_visible_rect().has_point(pos))
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = pos
		event.pressed = down
		root.push_input(event,true)
	await process_frame

func text() -> String:
	var result := ''
	for child in sheet.card.get_children():
		if child is Label or child is Button: result += child.text + ' '
	return result

func capture(tag:String):
	for i in 3: await process_frame
	for child in sheet.card.get_children():
		if child is Label or child is Button:
			assert(Rect2(Vector2.ZERO,sheet.card.size).encloses(child.get_rect()), str(child.text))
	if DisplayServer.get_name() != 'headless':
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		assert(image.get_size() == root.size)
		assert(image.save_png('user://%s_%d.png' % [tag,root.size.x]) == OK)

func run():
	hero.world._inventory.set_creative(false)
	root.add_child(sheet)
	sheet.open(hero)
	await process_frame
	if not sheet.card.has_node('Companions') or not sheet.card.has_node('Conjuration'):
		printerr('PARTY_SHEET_FAIL K lacks party tabs')
		finish(1)
		return
	await tap('Companions')
	assert('Stable' in text() and 'RMB   Lasso' in text() and 'RMB   Offer' in text())
	await capture('unowned')
	await tap('Conjuration')
	assert('Mages Guild' in text() and 'wizard' in text() and not sheet.card.has_node('Cast'))
	await capture('locked')
	if not await skills(): return
	if not await companions(): return
	if not await conjuration(): return
	print('PARTY_SHEET_OK')
	finish(0)

func finish(status:int):
	if is_instance_valid(sheet): sheet.close()
	hero.hud.free()
	hero.label.free()
	hero.world._inventory.free()
	hero.world.clear()
	quit(status)