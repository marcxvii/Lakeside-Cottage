class_name MeshBuilder
extends RefCounted

## Builds a Node3D from a CraftBlueprint Dictionary.
## - Extension hook: if `modelPath` (or `model_path`) exists in `res://assets/models/...`,
##   directly loads & instantiates the `.glb` PackedScene instead of procedural primitives.
## - Automatically computes combined AABB and aligns bottom to y = 0.
## - Attaches OmniLight3D if `lightSource.enabled` is true (outside preview_mode).
## - Generates StaticBody3D collision box (outside preview_mode).
static func build_blueprint(blueprint: Dictionary, preview_mode: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "craft_%s" % str(blueprint.get("id", "item"))

	var content := Node3D.new()
	content.name = "Content"
	root.add_child(content)

	var preview_mat: StandardMaterial3D = _create_preview_material() if preview_mode else null
	var used_external := false

	# Extension hook for open-source .glb / .gltf models under res://assets/models/
	var model_path := str(blueprint.get("modelPath", blueprint.get("model_path", ""))).strip_edges()
	# Pre-0.30 saves keep a copy of the original parts without a model path.
	if model_path.is_empty():
		model_path = CraftCatalog.workshop_path(CraftCatalog.catalog_id(blueprint))
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		var res: Resource = load(model_path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				if preview_mode:
					_apply_material_recursive(inst, preview_mat)
				else:
					var dye := CraftCatalog.get_dye_color(str(blueprint.get("dyeId", "")))
					_finish_model(inst, model_path, dye)
				content.add_child(inst)
				used_external = true

	if not used_external:
		var dye_id := str(blueprint.get("dyeId", "")).strip_edges()
		var dye_color := CraftCatalog.get_dye_color(dye_id)
		var has_dye := dye_color.a > 0.01
		var fire_cat_id := str(blueprint.get("catalogId", ""))
		if fire_cat_id.is_empty():
			fire_cat_id = str(blueprint.get("id", ""))
		var is_fireplace := fire_cat_id in ["cat_stone_fireplace", "cat_modern_stone_fireplace"]
		var parts: Array = blueprint.get("parts", [])
		var skip_baked_flame := is_fireplace and not preview_mode
		for item in parts:
			if not (item is Dictionary):
				continue
			var part: Dictionary = item
			# Fireplaces use the live FireEffects flame rig; skip the baked flame primitives.
			if skip_baked_flame and _is_baked_flame_part(part):
				continue
			var mesh := _create_part_mesh(part)
			var mat: StandardMaterial3D
			if preview_mode:
				mat = preview_mat
			elif has_dye:
				mat = _create_part_material(_apply_dye_to_part(part, dye_color))
			else:
				mat = _create_part_material(part)

			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			var pos: Array = part.get("position", [0.0, 0.0, 0.0])
			mi.position = Vector3(
				float(pos[0]) if pos.size() > 0 else 0.0,
				float(pos[1]) if pos.size() > 1 else 0.0,
				float(pos[2]) if pos.size() > 2 else 0.0
			)
			if part.has("rotation") and part["rotation"] is Array and part["rotation"].size() >= 3:
				var rot: Array = part["rotation"]
				mi.rotation = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))

			if preview_mode:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

			content.add_child(mi)

	if blueprint.get("catalogId") == CraftCatalog.PRESSED_FLOWER:
		var print_mesh := _pressed_flower()
		if preview_mode:
			print_mesh.material_override = preview_mat
		content.add_child(print_mesh)

	if blueprint.has("flowerForm"):
		var vase: bool = blueprint["flowerForm"] == "vase"
		var blooms := plant_mesh(3, 0.24 if vase else 0.22, 0.85, Color.html(blueprint["petals"]), vase)
		if preview_mode:
			blooms.material_override = preview_mat
		content.add_child(blooms)

	# Compute combined local AABB and shift content so lowest point rests at y = 0
	var combined_aabb := _compute_local_aabb(content)
	var y_shift := 0.0
	if combined_aabb.size != Vector3.ZERO:
		y_shift = -combined_aabb.position.y
		content.position.y += y_shift

	var col_size := combined_aabb.size
	var col_center := combined_aabb.get_center() + Vector3(0.0, y_shift, 0.0)
	if col_size.length_squared() < 0.01:
		var bs: Array = blueprint.get("boundingSize", [0.6, 0.8, 0.6])
		col_size = Vector3(float(bs[0]), float(bs[1]), float(bs[2]))
		col_center = Vector3(0.0, col_size.y * 0.5, 0.0)
	var aligned_box_size := Vector3(maxf(0.15, col_size.x), maxf(0.08, col_size.y), maxf(0.15, col_size.z))
	var aligned_box_center := Vector3(col_center.x, maxf(aligned_box_size.y * 0.5, col_center.y), col_center.z)
	if used_external and model_path == CraftCatalog.WORKSHOP + "modern_coffee_table.glb":
		aligned_box_size.y = 0.38
		aligned_box_center.y = 0.19
	root.set_meta("local_aabb", AABB(aligned_box_center - aligned_box_size * 0.5, aligned_box_size))

	# Mount real OmniLight3D for lamps, fireplaces, candles, etc.
	if not preview_mode and blueprint.has("lightSource") and blueprint["lightSource"] is Dictionary:
		var ls: Dictionary = blueprint["lightSource"]
		if bool(ls.get("enabled", false)):
			var light := OmniLight3D.new()
			light.name = "BlueprintLight"
			light.light_color = Color.html(str(ls.get("color", "#ffb86b")))
			light.light_energy = clampf(float(ls.get("intensity", 2.2)), 0.4, 6.0)
			light.omni_range = clampf(float(ls.get("distance", 7.5)), 2.5, 16.0)
			light.omni_attenuation = 1.4
			if model_path.begins_with(CraftCatalog.WORKSHOP):
				light.light_energy *= 0.48
				light.omni_range = minf(light.omni_range, 4.5)
			light.shadow_enabled = false
			var lp: Array = ls.get("position", [0.0, 0.8, 0.0])
			light.position = Vector3(
				float(lp[0]) if lp.size() > 0 else 0.0,
				(float(lp[1]) if lp.size() > 1 else 0.8) + y_shift,
				float(lp[2]) if lp.size() > 2 else 0.0
			)
			root.add_child(light)

	# Generate bounding StaticBody3D collider (outside preview mode)
	if not preview_mode:
		var body := StaticBody3D.new()
		body.name = "FurnitureCollider"
		var placement_type := str(blueprint.get("placement", "floor"))
		var is_pass_through := col_size.y <= 0.12 or placement_type == "wall"
		body.collision_layer = Cabin.LAYER_SURFACE if is_pass_through else (Cabin.LAYER_WORLD | Cabin.LAYER_SURFACE)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(0.15, col_size.x), maxf(0.08, col_size.y), maxf(0.15, col_size.z))
		cs.shape = box
		var center := combined_aabb.get_center() + Vector3(0.0, y_shift, 0.0)
		cs.position = Vector3(center.x, maxf(box.size.y * 0.5, center.y), center.z)
		# Tabletop decor is part of the model. Keep the empty surface usable.
		if used_external and model_path == CraftCatalog.WORKSHOP + "modern_coffee_table.glb":
			box.size.y = 0.38
			cs.position.y = 0.19
		elif used_external and model_path == CraftCatalog.WORKSHOP + "modern_kitchen_island.glb":
			box.size = Vector3(1.445, 0.934, 0.912)
			cs.position = Vector3(-0.46, 0.467, 0.0)
			var fridge := CollisionShape3D.new()
			var fridge_shape := BoxShape3D.new()
			fridge_shape.size = Vector3(0.81, 1.89, 0.83)
			fridge.shape = fridge_shape
			fridge.position = Vector3(0.73, 0.945, 0.02)
			body.add_child(fridge)
		body.add_child(cs)
		root.add_child(body)
		if used_external and placement_type == "floor" and col_size.y > 0.14 and not OS.has_feature("web"):
			_contact_shadow(root, center, col_size)

	return root


