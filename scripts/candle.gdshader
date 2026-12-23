shader_type spatial;

uniform vec3 centres[20];
uniform int count;
uniform bool diamond;
varying float height;
varying float pulse;

void vertex() {
	height = -1.0;
	pulse = 0.0;
	// Gold trim shares the flame colour on adventure props. Limit deformation
	// to the tiny volume at each wick, not every gold face in the model.
	if (COLOR.r > 0.8) {
		for (int i = 0; i < count; i++) {
			vec3 d = VERTEX - centres[i];
			if (length(d) < 0.049) {
				height = clamp(d.y / 0.076 + 0.5, 0.0, 1.0);
				float phase = float(i) * 2.4 + dot(MODEL_MATRIX[3].xyz, vec3(3.7, 2.3, 5.1));
				pulse = sin(TIME * 11.3 + phase) * 0.65 + sin(TIME * 24.1 - phase) * 0.35;
				if (diamond) {
					VERTEX.xz -= d.xz * (0.22 + 0.32 * height);
					// Pull the widest ring down to make a teardrop, not a floating gem.
					VERTEX.y -= 0.072 * height * (1.0 - height);
				}
				VERTEX.y += height * (0.014 + 0.017 * pulse);
				VERTEX.xz += height * height * vec2(0.013 * sin(TIME * 7.4 + phase), 0.008 * pulse);
				break;
			}
		}
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = diamond ? 0.82 : 0.84;
	if (height >= 0.0) {
		ALBEDO = vec3(0.0);
		EMISSION = mix(vec3(2.1, 0.28, 0.015), vec3(2.8, 1.6, 0.36), height) * (1.0 + pulse * 0.16);
	}
}
