class_name MailboxSystem
extends Node3D

## Cozy Traveler's Mailbox outside the cabin for friendly barter letters
## tying together photography, fishing, expeditions, storm crates, and tool gathering.

const LOCAL_OFFSET := Vector3(-2.55, 0.0, 4.35)

var order_index: int = 0
var baseline_stat_value: int = 0
var completed_count: int = 0

var _root: Node3D
var _flag_pivot: Node3D
var _ready_light: OmniLight3D
var _ring_mesh: MeshInstance3D
var _ring_mat: StandardMaterial3D


func _ready() -> void:
	name = "TravelerMailbox"
	_build_visual()


func _build_visual() -> void:
	_root = Node3D.new()
	add_child(_root)

	var post_mat := ProceduralTextures.make_material("wood_planks", Color(0.56, 0.39, 0.25), 0.88, 0.0, Vector3(1.0, 2.0, 1.0), "wood_planks_normal", 0.5)
	var box_mat := StandardMaterial3D.new()
	box_mat.albedo_color = Color(0.24, 0.42, 0.48)
	box_mat.roughness = 0.62
	box_mat.metallic = 0.18
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.76, 0.58, 0.36)
	roof_mat.roughness = 0.72
	var flag_mat := StandardMaterial3D.new()
	flag_mat.albedo_color = Color(0.92, 0.28, 0.22)
	flag_mat.roughness = 0.48

	# Post
	var post_m := CylinderMesh.new()
	post_m.top_radius = 0.07
	post_m.bottom_radius = 0.085
	post_m.height = 1.15
	var post := MeshInstance3D.new()
	post.mesh = post_m
	post.material_override = post_mat
	post.position = Vector3(0.0, 0.58, 0.0)
	_root.add_child(post)

	# Mailbox body
	var body_m := BoxMesh.new()
	body_m.size = Vector3(0.36, 0.30, 0.54)
	var body := MeshInstance3D.new()
	body.mesh = body_m
	body.material_override = box_mat
	body.position = Vector3(0.0, 1.24, 0.0)
	_root.add_child(body)

	# Sloped lid cap
	var lid_m := BoxMesh.new()
	lid_m.size = Vector3(0.42, 0.06, 0.58)
	var lid := MeshInstance3D.new()
	lid.mesh = lid_m
	lid.material_override = roof_mat
	lid.position = Vector3(0.0, 1.41, 0.0)
	_root.add_child(lid)

	# Animated red flag
	_flag_pivot = Node3D.new()
	_flag_pivot.position = Vector3(0.20, 1.24, 0.10)
	_root.add_child(_flag_pivot)

	var stem_m := BoxMesh.new()
	stem_m.size = Vector3(0.025, 0.28, 0.03)
	var stem := MeshInstance3D.new()
	stem.mesh = stem_m
	stem.material_override = flag_mat
	stem.position = Vector3(0.0, 0.14, 0.0)
	_flag_pivot.add_child(stem)

	var tip_m := BoxMesh.new()
	tip_m.size = Vector3(0.028, 0.09, 0.12)
	var tip := MeshInstance3D.new()
	tip.mesh = tip_m
	tip.material_override = flag_mat
	tip.position = Vector3(0.0, 0.24, -0.04)
	_flag_pivot.add_child(tip)

	# Soft warm indicator light
	_ready_light = OmniLight3D.new()
	_ready_light.position = Vector3(0.0, 1.56, 0.0)
	_ready_light.light_color = Color(1.0, 0.85, 0.48)
	_ready_light.light_energy = 1.2
	_ready_light.omni_range = 3.6
	_root.add_child(_ready_light)

	# Subtle ground ring
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.72
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(1.0, 0.84, 0.48, 0.45)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(1.0, 0.84, 0.48)
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.mesh = torus
	_ring_mesh.material_override = _ring_mat
	_ring_mesh.position = Vector3(0.0, 0.08, 0.0)
	_ring_mesh.scale = Vector3(1.0, 0.18, 1.0)
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(_ring_mesh)


func sync_to_cabin(cabin_pos: Vector3, cabin_visible: bool, cabin_yaw: float, terrain: TerrainLake) -> void:
	visible = cabin_visible
	if not visible:
		return
	var rotated := LOCAL_OFFSET.rotated(Vector3.UP, cabin_yaw)
	var wx := cabin_pos.x + rotated.x
	var wz := cabin_pos.z + rotated.z
	var wy := terrain.get_height_at(wx, wz)
	global_position = Vector3(wx, wy, wz)
	rotation.y = cabin_yaw


