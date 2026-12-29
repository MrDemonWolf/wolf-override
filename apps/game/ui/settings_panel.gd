extends VBoxContainer
## The workshop's setup panel. Preferences apply immediately to the mixer, OS window and active shot.

## The shell keeps storage failures visible while the form scrolls.
signal feedback_changed(message: String)

const Preferences := preload("res://ui/opening_settings.gd")
var _settings: Preferences
var _sample_started := false
## Cancels queued previews through the system speech engine.
var _cancel_voice_sample := DisplayServer.tts_stop
## Enumerates the system voices when speech is supported. An empty callable leaves the fallback.
var _voice_query: Callable
## The paused room that _commit() updates, or null when Settings opens from the title.
var _room: Node
## Minimum row height for mouse and controller settings, in console units.
const DESKTOP_ROW_HEIGHT := 44.0
## Player-facing defaults from project.godot and the menu, workshop and touch-overlay handlers.
## Each row is [node name, action label, input label]. Device keys match the scene's section names.
const CONTROL_BINDINGS := {
	"Keyboard": [
		["Walk", "Walk", "A and D or Left/Right"],
		["Select", "Select or call radio", "Enter or Space"],
		["PauseBack", "Pause or go back", "Esc"],
		["Navigate", "Move focus", "Arrow keys, Tab or Shift+Tab"],
		["Slider", "Adjust a slider", "Left/Right"],
	],
	"Mouse": [
		["Select", "Select", "Click a menu action"],
		["Radio", "Call the radio", "Click the workshop radio"],
		["Pause", "Pause", "Click Pause"],
		["Slider", "Adjust volume", "Drag a slider"],
		["Scroll", "Scroll", "Use the scroll wheel"],
	],
	"Controller": [
		["Walk", "Walk or move focus", "Left stick or D-pad"],
		["Select", "Select or call radio", "A (bottom button)"],
		["Pause", "Pause", "Start or Menu"],
		["Back", "Pause or go back", "B (right button)"],
		["Slider", "Adjust a slider", "Left/Right"],
	],
	"Touch": [
		["Walk", "Walk", "Hold an arrow"],
		["Radio", "Call the radio", "Tap the radio"],
		["Pause", "Pause", "Tap Pause"],
		["Select", "Select", "Tap a menu action"],
		["Slider", "Adjust volume", "Tap or drag a slider"],
		["Scroll", "Scroll", "Swipe up or down"],
	],
}


## Configure all sections without emitting changes. Music, speech and Foley can be auditioned
## independently. The first focus remains on the master fader for keyboard and controller users.
func configure(settings: Preferences, room: Node, touch_enabled: bool, tabs: HBoxContainer) -> void:
	_settings = settings
	_room = room
	for channel in %MixerChannels.get_children():
		channel.configure(settings.levels[channel.bus], touch_enabled)
	for section: Control in [%Audio, %Display, %Controls]:
		var tab: Button = tabs.get_node(String(section.name) + "Tab")
		tab.custom_minimum_size.y = OpeningTouchControls.MENU_ROW_HEIGHT if touch_enabled else DESKTOP_ROW_HEIGHT
		tab.pressed.connect(_show_section.bind(section))
	(tabs.get_node("AudioTab") as Button).button_pressed = true
	for target: Button in [%FrameLimit, %LowPower, %ShowFps, %Reflections, %CaptionSize, %Motion, %Fullscreen, %KeepAwake, %Voice, %Speed, %Speak]:
		target.custom_minimum_size.y = OpeningTouchControls.MENU_ROW_HEIGHT if touch_enabled else DESKTOP_ROW_HEIGHT
	%CaptionSize.set_pressed_no_signal(settings.large_captions)
	%LowPower.set_pressed_no_signal(settings.low_power)
	%ShowFps.set_pressed_no_signal(settings.show_fps)
	_show_frame_limit()
	%Motion.set_pressed_no_signal(settings.reduced_motion)
	%Fullscreen.set_pressed_no_signal(settings.fullscreen)
	%Fullscreen.visible = not touch_enabled and settings.supports_fullscreen()
	%KeepAwake.set_pressed_no_signal(settings.keep_screen_awake)
	%KeepAwake.visible = touch_enabled
	%Mouse.visible = not touch_enabled
	%Touch.visible = touch_enabled
	if touch_enabled:
		%Controls.move_child(%Touch, 0)
	_sync_sample()
	_refresh_voices()
	%Master.slider.grab_focus()


