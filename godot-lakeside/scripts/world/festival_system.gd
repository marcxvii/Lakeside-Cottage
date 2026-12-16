class_name FestivalSystem
extends Node3D

## Extensible Festival / Holiday Atmosphere & Easter Egg System.
## First supported festival: Christmas ("christmas"), designed so future holidays
## (e.g. Lunar New Year, Mid-Autumn, Halloween) can be added cleanly via FESTIVAL_DEFS.

signal santa_flyby_started()
signal santa_gift_dropped(gift_count: int)
signal gift_opened(reward: Dictionary)
signal snowman_interacted(message: String, bonus_mat: String)

const FESTIVAL_ORDER: Array[String] = ["none", "christmas"]

const FESTIVAL_DEFS: Dictionary = {
	"none": {
		"id": "none",
		"name": "平日四季",
		"shortName": "平日",
		"badge": "日常隐居",
		"desc": "纯粹的自然四季与静谧隐居时光",
		"catalogTab": "",
		"preferredWeather": "",
	},
	"christmas": {
		"id": "christmas",
		"name": "圣诞冬夜",
		"shortName": "圣诞节",
		"badge": "节日装扮",
		"desc": "屋檐彩灯、冬青花环、12 款圣诞专属造物与圣诞老人夜空送礼彩蛋",
		"catalogTab": "圣诞限定",
		"preferredWeather": "snow",
	},
}

const SANTA_MESSAGES: Array[String] = [
	"「愿这盏暖灯陪你度过每一个漫长冬夜，平安喜乐。」—— 圣诞老人",
	"「驯鹿鲁道夫说你的小屋屋顶最好认，特此留下一份冬日补给！」—— 圣诞老人",
	"「闻到了壁炉与热红酒的香气，祝你在湖畔度过最温暖的圣诞夜！」—— 圣诞老人",
	"「门前的雪人替你问好了，记得多添几盏暖灯照亮雪夜呀。」—— 圣诞老人",
	"「给热爱生活与亲手造物的旅人：愿你的每一次许愿都能成真。」—— 圣诞老人",
	"「今晚风雪很大，但你的小屋窗内透出的光像一颗小星星。」—— 圣诞老人",
	"「偷偷在雪橇袋里多塞了几份好材料，祝你装修愉快！」—— 圣诞老人",
	"「Ho Ho Ho! 下次点亮圣诞树时，我还会驾着雪橇来看你的！」—— 圣诞老人",
]

const SNOWMAN_LINES: Array[String] = [
	"你轻轻拍去小雪人礼帽上的浮雪，它看起来开心极了！",
	"小雪人的红围巾在风中轻扬，仿佛在说：今晚抬头看看夜空吧~",
	"你帮小雪人扶正了胡萝卜鼻子，顺手在雪堆旁拾到一份小材料！",
	"小雪人静静守在门前，等待着远处雪橇银铃响起的那一刻。",
]

var current_festival: String = "none"
var stocking_gift_ready: bool = false

var _cabin_decor_root: Node3D
var _eave_bulb_mats: Array[StandardMaterial3D] = []
var _eave_light: OmniLight3D
var _snowman_root: Node3D
var _snowman_world_pos: Vector3 = Vector3.ZERO
var _snowman_bonus_cooldown: float = 0.0

# Santa sleigh flyby state
var _sleigh_root: Node3D
var _sleigh_active: bool = false
var _sleigh_progress: float = 0.0
var _sleigh_start_pos: Vector3 = Vector3.ZERO
var _sleigh_end_pos: Vector3 = Vector3.ZERO
var _sleigh_dropped_gift: bool = false
var _sleigh_reindeer_nodes: Array[Node3D] = []
var _sleigh_cooldown: float = 32.0
var _sleigh_bell_timer: float = 0.0

# Dropped interactive gift boxes in the world
var _gifts_root: Node3D
var _active_gifts: Array[Dictionary] = []
var _gift_counter: int = 0

var _rng := RandomNumberGenerator.new()


static func is_valid_festival(festival_id: String) -> bool:
	return FESTIVAL_DEFS.has(festival_id)


static func get_festival_def(festival_id: String) -> Dictionary:
	return FESTIVAL_DEFS.get(festival_id, FESTIVAL_DEFS["none"])


static func get_festival_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for fid: String in FESTIVAL_ORDER:
		out.append(FESTIVAL_DEFS[fid])
	return out


