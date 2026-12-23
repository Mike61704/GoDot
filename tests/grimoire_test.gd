extends SceneTree
## Exercise the actual Character → Grimoire handoff with a deterministic catalog.
const Book = preload('res://scripts/grimoire.gd')
const Sheet = preload('res://scripts/character_sheet.gd')

class Hero extends Node:
	var world = self
	var player = self
	var _inventory := PlayerInventory.new()
	var hud := Label.new()
	var label := Label.new()
	var inventory_open := false
	var touch_mode := false
	var mouse := true
	var _lmb_held := true
	var stats := {}
	var level := 3
	var health := 18
	var max_health := 20
	var mana := 35
	var max_mana := 100
	var xp := 8
	var threshold := 110
	var state := {}
	var arcana = preload('res://scripts/arcana.gd').new()
	var conjure = preload('res://scripts/conjure.gd').new()
	var field = self
	var school_magic = self
	var guarding := false
	var player_held_by_stream := false
	var message := ''
	var regen_delay := 0.0
	var mana_dirty := false
	var allowed := false
	var attempts := 0
	func save(): pass
	func say(s): message = s
	func spend_mana(amount):
		mana -= amount
		return true
	func cast(_live,id,rank):
		assert(id == 'frost' and rank == 1)
		attempts += 1
		if not allowed: say('No targets nearby')
		return allowed
	func _ready():
		add_child(_inventory)
		add_child(hud)
		add_child(label)
		_inventory.set_creative(false)
	func points(): return 3
	func armor_rating(): return 0
	func resist(_magic := false): return 0
	func attack_power(_id): return 1
	func captured(): return mouse
	func release_capture(): mouse = false
	func resume_capture(): mouse = true
	func _cancel_world_input(): _lmb_held = false

var hero := Hero.new()

func _initialize(): run.call_deferred()

func tap(button:Button):
	var pos := button.get_global_transform_with_canvas() * (button.size * .5)
	assert(root.get_visible_rect().has_point(pos))
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = pos
		event.pressed = down
		root.push_input(event,true)
	await process_frame

func key(code:int):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e,true)
	await process_frame

func card() -> Control: return hero.get_node('Grimoire').card

func page() -> String:
	var text := ''
	for child in card().get_children():
		if child is Label or child is Button: text += child.text + ' '
	return text

func pad(id:JoyButton, states := [true,false]):
	for down in states:
		var e := InputEventJoypadButton.new()
		e.button_index = id
		e.pressed = down
		root.push_input(e,true)
		await process_frame

func capture(tag:String):
	for i in 3: await process_frame
	for child in card().get_children():
		if child is Button or child is Label:
			assert(Rect2(Vector2.ZERO,card().size).encloses(child.get_rect()),str(child.text))
	if DisplayServer.get_name() != 'headless':
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		assert(image.get_size() == root.size)
		if tag=='spirits':
			var xf := card().get_global_transform_with_canvas()
			var fill := image.get_pixelv(Vector2i(xf*Vector2(674,63)))
			var empty := image.get_pixelv(Vector2i(xf*Vector2(800,63)))
			assert(fill.b > empty.b+.3,'35 of 100 mana must visibly fill the gauge')
		assert(image.save_png('user://book_%s_%d.png' % [tag,root.size.x]) == OK)

