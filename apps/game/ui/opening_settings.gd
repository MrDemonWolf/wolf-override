extends RefCounted
## Local preferences for this opening. The prototype's configuration and saves use other files.

const PATH := "user://opening_settings.cfg"
var volume := 80.0 # Master level in percent. Zero mutes the bus entirely.
var large_captions := false
var reduced_motion := false
var fullscreen := false


## Restore known values only. A missing or damaged file leaves launch defaults in effect.
func restore() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		var saved_volume: Variant = config.get_value("audio", "master", volume)
		if typeof(saved_volume) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(saved_volume)):
			volume = clampf(saved_volume, 0.0, 100.0)
		large_captions = is_same(config.get_value("text", "large_captions", false), true)
		reduced_motion = is_same(config.get_value("accessibility", "reduced_motion", false), true)
		fullscreen = is_same(config.get_value("display", "fullscreen", false), true)
	apply_volume()
	apply_display()


## Persist preferences independently of the current room or any story progress.
func save() -> Error:
	var config := ConfigFile.new()
	config.set_value("audio", "master", volume)
	config.set_value("text", "large_captions", large_captions)
	config.set_value("accessibility", "reduced_motion", reduced_motion)
	config.set_value("display", "fullscreen", fullscreen)
	return config.save(PATH)


## Use the original game's linear-percent convention for the master mixer.
func apply_volume() -> void:
	var index := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(index, volume <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume / 100.0, 0.0001)))


## Desktop players own the display mode. The OS sizes the game on mobile.
func supports_fullscreen() -> bool:
	return OS.has_feature("pc")


## Apply the selected desktop mode without changing a headless runner's window state.
func apply_display() -> void:
	if supports_fullscreen() and DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
