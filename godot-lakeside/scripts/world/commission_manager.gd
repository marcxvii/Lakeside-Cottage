extends Node3D

signal progress_changed
signal shed_powered_on
signal commission_delivered(result: Dictionary)

const ID := "comm_01_laogu"
const PropsCarryScript := preload("res://scripts/world/props_carry.gd")
const CleaningScript := preload("res://scripts/world/cleaning_decal.gd")
const RepairScript := preload("res://scripts/world/repair_spot.gd")
const PaintScript := preload("res://scripts/world/paint_strip.gd")
const SLOT := Vector3(6, 0.74, -48.6)
const PICKUP := Vector3(6.85, 0, -3.6)
const POWER_BOX := Vector3(4.75, 1.45, -49.38)
const SUPPLY_BOX := Vector3(4.15, 0.34, -45.45)
const LAOGU_POS := Vector3(5.95, 0.0, -47.55)
const GuModel := preload("res://scripts/world/laogu.gd")
# 需求槽位按品类+属性验收（见 slot_for_catalog_entry），非指定型号。
# 槽位 id 沿用旧清单键名，仅为兼容旧存档 placed 键与既有调用方（instanceId 等）；
# default_catalog_id 仅是供货箱默认发放的推荐款，不参与验收判定。
const REQUIRED_SLOT_ORDER: Array[String] = ["warm_lamp_01", "bed_simple", "chair_wood"]
const SLOT_DEFS := {
	"warm_lamp_01": {"label": "暖光灯具", "default_catalog_id": "cat_floor_lamp", "default_light_tag": "warm_yellow"},
	"bed_simple": {"label": "能躺的床", "default_catalog_id": "cat_pine_bed", "default_light_tag": ""},
	"chair_wood": {"label": "能坐的椅子", "default_catalog_id": "cat_rocking_chair", "default_light_tag": ""},
}
# 旧键别名：旧存档与旧调用传入的键经归一化映射到槽位（现槽位 id 与旧键同名，故为恒等映射，
# 保留此表是为了让归一化入口显式表达兼容意图，并便于以后改槽位 id 时只改此表）。
const LEGACY_SLOT_ALIASES := {
	"warm_lamp_01": "warm_lamp_01",
	"bed_simple": "bed_simple",
	"chair_wood": "chair_wood",
}
var order: Dictionary
var state: Dictionary
var battery := Node3D.new()
var hands := Node3D.new()
var sheet := Label.new()
var board: Vector3
var board_locked := false
var player: PlayerController
var terrain: TerrainLake
var wood := StandardMaterial3D.new()
var shed_props: PropsCarry
var shed_cleaning: CleaningDecal
var shed_repairs: RepairScript
var shed_paint: PaintScript
var shed_furniture_group: Node3D
var shed_supply_node: Node3D
var shed_inhabited_group: Node3D
var _laogu_root: Node3D
var _laogu_lantern_light: OmniLight3D
var _laogu_eave_light: OmniLight3D
var _laogu_window_mats: Array[StandardMaterial3D] = []
var _laogu_anim_t: float = 0.0
var hud_ref
var shed_board := Vector3(7.25, 2.05, -49.38)
var shed_lamp_light: OmniLight3D
var shed_bulb_mat := StandardMaterial3D.new()
var shed_indicator_mat := StandardMaterial3D.new()
var shed_lever: Node3D
var shed_before: Image
var photo_busy := false
var folder := "user://screenshots"
var last_pair := ""
var _lifestyle := false
var _before_generation := 0

const BEFORE_IMAGE_NAME := "laogu_shed_before.png"


func before_image_path() -> String:
	return ProjectSettings.globalize_path(folder).path_join(BEFORE_IMAGE_NAME)


func delete_persisted_before() -> void:
	_before_generation += 1
	var path := before_image_path()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _load_persisted_before() -> bool:
	var path := before_image_path()
	if not FileAccess.file_exists(path):
		return false
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return false
	shed_before = img
	return true
var _task_done := {}
# 图鉴为静态数据，catalogId 到槽位的解析结果可安全缓存（空串表示已知无槽）。
const PIER_ID := "comm_02_pier"
const PIER_PAY := 650
var pier_repairs := RepairScript.new()
var pier_lights: Array[Node3D] = []
var pier_enabled := false
var pier_sign: Label3D
var _pier_board_group: Node3D
var _shed_ambient_light: OmniLight3D

var _slot_cache: Dictionary = {}


func setup(actor: PlayerController, land: TerrainLake, hud: CanvasLayer) -> void:
	player = actor
	terrain = land
	hud_ref = hud
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/commission_data.json"))
	for entry: Dictionary in data.commissions:
		if entry.id == ID:
			order = entry
	wood.albedo_texture = preload("res://assets/textures/wood_planks/albedo.jpg")
	wood.normal_enabled = true
	wood.normal_texture = preload("res://assets/textures/wood_planks/nor_gl.jpg")
	wood.uv1_triplanar = true
	wood.uv1_world_triplanar = true
	wood.albedo_color = Color("968978")
	_build_pier()
	_build_pier_lights()
	_build_battery()
	_build_shed_systems()
	hud.add_child(sheet)
	sheet.position = Vector2(24, 150)
	sheet.add_theme_font_size_override("font_size", 15)
	sheet.add_theme_color_override("font_color", Color("ffedc8"))
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("142626f5")
	paper.set_content_margin_all(12)
	paper.border_width_left = 4
	paper.border_color = Color("d69948")
	sheet.add_theme_stylebox_override("normal", paper)
	sheet.hide()


func _build_shed_systems() -> void:
	shed_props = PropsCarryScript.new()
	shed_props.position = Vector3(6, -Cabin.FLOOR_Y, -47)
	add_child(shed_props)
	shed_props.build_for_shed()
	shed_props.trash_binned_indexed.connect(_on_shed_trash_binned)
	shed_cleaning = CleaningScript.new()
	shed_cleaning.position = Vector3(6, 0, -47)
	add_child(shed_cleaning)
	shed_cleaning.build_for_shed()
	shed_cleaning.spot_cleaned_at.connect(_on_shed_grime_cleaned)
	shed_cleaning.chain_started.connect(func(_remaining: int) -> void:
		if hud_ref != null:
			hud_ref.show_toast("棚屋已清理干净"))
	shed_repairs = RepairScript.new()
	shed_repairs.position = Vector3(6, 0, -47)
	add_child(shed_repairs)
	shed_repairs.build_for_shed()
	shed_paint = PaintScript.new()
	shed_paint.position = Vector3(6, 0, -47)
	var paint_base := StandardMaterial3D.new()
	paint_base.normal_enabled = true
	paint_base.normal_texture = wood.normal_texture
	paint_base.uv1_triplanar = true
	paint_base.uv1_world_triplanar = true
	shed_paint.wall_mat = paint_base
	add_child(shed_paint)
	shed_paint.build_for_shed()
	shed_paint.strip_finished.connect(_on_shed_paint_strip)
	shed_furniture_group = Node3D.new()
	shed_furniture_group.name = "ShedPlacedFurniture"
	add_child(shed_furniture_group)
	_apply_shed_state()
	_task_done = _compute_task_done()
	_refresh_sheet()


func _default_shed() -> Dictionary:
	return {
		"trash": [],
		"grime": [],
		"repairs": {},
		"paint": [],
		"wall_color": "",
		"power_on": false,
		"lamp_tone": "warm_yellow",
		"placed": {},
	}


func _shed() -> Dictionary:
	if not accepted():
		return _default_shed()
	if not state.get(ID) is Dictionary:
		state[ID] = {"phase": "installed" if delivered() else "waiting", "shed": _default_shed()}
	var entry: Dictionary = state[ID]
	if not entry.get("shed") is Dictionary:
		entry["shed"] = _default_shed()
	var s: Dictionary = entry.shed
	if not s.get("trash") is Array:
		s["trash"] = []
	if not s.get("grime") is Array:
		s["grime"] = []
	if not s.get("paint") is Array:
		s["paint"] = []
	if not s.get("repairs") is Dictionary:
		s["repairs"] = {}
	if not s.get("wall_color") is String:
		s["wall_color"] = ""
	if not s.get("power_on") is bool:
		s["power_on"] = false
	if not s.get("lamp_tone") is String or str(s.get("lamp_tone", "")).is_empty():
		s["lamp_tone"] = "warm_yellow"
	if not s.get("placed") is Dictionary:
		s["placed"] = {}
	return s


func _apply_shed_state() -> void:
	if shed_props == null or shed_cleaning == null or shed_repairs == null or shed_paint == null:
		return
	var s := _shed()
	shed_props.apply_saved_binned(s.get("trash", []))
	shed_cleaning.apply_saved_cleaned(s.get("grime", []))
	shed_repairs.apply_saved_steps(s.get("repairs", {}))
	shed_paint.apply_saved_colors(s.get("paint", []))
	rebuild_shed_furniture()
	_apply_power_visuals()
	_apply_inhabited_visuals()


func _compute_task_done() -> Dictionary:
	var done := {
		"clear_all": false,
		"clean_floor": false,
		"seal_all": false,
		"paint_wall": false,
		"install_battery": phase() == "installed",
		"power_on": false,
		"place_required": false,
	}
	if accepted() and shed_props != null and shed_cleaning != null and shed_repairs != null and shed_paint != null:
		done.clear_all = shed_props.get_remaining_count() == 0
		done.clean_floor = shed_cleaning.get_ratio() >= CleaningDecal.CHAIN_RATIO
		done.seal_all = shed_repairs.all_done()
		done.paint_wall = shed_paint.all_painted()
		done.power_on = bool(_shed().get("power_on", false))
		done.place_required = missing_required_items().is_empty()
	return done


func task_done(task_id: String) -> bool:
	return bool(_compute_task_done().get(task_id, false))


func shed_snapshot() -> Dictionary:
	var s := _shed()
	return {
		"trash": shed_props.get_binned_indices() if shed_props != null else [],
		"grime": shed_cleaning.get_cleaned_indices() if shed_cleaning != null else [],
		"repairs": shed_repairs.get_steps() if shed_repairs != null else {},
		"paint": shed_paint.get_saved_colors() if shed_paint != null else [],
		"wall_color": str(s.get("wall_color", "")),
		"power_on": bool(s.get("power_on", false)),
		"lamp_tone": str(s.get("lamp_tone", "warm_yellow")),
		"placed": (s.get("placed", {}) as Dictionary).duplicate(true),
	}


func record_repair(spot_id: String, step: int) -> void:
	if not active():
		return
	var s := _shed()
	var m: Dictionary = s.get("repairs", {})
	m[spot_id] = step
	s["repairs"] = m
	_check_task_toasts()
	progress_changed.emit()


