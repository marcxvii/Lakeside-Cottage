class_name HarborVista
extends Node3D

## 3D harbour diorama seen from the high-rise penthouses.
## Layers, back to front: procedural sky → full-ring 3D procedural city
## (~700 towers on a 260–1380 m shore, facade windows from mip-mapped
## procedural textures) → 3D suspension bridge → planar-reflection water
## plane. Everything is real geometry, so there is no photo edge, no cropped
## skyline and every frame gets true parallax and city reflections in water.

const HARBOR_WATER_SHADER := preload("res://shaders/harbor_water.gdshader")
const HARBOR_BUILDING_SHADER := preload("res://shaders/harbor_building.gdshader")

const WATER_Y := -0.62
const SHORE_Y := 0.38
const HARBOR_FAR := 1380.0
# Circular harbour edge: the sea basin is everything inside this radius, the
# city ground ring runs outward to the horizon silhouette.
const SHORE_RADIUS := 240.0
const CITY_GROUND_RADIUS := 1378.0
# Ground mesh extends well past the water plane so no sliver of far water can
# reflect the bright horizon sky as a white band between the towers.
const GROUND_OUTER_RADIUS := 3600.0

const BRIDGE_DECK_Y := 19.0
const BRIDGE_RAMP_START := 300.0
const BRIDGE_HALF_LEN := 500.0
const BRIDGE_END_Y := 1.2
const BRIDGE_HALF_SPAN := 112.0
const BRIDGE_ANCHOR_Z := 335.0
const BRIDGE_CABLE_TOP := 82.0
const BRIDGE_CABLE_MID := 34.0
const BRIDGE_ANCHOR_Y := 18.0
const BRIDGE_SCALE := 1.38

const FACADE_TEX_W := 960
const FACADE_TEX_H := 1024
const FACADE_CELL := 32
const FACADE_COLS := 30
const FACADE_ROWS := 32

var _built: bool = false
var _active: bool = false
var _camera: Camera3D
var _world_env: Environment

var _reflection_viewport: SubViewport
var _reflection_camera: Camera3D
var _water_mat: ShaderMaterial
var _building_mat: ShaderMaterial
var _emissive_base: Dictionary = {}

var _night_factor: float = -1.0
var _rain_intensity: float = -1.0
var _sun_dir: Vector3 = Vector3(0.55, 0.45, 0.45)
var _anim_time: float = 0.0
var _moving_cars: Array[Dictionary] = []
var _moving_boats: Array[Dictionary] = []

var _unit_box: BoxMesh
var _unit_cyl: CylinderMesh
var _unit_sphere: SphereMesh
var _tools: Dictionary = {}
var _materials: Dictionary = {}
var _bridge_xform: Transform3D


func _ready() -> void:
	if not _built:
		_build()
	visible = false
	set_process(false)
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func attach_camera(cam: Camera3D) -> void:
	_camera = cam
	if _reflection_camera != null and _camera != null:
		_reflection_camera.fov = _camera.fov


func attach_environment(environment: Environment) -> void:
	_world_env = environment
	if _reflection_camera != null:
		_reflection_camera.environment = _world_env


func set_vista_active(active: bool) -> void:
	if _active == active:
		return
	_active = active
	visible = active
	set_process(active)
	if _reflection_viewport != null:
		_reflection_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if active:
		_update_reflection_camera()


func sync_environment(night_factor: float, rain_intensity: float, sun_dir: Vector3 = Vector3.ZERO) -> void:
	if not _built:
		return
	var has_sun := sun_dir.length_squared() > 0.0001
	var sun_changed := has_sun and sun_dir.normalized().distance_squared_to(_sun_dir) > 0.00001
	if absf(night_factor - _night_factor) < 0.002 and absf(rain_intensity - _rain_intensity) < 0.002 and not sun_changed:
		return
	_night_factor = night_factor
	_rain_intensity = rain_intensity
	if _building_mat != null:
		if has_sun:
			_sun_dir = sun_dir.normalized()
			_building_mat.set_shader_parameter("u_sun_dir", _sun_dir)
		_building_mat.set_shader_parameter("u_night_factor", night_factor)
		_building_mat.set_shader_parameter("u_rain_intensity", rain_intensity)
	if _water_mat != null:
		_water_mat.set_shader_parameter("u_night_factor", night_factor)
		_water_mat.set_shader_parameter("u_rain_intensity", rain_intensity)
	var night_on := smoothstep(0.18, 0.82, night_factor)
	for mat_v: Variant in _emissive_base.keys():
		var mat := mat_v as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = float(_emissive_base[mat_v]) * lerpf(0.08, 1.0, night_on)


func _process(_delta: float) -> void:
	if _active and _camera != null and _reflection_camera != null:
		_anim_time += _delta
		_update_dynamics(_delta)
		_update_reflection_camera()


func _update_reflection_camera() -> void:
	if _camera == null or _reflection_camera == null:
		return
	var plane_y := global_position.y + WATER_Y
	var cam_t := _camera.global_transform
	var p := cam_t.origin
	var n := Vector3.UP
	var mirrored_basis := Basis(
		cam_t.basis.x.bounce(n),
		cam_t.basis.y.bounce(n),
		cam_t.basis.z.bounce(n)
	)
	_reflection_camera.global_transform = Transform3D(mirrored_basis, Vector3(p.x, 2.0 * plane_y - p.y, p.z))
	_reflection_camera.fov = _camera.fov
	_reflection_camera.near = 0.12
	_reflection_camera.far = HARBOR_FAR


func _build() -> void:
	_built = true
	_unit_box = BoxMesh.new()
	_unit_box.size = Vector3.ONE
	_unit_cyl = CylinderMesh.new()
	_unit_cyl.top_radius = 1.0
	_unit_cyl.bottom_radius = 1.0
	_unit_cyl.height = 1.0
	_unit_cyl.radial_segments = 8
	_unit_cyl.rings = 1
	_unit_sphere = SphereMesh.new()
	_unit_sphere.radius = 1.0
	_unit_sphere.height = 2.0
	_unit_sphere.radial_segments = 10
	_unit_sphere.rings = 5
	_bridge_xform = Transform3D(Basis(Vector3.UP, 0.12).scaled(Vector3.ONE * BRIDGE_SCALE), Vector3(130.0, 0.0, -8.0))

	_build_materials()
	_build_harbor_shore()
	_build_city()
	_build_bridge()
	_commit_surfaces()
	_build_dynamics()
	_build_reflection_and_water()
	_on_viewport_resized()


