extends SceneTree
## Runs the configured entry scene with keyboard, controller and native touch events on an isolated Godot user directory.
## scripts/check-game.sh fixes simulation at 60 frames/second. --boot-only checks the cold launch in a fresh process.
## Every run ends through the game's own exit, a quit_cleanly that ends in MixerSync.stop_sounds_and_quit: --boot-only
## by Android Back on the title, --boot-only --close-in-settings by closing the window in Settings while its test tone
## plays, the full route by closing the window mid-walk, and --close-at-ident by closing the window on the studio card.
## check-game.sh runs --close-at-ident in real time, without --fixed-fps, for the first-launch hold.
## --skip-mixer-wait cuts the mixer wait out of stop_sounds_and_quit before the studio card loads, a broken copy that
## scripts/check-game.sh expects to leak the sound playing at the exit.

const Saves := preload("res://storage/opening_saves.gd")
const JsonFile := preload("res://storage/json_file.gd")
const Preferences := preload("res://ui/opening_settings.gd")
const Workshop := preload("res://scenes/workshop.gd")
const MixerSync := preload("res://audio/mixer_sync.gd")
## A doorway checkpoint as the game writes one when the engineer stops during WOLF's pause in the
## doorway: stepped back to 300 world px, left of the workshop's starting mark, and facing left (-1),
## so a resume that drops either field shows.
const DOORWAY := {"checkpoint": Saves.ARRIVAL, "engineer_x": 300.0, "facing": -1.0}

var boot_only := "--boot-only" in OS.get_cmdline_user_args()
var skip_mixer_wait := "--skip-mixer-wait" in OS.get_cmdline_user_args()
var close_at_ident := "--close-at-ident" in OS.get_cmdline_user_args()
var close_in_settings := "--close-in-settings" in OS.get_cmdline_user_args()
var main: PackedScene
var shell: Node
var failures: PackedStringArray = []


## Start the route once the SceneTree is ready to add the shell.
func _initialize() -> void:
	_run.call_deferred()


