class_name OpeningTouchControls
extends Node2D
## Native multi-touch targets for the gameplay overlay. A finger owns a movement button
## independently of a second finger on Pause.

signal direction_changed(value: float)
signal pause_requested

## A 56-unit menu row at the 540-unit reference height is 44.6 points on the target phone.
const MENU_ROW_HEIGHT := 56.0

## These drawn Node2D targets use the same theme resource as the menu controls.
@export var console_theme: Theme

## One physical display feeds the shell, overlays and studio card. The test route
## can model a cutout without a mobile display server. Desktop uses the viewport.
static var display_safe_area: Callable = func() -> Rect2i:
	return DisplayServer.get_display_safe_area() if OS.has_feature("mobile") else Rect2i()

## Seconds between safe-area checks on a handheld. Turning the device between its two
## landscape sides keeps the window size, so Viewport.size_changed never fires, yet a
## one-sided camera cutout moves to the opposite edge. Four checks a second refit the
## controls within a glance without a platform call every frame.
const SAFE_AREA_POLL := 0.25
var _safe_area := Rect2i()
var _safe_area_wait := 0.0
var side := 0.0
@onready var left: TouchScreenButton = $Left
@onready var right: TouchScreenButton = $Right
@onready var pause_button: TouchScreenButton = $Pause


func _ready() -> void:
	_safe_area = display_safe_area.call()
	for button: TouchScreenButton in [left, right]:
		button.pressed.connect(_move)
		button.released.connect(_move)
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	get_viewport().size_changed.connect(_fit)
	_fit()


## Refit every safe-area layout when the display's safe area moves without a resize (see
## SAFE_AREA_POLL). Each layout script already refits on Viewport.size_changed, so this overlay
## re-announces that signal instead of reaching into each of them. delta is in seconds.
func _process(delta: float) -> void:
	_safe_area_wait -= delta
	if _safe_area_wait > 0.0:
		return
	_safe_area_wait = SAFE_AREA_POLL
	var area: Rect2i = display_safe_area.call()
	if area != _safe_area:
		_safe_area = area
		get_viewport().size_changed.emit()


## Keep Pause available between actions. Hiding the overlay releases its owned touch indices.
func present(walking: bool) -> void:
	left.visible = walking
	right.visible = walking
	show()
	_fit()


## Preserve the artist's stage while reserving reachable controls inside mobile system insets.
## DisplayServer supplies physical screen pixels; bring them back into viewport canvas units.
static func safe_rect(viewport: Viewport) -> Rect2:
	var visible_area := viewport.get_visible_rect()
	var screen_safe: Rect2 = Rect2(display_safe_area.call())
	if screen_safe.has_area():
		var safe := visible_area.intersection(viewport.get_screen_transform().affine_inverse() * screen_safe)
		if safe.has_area():
			return safe
	return visible_area


## A marker and its real native touch target share one rectangle in the parent's coordinates.
static func fit_target(button: TouchScreenButton, center: Vector2, extent: Vector2) -> void:
	if button.shape == null:
		button.shape = RectangleShape2D.new()
	(button.shape as RectangleShape2D).size = extent
	button.position = center


## Hold the same relative thumb size at logical and native Retina resolutions.
## A 430-point phone screen gives a roughly 54-point target before safe-area insets.
static func target_side(viewport: Viewport, safe: Rect2) -> float:
	var units := viewport.get_visible_rect().size.x / maxi(1, viewport.get_window().size.x)
	return maxf(46.0 * units, minf(safe.size.x, safe.size.y) * 0.125)


## Place the thumb pair at lower left and Pause away from the moving characters.
func _fit() -> void:
	var safe := safe_rect(get_viewport())
	side = target_side(get_viewport(), safe)
	var inset := side * 0.72
	var left_center := Vector2(safe.position.x + inset, safe.end.y - inset)
	fit_target(left, left_center, Vector2.ONE * side)
	fit_target(right, left_center + Vector2(side * 1.17, 0), Vector2.ONE * side)
	fit_target(pause_button, Vector2(safe.end.x - inset, safe.position.y + inset), Vector2.ONE * side)
	queue_redraw()


## Emit only the touch thumb contribution. Keyboard and controller movement stay independent.
func _move() -> void:
	direction_changed.emit(float(right.is_pressed()) - float(left.is_pressed()))
	queue_redraw()


## Draw each visible target as a translucent console disc with its symbol. Colours come from
## the Console palette; the alphas let the room show through a resting control.
func _draw() -> void:
	var paper := console_theme.get_color("paper", "Console")
	var signal_color := console_theme.get_color("signal", "Console")
	var resting_fill := Color(console_theme.get_color("recess", "Console"), 0.79)
	var resting_rim := Color(console_theme.get_color("grip_off", "Console"), 0.81)
	var pressed_fill := console_theme.get_color("active", "Console")
	for button: TouchScreenButton in [left, right, pause_button]:
		if not button.visible:
			continue
		var active := button.is_pressed()
		draw_circle(button.position, side * 0.46, pressed_fill if active else resting_fill, true, -1.0, true)
		draw_circle(button.position, side * 0.46, signal_color if active else resting_rim, false, side * 0.022, true)
		var center := button.position
		if button == pause_button:
			for dx: float in [-0.12, 0.04]:
				draw_rect(Rect2(center + Vector2(dx, -0.16) * side, Vector2(0.08, 0.32) * side), paper)
		else:
			var sign_x := -1.0 if button == left else 1.0
			var tip := center + Vector2(sign_x * 0.12, 0) * side
			var back := center - Vector2(sign_x * 0.10, 0) * side
			draw_polyline(PackedVector2Array([back - Vector2(0, side * 0.16), tip, back + Vector2(0, side * 0.16)]), paper, side * 0.055, true)
