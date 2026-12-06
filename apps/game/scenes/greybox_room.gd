extends Node2D
## Shared stage for the two rooms. Character blocking and drawing use the same feet origin.

## Original workshop composition in world pixels. All movement and reach use this space.
const STAGE_SIZE := Vector2(960, 540)
## A landscape phone can trim ceiling and floor while keeping the full walking lane.
## At the tallest crop, 364 world pixels still include the door track and the floor beneath the actors.
const MIN_PHONE_HEIGHT := 364.0
## Remove mostly ceiling above eye level, leaving wet floor below the feet for the touch controls.
const PHONE_CEILING_SHARE := 0.78
var touch_framing := OS.has_feature("mobile")
const SHELL_COLOR := Color("#9caeb3")
const JOINT_COLOR := Color("#526168")

## The shared screen-space prompt uses the same two reference type sizes in both rooms.
var floor_reflections := true
var caption_size := 24

func set_large_captions(enabled: bool) -> void:
	caption_size = RoomPrompt.caption_pixels(enabled)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_prepare_paint()
	get_viewport().size_changed.connect(_fit_room)
	_fit_room()

## Fit the full room width on landscape phones, preserving door and workbench at both ends.
## Desktop and taller screens keep the complete painting. Input remains in room coordinates.
func _fit_room() -> void:
	var available := get_viewport_rect().size
	# A minimized or not-yet-shown window can report no pixels. Fitting it would
	# scale the room to zero and later divide by that scale.
	if available.x < 1.0 or available.y < 1.0:
		return
	var height := MIN_PHONE_HEIGHT if touch_framing else STAGE_SIZE.y
	var fit := minf(available.x / STAGE_SIZE.x, available.y / height)
	scale = Vector2.ONE * fit
	var margin := available - STAGE_SIZE * fit
	position = margin * 0.5
	if margin.y < 0.0:
		position.y = margin.y * PHONE_CEILING_SHARE

## The cutouts face right in the source paintings. Metrics are in the workshop's world pixels:
## the figure is 135 px tall and the wolf comes just above its waist at the ear.
@export var engineer_paint: Texture2D
@export var wolf_standing: Texture2D
@export var wolf_rising: Texture2D
@export var wolf_resting: Texture2D
const WOLF_WIDTH := 139.0
const ENGINEER_HEIGHT := 135.0
const PAINT_GRID := Vector2i(28, 20) # Subdivide below the width of a boot or paw at this scale.
var paint_uv := PackedVector2Array()
var paint_indices := PackedInt32Array()

## A shared UV mesh lets boots, paws and ears move without cutting up the original paintings.
## Both rooms keep their triangles and UVs throughout the scene; only positions change.
func _prepare_paint() -> void:
	for row in range(PAINT_GRID.y + 1):
		for col in range(PAINT_GRID.x + 1):
			paint_uv.append(Vector2(col, row) / Vector2(PAINT_GRID))
			if row < PAINT_GRID.y and col < PAINT_GRID.x:
				var top := row * (PAINT_GRID.x + 1) + col
				var bottom := top + PAINT_GRID.x + 1
				paint_indices.append_array(PackedInt32Array([top, bottom, top + 1, top + 1, bottom, bottom + 1]))

## Reflect the painted feet into the wet floor, then draw the body. The reflection ends
## within 22 local pixels of contact so it cannot wash out the floor detail.
func _paint(texture: Texture2D, points: PackedVector2Array, feet: Vector2) -> void:
	var incident := actor_light(feet)
	if floor_reflections:
		_paint_reflection(texture, points, incident)
	_paint_triangles(texture, points, PackedColorArray([incident]))


## Build the optional reflected mesh only when the display preference enables it.
func _paint_reflection(texture: Texture2D, points: PackedVector2Array, incident: Color) -> void:
	var reflected := PackedVector2Array()
	var tint := PackedColorArray()
	reflected.resize(points.size())
	tint.resize(points.size())
	for idx in points.size():
		var depth := maxf(0.0, -points[idx].y * 0.50)
		reflected[idx] = Vector2(points[idx].x + 0.75 * sin(depth * 0.7), depth)
		tint[idx] = incident * Color(0.33, 0.51, 0.65, 0.30 * (1.0 - smoothstep(0.0, 22.0, depth)))
	_paint_triangles(texture, reflected, tint)

## The bay lights the whole shot in a shader. Other rooms can sample fixtures at the feet.
func actor_light(_feet: Vector2) -> Color:
	return Color.WHITE

## Send the same indexed UVs to the canvas for the painted body and its reflection.
func _paint_triangles(texture: Texture2D, points: PackedVector2Array, tint: PackedColorArray) -> void:
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), paint_indices, points,
			tint, paint_uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())

## The lying, half-risen, and standing views each register their feet to the same floor origin.
func _wolf_piece(rest: float) -> Texture2D:
	if rest > 0.7:
		return wolf_resting
	if rest > 0.22:
		return wolf_rising
	return wolf_standing

## Local position of a point on the right-facing painted plate, mirrored into the original
## left-facing workshop blocking. The posture weights lower the chest and tuck the head.
func _wolf_point(uv: Vector2, size_px: Vector2, offer: float, guarded: float) -> Vector2:
	var pos := (uv - Vector2(0.55, 1.0)) * size_px * Vector2(-1, 1)
	var lift := 1.0 - smoothstep(0.48, 0.99, uv.y)
	var chest := smoothstep(0.36, 0.72, uv.x)
	pos += Vector2(-7, 9) * chest * lift * offer
	pos += Vector2(8, 8) * lift * guarded
	return pos

