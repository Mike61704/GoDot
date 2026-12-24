extends 'res://tests/charter_trials.gd'
## Play the remaining six instructions; the other two have interruption and
## death fixtures. The script follows the authored clues, not STEPS.
const RUNS={
	'trial0b':['ward','still','NS','bloom'],
	'trial1a':['frost','WNE','catch','fire'],
	'trial1b':['armor','catch','ward','still'],
	'trial2a':['trap','ENWS','fight','ward'],
	'trial2b':['frost','fire','fight','catch'],
	'trial3b':['ward','SENWS','fight','trap'],
}
const DIRECTIONS={'W':Vector3.LEFT,'N':Vector3.FORWARD,'E':Vector3.RIGHT,'S':Vector3.BACK}

func run():
	root.size=Vector2i(1280,720)
	await boot()
	var field=live.writs.field
	var book:Dictionary=field.Trials.BOOK
	assert(book.size()==8)
	for tier in 4:
		for suffix in ['a','b']:
			var entry:Dictionary=book['trial%d%s'%[tier,suffix]]
			assert(entry.needs==[] and entry.field=='trial' and entry.gold>0 and entry.xp>0)
			assert(entry.get('item')==[null,null,664,665][tier])
			for key in ['title','story','clue','ending']: assert(not entry[key].is_empty())
	live.state.conjuration={joined=true,level=3}
	for key in ['fire','frost','trap','armor','ward']: assert(live.arcana.learn(live,key))
	for kind in RUNS:
		var q:=assign(kind,int(kind[5]))
		if q.is_empty(): return
		live.mana=live.max_mana
		live.arcana.tick(live,30)
		for i in 4:
			var step:String=RUNS[kind][i]
			var at:=S.pos(q.target)
			assert(live.writs.destination(q,live)==at and field.label(q,live)!='')
			assert(field.objective(q,live)!='' and field.clue(q)!='')
			await approach(at,1.15)
			for frame in 50:
				if not prompt().is_empty(): break
				await physics_frame
			print('TRIAL_STEP ',kind,' ',step,' ',prompt())
			assert(not prompt().is_empty())
			if step=='SENWS': await proof('winds',1.45,-.55)
			if step=='bloom': await proof('orchard',1.0,-.33)
			match step:
				'catch': await catch_spark(q)
				'still':
					# Isolate this timing check from wild coyotes.
					live.hurt_until=live.clock+4
					await focus(q)
				'bloom': await use_action()
				'fight':
					var foes:Array=live.actors.values().filter(func(a): return a.get('writ')==q.id)
					assert(foes.size()==2)
					for a in foes: live.player_hit(a,999)
				'armor','fire','ward','trap','frost':
					if step=='trap':
						w.player.view_pitch=-1.38
						for frame in 3: await physics_frame
					await press(Bindings.key(step))
				_: await circuit(q,at,step)
			assert(q.stage==i+1 and field.valid(q,'trial'),str([q,live.message]))
			assert(field.valid(live.save_store.read(live.path).writs[q.id],'trial'))
		assert(not field.pending(q) and S.pos(q.target)==S.pos(q.origin))
		await reach(S.pos(q.origin),0,'Archmage')
		var source:Dictionary=live.writs.Issuers.guild(live)
		assert(live.writs.deliver(live,source,q).begins_with('Received'))
		if q.tier>=2: assert(w._inventory.has(664 if q.tier==2 else 665,1))
	await stop_world()
	print('CHARTER_TRIALS_ROUTES_OK')
	quit()

func circuit(q:Dictionary,at:Vector3,code:String):
	for i in code.length():
		if i==1:
			# Pressing twice from the same tile cannot light its neighbour.
			await use_action()
			assert(q.beat==0)
			await use_action()
			assert(q.beat==1)
		w.player.position=at+DIRECTIONS[code[i]]+Vector3.UP*.86
		w.player.velocity=Vector3.ZERO
		await physics_frame
		if i==0:
			var path:String=live.path
			live.path=''
			await use_action()
			live.path=path
			assert(q.beat==0)
		await use_action()
		if i<code.length()-1:
			assert(q.beat==i+1)
			var saved=live.save_store.read(live.path).writs[q.id]
			assert(saved.beat==q.beat and live.writs.field.valid(saved,'trial'))
