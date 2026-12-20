extends Node3D

signal progress_changed
signal shed_powered_on

const ID := "comm_01_laogu"
const PropsCarryScript := preload("res://scripts/world/props_carry.gd")
const CleaningScript := preload("res://scripts/world/cleaning_decal.gd")
const RepairScript := preload("res://scripts/world/repair_spot.gd")
const PaintScript := preload("res://scripts/world/paint_strip.gd")
const SLOT := Vector3(6, 0.74, -48.6)
const PICKUP := Vector3(6.85, 0, -3.6)
const POWER_BOX := Vector3(4.75, 1.45, -49.38)
var order: Dictionary
var state: Dictionary
var battery := Node3D.new()
var hands := Node3D.new()
var sheet := Label.new()
var board: Vector3
var player: PlayerController
var terrain: TerrainLake
var wood := StandardMaterial3D.new()
var shed_props: PropsCarry
var shed_cleaning: CleaningDecal
var shed_repairs: RepairScript
var shed_paint: PaintScript
var hud_ref
var shed_board := Vector3(7.25, 2.05, -49.38)
var shed_lamp_light: OmniLight3D
var shed_bulb_mat := StandardMaterial3D.new()
var shed_indicator_mat := StandardMaterial3D.new()
var shed_lever: Node3D
var _task_done := {}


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
	_build_battery()
	_build_shed_systems()
	hud.add_child(sheet)
	sheet.position = Vector2(24, 104)
	sheet.add_theme_font_size_override("font_size", 17)
	sheet.add_theme_color_override("font_color", Color("ffedc8"))
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("142626f5")
	paper.set_content_margin_all(16)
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
			hud_ref.show_toast("棚屋污渍清理已过九成 · 剩余的自动冲净"))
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
	_apply_shed_state()
	_task_done = _compute_task_done()
	_refresh_sheet()


func _default_shed() -> Dictionary:
	return {"trash": [], "grime": [], "repairs": {}, "paint": [], "wall_color": "", "power_on": false}


func _shed() -> Dictionary:
	if not active():
		return _default_shed()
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
	return s


func _apply_shed_state() -> void:
	if shed_props == null or shed_cleaning == null or shed_repairs == null or shed_paint == null:
		return
	var s := _shed()
	shed_props.apply_saved_binned(s.get("trash", []))
	shed_cleaning.apply_saved_cleaned(s.get("grime", []))
	shed_repairs.apply_saved_steps(s.get("repairs", {}))
	shed_paint.apply_saved_colors(s.get("paint", []))
	_apply_power_visuals()


func _compute_task_done() -> Dictionary:
	var done := {
		"clear_all": false,
		"clean_floor": false,
		"seal_all": false,
		"paint_wall": false,
		"install_battery": phase() == "installed",
		"power_on": false,
	}
	if active() and shed_props != null and shed_cleaning != null and shed_repairs != null and shed_paint != null:
		done.clear_all = shed_props.get_remaining_count() == 0
		done.clean_floor = shed_cleaning.get_ratio() >= CleaningDecal.CHAIN_RATIO
		done.seal_all = shed_repairs.all_done()
		done.paint_wall = shed_paint.all_painted()
		done.power_on = bool(_shed().get("power_on", false))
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
		"clear_all": "清空所有垃圾",
		"seal_all": "封补完成 · 棚屋已封好",
		"paint_wall": "室内墙面翻新完成",
		"power_on": "通电亮灯 · 棚屋的灯亮起来了",
	}
	for task_id: String in labels.keys():
		if bool(done.get(task_id, false)) and not bool(_task_done.get(task_id, false)) and hud_ref != null:
			hud_ref.show_toast("工单进度 · " + labels[task_id] + " ✓")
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
	if active():
		var item: Variant = state.get(ID)
		var shed_data: Variant = item.get("shed") if item is Dictionary else null
		if not item is Dictionary or item.get("phase") not in ["waiting", "held", "installed", "dropped"]:
			state[ID] = {"phase":"waiting"}
			if shed_data is Dictionary:
				state[ID].shed = shed_data
		elif item.phase == "dropped" and (not item.get("position") is Array or item.position.size() != 3):
			state[ID] = {"phase":"waiting"}
			if shed_data is Dictionary:
				state[ID].shed = shed_data
	_apply_shed_state()
	_task_done = _compute_task_done()
	_refresh_sheet()


func active() -> bool:
	return state.get("active", "") == ID


