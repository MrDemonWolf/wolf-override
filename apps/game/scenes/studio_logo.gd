extends Control
## The startup console loads the title and both rooms. Its progress comes from Godot.
## Only the first successful title handoff gets the full studio ident.

const TITLE_PATH := "res://scenes/main.tscn"
const Preferences := preload("res://ui/opening_settings.gd")
const MixerSync := preload("res://audio/mixer_sync.gd")
## Length of the authored first-launch audio signature, in seconds.
const FIRST_IDENT_SECONDS := 1.82
## Ease out the first ident after its signature. Repeat launches and skips cut to the title.
const FADE_SECONDS := 0.18
## Layout reference units for the wide and stacked startup compositions.
const WIDE_STAGE := Vector2(960, 540)
const TALL_STAGE := Vector2(560, 820)

## Tests can point the card at a damaged scene before it enters the tree.
var title_path := TITLE_PATH
var elapsed := 0.0
var fade_age := 0.0
var skip_requested := false
var reduced_motion := false
var title: PackedScene
var load_error := false
## The headless route can record an exit instead of ending the test run.
var quit_app := Callable()
var _quitting := false
var _preferences := Preferences.new()


## Apply saved audio and display preferences before the sonic ident plays.
func _ready() -> void:
	_preferences.restore()
	reduced_motion = _preferences.reduced_motion
	var frame := StyleBoxFlat.new()
	frame.bg_color = get_theme_color(&"recess", &"Console")
	frame.border_color = get_theme_color(&"rim", &"Console")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(8)
	$Stage/LoadPanel.add_theme_stylebox_override(&"panel", frame)
	$Stage/Glow.modulate = Color(get_theme_color(&"signal", &"Console"), 0.21)
	$Stage/LoadBar.value_changed.connect(_show_percent)
	$Stage/Action.pressed.connect(_activate_action)
	get_viewport().size_changed.connect(_fit)
	resized.connect(_fit)
	_start_load()
	if not _preferences.studio_intro_seen and not load_error:
		$Signature.play()


## Thread-load the complete opening before the title offers Play.
func _start_load() -> void:
	load_error = ResourceLoader.load_threaded_request(title_path, "PackedScene") != OK
	$Stage/Status.text = "Loading assets"
	$Stage/LoadBar.value = 0.0
	$Stage/LoadBar.show()
	$Stage/Percent.show()
	$Stage/Action.text = "Skip intro"
	$Stage/Action.focus_mode = Control.FOCUS_NONE
	$Stage/Action.visible = not _preferences.studio_intro_seen and not skip_requested
	if load_error:
		_show_load_failure()
		return
	_fit()


## Keep the game identity and give the failure a focusable retry for every input device.
func _show_load_failure() -> void:
	$Stage/Status.text = "Couldn’t load the game."
	$Stage/LoadBar.value = 0.0
	$Stage/LoadBar.hide()
	$Stage/Percent.hide()
	$Stage/Action.text = "Retry"
	$Stage/Action.focus_mode = Control.FOCUS_ALL
	$Stage/Action.show()
	$Stage/Action.grab_focus()
	_fit()


## Frame painted WOLF alongside the console in landscape and above it in portrait.
## Rectangles use stage units, with text sized against actual screen pixels.
func _fit() -> void:
	var safe := OpeningTouchControls.safe_rect(get_viewport())
	var stacked := safe.size.x < safe.size.y * 0.86
	var reference := TALL_STAGE if stacked else WIDE_STAGE
	var fit := minf(safe.size.y / reference.y, safe.size.x / reference.x)
	if fit <= 0:
		return
	$Stage.scale = Vector2.ONE * fit
	$Stage.position = safe.get_center() - reference * fit * 0.5
	var pixel_scale := fit * maxi(1, get_window().size.x) / maxf(1.0, get_viewport_rect().size.x)
	var status_size := maxi(22, ceili((14.0 if _preferences.large_captions else 12.0) / pixel_scale))
	var brand_size := maxi(16, ceili(11.0 / pixel_scale))
	var panel_rect := Rect2(28, 32, 504, 756) if stacked else Rect2(48, 47, 864, 446)
	var hero_rect := Rect2(64, 127, 432, 326) if stacked else Rect2(507, 101, 369, 342)
	var brand := Vector2(66, 61) if stacked else Vector2(90, 92)
	var mark_side := 48.0
	var column := Rect2(66, 463, 428, 284) if stacked else Rect2(90, 171, 404, 292)
	_place($Stage/LoadPanel, panel_rect)
	_place($Stage/Glow, hero_rect.grow(-12.0))
	_place($Stage/Hero, hero_rect)
	_place($Stage/Mark, Rect2(brand, Vector2.ONE * mark_side))
	$Stage/CompanyName.add_theme_font_size_override("font_size", brand_size)
	_place($Stage/CompanyName, Rect2(brand + Vector2(58, 0), Vector2(column.size.x - 58, mark_side)))
	_place($Stage/CoverWordmark, Rect2(column.position, Vector2(column.size.x, 113)))
	var status_y := column.position.y + 127.0
	var track_y := status_y + 89.0
	var percent: Label = $Stage/Percent
	percent.add_theme_font_size_override("font_size", status_size)
	var percent_width := ceili(percent.get_theme_font("font").get_string_size("100%", HORIZONTAL_ALIGNMENT_LEFT, -1, status_size).x) + 12.0
	var status_width := column.size.x if load_error else column.size.x - percent_width - 8.0
	var status: Label = $Stage/Status
	status.add_theme_font_size_override("font_size", status_size)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(status, Rect2(column.position.x, status_y, status_width, 80.0))
	_place(percent, Rect2(column.end.x - percent_width, status_y, percent_width, 80.0))
	percent.position.x = column.end.x - percent.size.x
	_place($Stage/LoadBar, Rect2(column.position.x, track_y, column.size.x, maxf(7.0, 2.0 / pixel_scale)))
	var action: Button = $Stage/Action
	action.add_theme_font_size_override("font_size", brand_size)
	_place(action, Rect2(column.position.x, track_y + (0.0 if load_error else 20.0), 182.0, 46.0))


