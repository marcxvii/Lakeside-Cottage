class_name BiomeConfig
extends RefCounted

const WEATHER_ORDER: Array[String] = ["clear", "rain", "snow", "mist"]

const WEATHER_LABELS: Dictionary = {
	"clear": "晴朗",
	"rain": "细雨",
	"snow": "飘雪",
	"mist": "暖雾",
}

const BIOME_ORDER: Array[String] = ["lakeside", "snowy_mountain", "autumn_valley", "coastal_lighthouse"]

static var _biomes_cache: Dictionary = {}


static func get_biomes() -> Dictionary:
	if not _biomes_cache.is_empty():
		return _biomes_cache

	_biomes_cache = {
		"lakeside": {
			"id": "lakeside",
			"name": "晴雨湖畔",
			"subtitle": "开阔湖景 · 葱郁松林",
			"description": "波光粼粼的开阔湖面与青翠松林，适合听雨观湖、享受宁静水岸时光。",
			"badge": "湖景经典",
			"default_weather": "clear",
			"default_time_of_day": 0.42,
			"water_mode": "lake",
			"has_roof_snow": false,
			"palette": {
				"day_sky_top": Color.hex(0x5da4e8ff),
				"day_sky_horizon": Color.hex(0xd5ecfaff),
				"night_sky_top": Color.hex(0x10203bff),
				"night_sky_horizon": Color.hex(0x263f63ff),
				"ground_primary": Color.hex(0x6f9659ff),
				"ground_secondary": Color.hex(0x5c824aff),
				"shore_color": Color.hex(0xb8a482ff),
				"water_deep": Color.hex(0x0c4466ff),
				"water_shallow": Color.hex(0x1f8fa8ff),
				"foliage_colors": [
					Color.hex(0x3c6e47ff),
					Color.hex(0x4b7e50ff),
					Color.hex(0x2f5e3eff),
				],
				"trunk_color": Color.hex(0x6b4c35ff),
				"rock_color": Color.hex(0x8e918eff),
				"fog_day": Color.hex(0xc8e3f2ff),
				"fog_night": Color.hex(0x1e324dff),
			},
			"scavenge_coords": {
				"pine_logs": Vector2(-13.0, 9.0),
				"boathouse": Vector2(14.0, -4.4),
				"old_tent": Vector2(-12.5, -3.4),
				"generator_shed": Vector2(15.0, 11.5),
			},
		},
		"snowy_mountain": {
			"id": "snowy_mountain",
			"name": "雪山溪畔",
			"subtitle": "银装山谷 · 潺潺雪溪",
			"description": "被明亮雪峰环抱的山中小屋，一条清澈小溪从门前蜿蜒流过，伴随轻柔飘雪与暖黄门灯。",
			"badge": "全新雪景",
			"default_weather": "snow",
			"default_time_of_day": 0.44,
			"water_mode": "stream",
			"has_roof_snow": true,
			"palette": {
				"day_sky_top": Color.hex(0x6cb0ecff),
				"day_sky_horizon": Color.hex(0xe6f2fbff),
				"night_sky_top": Color.hex(0x162847ff),
				"night_sky_horizon": Color.hex(0x355078ff),
				"ground_primary": Color.hex(0xeef3f7ff),
				"ground_secondary": Color.hex(0xdce6f0ff),
				"shore_color": Color.hex(0x76828eff),
				"water_deep": Color.hex(0x0d4f78ff),
				"water_shallow": Color.hex(0x2899baff),
				"foliage_colors": [
					Color.hex(0x325e49ff),
					Color.hex(0x3d6e57ff),
					Color.hex(0x284f3dff),
				],
				"trunk_color": Color.hex(0x5c4230ff),
				"rock_color": Color.hex(0x8f98a1ff),
				"fog_day": Color.hex(0xdfedf8ff),
				"fog_night": Color.hex(0x273c5cff),
			},
			"scavenge_coords": {
				"pine_logs": Vector2(-13.5, 8.5),
				"boathouse": Vector2(13.5, -9.2),
				"old_tent": Vector2(-12.5, -9.5),
				"generator_shed": Vector2(14.5, 10.5),
			},
		},
		"autumn_valley": {
			"id": "autumn_valley",
			"name": "秋日枫谷",
			"subtitle": "金红林海 · 澄澈山溪",
			"description": "阳光洒满金黄与暖红的枫林山谷，清溪绕屋而过，氛围明快温暖而治愈。",
			"badge": "暖秋山谷",
			"default_weather": "mist",
			"default_time_of_day": 0.46,
			"water_mode": "stream",
			"has_roof_snow": false,
			"palette": {
				"day_sky_top": Color.hex(0x62a4e2ff),
				"day_sky_horizon": Color.hex(0xf6dfc2ff),
				"night_sky_top": Color.hex(0x182542ff),
				"night_sky_horizon": Color.hex(0x384a6bff),
				"ground_primary": Color.hex(0xb68d4cff),
				"ground_secondary": Color.hex(0x9d7a42ff),
				"shore_color": Color.hex(0x9c8668ff),
				"water_deep": Color.hex(0x0f4d61ff),
				"water_shallow": Color.hex(0x289199ff),
				"foliage_colors": [
					Color.hex(0xd96b38ff),
					Color.hex(0xe8a43aff),
					Color.hex(0xc94f32ff),
					Color.hex(0x8a9c46ff),
				],
				"trunk_color": Color.hex(0x7d6552ff),
				"rock_color": Color.hex(0x938d84ff),
				"fog_day": Color.hex(0xf0dec6ff),
				"fog_night": Color.hex(0x253552ff),
			},
			"scavenge_coords": {
				"pine_logs": Vector2(-13.5, 8.5),
				"boathouse": Vector2(13.5, -9.2),
				"old_tent": Vector2(-12.5, -9.5),
				"generator_shed": Vector2(14.5, 10.5),
			},
		},
		"coastal_lighthouse": {
			"id": "coastal_lighthouse",
			"name": "海崖灯塔",
			"subtitle": "蔚蓝海湾 · 旋转灯塔",
			"description": "面朝深蓝海湾与远岸红白灯塔的海滨木屋，看海浪拍岸、白沫轻涌，夜幕下灯塔光束缓缓掠过海面。",
			"badge": "全新海滨",
			"default_weather": "clear",
			"default_time_of_day": 0.67,
			"water_mode": "lake",
			"has_roof_snow": false,
			"has_lighthouse": true,
			"palette": {
				"day_sky_top": Color.hex(0x4b94deff),
				"day_sky_horizon": Color.hex(0xf2d9c2ff),
				"night_sky_top": Color.hex(0x0c1b36ff),
				"night_sky_horizon": Color.hex(0x213b5eff),
				"ground_primary": Color.hex(0x6c8f58ff),
				"ground_secondary": Color.hex(0x577848ff),
				"shore_color": Color.hex(0xcab690ff),
				"water_deep": Color.hex(0x08345cff),
				"water_shallow": Color.hex(0x1b8ca6ff),
				"foliage_colors": [
					Color.hex(0x3a6e4aff),
					Color.hex(0x4a7f56ff),
					Color.hex(0x2d5c3fff),
				],
				"trunk_color": Color.hex(0x70533aff),
				"rock_color": Color.hex(0x7c8287ff),
				"fog_day": Color.hex(0xdce8f0ff),
				"fog_night": Color.hex(0x182b47ff),
			},
			"scavenge_coords": {
				"pine_logs": Vector2(-13.0, 9.0),
				"boathouse": Vector2(14.5, -4.2),
				"old_tent": Vector2(-12.5, -3.5),
				"generator_shed": Vector2(15.0, 11.2),
			},
		},
	}
	return _biomes_cache


static func get_biome(biome_id: String) -> Dictionary:
	var biomes := get_biomes()
	if biomes.has(biome_id):
		return biomes[biome_id]
	return biomes["snowy_mountain"]


static func get_biome_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var biomes := get_biomes()
	for id in BIOME_ORDER:
		list.append(biomes[id])
	return list


static func is_valid_biome_id(value: String) -> bool:
	return BIOME_ORDER.has(value)


static func is_valid_weather(value: String) -> bool:
	return WEATHER_ORDER.has(value)


static func get_weather_label(weather: String) -> String:
	return WEATHER_LABELS.get(weather, "晴朗")
