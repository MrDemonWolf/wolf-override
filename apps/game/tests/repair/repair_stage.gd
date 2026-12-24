extends Node2D
## Paint the repair in 960 × 540 stage units. The boot, paw and grip positions in the
## source drawings are registration marks, so neither the case nor the reader is baked into an actor.

const BAY := preload("res://tests/repair/art/bay.png")
const KNEEL := preload("res://tests/repair/art/nate_repair.png")
const RISE := preload("res://tests/repair/art/nate_step.png")
const WOLF := preload("res://tests/repair/art/wolf_repair.png")
const TOOLS := preload("res://tests/repair/art/tools.png")
const THEME := preload("res://ui/dock_console.tres")
const FALLOFF := preload("res://assets/lighting/lamp_pool.tres")

## Contact points in world pixels on the walkway. The case sits on its near edge.
const FLOOR_Y := 395.0
const BOOT_X := 210.0
const PAW_X := 566.0
const KIT := Vector2(337, 407)
## Source pixels to stage pixels. A reclining wolf reaches about half Nate's standing height.
const KNEEL_SCALE := 0.36
const STAND_SCALE := 0.57
const WOLF_SCALE := 0.525
const TOOL_SCALE := 0.215
const READER_SCALE := 0.15
## The rear boot stays put as Nate brings his front boot back. The gap between
## their centers closes from 234 to 109 source pixels in the last two drawings.
const STEP := (234.0 - 109.0) * STAND_SCALE

## Full sheet coordinates of the front sole and the scanner grip in Nate's four kneeling poses.
enum Nate { REST, REACH, EXAMINE, LOWER, CROUCH, RISE_UP, STAND, LIFT, STRIDE, SETTLE }
const SOLES: Array[Vector2] = [Vector2(275, 575), Vector2(862, 575), Vector2(268, 1220), Vector2(877, 1220),
	Vector2(214, 571), Vector2(624, 571), Vector2(1050, 571),
	Vector2(223, 1218), Vector2(702, 1218), Vector2(1049, 1223)]
const GRIP: Array[Vector2] = [Vector2.ZERO, Vector2(1141, 518), Vector2(589, 886), Vector2(1100, 866)]
## Each row has aligned forepaws but different padding above the ears.
enum Wolf { WATCH, FLINCH, WAIT, LOOK, LOWER, PUSH }
const WOLF_ROWS := [0, 320, 620, 941]
const PAW_ROWS := [306, 585, 864]
## Source rectangles include a few clear pixels for filtering at phone resolutions.
const CLOSED := Rect2(101, 89, 557, 220)
const OPEN := Rect2(102, 437, 560, 515)
const PROBE := Rect2(868, 156, 526, 106)
const READER := Rect2(868, 760, 506, 142)
## In the push drawing the nose is 50 px left of the supporting paw and 42 px above it.
## Touch the top edge of the right bumper so the base rests on the deck.
const CONTACT := Vector2(PAW_X, FLOOR_Y) - Vector2(50, 42) * WOLF_SCALE
const READER_START := CONTACT - Vector2(450, 21) * READER_SCALE

var nate := Nate.REST
var wolf := Wolf.WAIT
var kit_open := false
var holding := false
var available := true
var slide := 0.0
var _backdrop: Rect2


## Expand only the backdrop at wide and tablet aspect ratios. Keep touch and art in one space.
func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	get_viewport().size_changed.connect(_fit)
	_fit()


## The painted deck starts 71% down the image. Register the feet just below it even
## when a tablet needs more of the painting above and below the standard frame.
func _fit() -> void:
	var view := get_viewport_rect().size
	var size := BAY.get_size() * maxf(view.x / BAY.get_width(), view.y / BAY.get_height())
	position = (view - Vector2(960, 540)) * 0.5
	position.y += (size.y - 540.0) * (FLOOR_Y / 540.0 - 0.5)
	_backdrop = Rect2((view - size) * 0.5 - position, size)
	queue_redraw()


## The drawing and the direct tap share this rectangle, measured from the case's feet.
func kit_bounds() -> Rect2:
	var anchor := Vector2(281, 510) if kit_open else Vector2(279, 214)
	var region := OPEN if kit_open else CLOSED
	return Rect2(KIT - anchor * TOOL_SCALE, region.size * TOOL_SCALE)


