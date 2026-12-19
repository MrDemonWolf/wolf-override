extends "res://scenes/greybox_room.gd"
## The workshop arrival. WOLF holds in the doorway, walks to his mark and settles as the facility
## locks down; the player walks the engineer from the doorway pause onward. WOLF's timing does not
## depend on where the engineer stands. All coordinates are world px in the 960x540 design space.

signal walking_changed
signal settled
signal walk_stopped
## Emitted once when the first manual call finishes listening.
signal first_radio_call_finished

# Ground-level blocking positions keep the doorway and the workbench in the same frame.
const FLOOR_Y := 375.0
const STOP_X := 550.0
## The engineer's walking pace in world px/s.
const WALK_SPEED := 190.0
## World px/s² that reach walking pace in one eighth of a second, so a tap moves at once but
## still eases in. Releasing the input plants the boots immediately.
const WALK_ACCEL := WALK_SPEED / 0.125
## Left end of the engineer's lane in world px, at the workbench.
const WALK_MIN := 75.0
## Smallest gap, in world px, kept between the engineer's painting and WOLF's wherever he stands.
const PERSONAL_SPACE := 8.0
## The lying painting is fit to the standing width, which leaves his back only a quarter of the
## engineer's height. This scale brings that back up to about the knee and the nose-to-tail
## a little past the engineer's height, matching a waist-high wolf on the floor.
const LIE_SCALE := 1.55
## WOLF's wary walk in world px/s, a little over half the engineer's pace. From the doorway mark
## to STOP_X (286 px) it takes 2.7 s.
const WOLF_SPEED := 105.0
## The initial hold frames WOLF under the door light before he crosses into the room.
const DOOR_X := 836.0
## Five four-beat walking cycles between the threshold and the rest mark.
const WALK_LENGTH := (DOOR_X - STOP_X) / 5.0
## Reuse the bay's soft falloff to ground boots, paws and the radio's indicator light.
const FALLOFF := preload("res://assets/lighting/lamp_pool.tres")
const DOOR_HOLD := 1.4
## Seconds after arrival for WOLF's warning, the engineer's check-in and the radio call.
const SEND_AT := 3.3
const RADIO_CALL_AT := 6.2
const LOCKDOWN_AT := 9.3
## Frame order in the portrait sheet. The quarter cels share the same eye and ear registration.
enum WolfPortrait { QUARTER, SPEAKING, FRONT }
## Three square cels separated by their source-pixel width in the portrait atlas.
const WOLF_PORTRAIT_SIDE := 190
@export var wolf_portrait_atlas: Texture2D
## Grounded three-quarter warning cels, registered to the standing profile's paws.
@export var wolf_warning_closed: Texture2D
@export var wolf_warning_open: Texture2D
## Finish the arrival on his profile before cutting to the planted eyeline.
const WOLF_WARNING_VIEW_AT := 0.18
## Open-mouth windows in seconds from WOLF reaching STOP_X. The caption-only line
## has authored speech beats, followed by a held front view while the player reads.
const WOLF_MOUTH_BEATS := [
	Vector2(0.18, 0.36), Vector2(0.46, 0.67), Vector2(0.76, 0.90),
	Vector2(1.00, 1.13), Vector2(1.28, 1.49), Vector2(1.59, 1.82),
]
const WOLF_FRONT_AT := 2.06
## Seconds into lockdown for the shutter's 1.33 s travel, matching the workshop shutter cue.
const SHUTTER_START := 0.12
const SHUTTER_SEALED := 1.45
## Seconds into lockdown when WOLF lies down and then settles.
const LIE_DOWN_AT := LOCKDOWN_AT + 2.4
const SETTLED_AT := LOCKDOWN_AT + 3.5

## Leave room for the handset between the face and the bench lamp, in world px.
const MIC_X := 308.0
var _reduced_motion := false
## The receiver and its cue share a tap area of at least 44 points at 360 px wide.
const RADIO_HIT := Rect2(152, 196, 120, 120)
## Allow three seconds for the call and two to hear the carrier fall away.
const CALL_SECONDS := 3.0
const LISTEN_SECONDS := 2.0
var approaching_radio := false
var radio_seconds := 0.0
## The first manual call finished listening, including in a saved checkpoint.
var radio_call_completed := false

var walk_speed := 0.0
## World px the engineer has walked in total, in either direction. It drives the boot sounds.
var walked := 0.0
var touch_axis := 0.0
var engineer_x := 335.0
var wolf_x := 874.0
var door_wait := 0.0
var rest_pose := 0.0
var glance := 0.0
var _wolf_portraits: Array[AtlasTexture] = []
var stride := 0.0
var facing := 1.0
## Seconds since WOLF reached STOP_X, held at SETTLED_AT once he has settled.
var stay_age := 0.0