func _build_materials() -> void:
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.19, 0.21, 0.23)
	trim.roughness = 0.86
	_materials["trim"] = trim

	var steel_dark := StandardMaterial3D.new()
	steel_dark.albedo_color = Color(0.10, 0.12, 0.145)
	steel_dark.metallic = 0.58
	steel_dark.roughness = 0.40
	steel_dark.emission_enabled = true
	steel_dark.emission = Color(0.022, 0.030, 0.046)
	steel_dark.emission_energy_multiplier = 0.50
	_materials["steel_dark"] = steel_dark

	var steel_red := StandardMaterial3D.new()
	steel_red.albedo_color = Color(0.52, 0.165, 0.085)
	steel_red.metallic = 0.25
	steel_red.roughness = 0.52
	steel_red.emission_enabled = true
	steel_red.emission = Color(0.20, 0.055, 0.028)
	steel_red.emission_energy_multiplier = 0.55
	_materials["steel_red"] = steel_red

	var road := StandardMaterial3D.new()
	road.albedo_color = Color(0.045, 0.05, 0.06)
	road.roughness = 0.78
	road.metallic = 0.08
	_materials["road"] = road

	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.40, 0.41, 0.42)
	concrete.roughness = 0.92
	_materials["concrete"] = concrete

	var land := StandardMaterial3D.new()
	land.albedo_color = Color(0.085, 0.10, 0.095)
	land.roughness = 0.95
	land.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["land"] = land

	var roofgear := StandardMaterial3D.new()
	roofgear.albedo_color = Color(0.21, 0.22, 0.23)
	roofgear.roughness = 0.95
	_materials["roofgear"] = roofgear

	_building_mat = ShaderMaterial.new()
	_building_mat.shader = HARBOR_BUILDING_SHADER
	_building_mat.set_shader_parameter("u_night_factor", 0.75)
	_building_mat.set_shader_parameter("u_rain_intensity", 0.4)
	_building_mat.set_shader_parameter("u_shore_y", SHORE_Y)
	_building_mat.set_shader_parameter("u_emission_strength", 2.6)
	_building_mat.set_shader_parameter("u_sun_dir", _sun_dir)
	_build_facade_textures()
	_materials["buildings"] = _building_mat

	var stripe := StandardMaterial3D.new()
	stripe.albedo_color = Color(0.62, 0.56, 0.39)
	stripe.emission_enabled = true
	stripe.emission = Color(0.62, 0.56, 0.39)
	stripe.emission_energy_multiplier = 0.35
	stripe.roughness = 0.7
	_materials["stripe"] = stripe

	_make_light_material("lights_cool", Color(0.66, 0.84, 1.0), 4.8)
	_make_light_material("lights_warm", Color(1.0, 0.66, 0.32), 4.2)
	_make_light_material("lights_red", Color(1.0, 0.13, 0.09), 5.0)
	_make_light_material("neon_pink", Color(1.0, 0.22, 0.42), 3.2)
	_make_light_material("neon_cyan", Color(0.22, 0.82, 0.96), 3.0)
	_make_light_material("neon_amber", Color(1.0, 0.58, 0.22), 3.1)


func _tex_hash(x: float, y: float, s: float) -> float:
	var v := sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453
	return v - floor(v)


func _make_facade_atlas(dense: bool) -> Array[Image]:
	# Tileable facade atlas pair: albedo (RGB wall reflectance pattern + A glass
	# mask) and emission (clustered lit windows). Mipmaps + anisotropic filtering
	# in the shader let distant towers filter smoothly instead of shimmering.
	# Albedo is sampled raw in linear space (no source_color) so the shader can
	# normalise wall reflectance against WALL_REF deterministically.
	var albedo := Image.create_empty(FACADE_TEX_W, FACADE_TEX_H, false, Image.FORMAT_RGBA8)
	var emission := Image.create_empty(FACADE_TEX_W, FACADE_TEX_H, false, Image.FORMAT_RGBA8)
	albedo.fill(Color(0.74, 0.74, 0.74, 0.0))
	emission.fill(Color(0.0, 0.0, 0.0, 1.0))

	# Three architectural bay rhythms: 0 = glass curtain wall, 1 = punched
	# masonry, 2 = horizontal ribbon windows.
	var col_style: Array[int] = []
	var col_margin: Array[int] = []
	for cx in range(FACADE_COLS):
		var band := int(cx / 5.0)
		var style_roll := _tex_hash(float(band), 3.0, 5.0)
		var style: int = 0
		if style_roll < 0.30:
			style = 0
		elif style_roll < 0.74:
			style = 1
		else:
			style = 2
		col_style.append(style)
		var jitter := _tex_hash(float(cx), 1.0, 2.0)
		if style == 0:
			col_margin.append(1 + (1 if jitter > 0.5 else 0))
		elif style == 1:
			col_margin.append(6 + int(jitter * 2.5))
		else:
			col_margin.append(2 + int(jitter * 2.0))
	# Whole floors alternate between dark and occupied (office tenants).
	var row_density: Array[float] = []
	for cy in range(FACADE_ROWS):
		var u := _tex_hash(float(int(cy / 2.0)), 9.0, 17.0)
		if dense:
			row_density.append(0.16 + 0.52 * pow(u, 1.2))
		else:
			row_density.append(0.03 + 0.22 * pow(u, 1.5))

	for cy in range(FACADE_ROWS):
		var y0 := cy * FACADE_CELL
		for cx in range(FACADE_COLS):
			var x0 := cx * FACADE_CELL
			var style: int = col_style[cx]
			var mx: int = col_margin[cx]
			var my: int
			if style == 0:
				my = 2 + int(_tex_hash(float(cx), float(cy), 1.7) * 2.0)
			elif style == 1:
				my = 6 + int(_tex_hash(float(cx), float(cy), 1.7) * 3.0)
			else:
				my = 9 + int(_tex_hash(float(cx), float(cy), 1.7) * 2.5)
			var wx := x0 + mx
			var wy := y0 + my
			var ww := FACADE_CELL - mx * 2
			var wh := FACADE_CELL - my * 2
			if ww < 8 or wh < 8:
				continue

			var tone := 0.93 + 0.12 * _tex_hash(float(cx), float(cy), 8.1)
			if style == 0:
				# Curtain wall: darker metal spandrel / pier base.
				albedo.fill_rect(Rect2i(x0, y0, FACADE_CELL, FACADE_CELL),
					Color(0.50 * tone, 0.52 * tone, 0.55 * tone, 0.0))
			elif style == 1:
				# Punched masonry: brighter stone / brick wall panel + pier.
				albedo.fill_rect(Rect2i(x0, y0, FACADE_CELL, FACADE_CELL),
					Color(0.78 * tone, 0.76 * tone, 0.72 * tone, 0.0))
				if cx % 5 == 0:
					albedo.fill_rect(Rect2i(x0, y0, 3, FACADE_CELL), Color(0.60, 0.58, 0.55, 0.0))
			else:
				albedo.fill_rect(Rect2i(x0, y0, FACADE_CELL, FACADE_CELL),
					Color(0.70 * tone, 0.70 * tone, 0.69 * tone, 0.0))

			var frame_col: Color
			if style == 0:
				frame_col = Color(0.20, 0.23, 0.27, 0.0)
			elif style == 1:
				frame_col = Color(0.86, 0.84, 0.80, 0.0)
			else:
				frame_col = Color(0.56, 0.56, 0.55, 0.0)
			albedo.fill_rect(Rect2i(wx - 2, wy - 2, ww + 4, wh + 4), frame_col)

			# Glass albedo: slightly lighter sky tone at the top, deeper interior
			# toward the bottom so windows do not read as flat dark holes.
			var h1 := maxi(1, int(float(wh) * 0.34))
			var h2 := maxi(2, int(float(wh) * 0.72))
			albedo.fill_rect(Rect2i(wx, wy, ww, h1), Color(0.10, 0.135, 0.18, 1.0))
			albedo.fill_rect(Rect2i(wx, wy + h1, ww, h2 - h1), Color(0.062, 0.086, 0.12, 1.0))
			albedo.fill_rect(Rect2i(wx, wy + h2, ww, maxi(1, wh - h2)), Color(0.040, 0.055, 0.08, 1.0))

			if style == 0:
				albedo.fill_rect(Rect2i(x0 + FACADE_CELL / 2 - 1, wy, 2, wh), frame_col)
				albedo.fill_rect(Rect2i(wx, wy, ww, 1), Color(0.16, 0.19, 0.23, 0.0))
			elif style == 1:
				if ww >= 14:
					albedo.fill_rect(Rect2i(x0 + FACADE_CELL / 2 - 1, wy, 2, wh), Color(0.58, 0.56, 0.52, 0.0))
				if wh >= 14 and _tex_hash(float(cx), float(cy), 4.4) < 0.7:
					albedo.fill_rect(Rect2i(wx, y0 + FACADE_CELL / 2 - 1, ww, 2), Color(0.58, 0.56, 0.52, 0.0))
				albedo.fill_rect(Rect2i(wx - 2, wy + wh + 2, ww + 4, 2), Color(0.30, 0.29, 0.27, 0.0))
			else:
				if ww >= 12:
					albedo.fill_rect(Rect2i(x0 + FACADE_CELL / 2 - 1, wy, 2, wh), frame_col)

			var cid_x := int(cx / 3.0)
			var cid_y := int(cy / 2.0)
			var cell_roll := _tex_hash(float(cx), float(cy), 3.0)
			var cluster_roll := _tex_hash(float(cid_x), float(cid_y), 11.0)
			if lerpf(cell_roll, cluster_roll, 0.78) > 1.0 - row_density[cy]:
				var lamp_style := _tex_hash(float(cx), float(cy), 5.0)
				var lamp: Color
				if lamp_style < 0.56:
					lamp = Color(1.0, 0.64, 0.28)
				elif lamp_style < 0.82:
					lamp = Color(1.0, 0.82, 0.52)
				elif lamp_style < 0.965:
					lamp = Color(0.70, 0.84, 1.0)
				elif lamp_style < 0.985:
					lamp = Color(1.0, 0.45, 0.55)
				else:
					lamp = Color(0.40, 0.84, 1.0)
				var gain := lerpf(0.50, 1.0, _tex_hash(float(cx), float(cy), 9.0))
				var curtain := lerpf(0.38, 1.0, _tex_hash(float(cx), float(cy), 7.7))
				var cluster_dim := lerpf(0.72, 1.0, cluster_roll)
				var lit := lamp * (gain * curtain * cluster_dim)
				emission.fill_rect(Rect2i(wx + 1, wy + 1, ww - 2, wh - 2), Color(lit.r, lit.g, lit.b, 1.0))
				if _tex_hash(float(cx), float(cy), 21.0) < 0.42:
					var bh := maxi(2, int(float(wh - 2) * 0.34))
					emission.fill_rect(Rect2i(wx + 1, wy + 1, ww - 2, bh), Color(lit.r * 0.35, lit.g * 0.35, lit.b * 0.35, 1.0))
		# Floor slab / spandrel shadow band along the bottom of each storey.
		albedo.fill_rect(Rect2i(0, y0 + FACADE_CELL - 3, FACADE_TEX_W, 3), Color(0.46, 0.46, 0.47, 0.0))

	albedo.generate_mipmaps()
	emission.generate_mipmaps()
	var out: Array[Image] = [albedo, emission]
	return out