func _ready() -> void:
	_rng.randomize()

	_cabin_decor_root = Node3D.new()
	_cabin_decor_root.name = "FestivalCabinDecor"
	_cabin_decor_root.visible = false
	add_child(_cabin_decor_root)

	_gifts_root = Node3D.new()
	_gifts_root.name = "FestivalGifts"
	add_child(_gifts_root)

	_build_christmas_cabin_decor()
	_build_santa_sleigh()


func set_festival(festival_id: String) -> void:
	var clean_id := festival_id if is_valid_festival(festival_id) else "none"
	current_festival = clean_id
	var is_xmas := current_festival == "christmas"
	if _cabin_decor_root:
		_cabin_decor_root.visible = is_xmas
	if not is_xmas:
		_stop_sleigh()
		clear_gifts()
		stocking_gift_ready = false
	else:
		# Reset Santa timer so players experience the magic quickly on their first Christmas night
		_sleigh_cooldown = minf(_sleigh_cooldown, 24.0)


func sync_to_cabin(cabin_pos: Vector3, cabin_visible: bool, cabin_stage: int, cabin_yaw: float = 0.0) -> void:
	if _cabin_decor_root == null:
		return
	_cabin_decor_root.global_position = cabin_pos
	_cabin_decor_root.rotation.y = cabin_yaw
	var show_decor := current_festival == "christmas" and cabin_visible and cabin_stage >= 0
	_cabin_decor_root.visible = show_decor
	_snowman_world_pos = cabin_pos + Vector3(3.15, 0.0, 4.15).rotated(Vector3.UP, cabin_yaw)


func hasten_santa_visit(seconds_left: float = 6.0) -> void:
	if current_festival != "christmas" or _sleigh_active:
		return
	_sleigh_cooldown = minf(_sleigh_cooldown, seconds_left)


func is_santa_flying() -> bool:
	return _sleigh_active


func get_snowman_world_pos() -> Vector3:
	return _snowman_world_pos


func is_snowman_available(cabin_visible: bool, cabin_stage: int) -> bool:
	return current_festival == "christmas" and cabin_visible and cabin_stage >= 0


func interact_snowman() -> void:
	var line: String = SNOWMAN_LINES[_rng.randi() % SNOWMAN_LINES.size()]
	var bonus_mat := ""
	if _snowman_bonus_cooldown <= 0.0:
		_snowman_bonus_cooldown = 45.0
		var mats: Array[String] = ["driftwood", "rough_fabric", "copper_wire", "salvaged_glass"]
		bonus_mat = mats[_rng.randi() % mats.size()]
	snowman_interacted.emit(line, bonus_mat)


func get_nearest_gift(player_pos: Vector3, max_dist: float = 2.6) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for g: Dictionary in _active_gifts:
		if bool(g.get("falling", false)):
			continue
		var node: Node3D = g.get("node", null)
		if node == null or not is_instance_valid(node):
			continue
		var d := Vector2(player_pos.x - node.global_position.x, player_pos.z - node.global_position.z).length()
		if d < best_d:
			best_d = d
			best = g
	return best


func open_gift(gift: Dictionary) -> Dictionary:
	var gid := str(gift.get("id", ""))
	var removed_idx := -1
	for i in range(_active_gifts.size()):
		if str(_active_gifts[i].get("id", "")) == gid:
			removed_idx = i
			break
	if removed_idx == -1:
		return {}

	var rec: Dictionary = _active_gifts[removed_idx]
	_active_gifts.remove_at(removed_idx)
	var node: Node3D = rec.get("node", null)
	if node and is_instance_valid(node):
		node.queue_free()

	# Build generous festive reward
	var pool: Array[String] = ["copper_wire", "salvaged_glass", "rough_fabric", "driftwood", "scrap_metal", "weathered_stone"]
	var m1: String = pool[_rng.randi() % pool.size()]
	var m2: String = pool[_rng.randi() % pool.size()]
	var rewards: Array[Dictionary] = [
		{"materialId": m1, "count": 2},
		{"materialId": m2, "count": 1},
	]
	var msg: String = SANTA_MESSAGES[_rng.randi() % SANTA_MESSAGES.size()]
	var payload := {
		"materials": rewards,
		"message": msg,
	}
	gift_opened.emit(payload)
	return payload


