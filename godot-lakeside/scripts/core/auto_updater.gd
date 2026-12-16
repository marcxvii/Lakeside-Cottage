class_name AutoUpdater
extends Node

signal update_check_finished(has_update: bool, remote_info: Dictionary, error_msg: String)
signal download_progress(received_bytes: int, total_bytes: int)
signal update_ready(remote_info: Dictionary)
signal update_failed(reason: String)

const REPO_SLUG := "marcxvii/Lakeside-Cottage"
const RELEASE_BASE := "https://github.com/%s/releases/download/latest" % REPO_SLUG
const UPDATE_PCK_PATH := "user://update.pck"
const UPDATE_TMP_PATH := "user://update.pck.tmp"
const UPDATE_META_PATH := "user://update_meta.json"
const LOCAL_VERSION_PATH := "res://version.json"
const WEBSITE_URL := "https://lakeside-cottage-bk9.pages.dev"

# Domestic-accelerated mirrors tried first, falling back to GitHub Releases direct
const MIRROR_PREFIXES: Array[String] = [
	"https://gh-proxy.com/",
	"https://ghfast.top/",
	"",
]

var local_info: Dictionary = {}
var remote_info: Dictionary = {}
var is_checking: bool = false
var is_downloading: bool = false
var update_downloaded: bool = false

var _http: HTTPRequest
var _mode: String = "" # "check" | "download"
var _mirror_idx: int = 0


func _ready() -> void:
	name = "AutoUpdater"
	_load_local_info()
	_http = HTTPRequest.new()
	_http.timeout = 22.0
	_http.use_threads = true
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)


func _process(_delta: float) -> void:
	if is_downloading and _http:
		var rec := _http.get_downloaded_bytes()
		var tot := _http.get_body_size()
		download_progress.emit(rec, tot)


