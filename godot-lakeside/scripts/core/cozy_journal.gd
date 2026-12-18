class_name CozyJournal
extends RefCounted

## Cozy Sanctuary Progression, Milestones, Life Challenges & Fishing Encyclopedia.
## Designed to give players hours of gentle, zero-stress goals and discovery.

const RANK_TIERS: Array[Dictionary] = [
	{"minScore": 0, "title": "初临山野", "badge": "Lv.1"},
	{"minScore": 25, "title": "遮风避雨", "badge": "Lv.2"},
	{"minScore": 65, "title": "暖灯初明", "badge": "Lv.3"},
	{"minScore": 120, "title": "隐居雅舍", "badge": "Lv.4"},
	{"minScore": 200, "title": "桃源秘境", "badge": "Lv.5"},
	{"minScore": 310, "title": "世外仙居", "badge": "Lv.6"},
]

const FISH_CATALOG: Array[Dictionary] = [
	{"id": "fish_silver_carp", "name": "湖畔银鲤", "biomes": ["lakeside", "rainy_rooftop"], "rarity": "常见", "bonusMat": "driftwood", "desc": "鳞片在微光下泛着柔和银辉，是晴雨湖畔最悠闲的常客。"},
	{"id": "fish_snow_trout", "name": "雪溪虹鳟", "biomes": ["snowy_mountain"], "rarity": "特色", "bonusMat": "weathered_stone", "desc": "栖息在冰凉澄澈的雪山溪水里，体侧带着一抹淡红虹彩。"},
	{"id": "fish_maple_crucian", "name": "枫谷红鲫", "biomes": ["autumn_valley"], "rarity": "特色", "bonusMat": "driftwood", "desc": "仿佛吸收了整座山谷的秋日红枫，在溪水中游动如一片落叶。"},
	{"id": "fish_bay_mackerel", "name": "海湾青花鱼", "biomes": ["coastal_lighthouse"], "rarity": "特色", "bonusMat": "scrap_metal", "desc": "追逐着灯塔海湾的浪花而来，背部闪耀着深海蓝绿纹路。"},
	{"id": "fish_bamboo_dace", "name": "竹溪石斑", "biomes": ["bamboo_valley"], "rarity": "特色", "bonusMat": "weathered_stone", "desc": "躲在雾竹山谷青石缝间的灵巧小鱼，喜静怕喧。"},
	{"id": "fish_lantern_koi", "name": "锦灯金鲤", "biomes": ["lakeside", "bamboo_valley", "autumn_valley"], "rarity": "珍稀", "bonusMat": "copper_wire", "desc": "传说只在夜色降临、岸边亮起暖灯时才会靠近浅滩。"},
	{"id": "relic_drift_bottle", "name": "旧日漂流瓶", "biomes": ["coastal_lighthouse", "lakeside", "rainy_rooftop"], "rarity": "奇物", "bonusMat": "salvaged_glass", "desc": "塞着一张字迹模糊的明信片：「愿你也有一扇遮风挡雨的窗。」"},
	{"id": "relic_sea_glass", "name": "磨砂海玻璃", "biomes": ["coastal_lighthouse", "snowy_mountain"], "rarity": "奇物", "bonusMat": "salvaged_glass", "desc": "被水流打磨得温润剔透的淡蓝玻璃块，握在掌心凉丝丝的。"},
	{"id": "relic_brass_watch", "name": "老城古铜怀表", "biomes": ["rainy_rooftop", "autumn_valley"], "rarity": "珍稀", "bonusMat": "copper_wire", "desc": "指针停在黄昏六点半，表壳内侧刻着一栋小小屋檐的简笔画。"},
	{"id": "fish_starlight_jelly", "name": "微光星月鱼", "biomes": ["snowy_mountain", "coastal_lighthouse", "bamboo_valley", "rainy_rooftop"], "rarity": "传说", "bonusMat": "copper_wire", "desc": "半透明尾鳍像揉碎的星光，在水面跃起时会留下一瞬暖金色涟漪。"},
	{"id": "fish_rain_loach", "name": "雨幕银针鱼", "biomes": ["lakeside", "autumn_valley", "bamboo_valley", "rainy_rooftop"], "rarity": "珍稀", "bonusMat": "salvaged_glass", "weathers": ["rain", "heavy_rain"], "desc": "只在细雨敲打水面时浮上浅层，细长银鳞像一道道斜落的雨丝。"},
	{"id": "fish_rain_eel", "name": "骤雨玻璃鳗", "biomes": ["lakeside", "coastal_lighthouse", "bamboo_valley", "rainy_rooftop"], "rarity": "传说", "bonusMat": "copper_wire", "weathers": ["rain", "heavy_rain"], "desc": "大雨把整片水域搅活时才会现身，通体半透如玻璃，游过之处泛起一圈圈微光。"},
]

