extends "res://scenes/greybox_room.gd"
## Silent observer's view of the dock. Only the reading hold accepts player input.

signal finished

enum Beat { DOCKED, ORDER, REFUSE, TURN, LEAVE, AT_EXIT }

## Cues are seconds after entry. The spoken order finishes before the paw reaches the switch.
const RADIO_ON := 2.7
const LIFT_PAW := RADIO_ON + 2.5
const TURN_AWAY := LIFT_PAW + 1.35
const LEAVE_DOCK := TURN_AWAY + 0.85
const REACH_EXIT := LEAVE_DOCK + 3.55
## A diagonal paw pair swaps support every 36 world pixels crossed in the bay.
const GAIT_RADIANS_PER_PIXEL := PI / 36.0
## Feet positions in the bay's 960x540 framing. The close shot makes the cutoff legible.
const FLOOR := 375.0
const PAD_X := 354.0
const CLOSE_UP := 1.75
## The first composition fits the charging strip above his ears and the switch beside his paw.
const STALL_FOCUS := Vector2(354, 300)
const STALL_ZOOM := 1.9
## On a wide phone the close shot needs this much height to include both the cage lamp
## at y=177 and WOLF's paw at y=375, with room below for the Director's subtitle.
const STALL_MIN_HEIGHT := 272.0
## Normalized RMS of the packaged radio line in successive 100 ms windows, from its mono WAV.
## The meter follows actual playback time, including its pause between the two phrases.
const VOICE_ENVELOPE: Array[float] = [0.23, 0.92, 0.51, 0.20, 0.03, 0.0, 0.0, 0.0, 0.0,
		0.08, 1.0, 0.80, 0.33, 0.51, 0.34, 0.87, 0.35, 0.10, 0.41, 0.04]
## Painted pieces from the archived dock set. Its charger, moveable leaves and near jamb
## remain separate so animation can pass behind the mesh, across the pad and into the doorway.
@export var charger: Texture2D
@export var cage: Texture2D
@export var gate_leaf: Texture2D
@export var lead_leaf: Texture2D
@export var switch_plate: Texture2D
@export var lamp_pool: Texture2D
## Stage coordinates of the refusal paddle and the wireless pad’s indicator.
const PADDLE_HINGE := Vector2(245, 334)
const PAD_INDICATOR := Vector2(464, 363)

var beat := Beat.DOCKED
var elapsed := 0.0
var acknowledged := false
var ended := false
var reduced_motion := false
var _last_framing := -1.0
var _work_light := 0.0
var _carrier := 0.0
var _voice := 0.0


## Hold the final picture and subtitle indefinitely until acknowledged. The actor never waits
## for a command to wake, refuse, or walk. Scene handoff emits exactly once.
func _physics_process(delta: float) -> void:
	if ended:
		return
	var previous_cut := paddle_down()
	var previous_gap: float = $WorkshopPassage.openness
	elapsed = minf(REACH_EXIT, elapsed + delta)
	# The charging winding falls out of the room tone once WOLF leaves the pad.
	var room_tone: AudioStreamPlayer = $RoomTone
	room_tone.volume_db = move_toward(room_tone.volume_db, 0.0 if pad_charging() else -3.0, delta * 7.5)
	# Travel is timed to his approach. The pocket is clear before his nose reaches the jamb.
	$WorkshopPassage.openness = smoothstep(LEAVE_DOCK + 0.45, LEAVE_DOCK + 1.35, elapsed)
	if previous_gap == 0.0 and $WorkshopPassage.openness > 0.0:
		$DoorDrive.play()
	if previous_cut < 0.5 and paddle_down() >= 0.5:
		$Cutoff.play()
		$Intercom.stop()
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
	if Input.is_action_just_pressed("ui_accept"):
		interact()
	if beat == Beat.AT_EXIT and acknowledged:
		ended = true
		finished.emit()
		return
	var feet := wolf_feet()
	$TravelAudio.track((feet.x - PAD_X) * GAIT_RADIANS_PER_PIXEL)
	_update_exposure()
	if not is_equal_approx(_last_framing, _shot_weight()):
		_fit_room()
	queue_redraw()


