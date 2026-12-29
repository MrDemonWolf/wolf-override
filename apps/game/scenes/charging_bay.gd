extends "res://scenes/greybox_room.gd"
## Silent observer's view of the dock. The camera follows WOLF until he clears the doorway.

signal finished

const ChargingStall := preload("res://scenes/charging_stall.gd")
const Passage := preload("res://scenes/workshop_passage.gd")

enum Beat { DOCKED, ORDER, REFUSE, LEAVE, AT_EXIT }

# Cues are seconds after entry. The spoken order finishes before the paw reaches the switch.
## Seconds after entry when the in-story title has faded out.
const TITLE_END := 2.5
## Keep the mark within the middle 36% of the 960 px stage.
const TITLE_SCALE := 0.64
## Seconds after entry when the engineer's first line starts, half a second after the title clears.
const REASSURE := 3.0
## Length of each line's slot in bay-engineer.wav and bay-radio.wav: the Kokoro lines are
## padded to 4.4 s each (manifest entry opening-bay-intercom). Captions, the Director's portraits and the camera
## find the current line by dividing time by this; opening_test.gd checks both files still match.
const RADIO_CUE_SECONDS := 4.4
## The repair call, one slot each in bay-engineer.wav.
const REPAIR_LINES := ["Okay. I’ll wait.", "Ready?", "There. Let’s see what knocked it out.", "Close the log.", "You sent this to W.O.L.F?", "Yes.", "Why her?", "She has the votes to stop my appointment. Delete it."]
## Cue indices spoken by the Director, alternating with the engineer.
const DIRECTOR_REPLY := 3
const DIRECTOR_CUES := [DIRECTOR_REPLY, 5, 7]
## Seconds after entry when the Director first answers on the receiver.
const DIRECTOR_REPLY_AT := REASSURE + DIRECTOR_REPLY * RADIO_CUE_SECONDS
## The last of the eight repair lines ends and the engineer gets up from the case. GDScript
## constants cannot call REPAIR_LINES.size(), so opening_test.gd checks the count.
const FINISH_CHECK := REASSURE + 8 * RADIO_CUE_SECONDS
## Start the walk outside the far edge of the grille, beside the latched kit.
const STAND_X := ChargingStall.FAR_X + 47.0
## Take the handle after the lid latches, before the first walking step.
const TAKE_CASE := FINISH_CHECK - 0.35
@export var carry_sheet: Texture2D
## Hold on the lifting pose for a quarter second after the final line.
const FIRST_STEP := FINISH_CHECK + 0.25
const CLEAR_BAY := FINISH_CHECK + 3.9
## WOLF lies alone in the quiet bay for one second before the radio order.
const RADIO_ON := CLEAR_BAY + 1.0
## The engineer opens the target record after WOLF returns to the contact.
const RECORD_REVEAL := REASSURE + 2 * RADIO_CUE_SECONDS
## The radio order, one slot each in bay-radio.wav.
const RADIO_LINES := ["W.O.L.F. Kill the engineer."]
## WOLF lifts his paw to the cutoff as the single radio cue ends (count checked
## in opening_test.gd like FINISH_CHECK).
const LIFT_PAW := RADIO_ON + RADIO_CUE_SECONDS
## The final radio cue starts the bolt stroke. The motor waits for the pin to clear.
const RELEASE_START := LIFT_PAW - RADIO_CUE_SECONDS
## The crossbolt's stroke out of its keeper takes 0.75 s, matching the synthesized latch cue.
const BOLT_CLEAR := RELEASE_START + 0.75
## The grille motor starts 0.35 s after the pin clears, so the latch and the drive are heard apart.
const MOTOR_START := BOLT_CLEAR + 0.35
## WOLF replants his paw before walking forward. Cues are in seconds.
const PAW_DOWN := LIFT_PAW + 1.35
const LEAVE_DOCK := PAW_DOWN + 0.35
## His eased walk from the pad until his body clears the far jamb, about 625 px.
const REACH_EXIT := LEAVE_DOCK + 3.55
## A diagonal paw pair swaps support every 36 world pixels crossed in the bay.
const TROT_LENGTH := 72.0
## Feet positions in the bay's 960x540 framing. The close shot makes the cutoff legible.
const FLOOR := 375.0
## Align the planted stance to the grip on the cabinet extension.
const GRIP_X := 264.0
const PAD_X := GRIP_X - PAW_TARGET.x
## Four full strides put the tail clear of the gate before he pivots.
const PIVOT_X := PAD_X + TROT_LENGTH * 4.0
const PIVOT_AT := LEAVE_DOCK + 1.7
## WOLF brakes onto his paws for 0.4 seconds in the clear aisle, then pushes off.
const PIVOT_PLANT := PIVOT_AT - 0.22
const PIVOT_PUSH := PIVOT_AT + 0.18
## Where the engineer kneels at the open case, in front of the cage's right end, in bay pixels.
const KNEEL_X := 487.0
## The upright kneeling pose reaches 60% of standing height.
const KNEEL_HEIGHT := ENGINEER_HEIGHT * 0.60
## The first composition fits the charging strip above his ears and the switch beside his paw.
const STALL_FOCUS := Vector2(333, 309)
const STALL_ZOOM := 2.1
## On a wide phone the close shot needs this much height to include both the cage lamp
## and crossbar at y=208, with caption space below his planted paw at y=375.
const STALL_MIN_HEIGHT := 260.0
## The work insert frames the engineer's hands and the case at floor level. Its lower
## center leaves caption space beneath the tools on the 932×430 landscape phone.
const REPAIR_FOCUS := Vector2(409, 343)
const REPAIR_ZOOM := 2.95
## At 16:9 this wider repair framing leaves room beyond WOLF's resting muzzle and the case.
const REPAIR_WAIT_ZOOM := 2.30
const REPAIR_MIN_HEIGHT := 184.0
## Painted pieces from the archived dock set. Its gate, induction deck and near jamb
## remain separate so animation can pass behind the mesh, across the pad and into the doorway.
@export var director_idle: Texture2D
@export var director_speaking: Texture2D
@export var director_listening: Texture2D
## Source rectangles share the boot baseline. A single scale keeps head size
## consistent as the engineer leans down, turns and picks up the reader.
const REST := Rect2(238, 4, 364, 503)
const PRESS := Rect2(910, 14, 462, 493)
const READ := Rect2(194, 521, 416, 490)
const PICKUP := Rect2(863, 558, 520, 453)
const POSE_SCALE := KNEEL_HEIGHT / REST.size.y
const KNEE_LINE := FLOOR + 8.0
## Tip of the extended index finger measured from PRESS's top left.
const FINGER := Vector2(5, 148)
const SERVICE_TAB := Vector2(452, KNEE_LINE - (PRESS.size.y - FINGER.y) * POSE_SCALE)

