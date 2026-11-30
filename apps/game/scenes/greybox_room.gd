extends Node2D
## Shared stage for the two rooms. Character blocking and drawing use the same feet origin.

## Original workshop composition in world pixels. All movement and reach use this space.
const STAGE_SIZE := Vector2(960, 540)
## A landscape phone can trim ceiling and floor while keeping the full walking lane.
## At the tallest crop, 364 world pixels still include the door track and loose connector.
const MIN_PHONE_HEIGHT := 364.0
## Remove mostly ceiling above eye level, leaving wet floor below the feet for the touch controls.
const PHONE_CEILING_SHARE := 0.78
var touch_framing := OS.has_feature("mobile")
const SHELL_COLOR := Color("#9caeb3")
const JOINT_COLOR := Color("#526168")

## The shared screen-space prompt uses the same two reference type sizes in both rooms.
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
## within 22 local pixels of contact so it cannot obscure the lead lying on the surface.
func _paint(texture: Texture2D, points: PackedVector2Array, feet: Vector2) -> void:
	var incident := actor_light(feet)
	var reflected := PackedVector2Array()
	var tint := PackedColorArray()
	reflected.resize(points.size())
	tint.resize(points.size())
	for idx in points.size():
		var depth := maxf(0.0, -points[idx].y * 0.50)
		reflected[idx] = Vector2(points[idx].x + 0.75 * sin(depth * 0.7), depth)
		tint[idx] = incident * Color(0.33, 0.51, 0.65, 0.30 * (1.0 - smoothstep(0.0, 22.0, depth)))
	_paint_triangles(texture, reflected, tint)
	_paint_triangles(texture, points, PackedColorArray([incident]))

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
## left-facing workshop blocking. The leading shoulder sinks towards the offered connector.
func _wolf_point(uv: Vector2, size_px: Vector2, offer: float, guarded: float) -> Vector2:
	var pos := (uv - Vector2(0.55, 1.0)) * size_px * Vector2(-1, 1)
	var lift := 1.0 - smoothstep(0.48, 0.99, uv.y)
	var chest := smoothstep(0.36, 0.72, uv.x)
	pos += Vector2(-7, 9) * chest * lift * offer
	pos += Vector2(8, 8) * lift * guarded
	return pos

## Return the painted shoulder joint in local pixels for this pose. Used by reach and cable alike.
func wolf_socket(rest: float, offer: float, guarded: float = 0.0) -> Vector2:
	var piece := _wolf_piece(rest)
	return _wolf_point(_socket_uv(piece), _piece_size(piece), offer, guarded)

## Identify the center of the painted shoulder joint in normalized texture coordinates.
func _socket_uv(piece: Texture2D) -> Vector2:
	if piece == wolf_resting:
		return Vector2(0.682, 0.50)
	if piece == wolf_rising:
		return Vector2(0.689, 0.437)
	return Vector2(0.706, 0.441)

## Match the archived lying/half-risen piece scale against the standing wolf's body length.
func _piece_size(piece: Texture2D) -> Vector2:
	var width := WOLF_WIDTH * (0.94 if piece == wolf_rising else 1.0)
	return piece.get_size() * (width / piece.get_width())

## Draw the painted wolf over the feet origin and return the cable mount in room pixels.
## Stride is a signed step in local pixels. Other pose inputs are normalized action weights.
func draw_wolf(feet: Vector2, body_scale: Vector2, rest: float, offer: float, glance: float,
		stride: float, reach: float = 0.0, awake: float = 1.0, guarded: float = 0.0,
		paddle_travel: float = 0.0) -> Vector2:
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
			point.x += stride * leg * cos((uv.x - 0.23) * PI * 5.0)
			if reach > 0.0:
				point = _reach_paddle(point, uv, size_px, reach, paddle_travel)
		points[idx] = point
	_paint(piece, points, feet)

	# These glass lenses are dark in the approved cutouts so the runtime can light his eye.
	var eye_uv := Vector2(0.921, 0.236)
	if piece == wolf_resting:
		eye_uv = Vector2(0.903, 0.418)
	var eye := _wolf_point(eye_uv, size_px, offer, guarded)
	if awake > 0.0:
		draw_circle(eye, 1.2, Color(0.45, 0.98, 1.0, awake))
	var socket := wolf_socket(rest, offer, guarded)
	draw_set_transform(Vector2.ZERO)
	return feet + socket * actor_scale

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

