shader_type spatial;
// Paints the court and its lines from real measurements, smooth at any distance.
render_mode diffuse_burley;

uniform vec3 inner : source_color = vec3(0.10, 0.30, 0.56);
uniform vec3 outer : source_color = vec3(0.12, 0.40, 0.33);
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
	ALBEDO = mix(base, vec3(0.93), line);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
