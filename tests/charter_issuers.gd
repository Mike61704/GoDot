extends SceneTree
## Exercise the real Interact handlers; stop at the Journal integration boundary.
const Stable = preload('res://tests/castle_stable_test.gd')
const HOME := '(0, 0)/'

class Capture extends 'res://scripts/living_world.gd':
	var opened: Array[Dictionary] = []
	var ground_checks := 0
	func ground(x:int,z:int) -> int:
		ground_checks += 1
		return super.ground(x,z)

	func open_character(source:Dictionary={}) -> void:
		assert(not get_tree().paused and not world.player.inventory_open)
		opened.append(source)

class ResidentWorld extends Stable.Fixture:
	var _inv_loaded := true

var w := ResidentWorld.new()
var live := Capture.new()
var base:Vector3

func _initialize(): run.call_deferred()

func key(code:Key):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)

func stand(feet:Vector3):
	w.player.position = feet+Vector3.UP*.85

func setup():
	root.add_child(w)
	w.player.free()
	w.player = Stable.Guest.new()
	var cam := Camera3D.new()
	cam.name = 'Camera3D'
	w.player.add_child(cam)
	cam.position.y = .72
	w.setup()
	w.add_child(live)
	live.set_physics_process(false)
	base = Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	stand(base)
	live.populate(base)
	for a in live.actors.values(): a.node.hide()

func ward_tenant() -> bool:
	# This generated tenant wins the normal week-one roll for seed 1337.
	var tenant:Dictionary = live.actors[HOME+'ward/46/-28']
	assert(WorldGen._hash2(live.gen._seed,tenant.key.hash(),live.writs.week(w._day))%3==0)
	assert(not Issuers.has_posting(live,tenant.key))
	tenant.node.position = base+Vector3.FORWARD*2
	tenant.node.show()
	var hint := live.interact(base,false)
	assert('Talk to '+tenant.title in hint,hint)
	key(Bindings.key('interact'))
	live.clock += 1
	key(Bindings.key('interact'))
	var offers := live.writs.offers(live,Issuers.resident(tenant))
	tenant.node.hide()
	print('CHARTER_TENANT ',hint,' opened=',live.opened.size(),' offers=',offers.size())
	return 'work' not in hint and live.opened.is_empty() and offers.is_empty()

func residents() -> bool:
	if not ward_tenant(): return false
	var parent:Dictionary = live.actors[HOME+'family/0']
	parent.node.position = base+Vector3.FORWARD*2
	parent.node.show()
	var open := []
	var quiet := []
	for a in live.actors.values():
		if a.group!='citizen' or a.title in ['Child','King','Tower archer','Traveler'] or not Issuers.shop(a).is_empty(): continue
		if Issuers.available(live,a): open.append(a.key)
		else: quiet.append(a.key)
	assert(not open.is_empty() and not quiet.is_empty())
	print('CHARTER_WEEK_ONE open=',open,' ordinary=',quiet.size())
	assert('Has work' not in live.interact(base,false))
	key(Bindings.key('interact'))
	live.clock += 1
	key(Bindings.key('interact'))
	assert(live.opened.is_empty() and live.message.begins_with('Parent:'))
	live.clock += 12
	for week in 32:
		w._day = week*7+1
		var hint := live.interact(base,false)
		assert('Talk to Parent' in hint)
		if 'work' not in hint: continue
		key(Bindings.key('interact'))
		assert(live.message.begins_with('Parent:') and live.opened.is_empty())
		key(Bindings.key('interact'))
		if not live.opened.is_empty():
			print('CHARTER_INTERRUPTED: rapid double press cut off Talk')
			return false
		live.clock += .6
		assert('Ask Parent about work' in live.interact(base,false))
		key(Bindings.key('interact'))
		assert(live.opened.size()==1)
		assert(live.opened.pop_back()=={royal=false,town=HOME,node=parent.node,key=parent.key,channel='resident',role='resident',issuer='Parent'})
		print('CHARTER_TALK day=',w._day,' ',hint)
		return exhausted(parent)
	print('CHARTER_MISSING: Talk never offers work across 32 weeks')
	return false

