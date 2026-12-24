extends Control
## Lay out the scrollable game menus around their artwork and safe controls.
## Front-end pages share the opening painting. In-game menus keep the room visible.

@export var bay_art: Texture2D
@export var workbench_art: Texture2D
const CorridorCover := preload("res://ui/corridor_cover.gd")
const RoomArt := preload("res://scenes/greybox_room.gd")
## Inset between the glass edge and controls, in console units.
const SURFACE_INSET := 16.0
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
@onready var _title_footer: HBoxContainer = %TitleFooter


## Rebuild both the artwork crop and the control layout on a display mode or window resize.
func _ready() -> void:
	var version: Label = _title_footer.get_node("BuildVersion")
	version.visible = OS.is_debug_build()
	version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	get_viewport().size_changed.connect(_layout)
	visibility_changed.connect(_sync_cover)
	%Scroll.get_child(0).minimum_size_changed.connect(queue_redraw)
	_layout()


## Room thumbnails reuse the paintings already resident for the opening.
func checkpoint_art(bay: bool) -> Texture2D:
	return bay_art if bay else workbench_art


## Give the title its cover composition. Other pages reserve room for immediate interaction.
func present_page(page: StringName, touch: bool) -> void:
	_touch = touch
	_page = page
	_sync_cover()
	_layout()


## The cover is a sibling so it can fill the viewport independently of menu scale.
## Direct Continue hides the console without visiting another page.
func _sync_cover() -> void:
	%CorridorCover.visible = is_visible_in_tree() and _uses_cover()


## Save-only screens have no live room and can share the quiet side of the title painting.
func _save_page() -> bool:
	return _page in [&"slots", &"slot", &"delete"]


## Settings use the workbench. Pause and Return to Title keep the frozen room behind the glass.
func _uses_cover() -> bool:
	return _page in [&"title", &"credits"] or _save_page()


## Fit in logical UI pixels. A physical 16 px body-text floor allows a short window
## to scroll while preserving the same focus order at every display size.
func _layout() -> void:
	var view := get_viewport_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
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
	var workbench := _page == &"settings"
	var slots := _save_page()
	stack.alignment = BoxContainer.ALIGNMENT_BEGIN
	var heading: Label = %Heading
	%Toolbar.visible = workbench or _page in [&"slots", &"slot", &"credits"]
	%Tabs.visible = workbench

	_compact = size.y < 390.0
	var shallow := _compact and size.x < 750.0
	heading.visible = _page != &"title" and not %Toolbar.visible
	var title := _page == &"title"
	_title_footer.visible = title
	%Menu.size_flags_vertical = Control.SIZE_EXPAND_FILL if title else Control.SIZE_FILL
	%Menu.add_theme_constant_override("separation", 3 if title else 7)
	stack.add_theme_constant_override("separation", 6 if _compact else 10)
	heading.add_theme_font_size_override("font_size", 25 if shallow else 34)
	workbench_wolf_rect = Rect2()
	_workbench_engineer_rect = Rect2()
	_instrument = Rect2()
	if _uses_cover():
		var cover := %CorridorCover as CorridorCover
		cover.fit(not title)
		var separation := 4 if shallow else 8
		stack.add_theme_constant_override("separation", separation if slots else 5)
		var bounds := get_global_transform().affine_inverse() * cover.actions
		if title:
			var safe := get_global_transform().affine_inverse() * OpeningTouchControls.safe_rect(get_viewport())
			var edge := clampf(safe.size.x * 0.03, 12.0, 36.0)
			var height := _title_footer.get_combined_minimum_size().y
			_title_footer.position = Vector2(safe.position.x + edge, safe.end.y - 12.0 - height)
			_title_footer.size = Vector2(safe.size.x - 2.0 * edge, height)
			# Focus can scroll the menu without moving or covering the legal line.
			bounds.size.y = maxf(0.0, minf(bounds.end.y, _title_footer.position.y - 2.0) - bounds.position.y)
		if slots:
			if shallow:
				# Keep both confirmation actions and their warning in view at the desktop minimum.
				var top := 32.0 if %FpsCounter.visible else 8.0
				bounds = Rect2(pad, top, size.x - 2.0 * pad, size.y - top - 8.0)
			_place_instrument(column, bounds)
		else:
			column.position = bounds.position
			column.size = bounds.size
	elif workbench:
		_layout_workbench(column)
	else:
		# Pause uses the left edge so the frozen room remains visible beside it.
		var full_width := _portrait or shallow
		var width := size.x - 2.0 * pad if full_width else minf(500.0, size.x * 0.60)
		var edge := 8.0 if _compact else 20.0
		var top := 32.0 if full_width and %FpsCounter.visible else edge
		_place_instrument(column, Rect2(pad, top, width, size.y - top - edge))
	_keep_menu_reachable(column)
	queue_redraw()


