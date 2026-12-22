extends 'res://tests/wolf_friend_test.gd'
## Integration gate: no fallback constructor, no direct call to gear_hint or tick.
func click(cancelled:=false):
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_RIGHT
		event.pressed=pressed
		event.canceled=cancelled
		root.push_input(event,true)

func run():
	setup()
	await physics_frame
	var companion=live.get('wolf_friend')
	if not companion:
		print('FAIL LivingWorld must own wolf_friend')
		w.free()
		quit(1)
		return
	w.regions[Vector2i.ZERO]=w.rd
	live.next_scan=1000
	live.predators.next_scan=1000
	live.add_actor(DEN,'animal','wolf',SITE)
	inv.add(312)
	inv.select_item(312)
	w.player.touch_mode=true
	check('Use' in live.gear_action(FEET,false),'Use hint for touch')
	w.player.touch_mode=false
	check('RMB' in live.gear_action(FEET,false),'RMB hint for mouse')
	click(true)
	live.guarding=true
	click()
	check(inv.count_of(312)==1 and live.actors.has(DEN),'cancelled and shielded clicks are inert')
	live.guarding=false
	w.wall=true
	click()
	check(live.actors.has(DEN) and inv.count_of(312)==1,'wall refuses RMB')
	w.wall=false
	# Offer the Bone during the actual wild bite warning, before damage lands.
	for i in 70:
		live._physics_process(1.0/60)
		if live.actors[DEN].node.get_meta('snarl',0.0)>.2: break
	var wild:Node3D=live.actors[DEN].node
	check(wild.get_meta('snarl',0.0)>.2 and live.health==20,'wild bite telegraph')
	cam.look_at(wild.position+Vector3.UP*.75)
	click()
	check(not live.actors.has(DEN) and inv.count_of(312)==0 and not companion.profile(live).is_empty(),'RMB tames')
	if not failed:
		check('bonded' in live.message,'confirm taming')
		for i in 45: live._physics_process(1.0/60)
		check(live.health==20 and is_zero_approx(wild.get_meta('snarl')),'tame cancels committed bite')
		for weapon in [205,571]:
			inv.add(weapon)
			check(inv.wear('weapon',weapon),'equip ranged weapon')
			inv.select_slot(8)
			check(inv.selected_id()==0 and w._archery.equipped(inv),'empty slot activates equipped weapon')
			check(live.gear_action(FEET,false).is_empty(),'no wolf order prompt when archery owns RMB: '+str(weapon))
			click()
			check(not companion.profile(live).stay,'archery consumes RMB without ordering wolf')
		inv.add(644)
		inv.select_item(644)
		check('Equip' in live.gear_action(FEET,false),'selected armor takes precedence over equipped crossbow')
		click()
		check('armor' in live.message,'confirm fitting')
		check(companion.profile(live).armor and inv.count_of(644)==0,'RMB fits barding')
		check(inv.wear('weapon',0),'unequip crossbow')
		inv.select_slot(8)
		check('Stay' in live.gear_action(FEET,false),'empty hand offers Stay again')
		click()
		check('Stay' in live.message,'confirm order, not next command')
		check(companion.profile(live).stay,'empty-hand RMB orders stay')
		click()
		check(companion.profile(live).guard,'guard order')
		click()
		w.player.position+=Vector3.RIGHT*5
		for i in 20: live._physics_process(1.0/60)
		check(not companion.profile(live).stay and companion.wolf.node.position.x>SITE.x+.5,'LivingWorld follow tick')
		var here:Vector3=companion.wolf.node.position
		live.add_actor('raider','enemy','bandit',here+Vector3.RIGHT*1.24)
		var raider:Dictionary=live.actors.raider
		# Allow a pre-committed player swing to finish before retaliation.
		for i in 190: live._physics_process(1.0/60)
		print('WOLF_DUEL raider ',raider.hp,'/',raider.max_hp,' wolf ',companion.profile(live).hp)
		check(raider.hp<raider.max_hp and companion.profile(live).hp<companion.profile(live).max_hp,'live reciprocal combat')
	w.free()
	if not failed: print('WOLF_INPUT_OK')
	quit(int(failed))