class_name CraftApi
extends RefCounted

## Local inventory and offline blueprint codes.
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


static func sanitize_blueprint(obj: Dictionary, fallback_name: String) -> Dictionary:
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
	if not model_path.begins_with("res://assets/models/") or ".." in model_path or not model_path.ends_with(".glb") or not ResourceLoader.exists(model_path):
		model_path = ""
	if parts.is_empty() and model_path.is_empty():
		return {}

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
		"id": "%s_%d" % [str(obj.get("id", "local")), Time.get_ticks_msec()],
		"name": str(obj.get("name", fallback_name)).strip_edges(),
		"category": str(obj.get("category", "furniture")) if valid_categories.has(str(obj.get("category", ""))) else "furniture",
		"placement": str(obj.get("placement", "floor")) if valid_placements.has(str(obj.get("placement", ""))) else "floor",
		"boundingSize": [
			float(bs[0]) if bs.size() > 0 else 0.8,
			float(bs[1]) if bs.size() > 1 else 0.9,
			float(bs[2]) if bs.size() > 2 else 0.8,
		],
		"quest": {
			"title": str(raw_quest.get("title", "制作「%s」" % fallback_name)).strip_edges(),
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
