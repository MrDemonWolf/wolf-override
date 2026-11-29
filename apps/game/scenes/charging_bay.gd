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
## Painted pieces from the archived dock set. Its charger, moveable leaves and near jamb
## remain separate so animation can pass behind the mesh, across the pad and into the doorway.
@export var charger: Texture2D
@export var cage: Texture2D
@export var gate_leaf: Texture2D
@export var lead_leaf: Texture2D
@export var switch_plate: Texture2D
@export var passage: Texture2D
@export var casing: Texture2D
@export var jamb: Texture2D
@export var lamp_pool: Texture2D
## Borrow the adjoining room's painted passage, preserving the sightline to its lit doorway.
const PASSAGE_CROP := Rect2(1363, 298, 203, 312)
## These two marks coincide with the forepaw and the detachable end of the physical lead.
const PADDLE_HINGE := Vector2(245, 334)
const SUPPLY_SOCKET := Vector2(464, 363)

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
	_draw_gate()
	# The jamb occludes the front of his body as he steps into the adjoining room.
	draw_texture_rect(jamb, Rect2(871, -16, 23, 394), false)
	if beat >= Beat.ORDER and not acknowledged:
		draw_rect(Rect2(72, 414, 816, 104), Color("#08121ce8"))
		draw_line(Vector2(74, 415), Vector2(887, 415), Color("#7caac47d"))
		draw_rect(Rect2(72, 415, 3, 103), Color("#8dd4ed"))
		draw_string(ThemeDB.fallback_font, Vector2(95, 439), "DIRECTOR   /   INTERCOM", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#a7d8ed"))
		draw_string(ThemeDB.fallback_font, Vector2(94, 478), "WOLF. Kill the witness.", HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, Color("#eef3f4"))
		draw_string(ThemeDB.fallback_font, Vector2(94, 504), "Enter / Space   Continue", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#bacbd3"))


## Compose the wet deck, steel carcass and live charger around the blocking marks in stage pixels.
## The receiver's active bars disappear and its handle stays down after WOLF breaks contact.
func _draw_set(shut: float) -> void:
	for lamp_x: float in [126.0, 578.0]:
		draw_line(Vector2(lamp_x - 30, 50), Vector2(lamp_x + 30, 50), Color("#a9e4ff"), 1.8)
		_draw_light(Vector2(lamp_x, 49), Vector2(150, 54), Color("#7bcdf98a"))
	_draw_light(Vector2(775, 391), Vector2(210, 31), Color("#7ddafa30"))
	draw_texture_rect_region(passage, Rect2(738, 162, 133, 215), PASSAGE_CROP)
	draw_texture_rect(casing, Rect2(727, 113, 144, 265), false)
	draw_rect(Rect2(785, 118, 60, 17), Color("#142733"))
	draw_string(ThemeDB.fallback_font, Vector2(787, 131), "WORKSHOP", HORIZONTAL_ALIGNMENT_CENTER, 55, 9, Color("#d5e7eb"))
	_draw_light(Vector2(851, 141), Vector2(45, 33), Color("#92e2fa94"))

	draw_texture_rect(cage, Rect2(156, 152, 354, 225), false)
	draw_texture_rect(charger, Rect2(134, 255, 338, 124), false)
	# The roof light and its falloff trace the fitting painted just under the track.
	draw_line(Vector2(298, 177), Vector2(360, 177), Color("#bfe6f5"), 2)
	_draw_light(Vector2(329, 183), Vector2(162, 69), Color("#a0d6f55c"))
	_draw_light(Vector2(349, 378), Vector2(177, 16), Color("#90dbf03b"))

	draw_texture_rect(switch_plate, Rect2(211, 289, 54, 88), false)
	var transmitting := beat != Beat.DOCKED and shut < 0.7
	var signal_color := Color("#d9a96d") if transmitting else Color("#59757c")
	# This dark glass occupies the charge cabinet's painted display opening.
	for row in 4:
		var level := 24.0 + 5.0 * sin(elapsed * 12.0 + row) if transmitting else 12.0
		draw_line(Vector2(150, 273 + row * 6), Vector2(150 + level, 273 + row * 6), signal_color, 2)
	var lever_end := PADDLE_HINGE + Vector2(19, lerpf(-18.0, 12.0, shut))
	draw_line(PADDLE_HINGE, lever_end, Color("#15202a"), 8, true)
	draw_line(PADDLE_HINGE, lever_end, Color("#a6b2bc"), 4, true)
	draw_circle(PADDLE_HINGE, 4, Color("#384754"))
	draw_circle(lever_end, 5, Color("#d59769"))
	draw_circle(SUPPLY_SOCKET, 5, Color("#111c23"))


## Slide four mesh leaves into their pockets on the left. The closed mesh is in front of WOLF;
## its clear openings show his sleeping pose, and the fully open gate clears the receiver.
func _draw_gate() -> void:
	var open := smoothstep(RADIO_ON, RADIO_ON + 1.4, elapsed)
	for leaf in 4:
		var x := lerpf(176.0 + leaf * 77.0, 90.0 + leaf * 2.5, open)
		var texture := lead_leaf if leaf == 3 else gate_leaf
		# The face disappears behind the housing as it enters the pocket, clearing the cutoff.
		var hidden := maxf(0.0, 157.0 - x)
		var source_x := hidden / 81.0 * texture.get_width()
		var source := Rect2(source_x, 0, texture.get_width() - source_x, texture.get_height())
		var face := Rect2(x + hidden, 176, 81 - hidden, 177)
		# The thin mesh is soft in the foreground; keep the heavy edges solid so the door reads
		# against WOLF's steel body without darkening his sleeping face.
		draw_texture_rect_region(texture, face, source, Color(0.83, 0.91, 0.98, 0.29))
		for edge_y: float in [0.0, 1.0]:
			var rail := Rect2(face.position.x, face.position.y + edge_y * (face.size.y - 5), face.size.x, 5)
			var metal := Rect2(source.position.x, edge_y * (source.size.y - 9), source.size.x, 9)
			draw_texture_rect_region(texture, rail, metal)


## Fit the shared radial falloff to a light or reflection in stage pixels.
func _draw_light(center: Vector2, extent: Vector2, tint: Color) -> void:
	draw_texture_rect(lamp_pool, Rect2(center - extent * 0.5, extent), false, tint)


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
	var paw := smoothstep(LIFT_PAW, LIFT_PAW + 0.3, elapsed) * (1.0 - smoothstep(LIFT_PAW + 0.62, TURN_AWAY, elapsed))
	var stride := sin(walk * PI * 12.0) * 5.0
	var shoulder := draw_wolf(feet, Vector2(facing_scale, 1) * CLOSE_UP, 1.0 - rise,
			0.0, 0.0, stride, paw, smoothstep(RADIO_ON + 0.15, RADIO_ON + 0.45, elapsed), 0.0,
			smoothstep(LIFT_PAW + 0.29, LIFT_PAW + 0.53, elapsed))
	var pull := smoothstep(510.0, 536.0, feet.x)
	var cable_end := SUPPLY_SOCKET.lerp(feet + Vector2(-103, -3), pull)
	var sag := Vector2(lerpf(shoulder.x, cable_end.x, 0.5), FLOOR - 4)
	draw_lead(shoulder, sag, cable_end, 4)