func _check_task_toasts() -> void:
	var done := _compute_task_done()
	# clean_floor completion is announced by the chain_started toast instead.
	var labels := {
		"clear_all": "垃圾已清空",
		"seal_all": "漏风的地方都堵上了",
		"paint_wall": "墙已刷完",
		"power_on": "棚屋已通电",
		"place_required": "家具已摆齐，去后墙看工单",
	}
	for task_id: String in labels.keys():
		if bool(done.get(task_id, false)) and not bool(_task_done.get(task_id, false)) and hud_ref != null:
			hud_ref.show_toast(labels[task_id])
	_task_done = done
	_refresh_sheet()


func _on_shed_trash_binned(index: int, _material_id: String) -> void:
	if not active():
		return
	var s := _shed()
	var arr: Array = s.get("trash", [])
	if index not in arr:
		arr.append(index)
	s["trash"] = arr
	_check_task_toasts()
	progress_changed.emit()


func _on_shed_grime_cleaned(index: int) -> void:
	if not active():
		return
	var s := _shed()
	var arr: Array = s.get("grime", [])
	if index not in arr:
		arr.append(index)
	s["grime"] = arr
	_check_task_toasts()
	progress_changed.emit()


func _on_shed_paint_strip(index: int, color: String) -> void:
	if not active():
		return
	var s := _shed()
	var arr: Array = s.get("paint", [])
	while arr.size() <= index:
		arr.append("")
	arr[index] = color
	s["paint"] = arr
	# wall_color is the single color only while every painted strip agrees;
	# a mixed repaint clears it so quirk settlement never reads a stale shade.
	var only_color := ""
	var mixed := false
	for c: String in shed_paint.get_saved_colors():
		if c == "":
			continue
		if only_color == "":
			only_color = c
		elif only_color != c:
			mixed = true
	s["wall_color"] = "" if mixed else only_color
	_check_task_toasts()
	progress_changed.emit()


func bind(progress: Dictionary) -> void:
	state = progress
	var job: Variant = state.get(PIER_ID)
	var steps: Variant = job.get("steps") if job is Dictionary else null
	pier_repairs.apply_saved_steps(steps if steps is Dictionary else {})
	_sync_pier_lights()
	if accepted():
		var item: Variant = state.get(ID)
		var shed_data: Variant = item.get("shed") if item is Dictionary else null
		if delivered():
			if not item is Dictionary:
				state[ID] = {"phase": "installed", "delivered": true}
				if shed_data is Dictionary:
					state[ID].shed = shed_data
			else:
				state[ID]["delivered"] = true
				state[ID]["phase"] = "installed"
		elif not item is Dictionary or item.get("phase") not in ["waiting", "held", "installed", "dropped"]:
			state[ID] = {"phase": "waiting"}
			if shed_data is Dictionary:
				state[ID].shed = shed_data
		elif item.phase == "dropped" and (not item.get("position") is Array or item.position.size() != 3):
			state[ID] = {"phase": "waiting"}
			if shed_data is Dictionary:
				state[ID].shed = shed_data
	_apply_shed_state()
	_task_done = _compute_task_done()
	_refresh_sheet()


func delivered() -> bool:
	var completed: Variant = state.get("completed", [])
	if completed is Array and (completed as Array).has(ID):
		return true
	var item: Variant = state.get(ID)
	return item is Dictionary and bool((item as Dictionary).get("delivered", false))


func inhabited() -> bool:
	return visible and delivered() and shed_inhabited_group != null and shed_inhabited_group.visible


func delivered_day() -> int:
	if not delivered():
		return -1
	var item: Variant = state.get(ID)
	if item is Dictionary and (item as Dictionary).has("delivered_day"):
		return int((item as Dictionary).get("delivered_day", 0))
	var results: Variant = state.get("results", {})
	if results is Dictionary and (results as Dictionary).get(ID) is Dictionary:
		return int(((results as Dictionary)[ID] as Dictionary).get("delivered_day", 0))
	return 0


func active() -> bool:
	return state.get("active", "") == ID and not delivered()


func accepted() -> bool:
	return active() or delivered()


func phase() -> String:
	if not accepted():
		return ""
	var item: Variant = state.get(ID)
	if item is Dictionary:
		return str((item as Dictionary).get("phase", "installed" if delivered() else "waiting"))
	return "installed" if delivered() else ""


func carrying() -> bool:
	return visible and active() and phase() == "held"


func pier_done() -> bool:
	var completed: Variant = state.get("completed")
	return completed is Array and completed.has(PIER_ID)


func pier_active() -> bool:
	return pier_enabled and state.get("active") == PIER_ID and not pier_done()


func _build_pier_lights() -> void:
	add_child(pier_repairs)
	for i in 3:
		var side := 1 if i == 1 else -1
		var post := Vector3(6 + side * 1.23, 0.8, -12 - 12 * i)
		pier_repairs._build("pier_%d" % i, ["桥头灯座", "桥中灯座", "棚屋前灯座"][i],
				post + Vector3(-side * 0.1, -0.25, 0), -side * PI / 2)
		var lamp := Node3D.new()
		add_child(lamp)
		lamp.position = post
		pier_lights.append(lamp)
		var bronze := Color("574333")
		_box(lamp, Vector3.UP * 0.025, Vector3(0.25, 0.05, 0.25), bronze)
		_box(lamp, Vector3.UP * 0.35, Vector3(0.29, 0.055, 0.29), bronze)
		_box(lamp, Vector3.UP * 0.39, Vector3(0.18, 0.035, 0.18), bronze)
		var glass := _box(lamp, Vector3.UP * 0.185, Vector3(0.18, 0.28, 0.18), Color("ffdf98"))
		var mat := glass.material_override as StandardMaterial3D
		mat.emission_enabled = true
		mat.emission = Color("ffbe65")
		mat.emission_energy_multiplier = 3.0
		for x in [-0.095, 0.095]:
			for z in [-0.095, 0.095]:
				_box(lamp, Vector3(x, 0.19, z), Vector3(0.018, 0.29, 0.018), bronze)
		var light := OmniLight3D.new()
		lamp.add_child(light)
		light.position.y = 0.2
		light.light_color = Color("ffbd78")
		light.omni_range = 5.5
		light.light_energy = 2.6
	_sync_pier_lights()


func _sync_pier_lights() -> void:
	pier_repairs.visible = pier_active() or (pier_enabled and pier_done())
	for i in pier_lights.size():
		var spot := pier_repairs.spots[i]
		pier_lights[i].visible = pier_repairs.visible and spot.step == spot.fixed.size()
	pier_sign.text = "老顾来信\n栈桥灯座" if pier_enabled and not pier_done() else "老顾来信\n栈桥棚屋"


func record_pier_repair() -> void:
	state[PIER_ID] = {"steps": pier_repairs.get_steps()}
	_sync_pier_lights()
	_refresh_sheet()


func settle_pier(day: int) -> int:
	if not pier_active() or not pier_repairs.all_done() or not _aim(shed_board, 3.2):
		return 0
	var completed: Array = state.completed if state.get("completed") is Array else []
	var results: Dictionary = state.results if state.get("results") is Dictionary else {}
	completed.append(PIER_ID)
	state.completed = completed
	state.active = ""
	results[PIER_ID] = {"delivered": true, "delivered_day": day, "money_earned": PIER_PAY, "reward_granted": true}
	state.results = results
	_sync_pier_lights()
	_refresh_sheet()
	return PIER_PAY


func _refresh_sheet() -> void:
	if pier_enabled and not pier_done():
		var tasks := PackedStringArray(["修好栈桥上的灯", "", "夜里看不清桥面，帮我把三盏灯装回去。", "把松动的木板钉牢就行。", ""])
		for spot in pier_repairs.spots:
			tasks.append(("✓  " if spot.step == spot.fixed.size() else "□  ") + spot.label)
		tasks.append("\n到棚屋后墙交单，领取 ¥%d" % PIER_PAY)
		sheet.text = "\n".join(tasks)
		sheet.reset_size()
		return
	var done := _compute_task_done()
	var done_count := 0
	for task_id: String in ["clear_all", "clean_floor", "seal_all", "paint_wall", "install_battery", "power_on", "place_required"]:
		if bool(done.get(task_id, false)):
			done_count += 1
	var header := "已交房" if delivered() else ("按 %s 交房" % Keybindings.label("interact") if done_count >= 7 else "已完成 %d/7 项" % done_count)
	var lines := PackedStringArray(["老顾的委托：" + str(order.title), "", "翻新进度    " + header])
	for task: Dictionary in order.required_tasks:
		var tid := str(task.id)
		var label := str(task.label)
		if tid == "place_required":
			var placed_parts := PackedStringArray()
			for slot_id: String in REQUIRED_SLOT_ORDER:
				var display_label := slot_label(slot_id)
				var placed_rec := placed_record_for_slot(slot_id)
				if not placed_rec.is_empty():
					var actual_entry := CraftCatalog.get_by_id(str(placed_rec.get("catalogId", "")))
					if not actual_entry.is_empty() and not str(actual_entry.get("name", "")).is_empty():
						display_label = str(actual_entry.get("name", ""))
				placed_parts.append(("✓" if not placed_rec.is_empty() else "□") + display_label)
			label += "（" + "、".join(placed_parts) + "）"
		lines.append(("✓  " if bool(done.get(tid, false)) else "□  ") + label)
	var wall_color := _recompute_wall_color()
	if wall_color != "" and shed_paint != null and shed_paint.COLORS.has(wall_color):
		lines.append("墙色：" + str(shed_paint.COLORS[wall_color][0]))
	lines.append("\n老顾的额外要求")
	var quirks := evaluate_quirks()
	var met_ids: Array = quirks.get("met", [])
	for bonus: Dictionary in order.quirk_bonus:
		var qid := str(bonus.id)
		var mark := "✓  " if qid in met_ids else "□  "
		lines.append(mark + str(bonus.label))
	if not _lifestyle:
		lines.append("\n预付灯油 ×%d   粗布 ×%d" % [order.prepaid_materials.fuel, order.prepaid_materials.cloth])
	sheet.text = "\n".join(lines)


func on_pier(x: float, z: float) -> bool:
	return visible and z >= -49.75 and z <= -3.0 and absf(x - 6) <= (2.65 if z <= -44.3 else 1.12)


func on_shed_platform(x: float, z: float) -> bool:
	return visible and x >= 3.0 and x <= 9.0 and z >= -50.0 and z <= -44.0


func inside_shed(pos: Vector3) -> bool:
	return visible and pos.x >= 3.7 and pos.x <= 8.3 and pos.z >= -49.3 and pos.z <= -44.6 and pos.y >= -0.25 and pos.y <= 2.6