## Check all screens through the normal menu, scene loader and movement loop.
func _run() -> void:
	var isolated_root := OS.get_environment("WOLF_TEST_USER_ROOT")
	if not _expect(not isolated_root.is_empty() and OS.get_user_data_dir().begins_with(isolated_root + "/"),
			"Run scripts/check-game.sh to test settings in a temporary user directory"):
		quit(1)
		return
	if skip_mixer_wait and not _break_mixer_wait():
		quit(1)
		return
	main = load(ProjectSettings.get_setting("application/run/main_scene"))
	root.size = Vector2i(960, 540)
	if close_at_ident:
		await _check_close_at_ident()
		return
	if not boot_only:
		_check_preference_files()
		_check_save_publish()
		await _check_studio_retry()
	await _launch()
	_expect(shell.screen == &"title", "Start at the title screen")
	var music: AudioStreamPlayer = shell.get_node("MenuMusic")
	_expect(music.playing and music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Title music plays and loops")
	var quit_row := _button("Quit")
	_expect(quit_row != null and quit_row.pressed.is_connected(shell.quit_cleanly), "The title's Quit leaves through quit_cleanly")
	if boot_only and close_in_settings:
		if await _open_settings():
			await _finish(_close_with_test_tone, "Closing the window in Settings quits the game")
		else:
			await _finish()
		return
	if boot_only:
		await _finish(_system_back, "Android Back on the title quits the game")
		return
	var wordmark: TextureRect = shell.get_node("%CorridorCover/Wordmark")
	_expect(wordmark.is_visible_in_tree() and wordmark.texture != null and wordmark.accessibility_name == "WOLF//OVERRIDE", "The cover title preserves the two slashes")
	var build_version: Label = shell.get_node("%TitleFooter/BuildVersion")
	_expect(build_version.is_visible_in_tree() == OS.is_debug_build()
			and build_version.text == "v%s" % ProjectSettings.get_setting("application/config/version"),
			"The title reads its development build label from the project version")
	_check_focus_style()
	await _tap(KEY_DOWN)
	_expect(shell.get_node("MenuHover").playing, "Moving between menu rows ticks")
	await _tap(KEY_UP)
	_check_asset_register()
	await _check_layout()
	await _check_credits(&"title")
	await _check_settings()
	await _check_system_back()
	if not await _check_bay():
		_finish()
		return
	await _check_workshop()
	await _check_saved_run()
	await _check_touch_route()
	await _finish(_close_mid_walk, "Closing the window quits the game")


## Start the configured main scene and wait for the title. Use a fresh instance on every relaunch.
func _launch(skip_ident: bool = false, touch_launch: bool = false) -> void:
	var studio: Control = main.instantiate()
	root.add_child(studio)
	current_scene = studio
	var bar: ProgressBar = studio.get_node("Stage/LoadBar")
	var logo_bounds: Rect2 = studio.get_node("CorridorCover/Wordmark").get_global_rect()
	if studio._preferences.studio_intro_seen:
		_expect(not studio.get_node("Signature").playing and not studio.get_node("Stage/Credit").visible,
				"A repeat launch loads without replaying the studio cue")
	_expect(bar.is_visible_in_tree() and studio.get_node("Stage/Status").text == "Loading",
			"Startup shows a single loading readout")
	_expect(is_zero_approx(bar.value), "Startup starts progress at zero")
	if not boot_only and not skip_ident and not touch_launch:
		studio.set_process(false)
		await _check_studio_sizes(studio, bar)
		studio.set_process(true)
	elif touch_launch:
		await _touch_tap(root.get_visible_rect().get_center())
	elif skip_ident:
		await _tap(KEY_ENTER)
	var deadline := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < deadline:
		if current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn":
			break
		OS.delay_msec(2)
		await process_frame
	shell = current_scene
	if not _expect(is_instance_valid(shell) and shell.scene_file_path == "res://scenes/main.tscn", "The studio ident opens the title menu"):
		quit(1)
		return
	_expect(shell.get_node("%CorridorCover/Wordmark").get_global_rect().is_equal_approx(logo_bounds),
			"The wordmark stays still between loading and the menu")
	_expect(shell.preferences.studio_intro_seen, "A successful title handoff records the first studio intro")
	await process_frame


## Plant preference files the way a shared "preset" would arrive and expect restore() to run no
## code, keep only well-typed values, and migrate the legacy ConfigFile to JSON once.
func _check_preference_files() -> void:
	_expect(JsonFile.erase(Preferences.PATH) == OK, "The legacy migration fixture starts without a current preferences file")
	# The payload sets this meta from its _init when ConfigFile.load builds it.
	var payload := "Object(RefCounted,\"script\":Object(GDScript,\"script/source\":\"extends RefCounted\\nfunc _init() -> void:\\n\\tEngine.set_meta(&\\\"planted_preferences\\\", true)\\n\"))"
	_write_text(Preferences.LEGACY_PATH, "[audio]\n\nmaster=%s\ndialogue=55.0\n\n[text]\n\nlarge_captions=true\n\n[display]\n\nframe_limit=30\nfloor_reflections=Resource(\"user://planted.gd\")\n" % payload)
	var migrated := Preferences.new()
	migrated.restore()
	_expect(not Engine.has_meta(&"planted_preferences"), "A planted legacy preferences file runs no code")
	_expect(is_equal_approx(migrated.levels[&"Master"], Preferences.MIX_DEFAULTS[&"Master"]) and migrated.floor_reflections,
			"Object and Resource values in legacy preferences fall back to defaults")
	_expect(is_equal_approx(migrated.levels[&"Dialogue"], 55.0) and migrated.large_captions and migrated.frame_limit == 30,
			"Plain legacy values migrate")
	_expect(not FileAccess.file_exists(Preferences.LEGACY_PATH) and FileAccess.file_exists(Preferences.PATH),
			"The legacy file is replaced by JSON after migrating")
	var reread := Preferences.new()
	reread.restore()
	_expect(is_equal_approx(reread.levels[&"Dialogue"], 55.0) and reread.large_captions and reread.frame_limit == 30,
			"Migrated preferences read back from JSON")
	_write_text(Preferences.PATH, JSON.stringify({"version": Preferences.VERSION, "master": payload, "large_captions": "true", "frame_limit": 45, "dialogue": 40}))
	var typed := Preferences.new()
	typed.restore()
	_expect(is_equal_approx(typed.levels[&"Master"], Preferences.MIX_DEFAULTS[&"Master"]) and not typed.large_captions
			and typed.frame_limit == Preferences.MATCH_DISPLAY and is_equal_approx(typed.levels[&"Dialogue"], 40.0),
			"Preferences keep only well-typed JSON values")
	_write_text(Preferences.PATH, JSON.stringify({"version": Preferences.VERSION, "dialogue": 40, "padding": "x".repeat(Preferences.MAX_BYTES)}))
	var oversized := Preferences.new()
	oversized.restore()
	_expect(is_equal_approx(oversized.levels[&"Dialogue"], Preferences.MIX_DEFAULTS[&"Dialogue"]), "An oversized preferences file is ignored")
	_write_text(Preferences.PATH, "{")
	_write_text(Preferences.LEGACY_PATH, "[audio]\ndialogue=73\n")
	JsonFile.rename_override = func(from: String, _to: String) -> Error:
		DirAccess.remove_absolute(from)
		return FAILED
	var recovered := Preferences.new()
	recovered.restore()
	JsonFile.rename_override = Callable()
	_expect(is_equal_approx(recovered.levels[&"Dialogue"], 73.0) and FileAccess.file_exists(Preferences.LEGACY_PATH),
			"Unreadable JSON restores the legacy preferences and a failed write preserves them")
	recovered.restore()
	var persisted := Preferences.new()
	persisted.restore()
	_expect(is_equal_approx(persisted.levels[&"Dialogue"], 73.0) and not FileAccess.file_exists(Preferences.LEGACY_PATH),
			"The legacy preferences are cleared after a successful recovery")
	var future := JSON.stringify({"version": Preferences.VERSION + 1, "dialogue": 25})
	_write_text(Preferences.PATH, future)
	persisted.restore()
	_expect(persisted.save() != OK and FileAccess.get_file_as_string(Preferences.PATH) == future,
			"Saving settings in an older game leaves newer-format preferences intact")
	_expect(JsonFile.erase(Preferences.PATH) == OK, "Clear the preferences fixture and its backup before the opening")


## Reproduce Godot 4.7.2's Windows replace, which deletes the destination before moving the new
## file in, and expect the previous checkpoint to survive a failed move. Uses slot 2, then clears it.
func _check_save_publish() -> void:
	var previous := {"checkpoint": Saves.ARRIVAL}
	var newer := {"checkpoint": Saves.CONTROL, "engineer_x": 300.0, "facing": 1.0}
	var path := Saves._path(2)
	_expect(Saves.write_slot(2, previous) == OK and Saves.read_slot(2) == previous, "A checkpoint publishes")
	# The move fails after the delete, and a scanner also takes the new file, so no copy can follow.
	JsonFile.rename_override = func(from: String, to: String) -> Error:
		DirAccess.remove_absolute(to)
		DirAccess.remove_absolute(from)
		return FAILED
	_expect(Saves.write_slot(2, newer) != OK and Saves.read_slot(2) == previous,
			"A failed Windows-style replace keeps the previous checkpoint")
	# Only the move fails, so the copy fallback can publish.
	JsonFile.rename_override = func(_from: String, to: String) -> Error:
		DirAccess.remove_absolute(to)
		return FAILED
	_expect(Saves.write_slot(2, newer) == OK and Saves.read_slot(2) == newer, "A blocked move falls back to a copy")
	JsonFile.rename_override = Callable()
	_expect(Saves.write_slot(2, previous) == OK and Saves.read_slot(2) == previous,
			"An ordinary publish updates the primary checkpoint")
	_expect(not FileAccess.file_exists(path + JsonFile.TEMPORARY_SUFFIX), "A finished publish clears its temporary file")
	# Simulate the just-published file becoming unreadable without staging a backup by hand.
	_write_text(path, "{\"checkpoint\": \"con")
	_expect(Saves.read_slot(2) == newer, "A partial slot reads its backup")
	var recovered := Saves.read_slot_info(2)
	_expect(recovered.recovered and recovered.state == newer and recovered.modified == FileAccess.get_modified_time(path + JsonFile.BACKUP_SUFFIX),
			"Continue metadata uses the recovered checkpoint source file")
	_expect(Saves.erase(2) == OK and Saves.read_slot(2).is_empty() and not JsonFile.exists(path),
			"Deleting a slot removes its backup too")


## Fail the studio card's title load once, repair the scene file and press a key: the retry must
## read the file again. Godot's parse errors for the planted file are muted while it loads; muting
## also hides printerr, so the expectations run after messages are back on.
func _check_studio_retry() -> void:
	var broken := "user://broken_title.tscn"
	_write_text(broken, "[gd_scene format=3]\n[node name=\"Broken\" type=\"Node\"\nnot a scene")
	Engine.print_error_messages = false
	var studio: Control = main.instantiate()
	studio.title_path = broken
	root.add_child(studio)
	var failed := await _until(func() -> bool: return studio.load_error)
	root.size = Vector2i(320, 180)
	await _frames(3)
	var status: Label = studio.get_node("Stage/Status")
	var retry: Button = studio.get_node("Stage/Action")
	var offered := failed and retry.text == "Retry" and retry.has_focus()
	var bounds := root.get_visible_rect().grow(1)
	var visible := bounds.encloses(status.get_global_rect()) and bounds.encloses(retry.get_global_rect())
	var separated := status.get_global_rect().end.y < retry.get_global_rect().position.y
	var retry_pixels := retry.size.y * _rendered_y_scale(retry)
	var retry_layout := "%s, %s, %.2f px tall" % [status.get_global_rect(), retry.get_global_rect(), retry_pixels]
	root.size = Vector2i(960, 540)
	var quits := [0]
	studio.quit_app = func() -> void: quits[0] += 1
	studio.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_write_text(broken, "[gd_scene format=3]\n\n[node name=\"Repaired\" type=\"Node\"]\n")
	studio.set_process(false)
	await _tap(KEY_ENTER)
	var reloaded := await _until(func() -> bool:
		studio._poll_title()
		return studio.title != null)
	Engine.print_error_messages = true
	_expect(offered and visible and separated and retry_pixels >= 31.9,
			"Retry clears the load error and fits a small window with at least 32 px of hit area (%s)" % retry_layout)
	_expect(quits[0] == 1, "Android Back leaves the app from the studio card, even after a failed load")
	_expect(reloaded, "Retry starts a fresh load of the title")
	studio.free()
	DirAccess.remove_absolute(broken)


## Read the actual initial title action's theme states, including the transparent resting box.
## Blend the focus fill and edge over the console scrim and check their non-text contrast (3:1).
func _check_focus_style() -> void:
	var button := root.gui_get_focus_owner() as Button
	if not _expect(button == _button("New Game") and button != null, "New Game receives initial title focus"):
		return
	var focus := button.get_theme_stylebox("focus") as StyleBoxFlat
	var rest := button.get_theme_stylebox("normal")
	if not _expect(focus != null and rest is StyleBoxEmpty, "The title action has a cyan focus box and a clear resting state"):
		return
	var scrim := button.get_theme_color("ink", "Console")
	var focused_fill := scrim.blend(focus.bg_color)
	var edge := focused_fill.blend(focus.border_color)
	_expect(_contrast(edge, focused_fill) >= 3.0 and _contrast(edge, scrim) >= 3.0, "Focus stands out on the title action")
	_expect(focus.draw_center and focus.border_width_left > 0, "Focus fills and frames the focused title row")


## Transform local UI lengths to rendered px, including viewport stretch in headless tests.
func _rendered_y_scale(control: Control) -> float:
	return (root.get_final_transform() * control.get_global_transform_with_canvas()).y.length()


## WCAG relative-luminance contrast ratio between two opaque colours.
func _contrast(a: Color, b: Color) -> float:
	var first := a.srgb_to_linear().get_luminance()
	var second := b.srgb_to_linear().get_luminance()
	return (maxf(first, second) + 0.05) / (minf(first, second) + 0.05)


## Replace a user:// file with text, as a player, another program or a damaged disk would.
func _write_text(path: String, text: String) -> void:
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(text)
	output.close()


## Resize the live loading screen, including windows with the same aspect but different DPI scale.
func _check_studio_sizes(studio: Control, bar: ProgressBar) -> void:
	var status: Label = studio.get_node("Stage/Status")
	var track := bar.get_theme_stylebox(&"background") as StyleBoxFlat
	var fill := bar.get_theme_stylebox(&"fill") as StyleBoxFlat
	var ink := bar.get_theme_color(&"ink", &"Console")
	_expect(_contrast(track.bg_color, ink) >= 3.0 and _contrast(fill.bg_color, track.bg_color) >= 3.0,
			"Both the empty progress track and its filled portion stay visible")
	for dimensions: Vector2i in [Vector2i(320, 180), Vector2i(390, 844), Vector2i(1024, 768), Vector2i(2560, 1080), Vector2i(932, 430), Vector2i(2796, 1290), Vector2i(960, 540)]:
		studio.touch_enabled = dimensions.x in [390, 932, 2796]
		root.size = dimensions
		studio._fit()
		await process_frame
		await process_frame
		var bounds := root.get_visible_rect().grow(1.0)
		_expect(bounds.encloses(bar.get_global_rect()), "Studio progress bar fits %s" % dimensions)
		var cover: Control = studio.get_node("CorridorCover")
		var wordmark: TextureRect = cover.get_node("Wordmark")
		_expect(wordmark.is_visible_in_tree() and bounds.encloses(wordmark.get_global_rect())
				and cover.size.is_equal_approx(bounds.grow(-1.0).size)
				and wordmark.get_global_rect().end.y < status.get_global_rect().position.y,
				"The shared title stays above the loading readout at %s" % dimensions)
		_expect(status.get_global_rect().end.y <= bar.get_global_rect().position.y
				and is_equal_approx(bar.get_global_rect().position.x, status.get_global_rect().position.x),
				"Loading text and progress remain grouped at %s" % dimensions)
		var scale_y := root.get_final_transform().get_scale().y
		_expect(status.get_theme_font_size("font_size") * scale_y >= 11.9, "Loading text stays readable at %s" % dimensions)
		_expect(absf(bar.size.y * scale_y - 4.0) <= 0.1, "Startup progress stays 4 px thick at %s" % dimensions)


## Open Credits, verify the website handoff and use the D-pad to reach Back and licenses.
func _check_credits(origin: StringName) -> void:
	await _press_menu("Credits")
	_expect(not shell.get_node("%TitleFooter").is_visible_in_tree(), "Credits does not show the title footer")
	_expect(shell.get_node("MenuSelect").playing, "Selecting a menu row clicks")
	var summary: RichTextLabel = shell.get_node("%Menu/CreditsSummary")
	var words := summary.get_parsed_text()
	_expect(words.contains("Nathanial Henniges") and words.contains("Original concept, core story and creative vision"),
			"Credits keep the original creator billing in the game")
	var amber := summary.get_theme_color("amber", "Console").to_html(false)
	_expect(summary.text.contains("[color=#%s]CREATED BY" % amber), "The creator heading uses the Console amber")
	var website := _button("Full credits on the website")
	var terms := _button("Terms of Service")
	var privacy := _button("Privacy Policy")
	_expect(root.gui_get_focus_owner() == shell.get_node("%Toolbar/Back")
			and shell.get_node("%Scroll").scroll_vertical == 0, "Credits open at the creator billing")
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(root.gui_get_focus_owner() == website, "Moving down from Back reaches the full credits first")
	var original: Callable = shell.open_credit_url
	var opened: Array[String] = []
	shell.open_credit_url = func(url: String) -> Error:
		opened.append(url)
		return OK
	await _tap(KEY_ENTER)
	await _tap(KEY_UP)
	_expect(root.gui_get_focus_owner() == shell.get_node("%Toolbar/Back"), "Back is above the first Credits link")
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(root.gui_get_focus_owner() == terms, "Terms are the next direct link")
	await _tap_button(JOY_BUTTON_A)
	await _push_stick(1.0)
	_expect(root.gui_get_focus_owner() == privacy, "One stick push reaches Privacy directly")
	await _tap(KEY_ENTER)
	shell.open_credit_url = original
	_expect(opened == ["https://wolfoverride.mrdemonwolf.dev/credits/", "https://wolfoverride.mrdemonwolf.dev/terms/",
			"https://wolfoverride.mrdemonwolf.dev/privacy/"], "Each direct link requests its public website route")
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	var more := _button("Software and asset notices")
	var license: Button = shell.get_node("%Menu/Godot engine license")
	_expect(root.gui_get_focus_owner() == more and not license.is_visible_in_tree(),
			"Credits details start collapsed and their links stay out of navigation")
	await _tap_button(JOY_BUTTON_A)
	_expect(more.button_pressed and more.text == "Hide software and asset notices" and license.is_visible_in_tree(),
			"The controller expands credits details in place")
	var attribution: Label = shell.get_node("%Menu/NoticesSummary")
	_expect(attribution.visible and attribution.text.contains("CC0"), "The offline sound attribution is available in notices")
	if shell.preferences.large_captions:
		for label: Control in [website, terms, privacy, more, attribution, license]:
			var variation := label.theme_type_variation
			_expect(label.get_theme_font_size("font_size") > shell.get_node("%Console").theme.get_font_size("font_size", variation),
					"Large captions increase the Credits row %s" % label.name)
	for step in 4:
		await _tap_button(JOY_BUTTON_DPAD_DOWN)
		if root.gui_get_focus_owner() == license:
			break
	_expect(root.gui_get_focus_owner() == license, "D-pad Down reaches the first revealed resource")
	for step in 4:
		await _tap_button(JOY_BUTTON_DPAD_UP)
		if root.gui_get_focus_owner() == more:
			break
	await _tap(KEY_ENTER)
	_expect(root.gui_get_focus_owner() == more and more.text == "Software and asset notices" and not license.is_visible_in_tree(),
			"Collapsing the details leaves focus on the toggle")
	await _tap(KEY_ESCAPE)
	_expect(shell.screen == origin and root.gui_get_focus_owner() == _button("Credits"), "Back returns to the originating menu and focus")


## Every export preset packs all resources, so anything in res://assets ships whether or not
## the game loads it. Each packed resource there (imported media, .tres and .gdshader files)
## must be named, by path or uid, by some other scene, resource, script, shader or the
## project or export settings; a resource's own uid header does not count. Every file there
## must be an entry's path, one of its published copies or a licence text its
## terms_reference cites, not merely mentioned in prose. Every entry needs the fields listed in future_entry_fields.
## Reads source files only. The export checks verify that no test paths ship.
func _check_asset_register() -> void:
	var sources := {}
	for path: String in _files_under("res://", ["gd", "tscn", "tres", "gdshader", "godot", "cfg"]):
		# A test is never the reason an asset ships, so test code cannot keep one alive.
		if not path.begins_with("res://tests/"):
			sources[path] = FileAccess.get_file_as_string(path)
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/manifest.json"))
	var named := {}
	var cited := RegEx.create_from_string("apps/game/assets/[^\\s,;)\"']+")
	for entry: Dictionary in parsed.assets:
		named[entry.path] = true
		for copy: String in entry.get("published_copy", []):
			named[copy] = true
		for found: RegExMatch in cited.search_all(entry.terms_reference):
			named[found.get_string()] = true
	var paths := _files_under("res://assets", [])
	for path: String in paths:
		if path.get_extension() in ["import", "uid"] or path == "res://assets/manifest.json":
			continue
		if FileAccess.file_exists(path + ".import") or path.get_extension() in ["tres", "gdshader"]:
			var keys := ['"%s"' % path, '"%s"' % ResourceUID.id_to_text(ResourceLoader.get_resource_uid(path))]
			var used := sources.keys().any(func(source: String) -> bool:
				return source != path and keys.any(func(key: String) -> bool: return sources[source].contains(key)))
			_expect(used, "The game loads %s" % path)
		_expect(named.has("apps/game/" + path.trim_prefix("res://")), "The asset register names %s" % path)
	for entry: Dictionary in parsed.assets:
		var missing: Array = parsed.future_entry_fields.filter(func(field: String) -> bool: return not entry.has(field))
		_expect(missing.is_empty(), "Register entry %s records every required field (missing: %s)" % [entry.asset_id, ", ".join(missing)])


## List files below a res:// folder, depth first, skipping dot folders such as .godot.
## An empty extension list returns every file; otherwise only files with those extensions.
func _files_under(folder: String, extensions: Array) -> PackedStringArray:
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if extensions.is_empty() or file.get_extension() in extensions:
			found.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		if not child.begins_with("."):
			found.append_array(_files_under(folder.path_join(child), extensions))
	return found


## Tests the rectangles Godot assigns after resizing, in physical portrait, 4:3, and ultrawide windows.
func _check_layout() -> void:
	for pixels: Vector2i in [Vector2i(390, 844), Vector2i(800, 600), Vector2i(2520, 1080)]:
		root.size = pixels
		await process_frame
		await process_frame
		var area := root.get_visible_rect().grow(1)
		var heading_path := "%CorridorCover/Wordmark" if shell.screen == &"title" else "%Heading"
		if shell.screen == &"settings":
			heading_path = "%ToolbarTitle"
		for path in [heading_path, "%Scroll", "%Menu"]:
			var control: Control = shell.get_node(path)
			_expect(area.encloses(control.get_global_rect()), "%s fits %s at %s" % [shell.screen, control.name, pixels])
		var heading: Control = shell.get_node(heading_path)
		var heading_size := heading.size.y if heading is TextureRect else float(heading.get_theme_font_size("font_size"))
		var physical_height := heading_size * _rendered_y_scale(heading)
		_expect(physical_height >= 22.0, "%s retains a readable heading at %s" % [shell.screen, pixels])
	root.size = Vector2i(960, 540)
	await process_frame


## Section labels must reach Apple's 11 pt text minimum on landscape iPhones. Each entry is a
## window in physical pixels and the screen's pixels per point: iPhone 14 Pro Max and 17 Pro (3x),
## and the 375 pt tall iPhone SE (2x), the shortest current landscape iPhone.
func _check_label_points(label: Label) -> void:
	for phone: Array in [[Vector2i(2796, 1290), 3.0], [Vector2i(2622, 1206), 3.0], [Vector2i(1334, 750), 2.0]]:
		root.size = phone[0]
		await _frames(2)
		# Headless windows report no stretch in get_screen_transform(), so apply the stretch from the
		# window and visible-rect heights to the label's canvas scale.
		var stretch := float(root.size.y) / root.get_visible_rect().size.y
		var points: float = label.get_theme_font_size("font_size") * label.get_global_transform_with_canvas().get_scale().y * stretch / phone[1]
		_expect(points >= 11.0, "Section labels are at least 11 pt on a %s phone (%.1f pt)" % [phone[0], points])
	root.size = Vector2i(960, 540)
	await _frames(2)


## Open Settings from the current menu with Enter on its row, which leaves keyboard focus on the master
## fader. Returns true once Settings shows.
func _open_settings() -> bool:
	var settings := _button("Settings")
	if settings == null:
		return false
	settings.grab_focus()
	await _tap(KEY_ENTER)
	return _expect(shell.screen == &"settings", "Settings opens with keyboard input")


## The diagnostic gallery keeps both faces and W.O.L.F’s paws inside the normalized painting crop.
func _expect_settings_illustration(console: Control, pixels: Vector2i) -> void:
	var art: Rect2 = console.illustration_rect
	var crop: Rect2 = console.illustration_crop
	var rail: Rect2 = console._rail
	_expect(art.has_area() and rail.has_area() and art.end.x <= rail.position.x
			and Rect2(Vector2.ZERO, console.size).grow(1.0).encloses(art),
			"The Settings illustration fits to the left of its controls at %s" % pixels)
	# Faces and paws are landmarks in the baked 1254 px square Settings illustration.
	_expect(Rect2(Vector2.ZERO, Vector2.ONE).grow(0.001).encloses(crop)
			and crop.has_point(Vector2(0.30, 0.19)) and crop.has_point(Vector2(0.52, 0.35))
			and crop.has_point(Vector2(0.61, 0.80)),
			"The Settings crop keeps both faces and W.O.L.F’s paws at %s" % pixels)


## Change all four mixer channels, the display choices and captions with keyboard and controller
## input, then confirm they survive a preferences reload or a game relaunch.
func _check_settings() -> void:
	if not await _open_settings():
		return
	await _check_layout()
	var console: Control = shell.get_node("%Console")
	var initial_size := root.size
	for pixels: Vector2i in [Vector2i(1024, 768), Vector2i(960, 540), Vector2i(667, 375)]:
		root.size = pixels
		await _frames(3)
		_expect_settings_illustration(console, pixels)
	root.size = initial_size
	await _frames(3)
	var volume := root.gui_get_focus_owner() as HSlider
	if not _expect(volume != null, "Keyboard lands on the master volume slider"):
		return
	var panel: Node = shell.get_node("%Menu/SettingsPanel")
	await _tap(KEY_UP)
	_expect(_button("Audio").has_focus(), "Up reaches the active Settings tab from its first row")
	await _tap_button(JOY_BUTTON_DPAD_UP)
	_expect(_button("Back").has_focus(), "D-pad Up reaches Back from Settings tabs")
	await _push_stick(1.0)
	_expect(_button("Audio").has_focus(), "A stick push from Back reaches the active tab")
	await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(volume.has_focus(), "D-pad Down enters the first control of the active tab")
	await _tap(KEY_TAB)
	_expect(panel.get_node("%Dialogue").slider.has_focus(), "Tab reaches the next labeled fader")
	var reverse_tab := _key(KEY_TAB)
	reverse_tab.shift_pressed = true
	await _tap_event(reverse_tab)
	_expect(volume.has_focus(), "Shift+Tab returns to the previous fader")
	var old_volume := volume.value
	await _tap_button(JOY_BUTTON_DPAD_LEFT)
	_expect(volume.value < old_volume, "D-pad Left adjusts the focused fader")
	await _tap_button(JOY_BUTTON_DPAD_RIGHT)
	_expect(is_equal_approx(volume.value, old_volume), "D-pad Right restores the fader's previous value")
	await _push_stick(-1.0, JOY_AXIS_LEFT_X)
	_expect(is_equal_approx(volume.value, old_volume - volume.step), "One horizontal stick push adjusts the fader one step")
	await _push_stick(1.0, JOY_AXIS_LEFT_X)
	_expect(is_equal_approx(volume.value, old_volume), "The opposite stick push restores the fader")
	await _tap(KEY_LEFT)
	var new_volume := volume.value
	_expect(new_volume < old_volume, "Left adjusts the master volume")
	var master := AudioServer.get_bus_index("Master")
	_expect(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(master)), new_volume / 100.0), "The master mixer matches the slider")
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
	await _check_voice_preview(panel)
	_button("Display").grab_focus()
	await _tap_button(JOY_BUTTON_A)
	var frame_limit: Button = panel.get_node("%FrameLimit")
	_expect(frame_limit.text == "Frame limit · Match display" and Engine.max_fps == 0, "New players start with the frame rate matched to the display")
	_expect(ProjectSettings.get_setting("display/window/vsync/vsync_mode") == DisplayServer.VSYNC_ENABLED, "VSync paces Match display and stays on under a cap")
	frame_limit.grab_focus()
	await _tap(KEY_ENTER)
	_expect(Engine.max_fps == 30 and Engine.physics_ticks_per_second == Preferences.MIN_POSE_TICKS, "Battery-saving frame limit applies")
	await _tap(KEY_ENTER)
	await _tap(KEY_ENTER)
	_expect(frame_limit.text == "Frame limit · 120 FPS" and Engine.max_fps == 120 and Engine.physics_ticks_per_second == 120, "120 FPS also updates actor poses at 120 ticks")
	var low_power: Button = panel.get_node("%LowPower")
	low_power.grab_focus()
	await _tap(KEY_ENTER)
	_expect(panel.get_node("%Reflections").disabled and not panel.get_node("%Reflections").button_pressed, "Low power shows reflections off")
	_expect(low_power.button_pressed and frame_limit.disabled and Engine.max_fps == 30,
			"Low power overrides the 120 FPS cap without changing the player's choice")
	var power_saved := Preferences.new()
	power_saved.restore()
	_expect(power_saved.low_power and power_saved.frame_limit == 120 and power_saved.floor_reflections,
			"Low power and the underlying display choices survive reload")
	await _tap(KEY_ENTER)
	_expect(not panel.get_node("%Reflections").disabled and panel.get_node("%Reflections").button_pressed, "Leaving Low power restores reflections")
	_expect(not low_power.button_pressed and not frame_limit.disabled and Engine.max_fps == 120,
			"Turning Low power off restores the previous cap")
	var fps_toggle: Button = panel.get_node("%ShowFps")
	fps_toggle.grab_focus()
	await _tap(KEY_ENTER)
	var fps_counter: Label = shell.get_node("%FpsCounter")
	_expect(fps_counter.visible and fps_counter.text.ends_with(" FPS"), "Show FPS reveals the measured counter")
	await _tap(KEY_ENTER)
	_expect(not fps_counter.visible, "Show FPS can hide the counter")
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
	restored.restore()
	_expect(Engine.max_fps == 0 and restored.frame_limit == Preferences.MATCH_DISPLAY, "Match display is saved as a choice")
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
	_expect(panel.get_node("%Keyboard/Bindings/Walk/Line/Input").text == "A and D or Left/Right"
			and panel.get_node("%Keyboard/Bindings/PauseBack/Line/Input").text == "Esc"
			and panel.get_node("%Controller/Bindings/Back/Line/Input").text == "B (right button)"
			and panel.get_node("%Controller/Bindings/Pause/Line/Input").text == "Start or Menu",
			"The controls reference names the agreed bindings")
	await _check_label_points(panel.get_node("%Controller/Device"))
	await _check_reference_navigation(panel)
	await _check_voice_preview_exit(panel)
	_expect(shell.screen == &"title", "Back from settings returns to the title")
	shell.free()
	await _launch(true)
	var mix_restored := levels.keys().all(func(bus: StringName) -> bool: return is_equal_approx(shell.preferences.levels[bus], levels[bus]))
	_expect(shell.preferences.large_captions and shell.preferences.reduced_motion and mix_restored, "Relaunch restores all four mixer channels, caption size and reduced motion")


