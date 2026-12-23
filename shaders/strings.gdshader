shader_type spatial;
render_mode cull_disabled, shadows_disabled;

void fragment() {
	vec2 p = UV * vec2(17.0, 20.0);
	vec2 w = fwidth(p);
	vec2 d = abs(fract(p) - 0.5);
	vec2 cord = 1.0 - smoothstep(vec2(0.06), vec2(0.06) + w * 1.2, 0.5 - d);
	float net = max(cord.x, cord.y);
	ALPHA = mix(net * 0.95, 0.30, smoothstep(0.2, 0.7, max(w.x, w.y)));
	ALBEDO = vec3(0.92, 0.95, 0.80);
	ROUGHNESS = 0.5;
}
