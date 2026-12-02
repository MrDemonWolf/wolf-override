extends SceneTree
## Runs the configured entry scene with keyboard, controller and native touch events on an isolated Godot user directory.
## scripts/check-game.sh fixes simulation at 60 frames/second. --boot-only checks the cold launch in a fresh process.

const Saves := preload("res://storage/opening_saves.gd")
const Preferences := preload("res://ui/opening_settings.gd")
## Idle frames a resumed credit roll runs before the test reads it: half a second at the fixed 60
## frames/second, about 11 px at main.gd's CREDITS_SPEED, so a jump or a restart cannot hide in the
## one-frame tolerance.
const RESUME_FRAMES := 30
## A doorway checkpoint as the game writes one when the engineer stops during WOLF's pause in the
## doorway: stepped back to 300 world px, left of the workshop's starting mark, and facing left (-1),
## so a resume that drops either field shows.
const DOORWAY := {"checkpoint": Saves.ARRIVAL, "engineer_x": 300.0, "facing": -1.0}

var boot_only := "--boot-only" in OS.get_cmdline_user_args()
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
	var music: AudioStreamPlayer = shell.get_node("MenuMusic")
	_expect(music.playing and music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Title music plays and loops")
	if boot_only:
		await _finish()
		return
	var wordmark: RichTextLabel = shell.get_node("%CoverWordmark")
	_expect(wordmark.is_visible_in_tree() and wordmark.get_parsed_text().replace("\n", "") == "WOLF//OVERRIDE", "The cover title preserves the two slashes")
	await _check_layout()
	await _check_credits(&"title")
	await _check_settings()
	if not await _check_bay():
		_finish()
		return
	await _check_workshop()
	await _check_saved_run()
	await _check_touch_route()
	_finish()


## Start the configured main scene and wait for the title. Use a fresh instance on every relaunch.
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
	elif not boot_only:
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


## Open the original credit roll, step it with the arrow keys and the D-pad, resume it with Enter,
## walk the D-pad into the links, then return through the menu we used.
func _check_credits(origin: StringName) -> void:
	var credits := _button("Credits")
	if credits == null:
		return
	credits.grab_focus()
	await _tap(KEY_ENTER)
	var roll: RichTextLabel = shell.get_node("%Menu/CreditRoll")
	var words := roll.get_parsed_text()
	_expect(words.contains("Nathanial Henniges") and words.contains("Joseph Sardin") and words.contains("Fumito Ueda"), "Creator, sound and craft credits are present")
	var scroll: ScrollContainer = shell.get_node("%Scroll")
	var playback: Button = shell.get_node("%CreditsBar/Playback")
	_expect((playback.text == "Play scroll") == shell.preferences.reduced_motion, "Credits respect reduced motion on entry")
	if not shell.preferences.reduced_motion:
		await _frames(210)
		_expect(scroll.scroll_vertical > 0, "Credits roll after the opening hold")
	# A press is handled the moment it is sent, before the roll's next update, so each step lands
	# exactly CREDITS_STEP from where the roll stood, whether it was rolling or stopped.
	var before := scroll.scroll_vertical
	await _tap(KEY_DOWN)
	_expect(scroll.scroll_vertical == before + shell.CREDITS_STEP, "Down arrow scrolls the credits one step")
	var stopped := scroll.scroll_vertical
	await _frames(12)
	_expect(playback.text == "Play scroll" and scroll.scroll_vertical == stopped, "Manual scroll pauses the roll")
	await _tap(KEY_ENTER)
	for _frame in RESUME_FRAMES:
		await process_frame
	# The roll moves CREDITS_SPEED px/s on each idle frame; allow one frame either way plus rounding.
	var per_frame: float = shell.CREDITS_SPEED * shell.get_process_delta_time()
	var travelled := scroll.scroll_vertical - stopped
	_expect(playback.text == "Pause scroll" and absf(travelled - RESUME_FRAMES * per_frame) <= per_frame + 0.5,
			"Enter resumes the credits from the same position")
	before = scroll.scroll_vertical
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(playback.text == "Play scroll" and scroll.scroll_vertical == before + shell.CREDITS_STEP, "D-pad down stops the roll and scrolls one step")
	await _tap_button(JOY_BUTTON_DPAD_UP)
	_expect(scroll.scroll_vertical == before, "D-pad up scrolls the credits back one step")
	await _tap(KEY_UP)
	_expect(scroll.scroll_vertical == before - shell.CREDITS_STEP, "Up arrow scrolls the credits back one step")
	scroll.scroll_vertical = ceili(scroll.get_v_scroll_bar().max_value)
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(root.gui_get_focus_owner() == _button("Creator permissions"), "D-pad reaches credit links after the roll")
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(root.gui_get_focus_owner() == _button("Terms of use"), "D-pad moves through individual links")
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
		if shell.screen == &"settings":
			heading_path = "%SettingsTitle"
		for path in [heading_path, "%Scroll", "%Menu"]:
			var control: Control = shell.get_node(path)
			_expect(area.encloses(control.get_global_rect()), "%s fits %s at %s" % [shell.screen, control.name, pixels])
		var heading: Control = shell.get_node(heading_path)
		var size_name := "normal_font_size" if heading is RichTextLabel else "font_size"
		var physical_height := heading.get_theme_font_size(size_name) * heading.get_screen_transform().get_scale().y
		_expect(physical_height >= 22.0, "%s retains a readable heading at %s" % [shell.screen, pixels])
	root.size = Vector2i(960, 540)
	await process_frame


## Change all four mixer channels, the display choices and captions with keyboard and controller
## input, then confirm they survive a preferences reload or a game relaunch.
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
	# The font file starts at weight 100. Read the shaped font RID to catch variation
	# keys silently ignored by the resource importer, even when the declared value looks valid.
	var server := TextServerManager.get_primary_interface()
	var body_font: Font = volume.get_theme_default_font()
	var command_font: Font = volume.get_theme_font("font", "Button")
	_expect(server.font_get_variation_coordinates(body_font.get_rids()[0]).get("weight") == 500.0
			and server.font_get_variation_coordinates(command_font.get_rids()[0]).get("weight") == 600.0,
			"Live body and command fonts select readable weights")
	var levels := {&"Master": new_volume}
	for bus: StringName in [&"Dialogue", &"Music", &"Effects"]:
		var fader: HSlider = panel.get_node("%" + String(bus)).slider
		fader.grab_focus()
		await _tap(KEY_LEFT)
		levels[bus] = fader.value
		_expect(fader.value < 100.0, "Left lowers the %s fader" % bus)
	# Read every channel after all four moved, so a fader that also changes another channel shows.
	for bus: StringName in levels:
		var live := db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus)))
		_expect(is_equal_approx(live, levels[bus] / 100.0), "%s keeps its own live mixer level" % bus)
	_expect(shell.get_node("MenuMusic").bus == &"Music", "The title score plays through the Music channel")
	_button("Display").grab_focus()
	await _tap_button(JOY_BUTTON_A)
	var frame_limit: Button = panel.get_node("%FrameLimit")
	frame_limit.grab_focus()
	await _tap(KEY_ENTER)
	_expect(Engine.max_fps == 120 and Engine.physics_ticks_per_second == 120, "120 FPS also updates actor poses at 120 ticks")
	var reflections: Button = panel.get_node("%Reflections")
	reflections.grab_focus()
	await _tap(KEY_ENTER)
	var fullscreen: Button = panel.get_node("%Fullscreen")
	fullscreen.grab_focus()
	await _tap(KEY_ENTER)
	var restored := Preferences.new()
	restored.restore()
	_expect(restored.frame_limit == 120 and not restored.floor_reflections and restored.fullscreen, "Display choices survive a preferences reload")
	# Back to a window. Reflections stay off, so _check_bay sees the saved choice reach a new room.
	await _tap(KEY_ENTER)
	frame_limit.grab_focus()
	await _tap(KEY_ENTER)
	_expect(Engine.max_fps == 30, "Battery-saving frame limit applies")
	await _tap(KEY_ENTER)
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
	_button("Controls").grab_focus()
	await _tap(KEY_ENTER)
	_expect(panel.get_node("%Keyboard").is_visible_in_tree() and panel.get_node("%Controller").is_visible_in_tree(), "The controls reference includes desktop and gamepad bindings")
	await _tap(KEY_ESCAPE)
	_expect(shell.screen == &"title", "Back from settings returns to the title")
	shell.free()
	await _launch(true)
	var mix_restored := levels.keys().all(func(bus: StringName) -> bool: return is_equal_approx(shell.preferences.levels[bus], levels[bus]))
	_expect(shell.preferences.large_captions and shell.preferences.reduced_motion and mix_restored, "Relaunch restores all four mixer channels, caption size and reduced motion")


