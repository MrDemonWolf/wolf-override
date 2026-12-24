extends Node
## Owns the title-to-workshop sequence and the shared pause/settings console.
## Room scripts run only during play. The shell keeps running to service menus.

## Cold boot loads both rooms as dependencies. The open doorway cuts directly to the workshop.
@export var charging_bay: PackedScene
@export var workshop: PackedScene
@export var credits_summary: PackedScene
const Preferences := preload("res://ui/opening_settings.gd")
const Saves := preload("res://storage/opening_saves.gd")
const MixerSync := preload("res://audio/mixer_sync.gd")
const AppleIcon := preload("res://ui/apple_icon.gd")
## Debug builds only: given after `--` on the command line, the game leaves through quit_cleanly as
## soon as the title score is in the mixer, printing BOOT_CHECK_PASSED first. godot_boot_check in
## scripts/godot-helpers.sh boots with it for scripts/check-game.sh and the Windows startup job in
## .github/workflows/builds.yml, so their leak check covers the exit a player's Quit takes.
const BOOT_CHECK_ARG := "--boot-check"
## The line the boot check prints before it quits. godot_boot_check looks for it; change both together.
const BOOT_CHECK_PASSED := "Boot check: the title is up with its score playing; quitting cleanly."

@export var settings_panel: PackedScene
@export var save_summary: PackedScene

var room: Node
var screen: StringName
var preferences := Preferences.new()
## Seconds until the optional frame counter next samples Godot.
var _fps_sample_wait := 0.0
var _selected_slot := 1
var _checkpoint := ""
var _last_saved: Dictionary = {}
var _save_error := ""
## Set by the first quit_cleanly call. From then on nothing may change the screen or start a sound.
var _quitting := false
## False while a page is building its automatic focus, so opening a menu does not tick.
var _menu_sounds := false
## Static destinations for the full-width credit links. Each opens in the system browser.
const CREDIT_LINKS := {
	"Full credits and AI disclosure": "https://wolfoverride.mrdemonwolf.dev/credits/#ai-disclosure",
	"Creator permissions": "https://wolfoverride.mrdemonwolf.dev/creators/",
	"Terms of use": "https://wolfoverride.mrdemonwolf.dev/terms/",
	"Privacy policy": "https://wolfoverride.mrdemonwolf.dev/privacy/",
	"Godot engine license": "https://godotengine.org/license/",
	"Godot third-party notices": "https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt",
}
## Takes a URL and returns OK once the system accepted it. The headless route swaps in a
## recorder so a check never opens a browser.
var open_credit_url: Callable = OS.shell_open

## UI pixels one input step scrolls the settings controls reference.
const READ_STEP := 52
var _credits_parent: StringName
var _settings_parent: StringName

## Pause-screen legend groups in the agreed binding words, each a key and its action. On
## this screen Esc, B and Start/Menu all resume, so the legend says Resume. A and B are the
## Xbox labels of the south and east buttons, so Start appears by its Xbox name, Menu.
const KEYBOARD_LEGEND := ["← → / A D  Move", "Enter / Space  Select", "Esc  Resume"]
const CONTROLLER_LEGEND := ["Stick / D-pad  Move", "A  Select", "B / Menu  Resume"]

## Seconds between safe-area checks on a handheld. Turning the device between its two
## landscape sides keeps the window size, so Viewport.size_changed never fires, yet a
## one-sided camera cutout moves to the opposite edge. Four checks a second refit the
## controls within a glance without a platform call every frame.
const SAFE_AREA_POLL := 0.25
var _safe_area := Rect2i()
var _safe_area_wait := 0.0
var touch_enabled := OS.has_feature("mobile")
## True while the last input was a controller button or a stick pushed past half travel.
## A key, mouse button or screen touch press switches back to the other controls.
var _uses_controller := false
@onready var _touch: OpeningTouchControls = %TouchControls
@onready var _prompt: RoomPrompt = %RoomPrompt
@onready var _console: Control = %Console
@onready var _menu: BoxContainer = %Menu
@onready var _heading: Label = %Heading
@onready var _note: Label = %Note