## Check the actual sliders without sending text to the OS speech engine.
## On the headless host, exercise Audio against an empty-then-ready voice list.
func _check_voice_preview(panel: Node) -> void:
	var voices: OptionButton = panel.get_node("%Voice")
	var play: Button = panel.get_node("%Speak")
	if voices.item_count == 0:
		_expect(not play.visible and panel.get_node("%VoiceNote").text.contains("No English voice"), "No device voice leaves a readable explanation")
		var queries := [0]
		panel._voice_query = func() -> Array[Dictionary]:
			queries[0] += 1
			if queries[0] == 1:
				return []
			return [
				{"language": "en_US", "name": "Test voice", "id": "first"},
				{"language": "en_GB", "name": "Alternate voice", "id": "second"},
				{"language": "fr_FR", "name": "Other language", "id": "other"}
			]
		var audio := _button("Audio")
		audio.grab_focus()
		await _tap(KEY_ENTER)
		_expect(queries[0] == 1 and not play.visible and panel.get_node("%VoiceNote").text.contains("Select Audio again"),
				"An empty supported speech engine offers a retry on Audio")
		await _tap(KEY_ENTER)
		_expect(queries[0] == 2 and play.visible and voices.item_count == 2, "Selecting Audio again finds the available English voices")
		if voices.item_count > 1:
			voices.select(1)
		await _tap(KEY_ENTER)
		_expect(queries[0] == 2 and voices.item_count == 2 and voices.get_selected_metadata() == "second",
				"Selecting Audio with voices available keeps the current choice and avoids duplicates")
	var master: HSlider = panel.get_node("%Master").slider
	var dialogue: HSlider = panel.get_node("%Dialogue").slider
	var previous := Vector2(master.value, dialogue.value)
	master.value = 0
	_expect(play.disabled and play.text.contains("Master"), "The disabled sample names the muted Master level")
	dialogue.value = 0
	_expect(play.disabled and play.text.contains("Dialogue") and play.text.contains("Master"), "Both muted channels are named on the disabled sample")
	master.value = master.step
	_expect(play.disabled and play.text.contains("Dialogue") and not play.text.contains("Master"), "The sample identifies the remaining muted level")
	dialogue.value = dialogue.step
	_expect(not play.disabled and play.text == "Play voice sample" and panel._sample_gain() == 1,
			"The lowest positive levels restore the sample without rounding to silence")
	master.value = previous.x
	dialogue.value = previous.y


## Back removes the visible voice preview with the whole panel. Verify cancellation at tree
## exit with a fake stop command, without talking to the host speech engine.
func _check_voice_preview_exit(panel: Node) -> void:
	_button("Audio").grab_focus()
	await _tap(KEY_ENTER)
	var sample: Control = panel.get_node("%VoiceSample")
	_expect(sample.is_visible_in_tree(), "The voice preview is visible while Audio is selected")
	var events: Array[String] = []
	sample.visibility_changed.connect(func() -> void: events.append("visibility changed"))
	panel.tree_exited.connect(func() -> void:
		events.append("preview still active" if panel._sample_started else "preview inactive"))
	panel._cancel_voice_sample = func() -> void: events.append("preview cancelled")
	panel._sample_started = true
	await _tap(KEY_ESCAPE)
	_expect(events == ["preview cancelled", "preview inactive"], "Back cancels an active preview as the panel exits without a hide signal")


## Simulate losing only the pending file in the isolated test profile.
func _fail_publish(from: String, _to: String) -> Error:
	DirAccess.remove_absolute(from)
	return ERR_FILE_CANT_WRITE


## Read a long controls reference with a D-pad in a shallow window, then change
## section without scrolling back. Restore the viewport for the following route.
func _check_reference_navigation(panel: Node) -> void:
	root.size = Vector2i(568, 320)
	await _frames(5)
	var scroll: ScrollContainer = shell.get_node("%Scroll")
	var last: Control = panel.get_node("%Controller/Bindings")
	var tab := _button("Controls")
	tab.grab_focus()
	for step in 16:
		await _tap_button(JOY_BUTTON_DPAD_DOWN)
	_expect(scroll.get_global_rect().end.y + 1.0 >= last.get_global_rect().end.y,
			"The D-pad can reveal the final binding on the Controls page")
	_expect(root.get_visible_rect().encloses(tab.get_global_rect()) and tab.get_global_rect().end.y <= scroll.get_global_rect().position.y + 1.0,
			"Settings tabs stay above scrolled content")
	await _tap(KEY_LEFT)
	await _tap(KEY_ENTER)
	await _frames(4)
	_expect(panel.get_node("%Display").visible and scroll.scroll_vertical == 0,
			"Switching away from a scrolled reference starts Display at the top")
	var feedback: Label = shell.get_node("%Feedback")
	var limit: Button = panel.get_node("%FrameLimit")
	limit.grab_focus()
	JsonFile.rename_override = _fail_publish
	await _tap(KEY_ENTER)
	JsonFile.rename_override = Callable()
	await _frames(4)
	_expect(feedback.visible and feedback.text.contains("settings") and scroll.get_global_rect().grow(1).encloses(limit.get_global_rect()),
			"A failed settings write keeps the warning and active control together")
	root.size = Vector2i(320, 180)
	await _frames(5)
	var fullscreen: Button = panel.get_node("%Fullscreen")
	fullscreen.grab_focus()
	await _frames(4)
	_expect(root.get_visible_rect().grow(1).encloses(scroll.get_global_rect()) and scroll.get_global_rect().grow(1).encloses(fullscreen.get_global_rect()),
			"The last setting fits below a storage warning in a small window")
	limit.grab_focus()
	for step in Preferences.FRAME_LIMITS.size() - 1:
		await _tap(KEY_ENTER)
	_expect(not feedback.visible, "The warning clears when settings can be saved again")
	root.size = Vector2i(960, 540)
	await _frames(3)


## Android's Back button and edge swipe reach the game as a window go-back request, not as
## ui_cancel. Off the title it must step back one level, as Esc does, and never quit.
func _check_system_back() -> void:
	await _press_menu("Settings")
	await _system_back()
	_expect(shell.screen == &"title" and root.gui_get_focus_owner() == _button("Settings"), "Android Back leaves Settings for its title row")
	await _press_menu("Credits")
	await _system_back()
	_expect(shell.screen == &"title" and root.gui_get_focus_owner() == _button("Credits"), "Android Back leaves Credits for its title row")


## Exercise the earlier rooms from explicit fixtures, never by routing New Game back to them.
func _start_previous_bay(slot: int) -> void:
	var state := {"checkpoint": Saves.BAY}
	_expect(Saves.write_slot(slot, state) == OK, "Seed the previous charging bay")
	shell._selected_slot = slot
	shell._start_slot(state)


