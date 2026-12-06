extends RefCounted
## The three opening checkpoints live in separate versioned files. Prototype saves and
## display preferences have their own paths and formats.

const SLOT_COUNT := 3
const VERSION := 1
## A checkpoint holds at most four scalars. Bound reads before parsing damaged files.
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
static func read_slot(slot: int) -> Dictionary:
	assert(slot >= 1 and slot <= SLOT_COUNT)
	var path := _path(slot)
	_recover_parked(path)
	if not FileAccess.file_exists(path):
		return {}
	var input := FileAccess.open(path, FileAccess.READ)
	var unreadable := {"checkpoint": UNREADABLE}
	if input == null or input.get_length() > MAX_BYTES:
		return unreadable
	var json := JSON.new()
	if json.parse(input.get_as_text()) != OK or not json.data is Dictionary:
		return unreadable
	var data: Dictionary = json.data
	if data.get("version") != VERSION or data.get("checkpoint") not in [BAY, ARRIVAL, CONTROL]:
		return unreadable
	if data.checkpoint == CONTROL or (data.checkpoint == ARRIVAL and data.has("engineer_x")):
		var x: Variant = data.get("engineer_x")
		var facing: Variant = data.get("facing")
		if typeof(x) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(x)):
			return unreadable
		if typeof(facing) not in [TYPE_INT, TYPE_FLOAT] or absf(float(facing)) != 1.0:
			return unreadable
		return {"checkpoint": data.checkpoint, "engineer_x": float(x), "facing": float(data.facing)}
	return {"checkpoint": data.checkpoint}


## Publish a whole checkpoint. A failed write leaves the previous slot available.
static func write_slot(slot: int, checkpoint: Dictionary) -> Error:
	assert(slot >= 1 and slot <= SLOT_COUNT)
	var path := _path(slot)
	var temporary := path + ".%d.tmp" % OS.get_process_id()
	var payload := checkpoint.duplicate()
	payload["version"] = VERSION
	var output := FileAccess.open(temporary, FileAccess.WRITE)
	if output == null:
		return FileAccess.get_open_error()
	var success := output.store_string(JSON.stringify(payload, "", true, true))
	output.flush()
	var error := output.get_error()
	output.close()
	if not success or error != OK:
		DirAccess.remove_absolute(temporary)
		return error if error != OK else ERR_FILE_CANT_WRITE
	return _publish(temporary, path)


## Put a finished temp file in the slot. Unix rename replaces the old file in one step,
## so a failure leaves that checkpoint in place. Godot 4.7.2 on Windows deletes the
## destination before MoveFileW, so a failed move would drop the previous checkpoint.
static func _publish(temporary: String, path: String) -> Error:
	if OS.has_feature("windows"):
		return _publish_keeping_previous(temporary, path)
	var error := DirAccess.rename_absolute(temporary, path)
	if error != OK:
		DirAccess.remove_absolute(temporary)
	return error


## Park the live slot, then move the temp into its place. The parked file is the
## checkpoint a crash or a failed move can put back. Its suffix is part of the save contract.
static func _publish_keeping_previous(temporary: String, path: String) -> Error:
	var backup := _backup_path(path)
	DirAccess.remove_absolute(backup)
	if FileAccess.file_exists(path):
		var parked := DirAccess.rename_absolute(path, backup)
		if parked != OK:
			DirAccess.remove_absolute(temporary)
			return parked
	var published := DirAccess.rename_absolute(temporary, path)
	if published != OK:
		if FileAccess.file_exists(backup) and not FileAccess.file_exists(path):
			DirAccess.rename_absolute(backup, path)
		DirAccess.remove_absolute(temporary)
		return published
	DirAccess.remove_absolute(backup)
	return OK


## A publish that stopped after parking left the slot path empty and the backup occupied.
static func _recover_parked(path: String) -> void:
	var backup := _backup_path(path)
	if FileAccess.file_exists(path) or not FileAccess.file_exists(backup):
		return
	DirAccess.rename_absolute(backup, path)


static func _backup_path(path: String) -> String:
	return path + ".bak"


## Delete only the confirmed slot. Retrying after a successful deletion is harmless.
## The parked copy has to go too, or the next read would bring the deleted game back.
static func erase(slot: int) -> Error:
	assert(slot >= 1 and slot <= SLOT_COUNT)
	var path := _path(slot)
	var error := DirAccess.remove_absolute(path) if FileAccess.file_exists(path) else OK
	var backup := _backup_path(path)
	if FileAccess.file_exists(backup):
		var backup_error := DirAccess.remove_absolute(backup)
		if error == OK:
			error = backup_error
	return error


static func _path(slot: int) -> String:
	return ProjectSettings.globalize_path("user://opening_slot_%d.json" % slot)