# Material batches share texture resources. Palette and light state belong to the instance.
const FINISHES := {
	# PBR bundle, repeats per metre, roughness, metallic, glow, weave, dye coverage
	"Walnut": ["wood_table_001", 0.77, 0.46, 0.0, 0.0, 0.0, 0.43],
	"Marble": ["marble", 0.42, 0.23, 0.0, 0.0, 0.0, 0.08],
	"Enamel": ["plaster", 1.2, 0.24, 0.15, 0.0, 0.0, 0.05],
	"Timber": ["wood_floor", 0.48, 0.52, 0.0, 0.0, 0.0, 0.54],
	"Record": ["brushed_metal", 1.0, 0.33, 0.0, 0.0, 0.0, 0.0],
	"Metal": ["brushed_metal", 2.0, 0.32, 0.88, 0.0, 0.0, 0.0],
	"Shade": ["fabric", 2.0, 0.78, 0.0, 0.68, 1.0, 0.0],
	"Glow": ["plaster", 1.0, 0.34, 0.0, 1.55, 0.0, 0.0],
	"Linen": ["rough_linen", 2.5, 0.84, 0.0, 0.0, 1.0, 0.94],
	"Rug": ["woven_rug", 1.0, 0.91, 0.0, 0.0, 1.0, 0.72],
	"Clay": ["plaster", 1.2, 0.48, 0.0, 0.0, 0.0, 0.64],
	"Stone": ["stone_wall", 0.8, 0.82, 0.0, 0.0, 0.0, 0.14],
	"Leaf": ["fabric", 0.7, 0.56, 0.0, 0.0, 0.0, 0.0],
}
static var _finishes: Dictionary = {}


