extends RefCounted
## Local preferences for this opening. The prototype's configuration and saves use other files.
## Stored as JSON through storage/json_file.gd, so reading the file never constructs objects or
## runs code, and an interrupted save leaves the previous preferences readable.

const JsonFile := preload("res://storage/json_file.gd")
const PATH := "user://opening_settings.json"
## Earlier builds of this opening (from November 28, 2026) kept the same values in a ConfigFile.
## restore() migrates it once.
const LEGACY_PATH := "user://opening_settings.cfg"
## Ten scalars take about 300 bytes. The cap bounds reads of a damaged or planted file.
const MAX_BYTES := 4096
## Format of the JSON document. A reader that meets another number ignores the file.
const VERSION := 1
## Percent at first launch. The child buses preserve the authored balance at unity gain.
const MIX_DEFAULTS := {&"Master": 80.0, &"Music": 100.0, &"Dialogue": 100.0, &"Effects": 100.0}
## The section each preference had in the legacy ConfigFile, keyed by its name in both formats.
const LEGACY_SECTIONS := {"master": "audio", "music": "audio", "dialogue": "audio", "effects": "audio",
	"large_captions": "text", "reduced_motion": "accessibility", "fullscreen": "display",
	"keep_screen_awake": "display", "frame_limit": "display", "floor_reflections": "display"}
var levels := MIX_DEFAULTS.duplicate()
var volume: float:
	get:
		return levels[&"Master"]
var large_captions := false
var reduced_motion := false
var fullscreen := false
## frame_limit value meaning no cap: VSync shows one new frame per display refresh.
const MATCH_DISPLAY := 0
## Player choices in the order the Settings row cycles them, in frames per second.
## 30 and 60 save battery; 120 suits high-refresh panels.
const FRAME_LIMITS := [MATCH_DISPLAY, 30, 60, 120]
## Fewest physics ticks per second. The room scripts were tuned and tested at 60.
const MIN_POSE_TICKS := 60
## Most physics ticks per second: one per refresh on a 240 Hz monitor, the fastest common panel.
## A tick only advances poses and physics; the actor meshes rebuild at most once per shown frame
## (greybox_room.gd redraw_if_changed), so this cap bounds the per-tick pose work alone.
const MAX_POSE_TICKS := 240
var frame_limit := MATCH_DISPLAY
var low_power := false
var show_fps := false
var floor_reflections := true
var keep_screen_awake := true
## Record the first completed title handoff. Later launches can skip the studio performance.
var studio_intro_seen := false


## Restore known values from JSON, or migrate the last readable legacy preferences.
## Remove the legacy file only when a readable current version exists.
func restore() -> void:
	var stored: Variant = JsonFile.read(PATH, MAX_BYTES)
	var current: bool = stored != null and JsonFile.is_number(stored.get("version")) and stored.version == VERSION
	if current:
		_apply(stored)
	elif FileAccess.file_exists(LEGACY_PATH):
		var legacy := _read_legacy()
		_apply(legacy)
		current = not legacy.is_empty() and save() == OK
	else:
		_apply({})
	if current and FileAccess.file_exists(LEGACY_PATH):
		DirAccess.remove_absolute(LEGACY_PATH)

## Persist preferences independently of the current room or any story progress.
## Refuse to replace preferences from a newer build, including when recovering from a backup.
func save() -> Error:
	var stored: Variant = JsonFile.read(PATH, MAX_BYTES)
	var version: Variant = stored.get("version") if stored != null else null
	if JsonFile.is_number(version) and version > VERSION:
		return ERR_UNAVAILABLE
	var data := {"version": VERSION, "large_captions": large_captions, "reduced_motion": reduced_motion,
		"fullscreen": fullscreen, "keep_screen_awake": keep_screen_awake, "frame_limit": frame_limit,
		"floor_reflections": floor_reflections, "low_power": low_power, "show_fps": show_fps,
		"studio_intro_seen": studio_intro_seen}
	for bus: StringName in levels:
		data[String(bus).to_lower()] = levels[bus]
	return JsonFile.write(PATH, data, MAX_BYTES)


