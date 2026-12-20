class_name PlacementSystem
extends Node3D

signal item_confirmed(saved_item: Dictionary)
signal placement_cancelled()
signal placed_items_changed()
signal preview_state_changed(valid: bool, reason: String, angle_deg: int)
signal placement_rejected(reason: String)

const GRID_STEP := 0.25
const ROTATION_STEP := PI * 0.25 # 45 degrees
const FINE_ROTATION_STEP := PI / 12.0 # 15 degrees

const FLAME_SHADER := preload("res://shaders/flame.gdshader")
const FIRE_BLUEPRINTS: Array[String] = ["cat_stone_fireplace", "cat_modern_stone_fireplace"]
const CURTAIN_ID := "cat_linen_curtains"

var is_active: bool = false
var placed_group: Node3D
var spawn_on_confirm: bool = true
var allow_fallback: bool = true
var position_validator: Callable = Callable()
var invalid_boundary_reason: String = "超出可摆放区域"

var _camera: Camera3D
var _current_blueprint: Dictionary = {}
var _original_item: Dictionary = {}
var _preview_node: Node3D
var _preview_rotation_y: float = 0.0
var _preview_pos: Vector3 = Vector3.ZERO
var _preview_dye_id: String = ""
var _has_valid_position: bool = false
var _invalid_reason: String = ""
var _preview_visual_valid: bool = true
var _preview_valid_mat: StandardMaterial3D
var _preview_invalid_mat: StandardMaterial3D
var _footprint_valid_mat: StandardMaterial3D
var _footprint_invalid_mat: StandardMaterial3D
var _footprint_mesh: MeshInstance3D
var _last_emitted_valid: bool = false
var _last_emitted_reason: String = "__init__"
var _last_emitted_angle: int = -1
var _anim_time: float = 0.0
var _light_bounce: OmniLight3D
var _light_bounce_target: float = 0.0
var _light_bounce_lit: bool = false


func _ready() -> void:
	name = "PlacementSystem"
	placed_group = Node3D.new()
	placed_group.name = "PlacedFurniture"
	add_child(placed_group)


func setup(camera: Camera3D) -> void:
	_camera = camera


func start_placement(blueprint: Dictionary, initial_dye_id: String = "", original: Dictionary = {}) -> void:
	cancel(false)
	_ensure_preview_materials()
	_current_blueprint = blueprint.duplicate(true)
	_original_item = original
	_preview_rotation_y = float(original.get("rotationY", 0.0))
	_preview_dye_id = initial_dye_id if not initial_dye_id.is_empty() else str(_current_blueprint.get("dyeId", ""))
	is_active = true
	_has_valid_position = false
	_invalid_reason = ""
	_preview_visual_valid = true
	_last_emitted_reason = "__init__"
	_last_emitted_angle = -1

	_preview_node = MeshBuilder.build_blueprint(_current_blueprint, true)
	MeshBuilder.apply_preview_material(_preview_node, _preview_valid_mat)
	_attach_footprint_guide(_preview_node)
	_preview_node.visible = false
	add_child(_preview_node)


func _ensure_preview_materials() -> void:
	if _preview_valid_mat == null:
		_preview_valid_mat = MeshBuilder.create_preview_material(true)
	if _preview_invalid_mat == null:
		_preview_invalid_mat = MeshBuilder.create_preview_material(false)
	if _footprint_valid_mat == null:
		_footprint_valid_mat = StandardMaterial3D.new()
		_footprint_valid_mat.albedo_color = Color(0.24, 0.92, 0.50, 0.28)
		_footprint_valid_mat.emission_enabled = true
		_footprint_valid_mat.emission = Color(0.18, 0.72, 0.38, 1.0)
		_footprint_valid_mat.emission_energy_multiplier = 0.8
		_footprint_valid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_footprint_valid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_footprint_valid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _footprint_invalid_mat == null:
		_footprint_invalid_mat = StandardMaterial3D.new()
		_footprint_invalid_mat.albedo_color = Color(0.96, 0.24, 0.22, 0.34)
		_footprint_invalid_mat.emission_enabled = true
		_footprint_invalid_mat.emission = Color(0.86, 0.18, 0.16, 1.0)
		_footprint_invalid_mat.emission_energy_multiplier = 1.0
		_footprint_invalid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_footprint_invalid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_footprint_invalid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


