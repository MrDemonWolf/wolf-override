extends Node2D
## One-room movement and consent cue study. All coordinates are in the 960x540 design space.

# Ground-level blocking positions keep the doorway and the workbench in the same frame.
const FLOOR_Y := 375.0
const STOP_X := 550.0
const REACH := 34.0 # A short reach to the left shoulder, in world pixels.
var engineer_x := 335.0
var wolf_x := 874.0
# The initial hold frames WOLF under the door light before he crosses into the room.
const DOOR_X := 836.0
const DOOR_HOLD := 1.4
var door_wait := 0.0
var release_age := 0.0
var rest_pose := 0.0
var glance := 0.0
var stride := 0.0
var facing := 1.0
var settled := 0.0
var released := false

## Step the two actors in world pixels. The companion initiates the invitation after settling.
func _physics_process(delta: float) -> void:
	var direction := Input.get_axis("ui_left", "ui_right")
	engineer_x = clampf(engineer_x + direction * 190.0 * delta, 75.0, 870.0)
	if not is_zero_approx(direction):
		facing = signf(direction)
		stride += absf(direction) * 10.0 * delta
	else:
		stride = 0.0
	if wolf_x > DOOR_X:
		wolf_x = move_toward(wolf_x, DOOR_X, 105.0 * delta)
	elif door_wait < DOOR_HOLD:
		door_wait += delta
	else:
		wolf_x = move_toward(wolf_x, STOP_X, 105.0 * delta)
	if wolf_x == STOP_X:
		settled = minf(1.0, settled + delta)
	if can_release() and Input.is_action_just_pressed("ui_accept"):
		released = true
	if released:
		release_age += delta
		# A look back at the open door precedes the decision to lower his weight.
		glance = smoothstep(0.45, 1.0, release_age) * (1.0 - smoothstep(1.75, 2.35, release_age))
		rest_pose = smoothstep(2.4, 3.5, release_age)
	queue_redraw()

## The lead can be released once, within reach of the shoulder after WOLF offers it.
func can_release() -> bool:
	return settled >= 1.0 and absf(engineer_x - (wolf_x - 21.0)) <= REACH and not released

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
	_draw_workshop()
	_draw_engineer()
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
	if can_release():
		draw_string(ThemeDB.fallback_font, Vector2(48, 487), "Enter / Space / A    Unclip lead", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#eee4cf"))

## Frame the bench and the open return route with separate pools of light.
func _draw_workshop() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color("#202b2e"))
	draw_rect(Rect2(0, 88, 960, 6), Color("#182124"))
	for seam in [66, 330, 594, 925]:
		draw_line(Vector2(seam, 94), Vector2(seam, FLOOR_Y), Color("#2b373a"), 2)
	draw_rect(Rect2(0, FLOOR_Y, 960, 165), Color("#384445"))
	draw_rect(Rect2(0, FLOOR_Y + 18, 960, 2), Color("#475050"))
	draw_rect(Rect2(0, 446, 960, 94), Color("#273234"))
	# The sill, lit jamb and uninterrupted dark opening keep the way back legible.
	draw_rect(Rect2(748, 123, 170, 252), Color("#505c5b"))
	draw_rect(Rect2(760, 134, 145, 241), Color("#10191c"))
	draw_rect(Rect2(762, 136, 8, 237), Color("#89928b"))
	draw_rect(Rect2(789, 114, 86, 5), Color("#d9bd88"))
	draw_colored_polygon(PackedVector2Array([Vector2(760,375), Vector2(904,375), Vector2(934,410), Vector2(735,410)]), Color("#45514f"))
	# The engineer's station carries the project name and a physical test cutoff.
	draw_rect(Rect2(92, 173, 198, 95), Color("#293639"))
	draw_rect(Rect2(92, 165, 198, 5), Color("#c9bc9e"))
	draw_string(ThemeDB.fallback_font, Vector2(106, 205), "WOLF   /   TEST BENCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#d8d7c9"))
	draw_rect(Rect2(106, 224, 42, 31), Color("#414b4c"))
	draw_circle(Vector2(127, 239), 9, Color("#b65f52"))
	for x in [178, 203, 228]:
		draw_line(Vector2(x, 229), Vector2(x - 4, 252), Color("#7a8988"), 3)
	draw_rect(Rect2(116, 303, 155, 12), Color("#96948a"))
	draw_rect(Rect2(144, 315, 99, 30), Color("#535f5c"))
	for leg in [128, 250]:
		draw_rect(Rect2(leg, 315, 9, 60), Color("#757973"))

## Draw the engineer at foot contact. The work jacket and clipped badge echo the station.
func _draw_engineer() -> void:
	draw_set_transform(Vector2(engineer_x, FLOOR_Y), 0, Vector2(facing, 1))
	var step := sin(stride) * 7.0
	for offset: float in [-7.0, 5.0]:
		var foot := Vector2(offset + step, -3)
		draw_line(Vector2(offset, -28), foot, Color("#1b2428"), 8)
		draw_line(foot, foot + Vector2(7, 0), Color("#131c20"), 6)
		step *= -1.0
	draw_rect(Rect2(-11, -58, 23, 34), Color("#af6054"))
	draw_rect(Rect2(-10, -33, 21, 5), Color("#603f3c"))
	draw_rect(Rect2(5, -53, 5, 7), Color("#ddd3ba"))
	draw_circle(Vector2(0, -70), 11, Color("#cdac93"))
	draw_rect(Rect2(-11,-79,19,8), Color("#443e39"))
	var hand := Vector2(-7 - step * 0.5, -34)
	if released and release_age < 0.4:
		# Reach for the actual clasp, retracting if the engineer starts walking away.
		var clasp := Vector2((wolf_x - 21.0 - engineer_x) * facing, -27)
		hand = hand.lerp(clasp, 1.0 - smoothstep(0.1, 0.4, release_age))
	draw_line(Vector2(-5, -54), hand, Color("#cf8070"), 6)
	draw_set_transform(Vector2.ZERO)
