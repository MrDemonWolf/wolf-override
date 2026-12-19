extends Node2D
## Shared stage for the two rooms. Character blocking and drawing use the same feet origin.
## Rooms advance their poses on physics ticks and ask for a redraw through redraw_if_changed().

const Preferences := preload("res://ui/opening_settings.gd")

## Original workshop composition in world pixels. All movement and reach use this space.
const STAGE_SIZE := Vector2(960, 540)
## A landscape phone can trim ceiling and floor while keeping the full walking lane.
## At the tallest crop, 364 world pixels still include the door track and the floor beneath the actors.
const MIN_PHONE_HEIGHT := 364.0
## Remove mostly ceiling above eye level, leaving wet floor below the feet for the touch controls.
const PHONE_CEILING_SHARE := 0.78
## Use the phone crop above. main.gd sets it from the touch launch before the room enters the tree.
var touch_framing := OS.has_feature("mobile")

## Draw the actors' wet-floor reflections. A live change from Pause redraws the still frame.
## Settings re-applies every preference on each change, even a volume slider step, so setting
## the same value again draws nothing.
var floor_reflections := true:
	set(value):
		if value != floor_reflections:
			floor_reflections = value
			queue_redraw()
## Caption height in reference pixels; RoomPrompt.caption_pixels() supplies both settings.
var caption_size := RoomPrompt.CAPTION_NORMAL

## Last pose passed to redraw_if_changed(), and whether it still has to be drawn.
var _drawn_pose: Array = []
var _stage_changed := true


## Apply the player's saved display and caption choices. main.gd calls this as the room enters;
## a room with more preferences overrides it and calls super().
func apply_preferences(preferences: Preferences) -> void:
	floor_reflections = preferences.floor_reflections and not preferences.low_power
	set_large_captions(preferences.large_captions)


## Switch the room's dialogue between the normal and Large caption sizes.
func set_large_captions(enabled: bool) -> void:
	caption_size = RoomPrompt.caption_pixels(enabled)


## Build the shared paint mesh and keep the framing in step with the window.
func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_prepare_paint()
	get_viewport().size_changed.connect(_fit_room)
	_fit_room()


## Ask for one redraw on the next shown frame when `pose` differs from the last one passed.
## `pose` lists every value _draw reads that can change during play, so a still room is not
## rebuilt. Physics can tick twice per shown frame: 60 ticks under the 30 FPS cap, or 120 ticks
## under the 120 FPS cap on a 60 Hz screen whose platform reports its refresh rate as 0 (the tick
## rate then follows the cap; see opening_settings.gd shown_rate). A redraw queued from a tick is
## drawn after that same tick; queuing it from _process below rebuilds the actor meshes once per
## shown frame instead.
func redraw_if_changed(pose: Array) -> void:
	if pose != _drawn_pose:
		_drawn_pose = pose
		_stage_changed = true


## Hand at most one pending redraw to the renderer per shown frame.
func _process(_delta: float) -> void:
	if _stage_changed:
		_stage_changed = false
		_redraw_stage()