## Keep the full room visible for players who opt out of camera changes.
func apply_preferences(preferences: Preferences) -> void:
	super(preferences)
	_reduced_motion = preferences.reduced_motion
	_fit_room()


## Cut to the bench while movement is locked. A 215 px high shot keeps the
## 135 px engineer above the captions with space for the radio and lamp.
func _fit_room() -> void:
	super()
	if radio_seconds <= 0.0 or _reduced_motion:
		return
	var view := get_viewport_rect().size
	scale = Vector2.ONE * minf(view.x / 420.0, view.y / 215.0)
	position = view * 0.5 - Vector2(216, 305) * scale
	position.x = minf(position.x, 0.0)


## Register the doorway with its painting and build the three caption cels once per workshop.
func _ready() -> void:
	super()
	$WorkshopPassage.fit_to_painting()
	for index in WolfPortrait.size():
		var cel := AtlasTexture.new()
		cel.atlas = wolf_portrait_atlas
		cel.region = Rect2(index * WOLF_PORTRAIT_SIDE, 0, WOLF_PORTRAIT_SIDE, WOLF_PORTRAIT_SIDE)
		cel.filter_clip = true
		_wolf_portraits.append(cel)


## Step WOLF along his fixed doorway, walk-in and settle timeline, then the engineer from input,
## in world pixels. WOLF moves first so the engineer's lane end (walk_max) already includes his
## step this tick; the other order leaves him up to one tick's walk (1.75 px) inside the gap.
## Walking reads the move_left/move_right actions in project.godot (arrows, A/D, D-pad and
## left stick), kept apart from ui_left/ui_right so A and D never move menu focus.
func _physics_process(delta: float) -> void:
	var entering := wolf_x > DOOR_X
	if entering:
		wolf_x = move_toward(wolf_x, DOOR_X, WOLF_SPEED * delta)
		if wolf_x == DOOR_X:
			walking_changed.emit()
	elif door_wait < DOOR_HOLD:
		door_wait += delta
	else:
		wolf_x = move_toward(wolf_x, STOP_X, WOLF_SPEED * delta)
	if wolf_x == STOP_X:
		# WOLF takes in the open doorway before lowering his weight on his own.
		var previous_age := stay_age
		stay_age = minf(stay_age + delta, SETTLED_AT)
		if previous_age < SEND_AT and stay_age >= SEND_AT:
			$CheckIn.play()
		if previous_age < RADIO_CALL_AT and stay_age >= RADIO_CALL_AT:
			$RadioCall.play()
		if previous_age < LOCKDOWN_AT and stay_age >= LOCKDOWN_AT:
			$Announcement.play()
		if previous_age < LOCKDOWN_AT + SHUTTER_START and stay_age >= LOCKDOWN_AT + SHUTTER_START:
			$ShutterDrive.play()
		var lockdown_age := stay_age - LOCKDOWN_AT
		$WorkshopPassage.openness = 1.0 - smoothstep(SHUTTER_START, SHUTTER_SEALED, lockdown_age)
		glance = smoothstep(1.08, 1.60, lockdown_age) * (1.0 - smoothstep(1.95, 2.54, lockdown_age))
		var previous_rest := rest_pose
		rest_pose = smoothstep(LIE_DOWN_AT, SETTLED_AT, stay_age)
		if previous_rest < 1.0 and rest_pose == 1.0:
			settled.emit()
		if previous_rest <= 0.0 and rest_pose > 0.0:
			$Settle.play()
	var direction := 0.0 if entering else Input.get_axis(&"move_left", &"move_right") + touch_axis
	if approaching_radio:
		if not is_zero_approx(direction):
			approaching_radio = false
		elif absf(MIC_X - engineer_x) <= WALK_SPEED * delta:
			approaching_radio = false
			place_engineer(MIC_X, -1.0)
			radio_seconds = CALL_SECONDS + LISTEN_SECONDS
			walking_changed.emit()
			_fit_room()
			$RadioClick.play()
		else:
			direction = signf(MIC_X - engineer_x)
	elif radio_seconds > 0.0:
		direction = 0.0
		var sending := radio_seconds > LISTEN_SECONDS
		radio_seconds = maxf(0.0, radio_seconds - delta)
		if radio_seconds == 0.0:
			if not radio_call_completed:
				radio_call_completed = true
				first_radio_call_finished.emit()
			walking_changed.emit()
			_fit_room()
		if sending and radio_seconds <= LISTEN_SECONDS:
			$RadioClick.play()
	_walk_engineer(delta, direction)
	$TravelAudio.track(contact_phase(_paw_cycle(), false))
	redraw_if_changed([engineer_x, facing, stride, wolf_x, door_wait, stay_age, approaching_radio, radio_seconds])


