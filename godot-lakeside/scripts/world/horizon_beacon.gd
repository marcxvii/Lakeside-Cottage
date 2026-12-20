extends Node3D

## Horizon Beacon （蓝图 §4.2): preset distant-light proxies seen from the
## lakeside home. Each lit `horizon_light_id` from save v3 gets a steady
## warm proxy at its fixed slot: emissive bulb + billboard halo + a soft
## reflection streak on the lake toward the home shore. No flicker, and
## the halo fades out as the player walks up to the real building.

const WATER_Y := -0.5
const POSITIONS := {"lakeside_laogu_shed": Vector3(6.0, 1.75, -47.0)}

var _proxies: Dictionary = {}
var _anchors: Dictionary = {}
var _bulbs: Dictionary = {}
var _bulb_mats: Dictionary = {}
var _halo_mats: Dictionary = {}
var _core_mats: Dictionary = {}
var _streak_mats: Dictionary = {}
var _streak_bases: Dictionary = {}
var _lit_ids: Dictionary = {}
var _night_bucket := -1.0
var _last_cam := Vector3.INF


func build() -> void:
	var gradient := _make_gradient_texture()
	var streak_texture := _make_streak_texture()
	for id_value: Variant in POSITIONS.keys():
		var id := str(id_value)
		var anchor: Vector3 = POSITIONS[id_value]
		_anchors[id] = anchor
		_build_proxy(id, anchor, gradient, streak_texture)
	set_lit_ids([])


func set_lit_ids(ids: Array) -> void:
	_lit_ids.clear()
	for entry: Variant in ids:
		var id := str(entry)
		if POSITIONS.has(id):
			_lit_ids[id] = true
	for id_value: Variant in _proxies.keys():
		(_proxies[id_value] as Node3D).visible = _lit_ids.has(id_value)
	# Force the next sync_frame to recompute alphas/emission for the new
	# lit set instead of reusing stale cached values at a still camera.
	_night_bucket = -1.0
	_last_cam = Vector3.INF


func is_lit(id: String) -> bool:
	return _lit_ids.has(id)


func is_proxy_visible(id: String) -> bool:
	var root: Variant = _proxies.get(id)
	return root is Node3D and (root as Node3D).visible


func sync_frame(active: bool, night_factor: float, cam_pos: Vector3) -> void:
	visible = active
	if not active:
		return
	var bucket := roundf(night_factor * 20.0) / 20.0
	if absf(bucket - _night_bucket) < 0.001 and cam_pos.distance_squared_to(_last_cam) < 4.0:
		return
	_night_bucket = bucket
	_last_cam = cam_pos
	var night := smoothstep(0.15, 0.85, night_factor)
	for id_value: Variant in _proxies.keys():
		if not _lit_ids.has(id_value):
			continue
		var id := str(id_value)
		var dist: float = cam_pos.distance_to(_anchors[id])
		var halo_fade := clampf((dist - 6.0) / 12.0, 0.0, 1.0)
		var core_fade := clampf((dist - 4.0) / 8.0, 0.0, 1.0)
		var streak_fade := clampf((dist - 5.0) / 10.0, 0.0, 1.0)
		var bulb_fade := clampf((dist - 5.0) / 8.0, 0.0, 1.0)
		var bulb_mat := _bulb_mats.get(id) as StandardMaterial3D
		if bulb_mat != null:
			bulb_mat.emission_energy_multiplier = 3.0 * bulb_fade * (0.35 + 0.65 * night)
		var bulb_node := _bulbs.get(id) as MeshInstance3D
		if bulb_node != null:
			bulb_node.visible = bulb_fade > 0.01
		_set_alpha(_halo_mats.get(id), 0.5 * (0.18 + 0.82 * night) * halo_fade)
		_set_alpha(_core_mats.get(id), 0.85 * (0.25 + 0.75 * night) * core_fade)
		var streak_mats: Variant = _streak_mats.get(id)
		var streak_bases: Variant = _streak_bases.get(id)
		if streak_mats is Array and streak_bases is Array:
			var mats: Array = streak_mats
			var bases: Array = streak_bases
			for i in range(mini(mats.size(), bases.size())):
				_set_alpha(mats[i], float(bases[i]) * (0.3 + 0.7 * night) * streak_fade)