static var _contact_map: Texture2D


static func _contact_shadow(root: Node3D, center: Vector3, size: Vector3) -> void:
	# Project only onto the narrow band at the feet, including rugs below the item.
	if not _contact_map:
		var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var p := (Vector2(x, y) - Vector2(31.5, 31.5)).abs() / 31.5
				var r := pow(pow(p.x, 3.5) + pow(p.y, 3.5), 1.0 / 3.5)
				img.set_pixel(x, y, Color(0.11, 0.065, 0.035, 0.66 * (1.0 - smoothstep(0.26, 1.0, r))))
		img.generate_mipmaps()
		_contact_map = ImageTexture.create_from_image(img)
	var contact := Decal.new()
	contact.texture_albedo = _contact_map
	contact.position = Vector3(center.x, 0.0, center.z)
	contact.size = Vector3(size.x * 1.23, 0.17, size.z * 1.23)
	contact.normal_fade = 0.7
	contact.distance_fade_enabled = true
	contact.distance_fade_begin = 7.0
	contact.distance_fade_length = 3.0
	root.add_child(contact)


static func _finish_material(kind: String) -> Material:
	if _finishes.has(kind):
		return _finishes[kind]
	if kind == "Glass":
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(0.8, 0.93, 1.0, 0.32)
		glass.roughness = 0.12
		_finishes[kind] = glass
		return glass
	var spec: Array = FINISHES[kind]
	var textures := ProceduralTextures.get_bundle()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/furniture.gdshader")
	mat.set_shader_parameter("record", kind == "Record")
	mat.set_shader_parameter("walnut", kind == "Walnut")
	mat.set_shader_parameter("linen", kind in ["Linen", "Rug"])
	mat.set_shader_parameter("grain", textures.get(spec[0]))
	mat.set_shader_parameter("relief", textures.get(spec[0] + "_normal"))
	mat.set_shader_parameter("finish_map", textures.get(spec[0] + "_rough"))
	if kind in ["Walnut", "Linen"]:
		var folder := "res://assets/textures/%s/" % spec[0]
		var maps := {"grain":"Diffuse", "relief":"nor_gl", "finish_map":"Rough", "cavity":"AO"}
		for channel: String in maps:
			mat.set_shader_parameter(channel, load(folder + maps[channel] + ".jpg"))
	var params := ["repeat_rate", "matte", "metal", "emission", "weave", "stain"]
	for i in params.size():
		mat.set_shader_parameter(params[i], spec[i + 1])
	mat.set_shader_parameter("backlight", 0.42 if kind == "Shade" else (0.16 if kind == "Linen" else 0.0))
	_finishes[kind] = mat
	return mat