## Queue every canvas the room draws on. A room that paints on extra layers adds them here.
func _redraw_stage() -> void:
	queue_redraw()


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
## the figure is 135 px tall and the wolf reaches the waist at the ear.
@export var engineer_paint: Texture2D
@export var wolf_standing: Texture2D
@export var wolf_rising: Texture2D
@export var wolf_resting: Texture2D
## Front and three-quarter cels use the same visible standing height and sole line.
@export var wolf_turn_front: Texture2D
@export var wolf_turn_quarter: Texture2D
## Painted support point and visible height in source px. The front cel has faint
## fringe below the solid forepaw, so using the full height would float it over the floor.
const TURN_FRONT_REGISTRATION := Vector3(144, 411, 366)
const TURN_QUARTER_REGISTRATION := Vector3(363, 470, 466)
## Dark lens centers in the same source pixels, where WOLF's cyan eye light belongs.
const TURN_FRONT_EYES := [Vector2(148, 121), Vector2(179, 121)]
const TURN_QUARTER_EYE := Vector2(594, 106)
const EYE_LIGHT := Color(0.45, 0.98, 1.0)
const ENGINEER_HEIGHT := 135.0
## Ear tips reach the standing engineer's waist. Preserve the 1028×549 painted aspect.
const WOLF_WIDTH := ENGINEER_HEIGHT * 0.5 * 1028.0 / 549.0
## Cutoff grip in world pixels from the planted feet, within one foreleg arc.
const PAW_TARGET := Vector2(-52, -34)
const PAW_STROKE := 17.0
## WOLF’s planted paws sit 55% along the painting from the tail.
const WOLF_ORIGIN := Vector2(0.55, 1.0)
## Both six-cel sheets share 512 px tiles and a boot baseline at source row 500.
## The neutral pose spans 491 px from crown to sole. Pivot each cel at the hips.
const CEL_SCALE := ENGINEER_HEIGHT / 491.0
const HIP_X := [256, 242, 249, 254, 258, 232]
const SPECIAL_CEL := 5
## Four intermediate steps per row, empty-handed above and carrying below.
## Each pair records hip x and sole y in its 384 by 512 source tile.
@export var step_sheet: Texture2D
const STEP_ANCHORS := [
	Vector2(196, 488), Vector2(166, 495), Vector2(179, 493), Vector2(155, 492),
	Vector2(196, 489), Vector2(166, 496), Vector2(179, 495), Vector2(155, 493),
]
## Clockwise from the passing pose. Contacts remain at a quarter and three quarters.
const WALK_CYCLE := [4, 9, 1, 6, 2, 7, 3, 8]
## Distance between the contact heels in the painted stride, in world px.
const STEP_LENGTH := 216.0 * CEL_SCALE
var _cel_uv: Array[PackedVector2Array] = []
var _cel_points: Array[PackedVector2Array] = []
## Narrowest profile width before a painted turn cel takes over, as a fraction of WOLF's side profile.
const MIN_TURN_WIDTH := 0.82
const PAINT_GRID := Vector2i(28, 20) # Subdivide below the width of a boot or paw at this scale.
## The radio close-up fills the window with the 135 px engineer. The shared wolf grid
## is sized for the wide room, and at that magnification its facets show on the hood and jaw.
## Engineer cels are finished paintings, so they use this finer grid.
const ENGINEER_GRID := Vector2i(32, 48)
## The standing painting has transparent channels between the tail and four legs.
## Split there so a swinging paw can pass a planted one without pulling its toes.
const SEAMS := [5, 10, 16, 21]
const LEG_EDGES := [0.0, 0.17, 0.345, 0.56, 0.755, 1.0]
const ROOT_EDGES := [0.0, 0.27, 0.43, 0.56, 0.69, 1.0]
var _walk_uv := PackedVector2Array()
var _leg_index := PackedInt32Array()
var paint_uv := PackedVector2Array()
var paint_indices := PackedInt32Array()
var _engineer_uv := PackedVector2Array()
var _engineer_indices := PackedInt32Array()

## Build the engineer grid once. Rows and columns are the cell counts; vertices are one more.
func _prepare_engineer_mesh() -> void:
	var cols := ENGINEER_GRID.x + 1
	var rows := ENGINEER_GRID.y + 1
	for row in rows:
		for col in cols:
			_engineer_uv.append(Vector2(col, row) / Vector2(ENGINEER_GRID))
		if row == ENGINEER_GRID.y:
			continue
		var top := row * cols
		var bottom := top + cols
		for col in ENGINEER_GRID.x:
			_engineer_indices.append_array(PackedInt32Array([
				top + col, bottom + col, top + col + 1,
				top + col + 1, bottom + col, bottom + col + 1]))


## A shared UV mesh lets boots, paws and ears move without cutting up the original paintings.
## Both rooms keep their triangles and UVs throughout the scene; only positions change.
func _prepare_paint() -> void:
	_prepare_engineer_mesh()
	var columns := PAINT_GRID.x + 1 + SEAMS.size()
	for row in range(PAINT_GRID.y + 1):
		for strip in range(LEG_EDGES.size() - 1):
			var first: int = 0 if strip == 0 else SEAMS[strip - 1]
			var last: int = PAINT_GRID.x if strip == SEAMS.size() else SEAMS[strip]
			for col in range(first, last + 1):
				var uv := Vector2(col, row) / Vector2(PAINT_GRID)
				var fraction := float(col - first) / (last - first)
				var root_x := lerpf(ROOT_EDGES[strip], ROOT_EDGES[strip + 1], fraction)
				var toe_x := lerpf(LEG_EDGES[strip], LEG_EDGES[strip + 1], fraction)
				_walk_uv.append(Vector2(lerpf(root_x, toe_x, smoothstep(0.6, 0.8, uv.y)), uv.y))
				_leg_index.append(strip - 1)
				var top := paint_uv.size()
				paint_uv.append(uv)
				if row < PAINT_GRID.y and col < last:
					var bottom := top + columns
					paint_indices.append_array(PackedInt32Array([top, bottom, top + 1, top + 1, bottom, bottom + 1]))

	# Both sets of sheets use the same canvas size and boot line in world space.
	for cel in HIP_X.size():
		_cache_pose(cel, 3, Vector2(HIP_X[cel], 500))
	for cel in STEP_ANCHORS.size():
		_cache_pose(cel, 4, STEP_ANCHORS[cel])