## Keep the whole console surface inside the device safe area, then inset its interactive column.
func _place_instrument(column: VBoxContainer, bounds: Rect2) -> void:
	var safe := get_global_transform().affine_inverse() * OpeningTouchControls.safe_rect(get_viewport())
	_instrument = bounds.intersection(safe)
	var inset := 6.0 if _compact else SURFACE_INSET
	column.position = _instrument.position + Vector2.ONE * inset
	column.size = (_instrument.size - Vector2.ONE * 2.0 * inset).max(Vector2.ZERO)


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
		%Toolbar.get_node("Back").custom_minimum_size.y = height
		var title: Label = %ToolbarTitle
		title.text = %Heading.text
		title.add_theme_font_size_override("font_size", 22 if _page == &"credits" else 28)
		title.visible = true


## Crop in on the actual test bench and leave its lamp and scope exposed beside the panel.
## At phone widths the bench sits above the instrument. Very short windows scroll the form.
func _layout_workbench(column: VBoxContainer) -> void:
	var edge := clampf(size.x * 0.018, 10.0, 24.0)
	# Keep about 340 units inside the bezel for the three tabs, switch labels
	# and their state. The painting yields space first in a small window.
	var usable := size.x - 2.0 * edge
	var width := usable if _portrait else minf(usable, clampf(size.x * 0.49, 376.0, 520.0))
	var wanted := 560.0
	if _portrait:
		wanted = clampf(size.y * 0.59, 460.0, 610.0)
	var height := minf(size.y - 2.0 * edge, wanted)
	var y := size.y - height - edge if _portrait else (size.y - height) * 0.5
	_place_instrument(column, Rect2(size.x - width - edge, y, width, height))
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
	if not _portrait and _instrument.position.x >= size.x * 0.42:
		_layout_workbench_characters()


## Draw the menu against its actual context, then put the same steel-framed surface under the controls.
func _draw() -> void:
	var ink := get_theme_color("ink", "Console")
	if _page in [&"pause", &"confirm"]:
		CorridorCover.shade(self, Rect2(Vector2.ZERO, size), Color(ink, 0.57), Color(ink, 0.26), not _portrait)
	elif _page == &"settings" and _art_rect.has_area():
		draw_rect(Rect2(Vector2.ZERO, size), ink)
		draw_texture_rect_region(workbench_art, _art_rect, _source)
		draw_rect(_art_rect, Color(ink, 0.14))
		if _workbench_engineer_rect.has_area():
			draw_texture_rect(engineer_art, _workbench_engineer_rect, false)
		if workbench_wolf_rect.has_area():
			draw_texture_rect(resting_wolf_art, workbench_wolf_rect, false)
	if _instrument.has_area():
		var surface := _instrument
		if _page != &"settings":
			# A short confirmation needs the same edge and padding as a long list.
			# Fit its glass to the contents without shrinking the scroll viewport.
			var scroll: ScrollContainer = %Scroll
			var height: float = scroll.get_child(0).get_combined_minimum_size().y
			var inset: float = %Column.position.y - surface.position.y
			surface.size.y = minf(surface.size.y, height + scroll.position.y + 2.0 * inset)
		draw_style_box(get_theme_stylebox("surface", "Console"), surface)


## Place the engineer on the painted bench and W.O.L.F on that same floor.
## Rects are console pixels. The lying sprite stays inside the art and stops
## before the boots, so the glass does not crop him and he does not cover the feet.
func _layout_workbench_characters() -> void:
	var width := _instrument.position.x
	var floor_y := size.y * lerpf(0.85, 0.90, smoothstep(1.15, 1.55, size.aspect()))
	# The bench lip is at y=505 in the workshop painting. The seated sprite's
	# wrists sit 55% of its height above the chair feet.
	var worktop_y := _art_rect.position.y + (505.0 - _source.position.y) * _art_rect.size.y / _source.size.y
	# Scale both subjects together and keep the wrists on the bench when a
	# narrow column brings the chair forward.
	var seated_height := RoomArt.ENGINEER_HEIGHT * 0.76
	var max_height := width * 0.84 * seated_height / RoomArt.WOLF_WIDTH
	var engineer_height := minf((floor_y - worktop_y) / 0.55, max_height)
	floor_y = worktop_y + engineer_height * 0.55
	var engineer_size := Vector2(engineer_height * engineer_art.get_size().aspect(), engineer_height)
	# The seated cutout including its chair is about three quarters of standing height.
	var actor_scale := engineer_height / seated_height
	var wolf_width := RoomArt.WOLF_WIDTH * actor_scale
	var wolf_aspect := resting_wolf_art.get_size().aspect()
	_workbench_engineer_rect = Rect2(Vector2(width * 0.87, floor_y) - engineer_size * Vector2(0.80, 1.0), engineer_size)
	# eng-seated-menu.png: the boots become the solid mass past 58% of the width.
	var margin := 12.0
	var boot_x := _workbench_engineer_rect.position.x + _workbench_engineer_rect.size.x * 0.56
	var fit_width := minf(wolf_width, maxf(0.0, minf(boot_x - 10.0, width - margin) - margin))
	var fit_height := fit_width / wolf_aspect
	# The cutout's paws sit just above its last row, so a short drop lands them on the floor.
	var baseline := minf(floor_y + fit_height * 0.06, size.y - margin)
	if baseline - fit_height < margin:
		fit_height = maxf(0.0, baseline - margin)
		fit_width = fit_height * wolf_aspect
	workbench_wolf_rect = Rect2(Vector2(margin, baseline - fit_height), Vector2(fit_width, fit_height))
