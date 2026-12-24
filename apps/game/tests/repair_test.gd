extends SceneTree
## Drives the isolated repair with native input at the shortest phone test size (667 × 375 px).
## scripts/check-game.sh fixes simulation to 60 fps and supplies the temporary user directory.

const Repair := preload("res://tests/repair/repair.gd")
const RepairScene := preload("res://tests/repair/repair.tscn")
## Three simulated seconds cover the longest single transition, the reader offer.
const TRANSITION_FRAMES := 180

var repair: Repair
var hint_count := 0
var failed := false


## Start after the SceneTree has its root window.
func _initialize() -> void:
	_run.call_deferred()


## Mount the review scene directly, leaving the title and save-slot flow out of the route.
func _run() -> void:
	var isolated_root := OS.get_environment("WOLF_TEST_USER_ROOT")
	if isolated_root.is_empty() or not OS.get_user_data_dir().begins_with(isolated_root + "/"):
		printerr("FAIL: Run the repair with scripts/check-game.sh to use isolated user data")
		quit(1)
		return
	root.size = Vector2i(667, 375)
	repair = RepairScene.instantiate() as Repair
	if not _expect(repair != null, "The repair scene loads with the repair script"):
		quit(1)
		return
	root.add_child(repair)
	current_scene = repair
	await process_frame
	await _check_layout()
	await _check_route()
	if not failed:
		print("Repair passed touch, mouse, keyboard, controller, pause, retreat, reader contact, idle hint, replay and restart.")
	await repair.quit_cleanly(int(failed))


## Check deck registration on a tablet, then model the same-size landscape flip of a
## phone with a cutout. Platform insets arrive in screen pixels, HUD positions in canvas units.
func _check_layout() -> void:
	root.size = Vector2i(1024, 768)
	await process_frame
	var feet := repair.stage.position.y + Repair.Stage.FLOOR_Y
	_expect(feet >= root.get_visible_rect().size.y * 0.71, "Nate and WOLF sit on the painted deck")
	root.size = Vector2i(932, 430)
	await process_frame
	var hand: TouchScreenButton = repair.get_node("HUD/Action")
	var before := hand.position
	var original := OpeningTouchControls.display_safe_area
	var glass := root.get_screen_transform() * root.get_visible_rect()
	var cutout := Rect2i(glass.grow_individual(0, 0, -60, -20))
	OpeningTouchControls.display_safe_area = func() -> Rect2i: return cutout
	await _frames(20)
	var safe := OpeningTouchControls.safe_rect(root)
	_expect(hand.position.x < before.x and safe.has_point(hand.position + Vector2.ONE * hand.shape.radius),
			"The hand follows a cutout without a window resize")
	OpeningTouchControls.display_safe_area = original
	root.size = Vector2i(667, 375)
	await process_frame