## Check the playable repair first, then the previous order and workshop handoff.
func _check_bay() -> bool:
	await _press_menu("New Game")
	if not _expect(shell.screen == &"slots", "Play opens the save slots"):
		return false
	for slot in range(1, 4):
		_expect(_button("Slot %d · Start new game" % slot) != null, "Fresh slot %d is empty" % slot)
	await _press_menu("Slot 1 · Start new game")
	if not _expect(_room_is("repair") and Saves.read_slot(1).get("checkpoint") == Saves.REPAIR,
			"New Game enters the redesigned repair"):
		return false
	await _tap(KEY_ENTER)
	await _frames(80)
	await _tap(KEY_ENTER)
	await _frames(60)
	_expect(Saves.read_slot(1).checkpoint == Saves.SPACE, "Putting the scanner away saves the retreat")
	await _return_to_title()
	await _press_menu("Continue · Slot 1 · Scanner stowed")
	if not _expect(_room_is("repair") and shell.room.stage.kit_open, "Continue restores the open kit"):
		return false
	await _hold_key(KEY_LEFT, true)
	await _frames(36)
	await _hold_key(KEY_LEFT, false)
	await _frames(160)
	_expect(Saves.read_slot(1).checkpoint == Saves.READER, "The settled reader saves the final pose")
	await _return_to_title()
	await _press_menu("Continue · Slot 1 · Reader offered")
	_expect(root.gui_get_focus_owner() == shell.room.hud.get_node("%Restart"), "Continue focuses Replay")
	await _tap(KEY_ENTER)
	_expect(Saves.read_slot(1).checkpoint == Saves.REPAIR, "Replay returns to the first checkpoint")
	await _return_to_title()
	_start_previous_bay(1)
	_expect(not shell.get_node("MenuMusic").playing, "Menu score clears the cinematic dialogue")
	var bay: Node = shell.room
	_check_bay_staging(bay)
	_expect(not bay.floor_reflections, "Switching reflections off reaches the next room")
	await _check_bay_title(bay)
	await _check_redraw_rate(bay)
	var door: Node2D = bay.get_node("WorkshopPassage")
	_expect(is_zero_approx(door.openness), "The workshop door is shut while WOLF is docked")
	_expect(await _until(func() -> bool: return door.openness > 0.99), "Passage opens for the departing engineer")
	_expect(await _until(func() -> bool: return door.openness == 0.0), "Engineer clears the bay before the passage shuts")
	_expect(bay.elapsed >= bay.CLEAR_BAY and bay.beat == bay.Beat.DOCKED, "WOLF is alone before the order")
	var field_case: Node2D = bay.get_node("FieldKit")
	_expect(bay.get_node("Footfalls").last_contact == 6, "The bay exit covers six boot contacts")
	_expect(not field_case.visible and field_case.get_node("ClosedCase").visible, "Engineer leaves with the latched case")
	var saw_order: bool = await _until(func() -> bool: return bay.beat == bay.Beat.ORDER)
	_expect(saw_order, "WOLF wakes to the order without player input")
	_expect(is_zero_approx(bay.gate_openness()), "The end gate is shut while WOLF hears the order")
	_expect(bay.get_node("Intercom").playing, "The radio order plays when WOLF is told")
	for player_name in ["EngineerVoice", "Intercom"]:
		var speech: AudioStreamWAV = bay.get_node(player_name).stream
		_expect(speech.format == AudioStreamWAV.FORMAT_16_BITS and speech.mix_rate == 22050 and not speech.stereo,
				"%s uses the 22,050 Hz mono PCM layout read by the portrait animation" % player_name)
	_expect(not bay.get_node("Refusal").playing, "The refusal recording waits until WOLF refuses")
	_expect(bay.caption_size == RoomPrompt.CAPTION_LARGE, "The restored large-caption setting applies to the order")
	await _check_captions(bay.FLOOR)
	await _tap(KEY_ESCAPE)
	_expect(shell.screen == &"pause", "Escape pauses the opening")
	_expect(shell.get_node("%Objective").is_visible_in_tree() and not shell.get_node("%Objective").text.is_empty(), "Pause names the objective")
	_expect(_note() == shell.pause_legend(false), "A keyboard pause names the keyboard controls")
	var paused_dialogue: Label = shell.get_node("%PausedDialogue")
	var paused_line := paused_dialogue.text
	_expect(paused_dialogue.is_visible_in_tree() and paused_line.contains(bay.RADIO_LINES[0])
			and paused_line.begins_with("DIRECTOR"), "Pause holds the current order with its speaker")
	for pixels: Vector2i in [Vector2i(320, 180), Vector2i(932, 430)]:
		root.size = pixels
		await _frames(3)
		var scroll: ScrollContainer = shell.get_node("%Scroll")
		_expect(scroll.get_global_rect().grow(1).encloses(paused_dialogue.get_global_rect()),
				"The paused line remains readable at %s" % pixels)
	root.size = Vector2i(960, 540)
	await _frames(3)
	await _check_credits(&"pause")
	await _check_live_reflections(bay)
	_expect(paused_dialogue.is_visible_in_tree() and paused_dialogue.text == paused_line,
			"Returning from another Pause page keeps the exact line")
	var paused_at: float = bay.elapsed
	await _frames(120)
	_expect(is_equal_approx(bay.elapsed, paused_at), "Pausing holds the action while the order is on screen")
	await _tap_button(JOY_BUTTON_B)
	_expect(shell.screen == &"play" and not paused_dialogue.is_visible_in_tree(),
			"East face button resumes and closes the paused transcript")
	await _tap_button(JOY_BUTTON_START)
	_expect(shell.screen == &"pause" and _note() == shell.pause_legend(true), "Start/Menu pauses and the legend names the controller buttons")
	await _tap(KEY_DOWN)
	_expect(_note() == shell.pause_legend(false), "The pause legend follows a switch back to the keyboard")
	await _tap_button(JOY_BUTTON_START)
	_expect(shell.screen == &"play", "Start/Menu resumes from pause")
	_expect(await _until(func() -> bool: return bay.bolt_release() > 0.0), "The lock begins to withdraw")
	_expect(is_zero_approx(bay.gate_openness()), "The gate stays down while the bolt withdraws")
	var rising := await _until(func() -> bool: return bay.gate_openness() > 0.0 and bay.gate_openness() < 1.0)
	_expect(is_zero_approx(bay.call_strength()), "The private order has no picture as the grille rises")
	_expect(rising and is_equal_approx(bay.bolt_release(), 1.0) and bay.beat == bay.Beat.ORDER and is_zero_approx(bay.paddle_down()), "The Director releases the stall before WOLF touches the cutoff")
	_expect(await _until(func() -> bool: return bay.beat == bay.Beat.REFUSE), "WOLF initiates his refusal")
	var refusal: AudioStreamPlayer = bay.get_node("Refusal")
	_expect(refusal.playing and is_equal_approx(refusal.stream.get_length(), 0.92)
			and refusal.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED,
			"WOLF's refusal plays the credited recording once")
	_expect(is_equal_approx(bay.gate_openness(), 1.0), "WOLF can already leave when he refuses")
	var faces_inward := [true]
	var departed := await _until(func() -> bool:
		faces_inward[0] = faces_inward[0] and is_equal_approx(bay.facing_scale(), 1.0)
		return bay.beat == bay.Beat.LEAVE)
	_expect(departed and faces_inward[0], "WOLF keeps his profile as he starts backing out")
	_expect(is_equal_approx(bay.gate_openness(), 1.0), "The end gate clears the lane before WOLF walks")
	_expect(is_zero_approx(bay.call_strength()), "The wall screen is dark after the refusal")
	if not await _check_crossing(bay, door):
		return false
	# Pause in the frame that queues the workshop handoff, before the deferred handler runs.
	bay.finished.connect(shell._show_pause, CONNECT_ONE_SHOT)
	var arrived := await _until(func() -> bool:
		return is_instance_valid(shell.room) and shell.room.scene_file_path == "res://scenes/workshop.tscn")
	if not _expect(arrived, "The cinematic crosses into the workshop without input"):
		return false
	if not _expect(paused and shell.screen == &"pause", "A pause at the cut stays in effect in the workshop"):
		return false
	await _press_menu("Resume")
	return true


## Turn reflections back on from Pause and confirm the paused room's flag changes at once and its
## still frame is redrawn while the tree stays paused: the floor_reflections setter in
## greybox_room.gd queues the redraw, and Godot draws queued canvas items while paused. The room
## draws nothing before the change, so the redraw counted is the change's own. Every settings
## change re-applies all preferences to the room, so switching caption size on and back off must
## not redraw it. Then return to Pause. The workshop check confirms the next room keeps them on.
func _check_live_reflections(room: Node) -> void:
	await _press_menu("Settings")
	_button("Display").grab_focus()
	await _tap(KEY_ENTER)
	var panel: Node = shell.get_node("%Menu/SettingsPanel")
	var reflections: Button = panel.get_node("%Reflections")
	reflections.grab_focus()
	var draws := [0]
	var count_draw := func() -> void: draws[0] += 1
	room.draw.connect(count_draw)
	await _frames(2)
	var quiet: bool = draws[0] == 0
	await _tap(KEY_ENTER)
	await _frames(2)
	var reflection_draws: int = draws[0]
	var captions: Button = panel.get_node("%CaptionSize")
	var large_before := captions.button_pressed
	captions.grab_focus()
	await _tap(KEY_ENTER)
	await _tap(KEY_ENTER)
	await _frames(2)
	room.draw.disconnect(count_draw)
	_expect(reflections.button_pressed and room.floor_reflections and shell.preferences.floor_reflections,
			"Reflections switched on from Pause reach the paused room")
	_expect(paused and quiet and reflection_draws > 0, "The paused room redraws its still frame when reflections change")
	_expect(captions.button_pressed == large_before and draws[0] == reflection_draws,
			"Another setting changed from Pause leaves the paused room's frame alone")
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
	_expect(await _until(func() -> bool: return bay.elapsed >= bay.PIVOT_AT),
			"WOLF reaches the center of the aisle turn")
	var planted_feet: Vector2 = bay.wolf_feet()
	_expect(planted_feet.x - bay.wolf_reach() > bay.stall.FAR_X,
			"WOLF turns with room for his tail beyond the charging gate")
	_expect(await _until(func() -> bool: return bay.elapsed >= bay.PIVOT_AT + 0.12)
			and bay.wolf_feet().is_equal_approx(planted_feet) and bay.facing_scale() < 0.0,
			"WOLF holds his floor position while turning toward the workshop")
	var crossing := await _until(func() -> bool: return bay.wolf_leading_x() >= door.position.x)
	var view := root.get_visible_rect().size
	var wide_scale := minf(view.x / bay.STAGE_SIZE.x, view.y / bay.STAGE_SIZE.y)
	_expect(is_equal_approx(bay.scale.x, wide_scale), "The shot is wide before WOLF crosses the open door")
	_expect(crossing and is_equal_approx(door.openness, 1.0), "WOLF enters through the open doorway")
	return await _until(func() -> bool: return bay.wolf_cleared_exit())


## Compare the wide opening and the file insert on the normal timeline with both camera settings.
func _check_bay_title(bay: Node) -> void:
	var mark: TextureRect = bay.get_node("StoryMark")
	var initial_frame: Transform2D = bay.transform
	var visible_title := await _until(func() -> bool: return mark.visible and mark.modulate.a > 0.9)
	_expect(visible_title and mark.texture != null and mark.accessibility_name == "WOLF//OVERRIDE", "The live dock carries the cover wordmark")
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
	_expect(await _until(func() -> bool: return bay.elapsed >= bay.REASSURE + 0.6) and bay.wolf_feet().x < bay.PAD_X,
			"WOLF pulls back while the engineer waits")
	_expect(bay.get_node("EngineerVoice").playing, "The repair lines play when the engineer starts speaking")
	await _check_bay_wait_framing(bay)
	await _until(func() -> bool: return bay.elapsed >= bay.RECORD_REVEAL + 0.6)
	_expect(is_equal_approx(bay.wolf_feet().x, bay.PAD_X), "WOLF returns before the engineer opens the file")
	_expect(bay.get_node("Order").visible and bay.get_node("Order").get_global_transform().x.x > 0.0,
			"The order opens upright in the reflected bay")
	root.size = Vector2i(390, 844)
	await _frames(4)
	var record_text: VBoxContainer = bay.get_node("Order/Text")
	var detail: Label = record_text.get_node("Details")
	_expect(detail.get_theme_font_size("font_size") * _rendered_y_scale(detail) >= 13.0,
			"The order remains readable in a portrait window")
	bay.set_large_captions(false)
	var normal_sizes := PackedInt32Array()
	for label: Label in record_text.get_children():
		normal_sizes.append(label.get_theme_font_size("font_size"))
	bay.set_large_captions(true)
	await _frames(3)
	# service-slate.svg's glass spans x=38–236 and y=40–172 in its 280×216 texture.
	var glass := Rect2(38.0, 40.0, 198.0, 132.0)
	_expect(glass.encloses(record_text.get_rect()), "Large captions keep the order text inside the painted glass")
	for label: Label in record_text.get_children():
		var size_px := label.get_theme_font_size("font_size")
		var shaped := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
		_expect(size_px > normal_sizes[label.get_index()] and shaped.x <= label.size.x
				and label.get_rect().end.y <= record_text.size.y + 1.0,
				"Large captions grow %s without clipping on the reader" % label.name)
	root.size = Vector2i(960, 540)
	await _frames(4)
	var file: Sprite2D = bay.get_node("FieldKit/Slate/File")
	_expect(bay._reader_in_hand() and not file.is_visible_in_tree(), "The reader leaves the case when held in both hands")
	_expect(is_equal_approx(bay.scale.x, wide_scale), "Reduced motion keeps the wide frame during the file reveal")
	var resting_reflection: float = bay._pane_reflection_x
	var dock: TextureRect = bay.get_node("PaintedDock")
	var dock_rect := dock.get_rect()
	bay.set_reduced_motion(false)
	_expect(bay.scale.x > wide_scale, "The file has a closer shot once the engineer opens it")
	_expect(not is_equal_approx(bay._pane_reflection_x, resting_reflection) and dock.get_rect() == dock_rect,
			"The close shot moves the near-glass reflection while the painted dock stays registered")
	var low_power := Preferences.new()
	low_power.low_power = true
	bay.apply_preferences(low_power)
	_expect(bay.scale.x > wide_scale and is_equal_approx(bay._pane_reflection_x, resting_reflection),
			"Low power keeps the authored shot and holds the glass reflection still")
	bay.apply_preferences(shell.preferences)
	var display: Sprite2D = bay.get_node("DirectorFeed")
	var feed_rect := display.transform * display.get_rect()
	_expect(feed_rect.is_equal_approx(bay.CALL_SCREEN), "The Director's feed fills the receiver bezel")
	_expect(await _until(func() -> bool: return display.visible and display.texture == bay.director_speaking), "The Director visibly speaks on the repair call")
	_expect(bay.get_node("Order").visible and is_equal_approx(display.scale.x, display.scale.y),
			"The enlarged reader stays up while the Director speaks")
	_expect(await _until(func() -> bool: return display.visible and display.texture == bay.director_idle), "His mouth closes between spoken sounds")


