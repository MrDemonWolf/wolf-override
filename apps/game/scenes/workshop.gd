extends "res://scenes/greybox_room.gd"
## One-room movement and consent cue study. All coordinates are in the 960x540 design space.

# Ground-level blocking positions keep the doorway and the workbench in the same frame.
const FLOOR_Y := 375.0
const STOP_X := 550.0
const REACH := 34.0 # A short reach to the left shoulder, in world pixels.
# One contact per half gait cycle: walking speed is 190 world px/s and stride advances 10 rad/s.
const STEP_LENGTH := 190.0 * PI / 10.0
## Seconds from input: the glove closes, extracts the head, opens, then the fitting strikes the floor.
const CLASP_SECONDS := 0.18
const HANDOFF_SECONDS := 0.62
const DROP_SECONDS := 0.95
## Length of hose dragged beyond the paws, measured along the walking lane in room pixels.
const TRAIL_LENGTH := 147.0
var boot_distance := STEP_LENGTH * 0.5
var left_boot := false
var touch_axis := 0.0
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
var release_side := -1.0
var release_engineer_x := 0.0
var drop_origin := Vector2.ZERO
var supply_x := wolf_x + TRAIL_LENGTH
var supply_speed := 0.0

## Step the two actors in world pixels. The companion initiates the invitation after settling.
func _physics_process(delta: float) -> void:
	var direction := clampf(Input.get_axis("ui_left", "ui_right") + touch_axis, -1.0, 1.0)
	var previous_x := engineer_x
	engineer_x = clampf(engineer_x + direction * 190.0 * delta, 75.0, 870.0)
	boot_distance += absf(engineer_x - previous_x)
	if boot_distance >= STEP_LENGTH:
		boot_distance = fmod(boot_distance, STEP_LENGTH)
		left_boot = not left_boot
		$Boot.pitch_scale = 0.96 if left_boot else 1.04
		$Boot.play()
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
	# Friction holds the far fitting until the slack is taken up. Momentum carries that end
	# a little farther when WOLF stops; the difference remains as a curve lying on the floor.
	var pull_x := wolf_x
	if released:
		pull_x += lead_plug_position().x - offered_socket().x
	var tension := maxf(0.0, supply_x - pull_x - TRAIL_LENGTH)
	supply_speed = maxf(0.0, supply_speed + (tension * 124.0 - 360.0 - 11.0 * supply_speed) * delta)
	supply_x -= supply_speed * delta
	if wolf_x == STOP_X:
		settled = minf(1.0, settled + delta)
	if Input.is_action_just_pressed("ui_accept"):
		interact()
	if released:
		var previous_age := release_age
		release_age += delta
		if previous_age < CLASP_SECONDS and release_age >= CLASP_SECONDS:
			$Clasp.play()
		if previous_age < HANDOFF_SECONDS and release_age >= HANDOFF_SECONDS:
			drop_origin = _gripped_end()
		if previous_age < DROP_SECONDS and release_age >= DROP_SECONDS:
			$Drop.play()
		# A look back at the open door precedes the decision to lower his weight.
		glance = smoothstep(1.08, 1.60, release_age) * (1.0 - smoothstep(1.95, 2.54, release_age))
		var previous_rest := rest_pose
		rest_pose = smoothstep(2.4, 3.5, release_age)
		if previous_rest <= 0.0 and rest_pose > 0.0:
			$Settle.play()
	$TravelAudio.track(supply_tip_position().x, true, wolf_x * 0.13, delta)
	queue_redraw()

## A mobile thumb reports its signed left/right axis without releasing a physical control.
func set_touch_direction(value: float) -> void:
	touch_axis = value


## Start one reach from the side the engineer approached. Their feet remain under player control.
func interact() -> void:
	if can_release():
		release_engineer_x = engineer_x
		release_side = -1.0 if engineer_x <= offered_socket().x else 1.0
		released = true


## The lead can be released once, within reach of the shoulder after WOLF offers it.
func can_release() -> bool:
	return settled >= 1.0 and absf(engineer_x - offered_socket().x) <= REACH and not released

