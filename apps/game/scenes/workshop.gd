extends "res://scenes/greybox_room.gd"
## One-room movement and consent cue study. All coordinates are in the 960x540 design space.

# Ground-level blocking positions keep the doorway and the workbench in the same frame.
const FLOOR_Y := 375.0
const STOP_X := 550.0
# One contact per half gait cycle: walking speed is 190 world px/s and stride advances 10 rad/s.
const STEP_LENGTH := 190.0 * PI / 10.0
## The engineer reaches walking speed in one eighth of a second. Release plants the boots.
var walk_speed := 0.0
var boot_distance := STEP_LENGTH * 0.5
var left_boot := false
var touch_axis := 0.0
var engineer_x := 335.0
var wolf_x := 874.0
# The initial hold frames WOLF under the door light before he crosses into the room.
const DOOR_X := 836.0
const DOOR_HOLD := 1.4
var door_wait := 0.0
signal control_ready
signal settled
signal walk_stopped
## The engineer can reach both ends of the workbench lane in room pixels.
const WALK_MIN := 75.0
const WALK_MAX := 870.0
const SETTLED_AT := 3.5
var rest_pose := 0.0
var glance := 0.0
var stride := 0.0
var facing := 1.0
var stay_age := 0.0


## Step the two actors in world pixels. The companion initiates the invitation after settling.
## Walking reads the move_left/move_right actions in project.godot (arrows, A/D, D-pad and
## left stick), kept apart from ui_left/ui_right so A and D never move menu focus.
func _physics_process(delta: float) -> void:
	var direction := clampf(Input.get_axis(&"move_left", &"move_right") + touch_axis, -1.0, 1.0)
	if wolf_x > DOOR_X:
		direction = 0.0
	var previous_x := engineer_x
	if direction * walk_speed < 0.0:
		walk_speed = 0.0
	walk_speed = move_toward(walk_speed, direction * 190.0, 1520.0 * delta) if direction != 0.0 else 0.0
	engineer_x = clampf(engineer_x + walk_speed * delta, WALK_MIN, WALK_MAX)
	boot_distance += absf(engineer_x - previous_x)
	if boot_distance >= STEP_LENGTH:
		boot_distance = fmod(boot_distance, STEP_LENGTH)
		left_boot = not left_boot
		$Boot.pitch_scale = 0.96 if left_boot else 1.04
		$Boot.play()
	if not is_equal_approx(engineer_x, previous_x):
		facing = signf(engineer_x - previous_x)
		stride += absf(engineer_x - previous_x) * PI / STEP_LENGTH
	elif stride != 0.0:
		stride = 0.0
		walk_stopped.emit()
	if wolf_x > DOOR_X:
		wolf_x = move_toward(wolf_x, DOOR_X, 105.0 * delta)
		if wolf_x == DOOR_X:
			control_ready.emit()
	elif door_wait < DOOR_HOLD:
		door_wait += delta
	else:
		wolf_x = move_toward(wolf_x, STOP_X, 105.0 * delta)
	if wolf_x == STOP_X:
		# WOLF takes in the open doorway before lowering his weight on his own.
		if stay_age == 0.0:
			$ShutterDrive.play()
			$Announcement.play()
		stay_age += delta
		$WorkshopPassage.openness = 1.0 - smoothstep(0.12, 1.45, stay_age)
		glance = smoothstep(1.08, 1.60, stay_age) * (1.0 - smoothstep(1.95, 2.54, stay_age))
		var previous_rest := rest_pose
		rest_pose = smoothstep(2.4, SETTLED_AT, stay_age)
		if previous_rest < 1.0 and rest_pose == 1.0:
			settled.emit()
		if previous_rest <= 0.0 and rest_pose > 0.0:
			$Settle.play()
	$TravelAudio.track(wolf_x * 0.13)
	queue_redraw()


## Restore the controllable checkpoint after the shutter closes. Cues belong to the original
## passage and settle; resuming places both actors in their finished poses without replaying them.
func restore_control(saved_x: float, saved_facing: float) -> void:
	engineer_x = clampf(saved_x, WALK_MIN, WALK_MAX)
	facing = saved_facing
	wolf_x = STOP_X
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

## Draw the engineer and WOLF against the open doorway using the shared floor marks.
func _draw() -> void:
	var feet := Vector2(wolf_x, FLOOR_Y)
	var walking := wolf_x != STOP_X and (wolf_x != DOOR_X or door_wait >= DOOR_HOLD)
	var step := sin(wolf_x * 0.13) * 4.0 if walking else 0.0
	var guarded := smoothstep(0.0, 0.24, door_wait) * (1.0 - smoothstep(0.9, DOOR_HOLD, door_wait))
	draw_engineer(Vector2(engineer_x, FLOOR_Y), facing, stride)
	guarded = maxf(guarded, smoothstep(0.05, 0.22, stay_age) * (1.0 - smoothstep(0.5, 1.2, stay_age)))
	draw_wolf(feet, Vector2.ONE, rest_pose, 0.0, glance, step, 0.0, 1.0, guarded)


## Clear the bay’s caption as soon as the engineer takes over.
func update_prompt(prompt: RoomPrompt) -> void:
	prompt.present("", "Facility lockdown." if stay_age > 0.0 and stay_age < 2.4 else "", caption_size, "PUBLIC ADDRESS")
