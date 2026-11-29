extends Node2D
## Shared stage for the two rooms. Character blocking and drawing use the same feet origin.

## Original workshop composition in world pixels. Empty viewport space goes outside the set.
const STAGE_SIZE := Vector2(960, 540)
const LEAD_COLOR := Color("#e8ae6d")
const SHELL_COLOR := Color("#9caeb3")
const JOINT_COLOR := Color("#526168")

func _ready() -> void:
	get_viewport().size_changed.connect(_fit_room)
	_fit_room()

## Uniformly fit the whole set and center it after a resize without changing reach distances.
func _fit_room() -> void:
	var available := get_viewport_rect().size
	var fit := minf(available.x / STAGE_SIZE.x, available.y / STAGE_SIZE.y)
	scale = Vector2.ONE * fit
	position = (available - STAGE_SIZE * fit) * 0.5

## Draw WOLF in profile and return the shoulder socket in room pixels. Negative scale.x mirrors
## him. Pose weights run from zero to one except stride, a signed step in local pixels.
func draw_wolf(feet: Vector2, body_scale: Vector2, rest: float, offer: float, glance: float,
		stride: float, reach: float = 0.0, awake: float = 1.0) -> Vector2:
	draw_set_transform(feet, 0, body_scale)
	var low := rest * 18.0
	var shoulder := Vector2(-21.0, -32.0 + low + offer * 3.0)
	var hip := Vector2(20, -30 + low)
	var nose_y := -13.0 + offer * 9.0
	var paw := Vector2(-24 - stride - reach * 28, -2 - reach * 30)
	var muzzle := shoulder + Vector2(-31 + glance * 50, nose_y - glance * 6)
	var crown := shoulder + Vector2(-16 + glance * 26, nose_y - 6)
	var ear := crown + Vector2(4 + rest * 6, -13 + rest * 7)

	# Distant legs and tail are darker so the working forepaw reads at the switch.
	draw_line(shoulder + Vector2(6, 4), Vector2(-17 + stride, -2), JOINT_COLOR, 5, true)
	draw_line(hip, Vector2(23 - stride, -2), JOINT_COLOR, 5, true)
	var hock := Vector2(25 - rest * 6, -12 + rest * 7)
	draw_polyline(PackedVector2Array([hip, hock, Vector2(15 + stride, -2)]), SHELL_COLOR, 6, true)
	draw_polyline(PackedVector2Array([hip, hip + Vector2(13, 7), hip + Vector2(26 - rest * 8, 13 - rest * 9)]), JOINT_COLOR, 7, true)
	draw_colored_polygon(PackedVector2Array([shoulder + Vector2(-5, -5), hip + Vector2(-3, -9),
		hip + Vector2(9, -4), hip + Vector2(6, 9), shoulder + Vector2(7, 12), shoulder + Vector2(-5, 4)]), SHELL_COLOR)
	draw_line(shoulder + Vector2(4, -4), hip + Vector2(-1, -6), Color("#d0d7d4"), 2, true)
	draw_polyline(PackedVector2Array([shoulder, Vector2(-22 + stride * 0.4, -15 + rest * 9), paw]), SHELL_COLOR, 6, true)
	draw_line(paw, paw + Vector2(-6, 0), JOINT_COLOR, 5, true)

	# Turn the head about the shoulder so the exit glance leaves his feet planted.
	var snout_sign := 1.0 if glance < 0.66 else -1.0
	draw_colored_polygon(PackedVector2Array([shoulder + Vector2(6, 2), crown + Vector2(8, 0),
		ear, crown + Vector2(-5 * snout_sign, 0), muzzle, muzzle + Vector2(2 * snout_sign, 5),
		shoulder + Vector2(-4, 4)]), SHELL_COLOR)
	draw_line(muzzle, muzzle + Vector2(3 * snout_sign, 1), JOINT_COLOR, 3, true)
	draw_circle(crown + Vector2(-2 * snout_sign, 3), 1.7, JOINT_COLOR.lerp(Color("#aff2e1"), awake))
	draw_circle(shoulder, 5.5, JOINT_COLOR)
	draw_set_transform(Vector2.ZERO)
	return feet + shoulder * body_scale

## Paint a slack lead and its collar-end connector in room pixels. The route passes through
## the lowest point first, so pulling away from the bay visibly carries the free end along.
func draw_lead(plug: Vector2, low: Vector2, end: Vector2, width: float) -> void:
	draw_polyline(PackedVector2Array([plug, low, end]), LEAD_COLOR, width, true)
	draw_circle(plug, width * 1.4, Color("#ffe2b1"))
