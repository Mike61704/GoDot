extends RefCounted

var light: OmniLight3D
var sample_in := 0.0
var dark := false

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
		dark = w._time < .23 or w._time > .77
		if not dark:
			for y in range(c.y+2,WorldGen.REGION_HEIGHT):
				if Blocks.is_opaque(w.get_block_world(c.x,y,c.z)):
					dark = true
					break
		if w.get_block_world(c.x,floori(feet.y+.92),c.z) == Blocks.Id.WATER: dark = false
	light.light_energy = move_toward(light.light_energy,3.5 if dark else 0.0,dt*11)
	light.visible = light.light_energy > 0
