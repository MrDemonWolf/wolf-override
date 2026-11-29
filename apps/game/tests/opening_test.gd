extends SceneTree
## Runs the configured entry scene with real keyboard events on an isolated Godot user directory.
## scripts/check-game.sh fixes both the physics and render cadence at 60 frames/second.

var main: PackedScene
var shell: Node
var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


## Check all screens through the normal menu, scene loader and movement loop.
func _run() -> void:
	var isolated_root := OS.get_environment("WOLF_TEST_USER_ROOT")
	if isolated_root.is_empty() or not OS.get_user_data_dir().begins_with(isolated_root + "/"):
		printerr("Run scripts/check-game.sh to test settings in a temporary user directory.")
		quit(1)
		return
	main = load(ProjectSettings.get_setting("application/run/main_scene"))
	root.size = Vector2i(960, 540)
	await _launch()
	_expect(shell.screen == &"title", "Start at the title screen")
	var wordmark: RichTextLabel = shell.get_node("%CoverWordmark")
	_expect(wordmark.is_visible_in_tree() and wordmark.get_parsed_text().replace("\n", "") == "WOLF//OVERRIDE", "The cover title preserves the two slashes")
	await _check_layout()
	await _check_credits(&"title")
	await _check_settings()
	if not await _check_bay():
		_finish()
		return
	await _check_workshop()
	_finish()


## Start a new instance so preferences have to come from disk just as they do on relaunch.
func _launch(skip_ident: bool = false) -> void:
	var studio: Control = main.instantiate()
	root.add_child(studio)
	current_scene = studio
	var bar: ProgressBar = studio.get_node("Stage/LoadBar")
	_expect(bar.is_visible_in_tree() and studio.get_node("Stage/Status").text == "Loading", "Cold launch shows the studio's loading bar")
	_expect(studio.get_node("Stage/CompanyName").text == "MrDemonWolf, Inc.", "The cold ident credits the studio")
	if skip_ident:
		await _tap(KEY_ENTER)
	else:
		await _check_studio_sizes(studio, bar)
	var deadline := Time.get_ticks_msec() + 12000
	var loaded := false
	while Time.get_ticks_msec() < deadline:
		if is_instance_valid(studio) and studio.title != null:
			loaded = is_equal_approx(bar.value, bar.max_value) and studio.get_node("Stage/Status").text == "Ready"
		if current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn":
			break
		OS.delay_msec(2)
		await process_frame
	_expect(loaded, "The bar fills when the opening's resources are ready")
	shell = current_scene
	if not _expect(is_instance_valid(shell) and shell.scene_file_path == "res://scenes/main.tscn", "The studio ident opens the title menu"):
		quit(1)
		return
	await process_frame


## Resize the live loading screen, including windows with the same aspect but different DPI scale.
func _check_studio_sizes(studio: Control, bar: ProgressBar) -> void:
	var status: Label = studio.get_node("Stage/Status")
	for dimensions: Vector2i in [Vector2i(320, 180), Vector2i(390, 844), Vector2i(1024, 768), Vector2i(2560, 1080), Vector2i(960, 540)]:
		root.size = dimensions
		await process_frame
		await process_frame
		var bounds := root.get_visible_rect().grow(1.0)
		_expect(bounds.encloses(bar.get_global_rect()), "Studio progress bar fits %s" % dimensions)
		var scale_y := status.get_screen_transform().get_scale().y
		_expect(status.get_theme_font_size("font_size") * scale_y >= 11.9, "Loading text stays readable at %s" % dimensions)


## Open the original credit roll, scroll it, then return through the menu we used.
func _check_credits(origin: StringName) -> void:
	var credits := _button("Credits")
	if credits == null:
		return
	credits.grab_focus()
	await _tap(KEY_ENTER)
	var roll: RichTextLabel = shell.get_node("%Menu/CreditRoll")
	var words := roll.get_parsed_text()
	_expect(words.contains("Nathanial Henniges") and words.contains("Joseph Sardin") and words.contains("Fumito Ueda"), "Creator, sound and craft credits are present")
	await _tap(KEY_DOWN)
	_expect(shell.get_node("%Scroll").scroll_vertical > 0, "Credits scroll by keyboard")
	await _tap(KEY_ESCAPE)
	_expect(shell.screen == origin and root.gui_get_focus_owner() == _button("Credits"), "Back from credits restores the originating menu and focus")


