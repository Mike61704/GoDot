extends SceneTree
const Folk := preload("res://scripts/townsfolk.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if Folk.create("unknown",123,0) != null:
		quit(1)
		return
	for role in Folk.ROLES:
		var looks := {}
		var habits := {}
		for i in 24:
			var a = Folk.create(role,72,i)
			var b = Folk.create(role,72,i)
			var other = Folk.create(role,73,i)
			if a.profile != b.profile or a.profile == other.profile:
				quit(1)
				return
			var head := a.torso.get_node("Head") as Node3D
			for style in Folk.STYLES:
				if head.has_node(style) != (a.profile.style == style):
					quit(1)
					return
			var colors := {}
			for part in a.find_children("*","MeshInstance3D",true,false):
				for surface in part.mesh.get_surface_count():
					var mat = part.get_surface_override_material(surface)
					if mat:
						colors[mat.resource_name] = mat.albedo_color
			if colors.size()!=5:
				push_error(str(colors))
				quit(1)
				return
			for key in colors:
				if not colors[key].is_equal_approx(Color(a.profile.colors[key])):
					quit(1)
					return
			var dye = a.torso.get_surface_override_material(0)
			var original = b.torso.get_surface_override_material(0).albedo_color
			dye.albedo_color = Color.BLACK
			if original != b.torso.get_surface_override_material(0).albedo_color:
				quit(1)
				return
			looks[str(a.profile.colors)+a.profile.style] = true
			habits[a.profile.habit] = true
			var target: Node3D = head
			if a.profile.habit == "foot_tap":
				target = a.torso.get_node("LeftLeg/LeftShin")
			elif a.profile.habit == "sway":
				target = a.torso
			var moved := false
			for step in 32:
				a.pose(step*.3)
				moved = moved or target.rotation.length() > .03
			if not moved:
				push_error("Static habit "+a.profile.habit)
				quit(1)
				return
			a.free()
			b.free()
			other.free()
		if looks.size()<20 or habits.size()<4:
			quit(1)
			return
	print("TOWNSFOLK_OK roles=",Folk.ROLES.size()," profiles=",24*Folk.ROLES.size())
	quit()