const MILESTONES: Array[Dictionary] = [
	{"id": "ms_first_craft", "title": "第一件心爱之物", "desc": "亲手打造并摆放第 1 件家具", "rewardMat": "driftwood", "rewardCount": 2},
	{"id": "ms_five_items", "title": "初具生活气息", "desc": "累计摆放 5 件室内外物件", "rewardMat": "rough_fabric", "rewardCount": 2},
	{"id": "ms_twelve_items", "title": "温馨小家", "desc": "累计摆放 12 件家具与装饰", "rewardMat": "salvaged_glass", "rewardCount": 2},
	{"id": "ms_twenty_items", "title": "隐居美学大师", "desc": "累计摆放 20 件家具与装饰", "rewardMat": "copper_wire", "rewardCount": 3},
	{"id": "ms_warm_lights", "title": "万家灯火不如一盏", "desc": "同时拥有至少 3 件暖光灯饰", "rewardMat": "copper_wire", "rewardCount": 2},
	{"id": "ms_wall_art", "title": "四壁生辉", "desc": "在墙面挂上至少 2 件墙饰或壁灯", "rewardMat": "driftwood", "rewardCount": 2},
	{"id": "ms_all_expansions", "title": "理想庄园落成", "desc": "建成全部 3 项木屋外观扩建套件", "rewardMat": "salvaged_glass", "rewardCount": 3},
	{"id": "ms_first_rest", "title": "偷得浮生半日闲", "desc": "在椅子、床铺或长椅上坐下观景 1 次", "rewardMat": "rough_fabric", "rewardCount": 1},
	{"id": "ms_first_brew", "title": "茶香与热气", "desc": "煮茶、冲咖啡、炖汤或泡温汤 1 次", "rewardMat": "driftwood", "rewardCount": 2},
	{"id": "ms_first_music", "title": "雨夜旋律", "desc": "播放黑胶唱片、收音机或弹奏一次吉他", "rewardMat": "copper_wire", "rewardCount": 2},
	{"id": "ms_first_fish", "title": "临水垂纶", "desc": "在水畔成功钓起第 1 条鱼或漂流奇物", "rewardMat": "driftwood", "rewardCount": 2},
	{"id": "ms_five_fish", "title": "水畔垂钓客", "desc": "累计收集 5 种不同渔获或奇物", "rewardMat": "salvaged_glass", "rewardCount": 2},
	{"id": "ms_ten_catches", "title": "满载而归", "desc": "累计成功垂钓 10 次", "rewardMat": "scrap_metal", "rewardCount": 3},
	{"id": "ms_first_bloom", "title": "静待花开", "desc": "给种植花箱或香草木箱浇水培育至完全绽放", "rewardMat": "weathered_stone", "rewardCount": 2},
	{"id": "ms_three_biomes", "title": "旅居四季", "desc": "游历至少 3 处不同生态风景", "rewardMat": "driftwood", "rewardCount": 2},
	{"id": "ms_all_biomes", "title": "山海与旧城行者", "desc": "踏遍全部 6 处自然与都市隐居风景", "rewardMat": "copper_wire", "rewardCount": 3},
	{"id": "ms_first_photo", "title": "定格温柔瞬间", "desc": "按 [P] 进入拍照模式并拍下 1 张纪念照", "rewardMat": "salvaged_glass", "rewardCount": 2},
	{"id": "ms_cozy_master", "title": "世外桃源", "desc": "小屋温馨度达到 200 点以上", "rewardMat": "copper_wire", "rewardCount": 4},
	{"id": "ms_xmas_decor", "title": "冬夜圣诞装扮师", "desc": "在圣诞节氛围中摆放至少 3 件圣诞限定装饰", "rewardMat": "copper_wire", "rewardCount": 2},
	{"id": "ms_santa_gift", "title": "圣诞老人的访客", "desc": "在圣诞冬夜拆开 1 份圣诞老人空投的礼物盒", "rewardMat": "salvaged_glass", "rewardCount": 3},
	{"id": "ms_fire_stoke", "title": "炉火常暖", "desc": "给篝火或壁炉添柴 3 次", "rewardMat": "driftwood", "rewardCount": 2},
	{"id": "ms_herbal_bath", "title": "温汤解乏", "desc": "坐下来泡澡 2 次（可加一包草药布包）", "rewardMat": "rough_fabric", "rewardCount": 2},
	{"id": "ms_snow_relic", "title": "踏雪寻踪", "desc": "沿着雪地脚印找到 1 件雪藏遗物", "rewardMat": "salvaged_glass", "rewardCount": 2},
	{"id": "ms_first_note", "title": "旧日低语", "desc": "在院前或地图中找到并读完 1 张手写便签", "rewardMat": "rough_fabric", "rewardCount": 1},
	{"id": "ms_radio_listen", "title": "短波电波", "desc": "在复古真空管收音机上收听 1 个电台频道", "rewardMat": "copper_wire", "rewardCount": 2},
	{"id": "ms_all_tapes", "title": "旧日回响", "desc": "集齐 6 盒散落在各处生态地图的旧磁带", "rewardMat": "copper_wire", "rewardCount": 3},
	{"id": "ms_stray_friend", "title": "毛茸茸的家人", "desc": "收留院前那只流浪橘猫，让它跟你回家", "rewardMat": "rough_fabric", "rewardCount": 2},
	{"id": "ms_traveler_trade", "title": "篝火夜话", "desc": "与来访的旅人以物易物 1 次", "rewardMat": "driftwood", "rewardCount": 2},
]

