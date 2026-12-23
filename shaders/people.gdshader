shader_type spatial;
render_mode shadows_disabled, cull_disabled;
// Spectators and court staff. UV.x says what a part is: 0 skin, 1 shirt,
// 2 trousers, 3 hair or cap, 4 shoes. CUSTOM0 and CUSTOM1 lead to the clapping
// and cheering positions. COLOR is the shirt, INSTANCE_CUSTOM picks the rest.

uniform float excitement = 0.0;
uniform float dim = 1.0;
varying vec3 paint;

vec3 pick(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
	return t < 0.25 ? a : (t < 0.5 ? b : (t < 0.75 ? c : d));
}

void vertex() {
	vec4 who = INSTANCE_CUSTOM;
	float keen = step(who.x, excitement * 1.15);
	float up = keen * step(0.62, who.y) * smoothstep(0.25, 0.8, excitement);
	float rate = 9.0 + who.y * 6.0;
	float clap = keen * (1.0 - up) * smoothstep(0.02, 0.25, excitement);
	float beat = 0.80 + 0.20 * sin(TIME * rate + who.x * 40.0);
	VERTEX += CUSTOM0.xyz * clap * beat + CUSTOM1.xyz * up * (0.92 + 0.08 * sin(TIME * rate));
	VERTEX.y += up * abs(sin(TIME * (5.0 + who.y * 3.0) + who.x * 20.0)) * 0.10;
	// Nobody sits perfectly still.
	VERTEX.x += sin(TIME * (0.5 + who.x) + who.y * 30.0) * 0.018 * smoothstep(0.5, 1.4, VERTEX.y);
	int part = int(UV.x + 0.5);
	vec3 skin = pick(who.z, vec3(0.58, 0.32, 0.20), vec3(0.40, 0.20, 0.11), vec3(0.13, 0.060, 0.032), vec3(0.66, 0.40, 0.28));
	vec3 legs = pick(who.w, vec3(0.04, 0.05, 0.09), vec3(0.10, 0.14, 0.24), vec3(0.42, 0.36, 0.26), vec3(0.16, 0.16, 0.17));
	vec3 hair = pick(fract(who.x * 7.3 + who.w), vec3(0.025, 0.018, 0.014), vec3(0.09, 0.045, 0.02), vec3(0.30, 0.18, 0.07), vec3(0.32, 0.31, 0.30));
	if (who.z < 0.75 && who.z >= 0.5) {
		hair = vec3(0.015, 0.012, 0.010);
	}
	paint = part == 0 ? skin : (part == 1 ? COLOR.rgb : (part == 2 ? legs : (part == 3 ? hair : vec3(0.35))));
	paint *= dim;
}

void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