## Draw the engineer using the cover's painted red jacket and work boots. The front glove
## reaches for the clasp in room coordinates while the boots remain planted on the floor.
func draw_engineer(feet: Vector2, facing: float, stride: float, hand_target: Vector2, reach: float) -> void:
	var size_px := engineer_paint.get_size() * (135.0 / engineer_paint.get_height())
	var origin := Vector2(0.52, 1.0)
	var hand := (Vector2(0.83, 0.549) - origin) * size_px
	var to_clasp := (hand_target - feet) * Vector2(facing, 1) - hand
	draw_set_transform(feet, 0, Vector2(facing, 1))
	var points := PackedVector2Array()
	points.resize(paint_uv.size())
	for idx in paint_uv.size():
		var uv := paint_uv[idx]
		var point := (uv - origin) * size_px
		var leg := smoothstep(0.59, 0.98, uv.y)
		var step := sin(stride) * lerpf(-1.0, 1.0, smoothstep(0.37, 0.57, uv.x))
		point += Vector2(step * 6.5, -maxf(0.0, step) * 2.5) * leg
		# Lower the whole jacket as the knees bend. Moving the glove alone drags neighbouring
		# trouser pixels into the sleeve because these two shapes touch on the source painting.
		var bend := 1.0 - smoothstep(0.56, 0.98, uv.y)
		point += to_clasp * reach * bend
		point.x += 5.0 * reach * sin(PI * clampf((uv.y - 0.56) / 0.42, 0.0, 1.0))
		points[idx] = point
	_paint(engineer_paint, points, feet)
	draw_set_transform(Vector2.ZERO)

## Trace a flexible lead from the shoulder through floor contact to its supply plug.
## All positions and the jacket width are in room pixels. End fittings follow the curve.
func draw_lead(plug: Vector2, low: Vector2, end: Vector2, width: float) -> void:
	var side := signf(end.x - plug.x)
	var span := absf(end.x - plug.x)
	var run := Vector2.RIGHT * side
	var halfway := low.lerp(end, 0.18)
	var bend := minf(18.0, span * 0.18)
	var points := PackedVector2Array()
	for sample in 13:
		var t := sample / 12.0
		points.append(plug.bezier_interpolate(plug + Vector2(0, (low.y - plug.y) * 0.78),
				halfway - run * bend, halfway, t))
	for sample in range(1, 13):
		var t := sample / 12.0
		points.append(halfway.bezier_interpolate(halfway + run * bend,
				end - run * bend + Vector2(0, 2), end, t))
	# A dark rubber jacket carries a faded copper tracer visible in the blue work light.
	draw_polyline(points, Color("#141b23"), width + 1.2, true)
	draw_polyline(points, Color("#aa8054"), width * 0.68, true)
	draw_set_transform(plug, points[0].direction_to(points[2]).angle())
	draw_rect(Rect2(-2, -width * 0.76, width * 2.5, width * 1.52), Color("#33424c"))
	draw_line(Vector2(0, -width * 0.64), Vector2(width * 1.8, -width * 0.64), Color("#d0dee0"), 1.2, true)
	draw_line(Vector2(width * 1.5, -width * 0.72), Vector2(width * 1.5, width * 0.72), Color("#edb974"), 1.6, true)
	draw_set_transform(end, points[-2].direction_to(end).angle())
	draw_rect(Rect2(-5, -2, 9, 4), Color("#6c7c87"))
	draw_line(Vector2(0, -1.8), Vector2(3, -1.8), Color("#c9d4d6"), 1.2, true)
	draw_set_transform(Vector2.ZERO)