## 把旧键或槽位 id 归一化为槽位 id；无法识别时返回空串。
func normalize_slot_id(key: String) -> String:
	if SLOT_DEFS.has(key):
		return key
	return str(LEGACY_SLOT_ALIASES.get(key, ""))


## 槽位或旧键对应的品类名；无法识别时返回通用名，避免调用方拼出空标签。
func slot_label(key_or_slot: String) -> String:
	var slot_id := normalize_slot_id(key_or_slot)
	if slot_id.is_empty():
		return "家具"
	return str((SLOT_DEFS[slot_id] as Dictionary).get("label", "家具"))


func _tags_include(entry: Dictionary, needle: String) -> bool:
	var tags_v: Variant = entry.get("tags", [])
	if not tags_v is Array:
		return false
	var tags: Array = tags_v
	for tag_v: Variant in tags:
		if str(tag_v).contains(needle):
			return true
	return false


func _is_warm_light_entry(entry: Dictionary) -> bool:
	# 只认功能 category（商店页签 catalogCategory 会把庭院灯/现代灯归到别的页签）。
	if str(entry.get("category", "")) != "lighting":
		return false
	var light_v: Variant = entry.get("lightSource", {})
	if not light_v is Dictionary:
		return false
	var light: Dictionary = light_v
	if not bool(light.get("enabled", false)):
		return false
	var color_text := str(light.get("color", ""))
	if color_text.is_empty() or not Color.html_is_valid(color_text):
		return false
	var light_color := Color.html(color_text)
	# 暖色判定：红通道不低于绿通道、且高于蓝通道（冷白/蓝光的蓝通道占优，不通过）。
	return light_color.r >= light_color.g and light_color.r > light_color.b


## 按图鉴条目判定槽位：能躺下 → 能坐的座椅 → 暖光灯具。正常数据无重叠；若重叠按此优先级只填一个槽。
## 判定用功能字段（category / sittable / tags），不用商店页签 catalogCategory 单独决定去留。
func slot_for_catalog_entry(entry: Dictionary) -> String:
	if entry.is_empty():
		return ""
	# 决策：老顾要灯具，壁炉不占灯槽（id 含 fireplace 的条目一律无槽）。
	if CraftCatalog.catalog_id(entry).contains("fireplace") or str(entry.get("id", "")).contains("fireplace"):
		return ""
	var func_category := str(entry.get("category", ""))
	var can_lie := _tags_include(entry, "可躺下")
	var can_sit_tag := _tags_include(entry, "可坐下")
	# 能躺：功能上是座椅/家具类且带可躺下标签（地毯等 decor 类不算床）。
	if func_category in ["seating", "furniture"] and can_lie:
		return "bed_simple"
	# 能坐：功能 category 或商店页签为 seating，或条目自带 sittable，三者任一成立，
	# 且标签可坐下、不可躺下（浴缸的「可坐下泡汤」功能类非 seating 且无 sittable，不入选）。
	var is_seating := func_category == "seating" or str(entry.get("catalogCategory", "")) == "seating" or bool(entry.get("sittable", false))
	if is_seating and can_sit_tag and not can_lie:
		return "chair_wood"
	if _is_warm_light_entry(entry):
		return "warm_lamp_01"
	return ""


func slot_for_catalog_id(cat_id: String) -> String:
	if cat_id.is_empty():
		return ""
	if _slot_cache.has(cat_id):
		return str(_slot_cache[cat_id])
	var slot_id := slot_for_catalog_entry(CraftCatalog.get_by_id(cat_id))
	_slot_cache[cat_id] = slot_id
	return slot_id


## 旧 API 名（main.gd 在用）：按图鉴条目解析槽位，不再按指定型号匹配。
func item_key_for_catalog_id(cat_id: String) -> String:
	return slot_for_catalog_id(cat_id)


## 解析一条 placed 记录实际占用的槽位：优先按记录 catalogId 查图鉴，
## 其次按内嵌 blueprint，最后回落 commissionItem / 字典键的归一化结果（兼容旧存档）。
## catalogId 已知但无槽时直接返回空串，不再回落 commissionItem/字典键造成幻影完成；
## 仅 catalogId 为空或图鉴未知时才回落。
func resolve_record_slot(rec_key: String, rec: Dictionary) -> String:
	var cat_id := str(rec.get("catalogId", ""))
	if not cat_id.is_empty():
		var slot_id := slot_for_catalog_id(cat_id)
		if not slot_id.is_empty():
			return slot_id
		if not CraftCatalog.get_by_id(cat_id).is_empty():
			return ""
	var bp_v: Variant = rec.get("blueprint", {})
	if bp_v is Dictionary and not (bp_v as Dictionary).is_empty():
		var bp_slot := slot_for_catalog_entry(bp_v as Dictionary)
		if not bp_slot.is_empty():
			return bp_slot
		var bp_cat_id := CraftCatalog.catalog_id(bp_v as Dictionary)
		if not bp_cat_id.is_empty():
			var bp_cat_slot := slot_for_catalog_id(bp_cat_id)
			if not bp_cat_slot.is_empty():
				return bp_cat_slot
	var commission_slot := normalize_slot_id(str(rec.get("commissionItem", "")))
	if not commission_slot.is_empty():
		return commission_slot
	return normalize_slot_id(rec_key)


## 记录的实际图鉴 id：优先 catalogId，其次内嵌 blueprint，再其次槽位默认推荐款。
func resolve_record_catalog_id(rec_key: String, rec: Dictionary) -> String:
	var cat_id := str(rec.get("catalogId", ""))
	if not cat_id.is_empty():
		return cat_id
	var bp_v: Variant = rec.get("blueprint", {})
	if bp_v is Dictionary and not (bp_v as Dictionary).is_empty():
		var bp_cat_id := CraftCatalog.catalog_id(bp_v as Dictionary)
		if not bp_cat_id.is_empty():
			return bp_cat_id
	var slot_id := resolve_record_slot(rec_key, rec)
	if not slot_id.is_empty():
		return str((SLOT_DEFS[slot_id] as Dictionary).get("default_catalog_id", ""))
	return ""


func _record_has_position(rec: Dictionary) -> bool:
	var pos_arr: Variant = rec.get("position")
	return pos_arr is Array and (pos_arr as Array).size() >= 3


## 找到占用指定槽位的第一条有效 placed 记录（兼容旧键记录）；无则返回空字典。
func placed_record_for_slot(item_key: String) -> Dictionary:
	if not accepted():
		return {}
	var slot_id := normalize_slot_id(item_key)
	if slot_id.is_empty():
		return {}
	var placed: Dictionary = _shed().get("placed", {})
	for key_v: Variant in placed.keys():
		var rec_v: Variant = placed[key_v]
		if not rec_v is Dictionary:
			continue
		var rec: Dictionary = rec_v
		if resolve_record_slot(str(key_v), rec) == slot_id and _record_has_position(rec):
			return rec.duplicate(true)
	return {}


func is_item_placed(item_key: String) -> bool:
	return not placed_record_for_slot(item_key).is_empty()


func missing_required_items() -> Array[String]:
	var missing: Array[String] = []
	for slot_id: String in REQUIRED_SLOT_ORDER:
		if not is_item_placed(slot_id):
			missing.append(slot_id)
	return missing


func next_unplaced_item_key() -> String:
	for slot_id: String in REQUIRED_SLOT_ORDER:
		if not is_item_placed(slot_id):
			return slot_id
	return ""


## 槽位领取蓝图：返回该槽位的默认推荐款仅供发放，不代表验收只认此型号。
## 参数可为槽位 id 或旧键（如 warm_lamp_01），旧键经归一化映射到槽位。
func make_blueprint_for_item(item_key: String) -> Dictionary:
	var slot_id := normalize_slot_id(item_key)
	if slot_id.is_empty():
		return {}
	var info: Dictionary = SLOT_DEFS[slot_id]
	var bp := CraftCatalog.get_by_id(str(info.default_catalog_id))
	if bp.is_empty():
		return {}
	bp["commissionItem"] = slot_id
	bp["lightTag"] = str(info.default_light_tag)
	return bp


func place_shed_item(item_key: String, saved_item: Dictionary) -> bool:
	if not active() or delivered():
		return false
	var pos_arr: Variant = saved_item.get("position", [])
	if not pos_arr is Array or (pos_arr as Array).size() < 3:
		return false
	var pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	if not inside_shed(pos):
		return false
	# 按玩家实际放入家具的图鉴条目判定槽位。无 blueprint 且无 catalogId（无图鉴信息）
	# 时一律拒绝，不再回落槽位默认推荐款，与已知不合资格条目的拒绝保持一致。
	var actual_catalog_id := ""
	var bp_v: Variant = saved_item.get("blueprint", {})
	if bp_v is Dictionary and not (bp_v as Dictionary).is_empty():
		actual_catalog_id = CraftCatalog.catalog_id(bp_v as Dictionary)
	if actual_catalog_id.is_empty():
		actual_catalog_id = str(saved_item.get("catalogId", ""))
	if actual_catalog_id.is_empty():
		return false
	var slot_id := slot_for_catalog_id(actual_catalog_id)
	if slot_id.is_empty():
		return false
	var default_light_tag := str((SLOT_DEFS[slot_id] as Dictionary).get("default_light_tag", ""))
	var record := {
		"instanceId": "shed_" + slot_id,
		"commissionItem": slot_id,
		"catalogId": actual_catalog_id,
		"position": [snappedf(pos.x, 0.001), snappedf(pos.y, 0.001), snappedf(pos.z, 0.001)],
		"rotationY": snappedf(float(saved_item.get("rotationY", 0.0)), 0.001),
		"dyeId": str(saved_item.get("dyeId", "")),
		"lightTag": str(saved_item.get("lightTag", default_light_tag)),
	}
	var s := _shed()
	var placed: Dictionary = s.get("placed", {})
	for key_v: Variant in placed.keys():
		var existing_v: Variant = placed[key_v]
		if existing_v is Dictionary and str(key_v) != slot_id and resolve_record_slot(str(key_v), existing_v as Dictionary) == slot_id:
			placed.erase(key_v)
	placed[slot_id] = record
	s["placed"] = placed
	rebuild_shed_furniture()
	_check_task_toasts()
	progress_changed.emit()
	return true


## 生成不与现有 placed 记录冲突的额外家具 instanceId（纯计数查重，无随机源）。
func _unique_shed_extra_instance_id(placed: Dictionary) -> String:
	var n := 1
	while true:
		var candidate := "shed_extra_%d" % n
		var taken := placed.has(candidate)
		if not taken:
			for key_v: Variant in placed.keys():
				var rec_v: Variant = placed[key_v]
				if rec_v is Dictionary and str((rec_v as Dictionary).get("instanceId", "")) == candidate:
					taken = true
					break
		if not taken:
			return candidate
		n += 1
	return "shed_extra_fallback"


