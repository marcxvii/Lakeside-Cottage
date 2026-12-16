class_name CraftApi
extends Node

signal blueprint_generated(blueprint: Dictionary, source: String)

const MATERIAL_IDS: Array[String] = [
	"driftwood",
	"scrap_metal",
	"salvaged_glass",
	"weathered_stone",
	"rough_fabric",
	"copper_wire",
]

const MATERIAL_META: Dictionary = {
	"driftwood": {"name": "浮木", "locationHint": "松林倒木堆"},
	"scrap_metal": {"name": "废金属", "locationHint": "湖边废弃船屋 / 发电机棚"},
	"salvaged_glass": {"name": "完整旧玻璃", "locationHint": "湖边废弃船屋"},
	"weathered_stone": {"name": "风化石块", "locationHint": "岸边旧帐篷"},
	"rough_fabric": {"name": "粗麻布", "locationHint": "岸边旧帐篷"},
	"copper_wire": {"name": "旧铜线", "locationHint": "树林废弃发电机棚"},
}

const SYSTEM_PROMPT := """你是一个 3D 湖边木屋生存装修游戏的程序化蓝图设计师。
根据玩家的许愿描述，输出严格符合以下 TypeScript 接口的纯 JSON（不要包含 markdown 代码块或任何额外解释文字）：
- id: string
- name: string (中文物品名)
- category: "furniture" | "decor" | "lighting" | "structure"
- placement: "floor" | "wall" | "surface" | "ceiling"
- boundingSize: [width, height, depth] (真实米制)
- quest: { title: string, flavorText: string, requirements: Array<{ materialId: MaterialId, count: number, locationHint: string }> }
  * MaterialId 只能从以下 6 个值中选择，严禁编造：
    "driftwood" | "scrap_metal" | "salvaged_glass" | "weathered_stone" | "rough_fabric" | "copper_wire"
  * requirements 数量 1~3 项，每项 count 必须在 1~4 之间。
- lightSource?: { enabled: boolean, color: string, intensity: number, distance: number, position: [number, number, number] }
  * 如果是灯具、壁炉、蜡烛等发光物，必须设置 enabled: true 并给出暖色灯光参数。
- parts: 5~18 个基础几何体拼装：
  { shape: "box"|"cylinder"|"sphere"|"cone"|"torus", args: number[], position: [x,y,z], rotation?: [rx,ry,rz], color: "#rrggbb", roughness?: number, metalness?: number, opacity?: number, emissive?: "#rrggbb" }
  * 配色采用低饱和度自然复古风格，坐标以米为单位，y 从 0 往上构建。"""

var _http: HTTPRequest
var _env_vars: Dictionary = {}
var _mock_cursor: int = 0
var _pending_wish: String = ""


func _ready() -> void:
	name = "CraftApi"
	_load_env_file()
	_http = HTTPRequest.new()
	_http.timeout = 25.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


static func get_material_name(mat_id: String) -> String:
	if MATERIAL_META.has(mat_id):
		return MATERIAL_META[mat_id]["name"]
	return mat_id


static func get_material_hint(mat_id: String) -> String:
	if MATERIAL_META.has(mat_id):
		return MATERIAL_META[mat_id]["locationHint"]
	return "周边拾荒点"


static func create_empty_inventory() -> Dictionary:
	var inv := {}
	for id in MATERIAL_IDS:
		inv[id] = 0
	return inv