## Confirm the order, refusal, pause and exit before handing control to the workshop.
func _check_bay() -> bool:
	await _press_menu("Play")
	if not _expect(shell.screen == &"slots", "Play opens the save slots"):
		return false
	for slot in range(1, 4):
		_expect(_button("Slot %d · Empty" % slot) != null, "Fresh slot %d is empty" % slot)
	await _press_menu("Slot 1 · Empty")
	if not _expect(_room_is("charging_bay") and Saves.read_slot(1).get("checkpoint") == Saves.BAY,
			"Starting slot 1 saves the charging bay"):
		return false
	_expect(not shell.get_node("MenuMusic").playing, "Menu score clears the cinematic dialogue")
	var bay: Node = shell.room
	_expect(not bay.floor_reflections, "Switching reflections off reaches the next room")
	await _check_bay_title(bay)
	var door: Node2D = bay.get_node("WorkshopPassage")
	_expect(is_zero_approx(door.openness), "The workshop door is shut while WOLF is docked")
	_expect(await _until(func() -> bool: return door.openness > 0.99), "Passage opens for the departing engineer")
	_expect(await _until(func() -> bool: return door.openness == 0.0), "Engineer clears the bay before the passage shuts")
	_expect(bay.elapsed >= bay.CLEAR_BAY and bay.beat == bay.Beat.DOCKED, "WOLF is alone before the order")
	var field_case: Node2D = bay.get_node("FieldKit")
	_expect(field_case.get_node("ClosedCase").visible and not field_case.get_node("Slate").visible, "Engineer leaves the closed kit in the room")
	var saw_order: bool = await _until(func() -> bool: return bay.beat == bay.Beat.ORDER)
	_expect(saw_order, "WOLF wakes to the order without player input")
	_expect(is_zero_approx(bay.gate_openness()), "The end gate is shut while WOLF hears the order")
	_expect(bay.get_node("Intercom").playing, "The intercom plays the Director order")
	_expect(bay.caption_size > 24, "The restored large-caption setting applies to the order")
	await _tap(KEY_ESCAPE)
	_expect(shell.screen == &"pause", "Escape pauses the opening")
	_expect(not shell.get_node("%RoomPrompt").visible, "Pause removes the room prompt")
	await _check_credits(&"pause")
	await _check_live_reflections(bay)
	var paused_at: float = bay.elapsed
	await _frames(120)
	_expect(is_equal_approx(bay.elapsed, paused_at), "Pausing holds the action while the order is on screen")
	await _tap_button(JOY_BUTTON_B)
	_expect(shell.screen == &"play", "East face button resumes from pause")
	_expect(await _until(func() -> bool: return bay.bolt_release() > 0.0), "The lock begins to withdraw")
	_expect(is_zero_approx(bay.gate_openness()), "The gate stays down while the bolt withdraws")
	var rising := await _until(func() -> bool: return bay.gate_openness() > 0.0 and bay.gate_openness() < 1.0)
	_expect(bay.call_strength() > 0.99, "The Director remains on the wall screen as the grille rises")
	_expect(rising and is_equal_approx(bay.bolt_release(), 1.0) and bay.beat == bay.Beat.ORDER and is_zero_approx(bay.paddle_down()), "The Director releases the stall before WOLF touches the cutoff")
	_expect(await _until(func() -> bool: return bay.beat == bay.Beat.REFUSE), "WOLF initiates his refusal")
	_expect(is_equal_approx(bay.gate_openness(), 1.0), "WOLF can already leave when he refuses")
	_expect(await _until(func() -> bool: return bay.beat == bay.Beat.LEAVE), "WOLF leaves the cage on his own")
	_expect(is_equal_approx(bay.gate_openness(), 1.0), "The end gate clears the lane before WOLF walks")
	_expect(is_zero_approx(bay.call_strength()), "The wall screen is dark after the refusal")
	if not await _check_crossing(bay, door):
		return false
	return _expect(await _until(func() -> bool: return _room_is("workshop")), "The cinematic crosses into the workshop without input")