## 额外家具（非清单）入棚：只认图鉴 floor 条目，commissionItem/lightTag 置空，不计三槽与 quirks 灯光标签。
## 返回写入的记录副本；守卫不通过返回空字典。
func place_shed_extra_item(saved_item: Dictionary) -> Dictionary:
	if not active() or delivered():
		return {}
	var pos_arr: Variant = saved_item.get("position", [])
	if not pos_arr is Array or (pos_arr as Array).size() < 3:
		return {}
	var pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	if not inside_shed(pos):
		return {}
	# 图鉴 id 解析与 place_shed_item 同模式：先内嵌 blueprint，再顶层 catalogId。
	var actual_catalog_id := ""
	var bp_v: Variant = saved_item.get("blueprint", {})
	if bp_v is Dictionary and not (bp_v as Dictionary).is_empty():
		actual_catalog_id = CraftCatalog.catalog_id(bp_v as Dictionary)
	if actual_catalog_id.is_empty():
		actual_catalog_id = str(saved_item.get("catalogId", ""))
	if actual_catalog_id.is_empty():
		return {}
	var bp := CraftCatalog.get_by_id(actual_catalog_id)
	if bp.is_empty():
		return {}
	if not slot_for_catalog_id(actual_catalog_id).is_empty():
		return {}
	if str(bp.get("placement", "")) != "floor":
		return {}
	var s := _shed()
	var placed: Dictionary = s.get("placed", {})
	# 重摆沿用 shed_ 前缀的原 instanceId 保住身份（撤销重摆靠同 id 覆盖还原）；
	# placement 生成的 cat_*_时间戳 id 不沿用，改生成 shed_extra_ 唯一 id，保证 shed_ 路由可达。
	var wanted_id := str(saved_item.get("instanceId", ""))
	var instance_id := ""
	if wanted_id.begins_with("shed_") and not placed.has(wanted_id):
		var wanted_taken := false
		for key_v: Variant in placed.keys():
			var rec_v: Variant = placed[key_v]
			if rec_v is Dictionary and str((rec_v as Dictionary).get("instanceId", "")) == wanted_id:
				wanted_taken = true
				break
		if not wanted_taken:
			instance_id = wanted_id
	if instance_id.is_empty():
		instance_id = _unique_shed_extra_instance_id(placed)
	var record := {
		"instanceId": instance_id,
		"commissionItem": "",
		"catalogId": actual_catalog_id,
		"position": [snappedf(pos.x, 0.001), snappedf(pos.y, 0.001), snappedf(pos.z, 0.001)],
		"rotationY": snappedf(float(saved_item.get("rotationY", 0.0)), 0.001),
		"dyeId": str(saved_item.get("dyeId", "")),
		"lightTag": "",
	}
	# 同 instanceId 旧记录以字典键覆盖，不新增第二条。
	placed[instance_id] = record
	s["placed"] = placed
	rebuild_shed_furniture()
	_check_task_toasts()
	progress_changed.emit()
	return record.duplicate(true)


func remove_shed_item(instance_id: String, emit_change: bool = true) -> Dictionary:
	if not active() or delivered():
		return {}
	var s := _shed()
	var placed: Dictionary = s.get("placed", {})
	for key_v: Variant in placed.keys():
		var rec_v: Variant = placed[key_v]
		if rec_v is Dictionary and str((rec_v as Dictionary).get("instanceId", "")) == instance_id:
			var removed: Dictionary = (rec_v as Dictionary).duplicate(true)
			placed.erase(key_v)
			s["placed"] = placed
			rebuild_shed_furniture()
			_task_done = _compute_task_done()
			_refresh_sheet()
			if emit_change:
				progress_changed.emit()
			return removed
	return {}


func recolor_shed_item(instance_id: String) -> Dictionary:
	if not active() or delivered() or instance_id.is_empty():
		return {}
	var s := _shed()
	var placed: Dictionary = s.get("placed", {})
	var seen_slots: Dictionary = {}
	for key_v: Variant in placed.keys():
		var rec_v: Variant = placed[key_v]
		if not rec_v is Dictionary:
			continue
		var rec: Dictionary = rec_v
		var pos_arr: Variant = rec.get("position", [])
		if not pos_arr is Array or (pos_arr as Array).size() < 3:
			continue
		var rec_key := str(key_v)
		var slot_id := resolve_record_slot(rec_key, rec)
		if not slot_id.is_empty() and bool(seen_slots.get(slot_id, false)):
			continue
		var catalog_id := resolve_record_catalog_id(rec_key, rec)
		var bp := CraftCatalog.get_by_id(catalog_id)
		if catalog_id.is_empty() or bp.is_empty():
			continue
		if not slot_id.is_empty():
			seen_slots[slot_id] = true
		var inst_id := str(rec.get("instanceId", ""))
		if inst_id.is_empty():
			inst_id = "shed_" + (slot_id if not slot_id.is_empty() else rec_key)
		if inst_id != instance_id:
			continue
		var next_dye_id := CraftCatalog.get_next_dye_id(str(rec.get("dyeId", "")))
		rec["dyeId"] = next_dye_id
		placed[key_v] = rec
		s["placed"] = placed
		var item_name: String = str(bp.get("name", "家具")) if not bp.is_empty() else "家具"
		if item_name.is_empty():
			item_name = "家具"
		rebuild_shed_furniture()
		progress_changed.emit()
		return {"instanceId": inst_id, "catalogId": catalog_id, "dyeId": next_dye_id, "name": item_name}
	return {}


func restore_shed_item(record: Dictionary) -> void:
	if not active() or delivered() or record.is_empty():
		return
	# 旧键记录按其 catalogId 解析槽位后入字典（commissionItem 回落兼容无图鉴信息的记录）。
	var slot_id := resolve_record_slot("", record)
	if slot_id.is_empty():
		# 额外家具分支：图鉴条目已知且无槽、位置合法时按 instanceId 恢复，不占三槽；
		# 无图鉴信息或 position 非法仍直接返回。
		var extra_catalog_id := str(record.get("catalogId", ""))
		if extra_catalog_id.is_empty():
			var extra_bp_v: Variant = record.get("blueprint", {})
			if extra_bp_v is Dictionary and not (extra_bp_v as Dictionary).is_empty():
				extra_catalog_id = CraftCatalog.catalog_id(extra_bp_v as Dictionary)
		if extra_catalog_id.is_empty() or CraftCatalog.get_by_id(extra_catalog_id).is_empty() or not _record_has_position(record):
			return
		var extra_bp := CraftCatalog.get_by_id(extra_catalog_id)
		if str(extra_bp.get("placement", "")) != "floor":
			return
		var extra_pos_arr: Variant = record.get("position", [])
		var extra_pos := Vector3(float(extra_pos_arr[0]), float(extra_pos_arr[1]), float(extra_pos_arr[2]))
		if not inside_shed(extra_pos):
			return
		var restored_extra: Dictionary = record.duplicate(true)
		restored_extra["commissionItem"] = ""
		restored_extra["catalogId"] = extra_catalog_id
		restored_extra["lightTag"] = ""
		var s_extra := _shed()
		var placed_extra: Dictionary = s_extra.get("placed", {})
		var wanted_extra_id := str(restored_extra.get("instanceId", ""))
		var extra_id_conflict := REQUIRED_SLOT_ORDER.has(wanted_extra_id)
		if not extra_id_conflict:
			for req_slot_id: String in REQUIRED_SLOT_ORDER:
				if wanted_extra_id == "shed_" + req_slot_id:
					extra_id_conflict = true
					break
		if not extra_id_conflict and not wanted_extra_id.is_empty():
			for key_v: Variant in placed_extra.keys():
				var existing_v: Variant = placed_extra[key_v]
				if existing_v is Dictionary and (str((existing_v as Dictionary).get("instanceId", "")) == wanted_extra_id or str(key_v) == wanted_extra_id) and not resolve_record_slot(str(key_v), existing_v as Dictionary).is_empty():
					extra_id_conflict = true
					break
		var extra_instance_id := ""
		if wanted_extra_id.begins_with("shed_extra_") and not extra_id_conflict:
			extra_instance_id = wanted_extra_id
		else:
			extra_instance_id = _unique_shed_extra_instance_id(placed_extra)
			restored_extra["instanceId"] = extra_instance_id
		for key_v: Variant in placed_extra.keys():
			var existing_v: Variant = placed_extra[key_v]
			if existing_v is Dictionary and str(key_v) != extra_instance_id and str((existing_v as Dictionary).get("instanceId", "")) == extra_instance_id and resolve_record_slot(str(key_v), existing_v as Dictionary).is_empty():
				placed_extra.erase(key_v)
		placed_extra[extra_instance_id] = restored_extra
		s_extra["placed"] = placed_extra
		rebuild_shed_furniture()
		_task_done = _compute_task_done()
		_refresh_sheet()
		return
	var restored: Dictionary = record.duplicate(true)
	restored["commissionItem"] = slot_id
	if str(restored.get("catalogId", "")).is_empty():
		var restored_catalog_id := resolve_record_catalog_id("", restored)
		if not restored_catalog_id.is_empty():
			restored["catalogId"] = restored_catalog_id
	if str(restored.get("instanceId", "")).is_empty():
		restored["instanceId"] = "shed_" + slot_id
	var s := _shed()
	var placed: Dictionary = s.get("placed", {})
	for key_v: Variant in placed.keys():
		var existing_v: Variant = placed[key_v]
		if existing_v is Dictionary and str(key_v) != slot_id and resolve_record_slot(str(key_v), existing_v as Dictionary) == slot_id:
			placed.erase(key_v)
	placed[slot_id] = restored
	s["placed"] = placed
	rebuild_shed_furniture()
	_task_done = _compute_task_done()
	_refresh_sheet()


func rebuild_shed_furniture() -> void:
	if shed_furniture_group == null:
		return
	for child in shed_furniture_group.get_children():
		shed_furniture_group.remove_child(child)
		child.queue_free()
	if not accepted():
		return
	var placed: Dictionary = _shed().get("placed", {})
	var seen_slots: Dictionary = {}
	for key_v: Variant in placed.keys():
		var rec_v: Variant = placed[key_v]
		if not rec_v is Dictionary:
			continue
		var rec: Dictionary = rec_v
		var pos_arr: Variant = rec.get("position", [])
		if not pos_arr is Array or (pos_arr as Array).size() < 3:
			continue
		var pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		var rec_key := str(key_v)
		var slot_id := resolve_record_slot(rec_key, rec)
		if not slot_id.is_empty() and bool(seen_slots.get(slot_id, false)):
			continue
		var catalog_id := resolve_record_catalog_id(rec_key, rec)
		var bp := CraftCatalog.get_by_id(catalog_id)
		if bp.is_empty():
			continue
		if not slot_id.is_empty():
			seen_slots[slot_id] = true
		var dye_id := str(rec.get("dyeId", ""))
		if not dye_id.is_empty() and dye_id != "natural":
			bp["dyeId"] = dye_id
		var node := MeshBuilder.build_blueprint(bp, false)
		node.position = pos
		node.rotation.y = float(rec.get("rotationY", 0.0))
		var inst_id := str(rec.get("instanceId", ""))
		if inst_id.is_empty():
			inst_id = "shed_" + (slot_id if not slot_id.is_empty() else rec_key)
		node.set_meta("instance_id", inst_id)
		node.set_meta("shed_item_key", slot_id)
		node.set_meta("blueprint_id", catalog_id)
		shed_furniture_group.add_child(node)


