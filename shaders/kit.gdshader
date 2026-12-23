shader_type spatial;
render_mode cull_disabled;
// Clothes: fabric folds from textures, colours and trim painted by position on
// the body at rest (UV2), so edges stay sharp at any distance.

uniform vec3 main_color : source_color = vec3(1.0);
uniform vec3 trim_color : source_color = vec3(0.0);
uniform int style = 0;          // 0 cuffs, 1 chest band, 2 shoulders, 3 side panels, 9 shorts
uniform vec2 shoulder = vec2(0.18, 1.5);
uniform vec2 elbow = vec2(0.4, 1.3);
uniform float hem = 0.6;
uniform bool textured = false;
uniform sampler2D shade : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D folds : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

float edge(float at, float value) {
	float w = fwidth(value) + 0.0004;
	return smoothstep(at - w, at + w, value);
}

void fragment() {
	vec2 p = vec2(abs(UV2.x), UV2.y);
	float trim = 0.0;
	if (style == 9) {
		trim = edge(0.0, p.x - (0.150 + (1.0 - p.y) * 0.03)) * 0.0 + (1.0 - edge(hem + 0.014, p.y));
	} else {
		vec2 along = normalize(elbow - shoulder);
		float down = dot(p - shoulder, along);
		float on_sleeve = edge(0.02, down) * edge(shoulder.x + 0.015, p.x);
		float cuff = on_sleeve * edge(distance(shoulder, elbow) * 0.70, down);
		trim = cuff;
		float body = 1.0 - on_sleeve;
		if (style == 1) {
			float y = shoulder.y - p.y;
			trim = max(trim, body * edge(0.13, y) * (1.0 - edge(0.20, y)));
		} else if (style == 2) {
			float y = shoulder.y - p.y + p.x * 0.25;
			trim = max(trim, max(on_sleeve, body * (1.0 - edge(0.085, y))));
		} else if (style == 3) {
			trim = max(trim, body * edge(shoulder.x * 0.66, p.x) * edge(0.13, shoulder.y - p.y));
		}
	}
	vec3 color = mix(main_color, trim_color, trim);
	if (textured) {
		color *= mix(0.72, 1.12, texture(shade, UV).r * 1.6);
		NORMAL_MAP = texture(folds, UV).rgb;
		NORMAL_MAP_DEPTH = 0.9;
	}
	ALBEDO = FRONT_FACING ? color : color * 0.45;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
