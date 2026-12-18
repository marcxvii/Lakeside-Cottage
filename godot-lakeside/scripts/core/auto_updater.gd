class_name AutoUpdater
extends Node

signal update_check_finished(has_update: bool, remote_info: Dictionary, error_msg: String)
signal download_progress(received_bytes: int, total_bytes: int)
signal route_switched(route_name: String, reason: String)
signal update_ready(remote_info: Dictionary)
signal update_failed(reason: String)

const REPO_SLUG := "marcxvii/Lakeside-Cottage"
const RELEASE_BASE := "https://github.com/%s/releases/download/latest" % REPO_SLUG
const UPDATE_PCK_PATH := "user://update.pck"
const UPDATE_TMP_PATH := "user://update.pck.tmp"
const UPDATE_META_PATH := "user://update_meta.json"
const LOCAL_VERSION_PATH := "res://version.json"
const WEBSITE_URL := "https://lakeside-cottage-bk9.pages.dev"

const CHECK_TIMEOUT_SEC := 9.0
const FIRST_BYTE_TIMEOUT_SEC := 14.0
const STALL_TIMEOUT_SEC := 22.0
const DOWNLOAD_CHUNK_BYTES := 262144

# Domestic-accelerated mirrors tried via concurrent speed-racing first, falling back to GitHub direct
const MIRROR_NODES: Array[Dictionary] = [
	{"name": "国内高速节点 1", "prefix": "https://gh-proxy.org/"},
	{"name": "香港高速节点", "prefix": "https://hk.gh-proxy.org/"},
	{"name": "国内高速节点 2", "prefix": "https://ghfast.top/"},
	{"name": "CDN 加速节点", "prefix": "https://cdn.gh-proxy.org/"},
	{"name": "国内备用节点 1", "prefix": "https://ghproxy.net/"},
	{"name": "国内备用节点 2", "prefix": "https://gh-proxy.com/"},
	{"name": "GitHub 官方直连", "prefix": ""},
]

var local_info: Dictionary = {}
var remote_info: Dictionary = {}
var is_checking: bool = false
var is_downloading: bool = false
var update_downloaded: bool = false

var _http: HTTPRequest
var _race_requests: Array[HTTPRequest] = []
var _race_pending: int = 0
var _race_finished: bool = false
var _ordered_mirrors: Array[int] = []
var _dl_queue_pos: int = 0

var _dl_last_bytes: int = 0
var _dl_connect_sec: float = 0.0
var _dl_stall_sec: float = 0.0
var _dl_speed_bps: float = 0.0
var _dl_speed_accum_bytes: int = 0
var _dl_speed_accum_sec: float = 0.0
var _dl_emit_accum_sec: float = 0.0
var _dl_switching: bool = false


func _ready() -> void:
	name = "AutoUpdater"
	_load_local_info()
	_reset_mirror_order()

	_http = HTTPRequest.new()
	_http.timeout = 0.0
	# Poll on main thread: threaded HTTPRequest.cancel_request() can block on stalled connections and freeze the game
	_http.use_threads = false
	_http.download_chunk_size = DOWNLOAD_CHUNK_BYTES
	_http.request_completed.connect(_on_download_completed)
	add_child(_http)


func _reset_mirror_order() -> void:
	_ordered_mirrors.clear()
	for i in range(MIRROR_NODES.size()):
		_ordered_mirrors.append(i)


func _promote_mirror(mirror_idx: int) -> void:
	var next_order: Array[int] = [mirror_idx]
	for idx: int in _ordered_mirrors:
		if idx != mirror_idx:
			next_order.append(idx)
	_ordered_mirrors = next_order


