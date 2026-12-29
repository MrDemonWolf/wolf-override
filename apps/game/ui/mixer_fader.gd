extends MarginContainer
## One labelled native HSlider and percent readout. Its bus name must match the audio bus layout.

signal adjusted(bus: StringName, percent: float)
@export var bus: StringName = &"Master"
@onready var slider: HSlider = %Level


## Bind the bus to its accessible name and give the whole row one keyboard stop.
func _ready() -> void:
	%Name.text = String(bus)
	slider.accessibility_name = String(bus) + " volume"
	slider.value_changed.connect(_on_moved)
	slider.draw.connect(_draw_focus)


## Restore the displayed value without playing a sample or writing a preference.
func configure(percent: float, touch_enabled: bool) -> void:
	slider.set_value_no_signal(percent)
	%Percent.text = "%d%%" % roundi(percent)
	if touch_enabled:
		slider.custom_minimum_size.y = OpeningTouchControls.MENU_ROW_HEIGHT


## Keep numerical feedback available when changing the fader by one keyboard or pad step.
func _on_moved(percent: float) -> void:
	%Percent.text = "%d%%" % roundi(percent)
	adjusted.emit(bus, percent)


## The slider fills the whole row behind the labels, so the focus frame covers the full hit area.
func _draw_focus() -> void:
	if slider.has_focus():
		slider.draw_style_box(get_theme_stylebox("focus", "RailAction"), Rect2(Vector2.ZERO, slider.size))
