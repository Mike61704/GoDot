extends 'res://tests/writ_descent.gd'

func run():
	root.size=Vector2i(1280,720)
	await boot()
	var q:=await open_job('collier')
	if q.is_empty(): return
	print('HOLLOW_WEEK day=',w._day,' route=',q.route)
	await arrive(q)
	var last:int=q.trail.size()-1
	var index:int=q.trail.size()/3
	for i in range(2,index): await safe_step(q,i)
	await use_action()
	assert(q.stage==2)
	marker(q,S.pos(q.trail.back()),'Giles')
	for i in range(index,last-1): await safe_step(q,i)
	await look(S.pos(q.trail.back()),-.25)
	await capture('giles')
	await use_action()
	assert(q.stage==3 and q.cursor==0)
	for i in range(1,last+1):
		await safe_step(q,last-i)
		for j in 70:
			if q.cursor>=i: break
			await physics_frame
		if q.cursor<i: print('HOLLOW_WAIT ',i,' ',q.cursor,' ',live.message)
		assert(q.cursor>=i)
		if i==5:
			q=await checkpoint(q)
			assert(q.cursor==i)
			var person=live.writs.field.hollows.caves[q.id].root.get_node('Kin0')
			assert(person.position.distance_to(S.pos(q.trail[last-i]))<.2)
	assert(q.cursor==last)
	await exit_and_pay(q)
	await stop_world()
	print('WRIT_COLLIER_OK steps=',walked)
	quit()
