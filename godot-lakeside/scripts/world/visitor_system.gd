class_name VisitorSystem
extends Node3D

## v0.14 「末世余温」轻量活物：
## 1. 院前的流浪橘猫「橘子」——喂食后跟你回家，在院前篝火与门廊旁打盹，带来陪伴与温馨度加成。
## 2. 隔日来访的旅人「行者阿远」——白天坐在篝火旁歇脚，可按 [E] 以物易物，用富余材料换一张手绘新图纸。
## 无战斗、无饥饿惩罚，只提供温柔的陪伴感。
## v0.31：两者改为 Blender 绑定模型（res://assets/models/characters/）并程序化驱动骨骼动画。

signal cat_adopted()
signal traveler_arrived(day: int)

const CAT_SPAWN_LOCAL := Vector3(3.35, 0.0, 5.05)
const CAT_REST_LOCAL := Vector3(-2.85, 0.0, 3.55)
const TRAVELER_LOCAL := Vector3(-6.0, 0.0, 1.75)
const CAMPFIRE_LOCAL := Vector3(-4.2, 0.0, 2.8)
const CAT_FOLLOW_STOP := 1.55
const TRAVELER_SEAT_LOCAL := Vector3(-5.35, 0.0, 3.35)
const TRAVELER_SEAT_HEIGHT := 0.36
const TRAVELER_MODEL := "res://assets/models/characters/traveler.glb"
const CAT_MODEL := "res://assets/models/characters/cat.glb"
const CAT_PURR_SECONDS := 2.4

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

# --- Cat ---------------------------------------------------------------
var _cat_adopted: bool = false
var _cat_root: Node3D
var _cat_skeleton: Skeleton3D
var _cat_bone_ids: Dictionary = {}
var _cat_base: Dictionary = {}
var _cat_lamp_light: OmniLight3D
var _hearth_start := Vector3.INF
var _hearth_end := Vector3.INF
var _cat_walk_phase: float = 0.0
var _cat_resting: bool = false
var _cat_yaw: float = 0.0
var _cat_speed: float = 0.0
var _cat_pet_timer: float = 0.0
var _cat_blink_t: float = 0.0

# --- Traveler ----------------------------------------------------------
var _traveler_root: Node3D
var _traveler_skeleton: Skeleton3D
var _traveler_bone_ids: Dictionary = {}
var _traveler_base: Dictionary = {}
var _traveler_lantern_light: OmniLight3D
var _traveler_present: bool = false
var _traveler_yaw: float = 0.0
var _traveler_sitting: bool = false
var _traveler_greet_t: float = 0.0
var _last_announced_day: int = -999


func _ready() -> void:
	name = "VisitorSystem"
	_build_cat()
	_build_traveler()
	if _cat_root:
		_cat_root.visible = false
	if _traveler_root:
		_traveler_root.visible = false


func _load_character(path: String, fallback_name: String) -> Dictionary:
	var result := {"root": null, "skeleton": null, "bones": {}, "base": {}}
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Character model missing: " + path)
		return result
	var inst := scene.instantiate()
	if not (inst is Node3D):
		return result
	var root_node := Node3D.new()
	root_node.name = fallback_name
	add_child(root_node)
	root_node.add_child(inst)
	CharacterMaterials.apply(inst)
	# Keep the callable shadowed set for real cast shadows on the characters.
	var skeleton := CharacterMaterials.find_skeleton(inst)
	result["root"] = root_node
	result["skeleton"] = skeleton
	if skeleton != null:
		var ids := {}
		var base_rot := {}
		for i in skeleton.get_bone_count():
			var bname := skeleton.get_bone_name(i)
			ids[bname] = i
			base_rot[bname] = skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
		result["bones"] = ids
		result["base"] = base_rot
	return result


func _apply_pose(skeleton: Skeleton3D, ids: Dictionary, base: Dictionary, offsets: Dictionary) -> void:
	if skeleton == null:
		return
	for bname: String in ids:
		var idx: int = ids[bname]
		var rest_q: Quaternion = base[bname]
		if offsets.has(bname):
			var euler: Vector3 = offsets[bname]
			skeleton.set_bone_pose_rotation(idx, rest_q * Quaternion.from_euler(euler))
		else:
			skeleton.set_bone_pose_rotation(idx, rest_q)


