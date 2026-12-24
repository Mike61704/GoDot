extends 'res://tests/party_field.gd'
## Replay the same feet trace twice. Only the real player/camera yaw changes.
const Player=preload('res://scenes/player.tscn')
var reference:Array[Transform3D]=[]

func run():
	check(await replay(false),'fixed view replay completed')
	check(await replay(true),'turning replay completed')
	for hz in [60,20]: await sentries(hz)
	if not failures: print('PARTY_WANDER_OK')
	quit(int(failures>0))

func replay(spin:bool):
	var w=Yard.new()
	root.add_child(w)
	w.player.free()
	w.player=Player.instantiate()
	w.player.external_drive=true
	w.add_child(w.player)
	w.add_child(w._inventory)
	w._inventory.set_creative(false)
	var live=Sim.new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.get_node('Status').hide()
	w.regions[Vector2i.ONE]={}
	live.next_scan=INF
	live.predators.next_scan=INF
	var p:=Vector3(.5,0,.5)
	w.player.position=p+Vector3.UP*.84
	live.state.wolf_friend={source='den/test',feet=[5.5,0,1.5],order='Follow'}
	live.state.conjuration={joined=true,level=3}
	live.state.arcana={cohort=2,duration=3}
	for form in live.conjure.FORMS:
		live.mana=100
		if not live.conjure.choose(live,form) or not live.conjure.cast(live): return false
		for i in 130: live._physics_process(DT)
	var party:Array=live.aggro.defenders(live)
	if party.size()!=4: return false
	var cursor:=0
	for phase in ['idle','walk','stop','resume']:
		var dir:Vector3={'walk':Vector3.FORWARD,'resume':Vector3.RIGHT}.get(phase,Vector3.ZERO)
		var peak:=0.0
		var drift:=0.0
		var yaw_error:=0.0
		var changing:=0.0
		var separation:=INF
		var bearings:=[{}, {}, {}, {}]
		var travel:=[0.0,0.0,0.0,0.0]
		var paused:=[0,0,0,0]
		var mixed:=0
		var spread:=INF
		var nearest:=INF
		var farthest:=0.0
		var lane:=0
		for i in (720 if phase=='stop' else 480):
			var before:=party.map(func(a): return a.position)
			p+=dir*5.0*DT
			w.player.position=p+Vector3.UP*.84
			w.player.view_yaw=TAU*(i+1)/120.0 if spin else 0.0
			w.player.rotation.y=w.player.view_yaw
			if i==59 and spin: assert(w.player.camera().global_basis.z.z<-.99)
			live._physics_process(DT)
			var resting:=0
			for j in party.size():
				var q:Vector3=party[j].position
				if spin:
					drift=maxf(drift,q.distance_to(reference[cursor].origin))
					yaw_error=maxf(yaw_error,party[j].basis.z.distance_to(reference[cursor].basis.z))
				else: reference.append(party[j].transform)
				cursor+=1
				# Exclude the brief regroup at a real change of direction.
				var step:=q.distance_to(before[j])
				if phase!='idle' and i<120:
					changing=maxf(changing,step/DT)
					for k in j: separation=minf(separation,q.distance_to(party[k].position))
					continue
				if step>.001:
					var heading:Vector3=q-before[j]
					bearings[j][roundi(atan2(heading.x,heading.z)*8)]=true
				peak=maxf(peak,step/DT)
				travel[j]+=step
				if step<.0001:
					paused[j]+=1
					resting+=1
				for k in j: spread=minf(spread,q.distance_to(party[k].position))
				var offset:=q-p
				nearest=minf(nearest,offset.length())
				farthest=maxf(farthest,offset.length())
				if dir.dot(offset)>0 and absf(dir.cross(offset).y)<1.25: lane+=1
			if resting>0 and resting<party.size(): mixed+=1
			if spin and phase=='idle' and i in [389,479] and DisplayServer.get_name()!='headless':
				await photograph(w,p,i)
		if spin:
			print('WANDER ',phase,' yaw_delta=',drift,' facing=',yaw_error,' transition=',changing,' clearance=',minf(spread,separation),' speed=',peak,' travel=',travel,' paused=',paused,' mixed=',mixed,' range=',nearest,'..',farthest,' spread=',spread,' lane=',lane)
			check(changing<9.65 and separation>1.65,phase+' safe regrouping')
			check(drift<.001 and yaw_error<.001,phase+' camera does not steer anyone')
			check(nearest>=4 and farthest<=8 and spread>1.65 and lane==0,phase+' spacing')
			if dir==Vector3.ZERO:
				check(bearings.all(func(b): return b.size()>=3),phase+' explore off the original spoke')
				check(peak<2.4 and travel.min()>2 and paused.min()>30 and mixed>120,phase+' independent walks and breaks')
			else:
				check(travel.min()>27,phase+' follows actual displacement')
				check(paused.max()<10 and peak<5.25,phase+' steady walking pace, no stop-start sprinting')
	w.queue_free()
	await process_frame
	await process_frame
	return cursor==(3*480+720)*4