func _set_alpha(mat_value: Variant, alpha: float) -> void:
	var mat := mat_value as StandardMaterial3D
	if mat == null:
		return
	var col := mat.albedo_color
	col.a = alpha
	mat.albedo_color = col


func _make_gradient_texture() -> ImageTexture:
	var size := 128
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var half := size * 0.5
	for y in range(size):
		for x in range(size):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - r, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_streak_texture() -> ImageTexture:
	# Soft elongated falloff: faded across the width, tapered at both ends
	# of the length, so a reflection streak reads as light smeared on water.
	var width := 64
	var length := 256
	var img := Image.create_empty(width, length, false, Image.FORMAT_RGBA8)
	for y in range(length):
		var v: float = float(y) / float(length - 1)
		var along: float = pow(sin(PI * v), 0.75)
		for x in range(width):
			var u: float = float(x) / float(width - 1)
			var across: float = pow(clampf(1.0 - absf(u - 0.5) * 2.0, 0.0, 1.0), 1.5)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, across * along))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _glow_material(texture: Texture2D, alpha: float, billboard: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = texture
	mat.albedo_color = Color(1.0, 0.72, 0.38, alpha)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.no_depth_test = false
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return mat


func _build_proxy(id: String, anchor: Vector3, gradient: Texture2D, streak_texture: Texture2D) -> void:
	var root := Node3D.new()
	root.name = "Horizon_" + id
	root.position = anchor
	add_child(root)
	_proxies[id] = root
	# Emissive low-poly bulb: the steady core of the distant light. It
	# fades out as the player reaches the real building (sync_frame).
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.78, 0.45)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.7, 0.36)
	bulb_mat.emission_energy_multiplier = 0.0
	var bulb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.18
	sphere.radial_segments = 10
	sphere.rings = 6
	bulb.mesh = sphere
	bulb.material_override = bulb_mat
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.visible = false
	root.add_child(bulb)
	_bulbs[id] = bulb
	_bulb_mats[id] = bulb_mat
	# Billboard halo + bright core so the light reads across the lake.
	var halo_mat := _glow_material(gradient, 0.0, true)
	_halo_mats[id] = halo_mat
	var halo := MeshInstance3D.new()
	var halo_quad := QuadMesh.new()
	halo_quad.size = Vector2(7.5, 7.5)
	halo.mesh = halo_quad
	halo.material_override = halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	var core_mat := _glow_material(gradient, 0.0, true)
	_core_mats[id] = core_mat
	var core := MeshInstance3D.new()
	var core_quad := QuadMesh.new()
	core_quad.size = Vector2(2.4, 2.4)
	core.mesh = core_quad
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	# Reflection streaks on the water flanking the pier, stretching from
	# the shed toward the home shore (a center streak would hide under
	# the pier deck). Wide soft pair + narrow bright core on each side.
	var streak_group := Node3D.new()
	streak_group.name = "ReflectionStreak"
	root.add_child(streak_group)
	streak_group.position = Vector3(0.0, WATER_Y - anchor.y, 20.0)
	var streak_mats: Array = []
	var streak_bases: Array = []
	for side: float in [-2.3, 2.3]:
		for entry: Array in [[2.0, 0.17], [0.9, 0.3]]:
			var streak_mat := _glow_material(streak_texture, 0.0, false)
			streak_mats.append(streak_mat)
			streak_bases.append(float(entry[1]))
			var plane := MeshInstance3D.new()
			var plane_mesh := PlaneMesh.new()
			plane_mesh.size = Vector2(float(entry[0]), 34.0)
			plane.mesh = plane_mesh
			plane.material_override = streak_mat
			plane.position.x = side
			plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			streak_group.add_child(plane)
	_streak_mats[id] = streak_mats
	_streak_bases[id] = streak_bases