## The cutoff reaches the contact at mid-stroke. Its handle, channel lamp and relay share it.
func paddle_down() -> float:
	return smoothstep(LIFT_PAW + 0.29, LIFT_PAW + 0.53, elapsed)


## The wireless pad powers WOLF only while he overlaps its marked footprint.
func pad_charging() -> bool:
	return wolf_feet().x <= 472.0


## Live radio, charger and aperture govern reflected light in the same paused scene clock.
func _update_exposure() -> void:
	_work_light = smoothstep(0.25, 1.18, elapsed)
	_carrier = 1.0 if beat >= Beat.ORDER and paddle_down() < 0.5 else 0.0
	_voice = 0.0
	if _carrier > 0 and $Intercom.playing:
		var sample_time: float = $Intercom.get_playback_position() * 10.0
		var slot := clampi(floori(sample_time), 0, VOICE_ENVELOPE.size() - 1)
		_voice = lerpf(VOICE_ENVELOPE[slot], VOICE_ENVELOPE[mini(slot + 1, VOICE_ENVELOPE.size() - 1)], fmod(sample_time, 1.0))
	var exposure: ShaderMaterial = $Exposure.material
	exposure.set_shader_parameter("work_light", _work_light)
	exposure.set_shader_parameter("speaker", _carrier * 0.24 + _voice * 0.76)
	exposure.set_shader_parameter("charger", 1.0 if pad_charging() else 0.0)
	exposure.set_shader_parameter("passage", $WorkshopPassage.openness)
	var title_alpha := smoothstep(0.14, 0.52, elapsed) * (1.0 - smoothstep(RADIO_ON - 0.78, RADIO_ON - 0.19, elapsed))
	$StoryMark.modulate.a = title_alpha
	$StoryMark.visible = title_alpha > 0.0


## Acknowledge only the Director's order; WOLF completes the same autonomous route.
func interact() -> void:
	if beat != Beat.DOCKED:
		acknowledged = true


## Keep the Director's order available until the reader acknowledges it.
func update_prompt(prompt: RoomPrompt) -> void:
	var action := "Continue" if beat >= Beat.ORDER and not acknowledged else ""
	prompt.present(action, "WOLF. Kill the witness.", caption_size)


## Stage the machinery behind the actor and the cage mesh in front of him.
func _draw() -> void:
	var shut := paddle_down()
	_draw_set(shut)
	_draw_docked_wolf()
	_draw_gate()



## Compose the wet deck, steel carcass and live charger around the blocking marks in stage pixels.
## The receiver's active bars disappear and its handle stays down after WOLF breaks contact.
func _draw_set(shut: float) -> void:
	for lamp_x: float in [126.0, 578.0]:
		draw_line(Vector2(lamp_x - 30, 50), Vector2(lamp_x + 30, 50), Color("#a9e4ff"), 1.8)
		_draw_light(Vector2(lamp_x, 49), Vector2(150, 54), Color("#7bcdf98a"))
	# The floor first catches a thin slit of corridor light at the opening gasket.
	var gap: float = $WorkshopPassage.openness
	if gap > 0.0:
		_draw_light(Vector2(738 + gap * 63, 391), Vector2(188 * gap, 41), Color(0.34, 0.82, 1.0, gap * 0.19))


	draw_texture_rect(cage, Rect2(156, 152, 354, 225), false)
	draw_texture_rect(charger, Rect2(134, 255, 338, 124), false)
	# The roof light and its falloff trace the fitting painted just under the track.
	draw_line(Vector2(298, 177), Vector2(360, 177), Color("#203039").lerp(Color("#bfe6f5"), _work_light), 2)
	_draw_light(Vector2(329, 183), Vector2(162, 69), Color(0.63, 0.84, 0.96, 0.36 * _work_light))
	_draw_light(Vector2(349, 378), Vector2(177, 16), Color(0.56, 0.86, 0.94, 0.23 * _work_light))

	draw_texture_rect(switch_plate, Rect2(211, 289, 54, 88), false)
	# The receiver keeps a quiet carrier lamp after the words finish, until his paw cuts it.
	draw_rect(Rect2(148, 263, 6, 3), Color("#303e42").lerp(Color("#f6bc77"), _carrier))
	for row in 4:
		var level := 7.0 + 22.0 * clampf(_voice * 1.6 - row * 0.17, 0.0, 1.0)
		var signal_color := Color("#36444a").lerp(Color("#e0a871"), _carrier * 0.16 + _voice * 0.84)
		draw_line(Vector2(150, 273 + row * 6), Vector2(150 + level, 273 + row * 6), signal_color, 2)
	_draw_cutoff(shut)
	var pilot := PAD_INDICATOR + Vector2(1, -6)
	if pad_charging():
		_draw_light(Vector2(365, 376), Vector2(142, 19), Color("#69dfcc66"))
		draw_line(Vector2(298, 379), Vector2(443, 379), Color("#98efdc"), 2.0, true)
		draw_line(pilot + Vector2(-4, 0), pilot + Vector2(4, 0), Color("#98efdc"), 2.0, true)
		_draw_light(pilot, Vector2(24, 14), Color("#69dfcc80"))
		_draw_light(Vector2(pilot.x, 383), Vector2(27, 11), Color("#76cdc448"))


