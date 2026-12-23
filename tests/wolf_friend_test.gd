extends SceneTree
## Disposable arena with the game's camera, anatomy, inventory and JSON save paths.
const Living=preload('res://scripts/living_world.gd')
const Audio=preload('res://scripts/play_audio.gd')
const DEN='den/(0, 0)'
const SITE=Vector3(8.5,10,6.5)
const FEET=SITE+Vector3.BACK*2.8
class Yard extends WorldRoot:
	var wall:=false
	var generated:=false
	var blocked:=false
	func _ready():
		set_physics_process(false)
		set_process(false)
	func get_block_world(x:int,y:int,z:int)->int:
		if blocked and x<=809: return Blocks.Id.STONE
		if generated:
			var region:Dictionary=regions.get(Vector2i(x>>8,z>>8),{})
			return -1 if region.is_empty() else WorldGen.block_at(region,x&255,y,z&255)
		return Blocks.Id.STONE if y<10 or (wall and z==8 and y<13) else Blocks.Id.AIR

var w:=Yard.new()
var live
var friend
var inv:=PlayerInventory.new()
var cam:Camera3D
var failed:=false

func _initialize(): run.call_deferred()
func check(ok:bool,label:String):
	if not ok:
		failed=true
		print('FAIL ',label)

func reload_live():
	if live: live.free()
	live=Living.new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	friend=live.wolf_friend

func step(n:int,p:=FEET):
	w.player.position=p+Vector3.UP*.84
	for i in n:
		live.clock+=.05
		live.predators.tick(live,p)
		friend.tick(live,p)

func capture(tag:String):
	if DisplayServer.get_name()=='headless': return
	await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path('user://wolf_'+tag+'.png')
	check(root.get_texture().get_image().save_png(path)==OK,'save '+tag)
	print(path)

func flush_wolf()->Dictionary:
	check(live.mana==live.max_mana and live.mana_dirty,'wolf change pending at full mana')
	w.flush_dirty()
	check(not live.mana_dirty,'wolf change flushed')
	return JSON.parse_string(FileAccess.get_file_as_string(live.path)).wolf_friend

