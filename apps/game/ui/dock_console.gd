extends Control
## Frame the archived corridor painting around its subjects; the scrollable controls
## use the dark right wall in landscape and the lower edge of the cover in portrait.

@export var key_art: Texture2D
@export var bay_art: Texture2D
@export var workbench_art: Texture2D
## The IGDB cover uses the 705 × 940 px area starting at x=118 in the 1672 px painting.
const COVER_CROP := Rect2(118, 0, 705, 940)
const RoomArt := preload("res://scenes/greybox_room.gd")
@export var engineer_art: Texture2D
@export var resting_wolf_art: Texture2D
var _page: StringName
var _portrait := false
var _touch := false
var _compact := false
var _art_rect := Rect2()
var _source := Rect2()
var _instrument := Rect2()
## Console-local bounds of the settings illustration. Empty when the characters are hidden.
var workbench_wolf_rect := Rect2()
var _workbench_engineer_rect := Rect2()


## Rebuild both the artwork crop and the control layout on a display mode or window resize.
func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()


## Room thumbnails reuse the paintings already resident for the opening.
func checkpoint_art(bay: bool) -> Texture2D:
	return bay_art if bay else workbench_art


## Give the title its cover composition. Other pages reserve room for immediate interaction.
func present_page(page: StringName, touch: bool) -> void:
	_touch = touch
	_page = page
	_layout()


