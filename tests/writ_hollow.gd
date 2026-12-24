extends 'res://tests/writ_field.gd'
const S=preload('res://scripts/writ_sites.gd')

func use_action():
	if w.player.touch_mode: await zone('interact')
	elif '--pad-hollow' in OS.get_cmdline_user_args(): await pad(JOY_BUTTON_X)
	else: await press(Bindings.key('interact'))
	for i in 4: await physics_frame

func marker(q:Dictionary,expected:Vector3,title:String):
	var id:String='writ/'+q.id
	assert(live.wayfinder.tracked(live)==id)
	var found:bool=false
	for pin in live.wayfinder.markers(live):
		if pin.id!=id: continue
		print('HOLLOW_PIN ',pin.label,' ',pin.pos)
		assert(pin.label.begins_with(title) and pin.pos==Vector2(expected.x,expected.z))
		found=true
	assert(found and live.writs.destination(q,live)==expected)

func arrive(q:Dictionary):
	# Isolate the timing of fracture damage from random cave patrols.
	live.cave_encounters.ready=INF
	var surface:=S.pos(q.route[0])
	var cave:=S.pos(q.route[1])
	marker(q,surface,'Bell')
	await visit(surface,1.65)
	for i in 100:
		if 'Descend' in live.interact(w.player.position-Vector3.UP*.85,false): break
		await physics_frame
	live.until=0
	for i in 4: await physics_frame
	if q.kind=='toll': await capture('hollow_bell')
	var path:String=live.path
	live.path=''
	await use_action()
	assert(q.stage==0 and w.player.position.y>surface.y)
	live.path=path
	await use_action()
	print('HOLLOW_DOWN ',w.player.position,' ',live.message,' ',q.trail.size())
	assert(q.stage==1 and w.player.position.distance_to(cave)<2 and w.player.is_on_floor())
	if q.kind=='toll': await capture('hollow_entry')
	marker(q,S.pos(q.target),'Flames' if q.kind=='toll' else 'Jack')

func map_check():
	var panel=w.hud.get_node('WorldMap')
	if w.player.touch_mode: await zone('map')
	elif '--pad-hollow' in OS.get_cmdline_user_args(): await pad(JOY_BUTTON_DPAD_UP)
	else: await press(Bindings.key('map'))
	print('HOLLOW_ATLAS ',panel.title.text)
	if not panel.visible or panel.title.text!='HOLLOW MAP':
		print('HOLLOW_ATLAS_MISSING')
		quit(1)
		return false
	assert(panel.chart.dungeon.inside and not panel.chart.dungeon.explored.is_empty())
	await capture('hollow_map')
	if w.player.touch_mode: await zone('back')
	elif '--pad-hollow' in OS.get_cmdline_user_args(): await pad(JOY_BUTTON_B)
	else: await press(KEY_ESCAPE)
	assert(not paused)
	return true

func run():
	root.size=Vector2i(1280,720)
	await boot()
	for kind in ['beacons','bowyers','sealbreak']: w._inventory.rewards['writ/royal/'+kind]=true
	w._inventory.mark_dirty()
	var q:=await open_job('toll',true)
	if q.is_empty(): return
	await arrive(q)
	var probe:Dictionary=JSON.parse_string(JSON.stringify(q))
	assert(live.writs.valid(probe))
	probe.ward=.5
	assert(not live.writs.valid(probe))
	if not await map_check(): return
	print('HOLLOW_ENTRY_OK ',q.route)
	await stop_world()
	quit()
