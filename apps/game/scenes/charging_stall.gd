extends Resource
## Occlusion layers of the induction stall in the bay's 960 × 540 world. The fixed plates
## come from matching groups in art/props/charging-stall.ora. WOLF walks between them.

@export var interior: Texture2D
@export var service_side: Texture2D
@export var end_grille: Texture2D
@export var lower_rail: Texture2D
@export var striker: Texture2D

## The plates share the working master's origin and three texture pixels per world pixel.
const FOOTPRINT := Rect2(124, 140, 400, 258)
## The short end faces the workshop. Its far sill recedes 34 px above its near sill.
const NEAR_X := 474.0
const FAR_X := 514.0
const NEAR_TOP := 219.0
const FAR_TOP := 195.0
const NEAR_FLOOR := 388.0
const FAR_FLOOR := 354.0
## The rolling grille has fifteen world pixels between folded hems.
## Crop inside the archived grille to omit its rigid outer door frame.
const COURSE_HEIGHT := 15.0
const WIRE := Rect2(14, 26, 118, 32)
const HEM := Rect2(10, 9, 130, 5)
const CATCHER := Rect2(4, 2, 646, 37)
## The worn yellow casing on the original lock becomes the moving shoe on the bottom rail.
const STRIKER_FACE := Rect2(34, 52, 74, 118)


## Put the rear columns, roof and induction plate behind the animal, in bay pixels.
func draw_interior(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(interior, FOOTPRINT, false)
	# The far glazing sits behind WOLF. Its lip catches the same overhead strip
	# as the near pane, with a cooler tint in the shadow of the hood.
	var rear := Rect2(210, 199, 294, 146)
	canvas.draw_rect(rear, Color("#6a9da322"))
	canvas.draw_line(rear.position, rear.position + Vector2(rear.size.x, 0), Color("#b5d4d65a"), 1.5)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(383, 200), Vector2(401, 200),
			Vector2(338, 343), Vector2(330, 343)]), Color("#a7ced412"))


## Fill the near window beneath its painted mullions. Only the ceiling reflection
## shifts by reflection_x bay pixels as the viewing angle changes.
func draw_service_side(canvas: CanvasItem, reflection_x: float) -> void:
	var pane := Rect2(169, 228, 298, 148)
	canvas.draw_rect(pane, Color("#74afbd13"))
	var offset := Vector2(reflection_x, 0.0)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(190, 229) + offset, Vector2(235, 229) + offset,
			Vector2(191, 301) + offset, Vector2(170, 301) + offset]), Color("#b8e2e934"))
	canvas.draw_texture_rect(service_side, FOOTPRINT, false)


## Roll the right-end grille into its visible drum. Cropping the topmost course makes
## the mesh and its solid hems keep their dimensions as the linked courses wind up.
func draw_end_gate(canvas: CanvasItem, openness: float) -> void:
	var bottom_near := lerpf(NEAR_FLOOR - 3.0, NEAR_TOP + 2.0, openness)
	var bottom_far := lerpf(FAR_FLOOR - 3.0, FAR_TOP + 2.0, openness)
	var height := bottom_near - NEAR_TOP
	for course in ceili(height / COURSE_HEIGHT):
		var lower := height - course * COURSE_HEIGHT
		var upper := maxf(0.0, lower - COURSE_HEIGHT)
		var near_high := NEAR_TOP + upper
		var far_high := lerpf(FAR_TOP, bottom_far, upper / height)
		var far_low := lerpf(FAR_TOP, bottom_far, lower / height)
		var fraction := (lower - upper) / COURSE_HEIGHT
		var source_height := WIRE.size.y * fraction
		var mesh := Rect2(WIRE.position.x, WIRE.end.y - source_height, WIRE.size.x, source_height)
		_end_surface(canvas, end_grille, mesh, near_high, far_high, NEAR_TOP + lower, far_low,
				Color(0.81, 0.87, 0.92))
		if fraction > 0.2:
			_end_surface(canvas, end_grille, HEM, NEAR_TOP + lower - 1.6, far_low - 1.6,
					NEAR_TOP + lower, far_low, Color(0.88, 0.93, 0.97))
	_end_surface(canvas, lower_rail, CATCHER, bottom_near - 5, bottom_far - 5, bottom_near, bottom_far,
			Color(0.80, 0.88, 0.92))
	# The striker rides the bottom bar into its sloped floor receiver, then climbs
	# away from it. Its short ochre face makes that motion readable on a phone.
	var strike_center := Vector2(NEAR_X, bottom_near).lerp(Vector2(FAR_X, bottom_far), 0.56)
	canvas.draw_texture_rect_region(striker, Rect2(strike_center - Vector2(4.6, 8), Vector2(9.2, 9)),
			STRIKER_FACE, Color(0.83, 0.73, 0.56))


## The tenth grille seam keeps the housing above the kneeling service position.
const LATCH_Y := NEAR_FLOOR - 3.0 - COURSE_HEIGHT * 10.0

## A crossbolt on the near jamb pins the grille near the header. The dark
## guide stays fixed while the steel tongue slides back inside its ochre housing.
func draw_latch(canvas: CanvasItem, release: float, openness: float) -> void:
	var jamb := Vector2(NEAR_X, LATCH_Y)
	canvas.draw_rect(Rect2(jamb + Vector2(-19, -9), Vector2(29, 19)), Color("#182028"))
	# The keeper travels with the grille, disappearing under the drum lip at the top.
	var keeper := jamb + Vector2(17, -4 - openness * (NEAR_FLOOR - NEAR_TOP - 5))
	if keeper.y > NEAR_TOP - 10:
		canvas.draw_rect(Rect2(keeper, Vector2(7, 14)), Color("#75818a"))
		canvas.draw_rect(Rect2(keeper + Vector2(0, 3), Vector2(7, 8)), Color("#152027"))
	var reach := lerpf(25.0, 2.0, release)
	canvas.draw_texture_rect_region(lower_rail, Rect2(jamb, Vector2(reach, 6)), CATCHER)
	canvas.draw_line(jamb + Vector2(0, 1), jamb + Vector2(reach, 1), Color("#b5c3c7"), 1.5)
	canvas.draw_texture_rect_region(striker, Rect2(jamb + Vector2(-17, -7), Vector2(20, 15)), STRIKER_FACE)


## Map a painted rectangular atlas cut to the short return. Top and floor heights at
## each end follow the two sloped tracks as the independent grille and catcher rise.
func _end_surface(canvas: CanvasItem, atlas: Texture2D, cut: Rect2,
		near_top: float, far_top: float, near_bottom: float, far_bottom: float, tint: Color) -> void:
	var points := PackedVector2Array([Vector2(NEAR_X, near_top), Vector2(FAR_X, far_top),
			Vector2(FAR_X, far_bottom), Vector2(NEAR_X, near_bottom)])
	var uv := PackedVector2Array([cut.position, Vector2(cut.end.x, cut.position.y),
			cut.end, Vector2(cut.position.x, cut.end.y)])
	for i in uv.size():
		uv[i] /= atlas.get_size()
	canvas.draw_polygon(points, PackedColorArray([tint]), uv, atlas)