## Turn reflections back on from Pause and confirm the paused room's flag changes at once, then return
## to Pause. Only the flag is checked here: the frozen room redraws its floor when play resumes, because
## each room queues its redraw from _process. The workshop check confirms the next room keeps them on.
func _check_live_reflections(room: Node) -> void:
	await _press_menu("Settings")
	_button("Display").grab_focus()
	await _tap(KEY_ENTER)
	var reflections: Button = shell.get_node("%Menu/SettingsPanel").get_node("%Reflections")
	reflections.grab_focus()
	await _tap(KEY_ENTER)
	_expect(reflections.button_pressed and room.floor_reflections and shell.preferences.floor_reflections,
			"Reflections switched on from Pause reach the paused room")
	await _tap(KEY_ESCAPE)
	_expect(shell.screen == &"pause", "Back from settings returns to Pause")


## Observe each threshold in the normal walk so a fully open final pose cannot mask a late door.
func _check_crossing(bay: Node, door: Node2D) -> bool:
	_expect(is_zero_approx(door.openness), "The workshop shutter waits until WOLF leaves the charging pad")
	var opening := await _until(func() -> bool: return door.openness > 0.0 and door.openness < 1.0)
	if not _expect(opening, "The workshop shutter travels through a partially open pose"):
		return false
	_expect(bay.wolf_feet().x > bay.PAD_X and bay.wolf_leading_x() < door.position.x, "The shutter starts opening on WOLF's approach")
	var clear := await _until(func() -> bool: return is_equal_approx(door.openness, 1.0))
	_expect(clear and bay.wolf_leading_x() < door.position.x, "The entire shutter clears before WOLF's muzzle reaches the threshold")
	_expect(not bay.pad_charging(), "The wireless pad switches off as WOLF walks away")
	var crossing := await _until(func() -> bool: return bay.wolf_leading_x() >= door.position.x)
	var view := root.get_visible_rect().size
	var wide_scale := minf(view.x / bay.STAGE_SIZE.x, view.y / bay.STAGE_SIZE.y)
	_expect(is_equal_approx(bay.scale.x, wide_scale), "The shot is wide before WOLF crosses the open door")
	_expect(crossing and is_equal_approx(door.openness, 1.0), "WOLF enters through the open doorway")
	return await _until(func() -> bool: return bay.wolf_cleared_exit())


