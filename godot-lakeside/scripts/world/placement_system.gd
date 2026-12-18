class_name PlacementSystem
extends Node3D

signal item_confirmed(saved_item: Dictionary)
signal placement_cancelled()

const GRID_STEP := 0.25
const ROTATION_STEP := PI * 0.25 # 45 degrees
const FINE_ROTATION_STEP := PI / 12.0 # 15 degrees

var is_active: bool = false
var placed_group: Node3D

var _camera: Camera3D
var _current_blueprint: Dictionary = {}
var _original_item: Dictionary = {}
var _preview_node: Node3D
var _preview_rotation_y: float = 0.0
var _preview_pos: Vector3 = Vector3.ZERO
var _preview_dye_id: String = ""
var _has_valid_position: bool = false
var _anim_time: float = 0.0


func _ready() -> void:
	name = "PlacementSystem"
	placed_group = Node3D.new()
	placed_group.name = "PlacedFurniture"
	add_child(placed_group)


func setup(camera: Camera3D) -> void:
	_camera = camera


func start_placement(blueprint: Dictionary, initial_dye_id: String = "", original: Dictionary = {}) -> void:
	cancel(false)
	_current_blueprint = blueprint.duplicate(true)
	_original_item = original
	_preview_rotation_y = float(original.get("rotationY", 0.0))
	_preview_dye_id = initial_dye_id if not initial_dye_id.is_empty() else str(_current_blueprint.get("dyeId", ""))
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


func rotate_fine_left() -> void:
	if not is_active:
		return
	_preview_rotation_y += FINE_ROTATION_STEP


func rotate_fine_right() -> void:
	if not is_active:
		return
	_preview_rotation_y -= FINE_ROTATION_STEP


func cycle_dye() -> String:
	_preview_dye_id = CraftCatalog.get_next_dye_id(_preview_dye_id)
	return _preview_dye_id


func get_dye_id() -> String:
	return _preview_dye_id


func confirm() -> bool:
	if not is_active or _current_blueprint.is_empty() or not _has_valid_position:
		return false

	var bp := _current_blueprint.duplicate(true)
	var saved := {
		"instanceId": "%s_%d" % [str(bp.get("id", "item")), Time.get_ticks_msec()],
		"blueprint": bp,
		"position": [_preview_pos.x, _preview_pos.y, _preview_pos.z],
		"rotationY": _preview_rotation_y,
		"dyeId": _preview_dye_id,
	}

	# Keep identity and lived-in state (light switches, flower growth) on moves.
	if not _original_item.is_empty():
		saved["instanceId"] = _original_item.get("instanceId", saved["instanceId"])
		saved.merge(_original_item, false)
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
	var bp_original: Dictionary = saved.get("blueprint", {})
	var bp: Dictionary = bp_original.duplicate(true)
	var dye_id := str(saved.get("dyeId", bp.get("dyeId", "")))
	if not dye_id.is_empty() and dye_id != "natural":
		bp["dyeId"] = dye_id
	else:
		bp.erase("dyeId")
	var node := MeshBuilder.build_blueprint(bp, false)
	var pos_arr: Array = saved.get("position", [0.0, Cabin.FLOOR_Y, 0.0])
	node.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	node.rotation.y = float(saved.get("rotationY", 0.0))
	var inst_id := str(saved.get("instanceId", ""))
	node.set_meta("instance_id", inst_id)
	node.set_meta("blueprint_id", str(bp.get("id", "")))
	node.set_meta("dye_id", dye_id)
	placed_group.add_child(node)
	if saved.has("isLit") and not bool(saved["isLit"]):
		set_placed_light(inst_id, false)
	if bool(bp.get("growable", false)) or saved.has("growthStage"):
		apply_plant_growth(inst_id, int(saved.get("growthStage", 0)))
	return node


func get_placed_node(instance_id: String) -> Node3D:
	for child in placed_group.get_children():
		if child is Node3D and str(child.get_meta("instance_id", "")) == instance_id:
			return child as Node3D
	return null


func set_placed_light(instance_id: String, lit: bool) -> void:
	var node := get_placed_node(instance_id)
	if node == null:
		return
	var light_node := node.get_node_or_null("BlueprintLight")
	if light_node is OmniLight3D:
		(light_node as OmniLight3D).visible = lit
	_set_emissive_recursive(node, 1.5 if lit else 0.0)