## Tests the rectangles Godot assigns after resizing, in physical portrait, 4:3, and ultrawide windows.
func _check_layout() -> void:
	for pixels: Vector2i in [Vector2i(390, 844), Vector2i(800, 600), Vector2i(2520, 1080)]:
		root.size = pixels
		await process_frame
		await process_frame
		var area := root.get_visible_rect().grow(1)
		var heading_path := "%CoverWordmark" if shell.screen == &"title" else "%Heading"
		for path in [heading_path, "%Scroll", "%Menu"]:
			var control: Control = shell.get_node(path)
			_expect(area.encloses(control.get_global_rect()), "%s fits %s at %s" % [shell.screen, control.name, pixels])
		var heading: Control = shell.get_node(heading_path)
		var size_name := "normal_font_size" if heading is RichTextLabel else "font_size"
		var physical_height := heading.get_theme_font_size(size_name) * heading.get_screen_transform().get_scale().y
		_expect(physical_height >= 22.0, "%s retains a readable heading at %s" % [shell.screen, pixels])
	root.size = Vector2i(960, 540)
	await process_frame


## Change volume and captions via keyboard, then confirm both survive a game relaunch.
func _check_settings() -> void:
	var settings := _button("Settings")
	if settings == null:
		return
	settings.grab_focus()
	await _tap(KEY_ENTER)
	_expect(shell.screen == &"settings", "Settings opens with keyboard input")
	await _check_layout()
	var volume := root.gui_get_focus_owner() as HSlider
	if not _expect(volume != null, "Keyboard lands on the master volume slider"):
		return
	var old_volume := volume.value
	await _tap(KEY_LEFT)
	var new_volume := volume.value
	_expect(new_volume < old_volume, "Left adjusts the master volume")
	var master := AudioServer.get_bus_index("Master")
	_expect(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(master)), new_volume / 100.0), "The master mixer matches the slider")
	var panel: Node = shell.get_node("%Menu/SettingsPanel")
	var preview: Label = panel.get_node("%CaptionSample")
	var normal_px := preview.get_theme_font_size("font_size")
	var captions := _button("Large captions")
	if captions == null:
		return
	captions.grab_focus()
	await _tap(KEY_ENTER)
	_expect(captions.button_pressed, "The large captions toggle can be selected by keyboard")
	_expect(preview.get_theme_font_size("font_size") > normal_px, "The live caption sample grows with the selected size")
	var motion := _button("Reduced motion")
	if motion == null:
		return
	motion.grab_focus()
	await _tap_button(JOY_BUTTON_A)
	_expect(motion.button_pressed, "The controller can toggle reduced motion")
	await _tap(KEY_ESCAPE)
	_expect(shell.screen == &"title", "Back from settings returns to the title")
	shell.free()
	await _launch(true)
	_expect(shell.preferences.large_captions and shell.preferences.reduced_motion and is_equal_approx(shell.preferences.volume, new_volume), "Relaunch restores the fader, caption size and reduced motion")


## Confirm the order, refusal, pause and exit before handing control to the workshop.
func _check_bay() -> bool:
	var begin := _button("Begin")
	if begin == null:
		return false
	begin.grab_focus()
	await _tap(KEY_ENTER)
	if not _expect(_room_is("charging_bay"), "Begin cuts directly to the resident charging bay"):
		return false
	var bay: Node = shell.room
	await _check_bay_title(bay)
	var door: Node2D = bay.get_node("WorkshopPassage")
	_expect(is_zero_approx(door.openness), "The workshop door is shut while WOLF is docked")
	var saw_order: bool = await _until(func() -> bool: return bay.beat == bay.Beat.ORDER)
	_expect(saw_order, "WOLF wakes to the order without player input")
	_expect(bay.get_node("Intercom").playing, "The intercom plays the Director order")
	_expect(bay.caption_size > 24, "The restored large-caption setting applies to the order")
	await _tap(KEY_ESCAPE)
	_expect(shell.screen == &"pause", "Escape pauses the opening")
	_expect(not shell.get_node("%RoomPrompt").visible, "Pause removes the room prompt")
	await _check_credits(&"pause")
	var paused_at: float = bay.elapsed
	await _frames(120)
	_expect(is_equal_approx(bay.elapsed, paused_at), "Pausing holds the action while the order is on screen")
	await _tap_button(JOY_BUTTON_B)
	_expect(shell.screen == &"play", "East face button resumes from pause")
	_expect(await _until(func() -> bool: return bay.beat == bay.Beat.REFUSE), "WOLF initiates his refusal")
	_expect(await _until(func() -> bool: return bay.beat == bay.Beat.LEAVE), "WOLF leaves the cage on his own")
	if not await _check_crossing(bay, door):
		return false
	await _frames(180)
	_expect(_room_is("charging_bay"), "A reader can wait at the end of the caption")
	await _check_prompt("Continue", bay.FLOOR)
	await _tap_button(JOY_BUTTON_A)
	_expect(shell.get_node("%RoomPrompt")._controller, "South face button changes the interaction glyph")
	return _expect(await _wait_room("workshop"), "Acknowledging the order hands off to the workshop")