## Take each preference from data when it has the right type, else its launch default, then apply
## the mixer and display. Keys are the lower-case names save() writes.
func _apply(data: Dictionary) -> void:
	for bus: StringName in MIX_DEFAULTS:
		var saved: Variant = data.get(String(bus).to_lower())
		set_level(bus, float(saved) if JsonFile.is_number(saved) else MIX_DEFAULTS[bus])
	large_captions = _flag(data, "large_captions", false)
	reduced_motion = _flag(data, "reduced_motion", false)
	fullscreen = _flag(data, "fullscreen", false)
	keep_screen_awake = _flag(data, "keep_screen_awake", true)
	low_power = _flag(data, "low_power", false)
	show_fps = _flag(data, "show_fps", false)
	studio_intro_seen = _flag(data, "studio_intro_seen", false)
	floor_reflections = _flag(data, "floor_reflections", true)
	var limit: Variant = data.get("frame_limit")
	var whole := JsonFile.is_number(limit) and float(limit) == roundf(float(limit))
	frame_limit = int(limit) if whole and int(limit) in FRAME_LIMITS else MATCH_DISPLAY
	apply_display()


## A stored boolean, or fallback when the key is missing or holds any other type.
static func _flag(data: Dictionary, key: String, fallback: bool) -> bool:
	var value: Variant = data.get(key)
	return value if typeof(value) == TYPE_BOOL else fallback


## Read the legacy ConfigFile as text. ConfigFile.load cannot be used: Godot's VariantParser builds
## Object(...) and Resource(...) values, running any script they carry, before a type check could
## reject them. Only `name=true|false|number` lines under the expected section are kept; anything
## else, including object forms, is ignored. Returns the keys save() uses.
func _read_legacy() -> Dictionary:
	var values := {}
	var input := FileAccess.open(LEGACY_PATH, FileAccess.READ)
	if input == null or input.get_length() > MAX_BYTES:
		return values
	var header := RegEx.create_from_string("^\\[([a-z_]+)\\]$")
	var entry := RegEx.create_from_string("^([a-z_]+)\\s*=\\s*(true|false|-?[0-9]+(?:\\.[0-9]+)?)$")
	var section := ""
	for line in input.get_as_text().split("\n"):
		var text := line.strip_edges()
		var heading := header.search(text)
		if heading != null:
			section = heading.get_string(1)
			continue
		var found := entry.search(text)
		if found == null or LEGACY_SECTIONS.get(found.get_string(1)) != section:
			continue
		var literal := found.get_string(2)
		if literal in ["true", "false"]:
			values[found.get_string(1)] = literal == "true"
		else:
			values[found.get_string(1)] = literal.to_float() if "." in literal else literal.to_int()
	return values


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


## Frames per second the screen can show under the frame limit. When the refresh rate is unknown
## (headless, or a platform that reports 0), the chosen cap, or 0 (MATCH_DISPLAY) under Match
## display. VSync stays on for every choice
## (display/window/vsync/vsync_mode keeps Godot's default, Enabled), so frames never tear and
## the refresh rate is the ceiling: a cap at or above it behaves like Match display.
func shown_rate() -> int:
	var cap := 30 if low_power else frame_limit
	var refresh := roundi(DisplayServer.screen_get_refresh_rate(DisplayServer.SCREEN_OF_MAIN_WINDOW))
	if refresh <= 0:
		return cap
	return refresh if cap == MATCH_DISPLAY else mini(cap, refresh)


## Set the runtime cap without changing the saved cap or the OS window mode.
func apply_frame_pacing() -> void:
	Engine.max_fps = 30 if low_power else frame_limit
	# The rooms update actor poses on physics ticks without interpolation. One tick per shown
	# frame keeps motion even. Extra ticks only advance poses no frame shows, because each room
	# rebuilds its meshes at most once per shown frame (greybox_room.gd redraw_if_changed).
	Engine.physics_ticks_per_second = clampi(shown_rate(), MIN_POSE_TICKS, MAX_POSE_TICKS)

## Apply the saved pacing and platform window or wake preference at launch.
func apply_display() -> void:
	apply_frame_pacing()
	if DisplayServer.get_name() == "headless":
		return
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_keep_on(keep_screen_awake)
	elif supports_fullscreen():
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
