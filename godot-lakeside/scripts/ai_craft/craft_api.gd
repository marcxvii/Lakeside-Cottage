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


const BLUEPRINT_CODE_PREFIX := "LCW1:"


static func encode_blueprint_code(bp: Dictionary) -> String:
	var raw := JSON.stringify(bp).to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	return BLUEPRINT_CODE_PREFIX + Marshalls.raw_to_base64(packed)


static func decode_blueprint_code(code: String) -> Dictionary:
	var cleaned := code.strip_edges().replace("\n", "").replace("\r", "").replace(" ", "").replace("\t", "")
	if cleaned.is_empty() or cleaned.length() > 16000:
		return {}
	if cleaned.begins_with(BLUEPRINT_CODE_PREFIX):
		cleaned = cleaned.substr(BLUEPRINT_CODE_PREFIX.length())
	var packed := Marshalls.base64_to_raw(cleaned)
	if packed.is_empty():
		return {}
	var raw := packed.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not (parsed is Dictionary):
		return {}
	var bp: Dictionary = parsed
	if str(bp.get("name", "")).strip_edges().is_empty():
		return {}
	if not (bp.get("parts") is Array) and str(bp.get("modelPath", "")).is_empty():
		return {}
	return bp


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
	var mocks := CraftCatalog.get_all_items()
	var p := prompt.to_lower()
	var chosen: Dictionary = {}

	var keyword_map: Array[Array] = [
		["cat_wood_chandelier", ["吊灯", "星空灯", "chandelier"]],
		["cat_wall_sconce", ["壁灯", "sconce"]],
		["cat_bottle_lamp", ["漂流瓶", "瓶灯", "bottle"]],
		["cat_garden_lamp_post", ["路灯", "灯柱", "庭院灯", "lamp post"]],
		["cat_brass_lantern", ["煤油", "露营灯", "提灯", "lantern"]],
		["cat_candle_cluster", ["蜡烛", "烛台", "candle"]],
		["cat_floor_lamp", ["灯", "光", "lamp", "light"]],
		["cat_hanging_chair", ["吊篮", "藤椅", "hanging"]],
		["cat_window_bench", ["长凳", "飘窗", "bench"]],
		["cat_cozy_sofa", ["沙发", "sofa", "couch"]],
		["cat_deck_lounger", ["躺椅", "lounger"]],
		["cat_picnic_table", ["野餐", "picnic"]],
		["cat_rocking_chair", ["椅", "凳", "chair", "seat"]],
		["cat_brass_telescope", ["望远镜", "telescope"]],
		["cat_ship_wheel", ["船舵", "舵", "wheel"]],
		["cat_stone_fireplace", ["炉", "火", "炭", "fire", "hearth", "stove"]],
		["cat_coffee_bar", ["咖啡", "吧台", "coffee"]],
		["cat_tea_table", ["茶", "几", "tea"]],
		["cat_dining_table", ["餐桌", "dining"]],
		["cat_vintage_cabinet", ["斗柜", "柜", "cabinet", "dresser"]],
		["cat_wall_shelf", ["置物架", "壁架", "wall shelf"]],
		["cat_bookshelf", ["书架", "架", "bookshelf", "shelf"]],
		["cat_lake_desk", ["桌", "案", "desk", "table"]],
		["cat_pine_bed", ["床", "榻", "被", "bed"]],
		["cat_vinyl_player", ["唱片", "黑胶", "音响", "音乐", "vinyl", "record", "music"]],
		["cat_standing_mirror", ["镜", "mirror"]],
		["cat_painter_easel", ["画架", "写生", "easel"]],
		["cat_wall_painting", ["挂画", "油画", "画框", "painting", "frame"]],
		["cat_wall_clock", ["钟", "表", "clock"]],
		["cat_stone_pond", ["水景", "水池", "睡莲", "池", "pond"]],
		["cat_herb_planter", ["花箱", "香草", "多肉", "planter", "herb"]],
		["cat_potted_plant", ["植", "盆", "花", "草", "plant", "pot", "flower"]],
		["cat_woven_rug", ["毯", "垫", "rug", "carpet", "mat"]],
		["cat_firewood_rack", ["柴", "储木", "wood rack", "firewood"]],
	]

	for entry: Array in keyword_map:
		var target_id: String = entry[0]
		var keys: Array = entry[1]
		var typed_keys: Array[String] = []
		for k in keys:
			typed_keys.append(str(k))
		if _has_any(p, typed_keys):
			for item: Dictionary in mocks:
				if str(item.get("id", "")) == target_id:
					chosen = item
					break
			if not chosen.is_empty():
				break

	if chosen.is_empty():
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