## Observe each threshold in the normal walk so a fully open final pose cannot mask a late door.
func _check_crossing(bay: Node, door: Node2D) -> bool:
	_expect(is_zero_approx(door.openness), "The workshop shutter waits until WOLF leaves the charging pad")
	var opening := await _until(func() -> bool: return door.openness > 0.0 and door.openness < 1.0)
	if not _expect(opening, "The workshop shutter travels through a partially open pose"):
		return false
	_expect(bay.wolf_feet().x > bay.PAD_X and bay.wolf_leading_x() < door.position.x, "The shutter starts opening on WOLF's approach")
	var clear := await _until(func() -> bool: return is_equal_approx(door.openness, 1.0))
	_expect(clear and bay.wolf_leading_x() < door.position.x, "The entire shutter clears before WOLF's muzzle reaches the threshold")
	var crossing := await _until(func() -> bool: return bay.wolf_leading_x() >= door.position.x)
	var view := root.get_visible_rect().size
	var wide_scale := minf(view.x / bay.STAGE_SIZE.x, view.y / bay.STAGE_SIZE.y)
	_expect(is_equal_approx(bay.scale.x, wide_scale), "The shot is wide before WOLF crosses the open door")
	_expect(crossing and is_equal_approx(door.openness, 1.0), "WOLF enters through the open doorway")
	var at_exit := await _until(func() -> bool: return bay.beat == bay.Beat.AT_EXIT)
	return _expect(at_exit and bay.wolf_cleared_exit(), "WOLF finishes crossing before the workshop handoff")


## Read the title on the live dock and compare both camera choices without advancing the actor.
func _check_bay_title(bay: Node) -> void:
	var mark: RichTextLabel = bay.get_node("StoryMark")
	var initial_frame: Transform2D = bay.transform
	var visible_title := await _until(func() -> bool: return mark.visible and mark.modulate.a > 0.9)
	_expect(visible_title and mark.get_parsed_text() == "WOLF//\nOVERRIDE", "The live dock carries the cover wordmark")
	_expect(bay.charger_connected() and bay.beat == bay.Beat.DOCKED, "The sleeping wolf is still on charge under the title")
	_expect(bay.reduced_motion == shell.preferences.reduced_motion, "The bay receives the saved camera preference")
	if bay.reduced_motion:
		_expect(bay.transform.is_equal_approx(initial_frame), "Reduced motion holds the wide frame through the opening")
	bay.set_reduced_motion(true)
	var wide_scale: float = bay.scale.x
	bay.set_reduced_motion(false)
	_expect(bay.scale.x > wide_scale, "The close shot places WOLF and the receiver together")
	bay.set_reduced_motion(shell.preferences.reduced_motion)
	await _until(func() -> bool: return not mark.visible)
	_expect(bay.beat == bay.Beat.DOCKED, "The in-story title clears before the Director speaks")