func _build_facade_textures() -> void:
	var dense_atlas: Array[Image] = _make_facade_atlas(true)
	var sparse_atlas: Array[Image] = _make_facade_atlas(false)
	_building_mat.set_shader_parameter("u_facade_albedo", ImageTexture.create_from_image(dense_atlas[0]))
	_building_mat.set_shader_parameter("u_facade_emission", ImageTexture.create_from_image(dense_atlas[1]))
	_building_mat.set_shader_parameter("u_facade_emission_sparse", ImageTexture.create_from_image(sparse_atlas[1]))


func _make_light_material(key: String, color: Color, energy: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color.darkened(0.35)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.25
	_materials[key] = mat
	_emissive_base[mat] = energy


func _get_st(key: String) -> SurfaceTool:
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = st
	return _tools[key] as SurfaceTool


func _st_box(key: String, size: Vector3, pos: Vector3, yaw: float = 0.0) -> void:
	var st := _get_st(key)
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(size)
	st.append_from(_unit_box, 0, Transform3D(basis, pos))


func _st_box_basis(key: String, pos: Vector3, basis: Basis) -> void:
	(_get_st(key) as SurfaceTool).append_from(_unit_box, 0, Transform3D(basis, pos))


func _st_sphere(key: String, pos: Vector3, radius: float) -> void:
	(_get_st(key) as SurfaceTool).append_from(_unit_sphere, 0, Transform3D(Basis.from_scale(Vector3.ONE * radius), pos))


func _st_cyl(key: String, a: Vector3, b: Vector3, radius: float) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.002:
		return
	var q := Quaternion(Vector3.UP, delta / length)
	var basis := Basis(q) * Basis.from_scale(Vector3(radius, length, radius))
	(_get_st(key) as SurfaceTool).append_from(_unit_cyl, 0, Transform3D(basis, (a + b) * 0.5))


func _b_box(key: String, size: Vector3, pos: Vector3, rot_z: float = 0.0) -> void:
	var basis := Basis(Vector3(0.0, 0.0, 1.0), rot_z) * Basis.from_scale(size)
	_st_box_basis(key, _bridge_xform * pos, _bridge_xform.basis * basis)


func _b_cyl(key: String, a: Vector3, b: Vector3, radius: float) -> void:
	_st_cyl(key, _bridge_xform * a, _bridge_xform * b, radius)


func _b_sphere(key: String, pos: Vector3, radius: float) -> void:
	_st_sphere(key, _bridge_xform * pos, radius)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	st.set_normal(normal); st.set_uv(Vector2.ZERO); st.add_vertex(a)
	st.set_normal(normal); st.set_uv(Vector2.ZERO); st.add_vertex(b)
	st.set_normal(normal); st.set_uv(Vector2.ZERO); st.add_vertex(c)
	st.set_normal(normal); st.set_uv(Vector2.ZERO); st.add_vertex(a)
	st.set_normal(normal); st.set_uv(Vector2.ZERO); st.add_vertex(c)
	st.set_normal(normal); st.set_uv(Vector2.ZERO); st.add_vertex(d)


func _build_harbor_shore() -> void:
	# Full-ring circular waterfront: the sea basin is everything inside
	# SHORE_RADIUS; a continuous quay wall with a low parapet and warm lamps
	# wraps the whole 360° so no viewing angle ever shows the end of the world.
	# The city ground ring behind it runs out to the horizon silhouette.
	var r_in := SHORE_RADIUS
	var r_out := GROUND_OUTER_RADIUS
	var segs := 176
	var st_land := _get_st("land")
	var st_trim := _get_st("trim")
	var cap_y := SHORE_Y + 0.85
	var cap_in := r_in + 1.8
	for i in range(segs):
		var a0 := lerpf(-PI, PI, float(i) / float(segs))
		var a1 := lerpf(-PI, PI, float(i + 1) / float(segs))
		var c0 := Vector3(cos(a0), 0.0, sin(a0))
		var c1 := Vector3(cos(a1), 0.0, sin(a1))
		_quad(st_land,
			c0 * r_in + Vector3(0.0, SHORE_Y, 0.0), c1 * r_in + Vector3(0.0, SHORE_Y, 0.0),
			c1 * r_out + Vector3(0.0, SHORE_Y, 0.0), c0 * r_out + Vector3(0.0, SHORE_Y, 0.0),
			Vector3.UP)
		var n_mid := Vector3(-(c0.x + c1.x), 0.0, -(c0.z + c1.z)).normalized()
		_quad(st_trim,
			c0 * r_in + Vector3(0.0, WATER_Y - 1.5, 0.0), c1 * r_in + Vector3(0.0, WATER_Y - 1.5, 0.0),
			c1 * r_in + Vector3(0.0, cap_y, 0.0), c0 * r_in + Vector3(0.0, cap_y, 0.0),
			n_mid)
		_quad(st_trim,
			c0 * r_in + Vector3(0.0, cap_y, 0.0), c1 * r_in + Vector3(0.0, cap_y, 0.0),
			c1 * cap_in + Vector3(0.0, cap_y, 0.0), c0 * cap_in + Vector3(0.0, cap_y, 0.0),
			Vector3.UP)
		_quad(st_trim,
			c0 * cap_in + Vector3(0.0, cap_y, 0.0), c1 * cap_in + Vector3(0.0, cap_y, 0.0),
			c1 * cap_in + Vector3(0.0, SHORE_Y, 0.0), c0 * cap_in + Vector3(0.0, SHORE_Y, 0.0),
			n_mid)
	for li in range(240):
		var a := lerpf(-PI, PI, (float(li) + 0.5) / 240.0)
		var r := r_in + 0.9
		_st_sphere("lights_warm", Vector3(cos(a) * r, SHORE_Y + 1.5, sin(a) * r), 0.5)


func _push_face(st: SurfaceTool, col: Color, n: Vector3, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(p)


func _push_box_color(st: SurfaceTool, mn: Vector3, mx: Vector3, col: Color) -> void:
	var x0 := mn.x
	var y0 := mn.y
	var z0 := mn.z
	var x1 := mx.x
	var y1 := mx.y
	var z1 := mx.z
	_push_face(st, col, Vector3(1, 0, 0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1))
	_push_face(st, col, Vector3(-1, 0, 0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(x0, y0, z0))
	_push_face(st, col, Vector3(0, 1, 0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0))
	_push_face(st, col, Vector3(0, -1, 0), Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1))
	_push_face(st, col, Vector3(0, 0, 1), Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1))
	_push_face(st, col, Vector3(0, 0, -1), Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0))


