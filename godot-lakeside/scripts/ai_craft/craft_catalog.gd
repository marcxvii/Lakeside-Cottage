class_name CraftCatalog
extends RefCounted

const CATEGORY_ORDER: Array[String] = [
	"all",
	"modern_luxury",
	"festival",
	"lighting",
	"seating",
	"living",
	"decor",
	"yard",
	"lifestyle",
]

const CATEGORY_LABELS: Dictionary = {
	"all": "全部精选",
	"modern_luxury": "现代家具",
	"festival": "节日限定",
	"lighting": "暖光灯饰",
	"seating": "休憩坐卧",
	"living": "居家器物",
	"decor": "绿植墙饰",
	"yard": "雅趣院落",
	"lifestyle": "雅趣生活",
}

const CATALOG_TAG_ORDER: Array[String] = ["light", "shield", "mute", "warm", "calm"]
const CATALOG_TAG_LABELS: Dictionary = {
	"light": "光源",
	"shield": "遮蔽",
	"mute": "吸音",
	"warm": "保暖",
	"calm": "安神",
}
const CATALOG_TAG_TIER_LABELS: Dictionary = {
	"low": "弱",
	"mid": "中",
	"high": "强",
}


static func get_tag_summary(catalog_tags: Variant) -> String:
	if not (catalog_tags is Dictionary):
		return ""
	var parts: PackedStringArray = []
	for tag_id: String in CATALOG_TAG_ORDER:
		var tier: Variant = (catalog_tags as Dictionary).get(tag_id)
		if tier is String and CATALOG_TAG_TIER_LABELS.has(tier):
			parts.append("%s%s" % [str(CATALOG_TAG_LABELS[tag_id]), str(CATALOG_TAG_TIER_LABELS[tier])])
	return " ".join(parts)


static func has_valid_catalog_tags(catalog_tags: Variant) -> bool:
	if not (catalog_tags is Dictionary):
		return false
	var dict: Dictionary = catalog_tags
	for tag_id: String in CATALOG_TAG_ORDER:
		if not dict.has(tag_id):
			return false
		var tier: Variant = dict.get(tag_id)
		if tier != null and not (tier is String and ["low", "mid", "high"].has(tier)):
			return false
	return true


const PRESSED_FLOWER := "cat_pressed_flower"


const WORKSHOP := "res://assets/models/furniture/workshop/"


static func workshop_path(key: String) -> String:
	if not key.begins_with("cat_") or not key.is_valid_identifier():
		return ""
	return WORKSHOP + key.trim_prefix("cat_") + ".glb"