## Register one tile by its hip and supporting sole, in source pixels. Store
## the mesh once so a step only changes the selected pose and its texture.
func _cache_pose(cel: int, columns: int, anchor: Vector2) -> void:
	var uvs := PackedVector2Array()
	var points := PackedVector2Array()
	var canvas := engineer_paint.get_size()
	var extent := Vector2(canvas.x / columns, canvas.y * 0.5)
	var tile := Vector2(cel % columns, floori(float(cel) / columns)) * extent
	for uv in _engineer_uv:
		var local := Vector2(uv.x * extent.x, uv.y * anchor.y)
		uvs.append((tile + local) / canvas)
		points.append((local - anchor) * CEL_SCALE)
	_cel_uv.append(uvs)
	_cel_points.append(points)


## Reflect the painted feet into the wet floor, then draw the body. The reflection ends
## within 22 local pixels of contact so it cannot wash out the floor detail.
func _paint(texture: Texture2D, points: PackedVector2Array, feet: Vector2, uvs: PackedVector2Array, indices: PackedInt32Array = PackedInt32Array()) -> void:
	var tris := paint_indices if indices.is_empty() else indices
	var incident := actor_light(feet)
	if floor_reflections:
		_paint_reflection(texture, points, incident, uvs, tris)
	_paint_triangles(texture, points, PackedColorArray([incident]), uvs, tris)


## Build the optional reflected mesh only when the display preference enables it.
func _paint_reflection(texture: Texture2D, points: PackedVector2Array, incident: Color, uvs: PackedVector2Array, indices: PackedInt32Array) -> void:
	var reflected := PackedVector2Array()
	var tint := PackedColorArray()
	reflected.resize(points.size())
	tint.resize(points.size())
	for idx in points.size():
		var depth := maxf(0.0, -points[idx].y * 0.50)
		reflected[idx] = Vector2(points[idx].x + 0.75 * sin(depth * 0.7), depth)
		tint[idx] = incident * Color(0.33, 0.51, 0.65, 0.30 * (1.0 - smoothstep(0.0, 22.0, depth)))
	_paint_triangles(texture, reflected, tint, uvs, indices)

## The bay lights the whole shot in a shader. Other rooms can sample fixtures at the feet.
func actor_light(_feet: Vector2) -> Color:
	return Color.WHITE

## Send the same indexed UVs to the canvas for the painted body and its reflection.
func _paint_triangles(texture: Texture2D, points: PackedVector2Array, tint: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array) -> void:
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points,
			tint, uvs, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())

## The lying, half-risen, and standing views each register their feet to the same floor origin.
func _wolf_piece(rest: float) -> Texture2D:
	if rest > 0.7:
		return wolf_resting
	if rest > 0.22:
		return wolf_rising
	return wolf_standing

## Local position of a point on the right-facing painted plate, mirrored into the original
## left-facing workshop blocking. The guarded weight (0 to 1) draws the body back and down,
## away from the way he faces, while the paws stay planted.
func _wolf_point(uv: Vector2, size_px: Vector2, guarded: float) -> Vector2:
	var pos := (uv - WOLF_ORIGIN) * size_px * Vector2(-1, 1)
	var lift := 1.0 - smoothstep(0.48, 0.99, uv.y)
	pos += Vector2(8, 8) * lift * guarded
	return pos


## Farthest WOLF's painting reaches from his feet on either side, in world px at body scale 1.
## A turn mirrors him, so the longer (tail) side can face either way.
func wolf_reach() -> float:
	return WOLF_WIDTH * maxf(WOLF_ORIGIN.x, 1.0 - WOLF_ORIGIN.x)


## Reserve the widest stride, from the hip to the leading toe of the first contact.
func engineer_reach() -> float:
	return (406.0 - HIP_X[1]) * CEL_SCALE


## Signed horizontal scale for a turn `progress` from 0 (facing the start side, +1) to 1 (facing
## the other way, -1). The profile narrows to MIN_TURN_WIDTH and mirrors at the halfway point.
static func turn_scale(progress: float) -> float:
	var facing := cos(progress * PI)
	return (1.0 if facing >= 0.0 else -1.0) * lerpf(MIN_TURN_WIDTH, 1.0, absf(facing))

