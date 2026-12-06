extends "res://scenes/greybox_room.gd"
## Silent observer's view of the dock. The camera follows WOLF until he clears the doorway.

signal finished

const ChargingStall := preload("res://scenes/charging_stall.gd")

enum Beat { DOCKED, ORDER, REFUSE, TURN, LEAVE, AT_EXIT }

## Cues are seconds after entry. The spoken order finishes before the paw reaches the switch.
const TITLE_END := 2.5
const REASSURE := 3.0
const RADIO_CUE_SECONDS := 4.4
const REPAIR_LINES := ["Your charge keeps cutting out. Let me reseat this contact.", "Power's back. Fault log shows a blocked command.", "Lethal force. Target: council chair. Signed by the Director.", "She has the votes to block my appointment.", "Delete that log. You're the only one who's seen it.", "I'll warn her. There's a radio in the workshop."]
const DIRECTOR_REPLY := 3
const FINISH_CHECK := REASSURE + 6 * RADIO_CUE_SECONDS
const CLEAR_BAY := FINISH_CHECK + 3.9
const RADIO_ON := CLEAR_BAY + 1.0
## The second spoken repair cue is when the engineer opens the target record.
const RECORD_REVEAL := REASSURE + RADIO_CUE_SECONDS
const RADIO_LINES := ["The engineer's going for the radio.", "If the council hears about this, I'm finished.", "WOLF. Kill the engineer."]
const LIFT_PAW := RADIO_ON + RADIO_CUE_SECONDS * 3
## The final radio cue starts the bolt stroke. The motor waits for the pin to clear.
const RELEASE_START := LIFT_PAW - RADIO_CUE_SECONDS
const BOLT_CLEAR := RELEASE_START + 0.75
const MOTOR_START := BOLT_CLEAR + 0.35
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
const STALL_FOCUS := Vector2(356, 286)
const STALL_ZOOM := 1.74
## On a wide phone the close shot needs this much height to include both the cage lamp
## and far rail at y=145, with caption space below his planted paw at y=375.
const STALL_MIN_HEIGHT := 306.0
## The work insert frames the engineer's hands and the case at floor level. Its lower
## center leaves caption space beneath the tools on the 932×430 landscape phone.
const REPAIR_FOCUS := Vector2(451, 333)
const REPAIR_ZOOM := 1.85
const REPAIR_MIN_HEIGHT := 272.0
## Painted pieces from the archived dock set. Its gate, induction deck and near jamb
## remain separate so animation can pass behind the mesh, across the pad and into the doorway.
@export var service_pose: Texture2D
@export var stall: ChargingStall
@export var switch_plate: Texture2D
@export var lamp_pool: Texture2D
## Stage coordinates of the refusal paddle and the wireless pad’s indicator.
## Atlas regions in pixels from the archived painted breaker. The grip ends at the paw mark.
const SWITCH_FACE := Rect2(210, 293, 40, 77)
const SWITCH_WELL := Rect2(71, 64, 50, 100)
const SWITCH_ARM := Rect2(72, 78, 46, 76)
## Centre of the light diffuser under the service roof, in bay pixels.
const STALL_LAMP := Vector2(329, 220)
## The receiver sits at WOLF's eye level, just left of the service post.
const CALL_SCREEN := Rect2(122, 244, 74, 46)

const PAD_INDICATOR := Vector2(464, 363)

var beat := Beat.DOCKED
var elapsed := 0.0
var ended := false
var reduced_motion := false
var _last_framing := -1.0
var _work_light := 0.0
var _carrier := 0.0
var _voice := 0.0
## Cache PCM once because AudioStreamWAV.data returns a copy. The scene clock also
## drives the muted and paused performances, independent of the output mixer.
@onready var repair_pcm: PackedByteArray = _speech_pcm($EngineerVoice)
@onready var order_pcm: PackedByteArray = _speech_pcm($Intercom)


