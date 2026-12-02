class_name RoomPrompt
extends Control
## Screen-space dialogue and use prompts. On mobile the plate itself is the multi-touch Use target.
## It is also the game's one record of the input device used last (see uses_controller).
signal touch_requested
## Emitted when the last input moves between keyboard, controller and touch, so other
## surfaces such as the Pause legend follow the same device without tracking input again.
signal input_device_changed

var _touch := TouchScreenButton.new()
var _touch_enabled := false
var _touch_hint := false
var _action_plate := StyleBoxFlat.new()

const PLATE := Color("#09131eee")
var _action := ""
var _speech := ""
var _caption_size := 24
var _speech_height := 0.0
var _speaker := ""
var _controller := false


## Reference caption heights shared by in-room dialogue and the Settings preview.
static func caption_pixels(large: bool) -> int:
	return 32 if large else 24


func _ready() -> void:
	_action_plate.bg_color = Color("#122c38f0")
	_action_plate.border_color = Color("#93bbcd")
	_action_plate.set_border_width_all(1)
	_action_plate.set_corner_radius_all(24)
	add_child(_touch)
	_touch.hide()
	_touch.pressed.connect(_tap)
	get_viewport().size_changed.connect(_fit)


## Keep desktop prompts informational. A mobile prompt activates only while the room offers it.
func enable_touch(enabled: bool) -> void:
	if enabled != _touch_enabled:
		_touch_hint = enabled
	_touch_enabled = enabled
	_touch.visible = enabled
	_fit()


## Room scripts supply their visible cue and caption size in reference pixels.
## An empty action removes the entire surface. The game controls when an action is accepted.
func present(action: String, speech: String, caption_size: int, speaker: String = "DIRECTOR") -> void:
	visible = not action.is_empty() or not speech.is_empty()
	_touch.visible = _touch_enabled and not action.is_empty()
	if _action == action and _speech == speech and _caption_size == caption_size and _speaker == speaker:
		return
	_speaker = speaker
	_action = action
	_speech = speech
	_caption_size = caption_size
	accessibility_name = ("%s. %s" % [speech, action]) if not speech.is_empty() else action
	_fit()


## True while the last input was a controller button or a stick pushed past half travel.
func uses_controller() -> bool:
	return _controller


## The native target handles a second finger even while a thumb owns a movement button.
func _tap() -> void:
	_set_device(false, true)
	touch_requested.emit()


## Follow the last device used, including a stick used to approach the shoulder.
## The four-dot south button icon works across controller brands.
func _input(event: InputEvent) -> void:
	var pad := _controller
	var tap := _touch_hint
	if event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		pad = true
		tap = false
	elif event is InputEventKey and event.pressed:
		pad = false
		tap = false
	elif _touch_enabled and event is InputEventScreenTouch and event.pressed:
		pad = false
		tap = true
	_set_device(pad, tap)


## Record the device used last, repaint the cue and announce the change. pad is a
## controller, tap a touch; both false means the keyboard.
func _set_device(pad: bool, tap: bool) -> void:
	if _controller == pad and _touch_hint == tap:
		return
	_touch_hint = tap
	_controller = pad
	queue_redraw()
	input_device_changed.emit()


