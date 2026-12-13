extends Control
## Cold launch reveals the company mark and loads the title and both rooms.
## The progress bar reports Godot's resource load. Elapsed time drives only the ident.

## Scene loaded behind the card. Tests point it at a damaged file before the card enters the tree.
var title_path := "res://scenes/main.tscn"
const Preferences := preload("res://ui/opening_settings.gd")
const MixerSync := preload("res://audio/mixer_sync.gd")
## Seconds on the studio card allow the sonic signature to resolve after a fast load.
const HOLD_UNTIL := 2.15
const FADE_SECONDS := 0.24
var elapsed := 0.0
var fade_age := 0.0
var skip_requested := false
var reduced_motion := false
var title: PackedScene
var load_error := false
## Leaves the app when Android Back or a window close reaches this card; empty means quit_cleanly.
## The headless route records the call instead, because quitting would end the test run.
var quit_app := Callable()
## Set by the first quit_cleanly call, which later calls then ignore.
var _quitting := false

## Apply saved audio/display preferences before the sonic ident plays.
func _ready() -> void:
	var prefs := Preferences.new()
	prefs.restore()
	reduced_motion = prefs.reduced_motion
	_fit()
	get_viewport().size_changed.connect(_fit)
	resized.connect(_fit)
	$Stage/Mark.modulate.a = 1.0 if reduced_motion else 0.0
	$Stage/CompanyName.modulate.a = $Stage/Mark.modulate.a
	_start_load()
	$Signature.play()

## Thread-load the complete opening, including the adjacent workshop, before the title offers Play.
func _start_load() -> void:
	load_error = ResourceLoader.load_threaded_request(title_path, "PackedScene") != OK
	$Stage/Status.theme_type_variation = &"SecondaryText"
	$Stage/Status.text = "Loading"
	$Stage/LoadBar.value = 0.0

## Center the mark and name as one lockup inside the display safe area. The loading
## strip sits below it with a 12 physical pixel text floor for small desktop windows.
func _fit() -> void:
	var safe := OpeningTouchControls.safe_rect(get_viewport())
	var fit := minf(safe.size.y / 540.0, safe.size.x / 430.0)
	if fit <= 0:
		return
	$Stage.scale = Vector2.ONE * fit
	$Stage.position = safe.get_center() - Vector2(480, 270) * fit
	var pixel_scale := fit * get_window().size.x / maxf(1.0, get_viewport_rect().size.x)
	var name_label: Label = $Stage/CompanyName
	name_label.add_theme_font_size_override("font_size", maxi(35, ceili(15.0 / pixel_scale)))
	var status: Label = $Stage/Status
	status.add_theme_font_size_override("font_size", maxi(17, ceili(12.0 / pixel_scale)))
	var bar: ProgressBar = $Stage/LoadBar
	bar.size = Vector2(maxf(148.0, 82.0 / pixel_scale), maxf(3.0, 2.0 / pixel_scale))
	bar.position = Vector2(480.0 - bar.size.x * 0.5, 499.0)
	status.size = Vector2(safe.size.x / fit - 16.0, status.get_minimum_size().y)
	status.position = Vector2(480.0 - status.size.x * 0.5, bar.position.y - status.size.y - 8.0)

## Skipping shortens only the performance. The title receives fresh, released input.
func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo
			or event is InputEventJoypadButton and event.pressed
			or event is InputEventMouseButton and event.pressed
			or event is InputEventScreenTouch and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		if load_error:
			_start_load()
		else:
			skip_requested = true
			$Signature.stop()

## A fast load fills the bar immediately. A slow load keeps the finished studio card on screen.
func _process(delta: float) -> void:
	elapsed += delta
	$Stage/Mark.modulate.a = 1.0 if reduced_motion else smoothstep(0.0, 0.44, elapsed)
	$Stage/CompanyName.modulate.a = 1.0 if reduced_motion else smoothstep(0.23, 0.74, elapsed)
	if not title and not load_error:
		var progress: Array = []
		var state := ResourceLoader.load_threaded_get_status(title_path, progress)
		if not progress.is_empty():
			$Stage/LoadBar.value = maxf($Stage/LoadBar.value, float(progress[0]))
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			title = ResourceLoader.load_threaded_get(title_path) as PackedScene
			load_error = title == null
			$Stage/LoadBar.value = 1.0
			$Stage/Status.text = "Ready"
		elif state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			# Collect a failed request at once. Until load_threaded_get does, Godot answers a new
			# request for the same path with the failed task, so a retry would never read the file again.
			if state == ResourceLoader.THREAD_LOAD_FAILED:
				ResourceLoader.load_threaded_get(title_path)
			load_error = true
	if load_error:
		$Stage/Status.theme_type_variation = &"InstrumentLabel"
		$Stage/Status.text = "Load failed. Tap or press any button to retry."
	elif title and (skip_requested or elapsed >= HOLD_UNTIL):
		fade_age += delta
		$Stage.modulate.a = 1.0 - smoothstep(0.0, FADE_SECONDS, fade_age)
		if fade_age >= FADE_SECONDS:
			set_process(false)
			get_tree().change_scene_to_packed(title)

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
