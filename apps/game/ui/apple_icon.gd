extends RefCounted
## Points a macOS debug run at the Icon Composer wolf. The editor process is Godot,
## so the Dock would otherwise show Godot's icon. Headless runs and other platforms
## skip this. The exported app already carries WolfIcon.icns. Design files stay out
## of the pack through apple-icons/.gdignore, so the path is globalized from disk.
## studio_logo.gd and main.gd both call apply() because cold launch starts on the
## studio card and a later title reload must keep the same Dock icon.


## Set the native Dock icon when WolfIcon.icns is present beside the project.
static func apply() -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_feature("macos"):
		return
	var apple_icon := ProjectSettings.globalize_path("res://apple-icons/macos/WolfIcon.icns")
	if FileAccess.file_exists(apple_icon):
		DisplayServer.set_native_icon(apple_icon)
