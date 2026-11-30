extends SceneTree
## Runs the configured entry scene with keyboard, controller and native touch events on an isolated Godot user directory.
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
	await _check_touch_route()
	_finish()


## Start a new instance so preferences have to come from disk just as they do on relaunch.
func _launch(skip_ident: bool = false, touch_launch: bool = false) -> void:
	var studio: Control = main.instantiate()
	root.add_child(studio)
	current_scene = studio
	var bar: ProgressBar = studio.get_node("Stage/LoadBar")
	_expect(studio.get_node("Background").color == Color.BLACK and studio.get_node("Stage/Mark").texture != null, "Cold launch presents the company mark on black")
	_expect(bar.is_visible_in_tree() and studio.get_node("Stage/Status").text == "Loading", "Cold launch shows the studio's loading bar")
	_expect(studio.get_node("Stage/CompanyName").text == "MrDemonWolf, Inc.", "The cold ident credits the studio")
	if touch_launch:
		await _touch_tap(root.get_visible_rect().get_center())
	elif skip_ident:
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
	for dimensions: Vector2i in [Vector2i(320, 180), Vector2i(390, 844), Vector2i(1024, 768), Vector2i(2560, 1080), Vector2i(932, 430), Vector2i(2796, 1290), Vector2i(960, 540)]:
		root.size = dimensions
		await process_frame
		await process_frame
		var bounds := root.get_visible_rect().grow(1.0)
		_expect(bounds.encloses(bar.get_global_rect()), "Studio progress bar fits %s" % dimensions)
		var mark: TextureRect = studio.get_node("Stage/Mark")
		var company: Label = studio.get_node("Stage/CompanyName")
		_expect(bounds.encloses(mark.get_global_rect()) and mark.get_global_rect().end.y <= company.get_global_rect().position.y, "The full mark sits above the company name at %s" % dimensions)
		_expect(company.get_global_rect().end.y <= status.get_global_rect().position.y, "Loading clears the logo at %s" % dimensions)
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


