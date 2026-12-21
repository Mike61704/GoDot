shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform float phase = 0.0;
uniform float daylight = 1.0;
uniform bool ripples = true;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// March in metres, projecting each point into the opaque pass. Reverse Z
// makes a larger stored depth a blocker. Stop at the first crossing: looking
// through a discontinuity would drag foreground silhouettes across the lake.
vec3 trace_water(vec3 origin, vec3 ray, mat4 projection, mat4 inv_projection, vec3 sky) {
	vec4 start = projection * vec4(origin, 1.0);
	vec4 step_clip = projection * vec4(ray, 0.0);
	float lo = 0.0;
	for (int i = 1; i <= 24; i++) {
		float t = float(i);
		float hi = t * (.065 + .08 * t);
		vec4 point = start + hi * step_clip;
		if (point.w <= .05) { break; }
		vec2 uv = .5 + .5 * point.xy / point.w;
		if (any(greaterThan(abs(uv - .5), vec2(.5)))) { break; }
		float depth = textureLod(scene_depth, uv, 0.0).r;
		if (depth * point.w >= point.z) {
			for (int j = 0; j < 5; j++) {
				float mid = .5 * (lo + hi);
				vec4 probe = start + mid * step_clip;
				vec2 sample_uv = .5 + .5 * probe.xy / probe.w;
				float z = textureLod(scene_depth, sample_uv, 0.0).r;
				if (z * probe.w >= probe.z) {
					hi = mid;
					uv = sample_uv;
					depth = z;
				} else {
					lo = mid;
				}
			}
			vec4 surface = inv_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
			float gap = surface.z / max(surface.w, .00001) - (origin.z + hi * ray.z);
			float confidence = 1.0 - smoothstep(.14, .40, gap);
			vec2 edge = min(uv, 1.0 - uv);
			confidence *= smoothstep(.0, .055, min(edge.x, edge.y));
			confidence *= smoothstep(.04, .30, hi) * (1.0 - smoothstep(32.0, 47.0, hi));
			return mix(sky, textureLod(scene_color, uv, 0.0).rgb, confidence);
		}
		lo = hi;
	}
	return sky;
}

void fragment() {
	// Forward+ reverse Z. Measure the column down to the opaque lake bed.
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec4 floor_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float distance_in_water = max(0.0, VERTEX.z - floor_view.z / max(floor_view.w, 0.00001));
	float deep = 1.0 - exp(-0.58 * distance_in_water);
	float grazing = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	vec3 water = mix(vec3(.022,.415,.405), vec3(.008,.118,.26), deep);
	vec2 slope = vec2(0.0);
	float glint = 0.0;
	if (ripples) {
		// Quantize in world space so the pattern continues across chunk edges.
		vec2 p = floor(world_pos.xz * 16.0) / 16.0;
		float swell = sin(dot(p, vec2(1.4,3.3)) + phase * 1.2);
		float eddy = sin(p.x*2.7 + p.y*3.5 + phase*.75) + sin(p.y*4.3 - p.x*1.2);
		float crest = sin(p.y*15.0 + swell*1.4 - phase*2.2 + p.x*1.8 + eddy*.9);
		float crosswave = sin(p.x*5.4 - p.y*6.2 + phase*1.7 + 2.3*eddy);
		slope = vec2(.011 * crosswave, .008 * crest + .009 * swell);
		glint = smoothstep(1.40,1.96, crest + crosswave + .4*swell) * .20;
		water *= 1.0 + .06*swell + .045*crest;
	}
	float light = max(COLOR.r, max(COLOR.g, COLOR.b));
	float illumination = daylight * daylight * light;
	vec3 sky = vec3(.40,.71,.87) * illumination;
	vec3 result = mix(water, vec3(.40,.71,.87), grazing*.63 + glint) * daylight * daylight * light;
	float opacity = FRONT_FACING ? mix(.58,.94,deep) + .06*grazing : .39;
	// Only the upper interface reflects. Preserve the original submerged
	// view, vertical flow faces and thin contact line at the shore.
	vec3 up = VIEW_MATRIX[1].xyz;
	if (FRONT_FACING && dot(NORMAL, up) > .99 && distance_in_water > .02) {
		vec3 n = normalize(mat3(VIEW_MATRIX) * vec3(slope.x, 1.0, slope.y));
		vec3 ray = reflect(-VIEW, n);
		float cosine = clamp(dot(n, VIEW), 0.0, 1.0);
		float fresnel = .0204 + .9796 * pow(1.0 - cosine, 5.0);
		float coverage = smoothstep(.02, .45, distance_in_water) * smoothstep(.0, .05, dot(ray, up));
		coverage *= smoothstep(.021, .04, fresnel);
		if (coverage > .0) {
			vec3 reflected = trace_water(VERTEX, ray, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, sky);
			vec3 body = mix(water * illumination, sky, glint);
			result = mix(result, mix(body, reflected, fresnel), coverage);
			opacity = mix(opacity, 1.0, coverage * fresnel);
		}
	}
	ALBEDO = result;
	ALPHA = opacity;
}