## Move on the first physics tick, let WOLF offer the shoulder, leave its range and come back.
func _check_workshop() -> void:
	var workshop: Node = shell.room
	var door: Node2D = workshop.get_node("WorkshopPassage")
	_expect(is_equal_approx(door.openness, 1.0), "The workshop side is open when control reaches the engineer")
	var engineer_start: float = workshop.engineer_x

	Input.action_press(&"ui_left")
	# SceneTree emits physics_frame before the actors run. Observe the result after that same tick.
	await physics_frame
	await process_frame
	Input.action_release(&"ui_left")
	_expect(workshop.engineer_x < engineer_start, "Engineer can move immediately on arriving")
	_expect(await _until(func() -> bool: return workshop.door_wait > 0.0), "WOLF reaches the doorway")
	var threshold_x: float = workshop.wolf_x
	await _frames(30)
	_expect(is_equal_approx(workshop.wolf_x, threshold_x), "WOLF pauses at the doorway")
	_expect(await _until(func() -> bool: return workshop.settled >= 1.0), "WOLF initiates the offer while the engineer waits")
	Input.action_press(&"ui_right")
	var in_reach: bool = await _until(workshop.can_release)
	Input.action_release(&"ui_right")
	if not _expect(in_reach, "Approaching the offered shoulder puts the connector in reach"):
		return
	await _check_prompt("Unclip lead", workshop.FLOOR_Y)
	Input.action_press(&"ui_left")
	await _frames(30)
	Input.action_release(&"ui_left")
	await _tap(KEY_SPACE)
	_expect(is_equal_approx(door.openness, 1.0), "Stepping away leaves the passage clear")
	_expect(not workshop.can_release() and not workshop.released, "Pressing Use after stepping away leaves the lead attached")
	await _frames(180)
	Input.action_press(&"ui_right")
	var returned: bool = await _until(workshop.can_release)
	Input.action_release(&"ui_right")
	_expect(is_equal_approx(door.openness, 1.0), "The passage stays clear on return")
	if not _expect(returned, "WOLF holds the offer until the engineer comes back"):
		return
	await _tap(KEY_SPACE)
	_expect(workshop.released and not workshop.can_release(), "Space releases the lead once")
	_expect(not shell.get_node("%RoomPrompt")._controller, "Keyboard use restores the Enter keycap")
	_expect(workshop.rest_pose < 1.0, "There is a separate beat between unclipping and settling")
	var release_x: float = workshop.engineer_x
	Input.action_press(&"ui_left")
	await _frames(2)
	Input.action_release(&"ui_left")
	_expect(workshop.engineer_x < release_x, "The engineer stays mobile during the aftermath")
	_expect(await _until(func() -> bool: return workshop.rest_pose >= 1.0), "WOLF chooses to settle without another input")
	await _frames(120)
	_expect(_room_is("workshop") and workshop.rest_pose >= 1.0, "The playable pass ends with WOLF staying")


## Test the actual screen-space surface against the actor's floor at large caption size. The
## smallest desktop window has little room below the paws; portrait has an unused lower band.
func _check_prompt(action: String, floor_y: float) -> void:
	var prompt: RoomPrompt = shell.get_node("%RoomPrompt")
	for pixels: Vector2i in [Vector2i(320, 180), Vector2i(390, 844), Vector2i(840, 360), Vector2i(960, 540)]:
		root.size = pixels
		await _frames(3)
		var bounds := prompt.get_global_rect()
		var floor_pos: Vector2 = shell.room.to_global(Vector2(0, floor_y))
		_expect(prompt.visible and prompt.accessibility_name.contains(action), "%s cue is visible at %s" % [action, pixels])
		_expect(root.get_visible_rect().encloses(bounds) and bounds.position.y >= floor_pos.y, "%s clears the actors and fits at %s" % [action, pixels])


## Look up the active menu's button by the text a player sees.
func _button(caption: String) -> Button:
	for candidate in shell.find_children("*", "Button", true, false):
		var button := candidate as Button
		if button.is_visible_in_tree() and button.text == caption:
			return button
	_expect(false, "Visible button exists: " + caption)
	return null


## Let the deferred doorway signal replace the room on the next idle frame.
func _wait_room(stem: String) -> bool:
	for tick in 4:
		if _room_is(stem):
			return true
		await process_frame
	return _room_is(stem)


## Identify the actual scene instantiated by the shell.
func _room_is(stem: String) -> bool:
	return shell.screen == &"play" and is_instance_valid(shell.room) and shell.room.scene_file_path == "res://scenes/%s.tscn" % stem


## Send native key events down and up via the InputMap and focused GUI. Nothing reaches the OS.
func _tap(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	await _tap_event(event)


## Dispatch a physical face button through the same InputMap used by a connected controller.
func _tap_button(index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	await _tap_event(event)


## Use the same frame boundaries for keys and simulated physical gamepad buttons.
func _tap_event(event: InputEvent) -> void:
	for down: bool in [true, false]:
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await physics_frame


## Wait count simulation ticks; check-game.sh fixes their duration at 1/60 second.
func _frames(count: int) -> void:
	for _step in count:
		await physics_frame


## Ten simulated seconds leave room for the longest single actor beat.
func _until(condition: Callable) -> bool:
	for _step in 600:
		if condition.call():
			return true
		await physics_frame
	return false


## Keep checking independent outcomes and give each failed expectation a readable CI message.
func _expect(condition: bool, description: String) -> bool:
	if not condition:
		failures.append(description)
		printerr("FAIL: ", description)
	return condition


## Release the scene and return an exit status that scripts/check-game.sh can enforce.
func _finish() -> void:
	shell.free()
	# The audio mixer frees finished intercom playbacks on real-time callbacks even at fixed FPS.
	for _mix in 6:
		OS.delay_msec(25)
		await process_frame
	if failures.is_empty():
		print("Opening route, input, settings navigation and viewport checks passed.")
	quit(0 if failures.is_empty() else 1)
