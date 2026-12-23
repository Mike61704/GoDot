extends RefCounted

const Player = preload("res://scripts/player.gd")

## Per-world settings only. Keep the existing depth fog and sky independent.
static func setup(world, enhanced: bool, shafts: bool) -> void:
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		world._lighting571 = null
		return
	var env: Environment = world._env
	var sun: DirectionalLight3D = world._sun
	if enhanced:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_blend_splits = true
		sun.light_angular_distance = 0.55
		env.ssao_enabled = true
		env.ssao_radius = 0.72
		env.ssao_intensity = 1.65
		env.ssao_power = 1.35
		env.ssao_light_affect = 0.12
		env.glow_enabled = true
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		env.glow_intensity = 0.16
		env.glow_hdr_threshold = 1.12
	if not shafts:
		world._lighting571 = null
		return
	# Sample within the near shadow cascades. Scatter sunlight, not sky fill.
	env.volumetric_fog_length = 20.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_temporal_reprojection_amount = 0.78
	var subtle: bool = SettingsStore.current().get("graphics/shaft_strength", 2) == 1
	env.volumetric_fog_albedo = Color("fff1da") if subtle else Color("ffdda6")
	world._moon.light_volumetric_fog_energy = 0.0


static func update(world, day: float, overcast: float) -> void:
	var env: Environment = world._env
	var strength := smoothstep(0.35,0.85,day) * (1.0 - smoothstep(0.05,0.9,overcast))
	# Diving duplicates the dry environment. Suppress the copy too, without
	# touching the separate exponential fog that gives water its colour.
	var player = world.player
	if player is Player and player.underwater:
		if player._wet_environment and player._wet_environment.volumetric_fog_enabled:
			player._wet_environment.volumetric_fog_enabled = false
		strength = 0.0
	var atlas = world.hud.get_node_or_null(^"WorldMap") if world.hud else null
	if atlas and atlas.chart.dungeon.inside:
		strength = 0.0
	var active := strength > 0.01
	if env.volumetric_fog_enabled != active:
		env.volumetric_fog_enabled = active
	if active:
		# The arc reduces direct energy near the horizon. Lift scattering
		# there rather than raising extinction across the entire landscape.
		var sun: DirectionalLight3D = world._sun
		var low := 1.0 - smoothstep(25.0,60.0,-sun.rotation_degrees.x)
		var level := clampi(int(SettingsStore.current().get("graphics/shaft_strength", 2)), 1, 3)
		var gain := 1.0
		if level > 1:
			gain = lerpf(1.6, 4.0, low) if level == 2 else lerpf(2.6, 8.0, low)
		sun.light_volumetric_fog_energy = lerpf(2.0,22.0,low) * gain
		env.volumetric_fog_density = 0.002 * strength