static func _mirror_material() -> StandardMaterial3D:
	if _finishes.has("Mirror"):
		return _finishes["Mirror"] as StandardMaterial3D
	var mirror := StandardMaterial3D.new()
	mirror.albedo_color = Color(0.80, 0.84, 0.88, 1.0)
	mirror.metallic = 1.0
	mirror.roughness = 0.035
	mirror.metallic_specular = 0.9
	_finishes["Mirror"] = mirror
	return mirror


static func _finish_model(root: Node, path: String, dye: Color) -> void:
	var fireplace_model := path.ends_with("/stone_fireplace.glb") or path.ends_with("/modern_stone_fireplace.glb")
	var hidden_glow: StandardMaterial3D = null
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if path.begins_with(CraftCatalog.WORKSHOP):
			mi.set_instance_shader_parameter("palette", dye.srgb_to_linear())
			if path.ends_with("/vinyl_player.glb"):
				mi.add_to_group("vinyl_records")
			for i in mi.mesh.get_surface_count():
				var kind := mi.mesh.surface_get_material(i).resource_name
				if kind == "Linen" and "rug" in path:
					kind = "Rug"
				if kind == "Metal" and path.ends_with("/standing_mirror.glb"):
					mi.set_surface_override_material(i, _mirror_material())
					continue
				if fireplace_model and kind == "Glow":
					# Baked flame geometry in the GLB is replaced by the live FireEffects rig.
					if hidden_glow == null:
						hidden_glow = StandardMaterial3D.new()
						hidden_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						hidden_glow.albedo_color = Color(0, 0, 0, 0)
						hidden_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
						hidden_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mi.set_surface_override_material(i, hidden_glow)
					continue
				mi.set_surface_override_material(i, _finish_material(kind))
		elif dye.a > 0.01:
			for i in mi.mesh.get_surface_count():
				var src := mi.get_active_material(i) as BaseMaterial3D
				if not src or src.metallic > 0.55 or src.emission_enabled or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					continue
				var copy := src.duplicate() as BaseMaterial3D
				copy.albedo_color = src.albedo_color.lerp(dye, 0.72)
				copy.roughness = clampf(src.roughness * 0.94, 0.15, 1.0)
				mi.set_surface_override_material(i, copy)


static func _create_part_mesh(part: Dictionary) -> Mesh:
	var shape := str(part.get("shape", "box"))
	var a: Array = part.get("args", [])
	match shape:
		"box":
			var m := BoxMesh.new()
			m.size = Vector3(
				float(a[0]) if a.size() > 0 else 0.4,
				float(a[1]) if a.size() > 1 else 0.4,
				float(a[2]) if a.size() > 2 else 0.4
			)
			return m
		"cylinder":
			var m := CylinderMesh.new()
			m.top_radius = float(a[0]) if a.size() > 0 else 0.15
			m.bottom_radius = float(a[1]) if a.size() > 1 else m.top_radius
			m.height = float(a[2]) if a.size() > 2 else 0.5
			m.radial_segments = clampi(int(a[3]) if a.size() > 3 else 12, 6, 32)
			return m
		"sphere":
			var m := SphereMesh.new()
			var r := float(a[0]) if a.size() > 0 else 0.2
			m.radius = r
			m.height = r * 2.0
			m.radial_segments = 14
			m.rings = 10
			return m
		"cone":
			var m := CylinderMesh.new()
			m.top_radius = 0.0
			m.bottom_radius = float(a[0]) if a.size() > 0 else 0.25
			m.height = float(a[1]) if a.size() > 1 else 0.4
			m.radial_segments = clampi(int(a[2]) if a.size() > 2 else 12, 6, 32)
			return m
		"prism":
			var m := PrismMesh.new()
			m.size = Vector3(
				float(a[0]) if a.size() > 0 else 0.5,
				float(a[1]) if a.size() > 1 else 0.5,
				float(a[2]) if a.size() > 2 else 0.5
			)
			return m
		"torus":
			var m := TorusMesh.new()
			var major_r := float(a[0]) if a.size() > 0 else 0.22
			var tube_r := float(a[1]) if a.size() > 1 else 0.05
			m.inner_radius = maxf(0.01, major_r - tube_r)
			m.outer_radius = major_r + tube_r
			m.rings = clampi(int(a[2]) if a.size() > 2 else 16, 8, 32)
			m.ring_segments = 10
			return m
		_:
			var fallback := BoxMesh.new()
			fallback.size = Vector3(0.3, 0.3, 0.3)
			return fallback