func _add_city_tower(st: SurfaceTool, cx: float, cz: float, w: float, d: float, h: float, tint: Color, seed: float, tiered: bool) -> float:
	var col := Color(tint.r, tint.g, tint.b, seed)
	var half_w := w * 0.5
	var half_d := d * 0.5
	var top_y := SHORE_Y + h
	if tiered and h > 70.0:
		var h1 := SHORE_Y + h * 0.56
		_push_box_color(st, Vector3(cx - half_w, SHORE_Y, cz - half_d), Vector3(cx + half_w, h1, cz + half_d), col)
		var w2 := half_w * 0.72
		var d2 := half_d * 0.72
		var h2 := SHORE_Y + h * 0.83
		_push_box_color(st, Vector3(cx - w2, h1, cz - d2), Vector3(cx + w2, h2, cz + d2), col)
		var w3 := half_w * 0.42
		var d3 := half_d * 0.42
		_push_box_color(st, Vector3(cx - w3, h2, cz - d3), Vector3(cx + w3, top_y, cz + d3), col)
	else:
		_push_box_color(st, Vector3(cx - half_w, SHORE_Y, cz - half_d), Vector3(cx + half_w, top_y, cz + half_d), col)
	return top_y


func _add_rooftop_gear(cx: float, cz: float, w: float, d: float, top_y: float, tiered: bool, h: float, rng: RandomNumberGenerator) -> void:
	# Mechanical penthouse, vent boxes and slim masts break up the flat roofs.
	var st := _get_st("roofgear")
	var fw := w * (0.40 if tiered else 1.0)
	var fd := d * (0.40 if tiered else 1.0)
	var gw := maxf(3.0, fw * rng.randf_range(0.34, 0.50))
	var gd := maxf(3.0, fd * rng.randf_range(0.34, 0.50))
	var gh := rng.randf_range(2.2, 4.4) + h * 0.012
	var ox := rng.randf_range(-0.16, 0.16) * fw
	var oz := rng.randf_range(-0.16, 0.16) * fd
	_push_box_color(st, Vector3(cx + ox - gw * 0.5, top_y, cz + oz - gd * 0.5), Vector3(cx + ox + gw * 0.5, top_y + gh, cz + oz + gd * 0.5), Color(1, 1, 1))
	if rng.randf() < 0.55:
		var vw := gw * rng.randf_range(0.32, 0.50)
		var vd := gd * rng.randf_range(0.32, 0.50)
		var vh := gh * rng.randf_range(0.45, 0.80)
		var vx := cx - ox * 1.4
		var vz := cz - oz * 1.4
		_push_box_color(st, Vector3(vx - vw * 0.5, top_y, vz - vd * 0.5), Vector3(vx + vw * 0.5, top_y + vh, vz + vd * 0.5), Color(1, 1, 1))
	if h > 130.0 and rng.randf() < 0.55:
		var mh := rng.randf_range(10.0, 24.0)
		var mx := cx + ox + gw * 0.25
		var mz := cz + oz
		_push_box_color(st, Vector3(mx - 0.3, top_y + gh, mz - 0.3), Vector3(mx + 0.3, top_y + gh + mh, mz + 0.3), Color(1, 1, 1))
		_st_sphere("lights_red", Vector3(mx, top_y + gh + mh + 0.6, mz), 0.9)


func _add_tower_sign(cx: float, cz: float, w: float, d: float, top_y: float, rng: RandomNumberGenerator) -> void:
	# A thin lit blade sign on the inward face of a few waterfront towers.
	var keys: Array[String] = ["neon_pink", "neon_cyan", "neon_amber"]
	var key: String = keys[rng.randi_range(0, keys.size() - 1)]
	var inward := Vector2(-cx, -cz).normalized()
	var reach := absf(inward.x) * w * 0.5 + absf(inward.y) * d * 0.5 + 0.35
	var yaw := atan2(inward.x, inward.y)
	var sw := rng.randf_range(1.4, 2.6)
	var sh := rng.randf_range(3.4, 6.2)
	var sign_y := rng.randf_range(0.30, 0.50) * top_y
	var pos := Vector3(cx + inward.x * reach, sign_y, cz + inward.y * reach)
	_st_box(key, Vector3(sw, sh, 0.45), pos, yaw)


