extends 'res://tests/writ_field.gd'
## Save boundaries, tampered sites, and legacy region headers. No real saves.
const Sites=preload('res://scripts/writ_sites.gd')
const Assignment=preload('res://scripts/writ_vault.gd')

func confirm_provenance():
	var k:='dead/vault/(0, 0)/warden'
	var q:Dictionary={id='royal/probe',field='vault',town=TOWN,origin=Sites.pack(king),stage=0}
	live.state[k]=1
	var route:=Assignment.assign(live,q)
	var entry:=Sites.pos(route[0])
	var cell:=Sites.region(entry)
	assert(cell!=Vector2i.ZERO)
	# A prior region revision with no vault may have a promising modern seed.
	# Route around it, without reading the payload into the live map.
	var data:=WorldGen.generate_region(1337,cell.x,cell.y)
	var path:=RegionIO.region_path(w._save_base,1337,cell.x,cell.y)
	data.sites53=false
	assert(RegionIO.save_region(path,data)==OK)
	assert(Assignment.revision(live,cell)==0)
	var before:=hash(FileAccess.get_file_as_bytes(path))
	var alternative:=Assignment.assign(live,q)
	assert(alternative.size()==2 and Sites.region(Sites.pos(alternative[0]))!=cell)
	assert(not w.regions.has(cell) and hash(FileAccess.get_file_as_bytes(path))==before)
	print('FIELD_LEGACY skips ',cell,' alternate ',alternative[0])
	data.sites53=true
	data.vault_version=1
	assert(RegionIO.save_region(path,data)==OK and Assignment.revision(live,cell)==1)
	live.state.erase(k)

func blocked_house():
	w._day=15
	await visit(board,2.1)
	var src:Dictionary=live.writs.nearby(live,w.player.position-Vector3.UP*.85)
	var offer:Dictionary=live.writs.offer(live,src)
	assert(offer.kind=='brood')
	live.writs.accept(live,src,offer)
	var job:Dictionary=live.state.writs[offer.id]
	var door:=Sites.pos(job.route[1])
	var nest:=Sites.pos(job.route[0])
	offer.route[0][0]+=10
	offer.slain[0]=true
	assert(Sites.pos(job.route[0])==nest and not job.slain[0])
	var c:=Vector3i((door+(door-nest).normalized()).floor())
	w.edit_block(c.x,c.y,c.z,B.STONE)
	await physics_frame
	var replacement:=Sites.repair(live,job)
	if replacement.is_empty():
		print('FIELD_STALE approach blocked ',c,' still assigned ',door)
		quit(1)
		return
	assert(replacement[0]!=job.route[0])
	await visit(door,3.2)
	for i in 95:
		if job.route==replacement: break
		await physics_frame
	assert(job.route==replacement and job.stage==0 and job.target==replacement[0])
	assert(w.get_block_world(c.x,c.y,c.z)==B.STONE)
	print('FIELD_REROUTE house ',nest,' to ',job.target)

func run():
	await boot()
	var q:=await open_job('cache')
	if q.is_empty(): return
	confirm_provenance()
	var flag:=Sites.pos(q.target)
	await visit(flag,1.45)
	var here:Vector3=w.player.position-Vector3.UP*.85
	var prev:String=live.path
	live.path=''
	await press(Bindings.key('interact'))
	live.path=prev
	assert(q.stage==0 and live.writs.field.scenes.has(q.id))
	w.player_held_by_stream=true
	assert(live.writs.field.hint(live,here,true)=='')
	w.player_held_by_stream=false
	assert(q.stage==0)
	w._inventory.set_creative(true)
	assert('Survival' in live.writs.field.hint(live,here,true) and q.stage==0)
	w._inventory.set_creative(false)
	await press(Bindings.key('interact'))
	assert(q.stage==1)
	var pit:=Sites.pos(q.target)
	var c:=Vector3i(pit.floor())+Vector3i.DOWN
	# A prior edit or failed checkpoint can leave a hole. Do not award a
	# coffer on observation. The marker must move to another piece of soil.
	w.edit_block(c.x,c.y,c.z,B.AIR)
	await visit(pit,1.0)
	for i in 45: await physics_frame
	if Sites.pos(q.target)==pit:
		print('FIELD_STALE missing ground still targeted ',pit)
		quit(1)
		return
	assert(q.stage==1 and Sites.diggable(live,Sites.pos(q.target)))
	assert(w.get_block_world(c.x,c.y,c.z)==B.AIR)
	print('FIELD_RECOVER old=',pit,' new=',q.target)
	var second:=Sites.pos(q.target)
	var copy:=q.duplicate(true)
	copy.route[1][1]='bad'
	assert(not live.writs.valid(copy) and live.writs.valid(q))
	await reboot()
	q=live.state.writs[q.id]
	assert(live.writs.destination(q,live)==second)
	await visit(second,1.0)
	assert(live.writs.field.scenes.has(q.id))
	var shell=live.writs.field.scenes[q.id]
	live.writs.field.sync(live,q,second+Vector3.RIGHT*120)
	assert(shell.is_queued_for_deletion() and q.stage==1)
	live.writs.field.sync(live,q,second)
	assert(live.writs.field.scenes[q.id]!=shell)
	await blocked_house()
	await stop_world()
	print('WRIT_INTERRUPT_OK')
	quit()