const Issuers = preload('res://scripts/charter_issuers.gd')

func exhausted(parent:Dictionary) -> bool:
	var source := Issuers.resident(parent)
	var offers := live.writs.offers(live,source)
	assert(offers.size()==3)
	live.ground_checks = 0
	assert(Issuers.available(live,parent) and live.ground_checks==0,'Delivery prompt should skip terrain searches')
	w._inventory.rewards['writ/'+offers.front().id]=true
	assert('Has work' in live.interact(base,false),'Remaining field requests should still be advertised')
	for job in offers: w._inventory.rewards['writ/'+job.id]=true
	assert(live.writs.offers(live,source).is_empty())
	var paid := live.interact(base,false)
	key(Bindings.key('interact'))
	live.clock += 1
	key(Bindings.key('interact'))
	# The only unpaid request is already held for a different local issuer.
	var held:Dictionary = offers.front().duplicate(true)
	w._inventory.rewards.erase('writ/'+held.id)
	held.issuer_key = HOME+'family/1'
	held.id = live.writs.Charters.receipt(held)
	assert(live.writs.valid(held))
	live.writs.active(live)[held.id]=held
	assert(live.writs.offers(live,source).is_empty())
	var suppressed := live.interact(base,false)
	live.writs.active(live).erase(held.id)
	assert('Has work' in live.interact(base,false))
	for job in offers: w._inventory.rewards.erase('writ/'+job.id)
	print('CHARTER_EXHAUSTED paid=',paid,' suppressed=',suppressed,' opened=',live.opened.size())
	return 'work' not in paid and 'work' not in suppressed and live.opened.is_empty()

func later_week() -> bool:
	var a:Dictionary = live.actors[HOME+'family/0']
	assert(not Issuers.available(live,live.actors[HOME+'family/4']))
	assert(not Issuers.available(live,live.actors[HOME+'court/king']))
	var days := []
	for i in 16:
		w._day = 1+i*7
		var week := Issuers.available(live,a)
		w._day += 6
		assert(Issuers.available(live,a)==week)
		days.append(week)
	assert(true in days and false in days)
	w._day = 1+7*days.rfind(false)
	var other := {issuer_key=a.key,channel='shop'}
	live.writs.active(live)['test'] = other
	assert(not Issuers.available(live,a))
	other.channel = 'resident'
	other.issuer_key = HOME+'family/1'
	assert(not Issuers.available(live,a))
	live.writs.active(live).erase('test')
	w._day = 1+7*days.find(true)
	var source := Issuers.resident(a)
	var job:Dictionary = live.writs.offers(live,source,0).front()
	assert(live.writs.accept(live,source,job).begins_with('Accepted'))
	w._day = 1+7*days.rfind(false)
	live.free()
	live = Capture.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.populate(base)
	for actor in live.actors.values(): actor.node.hide()
	a = live.actors[job.issuer_key]
	a.node.position = base+Vector3.FORWARD*2
	a.node.show()
	assert(live.writs.valid(live.writs.active(live)[job.id]))
	w._inventory.rewards['writ/'+job.id]=true
	assert(not Issuers.available(live,a),'Inventory already paid before settlement')
	w._inventory.rewards.erase('writ/'+job.id)
	if not Issuers.available(live,a):
		print('CHARTER_MISSING: active job loses its issuer on day ',w._day)
		return false
	key(Bindings.key('interact'))
	live.clock += 1
	live.alarms[HOME] = live.clock+20
	key(Bindings.key('interact'))
	assert(live.opened.is_empty())
	live.alarms.clear()
	key(Bindings.key('interact'))
	assert(live.opened.size()==1)
	var src:Dictionary = live.opened.pop_back()
	assert(src.key==a.key and Issuers.in_reach(live,src))
	for i in 16:
		w._day = 1+i*7
		assert(not Issuers.available(live,live.actors[HOME+'court/steward']), 'Steward only sells houses')
	w._day = 1+7*days.rfind(false)
	if Issuers.in_reach(live,src.merged({royal=true},true)):
		print('CHARTER_MISSING: resident accepts a royal source')
		return false
	var wall := Vector3i((base+Vector3.FORWARD).floor())
	var rd:Dictionary = w.regions[Vector2i.ZERO]
	var old := w.get_block_world(wall.x,wall.y,wall.z)
	WorldGen.set_block(rd,wall.x,wall.y,wall.z,Blocks.Id.STONE)
	assert(not Issuers.in_reach(live,src) and live.interact(base,false)=='')
	WorldGen.set_block(rd,wall.x,wall.y,wall.z,old)
	assert(Issuers.in_reach(live,src))
	a.sleeping = true
	assert(not Issuers.in_reach(live,src))
	a.sleeping = false
	stand(base+Vector3.BACK*1.31)
	assert(not Issuers.in_reach(live,src))
	stand(base)
	assert(not Issuers.in_reach(live,src.merged({node=live.actors[HOME+'family/1'].node},true)))
	key(Bindings.key('interact'))
	live.clock += 1
	w.player_held_by_stream = true
	key(Bindings.key('interact'))
	w.player_held_by_stream = false
	if not live.opened.is_empty():
		print('CHARTER_MISSING: opened while streaming')
		return false
	print('CHARTER_RETURN ',job.issuer_key,' day=',w._day,' rolls=',days)
	return true

