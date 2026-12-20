class_name StoryRelics
extends Node3D

## v0.14 「末世余温」遗物与无线电叙事：
## 每张生态地图在木屋院落附近散落 1 张手写便签与 1 盒旧磁带。
## 便签可按 [E] 阅读；磁带收入背包奇物栏，并在复古真空管收音机上解锁专属短波频道。

const NOTE_DEFS: Dictionary = {
	"lakeside": {
		"title": "夹在栈桥木板缝里的便签",
		"kicker": "湖湾旧栈桥 · 手写便签",
		"body": "如果你读到这张纸，说明栈桥还在。\n\n我叫老顾，在这片湖上摆了三十年渡船。从前每到黄昏，我就把船系在第三根木桩上，回家给阿芸烧一壶姜茶。\n\n后来湖面涨了，坐船的人少了。我们把没寄出的船票压在木板底下，又留了一盒磁带在旁边的小树桩上。\n\n哪一天你想听湖，就去收音机里找找那个频道吧。",
	},
	"snowy_mountain": {
		"title": "压在邮亭窗台下的便签",
		"kicker": "雪道旧邮亭 · 手写便签",
		"body": "这条雪道我走了八年。我叫阿澄，是山里的邮差。\n\n大雪封路的时候，邮亭就是半个家。我把铜钥匙磨得发亮，只为了每天回来开一次门。\n\n后来山里的人陆续搬走了，最后一封没寄出的信，我录进了旁边的磁带里。\n\n路过的话，替我摇一摇窗边的铃铛吧。",
	},
	"autumn_valley": {
		"title": "系在果园推车把手上的便签",
		"kicker": "枫林旧果园 · 手写便签",
		"body": "罐子里的枫糖是秋天头一锅，留着给路过的人尝尝。\n\n我叫宁婶，在这片坡上种了半辈子枫树。推车坏了就靠在树下，孩子们放学总爱来推两把。\n\n我走的时候把炉边的话都录进了磁带，放在推车旁的小木墩上。\n\n糖会化的，但甜味会记得很久。",
	},
	"coastal_lighthouse": {
		"title": "压在小船舱底的便签",
		"kicker": "礁岸搁浅木船 · 手写便签",
		"body": "这艘小船是很多年前搁浅在礁石上的，我把它修了修，留在了岸边。\n\n我叫沈伯，守着对面那座灯塔。每天日落前我都会来礁岸看看潮水。\n\n罗盘和磁带留给后来的人——光柱会继续转，船总会靠岸的。\n\n听见海潮的时候，就当作我在跟你打招呼吧。",
	},
	"bamboo_valley": {
		"title": "挂在石灯废亭梁下的便签",
		"kicker": "竹径石灯废亭 · 手写便签",
		"body": "我叫阿岚，在竹径深处做竹灯。\n\n雾起的时候，点一盏石灯，走夜路的人就不会迷路。\n\n风铃签刻好了，雨声也录进了旁边的磁带，就放在亭子外的小石台上。\n\n风来听风，雨落听雨。愿你在这里住得安稳。",
	},
	"rainy_rooftop": {
		"title": "压在天台水塔底座下的便签",
		"kicker": "天台旧水塔 · 手写便签",
		"body": "天台上的风大，但夜景好看。\n\n我叫陈师傅，楼下以前开着老照相馆。打烊后我爱搬把椅子到水箱边吹风，看对面高楼的灯一盏盏亮起来。\n\n照片洗好了，录音也留在了水塔旁边的小铁盒里。\n\n城市再吵，回到家关上门，就只剩自己的雨声了。",
	},
}

