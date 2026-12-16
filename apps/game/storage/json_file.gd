extends RefCounted
## Small JSON documents in user data that the game replaces whole: the save slots
## (storage/opening_saves.gd) and the preferences (ui/opening_settings.gd).
##
## Reading never runs code. JSON.parse builds only dictionaries, arrays, strings, numbers,
## booleans and null, unlike ConfigFile and str_to_var, which construct Object(...) and
## Resource(...) values (with their scripts) while they parse. Every read is bounded by a byte cap.
##
## Publishing keeps the last good copy until the new one is in place:
## 1. Write the whole document to PATH.tmp.
## 2. Copy the current PATH to PATH.bak, if PATH holds a readable document.
## 3. Move PATH.tmp over PATH, or copy it there if the move fails.
## 4. Delete PATH.bak.
## Step 3 is why the backup exists. On Windows, Godot 4.7.2 replaces a file by deleting the
## destination and then calling MoveFileW (DirAccessWindows::rename, not MOVEFILE_REPLACE_EXISTING),
## so a failed move or a crash between the two calls leaves no PATH at all. A backup that still
## exists marks an unfinished publish, and read() falls back to it when PATH is missing or damaged.

const BACKUP_SUFFIX := ".bak"
const TEMPORARY_SUFFIX := ".tmp"

## Test hook for step 3. When valid it replaces DirAccess.rename_absolute: it takes
## (from: String, to: String) and returns an Error. The game leaves it empty; tests set it to
## reproduce a platform failure and must clear it afterwards.
static var rename_override := Callable()


## True when path, or the backup of an unfinished publish, exists.
static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + BACKUP_SUFFIX)


## Return the Dictionary stored at path (user:// or absolute), or null when neither path nor its
## backup holds a JSON object of at most max_bytes bytes. Callers still check each field's type.
static func read(path: String, max_bytes: int) -> Variant:
	return read_with_source(path, max_bytes).data


## Read the bounded JSON object and its source path together. A failed read has an empty
## source, so a caller can distinguish backup recovery without guessing from file existence.
static func read_with_source(path: String, max_bytes: int) -> Dictionary:
	var data: Variant = _parse(path, max_bytes)
	if data == null:
		path += BACKUP_SUFFIX
		data = _parse(path, max_bytes)
	return {"data": data, "source": path if data != null else ""}


## Publish data as the document at path. Returns OK once path holds it. On any error the previous
## document stays readable through read(), as path itself or as its backup. A document larger than
## max_bytes is refused, because read() could not load it back.
static func write(path: String, data: Dictionary, max_bytes: int) -> Error:
	var bytes := JSON.stringify(data, "", true, true).to_utf8_buffer()
	if bytes.size() > max_bytes:
		return ERR_INVALID_DATA
	var temporary := path + TEMPORARY_SUFFIX
	var output := FileAccess.open(temporary, FileAccess.WRITE)
	if output == null:
		return FileAccess.get_open_error()
	var stored := output.store_buffer(bytes)
	var error := output.get_error()
	output.close()
	if not stored or error != OK:
		DirAccess.remove_absolute(temporary)
		return error if error != OK else ERR_FILE_CANT_WRITE
	var backup := path + BACKUP_SUFFIX
	# A damaged or missing path is never copied: an existing backup is then the newest good copy.
	if _parse(path, max_bytes) != null:
		error = DirAccess.copy_absolute(path, backup)
		if error != OK:
			DirAccess.remove_absolute(temporary)
			return error
	error = rename_override.call(temporary, path) if rename_override.is_valid() else DirAccess.rename_absolute(temporary, path)
	if error != OK and FileAccess.file_exists(temporary):
		# A scanner holding the new file without delete sharing blocks the move but usually not a read.
		error = DirAccess.copy_absolute(temporary, path)
	if FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	if error == OK and FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return error


## Delete the document, its backup and any leftover temporary file. The backup goes before the
## document, so an interrupted erase leaves the document rather than reviving an older backup.
## Returns OK when nothing remains, including when nothing was there.
static func erase(path: String) -> Error:
	for leftover in [path + TEMPORARY_SUFFIX, path + BACKUP_SUFFIX, path]:
		if FileAccess.file_exists(leftover):
			var error := DirAccess.remove_absolute(leftover)
			if error != OK:
				return error
	return OK


## True for an int or float that is not NaN or infinite. JSON numbers arrive as floats.
static func is_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value))


## Parse one file as a bounded JSON object, or return null when it is missing, too large or not an object.
static func _parse(path: String, max_bytes: int) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var input := FileAccess.open(path, FileAccess.READ)
	if input == null or input.get_length() > max_bytes:
		return null
	var json := JSON.new()
	if json.parse(input.get_as_text()) != OK or not json.data is Dictionary:
		return null
	return json.data