## Draw only discrete painted poses and true prop translations. A still pose needs no redraw.
func _draw() -> void:
	draw_texture_rect(BAY, _backdrop, false)
	var boot := Vector2(BOOT_X - STEP if nate == Nate.SETTLE else BOOT_X, FLOOR_Y)
	var reader := READER_START - Vector2(slide, 0)
	_shadow(boot + Vector2(-30, 0), 66.0)
	if nate == Nate.STRIDE:
		_shadow(boot - Vector2(133, 0), 31.0)
	_shadow(Vector2(PAW_X + 163, FLOOR_Y), 191.0)
	_shadow(KIT, 67.0)
	_shadow(reader + Vector2(38, 20), 41.0)
	_draw_wolf()
	var kit := kit_bounds()
	draw_texture_rect_region(TOOLS, kit, OPEN if kit_open else CLOSED)
	_draw_nate(boot)
	if kit_open:
		_draw_probe(boot, kit)
	_draw_reader(reader)
	if available:
		# Light both outside corners to match the rim of the hand control.
		var amber := THEME.get_color("amber", "Console")
		for side: float in [-1.0, 1.0]:
			var corner := KIT + Vector2(side * 61, 1)
			var light := PackedVector2Array([corner - Vector2(0, 19), corner - Vector2(0, 6),
				corner - Vector2(side * 6, 0), corner - Vector2(side * 24, 0)])
			draw_polyline(light, Color(amber, 0.25), 8.0, true)
			draw_polyline(light, amber, 3.0, true)


## The dormant trace lights up at the nudge. Leave it on for inspection.
func _draw_reader(top: Vector2) -> void:
	draw_texture_rect_region(TOOLS, Rect2(top, READER.size * READER_SCALE), READER)
	if wolf != Wolf.PUSH and slide <= 0.0:
		return
	var cyan := THEME.get_color("signal", "Console")
	var center := top + Vector2(38, 9)
	draw_texture_rect(FALLOFF, Rect2(center - Vector2(61, 24), Vector2(122, 48)), false, Color(cyan, 0.62))
	var pulse := PackedVector2Array([Vector2(-23, 0), Vector2(-11, 0), Vector2(-6, -3),
		Vector2(0, 3), Vector2(6, -4), Vector2(12, 0), Vector2(23, 0)])
	draw_polyline(Transform2D(0.0, center) * pulse, cyan, 2.0, true)


## Soft contact shadow on the steel, centered below a prop or a planted foot.
func _shadow(center: Vector2, width: float) -> void:
	var radius := Vector2(width * 1.4, 10)
	draw_texture_rect(FALLOFF, Rect2(center - radius, radius * 2), false, Color.BLACK)


## Keep the weight on the same front paw through every ear and head change.
func _draw_wolf() -> void:
	var row := int(wolf) / 2
	var src := Rect2((int(wolf) % 2) * 836, WOLF_ROWS[row], 836, WOLF_ROWS[row + 1] - WOLF_ROWS[row])
	var origin := Vector2(PAW_X, FLOOR_Y) - Vector2(97, PAW_ROWS[row] - WOLF_ROWS[row]) * WOLF_SCALE
	draw_texture_rect_region(WOLF, Rect2(origin, src.size * WOLF_SCALE), src)


## Use the measured sole instead of the frame center when Nate straightens up.
func _draw_nate(boot: Vector2) -> void:
	var kneeling := nate < Nate.CROUCH
	var sheet := KNEEL if kneeling else RISE
	var columns := 2 if kneeling else 3
	var cell := int(nate) if kneeling else int(nate) - Nate.CROUCH
	var size := sheet.get_size() / Vector2(columns, 2)
	var origin := Vector2(cell % columns, cell / columns) * size
	var factor := KNEEL_SCALE if kneeling else STAND_SCALE
	var top := boot - (SOLES[nate] - origin) * factor
	draw_texture_rect_region(sheet, Rect2(top, size * factor), Rect2(origin, size))


## Match the scanner's fin to the notch in the insert, or its handle to Nate's fingers.
func _draw_probe(boot: Vector2, kit: Rect2) -> void:
	var factor := TOOL_SCALE * Vector2(0.74, 0.8)
	var top := kit.position + Vector2(86, 310) * TOOL_SCALE
	if holding:
		var grip := boot + (GRIP[nate] - SOLES[nate]) * KNEEL_SCALE
		top = grip - Vector2(108, 55) * factor
	draw_texture_rect_region(TOOLS, Rect2(top, PROBE.size * factor), PROBE)
	if nate == Nate.EXAMINE:
		# Aim just short of the muzzle. The gap opens when he pulls away.
		var tip := top + Vector2(517, 55) * factor
		var end := Vector2(PAW_X + 5, tip.y)
		var cyan := THEME.get_color("signal", "Console")
		var near := Color(cyan, 0.48)
		var far := Color(cyan, 0.025)
		draw_polygon(PackedVector2Array([tip, end - Vector2(0, 12), end + Vector2(0, 12)]),
			PackedColorArray([near, far, far]))
		draw_circle(tip, 2.3, cyan, true, -1.0, true)
