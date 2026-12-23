extends 'res://tests/party_field.gd'
## Replay the same feet trace twice. Only the real player/camera yaw changes.
const Player=preload('res://scenes/player.tscn')
var reference:Array[Transform3D]=[]

func run():
	check(await replay(false),'fixed view replay completed')
	check(await replay(true),'turning replay completed')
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
