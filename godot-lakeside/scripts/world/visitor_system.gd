class_name VisitorSystem
extends Node3D

## v0.14 「末世余温」轻量活物：
## 1. 院前的流浪橘猫「橘子」——喂食后跟你回家，在院前篝火与门廊旁打盹，带来陪伴与温馨度加成。
## 2. 隔日来访的旅人「行者阿远」——白天坐在篝火旁歇脚，可按 [E] 以物易物，用富余材料换一张手绘新图纸。
## 无战斗、无饥饿惩罚，只提供温柔的陪伴感。

signal cat_adopted()
signal traveler_arrived(day: int)

const CAT_SPAWN_LOCAL := Vector3(3.35, 0.0, 5.05)
const CAT_REST_LOCAL := Vector3(-2.85, 0.0, 3.55)
const TRAVELER_LOCAL := Vector3(-6.0, 0.0, 1.75)
const CAMPFIRE_LOCAL := Vector3(-4.2, 0.0, 2.8)
const CAT_FOLLOW_STOP := 1.55

const TRAVELER_OFFERS: Array[Dictionary] = [
	{
		"wantMat": "driftwood",
		"wantCount": 2,
		"blueprintId": "cat_brass_lantern",
		"bonusMat": "copper_wire",
		"bonusCount": 1,
		"line": "我这盏黄铜露营灯的手绘图纸用不上了，换你两块干透的浮木当柴火，如何？",
	},
	{
		"wantMat": "rough_fabric",
		"wantCount": 2,
		"blueprintId": "cat_garden_bench",
		"bonusMat": "driftwood",
		"bonusCount": 1,
		"line": "走了这么多山路，我画了张观景长椅的图纸。给我两块粗麻布补补帐篷，这图纸就归你。",
	},
	{
		"wantMat": "salvaged_glass",
		"wantCount": 1,
		"blueprintId": "cat_bamboo_lantern",
		"bonusMat": "rough_fabric",
		"bonusCount": 1,
		"line": "竹林里的石座竹灯最配雾天。一块完整的旧玻璃换这张图纸，我正好拿去修挡风窗。",
	},
	{
		"wantMat": "weathered_stone",
		"wantCount": 2,
		"blueprintId": "cat_picnic_table",
		"bonusMat": "rough_fabric",
		"bonusCount": 1,
		"line": "野餐桌的图纸画了一路，压得包都沉了。两块压手的风化石块换它，我拿来压帐篷脚。",
	},
	{
		"wantMat": "copper_wire",
		"wantCount": 2,
		"blueprintId": "cat_wall_painting",
		"bonusMat": "driftwood",
		"bonusCount": 1,
		"line": "墙上总得挂点什么。我画了幅小画的图纸给你，换两段铜线补补我的提灯线路。",
	},
	{
		"wantMat": "scrap_metal",
		"wantCount": 2,
		"blueprintId": "cat_wooden_dock_lamp",
		"bonusMat": "salvaged_glass",
		"bonusCount": 1,
		"line": "水畔木桩灯，夜里亮起来像给归船指路。两块废金属换图纸，再送你一片旧玻璃。",
	},
	{
		"wantMat": "driftwood",
		"wantCount": 2,
		"blueprintId": "cat_tea_table",
		"bonusMat": "copper_wire",
		"bonusCount": 1,
		"line": "一个人住，也值得一张矮茶几。两块浮木换我这张图纸，冷的时候煮壶热茶吧。",
	},
	{
		"wantMat": "rough_fabric",
		"wantCount": 2,
		"blueprintId": "cat_rocking_chair",
		"bonusMat": "weathered_stone",
		"bonusCount": 1,
		"line": "摇椅是这趟路上最惦记的东西。给我两块粗麻布缝个新坐垫，我把摇椅图纸留给你。",
	},
]

var _terrain: TerrainLake
var _cabin_pos: Vector3 = Vector3.ZERO
var _cabin_yaw: float = 0.0
var _cabin_visible: bool = false
var _in_penthouse: bool = false