func _load_local_info() -> void:
	local_info = {
		"version": "0.3.0",
		"buildNumber": 0,
		"commit": "local",
		"engine": "4.8",
	}
	if FileAccess.file_exists(LOCAL_VERSION_PATH):
		var f := FileAccess.open(LOCAL_VERSION_PATH, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				for k in parsed:
					local_info[k] = parsed[k]

	# If a hot-update pack is active, reflect its version metadata
	if not OS.has_feature("editor") and FileAccess.file_exists(UPDATE_PCK_PATH) and FileAccess.file_exists(UPDATE_META_PATH):
		var mf := FileAccess.open(UPDATE_META_PATH, FileAccess.READ)
		if mf:
			var mp: Variant = JSON.parse_string(mf.get_as_text())
			mf.close()
			if mp is Dictionary:
				for k in mp:
					local_info[k] = mp[k]


func get_version_label() -> String:
	var ver := str(local_info.get("version", "0.3.0"))
	var sha := str(local_info.get("commit", "local"))
	if sha.is_empty() or sha == "local":
		return "v%s" % ver
	return "v%s (%s)" % [ver, sha.substr(0, mini(7, sha.length()))]


func check_for_updates() -> void:
	if is_checking or is_downloading:
		return
	is_checking = true
	_mode = "check"
	_mirror_idx = 0
	_request_version_manifest()


func start_download_update() -> void:
	if is_downloading or remote_info.is_empty():
		return
	var cur_ver := Engine.get_version_info()
	var cur_engine := "%d.%d" % [int(cur_ver.get("major", 4)), int(cur_ver.get("minor", 8))]
	var remote_engine := str(remote_info.get("engine", cur_engine))
	if remote_engine != cur_engine:
		update_failed.emit("新版本升级了引擎大版本（Godot %s），请前往官网重新下载完整包。" % remote_engine)
		return

	is_downloading = true
	_mode = "download"
	_mirror_idx = 0
	_request_pck_download()


func apply_and_restart() -> void:
	if OS.has_feature("editor"):
		update_failed.emit("当前在 Godot 编辑器中运行，更新包已保存，导出版本将自动重启生效。")
		return
	OS.set_restart_on_exit(true)
	get_tree().quit()


func open_download_website() -> void:
	OS.shell_open(WEBSITE_URL)


func _build_url(filename: String, mirror_index: int) -> String:
	var prefix: String = MIRROR_PREFIXES[clampi(mirror_index, 0, MIRROR_PREFIXES.size() - 1)]
	return "%s%s/%s" % [prefix, RELEASE_BASE, filename]


func _request_version_manifest() -> void:
	_http.download_file = ""
	var url := _build_url("version.json", _mirror_idx)
	var err := _http.request(url, ["User-Agent: LakesideCottage-Updater/1.0"])
	if err != OK:
		_try_next_mirror_or_fail("无法发起更新检查请求")


func _request_pck_download() -> void:
	var pck_name := str(remote_info.get("pckFile", "LakesideCottage.pck"))
	_http.download_file = UPDATE_TMP_PATH
	var url := _build_url(pck_name, _mirror_idx)
	var err := _http.request(url, ["User-Agent: LakesideCottage-Updater/1.0"])
	if err != OK:
		_try_next_mirror_or_fail("无法发起更新包下载请求")


func _try_next_mirror_or_fail(reason: String) -> void:
	_mirror_idx += 1
	if _mirror_idx < MIRROR_PREFIXES.size():
		if _mode == "check":
			_request_version_manifest()
		elif _mode == "download":
			_request_pck_download()
		return

	if _mode == "check":
		is_checking = false
		_mode = ""
		update_check_finished.emit(false, {}, reason)
	elif _mode == "download":
		is_downloading = false
		_mode = ""
		_http.download_file = ""
		if FileAccess.file_exists(UPDATE_TMP_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_TMP_PATH))
		update_failed.emit(reason)


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_try_next_mirror_or_fail("网络节点不可用（HTTP %d）" % response_code)
		return

	if _mode == "check":
		var text := body.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(text)
		if not (parsed is Dictionary) or not (parsed as Dictionary).has("version"):
			_try_next_mirror_or_fail("版本清单解析失败")
			return
		is_checking = false
		_mode = ""
		remote_info = parsed
		var has_new := _is_remote_newer(remote_info)
		update_check_finished.emit(has_new, remote_info, "")
		return

	if _mode == "download":
		is_downloading = false
		_mode = ""
		_http.download_file = ""
		if not FileAccess.file_exists(UPDATE_TMP_PATH):
			update_failed.emit("下载完成但未找到临时更新包")
			return
		var tmp_file := FileAccess.open(UPDATE_TMP_PATH, FileAccess.READ)
		var size := tmp_file.get_length() if tmp_file else 0
		if tmp_file:
			tmp_file.close()
		if size < 4096:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_TMP_PATH))
			_try_next_mirror_or_fail("下载的更新包不完整，正在切换线路重试")
			return

		var abs_tmp := ProjectSettings.globalize_path(UPDATE_TMP_PATH)
		var abs_dst := ProjectSettings.globalize_path(UPDATE_PCK_PATH)
		if FileAccess.file_exists(UPDATE_PCK_PATH):
			DirAccess.remove_absolute(abs_dst)
		var rename_err := DirAccess.rename_absolute(abs_tmp, abs_dst)
		if rename_err != OK:
			update_failed.emit("写入更新包失败（错误码 %d）" % rename_err)
			return

		var mf := FileAccess.open(UPDATE_META_PATH, FileAccess.WRITE)
		if mf:
			mf.store_string(JSON.stringify(remote_info, "\t"))
			mf.close()

		update_downloaded = true
		update_ready.emit(remote_info)


func _is_remote_newer(rem: Dictionary) -> bool:
	var local_build := int(local_info.get("buildNumber", 0))
	var remote_build := int(rem.get("buildNumber", 0))
	if remote_build > local_build:
		return true
	var local_commit := str(local_info.get("commit", ""))
	var remote_commit := str(rem.get("commit", ""))
	if not remote_commit.is_empty() and remote_commit != "local" and local_commit != "local" and remote_commit != local_commit and remote_build >= local_build:
		return true
	return false