static func _apply_dye_to_part(part: Dictionary, dye: Color) -> Dictionary:
	if part.has("emissive"):
		return part
	if float(part.get("opacity", 1.0)) < 0.9:
		return part
	if float(part.get("metalness", 0.0)) > 0.55:
		return part
	var base := Color.html(str(part.get("color", "#8c6d53")))
	var dyed := Color.from_hsv(
		dye.h,
		clampf(lerpf(base.s, dye.s, 0.72), 0.0, 1.0),
		clampf(base.v * (0.42 + dye.v * 0.68), 0.04, 1.0),
		base.a
	)
	var out: Dictionary = part.duplicate()
	out["color"] = "#" + dyed.to_html(false)
	return out


static func _create_part_material(part: Dictionary) -> StandardMaterial3D:
	var col := Color.html(str(part.get("color", "#8c6d53")))
	var opacity := clampf(float(part.get("opacity", 1.0)), 0.05, 1.0)
	var roughness := clampf(float(part.get("roughness", 0.78)), 0.05, 1.0)
	var metalness := clampf(float(part.get("metalness", 0.12)), 0.0, 1.0)
	col.a = opacity

	var mat: StandardMaterial3D
	var tex_name := str(part.get("tex", "")).strip_edges()
	var uv_s := float(part.get("uvScale", 1.6))
	if not tex_name.is_empty():
		var bundle := ProceduralTextures.get_bundle()
		var norm_name := "%s_normal" % tex_name
		var rough_name := "%s_rough" % tex_name
		if bundle.has(tex_name) or bundle.has(norm_name):
			mat = ProceduralTextures.make_material(
				tex_name,
				col,
				roughness,
				metalness,
				Vector3(uv_s, uv_s, uv_s),
				norm_name,
				0.52,
				true,
				rough_name if bundle.has(rough_name) else ""
			)
		else:
			mat = StandardMaterial3D.new()
			mat.albedo_color = col
			mat.roughness = roughness
			mat.metallic = metalness
	else:
		mat = StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = roughness
		mat.metallic = metalness

	if opacity < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if part.has("emissive") and str(part["emissive"]).begins_with("#"):
		mat.emission_enabled = true
		mat.emission = Color.html(str(part["emissive"]))
		mat.emission_energy_multiplier = 1.5
	return mat


static func _is_baked_flame_part(part: Dictionary) -> bool:
	var shape := str(part.get("shape", ""))
	if shape != "cone" and shape != "sphere":
		return false
	if not str(part.get("emissive", "")).begins_with("#"):
		return false
	var col := Color.html(str(part.get("color", "#000000")))
	# Warm orange / amber flame tones only
	return col.r > 0.9 and col.g > 0.35 and col.g < 0.8 and col.b < 0.45


