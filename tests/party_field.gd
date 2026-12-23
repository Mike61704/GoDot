extends SceneTree
## The actual bonded wolf and a new member's first Knight, not target dummies.
const Yard=preload('res://tests/conjure_test.gd').Yard
const Sim=preload('res://scripts/living_world.gd')
const DT=1.0/60
func _initialize(): run.call_deferred()

var failures := 0

func check(ok:bool,label:String):
	if not ok:
		failures+=1
		print('FAIL ',label)

class Pass extends Yard:
	func get_block_world(x:int,y:int,z:int)->int:
		if z<-85 and absi(x)>1 and y<4: return Blocks.Id.STONE
		return super.get_block_world(x,y,z)

func formation():
	var w=Pass.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	var live=Sim.new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	w.regions[Vector2i.ONE]={}
	w.player.add_child(Camera3D.new())
	live.next_scan=INF
	live.predators.next_scan=INF
	live.get_node('Status').hide()
	w._inventory.set_creative(false)
	var p:=Vector3(.5,0,.5)
	w.player.position=p+Vector3.UP*.84
	live.state.wolf_friend={source='den/test',feet=[-1.5,0,.5],order='Follow'}
	live.state.conjuration={joined=true,level=3}
	live.state.arcana={cohort=2,duration=3}
	for form in live.conjure.FORMS:
		live.mana=100
		assert(live.conjure.choose(live,form) and live.conjure.cast(live))
		for i in 130:
			live._physics_process(DT)
	var members:Array=live.aggro.defenders(live)
	assert(members.size()==4)
	for phase in ['idle','walk','sprint','rest','pass']:
		var nearest:=INF
		var farthest:=0.0
		var spread:=INF
		var in_lane:=0
		for i in 360:
			var speed:float = {'walk':5.0,'sprint':8.0,'pass':5.0}.get(phase,0.0)
			p+=Vector3.FORWARD*speed*DT
			w.player.position=p+Vector3.UP*.84
			live._physics_process(DT)
			if phase=='pass' and i<250: continue
			for a in members:
				var offset:Vector3=a.position-p
				nearest=minf(nearest,offset.length())
				farthest=maxf(farthest,offset.length())
				if offset.z<0 and absf(offset.x)<1.25: in_lane+=1
				for b in members:
					if a!=b: spread=minf(spread,a.position.distance_to(b.position))
		print('WAYFARERS ',phase,' near=',nearest,' far=',farthest,' spread=',spread,' in_lane=',in_lane)
		if phase=='pass':
			check(nearest>=2 and farthest<=8.5 and spread>1.1 and in_lane==0,'compress safely through three-wide passage')
		else: check(nearest>=4 and farthest<=8 and spread>1.65 and in_lane==0,phase+' formation')
		if phase=='idle' and DisplayServer.get_name()!='headless':
			await portrait(w,p)
	w.queue_free()
	await process_frame
	await process_frame

func portrait(w,p:Vector3):
	var sun:=DirectionalLight3D.new()
	w.add_child(sun)
	sun.rotation_degrees=Vector3(-55,30,0)
	sun.shadow_enabled=true
	var floor_mesh:=MeshInstance3D.new()
	floor_mesh.mesh=PlaneMesh.new()
	floor_mesh.scale=Vector3.ONE*14
	floor_mesh.material_override=StandardMaterial3D.new()
	floor_mesh.material_override.albedo_color=Color('747e52')
	w.add_child(floor_mesh)
	var cam:=Camera3D.new()
	w.add_child(cam)
	cam.position=p+Vector3(0,8,-7)
	cam.fov=48
	cam.make_current()
	cam.look_at(p+Vector3.BACK*2.5)
	for i in 2: await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path('user://wayfarers.png')
	assert(root.get_texture().get_image().save_png(path)==OK)
	print(path)

func run():
	await formation()
	for wolf in [false,true]:
		var w=Yard.new()
		root.add_child(w)
		w.add_child(w.player)
		w.add_child(w._inventory)
		var live=Sim.new()
		w._living=live
		w.add_child(live)
		live.set_physics_process(false)
		w._inventory.set_creative(false)
		var p:=Vector3(.5,0,.5)
		w.player.position=p+Vector3.UP*.84
		live.clock=10
		if wolf:
			live.state.wolf_friend={source='den/test',feet=[2.5,0,.5],order='Follow'}
			live.wolf_friend.tick(live,p)
		else:
			live.mana=100
			assert(live.conjure.join(live) and live.conjure.cast(live))
		var party:Array=live.aggro.defenders(live)
		assert(party.size()==1)
		var ally:Node3D=party[0]
		var hp:int=live.wolf_friend.profile(live).hp if wolf else live.conjure.defenders()[0].hp
		var direction:=p.direction_to(ally.position)
		live.add_actor('chaser','enemy','bandit',p+direction*6.0)
		var foe:Dictionary=live.actors.chaser
		foe.hp=80
		foe.max_hp=80
		foe.attack=0.0
		var first:=-1
		var struck:=false
		for i in 180:
			if i<55: p-=direction*.055
			w.player.position=p+Vector3.UP*.84
			live.clock+=DT
			live.wolf_friend.tick(live,p)
			live.conjure.tick(live,p)
			if foe.hp<80 and first<0: first=i
			if foe.hp<=0: break
			live.foe_turn(foe,p,DT)
			var remaining:int=live.wolf_friend.profile(live).hp if wolf else live.conjure.defenders()[0].hp
			if remaining<hp: struck=true
		print('WOLF' if wolf else 'KNIGHT',' first hit frame=',first,' enemy HP=',foe.hp,' retaliated=',struck,' player HP=',live.health)
		assert(first>=0 and first<100 and struck and live.health==live.max_health)
		# Two untrained bites (4 each) or three knight swings (9 each).
		assert(foe.hp<=72 if wolf else foe.hp<=53)
		if live.actors.has('chaser'): live.actors.erase('chaser')
		var origin:=ally.position
		var distance:=0.0
		for i in 300:
			live.clock+=DT
			live.wolf_friend.tick(live,p)
			live.conjure.tick(live,p)
			if i==80: origin=ally.position
			if i>80: distance=maxf(distance,origin.distance_to(ally.position))
		print('patrol travel=',distance)
		for i in 170:
			p.z+=.07
			w.player.position=p+Vector3.UP*.84
			live.clock+=DT
			live.wolf_friend.tick(live,p)
			live.conjure.tick(live,p)
		print('following gap=',ally.position.distance_to(p))
		check(ally.position.distance_to(p)>=4 and ally.position.distance_to(p)<=8,'follow at walking pace')
		assert(distance>.6,'companions should roam after combat')
		w.queue_free()
		await process_frame
		await process_frame
	if not failures: print('PARTY_FIELD_OK')
	quit(int(failures>0))
