extends Control
## Frame the menu controls beside a front-end illustration or over the frozen room.
## Layout rects are in console units unless the comment says otherwise.

const CorridorCover := preload("res://ui/corridor_cover.gd")
## Breathing room around the native controls, in console units.
const RAIL_INSET := 16.0
## Normalized vertical framing keeps the characters in the top crop on portrait displays.
const SETTINGS_FOCAL_Y := 0.50
const SETTINGS_TABLET_FOCAL_Y := 0.30
const SAVES_FOCAL_Y := 0.65

@export var settings_art: Texture2D
@export var saves_art: Texture2D
var _page: StringName
var _portrait := false
var _touch := false
var _compact := false
var _rail := Rect2()
## The illustration's destination and normalized source crop. Empty on a text-only layout.
var illustration_rect := Rect2()
var illustration_crop := Rect2()
@onready var _title_footer: HBoxContainer = %TitleFooter


## Rebuild the art crop and reachability on a display change.
func _ready() -> void:
	var version: Label = _title_footer.get_node("BuildVersion")
	version.visible = OS.is_debug_build()
	version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	get_viewport().size_changed.connect(_layout)
	visibility_changed.connect(_sync_cover)
	_layout()


## Fit a different menu around its own art and input mode.
func present_page(page: StringName, touch: bool) -> void:
	_touch = touch
	_page = page
	_sync_cover()
	_layout()


## The sibling cover must disappear when Continue enters the room directly.
func _sync_cover() -> void:
	%CorridorCover.visible = is_visible_in_tree() and _page in [&"title", &"credits"]


## Keep text and targets readable in a tiny window, with scrolling for longer pages.
func _layout() -> void:
	var view := get_viewport_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	_portrait = view.x <= view.y
	# Squarer tablets can afford taller controls even when their width is modest.
	var landscape_width := clampf(540.0 * view.aspect(), 760.0, 960.0)
	var density := minf(view.x / 460.0, view.y / 620.0) if _portrait else minf(view.x / landscape_width, view.y / 540.0)
	density = maxf(density, 0.8 * view.x / maxi(1, get_window().size.x))
	scale = Vector2.ONE * density
	size = view / density
	var safe := get_global_transform().affine_inverse() * OpeningTouchControls.safe_rect(get_viewport())
	var column: VBoxContainer = %Column
	var stack := %Scroll.get_child(0) as VBoxContainer
	var title := _page == &"title"
	var credits := _page == &"credits"
	var settings := _page == &"settings"
	var saves := _page in [&"slots", &"slot", &"delete"]
	var heading: Label = %Heading
	_compact = size.y < 390.0
	var shallow := _compact and size.x < 750.0
	%Toolbar.visible = settings or _page in [&"slots", &"slot", &"credits"]
	%Tabs.visible = settings
	heading.visible = not title and not %Toolbar.visible
	_title_footer.visible = title
	%Menu.size_flags_vertical = Control.SIZE_EXPAND_FILL if title else Control.SIZE_FILL
	%Menu.add_theme_constant_override("separation", 3 if title or shallow else 7)
	stack.alignment = BoxContainer.ALIGNMENT_BEGIN
	stack.add_theme_constant_override("separation", 6 if shallow else 10)
	heading.add_theme_font_size_override("font_size", 25 if shallow else 40)
	illustration_rect = Rect2()
	illustration_crop = Rect2()
	_rail = Rect2()
	if title or credits:
		var cover := %CorridorCover as CorridorCover
		cover.fit(credits)
		stack.add_theme_constant_override("separation", 5)
		var bounds := get_global_transform().affine_inverse() * cover.actions
		if title:
			var edge := clampf(safe.size.x * 0.03, 12.0, 36.0)
			var height := _title_footer.get_combined_minimum_size().y
			_title_footer.position = Vector2(safe.position.x + edge, safe.end.y - 12.0 - height)
			_title_footer.size = Vector2(safe.size.x - 2.0 * edge, height)
			# Focus can scroll the menu without moving or covering the legal line.
			bounds.size.y = maxf(0.0, minf(bounds.end.y, _title_footer.position.y - 2.0) - bounds.position.y)
		column.position = bounds.position
		column.size = bounds.size
	elif settings or saves:
		_layout_gallery(column, safe, shallow, settings)
	else:
		# Leave the companion and room visible on the far side of Pause.
		var full_width := _portrait or shallow
		var width := safe.size.x if full_width else minf(525.0, safe.size.x * 0.60)
		var top := 32.0 if full_width and %FpsCounter.visible else 12.0
		_place_rail(column, Rect2(safe.position + Vector2(0.0, top), Vector2(width, safe.size.y - top - 8.0)))
	if %Toolbar.visible:
		var row_height := OpeningTouchControls.MENU_ROW_HEIGHT if _touch else 40.0
		%Toolbar/Back.custom_minimum_size.y = row_height
		var toolbar_title: Label = %ToolbarTitle
		toolbar_title.text = heading.text
		toolbar_title.add_theme_font_size_override("font_size", 22 if credits else (26 if shallow else 34))
	queue_redraw()