static func get_all_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = [
		{
			"id": "cat_window_wildflowers", "name": "窗边野花", "flowerForm": "box",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"petals": "#ffa9c7", "catalogCategory": "decor", "category": "decor",
			"tags": ["湖畔散步", "窗边花箱"], "placement": "floor",
			"boundingSize": [0.84, 0.52, 0.32],
			"quest": {"flavorText": "到晴雨湖畔的松林倒木旁摘一枝野花", "requirements": []},
			"parts": [
				{"shape":"box", "args":[0.82,0.20,0.30], "position":[0,0.10,0], "color":"#ad7043", "tex":"wood_planks"},
				{"shape":"box", "args":[0.85,0.045,0.33], "position":[0,0.185,0], "color":"#da9659", "tex":"wood_planks"},
				{"shape":"box", "args":[0.77,0.025,0.26], "position":[0,0.205,0], "color":"#42291c"},
			],
		},
		{
			"id": "cat_wildflower_vase", "name": "一枝野花", "flowerForm": "vase",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"petals": "#ffa9c7", "catalogCategory": "decor", "category": "decor",
			"tags": ["湖畔散步", "桌上花瓶"], "placement": "surface",
			"boundingSize": [0.26, 0.52, 0.26],
			"quest": {"flavorText": "把留的那枝野花插进青瓷瓶", "requirements": []},
			"parts": [
				{"shape":"cylinder", "args":[0.10,0.065,0.115,28], "position":[0,0.0575,0], "color":"#68aaa7", "roughness":0.25},
				{"shape":"cylinder", "args":[0.035,0.10,0.075,28], "position":[0,0.1525,0], "color":"#92c5bc", "roughness":0.25},
				{"shape":"cylinder", "args":[0.035,0.035,0.05,28], "position":[0,0.215,0], "color":"#92c5bc"},
				{"shape":"cylinder", "args":[0.043,0.043,0.014,28], "position":[0,0.238,0], "color":"#f4cd89"},
			],
		},
		{
			"id": PRESSED_FLOWER, "catalogId": PRESSED_FLOWER, "name": "松林压花画", "catalogCategory": "decor", "category": "decor",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"tags": ["阿远的信", "墙面挂件"], "placement": "wall", "boundingSize": [0.48, 0.62, 0.06],
			"quest": {"flavorText": "阿远把野花夹进了旧地图", "requirements": []},
			"parts": [
				{"shape":"box", "args":[0.48,0.62,0.05], "position":[0,0.31,0], "color":"#75452c", "tex":"wood_planks"},
				{"shape":"box", "args":[0.438,0.578,0.008], "position":[0,0.31,0.024], "color":"#c89249", "metalness":0.45},
				{"shape":"box", "args":[0.424,0.564,0.008], "position":[0,0.31,0.026], "color":"#fff0cf"},
			],
		},
		# ===================== 1. 暖光灯饰 (lighting) =====================
		{
			"id": "cat_floor_lamp",
			"name": "复古暖光落地灯",
			"catalog_tags": {"light": "mid", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lighting",
			"tags": ["暖光", "室内/露台"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [0.55, 1.65, 0.55],
			"quest": {
				"title": "一隅暖灯",
				"flavorText": "一盏琥珀色的灯，适合放在窗边",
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
				{"shape": "cylinder", "args": [0.22, 0.26, 0.06, 16], "position": [0.0, 0.03, 0.0], "color": "#5c4533", "roughness": 0.78, "tex": "wood_floor"},
				{"shape": "cylinder", "args": [0.15, 0.19, 0.05, 14], "position": [0.0, 0.08, 0.0], "color": "#7c6047", "roughness": 0.65, "metalness": 0.35},
				{"shape": "cylinder", "args": [0.028, 0.035, 1.24, 10], "position": [0.0, 0.72, 0.0], "color": "#6a4e36", "roughness": 0.8, "tex": "bark"},
				{"shape": "torus", "args": [0.05, 0.014, 14], "position": [0.0, 0.68, 0.0], "color": "#c49a5a", "roughness": 0.35, "metalness": 0.78},
				{"shape": "cylinder", "args": [0.02, 0.02, 0.14, 10], "position": [0.0, 1.36, 0.0], "color": "#c49a5a", "roughness": 0.35, "metalness": 0.78},
				{"shape": "cone", "args": [0.28, 0.34, 16], "position": [0.0, 1.48, 0.0], "color": "#dfd0b0", "roughness": 0.9, "emissive": "#9c682e"},
				{"shape": "sphere", "args": [0.075], "position": [0.0, 1.38, 0.0], "color": "#fff2cf", "roughness": 0.2, "emissive": "#ffbe66"},
				{"shape": "cylinder", "args": [0.04, 0.04, 0.03, 12], "position": [0.0, 1.65, 0.0], "color": "#9c7844", "roughness": 0.4, "metalness": 0.7},
			],
		},
		{
			"id": "cat_stone_fireplace",
			"name": "复古石砌小壁炉",
			"catalog_tags": {"light": "high", "shield": null, "mute": null, "warm": "high", "calm": null},
			"catalogCategory": "lighting",
			"tags": ["暖光", "壁炉氛围"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [1.3, 1.65, 0.72],
			"quest": {
				"title": "壁炉微火",
				"flavorText": "用岸边的风化石垒个壁炉，夜里好取暖",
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
				{"shape": "box", "args": [1.3, 0.14, 0.74], "position": [0.0, 0.07, 0.0], "color": "#a8a59e", "roughness": 0.94, "tex": "stone_wall"},
				{"shape": "box", "args": [0.28, 0.92, 0.62], "position": [-0.46, 0.58, -0.02], "color": "#b4b0a8", "roughness": 0.93, "tex": "stone_wall"},
				{"shape": "box", "args": [0.28, 0.92, 0.62], "position": [0.46, 0.58, -0.02], "color": "#b4b0a8", "roughness": 0.93, "tex": "stone_wall"},
				{"shape": "box", "args": [0.7, 0.9, 0.14], "position": [0.0, 0.58, -0.26], "color": "#555350", "roughness": 0.96, "tex": "stone_wall"},
				{"shape": "box", "args": [1.36, 0.13, 0.72], "position": [0.0, 1.09, 0.01], "color": "#8c6544", "roughness": 0.85, "tex": "wood_planks"},
				{"shape": "box", "args": [0.84, 0.52, 0.48], "position": [0.0, 1.4, -0.06], "color": "#aba79f", "roughness": 0.94, "tex": "stone_wall"},
				{"shape": "box", "args": [0.56, 0.04, 0.34], "position": [0.0, 0.18, 0.02], "color": "#2b2c2e", "roughness": 0.65, "metalness": 0.6},
				{"shape": "cylinder", "args": [0.055, 0.06, 0.46, 8], "position": [0.0, 0.25, 0.02], "rotation": [0.0, 0.2, PI * 0.5], "color": "#5c3d26", "roughness": 0.95, "tex": "bark"},
				{"shape": "cylinder", "args": [0.05, 0.055, 0.42, 8], "position": [0.02, 0.31, -0.02], "rotation": [0.0, -0.35, PI * 0.5], "color": "#4c3220", "roughness": 0.95, "tex": "bark"},
				{"shape": "cone", "args": [0.13, 0.28, 8], "position": [0.0, 0.42, 0.02], "color": "#ff8a2b", "roughness": 0.3, "emissive": "#ff6414"},
				{"shape": "sphere", "args": [0.1], "position": [-0.08, 0.34, 0.05], "color": "#ffaa44", "roughness": 0.3, "emissive": "#ff7b1c"},
			],
		},
		{
			"id": "cat_brass_lantern",
			"name": "黄铜煤油露营灯",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lighting",
			"tags": ["暖光", "桌面/地面"],
			"category": "lighting",
			"placement": "surface",
			"boundingSize": [0.26, 0.42, 0.26],
			"quest": {
				"title": "提灯夜话",
				"flavorText": "黄铜提灯，放在茶几或露台上都合适",
				"requirements": [
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边废弃船屋"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffbe64",
				"intensity": 1.8,
				"distance": 6.5,
				"position": [0.0, 0.22, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.11, 0.125, 0.08, 16], "position": [0.0, 0.04, 0.0], "color": "#b88d48", "roughness": 0.34, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.08, 0.095, 0.04, 14], "position": [0.0, 0.10, 0.0], "color": "#8f6a34", "roughness": 0.42, "metalness": 0.78},
				{"shape": "cylinder", "args": [0.075, 0.075, 0.18, 14], "position": [0.0, 0.21, 0.0], "color": "#e2f2fc", "roughness": 0.12, "opacity": 0.45},
				{"shape": "cone", "args": [0.028, 0.075, 10], "position": [0.0, 0.18, 0.0], "color": "#ffcf6e", "roughness": 0.2, "emissive": "#ff9e36"},
				{"shape": "cylinder", "args": [0.012, 0.012, 0.20, 8], "position": [-0.095, 0.21, 0.0], "color": "#a87e3e", "roughness": 0.36, "metalness": 0.8},
				{"shape": "cylinder", "args": [0.012, 0.012, 0.20, 8], "position": [0.095, 0.21, 0.0], "color": "#a87e3e", "roughness": 0.36, "metalness": 0.8},
				{"shape": "cone", "args": [0.12, 0.07, 16], "position": [0.0, 0.33, 0.0], "color": "#b88d48", "roughness": 0.34, "metalness": 0.82},
				{"shape": "torus", "args": [0.045, 0.009, 12], "position": [0.0, 0.39, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#c9a15c", "roughness": 0.3, "metalness": 0.85},
			],
		},
		{
			"id": "cat_candle_cluster",
			"name": "复古蜂蜡烛台组",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lighting",
			"tags": ["暖光", "桌面软装"],
			"category": "lighting",
			"placement": "surface",
			"boundingSize": [0.36, 0.32, 0.28],
			"quest": {
				"title": "摇曳烛影",
				"flavorText": "木托盘里立着三支蜂蜡烛",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "树林废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffbc60",
				"intensity": 1.4,
				"distance": 5.0,
				"position": [0.0, 0.26, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.16, 0.17, 0.025, 16], "position": [0.0, 0.013, 0.0], "color": "#7a5838", "roughness": 0.82, "tex": "wood_floor"},
				{"shape": "cylinder", "args": [0.036, 0.038, 0.22, 12], "position": [-0.05, 0.13, -0.02], "color": "#f2e5c6", "roughness": 0.72},
				{"shape": "cylinder", "args": [0.034, 0.036, 0.16, 12], "position": [0.06, 0.10, 0.03], "color": "#ebdbb5", "roughness": 0.72},
				{"shape": "cylinder", "args": [0.032, 0.034, 0.12, 12], "position": [-0.01, 0.08, 0.07], "color": "#f5ebd2", "roughness": 0.72},
				{"shape": "cone", "args": [0.014, 0.048, 8], "position": [-0.05, 0.26, -0.02], "color": "#ffcf66", "roughness": 0.2, "emissive": "#ffa233"},
				{"shape": "cone", "args": [0.013, 0.042, 8], "position": [0.06, 0.20, 0.03], "color": "#ffcf66", "roughness": 0.2, "emissive": "#ffa233"},
				{"shape": "cone", "args": [0.012, 0.038, 8], "position": [-0.01, 0.16, 0.07], "color": "#ffcf66", "roughness": 0.2, "emissive": "#ffa233"},
			],
		},
		{
			"id": "cat_wall_sconce",
			"name": "壁挂黄铜煤油壁灯",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lighting",
			"tags": ["暖光开关", "墙面挂件"],
			"category": "lighting",
			"placement": "wall",
			"boundingSize": [0.24, 0.42, 0.26],
			"quest": {
				"title": "墙畔暖光",
				"flavorText": "装在墙上，刚好照亮一幅画",
				"requirements": [
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边废弃船屋"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffbc62",
				"intensity": 2.0,
				"distance": 7.0,
				"position": [0.0, 0.24, 0.18],
			},
			"parts": [
				{"shape": "box", "args": [0.14, 0.28, 0.03], "position": [0.0, 0.20, 0.015], "color": "#6b4a2e", "roughness": 0.82, "tex": "wood_planks"},
				{"shape": "box", "args": [0.04, 0.04, 0.16], "position": [0.0, 0.16, 0.10], "color": "#b58b48", "roughness": 0.34, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.065, 0.075, 0.04, 12], "position": [0.0, 0.17, 0.17], "color": "#b58b48", "roughness": 0.34, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.055, 0.055, 0.16, 12], "position": [0.0, 0.26, 0.17], "color": "#e4f2fc", "roughness": 0.14, "opacity": 0.48},
				{"shape": "sphere", "args": [0.036], "position": [0.0, 0.24, 0.17], "color": "#fff0c4", "roughness": 0.2, "emissive": "#ffb44d"},
			],
		},
		{
			"id": "cat_wood_chandelier",
			"name": "暖光木环星空吊灯",
			"catalog_tags": {"light": "mid", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lighting",
			"tags": ["暖光开关", "天花板吊灯"],
			"category": "lighting",
			"placement": "ceiling",
			"boundingSize": [0.88, 0.62, 0.88],
			"quest": {
				"title": "穹顶星灯",
				"flavorText": "灯罩用细木条编成，光从缝里透出来",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "copper_wire", "count": 2, "locationHint": "树林废弃发电机棚"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边废弃船屋"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffc675",
				"intensity": 3.0,
				"distance": 11.0,
				"position": [0.0, 0.16, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.08, 0.08, 0.04, 12], "position": [0.0, 0.60, 0.0], "color": "#5c422c", "roughness": 0.8},
				{"shape": "cylinder", "args": [0.015, 0.015, 0.42, 8], "position": [0.0, 0.39, 0.0], "color": "#383430", "roughness": 0.6, "metalness": 0.6},
				{"shape": "torus", "args": [0.38, 0.038, 20], "position": [0.0, 0.18, 0.0], "color": "#87603e", "roughness": 0.8, "tex": "wood_planks"},
				{"shape": "sphere", "args": [0.055], "position": [0.38, 0.14, 0.0], "color": "#fff2cc", "roughness": 0.2, "emissive": "#ffb854"},
				{"shape": "sphere", "args": [0.055], "position": [-0.38, 0.14, 0.0], "color": "#fff2cc", "roughness": 0.2, "emissive": "#ffb854"},
				{"shape": "sphere", "args": [0.055], "position": [0.0, 0.14, 0.38], "color": "#fff2cc", "roughness": 0.2, "emissive": "#ffb854"},
				{"shape": "sphere", "args": [0.055], "position": [0.0, 0.14, -0.38], "color": "#fff2cc", "roughness": 0.2, "emissive": "#ffb854"},
			],
		},
		{
			"id": "cat_bottle_lamp",
			"name": "玻璃漂流瓶暖光灯",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lighting",
			"tags": ["暖光开关", "海滨软装"],
			"category": "lighting",
			"placement": "surface",
			"boundingSize": [0.22, 0.36, 0.22],
			"quest": {
				"title": "星瓶微光",
				"flavorText": "把铜丝灯串装进捡来的旧玻璃瓶",
				"requirements": [
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边废弃船屋"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "树林废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffd182",
				"intensity": 1.35,
				"distance": 4.8,
				"position": [0.0, 0.16, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.085, 0.09, 0.22, 14], "position": [0.0, 0.11, 0.0], "color": "#bfe6f2", "roughness": 0.12, "opacity": 0.44},
				{"shape": "cylinder", "args": [0.036, 0.055, 0.09, 12], "position": [0.0, 0.26, 0.0], "color": "#bfe6f2", "roughness": 0.12, "opacity": 0.46},
				{"shape": "cylinder", "args": [0.032, 0.028, 0.05, 10], "position": [0.0, 0.32, 0.0], "color": "#9e774c", "roughness": 0.88},
				{"shape": "sphere", "args": [0.024], "position": [0.0, 0.12, 0.0], "color": "#fff2c2", "roughness": 0.2, "emissive": "#ffbc52"},
				{"shape": "sphere", "args": [0.018], "position": [0.035, 0.17, 0.02], "color": "#fff2c2", "roughness": 0.2, "emissive": "#ffbc52"},
				{"shape": "sphere", "args": [0.018], "position": [-0.03, 0.08, -0.02], "color": "#fff2c2", "roughness": 0.2, "emissive": "#ffbc52"},
			],
		},

		# ===================== 2. 休憩坐卧 (seating) =====================
		{
			"id": "cat_rocking_chair",
			"name": "靠窗木摇椅",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "mid"},
			"catalogCategory": "seating",
			"tags": ["可坐下摇曳", "观景"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [0.78, 1.05, 0.96],
			"quest": {
				"title": "观湖摇椅",
				"flavorText": "把摇椅搬到窗边，坐下就能看湖",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.06, 0.06, 0.96], "position": [-0.31, 0.05, 0.0], "color": "#7a5738", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [0.06, 0.06, 0.96], "position": [0.31, 0.05, 0.0], "color": "#7a5738", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "cylinder", "args": [0.028, 0.03, 0.42, 8], "position": [-0.3, 0.27, 0.24], "color": "#8a6442", "roughness": 0.85, "tex": "bark"},
				{"shape": "cylinder", "args": [0.028, 0.03, 0.42, 8], "position": [0.3, 0.27, 0.24], "color": "#8a6442", "roughness": 0.85, "tex": "bark"},
				{"shape": "cylinder", "args": [0.028, 0.03, 0.4, 8], "position": [-0.3, 0.26, -0.24], "color": "#8a6442", "roughness": 0.85, "tex": "bark"},
				{"shape": "cylinder", "args": [0.028, 0.03, 0.4, 8], "position": [0.3, 0.26, -0.24], "color": "#8a6442", "roughness": 0.85, "tex": "bark"},
				{"shape": "box", "args": [0.68, 0.06, 0.6], "position": [0.0, 0.47, 0.0], "color": "#946d49", "roughness": 0.84, "tex": "wood_floor"},
				{"shape": "box", "args": [0.58, 0.07, 0.52], "position": [0.0, 0.53, 0.01], "color": "#b09e82", "roughness": 0.96},
				{"shape": "box", "args": [0.08, 0.05, 0.56], "position": [-0.32, 0.72, 0.02], "color": "#8a6442", "roughness": 0.85, "tex": "wood_planks"},
				{"shape": "box", "args": [0.08, 0.05, 0.56], "position": [0.32, 0.72, 0.02], "color": "#8a6442", "roughness": 0.85, "tex": "wood_planks"},
				{"shape": "box", "args": [0.64, 0.58, 0.06], "position": [0.0, 0.78, -0.28], "rotation": [-0.16, 0.0, 0.0], "color": "#8a6442", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [0.52, 0.42, 0.07], "position": [0.0, 0.79, -0.22], "rotation": [-0.16, 0.0, 0.0], "color": "#9e8f76", "roughness": 0.95},
			],
		},
		{
			"id": "cat_cozy_sofa",
			"name": "棉麻双人暖沙发",
			"catalog_tags": {"light": null, "shield": null, "mute": "mid", "warm": null, "calm": "low"},
			"catalogCategory": "seating",
			"tags": ["可坐下", "客厅核心"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.72, 0.86, 0.86],
			"quest": {
				"title": "柔软港湾",
				"flavorText": "沙发上搭了条流苏毯，够两个人坐",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 3, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.66, 0.14, 0.80], "position": [0.0, 0.22, 0.0], "color": "#805c3c", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "box", "args": [0.08, 0.16, 0.08], "position": [-0.74, 0.08, -0.32], "color": "#5e4128", "roughness": 0.88},
				{"shape": "box", "args": [0.08, 0.16, 0.08], "position": [0.74, 0.08, -0.32], "color": "#5e4128", "roughness": 0.88},
				{"shape": "box", "args": [0.08, 0.16, 0.08], "position": [-0.74, 0.08, 0.32], "color": "#5e4128", "roughness": 0.88},
				{"shape": "box", "args": [0.08, 0.16, 0.08], "position": [0.74, 0.08, 0.32], "color": "#5e4128", "roughness": 0.88},
				{"shape": "box", "args": [0.74, 0.18, 0.72], "position": [-0.39, 0.38, 0.03], "color": "#c9bca4", "roughness": 0.96},
				{"shape": "box", "args": [0.74, 0.18, 0.72], "position": [0.39, 0.38, 0.03], "color": "#c9bca4", "roughness": 0.96},
				{"shape": "box", "args": [1.58, 0.44, 0.18], "position": [0.0, 0.62, -0.31], "rotation": [-0.1, 0.0, 0.0], "color": "#bfb197", "roughness": 0.96},
				{"shape": "box", "args": [0.16, 0.36, 0.78], "position": [-0.79, 0.46, 0.0], "color": "#b5a68b", "roughness": 0.95},
				{"shape": "box", "args": [0.16, 0.36, 0.78], "position": [0.79, 0.46, 0.0], "color": "#b5a68b", "roughness": 0.95},
				{"shape": "box", "args": [0.34, 0.30, 0.12], "position": [-0.52, 0.58, -0.15], "rotation": [-0.18, 0.25, 0.06], "color": "#a85d44", "roughness": 0.95},
				{"shape": "box", "args": [0.32, 0.28, 0.12], "position": [0.50, 0.57, -0.15], "rotation": [-0.18, -0.22, -0.05], "color": "#5d7a6e", "roughness": 0.95},
			],
		},
		{
			"id": "cat_pine_bed",
			"name": "松木暖被单人床",
			"catalog_tags": {"light": null, "shield": null, "mute": "low", "warm": null, "calm": "low"},
			"catalogCategory": "seating",
			"tags": ["可躺下", "卧室"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.15, 0.86, 2.05],
			"quest": {
				"title": "安眠之榻",
				"flavorText": "松木床架配麻布被褥，夜里能睡到天亮",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 3, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.12, 0.14, 2.02], "position": [0.0, 0.28, 0.0], "color": "#876140", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [1.14, 0.82, 0.09], "position": [0.0, 0.45, -0.98], "color": "#785436", "roughness": 0.88, "tex": "wood_planks"},
				{"shape": "box", "args": [1.14, 0.44, 0.08], "position": [0.0, 0.24, 0.98], "color": "#785436", "roughness": 0.88, "tex": "wood_planks"},
				{"shape": "box", "args": [0.09, 0.22, 0.09], "position": [-0.5, 0.11, -0.94], "color": "#5d4028", "roughness": 0.9},
				{"shape": "box", "args": [0.09, 0.22, 0.09], "position": [0.5, 0.11, -0.94], "color": "#5d4028", "roughness": 0.9},
				{"shape": "box", "args": [0.09, 0.22, 0.09], "position": [-0.5, 0.11, 0.94], "color": "#5d4028", "roughness": 0.9},
				{"shape": "box", "args": [0.09, 0.22, 0.09], "position": [0.5, 0.11, 0.94], "color": "#5d4028", "roughness": 0.9},
				{"shape": "box", "args": [1.02, 0.18, 1.88], "position": [0.0, 0.44, 0.0], "color": "#d8cebd", "roughness": 0.96},
				{"shape": "box", "args": [1.04, 0.1, 1.25], "position": [0.0, 0.55, 0.3], "color": "#6b8070", "roughness": 0.95},
				{"shape": "box", "args": [0.68, 0.13, 0.38], "position": [0.0, 0.58, -0.68], "color": "#e8dfd0", "roughness": 0.95},
			],
		},
		{
			"id": "cat_deck_lounger",
			"name": "露台户外木躺椅",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "seating",
			"tags": ["可躺下", "露台/阳光房"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [0.76, 0.78, 1.75],
			"quest": {
				"title": "日光小憩",
				"flavorText": "靠背微斜，适合放在露台上",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.70, 0.06, 1.15], "position": [0.0, 0.34, 0.26], "color": "#9a724c", "roughness": 0.84, "tex": "wood_floor"},
				{"shape": "box", "args": [0.70, 0.06, 0.68], "position": [0.0, 0.52, -0.56], "rotation": [0.52, 0.0, 0.0], "color": "#9a724c", "roughness": 0.84, "tex": "wood_floor"},
				{"shape": "box", "args": [0.62, 0.07, 1.08], "position": [0.0, 0.40, 0.26], "color": "#d6ccb8", "roughness": 0.95},
				{"shape": "box", "args": [0.62, 0.07, 0.62], "position": [0.0, 0.57, -0.54], "rotation": [0.52, 0.0, 0.0], "color": "#d6ccb8", "roughness": 0.95},
				{"shape": "box", "args": [0.46, 0.09, 0.22], "position": [0.0, 0.74, -0.74], "rotation": [0.48, 0.0, 0.0], "color": "#b87a52", "roughness": 0.96},
				{"shape": "box", "args": [0.07, 0.32, 0.07], "position": [-0.30, 0.16, 0.72], "color": "#6e4d30", "roughness": 0.88},
				{"shape": "box", "args": [0.07, 0.32, 0.07], "position": [0.30, 0.16, 0.72], "color": "#6e4d30", "roughness": 0.88},
				{"shape": "box", "args": [0.07, 0.32, 0.07], "position": [-0.30, 0.16, -0.25], "color": "#6e4d30", "roughness": 0.88},
				{"shape": "box", "args": [0.07, 0.32, 0.07], "position": [0.30, 0.16, -0.25], "color": "#6e4d30", "roughness": 0.88},
			],
		},
		{
			"id": "cat_window_bench",
			"name": "飘窗软垫木长凳",
			"catalog_tags": {"light": null, "shield": null, "mute": "low", "warm": null, "calm": "low"},
			"catalogCategory": "seating",
			"tags": ["可坐下", "落地窗绝配"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.56, 0.56, 0.54],
			"quest": {
				"title": "窗前长凳",
				"flavorText": "放在窗下，坐着也能看水面",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.52, 0.07, 0.50], "position": [0.0, 0.42, 0.0], "color": "#946c47", "roughness": 0.82, "tex": "wood_floor"},
				{"shape": "box", "args": [1.44, 0.09, 0.46], "position": [0.0, 0.50, 0.0], "color": "#d6cab5", "roughness": 0.96},
				{"shape": "box", "args": [0.28, 0.20, 0.12], "position": [-0.52, 0.60, -0.10], "rotation": [-0.2, 0.2, 0.0], "color": "#a86246", "roughness": 0.95},
				{"shape": "box", "args": [0.28, 0.20, 0.12], "position": [0.52, 0.60, -0.10], "rotation": [-0.2, -0.2, 0.0], "color": "#5f7a6c", "roughness": 0.95},
				{"shape": "box", "args": [0.08, 0.40, 0.42], "position": [-0.66, 0.20, 0.0], "color": "#745032", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [0.08, 0.40, 0.42], "position": [0.66, 0.20, 0.0], "color": "#745032", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [1.28, 0.05, 0.34], "position": [0.0, 0.14, 0.0], "color": "#7d5838", "roughness": 0.86, "tex": "wood_planks"},
			],
		},
		{
			"id": "cat_hanging_chair",
			"name": "户外藤编吊篮椅",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "seating",
			"tags": ["可坐下摇曳", "露台/阳光房"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.05, 1.88, 1.05],
			"quest": {
				"title": "云端轻晃",
				"flavorText": "藤篮里铺了厚坐垫",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
				],
			},
			"parts": [
				{"shape": "torus", "args": [0.46, 0.035, 16], "position": [0.0, 0.04, 0.0], "color": "#3d3b38", "roughness": 0.55, "metalness": 0.65},
				{"shape": "cylinder", "args": [0.035, 0.04, 1.72, 10], "position": [0.0, 0.90, -0.44], "color": "#3d3b38", "roughness": 0.55, "metalness": 0.65},
				{"shape": "box", "args": [0.07, 0.07, 0.56], "position": [0.0, 1.76, -0.18], "color": "#3d3b38", "roughness": 0.55, "metalness": 0.65},
				{"shape": "cylinder", "args": [0.015, 0.015, 0.36, 8], "position": [0.0, 1.56, 0.06], "color": "#8a785c", "roughness": 0.6, "metalness": 0.5},
				{"shape": "sphere", "args": [0.48], "position": [0.0, 0.94, 0.06], "color": "#a88358", "roughness": 0.88, "tex": "wood_planks"},
				{"shape": "sphere", "args": [0.40], "position": [0.0, 0.90, 0.14], "color": "#dfd4c2", "roughness": 0.96},
				{"shape": "box", "args": [0.34, 0.28, 0.12], "position": [0.0, 0.98, -0.02], "color": "#b86b4c", "roughness": 0.95},
			],
		},

		# ===================== 3. 居家器物 (living) =====================
		{
			"id": "cat_lake_desk",
			"name": "湖景木书桌",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "living",
			"tags": ["自带桌灯", "可摆桌面物"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.4, 0.82, 0.74],
			"quest": {
				"title": "临湖书案",
				"flavorText": "松木书桌上留着一盏油灯和几本笔记",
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
				{"shape": "box", "args": [1.38, 0.07, 0.72], "position": [0.0, 0.75, 0.0], "color": "#9c744e", "roughness": 0.82, "tex": "wood_floor"},
				{"shape": "box", "args": [0.07, 0.72, 0.07], "position": [-0.6, 0.36, -0.28], "color": "#6e4e32", "roughness": 0.88},
				{"shape": "box", "args": [0.07, 0.72, 0.07], "position": [0.6, 0.36, -0.28], "color": "#6e4e32", "roughness": 0.88},
				{"shape": "box", "args": [0.07, 0.72, 0.07], "position": [-0.6, 0.36, 0.28], "color": "#6e4e32", "roughness": 0.88},
				{"shape": "box", "args": [0.07, 0.72, 0.07], "position": [0.6, 0.36, 0.28], "color": "#6e4e32", "roughness": 0.88},
				{"shape": "box", "args": [0.48, 0.16, 0.56], "position": [-0.34, 0.62, 0.0], "color": "#7d5a3b", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "sphere", "args": [0.025], "position": [-0.34, 0.62, 0.3], "color": "#c49b56", "roughness": 0.35, "metalness": 0.8},
				{"shape": "box", "args": [0.26, 0.035, 0.19], "position": [-0.12, 0.805, 0.06], "rotation": [0.0, 0.18, 0.0], "color": "#8f6c52", "roughness": 0.9},
				{"shape": "cylinder", "args": [0.07, 0.08, 0.04, 12], "position": [0.42, 0.805, -0.14], "color": "#4e4842", "roughness": 0.5, "metalness": 0.65},
				{"shape": "cylinder", "args": [0.055, 0.06, 0.17, 12], "position": [0.42, 0.91, -0.14], "color": "#d9ecfa", "roughness": 0.15, "opacity": 0.55},
				{"shape": "sphere", "args": [0.038], "position": [0.42, 0.89, -0.14], "color": "#ffe6ad", "roughness": 0.2, "emissive": "#ffba52"},
			],
		},
		{
			"id": "cat_bookshelf",
			"name": "手作原木书架",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "living",
			"tags": ["书香收纳"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.15, 1.72, 0.38],
			"quest": {
				"title": "满架书香",
				"flavorText": "给旧书和陶罐腾个地方",
				"requirements": [
					{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.06, 1.68, 0.36], "position": [-0.54, 0.84, 0.0], "color": "#87603e", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "box", "args": [0.06, 1.68, 0.36], "position": [0.54, 0.84, 0.0], "color": "#87603e", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "box", "args": [1.08, 1.66, 0.03], "position": [0.0, 0.84, -0.17], "color": "#6e4c30", "roughness": 0.88, "tex": "wood_planks"},
				{"shape": "box", "args": [1.14, 0.05, 0.36], "position": [0.0, 0.06, 0.0], "color": "#946b46", "roughness": 0.84, "tex": "wood_floor"},
				{"shape": "box", "args": [1.06, 0.04, 0.34], "position": [0.0, 0.56, 0.0], "color": "#946b46", "roughness": 0.84, "tex": "wood_floor"},
				{"shape": "box", "args": [1.06, 0.04, 0.34], "position": [0.0, 1.08, 0.0], "color": "#946b46", "roughness": 0.84, "tex": "wood_floor"},
				{"shape": "box", "args": [1.14, 0.05, 0.38], "position": [0.0, 1.66, 0.0], "color": "#946b46", "roughness": 0.84, "tex": "wood_floor"},
				{"shape": "box", "args": [0.18, 0.26, 0.22], "position": [-0.32, 1.23, 0.02], "color": "#8f4a3c", "roughness": 0.9},
				{"shape": "box", "args": [0.14, 0.24, 0.21], "position": [-0.14, 1.22, 0.02], "color": "#4f6d63", "roughness": 0.9},
				{"shape": "box", "args": [0.16, 0.28, 0.22], "position": [0.03, 1.24, 0.02], "color": "#b88d4f", "roughness": 0.9},
				{"shape": "box", "args": [0.22, 0.25, 0.22], "position": [-0.22, 0.71, 0.02], "color": "#58687a", "roughness": 0.9},
				{"shape": "cylinder", "args": [0.08, 0.06, 0.14, 10], "position": [0.30, 1.17, 0.02], "color": "#b37352", "roughness": 0.85},
				{"shape": "sphere", "args": [0.11], "position": [0.30, 1.30, 0.02], "color": "#4b7a4c", "roughness": 0.88},
			],
		},
		{
			"id": "cat_tea_table",
			"name": "湖畔暖茶矮几",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "living",
			"tags": ["茶具套装", "可摆桌面物"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.05, 0.56, 0.68],
			"quest": {
				"title": "窗前茶歇",
				"flavorText": "矮茶几上摆着一把陶壶",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.02, 0.06, 0.64], "position": [0.0, 0.40, 0.0], "color": "#9c734e", "roughness": 0.78, "tex": "wood_floor"},
				{"shape": "box", "args": [0.07, 0.38, 0.07], "position": [-0.42, 0.19, -0.24], "color": "#6e4c2e", "roughness": 0.86},
				{"shape": "box", "args": [0.07, 0.38, 0.07], "position": [0.42, 0.19, -0.24], "color": "#6e4c2e", "roughness": 0.86},
				{"shape": "box", "args": [0.07, 0.38, 0.07], "position": [-0.42, 0.19, 0.24], "color": "#6e4c2e", "roughness": 0.86},
				{"shape": "box", "args": [0.07, 0.38, 0.07], "position": [0.42, 0.19, 0.24], "color": "#6e4c2e", "roughness": 0.86},
				{"shape": "box", "args": [0.42, 0.02, 0.28], "position": [-0.06, 0.44, 0.0], "color": "#69482e", "roughness": 0.84},
				{"shape": "sphere", "args": [0.085], "position": [-0.12, 0.51, -0.02], "color": "#945a41", "roughness": 0.72},
				{"shape": "cylinder", "args": [0.036, 0.03, 0.065, 10], "position": [0.08, 0.48, 0.04], "color": "#dfd4c3", "roughness": 0.6},
				{"shape": "cylinder", "args": [0.036, 0.03, 0.065, 10], "position": [0.22, 0.47, -0.06], "color": "#dfd4c3", "roughness": 0.6},
			],
		},
		{
			"id": "cat_coffee_bar",
			"name": "手冲咖啡木吧台角",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "mid"},
			"catalogCategory": "living",
			"tags": ["咖啡角", "可摆桌面物"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.18, 1.12, 0.56],
			"quest": {
				"title": "晨间手冲",
				"flavorText": "在屋角留个冲咖啡的地方",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边废弃船屋"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.14, 0.86, 0.50], "position": [0.0, 0.43, 0.0], "color": "#7c5838", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "box", "args": [1.20, 0.06, 0.56], "position": [0.0, 0.89, 0.0], "color": "#a87e54", "roughness": 0.76, "tex": "wood_floor"},
				{"shape": "cylinder", "args": [0.042, 0.065, 0.14, 12], "position": [-0.30, 0.99, 0.0], "color": "#b88a4c", "roughness": 0.34, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.055, 0.062, 0.13, 12], "position": [-0.04, 0.985, 0.02], "color": "#d6ecf8", "roughness": 0.14, "opacity": 0.55},
				{"shape": "cone", "args": [0.062, 0.075, 12], "position": [-0.04, 1.07, 0.02], "rotation": [PI, 0.0, 0.0], "color": "#e5dfd4", "roughness": 0.55},
				{"shape": "cylinder", "args": [0.048, 0.048, 0.13, 12], "position": [0.24, 0.985, -0.04], "color": "#4f4339", "roughness": 0.78},
				{"shape": "cylinder", "args": [0.045, 0.045, 0.11, 12], "position": [0.38, 0.975, -0.02], "color": "#8c5c42", "roughness": 0.78},
				{"shape": "cylinder", "args": [0.038, 0.032, 0.075, 10], "position": [0.16, 0.96, 0.12], "color": "#ede5d8", "roughness": 0.5},
			],
		},
		{
			"id": "cat_vintage_cabinet",
			"name": "复古红木五斗柜",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "living",
			"tags": ["精致收纳", "可摆桌面物"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [0.96, 1.08, 0.48],
			"quest": {
				"title": "旧时光斗柜",
				"flavorText": "红木五斗柜，配黄铜拉手",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.92, 0.94, 0.44], "position": [0.0, 0.56, 0.0], "color": "#7c4c34", "roughness": 0.80, "tex": "wood_planks"},
				{"shape": "box", "args": [0.98, 0.05, 0.48], "position": [0.0, 1.05, 0.0], "color": "#8c563a", "roughness": 0.76, "tex": "wood_floor"},
				{"shape": "box", "args": [0.07, 0.12, 0.07], "position": [-0.39, 0.06, -0.16], "color": "#543222", "roughness": 0.85},
				{"shape": "box", "args": [0.07, 0.12, 0.07], "position": [0.39, 0.06, -0.16], "color": "#543222", "roughness": 0.85},
				{"shape": "box", "args": [0.07, 0.12, 0.07], "position": [-0.39, 0.06, 0.16], "color": "#543222", "roughness": 0.85},
				{"shape": "box", "args": [0.07, 0.12, 0.07], "position": [0.39, 0.06, 0.16], "color": "#543222", "roughness": 0.85},
				{"shape": "box", "args": [0.80, 0.22, 0.03], "position": [0.0, 0.86, 0.225], "color": "#6b3f2a", "roughness": 0.78},
				{"shape": "box", "args": [0.80, 0.22, 0.03], "position": [0.0, 0.58, 0.225], "color": "#6b3f2a", "roughness": 0.78},
				{"shape": "box", "args": [0.80, 0.22, 0.03], "position": [0.0, 0.30, 0.225], "color": "#6b3f2a", "roughness": 0.78},
				{"shape": "sphere", "args": [0.022], "position": [-0.18, 0.86, 0.25], "color": "#d4ae62", "roughness": 0.32, "metalness": 0.85},
				{"shape": "sphere", "args": [0.022], "position": [0.18, 0.86, 0.25], "color": "#d4ae62", "roughness": 0.32, "metalness": 0.85},
				{"shape": "sphere", "args": [0.022], "position": [0.0, 0.58, 0.25], "color": "#d4ae62", "roughness": 0.32, "metalness": 0.85},
				{"shape": "sphere", "args": [0.022], "position": [0.0, 0.30, 0.25], "color": "#d4ae62", "roughness": 0.32, "metalness": 0.85},
			],
		},
		{
			"id": "cat_dining_table",
			"name": "实木双人暖餐桌",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "living",
			"tags": ["烟火餐具", "可摆桌面物"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.32, 0.84, 0.88],
			"quest": {
				"title": "一蔬一饭",
				"flavorText": "松木餐桌上铺了条亚麻桌旗",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.30, 0.07, 0.86], "position": [0.0, 0.74, 0.0], "color": "#9c744e", "roughness": 0.80, "tex": "wood_floor"},
				{"shape": "box", "args": [0.08, 0.71, 0.08], "position": [-0.54, 0.355, -0.34], "color": "#6e4d30", "roughness": 0.86},
				{"shape": "box", "args": [0.08, 0.71, 0.08], "position": [0.54, 0.355, -0.34], "color": "#6e4d30", "roughness": 0.86},
				{"shape": "box", "args": [0.08, 0.71, 0.08], "position": [-0.54, 0.355, 0.34], "color": "#6e4d30", "roughness": 0.86},
				{"shape": "box", "args": [0.08, 0.71, 0.08], "position": [0.54, 0.355, 0.34], "color": "#6e4d30", "roughness": 0.86},
				{"shape": "box", "args": [0.36, 0.015, 0.88], "position": [0.0, 0.78, 0.0], "color": "#d8ccb6", "roughness": 0.96},
				{"shape": "cylinder", "args": [0.12, 0.10, 0.025, 14], "position": [-0.36, 0.79, 0.0], "color": "#ebe3d5", "roughness": 0.55},
				{"shape": "cylinder", "args": [0.12, 0.10, 0.025, 14], "position": [0.36, 0.79, 0.0], "color": "#ebe3d5", "roughness": 0.55},
				{"shape": "cylinder", "args": [0.055, 0.04, 0.09, 10], "position": [0.0, 0.83, -0.05], "color": "#a86b4a", "roughness": 0.75},
				{"shape": "sphere", "args": [0.085], "position": [0.0, 0.92, -0.05], "color": "#4f804c", "roughness": 0.85},
			],
		},

		# ===================== 4. 绿植墙饰 (decor) =====================
		{
			"id": "cat_potted_plant",
			"name": "室内陶盆绿植",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "decor",
			"tags": ["绿意生机", "室内/阳光房"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.62, 1.12, 0.62],
			"quest": {
				"title": "一抹新绿",
				"flavorText": "用赤陶盆把林子里的绿意带回家",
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
			"id": "cat_woven_rug",
			"name": "手工编织暖绒地毯",
			"catalog_tags": {"light": null, "shield": null, "mute": "mid", "warm": null, "calm": null},
			"catalogCategory": "decor",
			"tags": ["可躺下休息", "不挡路"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [2.2, 0.04, 1.5],
			"quest": {
				"title": "脚下暖意",
				"flavorText": "用粗麻布织张地毯，铺在床边",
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
		{
			"id": "cat_herb_planter",
			"name": "香草与多肉木花箱",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "decor",
			"tags": ["绿意生机", "室内/露台/院落"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [1.05, 0.58, 0.38],
			"quest": {
				"title": "窗台香草园",
				"flavorText": "杉木花箱里种了迷迭香和薰衣草",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.02, 0.30, 0.34], "position": [0.0, 0.18, 0.0], "color": "#946c47", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [0.94, 0.06, 0.26], "position": [0.0, 0.32, 0.0], "color": "#453324", "roughness": 0.98},
				{"shape": "sphere", "args": [0.13], "position": [-0.32, 0.42, 0.0], "color": "#4d7d47", "roughness": 0.86},
				{"shape": "sphere", "args": [0.15], "position": [-0.08, 0.45, 0.02], "color": "#3d6e3f", "roughness": 0.86},
				{"shape": "sphere", "args": [0.14], "position": [0.18, 0.43, -0.02], "color": "#588c50", "roughness": 0.86},
				{"shape": "sphere", "args": [0.12], "position": [0.36, 0.40, 0.02], "color": "#477544", "roughness": 0.86},
				{"shape": "sphere", "args": [0.045], "position": [-0.32, 0.54, 0.02], "color": "#c9a0dc", "roughness": 0.78},
				{"shape": "sphere", "args": [0.042], "position": [0.18, 0.55, 0.02], "color": "#f2cf68", "roughness": 0.78},
				{"shape": "sphere", "args": [0.040], "position": [0.35, 0.51, -0.01], "color": "#e88a78", "roughness": 0.78},
			],
		},
		{
			"id": "cat_wall_painting",
			"name": "挂壁湖山油画框",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "decor",
			"tags": ["墙面挂件", "艺术软装"],
			"category": "decor",
			"placement": "wall",
			"boundingSize": [0.92, 0.68, 0.08],
			"quest": {
				"title": "画中湖山",
				"flavorText": "把浮木磨平，做个相框挂在墙上",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.92, 0.68, 0.045], "position": [0.0, 0.34, 0.0], "color": "#6b4a2e", "roughness": 0.82, "tex": "wood_planks"},
				{"shape": "box", "args": [0.80, 0.56, 0.052], "position": [0.0, 0.34, 0.004], "color": "#dce7ef", "roughness": 0.92},
				{"shape": "box", "args": [0.80, 0.22, 0.055], "position": [0.0, 0.17, 0.006], "color": "#587d8c", "roughness": 0.88},
				{"shape": "prism", "args": [0.42, 0.26, 0.015], "position": [-0.14, 0.38, 0.032], "color": "#6d7d8a", "roughness": 0.92},
				{"shape": "prism", "args": [0.38, 0.32, 0.015], "position": [0.16, 0.41, 0.032], "color": "#5b6c7a", "roughness": 0.92},
				{"shape": "sphere", "args": [0.055], "position": [0.22, 0.52, 0.030], "color": "#f5c26b", "roughness": 0.6, "emissive": "#b88235"},
			],
		},
		{
			"id": "cat_wall_clock",
			"name": "木屋挂壁复古圆钟",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "decor",
			"tags": ["墙面挂件", "黄铜复古"],
			"category": "decor",
			"placement": "wall",
			"boundingSize": [0.48, 0.48, 0.09],
			"quest": {
				"title": "慢走时光",
				"flavorText": "深色木框，黄铜包边",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.23, 0.23, 0.05, 20], "position": [0.0, 0.24, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#6e4b2e", "roughness": 0.78},
				{"shape": "torus", "args": [0.22, 0.018, 20], "position": [0.0, 0.24, 0.025], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#cca358", "roughness": 0.32, "metalness": 0.85},
				{"shape": "cylinder", "args": [0.20, 0.20, 0.055, 20], "position": [0.0, 0.24, 0.004], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#efe6d4", "roughness": 0.85},
				{"shape": "box", "args": [0.016, 0.13, 0.01], "position": [0.0, 0.29, 0.036], "color": "#262320", "roughness": 0.5},
				{"shape": "box", "args": [0.09, 0.016, 0.01], "position": [0.04, 0.24, 0.036], "color": "#262320", "roughness": 0.5},
				{"shape": "sphere", "args": [0.016], "position": [0.0, 0.24, 0.040], "color": "#c99b4a", "roughness": 0.3, "metalness": 0.85},
			],
		},
		{
			"id": "cat_wall_shelf",
			"name": "壁挂原木置物架",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "decor",
			"tags": ["墙面挂件", "小景陈列"],
			"category": "decor",
			"placement": "wall",
			"boundingSize": [0.96, 0.42, 0.26],
			"quest": {
				"title": "墙间小景",
				"flavorText": "在墙上钉两块松木板，放些小东西",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.94, 0.04, 0.24], "position": [0.0, 0.12, 0.12], "color": "#946b46", "roughness": 0.82, "tex": "wood_floor"},
				{"shape": "box", "args": [0.04, 0.14, 0.20], "position": [-0.36, 0.05, 0.10], "color": "#5e4229", "roughness": 0.86},
				{"shape": "box", "args": [0.04, 0.14, 0.20], "position": [0.36, 0.05, 0.10], "color": "#5e4229", "roughness": 0.86},
				{"shape": "box", "args": [0.06, 0.22, 0.16], "position": [-0.28, 0.25, 0.12], "color": "#8f4a3c", "roughness": 0.9},
				{"shape": "box", "args": [0.05, 0.20, 0.15], "position": [-0.21, 0.24, 0.12], "color": "#547066", "roughness": 0.9},
				{"shape": "cylinder", "args": [0.065, 0.05, 0.11, 10], "position": [0.24, 0.195, 0.12], "color": "#b87452", "roughness": 0.84},
				{"shape": "sphere", "args": [0.095], "position": [0.24, 0.29, 0.12], "color": "#467a48", "roughness": 0.85},
			],
		},
		{
			"id": "cat_standing_mirror",
			"name": "复古木框全身穿衣镜",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "decor",
			"tags": ["镜面质感", "卧室软装"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.68, 1.72, 0.42],
			"quest": {
				"title": "明镜照暖",
				"flavorText": "旧玻璃配一圈深色浮木镜框",
				"requirements": [
					{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边废弃船屋"},
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.66, 1.68, 0.06], "position": [0.0, 0.84, 0.0], "rotation": [-0.14, 0.0, 0.0], "color": "#785334", "roughness": 0.80, "tex": "wood_planks"},
				{"shape": "box", "args": [0.54, 1.54, 0.066], "position": [0.0, 0.84, 0.004], "rotation": [-0.14, 0.0, 0.0], "color": "#d8e6ef", "roughness": 0.06, "metalness": 0.92},
				{"shape": "box", "args": [0.05, 1.25, 0.05], "position": [-0.24, 0.60, -0.26], "rotation": [0.28, 0.0, 0.0], "color": "#5c3f26", "roughness": 0.86},
				{"shape": "box", "args": [0.05, 1.25, 0.05], "position": [0.24, 0.60, -0.26], "rotation": [0.28, 0.0, 0.0], "color": "#5c3f26", "roughness": 0.86},
			],
		},
		{
			"id": "cat_ship_wheel",
			"name": "复古木质船舵墙饰",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "decor",
			"tags": ["墙面挂件", "航海海滨"],
			"category": "decor",
			"placement": "wall",
			"boundingSize": [0.68, 0.68, 0.10],
			"quest": {
				"title": "远航旧梦",
				"flavorText": "从旧船屋找来的船舵，擦干净就能上墙",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
				],
			},
			"parts": [
				{"shape": "torus", "args": [0.24, 0.032, 18], "position": [0.0, 0.34, 0.03], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#825a38", "roughness": 0.80, "tex": "wood_planks"},
				{"shape": "cylinder", "args": [0.075, 0.075, 0.06, 12], "position": [0.0, 0.34, 0.03], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#c9a058", "roughness": 0.35, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.018, 0.018, 0.66, 8], "position": [0.0, 0.34, 0.03], "color": "#6e4b2e", "roughness": 0.82},
				{"shape": "cylinder", "args": [0.018, 0.018, 0.66, 8], "position": [0.0, 0.34, 0.03], "rotation": [0.0, 0.0, PI * 0.5], "color": "#6e4b2e", "roughness": 0.82},
				{"shape": "cylinder", "args": [0.018, 0.018, 0.66, 8], "position": [0.0, 0.34, 0.03], "rotation": [0.0, 0.0, PI * 0.25], "color": "#6e4b2e", "roughness": 0.82},
				{"shape": "cylinder", "args": [0.018, 0.018, 0.66, 8], "position": [0.0, 0.34, 0.03], "rotation": [0.0, 0.0, -PI * 0.25], "color": "#6e4b2e", "roughness": 0.82},
			],
		},

		# ===================== 5. 雅趣院落 (yard) =====================
		{
			"id": "cat_vinyl_player",
			"name": "复古黑胶唱片机",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "high"},
			"catalogCategory": "yard",
			"tags": ["微光", "桌面摆件"],
			"category": "decor",
			"placement": "surface",
			"boundingSize": [0.56, 0.28, 0.44],
			"quest": {
				"title": "旧日旋律",
				"flavorText": "用铜线和废金属修好唱片机",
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
				{"shape": "box", "args": [0.54, 0.14, 0.42], "position": [0.0, 0.07, 0.0], "color": "#7c5434", "roughness": 0.78, "tex": "wood_planks"},
				{"shape": "box", "args": [0.50, 0.03, 0.38], "position": [0.0, 0.15, 0.0], "color": "#3d3632", "roughness": 0.65, "metalness": 0.3},
				{"shape": "cylinder", "args": [0.155, 0.155, 0.016, 20], "position": [-0.04, 0.175, 0.0], "color": "#1a1a1d", "roughness": 0.28, "metalness": 0.2},
				{"shape": "cylinder", "args": [0.052, 0.052, 0.02, 14], "position": [-0.04, 0.18, 0.0], "color": "#c95b3c", "roughness": 0.6},
				{"shape": "cylinder", "args": [0.012, 0.012, 0.24, 8], "position": [0.16, 0.19, -0.02], "rotation": [PI * 0.5, 0.35, 0.0], "color": "#c4a362", "roughness": 0.35, "metalness": 0.8},
				{"shape": "sphere", "args": [0.022], "position": [0.18, 0.17, 0.14], "color": "#ffcf78", "roughness": 0.2, "emissive": "#ffaa38"},
			],
		},
		{
			"id": "cat_painter_easel",
			"name": "实木画架与风景油画",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "yard",
			"tags": ["雅趣", "室内/露台"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.76, 1.56, 0.68],
			"quest": {
				"title": "写生画架",
				"flavorText": "把画架支在窗前，或搬到露台上",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.05, 1.52, 0.05], "position": [-0.22, 0.74, 0.06], "rotation": [-0.12, 0.0, -0.10], "color": "#8a623f", "roughness": 0.85, "tex": "wood_planks"},
				{"shape": "box", "args": [0.05, 1.52, 0.05], "position": [0.22, 0.74, 0.06], "rotation": [-0.12, 0.0, 0.10], "color": "#8a623f", "roughness": 0.85, "tex": "wood_planks"},
				{"shape": "box", "args": [0.05, 1.48, 0.05], "position": [0.0, 0.72, -0.26], "rotation": [0.28, 0.0, 0.0], "color": "#785334", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [0.68, 0.05, 0.08], "position": [0.0, 0.64, 0.12], "color": "#7a5536", "roughness": 0.84},
				{"shape": "box", "args": [0.64, 0.76, 0.035], "position": [0.0, 1.04, 0.06], "rotation": [-0.12, 0.0, 0.0], "color": "#f0e7d8", "roughness": 0.92},
				{"shape": "box", "args": [0.58, 0.28, 0.04], "position": [0.0, 0.84, 0.08], "rotation": [-0.12, 0.0, 0.0], "color": "#4f7a85", "roughness": 0.88},
				{"shape": "box", "args": [0.58, 0.22, 0.04], "position": [0.0, 1.24, 0.03], "rotation": [-0.12, 0.0, 0.0], "color": "#e8b47c", "roughness": 0.9},
			],
		},
		{
			"id": "cat_firewood_rack",
			"name": "院落防雨储木架",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": "low", "calm": null},
			"catalogCategory": "yard",
			"tags": ["户外院落", "柴火烟火气"],
			"category": "structure",
			"placement": "floor",
			"boundingSize": [1.35, 1.25, 0.62],
			"quest": {
				"title": "冬日存柴",
				"flavorText": "放在篝火旁，斜顶能挡雨",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "湖边废弃船屋 / 发电机棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.09, 1.12, 0.09], "position": [-0.58, 0.56, -0.22], "color": "#6e4d30", "roughness": 0.88, "tex": "bark"},
				{"shape": "box", "args": [0.09, 1.12, 0.09], "position": [0.58, 0.56, -0.22], "color": "#6e4d30", "roughness": 0.88, "tex": "bark"},
				{"shape": "box", "args": [0.09, 1.02, 0.09], "position": [-0.58, 0.51, 0.22], "color": "#6e4d30", "roughness": 0.88, "tex": "bark"},
				{"shape": "box", "args": [0.09, 1.02, 0.09], "position": [0.58, 0.51, 0.22], "color": "#6e4d30", "roughness": 0.88, "tex": "bark"},
				{"shape": "box", "args": [1.26, 0.06, 0.52], "position": [0.0, 0.14, 0.0], "color": "#805a39", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [1.40, 0.08, 0.68], "position": [0.0, 1.14, 0.0], "rotation": [0.16, 0.0, 0.0], "color": "#8a8078", "roughness": 0.90, "tex": "roof_shingles"},
				{"shape": "cylinder", "args": [0.07, 0.075, 0.46, 8], "position": [-0.36, 0.25, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#946b44", "roughness": 0.92},
				{"shape": "cylinder", "args": [0.07, 0.075, 0.46, 8], "position": [-0.12, 0.25, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#825c38", "roughness": 0.92},
				{"shape": "cylinder", "args": [0.07, 0.075, 0.46, 8], "position": [0.12, 0.25, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#9a7048", "roughness": 0.92},
				{"shape": "cylinder", "args": [0.07, 0.075, 0.46, 8], "position": [0.36, 0.25, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#7c5634", "roughness": 0.92},
				{"shape": "cylinder", "args": [0.068, 0.072, 0.46, 8], "position": [-0.24, 0.39, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#8a633d", "roughness": 0.92},
				{"shape": "cylinder", "args": [0.068, 0.072, 0.46, 8], "position": [0.0, 0.39, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#9c734b", "roughness": 0.92},
				{"shape": "cylinder", "args": [0.068, 0.072, 0.46, 8], "position": [0.24, 0.39, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#7d5836", "roughness": 0.92},
			],
		},
		{
			"id": "cat_garden_lamp_post",
			"name": "复古铁艺庭院灯柱",
			"catalog_tags": {"light": "mid", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "yard",
			"tags": ["暖光", "户外院落/露台"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [0.42, 2.25, 0.42],
			"quest": {
				"title": "归途明灯",
				"flavorText": "立在桥头，天黑了也找得到路",
				"requirements": [
					{"materialId": "scrap_metal", "count": 2, "locationHint": "湖边废弃船屋 / 发电机棚"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边废弃船屋"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "树林废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffbe68",
				"intensity": 2.8,
				"distance": 11.0,
				"position": [0.0, 2.02, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.16, 0.21, 0.14, 12], "position": [0.0, 0.07, 0.0], "color": "#34383c", "roughness": 0.55, "metalness": 0.72},
				{"shape": "cylinder", "args": [0.042, 0.062, 1.72, 10], "position": [0.0, 0.98, 0.0], "color": "#2f3338", "roughness": 0.52, "metalness": 0.76},
				{"shape": "box", "args": [0.34, 0.04, 0.04], "position": [0.0, 1.78, 0.0], "color": "#2f3338", "roughness": 0.52, "metalness": 0.76},
				{"shape": "box", "args": [0.22, 0.28, 0.22], "position": [0.0, 1.98, 0.0], "color": "#fff0c4", "roughness": 0.22, "emissive": "#ffb44d"},
				{"shape": "cone", "args": [0.21, 0.14, 4], "position": [0.0, 2.18, 0.0], "rotation": [0.0, PI * 0.25, 0.0], "color": "#2b2f34", "roughness": 0.5, "metalness": 0.78},
			],
		},
		{
			"id": "cat_picnic_table",
			"name": "户外野餐原木桌凳",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "yard",
			"tags": ["可坐下", "户外院落/露台"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.65, 0.78, 1.48],
			"quest": {
				"title": "林间野餐",
				"flavorText": "原木桌两侧各有一条长凳",
				"requirements": [
					{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.62, 0.07, 0.72], "position": [0.0, 0.74, 0.0], "color": "#946b46", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "box", "args": [1.62, 0.06, 0.30], "position": [0.0, 0.44, 0.58], "color": "#8a633f", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [1.62, 0.06, 0.30], "position": [0.0, 0.44, -0.58], "color": "#8a633f", "roughness": 0.86, "tex": "wood_planks"},
				{"shape": "box", "args": [0.09, 0.84, 0.09], "position": [-0.56, 0.37, 0.22], "rotation": [-0.36, 0.0, 0.0], "color": "#6b4a2e", "roughness": 0.88},
				{"shape": "box", "args": [0.09, 0.84, 0.09], "position": [-0.56, 0.37, -0.22], "rotation": [0.36, 0.0, 0.0], "color": "#6b4a2e", "roughness": 0.88},
				{"shape": "box", "args": [0.09, 0.84, 0.09], "position": [0.56, 0.37, 0.22], "rotation": [-0.36, 0.0, 0.0], "color": "#6b4a2e", "roughness": 0.88},
				{"shape": "box", "args": [0.09, 0.84, 0.09], "position": [0.56, 0.37, -0.22], "rotation": [0.36, 0.0, 0.0], "color": "#6b4a2e", "roughness": 0.88},
				{"shape": "box", "args": [0.08, 0.08, 1.38], "position": [-0.56, 0.38, 0.0], "color": "#6b4a2e", "roughness": 0.88},
				{"shape": "box", "args": [0.08, 0.08, 1.38], "position": [0.56, 0.38, 0.0], "color": "#6b4a2e", "roughness": 0.88},
			],
		},
		{
			"id": "cat_stone_pond",
			"name": "院落叠石小水景池",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "mid"},
			"catalogCategory": "yard",
			"tags": ["禅意造景", "户外院落"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [1.55, 0.36, 1.55],
			"quest": {
				"title": "庭院清泉",
				"flavorText": "用岸边的石块围个浅池",
				"requirements": [
					{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷"},
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.74, 0.78, 0.16, 16], "position": [0.0, 0.08, 0.0], "color": "#949088", "roughness": 0.92, "tex": "stone_wall"},
				{"shape": "cylinder", "args": [0.64, 0.64, 0.14, 16], "position": [0.0, 0.10, 0.0], "color": "#4f8896", "roughness": 0.12, "metalness": 0.15, "opacity": 0.88},
				{"shape": "sphere", "args": [0.18], "position": [-0.58, 0.18, -0.34], "color": "#87847d", "roughness": 0.94, "tex": "stone_wall"},
				{"shape": "sphere", "args": [0.15], "position": [0.56, 0.16, -0.38], "color": "#9e9a92", "roughness": 0.94, "tex": "stone_wall"},
				{"shape": "sphere", "args": [0.16], "position": [0.46, 0.17, 0.48], "color": "#7d7a74", "roughness": 0.94, "tex": "stone_wall"},
				{"shape": "sphere", "args": [0.14], "position": [-0.52, 0.15, 0.44], "color": "#8f8b83", "roughness": 0.94, "tex": "stone_wall"},
				{"shape": "cylinder", "args": [0.14, 0.14, 0.015, 12], "position": [-0.16, 0.18, 0.14], "color": "#447a46", "roughness": 0.78},
				{"shape": "cylinder", "args": [0.11, 0.11, 0.015, 12], "position": [0.20, 0.18, -0.10], "color": "#3c7040", "roughness": 0.78},
				{"shape": "sphere", "args": [0.052], "position": [-0.14, 0.21, 0.14], "color": "#f5c4cc", "roughness": 0.65},
			],
		},
		{
			"id": "cat_brass_telescope",
			"name": "航海黄铜单筒望远镜",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "yard",
			"tags": ["观星望海", "露台/窗前"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.68, 1.48, 0.78],
			"quest": {
				"title": "远眺星海",
				"flavorText": "架在窗前或露台上看远处",
				"requirements": [
					{"materialId": "scrap_metal", "count": 2, "locationHint": "湖边废弃船屋 / 发电机棚"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边废弃船屋"},
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.022, 0.025, 1.25, 8], "position": [0.0, 0.58, -0.24], "rotation": [0.24, 0.0, 0.0], "color": "#6e4b2e", "roughness": 0.82},
				{"shape": "cylinder", "args": [0.022, 0.025, 1.25, 8], "position": [-0.21, 0.58, 0.14], "rotation": [-0.14, 0.0, -0.20], "color": "#6e4b2e", "roughness": 0.82},
				{"shape": "cylinder", "args": [0.022, 0.025, 1.25, 8], "position": [0.21, 0.58, 0.14], "rotation": [-0.14, 0.0, 0.20], "color": "#6e4b2e", "roughness": 0.82},
				{"shape": "cylinder", "args": [0.055, 0.06, 0.10, 12], "position": [0.0, 1.20, 0.0], "color": "#b88d48", "roughness": 0.34, "metalness": 0.84},
				{"shape": "cylinder", "args": [0.052, 0.036, 0.72, 14], "position": [0.0, 1.32, 0.0], "rotation": [PI * 0.5 - 0.18, 0.0, 0.0], "color": "#cfa45a", "roughness": 0.28, "metalness": 0.88},
				{"shape": "cylinder", "args": [0.026, 0.026, 0.18, 12], "position": [0.0, 1.25, 0.40], "rotation": [PI * 0.5 - 0.18, 0.0, 0.0], "color": "#2c2a28", "roughness": 0.45, "metalness": 0.6},
			],
		},
		# ===================== 6. 雾竹禅意 & 雨夜老城 & 雅趣生活扩充 (18 套，总计 52 套) =====================
		{
			"id": "cat_bamboo_lantern",
			"name": "石座竹编庭院灯",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lighting",
			"tags": ["禅竹暖光", "室内/院落"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [0.46, 1.18, 0.46],
			"quest": {
				"title": "竹影灯明",
				"flavorText": "竹编灯笼架在青石座上",
				"requirements": [
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆 / 青竹堆"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffc675",
				"intensity": 2.3,
				"distance": 8.0,
				"position": [0.0, 0.82, 0.0],
			},
			"parts": [
				{"shape": "box", "args": [0.44, 0.12, 0.44], "position": [0.0, 0.06, 0.0], "color": "#7b827c", "roughness": 0.94, "tex": "stone_wall"},
				{"shape": "cylinder", "args": [0.10, 0.13, 0.46, 10], "position": [0.0, 0.34, 0.0], "color": "#878f88", "roughness": 0.92, "tex": "stone_wall"},
				{"shape": "cylinder", "args": [0.16, 0.16, 0.38, 12], "position": [0.0, 0.78, 0.0], "color": "#f6e7c3", "roughness": 0.4, "emissive": "#ffba5e"},
				{"shape": "cylinder", "args": [0.20, 0.20, 0.04, 12], "position": [0.0, 0.59, 0.0], "color": "#6f8a4b", "roughness": 0.76},
				{"shape": "cylinder", "args": [0.20, 0.20, 0.04, 12], "position": [0.0, 0.97, 0.0], "color": "#6f8a4b", "roughness": 0.76},
				{"shape": "cone", "args": [0.30, 0.18, 8], "position": [0.0, 1.08, 0.0], "color": "#586e42", "roughness": 0.85},
			],
		},
		{
			"id": "cat_neon_sign",
			"name": "复古暖色霓虹壁挂牌",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lighting",
			"tags": ["都市霓虹", "墙面挂饰"],
			"category": "lighting",
			"placement": "wall",
			"boundingSize": [0.96, 0.46, 0.10],
			"quest": {
				"title": "夜城微霓虹",
				"flavorText": "把玻璃管弯成字，通电后发橙光",
				"requirements": [
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "废弃船屋 / 江畔渡栈"},
					{"materialId": "copper_wire", "count": 2, "locationHint": "发电机棚 / 配电箱"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ff8c66",
				"intensity": 1.9,
				"distance": 6.5,
				"position": [0.0, 0.0, 0.18],
			},
			"parts": [
				{"shape": "box", "args": [0.94, 0.44, 0.04], "position": [0.0, 0.0, 0.02], "color": "#1e2430", "roughness": 0.55, "metalness": 0.6},
				{"shape": "box", "args": [0.82, 0.04, 0.04], "position": [0.0, 0.15, 0.05], "color": "#ff8855", "roughness": 0.2, "emissive": "#ff6a3d"},
				{"shape": "box", "args": [0.82, 0.04, 0.04], "position": [0.0, -0.15, 0.05], "color": "#4ad6e6", "roughness": 0.2, "emissive": "#38c6d8"},
				{"shape": "torus", "args": [0.09, 0.016, 14], "position": [-0.20, 0.0, 0.055], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#ffd278", "roughness": 0.2, "emissive": "#ffba4a"},
				{"shape": "torus", "args": [0.09, 0.016, 14], "position": [0.02, 0.0, 0.055], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#ff789a", "roughness": 0.2, "emissive": "#ff5580"},
				{"shape": "box", "args": [0.20, 0.04, 0.04], "position": [0.24, 0.0, 0.055], "color": "#ffd278", "roughness": 0.2, "emissive": "#ffba4a"},
			],
		},
		{
			"id": "cat_wooden_dock_lamp",
			"name": "水畔低矮木桩灯",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lighting",
			"tags": ["暖光", "庭院小径"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [0.28, 0.68, 0.28],
			"quest": {
				"title": "归途引路灯",
				"flavorText": "沿小路摆几盏木桩灯，夜里好认路",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffc26e",
				"intensity": 1.6,
				"distance": 6.0,
				"position": [0.0, 0.52, 0.0],
			},
			"parts": [
				{"shape": "box", "args": [0.20, 0.44, 0.20], "position": [0.0, 0.22, 0.0], "color": "#6e4e34", "roughness": 0.88, "tex": "bark"},
				{"shape": "box", "args": [0.16, 0.16, 0.16], "position": [0.0, 0.52, 0.0], "color": "#fff0cc", "roughness": 0.25, "emissive": "#ffb854"},
				{"shape": "box", "args": [0.26, 0.06, 0.26], "position": [0.0, 0.63, 0.0], "color": "#4f3a29", "roughness": 0.82},
			],
		},
		{
			"id": "cat_cafe_bar_stool",
			"name": "铁艺皮面吧台高脚凳",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "seating",
			"tags": ["可坐下", "都市咖啡角"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [0.46, 0.78, 0.46],
			"quest": {
				"title": "窗边高脚座",
				"flavorText": "深棕皮垫，黑铁架，正好配吧台",
				"requirements": [
					{"materialId": "scrap_metal", "count": 1, "locationHint": "废弃船屋 / 发电机棚"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.19, 0.19, 0.07, 16], "position": [0.0, 0.73, 0.0], "color": "#7b4c32", "roughness": 0.74},
				{"shape": "cylinder", "args": [0.02, 0.022, 0.72, 8], "position": [-0.14, 0.36, -0.14], "color": "#2b2e33", "roughness": 0.45, "metalness": 0.75},
				{"shape": "cylinder", "args": [0.02, 0.022, 0.72, 8], "position": [0.14, 0.36, -0.14], "color": "#2b2e33", "roughness": 0.45, "metalness": 0.75},
				{"shape": "cylinder", "args": [0.02, 0.022, 0.72, 8], "position": [-0.14, 0.36, 0.14], "color": "#2b2e33", "roughness": 0.45, "metalness": 0.75},
				{"shape": "cylinder", "args": [0.02, 0.022, 0.72, 8], "position": [0.14, 0.36, 0.14], "color": "#2b2e33", "roughness": 0.45, "metalness": 0.75},
				{"shape": "torus", "args": [0.16, 0.012, 14], "position": [0.0, 0.24, 0.0], "color": "#2b2e33", "roughness": 0.45, "metalness": 0.75},
			],
		},
		{
			"id": "cat_wood_bathtub",
			"name": "桧木温汤泡澡桶",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "high"},
			"catalogCategory": "seating",
			"tags": ["可泡澡", "热气蒸腾"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.32, 0.76, 0.88],
			"quest": {
				"title": "雪夜温汤",
				"flavorText": "热水一泡，桧木的香味就出来了",
				"requirements": [
					{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
					{"materialId": "scrap_metal", "count": 2, "locationHint": "废弃船屋 / 发电机棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.28, 0.68, 0.82], "position": [0.0, 0.34, 0.0], "color": "#c69c6d", "roughness": 0.76, "tex": "wood_planks"},
				{"shape": "box", "args": [1.14, 0.08, 0.68], "position": [0.0, 0.56, 0.0], "color": "#6eb4c2", "roughness": 0.12, "opacity": 0.82},
				{"shape": "box", "args": [1.32, 0.04, 0.86], "position": [0.0, 0.20, 0.0], "color": "#947448", "roughness": 0.42, "metalness": 0.65},
				{"shape": "box", "args": [1.32, 0.04, 0.86], "position": [0.0, 0.52, 0.0], "color": "#947448", "roughness": 0.42, "metalness": 0.65},
				{"shape": "box", "args": [0.24, 0.05, 0.84], "position": [0.42, 0.70, 0.0], "color": "#b08456", "roughness": 0.78},
				{"shape": "cylinder", "args": [0.055, 0.055, 0.12, 10], "position": [0.42, 0.78, -0.16], "color": "#e8dfd0", "roughness": 0.55},
			],
		},
		{
			"id": "cat_garden_bench",
			"name": "雕花铁木观景长椅",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "seating",
			"tags": ["可坐下", "院落/露台"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.46, 0.88, 0.64],
			"quest": {
				"title": "岸边听风",
				"flavorText": "两个人并排坐，正好看晚霞",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "scrap_metal", "count": 2, "locationHint": "废弃船屋 / 发电机棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.38, 0.06, 0.42], "position": [0.0, 0.44, 0.04], "color": "#8f623c", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "box", "args": [1.38, 0.32, 0.05], "position": [0.0, 0.70, -0.19], "rotation": [-0.14, 0.0, 0.0], "color": "#8f623c", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "box", "args": [0.06, 0.56, 0.50], "position": [-0.66, 0.30, 0.0], "color": "#2c3138", "roughness": 0.46, "metalness": 0.75},
				{"shape": "box", "args": [0.06, 0.56, 0.50], "position": [0.66, 0.30, 0.0], "color": "#2c3138", "roughness": 0.46, "metalness": 0.75},
			],
		},
		{
			"id": "cat_tatami_tea_set",
			"name": "矮脚炭炉围茶席",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": "mid", "calm": null},
			"catalogCategory": "living",
			"tags": ["可煮茶", "东方禅意"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.16, 0.46, 0.86],
			"quest": {
				"title": "围炉清茗",
				"flavorText": "围着小炭炉，用铁壶煮茶",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "废弃船屋"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.12, 0.06, 0.82], "position": [0.0, 0.32, 0.0], "color": "#8a5e3c", "roughness": 0.80, "tex": "wood_floor"},
				{"shape": "box", "args": [0.08, 0.30, 0.08], "position": [-0.46, 0.15, -0.32], "color": "#6b472c", "roughness": 0.85},
				{"shape": "box", "args": [0.08, 0.30, 0.08], "position": [0.46, 0.15, -0.32], "color": "#6b472c", "roughness": 0.85},
				{"shape": "box", "args": [0.08, 0.30, 0.08], "position": [-0.46, 0.15, 0.32], "color": "#6b472c", "roughness": 0.85},
				{"shape": "box", "args": [0.08, 0.30, 0.08], "position": [0.46, 0.15, 0.32], "color": "#6b472c", "roughness": 0.85},
				{"shape": "cylinder", "args": [0.14, 0.15, 0.10, 14], "position": [0.0, 0.39, 0.0], "color": "#3c3b3a", "roughness": 0.72, "metalness": 0.55},
				{"shape": "sphere", "args": [0.095], "position": [0.0, 0.50, 0.0], "color": "#262626", "roughness": 0.45, "metalness": 0.75},
				{"shape": "cylinder", "args": [0.04, 0.032, 0.06, 10], "position": [-0.26, 0.38, 0.14], "color": "#d6d0c0", "roughness": 0.55},
				{"shape": "cylinder", "args": [0.04, 0.032, 0.06, 10], "position": [0.24, 0.38, -0.14], "color": "#d6d0c0", "roughness": 0.55},
			],
		},
		{
			"id": "cat_bamboo_screen",
			"name": "折叠纸格木屏风",
			"catalog_tags": {"light": null, "shield": "mid", "mute": "low", "warm": null, "calm": null},
			"catalogCategory": "living",
			"tags": ["空间隔断", "禅意软装"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.56, 1.72, 0.24],
			"quest": {
				"title": "曲径隔帘",
				"flavorText": "展开三折纸屏风，隔出睡觉的地方",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.52, 1.68, 0.04], "position": [-0.50, 0.84, 0.05], "rotation": [0.0, 0.22, 0.0], "color": "#7a5838", "roughness": 0.82},
				{"shape": "box", "args": [0.42, 1.50, 0.05], "position": [-0.50, 0.84, 0.05], "rotation": [0.0, 0.22, 0.0], "color": "#f2ead8", "roughness": 0.88},
				{"shape": "box", "args": [0.52, 1.68, 0.04], "position": [0.0, 0.84, -0.02], "color": "#7a5838", "roughness": 0.82},
				{"shape": "box", "args": [0.42, 1.50, 0.05], "position": [0.0, 0.84, -0.02], "color": "#f2ead8", "roughness": 0.88},
				{"shape": "box", "args": [0.52, 1.68, 0.04], "position": [0.50, 0.84, 0.05], "rotation": [0.0, -0.22, 0.0], "color": "#7a5838", "roughness": 0.82},
				{"shape": "box", "args": [0.42, 1.50, 0.05], "position": [0.50, 0.84, 0.05], "rotation": [0.0, -0.22, 0.0], "color": "#f2ead8", "roughness": 0.88},
			],
		},
		{
			"id": "cat_kitchen_hearth",
			"name": "原木备餐暖厨台",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": "mid", "calm": null},
			"catalogCategory": "living",
			"tags": ["可炖煮", "烟火气"],
			"category": "furniture",
			"placement": "floor",
			"boundingSize": [1.44, 1.06, 0.66],
			"quest": {
				"title": "烟火小厨",
				"flavorText": "台面上备好了炖锅、砧板和香料",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
					{"materialId": "scrap_metal", "count": 2, "locationHint": "废弃船屋 / 发电机棚"},
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.38, 0.82, 0.60], "position": [0.0, 0.41, 0.0], "color": "#7e5d40", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "box", "args": [1.44, 0.07, 0.66], "position": [0.0, 0.85, 0.0], "color": "#c9b394", "roughness": 0.72, "tex": "stone_wall"},
				{"shape": "cylinder", "args": [0.16, 0.15, 0.16, 14], "position": [-0.34, 0.96, 0.0], "color": "#b87444", "roughness": 0.36, "metalness": 0.78},
				{"shape": "box", "args": [0.36, 0.03, 0.24], "position": [0.12, 0.90, 0.04], "color": "#a8794d", "roughness": 0.82},
				{"shape": "cylinder", "args": [0.06, 0.065, 0.14, 10], "position": [0.46, 0.95, -0.10], "color": "#d6c8b0", "roughness": 0.75},
				{"shape": "cylinder", "args": [0.05, 0.055, 0.11, 10], "position": [0.56, 0.93, 0.06], "color": "#94a688", "roughness": 0.75},
			],
		},
		{
			"id": "cat_rooftop_planter",
			"name": "天台红砖种植花箱",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "decor",
			"tags": ["可浇水培育", "3段生长"],
			"category": "decor",
			"placement": "floor",
			"growable": true,
			"boundingSize": [1.18, 0.62, 0.56],
			"quest": {
				"title": "天台花事",
				"flavorText": "把旧石砖砌成长花箱",
				"requirements": [
					{"materialId": "weathered_stone", "count": 2, "locationHint": "岸边旧帐篷"},
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.14, 0.44, 0.52], "position": [0.0, 0.22, 0.0], "color": "#9a5a44", "roughness": 0.90, "tex": "stone_wall"},
				{"shape": "box", "args": [1.20, 0.06, 0.58], "position": [0.0, 0.45, 0.0], "color": "#da926e", "roughness": 0.86, "tex": "stone_wall"},
				{"shape": "box", "args": [1.02, 0.08, 0.40], "position": [0.0, 0.445, 0.0], "color": "#986f50", "roughness": 0.96, "tex": "stone_wall", "uvScale": 3.0},
			],
		},
		{
			"id": "cat_herb_box",
			"name": "窗台可种植香草木箱",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "decor",
			"tags": ["可浇水培育", "桌面/窗台"],
			"category": "decor",
			"placement": "surface",
			"growable": true,
			"boundingSize": [0.64, 0.34, 0.32],
			"quest": {
				"title": "一窗新绿",
				"flavorText": "按 [E] 浇水，等迷迭香和野花长出来",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.60, 0.22, 0.28], "position": [0.0, 0.11, 0.0], "color": "#9c734c", "roughness": 0.85, "tex": "wood_planks"},
				{"shape": "box", "args": [0.52, 0.06, 0.22], "position": [0.0, 0.20, 0.0], "color": "#4a3626", "roughness": 0.95},
			],
		},
		{
			"id": "cat_wall_bookshelf",
			"name": "墙面错落挂壁书架",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "decor",
			"tags": ["墙面挂饰", "书香角落"],
			"category": "decor",
			"placement": "wall",
			"boundingSize": [1.08, 0.68, 0.26],
			"quest": {
				"title": "壁上书影",
				"flavorText": "两层木书架，挂在墙上不占地",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.88, 0.04, 0.22], "position": [-0.08, 0.16, 0.11], "color": "#8c6340", "roughness": 0.82, "tex": "wood_planks"},
				{"shape": "box", "args": [0.88, 0.04, 0.22], "position": [0.08, -0.18, 0.11], "color": "#8c6340", "roughness": 0.82, "tex": "wood_planks"},
				{"shape": "box", "args": [0.06, 0.22, 0.16], "position": [-0.34, 0.29, 0.10], "color": "#a84c3e", "roughness": 0.86},
				{"shape": "box", "args": [0.05, 0.20, 0.15], "position": [-0.27, 0.28, 0.10], "color": "#45687a", "roughness": 0.86},
				{"shape": "box", "args": [0.06, 0.24, 0.16], "position": [-0.20, 0.30, 0.10], "color": "#c99b4a", "roughness": 0.86},
				{"shape": "cylinder", "args": [0.05, 0.04, 0.14, 10], "position": [0.22, 0.25, 0.10], "color": "#d8ccb8", "roughness": 0.72},
				{"shape": "box", "args": [0.06, 0.21, 0.16], "position": [0.16, -0.05, 0.10], "color": "#527858", "roughness": 0.86},
				{"shape": "box", "args": [0.06, 0.19, 0.15], "position": [0.23, -0.06, 0.10], "color": "#8a5a68", "roughness": 0.86},
			],
		},
		{
			"id": "cat_bamboo_fountain",
			"name": "庭院惊鹿竹水景",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "mid"},
			"catalogCategory": "yard",
			"tags": ["禅竹庭院", "清泉造景"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.96, 0.84, 0.86],
			"quest": {
				"title": "惊鹿清音",
				"flavorText": "竹管把水引进青石钵",
				"requirements": [
					{"materialId": "weathered_stone", "count": 2, "locationHint": "岸边旧帐篷"},
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆 / 青竹堆"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.40, 0.44, 0.26, 14], "position": [0.0, 0.13, 0.08], "color": "#7b827c", "roughness": 0.92, "tex": "stone_wall"},
				{"shape": "cylinder", "args": [0.33, 0.33, 0.22, 14], "position": [0.0, 0.17, 0.08], "color": "#3f878f", "roughness": 0.14, "opacity": 0.86},
				{"shape": "cylinder", "args": [0.036, 0.04, 0.76, 8], "position": [-0.26, 0.38, -0.26], "color": "#5f8f48", "roughness": 0.65},
				{"shape": "cylinder", "args": [0.036, 0.04, 0.76, 8], "position": [0.26, 0.38, -0.26], "color": "#5f8f48", "roughness": 0.65},
				{"shape": "cylinder", "args": [0.032, 0.034, 0.56, 8], "position": [0.0, 0.66, -0.14], "rotation": [PI * 0.5 + 0.24, 0.0, 0.0], "color": "#6fa354", "roughness": 0.62},
				{"shape": "cylinder", "args": [0.015, 0.015, 0.38, 6], "position": [0.0, 0.42, 0.06], "color": "#9ce0e8", "roughness": 0.1, "opacity": 0.72},
			],
		},
		# ===================== 7. 雅趣生活 (lifestyle) =====================
		{
			"id": "cat_acoustic_guitar",
			"name": "民谣木吉他与琴架",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "mid"},
			"catalogCategory": "lifestyle",
			"tags": ["可弹奏和弦", "音乐灵魂"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.46, 1.12, 0.36],
			"quest": {
				"title": "弦上晚风",
				"flavorText": "按 [E] 弹一段民谣",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "废弃发电机棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.36, 0.04, 0.30], "position": [0.0, 0.02, 0.0], "color": "#4f3826", "roughness": 0.82},
				{"shape": "box", "args": [0.05, 0.58, 0.05], "position": [0.0, 0.30, -0.10], "rotation": [0.16, 0.0, 0.0], "color": "#4f3826", "roughness": 0.82},
				{"shape": "cylinder", "args": [0.19, 0.20, 0.10, 16], "position": [0.0, 0.28, 0.02], "rotation": [PI * 0.5 - 0.12, 0.0, 0.0], "color": "#d6a468", "roughness": 0.55},
				{"shape": "cylinder", "args": [0.14, 0.15, 0.10, 16], "position": [0.0, 0.50, -0.01], "rotation": [PI * 0.5 - 0.12, 0.0, 0.0], "color": "#d6a468", "roughness": 0.55},
				{"shape": "cylinder", "args": [0.055, 0.055, 0.11, 12], "position": [0.0, 0.42, 0.01], "rotation": [PI * 0.5 - 0.12, 0.0, 0.0], "color": "#261a12", "roughness": 0.9},
				{"shape": "box", "args": [0.06, 0.52, 0.03], "position": [0.0, 0.84, -0.05], "rotation": [-0.12, 0.0, 0.0], "color": "#5e3e28", "roughness": 0.7},
			],
		},
		{
			"id": "cat_arcade_radio",
			"name": "复古真空管收音机",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "mid"},
			"catalogCategory": "lifestyle",
			"tags": ["可播音乐", "桌面摆件"],
			"category": "decor",
			"placement": "surface",
			"boundingSize": [0.48, 0.34, 0.28],
			"quest": {
				"title": "深夜电台",
				"flavorText": "按 [E] 调台，找到磁带还能听到新频道",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "copper_wire", "count": 2, "locationHint": "废弃发电机棚"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "废弃船屋"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffbe68",
				"intensity": 0.9,
				"distance": 3.5,
				"position": [0.0, 0.18, 0.16],
			},
			"parts": [
				{"shape": "box", "args": [0.46, 0.30, 0.24], "position": [0.0, 0.15, 0.0], "color": "#6e482c", "roughness": 0.72, "tex": "wood_floor"},
				{"shape": "box", "args": [0.22, 0.18, 0.02], "position": [-0.08, 0.16, 0.12], "color": "#c9b896", "roughness": 0.88},
				{"shape": "box", "args": [0.14, 0.08, 0.02], "position": [0.13, 0.20, 0.12], "color": "#ffe29e", "roughness": 0.2, "emissive": "#ffb444"},
				{"shape": "cylinder", "args": [0.028, 0.028, 0.03, 12], "position": [0.10, 0.10, 0.13], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#c8a05a", "roughness": 0.32, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.028, 0.028, 0.03, 12], "position": [0.17, 0.10, 0.13], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#c8a05a", "roughness": 0.32, "metalness": 0.82},
			],
		},
		{
			"id": "cat_easel_canvas",
			"name": "松木风景画架",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "lifestyle",
			"tags": ["艺术创作", "窗前写生"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.76, 1.62, 0.72],
			"quest": {
				"title": "画中四季",
				"flavorText": "窗前的画架上还留着一幅油画",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.05, 1.56, 0.05], "position": [-0.24, 0.76, 0.12], "rotation": [-0.14, 0.0, -0.10], "color": "#8f653e", "roughness": 0.82},
				{"shape": "box", "args": [0.05, 1.56, 0.05], "position": [0.24, 0.76, 0.12], "rotation": [-0.14, 0.0, 0.10], "color": "#8f653e", "roughness": 0.82},
				{"shape": "box", "args": [0.05, 1.52, 0.05], "position": [0.0, 0.74, -0.26], "rotation": [0.28, 0.0, 0.0], "color": "#7a5434", "roughness": 0.84},
				{"shape": "box", "args": [0.70, 0.05, 0.09], "position": [0.0, 0.78, 0.16], "color": "#9c7046", "roughness": 0.82},
				{"shape": "box", "args": [0.64, 0.52, 0.03], "position": [0.0, 1.06, 0.12], "rotation": [-0.14, 0.0, 0.0], "color": "#f4efe4", "roughness": 0.88},
				{"shape": "box", "args": [0.56, 0.20, 0.035], "position": [0.0, 1.14, 0.125], "rotation": [-0.14, 0.0, 0.0], "color": "#e8a568", "roughness": 0.85},
				{"shape": "box", "args": [0.56, 0.18, 0.035], "position": [0.0, 0.96, 0.145], "rotation": [-0.14, 0.0, 0.0], "color": "#3d7a8c", "roughness": 0.82},
			],
		},
		{
			"id": "cat_aquarium_tank",
			"name": "桌面生态微景鱼缸",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": "mid"},
			"catalogCategory": "lifestyle",
			"tags": ["微光生态", "桌面/地面"],
			"category": "lighting",
			"placement": "surface",
			"boundingSize": [0.68, 0.44, 0.36],
			"quest": {
				"title": "方寸溪泽",
				"flavorText": "水草扎在溪石缝里，缸底泛着蓝光",
				"requirements": [
					{"materialId": "salvaged_glass", "count": 2, "locationHint": "废弃船屋 / 溪畔木棚"},
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#78e0e8",
				"intensity": 1.3,
				"distance": 4.8,
				"position": [0.0, 0.28, 0.0],
			},
			"parts": [
				{"shape": "box", "args": [0.66, 0.05, 0.34], "position": [0.0, 0.025, 0.0], "color": "#5c422c", "roughness": 0.8},
				{"shape": "box", "args": [0.62, 0.34, 0.30], "position": [0.0, 0.22, 0.0], "color": "#6cc8d8", "roughness": 0.10, "opacity": 0.42},
				{"shape": "box", "args": [0.58, 0.04, 0.26], "position": [0.0, 0.07, 0.0], "color": "#b8a88a", "roughness": 0.92},
				{"shape": "cone", "args": [0.05, 0.22, 6], "position": [-0.16, 0.18, -0.04], "color": "#3d8c52", "roughness": 0.78},
				{"shape": "cone", "args": [0.045, 0.18, 6], "position": [0.14, 0.16, 0.04], "color": "#4ea060", "roughness": 0.78},
				{"shape": "sphere", "args": [0.032], "position": [0.02, 0.22, 0.02], "color": "#ff8e4a", "roughness": 0.35, "emissive": "#ff6a22"},
				{"shape": "box", "args": [0.66, 0.03, 0.34], "position": [0.0, 0.40, 0.0], "color": "#343940", "roughness": 0.5, "metalness": 0.6},
			],
		},
		{
			"id": "cat_fish_trophy_board",
			"name": "水畔渔获木质标本牌",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "lifestyle",
			"tags": ["垂钓纪念", "墙面挂饰"],
			"category": "decor",
			"placement": "wall",
			"boundingSize": [0.74, 0.42, 0.12],
			"quest": {
				"title": "溪畔渔歌",
				"flavorText": "把浮木刻成鱼，挂在墙上",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "废弃船屋"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.72, 0.38, 0.04], "position": [0.0, 0.0, 0.02], "color": "#6b4a2f", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "sphere", "args": [0.11], "position": [-0.04, 0.02, 0.07], "color": "#4f8ea6", "roughness": 0.42, "metalness": 0.35},
				{"shape": "cone", "args": [0.10, 0.18, 6], "position": [0.14, 0.02, 0.07], "rotation": [0.0, 0.0, PI * 0.5], "color": "#3f7b92", "roughness": 0.42},
				{"shape": "box", "args": [0.24, 0.05, 0.02], "position": [0.0, -0.12, 0.05], "color": "#c9a054", "roughness": 0.34, "metalness": 0.82},
			],
		},

		# ===================== 7. 圣诞节日限定 (festival: christmas) =====================
		{
			"id": "cat_xmas_tree",
			"name": "璀璨星顶圣诞树",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "八音盒/彩灯", "吸引圣诞老人"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [1.32, 2.35, 1.32],
			"quest": {
				"title": "点亮冬夜圣诞树",
				"flavorText": "给云杉挂上彩球，树顶再放颗金星",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "废弃发电机棚"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "废弃船屋 / 溪畔木棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffd27a",
				"intensity": 3.1,
				"distance": 10.5,
				"position": [0.0, 1.45, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.24, 0.28, 0.28, 12], "position": [0.0, 0.14, 0.0], "color": "#7a4d2c", "roughness": 0.84, "tex": "wood_planks"},
				{"shape": "cylinder", "args": [0.08, 0.10, 0.42, 10], "position": [0.0, 0.42, 0.0], "color": "#543520", "roughness": 0.9, "tex": "bark"},
				{"shape": "cone", "args": [0.66, 0.88, 14], "position": [0.0, 0.86, 0.0], "color": "#1c5430", "roughness": 0.86},
				{"shape": "cone", "args": [0.52, 0.78, 14], "position": [0.0, 1.34, 0.0], "color": "#226338", "roughness": 0.85},
				{"shape": "cone", "args": [0.36, 0.66, 14], "position": [0.0, 1.78, 0.0], "color": "#287240", "roughness": 0.84},
				{"shape": "sphere", "args": [0.11], "position": [0.0, 2.18, 0.0], "color": "#ffe066", "roughness": 0.2, "metalness": 0.65, "emissive": "#ffcc33"},
				{"shape": "sphere", "args": [0.06], "position": [0.46, 0.68, 0.18], "color": "#e62e36", "roughness": 0.25, "emissive": "#d9262e"},
				{"shape": "sphere", "args": [0.06], "position": [-0.44, 0.72, 0.22], "color": "#ffd24d", "roughness": 0.25, "emissive": "#f2b824"},
				{"shape": "sphere", "args": [0.06], "position": [0.18, 0.70, -0.46], "color": "#5cc2ff", "roughness": 0.25, "emissive": "#3da6f5"},
				{"shape": "sphere", "args": [0.055], "position": [-0.36, 1.18, -0.18], "color": "#e62e36", "roughness": 0.25, "emissive": "#d9262e"},
				{"shape": "sphere", "args": [0.055], "position": [0.34, 1.22, -0.16], "color": "#ffd24d", "roughness": 0.25, "emissive": "#f2b824"},
				{"shape": "sphere", "args": [0.055], "position": [0.04, 1.20, 0.38], "color": "#fff2bd", "roughness": 0.22, "emissive": "#ffdf78"},
				{"shape": "sphere", "args": [0.05], "position": [-0.20, 1.64, 0.18], "color": "#e62e36", "roughness": 0.25, "emissive": "#d9262e"},
				{"shape": "sphere", "args": [0.05], "position": [0.22, 1.66, 0.14], "color": "#ffd24d", "roughness": 0.25, "emissive": "#f2b824"},
				{"shape": "sphere", "args": [0.05], "position": [0.0, 1.68, -0.24], "color": "#5cc2ff", "roughness": 0.25, "emissive": "#3da6f5"},
			],
		},
		{
			"id": "cat_xmas_stocking",
			"name": "壁炉红绒圣诞袜",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "墙面挂饰", "可收惊喜"],
			"category": "decor",
			"placement": "wall",
			"boundingSize": [0.34, 0.56, 0.18],
			"quest": {
				"title": "挂起红绒圣诞袜",
				"flavorText": "挂在壁炉或窗边，等圣诞老人塞礼物",
				"requirements": [
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.20, 0.10, 0.12], "position": [0.0, 0.22, 0.07], "color": "#f6f2eb", "roughness": 0.92},
				{"shape": "box", "args": [0.16, 0.28, 0.10], "position": [0.0, 0.04, 0.06], "color": "#cc242b", "roughness": 0.85},
				{"shape": "box", "args": [0.24, 0.13, 0.10], "position": [0.05, -0.13, 0.06], "color": "#cc242b", "roughness": 0.85},
				{"shape": "sphere", "args": [0.068], "position": [0.16, -0.13, 0.06], "color": "#f4efe6", "roughness": 0.9},
				{"shape": "sphere", "args": [0.032], "position": [-0.06, 0.18, 0.13], "color": "#f5c84c", "roughness": 0.28, "metalness": 0.8, "emissive": "#d9a226"},
				{"shape": "cylinder", "args": [0.018, 0.018, 0.16, 8], "position": [-0.04, 0.29, 0.07], "rotation": [0.0, 0.0, 0.28], "color": "#f5f5f5", "roughness": 0.45},
				{"shape": "sphere", "args": [0.024], "position": [-0.07, 0.36, 0.07], "color": "#d9262e", "roughness": 0.45},
			],
		},
		{
			"id": "cat_xmas_wreath",
			"name": "冬青松枝圣诞花环",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "暖光开关", "墙面挂饰"],
			"category": "lighting",
			"placement": "wall",
			"boundingSize": [0.64, 0.64, 0.16],
			"quest": {
				"title": "常青圣诞花环",
				"flavorText": "松枝间缀着红浆果和一串小灯",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffcb70",
				"intensity": 1.3,
				"distance": 4.8,
				"position": [0.0, 0.0, 0.18],
			},
			"parts": [
				{"shape": "torus", "args": [0.24, 0.065, 18], "position": [0.0, 0.0, 0.06], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#1f5a32", "roughness": 0.86},
				{"shape": "box", "args": [0.16, 0.07, 0.04], "position": [-0.07, -0.24, 0.10], "rotation": [0.0, 0.0, 0.35], "color": "#d4242c", "roughness": 0.5},
				{"shape": "box", "args": [0.16, 0.07, 0.04], "position": [0.07, -0.24, 0.10], "rotation": [0.0, 0.0, -0.35], "color": "#d4242c", "roughness": 0.5},
				{"shape": "sphere", "args": [0.032], "position": [0.0, 0.24, 0.11], "color": "#ffd254", "roughness": 0.25, "emissive": "#f2b824"},
				{"shape": "sphere", "args": [0.032], "position": [0.22, 0.08, 0.11], "color": "#e62e36", "roughness": 0.3, "emissive": "#b81d24"},
				{"shape": "sphere", "args": [0.032], "position": [-0.22, 0.08, 0.11], "color": "#e62e36", "roughness": 0.3, "emissive": "#b81d24"},
				{"shape": "sphere", "args": [0.028], "position": [0.16, -0.15, 0.11], "color": "#fff0b3", "roughness": 0.2, "emissive": "#ffd066"},
				{"shape": "sphere", "args": [0.028], "position": [-0.16, -0.15, 0.11], "color": "#fff0b3", "roughness": 0.2, "emissive": "#ffd066"},
			],
		},
		{
			"id": "cat_xmas_gift_pile",
			"name": "红金丝带圣诞礼物堆",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "树下装饰"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.84, 0.56, 0.72],
			"quest": {
				"title": "满载心意的礼盒堆",
				"flavorText": "彩纸包好，系上缎带",
				"requirements": [
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.40, 0.34, 0.38], "position": [-0.16, 0.17, 0.02], "color": "#cc242b", "roughness": 0.52},
				{"shape": "box", "args": [0.42, 0.36, 0.07], "position": [-0.16, 0.18, 0.02], "color": "#f5c84c", "roughness": 0.3, "metalness": 0.55},
				{"shape": "box", "args": [0.07, 0.36, 0.40], "position": [-0.16, 0.18, 0.02], "color": "#f5c84c", "roughness": 0.3, "metalness": 0.55},
				{"shape": "box", "args": [0.30, 0.26, 0.30], "position": [0.22, 0.13, 0.08], "rotation": [0.0, 0.25, 0.0], "color": "#1e6e3e", "roughness": 0.52},
				{"shape": "box", "args": [0.32, 0.28, 0.06], "position": [0.22, 0.14, 0.08], "rotation": [0.0, 0.25, 0.0], "color": "#e63940", "roughness": 0.35},
				{"shape": "box", "args": [0.22, 0.20, 0.22], "position": [-0.12, 0.44, -0.02], "rotation": [0.0, -0.3, 0.0], "color": "#e8c054", "roughness": 0.38, "metalness": 0.45},
				{"shape": "box", "args": [0.24, 0.22, 0.05], "position": [-0.12, 0.45, -0.02], "rotation": [0.0, -0.3, 0.0], "color": "#cc242b", "roughness": 0.4},
			],
		},
		{
			"id": "cat_xmas_snowman_lamp",
			"name": "暖光小雪人庭院灯",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "暖光开关", "室内/院落"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [0.68, 1.28, 0.68],
			"quest": {
				"title": "提灯雪人伙伴",
				"flavorText": "雪人围着红围巾，手里还提着灯",
				"requirements": [
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffca78",
				"intensity": 2.0,
				"distance": 7.0,
				"position": [0.28, 0.72, 0.18],
			},
			"parts": [
				{"shape": "sphere", "args": [0.28], "position": [0.0, 0.26, 0.0], "color": "#f4f7fc", "roughness": 0.8},
				{"shape": "sphere", "args": [0.21], "position": [0.0, 0.66, 0.0], "color": "#f6f9ff", "roughness": 0.8},
				{"shape": "sphere", "args": [0.15], "position": [0.0, 0.96, 0.0], "color": "#f8fbff", "roughness": 0.8},
				{"shape": "torus", "args": [0.14, 0.04, 14], "position": [0.0, 0.83, 0.0], "color": "#d4242c", "roughness": 0.85},
				{"shape": "cone", "args": [0.025, 0.12, 8], "position": [0.0, 0.96, 0.18], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#f57c20", "roughness": 0.6},
				{"shape": "cylinder", "args": [0.19, 0.19, 0.03, 14], "position": [0.0, 1.09, 0.0], "color": "#1e2024", "roughness": 0.75},
				{"shape": "cylinder", "args": [0.12, 0.12, 0.18, 12], "position": [0.0, 1.19, 0.0], "color": "#1e2024", "roughness": 0.75},
				{"shape": "cylinder", "args": [0.06, 0.06, 0.14, 10], "position": [0.28, 0.68, 0.14], "color": "#ffe8a3", "roughness": 0.2, "emissive": "#ffb84d"},
			],
		},
		{
			"id": "cat_xmas_gingerbread",
			"name": "姜饼屋与热红酒点心桌",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "热饮煮茶", "吸引圣诞老人"],
			"category": "living",
			"placement": "surface",
			"boundingSize": [0.66, 0.42, 0.46],
			"quest": {
				"title": "肉桂姜饼与热红酒",
				"flavorText": "姜饼屋配两杯热红酒，能引来圣诞老人",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "废弃船屋 / 溪畔木棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffbc66",
				"intensity": 1.1,
				"distance": 4.2,
				"position": [-0.10, 0.18, 0.0],
			},
			"parts": [
				{"shape": "box", "args": [0.62, 0.035, 0.42], "position": [0.0, 0.018, 0.0], "color": "#6e4a2e", "roughness": 0.8, "tex": "wood_planks"},
				{"shape": "box", "args": [0.26, 0.18, 0.22], "position": [-0.11, 0.125, 0.0], "color": "#a86632", "roughness": 0.82},
				{"shape": "prism", "args": [0.30, 0.15, 0.26], "position": [-0.11, 0.28, 0.0], "color": "#f7f3eb", "roughness": 0.72},
				{"shape": "box", "args": [0.06, 0.07, 0.02], "position": [-0.11, 0.11, 0.115], "color": "#ffdc8a", "roughness": 0.2, "emissive": "#ffae42"},
				{"shape": "cylinder", "args": [0.048, 0.042, 0.11, 12], "position": [0.16, 0.09, 0.06], "color": "#8f1d2c", "roughness": 0.28},
				{"shape": "cylinder", "args": [0.048, 0.042, 0.11, 12], "position": [0.22, 0.09, -0.07], "color": "#8f1d2c", "roughness": 0.28},
				{"shape": "sphere", "args": [0.026], "position": [0.08, 0.055, -0.10], "color": "#d48844", "roughness": 0.75},
				{"shape": "sphere", "args": [0.026], "position": [0.13, 0.055, -0.12], "color": "#d48844", "roughness": 0.75},
			],
		},
		{
			"id": "cat_xmas_candy_cane",
			"name": "发光糖果拐杖路灯",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "暖光开关", "庭院路灯"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [0.42, 1.48, 0.42],
			"quest": {
				"title": "甜蜜糖果路灯",
				"flavorText": "红白相间的拐杖糖路灯",
				"requirements": [
					{"materialId": "scrap_metal", "count": 1, "locationHint": "废弃船屋 / 发电机棚"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffd28a",
				"intensity": 1.8,
				"distance": 6.5,
				"position": [0.08, 1.26, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.18, 0.22, 0.12, 12], "position": [0.0, 0.06, 0.0], "color": "#edf2fa", "roughness": 0.85},
				{"shape": "cylinder", "args": [0.042, 0.045, 0.34, 10], "position": [0.0, 0.28, 0.0], "color": "#f5f5f5", "roughness": 0.38, "emissive": "#ffeedb"},
				{"shape": "cylinder", "args": [0.042, 0.042, 0.30, 10], "position": [0.0, 0.60, 0.0], "color": "#d9262e", "roughness": 0.38, "emissive": "#b81d24"},
				{"shape": "cylinder", "args": [0.042, 0.042, 0.30, 10], "position": [0.0, 0.90, 0.0], "color": "#f5f5f5", "roughness": 0.38, "emissive": "#ffeedb"},
				{"shape": "cylinder", "args": [0.042, 0.042, 0.22, 10], "position": [0.0, 1.16, 0.0], "color": "#d9262e", "roughness": 0.38, "emissive": "#b81d24"},
				{"shape": "torus", "args": [0.12, 0.042, 14], "position": [0.12, 1.28, 0.0], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#f5f5f5", "roughness": 0.35, "emissive": "#ffe8c2"},
			],
		},
		{
			"id": "cat_xmas_snowglobe",
			"name": "水晶雪花音乐球",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "八音盒旋律", "桌面摆件"],
			"category": "lighting",
			"placement": "surface",
			"boundingSize": [0.28, 0.34, 0.28],
			"quest": {
				"title": "掌心雪国八音盒",
				"flavorText": "按 [E] 拧紧发条，听一首圣诞曲",
				"requirements": [
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "废弃船屋 / 溪畔木棚"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#a8dcff",
				"intensity": 1.1,
				"distance": 4.2,
				"position": [0.0, 0.20, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.10, 0.12, 0.09, 16], "position": [0.0, 0.045, 0.0], "color": "#5c3b22", "roughness": 0.72, "tex": "wood_planks"},
				{"shape": "cylinder", "args": [0.095, 0.095, 0.02, 16], "position": [0.0, 0.095, 0.0], "color": "#e0b85c", "roughness": 0.3, "metalness": 0.8},
				{"shape": "sphere", "args": [0.115], "position": [0.0, 0.205, 0.0], "color": "#d8f0ff", "roughness": 0.08, "opacity": 0.38},
				{"shape": "cone", "args": [0.042, 0.10, 8], "position": [-0.03, 0.17, 0.0], "color": "#1e6638", "roughness": 0.8},
				{"shape": "box", "args": [0.055, 0.045, 0.05], "position": [0.035, 0.145, 0.01], "color": "#f0e6d2", "roughness": 0.75},
				{"shape": "prism", "args": [0.065, 0.04, 0.06], "position": [0.035, 0.185, 0.01], "color": "#cc242b", "roughness": 0.6},
				{"shape": "sphere", "args": [0.018], "position": [0.0, 0.26, 0.0], "color": "#fff4cc", "roughness": 0.2, "emissive": "#ffdf80"},
			],
		},
		{
			"id": "cat_xmas_reindeer_statue",
			"name": "鎏金驯鹿暖灯摆件",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "暖光开关", "室内/院落"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [0.58, 1.18, 0.92],
			"quest": {
				"title": "星光驯鹿",
				"flavorText": "金色灯线勾出一头红鼻子驯鹿",
				"requirements": [
					{"materialId": "copper_wire", "count": 2, "locationHint": "废弃发电机棚"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "废弃船屋 / 发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffd278",
				"intensity": 2.2,
				"distance": 7.8,
				"position": [0.0, 0.85, 0.18],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.028, 0.025, 0.44, 8], "position": [-0.12, 0.22, 0.20], "color": "#e0b44c", "roughness": 0.3, "metalness": 0.75, "emissive": "#b88624"},
				{"shape": "cylinder", "args": [0.028, 0.025, 0.44, 8], "position": [0.12, 0.22, 0.20], "color": "#e0b44c", "roughness": 0.3, "metalness": 0.75, "emissive": "#b88624"},
				{"shape": "cylinder", "args": [0.028, 0.025, 0.44, 8], "position": [-0.12, 0.22, -0.22], "color": "#e0b44c", "roughness": 0.3, "metalness": 0.75, "emissive": "#b88624"},
				{"shape": "cylinder", "args": [0.028, 0.025, 0.44, 8], "position": [0.12, 0.22, -0.22], "color": "#e0b44c", "roughness": 0.3, "metalness": 0.75, "emissive": "#b88624"},
				{"shape": "box", "args": [0.30, 0.28, 0.64], "position": [0.0, 0.54, 0.0], "color": "#f0c860", "roughness": 0.32, "metalness": 0.72, "emissive": "#c9962c"},
				{"shape": "cylinder", "args": [0.08, 0.11, 0.32, 10], "position": [0.0, 0.78, 0.24], "rotation": [0.22, 0.0, 0.0], "color": "#f0c860", "roughness": 0.32, "metalness": 0.72, "emissive": "#c9962c"},
				{"shape": "box", "args": [0.18, 0.18, 0.28], "position": [0.0, 0.94, 0.34], "color": "#f2cf6b", "roughness": 0.3, "metalness": 0.7, "emissive": "#c9962c"},
				{"shape": "sphere", "args": [0.042], "position": [0.0, 0.94, 0.50], "color": "#ff2e2e", "roughness": 0.2, "emissive": "#ff2424"},
				{"shape": "box", "args": [0.03, 0.26, 0.03], "position": [-0.08, 1.12, 0.30], "rotation": [0.0, 0.0, 0.28], "color": "#ffe082", "roughness": 0.25, "emissive": "#ffca42"},
				{"shape": "box", "args": [0.03, 0.26, 0.03], "position": [0.08, 1.12, 0.30], "rotation": [0.0, 0.0, -0.28], "color": "#ffe082", "roughness": 0.25, "emissive": "#ffca42"},
			],
		},
		{
			"id": "cat_xmas_nutcracker",
			"name": "复古木偶胡桃夹子",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "经典摆件"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.34, 1.12, 0.34],
			"quest": {
				"title": "冬夜守卫胡桃夹子",
				"flavorText": "木偶穿着红外套，扣子是金色的",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.28, 0.06, 0.28], "position": [0.0, 0.03, 0.0], "color": "#5c3d24", "roughness": 0.8},
				{"shape": "cylinder", "args": [0.045, 0.05, 0.30, 10], "position": [-0.06, 0.21, 0.0], "color": "#1c2a48", "roughness": 0.72},
				{"shape": "cylinder", "args": [0.045, 0.05, 0.30, 10], "position": [0.06, 0.21, 0.0], "color": "#1c2a48", "roughness": 0.72},
				{"shape": "cylinder", "args": [0.11, 0.11, 0.34, 12], "position": [0.0, 0.52, 0.0], "color": "#cc222a", "roughness": 0.65},
				{"shape": "box", "args": [0.24, 0.04, 0.24], "position": [0.0, 0.42, 0.0], "color": "#f0c248", "roughness": 0.32, "metalness": 0.75},
				{"shape": "sphere", "args": [0.10], "position": [0.0, 0.78, 0.0], "color": "#f5d6b8", "roughness": 0.72},
				{"shape": "box", "args": [0.14, 0.08, 0.06], "position": [0.0, 0.73, 0.08], "color": "#f5f5f5", "roughness": 0.85},
				{"shape": "cylinder", "args": [0.11, 0.10, 0.24, 12], "position": [0.0, 0.98, 0.0], "color": "#1e2026", "roughness": 0.65},
				{"shape": "box", "args": [0.16, 0.04, 0.04], "position": [0.0, 0.90, 0.09], "color": "#f0c248", "roughness": 0.3, "metalness": 0.8},
			],
		},
		{
			"id": "cat_xmas_garland",
			"name": "壁挂松枝彩灯花串",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "暖光开关", "墙面横幅"],
			"category": "lighting",
			"placement": "wall",
			"boundingSize": [1.56, 0.32, 0.18],
			"quest": {
				"title": "窗楣彩灯花串",
				"flavorText": "挂在窗前，或沿着壁炉台铺开",
				"requirements": [
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "废弃发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffd078",
				"intensity": 1.6,
				"distance": 6.0,
				"position": [0.0, 0.0, 0.22],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.06, 0.06, 1.48, 10], "position": [0.0, 0.02, 0.06], "rotation": [0.0, 0.0, PI * 0.5], "color": "#1e5932", "roughness": 0.86},
				{"shape": "sphere", "args": [0.04], "position": [-0.58, -0.02, 0.11], "color": "#e62e36", "roughness": 0.25, "emissive": "#d42028"},
				{"shape": "sphere", "args": [0.04], "position": [-0.28, -0.04, 0.11], "color": "#ffd24d", "roughness": 0.25, "emissive": "#f2b824"},
				{"shape": "sphere", "args": [0.04], "position": [0.0, -0.05, 0.11], "color": "#fff2bd", "roughness": 0.22, "emissive": "#ffdf78"},
				{"shape": "sphere", "args": [0.04], "position": [0.28, -0.04, 0.11], "color": "#e62e36", "roughness": 0.25, "emissive": "#d42028"},
				{"shape": "sphere", "args": [0.04], "position": [0.58, -0.02, 0.11], "color": "#ffd24d", "roughness": 0.25, "emissive": "#f2b824"},
			],
		},
		{
			"id": "cat_xmas_sleigh_bench",
			"name": "圣诞雪橇双人长椅",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "festival",
			"festival": "christmas",
			"tags": ["圣诞限定", "可坐下观景", "室内/院落"],
			"category": "seating",
			"placement": "floor",
			"boundingSize": [1.46, 0.92, 0.78],
			"quest": {
				"title": "雪橇观景长椅",
				"flavorText": "红漆金边的雪橇，改成了一张长椅",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "废弃船屋 / 发电机棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.42, 0.06, 0.06], "position": [0.0, 0.03, 0.30], "color": "#e0b44c", "roughness": 0.32, "metalness": 0.78},
				{"shape": "box", "args": [1.42, 0.06, 0.06], "position": [0.0, 0.03, -0.30], "color": "#e0b44c", "roughness": 0.32, "metalness": 0.78},
				{"shape": "box", "args": [0.08, 0.32, 0.62], "position": [-0.46, 0.20, 0.0], "color": "#d4a442", "roughness": 0.35, "metalness": 0.75},
				{"shape": "box", "args": [0.08, 0.32, 0.62], "position": [0.46, 0.20, 0.0], "color": "#d4a442", "roughness": 0.35, "metalness": 0.75},
				{"shape": "box", "args": [1.26, 0.14, 0.66], "position": [0.0, 0.40, 0.0], "color": "#b82028", "roughness": 0.55},
				{"shape": "box", "args": [1.18, 0.10, 0.56], "position": [0.0, 0.51, 0.02], "color": "#f4ead8", "roughness": 0.9},
				{"shape": "box", "args": [1.26, 0.44, 0.10], "position": [0.0, 0.68, -0.28], "rotation": [-0.14, 0.0, 0.0], "color": "#b82028", "roughness": 0.55},
				{"shape": "box", "args": [0.10, 0.28, 0.66], "position": [-0.60, 0.58, 0.0], "color": "#c9242c", "roughness": 0.55},
				{"shape": "box", "args": [0.10, 0.28, 0.66], "position": [0.60, 0.58, 0.0], "color": "#c9242c", "roughness": 0.55},
			],
		},

		# ===================== 现代豪宅精选 (modern_luxury) =====================
		{
			"id": "cat_modern_l_sofa",
			"name": "现代灰布L型转角大沙发",
			"catalog_tags": {"light": null, "shield": null, "mute": "mid", "warm": null, "calm": "low"},
			"catalogCategory": "modern_luxury",
			"tags": ["可坐下观景", "现代客厅"],
			"category": "seating",
			"placement": "floor",
			"boundingSize": [2.8, 0.88, 2.2],
			"quest": {
				"title": "云端客厅主角",
				"flavorText": "深灰布艺沙发，沿客厅墙角摆放",
				"requirements": [
					{"materialId": "rough_fabric", "count": 4, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆 / 旧屋窗框料堆"},
				],
			},
			"parts": [
				# Main long sofa section (along X)
				{"shape": "box", "args": [2.70, 0.28, 0.92], "position": [0.0, 0.18, -0.62], "color": "#5d626a", "roughness": 0.88, "tex": "fabric"},
				{"shape": "box", "args": [2.52, 0.16, 0.82], "position": [0.0, 0.39, -0.58], "color": "#6d737c", "roughness": 0.86, "tex": "fabric"},
				{"shape": "box", "args": [2.70, 0.56, 0.22], "position": [0.0, 0.58, -0.98], "color": "#585d65", "roughness": 0.88, "tex": "fabric"},
				# Chaise / L-return wing (along +Z on left side)
				{"shape": "box", "args": [0.94, 0.28, 1.32], "position": [-0.88, 0.18, 0.46], "color": "#5d626a", "roughness": 0.88, "tex": "fabric"},
				{"shape": "box", "args": [0.84, 0.16, 1.24], "position": [-0.86, 0.39, 0.44], "color": "#6d737c", "roughness": 0.86, "tex": "fabric"},
				{"shape": "box", "args": [0.22, 0.56, 1.32], "position": [-1.24, 0.58, 0.46], "color": "#585d65", "roughness": 0.88, "tex": "fabric"},
				# Right armrest + brass stud trim
				{"shape": "box", "args": [0.20, 0.42, 0.92], "position": [1.26, 0.44, -0.62], "color": "#555a62", "roughness": 0.88, "tex": "fabric"},
				{"shape": "box", "args": [0.04, 0.34, 0.04], "position": [1.35, 0.44, -0.18], "color": "#c8b594", "roughness": 0.35, "metalness": 0.72},
				# Accent throw pillows (cream & warm stripe)
				{"shape": "box", "args": [0.42, 0.36, 0.16], "position": [-0.82, 0.62, -0.78], "rotation": [-0.18, 0.28, 0.05], "color": "#f1eee8", "roughness": 0.92, "tex": "fabric"},
				{"shape": "box", "args": [0.42, 0.36, 0.16], "position": [0.88, 0.62, -0.78], "rotation": [-0.18, -0.25, -0.05], "color": "#f1eee8", "roughness": 0.92, "tex": "fabric"},
				{"shape": "box", "args": [0.46, 0.32, 0.16], "position": [-0.96, 0.60, 0.42], "rotation": [0.05, 1.35, -0.16], "color": "#d8c6b0", "roughness": 0.90, "tex": "fabric"},
				{"shape": "box", "args": [0.38, 0.34, 0.15], "position": [0.08, 0.62, -0.80], "rotation": [-0.16, 0.08, 0.0], "color": "#e5e2dc", "roughness": 0.92, "tex": "fabric"},
			],
		},
		{
			"id": "cat_modern_coffee_table",
			"name": "黑胡桃木大茶几与茶盘组",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["现代客厅", "精致软装"],
			"category": "living",
			"placement": "floor",
			"boundingSize": [1.55, 0.56, 0.92],
			"quest": {
				"title": "慢享茶几时光",
				"flavorText": "胡桃木桌面够宽，摆得下一套茶具",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆 / 旧屋窗框料堆"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边船屋 / 江畔旧渡栈"},
				],
			},
			"parts": [
				# Dark walnut plank tabletop & sturdy trestle legs
				{"shape": "box", "args": [1.52, 0.08, 0.88], "position": [0.0, 0.42, 0.0], "color": "#3d332c", "roughness": 0.68, "tex": "wood_planks"},
				{"shape": "box", "args": [1.34, 0.05, 0.72], "position": [0.0, 0.14, 0.0], "color": "#352c26", "roughness": 0.74, "tex": "wood_planks"},
				{"shape": "box", "args": [0.10, 0.40, 0.76], "position": [-0.62, 0.20, 0.0], "color": "#2f2722", "roughness": 0.75},
				{"shape": "box", "args": [0.10, 0.40, 0.76], "position": [0.62, 0.20, 0.0], "color": "#2f2722", "roughness": 0.75},
				# White ceramic serving tray + teapot & mugs
				{"shape": "box", "args": [0.46, 0.03, 0.34], "position": [0.36, 0.475, 0.10], "color": "#f4f2ee", "roughness": 0.35},
				{"shape": "cylinder", "args": [0.055, 0.07, 0.14, 12], "position": [0.32, 0.55, 0.06], "color": "#ece9e2", "roughness": 0.32},
				{"shape": "cylinder", "args": [0.036, 0.036, 0.075, 10], "position": [0.46, 0.52, 0.14], "color": "#f6f4f0", "roughness": 0.32},
				# Stacked art books
				{"shape": "box", "args": [0.32, 0.045, 0.24], "position": [-0.42, 0.48, 0.12], "rotation": [0.0, 0.14, 0.0], "color": "#e8e3d8", "roughness": 0.82},
				{"shape": "box", "args": [0.28, 0.04, 0.21], "position": [-0.41, 0.52, 0.11], "rotation": [0.0, -0.08, 0.0], "color": "#3c4654", "roughness": 0.78},
				# Small accent fern pot
				{"shape": "cylinder", "args": [0.07, 0.06, 0.10, 12], "position": [-0.28, 0.51, -0.22], "color": "#d8d3cb", "roughness": 0.65},
				{"shape": "sphere", "args": [0.12], "position": [-0.28, 0.62, -0.22], "color": "#45743f", "roughness": 0.85},
				# Mini tabletop lamp
				{"shape": "cylinder", "args": [0.075, 0.085, 0.12, 12], "position": [0.02, 0.58, -0.18], "color": "#faf5e8", "roughness": 0.6, "emissive": "#ffcf85"},
			],
		},
		{
			"id": "cat_shaggy_rug",
			"name": "奶油色长毛绒大地毯",
			"catalog_tags": {"light": null, "shield": null, "mute": "high", "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["可自由行走", "现代客厅"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [2.8, 0.05, 2.1],
			"quest": {
				"title": "踩在云朵上",
				"flavorText": "厚绒线织成细条纹",
				"requirements": [
					{"materialId": "rough_fabric", "count": 3, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [2.80, 0.032, 2.10], "position": [0.0, 0.016, 0.0], "color": "#ece2d0", "roughness": 0.96, "tex": "fabric", "uvScale": 2.4},
				{"shape": "box", "args": [2.62, 0.018, 1.92], "position": [0.0, 0.034, 0.0], "color": "#f4ecdc", "roughness": 0.98, "tex": "fabric", "uvScale": 3.0},
			],
		},
		{
			"id": "cat_modern_stone_fireplace",
			"name": "现代挑高石砌壁炉与油画",
			"catalog_tags": {"light": "high", "shield": null, "mute": null, "warm": "high", "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["暖光开关", "石壁炉"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [1.85, 2.65, 0.72],
			"quest": {
				"title": "轻奢壁炉墙",
				"flavorText": "石砌壁炉直通屋顶，炉膛上方挂着油画",
				"requirements": [
					{"materialId": "weathered_stone", "count": 4, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "scrap_metal", "count": 2, "locationHint": "发电机棚 / 废弃船屋"},
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ff9642",
				"intensity": 3.6,
				"distance": 12.0,
				"position": [0.0, 0.65, 0.25],
			},
			"parts": [
				# Wide stone hearth base & lower surround
				{"shape": "box", "args": [1.84, 0.16, 0.72], "position": [0.0, 0.08, 0.02], "color": "#8c765c", "roughness": 0.88, "tex": "stone_wall"},
				{"shape": "box", "args": [1.68, 0.96, 0.56], "position": [0.0, 0.64, -0.04], "color": "#9e8567", "roughness": 0.90, "tex": "stone_wall"},
				# Recessed black metal modern linear firebox + glowing orange embers
				{"shape": "box", "args": [1.10, 0.46, 0.14], "position": [0.0, 0.56, 0.20], "color": "#1a1c20", "roughness": 0.45, "metalness": 0.7},
				{"shape": "box", "args": [0.92, 0.16, 0.06], "position": [0.0, 0.48, 0.24], "color": "#ff8e2b", "roughness": 0.25, "emissive": "#ff6a14"},
				{"shape": "cone", "args": [0.10, 0.24, 8], "position": [-0.24, 0.56, 0.24], "color": "#ffaa3c", "roughness": 0.2, "emissive": "#ff7a1c"},
				{"shape": "cone", "args": [0.11, 0.28, 8], "position": [0.02, 0.58, 0.24], "color": "#ff962b", "roughness": 0.2, "emissive": "#ff6414"},
				{"shape": "cone", "args": [0.09, 0.22, 8], "position": [0.26, 0.55, 0.24], "color": "#ffb248", "roughness": 0.2, "emissive": "#ff7e24"},
				# Thick solid walnut mantel beam
				{"shape": "box", "args": [1.78, 0.14, 0.64], "position": [0.0, 1.18, 0.0], "color": "#6b4c32", "roughness": 0.75, "tex": "wood_planks"},
				# Tall upper stone chimney breast
				{"shape": "box", "args": [1.46, 1.42, 0.48], "position": [0.0, 1.96, -0.06], "color": "#bda280", "roughness": 0.88, "tex": "stone_wall"},
				# Framed classical oil painting mounted above mantel
				{"shape": "box", "args": [0.96, 1.12, 0.06], "position": [0.0, 1.94, 0.19], "color": "#947442", "roughness": 0.42, "metalness": 0.55},
				{"shape": "box", "args": [0.84, 1.00, 0.04], "position": [0.0, 1.94, 0.21], "color": "#4c3b2c", "roughness": 0.65},
				{"shape": "sphere", "args": [0.22], "position": [0.02, 1.88, 0.22], "color": "#d6bf9e", "roughness": 0.72},
			],
		},
		{
			"id": "cat_iron_chandelier",
			"name": "工业风黑铁几何吊灯",
			"catalog_tags": {"light": "mid", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["暖光开关", "天花板吊灯"],
			"category": "lighting",
			"placement": "ceiling",
			"boundingSize": [0.76, 0.92, 0.76],
			"quest": {
				"title": "几何光影吊灯",
				"flavorText": "黑铁灯架里装着四盏蜡烛灯",
				"requirements": [
					{"materialId": "scrap_metal", "count": 2, "locationHint": "发电机棚 / 废弃船屋"},
					{"materialId": "copper_wire", "count": 2, "locationHint": "发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffd08a",
				"intensity": 3.4,
				"distance": 12.5,
				"position": [0.0, 0.30, 0.0],
			},
			"parts": [
				# Ceiling canopy & suspension rod
				{"shape": "cylinder", "args": [0.09, 0.09, 0.04, 14], "position": [0.0, 0.90, 0.0], "color": "#1a1d22", "roughness": 0.38, "metalness": 0.8},
				{"shape": "cylinder", "args": [0.015, 0.015, 0.32, 8], "position": [0.0, 0.74, 0.0], "color": "#1a1d22", "roughness": 0.38, "metalness": 0.8},
				# Black iron geometric cage frame (top square, bottom square, 4 corner struts)
				{"shape": "box", "args": [0.58, 0.03, 0.03], "position": [0.0, 0.56, 0.29], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.58, 0.03, 0.03], "position": [0.0, 0.56, -0.29], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.03, 0.03, 0.58], "position": [0.29, 0.56, 0.0], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.03, 0.03, 0.58], "position": [-0.29, 0.56, 0.0], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.46, 0.03, 0.03], "position": [0.0, 0.08, 0.23], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.46, 0.03, 0.03], "position": [0.0, 0.08, -0.23], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.03, 0.03, 0.46], "position": [0.23, 0.08, 0.0], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.03, 0.03, 0.46], "position": [-0.23, 0.08, 0.0], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.028, 0.50, 0.028], "position": [0.26, 0.32, 0.26], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.028, 0.50, 0.028], "position": [-0.26, 0.32, 0.26], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.028, 0.50, 0.028], "position": [0.26, 0.32, -0.26], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.028, 0.50, 0.028], "position": [-0.26, 0.32, -0.26], "color": "#1b1e24", "roughness": 0.38, "metalness": 0.82},
				# 4 central warm glowing candle bulbs
				{"shape": "cylinder", "args": [0.018, 0.018, 0.16, 8], "position": [0.10, 0.24, 0.10], "color": "#fff5dc", "roughness": 0.25, "emissive": "#ffbe62"},
				{"shape": "cylinder", "args": [0.018, 0.018, 0.16, 8], "position": [-0.10, 0.24, 0.10], "color": "#fff5dc", "roughness": 0.25, "emissive": "#ffbe62"},
				{"shape": "cylinder", "args": [0.018, 0.018, 0.16, 8], "position": [0.10, 0.24, -0.10], "color": "#fff5dc", "roughness": 0.25, "emissive": "#ffbe62"},
				{"shape": "cylinder", "args": [0.018, 0.018, 0.16, 8], "position": [-0.10, 0.24, -0.10], "color": "#fff5dc", "roughness": 0.25, "emissive": "#ffbe62"},
			],
		},
		{
			"id": "cat_vintage_gramophone",
			"name": "复古银号角留声机",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "high"},
			"catalogCategory": "modern_luxury",
			"tags": ["可播放音乐", "轻奢典藏"],
			"category": "lifestyle",
			"placement": "floor",
			"boundingSize": [0.62, 1.18, 0.62],
			"quest": {
				"title": "流金岁月留声机",
				"flavorText": "实木边桌上放着一台银号角留声机",
				"requirements": [
					{"materialId": "scrap_metal", "count": 2, "locationHint": "发电机棚 / 废弃船屋"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "发电机棚"},
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				# Side stand table
				{"shape": "box", "args": [0.54, 0.05, 0.54], "position": [0.0, 0.62, 0.0], "color": "#6f533c", "roughness": 0.72, "tex": "wood_planks"},
				{"shape": "box", "args": [0.05, 0.60, 0.05], "position": [-0.22, 0.30, -0.22], "color": "#58402e", "roughness": 0.78},
				{"shape": "box", "args": [0.05, 0.60, 0.05], "position": [0.22, 0.30, -0.22], "color": "#58402e", "roughness": 0.78},
				{"shape": "box", "args": [0.05, 0.60, 0.05], "position": [-0.22, 0.30, 0.22], "color": "#58402e", "roughness": 0.78},
				{"shape": "box", "args": [0.05, 0.60, 0.05], "position": [0.22, 0.30, 0.22], "color": "#58402e", "roughness": 0.78},
				# Wooden gramophone plinth & black vinyl disc
				{"shape": "box", "args": [0.36, 0.14, 0.36], "position": [0.0, 0.71, 0.0], "color": "#5a3c26", "roughness": 0.55, "tex": "wood_floor"},
				{"shape": "cylinder", "args": [0.14, 0.14, 0.018, 18], "position": [0.0, 0.79, 0.0], "color": "#16181c", "roughness": 0.22, "metalness": 0.35},
				# Brushed silver acoustic horn
				{"shape": "cylinder", "args": [0.03, 0.035, 0.22, 12], "position": [0.0, 0.89, -0.10], "rotation": [0.32, 0.0, 0.0], "color": "#c8ccd0", "roughness": 0.24, "metalness": 0.88},
				{"shape": "cone", "args": [0.22, 0.36, 18], "position": [0.0, 1.02, 0.04], "rotation": [-1.22, 0.0, 0.0], "color": "#d8dce0", "roughness": 0.20, "metalness": 0.90},
			],
		},
		{
			"id": "cat_living_plant_wall",
			"name": "垂直生态绿植墙",
			"catalog_tags": {"light": null, "shield": null, "mute": "low", "warm": null, "calm": "mid"},
			"catalogCategory": "modern_luxury",
			"tags": ["墙面挂件", "现代自然感"],
			"category": "decor",
			"placement": "wall",
			"boundingSize": [1.55, 1.95, 0.24],
			"quest": {
				"title": "把森林挂上墙",
				"flavorText": "把一面墙留给绿植",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.52, 1.90, 0.08], "position": [0.0, 0.95, 0.04], "color": "#263824", "roughness": 0.92},
				{"shape": "sphere", "args": [0.26], "position": [-0.42, 1.52, 0.12], "color": "#3c7234", "roughness": 0.86},
				{"shape": "sphere", "args": [0.28], "position": [0.10, 1.60, 0.13], "color": "#558c3c", "roughness": 0.86},
				{"shape": "sphere", "args": [0.24], "position": [0.48, 1.46, 0.11], "color": "#34642c", "roughness": 0.88},
				{"shape": "sphere", "args": [0.30], "position": [-0.36, 1.05, 0.14], "color": "#4f8638", "roughness": 0.85},
				{"shape": "sphere", "args": [0.27], "position": [0.22, 1.02, 0.12], "color": "#2e5e2a", "roughness": 0.88},
				{"shape": "sphere", "args": [0.25], "position": [0.50, 0.88, 0.12], "color": "#649c44", "roughness": 0.84},
				{"shape": "sphere", "args": [0.28], "position": [-0.40, 0.52, 0.13], "color": "#36682e", "roughness": 0.88},
				{"shape": "sphere", "args": [0.26], "position": [0.12, 0.48, 0.12], "color": "#4c8236", "roughness": 0.86},
				{"shape": "sphere", "args": [0.24], "position": [0.46, 0.36, 0.11], "color": "#3d7232", "roughness": 0.88},
			],
		},
		{
			"id": "cat_freestanding_bathtub",
			"name": "极简椭圆独立大浴缸",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "high"},
			"catalogCategory": "modern_luxury",
			"tags": ["可坐下泡汤", "现代卫浴"],
			"category": "lifestyle",
			"placement": "floor",
			"boundingSize": [1.72, 0.68, 0.86],
			"quest": {
				"title": "全景泡澡时光",
				"flavorText": "白瓷浴缸可以独立摆放",
				"requirements": [
					{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "发电机棚 / 废弃船屋"},
				],
			},
			"parts": [
				# Sleek white sculpted ceramic tub shell
				{"shape": "cylinder", "args": [0.44, 0.36, 0.58, 20], "position": [-0.40, 0.30, 0.0], "color": "#f6f5f2", "roughness": 0.18},
				{"shape": "cylinder", "args": [0.44, 0.36, 0.58, 20], "position": [0.40, 0.30, 0.0], "color": "#f6f5f2", "roughness": 0.18},
				{"shape": "box", "args": [0.82, 0.58, 0.82], "position": [0.0, 0.30, 0.0], "color": "#f6f5f2", "roughness": 0.18},
				# Warm clear bath water surface inside
				{"shape": "box", "args": [1.22, 0.05, 0.64], "position": [0.0, 0.54, 0.0], "color": "#7bc4db", "roughness": 0.08, "opacity": 0.78},
				# Matte black freestanding floor filler faucet
				{"shape": "cylinder", "args": [0.025, 0.032, 0.86, 12], "position": [0.0, 0.43, -0.48], "color": "#1a1d22", "roughness": 0.32, "metalness": 0.85},
				{"shape": "box", "args": [0.04, 0.04, 0.24], "position": [0.0, 0.84, -0.38], "color": "#1a1d22", "roughness": 0.32, "metalness": 0.85},
			],
		},
		{
			"id": "cat_double_vanity",
			"name": "大理石双盆洗漱台与灯镜",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["暖光开关", "现代卫浴"],
			"category": "living",
			"placement": "floor",
			"boundingSize": [1.65, 2.05, 0.58],
			"quest": {
				"title": "轻奢双人卫浴台",
				"flavorText": "大理石台面上并排放着两只白瓷盆",
				"requirements": [
					{"materialId": "weathered_stone", "count": 2, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边船屋 / 江畔旧渡栈"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffebd0",
				"intensity": 1.6,
				"distance": 6.0,
				"position": [0.0, 1.55, 0.15],
			},
			"parts": [
				# Vanity cabinet + marble countertop
				{"shape": "box", "args": [1.60, 0.74, 0.54], "position": [0.0, 0.37, 0.0], "color": "#cbc8c2", "roughness": 0.72, "tex": "plaster"},
				{"shape": "box", "args": [1.64, 0.07, 0.58], "position": [0.0, 0.78, 0.0], "color": "#f2f0ec", "roughness": 0.24, "tex": "marble"},
				# Dual white oval vessel sinks
				{"shape": "cylinder", "args": [0.22, 0.18, 0.14, 18], "position": [-0.42, 0.88, 0.04], "color": "#fafafa", "roughness": 0.16},
				{"shape": "cylinder", "args": [0.22, 0.18, 0.14, 18], "position": [0.42, 0.88, 0.04], "color": "#fafafa", "roughness": 0.16},
				# Matte black faucets
				{"shape": "cylinder", "args": [0.018, 0.02, 0.22, 10], "position": [-0.42, 0.92, -0.18], "color": "#1a1d22", "roughness": 0.3, "metalness": 0.85},
				{"shape": "cylinder", "args": [0.018, 0.02, 0.22, 10], "position": [0.42, 0.92, -0.18], "color": "#1a1d22", "roughness": 0.3, "metalness": 0.85},
				# Large framed mirror + warm backlit glow strip
				{"shape": "box", "args": [1.46, 0.92, 0.04], "position": [0.0, 1.54, -0.25], "color": "#b4b8be", "roughness": 0.35, "metalness": 0.6},
				{"shape": "box", "args": [1.36, 0.82, 0.05], "position": [0.0, 1.54, -0.24], "color": "#d4e6f2", "roughness": 0.06, "metalness": 0.88},
				{"shape": "box", "args": [1.48, 0.04, 0.04], "position": [0.0, 2.02, -0.24], "color": "#fff4dc", "roughness": 0.2, "emissive": "#ffd898"},
			],
		},
		{
			"id": "cat_washer_dryer_tower",
			"name": "叠放式滚筒洗烘一体塔",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["现代家政间", "生活质感"],
			"category": "living",
			"placement": "floor",
			"boundingSize": [1.32, 1.88, 0.68],
			"quest": {
				"title": "现代洗烘家政角",
				"flavorText": "洗衣机和烘干机上下叠放，省出一块地",
				"requirements": [
					{"materialId": "scrap_metal", "count": 3, "locationHint": "发电机棚 / 废弃船屋"},
					{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边船屋 / 江畔旧渡栈"},
				],
			},
			"parts": [
				# Stacked wood surround cabinet
				{"shape": "box", "args": [0.74, 1.80, 0.66], "position": [0.26, 0.90, 0.0], "color": "#a8a29a", "roughness": 0.78, "tex": "wood_planks"},
				# Lower & Upper white front-load machines
				{"shape": "box", "args": [0.64, 0.82, 0.62], "position": [0.26, 0.44, 0.03], "color": "#f4f5f7", "roughness": 0.28, "metalness": 0.18},
				{"shape": "box", "args": [0.64, 0.82, 0.62], "position": [0.26, 1.32, 0.03], "color": "#f4f5f7", "roughness": 0.28, "metalness": 0.18},
				# Dark tinted circular porthole doors
				{"shape": "cylinder", "args": [0.22, 0.22, 0.05, 18], "position": [0.26, 0.42, 0.34], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#262b32", "roughness": 0.16, "metalness": 0.55},
				{"shape": "cylinder", "args": [0.22, 0.22, 0.05, 18], "position": [0.26, 1.30, 0.34], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#262b32", "roughness": 0.16, "metalness": 0.55},
				# Side folding counter + laundry hamper + chrome heated towel rail
				{"shape": "box", "args": [0.58, 0.08, 0.62], "position": [-0.38, 0.88, 0.0], "color": "#9a9690", "roughness": 0.65, "tex": "concrete"},
				{"shape": "box", "args": [0.42, 0.58, 0.44], "position": [-0.38, 0.29, 0.02], "color": "#bfb5a6", "roughness": 0.88, "tex": "fabric"},
				{"shape": "box", "args": [0.44, 0.03, 0.04], "position": [-0.38, 1.32, -0.26], "color": "#d4d8de", "roughness": 0.2, "metalness": 0.9},
				{"shape": "box", "args": [0.44, 0.03, 0.04], "position": [-0.38, 1.50, -0.26], "color": "#d4d8de", "roughness": 0.2, "metalness": 0.9},
				{"shape": "box", "args": [0.44, 0.03, 0.04], "position": [-0.38, 1.68, -0.26], "color": "#d4d8de", "roughness": 0.2, "metalness": 0.9},
			],
		},
		{
			"id": "cat_modern_sideboard",
			"name": "法式玄关斗柜与全身镜组",
			"catalog_tags": {"light": null, "shield": null, "mute": "low", "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["玄关门厅", "法式轻奢"],
			"category": "living",
			"placement": "floor",
			"boundingSize": [2.05, 2.02, 0.56],
			"quest": {
				"title": "优雅入户玄关",
				"flavorText": "九格木框，漆面已经磨旧了",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆 / 旧屋窗框料堆"},
					{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边船屋 / 江畔旧渡栈"},
				],
			},
			"parts": [
				# French 9-drawer sideboard dresser
				{"shape": "box", "args": [1.28, 0.84, 0.48], "position": [-0.34, 0.46, 0.0], "color": "#a89c8e", "roughness": 0.72, "tex": "wood_planks"},
				{"shape": "box", "args": [1.34, 0.06, 0.52], "position": [-0.34, 0.90, 0.0], "color": "#968a7c", "roughness": 0.68, "tex": "wood_planks"},
				# Drawer pulls (dark bronze)
				{"shape": "box", "args": [0.16, 0.03, 0.04], "position": [-0.72, 0.70, 0.25], "color": "#282420", "roughness": 0.4, "metalness": 0.75},
				{"shape": "box", "args": [0.16, 0.03, 0.04], "position": [-0.34, 0.70, 0.25], "color": "#282420", "roughness": 0.4, "metalness": 0.75},
				{"shape": "box", "args": [0.16, 0.03, 0.04], "position": [0.04, 0.70, 0.25], "color": "#282420", "roughness": 0.4, "metalness": 0.75},
				# Wall clock above dresser
				{"shape": "cylinder", "args": [0.22, 0.22, 0.04, 20], "position": [-0.34, 1.56, -0.22], "rotation": [PI * 0.5, 0.0, 0.0], "color": "#22252a", "roughness": 0.4, "metalness": 0.7},
				# Tall black-frame full-length mirror + grey upholstered entry bench
				{"shape": "box", "args": [0.64, 1.48, 0.04], "position": [0.68, 1.24, -0.22], "color": "#1c1f24", "roughness": 0.35, "metalness": 0.78},
				{"shape": "box", "args": [0.58, 1.42, 0.05], "position": [0.68, 1.24, -0.21], "color": "#d6e4f0", "roughness": 0.05, "metalness": 0.9},
				{"shape": "box", "args": [0.66, 0.14, 0.42], "position": [0.68, 0.42, 0.06], "color": "#a2a6ae", "roughness": 0.86, "tex": "fabric"},
				{"shape": "box", "args": [0.03, 0.36, 0.38], "position": [0.38, 0.18, 0.06], "color": "#1c1f24", "roughness": 0.38, "metalness": 0.8},
				{"shape": "box", "args": [0.03, 0.36, 0.38], "position": [0.98, 0.18, 0.06], "color": "#1c1f24", "roughness": 0.38, "metalness": 0.8},
			],
		},
		{
			"id": "cat_olive_tree_pot",
			"name": "现代陶盆橄榄树",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "modern_luxury",
			"tags": ["橄榄树", "现代简约"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.85, 2.05, 0.85],
			"quest": {
				"title": "窗畔橄榄绿意",
				"flavorText": "陶盆里的橄榄树朝窗边伸展",
				"requirements": [
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.24, 0.18, 0.42, 16], "position": [0.0, 0.21, 0.0], "color": "#b4b8bc", "roughness": 0.78, "tex": "concrete"},
				{"shape": "cylinder", "args": [0.04, 0.06, 1.05, 10], "position": [0.0, 0.90, 0.0], "rotation": [0.04, 0.0, -0.05], "color": "#7c6b5a", "roughness": 0.9, "tex": "bark"},
				{"shape": "cylinder", "args": [0.025, 0.035, 0.48, 8], "position": [0.14, 1.38, 0.06], "rotation": [0.1, 0.0, -0.45], "color": "#7c6b5a", "roughness": 0.9, "tex": "bark"},
				{"shape": "cylinder", "args": [0.025, 0.035, 0.46, 8], "position": [-0.14, 1.34, -0.05], "rotation": [-0.1, 0.0, 0.48], "color": "#7c6b5a", "roughness": 0.9, "tex": "bark"},
				{"shape": "sphere", "args": [0.34], "position": [0.0, 1.66, 0.0], "color": "#6f8665", "roughness": 0.86},
				{"shape": "sphere", "args": [0.26], "position": [0.26, 1.54, 0.10], "color": "#7d9472", "roughness": 0.86},
				{"shape": "sphere", "args": [0.25], "position": [-0.24, 1.52, -0.08], "color": "#647a5b", "roughness": 0.86},
				{"shape": "sphere", "args": [0.22], "position": [0.06, 1.86, -0.06], "color": "#849c79", "roughness": 0.86},
			],
		},
		{
			"id": "cat_sunken_lounge_nook",
			"name": "窗边下沉式卡座沙发",
			"catalog_tags": {"light": null, "shield": null, "mute": "mid", "warm": null, "calm": "low"},
			"catalogCategory": "modern_luxury",
			"tags": ["可坐下观景", "飘窗书角"],
			"category": "seating",
			"placement": "floor",
			"boundingSize": [2.45, 0.82, 1.05],
			"quest": {
				"title": "全景飘窗卡座",
				"flavorText": "沿窗摆一张带软垫的长椅",
				"requirements": [
					{"materialId": "rough_fabric", "count": 3, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆 / 旧屋窗框料堆"},
				],
			},
			"parts": [
				# Dark wood base plinth
				{"shape": "box", "args": [2.40, 0.24, 0.96], "position": [0.0, 0.12, 0.0], "color": "#2f2c2a", "roughness": 0.72, "tex": "wood_planks"},
				# Plump tufted light-grey bench cushion
				{"shape": "box", "args": [2.36, 0.20, 0.86], "position": [0.0, 0.34, 0.04], "color": "#b4b9c2", "roughness": 0.86, "tex": "fabric"},
				# Backrest bolster + window-ledge book display
				{"shape": "box", "args": [2.40, 0.36, 0.20], "position": [0.0, 0.56, -0.38], "color": "#26282c", "roughness": 0.65},
				{"shape": "box", "args": [0.40, 0.34, 0.14], "position": [-0.88, 0.58, -0.22], "rotation": [-0.18, 0.24, 0.0], "color": "#f0ece4", "roughness": 0.9, "tex": "fabric"},
				{"shape": "box", "args": [0.40, 0.34, 0.14], "position": [0.88, 0.58, -0.22], "rotation": [-0.18, -0.24, 0.0], "color": "#e2ddd4", "roughness": 0.9, "tex": "fabric"},
				{"shape": "box", "args": [0.06, 0.24, 0.16], "position": [-0.18, 0.84, -0.38], "color": "#3c4a5c", "roughness": 0.78},
				{"shape": "box", "args": [0.05, 0.22, 0.16], "position": [-0.11, 0.83, -0.38], "color": "#8c4a3c", "roughness": 0.78},
				{"shape": "box", "args": [0.06, 0.25, 0.16], "position": [-0.04, 0.845, -0.38], "color": "#d8ccb8", "roughness": 0.78},
			],
		},
		{
			"id": "cat_modern_kitchen_island",
			"name": "大理石中岛吧台与双开门冰箱",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": "mid", "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["可煮茶烹饪", "现代厨房"],
			"category": "living",
			"placement": "floor",
			"boundingSize": [2.35, 1.98, 0.92],
			"quest": {
				"title": "开放式轻奢厨房",
				"flavorText": "中岛上装有双槽水池和炉灶",
				"requirements": [
					{"materialId": "weathered_stone", "count": 2, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "scrap_metal", "count": 3, "locationHint": "发电机棚 / 废弃船屋"},
				],
			},
			"parts": [
				# Marble island base & waterfall countertop
				{"shape": "box", "args": [1.36, 0.86, 0.78], "position": [-0.46, 0.43, 0.0], "color": "#34383e", "roughness": 0.65, "tex": "plaster"},
				{"shape": "box", "args": [1.44, 0.08, 0.86], "position": [-0.46, 0.90, 0.0], "color": "#f4f2ee", "roughness": 0.22, "tex": "marble"},
				# Two minimalist bar stools
				{"shape": "cylinder", "args": [0.16, 0.16, 0.06, 14], "position": [-0.78, 0.64, 0.46], "color": "#d4c8b8", "roughness": 0.8, "tex": "fabric"},
				{"shape": "cylinder", "args": [0.025, 0.03, 0.62, 10], "position": [-0.78, 0.31, 0.46], "color": "#1c2026", "roughness": 0.35, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.16, 0.16, 0.06, 14], "position": [-0.14, 0.64, 0.46], "color": "#d4c8b8", "roughness": 0.8, "tex": "fabric"},
				{"shape": "cylinder", "args": [0.025, 0.03, 0.62, 10], "position": [-0.14, 0.31, 0.46], "color": "#1c2026", "roughness": 0.35, "metalness": 0.82},
				# Brushed stainless steel French-door refrigerator
				{"shape": "box", "args": [0.84, 1.92, 0.72], "position": [0.74, 0.96, -0.06], "color": "#cfd4da", "roughness": 0.26, "metalness": 0.78},
				{"shape": "box", "args": [0.02, 1.88, 0.03], "position": [0.74, 0.96, 0.31], "color": "#262a30", "roughness": 0.4},
				{"shape": "box", "args": [0.03, 0.46, 0.04], "position": [0.64, 1.18, 0.33], "color": "#8c929c", "roughness": 0.22, "metalness": 0.9},
				{"shape": "box", "args": [0.03, 0.46, 0.04], "position": [0.84, 1.18, 0.33], "color": "#8c929c", "roughness": 0.22, "metalness": 0.9},
			],
		},
		{
			"id": "cat_modern_staircase",
			"name": "黑钢扶手悬浮楼梯装饰",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["复式空间感", "现代建筑"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [1.25, 2.45, 2.85],
			"quest": {
				"title": "复式悬浮楼梯",
				"flavorText": "白色踏步从墙边伸出",
				"requirements": [
					{"materialId": "scrap_metal", "count": 3, "locationHint": "发电机棚 / 废弃船屋"},
					{"materialId": "weathered_stone", "count": 2, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
				],
			},
			"parts": [
				# 8 floating white marble treads rising along -Z
				{"shape": "box", "args": [1.10, 0.08, 0.30], "position": [0.0, 0.24, 1.20], "color": "#f2f0ec", "roughness": 0.3, "tex": "marble"},
				{"shape": "box", "args": [1.10, 0.08, 0.30], "position": [0.0, 0.52, 0.88], "color": "#f2f0ec", "roughness": 0.3, "tex": "marble"},
				{"shape": "box", "args": [1.10, 0.08, 0.30], "position": [0.0, 0.80, 0.56], "color": "#f2f0ec", "roughness": 0.3, "tex": "marble"},
				{"shape": "box", "args": [1.10, 0.08, 0.30], "position": [0.0, 1.08, 0.24], "color": "#f2f0ec", "roughness": 0.3, "tex": "marble"},
				{"shape": "box", "args": [1.10, 0.08, 0.30], "position": [0.0, 1.36, -0.08], "color": "#f2f0ec", "roughness": 0.3, "tex": "marble"},
				{"shape": "box", "args": [1.10, 0.08, 0.30], "position": [0.0, 1.64, -0.40], "color": "#f2f0ec", "roughness": 0.3, "tex": "marble"},
				{"shape": "box", "args": [1.10, 0.08, 0.30], "position": [0.0, 1.92, -0.72], "color": "#f2f0ec", "roughness": 0.3, "tex": "marble"},
				{"shape": "box", "args": [1.10, 0.08, 0.30], "position": [0.0, 2.20, -1.04], "color": "#f2f0ec", "roughness": 0.3, "tex": "marble"},
				# Black steel diagonal stringer & sleek horizontal handrails
				{"shape": "box", "args": [0.14, 0.18, 3.25], "position": [0.0, 1.12, 0.08], "rotation": [0.72, 0.0, 0.0], "color": "#1a1e24", "roughness": 0.38, "metalness": 0.82},
				{"shape": "box", "args": [0.05, 0.05, 3.25], "position": [-0.54, 1.96, 0.08], "rotation": [0.72, 0.0, 0.0], "color": "#1a1e24", "roughness": 0.35, "metalness": 0.85},
				{"shape": "box", "args": [0.03, 0.03, 3.25], "position": [-0.54, 1.72, 0.08], "rotation": [0.72, 0.0, 0.0], "color": "#1a1e24", "roughness": 0.35, "metalness": 0.85},
				{"shape": "box", "args": [0.03, 0.03, 3.25], "position": [-0.54, 1.48, 0.08], "rotation": [0.72, 0.0, 0.0], "color": "#1a1e24", "roughness": 0.35, "metalness": 0.85},
				{"shape": "box", "args": [0.06, 0.96, 0.06], "position": [-0.54, 0.62, 1.24], "color": "#1a1e24", "roughness": 0.35, "metalness": 0.85},
			],
		},
		{
			"id": "cat_city_skyline_bar",
			"name": "云端大理石酒柜与吧台",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["暖光开关", "摩天公寓绝配"],
			"category": "lighting",
			"placement": "floor",
			"boundingSize": [1.65, 2.05, 0.65],
			"quest": {
				"title": "曼哈顿夜色微醺",
				"flavorText": "酒柜里亮着琥珀色的灯，旁边是大理石吧台",
				"requirements": [
					{"materialId": "salvaged_glass", "count": 2, "locationHint": "江畔旧渡栈 / 湖边船屋"},
					{"materialId": "scrap_metal", "count": 2, "locationHint": "发电机棚 / 废弃船屋"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffbe6b",
				"intensity": 2.4,
				"distance": 8.5,
				"position": [0.0, 1.45, 0.25],
			},
			"parts": [
				# Dark charcoal lower bar cabinet + marble counter
				{"shape": "box", "args": [1.58, 0.88, 0.56], "position": [0.0, 0.44, 0.0], "color": "#20242b", "roughness": 0.52, "metalness": 0.35},
				{"shape": "box", "args": [1.64, 0.07, 0.62], "position": [0.0, 0.92, 0.0], "color": "#eceae4", "roughness": 0.22, "tex": "marble"},
				# Upper backlit brass/black-steel display shelving
				{"shape": "box", "args": [1.52, 1.08, 0.06], "position": [0.0, 1.48, -0.24], "color": "#1a1d22", "roughness": 0.45},
				{"shape": "box", "args": [1.46, 0.04, 0.26], "position": [0.0, 1.32, -0.12], "color": "#262a32", "roughness": 0.4, "metalness": 0.7},
				{"shape": "box", "args": [1.46, 0.04, 0.26], "position": [0.0, 1.72, -0.12], "color": "#262a32", "roughness": 0.4, "metalness": 0.7},
				# Warm LED shelf strip glow
				{"shape": "box", "args": [1.42, 0.025, 0.04], "position": [0.0, 1.30, -0.20], "color": "#ffe2a4", "roughness": 0.2, "emissive": "#ffba5a"},
				{"shape": "box", "args": [1.42, 0.025, 0.04], "position": [0.0, 1.70, -0.20], "color": "#ffe2a4", "roughness": 0.2, "emissive": "#ffba5a"},
				# Amber & emerald crystal bottles + stemware
				{"shape": "cylinder", "args": [0.032, 0.042, 0.24, 10], "position": [-0.46, 1.46, -0.10], "color": "#b85c24", "roughness": 0.14, "opacity": 0.85},
				{"shape": "cylinder", "args": [0.032, 0.042, 0.26, 10], "position": [-0.26, 1.47, -0.10], "color": "#2b6e44", "roughness": 0.14, "opacity": 0.85},
				{"shape": "cylinder", "args": [0.034, 0.044, 0.22, 10], "position": [0.18, 1.45, -0.10], "color": "#d68a2e", "roughness": 0.14, "opacity": 0.85},
				{"shape": "cylinder", "args": [0.030, 0.038, 0.25, 10], "position": [0.42, 1.46, -0.10], "color": "#582436", "roughness": 0.14, "opacity": 0.85},
				{"shape": "cylinder", "args": [0.04, 0.02, 0.14, 10], "position": [-0.15, 1.02, 0.08], "color": "#e4f2fc", "roughness": 0.08, "opacity": 0.45},
				{"shape": "cylinder", "args": [0.04, 0.02, 0.14, 10], "position": [0.02, 1.02, 0.08], "color": "#e4f2fc", "roughness": 0.08, "opacity": 0.45},
			],
		},
		# ===== v0.10.0 CC0 高清写实公寓家具 & 顶楼阁楼套组 =====
		{
			"id": "cat_cc0_modern_sofa",
			"name": "高定现代真皮沙发",
			"catalog_tags": {"light": null, "shield": null, "mute": "mid", "warm": null, "calm": "low"},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "可坐下观景"],
			"category": "furniture",
			"placement": "floor",
			"sittable": true,
			"modelPath": "res://assets/models/furniture/sofa_modern.glb",
			"boundingSize": [2.2, 0.85, 0.95],
			"quest": {
				"title": "云端会客沙发",
				"flavorText": "把沙发朝向落地窗，坐着就能看海湾",
				"requirements": [
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆 / 旧屋窗框料堆"},
				],
			},
			"parts": [
				{"shape": "box", "args": [2.1, 0.42, 0.90], "position": [0.0, 0.25, 0.0], "color": "#8e735b", "roughness": 0.72, "tex": "fabric"},
				{"shape": "box", "args": [2.1, 0.55, 0.22], "position": [0.0, 0.62, -0.34], "color": "#826750", "roughness": 0.75, "tex": "fabric"},
			],
		},
		{
			"id": "cat_cc0_lounge_chair",
			"name": "中古休闲单人沙发",
			"catalog_tags": {"light": null, "shield": null, "mute": "low", "warm": null, "calm": "low"},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "可坐下观景"],
			"category": "furniture",
			"placement": "floor",
			"sittable": true,
			"modelPath": "res://assets/models/furniture/lounge_chair.glb",
			"boundingSize": [0.88, 0.82, 0.88],
			"quest": {
				"title": "窗边阅读单椅",
				"flavorText": "实木椅架，配皮质坐垫",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆 / 旧屋窗框料堆"},
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.78, 0.36, 0.78], "position": [0.0, 0.28, 0.0], "color": "#9b6d4a", "roughness": 0.68},
				{"shape": "box", "args": [0.76, 0.48, 0.16], "position": [0.0, 0.58, -0.32], "color": "#8d6140", "roughness": 0.70},
			],
		},
		{
			"id": "cat_cc0_modern_armchair",
			"name": "极简设计师扶手椅",
			"catalog_tags": {"light": null, "shield": null, "mute": "low", "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "可坐下观景"],
			"category": "furniture",
			"placement": "floor",
			"sittable": true,
			"modelPath": "res://assets/models/furniture/modern_armchair.glb",
			"boundingSize": [0.85, 0.84, 0.82],
			"quest": {
				"title": "现代极简扶手椅",
				"flavorText": "弧形扶手和靠背连成一圈",
				"requirements": [
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "发电机棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [0.76, 0.40, 0.74], "position": [0.0, 0.30, 0.0], "color": "#b4aba0", "roughness": 0.85, "tex": "fabric"},
			],
		},
		{
			"id": "cat_cc0_round_coffee_table",
			"name": "原木圆茶几",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "顶楼阁楼绝配"],
			"category": "furniture",
			"placement": "floor",
			"modelPath": "res://assets/models/furniture/coffee_table_round.glb",
			"boundingSize": [0.95, 0.45, 0.95],
			"quest": {
				"title": "温润实木圆茶几",
				"flavorText": "小圆桌不占地，放在床边刚好",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.46, 0.46, 0.06, 20], "position": [0.0, 0.42, 0.0], "color": "#b0865c", "roughness": 0.62, "tex": "wood"},
			],
		},
		{
			"id": "cat_cc0_modern_coffee_table",
			"name": "轻奢现代长茶几",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "大平层绝配"],
			"category": "furniture",
			"placement": "floor",
			"modelPath": "res://assets/models/furniture/coffee_table_modern.glb",
			"boundingSize": [1.35, 0.44, 0.72],
			"quest": {
				"title": "大平层客厅长茶几",
				"flavorText": "木材和石材拼成的双层茶几",
				"requirements": [
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "scrap_metal", "count": 1, "locationHint": "发电机棚"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.30, 0.06, 0.68], "position": [0.0, 0.40, 0.0], "color": "#9b7450", "roughness": 0.55, "tex": "wood"},
			],
		},
		{
			"id": "cat_cc0_desk_lamp",
			"name": "经典摇臂书桌台灯",
			"catalog_tags": {"light": "low", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "暖光开关"],
			"category": "lighting",
			"placement": "surface",
			"modelPath": "res://assets/models/furniture/desk_lamp_arm.glb",
			"boundingSize": [0.35, 0.58, 0.35],
			"quest": {
				"title": "窗边摇臂工作灯",
				"flavorText": "长灯臂能把光送到书桌中央",
				"requirements": [
					{"materialId": "scrap_metal", "count": 1, "locationHint": "发电机棚"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffd28a",
				"intensity": 2.2,
				"distance": 7.5,
				"position": [0.0, 0.48, 0.12],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.10, 0.12, 0.04, 14], "position": [0.0, 0.02, 0.0], "color": "#2f5e42", "roughness": 0.35, "metalness": 0.6},
				{"shape": "cylinder", "args": [0.015, 0.015, 0.45, 8], "position": [0.0, 0.25, 0.0], "color": "#2f5e42", "roughness": 0.35, "metalness": 0.6},
				{"shape": "cone", "args": [0.11, 0.14, 14], "position": [0.06, 0.48, 0.06], "color": "#2f5e42", "roughness": 0.32, "emissive": "#ffcf82"},
			],
		},
		{
			"id": "cat_cc0_ceiling_lamp",
			"name": "极简现代金属吊灯",
			"catalog_tags": {"light": "mid", "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "暖光开关"],
			"category": "lighting",
			"placement": "ceiling",
			"modelPath": "res://assets/models/furniture/ceiling_lamp_modern.glb",
			"boundingSize": [0.55, 0.72, 0.55],
			"quest": {
				"title": "跃层高空吊灯",
				"flavorText": "金属灯罩把光拢在桌面上",
				"requirements": [
					{"materialId": "scrap_metal", "count": 1, "locationHint": "发电机棚"},
					{"materialId": "copper_wire", "count": 1, "locationHint": "发电机棚"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffda9e",
				"intensity": 3.0,
				"distance": 11.0,
				"position": [0.0, -0.35, 0.0],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.015, 0.015, 0.50, 8], "position": [0.0, 0.45, 0.0], "color": "#1e2228", "roughness": 0.4, "metalness": 0.8},
				{"shape": "cone", "args": [0.24, 0.22, 16], "position": [0.0, 0.14, 0.0], "color": "#242830", "roughness": 0.35, "metalness": 0.75, "emissive": "#ffcf88"},
			],
		},
		{
			"id": "cat_cc0_potted_tall",
			"name": "高大室内观叶盆栽",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "自然绿意"],
			"category": "plant",
			"placement": "floor",
			"modelPath": "res://assets/models/furniture/potted_plant_tall.glb",
			"boundingSize": [0.75, 1.45, 0.75],
			"quest": {
				"title": "窗边高大绿植",
				"flavorText": "放在沙发旁，给叶子留点伸展的地方",
				"requirements": [
					{"materialId": "pine_cones", "count": 2, "locationHint": "松林倒木堆"},
					{"materialId": "weathered_stone", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.18, 0.14, 0.36, 14], "position": [0.0, 0.18, 0.0], "color": "#d6cfc2", "roughness": 0.78},
				{"shape": "sphere", "args": [0.34, 12, 10], "position": [0.0, 0.78, 0.0], "color": "#3c6e44", "roughness": 0.72},
			],
		},
		{
			"id": "cat_cc0_potted_monstera",
			"name": "龟背竹绿植盆栽",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "自然绿意"],
			"category": "plant",
			"placement": "floor",
			"modelPath": "res://assets/models/furniture/potted_plant_monstera.glb",
			"boundingSize": [0.68, 1.05, 0.68],
			"quest": {
				"title": "客厅龟背竹",
				"flavorText": "龟背竹的叶影会落在地板上",
				"requirements": [
					{"materialId": "pine_cones", "count": 2, "locationHint": "松林倒木堆"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.16, 0.13, 0.32, 14], "position": [0.0, 0.16, 0.0], "color": "#c8b8a4", "roughness": 0.80},
				{"shape": "sphere", "args": [0.28, 12, 10], "position": [0.0, 0.62, 0.0], "color": "#34683e", "roughness": 0.70},
			],
		},
		{
			"id": "cat_cc0_modern_cabinet",
			"name": "北欧实木边柜",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "收纳陈列"],
			"category": "furniture",
			"placement": "floor",
			"modelPath": "res://assets/models/furniture/modern_cabinet.glb",
			"boundingSize": [1.45, 0.85, 0.50],
			"quest": {
				"title": "胡桃木现代边柜",
				"flavorText": "边柜上能摆台灯、唱片机或咖啡壶",
				"requirements": [
					{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆 / 旧屋窗框料堆"},
				],
			},
			"parts": [
				{"shape": "box", "args": [1.40, 0.78, 0.46], "position": [0.0, 0.42, 0.0], "color": "#8b6340", "roughness": 0.62, "tex": "wood"},
			],
		},
		{
			"id": "cat_cc0_ottoman",
			"name": "软包布艺圆脚凳",
			"catalog_tags": {"light": null, "shield": null, "mute": "low", "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["写实3D模型", "可坐下观景"],
			"category": "furniture",
			"placement": "floor",
			"sittable": true,
			"modelPath": "res://assets/models/furniture/ottoman_cozy.glb",
			"boundingSize": [0.65, 0.42, 0.65],
			"quest": {
				"title": "沙发配套圆脚凳",
				"flavorText": "能搭脚，也能当矮凳",
				"requirements": [
					{"materialId": "rough_fabric", "count": 1, "locationHint": "岸边旧帐篷"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [0.30, 0.30, 0.38, 16], "position": [0.0, 0.21, 0.0], "color": "#b8a898", "roughness": 0.86, "tex": "fabric"},
			],
		},
		{
			"id": "cat_attic_tatami_bed",
			"name": "天窗下低矮榻榻米大床",
			"catalog_tags": {"light": "low", "shield": null, "mute": "low", "warm": null, "calm": "low"},
			"catalogCategory": "modern_luxury",
			"tags": ["顶楼阁楼绝配", "暖光开关", "可躺下"],
			"category": "furniture",
			"placement": "floor",
			"sittable": true,
			"boundingSize": [2.85, 0.92, 2.55],
			"quest": {
				"title": "斜顶天窗榻榻米床",
				"flavorText": "低床两侧各有一盏灯，躺下就能看天窗",
				"requirements": [
					{"materialId": "rough_fabric", "count": 3, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
					{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
				],
			},
			"lightSource": {
				"enabled": true,
				"color": "#ffd18c",
				"intensity": 2.0,
				"distance": 7.5,
				"position": [0.0, 0.85, -0.95],
			},
			"parts": [
				# Wide low cream upholstered tatami platform base
				{"shape": "box", "args": [2.80, 0.18, 2.50], "position": [0.0, 0.09, 0.0], "color": "#dfd4c3", "roughness": 0.86, "tex": "fabric"},
				# Plush mattress + crisp cream duvet + woven grey runner throw
				{"shape": "box", "args": [2.05, 0.22, 2.05], "position": [0.0, 0.29, -0.14], "color": "#f4efe6", "roughness": 0.88, "tex": "fabric"},
				{"shape": "box", "args": [2.08, 0.07, 1.35], "position": [0.0, 0.41, 0.12], "color": "#ebe4d6", "roughness": 0.90, "tex": "fabric"},
				{"shape": "box", "args": [2.10, 0.04, 0.56], "position": [0.0, 0.44, 0.52], "color": "#9a948c", "roughness": 0.92, "tex": "fabric"},
				# Built-in low foot-of-bed lounge bench cushion (signature Image 4 look!)
				{"shape": "box", "args": [2.05, 0.24, 0.42], "position": [0.0, 0.26, 1.02], "color": "#e2d8c7", "roughness": 0.86, "tex": "fabric"},
				{"shape": "box", "args": [1.85, 0.16, 0.14], "position": [0.0, 0.44, 0.84], "color": "#dcd1bf", "roughness": 0.88, "tex": "fabric"},
				# Layered cream & navy accent pillows
				{"shape": "box", "args": [0.68, 0.34, 0.20], "position": [-0.46, 0.54, -0.98], "rotation": [-0.18, 0.0, 0.0], "color": "#f7f3eb", "roughness": 0.88},
				{"shape": "box", "args": [0.68, 0.34, 0.20], "position": [0.46, 0.54, -0.98], "rotation": [-0.18, 0.0, 0.0], "color": "#f7f3eb", "roughness": 0.88},
				{"shape": "box", "args": [0.46, 0.28, 0.16], "position": [-0.18, 0.50, -0.82], "rotation": [-0.24, 0.12, 0.0], "color": "#d9d2c5", "roughness": 0.90},
				{"shape": "box", "args": [0.44, 0.26, 0.16], "position": [0.24, 0.49, -0.80], "rotation": [-0.22, -0.14, 0.0], "color": "#3d4858", "roughness": 0.90},
				# Twin low cream bedside nightstands + warm glowing rattan table lamps
				{"shape": "box", "args": [0.42, 0.26, 0.42], "position": [-1.20, 0.31, -0.92], "color": "#e6dccb", "roughness": 0.82},
				{"shape": "box", "args": [0.42, 0.26, 0.42], "position": [1.20, 0.31, -0.92], "color": "#e6dccb", "roughness": 0.82},
				{"shape": "cylinder", "args": [0.13, 0.14, 0.28, 14], "position": [-1.20, 0.62, -0.92], "color": "#f4d6a0", "roughness": 0.55, "emissive": "#ffbd66"},
				{"shape": "cylinder", "args": [0.13, 0.14, 0.28, 14], "position": [1.20, 0.62, -0.92], "color": "#f4d6a0", "roughness": 0.55, "emissive": "#ffbd66"},
			],
		},
		{
			"id": "cat_attic_telescope",
			"name": "观星天文望远镜",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"catalogCategory": "modern_luxury",
			"tags": ["顶楼阁楼绝配", "晴夜观星"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [0.75, 1.52, 0.85],
			"quest": {
				"title": "天窗观星望远镜",
				"flavorText": "把望远镜架在天窗旁，等天放晴",
				"requirements": [
					{"materialId": "scrap_metal", "count": 2, "locationHint": "发电机棚 / 废弃船屋"},
					{"materialId": "salvaged_glass", "count": 1, "locationHint": "江畔旧渡栈 / 湖边船屋"},
				],
			},
			"parts": [
				# Three metallic tripod legs + triangular accessory tray
				{"shape": "cylinder", "args": [0.022, 0.016, 1.15, 8], "position": [0.0, 0.55, 0.26], "rotation": [-0.26, 0.0, 0.0], "color": "#9ca4ad", "roughness": 0.32, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.022, 0.016, 1.15, 8], "position": [-0.23, 0.55, -0.14], "rotation": [0.14, 0.0, -0.22], "color": "#9ca4ad", "roughness": 0.32, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.022, 0.016, 1.15, 8], "position": [0.23, 0.55, -0.14], "rotation": [0.14, 0.0, 0.22], "color": "#9ca4ad", "roughness": 0.32, "metalness": 0.82},
				{"shape": "cylinder", "args": [0.16, 0.16, 0.03, 12], "position": [0.0, 0.56, 0.0], "color": "#262a30", "roughness": 0.45, "metalness": 0.65},
				# Equatorial mount head
				{"shape": "box", "args": [0.14, 0.20, 0.16], "position": [0.0, 1.12, 0.0], "color": "#1e2228", "roughness": 0.38, "metalness": 0.78},
				# Main white optical telescope tube tilted up toward the skylight!
				{"shape": "cylinder", "args": [0.105, 0.105, 0.86, 18], "position": [0.0, 1.32, 0.04], "rotation": [1.08, 0.0, 0.0], "color": "#f2f3f5", "roughness": 0.24, "metalness": 0.15},
				# Black objective lens ring & rear focuser collar
				{"shape": "cylinder", "args": [0.115, 0.115, 0.09, 18], "position": [0.0, 1.52, -0.32], "rotation": [1.08, 0.0, 0.0], "color": "#181c22", "roughness": 0.35, "metalness": 0.72},
				{"shape": "cylinder", "args": [0.045, 0.055, 0.18, 12], "position": [0.0, 1.12, 0.42], "rotation": [1.08, 0.0, 0.0], "color": "#181c22", "roughness": 0.35, "metalness": 0.75},
				# Small upper black finder scope
				{"shape": "cylinder", "args": [0.028, 0.024, 0.26, 10], "position": [0.0, 1.46, 0.12], "rotation": [1.08, 0.0, 0.0], "color": "#1a1e24", "roughness": 0.34, "metalness": 0.75},
			],
		},
		{
			"id": "cat_attic_botanical_rug",
			"name": "阁楼彩绘植物大圆毯",
			"catalog_tags": {"light": null, "shield": null, "mute": "mid", "warm": null, "calm": null},
			"catalogCategory": "modern_luxury",
			"tags": ["顶楼阁楼绝配", "柔软织物"],
			"category": "decor",
			"placement": "floor",
			"boundingSize": [2.80, 0.04, 2.80],
			"quest": {
				"title": "彩绘植物编织圆毯",
				"flavorText": "米白圆毯上织着彩色枝叶",
				"requirements": [
					{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
				],
			},
			"parts": [
				{"shape": "cylinder", "args": [1.38, 1.38, 0.025, 28], "position": [0.0, 0.012, 0.0], "color": "#efe9de", "roughness": 0.94, "tex": "fabric"},
				{"shape": "cylinder", "args": [1.05, 1.05, 0.028, 24], "position": [0.0, 0.014, 0.0], "color": "#e8e0d2", "roughness": 0.94, "tex": "fabric"},
				# Colorful botanical motif accents woven into the round rug
				{"shape": "box", "args": [0.32, 0.030, 0.12], "position": [0.58, 0.015, 0.36], "rotation": [0.0, 0.65, 0.0], "color": "#589462", "roughness": 0.92},
				{"shape": "box", "args": [0.28, 0.030, 0.12], "position": [-0.52, 0.015, 0.44], "rotation": [0.0, -0.55, 0.0], "color": "#d4843a", "roughness": 0.92},
				{"shape": "box", "args": [0.30, 0.030, 0.12], "position": [0.35, 0.015, -0.62], "rotation": [0.0, 1.15, 0.0], "color": "#4e78a8", "roughness": 0.92},
				{"shape": "box", "args": [0.26, 0.030, 0.11], "position": [-0.66, 0.015, -0.30], "rotation": [0.0, 0.35, 0.0], "color": "#c9584a", "roughness": 0.92},
				{"shape": "box", "args": [0.24, 0.030, 0.10], "position": [0.76, 0.015, -0.18], "rotation": [0.0, -0.82, 0.0], "color": "#d8b448", "roughness": 0.92},
			],
		},
		{
			"id": "cat_linen_curtains", "name": "雾蓝亚麻窗帘", "catalogCategory": "decor",
			"catalog_tags": {"light": null, "shield": "high", "mute": "low", "warm": null, "calm": null},
			"category": "decor", "placement": "wall", "tags": ["墙面挂件", "布艺"],
			"boundingSize": [1.96, 1.86, 0.16],
			"quest": {"title": "留一道湖光", "flavorText": "把旧帐篷洗净，缝成两幅窗帘",
				"requirements": [{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"}]},
			"parts": [
				{"shape":"cylinder", "args":[0.022,0.022,1.9], "position":[0,1.82,0.064], "rotation":[0,0,1.5708], "color":"#885230", "tex":"wood_floor"},
				{"shape":"box", "args":[0.52,1.8,0.04], "position":[-0.64,0.9,0.066], "color":"#80999c", "tex":"fabric"},
				{"shape":"box", "args":[0.52,1.8,0.04], "position":[0.64,0.9,0.066], "color":"#80999c", "tex":"fabric"},
				{"shape":"sphere", "args":[0.039], "position":[-0.94,1.82,0.064], "color":"#bb873c", "metalness":0.84},
				{"shape":"sphere", "args":[0.039], "position":[0.94,1.82,0.064], "color":"#bb873c", "metalness":0.84},
			],
		},
		{
			"id": "cat_sunset_photo", "name": "落日小相框", "catalogCategory": "decor",
			"catalog_tags": {"light": null, "shield": null, "mute": null, "warm": null, "calm": "low"},
			"category": "decor", "placement": "surface", "tags": ["桌上摆件", "湖畔"],
			"boundingSize": [0.26, 0.2, 0.1],
			"quest": {"title": "珍藏晚霞", "flavorText": "给褪色的湖畔照片配个胡桃木框",
				"requirements": [{"materialId": "driftwood", "count": 1, "locationHint": "松林倒木堆"}]},
			"parts": [
				{"shape":"box", "args":[0.26,0.2,0.023], "position":[0,0.1,0], "color":"#63381f", "tex":"wood_floor"},
				{"shape":"box", "args":[0.232,0.174,0.005], "position":[0,0.1,0.012], "color":"#eee0be"},
				{"shape":"box", "args":[0.21,0.15,0.005], "position":[0,0.1,0.015], "color":"#eca36e"},
				{"shape":"cylinder", "args":[0.029,0.029,0.003], "position":[0.041,0.123,0.018], "rotation":[1.5708,0,0], "color":"#fff2bc"},
				{"shape":"box", "args":[0.21,0.069,0.004], "position":[0,0.0595,0.019], "color":"#416579"},
				{"shape":"box", "args":[0.07,0.139,0.012], "position":[0,0.063,-0.044], "rotation":[0.5,0,0], "color":"#63381f", "tex":"wood_floor"},
			],
		},
	]
	for item in items:
		if not item.has("modelPath"):
			item["modelPath"] = workshop_path(item.id)
	return items


const DYE_PALETTE: Array[Dictionary] = [
	{"id": "natural", "name": "原木本色", "color": "#ffffff"},
	{"id": "walnut", "name": "暖胡桃", "color": "#9a6a45"},
	{"id": "cream", "name": "奶霜白", "color": "#efe2cc"},
	{"id": "olive", "name": "橄榄绿", "color": "#7e8f5a"},
	{"id": "navy", "name": "黛蓝", "color": "#4f6785"},
	{"id": "brick", "name": "砖红", "color": "#ad5f4c"},
	{"id": "gold", "name": "落叶金", "color": "#c9a14e"},
	{"id": "blush", "name": "樱粉", "color": "#dfa3a3"},
]


static func get_dye_index(dye_id: String) -> int:
	for i in range(DYE_PALETTE.size()):
		if str(DYE_PALETTE[i].get("id", "")) == dye_id:
			return i
	return 0


static func get_next_dye_id(current_id: String) -> String:
	var idx := get_dye_index(current_id)
	return str(DYE_PALETTE[(idx + 1) % DYE_PALETTE.size()].get("id", "natural"))


static func get_dye_name(dye_id: String) -> String:
	return str(DYE_PALETTE[get_dye_index(dye_id)].get("name", "原木本色"))


static func get_dye_color(dye_id: String) -> Color:
	var idx := get_dye_index(dye_id)
	if idx <= 0:
		return Color(1.0, 1.0, 1.0, 0.0)
	return Color.html(str(DYE_PALETTE[idx].get("color", "#ffffff")))


static func get_by_id(item_id: String) -> Dictionary:
	for item: Dictionary in get_all_items():
		if str(item.get("id", "")) == item_id:
			var clone: Dictionary = item.duplicate(true)
			clone["catalogId"] = item_id
			clone["id"] = "%s_%d" % [item_id, Time.get_ticks_msec()]
			return clone
	return {}


static func catalog_id(bp: Dictionary) -> String:
	if bp.has("catalogId"):
		return str(bp.catalogId)
	# Older saves only stored <catalog id>_<ticks_msec>.
	var key := str(bp.get("id", ""))
	var split_at := key.rfind("_")
	if key.begins_with("cat_") and key.substr(split_at + 1).is_valid_int():
		return key.left(split_at)
	return key


static func get_by_category(cat: String, festival_id: String = "none") -> Array[Dictionary]:
	var all := get_all_items()
	if cat == "festival":
		var fout: Array[Dictionary] = []
		for item: Dictionary in all:
			if str(item.get("catalogCategory", "")) == "festival":
				var item_fest := str(item.get("festival", ""))
				if festival_id == "none" or item_fest.is_empty() or item_fest == festival_id:
					fout.append(item)
		return fout
	if cat == "all" or cat.is_empty():
		var aout: Array[Dictionary] = []
		for item: Dictionary in all:
			var item_fest := str(item.get("festival", ""))
			if item_fest.is_empty() or item_fest == festival_id:
				aout.append(item)
		return aout
	var out: Array[Dictionary] = []
	for item: Dictionary in all:
		if str(item.get("catalogCategory", "")) == cat:
			out.append(item)
	return out


## v3.0 minimal economy: aspirational furniture price ladder (¥160–¥1,600) so players
## can browse desirable pieces before the first job and sustain growth across commissions.
static func get_item_price(bp: Dictionary) -> int:
	if bp.has("price"):
		return maxi(0, int(bp.get("price", 0)))
	var cid := catalog_id(bp)
	match cid:
		"cat_linen_curtains":
			return 180
		"cat_floor_lamp":
			return 260
		"cat_rocking_chair":
			return 420
		"cat_pine_bed":
			return 880
		"cat_stone_fireplace":
			return 1280
	var cat := str(bp.get("catalogCategory", ""))
	var req_count := 0
	var quest: Variant = bp.get("quest", {})
	if quest is Dictionary:
		for r_v: Variant in (quest as Dictionary).get("requirements", []):
			if r_v is Dictionary:
				req_count += int((r_v as Dictionary).get("count", 1))
	var base := 240
	match cat:
		"decor", "plants":
			base = 160
		"lighting":
			base = 240
		"rugs", "textiles":
			base = 260
		"festival":
			base = 300
		"storage", "study":
			base = 460
		"tables", "dining", "kitchen":
			base = 480
		"seating":
			base = 540
		"outdoor", "bath":
			base = 620
		"beds", "bedroom":
			base = 880
	var step := clampi(req_count * 45, 0, 520)
	return int(round(float(clampi(base + step, 160, 1600)) / 10.0)) * 10