## Paint the cutoff in stage pixels. The paddle face stays under the forepaw’s
## existing contact point for the entire stroke, and the slot stays fixed to the cabinet.
func _draw_cutoff(travel: float) -> void:
	var hinge := PADDLE_HINGE
	var tip := hinge + Vector2(19, lerpf(-18.0, 12.0, travel))
	var mount := Rect2(hinge - Vector2(10, 25), Vector2(20, 50))
	draw_rect(Rect2(mount.position + Vector2(2, 2), mount.size), Color("#10161b"))
	draw_rect(mount, Color("#35444d"))
	draw_line(mount.position, mount.position + Vector2(mount.size.x, 0), Color("#8c9ca3"), 1)
	draw_rect(Rect2(hinge - Vector2(4, 17), Vector2(9, 34)), Color("#111a20"))
	for offset: float in [-21.0, 21.0]:
		draw_circle(hinge + Vector2(-5, offset), 1.5, Color("#a3afb2"), true, -1, true)
	draw_line(hinge + Vector2(0, 2), tip + Vector2(0, 2), Color("#11171b"), 7, true)
	draw_line(hinge, tip, Color("#5d707a"), 5, true)
	draw_line(hinge - Vector2(0, 1), tip - Vector2(0, 1), Color("#a2b2b9"), 1, true)
	draw_circle(hinge, 4.5, Color("#202c34"), true, -1, true)
	draw_circle(hinge, 2.4, Color("#6c7e87"), true, -1, true)

	# A broad ribbed tread and dark sidewall give the paw a flat surface to push.
	var tread := Rect2(tip - Vector2(9, 5), Vector2(18, 8))
	draw_rect(Rect2(tread.position + Vector2(0, 3), tread.size), Color("#483323"))
	draw_rect(tread, Color("#bd864c"))
	draw_line(tread.position, tread.position + Vector2(tread.size.x, 0), Color("#e1b783"), 1)
	for rib: float in [-5.0, 0.0, 5.0]:
		draw_line(tip + Vector2(rib, -3), tip + Vector2(rib, 1), Color("#765032"), 1)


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


## A reduced-motion choice uses one continuous wide shot, including when changed during Pause.
func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	_fit_room()


## Hold the cutoff close until WOLF finishes pressing it. The wide shot is ready as he leaves.
func _shot_weight() -> float:
	if reduced_motion:
		return 0.0
	return 1.0 - smoothstep(LIFT_PAW + 0.67, LEAVE_DOCK, elapsed)