func run():
	root.size = Vector2i(577,360)
	root.add_child(hero)
	var sheet := Sheet.new()
	sheet.name = 'CharacterSheet'
	hero.add_child(sheet)
	SettingsStore.current()['keys/grimoire'] = KEY_BACKSPACE
	sheet.open(hero)
	await process_frame
	if not sheet.card.has_node('Grimoire'):
		printerr('GRIMOIRE_FAIL K has no Grimoire access')
		quit(1)
		return
	var link:Button = sheet.card.get_node('Grimoire')
	assert(not link.get_rect().intersects(sheet.card.get_node('Close').get_rect()),'Long key overlaps Close')
	await tap(link)
	assert(paused and hero.inventory_open and not hero.captured())
	assert(not hero.has_node('CharacterSheet') and hero.has_node('Grimoire'))
	if 'Mages Guild' not in page():
		printerr('GRIMOIRE_FAIL no locked guidance')
		quit(1)
		return
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner()==card().get_node('Spell_summon'),'Tabs must point to a visible spell')
	await tap(card().get_node('Binding'))
	await tap(card().get_node('Spell_trap'))
	assert('Rune Trap' in page() and card().get_node('Learn').disabled and card().get_node('Cast').disabled)
	await capture('locked')
	await key(KEY_ESCAPE)
	assert(not paused and not hero.inventory_open and hero.captured())
	assert(not hero.has_node('Grimoire'))
	paused = true
	Book.open(hero)
	assert(not hero.has_node('Grimoire'))
	paused = false
	hero.inventory_open = true
	Book.open(hero)
	assert(not hero.has_node('Grimoire'))
	hero.inventory_open = false
	hero.health = 0
	Book.open(hero)
	assert(not hero.has_node('Grimoire'))
	hero.health = 18
	hero.state.conjuration = {joined=true,level=3,selected='Spirit Knight'}
	var cfg := SettingsStore.current()
	cfg['keys/grimoire'] = KEY_F11
	cfg['keys/frost'] = KEY_F12
	for dim in [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = dim
		Book.open(hero)
		Book.open(hero)
		await process_frame
		assert(hero.find_children('*','CanvasLayer',false,false).size() == 1)
		assert(not hero._lmb_held and '35 / 100' in page())
		await tap(card().get_node('Spirit_1'))
		assert(hero.conjure.profile(hero).selected == 'Spectral Beast')
		await capture('spirits')
		await tap(card().get_node('Binding'))
		await capture('blade')
		for id in ['bow','armor','trap']:
			await tap(card().get_node('Spell_'+id))
			assert(card().get_node('Cast').disabled and 'Field key' in page())
		await tap(card().get_node('Restoration'))
		assert('Healing Light' in page())
		await tap(card().get_node('Spell_ward'))
		await capture('ward')
		await tap(card().get_node('Elements'))
		await tap(card().get_node('Spell_frost'))
		assert('F12' in page() and 'Slow' in page() and card().get_node('Cast').disabled)
		await capture('frost')
		await key(KEY_P)
		assert(paused)
		await key(KEY_F11)
		assert(not paused)
	Book.open(hero)
	await tap(card().get_node('Spell_cohort'))
	assert(not card().has_node('Cast'))
	await tap(card().get_node('Learn'))
	assert(hero.arcana.points(hero) == 7 and hero.arcana.rank(hero,'cohort') == 1)
	await tap(card().get_node('Learn'))
	assert(card().get_node('Learn').disabled and hero.arcana.points(hero) == 5)
	await tap(card().get_node('Elements'))
	await tap(card().get_node('Spell_frost'))
	await pad(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner() == card().get_node('Learn'))
	await pad(JOY_BUTTON_BACK,[true])
	assert(root.get_node('GraphicsBoot/PadInput/Guide').visible)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_BACK,[false])
	assert(hero.arcana.points(hero) == 5)
	await pad(JOY_BUTTON_A)
	assert(hero.arcana.rank(hero,'frost') == 1 and hero.arcana.points(hero) == 4)
	await tap(card().get_node('Cast'))
	assert(paused and hero.attempts == 1 and hero.mana == 35 and 'No targets nearby' in page())
	hero.allowed = true
	await tap(card().get_node('Cast'))
	assert(not paused and hero.attempts == 2 and hero.mana == 9 and hero.captured())
	Book.open(hero)
	await tap(card().get_node('Elements'))
	await tap(card().get_node('Spell_frost'))
	assert(card().get_node('Cast').disabled and '7s' in page() and 'paused' in page())
	await capture('cooldown')
	await key(KEY_ESCAPE)
	hero.arcana.tick(hero,8.0)
	Book.open(hero)
	await tap(card().get_node('Elements'))
	await tap(card().get_node('Spell_frost'))
	assert(card().get_node('Cast').disabled and '17 more' in page())
	await tap(card().get_node('Close'))
	assert(not paused and hero.captured())
	print('GRIMOIRE_OK')
	quit()