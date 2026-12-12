extends Node2D
## The reader lies at the near corner of the service case within reach of the glove. The bay owns the pose
## clock so skipping to a checkpoint or pausing preserves the position of every part.

## Scale from the half-size kit atlas to kit pixels. Each 297.5 px cel spans 54 local px, or 45 bay px
## beside the kneeling engineer. The cels' atlas regions come from scripts/export_prop_art.py.
const CASE_SCALE := 0.182


## Size the case parts. The lid scales about its hinge, the bottom edge of its cel.
func _ready() -> void:
	for part: Sprite2D in [$RaisedLid, $TrayAndTools, $CaseAndLatches, $ClosedCase]:
		part.scale = Vector2.ONE * CASE_SCALE
	$RaisedLid.offset.y = -$RaisedLid.texture.get_height() * 0.5


## Hide the docked copy during the two-handed pose. Carry raises the floor shadow away. The screen powers down before the lid closes.
func pose(in_hand: bool, screen_power: float, opening: float, carry: float = 0.0) -> void:
	$ClosedCase.position.y = lerpf(-17.9, 8.0, carry)
	$ContactShadow.modulate.a = 0.86 * (1.0 - carry)
	$Slate/File.modulate.a = screen_power
	$Slate.visible = not in_hand and opening > 0.55
	$RaisedLid.scale.y = CASE_SCALE * maxf(0.01, opening)
	$ClosedCase.visible = opening < 0.45
	$ClosedCase.modulate.a = 1.0 - smoothstep(0.0, 0.45, opening)
	$RaisedLid.visible = opening > 0.0
	$TrayAndTools.visible = opening > 0.0
	$CaseAndLatches.visible = opening > 0.0