func _recompute_wall_color() -> String:
	if shed_paint == null:
		return str(_shed().get("wall_color", ""))
	var colors: Array = shed_paint.get_saved_colors()
	if colors.is_empty() or not shed_paint.all_painted():
		return ""
	var only := ""
	for c_v: Variant in colors:
		var c := str(c_v)
		if c.is_empty():
			return ""
		if only.is_empty():
			only = c
		elif only != c:
			return ""
	return only


func evaluate_quirks() -> Dictionary:
	var wall_color := _recompute_wall_color()
	var light_tags: Array[String] = []
	if powered():
		var tone := str(_shed().get("lamp_tone", "warm_yellow"))
		if not tone.is_empty() and tone not in light_tags:
			light_tags.append(tone)
	if accepted():
		var placed: Dictionary = _shed().get("placed", {})
		for rec_v: Variant in placed.values():
			if rec_v is Dictionary:
				var lt := str((rec_v as Dictionary).get("lightTag", ""))
				if not lt.is_empty() and lt not in light_tags:
					light_tags.append(lt)
	var met: Array[String] = []
	var missed: Array[String] = []
	var met_labels: Array[String] = []
	var missed_labels: Array[String] = []
	for bonus_v: Variant in order.get("quirk_bonus", []):
		if not bonus_v is Dictionary:
			continue
		var bonus: Dictionary = bonus_v
		var qid := str(bonus.get("id", ""))
		var qlabel := str(bonus.get("label", qid))
		var check := str(bonus.get("check", ""))
		var val := str(bonus.get("value", ""))
		var ok := false
		match check:
			"wall_color":
				ok = wall_color == val
			"light_tag":
				ok = val in light_tags
			"forbidden_light_tag":
				ok = not (val in light_tags)
		if ok:
			met.append(qid)
			met_labels.append(qlabel)
		else:
			missed.append(qid)
			missed_labels.append(qlabel)
	return {
		"met": met,
		"missed": missed,
		"met_labels": met_labels,
		"missed_labels": missed_labels,
		"all_met": missed.is_empty(),
		"wall_color": wall_color,
		"light_tags": light_tags,
	}


func missing_required_tasks() -> Array[String]:
	var done := _compute_task_done()
	var missing: Array[String] = []
	for task_v: Variant in order.get("required_tasks", []):
		if not task_v is Dictionary:
			continue
		var task: Dictionary = task_v
		var tid := str(task.get("id", ""))
		if bool(done.get(tid, false)):
			continue
		if tid == "place_required":
			var miss_items := PackedStringArray()
			for slot_id: String in missing_required_items():
				miss_items.append(slot_label(slot_id))
			missing.append("摆放家具（同类就行，缺：" + "、".join(miss_items) + "）")
		else:
			missing.append(str(task.get("label", tid)))
	return missing


func can_deliver() -> bool:
	return active() and not delivered() and missing_required_tasks().is_empty()


func snapshot_shed() -> Image:
	photo_busy = true
	var view := SubViewport.new()
	view.size = Vector2i(1600, 900)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.msaa_3d = get_viewport().msaa_3d
	add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 72
	var settings := CameraAttributesPractical.new()
	settings.exposure_multiplier = 1.6
	camera.attributes = settings
	var cam_pos := Vector3(6.0, 1.85, -44.65)
	camera.global_transform = Transform3D(Basis.looking_at((Vector3(6.0, 1.15, -48.6) - cam_pos).normalized(), Vector3.UP), cam_pos)
	camera.set_cull_mask_value(19, false)
	await RenderingServer.frame_post_draw
	var result := view.get_texture().get_image()
	view.queue_free()
	photo_busy = false
	return result


func capture_before() -> void:
	if shed_before != null or photo_busy or delivered():
		return
	if _load_persisted_before():
		return
	var generation := _before_generation
	var img := await snapshot_shed()
	if img != null and shed_before == null and generation == _before_generation:
		shed_before = img
		var dir := ProjectSettings.globalize_path(folder)
		if DirAccess.make_dir_recursive_absolute(dir) == OK:
			img.save_png(dir.path_join(BEFORE_IMAGE_NAME))


func deliver_shed(inventory: Dictionary, flags: Dictionary, tool_tiers: Dictionary, active_buffs: Array, journal_stats: Dictionary, current_day: int = 0) -> Dictionary:
	if delivered():
		return {"ok": false, "reason": "already_delivered", "message": "老顾的棚屋已经交房了"}
	if not active():
		return {"ok": false, "reason": "not_active", "message": "还没接下老顾的委托"}
	var missing := missing_required_tasks()
	if not missing.is_empty():
		return {
			"ok": false,
			"reason": "missing_tasks",
			"missing": missing,
			"message": "交房前还得完成：" + "、".join(missing),
		}
	if photo_busy:
		return {"ok": false, "reason": "busy", "message": "正在拍照，请稍等"}
	var quirks := evaluate_quirks()
	var pair_path := ""
	var before_img_out: Image = null
	var after_img_out: Image = null
	var out_dir := ProjectSettings.globalize_path(folder)
	if DirAccess.make_dir_recursive_absolute(out_dir) == OK:
		var prefix := out_dir.path_join("laogu_shed_%s_%s" % [Time.get_datetime_string_from_system().replace(":", "-"), ResourceUID.create_id()])
		var after_img := await snapshot_shed()
		if not active() or delivered() or not (state.get(ID) is Dictionary):
			return {"ok": false, "reason": "aborted", "message": ""}
		var before_img := shed_before
		if before_img == null and _load_persisted_before():
			before_img = shed_before
		before_img_out = before_img
		after_img_out = after_img
		if after_img != null and before_img != null:
			if before_img.save_png(prefix + "_before.png") == OK and after_img.save_png(prefix + "_after.png") == OK:
				pair_path = prefix
				last_pair = prefix
	# Grant commission_data.json rewards (v3.0 cash payout + tool upgrades + legacy fields).
	var reward: Dictionary = order.get("reward", {})
	var base_money := int(reward.get("money", 0))
	var bonus_money := int(reward.get("quirk_bonus_money", 0)) if bool(quirks.all_met) else 0
	var total_money := base_money + bonus_money
	if not _lifestyle:
		# Legacy trial entries keep the material and lamp-oil economy. The v3
		# lifestyle loop pays cash and tool upgrades only.
		var mats: Dictionary = reward.get("materials", {})
		for mat_key_v: Variant in mats.keys():
			var mat_key := str(mat_key_v)
			var amount := int(mats[mat_key_v])
			if amount <= 0:
				continue
			match mat_key:
				"fuel":
					flags["lamp_oil"] = int(flags.get("lamp_oil", 0)) + amount
				"metal_parts":
					inventory["scrap_metal"] = int(inventory.get("scrap_metal", 0)) + amount
				"cloth":
					inventory["rough_fabric"] = int(inventory.get("rough_fabric", 0)) + amount
				_:
					if CraftApi.MATERIAL_IDS.has(mat_key):
						inventory[mat_key] = int(inventory.get(mat_key, 0)) + amount
	for up_v: Variant in reward.get("tool_upgrades", []):
		var up_id := str(up_v)
		if up_id.is_empty():
			continue
		var parts := up_id.split("_tier")
		if parts.size() == 2 and parts[1].is_valid_int():
			var tool_name := parts[0]
			var tier_val := int(parts[1])
			tool_tiers[tool_name] = maxi(int(tool_tiers.get(tool_name, 1)), tier_val)
		else:
			tool_tiers[up_id] = maxi(int(tool_tiers.get(up_id, 0)), 1)
	var buff_id := str(reward.get("region_buff", "")) if not _lifestyle else ""
	if not buff_id.is_empty() and not active_buffs.has(buff_id):
		active_buffs.append(buff_id)
	var clue_id := str(reward.get("story_clue", ""))
	if not clue_id.is_empty():
		var clues: Array = journal_stats.get("clues", []) if journal_stats.get("clues") is Array else []
		if not clues.has(clue_id):
			clues.append(clue_id)
		journal_stats["clues"] = clues
	# Mark commission delivered in save v3 structure.
	var entry: Dictionary = (state[ID] as Dictionary).duplicate(true)
	entry["delivered"] = true
	entry["phase"] = "installed"
	entry["delivered_day"] = current_day
	state[ID] = entry
	state["active"] = ""
	var completed: Array = state.get("completed", []) if state.get("completed") is Array else []
	if not completed.has(ID):
		completed.append(ID)
	state["completed"] = completed
	var results: Dictionary = state.get("results", {}) if state.get("results") is Dictionary else {}
	results[ID] = {
		"delivered": true,
		"delivered_day": current_day,
		"quirks_met": quirks.met,
		"quirks_missed": quirks.missed,
		"quirks_all_met": bool(quirks.all_met),
		"wall_color": str(quirks.wall_color),
		"photo_pair": pair_path,
		"reward_granted": true,
		"money_earned": total_money,
		"base_money": base_money,
		"bonus_money": bonus_money,
		"story_clue": clue_id,
		"region_buff": buff_id,
	}
	state["results"] = results
	_apply_inhabited_visuals()
	_task_done = _compute_task_done()
	_refresh_sheet()
	var radio_ch := "laogu_done" if bool(quirks.all_met) else "laogu_done_partial"
	var quirk_note := "额外要求全部达成" if bool(quirks.all_met) else ("未满足：" + "、".join(quirks.missed_labels))
	var client_comment := "暖灰墙配暖黄灯，跟我说的一模一样。手艺扎实" if bool(quirks.all_met) else "屋里亮堂多了，风也不灌了。工钱照付"
	var msg := "棚屋已交房，收到 ¥%d" % total_money if total_money > 0 else "棚屋已交房，报酬已到账"
	var res := {
		"ok": true,
		"title": str(order.get("title", "对岸那间棚屋")),
		"client_name": str(order.get("client_name", "老顾")),
		"client_comment": client_comment,
		"quirks": quirks,
		"quirk_note": quirk_note,
		"money_earned": total_money,
		"base_money": base_money,
		"bonus_money": bonus_money,
		"before_image": before_img_out,
		"after_image": after_img_out,
		"photo_pair": pair_path,
		"radio_channel": radio_ch,
		"message": msg,
	}
	commission_delivered.emit(res)
	progress_changed.emit()
	return res