func _set_root_y(root: Node3D, skeleton: Skeleton3D, ids: Dictionary, base: Dictionary, y: float, lean: float = 0.0, twist: float = 0.0, tilt: float = 0.0) -> void:
	if skeleton == null:
		return
	var idx: int = ids.get("Root", -1)
	if idx < 0:
		return
	var base_pos := skeleton.get_bone_rest(idx).origin
	skeleton.set_bone_pose_position(idx, base_pos + Vector3(0.0, y, 0.0))
	skeleton.set_bone_pose_rotation(idx, (base["Root"] as Quaternion) * Quaternion.from_euler(Vector3(lean, twist, tilt)))


# ======================================================================
# Cat
# ======================================================================

func _build_cat() -> void:
	var data := _load_character(CAT_MODEL, "JuZi")
	_cat_root = data["root"] as Node3D
	_cat_skeleton = data["skeleton"] as Skeleton3D
	_cat_bone_ids = data["bones"]
	_cat_base = data["base"]
	if _cat_root == null or _cat_skeleton == null:
		return
	# Warm eye glint in low light so the tabby still reads at dusk and night.
	_cat_lamp_light = OmniLight3D.new()
	_cat_lamp_light.position = Vector3(0.0, 0.36, 0.30)
	_cat_lamp_light.light_color = Color(1.0, 0.86, 0.62)
	_cat_lamp_light.light_energy = 0.0
	_cat_lamp_light.omni_range = 1.4
	_cat_lamp_light.omni_attenuation = 1.8
	_cat_lamp_light.shadow_enabled = false
	_cat_root.add_child(_cat_lamp_light)


func _build_traveler() -> void:
	var data := _load_character(TRAVELER_MODEL, "WanderingTraveler")
	_traveler_root = data["root"] as Node3D
	_traveler_skeleton = data["skeleton"] as Skeleton3D
	_traveler_bone_ids = data["bones"]
	_traveler_base = data["base"]
	if _traveler_root == null:
		return
	_traveler_lantern_light = OmniLight3D.new()
	_traveler_lantern_light.position = Vector3(0.306, 1.50, 0.292)
	_traveler_lantern_light.light_color = Color(1.0, 0.76, 0.42)
	_traveler_lantern_light.light_energy = 1.2
	_traveler_lantern_light.omni_range = 5.2
	_traveler_lantern_light.omni_attenuation = 1.6
	_traveler_lantern_light.shadow_enabled = false
	_traveler_root.add_child(_traveler_lantern_light)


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
	_cat_pet_timer = 0.0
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
	_cat_pet_timer = 1.2
	cat_adopted.emit()


func pet_cat() -> void:
	_cat_pet_timer = CAT_PURR_SECONDS


func is_cat_petting() -> bool:
	return _cat_pet_timer > 0.0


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


func greet_traveler() -> void:
	_traveler_greet_t = 1.8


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
	if _cat_root:
		_cat_root.position = start


func leave_hearth() -> void:
	_hearth_end = Vector3.INF


func _move_cat_toward(target: Vector3, dt: float, speed: float, indoors := false) -> bool:
	var root_pos := _cat_root.position
	var to := Vector3(target.x - root_pos.x, 0.0, target.z - root_pos.z)
	var dist := to.length()
	if dist < 0.08:
		_cat_speed = 0.0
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
	_cat_speed = speed
	return false