static func create_preview_material(valid: bool = true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if valid:
		mat.albedo_color = Color(0.28, 0.90, 0.52, 0.50)
		mat.emission = Color(0.15, 0.58, 0.32, 1.0)
		mat.emission_energy_multiplier = 0.65
	else:
		mat.albedo_color = Color(0.95, 0.26, 0.24, 0.54)
		mat.emission = Color(0.76, 0.16, 0.14, 1.0)
		mat.emission_energy_multiplier = 0.85
	mat.emission_enabled = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.45
	return mat


static func _create_preview_material() -> StandardMaterial3D:
	return create_preview_material(true)


static func apply_preview_material(node: Node, mat: Material) -> void:
	_apply_material_recursive(node, mat)


static func _apply_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_apply_material_recursive(child, mat)


static func _compute_local_aabb(root: Node3D) -> AABB:
	var has_any := false
	var merged := AABB()
	var stack: Array[Array] = [[root, Transform3D.IDENTITY]]

	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var n: Node = pair[0]
		var xf: Transform3D = pair[1]

		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var aabb := mi.get_aabb()
			var transformed := xf * aabb
			if not has_any:
				merged = transformed
				has_any = true
			else:
				merged = merged.merge(transformed)

		for child in n.get_children():
			if child is Node3D:
				stack.append([child, xf * (child as Node3D).transform])

	return merged if has_any else AABB()


static func plant_mesh(clamped: int, base_y: float, scale_factor: float, tint: Color = Color.TRANSPARENT, single: bool = false) -> MeshInstance3D:
	var colors: Array[Color] = [Color("#ff97ab"), Color("#ffca52"), Color("#b8a2ff")]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx: int in ([1] if single else [0, 1, 2]):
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
				_plant_blade(surface, tip, idx + j * TAU / 9.0, 0.092 * scale_factor, tint if tint.a > 0 else colors[idx], true)
			for j in range(8):
				var a := j * TAU / 8.0
				var r := 0.023 * scale_factor
				_plant_triangle(surface, tip + Vector3.UP * r, tip + Vector3(cos(a), 0, sin(a)) * r,
					tip + Vector3(cos(a + PI / 4), 0, sin(a + PI / 4)) * r, Color("#f5a328"))
	return _finish_foliage(surface)


static func _pressed_flower() -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Vector2(-0.035, 0.09)
	var heads: Array[Vector2] = [Vector2(0.045, 0.425), Vector2(-0.101, 0.338), Vector2(0.12, 0.28)]
	for i in range(heads.size()):
		var head := heads[i]
		var stem := head - base
		var radius := 0.105 if i == 0 else 0.055
		_press_oval(surface, base, stem, 0.003, 0.031, Color("#496445"))
		for side: float in [-1.0, 1.0]:
			_press_oval(surface, base + stem * (0.38 + side * 0.09), Vector2(side * 0.087, 0.067), 0.018, 0.032 + i * 0.0004, Color("#738554"))
		for j in range(8):
			var petal := Vector2.from_angle(TAU * j / 8 + i) * radius
			_press_oval(surface, head, petal, radius * 0.215, 0.034 + j * 0.0002, Color("#bd4262") if j % 2 else Color("#e66a82"))
		var core := Vector2(radius * 0.21, 0)
		_press_oval(surface, head - core, core * 2, core.x, 0.036, Color("#eda536"))
	return _finish_foliage(surface)


static func _press_oval(surface: SurfaceTool, start: Vector2, axis: Vector2, width: float, depth: float, color: Color) -> void:
	var mid := Vector3(start.x + axis.x * 0.5, start.y + axis.y * 0.5, depth)
	var lengthwise := Vector3(axis.x, axis.y, 0) * 0.5
	var across := Vector3(axis.y, -axis.x, 0).normalized() * width
	var prev := mid + lengthwise
	for i in range(1, 17):
		var angle := TAU * i / 16
		var edge := mid + lengthwise * cos(angle) + across * sin(angle)
		_plant_triangle(surface, mid, prev, edge, color if i <= 8 else color.darkened(0.12))
		prev = edge


static func _finish_foliage(surface: SurfaceTool) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.78
	surface.set_material(mat)
	surface.generate_normals()
	var foliage := MeshInstance3D.new()
	foliage.mesh = surface.commit()
	return foliage


# Fold the two halves along a raised midrib. All three plants share one mesh.
static func _plant_blade(surface: SurfaceTool, start: Vector3, angle: float, length: float, color: Color, petal: bool) -> void:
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


static func _plant_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