## Follow the autonomous performance. The actor never waits
## for a command to wake, refuse, or walk. Scene handoff emits exactly once.
func _physics_process(delta: float) -> void:
	if ended:
		return
	var previous_time := elapsed
	var previous_cut := paddle_down()
	var previous_gap: float = $WorkshopPassage.openness
	elapsed = minf(REACH_EXIT, elapsed + delta)
	if previous_time < REASSURE and elapsed >= REASSURE:
		$EngineerVoice.play()
	# The charging winding falls out of the room tone once WOLF leaves the pad.
	var room_tone: AudioStreamPlayer = $RoomTone
	room_tone.volume_db = move_toward(room_tone.volume_db, 0.0 if pad_charging() else -3.0, delta * 7.5)
	# Travel is timed to his approach. The pocket is clear before his nose reaches the jamb.
	var service_gap := smoothstep(CLEAR_BAY - 2.1, CLEAR_BAY - 1.35, elapsed) * (1.0 - smoothstep(CLEAR_BAY, RADIO_ON - 0.35, elapsed))
	$WorkshopPassage.openness = service_gap + smoothstep(LEAVE_DOCK + 0.45, LEAVE_DOCK + 1.35, elapsed)
	if previous_gap == 0.0 and $WorkshopPassage.openness > 0.0:
		$DoorDrive.play()
	if previous_time < BOLT_CLEAR and elapsed >= BOLT_CLEAR:
		$GateLatch.play()
	if previous_time < MOTOR_START and elapsed >= MOTOR_START:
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
	if beat == Beat.AT_EXIT:
		ended = true
		finished.emit()
		return
	var feet := wolf_feet()
	$TravelAudio.track((feet.x - PAD_X) * GAIT_RADIANS_PER_PIXEL)
	_update_exposure()
	if not is_equal_approx(_last_framing, _shot_weight()) or (not reduced_motion and elapsed >= REASSURE + DIRECTOR_REPLY * RADIO_CUE_SECONDS - 0.9 and elapsed < FINISH_CHECK):
		_fit_room()
	queue_redraw()


## The cutoff reaches the contact at mid-stroke. Its handle, channel lamp and relay share it.
func paddle_down() -> float:
	return smoothstep(LIFT_PAW + 0.29, LIFT_PAW + 0.53, elapsed)


## The wireless pad powers WOLF only while he overlaps its marked footprint.
func pad_charging() -> bool:
	return wolf_feet().x <= 472.0


## The file handoff and reflected light follow the paused bay clock. Stow the reader before
## the inspector stands so its lid and screen do not disappear between poses.
func _update_exposure() -> void:
	var settle_back := smoothstep(FINISH_CHECK - 1.5, FINISH_CHECK - 0.85, elapsed)
	var pick_up := smoothstep(RECORD_REVEAL - 0.28, RECORD_REVEAL + 0.56, elapsed)
	var file_lift := pick_up * (1.0 - settle_back)
	var screen_light := smoothstep(RECORD_REVEAL - 0.1, RECORD_REVEAL + 0.18, elapsed) * (1.0 - settle_back)
	var lid_open := 1.0 - smoothstep(FINISH_CHECK - 0.85, FINISH_CHECK - 0.46, elapsed)
	# The reader passes behind the kneeling glove. After the case is stowed it sits on
	# the nearer floor plane, hiding passing boots and paws behind its front edge.
	$FieldKit.show_behind_parent = elapsed < FINISH_CHECK - 0.35
	$FieldKit.pose(file_lift, screen_light, lid_open)
	_work_light = smoothstep(0.25, 1.18, elapsed)
	_carrier = 1.0 if beat >= Beat.ORDER and paddle_down() < 0.5 else 0.0
	_voice = 0.0
	if _carrier > 0 and $Intercom.playing:
		var cue_time := fmod(elapsed - RADIO_ON, RADIO_CUE_SECONDS)
		_voice = smoothstep(0.0, 0.18, cue_time) * (1.0 - smoothstep(2.6, 3.2, cue_time))
	var feed: Sprite2D = $DirectorFeed
	var strength := call_strength()
	feed.visible = strength > 0.0
	feed.modulate.a = strength
	if feed.visible:
		var order := elapsed >= RADIO_ON
		var voice_time := elapsed - (RADIO_ON if order else REASSURE)
		var talking := order or floori(voice_time / RADIO_CUE_SECONDS) in [DIRECTOR_REPLY, DIRECTOR_REPLY + 1]
		var jaw := _speech_level(order_pcm if order else repair_pcm, voice_time) if talking else 0.0
		(feed.material as ShaderMaterial).set_shader_parameter("jaw", jaw)
	var exposure: ShaderMaterial = $Exposure.material
	exposure.set_shader_parameter("lamp_px", STALL_LAMP)
	exposure.set_shader_parameter("work_light", _work_light)
	exposure.set_shader_parameter("speaker", _carrier * 0.24 + _voice * 0.76)
	exposure.set_shader_parameter("charger", 1.0 if pad_charging() else 0.0)
	exposure.set_shader_parameter("passage", $WorkshopPassage.openness)
	var title_alpha := smoothstep(0.14, 0.52, elapsed) * (1.0 - smoothstep(TITLE_END - 0.6, TITLE_END, elapsed))
	$StoryMark.modulate.a = title_alpha
	$StoryMark.visible = title_alpha > 0.0


