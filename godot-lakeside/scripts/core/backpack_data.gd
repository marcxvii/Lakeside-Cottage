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
		"desc": "用于敲采天然岩矿与碎石堆，取得风化石块和零星金属",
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
		"desc": "照亮夜色与雨雪薄雾，安心辨认水岸倒木和旧物",
		"accent": Color(1.0, 0.88, 0.52),
	},
	"mop": {
		"id": "mop",
		"slot": 6,
		"name": "旧棉线拖把",
		"shortName": "拖把",
		"desc": "按住左键左右扫擦墙、地与窗上的污渍；清理达 90% 后残余污渍会自动冲净",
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
		"desc": "被风雨打磨过的干燥原木，用来搭墙、铺露台和做木质家具。",
		"color": Color(0.76, 0.54, 0.34),
	},
	"weathered_stone": {
		"name": "风化石块",
		"tool": "矿镐",
		"source": "天然岩石、风化石矿堆",
		"desc": "质地扎实的天然山石，适合砌壁炉、铺花园步道与建洋房。",
		"color": Color(0.66, 0.70, 0.74),
	},
	"salvaged_glass": {
		"name": "完整旧玻璃",
		"tool": "手斧 / 撬棍 / 空手",
		"source": "旧屋窗框、废弃船屋、旧中继线杆",
		"desc": "保存完好的厚实玻璃板，用来装大落地窗、阳光房和灯罩。",
		"color": Color(0.56, 0.84, 0.96),
	},
	"scrap_metal": {
		"name": "废金属",
		"tool": "撬棍",
		"source": "废弃船屋、发电机棚、旧中继线杆",
		"desc": "结实的旧钢架与铁件，可用于钢木结构、车库和复古灯具。",
		"color": Color(0.62, 0.68, 0.76),
	},
	"rough_fabric": {
		"name": "粗麻布",
		"tool": "撬棍 / 手斧 / 空手",
		"source": "旧帐篷、旧屋窗框、风倒木、潮线拾遗",
		"desc": "厚实耐用的旧帆布与棉麻，用来做沙发靠垫、地毯和暖被。",
		"color": Color(0.86, 0.78, 0.62),
	},
	"copper_wire": {
		"name": "旧铜线",
		"tool": "撬棍 / 手斧",
		"source": "旧中继线杆、发电机棚、风倒木",
		"desc": "完好的铜芯导线，能点亮各种暖光灯饰、唱片机和家用电器。",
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
		"desc": "从旧中继线杆的继电器里拆出的温润电子管，装进老收音机仍会亮起暖光。",
		"color": Color(0.98, 0.76, 0.42),
	},
	"relic_stained_glass": {
		"id": "relic_stained_glass",
		"name": "彩绘老玻璃片",
		"desc": "劈开旧屋窗框时取下的琥珀色彩绘玻璃，迎光看格外透亮。",
		"color": Color(0.58, 0.88, 0.94),
	},
	"relic_postcard": {
		"id": "relic_postcard",
		"name": "手绘风景明信片",
		"desc": "夹在潮线漂木与旧渔网之间的明信片，背面写着：「风再大，回家关上门就暖和了。」",
		"color": Color(0.92, 0.68, 0.72),
	},
	"relic_boat_ticket": {
		"id": "relic_boat_ticket",
		"name": "褪色的旧船票",
		"desc": "湖湾旧木栈桥的木板缝里夹着半张旧船票，目的地一栏被雨水晕开了，只看得清「归航」二字。",
		"color": Color(0.86, 0.74, 0.52),
	},
	"relic_frozen_key": {
		"id": "relic_frozen_key",
		"name": "冰封铜钥匙",
		"desc": "冻在雪道旧邮亭窗台上的铜钥匙，齿痕被摩挲得发亮，像是有人每天都会回来开一次门。",
		"color": Color(0.72, 0.86, 0.94),
	},
	"relic_maple_jar": {
		"id": "relic_maple_jar",
		"name": "枫糖旧陶罐",
		"desc": "果园推车上的小陶罐，封口的蜡还完好，轻轻摇晃能听见细碎的糖粒声。",
		"color": Color(0.82, 0.46, 0.28),
	},
	"relic_compass": {
		"id": "relic_compass",
		"name": "铜壳航海罗盘",
		"desc": "搁浅木船残骸里的黄铜罗盘，指针不再指北，却总稳稳地朝着小屋的方向。",
		"color": Color(0.88, 0.68, 0.36),
	},
	"relic_bamboo_chime": {
		"id": "relic_bamboo_chime",
		"name": "竹刻风铃签",
		"desc": "石灯废亭檐下的竹签，正面刻着「风来听风」，背面刻着「雨落听雨」。",
		"color": Color(0.56, 0.78, 0.52),
	},
	"relic_neon_tube": {
		"id": "relic_neon_tube",
		"name": "旧霓虹灯管",
		"desc": "天台旧水塔旁拆下的细灯管，通电后还会亮起半截暖橘色的「晚安」。",
		"color": Color(0.98, 0.58, 0.36),
	},
	"relic_snow_bell": {
		"id": "relic_snow_bell",
		"name": "雪藏旧铜铃",
		"desc": "顺着雪地脚印在积雪下找到的小铜铃，轻轻一摇，铃声清亮得像有人在门口迎你回家。",
		"color": Color(0.82, 0.92, 0.98),
	},
	"relic_tape_lake": {
		"id": "relic_tape_lake",
		"name": "旧磁带 · 湖上渡歌",
		"desc": "壳子上用铅笔写着「老顾 · 黄昏渡船」。放进收音机旁的磁带仓，能听见船桨划水和一段慢悠悠的口琴。",
		"color": Color(0.86, 0.68, 0.44),
	},
	"relic_tape_snow": {
		"id": "relic_tape_snow",
		"name": "旧磁带 · 雪道邮铃",
		"desc": "标签上写着「阿澄 · 雪天试音」。磁带里有踩雪声、邮亭檐下的铜铃，还有一句「信到了」。",
		"color": Color(0.74, 0.86, 0.94),
	},
	"relic_tape_maple": {
		"id": "relic_tape_maple",
		"name": "旧磁带 · 枫糖炉边",
		"desc": "橙红色贴纸上画着一片枫叶。录着果园里孩子们的笑声和炉子上咕嘟咕嘟熬枫糖的动静。",
		"color": Color(0.88, 0.50, 0.30),
	},
	"relic_tape_coast": {
		"id": "relic_tape_coast",
		"name": "旧磁带 · 灯塔潮声",
		"desc": "海风把外壳吹得有些发白。磁带里是守塔人沈伯的絮叨、海浪拍礁，以及灯塔转动的低鸣。",
		"color": Color(0.46, 0.68, 0.84),
	},
	"relic_tape_bamboo": {
		"id": "relic_tape_bamboo",
		"name": "旧磁带 · 竹径雨声",
		"desc": "竹青色的磁带，缠着一圈麻绳。录着雨打竹叶的沙沙声和一位制灯师傅哼的小调。",
		"color": Color(0.56, 0.78, 0.56),
	},
	"relic_tape_city": {
		"id": "relic_tape_city",
		"name": "旧磁带 · 天台晚风",
		"desc": "旧城照相馆留下的磁带，A 面是晚风与远处的车流，B 面是陈师傅那句「照片洗好了，随时来取」。",
		"color": Color(0.88, 0.60, 0.44),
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
		"id": "mail_landmark_1",
		"sender": "进山送信的邮差老吴",
		"title": "这片地方独有的那处旧迹，替我去看看",
		"body": "每片山谷都留着一处别人搬走时没带走的旧地方——栈桥、邮亭、推车、木船、石灯亭或是天台水塔。带上趁手的工具去拆开它，里面多半还藏着一点旧主人的念想。",
		"goalText": "拆解本地图专属旧迹 1 次",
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
		"sender": "退休线务员老赵",
		"title": "山脊上的旧线杆还能拆",
		"body": "山脊和旧巷各留着一处旧中继线杆、旧屋窗框料堆。带上撬棍或手斧，分几下拆完，铜线、旧玻璃和麻布就能收进背囊。替我去拆 1 处，这批石块和麻布就归你。",
		"goalText": "拆解 1 处旧中继线杆或旧屋窗框料堆",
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
		"title": "水退以后，去潮线看看",
		"body": "雨雪过后，水边会留下漂木、旧渔网和玻璃碎片。空着手走近，按 E 就能把它们拾走。去潮线拾遗 1 次，我再补你一份全套零件。",
		"goalText": "在潮线拾遗处拾取 1 次",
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