func _add_landmark(st: SurfaceTool, rng: RandomNumberGenerator, tints: Array[Color], landmarks: Array[Vector2], occupied: Array[Rect2], a: float, r: float, h: float, w: float, d: float, spire_h: float, tint_idx: int, crown_key: String) -> void:
	var cx := cos(a) * r
	var cz := sin(a) * r
	landmarks.append(Vector2(cx, cz))
	occupied.append(Rect2(cx - w * 0.5 - 6.0, cz - d * 0.5 - 6.0, w + 12.0, d + 12.0))
	var tint: Color = tints[tint_idx]
	var seed := rng.randf()
	var top := _add_city_tower(st, cx, cz, w, d, h, tint, seed, true)
	if crown_key != "" and h > 70.0:
		# Illuminated crown rings on the top tier, like landmark towers at night.
		var crown_w := w * 0.42 + 1.0
		var crown_d := d * 0.42 + 1.0
		var tier_y0 := SHORE_Y + h * 0.83
		var tier_y1 := SHORE_Y + h
		var band_h := maxf(1.3, h * 0.006)
		for bi in range(3):
			var by := lerpf(tier_y0, tier_y1, 0.18 + 0.34 * float(bi))
			_st_box(crown_key, Vector3(crown_w, band_h, crown_d), Vector3(cx, by, cz))
	_add_rooftop_gear(cx, cz, w, d, top, true, h, rng)
	if spire_h > 0.0:
		var sw := maxf(1.4, w * 0.055)
		var scol := Color(tint.r, tint.g, tint.b, seed)
		var sw2 := sw * 0.45
		_push_box_color(st, Vector3(cx - sw, top, cz - sw), Vector3(cx + sw, top + spire_h * 0.55, cz + sw), scol)
		_push_box_color(st, Vector3(cx - sw2, top + spire_h * 0.55, cz - sw2), Vector3(cx + sw2, top + spire_h, cz + sw2), scol)
		top += spire_h
	_st_sphere("lights_red", Vector3(cx, top + 1.8, cz), 1.5)


func _add_city_band(st: SurfaceTool, rng: RandomNumberGenerator, tints: Array[Color], avoid: Array[Vector2], occupied: Array[Rect2], count: int, r0: float, r1: float, h_min: float, h_max: float, w_min: float, w_max: float, d_min: float, d_max: float, tiered_chance: float) -> void:
	var clusters: Array[float] = [-0.30, 0.05, 0.38, 0.85, 2.1, -2.2]
	var placed := 0
	var attempts := 0
	var max_attempts := count * 10
	while placed < count and attempts < max_attempts:
		attempts += 1
		var a := rng.randf_range(-PI, PI)
		var r := rng.randf_range(r0, r1)
		var cx := cos(a) * r
		var cz := sin(a) * r
		var p := Vector2(cx, cz)
		var blocked := false
		for other: Vector2 in avoid:
			if p.distance_to(other) < 46.0:
				blocked = true
				break
		if blocked:
			continue
		var w := rng.randf_range(w_min, w_max)
		var d := rng.randf_range(d_min, d_max)
		var half_diag := sqrt(w * w + d * d) * 0.5
		# Keep every footprint on the land ring, clear of the quay promenade.
		if r - half_diag < SHORE_RADIUS + 12.0 or r + half_diag > CITY_GROUND_RADIUS - 8.0:
			continue
		var fp := Rect2(cx - w * 0.5 - 2.5, cz - d * 0.5 - 2.5, w + 5.0, d + 5.0)
		var hit := false
		for other_rect: Rect2 in occupied:
			if fp.intersects(other_rect):
				hit = true
				break
		if hit:
			continue
		occupied.append(fp)
		var h := rng.randf_range(h_min, h_max)
		if tiered_chance > 0.0:
			var boost := 1.0
			for ca: float in clusters:
				var da := angle_difference(a, ca)
				boost = maxf(boost, 1.0 + 0.45 * exp(-pow(da / 0.22, 2.0)))
			h *= boost
		var tint: Color = tints[rng.randi_range(0, tints.size() - 1)]
		var seed := rng.randf()
		var tiered := rng.randf() < tiered_chance
		var near_waterfront := r0 < 400.0
		if near_waterfront:
			# Low street-level podium with its own storefront rhythm so the
			# waterfront blocks do not spring straight out of the ground.
			var pw := w + rng.randf_range(5.0, 9.0)
			var pd := d + rng.randf_range(5.0, 9.0)
			var ph := rng.randf_range(6.5, 10.5)
			var pcol := Color(tint.r * 0.80, tint.g * 0.78, tint.b * 0.74, fposmod(seed + 0.37, 1.0))
			_push_box_color(st, Vector3(cx - pw * 0.5, SHORE_Y, cz - pd * 0.5), Vector3(cx + pw * 0.5, SHORE_Y + ph, cz + pd * 0.5), pcol)
		var top := _add_city_tower(st, cx, cz, w, d, h, tint, seed, tiered)
		if h > 34.0:
			_add_rooftop_gear(cx, cz, w, d, top, tiered, h, rng)
		if near_waterfront and rng.randf() < 0.24:
			_add_tower_sign(cx, cz, w, d, top, rng)
		if top > 185.0:
			_st_sphere("lights_red", Vector3(cx, top + 1.6, cz), 1.15)
		placed += 1


func _build_city() -> void:
	# Full 360° procedural skyline in 5 depth bands: waterfront blocks just
	# across the 480 m basin, mid-rise neighbourhoods, dense high-rise clusters
	# and a far silhouette ring. Footprints are collision-checked so towers
	# never interpenetrate each other. Landmarks use tiered crowns and spires.
	var st := _get_st("buildings")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	var tints: Array[Color] = [
		# Warm masonry (0..14): limestone, sandstone, brick, terracotta, brownstone
		Color(0.86, 0.78, 0.62),
		Color(0.78, 0.64, 0.45),
		Color(0.70, 0.52, 0.34),
		Color(0.62, 0.35, 0.25),
		Color(0.47, 0.28, 0.21),
		Color(0.74, 0.66, 0.55),
		Color(0.82, 0.72, 0.56),
		Color(0.66, 0.40, 0.28),
		Color(0.58, 0.46, 0.34),
		Color(0.38, 0.31, 0.26),
		Color(0.76, 0.60, 0.42),
		Color(0.52, 0.42, 0.33),
		Color(0.80, 0.74, 0.64),
		Color(0.56, 0.30, 0.22),
		Color(0.84, 0.70, 0.50),
		# Cool modern glass towers (15..19): deep blue, teal, navy, slate, smoke
		Color(0.10, 0.25, 0.36),
		Color(0.08, 0.27, 0.30),
		Color(0.13, 0.22, 0.34),
		Color(0.09, 0.19, 0.28),
		Color(0.18, 0.28, 0.38),
		# Extra warm masonry weights so the skyline leans sun-baked stone / brick
		Color(0.68, 0.56, 0.42),
		Color(0.60, 0.44, 0.33),
		Color(0.76, 0.70, 0.58),
	]
	var avoid: Array[Vector2] = []
	# Keep the bridge approach corridor on both headlands clear of towers.
	for z_step in range(-12, 13):
		if absi(z_step) < 4:
			continue
		var bp: Vector3 = _bridge_xform * Vector3(0.0, 0.0, float(z_step) * 55.0)
		avoid.append(Vector2(bp.x, bp.z))
	var occupied: Array[Rect2] = []
	_add_landmark(st, rng, tints, avoid, occupied, 0.16, 560.0, 360.0, 40.0, 38.0, 55.0, 3, "lights_warm")
	_add_landmark(st, rng, tints, avoid, occupied, -0.10, 660.0, 300.0, 36.0, 34.0, 32.0, 15, "lights_cool")
	_add_landmark(st, rng, tints, avoid, occupied, 0.36, 620.0, 260.0, 34.0, 30.0, 18.0, 4, "")
	_add_landmark(st, rng, tints, avoid, occupied, 0.58, 760.0, 310.0, 34.0, 30.0, 40.0, 3, "lights_warm")
	_add_landmark(st, rng, tints, avoid, occupied, -0.38, 700.0, 240.0, 34.0, 30.0, 0.0, 0, "neon_cyan")
	_add_landmark(st, rng, tints, avoid, occupied, 0.76, 540.0, 190.0, 30.0, 28.0, 0.0, 2, "")
	_add_landmark(st, rng, tints, avoid, occupied, -0.70, 640.0, 180.0, 30.0, 26.0, 0.0, 5, "")
	_add_landmark(st, rng, tints, avoid, occupied, 1.48, 680.0, 230.0, 30.0, 28.0, 24.0, 16, "lights_cool")
	_add_landmark(st, rng, tints, avoid, occupied, 1.90, 600.0, 180.0, 28.0, 26.0, 0.0, 4, "")
	_add_landmark(st, rng, tints, avoid, occupied, 2.45, 700.0, 250.0, 32.0, 30.0, 28.0, 3, "lights_warm")
	_add_landmark(st, rng, tints, avoid, occupied, -1.88, 650.0, 230.0, 30.0, 28.0, 20.0, 0, "lights_cool")
	_add_landmark(st, rng, tints, avoid, occupied, -2.55, 740.0, 270.0, 32.0, 30.0, 30.0, 3, "lights_warm")
	_add_landmark(st, rng, tints, avoid, occupied, 3.02, 660.0, 220.0, 30.0, 28.0, 18.0, 1, "neon_amber")
	_add_city_band(st, rng, tints, avoid, occupied, 170, 262.0, 352.0, 24.0, 78.0, 14.0, 26.0, 12.0, 22.0, 0.05)
	_add_city_band(st, rng, tints, avoid, occupied, 190, 356.0, 525.0, 48.0, 140.0, 16.0, 30.0, 14.0, 26.0, 0.25)
	_add_city_band(st, rng, tints, avoid, occupied, 130, 530.0, 765.0, 80.0, 210.0, 20.0, 34.0, 18.0, 30.0, 0.50)
	_add_city_band(st, rng, tints, avoid, occupied, 70, 770.0, 1045.0, 130.0, 280.0, 22.0, 38.0, 20.0, 32.0, 0.70)
	_add_city_band(st, rng, tints, avoid, occupied, 170, 1050.0, 1335.0, 70.0, 190.0, 22.0, 36.0, 20.0, 32.0, 0.35)


