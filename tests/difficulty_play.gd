extends 'res://tests/charter_beasts.gd'
## Real Survival field, transient settings cache only. Never write a device preference.
const OPTION='gameplay/difficulty'

func choose(value:int):
	SettingsStore.current()[OPTION]=value
	live._physics_process(1.0/60)

func run():
	SettingsStore.current()[OPTION]=2
	await setup_field()
	q.tier=3
	assert(live.writs.field.prepare(live,q,'signal'))
	q.beat=q.code.size()
	q.target=q.route[1].duplicate()
	here=S.pos(q.target)
	w.player.position=here+Vector3(0,.84,2)
	live.writs.field.sync(live,q,here)
	var key:=Foes.key(q.id,0)
	assert(live.actors.has(key))
	live.add_actor('probe/warden','boss','witch',here)
	live.add_actor('probe/wolf','animal','wolf',here+Vector3.RIGHT*6)
	var xp:int=live.xp
	var gold:int=w._inventory.gold
	var packs:int=w._inventory.packs.size()
	var wolf:Dictionary=live.actors['probe/wolf']
	wolf.quarry='@player'
	wolf.bite=live.clock-1
	var shark=live.sea_shark
	shark.body=shark.Model.new()
	live.add_child(shark.body)
	shark.phase=shark.Phase.LUNGE
	wolf.node.position=w.player.position+Vector3(1,-.84,0)
	choose(0)
	assert(wolf.quarry=='' and not wolf.has('bite'))
	assert(shark.phase==shark.Phase.IDLE and not shark.body.visible)
	live.writs.field.sync(live,q,here)
	live.add_actor('probe/bandit','enemy','bandit',here)
	for a in live.actors.values():
		if a.group in ['enemy','boss']:
			print('DIFFICULTY_FAIL Peaceful retained ',a.key)
			await stop_world()
			quit(1)
			return
	assert(live.actors.has('probe/wolf') and live.actors.has('(0, 0)/court/king'))
	assert(not live.state.has('dead/probe/warden') and not live.state.has('dead/'+key))
	assert(live.xp==xp and w._inventory.gold==gold and w._inventory.packs.size()==packs)
	assert(q.stage==2 and q.slain==[false,false])
	choose(2)
	live.writs.field.sync(live,q,here)
	assert(live.actors.has(key) and live.actors.has(Foes.key(q.id,1)))
	print('DIFFICULTY_PEACEFUL_OK')
	var beast:Dictionary=live.actors[key]
	var medium:int=beast.max_hp
	var power:int=beast.power
	var sword:int=live.attack_power(204)
	live.hit(beast,medium/2,true)
	var profile:=[]
	for mode in [1,2,3,4]:
		choose(mode)
		assert(abs(beast.hp*2-beast.max_hp)<=2)
		assert(live.attack_power(204)==sword)
		profile.append(Vector2i(beast.max_hp,beast.power))
	print('DIFFICULTY_CURVE ',profile)
	assert(profile[1]==Vector2i(medium,power))
	for i in 3:
		assert(profile[i].x<profile[i+1].x and profile[i].y<profile[i+1].y)
	live.hurt_until=0
	var health:int=live.health
	live.damage(5,'Spike trap')
	assert(health-live.health==5)
	live.hurt_until=0
	health=live.health
	shark._bite(live,here,here)
	assert(health-live.health==11)
	print('DIFFICULTY_SHARK_OK')
	choose(0)
	assert(live.try_save() and w._save_player())
	await reboot()
	q=live.writs.active(live)[q.id]
	assert(q.slain==[false,false] and q.stage==2)
	live.writs.field.sync(live,q,here)
	assert(not live.actors.has(key))
	choose(2)
	live.writs.field.sync(live,q,here)
	assert(live.actors.has(key))
	print('DIFFICULTY_RELOAD_OK')
	# A mounted cottage normally spawns only once. Its owner must return
	# without evicting the region or duplicating the building.
	var witch=live.wood_witch
	var cottage:=Node3D.new()
	live.add_child(cottage)
	var owner:='briar/probe'
	witch.active[Vector2i.ZERO]={base=lane()-Vector3.BACK*4,house=cottage,key=owner,next=0.0,warning=null}
	witch.scan_at=0
	witch.tick(live,base)
	assert(live.actors.has(owner) and live.actors[owner].title=='Briar Witch')
	print('DIFFICULTY_COTTAGE_OK')
	await stop_world()
	print('DIFFICULTY_PLAY_OK')
	quit()
