extends Control
## The loading and title scenes share one corridor crop, wordmark and action area.
## Layout rectangles use viewport UI pixels and keep the art outside the display insets.

@export var painting: Texture2D

## The two actors fit inside this window of the 1672 × 941 source painting.
const PORTRAIT_CROP := Rect2(72, 0, 697, 941)

var actions := Rect2()
var horizontal_actions := false
var _photo := Rect2()
var _source := Rect2()
var _portrait := false
@onready var _wordmark: TextureRect = $Wordmark


## Set the image and control bounds for this window. Only touch layouts have a bottom action row.
func fit(touch: bool) -> void:
	size = get_viewport_rect().size
	var safe := OpeningTouchControls.safe_rect(get_viewport())
	_portrait = size.x <= size.y
	horizontal_actions = touch and not _portrait and size.aspect() >= 1.7
	var pad := clampf(safe.size.x * 0.045, 16.0, 72.0)
	var art_size := painting.get_size()
	if _portrait:
		# Squarer tablets need more of the lower half for the complete touch action list.
		var art_fraction := lerpf(0.62, 0.43, smoothstep(0.48, 0.88, size.aspect()))
		_photo = Rect2(0, 0, size.x, minf(size.x / PORTRAIT_CROP.size.aspect(), safe.size.y * art_fraction))
		_source = PORTRAIT_CROP
		_source.size.y = _source.size.x / _photo.size.aspect()
		_source.position.y = (art_size.y - _source.size.y) * 0.47
		var logo_width := minf(safe.size.x * 0.62, lerpf(450.0, 335.0, smoothstep(0.48, 0.88, size.aspect())))
		var logo_height := logo_width / _wordmark.texture.get_size().aspect()
		var logo_y := maxf(safe.position.y + pad, _photo.end.y - logo_height * 0.40)
		_wordmark.position = Vector2(safe.get_center().x - logo_width * 0.5, logo_y)
		_wordmark.size = Vector2(logo_width, logo_height)
		var top := logo_y + logo_height + 16.0
		var column_width := minf(safe.size.x - pad * 2.0, 520.0)
		actions = Rect2(safe.get_center().x - column_width * 0.5, top, column_width, safe.end.y - top - pad)
	else:
		# On broad screens the cover retains its full height; the quiet wall extends to the right.
		_photo = Rect2(0, 0, minf(size.x, size.y * art_size.aspect()), size.y)
		_source = Rect2(0, 0, art_size.y * _photo.size.aspect(), art_size.y)
		var right_edge := safe.end.x - pad
		var column_width := minf(safe.size.x * 0.41, 480.0)
		var left := right_edge - column_width
		var logo_width := minf(column_width * 0.84, 390.0)
		var logo_height := logo_width / _wordmark.texture.get_size().aspect()
		var logo_y := safe.position.y + safe.size.y * (0.25 if horizontal_actions else 0.13)
		if horizontal_actions:
			var top := safe.end.y - maxf(93.0, safe.size.y * 0.24)
			actions = Rect2(safe.position.x + pad, top, safe.size.x - pad * 2.0, safe.end.y - top - 12.0)
		else:
			var top := logo_y + logo_height + minf(size.y * 0.048, 36.0)
			actions = Rect2(left, top, column_width, safe.end.y - top - 12.0)
		_wordmark.position = Vector2(right_edge - logo_width if horizontal_actions else left, logo_y)
		_wordmark.size = Vector2(logo_width, logo_height)
	queue_redraw()


## Paint the corridor and fade its edge into the console palette beneath the controls.
func _draw() -> void:
	var ink := get_theme_color(&"ink", &"Console")
	draw_rect(Rect2(Vector2.ZERO, size), ink)
	if not _photo.has_area():
		return
	draw_texture_rect_region(painting, _photo, _source)
	var clear := Color(ink, 0.0)
	if _portrait:
		var shade_top := _photo.end.y - _photo.size.y * 0.22
		shade(self, Rect2(0, shade_top, size.x, _photo.end.y - shade_top), clear, ink)
	else:
		var shade_left := minf(size.x * 0.45, _photo.end.x * 0.77)
		var end_color := ink if _photo.end.x < size.x else Color(ink, 0.30)
		shade(self, Rect2(shade_left, 0, _photo.end.x - shade_left, size.y), clear, end_color, true)
		if horizontal_actions:
			shade(self, Rect2(0, size.y * 0.64, size.x, size.y * 0.36), clear, ink)


## Draw a single linear scrim in canvas-local UI pixels without an extra art texture.
static func shade(canvas: CanvasItem, area: Rect2, start: Color, end: Color, horizontal: bool = false) -> void:
	var corners := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	var colors := PackedColorArray([start, end if horizontal else start, end, start if horizontal else end])
	canvas.draw_polygon(corners, colors)