## Keep the resting muzzle and the case inside the repair insert on a 667×375 landscape screen.
func _check_bay_wait_framing(bay: Node) -> void:
	var original_size := root.size
	root.size = Vector2i(667, 375)
	await _frames(2)
	bay.set_reduced_motion(false)
	var stage_to_canvas: Transform2D = bay.get_global_transform_with_canvas()
	var muzzle_to_feet: float = (1.0 - bay.WOLF_ORIGIN.x) * bay.WOLF_WIDTH
	_expect(is_equal_approx(bay.wolf_leading_x() - bay.wolf_feet().x, muzzle_to_feet),
			"The bay uses the workshop body length before WOLF approaches the door")
	var front_of_wolf: Vector2 = bay.wolf_feet() - Vector2(muzzle_to_feet, 0.0)
	var field_case: Sprite2D = bay.get_node("FieldKit/CaseAndLatches")
	var case_bounds := field_case.get_global_transform_with_canvas() * field_case.get_rect()
	# Leave a small margin so the painted edge is clear of the phone's viewport edge.
	var padded_frame := root.get_visible_rect().grow(-8.0)
	_expect(padded_frame.has_point(stage_to_canvas * front_of_wolf) and padded_frame.encloses(case_bounds),
			"The phone repair shot frames WOLF's muzzle and the kit with room at the edges")
	bay.set_reduced_motion(shell.preferences.reduced_motion)
	root.size = original_size


## Check the doorway pause, WOLF settling, movement after the cinematic, and that the engineer
## can walk up to WOLF but never through him. WOLF's timing does not depend on the engineer.
func _check_workshop() -> void:
	var workshop: Node = shell.room
	var prompt: RoomPrompt = shell.get_node("%RoomPrompt")
	var door: Node2D = workshop.get_node("WorkshopPassage")
	_expect(is_equal_approx(door.openness, 1.0), "The workshop side is open when control reaches the engineer")
	_expect((door.transform * door.MOUTH.end).is_equal_approx(door.PAINT_MOUTH.end) and door.position.is_equal_approx(door.PAINT_MOUTH.position),
			"The shared doorway lines up with the frame painted in the workshop")
	_expect(workshop.floor_reflections, "Reflections turned on in one room stay on in the next")
	var engineer_start: float = workshop.engineer_x
	_expect(Saves.read_slot(1).get("checkpoint") == Saves.ARRIVAL, "Crossing the passage saves the workshop entrance")

	_hold_key(KEY_A, true)
	_expect(await _until(func() -> bool: return workshop.door_wait > 0.0), "WOLF reaches the doorway")
	var threshold_x: float = workshop.wolf_x
	await _frames(30)
	_expect(workshop.engineer_x < engineer_start, "A walks the engineer back during the doorway pause")
	_hold_key(KEY_A, false)
	_hold_key(KEY_D, true)
	var backed_away: float = workshop.engineer_x
	await _frames(12)
	_hold_key(KEY_D, false)
	await _frames(2)
	_expect(is_equal_approx(Saves.read_slot(1).engineer_x, workshop.engineer_x), "Stopping during the doorway pause saves the engineer position")
	_expect(workshop.engineer_x > backed_away, "D returns the engineer before WOLF settles")
	_expect(is_equal_approx(workshop.wolf_x, threshold_x), "WOLF pauses at the doorway")
	# Walk toward WOLF and keep pushing while he comes in, looks back and lies down. The gap is
	# measured between the two paintings at their widest, on every tick, and so is whether his
	# approach backs the engineer away and whether they ever turn their back on him.
	Input.action_press(&"move_right")
	var closest := [INF]
	var backed := [false, false]
	var last_x := [workshop.engineer_x]
	var warning_frames := {}
	var warning_body_frames: Array[Texture2D] = []
	var previous_motion: bool = shell.preferences.reduced_motion
	shell.preferences.reduced_motion = false
	workshop.apply_preferences(shell.preferences)
	var gap := func() -> void:
		closest[0] = minf(closest[0], _actor_gap(workshop))
		backed[0] = backed[0] or workshop.engineer_x < last_x[0]
		backed[1] = backed[1] or workshop.facing != 1.0
		last_x[0] = workshop.engineer_x
	_expect(await _until(func() -> bool:
		gap.call()
		if prompt._portrait:
			warning_frames[prompt._portrait] = prompt.get_rect()
		var warning_view: Texture2D = workshop._wolf_warning_standing_view()
		if warning_view and warning_view not in warning_body_frames:
			warning_body_frames.append(warning_view)
		return workshop.stay_age >= workshop.RADIO_CALL_AT), "WOLF warns the engineer before they try the radio")
	_expect(warning_frames.size() == 3, "WOLF uses both speaking cels and the front portrait during his warning")
	if not warning_frames.is_empty():
		var portrait_bounds: Rect2 = warning_frames.values()[0]
		_expect(warning_frames.values().all(func(bounds: Rect2) -> bool: return bounds.is_equal_approx(portrait_bounds)),
				"Changing WOLF's portrait never shifts his caption")
	_expect(prompt._portrait == null, "WOLF's portrait disappears before the radio dialogue")
	_expect(warning_body_frames.size() == 2 and warning_body_frames.all(
			func(view: Texture2D) -> bool: return view.get_size() == workshop.wolf_standing.get_size()),
			"WOLF's in-room speaking cels share his standing canvas")
	_expect(workshop._wolf_warning_standing_view() == null, "WOLF returns to his profile after warning the engineer")
	shell.preferences.reduced_motion = previous_motion
	workshop.apply_preferences(shell.preferences)
	_expect(is_equal_approx(door.openness, 1.0), "The passage stays open through the warning and transmission")
	_expect(await _until(func() -> bool:
		gap.call()
		return workshop.glance > 0.9), "WOLF looks back at the exit")
	_expect(await _until(func() -> bool:
		gap.call()
		return workshop.rest_pose >= 1.0), "WOLF chooses to stay without an interaction")
	Input.action_release(&"move_right")
	_expect(is_equal_approx(workshop._paw_cycle(), 5.0), "WOLF stops at neutral stride before settling")
	_expect(is_zero_approx(door.openness), "Lockdown seals the passage as WOLF settles")
	_expect(closest[0] >= workshop.PERSONAL_SPACE - 0.001, "The engineer never walks into WOLF")
	_expect(backed[0] and not backed[1], "Held toward WOLF, the engineer keeps facing him while his approach backs them away")
	_expect(is_equal_approx(workshop.engineer_x, workshop.lane_end(workshop.STOP_X)), "Walking toward WOLF stops at his side")
	await _frames(2)
	var draws := [0]
	var count_draw := func() -> void: draws[0] += 1
	workshop.draw.connect(count_draw)
	await _frames(30)
	workshop.draw.disconnect(count_draw)
	_expect(draws[0] == 0, "A still workshop is not redrawn")
	var settled_x: float = workshop.engineer_x
	_hold_key(KEY_LEFT, true)
	await _frames(20)
	_hold_key(KEY_LEFT, false)
	await _frames(2)
	_expect(workshop.engineer_x < settled_x, "The arrow keys still walk the engineer")
	var room_scale: Vector2 = workshop.scale
	_expect(workshop._show_first_radio_marker(), "The available first call marks the receiver")
	await _tap(KEY_ENTER)
	_expect(await _until(func() -> bool: return workshop.radio_seconds > 0.0)
			and is_equal_approx(workshop.engineer_x, workshop.MIC_X), "Enter walks the engineer to the radio before calling")
	shell.preferences.reduced_motion = false
	workshop.apply_preferences(shell.preferences)
	_expect(workshop.scale.x > room_scale.x and workshop.engineer_cel(workshop.stride, workshop.radio_seconds > 0.0) == workshop.SPECIAL_CEL, "The radio has a close shot and a handset")
	shell.preferences.reduced_motion = true
	workshop.apply_preferences(shell.preferences)
	_expect(workshop.scale.is_equal_approx(room_scale), "Reduced motion keeps the radio shot wide")
	shell.preferences.reduced_motion = previous_motion
	workshop.apply_preferences(shell.preferences)
	_expect(await _until(func() -> bool: return workshop.radio_seconds <= 0.0), "The radio releases movement after listening")
	_expect(workshop.scale.is_equal_approx(room_scale), "The walking view returns after the call")
	await _frames(2)
	_expect(not workshop._show_first_radio_marker() and prompt.accessibility_name.ends_with("Click the radio or press Enter to call again."),
			"Completing the first call clears the marker and explains mouse or keyboard replay")
	_hold_key(KEY_LEFT, true)
	await _frames(40)
	_hold_key(KEY_LEFT, false)
	_expect(workshop.engineer_x < workshop.MIC_X, "The engineer can walk away from the radio after listening")
	await _tap_button(JOY_BUTTON_START)
	_expect(shell.screen == &"pause", "Start/Menu pauses the workshop after the call")
	await _tap_button(JOY_BUTTON_A)
	_expect(_room_is("workshop") and is_zero_approx(workshop.radio_seconds) and not workshop.approaching_radio,
			"A resumes from Pause without also starting the radio")
	await _frames(2)
	_expect(prompt.accessibility_name.ends_with("Press A to call again."), "The replay hint follows the controller")
	await _tap_button(JOY_BUTTON_A)
	_expect(await _until(func() -> bool: return workshop.radio_seconds > 0.0)
			and is_equal_approx(workshop.engineer_x, workshop.MIC_X),
			"A walks the engineer back to the radio and calls again after resuming")
	var pointer_pause: Button = shell.get_node("%PointerPause")
	_expect(pointer_pause.visible and not pointer_pause.has_focus(), "The desktop pause target is clickable without taking radio focus")
	await _click(pointer_pause.get_global_rect().get_center())
	_expect(shell.screen == &"pause" and not pointer_pause.visible and _note() == shell.pause_legend(false),
			"Clicking Pause after using the controller opens the menu and switches the legend")
	await _click(_button("Resume").get_global_rect().get_center())
	_expect(shell.screen == &"play" and pointer_pause.visible and workshop.radio_seconds > 0.0,
			"Clicking Resume continues the same radio call")
	_expect(await _until(func() -> bool: return workshop.radio_seconds <= 0.0),
			"The replayed call releases movement")
	await _click(workshop.get_global_transform_with_canvas() * workshop.RADIO_HIT.get_center())
	_expect(await _until(func() -> bool: return workshop.radio_seconds > 0.0), "A mouse click on the radio starts another call")
	_expect(await _until(func() -> bool: return workshop.radio_seconds <= 0.0), "The mouse replay releases movement")



## A failed autosave should explain the consequence even when focus moves down.
## Return to the saved mark before restoring the normal viewport and input route.
func _check_pause_warning(saved: Dictionary) -> void:
	JsonFile.rename_override = _fail_publish
	shell.room.place_engineer(saved.engineer_x - 12.0, saved.facing)
	await _tap(KEY_ESCAPE)
	await _frames(4)
	var scroll: ScrollContainer = shell.get_node("%Scroll")
	var feedback: Label = shell.get_node("%Feedback")
	var resume := _button("Resume")
	_expect(feedback.visible and root.gui_get_focus_owner() == resume and scroll.get_global_rect().grow(1).encloses(resume.get_global_rect()),
			"A failed checkpoint keeps Resume visible below the warning")
	await _press_menu("Return to title")
	await _frames(5)
	var warning: Label = shell.get_node("%Objective")
	var leave := _button("Return to title")
	_expect(root.gui_get_focus_owner() == _button("Keep playing") and warning.text.begins_with("Save failed"),
			"A failed save defaults to keeping the game open")
	await _tap(KEY_DOWN)
	await _frames(3)
	_expect(root.gui_get_focus_owner() == leave and scroll.get_global_rect().grow(1).encloses(leave.get_global_rect())
			and scroll.scroll_vertical == 0 and scroll.get_global_rect().grow(1).encloses(warning.get_global_rect()),
			"The heading and risk stay visible when selecting Return to title")
	JsonFile.rename_override = Callable()
	await _tap(KEY_ESCAPE)
	_expect(not feedback.visible and Saves.read_slot(1).engineer_x == shell.room.engineer_x, "Back retries the write and clears the warning on success")
	await _tap(KEY_ESCAPE)
	shell.room.place_engineer(saved.engineer_x, saved.facing)
	shell.preferences.show_fps = false
	root.size = Vector2i(960, 540)
	await _frames(4)


