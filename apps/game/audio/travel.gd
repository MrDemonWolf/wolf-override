extends Node
## Play WOLF’s shared paw contact sound using the visible gait phase in radians.

var sampled := false
var last_contact := 0
@onready var paw: AudioStreamPlayer = $Paw


## Each planted paw changes direction at a sine extremum. A held pose stays silent.
func track(phase: float) -> void:
	var contact := floori((phase + PI * 0.5) / PI)
	if sampled and contact != last_contact:
		paw.pitch_scale = 0.94 if posmod(contact, 2) == 0 else 1.05
		paw.play()
	last_contact = contact
	sampled = true
