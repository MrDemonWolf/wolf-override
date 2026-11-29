extends Node
## Owns the title-to-workshop sequence and the shared pause/settings console.
## Room scripts run only during play. The shell keeps running to service menus and loads.

const BAY := "res://scenes/charging_bay.tscn"
const WORKSHOP := "res://scenes/workshop.tscn"
const Preferences := preload("res://ui/opening_settings.gd")

var room: Node
var screen: StringName
var preferences := Preferences.new()
var _load_path := ""
var _load_bar: ProgressBar
var _settings_parent: StringName
@onready var _prompt: RoomPrompt = %RoomPrompt
@onready var _console: Control = %Console
@onready var _menu: VBoxContainer = %Menu
@onready var _heading: Label = %Heading
@onready var _note: Label = %Note


## The opening always starts at the title, independently of previous preference changes.
func _ready() -> void:
	_bind_face_button(&"ui_accept", JOY_BUTTON_A)
	_bind_face_button(&"ui_cancel", JOY_BUTTON_B)
	preferences.restore()
	_show_title()


## Extend the built-in keyboard actions with physical south/east buttons on any controller.
## The InputMap outlives a room or title restart, so install each binding once.
func _bind_face_button(action: StringName, index: JoyButton) -> void:
	var button := InputEventJoypadButton.new()
	button.device = -1
	button.button_index = index
	if not InputMap.action_has_event(action, button):
		InputMap.action_add_event(action, button)


## Start loading the first room directly from the title. Repeated presses are ignored.
func start_opening() -> void:
	if screen == &"title":
		_load_room(BAY)


## Open the same settings form from the title or from a frozen room.
func show_settings() -> void:
	if screen != &"title" and screen != &"pause":
		return
	_settings_parent = screen
	_page(&"settings", "Settings")
	var volume_label := Label.new()
	_menu.add_child(volume_label)
	var slider := HSlider.new()
	slider.custom_minimum_size.y = 35
	slider.step = 5
	slider.value = preferences.volume
	# Godot sliders change the thumb on hover, so draw the same inset focus ring as a command.
	slider.draw.connect(func() -> void:
		if slider.has_focus():
			slider.draw_style_box(_console.get_theme_stylebox("focus", "Button"), Rect2(Vector2.ZERO, slider.size))
	)
	slider.tooltip_text = "Master volume"
	slider.accessibility_name = "Master volume"
	volume_label.text = "Master volume   %d%%" % int(slider.value)
	_menu.add_child(slider)
	slider.value_changed.connect(func(value: float) -> void:
		preferences.volume = value
		preferences.apply_volume()
		volume_label.text = "Master volume   %d%%" % int(value)
		_save()
	)
	_toggle("Large captions", preferences.large_captions, _set_captions)
	if preferences.supports_fullscreen():
		_toggle("Fullscreen", preferences.fullscreen, _set_fullscreen)
	_button("Back", go_back)
	slider.grab_focus()


## Escape or the controller Back action unwinds just one menu level.
func go_back() -> void:
	match screen:
		&"settings":
			if _settings_parent == &"pause":
				_show_pause()
			else:
				_show_title()
			var previous := _menu.get_node_or_null("Settings") as Button
			if previous:
				previous.grab_focus()
		&"confirm":
			_show_pause()
		&"pause":
			_play()
		&"play":
			_show_pause()
		&"error":
			_show_title()


## Catch Pause before focused controls or a room can interpret Back as a story action.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and screen not in [&"title", &"loading"]:
		get_viewport().set_input_as_handled()
		go_back()


## Replace the scene only when its real background load has completed.
func _process(_delta: float) -> void:
	if screen == &"play":
		room.update_prompt(_prompt)
		return
	if screen != &"loading":
		return
	var progress: Array = []
	var state := ResourceLoader.load_threaded_get_status(_load_path, progress)
	if not progress.is_empty():
		_load_bar.value = float(progress.front())
	match state:
		ResourceLoader.THREAD_LOAD_LOADED:
			var scene := ResourceLoader.load_threaded_get(_load_path) as PackedScene
			if scene == null:
				_load_failed()
				return
			_discard_room()
			room = scene.instantiate()
			room.process_mode = Node.PROCESS_MODE_PAUSABLE
			add_child(room)
			if _load_path == BAY:
				room.connect("finished", _load_room.bind(WORKSHOP), CONNECT_ONE_SHOT)
			room.call("set_large_captions", preferences.large_captions)
			_play()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_load_failed()