@export var service_pose: Texture2D
@export var service_port: Texture2D
@export var stall: ChargingStall
@export var switch_plate: Texture2D
@export var lamp_pool: Texture2D
## Inboard cutoff housing in local bay pixels, clear of the exit.
const SWITCH_FACE := Rect2(225, 326, 26, 49)
## Atlas regions in pixels from the archived painted breaker. The grip ends at the paw mark.
const SWITCH_WELL := Rect2(71, 64, 50, 100)
const SWITCH_ARM := Rect2(72, 78, 46, 76)
## Centre of the light diffuser under the service roof, in bay pixels.
const STALL_LAMP := Vector2(329, 220)
## Inset the feed inside the painted cabinet opening, above its speaker strip.
const CALL_SCREEN := Rect2(149, 270, 42, 34)
## The wireless pad's indicator in bay pixels; its pilot lamp sits just above, and the pilot's
## reflection on the wet deck below. bay_exposure.gdshader receives the reflection point.
const PAD_INDICATOR := Vector2(464, 363)
const PILOT := PAD_INDICATOR + Vector2(1, -6)
const PILOT_REFLECTION := PAD_INDICATOR + Vector2(1, 20)
## The trailing paw clears the 443 px strip end 16 px behind the feet origin.
const PAD_RELEASE_X := 459.0
## The two ceiling practicals painted on the dock plate (dock-mid.png), as bay x. The fittings
## drawn in _draw_set() and the dock_lamps.gdshader wash both use them.
const LAMP_X := Vector2(126, 578)
## Align the near reflection with the left pane at the wide shot's viewing angle.
const PANE_REFLECTION_REST_X := 48.0

var beat := Beat.DOCKED
var elapsed := 0.0
var ended := false
var reduced_motion := false
var _low_power := false
var _pane_reflection_x := PANE_REFLECTION_REST_X
var _work_light := 0.0
var _carrier := 0.0
var _voice := 0.0
## Cache PCM once because AudioStreamWAV.data returns a copy. The scene clock also
## drives the muted and paused performances, independent of the output mixer.
@onready var repair_pcm: PackedByteArray = $EngineerVoice.stream.data


## Fit the Director's feed to the receiver bezel, hand the lamp positions to the dock shader and
## let the kneeling engineer paint on their own layer above the field kit.
func _ready() -> void:
	var exposure: ShaderMaterial = $Exposure.material
	exposure.set_shader_parameter("lamp_px", STALL_LAMP)
	exposure.set_shader_parameter("pilot_px", PILOT_REFLECTION)
	super()
	var feed: Sprite2D = $DirectorFeed
	feed.position = CALL_SCREEN.get_center()
	# Keep the portrait proportions by cropping the empty sides of each 300×170 cel.
	var source := feed.texture.get_size()
	var crop := CALL_SCREEN.size * (source.y / CALL_SCREEN.size.y)
	feed.region_enabled = true
	feed.region_rect = Rect2((source - crop) * 0.5, crop)
	feed.scale = Vector2.ONE * (CALL_SCREEN.size.y / source.y)
	($PaintedDock.material as ShaderMaterial).set_shader_parameter("lamps_x", LAMP_X)
	$Inspector.draw.connect(_draw_service_check)