## Frame the room in viewport units without moving gameplay marks. Keep the title in the dark
## wall area above the actors and update the doorway clip in normalized screen coordinates.
func _fit_room() -> void:
	super._fit_room()
	var fit := scale.x
	var screen_size := get_viewport_rect().size
	var wide_origin := position
	var wide_focus := (screen_size * 0.5 - wide_origin) / fit
	var close_focus := STALL_FOCUS
	var close_scale := fit * STALL_ZOOM
	if wide_origin.y < 0.0:
		close_scale = minf(close_scale, screen_size.y / STALL_MIN_HEIGHT)
		# As spare ceiling falls out of the frame, lower the view to keep the paw above captions.
		close_focus.y += minf(8.0, -wide_origin.y / fit * 0.12)
	_last_framing = _shot_weight()
	scale = Vector2.ONE * lerpf(fit, close_scale, _last_framing)
	var focus := wide_focus.lerp(close_focus, _last_framing)
	position = screen_size * 0.5 - focus * scale
	for axis in 2:
		var margin := screen_size[axis] - STAGE_SIZE[axis] * scale[axis]
		position[axis] = margin * 0.5 if margin > 0.0 else clampf(position[axis], margin, 0.0)
	var jamb := get_global_transform_with_canvas() * Vector2(_far_jamb_x(), 0.0)
	(material as ShaderMaterial).set_shader_parameter("jamb_screen_u", jamb.x / screen_size.x)
	$StoryMark.scale = Vector2.ONE * fit / scale
	var title_anchor := wide_origin + Vector2(623, 51) * fit
	if wide_origin.y < 0.0:
		title_anchor.y = screen_size.y * (51.0 / STAGE_SIZE.y)
	$StoryMark.position = (title_anchor - position) / scale


## Right side of the physical aperture in stage pixels; both the walk and the mask use it.
func _far_jamb_x() -> float:
	var door = $WorkshopPassage
	return (door.transform * door.MOUTH.end).x


## Return WOLF's planted feet in stage pixels. His approach bends into the opening, continues
## behind the near steel jamb, and ends once his body clears the opening.
func wolf_feet() -> Vector2:
	var travel := smoothstep(LEAVE_DOCK, REACH_EXIT, elapsed)
	var x := lerpf(PAD_X, _far_jamb_x() + WOLF_WIDTH * 0.78, travel)
	return Vector2(x, FLOOR - 30.0 * _passage_depth(x))


## The turn into depth begins one foreleg length ahead of the first threshold contact.
func _passage_depth(x: float) -> float:
	return smoothstep($WorkshopPassage.position.x - WOLF_WIDTH * 0.45, _far_jamb_x(), x)


## Camera perspective blends from the close dock shot into the adjoining room's actor scale.
func _body_scale_at(x: float) -> float:
	return lerpf(CLOSE_UP, 1.0, _passage_depth(x))


## The last 45 percent of the side painting lies forward of its planted actor origin.
## Expose the muzzle in stage pixels so door timing can be checked against actual entry.
func wolf_leading_x() -> float:
	var feet := wolf_feet()
	var facing := lerpf(-1.0, 1.0, smoothstep(TURN_AWAY, LEAVE_DOCK, elapsed))
	return feet.x + 0.45 * WOLF_WIDTH * _body_scale_at(feet.x) * facing


## The rear edge of WOLF’s painted body has cleared the far jamb in stage pixels.
func wolf_cleared_exit() -> bool:
	var feet := wolf_feet()
	return feet.x - 0.55 * WOLF_WIDTH * _body_scale_at(feet.x) >= _far_jamb_x()


## Lift the ear and eye, lean into the cutoff, then pivot and leave the pad.
func _draw_docked_wolf() -> void:
	var rise := smoothstep(RADIO_ON + 0.2, LIFT_PAW - 0.3, elapsed)
	var turn := smoothstep(TURN_AWAY, LEAVE_DOCK, elapsed)
	var feet := wolf_feet()
	var body_scale := _body_scale_at(feet.x)
	var facing_scale := lerpf(1.0, -1.0, turn)
	# A narrow but nonzero profile avoids a disappearing frame as he pivots.
	if absf(facing_scale) < 0.24:
		facing_scale = 0.24 if facing_scale >= 0 else -0.24
	var paw := smoothstep(LIFT_PAW, LIFT_PAW + 0.3, elapsed) * (1.0 - smoothstep(LIFT_PAW + 0.62, TURN_AWAY, elapsed))
	var stride := sin((feet.x - PAD_X) * GAIT_RADIANS_PER_PIXEL) * 5.0
	draw_wolf(feet, Vector2(facing_scale, 1) * body_scale, 1.0 - rise,
			0.0, 0.0, stride, paw, smoothstep(RADIO_ON + 0.15, RADIO_ON + 0.45, elapsed), 0.0,
			paddle_down())
