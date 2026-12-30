extends Node2D
## Nate B and W.O.L.F D in the first repair. Direct scene tests run without save writes.
signal checkpoint_reached(checkpoint: String)
signal title_requested
signal pause_requested

const Saves := preload("res://storage/opening_saves.gd")
var in_game := false

const Stage := preload("res://scenes/repair_stage.gd")
const HUD := preload("res://scenes/repair_hud.gd")
const Settings := preload("res://ui/opening_settings.gd")
const Mixer := preload("res://audio/mixer_sync.gd")
const Icon := preload("res://ui/apple_icon.gd")
const Nate := Stage.Nate
const Wolf := Stage.Wolf

enum Phase { CLOSED, OPENING, SCAN, STOWING, SPACE, OFFER, FINISHED }
## One backward step takes half a second with the key held or the stick fully tilted.
const STEP_SPEED := Stage.STEP / 0.50
## Allow time to read the ear change. The line plays at most once, never on a prompt retreat.
const HINT_DELAY := 7.0
const CAPTION_SECONDS := 3.0
## Seconds from the start of the offer to contact. Hold contact for three 60 Hz frames.
const CONTACT_AT := 0.78
const SLIDE_AT := CONTACT_AT + 0.05
const SLIDE_SECONDS := 0.40
## Stop a finger's width from the open kit.
const SLIDE_PX := 67.0

var phase := Phase.CLOSED
var elapsed := 0.0
var step_back := 0.0
var preferences := Settings.new()
var _finger_axis := 0.0
var _caption_left := 0.0
var _quitting := false

@onready var stage: Stage = $Stage
@onready var hud: HUD = $HUD
@onready var _hint: AudioStreamPlayer = $Hint


## The main shell owns settings, pause and shutdown when launched from a slot.
func _ready() -> void:
	if not in_game:
		Icon.apply()
		preferences.apply_frame_pacing()
	else:
		hud.process_mode = Node.PROCESS_MODE_INHERIT
		hud.get_node("%Exit").text = "Title"
	if OS.has_feature("pc"):
		Input.emulate_touch_from_mouse = true
	hud.direction_changed.connect(func(axis: float) -> void: _finger_axis = axis)
	hud.action_requested.connect(_use_kit)
	hud.pause_requested.connect(pause_requested.emit if in_game else _pause.bind(true))
	hud.resume_requested.connect(_pause.bind(false))
	hud.restart_requested.connect(_restart)
	hud.exit_requested.connect(title_requested.emit if in_game else quit_cleanly)
	_restart()
	# A forced frame-count exit strands the loop in the audio mixer. Exercise the real Exit path.
	if not in_game and OS.is_debug_build() and "--boot-check" in OS.get_cmdline_user_args():
		if not await Mixer.catch_up(get_tree()) or not $RoomTone.playing:
			push_error("The repair room tone did not reach the mixer.")
			quit_cleanly(1)
		else:
			quit_cleanly()


## Resume at a stable pose, without replaying the hint, contact sounds or movement.
func restore(checkpoint: String) -> void:
	if checkpoint == Saves.REPAIR:
		return
	stage.kit_open = true
	stage.nate = Nate.STAND
	if checkpoint == Saves.READER:
		step_back = Stage.STEP
		stage.nate = Nate.SETTLE
		stage.wolf = Wolf.WATCH
		stage.slide = SLIDE_PX
		_enter(Phase.FINISHED)
	else:
		_enter(Phase.SPACE)


## Refresh a visible hint when Settings changes the caption size.
func apply_preferences(settings: Settings) -> void:
	preferences = settings
	hud.set_hint(_caption_left > 0.0, preferences.large_captions)


## Return to the initial pose, retaining the room tone.
func _restart() -> void:
	get_tree().paused = false
	for sound: AudioStreamPlayer in [$Hint, $Latch, $Boot, $Slide, $Settle, $Flinch]:
		sound.stop()
	step_back = 0.0
	_finger_axis = 0.0
	_caption_left = 0.0
	stage.slide = 0.0
	stage.kit_open = false
	stage.holding = false
	stage.nate = Nate.REST
	stage.wolf = Wolf.WAIT
	hud.set_hint(false, preferences.large_captions)
	_enter(Phase.CLOSED)


## Give both tap targets the same reach window. Lock them during every contact animation.
func _enter(next: Phase) -> void:
	phase = next
	elapsed = 0.0
	stage.available = phase == Phase.CLOSED or phase == Phase.SCAN
	hud.present(phase == Phase.SPACE, stage.available)
	hud.show_menu(false, phase == Phase.FINISHED)
	stage.queue_redraw()
	match phase:
		Phase.CLOSED: checkpoint_reached.emit(Saves.REPAIR)
		Phase.SPACE: checkpoint_reached.emit(Saves.SPACE)
		Phase.FINISHED: checkpoint_reached.emit(Saves.READER)


## Whole-case target in viewport canvas units, padded to a full thumb height when closed.
func case_rect() -> Rect2:
	var area := stage.get_global_transform_with_canvas() * stage.kit_bounds()
	return area.grow_individual(0, maxf(0.0, 68.0 - area.size.y), 0, 0)


## Mouse, touch, keyboard, controller and the hand disc all enter through this same gate.
func _use_kit() -> void:
	if get_tree().paused or _quitting:
		return
	if phase == Phase.CLOSED:
		_enter(Phase.OPENING)
	elif phase == Phase.SCAN:
		_enter(Phase.STOWING)


