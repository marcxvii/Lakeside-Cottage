class_name BackpackData
extends RefCounted

## Starter gathering tools, backpack item metadata, exploration relics,
## and Traveler's Mailbox barter letters.

const TOOL_ORDER: Array[String] = [
	"axe",
	"pickaxe",
	"crowbar",
	"flashlight",
	"mop",
	"hammer",
	"roller",
]

const TOOL_DEFS: Dictionary = {
	"axe": {
		"id": "axe",
		"slot": 1,
		"name": "伐木手斧",
		"shortName": "手斧",
		"desc": "用于砍伐树木、截取倒木，也用来劈拆旧屋窗框，取得木料与旧玻璃",
		"accent": Color(0.86, 0.58, 0.32),
	},
	"pickaxe": {
		"id": "pickaxe",
		"slot": 2,
		"name": "采石矿镐",
		"shortName": "矿镐",
		"desc": "敲碎岩石和碎石堆，收集风化石块和金属",
		"accent": Color(0.68, 0.78, 0.88),
	},
	"crowbar": {
		"id": "crowbar",
		"slot": 3,
		"name": "拆解撬棍",
		"shortName": "撬棍",
		"desc": "用于拆解废弃船屋、旧帐篷、发电机棚与旧中继线杆",
		"accent": Color(0.92, 0.44, 0.36),
	},
	"flashlight": {
		"id": "flashlight",
		"slot": 4,
		"name": "探险手电筒",
		"shortName": "手电筒",
		"desc": "搬运蓄电池时用不了手电",
		"accent": Color(1.0, 0.88, 0.52),
	},
	"mop": {
		"id": "mop",
		"slot": 6,
		"name": "旧棉线拖把",
		"shortName": "拖把",
		"desc": "按住左键擦洗，擦到 90% 后自动清除剩下的污渍",
		"accent": Color(0.76, 0.84, 0.88),
	},
	"hammer": {
		"id": "hammer", "slot": 7, "name": "修补锤", "shortName": "修补锤",
		"desc": "对准破损处，逐次点击左键修补", "accent": Color(0.93, 0.75, 0.51),
	},
	"roller": {
		"id": "roller", "slot": 8, "name": "滚筒", "shortName": "滚筒",
		"desc": "按住左键横扫墙面，换色键切换色号", "accent": Color(0.93, 0.75, 0.51),
	},
}

const MATERIAL_BACKPACK_META: Dictionary = {
	"driftwood": {
		"name": "浮木",
		"tool": "手斧 / 空手",
		"source": "倒木、风倒木、旧屋窗框、潮线拾遗",
		"desc": "搭墙、铺露台、做木家具都用得上",
		"color": Color(0.76, 0.54, 0.34),
	},
	"weathered_stone": {
		"name": "风化石块",
		"tool": "矿镐",
		"source": "天然岩石、风化石矿堆",
		"desc": "用来砌壁炉、铺路或盖房",
		"color": Color(0.66, 0.70, 0.74),
	},
	"salvaged_glass": {
		"name": "完整旧玻璃",
		"tool": "手斧 / 撬棍 / 空手",
		"source": "旧屋窗框、废弃船屋、旧中继线杆",
		"desc": "用来装落地窗、搭阳光房或做灯罩",
		"color": Color(0.56, 0.84, 0.96),
	},
	"scrap_metal": {
		"name": "废金属",
		"tool": "撬棍",
		"source": "废弃船屋、发电机棚、旧中继线杆",
		"desc": "拆下的钢架和铁件，能搭车库也能做灯具",
		"color": Color(0.62, 0.68, 0.76),
	},
	"rough_fabric": {
		"name": "粗麻布",
		"tool": "撬棍 / 手斧 / 空手",
		"source": "旧帐篷、旧屋窗框、风倒木、潮线拾遗",
		"desc": "旧帆布和棉麻，能做靠垫、地毯和被子",
		"color": Color(0.86, 0.78, 0.62),
	},
	"copper_wire": {
		"name": "旧铜线",
		"tool": "撬棍 / 手斧",
		"source": "旧中继线杆、发电机棚、风倒木",
		"desc": "铜芯还完好，能给灯具和电器接线",
		"color": Color(0.90, 0.58, 0.34),
	},
}