const CASSETTE_DEFS: Dictionary = {
	"lakeside": {
		"relicId": "relic_tape_lake",
		"channelId": "ch_lake",
		"title": "湖上频道 · 老顾的黄昏渡船",
		"subtitle": "晴雨湖畔 · 老顾留下的磁带",
		"layout": "院旁小树桩 · 旧磁带",
	},
	"snowy_mountain": {
		"relicId": "relic_tape_snow",
		"channelId": "ch_snow",
		"title": "雪道频道 · 阿澄的最后一封信",
		"subtitle": "雪山溪畔 · 邮差阿澄的磁带",
		"layout": "院旁小树桩 · 旧磁带",
	},
	"autumn_valley": {
		"relicId": "relic_tape_maple",
		"channelId": "ch_maple",
		"title": "果园频道 · 宁婶的枫糖炉边",
		"subtitle": "秋日枫谷 · 宁婶炉火边的录音",
		"layout": "院旁小树桩 · 旧磁带",
	},
	"coastal_lighthouse": {
		"relicId": "relic_tape_coast",
		"channelId": "ch_coast",
		"title": "灯塔频道 · 沈伯的潮声手记",
		"subtitle": "海崖灯塔 · 守塔人沈伯的录音",
		"layout": "院旁小树桩 · 旧磁带",
	},
	"bamboo_valley": {
		"relicId": "relic_tape_bamboo",
		"channelId": "ch_bamboo",
		"title": "竹径频道 · 阿岚的风雨小调",
		"subtitle": "雾竹山谷 · 制灯师傅阿岚的录音",
		"layout": "院旁小树桩 · 旧磁带",
	},
	"rainy_rooftop": {
		"relicId": "relic_tape_city",
		"channelId": "ch_city",
		"title": "天台频道 · 陈师傅的晚风录音",
		"subtitle": "雨夜老城 · 陈师傅的晚风录音",
		"layout": "院旁小树桩 · 旧磁带",
	},
}