## Compare the wide opening and the file insert on the normal timeline with both camera settings.
func _check_bay_title(bay: Node) -> void:
	var mark: RichTextLabel = bay.get_node("StoryMark")
	var initial_frame: Transform2D = bay.transform
	var visible_title := await _until(func() -> bool: return mark.visible and mark.modulate.a > 0.9)
	_expect(visible_title and mark.get_parsed_text() == "WOLF//\nOVERRIDE", "The live dock carries the cover wordmark")
	_expect(bay.pad_charging() and bay.beat == bay.Beat.DOCKED, "The sleeping wolf is still on charge under the title")
	_expect(bay.reduced_motion == shell.preferences.reduced_motion, "The bay receives the saved camera preference")
	if bay.reduced_motion:
		_expect(bay.transform.is_equal_approx(initial_frame), "Reduced motion holds the wide frame through the opening")
	bay.set_reduced_motion(true)
	var wide_scale: float = bay.scale.x
	bay.set_reduced_motion(false)
	_expect(is_equal_approx(bay.scale.x, wide_scale), "The wide shot includes the engineer at the charger")
	bay.set_reduced_motion(shell.preferences.reduced_motion)
	await _until(func() -> bool: return not mark.visible)
	_expect(bay.beat == bay.Beat.DOCKED, "The in-story title clears before the Director speaks")
	await _until(func() -> bool: return bay.elapsed >= bay.RECORD_REVEAL + 0.6)
	var file: Sprite2D = bay.get_node("FieldKit/Slate/File")
	_expect(file.is_visible_in_tree() and is_equal_approx(file.modulate.a, 1.0), "The engineer raises a lit digital file")
	_expect(is_equal_approx(bay.scale.x, wide_scale), "Reduced motion keeps the wide frame during the file reveal")
	bay.set_reduced_motion(false)
	_expect(bay.scale.x > wide_scale, "The file has a closer shot once the engineer opens it")
	bay.set_reduced_motion(shell.preferences.reduced_motion)
	var display: Sprite2D = bay.get_node("DirectorFeed")
	_expect(await _until(func() -> bool: return display.visible and float(display.material.get_shader_parameter("jaw")) > 0.55), "The Director visibly speaks on the repair call")
	_expect(await _until(func() -> bool: return display.visible and is_zero_approx(float(display.material.get_shader_parameter("jaw")))), "His mouth closes between spoken sounds")