## Resume on a fresh launch with the same foot mark, closed shutter and settled companion.
## A second occupied slot must survive cancelling or confirming the deletion of the first.
func _check_saved_run() -> void:
	await _frames(2)
	var x: float = shell.room.engineer_x
	var direction: float = shell.room.facing
	var saved := Saves.read_slot(1)
	if not _expect(saved.get("checkpoint") == Saves.CONTROL and is_equal_approx(saved.get("engineer_x", -1.0), x), "Stopped engineer movement is saved"):
		return
	_expect(saved.get("radio_call_completed", false), "The manual call completion is saved")
	shell.free()
	await _launch(true)
	var resume := _button("Continue · Slot 1 · Workshop")
	_expect(resume != null and resume.icon == null and resume.accessibility_name == "Continue · Slot 1 · Workshop"
			and root.gui_get_focus_owner() == resume,
			"Title focuses Continue with the save slot and checkpoint in its accessible name")
	# Carry a scrolled title through play so Pause has to reset the shared scroll area.
	root.size = Vector2i(320, 180)
	shell.preferences.show_fps = true
	await _frames(5)
	await _press_menu("Credits")
	await _tap(KEY_ESCAPE)
	await _frames(6)
	await _press_menu("Continue · Slot 1 · Workshop")
	if not _expect(_room_is("workshop"), "Continue reopens the saved workshop"):
		return
	await _check_uncovered_room()
	_expect(is_equal_approx(shell.room.engineer_x, x) and is_equal_approx(shell.room.facing, direction)
			and shell.room.rest_pose == 1.0 and shell.room.get_node("WorkshopPassage").openness == 0.0,
			"The engineer, WOLF and shutter resume at the playable checkpoint")
	await _frames(2)
	var prompt: RoomPrompt = shell.get_node("%RoomPrompt")
	_expect(not shell.room._show_first_radio_marker() and prompt.accessibility_name.ends_with("Click the radio or press Enter to call again."),
			"Continue after relaunch offers a replay for the completed call")
	await _check_pause_warning(saved)
	# Keep walking into Back, so walk_stopped never fires and only Back can save the new mark.
	_hold_key(KEY_A, true)
	await _frames(10)
	await _system_back()
	_hold_key(KEY_A, false)
	var on_back := Saves.read_slot(1)
	_expect(shell.screen == &"pause" and is_equal_approx(on_back.get("engineer_x", -1.0), shell.room.engineer_x)
			and not is_equal_approx(on_back.get("engineer_x", -1.0), saved.engineer_x), "Android Back during play opens Pause with the run saved")
	saved = on_back
	await _press_menu("Return to title")
	await _tap(KEY_ESCAPE)
	_expect(shell.screen == &"pause" and root.gui_get_focus_owner() == _button("Return to title"), "Cancelling Return to title refocuses its Pause row")
	await _press_menu("Return to title")
	await _press_menu("Return to title")
	await _press_menu("Save slots")
	await _press_menu("Slot 3 · Start new game")
	_expect(_room_is("repair") and Saves.read_slot(1) == saved, "A new slot leaves the first checkpoint intact")
	await _return_to_title()
	await _press_menu("Continue · Slot 3 · First repair")
	_expect(_room_is("repair"), "Title Continue opens the newest repair directly")
	await _check_uncovered_room()
	await _return_to_title()
	await _press_menu("Save slots")
	await _press_menu("Slot 1 · Workshop · 100%")
	root.size = Vector2i(320, 180)
	shell.preferences.show_fps = true
	await _frames(4)
	await _press_menu("Delete save")
	_expect(shell.get_node("%Heading").text == "Delete slot 1?" and root.gui_get_focus_owner() == _button("Keep save"),
			"Delete names the slot and defaults to keeping it")
	await _tap_button(JOY_BUTTON_B)
	_expect(shell.screen == &"slot" and Saves.read_slot(1) == saved, "Back cancels deletion")
	_expect(root.gui_get_focus_owner() == _button("Delete save"), "Cancelling deletion refocuses Delete save")
	await _press_menu("Delete save")
	await _tap(KEY_DOWN)
	await _frames(4)
	var scroll: ScrollContainer = shell.get_node("%Scroll")
	_expect(scroll.scroll_vertical == 0 and scroll.get_global_rect().grow(1).encloses(_button("Delete save").get_global_rect()),
			"Selecting Delete save keeps the slot number and warning visible")
	root.size = Vector2i(960, 540)
	shell.preferences.show_fps = false
	await _frames(4)
	await _press_menu("Delete save")
	_expect(shell.screen == &"slots" and Saves.read_slot(1).is_empty() and Saves.read_slot(3).get("checkpoint") == Saves.REPAIR,
			"Confirmed deletion clears exactly the selected slot")
	await _tap(KEY_ESCAPE)
	await _check_earlier_checkpoints()
	await _check_damaged_slots()


## A loaded room stays clear of the title cover and menu illustration, even after resizing.
func _check_uncovered_room() -> void:
	var cover: Control = shell.get_node("%CorridorCover")
	var console: Control = shell.get_node("%Console")
	_expect(not cover.is_visible_in_tree() and not console.is_visible_in_tree(), "Title Continue uncovers the room")
	var size := root.size
	root.size = Vector2i(667, 375)
	await _frames(2)
	_expect(not cover.is_visible_in_tree() and not console.is_visible_in_tree(), "Menu artwork stays hidden after a resize")
	root.size = size
	await _frames(2)


## Show the 0% and 50% captions while slot 3 holds the charging bay and slot 1 the workshop doorway,
## then resume each from its row: the bay from the dock, and the doorway with the saved engineer.
func _check_earlier_checkpoints() -> void:
	_expect(Saves.write_slot(3, {"checkpoint": Saves.BAY}) == OK, "Seed the earlier slot label")
	_expect(Saves.write_slot(1, DOORWAY) == OK, "A doorway checkpoint can be written to slot 1")
	await _press_menu("Save slots")
	var doorway := _button("Slot 1 · Workshop doorway · 50%")
	_expect(doorway != null and doorway.get_node("SaveSummary/Action").text == "Slot 1" and doorway.get_node("SaveSummary/Checkpoint").text == "Workshop doorway · 50%",
			"Save slots separate the slot number from its visible checkpoint and progress")
	_expect(doorway != null and _button("Slot 3 · Charging bay · 0%") != null,
			"Slot rows show 50% at the workshop doorway and 0% in the charging bay")
	await _press_menu("Slot 3 · Charging bay · 0%")
	await _press_menu("Continue")
	_expect(_room_is("charging_bay") and shell.room.beat == shell.room.Beat.DOCKED and Saves.read_slot(3).get("checkpoint") == Saves.BAY,
			"Continue on a charging-bay slot reopens the bay with WOLF docked")
	await _return_to_title()
	await _press_menu("Save slots")
	await _press_menu("Slot 1 · Workshop doorway · 50%")
	await _press_menu("Continue")
	if not _expect(_room_is("workshop"), "Continue on a doorway slot reopens the workshop"):
		return
	var shop: Node = shell.room
	_expect(is_equal_approx(shop.engineer_x, DOORWAY.engineer_x) and shop.facing == DOORWAY.facing and shop.rest_pose == 0.0,
			"The doorway checkpoint restores the engineer's mark and facing before WOLF settles")
	# The lane follows WOLF, so while he waits in the doorway the engineer can pass the mark where
	# he will lie.
	_hold_key(KEY_D, true)
	var passed: bool = await _until(func() -> bool: return shop.engineer_x > shop.lane_end(shop.STOP_X))
	_hold_key(KEY_D, false)
	_expect(passed and shop.wolf_x == shop.DOOR_X and shop.door_wait < shop.DOOR_HOLD,
			"The engineer walks past WOLF's resting mark while he waits in the doorway")
	await _return_to_title()
	# A save from an older build, whose lane ran to x 870, can stand where WOLF lies or beyond him;
	# it resumes beside him at the usual gap, placed there before the first tick, so the lane end
	# does not back them out of him.
	for older_x: float in [Workshop.MIC_X, Workshop.STOP_X, 860.0]:
		_expect(Saves.write_slot(1, {"checkpoint": Saves.CONTROL, "engineer_x": older_x, "facing": 1.0}) == OK,
				"An older checkpoint at x %d can be written to slot 1" % older_x)
		await _press_menu("Save slots")
		await _press_menu("Slot 1 · Workshop · 100%")
		await _press_menu("Continue")
		if not _expect(_room_is("workshop"), "Continue on an older workshop slot reopens the workshop"):
			return
		_expect(shell.room._show_first_radio_marker(), "An older workshop save still marks the first call")
		if older_x == Workshop.MIC_X:
			await _check_radio_autosave_at_mic()
		else:
			_expect(is_equal_approx(_actor_gap(shell.room), shell.room.PERSONAL_SPACE) and shell.room.facing == 1.0,
					"A save at x %d, inside or past WOLF, resumes the engineer beside him, facing as saved" % older_x)
		await _return_to_title()


## Starting at the receiver means the call never emits walk_stopped. Pausing mid-call still
## saves the current position and facing, but only finishing the listening phase saves completion.
func _check_radio_autosave_at_mic() -> void:
	var shop: Node = shell.room
	_expect(shop.engineer_x == Workshop.MIC_X, "The old checkpoint keeps the engineer at the receiver")
	await _tap(KEY_ENTER)
	_expect(await _until(func() -> bool: return shop.radio_seconds > 0.0), "Enter starts the first call at the receiver")
	await _tap(KEY_ESCAPE)
	var partial := Saves.read_slot(1)
	_expect(shell.screen == &"pause" and shop.radio_seconds > 0.0 and not partial.has("radio_call_completed"),
			"Pausing during a call does not save it as completed")
	await _tap(KEY_ESCAPE)
	_expect(await _until(func() -> bool: return shop.radio_seconds <= 0.0), "Resuming lets the first call finish listening")
	var completed := Saves.read_slot(1)
	_expect(completed.get("radio_call_completed", false) and completed.engineer_x == partial.engineer_x
			and completed.facing == partial.facing, "Finishing the call saves completion without moving or pausing again")


## Damaged files and checkpoints from a newer game stay occupied as "Unreadable save" until the
## player confirms deletion, so starting a game in that row can never overwrite them silently.
func _check_damaged_slots() -> void:
	_expect(Saves.erase(1) == OK, "The unreadable-slot fixture starts without a recoverable backup")
	var valid := '{"version": %d, "checkpoint": "%s", "engineer_x": 300.0, "facing": 1}' % [Saves.VERSION, Saves.CONTROL]
	_write_text(Saves._path(1), valid)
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
		_write_text(Saves._path(1), damaged[problem])
		_expect(Saves.read_slot(1).get("checkpoint") == Saves.UNREADABLE, "A slot holding %s reads as unreadable" % problem)
	# The menus treat every unreadable file alike; drive them with the most likely one, a cut-off write.
	var cut_off: String = damaged["a write cut off part way"]
	_write_text(Saves._path(1), cut_off)
	await _press_menu("Save slots")
	await _press_menu("Slot 1 · Unreadable save")
	_expect(shell.screen == &"slot" and root.gui_get_focus_owner() == _button("Back"), "An unreadable slot cannot be silently overwritten")
	await _press_menu("Delete save")
	await _press_menu("Keep save")
	_expect(FileAccess.get_file_as_string(Saves._path(1)) == cut_off, "Keeping an unreadable save leaves its file untouched")
	_expect(root.gui_get_focus_owner() == _button("Delete save"), "Keep save returns focus to Delete save")
	await _press_menu("Delete save")
	await _press_menu("Delete save")
	_expect(Saves.read_slot(1).is_empty() and _button("Slot 1 · Start new game") != null, "A confirmed deletion can reclaim the unreadable slot")
	await _tap(KEY_ESCAPE)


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
	root.size = Vector2i(667, 375)
	await _frames(3)
	var toolbar: Control = shell.get_node("%Toolbar")
	var tabs: Control = shell.get_node("%Tabs")
	var initial_toolbar := toolbar.get_global_rect()
	var initial_tabs := tabs.get_global_rect()
	display_scroll.ensure_control_visible(awake)
	await _frames(3)
	# Godot scrolls in whole local units, which can cover more than one viewport pixel.
	var scroll_step := ceilf(display_scroll.get_global_transform().get_scale().y)
	_expect(display_scroll.get_global_rect().grow(scroll_step).encloses(awake.get_global_rect()),
			"The last Display setting scrolls fully into view on a 667 × 375 phone")
	_expect(toolbar.get_global_rect() == initial_toolbar and tabs.get_global_rect() == initial_tabs
			and root.get_visible_rect().grow(1.0).encloses(initial_toolbar.merge(initial_tabs)),
			"The Back toolbar and tabs stay visible while the settings scroll")
	var keep_awake := awake.button_pressed
	await _touch_tap(awake.get_global_rect().get_center())
	_expect(awake.button_pressed != keep_awake, "The last visible Display switch accepts a tap at 667 × 375")
	await _touch_tap(awake.get_global_rect().get_center())
	reloaded.restore()
	_expect(awake.button_pressed == keep_awake and reloaded.keep_screen_awake == keep_awake,
			"A second tap restores the previous keep-awake setting")
	await _touch_menu("Controls")
	_expect(_button("Controls").button_pressed and display_scroll.scroll_vertical == 0,
			"A tap on a pinned tab opens its content at the top")
	root.size = Vector2i(1024, 1366)
	await _frames(3)
	await _touch_menu("Back")
	await _touch_menu("Credits")
	_expect(shell.screen == &"credits", "A touch opens credits")
	var title: Label = shell.get_node("%ToolbarTitle")
	_expect(title.is_visible_in_tree() and title.text == "Credits", "Credits uses the same pinned heading as Settings")
	var opened: Array[String] = []
	shell.open_credit_url = func(url: String) -> Error:
		opened.append(url)
		return OK
	var privacy := _button("Privacy Policy")
	if privacy:
		shell.get_node("%Scroll").ensure_control_visible(privacy)
		await _frames(2)
		await _touch_tap(privacy.get_global_rect().get_center())
	_expect(opened == ["https://wolfoverride.mrdemonwolf.dev/privacy/"], "A touch on a credit link requests the matching browser URL once")
	await _check_credit_feedback(privacy)
	var toolbar_back: Button = shell.get_node("%Toolbar/Back")
	_expect(root.get_visible_rect().encloses(toolbar_back.get_global_rect()), "Back stays on screen at the credit links")
	await _touch_tap(toolbar_back.get_global_rect().get_center())
	_expect(shell.screen == &"title", "Pinned Back returns directly to title from the links")
	root.size = Vector2i(740, 360)
	await _frames(4)
	_expect(shell.get_node("%Menu").vertical, "Wide phones stack actions beside the characters")
	await _check_phone_menu()
	await _touch_menu("Save slots")
	root.size = Vector2i(1024, 1366)
	await _frames(4)
	await _touch_menu("Slot 2 · Start new game")
	if not _expect(await _wait_room("repair"), "A touch on an empty slot enters the repair"):
		return
	await _touch_tap(shell.room.case_rect().get_center())
	await _frames(80)
	_expect(shell.room.stage.holding, "The case lifts the scanner on a touch launch")
	await _return_to_title()
	_start_previous_bay(2)
	await _frames(4)
	var prompt: RoomPrompt = shell.get_node("%RoomPrompt")
	var deck: OpeningTouchControls = shell.get_node("%TouchControls")
	_expect(deck.visible and not deck.left.visible, "Only Pause is exposed before engineer control")
	_expect(not shell.get_node("MenuMusic").playing, "Menu score clears the cinematic dialogue")
	var bay: Node = shell.room
	if not _expect(await _until(func() -> bool: return bay.beat == bay.Beat.ORDER), "The touch player can listen to the order"):
		return
	await _frames(2)
	_expect(prompt.visible and prompt.accessibility_name.begins_with("DIRECTOR"), "The touch caption names the Director")
	shell.preferences.show_fps = true
	await _frames(2)
	_expect(shell.get_node("%FpsCounter").get_global_rect().end.x <= deck.pause_button.position.x - deck.side * 0.5,
			"The frame counter clears the pause target")
	shell.preferences.show_fps = false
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
	# Turning a phone to its other landscape side moves a one-sided cutout without a resize.
	var refits: Array[int] = [0]
	var count_refit := func() -> void: refits[0] += 1
	root.size_changed.connect(count_refit)
	var original_area := OpeningTouchControls.display_safe_area
	var glass := root.get_screen_transform() * root.get_visible_rect()
	var turned := Rect2i(glass.grow_individual(-144, 0, -144, -63))
	OpeningTouchControls.display_safe_area = func() -> Rect2i: return turned
	await _frames(20)
	root.size_changed.disconnect(count_refit)
	_expect(refits[0] == 1, "A safe area that moves without a resize refits the touch layouts once")
	var safe := OpeningTouchControls.safe_rect(root)
	_expect(safe.position.x > 0 and safe.encloses(Rect2(deck.left.position - Vector2.ONE * deck.side * 0.5, Vector2.ONE * deck.side)),
			"The physical cutout and home indicator inset the actual thumb target")
	OpeningTouchControls.display_safe_area = original_area
	await _frames(20)
	_touch_finger(deck.right.position, true, 0)
	await _frames(35)
	_touch_finger(deck.right.position, false, 0)
	var approached_x: float = shop.engineer_x
	_touch_finger(deck.left.position, true, 0)
	await _frames(30)
	_touch_finger(deck.left.position, false, 0)
	_expect(shop.engineer_x < approached_x, "Touch lets the engineer approach and step back")
	_expect(await _until(func() -> bool: return shop.rest_pose >= 1.0), "WOLF chooses to stay on the touch route")
	root.size = Vector2i(390, 844)
	await _frames(4)
	var wide: Vector2 = shop.scale
	var radio: Rect2 = shop.get_global_transform_with_canvas() * shop.RADIO_HIT
	var target := root.get_final_transform() * radio
	_expect(minf(target.size.x, target.size.y) >= 44.0, "The radio accepts a thumb-sized tap in portrait")
	_expect(prompt.visible and prompt.get_global_rect().end.y <= shop.position.y and prompt.position.y > deck.pause_button.position.y + deck.side,
			"The radio prompt sits between Pause and the workshop in portrait")
	shell.preferences.reduced_motion = false
	shop.apply_preferences(shell.preferences)
	await _touch_tap(radio.get_center())
	if not _expect(await _until(func() -> bool: return shop.radio_seconds > 0.0), "Tapping the bench calls the radio"):
		return
	_expect(shop.scale.x > wide.x and not deck.left.visible and deck.pause_button.is_visible_in_tree(),
			"The portrait call frames the handset and leaves only Pause")
	await _touch_tap(deck.pause_button.position)
	await _touch_menu("Resume")
	_expect(shell.screen == &"play" and shop.radio_seconds > 0.0 and not deck.right.visible, "Resume respects the radio movement lock")
	await _check_touch_caption_sizes(prompt, deck)
	_expect(await _until(func() -> bool: return deck.left.is_visible_in_tree() and shop.radio_seconds <= 0.0),
			"Walking returns as soon as the call ends")
	await _frames(2)
	_expect(prompt.accessibility_name.ends_with("Tap the radio to call again.") and not shop._show_first_radio_marker(),
			"The touch replay hint replaces the first-call marker")
	root.size = Vector2i(320, 180)
	shell.preferences.show_fps = true
	await _frames(4)
	_check_compact_touch_prompt(prompt, deck)
	_check_compact_fps(prompt, deck)
	shell.preferences.show_fps = false
	root.size = Vector2i(390, 844)
	await _frames(4)
	await _touch_tap((shop.get_global_transform_with_canvas() * shop.RADIO_HIT).get_center())
	_expect(await _until(func() -> bool: return shop.radio_seconds > 0.0), "A tap replays the call after the marker clears")
	_expect(await _until(func() -> bool: return shop.radio_seconds <= 0.0), "Walking returns after replaying by touch")


