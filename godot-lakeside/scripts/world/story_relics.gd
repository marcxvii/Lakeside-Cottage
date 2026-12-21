class_name StoryRelics
extends Node3D

## v0.14 「末世余温」遗物与无线电叙事：
## 每张生态地图在木屋院落附近散落 1 张手写便签与 1 盒旧磁带。
## 便签可按 [E] 阅读；磁带收入背包奇物栏，并在复古真空管收音机上解锁专属短波频道。

const NOTE_DEFS: Dictionary = {
	"lakeside": {
		"title": "夹在栈桥木板缝里的便签",
		"kicker": "湖湾旧栈桥的便签",
		"body": "阿芸，水涨了，最后一班船也停了。船票压在栈桥底下，树桩上那盒带子里，有你最爱听的口琴。\n\n老顾",
	},
	"snowy_mountain": {
		"title": "压在邮亭窗台下的便签",
		"kicker": "雪道旧邮亭的便签",
		"body": "我送了八年信，最后这封没送出去，只好录在旁边的磁带里。钥匙还在窗台上，冷了就进来烤火。\n\n阿澄",
	},
	"autumn_valley": {
		"title": "系在果园推车把手上的便签",
		"kicker": "枫林旧果园的便签",
		"body": "今年头一锅枫糖，尝尝。小满要是来找那盒带子，就说在推车旁的木墩上。\n\n宁婶",
	},
	"coastal_lighthouse": {
		"title": "压在小船舱底的便签",
		"kicker": "礁岸搁浅木船的便签",
		"body": "这船搁浅过一回，我补好了。罗盘和磁带都留给你。起雾了就认灯塔，我在那儿值夜。\n\n沈伯",
	},
	"bamboo_valley": {
		"title": "挂在石灯废亭梁下的便签",
		"kicker": "竹径石灯废亭的便签",
		"body": "石灯是给赶夜路的人点的。亭外石台上有盒磁带，录的是竹林里的雨声。\n\n阿岚",
	},
	"rainy_rooftop": {
		"title": "压在天台水塔底座下的便签",
		"kicker": "天台旧水塔的便签",
		"body": "以前照相馆一打烊，我就上来吹风。照片洗好了，录音搁在水塔边的铁盒里。\n\n陈师傅",
	},
}

const CASSETTE_DEFS: Dictionary = {
	"lakeside": {
		"relicId": "relic_tape_lake",
		"channelId": "ch_lake",
		"title": "老顾的黄昏渡船",
		"subtitle": "晴雨湖畔，老顾留下的磁带",
		"layout": "树桩上的磁带",
	},
	"snowy_mountain": {
		"relicId": "relic_tape_snow",
		"channelId": "ch_snow",
		"title": "阿澄的最后一封信",
		"subtitle": "雪山溪畔，邮差阿澄的磁带",
		"layout": "树桩上的磁带",
	},
	"autumn_valley": {
		"relicId": "relic_tape_maple",
		"channelId": "ch_maple",
		"title": "宁婶的枫糖炉边",
		"subtitle": "秋日枫谷，宁婶炉火边的录音",
		"layout": "树桩上的磁带",
	},
	"coastal_lighthouse": {
		"relicId": "relic_tape_coast",
		"channelId": "ch_coast",
		"title": "沈伯的潮声手记",
		"subtitle": "海崖灯塔，守塔人沈伯的录音",
		"layout": "树桩上的磁带",
	},
	"bamboo_valley": {
		"relicId": "relic_tape_bamboo",
		"channelId": "ch_bamboo",
		"title": "阿岚的风雨小调",
		"subtitle": "雾竹山谷，制灯师傅阿岚的录音",
		"layout": "树桩上的磁带",
	},
	"rainy_rooftop": {
		"relicId": "relic_tape_city",
		"channelId": "ch_city",
		"title": "陈师傅的晚风录音",
		"subtitle": "雨夜老城，陈师傅的晚风录音",
		"layout": "树桩上的磁带",
	},
}

