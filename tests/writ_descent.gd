extends 'res://tests/writ_hollow.gd'
## Real capsule round trip, no inside warps. Isolate the timed fracture from
## random patrols so hit or miss is attributable to one source of damage.
var walked:=0

func step(goal:Vector3):
	var player=w.player
	player.set_physics_process(false)
	for j in 45:
		await physics_frame
		var d:Vector3=goal-player.position
		if Vector2(d.x,d.z).length()<.13: break
		if j==44 or absf(d.y+.85)>.28:
			print('HOLLOW_BLOCKED ',player.position,' -> ',goal,' ',live.message)
			quit(1)
			return
		player.move_and_turn(1.0/60,Vector2(0,1),atan2(-d.x,-d.z),-.32,false)
		walked+=1
	player.set_physics_process(true)

func look(at:Vector3,pitch:float):
	var dir:Vector3=at-w.player.position
	w.player.view_yaw=atan2(-dir.x,-dir.z)
	w.player.view_pitch=pitch
	for i in 2: await physics_frame

func checkpoint(q:Dictionary) -> Dictionary:
	var before:=q.duplicate(true)
	var probe:Dictionary=JSON.parse_string(JSON.stringify(q))
	assert(live.writs.valid(probe))
	var p:Vector3=w.player.position
	assert(w._save_player() and live.try_save())
	await reboot()
	live.cave_encounters.ready=INF
	for key in live.actors.keys():
		if key.begins_with('cave/'):
			print('HOLLOW_ISOLATE ',key)
			live.remove_actor(key)
	var copy:Dictionary=live.state.writs[q.id]
	assert(copy.stage==before.stage and copy.ward==before.ward and copy.cursor==before.cursor)
	assert(copy.trail==before.trail and not is_same(copy.trail[0],q.trail[0]))
	assert(w.player.position.distance_to(p)<.25)
	print('HOLLOW_RESUME ',copy.stage,' ',w.player.position,' step=',copy.cursor)
	return copy

func safe_step(q:Dictionary,i:int):
	var cave:Dictionary=live.writs.field.hollows.caves[q.id]
	for f in cave.echo.faults:
		if f.hit>0 and w.player.position.distance_to(f.at)>2.6:
			while f.hit>0: await physics_frame
	await step(S.pos(q.trail[i]))

func exit_and_pay(q:Dictionary):
	await use_action()
	print('HOLLOW_RETURN ',w.player.position,' stage=',q.stage,' ',live.message,' walked=',walked)
	assert(q.stage==4 and w.player.position.distance_to(S.pos(q.route[0]))<2)
	assert(not live.writs.field.hollows.caves.has(q.id))
	marker(q,S.pos(q.origin),'King' if q.kind=='toll' else 'Board')
	var mini=w.hud.get_node('MiniMap')
	assert(not mini.atlas.chart.dungeon.update(w,true))
	# Returning by fixture reposition can beat the normal .65 s town scan.
	await approach(king if q.kind=='toll' else board,-1.75 if q.kind=='toll' else 2.1)
	for i in 90:
		if not live.interact(w.player.position-Vector3.UP*.85,false).is_empty(): break
		await physics_frame
	await turn_in(q)
	var gold:int=w._inventory.gold
	var xp:int=live.xp
	var rank:int=live.level
	var slots=w._inventory.snapshot_slots()
	await reboot()
	assert(w._inventory.gold==gold and not live.state.writs.has(q.id) and live.writs.paid(live,q.id))
	assert(live.state.writ_done[q.id]==q.kind)
	if q.kind=='toll': assert(w._inventory.count_of(663)==1)
	await visit(king if q.kind=='toll' else board,-1.75 if q.kind=='toll' else 2.1)
	await use_action()
	var sheet=live.get_node('CharacterSheet')
	assert(not sheet.card.has_node('Deliver'))
	assert('Already' in live.writs.deliver(live,sheet.journal.source,q))
	assert(live.xp==xp and live.level==rank and w._inventory.gold==gold and w._inventory.snapshot_slots()==slots)
	await press(KEY_ESCAPE)

func run():
	root.size=Vector2i(1280,720)
	await boot()
	for kind in ['beacons','bowyers','sealbreak']: w._inventory.rewards['writ/royal/'+kind]=true
	w._inventory.mark_dirty()
	var q:=await open_job('toll',true)
	if q.is_empty(): return
	var before:=hash(w.regions[Vector2i.ZERO].blocks)
	live.state.hunger=55.0 # no eight-second food heal during the damage check
	await arrive(q)
	var health:int=live.health
	for i in range(2,7): await step(S.pos(q.trail[i]))
	var first:Dictionary=live.writs.field.hollows.caves[q.id].echo.faults[0]
	# The first fracture lies round a blind corner in seed 1337.
	assert(not first.warning.visible and first.hit==0)
	await step(S.pos(q.trail[7]))
	await look(first.at,-.76)
	assert(first.warning.visible and first.hit>live.clock and live.health==health)
	await capture('hollow_warning')
	while live.clock<first.hit: await physics_frame
	await physics_frame
	print('HOLLOW_DAMAGE ',health,' -> ',live.health,' ',live.message)
	assert(live.health<health and not first.warning.visible)
	health=live.health
	var index:int=q.trail.size()/3
	for i in range(8,index-1): await safe_step(q,i)
	await look(S.pos(q.trail[index]),-.32)
	while live.clock<live.until: await physics_frame
	await capture('hollow_flame')
	if not await map_check(): return
	var map=w.hud.get_node('WorldMap').chart.dungeon
	var feet:=Vector2i(floori(w.player.position.x),floori(w.player.position.z))
	if not map.explored.has(feet):
		print('HOLLOW_MAP_GAP at ',feet,' entry ',map.entry)
		quit(1)
		return
	assert('Bind amber' in live.interact(w.player.position-Vector3.UP*.85,false))
	for i in range(index-1,index+5): await safe_step(q,i)
	assert('Bind blue' in live.interact(w.player.position-Vector3.UP*.85,false))
	await use_action()
	assert(q.stage==2 and q.ward==2)
	await use_action()
	assert(q.stage==2)
	q=await checkpoint(q)
	var last:int=q.trail.size()-1
	marker(q,S.pos(q.trail.back()),'Press')
	for i in range(index+5,last-1):
		await safe_step(q,i)
		if live.health!=health:
			print('HOLLOW_UNEXPECTED ',i,' ',live.health,' ',live.message)
			quit(1)
			return
	await look(S.pos(q.trail.back()),-.32)
	await capture('hollow_press')
	print('HOLLOW_PRESS ',w.player.position,' ',live.interact(w.player.position-Vector3.UP*.85,false),' ',live.message)
	await use_action()
	print('HOLLOW_TAKEN ',q.stage,' hp=',live.health,' ',live.message)
	assert(q.stage==3 and live.health==health)
	assert(live.writs.field.hollows.caves[q.id].echo.faults.is_empty())
	marker(q,S.pos(q.route[1]),'Exit')
	for i in range(last-3,0,-1): await safe_step(q,i)
	assert(hash(w.regions[Vector2i.ZERO].blocks)==before)
	await exit_and_pay(q)
	await stop_world()
	print('WRIT_DESCENT_OK steps=',walked)
	quit()