## Fit in logical UI pixels. A physical 16 px body-text floor allows a short window
## to scroll while preserving the same focus order at every display size.
func _layout() -> void:
	var view := get_viewport_rect().size
	_portrait = view.x <= view.y
	# Squarer tablet windows have room for taller controls even when their width is modest.
	var landscape_width := clampf(540.0 * view.aspect(), 760.0, 960.0)
	var density := minf(view.x / 460.0, view.y / 620.0) if _portrait else minf(view.x / landscape_width, view.y / 540.0)
	density = maxf(density, 0.8 * view.x / maxi(1, get_window().size.x))
	scale = Vector2.ONE * density
	size = view / density
	var pad := clampf(size.x * 0.045, 16.0, 54.0)
	var column: VBoxContainer = %Column
	var stack := %Scroll.get_child(0) as VBoxContainer
	var workbench := _page in [&"settings", &"credits"]
	var slots := _page in [&"slots", &"slot"]
	stack.alignment = BoxContainer.ALIGNMENT_BEGIN if workbench or slots else BoxContainer.ALIGNMENT_CENTER
	var heading: Label = %Heading
	%Toolbar.visible = workbench or slots
	%Toolbar.get_node("Playback").visible = _page == &"credits"
	%Tabs.visible = _page == &"settings"

	var cover_title := _page == &"title"
	var tight_title := cover_title and not _touch and size.y < 500.0
	var poster := _portrait and cover_title and size.y >= 580.0
	_compact = size.y < 390.0
	%CoverSpace.visible = poster
	heading.visible = not cover_title and not %Toolbar.visible
	var wordmark: TextureRect = %CoverWordmark
	wordmark.visible = cover_title
	wordmark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if poster else TextureRect.STRETCH_KEEP_ASPECT
	# A single thumb row leaves the cover clear on wide landscape phones.
	# A 700-unit minimum keeps all four touch actions in reach down to 568 × 320.
	var bottom := cover_title and _touch and view.aspect() >= 1.7 and size.x >= 700.0
	%Menu.vertical = not bottom
	%Note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if bottom else HORIZONTAL_ALIGNMENT_LEFT
	wordmark.custom_minimum_size = Vector2(minf(396.0, size.x * 0.43), 98) if bottom else Vector2(0, 68 if tight_title else 110)
	wordmark.size_flags_horizontal = Control.SIZE_SHRINK_END if bottom else Control.SIZE_FILL
	wordmark.size_flags_vertical = Control.SIZE_EXPAND_FILL if bottom else Control.SIZE_FILL
	if bottom:
		wordmark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# At 320×180, leave room for the heading, consequence and both choices
	# without scrolling the slot number out of view on a destructive action.
	var gap := 9 if bottom or tight_title else 18
	stack.add_theme_constant_override("separation", 6 if _compact else gap)
	heading.add_theme_font_size_override("font_size", 27 if _compact else 37)
	workbench_wolf_rect = Rect2()
	_workbench_engineer_rect = Rect2()
	if workbench:
		_layout_workbench(column)
		_keep_menu_reachable(column)
		queue_redraw()
		return
	var art_size := key_art.get_size()
	if _compact and size.x < 750.0:
		_art_rect = Rect2(Vector2.ZERO, size)
		# The counter needs its own line when the menu spans the window.
		var top := 40.0 if %FpsCounter.visible else 12.0
		column.position = Vector2(pad, top)
		column.size = Vector2(size.x - 2.0 * pad, size.y - top - 12.0)
	elif _portrait:
		# Keep the full cover composition above the controls. Other menus get
		# a shorter crop of the same painting so their fields stay within reach.
		var art_height := minf(size.y * 0.80, size.x * 1.5) if poster else minf(size.y * 0.48, size.x * 1.14)
		_art_rect = Rect2(0.0, 0.0, size.x, art_height)
		var top := pad if poster else art_height * 0.86
		column.position = Vector2(pad, top)
		column.size = Vector2(size.x - 2.0 * pad, size.y - top - pad)
	else:
		# Limit ultrawide cropping to keep the engineer's head and WOLF's feet together.
		_art_rect = Rect2(0.0, 0.0, minf(size.x, size.y * 2.35), size.y)
		var right_column := minf(450.0, size.x * 0.44)
		# Pause leaves WOLF visible on the right side of the frozen workshop.
		var left := pad if _page in [&"pause", &"confirm"] else size.x - right_column - pad
		# Leave room for Back, the three checkpoint rows and a storage notice.
		var top := clampf(size.y * 0.19, 18.0, maxf(18.0, size.y - 350.0)) if slots else 18.0
		column.position = Vector2(left, top)
		column.size = Vector2(right_column, size.y - top - 18.0)
		if bottom:
			column.position.x = pad
			column.size.x = size.x - pad * 2.0
	_keep_menu_reachable(column)
	if poster:
		# Move the painting with the title so the safe-area inset never puts
		# the lettering across the engineer's face.
		if %FpsCounter.visible:
			column.position.y += 32.0
			column.size.y -= 32.0
		_art_rect.position.y = column.position.y - pad
	var ratio := _art_rect.size.aspect()
	var crop_size := Vector2(minf(art_size.x, art_size.y * ratio), minf(art_size.y, art_size.x / ratio))
	# The portrait cover's centre keeps both characters in view. The wide master
	# already reserves its right half for typography, so trim its left edge sparingly.
	# Reserve a gap between WOLF's ears and the controls on 4:3 tablets.
	var crop_x := COVER_CROP.get_center().x - crop_size.x * 0.5 if _portrait else (art_size.x - crop_size.x) * 0.21
	_source = Rect2(Vector2(clampf(crop_x, 0, art_size.x - crop_size.x), (art_size.y - crop_size.y) * 0.50), crop_size)
	queue_redraw()


## The painting reaches the glass edges. The toolbar and scroll area share the safe width.
func _keep_menu_reachable(column: VBoxContainer) -> void:
	if _touch:
		var safe := get_global_transform().affine_inverse() * OpeningTouchControls.safe_rect(get_viewport())
		var inside := Rect2(column.position, column.size).intersection(safe)
		if inside.has_area():
			column.position = inside.position
			column.size = inside.size
	if %Toolbar.visible:
		var height := OpeningTouchControls.MENU_ROW_HEIGHT if _touch else 40.0
		for button: Button in [%Toolbar.get_node("Back"), %Toolbar.get_node("Playback")]:
			button.custom_minimum_size.y = height
		var title: Label = %ToolbarTitle
		title.text = %Heading.text
		title.visible = true
		# Keep playback reachable on narrow screens. The plate can carry the title.
		if _page == &"credits" and %Toolbar.get_combined_minimum_size().x > column.size.x:
			title.hide()


