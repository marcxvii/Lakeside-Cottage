class_name BackpackData
extends RefCounted

## Starter gathering tools, backpack item metadata, exploration relics,
## and Traveler's Mailbox barter letters.

const TOOL_ORDER: Array[String] = [
	"axe",
	"pickaxe",
	"crowbar",
	"flashlight",
]

const TOOL_DEFS: Dictionary = {
	"axe": {
		"id": "axe",
		"slot": 1,
		"name": "伐木手斧",
		"shortName": "手斧",
		"desc": "用于砍伐倒木堆与木箱，清脆高效获取浮木",
		"accent": Color(0.86, 0.58, 0.32),
	},
	"pickaxe": {
		"id": "pickaxe",
		"slot": 2,
		"name": "采石矿镐",
		"shortName": "矿镐",
		"desc": "用于敲采风化石矿堆，获取风化石块与零星金属",
		"accent": Color(0.68, 0.78, 0.88),
	},
	"crowbar": {
		"id": "crowbar",
		"slot": 3,
		"name": "拆解撬棍",
		"shortName": "撬棍",
		"desc": "用于撬开废弃船屋、发电机箱、旧帐篷与各类补给箱",
		"accent": Color(0.92, 0.44, 0.36),
	},
	"flashlight": {
		"id": "flashlight",
		"slot": 4,
		"name": "探险手电筒",
		"shortName": "手电筒",
		"desc": "照亮夜色与雨雪迷雾，在风暴抢收时还能干扰巡逻迷雾",
		"accent": Color(1.0, 0.88, 0.52),
	},
}

const MATERIAL_BACKPACK_META: Dictionary = {
	"driftwood": {
		"name": "浮木",
		"tool": "手斧",
		"source": "松林倒木堆、远足补给栈",
		"desc": "被风雨打磨过的干燥原木，用来搭墙、铺露台和做木质家具。",
		"color": Color(0.76, 0.54, 0.34),
	},
	"weathered_stone": {
		"name": "风化石块",
		"tool": "矿镐",
		"source": "风化石矿堆、岸边旧帐篷",
		"desc": "质地扎实的天然山石，适合砌壁炉、铺花园步道与建洋房。",
		"color": Color(0.66, 0.70, 0.74),
	},
	"salvaged_glass": {
		"name": "完整旧玻璃",
		"tool": "撬棍",
		"source": "废弃船屋、漂流补给箱",
		"desc": "保存完好的厚实玻璃板，用来装大落地窗、阳光房和灯罩。",
		"color": Color(0.56, 0.84, 0.96),
	},
	"scrap_metal": {
		"name": "废金属",
		"tool": "撬棍 / 矿镐",
		"source": "废弃船屋、发电机棚、石矿堆",
		"desc": "结实的旧钢架与铁件，可用于钢木结构、车库和复古灯具。",
		"color": Color(0.62, 0.68, 0.76),
	},
	"rough_fabric": {
		"name": "粗麻布",
		"tool": "撬棍",
		"source": "岸边旧帐篷、远足补给栈",
		"desc": "厚实耐用的旧帆布与棉麻，用来做沙发靠垫、地毯和暖被。",
		"color": Color(0.86, 0.78, 0.62),
	},
	"copper_wire": {
		"name": "旧铜线",
		"tool": "撬棍",
		"source": "废弃发电机棚、高坡旧气象站",
		"desc": "完好的铜芯导线，能点亮各种暖光灯饰、唱片机和家用电器。",
		"color": Color(0.90, 0.58, 0.34),
	},
}

const RELIC_ORDER: Array[String] = [
	"relic_tube",
	"relic_stained_glass",
	"relic_postcard",
]

const RELIC_DEFS: Dictionary = {
	"relic_tube": {
		"id": "relic_tube",
		"name": "老式真空电子管",
		"desc": "从远足气象站拆出的温润玻璃电子管，装在音响或老收音机里依然发亮。",
		"color": Color(0.98, 0.76, 0.42),
	},
	"relic_stained_glass": {
		"id": "relic_stained_glass",
		"name": "彩绘老玻璃片",
		"desc": "在深林补给栈找到的琥珀色复古花窗玻璃，迎光看格外透亮。",
		"color": Color(0.58, 0.88, 0.94),
	},
	"relic_postcard": {
		"id": "relic_postcard",
		"name": "手绘风景明信片",
		"desc": "塞在奇遇木箱里的明信片，背面写着：「风再大，回家关上门就暖和了。」",
		"color": Color(0.92, 0.68, 0.72),
	},
}