## Size the type against physical window pixels independently of the letterboxed room.
## In portrait, place the prompt just below the set rather than across the actors.
func _fit() -> void:
	if _action.is_empty() and _speech.is_empty():
		return
	var view := get_viewport_rect().size
	var pixels := Vector2(get_window().size)
	if view.x <= 0 or pixels.x <= 0:
		return
	var physical_scale := clampf(minf(pixels.x / 960.0, pixels.y / 540.0), 0.76, 1.6)
	if _touch_enabled:
		# A native 3× window and its point-sized preview must keep the same line lengths.
		physical_scale = minf(pixels.x, pixels.y) / (440.0 if maxf(view.aspect(), 1.0 / view.aspect()) >= 1.85 else 540.0)
	var units := physical_scale * view.x / pixels.x
	scale = Vector2.ONE * units
	var safe := OpeningTouchControls.safe_rect(get_viewport()) if _touch_enabled else get_viewport_rect()
	var available_width := safe.size.x / units - 20.0
	var large := _caption_size > 24
	var short_window := pixels.y < 250.0 and pixels.x >= pixels.y
	var speech_height := 62.0 if short_window else 78.0
	var height := speech_height if not _speech.is_empty() else 46.0
	if _touch_enabled:
		height = maxf(height, OpeningTouchControls.target_side(get_viewport()) / units)
	var width := 590.0 if not _speech.is_empty() else (223.0 if large else 198.0)
	if _touch_enabled and _speech.is_empty():
		width = 173.0 if large else 147.0
	width = minf(width, available_width)
	if not _speech.is_empty():
		# Shape and paint with the same font and width so larger captions can wrap on a phone.
		_speech_height = get_theme_default_font().get_multiline_string_size(
				_speech, HORIZONTAL_ALIGNMENT_LEFT, width - 26.0, _caption_size).y
		height = maxf(height, 33.0 + _speech_height)
	size = Vector2(width, height)
	var room_height := minf(view.x * 540.0 / 960.0, view.y)
	var lower_margin := minf(22.0 * units, view.y * 0.027)
	if _touch_enabled and _speech.is_empty():
		lower_margin = OpeningTouchControls.target_side(get_viewport()) * 0.22
	var bottom_limit := safe.end.y - lower_margin - height * units
	var below_room := (view.y + room_height) * 0.5 + 12.0 * units
	position = Vector2(safe.get_center().x - size.x * units * 0.5, minf(below_room, bottom_limit))
	if _touch_enabled:
		if _speech.is_empty():
			position = Vector2(safe.end.x - size.x * units - lower_margin, bottom_limit)
		OpeningTouchControls.fit_target(_touch, size * 0.5, size)
	queue_redraw()


## Render the keycap or controller face buttons alongside the action, with a separate
## dialogue row only while speech is present. All dimensions below are local UI pixels.
func _draw() -> void:
	if _action.is_empty() and _speech.is_empty():
		return
	var font := get_theme_default_font()
	var paper := get_theme_color("paper", "Console")
	var signal_color := get_theme_color("signal", "Console")
	var has_speech := not _speech.is_empty()
	var large := _caption_size > 24
	var action_size := (18 if has_speech else 22) if large else (15 if has_speech else 18)
	if _touch_hint and not has_speech:
		draw_style_box(_action_plate, Rect2(Vector2.ZERO, size))
		draw_string(font, Vector2(0, size.y * 0.5 + action_size * 0.35), _action, HORIZONTAL_ALIGNMENT_CENTER, size.x, action_size, paper)
		return
	draw_rect(Rect2(Vector2.ZERO, size), PLATE)
	draw_rect(Rect2(0, 0, 3, size.y), signal_color)
	var center_y := minf(18.0, size.y * 0.22) if has_speech else size.y * 0.5
	if not _action.is_empty():
		var text_width := font.get_string_size(_action, HORIZONTAL_ALIGNMENT_LEFT, -1, action_size).x
		var cap_width := 29.0 if _controller else 45.0
		var action_x := size.x - 13.0 - text_width - 9.0 - cap_width if has_speech else (size.x - text_width - 9.0 - cap_width) * 0.5
		draw_string(font, Vector2(action_x + cap_width + 9, center_y + action_size * 0.35), _action, HORIZONTAL_ALIGNMENT_LEFT, -1, action_size, paper)
		if _controller:
			var center := Vector2(action_x + cap_width * 0.5, center_y)
			for direction in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
				draw_circle(center + direction * 6.0, 3.0, signal_color if direction == Vector2.DOWN else Color("#6e8799"), direction == Vector2.DOWN, -1.0 if direction == Vector2.DOWN else 1.2, true)
		elif not _touch_hint:
			var cap := Rect2(action_x, center_y - 10, cap_width, 21)
			draw_rect(cap, Color("#3d5364"), false, 1.3)
			draw_string(font, cap.position + Vector2(0, 16), "Enter", HORIZONTAL_ALIGNMENT_CENTER, cap_width, 14, paper)
	if has_speech:
		draw_string(font, Vector2(14, center_y + 5), _speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, signal_color)
		var baseline := size.y - 8.0 - _speech_height + font.get_ascent(_caption_size)
		draw_multiline_string(font, Vector2(13, baseline), _speech, HORIZONTAL_ALIGNMENT_LEFT,
				size.x - 26.0, _caption_size, -1, paper)