func _cat_pose(elapsed: float, dt: float, resting: bool, moving: bool, petting: bool) -> void:
	if _cat_skeleton == null:
		return
	var ids := _cat_bone_ids
	var off := {}
	var breath := sin(elapsed * 1.7)
	# Look target pitch: curious at the player when idle, chin up when resting.
	var root_y := 0.0
	if petting:
		var p := 1.0 - clampf(_cat_pet_timer / CAT_PURR_SECONDS, 0.0, 1.0)
		var pet_arc := sin(clampf(p, 0.0, 1.0) * PI)
		root_y = 0.025 * pet_arc + sin(elapsed * 2.4) * 0.004
		off["Head"] = Vector3(-0.30 * pet_arc + sin(elapsed * 2.2) * 0.05, 0.42 * pet_arc * (0.6 + 0.4 * sin(elapsed * 1.9)), 0.28 * pet_arc)
		off["Neck"] = Vector3(-0.10 * pet_arc, 0.18 * pet_arc, 0.0)
		off["Ear.L"] = Vector3(-0.16 * pet_arc, 0.0, -0.20 * pet_arc)
		off["Ear.R"] = Vector3(-0.16 * pet_arc, 0.0, 0.20 * pet_arc)
		# Happy kneading with the front paws and a slow sweeping tail.
		var knead := sin(elapsed * 7.0) * 0.20 * pet_arc
		off["UpperF.L"] = Vector3(knead, 0.0, 0.0)
		off["UpperF.R"] = Vector3(-knead, 0.0, 0.0)
		off["PawF.L"] = Vector3(knead * 1.4, 0.0, 0.0)
		off["PawF.R"] = Vector3(-knead * 1.4, 0.0, 0.0)
		off["Tail1"] = Vector3(sin(elapsed * 2.3) * 0.24, 0.0, 0.16)
		off["Tail2"] = Vector3(sin(elapsed * 2.3 + 0.7) * 0.26, 0.0, 0.14)
		off["Tail3"] = Vector3(sin(elapsed * 2.3 + 1.4) * 0.24, 0.0, 0.10)
		off["Tail4"] = Vector3(sin(elapsed * 2.3 + 2.1) * 0.30, 0.0, 0.0)
		off["Chest"] = Vector3(breath * 0.012, 0.0, 0.0)
		_set_root_y(_cat_root, _cat_skeleton, ids, _cat_base, root_y)
		_apply_pose(_cat_skeleton, ids, _cat_base, off)
		if _cat_lamp_light:
			_cat_lamp_light.light_energy = 0.0
		return
	if resting:
		# Resting cat: settled on haunches with paws tucked under the chest and a loose S-tail.
		root_y = -0.050 + breath * 0.004
		off["Spine"] = Vector3(0.035 + breath * 0.010, 0.0, 0.0)
		off["Chest"] = Vector3(0.020 + breath * 0.014, 0.0, 0.0)
		off["Neck"] = Vector3(-0.18, 0.0, 0.0)
		off["Head"] = Vector3(-0.12 + sin(elapsed * 0.9) * 0.02, sin(elapsed * 0.6) * 0.20, 0.06)
		off["Ear.L"] = Vector3(0.0, 0.0, -0.10)
		off["Ear.R"] = Vector3(0.0, 0.0, 0.10)
		off["UpperF.L"] = Vector3(-0.55, 0.0, 0.12)
		off["LowerF.L"] = Vector3(1.05, 0.0, -0.10)
		off["PawF.L"] = Vector3(0.18, 0.0, 0.0)
		off["UpperF.R"] = Vector3(-0.55, 0.0, -0.12)
		off["LowerF.R"] = Vector3(1.05, 0.0, 0.10)
		off["PawF.R"] = Vector3(0.18, 0.0, 0.0)
		off["UpperB.L"] = Vector3(0.52, 0.0, 0.20)
		off["LowerB.L"] = Vector3(-1.42, 0.0, 0.0)
		off["PawB.L"] = Vector3(-0.05, 0.0, 0.0)
		off["UpperB.R"] = Vector3(0.52, 0.0, -0.20)
		off["LowerB.R"] = Vector3(-1.42, 0.0, 0.0)
		off["PawB.R"] = Vector3(-0.05, 0.0, 0.0)
		off["Tail1"] = Vector3(-0.10, 0.75, 0.0)
		off["Tail2"] = Vector3(0.0, 0.55, 0.0)
		off["Tail3"] = Vector3(0.0, 0.45, 0.0)
		off["Tail4"] = Vector3(0.0, 0.35, 0.0)
		_set_root_y(_cat_root, _cat_skeleton, ids, _cat_base, root_y)
		_apply_pose(_cat_skeleton, ids, _cat_base, off)
		if _cat_lamp_light:
			_cat_lamp_light.light_energy = 0.0
		return
	if moving:
		_cat_walk_phase += dt * _cat_speed * 3.4
		var ph := _cat_walk_phase
		var swing := 0.52
		var bob := sin(ph * 2.0) * 0.012
		off["UpperF.L"] = Vector3(sin(ph) * swing, 0.0, 0.0)
		off["LowerF.L"] = Vector3(maxf(0.0, -sin(ph + 0.5)) * 0.65, 0.0, 0.0)
		off["UpperF.R"] = Vector3(sin(ph + PI) * swing, 0.0, 0.0)
		off["LowerF.R"] = Vector3(maxf(0.0, -sin(ph + PI + 0.5)) * 0.65, 0.0, 0.0)
		off["UpperB.L"] = Vector3(sin(ph + PI) * swing * 0.9, 0.0, 0.0)
		off["LowerB.L"] = Vector3(maxf(0.0, -sin(ph + PI + 0.6)) * 0.55, 0.0, 0.0)
		off["UpperB.R"] = Vector3(sin(ph) * swing * 0.9, 0.0, 0.0)
		off["LowerB.R"] = Vector3(maxf(0.0, -sin(ph + 0.6)) * 0.55, 0.0, 0.0)
		off["Tail1"] = Vector3(0.10, sin(ph * 0.5) * 0.22, 0.08)
		off["Tail2"] = Vector3(0.0, sin(ph * 0.5 + 0.6) * 0.30, 0.0)
		off["Tail3"] = Vector3(0.0, sin(ph * 0.5 + 1.2) * 0.34, 0.0)
		off["Tail4"] = Vector3(0.0, sin(ph * 0.5 + 1.8) * 0.38, 0.0)
		off["Spine"] = Vector3(0.0, sin(ph) * 0.05, 0.0)
		off["Head"] = Vector3(sin(ph * 2.0) * 0.03, 0.0, 0.0)
		_set_root_y(_cat_root, _cat_skeleton, ids, _cat_base, bob)
		_apply_pose(_cat_skeleton, ids, _cat_base, off)
		if _cat_lamp_light:
			_cat_lamp_light.light_energy = 0.0
		return
	# Idle: breathing, slow tail sway, small ear twitches and a periodic blink.
	_cat_blink_t += dt
	root_y = breath * 0.004
	off["Chest"] = Vector3(breath * 0.018, 0.0, 0.0)
	off["Spine"] = Vector3(-breath * 0.008, 0.0, 0.0)
	off["Neck"] = Vector3(0.0, sin(elapsed * 0.5) * 0.12, 0.0)
	off["Head"] = Vector3(-0.10 + sin(elapsed * 0.8) * 0.06, sin(elapsed * 0.43) * 0.30, sin(elapsed * 0.7) * 0.05)
	var ear_tick := fmod(elapsed, 5.3)
	var ear_flick := sin(clampf(ear_tick, 0.0, 0.35) / 0.35 * PI) if ear_tick < 0.35 else 0.0
	off["Ear.L"] = Vector3(0.0, 0.0, -0.22 * ear_flick)
	off["Ear.R"] = Vector3(0.0, 0.0, 0.16 * ear_flick)
	off["Tail1"] = Vector3(sin(elapsed * 1.1) * 0.18, sin(elapsed * 0.9) * 0.34, 0.10)
	off["Tail2"] = Vector3(0.0, sin(elapsed * 0.9 + 0.7) * 0.36, 0.06)
	off["Tail3"] = Vector3(0.0, sin(elapsed * 0.9 + 1.4) * 0.40, 0.0)
	off["Tail4"] = Vector3(sin(elapsed * 1.1 + 1.0) * 0.20, sin(elapsed * 0.9 + 2.1) * 0.44, 0.0)
	_set_root_y(_cat_root, _cat_skeleton, ids, _cat_base, root_y)
	_apply_pose(_cat_skeleton, ids, _cat_base, off)
	if _cat_lamp_light:
		_cat_lamp_light.light_energy = 0.0


