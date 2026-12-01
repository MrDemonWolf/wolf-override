extends Resource
## Occlusion layers of the induction stall in the bay's 960 × 540 world. The fixed plates
## come from matching groups in art/props/charging-stall.ora. WOLF walks between them.

@export var interior: Texture2D
@export var service_side: Texture2D
@export var end_grille: Texture2D
@export var lower_rail: Texture2D

## The plates share the working master's origin and three texture pixels per world pixel.
const FOOTPRINT := Rect2(124, 140, 400, 258)
## The short end faces the workshop. Its far sill recedes 34 px above its near sill.
const NEAR_X := 474.0
const FAR_X := 514.0
const NEAR_TOP := 179.0
const FAR_TOP := 155.0
const NEAR_FLOOR := 388.0
const FAR_FLOOR := 354.0
## Inset atlas cuts exclude the translucent borders of the painted end leaf and steel beam.
const GATE_FACE := Rect2(4, 15, 144, 305)
const CATCHER := Rect2(4, 2, 646, 37)


## Put the rear columns, roof and induction plate behind the animal, in bay pixels.
func draw_interior(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(interior, FOOTPRINT, false)


## The near bars and long floor sill occlude WOLF until he passes their right-hand end.
func draw_service_side(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(service_side, FOOTPRINT, false)


## Project the end grille from shut (0) to lifted (1). One course slides behind the header
## at a time, so the mesh openings and catcher keep a rigid shape throughout the lift.
func draw_end_gate(canvas: CanvasItem, openness: float) -> void:
	var bottom_near := lerpf(NEAR_FLOOR - 3, NEAR_TOP + 3, openness)
	var bottom_far := lerpf(FAR_FLOOR - 3, FAR_TOP + 3, openness)
	var height := bottom_near - NEAR_TOP
	if height > 4.0:
		var source_height := GATE_FACE.size.y * height / (NEAR_FLOOR - NEAR_TOP)
		var face := Rect2(GATE_FACE.position.x, GATE_FACE.end.y - source_height, GATE_FACE.size.x, source_height)
		_end_surface(canvas, end_grille, face, NEAR_TOP, FAR_TOP, bottom_near, bottom_far,
				Color(0.83, 0.91, 0.96))
	_end_surface(canvas, lower_rail, CATCHER, bottom_near - 5, bottom_far - 5, bottom_near, bottom_far,
			Color(0.80, 0.88, 0.92))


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
