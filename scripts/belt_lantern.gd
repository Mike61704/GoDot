extends RefCounted

var light: OmniLight3D
var sample_in := 0.0
var dark := false

var lights := {}
var source_root: Node

func _added(node:Node):
	if (node is OmniLight3D or node is SpotLight3D) and source_root.is_ancestor_of(node): lights[node]=true

func _removed(node:Node):
	if node is Light3D: lights.erase(node)

# One shared index for the belt and cave patrols, including newly mounted props.
func sources(w) -> Dictionary:
	if not is_instance_valid(source_root):
		var tree:SceneTree=w.player.get_tree()
		source_root = w if w.is_inside_tree() else tree.root
		tree.node_added.connect(_added)
		tree.node_removed.connect(_removed)
		for node in source_root.find_children('*','Light3D',true,false): _added(node)
	return lights

func _clear(w, origin:Vector3, target:Vector3) -> bool:
	var steps := ceili(origin.distance_to(target)*4)
	for i in range(1,steps):
		var c := Vector3i(origin.lerp(target,float(i)/steps).floor())
		if Blocks.is_opaque(w.get_block_world(c.x,c.y,c.z)): return false
	return true

func _sky(w,eye:Vector3) -> bool:
	# Match WorldRoot's twilight ramp. A single beam or tree isn't a cave.
	var daylight := sin((w._time-.25)*TAU)*2+.35
	if daylight < (.22 if dark else .10): return false
	var c := Vector3i(eye.floor())
	for d in [Vector3i.ZERO,Vector3i.LEFT,Vector3i.RIGHT,Vector3i.BACK,Vector3i.FORWARD]:
		var side:Vector3i = c+d
		if side != c and not _clear(w,eye,Vector3(side)+Vector3.ONE*.5): continue
		var open := true
		for y in range(side.y,WorldGen.REGION_HEIGHT):
			if Blocks.is_opaque(w.get_block_world(side.x,y,side.z)):
				open = false
				break
		if open: return true
	return false

func _lit(w,eye:Vector3) -> bool:
	if _sky(w,eye): return true
	# Hysteresis wider than the flame animation. Cull by range before ray work.
	var threshold := .23 if dark else .13
	var rays := 0
	for lamp in sources(w):
		if lamp == light or lamp.light_negative or lamp.light_energy <= 0 or not lamp.is_visible_in_tree(): continue
		var radius:float = minf(16,lamp.omni_range if lamp is OmniLight3D else lamp.spot_range)
		var at:Vector3 = lamp.global_position
		var dist := at.distance_to(eye)
		if dist >= radius: continue
		if lamp is SpotLight3D and -lamp.global_basis.z.normalized().dot(at.direction_to(eye)) < cos(deg_to_rad(lamp.spot_angle)): continue
		var power:float = lamp.light_energy * (1-dist/radius) / maxf(1,dist*.55)
		if power < .04: continue
		if _clear(w,eye,at):
			threshold -= power
			if threshold <= 0: return true
		rays += 1
		if rays == 12: break
	return false

func tick(live, feet:Vector3, dt:float) -> void:
	var w = live.world
	var inv = w._inventory
	if inv.is_creative() or inv.equipped.get('belt',0) != 524:
		if is_instance_valid(light):
			light.hide()
			light.queue_free()
			light = null
		return
	if not is_instance_valid(light) or light.get_parent() != w.player:
		if is_instance_valid(light): light.queue_free()
		light = OmniLight3D.new()
		light.name = 'BeltLantern'
		light.position = Vector3(-.19,.08,-.12)
		light.light_color = Color('ffdb9d')
		light.light_energy = 0
		light.omni_range = 8.0
		light.omni_attenuation = .85
		w.player.add_child(light)
		sample_in = 0
	sample_in -= dt
	if sample_in <= 0:
		sample_in = .2
		var c := Vector3i(feet.floor())
		dark = not _lit(w,feet+Vector3.UP*1.15)
		if w.get_block_world(c.x,floori(feet.y+.92),c.z) == Blocks.Id.WATER: dark = false
	light.light_energy = move_toward(light.light_energy,3.5 if dark else 0.0,dt*11)
	light.visible = light.light_energy > 0