## Enlarge the order's native labels in step with dialogue. Their stack reflows inside
## the glass, so the record and the charging bay keep their framing.
func set_large_captions(enabled: bool) -> void:
	super(enabled)
	# Font sizes in source slate pixels. The status and sender run wider than the
	# name, so their largest sizes must fit the glass's 198 px of usable width.
	var sizes := PackedInt32Array([21, 21, 28, 21] if enabled else [18, 16, 21, 17])
	for index in sizes.size():
		var label: Label = $Order/Text.get_child(index)
		label.add_theme_font_size_override("font_size", sizes[index])


## Follow the autonomous performance. The actor never waits
## for a command to wake, refuse, or walk. Scene handoff emits exactly once.
func _physics_process(delta: float) -> void:
	if ended:
		return
	var previous_time := elapsed
	var previous_cut := paddle_down()
	var previous_gap: float = $WorkshopPassage.openness
	elapsed = minf(REACH_EXIT, elapsed + delta)
	# The charging winding falls out of the room tone once WOLF leaves the pad.
	var room_tone: AudioStreamPlayer = $RoomTone
	room_tone.volume_db = move_toward(room_tone.volume_db, 0.0 if pad_charging() else -3.0, delta * 7.5)
	# Travel is timed to his approach. The pocket is clear before his nose reaches the jamb.
	var service_gap := smoothstep(FINISH_CHECK + 0.85, FINISH_CHECK + 1.55, elapsed) * (1.0 - smoothstep(CLEAR_BAY, RADIO_ON - 0.35, elapsed))
	$WorkshopPassage.openness = service_gap + smoothstep(LEAVE_DOCK + 0.45, LEAVE_DOCK + 1.35, elapsed)
	if previous_gap == 0.0 and $WorkshopPassage.openness > 0.0:
		$DoorDrive.play()
	# Kokoro renders, one 4.4 s slot per caption, so the mouth and the words stay together.
	if previous_time < REASSURE and elapsed >= REASSURE:
		$EngineerVoice.play()
	if previous_time < RADIO_ON and elapsed >= RADIO_ON:
		$Intercom.play()
	if previous_time < RELEASE_START and elapsed >= RELEASE_START:
		$GateLatch.play()
	if previous_time < MOTOR_START and elapsed >= MOTOR_START:
		$GateDrive.play()
	if previous_cut < 0.5 and paddle_down() >= 0.5:
		$Cutoff.play()
	# The file peaks at -6 dBFS, so -8 dB on the player sits near the boot and the latch.
	# CC0, credited in the game and on the website; it plays once and does not loop.
	if previous_time < LIFT_PAW and elapsed >= LIFT_PAW:
		$Refusal.play()
	if elapsed >= REACH_EXIT:
		beat = Beat.AT_EXIT
	elif elapsed >= LEAVE_DOCK:
		beat = Beat.LEAVE
	elif elapsed >= LIFT_PAW:
		beat = Beat.REFUSE
	elif elapsed >= RADIO_ON and beat == Beat.DOCKED:
		beat = Beat.ORDER
	if beat == Beat.AT_EXIT:
		ended = true
		finished.emit()
		return
	var feet := wolf_feet()
	$TravelAudio.track(contact_phase(_paw_cycle(feet.x), true))
	$Footfalls.track(boot_phase(_engineer_exit_x() - STAND_X))
	redraw_if_changed([elapsed])


## Update the camera and shader once per drawn frame, even when several physics ticks ran.
func _redraw_stage() -> void:
	_update_exposure()
	_fit_room()
	super()
	$Inspector.queue_redraw()


## The cutoff reaches the contact at mid-stroke. Its handle, channel lamp and relay share it.
func paddle_down() -> float:
	return smoothstep(LIFT_PAW + 0.29, LIFT_PAW + 0.53, elapsed)


## The wireless pad powers WOLF only while he overlaps its marked footprint.
func pad_charging() -> bool:
	return wolf_feet().x <= PAD_RELEASE_X


