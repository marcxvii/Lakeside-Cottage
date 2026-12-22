class_name SliceCabin
extends Node3D

# Cabin dimensions: 6.0m wide (X: -3..3) x 5.0m deep (Z: -2.5..2.5), lake faces -Z
const FLOOR_Y := 0.42
const WALL_H := 2.80
const WALL_TOP_Y := FLOOR_Y + WALL_H # 3.22
const RIDGE_Y := 4.72
const WALL_T := 0.16
const HALF_W := 3.0
const HALF_D := 2.5

# Door opening on North wall (facing lake -Z)
const DOOR_X0 := 1.25
const DOOR_X1 := 2.25
const DOOR_H := 2.12

# Wide panoramic window on North wall
const WIN_X0 := -2.25
const WIN_X1 := 0.78
const WIN_Y0 := 1.04
const WIN_Y1 := 2.76

var door_pivot: Node3D
var door_open: bool = false
var _door_angle_cur: float = 0.0

var lamp_on: bool = true
var _lamp_light: OmniLight3D
var _lamp_shade_mat: ShaderMaterial

var _fire_light: OmniLight3D
var _fire_flicker_t: float = 0.0

var _porch_lights: Array[OmniLight3D] = []
var _window_glow_mats: Array[ShaderMaterial] = []
var _registered_mats: Array[ShaderMaterial] = []

# Test renovation wall states: 0 dirty -> 1 clean -> 2 sage -> 3 lake mist -> 4 warm white -> 0 dirty
var test_wall_state: int = 0
var _test_wall_mat: ShaderMaterial

var _stylized_shader: Shader = preload("res://style_slice/shaders/stylized_surface.gdshader")


func _ready() -> void:
	_build_foundation_and_porch()
	_build_walls_and_openings()
	_build_roof_and_beams()
	_build_fireplace_and_chimney()
	_build_interior_props()
	_build_test_wall()
	_build_porch_lanterns()
	_build_warm_window_spill()


func get_registered_fog_materials() -> Array[ShaderMaterial]:
	return _registered_mats


func get_porch_lights() -> Array[OmniLight3D]:
	return _porch_lights


func get_window_glow_materials() -> Array[ShaderMaterial]:
	return _window_glow_mats


func is_inside_cabin(world_pos: Vector3) -> bool:
	return (
		world_pos.x > -HALF_W + 0.08
		and world_pos.x < HALF_W - 0.08
		and world_pos.z > -HALF_D + 0.08
		and world_pos.z < HALF_D - 0.08
		and world_pos.y >= FLOOR_Y - 0.25
		and world_pos.y <= RIDGE_Y + 0.3
	)


func is_on_wood(world_pos: Vector3) -> bool:
	# Interior floor, front porch deck, or front steps
	if world_pos.x >= -HALF_W - 0.45 and world_pos.x <= HALF_W + 0.45 and world_pos.z >= -4.85 and world_pos.z <= HALF_D + 0.25:
		return true
	return false


func toggle_door() -> void:
	door_open = not door_open


func toggle_lamp() -> void:
	lamp_on = not lamp_on
	if _lamp_light != null:
		_lamp_light.visible = lamp_on
	if _lamp_shade_mat != null:
		_lamp_shade_mat.set_shader_parameter("emission_energy", 1.05 if lamp_on else 0.0)


func cycle_test_wall() -> void:
	test_wall_state = (test_wall_state + 1) % 5
	_apply_test_wall_state()


func get_interact_prompt(interact_type: String) -> String:
	match interact_type:
		"door":
			return "E 关门" if door_open else "E 开门"
		"lamp":
			return "E 关灯" if lamp_on else "E 开灯"
		"test_wall":
			match test_wall_state:
				0:
					return "E 清理污渍"
				1:
					return "E 刷鼠尾草灰绿"
				2:
					return "E 刷湖雾蓝"
				3:
					return "E 刷暖米白"
				_:
					return "E 还原脏污测试"
	return ""


func _apply_test_wall_state() -> void:
	if _test_wall_mat == null:
		return
	match test_wall_state:
		0:
			_test_wall_mat.set_shader_parameter("albedo_color", StylePalette.WALL_CREAM)
			_test_wall_mat.set_shader_parameter("secondary_tint", Color(0.81, 0.77, 0.70, 1.0))
			_test_wall_mat.set_shader_parameter("dirty_amount", 0.92)
		1:
			_test_wall_mat.set_shader_parameter("albedo_color", StylePalette.WALL_CREAM)
			_test_wall_mat.set_shader_parameter("secondary_tint", Color(0.83, 0.79, 0.73, 1.0))
			_test_wall_mat.set_shader_parameter("dirty_amount", 0.0)
		2:
			_test_wall_mat.set_shader_parameter("albedo_color", StylePalette.PAINT_SAGE)
			_test_wall_mat.set_shader_parameter("secondary_tint", Color(0.73, 0.78, 0.72, 1.0))
			_test_wall_mat.set_shader_parameter("dirty_amount", 0.0)
		3:
			_test_wall_mat.set_shader_parameter("albedo_color", StylePalette.PAINT_LAKE_MIST)
			_test_wall_mat.set_shader_parameter("secondary_tint", Color(0.49, 0.57, 0.63, 1.0))
			_test_wall_mat.set_shader_parameter("dirty_amount", 0.0)
		4:
			_test_wall_mat.set_shader_parameter("albedo_color", StylePalette.PAINT_WARM_WHITE)
			_test_wall_mat.set_shader_parameter("secondary_tint", Color(0.82, 0.78, 0.72, 1.0))
			_test_wall_mat.set_shader_parameter("dirty_amount", 0.0)