func phase() -> String:
	return state[ID].phase if active() else ""


func carrying() -> bool:
	return visible and phase() == "held"


func _refresh_sheet() -> void:
	var done := _compute_task_done()
	var done_count := 0
	for task_id: String in ["clear_all", "clean_floor", "seal_all", "paint_wall", "install_battery", "power_on"]:
		if bool(done.get(task_id, false)):
			done_count += 1
	var lines := PackedStringArray(["老顾   /   " + str(order.title), "", "必做  ·  棚屋翻新进行中（已勾 %d 项）" % done_count])
	for task: Dictionary in order.required_tasks:
		lines.append(("✓  " if bool(done.get(str(task.id), false)) else "□  ") + str(task.label))
	var wall_color := str(_shed().get("wall_color", ""))
	if wall_color != "" and shed_paint != null and shed_paint.COLORS.has(wall_color):
		lines.append("墙色  ·  " + str(shed_paint.COLORS[wall_color][0]))
	lines.append("\n加分  ·  老顾的讲究")
	for bonus: Dictionary in order.quirk_bonus:
		lines.append("·  " + str(bonus.label))
	lines.append("\n预付灯油 ×%d   粗布 ×%d" % [order.prepaid_materials.fuel, order.prepaid_materials.cloth])
	sheet.text = "\n".join(lines)


func on_pier(x: float, z: float) -> bool:
	return visible and z >= -49.75 and z <= -3.0 and absf(x - 6) <= (2.65 if z <= -44.3 else 1.12)


func on_shed_platform(x: float, z: float) -> bool:
	return visible and x >= 3.0 and x <= 9.0 and z >= -50.0 and z <= -44.0


func sync(enabled: bool, playing: bool) -> void:
	if visible != enabled:
		visible = enabled
		process_mode = PROCESS_MODE_INHERIT if enabled else PROCESS_MODE_DISABLED
	player.heavy_load = carrying()
	sheet.visible = enabled and playing and not carrying() and player.is_pointer_locked and (_aim(board, 3.1) or _aim(shed_board, 3.2))
	battery.visible = enabled and active()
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


func prompt() -> String:
	if not visible:
		return ""
	if carrying():
		return "装入电池座" if _aim(SLOT, 2.45) else "放下蓄电池 · 双手占用 · 沿栈桥到棚屋"
	if active() and phase() != "installed" and _aim(battery.position + Vector3.UP * 0.16, 2.65):
		return "双手抱起旧蓄电池"
	if active() and _aim(POWER_BOX, 2.6):
		if powered():
			return "棚屋已通电 · 灯正亮着"
		if phase() == "installed":
			return "拉闸通电 · 棚屋电箱"
		return "电箱没电 · 先把蓄电池装进来"
	if phase() == "installed" and _aim(SLOT, 2.45):
		return "蓄电池已安装"
	if active() and _aim(shed_board, 3.2):
		return "查看老顾工单"
	if _aim(board, 3.1):
		return "查看老顾工单" if active() else "接下老顾的委托"
	return ""


func interact(inventory: Dictionary, flags: Dictionary) -> String:
	if not active():
		state.active = ID
		state[ID] = {"phase":"waiting", "shed": _default_shed()}
		flags.lamp_oil = int(flags.get("lamp_oil", 0)) + int(order.prepaid_materials.fuel)
		inventory.rough_fabric = int(inventory.get("rough_fabric", 0)) + int(order.prepaid_materials.cloth)
		_apply_shed_state()
		_task_done = _compute_task_done()
		_refresh_sheet()
		return "已接单 · 预付已收下，蓄电池在桥头"
	if carrying():
		if _aim(SLOT, 2.45):
			var entry: Dictionary = (state[ID] as Dictionary).duplicate(true)
			entry.phase = "installed"
			entry.install_battery = true
			state[ID] = entry
			_check_task_toasts()
			return "老顾的棚屋 · 蓄电池已安装"
		if not player.is_on_floor():
			return "落地后再放下"
		var p := player.global_position
		var dropped_entry: Dictionary = (state[ID] as Dictionary).duplicate(true)
		dropped_entry.phase = "dropped"
		dropped_entry.position = [p.x, p.y, p.z]
		state[ID] = dropped_entry
		return "已放在脚边 · 低头可再抱起"
	if phase() != "installed" and _aim(battery.position + Vector3.UP * 0.16, 2.65):
		var held_entry: Dictionary = (state[ID] as Dictionary).duplicate(true)
		held_entry.phase = "held"
		held_entry.erase("position")
		state[ID] = held_entry
		return "双手搬运中 · 手电已收起"
	if active() and _aim(POWER_BOX, 2.6):
		if powered():
			return "棚屋已通电 · 灯正亮着"
		if phase() != "installed":
			return "拉下电闸没动静 · 蓄电池还没装上"
		var ps := _shed()
		ps["power_on"] = true
		_apply_power_visuals(true)
		_check_task_toasts()
		shed_powered_on.emit()
		progress_changed.emit()
		return "棚屋通电了 · 暖灯亮起来，湖对岸也能看见"
	if active() and _aim(shed_board, 3.2):
		_refresh_sheet()
		return "老顾工单 · 做到哪项勾哪项，墙色记在工单上"
	return "蓄电池已安装" if phase() == "installed" else "沿木栈桥把蓄电池送到棚屋"