const RADIO_CHANNELS: Array[Dictionary] = [
	{
		"id": "radio_weather",
		"title": "FM 97.4 山谷天气台",
		"subtitle": "天气和路况",
		"requiresRelic": "",
		"lines": [
			"这里是山谷天气台。今天风小，晒被子正好",
			"入夜降温，记得关窗",
			"明早出门拾荒，别忘了带工具和手电",
			"（电流声）",
		],
	},
	{
		"id": "radio_night",
		"title": "AM 630 深夜旧城台",
		"subtitle": "深夜点歌",
		"requiresRelic": "",
		"lines": [
			"AM 630，深夜点歌台。城里的灯还亮着几盏，你那边呢？",
			"有位听众想找个能听见风铃的住处",
			"下一首，送给还在路上的人",
			"（唱片转动声）",
		],
	},
	{
		"id": "ch_lake",
		"title": "老顾的黄昏渡船",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_lake",
		"lines": [
			"（划桨声）",
			"喂，喂……阿芸，听得清吗？我把湖上的声音录下来了",
			"今天这晚霞，跟三十年前咱俩结婚那天一个样",
			"（口琴声，船舷轻轻撞上木桩）",
		],
	},
	{
		"id": "ch_snow",
		"title": "阿澄的最后一封信",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_snow",
		"lines": [
			"沙沙……（靴子踩进新雪的咯吱声）",
			"送信第八年，最后一封，送到了",
			"钥匙还在窗台。冷了就自己开门烤火",
			"（两声铜铃，磁带转到了头）",
		],
	},
	{
		"id": "ch_maple",
		"title": "宁婶的枫糖炉边",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_maple",
		"lines": [
			"（炉火噼啪，枫糖在锅里咕嘟咕嘟冒着泡）",
			"小满，烫！等糖凉了，给后坡的孩子们留一罐",
			"推车搁果园边上。明早还得赶集",
			"（远处传来孩子的笑声）",
		],
	},
	{
		"id": "ch_coast",
		"title": "沈伯的潮声手记",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_coast",
		"lines": [
			"（海浪拍礁，灯塔电机低低地转动）",
			"今夜海雾不重，光柱扫出去十二海里都看得见",
			"岸边那条船啊，我到底没舍得拆",
			"那罗盘早不指北了。你猜怎么着？它老指着那间屋子",
		],
	},
	{
		"id": "ch_bamboo",
		"title": "阿岚的风雨小调",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_bamboo",
		"lines": [
			"（雨点打在竹叶上，细细密密）",
			"石灯亭的檐角又漏雨了，等天晴得补一片青瓦",
			"风铃签刻好了。一面听风，一面听雨",
			"（有人哼着小曲，竹筒敲了一下石头）",
		],
	},
	{
		"id": "ch_city",
		"title": "陈师傅的晚风录音",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_city",
		"lines": [
			"（天台上的晚风，远处是没熄完的车流声）",
			"阿远，照片洗好了，在照相馆的抽屉里",
			"水塔旁边那盏旧霓虹又亮了一半，还是橘色的『晚安』",
			"得，今晚又是我最后一个关灯",
		],
	},
	{
		"id": "laogu_return",
		"title": "老顾",
		"subtitle": "重返湖畔",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": ["喂，听得见吗？我是老顾，以前带你干活的包工头", "长雾一起，湖边就断了电。你那老屋空了好几年，先把漏的地方补上", "我在对岸。天黑前把灯点上，让我知道你安顿好了"],
	},
	{
		"id": "laogu_offer",
		"title": "老顾",
		"subtitle": "栈桥来信",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": ["昨晚看见你家的灯了。手艺没丢啊", "我那棚屋漏风又没电，昨晚只能睡船上。帮我修修？", "灯油和工具升级件抵工钱。工单钉在你屋外的木牌上"],
	},
	{
		"id": "laogu_window",
		"title": "老顾",
		"subtitle": "隔湖通话",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": ["昨晚我在船上，就盯着你那盏灯。今晚换你看我的了"],
	},
	{
		"id": "laogu_done",
		"title": "老顾",
		"subtitle": "栈桥棚屋交房",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"暖灰墙，黄灯。嘿，我随口一说你还真记住了",
			"灯油、升级件，还有我那本旧账，都是你的了",
		],
	},
	{
		"id": "laogu_done_partial",
		"title": "老顾",
		"subtitle": "栈桥棚屋交房",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"跟我说的差点意思。行吧，起码床底下不灌风了",
			"灯油和升级件照给，旧账本也归你",
		],
	},
	{
		"id": "laogu_living",
		"title": "老顾",
		"subtitle": "栈桥棚屋入住",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"昨晚一觉睡到天亮。瞧见对岸那盏灯没？我忘关了",
		],
	},
	{
		"id": "laogu_secret_note",
		"title": "老顾",
		"subtitle": "墙角旧纸条",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"那张纸你看了？水平尺掉湖里了，拿筷子比的，能不歪吗？",
			"又是那只橘猫带的路？少给它喂小鱼干",
		],
	},
	{
		"id": "v3_laogu_welcome",
		"title": "老顾",
		"subtitle": "湖畔来电",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"喂，是我，老顾。到了湖边了吧？",
			"房子还没看吧？空了两年，里头乱糟糟的。先推门进去看看，垃圾清清，电合上，能住人了再慢慢收拾。",
			"收拾完来对岸找我，棚屋那头有活，工钱现结，不拖欠。",
		],
	},
	{
		"id": "v3_laogu_offer",
		"title": "老顾",
		"subtitle": "栈桥委托",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"喂，老朋友，我从对岸瞧见你家灯亮了。收拾得够麻利的啊",
			"安顿下来了吧？房子住着还顺手不？",
			"对了，之前跟你说过的活，我栈桥对岸那间棚屋漏风又断电，想找你帮我翻新收拾利索",
			"工钱一千二现结。要是墙刷成暖灰，再装盏暖黄灯，我再多加三百",
			"具体要求我刚发到你电脑的装修委托平台上了，不急，等你歇好了打开电脑看看就行",
		],
	},
	{
		"id": "v3_laogu_done",
		"title": "老顾",
		"subtitle": "棚屋验收",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"收拾得挺利索，墙和灯都合我意。",
			"一千五给你转过去了，收到了吧？那两件工具你留着用，以后用得上。",
		],
	},
	{
		"id": "v3_laogu_done_partial",
		"title": "老顾",
		"subtitle": "棚屋验收",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"屋里是亮堂多了，就是差点意思。",
			"一千二给你转过去了。工具留着用吧，回头收拾自家也能使。",
		],
	},
	{
		"id": "v3_laogu_window",
		"title": "老顾",
		"subtitle": "对岸亮灯",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"对岸那盏灯看见了吗？",
			"棚屋住着暖和。山里那几户的活不急，等你歇好了，想接再来找我。",
		],
	},
]

