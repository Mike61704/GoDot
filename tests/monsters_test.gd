extends SceneTree
const Foes := preload("res://scripts/monsters.gd")


func _initialize() -> void:
	run.call_deferred()


func valid(actor, kind: String) -> bool:
	var p: Dictionary = actor.profile
	if p.shield and p.weapon in [0,562,563,564]:
		return false
	if actor.body.has_node("Crest") or actor.body.find_child("Crest",true,false):
		if not p.crest:
			return false
	elif p.crest:
		return false
	var materials := {}
	for mesh in actor.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var mat = mesh.get_surface_override_material(i)
			if mat:
				materials[mat.resource_name] = mat
	if not materials.has("Glow") or not materials.Glow.emission_enabled:
		return false
	for key in materials:
		var actual: Color = materials[key].albedo_color
		actual.a = 1
		if not actual.is_equal_approx(Color(p.colors[key])):
			return false
	var moving := "Head"
	match kind:
		"dragon": moving = "WingL"
		"slime","ghost": moving = "."
	var pivot: Node3D = actor.body.get_node(moving)
	var start := pivot.transform
	var changed := false
	for frame in 8:
		actor.pose(frame*.33)
		changed = changed or not pivot.transform.is_equal_approx(start)
		if not pivot.transform.is_finite():
			return false
		for slot in ["Weapon","Shield"]:
			var id: int = p[slot.to_lower()]
			var part = actor.body.find_child(slot,true,false)
			if not id:
				if part:
					return false
				continue
			if not part or part.mesh != Foes.Gear.model(id):
				return false
			var grip: Array = Items.prop(id,"grip_units",[])
			var point := Vector3(grip[0],grip[1],grip[2])/32.0
			if not (part.transform * point).is_equal_approx(Vector3(0,-8,3 if slot=="Shield" else 1)/32.0):
				return false
	return changed


func run() -> void:
	if Foes.create("unknown",1,0) != null:
		quit(1)
		return
	for kind in Foes.KINDS:
		var gear := {}
		var variants := {}
		for i in 32:
			var a = Foes.create(kind,83,i)
			var b = Foes.create(kind,83,i)
			var c = Foes.create(kind,84,i)
			if a.profile != b.profile or a.profile == c.profile or not valid(a,kind):
				push_error("Invalid monster %s %d" % [kind,i])
				quit(1)
				return
			gear[a.profile.weapon] = true
			variants[str(a.profile.colors)+str(a.profile.crest)] = true
			a.free()
			b.free()
			c.free()
		if variants.size() < 10 or gear.size() != Foes.LOADOUTS.get(kind,[0]).size():
			push_error("Insufficient variation "+kind)
			quit(1)
			return
	print("MONSTERS_OK species=",Foes.KINDS.size()," profiles=",32*Foes.KINDS.size())
	quit()
