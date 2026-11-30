extends Node
## WOLF's shared foot and cable sounds for the two opening rooms.
## The room owns the moving parts; this node only listens to their stage coordinates.

# The steel deck rub reaches full level near WOLF's 105 world px/s workshop walk.
const WALK_SPEED := 105.0
# Fade over roughly 120 ms when the tip stops, including the pause in the doorway.
const FRICTION_FADE := 8.0

var sampled := false
var last_tip_x := 0.0
var last_contact := 0
var friction := 0.0
@onready var drag: AudioStreamPlayer = $CableDrag
@onready var paw: AudioStreamPlayer = $Paw


## Sample the supply tip in world px and the painted gait phase in radians once per physics
## step. The sweep of each planted paw reverses at a sine extremum, including on the return leg.
func track(tip_x: float, on_floor: bool, phase: float, seconds: float) -> void:
	var contact := floori((phase + PI * 0.5) / PI)
	if sampled:
		if contact != last_contact:
			paw.pitch_scale = 0.94 if posmod(contact, 2) == 0 else 1.05
			paw.play()
		var speed := absf(tip_x - last_tip_x) / seconds
		var amount := smoothstep(3.0, WALK_SPEED, speed) if on_floor else 0.0
		friction = move_toward(friction, amount, FRICTION_FADE * seconds)
		if friction > 0.0:
			drag.volume_linear = friction * 0.72
			drag.pitch_scale = lerpf(0.78, 1.08, friction)
			if not drag.playing:
				drag.play()
		elif drag.playing:
			drag.stop()
	last_tip_x = tip_x
	last_contact = contact
	sampled = true
