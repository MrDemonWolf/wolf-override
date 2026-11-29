extends "res://scenes/greybox_room.gd"
## Silent observer's view of the dock. Only the reading hold accepts player input.

signal finished

enum Beat { DOCKED, ORDER, REFUSE, TURN, LEAVE, AT_EXIT }

## Cues are seconds after entry. The spoken order finishes before the paw reaches the switch.
const RADIO_ON := 1.2
const LIFT_PAW := 3.7
const TURN_AWAY := 5.05
const LEAVE_DOCK := 5.9
const REACH_EXIT := 8.6
## Feet positions in the bay's 960x540 framing. The close shot makes the cutoff legible.
const FLOOR := 375.0
const PAD_X := 354.0
const EXIT_X := 832.0
const CLOSE_UP := 1.75
const GRILLE := Color("#131e23")

var beat := Beat.DOCKED
var elapsed := 0.0
var acknowledged := false
var ended := false
var caption_size := 24


## Hold the final picture and subtitle indefinitely until acknowledged. The actor never waits
## for a command to wake, refuse, or walk. Scene handoff emits exactly once.
func _physics_process(delta: float) -> void:
	if ended:
		return
	elapsed = minf(REACH_EXIT, elapsed + delta)
	if elapsed >= REACH_EXIT:
		beat = Beat.AT_EXIT
	elif elapsed >= LEAVE_DOCK:
		beat = Beat.LEAVE
	elif elapsed >= TURN_AWAY:
		beat = Beat.TURN
	elif elapsed >= LIFT_PAW:
		beat = Beat.REFUSE
	elif elapsed >= RADIO_ON and beat == Beat.DOCKED:
		beat = Beat.ORDER
		$Intercom.play()
	if beat != Beat.DOCKED and Input.is_action_just_pressed("ui_accept"):
		acknowledged = true
	if beat == Beat.AT_EXIT and acknowledged:
		ended = true
		finished.emit()
		return
	queue_redraw()


## Toggle caption type in design pixels while retaining the full line at both settings.
func set_large_captions(enabled: bool) -> void:
	caption_size = 32 if enabled else 24
	queue_redraw()