func _process(delta: float) -> void:
	if not is_downloading or _http == null or _dl_switching:
		return

	var rec := _http.get_downloaded_bytes()
	var tot := _http.get_body_size()
	if tot <= 0:
		tot = get_expected_pck_bytes()

	if rec > _dl_last_bytes:
		var diff := rec - _dl_last_bytes
		_dl_last_bytes = rec
		_dl_stall_sec = 0.0
		_dl_speed_accum_bytes += diff
	else:
		if rec == 0:
			_dl_connect_sec += delta
		else:
			_dl_stall_sec += delta

	_dl_speed_accum_sec += delta
	if _dl_speed_accum_sec >= 0.5:
		var inst_speed := float(_dl_speed_accum_bytes) / maxf(0.1, _dl_speed_accum_sec)
		_dl_speed_bps = inst_speed if _dl_speed_bps <= 1.0 else lerpf(_dl_speed_bps, inst_speed, 0.45)
		_dl_speed_accum_bytes = 0
		_dl_speed_accum_sec = 0.0

	_dl_emit_accum_sec += delta
	if _dl_emit_accum_sec >= 0.15:
		_dl_emit_accum_sec = 0.0
		download_progress.emit(rec, tot)

	if rec == 0 and _dl_connect_sec >= FIRST_BYTE_TIMEOUT_SEC:
		_abort_and_switch_mirror("连接超时（%.0fs 无响应）" % FIRST_BYTE_TIMEOUT_SEC)
	elif rec > 0 and _dl_stall_sec >= STALL_TIMEOUT_SEC:
		_abort_and_switch_mirror("下载停滞（%.0fs 无进度）" % STALL_TIMEOUT_SEC)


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


func get_active_route_name() -> String:
	if _ordered_mirrors.is_empty():
		return "高速节点"
	var q_pos := clampi(_dl_queue_pos, 0, _ordered_mirrors.size() - 1)
	var m_idx: int = _ordered_mirrors[q_pos]
	return str(MIRROR_NODES[clampi(m_idx, 0, MIRROR_NODES.size() - 1)]["name"])


func get_download_speed_bps() -> float:
	return _dl_speed_bps


func get_expected_pck_bytes() -> int:
	return int(remote_info.get("pckSize", 0))


func check_for_updates() -> void:
	if is_checking or is_downloading:
		return
	_clear_race_requests()
	is_checking = true
	_race_finished = false
	_race_pending = 0

	# Race all domestic mirrors concurrently; fastest valid manifest wins and becomes primary download route
	for i in range(MIRROR_NODES.size()):
		var req := HTTPRequest.new()
		req.timeout = CHECK_TIMEOUT_SEC
		req.use_threads = false
		add_child(req)
		_race_requests.append(req)
		req.request_completed.connect(_on_race_check_completed.bind(i, req))
		var url := _build_url("version.json", i)
		var err := req.request(url, ["User-Agent: LakesideCottage-Updater/2.0", "Cache-Control: no-cache"])
		if err == OK:
			_race_pending += 1
		else:
			req.queue_free()

	if _race_pending <= 0:
		is_checking = false
		_race_finished = true
		update_check_finished.emit(false, {}, "无法发起更新检查请求")


func _clear_race_requests() -> void:
	for req: HTTPRequest in _race_requests:
		if is_instance_valid(req):
			req.cancel_request()
			req.queue_free()
	_race_requests.clear()


func _on_race_check_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, mirror_idx: int, req: HTTPRequest) -> void:
	_race_pending = maxi(0, _race_pending - 1)
	if is_instance_valid(req):
		req.queue_free()

	if _race_finished:
		return

	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		var text := body.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary and (parsed as Dictionary).has("version"):
			_race_finished = true
			is_checking = false
			_promote_mirror(mirror_idx)
			_clear_race_requests()
			remote_info = parsed
			var has_new := _is_remote_newer(remote_info)
			update_check_finished.emit(has_new, remote_info, "")
			return

	if _race_pending <= 0 and not _race_finished:
		_race_finished = true
		is_checking = false
		_clear_race_requests()
		update_check_finished.emit(false, {}, "所有更新线路均暂不可用，请稍后重试")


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
	_dl_queue_pos = 0
	_dl_switching = false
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
	var node: Dictionary = MIRROR_NODES[clampi(mirror_index, 0, MIRROR_NODES.size() - 1)]
	var prefix: String = str(node["prefix"])
	return "%s%s/%s" % [prefix, RELEASE_BASE, filename]


