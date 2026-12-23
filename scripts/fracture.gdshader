shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

uniform sampler2D fracture : filter_nearest, repeat_disable;
uniform sampler2D plants : filter_nearest_mipmap, repeat_disable;
uniform float progress = 0.0;
uniform vec3 bounds_min;
uniform vec3 bounds_size;
uniform bool plant = false;
varying vec3 coords;
varying vec3 local_normal;

void vertex() {
	coords = (VERTEX - bounds_min) / bounds_size;
	local_normal = NORMAL;
	// Slight reverse-Z bias: preserve silhouettes and stair gaps, not an
	// inflated bounding box. Occluding surfaces still win the depth test.
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z *= 1.0004;
}

void fragment() {
	vec3 n = abs(local_normal);
	vec2 face_uv = n.y > max(n.x,n.z) ? coords.xz : (n.x > n.z ? coords.zy : coords.xy);
	if (plant) {
		if (texture(plants, UV).a < .5) discard;
	} else if (!FRONT_FACING) {
		discard;
	}
	vec3 field = texture(fracture, face_uv).rgb;
	float age = progress - field.r;
	float width = 1.0 + 1.25 * smoothstep(.0,.7,age);
	float dist = field.g * 5.0;
	float edge = 1.0 - smoothstep(width-.3,width+.25,dist);
	float bevel = (1.0 - smoothstep(width,width+1.1,dist)) * field.b;
	ALBEDO = mix(vec3(.78,.70,.58), vec3(.004,.002,.001), edge);
	ALPHA = smoothstep(0.0,.025,age) * max(.6 * bevel, .98 * edge);
}