## Drive a fresh mobile run entirely with native touch events, including menu routing.
## The host remains headless; enabling the mobile feature branch simulates the exported target.
func _check_touch_route() -> void:
	_expect(not shell.get_node("%TouchControls").visible, "Touch controls are absent from desktop play")
	shell.free()
	root.size = Vector2i(1024, 1366)
	await _launch(false, true)
	shell.touch_enabled = true
	await _touch_menu("Settings")
	if not _expect(shell.screen == &"settings", "A touch opens settings"):
		return
	var toggle: Button = shell.find_child("CaptionSize", true, false)
	_expect(toggle.custom_minimum_size.y >= OpeningTouchControls.MENU_ROW_HEIGHT, "Mobile settings use full-height touch rows")
	_expect(not shell.get_node("%Menu/SettingsPanel").get_node("%Fullscreen").visible, "The touch menu contains mobile display settings")
	var before := toggle.button_pressed
	await _touch_tap(toggle.get_global_rect().get_center())
	_expect(toggle.button_pressed != before, "The caption-size switch accepts a tap")
	await _touch_menu("Back")
	await _touch_menu("Credits")
	_expect(shell.screen == &"credits", "A touch opens credits")
	await _touch_menu("Back")
	await _touch_menu("Begin")
	if not _expect(await _wait_room("charging_bay"), "A touch on Begin enters the charging bay"):
		return
	var prompt: RoomPrompt = shell.get_node("%RoomPrompt")
	var deck: OpeningTouchControls = shell.get_node("%TouchControls")
	_expect(deck.visible and not deck.left.visible, "Only Pause is exposed before engineer control")
	var bay: Node = shell.room
	if not _expect(await _until(func() -> bool: return bay.beat == bay.Beat.ORDER), "The touch player can listen to the order"):
		return
	await _frames(2)
	await _touch_tap(prompt.get_global_rect().get_center())
	_expect(bay.acknowledged, "Tapping the Director caption acknowledges the order")
	if not _expect(await _until(func() -> bool: return _room_is("workshop")), "Touch acknowledgement allows the full handoff"):
		return
	var shop: Node = shell.room
	var start_x: float = shop.engineer_x
	_touch_finger(deck.left.position, true, 0)
	await _frames(2)
	_expect(shop.engineer_x < start_x, "A touch arrow moves the engineer immediately")
	await _touch_tap(deck.pause_button.position, 1)
	_expect(shell.screen == &"pause" and not deck.visible, "A second finger can pause during a held walk")
	_touch_finger(deck.left.position, false, 0)
	await _touch_menu("Resume")
	var resume_x: float = shop.engineer_x
	await _frames(4)
	_expect(is_equal_approx(shop.engineer_x, resume_x), "Resuming clears the held movement finger")
	await _touch_tap(deck.pause_button.position)
	await _touch_menu("Settings")
	await _touch_menu("Back")
	await _touch_menu("Credits")
	await _touch_menu("Back")
	await _touch_menu("Resume")
	root.size = Vector2i(932, 430)
	await _frames(3)
	if not _expect(await _until(func() -> bool: return shop.settled >= 1.0), "WOLF independently offers the shoulder on mobile"):
		return
	_touch_finger(deck.right.position, true, 0)
	var approached := await _until(shop.can_release)
	_touch_finger(deck.right.position, false, 0)
	if not _expect(approached, "The right arrow reaches the offered shoulder"):
		return
	await _frames(2)
	var phone_fraction := 0.0
	for pixels: Vector2i in [Vector2i(932, 430), Vector2i(2796, 1290), Vector2i(844, 390), Vector2i(390, 844), Vector2i(1024, 768), Vector2i(768, 1024)]:
		root.size = pixels
		await _frames(3)
		var bounds := prompt.get_global_rect()
		var view := root.get_visible_rect()
		if pixels.x >= 932 and pixels.y < pixels.x and pixels.x > 2 * pixels.y:
			var room_width: float = shop.STAGE_SIZE.x * shop.scale.x
			_expect(is_equal_approx(room_width, view.size.x), "The workshop fills the phone width at %s" % pixels)
			var fraction := bounds.size.y / view.size.y
			if phone_fraction > 0.0:
				_expect(is_equal_approx(fraction, phone_fraction), "The action keeps its point size on the Retina display")
			phone_fraction = fraction
		_expect(view.encloses(bounds), "Touch action fits the mobile viewport at %s" % pixels)
		for key: TouchScreenButton in [deck.left, deck.right, deck.pause_button]:
			var hit := Rect2(key.position - Vector2.ONE * deck.side * 0.5, Vector2.ONE * deck.side)
			_expect(view.encloses(hit) and not hit.intersects(bounds), "Touch target %s fits beside the action at %s" % [key.name, pixels])
	_touch_finger(deck.left.position, true, 0)
	await _frames(25)
	_touch_finger(deck.left.position, false, 0)
	await _frames(2)
	await _touch_tap(shop.lead_touch_position())
	_expect(not shop.released, "A tap on the shoulder while out of reach leaves the lead attached")
	_expect(not shop.can_release() and not prompt.visible, "Stepping away hides the touch action")
	_touch_finger(deck.right.position, true, 0)
	if not _expect(await _until(shop.can_release), "A return on touch restores the lead offer"):
		_touch_finger(deck.right.position, false, 0)
		return
	await _frames(1)
	var clasp: Vector2 = shop.lead_touch_position()
	_touch_finger(clasp, true, 1)
	await _frames(1)
	_touch_finger(deck.right.position, false, 0)
	_touch_finger(clasp, false, 1)
	_expect(shop.released, "A second finger can unclip the actual clasp while the movement arrow is held")
	await _check_free_plug(shop)
	# Replay the same room to check the alternate thumb action with fresh one-shot state.
	shell._enter_room(shell.workshop)
	shop = shell.room
	await _until(func() -> bool: return shop.settled >= 1.0)
	_touch_finger(deck.right.position, true, 0)
	var in_reach := await _until(shop.can_release)
	_touch_finger(deck.right.position, false, 0)
	await _frames(2)
	if not _expect(in_reach, "The alternate thumb action is reachable"):
		return
	await _touch_tap(prompt.get_global_rect().get_center())
	_expect(shop.released, "The thumb action also releases the clasp")
	# Stop with the extracted head directly over the opening: the glove must lift it clear.
	var grip_start: float = shop.engineer_x
	_touch_finger(deck.right.position, true, 0)
	await _until(func() -> bool: return shop.engineer_x >= grip_start + 25.0)
	_touch_finger(deck.right.position, false, 0)
	await _until(func() -> bool: return shop.release_age >= 0.50)
	var clearance: Vector2 = shop.offered_socket() - shop.lead_plug_position()
	_expect(absf(clearance.x) < 8 and clearance.y > 15, "Walking through the release lifts the wrist above the open socket")
	_expect(await _until(func() -> bool: return shop.rest_pose >= 1.0), "The touch route finishes with WOLF staying")


## Sample the physical release in room pixels using the same timing as the glove and foley.
func _check_free_plug(shop: Node) -> void:
	await _until(func() -> bool: return shop.release_age >= shop.HANDOFF_SECONDS - 0.05)
	var grip: Vector2 = shop.lead_plug_position()
	_expect(grip.distance_to(shop.offered_socket()) > 15.0, "The fitting visibly clears the shoulder in the glove")
	await _until(func() -> bool: return shop.release_age >= shop.DROP_SECONDS)
	var floor_contact: Vector2 = shop.lead_plug_position()
	_expect(floor_contact.y > grip.y + 30.0 and floor_contact.y >= shop.FLOOR_Y, "The loose fitting reaches the floor below the paw")
	await _frames(20)
	var at_rest: Vector2 = shop.lead_plug_position()
	var deck: OpeningTouchControls = shell.get_node("%TouchControls")
	_touch_finger(deck.left.position, true, 0)
	await _frames(40)
	_touch_finger(deck.left.position, false, 0)
	_expect(shop.lead_plug_position().is_equal_approx(at_rest), "The dropped plug stays on the floor as the engineer walks away")


## Use screen-space positions and real Input dispatch so Godot performs the usual GUI mouse emulation.
func _touch_finger(canvas_point: Vector2, down: bool, index: int) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * canvas_point
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Let a press and its release reach separate physics frames as they do on a touchscreen.
func _touch_tap(canvas_point: Vector2, index: int = 0) -> void:
	_touch_finger(canvas_point, true, index)
	await _frames(2)
	_touch_finger(canvas_point, false, index)
	await _frames(2)


## Tap a visible menu command without pressing its signal or changing the active screen directly.
func _touch_menu(caption: String) -> void:
	var button := _button(caption)
	if button:
		await _touch_tap(button.get_global_rect().get_center())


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