func battle():
	# Stay is passive. Guard protects the post but does not follow passers-by.
	var q:Vector3=friend.wolf.node.position
	live.add_actor('pal','town','witch',q+Vector3.LEFT)
	live.add_actor('enemy','enemy','goblin',q+Vector3.RIGHT*1.22)
	var foe:Dictionary=live.actors.enemy
	var pal:Dictionary=live.actors.pal
	check(friend.defender(live)==null,'Stay does not draw enemies')
	foe.power=5
	foe.attack=live.clock+10
	step(30)
	check(foe.hp==foe.max_hp and pal.hp==pal.max_hp,'stay ignores enemies')
	cam.look_at(q+Vector3.UP*.7)
	friend.gear_hint(live,FEET,true)
	check(friend.profile(live).get('guard',false),'guard command')
	check(friend.defender(live)==friend.wolf.node and not friend.harm(live,0),'guard is active; empty hit rejected')
	var jaw:Node3D=friend.wolf.node.get_node('Body/Neck/Head/Jaw')
	for i in 30:
		step(1)
		if jaw.rotation.z<-.2: break
	check(jaw.rotation.z<-.2 and foe.hp==foe.max_hp,'wind-up before damage')
	await capture('snarl')
	foe.node.position=q+Vector3.BACK*2.5
	w.wall=true
	step(14)
	check(foe.hp==foe.max_hp and is_zero_approx(jaw.rotation.z),'wall cancels bite')
	w.wall=false
	foe.node.position=q+Vector3.RIGHT*1.22
	# Isolate the bite and enemy swing so neither can mask a missing dirty flag.
	foe.attack=live.clock+10
	for i in 30:
		step(1)
		if foe.hp<foe.max_hp: break
	check(foe.hp==foe.max_hp-4 and friend.wolf.node.get_meta('snap',0)>.9,'contact and recoil')
	check(friend.wolf.node.get_node('Body').position.x<.15,'short lunge avoids swallowing a goblin')
	await capture('impact')
	var saved:=flush_wolf()
	check(saved.xp==4 and saved.trained.enemy==4,'partial training and encounter credit flushed')
	check(live.aggro.pick(live,foe,foe.node.position,24)==friend.wolf.node,'bite provokes even beside player')
	foe.attack=live.clock
	step(6)
	check(friend.profile(live).hp==24 and foe.attack<=live.clock,'wolf tick cannot spend an enemy swing or hurt itself')
	for i in 18:
		step(1)
		live.foe_turn(foe,FEET,.05)
		if friend.profile(live).hp<24: break
	check(friend.profile(live).hp==21,'armor reduces 5 damage to 3')
	check(flush_wolf().hp==21,'nonlethal enemy hit flushed')
	check(Audio.deadlines.has('wolf.alarm') and Audio.deadlines.has('wolf.injury'),'warning and return blow cues')
	step(130)
	check(foe.hp<=0 and pal.hp==pal.max_hp and live.xp==0 and live.piles.is_empty(),'no friendly fire or player loot')
	check(friend.profile(live).level==2 and friend.profile(live).points==1,'level from combat')
	live.remove_actor('pal')
	check(not friend.learn(live,'strength') and friend.learn(live,'fangs') and not friend.learn(live,'fangs'),'spend one point once')
	reload_live()
	step(1)
	check(friend.profile(live).fangs==1 and friend.profile(live).points==0,'trained on disk')
	live.add_actor('brute','enemy','troll',q+Vector3.RIGHT*1.22)
	var brute:Dictionary=live.actors.brute
	brute.special_ready=INF # Exercise heavy melee, not the area slam.
	brute.power=99
	brute.attack=live.clock+.75
	for i in 30:
		step(1)
		live.foe_turn(brute,FEET,.05)
		if friend.profile(live).hp==0: break
	step(12)
	check(friend.defender(live)==null and not friend.harm(live,1),'downed wolf no longer a target')
	check(not friend.command(live,'Follow'),'cannot command downed wolf')
	check(brute.hp==brute.max_hp-5 and friend.profile(live).hp==0,'Fangs boosts damage; downed wolf stops biting')
	brute.node.position+=Vector3.RIGHT*2
	await capture('down')
	reload_live()
	step(20)
	check(friend.profile(live).hp==0 and friend.profile(live).armor,'downed persists')
	var down:float=live.state.wolf_friend.down
	check(down>0 and down<12 and is_equal_approx(flush_wolf().down,down),'partial recovery flushed')
	reload_live()
	check(is_equal_approx(live.state.wolf_friend.down,down),'resume remaining recovery')
	step(270)
	check(friend.profile(live).hp>0 and live.piles.is_empty(),'automatic recovery without loot')
	var hp:int=friend.profile(live).hp
	check(hp<friend.profile(live).max_hp and flush_wolf().hp==hp,'passive healing flushed')
	cam.look_at(friend.wolf.node.position+Vector3.UP*.7)

func more_training(p:Vector3):
	var q:Vector3=friend.wolf.node.position
	live.add_actor('dummy','enemy','zombie',q+Vector3.RIGHT*1.22)
	var dummy:Dictionary=live.actors.dummy
	dummy.no_reward=true
	dummy.attack=live.clock+30
	var before:Dictionary=friend.profile(live)
	step(220,p)
	check(dummy.hp<=0 and friend.profile(live).xp==before.xp and friend.profile(live).level==before.level,'no XP on no-reward enemies')
	live.add_actor('boss','boss','troll',q+Vector3.RIGHT*1.22)
	var boss:Dictionary=live.actors.boss
	boss.attack=live.clock+100
	step(1600,p)
	print('WOLF_BOSS ',boss.hp,'/',boss.max_hp,' player ',live.xp,' piles ',live.piles.size())
	check(boss.hp==1 and live.piles.is_empty() and live.xp==0,'no unassisted boss kill or drops')
	before=friend.profile(live)
	live.save()
	reload_live()
	step(1,p)
	live.add_actor('boss','boss','troll',q+Vector3.RIGHT*1.22)
	live.actors.boss.attack=live.clock+100
	step(100,p)
	check(live.actors.boss.hp<live.actors.boss.max_hp and friend.profile(live).xp==before.xp and friend.profile(live).level==before.level,'no infinite wolf XP by reloading the same boss')
	live.remove_actor('boss')
	before=friend.profile(live)
	check(friend.learn(live,'hide') and friend.profile(live).max_hp==before.max_hp+6,'Hide adds six HP')
	check(friend.learn(live,'spirit'),'train Spirit')
	live.add_actor('crusher','enemy','troll',q+Vector3.RIGHT*1.2)
	live.actors.crusher.special_ready=INF
	live.actors.crusher.power=100
	for i in 60:
		step(1,p)
		live.foe_turn(live.actors.crusher,p,.05)
		if friend.profile(live).hp==0: break
	check(friend.profile(live).hp==0,'second defeat')
	live.remove_actor('crusher')
	step(195,p)
	check(friend.profile(live).hp==0,'Spirit still has a recovery window')
	step(10,p)
	check(friend.profile(live).hp>0,'Spirit recovers in ten seconds')
	print('WOLF_TRAINING ',friend.profile(live))