## The jaw clock counts 16-bit mono frames at 22.05 kHz. A stereo or 44.1 kHz
## reimport would move the mouth on the wrong part of the line, so reject it here.
func _speech_pcm(player: AudioStreamPlayer) -> PackedByteArray:
	var stream := player.stream as AudioStreamWAV
	var usable := stream != null and not stream.stereo and stream.format == AudioStreamWAV.FORMAT_16_BITS and is_equal_approx(stream.mix_rate, 22050.0)
	if not usable:
		push_error("%s speech must be 16-bit mono 22.05 kHz WAV so the mouth matches the line." % player.name)
		return PackedByteArray()
	return stream.data


## Measure a 36 ms window of mono 22.05 kHz speech. Silence closes the lips,
## while stressed vowels lower the jaw even when Dialogue volume is turned down.
func _speech_level(pcm: PackedByteArray, seconds: float) -> float:
	var start := maxi(0, floori(seconds * 22050)) * 2
	var peak := 0
	for offset in range(start, mini(start + 1588, pcm.size() - 1), 18):
		peak = maxi(peak, absi(pcm.decode_s16(offset)))
	return smoothstep(350.0, 7500.0, float(peak))


## Display the spoken line through the refusal, then clear the frame for the exit.
func update_prompt(prompt: RoomPrompt) -> void:
	var speech := ""
	if beat in [Beat.ORDER, Beat.REFUSE]:
		var cue := clampi(floori((elapsed - RADIO_ON) / RADIO_CUE_SECONDS), 0, RADIO_LINES.size() - 1)
		speech = RADIO_LINES[cue]
	if elapsed >= REASSURE and elapsed < FINISH_CHECK:
		var cue := clampi(floori((elapsed - REASSURE) / RADIO_CUE_SECONDS), 0, REPAIR_LINES.size() - 1)
		prompt.present("", REPAIR_LINES[cue], caption_size, "DIRECTOR" if cue in [DIRECTOR_REPLY, DIRECTOR_REPLY + 1] else "ENGINEER")
	else:
		prompt.present("", speech, caption_size)


## Stage the machinery behind the actor and the cage mesh in front of him.
func _draw() -> void:
	var shut := paddle_down()
	_draw_set(shut)
	stall.draw_end_gate(self, gate_openness())
	_draw_docked_wolf()
	stall.draw_service_side(self)
	stall.draw_latch(self, bolt_release(), gate_openness())
	if elapsed < CLEAR_BAY:
		var travel := clampf((elapsed - FINISH_CHECK) / (CLEAR_BAY - FINISH_CHECK), 0.0, 1.0)
		var x := lerpf(487.0, 916.0, smoothstep(0.0, 1.0, travel))
		if elapsed < FINISH_CHECK - 0.35:
			_draw_service_check(x)
		else:
			draw_engineer(Vector2(x, FLOOR + 8), 1.0, (x - 487.0) * 0.085)