func _deck_y(z: float) -> float:
	var az := absf(z)
	if az <= BRIDGE_RAMP_START:
		return BRIDGE_DECK_Y
	var t := clampf((az - BRIDGE_RAMP_START) / (BRIDGE_HALF_LEN - BRIDGE_RAMP_START), 0.0, 1.0)
	return lerpf(BRIDGE_DECK_Y, BRIDGE_END_Y, t * t * (3.0 - 2.0 * t))


func _cable_height(z: float) -> float:
	var az := absf(z)
	if az <= BRIDGE_HALF_SPAN:
		var t := az / BRIDGE_HALF_SPAN
		return BRIDGE_CABLE_MID + (BRIDGE_CABLE_TOP - BRIDGE_CABLE_MID) * t * t
	var side_t := clampf((az - BRIDGE_HALF_SPAN) / (BRIDGE_ANCHOR_Z - BRIDGE_HALF_SPAN), 0.0, 1.0)
	return lerpf(BRIDGE_CABLE_TOP, BRIDGE_ANCHOR_Y, side_t) + sin(side_t * PI) * 1.6


func _b_seg(key: String, x: float, width: float, height: float, z0: float, z1: float, dy: float) -> void:
	var y0 := _deck_y(z0) + dy
	var y1 := _deck_y(z1) + dy
	var dz := z1 - z0
	var dyv := y1 - y0
	var length := sqrt(dz * dz + dyv * dyv)
	if length < 0.001:
		return
	var pitch := -atan2(dyv, dz)
	var basis := Basis(Vector3(1.0, 0.0, 0.0), pitch) * Basis.from_scale(Vector3(width, height, length))
	_st_box_basis(key, _bridge_xform * Vector3(x, (y0 + y1) * 0.5, (z0 + z1) * 0.5), _bridge_xform.basis * basis)