func downtime(p:Vector3):
	var dog:Node3D=friend.wolf.node
	var body:Node3D=dog.get_node('Body')
	var farthest:=0.0
	var sniff:=false
	var resting:=false
	var returned:=false
	for i in 260:
		step(1,p)
		var dist:=dog.position.distance_to(p)
		farthest=maxf(farthest,dist)
		if 4<=dist and dist<5.7 and farthest>6: returned=true
		if body.get_node('Neck').rotation.z<-.45: sniff=true
		if body.get_node('RearLeft').rotation.z>.6 and friend.profile(live).hp>0: resting=true
	check(farthest>6 and farthest<8 and returned,'idle patrol stays local and returns')
	check(sniff and resting,'standing owner sees sniffing and rest')
	for i in 220:
		step(1,p)
		if dog.position.distance_to(p)>6: break
	var start:=dog.position
	var moved:=p+p.direction_to(start)*-.12
	w.player.velocity=Vector3.ZERO
	step(1,moved)
	check(start.distance_to(p)>6 and dog.position.distance_to(moved)<start.distance_to(moved),'feet displacement cancels patrol immediately')
	print('WOLF_IDLE radius=',farthest,' sniff=',sniff,' rest=',resting,' return=',returned)

func await_bite(p:Vector3)->bool:
	for i in 120:
		step(1,p)
		if friend.wolf.node.get_meta('snarl',0)>.35: return true
	return false

func approach_pack(p:Vector3):
	# The longer follow gap must not turn opening the pack into a chase.
	step(60,p)
	var dog:Node3D=friend.wolf.node
	var aim:=dog.position+Vector3.UP*.72
	var approach:=p.direction_to(dog.position)
	w.player.rotation.y=atan2(-approach.x,-approach.z)
	check(dog.position.distance_to(p)>4.5,'start outside pack reach')
	for i in 42:
		p+=approach/15
		w.player.position=p+Vector3.UP*.84
		cam.look_at(aim)
		live.clock+=1.0/60
		friend.tick(live,p)
	check(live.wolf_pack.can_access(live,p),'approach following Ash and reach pack')
	w.player.rotation.y=0
	cam.rotation=Vector3.ZERO

func retreat(p:Vector3):
	live.add_actor('runner','animal','deer',p+Vector3.RIGHT*14)
	var runner:Dictionary=live.actors.runner
	for i in 75:
		step(1,p)
		if friend.wolf.node.position.distance_to(p)>10: break
	check(friend.wolf.node.position.distance_to(p)>10,'wolf leaves flank for distant prey')
	for i in 36:
		p.x-=.05
		step(1,p)
	check(runner.hp==runner.max_hp and friend.wolf.node.position.distance_to(p)<8,'walking away recalls before bite')
	live.remove_actor('runner')