## Change only the sampled text while the compact replay is visible. The whole FPS backing
## must stay in the touch-safe canvas area, clear of the objective and touch buttons.
func _check_compact_fps(prompt: RoomPrompt, deck: OpeningTouchControls) -> void:
	var counter: Label = shell.get_node("%FpsCounter")
	_expect(counter.visible, "The FPS reading can be enabled during compact touch play")
	var pause_bottom := deck.pause_button.position.y + deck.side * 0.5
	var arrow_top := deck.left.position.y - deck.side * 0.5
	var safe := OpeningTouchControls.safe_rect(root)
	var small := Rect2()
	for sample: String in ["60 FPS", "999 FPS"]:
		counter.text = sample
		shell._fit_fps_counter(counter)
		var bounds := counter.get_global_rect()
		_expect(safe.encloses(bounds) and bounds.position.y > pause_bottom and bounds.end.y < arrow_top
				and not bounds.intersects(prompt.get_global_rect()),
				"%s clears the compact replay prompt and stays between the touch buttons" % sample)
		if small.has_area():
			_expect(bounds.is_equal_approx(small), "The compact FPS plate stays still when the digit count changes")
		small = bounds


## Compare the live call's font scale in rendered px and preserve the portrait route.
func _check_touch_caption_sizes(prompt: RoomPrompt, deck: OpeningTouchControls) -> void:
	var original_size := root.size
	for pixels: Vector2i in [Vector2i(932, 430), Vector2i(2796, 1290), original_size]:
		root.size = pixels
		await _frames(4)
		var rendered_scale := (root.get_final_transform() * prompt.get_global_transform()).get_scale().y
		# Each tested phone is taller or wider than 1.85:1, including portrait.
		var expected_scale := minf(pixels.x, pixels.y) / 440.0
		# The expanded viewport rounds its canvas to whole pixels before the final transform.
		_expect(absf(rendered_scale - expected_scale) < 0.01,
				"Caption scale stays proportional at %s (got %.4f, expected %.4f)" % [pixels, rendered_scale, expected_scale])
	root.size = Vector2i(320, 180)
	await _frames(4)
	var saved_size: int = shell.room.caption_size
	for caption_size: int in [RoomPrompt.CAPTION_NORMAL, RoomPrompt.CAPTION_LARGE]:
		shell.room.caption_size = caption_size
		await _frames(2)
		_check_compact_touch_prompt(prompt, deck)
	shell.room.caption_size = saved_size
	root.size = original_size
	await _frames(4)


## The 320x180 caption should fit its speaker and clear every visible touch target in canvas units.
func _check_compact_touch_prompt(prompt: RoomPrompt, deck: OpeningTouchControls) -> void:
	var bounds := prompt.get_global_rect()
	var rendered_scale := (root.get_final_transform() * prompt.get_global_transform()).get_scale().y
	var body_px := rendered_scale * prompt._body_size
	var expected_body := Vector2(15.0, 16.0) if prompt._caption_size == RoomPrompt.CAPTION_LARGE else Vector2(12.0, 13.0)
	_expect(body_px >= expected_body.x and body_px <= expected_body.y, "The compact caption keeps a readable body size")
	var speaker_width := prompt.get_theme_default_font().get_string_size(
			prompt._speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, RoomPrompt.SPEAKER_SIZE).x
	_expect(prompt.visible and is_equal_approx(rendered_scale * RoomPrompt.SPEAKER_SIZE, 11.0)
			and prompt.size.x >= speaker_width + 28.0 and root.get_visible_rect().encloses(bounds),
			"The compact caption has a readable speaker label and fits on screen")
	for button: TouchScreenButton in [deck.left, deck.right, deck.pause_button]:
		var target := Rect2(button.position - Vector2.ONE * deck.side * 0.5, Vector2.ONE * deck.side)
		_expect(not button.is_visible_in_tree() or not bounds.intersects(target), "The compact caption clears %s" % button.name)


## A side cutout and home indicator leave all actions on the glass, including
## the resume details. The no-cutout case exercises the compact 16:9 fallback.
func _check_phone_menu() -> void:
	var original_area := OpeningTouchControls.display_safe_area
	var column: Control = shell.get_node("%Column")
	var scroll: ScrollContainer = shell.get_node("%Scroll")
	var footer: Control = shell.get_node("%TitleFooter")
	var counter: Label = shell.get_node("%FpsCounter")
	shell.preferences.show_fps = true
	for pixels: Vector2i in [Vector2i(568, 320), Vector2i(667, 375), Vector2i(2796, 1290)]:
		root.size = pixels
		var glass := root.get_screen_transform() * root.get_visible_rect()
		var safe := Rect2i(glass.grow_individual(-156, 0, -156, -63)) if pixels.x == 2796 else Rect2i(glass)
		OpeningTouchControls.display_safe_area = func() -> Rect2i: return safe
		await _frames(20)
		var usable := OpeningTouchControls.safe_rect(root).grow(1.0)
		var summary: Label = shell.get_node("%Menu/Continue/SaveSummary/Checkpoint")
		var mark: Control = shell.get_node("%CorridorCover/Wordmark")
		_expect(column.get_global_rect().position.x >= root.get_visible_rect().size.x * 0.55
				and mark.get_global_rect().end.y < column.get_global_rect().position.y
				and usable.encloses(mark.get_global_rect()), "The menu clears both faces and the wordmark at %s" % pixels)
		_expect(usable.encloses(column.get_global_rect()) and scroll.get_global_rect().grow(1).encloses(_button("Credits").get_global_rect()),
				"All title actions fit the safe area at %s" % pixels)
		_expect(footer.is_visible_in_tree() and usable.encloses(footer.get_global_rect())
				and scroll.get_global_rect().end.y < footer.get_global_rect().position.y,
				"The separate footer fits the phone and clears the menu at %s" % pixels)
		_expect(summary.get_line_count() == 1 and summary.get_global_rect().end.y <= summary.get_parent().get_parent().get_global_rect().end.y,
				"Continue keeps its checkpoint on one line at %s" % pixels)
		_expect(usable.encloses(counter.get_global_rect()) and not counter.get_global_rect().intersects(shell.get_node("%CorridorCover/Wordmark").get_global_rect()),
				"The FPS counter stays clear of the wordmark at %s" % pixels)
	OpeningTouchControls.display_safe_area = original_area
	shell.preferences.show_fps = false
	root.size = Vector2i(740, 360)
	await _frames(20)


## A failed browser handoff keeps the link in reach and explains how to retry.
## No real browser or external URL is opened by this test.
func _check_credit_feedback(link: Button) -> void:
	root.size = Vector2i(568, 320)
	await _frames(5)
	var scroll: ScrollContainer = shell.get_node("%Scroll")
	var website := _button("Full credits on the website")
	shell.get_node("%Toolbar/Back").grab_focus()
	scroll.scroll_vertical = 0
	await _frames(3)
	var more := _button("Software and asset notices")
	_expect(scroll.get_global_rect().grow(1).encloses(website.get_global_rect())
			and link.is_visible_in_tree() and not more.button_pressed,
			"The full credits fit below the creator and Privacy is available without expanding notices")
	more.grab_focus()
	if more.button_pressed:
		await _tap(KEY_ENTER)
	await _tap(KEY_ENTER)
	await _frames(3)
	var summary: Label = shell.get_node("%Menu/NoticesSummary")
	_expect(scroll.get_global_rect().grow(1).encloses(summary.get_global_rect()),
			"Expanding credits brings the added text into view on the shortest phone")
	var original: Callable = shell.open_credit_url
	shell.open_credit_url = func(_url: String) -> Error: return ERR_UNAVAILABLE
	link.grab_focus()
	await _tap(KEY_ENTER)
	await _frames(4)
	var notice: Label = shell.get_node("%Feedback")
	_expect(notice.is_visible_in_tree() and notice.text.contains("browser") and
			notice.get_global_rect().end.y <= scroll.get_global_rect().position.y + 1.0,
			"Failed links show a recovery message above the scrolling credits")
	_expect(root.gui_get_focus_owner() == link and scroll.get_global_rect().grow(1).encloses(link.get_global_rect()),
			"The failed link stays visible and focused for retry (focus %s, link %s, scroll %s)" % [root.gui_get_focus_owner(), link.get_global_rect(), scroll.get_global_rect()])
	shell.open_credit_url = original
	await _tap(KEY_ENTER)
	_expect(not notice.visible, "A successful retry clears the link error")
	root.size = Vector2i(1024, 1366)
	await _frames(4)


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


## Test the live caption strip against the actors' floor (room y `floor_y`) while a line is
## spoken at the large caption size. Portrait has an unused lower band. In the smallest desktop
## window (320x180) a large caption fills about half the height and covers the actors' feet, so
## that size is checked for fit only. Ends at the 960x540 reference size.
func _check_captions(floor_y: float) -> void:
	var prompt: RoomPrompt = shell.get_node("%RoomPrompt")
	for pixels: Vector2i in [Vector2i(320, 180), Vector2i(390, 844), Vector2i(840, 360), Vector2i(960, 540)]:
		root.size = pixels
		await _frames(3)
		var bounds := prompt.get_global_rect()
		var floor_pos: Vector2 = shell.room.to_global(Vector2(0, floor_y))
		_expect(prompt.visible and not prompt.accessibility_name.is_empty(), "The spoken line is captioned at %s" % pixels)
		_expect(root.get_visible_rect().encloses(bounds), "The caption fits on screen at %s" % pixels)
		if pixels.y >= 360:
			_expect(bounds.position.y >= floor_pos.y, "The caption clears the actors at %s" % pixels)


