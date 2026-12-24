extends CanvasLayer
## Screen-space input and captions for the isolated repair. Emits intent; the repair
## owns movement, interaction, pause state and leaving the scene.

signal direction_changed(value: float)
signal action_requested
signal pause_requested
signal resume_requested
signal restart_requested
signal exit_requested

## Hand size and inset relative to the native movement targets, matching the larger
## action disc in the repair study and keeping the rim inside the display safe area.
const ACTION_SCALE := 1.15
const ACTION_INSET := 0.72
## Compact pause panel in the project's 960 × 540 reference canvas units.
const MENU_WIDTH := 282.0

var _walking := false
var _actionable := false
var _hint := false
var _large_captions := false
var _paused := false
var _finished := false
var _action_side := 0.0
var _action_shape := CircleShape2D.new()

@onready var _touch: OpeningTouchControls = %TouchControls
@onready var _action: TouchScreenButton = $Action
@onready var _prompt: RoomPrompt = $RoomPrompt
@onready var _shade: ColorRect = $Shade
@onready var _menu: PanelContainer = $Menu
@onready var _commands: BoxContainer = %Commands
@onready var _resume: Button = %Resume
@onready var _restart: Button = %Restart
@onready var _exit: Button = %Exit


func _ready() -> void:
	_touch.direction_changed.connect(direction_changed.emit)
	_touch.pause_requested.connect(pause_requested.emit)
	_action.shape = _action_shape
	_action.pressed.connect(action_requested.emit)
	_action.draw.connect(_draw_action)
	_resume.pressed.connect(resume_requested.emit)
	_restart.pressed.connect(restart_requested.emit)
	_exit.pressed.connect(exit_requested.emit)
	_prompt.enable_touch(true)
	_shade.color = Color(_menu.get_theme_color("ink", "Console"), 0.46)
	get_viewport().size_changed.connect(_fit)
	_update_controls()
	_fit()


## Enable movement targets and the in-reach action disc while leaving Pause available.
func present(walking: bool, actionable: bool) -> void:
	if _walking == walking and _actionable == actionable:
		return
	_walking = walking
	_actionable = actionable
	_update_controls()


## Show Nate's optional caption at the requested shared text size.
func set_hint(visible_hint: bool, large: bool) -> void:
	_hint = visible_hint
	_large_captions = large
	_update_hint()


## Put focus on Resume or Replay once when the menu opens. Leave the viewport live.
func show_menu(paused: bool, finished: bool) -> void:
	if _paused == paused and _finished == finished:
		return
	_paused = paused
	_finished = finished
	_shade.visible = paused
	_menu.visible = paused or finished
	%Heading.visible = paused
	_resume.visible = paused
	%Research.visible = finished
	_commands.vertical = paused
	_restart.text = "Replay" if finished else "Restart"
	_restart.theme_type_variation = &"PrimaryAction" if finished else &"Button"
	# The centered footer sits between Replay and Exit on the finished menu.
	for button: Button in [_restart, _exit]:
		button.focus_neighbor_bottom = button.get_path_to(%Research) if finished else NodePath()
	_menu.reset_size()
	_update_controls()
	_fit()
	if _menu.visible:
		var first := _resume if paused else _restart
		first.grab_focus()


## Drop the touch contribution when a menu or animation takes away the direction pair.
func _update_controls() -> void:
	var running := not (_paused or _finished)
	var walking := _walking and running
	if not walking:
		direction_changed.emit(0.0)
	if running:
		_touch.present(walking)
	else:
		_touch.hide()
	_action.visible = _actionable and running
	_update_hint()


## Suppress the caption while any menu is visible without forgetting its requested state.
func _update_hint() -> void:
	var speech := "Maybe he needs some space." if _hint and not (_paused or _finished) else ""
	_prompt.present(speech, RoomPrompt.caption_pixels(_large_captions), "NATE")


## Place the native touch disc and menu in canvas units inside the platform insets.
func _fit() -> void:
	var safe := OpeningTouchControls.safe_rect(get_viewport())
	var side := OpeningTouchControls.target_side(get_viewport(), safe)
	_action_side = side * ACTION_SCALE
	_action.position = safe.end - Vector2.ONE * side * ACTION_INSET
	_action_shape.radius = _action_side * 0.5
	_action.queue_redraw()
	if _menu.visible:
		for button: BaseButton in [_resume, _restart, _exit, %Research]:
			button.custom_minimum_size.y = maxf(OpeningTouchControls.MENU_ROW_HEIGHT, side)
		var inset := safe.grow(-side * 0.35)
		_menu.size = Vector2(minf(MENU_WIDTH, inset.size.x), _menu.get_combined_minimum_size().y)
		_menu.position = inset.get_center() - _menu.size * 0.5 if _paused else inset.end - _menu.size


## Draw the warm glove and paired amber rim from the Console palette. Hand coordinates
## are fractions of the disc diameter, with the thumb separating it from a stop icon.
func _draw_action() -> void:
	var amber := _menu.get_theme_color("amber", "Console")
	var ink := _menu.get_theme_color("ink", "Console")
	var paper := _menu.get_theme_color("paper", "Console").lerp(amber, 0.3)
	var side := _action_side
	_action.draw_circle(Vector2.ZERO, side * 0.46, Color(ink, 0.92), true, -1.0, true)
	_action.draw_circle(Vector2.ZERO, side * 0.46, Color(amber, 0.17), false, side * 0.11, true)
	_action.draw_circle(Vector2.ZERO, side * 0.46, amber, false, side * 0.039, true)

	var palm := PackedVector2Array([
		Vector2(-0.21, -0.09), Vector2(-0.16, -0.12), Vector2(-0.10, -0.05),
		Vector2(-0.04, -0.12), Vector2(0.11, -0.08), Vector2(0.19, -0.01),
		Vector2(0.14, 0.11), Vector2(0.08, 0.17), Vector2(-0.09, 0.12),
		Vector2(-0.13, 0.02),
	])
	_action.draw_colored_polygon(Transform2D(0.0, Vector2(side, side), 0.0, Vector2.ZERO) * palm, paper)
	for finger: Vector4 in [
		Vector4(-0.055, -0.060, -0.028, -0.253),
		Vector4(0.010, -0.062, 0.080, -0.272),
		Vector4(0.072, -0.033, 0.175, -0.225),
		Vector4(0.128, 0.008, 0.249, -0.146),
	]:
		var base := Vector2(finger.x, finger.y) * side
		var tip := Vector2(finger.z, finger.w) * side
		_action.draw_line(base, tip, paper, side * 0.050, true)
		_action.draw_circle(tip, side * 0.025, paper, true, -1.0, true)
	_action.draw_polyline(PackedVector2Array([
		Vector2(-0.094, -0.049) * side,
		Vector2(-0.044, -0.024) * side,
		Vector2(-0.025, 0.031) * side,
		Vector2(-0.048, 0.080) * side,
	]), ink, side * 0.012, true)
	_action.draw_line(Vector2(-0.105, 0.165) * side, Vector2(0.048, 0.221) * side, paper, side * 0.072, true)