## Crop in on the actual test bench and leave its lamp and scope exposed beside the panel.
## At phone widths the bench sits above the instrument. Very short windows scroll the form.
func _layout_workbench(column: VBoxContainer) -> void:
	var edge := clampf(size.x * 0.018, 10.0, 24.0)
	# Keep about 340 units inside the bezel for the three tabs, switch labels
	# and their state. The painting yields space first in a small window.
	var usable := size.x - 2.0 * edge
	var width := usable if _portrait else minf(usable, clampf(size.x * 0.49, 376.0, 520.0))
	var wanted := clampf(size.y * 0.59, 460.0, 610.0) if _portrait else 560.0
	var height := minf(size.y - 2.0 * edge, wanted)
	var y := size.y - height - edge if _portrait else (size.y - height) * 0.5
	_instrument = Rect2(size.x - width - edge, y, width, height)
	var inset := 8.0 if _compact else 16.0
	var top := 23.0 if _compact else 32.0
	column.position = _instrument.position + Vector2(inset, top)
	column.size = _instrument.size - Vector2(inset * 2.0, top + inset)
	_art_rect = Rect2(Vector2.ZERO, size)
	if _portrait:
		_art_rect.size.y = minf(size.y, _instrument.position.y + 65.0)
	var ratio := _art_rect.size.aspect()
	var crop_w := minf(1100.0, ratio * 850.0)
	if _portrait:
		crop_w = minf(800.0, ratio * 850.0)
	var crop_h := crop_w / ratio
	# Reframe the narrow landscape shot so the lamp stays behind the chair.
	var crop_left := maxf(0.0, 430.0 - crop_w * 0.5)
	if not _portrait:
		crop_left += 95.0 * (1.0 - smoothstep(1.15, 1.55, ratio))
	_source = Rect2(crop_left, clampf(459.0 - crop_h * 0.5, 0.0, workbench_art.get_height() - crop_h), crop_w, crop_h)
	if _page == &"settings" and not _portrait and _instrument.position.x >= size.x * 0.42:
		_layout_workbench_characters()


## Recess the setup controls behind a chamfered steel rim, cut from the same blue steel
## and cold glass as the oscilloscope on the painted bench. Screws stay outside focus targets.
## Colours come from the Console palette in dock_console.tres.
func _draw_instrument() -> void:
	var rim := get_theme_color("rim", "Console")
	var edge := _instrument
	var p := edge.position
	var q := edge.end
	var bevel := 10.0
	var corners := PackedVector2Array([p + Vector2(bevel, 0), Vector2(q.x - bevel, p.y), Vector2(q.x, p.y + bevel), q - Vector2(0, bevel), q - Vector2(bevel, 0), Vector2(p.x + bevel, q.y), Vector2(p.x, q.y - bevel), p + Vector2(0, bevel)])
	draw_colored_polygon(corners, get_theme_color("face", "Console"))
	# Sample the unlettered, scuffed wall under the centre strip light. Low contrast
	# keeps the metal visible at the bezel without introducing noise behind text.
	var uv := PackedVector2Array()
	for corner in corners:
		var paint_px := Vector2(570, 235) + (corner - p) / edge.size * Vector2(493, 278)
		uv.append(paint_px / workbench_art.get_size())
	draw_polygon(corners, PackedColorArray([Color(0.58, 0.66, 0.72, 0.24)]), uv, workbench_art)
	corners.append(corners[0])
	draw_polyline(corners, rim, 1.4, true)
	var line_y := p.y + (18.0 if _compact else 29.0)
	draw_line(Vector2(p.x + bevel, line_y), Vector2(q.x - bevel, line_y), get_theme_color("groove", "Console"), 1)
	var light := Rect2(p.x + 14.0, p.y + (7.0 if _compact else 11.0), 15, 3)
	draw_rect(light, get_theme_color("amber", "Console"))
	# The nameplate matches the section labels (InstrumentLabel); short desktop windows use the
	# 18-unit compact header band, which fits 11 px.
	var plate_px := 11 if _compact else get_theme_font_size("font_size", "InstrumentLabel")
	draw_string(get_theme_font("font", "InstrumentLabel"), p + Vector2(37, 13 if _compact else 19), "WOLF//OVERRIDE" if %ToolbarTitle.visible else %ToolbarTitle.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, plate_px, get_theme_color("secondary", "Console"))
	for x: float in [p.x + 8.0, q.x - 8.0]:
		for y: float in [p.y + 8.0, q.y - 8.0]:
			draw_circle(Vector2(x, y), 2.1, rim, true, -1, true)
			draw_line(Vector2(x - 0.9, y + 0.9), Vector2(x + 0.9, y - 0.9), get_theme_color("ink", "Console"), 0.8, true)