## Sample both directions across a complete stride. A supporting toe stays at
## one world coordinate while the shoulder passes over it.
func _check_paw_contacts(bay: Node) -> void:
	for trot in [false, true]:
		var length_px: float = bay.TROT_LENGTH if trot else Workshop.WALK_LENGTH
		var contacts := 2 if trot else 4
		for beat in contacts:
			var cycle := float(beat) / contacts
			var clock: float = bay.contact_phase(cycle, trot)
			_expect(is_equal_approx(clock, PI * (beat + 0.5)), "The paw sound coincides with a landing")
			for leg in 4:
				var landing: bool = (leg == beat or leg == 2 + beat) if trot else ([0, 3, 1, 2][beat] == leg)
				if not landing:
					continue
				for direction in [-1.0, 1.0]:
					var start: Vector2 = bay.paw_offset(cycle, leg, length_px, direction, trot)
					var planted: Vector2 = bay.paw_offset(cycle + 0.25, leg, length_px, direction, trot)
					_expect(is_zero_approx(start.y) and is_zero_approx(planted.y) and is_equal_approx(planted.x - start.x, direction * length_px * 0.25), "The toe cancels travel during support")
					_expect(bay.paw_offset(cycle + 0.8, leg, length_px, direction, trot).y < -2.0, "The returning paw clears the deck")


## Check the bay's layering and the facts its timeline and lighting take from other files.
func _check_bay_staging(bay: Node) -> void:
	_check_paw_contacts(bay)
	_expect(bay.stall.LATCH_Y + 10.0 < bay.FLOOR - bay.KNEEL_HEIGHT and bay.STAND_X - bay.stall.FAR_X >= bay.engineer_reach(),
			"The latch clears the kneeling engineer and the standing pose clears the grille")
	var kit: Node2D = bay.get_node("FieldKit")
	_expect(is_equal_approx(bay._piece_size(bay.wolf_standing).y, bay.ENGINEER_HEIGHT * 0.5),
			"WOLF stands at half the engineer's height")
	var inspector: Node2D = bay.get_node("Inspector")
	var grip_floor: float = bay.SERVICE_TAB.y + (bay.PRESS.size.y - bay.FINGER.y) * bay.POSE_SCALE
	_expect(is_equal_approx(grip_floor, kit.position.y), "The reaching pose and tool kit share the same floor")
	_expect(bay.carry_sheet.get_size() == bay.engineer_paint.get_size(), "Both walk sheets share the same grid")
	_expect(bay.step_sheet.get_size() == bay.engineer_paint.get_size(), "Step UVs share the same sheet dimensions")
	for carrying in [false, true]:
		var seen := {}
		for step in range(1, 9):
			var phase: float = bay.boot_phase(step * bay.STEP_LENGTH / 4.0)
			var cel: int = bay.engineer_cel(phase, false, carrying)
			seen[cel] = true
			_expect(cel > 0 and cel != bay.SPECIAL_CEL and cel < bay._cel_uv.size(), "Each step selects a walking pose")
			if step % 2 == 1:
				_expect((cel >= 10) == carrying, "Intermediate steps keep the case in the correct hand")
		_expect(seen.size() == 8, "A complete stride uses eight distinct poses")
	for i in 5:
		_expect(bay.engineer_cel(i * PI * 0.5, false) == i, "Idle, heel strikes and passing poses follow the gait")
	_expect(bay.engineer_cel(-PI * 0.5, false) == 3, "Backing away reverses the stride")
	_expect(not kit.show_behind_parent and inspector.get_index() > kit.get_index(),
			"The field kit draws over the cage, and the kneeling engineer over the kit")
	var voice: AudioStream = bay.get_node("EngineerVoice").stream
	var radio: AudioStream = bay.get_node("Intercom").stream
	_expect(is_equal_approx(voice.get_length(), bay.REPAIR_LINES.size() * bay.RADIO_CUE_SECONDS)
			and is_equal_approx(radio.get_length(), bay.RADIO_LINES.size() * bay.RADIO_CUE_SECONDS),
			"Every spoken line fills one cue slot in the voice recordings")
	_expect(is_equal_approx(bay.FINISH_CHECK, bay.REASSURE + bay.REPAIR_LINES.size() * bay.RADIO_CUE_SECONDS)
			and is_equal_approx(bay.LIFT_PAW, bay.RADIO_ON + bay.RADIO_LINES.size() * bay.RADIO_CUE_SECONDS),
			"The bay timeline counts every spoken line")
	var dock: ShaderMaterial = bay.get_node("PaintedDock").material
	_expect(dock.get_shader_parameter("lamps_x") == bay.LAMP_X, "The dock light wash uses the drawn lamp positions")


## Physics can tick twice per shown frame (see greybox_room.gd redraw_if_changed); this run sets
## 120 ticks per second. The bay must still rebuild its actor meshes at most once per shown frame.
func _check_redraw_rate(bay: Node) -> void:
	var ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 120
	var counts := {"draws": 0, "ticks": 0}
	var on_draw := func() -> void: counts.draws += 1
	var on_tick := func() -> void: counts.ticks += 1
	bay.draw.connect(on_draw)
	physics_frame.connect(on_tick)
	for _frame in 30:
		await process_frame
	bay.draw.disconnect(on_draw)
	physics_frame.disconnect(on_tick)
	Engine.physics_ticks_per_second = ticks
	_expect(counts.ticks > 30 and counts.draws <= 30, "The bay redraws once per shown frame when physics ticks faster")


## World px between the engineer's painting and WOLF's at their widest in `room` (a workshop);
## workshop.gd keeps it at least PERSONAL_SPACE.
func _actor_gap(room: Node) -> float:
	return (room.wolf_x - room.wolf_reach()) - (room.engineer_x + room.engineer_reach())


## Move real keyboard focus to a command, then send the same press as a player.
func _press_menu(caption: String) -> void:
	var button := _button(caption)
	if button:
		button.grab_focus()
		await _tap(KEY_ENTER)


## Find a command by its caption or the accessible name joining a save’s two lines.
func _button(caption: String) -> Button:
	for candidate in shell.find_children("*", "Button", true, false):
		var button := candidate as Button
		if button.is_visible_in_tree() and (button.text == caption or button.accessibility_name == caption):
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
	await _tap_event(_key(code))


## Click once in viewport pixels through the native GUI and room hit-testing path.
func _click(position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	await _tap_event(event)


## Press or release a key and leave it there, as a held walking key arrives.
func _hold_key(code: Key, down: bool) -> void:
	var event := _key(code)
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## A key event with the same logical and physical code, so it matches either kind of binding.
func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	return event


## Push the left stick once along an axis (+1 down/right, -1 up/left) as a real stick reports
## it: rising samples through the 0.5 deadzone, a hold, then a return to centre. Samples go
## out between process frames, where a real device's events arrive; inside a physics frame
## Input dates a new press to the next physics tick, so no sample would read as the push.
func _push_stick(direction: float, axis: JoyAxis = JOY_AXIS_LEFT_Y) -> void:
	for travel: float in [0.2, 0.45, 0.55, 0.75, 1.0, 1.0, 0.6, 0.3, 0.0]:
		await process_frame
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = travel * direction
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await _frames(2)


## Send Android's system Back the way Window does on WINDOW_EVENT_GO_BACK_REQUEST:
## the notification to every node, then the signal the SceneTree quits on when allowed.
## With quit_on_go_back on, that signal would end this run with status 0 and no failure
## reported, so record the failure and leave the signal out instead.
func _system_back() -> void:
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if _expect(not quit_on_go_back, "Android Back is left to the game instead of quitting it"):
		root.go_back_requested.emit()
	await _frames(2)


## The secondary line under the active menu, such as the Pause legend.
func _note() -> String:
	return (shell.get_node("%Note") as Label).text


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


## One minute at the test rate of 60 physics ticks per second covers the full bay before the order.
func _until(condition: Callable) -> bool:
	for _step in 3600:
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


## End the run through the game's own exit, a quit_cleanly, so the leak check in scripts/check-game.sh
## covers the exit players take. leave is a player's way out that must end the game by itself (Android
## Back on the title, or closing the window); quits is what that proves. Once a check has failed, or
## without leave, the current scene's quit_cleanly runs directly instead. The game always quits with
## status 0, so _finalize reports the result. Returns only if the game was still running two real
## seconds after leave, having recorded that failure and quit with status 1.
func _finish(leave := Callable(), quits := "") -> void:
	if not leave.is_valid() or not failures.is_empty():
		current_scene.quit_cleanly()
		return
	# Leave just after a mix callback starts, so the next one is a whole callback period away (93 ms
	# headless): only a quit that waits for the mixer can then release the stopped sounds in time.
	await MixerSync.next_callback(self, Time.get_ticks_msec() + MixerSync.TIMEOUT_MSEC)
	await leave.call()
	# stop_sounds_and_quit ends the run within MixerSync.TIMEOUT_MSEC; four times that is surely broken.
	var deadline := Time.get_ticks_msec() + 4 * MixerSync.TIMEOUT_MSEC
	while Time.get_ticks_msec() < deadline:
		await process_frame
	_expect(false, quits)
	quit(1)


## Runs as the tree shuts down, whichever call ended the run: the game's own exit, a failed launch or
## _finish. Prints the summary, or turns any recorded failure into exit status 1 for
## scripts/check-game.sh, because the game's exit always asks for status 0.
func _finalize() -> void:
	if not failures.is_empty():
		quit(1)
	elif skip_mixer_wait:
		print("Broken copy: the game quit without its mixer wait, so the sound it stopped should leak at exit.")
	elif close_at_ident:
		print("Closing the window on the studio card stopped the ident and quit cleanly.")
	elif close_in_settings:
		print("Closing the window in Settings stopped the test tone and the title score and quit cleanly.")
	elif boot_only:
		print("Configured startup reached the title with looping music, and Android Back there quit cleanly.")
	else:
		print("Opening route, input, settings navigation, viewport and window-close checks passed.")


## For --skip-mixer-wait: in MixerSync.stop_sounds_and_quit's source, swap the mixer wait for a claim
## that the mixer caught up, and recompile it before the studio card loads, so every quit_cleanly then
## uses this copy. Returns false, with the failure recorded, when stop_sounds_and_quit no longer has
## that line, so a renamed wait cannot turn the check into a run that leaks for some other reason.
func _break_mixer_wait() -> bool:
	var script: GDScript = MixerSync
	var source := script.source_code
	var start := source.find("\nstatic func stop_sounds_and_quit(")
	var next := RegEx.create_from_string("\\n(static )?func ").search(source, start + 1)
	var end := next.get_start() if next else source.length()
	var wait_line := "\tvar released := await catch_up(tree)\n"
	var wait := source.find(wait_line, start)
	if not _expect(start >= 0 and wait >= 0 and wait < end, "stop_sounds_and_quit waits with catch_up"):
		return false
	script.source_code = source.erase(wait, wait_line.length()).insert(wait, "\tvar released := true\n")
	return _expect(script.reload() == OK, "mixer_sync.gd recompiles without the mixer wait")


## For --close-at-ident, freeze handoff and settle the load before closing. Joining a
## pending load must not give the mixer time to clean up the sound by luck.
func _check_close_at_ident() -> void:
	var preferences := Preferences.new()
	preferences.restore()
	preferences.studio_intro_seen = false
	_expect(preferences.save() == OK, "The isolated close probe can start with the first-launch ident")
	var studio: Control = main.instantiate()
	root.add_child(studio)
	current_scene = studio
	studio.set_process(false)
	var loaded := await _until(func() -> bool:
		studio._poll_title()
		return studio.title != null)
	var ident: AudioStreamPlayer = studio.get_node("Signature")
	if not ident.playing:
		# A load slower than the 1.82 s ident: replay it so a sound is in the mixer when the window closes.
		ident.play()
	_expect(loaded and current_scene == studio, "The studio card still holds once the title has loaded")
	await _finish(_close_window, "Closing the window on the studio card quits the game")


## Close the window the way Window sends WINDOW_EVENT_CLOSE_REQUEST: the notification to every node,
## then the signal the SceneTree quits on when auto_accept_quit is on. With it on, that signal would end
## this run at once with status 0, so leave the signal out instead. Expects every sound player in the
## tree stopped as the close arrives, wherever it sits, because a sound still in the mixer at exit leaks.
func _close_window() -> void:
	_expect(not _sounds_playing().is_empty(), "A sound plays as the window closes")
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var playing := _sounds_playing()
	_expect(playing.is_empty(), "Closing the window stops every sound at once%s" % ("" if playing.is_empty() else ", but %s still plays" % playing[0].get_path()))
	if _expect(not auto_accept_quit, "Closing the window is left to the game"):
		root.close_requested.emit()


## The sound players in the tree that are playing right now.
func _sounds_playing() -> Array[Node]:
	return MixerSync.sound_players(self).filter(func(player: Node) -> bool: return player.playing)


## For --close-in-settings, with Settings open from the title and focus on the master fader: move the
## fader one step down and back, so its 180 ms test tone plays and the saved level stays as it was, then
## close the window at once, with the tone and the title score both playing. The tone's player sits in
## the Settings page, outside any room, so only an exit that stops every sound, not just the title score
## and the room, stops it at once.
func _close_with_test_tone() -> void:
	var monitor: AudioStreamPlayer = shell.find_child("Monitor", true, false)
	await _tap(KEY_LEFT)
	await _tap(KEY_RIGHT)
	_expect(monitor != null and monitor.playing, "The Settings test tone plays as the window closes")
	_close_window()


## Close the window while the engineer is still walking, so only the close can save his new mark, and
## expect that saved before the game quits.
func _close_mid_walk() -> void:
	var deck: OpeningTouchControls = shell.get_node("%TouchControls")
	var before: float = Saves.read_slot(2).get("engineer_x", -1.0)
	_touch_finger(deck.left.position, true, 0)
	await _frames(10)
	var walked: float = shell.room.engineer_x
	_close_window()
	var saved: float = Saves.read_slot(2).get("engineer_x", -1.0)
	_expect(is_equal_approx(saved, walked) and not is_equal_approx(saved, before), "Closing the window mid-walk saves the run first")