## Stow with a two-finger input, finish promptly, then replay and idle after a case-only tap.
func _check_route() -> void:
	var caption: Control = repair.get_node("HUD/RoomPrompt")
	var hint: AudioStreamPlayer = repair.get_node("Hint")
	caption.visibility_changed.connect(func() -> void:
		if caption.visible:
			hint_count += 1)
	var hand: TouchScreenButton = repair.get_node("HUD/Action")
	var pause_button: TouchScreenButton = repair.get_node("HUD/TouchControls/Pause")
	var resume: Button = repair.get_node("HUD/Menu/Content/Commands/Resume")
	var restart: Button = repair.get_node("HUD/Menu/Content/Commands/Restart")
	var research: LinkButton = repair.get_node("HUD/Menu/Content/Research")
	await _tap_key(KEY_ENTER)
	if not await _reach(Repair.Phase.SCAN, "Enter opens the case for the scan"):
		return
	var reader_center := Repair.Stage.READER_START + Repair.Stage.READER.size * Repair.Stage.READER_SCALE * 0.5
	await _tap_at(repair.stage.get_global_transform_with_canvas() * reader_center)
	_expect(repair.phase == Repair.Phase.SCAN, "Tapping the reader does not stow the scanner")
	var hand_point := hand.get_global_transform_with_canvas().origin
	var case_point := repair.case_rect().get_center()
	_finger(hand_point, true, 0)
	var hand_stows := repair.phase == Repair.Phase.STOWING
	_finger(case_point, true, 1)
	await process_frame
	_finger(case_point, false, 1)
	_finger(hand_point, false, 0)
	if not _expect(hand_stows and repair.phase == Repair.Phase.STOWING,
			"The hand button starts stowing, and a simultaneous case tap advances no further"):
		return
	var pause_point := pause_button.get_global_transform_with_canvas().origin
	await _tap_button(JOY_BUTTON_START)
	await _frames(TRANSITION_FRAMES)
	if not _expect(paused and repair.phase == Repair.Phase.STOWING and resume.has_focus(),
			"Controller Start freezes stowing and focuses Resume"):
		return
	_expect(not research.is_visible_in_tree(), "Research stays out of the Pause menu")
	await _tap_button(JOY_BUTTON_B)
	if not await _reach(Repair.Phase.SPACE, "Controller Back resumes the same stow"):
		return
	_expect(not paused and is_zero_approx(repair.step_back), "Stowing leaves Nate in place")
	await _check_reversal()
	_key(KEY_LEFT, true)
	var offered := await _reach(Repair.Phase.OFFER, "Holding Left gives WOLF space to offer the reader")
	_key(KEY_LEFT, false)
	if not offered:
		return
	await _check_reader_contact()
	if not await _reach(Repair.Phase.FINISHED, "The offer ends the repair"):
		return
	_expect(repair.step_back > 0.0 and hint_count == 0 and not hint.playing,
			"A quick retreat moves Nate and completes without the hint")
	if not _expect(restart.has_focus() and restart.text == "Replay", "The finished route focuses Replay"):
		return
	var safe := OpeningTouchControls.safe_rect(root)
	_expect(research.is_visible_in_tree() and safe.encloses(research.get_global_rect())
			and research.uri.ends_with("/credits/#private-repair-test"),
			"The private repair's source link fits in the finished phone menu")
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(research.has_focus(), "D-pad Down reaches the repair research link")
	await _tap_button(JOY_BUTTON_DPAD_UP)
	_expect(restart.has_focus(), "D-pad Up returns from research to Replay")
	await _tap_button(JOY_BUTTON_A)
	if not await _reach(Repair.Phase.CLOSED, "Controller Accept activates Replay"):
		return
	await _tap_button(JOY_BUTTON_A)
	if not await _reach(Repair.Phase.SCAN, "Controller Accept opens the case again"):
		return
	await _tap_at(repair.case_rect().get_center())
	if not await _reach(Repair.Phase.SPACE, "Tapping the case alone stows the scanner"):
		return
	await _frames(480) # Eight seconds from the start of the independent retreat phase.
	_expect(hint_count == 1 and caption.visible and hint.playing, "Idle plays and captions Nate's hint once")
	await _frames(720) # Another twelve seconds would give a repeating hint time to play again.
	_expect(hint_count == 1 and not caption.visible and repair.phase == Repair.Phase.SPACE
			and is_zero_approx(repair.step_back), "Waiting clears the caption and leaves the retreat to the player")
	var left: TouchScreenButton = repair.get_node("HUD/TouchControls/Left")
	var left_point := left.get_global_transform_with_canvas().origin
	_finger(left_point, true, 0)
	await _frames(12) # A short touch moves Nate without reaching the offer threshold.
	_expect(repair.step_back > 0.0 and repair.phase == Repair.Phase.SPACE, "Touch Left starts the manual retreat")
	var distance := repair.step_back
	_finger(pause_point, true, 1)
	_finger(left_point, false, 0)
	_finger(pause_point, false, 1)
	if not _expect(paused, "A second finger pauses while moving"):
		return
	await _tap_key(KEY_ESCAPE)
	await _frames(20)
	_expect(not paused and is_equal_approx(distance, repair.step_back), "Resume releases the old movement touch")
	_expect(repair.stage.nate == Repair.Nate.STAND and repair.stage.wolf == Repair.Wolf.WAIT,
			"Letting go early leaves both boots on the deck and WOLF waiting")
	await _tap_at(pause_point)
	if not _expect(paused and restart.is_visible_in_tree(), "Pause offers Restart while waiting for movement"):
		return
	await _tap_at(restart.get_global_rect().get_center())
	_expect(not paused and repair.phase == Repair.Phase.CLOSED and not hint.playing
			and is_zero_approx(repair.step_back),
			"Restart clears the paused route and stops any hint playback")
	# The desktop hand disc uses native mouse-to-touch emulation.
	await _click_at(hand_point)
	if await _reach(Repair.Phase.SCAN, "Desktop click opens the case through the hand disc"):
		await _click_at(case_point)
		_expect(repair.phase == Repair.Phase.STOWING, "A desktop click on the case puts the scanner away")
		if await _reach(Repair.Phase.SPACE, "Mouse route reaches the independent step"):
			await _frames(510) # 1.5 seconds into Nate's three-second caption.
			_key(KEY_LEFT, true)
			await _frames(40)
			_key(KEY_LEFT, false)
			_expect(repair.phase == Repair.Phase.OFFER and caption.visible, "Moving lets Nate finish his line")
			await _frames(70)
			_expect(repair.phase == Repair.Phase.OFFER and not caption.visible,
					"The caption expires on time when Nate steps back during his line")