func trigger_placed_steam(instance_id: String, tint: Color = Color(0.98, 0.96, 0.94, 0.34), lifetime: float = 14.0, origin_y: float = 0.98, scale_mult: float = 1.0) -> void:
	var node := get_placed_node(instance_id)
	if node == null:
		return
	var existing := node.get_node_or_null("HotDrinkSteam")
	if existing is GPUParticles3D:
		var gp := existing as GPUParticles3D
		gp.emitting = true
		gp.set_meta("steam_timer", lifetime)
		gp.position.y = origin_y
		gp.scale = Vector3.ONE * scale_mult
		var dq := gp.draw_pass_1 as QuadMesh
		if dq and dq.material is StandardMaterial3D:
			(dq.material as StandardMaterial3D).albedo_color = tint
		return

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.06
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 16.0
	proc.initial_velocity_min = 0.22
	proc.initial_velocity_max = 0.42
	proc.gravity = Vector3(0.04, 0.08, 0.02)
	proc.scale_min = 0.4
	proc.scale_max = 1.1

	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.18)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = ProceduralTextures.create_soft_circle_texture(24)
	mat.albedo_color = tint
	quad.material = mat

	var steam := GPUParticles3D.new()
	steam.name = "HotDrinkSteam"
	steam.position = Vector3(0.0, origin_y, 0.0)
	steam.amount = 18
	steam.lifetime = 2.4
	steam.process_material = proc
	steam.draw_pass_1 = quad
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.emitting = true
	steam.scale = Vector3.ONE * scale_mult
	steam.set_meta("steam_timer", lifetime)
	node.add_child(steam)


func boost_placed_fire(instance_id: String, duration: float = 75.0) -> void:
	var node := get_placed_node(instance_id)
	if node == null:
		return
	node.set_meta("fire_boost", minf(240.0, float(node.get_meta("fire_boost", 0.0)) + duration))
	var light_node := node.get_node_or_null("BlueprintLight")
	if light_node is OmniLight3D and not light_node.has_meta("base_energy"):
		light_node.set_meta("base_energy", (light_node as OmniLight3D).light_energy)
	_ensure_fire_embers(node)


func _ensure_fire_embers(node: Node3D) -> void:
	var existing := node.get_node_or_null("FireBoostEmbers")
	if existing is GPUParticles3D:
		(existing as GPUParticles3D).emitting = true
		return
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.16
	proc.direction = Vector3(0.05, 1.0, 0.05).normalized()
	proc.spread = 22.0
	proc.initial_velocity_min = 0.6
	proc.initial_velocity_max = 1.5
	proc.gravity = Vector3(0.0, 0.3, 0.0)
	proc.scale_min = 0.5
	proc.scale_max = 1.1

	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.055)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = ProceduralTextures.create_soft_circle_texture(16)
	mat.albedo_color = Color(1.0, 0.66, 0.26, 0.95)
	quad.material = mat

	var embers := GPUParticles3D.new()
	embers.name = "FireBoostEmbers"
	embers.position = Vector3(0.0, 0.42, 0.08)
	embers.amount = 20
	embers.lifetime = 1.5
	embers.process_material = proc
	embers.draw_pass_1 = quad
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.emitting = true
	node.add_child(embers)


func apply_plant_growth(instance_id: String, stage: int) -> void:
	var node := get_placed_node(instance_id)
	if node == null:
		return
	var old_growth := node.get_node_or_null("PlantGrowth")
	if old_growth:
		node.remove_child(old_growth)
		old_growth.queue_free()

	var clamped := clampi(stage, 0, 3)
	if clamped <= 0:
		return

	var growth := Node3D.new()
	growth.name = "PlantGrowth"
	var blueprint_id := str(node.get_meta("blueprint_id", ""))
	var small := blueprint_id == "cat_herb_box"
	var scale_factor := 0.52 if small else 1.0
	var base_y := 0.23 if small else (0.32 if blueprint_id == "cat_herb_planter" else 0.48)
	var colors: Array[Color] = [Color("#ff97ab"), Color("#ffca52"), Color("#b8a2ff")]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in range(3):
		var base := Vector3((idx - 1) * 0.33 * scale_factor, base_y - 0.01, 0.0)
		var height := (0.09 * clamped + 0.025 * (idx % 2)) * scale_factor
		var tip := base + Vector3(0.018 * (idx - 1) * scale_factor, height, 0)
		for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var w := axis * 0.006 * scale_factor
			_plant_triangle(surface, base - w, base + w, tip + w, Color("#528237"))
			_plant_triangle(surface, base - w, tip + w, tip - w, Color("#528237"))
		for j in range(2 if clamped == 1 else 8):
			var start := base.lerp(tip, 0.68 if clamped == 1 else 0.14 + j * 0.105)
			var length := (0.073 if clamped == 1 else 0.162 - j * 0.01) * scale_factor
			var angle := idx * 0.8 + j * (PI if clamped == 1 else 2.4)
			var green := Color("#367341").lerp(Color("#a7cd57"), start.distance_to(base) / height)
			_plant_blade(surface, start, angle, length, green, false)
		if clamped == 3:
			for j in range(9):
				_plant_blade(surface, tip, idx + j * TAU / 9.0, 0.092 * scale_factor, colors[idx], true)
			for j in range(8):
				var a := j * TAU / 8.0
				var r := 0.023 * scale_factor
				_plant_triangle(surface, tip + Vector3.UP * r, tip + Vector3(cos(a), 0, sin(a)) * r,
					tip + Vector3(cos(a + PI / 4), 0, sin(a + PI / 4)) * r, Color("#f5a328"))
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.78
	surface.set_material(mat)
	surface.generate_normals()
	var foliage := MeshInstance3D.new()
	foliage.mesh = surface.commit()
	growth.add_child(foliage)
	node.add_child(growth)


