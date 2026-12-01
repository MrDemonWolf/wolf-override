extends Resource
## Occlusion layers of the induction stall in the bay's 960 × 540 world. The fixed plates
## come from matching groups in art/props/charging-stall.ora. WOLF walks between them.

@export var interior: Texture2D
@export var service_side: Texture2D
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
const CATCHER := Rect2(4, 2, 646, 37)
## The worn yellow casing on the original lock becomes the moving shoe on the bottom rail.
const STRIKER_FACE := Rect2(34, 52, 74, 118)


## Put the rear columns, roof and induction plate behind the animal, in bay pixels.
func draw_interior(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(interior, FOOTPRINT, false)


## Fill the long observation window underneath its painted mullions. The ceiling
## strip reflects near the top, leaving the animal's silhouette visible below.
func draw_service_side(canvas: CanvasItem) -> void:
	var pane := Rect2(169, 228, 298, 148)
	canvas.draw_rect(pane, Color("#74afbd13"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(190, 229), Vector2(235, 229),
			Vector2(191, 301), Vector2(170, 301)]), Color("#b8e2e912"))
	canvas.draw_texture_rect(service_side, FOOTPRINT, false)


## Project a rigid glass leaf swinging around the far jamb's two hinges. Its
## near corner sweeps toward the workshop and ends parallel to the back wall.
func draw_end_gate(canvas: CanvasItem, openness: float) -> void:
	var angle := openness * PI * 0.5
	var top := Vector2(FAR_X, FAR_TOP)
	var sill := Vector2(FAR_X, FAR_FLOOR - 3)
	var sweep := 55.0 * sin(angle)
	var edge_top := top + Vector2((NEAR_X - FAR_X) * cos(angle) + sweep, (NEAR_TOP - FAR_TOP) * cos(angle))
	var edge_sill := sill + Vector2(edge_top.x - top.x, (NEAR_FLOOR - FAR_FLOOR) * cos(angle))
	var outline := PackedVector2Array([top, edge_top, edge_sill, sill])
	if absf(edge_top.x - top.x) > 0.5:
		canvas.draw_polygon(outline, PackedColorArray([Color("#a5d8e16b"), Color("#82becb55"), Color("#4a808c36"), Color("#5e9eab47")]))
		canvas.draw_colored_polygon(PackedVector2Array([top.lerp(edge_top, 0.15), top.lerp(edge_top, 0.37),
				edge_top.lerp(edge_sill, 0.51), edge_top.lerp(edge_sill, 0.73)]), Color("#cee9eb32"))
	canvas.draw_polyline(PackedVector2Array([top, edge_top, edge_sill, sill, top]), Color("#42555e"), 3.0, true)
	canvas.draw_line(edge_top, edge_sill, Color("#a2cbd0"), 1.4, true)
	# The keeper travels on the free edge; the deadbolt housing stays on the jamb.
	var keeper := edge_top.lerp(edge_sill, 0.48).lerp(top.lerp(sill, 0.48), 0.18)
	canvas.draw_rect(Rect2(keeper - Vector2(3, 5), Vector2(7, 12)), Color("#91a4a8"))
	for height: float in [0.18, 0.82]:
		canvas.draw_texture_rect_region(striker, Rect2(top.lerp(sill, height) - Vector2(4, 7), Vector2(8, 14)), STRIKER_FACE)


## Withdraw the crossbolt into the fixed housing before the glass leaf swings.
func draw_latch(canvas: CanvasItem, release: float) -> void:
	var jamb := Vector2(NEAR_X, lerpf(NEAR_TOP, NEAR_FLOOR - 3, 0.48) - 6.0)
	var reach := lerpf(12.0, 1.0, release)
	canvas.draw_texture_rect_region(lower_rail, Rect2(jamb, Vector2(reach, 5)), CATCHER)
	canvas.draw_line(jamb, jamb + Vector2(reach, 0), Color("#b5c3c7"), 1.4)
	canvas.draw_texture_rect_region(striker, Rect2(jamb + Vector2(-17, -6), Vector2(20, 15)), STRIKER_FACE)