func sync(enabled: bool, playing: bool, lifestyle := false) -> void:
	if _lifestyle != lifestyle:
		_lifestyle = lifestyle
		_refresh_sheet()
	var offer := lifestyle and delivered()
	if pier_enabled != offer:
		pier_enabled = offer
		_sync_pier_lights()
		_refresh_sheet()
	if visible != enabled:
		visible = enabled
		process_mode = PROCESS_MODE_INHERIT if enabled else PROCESS_MODE_DISABLED
	if _pier_board_group != null:
		_pier_board_group.visible = enabled and not lifestyle
	if _shed_ambient_light != null:
		_shed_ambient_light.light_energy = 0.16 if powered() else 0.52
	player.heavy_load = carrying()
	sheet.visible = enabled and playing and not board_locked and not carrying() and player.is_pointer_locked and (_aim(board, 3.1) or _aim(shed_board, 3.2))
	battery.visible = enabled and accepted()
	if shed_supply_node != null:
		shed_supply_node.visible = enabled and active()
	if shed_inhabited_group != null:
		shed_inhabited_group.visible = enabled and delivered()
		if shed_inhabited_group.visible:
			_laogu_anim_t += get_process_delta_time()
			if _laogu_root != null:
				var offset := player.global_position - _laogu_root.global_position
				var facing := -0.18
				if offset.length_squared() < 12.25 and offset.z > 0.1:
					facing = clampf(atan2(offset.x, offset.z), -0.8, 0.8)
				_laogu_root.rotation.y = rotate_toward(_laogu_root.rotation.y, facing, get_process_delta_time() * 1.6)
			if _laogu_lantern_light != null:
				_laogu_lantern_light.light_energy = 0.22 + 0.025 * sin(_laogu_anim_t * 5.2)
			if _laogu_eave_light != null:
				_laogu_eave_light.light_energy = 1.2 + 0.1 * sin(_laogu_anim_t * 4.1 + 1.1)
	hands.visible = carrying()
	if not enabled:
		return
	var parent: Node3D = player.camera if carrying() else self
	if battery.get_parent() != parent:
		battery.reparent(parent, false)
	match phase():
		"held": battery.position = Vector3(0, -0.46, -0.73)
		"installed": battery.position = SLOT
		"dropped":
			var p: Array = state[ID].position
			battery.position = Vector3(p[0], p[1], p[2])
		_: battery.position = PICKUP + Vector3.UP * 0.72


func _aim(point: Vector3, reach: float) -> bool:
	var delta: Vector3 = point - player.camera.global_position
	return delta.length() <= reach and delta.normalized().dot(-player.camera.global_basis.z) > 0.85


func prompt_kind() -> String:
	if not visible:
		return ""
	if carrying():
		return "commission"
	if active() and phase() != "installed" and _aim(battery.position + Vector3.UP * 0.16, 2.65):
		return "commission"
	if accepted() and _aim(POWER_BOX, 2.6):
		return "commission"
	if active() and _aim(SUPPLY_BOX, 2.8):
		return "commission_supply"
	if phase() == "installed" and _aim(SLOT, 2.45):
		return "commission"
	if accepted() and _aim(shed_board, 3.2):
		if pier_active() and pier_repairs.all_done():
			return "pier_deliver"
		return "commission_deliver" if active() else "commission"
	if delivered() and _aim(LAOGU_POS + Vector3.UP * 1.35, 2.8):
		return "commission"
	if not board_locked and _aim(board, 3.1):
		return "commission"
	return ""


func prompt() -> String:
	if not visible:
		return ""
	if carrying():
		return "装上蓄电池" if _aim(SLOT, 2.45) else "放下蓄电池"
	if active() and phase() != "installed" and _aim(battery.position + Vector3.UP * 0.16, 2.65):
		return "抱起蓄电池"
	if accepted() and _aim(POWER_BOX, 2.6):
		if powered():
			return "棚屋已通电"
		if phase() == "installed":
			return "拉闸通电"
		return "先装上蓄电池"
	if active() and _aim(SUPPLY_BOX, 2.8):
		var missing := missing_required_items()
		var next_key := missing[0] if not missing.is_empty() else ""
		var placed_cnt := REQUIRED_SLOT_ORDER.size() - missing.size()
		if next_key.is_empty():
			return "家具已摆齐（%d/3），按 F 重摆" % placed_cnt
		return "摆放%s（%d/3），Tab 图鉴可自选同类" % [slot_label(next_key), placed_cnt]
	if phase() == "installed" and _aim(SLOT, 2.45):
		return "蓄电池已安装"
	if accepted() and _aim(shed_board, 3.2):
		if pier_active():
			return "交单领取 ¥%d" % PIER_PAY if pier_repairs.all_done() else "查看灯座维修进度"
		if pier_enabled and not pier_done():
			return "到桥头木牌接下栈桥委托"
		if delivered():
			return "查看交房记录"
		var missing := missing_required_tasks()
		if missing.is_empty():
			return "交房"
		return "还差 %d 项：%s" % [missing.size(), missing[0]]
	if delivered() and _aim(LAOGU_POS + Vector3.UP * 1.35, 2.8):
		return "和老顾打声招呼"
	if not board_locked and _aim(board, 3.1):
		if pier_enabled and not pier_done():
			return "查看灯座维修进度" if pier_active() else "接下栈桥照明委托"
		if delivered():
			return "查看交房记录"
		return "查看老顾工单" if active() else "接下老顾的委托"
	return ""


func accept_commission(inventory: Dictionary, flags: Dictionary) -> bool:
	if active():
		return false
	state.active = ID
	state[ID] = {"phase": "waiting", "shed": _default_shed()}
	if not _lifestyle:
		flags.lamp_oil = int(flags.get("lamp_oil", 0)) + int(order.prepaid_materials.fuel)
		inventory.rough_fabric = int(inventory.get("rough_fabric", 0)) + int(order.prepaid_materials.cloth)
	_apply_shed_state()
	_task_done = _compute_task_done()
	_refresh_sheet()
	return true


func interact(inventory: Dictionary, flags: Dictionary) -> String:
	if delivered():
		if pier_enabled and not pier_done() and not board_locked and _aim(board, 3.1):
			if not pier_active():
				state.active = PIER_ID
				record_pier_repair()
				return "沿桥找松动的木板，先看左手边"
			return "修好三盏灯后到棚屋后墙交单"
		if _aim(LAOGU_POS + Vector3.UP * 1.35, 2.8):
			return "老顾：昨晚睡得踏实多了，对岸那盏灯我也留着呢"
		_refresh_sheet()
		if _aim(POWER_BOX, 2.6):
			return "棚屋已通电"
		if pier_active() and _aim(shed_board, 3.2):
			return "修好三盏灯再来交单"
		if pier_enabled and not pier_done():
			return "回桥头接下栈桥照明委托"
		return "老顾搬进去了，灯还亮着"
	if not active():
		accept_commission(inventory, flags)
		return "委托已接下，蓄电池在桥头" if _lifestyle else "预付款已收，蓄电池在桥头"
	if carrying():
		if _aim(SLOT, 2.45):
			var entry: Dictionary = (state[ID] as Dictionary).duplicate(true)
			entry.phase = "installed"
			entry.install_battery = true
			state[ID] = entry
			_check_task_toasts()
			return "棚屋已装好蓄电池"
		if not player.is_on_floor():
			return "落地后再放下"
		var p := player.global_position
		var dropped_entry: Dictionary = (state[ID] as Dictionary).duplicate(true)
		dropped_entry.phase = "dropped"
		dropped_entry.position = [p.x, p.y, p.z]
		state[ID] = dropped_entry
		return "蓄电池放在脚边了"
	if phase() != "installed" and _aim(battery.position + Vector3.UP * 0.16, 2.65):
		var held_entry: Dictionary = (state[ID] as Dictionary).duplicate(true)
		held_entry.phase = "held"
		held_entry.erase("position")
		state[ID] = held_entry
		return "搬电池得用两只手，手电已收起"
	if active() and _aim(POWER_BOX, 2.6):
		if powered():
			return "棚屋已通电"
		if phase() != "installed":
			return "先装上蓄电池"
		var ps := _shed()
		ps["power_on"] = true
		_apply_power_visuals(true)
		_check_task_toasts()
		shed_powered_on.emit()
		progress_changed.emit()
		return "对岸也能看见这盏灯了"
	if active() and _aim(shed_board, 3.2):
		_refresh_sheet()
		return "查看工单和墙色"
	return "蓄电池已安装" if phase() == "installed" else "沿木栈桥把蓄电池送到棚屋"


func powered() -> bool:
	return accepted() and bool(_shed().get("power_on", false))


func _apply_power_visuals(animate := false) -> void:
	var on := powered()
	if shed_lamp_light != null:
		shed_lamp_light.visible = on
	shed_bulb_mat.emission_enabled = true
	shed_bulb_mat.albedo_color = Color("ffd9a0") if on else Color("6b5a48")
	shed_bulb_mat.emission = Color("ffb85c")
	shed_bulb_mat.emission_energy_multiplier = 3.2 if on else 0.0
	shed_indicator_mat.emission_enabled = true
	shed_indicator_mat.emission = Color("5affad") if on else Color("ff4c19")
	shed_indicator_mat.albedo_color = shed_indicator_mat.emission
	shed_indicator_mat.emission_energy_multiplier = 2.0
	if shed_lever != null:
		var target_x: float = PI - 0.82 if on else 0.82
		if animate and on:
			create_tween().tween_property(shed_lever, "rotation:x", target_x, 0.16)
		else:
			shed_lever.rotation.x = target_x