const COZY_CHALLENGES: Array[Dictionary] = [
	{"id": "ch_reading_nook", "title": "打造雨夜读书角", "desc": "摆放 1 件书架/书桌类与 1 盏落地灯/台灯", "hint": "在图鉴「居家器物」与「暖光灯饰」中挑选", "type": "tags_pair", "a": ["bookshelf", "desk"], "b": ["lamp", "lantern", "candle"]},
	{"id": "ch_tea_zen", "title": "东方茶禅一隅", "desc": "布置炭炉茶席或屏风，并亲手煮一壶热茶", "hint": "推荐：矮脚炭炉围茶席 / 折叠纸格木屏风", "type": "any_id", "ids": ["cat_tatami_tea_set", "cat_bamboo_screen", "cat_bamboo_lantern", "cat_bamboo_fountain"]},
	{"id": "ch_rooftop_garden", "title": "培育盛放小花园", "desc": "摆放花箱或香草木箱，并按 [E] 浇水直至开花", "hint": "推荐：天台红砖种植花箱 / 窗台可种植香草木箱", "type": "stat_gte", "stat": "bloomsGrown", "target": 1},
	{"id": "ch_music_night", "title": "雨夜黑胶与民谣", "desc": "摆放唱片机、收音机或木吉他并奏响音乐", "hint": "在图鉴「雅趣生活」分类中挑选乐器或音响", "type": "stat_gte", "stat": "musicPlayed", "target": 1},
	{"id": "ch_angler", "title": "水畔慢钓时光", "desc": "前往湖岸、溪畔或江边垂钓，累计收获 3 次", "hint": "走到水边面向水面，按 [E] 即可抛竿", "type": "stat_gte", "stat": "totalCatches", "target": 3},
	{"id": "ch_warm_bath", "title": "雪夜温汤与小厨", "desc": "打造桧木泡澡桶或原木暖厨台，感受人间烟火", "hint": "在「休憩坐卧」或「居家器物」中挑选", "type": "any_id", "ids": ["cat_wood_bathtub", "cat_kitchen_hearth"]},
	{"id": "ch_urban_neon", "title": "点亮旧城霓虹夜", "desc": "前往「雨夜老城」并挂上一块复古暖色霓虹灯牌", "hint": "在「暖光灯饰」中找到复古暖色霓虹壁挂牌", "type": "any_id", "ids": ["cat_neon_sign", "cat_cafe_bar_stool"]},
	{"id": "ch_world_traveler", "title": "走遍山海与旧城", "desc": "按 [M] 或在暂停菜单体验全部 6 处不同风景", "hint": "湖畔、雪山、枫谷、海崖灯塔、雾竹山谷、雨夜老城", "type": "biomes_gte", "target": 6},
	{"id": "ch_xmas_eve", "title": "点亮圣诞奇迹夜", "desc": "开启「圣诞冬夜」并摆放圣诞树或拆开圣诞老人礼物", "hint": "在开局问卷或 [ESC] 菜单开启圣诞冬夜，按 [Tab] 打造圣诞树", "type": "any_id", "ids": ["cat_xmas_tree", "cat_xmas_stocking", "cat_xmas_gingerbread"]},
]


