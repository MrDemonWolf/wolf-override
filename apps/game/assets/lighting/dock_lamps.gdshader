shader_type canvas_item;

// The room plate contains the metal grain and wet floor but its two practicals are unlit.
// Stage positions are 960x540 design pixels; resizing the game preserves these light marks.
// lamps_x holds the two practicals' x, set by charging_bay.gd from its LAMP_X constant.
uniform vec2 lamps_x;
varying vec2 stage_px;
void vertex() {
	stage_px = VERTEX;
}

// Light spreads down damp steel, then returns as a narrower streak in the wet deck.
float fixture(vec2 point, float lamp_x) {
	float y = max(point.y - 48.0, 0.0);
	float wall_x = (point.x - lamp_x) / (30.0 + y * 0.38);
	float wall = exp(-wall_x * wall_x - y / 230.0);
	float floor_y = max(point.y - 358.0, 0.0);
	float floor_x = (point.x - lamp_x) / (23.0 + floor_y * 0.34);
	float sheen = exp(-floor_x * floor_x - floor_y / 250.0);
	return mix(wall, 1.55 * sheen, smoothstep(351.0, 371.0, point.y));
}

void fragment() {
	vec3 steel = COLOR.rgb;
	float wash = fixture(stage_px, lamps_x.x) + fixture(stage_px, lamps_x.y);
	COLOR.rgb = steel * (vec3(0.82, 0.93, 1.05) + wash * vec3(0.04, 0.62, 1.15));
}