## Return the first enabled focus stop in the visible form, or null for the read-only reference.
func first_setting() -> Control:
	if %Audio.visible:
		return %Master.slider
	if %Display.visible:
		return %LowPower if %FrameLimit.disabled else %FrameLimit
	return null


func _ready() -> void:
	_build_controls_reference()
	for channel in %MixerChannels.get_children():
		channel.adjusted.connect(_change_volume)
	%CaptionSize.toggled.connect(_change_captions)
	%FrameLimit.pressed.connect(_cycle_frame_limit)
	%LowPower.toggled.connect(_change_low_power)
	%ShowFps.toggled.connect(_change_fps_counter)
	%Reflections.toggled.connect(_change_reflections)
	%Motion.toggled.connect(_change_motion)
	%Fullscreen.toggled.connect(_change_fullscreen)
	%KeepAwake.toggled.connect(_change_screen_awake)
	%Monitor.stream = _reference_tone()
	%Speak.pressed.connect(_play_sample)
	%VoiceSample.visibility_changed.connect(_on_sample_visibility_changed)
	if ProjectSettings.get_setting_with_override("audio/general/text_to_speech") and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		_voice_query = DisplayServer.tts_get_voices


## Build passive action/input pairs so both columns wrap at phone widths and screen readers
## can read their text. The scroll container owns all pointer and directional navigation.
func _build_controls_reference() -> void:
	for device: VBoxContainer in %Controls.get_children():
		var bindings: VBoxContainer = device.get_node("Bindings")
		for binding: Array in CONTROL_BINDINGS[String(device.name)]:
			var plate := PanelContainer.new()
			plate.name = binding[0]
			plate.theme_type_variation = &"BindingPlate"
			plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bindings.add_child(plate)
			var line := HBoxContainer.new()
			line.name = &"Line"
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			plate.add_child(line)
			var action := _binding_label(&"Action", binding[1], &"ControlReference")
			action.size_flags_stretch_ratio = 0.8
			line.add_child(action)
			var input := _binding_label(&"Input", binding[2], &"BindingValue")
			input.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			line.add_child(input)


## Make a non-interactive label that can shrink with the current settings rail width.
func _binding_label(node_name: StringName, value: String, style: StringName) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.theme_type_variation = style
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## Retry a single enumeration if the speech engine had no English voices when the panel opened.
## Leave populated options alone so changing tabs preserves the player's selection.
func _refresh_voices() -> void:
	if %Voice.item_count > 0:
		return
	if _voice_query.is_valid():
		for voice: Dictionary in _voice_query.call():
			if String(voice.language).begins_with("en"):
				%Voice.add_item("Voice · " + String(voice.name))
				%Voice.set_item_metadata(%Voice.item_count - 1, voice.id)
	for control: Control in [%Voice, %Speak, %Speed]:
		control.visible = %Voice.item_count > 0
	if %Voice.item_count == 0 and _voice_query.is_valid():
		%VoiceNote.text = "No English voice found. Select Audio again to retry."
	_sync_voice_preview()


## The speech API takes whole percentages. Two 5% faders give 0.25%,
## so use the quietest nonzero level unless the player actually muted a bus.
func _sample_gain() -> int:
	var gain := float(_settings.levels[&"Dialogue"]) * _settings.volume / 100.0
	return maxi(1, roundi(gain)) if gain > 0.0 else 0


## Audition the local speech engine without changing the authored scene timings.
func _play_sample() -> void:
	_sample_started = true
	DisplayServer.tts_speak("Workshop to control. I need the council chair.", %Voice.get_selected_metadata(),
			_sample_gain(), 1.0, 0.82 if %Speed.button_pressed else 1.0, 0, true)


## Distinguish muted output from an unavailable device voice and from game dialogue.
func _sync_voice_preview() -> void:
	if %Voice.item_count == 0:
		return
	%Speak.disabled = _sample_gain() == 0
	%VoiceNote.text = "Scene dialogue stays captioned."
	if %Speak.disabled:
		_stop_sample()
		# The note can scroll away on a phone. Keep the reason on the command.
		var muted := "Master" if _settings.volume == 0.0 else "Dialogue"
		if _settings.volume == 0.0 and _settings.levels[&"Dialogue"] == 0.0:
			muted = "Master and Dialogue"
		%Speak.text = muted + " muted"
	else:
		%Speak.text = "Play voice sample"


## Back removes the panel from the tree. Stop its preview even when no hide signal arrived.
func _exit_tree() -> void:
	_stop_sample()