## Strides since the threshold, negative during the entrance.
func _paw_cycle() -> float:
	return (DOOR_X - wolf_x) / WALK_LENGTH


## Walking is available from the doorway pause, except while using the handset.
func can_walk() -> bool:
	return wolf_x <= DOOR_X and radio_seconds <= 0.0


## Both the first manual call and replays can start once WOLF settles.
func _radio_ready() -> bool:
	return stay_age >= SETTLED_AT and not approaching_radio and radio_seconds <= 0.0


## The amber marker leads to the first manual call; the caption offers replays.
func _show_first_radio_marker() -> bool:
	return _radio_ready() and not radio_call_completed


## Accept a bench tap or the existing confirm binding once the opening is over.
## The engineer can reach the mic from either side without help from WOLF.
func _unhandled_input(event: InputEvent) -> void:
	if not _radio_ready():
		return
	var tap: bool = event is InputEventScreenTouch and event.pressed
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if event.is_action_pressed(&"ui_accept") or ((tap or click) and RADIO_HIT.has_point(get_global_transform_with_canvas().affine_inverse() * event.position)):
		approaching_radio = true
		get_viewport().set_input_as_handled()


## Walk the engineer for one physics tick of `delta` seconds toward `input` (-1 left to +1 right;
## keys, stick and touch may add up past 1, so it is clamped). The player has no control while
## WOLF is still entering. When WOLF walks in toward the engineer, the lane end moves with him and
## the clamp backs the engineer away ahead of him at his pace. Unless the player is walking away
## from him too, they keep facing him and step backwards. Emits walk_stopped once when a walk
## ends, which main.gd saves.
func _walk_engineer(delta: float, input: float) -> void:
	var direction := clampf(input, -1.0, 1.0)
	var previous_x := engineer_x
	if direction * walk_speed < 0.0:
		walk_speed = 0.0
	walk_speed = move_toward(walk_speed, direction * WALK_SPEED, WALK_ACCEL * delta) if direction != 0.0 else 0.0
	engineer_x = clampf(engineer_x + walk_speed * delta, WALK_MIN, walk_max())
	walked += absf(engineer_x - previous_x)
	var phase := boot_phase(walked)
	$Footfalls.track(phase)
	if not is_equal_approx(engineer_x, previous_x):
		# A move left with no input or right held can only be the lane end backing them off. Facing
		# the way they move would turn their back on WOLF against the held input.
		var backed := engineer_x < previous_x and direction >= 0.0
		facing = signf(wolf_x - engineer_x) if backed else signf(engineer_x - previous_x)
		# The phase is signed by the move relative to facing, so a backward move plays the gait in
		# reverse (draw_engineer takes a signed phase) instead of walking forward while sliding back.
		stride = -phase if backed else phase
	elif stride != 0.0:
		stride = 0.0
		walk_stopped.emit()


## Rightmost feet position for the engineer, in world px, with WOLF where he stands now: the
## whole room while he waits in the doorway, and beside his mark once he settles.
func walk_max() -> float:
	return lane_end(wolf_x)


## Rightmost engineer feet position, in world px, with WOLF's feet at `wolf_feet_x` (world px):
## PERSONAL_SPACE short of his painting, measured to his longer side because his glance back
## mirrors him. Once he is down, wolf_reach includes LIE_SCALE, so the engineer stops beside the body.
func lane_end(wolf_feet_x: float) -> float:
	return wolf_feet_x - wolf_reach() - engineer_reach() - PERSONAL_SPACE


## Standing reach, grown by LIE_SCALE as he folds onto the floor, in world px.
func wolf_reach() -> float:
	return super() * lerpf(1.0, LIE_SCALE, rest_pose)


## Put the engineer on a saved floor mark (world px) facing +1 right or -1 left. A mark inside or
## past WOLF's footprint where he stands now, as an older build could save, moves to the lane end.
func place_engineer(x: float, saved_facing: float) -> void:
	engineer_x = clampf(x, WALK_MIN, walk_max())
	facing = saved_facing


