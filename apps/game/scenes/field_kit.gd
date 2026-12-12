extends Node2D
## A field reader docks inside the lid of the illustrated service case. The bay owns the pose
## clock so skipping to a checkpoint or pausing preserves the position of every part.

## Offsets from the centre of the case footprint, in kit pixels. In the raised pose the left
## corner passes behind the engineer's near glove while their other hand steadies the edge.
const CRADLE := Vector2(0, -34)
const IN_HAND := Vector2(-33, -36)
## Scale from the half-size kit atlas to kit pixels. Each 297.5 px cel spans 54 local px, or 45 bay px
## beside the kneeling engineer. The cels' atlas regions come from scripts/export_prop_art.py.
const CASE_SCALE := 0.182


## Size the case parts. The lid scales about its hinge, the bottom edge of its cel.
func _ready() -> void:
	for part: Sprite2D in [$RaisedLid, $TrayAndTools, $CaseAndLatches, $ClosedCase]:
		part.scale = Vector2.ONE * CASE_SCALE
	$RaisedLid.offset.y = -$RaisedLid.texture.get_height() * 0.5


## Lift, opening and carry are normalized pose weights. Carry raises the floor shadow away. The screen powers down before the lid closes.
func pose(lift: float, screen_power: float, opening: float, carry: float = 0.0) -> void:
	$ClosedCase.position.y = lerpf(-17.9, 8.0, carry)
	$ContactShadow.modulate.a = 0.86 * (1.0 - carry)
	$Slate.position = CRADLE.lerp(IN_HAND, lift) + Vector2(0, -3.4 * sin(lift * PI))
	$Slate.rotation = lerpf(0.0, -0.18, lift)
	$Slate.scale = Vector2.ONE * lerpf(0.088, 0.13, lift)
	$Slate/File.modulate.a = screen_power
	$Slate.visible = opening > 0.55
	$RaisedLid.scale.y = CASE_SCALE * maxf(0.01, opening)
	$ClosedCase.visible = opening < 0.45
	$ClosedCase.modulate.a = 1.0 - smoothstep(0.0, 0.45, opening)
	$RaisedLid.visible = opening > 0.0
	$TrayAndTools.visible = opening > 0.0
	$CaseAndLatches.visible = opening > 0.0