## Stop the preview when its section or an ancestor is hidden.
func _on_sample_visibility_changed() -> void:
	if not %VoiceSample.is_visible_in_tree():
		_stop_sample()


## Cancel speech only if this panel started a preview. The speech engine has no per-utterance stop.
func _stop_sample() -> void:
	if _sample_started:
		_sample_started = false
		_cancel_voice_sample.call()


## Switch the contents of the instrument without leaving Settings or stealing tab focus.
func _show_section(selected: Control) -> void:
	for section: Control in [%Audio, %Display, %Controls]:
		section.visible = section == selected
	%VoiceSample.visible = selected == %Audio
	if selected == %Audio:
		_refresh_voices()


## Route a brief reference tone through the adjusted bus. Continuing a drag changes its
## level without restarting it on each input event.
func _change_volume(bus: StringName, value: float) -> void:
	_settings.set_level(bus, value)
	_sync_voice_preview()
	if %Monitor.bus != bus:
		%Monitor.stop()
		%Monitor.bus = bus
	if value > 0.0 and not %Monitor.playing:
		%Monitor.play()
	_commit()


## Synthesize a quiet workshop meter tone (180 ms of A4 at 22.05 kHz) with a soft
## attack and release. The stored PCM serves every movement while the panel is open.
func _reference_tone() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var frames := int(clip.mix_rate * 0.18)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	for i in frames:
		var phase := float(i) / clip.mix_rate * TAU * 440.0
		var envelope := sin(PI * i / frames)
		pcm.encode_s16(i * 2, roundi((sin(phase) + 0.12 * sin(2.0 * phase)) * envelope * 5500.0))
	clip.data = pcm
	return clip


## Preview the same point sizes the active room assigns to its dialogue strip.
func _sync_sample() -> void:
	%CaptionSample.add_theme_font_size_override("font_size", RoomPrompt.caption_pixels(_settings.large_captions))


## Store the caption size and resize the sample line to match.
func _change_captions(value: bool) -> void:
	_settings.large_captions = value
	_sync_sample()
	_commit()


## Store the reduced-motion choice; _commit() hands it to the paused room.
func _change_motion(value: bool) -> void:
	_settings.reduced_motion = value
	_commit()


## Cycle Match display and the fixed caps, then apply and save the new choice immediately.
func _cycle_frame_limit() -> void:
	var limits := Preferences.FRAME_LIMITS
	_settings.frame_limit = limits[(limits.find(_settings.frame_limit) + 1) % limits.size()]
	_settings.apply_frame_pacing()
	_show_frame_limit()
	_commit()


## Name the current frame limit on its row.
func _show_frame_limit() -> void:
	%PowerNote.visible = _settings.low_power
	%FrameLimit.disabled = _settings.low_power
	%Reflections.disabled = _settings.low_power
	# Report the active setting while preserving the saved choice for later.
	%Reflections.set_pressed_no_signal(_settings.floor_reflections and not _settings.low_power)
	var limit := 30 if _settings.low_power else _settings.frame_limit
	%FrameLimit.text = "Frame limit · " + ("Match display" if limit == Preferences.MATCH_DISPLAY else "%d FPS" % limit)


## Cap rendering at 30 FPS and skip reflections until the player switches back.
func _change_low_power(enabled: bool) -> void:
	_settings.low_power = enabled
	_settings.apply_frame_pacing()
	_show_frame_limit()
	_commit()


## Save whether the opening shell should show the measured frame rate.
func _change_fps_counter(enabled: bool) -> void:
	_settings.show_fps = enabled
	_commit()


## Apply the floor treatment to the current shot and subsequent rooms.
func _change_reflections(enabled: bool) -> void:
	_settings.floor_reflections = enabled
	_commit()


func _change_fullscreen(value: bool) -> void:
	_settings.fullscreen = value
	_settings.apply_display()
	_commit()


## Keep the phone awake only while this app owns the screen. Older preference files use
## Godot's normal handheld default until the player changes it here.
func _change_screen_awake(value: bool) -> void:
	_settings.keep_screen_awake = value
	_settings.apply_display()
	_commit()


## Hand every change to the paused room through the same apply_preferences() call main.gd
## makes as a room enters, so a preference added there also takes effect from Pause. The title
## has no room; the next room reads the saved choices as it enters. Then write the preferences,
## keeping the live ones when storage is unavailable and showing the write failure in place.
func _commit() -> void:
	if is_instance_valid(_room):
		_room.apply_preferences(_settings)
	feedback_changed.emit("" if _settings.save() == OK else "Can’t save settings. Check storage.")
