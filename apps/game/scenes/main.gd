extends Node
## Owns the title-to-workshop sequence and the shared pause/settings console.
## Room scripts run only during play. The shell keeps running to service menus.

## Cold boot loads both rooms as dependencies. The open doorway cuts directly to the workshop.
@export var charging_bay: PackedScene
@export var workshop: PackedScene
@export var credit_roll: PackedScene
const Preferences := preload("res://ui/opening_settings.gd")

@export var settings_panel: PackedScene

var room: Node
var screen: StringName
var preferences := Preferences.new()
var _credits_parent: StringName
var _settings_parent: StringName
var touch_enabled := OS.has_feature("mobile")
@onready var _touch: OpeningTouchControls = %TouchControls
@onready var _prompt: RoomPrompt = %RoomPrompt
@onready var _console: Control = %Console
@onready var _menu: VBoxContainer = %Menu
@onready var _heading: Label = %Heading
@onready var _note: Label = %Note


## The opening always starts at the title, independently of previous preference changes.
func _ready() -> void:
	_bind_face_button(&"ui_accept", JOY_BUTTON_A)
	_bind_face_button(&"ui_cancel", JOY_BUTTON_B)
	_touch.pause_requested.connect(_show_pause)
	_touch.direction_changed.connect(_touch_direction)
	_prompt.touch_requested.connect(_touch_use)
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


## Enter the preloaded first room directly from the title. Repeated presses are ignored.
func start_opening() -> void:
	if screen == &"title":
		_enter_room(charging_bay)


## Open the same settings form from the title or from a frozen room.
func show_settings() -> void:
	if screen != &"title" and screen != &"pause":
		return
	_settings_parent = screen
	_page(&"settings", "Settings")
	var panel := settings_panel.instantiate()
	_menu.add_child(panel)
	panel.back_requested.connect(go_back)
	panel.configure(preferences, room, touch_enabled)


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
		&"credits":
			if _credits_parent == &"pause":
				_show_pause()
			else:
				_show_title()
			(_menu.get_node("Credits") as Button).grab_focus()


## Catch Pause before focused controls or a room can interpret Back as a story action.
func _input(event: InputEvent) -> void:
	if screen == &"credits" and (event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true)):
		%Scroll.scroll_vertical += 52 if event.is_action("ui_down") else -52
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and screen != &"title":
		get_viewport().set_input_as_handled()
		go_back()


## Accept a tap on the offered clasp after HUD buttons have had first use of the event.
## The world hit radius matches the thumb controls, independently of the camera scale.
func _unhandled_input(event: InputEvent) -> void:
	if not touch_enabled or screen != &"play" or not event is InputEventScreenTouch or not event.pressed:
		return
	if room.has_method("lead_touch_position") and room.can_release():
		if event.position.distance_to(room.lead_touch_position()) <= _touch.side * 0.56:
			room.interact()
			get_viewport().set_input_as_handled()


## Keep contextual cues in sync while the player moves and the companion acts.
func _process(_delta: float) -> void:
	if screen == &"play":
		room.update_prompt(_prompt)


## Touch input belongs only to the live room. Returning from Pause starts with both arrows up.
func _touch_direction(direction: float) -> void:
	if is_instance_valid(room) and room.has_method("set_touch_direction"):
		room.set_touch_direction(direction)


## The visible action surfaces and physical Use input call the same authored room interaction.
func _touch_use() -> void:
	if screen == &"play" and is_instance_valid(room):
		room.interact()


## A phone interruption releases held movement before it can return to the suspended game.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and touch_enabled and screen == &"play":
		_show_pause()


## Both rooms are resident after the studio ident. The new room owns the next physics tick.
func _enter_room(scene: PackedScene) -> void:
	_discard_room()
	room = scene.instantiate()
	room.touch_framing = touch_enabled
	room.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(room)
	if scene == charging_bay:
		room.connect("finished", _enter_room.bind(workshop), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		room.call("set_reduced_motion", preferences.reduced_motion)
	room.call("set_large_captions", preferences.large_captions)
	_play()


## Resume the same room and remove the GUI focus owner so the engineer receives input.
func _play() -> void:
	get_viewport().gui_release_focus()
	_console.hide()
	screen = &"play"
	_prompt.enable_touch(touch_enabled)
	if touch_enabled:
		_touch.present(room.has_method("set_touch_direction"))
	get_tree().paused = false


## Return to a clean title and release both actors after the player confirms.
func _show_title() -> void:
	_discard_room()
	_page(&"title", "WOLF//OVERRIDE", "Original game and story by Nathanial Henniges")
	_button("Begin", start_opening).grab_focus()
	_button("Settings", show_settings)
	_button("Credits", _show_credits)


## Keep movement and story time frozen until the player resumes.
func _show_pause() -> void:
	_page(&"pause", "Paused", "" if touch_enabled else "← →  Move     Enter / Space  Interact     Esc  Pause")
	_button("Resume", go_back).grab_focus()
	_button("Settings", show_settings)
	_button("Credits", _show_credits)
	_button("Return to title", _confirm_title)


## The original roll remains available from either menu. Back returns to the same place.
func _show_credits() -> void:
	_credits_parent = screen
	_page(&"credits", "Credits")
	_button("Back", go_back).grab_focus()
	_menu.add_child(credit_roll.instantiate())


## Give the default focus to continuing the room because returning loses the current run.
func _confirm_title() -> void:
	_page(&"confirm", "Return to title?", "The next play starts in the charging bay.")
	_button("Keep playing", _play).grab_focus()
	_button("Return to title", _show_title)


## Remove the previous form before freeing its controls so focus cannot return to stale buttons.
func _page(next: StringName, title: String, note: String = "") -> void:
	screen = next
	_touch.hide()
	_touch_direction(0.0)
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
	button.custom_minimum_size.y = OpeningTouchControls.MENU_ROW_HEIGHT if touch_enabled else 42.0
	_menu.add_child(button)
	if command.is_valid():
		button.pressed.connect(command)
	return button


## Disable immediately, then let Godot disconnect viewport signals when the room leaves the tree.
func _discard_room() -> void:
	if room != null:
		room.process_mode = Node.PROCESS_MODE_DISABLED
		if room is CanvasItem:
			room.hide()
		room.queue_free()
		room = null