func pad(code:JoyButton):
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = code
		e.pressed = down
		root.push_input(e,true)

func click(b:Button):
	assert(b.is_visible_in_tree() and not b.disabled)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = b.get_global_rect().get_center()
		e.pressed = down
		root.push_input(e,true)

func orders() -> bool:
	live.actors[HOME+'family/0'].node.hide()
	w._time = .5
	var roles := {blacksmith='smith',healer='apothecary',farmer='grocer',merchant='merchant',tap='innkeeper',server='innkeeper',innkeeper='innkeeper'}
	for id in roles:
		var a:Dictionary = live.actors[HOME+id]
		a.node.show()
		if live.ShopShift.keeper(a): a.node.position = live.ShopShift.station(live,a)
		if id=='innkeeper':
			# Away from the spawn doorway: the inn trades around the clock.
			w._time = .9
			a.node.position = base+Vector3.FORWARD*2
		var feet:Vector3 = a.node.position+Vector3.BACK*(2 if id=='tap' else 1.4)
		stand(feet)
		var hint := live.interact(feet,false)
		assert('Trade with' in hint,hint)
		key(Bindings.key('interact'))
		var panel = live.get_child(-1)
		assert(paused and panel.active and panel.buy)
		assert(panel.key==(HOME+'innkeeper' if id in ['tap','server'] else a.key))
		var order := panel.card.get_node_or_null('Orders') as Button
		if not order:
			panel.close()
			print('CHARTER_MISSING: no Orders at ',a.key)
			return false
		var stock:Dictionary = panel.wear.duplicate(true)
		click(order)
		assert(not paused and w.player.captured() and live.opened.size()==1)
		var src:Dictionary = live.opened.pop_back()
		assert(src=={royal=false,town=HOME,node=a.node,key=a.key,channel='shop',role=roles[id],issuer=a.title if id in ['tap','server'] else a.kind.capitalize()})
		assert(Issuers.in_reach(live,src) and stock==panel.wear)
		assert(not Issuers.in_reach(live,src.merged({channel='resident'},true)))
		assert(not Issuers.in_reach(live,src.merged({role='mage'},true)))
		print('CHARTER_SHOP ',src.key,' -> ',src.role)
		await process_frame
		if id=='blacksmith':
			key(Bindings.key('interact'))
			panel = live.get_child(-1)
			w._time = 16.0/24
			click(panel.card.get_node('Orders'))
			assert(live.opened.is_empty() and not paused and not Issuers.in_reach(live,src))
			assert('Shop hours' in live.interact(feet,true))
			w._time = .5
			await process_frame
		a.node.hide()
	w._time = .5
	return true

