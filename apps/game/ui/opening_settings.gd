extends RefCounted
## Local preferences for this opening. The prototype's configuration and saves use other files.

const PATH := "user://opening_settings.cfg"
## Percent at first launch. The child buses preserve the authored balance at unity gain.
const MIX_DEFAULTS := {&"Master": 80.0, &"Music": 100.0, &"Dialogue": 100.0, &"Effects": 100.0}
var levels := MIX_DEFAULTS.duplicate()
var volume: float:
	get:
		return levels[&"Master"]
var large_captions := false
var reduced_motion := false
var fullscreen := false
## Player-selectable frame budgets in frames per second.
const FRAME_LIMITS := [30, 60, 120]
var frame_limit := 60
var floor_reflections := true
var keep_screen_awake := true


## Restore known values only. A missing or damaged file leaves launch defaults in effect.
func restore() -> void:
	var config := ConfigFile.new()
	config.load(PATH)
	for bus: StringName in MIX_DEFAULTS:
		var fallback: float = MIX_DEFAULTS[bus]
		var saved: Variant = config.get_value("audio", String(bus).to_lower(), fallback)
		var valid := typeof(saved) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(saved))
		set_level(bus, float(saved) if valid else fallback)
	large_captions = is_same(config.get_value("text", "large_captions", false), true)
	reduced_motion = is_same(config.get_value("accessibility", "reduced_motion", false), true)
	fullscreen = is_same(config.get_value("display", "fullscreen", false), true)
	var saved_awake: Variant = config.get_value("display", "keep_screen_awake", true)
	keep_screen_awake = saved_awake if typeof(saved_awake) == TYPE_BOOL else true
	var limit: Variant = config.get_value("display", "frame_limit", 60)
	frame_limit = limit if typeof(limit) == TYPE_INT and limit in FRAME_LIMITS else 60
	floor_reflections = not is_same(config.get_value("display", "floor_reflections", true), false)
	apply_display()


## Persist preferences independently of the current room or any story progress.
func save() -> Error:
	var config := ConfigFile.new()
	for bus: StringName in levels:
		config.set_value("audio", String(bus).to_lower(), levels[bus])
	config.set_value("text", "large_captions", large_captions)
	config.set_value("accessibility", "reduced_motion", reduced_motion)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "keep_screen_awake", keep_screen_awake)
	config.set_value("display", "frame_limit", frame_limit)
	config.set_value("display", "floor_reflections", floor_reflections)
	return config.save(PATH)


## Change one real mixer channel using linear percent. Zero mutes that bus, including its children.
func set_level(bus: StringName, value: float) -> void:
	var percent := clampf(value, 0.0, 100.0)
	levels[bus] = percent
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, percent <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(percent / 100.0, 0.0001)))


## Desktop players own the display mode. The OS sizes the game on mobile.
func supports_fullscreen() -> bool:
	return OS.has_feature("pc")


## Apply the handheld wake preference or the desktop window mode on a real display.
func apply_display() -> void:
	Engine.max_fps = frame_limit
	# The opening updates actor poses on physics ticks. Feed each 120 Hz frame a fresh pose.
	Engine.physics_ticks_per_second = maxi(60, frame_limit)
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_keep_on(keep_screen_awake)
	elif supports_fullscreen():
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
