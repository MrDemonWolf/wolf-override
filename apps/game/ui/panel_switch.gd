extends Button
## A latching equipment switch. The whole labelled row is a native focusable toggle.

## Draw its word and movable contact after the button background; the contact position
## identifies the state even when the light is indistinguishable from the dark track.
func _draw() -> void:
	var housing := Rect2(size.x - 57.0, (size.y - 18.0) * 0.5, 42.0, 18.0)
	var lit := get_theme_color("signal", "Console")
	draw_rect(housing, get_theme_color("recess", "Console"))
	draw_rect(housing, get_theme_color("rim", "Console"), false, 1.0)
	var state := "On" if button_pressed else "Off"
	draw_string(get_theme_default_font(), Vector2(housing.position.x - 42.0, size.y * 0.5 + 5.0), state, HORIZONTAL_ALIGNMENT_RIGHT, 32, 15, lit if button_pressed else get_theme_color("secondary", "Console"))
	var contact := Rect2(housing.position + Vector2(23 if button_pressed else 3, 3), Vector2(16, 12))
	draw_rect(contact, lit if button_pressed else get_theme_color("grip_off", "Console"))
	draw_line(contact.position + Vector2(7, 2), contact.position + Vector2(7, 10), get_theme_color("groove", "Console"), 1)
