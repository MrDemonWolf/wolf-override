extends Node
## One contact sound per footfall, driven by a walk's gait phase in radians. WOLF's paws and the
## engineer's boots share this rule; each instance names its player and two alternating pitches.

## The player for each contact, usually a child of this node.
@export var contact: AudioStreamPlayer
## Pitch scales for even and odd contacts, so a run of steps never repeats one identical sample.
@export var even_pitch := 0.94
@export var odd_pitch := 1.05

var sampled := false
var last_contact := 0


## Each planted foot changes direction at a sine extremum of `phase`, so one contact sounds each
## time the phase passes PI / 2 + k * PI. A held pose (unchanged phase) stays silent, and the
## first call only records where the walk starts.
func track(phase: float) -> void:
	var step := floori((phase + PI * 0.5) / PI)
	if sampled and step != last_contact:
		contact.pitch_scale = even_pitch if posmod(step, 2) == 0 else odd_pitch
		contact.play()
	last_contact = step
	sampled = true