func clear_gifts() -> void:
	for g: Dictionary in _active_gifts:
		var node: Node3D = g.get("node", null)
		if node and is_instance_valid(node):
			node.queue_free()
	_active_gifts.clear()


func update_festival(
	dt: float,
	elapsed: float,
	night_factor: float,
	cabin_pos: Vector3,
	cabin_visible: bool,
	cabin_stage: int,
	terrain: TerrainLake,
	placed_items: Array,
	audio: AmbientAudio
) -> void:
	if current_festival != "christmas":
		return

	if _snowman_bonus_cooldown > 0.0:
		_snowman_bonus_cooldown = maxf(0.0, _snowman_bonus_cooldown - dt)

	# 1. Twinkle eave fairy lights
	if _cabin_decor_root and _cabin_decor_root.visible:
		var glow_base := lerpf(0.65, 2.25, night_factor)
		for i in range(_eave_bulb_mats.size()):
			var mat: StandardMaterial3D = _eave_bulb_mats[i]
			var wave := 0.72 + 0.28 * sin(elapsed * 2.8 + float(i) * 1.15)
			mat.emission_energy_multiplier = glow_base * wave
		if _eave_light:
			_eave_light.light_energy = lerpf(0.15, 1.35, night_factor) * (0.94 + 0.06 * sin(elapsed * 3.1))
		if _snowman_root:
			_snowman_root.rotation.z = sin(elapsed * 1.1) * 0.025

	# 2. Update falling & resting Santa gift boxes
	for g: Dictionary in _active_gifts:
		var node: Node3D = g.get("node", null)
		if node == null or not is_instance_valid(node):
			continue
		if bool(g.get("falling", false)):
			var target_y := float(g.get("targetY", 0.0))
			var fall_speed := 3.6
			node.global_position.y = maxf(target_y, node.global_position.y - fall_speed * dt)
			node.rotation.y += dt * 0.9
			var chute: Node3D = node.get_node_or_null("Parachute")
			if node.global_position.y <= target_y + 0.02:
				g["falling"] = false
				if chute:
					chute.visible = false
		else:
			# Gentle festive beacon shimmer on landed gift
			var beacon: Node3D = node.get_node_or_null("GiftBeacon")
			if beacon:
				var pulse := 0.88 + 0.16 * sin(elapsed * 3.2 + float(g.get("phase", 0.0)))
				beacon.scale = Vector3(pulse, 1.0, pulse)

	# 3. Santa's Sleigh Flyby logic (triggers at dusk/night, faster if player placed Christmas decor!)
	if _sleigh_active:
		_update_sleigh_flyby(dt, elapsed, cabin_pos, terrain, audio)
	elif cabin_visible and cabin_stage >= 0 and night_factor >= 0.42:
		var xmas_items := _count_christmas_items(placed_items)
		var speed_mult := 1.0 + minf(float(xmas_items) * 0.22, 1.1)
		_sleigh_cooldown -= dt * speed_mult
		if _sleigh_cooldown <= 0.0 and _active_gifts.size() < 4:
			_start_sleigh_flyby(cabin_pos, audio)


func _count_christmas_items(placed_items: Array) -> int:
	var cnt := 0
	for item in placed_items:
		if item is Dictionary:
			var bp: Dictionary = item.get("blueprint", {})
			if str(bp.get("festival", "")) == "christmas" or str(bp.get("id", "")).begins_with("cat_xmas_"):
				cnt += 1
	return cnt


func _start_sleigh_flyby(cabin_pos: Vector3, audio: AmbientAudio) -> void:
	_sleigh_active = true
	_sleigh_progress = 0.0
	_sleigh_dropped_gift = false
	_sleigh_bell_timer = 0.0
	var fly_h := cabin_pos.y + 16.5
	var dir_sign := 1.0 if _rng.randf() > 0.5 else -1.0
	_sleigh_start_pos = Vector3(cabin_pos.x - 52.0 * dir_sign, fly_h, cabin_pos.z - 8.0)
	_sleigh_end_pos = Vector3(cabin_pos.x + 52.0 * dir_sign, fly_h + 2.0, cabin_pos.z + 6.0)
	_sleigh_root.global_position = _sleigh_start_pos
	_sleigh_root.look_at(_sleigh_end_pos, Vector3.UP)
	_sleigh_root.visible = true
	if audio:
		audio.play_sleigh_bells()
	santa_flyby_started.emit()


func _stop_sleigh() -> void:
	_sleigh_active = false
	if _sleigh_root:
		_sleigh_root.visible = false


