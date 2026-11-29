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

## Shoulder joint in local pixels. Both the player's reach and cable use this joint, including
## the forward weight shift as he spreads his stance to offer his shoulder.
func wolf_socket(rest: float, offer: float, guarded: float = 0.0) -> Vector2:
	var lean := offer * (1.0 - rest)
	return Vector2(-21.0 - lean * 8.0 + guarded * 8.0, -32.0 + rest * 18.0 + lean * 8.0 + guarded * 6.0)

## Draw WOLF in profile and return the shoulder socket in room pixels. Negative scale.x mirrors
## him. Pose weights run from zero to one except stride, a signed step in local pixels.
func draw_wolf(feet: Vector2, body_scale: Vector2, rest: float, offer: float, glance: float,
		stride: float, reach: float = 0.0, awake: float = 1.0, guarded: float = 0.0) -> Vector2:
	draw_set_transform(feet, 0, body_scale)
	var low := rest * 18.0
	var shoulder := wolf_socket(rest, offer, guarded)
	var hip := Vector2(20.0 + guarded * 8.0, -30.0 + low + guarded * 7.0)
	var nose_y := -13.0 + offer * 9.0
	var paw := Vector2(-24 - stride - reach * 28 - offer * 10, -2 - reach * 30)
	var cheek := shoulder + Vector2(-14 + 29 * glance + guarded * 4, nose_y - glance * 3 + guarded * 5)

	# Distant legs and tail are darker so the working forepaw reads at the switch.
	draw_line(shoulder + Vector2(6, 4), Vector2(-17 + stride, -2), JOINT_COLOR, 5, true)
	draw_line(hip, Vector2(23 - stride, -2), JOINT_COLOR, 5, true)
	var hock := Vector2(25 - rest * 6, -12 + rest * 7)
	draw_polyline(PackedVector2Array([hip, hock, Vector2(15 + stride, -2)]), SHELL_COLOR, 6, true)
	var tail_mid := hip + Vector2(13.0, 7.0).lerp(Vector2(7, 19), guarded)
	var tail_tip := hip + Vector2(26 - rest * 8, 13 - rest * 9).lerp(Vector2(-9, 17), guarded)
	draw_polyline(PackedVector2Array([hip, tail_mid, tail_tip]), JOINT_COLOR, 7, true)
	draw_colored_polygon(PackedVector2Array([shoulder + Vector2(-5, -5), hip + Vector2(-3, -9),
		hip + Vector2(9, -4), hip + Vector2(6, 9), shoulder + Vector2(7, 12), shoulder + Vector2(-5, 4)]), SHELL_COLOR)
	draw_line(shoulder + Vector2(4, -4), hip + Vector2(-1, -6), Color("#d0d7d4"), 2, true)
	draw_polyline(PackedVector2Array([shoulder, Vector2(-22 + stride * 0.4, -15 + rest * 9), paw]), SHELL_COLOR, 6, true)
	draw_line(paw, paw + Vector2(-6, 0), JOINT_COLOR, 5, true)

	# Mirror a rigid skull about the cheek joint. Interpolating the outline from left to right
	# would cross its own edges mid-turn, leaving the renderer with no valid face to fill.
	draw_line(shoulder, cheek, SHELL_COLOR, 13, true)
	var yaw := lerpf(1.0, -1.0, glance)
	yaw = signf(yaw) * maxf(absf(yaw), 0.25) if not is_zero_approx(yaw) else 0.25
	var head := Transform2D(Vector2(yaw, 0), Vector2.DOWN, cheek)
	draw_colored_polygon(head * PackedVector2Array([Vector2(-19, 0), Vector2(-9, -6), Vector2(-6, -10),
			Vector2(2, -10), Vector2(9, -3), Vector2(5, 4), Vector2(-2, 7), Vector2(-16, 4)]), SHELL_COLOR)
	draw_colored_polygon(head * PackedVector2Array([Vector2(-6, -6),
			Vector2(-2 + rest * 6 + guarded * 15, -21 + rest * 8 + guarded * 10), Vector2(4, -7)]), SHELL_COLOR)
	draw_line(head * Vector2(-19, 0), head * Vector2(-15, 1), JOINT_COLOR, 3, true)
	draw_circle(head * Vector2(-7, -4), 1.7, JOINT_COLOR.lerp(Color("#aff2e1"), awake))
	draw_circle(shoulder, 5.5, JOINT_COLOR)
	draw_set_transform(Vector2.ZERO)
	return feet + shoulder * body_scale

## Paint a slack lead and its collar-end connector in room pixels. The route passes through
## the lowest point first, so pulling away from the bay visibly carries the free end along.
func draw_lead(plug: Vector2, low: Vector2, end: Vector2, width: float) -> void:
	draw_polyline(PackedVector2Array([plug, low, end]), LEAD_COLOR, width, true)
	draw_circle(plug, width * 1.4, Color("#ffe2b1"))