const RELIC_ORDER: Array[String] = [
	"relic_tube",
	"relic_stained_glass",
	"relic_postcard",
	"relic_boat_ticket",
	"relic_frozen_key",
	"relic_maple_jar",
	"relic_compass",
	"relic_bamboo_chime",
	"relic_neon_tube",
	"relic_snow_bell",
	"relic_tape_lake",
	"relic_tape_snow",
	"relic_tape_maple",
	"relic_tape_coast",
	"relic_tape_bamboo",
	"relic_tape_city",
]

const RELIC_DEFS: Dictionary = {
	"relic_tube": {
		"id": "relic_tube",
		"name": "老式真空电子管",
		"desc": "从旧中继线杆上拆下的电子管，通电还能亮",
		"color": Color(0.98, 0.76, 0.42),
	},
	"relic_stained_glass": {
		"id": "relic_stained_glass",
		"name": "彩绘老玻璃片",
		"desc": "从旧窗框上拆下的琥珀色玻璃",
		"color": Color(0.58, 0.88, 0.94),
	},
	"relic_postcard": {
		"id": "relic_postcard",
		"name": "手绘风景明信片",
		"desc": "旧渔网里夹着张明信片，背面写着「风再大，关上门就暖和了」",
		"color": Color(0.92, 0.68, 0.72),
	},
	"relic_boat_ticket": {
		"id": "relic_boat_ticket",
		"name": "褪色的旧船票",
		"desc": "在栈桥缝里捡的半张船票，只剩「归航」两个字还看得清",
		"color": Color(0.86, 0.74, 0.52),
	},
	"relic_frozen_key": {
		"id": "relic_frozen_key",
		"name": "冰封铜钥匙",
		"desc": "邮亭窗台上的铜钥匙，齿都磨亮了",
		"color": Color(0.72, 0.86, 0.94),
	},
	"relic_maple_jar": {
		"id": "relic_maple_jar",
		"name": "枫糖旧陶罐",
		"desc": "果园推车上的小陶罐，封口的蜡还完好，轻轻摇晃能听见细碎的糖粒声",
		"color": Color(0.82, 0.46, 0.28),
	},
	"relic_compass": {
		"id": "relic_compass",
		"name": "铜壳航海罗盘",
		"desc": "旧船里的罗盘不指北，倒是一直指着木屋",
		"color": Color(0.88, 0.68, 0.36),
	},
	"relic_bamboo_chime": {
		"id": "relic_bamboo_chime",
		"name": "竹刻风铃签",
		"desc": "石灯废亭檐下的竹签，正面刻着「风来听风」，背面刻着「雨落听雨」",
		"color": Color(0.56, 0.78, 0.52),
	},
	"relic_neon_tube": {
		"id": "relic_neon_tube",
		"name": "旧霓虹灯管",
		"desc": "天台旧水塔旁拆下的细灯管，通电后还会亮起半截暖橘色的「晚安」",
		"color": Color(0.98, 0.58, 0.36),
	},
	"relic_snow_bell": {
		"id": "relic_snow_bell",
		"name": "雪藏旧铜铃",
		"desc": "顺着脚印找到的小铜铃，还能响",
		"color": Color(0.82, 0.92, 0.98),
	},
	"relic_tape_lake": {
		"id": "relic_tape_lake",
		"name": "磁带：湖上渡歌",
		"desc": "老顾的《黄昏渡船》，划桨声里夹着口琴声",
		"color": Color(0.86, 0.68, 0.44),
	},
	"relic_tape_snow": {
		"id": "relic_tape_snow",
		"name": "磁带：雪道邮铃",
		"desc": "阿澄试音，两声铃响后有人喊「信到了」",
		"color": Color(0.74, 0.86, 0.94),
	},
	"relic_tape_maple": {
		"id": "relic_tape_maple",
		"name": "磁带：枫糖炉边",
		"desc": "枫糖在锅里冒泡，窗外有孩子在笑",
		"color": Color(0.88, 0.50, 0.30),
	},
	"relic_tape_coast": {
		"id": "relic_tape_coast",
		"name": "磁带：灯塔潮声",
		"desc": "沈伯在讲灯塔的事，浪声差点盖过他说话的声音",
		"color": Color(0.46, 0.68, 0.84),
	},
	"relic_tape_bamboo": {
		"id": "relic_tape_bamboo",
		"name": "磁带：竹径雨声",
		"desc": "磁带里有人在雨中哼歌",
		"color": Color(0.56, 0.78, 0.56),
	},
	"relic_tape_city": {
		"id": "relic_tape_city",
		"name": "磁带：天台晚风",
		"desc": "A 面是车流声，B 面是陈师傅喊人取照片",
		"color": Color(0.88, 0.60, 0.44),
	},
}