## Keep the inspector's glove on the hand tool until they turn to take the reader. The
## near glove crosses the lower left corner of the reader, leaving the file face visible.
func _draw_service_check(x: float) -> void:
	var turn := smoothstep(RECORD_REVEAL - 0.65, RECORD_REVEAL - 0.08, elapsed)
	var around := sin(PI * turn)
	var check_height := 82.0 + sin(elapsed * 3.0) * (1.0 - turn) - around * 3.0
	var check_size := service_pose.get_size() * (check_height / service_pose.get_height())
	var facing := (1.0 if turn >= 0.5 else -1.0) * (1.0 - around * 0.33)
	var feet := Vector2(x + 6.0 * turn, FLOOR + 8)
	if turn < 0.5:
		# These landmarks match the near glove in the 291x283 kneeling painting.
		var glove := feet + Vector2(-0.19 * check_size.x, -0.22 * check_height)
		var working := sin(elapsed * 8.0)
		var tip := glove + Vector2(-26, -7 + working * 1.5)
		draw_line(glove, tip, Color("#566773"), 2.4, true)
		draw_line(glove + Vector2(-4, -1), tip, Color("#b7c7cb"), 1.05, true)
		draw_line(tip + Vector2(0, 1), tip + Vector2(-4, -1.5), Color("#afb9b8"), 2.9, true)
	draw_set_transform(feet, 0, Vector2(facing, 1))
	draw_texture_rect(service_pose, Rect2(Vector2(-check_size.x * 0.5, -check_height), check_size), false)
	draw_set_transform(Vector2.ZERO)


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

	stall.draw_interior(self)
	# The roof light and its falloff trace the fitting painted just under the track.
	draw_line(STALL_LAMP - Vector2(31, 0), STALL_LAMP + Vector2(31, 0), Color("#203039").lerp(Color("#bfe6f5"), _work_light), 2)
	_draw_light(STALL_LAMP + Vector2(0, 3), Vector2(162, 69), Color(0.63, 0.84, 0.96, 0.36 * _work_light))
	_draw_light(Vector2(349, 378), Vector2(177, 16), Color(0.56, 0.86, 0.94, 0.23 * _work_light))

	_draw_call_screen()
	_draw_cutoff(shut)
	var pilot := PAD_INDICATOR + Vector2(1, -6)
	if pad_charging():
		# The service pilot recovers when the engineer seats the contact.
		var fixed_contact := smoothstep(RECORD_REVEAL - 1.0, RECORD_REVEAL - 0.5, elapsed)
		var pilot_color := Color("#ca8345").lerp(Color("#98efdc"), fixed_contact)
		_draw_light(Vector2(365, 376), Vector2(142, 19), Color("#69dfcc66"))
		draw_line(Vector2(298, 379), Vector2(443, 379), Color("#98efdc"), 2.0, true)
		draw_line(pilot + Vector2(-4, 0), pilot + Vector2(4, 0), pilot_color, 2.0, true)
		_draw_light(pilot, Vector2(24, 14), Color("#69dfcc80"))
		_draw_light(Vector2(pilot.x, 383), Vector2(27, 11), Color("#76cdc448"))


## Show the Director during the earlier exchange and again on the private order.
## The second connection stays live until the paddle breaks contact.
func call_strength() -> float:
	var reply := REASSURE + DIRECTOR_REPLY * RADIO_CUE_SECONDS
	var engineer_reply := REASSURE + (DIRECTOR_REPLY + 2) * RADIO_CUE_SECONDS
	var first_call := smoothstep(reply - 0.35, reply + 0.2, elapsed) * (1.0 - smoothstep(engineer_reply, engineer_reply + 0.4, elapsed))
	var order_call := smoothstep(RADIO_ON - 0.35, RADIO_ON + 0.2, elapsed) * (1.0 - smoothstep(0.40, 0.55, paddle_down()))
	return maxf(first_call, order_call)


## Fit the caller inside the receiver bezel. The same light spills onto its steel surround.
func _draw_call_screen() -> void:
	var strength := call_strength()
	draw_texture_rect_region(stall.lower_rail, CALL_SCREEN.grow(4), stall.CATCHER)
	draw_rect(CALL_SCREEN.grow(2), Color("#10171c"))
	draw_rect(CALL_SCREEN, Color("#19262b"))
	if strength > 0.0:
		_draw_light(CALL_SCREEN.get_center(), CALL_SCREEN.size * 1.5, Color(0.37, 0.69, 0.76, 0.16 * strength))