const NOTE_CANDIDATES: Array[Vector3] = [
	Vector3(3.1, 0.0, 4.5),
	Vector3(4.3, 0.0, 4.8),
	Vector3(-4.4, 0.0, 4.9),
	Vector3(0.0, 0.0, 5.7),
	Vector3(5.2, 0.0, 3.0),
	Vector3(-5.2, 0.0, 3.3),
	Vector3(6.0, 0.0, 7.6),
	Vector3(0.0, 0.0, 7.6),
]

const CASSETTE_CANDIDATES: Array[Vector3] = [
	Vector3(7.4, 0.0, 7.8),
	Vector3(-7.6, 0.0, 6.8),
	Vector3(8.5, 0.0, 4.2),
	Vector3(-8.4, 0.0, 3.6),
	Vector3(5.6, 0.0, -5.2),
	Vector3(-5.6, 0.0, -5.2),
	Vector3(9.0, 0.0, 9.0),
	Vector3(0.0, 0.0, 10.5),
]

var entries: Array[Dictionary] = []
var _root: Node3D


func _ready() -> void:
	name = "StoryRelics"
	_root = Node3D.new()
	_root.name = "Entries"
	add_child(_root)


func rebuild(terrain: TerrainLake, biome: Dictionary, camp_center: Vector2, cabin_yaw: float, stats: Dictionary) -> void:
	if _root == null:
		_root = Node3D.new()
		add_child(_root)
	for child in _root.get_children():
		_root.remove_child(child)
		child.queue_free()
	entries.clear()
	if terrain == null:
		return

	var biome_id := str(biome.get("id", "lakeside"))
	if not NOTE_DEFS.has(biome_id):
		biome_id = "lakeside"
	var cabin_xz := camp_center
	var notes_read: Array = stats.get("notesRead", [])
	var relics: Array = stats.get("relics", [])
	var cassette_def: Dictionary = CASSETTE_DEFS.get(biome_id, CASSETTE_DEFS["lakeside"])

	var note_pos := _find_land_spot(terrain, cabin_xz, cabin_yaw, NOTE_CANDIDATES)
	_build_note(note_pos, cabin_yaw, biome_id, not notes_read.has(biome_id))

	var cass_pos := _find_land_spot(terrain, cabin_xz, cabin_yaw, CASSETTE_CANDIDATES)
	_build_cassette(cass_pos, cabin_yaw, biome_id, not relics.has(str(cassette_def["relicId"])))


