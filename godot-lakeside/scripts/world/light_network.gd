class_name LightNetwork
extends Node

## Registers lit furniture lights and the cabin lamps. Blueprint §6: same tag
## uses the highest tier, never a sum. Tracks nightly oil/electric burn time
## for the morning settlement (counts only — no currency or material cost).
signal night_settled(summary: Dictionary)

const TIER_RANK: Dictionary = {"none": 0, "low": 1, "mid": 2, "high": 3}
const TIER_LABELS: Dictionary = {"none": "无", "low": "低", "mid": "中", "high": "高"}
const MAIN_LAMP_TIER := "mid"
const PORCH_LAMP_TIER := "mid"
const PORCH_EFFICIENCY_RATE := 0.5
const OIL_KEYWORDS: Array[String] = ["煤油", "烛", "壁炉", "炉火", "篝火", "火炉", "candle", "fireplace", "kerosene", "oil_lamp"]

var indoor_tier: String = "none"
var outdoor_tier: String = "none"
var indoor_lit_count: int = 0
var outdoor_lit_count: int = 0
var total_lit_count: int = 0
var house_powered: bool = false
var main_lamp_lit: bool = false
var porch_lamp_lit: bool = false
var porch_efficiency_active: bool = false

var _electric_seconds: float = 0.0
var _oil_seconds: float = 0.0
var _electric_lamps_peak: int = 0
var _oil_lamps_peak: int = 0
var _peak_lit_count: int = 0
var _porch_seconds: float = 0.0
var _porch_burn_seconds: float = 0.0
var _porch_saved_seconds: float = 0.0
var _porch_efficiency_used: bool = false
var _peak_indoor_tier: String = "none"
var _peak_outdoor_tier: String = "none"
var _last_settlement: Dictionary = {}
var _settled_nights: Dictionary = {}


static func _max_tier(a: String, b: String) -> String:
	return a if int(TIER_RANK.get(a, 0)) >= int(TIER_RANK.get(b, 0)) else b


static func get_tier_from_blueprint(blueprint: Dictionary) -> String:
	var tags: Variant = blueprint.get("catalog_tags", null)
	if tags is Dictionary:
		var tier: Variant = (tags as Dictionary).get("light", null)
		if tier is String and TIER_RANK.has(tier):
			return tier
	var ls: Variant = blueprint.get("lightSource", null)
	if ls is Dictionary and bool((ls as Dictionary).get("enabled", false)):
		var intensity := float((ls as Dictionary).get("intensity", 0.0))
		var distance := float((ls as Dictionary).get("distance", 0.0))
		if intensity >= 2.0 or distance >= 6.0:
			return "mid"
		return "low"
	return ""


static func is_oil_source(blueprint: Dictionary) -> bool:
	var text := (str(blueprint.get("id", "")) + " " + str(blueprint.get("name", ""))).to_lower()
	for kw: String in OIL_KEYWORDS:
		if text.contains(kw.to_lower()):
			return true
	return false


func reset_state() -> void:
	indoor_tier = "none"
	outdoor_tier = "none"
	indoor_lit_count = 0
	outdoor_lit_count = 0
	total_lit_count = 0
	house_powered = false
	main_lamp_lit = false
	porch_lamp_lit = false
	porch_efficiency_active = false
	_reset_night_accounting()
	_last_settlement = {}
	_settled_nights.clear()


func _reset_night_accounting() -> void:
	_electric_seconds = 0.0
	_oil_seconds = 0.0
	_electric_lamps_peak = 0
	_oil_lamps_peak = 0
	_peak_lit_count = 0
	_porch_seconds = 0.0
	_porch_burn_seconds = 0.0
	_porch_saved_seconds = 0.0
	_porch_efficiency_used = false
	_peak_indoor_tier = "none"
	_peak_outdoor_tier = "none"


