extends RefCounted

# Only committed snapshots are load candidates. A leftover .tmp is unconfirmed.
var path: String
var recovered := false
var write_blocked := false


func _init(save_path: String) -> void:
	path = ProjectSettings.globalize_path(save_path)


func _read(source: String) -> Dictionary:
	if not FileAccess.file_exists(source):
		return {}
	var file := FileAccess.open(source, FileAccess.READ)
	if not file:
		write_blocked = true
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	var version: Variant = data.get("version")
	if not (version is float or version is int):
		return {}
	if version > 2:
		# Never overwrite progress from a newer game with an older backup.
		write_blocked = true
		return {}
	if version != 1 and version != 2:
		return {}
	if not data.get("inventory", {}) is Dictionary or not data.get("placedItems", []) is Array:
		return {}
	for item: Variant in data.get("placedItems", []):
		if not item is Dictionary or not item.get("blueprint") is Dictionary:
			return {}
	return data


func load_state() -> Dictionary:
	recovered = false
	var data := _read(path)
	if data.is_empty() and not write_blocked:
		data = _read(path + ".bak")
		recovered = not data.is_empty()
	return data


func save(data: Dictionary) -> Error:
	if write_blocked:
		return ERR_FILE_NO_PERMISSION
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	var payload := JSON.stringify(data)
	var written := file.store_string(payload)
	file.flush()
	var status := file.get_error()
	file.close()
	if not written or status != OK or FileAccess.get_file_as_string(temp) != payload:
		return ERR_FILE_CANT_WRITE

	if FileAccess.file_exists(path):
		var previous := _read(path)
		if write_blocked:
			return ERR_FILE_NO_PERMISSION
		# Leave a known good backup intact after recovery.
		var destination := path + (".damaged" if previous.is_empty() else ".bak")
		status = DirAccess.rename_absolute(path, destination)
		if status != OK:
			return status
	# If interrupted here the previous save is still available as .bak.
	return DirAccess.rename_absolute(temp, path)


func reset() -> Error:
	# Clear fallback files first so an interrupted reset cannot revive old progress.
	for suffix: String in [".tmp", ".damaged", ".bak", ""]:
		if FileAccess.file_exists(path + suffix):
			var status := DirAccess.remove_absolute(path + suffix)
			if status != OK:
				return status
	write_blocked = false
	recovered = false
	return OK
