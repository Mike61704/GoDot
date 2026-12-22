extends SceneTree
const Live = preload('res://scripts/living_world.gd')
const Torch = preload('res://scripts/torch_model.gd')
const B = Blocks.Id
const P = Vector3(132.5,18,17.5)

func _initialize(): run.call_deferred()

func mount(w):
	var live=Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.vaults.scan(live,P)
	live.next_scan=INF # isolate from unrelated surface villagers and wildlife
	return live

func step(live,seconds:=15.0):
	live.clock+=seconds
	live._physics_process(1.0/60.0)

func run():
	var w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.player.free()
	w.player=preload('res://tests/combat_balance.gd').Player.new()
	w.setup()
	w.player.position=P+Vector3.UP*.84
	var cam:=Camera3D.new()
	w.player.add_child(cam)
	cam.position.y=.65
	var live=mount(w)
	print('CAVE_SEED ',w._cfg_seed,' feet ',P)
	var torch=Torch.new(true)
	w.player.add_child(torch)
	step(live)
	assert(live.actors.is_empty())
	torch.visible=false
	var placed=Torch.new(false)
	w.add_child(placed)
	placed.position=P+Vector3.RIGHT
	step(live)
	assert(live.actors.is_empty())
	placed.free()
	w._inventory.equipped.belt=524
	step(live)
	assert(live.belt_lantern.light.is_visible_in_tree() and live.actors.is_empty())
	w._inventory.equipped.erase('belt')
	var spot:=SpotLight3D.new()
	w.add_child(spot)
	spot.position=P+Vector3.LEFT*7+Vector3.UP
	step(live)
	assert(live.actors.size()==1 and live.actors.values()[0].home.distance_to(spot.position)>5)
	live.remove_actor(live.actors.keys()[0])
	spot.light_energy=0
	var rd:Dictionary=w.regions[Vector2i.ZERO]
	var plan:Dictionary=live.vaults.plans[Vector2i.ZERO]
	if not plan.is_empty(): assert(not live.cave_encounters._buried(live,plan.boss))
	assert(not live.cave_encounters._buried(live,Vector3i(132,live.ground(132,17),17)))
	var original:PackedByteArray=rd.blocks.duplicate()
	for id in [B.WATER,B.STONE]:
		for dir in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
			var c:Vector3i=Vector3i(P.floor())+dir
			WorldGen.set_block(rd,c.x,c.y,c.z,id)
			WorldGen.set_block(rd,c.x,c.y+1,c.z,id)
		step(live)
		assert(live.actors.is_empty())
	rd.blocks=original
	step(live)
	assert(live.actors.size()==1)
	step(live,2)
	assert(live.actors.size()==1)
	step(live)
	assert(live.actors.size()==2)
	for a in live.actors.values():
		print(a.kind,' ',a.home)
		assert(a.group=='enemy' and a.home.distance_to(P)>=7 and a.hp==a.max_hp)
		assert(live.clear_body(a.home,.45))
	step(live)
	assert(live.actors.size()==2)
	w.player.position+=Vector3.RIGHT*60
	step(live)
	assert(live.actors.is_empty())
	w.player.position=P+Vector3.UP*.84
	step(live)
	step(live)
	assert(live.actors.size()==2)
	for a in live.actors.values(): a.stagger_until=INF
	for a in live.actors.values():
		a.stagger_until=0
		var hp:int=live.health
		for frame in 360:
			live._physics_process(1.0/60)
			a.node._process(1.0/60)
			if a.has('tell'): a.tell._process(1.0/60)
			if live.health<hp: break
		print('contact ',a.kind,' health ',live.health,' at ',a.node.position)
		assert(live.health<hp and a.node.position.distance_to(P)<3)
		var packs:int=w._inventory.packs.size()
		live.hit(a,10000,true)
		assert(w._inventory.packs.size()==packs+1)
	live.free()
	live=mount(w)
	step(live)
	assert(live.actors.is_empty())
	w._day+=1
	step(live)
	assert(live.actors.size()==1)
	var mine:Dictionary=w.regions[Vector2i.ZERO].old_mine
	assert(not mine.is_empty())
	w.player.position=Vector3(mine.mouth+mine.runs[0][1]*12)+Vector3(.5,.84,.5)
	step(live)
	assert(live.actors.size()==1)
	var foe:Dictionary=live.actors.values()[0]
	var foot:=Vector3i(foe.home.floor())
	print('SHAFT feet ',w.player.position-Vector3.UP*.84,' spawn ',foe.kind,' ',foe.home,' runs ',mine.runs)
	var in_shaft:=false
	for drift in mine.runs:
		for j in drift[2]:
			if foot.distance_squared_to(drift[0]+drift[1]*j)<=1: in_shaft=true
	assert(in_shaft)
	print('CAVE_ENCOUNTERS_OK')
	w.free()
	quit()