func _reset_download_watchdogs() -> void:
	_dl_last_bytes = 0
	_dl_connect_sec = 0.0
	_dl_stall_sec = 0.0
	_dl_speed_bps = 0.0
	_dl_speed_accum_bytes = 0
	_dl_speed_accum_sec = 0.0
	_dl_emit_accum_sec = 0.0


func _request_pck_download() -> void:
	if _dl_queue_pos >= _ordered_mirrors.size():
		_finish_download_failed("所有国内加速与直连线路均下载失败，请稍后重试或前往官网下载")
		return

	if FileAccess.file_exists(UPDATE_TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_TMP_PATH))

	_reset_download_watchdogs()
	_dl_switching = false
	var mirror_idx: int = _ordered_mirrors[_dl_queue_pos]
	var pck_name := str(remote_info.get("pckFile", "LakesideCottage.pck"))
	_http.timeout = 0.0
	_http.download_chunk_size = DOWNLOAD_CHUNK_BYTES
	_http.download_file = UPDATE_TMP_PATH
	var url := _build_url(pck_name, mirror_idx)
	var err := _http.request(url, ["User-Agent: LakesideCottage-Updater/2.0"])
	if err != OK:
		_switch_to_next_mirror("无法发起下载请求（错误码 %d）" % err)


func _abort_and_switch_mirror(reason: String) -> void:
	if _dl_switching:
		return
	_dl_switching = true
	if _http:
		_http.cancel_request()
	_switch_to_next_mirror(reason)


func _switch_to_next_mirror(reason: String) -> void:
	var prev_name := get_active_route_name()
	_dl_queue_pos += 1
	if _dl_queue_pos < _ordered_mirrors.size():
		var next_name := get_active_route_name()
		route_switched.emit(next_name, "%s %s，自动切换至 %s" % [prev_name, reason, next_name])
		_request_pck_download()
		return
	_finish_download_failed(reason)


func _finish_download_failed(reason: String) -> void:
	is_downloading = false
	_dl_switching = false
	if _http:
		_http.download_file = ""
	if FileAccess.file_exists(UPDATE_TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_TMP_PATH))
	update_failed.emit(reason)


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if not is_downloading or _dl_switching:
		return

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		var err_detail := "HTTP %d" % response_code if response_code > 0 else "网络中断（错误 %d）" % result
		_switch_to_next_mirror(err_detail)
		return

	_http.download_file = ""
	if not FileAccess.file_exists(UPDATE_TMP_PATH):
		_switch_to_next_mirror("未找到临时更新包")
		return

	var tmp_file := FileAccess.open(UPDATE_TMP_PATH, FileAccess.READ)
	var size := tmp_file.get_length() if tmp_file else 0
	if tmp_file:
		tmp_file.close()

	var expected_size := get_expected_pck_bytes()
	var min_valid_size := maxi(4096, int(float(expected_size) * 0.98)) if expected_size > 0 else 4096
	if size < min_valid_size:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_TMP_PATH))
		_switch_to_next_mirror("更新包不完整（%.1f MB）" % (float(size) / 1048576.0))
		return

	var expected_sha := str(remote_info.get("pckSha256", "")).strip_edges().to_lower()
	if not expected_sha.is_empty():
		var actual_sha := FileAccess.get_sha256(UPDATE_TMP_PATH).to_lower()
		if actual_sha != expected_sha:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(UPDATE_TMP_PATH))
			_switch_to_next_mirror("更新包校验失败（SHA-256 不匹配）")
			return

	var abs_tmp := ProjectSettings.globalize_path(UPDATE_TMP_PATH)
	var abs_dst := ProjectSettings.globalize_path(UPDATE_PCK_PATH)
	if FileAccess.file_exists(UPDATE_PCK_PATH):
		DirAccess.remove_absolute(abs_dst)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if rename_err != OK:
		_finish_download_failed("写入更新包失败（错误码 %d）" % rename_err)
		return

	var mf := FileAccess.open(UPDATE_META_PATH, FileAccess.WRITE)
	if mf:
		mf.store_string(JSON.stringify(remote_info, "\t"))
		mf.close()

	is_downloading = false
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
