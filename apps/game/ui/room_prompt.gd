class_name RoomPrompt
extends Control
## Screen-space dialogue, objectives and controls. Rooms supply content through present().
## Prompts take no input so the bench remains tappable behind them.

## The stage the rooms draw on. Captions sit under its letterboxed wide shot.
const Room := preload("res://scenes/greybox_room.gd")
## Caption heights in reference pixels (the 960x540 stage), shared by the rooms and the Settings
## preview. 24 px matches the console body text; 32 px is the Large captions setting.
const CAPTION_NORMAL := 24
const CAPTION_LARGE := 32
## The console's speaker label is 16 reference px. Keep at least 11 rendered px in tiny
## touch landscape previews, matching the label's target size on the shortest phone.
const SPEAKER_SIZE := 16
const TOUCH_LANDSCAPE_MIN_SCALE := 11.0 / SPEAKER_SIZE
## Opacity of the caption plate over the stage. The plate is the theme's recess colour at
## 93% (the old #09131eee literal), so the set still reads faintly behind a long line.
const PLATE_ALPHA := 0.93
## Portrait size and text inset in reference UI pixels. The inset includes a gutter
## between the artwork and the caption text.
const PORTRAIT_SIZE := Vector2(64, 64)
const PORTRAIT_INSET := 72.0

## The shell tracks the last input device even while the room is paused.
var controller := false
var _objective := false
var _touch_enabled := false
var _speech := ""
var _caption_size := CAPTION_NORMAL
## Body font size in local UI px, used for both shaping and painting.
var _body_size := CAPTION_NORMAL
var _speech_height := 0.0
var _speaker := ""
var _portrait: Texture2D


## Reference caption height in pixels for the player's Large captions setting.
static func caption_pixels(large: bool) -> int:
	return CAPTION_LARGE if large else CAPTION_NORMAL


## Convert the phone's short side in window pixels to the caption's rendered px per UI px.
## Keeping this relative gives a native 3× window and its point-sized preview the same line lengths.
static func touch_font_scale(view: Vector2, pixels: Vector2) -> float:
	var wide := maxf(view.aspect(), 1.0 / view.aspect()) >= 1.85
	return minf(pixels.x, pixels.y) / (440.0 if wide else 540.0)


## True when the small landscape HUD needs the fixed minimum rendered label size.
static func uses_compact_touch_layout(view: Vector2, raw_scale: float) -> bool:
	return view.x >= view.y and raw_scale < TOUCH_LANDSCAPE_MIN_SCALE


## Refit the strip whenever the window changes size or orientation.
func _ready() -> void:
	get_viewport().size_changed.connect(_fit)


## Touch play sizes type against the phone's short side and keeps clear of system insets.
func enable_touch(enabled: bool) -> void:
	_touch_enabled = enabled
	_fit()


## Show a caption at `caption_size` reference pixels with an optional portrait cel.
## Refit when the line or portrait slot changes. Swapping cels only repaints the strip.
func present(speech: String, caption_size: int, speaker: String = "DIRECTOR",
		objective: bool = false, portrait: Texture2D = null) -> void:
	visible = not speech.is_empty()
	var same_line := _speech == speech and _caption_size == caption_size and _speaker == speaker and _objective == objective
	var same_slot := (_portrait == null) == (portrait == null)
	if same_line and same_slot:
		if _portrait != portrait:
			_portrait = portrait
			queue_redraw()
		return
	_portrait = portrait
	_objective = objective
	_speaker = speaker
	_speech = speech
	_caption_size = caption_size
	accessibility_name = "%s. %s" % [speaker, speech] if visible else ""
	_fit()


## Return the visible dialogue or sound cue with its speaker for the Pause menu.
## Contextual control hints are omitted because Pause supplies its own instructions.
func dialogue_text() -> String:
	if not visible or _objective:
		return ""
	return "%s  %s" % [_speaker, _speech]