## Fit the square menu art at the left edge, or above the controls in portrait.
## At the desktop minimum, let the warning and both confirmation actions use the full screen.
func _layout_gallery(column: VBoxContainer, safe: Rect2, shallow: bool, settings: bool) -> void:
	if shallow:
		var top := 32.0 if %FpsCounter.visible else 8.0
		_place_rail(column, Rect2(safe.position + Vector2(0.0, top), safe.size - Vector2(0.0, top + 8.0)))
		return
	var bounds := safe.grow(-12.0)
	var portrait_tablet := smoothstep(0.48, 0.72, size.aspect()) if _portrait else 0.0
	if _portrait:
		# Narrow phones need more height for both faces. Tablets keep the first settings closer.
		var art_fraction := lerpf(0.36, 0.31, portrait_tablet)
		var art_height := minf(safe.size.y * art_fraction, size.x * 0.82)
		illustration_rect = Rect2(Vector2.ZERO, Vector2(size.x, safe.position.y + art_height))
		bounds.position.y = illustration_rect.end.y + 8.0
		bounds.size.y = maxf(0.0, safe.end.y - 12.0 - bounds.position.y)
	else:
		# Preserve enough width for the largest settings label and its value.
		var art_width := maxf(0.0, minf(size.x * 0.49, bounds.end.x - 366.0))
		illustration_rect = Rect2(Vector2.ZERO, Vector2(art_width, size.y))
		var left := maxf(bounds.position.x, art_width + 12.0)
		bounds.size.x = minf(600.0, bounds.end.x - left)
		bounds.position.x = left
	if illustration_rect.has_area():
		var ratio := illustration_rect.size.aspect()
		var span := Vector2(minf(ratio, 1.0), minf(1.0 / ratio, 1.0))
		var focal_y := lerpf(SETTINGS_FOCAL_Y, SETTINGS_TABLET_FOCAL_Y, portrait_tablet) if settings else SAVES_FOCAL_Y
		var center := Vector2(0.5, focal_y)
		var origin := (center - span * 0.5).clamp(Vector2.ZERO, Vector2.ONE - span)
		illustration_crop = Rect2(origin, span)
	_place_rail(column, bounds)


## Inset controls without changing where the illustration ends and the navigation rail begins.
func _place_rail(column: VBoxContainer, bounds: Rect2) -> void:
	_rail = bounds
	var inset := 6.0 if _compact else RAIL_INSET
	column.position = bounds.position + Vector2.ONE * inset
	column.size = (bounds.size - Vector2.ONE * 2.0 * inset).max(Vector2.ZERO)


## A painted gallery eases into the ink behind the controls. Pause uses the live room as its art.
func _draw() -> void:
	var ink := get_theme_color("ink", "Console")
	if _page in [&"pause", &"confirm"]:
		var edge := minf(_rail.end.x, size.x)
		var dark := Color(ink, 0.93)
		draw_rect(Rect2(0.0, 0.0, edge, size.y), dark)
		if edge < size.x:
			CorridorCover.shade(self, Rect2(edge, 0.0, size.x - edge, size.y), dark, Color(ink, 0.25), true)
	elif _page in [&"settings", &"slots", &"slot", &"delete"]:
		draw_rect(Rect2(Vector2.ZERO, size), ink)
		if not illustration_rect.has_area():
			return
		var art := settings_art if _page == &"settings" else saves_art
		var source := Rect2(illustration_crop.position * art.get_size(), illustration_crop.size * art.get_size())
		draw_texture_rect_region(art, illustration_rect, source)
		var fade := illustration_rect.size * 0.16
		var blend := Rect2(0.0, illustration_rect.end.y - fade.y, illustration_rect.size.x, fade.y) if _portrait else Rect2(illustration_rect.end.x - fade.x, 0.0, fade.x, illustration_rect.size.y)
		CorridorCover.shade(self, blend, Color(ink, 0.0), ink, not _portrait)