func _attach_footprint_guide(preview_root: Node3D) -> void:
	_footprint_mesh = null
	var placement_type := str(_current_blueprint.get("placement", "floor"))
	if placement_type == "wall" or placement_type == "ceiling":
		return
	var aabb := _get_preview_local_aabb(preview_root)
	var quad := PlaneMesh.new()
	quad.size = Vector2(maxf(0.22, aabb.size.x + 0.04), maxf(0.22, aabb.size.z + 0.04))
	var mi := MeshInstance3D.new()
	mi.name = "PlacementFootprint"
	mi.mesh = quad
	mi.material_override = _footprint_valid_mat
	var center := aabb.get_center()
	mi.position = Vector3(center.x, 0.014, center.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preview_root.add_child(mi)
	_footprint_mesh = mi


func _get_preview_local_aabb(preview_root: Node3D) -> AABB:
	if preview_root != null and preview_root.has_meta("local_aabb"):
		var raw: Variant = preview_root.get_meta("local_aabb")
		if raw is AABB:
			return raw as AABB
	var bs: Array = _current_blueprint.get("boundingSize", [0.6, 0.8, 0.6])
	var sz := Vector3(
		float(bs[0]) if bs.size() > 0 else 0.6,
		float(bs[1]) if bs.size() > 1 else 0.8,
		float(bs[2]) if bs.size() > 2 else 0.6
	)
	return AABB(Vector3(-sz.x * 0.5, 0.0, -sz.z * 0.5), sz)


func _set_preview_visual_valid(valid: bool) -> void:
	if _preview_node == null or _preview_visual_valid == valid:
		return
	_preview_visual_valid = valid
	var target_mat := _preview_valid_mat if valid else _preview_invalid_mat
	var content := _preview_node.get_node_or_null("Content")
	if content != null:
		MeshBuilder.apply_preview_material(content, target_mat)
	else:
		MeshBuilder.apply_preview_material(_preview_node, target_mat)
	if _footprint_mesh != null and is_instance_valid(_footprint_mesh):
		_footprint_mesh.material_override = _footprint_valid_mat if valid else _footprint_invalid_mat


func _emit_preview_state_if_needed() -> void:
	var angle_deg := get_preview_rotation_degrees()
	if _last_emitted_valid != _has_valid_position or _last_emitted_reason != _invalid_reason or _last_emitted_angle != angle_deg:
		_last_emitted_valid = _has_valid_position
		_last_emitted_reason = _invalid_reason
		_last_emitted_angle = angle_deg
		preview_state_changed.emit(_has_valid_position, _invalid_reason, angle_deg)


func get_preview_rotation_degrees() -> int:
	return posmod(roundi(rad_to_deg(_preview_rotation_y)), 360)


func is_valid_position() -> bool:
	return _has_valid_position


func get_invalid_reason() -> String:
	return _invalid_reason


func rotate_left() -> void:
	if not is_active:
		return
	_preview_rotation_y = wrapf(_preview_rotation_y + ROTATION_STEP, 0.0, TAU)
	if _preview_node != null:
		_preview_node.rotation.y = _preview_rotation_y
	update_preview()


func rotate_right() -> void:
	if not is_active:
		return
	_preview_rotation_y = wrapf(_preview_rotation_y - ROTATION_STEP, 0.0, TAU)
	if _preview_node != null:
		_preview_node.rotation.y = _preview_rotation_y
	update_preview()


func rotate_fine_left() -> void:
	if not is_active:
		return
	_preview_rotation_y = wrapf(_preview_rotation_y + FINE_ROTATION_STEP, 0.0, TAU)
	if _preview_node != null:
		_preview_node.rotation.y = _preview_rotation_y
	update_preview()


func rotate_fine_right() -> void:
	if not is_active:
		return
	_preview_rotation_y = wrapf(_preview_rotation_y - FINE_ROTATION_STEP, 0.0, TAU)
	if _preview_node != null:
		_preview_node.rotation.y = _preview_rotation_y
	update_preview()


func cycle_dye() -> String:
	_preview_dye_id = CraftCatalog.get_next_dye_id(_preview_dye_id)
	return _preview_dye_id


func get_dye_id() -> String:
	return _preview_dye_id


func confirm() -> bool:
	if not is_active or _current_blueprint.is_empty():
		return false
	if _preview_node != null and _camera != null:
		update_preview()
	if not _has_valid_position:
		placement_rejected.emit(_invalid_reason if not _invalid_reason.is_empty() else "当前位置无法摆放")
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
	if spawn_on_confirm:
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
	if FIRE_BLUEPRINTS.has(CraftCatalog.catalog_id(bp)):
		_ensure_fire_effects(node)
		var fx := node.get_node_or_null("FireEffects")
		if fx is Node3D:
			(fx as Node3D).visible = bool(saved.get("isLit", true))
	if CraftCatalog.catalog_id(bp) == CURTAIN_ID:
		_ensure_curtain_panels(node)
		set_placed_shield(inst_id, bool(saved.get("shieldClosed", false)))
	elif bool(saved.get("shieldClosed", false)):
		node.set_meta("shield_closed", true)
	placed_items_changed.emit()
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
	var fx := node.get_node_or_null("FireEffects")
	if fx is Node3D:
		(fx as Node3D).visible = lit
	placed_items_changed.emit()


func set_placed_shield(instance_id: String, closed: bool) -> void:
	var node := get_placed_node(instance_id)
	if node == null:
		return
	node.set_meta("shield_closed", closed)
	var panels := node.get_node_or_null("ShieldPanels")
	if panels is Node3D:
		(panels as Node3D).visible = closed
	placed_items_changed.emit()


func is_placed_shield_closed(instance_id: String) -> bool:
	var node := get_placed_node(instance_id)
	return node != null and bool(node.get_meta("shield_closed", false))


func _ensure_curtain_panels(node: Node3D) -> void:
	# The shipped curtain model is one merged mesh whose side panels leave a
	# centre gap. Drawing the curtains adds two centre panels that cover that
	# gap (and block the view out); opening them hides the panels again.
	if node.get_node_or_null("ShieldPanels") != null:
		return
	var grp := Node3D.new()
	grp.name = "ShieldPanels"
	grp.visible = false
	var mat := ProceduralTextures.make_material(
		"fabric", Color(0.50, 0.60, 0.61, 1.0), 0.95, 0.0, Vector3(2.0, 2.0, 2.0), "fabric_normal", 0.7, false
	)
	var fold_mat := ProceduralTextures.make_material(
		"fabric", Color(0.41, 0.50, 0.51, 1.0), 0.97, 0.0, Vector3(2.0, 2.0, 2.0), "fabric_normal", 0.7, false
	)
	for side: float in [-1.0, 1.0]:
		var panel_mesh := BoxMesh.new()
		panel_mesh.size = Vector3(0.46, 1.78, 0.025)
		panel_mesh.material = mat
		var panel := MeshInstance3D.new()
		panel.mesh = panel_mesh
		panel.position = Vector3(0.20 * side, 0.90, 0.095)
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(panel)
		for fold_i in range(3):
			var fold_mesh := BoxMesh.new()
			fold_mesh.size = Vector3(0.032, 1.78, 0.030)
			fold_mesh.material = fold_mat
			var fold := MeshInstance3D.new()
			fold.mesh = fold_mesh
			fold.position = Vector3(0.20 * side + (float(fold_i) - 1.0) * 0.14, 0.90, 0.096)
			fold.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grp.add_child(fold)
	node.add_child(grp)


func update_light_bounce(cabin: Cabin, night_factor: float, sun_dir: Vector3) -> void:
	# Single soft warm bounce light inside the small cabin when any placed lamp
	# or fireplace is burning; cheap stand-in for real GI bounce on furniture.
	if cabin == null or not is_instance_valid(cabin):
		return
	if _light_bounce == null:
		_light_bounce = OmniLight3D.new()
		_light_bounce.name = "PlacedWarmBounce"
		_light_bounce.light_color = Color(1.0, 0.68, 0.40)
		_light_bounce.omni_range = 5.6
		_light_bounce.omni_attenuation = 1.4
		_light_bounce.shadow_enabled = false
		_light_bounce.light_specular = 0.15
		add_child(_light_bounce)
	var lit_count := 0
	var total_lights := 0
	var lit_fires := 0
	var total_fires := 0
	for child in placed_group.get_children():
		if not (child is Node3D):
			continue
		var np := child as Node3D
		var light_node := np.get_node_or_null("BlueprintLight") as OmniLight3D
		if light_node == null:
			continue
		var is_fire := np.has_node("FireEffects")
		if is_fire:
			total_fires += 1
			var fx := np.get_node_or_null("FireEffects") as Node3D
			if light_node.visible and fx != null and fx.visible:
				lit_fires += 1
		else:
			total_lights += 1
			if light_node.visible:
				lit_count += 1
	var lit_total := lit_count + lit_fires
	_light_bounce_target = 0.0
	if lit_total > 0 and cabin.stage >= 1:
		var indoor := cabin.is_inside(_light_bounce.global_position) if _light_bounce.is_inside_tree() else false
		if not indoor:
			_light_bounce.position = cabin.to_global(Vector3(0.0, Cabin.FLOOR_Y + 1.25, -0.2))
			indoor = cabin.is_inside(_light_bounce.global_position)
		if indoor:
			var k := clampf(float(lit_total) / 3.0, 0.0, 1.0)
			_light_bounce_target = lerpf(0.45, 1.35, k) * lerpf(0.55, 1.0, night_factor)
	if _light_bounce.visible:
		_light_bounce.light_energy = lerpf(_light_bounce.light_energy, _light_bounce_target, 0.12)
	else:
		_light_bounce.light_energy = _light_bounce_target
	_light_bounce.visible = _light_bounce.light_energy > 0.02


func _ensure_fire_effects(node: Node3D) -> void:
	if node.has_node("FireEffects"):
		return
	var fx := Node3D.new()
	fx.name = "FireEffects"
	var blueprint_id := str(node.get_meta("blueprint_id", ""))
	var is_modern := blueprint_id == "cat_modern_stone_fireplace"
	var origin_y := 0.58 if is_modern else 0.40
	var origin_z := 0.24 if is_modern else 0.07
	var origin_x := 0.0 if is_modern else -0.02

	# Two crossed quads with the procedural flame shader
	var flame_quad := QuadMesh.new()
	flame_quad.size = Vector2(0.86, 0.46) if is_modern else Vector2(0.32, 0.46)
	var flame_mat := ShaderMaterial.new()
	flame_mat.shader = FLAME_SHADER
	flame_mat.set_shader_parameter("u_time", 0.0)
	flame_mat.set_shader_parameter("u_speed", 1.3)
	flame_mat.set_shader_parameter("u_intensity", 1.1)
	flame_mat.set_meta("fire_fx", true)
	for i in range(2):
		var tongue := MeshInstance3D.new()
		tongue.name = "Flame%d" % i
		tongue.mesh = flame_quad
		tongue.material_override = flame_mat
		tongue.position = Vector3(origin_x, origin_y, origin_z)
		tongue.rotation.y = float(i) * PI * 0.5
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(tongue)

	# Rising embers
	var spark_proc := ParticleProcessMaterial.new()
	spark_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spark_proc.emission_sphere_radius = 0.12
	spark_proc.direction = Vector3(0.05, 1.0, 0.08).normalized()
	spark_proc.spread = 20.0
	spark_proc.initial_velocity_min = 0.35
	spark_proc.initial_velocity_max = 0.95
	spark_proc.gravity = Vector3(0.0, 0.22, 0.0)
	spark_proc.scale_min = 0.4
	spark_proc.scale_max = 0.95
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.032, 0.032)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_mat.albedo_texture = ProceduralTextures.create_soft_circle_texture(16)
	spark_mat.albedo_color = Color(1.0, 0.66, 0.28, 0.95)
	spark_mesh.material = spark_mat
	var embers := GPUParticles3D.new()
	embers.name = "Embers"
	embers.position = Vector3(0.0, origin_y + 0.04, origin_z)
	embers.amount = 14
	embers.lifetime = 1.3
	embers.process_material = spark_proc
	embers.draw_pass_1 = spark_mesh
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.add_child(embers)

	# Thin hearth smoke
	var smoke_proc := ParticleProcessMaterial.new()
	smoke_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	smoke_proc.emission_sphere_radius = 0.08
	smoke_proc.direction = Vector3(0.05, 1.0, 0.1).normalized()
	smoke_proc.spread = 10.0
	smoke_proc.initial_velocity_min = 0.22
	smoke_proc.initial_velocity_max = 0.42
	smoke_proc.gravity = Vector3(0.04, 0.08, 0.02)
	smoke_proc.scale_min = 0.35
	smoke_proc.scale_max = 0.7
	var smoke_grad := Gradient.new()
	smoke_grad.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	smoke_grad.colors = PackedColorArray([
		Color(0.95, 0.72, 0.48, 0.0),
		Color(0.80, 0.78, 0.76, 0.16),
		Color(0.78, 0.80, 0.84, 0.08),
		Color(0.80, 0.84, 0.88, 0.0),
	])
	var smoke_ramp := GradientTexture1D.new()
	smoke_ramp.gradient = smoke_grad
	smoke_proc.color_ramp = smoke_ramp
	var smoke_mesh := QuadMesh.new()
	smoke_mesh.size = Vector2(0.42, 0.42)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.billboard_keep_scale = true
	smoke_mat.albedo_texture = ProceduralTextures.create_smoke_wisp_texture(128)
	smoke_mesh.material = smoke_mat
	var smoke := GPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.position = Vector3(0.0, origin_y + 0.30, origin_z - 0.04)
	smoke.amount = 12
	smoke.lifetime = 2.8
	smoke.process_material = smoke_proc
	smoke.draw_pass_1 = smoke_mesh
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.add_child(smoke)

	node.add_child(fx)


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
	growth.add_child(MeshBuilder.plant_mesh(clamped, base_y, scale_factor))
	node.add_child(growth)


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
		var fire_fx := child.get_node_or_null("FireEffects")
		if fire_fx is Node3D and (fire_fx as Node3D).visible:
			for fchild in fire_fx.get_children():
				if fchild is MeshInstance3D:
					var fmat := (fchild as MeshInstance3D).material_override
					if fmat is ShaderMaterial and (fmat as ShaderMaterial).get_meta("fire_fx", false):
						(fmat as ShaderMaterial).set_shader_parameter("u_time", _anim_time)
			var fire_light := child.get_node_or_null("BlueprintLight")
			if fire_light is OmniLight3D:
				var fl := fire_light as OmniLight3D
				if not fl.has_meta("base_energy"):
					fl.set_meta("base_energy", fl.light_energy)
				var base_fl := float(fl.get_meta("base_energy"))
				var fire_flicker := 1.0 + sin(_anim_time * 8.3 + child.position.x) * 0.10 + sin(_anim_time * 15.1) * 0.05
				fl.light_energy = base_fl * fire_flicker
		if vinyl_playing and child.name.find("vinyl") != -1:
			var content := child.get_node_or_null("Content")
			if content and content.get_child_count() > 2:
				var disc := content.get_child(2)
				if disc is Node3D:
					(disc as Node3D).rotation.y += dt * 1.8
	if vinyl_playing:
		get_tree().call_group("vinyl_records", "set_instance_shader_parameter", "spin", _anim_time * 1.8)


