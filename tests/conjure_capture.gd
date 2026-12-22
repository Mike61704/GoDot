extends 'res://tests/conjure_test.gd'
## Windowed, --audio-driver Dummy. Writes only under the disposable user dir.
func run():
	root.add_child(world)
	world.add_child(world.player)
	world.add_child(world._inventory)
	world.add_child(live)
	live.set_physics_process(false)
	live.get_node('Status').hide()
	world.player.position = FEET+Vector3.UP*.84
	guild = live.conjure
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.fov = 46
	var sun := DirectionalLight3D.new()
	world.add_child(sun)
	sun.rotation_degrees = Vector3(-53,35,0)
	sun.shadow_enabled = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color('27354a')
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color('b1c4f2')
	env.ambient_light_energy = .63
	camera.environment = env
	for i in 12:
		var tile := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1,.3,18)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color('757165') if i%2 else Color('69665d')
		box.material = mat
		tile.mesh = box
		world.add_child(tile)
		tile.position = Vector3(i-4.5,-.15,0)
	guild.join(live)
	live.state.conjuration.level=3
	var i := 0
	for form in guild.profile(live).unlocked:
		live.mana = 100
		guild.choose(live,form)
		if not guild.cast(live):
			quit(1)
			return
		var spirit:Node3D = guild.ally.node
		camera.position = spirit.position+Vector3(2.7,1.55,-3.7)
		camera.look_at(spirit.position+Vector3.UP*.95)
		advance(.75)
		await snap(form,'idle')
		var key := 'test'+str(i)
		live.add_actor(key,'enemy','orc',spirit.position+Vector3.RIGHT*3.7)
		var orc:Dictionary = live.actors[key]
		orc.node.rotation.y = -PI/2
		var posed := false
		for step in 180:
			advance(1.0/60)
			if form=='Spirit Knight' and not posed and spirit.has_meta('swing_start') and live.clock-spirit.get_meta('swing_start')>=.14:
				var focus := spirit.position.lerp(orc.node.position,.5)
				camera.position = focus+Vector3(.65,1.55,4.45)
				camera.look_at(focus+Vector3.UP*.95)
				await snap(form,'windup')
				posed = true
				check(orc.hp==orc.max_hp and spirit.torso.get_node('RightArm').rotation.x < -1.9,'loaded swing before impact')
			if orc.hp<orc.max_hp: break
		var middle := spirit.position.lerp(orc.node.position,.5)
		camera.position = middle+Vector3(.65,1.55,4.45)
		camera.look_at(middle+Vector3.UP*.95)
		await snap(form,'hit')
		if form=='Spirit Knight':
			var blade:MeshInstance3D = spirit.torso.get_node('RightArm/RightHand/Equipment')
			var blade_box := blade.global_transform*blade.get_aabb()
			var rig:Node3D=spirit.torso
			var front:Node3D=rig.get_node('RightLeg')
			var rear:Node3D=rig.get_node('LeftLeg')
			check(posed and absf(front.rotation.x-rear.rotation.x)>.42,'braced feet on contact')
			advance(.57)
			check(absf(front.rotation.x-rear.rotation.x)<.01 and absf(rig.rotation.x)<.01,'reset stance after recovery')
			await snap(form,'recover')
			print('Sword ',blade_box,' vs foe ',orc.node.position)
			check(blade_box.end.x>=orc.node.position.x-.35,'blade reaches the orc on the damage frame')
		print(form,' damage: ',orc.max_hp-orc.hp)
		check(orc.hp<orc.max_hp,form+' combat')
		live.remove_actor(key)
		advance(31)
		await create_timer(.7).timeout
		i+=1
	live.state.arcana={cohort=2}
	for form in guild.profile(live).unlocked:
		live.mana=100
		guild.choose(live,form)
		check(guild.cast(live),'cohort cast '+form)
		advance(2.1)
	camera.position=FEET+Vector3(.4,2.6,7.8)
	camera.look_at(FEET+Vector3.UP)
	await snap('cohort','patrol')
	var party:Array=guild.defenders()
	if party.size()==3:
		check(guild.harm(live,party[0],9),'hurt Knight')
		advance(.06)
		await snap('cohort','hurt')
		advance(.9)
		await snap('cohort','walk')
	print('CONJURE_CAPTURE ',OS.get_user_data_dir(),' failures=',failures)
	world.free()
	await process_frame
	await process_frame
	quit(int(failures>0))

func snap(form:String, pose:String):
	for j in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png('user://'+form.to_snake_case()+'_'+pose+'.png')==OK,'save '+form)
