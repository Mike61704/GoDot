shader_type sky;
void sky() {
	vec2 uv = EYEDIR.xy / max(0.01, -EYEDIR.z);
	vec2 d = abs(uv - vec2(.22, .14));
	vec3 sky = mix(vec3(1.,.61,.29), vec3(.075,.42,.84), smoothstep(-.04,.36,EYEDIR.y));
	sky += vec3(.65,.34,.09) * exp(-6.0 * length(d));
	COLOR = max(d.x,d.y) < .047 ? vec3(2.,1.7,.89) : sky;
}