func _find_land_spot(terrain: TerrainLake, cabin_xz: Vector2, cabin_yaw: float, candidates: Array[Vector3]) -> Vector3:
	for local: Vector3 in candidates:
		var rotated := Vector3(local.x, 0.0, local.z).rotated(Vector3.UP, cabin_yaw)
		var wx := cabin_xz.x + rotated.x
		var wz := cabin_xz.y + rotated.z
		if terrain.is_water_blocked(wx, wz):
			continue
		return Vector3(wx, terrain.get_height_at(wx, wz), wz)
	return Vector3(cabin_xz.x, terrain.get_height_at(cabin_xz.x, cabin_xz.y), cabin_xz.y + 5.0)


func _make_ring(mat_color: Color, radius: float) -> Dictionary:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.10
	torus.outer_radius = radius
	torus.rings = 28
	torus.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = mat_color
	mat.emission_enabled = true
	mat.emission = Color(mat_color.r, mat_color.g, mat_color.b)
	mat.emission_energy_multiplier = 1.1
	var mi := MeshInstance3D.new()
	mi.mesh = torus
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.08, 0.0)
	mi.scale = Vector3(1.0, 0.18, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"mesh": mi, "mat": mat}


func _build_note(pos: Vector3, yaw: float, biome_id: String, active: bool) -> void:
	var root := Node3D.new()
	root.name = "StoryNote_%s" % biome_id
	root.position = pos
	root.rotation.y = yaw
	_root.add_child(root)

	var wood_mat := ProceduralTextures.make_material("wood_planks", Color(0.52, 0.38, 0.25), 0.88, 0.0, Vector3(1.0, 2.0, 1.0), "wood_planks_normal", 0.5)
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.93, 0.88, 0.76)
	paper_mat.roughness = 0.92
	var ink_mat := StandardMaterial3D.new()
	ink_mat.albedo_color = Color(0.28, 0.24, 0.20)
	ink_mat.roughness = 0.9

	# Small leaning wooden notice post
	var post_m := CylinderMesh.new()
	post_m.top_radius = 0.04
	post_m.bottom_radius = 0.055
	post_m.height = 0.92
	post_m.radial_segments = 8
	var post := MeshInstance3D.new()
	post.mesh = post_m
	post.material_override = wood_mat
	post.position = Vector3(0.0, 0.46, 0.0)
	root.add_child(post)

	var board_m := BoxMesh.new()
	board_m.size = Vector3(0.40, 0.30, 0.035)
	var board := MeshInstance3D.new()
	board.mesh = board_m
	board.material_override = wood_mat
	board.position = Vector3(0.0, 1.0, 0.02)
	board.rotation.x = -0.34
	root.add_child(board)

	var paper_m := BoxMesh.new()
	paper_m.size = Vector3(0.33, 0.24, 0.012)
	var paper := MeshInstance3D.new()
	paper.mesh = paper_m
	paper.material_override = paper_mat
	paper.position = Vector3(0.0, 0.003, 0.021)
	paper.rotation.x = -0.34
	board.add_child(paper)

	for i in range(4):
		var line_m := BoxMesh.new()
		line_m.size = Vector3(0.25 - float(i % 2) * 0.06, 0.010, 0.004)
		var line := MeshInstance3D.new()
		line.mesh = line_m
		line.material_override = ink_mat
		line.position = Vector3(-0.01, 0.070 - float(i) * 0.046, 0.010)
		paper.add_child(line)

	var ring := _make_ring(Color(1.0, 0.82, 0.50, 0.46), 0.88)
	root.add_child(ring["mesh"])

	entries.append({
		"kind": "story_note",
		"biomeId": biome_id,
		"position": pos + Vector3(0.0, 0.95, 0.0),
		"node": root,
		"ringMat": ring["mat"],
		"ringColor": Color(1.0, 0.82, 0.50),
		"active": active,
	})
	root.visible = active


