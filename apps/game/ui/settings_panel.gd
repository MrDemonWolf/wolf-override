extends VBoxContainer
## The workshop's setup panel. Preferences apply immediately to the mixer, OS window and active shot.

const Preferences := preload("res://ui/opening_settings.gd")
var _settings: Preferences
var _room: Node
## Minimum row height for mouse and controller settings, in console units.
const DESKTOP_ROW_HEIGHT := 44.0


## Configure all sections without emitting changes. Music, speech and Foley can be auditioned
## independently. The first focus remains on the master fader for keyboard and controller users.
func configure(settings: Preferences, room: Node, touch_enabled: bool) -> void:
	_settings = settings
	_room = room
	for channel in %Audio.get_children():
		channel.configure(settings.levels[channel.bus], touch_enabled)
	for target: Button in [%FrameLimit, %Reflections, %CaptionSize, %Motion, %Fullscreen, %KeepAwake, %AudioTab, %DisplayTab, %ControlsTab]:
		target.custom_minimum_size.y = OpeningTouchControls.MENU_ROW_HEIGHT if touch_enabled else DESKTOP_ROW_HEIGHT
	%CaptionSize.set_pressed_no_signal(settings.large_captions)
	_show_frame_limit()
	%Reflections.set_pressed_no_signal(settings.floor_reflections)
	%Motion.set_pressed_no_signal(settings.reduced_motion)
	%Fullscreen.set_pressed_no_signal(settings.fullscreen)
	%Fullscreen.visible = not touch_enabled and settings.supports_fullscreen()
	%KeepAwake.set_pressed_no_signal(settings.keep_screen_awake)
	%KeepAwake.visible = touch_enabled
	%Touch.visible = touch_enabled
	if touch_enabled:
		%Controls.move_child(%Touch, 0)
	_sync_sample()
	%Master.slider.grab_focus()


func _ready() -> void:
	for channel in %Audio.get_children():
		channel.adjusted.connect(_change_volume)
	for section: Control in [%Audio, %Display, %Controls]:
		var tab: Button = %Tabs.get_node(String(section.name) + "Tab")
		tab.pressed.connect(_show_section.bind(section))
	%CaptionSize.toggled.connect(_change_captions)
	%FrameLimit.pressed.connect(_cycle_frame_limit)
	%Reflections.toggled.connect(_change_reflections)
	%Motion.toggled.connect(_change_motion)
	%Fullscreen.toggled.connect(_change_fullscreen)
	%KeepAwake.toggled.connect(_change_screen_awake)
	%Monitor.stream = _reference_tone()


## Switch the contents of the instrument without leaving Settings or stealing tab focus.
func _show_section(selected: Control) -> void:
	for section: Control in [%Audio, %Display, %Controls]:
		section.visible = section == selected


## Route a brief reference tone through the adjusted bus. Continuing a drag changes its
## level without restarting it on each input event.
func _change_volume(bus: StringName, value: float) -> void:
	_settings.set_level(bus, value)
	if %Monitor.bus != bus:
		%Monitor.stop()
		%Monitor.bus = bus
	if value > 0.0 and not %Monitor.playing:
		%Monitor.play()
	_save()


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


func _change_captions(value: bool) -> void:
	_settings.large_captions = value
	_sync_sample()
	if _room != null:
		_room.call("set_large_captions", value)
	_save()


func _change_motion(value: bool) -> void:
	_settings.reduced_motion = value
	if _room != null and _room.has_method("set_reduced_motion"):
		_room.call("set_reduced_motion", value)
	_save()


## Cycle Match display and the fixed caps, then apply and save the new choice immediately.
func _cycle_frame_limit() -> void:
	var limits := Preferences.FRAME_LIMITS
	_settings.frame_limit = limits[(limits.find(_settings.frame_limit) + 1) % limits.size()]
	_settings.apply_display()
	_show_frame_limit()
	_save()


## Name the current frame limit on its row.
func _show_frame_limit() -> void:
	var limit := _settings.frame_limit
	%FrameLimit.text = "Frame limit · " + ("Match display" if limit == Preferences.MATCH_DISPLAY else "%d FPS" % limit)


## Apply the floor treatment to the current shot and subsequent rooms.
func _change_reflections(enabled: bool) -> void:
	_settings.floor_reflections = enabled
	if is_instance_valid(_room):
		_room.set("floor_reflections", enabled)
	_save()


func _change_fullscreen(value: bool) -> void:
	_settings.fullscreen = value
	_settings.apply_display()
	_save()


## Keep the phone awake only while this app owns the screen. Older preference files use
## Godot's normal handheld default until the player changes it here.
func _change_screen_awake(value: bool) -> void:
	_settings.keep_screen_awake = value
	_settings.apply_display()
	_save()


## Keep the live preferences when storage is unavailable; communicate the write failure in place.
func _save() -> void:
	%StorageError.visible = _settings.save() != OK
