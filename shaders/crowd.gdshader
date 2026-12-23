shader_type spatial;
render_mode shadows_disabled;

uniform float excitement = 0.0;

void vertex() {
	float id = float(INSTANCE_ID);
	float beat = fract(sin(id * 12.9898) * 43758.5453);
	// Everyone shifts a little; during applause most of them bounce.
	VERTEX.x += sin(TIME * (0.6 + beat) + id) * 0.02;
	VERTEX.y += abs(sin(TIME * (7.0 + beat * 5.0) + id)) * 0.16 * excitement * step(0.25, beat);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