## Match the archived lying/half-risen piece scale against the standing wolf's body length.
func _piece_size(piece: Texture2D) -> Vector2:
	var width := WOLF_WIDTH * (0.94 if piece == wolf_rising else 1.0)
	return piece.get_size() * (width / piece.get_width())

## Paw order in the standing painting from tail to nose. The walk lands hind,
## same-side fore, opposite hind, opposite fore. Trotting pairs the diagonals.
const WALK_TIMES := [0.0, 0.5, 0.75, 0.25]
const TROT_TIMES := [0.0, 0.5, 0.0, 0.5]
## Bring the spread idle paws under the hips and shoulders during travel (local px).
const PAW_CENTRES := [-10.0, 10.0, -10.0, 10.0]


## Return one paw's offset in local px at a cycle fraction. The planted part
## cancels floor travel exactly. Swing clears the deck with zero lift velocity
## at both ends. Negative direction lets WOLF back out without sliding.
static func paw_offset(cycle: float, leg: int, length: float, direction: float, trot: bool) -> Vector2:
	var timing: float = TROT_TIMES[leg] if trot else WALK_TIMES[leg]
	var t := fposmod(cycle - timing, 1.0)
	var stance := 0.5 if trot else 0.62
	var swing := clampf((t - stance) / (1.0 - stance), 0.0, 1.0)
	var travel := length * (t - stance * 0.5 - smoothstep(0.0, 1.0, swing))
	var lift := sin(PI * swing)
	return Vector2(PAW_CENTRES[leg] + direction * travel, -lift * lift * (6.0 if trot else 4.0))


## Convert the same cycle fraction to travel.gd's contact clock. The quarter
## cycle shift places the first click on touchdown rather than mid-stance.
static func contact_phase(cycle: float, trot: bool) -> float:
	return PI * (cycle * (2.0 if trot else 4.0) + 0.5)


## Draw one painted turn angle at the planted floor point, using world pixels for feet and
## height. Direction is +1 or -1. The shared mesh also draws its reflection when enabled.
func draw_wolf_turn_cel(feet: Vector2, height: float, direction: float, is_front: bool) -> void:
	var cel := wolf_turn_front if is_front else wolf_turn_quarter
	var registration := TURN_FRONT_REGISTRATION if is_front else TURN_QUARTER_REGISTRATION
	var anchor := Vector2(registration.x, registration.y)
	var scale_to_world := height / registration.z
	var size_px := cel.get_size()
	var points := PackedVector2Array()
	points.resize(paint_uv.size())
	for idx in paint_uv.size():
		points[idx] = (paint_uv[idx] * size_px - anchor) * scale_to_world
	draw_set_transform(feet, 0, Vector2(direction, 1))
	_paint(cel, points, feet, paint_uv)
	if is_front:
		for eye: Vector2 in TURN_FRONT_EYES:
			draw_circle((eye - anchor) * scale_to_world, 0.9, EYE_LIGHT)
	else:
		draw_circle((TURN_QUARTER_EYE - anchor) * scale_to_world, 1.2, EYE_LIGHT)
	draw_set_transform(Vector2.ZERO)