func _set_emissive_recursive(node: Node, energy: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.get_instance_shader_parameter("palette") != null:
			mi.set_instance_shader_parameter("power", 1.0 if energy > 0.0 else 0.0)
		if mi.material_override is StandardMaterial3D:
			var sm := mi.material_override as StandardMaterial3D
			if sm.emission_enabled:
				sm.emission_energy_multiplier = energy
	for c in node.get_children():
		_set_emissive_recursive(c, energy)


func clear_all_placed() -> void:
	for child in placed_group.get_children():
		child.queue_free()
	placed_items_changed.emit()


func remove_placed_item(instance_id: String) -> bool:
	for child in placed_group.get_children():
		if str(child.get_meta("instance_id", "")) == instance_id:
			placed_group.remove_child(child)
			child.queue_free()
			placed_items_changed.emit()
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
	var player_rid := RID()
	if _camera.get_parent() != null and _camera.get_parent().get_parent() is CollisionObject3D:
		player_rid = (_camera.get_parent().get_parent() as CollisionObject3D).get_rid()

	var query := PhysicsRayQueryParameters3D.create(origin, to_pos, mask)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if player_rid.is_valid():
		query.exclude = [player_rid]
	var hit := space_state.intersect_ray(query)

	var is_print: bool = _current_blueprint.get("catalogId") == CraftCatalog.PRESSED_FLOWER
	var is_curtain: bool = CraftCatalog.catalog_id(_current_blueprint) == CURTAIN_ID
	var needs_wall: bool = placement_type == "wall" or is_print or is_curtain

	var valid := false
	var reason := ""
	var hit_collider: Object = hit.get("collider", null) if not hit.is_empty() else null
	var hit_normal: Vector3 = hit.get("normal", Vector3.UP) if not hit.is_empty() else Vector3.UP

	if needs_wall:
		if not hit.is_empty() and absf(hit_normal.y) < 0.35:
			var hit_pos: Vector3 = hit["position"]
			var wall_step := 0.125
			var wx := roundf(hit_pos.x / wall_step) * wall_step if absf(hit_normal.x) < 0.5 else hit_pos.x
			var wz := roundf(hit_pos.z / wall_step) * wall_step if absf(hit_normal.z) < 0.5 else hit_pos.z
			var wy := clampf(roundf(hit_pos.y / wall_step) * wall_step, Cabin.FLOOR_Y + 0.5, Cabin.FLOOR_Y + 2.35)
			if is_curtain:
				wy = clampf(wy - 0.93, Cabin.FLOOR_Y, Cabin.FLOOR_Y + 0.6)
			elif is_print:
				wy -= float(_current_blueprint.boundingSize[1]) * 0.5
			_preview_pos = Vector3(wx, wy, wz) + hit_normal * 0.035
			_preview_rotation_y = wrapf(atan2(hit_normal.x, hit_normal.z), 0.0, TAU)
			valid = true
		else:
			_place_invalid_reference(origin, forward, hit, true)
			valid = false
			reason = "需对准墙面摆放"
	elif placement_type == "ceiling":
		if not hit.is_empty() and hit_normal.y < -0.5:
			var hit_pos: Vector3 = hit["position"]
			var snapped_x := roundf(hit_pos.x / GRID_STEP) * GRID_STEP
			var snapped_z := roundf(hit_pos.z / GRID_STEP) * GRID_STEP
			var aabb := _get_preview_local_aabb(_preview_node)
			var h := aabb.size.y if aabb.size.y > 0.05 else 0.6
			var y := snappedf(hit_pos.y - h, 0.01)
			_preview_pos = Vector3(snapped_x, y, snapped_z)
			valid = true
		else:
			_place_invalid_reference(origin, forward, hit, false)
			valid = false
			reason = "需对准天花板摆放"
	else:
		var hit_furn := _find_furniture_root(hit_collider as Node) if hit_collider is Node else null
		var hit_furn_is_rug := hit_furn != null and hit_collider is CollisionObject3D and _is_rug_furniture(hit_furn, hit_collider as CollisionObject3D)
		if placement_type == "floor" and hit_furn != null and not hit_furn_is_rug:
			var hit_pos: Vector3 = hit["position"]
			var snapped_x := roundf(hit_pos.x / GRID_STEP) * GRID_STEP
			var snapped_z := roundf(hit_pos.z / GRID_STEP) * GRID_STEP
			_preview_pos = Vector3(snapped_x, snappedf(hit_furn.global_position.y, 0.01), snapped_z)
			valid = false
			reason = "与已有家具重叠"
		elif not hit.is_empty() and hit_normal.y > 0.65:
			var hit_pos: Vector3 = hit["position"]
			var step := 0.125 if placement_type == "surface" else GRID_STEP
			var snapped_x := roundf(hit_pos.x / step) * step
			var snapped_z := roundf(hit_pos.z / step) * step
			var y := snappedf(hit_pos.y, 0.01)
			_preview_pos = Vector3(snapped_x, y, snapped_z)
			if hit_normal.y < 0.78:
				valid = false
				reason = "地面过陡，无法平稳摆放"
			else:
				valid = true
		elif hit_furn != null and not hit_furn_is_rug:
			var hit_pos: Vector3 = hit["position"]
			_preview_pos = Vector3(roundf(hit_pos.x / GRID_STEP) * GRID_STEP, snappedf(hit_pos.y, 0.01), roundf(hit_pos.z / GRID_STEP) * GRID_STEP)
			valid = false
			reason = "与已有家具重叠"
		else:
			_place_invalid_reference(origin, forward, hit, false)
			valid = false
			reason = "需对准地面或桌面摆放"

	_preview_node.position = _preview_pos
	_preview_node.rotation.y = _preview_rotation_y
	_preview_node.visible = true

	if valid:
		var check := _validate_preview_placement(space_state, placement_type, hit_collider, hit_normal, player_rid)
		valid = bool(check.get("valid", true))
		reason = str(check.get("reason", ""))

	_has_valid_position = valid
	_invalid_reason = "" if valid else reason
	_set_preview_visual_valid(valid)
	_emit_preview_state_if_needed()


func _place_invalid_reference(origin: Vector3, forward: Vector3, hit: Dictionary, face_player: bool) -> void:
	var ref_pos := origin + forward * 2.4
	if not hit.is_empty():
		ref_pos = hit["position"]
	else:
		ref_pos.y = maxf(Cabin.FLOOR_Y, ref_pos.y - 0.6)
	_preview_pos = Vector3(
		roundf(ref_pos.x / GRID_STEP) * GRID_STEP,
		snappedf(ref_pos.y, 0.01),
		roundf(ref_pos.z / GRID_STEP) * GRID_STEP
	)
	if face_player:
		_preview_rotation_y = wrapf(atan2(-forward.x, -forward.z), 0.0, TAU)


func _validate_preview_placement(
	space_state: PhysicsDirectSpaceState3D,
	placement_type: String,
	hit_collider: Object,
	hit_normal: Vector3,
	player_rid: RID
) -> Dictionary:
	# 1. Water boundary check for outdoor floor/surface placement
	if placement_type != "wall" and placement_type != "ceiling":
		var on_structure := false
		if hit_collider is CollisionObject3D:
			var layer := (hit_collider as CollisionObject3D).collision_layer
			on_structure = (layer & (Cabin.LAYER_FLOOR | Cabin.LAYER_SURFACE)) != 0
		if not on_structure and _preview_pos.y < TerrainLake.WATER_LEVEL + 0.06:
			return {"valid": false, "reason": "不能摆在水里"}

	# 2. Custom area boundary validator (e.g. shed interior vs home yard)
	if position_validator.is_valid():
		if not bool(position_validator.call(_preview_pos)):
			return {"valid": false, "reason": invalid_boundary_reason}
		if not allow_fallback and placement_type != "wall":
			var aabb := _get_preview_local_aabb(_preview_node)
			var half_x := maxf(0.0, aabb.size.x * 0.5 - 0.10)
			var half_z := maxf(0.0, aabb.size.z * 0.5 - 0.10)
			var center_xz := Vector3(aabb.get_center().x, 0.0, aabb.get_center().z)
			var basis := Basis(Vector3.UP, _preview_rotation_y)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var corner := _preview_pos + basis * (center_xz + Vector3(sx * half_x, 0.0, sz * half_z))
					if not bool(position_validator.call(corner)):
						return {"valid": false, "reason": invalid_boundary_reason}

	# 3. 3D OBB overlap & wall penetration check
	return _check_overlap_and_walls(space_state, placement_type, hit_collider, hit_normal, player_rid)


func _check_overlap_and_walls(
	space_state: PhysicsDirectSpaceState3D,
	placement_type: String,
	hit_collider: Object,
	_hit_normal: Vector3,
	player_rid: RID
) -> Dictionary:
	var aabb := _get_preview_local_aabb(_preview_node)
	var sz := aabb.size
	if sz.length_squared() < 0.001:
		return {"valid": true, "reason": ""}

	var is_rug := (placement_type == "floor" and sz.y <= 0.12)
	var inset_xz := minf(0.08, minf(sz.x, sz.z) * 0.20)
	var box_size: Vector3
	var local_center: Vector3

	if placement_type == "wall":
		box_size = Vector3(
			maxf(0.06, sz.x - inset_xz),
			maxf(0.06, sz.y - 0.06),
			maxf(0.04, sz.z - 0.04)
		)
		local_center = aabb.get_center() + Vector3(0.0, 0.0, 0.03)
	elif placement_type == "ceiling":
		box_size = Vector3(
			maxf(0.08, sz.x - inset_xz),
			maxf(0.06, sz.y - 0.08),
			maxf(0.08, sz.z - inset_xz)
		)
		local_center = aabb.get_center() + Vector3(0.0, -0.04, 0.0)
	else:
		var lift_bottom := 0.03 if is_rug else 0.08
		var trim_top := 0.01 if is_rug else 0.05
		var check_h := maxf(0.04, sz.y - lift_bottom - trim_top)
		box_size = Vector3(
			maxf(0.08, sz.x - inset_xz),
			check_h,
			maxf(0.08, sz.z - inset_xz)
		)
		local_center = Vector3(aabb.get_center().x, aabb.position.y + lift_bottom + check_h * 0.5, aabb.get_center().z)

	var shape := BoxShape3D.new()
	shape.size = box_size
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = shape
	var basis := Basis(Vector3.UP, _preview_rotation_y)
	sq.transform = Transform3D(basis, _preview_pos + basis * local_center)
	sq.collision_mask = Cabin.LAYER_WORLD | Cabin.LAYER_WALL | Cabin.LAYER_SURFACE
	sq.collide_with_areas = false
	sq.collide_with_bodies = true

	var exclude_rids: Array[RID] = []
	if player_rid.is_valid():
		exclude_rids.append(player_rid)
	if hit_collider is CollisionObject3D:
		exclude_rids.append((hit_collider as CollisionObject3D).get_rid())
	sq.exclude = exclude_rids

	var results := space_state.intersect_shape(sq, 16)
	for res in results:
		var col: Variant = res.get("collider", null)
		if not (col is CollisionObject3D):
			continue
		var col_obj := col as CollisionObject3D
		var furn_root := _find_furniture_root(col_obj)
		if furn_root != null:
			var other_is_rug := _is_rug_furniture(furn_root, col_obj)
			if (is_rug and not other_is_rug) or (not is_rug and other_is_rug):
				continue
			return {"valid": false, "reason": "与已有家具重叠"}

		var layer := col_obj.collision_layer
		if (layer & Cabin.LAYER_WALL) != 0:
			return {"valid": false, "reason": "位置穿墙，请移开一点"}
		if (layer & (Cabin.LAYER_FLOOR | Cabin.LAYER_CEILING)) != 0:
			continue
		if (layer & Cabin.LAYER_WORLD) != 0:
			if _is_terrain_collider(col_obj):
				if hit_collider is CollisionObject3D and ((hit_collider as CollisionObject3D).collision_layer & (Cabin.LAYER_FLOOR | Cabin.LAYER_SURFACE)) != 0:
					continue
				return {"valid": false, "reason": "地面不平或位置受阻"}
			return {"valid": false, "reason": "位置穿墙或受阻"}

	return {"valid": true, "reason": ""}


func _find_furniture_root(node: Node) -> Node3D:
	var curr: Node = node
	while curr != null:
		if curr is Node3D and curr.has_meta("instance_id"):
			return curr as Node3D
		curr = curr.get_parent()
	return null


func _is_rug_furniture(furn_root: Node3D, col_obj: CollisionObject3D) -> bool:
	if col_obj.collision_layer != Cabin.LAYER_SURFACE:
		return false
	if furn_root.has_meta("local_aabb"):
		var raw: Variant = furn_root.get_meta("local_aabb")
		if raw is AABB and (raw as AABB).size.y <= 0.14:
			return true
	return false


func _is_terrain_collider(node: Node) -> bool:
	var curr: Node = node
	var depth := 0
	while curr != null and depth < 5:
		if curr.name.find("Terrain") != -1 or curr is TerrainLake:
			return true
		curr = curr.get_parent()
		depth += 1
	return false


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
	_footprint_mesh = null
	_current_blueprint = {}
	_original_item = {}
	is_active = false
	_has_valid_position = false
	_invalid_reason = ""
	_preview_visual_valid = true
	_last_emitted_reason = "__init__"
	_last_emitted_angle = -1
	spawn_on_confirm = true
	allow_fallback = true
	position_validator = Callable()
	invalid_boundary_reason = "超出可摆放区域"