func guild() -> bool:
	var point := base+Vector3(30,0,18.5)
	stand(point)
	live.mage_hall.tick(live,point)
	await physics_frame
	assert('Archmage' in live.interact(point,false))
	key(Bindings.key('interact'))
	var panel = live.get_node('Merchant')
	var card:Control = panel.card
	assert(not live.arcana.joined(live))
	assert(not card.has_node('Orders') or not card.get_node('Orders').visible)
	click(card.get_node('Join'))
	assert(live.arcana.joined(live) and 'Grimoire' in card.get_node('Join').text)
	if not card.has_node('Orders') or not card.get_node('Orders').visible:
		panel.close()
		print('CHARTER_MISSING: no Guild work after joining')
		return false
	click(card.get_node('Orders'))
	assert(live.opened.size()==1 and not paused and w.player.captured())
	var src:Dictionary = live.opened.pop_back()
	assert(src=={royal=false,town=HOME,node=live.mage_hall.lesson.master,key=HOME+'guild/archmage',channel='guild',role='mage',issuer='Archmage'})
	assert(Issuers.in_reach(live,src) and not live.actors.has(src.key))
	live.state.conjuration.joined = false
	assert(not Issuers.in_reach(live,src))
	live.state.conjuration.joined = true
	await process_frame
	key(Bindings.key('interact'))
	panel = live.get_node('Merchant')
	live.alarms[HOME] = live.clock+20
	click(panel.card.get_node('Orders'))
	assert(live.opened.is_empty() and not paused and not Issuers.in_reach(live,src))
	live.alarms.clear()
	await process_frame
	key(Bindings.key('interact'))
	panel = live.get_node('Merchant')
	for code in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP]: pad(code)
	assert(root.gui_get_focus_owner()==panel.card.get_node('Orders'))
	pad(JOY_BUTTON_A)
	assert(live.opened.size()==1 and live.opened.pop_back()==src)
	stand(base)
	assert(not Issuers.in_reach(live,src))
	await process_frame
	print('CHARTER_GUILD ',src.key,' join, alarm and distance')
	return true

func stables() -> bool:
	var hunter:Dictionary = live.actors[HOME+'hunter']
	hunter.node.position = live.ShopShift.station(live,hunter)
	hunter.node.show()
	var yard:Vector3 = hunter.node.position+Vector3.RIGHT*1.25
	var keep := base+Vector3(24,0,10.6)
	live.castle_stable.tick(live,keep)
	await physics_frame
	for point in [yard,keep]:
		stand(point)
		var hint := live.interact(point,false)
		assert('Paddock' in hint or 'Stable keeper' in hint,hint)
		key(Bindings.key('interact'))
		var panel = live.get_node('Merchant')
		if not panel.card.has_node('Orders'):
			panel.close()
			print('CHARTER_MISSING: no orders at ',hint)
			return false
		pad(JOY_BUTTON_DPAD_UP)
		if point==yard:
			pad(JOY_BUTTON_DPAD_RIGHT)
			pad(JOY_BUTTON_DPAD_RIGHT)
			pad(JOY_BUTTON_DPAD_UP)
		if root.gui_get_focus_owner()!=panel.card.get_node('Orders'):
			print('CHARTER_NO_FOCUS ',hint,' ',root.gui_get_focus_owner())
			panel.close()
			return false
		pad(JOY_BUTTON_A)
		assert(not paused and live.opened.size()==1)
		var src:Dictionary = live.opened.pop_back()
		assert(src.channel=='shop' and src.role=='stable' and Issuers.in_reach(live,src))
		assert(src.key==(hunter.key if point==yard else HOME+'castle/stable'))
		assert(src.node==(hunter.node if point==yard else live.castle_stable.stall.keeper))
		live.alarms[HOME] = live.clock+5
		assert(not Issuers.in_reach(live,src))
		live.alarms.clear()
		await process_frame
		print('CHARTER_STABLE ',src.key)
	return true

func run():
	setup()
	await physics_frame
	var ok := residents() and later_week() and await orders() and await guild() and await stables()
	w.free()
	await process_frame
	if ok: print('CHARTER_ISSUERS_OK')
	quit(int(not ok))
