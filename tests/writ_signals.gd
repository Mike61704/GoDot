extends 'res://tests/writ_ledger.gd'

func pull(q:Dictionary,side:int):
	await reach(S.pos(q.route[1])+Vector3.RIGHT*side,1.0,'Pull')
	await use_action()

func relay(royal:bool):
	var q:=await open_job('fires' if royal else 'wake',royal)
	if q.is_empty(): return
	var post:=S.pos(q.route[0])
	var lantern:=S.pos(q.route[1])
	assert(post.distance_to(lantern)>12)
	await reach(post,1.4,'signal')
	await use_action()
	assert(q.stage==1)
	marker(q,lantern,'Signal')
	var code:Array=q.code.duplicate()
	assert(code.size()==(4 if royal else 3))
	var test:=q.duplicate(true)
	test.code[0]=0
	assert(not live.writs.valid(test))
	await pull(q,code[0])
	assert(q.beat==1)
	await pull(q,-code[1])
	assert(q.beat==0 and 'again' in live.message)
	var path:String=live.path
	live.path=''
	await pull(q,code[0])
	live.path=path
	assert(q.beat==0)
	await pull(q,code[0])
	if royal:
		await reboot()
		q=live.state.writs[q.id]
		print('SIGNAL_RESUME ',q.code,' vs ',code,' step ',q.beat,' stage ',q.stage)
		assert(q.code==code and q.beat==1 and q.stage==1)
		await reach(lantern,2.2,'Stand')
		w.player.view_pitch=-.17
		await capture('signal')
		await press(Bindings.key('character'))
		var sheet=live.get_node('CharacterSheet')
		await click(sheet.card.get_node('Journal'))
		check_layout(sheet.card)
		await capture('cipher')
		await press(KEY_ESCAPE)
	for i in range(1,code.size()): await pull(q,code[i])
	print('SIGNAL_SENT ',q.id,' ',code,' at ',lantern,' ',live.message)
	if royal:
		assert(q.stage==2 and 'attack' in live.message)
		var foes:Array=live.actors.values().filter(func(a): return a.get('writ')==q.id)
		assert(foes.size()==2)
		for a in foes: assert(a.attack>live.clock and a.stagger_until>live.clock)
		live.Life.guard_hit(live,foes[0],999)
		assert(q.slain==[false,false])
		for a in foes: live.player_hit(a,999)
		assert(q.stage==3)
		await reach(lantern,1.3,'reply')
		await use_action()
		assert(q.stage==4)
	assert(not live.writs.field.pending(q))
	await reach(king if royal else board,-1.75 if royal else 2.1,'King' if royal else 'board')
	await turn_in(q)

func run():
	root.size=Vector2i(1280,720)
	await boot()
	prior('ledger')
	await relay(true)
	if not live.writs.paid(live,'royal/fires'): return
	await relay(false)
	await stop_world()
	print('WRIT_SIGNALS_OK')
	quit()