## Match the archived lying/half-risen piece scale against the standing wolf's body length.
func _piece_size(piece: Texture2D) -> Vector2:
	var width := WOLF_WIDTH * (0.94 if piece == wolf_rising else 1.0)
	return piece.get_size() * (width / piece.get_width())

## Draw the painted wolf over the feet origin.
## Stride is a signed step in local pixels. Other pose inputs are normalized action weights.
func draw_wolf(feet: Vector2, body_scale: Vector2, rest: float, offer: float, glance: float,
		stride: float, reach: float = 0.0, awake: float = 1.0, guarded: float = 0.0,
		paddle_travel: float = 0.0) -> void:
	var piece := _wolf_piece(rest)
	var size_px := _piece_size(piece)
	# WOLF pivots to check the open doorway, then turns back before folding his hind legs.
	var yaw := cos(glance * PI)
	yaw = maxf(0.36, absf(yaw)) * (-1.0 if yaw < 0.0 else 1.0)
	var actor_scale := body_scale * Vector2(yaw, 1)
	draw_set_transform(feet, 0, actor_scale)
	var points := PackedVector2Array()
	points.resize(paint_uv.size())
	for idx in paint_uv.size():
		var uv := paint_uv[idx]
		var point := _wolf_point(uv, size_px, offer, guarded)
		if piece == wolf_standing:
			# The long plated tail drops and curls in while he hesitates under the jamb.
			var tail := 1.0 - smoothstep(0.04, 0.31, uv.x)
			point += Vector2(-30, 14) * tail * guarded
			var ear := smoothstep(0.77, 0.81, uv.x) * (1.0 - smoothstep(0.03, 0.17, uv.y))
			point += Vector2(8, 5) * ear * guarded
			var leg := smoothstep(0.56, 0.97, uv.y)
			# Front and rear pairs exchange support during each step.
			var support := cos((uv.x - 0.23) * PI * 5.0)
			point.x += stride * leg * support * 1.6
			point.y -= maxf(0.0, stride * support) * leg * 0.85
			point.y += absf(stride) * (1.0 - leg) * 0.16
			if reach > 0.0:
				point = _reach_paddle(point, uv, size_px, reach, paddle_travel)
		points[idx] = point
	_paint(piece, points, feet)

	# These glass lenses are dark in the approved cutouts so the runtime can light his eye.
	var eye_uv := Vector2(0.921, 0.236)
	if piece == wolf_resting:
		eye_uv = Vector2(0.903, 0.418)
	var eye := _wolf_point(eye_uv, size_px, offer, guarded)
	if piece == wolf_standing:
		eye.y += absf(stride) * 0.16
	if awake > 0.0:
		draw_circle(eye, 1.2, Color(0.45, 0.98, 1.0, awake))
	draw_set_transform(Vector2.ZERO)

## Rotate the visible painted foreleg about its elbow. Its toe meets the switch at the
## top of the stroke, then follows it down. The far foreleg continues to carry WOLF.
func _reach_paddle(point: Vector2, uv: Vector2, size_px: Vector2, reach: float, travel: float) -> Vector2:
	var elbow := _wolf_point(Vector2(0.722, 0.625), size_px, 0, 0)
	var toe := _wolf_point(Vector2(0.865, 0.978), size_px, 0, 0)
	var goal := Vector2(-90.0, lerpf(-59.0, -29.0, travel)) / 1.75
	var foreleg_axis := lerpf(0.722, 0.865, smoothstep(0.62, 0.98, uv.y))
	var limb := (1.0 - smoothstep(0.05, 0.09, absf(uv.x - foreleg_axis))) * smoothstep(0.53, 0.68, uv.y)
	var source := toe - elbow
	var target := goal - elbow
	var rotated := (point - elbow).rotated(source.angle_to(target) * reach)
	rotated *= lerpf(1.0, target.length() / source.length(), reach)
	return point.lerp(elbow + rotated, limb)

## Draw the engineer over the floor mark with a signed walk phase in radians.
func draw_engineer(feet: Vector2, facing: float, stride: float) -> void:
	var origin := Vector2(0.52, 1.0)
	var size_px := engineer_paint.get_size() * (ENGINEER_HEIGHT / engineer_paint.get_height())
	draw_set_transform(feet, 0, Vector2(facing, 1))
	var points := PackedVector2Array()
	points.resize(paint_uv.size())
	for idx in paint_uv.size():
		var uv := paint_uv[idx]
		var leg := smoothstep(0.59, 0.98, uv.y)
		var step := sin(stride) * lerpf(-1.0, 1.0, smoothstep(0.37, 0.57, uv.x))
		var swing := sin(stride)
		var upper := 1.0 - leg
		var arm := smoothstep(0.27, 0.55, uv.y) * upper
		var weight := Vector2(-step * arm * 3.2, -absf(swing) * upper * 1.65)
		points[idx] = (uv - origin) * size_px + weight + Vector2(step * 9.5, -maxf(0.0, step) * 4.0) * leg
	_paint(engineer_paint, points, feet)
	draw_set_transform(Vector2.ZERO)