## Stage the machinery before the actor, then pass him behind the door jamb at the exit.
func _draw() -> void:
	var shut := smoothstep(LIFT_PAW + 0.29, LIFT_PAW + 0.53, elapsed)
	_draw_set(shut)
	_draw_docked_wolf()
	draw_rect(Rect2(861, 135, 52, FLOOR - 135), Color("#334044"))
	draw_rect(Rect2(861, 135, 8, FLOOR - 135), Color("#687675"))
	if beat >= Beat.ORDER and not acknowledged:
		draw_rect(Rect2(95, 412, 770, 105), Color("#182226"))
		draw_rect(Rect2(95, 412, 4, 105), Color("#d9af78"))
		draw_string(ThemeDB.fallback_font, Vector2(117, 438), "DIRECTOR   /   INTERCOM", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#ddbb88"))
		draw_string(ThemeDB.fallback_font, Vector2(115, 477), "WOLF. Kill the witness.", HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, Color("#f3eee3"))
		draw_string(ThemeDB.fallback_font, Vector2(115, 503), "Enter / Space   Continue", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#cad2ce"))


## Frame the pad with two sets of bars; the wall-side bars sit behind the silhouette. The open
## side gate and the lit workshop threshold share the rightward route.
func _draw_set(shut: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, STAGE_SIZE), Color("#253135"))
	draw_rect(Rect2(0, 0, 960, 91), Color("#202a2f"))
	draw_rect(Rect2(0, 90, 960, 3), Color("#38474a"))
	draw_rect(Rect2(0, FLOOR, 960, 165), Color("#3d494b"))
	draw_rect(Rect2(143, 132, 399, 234), GRILLE)
	for x in range(156, 540, 30):
		draw_rect(Rect2(x, 132, 5, 210), Color("#2e3c40"))
	draw_rect(Rect2(131, 120, 422, 15), Color("#768382"))
	for x: int in [136, 541]:
		draw_rect(Rect2(x, 135, 11, 221), Color("#5b6a6a"))
	draw_rect(Rect2(143, 356, 365, 19), Color("#65716c"))
	draw_line(Vector2(145, 356), Vector2(505, 356), Color("#bfc1a9"), 3)
	draw_rect(Rect2(243, 138, 178, 5), Color("#d0ccb2"))
	draw_string(ThemeDB.fallback_font, Vector2(140, 103), "CHARGING BAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#c4c9be"))

	# The dispatch gate retracts at the order. WOLF can walk out of a clearly open bay.
	var gate_y := lerpf(351.0, 157.0, smoothstep(RADIO_ON, RADIO_ON + 1.4, elapsed))
	for x: int in [512, 525, 538]:
		draw_rect(Rect2(x, 135, 5, gate_y - 135), Color("#93a09a"))
	draw_rect(Rect2(509, gate_y, 37, 5), Color("#afb5a8"))
	draw_rect(Rect2(707, 118, 168, FLOOR - 118), Color("#556160"))
	draw_rect(Rect2(718, 131, 146, FLOOR - 131), GRILLE)
	draw_rect(Rect2(722, 136, 7, FLOOR - 136), Color("#8b9590"))
	draw_rect(Rect2(748, 110, 84, 5), Color("#d9bd88"))
	draw_string(ThemeDB.fallback_font, Vector2(729, 94), "WORKSHOP", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#d0c5ac"))
	draw_colored_polygon(PackedVector2Array([Vector2(720,FLOOR),Vector2(862,FLOOR),Vector2(911,405),Vector2(686,405)]), Color("#495454"))

	# Radio and paddle are one physical assembly with a hinged contact. The active bars
	# disappear and the paddle stays down after WOLF's forepaw breaks the contact.
	draw_rect(Rect2(206, 253, 48, 122), Color("#535f60"))
	draw_rect(Rect2(210, 257, 40, 62), GRILLE)
	var transmitting := beat != Beat.DOCKED and shut < 0.7
	for row in range(4):
		var width := 25.0 + 3.0 * sin(elapsed * 12.0 + row) if transmitting else 25.0
		draw_line(Vector2(216, 268 + row * 11), Vector2(216 + width, 268 + row * 11),
				Color("#eabc80") if transmitting else Color("#586665"), 3)
	var hinge := Vector2(245, 334)
	var lever_end := hinge + Vector2(19, lerpf(-18.0, 12.0, shut))
	draw_line(hinge, lever_end, Color("#b5bdaf"), 6, true)
	draw_circle(hinge, 5, Color("#263438"))
	draw_circle(lever_end, 6, Color("#bf7162"))
	draw_rect(Rect2(453, 353, 25, 22), JOINT_COLOR)
	draw_circle(Vector2(464, 363), 5, GRILLE)


## Lift the ear and eye, lean into the cutoff, then pivot and tug the supply plug out.
## The shoulder end stays on WOLF; the workshop engineer can see and remove it there.
func _draw_docked_wolf() -> void:
	var rise := smoothstep(RADIO_ON + 0.2, LIFT_PAW - 0.3, elapsed)
	var turn := smoothstep(TURN_AWAY, LEAVE_DOCK, elapsed)
	var walk := smoothstep(LEAVE_DOCK, REACH_EXIT, elapsed)
	var feet := Vector2(lerpf(PAD_X, EXIT_X, walk), FLOOR)
	var facing_scale := lerpf(1.0, -1.0, turn)
	# A narrow but nonzero profile avoids a disappearing frame as he pivots.
	if absf(facing_scale) < 0.24:
		facing_scale = 0.24 if facing_scale >= 0 else -0.24
	var paw := smoothstep(LIFT_PAW, LIFT_PAW + 0.3, elapsed) * (1.0 - smoothstep(LIFT_PAW + 0.35, TURN_AWAY, elapsed))
	var stride := sin(walk * PI * 12.0) * 5.0
	var shoulder := draw_wolf(feet, Vector2(facing_scale, 1) * CLOSE_UP, 1.0 - rise,
			0.0, 0.0, stride, paw, smoothstep(RADIO_ON + 0.15, RADIO_ON + 0.45, elapsed))
	var pull := smoothstep(510.0, 536.0, feet.x)
	var cable_end := Vector2(464, 363).lerp(feet + Vector2(-103, -3), pull)
	var sag := Vector2(lerpf(shoulder.x, cable_end.x, 0.5), FLOOR - 4)
	draw_lead(shoulder, sag, cable_end, 4)
	draw_line(cable_end, cable_end + Vector2(7, 0), Color("#c99763"), 6)
