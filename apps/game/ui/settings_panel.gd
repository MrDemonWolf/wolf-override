extends VBoxContainer
## The workshop's setup panel. Preferences apply immediately to the mixer, OS window and active shot.

signal back_requested
const Preferences := preload("res://ui/opening_settings.gd")
var _settings: Preferences
var _room: Node


## Initialise control state without emitting changes, then give the physical fader first focus.
func configure(settings: Preferences, room: Node, touch_enabled: bool) -> void:
	_settings = settings
	_room = room
	if touch_enabled:
		for target: Control in [%MasterLevel, %CaptionSize, %Motion, %Fullscreen, %Back]:
			target.custom_minimum_size.y = OpeningTouchControls.MENU_ROW_HEIGHT
	%MasterLevel.set_value_no_signal(settings.volume)
	%CaptionSize.set_pressed_no_signal(settings.large_captions)
	%Motion.set_pressed_no_signal(settings.reduced_motion)
	%Fullscreen.set_pressed_no_signal(settings.fullscreen)
	%Fullscreen.visible = not touch_enabled and settings.supports_fullscreen()
	%Readout.text = "%d%%" % int(settings.volume)
	_sync_sample()
	%MasterLevel.grab_focus()


func _ready() -> void:
	%MasterLevel.draw.connect(_draw_fader)
	%MasterLevel.value_changed.connect(_change_volume)
	%CaptionSize.toggled.connect(_change_captions)
	%Motion.toggled.connect(_change_motion)
	%Fullscreen.toggled.connect(_change_fullscreen)
	%Back.pressed.connect(back_requested.emit)
	%Monitor.stream = _reference_tone()


## Draw the fader's etched graduation marks and keyboard focus on top of its native slider.
func _draw_fader() -> void:
	var slider: HSlider = %MasterLevel
	for mark in 11:
		var x := lerpf(8.0, slider.size.x - 8.0, mark / 10.0)
		slider.draw_line(Vector2(x, slider.size.y - 5), Vector2(x, slider.size.y - (10 if mark % 5 == 0 else 8)), Color("#698394"), 1)
	if slider.has_focus():
		slider.draw_style_box(get_theme_stylebox("focus", "Button"), Rect2(Vector2.ZERO, slider.size))


## The fader plays a short reference through Master. While dragging, change gain
## on the sounding note rather than retriggering a voice for each pointer event.
func _change_volume(value: float) -> void:
	_settings.volume = value
	_settings.apply_volume()
	%Readout.text = "%d%%" % int(value)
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


func _change_fullscreen(value: bool) -> void:
	_settings.fullscreen = value
	_settings.apply_display()
	_save()


## Keep the live preferences when storage is unavailable; communicate the write failure in place.
func _save() -> void:
	%StorageError.visible = _settings.save() != OK
