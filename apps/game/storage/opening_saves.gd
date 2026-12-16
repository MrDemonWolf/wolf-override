extends RefCounted
## The three opening checkpoints live in separate versioned files. Prototype saves and
## display preferences have their own paths and formats.

const JsonFile := preload("res://storage/json_file.gd")
const SLOT_COUNT := 3
const VERSION := 1
## A checkpoint holds at most five scalars. Bound reads before parsing damaged files.
const MAX_BYTES := 4096
const BAY := "bay"
const ARRIVAL := "arrival"
const CONTROL := "control"
const UNREADABLE := "unreadable"
const LABELS := {BAY: "Charging bay", ARRIVAL: "Workshop doorway", CONTROL: "Workshop",
	UNREADABLE: "Unreadable save", "": "Empty"}


## Progress through the two checkpoint transitions in the playable opening.
## Derive it from the saved checkpoint so older slots display the same progress.
static func progress_label(state: Dictionary) -> String:
	var checkpoint: String = state.get("checkpoint", "")
	var percent := {BAY: 0, ARRIVAL: 50, CONTROL: 100}
	if checkpoint in percent:
		return "%s · %d%%" % [LABELS[checkpoint], percent[checkpoint]]
	return LABELS[checkpoint]


## Read a numbered slot. An empty dictionary means it is available for a new game.
## A damaged or newer file stays occupied until the player explicitly deletes it.
## A save whose last publish was interrupted reads from its backup (see storage/json_file.gd).
static func read_slot(slot: int) -> Dictionary:
	return read_slot_info(slot).state


## Read a slot and its provenance. modified is the Unix time in seconds of the file that
## supplied the checkpoint. recovered is true only for a readable backup.
static func read_slot_info(slot: int) -> Dictionary:
	assert(slot >= 1 and slot <= SLOT_COUNT)
	var path := _path(slot)
	var stored := JsonFile.read_with_source(path, MAX_BYTES)
	var state: Dictionary
	if stored.data == null and not JsonFile.exists(path):
		state = {}
	else:
		state = _checkpoint(stored.data)
	var source: String = stored.source
	var readable: bool = not state.is_empty() and state.checkpoint != UNREADABLE
	return {"state": state, "modified": FileAccess.get_modified_time(source) if readable else 0,
		"recovered": readable and source != path}


## Validate the selected document without falling back for newer or incompatible schemas.
static func _checkpoint(stored: Variant) -> Dictionary:
	var unreadable := {"checkpoint": UNREADABLE}
	if stored == null:
		return unreadable
	var data: Dictionary = stored
	if data.get("version") != VERSION or data.get("checkpoint") not in [BAY, ARRIVAL, CONTROL]:
		return unreadable
	if data.checkpoint == CONTROL or (data.checkpoint == ARRIVAL and data.has("engineer_x")):
		var x: Variant = data.get("engineer_x")
		var facing: Variant = data.get("facing")
		if not JsonFile.is_number(x) or not JsonFile.is_number(facing) or absf(float(facing)) != 1.0:
			return unreadable
		var state := {"checkpoint": data.checkpoint, "engineer_x": float(x), "facing": float(data.facing)}
		# Old saves omit this optional flag. Only an explicit true records a completed call.
		var completed: Variant = data.get("radio_call_completed")
		if data.checkpoint == CONTROL and completed is bool and completed:
			state["radio_call_completed"] = true
		return state
	return {"checkpoint": data.checkpoint}


## Publish a whole checkpoint. On any error, including a failed replace on Windows, the
## previous checkpoint stays readable until a later write succeeds.
static func write_slot(slot: int, checkpoint: Dictionary) -> Error:
	assert(slot >= 1 and slot <= SLOT_COUNT)
	var payload := checkpoint.duplicate()
	payload["version"] = VERSION
	return JsonFile.write(_path(slot), payload, MAX_BYTES)


## Delete only the confirmed slot, with any backup left by an unfinished write, so the slot
## cannot come back from it. Retrying after a successful deletion is harmless.
static func erase(slot: int) -> Error:
	assert(slot >= 1 and slot <= SLOT_COUNT)
	return JsonFile.erase(_path(slot))


## Absolute path of a slot's file in the user-data folder.
static func _path(slot: int) -> String:
	return ProjectSettings.globalize_path("user://opening_slot_%d.json" % slot)
