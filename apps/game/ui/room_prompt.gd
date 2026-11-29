class_name RoomPrompt
extends Control
## Screen-space dialogue and use prompts. It never takes focus or consumes gameplay input.

const PAPER := Color("#eaf4f8")
const LIGHT := Color("#99d7ee")
const PLATE := Color("#09131eee")
var _action := ""
var _speech := ""
var _caption_size := 24
var _controller := false


## Reference caption heights shared by in-room dialogue and the Settings preview.
static func caption_pixels(large: bool) -> int:
	return 32 if large else 24


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)


## Room scripts supply their visible cue and caption size in reference pixels.
## An empty action removes the entire surface. The game controls when an action is accepted.
func present(action: String, speech: String, caption_size: int) -> void:
	visible = not action.is_empty()
	if _action == action and _speech == speech and _caption_size == caption_size:
		return
	_action = action
	_speech = speech
	_caption_size = caption_size
	accessibility_name = ("%s. %s" % [speech, action]) if not speech.is_empty() else action
	_fit()


## Follow the last device used, including a stick used to approach the shoulder.
## The four-dot south button icon works across controller brands.
func _input(event: InputEvent) -> void:
	var pad := _controller
	if event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		pad = true
	elif event is InputEventKey and event.pressed:
		pad = false
	if _controller != pad:
		_controller = pad
		queue_redraw()


## Size the type against physical window pixels independently of the letterboxed room.
## In portrait, place the prompt just below the set rather than across the actors.
func _fit() -> void:
	if _action.is_empty():
		return
	var view := get_viewport_rect().size
	var pixels := Vector2(get_window().size)
	if view.x <= 0 or pixels.x <= 0:
		return
	var physical_scale := clampf(minf(pixels.x / 960.0, pixels.y / 540.0), 0.76, 1.6)
	var units := physical_scale * view.x / pixels.x
	scale = Vector2.ONE * units
	var available_width := view.x / units - 20.0
	var large := _caption_size > 24
	var short_window := pixels.y < 250.0 and pixels.x >= pixels.y
	var speech_height := 62.0 if short_window else 78.0
	var height := speech_height if not _speech.is_empty() else 46.0
	var width := 590.0 if not _speech.is_empty() else (223.0 if large else 198.0)
	size = Vector2(minf(width, available_width), height)
	var room_height := minf(view.x * 540.0 / 960.0, view.y)
	var lower_margin := minf(22.0 * units, view.y * 0.027)
	var bottom_limit := view.y - lower_margin - height * units
	var below_room := (view.y + room_height) * 0.5 + 12.0 * units
	position = Vector2((view.x - size.x * units) * 0.5, minf(below_room, bottom_limit))
	queue_redraw()


## Render the keycap or controller face buttons alongside the action, with a separate
## dialogue row only while speech is present. All dimensions below are local UI pixels.
func _draw() -> void:
	if _action.is_empty():
		return
	var font := get_theme_default_font()
	var has_speech := not _speech.is_empty()
	var large := _caption_size > 24
	var action_size := (18 if has_speech else 22) if large else (15 if has_speech else 18)
	draw_rect(Rect2(Vector2.ZERO, size), PLATE)
	draw_rect(Rect2(0, 0, 3, size.y), LIGHT)
	var text_width := font.get_string_size(_action, HORIZONTAL_ALIGNMENT_LEFT, -1, action_size).x
	var cap_width := 29.0 if _controller else 45.0
	var action_x := size.x - 13.0 - text_width - 9.0 - cap_width if has_speech else (size.x - text_width - 9.0 - cap_width) * 0.5
	var center_y := minf(18.0, size.y * 0.22) if has_speech else size.y * 0.5
	draw_string(font, Vector2(action_x + cap_width + 9, center_y + action_size * 0.35), _action, HORIZONTAL_ALIGNMENT_LEFT, -1, action_size, PAPER)
	if _controller:
		var center := Vector2(action_x + cap_width * 0.5, center_y)
		for direction in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
			draw_circle(center + direction * 6.0, 3.0, LIGHT if direction == Vector2.DOWN else Color("#6e8799"), direction == Vector2.DOWN, -1.0 if direction == Vector2.DOWN else 1.2, true)
	else:
		var cap := Rect2(action_x, center_y - 10, cap_width, 21)
		draw_rect(cap, Color("#3d5364"), false, 1.3)
		draw_string(font, cap.position + Vector2(0, 16), "Enter", HORIZONTAL_ALIGNMENT_CENTER, cap_width, 14, PAPER)
	if has_speech:
		draw_string(font, Vector2(14, center_y + 5), "DIRECTOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, LIGHT)
		draw_string(font, Vector2(13, size.y - 12), _speech, HORIZONTAL_ALIGNMENT_LEFT, size.x - 25, _caption_size, PAPER)
