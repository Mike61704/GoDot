extends SceneTree
const Animals := preload("res://scripts/fauna.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	for species in Animals.SPECIES:
		var animal := Animals.create(species)
		root.add_child(animal)
		var meshes := animal.find_children("*","MeshInstance3D",true,false)
		var bird: bool = species in ["chicken","robin"]
		var bottom := INF
		for part in meshes:
			bottom = minf(bottom,(part.global_transform * part.get_aabb()).position.y)
		if absf(bottom) > .003 or meshes.size() != (8 if bird else 12):
			push_error("%s feet=%f parts=%d" % [species,bottom,meshes.size()])
			quit(1)
			return
		var joint: Node3D = animal.get_node("Body/WingLeft" if bird else "Body/FrontLeft")
		var origin := joint.position
		Animals.pose(animal,PI/2,1)
		if joint.position != origin or joint.rotation.length() < .3:
			quit(1)
			return
		for i in 24:
			Animals.pose(animal,i*TAU/24,1,.5)
			for part in meshes:
				if not part.global_transform.is_finite():
					quit(1)
					return
		Animals.pose(animal,0)
		for part in meshes:
			if not part.rotation.is_zero_approx():
				quit(1)
				return
		animal.free()
	print("FAUNA_OK species=",Animals.SPECIES.size())
	quit()