const MAILBOX_ORDERS: Array[Dictionary] = [
	{
		"id": "mail_photo_1",
		"sender": "路过的摄影师阿林",
		"title": "帮我留一张这里的风景照吧",
		"body": "前阵子路过这片山谷时相机没电了，一直觉得很遗憾。如果你有空，按 P 键拍一张风景纪念照，我就把留下的旧玻璃和铜线送给你。",
		"goalText": "按 P 进入拍照模式并拍下 1 张照片",
		"stat": "photosTaken",
		"deltaTarget": 1,
		"rewards": [
			{"materialId": "salvaged_glass", "count": 3},
			{"materialId": "copper_wire", "count": 2},
		],
	},
	{
		"id": "mail_fish_1",
		"sender": "爱吃鱼的船夫老周",
		"title": "水边鱼情正好，换一捆木料",
		"body": "听说你家附近水清鱼肥！走到水边按 E 抛竿钓起 1 条鱼或漂流奇物，我这儿刚好攒了不少干透的浮木和废金属，全留给你盖房用。",
		"goalText": "在水边成功垂钓 1 次",
		"stat": "totalCatches",
		"deltaTarget": 1,
		"rewards": [
			{"materialId": "driftwood", "count": 4},
			{"materialId": "scrap_metal", "count": 3},
		],
	},
	{
		"id": "mail_expedition_1",
		"sender": "旧气象站维护员",
		"title": "顺路去远处的信号台看看",
		"body": "山谷外围有几处带着微光信标的远足旧站，里面还留着不少好东西。拿着撬棍或矿镐过去探索 1 次，信箱里的这批石块和麻布就归你了。",
		"goalText": "探索 1 处带光柱信标的远足打卡点",
		"stat": "expeditionsCleared",
		"deltaTarget": 1,
		"rewards": [
			{"materialId": "weathered_stone", "count": 4},
			{"materialId": "rough_fabric", "count": 3},
		],
	},
	{
		"id": "mail_storm_1",
		"sender": "守夜巡山人",
		"title": "雨雪或夜里的补给箱别错过",
		"body": "下雨、飘雪或入夜后，外头会刷出漂流补给箱或风暴抢收箱。记得切出 4 号手电筒照路，去撬开 1 个奇遇箱，我再额外补你一份全套零件。",
		"goalText": "开启 1 个天气奇遇箱或风暴抢收箱",
		"stat": "stormCratesOpened",
		"deltaTarget": 1,
		"rewards": [
			{"materialId": "salvaged_glass", "count": 2},
			{"materialId": "copper_wire", "count": 3},
			{"materialId": "scrap_metal", "count": 2},
		],
	},
	{
		"id": "mail_gather_1",
		"sender": "山谷木匠老陈",
		"title": "新工具用得顺手吗？",
		"body": "手斧砍木头、矿镐敲石头、撬棍拆旧棚，工具趁手干活才痛快。用工具完成 3 次完整采集后，来信箱拿我送你的装修备料吧。",
		"goalText": "使用采集工具完成 3 次采集",
		"stat": "gatherCompletions",
		"deltaTarget": 3,
		"rewards": [
			{"materialId": "driftwood", "count": 3},
			{"materialId": "weathered_stone", "count": 3},
			{"materialId": "rough_fabric", "count": 2},
		],
	},
]


static func get_tool_def(tool_id: String) -> Dictionary:
	return TOOL_DEFS.get(tool_id, TOOL_DEFS["axe"])


static func get_tool_name(tool_id: String) -> String:
	return str(get_tool_def(tool_id).get("name", "工具"))


static func get_total_material_count(inventory: Dictionary) -> int:
	var total := 0
	for mat_id: String in CraftApi.MATERIAL_IDS:
		total += int(inventory.get(mat_id, 0))
	return total
