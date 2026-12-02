extends Node2D
## Both sides of the workshop entrance use the frame painted in the workshop plate.
## The steel leaf slides behind its right jamb; the walkway and threshold never move.

@export var painting: Texture2D
@export var steel_leaf: Texture2D

## Clear opening, in local pixels. Its six corners trace the chamfered inner steel rim.
const MOUTH := Rect2(0, 0, 133, 215)
const APERTURE: PackedVector2Array = [Vector2(16, 0), Vector2(117, 0),
	Vector2(133, 19), Vector2(133, 215), Vector2(0, 215), Vector2(0, 19)]
## Registration in the 960x540 reference painting. The workshop instance maps these pixels
## back onto the plate; the charging bay mounts the same assembly at its closer camera scale.
const PAINT_MOUTH := Rect2(775, 162, 124, 190)
const PAINT_SIZE := Vector2(960, 540)
## Perimeter of the steel surround, top vent, near posts and sill. Nothing outside this cut
## belongs to the reusable assembly: the surrounding wall and floor come from each room.
const SURROUND: PackedVector2Array = [Vector2(746, 354), Vector2(746, 166),
	Vector2(771, 139), Vector2(773, 135), Vector2(773, 104), Vector2(908, 104),
	Vector2(908, 138), Vector2(927, 160), Vector2(927, 355), Vector2(904, 356),
	Vector2(897, 355), Vector2(775, 355)]

## Place the assembly over its own registration in a room plate painted at PAINT_SIZE, so the
## clear opening lands on PAINT_MOUTH. The workshop uses this; the bay mounts it at 1:1.
func fit_to_painting() -> void:
	position = PAINT_MOUTH.position
	scale = PAINT_MOUTH.size / MOUTH.size


## Fraction of the leaf behind its pocket, from sealed (0) to usable full width (1).
@export_range(0.0, 1.0) var openness := 1.0:
	set(value):
		value = clampf(value, 0.0, 1.0)
		if not is_equal_approx(value, openness):
			openness = value
			queue_redraw()


## Sample the original painted assembly, including its interior depth and chamfered arch.
## The track sits inside the top housing, and the floor guide shares the painted threshold.
func _draw() -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for sample in SURROUND:
		points.append((sample - PAINT_MOUTH.position) * MOUTH.size / PAINT_MOUTH.size)
		uv.append(sample / PAINT_SIZE)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uv, painting)

	# The leaf remains a few pixels proud of the pocket gasket when fully stowed.
	var travel := (MOUTH.size.x - 5.0) * openness
	var moving_face := PackedVector2Array([Vector2(travel, -1), Vector2(267, -1),
		Vector2(267, 216), Vector2(travel, 216)])
	var visible_face := Geometry2D.intersect_polygons(APERTURE, moving_face)
	if not visible_face.is_empty():
		var leaf_points: PackedVector2Array = visible_face.front()
		var leaf_uv := PackedVector2Array()
		for point in leaf_points:
			leaf_uv.append((point - Vector2(travel, 0)) / MOUTH.size)
		draw_polygon(leaf_points, PackedColorArray([Color.WHITE]), leaf_uv, steel_leaf)

	# The underside of the lintel carries both the guide and its fixed roller brackets.
	draw_line(Vector2(11, 0), Vector2(124, 0), Color("#0b1219"), 3.0)
	draw_line(Vector2(14, 1.5), Vector2(122, 1.5), Color("#426777"), 1.0)
	for pin_x: float in [24.0, 111.0]:
		draw_circle(Vector2(pin_x, -1), 1.65, Color("#62747c"))
	var top := maxf(0.0, 19.0 - travel * 19.0 / 16.0)
	top = maxf(top, (travel - 117.0) * 19.0 / 16.0)
	draw_line(Vector2(travel + 0.8, top + 2), Vector2(travel + 0.8, 214), Color("#161d24"), 2.8)
	draw_line(Vector2(travel + 2.4, top + 3), Vector2(travel + 2.4, 213), Color("#79a4b3"), 1.0)
	draw_line(Vector2(3, 214), Vector2(131, 214), Color("#0e232e"), 1.8)
