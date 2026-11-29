extends "res://scenes/greybox_room.gd"
## One-room movement and consent cue study. All coordinates are in the 960x540 design space.

# Ground-level blocking positions keep the doorway and the workbench in the same frame.
const FLOOR_Y := 375.0
const STOP_X := 550.0
const REACH := 34.0 # A short reach to the left shoulder, in world pixels.
# One contact per half gait cycle: walking speed is 190 world px/s and stride advances 10 rad/s.
const STEP_LENGTH := 190.0 * PI / 10.0
# The visible fall and its floor contact share the same flight time in seconds.
const DROP_SECONDS := 0.35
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
	if wolf_x == STOP_X:
		settled = minf(1.0, settled + delta)
	if Input.is_action_just_pressed("ui_accept"):
		interact()
	if released:
		var previous_age := release_age
		release_age += delta
		if previous_age < DROP_SECONDS and release_age >= DROP_SECONDS:
			$Drop.play()
		# A look back at the open door precedes the decision to lower his weight.
		glance = smoothstep(0.45, 1.0, release_age) * (1.0 - smoothstep(1.75, 2.35, release_age))
		var previous_rest := rest_pose
		rest_pose = smoothstep(2.4, 3.5, release_age)
		if previous_rest <= 0.0 and rest_pose > 0.0:
			$Settle.play()
	queue_redraw()

## A mobile thumb reports its signed left/right axis without releasing a physical control.
func set_touch_direction(value: float) -> void:
	touch_axis = value


## Release the lead and sound its clasp once, only within reach after the offer.
func interact() -> void:
	if can_release():
		released = true
		$Clasp.play()


## The lead can be released once, within reach of the shoulder after WOLF offers it.
func can_release() -> bool:
	return settled >= 1.0 and absf(engineer_x - (wolf_x + wolf_socket(0.0, 1.0).x)) <= REACH and not released

## Sample the painted bench lamp and overhead strips at the actor's feet in world pixels.
## The narrower amber pool ends beside the bench. The door and ceiling throw blue light.
func actor_light(feet: Vector2) -> Color:
	var bench := 1.0 - smoothstep(24.0, 135.0, absf(feet.x - 154.0))
	var strip_distance := minf(absf(feet.x - 471.0), absf(feet.x - 844.0))
	var overhead := 1.0 - smoothstep(18.0, 175.0, strip_distance)
	return Color(0.83, 0.86, 0.90).lerp(Color(0.84, 0.96, 1.0), overhead).lerp(Color(1.0, 0.88, 0.74), bench)

## Draw the two actors and their connector over the painted workshop.
func _draw() -> void:
	# At contact the glove belongs in front of the shoulder plate and its connector.
	var hand_at_socket := released and release_age < 0.4
	if not hand_at_socket:
		_draw_engineer()
	var feet := Vector2(wolf_x, FLOOR_Y)
	var walking := wolf_x != STOP_X and (wolf_x != DOOR_X or door_wait >= DOOR_HOLD)
	var step := sin(wolf_x * 0.13) * 4.0 if walking else 0.0
	# His paws stay planted through the doorway recoil. The ears come forward before he moves.
	var guarded := smoothstep(0.0, 0.24, door_wait) * (1.0 - smoothstep(0.9, DOOR_HOLD, door_wait))
	var shoulder := draw_wolf(feet, Vector2.ONE, rest_pose, settled, glance, step, 0.0, 1.0, guarded)
	var plug := shoulder
	if released:
		# Drop from the offered socket, then keep the disconnected lead on the floor as he settles.
		var fall := clampf(release_age / DROP_SECONDS, 0.0, 1.0)
		plug = (feet + wolf_socket(0.0, 1.0)).lerp(feet + Vector2(-34, -3), fall * fall)
	draw_lead(plug, feet + Vector2(-10, -2), feet + Vector2(51, -1), 3.0)
	if hand_at_socket:
		_draw_engineer()

## Only show the connector action while WOLF has offered it and the engineer can reach it.
func update_prompt(prompt: RoomPrompt) -> void:
	prompt.present("Unclip lead" if can_release() else "", "", caption_size)


## Face the clasp during release when it lies behind the engineer. Locomotion remains live.
func _draw_engineer() -> void:
	var feet := Vector2(engineer_x, FLOOR_Y)
	var clasp := Vector2(wolf_x, FLOOR_Y) + wolf_socket(0.0, 1.0)
	var reach := 1.0 - smoothstep(0.1, 0.4, release_age) if released else 0.0
	var towards := signf(clasp.x - engineer_x) if reach > 0.0 else facing
	draw_engineer(feet, facing if is_zero_approx(towards) else towards, stride, clasp, reach)