## The file handoff and reflected light follow the paused bay clock. Stow the reader before
## the inspector stands so its lid and screen do not disappear between poses.
func _update_exposure() -> void:
	var settle_back := smoothstep(FINISH_CHECK - 1.5, FINISH_CHECK - 0.85, elapsed)
	var pick_up := smoothstep(RECORD_REVEAL - 0.08, RECORD_REVEAL + 0.56, elapsed)
	var file_lift := pick_up * (1.0 - settle_back)
	var screen_light := smoothstep(RECORD_REVEAL - 0.1, RECORD_REVEAL + 0.18, elapsed) * (1.0 - settle_back)
	var lid_open := 1.0 - smoothstep(FINISH_CHECK - 0.85, FINISH_CHECK - 0.46, elapsed)
	# The carrying cels include the handle and box, so the floor kit yields once.
	$FieldKit.visible = elapsed < TAKE_CASE
	$FieldKit.pose(_reader_in_hand(), screen_light, lid_open)
	# The record stays readable through the call and closes with the case.
	$Order.modulate.a = smoothstep(0.5, 1.0, file_lift)
	$Order.visible = $Order.modulate.a > 0.02
	_work_light = smoothstep(0.25, 1.18, elapsed)
	_carrier = 1.0 if beat >= Beat.ORDER and paddle_down() < 0.5 else 0.0
	_voice = 0.0
	if _carrier > 0 and elapsed < LIFT_PAW:
		var cue_time := fmod(elapsed - RADIO_ON, RADIO_CUE_SECONDS)
		_voice = smoothstep(0.0, 0.18, cue_time) * (1.0 - smoothstep(2.6, 3.2, cue_time))
	var feed: Sprite2D = $DirectorFeed
	var strength := call_strength()
	feed.visible = strength > 0.0
	feed.modulate.a = strength
	if feed.visible:
		var voice_time := elapsed - REASSURE
		var cue := floori(voice_time / RADIO_CUE_SECONDS)
		# The draft PCM drives the poses silently until recorded performances are available.
		var portrait := director_listening
		if cue in DIRECTOR_CUES:
			portrait = director_speaking if _speech_level(repair_pcm, voice_time) > 0.55 else director_idle
		if feed.texture != portrait:
			feed.texture = portrait
	var exposure: ShaderMaterial = $Exposure.material
	exposure.set_shader_parameter("work_light", _work_light)
	exposure.set_shader_parameter("speaker", _carrier * 0.24 + _voice * 0.76)
	exposure.set_shader_parameter("charger", 1.0 if pad_charging() else 0.0)
	exposure.set_shader_parameter("passage", $WorkshopPassage.openness)
	var title_alpha := smoothstep(0.14, 0.52, elapsed) * (1.0 - smoothstep(TITLE_END - 0.6, TITLE_END, elapsed))
	$StoryMark.modulate.a = title_alpha
	$StoryMark.visible = title_alpha > 0.0


## Measure a 36 ms window of mono 22.05 kHz speech. Silence closes the lips,
## and voiced sounds pick the speaking portrait.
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
		prompt.present(REPAIR_LINES[cue], caption_size, "DIRECTOR" if cue in DIRECTOR_CUES else "ENGINEER")
	else:
		prompt.present(speech, caption_size)


## Draw the cage and departing engineer in bay pixels. The kneeling pose draws
## separately above the reader so the glove can cover its edge.
func _draw() -> void:
	var shut := paddle_down()
	_draw_set(shut)
	stall.draw_end_gate(self, gate_openness())
	_draw_docked_wolf()
	stall.draw_service_side(self, _pane_reflection_x)
	stall.draw_latch(self, bolt_release(), gate_openness())
	_draw_service_hatch()
	if elapsed >= TAKE_CASE and elapsed < CLEAR_BAY:
		var x := _engineer_exit_x()
		draw_engineer(Vector2(x, KNEE_LINE), 1.0, boot_phase(x - STAND_X), elapsed < FIRST_STEP, carry_sheet)


## How far the service breaker has been thrown, from tripped (0) to set (1).
## The press happens before the first reassurance line.
func _breaker_set() -> float:
	return smoothstep(REASSURE - 0.55, REASSURE - 0.15, elapsed)


