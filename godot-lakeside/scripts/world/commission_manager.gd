extends Node3D

const ID := "comm_01_laogu"
const SLOT := Vector3(6, 0.74, -48.6)
const PICKUP := Vector3(6.85, 0, -3.6)
var order: Dictionary
var state: Dictionary
var battery := Node3D.new()
var hands := Node3D.new()
var sheet := Label.new()
var board: Vector3
var player: PlayerController
var terrain: TerrainLake
var wood := StandardMaterial3D.new()


func setup(actor: PlayerController, land: TerrainLake, hud: CanvasLayer) -> void:
	player = actor
	terrain = land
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


func bind(progress: Dictionary) -> void:
	state = progress
	if active():
		var item: Variant = state.get(ID)
		if not item is Dictionary or item.get("phase") not in ["waiting", "held", "installed", "dropped"]:
			state[ID] = {"phase":"waiting"}
		elif item.phase == "dropped" and (not item.get("position") is Array or item.position.size() != 3):
			state[ID] = {"phase":"waiting"}
	_refresh_sheet()


func active() -> bool:
	return state.get("active", "") == ID


func phase() -> String:
	return state[ID].phase if active() else ""


func carrying() -> bool:
	return visible and phase() == "held"


func _refresh_sheet() -> void:
	var lines := PackedStringArray(["老顾   /   " + str(order.title), "", "必做  ·  本次先装蓄电池"])
	for task: Dictionary in order.required_tasks:
		lines.append(("✓  " if task.id == "install_battery" and phase() == "installed" else "□  ") + str(task.label))
	lines.append("\n加分  ·  老顾的讲究")
	for bonus: Dictionary in order.quirk_bonus:
		lines.append("·  " + str(bonus.label))
	lines.append("\n预付灯油 ×%d   粗布 ×%d" % [order.prepaid_materials.fuel, order.prepaid_materials.cloth])
	sheet.text = "\n".join(lines)


func on_pier(x: float, z: float) -> bool:
	return visible and z >= -49.75 and z <= -3.0 and absf(x - 6) <= (2.65 if z <= -44.3 else 1.12)


func sync(enabled: bool, playing: bool) -> void:
	if visible != enabled:
		visible = enabled
		process_mode = PROCESS_MODE_INHERIT if enabled else PROCESS_MODE_DISABLED
	player.heavy_load = carrying()
	sheet.visible = enabled and playing and not carrying() and player.is_pointer_locked and _aim(board, 3.1)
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
	if phase() == "installed" and _aim(SLOT, 2.45):
		return "蓄电池已安装"
	if _aim(board, 3.1):
		return "查看老顾工单" if active() else "接下老顾的委托"
	return ""


func interact(inventory: Dictionary, flags: Dictionary) -> String:
	if not active():
		state.active = ID
		state[ID] = {"phase":"waiting"}
		flags.lamp_oil = int(flags.get("lamp_oil", 0)) + int(order.prepaid_materials.fuel)
		inventory.rough_fabric = int(inventory.get("rough_fabric", 0)) + int(order.prepaid_materials.cloth)
		_refresh_sheet()
		return "已接单 · 预付已收下，蓄电池在桥头"
	if carrying():
		if _aim(SLOT, 2.45):
			state[ID] = {"phase":"installed", "install_battery":true}
			_refresh_sheet()
			return "老顾的棚屋 · 蓄电池已安装"
		if not player.is_on_floor():
			return "落地后再放下"
		var p := player.global_position
		state[ID] = {"phase":"dropped", "position":[p.x, p.y, p.z]}
		return "已放在脚边 · 低头可再抱起"
	if phase() != "installed" and _aim(battery.position + Vector3.UP * 0.16, 2.65):
		state[ID] = {"phase":"held"}
		return "双手搬运中 · 手电已收起"
	return "蓄电池已安装" if phase() == "installed" else "沿木栈桥把蓄电池送到棚屋"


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
