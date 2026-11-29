extends Control
## The menu is the face of a charging cabinet. Its engraved socket panel sits beside
## the controls on a wide screen and above them on a tall one; controls can scroll.

# Colours come from the workshop's steel case, deep doorway and brass charging lead.
const FACE := Color("#233034")
const SHADOW := Color("#10191c")
const EDGE := Color("#637579")
const METAL := Color("#93a4a4")
const BRASS := Color("#dfb174")
const INK := Color("#35454a")
var plate_center := Vector2.ZERO
var plate_scale := 1.0


## Refit from the viewport's logical size whenever the window or display mode changes.
func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()


## Keep the form readable on portrait screens despite the 960-wide world reference.
## ScrollContainer handles short windows and keyboard focus on settings below the fold.
func _layout() -> void:
	var view := get_viewport_rect().size
	var tall := view.y > view.x
	var density := minf(view.x / 460.0, view.y / 620.0) if tall else minf(view.x / 960.0, view.y / 540.0)
	# At small physical sizes prefer scrolling over shrinking body type below 16 pixels.
	density = maxf(density, 0.8 * view.x / maxi(1, get_window().size.x))
	scale = Vector2.ONE * density
	size = view / density
	var pad := minf(64.0, size.x * 0.07)
	var scroll: ScrollContainer = %Scroll
	if size.x < 500.0 and size.y < 310.0:
		plate_scale = 0.0
		scroll.position = Vector2(pad, 12.0)
		scroll.size = size - scroll.position * 2.0
	elif tall:
		var split := minf(size.y * 0.36, 340.0)
		plate_center = Vector2(size.x * 0.5, split * 0.5)
		plate_scale = minf(split / 250.0, size.x / 350.0)
		scroll.position = Vector2(pad, split + 6.0)
		scroll.size = Vector2(size.x - pad * 2.0, size.y - split - pad)
	else:
		plate_center = Vector2(size.x * 0.75, size.y * 0.51)
		plate_scale = minf(size.y / 345.0, size.x / 640.0)
		scroll.position = Vector2(pad, 32.0)
		scroll.size = Vector2(minf(430.0, size.x * 0.48 - pad), size.y - 64.0)
	queue_redraw()


## Draw a recessed charging socket and the cable leaving its lower gland.
## The same stamped panel ties title, real scene loads and pause to the charging bay.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FACE)
	draw_rect(Rect2(0, 0, size.x, 8), SHADOW)
	draw_line(Vector2(0, size.y - 9), Vector2(size.x, size.y - 9), EDGE, 1)
	if plate_scale <= 0.0:
		return
	draw_set_transform(plate_center, 0, Vector2.ONE * plate_scale)
	var plate := Rect2(-104, -99, 208, 183)
	draw_rect(Rect2(plate.position + Vector2(3, 5), plate.size), SHADOW)
	draw_rect(plate, INK)
	draw_rect(plate, EDGE, false, 1)
	for x: float in [-95.0, 95.0]:
		for y: float in [-90.0, 75.0]:
			draw_circle(Vector2(x, y), 2.2, METAL, true, -1, true)
			draw_line(Vector2(x - 1, y + 1), Vector2(x + 1, y - 1), SHADOW, 1)
	draw_string(ThemeDB.fallback_font, Vector2(-80, -73), "DC  /  CHARGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#c7cfca"))
	for slot in range(5):
		draw_rect(Rect2(36 + slot * 9, -83, 4, 11), SHADOW)
	var socket := Vector2(0, -5)
	draw_circle(socket, 54, SHADOW, true, -1, true)
	draw_circle(socket, 48, EDGE, true, -1, true)
	draw_circle(socket, 42, SHADOW, true, -1, true)
	draw_arc(socket, 50.0, -2.5, -0.7, 42, BRASS, 3.2, true)
	var conduit := Curve2D.new()
	conduit.add_point(Vector2(0, 8), Vector2.ZERO, Vector2(0, 52))
	conduit.add_point(Vector2(55, 93), Vector2(-50, 0), Vector2(54, 0))
	conduit.add_point(Vector2(161, 122), Vector2(-50, -20), Vector2.ZERO)
	draw_polyline(conduit.get_baked_points(), SHADOW, 14, true)
	draw_polyline(conduit.get_baked_points(), BRASS.darkened(0.23), 6, true)
	draw_circle(socket, 31, METAL, true, -1, true)
	draw_circle(socket, 26, INK, true, -1, true)
	draw_rect(Rect2(-15, -15, 30, 59), EDGE)
	draw_rect(Rect2(-10, -15, 3, 56), METAL)
	for y in range(20, 54, 6):
		draw_rect(Rect2(-14, y, 28, 3), SHADOW)
	draw_set_transform(Vector2.ZERO)