func _update_cat(dt: float, elapsed: float, player_pos: Vector3, player_indoors: bool) -> void:
	if _cat_root == null:
		return
	var cat_visible := _cabin_visible and not _in_penthouse
	_cat_root.visible = cat_visible
	if not cat_visible:
		return
	if _cat_pet_timer > 0.0:
		_cat_pet_timer = maxf(0.0, _cat_pet_timer - dt)

	var petting := _cat_pet_timer > 0.0
	if not _cat_adopted:
		_cat_resting = false
		var spawn_pos := _local_to_ground(CAT_SPAWN_LOCAL)
		_cat_root.position = Vector3(spawn_pos.x, _cat_root.position.y, spawn_pos.z)
		var d_to_player := Vector2(player_pos.x - _cat_root.position.x, player_pos.z - _cat_root.position.z).length()
		_cat_speed = 0.0
		if d_to_player < 6.5:
			var desired := atan2(player_pos.x - _cat_root.position.x, player_pos.z - _cat_root.position.z)
			_cat_yaw = lerp_angle(_cat_yaw, desired, minf(1.0, dt * 3.0))
		_cat_root.rotation.y = _cat_yaw
		_cat_pose(elapsed, dt, false, false, petting)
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
			_cat_speed = 0.0
		elif dist > CAT_FOLLOW_STOP:
			var speed := 4.6 if dist > 6.0 else (3.4 if dist > 3.0 else 2.2)
			_move_cat_toward(player_pos, dt, speed)
		else:
			_cat_speed = 0.0
			var face_yaw := atan2(player_pos.x - _cat_root.position.x, player_pos.z - _cat_root.position.z)
			_cat_yaw = lerp_angle(_cat_yaw, face_yaw, minf(1.0, dt * 5.0))
			_cat_root.rotation.y = _cat_yaw

	_cat_pose(elapsed, dt, _cat_resting and not petting, _cat_speed > 0.01 and not _cat_resting, petting)