func get_current_order() -> Dictionary:
	var list := BackpackData.MAILBOX_ORDERS
	if list.is_empty():
		return {}
	return list[order_index % list.size()]


# Keep the letter separate from the rotating barter order and its baseline.
func remember_vase(stats: Dictionary, bp: Dictionary) -> bool:
	if bp.get("flowerForm") != "vase" or stats.has("firstVase") or stats.get("pressedFlower", false):
		return false
	var sample: Dictionary = bp.get("flowerMemory", {})
	if sample.is_empty():
		return false
	stats["firstVase"] = sample.duplicate()
	return true


func has_letter(stats: Dictionary) -> bool:
	return stats.has("firstVase") and not stats.get("pressedFlower", false)


func get_order_status(stats: Dictionary) -> Dictionary:
	if has_letter(stats):
		var sample: Dictionary = stats.firstVase
		return {"letter": true, "ready": true, "order": {
			"sender": "行者阿远", "title": "倒木旁的那一点粉色",
			"body": "上次路过，瞧见你那只青瓷瓶。第 %d 天，湖畔%s，你从%s带回的花，我也认得。那年我在那儿歇脚，醒来时，袖口沾了两片花瓣。\n我把它们夹在地图里，今天照着描了张图。挂在屋里吧。—— 阿远" % [
				int(sample.get("day", 0)) + 1, BiomeConfig.get_weather_label(sample.get("weather", "clear")), sample.get("source", "松林倒木堆")]}}
	var order := get_current_order()
	if order.is_empty():
		return {}
	var stat_key := str(order.get("stat", ""))
	var cur_val := int(stats.get(stat_key, 0))
	var delta_target := int(order.get("deltaTarget", 1))
	var progress := maxi(0, cur_val - baseline_stat_value)
	var ready := progress >= delta_target
	return {
		"order": order,
		"progress": mini(progress, delta_target),
		"target": delta_target,
		"ready": ready,
		"completedCount": completed_count,
	}


func claim_current_order(stats: Dictionary) -> Array[Dictionary]:
	var status := get_order_status(stats)
	if status.get("letter", false) or status.is_empty() or not bool(status.get("ready", false)):
		return []
	var order: Dictionary = status["order"]
	var rewards: Array[Dictionary] = []
	for r_v in order.get("rewards", []):
		if r_v is Dictionary:
			rewards.append((r_v as Dictionary).duplicate(true))
	completed_count += 1
	order_index = (order_index + 1) % BackpackData.MAILBOX_ORDERS.size()
	var next_order := get_current_order()
	var next_stat := str(next_order.get("stat", ""))
	baseline_stat_value = int(stats.get(next_stat, 0))
	return rewards


func reset_for_new_journey(stats: Dictionary) -> void:
	order_index = 0
	completed_count = 0
	var first := get_current_order()
	baseline_stat_value = int(stats.get(str(first.get("stat", "")), 0))


func serialize() -> Dictionary:
	return {
		"orderIndex": order_index,
		"baselineStat": baseline_stat_value,
		"completedCount": completed_count,
	}


func deserialize(data: Dictionary, stats: Dictionary) -> void:
	if data.is_empty():
		reset_for_new_journey(stats)
		return
	order_index = int(data.get("orderIndex", 0))
	completed_count = int(data.get("completedCount", 0))
	baseline_stat_value = int(data.get("baselineStat", 0))


func is_player_near(player_pos: Vector3) -> bool:
	if not visible:
		return false
	return Vector2(player_pos.x - global_position.x, player_pos.z - global_position.z).length() < 2.85


func update_mailbox(dt: float, elapsed: float, stats: Dictionary, has_clue: bool = false) -> void:
	if not visible:
		return
	var status := get_order_status(stats)
	var ready := bool(status.get("ready", false)) or has_clue
	var target_rot_x := 0.0 if ready else -1.15
	if _flag_pivot:
		_flag_pivot.rotation.x = lerpf(_flag_pivot.rotation.x, target_rot_x, minf(1.0, dt * 6.0))
	if _ready_light:
		_ready_light.light_energy = (1.6 + 0.5 * sin(elapsed * 3.8)) if ready else 0.35
	if _ring_mat:
		var alpha := (0.42 + 0.25 * (0.5 + 0.5 * sin(elapsed * 3.0))) if ready else 0.16
		_ring_mat.albedo_color = Color(1.0, 0.84, 0.46, alpha)