static func create_default_stats() -> Dictionary:
	return {
		"restCount": 0,
		"brewCount": 0,
		"musicPlayed": 0,
		"totalCatches": 0,
		"bloomsGrown": 0,
		"photosTaken": 0,
		"santaGiftsOpened": 0,
		"stokeCount": 0,
		"bathCount": 0,
		"weatherRelicsFound": 0,
		"notesRead": [],
		"radioChannelsHeard": [],
		"catAdopted": false,
		"catPets": 0,
		"travelerTrades": 0,
		"visitedBiomes": [],
		"caughtFish": [],
		"unlockedMilestones": [],
	}


static func compute_cozy_summary(
	placed_items: Array,
	expansions: Dictionary,
	cabin_stage: int,
	stats: Dictionary
) -> Dictionary:
	var score := 0
	if cabin_stage >= 1:
		score += 12
	if cabin_stage >= 2:
		score += 18

	var exp_count := 0
	for k in expansions:
		if bool(expansions[k]):
			exp_count += 1
			score += 22

	var unique_ids: Dictionary = {}
	var categories: Dictionary = {}
	var light_count := 0
	var wall_count := 0

	for item in placed_items:
		if not (item is Dictionary):
			continue
		var bp: Dictionary = item.get("blueprint", {})
		var bp_id := str(bp.get("id", ""))
		var base_id := bp_id
		var cat := str(bp.get("catalogCategory", bp.get("category", "decor")))
		categories[cat] = true

		# First of each type gives full cozy points; duplicates still add gentle points
		if not unique_ids.has(base_id):
			unique_ids[base_id] = true
			score += 10
		else:
			score += 4

		var ls: Variant = bp.get("lightSource", null)
		if ls is Dictionary and bool(ls.get("enabled", false)):
			light_count += 1
		if str(bp.get("placement", "floor")) == "wall":
			wall_count += 1

	# Harmony bonus for mixing categories (lighting, seating, living, decor, yard, lifestyle)
	score += categories.size() * 8

	var caught_fish: Array = stats.get("caughtFish", [])
	score += caught_fish.size() * 6
	score += int(stats.get("bloomsGrown", 0)) * 8
	var unlocked: Array = stats.get("unlockedMilestones", [])
	score += unlocked.size() * 5
	if bool(stats.get("catAdopted", false)):
		score += 15
	score += (stats.get("notesRead", []) as Array).size() * 2

	var rank: Dictionary = RANK_TIERS[0]
	var next_score := 25
	for i in range(RANK_TIERS.size()):
		var tier: Dictionary = RANK_TIERS[i]
		if score >= int(tier["minScore"]):
			rank = tier
			if i + 1 < RANK_TIERS.size():
				next_score = int(RANK_TIERS[i + 1]["minScore"])
			else:
				next_score = score

	return {
		"score": score,
		"rankTitle": str(rank["title"]),
		"rankBadge": str(rank["badge"]),
		"nextScore": next_score,
		"itemCount": placed_items.size(),
		"lightCount": light_count,
		"wallCount": wall_count,
		"expCount": exp_count,
		"categoryCount": categories.size(),
	}