## Hide the previous room while Godot loads the selected destination; no minimum display time.
func _load_room(path: String) -> void:
	_load_path = path
	if room is CanvasItem:
		room.hide()
	var destination := "charging bay" if path == BAY else "workshop"
	_page(&"loading", "Loading " + destination)
	_load_bar = ProgressBar.new()
	_load_bar.max_value = 1.0
	_load_bar.step = 0.0
	_load_bar.show_percentage = false
	_load_bar.custom_minimum_size.y = 6.0
	_menu.add_child(_load_bar)
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		_load_failed()


## Keep failure recoverable when a packaged resource is missing or unreadable.
func _load_failed() -> void:
	_page(&"error", "Room unavailable", "The room could not be loaded.")
	_button("Return to title", _show_title).grab_focus()


## Resume the same room and remove the GUI focus owner so the engineer receives input.
func _play() -> void:
	get_viewport().gui_release_focus()
	_console.hide()
	screen = &"play"
	get_tree().paused = false


## Return to a clean title and release both actors after the player confirms.
func _show_title() -> void:
	_discard_room()
	_page(&"title", "WOLF\nOVERRIDE", "Original game and story by Nathanial Henniges")
	_button("Begin", start_opening).grab_focus()
	_button("Settings", show_settings)


## Keep movement and story time frozen until the player resumes.
func _show_pause() -> void:
	_page(&"pause", "Paused", "← →  Move     Enter / Space  Interact     Esc  Pause")
	_button("Resume", go_back).grab_focus()
	_button("Settings", show_settings)
	_button("Return to title", _confirm_title)


## Give the default focus to continuing the room because returning loses the current run.
func _confirm_title() -> void:
	_page(&"confirm", "Return to title?", "The next play starts in the charging bay.")
	_button("Keep playing", _play).grab_focus()
	_button("Return to title", _show_title)


## Remove the previous form before freeing its controls so focus cannot return to stale buttons.
func _page(next: StringName, title: String, note: String = "") -> void:
	screen = next
	_prompt.hide()
	get_tree().paused = room != null
	for child in _menu.get_children():
		_menu.remove_child(child)
		child.queue_free()
	_heading.text = title
	_console.present_page(next)
	_note.text = note
	_note.visible = not note.is_empty()
	_console.show()
	%Scroll.scroll_vertical = 0


## Each command fills its row so keyboard focus and pointer hit targets agree.
func _button(caption: String, command: Callable = Callable()) -> Button:
	var button := Button.new()
	button.name = caption
	button.text = caption
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 42
	_menu.add_child(button)
	if command.is_valid():
		button.pressed.connect(command)
	return button


## Show toggle values in words so a setting never depends on colour alone.
func _toggle(caption: String, enabled: bool, changed: Callable) -> void:
	var button := _button(caption)
	button.text = "%s   %s" % [caption, "On" if enabled else "Off"]
	button.toggle_mode = true
	button.button_pressed = enabled
	button.toggled.connect(func(value: bool) -> void:
		button.text = "%s   %s" % [caption, "On" if value else "Off"]
		changed.call(value)
	)


## Update the live Director caption, including changes made during a paused order.
func _set_captions(enabled: bool) -> void:
	preferences.large_captions = enabled
	if room != null and room.has_method("set_large_captions"):
		room.call("set_large_captions", enabled)
	_save()


## Apply and store the player's desktop window preference immediately.
func _set_fullscreen(enabled: bool) -> void:
	preferences.fullscreen = enabled
	preferences.apply_display()
	_save()


## A write failure preserves session preferences and reports the persistence issue in the form.
func _save() -> void:
	if preferences.save() != OK:
		_note.text = "Settings apply for this session. The file could not be saved."
		_note.show()


## Disable immediately, then let Godot disconnect viewport signals when the room leaves the tree.
func _discard_room() -> void:
	if room != null:
		room.process_mode = Node.PROCESS_MODE_DISABLED
		if room is CanvasItem:
			room.hide()
		room.queue_free()
		room = null
