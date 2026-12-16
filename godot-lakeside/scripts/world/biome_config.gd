class_name BiomeConfig
extends RefCounted

const WEATHER_ORDER: Array[String] = ["clear", "rain", "snow", "mist"]

const WEATHER_LABELS: Dictionary = {
	"clear": "晴朗",
	"rain": "细雨",
	"snow": "飘雪",
	"mist": "暖雾",
}

const BIOME_ORDER: Array[String] = ["lakeside", "snowy_mountain", "autumn_valley"]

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
				"shore_color": Color.hex(0xc2b395ff),
				"water_deep": Color.hex(0x226282ff),
				"water_shallow": Color.hex(0x62aac4ff),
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
				"shore_color": Color.hex(0x9aa4adff),
				"water_deep": Color.hex(0x2c789cff),
				"water_shallow": Color.hex(0x86cde3ff),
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
				"shore_color": Color.hex(0xb8a384ff),
				"water_deep": Color.hex(0x2b6e84ff),
				"water_shallow": Color.hex(0x76b8c4ff),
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