func powered() -> bool:
	return active() and bool(_shed().get("power_on", false))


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


func _sign(pos: Vector3, caption: String) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 46
	label.pixel_size = 0.003
	label.modulate = Color("ffdc85")
	add_child(label)
	label.position = pos


func _build_pier() -> void:
	name = "laogu_shed"
	board = Vector3(5.15, terrain.get_height_at(5.15, -2) + 1.27, -2)
	_box(self, board - Vector3.UP * 0.6, Vector3(0.1, 1.5, 0.1))
	_box(self, board, Vector3(1.35, 0.59, 0.1))
	_sign(board + Vector3.BACK * 0.06, "老顾来信\n栈桥棚屋  →")
	_solid(PICKUP, Vector3(0.8,1.44,0.56))
	_box(self, PICKUP, Vector3(0.8,1.44,0.56))
	_solid(Vector3(6,-0.1,-23.5), Vector3(2.6,0.2,41))
	_solid(Vector3(6,-0.1,-47), Vector3(6,0.2,6))
	for i in 94:
		var z := -3.25 - i * 0.5
		_box(self, Vector3(6,-0.08,z), Vector3(2.6 if i < 82 else 6.0,0.16,0.493))
	for side in [-1,1]:
		for i in 11:
			var post := Vector3(6 + side * 1.23,-0.7,-4 - i * 4)
			_box(self, post, Vector3(0.14,3,0.14))
			_box(self, post + Vector3.UP * 1.39, Vector3(0.15,0.1,0.15), Color("dba04e"))
		_box(self, Vector3(6 + side * 1.23,0.62,-24), Vector3(0.09,0.1,40))
		var wall := Vector3(6 + side * 2.5,1.4,-47)
		_solid(wall, Vector3(0.14,2.8,5))
		for i in 10:
			if i != 6:
				_box(self, wall + Vector3.UP * (i * 0.28 - 1.26), Vector3(0.14,0.27,5))
		for z in [-44.5,-49.5]:
			_box(self, Vector3(wall.x,1.45,z), Vector3(0.23,3,0.23))
		_box(self, Vector3(6 + side * 1.42,3.15,-47), Vector3(3.05,0.19,5.8)).rotation.z = -side * 0.26
	_solid(Vector3(6,1.4,-49.5), Vector3(5,2.8,0.15))
	for i in 10:
		_box(self, Vector3(6,0.14+i*0.28,-49.5), Vector3(5,0.27,0.15)).rotation.z = 0.04 if i == 7 else 0.0
	_box(self, Vector3(4.6,1.5,-49.3), Vector3(0.19,2.7,0.1)).rotation.z = -0.46
	_box(self, Vector3(6,2.77,-44.5), Vector3(5,0.4,0.2))
	_sign(Vector3(6,2.76,-44.38), "老 顾   /   旧 木 栈 桥")
	_solid(SLOT - Vector3.UP * 0.36, Vector3(1,0.72,0.7))
	_box(self, SLOT - Vector3.UP * 0.36, Vector3(1,0.72,0.7)).name = "battery_mount"
	_box(self, SLOT, Vector3(1.04,0.04,0.74), Color("d19635"))
	_sign(SLOT + Vector3(0,0.81,-0.8), "蓄电池  ↓")
	_box(self, shed_board, Vector3(0.42, 0.55, 0.03), Color("e8dcc0"))
	_box(self, shed_board + Vector3(0, 0.24, 0.03), Vector3(0.1, 0.05, 0.05), Color("a63322"))
	_build_power_box()
	_build_shed_lamp()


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