## The opening always starts at the title, independently of previous preference changes.
## Every binding lives in project.godot's [input] section: A and B on ui_accept and
## ui_cancel, Start/Menu on pause, and arrows, A/D, D-pad and stick on move_left/move_right.
func _ready() -> void:
	_touch.pause_requested.connect(_show_pause)
	_touch.direction_changed.connect(_touch_direction)
	%PointerPause.pressed.connect(_show_pause)

	get_viewport().size_changed.connect(_refit_fps)
	get_viewport().size_changed.connect(_fit_pointer_pause)
	_fit_pointer_pause()
	%Scroll.resized.connect(_schedule_focus_check)
	%Toolbar.get_node("Back").pressed.connect(go_back)
	for tab: Button in %Tabs.get_children():
		tab.pressed.connect(_reset_scroll)
	preferences.restore()
	_safe_area = OpeningTouchControls.display_safe_area.call()
	AppleIcon.apply()
	_connect_menu_sounds(%Toolbar)
	_connect_menu_sounds(%Tabs)
	_connect_menu_sounds(%PointerPause)
	_touch.pause_button.pressed.connect(_play_menu_select)
	_show_title()
	if OS.is_debug_build() and BOOT_CHECK_ARG in OS.get_cmdline_user_args():
		_boot_check()


## Let the title score reach the mixer, then leave through quit_cleanly: with status 0 after printing
## BOOT_CHECK_PASSED, or with an error and status 1 when the mixer never caught up (so the score was
## never mixed) or the score is not playing.
func _boot_check() -> void:
	if not await MixerSync.catch_up(get_tree()):
		push_error("Boot check: the audio mixer ran no callback for %d ms, so the title score was never mixed." % MixerSync.TIMEOUT_MSEC)
		quit_cleanly(1)
	elif $MenuMusic.playing:
		print(BOOT_CHECK_PASSED)
		quit_cleanly()
	else:
		push_error("Boot check: the title score is not playing.")
		quit_cleanly(1)


