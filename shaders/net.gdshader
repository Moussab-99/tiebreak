shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	vec2 cell = UV / 0.045;
	vec2 w = fwidth(cell);
	vec2 d = abs(fract(cell - 0.5) - 0.5);
	vec2 cord = 1.0 - smoothstep(vec2(0.05), vec2(0.05) + w * 1.2, d);
	float mesh = max(cord.x, cord.y);
	// Far away the cords blur into an even tint instead of flickering.
	ALPHA = mix(mesh * 0.85, 0.34, smoothstep(0.25, 0.7, max(w.x, w.y)));
	ALBEDO = vec3(0.04, 0.05, 0.06);
}