## Service breaker in bay pixels. The handle starts at the fingertip and snaps down
## when the contact seats. The cover closes later, when the engineer takes the reader,
## and leaves the set lamp outside the well.
func _draw_service_hatch() -> void:
	var thrown := _breaker_set()
	var open := 1.0 - smoothstep(RECORD_REVEAL - 1.05, RECORD_REVEAL - 0.42, elapsed)
	var plate := Rect2(SERVICE_TAB + Vector2(-22, -8), Vector2(40, 32))
	draw_line(Vector2(plate.get_center().x, plate.end.y), Vector2(plate.get_center().x, FLOOR), Color("#36434c"), 3.0, true)
	draw_rect(plate, Color("#1a242c"))
	draw_rect(plate.grow(-1.2), Color("#4a5c66"))
	draw_rect(plate.grow(-2.6), Color("#243038"))
	for corner in [Vector2(3.2, 3.2), Vector2(plate.size.x - 3.2, 3.2), Vector2(3.2, plate.size.y - 3.2), Vector2(plate.size.x - 3.2, plate.size.y - 3.2)]:
		draw_circle(plate.position + corner, 1.15, Color("#9aa6ac"))
	var well := Rect2(plate.position + Vector2(4, 5), Vector2(16, 18))
	draw_rect(well, Color("#10161b"))
	if open > 0.04:
		var port := Rect2(well.position, Vector2(well.size.x, maxf(well.size.y * open, 1.0)))
		draw_texture_rect(service_port, port, false)
	var cover_h := well.size.y * (1.0 - open)
	if cover_h > 0.6:
		var cover := Rect2(well.position, Vector2(well.size.x, cover_h))
		draw_rect(cover, Color("#3a4b55"))
		draw_line(Vector2(cover.position.x, cover.end.y), cover.end, Color("#8ea0a8"), 0.8, true)
	var pivot := SERVICE_TAB + Vector2(6, 8)
	var tip := pivot + Vector2(-2, -10).lerp(Vector2(1, 9), thrown)
	var handle := Color("#efa634").lerp(Color("#8ef0dc"), thrown)
	draw_line(pivot, tip, Color("#211a12"), 3.6, true)
	draw_line(pivot, tip, handle, 1.8, true)
	draw_circle(pivot, 2.1, Color("#d5dee2"))
	draw_circle(tip, 1.6, handle)
	var lamp := plate.position + Vector2(plate.size.x - 7, plate.size.y - 7)
	draw_circle(lamp, 2.3, Color("#14120e"))
	draw_circle(lamp, 1.6, handle)
	_draw_light(lamp, Vector2(12, 8), Color(handle, 0.35 + 0.25 * thrown))


## Engineer's horizontal exit position in bay pixels. The carry pose uses the same path.
func _engineer_exit_x() -> float:
	return lerpf(STAND_X, 916.0, smoothstep(FIRST_STEP, CLEAR_BAY, elapsed))


## Turn from the charging contact toward the kit before the reader lights up.
## The actor and framing follow the same normalized interval.
func _reader_turn() -> float:
	return smoothstep(RECORD_REVEAL - 0.65, RECORD_REVEAL - 0.08, elapsed)


## Draw a complete pose at the same floor line each time. Source anchors
## are measured horizontally from the left of each cel to the planted knee.
func _draw_service_check() -> void:
	if elapsed >= TAKE_CASE:
		return
	var canvas: Node2D = $Inspector
	var cel := REST
	var anchor := 64.0
	var knee_x := KNEEL_X - 7.0
	var facing := 1.0
	if _repair_wait() < 0.5 and elapsed < RECORD_REVEAL - 1.0:
		cel = PRESS
		anchor = FINGER.x
		knee_x = SERVICE_TAB.x
	elif _reader_turn() >= 0.5:
		facing = -1.0
		knee_x = KNEEL_X + 19.0
		if _reader_in_hand():
			cel = READ
			anchor = 98.0
		elif elapsed < FINISH_CHECK - 0.65:
			cel = PICKUP
			anchor = 224.0
	var origin := Vector2(knee_x - facing * anchor * POSE_SCALE, KNEE_LINE)
	var extent := cel.size * POSE_SCALE
	var shadow := origin + Vector2(facing * extent.x * 0.55, 0)
	canvas.draw_texture_rect(lamp_pool, Rect2(shadow - Vector2(32, 7), Vector2(64, 14)),
			false, Color(0.02, 0.03, 0.05, 0.76))
	canvas.draw_set_transform(origin, 0, Vector2(facing, 1))
	canvas.draw_texture_rect_region(service_pose, Rect2(Vector2(0, -extent.y), extent), cel)
	canvas.draw_set_transform(Vector2.ZERO)


## The reader belongs either to the case or to the two-handed painting.
func _reader_in_hand() -> bool:
	return elapsed >= RECORD_REVEAL + 0.08 and elapsed < FINISH_CHECK - 1.15