func _update_sleigh_flyby(dt: float, elapsed: float, cabin_pos: Vector3, terrain: TerrainLake, audio: AmbientAudio) -> void:
	var duration := 17.0
	_sleigh_progress += dt / duration

	_sleigh_bell_timer += dt
	if _sleigh_bell_timer >= 4.4 and _sleigh_progress < 0.85:
		_sleigh_bell_timer = 0.0
		if audio:
			audio.play_sleigh_bells()

	if _sleigh_progress >= 1.0:
		_stop_sleigh()
		_sleigh_cooldown = _rng.randf_range(75.0, 120.0)
		return

	var pos := _sleigh_start_pos.lerp(_sleigh_end_pos, _sleigh_progress)
	pos.y += sin(_sleigh_progress * PI) * 2.4 + sin(elapsed * 2.8) * 0.35
	_sleigh_root.global_position = pos
	var look_ahead := _sleigh_start_pos.lerp(_sleigh_end_pos, minf(1.0, _sleigh_progress + 0.03))
	look_ahead.y += sin(minf(1.0, _sleigh_progress + 0.03) * PI) * 2.4
	if look_ahead.distance_squared_to(pos) > 0.01:
		_sleigh_root.look_at(look_ahead, Vector3.UP)

	# Animate reindeer galloping gently in the sky
	for i in range(_sleigh_reindeer_nodes.size()):
		var deer: Node3D = _sleigh_reindeer_nodes[i]
		deer.position.y = sin(elapsed * 6.5 + float(i) * 0.9) * 0.14
		deer.rotation.x = sin(elapsed * 6.5 + float(i) * 0.9) * 0.08

	# Drop 1-2 festive gifts as Santa passes above the cabin!
	if not _sleigh_dropped_gift and _sleigh_progress >= 0.48:
		_sleigh_dropped_gift = true
		stocking_gift_ready = true
		var drop_count := 2 if _active_gifts.size() <= 2 else 1
		for k in range(drop_count):
			var offset_x := _rng.randf_range(-2.8, 2.8) + (1.4 if k == 1 else -1.1)
			var offset_z := _rng.randf_range(3.8, 5.8)
			var gx := cabin_pos.x + offset_x
			var gz := cabin_pos.z + offset_z
			var gy := terrain.get_height_at(gx, gz) if terrain else cabin_pos.y
			_spawn_falling_gift(Vector3(gx, pos.y - 1.2, gz), gy)
		if audio:
			audio.play_christmas_chime()
		santa_gift_dropped.emit(drop_count)