# A player looking around a work site is not setting off down a new road
# every time they strafe. Exercise the actual casts, ground probes and gait.
func sentries(hz:int):
	var w=Yard.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	var live=Sim.new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	w._inventory.set_creative(false)
	var base:=Vector3(-224.5,0,-432.25)
	w.player.position=base+Vector3.UP*.84
	live.state.conjuration={joined=true,level=5}
	live.state.arcana={cohort=2,duration=3}
	var dt:=1.0/hz
	for form in live.conjure.FORMS:
		live.mana=100
		check(live.conjure.choose(live,form) and live.conjure.cast(live),'three sentries')
		for i in (hz*2+1):
			live.clock+=dt
			live.conjure.tick(live,base)
	var group:Array=live.conjure.defenders()
	check(group.size()==3,'three distinct spirits')
	for phase in ['watch','strafe','dodge','circle','settle']:
		var frames:int=hz*(18 if phase=='watch' else 10)
		for s in group: s.end=live.clock+20 # keep all three present for each trace
		var peak:=0.0
		var travel:=[0.,0.,0.]
		var rests:=[0,0,0]
		var peak_rest:=[0,0,0]
		for i in frames:
			var p:=base
			# End each motion phase exactly at the starting position: an
			# extra jump to base on frame one of 'settle' is not idle.
			var angle:float=TAU*(i+1)/frames
			if phase=='strafe': p.x+=2.2*sin(3*angle)
			if phase=='dodge': p.x+=2.2*sin(4*angle)
			if phase=='circle': p+=3.2*Vector3(cos(2*angle)-1,0,sin(2*angle))
			w.player.position=p+Vector3.UP*.84
			w.player.rotation.y=i*dt*2.0
			var before:=group.map(func(s):return s.node.position)
			live.clock+=dt
			live.conjure.tick(live,p)
			for j in group.size():
				var distance:float=before[j].distance_to(group[j].node.position)
				travel[j]+=distance
				peak=maxf(peak,distance/dt)
				rests[j]=rests[j]+1 if distance<.001 else 0
				peak_rest[j]=maxi(peak_rest[j],rests[j])
		print('SENTRY ',hz,' ',phase,' peak=',peak,' travel=',travel,' still_frames=',peak_rest)
		if phase=='watch':
			check(peak<1.7 and travel.max()<13.5 and peak_rest.min()>=3*hz,'unhurried patrols with long rests')
		elif phase=='strafe':
			check(peak<4.6 and travel.max()<30,'no flank sprints on repeated sidesteps')
		elif phase=='dodge':
			check(peak<5.7 and travel.max()<38,'no sprint on faster strafes')
		elif phase=='circle':
			check(peak<4.3 and travel.max()<42,'no orbiting on tight turns')
		else:
			check(peak<3.1 and peak_rest.min()>=hz,'regroup without sprinting')
	w.queue_free()
	await process_frame

func photograph(w,p:Vector3,frame:int):
	if not w.has_node('Overview'):
		var sun:=DirectionalLight3D.new()
		w.add_child(sun)
		sun.rotation_degrees=Vector3(-55,30,0)
		sun.shadow_enabled=true
		for marker in [false,true]:
			var plane:=MeshInstance3D.new()
			plane.mesh=PlaneMesh.new()
			plane.scale=Vector3.ONE*(.45 if marker else 20.0)
			plane.position=p+Vector3.UP*(.01 if marker else 0.0)
			plane.material_override=StandardMaterial3D.new()
			plane.material_override.albedo_color=Color('d5b578' if marker else '747e52')
			w.add_child(plane)
		var camera:=Camera3D.new()
		camera.name='Overview'
		w.add_child(camera)
		camera.position=p+Vector3(0,9,-8)
		camera.fov=50
		camera.make_current()
		camera.look_at(p+Vector3.BACK*2.5)
	for i in 2: await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path('user://party_wander_%d.png'%frame)
	check(root.get_texture().get_image().save_png(path)==OK,'capture patrol')
	print(path)