## Restore the controllable checkpoint after the shutter closes. Cues belong to the original
## passage and settle; resuming places both actors in their finished poses without replaying them.
## WOLF goes to his mark first, so the engineer's saved mark is checked against where he lies.
## Keep the replay prompt when the checkpoint includes a completed manual call.
func restore_control(saved_x: float, saved_facing: float, saved_radio_call: bool) -> void:
	radio_call_completed = saved_radio_call
	wolf_x = STOP_X
	place_engineer(saved_x, saved_facing)
	door_wait = DOOR_HOLD
	stay_age = SETTLED_AT
	rest_pose = 1.0
	$WorkshopPassage.openness = 0.0
	queue_redraw()


## A mobile thumb reports its signed left/right axis without releasing a physical control.
func set_touch_direction(value: float) -> void:
	touch_axis = value


## Sample the painted bench lamp and overhead strips at the actor's feet in world pixels.
## The narrower amber pool ends beside the bench. The door and ceiling throw blue light.
func actor_light(feet: Vector2) -> Color:
	var bench := 1.0 - smoothstep(24.0, 135.0, absf(feet.x - 154.0))
	var strip_distance := minf(absf(feet.x - 471.0), absf(feet.x - 844.0))
	var overhead := 1.0 - smoothstep(18.0, 175.0, strip_distance)
	return Color(0.83, 0.86, 0.90).lerp(Color(0.84, 0.96, 1.0), overhead).lerp(Color(1.0, 0.88, 0.74), bench)


## A hanging coil from jack to socket, in world px. `hang` is the sag at mid-span.
func _handset_cord(jack: Vector2, socket: Vector2, hang: float) -> PackedVector2Array:
	var cord := PackedVector2Array()
	var span := socket - jack
	var normal := Vector2(-span.y, span.x).normalized()
	for i in 49:
		var t := i / 48.0
		var sag := Vector2(0.0, sin(t * PI) * hang)
		var coil := sin(t * TAU * 11.0) * 1.6
		cord.append(jack.lerp(socket, t) + sag + normal * coil)
	return cord


## Connect the receiver jack to the handset socket at the gloved fist.
## The mic rests in its cradle while the engineer moves freely.
func _draw_radio() -> void:
	var jack := Vector2(236, 269)
	var socket := Vector2(246, 277)
	if radio_seconds > 0.0:
		# In the radio cel the jack is at (298, 118), measured from the tile origin.
		socket = Vector2(engineer_x, FLOOR_Y) + Vector2(HIP_X[SPECIAL_CEL] - 298, 118 - 500) * CEL_SCALE
	else:
		draw_rect(Rect2(240, 258, 12, 20), Color("111920"))
		for y in [261, 264, 267]:
			draw_line(Vector2(242, y), Vector2(250, y), Color("94a6ae"), 1.0)
	var cord := _handset_cord(jack, socket, 34.0 if radio_seconds > 0.0 else 15.0)
	# A dark coil with a thin highlight. The painted scope already has its trace, so no lamp is drawn on the glass.
	draw_polyline(cord, Color("101418"), 2.2, true)
	draw_polyline(cord, Color("8b939c"), 0.7, true)
	# Point to the receiver, away from the red switch beside it. The cue is
	# static so the resting workshop still draws just once.
	if _show_first_radio_marker():
		var cue := PackedVector2Array([Vector2(198, 218), Vector2(212, 229), Vector2(226, 218)])
		draw_polyline(cue, $WorkshopPainting.get_theme_color("ink", "Console"), 10.0, true)
		draw_polyline(cue, $WorkshopPainting.get_theme_color("amber", "Console"), 5.0, true)


