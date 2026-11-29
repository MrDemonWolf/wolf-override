extends Control
## Cold launch restores the original studio mascot and loads the title and both rooms.
## The progress bar reports Godot's resource load. Elapsed time drives only the ident.

const TITLE_PATH := "res://scenes/main.tscn"
const Preferences := preload("res://ui/opening_settings.gd")
## Original smirk/grin timing, with the company credit held through the sonic signature.
const GRIN_AT := 0.45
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
	_start_load()
	$Signature.play()

## Thread-load the complete opening before offering Begin, including the adjacent workshop.
func _start_load() -> void:
	load_error = ResourceLoader.load_threaded_request(TITLE_PATH, "PackedScene") != OK
	$Stage/Status.text = "Loading"
	$Stage/LoadBar.value = 0.0

## Fit the original mascot as one assembly. The separate credit, status and progress
## bar retain readable physical sizes even when the entire stage fits in a 320×180 window.
func _fit() -> void:
	var fit := minf(size.y / 540.0, size.x / 430.0)
	$Stage.scale = Vector2.ONE * fit
	$Stage.position = (size - Vector2(960, 540) * fit) * 0.5
	var pixel_scale := maxf(0.05, fit * get_window().size.x / maxf(1.0, get_viewport_rect().size.x))
	var compact := pixel_scale < 0.68
	$Stage/CompanyName.add_theme_font_size_override("font_size", maxi(26, ceili(14.0 / pixel_scale)))
	$Stage/Status.add_theme_font_size_override("font_size", maxi(16, ceili(12.0 / pixel_scale)))
	$Stage/CompanyName.position.y = 387.0 if compact else 398.0
	$Stage/Status.position.y = 441.0 if compact else 450.0
	var label_width := minf(820.0, size.x / maxf(0.05, fit) - 20.0)
	$Stage/Status.size.x = label_width
	$Stage/Status.position.x = (960.0 - label_width) * 0.5
	var bar: ProgressBar = $Stage/LoadBar
	bar.size = Vector2(maxf(182.0, 88.0 / pixel_scale), maxf(5.0, 3.0 / pixel_scale))
	bar.position = Vector2((960.0 - bar.size.x) * 0.5, 503.0 if compact else 484.0)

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
	$Stage/Mascot/GrinMouth.visible = elapsed >= GRIN_AT
	var hop := clampf((elapsed - GRIN_AT) / 0.28, 0.0, 1.0)
	$Stage/Mascot.position.y = 86.0 if reduced_motion else 86.0 - sin(PI * hop) * 6.0
	$Stage/CompanyName.modulate.a = smoothstep(0.35, 0.84, elapsed)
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
func _exit_tree() -> void:
	$Signature.stop()
	if not title and not load_error:
		var state := ResourceLoader.load_threaded_get_status(TITLE_PATH)
		if state in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(TITLE_PATH)