func request_blueprint(wish_text: String) -> void:
	_pending_wish = wish_text.strip_edges()
	var api_key := _get_env("VITE_LLM_API_KEY", _get_env("LLM_API_KEY", ""))
	var api_base := _get_env("VITE_LLM_API_BASE", _get_env("LLM_API_BASE", "https://api.openai.com/v1"))
	var model := _get_env("VITE_LLM_MODEL", _get_env("LLM_MODEL", "gpt-4o-mini"))

	if api_key.is_empty():
		var timer := get_tree().create_timer(0.32)
		timer.timeout.connect(func() -> void:
			var bp := _pick_mock_blueprint(_pending_wish)
			blueprint_generated.emit(bp, "mock")
		)
		return

	var endpoint := "%s/chat/completions" % api_base.trim_suffix("/")
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer %s" % api_key,
	])
	var payload := {
		"model": model,
		"temperature": 0.7,
		"response_format": {"type": "json_object"},
		"messages": [
			{"role": "system", "content": SYSTEM_PROMPT},
			{"role": "user", "content": "我想在湖边木屋里制作：%s" % _pending_wish},
		],
	}

	var err := _http.request(endpoint, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		push_warning("[CraftApi] HTTPRequest failed to start (%d), falling back to mock." % err)
		var bp := _pick_mock_blueprint(_pending_wish)
		blueprint_generated.emit(bp, "mock")


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		push_warning("[CraftApi] LLM request failed (result=%d, code=%d), falling back to mock." % [result, response_code])
		blueprint_generated.emit(_pick_mock_blueprint(_pending_wish), "mock")
		return

	var text := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		blueprint_generated.emit(_pick_mock_blueprint(_pending_wish), "mock")
		return

	var choices: Array = parsed.get("choices", [])
	if choices.is_empty():
		blueprint_generated.emit(_pick_mock_blueprint(_pending_wish), "mock")
		return

	var content := str(choices[0].get("message", {}).get("content", "")).strip_edges()
	if content.begins_with("```"):
		content = content.trim_prefix("```json").trim_prefix("```").trim_suffix("```").strip_edges()

	var bp_raw: Variant = JSON.parse_string(content)
	if not (bp_raw is Dictionary):
		blueprint_generated.emit(_pick_mock_blueprint(_pending_wish), "mock")
		return

	var sanitized := _sanitize_blueprint(bp_raw as Dictionary, _pending_wish)
	blueprint_generated.emit(sanitized, "llm")


func _load_env_file() -> void:
	var candidates := [
		"res://.env",
		OS.get_executable_path().get_base_dir().path_join(".env"),
	]
	for path in candidates:
		if not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		while not file.eof_reached():
			var line := file.get_line().strip_edges()
			if line.is_empty() or line.begins_with("#"):
				continue
			var eq := line.find("=")
			if eq <= 0:
				continue
			var k := line.substr(0, eq).strip_edges()
			var v := line.substr(eq + 1).strip_edges()
			if (v.begins_with("\"") and v.ends_with("\"")) or (v.begins_with("'") and v.ends_with("'")):
				v = v.substr(1, v.length() - 2)
			_env_vars[k] = v
		file.close()
		break


func _get_env(key: String, default_val: String = "") -> String:
	if _env_vars.has(key) and not str(_env_vars[key]).is_empty():
		return str(_env_vars[key])
	if OS.has_environment(key):
		var sys_v := OS.get_environment(key).strip_edges()
		if not sys_v.is_empty():
			return sys_v
	return default_val


func _sanitize_blueprint(obj: Dictionary, fallback_prompt: String) -> Dictionary:
	var valid_shapes := ["box", "cylinder", "sphere", "cone", "torus", "prism"]
	var valid_categories := ["furniture", "decor", "lighting", "structure"]
	var valid_placements := ["floor", "wall", "surface", "ceiling"]

	var raw_parts: Array = obj.get("parts", []) if obj.get("parts") is Array else []
	var parts: Array = []
	for i in range(mini(raw_parts.size(), 18)):
		var item: Variant = raw_parts[i]
		if not (item is Dictionary):
			continue
		var p: Dictionary = item
		var shape := str(p.get("shape", "box"))
		if not valid_shapes.has(shape):
			shape = "box"

		var raw_args: Array = p.get("args", [0.4, 0.4, 0.4]) if p.get("args") is Array else [0.4, 0.4, 0.4]
		var args: Array = []
		for a in raw_args:
			args.append(clampf(float(a) if (a is float or a is int) else 0.2, 0.01, 4.0))

		var raw_pos: Array = p.get("position", [0.0, 0.2, 0.0]) if p.get("position") is Array else [0.0, 0.2, 0.0]
		var pos := [
			float(raw_pos[0]) if raw_pos.size() > 0 else 0.0,
			float(raw_pos[1]) if raw_pos.size() > 1 else 0.0,
			float(raw_pos[2]) if raw_pos.size() > 2 else 0.0,
		]

		var part := {
			"shape": shape,
			"args": args,
			"position": pos,
			"color": str(p.get("color", "#8b6d52")) if str(p.get("color", "")).begins_with("#") else "#8b6d52",
			"roughness": float(p.get("roughness", 0.82)),
			"metalness": float(p.get("metalness", 0.1)),
			"opacity": float(p.get("opacity", 1.0)),
		}
		if p.has("rotation") and p["rotation"] is Array and p["rotation"].size() >= 3:
			part["rotation"] = [float(p["rotation"][0]), float(p["rotation"][1]), float(p["rotation"][2])]
		if p.has("emissive") and str(p["emissive"]).begins_with("#"):
			part["emissive"] = str(p["emissive"])
		parts.append(part)

	var model_path := str(obj.get("modelPath", obj.get("model_path", "")))
	if parts.size() < 5 and model_path.is_empty():
		return _pick_mock_blueprint(fallback_prompt)

	var raw_quest: Dictionary = obj.get("quest", {}) if obj.get("quest") is Dictionary else {}
	var raw_reqs: Array = raw_quest.get("requirements", []) if raw_quest.get("requirements") is Array else []
	var req_map := {}
	for r in raw_reqs:
		if not (r is Dictionary):
			continue
		var mat_id := str(r.get("materialId", ""))
		if not MATERIAL_IDS.has(mat_id):
			continue
		var cnt := clampi(int(round(float(r.get("count", 1)))), 1, 4)
		var hint := str(r.get("locationHint", "")).strip_edges()
		if hint.is_empty():
			hint = get_material_hint(mat_id)
		req_map[mat_id] = {"materialId": mat_id, "count": cnt, "locationHint": hint}

	if req_map.is_empty():
		req_map["driftwood"] = {
			"materialId": "driftwood",
			"count": 2,
			"locationHint": get_material_hint("driftwood"),
		}

	var reqs: Array = []
	for k in req_map:
		reqs.append(req_map[k])

	var bs: Array = obj.get("boundingSize", [0.8, 0.9, 0.8]) if obj.get("boundingSize") is Array else [0.8, 0.9, 0.8]
	var result := {
		"id": "%s_%d" % [str(obj.get("id", "ai")), Time.get_ticks_msec()],
		"name": str(obj.get("name", fallback_prompt)).strip_edges(),
		"category": str(obj.get("category", "furniture")) if valid_categories.has(str(obj.get("category", ""))) else "furniture",
		"placement": str(obj.get("placement", "floor")) if valid_placements.has(str(obj.get("placement", ""))) else "floor",
		"boundingSize": [
			float(bs[0]) if bs.size() > 0 else 0.8,
			float(bs[1]) if bs.size() > 1 else 0.9,
			float(bs[2]) if bs.size() > 2 else 0.8,
		],
		"quest": {
			"title": str(raw_quest.get("title", "制作「%s」" % fallback_prompt)).strip_edges(),
			"flavorText": str(raw_quest.get("flavorText", "在湖畔收集旧物，把心中的构想一点点安放进木屋。")).strip_edges(),
			"requirements": reqs,
		},
		"parts": parts,
	}
	if not model_path.is_empty():
		result["modelPath"] = model_path

	if obj.has("lightSource") and obj["lightSource"] is Dictionary and bool(obj["lightSource"].get("enabled", false)):
		var ls: Dictionary = obj["lightSource"]
		var lp: Array = ls.get("position", [0.0, 0.8, 0.0]) if ls.get("position") is Array else [0.0, 0.8, 0.0]
		result["lightSource"] = {
			"enabled": true,
			"color": str(ls.get("color", "#ffbe6b")) if str(ls.get("color", "")).begins_with("#") else "#ffbe6b",
			"intensity": clampf(float(ls.get("intensity", 2.2)), 0.5, 5.0),
			"distance": clampf(float(ls.get("distance", 8.0)), 3.0, 14.0),
			"position": [
				float(lp[0]) if lp.size() > 0 else 0.0,
				float(lp[1]) if lp.size() > 1 else 0.8,
				float(lp[2]) if lp.size() > 2 else 0.0,
			],
		}
	return result


func _pick_mock_blueprint(prompt: String) -> Dictionary:
	var mocks := _get_mock_blueprints()
	var p := prompt.to_lower()
	var chosen: Dictionary

	if _has_any(p, ["灯", "光", "烛", "lamp", "light", "lantern"]):
		chosen = mocks[0]
	elif _has_any(p, ["椅", "凳", "沙发", "chair", "sofa", "seat"]):
		chosen = mocks[1]
	elif _has_any(p, ["炉", "火", "炭", "fire", "hearth", "stove"]):
		chosen = mocks[2]
	elif _has_any(p, ["茶", "几", "咖啡", "tea", "coffee"]):
		chosen = mocks[7]
	elif _has_any(p, ["书架", "架", "柜", "bookshelf", "shelf", "cabinet"]):
		chosen = mocks[6]
	elif _has_any(p, ["桌", "案", "desk", "table"]):
		chosen = mocks[3]
	elif _has_any(p, ["床", "榻", "被", "bed"]):
		chosen = mocks[4]
	elif _has_any(p, ["唱片", "黑胶", "音响", "音乐", "vinyl", "record", "music"]):
		chosen = mocks[5]
	elif _has_any(p, ["植", "盆", "花", "草", "树", "plant", "pot", "flower"]):
		chosen = mocks[8]
	elif _has_any(p, ["毯", "垫", "rug", "carpet", "mat"]):
		chosen = mocks[9]
	else:
		chosen = mocks[_mock_cursor % mocks.size()]
		_mock_cursor += 1

	var clone: Dictionary = chosen.duplicate(true)
	clone["id"] = "%s_%d" % [chosen["id"], Time.get_ticks_msec()]
	var trimmed := prompt.strip_edges()
	if trimmed.length() >= 2 and trimmed.length() <= 16:
		clone["name"] = trimmed
	return clone


func _has_any(text: String, keywords: Array[String]) -> bool:
	for k in keywords:
		if text.find(k) != -1:
			return true
	return false


func _get_mock_blueprints() -> Array[Dictionary]:
	return [
		{
			"id": "mock_floor_lamp",
			"name": "复古暖光落地灯",
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [0.55, 1.65, 0.55],
			"quest": {
				"title": "一隅暖灯",
				"flavorText": "雨夜的湖畔需要一束柔和的琥珀色灯光，照亮木纹地板与窗外的细雨。",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "树林废弃发电机棚"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffbe6b",
				"intensity": 2.6,
				"distance": 8.5,
				"position": [0.0, 1.38, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.22, 0.26, 0.06, 16], "position": [0.0, 0.03, 0.0], "color": "#4c3a2b", "roughness": 0.78},
				{"shape": "cylinder", "args": [0.15, 0.19, 0.05, 14], "position": [0.0, 0.08, 0.0], "color": "#705843", "roughness": 0.65, "metalness": 0.35},
				{"shape": "cylinder", "args": [0.028, 0.035, 1.24, 10], "position": [0.0, 0.72, 0.0], "color": "#5c432e", "roughness": 0.8},
				{"shape": "torus", "args": [0.05, 0.014, 14], "position": [0.0, 0.68, 0.0], "rotation": [0.0, 0.0, 0.0], "color": "#b58d52", "roughness": 0.38, "metalness": 0.75},
				{"shape": "cylinder", "args": [0.02, 0.02, 0.14, 10], "position": [0.0, 1.36, 0.0], "color": "#b58d52", "roughness": 0.38, "metalness": 0.75},
				{"shape": "cone", "args": [0.28, 0.34, 16], "position": [0.0, 1.48, 0.0], "color": "#d8c39e", "roughness": 0.9, "emissive": "#94622b"},
				{"shape": "sphere", "args": [0.075], "position": [0.0, 1.38, 0.0], "color": "#fff0cc", "roughness": 0.2, "emissive": "#ffbe66"},
				{"shape": "cylinder", "args": [0.04, 0.04, 0.03, 12], "position": [0.0, 1.65, 0.0], "color": "#9c7844", "roughness": 0.4, "metalness": 0.7},
			],
		},
		{
			"id": "mock_rocking_chair",
			"name": "靠窗木摇椅",
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [0.78, 1.05, 0.96],
			"quest": {
				"title": "观湖摇椅",
				"flavorText": "把打磨好的松木与粗麻软垫拼成一把摇椅，摆在落地窗前听雨看湖。",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.06, 0.06, 0.96], "position": [-0.31, 0.05, 0.0], "color": "#5c3f28", "roughness": 0.86},
				{"shape": "box", "args": [0.06, 0.06, 0.96], "position": [0.31, 0.05, 0.0], "color": "#5c3f28", "roughness": 0.86},
				{"shape": "cylinder", "args": [0.028, 0.03, 0.42, 8], "position": [-0.3, 0.27, 0.24], "color": "#6d4c31", "roughness": 0.85},
				{"shape": "cylinder", "args": [0.028, 0.03, 0.42, 8], "position": [0.3, 0.27, 0.24], "color": "#6d4c31", "roughness": 0.85},
				{"shape": "cylinder", "args": [0.028, 0.03, 0.4, 8], "position": [-0.3, 0.26, -0.24], "color": "#6d4c31", "roughness": 0.85},
				{"shape": "cylinder", "args": [0.028, 0.03, 0.4, 8], "position": [0.3, 0.26, -0.24], "color": "#6d4c31", "roughness": 0.85},
				{"shape": "box", "args": [0.68, 0.06, 0.6], "position": [0.0, 0.47, 0.0], "color": "#7a5638", "roughness": 0.84},
				{"shape": "box", "args": [0.58, 0.07, 0.52], "position": [0.0, 0.53, 0.01], "color": "#9f8f76", "roughness": 0.96},
				{"shape": "box", "args": [0.08, 0.05, 0.56], "position": [-0.32, 0.72, 0.02], "color": "#6d4c31", "roughness": 0.85},
				{"shape": "box", "args": [0.08, 0.05, 0.56], "position": [0.32, 0.72, 0.02], "color": "#6d4c31", "roughness": 0.85},
				{"shape": "box", "args": [0.64, 0.58, 0.06], "position": [0.0, 0.78, -0.28], "rotation": [-0.16, 0.0, 0.0], "color": "#6d4c31", "roughness": 0.86},
				{"shape": "box", "args": [0.52, 0.42, 0.07], "position": [0.0, 0.79, -0.22], "rotation": [-0.16, 0.0, 0.0], "color": "#8f816a", "roughness": 0.95},
			],
		},
		{
			"id": "mock_stone_fireplace",
			"name": "复古石砌小壁炉",
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [1.3, 1.65, 0.72],
			"quest": {
				"title": "壁炉微火",
				"flavorText": "用岸边的风化石块垒起一座温暖的小壁炉，让橘红色的炉火驱散湖面寒意。",
				"requirements": [
					{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷"},
					{"materialId": "scrap_metal", "count": 2, "locationHint": "湖边废弃船屋 / 发电机棚"},
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ff8e3c",
				"intensity": 3.4,
				"distance": 10.5,
				"position": [0.0, 0.45, 0.12],
			},
			"parts": [
				{"shape": "box", "args": [1.3, 0.14, 0.74], "position": [0.0, 0.07, 0.0], "color": "#686764", "roughness": 0.94},
				{"shape": "box", "args": [0.28, 0.92, 0.62], "position": [-0.46, 0.58, -0.02], "color": "#787570", "roughness": 0.93},
				{"shape": "box", "args": [0.28, 0.92, 0.62], "position": [0.46, 0.58, -0.02], "color": "#787570", "roughness": 0.93},
				{"shape": "box", "args": [0.7, 0.9, 0.14], "position": [0.0, 0.58, -0.26], "color": "#454341", "roughness": 0.96},
				{"shape": "box", "args": [1.36, 0.13, 0.72], "position": [0.0, 1.09, 0.01], "color": "#5b3f28", "roughness": 0.85},
				{"shape": "box", "args": [0.84, 0.52, 0.48], "position": [0.0, 1.4, -0.06], "color": "#6c6a66", "roughness": 0.94},
				{"shape": "box", "args": [0.56, 0.04, 0.34], "position": [0.0, 0.18, 0.02], "color": "#2b2c2e", "roughness": 0.65, "metalness": 0.6},
				{"shape": "cylinder", "args": [0.055, 0.06, 0.46, 8], "position": [0.0, 0.25, 0.02], "rotation": [0.0, 0.2, PI * 0.5], "color": "#4c3220", "roughness": 0.95},
				{"shape": "cylinder", "args": [0.05, 0.055, 0.42, 8], "position": [0.02, 0.31, -0.02], "rotation": [0.0, -0.35, PI * 0.5], "color": "#3f281a", "roughness": 0.95},
				{"shape": "cone", "args": [0.13, 0.28, 8], "position": [0.0, 0.42, 0.02], "color": "#ff8a2b", "roughness": 0.3, "emissive": "#ff6414"},
				{"shape": "sphere", "args": [0.1], "position": [-0.08, 0.34, 0.05], "color": "#ffaa44", "roughness": 0.3, "emissive": "#ff7b1c"},
			],
		},
		{
			"id": "mock_lake_desk",
			"name": "湖景木书桌",
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.4, 0.82, 0.74],
			"quest": {
				"title": "临湖书案",
				"flavorText": "造一张厚实的松木书桌，放上一盏小油灯和几本旧笔记，记录隐居湖畔的每一天。",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边废弃船屋"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffd28a",
				"intensity": 1.5,
				"distance": 5.5,
				"position": [0.42, 1.02, -0.14],
			},
			"parts": [
				{"shape": "box", "args": [1.38, 0.07, 0.72], "position": [0.0, 0.75, 0.0], "color": "#7d5a3b", "roughness": 0.82},
				{"shape": "box", "args": [0.07, 0.72, 0.07], "position": [-0.6, 0.36, -0.28], "color": "#5d4129", "roughness": 0.88},
				{"shape": "box", "args": [0.07, 0.72, 0.07], "position": [0.6, 0.36, -0.28], "color": "#5d4129", "roughness": 0.88},
				{"shape": "box", "args": [0.07, 0.72, 0.07], "position": [-0.6, 0.36, 0.28], "color": "#5d4129", "roughness": 0.88},
				{"shape": "box", "args": [0.07, 0.72, 0.07], "position": [0.6, 0.36, 0.28], "color": "#5d4129", "roughness": 0.88},
				{"shape": "box", "args": [0.48, 0.16, 0.56], "position": [-0.34, 0.62, 0.0], "color": "#6b4c31", "roughness": 0.86},
				{"shape": "sphere", "args": [0.025], "position": [-0.34, 0.62, 0.3], "color": "#c49b56", "roughness": 0.35, "metalness": 0.8},
				{"shape": "box", "args": [0.26, 0.035, 0.19], "position": [-0.12, 0.805, 0.06], "rotation": [0.0, 0.18, 0.0], "color": "#8f6c52", "roughness": 0.9},
				{"shape": "cylinder", "args": [0.07, 0.08, 0.04, 12], "position": [0.42, 0.805, -0.14], "color": "#4e4842", "roughness": 0.5, "metalness": 0.65},
				{"shape": "cylinder", "args": [0.055, 0.06, 0.17, 12], "position": [0.42, 0.91, -0.14], "color": "#d9ecfa", "roughness": 0.15, "opacity": 0.55},
				{"shape": "sphere", "args": [0.038], "position": [0.42, 0.89, -0.14], "color": "#ffe6ad", "roughness": 0.2, "emissive": "#ffba52"},
			],
		},
		{
			"id": "mock_pine_bed",
			"name": "松木暖被单人床",
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.15, 0.86, 2.05],
			"quest": {
				"title": "安眠之榻",
				"flavorText": "一张结实的原木床架与柔软麻布被褥，让雨声成为最好的催眠曲。",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 3, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.12, 0.14, 2.02], "position": [0.0, 0.28, 0.0], "color": "#6b4b30", "roughness": 0.86},
				{"shape": "box", "args": [1.14, 0.82, 0.09], "position": [0.0, 0.45, -0.98], "color": "#5c3f28", "roughness": 0.88},
				{"shape": "box", "args": [1.14, 0.44, 0.08], "position": [0.0, 0.24, 0.98], "color": "#5c3f28", "roughness": 0.88},
				{"shape": "box", "args": [0.09, 0.22, 0.09], "position": [-0.5, 0.11, -0.94], "color": "#4d3420", "roughness": 0.9},
				{"shape": "box", "args": [0.09, 0.22, 0.09], "position": [0.5, 0.11, -0.94], "color": "#4d3420", "roughness": 0.9},
				{"shape": "box", "args": [0.09, 0.22, 0.09], "position": [-0.5, 0.11, 0.94], "color": "#4d3420", "roughness": 0.9},
				{"shape": "box", "args": [0.09, 0.22, 0.09], "position": [0.5, 0.11, 0.94], "color": "#4d3420", "roughness": 0.9},
				{"shape": "box", "args": [1.02, 0.18, 1.88], "position": [0.0, 0.44, 0.0], "color": "#cfc5b4", "roughness": 0.96},
				{"shape": "box", "args": [1.04, 0.1, 1.25], "position": [0.0, 0.55, 0.3], "color": "#6c7c6e", "roughness": 0.95},
				{"shape": "box", "args": [0.68, 0.13, 0.38], "position": [0.0, 0.58, -0.68], "color": "#dfd6c7", "roughness": 0.95},
			],
		},
		{
			"id": "mock_vinyl_player",
			"name": "复古黑胶唱片机",
			"category": "decor",
			"placement": "surface",
			"boundingSize": [0.56, 0.28, 0.44],
			"quest": {
				"title": "旧日旋律",
				"flavorText": "用旧铜线和废金属修复一台老式黑胶唱机，在雨夜的小屋里流淌温暖的旧唱片声。",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "copper_wire", "count": 2, "locationHint": "树林废弃发电机棚"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffb95e",
				"intensity": 0.9,
				"distance": 3.5,
				"position": [0.18, 0.18, 0.16],
			},
			"parts": [
				{"shape": "box", "args": [0.54, 0.14, 0.42], "position": [0.0, 0.07, 0.0], "color": "#69472c", "roughness": 0.78},
				{"shape": "box", "args": [0.50, 0.03, 0.38], "position": [0.0, 0.15, 0.0], "color": "#3d3632", "roughness": 0.65, "metalness": 0.3},
				{"shape": "cylinder", "args": [0.155, 0.155, 0.016, 20], "position": [-0.04, 0.175, 0.0], "color": "#1a1a1d", "roughness": 0.28, "metalness": 0.2},
				{"shape": "cylinder", "args": [0.052, 0.052, 0.02, 14], "position": [-0.04, 0.18, 0.0], "color": "#c95b3c", "roughness": 0.6},
				{"shape": "cylinder", "args": [0.012, 0.012, 0.24, 8], "position": [0.16, 0.19, -0.02], "rotation": [PI * 0.5, 0.35, 0.0], "color": "#c4a362", "roughness": 0.35, "metalness": 0.8},
				{"shape": "sphere", "args": [0.022], "position": [0.18, 0.17, 0.14], "color": "#ffcf78", "roughness": 0.2, "emissive": "#ffaa38"},
			],
		},
		{
			"id": "mock_bookshelf",
			"name": "手作原木书架",
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.15, 1.72, 0.38],
			"quest": {
				"title": "满架书香",
				"flavorText": "立起一座结实的原木书架，把拾来的旧书和陶罐整齐安放，让木屋充满生活气息。",
				"requirements": [
					{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.06, 1.68, 0.36], "position": [-0.54, 0.84, 0.0], "color": "#6b4b30", "roughness": 0.84},
				{"shape": "box", "args": [0.06, 1.68, 0.36], "position": [0.54, 0.84, 0.0], "color": "#6b4b30", "roughness": 0.84},
				{"shape": "box", "args": [1.08, 1.66, 0.03], "position": [0.0, 0.84, -0.17], "color": "#593d26", "roughness": 0.88},
				{"shape": "box", "args": [1.14, 0.05, 0.36], "position": [0.0, 0.06, 0.0], "color": "#785536", "roughness": 0.84},
				{"shape": "box", "args": [1.06, 0.04, 0.34], "position": [0.0, 0.56, 0.0], "color": "#785536", "roughness": 0.84},
				{"shape": "box", "args": [1.06, 0.04, 0.34], "position": [0.0, 1.08, 0.0], "color": "#785536", "roughness": 0.84},
				{"shape": "box", "args": [1.14, 0.05, 0.38], "position": [0.0, 1.66, 0.0], "color": "#785536", "roughness": 0.84},
				{"shape": "box", "args": [0.18, 0.26, 0.22], "position": [-0.32, 1.23, 0.02], "color": "#8f4a3c", "roughness": 0.9},
				{"shape": "box", "args": [0.14, 0.24, 0.21], "position": [-0.14, 1.22, 0.02], "color": "#4f6d63", "roughness": 0.9},
				{"shape": "box", "args": [0.16, 0.28, 0.22], "position": [0.03, 1.24, 0.02], "color": "#b88d4f", "roughness": 0.9},
				{"shape": "box", "args": [0.22, 0.25, 0.22], "position": [-0.22, 0.71, 0.02], "color": "#58687a", "roughness": 0.9},
				{"shape": "cylinder", "args": [0.08, 0.06, 0.14, 10], "position": [0.30, 1.17, 0.02], "color": "#b37352", "roughness": 0.85},
				{"shape": "sphere", "args": [0.11], "position": [0.30, 1.30, 0.02], "color": "#4b7a4c", "roughness": 0.88},
			],
		},
		{
			"id": "mock_tea_table",
			"name": "湖畔暖茶矮几",
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.05, 0.56, 0.68],
			"quest": {
				"title": "窗前茶歇",
				"flavorText": "一张温润的原木矮茶几，摆上陶壶与热茶杯，听雨观湖时最惬意的陪伴。",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.02, 0.06, 0.64], "position": [0.0, 0.40, 0.0], "color": "#87603e", "roughness": 0.78},
				{"shape": "box", "args": [0.07, 0.38, 0.07], "position": [-0.42, 0.19, -0.24], "color": "#614228", "roughness": 0.86},
				{"shape": "box", "args": [0.07, 0.38, 0.07], "position": [0.42, 0.19, -0.24], "color": "#614228", "roughness": 0.86},
				{"shape": "box", "args": [0.07, 0.38, 0.07], "position": [-0.42, 0.19, 0.24], "color": "#614228", "roughness": 0.86},
				{"shape": "box", "args": [0.07, 0.38, 0.07], "position": [0.42, 0.19, 0.24], "color": "#614228", "roughness": 0.86},
				{"shape": "box", "args": [0.42, 0.02, 0.28], "position": [-0.06, 0.44, 0.0], "color": "#593e28", "roughness": 0.84},
				{"shape": "sphere", "args": [0.085], "position": [-0.12, 0.51, -0.02], "color": "#945a41", "roughness": 0.72},
				{"shape": "cylinder", "args": [0.036, 0.03, 0.065, 10], "position": [0.08, 0.48, 0.04], "color": "#dfd4c3", "roughness": 0.6},
				{"shape": "cylinder", "args": [0.036, 0.03, 0.065, 10], "position": [0.22, 0.47, -0.06], "color": "#dfd4c3", "roughness": 0.6},
			],
		},
		{
			"id": "mock_potted_plant",
			"name": "室内陶盆绿植",
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.62, 1.12, 0.62],
			"quest": {
				"title": "一抹新绿",
				"flavorText": "烧制一只温暖的赤陶花盆，把森林里的生机带进小屋角落。",
				"requirements": [
					{"materialId": "weathered_stone", "count": 2, "locationHint": "岸边旧帐篷"},
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.19, 0.14, 0.32, 14], "position": [0.0, 0.16, 0.0], "color": "#b56948", "roughness": 0.86},
				{"shape": "cylinder", "args": [0.21, 0.20, 0.05, 14], "position": [0.0, 0.32, 0.0], "color": "#c27553", "roughness": 0.84},
				{"shape": "cylinder", "args": [0.17, 0.17, 0.04, 12], "position": [0.0, 0.31, 0.0], "color": "#453325", "roughness": 0.96},
				{"shape": "cylinder", "args": [0.025, 0.035, 0.48, 8], "position": [0.0, 0.54, 0.0], "color": "#4d6b3c", "roughness": 0.85},
				{"shape": "sphere", "args": [0.18], "position": [0.0, 0.86, 0.0], "color": "#3d7042", "roughness": 0.82},
				{"shape": "sphere", "args": [0.15], "position": [-0.18, 0.72, 0.10], "color": "#4a804c", "roughness": 0.82},
				{"shape": "sphere", "args": [0.15], "position": [0.19, 0.74, -0.08], "color": "#35663b", "roughness": 0.82},
				{"shape": "sphere", "args": [0.14], "position": [0.06, 0.68, 0.18], "color": "#558c52", "roughness": 0.82},
				{"shape": "sphere", "args": [0.14], "position": [-0.10, 0.80, -0.17], "color": "#437846", "roughness": 0.82},
			],
		},
		{
			"id": "mock_woven_rug",
			"name": "手工编织暖绒地毯",
			"category": "decor",
			"placement": "floor",
			"boundingSize": [2.2, 0.04, 1.5],
			"quest": {
				"title": "脚下暖意",
				"flavorText": "用收集来的粗麻布编织一张厚实温暖的复古地毯，铺在落地窗与壁炉之间。",
				"requirements": [
					{"materialId": "rough_fabric", "count": 3, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [2.16, 0.022, 1.46], "position": [0.0, 0.011, 0.0], "color": "#945a42", "roughness": 0.96},
				{"shape": "box", "args": [1.88, 0.026, 1.18], "position": [0.0, 0.013, 0.0], "color": "#d4c2a3", "roughness": 0.96},
				{"shape": "box", "args": [1.50, 0.028, 0.82], "position": [0.0, 0.014, 0.0], "color": "#60756b", "roughness": 0.96},
				{"shape": "box", "args": [0.72, 0.030, 0.42], "position": [0.0, 0.015, 0.0], "color": "#c9944c", "roughness": 0.95},
				{"shape": "box", "args": [0.08, 0.018, 1.44], "position": [-1.11, 0.009, 0.0], "color": "#dfd4c0", "roughness": 0.97},
				{"shape": "box", "args": [0.08, 0.018, 1.44], "position": [1.11, 0.009, 0.0], "color": "#dfd4c0", "roughness": 0.97},
			],
		},
	]