func _indicator_piece(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.material_override = mat
	parent.add_child(part)
	part.position = pos
	return part


func _build_power_box() -> void:
	var group := Node3D.new()
	group.name = "shed_power_box"
	group.position = POWER_BOX
	add_child(group)
	_box(group, Vector3.ZERO, Vector3(0.36, 0.52, 0.1), Color("334744"))
	_box(group, Vector3(0, 0, 0.06), Vector3(0.2, 0.34, 0.04), Color("909697"))
	for sx in [-0.13, 0.13]:
		for sy in [-0.2, 0.2]:
			_box(group, Vector3(sx, sy, 0.055), Vector3(0.02, 0.02, 0.012), Color("c8ccca"))
	_indicator_piece(group, Vector3(0, 0.2, 0.085), Vector3(0.1, 0.03, 0.015), shed_indicator_mat)
	shed_lever = Node3D.new()
	group.add_child(shed_lever)
	shed_lever.position = Vector3(0, 0, 0.1)
	shed_lever.rotation.x = 0.82
	for sx in [-0.064, 0.064]:
		_box(shed_lever, Vector3(sx, 0.075, 0), Vector3(0.018, 0.15, 0.024), Color("909697"))
	_box(shed_lever, Vector3(0, 0.15, 0), Vector3(0.235, 0.055, 0.055), Color("ed7731"))


func _build_shed_lamp() -> void:
	_box(self, Vector3(6, 2.72, -47.5), Vector3(0.03, 0.5, 0.03), Color("2c2c2c"))
	var shade := MeshInstance3D.new()
	var shade_mesh := CylinderMesh.new()
	shade_mesh.top_radius = 0.05
	shade_mesh.bottom_radius = 0.22
	shade_mesh.height = 0.16
	shade_mesh.radial_segments = 12
	shade.mesh = shade_mesh
	var shade_mat := StandardMaterial3D.new()
	shade_mat.albedo_color = Color("334744")
	shade_mat.roughness = 0.55
	shade_mat.metallic = 0.2
	shade.material_override = shade_mat
	shade.position = Vector3(6, 2.44, -47.5)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)
	var bulb := MeshInstance3D.new()
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.075
	bulb_mesh.height = 0.15
	bulb_mesh.radial_segments = 12
	bulb_mesh.rings = 8
	bulb.mesh = bulb_mesh
	bulb.material_override = shed_bulb_mat
	bulb.position = Vector3(6, 2.32, -47.5)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bulb)
	shed_lamp_light = OmniLight3D.new()
	shed_lamp_light.name = "ShedLampLight"
	shed_lamp_light.position = Vector3(6, 2.22, -47.5)
	shed_lamp_light.light_color = Color(1.0, 0.74, 0.42)
	shed_lamp_light.light_energy = 1.35
	shed_lamp_light.omni_range = 8.0
	shed_lamp_light.omni_attenuation = 1.15
	shed_lamp_light.visible = false
	add_child(shed_lamp_light)


func _box(parent: Node3D, pos: Vector3, size: Vector3, tint := Color.WHITE) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	if tint == Color.WHITE:
		part.material_override = wood
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.72
		part.material_override = mat
	parent.add_child(part)
	part.position = pos
	return part


func _solid(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	add_child(body)
	body.position = pos


func _sign(pos: Vector3, caption: String) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 46
	label.pixel_size = 0.003
	label.modulate = Color("ffdc85")
	add_child(label)
	label.position = pos
	return label


func _make_pbr_mat(albedo_path: String, normal_path: String, tint: Color, rough: float, uv_scale: Vector3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	if ResourceLoader.exists(albedo_path):
		m.albedo_texture = load(albedo_path) as Texture2D
	if ResourceLoader.exists(normal_path):
		m.normal_enabled = true
		m.normal_texture = load(normal_path) as Texture2D
	m.uv1_triplanar = true
	m.uv1_scale = uv_scale
	return m


func _mat_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = pos
	part.rotation = rot
	parent.add_child(part)
	return part


func _build_pier() -> void:
	name = "laogu_shed"
	board = Vector3(5.15, terrain.get_height_at(5.15, -2) + 1.27, -2)
	# Legacy big text board kept hidden in v3_lifestyle (where commissions live on the home computer).
	_pier_board_group = Node3D.new()
	_pier_board_group.name = "LegacyPierBoard"
	add_child(_pier_board_group)
	_box(_pier_board_group, board - Vector3.UP * 0.6, Vector3(0.1, 1.5, 0.1))
	_box(_pier_board_group, board, Vector3(1.35, 0.59, 0.1))
	pier_sign = Label3D.new()
	pier_sign.text = "老顾来信\n栈桥棚屋"
	pier_sign.font_size = 46
	pier_sign.pixel_size = 0.003
	pier_sign.modulate = Color("ffdc85")
	pier_sign.position = board + Vector3.BACK * 0.06
	_pier_board_group.add_child(pier_sign)

	# Natural lakeside wayfinding lantern post at the pier entrance (replaces text billboard in v3).
	var timber := StandardMaterial3D.new()
	timber.albedo_color = Color(0.27, 0.20, 0.14)
	timber.roughness = 0.80
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.18, 0.19, 0.21)
	iron.roughness = 0.45
	iron.metallic = 0.65
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.38, 0.37, 0.35)
	stone.roughness = 0.90
	var roof_mat := _make_pbr_mat(
		"res://assets/textures/roof/albedo.jpg",
		"res://assets/textures/roof/nor_gl.jpg",
		Color(0.55, 0.54, 0.52),
		0.84,
		Vector3(0.45, 0.45, 0.45)
	)
	var wall_wood := _make_pbr_mat(
		"res://assets/textures/wood_planks/albedo.jpg",
		"res://assets/textures/wood_planks/nor_gl.jpg",
		Color(0.86, 0.77, 0.67),
		0.82,
		Vector3(0.5, 0.5, 0.5)
	)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.68, 0.80, 0.88, 0.26)
	glass_mat.roughness = 0.12
	glass_mat.metallic = 0.10

	var entry_y := terrain.get_height_at(4.55, -2.5)
	_mat_box(self, Vector3(4.55, entry_y + 0.95, -2.5), Vector3(0.14, 1.9, 0.14), timber)
	_mat_box(self, Vector3(4.82, entry_y + 1.78, -2.5), Vector3(0.46, 0.08, 0.08), timber)
	_mat_box(self, Vector3(4.98, entry_y + 1.62, -2.5), Vector3(0.16, 0.04, 0.16), iron)
	var entry_lamp := MeshInstance3D.new()
	var elm := CylinderMesh.new()
	elm.top_radius = 0.055
	elm.bottom_radius = 0.048
	elm.height = 0.14
	elm.radial_segments = 10
	entry_lamp.mesh = elm
	var el_mat := StandardMaterial3D.new()
	el_mat.albedo_color = Color(1.0, 0.85, 0.56)
	el_mat.emission_enabled = true
	el_mat.emission = Color(1.0, 0.74, 0.38)
	el_mat.emission_energy_multiplier = 2.0
	entry_lamp.material_override = el_mat
	entry_lamp.position = Vector3(4.98, entry_y + 1.52, -2.5)
	add_child(entry_lamp)

	# Pier battery stand & wooden pier planks
	_solid(PICKUP, Vector3(0.8, 1.44, 0.56))
	_mat_box(self, PICKUP, Vector3(0.8, 1.44, 0.56), timber)
	_solid(Vector3(6, -0.1, -23.5), Vector3(2.6, 0.2, 41))
	_solid(Vector3(6, -0.1, -47), Vector3(6.4, 0.2, 6.4))
	for i in 94:
		var z := -3.25 - i * 0.5
		_box(self, Vector3(6, -0.08, z), Vector3(2.6 if i < 82 else 6.4, 0.16, 0.493))
	for side: int in [-1, 1]:
		for i in 11:
			var post := Vector3(6 + side * 1.23, -0.7, -4 - i * 4)
			_mat_box(self, post, Vector3(0.14, 3.0, 0.14), timber)
			_box(self, post + Vector3.UP * 1.39, Vector3(0.16, 0.08, 0.16), Color("c9964c"))
		_mat_box(self, Vector3(6 + side * 1.23, 0.62, -24), Vector3(0.09, 0.09, 40), timber)

	# Lakeside cottage foundation skirt & corner timber columns
	_mat_box(self, Vector3(6.0, 0.10, -49.55), Vector3(5.36, 0.24, 0.24), stone)
	for side: int in [-1, 1]:
		var wx: float = 6.0 + side * 2.5
		_mat_box(self, Vector3(wx, 0.10, -47.0), Vector3(0.24, 0.24, 5.26), stone)
		# Solid collision for side walls
		_solid(Vector3(wx, 1.4, -47.0), Vector3(0.16, 2.8, 5.0))
		# Lower wainscot wall (y = 0.0 .. 1.05) and upper header (y = 2.35 .. 2.82)
		_mat_box(self, Vector3(wx, 0.525, -47.0), Vector3(0.15, 1.05, 5.0), wall_wood)
		_mat_box(self, Vector3(wx, 2.585, -47.0), Vector3(0.15, 0.47, 5.0), wall_wood)
		# Side wall segments flanking the large panoramic lakeside window (z = -48.35 .. -45.65)
		_mat_box(self, Vector3(wx, 1.70, -45.08), Vector3(0.15, 1.30, 1.15), wall_wood)
		_mat_box(self, Vector3(wx, 1.70, -48.92), Vector3(0.15, 1.30, 1.15), wall_wood)
		# Framed panoramic window with sill, mullion crossbars and reflective glass
		_mat_box(self, Vector3(wx, 1.06, -47.0), Vector3(0.24, 0.08, 2.82), timber)
		_mat_box(self, Vector3(wx, 2.34, -47.0), Vector3(0.22, 0.08, 2.82), timber)
		for wz: float in [-48.35, -47.0, -45.65]:
			_mat_box(self, Vector3(wx, 1.70, wz), Vector3(0.20, 1.28, 0.08), timber)
		_mat_box(self, Vector3(wx, 1.76, -47.0), Vector3(0.18, 0.06, 2.70), timber)
		var pane := _mat_box(self, Vector3(wx, 1.70, -47.0), Vector3(0.03, 1.22, 2.66), glass_mat)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Corner posts & front porch framing
		for z: float in [-44.5, -49.5]:
			_mat_box(self, Vector3(wx, 1.46, z), Vector3(0.24, 2.96, 0.24), timber)
		# Front partial flanking walls & entry doorway framing (leaves clean 2.4m wide lake-facing entrance)
		_solid(Vector3(6.0 + side * 1.88, 1.40, -44.5), Vector3(1.12, 2.80, 0.16))
		_mat_box(self, Vector3(6.0 + side * 1.88, 1.40, -44.5), Vector3(1.12, 2.80, 0.16), wall_wood)
		_mat_box(self, Vector3(6.0 + side * 1.26, 1.42, -44.5), Vector3(0.16, 2.84, 0.22), timber)
		# Diagonal eave brackets at the front porch
		_mat_box(self, Vector3(6.0 + side * 1.56, 2.46, -44.28), Vector3(0.10, 0.56, 0.10), timber, Vector3(0.0, 0.0, side * 0.72))

	# Back wall (solid with framed upper transom window so daylight enters cleanly)
	_solid(Vector3(6.0, 1.4, -49.5), Vector3(5.0, 2.8, 0.16))
	_mat_box(self, Vector3(6.0, 1.40, -49.5), Vector3(5.0, 2.80, 0.16), wall_wood)
	_mat_box(self, Vector3(6.0, 2.78, -44.5), Vector3(5.24, 0.26, 0.24), timber)

	# Fully sealed front & back gable triangles (eliminates the bright white gap under the roof!)
	for gz: float in [-44.5, -49.5]:
		for step in 5:
			var frac := float(step) / 5.0
			var span_w := lerpf(4.95, 0.85, frac)
			var gy := 2.91 + step * 0.165
			_mat_box(self, Vector3(6.0, gy, gz), Vector3(span_w, 0.18, 0.16), wall_wood)

	# Pitched shingled roof with overhang, ridge cap, fascia boards, and exposed rafters
	for side: int in [-1, 1]:
		_mat_box(
			self,
			Vector3(6.0 + side * 1.52, 3.24, -47.0),
			Vector3(3.38, 0.18, 6.20),
			roof_mat,
			Vector3(0.0, 0.0, -side * 0.30)
		)
		# Fascia trim along eaves
		_mat_box(self, Vector3(6.0 + side * 3.06, 2.72, -47.0), Vector3(0.08, 0.20, 6.24), timber)
		# Exposed decorative rafters under roof overhang
		for ri in 5:
			var rz := -49.6 + ri * 1.3
			_mat_box(self, Vector3(6.0 + side * 1.45, 3.10, rz), Vector3(3.15, 0.10, 0.10), timber, Vector3(0.0, 0.0, -side * 0.30))
	# Ridge beam & cap
	_mat_box(self, Vector3(6.0, 3.74, -47.0), Vector3(0.24, 0.14, 6.26), timber)

	# Subtle natural daylight fill inside the cottage so interior is readable even before power-on
	_shed_ambient_light = OmniLight3D.new()
	_shed_ambient_light.name = "ShedDaylightFill"
	_shed_ambient_light.position = Vector3(6.0, 2.35, -46.8)
	_shed_ambient_light.light_color = Color(0.80, 0.88, 0.96)
	_shed_ambient_light.light_energy = 0.52
	_shed_ambient_light.omni_range = 7.8
	_shed_ambient_light.omni_attenuation = 1.1
	_shed_ambient_light.shadow_enabled = false
	add_child(_shed_ambient_light)

	# Industrial battery stand (no floating text: steel rack + rubber pad + red/black copper terminals)
	_solid(SLOT - Vector3.UP * 0.36, Vector3(1.0, 0.72, 0.7))
	var bmount := _mat_box(self, SLOT - Vector3.UP * 0.36, Vector3(0.96, 0.68, 0.66), timber)
	bmount.name = "battery_mount"
	_mat_box(self, SLOT - Vector3.UP * 0.01, Vector3(1.02, 0.05, 0.72), iron)
	_box(self, SLOT + Vector3(-0.34, 0.05, -0.24), Vector3(0.07, 0.07, 0.07), Color("222528"))
	_box(self, SLOT + Vector3(0.34, 0.05, -0.24), Vector3(0.07, 0.07, 0.07), Color("b83828"))

	# Clipboard pinned neatly on the back wall (physical work sheet, no floating billboard text)
	_box(self, shed_board, Vector3(0.42, 0.55, 0.03), Color("e8dcc0"))
	_box(self, shed_board + Vector3(0, 0.24, 0.03), Vector3(0.1, 0.05, 0.05), Color("a63322"))
	_build_supply_box()
	_build_power_box()
	_build_shed_lamp()
	_build_inhabited_visuals()


