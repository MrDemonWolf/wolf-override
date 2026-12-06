extends Control
## Cold launch reveals the company mark and loads the title and both rooms.
## The progress bar reports Godot's resource load. Elapsed time drives only the ident.

const TITLE_PATH := "res://scenes/main.tscn"
const Preferences := preload("res://ui/opening_settings.gd")
## Seconds on the studio card allow the sonic signature to resolve after a fast load.
const HOLD_UNTIL := 2.15
const FADE_SECONDS := 0.24
var elapsed := 0.0
var fade_age := 0.0
var skip_requested := false
var reduced_motion := false
var title: PackedScene
var load_error := false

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

## Thread-load the complete opening before offering Begin, including the adjacent workshop.
func _start_load() -> void:
	load_error = ResourceLoader.load_threaded_request(TITLE_PATH, "PackedScene") != OK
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
		var state := ResourceLoader.load_threaded_get_status(TITLE_PATH, progress)
		if not progress.is_empty():
			$Stage/LoadBar.value = maxf($Stage/LoadBar.value, float(progress[0]))
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			title = ResourceLoader.load_threaded_get(TITLE_PATH) as PackedScene
			load_error = title == null
			$Stage/LoadBar.value = 1.0
			$Stage/Status.text = "Ready"
		elif state == ResourceLoader.THREAD_LOAD_FAILED:
			# The failed request stays registered until it is collected. Leaving it
			# there makes "Press to retry" fail and leaks the task if the player quits.
			ResourceLoader.load_threaded_get(TITLE_PATH)
			load_error = true
		elif state != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			load_error = true
	if load_error:
		$Stage/Status.text = "Load failed. Press to retry."
	elif title and (skip_requested or elapsed >= HOLD_UNTIL):
		fade_age += delta
		$Stage.modulate.a = 1.0 - smoothstep(0.0, FADE_SECONDS, fade_age)
		if fade_age >= FADE_SECONDS:
			set_process(false)
			get_tree().change_scene_to_packed(title)

## An early quit can arrive while the loader still owns resources. Join it before engine shutdown.
## A failed load has to be collected too, or the task is still registered at shutdown.
func _exit_tree() -> void:
	$Signature.stop()
	if title:
		return
	if ResourceLoader.load_threaded_get_status(TITLE_PATH) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(TITLE_PATH)
