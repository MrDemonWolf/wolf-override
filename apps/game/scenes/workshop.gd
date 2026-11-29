extends Node2D
## One-room movement and consent cue study. All coordinates are in the 960x540 design space.

# Ground-level blocking positions keep the doorway and the workbench in the same frame.
const FLOOR_Y := 375.0
const STOP_X := 550.0
const REACH := 76.0
var engineer_x := 335.0
var wolf_x := 874.0
var settled := 0.0
var released := false

## Step the two actors in world pixels. The companion initiates the invitation after settling.
func _physics_process(delta: float) -> void:
	engineer_x = clampf(engineer_x + Input.get_axis("ui_left", "ui_right") * 190.0 * delta, 75.0, 870.0)
	wolf_x = move_toward(wolf_x, STOP_X, 105.0 * delta)
	if wolf_x == STOP_X:
		settled = minf(1.0, settled + delta)
	if can_release() and Input.is_action_just_pressed("ui_accept"):
		released = true
	queue_redraw()

## The lead can be released once, within reach of the shoulder after WOLF offers it.
func can_release() -> bool:
	return settled >= 1.0 and absf(engineer_x - wolf_x) <= REACH and not released

## Fit the workshop inside any viewport while keeping the actors on the same floor.
func _ready() -> void:
	get_viewport().size_changed.connect(_fit_room)
	_fit_room()

func _fit_room() -> void:
	var viewport_size := get_viewport_rect().size
	var ratio := minf(viewport_size.x / 960.0, viewport_size.y / 540.0)
	scale = Vector2.ONE * ratio
	position = (viewport_size - Vector2(960, 540) * ratio) / 2.0

## Draw schematic silhouettes and a visible connector drop for the first playtest.
func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color("#253135"))
	draw_rect(Rect2(765, 130, 138, 245), Color("#11191d"))
	draw_rect(Rect2(0, FLOOR_Y, 960, 165), Color("#414c4d"))
	draw_rect(Rect2(116, 303, 155, 12), Color("#96948a"))
	for leg in [128, 250]:
		draw_rect(Rect2(leg, 315, 9, 60), Color("#757973"))
	draw_circle(Vector2(engineer_x, 301), 12, Color("#d2b29a"))
	draw_rect(Rect2(engineer_x - 12, 315, 24, 35), Color("#b65f52"))
	for offset in [-10, 3]:
		draw_rect(Rect2(engineer_x + offset, 350, 8, 25), Color("#20272c"))
	var shoulder := Vector2(wolf_x - 21, 343 + settled * 5)
	var metal := Color("#9caeb3")
	draw_rect(Rect2(wolf_x - 26, 337, 53, 23), metal)
	for offset in [-22, 16]:
		draw_rect(Rect2(wolf_x + offset, 355, 6, 20), metal)
	draw_colored_polygon(PackedVector2Array([shoulder, shoulder + Vector2(-26,-6), shoulder + Vector2(-16,-11), shoulder + Vector2(-13,-26), shoulder + Vector2(-5,-15)]), metal)
	draw_line(Vector2(wolf_x+24,341), Vector2(wolf_x+48,350), metal, 6)
	var plug := Vector2(STOP_X - 34, FLOOR_Y - 3) if released else shoulder
	draw_polyline(PackedVector2Array([plug, Vector2(wolf_x-10, FLOOR_Y-2), Vector2(wolf_x+51, FLOOR_Y-1)]), Color("#dfb174"), 3)
	draw_circle(plug, 5, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(48, 64), "WORKSHOP", HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	var hint := "Left / Right   Move"
	if can_release():
		hint += "       Enter / Space   Unclip lead"
	if released:
		hint += "       Lead released"
	draw_string(ThemeDB.fallback_font, Vector2(48, 468), hint)
