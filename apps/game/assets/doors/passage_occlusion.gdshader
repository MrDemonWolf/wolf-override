shader_type canvas_item;

// The actor, its reflection and the loose cable share this drawing surface. The jamb and
// painted wall live on independent surfaces and stay visible where this foreground ends.
uniform float jamb_screen_u = 1.0;

void fragment() {
	if (SCREEN_UV.x >= jamb_screen_u) {
		discard;
	}
}