# ======================================================================
# Traveler (A-Yuan)
# ======================================================================

func _traveler_pose(elapsed: float, dt: float, sitting: bool, player_near: bool, talking: bool) -> void:
	if _traveler_skeleton == null:
		return
	var ids := _traveler_bone_ids
	var base := _traveler_base
	var off := {}
	var breath := sin(elapsed * 1.45)
	var sway := sin(elapsed * 0.72)
	var root_y := 0.0
	# Head turn toward the player when close, otherwise toward the fire.
	var look_yaw := 0.0
	var look_pitch := 0.0
	if talking:
		look_yaw = sin(elapsed * 2.1) * 0.08
		look_pitch = sin(elapsed * 1.7) * 0.04
	else:
		look_yaw = sin(elapsed * 0.55) * 0.16 + (0.22 if player_near else -0.10)
		look_pitch = sin(elapsed * 0.43) * 0.05 - (0.06 if sitting else 0.0)
	off["Spine"] = Vector3(breath * 0.022 + (0.06 if sitting else 0.0), 0.0, sway * 0.02)
	off["Chest"] = Vector3(breath * 0.026, 0.0, -sway * 0.015)
	off["Neck"] = Vector3(look_pitch * 0.45, look_yaw * 0.4, 0.0)
	off["Head"] = Vector3(look_pitch + breath * 0.01, look_yaw * 0.6, sin(elapsed * 0.37) * 0.03)
	# Right hand keeps the staff steady; the staff hand counter-rotates a touch with breathing.
	off["UpperArm.R"] = Vector3(breath * 0.014, 0.0, 0.0)
	off["Forearm.R"] = Vector3(-breath * 0.012, 0.0, 0.0)
	if sitting:
		# Seated on the campfire log: drop the hips from standing height to the log top, legs folded forward.
		root_y = TRAVELER_SEAT_HEIGHT - 1.0
		off["Thigh.L"] = Vector3(-1.42, 0.10, 0.10)
		off["Shin.L"] = Vector3(1.38, 0.0, 0.0)
		off["Foot.L"] = Vector3(-0.05, 0.0, 0.0)
		off["Thigh.R"] = Vector3(-1.42, -0.10, -0.10)
		off["Shin.R"] = Vector3(1.38, 0.0, 0.0)
		off["Foot.R"] = Vector3(-0.05, 0.0, 0.0)
		off["UpperArm.L"] = Vector3(-0.42, 0.0, 0.34)
		off["Forearm.L"] = Vector3(-0.62, 0.0, 0.20)
		off["Hand.L"] = Vector3(-0.12, 0.0, 0.0)
	else:
		# Standing: weight shifts gently from foot to foot.
		var shift := sway * 0.022
		off["Hips"] = Vector3(0.0, 0.0, shift)
		off["UpperArm.L"] = Vector3(sin(elapsed * 0.72 + 0.6) * 0.045, 0.0, 0.03 + breath * 0.01)
		off["Forearm.L"] = Vector3(-0.06 + breath * 0.02, 0.0, 0.0)
		off["Hand.L"] = Vector3(breath * 0.04, 0.0, 0.0)
		off["Thigh.L"] = Vector3(0.0, 0.0, shift * 0.4)
		off["Thigh.R"] = Vector3(0.0, 0.0, shift * 0.4)
	# Brief greeting: raise the free left hand and wave while trading.
	if _traveler_greet_t > 0.0:
		var wave := sin(_traveler_greet_t * 9.5) * 0.22
		var lift := clampf(_traveler_greet_t / 0.35, 0.0, 1.0)
		off["UpperArm.L"] = Vector3(-1.35 * lift, 0.0, 0.55 * lift)
		off["Forearm.L"] = Vector3(-1.05 * lift, 0.0, wave * lift)
		off["Hand.L"] = Vector3(0.0, 0.0, wave * 1.4 * lift)
		off["Head"] = off.get("Head", Vector3.ZERO) + Vector3(-0.06 * lift, 0.0, 0.08 * lift)
	_set_root_y(_traveler_root, _traveler_skeleton, ids, base, root_y)
	_apply_pose(_traveler_skeleton, ids, base, off)


