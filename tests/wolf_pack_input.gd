extends 'res://tests/wolf_friend_test.gd'
## Run again with -- --touch to exercise the Interact overlay and tap transfers.
const Store = preload('res://scripts/chest_store.gd')
var hud := GameHUD.new()
var controls

func key(code: Key):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)

func point(cell: String) -> Vector2:
	var slot: Control = hud._station.card.get_node(cell)
	return slot.get_global_transform_with_canvas() * (slot.size*.5)

func contact(at: Vector2, down: bool, shift := false):
	if hud.touch_ui:
		var touch := InputEventScreenTouch.new()
		touch.pressed = down
		touch.position = root.get_final_transform() * at
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
	else:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		mouse.position = at
		mouse.shift_pressed = shift
		root.push_input(mouse,true)

func tap(at: Vector2):
	contact(at,true,true)
	contact(at,false,true)

func finish():
	var touch := hud.touch_ui
	w.free()
	if not failed: print('WOLF_PACK_INPUT_OK touch=',touch)
	quit(int(failed))

func run():
	setup()
	w.add_child(hud)
	w.hud = hud
	hud.player = w.player
	hud.attach_inventory(inv)
	w.player.set_physics_process(false)
	w.player.external_drive = false
	w.player.touch_mode = hud.touch_ui
	if hud.touch_ui:
		Input.emulate_mouse_from_touch = true
		controls = preload('res://scripts/touch_controls.gd').new()
		w.add_child(controls)
	w.player.resume_capture()
	await physics_frame
	live.add_actor(DEN,'animal','wolf',SITE)
	key(KEY_F)
	check(hud._station == null,'wild wolf has no pack')
	inv.add(312)
	friend.gear_hint(live,FEET,true)
	check(not friend.wolf.is_empty(),'tame wolf')
	live.add_actor('stray','animal','wolf',SITE+Vector3.BACK*1.1)
	cam.look_at(live.actors.stray.node.position+Vector3.UP*.75)
	key(KEY_F)
	check(hud._station==null,'a nearer wild wolf never opens the owned pack')
	live.remove_actor('stray')
	cam.look_at(SITE+Vector3.UP*.75)
	inv.add(Blocks.Id.LOG,19)
	inv.add(Blocks.Id.STONE,41)
	inv.add(312,2)
	inv.add(311,5)
	w.wall = true
	key(KEY_F)
	check(hud._station == null,'no opening through a wall')
	w.wall = false
	var prompt: String = live.interact(FEET,false)
	check(prompt.begins_with('Interact' if hud.touch_ui else 'F') and 'pack' in prompt,'pack prompt: '+prompt)
	if hud.touch_ui: tap(controls.zones.interact.get_center())
	else: key(KEY_F)
	await process_frame
	if hud._station == null:
		check(false,'Interact must open bonded wolf storage')
		finish()
		return
	var panel = hud._station
	check(not panel.card.has_node('SetHome') and panel.card.has_node('Chest23'),'portable 24 slots, no home')
	check(w.player.inventory_open and not w.player.captured(),'modal capture')
	# Read the controls before moving a stack. A following wolf normally starts
	# patrolling after a few seconds of standing still.
	for i in 90:
		live.clock += .05
		friend.tick(live,FEET)
		live.wolf_pack.tick(live,FEET)
	check(live.wolf_pack.can_access(live,FEET),'companion waits while pack is open: '+str(friend.wolf.node.position))
	var before := inv.save_data()
	contact(point('Bag0'),true)
	w.wall = true
	contact(point('Chest23'),false)
	check(inv.save_data() == before,'wall cancels committed drag')
	check('wolf' in panel.status.text,'blocked transfer explains lost access')
	w.wall = false
	contact(point('Bag0'),true)
	contact(point('Chest23'),false)
	check(inv.count_of(Blocks.Id.LOG)==0 and panel.usage.text=='1 / 24','drag deposit')
	tap(point('Bag2'))
	check(inv.count_of(312)==0 and panel.usage.text=='2 / 24','quick deposit')
	await capture('pack_%s_%d' % ['touch' if hud.touch_ui else 'desktop',root.size.x])
	check(inv.load_from_disk() and Store.slots(live,panel.key)[23].get('count')==19,'sparse disk storage')
	contact(point('Chest23'),true)
	contact(point('Bag35'),false)
	tap(point('Chest0'))
	check(inv.snapshot_slots()[35].get('count')==19 and inv.count_of(312)==2,'drag and quick withdraw')
	check(not inv.storage.has(panel.key),'empty wolf storage cleared')
	contact(point('Bag35'),true)
	inv.remove(Blocks.Id.LOG,1)
	contact(point('Chest0'),false)
	check(inv.count_of(Blocks.Id.LOG)==18 and not inv.storage.has(panel.key),'do not move a changed stack')
	key(KEY_ESCAPE)
	await process_frame
	check(hud._station==null and w.player.captured(),'Escape resumes play')
	SettingsStore.current()['keys/interact'] = KEY_I
	if not hud.touch_ui: check(live.interact(FEET,false).begins_with('I'),'remapped hint')
	key(KEY_F)
	check(hud._station==null,'old binding retired')
	key(KEY_I)
	check(hud._station!=null,'reopen on new binding')
	await process_frame
	inv.storage[Store.WOLF]=[{"id":312,"count":2,"slot":3},{"id":15,"count":7,"slot":20},{"id":312,"count":4,"slot":22}]
	hud._station._refresh()
	var unsorted := inv.save_data()
	w.wall = true
	tap(point('SortStorage'))
	check(inv.save_data()==unsorted,'wall cancels pack sort')
	w.wall = false
	tap(point('SortStorage'))
	var sorted := Store.slots(live,Store.WOLF)
	check(sorted[0].get('id')==15 and sorted[1].get('count')==6 and hud._station.usage.text=='2 / 24','wolf pack sort and consolidate')
	key(KEY_ESCAPE)
	friend.wolf.node.position += Vector3.FORWARD*5
	key(KEY_I)
	check(hud._station==null,'out of reach')
	await process_frame
	finish()