func _spawn_falling_gift(start_pos: Vector3, ground_y: float) -> void:
	_gift_counter += 1
	var gid := "santa_gift_%d" % _gift_counter

	var root := Node3D.new()
	root.name = gid
	root.global_position = start_pos
	_gifts_root.add_child(root)

	var is_red := (_gift_counter % 2) == 1
	var box_col := Color(0.84, 0.16, 0.18) if is_red else Color(0.14, 0.56, 0.30)
	var rib_col := Color(0.96, 0.80, 0.28) if is_red else Color(0.92, 0.22, 0.22)

	var box_mat := StandardMaterial3D.new()
	box_mat.albedo_color = box_col
	box_mat.roughness = 0.45

	var rib_mat := StandardMaterial3D.new()
	rib_mat.albedo_color = rib_col
	rib_mat.roughness = 0.30
	rib_mat.metallic = 0.55
	rib_mat.emission_enabled = true
	rib_mat.emission = rib_col
	rib_mat.emission_energy_multiplier = 0.45

	# Gift box body
	var body_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.44, 0.38, 0.44)
	body_mi.mesh = bm
	body_mi.material_override = box_mat
	body_mi.position = Vector3(0.0, 0.19, 0.0)
	root.add_child(body_mi)

	# Gift lid
	var lid_mi := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.48, 0.08, 0.48)
	lid_mi.mesh = lm
	lid_mi.material_override = box_mat
	lid_mi.position = Vector3(0.0, 0.40, 0.0)
	root.add_child(lid_mi)

	# Crossed ribbons
	var r1 := MeshInstance3D.new()
	var rm1 := BoxMesh.new()
	rm1.size = Vector3(0.50, 0.45, 0.08)
	r1.mesh = rm1
	r1.material_override = rib_mat
	r1.position = Vector3(0.0, 0.225, 0.0)
	root.add_child(r1)

	var r2 := MeshInstance3D.new()
	var rm2 := BoxMesh.new()
	rm2.size = Vector3(0.08, 0.45, 0.50)
	r2.mesh = rm2
	r2.material_override = rib_mat
	r2.position = Vector3(0.0, 0.225, 0.0)
	root.add_child(r2)

	# Bow knot on top
	var bow := MeshInstance3D.new()
	var bow_m := TorusMesh.new()
	bow_m.inner_radius = 0.05
	bow_m.outer_radius = 0.11
	bow.mesh = bow_m
	bow.material_override = rib_mat
	bow.position = Vector3(0.0, 0.48, 0.0)
	root.add_child(bow)

	# Warm golden glow ring on ground so player spots the gift easily
	var beacon := MeshInstance3D.new()
	beacon.name = "GiftBeacon"
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.42
	ring_m.outer_radius = 0.49
	beacon.mesh = ring_m
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.86, 0.42, 0.72)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.80, 0.30)
	bmat.emission_energy_multiplier = 1.4
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon.material_override = bmat
	beacon.position = Vector3(0.0, 0.04, 0.0)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beacon)

	var glight := OmniLight3D.new()
	glight.light_color = Color(1.0, 0.85, 0.48)
	glight.light_energy = 1.35
	glight.omni_range = 4.2
	glight.position = Vector3(0.0, 0.55, 0.0)
	root.add_child(glight)

	# Cute little parachute while falling
	var chute := Node3D.new()
	chute.name = "Parachute"
	chute.position = Vector3(0.0, 0.85, 0.0)
	var canopy := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.46
	cm.height = 0.46
	cm.is_hemisphere = true
	canopy.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.98, 0.94, 0.88)
	cmat.roughness = 0.85
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	canopy.material_override = cmat
	chute.add_child(canopy)
	root.add_child(chute)

	_active_gifts.append({
		"id": gid,
		"node": root,
		"falling": true,
		"targetY": ground_y,
		"phase": _rng.randf_range(0.0, TAU),
	})


