extends "res://scenes/greybox_room.gd"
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
	return settled >= 1.0 and absf(engineer_x - (wolf_x + wolf_socket(0.0, 1.0).x)) <= REACH and not released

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
		var fall := clampf(release_age / 0.35, 0.0, 1.0)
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
