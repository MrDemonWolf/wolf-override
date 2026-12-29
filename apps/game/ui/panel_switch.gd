extends Button
## Draw the position and state of an inset switch on a native focusable toggle row.

## Draw in console UI units. SwitchFace and SwitchHover reserve 86 units for the state
## word and the switch track. Position plus text distinguishes the state without color.
func _draw() -> void:
	var color := get_theme_color("signal" if button_pressed else "secondary", "Console")
	if disabled:
		color = get_theme_color("grip_off", "Console")
	var center := size.y * 0.5
	var track := Rect2(size.x - 46.0, center - 7.0, 34.0, 14.0)
	var fill := get_theme_color("active" if button_pressed else "recess", "Console")
	# A filled inset keeps thin horizontal edges visible at fractional phone scales.
	draw_rect(track, color)
	draw_rect(track.grow(-1.5), fill)
	var thumb_x := track.end.x - 14.0 if button_pressed else track.position.x + 3.0
	draw_rect(Rect2(thumb_x, center - 4.0, 11.0, 8.0), color)
	var font := get_theme_font("font", "InstrumentLabel")
	var font_px := get_theme_font_size("font_size", "InstrumentLabel")
	var baseline := center + (font.get_ascent(font_px) - font.get_descent(font_px)) * 0.5
	var state := "On" if button_pressed else "Off"
	draw_string(font, Vector2(size.x - 83.0, baseline), state, HORIZONTAL_ALIGNMENT_RIGHT, 29, font_px, color)
