shader_type canvas_item;
// Keeps the part of a drawing above (side -1) or below (side 1) a slanted line.
uniform float side = 1.0;
uniform vec2 line;   // height at x = 0, and slope
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float d = (at.y - line.x - line.y * at.x) * side;
	COLOR.a *= clamp(d / max(fwidth(d), 0.0001) + 0.5, 0.0, 1.0);
}