## Sample the painted bench lamp and overhead strips at the actor's feet in world pixels.
## The narrower amber pool ends beside the bench. The door and ceiling throw blue light.
func actor_light(feet: Vector2) -> Color:
	var bench := 1.0 - smoothstep(24.0, 135.0, absf(feet.x - 154.0))
	var strip_distance := minf(absf(feet.x - 471.0), absf(feet.x - 844.0))
	var overhead := 1.0 - smoothstep(18.0, 175.0, strip_distance)
	return Color(0.83, 0.86, 0.90).lerp(Color(0.84, 0.96, 1.0), overhead).lerp(Color(1.0, 0.88, 0.74), bench)

## Center of the offered port in room pixels. Reach, glove animation and touch all share this mark.
func offered_socket() -> Vector2:
	return Vector2(wolf_x, FLOOR_Y) + wolf_socket(0.0, 1.0)


## Convert the clickable shoulder to viewport coordinates, including the current mobile framing.
func lead_touch_position() -> Vector2:
	return get_global_transform_with_canvas() * offered_socket()


## Position in room pixels of the supply-side plug scraping behind the tail.
func supply_tip_position() -> Vector2:
	return Vector2(supply_x, FLOOR_Y + 10.0 + sin(supply_x * 0.071) * 1.4)


## The head is pulled sideways into the glove. If the player walks, the hand travels with them.
func _gripped_end() -> Vector2:
	var socket := offered_socket()
	var offset := engineer_x - release_engineer_x + release_side * 25.0
	# Walking past the shoulder while carrying the plug lifts the wrist clear of its open port.
	var clearance := 8.0 + 15.0 * (1.0 - smoothstep(8.0, 25.0, absf(offset)))
	return socket + Vector2(offset, -clearance)


## Position in room pixels of the keyed shoulder plug. It becomes independent of both actors
## on leaving the glove and strikes the floor once before a small, damped bounce.
func lead_plug_position() -> Vector2:
	var socket := offered_socket()
	if not released:
		return socket
	if release_age < HANDOFF_SECONDS:
		return socket.lerp(_gripped_end(), smoothstep(CLASP_SECONDS, 0.48, release_age))
	var fall := clampf((release_age - HANDOFF_SECONDS) / (DROP_SECONDS - HANDOFF_SECONDS), 0.0, 1.0)
	var after := clampf((release_age - DROP_SECONDS) / 0.18, 0.0, 1.0)
	return Vector2(drop_origin.x + release_side * (5.0 * fall + 3.0 * after),
			lerpf(drop_origin.y, FLOOR_Y + 17.0, fall * fall) - sin(PI * after) * 4.6)


## Draw the red glove, keyed head and floor run over the existing painted set. The hose contacts
## the ground behind the hind paw, with the supply plug separated from the end of WOLF's tail.
func _draw() -> void:
	var feet := Vector2(wolf_x, FLOOR_Y)
	var walking := wolf_x != STOP_X and (wolf_x != DOOR_X or door_wait >= DOOR_HOLD)
	var step := sin(wolf_x * 0.13) * 4.0 if walking else 0.0
	var guarded := smoothstep(0.0, 0.24, door_wait) * (1.0 - smoothstep(0.9, DOOR_HOLD, door_wait))
	var reach := smoothstep(0.0, CLASP_SECONDS, release_age) * (1.0 - smoothstep(HANDOFF_SECONDS, 0.88, release_age))
	if reach == 0.0:
		draw_engineer(Vector2(engineer_x, FLOOR_Y), facing, stride, Vector2.ZERO, 0.0)
	var shoulder := draw_wolf(feet, Vector2.ONE, rest_pose, settled, glance, step, 0.0, 1.0, guarded)
	var plug := lead_plug_position() if released else shoulder
	if reach > 0.0:
		# After the fingers open, the hand returns towards the engineer instead of following the fall.
		var aim := plug if release_age < HANDOFF_SECONDS else _gripped_end()
		draw_engineer(Vector2(engineer_x, FLOOR_Y), -release_side, stride, aim + Vector2(0, 3), reach)
	var loose := smoothstep(CLASP_SECONDS - 0.09, CLASP_SECONDS + 0.09, release_age) if released else 0.0
	var slack := smoothstep(0.36, DROP_SECONDS + 0.16, release_age)
	var contact := feet + Vector2(lerpf(49.0, 34.0, slack), 20.0 + 5.0 * slack)
	draw_lead(plug, contact, supply_tip_position(), 5.1, loose)


## Only show the connector action while WOLF has offered it and the engineer can reach it.
func update_prompt(prompt: RoomPrompt) -> void:
	prompt.present("Unclip lead" if can_release() else "", "", caption_size)