## Check the doorway pause, the choice to stay and movement after the cinematic.
func _check_workshop() -> void:
	var workshop: Node = shell.room
	var door: Node2D = workshop.get_node("WorkshopPassage")
	_expect(is_equal_approx(door.openness, 1.0), "The workshop side is open when control reaches the engineer")
	_expect(workshop.floor_reflections, "Reflections turned on in one room stay on in the next")
	var engineer_start: float = workshop.engineer_x
	_expect(Saves.read_slot(1).get("checkpoint") == Saves.ARRIVAL, "Crossing the passage saves the workshop entrance")

	Input.action_press(&"ui_left")
	_expect(await _until(func() -> bool: return workshop.door_wait > 0.0), "WOLF reaches the doorway")
	var threshold_x: float = workshop.wolf_x
	await _frames(30)
	_expect(workshop.engineer_x < engineer_start, "Engineer steps back during the doorway pause")
	Input.action_release(&"ui_left")
	Input.action_press(&"ui_right")
	var backed_away: float = workshop.engineer_x
	await _frames(12)
	Input.action_release(&"ui_right")
	await _frames(2)
	_expect(is_equal_approx(Saves.read_slot(1).engineer_x, workshop.engineer_x), "Stopping during the doorway pause saves the engineer position")
	_expect(workshop.engineer_x > backed_away, "Engineer can return before WOLF settles")
	_expect(is_equal_approx(workshop.wolf_x, threshold_x), "WOLF pauses at the doorway")
	_expect(await _until(func() -> bool: return workshop.glance > 0.9), "WOLF looks back at the exit while the engineer waits")
	_expect(await _until(func() -> bool: return workshop.rest_pose >= 1.0), "WOLF chooses to stay without an interaction")
	_expect(is_zero_approx(door.openness), "Lockdown seals the passage as WOLF settles")