var _cat_adopted: bool = false
var _cat_root: Node3D
var _cat_body: Node3D
var _cat_head: Node3D
var _cat_tail_pivot: Node3D
var _cat_legs: Array[Node3D] = []
var _hearth_start := Vector3.INF
var _hearth_end := Vector3.INF
var _cat_walk_phase: float = 0.0
var _cat_resting: bool = false
var _cat_yaw: float = 0.0
var _cat_move_speed: float = 0.0

var _traveler_root: Node3D
var _traveler_body: Node3D
var _traveler_lantern_light: OmniLight3D
var _traveler_lamp_mat: StandardMaterial3D
var _traveler_present: bool = false
var _traveler_yaw: float = 0.0
var _last_announced_day: int = -999


func _ready() -> void:
	name = "VisitorSystem"
	_build_cat()
	_build_traveler()
	if _cat_root:
		_cat_root.visible = false
	if _traveler_root:
		_traveler_root.visible = false


func _mat(color: Color, roughness: float = 0.86) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _sphere(radius: float, radial: int = 14, rings: int = 8) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = radial
	m.rings = rings
	return m


func _cyl(top_r: float, bottom_r: float, height: float, radial: int = 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = radial
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _cone(radius: float, height: float, radial: int = 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = radial
	return m


func _build_cat() -> void:
	_cat_root = Node3D.new()
	_cat_root.name = "StrayCat"
	add_child(_cat_root)

	var fur := _mat(Color(0.84, 0.52, 0.24), 0.88)
	var fur_dark := _mat(Color(0.66, 0.38, 0.16), 0.9)
	var cream := _mat(Color(0.96, 0.90, 0.80), 0.9)
	var pink := _mat(Color(0.92, 0.62, 0.62), 0.7)
	var eye := _mat(Color(0.10, 0.10, 0.09), 0.35)

	_cat_body = Node3D.new()
	_cat_body.name = "CatBody"
	_cat_root.add_child(_cat_body)

	# Torso & chest
	_add_mesh(_cat_body, _sphere(0.5), fur, Vector3(0.0, 0.31, 0.0), Vector3.ZERO, Vector3(0.52, 0.34, 0.32))
	_add_mesh(_cat_body, _sphere(0.5), cream, Vector3(0.0, 0.27, 0.13), Vector3.ZERO, Vector3(0.26, 0.24, 0.22))
	# Soft darker tabby patches along the back
	_add_mesh(_cat_body, _sphere(0.5), fur_dark, Vector3(0.0, 0.42, -0.05), Vector3.ZERO, Vector3(0.26, 0.08, 0.20))
	_add_mesh(_cat_body, _sphere(0.5), fur_dark, Vector3(0.0, 0.40, 0.08), Vector3.ZERO, Vector3(0.20, 0.07, 0.12))

	# Head
	_cat_head = Node3D.new()
	_cat_head.position = Vector3(0.0, 0.46, 0.24)
	_cat_body.add_child(_cat_head)
	_add_mesh(_cat_head, _sphere(0.5), fur, Vector3.ZERO, Vector3.ZERO, Vector3(0.27, 0.25, 0.25))
	_add_mesh(_cat_head, _sphere(0.5), cream, Vector3(0.0, -0.045, 0.075), Vector3.ZERO, Vector3(0.17, 0.12, 0.12))
	_add_mesh(_cat_head, _sphere(0.02), pink, Vector3(0.0, -0.025, 0.135))
	for sx: float in [-1.0, 1.0]:
		_add_mesh(_cat_head, _cone(0.075, 0.13, 8), fur, Vector3(0.085 * sx, 0.125, -0.01), Vector3(0.0, 0.0, -0.22 * sx))
		_add_mesh(_cat_head, _cone(0.04, 0.075, 6), pink, Vector3(0.085 * sx, 0.118, 0.008), Vector3(0.0, 0.0, -0.22 * sx))
		_add_mesh(_cat_head, _sphere(0.019, 10, 6), eye, Vector3(0.058 * sx, 0.02, 0.112))
		_add_mesh(_cat_head, _sphere(0.008, 8, 4), cream, Vector3(0.052 * sx, 0.028, 0.128))

	# Legs
	for lx: float in [-0.115, 0.115]:
		for lz: float in [-0.13, 0.13]:
			var leg := Node3D.new()
			leg.position = Vector3(lx, 0.21, lz)
			_cat_body.add_child(leg)
			_add_mesh(leg, _cyl(0.034, 0.036, 0.19, 8), fur, Vector3(0.0, -0.09, 0.0))
			_add_mesh(leg, _cyl(0.042, 0.044, 0.05, 8), cream, Vector3(0.0, -0.195, 0.012))
			_cat_legs.append(leg)

	# Tail (swaying pivot with three curved segments)
	_cat_tail_pivot = Node3D.new()
	_cat_tail_pivot.position = Vector3(0.0, 0.37, -0.23)
	_cat_body.add_child(_cat_tail_pivot)
	var t1 := Node3D.new()
	t1.rotation.x = 0.85
	_cat_tail_pivot.add_child(t1)
	_add_mesh(t1, _cyl(0.026, 0.030, 0.20, 8), fur, Vector3(0.0, 0.10, 0.0))
	var t2 := Node3D.new()
	t2.position = Vector3(0.0, 0.20, 0.0)
	t2.rotation.x = 0.55
	t1.add_child(t2)
	_add_mesh(t2, _cyl(0.022, 0.026, 0.19, 8), fur_dark, Vector3(0.0, 0.095, 0.0))
	var t3 := Node3D.new()
	t3.position = Vector3(0.0, 0.19, 0.0)
	t3.rotation.x = 0.5
	t2.add_child(t3)
	_add_mesh(t3, _cyl(0.036, 0.022, 0.12, 8), cream, Vector3(0.0, 0.06, 0.0))


func _build_traveler() -> void:
	_traveler_root = Node3D.new()
	_traveler_root.name = "WanderingTraveler"
	add_child(_traveler_root)

	var coat := _mat(Color(0.44, 0.30, 0.22), 0.9)
	var cloak := _mat(Color(0.24, 0.32, 0.28), 0.92)
	var trousers := _mat(Color(0.20, 0.18, 0.17), 0.92)
	var boots := _mat(Color(0.14, 0.11, 0.09), 0.82)
	var skin := _mat(Color(0.86, 0.68, 0.54), 0.78)
	var scarf := _mat(Color(0.78, 0.34, 0.26), 0.86)
	var leather := _mat(Color(0.42, 0.27, 0.15), 0.84)
	var bedroll := _mat(Color(0.74, 0.62, 0.44), 0.92)
	var wood := ProceduralTextures.make_material("bark", Color(0.46, 0.34, 0.24), 0.9, 0.0, Vector3(1.0, 2.0, 1.0), "bark_normal", 0.5)
	var hair := _mat(Color(0.16, 0.12, 0.10), 0.9)
	var eye := _mat(Color(0.10, 0.09, 0.08), 0.4)

	_traveler_body = Node3D.new()
	_traveler_body.name = "TravelerBody"
	_traveler_root.add_child(_traveler_body)

	# Legs & boots
	for sx: float in [-1.0, 1.0]:
		_add_mesh(_traveler_body, _cyl(0.08, 0.075, 0.62, 10), trousers, Vector3(0.105 * sx, 0.50, 0.0))
		_add_mesh(_traveler_body, _box(Vector3(0.16, 0.14, 0.26)), boots, Vector3(0.105 * sx, 0.12, 0.035))

	# Long coat torso
	_add_mesh(_traveler_body, _cyl(0.21, 0.29, 0.82, 12), coat, Vector3(0.0, 1.06, 0.0))
	_add_mesh(_traveler_body, _cyl(0.23, 0.23, 0.07, 12), leather, Vector3(0.0, 1.02, 0.0))
	_add_mesh(_traveler_body, _box(Vector3(0.07, 0.07, 0.02)), _mat(Color(0.82, 0.66, 0.36), 0.4), Vector3(0.0, 1.02, 0.225))

	# Shoulder cloak / capelet
	_add_mesh(_traveler_body, _cyl(0.24, 0.34, 0.26, 12), cloak, Vector3(0.0, 1.42, -0.02))
	# Arms
	for sx: float in [-1.0, 1.0]:
		_add_mesh(_traveler_body, _cyl(0.06, 0.07, 0.52, 8), coat, Vector3(0.29 * sx, 1.12, 0.03), Vector3(0.08, 0.0, 0.18 * sx))
		_add_mesh(_traveler_body, _sphere(0.055), skin, Vector3(0.36 * sx, 0.87, 0.06))

	# Scarf, head, beanie
	_add_mesh(_traveler_body, _cyl(0.15, 0.17, 0.10, 12), scarf, Vector3(0.0, 1.54, 0.0))
	_add_mesh(_traveler_body, _box(Vector3(0.10, 0.26, 0.03)), scarf, Vector3(0.07, 1.40, 0.215), Vector3(0.08, 0.0, -0.05))
	_add_mesh(_traveler_body, _sphere(0.135, 14, 10), skin, Vector3(0.0, 1.66, 0.0))
	_add_mesh(_traveler_body, _sphere(0.142, 14, 8), hair, Vector3(0.0, 1.71, -0.015), Vector3.ZERO, Vector3(1.0, 0.72, 1.0))
	_add_mesh(_traveler_body, _cyl(0.148, 0.155, 0.12, 12), _mat(Color(0.30, 0.22, 0.20), 0.9), Vector3(0.0, 1.79, -0.01), Vector3(-0.08, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		_add_mesh(_traveler_body, _sphere(0.016, 8, 4), eye, Vector3(0.048 * sx, 1.665, 0.126))

	# Backpack & bedroll
	_add_mesh(_traveler_body, _box(Vector3(0.36, 0.42, 0.20)), leather, Vector3(0.0, 1.14, -0.26))
	_add_mesh(_traveler_body, _box(Vector3(0.38, 0.08, 0.22)), _mat(Color(0.32, 0.20, 0.12), 0.85), Vector3(0.0, 1.24, -0.265))
	_add_mesh(_traveler_body, _cyl(0.085, 0.085, 0.46, 10), bedroll, Vector3(0.0, 1.42, -0.27), Vector3(0.0, 0.0, PI * 0.5))

	# Walking staff with a small warm lantern
	_add_mesh(_traveler_body, _cyl(0.020, 0.026, 1.62, 8), wood, Vector3(0.43, 0.81, 0.10), Vector3(0.06, 0.0, -0.05))
	_add_mesh(_traveler_body, _box(Vector3(0.16, 0.02, 0.02)), wood, Vector3(0.38, 1.60, 0.10), Vector3(0.0, 0.0, 0.25))
	_add_mesh(_traveler_body, _cyl(0.012, 0.012, 0.10, 6), _mat(Color(0.20, 0.18, 0.16), 0.45), Vector3(0.32, 1.53, 0.10))
	_add_mesh(_traveler_body, _cyl(0.045, 0.052, 0.04, 8), _mat(Color(0.30, 0.28, 0.26), 0.4), Vector3(0.32, 1.47, 0.10))
	_traveler_lamp_mat = StandardMaterial3D.new()
	_traveler_lamp_mat.albedo_color = Color(1.0, 0.86, 0.56)
	_traveler_lamp_mat.roughness = 0.3
	_traveler_lamp_mat.emission_enabled = true
	_traveler_lamp_mat.emission = Color(1.0, 0.72, 0.36)
	_traveler_lamp_mat.emission_energy_multiplier = 1.8
	_add_mesh(_traveler_body, _cyl(0.036, 0.042, 0.12, 8), _traveler_lamp_mat, Vector3(0.32, 1.39, 0.10))
	_add_mesh(_traveler_body, _cyl(0.05, 0.045, 0.03, 8), _mat(Color(0.30, 0.28, 0.26), 0.4), Vector3(0.32, 1.32, 0.10))

	_traveler_lantern_light = OmniLight3D.new()
	_traveler_lantern_light.position = Vector3(0.32, 1.39, 0.10)
	_traveler_lantern_light.light_color = Color(1.0, 0.76, 0.42)
	_traveler_lantern_light.light_energy = 1.2
	_traveler_lantern_light.omni_range = 5.2
	_traveler_lantern_light.omni_attenuation = 1.6
	_traveler_lantern_light.shadow_enabled = false
	_traveler_body.add_child(_traveler_lantern_light)


func sync_to_cabin(cabin_pos: Vector3, cabin_visible: bool, cabin_yaw: float, terrain: TerrainLake) -> void:
	_hearth_start = Vector3.INF
	_hearth_end = Vector3.INF
	_cabin_pos = cabin_pos
	_cabin_visible = cabin_visible
	_cabin_yaw = cabin_yaw
	_terrain = terrain
	if _cat_root:
		var cat_pos := _local_to_ground(CAT_SPAWN_LOCAL if not _cat_adopted else CAT_REST_LOCAL)
		_cat_root.position = cat_pos
		_cat_root.visible = cabin_visible and not _in_penthouse
	if _traveler_root:
		_traveler_root.position = _local_to_ground(TRAVELER_LOCAL)


func _local_to_ground(local: Vector3) -> Vector3:
	var rotated := Vector3(local.x, 0.0, local.z).rotated(Vector3.UP, _cabin_yaw)
	var wx := _cabin_pos.x + rotated.x
	var wz := _cabin_pos.z + rotated.z
	var wy := _cabin_pos.y
	if _terrain != null:
		wy = _terrain.get_height_at(wx, wz)
	return Vector3(wx, wy, wz)


func reset_progress() -> void:
	_hearth_start = Vector3.INF
	_hearth_end = Vector3.INF
	_cat_adopted = false
	_cat_resting = false
	_traveler_present = false
	_last_announced_day = -999
	if _cat_root:
		_cat_root.position = _local_to_ground(CAT_SPAWN_LOCAL)
		_cat_root.visible = _cabin_visible
	if _traveler_root:
		_traveler_root.visible = false


func set_cat_adopted(adopted: bool) -> void:
	_cat_adopted = adopted


func is_cat_adopted() -> bool:
	return _cat_adopted


func adopt_cat() -> void:
	if _cat_adopted:
		return
	_cat_adopted = true
	cat_adopted.emit()


func is_cat_near(player_pos: Vector3) -> bool:
	if _cat_root == null or not _cat_root.visible:
		return false
	return Vector2(player_pos.x - _cat_root.position.x, player_pos.z - _cat_root.position.z).length() < 2.25


func is_traveler_near(player_pos: Vector3) -> bool:
	if _traveler_root == null or not _traveler_root.visible:
		return false
	return Vector2(player_pos.x - _traveler_root.position.x, player_pos.z - _traveler_root.position.z).length() < 2.4


func is_traveler_present() -> bool:
	return _traveler_present


func get_traveler_offer(day: int) -> Dictionary:
	if TRAVELER_OFFERS.is_empty():
		return {}
	var idx := int(maxi(0, day) / 2) % TRAVELER_OFFERS.size()
	var offer: Dictionary = TRAVELER_OFFERS[idx].duplicate(true)
	var bp: Dictionary = CraftCatalog.get_by_id(str(offer.get("blueprintId", "")))
	if bp.is_empty():
		return {}
	offer["blueprint"] = bp
	return offer


func update_system(
	dt: float,
	elapsed: float,
	day: int,
	night_factor: float,
	player_pos: Vector3,
	player_inside: bool,
	in_penthouse: bool,
	is_sheltered_cabin: bool
) -> void:
	_in_penthouse = in_penthouse
	_update_cat(dt, elapsed, player_pos, player_inside or in_penthouse)
	_update_traveler(dt, elapsed, day, night_factor, player_pos, is_sheltered_cabin)


func visit_hearth(start: Vector3, end: Vector3) -> void:
	_hearth_start = start
	_hearth_end = end
	_cat_root.position = start


func leave_hearth() -> void:
	_hearth_end = Vector3.INF


func _move_cat_toward(target: Vector3, dt: float, speed: float, indoors := false) -> bool:
	var root_pos := _cat_root.position
	var to := Vector3(target.x - root_pos.x, 0.0, target.z - root_pos.z)
	var dist := to.length()
	if dist < 0.08:
		_cat_move_speed = 0.0
		return true
	var step := minf(dist, speed * dt)
	var next_xz := Vector2(root_pos.x, root_pos.z) + Vector2(to.x, to.z).normalized() * step
	var next_y := target.y if indoors else root_pos.y
	if not indoors and _terrain != null:
		next_y = _terrain.get_height_at(next_xz.x, next_xz.y)
	_cat_root.position = Vector3(next_xz.x, lerpf(root_pos.y, next_y, minf(1.0, dt * 12.0)), next_xz.y)
	var desired_yaw := atan2(to.x, to.z)
	_cat_yaw = lerp_angle(_cat_yaw, desired_yaw, minf(1.0, dt * 8.0))
	_cat_root.rotation.y = _cat_yaw
	_cat_move_speed = speed
	return false


func _update_cat(dt: float, elapsed: float, player_pos: Vector3, player_indoors: bool) -> void:
	if _cat_root == null:
		return
	var cat_visible := _cabin_visible and not _in_penthouse
	_cat_root.visible = cat_visible
	if not cat_visible:
		return

	if not _cat_adopted:
		_cat_resting = false
		var spawn_pos := _local_to_ground(CAT_SPAWN_LOCAL)
		_cat_root.position = Vector3(spawn_pos.x, _cat_root.position.y, spawn_pos.z)
		# Look curiously at the player when they walk up
		var d_to_player := Vector2(player_pos.x - _cat_root.position.x, player_pos.z - _cat_root.position.z).length()
		if d_to_player < 6.5:
			var desired := atan2(player_pos.x - _cat_root.position.x, player_pos.z - _cat_root.position.z)
			_cat_yaw = lerp_angle(_cat_yaw, desired, minf(1.0, dt * 3.0))
		_cat_root.rotation.y = _cat_yaw
		_cat_head.rotation.x = lerpf(_cat_head.rotation.x, -0.12 if d_to_player < 3.2 else 0.0, minf(1.0, dt * 4.0))
		_cat_body.position.y = sin(elapsed * 1.8) * 0.004
		_cat_tail_pivot.rotation.y = sin(elapsed * 2.2) * 0.42
		_cat_tail_pivot.rotation.z = sin(elapsed * 1.4) * 0.10
		return

	# Adopted cat: follows the player outdoors, curls up by the campfire when the player is indoors.
	var rest_pos := _local_to_ground(CAT_REST_LOCAL)
	if _hearth_start.is_finite():
		var visiting := _hearth_end.is_finite()
		_cat_resting = _move_cat_toward(_hearth_end if visiting else _hearth_start, dt, 1.65, true)
		if _cat_resting and visiting:
			var toward := player_pos - _cat_root.position
			_cat_yaw = lerp_angle(_cat_yaw, atan2(toward.x, toward.z), minf(1.0, dt * 4.0))
			_cat_root.rotation.y = _cat_yaw
		elif _cat_resting:
			_hearth_start = Vector3.INF
			_cat_root.position = rest_pos
	elif player_indoors:
		var arrived := _move_cat_toward(rest_pos, dt, 4.4)
		_cat_resting = arrived
	else:
		_cat_resting = false
		var flat := Vector2(player_pos.x - _cat_root.position.x, player_pos.z - _cat_root.position.z)
		var dist := flat.length()
		if dist > 24.0:
			# Never lose your cat on long excursions
			var tp := player_pos + Vector3(1.1, 0.0, 1.1)
			tp.y = _terrain.get_height_at(tp.x, tp.z) if _terrain != null else player_pos.y
			_cat_root.position = tp
		elif dist > CAT_FOLLOW_STOP:
			var speed := 4.6 if dist > 6.0 else (3.4 if dist > 3.0 else 2.2)
			_move_cat_toward(player_pos, dt, speed)
		else:
			_cat_move_speed = 0.0
			var face_yaw := atan2(player_pos.x - _cat_root.position.x, player_pos.z - _cat_root.position.z)
			_cat_yaw = lerp_angle(_cat_yaw, face_yaw, minf(1.0, dt * 5.0))
			_cat_root.rotation.y = _cat_yaw

	if _cat_resting:
		_cat_body.position.y = lerpf(_cat_body.position.y, -0.075, minf(1.0, dt * 5.0))
		_cat_body.scale = _cat_body.scale.lerp(Vector3(1.06, 0.82, 1.02), minf(1.0, dt * 5.0))
		_cat_head.rotation.x = lerpf(_cat_head.rotation.x, 0.28, minf(1.0, dt * 4.0))
		_cat_tail_pivot.rotation.y = sin(elapsed * 1.1) * 0.16
		_cat_tail_pivot.rotation.z = 0.22
		for leg: Node3D in _cat_legs:
			leg.rotation.x = lerpf(leg.rotation.x, 0.0, minf(1.0, dt * 8.0))
			leg.position.y = 0.17
	else:
		_cat_body.position.y = lerpf(_cat_body.position.y, 0.0, minf(1.0, dt * 6.0))
		_cat_body.scale = _cat_body.scale.lerp(Vector3.ONE, minf(1.0, dt * 6.0))
		_cat_head.rotation.x = lerpf(_cat_head.rotation.x, 0.0, minf(1.0, dt * 5.0))
		var moving := _cat_move_speed > 0.01
		if moving:
			_cat_walk_phase += dt * _cat_move_speed * 3.6
			_cat_body.position.y += sin(_cat_walk_phase * 2.0) * 0.022
			_cat_tail_pivot.rotation.y = sin(_cat_walk_phase) * 0.28
			_cat_tail_pivot.rotation.z = -0.12
			for i in range(_cat_legs.size()):
				var leg := _cat_legs[i]
				var phase := _cat_walk_phase * 2.0 + (PI if (i == 0 or i == 3) else 0.0)
				leg.rotation.x = sin(phase) * 0.52
				leg.position.y = 0.21
		else:
			for leg: Node3D in _cat_legs:
				leg.rotation.x = lerpf(leg.rotation.x, 0.0, minf(1.0, dt * 8.0))
				leg.position.y = 0.21
			_cat_body.position.y += sin(elapsed * 1.7) * 0.004
			_cat_tail_pivot.rotation.y = sin(elapsed * 2.0) * 0.36
			_cat_tail_pivot.rotation.z = sin(elapsed * 1.3) * 0.08


func _update_traveler(dt: float, elapsed: float, day: int, night_factor: float, player_pos: Vector3, is_sheltered_cabin: bool) -> void:
	if _traveler_root == null:
		return
	var visiting := _cabin_visible and not _in_penthouse and (day % 2 == 0) and night_factor < 0.84 and not is_sheltered_cabin
	_traveler_present = visiting
	_traveler_root.visible = visiting
	if not visiting:
		return

	var spot := _local_to_ground(TRAVELER_LOCAL)
	_traveler_root.position = spot

	var p := _traveler_root.position
	var dist_player := Vector2(player_pos.x - p.x, player_pos.z - p.z).length()
	var desired_yaw := _traveler_yaw
	if dist_player < 6.0:
		desired_yaw = atan2(player_pos.x - p.x, player_pos.z - p.z)
	else:
		var fire_pos := _local_to_ground(CAMPFIRE_LOCAL)
		desired_yaw = atan2(fire_pos.x - p.x, fire_pos.z - p.z)
	_traveler_yaw = lerp_angle(_traveler_yaw, desired_yaw, minf(1.0, dt * 2.4))
	_traveler_root.rotation.y = _traveler_yaw

	if _traveler_body:
		_traveler_body.position.y = sin(elapsed * 1.6) * 0.012
		_traveler_body.rotation.z = sin(elapsed * 0.9) * 0.012
	if _traveler_lantern_light:
		var flick := 1.15 + 0.22 * sin(elapsed * 6.0) + 0.10 * sin(elapsed * 13.7)
		_traveler_lantern_light.light_energy = flick * (1.0 if night_factor > 0.25 else 0.55)
	if _traveler_lamp_mat:
		_traveler_lamp_mat.emission_energy_multiplier = 1.4 + 0.4 * sin(elapsed * 5.0)

	if _last_announced_day != day:
		_last_announced_day = day
		traveler_arrived.emit(day)