## Draw the engineer and WOLF against the open doorway using the shared floor marks.
func _draw() -> void:
	_draw_radio()
	var feet := Vector2(wolf_x, FLOOR_Y)
	# Ease the last half step into the two planted pauses.
	var gait := smoothstep(0.0, WALK_LENGTH * 0.3, minf(absf(wolf_x - DOOR_X), wolf_x - STOP_X))
	# Contact remains visible on the bright threshold even when reflections are off.
	var shadow := Color(0.02, 0.03, 0.05, 0.84)
	draw_texture_rect(FALLOFF, Rect2(engineer_x - 34, FLOOR_Y - 6, 68, 12), false, shadow)
	# Pull the contact shadow toward the planted paws while his body faces the camera.
	var side := absf(cos(glance * PI))
	var span := lerpf(WOLF_WIDTH * 0.78, WOLF_WIDTH * LIE_SCALE, rest_pose)
	span *= lerpf(0.46, 1.0, side)
	draw_texture_rect(FALLOFF, Rect2(feet - Vector2(span * 0.5, 7), Vector2(span, 14)), false, shadow)
	var guarded := smoothstep(0.0, 0.24, door_wait) * (1.0 - smoothstep(0.9, DOOR_HOLD, door_wait))
	draw_engineer(Vector2(engineer_x, FLOOR_Y), facing, stride, radio_seconds > 0.0)
	# The first call uses the jacket mic while the player can still walk.
	if stay_age >= RADIO_CALL_AT and stay_age < LOCKDOWN_AT:
		var clip := Vector2(engineer_x + facing * 6.0, FLOOR_Y - 94.0)
		draw_rect(Rect2(clip - Vector2(4, 6), Vector2(8, 12)), Color("101c27"))
		draw_circle(clip, 2.0, Color("ffae40"))
	guarded = maxf(guarded, smoothstep(0.05, 0.22, stay_age) * (1.0 - smoothstep(0.5, 1.2, stay_age)))
	# Phase bands hold one painted silhouette at a time. The front band is wider
	# than each three-quarter band because the glance passes fastest at its midpoint.
	var from_front := absf(glance - 0.5)
	if from_front >= 0.38:
		var lie := lerpf(1.0, LIE_SCALE, rest_pose)
		draw_wolf(feet, Vector2(lie, lie), rest_pose, glance, _paw_cycle(), WALK_LENGTH, gait,
				false, 0.0, 1.0, guarded, 0.0, _wolf_warning_standing_view())
	else:
		var height := ENGINEER_HEIGHT * 0.5 * lerpf(0.92, 1.0, smoothstep(0.0, 0.38, from_front))
		if from_front <= 0.16:
			draw_wolf_turn_cel(feet, height, -1.0, true)
		else:
			draw_wolf_turn_cel(feet, height, -1.0 if glance < 0.5 else 1.0, false)


## Choose the warning's speaking state from the shared caption clock in seconds.
## Reduced motion holds the closed three-quarter view throughout the line.
func _wolf_warning_frame() -> WolfPortrait:
	if not _reduced_motion:
		if stay_age >= WOLF_FRONT_AT:
			return WolfPortrait.FRONT
		for beat: Vector2 in WOLF_MOUTH_BEATS:
			if stay_age >= beat.x and stay_age < beat.y:
				return WolfPortrait.SPEAKING
	return WolfPortrait.QUARTER


## Return a planted render cel during the warning beat, or the default profile
## outside it. During the caption's front hold WOLF keeps his eyeline in the room.
func _wolf_warning_standing_view() -> Texture2D:
	if stay_age < WOLF_WARNING_VIEW_AT or stay_age >= SEND_AT:
		return null
	return wolf_warning_open if _wolf_warning_frame() == WolfPortrait.SPEAKING else wolf_warning_closed


## Let dialogue finish before directing the player to the bench. The confirm action
## works at any distance, so approaching the radio changes only the guidance.
func update_prompt(prompt: RoomPrompt) -> void:
	if radio_seconds > LISTEN_SECONDS:
		prompt.present("Can you reach the council chair?", caption_size, "ENGINEER · RADIO")
	elif radio_seconds > 0.0:
		prompt.present("[Click]", caption_size, "EMERGENCY RADIO")
	elif stay_age >= SETTLED_AT:
		if approaching_radio:
			prompt.present("", caption_size)
		elif radio_call_completed:
			var replay := "Tap the radio to call again." if touch_framing else "Click the radio or press Enter to call again."
			prompt.present("Press A to call again." if prompt.controller else replay, caption_size, "EMERGENCY RADIO", true)
		elif absf(engineer_x - MIC_X) > engineer_reach() * 2.0:
			var action := "Tap the radio." if touch_framing else "Click the radio or press Enter."
			prompt.present("Press A to use the radio." if prompt.controller else action, caption_size, "WORKSHOP", true)
		else:
			var hint := "Tap the radio to call." if touch_framing else "Click the radio or press Enter."
			prompt.present("Press A to call." if prompt.controller else hint, caption_size, "EMERGENCY RADIO", true)
	elif stay_age <= 0.0 or stay_age >= LIE_DOWN_AT:
		prompt.present("", caption_size)
	elif stay_age < SEND_AT:
		prompt.present("He told me to kill you.", caption_size, "W.O.L.F", false, _wolf_portraits[_wolf_warning_frame()])
	elif stay_age < RADIO_CALL_AT:
		prompt.present("Are you hurt?", caption_size, "ENGINEER")
	elif stay_age < LOCKDOWN_AT:
		prompt.present("Workshop to control. I need the council chair.", caption_size, "ENGINEER · RADIO")
	else:
		prompt.present("Facility lockdown.", caption_size, "PUBLIC ADDRESS")
