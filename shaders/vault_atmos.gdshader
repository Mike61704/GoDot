shader_type spatial;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform bool textured;
uniform vec3 origin;
uniform float end_z;
varying vec3 site;
varying vec3 face;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz - origin;
	face = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

float grit(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float stain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(grit(i),grit(i+vec2(1,0)),f.x),
		mix(grit(i+vec2(0,1)),grit(i+vec2(1)),f.x),f.y);
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (textured) {
		base *= texture(atlas,UV).rgb;
		NORMAL_MAP = texture(relief,UV).rgb;
	}
	ALBEDO = base;
	ROUGHNESS = textured ? texture(orm,UV).g : 1.0;
	// Only dressed stone, brick and cobble in the buried shell. Leave the
	// emissive trap slats, rune meshes, actors and first-person equipment alone.
	int tile = int(UV.x*30.0);
	float level = site.y - max(0.0,-site.z-6.0);
	bool within = site.z < -5.0 ? abs(site.x)<1.6 && level<4.6 : abs(site.x)<30.1;
	if (within && site.z>-19.0 && site.z+origin.z<end_z+.1 &&
		level>=-6.0 && level<8.1 && (tile==29 || tile==7 || tile==8 || tile==9 || tile==10)) {
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		vec2 plane = face.y>.5 ? site.xz : vec2(site.x+site.z,site.y);
		vec2 p = floor(plane*48.0)/48.0;
		float grit_mask = grit(p*48.0);
		float bloom = stain(p*.87+13.7)*.54 + stain(p*3.8)*.29 + stain(p*13.0)*.17;
		float water = stain(p*vec2(7.5,1.1))*.68 + stain(p*vec2(31.0,2.1))*.32;
		float rising = 1.0-smoothstep(.0,1.35,level+.45-bloom);
		float rot = smoothstep(.44,.74,bloom*.74+water*.26+rising*.19+grit_mask*.09);
		float streak = smoothstep(.53,.79,water+.19*(bloom-.5))*(1.0-face.y);
		vec3 stone = mix(base,vec3(dot(base,vec3(.3,.55,.15))),.56)*vec3(1.18,1.31,1.12);
		stone *= mix(vec3(1.15),vec3(.27,.27,.13),rot);
		stone *= 1.0-.65*streak;
		stone *= .84+.50*grit_mask;
		// Crumbled lime in the dirt, concentrated at the edge of damp patches.
		float dust = rising*face.y*smoothstep(.38,.63,bloom)*smoothstep(.51,.94,grit_mask);
		stone += vec3(.024,.018,.011)*dust;
		// Dust close to the floor, cool suspended silt beyond the first bay.
		float d = length(VERTEX);
		float mist = smoothstep(2.0,20.0,d)*(.50+.28*rising);
		ALBEDO = stone*(1.0-mist);
		EMISSION = vec3(.036,.049,.052)*mist + stone*.019*(1.0-mist);
	}
}