## Resume on a fresh launch with the same foot mark, closed shutter and settled companion.
## A second occupied slot must survive cancelling or confirming the deletion of the first.
func _check_saved_run() -> void:
	await _frames(2)
	var x: float = shell.room.engineer_x
	var direction: float = shell.room.facing
	var saved := Saves.read_slot(1)
	if not _expect(saved.get("checkpoint") == Saves.CONTROL and is_equal_approx(saved.get("engineer_x", -1.0), x), "Stopped engineer movement is saved"):
		return
	shell.free()
	await _launch(true)
	await _press_menu("Play")
	await _press_menu("Slot 1 · Workshop · 100%")
	await _press_menu("Continue")
	if not _expect(_room_is("workshop"), "Continue reopens the saved workshop"):
		return
	_expect(is_equal_approx(shell.room.engineer_x, x) and is_equal_approx(shell.room.facing, direction)
			and shell.room.rest_pose == 1.0 and shell.room.get_node("WorkshopPassage").openness == 0.0,
			"The engineer, WOLF and shutter resume at the playable checkpoint")
	await _return_to_title()
	await _press_menu("Play")
	await _press_menu("Slot 3 · Empty")
	_expect(_room_is("charging_bay") and Saves.read_slot(1) == saved, "A new slot leaves the first checkpoint intact")
	await _return_to_title()
	await _press_menu("Play")
	await _press_menu("Slot 1 · Workshop · 100%")
	await _press_menu("Delete save")
	_expect(shell.get_node("%Heading").text == "Delete slot 1?" and root.gui_get_focus_owner() == _button("Keep save"),
			"Delete names the slot and defaults to keeping it")
	await _tap_button(JOY_BUTTON_B)
	_expect(shell.screen == &"slot" and Saves.read_slot(1) == saved, "Back cancels deletion")
	await _press_menu("Delete save")
	await _press_menu("Delete save")
	_expect(shell.screen == &"slots" and Saves.read_slot(1).is_empty() and Saves.read_slot(3).get("checkpoint") == Saves.BAY,
			"Confirmed deletion clears exactly the selected slot")
	await _tap(KEY_ESCAPE)
	await _check_earlier_checkpoints()
	await _check_damaged_slots()


## Show the 0% and 50% captions while slot 3 holds the charging bay and slot 1 the workshop doorway,
## then resume each from its row: the bay from the dock, and the doorway with the saved engineer.
func _check_earlier_checkpoints() -> void:
	_expect(Saves.write_slot(1, DOORWAY) == OK, "A doorway checkpoint can be written to slot 1")
	await _press_menu("Play")
	_expect(_button("Slot 1 · Workshop doorway · 50%") != null and _button("Slot 3 · Charging bay · 0%") != null,
			"Slot rows show 50% at the workshop doorway and 0% in the charging bay")
	await _press_menu("Slot 3 · Charging bay · 0%")
	await _press_menu("Continue")
	_expect(_room_is("charging_bay") and shell.room.beat == shell.room.Beat.DOCKED and Saves.read_slot(3).get("checkpoint") == Saves.BAY,
			"Continue on a charging-bay slot reopens the bay with WOLF docked")
	await _return_to_title()
	await _press_menu("Play")
	await _press_menu("Slot 1 · Workshop doorway · 50%")
	await _press_menu("Continue")
	if not _expect(_room_is("workshop"), "Continue on a doorway slot reopens the workshop"):
		return
	_expect(is_equal_approx(shell.room.engineer_x, DOORWAY.engineer_x) and shell.room.facing == DOORWAY.facing and shell.room.rest_pose == 0.0,
			"The doorway checkpoint restores the engineer's mark and facing before WOLF settles")
	await _return_to_title()