func update(
	dt: float,
	items: Array,
	placement,
	cabin,
	power_context: bool,
	breaker_power: bool,
	in_night: bool,
	dark: bool,
	allow_accounting: bool = true,
	porch_efficiency: bool = false
) -> void:
	porch_efficiency_active = porch_efficiency
	var inside_tier := "none"
	var outside_tier := "none"
	var inside_count := 0
	var outside_count := 0
	var inside_electric := 0
	var inside_oil := 0
	var outside_electric := 0
	var outside_oil := 0
	var placed_supply := false

	for item_v: Variant in items:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v
		var bp_v: Variant = item.get("blueprint", null)
		if not (bp_v is Dictionary):
			continue
		var bp: Dictionary = bp_v
		var tier := get_tier_from_blueprint(bp)
		if tier.is_empty():
			continue
		var lit := bool(item.get("isLit", true))
		if not lit:
			continue
		placed_supply = true
		var inside := _is_item_inside(item, placement, cabin)
		var oil := is_oil_source(bp)
		if inside:
			inside_tier = _max_tier(inside_tier, tier)
			inside_count += 1
			if oil:
				inside_oil += 1
			else:
				inside_electric += 1
		else:
			outside_tier = _max_tier(outside_tier, tier)
			outside_count += 1
			if oil:
				outside_oil += 1
			else:
				outside_electric += 1

	if power_context:
		house_powered = breaker_power or placed_supply
		main_lamp_lit = breaker_power
	else:
		house_powered = true
		main_lamp_lit = cabin != null and cabin.visible and int(cabin.stage) >= 1

	if main_lamp_lit:
		inside_tier = _max_tier(inside_tier, MAIN_LAMP_TIER)
		inside_count += 1
		inside_electric += 1

	var outside_electric_non_porch := outside_electric
	porch_lamp_lit = house_powered and dark and cabin != null and int(cabin.stage) >= 1
	if porch_lamp_lit:
		outside_tier = _max_tier(outside_tier, PORCH_LAMP_TIER)
		outside_count += 1
		outside_electric += 1

	indoor_tier = inside_tier
	outdoor_tier = outside_tier
	indoor_lit_count = inside_count
	outdoor_lit_count = outside_count
	total_lit_count = inside_count + outside_count

	if in_night and allow_accounting and dt > 0.0:
		var porch_rate := PORCH_EFFICIENCY_RATE if porch_efficiency_active else 1.0
		var porch_elec_contrib := porch_rate if porch_lamp_lit else 0.0
		_electric_seconds += dt * (float(inside_electric + outside_electric_non_porch) + porch_elec_contrib)
		_oil_seconds += dt * (float(inside_oil) + float(outside_oil) * porch_rate)
		_electric_lamps_peak = maxi(_electric_lamps_peak, inside_electric + outside_electric)
		_oil_lamps_peak = maxi(_oil_lamps_peak, inside_oil + outside_oil)
		_peak_lit_count = maxi(_peak_lit_count, total_lit_count)
		_peak_indoor_tier = _max_tier(_peak_indoor_tier, indoor_tier)
		_peak_outdoor_tier = _max_tier(_peak_outdoor_tier, outdoor_tier)
		if porch_lamp_lit:
			_porch_seconds += dt
			_porch_burn_seconds += dt * porch_rate
			if porch_efficiency_active:
				_porch_efficiency_used = true
				_porch_saved_seconds += dt * (1.0 - porch_rate)
		if outside_oil > 0 and porch_efficiency_active:
			_porch_efficiency_used = true
			_porch_saved_seconds += dt * float(outside_oil) * (1.0 - porch_rate)


func _is_item_inside(item: Dictionary, placement, cabin) -> bool:
	if cabin == null:
		return false
	var pos_v: Variant = item.get("position", null)
	var local := Vector3.ZERO
	if pos_v is Array and (pos_v as Array).size() >= 3:
		local = Vector3(float((pos_v as Array)[0]), float((pos_v as Array)[1]), float((pos_v as Array)[2]))
	if placement != null and placement.has_method("get_placed_node"):
		var node: Node3D = placement.get_placed_node(str(item.get("instanceId", "")))
		if node != null:
			local = node.global_position
	return cabin.is_inside(local)


func settle_night(night_day: int) -> Dictionary:
	if _settled_nights.has(night_day):
		return _last_settlement
	var electric := int(round(_electric_seconds))
	var oil := int(round(_oil_seconds))
	var porch_burn := int(round(_porch_burn_seconds))
	var porch_saved := int(round(_porch_saved_seconds))
	var summary := {
		"nightDay": night_day,
		"electricSeconds": electric,
		"oilSeconds": oil,
		"electricLamps": _electric_lamps_peak,
		"oilLamps": _oil_lamps_peak,
		"peakLitCount": _peak_lit_count,
		"porchLit": _porch_seconds > 0.5,
		"porchSeconds": int(round(_porch_seconds)),
		"porchBurnSeconds": porch_burn,
		"porchSavedSeconds": porch_saved,
		"porchEfficiency": _porch_efficiency_used,
		"indoorTier": _peak_indoor_tier,
		"outdoorTier": _peak_outdoor_tier,
		"text": _format_settlement_text(electric, oil, porch_saved),
	}
	_settled_nights[night_day] = true
	_last_settlement = summary
	_reset_night_accounting()
	night_settled.emit(summary)
	return summary


static func _format_seconds(seconds: int) -> String:
	if seconds <= 0:
		return "未点"
	if seconds < 60:
		return "%d 秒" % seconds
	var mins := floori(seconds / 60.0)
	var rem := seconds % 60
	if rem == 0:
		return "%d 分钟" % mins
	return "%d 分 %d 秒" % [mins, rem]


static func _format_settlement_text(electric_seconds: int, oil_seconds: int, porch_saved_seconds: int = 0) -> String:
	if electric_seconds <= 0 and oil_seconds <= 0:
		return "清晨结算 · 昨夜没有点灯，屋里屋外安安静静"
	var text := "清晨结算 · 昨夜耗电 %s · 耗油 %s" % [_format_seconds(electric_seconds), _format_seconds(oil_seconds)]
	if porch_saved_seconds > 0:
		text += "（门廊省油减耗 %s）" % _format_seconds(porch_saved_seconds)
	return text


func get_last_settlement() -> Dictionary:
	return _last_settlement


func get_status_text() -> String:
	var text := "光域 室内%s · 屋外%s · 亮灯 %d" % [
		str(TIER_LABELS.get(indoor_tier, "无")),
		str(TIER_LABELS.get(outdoor_tier, "无")),
		total_lit_count,
	]
	if porch_lamp_lit:
		text += "（门廊灯·省油）" if porch_efficiency_active else "（门廊灯）"
	return text


func get_night_accounting() -> Dictionary:
	return {
		"electricSeconds": _electric_seconds,
		"oilSeconds": _oil_seconds,
		"peakLitCount": _peak_lit_count,
		"porchSeconds": _porch_seconds,
		"porchBurnSeconds": _porch_burn_seconds,
		"porchSavedSeconds": _porch_saved_seconds,
		"porchEfficiency": porch_efficiency_active,
	}
