extends Control
## Cold launch reveals the company mark and loads the title and both rooms.
## The progress bar reports Godot's resource load. Elapsed time drives only the ident.

## Scene loaded behind the card. Tests point it at a damaged file before the card enters the tree.
var title_path := "res://scenes/main.tscn"
const Preferences := preload("res://ui/opening_settings.gd")
const MixerSync := preload("res://audio/mixer_sync.gd")
## Seconds on the studio card allow the sonic signature to resolve after a fast load.
const HOLD_UNTIL := 2.15
## Seconds for the studio card to yield to the title after the ident or a skip.
const FADE_SECONDS := 0.24
## Layout coordinates in the same design space as the title shell (960 × 540 units).
const STAGE_CENTER := Vector2(480.0, 270.0)
const PANEL_WIDTH := 448.0
const TRACK_WIDTH := 352.0
const TRACK_Y := 446.0
## Room in physical pixels for the retry prompt at the 12 px font floor.
const RETRY_WIDTH_PX := 310.0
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
	var frame := StyleBoxFlat.new()
	frame.bg_color = get_theme_color(&"recess", &"Console")
	frame.border_color = get_theme_color(&"rim", &"Console")
	frame.border_width_left = 2
	frame.border_width_top = 1
	frame.border_width_right = 1
	frame.border_width_bottom = 1
	$Stage/LoadPanel.add_theme_stylebox_override(&"panel", frame)
	$Stage/LoadBar.value_changed.connect(_show_percent)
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
	$Stage/Status.text = "Loading game assets"
	$Stage/LoadBar.value = 0.0
	$Stage/LoadBar.show()
	$Stage/Percent.show()
	$Stage/CoverWordmark.show()
	if load_error:
		_show_load_failure()
		return
	_fit()

## Replace the artwork and percentage with room for retry instructions when a load fails.
func _show_load_failure() -> void:
	$Stage/Status.theme_type_variation = &"InstrumentLabel"
	$Stage/Status.text = "Load failed. Tap or press any button to retry."
	$Stage/LoadBar.value = 0.0
	$Stage/LoadBar.hide()
	$Stage/Percent.hide()
	$Stage/CoverWordmark.hide()
	_fit()

## Fit the studio lockup and branded loading panel in the viewport's display safe area.
## The loading status and percentage retain a 12 physical pixel text floor.
func _fit() -> void:
	var safe := OpeningTouchControls.safe_rect(get_viewport())
	var fit := minf(safe.size.y / (STAGE_CENTER.y * 2.0), safe.size.x / (PANEL_WIDTH + 32.0))
	if fit <= 0:
		return
	$Stage.scale = Vector2.ONE * fit
	$Stage.position = safe.get_center() - STAGE_CENTER * fit
	var pixel_scale := fit * get_window().size.x / maxf(1.0, get_viewport_rect().size.x)
	var status_size := maxi(17, ceili(12.0 / pixel_scale))
	var name_label: Label = $Stage/CompanyName
	name_label.add_theme_font_size_override("font_size", maxi(35, ceili(15.0 / pixel_scale)))
	var panel: Panel = $Stage/LoadPanel
	# Give the retry sentence most of the safe width on a small window. Its wrapping can
	# take the wordmark's place while the failed state is visible.
	var safe_width := safe.size.x / fit - 16.0
	var panel_width := minf(safe_width, maxf(PANEL_WIDTH, RETRY_WIDTH_PX / pixel_scale)) if load_error else PANEL_WIDTH
	panel.size.x = panel_width
	panel.position.x = STAGE_CENTER.x - panel_width * 0.5
	var status: Label = $Stage/Status
	status.add_theme_font_size_override("font_size", status_size)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bar: ProgressBar = $Stage/LoadBar
	bar.size = Vector2(TRACK_WIDTH, maxf(5.0, 2.0 / pixel_scale))
	bar.position = Vector2(STAGE_CENTER.x - bar.size.x * 0.5, TRACK_Y)
	var status_top := panel.position.y + 12.0 if load_error else 392.0
	var status_bottom := panel.position.y + panel.size.y - 12.0 if load_error else TRACK_Y - 8.0
	status.size = Vector2(panel_width - 16.0, status_bottom - status_top)
	status.position = Vector2(STAGE_CENTER.x - status.size.x * 0.5, status_top)
	var percent: Label = $Stage/Percent
	percent.add_theme_font_size_override("font_size", status_size)
	percent.size = Vector2(TRACK_WIDTH, 0.0)
	percent.position = Vector2(bar.position.x, bar.position.y + bar.size.y + 5.0)

## Display the same 0–1 fraction as the bar, rounded down until the loader reaches 1.
func _show_percent(fraction: float) -> void:
	$Stage/Percent.text = "%d%%" % floori(fraction * 100.0)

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
			if title:
				$Stage/LoadBar.value = 1.0
				$Stage/Status.text = "Ready"
		elif state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			# Collect a failed request at once. Until load_threaded_get does, Godot answers a new
			# request for the same path with the failed task, so a retry would never read the file again.
			if state == ResourceLoader.THREAD_LOAD_FAILED:
				ResourceLoader.load_threaded_get(title_path)
			load_error = true
		if load_error:
			_show_load_failure()
	if title and (skip_requested or elapsed >= HOLD_UNTIL):
		fade_age += delta
		$Stage.modulate.a = 1.0 if reduced_motion else 1.0 - smoothstep(0.0, FADE_SECONDS, fade_age)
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