## A short D-pad retreat moves Nate. Reversing it restores his mark and leaves the reader still.
func _check_reversal() -> void:
	_button(JOY_BUTTON_DPAD_LEFT, true)
	await _frames(12) # A fifth of a second is below the distance needed for the offer.
	_button(JOY_BUTTON_DPAD_LEFT, false)
	_expect(repair.step_back > 0.0 and repair.phase == Repair.Phase.SPACE, "D-pad Left starts the manual retreat")
	_button(JOY_BUTTON_DPAD_RIGHT, true)
	await _frames(18) # Approach with a margin over the time spent walking away.
	_button(JOY_BUTTON_DPAD_RIGHT, false)
	_expect(is_zero_approx(repair.step_back) and repair.phase == Repair.Phase.SPACE and is_zero_approx(repair.stage.slide),
			"D-pad Right reverses the step without starting the reader offer")


## Observe the first nonzero leftward displacement in world px. It must begin in WOLF's contact pose.
func _check_reader_contact() -> void:
	var touched := false
	for frame in TRANSITION_FRAMES:
		if not is_zero_approx(repair.stage.slide):
			_expect(touched and repair.stage.slide > 0.0 and repair.phase == Repair.Phase.OFFER
					and repair.elapsed >= Repair.SLIDE_AT and repair.stage.wolf == Repair.Wolf.PUSH,
					"The reader moves toward Nate only once WOLF makes contact and before the offer ends")
			return
		if repair.stage.wolf == Repair.Wolf.PUSH:
			touched = true
		await process_frame
	_expect(false, "The reader slides during the offer")


## Wait no more than three simulated seconds for a scene phase. Report the last observed phase on failure.
func _reach(target: Repair.Phase, description: String) -> bool:
	for frame in TRANSITION_FRAMES:
		if repair.phase == target:
			return true
		await process_frame
	return _expect(repair.phase == target, "%s (phase %s)" % [description, Repair.Phase.keys()[repair.phase]])


## Send a native finger edge at a viewport canvas point without involving the OS touchscreen.
func _finger(point: Vector2, down: bool, index: int) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = root.get_final_transform() * point
	_send(touch, down)


## Let the repair and native GUI receive separate down and up frames for a tap.
func _tap_at(point: Vector2) -> void:
	for down: bool in [true, false]:
		_finger(point, down, 0)
		await process_frame


## Click a canvas point through desktop mouse emulation so it follows the same input path as a player.
func _click_at(point: Vector2) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = root.get_final_transform() * point
		_send(click, down)
		await process_frame


## Send a held key edge through the InputMap or the currently focused menu control.
func _key(code: Key, down: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	_send(key, down)


## Press and release a key on separate simulation frames.
func _tap_key(code: Key) -> void:
	for down: bool in [true, false]:
		_key(code, down)
		await process_frame


## Send a physical controller button edge through the project's InputMap.
func _button(index: JoyButton, down: bool) -> void:
	var button := InputEventJoypadButton.new()
	button.button_index = index
	_send(button, down)


## Deliver a controller tap on separate simulation frames so the menu sees both edges.
func _tap_button(index: JoyButton) -> void:
	for down: bool in [true, false]:
		_button(index, down)
		await process_frame


## Dispatch one native input edge without sending events to the OS.
func _send(event: InputEvent, down: bool) -> void:
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Advance a fixed number of frames, including while the scene itself is paused.
func _frames(count: int) -> void:
	for frame in count:
		await process_frame


## Record failed expectations for the mixer-safe exit status and suite log.
func _expect(condition: bool, description: String) -> bool:
	if not condition:
		failed = true
		printerr("FAIL: ", description)
	return condition
