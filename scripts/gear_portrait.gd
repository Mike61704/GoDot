extends SubViewportContainer

var hero := Node3D.new()
var gear:Dictionary
var turn := -.35

func brick(x:float,y:float,z:float,w:float,h:float,d:float,tone:String) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(w,h,d)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tone)
	mesh.material = mat
	part.mesh = mesh
	part.position = Vector3(x,y,z)
	hero.add_child(part)

func metal(slot:String,base:String) -> String:
	if not gear.has(slot): return base
	if Items.royal(gear[slot]): return preload('res://scripts/royal_gear.gd').BLUE
	return ["80513c","96a9b4","deb059","4ac6c7"][int((gear[slot]-250)/4)]

func build(worn:Dictionary) -> void:
	gear = worn
	stretch = true
	size = Vector2(236,316)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	add_child(view)
	view.add_child(hero)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.05
	cam.position = Vector3(0,1.8 if Items.royal(gear.get('head',0)) else 1.64,5)
	cam.rotation_degrees.x = -6
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34,-30,0)
	sun.light_energy = 1.25
	view.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12,65,0)
	fill.light_energy = .62
	view.add_child(fill)
	var hair := '482d27'
	var skin := 'dfaa79'
	var chest := metal('chest','286460')
	var raised:=Items.royal(gear.get('weapon',0))
	if gear.get('belt',0)==524:
		brick(.29,.92,.26,.07,.16,.08,'704323')
		brick(.29,.76,.31,.17,.21,.16,'ffe289')
		for y in [.64,.88]: brick(.29,y,.31,.23,.055,.22,'ad6c27')
		for x in [.20,.38]: brick(x,.76,.40,.024,.21,.025,'694420')
		brick(.29,.92,.31,.15,.04,.16,'e3a849')
	if gear.has('cloak'): brick(0,1,-.24,1.02,1.32,.11,'276353')
	brick(0,1.21,0,.67,.8,.41,chest)
	brick(0,.91,0,.72,.14,.46,'543325')
	brick(0,.91,.24,.17,.12,.04,'f4b851')
	brick(0,1.62,0,.73,.16,.48,'a13d2d')
	brick(0,2,0,.66,.67,.62,skin)
	brick(0,2.27,0,.7,.19,.68,hair)
	brick(0,1.77,.31,.46,.13,.05,hair)
	brick(0,1.92,.33,.12,.13,.1,'bc7a51')
	for s in [-1,1]:
		brick(s*.185,.55,0,.32,.63,.36,metal('legs','364056'))
		brick(s*.185,.18,.05,.35,.32,.49,metal('feet','583526'))
		brick(s*.49,1.26,0,.26,.57,.31,chest)
		brick(s*.49,1.49,0,.32,.23,.42,chest)
		if raised and s<0:
			# Bend the elbow so the blade clears the pauldron, even in profile.
			# The leather cuff wraps the sleeve instead of sharing its side faces.
			brick(-.49,1.01,.08,.28,.22,.50,'614230')
			brick(-.49,1.01,.41,.24,.20,.24,skin)
		else:
			brick(s*.49,.96,0,.28,.18,.34,'614230')
			brick(s*.49,.81,.01,.24,.18,.29,skin)
		brick(s*.3,2.1,.26,.1,.38,.14,hair)
		brick(s*.16,2.02,.314,.13,.09,.025,'fff5da')
		brick(s*.14,2.02,.33,.065,.09,.03,'17363d')
		brick(s*.16,2.12,.325,.17,.045,.03,hair)
		if gear.has('head') and not Items.royal(gear.head): brick(s*.345,2.08,0,.09,.43,.68,metal('head',''))
		if gear.has('ring1' if s<0 else 'ring2'):
			if raised and s<0: brick(-.55,1.01,.54,.08,.06,.04,'fed876')
			else: brick(s*.49,.81,.17,.1,.06,.04,'fed876')
	if Items.royal(gear.get('head',0)):
		var helm:=MeshInstance3D.new()
		helm.mesh=preload('res://scripts/frontier_assets.gd').model(gear.head)
		helm.position.y=2.2
		hero.add_child(helm)
	elif gear.has('head'):
		brick(0,2.33,0,.82,.26,.76,metal('head',''))
		brick(0,2.2,0,.85,.075,.8,'d5ae60')
	if Items.royal(gear.get('chest',0)):
		var plate:=MeshInstance3D.new()
		plate.mesh=preload('res://scripts/frontier_assets.gd').model(gear.chest)
		plate.position.y=1.28
		hero.add_child(plate)
	if gear.has('neck'): brick(0,1.42,.345 if Items.royal(gear.get('chest',0)) else .24,.13,.17,.06,'ffd068')
	if gear.has('shield'):
		if gear.shield==568:
			for i in 9:
				var w:float = [.32,.52,.66,.72,.72,.72,.66,.52,.32][i]
				brick(.59,.68+i*.08,.33,w,.081,.14,'d4ab6c')
				if i in range(1,8): brick(.59,.68+i*.08,.41,w-.14,.081,.04,'884e2e' if i%2 else 'a3663b')
		else:
			brick(.57,1,.33,.62,.75,.12,'997245')
			brick(.57,1,.41,.48,.62,.06,'26495b')
		brick(.57,1,.45,.18,.18,.06,'eabe62')
	var id := int(gear.get('weapon',0))
	if id:
		var mesh := preload('res://scripts/frontier_assets.gd').model(id)
		if mesh:
			var prop := MeshInstance3D.new()
			prop.mesh = mesh
			hero.add_child(prop)
			if raised:
				prop.rotation_degrees.z=5 if id==661 else 14
				prop.scale=Vector3.ONE*.9
				var grip:Array=Items.prop(id,'grip_units')
				prop.position=Vector3(-.49,1.01,.45)-prop.basis*Vector3(grip[0],grip[1],grip[2])/32.0
			else: preload('res://scripts/frontier_assets.gd').fit(prop,1.45,Vector3(-.66,1.12,.33))
		else:
			brick(-.5,.85,.27,.075,.44,.075,'815739')
			brick(-.5,1.04,.27,.42,.085,.12,'e7b958')
			brick(-.5,1.48,.27,.13,.84,.08,PlayerInventory.TINT[PlayerInventory.tier(id)])
			brick(-.5,1.94,.27,.07,.1,.08,'e9f3fa')

func _process(_dt:float) -> void:
	hero.rotation.y = turn + sin(Time.get_ticks_msec()*.001)*.12
