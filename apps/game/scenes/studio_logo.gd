extends Control
## Thread-load the title and both rooms over the same painting used by the menu.

const TITLE_PATH := "res://scenes/main.tscn"
const Preferences := preload("res://ui/opening_settings.gd")
const MixerSync := preload("res://audio/mixer_sync.gd")
const AppleIcon := preload("res://ui/apple_icon.gd")

## Tests can point startup at a broken scene before it enters the tree.
var title_path := TITLE_PATH
var title: PackedScene
var load_error := false
var touch_enabled := OS.has_feature("mobile")
## The headless route can record an exit instead of ending the test process.
var quit_app := Callable()
var _quitting := false
var _preferences := Preferences.new()
@onready var _cover := $CorridorCover
@onready var _status: Label = $Stage/Status
@onready var _bar: ProgressBar = $Stage/LoadBar
@onready var _retry: Button = $Stage/Action
@onready var _signature: AudioStreamPlayer = $Signature


## Apply saved audio levels before starting the first-launch cue or a threaded request.
func _ready() -> void:
	AppleIcon.apply()
	_preferences.restore()
	$Stage/Credit.visible = not _preferences.studio_intro_seen
	_retry.pressed.connect(_start_load)
	get_viewport().size_changed.connect(_fit)
	_start_load()
	if not _preferences.studio_intro_seen and not load_error:
		_signature.play()


## Request the complete opening and show one readout tied to that request.
func _start_load() -> void:
	load_error = ResourceLoader.load_threaded_request(title_path, "PackedScene") != OK
	if load_error:
		_show_load_failure()
		return
	_status.text = "Loading"
	_bar.value = 0.0
	_bar.show()
	_retry.hide()
	_fit()


## Keep the cover visible and leave a focusable retry available to every input device.
func _show_load_failure() -> void:
	_status.text = "Couldn’t load game."
	_bar.hide()
	$Stage/Credit.hide()
	_retry.show()
	_retry.grab_focus()
	_fit()


## Reserve the menu column for live progress or Retry. Scale the track and minimum
## text size from window pixels to canvas units, including in a small desktop window.
func _fit() -> void:
	_cover.fit()
	var area: Rect2 = _cover.actions
	var pixel_scale := float(get_window().size.x) / maxf(1.0, get_viewport_rect().size.x)
	var font_size := maxi(20, ceili((12.0 if load_error else 14.0) / pixel_scale))
	_status.add_theme_font_size_override(&"font_size", font_size)
	_status.position = area.position
	_status.size = Vector2(area.size.x, 0.0)
	# Shaping against the new width gives the wrapped line height immediately.
	# Control's own size still reflects the old minimum until the layout pass.
	var status_bottom := _status.position.y + _status.get_minimum_size().y
	_bar.position = Vector2(area.position.x, status_bottom + 12.0)
	_bar.size = Vector2(area.size.x, 4.0 / pixel_scale)
	var credit: Label = $Stage/Credit
	credit.add_theme_font_size_override(&"font_size", maxi(16, ceili(11.0 / pixel_scale)))
	credit.position = Vector2(area.position.x, _bar.get_rect().end.y + 18.0)
	credit.size = Vector2(area.size.x, 0.0)
	if _retry.visible:
		var safe := OpeningTouchControls.safe_rect(get_viewport())
		var height := OpeningTouchControls.target_side(get_viewport(), safe) if touch_enabled else maxf(52.0, 32.0 / pixel_scale)
		_retry.add_theme_font_size_override(&"font_size", font_size)
		_retry.position = Vector2(area.position.x, minf(status_bottom + 10.0, safe.end.y - height - 6.0))
		_retry.size = Vector2(minf(area.size.x, 200.0), height)


## Route player input to Retry on failure. During a wait, an accept press belongs to
## startup and must not activate a title action in the same frame.
func _input(event: InputEvent) -> void:
	if not load_error and not _quitting and event.is_pressed():
		get_viewport().set_input_as_handled()


## Switch immediately after a successful resource poll. The title keeps the same cover.
func _process(_delta: float) -> void:
	if load_error:
		return
	_poll_title()
	if title:
		_open_title()


## Report monotonic Godot loader progress and drain failed requests before retrying them.
func _poll_title() -> void:
	var progress: Array = []
	var state := ResourceLoader.load_threaded_get_status(title_path, progress)
	if not progress.is_empty():
		_bar.value = maxf(_bar.value, float(progress[0]))
	if state == ResourceLoader.THREAD_LOAD_LOADED:
		title = ResourceLoader.load_threaded_get(title_path) as PackedScene
		load_error = title == null
		if title:
			_bar.value = 1.0
	elif state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if state == ResourceLoader.THREAD_LOAD_FAILED:
			ResourceLoader.load_threaded_get(title_path)
		load_error = true
	if load_error:
		_show_load_failure()


## Hand the remaining studio sound to the next scene so it never gates title input.
## Reparenting an AudioStreamPlayer stops playback, so resume from its current seconds.
func _open_title() -> void:
	var next := title.instantiate()
	if next == null:
		title = null
		load_error = true
		_show_load_failure()
		return
	var tree := get_tree()
	if _signature.playing:
		var seconds := _signature.get_playback_position()
		remove_child(_signature)
		next.add_child(_signature)
		next.ready.connect(_signature.play.bind(seconds), CONNECT_ONE_SHOT)
	if title_path == TITLE_PATH and not _preferences.studio_intro_seen:
		_preferences.studio_intro_seen = true
		_preferences.save()
	tree.change_scene_to_node(next)


## The root screen has nothing to save, so system Back and window Close can quit directly.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_WM_CLOSE_REQUEST:
		(quit_app if quit_app.is_valid() else quit_cleanly).call()


## Stop the ident and wait for the mixer before exiting. The scene tree joins a pending load.
func quit_cleanly(exit_code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	await MixerSync.stop_sounds_and_quit(self, exit_code)


## An early quit can arrive while the loader owns resources. Join it before engine shutdown.
func _exit_tree() -> void:
	if not title and not load_error:
		var state := ResourceLoader.load_threaded_get_status(title_path)
		if state in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(title_path)
