extends 'res://tests/writ_field.gd'
const Cycle=preload('res://scripts/vault_cycle.gd')
const Vault=preload('res://scripts/deep_vault.gd')
const CELL=Vector2i.ZERO
const KEY='vault/(0, 0)/'
const HALF=Vector3(.5,0,.5)

func visit_seals(q:Dictionary,plan:Dictionary):
	for i in 2:
		var point:=Vector3(plan.switches[i])+HALF
		await visit(point,0)
		live.populate(point)
		var v:Dictionary=live.vaults.active[CELL]
		var goal:Vector3=live.writs.destination(q,live)
		print('FIELD_SEAL ',i,' at ',point,' marker ',goal)
		assert(goal==point)
		var pins:Array=[]
		live.writs.markers(live,pins)
		assert(pins[0].label.begins_with('Seal '+str(i+1)))
		for j in 3:
			if live.vaults.rune(live,KEY+str(i))==live.vaults.answer(plan,i): break
			assert('Turn seal' in live.interact(point,false))
			await press(Bindings.key('interact'))
		assert(live.vaults.solved(live,v)==(i==1))

func run():
	root.size=Vector2i(1280,720)
	await boot()
	# Previous chapter payments are covered by writ_bowyers.
	for kind in ['beacons','bowyers']: w._inventory.rewards['writ/royal/'+kind]=true
	w._inventory.mark_dirty()
	var src:Dictionary={town=TOWN,key=TOWN+'court/king',royal=true,node=live.actors[TOWN+'court/king'].node}
	var first:Dictionary=live.writs.offer(live,src)
	if first.get('kind')!='sealbreak':
		print('FIELD_MISSING vault order: ',first.get('kind'))
		quit(1)
		return
	var plan:Dictionary=live.vaults.plans[CELL]
	var entry:=Vector3(plan.entry)+HALF
	assert(live.writs.destination(first,live)==entry)
	live.state['dead/'+KEY+'warden']=w._day
	var spare:Dictionary=live.writs.offer(live,src)
	assert(not spare.is_empty() and spare.target!=first.target and Cycle.death_day(live.state,KEY)==w._day)
	print('FIELD_SPARE ',spare.target,' instead of ',first.target)
	live.state.erase('dead/'+KEY+'warden')
	# An existing save can have a ruined flight of stairs but intact seals.
	var step:Vector3i=plan.entry+Vector3i(0,-8,8)
	for dx in [-1,0,1]:
		assert(w.get_block_world(step.x+dx,step.y,step.z)==B.AIR)
		w.edit_block(step.x+dx,step.y,step.z,B.STONE)
	var blocked:Dictionary=live.writs.offer(live,src)
	print('FIELD_STAIR ',step,' reroute=',blocked.target)
	assert(blocked.target==spare.target,'Blocked vault stairs assigned')
	for dx in [-1,0,1]:
		assert(w.get_block_world(step.x+dx,step.y,step.z)==B.STONE)
		w.edit_block(step.x+dx,step.y,step.z,B.AIR)
	var q:=await open_job('sealbreak',true)
	if q.is_empty(): return
	await press(Bindings.key('character'))
	var sheet=live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Journal'))
	var path:String=live.path
	live.path=''
	await click(sheet.card.get_node('Redirect'))
	live.path=path
	assert(q.target==first.target and 'retained' in sheet.journal.note)
	await click(sheet.card.get_node('Redirect'))
	assert(q.target==spare.target and q.vault==spare.vault)
	await press(KEY_ESCAPE)
	await reboot()
	q=live.state.writs[q.id]
	assert(q.target==spare.target and q.vault==spare.vault)
	await press(Bindings.key('character'))
	sheet=live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Journal'))
	await click(sheet.card.get_node('Redirect'))
	assert(q.target==first.target and q.vault==KEY)
	await press(KEY_ESCAPE)
	await visit(entry,-2)
	live.populate(entry)
	for i in 100:
		if q.stage==1: break
		await physics_frame
	assert(q.stage==1)
	await visit_seals(q,plan)
	var boss:=Vector3(plan.boss)+HALF
	await visit(boss,-2.3)
	live.populate(boss)
	assert(live.writs.destination(q,live)==boss)
	var pins:Array=[]
	live.writs.markers(live,pins)
	assert(pins[0].label.begins_with('Warden'))
	var k:=KEY+'warden'
	assert(live.actors.has(k))
	live.remove_actor(k)
	assert(q.stage==1)
	live.populate(boss)
	var sentinel:=KEY+'cache2/warden'
	if not live.actors.has(sentinel): live.add_actor(sentinel,'enemy','dark_knight',boss)
	live.player_hit(live.actors[sentinel],9999)
	assert(q.stage==1)
	var a:Dictionary=live.actors[k]
	live.Life.guard_hit(live,a,9999)
	assert(a.hp==1 and q.stage==1)
	await capture('warden')
	# In visual mode capture returns after draw, not before the physics tick.
	await physics_frame
	live.player_hit(a,9999)
	assert(q.stage==2 and Cycle.death_day(live.state,KEY)==w._day)
	assert('signet' in live.message.to_lower())
	await physics_frame
	assert(live.vaults.active[CELL].cleared)
	await physics_frame
	print('FIELD_VAULT_CAPTION ',live.message)
	assert('signet' in live.message.to_lower() and 'ring' in live.message)
	await capture('victory')
	await visit(boss,0)
	await press(Bindings.key('interact'))
	assert(w.player.position.distance_to(entry)<6)
	await reboot()
	q=live.state.writs[q.id]
	assert(q.stage==2 and live.writs.destination(q,live)==king)
	print('FIELD_VICTORY reload=',w.player.position,' day=',w._day,' death=',Cycle.death_day(live.state,KEY))
	# The cycle checks the actual player capsule as well as the scan point.
	# A death checkpoint may still put the player in the arena on reload.
	w.player.position=boss+Vector3.UP*.85
	w._day+=Cycle.DAYS+1
	live.populate(king)
	assert(Cycle.death_day(live.state,KEY)>0)
	w.player.position=king-Vector3.BACK*2
	live.populate(king)
	print('FIELD_REOPEN day=',w._day,' death=',Cycle.death_day(live.state,KEY),' stage=',q.stage)
	assert(Cycle.death_day(live.state,KEY)==0 and q.stage==2)
	await turn_in(q)
	await reboot()
	assert(live.writs.paid(live,q.id) and not live.state.writs.has(q.id))
	assert(w._inventory.count_of(662)==1)
	await stop_world()
	print('WRIT_VAULT_OK')
	quit()
