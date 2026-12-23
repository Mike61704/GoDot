shader_type spatial;
render_mode unshaded;

// UV.x is constant along a tongue, so its stepped silhouette stays intact.
void vertex() {
	float offset = dot(MODEL_MATRIX[3].xyz, vec3(2.3, 5.7, 3.1));
	float t = TIME + offset;
	float phase = UV.x;
	float pulse = sin(t * 10.3 + phase) + 0.55 * sin(t * 17.7 - phase);
	VERTEX.x += VERTEX.y * (0.046 * sin(t * 6.1) + 0.03 * pulse);
	VERTEX.y *= 0.91 + 0.17 * pulse;
	COLOR.rgb *= 1.0 + 0.08 * pulse;
}

void fragment() {
	ALBEDO = COLOR.rgb * 1.45;
}