func _build_christmas_cabin_decor() -> void:
	# 1. Eave Fairy String Lights around front & side eaves of the cabin
	var bulb_colors: Array[Color] = [
		Color(1.0, 0.24, 0.22),
		Color(1.0, 0.84, 0.30),
		Color(0.26, 0.92, 0.44),
		Color(1.0, 0.94, 0.76),
		Color(0.36, 0.78, 1.0),
	]
	_eave_bulb_mats.clear()
	for c: Color in bulb_colors:
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = c
		bmat.emission_enabled = true
		bmat.emission = c
		bmat.emission_energy_multiplier = 1.8
		bmat.roughness = 0.2
		_eave_bulb_mats.append(bmat)

	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.055
	bulb_mesh.height = 0.11
	bulb_mesh.radial_segments = 8
	bulb_mesh.rings = 6

	var idx := 0
	# Front eave (z = 2.92, x = -3.3 .. 3.3, y = 2.95)
	for i in range(13):
		var x := lerpf(-3.25, 3.25, float(i) / 12.0)
		var sag := sin(float(i) / 12.0 * PI) * 0.12
		var mi := MeshInstance3D.new()
		mi.mesh = bulb_mesh
		mi.material_override = _eave_bulb_mats[idx % _eave_bulb_mats.size()]
		mi.position = Vector3(x, 2.92 - sag, 2.92)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cabin_decor_root.add_child(mi)
		idx += 1

	# Back/waterfront eave (z = -2.92)
	for i in range(11):
		var x := lerpf(-3.15, 3.15, float(i) / 10.0)
		var mi := MeshInstance3D.new()
		mi.mesh = bulb_mesh
		mi.material_override = _eave_bulb_mats[idx % _eave_bulb_mats.size()]
		mi.position = Vector3(x, 2.92, -2.92)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cabin_decor_root.add_child(mi)
		idx += 1

	# Soft festive glow on the porch
	_eave_light = OmniLight3D.new()
	_eave_light.light_color = Color(1.0, 0.78, 0.50)
	_eave_light.light_energy = 1.0
	_eave_light.omni_range = 9.0
	_eave_light.position = Vector3(0.0, 2.85, 3.25)
	_cabin_decor_root.add_child(_eave_light)

	# 2. Doorway Holly Wreath above the front door (z = 2.74, y = 2.66)
	var wreath_root := Node3D.new()
	wreath_root.position = Vector3(0.0, 2.68, 2.74)
	_cabin_decor_root.add_child(wreath_root)

	var pine_mat := StandardMaterial3D.new()
	pine_mat.albedo_color = Color(0.12, 0.42, 0.20)
	pine_mat.roughness = 0.85

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.86, 0.14, 0.16)
	red_mat.roughness = 0.42

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.96, 0.78, 0.28)
	gold_mat.metallic = 0.75
	gold_mat.roughness = 0.28
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(0.95, 0.72, 0.20)
	gold_mat.emission_energy_multiplier = 0.55

	var w_ring := MeshInstance3D.new()
	var w_torus := TorusMesh.new()
	w_torus.inner_radius = 0.22
	w_torus.outer_radius = 0.34
	w_ring.mesh = w_torus
	w_ring.rotation.x = PI * 0.5
	w_ring.material_override = pine_mat
	wreath_root.add_child(w_ring)

	# Red ribbon bow at bottom of wreath
	var bow_l := MeshInstance3D.new()
	var blm := BoxMesh.new()
	blm.size = Vector3(0.16, 0.08, 0.05)
	bow_l.mesh = blm
	bow_l.material_override = red_mat
	bow_l.position = Vector3(-0.08, -0.28, 0.05)
	bow_l.rotation.z = 0.35
	wreath_root.add_child(bow_l)

	var bow_r := MeshInstance3D.new()
	bow_r.mesh = blm
	bow_r.material_override = red_mat
	bow_r.position = Vector3(0.08, -0.28, 0.05)
	bow_r.rotation.z = -0.35
	wreath_root.add_child(bow_r)

	# Berries & gold bells around wreath
	for k in range(6):
		var a := float(k) / 6.0 * TAU
		var berry := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.035
		sm.height = 0.07
		berry.mesh = sm
		berry.material_override = red_mat if k % 2 == 0 else gold_mat
		berry.position = Vector3(cos(a) * 0.28, sin(a) * 0.28, 0.06)
		wreath_root.add_child(berry)

	# 3. Friendly Yard Snowman standing beside the front yard
	_snowman_root = Node3D.new()
	_snowman_root.name = "YardSnowman"
	_snowman_root.position = Vector3(3.15, 0.0, 4.15)
	_snowman_root.rotation.y = -0.45
	_cabin_decor_root.add_child(_snowman_root)

	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.95, 0.97, 1.0)
	snow_mat.roughness = 0.82

	var coal_mat := StandardMaterial3D.new()
	coal_mat.albedo_color = Color(0.12, 0.12, 0.14)
	coal_mat.roughness = 0.88

	var carrot_mat := StandardMaterial3D.new()
	carrot_mat.albedo_color = Color(0.96, 0.48, 0.12)
	carrot_mat.roughness = 0.65

	# Lower snowball
	var s_bot := MeshInstance3D.new()
	var sb_m := SphereMesh.new()
	sb_m.radius = 0.42
	sb_m.height = 0.84
	s_bot.mesh = sb_m
	s_bot.material_override = snow_mat
	s_bot.position = Vector3(0.0, 0.38, 0.0)
	_snowman_root.add_child(s_bot)

	# Mid snowball
	var s_mid := MeshInstance3D.new()
	var sm_m := SphereMesh.new()
	sm_m.radius = 0.30
	sm_m.height = 0.60
	s_mid.mesh = sm_m
	s_mid.material_override = snow_mat
	s_mid.position = Vector3(0.0, 0.94, 0.0)
	_snowman_root.add_child(s_mid)

	# Head snowball
	var s_head := MeshInstance3D.new()
	var sh_m := SphereMesh.new()
	sh_m.radius = 0.21
	sh_m.height = 0.42
	s_head.mesh = sh_m
	s_head.material_override = snow_mat
	s_head.position = Vector3(0.0, 1.38, 0.0)
	_snowman_root.add_child(s_head)

	# Red scarf
	var scarf := MeshInstance3D.new()
	var sc_m := TorusMesh.new()
	sc_m.inner_radius = 0.15
	sc_m.outer_radius = 0.23
	scarf.mesh = sc_m
	scarf.material_override = red_mat
	scarf.position = Vector3(0.0, 1.19, 0.0)
	_snowman_root.add_child(scarf)

	var scarf_tail := MeshInstance3D.new()
	var st_m := BoxMesh.new()
	st_m.size = Vector3(0.09, 0.28, 0.05)
	scarf_tail.mesh = st_m
	scarf_tail.material_override = red_mat
	scarf_tail.position = Vector3(0.14, 1.05, 0.18)
	scarf_tail.rotation.z = -0.18
	_snowman_root.add_child(scarf_tail)

	# Carrot nose
	var nose := MeshInstance3D.new()
	var n_m := CylinderMesh.new()
	n_m.top_radius = 0.0
	n_m.bottom_radius = 0.032
	n_m.height = 0.18
	nose.mesh = n_m
	nose.material_override = carrot_mat
	nose.position = Vector3(0.0, 1.38, 0.26)
	nose.rotation.x = PI * 0.5
	_snowman_root.add_child(nose)

	# Eyes & buttons
	var dot_m := SphereMesh.new()
	dot_m.radius = 0.025
	dot_m.height = 0.05
	for eye_x: float in [-0.075, 0.075]:
		var eye := MeshInstance3D.new()
		eye.mesh = dot_m
		eye.material_override = coal_mat
		eye.position = Vector3(eye_x, 1.44, 0.19)
		_snowman_root.add_child(eye)
	for btn_y: float in [0.85, 0.96, 1.07]:
		var btn := MeshInstance3D.new()
		btn.mesh = dot_m
		btn.material_override = coal_mat
		btn.position = Vector3(0.0, btn_y, 0.29)
		_snowman_root.add_child(btn)

	# Top hat
	var brim := MeshInstance3D.new()
	var br_m := CylinderMesh.new()
	br_m.top_radius = 0.26
	br_m.bottom_radius = 0.26
	br_m.height = 0.04
	brim.mesh = br_m
	brim.material_override = coal_mat
	brim.position = Vector3(0.0, 1.56, 0.0)
	_snowman_root.add_child(brim)

	var hat_top := MeshInstance3D.new()
	var ht_m := CylinderMesh.new()
	ht_m.top_radius = 0.17
	ht_m.bottom_radius = 0.16
	ht_m.height = 0.26
	hat_top.mesh = ht_m
	hat_top.material_override = coal_mat
	hat_top.position = Vector3(0.0, 1.70, 0.0)
	_snowman_root.add_child(hat_top)

	var hat_band := MeshInstance3D.new()
	var hb_m := CylinderMesh.new()
	hb_m.top_radius = 0.168
	hb_m.bottom_radius = 0.168
	hb_m.height = 0.05
	hat_band.mesh = hb_m
	hat_band.material_override = red_mat
	hat_band.position = Vector3(0.0, 1.60, 0.0)
	_snowman_root.add_child(hat_band)


