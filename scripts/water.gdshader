shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float phase = 0.0;
uniform float daylight = 1.0;
uniform bool ripples = true;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Forward+ reverse Z. Measure the column down to the opaque lake bed.
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec4 floor_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float distance_in_water = max(0.0, VERTEX.z - floor_view.z / max(floor_view.w, 0.00001));
	float deep = 1.0 - exp(-0.58 * distance_in_water);
	float grazing = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	vec3 water = mix(vec3(.022,.415,.405), vec3(.008,.118,.26), deep);
	float glint = 0.0;
	if (ripples) {
		// Quantize in world space so the pattern continues across chunk edges.
		vec2 p = floor(world_pos.xz * 16.0) / 16.0;
		float swell = sin(dot(p, vec2(1.4,3.3)) + phase * 1.2);
		float eddy = sin(p.x*2.7 + p.y*3.5 + phase*.75) + sin(p.y*4.3 - p.x*1.2);
		float crest = sin(p.y*15.0 + swell*1.4 - phase*2.2 + p.x*1.8 + eddy*.9);
		float crosswave = sin(p.x*5.4 - p.y*6.2 + phase*1.7 + 2.3*eddy);
		glint = smoothstep(1.40,1.96, crest + crosswave + .4*swell) * .20;
		water *= 1.0 + .06*swell + .045*crest;
	}
	water = mix(water, vec3(.40,.71,.87), grazing*.63 + glint);
	float light = max(COLOR.r, max(COLOR.g, COLOR.b));
	ALBEDO = water * daylight * daylight * light;
	ALPHA = FRONT_FACING ? mix(.58,.94,deep) + .06*grazing : .39;
}