## Draw the painted wolf at the planted floor mark. Cycle is measured in full
## strides. Signed length opposes floor travel in world px. Gait eases from 0 to 1.
## An optional standing view shares the profile's canvas and carries painted eye light.
func draw_wolf(feet: Vector2, body_scale: Vector2, rest: float, glance: float,
		cycle: float, length: float, gait: float, trot: bool, reach: float = 0.0,
		awake: float = 1.0, guarded: float = 0.0, paddle_travel: float = 0.0,
		standing_view: Texture2D = null) -> void:
	var piece := _wolf_piece(rest)
	var texture := standing_view if standing_view and piece == wolf_standing else piece
	var size_px := _piece_size(piece)
	# WOLF pivots to check the open doorway, then turns back before folding his hind legs.
	var actor_scale := body_scale * Vector2(turn_scale(glance), 1)
	draw_set_transform(feet, 0, actor_scale)
	var moving := piece == wolf_standing and gait > 0.0
	var uvs := _walk_uv if moving else paint_uv
	var paws := PackedVector2Array()
	var bob := 0.0
	var sway := 0.0
	if moving:
		for leg in 4:
			paws.append(paw_offset(cycle, leg, absf(length), signf(length * actor_scale.x), trot) * gait)
		bob = cos(cycle * TAU * 2.0) * gait * (1.35 if trot else 0.8)
		sway = sin(cycle * TAU - 0.65) * gait * 3.0
	var points := PackedVector2Array()
	points.resize(uvs.size())
	for idx in uvs.size():
		var uv := uvs[idx]
		var point := _wolf_point(uv, size_px, guarded)
		if piece == wolf_standing:
			# The long plated tail drops and curls in while he hesitates under the jamb.
			var tail := 1.0 - smoothstep(0.04, 0.31, uv.x)
			point += Vector2(-30, 14) * tail * guarded
			var ear := smoothstep(0.77, 0.81, uv.x) * (1.0 - smoothstep(0.03, 0.17, uv.y))
			point += Vector2(8, 5) * ear * guarded
			if moving:
				# Keep the skull steady as the back loads and the tail follows.
				point.y += bob * (1.0 - smoothstep(0.72, 0.9, uv.x)) * (1.0 - smoothstep(0.55, 0.88, uv.y))
				point.y += tail * sway
				var limb := _leg_index[idx]
				if limb >= 0:
					var offset := paws[limb]
					var joint := smoothstep(0.53, 0.9, uv.y)
					# Flex the hock back and the carpus forward during recovery.
					point += offset * joint
					point.x += offset.y * (1.0 if limb >= 2 else -1.0) * 3.0 * joint * (1.0 - joint)
			if reach > 0.0:
				point = _reach_paddle(point, uv, size_px, reach, paddle_travel)
		points[idx] = point
	_paint(texture, points, feet, uvs)

	# These glass lenses are dark in the approved cutouts so the runtime can light his eye.
	var eye_uv := Vector2(0.921, 0.236)
	if piece == wolf_resting:
		eye_uv = Vector2(0.903, 0.418)
	var eye := _wolf_point(eye_uv, size_px, guarded)
	if awake > 0.0 and texture == piece:
		draw_circle(eye, 1.2, Color(EYE_LIGHT, awake))
	draw_set_transform(Vector2.ZERO)

## Rotate the visible painted foreleg about its elbow. Its toe meets the switch at the
## top of the stroke, then follows it down. The far foreleg continues to carry WOLF.
func _reach_paddle(point: Vector2, uv: Vector2, size_px: Vector2, reach: float, travel: float) -> Vector2:
	var elbow := _wolf_point(Vector2(0.722, 0.625), size_px, 0.0)
	var toe := _wolf_point(Vector2(0.865, 0.978), size_px, 0.0)
	var goal := PAW_TARGET + Vector2.DOWN * PAW_STROKE * travel
	var foreleg_axis := lerpf(0.722, 0.865, smoothstep(0.62, 0.98, uv.y))
	var limb := (1.0 - smoothstep(0.05, 0.09, absf(uv.x - foreleg_axis))) * smoothstep(0.53, 0.68, uv.y)
	var source := toe - elbow
	var target := goal - elbow
	var rotated := (point - elbow).rotated(source.angle_to(target) * reach)
	rotated *= lerpf(1.0, target.length() / source.length(), reach)
	return point.lerp(elbow + rotated, limb)

## Convert total boot travel in world pixels to radians for poses and sound.
static func boot_phase(distance: float) -> float:
	return distance * PI / STEP_LENGTH


## Signed phase in radians. Heel strikes land on the same sine extrema as travel.gd.
## Special poses hold the radio or lift the case independently of the walk clock.
static func engineer_cel(phase: float, special: bool, carrying := false) -> int:
	if special:
		return SPECIAL_CEL
	if is_zero_approx(phase):
		return 0
	var index := posmod(roundi(phase * WALK_CYCLE.size() / TAU), WALK_CYCLE.size())
	var cel: int = WALK_CYCLE[index]
	return cel + 4 if carrying and cel >= HIP_X.size() else cel


## Draw one complete painted pose above the floor mark, with the same light and
## wet floor reflection as WOLF. The optional carry sheet includes the case.
func draw_engineer(feet: Vector2, facing: float, stride: float, special := false, sheet: Texture2D = null) -> void:
	var cel := engineer_cel(stride, special, sheet != null)
	var texture := sheet if sheet != null else engineer_paint
	if cel >= HIP_X.size():
		texture = step_sheet
	draw_set_transform(feet, 0, Vector2(facing, 1))
	_paint(texture, _cel_points[cel], feet, _cel_uv[cel], _engineer_indices)
	draw_set_transform(Vector2.ZERO)