const MAILBOX_ORDERS: Array[Dictionary] = [
	{
		"id": "mail_photo_1",
		"sender": "路过的摄影师阿林",
		"title": "留张风景照",
		"body": "上回我跑了半天山路，到了才发现相机没电。帮我补张照片？旧玻璃和铜线归你",
		"goalText": "按 P 进入拍照模式，拍 1 张照片",
		"stat": "photosTaken",
		"deltaTarget": 1,
		"rewards": [
			{"materialId": "salvaged_glass", "count": 3},
			{"materialId": "copper_wire", "count": 2},
		],
	},
	{
		"id": "mail_landmark_1",
		"sender": "进山送信的邮差老吴",
		"title": "旧地标里有东西",
		"body": "那地方搬空好几年了。拆开看看，兴许还藏着东西",
		"goalText": "拆开当地的旧地标",
		"stat": "biomeLandmarksCleared",
		"deltaTarget": 1,
		"targetNodeId": "biome_landmark",
		"rewards": [
			{"materialId": "driftwood", "count": 3},
			{"materialId": "copper_wire", "count": 3},
		],
	},
	{
		"id": "mail_fish_1",
		"sender": "爱吃鱼的船夫老周",
		"title": "拿鱼换木料",
		"body": "我出浮木和废金属，你去水边甩一竿。捞着别的也算",
		"goalText": "到水边按 E 抛竿，钓到鱼或漂流物",
		"stat": "totalCatches",
		"deltaTarget": 1,
		"rewards": [
			{"materialId": "driftwood", "count": 4},
			{"materialId": "scrap_metal", "count": 3},
		],
	},
	{
		"id": "mail_expedition_1",
		"sender": "退休线务员老赵",
		"title": "拆根旧线杆",
		"body": "我缺铜线，旧玻璃也收。线杆和窗框挑一个拆，石块和麻布算工钱",
		"goalText": "拆掉一根旧中继线杆或一堆旧窗框",
		"stat": "expeditionsCleared",
		"deltaTarget": 1,
		"targetNodeId": "old_relay_pole",
		"rewards": [
			{"materialId": "weathered_stone", "count": 4},
			{"materialId": "rough_fabric", "count": 3},
		],
	},
	{
		"id": "mail_storm_1",
		"sender": "守夜巡山人",
		"title": "退潮了",
		"body": "水退了，趁别人没去先捡一趟。我拿零件跟你换",
		"goalText": "在岸边空手按 E 拾取一次",
		"stat": "stormCratesOpened",
		"deltaTarget": 1,
		"targetNodeId": "tide_wrack",
		"rewards": [
			{"materialId": "salvaged_glass", "count": 2},
			{"materialId": "copper_wire", "count": 3},
			{"materialId": "scrap_metal", "count": 2},
		],
	},
	{
		"id": "mail_gather_1",
		"sender": "山谷木匠老陈",
		"title": "工具还顺手吗？",
		"body": "试三回，别干到一半就扔下。材料我放信箱里了",
		"goalText": "用工具完成 3 次采集",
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
