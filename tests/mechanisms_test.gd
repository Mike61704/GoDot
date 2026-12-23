extends SceneTree

const Gear = preload("res://scripts/frontier_assets.gd")
var decor := {"pieces":{}, "records":{}}
var world := {"player":CharacterBody3D.new()}
var actors := {}
var saves := 0
var failed := false

func save() -> void:
	saves += 1

func check(ok:bool, message:String) -> void:
	if not ok:
		failed = true
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(world.player)
	var mechanism = preload("res://scripts/build_mechanisms.gd")
	var data := [500,0,0,0,0]
	var item := MeshInstance3D.new()
	item.mesh = Gear.model(500)
	root.add_child(item)
	decor.pieces.a = item
	decor.records.a = data
	mechanism.mount(item,data)
	world.player.position = Vector3(0,0,2)
	check("Open" in mechanism.hint(self,"a",false) and saves == 0,"preview only")
	mechanism.hint(self,"a",true)
	mechanism.hint(self,"a",true)
	check(saves == 1 and data[5],"single save while moving")
	await create_timer(.6).timeout
	var opened := item.transform
	check(absf(item.rotation.y)>1.5,"door swings")
	world.player.position = Vector3(.5,0,0)
	mechanism.hint(self,"a",true)
	check(saves == 1 and data[5],"occupied door refuses to close")
	item.free()
	item = MeshInstance3D.new()
	item.mesh = Gear.model(500)
	root.add_child(item)
	mechanism.mount(item,JSON.parse_string(JSON.stringify(data)))
	check(item.transform.is_equal_approx(opened),"reload open")
	item.free()
	world.player.position = Vector3(0,0,8)
	for id in [500,501,513,515,593,594,595]:
		check(id in mechanism.IDS,"registered %d"%id)
		data = [id,4,2,3,PI/2]
		item = MeshInstance3D.new()
		item.mesh = Gear.model(id)
		root.add_child(item)
		decor.pieces.a = item
		decor.records.a = data
		mechanism.mount(item,data)
		var rest := item.transform
		if id in [515,594]:
			var wall:=StaticBody3D.new()
			var solid:=CollisionShape3D.new()
			solid.shape=BoxShape3D.new()
			solid.shape.size=Vector3(3,1,1)
			wall.add_child(solid)
			root.add_child(wall)
			wall.transform=rest.translated_local(Vector3(0,.4,item.mesh.get_aabb().position.z-.5))
			await physics_frame
			assert(not mechanism._blocked(self,item,data),'Hinge strikes support '+str(id))
			wall.free()
		var shape:CollisionShape3D = item.find_children("*","CollisionShape3D",true,false)[0]
		var center := shape.global_position
		if id==594: check(is_equal_approx(center.y+shape.shape.size.y/2,2.25),"deck surface")
		mechanism.hint(self,"a",true)
		await create_timer(.14).timeout
		var midway := item.transform
		await create_timer(.8).timeout
		check(midway!=rest and midway!=item.transform,"animated %d"%id)
		check(shape.global_position.distance_to(center)>.5,"moving collider %d"%id)
		if id==593: check(item.position.y>=4,"lift grille above player")
		if id in [515,594]: check(item.basis.z.y>.99,"raised vertical")
		mechanism.hint(self,"a",true)
		await create_timer(.9).timeout
		check(item.transform.is_equal_approx(rest),"return to pivot %d"%id)
		item.free()
	if not failed: print("MECHANISMS_OK")
	quit(int(failed))