extends RefCounted

# Loads and validates the v2.0 Reboot data skeletons while keeping pure data in res://data/.
const COMMISSION_PATH := "res://data/commission_data.json"
const NIGHT_EVENTS_PATH := "res://data/night_events.json"

const REQUIRED_TASK_TYPES: Array[String] = [
	"clear_debris",
	"clean_decal",
	"repair_all",
	"paint",
	"heavy_install",
	"powered",
	"place_items",
]
const QUIRK_CHECKS: Array[String] = [
	"wall_color",
	"light_tag",
	"forbidden_light_tag",
	"item_placed",
	"item_forbidden",
]
const NIGHT_EVENT_KINDS: Array[String] = [
	"door_knock",
	"window_presence",
	"roof_scratch",
	"cat_bristle",
	"radio_static",
	"wall_tap",
	"storm_leak",
	"footsteps_outside",
]
const PHYSICAL_TRIGGERS: Array[String] = [
	"door_open",
	"door_bolt",
	"lights_off_stand_still",
	"curtain_draw",
	"flashlight_window",
	"peek_window",
	"keep_warm_light",
	"radio_off",
	"radio_listen",
	"timeout",
]
const MIN_EVENT_DURATION_SEC := 30


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("RebootData: missing %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		push_warning("RebootData: cannot open %s" % path)
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		push_warning("RebootData: invalid JSON in %s" % path)
		return {}
	return json.data


static func load_commission_data() -> Dictionary:
	var data := _read_json(COMMISSION_PATH)
	var errors := validate_commission_data(data)
	if not errors.is_empty():
		push_warning("RebootData: commission data errors: %s" % "; ".join(errors))
		return {}
	return data


static func load_night_events() -> Dictionary:
	var data := _read_json(NIGHT_EVENTS_PATH)
	var errors := validate_night_events(data)
	if not errors.is_empty():
		push_warning("RebootData: night events errors: %s" % "; ".join(errors))
		return {}
	return data


static func validate_commission_data(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if int(data.get("version", 0)) != 1:
		errors.append("commission_data.version must be 1")
	var list: Variant = data.get("commissions")
	if not list is Array or (list as Array).is_empty():
		errors.append("commission_data.commissions must be a non-empty array")
		return errors
	var seen := {}
	for entry_v: Variant in list:
		if not entry_v is Dictionary:
			errors.append("commission entry must be an object")
			continue
		var entry: Dictionary = entry_v
		var cid := str(entry.get("id", ""))
		if cid.is_empty():
			errors.append("commission missing id")
			continue
		if seen.has(cid):
			errors.append("duplicate commission id %s" % cid)
		seen[cid] = true
		for key: String in ["title", "client", "map", "building_id", "horizon_light_id", "brief"]:
			if str(entry.get(key, "")).is_empty():
				errors.append("%s missing %s" % [cid, key])
		var tasks: Variant = entry.get("required_tasks")
		if not tasks is Array or (tasks as Array).is_empty():
			errors.append("%s required_tasks must be a non-empty array" % cid)
		else:
			var task_ids := {}
			for task_v: Variant in tasks:
				if not task_v is Dictionary:
					errors.append("%s task must be an object" % cid)
					continue
				var task: Dictionary = task_v
				var tid := str(task.get("id", ""))
				if tid.is_empty() or str(task.get("label", "")).is_empty():
					errors.append("%s task missing id or label" % cid)
				elif task_ids.has(tid):
					errors.append("%s duplicate task id %s" % [cid, tid])
				task_ids[tid] = true
				var ttype := str(task.get("type", ""))
				if not REQUIRED_TASK_TYPES.has(ttype):
					errors.append("%s task %s unknown type %s" % [cid, tid, ttype])
				if ttype == "clean_decal":
					var ratio: Variant = task.get("min_ratio", 0.9)
					if not (ratio is float or ratio is int) or float(ratio) <= 0.0 or float(ratio) > 1.0:
						errors.append("%s task %s min_ratio must be in (0,1]" % [cid, tid])
		var bonus: Variant = entry.get("quirk_bonus", [])
		if not bonus is Array:
			errors.append("%s quirk_bonus must be an array" % cid)
		else:
			for q_v: Variant in bonus:
				if not q_v is Dictionary:
					errors.append("%s quirk must be an object" % cid)
					continue
				var q: Dictionary = q_v
				if str(q.get("id", "")).is_empty() or not QUIRK_CHECKS.has(str(q.get("check", ""))):
					errors.append("%s invalid quirk %s" % [cid, str(q.get("id", "?"))])
		var reward: Variant = entry.get("reward", {})
		if not reward is Dictionary:
			errors.append("%s reward must be an object" % cid)
		elif str((reward as Dictionary).get("region_buff", "")).is_empty():
			errors.append("%s reward missing region_buff" % cid)
	return errors


static func validate_night_events(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if int(data.get("version", 0)) != 1:
		errors.append("night_events.version must be 1")
	var list: Variant = data.get("events")
	if not list is Array or (list as Array).is_empty():
		errors.append("night_events.events must be a non-empty array")
		return errors
	var seen := {}
	for entry_v: Variant in list:
		if not entry_v is Dictionary:
			errors.append("night event must be an object")
			continue
		var entry: Dictionary = entry_v
		var eid := str(entry.get("id", ""))
		if eid.is_empty():
			errors.append("night event missing id")
			continue
		if seen.has(eid):
			errors.append("duplicate night event id %s" % eid)
		seen[eid] = true
		var presentation: Variant = entry.get("presentation", {})
		if not presentation is Dictionary:
			errors.append("%s presentation must be an object" % eid)
		else:
			var p: Dictionary = presentation
			if not NIGHT_EVENT_KINDS.has(str(p.get("kind", ""))):
				errors.append("%s unknown presentation kind %s" % [eid, str(p.get("kind", ""))])
			var duration: Variant = p.get("duration_sec", 0)
			if not (duration is float or duration is int) or int(duration) < MIN_EVENT_DURATION_SEC:
				errors.append("%s duration_sec must be >= %d" % [eid, MIN_EVENT_DURATION_SEC])
			if str(p.get("sound", "")).is_empty():
				errors.append("%s presentation missing sound" % eid)
		var outcomes: Variant = entry.get("physical_outcomes")
		if not outcomes is Array or (outcomes as Array).is_empty():
			errors.append("%s physical_outcomes must be a non-empty array" % eid)
			continue
		var has_timeout := false
		for out_v: Variant in outcomes:
			if not out_v is Dictionary:
				errors.append("%s outcome must be an object" % eid)
				continue
			var outcome: Dictionary = out_v
			var trigger := str(outcome.get("trigger", ""))
			if not PHYSICAL_TRIGGERS.has(trigger):
				errors.append("%s unknown physical trigger %s" % [eid, trigger])
			if trigger == "timeout":
				has_timeout = true
			var conditions: Variant = outcome.get("conditions", {})
			if not conditions is Dictionary:
				errors.append("%s outcome %s conditions must be an object" % [eid, trigger])
			var result: Variant = outcome.get("result", {})
			if not result is Dictionary:
				errors.append("%s outcome %s missing result" % [eid, trigger])
			else:
				var r: Dictionary = result
				if str(r.get("text", "")).is_empty() or not r.get("flags") is Array:
					errors.append("%s outcome %s result needs text and flags" % [eid, trigger])
				if not r.get("cost", {}) is Dictionary:
					errors.append("%s outcome %s cost must be an object" % [eid, trigger])
		if not has_timeout:
			errors.append("%s must define a timeout outcome" % eid)
	return errors


static func get_commission(id: String) -> Dictionary:
	var data := load_commission_data()
	for entry_v: Variant in data.get("commissions", []):
		if entry_v is Dictionary and str((entry_v as Dictionary).get("id", "")) == id:
			return (entry_v as Dictionary).duplicate(true)
	return {}


static func get_night_event(id: String) -> Dictionary:
	var data := load_night_events()
	for entry_v: Variant in data.get("events", []):
		if entry_v is Dictionary and str((entry_v as Dictionary).get("id", "")) == id:
			return (entry_v as Dictionary).duplicate(true)
	return {}