func _apply_inhabited_visuals() -> void:
	if shed_inhabited_group != null:
		shed_inhabited_group.visible = visible and delivered()


func _build_inhabited_visuals() -> void:
	shed_inhabited_group = Node3D.new()
	shed_inhabited_group.name = "ShedInhabited"
	shed_inhabited_group.visible = false
	add_child(shed_inhabited_group)

	# Laogu figure standing inside the renovated shed, facing out toward the lake.
	_laogu_root = Node3D.new()
	_laogu_root.name = "LaoguFigure"
	_laogu_root.position = LAOGU_POS
	_laogu_root.rotation.y = -0.18
	shed_inhabited_group.add_child(_laogu_root)
	_laogu_root.add_child(GuModel.new().build())
	_laogu_lantern_light = OmniLight3D.new()
	_laogu_lantern_light.name = "LaoguLanternLight"
	_laogu_lantern_light.position = Vector3(0.42, 1.64, 0.71)
	_laogu_lantern_light.light_color = Color(1.0, 0.76, 0.42)
	_laogu_lantern_light.light_energy = 0.22
	_laogu_lantern_light.omni_range = 5.5
	_laogu_lantern_light.omni_attenuation = 1.5
	_laogu_lantern_light.shadow_enabled = false
	_laogu_root.add_child(_laogu_lantern_light)

	# Warm eave lantern at front-right corner for lived-in porch glow.
	var eave_pos := Vector3(7.55, 2.38, -44.62)
	_box(shed_inhabited_group, eave_pos + Vector3(0, 0.16, 0), Vector3(0.03, 0.24, 0.03), Color("2c2c2c"))
	_box(shed_inhabited_group, eave_pos + Vector3(0, 0.05, 0), Vector3(0.18, 0.04, 0.18), Color("3b3630"))
	var eave_glass := MeshInstance3D.new()
	var glass_mesh := CylinderMesh.new()
	glass_mesh.top_radius = 0.065
	glass_mesh.bottom_radius = 0.055
	glass_mesh.height = 0.14
	glass_mesh.radial_segments = 10
	eave_glass.mesh = glass_mesh
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(1.0, 0.84, 0.52)
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(1.0, 0.72, 0.36)
	glass_mat.emission_energy_multiplier = 2.6
	eave_glass.material_override = glass_mat
	eave_glass.position = eave_pos - Vector3(0, 0.04, 0)
	eave_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shed_inhabited_group.add_child(eave_glass)
	_laogu_eave_light = OmniLight3D.new()
	_laogu_eave_light.name = "LaoguEaveLight"
	_laogu_eave_light.position = eave_pos - Vector3(0, 0.12, 0.08)
	_laogu_eave_light.light_color = Color(1.0, 0.74, 0.38)
	_laogu_eave_light.light_energy = 1.2
	_laogu_eave_light.omni_range = 7.5
	_laogu_eave_light.omni_attenuation = 1.35
	_laogu_eave_light.shadow_enabled = false
	shed_inhabited_group.add_child(_laogu_eave_light)

	# Warm panoramic window glow panes when inhabited (matches the framed side windows y = 1.09..2.31)
	_laogu_window_mats.clear()
	for wx: float in [3.59, 8.41]:
		var pane := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.03, 1.18, 2.62)
		pane.mesh = box
		var wmat := StandardMaterial3D.new()
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.albedo_color = Color(1.0, 0.82, 0.52, 0.36)
		wmat.emission_enabled = true
		wmat.emission = Color(1.0, 0.72, 0.36)
		wmat.emission_energy_multiplier = 1.35
		wmat.roughness = 0.35
		pane.material_override = wmat
		pane.position = Vector3(wx, 1.70, -47.0)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shed_inhabited_group.add_child(pane)
		_laogu_window_mats.append(wmat)

	# Small lived-in tea stool & thermos tucked at the front-right corner.
	var stool_pos := Vector3(7.85, 0.0, -45.35)
	_box(shed_inhabited_group, stool_pos + Vector3(0, 0.22, 0), Vector3(0.42, 0.44, 0.42), Color("7d5c3b"))
	var thermos := MeshInstance3D.new()
	var tmesh := CylinderMesh.new()
	tmesh.top_radius = 0.048
	tmesh.bottom_radius = 0.052
	tmesh.height = 0.26
	tmesh.radial_segments = 10
	thermos.mesh = tmesh
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color("8f2d24")
	tmat.roughness = 0.42
	tmat.metallic = 0.25
	thermos.material_override = tmat
	thermos.position = stool_pos + Vector3(-0.07, 0.57, 0.0)
	shed_inhabited_group.add_child(thermos)
	var mug := MeshInstance3D.new()
	var mmesh := CylinderMesh.new()
	mmesh.top_radius = 0.042
	mmesh.bottom_radius = 0.038
	mmesh.height = 0.095
	mmesh.radial_segments = 10
	mug.mesh = mmesh
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color("ebe4d4")
	mmat.roughness = 0.35
	mug.material_override = mmat
	mug.position = stool_pos + Vector3(0.08, 0.49, 0.05)
	shed_inhabited_group.add_child(mug)


func _build_supply_box() -> void:
	shed_supply_node = Node3D.new()
	shed_supply_node.name = "shed_supply_box"
	shed_supply_node.position = SUPPLY_BOX
	add_child(shed_supply_node)
	# Realistic timber renovation supply chest with iron bands and brass clasp (no floating 3D label).
	_box(shed_supply_node, Vector3.ZERO, Vector3(0.68, 0.50, 0.50), Color("7b5a3a"))
	_box(shed_supply_node, Vector3(0, 0.27, 0), Vector3(0.72, 0.06, 0.54), Color("8f6b46"))
	for sx: float in [-0.26, 0.26]:
		_box(shed_supply_node, Vector3(sx, 0.02, 0.0), Vector3(0.05, 0.54, 0.54), Color("2f3336"))
	_box(shed_supply_node, Vector3(0.0, 0.22, 0.265), Vector3(0.11, 0.09, 0.03), Color("c49648"))
	shed_supply_node.visible = false


func _build_battery() -> void:
	battery.name = "old_battery"
	add_child(battery)
	battery.add_child(hands)
	var dark := Color("292d2b")
	_box(battery, Vector3.UP * 0.135, Vector3(0.53,0.27,0.29), Color("595840"))
	_box(battery, Vector3.UP * 0.27, Vector3(0.56,0.04,0.31), dark)
	for i in 6:
		_box(battery, Vector3(-0.125 + i * 0.05,0.294,0.06), Vector3(0.037,0.014,0.04), dark)
	var plate := Label3D.new()
	plate.text = "12 V   /   DC"
	plate.font_size = 36
	plate.pixel_size = 0.001
	plate.modulate = Color("322a1b")
	plate.outline_size = 0
	battery.add_child(plate)
	plate.position = Vector3(0,0.16,0.155)
	_box(battery, Vector3(0,0.16,0.148), Vector3(0.22,0.1,0.01), Color("d6a348"))
	for side in [-1,1]:
		_box(battery, Vector3(side*0.2,0.31,0), Vector3(0.067,0.05,0.067), Color("a63322") if side == 1 else dark)
		_box(battery, Vector3(side*0.17,0.135,0), Vector3(0.03,0.27,0.31), dark)
		_box(hands, Vector3(side*0.29,0.09,0.08), Vector3(0.092,0.13,0.19), Color("62452e"))
		_box(hands, Vector3(side*0.33,0.02,0.27), Vector3(0.13,0.16,0.31), Color("374438")).rotation.x = 0.38