## Damaged files and checkpoints from a newer game stay occupied as "Unreadable save" until the
## player confirms deletion, so starting a game in that row can never overwrite them silently.
func _check_damaged_slots() -> void:
	var valid := '{"version": %d, "checkpoint": "%s", "engineer_x": 300.0, "facing": 1}' % [Saves.VERSION, Saves.CONTROL]
	_write_slot_text(1, valid)
	_expect(Saves.read_slot(1).get("checkpoint") == Saves.CONTROL, "The undamaged sample reads as a workshop checkpoint")
	# Each sample breaks one rule of the valid file above. 1e999 overflows to infinity, and Godot
	# prints "WARNING: Exponent too high" for it, which the log check in check-game.sh allows.
	var damaged := {
		"a newer game's checkpoint": JSON.stringify({"version": Saves.VERSION + 1, "checkpoint": "future"}),
		"a write cut off part way": valid.left(valid.length() / 2),
		"JSON that is not an object": "[1, 2, 3]",
		"a position written as text": valid.replace("300.0", '"300"'),
		"an infinite position": valid.replace("300.0", "1e999"),
		"a half turn": valid.replace('"facing": 1', '"facing": 0.5'),
		"more than MAX_BYTES": valid + " ".repeat(Saves.MAX_BYTES),
	}
	for problem: String in damaged:
		_write_slot_text(1, damaged[problem])
		_expect(Saves.read_slot(1).get("checkpoint") == Saves.UNREADABLE, "A slot holding %s reads as unreadable" % problem)
	# The menus treat every unreadable file alike; drive them with the most likely one, a cut-off write.
	var cut_off: String = damaged["a write cut off part way"]
	_write_slot_text(1, cut_off)
	await _press_menu("Play")
	await _press_menu("Slot 1 · Unreadable save")
	_expect(shell.screen == &"slot" and root.gui_get_focus_owner() == _button("Back"), "An unreadable slot cannot be silently overwritten")
	await _press_menu("Delete save")
	await _press_menu("Keep save")
	_expect(FileAccess.get_file_as_string(Saves._path(1)) == cut_off, "Keeping an unreadable save leaves its file untouched")
	await _press_menu("Delete save")
	await _press_menu("Delete save")
	_expect(Saves.read_slot(1).is_empty() and _button("Slot 1 · Empty") != null, "A confirmed deletion can reclaim the unreadable slot")
	await _tap(KEY_ESCAPE)