## Let focused menu controls own accept. Esc, controller Back and Start toggle pause.
func _input(event: InputEvent) -> void:
	if in_game and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_back()
	elif not get_tree().paused and stage.available:
		var tap: bool = event is InputEventScreenTouch and event.pressed
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if event.is_action_pressed(&"ui_accept") or ((tap or click) and case_rect().has_point(event.position)):
			get_viewport().set_input_as_handled()
			_use_kit()


## The scene listens while paused so a second Back works. All audio players are pausable.
func _pause(value: bool) -> void:
	if not _quitting and phase != Phase.FINISHED:
		get_tree().paused = value
		hud.show_menu(value, false)


func _back() -> void:
	if phase == Phase.FINISHED:
		quit_cleanly()
	else:
		_pause(not get_tree().paused)


## Backgrounding the phone must not advance the hint or miss the nudge.
func _notification(what: int) -> void:
	if in_game or not is_node_ready():
		return
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST: quit_cleanly()
		NOTIFICATION_WM_GO_BACK_REQUEST: _back()
		NOTIFICATION_APPLICATION_PAUSED: _pause(true)


## Stop the hint clock before draining the mixer. A failed headless route forwards its exit code.
func quit_cleanly(exit_code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	get_tree().paused = false
	set_physics_process(false)
	await Mixer.stop_sounds_and_quit(self, exit_code)


## Tick only moving poses, the player's step and the one-shot help clock.
func _physics_process(delta: float) -> void:
	if get_tree().paused or phase in [Phase.CLOSED, Phase.SCAN, Phase.FINISHED]:
		return
	# A step taken mid-sentence must neither cut Nate off nor restart the caption clock.
	if _caption_left > 0.0:
		_caption_left = maxf(0.0, _caption_left - delta)
		if _caption_left == 0.0:
			hud.set_hint(false, preferences.large_captions)
	var previous := elapsed
	elapsed += delta
	match phase:
		Phase.OPENING:
			# Reach the latch first. Lift the scanner only after the lid has opened.
			if elapsed >= 1.15:
				_enter(Phase.SCAN)
			elif elapsed >= 0.89:
				# After pinning his ears, draw his muzzle back from the scanner.
				stage.wolf = Wolf.WATCH
			elif elapsed >= 0.68:
				if stage.wolf != Wolf.FLINCH:
					$Flinch.play()
				stage.wolf = Wolf.FLINCH
			elif elapsed >= 0.53:
				stage.nate = Nate.EXAMINE
			elif elapsed >= 0.36:
				stage.holding = true
				stage.nate = Nate.LOWER
			elif elapsed >= 0.16:
				if not stage.kit_open:
					$Latch.play()
				stage.kit_open = true
			else:
				stage.nate = Nate.REACH
		Phase.STOWING:
			# Stand up in place. Waiting for the hint never counts as moving away.
			if elapsed >= 0.82:
				_enter(Phase.SPACE)
			elif elapsed >= 0.68:
				stage.nate = Nate.STAND
			elif elapsed >= 0.55:
				stage.nate = Nate.RISE_UP
			elif elapsed >= 0.42:
				stage.nate = Nate.CROUCH
			elif elapsed >= 0.26:
				if stage.holding:
					$Settle.play()
				stage.holding = false
				stage.wolf = Wolf.WAIT
			else:
				stage.nate = Nate.LOWER if elapsed < 0.12 else Nate.REACH
		Phase.SPACE:
			_walk(delta, previous)
			return
		Phase.OFFER:
			_offer(previous)
	stage.queue_redraw()


## One reversible, player-driven step in world pixels. Approaching again tightens the ears.
func _walk(delta: float, previous: float) -> void:
	var axis := clampf(_finger_axis + Input.get_axis(&"move_left", &"move_right"), -1.0, 1.0)
	step_back = clampf(step_back - axis * STEP_SPEED * delta, 0.0, Stage.STEP)
	if step_back >= Stage.STEP:
		stage.nate = Nate.SETTLE
		$Boot.play()
		_enter(Phase.OFFER)
		return
	# The back boot lands just before halfway. A released key never leaves a boot in the air.
	var planted := step_back >= Stage.STEP * 0.45
	var feet := Nate.STRIDE if planted else Nate.STAND
	if not planted and step_back > 0.0 and axis != 0.0:
		feet = Nate.LIFT
	var reaction := Wolf.LOOK if planted else Wolf.WAIT
	if axis > 0.0:
		reaction = Wolf.FLINCH
	if stage.nate != feet or stage.wolf != reaction:
		stage.nate = feet
		stage.wolf = reaction
		stage.queue_redraw()
	if previous < HINT_DELAY and elapsed >= HINT_DELAY:
		_hint.play()
		_caption_left = CAPTION_SECONDS
		hud.set_hint(true, preferences.large_captions)


## W.O.L.F looks down, makes contact, then lets the reader coast before looking back up.
func _offer(previous: float) -> void:
	if previous < SLIDE_AT and elapsed >= SLIDE_AT:
		$Slide.play()
	var travel := clampf((elapsed - SLIDE_AT) / SLIDE_SECONDS, 0.0, 1.0)
	stage.slide = SLIDE_PX * (1.0 - (1.0 - travel) ** 2)
	if elapsed >= 2.5:
		_enter(Phase.FINISHED)
	elif elapsed >= 1.38:
		stage.wolf = Wolf.WATCH
	elif elapsed >= 1.12:
		stage.wolf = Wolf.LOOK
	elif elapsed >= CONTACT_AT:
		stage.wolf = Wolf.PUSH
	elif elapsed >= 0.58:
		stage.wolf = Wolf.LOWER