# Fold the two halves along a raised midrib. All three plants share one mesh.
func _plant_blade(surface: SurfaceTool, start: Vector3, angle: float, length: float, color: Color, petal: bool) -> void:
	var direction := Vector3(cos(angle), 0, sin(angle))
	var side := direction.cross(Vector3.UP) * length * 0.24
	var center := start + (direction * (0.68 if petal else 0.48) + Vector3.UP * (0.19 if petal else 0.42)) * length
	var end := start + (direction + Vector3.UP * (0.32 if petal else 0.26)) * length
	var ridge := center + Vector3.UP * length * 0.09
	for sign_x: float in [-1.0, 1.0]:
		var edge := center + side * sign_x
		var shoulder := start.lerp(edge, 0.5) + side * sign_x * 0.32
		var lip := edge.lerp(end, 0.65) + side * sign_x * (0.42 if petal else 0.12)
		_plant_triangle(surface, start, shoulder, ridge, color.darkened(0.25))
		_plant_triangle(surface, shoulder, edge, ridge, color.darkened(0.08))
		_plant_triangle(surface, ridge, edge, lip, color)
		_plant_triangle(surface, ridge, lip, end, color.lightened(0.12))


func _plant_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


func update_placed_animations(dt: float, vinyl_playing: bool) -> void:
	_anim_time += dt
	for child in placed_group.get_children():
		if not (child is Node3D):
			continue
		var np := child as Node3D
		var fire_boost := float(np.get_meta("fire_boost", 0.0))
		if fire_boost >= 0.0 and (np.has_meta("fire_boost") or np.get_node_or_null("BlueprintLight") != null):
			var light_node := np.get_node_or_null("BlueprintLight")
			if light_node is OmniLight3D:
				var ol := light_node as OmniLight3D
				if not ol.has_meta("base_energy"):
					ol.set_meta("base_energy", ol.light_energy)
				if fire_boost > 0.0:
					fire_boost = maxf(0.0, fire_boost - dt)
					np.set_meta("fire_boost", fire_boost)
				var ratio := clampf(fire_boost / 20.0, 0.0, 1.0)
				var base_e := float(ol.get_meta("base_energy"))
				var flicker := 1.0 + sin(_anim_time * 9.5) * 0.05 + sin(_anim_time * 17.3) * 0.03
				ol.light_energy = base_e * (1.0 + ratio * 0.42 * flicker)
				var embers := np.get_node_or_null("FireBoostEmbers") as GPUParticles3D
				if embers and fire_boost <= 0.0 and embers.emitting:
					embers.emitting = false
		var steam := child.get_node_or_null("HotDrinkSteam")
		if steam is GPUParticles3D:
			var gp := steam as GPUParticles3D
			if gp.emitting:
				var rem := float(gp.get_meta("steam_timer", 0.0)) - dt
				gp.set_meta("steam_timer", rem)
				if rem <= 0.0:
					gp.emitting = false
		if vinyl_playing and child.name.find("vinyl") != -1:
			var content := child.get_node_or_null("Content")
			if content and content.get_child_count() > 2:
				var disc := content.get_child(2)
				if disc is Node3D:
					(disc as Node3D).rotation.y += dt * 1.8


func _set_emissive_recursive(node: Node, energy: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			var sm := mi.material_override as StandardMaterial3D
			if sm.emission_enabled:
				sm.emission_energy_multiplier = energy
	for c in node.get_children():
		_set_emissive_recursive(c, energy)


func clear_all_placed() -> void:
	for child in placed_group.get_children():
		child.queue_free()


func remove_placed_item(instance_id: String) -> bool:
	for child in placed_group.get_children():
		if str(child.get_meta("instance_id", "")) == instance_id:
			placed_group.remove_child(child)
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
			if placement_type == "ceiling":
				var bs: Array = _current_blueprint.get("boundingSize", [0.8, 0.6, 0.8])
				var h := float(bs[1]) if bs.size() > 1 else 0.6
				y = snappedf(hit_pos.y - h, 0.01)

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
	_original_item = {}
	is_active = false
	_has_valid_position = false
