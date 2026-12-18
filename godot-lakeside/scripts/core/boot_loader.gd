extends Node

const UPDATE_PCK_PATH := "user://update.pck"
const UPDATE_META_PATH := "user://update_meta.json"
const MAIN_SCENE_PATH := "res://scenes/main.tscn"


func _ready() -> void:
	# Only mount downloaded hot-update packs in exported builds so local editor dev is never shadowed
	if not OS.has_feature("editor") and FileAccess.file_exists(UPDATE_PCK_PATH):
		var meta_ok := true
		if FileAccess.file_exists(UPDATE_META_PATH):
			var f := FileAccess.open(UPDATE_META_PATH, FileAccess.READ)
			if f:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				f.close()
				if parsed is Dictionary:
					var meta: Dictionary = parsed
					var cur_ver := Engine.get_version_info()
					var cur_engine := "%d.%d" % [int(cur_ver.get("major", 4)), int(cur_ver.get("minor", 8))]
					var pack_engine := str(meta.get("engine", cur_engine))
					if pack_engine != cur_engine:
						meta_ok = false
					var expected_sha := str(meta.get("pckSha256", "")).strip_edges().to_lower()
					if meta_ok and not expected_sha.is_empty():
						var actual_sha := FileAccess.get_sha256(UPDATE_PCK_PATH).to_lower()
						if actual_sha != expected_sha:
							meta_ok = false
				else:
					meta_ok = false
		if meta_ok:
			var loaded := ProjectSettings.load_resource_pack(UPDATE_PCK_PATH, true)
			if not loaded:
				# Corrupted or incompatible patch -> clean up so the built-in pack always boots safely
				DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_PCK_PATH))
				if FileAccess.file_exists(UPDATE_META_PATH):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_META_PATH))
		else:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_PCK_PATH))
			if FileAccess.file_exists(UPDATE_META_PATH):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_META_PATH))

	get_tree().call_deferred("change_scene_to_file", MAIN_SCENE_PATH)