## Assign a control's stage-space bounds without changing the shared stage scale.
func _place(control: Control, bounds: Rect2) -> void:
	control.position = bounds.position
	control.size = bounds.size


## Display the same 0–1 fraction as the bar, rounded down until the loader reaches 1.
func _show_percent(fraction: float) -> void:
	$Stage/Percent.text = "%d%%" % floori(fraction * 100.0)


## Leave failed loads to the native Retry control. Consume pressed input on the
## ident before it can also activate a command on the title.
func _input(event: InputEvent) -> void:
	if load_error or _quitting:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo
			or event is InputEventJoypadButton and event.pressed
			or event is InputEventMouseButton and event.pressed
			or event is InputEventScreenTouch and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		_activate_action()


## Retry a failed request or skip the studio performance while assets keep loading.
func _activate_action() -> void:
	if load_error:
		_start_load()
		return
	skip_requested = true
	$Stage/Action.hide()
	$Signature.stop()


## Give Ready a process tick before replacing the scene. Repeat launches and
## deliberate skips have no timed presentation gate.
func _process(delta: float) -> void:
	elapsed += delta
	if not reduced_motion and not _preferences.studio_intro_seen:
		$Stage/Hero.modulate.a = lerpf(0.72, 1.0, smoothstep(0.0, 0.55, elapsed))
	if not title:
		if not load_error:
			_poll_title()
		return
	if skip_requested or _preferences.studio_intro_seen:
		_open_title()
	elif elapsed >= FIRST_IDENT_SECONDS:
		fade_age += delta
		$Stage.modulate.a = 1.0 if reduced_motion else 1.0 - smoothstep(0.0, FADE_SECONDS, fade_age)
		if reduced_motion or fade_age >= FADE_SECONDS:
			_open_title()


## Convert the threaded resource status to useful UI, and drain failed requests so retry can reload.
func _poll_title() -> void:
	var progress: Array = []
	var state := ResourceLoader.load_threaded_get_status(title_path, progress)
	if not progress.is_empty():
		$Stage/LoadBar.value = maxf($Stage/LoadBar.value, float(progress[0]))
	if state == ResourceLoader.THREAD_LOAD_LOADED:
		title = ResourceLoader.load_threaded_get(title_path) as PackedScene
		load_error = title == null
		if title:
			$Stage/LoadBar.value = 1.0
			$Stage/Status.text = "Ready"
	elif state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if state == ResourceLoader.THREAD_LOAD_FAILED:
			ResourceLoader.load_threaded_get(title_path)
		load_error = true
	if load_error:
		_show_load_failure()


## Record first launch only when the declared game title can take over successfully.
func _open_title() -> void:
	set_process(false)
	if get_tree().change_scene_to_packed(title) == OK and title_path == TITLE_PATH:
		if not _preferences.studio_intro_seen:
			_preferences.studio_intro_seen = true
			_preferences.save()


## Android's Back button and back swipe arrive as a go-back request. project.godot sets
## quit_on_go_back=false so the title shell can step back one menu at a time, which leaves
## this card, the app's root screen with nothing to save, to quit on its own. Without it a
## player stuck on "Load failed" could leave only through Home or Recents. project.godot also
## sets auto_accept_quit=false, from this first scene on, so closing the window (or Quit in the
## Mac menu, which Godot turns into a close request) must quit here too.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_WM_CLOSE_REQUEST:
		(quit_app if quit_app.is_valid() else quit_cleanly).call()

## The card's way out, before the title shell loads; main.gd's quit_cleanly takes over from there.
## MixerSync.stop_sounds_and_quit stops this card's processing, so the card cannot hand over to the
## title during the wait, stops the ident, waits for the mixer to release it and quits with exit_code.
## Quitting with the ident still in the mixer leaks it. _exit_tree then joins a load still running.
## Later calls return at once.
func quit_cleanly(exit_code: int = 0) -> void:
	if _quitting:
		return
	_quitting = true
	await MixerSync.stop_sounds_and_quit(self, exit_code)

## An early quit can arrive while the loader still owns resources. Join it before engine shutdown.
func _exit_tree() -> void:
	$Signature.stop()
	if not title and not load_error:
		var state := ResourceLoader.load_threaded_get_status(title_path)
		if state in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(title_path)