## Size the type against physical window pixels independently of the letterboxed room.
## In tall windows put instructions above the set and captions below the repair.
## Sizes below are local UI pixels; `units` converts them to canvas units.
func _fit() -> void:
	if _speech.is_empty():
		return
	var view := get_viewport_rect().size
	var pixels := Vector2(get_window().size)
	if view.x <= 0 or pixels.x <= 0:
		return
	var physical_scale := clampf(minf(pixels.x / Room.STAGE_SIZE.x, pixels.y / Room.STAGE_SIZE.y), 0.76, 1.6)
	var compact_touch := false
	_body_size = _caption_size
	if _touch_enabled:
		physical_scale = touch_font_scale(view, pixels)
		compact_touch = uses_compact_touch_layout(view, physical_scale)
		if compact_touch:
			# Keep the label at 11 rendered px without making the body fill the short shot.
			# At 320×180, 18 or 23 local px gives about 12 or 16 rendered px.
			var min_body_size := 23 if _caption_size == CAPTION_LARGE else 18
			_body_size = maxi(min_body_size, roundi(_caption_size * physical_scale / TOUCH_LANDSCAPE_MIN_SCALE))
			physical_scale = TOUCH_LANDSCAPE_MIN_SCALE
	var units := physical_scale * view.x / pixels.x
	scale = Vector2.ONE * units
	var safe := OpeningTouchControls.safe_rect(get_viewport()) if _touch_enabled else get_viewport_rect()
	var short_window := pixels.y < 250.0 and pixels.x >= pixels.y
	var available := safe.grow(-10.0 * units)
	var tall := view.aspect() < 0.8
	var deck: OpeningTouchControls = get_node_or_null("%TouchControls") as OpeningTouchControls if _touch_enabled else null
	if _objective:
		# The compact instruction can use the space to the left of Pause to avoid wrapping
		# a second line over the room cue. Every other wide layout also reserves the FPS column.
		if compact_touch and deck and deck.pause_button.is_visible_in_tree():
			available.end.x = minf(available.end.x, deck.pause_button.position.x - deck.side * 0.5 - 10.0 * units)
		elif not tall:
			available.size.x *= 0.70
	elif deck and deck.right.is_visible_in_tree():
		# Read actual button bounds so the caption also fits around system insets.
		var left_edge := deck.right.position.x + deck.side * 0.5 + 10.0 * units
		if view.x >= view.y:
			available = available.grow_individual(available.position.x - left_edge, 0, 0, 0)
		else:
			safe.end.y = deck.right.position.y - deck.side * 0.5
	var portrait_inset := PORTRAIT_INSET if _portrait else 0.0
	var width := minf(590.0 + portrait_inset, available.size.x / units)
	if _objective:
		var text_width := get_theme_default_font().get_string_size(_speech, HORIZONTAL_ALIGNMENT_LEFT, -1, _body_size).x
		if compact_touch:
			var speaker_width := get_theme_default_font().get_string_size(_speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, SPEAKER_SIZE).x
			text_width = maxf(text_width, speaker_width)
		width = minf(width, text_width + 28.0)
	# Shape and paint with the same font and width so larger captions can wrap on a phone.
	_speech_height = get_theme_default_font().get_multiline_string_size(
		_speech, HORIZONTAL_ALIGNMENT_LEFT, width - 26.0 - portrait_inset, _body_size).y
	var height := maxf(62.0 if short_window else 78.0, 33.0 + _speech_height)
	if _portrait:
		height = maxf(height, PORTRAIT_SIZE.y + 12.0)
	size = Vector2(width, height)
	var room_height := minf(view.x * Room.STAGE_SIZE.y / Room.STAGE_SIZE.x, view.y)
	var lower_margin := minf(22.0 * units, view.y * 0.027)
	var bottom_limit := safe.end.y - lower_margin - height * units
	var below_room := (view.y + room_height) * 0.5 + 12.0 * units
	var left := maxf(available.position.x, safe.get_center().x - size.x * units * 0.5)
	if tall:
		available.position.y = maxf(available.position.y, view.y - below_room - height * units)
		# The close repair shot places the glove below the wide shot's floor.
		below_room = maxf(below_room, view.y * 0.73)
	position = available.position if _objective else Vector2(left, minf(below_room, bottom_limit))
	queue_redraw()


## Draw the plate, its signal-coloured edge, the speaker label and the wrapped line.
## All dimensions below are local UI pixels.
func _draw() -> void:
	if _speech.is_empty():
		return
	var font := get_theme_default_font()
	var paper := get_theme_color("paper", "Console")
	var signal_color := get_theme_color("amber" if _objective else "signal", "Console")
	draw_rect(Rect2(Vector2.ZERO, size), Color(get_theme_color("recess", "Console"), PLATE_ALPHA))
	draw_rect(Rect2(0, 0, 3, size.y), signal_color)
	var portrait_inset := PORTRAIT_INSET if _portrait else 0.0
	if _portrait:
		var portrait_rect := Rect2(Vector2(9.0, (size.y - PORTRAIT_SIZE.y) * 0.5), PORTRAIT_SIZE)
		draw_rect(portrait_rect, get_theme_color("ink", "Console"))
		draw_texture_rect(_portrait, portrait_rect, false)
	var label_y := minf(18.0, size.y * 0.22)
	draw_string(font, Vector2(14.0 + portrait_inset, label_y + 5), _speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, SPEAKER_SIZE, signal_color)
	var baseline := size.y - 8.0 - _speech_height + font.get_ascent(_body_size)
	draw_multiline_string(font, Vector2(13.0 + portrait_inset, baseline), _speech, HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 26.0 - portrait_inset, _body_size, -1, paper)
