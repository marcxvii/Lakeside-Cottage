class_name JourneyProfile
extends RefCounted

## Onboarding configuration, 6 house styles with dedicated Story Mode quest lines,
## and mode switching between Story Mode ("story") and Decoration Mode ("free_build").

const HOUSE_STYLE_ORDER: Array[String] = [
	"classic_log",
	"nordic_glass",
	"wabi_tea",
	"modern_villa",
	"nyc_penthouse",
	"sky_loft",
	"sky_attic",
	"european_manor",
]

const HOUSE_STYLE_DEFS: Dictionary = {
	"classic_log": {
		"id": "classic_log",
		"name": "经典原木小屋",
		"styleTitle": "原木小屋",
		"tags": ["原木尖顶", "温暖壁炉"],
		"description": "斜屋顶，原木墙，门廊下挂着一盏黄灯。",
		"requirements": [
			{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
			{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边船屋或溪畔木棚"},
		],
	},
	"nordic_glass": {
		"id": "nordic_glass",
		"name": "北欧全景玻璃屋",
		"styleTitle": "玻璃屋",
		"tags": ["深灰钢木", "三面落地窗"],
		"description": "深灰钢架，三面落地窗。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "湖边船屋或溪畔木棚"},
			{"materialId": "scrap_metal", "count": 2, "locationHint": "湖边船屋或发电机棚"},
			{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
		],
	},
	"wabi_tea": {
		"id": "wabi_tea",
		"name": "山居侘寂茶寮",
		"styleTitle": "茶寮",
		"tags": ["素雅灰墙", "木格窗棂"],
		"description": "木格窗，灰泥墙，深色瓦檐下能听雨。",
		"requirements": [
			{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷"},
			{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
			{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
		],
	},
	"modern_villa": {
		"id": "modern_villa",
		"name": "现代轻奢山景别墅",
		"styleTitle": "山景别墅",
		"tags": ["黑钢工字梁", "微水泥墙面"],
		"description": "挑高客厅，木吊顶，整面落地窗。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "湖边船屋或江畔旧渡栈"},
			{"materialId": "scrap_metal", "count": 3, "locationHint": "发电机棚或废弃船屋"},
			{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷或露台旧货棚"},
		],
	},
	"nyc_penthouse": {
		"id": "nyc_penthouse",
		"name": "云端 270㎡ 摩天大平层",
		"styleTitle": "海景大平层",
		"tags": ["270㎡超大平层", "跨海大桥与摩天楼夜景"],
		"description": "乘电梯到 68 层。270㎡ 的客厅外就是海湾和跨海大桥。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 5, "locationHint": "江畔旧渡栈或湖边船屋"},
			{"materialId": "scrap_metal", "count": 4, "locationHint": "发电机棚或废弃船屋"},
			{"materialId": "copper_wire", "count": 3, "locationHint": "发电机棚"},
		],
	},
	"sky_loft": {
		"id": "sky_loft",
		"name": "温馨云端跃层 Loft",
		"styleTitle": "挑高复式",
		"tags": ["双层挑高落地窗", "悬浮木梯阁楼"],
		"description": "122㎡ 跃层，客厅挑高 5.6 米。沿木梯上楼就是卧室。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "江畔旧渡栈或湖边船屋"},
			{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆或旧屋窗框料堆"},
			{"materialId": "scrap_metal", "count": 3, "locationHint": "发电机棚或废弃船屋"},
		],
	},
	"sky_attic": {
		"id": "sky_attic",
		"name": "三角天窗顶楼阁楼",
		"styleTitle": "天窗阁楼",
		"tags": ["斜顶巨幅观景天窗", "雨打天窗观星氛围"],
		"description": "144㎡ 顶楼阁楼。晴夜看星星，下雨听雨打天窗。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "江畔旧渡栈或湖边船屋"},
			{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆或旧屋窗框料堆"},
			{"materialId": "rough_fabric", "count": 3, "locationHint": "岸边旧帐篷或露台旧货棚"},
		],
	},
	"european_manor": {
		"id": "european_manor",
		"name": "复古摩登小洋房",
		"styleTitle": "法式洋房",
		"tags": ["法式砖石", "人字拼木地板"],
		"description": "红砖外墙，法式格窗，屋里铺着人字拼地板。",
		"requirements": [
			{"materialId": "weathered_stone", "count": 4, "locationHint": "岸边旧帐篷或露台旧货棚"},
			{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆或旧屋窗框料堆"},
			{"materialId": "salvaged_glass", "count": 3, "locationHint": "湖边船屋或江畔旧渡栈"},
		],
	},
}

const WEATHER_OPTIONS: Array[Dictionary] = [
	{
		"id": "clear",
		"title": "晴朗",
		"desc": "晴天能看清对岸的山。",
	},
	{
		"id": "rain",
		"title": "细雨",
		"desc": "关上门，还能听见雨打玻璃。",
	},
	{
		"id": "heavy_rain",
		"title": "大雨",
		"desc": "大雨敲在屋顶和天窗上。",
	},
	{
		"id": "snow",
		"title": "飘雪",
		"desc": "走过雪地会留下脚印。",
	},
	{
		"id": "mist",
		"title": "暖雾",
		"desc": "林子里起了雾，水面也看不远了。",
	},
]

const FESTIVAL_OPTIONS: Array[Dictionary] = [
	{
		"id": "christmas",
		"title": "圣诞节",
		"desc": "圣诞家具已开放。入夜后留意送礼物的雪橇。",
	},
]


static func get_quiz_steps(_answers: Dictionary = {}) -> Array[Dictionary]:
	var weather_opts: Array[Dictionary] = []
	for w_opt: Dictionary in WEATHER_OPTIONS:
		var wid := str(w_opt["id"])
		var desc := str(w_opt["desc"])
		match wid:
			"clear":
				desc = "晴天能看清对岸的山。"
			"rain":
				desc = "关上门，还能听见雨打玻璃。"
			"heavy_rain":
				desc = "倾盆大雨拍打着屋顶与天窗"
			"snow":
				desc = "漫天雪花飘落，雪地会留下脚印"
			"mist":
				desc = "薄雾绕在林间水面，远岸亮起暖灯"
		weather_opts.append({
			"id": wid,
			"title": str(w_opt["title"]),
			"desc": desc,
		})
	return [
		{
			"key": "biome",
			"question": "选择地形",
			"subtitle": "选个地方预览。以后也能换。",
			"options": [
				{
					"id": "lakeside",
					"title": "晴雨湖畔",
					"desc": "湖边有片松林，起风时能听见松涛。",
				},
				{
					"id": "snowy_mountain",
					"title": "雪山溪畔",
					"desc": "木拱桥下的溪水从雪山流下来。",
				},
				{
					"id": "autumn_valley",
					"title": "秋日枫谷",
					"desc": "溪流穿过枫林，谷底常有雾。",
				},
				{
					"id": "coastal_lighthouse",
					"title": "海崖灯塔",
					"desc": "天一黑，灯塔的光就扫过海湾。",
				},
				{
					"id": "bamboo_valley",
					"title": "雾竹山谷",
					"desc": "顺着石灯走，竹林尽头有条小溪。",
				},
				{
					"id": "rainy_rooftop",
					"title": "雨夜老城",
					"desc": "隔江望去，老城的灯映在水里。",
				},
			],
		},
		{
			"key": "weather",
			"question": "选择此刻的天气",
			"subtitle": "房型、模式和节日都能随时更换。",
			"options": weather_opts,
		},
	]


static func create_default_profile() -> Dictionary:
	return {
		"biome": "lakeside",
		"season_mode": "normal",
		"weather": "rain",
		"festival": "none",
		"mode": "story",
		"house_style": "classic_log",
	}


## Only the classic log cabin is offered on a fresh journey. Other styles are
## revealed in the catalog's house tab after the first chapter (or in free build).
static func is_house_style_unlocked(style_id: String, mode: String, chapter_idx: int, completed: bool) -> bool:
	if style_id == "classic_log":
		return true
	return mode == "free_build" or completed or chapter_idx >= 1


static func generate_cabin_title(profile: Dictionary) -> String:
	var biome_id := str(profile.get("biome", "lakeside"))
	var biome := BiomeConfig.get_biome(biome_id)
	var biome_name := str(biome.get("name", "山谷"))
	var style_id := str(profile.get("house_style", ""))
	if HOUSE_STYLE_DEFS.has(style_id) and str(profile.get("mode", "story")) == "story":
		return "%s的%s" % [biome_name, str(HOUSE_STYLE_DEFS[style_id]["name"])]
	return "%s的家" % biome_name


static func get_recommended_house_style(profile: Dictionary) -> String:
	var chosen := str(profile.get("house_style", ""))
	if HOUSE_STYLE_DEFS.has(chosen):
		return chosen
	if str(profile.get("biome", "")) == "rainy_rooftop":
		return "nyc_penthouse"
	return "classic_log"


static func get_story_chapters(profile: Dictionary, biome: Dictionary) -> Array[Dictionary]:
	var is_stream: bool = biome.get("water_mode", "lake") == "stream"
	var water_word := "山间小溪" if is_stream else "开阔湖面"
	var glass_hint := "溪畔旧木棚" if is_stream else "湖边废弃船屋"
	var biome_name := str(biome.get("name", "山谷"))
	var style_id := get_recommended_house_style(profile)
	var style_def: Dictionary = HOUSE_STYLE_DEFS.get(style_id, HOUSE_STYLE_DEFS["classic_log"])
	var house_name := str(style_def.get("name", "小屋"))

	var ch3_id := "cat_stone_fireplace"
	var ch3_title := "砌一座石壁炉"
	var ch3_flavor := "夜里冷。去岸边找些风化石块。"
	var ch3_note := "火生起来了。"

	var ch4_id := "cat_rocking_chair"
	var ch4_title := "摆一把靠窗木摇椅"
	var ch4_flavor := "把摇椅放在窗边，坐下就能看湖。"
	var ch4_note := "橘子也爱来炉边烤火。"

	var ch5_kind := "build_expansion"
	var ch5_target_id := "yard_fence"
	var ch5_title := "围起前院木栅栏"
	var ch5_flavor := "在工作台做好木栅栏，围住前院。"
	var ch5_note := "前院围好了。"

	match style_id:
		"nordic_glass":
			ch3_id = "cat_cozy_sofa"
			ch3_title = "添一张棉麻双人沙发"
			ch3_flavor = "给大窗前留个看风景的座位。"
			ch3_note = "坐下就能看见窗外。"
			ch4_id = "cat_floor_lamp"
			ch4_title = "点亮复古暖光落地灯"
			ch4_flavor = "把落地灯放在沙发旁。"
			ch4_note = "晚上看书有灯了。"
			ch5_kind = "build_expansion"
			ch5_target_id = "lakeside_deck"
			ch5_title = "搭起临水木露台"
			ch5_flavor = "在临水的一侧搭个露台。"
			ch5_note = "推开门就能到水边。"
		"wabi_tea":
			ch3_id = "cat_tatami_tea_set"
			ch3_title = "布置矮脚炭炉茶席"
			ch3_flavor = "做套茶具，架上小炭炉。"
			ch3_note = "水开了，正好泡茶。"
			ch4_id = "cat_bamboo_screen"
			ch4_title = "立起纸格木屏风"
			ch4_flavor = "用屏风隔出一处茶座。"
			ch4_note = "茶座挡住了门口的风。"
			ch5_kind = "build_expansion"
			ch5_target_id = "sunroom"
			ch5_title = "扩建东侧玻璃阳光房"
			ch5_flavor = "在东侧搭间阳光房，雨天也能养花。"
			ch5_note = "阳光房的玻璃顶装好了。"
		"modern_villa":
			ch3_id = "cat_modern_l_sofa"
			ch3_title = "搬进转角大沙发"
			ch3_flavor = "给客厅腾个角落，摆下转角沙发。"
			ch3_note = "沙发摆好了。"
			ch4_id = "cat_modern_kitchen_island"
			ch4_title = "装上大理石中岛厨房"
			ch4_flavor = "给厨房装上中岛和双开门冰箱。"
			ch4_note = "现在可以开伙了。"
			ch5_kind = "build_expansion"
			ch5_target_id = "indoor_spa_pool"
			ch5_title = "扩建室内恒温泳池"
			ch5_flavor = "在窗边扩建一座室内泳池。"
			ch5_note = "泳池可以用了。"
		"nyc_penthouse":
			ch3_id = "cat_modern_l_sofa"
			ch3_title = "布置客厅"
			ch3_flavor = "乘电梯到 68 层，把转角沙发放在窗前。"
			ch3_note = "坐下就能看见跨海大桥。"
			ch4_id = "cat_vinyl_player"
			ch4_title = "添置复古黑胶唱片机"
			ch4_flavor = "找些零件，组装一台唱片机。"
			ch4_note = "唱针落下，屋里响起了爵士乐。"
			ch5_kind = "craft_item"
			ch5_target_id = "cat_coffee_bar"
			ch5_title = "打造手冲咖啡吧台"
			ch5_flavor = "在窗边给咖啡壶留个位置。"
			ch5_note = "明早可以边喝咖啡边看海。"
		"sky_loft":
			ch3_id = "cat_cc0_modern_sofa"
			ch3_title = "搬进真皮现代沙发"
			ch3_flavor = "把沙发摆在一楼的落地窗前。"
			ch3_note = "一楼有地方坐了。"
			ch4_id = "cat_cc0_desk_lamp"
			ch4_title = "点亮窗边摇臂台灯"
			ch4_flavor = "沿木梯上二楼，给书桌添盏灯。"
			ch4_note = "台灯照亮了桌面。"
			ch5_kind = "craft_item"
			ch5_target_id = "cat_coffee_bar"
			ch5_title = "布置咖啡角"
			ch5_flavor = "把咖啡吧台放在客厅一角。"
			ch5_note = "咖啡吧台装好了。"
		"sky_attic":
			ch3_id = "cat_attic_tatami_bed"
			ch3_title = "在天窗下铺床"
			ch3_flavor = "把榻榻米床摆在斜顶天窗下。"
			ch3_note = "躺下就能看见天空。"
			ch4_id = "cat_attic_telescope"
			ch4_title = "架好望远镜"
			ch4_flavor = "在天窗旁给三脚架腾个位置。"
			ch4_note = "等天晴就能看星星了。"
			ch5_kind = "craft_item"
			ch5_target_id = "cat_attic_botanical_rug"
			ch5_title = "铺上彩绘植物圆地毯"
			ch5_flavor = "把圆毯铺在床边。"
			ch5_note = "下床不用踩冷地板了。"
		"european_manor":
			ch3_id = "cat_vintage_gramophone"
			ch3_title = "摆上银号角留声机"
			ch3_flavor = "给留声机找个平稳的地方。"
			ch3_note = "放张唱片听听。"
			ch4_id = "cat_modern_sideboard"
			ch4_title = "布置法式玄关斗柜"
			ch4_flavor = "在门口摆好斗柜和全身镜。"
			ch4_note = "进门就有地方放东西了。"
			ch5_kind = "build_expansion"
			ch5_target_id = "modern_garden"
			ch5_title = "修整前院景观花园"
			ch5_flavor = "铺好青石路，沿树篱装上地灯。"
			ch5_note = "前院的灯亮了。"

	var ch5_dict: Dictionary = {
		"index": 4,
		"kind": ch5_kind,
		"label": "第 5 步 / 共 5 步",
		"title": ch5_title,
		"flavor": ch5_flavor,
		"completeTitle": "%s已完工" % house_name,
		"completeNote": ch5_note,
	}
	if ch5_kind == "craft_item":
		ch5_dict["itemId"] = ch5_target_id
	else:
		ch5_dict["expansionId"] = ch5_target_id

	return [
		{
			"index": 0,
			"kind": "cabin_stage_1",
			"label": "第 1 步 / 共 5 步",
			"title": "搭起外墙与屋顶",
			"flavor": "在%s的松林倒木堆收集 4 份浮木，回工作台搭建%s。" % [biome_name, house_name],
			"requirements": [
				{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
			],
			"completeTitle": "外墙与屋顶完工",
			"completeNote": "今晚不用淋雨了。",
		},
		{
			"index": 1,
			"kind": "cabin_stage_2",
			"label": "第 2 步 / 共 5 步",
			"title": "装上朝向%s的落地窗" % water_word,
			"flavor": "去%s找 2 块旧玻璃。再带 2 份浮木，回工作台给%s这面装窗。" % [glass_hint, water_word],
			"requirements": [
				{"materialId": "salvaged_glass", "count": 2, "locationHint": glass_hint},
				{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
			],
			"completeTitle": "落地窗安装完成",
			"completeNote": "关上门，风声小多了。",
		},
		{
			"index": 2,
			"kind": "craft_item",
			"itemId": ch3_id,
			"label": "第 3 步 / 共 5 步",
			"title": ch3_title,
			"flavor": ch3_flavor,
			"completeTitle": "已完成%s" % ch3_title,
			"completeNote": ch3_note,
		},
		{
			"index": 3,
			"kind": "craft_item",
			"itemId": ch4_id,
			"label": "第 4 步 / 共 5 步",
			"title": ch4_title,
			"flavor": ch4_flavor,
			"completeTitle": "已完成%s" % ch4_title,
			"completeNote": ch4_note,
		},
		ch5_dict,
	]