func hunt(p:Vector3):
	var dog:Node3D=friend.wolf.node
	var q:=dog.position
	var d:Dictionary=live.state.wolf_friend
	check(not friend.command(live,'Fetch'),'ignore unsupported order')
	live.add_actor('doe','animal','deer',q+Vector3.RIGHT*1.2)
	var doe:Dictionary=live.actors.doe
	for order in ['Stay','Guard']:
		check(friend.command(live,order),'order without aiming: '+order)
		step(100,p)
		check(dog.position==q and doe.hp==doe.max_hp,order+' keeps post instead of hunting')
	for kind in ['dog','cow','horse','sheep','chicken','pig']:
		live.add_actor(kind,'animal',kind,q+Vector3.LEFT*.8)
	for flag in ['tamed','pet','owned','domestic','no_reward']:
		live.add_actor(flag,'animal','rabbit',q+Vector3.BACK*.8)
		live.actors[flag][flag]=true
	check(friend.command(live,'Follow'),'follow from menu')
	check(await_bite(p),'idle wolf stalks wild deer')
	var moved:=p+Vector3.LEFT*.15
	w.player.velocity=Vector3.ZERO
	step(12,moved)
	check(doe.hp==doe.max_hp and is_zero_approx(dog.get_meta('snarl')),'walking interrupts imminent hunting bite even at zero reported velocity')
	check(await_bite(moved),'resume hunting only after owner stops')
	live.add_actor('danger','enemy','goblin',dog.position+Vector3.FORWARD*1.2)
	var danger:Dictionary=live.actors.danger
	danger.no_reward=true
	step(18,moved)
	check(danger.hp<danger.max_hp and doe.hp==doe.max_hp,'defense interrupts hunting windup')
	live.remove_actor('danger')
	var before:=int(d.xp)
	step(200,moved)
	check(doe.hp<=0 and not live.actors.has('doe') and live.state.get('dead/doe')==w._day,'wild deer death recorded')
	for a in live.actors.values(): check(a.hp==a.max_hp,'protect '+a.kind)
	check(live.xp==0 and d.xp==before and inv.packs.is_empty(),'no farm XP or duplicate ground loot')
	check(is_equal_approx(flush_wolf().hunt_wait,d.hunt_wait),'active hunting cooldown flushed')
	var store=preload('res://scripts/chest_store.gd')
	var spoils:={}
	for stack in store.slots(live,store.WOLF):
		if not stack.is_empty(): spoils[stack.id]=spoils.get(stack.id,0)+stack.count
	check(spoils==Living.Hunt.drops('deer'),'exactly one set of deer drops in wolf pack')
	reload_live()
	step(1,moved)
	live.add_actor('doe','animal','deer',q)
	live.add_actor('hare','animal','rabbit',friend.wolf.node.position+Vector3.RIGHT)
	var hare:Dictionary=live.actors.hare
	step(160,moved)
	check(not live.actors.has('doe') and hare.hp==hare.max_hp,'reload cannot farm the herd')
	step(1000,moved)
	check(hare.hp<=0 and live.xp==0 and friend.profile(live).xp==before,'rabbit hunt after rest, no XP')
	live.add_actor('prowler','animal','coyote',friend.wolf.node.position+Vector3.RIGHT*1.2)
	var predator:Dictionary=live.actors.prowler
	predator.quarry='@player'
	for i in 40:
		live.clock+=.05
		friend.tick(live,moved)
	check(predator.hp<predator.max_hp,'defend against non-wolf predators')
	if live.actors.has('prowler'): live.remove_actor('prowler')
	print('WOLF_HUNT deer=',doe.hp,' rabbit=',hare.hp,' spoils=',spoils)

func recall(p:Vector3):
	check(friend.command(live,'Guard'),'post from menu')
	reload_live()
	step(1,p)
	check(friend.profile(live).guard and friend.wolf.is_empty(),'distant guard remains unloaded')
	check(not friend.command(live,'Stay') and not friend.command(live,'Guard'),'no remote posting')
	check(friend.command(live,'Follow'),'recall from unloaded post')
	reload_live()
	step(1,p)
	check(not friend.profile(live).stay and friend.wolf.node.position.distance_to(p)<4,'recall on disk')

func travel():
	# A different, generated region replaces the arena. There is no support
	# during the handover, then the wolf should find safe feet on the new map.
	w.generated=true
	var p:=Vector3(-520.5,100,72.5)
	step(2,p)
	check(not friend.wolf.node.visible,'no floating wolf while region streams')
	var region:=WorldGen.generate_region(w._cfg_seed,-3,0)
	w.regions[Vector2i(-3,0)]=region
	for x in range(-535,-522):
		var h:int=live.ground(x,72)
		if h>0 and live.clear_body(Vector3(x+.5,h,72.5),.36):
			p=Vector3(x+.5,h,72.5)
			break
	step(50,p)
	var q:Vector3=friend.wolf.node.position
	check(friend.wolf.node.visible and q.distance_to(p)<=8 and live.clear_body(q,.36),'land on generated ground')
	check(live.floor_at(floori(q.x),roundi(q.y),floori(q.z),true)==q.y,'feet on solid ground')
	live.save()
	reload_live()
	step(3,p)
	check(friend.wolf.node.visible and friend.wolf.node.position.distance_to(p)<=8,'reload generated region')
	print('WOLF_TRAVEL ',p,' -> ',friend.wolf.node.position)

func setup():
	w.streaming=false
	w._save_base='user://wolf_test_%s'%Time.get_ticks_usec()
	w.rd=preload('res://tests/mesher_test.gd')._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	inv.save_path_override=w._seed_save_dir().path_join('player_save.json')
	w.add_child(inv)
	w._inventory=inv
	w._inv_loaded=true
	inv.ensure_ready()
	w.player=preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive=true
	w.player.position=FEET+Vector3.UP*.84
	w.add_child(w.player)
	cam=w.player.camera()
	cam.look_at(SITE+Vector3.UP*.75)
	reload_live()
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-50,27,0)
	sun.shadow_enabled=true
	w.add_child(sun)
	var ground:=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.position=SITE
	ground.scale=Vector3.ONE*8
	ground.material_override=StandardMaterial3D.new()
	ground.material_override.albedo_color=Color('747e52')
	w.add_child(ground)