func _update_traveler(dt: float, elapsed: float, day: int, night_factor: float, player_pos: Vector3, is_sheltered_cabin: bool) -> void:
	if _traveler_root == null:
		return
	var visiting := _cabin_visible and not _in_penthouse and (day % 2 == 0) and night_factor < 0.84 and not is_sheltered_cabin
	_traveler_present = visiting
	_traveler_root.visible = visiting
	if not visiting:
		return

	# Sits on the campfire log when the player is away; stands up to greet when approached.
	var seat_pos := _local_to_ground(TRAVELER_SEAT_LOCAL)
	var stand_pos := _local_to_ground(TRAVELER_LOCAL)
	var flat_player := Vector2(player_pos.x - stand_pos.x, player_pos.z - stand_pos.z).length()
	if _traveler_sitting:
		if flat_player < 5.2:
			_traveler_sitting = false
	elif flat_player > 6.6:
		_traveler_sitting = true

	var to_player := Vector2(player_pos.x - stand_pos.x, player_pos.z - stand_pos.z)
	var dist_player := to_player.length()
	var spot := seat_pos if _traveler_sitting else stand_pos
	_traveler_root.position = _traveler_root.position.lerp(spot, minf(1.0, dt * 3.2))

	var p := _traveler_root.position
	var desired_yaw := _traveler_yaw
	if dist_player < 6.0:
		desired_yaw = atan2(to_player.x, to_player.y)
	else:
		var fire_pos := _local_to_ground(CAMPFIRE_LOCAL)
		desired_yaw = atan2(fire_pos.x - p.x, fire_pos.z - p.z)
	_traveler_yaw = lerp_angle(_traveler_yaw, desired_yaw, minf(1.0, dt * 2.4))
	_traveler_root.rotation.y = _traveler_yaw

	# Close conversation triggers a short speaking gesture (accessory motion only).
	if _traveler_greet_t > 0.0:
		_traveler_greet_t = maxf(0.0, _traveler_greet_t - dt)
	var talking := dist_player < 3.0
	_traveler_pose(elapsed, dt, _traveler_sitting, dist_player < 6.0, talking)

	if _traveler_lantern_light:
		var flick := 1.15 + 0.22 * sin(elapsed * 6.0) + 0.10 * sin(elapsed * 13.7)
		_traveler_lantern_light.light_energy = flick * (1.0 if night_factor > 0.25 else 0.55)

	if _last_announced_day != day:
		_last_announced_day = day
		traveler_arrived.emit(day)