func _build_cassette(pos: Vector3, yaw: float, biome_id: String, active: bool) -> void:
	var cassette_def: Dictionary = CASSETTE_DEFS.get(biome_id, CASSETTE_DEFS["lakeside"])
	var root := Node3D.new()
	root.name = "StoryCassette_%s" % biome_id
	root.position = pos
	root.rotation.y = yaw + 0.6
	_root.add_child(root)

	var bark_mat := ProceduralTextures.make_material("bark", Color(0.48, 0.35, 0.24), 0.94, 0.0, Vector3(1.0, 2.0, 1.0), "bark_normal", 0.6)
	var top_mat := StandardMaterial3D.new()
	top_mat.albedo_color = Color(0.72, 0.58, 0.40)
	top_mat.roughness = 0.86
	var shell_mat := StandardMaterial3D.new()
	shell_mat.albedo_color = Color(0.20, 0.19, 0.20)
	shell_mat.roughness = 0.54
	var label_mat := StandardMaterial3D.new()
	var rdef: Dictionary = BackpackData.RELIC_DEFS.get(str(cassette_def["relicId"]), {})
	var label_col: Color = rdef.get("color", Color(0.86, 0.68, 0.44))
	label_mat.albedo_color = label_col
	label_mat.roughness = 0.78
	var reel_mat := StandardMaterial3D.new()
	reel_mat.albedo_color = Color(0.94, 0.90, 0.82)
	reel_mat.roughness = 0.5

	# Tree stump pedestal
	var stump_m := CylinderMesh.new()
	stump_m.top_radius = 0.25
	stump_m.bottom_radius = 0.31
	stump_m.height = 0.42
	stump_m.radial_segments = 12
	var stump := MeshInstance3D.new()
	stump.mesh = stump_m
	stump.material_override = bark_mat
	stump.position = Vector3(0.0, 0.21, 0.0)
	root.add_child(stump)

	var top_m := CylinderMesh.new()
	top_m.top_radius = 0.24
	top_m.bottom_radius = 0.25
	top_m.height = 0.03
	top_m.radial_segments = 12
	var top := MeshInstance3D.new()
	top.mesh = top_m
	top.material_override = top_mat
	top.position = Vector3(0.0, 0.425, 0.0)
	root.add_child(top)

	# Cassette tape resting on the stump
	var cassette := Node3D.new()
	cassette.position = Vector3(0.0, 0.475, 0.0)
	cassette.rotation = Vector3(0.10, 0.35, 0.05)
	root.add_child(cassette)

	var shell_m := BoxMesh.new()
	shell_m.size = Vector3(0.27, 0.035, 0.17)
	var shell := MeshInstance3D.new()
	shell.mesh = shell_m
	shell.material_override = shell_mat
	cassette.add_child(shell)

	var label_m := BoxMesh.new()
	label_m.size = Vector3(0.21, 0.010, 0.075)
	var label := MeshInstance3D.new()
	label.mesh = label_m
	label.material_override = label_mat
	label.position = Vector3(0.0, 0.020, -0.032)
	cassette.add_child(label)

	for rx: float in [-0.06, 0.06]:
		var reel_m := CylinderMesh.new()
		reel_m.top_radius = 0.032
		reel_m.bottom_radius = 0.032
		reel_m.height = 0.040
		reel_m.radial_segments = 12
		var reel := MeshInstance3D.new()
		reel.mesh = reel_m
		reel.material_override = reel_mat
		reel.position = Vector3(rx, 0.004, 0.035)
		cassette.add_child(reel)
		var hole_m := CylinderMesh.new()
		hole_m.top_radius = 0.011
		hole_m.bottom_radius = 0.011
		hole_m.height = 0.044
		hole_m.radial_segments = 8
		var hole := MeshInstance3D.new()
		hole.mesh = hole_m
		hole.material_override = shell_mat
		hole.position = Vector3(rx, 0.006, 0.035)
		cassette.add_child(hole)

	var ring := _make_ring(Color(0.62, 0.88, 0.80, 0.50), 0.96)
	root.add_child(ring["mesh"])

	entries.append({
		"kind": "story_cassette",
		"biomeId": biome_id,
		"relicId": str(cassette_def["relicId"]),
		"channelId": str(cassette_def["channelId"]),
		"name": "旧磁带",
		"position": pos + Vector3(0.0, 0.45, 0.0),
		"node": root,
		"ringMat": ring["mat"],
		"ringColor": Color(0.62, 0.88, 0.80),
		"active": active,
	})
	root.visible = active


