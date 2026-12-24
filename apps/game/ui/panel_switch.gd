extends Button
## Draw the setting's state at the trailing edge of a native focusable toggle row.

## The row style reserves 59 UI pixels for the state word and marker.
func _draw() -> void:
	var state := "On" if button_pressed else "Off"
	var color := get_theme_color("signal" if button_pressed else "secondary", "Console")
	if disabled:
		color = Color(color, 0.65)
	var font := get_theme_font("font", "InstrumentLabel")
	var font_px := get_theme_font_size("font_size", "InstrumentLabel")
	var baseline := (size.y + font.get_ascent(font_px) - font.get_descent(font_px)) * 0.5
	draw_string(font, Vector2(size.x - 55.0, baseline), state, HORIZONTAL_ALIGNMENT_RIGHT, 31, font_px, color)
	draw_circle(Vector2(size.x - 14.0, size.y * 0.5), 3.0, color, button_pressed, -1.0 if button_pressed else 1.0, true)
