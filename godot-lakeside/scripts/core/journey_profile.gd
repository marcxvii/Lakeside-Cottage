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
		"styleTitle": "山林暖炉木屋风",
		"tags": ["原木尖顶", "温暖壁炉"],
		"description": "温润的原木墙体配上斜坡木屋顶和暖黄门廊灯。主线会带你砌起石壁炉、摆上靠窗摇椅，再把前院木栅栏围起来。",
		"requirements": [
			{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
			{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边船屋或溪畔木棚"},
		],
	},
	"nordic_glass": {
		"id": "nordic_glass",
		"name": "北欧全景玻璃屋",
		"styleTitle": "极简光影观景风",
		"tags": ["深灰钢木", "三面落地窗"],
		"description": "利落的深灰钢木构架加上三面宽幅落地窗，风景尽收眼底。主线会带你布置棉麻双人沙发、暖光落地灯，并建起临水木露台。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "湖边船屋或溪畔木棚"},
			{"materialId": "scrap_metal", "count": 2, "locationHint": "湖边船屋或发电机棚"},
			{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
		],
	},
	"wabi_tea": {
		"id": "wabi_tea",
		"name": "山居侘寂茶寮",
		"styleTitle": "东方茶禅静修风",
		"tags": ["素雅灰墙", "木格窗棂"],
		"description": "暖灰泥墙、深色瓦檐与木格窗棂，雨夜煮茶格外安静。主线会带你摆好矮脚炭炉茶席和纸格屏风，再在东侧搭起玻璃阳光房。",
		"requirements": [
			{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷"},
			{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
			{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
		],
	},
	"modern_villa": {
		"id": "modern_villa",
		"name": "现代轻奢山景别墅",
		"styleTitle": "现代度假大宅风",
		"tags": ["黑钢工字梁", "微水泥墙面"],
		"description": "黑钢结构配暖木吊顶和通顶落地窗，空间开阔大气。主线会带你配齐转角大沙发和大理石中岛厨房，最后扩建室内恒温泳池。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "湖边船屋或江畔旧渡栈"},
			{"materialId": "scrap_metal", "count": 3, "locationHint": "发电机棚或废弃船屋"},
			{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷或露台旧货棚"},
		],
	},
	"nyc_penthouse": {
		"id": "nyc_penthouse",
		"name": "云端 270㎡ 摩天大平层",
		"styleTitle": "摩登海湾大平层风",
		"tags": ["270㎡超大平层", "跨海大桥与摩天楼夜景"],
		"description": "从一楼大堂乘私人电梯直达 68 层 270㎡ 全落地窗大平层，270° 俯瞰灯火通明的玻璃摩天楼群、辽阔海湾与跨海悬索大桥。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 5, "locationHint": "江畔旧渡栈或湖边船屋"},
			{"materialId": "scrap_metal", "count": 4, "locationHint": "发电机棚或废弃船屋"},
			{"materialId": "copper_wire", "count": 3, "locationHint": "发电机棚"},
		],
	},
	"sky_loft": {
		"id": "sky_loft",
		"name": "温馨云端跃层 Loft",
		"styleTitle": "现代挑高双层复式风",
		"tags": ["双层挑高落地窗", "悬浮木梯阁楼"],
		"description": "122㎡ 精致温馨的现代高空跃层公寓，拥有 5.6 米双层挑高海景落地窗、可步行登上的悬浮原木楼梯与玻璃护栏二层睡眠区。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "江畔旧渡栈或湖边船屋"},
			{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆或旧屋窗框料堆"},
			{"materialId": "scrap_metal", "count": 3, "locationHint": "发电机棚或废弃船屋"},
		],
	},
	"sky_attic": {
		"id": "sky_attic",
		"name": "三角天窗顶楼阁楼",
		"styleTitle": "星空斜顶治愈阁楼风",
		"tags": ["斜顶巨幅观景天窗", "雨打天窗观星氛围"],
		"description": "144㎡ 坡顶白色三角顶楼阁楼，配有一扇宽阔的斜顶观景天窗与人字拼木地板。雨夜听雨滴敲打头顶斜窗、晴夜架起望远镜观星赏湾。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "江畔旧渡栈或湖边船屋"},
			{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆或旧屋窗框料堆"},
			{"materialId": "rough_fabric", "count": 3, "locationHint": "岸边旧帐篷或露台旧货棚"},
		],
	},
	"european_manor": {
		"id": "european_manor",
		"name": "复古摩登小洋房",
		"styleTitle": "法式复古庄园风",
		"tags": ["法式砖石", "人字拼木地板"],
		"description": "红砖石材立面配法式格栅落地窗、锻铁护栏与人字拼木地板。主线会带你添置银号角留声机和法式玄关斗柜，再修整出前院景观花园。",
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
		"desc": "阳光通透，水面和远山都清晰明亮",
	},
	{
		"id": "rain",
		"title": "细雨",
		"desc": "窗外淅淅沥沥下着温柔细雨，进屋关门后能清晰听见雨滴轻敲玻璃窗",
	},
	{
		"id": "heavy_rain",
		"title": "大雨",
		"desc": "倾盆大雨拍打着屋顶与巨幅天窗，室内暖光隔绝喧嚣，沉浸感十足",
	},
	{
		"id": "snow",
		"title": "飘雪",
		"desc": "漫天雪花缓缓飘落，踩在雪地上还会留下脚印",
	},
	{
		"id": "mist",
		"title": "暖雾",
		"desc": "淡淡的薄雾绕在林间和水面上，氛围温柔静谧",
	},
]

const FESTIVAL_OPTIONS: Array[Dictionary] = [
	{
		"id": "christmas",
		"title": "圣诞节",
		"desc": "屋檐挂满彩灯与松枝花环，开放全部圣诞限定家具，夜里还会有圣诞老人驾着雪橇送来礼物",
	},
]


static func get_quiz_steps(answers: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = [
		{
			"key": "biome",
			"question": "选择地形",
			"subtitle": "点选任意一张卡片，身后画面会实时切换，进游戏后随时也能换地方",
			"options": [
				{
					"id": "snowy_mountain",
					"title": "雪山溪畔",
					"desc": "这里有连绵的雪峰、清澈的山间小溪和木拱桥，适合听着落雪声慢慢生活",
				},
				{
					"id": "lakeside",
					"title": "晴雨湖畔",
					"desc": "开阔的湖面紧挨着大片松林，晴天看水面波光，雨天听松涛和雨声",
				},
				{
					"id": "autumn_valley",
					"title": "秋日枫谷",
					"desc": "满山谷的金红枫林和缓缓流淌的溪水，空气里总飘着柔和的秋日暖雾",
				},
				{
					"id": "coastal_lighthouse",
					"title": "海崖灯塔",
					"desc": "面前是深蓝海湾和拍岸浪花，远处的红白灯塔入夜后会亮起旋转灯光",
				},
				{
					"id": "bamboo_valley",
					"title": "雾竹山谷",
					"desc": "成片翠竹和青石溪水环绕四周，山谷里常有薄雾与古朴石灯作伴",
				},
				{
					"id": "rainy_rooftop",
					"title": "雨夜老城",
					"desc": "隔江望着老城的高楼霓虹与万家灯火，细雨落在窗边很有都市独居的味道",
				},
			],
		},
		{
			"key": "season_mode",
			"question": "选择普通模式还是节日模式",
			"subtitle": "可以体验日常自然天气，也可以直接换上节日主题装扮",
			"options": [
				{
					"id": "normal",
					"title": "普通模式",
					"desc": "体验日常的晴雨雪雾与昼夜变化，下面可以挑一个喜欢的初始天气",
				},
				{
					"id": "festival",
					"title": "节日模式",
					"desc": "开启专属节日场景装饰和限定家具，目前支持圣诞节主题",
				},
			],
		},
		{
			"key": "mode",
			"question": "选择游玩模式",
			"subtitle": "之后随时可以在菜单里重新选择模式",
			"options": [
				{
					"id": "story",
					"title": "主线模式",
					"desc": "先挑选一套喜欢的房子，跟着游戏一步步把它搭起来并完成专属装修，推荐给刚上手的朋友",
				},
				{
					"id": "free_build",
					"title": "装修模式",
					"desc": "类似无限创造模式，按 Tab 打开图鉴就能直接建造房屋、扩建庭院和摆放任意家具，不用收集材料",
				},
			],
		},
	]

	if str(answers.get("mode", "story")) == "story":
		var house_opts: Array[Dictionary] = []
		for style_id: String in HOUSE_STYLE_ORDER:
			var sdef: Dictionary = HOUSE_STYLE_DEFS[style_id]
			house_opts.append({
				"id": style_id,
				"title": "%s（%s）" % [str(sdef["name"]), str(sdef.get("styleTitle", ""))],
				"desc": str(sdef["description"]),
			})
		steps.append({
			"key": "house_style",
			"question": "选择你的初始房屋",
			"subtitle": "每种房屋都有对应的装修风格与主线任务，选一套最合眼缘的开始吧",
			"options": house_opts,
		})

	return steps


static func create_default_profile() -> Dictionary:
	return {
		"biome": "snowy_mountain",
		"season_mode": "normal",
		"weather": "snow",
		"festival": "none",
		"mode": "story",
		"house_style": "classic_log",
	}


static func generate_cabin_title(profile: Dictionary) -> String:
	var biome_id := str(profile.get("biome", "snowy_mountain"))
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
	var ch3_title := "砌一座石砌壁炉"
	var ch3_flavor := "屋顶和落地窗都弄好了，但夜里还是有点凉。先给原木小屋砌一座小壁炉，把屋里烤暖吧。"
	var ch3_note := "壁炉里的火苗亮起来了，这间木屋终于有了家的温度。"

	var ch4_id := "cat_rocking_chair"
	var ch4_title := "摆一把靠窗木摇椅"
	var ch4_flavor := "有了壁炉，再在窗边添一把舒服的木摇椅，没事的时候坐下来晃一晃、看看窗外。"
	var ch4_note := "夜里关好门，点亮石壁炉，坐上摇椅。收养的橘子也会来烤火。"

	var ch5_kind := "build_expansion"
	var ch5_target_id := "yard_fence"
	var ch5_title := "围起前院木栅栏"
	var ch5_flavor := "屋里已经很温馨了，顺手把前院和篝火区也围上木栅栏与暖灯拱门，让小院更完整。"
	var ch5_note := "前院木栅栏和拱门立起来了，你的山林木屋正式落成！"

	match style_id:
		"nordic_glass":
			ch3_id = "cat_cozy_sofa"
			ch3_title = "添一张棉麻双人沙发"
			ch3_flavor = "北欧玻璃屋的采光极好，先在宽敞的大窗前摆一张松软的棉麻沙发，方便随时窝着看风景。"
			ch3_note = "棉麻沙发摆进屋里，整个玻璃屋一下子温柔了不少。"
			ch4_id = "cat_floor_lamp"
			ch4_title = "点亮复古暖光落地灯"
			ch4_flavor = "入夜后玻璃墙外一片静谧，在沙发旁添一盏暖光落地灯，给屋里留一角舒服的柔光。"
			ch4_note = "暖黄灯光映在玻璃窗上，夜晚的氛围一下子就对了。"
			ch5_kind = "build_expansion"
			ch5_target_id = "lakeside_deck"
			ch5_title = "搭起临水木露台"
			ch5_flavor = "最后在朝水一侧延伸出宽敞的木露台，推门就能走出去吹风看水。"
			ch5_note = "临水木露台完工了，你的北欧全景玻璃屋彻底圆满了！"
		"wabi_tea":
			ch3_id = "cat_tatami_tea_set"
			ch3_title = "布置矮脚炭炉茶席"
			ch3_flavor = "茶寮最重要的就是一席好茶。先打造一套矮脚炭炉围茶席，下雨的时候可以坐在屋里慢慢煮茶。"
			ch3_note = "茶席铺好了，茶壶冒起热气，时光仿佛慢了下来。"
			ch4_id = "cat_bamboo_screen"
			ch4_title = "立起纸格木屏风"
			ch4_flavor = "再做一扇折叠纸格木屏风，给素雅的茶寮隔出安静的层次感。"
			ch4_note = "纸格屏风立在室内，东方茶禅的韵味一下就出来了。"
			ch5_kind = "build_expansion"
			ch5_target_id = "sunroom"
			ch5_title = "扩建东侧玻璃阳光房"
			ch5_flavor = "在茶寮东侧搭起一座通透的玻璃阳光房，以后雨雪天也能在玻璃顶下喝茶养花。"
			ch5_note = "玻璃阳光房建好了，你的侘寂茶寮已经是一方真正的静心小院！"
		"modern_villa":
			ch3_id = "cat_modern_l_sofa"
			ch3_title = "搬进转角大沙发"
			ch3_flavor = "宽敞的现代别墅客厅，先配上一张舒展的灰布 L 型转角大沙发，奠定客厅的核心气场。"
			ch3_note = "L 型大沙发落位，现代山景别墅的客厅立马有了模样。"
			ch4_id = "cat_modern_kitchen_island"
			ch4_title = "装上大理石中岛厨房"
			ch4_flavor = "接着给别墅配一套大理石中岛吧台与双开门冰箱，下厨、调饮和聚会都更惬意。"
			ch4_note = "中岛厨房装好了，这套现代别墅越看越像度假大宅。"
			ch5_kind = "build_expansion"
			ch5_target_id = "indoor_spa_pool"
			ch5_title = "扩建室内恒温泳池"
			ch5_flavor = "最后在临景一侧扩建全景落地窗恒温泳池水疗房，把度假感拉满。"
			ch5_note = "室内恒温泳池完工了，你的现代轻奢山景别墅正式落成！"
		"nyc_penthouse":
			ch3_id = "cat_modern_l_sofa"
			ch3_title = "布置云端转角大沙发"
			ch3_flavor = "乘电梯来到 68 层 270㎡ 全景大平层，先在落地窗前摆一张宽大的转角沙发，瘫着看跨海大桥和高楼夜景最舒服。"
			ch3_note = "大沙发正对整面落地窗，高空客厅的松弛感立刻就有了。"
			ch4_id = "cat_vinyl_player"
			ch4_title = "添置复古黑胶唱片机"
			ch4_flavor = "摩天大平层怎么能少了音乐？找些零件做一台复古黑胶唱片机，让窗外霓虹与海湾夜色配上爵士乐。"
			ch4_note = "唱针落下，黑胶旋律在 68 层高空轻轻回荡。"
			ch5_kind = "craft_item"
			ch5_target_id = "cat_coffee_bar"
			ch5_title = "打造手冲咖啡吧台"
			ch5_flavor = "再给公寓配一角手冲咖啡吧台，早上端着热咖啡看跨海大桥，晚上伴着唱片机小憩。"
			ch5_note = "手冲咖啡吧台摆好了，你的云端 270㎡ 摩天大平层正式装修完成！"
		"sky_loft":
			ch3_id = "cat_cc0_modern_sofa"
			ch3_title = "搬进真皮现代沙发"
			ch3_flavor = "走进 5.6 米挑高跃层客厅，先在一楼全景落地窗前摆上精致的现代沙发，抬头就是二层阁楼。"
			ch3_note = "现代沙发落位，跃层公寓一楼的温馨氛围一下就立住了。"
			ch4_id = "cat_cc0_desk_lamp"
			ch4_title = "点亮窗边摇臂台灯"
			ch4_flavor = "沿着悬浮木梯走上二层，再添一盏经典摇臂护眼台灯，打造面向海湾大桥的高空书桌角。"
			ch4_note = "暖黄台灯光影柔和，坐在窗边看海写字格外惬意。"
			ch5_kind = "craft_item"
			ch5_target_id = "cat_coffee_bar"
			ch5_title = "布置温馨咖啡吧角"
			ch5_flavor = "最后在挑高客厅一角放上手冲咖啡吧台，雨夜煮一杯热饮听雨看灯火。"
			ch5_note = "咖啡吧台落位，你的温馨云端跃层 Loft 正式落成！"
		"sky_attic":
			ch3_id = "cat_attic_tatami_bed"
			ch3_title = "铺设天窗下低矮榻榻米床"
			ch3_flavor = "三角阁楼最迷人的位置就在斜顶大天窗正下方！先铺好柔软宽大的低矮榻榻米床，躺着就能看雨水滑落天窗。"
			ch3_note = "柔软的低矮大床铺好了，抬头就能望见斜顶天窗外的云海与雨幕。"
			ch4_id = "cat_attic_telescope"
			ch4_title = "架起观星天文望远镜"
			ch4_flavor = "顶楼阁楼怎么能少了一架天文望远镜？架在斜顶天窗旁，晴夜看星河、雨夜望远方跨海大桥。"
			ch4_note = "天文望远镜架好了，这间顶楼三角阁楼瞬间充满浪漫气息。"
			ch5_kind = "craft_item"
			ch5_target_id = "cat_attic_botanical_rug"
			ch5_title = "铺上彩绘植物圆地毯"
			ch5_flavor = "最后在人字拼木地板与榻榻米床边铺上一张绚丽的彩绘圆地毯，配齐顶楼阁楼的治愈温度。"
			ch5_note = "彩绘圆地毯铺好了，你的三角天窗顶楼阁楼正式落成！"
		"european_manor":
			ch3_id = "cat_vintage_gramophone"
			ch3_title = "摆上银号角留声机"
			ch3_flavor = "法式砖石小洋房很适合复古乐声。先打造一台银号角留声机，放在人字拼木地板上格外有味道。"
			ch3_note = "留声机摆进了洋房，整个空间一下子有了老电影的浪漫感。"
			ch4_id = "cat_modern_sideboard"
			ch4_title = "布置法式玄关斗柜"
			ch4_flavor = "再添一套法式玄关斗柜与全身镜组，把洋房的精致和仪式感补齐。"
			ch4_note = "玄关斗柜和全身镜落位，复古小洋房已经很有格调。"
			ch5_kind = "build_expansion"
			ch5_target_id = "modern_garden"
			ch5_title = "修整前院景观花园"
			ch5_flavor = "最后把前院铺上青石步道、树篱水景和草坪地灯，给小洋房配一座体面的花园。"
			ch5_note = "前院景观花园完工了，你的复古摩登小洋房正式落成！"

	var ch5_dict: Dictionary = {
		"index": 4,
		"kind": ch5_kind,
		"label": "第 5 步 / 共 5 步",
		"title": ch5_title,
		"flavor": ch5_flavor,
		"completeTitle": "主线完成：%s落成" % house_name,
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
			"flavor": "欢迎来到%s！先去附近的松林倒木堆捡 4 份浮木，回到工作台把%s的外墙和屋顶搭起来。" % [biome_name, house_name],
			"requirements": [
				{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
			],
			"completeTitle": "外墙与屋顶完工",
			"completeNote": "房子有了完整的轮廓，风雨第一次被挡在了外面。",
		},
		{
			"index": 1,
			"kind": "cabin_stage_2",
			"label": "第 2 步 / 共 5 步",
			"title": "装上朝向%s的落地窗" % water_word,
			"flavor": "去%s找 2 块完整旧玻璃，再备 2 份浮木，回工作台装上正对%s的大落地窗。" % [glass_hint, water_word],
			"requirements": [
				{"materialId": "salvaged_glass", "count": 2, "locationHint": glass_hint},
				{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
			],
			"completeTitle": "落地窗安装完成",
			"completeNote": "大落地窗装好了！关上门，窗外的风声瞬间变得低沉柔和。",
		},
		{
			"index": 2,
			"kind": "craft_item",
			"itemId": ch3_id,
			"label": "第 3 步 / 共 5 步",
			"title": ch3_title,
			"flavor": ch3_flavor,
			"completeTitle": "完成了：%s" % ch3_title,
			"completeNote": ch3_note,
		},
		{
			"index": 3,
			"kind": "craft_item",
			"itemId": ch4_id,
			"label": "第 4 步 / 共 5 步",
			"title": ch4_title,
			"flavor": ch4_flavor,
			"completeTitle": "完成了：%s" % ch4_title,
			"completeNote": ch4_note,
		},
		ch5_dict,
	]
