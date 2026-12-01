shader_type canvas_item;

// Landmarks in the painted 384 x 240 portrait. Separate the lower lip and chin
// around the closed lip seam. The cheeks and mouth corners stay anchored.
uniform float jaw : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec2 px = UV * vec2(384.0, 240.0);
	float across = (px.x - 194.0) / 23.0;
	float width = max(0.0, 1.0 - across * across);
	float seam = 139.0 + 3.0 * across * across;
	float opening = 11.0 * jaw * width;
	float below = px.y - seam;
	vec2 sample_px = px;
	sample_px.y -= opening * (1.0 - smoothstep(9.0, 53.0, below)) * smoothstep(-0.5, 1.0, below);
	vec4 skin = texture(TEXTURE, sample_px / vec2(384.0, 240.0));
	float cavity = smoothstep(-0.4, 0.7, below) * (1.0 - smoothstep(opening - 0.7, opening + 0.4, below)) * smoothstep(0.0, 1.5, opening);
	skin.rgb = mix(skin.rgb, vec3(0.045, 0.065, 0.073), cavity);
	COLOR = skin * tint;
}