func get_nearest_interactable(player_pos: Vector3) -> Dictionary:
	if not visible:
		return {}
	for entry: Dictionary in entries:
		if not bool(entry.get("active", false)):
			continue
		var ep: Vector3 = entry["position"]
		if Vector2(player_pos.x - ep.x, player_pos.z - ep.z).length() < 2.35:
			return entry
	return {}


func mark_collected(entry: Dictionary) -> void:
	entry["active"] = false
	var node_v: Variant = entry.get("node", null)
	if node_v is Node3D:
		(node_v as Node3D).visible = false


func update_relics(dt: float, elapsed: float) -> void:
	if not visible:
		return
	for entry: Dictionary in entries:
		if not bool(entry.get("active", false)):
			continue
		var rmat_v: Variant = entry.get("ringMat", null)
		if rmat_v is StandardMaterial3D:
			var rmat := rmat_v as StandardMaterial3D
			var col: Color = entry.get("ringColor", Color(1.0, 0.82, 0.5))
			var alpha := 0.38 + 0.22 * (0.5 + 0.5 * sin(elapsed * 2.6))
			rmat.albedo_color = Color(col.r, col.g, col.b, alpha)


static func get_note_def(biome_id: String) -> Dictionary:
	return NOTE_DEFS.get(biome_id, NOTE_DEFS["lakeside"])


static func get_cassette_def(biome_id: String) -> Dictionary:
	return CASSETTE_DEFS.get(biome_id, CASSETTE_DEFS["lakeside"])


static func get_radio_channels(relics: Array) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for ch: Dictionary in RADIO_CHANNELS:
		if bool(ch.get("hidden", false)):
			continue
		var req := str(ch.get("requiresRelic", ""))
		if not req.is_empty() and not relics.has(req):
			continue
		list.append(ch)
	return list


static func get_channel(channel_id: String) -> Dictionary:
	for ch: Dictionary in RADIO_CHANNELS:
		if str(ch.get("id", "")) == channel_id:
			return ch
	return {}
