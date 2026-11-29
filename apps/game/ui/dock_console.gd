extends Control
## Frame the archived corridor painting around its subjects; the scrollable controls
## use the dark right wall in landscape and the lower edge of the cover in portrait.

const KEY_ART := preload("res://assets/title-corridor-key-art-provisional.png")
## The IGDB cover uses the 705 × 940 px area starting at x=118 in the 1672 px painting.
const COVER_CROP := Rect2(118, 0, 705, 940)
const INK := Color("#080f1b")
var _page: StringName
var _portrait := false
var _compact := false
var _art_rect := Rect2()
var _source := Rect2()


## Rebuild both the artwork crop and the control layout on a display mode or window resize.
func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()


## Give the title its cover composition. Other pages reserve room for immediate interaction.
func present_page(page: StringName) -> void:
	_page = page
	_layout()


## Fit in logical UI pixels. A physical 16 px body-text floor allows a short window
## to scroll while preserving the same focus order at every display size.
func _layout() -> void:
	var view := get_viewport_rect().size
	_portrait = view.x <= view.y
	var density := minf(view.x / 460.0, view.y / 620.0) if _portrait else minf(view.x / 960.0, view.y / 540.0)
	density = maxf(density, 0.8 * view.x / maxi(1, get_window().size.x))
	scale = Vector2.ONE * density
	size = view / density
	var pad := minf(60.0, size.x * 0.065)
	var scroll: ScrollContainer = %Scroll
	var heading: Label = %Heading
	var cover_title := _page == &"title"
	var poster := _portrait and cover_title and size.y >= 580.0
	_compact = size.x < 580.0 and size.y < 320.0
	%CoverSpace.visible = poster
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if poster else HORIZONTAL_ALIGNMENT_LEFT
	heading.theme_type_variation = &"CoverTitle" if cover_title else &"MenuHeading"
	var title_px := clampi(roundi(size.x * 0.146), 46, 69) if poster else 55
	heading.add_theme_font_size_override("font_size", title_px if cover_title else 37)
	var art_size := KEY_ART.get_size()
	if _compact:
		_art_rect = Rect2(Vector2.ZERO, size)
		scroll.position = Vector2(pad, 12.0)
		scroll.size = size - 2.0 * scroll.position
	elif _portrait:
		# Keep the full cover composition above the controls. Other menus get
		# a shorter crop of the same painting so their fields stay within reach.
		var art_height := minf(size.y * 0.80, size.x * 1.5) if poster else minf(size.y * 0.48, size.x * 1.14)
		_art_rect = Rect2(0.0, 0.0, size.x, art_height)
		var top := pad if poster else art_height * 0.86
		scroll.position = Vector2(pad, top)
		scroll.size = Vector2(size.x - 2.0 * pad, size.y - top - pad)
	else:
		# Limit ultrawide cropping to keep the engineer's head and WOLF's feet together.
		_art_rect = Rect2(0.0, 0.0, minf(size.x, size.y * 2.35), size.y)
		var right_column := minf(424.0, size.x * 0.43)
		scroll.position = Vector2(size.x - right_column - pad, 18.0)
		scroll.size = Vector2(right_column, size.y - 36.0)
	var ratio := _art_rect.size.aspect()
	var crop_size := Vector2(minf(art_size.x, art_size.y * ratio), minf(art_size.y, art_size.x / ratio))
	# The portrait cover's centre keeps both characters in view. The wide master
	# already reserves its right half for typography, so trim its left edge sparingly.
	var crop_x := COVER_CROP.get_center().x - crop_size.x * 0.5 if _portrait else (art_size.x - crop_size.x) * 0.09
	_source = Rect2(Vector2(clampf(crop_x, 0, art_size.x - crop_size.x), (art_size.y - crop_size.y) * 0.50), crop_size)
	queue_redraw()


## Paint the original pixels, then tint just the text zones. A single source image
## keeps filtering, credits and character proportions consistent across all four screens.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_texture_rect_region(KEY_ART, _art_rect, _source)
	var clear := Color(INK, 0.0)
	if _compact:
		draw_rect(_art_rect, Color(INK, 0.85))
	elif _portrait:
		if %CoverSpace.visible:
			_shade(Rect2(0, 0, size.x, _art_rect.size.y * 0.42), Color(INK, 0.96), clear)
		var fade := _art_rect.size.y * 0.30
		_shade(Rect2(0, _art_rect.end.y - fade, size.x, fade), clear, INK)
	else:
		_shade(Rect2(size.x * 0.42, 0.0, size.x * 0.58, size.y), clear, Color(INK, 0.94), true)


## Draw a single linear scrim in UI pixels with vertex colours, without a second art texture.
func _shade(area: Rect2, start: Color, end: Color, horizontal: bool = false) -> void:
	var corners := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	var colors := PackedColorArray([start, end if horizontal else start, end, start if horizontal else end])
	draw_polygon(corners, colors)