## Compose the wet deck, steel carcass and live charger around the blocking marks in stage pixels.
## The receiver's active bars disappear and its handle stays down after WOLF breaks contact.
func _draw_set(shut: float) -> void:
	for lamp_x: float in [LAMP_X.x, LAMP_X.y]:
		draw_line(Vector2(lamp_x - 30, 50), Vector2(lamp_x + 30, 50), Color("#a9e4ff"), 1.8)
		_draw_light(Vector2(lamp_x, 49), Vector2(150, 54), Color("#7bcdf98a"))
	# The floor first catches a thin slit of corridor light at the opening gasket.
	var gap: float = $WorkshopPassage.openness
	if gap > 0.0:
		var sill: float = $WorkshopPassage.position.x
		_draw_light(Vector2(sill + gap * 63, 391), Vector2(188 * gap, 41), Color(0.34, 0.82, 1.0, gap * 0.19))

	stall.draw_interior(self)
	# The roof light and its falloff trace the fitting painted just under the track.
	draw_line(STALL_LAMP - Vector2(31, 0), STALL_LAMP + Vector2(31, 0), Color("#203039").lerp(Color("#bfe6f5"), _work_light), 2)
	_draw_light(STALL_LAMP + Vector2(0, 3), Vector2(162, 69), Color(0.63, 0.84, 0.96, 0.36 * _work_light))
	_draw_light(Vector2(349, 378), Vector2(177, 16), Color(0.56, 0.86, 0.94, 0.23 * _work_light))

	_draw_call_screen()
	_draw_cutoff(shut)
	if pad_charging():
		# The service pilot recovers when the engineer seats the contact.
		var fixed_contact := smoothstep(RECORD_REVEAL - 1.0, RECORD_REVEAL - 0.5, elapsed)
		var pilot_color := Color("#ca8345").lerp(Color("#98efdc"), fixed_contact)
		_draw_light(Vector2(365, 376), Vector2(142, 19), Color("#69dfcc66"))
		draw_line(Vector2(298, 379), Vector2(443, 379), Color("#98efdc"), 2.0, true)
		draw_line(PILOT + Vector2(-4, 0), PILOT + Vector2(4, 0), pilot_color, 2.0, true)
		_draw_light(PILOT, Vector2(24, 14), Color("#69dfcc80"))
		_draw_light(PILOT_REFLECTION, Vector2(27, 11), Color("#76cdc448"))


## The repair call uses the portrait. The later order uses the intercom indicator alone.
func call_strength() -> float:
	var reply := DIRECTOR_REPLY_AT
	var call_end := FINISH_CHECK
	var first_call := smoothstep(reply - 0.35, reply + 0.2, elapsed) * (1.0 - smoothstep(call_end, call_end + 0.4, elapsed))
	return first_call


## Fit the caller inside the receiver bezel. The same light spills onto its steel surround.
func _draw_call_screen() -> void:
	var strength := call_strength()
	draw_rect(CALL_SCREEN.grow(2.5), Color("#526572"))
	draw_rect(CALL_SCREEN.grow(2), Color("#10171c"))
	draw_rect(CALL_SCREEN, Color("#19262b"))
	# The grille below the video stays on the wall for the later audio-only call.
	var panel := Rect2(CALL_SCREEN.position.x, CALL_SCREEN.end.y, CALL_SCREEN.size.x, 6)
	draw_rect(panel, Color("#172329"))
	for y in [2, 4]:
		draw_line(panel.position + Vector2(10, y), panel.position + Vector2(panel.size.x - 3, y), Color("#060e14"), 0.85)
	draw_circle(panel.position + Vector2(4, 3), 0.9, Color("#66e8ef") if strength > 0.0 else Color("#36434c"))
	if strength > 0.0:
		_draw_light(CALL_SCREEN.get_center(), CALL_SCREEN.size * 1.5, Color(0.37, 0.69, 0.76, 0.16 * strength))


## Composite the painted cabinet, dark recess and moving steel arm from the same atlas.
## The fixed cross-pin holds its position as the grip travels from y=341 to y=358.
func _draw_cutoff(travel: float) -> void:
	draw_texture_rect(switch_plate, SWITCH_FACE, false)
	var atlas_scale := SWITCH_FACE.size / switch_plate.get_size()
	var recess := Rect2(SWITCH_FACE.position + SWITCH_WELL.position * atlas_scale, SWITCH_WELL.size * atlas_scale)
	draw_texture_rect_region(switch_plate, recess, Rect2(78, 65, 37, 12))
	# An extension bracket lets the paddle project into the stall, clear of the cabinet.
	draw_texture_rect_region(switch_plate, Rect2(245, 330, 24, 5), Rect2(1, 230, 175, 23))
	var grip_y := FLOOR + PAW_TARGET.y + PAW_STROKE * travel
	var arm := Rect2(Vector2(GRIP_X - 6, 331), Vector2(12, grip_y - 331.0))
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


## Apply the bay camera and glass-motion preferences, including while paused.
func apply_preferences(preferences: Preferences) -> void:
	super(preferences)
	_low_power = preferences.low_power
	set_reduced_motion(preferences.reduced_motion)


## A reduced-motion choice uses one continuous wide shot, including when changed during Pause.
func set_reduced_motion(enabled: bool) -> void:
	reduced_motion = enabled
	if is_inside_tree():
		var previous_reflection := _pane_reflection_x
		_fit_room()
		if not is_equal_approx(previous_reflection, _pane_reflection_x):
			queue_redraw()


## Ease into the repair, cut back after pickup and follow the paw to the cutoff.
func _shot_weight() -> float:
	if reduced_motion:
		return 0.0
	if elapsed < FINISH_CHECK:
		return smoothstep(REASSURE - 0.4, REASSURE + 0.55, elapsed)
	return smoothstep(CLEAR_BAY - 0.35, RADIO_ON + 1.35, elapsed) * (1.0 - smoothstep(LIFT_PAW + 0.85, LEAVE_DOCK + 0.45, elapsed))