## Composite the painted cabinet, dark recess and moving steel arm from the same atlas.
## The fixed cross-pin holds its position as the grip travels from y=316 to y=346.
func _draw_cutoff(travel: float) -> void:
	draw_texture_rect(switch_plate, SWITCH_FACE, false)
	var atlas_scale := SWITCH_FACE.size / switch_plate.get_size()
	var recess := Rect2(SWITCH_FACE.position + SWITCH_WELL.position * atlas_scale, SWITCH_WELL.size * atlas_scale)
	draw_texture_rect_region(switch_plate, recess, Rect2(78, 65, 37, 12))
	# An extension bracket lets the paddle project into the stall, clear of the cabinet.
	draw_texture_rect_region(switch_plate, Rect2(240, 301, 30, 7), Rect2(1, 230, 175, 23))
	var arm := Rect2(Vector2(255, 302), Vector2(18, lerpf(16.0, 47.0, travel)))
	draw_texture_rect_region(switch_plate, arm, SWITCH_ARM)


## The Director releases the stall during his final radio command. WOLF has a clear
## path before he decides to silence the intercom.
func gate_openness() -> float:
	return smoothstep(MOTOR_START, LIFT_PAW - 0.55, elapsed)


## Fraction of the deadbolt withdrawn from the keeper, independent of door angle.
func bolt_release() -> float:
	return smoothstep(RELEASE_START, BOLT_CLEAR, elapsed)


## Fit the shared radial falloff to a light or reflection in stage pixels.
func _draw_light(center: Vector2, extent: Vector2, tint: Color) -> void:
	draw_texture_rect(lamp_pool, Rect2(center - extent * 0.5, extent), false, tint)


## A reduced-motion choice uses one continuous wide shot, including when changed during Pause.
func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	_fit_room()


## Ease into the file when the dialogue names its subject, and back out before the engineer
## stands. The second close shot belongs to WOLF reaching the cutoff. Both use the scene clock.
func _shot_weight() -> float:
	if reduced_motion:
		return 0.0
	if elapsed < FINISH_CHECK:
		var lean_in := smoothstep(RECORD_REVEAL - 0.8, RECORD_REVEAL, elapsed)
		return lean_in * (1.0 - smoothstep(FINISH_CHECK - 1.8, FINISH_CHECK - 0.35, elapsed))
	return smoothstep(CLEAR_BAY - 0.35, RADIO_ON + 1.35, elapsed) * (1.0 - smoothstep(LIFT_PAW + 0.85, LEAVE_DOCK + 0.45, elapsed))


## Frame the room in viewport units without moving gameplay marks. Keep the title in the dark
## wall area above the actors and update the doorway clip in normalized screen coordinates.
func _fit_room() -> void:
	super._fit_room()
	var screen_size := get_viewport_rect().size
	# The wide fit bails out on a zero-size window. Dividing by that size would
	# push NaN into the doorway mask and the title scale.
	if screen_size.x < 1.0 or screen_size.y < 1.0 or scale.x <= 0.0:
		return
	var fit := scale.x
	var wide_origin := position
	var wide_focus := (screen_size * 0.5 - wide_origin) / fit
	var inspecting := elapsed < FINISH_CHECK
	var close_focus := REPAIR_FOCUS if inspecting else STALL_FOCUS
	if inspecting:
		# Follow the engineer’s attention from the raised reader to the caller,
		# then give the departing engineer the frame during their final line.
		var reply := REASSURE + DIRECTOR_REPLY * RADIO_CUE_SECONDS
		var call_frame := smoothstep(reply - 0.9, reply + 0.5, elapsed) * (1.0 - smoothstep(reply + 8.5, reply + 10.0, elapsed))
		close_focus = close_focus.lerp(Vector2(215, 273), call_frame)
	var close_scale := fit * (REPAIR_ZOOM if inspecting else STALL_ZOOM)
	if wide_origin.y < 0.0:
		close_scale = minf(close_scale, screen_size.y / (REPAIR_MIN_HEIGHT if inspecting else STALL_MIN_HEIGHT))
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
	var title_anchor := wide_origin + Vector2(270, 32) * fit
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