## Write raw text where the game keeps a slot, as a damaged disk or a hand edit would leave it.
func _write_slot_text(slot: int, text: String) -> void:
	var file := FileAccess.open(Saves._path(slot), FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Leave play through Pause and confirm "Return to title", the route a player takes.
func _return_to_title() -> void:
	await _tap(KEY_ESCAPE)
	await _press_menu("Return to title")
	await _press_menu("Return to title")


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
	await _touch_menu("Display")
	var toggle: Button = shell.find_child("CaptionSize", true, false)
	_expect(toggle.custom_minimum_size.y >= OpeningTouchControls.MENU_ROW_HEIGHT, "Mobile settings use full-height touch rows")
	_expect(not shell.get_node("%Menu/SettingsPanel").get_node("%Fullscreen").visible, "The touch menu contains mobile display settings")
	var awake: Button = shell.get_node("%Menu/SettingsPanel").get_node("%KeepAwake")
	_expect(awake.is_visible_in_tree(), "The handheld display setting is available instead of fullscreen")
	var before := toggle.button_pressed
	await _touch_tap(toggle.get_global_rect().get_center())
	_expect(toggle.button_pressed != before, "The caption-size switch accepts a tap")
	# The switch sits below the fold on this portrait tablet, so bring it into view as a swipe would.
	shell.get_node("%Scroll").ensure_control_visible(awake)
	await _frames(2)
	await _touch_tap(awake.get_global_rect().get_center())
	var reloaded := Preferences.new()
	reloaded.restore()
	_expect(not awake.button_pressed and not reloaded.keep_screen_awake, "The keep-awake switch accepts a tap and survives a preferences reload")
	var display_scroll: ScrollContainer = shell.get_node("%Scroll")
	root.size = Vector2i(932, 360)
	await _frames(3)
	display_scroll.scroll_vertical = 0
	var scroll_before := display_scroll.scroll_vertical
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.factor = 1.0
	wheel.position = root.get_final_transform() * display_scroll.get_global_rect().get_center()
	Input.parse_input_event(wheel)
	Input.flush_buffered_events()
	await _frames(2)
	_expect(display_scroll.scroll_vertical > scroll_before, "The compact Display page scrolls while the pointer is over its rows")
	root.size = Vector2i(1024, 1366)
	await _frames(3)
	await _touch_menu("Back")
	await _touch_menu("Credits")
	_expect(shell.screen == &"credits", "A touch opens credits")
	var opened: Array[String] = []
	shell.open_credit_url = func(url: String) -> Error:
		opened.append(url)
		return OK
	var privacy := _button("Privacy policy")
	if privacy:
		shell.get_node("%Scroll").ensure_control_visible(privacy)
		await _frames(2)
		await _touch_tap(privacy.get_global_rect().get_center())
	_expect(opened == ["https://wolfoverride.mrdemonwolf.dev/docs/privacy/"], "A touch on a credit link requests the matching browser URL once")
	var toolbar_back: Button = shell.get_node("%CreditsBar/Back")
	_expect(shell.get_node("%Scroll").scroll_vertical > 0 and root.get_visible_rect().encloses(toolbar_back.get_global_rect()), "Back stays on screen at the credit links")
	await _touch_tap(toolbar_back.get_global_rect().get_center())
	_expect(shell.screen == &"title", "Pinned Back returns directly to title from the links")
	await _touch_menu("Play")
	await _touch_menu("Slot 2 · Empty")
	if not _expect(await _wait_room("charging_bay"), "A touch on an empty slot enters the charging bay"):
		return
	var prompt: RoomPrompt = shell.get_node("%RoomPrompt")
	var deck: OpeningTouchControls = shell.get_node("%TouchControls")
	_expect(deck.visible and not deck.left.visible, "Only Pause is exposed before engineer control")
	_expect(not shell.get_node("MenuMusic").playing, "Menu score clears the cinematic dialogue")
	var bay: Node = shell.room
	if not _expect(await _until(func() -> bool: return bay.beat == bay.Beat.ORDER), "The touch player can listen to the order"):
		return
	await _frames(2)
	_expect(prompt.visible, "The Director has subtitles on touch")
	if not await _until(func() -> bool: return _room_is("workshop")):
		_expect(false, "The cutscene crosses rooms automatically")
		return
	var shop: Node = shell.room
	_expect(not deck.left.visible, "Touch arrows wait until the cinematic ends")
	await _until(func() -> bool: return deck.left.visible)
	_expect(shop.rest_pose == 0.0, "Touch movement appears before WOLF settles")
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
	for pixels: Vector2i in [Vector2i(932, 430), Vector2i(2796, 1290)]:
		root.size = pixels
		await _frames(3)
		var room_width: float = shop.STAGE_SIZE.x * shop.scale.x
		_expect(is_equal_approx(room_width, root.get_visible_rect().size.x), "Workshop fills the phone width at %s" % pixels)
	_touch_finger(deck.right.position, true, 0)
	await _frames(35)
	_touch_finger(deck.right.position, false, 0)
	var approached_x: float = shop.engineer_x
	_touch_finger(deck.left.position, true, 0)
	await _frames(30)
	_touch_finger(deck.left.position, false, 0)
	_expect(shop.engineer_x < approached_x, "Touch lets the engineer approach and step back")
	_expect(await _until(func() -> bool: return shop.rest_pose >= 1.0), "WOLF chooses to stay on the touch route")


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


## Move real keyboard focus to a command, then send the same press as a player.
func _press_menu(caption: String) -> void:
	var button := _button(caption)
	if button:
		button.grab_focus()
		await _tap(KEY_ENTER)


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
		var edge := event.duplicate() as InputEvent
		edge.pressed = down
		Input.parse_input_event(edge)
		Input.flush_buffered_events()
		await physics_frame


## Wait count simulation ticks; check-game.sh fixes their duration at 1/60 second.
func _frames(count: int) -> void:
	for _step in count:
		await physics_frame


## Ten simulated seconds leave room for the longest single actor beat.
func _until(condition: Callable) -> bool:
	for _step in 2100:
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
	# The mixer releases stopped studio, title and room streams on real callbacks, even at fixed FPS.
	for _mix in 6:
		OS.delay_msec(25)
		await process_frame
	if failures.is_empty():
		if boot_only:
			print("Configured startup reached the title with looping music and released the scene.")
		else:
			print("Opening route, input, settings navigation and viewport checks passed.")
	quit(0 if failures.is_empty() else 1)
