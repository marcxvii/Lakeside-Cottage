class_name JourneyProfile
extends RefCounted

## 4-question atmospheric onboarding quiz that initializes the world, narrative tone,
## personalized Story Mode quest chain, and Game Mode branch (story vs free_build).

const HOUSE_STYLE_ORDER: Array[String] = [
	"classic_log",
	"nordic_glass",
	"wabi_tea",
	"modern_villa",
	"nyc_penthouse",
	"european_manor",
]

const HOUSE_STYLE_DEFS: Dictionary = {
	"classic_log": {
		"id": "classic_log",
		"name": "经典原木小屋",
		"tags": ["原木尖顶", "温暖壁炉风"],
		"description": "粗犷温润的原木墙体与斜坡木屋顶，搭配朝景大落地窗与暖黄门廊灯，最具经典隐居温度。",
		"requirements": [
			{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
			{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边船屋 / 溪畔木棚"},
		],
	},
	"nordic_glass": {
		"id": "nordic_glass",
		"name": "北欧全景玻璃屋",
		"tags": ["深色钢木", "三面观景"],
		"description": "利落的深灰钢木构架搭配三面宽幅落地玻璃，无论是漫天飞雪还是细雨湖面，在室内都能 270° 尽收眼底。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "湖边船屋 / 溪畔木棚"},
			{"materialId": "scrap_metal", "count": 2, "locationHint": "湖边船屋 / 发电机棚"},
			{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
		],
	},
	"wabi_tea": {
		"id": "wabi_tea",
		"name": "山居侘寂茶寮",
		"tags": ["素墙瓦檐", "和风禅意"],
		"description": "素雅暖灰泥墙、深炭色瓦檐与温润木格窗棂，室内铺设柔暖榻榻米色调木板，雨夜煮茶格外宁静。",
		"requirements": [
			{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷"},
			{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
			{"materialId": "rough_fabric", "count": 2, "locationHint": "岸边旧帐篷"},
		],
	},
	"modern_villa": {
		"id": "modern_villa",
		"name": "现代轻奢山景别墅",
		"tags": ["现代豪宅", "黑钢大落地窗"],
		"description": "黑钢工字梁、暖木吊顶、高级微水泥灰墙与三面通顶黑框落地窗，可自由搭配车库、花园与室内恒温泳池。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "湖边船屋 / 江畔旧渡栈"},
			{"materialId": "scrap_metal", "count": 3, "locationHint": "发电机棚 / 废弃船屋"},
			{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
		],
	},
	"nyc_penthouse": {
		"id": "nyc_penthouse",
		"name": "纽约云端摩天公寓",
		"tags": ["直达顶层电梯", "纽约全景夜景"],
		"description": "一楼为典雅都市大厦大堂，进门乘私人电梯直达高空全落地窗摩天大平层，俯瞰璀璨摩天楼夜景；出门即可继续收集材料。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 5, "locationHint": "江畔旧渡栈 / 湖边船屋"},
			{"materialId": "scrap_metal", "count": 4, "locationHint": "发电机棚 / 废弃船屋"},
			{"materialId": "copper_wire", "count": 3, "locationHint": "发电机棚"},
		],
	},
	"european_manor": {
		"id": "european_manor",
		"name": "复古摩登小洋房",
		"tags": ["法式砖石", "人字拼木地板"],
		"description": "红砖石材立面配法式格栅落地窗、锻铁花艺护栏与复古壁灯，室内铺设温润人字拼木地板，典雅大气。",
		"requirements": [
			{"materialId": "weathered_stone", "count": 4, "locationHint": "岸边旧帐篷 / 露台旧货棚"},
			{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆 / 旧木箱堆"},
			{"materialId": "salvaged_glass", "count": 3, "locationHint": "湖边船屋 / 江畔旧渡栈"},
		],
	},
}


static func get_quiz_questions() -> Array[Dictionary]:
	return [
		{
			"key": "biome",
			"stepLabel": "1 / 4 · 选景",
			"question": "想住在哪片风景里？",
			"subtitle": "点击卡片，身后 3D 世界会实时切换",
			"options": [
				{
					"id": "snowy_mountain",
					"title": "雪山溪畔",
					"desc": "雪峰 · 溪流 · 飘雪",
					"badge": "雪景",
				},
				{
					"id": "lakeside",
					"title": "晴雨湖畔",
					"desc": "松林 · 湖岸 · 细雨",
					"badge": "湖景",
				},
				{
					"id": "autumn_valley",
					"title": "秋日枫谷",
					"desc": "红枫 · 溪谷 · 暖雾",
					"badge": "秋谷",
				},
				{
					"id": "coastal_lighthouse",
					"title": "海崖灯塔",
					"desc": "海湾 · 浪花 · 灯塔",
					"badge": "海滨",
				},
				{
					"id": "bamboo_valley",
					"title": "雾竹山谷",
					"desc": "翠竹 · 清溪 · 石灯",
					"badge": "禅竹",
				},
				{
					"id": "rainy_rooftop",
					"title": "雨夜老城",
					"desc": "霓虹 · 细雨 · 江畔",
					"badge": "都市",
				},
			],
		},
		{
			"key": "vibe",
			"stepLabel": "2 / 4 · 定调",
			"question": "夜晚关上门，偏爱哪种氛围？",
			"subtitle": "决定你的小屋称号与主线定制家具",
			"options": [
				{
					"id": "cozy_hearth",
					"title": "围炉烤火",
					"desc": "石砌壁炉 · 暖光落地灯",
					"badge": "暖火",
				},
				{
					"id": "music_cafe",
					"title": "黑胶咖啡",
					"desc": "复古唱片机 · 手冲咖啡角",
					"badge": "音乐",
				},
				{
					"id": "botanical_zen",
					"title": "茶席花房",
					"desc": "原木茶几 · 玻璃阳光房",
					"badge": "茶禅",
				},
				{
					"id": "stargazer",
					"title": "观星放空",
					"desc": "观景躺椅 · 星空吊灯",
					"badge": "星夜",
				},
			],
		},
		{
			"key": "festival",
			"stepLabel": "3 / 4 · 时节",
			"question": "此刻窗外，正值什么时节？",
			"subtitle": "节日氛围可叠加在任意游玩模式中，随时可在 [ESC] 菜单切换",
			"options": [
				{
					"id": "none",
					"title": "平日四季",
					"desc": "纯粹的自然四季与静谧隐居时光",
					"badge": "日常",
				},
				{
					"id": "christmas",
					"title": "圣诞冬夜",
					"desc": "屋檐彩灯花环 · 12 款圣诞专属造物 · 圣诞老人夜空送礼彩蛋",
					"badge": "节日装扮",
				},
			],
		},
		{
			"key": "mode",
			"stepLabel": "4 / 4 · 开局",
			"question": "选择游玩模式",
			"subtitle": "随时可在菜单切换模式重开",
			"options": [
				{
					"id": "story",
					"title": "主线探索模式",
					"desc": "自带木屋骨架 · 5 章专属任务引导 · 推荐初玩",
					"badge": "循迹而居",
				},
				{
					"id": "free_build",
					"title": "自由建造模式",
					"desc": "自选地点扎营 · 仅工作台开局 · 解锁全能建造图鉴",
					"badge": "高自由度",
				},
			],
		},
	]


static func create_default_profile() -> Dictionary:
	return {
		"origin": "escape_city",
		"biome": "snowy_mountain",
		"vibe": "cozy_hearth",
		"festival": "none",
		"mode": "story",
	}


static func generate_cabin_title(profile: Dictionary) -> String:
	var biome_prefix := {
		"snowy_mountain": "雪溪",
		"lakeside": "湖畔",
		"autumn_valley": "枫谷",
		"coastal_lighthouse": "灯塔",
		"bamboo_valley": "翠竹",
		"rainy_rooftop": "夜城",
	}
	var vibe_suffix := {
		"cozy_hearth": "听火斋",
		"music_cafe": "黑胶屋",
		"botanical_zen": "茶语舍",
		"stargazer": "观星阁",
	}
	var p := str(biome_prefix.get(str(profile.get("biome", "snowy_mountain")), "山间"))
	var s := str(vibe_suffix.get(str(profile.get("vibe", "cozy_hearth")), "隐居舍"))
	return "%s%s" % [p, s]


static func get_recommended_house_style(profile: Dictionary) -> String:
	if str(profile.get("biome", "")) == "rainy_rooftop":
		return "nyc_penthouse"
	match str(profile.get("vibe", "cozy_hearth")):
		"stargazer":
			return "modern_villa"
		"botanical_zen":
			return "wabi_tea"
		_:
			return "classic_log"


static func get_origin_opening_line(profile: Dictionary) -> String:
	match str(profile.get("origin", "escape_city")):
		"quiet_aftermath":
			return "旧世界的喧嚣已然沉寂，但只要亲手点亮这盏灯，这里就是新的起点。"
		"seek_inspiration":
			return "把时间交还给山风与四季，灵感总会在不经意间敲响木门。"
		"dream_builder":
			return "一砖一木皆由心意而生，这片风景正等待你的构想落成。"
		_:
			return "深吸一口带着松香与水汽的空气，从今天起，只需按自己的节奏生活。"


static func get_story_chapters(profile: Dictionary, biome: Dictionary) -> Array[Dictionary]:
	var is_stream: bool = biome.get("water_mode", "lake") == "stream"
	var water_word := "山间小溪" if is_stream else "开阔湖面"
	var glass_hint := "溪畔旧木棚" if is_stream else "湖边废弃船屋"
	var biome_name := str(biome.get("name", "山谷"))
	var vibe := str(profile.get("vibe", "cozy_hearth"))
	var origin_line := get_origin_opening_line(profile)

	var sig1_id := "cat_stone_fireplace"
	var sig1_title := "围炉初火"
	var sig1_flavor := "屋顶已经封好，但夜晚仍带寒意。按你的偏好，先为小屋砌一座温暖的小壁炉吧。"
	var sig1_note := "炉火亮起的那一刻，这间木屋真正有了家的心跳。"

	var sig2_id := "cat_floor_lamp"
	var sig2_title := "灯下书香"
	var sig2_flavor := "再添一盏复古暖光落地灯，让微黄灯光洒在木纹地板上，陪你度过每一个雨雪夜。"
	var sig2_note := "暖光与炉火交织，夜色再深也不觉得孤单。"

	var exp_id := "yard_fence"
	var exp_title := "庭院围栏与暖灯"
	var exp_flavor := "室内已初具温度，是时候把前院与篝火区也围成一方只属于自己的天地。"
	var exp_note := "木拱门与夜灯立起，你的隐居避风港正式落成。"

	match vibe:
		"music_cafe":
			sig1_id = "cat_vinyl_player"
			sig1_title = "第一张黑胶"
			sig1_flavor = "安静的小屋缺一段流动的旋律。收集零件，在工作台打造一台复古黑胶唱片机吧。"
			sig1_note = "唱针落下，温暖的乐声填满了整个房间。"
			sig2_id = "cat_coffee_bar"
			sig2_title = "手冲咖啡角"
			sig2_flavor = "有了音乐怎能少了咖啡香？打造一处手冲咖啡角，随时为自己泡一杯热饮。"
			sig2_note = "咖啡热气袅袅升起，这才是理想中的慢生活。"
			exp_id = "lakeside_deck"
			exp_title = "临水听风露台"
			exp_flavor = "在朝水一侧延伸出宽敞木露台，端着咖啡就能听风看水。"
			exp_note = "推门走向临水露台，整片风景都成了你的私享客厅。"
		"botanical_zen":
			sig1_id = "cat_tea_table"
			sig1_title = "一席暖茶"
			sig1_flavor = "按你的心意，先打造一张温润的矮木茶几，作为雨夜煮茶放空的中心。"
			sig1_note = "茶席铺开，时光也跟着慢了下来。"
			sig2_id = "cat_potted_plant"
			sig2_title = "把绿意迎进门"
			sig2_flavor = "为小屋添一盆生机盎然的琴叶榕绿植，让自然气息在室内延续。"
			sig2_note = "窗外是山野，窗内是绿意，心境一片澄明。"
			exp_id = "sunroom"
			exp_title = "东侧玻璃阳光房"
			exp_flavor = "在木屋东侧搭起通透的玻璃阳光房，雨雪天也能在玻璃顶下养花品茶。"
			exp_note = "阳光房落成，四季光影从此毫无保留地照进屋里。"
		"stargazer":
			sig1_id = "cat_deck_lounger"
			sig1_title = "观景躺椅"
			sig1_flavor = "最惬意的事莫过于彻底躺平。收集材料打造一张舒适躺椅，摆在落地窗前吧。"
			sig1_note = "躺下看云卷云舒，所有疲惫都在此刻消散。"
			sig2_id = "cat_wood_chandelier"
			sig2_title = "室内星河"
			sig2_flavor = "在屋顶挂起一盏暖光木环星空吊灯，让屋内夜晚也如星河般温柔。"
			sig2_note = "抬头是星光吊灯，窗外是真实夜空。"
			exp_id = "lakeside_deck"
			exp_title = "水岸观星露台"
			exp_flavor = "在朝水一侧建起观景木露台，夜晚走出屋外就能拥抱整片星空。"
			exp_note = "观星露台完工，这里的每个夜晚都值得被记住。"

	return [
		{
			"index": 0,
			"kind": "cabin_stage_1",
			"label": "第一章 · 1 / 5",
			"title": "遮风挡雨",
			"flavor": "%s 去「%s」的松林倒木堆收集 4 份浮木，回工作台搭起外墙与屋顶。" % [origin_line, biome_name],
			"requirements": [
				{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
			],
			"completeTitle": "第一章达成 · 遮风挡雨",
			"completeNote": "外墙与斜坡屋顶立起，雨雪第一次被温柔地挡在屋外。",
		},
		{
			"index": 1,
			"kind": "cabin_stage_2",
			"label": "第二章 · 2 / 5",
			"title": "推窗见%s" % water_word,
			"flavor": "木屋已有轮廓。去%s寻些完整旧玻璃与浮木，装上正对%s的巨幅落地窗。" % [glass_hint, water_word],
			"requirements": [
				{"materialId": "salvaged_glass", "count": 2, "locationHint": glass_hint},
				{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
			],
			"completeTitle": "第二章达成 · 推窗见景",
			"completeNote": "巨幅落地窗完工！合上木门，听风声瞬间变得低沉柔和。",
		},
		{
			"index": 2,
			"kind": "craft_item",
			"itemId": sig1_id,
			"label": "第三章 · 3 / 5",
			"title": "心之所向 · %s" % sig1_title,
			"flavor": sig1_flavor,
			"completeTitle": "第三章达成 · %s" % sig1_title,
			"completeNote": sig1_note,
		},
		{
			"index": 3,
			"kind": "craft_item",
			"itemId": sig2_id,
			"label": "第四章 · 4 / 5",
			"title": "夜色微光 · %s" % sig2_title,
			"flavor": sig2_flavor,
			"completeTitle": "第四章达成 · %s" % sig2_title,
			"completeNote": sig2_note,
		},
		{
			"index": 4,
			"kind": "build_expansion",
			"expansionId": exp_id,
			"label": "终章 · 5 / 5",
			"title": "拓土成园 · %s" % exp_title,
			"flavor": exp_flavor,
			"completeTitle": "主线圆满 · %s" % generate_cabin_title(profile),
			"completeNote": "%s 已解锁「AI 灵感许愿」与自由漫游！" % exp_note,
		},
	]