func _build_bridge() -> void:
	var half_span := BRIDGE_HALF_SPAN
	var anchor_z := BRIDGE_ANCHOR_Z
	var tower_top := 86.0

	# Structural spans: flat main/approach deck plus eased ramps down to the
	# headlands at ±500 m so the bridge lands cleanly on real ground.
	var spans: Array[Vector2] = []
	var ramp_chunks := 16
	for i in range(ramp_chunks):
		spans.append(Vector2(
			lerpf(-BRIDGE_HALF_LEN, -BRIDGE_RAMP_START, float(i) / float(ramp_chunks)),
			lerpf(-BRIDGE_HALF_LEN, -BRIDGE_RAMP_START, float(i + 1) / float(ramp_chunks))))
	spans.append(Vector2(-BRIDGE_RAMP_START, BRIDGE_RAMP_START))
	for i in range(ramp_chunks):
		spans.append(Vector2(
			lerpf(BRIDGE_RAMP_START, BRIDGE_HALF_LEN, float(i) / float(ramp_chunks)),
			lerpf(BRIDGE_RAMP_START, BRIDGE_HALF_LEN, float(i + 1) / float(ramp_chunks))))

	# Piers, towers and tower-footing plinths (legs run into the water).
	for zi: float in [-half_span, half_span]:
		_b_box("trim", Vector3(22.0, 7.5, 8.6), Vector3(0.0, 1.2, zi))
	for zi: float in [-half_span, half_span]:
		for xi: float in [-6.5, 6.5]:
			_b_box("steel_red", Vector3(2.5, tower_top + 3.0, 3.7), Vector3(xi, (tower_top - 3.0) * 0.5, zi))
			_b_box("steel_dark", Vector3(0.35, tower_top - 4.0, 3.85), Vector3(xi - 1.28, 40.5, zi))
		for by: float in [25.0, 42.0, 58.0, 72.5, 80.0]:
			_b_box("steel_red", Vector3(15.2, 0.9, 1.0), Vector3(0.0, by, zi - 1.0))
			_b_box("steel_red", Vector3(15.2, 0.9, 1.0), Vector3(0.0, by, zi + 1.0))
		for span_i in range(3):
			var y0 := 25.0 + float(span_i) * 16.0
			var y1 := y0 + 16.0
			_b_diag("steel_red", Vector3(-6.5, y0, zi - 0.2), Vector3(6.5, y1, zi - 0.2), 0.62, 0.55)
			_b_diag("steel_red", Vector3(6.5, y0, zi - 0.2), Vector3(-6.5, y1, zi - 0.2), 0.62, 0.55)
			_b_diag("steel_red", Vector3(-6.5, y0, zi + 0.2), Vector3(6.5, y1, zi + 0.2), 0.62, 0.55)
			_b_diag("steel_red", Vector3(6.5, y0, zi + 0.2), Vector3(-6.5, y1, zi + 0.2), 0.62, 0.55)
		_b_sphere("lights_red", Vector3(-6.5, tower_top + 1.1, zi), 0.9)
		_b_sphere("lights_red", Vector3(6.5, tower_top + 1.1, zi), 0.9)

	# Concrete anchorage caissons at the end of the side spans.
	for sz: float in [-1.0, 1.0]:
		var az := BRIDGE_ANCHOR_Z * sz
		_b_box("concrete", Vector3(22.0, 20.4, 20.0), Vector3(0.0, 7.6, az))
		_b_box("concrete", Vector3(24.0, 1.2, 22.0), Vector3(0.0, 17.6, az))

	# Approach-ramp piers in the water and abutments on the headlands.
	for pz_abs: float in [365.0, 410.0, 455.0]:
		for sz2: float in [-1.0, 1.0]:
			var pz := pz_abs * sz2
			var top_y := _deck_y(pz) - 1.7
			var bottom_y := WATER_Y - 1.5
			var ph := top_y - bottom_y
			_b_box("concrete", Vector3(11.5, ph, 3.6), Vector3(0.0, (top_y + bottom_y) * 0.5, pz))
	for sz3: float in [-1.0, 1.0]:
		_b_box("concrete", Vector3(18.0, 4.2, 16.0), Vector3(0.0, 1.4, 498.0 * sz3))
		for ex: float in [-4.4, 4.4]:
			_b_sphere("lights_red", Vector3(ex, BRIDGE_END_Y + 3.4, 494.0 * sz3), 0.55)

	# Deck slab, truss underside, guard rails, edge lines and lane dashes.
	for span_v: Vector2 in spans:
		var a := span_v.x
		var b := span_v.y
		_b_seg("road", 0.0, 13.2, 1.25, a, b, 0.0)
		_b_seg("steel_dark", 0.0, 14.6, 0.55, a, b, -0.8)
		for sx: float in [-6.7, 6.7]:
			_b_seg("steel_red", sx, 0.40, 0.42, a, b, 2.6)
			_b_seg("steel_red", sx, 0.30, 0.32, a, b, 0.85)
		for ex2: float in [-1.4, 1.4]:
			_b_seg("stripe", ex2, 0.12, 0.03, a, b, 0.65)
	for pz_i in range(-35, 36):
		var pz2 := float(pz_i) * 14.0
		for sx2: float in [-6.7, 6.7]:
			_b_box("steel_red", Vector3(0.26, 1.7, 0.26), Vector3(sx2, _deck_y(pz2) + 1.65, pz2))
	for dz_i in range(-55, 56):
		var dz := float(dz_i) * 9.0
		if absf(dz) > BRIDGE_HALF_LEN - 4.0:
			continue
		_b_seg("stripe", 0.0, 0.24, 0.035, dz - 2.0, dz + 2.0, 0.66)

	# Double rows of warm road lamps running the whole bridge length.
	for lz_i in range(-30, 31):
		var lz := float(lz_i) * 16.0
		if absf(lz) > BRIDGE_HALF_LEN - 6.0:
			continue
		var ly := _deck_y(lz)
		for lx: float in [-5.6, 5.6]:
			_b_box("steel_dark", Vector3(0.16, 3.1, 0.16), Vector3(lx, ly + 2.2, lz))
			_b_box("steel_dark", Vector3(0.95, 0.14, 0.14), Vector3(lx - signf(lx) * 0.42, ly + 3.78, lz))
			_b_sphere("lights_warm", Vector3(lx - signf(lx) * 0.85, ly + 3.62, lz), 0.45)

	# Main suspension cables, glowing bulbs and vertical suspenders, both sides.
	for sx3: float in [-6.5, 6.5]:
		var prev_pt := Vector3(sx3, _cable_height(-anchor_z), -anchor_z)
		var seg_n := 120
		for si in range(1, seg_n + 1):
			var z0 := lerpf(-anchor_z, anchor_z, float(si) / float(seg_n))
			var cur_pt := Vector3(sx3, _cable_height(z0), z0)
			_b_cyl("steel_dark", prev_pt, cur_pt, 0.44)
			prev_pt = cur_pt
		for bi in range(-40, 41):
			var bz := float(bi) * 8.2
			if absf(bz) > anchor_z - 4.0:
				continue
			var by := _cable_height(bz)
			_b_sphere("lights_cool", Vector3(sx3, by + 0.72, bz), 0.42)
		for hi in range(-40, 41):
			var hz := float(hi) * 8.2
			if absf(hz) > anchor_z - 6.0:
				continue
			var hy := _cable_height(hz)
			var dzy := _deck_y(hz)
			if hy > dzy + 2.4:
				_b_cyl("steel_dark", Vector3(sx3, dzy + 0.7, hz), Vector3(sx3, hy, hz), 0.095)

	# Extra pier / waterfront lamps at the bridge feet.
	for zi2: float in [-half_span, half_span]:
		for xi2: float in [-9.6, 9.6]:
			_b_sphere("lights_warm", Vector3(xi2, 6.8, zi2), 0.55)


func _b_diag(key: String, a: Vector3, b: Vector3, width: float, depth: float) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.01:
		return
	# Unit box X axis follows the brace direction in the bridge's local XY plane.
	var basis := Basis(Vector3(0.0, 0.0, 1.0), atan2(delta.y, delta.x)) * Basis.from_scale(Vector3(length, width, depth))
	_st_box_basis(key, _bridge_xform * ((a + b) * 0.5), _bridge_xform.basis * basis)


func _commit_surfaces() -> void:
	for key_v: Variant in _tools.keys():
		var key := str(key_v)
		var st := _tools[key_v] as SurfaceTool
		var mesh: ArrayMesh = st.commit()
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "HV_" + key
		mi.mesh = mesh
		mi.material_override = _materials.get(key, _materials["trim"]) as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1
		add_child(mi)