## Frame the room in viewport units without moving gameplay marks. Keep the title in the dark
## wall area above the actors and update the doorway clip in normalized screen coordinates.
func _fit_room() -> void:
	var screen_size := get_viewport_rect().size
	# A minimized window can have no pixels for the normalized jamb position.
	if screen_size.x < 1.0 or screen_size.y < 1.0:
		return
	super._fit_room()
	var fit := scale.x
	var wide_origin := position
	var wide_focus := (screen_size * 0.5 - wide_origin) / fit
	var inspecting := elapsed < FINISH_CHECK
	var close_focus := REPAIR_FOCUS if inspecting else STALL_FOCUS
	var close_zoom := STALL_ZOOM
	var minimum_height := REPAIR_MIN_HEIGHT if inspecting else STALL_MIN_HEIGHT
	if inspecting:
		# Follow the turn to the case, leaving the left third free for the order.
		# Cut to the receiver on the reply so the actor never pans behind the inset.
		var turn := _reader_turn()
		close_focus.x = lerpf(REPAIR_FOCUS.x, 548.0, turn)
		close_zoom = lerpf(REPAIR_WAIT_ZOOM, REPAIR_ZOOM, turn)
		if elapsed >= DIRECTOR_REPLY_AT:
			# Cut on dialogue beats. Hold through the final line.
			var cue := floori((elapsed - REASSURE) / RADIO_CUE_SECONDS)
			if cue in DIRECTOR_CUES:
				close_focus = CALL_SCREEN.get_center() + Vector2(0, 12)
				close_zoom = 5.2
				# The receiver needs only three face heights plus a caption gutter.
				minimum_height = CALL_SCREEN.size.y * 3.0 + 12.0
			else:
				close_focus = Vector2(500, 348)
				close_zoom = REPAIR_ZOOM
	var close_scale := fit * close_zoom
	if wide_origin.y < 0.0:
		close_scale = minf(close_scale, screen_size.y / minimum_height)
		# As spare ceiling falls out of the frame, lower the view to keep the paw above captions.
		close_focus.y += minf(8.0, -wide_origin.y / fit * 0.12)
	var weight := _shot_weight()
	scale = Vector2.ONE * lerpf(fit, close_scale, weight)
	var focus := wide_focus.lerp(close_focus, weight)
	# The near glass catches the ceiling at a different angle to the rear pane. Keep
	# the streak inside the pane's left section and leave a clear view of WOLF's face.
	_pane_reflection_x = PANE_REFLECTION_REST_X
	if not _low_power and not reduced_motion:
		_pane_reflection_x += clampf((wide_focus.x - focus.x) * 0.5, -45.0, 45.0)
	position = screen_size * 0.5 - focus * scale
	for axis in 2:
		var margin := screen_size[axis] - STAGE_SIZE[axis] * scale[axis]
		position[axis] = margin * 0.5 if margin > 0.0 else clampf(position[axis], margin, 0.0)
	# Keep stage timing and art coordinates shared. Reflect the whole bay, so
	# the gate, workshop opening, light and case remain registered together.
	var shot_scale := scale.x
	var shot_origin := position
	transform = Transform2D(Vector2(-shot_scale, 0), Vector2(0, shot_scale),
			Vector2(screen_size.x - shot_origin.x, shot_origin.y))
	var jamb := get_global_transform_with_canvas() * Vector2(_far_jamb_x(), 0.0)
	(material as ShaderMaterial).set_shader_parameter("jamb_screen_u", jamb.x / screen_size.x)
	var title_anchor := wide_origin + Vector2((STAGE_SIZE.x - $StoryMark.size.x * TITLE_SCALE) * 0.5, 24) * fit
	if wide_origin.y < 0.0:
		title_anchor.y = screen_size.y * (51.0 / STAGE_SIZE.y)
	# Typography stays screen-right readable even though the stage is reflected.
	$StoryMark.scale = Vector2(-fit / shot_scale, fit / shot_scale) * TITLE_SCALE
	$StoryMark.position = transform.affine_inverse() * title_anchor
	# Keep the 280×216 reader independent of the mirrored camera. It has a third
	# of the wide shot, or a wider space above the actors in tall windows.
	var reader_scale := minf(screen_size.x / 840.0, screen_size.y / 432.0)
	var anchor := screen_size * Vector2(0.07, 0.08)
	if screen_size.aspect() < 0.8:
		reader_scale = minf(screen_size.x / 460.0, screen_size.y / 800.0)
		anchor = Vector2((screen_size.x - $Order.size.x * reader_scale) * 0.5, screen_size.y * 0.12)
	$Order.scale = Vector2(-reader_scale, reader_scale) / shot_scale
	$Order.position = transform.affine_inverse() * anchor


