class_name PlacementSystem
extends Node3D

signal item_confirmed(saved_item: Dictionary)
signal placement_cancelled()

const GRID_STEP := 0.25
const ROTATION_STEP := PI * 0.25 # 45 degrees

var is_active: bool = false
var placed_group: Node3D

var _camera: Camera3D
var _current_blueprint: Dictionary = {}
var _preview_node: Node3D
var _preview_rotation_y: float = 0.0
var _preview_pos: Vector3 = Vector3.ZERO
var _has_valid_position: bool = false


func _ready() -> void:
	name = "PlacementSystem"
	placed_group = Node3D.new()
	placed_group.name = "PlacedFurniture"
	add_child(placed_group)


func setup(camera: Camera3D) -> void:
	_camera = camera


func start_placement(blueprint: Dictionary) -> void:
	cancel(false)
	_current_blueprint = blueprint.duplicate(true)
	_preview_rotation_y = 0.0
	is_active = true

	_preview_node = MeshBuilder.build_blueprint(_current_blueprint, true)
	_preview_node.visible = false
	add_child(_preview_node)


func rotate_left() -> void:
	if not is_active:
		return
	_preview_rotation_y += ROTATION_STEP


func rotate_right() -> void:
	if not is_active:
		return
	_preview_rotation_y -= ROTATION_STEP


func confirm() -> bool:
	if not is_active or _current_blueprint.is_empty() or not _has_valid_position:
		return false

	var bp := _current_blueprint.duplicate(true)
	var saved := {
		"instanceId": "%s_%d" % [str(bp.get("id", "item")), Time.get_ticks_msec()],
		"blueprint": bp,
		"position": [_preview_pos.x, _preview_pos.y, _preview_pos.z],
		"rotationY": _preview_rotation_y,
	}

	spawn_placed_item(saved)
	_cleanup_preview()
	item_confirmed.emit(saved)
	return true


func cancel(notify: bool = true) -> void:
	if not is_active:
		return
	_cleanup_preview()
	if notify:
		placement_cancelled.emit()


func spawn_placed_item(saved: Dictionary) -> Node3D:
	var bp: Dictionary = saved.get("blueprint", {})
	var node := MeshBuilder.build_blueprint(bp, false)
	var pos_arr: Array = saved.get("position", [0.0, Cabin.FLOOR_Y, 0.0])
	node.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	node.rotation.y = float(saved.get("rotationY", 0.0))
	node.set_meta("instance_id", str(saved.get("instanceId", "")))
	placed_group.add_child(node)
	return node


func clear_all_placed() -> void:
	for child in placed_group.get_children():
		child.queue_free()


func remove_placed_item(instance_id: String) -> bool:
	for child in placed_group.get_children():
		if str(child.get_meta("instance_id", "")) == instance_id:
			child.queue_free()
			return true
	return false


func get_aimed_placed_item_id() -> String:
	if is_active or _camera == null:
		return ""
	var space_state := get_world_3d().direct_space_state
	var origin := _camera.global_position
	var forward := -_camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * 4.8, Cabin.LAYER_WORLD | Cabin.LAYER_SURFACE)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		return ""
	var col: Variant = hit.get("collider", null)
	if col is Node:
		var curr: Node = col as Node
		while curr != null:
			if curr.has_meta("instance_id"):
				return str(curr.get_meta("instance_id", ""))
			curr = curr.get_parent()
	return ""


func update_preview() -> void:
	if not is_active or _preview_node == null or _camera == null:
		return

	var space_state := get_world_3d().direct_space_state
	var origin := _camera.global_position
	var forward := -_camera.global_basis.z
	var to_pos := origin + forward * 7.5

	var placement_type := str(_current_blueprint.get("placement", "floor"))
	var mask := _get_mask_for_placement(placement_type)

	var query := PhysicsRayQueryParameters3D.create(origin, to_pos, mask)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space_state.intersect_ray(query)

	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"]
		var hit_normal: Vector3 = hit.get("normal", Vector3.UP)

		if placement_type == "wall" and absf(hit_normal.y) < 0.35:
			var wall_step := 0.125
			var wx := roundf(hit_pos.x / wall_step) * wall_step if absf(hit_normal.x) < 0.5 else hit_pos.x
			var wz := roundf(hit_pos.z / wall_step) * wall_step if absf(hit_normal.z) < 0.5 else hit_pos.z
			var wy := clampf(roundf(hit_pos.y / wall_step) * wall_step, Cabin.FLOOR_Y + 0.5, Cabin.FLOOR_Y + 2.35)
			_preview_pos = Vector3(wx, wy, wz) + hit_normal * 0.035
			_preview_rotation_y = atan2(hit_normal.x, hit_normal.z)
			_preview_node.position = _preview_pos
			_preview_node.rotation.y = _preview_rotation_y
			_preview_node.visible = true
			_has_valid_position = true
		elif hit_normal.y > 0.65 or placement_type == "ceiling":
			var step := 0.125 if placement_type == "surface" else GRID_STEP
			var snapped_x := roundf(hit_pos.x / step) * step
			var snapped_z := roundf(hit_pos.z / step) * step
			var y := snappedf(hit_pos.y, 0.01)

			_preview_pos = Vector3(snapped_x, y, snapped_z)
			_preview_node.position = _preview_pos
			_preview_node.rotation.y = _preview_rotation_y
			_preview_node.visible = true
			_has_valid_position = true
		else:
			_place_fallback(origin, forward)
	else:
		_place_fallback(origin, forward)


func _place_fallback(origin: Vector3, forward: Vector3) -> void:
	var approx := origin + forward * 2.3
	var snapped_x := roundf(approx.x / GRID_STEP) * GRID_STEP
	var snapped_z := roundf(approx.z / GRID_STEP) * GRID_STEP
	_preview_pos = Vector3(snapped_x, Cabin.FLOOR_Y, snapped_z)
	_preview_node.position = _preview_pos
	_preview_node.rotation.y = _preview_rotation_y
	_preview_node.visible = true
	_has_valid_position = true


func _get_mask_for_placement(placement_type: String) -> int:
	match placement_type:
		"wall":
			return Cabin.LAYER_WALL | Cabin.LAYER_WORLD
		"surface":
			return Cabin.LAYER_SURFACE | Cabin.LAYER_FLOOR | Cabin.LAYER_WORLD
		"ceiling":
			return Cabin.LAYER_CEILING | Cabin.LAYER_FLOOR
		_:
			return Cabin.LAYER_FLOOR | Cabin.LAYER_SURFACE | Cabin.LAYER_WORLD


func _cleanup_preview() -> void:
	if _preview_node:
		_preview_node.queue_free()
		_preview_node = null
	_current_blueprint = {}
	is_active = false
	_has_valid_position = false