func _make_mat(
	base: Color,
	secondary: Color,
	rough: float = 0.85,
	grain_scale: float = 2.4,
	grain_strength: float = 0.075,
	stretch_y: float = 1.0,
	fog_bias: float = 1.0,
	emissive: Color = Color(0.0, 0.0, 0.0, 1.0),
	emissive_energy: float = 0.0
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _stylized_shader
	m.set_shader_parameter("albedo_color", base)
	m.set_shader_parameter("secondary_tint", secondary)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("grain_scale", grain_scale)
	m.set_shader_parameter("grain_strength", grain_strength)
	m.set_shader_parameter("stretch_y", stretch_y)
	m.set_shader_parameter("fog_bias", fog_bias)
	m.set_shader_parameter("emission_color", Vector3(emissive.r, emissive.g, emissive.b))
	m.set_shader_parameter("emission_energy", emissive_energy)
	_registered_mats.append(m)
	return m


func _add_box(
	parent: Node3D,
	box_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	collide: bool = true,
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
	return mi


func _mark_interactable(node: MeshInstance3D, interact_type: String) -> void:
	var body := node.get_node_or_null("StaticBody3D") as StaticBody3D
	if body == null:
		for child in node.get_children():
			if child is StaticBody3D:
				body = child as StaticBody3D
				break
	if body == null:
		body = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		var bmesh := node.mesh as BoxMesh
		shape.size = bmesh.size if bmesh != null else Vector3(0.5, 0.5, 0.5)
		cs.shape = shape
		body.add_child(cs)
		node.add_child(body)
	body.add_to_group("interactable")
	body.set_meta("interact_type", interact_type)


func _build_foundation_and_porch() -> void:
	var walnut_dark := _make_mat(StylePalette.CABIN_WALNUT.darkened(0.24), StylePalette.CABIN_WALNUT.darkened(0.35), 0.90, 2.2, 0.08)
	var walnut := _make_mat(StylePalette.CABIN_WALNUT, StylePalette.CABIN_WALNUT.darkened(0.16), 0.86, 2.4, 0.085)
	var oak_floor := _make_mat(StylePalette.FLOOR_OAK, StylePalette.FLOOR_OAK.darkened(0.14), 0.78, 3.2, 0.09, 0.5)
	var stone_mat := _make_mat(StylePalette.SHORE_ROCK, StylePalette.SHORE_ROCK.darkened(0.18), 0.92, 1.8, 0.095)

	# Solid stone foundation skirt so cabin never floats over terrain edge
	_add_box(self, "Foundation", Vector3(6.48, 0.88, 5.44), Vector3(0.0, -0.04, 0.0), stone_mat, true)
	# Interior oak floor slab (top at FLOOR_Y = 0.42)
	_add_box(self, "InteriorFloor", Vector3(6.16, 0.14, 5.16), Vector3(0.0, FLOOR_Y - 0.07, 0.0), oak_floor, true)

	# Subtle floorboard joint strips for tactile interior silhouette
	for i in range(-6, 7):
		var bx := float(i) * 0.46
		_add_box(self, "FloorSeam_%d" % i, Vector3(0.014, 0.008, 4.95), Vector3(bx, FLOOR_Y + 0.002, 0.0), walnut_dark, false)

	# Front porch deck facing lake (-Z)
	_add_box(self, "PorchDeck", Vector3(6.50, 0.14, 1.95), Vector3(0.0, 0.30, -3.50), walnut, true)
	# Porch support piers reaching into ground
	for px in [-3.05, -1.0, 1.0, 3.05]:
		_add_box(self, "PorchPier_%.1f" % px, Vector3(0.24, 0.90, 0.24), Vector3(px, -0.18, -4.32), stone_mat, true)

	# Porch vertical posts rising to porch eaves
	for px in [-3.02, -0.35, 1.05, 2.45, 3.02]:
		_add_box(self, "PorchPost_%.2f" % px, Vector3(0.14, 2.48, 0.14), Vector3(px, 1.60, -4.32), walnut_dark, true)

	# Horizontal porch railings (gap in front of door x in [1.05, 2.45])
	_add_box(self, "RailFrontTop_L", Vector3(4.06, 0.07, 0.09), Vector3(-1.00, 1.24, -4.32), walnut, true)
	_add_box(self, "RailFrontMid_L", Vector3(4.06, 0.05, 0.06), Vector3(-1.00, 0.80, -4.32), walnut, false)
	_add_box(self, "RailFrontTop_R", Vector3(0.58, 0.07, 0.09), Vector3(2.74, 1.24, -4.32), walnut, true)
	_add_box(self, "RailFrontMid_R", Vector3(0.58, 0.05, 0.06), Vector3(2.74, 0.80, -4.32), walnut, false)
	# Side railings
	for sx in [-3.02, 3.02]:
		_add_box(self, "RailSideTop_%.1f" % sx, Vector3(0.09, 0.07, 1.82), Vector3(sx, 1.24, -3.42), walnut, true)
		_add_box(self, "RailSideMid_%.1f" % sx, Vector3(0.06, 0.05, 1.82), Vector3(sx, 0.80, -3.42), walnut, false)

	# Porch balusters
	for bx_i in range(0, 13):
		var x := -2.85 + float(bx_i) * 0.31
		if x > 0.96 and x < 2.52:
			continue
		_add_box(self, "Baluster_%d" % bx_i, Vector3(0.04, 0.84, 0.04), Vector3(x, 0.80, -4.32), walnut_dark, false)

	# Porch steps aligned with front door opening (x = 1.75)
	_add_box(self, "StepTop", Vector3(1.42, 0.14, 0.36), Vector3(1.75, 0.18, -4.62), walnut, true)
	_add_box(self, "StepLow", Vector3(1.50, 0.18, 0.42), Vector3(1.75, 0.03, -4.96), walnut_dark, true)


func _build_walls_and_openings() -> void:
	var ext_wood := _make_mat(StylePalette.CABIN_WALNUT, StylePalette.CABIN_WALNUT.darkened(0.18), 0.87, 2.2, 0.085, 0.35)
	var trim_wood := _make_mat(StylePalette.CABIN_WALNUT.darkened(0.26), StylePalette.CABIN_WALNUT.darkened(0.36), 0.84, 2.6, 0.07)
	var int_wall := _make_mat(StylePalette.WALL_CREAM, Color(0.82, 0.78, 0.71, 1.0), 0.90, 1.8, 0.045)
	var half_t := WALL_T * 0.5

	# Exterior/Interior paired walls around openings on North wall (z = -2.5)
	# Helper adds thin outer walnut siding + inner cream plaster so interior feels warm & bright
	var add_wall_seg := func(wname: String, w: float, h: float, cx: float, cy: float, cz: float, along_x: bool) -> void:
		if along_x:
			_add_box(self, wname + "_Ext", Vector3(w, h, half_t), Vector3(cx, cy, cz - half_t * 0.5 * (-1.0 if cz > 0.0 else 1.0)), ext_wood, true)
			_add_box(self, wname + "_Int", Vector3(w, h, half_t), Vector3(cx, cy, cz + half_t * 0.5 * (-1.0 if cz > 0.0 else 1.0)), int_wall, true)
		else:
			_add_box(self, wname + "_Ext", Vector3(half_t, h, w), Vector3(cx - half_t * 0.5 * (-1.0 if cx > 0.0 else 1.0), cy, cz), ext_wood, true)
			_add_box(self, wname + "_Int", Vector3(half_t, h, w), Vector3(cx + half_t * 0.5 * (-1.0 if cx > 0.0 else 1.0), cy, cz), int_wall, true)

	# North wall segments (leaving wide window [-2.25..0.78, 1.04..2.76] and door [1.25..2.25, 0.42..2.54])
	add_wall_seg.call("NorthLeft", (-2.25) - (-HALF_W - 0.08), WALL_H, -2.665, FLOOR_Y + WALL_H * 0.5, -HALF_D, true)
	add_wall_seg.call("NorthMid", DOOR_X0 - WIN_X1, WALL_H, (DOOR_X0 + WIN_X1) * 0.5, FLOOR_Y + WALL_H * 0.5, -HALF_D, true)
	add_wall_seg.call("NorthRight", (HALF_W + 0.08) - DOOR_X1, WALL_H, (HALF_W + 0.08 + DOOR_X1) * 0.5, FLOOR_Y + WALL_H * 0.5, -HALF_D, true)
	# Under window
	add_wall_seg.call("NorthWinLow", WIN_X1 - WIN_X0, WIN_Y0 - FLOOR_Y, (WIN_X0 + WIN_X1) * 0.5, (WIN_Y0 + FLOOR_Y) * 0.5, -HALF_D, true)
	# Above window
	add_wall_seg.call("NorthWinTop", WIN_X1 - WIN_X0, WALL_TOP_Y - WIN_Y1, (WIN_X0 + WIN_X1) * 0.5, (WALL_TOP_Y + WIN_Y1) * 0.5, -HALF_D, true)
	# Above door
	var door_top_y := FLOOR_Y + DOOR_H
	add_wall_seg.call("NorthDoorTop", DOOR_X1 - DOOR_X0, WALL_TOP_Y - door_top_y, (DOOR_X0 + DOOR_X1) * 0.5, (WALL_TOP_Y + door_top_y) * 0.5, -HALF_D, true)

	# South wall (+Z)
	add_wall_seg.call("SouthFull", HALF_W * 2.0 + 0.16, WALL_H, 0.0, FLOOR_Y + WALL_H * 0.5, HALF_D, true)
	# West wall (-X)
	add_wall_seg.call("WestFull", HALF_D * 2.0 + 0.16, WALL_H, -HALF_W, FLOOR_Y + WALL_H * 0.5, 0.0, false)
	# East wall (+X)
	add_wall_seg.call("EastFull", HALF_D * 2.0 + 0.16, WALL_H, HALF_W, FLOOR_Y + WALL_H * 0.5, 0.0, false)

	# Exterior corner log/timber posts for rich silhouette
	for cx in [-HALF_W - 0.06, HALF_W + 0.06]:
		for cz in [-HALF_D - 0.06, HALF_D + 0.06]:
			_add_box(self, "CornerPost_%.1f_%.1f" % [cx, cz], Vector3(0.22, WALL_H + 0.18, 0.22), Vector3(cx, FLOOR_Y + WALL_H * 0.5, cz), trim_wood, false)

	# Gable triangles (West and East peak walls rising to RIDGE_Y)
	for sx in [-1.0, 1.0]:
		var gx: float = sx * (HALF_W + 0.02)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p_l := Vector3(0.0, WALL_TOP_Y, HALF_D + 0.08)
		var p_r := Vector3(0.0, WALL_TOP_Y, -HALF_D - 0.08)
		var p_t := Vector3(0.0, RIDGE_Y, 0.0)
		if sx > 0.0:
			st.set_normal(Vector3.RIGHT)
			st.add_vertex(p_r)
			st.add_vertex(p_t)
			st.add_vertex(p_l)
		else:
			st.set_normal(Vector3.LEFT)
			st.add_vertex(p_l)
			st.add_vertex(p_t)
			st.add_vertex(p_r)
		var gable_mesh := st.commit()
		var gm := MeshInstance3D.new()
		gm.name = "GableExt_%s" % ("E" if sx > 0.0 else "W")
		gm.mesh = gable_mesh
		gm.material_override = ext_wood
		gm.position = Vector3(gx, 0.0, 0.0)
		add_child(gm)
		# Interior gable face
		var st_in := SurfaceTool.new()
		st_in.begin(Mesh.PRIMITIVE_TRIANGLES)
		if sx > 0.0:
			st_in.set_normal(Vector3.LEFT)
			st_in.add_vertex(p_l)
			st_in.add_vertex(p_t)
			st_in.add_vertex(p_r)
		else:
			st_in.set_normal(Vector3.RIGHT)
			st_in.add_vertex(p_r)
			st_in.add_vertex(p_t)
			st_in.add_vertex(p_l)
		var gm_in := MeshInstance3D.new()
		gm_in.name = "GableInt_%s" % ("E" if sx > 0.0 else "W")
		gm_in.mesh = st_in.commit()
		gm_in.material_override = int_wall
		gm_in.position = Vector3(sx * (HALF_W - 0.08), 0.0, 0.0)
		add_child(gm_in)

	# Interior baseboards around perimeter (crisp grounding silhouette)
	_add_box(self, "Baseboard_S", Vector3(5.90, 0.14, 0.04), Vector3(0.0, FLOOR_Y + 0.07, HALF_D - 0.10), trim_wood, false)
	_add_box(self, "Baseboard_W", Vector3(0.04, 0.14, 4.90), Vector3(-HALF_W + 0.10, FLOOR_Y + 0.07, 0.0), trim_wood, false)
	_add_box(self, "Baseboard_E", Vector3(0.04, 0.14, 4.90), Vector3(HALF_W - 0.10, FLOOR_Y + 0.07, 0.0), trim_wood, false)
	_add_box(self, "Baseboard_NL", Vector3(4.15, 0.14, 0.04), Vector3(-0.88, FLOOR_Y + 0.07, -HALF_D + 0.10), trim_wood, false)
	_add_box(self, "Baseboard_NR", Vector3(0.70, 0.14, 0.04), Vector3(2.60, FLOOR_Y + 0.07, -HALF_D + 0.10), trim_wood, false)

	# Panoramic lake window frame, deep sill, and 3x2 wooden mullions
	var win_cx := (WIN_X0 + WIN_X1) * 0.5
	var win_cy := (WIN_Y0 + WIN_Y1) * 0.5
	var win_w := WIN_X1 - WIN_X0
	var win_h := WIN_Y1 - WIN_Y0
	_add_box(self, "WinSill", Vector3(win_w + 0.24, 0.07, 0.30), Vector3(win_cx, WIN_Y0 + 0.01, -HALF_D + 0.03), trim_wood, true)
	_add_box(self, "WinHead", Vector3(win_w + 0.20, 0.09, 0.24), Vector3(win_cx, WIN_Y1 + 0.02, -HALF_D), trim_wood, false)
	_add_box(self, "WinJambL", Vector3(0.09, win_h + 0.04, 0.24), Vector3(WIN_X0 + 0.02, win_cy, -HALF_D), trim_wood, false)
	_add_box(self, "WinJambR", Vector3(0.09, win_h + 0.04, 0.24), Vector3(WIN_X1 - 0.02, win_cy, -HALF_D), trim_wood, false)
	# Vertical mullions (split into 3 wide crisp bays so the lake view breathes!)
	for i in [1, 2]:
		var mx := WIN_X0 + win_w * (float(i) / 3.0)
		_add_box(self, "WinMullionV_%d" % i, Vector3(0.055, win_h, 0.10), Vector3(mx, win_cy, -HALF_D), trim_wood, false)
	# Horizontal transom bar near upper third
	_add_box(self, "WinMullionH", Vector3(win_w, 0.05, 0.10), Vector3(win_cx, WIN_Y0 + win_h * 0.68, -HALF_D), trim_wood, false)

	# Door frame, threshold, and hinged door leaf (opens outward onto porch)
	var door_cx := (DOOR_X0 + DOOR_X1) * 0.5
	var door_w := DOOR_X1 - DOOR_X0
	_add_box(self, "DoorThreshold", Vector3(door_w + 0.16, 0.04, 0.26), Vector3(door_cx, FLOOR_Y + 0.02, -HALF_D), trim_wood, false)
	_add_box(self, "DoorHead", Vector3(door_w + 0.22, 0.10, 0.24), Vector3(door_cx, door_top_y + 0.04, -HALF_D), trim_wood, false)
	_add_box(self, "DoorJambL", Vector3(0.09, DOOR_H + 0.06, 0.24), Vector3(DOOR_X0 - 0.01, FLOOR_Y + DOOR_H * 0.5, -HALF_D), trim_wood, false)
	_add_box(self, "DoorJambR", Vector3(0.09, DOOR_H + 0.06, 0.24), Vector3(DOOR_X1 + 0.01, FLOOR_Y + DOOR_H * 0.5, -HALF_D), trim_wood, false)

	door_pivot = Node3D.new()
	door_pivot.name = "DoorPivot"
	door_pivot.position = Vector3(DOOR_X1 - 0.03, FLOOR_Y, -HALF_D - 0.05)
	add_child(door_pivot)

	var door_mat := _make_mat(StylePalette.CABIN_WALNUT.lightened(0.06), StylePalette.CABIN_WALNUT.darkened(0.14), 0.78, 3.0, 0.09, 0.35)
	var brass_mat := _make_mat(StylePalette.AMBER_WARM.darkened(0.18), StylePalette.AMBER_WARM.darkened(0.32), 0.35, 4.0, 0.03)
	var door_leaf := _add_box(door_pivot, "DoorLeaf", Vector3(door_w - 0.08, DOOR_H - 0.06, 0.065), Vector3(-(door_w - 0.08) * 0.5, DOOR_H * 0.5, 0.0), door_mat, true)
	# Recessed door pane accents + small upper frosted amber glass window in door
	_add_box(door_leaf, "DoorTrimTop", Vector3(door_w - 0.28, 0.05, 0.085), Vector3(0.0, 0.28, 0.0), trim_wood, false)
	_add_box(door_leaf, "DoorTrimBot", Vector3(door_w - 0.28, 0.05, 0.085), Vector3(0.0, -0.58, 0.0), trim_wood, false)
	_add_box(door_leaf, "DoorHandleIn", Vector3(0.05, 0.05, 0.10), Vector3(-(door_w * 0.5) + 0.16, -0.06, 0.055), brass_mat, false)
	_add_box(door_leaf, "DoorHandleOut", Vector3(0.05, 0.05, 0.10), Vector3(-(door_w * 0.5) + 0.16, -0.06, -0.055), brass_mat, false)
	var door_glass_mat := _make_mat(StylePalette.AMBER_WARM, StylePalette.DUSK_WARM, 0.28, 1.0, 0.02, 1.0, 0.2, StylePalette.AMBER_WARM, 0.55)
	_window_glow_mats.append(door_glass_mat)
	_add_box(door_leaf, "DoorWindowPane", Vector3(0.42, 0.42, 0.072), Vector3(0.0, 0.56, 0.0), door_glass_mat, false)
	_mark_interactable(door_leaf, "door")


func _build_roof_and_beams() -> void:
	var roof_ext := _make_mat(Color(0.175, 0.235, 0.278, 1.0), Color(0.135, 0.185, 0.222, 1.0), 0.86, 2.0, 0.08)
	var ceiling_wood := _make_mat(StylePalette.CABIN_WALNUT.lightened(0.04), StylePalette.CABIN_WALNUT.darkened(0.10), 0.84, 2.6, 0.085)
	var beam_wood := _make_mat(StylePalette.CABIN_WALNUT.darkened(0.24), StylePalette.CABIN_WALNUT.darkened(0.36), 0.88, 2.8, 0.085)

	# Steep pitched cabin roof stopping cleanly above window eave (does NOT block panoramic view!)
	var slope_rise := (RIDGE_Y - WALL_TOP_Y) # 1.50m
	var main_slope_len := sqrt(HALF_D * HALF_D + slope_rise * slope_rise) + 0.52 # ~3.44m
	var pitch := atan2(slope_rise, HALF_D)
	var roof_w := HALF_W * 2.0 + 1.05

	var mid_z := 1.36
	var mid_y := RIDGE_Y - (mid_z * (slope_rise / HALF_D)) + 0.09
	# South roof slope + warm interior wood ceiling lining
	_add_box(self, "RoofSouth", Vector3(roof_w, 0.14, main_slope_len), Vector3(0.0, mid_y, mid_z), roof_ext, true, Vector3(pitch, 0.0, 0.0))
	_add_box(self, "CeilingSouth", Vector3(HALF_W * 2.0 - 0.08, 0.06, 2.98), Vector3(0.0, (WALL_TOP_Y + RIDGE_Y) * 0.5 + 0.02, 1.25), ceiling_wood, false, Vector3(pitch, 0.0, 0.0))
	# North roof slope stops cleanly at eave (z ~ -2.85, y ~ 3.04) so FULL sky & mountains fill the window!
	_add_box(self, "RoofNorth", Vector3(roof_w, 0.14, main_slope_len), Vector3(0.0, mid_y, -mid_z), roof_ext, true, Vector3(-pitch, 0.0, 0.0))
	_add_box(self, "CeilingNorth", Vector3(HALF_W * 2.0 - 0.08, 0.06, 2.98), Vector3(0.0, (WALL_TOP_Y + RIDGE_Y) * 0.5 + 0.02, -1.25), ceiling_wood, false, Vector3(-pitch, 0.0, 0.0))

	# Separate gentle-slope porch canopy (starts high at y=3.18, stays above window sightline!)
	_add_box(self, "PorchCanopy", Vector3(6.65, 0.12, 2.15), Vector3(0.0, 2.98, -3.52), roof_ext, true, Vector3(-deg_to_rad(8.5), 0.0, 0.0))
	_add_box(self, "PorchBeamFront", Vector3(6.48, 0.14, 0.16), Vector3(0.0, 2.81, -4.34), beam_wood, false)

	# Ridge cap beam
	_add_box(self, "RoofRidgeCap", Vector3(roof_w + 0.06, 0.14, 0.22), Vector3(0.0, RIDGE_Y + 0.14, 0.0), beam_wood, false)

	# Exposed interior ceiling ridge beam & tie rafters (signature silhouette overhead!)
	_add_box(self, "InteriorRidgeBeam", Vector3(6.10, 0.22, 0.20), Vector3(0.0, RIDGE_Y - 0.14, 0.0), beam_wood, false)
	for rx in [-2.15, -0.72, 0.72, 2.15]:
		_add_box(self, "CrossBeam_%.2f" % rx, Vector3(0.14, 0.18, 5.02), Vector3(rx, WALL_TOP_Y - 0.06, 0.0), beam_wood, false)
		_add_box(self, "RafterS_%.2f" % rx, Vector3(0.12, 0.14, 2.95), Vector3(rx, (WALL_TOP_Y + RIDGE_Y) * 0.5 - 0.05, 1.28), beam_wood, false, Vector3(pitch, 0.0, 0.0))
		_add_box(self, "RafterN_%.2f" % rx, Vector3(0.12, 0.14, 2.95), Vector3(rx, (WALL_TOP_Y + RIDGE_Y) * 0.5 - 0.05, -1.28), beam_wood, false, Vector3(-pitch, 0.0, 0.0))


func _build_fireplace_and_chimney() -> void:
	var stone_mat := _make_mat(StylePalette.SHORE_ROCK, StylePalette.SHORE_ROCK.darkened(0.20), 0.92, 2.1, 0.095)
	var stone_dark := _make_mat(StylePalette.SHORE_ROCK.darkened(0.28), StylePalette.SHORE_ROCK.darkened(0.40), 0.94, 2.4, 0.09)
	var beam_wood := _make_mat(StylePalette.CABIN_WALNUT.darkened(0.22), StylePalette.CABIN_WALNUT.darkened(0.35), 0.84, 2.8, 0.08)

	var fx := -2.68
	var fz := -0.30
	# Hearth stone slab on interior floor
	_add_box(self, "HearthSlab", Vector3(0.86, 0.08, 1.48), Vector3(fx + 0.25, FLOOR_Y + 0.04, fz), stone_dark, true)
	# Fireplace side piers + back + lintel
	_add_box(self, "FireplaceBack", Vector3(0.28, 1.15, 1.24), Vector3(fx - 0.12, FLOOR_Y + 0.62, fz), stone_dark, true)
	_add_box(self, "FireplacePierL", Vector3(0.56, 1.12, 0.26), Vector3(fx + 0.12, FLOOR_Y + 0.60, fz + 0.50), stone_mat, true)
	_add_box(self, "FireplacePierR", Vector3(0.56, 1.12, 0.26), Vector3(fx + 0.12, FLOOR_Y + 0.60, fz - 0.50), stone_mat, true)
	_add_box(self, "FireplaceHood", Vector3(0.62, 1.75, 1.16), Vector3(fx + 0.02, FLOOR_Y + 2.02, fz), stone_mat, true)
	# Mantel shelf
	_add_box(self, "FireplaceMantel", Vector3(0.72, 0.10, 1.46), Vector3(fx + 0.16, FLOOR_Y + 1.18, fz), beam_wood, true)
	# Chimney stack rising cleanly through roof
	_add_box(self, "ChimneyStack", Vector3(0.68, 2.55, 0.72), Vector3(fx - 0.14, 4.35, fz), stone_mat, true)
	_add_box(self, "ChimneyCap", Vector3(0.84, 0.12, 0.88), Vector3(fx - 0.14, 5.65, fz), stone_dark, false)

	# Glowing logs & layered stylized hearth flame (deep orange outer + golden amber core)
	_add_box(self, "FireLog1", Vector3(0.14, 0.14, 0.58), Vector3(fx + 0.14, FLOOR_Y + 0.14, fz), beam_wood, false, Vector3(0.0, 0.35, 0.0))
	_add_box(self, "FireLog2", Vector3(0.13, 0.13, 0.48), Vector3(fx + 0.14, FLOOR_Y + 0.16, fz), beam_wood, false, Vector3(0.0, -0.45, 0.0))
	var outer_flame_mat := _make_mat(Color(0.86, 0.34, 0.12, 1.0), Color(0.95, 0.52, 0.18, 1.0), 0.5, 2.0, 0.08, 1.0, 0.0, Color(0.92, 0.38, 0.12, 1.0), 1.45)
	var inner_flame_mat := _make_mat(StylePalette.AMBER_WARM, Color(1.0, 0.85, 0.52, 1.0), 0.4, 2.0, 0.06, 1.0, 0.0, StylePalette.AMBER_WARM, 1.75)
	for f_i in range(3):
		var fl := MeshInstance3D.new()
		fl.name = "FireFlame_%d" % f_i
		var fc := CylinderMesh.new()
		fc.top_radius = 0.015
		fc.bottom_radius = 0.11 - float(f_i) * 0.018
		fc.height = 0.38 - float(f_i) * 0.07
		fc.radial_segments = 6
		fl.mesh = fc
		fl.material_override = outer_flame_mat if f_i > 0 else inner_flame_mat
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var z_off := 0.0 if f_i == 0 else (-0.11 if f_i == 1 else 0.11)
		fl.position = Vector3(fx + 0.14 + (0.02 if f_i == 0 else 0.0), FLOOR_Y + 0.30 - float(f_i) * 0.03, fz + z_off)
		fl.rotation.x = 0.0 if f_i == 0 else (0.14 if f_i == 1 else -0.16)
		add_child(fl)

	_fire_light = OmniLight3D.new()
	_fire_light.name = "FireplaceLight"
	_fire_light.position = Vector3(fx + 0.75, FLOOR_Y + 0.92, fz)
	_fire_light.light_color = StylePalette.AMBER_WARM
	_fire_light.light_energy = 2.6
	_fire_light.omni_range = 8.8
	_fire_light.omni_attenuation = 1.35
	_fire_light.shadow_enabled = true
	add_child(_fire_light)


func _build_interior_props() -> void:
	var walnut := _make_mat(StylePalette.CABIN_WALNUT, StylePalette.CABIN_WALNUT.darkened(0.16), 0.78, 3.0, 0.08)
	var oak_light := _make_mat(StylePalette.FLOOR_OAK.lightened(0.10), StylePalette.FLOOR_OAK.darkened(0.08), 0.76, 3.2, 0.07)
	var rug_mat := _make_mat(Color(0.45, 0.27, 0.22, 1.0), Color(0.36, 0.21, 0.18, 1.0), 0.95, 4.2, 0.10)
	var linen_mat := _make_mat(StylePalette.WALL_CREAM, Color(0.80, 0.76, 0.70, 1.0), 0.94, 3.5, 0.05)
	var blanket_mat := _make_mat(Color(0.24, 0.34, 0.38, 1.0), Color(0.19, 0.27, 0.31, 1.0), 0.93, 3.0, 0.06)
	var ceramic_mat := _make_mat(Color(0.68, 0.48, 0.34, 1.0), Color(0.56, 0.38, 0.28, 1.0), 0.55, 2.5, 0.04)

	# 1. Window-side wooden desk + chair + interactive amber desk lamp (hero foreground in Frame 1!)
	var dx := -1.15
	var dz := -1.92
	_add_box(self, "DeskTop", Vector3(1.52, 0.06, 0.68), Vector3(dx, FLOOR_Y + 0.74, dz), oak_light, true)
	for lx in [-0.68, 0.68]:
		for lz in [-0.26, 0.26]:
			_add_box(self, "DeskLeg_%.2f_%.2f" % [lx, lz], Vector3(0.06, 0.72, 0.06), Vector3(dx + lx, FLOOR_Y + 0.36, dz + lz), walnut, true)
	# Small mug and stacked books on desk
	_add_box(self, "DeskBook1", Vector3(0.26, 0.045, 0.19), Vector3(dx + 0.38, FLOOR_Y + 0.79, dz + 0.05), blanket_mat, false, Vector3(0.0, 0.22, 0.0))
	_add_box(self, "DeskBook2", Vector3(0.22, 0.038, 0.16), Vector3(dx + 0.36, FLOOR_Y + 0.83, dz + 0.04), rug_mat, false, Vector3(0.0, -0.14, 0.0))
	var mug := MeshInstance3D.new()
	var mug_m := CylinderMesh.new()
	mug_m.top_radius = 0.042
	mug_m.bottom_radius = 0.038
	mug_m.height = 0.095
	mug.mesh = mug_m
	mug.material_override = ceramic_mat
	mug.position = Vector3(dx + 0.08, FLOOR_Y + 0.82, dz + 0.12)
	add_child(mug)

	# Interactive Desk Lamp (tapered linen shade, no square shadow artifacts!)
	_add_box(self, "LampBase", Vector3(0.18, 0.04, 0.18), Vector3(dx - 0.50, FLOOR_Y + 0.79, dz + 0.04), walnut, false)
	_add_box(self, "LampStem", Vector3(0.036, 0.30, 0.036), Vector3(dx - 0.50, FLOOR_Y + 0.96, dz + 0.04), walnut, false)
	_lamp_shade_mat = _make_mat(StylePalette.AMBER_WARM, StylePalette.DUSK_WARM, 0.65, 2.0, 0.04, 1.0, 0.0, StylePalette.AMBER_WARM, 1.05)
	var lamp_shade := MeshInstance3D.new()
	lamp_shade.name = "LampShade"
	var shade_mesh := CylinderMesh.new()
	shade_mesh.top_radius = 0.11
	shade_mesh.bottom_radius = 0.18
	shade_mesh.height = 0.22
	shade_mesh.radial_segments = 14
	lamp_shade.mesh = shade_mesh
	lamp_shade.material_override = _lamp_shade_mat
	lamp_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp_shade.position = Vector3(dx - 0.50, FLOOR_Y + 1.19, dz + 0.04)
	add_child(lamp_shade)
	var lamp_body := StaticBody3D.new()
	var lamp_cs := CollisionShape3D.new()
	var lamp_sh := CylinderShape3D.new()
	lamp_sh.radius = 0.19
	lamp_sh.height = 0.26
	lamp_cs.shape = lamp_sh
	lamp_body.add_child(lamp_cs)
	lamp_shade.add_child(lamp_body)
	lamp_body.add_to_group("interactable")
	lamp_body.set_meta("interact_type", "lamp")

	_lamp_light = OmniLight3D.new()
	_lamp_light.name = "DeskLampLight"
	_lamp_light.position = Vector3(dx - 0.42, FLOOR_Y + 1.24, dz + 0.24)
	_lamp_light.light_color = StylePalette.AMBER_WARM
	_lamp_light.light_energy = 2.05
	_lamp_light.omni_range = 8.4
	_lamp_light.omni_attenuation = 1.25
	_lamp_light.shadow_enabled = true
	add_child(_lamp_light)

	# Desk chair
	var chx := dx + 0.08
	var chz := dz + 0.62
	_add_box(self, "ChairSeat", Vector3(0.46, 0.05, 0.44), Vector3(chx, FLOOR_Y + 0.45, chz), walnut, true)
	_add_box(self, "ChairBack", Vector3(0.44, 0.46, 0.05), Vector3(chx, FLOOR_Y + 0.70, chz + 0.20), walnut, true)
	for clx in [-0.19, 0.19]:
		for clz in [-0.18, 0.18]:
			_add_box(self, "ChairLeg_%.2f_%.2f" % [clx, clz], Vector3(0.045, 0.44, 0.045), Vector3(chx + clx, FLOOR_Y + 0.22, chz + clz), walnut, false)

	# 2. Warm woven area rug in room center
	_add_box(self, "AreaRug", Vector3(2.85, 0.018, 2.05), Vector3(-0.15, FLOOR_Y + 0.010, -0.05), rug_mat, false)

	# 3. Simple wooden bench beside rug
	_add_box(self, "CenterBenchTop", Vector3(1.22, 0.06, 0.42), Vector3(-0.35, FLOOR_Y + 0.42, 0.42), oak_light, true)
	_add_box(self, "CenterBenchLegL", Vector3(0.08, 0.40, 0.36), Vector3(-0.82, FLOOR_Y + 0.20, 0.42), walnut, true)
	_add_box(self, "CenterBenchLegR", Vector3(0.08, 0.40, 0.36), Vector3(0.12, FLOOR_Y + 0.20, 0.42), walnut, true)

	# 4. Cozy bed frame in SW corner
	var bx := -1.85
	var bz := 1.55
	_add_box(self, "BedFrame", Vector3(1.96, 0.26, 1.24), Vector3(bx, FLOOR_Y + 0.24, bz), walnut, true)
	_add_box(self, "BedHeadboard", Vector3(0.09, 0.88, 1.24), Vector3(bx - 0.96, FLOOR_Y + 0.44, bz), walnut, true)
	_add_box(self, "BedMattress", Vector3(1.86, 0.20, 1.14), Vector3(bx, FLOOR_Y + 0.44, bz), linen_mat, false)
	_add_box(self, "BedBlanket", Vector3(1.22, 0.22, 1.17), Vector3(bx + 0.31, FLOOR_Y + 0.46, bz), blanket_mat, false)
	_add_box(self, "BedPillow", Vector3(0.36, 0.14, 0.72), Vector3(bx - 0.64, FLOOR_Y + 0.58, bz), linen_mat, false)

	# 5. South wall shelves + subtle warm fill light so wall corners never crush to pure black
	_add_box(self, "SouthShelf1", Vector3(1.65, 0.05, 0.26), Vector3(1.25, FLOOR_Y + 1.55, HALF_D - 0.22), walnut, false)
	_add_box(self, "SouthShelf2", Vector3(1.65, 0.05, 0.26), Vector3(1.25, FLOOR_Y + 2.02, HALF_D - 0.22), walnut, false)
	_add_box(self, "ShelfBookA", Vector3(0.08, 0.24, 0.18), Vector3(0.75, FLOOR_Y + 1.70, HALF_D - 0.22), rug_mat, false)
	_add_box(self, "ShelfBookB", Vector3(0.07, 0.20, 0.16), Vector3(0.84, FLOOR_Y + 1.68, HALF_D - 0.22), blanket_mat, false)
	_add_box(self, "ShelfBookC", Vector3(0.09, 0.22, 0.17), Vector3(1.52, FLOOR_Y + 2.16, HALF_D - 0.22), ceramic_mat, false)

	# Subtle warm bounce light (no shadow) to lift interior test wall & corners comfortably
	var bounce := OmniLight3D.new()
	bounce.name = "InteriorWarmBounce"
	bounce.position = Vector3(1.25, FLOOR_Y + 2.15, 0.25)
	bounce.light_color = Color(1.0, 0.82, 0.62, 1.0)
	bounce.light_energy = 1.15
	bounce.omni_range = 7.8
	bounce.omni_attenuation = 1.15
	bounce.shadow_enabled = false
	add_child(bounce)


func _build_test_wall() -> void:
	# Clearly framed East interior wall panel for dirty -> clean -> 3 paint color readability test
	var trim_wood := _make_mat(StylePalette.CABIN_WALNUT.darkened(0.22), StylePalette.CABIN_WALNUT.darkened(0.32), 0.82, 2.6, 0.07)
	_test_wall_mat = _make_mat(StylePalette.WALL_CREAM, Color(0.81, 0.77, 0.70, 1.0), 0.90, 1.9, 0.04)
	_apply_test_wall_state()

	var wx := HALF_W - 0.115
	var panel := _add_box(self, "RenovationTestWall", Vector3(0.04, 2.32, 3.20), Vector3(wx, FLOOR_Y + 1.32, 0.0), _test_wall_mat, true)
	_mark_interactable(panel, "test_wall")

	# Framing trim around the test panel so it clearly reads as a renovation surface
	_add_box(self, "TestWallTrimT", Vector3(0.06, 0.06, 3.30), Vector3(wx, FLOOR_Y + 2.50, 0.0), trim_wood, false)
	_add_box(self, "TestWallTrimB", Vector3(0.06, 0.06, 3.30), Vector3(wx, FLOOR_Y + 0.14, 0.0), trim_wood, false)
	_add_box(self, "TestWallTrimN", Vector3(0.06, 2.40, 0.06), Vector3(wx, FLOOR_Y + 1.32, -1.62), trim_wood, false)
	_add_box(self, "TestWallTrimS", Vector3(0.06, 2.40, 0.06), Vector3(wx, FLOOR_Y + 1.32, 1.62), trim_wood, false)


func _build_porch_lanterns() -> void:
	var iron := _make_mat(Color(0.14, 0.15, 0.16, 1.0), Color(0.09, 0.10, 0.11, 1.0), 0.65, 3.0, 0.04)
	# Subtle warm wood fill for porch roof underside + glowing interior window framing from afar
	var glow_mat := _make_mat(StylePalette.AMBER_WARM, StylePalette.DUSK_WARM, 0.3, 1.0, 0.02, 1.0, 0.1, StylePalette.AMBER_WARM, 1.45)
	_window_glow_mats.append(glow_mat)

	for lx in [-0.35, 2.68]:
		var pos := Vector3(lx, 2.45, -4.18)
		_add_box(self, "LanternCap_%.2f" % lx, Vector3(0.24, 0.05, 0.24), pos + Vector3(0.0, 0.14, 0.0), iron, false)
		_add_box(self, "LanternBot_%.2f" % lx, Vector3(0.20, 0.04, 0.20), pos - Vector3(0.0, 0.14, 0.0), iron, false)
		_add_box(self, "LanternGlass_%.2f" % lx, Vector3(0.14, 0.24, 0.14), pos, glow_mat, false)

		var l := OmniLight3D.new()
		l.name = "PorchLanternLight_%.2f" % lx
		l.position = pos + Vector3(0.0, -0.05, -0.18)
		l.light_color = StylePalette.AMBER_WARM
		l.light_energy = 2.3
		l.omni_range = 9.5
		l.omni_attenuation = 1.3
		l.shadow_enabled = false
		add_child(l)
		_porch_lights.append(l)


func _build_warm_window_spill() -> void:
	# Soft warm exterior glow under porch roof & front eaves so cabin silhouette reads clearly from pier
	var spill := OmniLight3D.new()
	spill.name = "ExteriorWindowSpill"
	spill.position = Vector3(-0.75, 1.85, -3.35)
	spill.light_color = StylePalette.AMBER_WARM
	spill.light_energy = 2.0
	spill.omni_range = 12.5
	spill.omni_attenuation = 1.25
	spill.shadow_enabled = false
	add_child(spill)
	_porch_lights.append(spill)


func _process(dt: float) -> void:
	# Smooth door opening outward (-Z)
	var target_rad := deg_to_rad(104.0) if door_open else 0.0
	_door_angle_cur = lerpf(_door_angle_cur, target_rad, clampf(dt * 6.0, 0.0, 1.0))
	if door_pivot != null:
		door_pivot.rotation.y = _door_angle_cur

	# Gentle organic fireplace flicker (cozy, never strobing)
	_fire_flicker_t += dt
	if _fire_light != null:
		var flk := 0.90 + 0.06 * sin(_fire_flicker_t * 5.2) + 0.04 * sin(_fire_flicker_t * 11.7)
		_fire_light.light_energy = 2.6 * flk
