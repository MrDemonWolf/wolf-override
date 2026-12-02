shader_type canvas_item;
render_mode unshaded, blend_mul;

// A single lighting pass covers the painted metal, characters, tools and wet deck.
// Positions below use the same 960x540 room coordinates as their physical fittings.
uniform float work_light : hint_range(0.0, 1.0) = 0.0;
uniform float charger : hint_range(0.0, 1.0) = 1.0;
uniform float speaker : hint_range(0.0, 1.0) = 0.0;
uniform float passage : hint_range(0.0, 1.0) = 0.0;
// Room positions of the stall's roof lamp and of the pad pilot's floor reflection, set by
// charging_bay.gd from STALL_LAMP and PILOT_REFLECTION.
uniform vec2 lamp_px;
uniform vec2 pilot_px;
varying vec2 room_px;

void vertex() {
	room_px = VERTEX;
}

// Elliptical falloff lets the same source wash a tall wall and skim a horizontal deck.
float spill(vec2 source, vec2 radius) {
	vec2 r = (room_px - source) / radius;
	return exp(-dot(r, r));
}

void fragment() {
	vec3 exposure = mix(vec3(0.18, 0.23, 0.31), vec3(0.79, 0.86, 0.94), work_light);
	float rail = spill(lamp_px + vec2(0.0, 52.0), vec2(110.0, 92.0));
	float deck = spill(vec2(335.0, 382.0), vec2(112.0, 21.0));
	exposure += (rail + 0.34 * deck) * vec3(0.20, 0.25, 0.28) * work_light;

	// The induction pad lights the underside of his armour and reflects along the wet deck.
	float charge = spill(vec2(405.0, 349.0), vec2(145.0, 48.0));
	charge += 0.55 * spill(pilot_px, vec2(41.0, 18.0));
	exposure += charger * charge * vec3(0.20, 0.41, 0.45);
	exposure += speaker * spill(vec2(184.0, 301.0), vec2(91.0, 69.0)) * vec3(0.31, 0.15, 0.04);
	float corridor = spill(vec2(800.0, 330.0), vec2(99.0, 102.0));
	exposure += passage * corridor * vec3(0.04, 0.16, 0.22);
	COLOR = vec4(exposure, 1.0);
}