static func evaluate_milestones(
	placed_items: Array,
	expansions: Dictionary,
	cabin_stage: int,
	stats: Dictionary
) -> Array[Dictionary]:
	var summary := compute_cozy_summary(placed_items, expansions, cabin_stage, stats)
	var unlocked: Array = stats.get("unlockedMilestones", [])
	var newly_unlocked: Array[Dictionary] = []

	for ms: Dictionary in MILESTONES:
		var ms_id := str(ms["id"])
		if unlocked.has(ms_id):
			continue
		var achieved := false
		match ms_id:
			"ms_first_craft":
				achieved = int(summary["itemCount"]) >= 1
			"ms_five_items":
				achieved = int(summary["itemCount"]) >= 5
			"ms_twelve_items":
				achieved = int(summary["itemCount"]) >= 12
			"ms_twenty_items":
				achieved = int(summary["itemCount"]) >= 20
			"ms_warm_lights":
				achieved = int(summary["lightCount"]) >= 3
			"ms_wall_art":
				achieved = int(summary["wallCount"]) >= 2
			"ms_all_expansions":
				achieved = int(summary["expCount"]) >= 3
			"ms_first_rest":
				achieved = int(stats.get("restCount", 0)) >= 1
			"ms_first_brew":
				achieved = int(stats.get("brewCount", 0)) >= 1
			"ms_first_music":
				achieved = int(stats.get("musicPlayed", 0)) >= 1
			"ms_first_fish":
				achieved = int(stats.get("totalCatches", 0)) >= 1
			"ms_five_fish":
				achieved = (stats.get("caughtFish", []) as Array).size() >= 5
			"ms_ten_catches":
				achieved = int(stats.get("totalCatches", 0)) >= 10
			"ms_first_bloom":
				achieved = int(stats.get("bloomsGrown", 0)) >= 1
			"ms_three_biomes":
				achieved = (stats.get("visitedBiomes", []) as Array).size() >= 3
			"ms_all_biomes":
				achieved = (stats.get("visitedBiomes", []) as Array).size() >= 6
			"ms_first_photo":
				achieved = int(stats.get("photosTaken", 0)) >= 1
			"ms_cozy_master":
				achieved = int(summary["score"]) >= 200
			"ms_xmas_decor":
				var xcnt := 0
				for item in placed_items:
					if item is Dictionary:
						var bp: Dictionary = item.get("blueprint", {})
						if str(bp.get("festival", "")) == "christmas" or str(bp.get("id", "")).begins_with("cat_xmas_"):
							xcnt += 1
				achieved = xcnt >= 3
			"ms_santa_gift":
				achieved = int(stats.get("santaGiftsOpened", 0)) >= 1
			"ms_fire_stoke":
				achieved = int(stats.get("stokeCount", 0)) >= 3
			"ms_herbal_bath":
				achieved = int(stats.get("bathCount", 0)) >= 2
			"ms_snow_relic":
				achieved = int(stats.get("weatherRelicsFound", 0)) >= 1
			"ms_first_note":
				achieved = (stats.get("notesRead", []) as Array).size() >= 1
			"ms_radio_listen":
				achieved = (stats.get("radioChannelsHeard", []) as Array).size() >= 1
			"ms_all_tapes":
				var tape_cnt := 0
				for rid in stats.get("relics", []):
					if str(rid).begins_with("relic_tape_"):
						tape_cnt += 1
				achieved = tape_cnt >= 6
			"ms_stray_friend":
				achieved = bool(stats.get("catAdopted", false))
			"ms_traveler_trade":
				achieved = int(stats.get("travelerTrades", 0)) >= 1

		if achieved:
			unlocked.append(ms_id)
			newly_unlocked.append(ms)

	stats["unlockedMilestones"] = unlocked
	return newly_unlocked


static func is_challenge_done(ch: Dictionary, placed_items: Array, stats: Dictionary) -> bool:
	var ctype := str(ch.get("type", ""))
	match ctype:
		"stat_gte":
			return int(stats.get(str(ch.get("stat", "")), 0)) >= int(ch.get("target", 1))
		"biomes_gte":
			return (stats.get("visitedBiomes", []) as Array).size() >= int(ch.get("target", 6))
		"any_id":
			var ids: Array = ch.get("ids", [])
			for item in placed_items:
				if item is Dictionary:
					var bid := str(item.get("blueprint", {}).get("id", ""))
					for target_id in ids:
						if bid.begins_with(str(target_id)):
							return true
			return false
		"tags_pair":
			var has_a := false
			var has_b := false
			var list_a: Array = ch.get("a", [])
			var list_b: Array = ch.get("b", [])
			for item in placed_items:
				if item is Dictionary:
					var bid := str(item.get("blueprint", {}).get("id", "")).to_lower()
					for kw in list_a:
						if bid.find(str(kw)) != -1:
							has_a = true
					for kw in list_b:
						if bid.find(str(kw)) != -1:
							has_b = true
			return has_a and has_b
	return false


static func is_rainy_weather(weather: String) -> bool:
	return weather == "rain" or weather == "heavy_rain"


static func roll_fish_for_biome(biome_id: String, is_night: bool, weather: String = "clear") -> Dictionary:
	var pool: Array[Dictionary] = []
	var rainy := is_rainy_weather(weather)
	for f: Dictionary in FISH_CATALOG:
		var biomes: Array = f.get("biomes", [])
		if not biomes.has(biome_id):
			continue
		var weathers: Array = f.get("weathers", [])
		if not weathers.is_empty() and not weathers.has(weather):
			continue
		var weight := 3
		var rarity := str(f.get("rarity", "常见"))
		if rarity == "珍稀":
			weight = 2 if is_night else 1
		elif rarity == "传说":
			weight = 2 if is_night else 1
		elif rarity == "奇物":
			weight = 2
		if not weathers.is_empty():
			# Weather-exclusive fish bite eagerly while their weather is active.
			weight = 4 if rarity == "珍稀" else 3
		elif rainy and rarity == "珍稀":
			weight += 1
		for _w in range(weight):
			pool.append(f)
	if pool.is_empty():
		return FISH_CATALOG[0]
	return pool[randi() % pool.size()]