## Right side of the physical aperture in stage pixels; both the walk and the mask use it.
func _far_jamb_x() -> float:
	var door: Passage = $WorkshopPassage
	return (door.transform * Passage.MOUTH.end).x


## Return WOLF's planted feet in stage pixels. His approach bends into the opening, continues
## behind the near steel jamb, and ends once his body clears the opening.
func wolf_feet() -> Vector2:
	# Brake at the fourth stride. Change direction over planted paws before pushing off.
	var x := lerpf(PAD_X, PIVOT_X, smoothstep(LEAVE_DOCK, PIVOT_PLANT, elapsed))
	x += (_far_jamb_x() + WOLF_WIDTH * 0.78 - PIVOT_X) * smoothstep(PIVOT_PUSH, REACH_EXIT, elapsed)
	x -= 14.0 * _repair_wait()
	return Vector2(x, FLOOR - 30.0 * _passage_depth(x))


## Amount of space WOLF takes during the repair pause, from 0 to 1 on the bay clock.
func _repair_wait() -> float:
	return smoothstep(REASSURE - 0.7, REASSURE, elapsed) * (1.0 - smoothstep(REASSURE + 2.9, REASSURE + 4.0, elapsed))


## The turn into depth begins one foreleg length ahead of the first threshold contact.
func _passage_depth(x: float) -> float:
	return smoothstep($WorkshopPassage.position.x - WOLF_WIDTH * 0.45, _far_jamb_x(), x)


## The last 45 percent of the side painting lies forward of its planted actor origin.
## Expose the muzzle in stage pixels so door timing can be checked against actual entry.
func wolf_leading_x() -> float:
	var feet := wolf_feet()
	return feet.x + (1.0 - WOLF_ORIGIN.x) * WOLF_WIDTH


## The rear edge of WOLF’s painted body has cleared the far jamb in stage pixels.
func wolf_cleared_exit() -> bool:
	var feet := wolf_feet()
	return feet.x - WOLF_ORIGIN.x * WOLF_WIDTH >= _far_jamb_x()


## Signed profile width. Narrow toward the frontal cel, then emerge facing the passage.
func facing_scale() -> float:
	var yaw := cos(PI * smoothstep(PIVOT_PLANT - 0.12, PIVOT_PUSH + 0.10, elapsed))
	return signf(yaw) * lerpf(0.53, 1.0, absf(yaw))


## Strides since leaving the pad. Shifting while lying down makes no footfall.
func _paw_cycle(x: float) -> float:
	return maxf(0.0, x - PAD_X) / TROT_LENGTH


## Ground WOLF at the paws, show his attention during repair, then play the cutoff and exit.
func _draw_docked_wolf() -> void:
	var rise := smoothstep(RADIO_ON + 0.2, LIFT_PAW - 0.3, elapsed)
	var feet := wolf_feet()
	var paw := smoothstep(LIFT_PAW, LIFT_PAW + 0.3, elapsed) * (1.0 - smoothstep(LIFT_PAW + 0.62, PAW_DOWN, elapsed))
	var gait := smoothstep(0.0, TROT_LENGTH * 0.3, minf(feet.x - PAD_X, absf(feet.x - PIVOT_X)))
	var facing := facing_scale()
	var pivot_time := absf(elapsed - PIVOT_AT)
	# The upper body settles toward the planted feet before rising into the exit stride.
	var load := 1.0 - smoothstep(0.02, 0.31, pivot_time)
	var body_height := 1.0 - load * 0.08
	_draw_light(feet, Vector2(lerpf(42, 95, absf(facing)), 13), Color(0.02, 0.03, 0.05, 0.76))
	if load > 0.0:
		# Tight contact on the deck stays under the support pair as his silhouette narrows.
		_draw_light(feet + Vector2(0, 1), Vector2(32, 7), Color(0.01, 0.02, 0.04, 0.78 * load))
	var attention := smoothstep(REASSURE - 0.15, REASSURE + 0.3, elapsed) * (1.0 - smoothstep(REASSURE + 3.6, REASSURE + 4.8, elapsed))
	var awake := maxf(attention * 0.82, smoothstep(RADIO_ON + 0.15, RADIO_ON + 0.45, elapsed))
	var cel_height := ENGINEER_HEIGHT * 0.5 * body_height
	# Each painted angle holds a solid silhouette for several frames even at 30 FPS.
	# Blending the drawings made the two heads and their reflections visible at once.
	if pivot_time >= 0.22:
		draw_wolf(feet, Vector2(facing, body_height), 1.0 - rise,
				0.0, _paw_cycle(feet.x), -TROT_LENGTH, gait, true, paw, awake,
				_repair_wait() * 0.36, paddle_down())
	elif pivot_time >= 0.075:
		draw_wolf_turn_cel(feet, cel_height, -signf(facing), false)
	else:
		draw_wolf_turn_cel(feet, cel_height, -1.0, true)