func _mesh_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_box
	mi.scale = size
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_dynamics() -> void:
	# Small, cheap animated details give the vista unmistakable life: traffic
	# crawls across the bridge in both directions and two harbour boats slide
	# slowly across the water. Their colours & lights reflect in the water.
	var body_mat: Material = _materials["steel_dark"] as Material
	var head_mat: Material = _materials["lights_cool"] as Material
	var tail_mat: Material = _materials["lights_red"] as Material
	var rng := RandomNumberGenerator.new()
	rng.seed = 90917
	var bridge_yaw := _bridge_xform.basis.get_euler().y
	for i in range(10):
		var dir := -1.0 if i % 2 == 0 else 1.0
		var x := -2.8 if dir < 0.0 else 2.8
		var car_root := Node3D.new()
		car_root.name = "TrafficCar%d" % i
		add_child(car_root)
		car_root.rotation.y = bridge_yaw + (0.0 if dir < 0.0 else PI)
		_mesh_box(car_root, Vector3(1.55, 0.55, 2.8), Vector3(0.0, 0.5, 0.0), body_mat)
		for lx: float in [-0.52, 0.52]:
			_mesh_box(car_root, Vector3(0.28, 0.16, 0.18), Vector3(lx, 0.52, -1.45), head_mat)
			_mesh_box(car_root, Vector3(0.24, 0.13, 0.16), Vector3(lx, 0.52, 1.45), tail_mat)
		var start_z := -205.0 + float(i) * 41.0 + rng.randf_range(-8.0, 8.0)
		car_root.position = _bridge_xform * Vector3(x, _deck_y(start_z) + 0.45, start_z)
		_moving_cars.append({
			"node": car_root,
			"x": x,
			"z": start_z,
			"dir": dir,
			"speed": rng.randf_range(12.0, 18.5),
		})

	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.065, 0.085, 0.115)
	hull_mat.roughness = 0.48
	hull_mat.metallic = 0.28
	var hull_upper_mat := StandardMaterial3D.new()
	hull_upper_mat.albedo_color = Color(0.66, 0.70, 0.72)
	hull_upper_mat.roughness = 0.55
	var cabin_mat := StandardMaterial3D.new()
	cabin_mat.albedo_color = Color(0.72, 0.74, 0.75)
	cabin_mat.roughness = 0.62
	var vessel_glass := StandardMaterial3D.new()
	vessel_glass.albedo_color = Color(0.035, 0.06, 0.085)
	vessel_glass.roughness = 0.15
	vessel_glass.metallic = 0.35
	var funnel_mat := StandardMaterial3D.new()
	funnel_mat.albedo_color = Color(0.60, 0.24, 0.10)
	funnel_mat.roughness = 0.58
	var lifeboat_mat := StandardMaterial3D.new()
	lifeboat_mat.albedo_color = Color(0.84, 0.45, 0.12)
	lifeboat_mat.roughness = 0.55
	var warm_mat: Material = _materials["lights_warm"] as Material
	var boat_specs: Array[Vector4] = [
		Vector4(252.0, 36.0, 0.82, 1.0),
		Vector4(348.0, -108.0, -0.62, -1.0),
	]
	for bi in range(boat_specs.size()):
		var bs: Vector4 = boat_specs[bi]
		var boat := Node3D.new()
		boat.name = "HarborBoat%d" % bi
		add_child(boat)
		var s := 1.0 if bi == 0 else 0.72
		# Layered harbour ferry: dark lower hull, pale upper hull, glazed saloon,
		# upper deck, wheelhouse, funnel, lifeboats and navigation lights.
		_mesh_box(boat, Vector3(4.8, 1.35, 24.0) * s, Vector3(0.0, 0.65, 0.0) * s, hull_mat)
		_mesh_box(boat, Vector3(5.1, 0.95, 22.4) * s, Vector3(0.0, 1.55, 0.4) * s, hull_upper_mat)
		_mesh_box(boat, Vector3(3.4, 1.4, 4.0) * s, Vector3(0.0, 1.4, -12.2) * s, hull_upper_mat).rotation.y = PI * 0.25
		_mesh_box(boat, Vector3(4.45, 2.25, 15.2) * s, Vector3(0.0, 3.05, 1.0) * s, cabin_mat)
		_mesh_box(boat, Vector3(4.50, 0.62, 13.6) * s, Vector3(0.0, 3.26, 1.0) * s, vessel_glass)
		_mesh_box(boat, Vector3(3.95, 0.30, 13.4) * s, Vector3(0.0, 4.28, 1.0) * s, hull_mat)
		_mesh_box(boat, Vector3(2.85, 1.65, 4.4) * s, Vector3(0.0, 5.15, -2.4) * s, cabin_mat)
		_mesh_box(boat, Vector3(2.90, 0.60, 4.2) * s, Vector3(0.0, 5.38, -2.4) * s, vessel_glass)
		_mesh_box(boat, Vector3(3.2, 0.20, 4.8) * s, Vector3(0.0, 6.02, -2.4) * s, hull_mat)
		_mesh_box(boat, Vector3(0.85, 1.55, 1.15) * s, Vector3(0.0, 5.25, 3.4) * s, funnel_mat)
		_mesh_box(boat, Vector3(0.95, 0.22, 1.25) * s, Vector3(0.0, 6.08, 3.4) * s, hull_mat)
		for lb_x: float in [-2.3, 2.3]:
			_mesh_box(boat, Vector3(0.42, 0.40, 2.8) * s, Vector3(lb_x, 4.72, 4.8) * s, lifeboat_mat)
		_mesh_box(boat, Vector3(0.28, 1.9, 0.28) * s, Vector3(0.0, 7.05, -2.4) * s, body_mat)
		_mesh_box(boat, Vector3(0.30, 0.34, 0.30) * s, Vector3(0.0, 8.06, -2.4) * s, warm_mat)
		_mesh_box(boat, Vector3(0.24, 0.24, 0.24) * s, Vector3(0.0, 2.15, -12.2) * s, head_mat)
		for side_x: float in [-2.5, 2.5]:
			_mesh_box(boat, Vector3(0.20, 0.20, 0.20) * s, Vector3(side_x, 4.9, -7.6) * s, head_mat)
		_mesh_box(boat, Vector3(0.20, 0.20, 0.20) * s, Vector3(0.0, 4.95, 8.2) * s, tail_mat)
		boat.position = Vector3(bs.x, WATER_Y + 0.02, bs.y)
		_moving_boats.append({
			"node": boat,
			"x": bs.x,
			"z": bs.y,
			"speed": bs.z,
			"dir": bs.w,
		})


func _update_dynamics(delta: float) -> void:
	for cv: Dictionary in _moving_cars:
		var z := float(cv["z"]) + float(cv["speed"]) * float(cv["dir"]) * delta
		z = fposmod(z + 297.0, 594.0) - 297.0
		cv["z"] = z
		var car := cv["node"] as Node3D
		car.position = _bridge_xform * Vector3(float(cv["x"]), _deck_y(z) + 0.45, z)
	for bv: Dictionary in _moving_boats:
		var z2 := float(bv["z"]) + float(bv["speed"]) * float(bv["dir"]) * delta
		if z2 > 185.0:
			z2 = -185.0
		elif z2 < -185.0:
			z2 = 185.0
		bv["z"] = z2
		var boat := bv["node"] as Node3D
		boat.position = Vector3(float(bv["x"]), WATER_Y + 0.02, z2)


func _build_reflection_and_water() -> void:
	_reflection_viewport = SubViewport.new()
	_reflection_viewport.name = "HarborReflectionViewport"
	_reflection_viewport.size = Vector2i(960, 600)
	_reflection_viewport.own_world_3d = false
	_reflection_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_reflection_viewport.transparent_bg = false
	_reflection_viewport.handle_input_locally = false
	_reflection_viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_reflection_viewport)

	_reflection_camera = Camera3D.new()
	_reflection_camera.name = "MirroredHarborCamera"
	_reflection_camera.cull_mask = 1
	_reflection_camera.near = 0.12
	_reflection_camera.far = HARBOR_FAR
	_reflection_camera.current = true
	if _camera != null:
		_reflection_camera.fov = _camera.fov
	if _world_env != null:
		_reflection_camera.environment = _world_env
	_reflection_viewport.add_child(_reflection_camera)

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = HARBOR_WATER_SHADER
	_water_mat.set_shader_parameter("u_reflection_tex", _reflection_viewport.get_texture())
	_water_mat.set_shader_parameter("u_night_factor", 0.75)
	_water_mat.set_shader_parameter("u_rain_intensity", 0.4)

	var plane := PlaneMesh.new()
	plane.size = Vector2(3400.0, 3400.0)
	var water := MeshInstance3D.new()
	water.name = "HarborWaterPlane"
	water.mesh = plane
	water.material_override = _water_mat
	water.position = Vector3(0.0, WATER_Y, 0.0)
	water.layers = 2
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.custom_aabb = AABB(Vector3(-1700.0, -1.0, -1700.0), Vector3(3400.0, 2.0, 3400.0))
	add_child(water)


func _on_viewport_resized() -> void:
	if not _built or _reflection_viewport == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vs := vp.get_visible_rect().size
	if vs.x <= 1.0 or vs.y <= 1.0:
		return
	# Half-resolution planar pass is plenty for a rippled water surface and
	# keeps the extra draw inside the Mac / thin-laptop GPU budget.
	var w := int(clampf(vs.x * 0.50, 400.0, 800.0))
	var h := maxi(240, int(round(float(w) * vs.y / vs.x)))
	_reflection_viewport.size = Vector2i(w, h)