## Paint the original pixels, then tint just the text zones. A single source image
## keeps filtering, credits and character proportions consistent across all four screens.
func _draw() -> void:
	var ink := get_theme_color("ink", "Console")
	if _page in [&"pause", &"confirm"]:
		_shade(Rect2(Vector2.ZERO, size), Color(ink, 0.94), Color(ink, 0.48), not _portrait)
		return
	draw_rect(Rect2(Vector2.ZERO, size), ink)
	if _page in [&"settings", &"credits"]:
		draw_texture_rect_region(workbench_art, _art_rect, _source)
		draw_rect(_art_rect, Color(ink, 0.10))
		if workbench_wolf_rect.has_area():
			draw_texture_rect(engineer_art, _workbench_engineer_rect, false)
			draw_texture_rect(resting_wolf_art, workbench_wolf_rect, false)
		_draw_instrument()
		return
	draw_texture_rect_region(key_art, _art_rect, _source)
	var clear := Color(ink, 0.0)
	if _compact and size.x < 750.0:
		draw_rect(_art_rect, Color(ink, 0.85))
	elif _portrait:
		if %CoverSpace.visible:
			_shade(Rect2(0, _art_rect.position.y, size.x, _art_rect.size.y * 0.42), Color(ink, 0.96), clear)
		var fade := _art_rect.size.y * 0.30
		_shade(Rect2(0, _art_rect.end.y - fade, size.x, fade), clear, ink)
	else:
		if not %Menu.vertical:
			_shade(Rect2(0, size.y - 165, size.x, 165), clear, ink)
		# Keep the wet floor highlights out of the credit line beneath the buttons.
		var fade_end := size.x * 0.60
		_shade(Rect2(size.x * 0.42, 0.0, fade_end - size.x * 0.42, size.y), clear, Color(ink, 0.86), true)
		draw_rect(Rect2(fade_end, 0, size.x - fade_end, size.y), Color(ink, 0.86))


## Place both characters on the painted workshop floor. Dimensions are console units.
func _layout_workbench_characters() -> void:
	var width := _instrument.position.x
	var floor_y := size.y * lerpf(0.85, 0.90, smoothstep(1.15, 1.55, size.aspect()))
	# The bench lip is at y=505 in the workshop painting. The seated sprite's
	# wrists sit 55% of its height above the chair feet.
	var worktop_y := _art_rect.position.y + (505.0 - _source.position.y) * _art_rect.size.y / _source.size.y
	# Reserve 8% on each side of WOLF. Scale both subjects together and keep
	# the wrists on the bench when a narrow column brings the chair forward.
	var seated_height := RoomArt.ENGINEER_HEIGHT * 0.76
	var max_height := width * 0.84 * seated_height / RoomArt.WOLF_WIDTH
	var engineer_height := minf((floor_y - worktop_y) / 0.55, max_height)
	floor_y = worktop_y + engineer_height * 0.55
	var engineer_size := Vector2(engineer_height * engineer_art.get_size().aspect(), engineer_height)
	# The seated cutout including its chair is about three quarters of standing height.
	var actor_scale := engineer_height / seated_height
	var wolf_width := RoomArt.WOLF_WIDTH * actor_scale
	var wolf_size := Vector2(wolf_width, wolf_width / resting_wolf_art.get_size().aspect())
	_workbench_engineer_rect = Rect2(Vector2(width * 0.87, floor_y) - engineer_size * Vector2(0.80, 1.0), engineer_size)
	workbench_wolf_rect = Rect2(Vector2(width * 0.08, minf(size.y, floor_y + size.y * 0.08)) - wolf_size * Vector2(0.0, 1.0), wolf_size)


## Draw a single linear scrim in UI pixels with vertex colours, without a second art texture.
func _shade(area: Rect2, start: Color, end: Color, horizontal: bool = false) -> void:
	var corners := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	var colors := PackedColorArray([start, end if horizontal else start, end, start if horizontal else end])
	draw_polygon(corners, colors)
