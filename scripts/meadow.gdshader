shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D plants : source_color, filter_nearest_mipmap, repeat_disable;
uniform bool textured = true;

void fragment() {
	vec4 texel = texture(plants, UV);
	if (texel.a < 0.5) discard;
	// Vertex RGB carries linear skylight for the meadow, artist colors for the sapling.
	bool sapling = UV.x < 1.0 / 7.0;
	vec3 tint = sapling ? pow(COLOR.rgb, vec3(2.2)) : COLOR.rgb;
	vec3 pigment = texel.rgb;
	if (!sapling) {
		// Keep sunlit stems close to the grass block's darker green.
		pigment *= texel.g > max(texel.r, texel.b) ? vec3(0.36,0.45,0.49) : vec3(0.74);
	}
	ALBEDO = (textured ? pigment : vec3(1.0)) * tint;
	ROUGHNESS = 1.0;
	// Crossed planes approximate a clump of blades. Bias both sides toward
	// the ground normal so the lighting doesn't flip as the camera passes.
	if (!sapling) {
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = normalize(up + NORMAL * 0.28);
	}
}
