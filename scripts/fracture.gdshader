shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;

uniform sampler2D fracture : filter_nearest, repeat_disable;
uniform float progress = 0.0;
varying vec2 face_uv;

void vertex() {
	vec3 p = VERTEX / 1.012 + .5;
	face_uv = abs(NORMAL.y) > .5 ? p.xz : (abs(NORMAL.x) > .5 ? p.zy : p.xy);
}

void fragment() {
	// Red encodes when each crack opens. Green is its distance from the
	// fault and blue selects a thin illuminated lip on the broken surface.
	vec3 field = texture(fracture, face_uv).rgb;
	float age = progress - field.r;
	float width = .85 + 1.35 * smoothstep(.0,.7,age);
	float dist = field.g * 5.0;
	float edge = 1.0 - smoothstep(width-.3,width+.25,dist);
	float bevel = (1.0 - smoothstep(width,width+1.1,dist)) * field.b;
	ALBEDO = mix(vec3(.78,.70,.58), vec3(.008,.005,.004), edge);
	ALPHA = smoothstep(0.0,.035,age) * max(.43 * bevel, .93 * edge);
}