## The shell's way out, from the title onward. The title's Quit, closing the window, Android Back on the
## title and the boot check all end here; the studio card has its own quit_cleanly before this shell
## loads. It saves a run in progress and releases the room, then hands over to
## MixerSync.stop_sounds_and_quit, which stops every sound, waits for the mixer to release them (0.1 to
## 0.2 s with the headless dummy driver, at most MixerSync.TIMEOUT_MSEC) and quits the tree with
## exit_code. Later calls return at once, so a second close request cannot cut the wait short and
## _notification opens no page meanwhile.
func quit_cleanly(exit_code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	_save_progress()
	_touch.hide()
	_discard_room()
	await MixerSync.stop_sounds_and_quit(self, exit_code)


## Selecting an empty slot begins the opening. Existing games offer resume and deletion.
func _show_slots() -> void:
	_page(&"slots", "Save slots")
	_show_feedback(_save_error)
	for slot in range(1, Saves.SLOT_COUNT + 1):
		var state := Saves.read_slot(slot)
		var label := "Slot %d" % slot
		var detail := "Start new game" if state.is_empty() else Saves.progress_label(state)
		var row := _button(label, _choose_slot.bind(slot))
		row.theme_type_variation = &"SaveSlot"
		_describe_save(row, detail, state.get("checkpoint", ""))
		if slot == _selected_slot:
			row.grab_focus()


## Keep the action and checkpoint on separate lines in a single native button.
## Decorative thumbnails yield to the full label when space is tight.
func _describe_save(row: Button, detail: String, checkpoint: String) -> void:
	var summary: VBoxContainer = save_summary.instantiate()
	row.add_child(summary)
	summary.get_node("Action").text = row.text
	summary.get_node("Checkpoint").text = detail
	row.accessibility_name = row.text + " · " + detail
	row.text = ""
	# The two lines need 46 UI pixels plus breathing room above and below.
	row.custom_minimum_size.y = 60
	if checkpoint in [Saves.BAY, Saves.ARRIVAL, Saves.CONTROL]:
		var art: Texture2D = _console.checkpoint_art(checkpoint == Saves.BAY)
		row.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_theme_constant_override("icon_max_width", 76)
		row.resized.connect(_fit_thumbnail.bind(row, summary, art))


## The icon is 76 console units wide with a 12-unit gap and symmetric text margins.
## Measure the current font so resizing a window restores art as soon as it fits.
func _fit_thumbnail(row: Button, summary: VBoxContainer, art: Texture2D) -> void:
	var line: Label = summary.get_node("Checkpoint")
	var width := line.get_theme_font("font").get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x
	var space := row.get_theme_constant("icon_max_width") + 12.0
	var fits := row.size.x >= ceilf(width) + space + 2.0 * summary.offset_left
	row.icon = art if fits else null
	summary.offset_right = -summary.offset_left - (space if fits else 0.0)


## Create a save only when the player selects an empty row.
func _choose_slot(slot: int) -> void:
	_selected_slot = slot
	_save_error = ""
	var info := Saves.read_slot_info(slot)
	var state: Dictionary = info.state
	if state.is_empty():
		state = {"checkpoint": Saves.BAY}
		if Saves.write_slot(slot, state) != OK:
			_save_error = "Could not create this save. Check the available storage and try again."
			_show_slots()
			return
		_start_slot(state)
		return
	_show_slot_actions(state, info.recovered)


## An occupied slot retains its identity while the player chooses Continue, Delete or Back.
func _show_slot_actions(state: Dictionary, recovered: bool = false) -> void:
	if state.is_empty():
		_show_slots()
		return
	_page(&"slot", "Slot %d" % _selected_slot, Saves.progress_label(state))
	if state.checkpoint != Saves.UNREADABLE:
		_primary_button("Continue", _continue_slot)
		if recovered:
			_show_feedback("Continue from the last readable backup.")
	else:
		%Objective.text = "This save can’t be read. Go back to keep it."
	_button("Delete save", _confirm_delete)
	if state.checkpoint == Saves.UNREADABLE:
		%Toolbar.get_node("Back").grab_focus()


## Re-read before resuming so a replaced or unreadable save never starts a new run.
func _continue_slot() -> void:
	var state := Saves.read_slot(_selected_slot)
	if state.is_empty() or state.checkpoint == Saves.UNREADABLE:
		_show_slots()
		return
	_start_slot(state)


## The confirmation names the slot. Back and the initially focused button both preserve it.
func _confirm_delete() -> void:
	_page(&"delete", "Delete slot %d?" % _selected_slot, "All progress in this slot will be lost.")
	_primary_button("Keep save", go_back)
	_button("Delete save", _delete_slot)


func _delete_slot() -> void:
	if Saves.erase(_selected_slot) != OK:
		_save_error = "Could not delete this save. Try again."
	_show_slots()


## Both new games and resumed checkpoints enter through the preloaded scene route.
func _start_slot(state: Dictionary) -> void:
	_save_error = ""
	_last_saved = state
	_checkpoint = state.checkpoint
	$MenuMusic.stop()
	_enter_room(charging_bay if _checkpoint == Saves.BAY else workshop)


## Only store a changed checkpoint. Autosave when the engineer stops, the first manual call
## finishes, or play pauses.
func _save_progress() -> void:
	if _checkpoint.is_empty() or not is_instance_valid(room):
		return
	var state := {"checkpoint": _checkpoint}
	if _checkpoint in [Saves.CONTROL, Saves.ARRIVAL]:
		state["engineer_x"] = room.engineer_x
		state["facing"] = room.facing
	if _checkpoint == Saves.CONTROL and room.radio_call_completed:
		state["radio_call_completed"] = true
	if state == _last_saved:
		_save_error = ""
		return
	if Saves.write_slot(_selected_slot, state) == OK:
		_last_saved = state
		_save_error = ""
	else:
		_save_error = "Couldn’t save. Check storage."


## The deferred handoff advances the slot without discarding a pause requested at the cut.
func _arrive_workshop(bay: Node) -> void:
	if room != bay or _quitting:
		return
	_checkpoint = Saves.ARRIVAL
	_enter_room(workshop, screen == &"play")
	if screen == &"pause":
		_show_pause()
	else:
		_save_progress()


## Write the playable checkpoint as soon as WOLF settles, even if the engineer stands still.
func _on_wolf_settled() -> void:
	_checkpoint = Saves.CONTROL
	_save_progress()


## Match the arrows to the live movement lock, including when resuming a call.
func _sync_touch_controls() -> void:
	if touch_enabled:
		_touch.present(room.has_method("can_walk") and room.can_walk())


## Open the same settings form from the title or from a frozen room.
func show_settings() -> void:
	if screen != &"title" and screen != &"pause":
		return
	_settings_parent = screen
	_page(&"settings", "Settings")
	var panel := settings_panel.instantiate()
	_menu.add_child(panel)
	panel.feedback_changed.connect(_show_feedback)
	panel.configure(preferences, room, touch_enabled, %Tabs)
	_connect_menu_sounds(panel)


## Changing sections starts at the first row, even after reading a long reference.
func _reset_scroll() -> void:
	%Scroll.scroll_vertical = 0


## Esc, controller B and Android's system Back unwind just one menu level. Closing a page
## returns focus to the command that opened it, as ui/README.md asks.
func go_back() -> void:
	match screen:
		&"slots":
			_show_title()
			_refocus("Save slots" if _menu.has_node("Save slots") else "New Game")
		&"slot":
			_show_slots()
		&"delete":
			var info := Saves.read_slot_info(_selected_slot)
			_show_slot_actions(info.state, info.recovered)
			_refocus("Delete save")
		&"settings":
			if _settings_parent == &"pause":
				_show_pause()
			else:
				_show_title()
			_refocus("Settings")
		&"confirm":
			_show_pause()
			_refocus("Return to title")
		&"pause":
			_play()
		&"play":
			_show_pause()
		&"credits":
			if _credits_parent == &"pause":
				_show_pause()
			else:
				_show_title()
			_refocus("Credits")


## Focus the rebuilt menu's row with this caption (rows are named after their captions).
## A page that no longer has the row, such as a slot emptied meanwhile, keeps the default
## focus its builder chose.
func _refocus(caption: String) -> void:
	var opener := _menu.get_node_or_null(NodePath(caption)) as Button
	if opener:
		opener.grab_focus()


## Catch Pause before focused controls or a room can interpret Back as a story action.
## Start/Menu (the pause action) toggles only between play and Pause; elsewhere it is unused.
func _input(event: InputEvent) -> void:
	_track_device(event)
	if screen == &"settings" and _step_settings_focus(event):
		get_viewport().set_input_as_handled()
		return
	if screen == &"credits":
		var down := _menu_step(event, &"ui_down")
		if down or _menu_step(event, &"ui_up"):
			_step_credit_focus(down)
			get_viewport().set_input_as_handled()
			return
	var back := event.is_action_pressed(&"ui_cancel") and screen != &"title"
	var start := event.is_action_pressed(&"pause") and screen in [&"play", &"pause"]
	if back or start:
		get_viewport().set_input_as_handled()
		go_back()


## Join Back, the selected Settings tab, and the first row with Up/Down.
## Use horizontal pad input to adjust a focused fader before the GUI can move focus.
## In the read-only Controls section, the same keys and pad steps scroll the reference.
## Return true only when the shell consumed a move or scroll.
func _step_settings_focus(event: InputEvent) -> bool:
	var focused := get_viewport().gui_get_focus_owner()
	var fader := focused as HSlider
	if fader and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		var right := _menu_step(event, &"ui_right")
		if right or _menu_step(event, &"ui_left"):
			fader.value += fader.step if right else -fader.step
			return true
	var down := _menu_step(event, &"ui_down")
	if not down and not _menu_step(event, &"ui_up"):
		return false
	var back: Button = %Toolbar.get_node("Back")
	var selected: Button = %AudioTab.button_group.get_pressed_button()
	var panel := _menu.get_child(0)
	var first: Control = panel.first_setting()
	if down and focused == back:
		selected.grab_focus()
	elif not down and focused == first and first != null:
		selected.grab_focus()
	elif focused and focused.get_parent() == %Tabs:
		if first:
			var target := first if down else back
			target.grab_focus()
		elif not down and %Scroll.scroll_vertical == 0:
			back.grab_focus()
		else:
			%Scroll.scroll_vertical += READ_STEP if down else -READ_STEP
	else:
		return false
	return true


## True when event is one menu step along action, judged as Viewport judges focus moves
## (viewport.cpp, 4.7.2): a stick counts once per push, on the sample that first crosses the
## action's deadzone, while keys and D-pad buttons count on every press and key repeat. The
## direction must come from the pressed action, since is_action() matches a stick axis
## whichever way it leans.
func _menu_step(event: InputEvent, action: StringName) -> bool:
	if event is InputEventJoypadMotion:
		return event.is_action_pressed(action) and Input.is_action_just_pressed_by_event(action, event)
	return event.is_action_pressed(action, true, true)


## Keep contextual cues in sync while the player moves and the companion acts.
func _process(delta: float) -> void:
	if preferences.show_fps or %FpsCounter.visible:
		_update_fps_counter(delta)
	if touch_enabled:
		_watch_safe_area(delta)
	if screen == &"play":
		room.update_prompt(_prompt)


## Keep the desktop button at least 37 physical px tall in a small window.
## Its upper-right pivot keeps it anchored while it grows toward the stage.
func _fit_pointer_pause() -> void:
	var units := get_viewport().get_visible_rect().size.x / maxi(1, get_window().size.x)
	%PointerPause.scale = Vector2.ONE * maxf(1.0, 0.85 * units)


## A screen change can move Pause or the workbench before the next quarter-second sample.
func _refit_fps() -> void:
	_fps_sample_wait = 0.0


## Update the frame reading at most four times per second.
func _update_fps_counter(delta: float) -> void:
	var counter: Label = %FpsCounter
	counter.visible = preferences.show_fps
	if not counter.visible:
		_refit_fps()
		return
	_fps_sample_wait -= delta
	if _fps_sample_wait > 0.0:
		return
	_fps_sample_wait = 0.25
	counter.text = "%d FPS" % Engine.get_frames_per_second()
	_fit_fps_counter(counter)


## Place the frame reading in canvas units. In compact touch play, put it below Pause
## so the counter and the objective keep their positions as the number changes.
func _fit_fps_counter(counter: Label) -> void:
	counter.scale = _console.scale
	var view := get_viewport().get_visible_rect().size
	var compact_touch_play := screen == &"play" and touch_enabled and _touch.pause_button.is_visible_in_tree() \
			and RoomPrompt.uses_compact_touch_layout(view, RoomPrompt.touch_font_scale(view, Vector2(get_window().size)))
	if compact_touch_play:
		# Leave room for four digits and the themed horizontal padding before laying out the plate.
		var font := counter.get_theme_font("font")
		var style := counter.get_theme_stylebox("normal")
		counter.custom_minimum_size.x = font.get_string_size(
				"8888 FPS", HORIZONTAL_ALIGNMENT_LEFT, -1, counter.get_theme_font_size("font_size")).x + style.get_minimum_size().x
		counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		counter.custom_minimum_size.x = 0.0
		counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	counter.reset_size()
	var safe := OpeningTouchControls.safe_rect(get_viewport())
	var inset := 10.0 * counter.scale.x
	counter.position = safe.position + Vector2.ONE * inset
	if compact_touch_play:
		var extent := counter.size * counter.scale
		var pause_bottom := _touch.pause_button.position.y + _touch.side * 0.5
		var preferred := Vector2(safe.end.x - extent.x - inset, pause_bottom + inset)
		counter.position = preferred.clamp(safe.position, (safe.end - extent).max(safe.position))
		return
	if screen in [&"settings", &"credits"] and %Column.get_global_rect().position.x < counter.get_global_rect().end.x:
		# The full-width workbench leaves the right end of its nameplate free.
		counter.position.x = %Column.get_global_rect().end.x - counter.size.x * counter.scale.x
	if screen in [&"play", &"pause", &"confirm"]:
		var right := safe.end.x
		if _touch.pause_button.is_visible_in_tree():
			right = _touch.pause_button.position.x - _touch.side * 0.5
		elif %PointerPause.visible:
			right = %PointerPause.get_global_rect().position.x
		counter.position.x = right - counter.size.x * counter.scale.x - inset


## Touch input belongs only to the live room. Returning from Pause starts with both arrows up.
func _touch_direction(direction: float) -> void:
	if is_instance_valid(room) and room.has_method("set_touch_direction"):
		room.set_touch_direction(direction)


## Closing the window leaves through quit_cleanly, which saves a run in progress first. project.godot
## sets auto_accept_quit=false, so the engine never quits on a close request by itself.
## A phone interruption releases held movement before it can return to the suspended game.
## Android's Back button and edge swipe arrive as a go-back request, never as ui_cancel.
## project.godot sets quit_on_go_back=false so the engine leaves that request to us: off the
## title it is the same single step as Esc or B, which pauses (and saves) during play. Only
## the title, where nothing is unsaved, leaves the app, as an Android root screen should.
## Once quit_cleanly has begun, nothing here may reopen a page.
func _notification(what: int) -> void:
	if _quitting:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_cleanly()
	if what == NOTIFICATION_APPLICATION_PAUSED and touch_enabled and screen == &"play":
		_show_pause()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if screen == &"title":
			quit_cleanly()
		else:
			go_back()


## Refit every safe-area layout when the display's safe area moves without a resize (see
## SAFE_AREA_POLL). Each layout script already refits on Viewport.size_changed, so the shell
## re-announces that signal instead of reaching into each of them. delta is in seconds.
func _watch_safe_area(delta: float) -> void:
	_safe_area_wait -= delta
	if _safe_area_wait > 0.0:
		return
	_safe_area_wait = SAFE_AREA_POLL
	var area: Rect2i = OpeningTouchControls.display_safe_area.call()
	if area != _safe_area:
		_safe_area = area
		get_viewport().size_changed.emit()


## Both rooms are resident after the studio ident. A paused handoff keeps the existing UI.
func _enter_room(scene: PackedScene, play_on_entry: bool = true) -> void:
	_discard_room()
	room = scene.instantiate()
	room.touch_framing = touch_enabled
	room.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(room)
	room.apply_preferences(preferences)
	if scene == charging_bay:
		room.connect("finished", _arrive_workshop.bind(room), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	else:
		room.walk_stopped.connect(_save_progress)
		room.first_radio_call_finished.connect(_save_progress)
		room.walking_changed.connect(_sync_touch_controls)
		if _checkpoint == Saves.CONTROL:
			room.restore_control(_last_saved.engineer_x, _last_saved.facing, _last_saved.get("radio_call_completed", false))
		else:
			if _checkpoint == _last_saved.get("checkpoint") and _last_saved.has("engineer_x"):
				room.place_engineer(_last_saved.engineer_x, _last_saved.facing)
			room.settled.connect(_on_wolf_settled, CONNECT_ONE_SHOT)
	if play_on_entry:
		_play()


## Resume the same room and remove the GUI focus owner so the engineer receives input.
func _play() -> void:
	get_viewport().gui_release_focus()
	_console.hide()
	screen = &"play"
	_refit_fps()
	_sync_touch_controls()
	%PointerPause.visible = not touch_enabled
	_prompt.enable_touch(touch_enabled)
	get_tree().paused = false


## Find the newest readable checkpoint. A tie in whole-second timestamps favors the selected slot.
func _show_continue() -> bool:
	var latest := -1
	var preferred := _selected_slot
	var checkpoint := ""
	for slot in range(1, Saves.SLOT_COUNT + 1):
		var info := Saves.read_slot_info(slot)
		var state: Dictionary = info.state
		if state.is_empty() or state.checkpoint == Saves.UNREADABLE:
			continue
		var modified: int = info.modified
		if modified > latest or (modified == latest and slot == preferred):
			latest = modified
			checkpoint = state.checkpoint
			_selected_slot = slot
	if checkpoint.is_empty():
		return false
	var resume := _primary_button("Continue", _continue_slot)
	_describe_save(resume, "Slot %d · %s" % [_selected_slot, Saves.LABELS[checkpoint]], checkpoint)
	return true


## Return to a clean title and release both actors after the player confirms.
func _show_title() -> void:
	_save_error = ""
	_checkpoint = ""
	_last_saved = {}
	_discard_room()
	if not $MenuMusic.playing:
		$MenuMusic.play()
	_page(&"title", "WOLF//OVERRIDE")
	if _show_continue():
		_button("Save slots", _show_slots)
	else:
		_primary_button("New Game", _show_slots)
	_button("Settings", show_settings)
	_button("Credits", _show_credits)
	if OS.has_feature("pc") and not touch_enabled:
		_button("Quit", quit_cleanly)


## Keep movement and story time frozen until the player resumes.
func _show_pause() -> void:
	_save_progress()
	# Re-read the current room cue when returning from Pause's submenus, where the
	# play HUD is hidden. The room's paused clock holds the same line and speaker.
	room.update_prompt(_prompt)
	var dialogue := _prompt.dialogue_text()
	_page(&"pause", "Paused", _pause_note())
	var paused_dialogue: Label = %PausedDialogue
	paused_dialogue.text = dialogue
	%PausedDialoguePlate.visible = not dialogue.is_empty()
	paused_dialogue.add_theme_font_size_override("font_size", RoomPrompt.caption_pixels(preferences.large_captions))
	_show_feedback(_save_error)
	if _checkpoint == Saves.BAY:
		%Objective.text = "Check W.O.L.F’s charging pad." if room.elapsed < room.RECORD_REVEAL else "Find out who sent the order."
	else:
		%Objective.text = "Warn the council chair."
	_primary_button("Resume", go_back)
	_button("Settings", show_settings)
	_button("Credits", _show_credits)
	_button("Return to title", _confirm_title)


## A storage failure outranks the legend. Otherwise name the controls of the device used
## last; a touch player already sees the on-screen Pause, so touch shows no legend. The
## workshop also uses the confirm binding for the radio when play resumes.
func _pause_note() -> String:
	if not _save_error.is_empty():
		return ""
	if _uses_controller:
		return pause_legend(true)
	return "" if touch_enabled else pause_legend(false)


## The Pause legend for a controller or a keyboard. Groups sit five spaces apart and the
## spaces inside a group become no-break spaces, so a narrow console wraps only between
## groups instead of parting a key from its action.
func pause_legend(controller: bool) -> String:
	var groups: Array = CONTROLLER_LEGEND if controller else KEYBOARD_LEGEND
	return "     ".join(PackedStringArray(groups.map(func(group: String) -> String: return group.replace(" ", "\u00a0"))))


## Record the device behind event and swap an open Pause legend when the player picks up
## another one. This is the game's only input-device tracker; the shell sees every event
## first in _input, so Start pressed after a key already shows the controller legend.
func _track_device(event: InputEvent) -> void:
	var pad := _uses_controller
	if event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		pad = true
	elif (event is InputEventKey or event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		pad = false
	if pad == _uses_controller:
		return
	_uses_controller = pad
	_prompt.controller = pad
	if screen == &"pause":
		_set_note(_pause_note())


## Keep the creator and website action visible. Build optional credits and license rows collapsed.
func _show_credits() -> void:
	_credits_parent = screen
	_page(&"credits", "Credits")
	var summary: RichTextLabel = credits_summary.instantiate()
	if preferences.large_captions:
		summary.add_theme_font_size_override("normal_font_size", 22)
	_menu.add_child(summary)
	var labels := CREDIT_LINKS.keys()
	var website: String = labels.pop_front()
	_button(website, _open_credit_link.bind(CREDIT_LINKS[website])).theme_type_variation = &"CreditWebsite"

	var more := _button("Show details")
	more.theme_type_variation = &"CreditResource"
	more.toggle_mode = true
	var thanks := Label.new()
	thanks.name = "DetailsSummary"
	thanks.theme_type_variation = &"SecondaryText"
	thanks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	thanks.text = "Developed and published by MrDemonWolf, Inc. Built with Godot and Kokoro. The opening uses Montserrat and FFmpeg. W.O.L.F’s growl uses a CC0 recording by bonebrah, pauliuw and AntumDeluge."
	if preferences.large_captions:
		thanks.add_theme_font_size_override("font_size", 22)
	_menu.add_child(thanks)
	var research: Label = thanks.duplicate()
	research.name = "ResearchSummary"
	research.text = ("Menu design\nCeleste and Godot informed loading. INSIDE and Firewatch informed the framing. "
			+ "Apple and Xbox informed touch and focus.\n\nCredits\nA Short Hike and Hollow Knight informed the billing. IGDA guidance informed access from Title and Pause.")
	_menu.add_child(research)
	var details: Array[Control] = [thanks, research]
	for label: String in labels:
		var link := _button(label, _open_credit_link.bind(CREDIT_LINKS[label]))
		link.theme_type_variation = &"CreditResource"
		details.append(link)
	for item in details:
		item.hide()
	more.toggled.connect(func(expanded: bool) -> void:
		more.text = "Hide details" if expanded else "Show details"
		for item in details:
			item.visible = expanded
		if not expanded:
			more.grab_focus()
			_schedule_focus_check()
			return
		# On short screens, let the new rows lay out before bringing the summary into view.
		await get_tree().process_frame
		if is_instance_valid(more) and more.is_visible_in_tree() and more.button_pressed:
			%Scroll.ensure_control_visible(thanks))
	%Toolbar/Back.grab_focus()
	%Scroll.set_deferred("scroll_vertical", 0)


## Open the requested link and keep the focused row in reach after a launch failure.
func _open_credit_link(url: String) -> void:
	var failed: bool = open_credit_url.call(url) != OK
	_show_feedback("Link failed. Check your browser and retry." if failed else "")
	%Feedback.tooltip_text = url if failed else ""
	_schedule_focus_check()


## Step through credits links, including Back above the scroll area, without wrapping.
func _step_credit_focus(down: bool) -> void:
	var rows: Array[Node] = [%Toolbar/Back]
	rows.append_array(_menu.get_children().filter(func(child: Node) -> bool: return child is Button and child.visible))
	var current := rows.find(get_viewport().gui_get_focus_owner())
	var next := clampi(current + (1 if down else -1), 0, rows.size() - 1)
	# Read long attributions a viewport at a time before focus jumps to a distant link.
	var scroll: ScrollContainer = %Scroll
	var target: Button = rows[next]
	var gap := target.global_position.y - scroll.global_position.y
	var height := scroll.get_global_rect().size.y
	if next > 0 and next != current and (gap > height if down else gap < -target.get_global_rect().size.y):
		scroll.scroll_vertical += int(scroll.size.y * 0.7) * (1 if down else -1)
		return
	target.grab_focus()
	if next == 0:
		scroll.scroll_vertical = 0


## Keep playing is the safe default; identify the active slot and any storage failure.
func _confirm_title() -> void:
	_save_progress()
	var note := "Resume later from slot %d." % _selected_slot
	if not _save_error.is_empty():
		note = "Save failed. You’ll lose recent progress."
	_page(&"confirm", "Return to title?", note)
	_primary_button("Keep playing", _play)
	_button("Return to title", _show_title)


## Remove the previous form before freeing its controls so focus cannot return to stale buttons.
func _page(next: StringName, title: String, note: String = "") -> void:
	screen = next
	_refit_fps()
	_touch.hide()
	%PointerPause.hide()
	_touch_direction(0.0)
	_prompt.hide()
	get_tree().paused = room != null
	for child in _menu.get_children():
		_menu.remove_child(child)
		child.queue_free()
	_heading.text = title
	_show_feedback("")
	# Put the consequence ahead of the action, including on short screens.
	var lead := next in [&"slot", &"delete", &"confirm"]
	%Objective.visible = lead or next == &"pause"
	%PausedDialoguePlate.hide()
	if lead:
		%Objective.text = note
		note = ""
	%FpsCounter.visible = preferences.show_fps
	_console.present_page(next, touch_enabled)
	_set_note(note)
	_console.show()
	_reset_scroll()
	_schedule_focus_check()
	_menu_sounds = false
	_arm_menu_sounds.call_deferred()


## Reserve space above the scroll area only when a write or browser launch fails.
func _show_feedback(message: String) -> void:
	%Feedback.text = message
	%Feedback.visible = not message.is_empty()
	%Feedback.tooltip_text = ""


## A page switch or warning can leave focus at the old page’s scroll offset.
## Check once after the new rows have been laid out, before the next input.
func _schedule_focus_check() -> void:
	if not get_tree().process_frame.is_connected(_keep_focus_visible):
		get_tree().process_frame.connect(_keep_focus_visible, CONNECT_ONE_SHOT)


## The scroll range now includes the last row, even after a two-line warning.
func _keep_focus_visible() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused and _menu.is_ancestor_of(focused):
		%Scroll.ensure_control_visible(focused)


## Show the secondary line under the menu, or hide it when there is nothing to say.
func _set_note(note: String) -> void:
	_note.text = note
	_note.visible = not note.is_empty()


## Each command fills its row so keyboard focus and pointer hit targets agree.
func _button(caption: String, command: Callable = Callable()) -> Button:
	var button := Button.new()
	button.name = caption
	button.text = caption
	if screen == &"title":
		button.theme_type_variation = &"TitleAction"
	if caption == "Delete save" or (screen == &"confirm" and caption == "Return to title" and not _save_error.is_empty()):
		button.theme_type_variation = &"DeleteAction"
	if screen == &"credits":
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if preferences.large_captions:
			button.add_theme_font_size_override("font_size", 22)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.custom_minimum_size.y = OpeningTouchControls.MENU_ROW_HEIGHT if touch_enabled else 48.0
	_menu.add_child(button)
	if command.is_valid():
		button.pressed.connect(command)
	_connect_menu_sounds(button)
	return button


## Let menu ticks start on the next frame, after this page's automatic focus has landed.
func _arm_menu_sounds() -> void:
	_menu_sounds = true


## Connect one control, or every button under a branch, without attaching twice.
func _connect_menu_sounds(node: Node) -> void:
	var buttons: Array = []
	if node is BaseButton:
		buttons.append(node)
	buttons.append_array(node.find_children("*", "BaseButton", true, false))
	for node_button in buttons:
		var button := node_button as BaseButton
		if button.pressed.is_connected(_play_menu_select):
			continue
		button.pressed.connect(_play_menu_select)
		if button.focus_mode == Control.FOCUS_NONE:
			continue
		button.mouse_entered.connect(_play_menu_hover.bind(button))
		button.focus_entered.connect(_play_menu_focus.bind(button))


## Tick when the pointer enters a row. Keyboard and controller focus uses the other path.
func _play_menu_hover(button: BaseButton) -> void:
	if not _menu_sounds or _quitting or button.disabled:
		return
	$MenuHover.play()


## A pointer click also moves focus. Skip that second tick; mouse_entered already played.
func _play_menu_focus(button: BaseButton) -> void:
	if button.is_hovered():
		return
	_play_menu_hover(button)


## Click for a chosen row, including Pause and a settings switch.
## This is not gated on _menu_sounds: the row's own handler may rebuild the page first.
func _play_menu_select() -> void:
	if _quitting:
		return
	$MenuSelect.play()


## Style and focus the primary action after it enters the menu tree.
func _primary_button(caption: String, command: Callable) -> Button:
	var button := _button(caption, command)
	if screen != &"title":
		button.theme_type_variation = &"PrimaryAction"
	button.grab_focus()
	return button


## Disable immediately, then let Godot disconnect viewport signals when the room leaves the tree.
func _discard_room() -> void:
	if room != null:
		room.process_mode = Node.PROCESS_MODE_DISABLED
		if room is CanvasItem:
			room.hide()
		room.queue_free()
		room = null