func run():
	setup()
	await physics_frame
	set_meta('audio_probe',true)
	live.add_actor(DEN,'animal','wolf',SITE)
	inv.add(312,2)
	inv.select_item(312)
	check(friend.profile(live).is_empty(),'old save has no wolf')
	check(friend.defender(live)==null and not friend.harm(live,1),'absent wolf cannot take damage')
	check(not friend.command(live,'Follow'),'menu orders require a bond')
	w.wall=true
	check(friend.gear_hint(live,FEET,true)=='' and inv.count_of(312)==2,'wall protects Bone')
	w.wall=false
	check('Bone' in friend.gear_hint(live,FEET,false) and inv.count_of(312)==2,'preview only')
	friend.gear_hint(live,FEET,true)
	check(inv.count_of(312)==1 and not live.actors.has(DEN),'tame once')
	step(50)
	check(live.health==20 and live.piles.is_empty() and live.xp==0,'no attacks or loot')
	check(not live.strike(cam,4,true),'no friendly fire')
	reload_live()
	step(1)
	live.add_actor(DEN,'animal','wolf',SITE)
	check(not live.actors.has(DEN) and friend.profile(live).get('level')==1,'one bond across disk reload')
	check(Audio.deadlines.has('wolf.feed'),'taming cue')
	check(inv.load_from_disk() and inv.count_of(312)==1,'Bone consumed on disk')
	inv.select_item(312)
	live.add_actor('second','animal','wolf',FEET+Vector3.RIGHT*2.8)
	cam.look_at(FEET+Vector3.RIGHT*2.8+Vector3.UP*.7)
	friend.gear_hint(live,FEET,true)
	check(inv.count_of(312)==1 and live.actors.has('second') and not friend.profile(live).stay,'cannot replace bond')
	live.remove_actor('second')
	cam.look_at(friend.wolf.node.position+Vector3.UP*.7)
	await capture('collar')
	inv.add(644,2)
	inv.select_item(644)
	friend.gear_hint(live,FEET,true)
	friend.gear_hint(live,FEET,true)
	check(inv.count_of(644)==1 and friend.profile(live).armor,'equip exactly once')
	await capture('barding')
	var post:Vector3=friend.wolf.node.position
	inv.select_slot(8)
	friend.gear_hint(live,FEET,true)
	var far:=FEET+Vector3.RIGHT*800
	step(2,far)
	check(friend.profile(live).stay and not friend.wolf.node.visible,'stay unloaded')
	reload_live()
	step(1,far)
	check(friend.profile(live).stay and friend.profile(live).armor,'stay and armor persisted')
	step(2)
	check(friend.wolf.node.position.distance_to(post)<.01,'return to post')
	check(friend.wolf.node.has_node('Body/Barding'),'barding restored')
	check(inv.load_from_disk() and inv.count_of(644)==1,'armor consumed on disk')
	inv.select_slot(8)
	await battle()
	friend.gear_hint(live,FEET,true)
	step(10,FEET+Vector3.RIGHT*6)
	check(friend.wolf.node.position.x>SITE.x+1,'walk to owner')
	step(2,far)
	check(friend.wolf.node.visible and friend.wolf.node.position.distance_to(far)<4,'catch up across regions')
	live.save()
	reload_live()
	step(2,far)
	check(friend.wolf.node.position.distance_to(far)<4,'long trip reload')
	more_training(far)
	# A post-save edit buries the old location. Restore beside the player,
	# never inside the obstruction or in an endless hidden state.
	live.state.wolf_friend.feet=[805.5,10,9.5]
	live.save()
	w.blocked=true
	reload_live()
	step(20,far+Vector3.RIGHT*4)
	check(not friend.wolf.is_empty() and friend.wolf.node.visible and friend.wolf.node.position.x>=810,'recover blocked save')
	w.blocked=false
	downtime(far+Vector3.RIGHT*4)
	approach_pack(far+Vector3.RIGHT*4)
	retreat(far+Vector3.RIGHT*4)
	hunt(far+Vector3.RIGHT*4)
	recall(FEET)
	travel()
	w.free()
	if not failed: print('WOLF_FRIEND_OK')
	quit(int(failed))