const RADIO_CHANNELS: Array[Dictionary] = [
	{
		"id": "radio_weather",
		"title": "FM 97.4 · 山谷天气台",
		"subtitle": "随时可听 · 天气与出行提醒",
		"requiresRelic": "",
		"lines": [
			"「FM 97.4，山谷天气台。今日微风，适合出门走走，也适合把晒过的被子抱回屋里。」",
			"「提醒各位听众：入夜后气温下降，回家记得关好门窗，把暖灯留着。」",
			"「旧迹每天清晨都会重新出现，出门拾荒记得带上顺手的工具和手电。」",
			"（沙沙的电波声里，播音员轻轻念起路况：桥边溪水很清，松林里起了风。）",
		],
	},
	{
		"id": "radio_night",
		"title": "AM 630 · 深夜旧城台",
		"subtitle": "随时可听 · 雨夜点歌与晚归絮语",
		"requiresRelic": "",
		"lines": [
			"「AM 630，深夜点歌台。城里的灯还亮着几盏，你那边呢？」",
			"「有位听众留言说：想找一个听得见风铃的地方，安安静静地住下来。」",
			"「下面这首歌，送给所有晚归的人。门一关，风就进不来了。」",
			"（老唱片沙沙转动，一段暖色旋律从喇叭里慢慢淌出来。）",
		],
	},
	{
		"id": "ch_lake",
		"title": "湖上频道 · 老顾的黄昏渡船",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_lake",
		"lines": [
			"滋——沙沙……（船桨一下一下拨开湖水）",
			"「试音，试音。阿芸，这盒带子留给你，想听湖的时候就按播放。」",
			"「今天晚霞落在湖心上，跟三十年前你嫁给我的那天一模一样。」",
			"（口琴慢慢吹起一段老调，远处传来渡船靠上木桩的轻响。）",
		],
	},
	{
		"id": "ch_snow",
		"title": "雪道频道 · 阿澄的最后一封信",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_snow",
		"lines": [
			"沙沙……（靴子踩进新雪的咯吱声）",
			"「雪道邮亭，第八年。今天最后一封信送到山那边了，收信人笑得很开心。」",
			"「钥匙还是挂在窗台老地方。要是哪天下山的人看见便签，就自己开门进来烤烤火吧。」",
			"（铜铃在屋檐下叮当响了两声，磁带轻轻转到底。）",
		],
	},
	{
		"id": "ch_maple",
		"title": "果园频道 · 宁婶的枫糖炉边",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_maple",
		"lines": [
			"（炉火噼啪，枫糖在锅里咕嘟咕嘟冒着泡）",
			"「小满，别偷吃刚熬好的糖，等凉了再装罐，给后坡的孩子们留一罐。」",
			"「今年的枫叶红得早，推车先放果园边上，明天赶集再拉去镇上。」",
			"（孩子们的笑声从远处传来，混着风吹过枫林的沙沙声。）",
		],
	},
	{
		"id": "ch_coast",
		"title": "灯塔频道 · 沈伯的潮声手记",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_coast",
		"lines": [
			"（海浪拍礁，灯塔电机低低地转动）",
			"「今夜海雾不重，光柱扫出去十二海里都看得见。」",
			"「那只搁浅的小木船我没舍得拆，船头朝岸，像我年轻时第一次靠岸那样。」",
			"「罗盘送给来岛上借宿的年轻人了——指针不指北，但总能让人找到回家的方向。」",
		],
	},
	{
		"id": "ch_bamboo",
		"title": "竹径频道 · 阿岚的风雨小调",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_bamboo",
		"lines": [
			"（雨点打在竹叶上，细细密密）",
			"「石灯亭的檐角又漏雨了，等天晴得补一片青瓦。」",
			"「风铃签刻好了，正面听风，背面听雨。挂在这儿，谁路过都能听见。」",
			"（竹叶沙沙，有人轻轻哼起不成调的小曲，惊鹿「咚」地敲了一下石头。）",
		],
	},
	{
		"id": "ch_city",
		"title": "天台频道 · 陈师傅的晚风录音",
		"subtitle": "磁带遗物解锁",
		"requiresRelic": "relic_tape_city",
		"lines": [
			"（天台上的晚风，远处是没熄完的车流声）",
			"「阿远啊，照片都洗好了，就压在照相馆的抽屉里，随时来取。」",
			"「水塔旁边那盏旧霓虹又亮了一半，还是橘色的『晚安』。」",
			"「城里的灯一盏盏暗下去，没关系，你留的那一盏还暖着。」",
		],
	},
	{
		"id": "laogu_done",
		"title": "对讲机 · 老顾",
		"subtitle": "栈桥棚屋交房",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"滋——「老顾呼叫。棚屋我过目了——暖灰墙没糊弄，暖黄灯也对味，三件家伙摆得像模像样。行，算你手艺过关。」",
			"「别愣着了，报酬和旧账本放你那儿了。今晚我就搬进栈桥棚屋，对岸这盏灯以后我替你守着。」",
		],
	},
	{
		"id": "laogu_done_partial",
		"title": "对讲机 · 老顾",
		"subtitle": "栈桥棚屋交房",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"滋——「老顾呼叫。灯是亮了，家具也齐了，就是讲究差那么一口气……凑合吧，墙灰灯光以后再跟你算账。」",
			"「报酬和旧账本给你留着了。我先搬进去避风，对岸这盏灯亮起来总比黑着强。」",
		],
	},
	{
		"id": "laogu_living",
		"title": "对讲机 · 老顾",
		"subtitle": "栈桥棚屋入住",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"滋——「凑合。墙灰差半度，算了。屋里暖和着呢，夜里望过来记得看我这盏灯。」",
		],
	},
	{
		"id": "laogu_secret_note",
		"title": "对讲机 · 老顾",
		"subtitle": "墙角旧纸条",
		"requiresRelic": "",
		"hidden": true,
		"oneShot": true,
		"lines": [
			"滋——「喂，你翻我栈桥墙角干嘛？那张『去年把水平尺掉湖里、拿筷子比划着砌歪了半堵墙』的废纸早该烧了！」",
			"「……那只橘猫带的路？好家伙，少给它喂小鱼干，听见没有！」",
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
