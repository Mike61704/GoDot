shader_type spatial;
render_mode blend_add, depth_draw_never, ambient_light_disabled, fog_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float columns;
uniform float first_ore;
varying flat int ore;

void vertex() {
	ore = int(floor(UV.x * columns) - first_ore);
	// Vertex RGB carries skylight (palette * face tint in flat mode). Even
	// bottom-facing daylight coal exceeds the deep-cave ceiling.
	if (ore < 0 || ore > 3 || max(max(COLOR.r, COLOR.g), COLOR.b) > 0.10) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	}
}

void fragment() {
	// Existing mineral facets, not a block tint. Stone is nearly neutral.
	vec3 a = texture(atlas, UV).rgb;
	vec2 face = vec2(fract(UV.x * columns), UV.y);
	if (ore == 0) {
		float seam = 1.0 - smoothstep(0.025, 0.062, a.r);
		ALBEDO = vec3(0.15, 0.37, 1.25) * seam * smoothstep(0.004, 0.026, a.b);
	} else if (ore == 1) {
		// Parallel rust seams along the slanted iron plates.
		float band = smoothstep(0.24, 0.46, fract((face.x + face.y) * 7.0));
		ALBEDO = mix(0.14, 0.68, band) * vec3(1.0, 0.27, 0.22) * smoothstep(0.025, 0.17, a.r - a.g) * (0.4 + a.r);
	} else if (ore == 2) {
		ALBEDO = vec3(0.42, 0.60, 0.02) * smoothstep(0.04, 0.23, a.r - a.b) * (0.3 + a.g);
	} else {
		// Split crystal faces into narrow upright prisms.
		float facet = fract((face.x + 0.24 * face.y) * 13.0);
		ALBEDO = (0.19 + facet) * vec3(0.015, 1.0, 3.5) * smoothstep(0.03, 0.18, a.g - a.r) * (0.3 + a.g);
	}
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / PI;
	}
}