func _build_santa_sleigh() -> void:
	_sleigh_root = Node3D.new()
	_sleigh_root.name = "SantaSleigh"
	_sleigh_root.visible = false
	add_child(_sleigh_root)

	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.88, 0.14, 0.16)
	red_mat.emission_enabled = true
	red_mat.emission = Color(0.55, 0.08, 0.08)
	red_mat.emission_energy_multiplier = 0.7

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.82, 0.30)
	gold_mat.metallic = 0.75
	gold_mat.roughness = 0.25
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.78, 0.22)
	gold_mat.emission_energy_multiplier = 1.2

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.98, 0.98, 1.0)
	white_mat.emission_enabled = true
	white_mat.emission = Color(0.85, 0.88, 0.95)
	white_mat.emission_energy_multiplier = 0.45

	var deer_mat := StandardMaterial3D.new()
	deer_mat.albedo_color = Color(0.58, 0.38, 0.22)
	deer_mat.emission_enabled = true
	deer_mat.emission = Color(0.32, 0.20, 0.10)
	deer_mat.emission_energy_multiplier = 0.55

	var rudolph_nose_mat := StandardMaterial3D.new()
	rudolph_nose_mat.albedo_color = Color(1.0, 0.18, 0.16)
	rudolph_nose_mat.emission_enabled = true
	rudolph_nose_mat.emission = Color(1.0, 0.16, 0.14)
	rudolph_nose_mat.emission_energy_multiplier = 3.2

	# Sleigh body (facing -Z because look_at points -Z forward)
	var hull := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.5, 0.85, 2.4)
	hull.mesh = hm
	hull.material_override = red_mat
	hull.position = Vector3(0.0, 0.45, 0.0)
	_sleigh_root.add_child(hull)

	# Gold runners
	for rx: float in [-0.72, 0.72]:
		var runner := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.10, 0.10, 3.0)
		runner.mesh = rm
		runner.material_override = gold_mat
		runner.position = Vector3(rx, 0.0, -0.15)
		_sleigh_root.add_child(runner)

	# Santa silhouette (red coat, white beard, red hat with pom-pom)
	var santa_body := MeshInstance3D.new()
	var sbm := CylinderMesh.new()
	sbm.top_radius = 0.28
	sbm.bottom_radius = 0.42
	sbm.height = 0.9
	santa_body.mesh = sbm
	santa_body.material_override = red_mat
	santa_body.position = Vector3(0.0, 1.15, -0.1)
	_sleigh_root.add_child(santa_body)

	var santa_head := MeshInstance3D.new()
	var shm := SphereMesh.new()
	shm.radius = 0.25
	shm.height = 0.5
	santa_head.mesh = shm
	santa_head.material_override = white_mat
	santa_head.position = Vector3(0.0, 1.72, -0.1)
	_sleigh_root.add_child(santa_head)

	var santa_hat := MeshInstance3D.new()
	var hatm := CylinderMesh.new()
	hatm.top_radius = 0.0
	hatm.bottom_radius = 0.24
	hatm.height = 0.42
	santa_hat.mesh = hatm
	santa_hat.material_override = red_mat
	santa_hat.position = Vector3(0.0, 2.04, -0.04)
	santa_hat.rotation.x = 0.22
	_sleigh_root.add_child(santa_hat)

	# Big gift sack behind Santa
	var sack := MeshInstance3D.new()
	var sack_m := SphereMesh.new()
	sack_m.radius = 0.62
	sack_m.height = 1.15
	sack.mesh = sack_m
	sack.material_override = gold_mat
	sack.position = Vector3(0.0, 1.05, 0.72)
	_sleigh_root.add_child(sack)

	# 3 Glowing Reindeer pulling the sleigh ahead (-Z)
	_sleigh_reindeer_nodes.clear()
	var deer_offsets: Array[Vector3] = [
		Vector3(-0.65, 0.15, -3.4),
		Vector3(0.65, 0.15, -3.4),
		Vector3(0.0, 0.25, -5.6), # Rudolph leading the pack!
	]
	for i in range(deer_offsets.size()):
		var dnode := Node3D.new()
		dnode.position = deer_offsets[i]
		_sleigh_root.add_child(dnode)
		_sleigh_reindeer_nodes.append(dnode)

		var dbody := MeshInstance3D.new()
		var dbm := BoxMesh.new()
		dbm.size = Vector3(0.46, 0.48, 1.05)
		dbody.mesh = dbm
		dbody.material_override = deer_mat
		dnode.add_child(dbody)

		var dhead := MeshInstance3D.new()
		var dhm := BoxMesh.new()
		dhm.size = Vector3(0.32, 0.34, 0.45)
		dhead.mesh = dhm
		dhead.material_override = deer_mat
		dhead.position = Vector3(0.0, 0.38, -0.52)
		dnode.add_child(dhead)

		# Glowing gold antlers
		for ax: float in [-0.14, 0.14]:
			var ant := MeshInstance3D.new()
			var am := BoxMesh.new()
			am.size = Vector3(0.05, 0.36, 0.05)
			ant.mesh = am
			ant.material_override = gold_mat
			ant.position = Vector3(ax, 0.68, -0.45)
			ant.rotation.z = -ax * 2.2
			dnode.add_child(ant)

		if i == 2:
			var rnose := MeshInstance3D.new()
			var rnm := SphereMesh.new()
			rnm.radius = 0.09
			rnm.height = 0.18
			rnose.mesh = rnm
			rnose.material_override = rudolph_nose_mat
			rnose.position = Vector3(0.0, 0.38, -0.78)
			dnode.add_child(rnose)

	# Starlight glow trailing the sleigh so it's unmistakable in the night sky
	var sleigh_light := OmniLight3D.new()
	sleigh_light.light_color = Color(1.0, 0.84, 0.44)
	sleigh_light.light_energy = 4.2
	sleigh_light.omni_range = 24.0
	sleigh_light.position = Vector3(0.0, 1.2, -1.5)
	_sleigh_root.add_child(sleigh_light)
