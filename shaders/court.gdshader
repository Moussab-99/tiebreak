shader_type spatial;
// Paints the court and its lines from real measurements, smooth at any distance.
render_mode diffuse_burley;

uniform vec3 inner : source_color = vec3(0.10, 0.30, 0.56);
uniform vec3 outer : source_color = vec3(0.12, 0.40, 0.33);
uniform int kind = 0;  // 0 hard, 1 clay, 2 grass
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 1 inside the box, 0 outside, with a one-pixel soft edge.
float box(vec2 p, vec2 low, vec2 high) {
	vec2 w = fwidth(p) * 0.75 + 0.0005;
	vec2 a = smoothstep(low - w, low + w, p) * (1.0 - smoothstep(high - w, high + w, p));
	return a.x * a.y;
}

float noise(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

// Soft, cloudy noise.
float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(noise(i), noise(i + vec2(1, 0)), f.x),
			mix(noise(i + vec2(0, 1)), noise(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = vec2(abs(world.x), abs(world.z));
	float line = 0.0;
	line = max(line, box(p, vec2(5.435, -1.0), vec2(5.485, 11.885)));   // doubles
	line = max(line, box(p, vec2(4.065, -1.0), vec2(4.115, 11.885)));   // singles
	line = max(line, box(p, vec2(-1.0, 11.785), vec2(5.485, 11.885)));  // baseline
	line = max(line, box(p, vec2(-1.0, 6.35), vec2(4.115, 6.40)));      // service
	line = max(line, box(p, vec2(-1.0, -1.0), vec2(0.025, 6.40)));      // centre
	line = max(line, box(p, vec2(-1.0, 11.685), vec2(0.025, 11.785)));  // centre mark
	vec3 base = mix(outer, inner, box(p, vec2(-1.0), vec2(5.485, 11.885)));
	float near = 1.0 - smoothstep(0.004, 0.03, fwidth(world.x));
	base *= 1.0 + (noise(world.xz * 60.0) - 0.5) * 0.10 * near;
	float patchy = cloud(world.xz * 0.9) * 0.6 + cloud(world.xz * 3.1) * 0.4;
	// Where players stand most: around the baseline and in the middle.
	float worn = exp(-pow((p.y - 12.3) / 1.1, 2.0)) * exp(-pow(p.x / 3.4, 2.0));
	if (kind == 0) {
		base *= 0.96 + patchy * 0.08;
	} else if (kind == 1) {
		base *= 0.86 + patchy * 0.24;
		base = mix(base, base * 1.18, worn * 0.6);
		line *= 0.86 + 0.14 * cloud(world.xz * 14.0);
	} else {
		float stripe = smoothstep(-0.08, 0.08, sin(world.z * 1.32));
		base *= mix(0.86, 1.10, stripe) * (0.90 + patchy * 0.20);
		base = mix(base, vec3(0.42, 0.36, 0.20), worn * 0.55 * smoothstep(0.25, 0.75, patchy + worn * 0.3));
	}
	ALBEDO = mix(base, vec3(0.93), line);
	ROUGHNESS = kind == 0 ? 0.8 : 0.97;
	SPECULAR = 0.15;
}
