extends Control
## One painting, wordmark and safe control column for loading, the title and Credits.
## All rectangles use viewport pixels except the crop, which uses source image pixels.

@export var painting: Texture2D

## The lamp, both faces and the wrist display in the 1672 × 941 painting.
const PORTRAIT_CROP := Rect2(36, 0, 926, 941)

var actions := Rect2()
var _photo := Rect2()
var _source := Rect2()
var _portrait := false
@onready var _wordmark: TextureRect = $Wordmark


## Share the exact same crop and logo through startup. Credits trade the logo for reading space.
func fit(reading: bool = false) -> void:
	size = get_viewport_rect().size
	var safe := OpeningTouchControls.safe_rect(get_viewport())
	_portrait = size.x <= size.y
	_wordmark.visible = not reading
	var pad := clampf(safe.size.x * 0.055, 16.0, 84.0)
	var art_size := painting.get_size()
	var logo_ratio := _wordmark.texture.get_size().aspect()
	if _portrait:
		# Leave more height for controls on a nearly square tablet than on a tall phone.
		var fraction := 0.33 if reading else lerpf(0.60, 0.40, smoothstep(0.48, 0.88, size.aspect()))
		_photo = Rect2(0, 0, size.x, minf(size.x / PORTRAIT_CROP.size.aspect(), safe.size.y * fraction))
		_source = PORTRAIT_CROP
		_source.size.y = _source.size.x / _photo.size.aspect()
		_source.position.y = (art_size.y - _source.size.y) * 0.39
		var logo_width := minf(safe.size.x * 0.62, 390.0)
		_wordmark.size = Vector2(logo_width, logo_width / logo_ratio)
		_wordmark.position = Vector2(safe.get_center().x - logo_width * 0.5, _photo.end.y - _wordmark.size.y * 0.25)
		var top := _photo.end.y if reading else _wordmark.get_rect().end.y + 18.0
		var width := minf(safe.size.x - 2.0 * pad, 560.0)
		actions = Rect2(safe.get_center().x - width * 0.5, top, width, safe.end.y - top - pad)
	else:
		# Anchor the light at the left edge. Extend the dark wall on ultrawide displays.
		_photo = Rect2(0, 0, minf(size.x, size.y * art_size.aspect()), size.y)
		_source = Rect2(0, 0, art_size.y * _photo.size.aspect(), art_size.y)
		var width := minf(safe.size.x * 0.35, safe.size.y * 0.60)
		if reading:
			width = minf(safe.size.x * 0.42, 560.0)
		var left := safe.end.x - width - pad
		_wordmark.size = Vector2(width, width / logo_ratio)
		_wordmark.position = Vector2(left, safe.position.y + safe.size.y * 0.08)
		var top := safe.position.y + 20.0 if reading else _wordmark.get_rect().end.y + safe.size.y * 0.045
		actions = Rect2(left, top, width, safe.end.y - top - 6.0)
	queue_redraw()


## Fade only the edge behind type. Leave the exchange of looks in the original light.
func _draw() -> void:
	var ink := get_theme_color(&"ink", &"Console")
	draw_rect(Rect2(Vector2.ZERO, size), ink)
	if not _photo.has_area():
		return
	draw_texture_rect_region(painting, _photo, _source)
	var clear := Color(ink, 0.0)
	if _portrait:
		var depth := _photo.size.y * 0.27
		shade(self, Rect2(0, _photo.end.y - depth, size.x, depth), clear, ink)
	else:
		var fade := 0.05 if not _wordmark.visible else 0.36
		var edge := minf(_photo.end.x, actions.position.x + actions.size.x * fade)
		var start := maxf(0.0, edge - _photo.size.x * 0.23)
		shade(self, Rect2(start, 0, edge - start, size.y), clear, ink, true)
		draw_rect(Rect2(edge, 0, size.x - edge, size.y), ink)


## Draw a single linear scrim in canvas-local UI pixels without an extra art texture.
static func shade(canvas: CanvasItem, area: Rect2, start: Color, end: Color, horizontal: bool = false) -> void:
	var corners := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	var colors := PackedColorArray([start, end if horizontal else start, end, start if horizontal else end])
	canvas.draw_polygon(corners, colors)
