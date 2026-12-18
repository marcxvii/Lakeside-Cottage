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
const HARBOR_PROP_SHADER := preload("res://shaders/harbor_prop.gdshader")
const HARBOR_WAKE_SHADER := preload("res://shaders/harbor_wake.gdshader")

const PROP_XF := Transform3D.IDENTITY
# Emission classes understood by harbor_prop.gdshader (vertex colour alpha).
const MODE_NEON := 0.80
const MODE_WINDOW := 1.0
const MODE_BEACON := 0.60
const MODE_SOFT := 0.72
const FERRIS_POS := Vector3(186.0, 0.0, 110.0)
const FERRIS_HUB_H := 64.0
const FERRIS_RADIUS := 40.0
const FERRIS_PODS := 20
const MARINA_X := 203.0
const MARINA_Z0 := 14.0
const MARINA_Z1 := 98.0
const TOWER_POS_X := 583.0
const TOWER_POS_Z := -143.0
const SUPERTALL_X := 821.0
const SUPERTALL_Z := 254.0

# The mirror must not see the submerged terrain, player or interior.
const REFLECTION_LAYER := 1 << 2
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
# Positive side terminates at its waterfront anchorage just past pylon B;
# the old inland viaduct corridor is handed back to the city infill instead.
const BRIDGE_CITY_ANCHOR_Z := 146.0
const BRIDGE_TRAFFIC_Z_MIN := -372.0
const BRIDGE_CABLE_TOP := 82.0
const BRIDGE_CABLE_MID := 34.0
const BRIDGE_ANCHOR_Y := 18.0
const BRIDGE_SCALE := 1.38

const FACADE_TEX_W := 960
const FACADE_TEX_H := 1024
const FACADE_CELL := 32
const FACADE_COLS := 30
const FACADE_ROWS := 32

# City routes: hull type, count, ellipse (centre X/Z and radii), signed
# cruising speed in m/s and starting angle. Outer lanes wrap the whole island.
const QUAY_LANES := [
	["cruise", 3, Vector4(-49, 0, 163, 200), 2.2, 0.14],
	["ferry", 4, Vector4(-44, 0, 147, 175), -3.6, 0.48],
	["yacht", 7, Vector4(-31, 0, 130, 150), 5.3, 0.36],
	["speedboat", 2, Vector4(-117, 0, 24, 74), -8.4, 0.7],
	["speedboat", 2, Vector4(158, -60, 22, 54), 8.1, 1.2],
	["speedboat", 2, Vector4(-9, -69, 88, 35), 8.6, 0.8],
	["sailboat", 5, Vector4(-7, -64, 73, 22), -2.5, 0.55],
	["sampan", 3, Vector4(-9, -26, 48, 7), 1.5, 1.4],
]

var _built: bool = false
var _active: bool = false
var _quay_counts: Dictionary = {}
var has_quay := false:
	set(value):
		if has_quay == value:
			return
		has_quay = value
		for fleet: MultiMesh in _quay_counts:
			fleet.visible_instance_count = _quay_counts[fleet] if value else -1

var _camera: Camera3D
var _world_env: Environment

var _reflection_viewport: SubViewport
var _reflection_camera: Camera3D
var _water_mat: ShaderMaterial
var _building_mat: ShaderMaterial
var _prop_mat: ShaderMaterial
var _wake_mat: ShaderMaterial
var _emissive_base: Dictionary = {}
var _wake_st: SurfaceTool = null
var _wake_verts: int = 0

var _night_factor: float = -1.0
var _rain_intensity: float = -1.0
var _sun_dir: Vector3 = Vector3(0.55, 0.45, 0.45)
var _anim_time: float = 0.0
var _car_specs: Array[Dictionary] = []
var _boat_specs: Array[Dictionary] = []
var _ferris_wheel: MeshInstance3D
var _ferris_pods_node: MultiMeshInstance3D
var _ferris_pod_mm: MultiMesh
var _ferris_hub: Vector3 = Vector3.ZERO
var _ferris_basis: Basis = Basis.IDENTITY
var _ferris_angle: float = 0.0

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
	if _prop_mat != null:
		if has_sun:
			_prop_mat.set_shader_parameter("u_sun_dir", _sun_dir)
		_prop_mat.set_shader_parameter("u_night_factor", night_factor)
		_prop_mat.set_shader_parameter("u_rain_intensity", rain_intensity)
	if _wake_mat != null:
		_wake_mat.set_shader_parameter("u_night_factor", night_factor)
		_wake_mat.set_shader_parameter("u_rain_intensity", rain_intensity)
	var night_on := smoothstep(0.18, 0.82, night_factor)
	for mat_v: Variant in _emissive_base.keys():
		var mat := mat_v as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = float(_emissive_base[mat_v]) * lerpf(0.08, 1.0, night_on)


func _process(_delta: float) -> void:
	if _active and _camera != null and _reflection_camera != null:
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
	_build_ferris_wheel()
	_build_marina()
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
	_emissive_base[steel_red] = 1.25
	_emissive_base[steel_dark] = 1.05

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
	roofgear.albedo_color = Color(0.25, 0.26, 0.29)
	roofgear.roughness = 0.88
	# Subtle city-ambient luminance at night so rooftop plant never reads as a
	# dead black cut-out floating in front of the lit skyline.
	roofgear.emission_enabled = true
	roofgear.emission = Color(0.075, 0.084, 0.108)
	roofgear.emission_energy_multiplier = 0.0
	_materials["roofgear"] = roofgear
	_emissive_base[roofgear] = 1.0

	_building_mat = ShaderMaterial.new()
	_building_mat.shader = HARBOR_BUILDING_SHADER
	_building_mat.set_shader_parameter("u_night_factor", 0.75)
	_building_mat.set_shader_parameter("u_rain_intensity", 0.4)
	_building_mat.set_shader_parameter("u_shore_y", SHORE_Y)
	_building_mat.set_shader_parameter("u_emission_strength", 2.6)
	_building_mat.set_shader_parameter("u_sun_dir", _sun_dir)
	_build_facade_textures()
	_materials["buildings"] = _building_mat

	_prop_mat = ShaderMaterial.new()
	_prop_mat.shader = HARBOR_PROP_SHADER
	_prop_mat.set_shader_parameter("u_night_factor", 0.75)
	_prop_mat.set_shader_parameter("u_rain_intensity", 0.4)
	_prop_mat.set_shader_parameter("u_sun_dir", _sun_dir)
	_materials["props"] = _prop_mat

	_wake_mat = ShaderMaterial.new()
	_wake_mat.shader = HARBOR_WAKE_SHADER
	_wake_mat.set_shader_parameter("u_night_factor", 0.75)
	_wake_mat.set_shader_parameter("u_rain_intensity", 0.4)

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
	# Mechanical penthouses and slim masts break up flat roofs. Only tall
	# towers get plant boxes so low roofs never read as blocks floating in
	# front of the brighter skyline behind them.
	var st := _get_st("roofgear")
	var ox := 0.0
	var oz := 0.0
	var gw := 0.0
	var gh := 0.0
	if h >= 85.0 and rng.randf() < 0.85:
		var fw := w * (0.40 if tiered else 1.0)
		var fd := d * (0.40 if tiered else 1.0)
		gw = maxf(2.2, fw * rng.randf_range(0.20, 0.30))
		var gd := maxf(2.2, fd * rng.randf_range(0.20, 0.30))
		gh = rng.randf_range(1.5, 2.7) + h * 0.006
		ox = rng.randf_range(-0.16, 0.16) * fw
		oz = rng.randf_range(-0.16, 0.16) * fd
		_push_box_color(st, Vector3(cx + ox - gw * 0.5, top_y, cz + oz - gd * 0.5), Vector3(cx + ox + gw * 0.5, top_y + gh, cz + oz + gd * 0.5), Color(1, 1, 1))
		if rng.randf() < 0.35:
			var vw := gw * rng.randf_range(0.32, 0.46)
			var vd := gd * rng.randf_range(0.32, 0.46)
			var vh := gh * rng.randf_range(0.40, 0.65)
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


func _add_observation_tower(occupied: Array[Rect2]) -> void:
	var st := _get_st("props")
	var cx := TOWER_POS_X
	var cz := TOWER_POS_Z
	occupied.append(Rect2(cx - 30.0, cz - 34.0, 60.0, 68.0))
	var steel := Color(0.60, 0.64, 0.71)
	var sphere_col := Color(0.52, 0.15, 0.34)
	var base_y := SHORE_Y
	# Podium / entrance hall with warm storefront lights.
	_prop_box(st, PROP_XF, Vector3(34.0, 16.0, 34.0), Vector3(cx, base_y + 8.0, cz), Color(0.56, 0.48, 0.38))
	_prop_box(st, PROP_XF, Vector3(37.0, 1.6, 37.0), Vector3(cx, base_y + 16.8, cz), Color(0.30, 0.28, 0.27))
	for k in range(12):
		var a := TAU * float(k) / 12.0
		var dir := Vector3(cos(a), 0.0, sin(a))
		_prop_box(st, PROP_XF, Vector3(3.6, 2.2, 0.5), Vector3(cx + dir.x * 17.3, base_y + 5.0, cz + dir.z * 17.3), Color(1.0, 0.74, 0.40), true, 3.4, 0.05 * float(k), Vector3(0.0, -a + PI * 0.5, 0.0))
	# Three slanted tripod legs + central core up to the lower pearl.
	var lower := Vector3(cx, base_y + 112.0, cz)
	for k in range(3):
		var a2 := TAU * float(k) / 3.0 + PI * 0.5
		var foot := Vector3(cx + cos(a2) * 14.5, base_y + 17.0, cz + sin(a2) * 14.5)
		var leg_top := lower + Vector3(cos(a2) * 4.0, -9.0, sin(a2) * 4.0)
		_prop_prism(st, PROP_XF, foot, leg_top, 2.5, 1.6, 8, steel, false)
		var inward := Vector3(cos(a2) * 1.8, 0.0, sin(a2) * 1.8)
		var tangent := Vector3(-sin(a2), 0.0, cos(a2)) * 1.0
		var strip_a := foot * 0.55 + leg_top * 0.45
		_prop_prism(st, PROP_XF, strip_a + inward + tangent, leg_top + inward + tangent, 0.40, 0.36, 5, Color(1.0, 0.28, 0.58), true, 4.0, 0.2 * float(k))
		_prop_prism(st, PROP_XF, strip_a + inward - tangent, leg_top + inward - tangent, 0.40, 0.36, 5, Color(0.25, 0.82, 1.0), true, 3.8, 0.2 * float(k) + 0.1)
	_prop_prism(st, PROP_XF, Vector3(cx, base_y + 17.0, cz), lower, 3.9, 3.2, 10, Color(0.46, 0.46, 0.50), false)
	# Lower pearl sphere with glowing latitude rings.
	_prop_sphere(st, PROP_XF, lower, 24.0, sphere_col, false, 1.0, 0.0, 22, 12, 0.92)
	_add_pearl_rings(st, lower, 24.0, 0.92, 5, 22)
	# Slender shaft between pearls with vertical LED strips.
	var upper := Vector3(cx, base_y + 262.0, cz)
	_prop_prism(st, PROP_XF, lower + Vector3(0.0, 18.0, 0.0), upper - Vector3(0.0, 12.0, 0.0), 3.0, 2.4, 10, steel, false)
	for k in range(4):
		var a3 := TAU * float(k) / 4.0
		var ox := cos(a3) * 3.15
		var oz := sin(a3) * 3.15
		_prop_prism(st, PROP_XF, lower + Vector3(ox, 18.0, oz), upper + Vector3(ox * 0.85, -12.0, oz * 0.85), 0.34, 0.30, 5, Color(0.26, 0.84, 1.0), true, 3.6, 0.13 * float(k))
	_prop_sphere(st, PROP_XF, upper, 15.5, sphere_col, false, 1.0, 0.0, 18, 10, 0.94)
	_add_pearl_rings(st, upper, 15.5, 0.94, 3, 18)
	# Upper mast, top pod and antenna spire.
	var pod := Vector3(cx, base_y + 352.0, cz)
	_prop_prism(st, PROP_XF, upper + Vector3(0.0, 12.0, 0.0), pod - Vector3(0.0, 5.0, 0.0), 2.1, 1.5, 8, steel, false)
	_prop_sphere(st, PROP_XF, pod, 6.8, Color(0.56, 0.16, 0.36), false, 1.0, 0.0, 14, 8, 0.95)
	_add_pearl_rings(st, pod, 6.8, 0.95, 2, 14)
	_prop_prism(st, PROP_XF, pod + Vector3(0.0, 5.5, 0.0), Vector3(cx, base_y + 430.0, cz), 0.75, 0.14, 6, Color(0.86, 0.90, 0.96), true, 2.2, 0.0)
	_prop_sphere(st, PROP_XF, Vector3(cx, base_y + 431.0, cz), 1.9, Color(1.0, 0.14, 0.10), true, 6.5, 0.3)
	_prop_sphere(st, PROP_XF, Vector3(cx, base_y + 330.0, cz), 1.0, Color(1.0, 0.20, 0.14), true, 5.5, 0.55)
	for k in range(16):
		var a4 := TAU * float(k) / 16.0
		_prop_sphere(st, PROP_XF, Vector3(cx + cos(a4) * 15.5, base_y + 18.6, cz + sin(a4) * 15.5), 0.55, Color(1.0, 0.72, 0.38), true, 5.0, 0.07 * float(k))


func _add_pearl_rings(st: SurfaceTool, center: Vector3, radius: float, squash: float, count: int, segs: int) -> void:
	for ri in range(count):
		var t := 0.0 if count == 1 else lerpf(-0.62, 0.62, float(ri) / float(count - 1))
		var dy := t * radius * squash
		var ring_r := sqrt(maxf(radius * radius - dy * dy, 0.01)) + 0.55
		var col := Color(1.0, 0.30, 0.62) if ri % 2 == 0 else Color(0.82, 0.90, 1.0)
		var energy := 4.2 if ri % 2 == 0 else 4.8
		for s in range(segs):
			var a0 := TAU * float(s) / float(segs)
			var a1 := TAU * float(s + 1) / float(segs)
			var p0 := center + Vector3(cos(a0) * ring_r, dy, sin(a0) * ring_r)
			var p1 := center + Vector3(cos(a1) * ring_r, dy, sin(a1) * ring_r)
			var chord := p1 - p0
			var yaw := atan2(-chord.z, chord.x)
			_prop_box(st, PROP_XF, Vector3(chord.length() * 1.06, 1.25, 0.85), (p0 + p1) * 0.5, col, true, energy, 0.09 * float(ri) + 0.03 * float(s % 4), Vector3(0.0, yaw, 0.0))


func _add_supertall_tower(st_b: SurfaceTool, rng: RandomNumberGenerator, occupied: Array[Rect2]) -> void:
	var cx := SUPERTALL_X
	var cz := SUPERTALL_Z
	var w := 42.0
	var d := 42.0
	var h := 452.0
	occupied.append(Rect2(cx - w * 0.5 - 8.0, cz - d * 0.5 - 8.0, w + 16.0, d + 16.0))
	var tint := Color(0.10, 0.24, 0.38)
	var seed := rng.randf()
	var top := _add_city_tower(st_b, cx, cz, w, d, h, tint, seed, true)
	_add_rooftop_gear(cx, cz, w, d, top, true, h, rng)
	var st := _get_st("props")
	var h1 := SHORE_Y + h * 0.56
	var h2 := SHORE_Y + h * 0.83
	var w3 := w * 0.42
	var hw3 := w3 * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_prop_box(st, PROP_XF, Vector3(0.55, h2 - h1 + 2.0, 0.55), Vector3(cx + sx * (hw3 + 0.2), (h1 + h2) * 0.5, cz + sz * (hw3 + 0.2)), Color(0.22, 0.84, 1.0), true, 3.8, 0.11 * (sx + 2.0 * sz + 3.0))
	_prop_box(st, PROP_XF, Vector3(w3 + 2.4, 1.9, w3 + 2.4), Vector3(cx, h2 + 1.0, cz), Color(0.86, 0.94, 1.0), true, 4.6, 0.0)
	_prop_box(st, PROP_XF, Vector3(w * 0.72 + 2.0, 1.4, d * 0.72 + 2.0), Vector3(cx, h1 + 1.0, cz), Color(1.0, 0.62, 0.28), true, 4.4, 0.2)
	var spire_top := top + 92.0
	_prop_prism(st, PROP_XF, Vector3(cx, top, cz), Vector3(cx, spire_top, cz), 2.2, 0.22, 8, Color(0.84, 0.92, 1.0), true, 2.6, 0.0)
	_prop_sphere(st, PROP_XF, Vector3(cx, spire_top + 2.0, cz), 1.9, Color(1.0, 0.14, 0.10), true, 6.5, 0.4)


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
	_add_observation_tower(occupied)
	_add_supertall_tower(st, rng, occupied)
	_add_city_band(st, rng, tints, avoid, occupied, 170, 262.0, 352.0, 24.0, 78.0, 14.0, 26.0, 12.0, 22.0, 0.05)
	_add_city_band(st, rng, tints, avoid, occupied, 190, 356.0, 525.0, 48.0, 140.0, 16.0, 30.0, 14.0, 26.0, 0.25)
	_add_city_band(st, rng, tints, avoid, occupied, 130, 530.0, 765.0, 80.0, 210.0, 20.0, 34.0, 18.0, 30.0, 0.50)
	_add_city_band(st, rng, tints, avoid, occupied, 70, 770.0, 1045.0, 130.0, 280.0, 22.0, 38.0, 20.0, 32.0, 0.70)
	_add_city_band(st, rng, tints, avoid, occupied, 170, 1050.0, 1335.0, 70.0, 190.0, 22.0, 36.0, 20.0, 32.0, 0.35)
	_add_corridor_infill(st, tints, occupied)


func _add_corridor_infill(st: SurfaceTool, tints: Array[Color], occupied: Array[Rect2]) -> void:
	# The bridge now lands at its waterfront anchorage, so the old inland
	# viaduct corridor is free again. Fill it with mid-rise towers using a
	# dedicated RNG so every block placed by the original bands stays put.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261218
	var plan: Array[Vector4] = [
		Vector4(208.0, -18.0, 84.0, 5.0),
		Vector4(238.0, 16.0, 112.0, 14.0),
		Vector4(272.0, 20.0, 96.0, 1.0),
		Vector4(304.0, -14.0, 132.0, 11.0),
		Vector4(336.0, 10.0, 118.0, 0.0),
		Vector4(372.0, -15.0, 148.0, 8.0),
		Vector4(410.0, 14.0, 126.0, 6.0),
		Vector4(452.0, -14.0, 156.0, 2.0),
		Vector4(498.0, 14.0, 140.0, 21.0),
		Vector4(548.0, -14.0, 162.0, 10.0),
		Vector4(600.0, 14.0, 148.0, 12.0),
		Vector4(656.0, -14.0, 138.0, 22.0),
	]
	for i in range(plan.size()):
		var e: Vector4 = plan[i]
		var lz := e.x
		var off := e.y
		var cx := 130.0 + 0.1652 * lz + off * 0.9928
		var cz := -8.0 + 1.3701 * lz - off * 0.1197
		var w := 24.0 + float(i % 3) * 3.0
		var d := 20.0 + float(i % 2) * 4.0
		var half_diag := sqrt(w * w + d * d) * 0.5
		var r := sqrt(cx * cx + cz * cz)
		if r - half_diag < SHORE_RADIUS + 12.0 or r + half_diag > CITY_GROUND_RADIUS - 8.0:
			continue
		var fp := Rect2(cx - w * 0.5 - 2.5, cz - d * 0.5 - 2.5, w + 5.0, d + 5.0)
		var hit := false
		for other: Rect2 in occupied:
			if fp.intersects(other):
				hit = true
				break
		if hit:
			continue
		occupied.append(fp)
		var tint: Color = tints[int(e.w)]
		var seed := rng.randf()
		for _k in range(4):
			if fposmod(seed * 19.37, 1.0) < 0.42:
				seed = rng.randf()
		if r < 400.0:
			var pw := w + rng.randf_range(5.0, 9.0)
			var pd := d + rng.randf_range(5.0, 9.0)
			var ph := rng.randf_range(6.5, 10.5)
			var pcol := Color(tint.r * 0.80, tint.g * 0.78, tint.b * 0.74, fposmod(seed + 0.37, 1.0))
			_push_box_color(st, Vector3(cx - pw * 0.5, SHORE_Y, cz - pd * 0.5), Vector3(cx + pw * 0.5, SHORE_Y + ph, cz + pd * 0.5), pcol)
		var h := e.z
		var tiered := h > 70.0
		var top := _add_city_tower(st, cx, cz, w, d, h, tint, seed, tiered)
		_add_rooftop_gear(cx, cz, w, d, top, tiered, h, rng)
		if top > 185.0:
			_st_sphere("lights_red", Vector3(cx, top + 1.6, cz), 1.15)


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
	var anchor := BRIDGE_ANCHOR_Z if z < 0.0 else BRIDGE_CITY_ANCHOR_Z
	var side_t := clampf((az - BRIDGE_HALF_SPAN) / (anchor - BRIDGE_HALF_SPAN), 0.0, 1.0)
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

	# Structural spans: flat main deck from the far-headland ramp to the city
	# anchorage, plus eased ramp chunks down to the -500 m headland on the
	# far (negative) side. The positive side stops at the waterfront anchor so
	# the deck never threads through the skyline.
	var spans: Array[Vector2] = []
	var ramp_chunks := 16
	for i in range(ramp_chunks):
		spans.append(Vector2(
			lerpf(-BRIDGE_HALF_LEN, -BRIDGE_RAMP_START, float(i) / float(ramp_chunks)),
			lerpf(-BRIDGE_HALF_LEN, -BRIDGE_RAMP_START, float(i + 1) / float(ramp_chunks))))
	spans.append(Vector2(-BRIDGE_RAMP_START, BRIDGE_CITY_ANCHOR_Z))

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

	# Concrete anchorage caissons: far end of the big side span (-335 m) and
	# the waterfront anchorage that terminates the bridge on the city side.
	for az: float in [-BRIDGE_ANCHOR_Z, BRIDGE_CITY_ANCHOR_Z]:
		_b_box("concrete", Vector3(22.0, 20.4, 20.0), Vector3(0.0, 7.6, az))
		_b_box("concrete", Vector3(24.0, 1.2, 22.0), Vector3(0.0, 17.6, az))

	# Far-headland approach-ramp piers and abutment (negative side only).
	for pz_abs: float in [365.0, 410.0, 455.0]:
		var pz := -pz_abs
		var top_y := _deck_y(pz) - 1.7
		var bottom_y := WATER_Y - 1.5
		var ph := top_y - bottom_y
		_b_box("concrete", Vector3(11.5, ph, 3.6), Vector3(0.0, (top_y + bottom_y) * 0.5, pz))
	_b_box("concrete", Vector3(18.0, 4.2, 16.0), Vector3(0.0, 1.4, -498.0))
	for ex: float in [-4.4, 4.4]:
		_b_sphere("lights_red", Vector3(ex, BRIDGE_END_Y + 3.4, -494.0), 0.55)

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
		if pz2 > BRIDGE_CITY_ANCHOR_Z - 12.0:
			continue
		for sx2: float in [-6.7, 6.7]:
			_b_box("steel_red", Vector3(0.26, 1.7, 0.26), Vector3(sx2, _deck_y(pz2) + 1.65, pz2))
	for dz_i in range(-55, 56):
		var dz := float(dz_i) * 9.0
		if absf(dz) > BRIDGE_HALF_LEN - 4.0 or dz > BRIDGE_CITY_ANCHOR_Z - 4.0:
			continue
		_b_seg("stripe", 0.0, 0.24, 0.035, dz - 2.0, dz + 2.0, 0.66)

	# Double rows of warm road lamps running the whole bridge length.
	for lz_i in range(-30, 31):
		var lz := float(lz_i) * 16.0
		if absf(lz) > BRIDGE_HALF_LEN - 6.0 or lz > BRIDGE_CITY_ANCHOR_Z - 6.0:
			continue
		var ly := _deck_y(lz)
		for lx: float in [-5.6, 5.6]:
			_b_box("steel_dark", Vector3(0.16, 3.1, 0.16), Vector3(lx, ly + 2.2, lz))
			_b_box("steel_dark", Vector3(0.95, 0.14, 0.14), Vector3(lx - signf(lx) * 0.42, ly + 3.78, lz))
			_b_sphere("lights_warm", Vector3(lx - signf(lx) * 0.85, ly + 3.62, lz), 0.45)

	# Main suspension cables, glowing bulbs and vertical suspenders, both sides.
	var city_anchor_z := BRIDGE_CITY_ANCHOR_Z
	for sx3: float in [-6.5, 6.5]:
		var prev_pt := Vector3(sx3, _cable_height(-anchor_z), -anchor_z)
		var seg_n := 120
		for si in range(1, seg_n + 1):
			var z0 := lerpf(-anchor_z, city_anchor_z, float(si) / float(seg_n))
			var cur_pt := Vector3(sx3, _cable_height(z0), z0)
			_b_cyl("steel_dark", prev_pt, cur_pt, 0.44)
			prev_pt = cur_pt
		for bi in range(-40, 41):
			var bz := float(bi) * 8.2
			if absf(bz) > anchor_z - 4.0 or bz > city_anchor_z - 4.0:
				continue
			var by := _cable_height(bz)
			_b_sphere("lights_cool", Vector3(sx3, by + 0.72, bz), 0.42)
		for hi in range(-40, 41):
			var hz := float(hi) * 8.2
			if absf(hz) > anchor_z - 6.0 or hz > city_anchor_z - 6.0:
				continue
			var hy := _cable_height(hz)
			var dzy := _deck_y(hz)
			if hy > dzy + 2.4:
				_b_cyl("steel_dark", Vector3(sx3, dzy + 0.7, hz), Vector3(sx3, hy, hz), 0.16)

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
		mi.layers = 1 | REFLECTION_LAYER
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


# --- Colored / self-lit prop geometry (rendered by harbor_prop.gdshader) ---

func _prop_vert(st: SurfaceTool, p: Vector3, n: Vector3, col: Color, emissive: bool, energy: float, phase: float, mode: float = MODE_NEON) -> void:
	st.set_normal(n)
	st.set_color(Color(col.r, col.g, col.b, mode if emissive else 0.0))
	st.set_uv(Vector2(energy if emissive else 0.0, phase))
	st.add_vertex(p)


func _prop_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, emissive: bool = false, energy: float = 1.0, phase: float = 0.0, mode: float = MODE_NEON) -> void:
	_prop_vert(st, a, n, col, emissive, energy, phase, mode)
	_prop_vert(st, b, n, col, emissive, energy, phase, mode)
	_prop_vert(st, c, n, col, emissive, energy, phase, mode)
	_prop_vert(st, a, n, col, emissive, energy, phase, mode)
	_prop_vert(st, c, n, col, emissive, energy, phase, mode)
	_prop_vert(st, d, n, col, emissive, energy, phase, mode)


func _prop_box(st: SurfaceTool, xf: Transform3D, size: Vector3, pos: Vector3, col: Color, emissive: bool = false, energy: float = 1.0, phase: float = 0.0, euler: Vector3 = Vector3.ZERO, mode: float = MODE_NEON) -> void:
	var t := xf * Transform3D(Basis.from_euler(euler).scaled(size), pos)
	var corners: Array[Vector3] = [
		Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3(-0.5, 0.5, -0.5),
		Vector3(-0.5, -0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5),
	]
	var wc: Array[Vector3] = []
	for c: Vector3 in corners:
		wc.append(t * c)
	var nb := t.basis.orthonormalized()
	var face_idx: Array[Vector4] = [
		Vector4(0, 1, 2, 3), Vector4(5, 4, 7, 6), Vector4(4, 0, 3, 7),
		Vector4(1, 5, 6, 2), Vector4(3, 2, 6, 7), Vector4(4, 5, 1, 0),
	]
	var face_n: Array[Vector3] = [
		Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0),
		Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0),
	]
	for fi in range(6):
		var idx: Vector4 = face_idx[fi]
		var n := (nb * face_n[fi]).normalized()
		_prop_quad(st, wc[int(idx.x)], wc[int(idx.y)], wc[int(idx.z)], wc[int(idx.w)], n, col, emissive, energy, phase, mode)


func _prop_prism(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, r0: float, r1: float, sides: int, col: Color, emissive: bool = false, energy: float = 1.0, phase: float = 0.0, mode: float = MODE_NEON) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.0001:
		return
	var axis := delta / length
	var ref := Vector3.UP if absf(axis.y) < 0.92 else Vector3.RIGHT
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	var nb := xf.basis.orthonormalized()
	var pa: Array[Vector3] = []
	var pb: Array[Vector3] = []
	var nrm: Array[Vector3] = []
	for i in range(sides + 1):
		var ang := TAU * float(i) / float(sides)
		var d := u * cos(ang) + v * sin(ang)
		pa.append(xf * (a + d * r0))
		pb.append(xf * (b + d * r1))
		nrm.append((nb * d).normalized())
	for i in range(sides):
		var n := ((nrm[i] + nrm[i + 1]) * 0.5).normalized()
		_prop_quad(st, pa[i], pa[i + 1], pb[i + 1], pb[i], n, col, emissive, energy, phase, mode)
	if r0 > 0.02:
		var ca := xf * a
		var n0 := (nb * (-axis)).normalized()
		for i in range(sides):
			_prop_vert(st, ca, n0, col, emissive, energy, phase, mode)
			_prop_vert(st, pa[i + 1], n0, col, emissive, energy, phase, mode)
			_prop_vert(st, pa[i], n0, col, emissive, energy, phase, mode)
	if r1 > 0.02:
		var cb := xf * b
		var n1 := (nb * axis).normalized()
		for i in range(sides):
			_prop_vert(st, cb, n1, col, emissive, energy, phase, mode)
			_prop_vert(st, pb[i], n1, col, emissive, energy, phase, mode)
			_prop_vert(st, pb[i + 1], n1, col, emissive, energy, phase, mode)


func _prop_sphere(st: SurfaceTool, xf: Transform3D, center: Vector3, radius: float, col: Color, emissive: bool = false, energy: float = 1.0, phase: float = 0.0, segs: int = 10, rings: int = 6, squash: float = 1.0, mode: float = MODE_NEON) -> void:
	var nb := xf.basis.orthonormalized()
	for r in range(rings):
		var lat0 := -PI * 0.5 + PI * float(r) / float(rings)
		var lat1 := -PI * 0.5 + PI * float(r + 1) / float(rings)
		for s in range(segs):
			var lon0 := TAU * float(s) / float(segs)
			var lon1 := TAU * float(s + 1) / float(segs)
			var n00 := Vector3(cos(lat0) * cos(lon0), sin(lat0), cos(lat0) * sin(lon0))
			var n01 := Vector3(cos(lat0) * cos(lon1), sin(lat0), cos(lat0) * sin(lon1))
			var n10 := Vector3(cos(lat1) * cos(lon0), sin(lat1), cos(lat1) * sin(lon0))
			var n11 := Vector3(cos(lat1) * cos(lon1), sin(lat1), cos(lat1) * sin(lon1))
			var p00 := center + Vector3(n00.x * radius, n00.y * radius * squash, n00.z * radius)
			var p01 := center + Vector3(n01.x * radius, n01.y * radius * squash, n01.z * radius)
			var p10 := center + Vector3(n10.x * radius, n10.y * radius * squash, n10.z * radius)
			var p11 := center + Vector3(n11.x * radius, n11.y * radius * squash, n11.z * radius)
			_prop_vert(st, xf * p00, (nb * n00).normalized(), col, emissive, energy, phase, mode)
			_prop_vert(st, xf * p01, (nb * n01).normalized(), col, emissive, energy, phase, mode)
			_prop_vert(st, xf * p11, (nb * n11).normalized(), col, emissive, energy, phase, mode)
			_prop_vert(st, xf * p00, (nb * n00).normalized(), col, emissive, energy, phase, mode)
			_prop_vert(st, xf * p11, (nb * n11).normalized(), col, emissive, energy, phase, mode)
			_prop_vert(st, xf * p10, (nb * n10).normalized(), col, emissive, energy, phase, mode)


func _prop_tri(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, col: Color, emissive: bool = false, energy: float = 1.0, phase: float = 0.0, mode: float = MODE_NEON) -> void:
	var wa := xf * a
	var wb := xf * b
	var wc := xf * c
	var n := (xf.basis * (wb - wa).cross(wc - wa)).normalized()
	_prop_vert(st, wa, n, col, emissive, energy, phase, mode)
	_prop_vert(st, wb, n, col, emissive, energy, phase, mode)
	_prop_vert(st, wc, n, col, emissive, energy, phase, mode)


func _begin_prop_mesh() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _build_ferris_wheel() -> void:
	var st := _get_st("props")
	var px := FERRIS_POS.x
	var pz := FERRIS_POS.z
	var to_center := Vector3(-px, 0.0, -pz).normalized()
	var yaw := atan2(to_center.x, to_center.z)
	_ferris_basis = Basis(Vector3.UP, yaw)
	var origin := Vector3(px, 0.0, pz)
	var at := Transform3D(_ferris_basis, origin)
	var plat_y := WATER_Y + 1.7
	var deck_y := plat_y + 0.45
	_ferris_hub = Vector3(px, deck_y + FERRIS_HUB_H, pz)
	var steel_white := Color(0.84, 0.86, 0.89)
	var steel_light := Color(0.92, 0.93, 0.95)
	var steel_dark := Color(0.16, 0.18, 0.22)
	var concrete := Color(0.40, 0.42, 0.46)
	var gold := Color(1.0, 0.66, 0.24)
	var magenta := Color(1.0, 0.07, 0.48)
	var violet := Color(0.50, 0.14, 0.96)
	var cyan := Color(0.12, 0.76, 1.0)
	# Pier platform, under-deck gold wash, piles and waterfront rail.
	_prop_box(st, at, Vector3(58.0, 0.9, 15.0), Vector3(0.0, plat_y, 0.0), concrete, false)
	_prop_box(st, at, Vector3(58.6, 0.24, 15.6), Vector3(0.0, deck_y - 0.02, 0.0), Color(0.52, 0.54, 0.58), false)
	for ez: float in [-7.75, 7.75]:
		_prop_box(st, at, Vector3(58.2, 0.16, 0.24), Vector3(0.0, deck_y - 0.40, ez), gold, true, 3.2, 0.0 if ez > 0.0 else 0.2, Vector3.ZERO, MODE_NEON)
	for ix: float in [-27.0, -19.0, -11.0, -3.0, 3.0, 11.0, 19.0, 27.0]:
		for iz: float in [-6.6, 6.6]:
			var pp: Vector3 = origin + _ferris_basis * Vector3(ix, 0.0, iz)
			_prop_prism(st, PROP_XF, Vector3(pp.x, WATER_Y - 1.0, pp.z), Vector3(pp.x, plat_y - 0.3, pp.z), 0.48, 0.42, 6, Color(0.18, 0.16, 0.16), false)
	for fz: float in [-7.45, 7.45]:
		_prop_box(st, at, Vector3(58.0, 0.12, 0.12), Vector3(0.0, deck_y + 1.15, fz), steel_light, false)
		for rx_i in range(29):
			var fx := lerpf(-28.0, 28.0, float(rx_i) / 28.0)
			_prop_box(st, at, Vector3(0.16, 1.15, 0.16), Vector3(fx, deck_y + 0.62, fz), steel_white, false)
		for k in range(24):
			var bx := lerpf(-27.0, 27.0, float(k) / 23.0)
			var bcol: Color = [gold, Color(1.0, 0.30, 0.62), cyan][k % 3]
			_prop_sphere(st, at, Vector3(bx, deck_y + 1.42, fz), 0.18, bcol, true, 3.8, 0.09 * float(k), 6, 4)
	# Glass boarding hall under the hub with lit window bands.
	_prop_box(st, at, Vector3(19.0, 4.2, 3.6), Vector3(0.0, deck_y + 2.1, 0.0), Color(0.66, 0.70, 0.76), false)
	_prop_box(st, at, Vector3(21.6, 0.42, 5.4), Vector3(0.0, deck_y + 4.42, 0.0), steel_light, false)
	_prop_box(st, at, Vector3(21.9, 0.16, 5.65), Vector3(0.0, deck_y + 4.22, 0.0), magenta, true, 3.2, 0.15, Vector3.ZERO, MODE_NEON)
	for side_z: float in [-1.84, 1.84]:
		for k in range(8):
			var wx := lerpf(-7.7, 7.7, float(k) / 7.0)
			_prop_box(st, at, Vector3(1.55, 1.75, 0.10), Vector3(wx, deck_y + 2.5, side_z), Color(1.0, 0.86, 0.62), true, 2.4, 0.1 * float(k), Vector3.ZERO, MODE_WINDOW)
	for side_x2: float in [-9.54, 9.54]:
		for k in range(3):
			var wz := lerpf(-1.0, 1.0, float(k) / 2.0)
			_prop_box(st, at, Vector3(0.10, 1.75, 0.90), Vector3(side_x2, deck_y + 2.5, wz), Color(1.0, 0.82, 0.56), true, 2.3, 0.1 * float(k), Vector3.ZERO, MODE_WINDOW)
	_prop_box(st, at, Vector3(6.2, 0.7, 0.3), Vector3(0.0, deck_y + 4.95, 0.0), Color(1.0, 0.30, 0.60), true, 4.2, 0.1, Vector3.ZERO, MODE_NEON)
	# Four white steel A-frame legs (front + back frames) with LED edge tubes.
	var hub_local := Vector3(0.0, deck_y + FERRIS_HUB_H, 0.0)
	var leg_foot_x := 13.4
	for frame_z: float in [-2.5, 2.5]:
		for sx: float in [-1.0, 1.0]:
			var foot := Vector3(sx * leg_foot_x, deck_y + 0.35, frame_z)
			var top := hub_local + Vector3(0.0, 0.0, frame_z * 0.82)
			_prop_box(st, at, Vector3(4.0, 0.8, 4.4), Vector3(foot.x, deck_y + 0.35, frame_z), concrete, false)
			_prop_prism(st, at, foot, top, 1.32, 0.88, 10, steel_light, false)
			var strip_a := foot + Vector3(0.0, 0.0, signf(frame_z) * 1.20)
			var strip_b := top + Vector3(0.0, 0.0, signf(frame_z) * 0.86)
			_prop_prism(st, at, strip_a, strip_b, 0.22, 0.16, 5, Color(0.88, 0.95, 1.0), true, 2.4, 0.12 * (sx + 2.0 + frame_z), MODE_NEON)
			var inner_a := foot + Vector3(-sx * 0.95, 0.0, 0.0)
			var inner_b := top + Vector3(-sx * 0.62, 0.0, 0.0)
			_prop_prism(st, at, inner_a, inner_b, 0.15, 0.12, 5, magenta if sx > 0.0 else cyan, true, 2.0, 0.2 * (sx + 2.0) + 0.1 * frame_z, MODE_NEON)
		# Lattice X-bracing and cross ties between the legs of each frame.
		for band_i in range(3):
			var t_a := 0.10 + 0.27 * float(band_i)
			var t_b := t_a + 0.26
			var xa := lerpf(leg_foot_x, 0.0, t_a)
			var xb := lerpf(leg_foot_x, 0.0, t_b)
			var ya := lerpf(deck_y + 0.35, hub_local.y, t_a)
			var yb := lerpf(deck_y + 0.35, hub_local.y, t_b)
			_prop_prism(st, at, Vector3(-xa, ya, frame_z), Vector3(xb, yb, frame_z), 0.17, 0.17, 4, steel_white, false)
			_prop_prism(st, at, Vector3(xa, ya, frame_z), Vector3(-xb, yb, frame_z), 0.17, 0.17, 4, steel_white, false)
		for tie_t: float in [0.38, 0.70]:
			var txl := lerpf(leg_foot_x, 0.0, tie_t)
			var tyl := lerpf(deck_y + 0.35, hub_local.y, tie_t)
			_prop_prism(st, at, Vector3(-txl, tyl, frame_z), Vector3(txl, tyl, frame_z), 0.32, 0.32, 6, steel_white, false)
			_prop_box(st, at, Vector3(txl * 2.0, 0.14, 0.14), Vector3(0.0, tyl + 0.40, frame_z), gold, true, 2.2, 0.3, Vector3.ZERO, MODE_NEON)
	for sx2: float in [-1.0, 1.0]:
		for tie_t: float in [0.35, 0.68, 0.94]:
			var lx := sx2 * lerpf(leg_foot_x, 0.0, tie_t)
			var ly := lerpf(deck_y + 0.35, hub_local.y, tie_t)
			_prop_prism(st, at, Vector3(lx, ly, -2.5), Vector3(lx, ly, 2.5), 0.28, 0.28, 6, steel_white, false)
	# Swooping ribbon canopies flanking the wheel: pale steel by day, golden-lit by night.
	for side_sign: float in [-1.0, 1.0]:
		for ri in range(3):
			var rz := lerpf(-4.6, 4.6, float(ri) / 2.0)
			var x_start := side_sign * 12.8
			var x_end := side_sign * 28.0
			var wphase := 0.9 * float(ri) + (0.6 if side_sign > 0.0 else 0.0)
			var segs := 9
			var prev_p := Vector3.ZERO
			for s_i in range(segs + 1):
				var tt := float(s_i) / float(segs)
				var xx := lerpf(x_start, x_end, tt)
				var yy := deck_y + 6.2 + 1.35 * sin(xx * 0.42 + wphase) - 1.4 * tt
				var p := Vector3(xx, yy, rz)
				if s_i > 0:
					var mid := (prev_p + p) * 0.5
					var d := p - prev_p
					var ang := atan2(d.y, d.x)
					var seg_len := d.length()
					_prop_box(st, at, Vector3(seg_len * 1.05, 0.26, 2.6), mid, Color(0.76, 0.78, 0.82), false, 1.0, 0.0, Vector3(0.0, 0.0, ang))
					_prop_box(st, at, Vector3(seg_len * 1.02, 0.12, 2.15), mid + Vector3(0.0, -0.18, 0.0), gold, true, 3.3, 0.06 * float(s_i) + 0.1 * float(ri), Vector3(0.0, 0.0, ang), MODE_NEON)
					if s_i == 1 or s_i == 5 or s_i == 9:
						_prop_prism(st, at, Vector3(xx, deck_y, rz), Vector3(xx, yy - 0.22, rz), 0.18, 0.13, 5, steel_dark, false)
				prev_p = p
	# Ticket pavilion beside the canopy.
	_prop_box(st, at, Vector3(6.4, 3.8, 3.6), Vector3(21.0, deck_y + 1.9, 4.6), Color(0.34, 0.36, 0.42), false)
	_prop_box(st, at, Vector3(7.6, 0.42, 4.8), Vector3(21.0, deck_y + 4.02, 4.6), steel_light, false)
	_prop_box(st, at, Vector3(5.6, 1.45, 0.16), Vector3(21.0, deck_y + 2.1, 2.76), Color(1.0, 0.74, 0.42), true, 2.5, 0.0, Vector3.ZERO, MODE_WINDOW)
	_prop_box(st, at, Vector3(7.7, 0.14, 0.16), Vector3(21.0, deck_y + 3.84, 2.4), magenta, true, 3.4, 0.2, Vector3.ZERO, MODE_NEON)
	# Rotating wheel mesh (local XY plane, hub at origin).
	var wst := _begin_prop_mesh()
	var r := FERRIS_RADIUS
	# Double structural rims linked by diagonal truss lacing for real steel depth.
	var rim_segs := 72
	var rim_z := 1.5
	for ring_z: float in [-rim_z, rim_z]:
		for i in range(rim_segs):
			var a0 := TAU * float(i) / float(rim_segs)
			var a1 := TAU * float(i + 1) / float(rim_segs)
			var p0 := Vector3(cos(a0) * r, sin(a0) * r, ring_z)
			var p1 := Vector3(cos(a1) * r, sin(a1) * r, ring_z)
			var dir := p1 - p0
			_prop_box(wst, PROP_XF, Vector3(dir.length() * 1.06, 0.74, 0.66), (p0 + p1) * 0.5, steel_white, false, 1.0, 0.0, Vector3(0.0, 0.0, atan2(dir.y, dir.x)))
	for i in range(rim_segs):
		var a0 := TAU * float(i) / float(rim_segs)
		var a1 := TAU * float(i + 1) / float(rim_segs)
		var q0 := Vector3(cos(a0) * (r - 0.15), sin(a0) * (r - 0.15), -rim_z)
		var q1 := Vector3(cos(a1) * (r - 0.15), sin(a1) * (r - 0.15), rim_z)
		_prop_prism(wst, PROP_XF, q0, q1, 0.14, 0.14, 4, steel_light, false)
	for i in range(FERRIS_PODS):
		var ar := TAU * float(i) / float(FERRIS_PODS)
		_prop_box(wst, PROP_XF, Vector3(0.44, 0.44, 2.9), Vector3(cos(ar) * r, sin(ar) * r, 0.0), steel_white, false)
	# Neon outer ring: magenta-to-violet gradient with a cyan shimmer, front and back.
	for ring_side: float in [-1.0, 1.0]:
		var nz := ring_side * 2.10
		for i in range(rim_segs):
			var a0 := TAU * float(i) / float(rim_segs)
			var a1 := TAU * float(i + 1) / float(rim_segs)
			var am := (a0 + a1) * 0.5
			var nn := Vector3(cos(am), sin(am), 0.0)
			var seg_len := (a1 - a0) * r
			var grad := 0.5 + 0.5 * sin(am * 2.0 + ring_side * 0.8)
			var rcol := magenta.lerp(violet, grad)
			rcol = rcol.lerp(cyan, 0.32 * maxf(0.0, sin(am * 4.0 + 0.4)) * (0.55 + 0.45 * ring_side))
			_prop_box(wst, PROP_XF, Vector3(seg_len * 1.08, 0.42, 0.42), nn * (r + 0.05) + Vector3(0.0, 0.0, nz), rcol, true, 2.15, 0.035 * float(i) + 0.2 * ring_side, Vector3(0.0, 0.0, am + PI * 0.5), MODE_NEON)
	# Dotted marquee bulbs riding on the outer edge.
	var bulb_n := 104
	for b_i in range(bulb_n):
		var ba := TAU * float(b_i) / float(bulb_n)
		var bp := Vector3(cos(ba) * (r + 0.62), sin(ba) * (r + 0.62), 0.0)
		var bcol: Color = [Color(1.0, 0.90, 0.82), magenta, Color(1.0, 0.90, 0.82), cyan][b_i % 4]
		for bz: float in [-2.28, 2.28]:
			_prop_sphere(wst, PROP_XF, bp + Vector3(0.0, 0.0, bz), 0.30 if b_i % 4 == 0 else 0.20, bcol, true, 3.4, 0.05 * float(b_i), 6, 4)
	# Concentric inner rings.
	for ir: float in [8.0, 16.5, 26.0]:
		var ring_segs := 32
		for i in range(ring_segs):
			var a0 := TAU * float(i) / float(ring_segs)
			var a1 := TAU * float(i + 1) / float(ring_segs)
			var p0 := Vector3(cos(a0) * ir, sin(a0) * ir, 0.0)
			var p1 := Vector3(cos(a1) * ir, sin(a1) * ir, 0.0)
			var dir := p1 - p0
			var tube := 0.20 if ir > 12.0 else 0.16
			_prop_box(wst, PROP_XF, Vector3(dir.length() * 1.05, tube * 2.0, tube * 2.0), (p0 + p1) * 0.5, steel_white, false, 1.0, 0.0, Vector3(0.0, 0.0, atan2(dir.y, dir.x)))
	# Main radial trusses, slim secondary stays and dense laced cables.
	for i in range(FERRIS_PODS):
		var a5 := TAU * float(i) / float(FERRIS_PODS)
		var d5 := Vector3(cos(a5), sin(a5), 0.0)
		_prop_prism(wst, PROP_XF, d5 * 4.4, d5 * (r - 0.4), 0.32, 0.24, 6, steel_white, false)
		var a6 := a5 + PI / float(FERRIS_PODS)
		var d6 := Vector3(cos(a6), sin(a6), 0.0)
		_prop_prism(wst, PROP_XF, d6 * 4.4, d6 * (r - 0.5), 0.20, 0.15, 5, steel_light, false)
	var spoke_n := 48
	for side_i in range(2):
		var sz := 1.30 if side_i == 0 else -1.30
		var lean := 0.34 if side_i == 0 else -0.34
		for i in range(spoke_n):
			var si_a := TAU * float(i) / float(spoke_n)
			var ri_a := si_a + lean
			var hub_pt := Vector3(cos(si_a) * 4.5, sin(si_a) * 4.5, sz)
			var rim_pt := Vector3(cos(ri_a) * (r - 1.4), sin(ri_a) * (r - 1.4), sz * 1.10)
			_prop_prism(wst, PROP_XF, hub_pt, rim_pt, 0.09, 0.075, 4, Color(0.90, 0.95, 1.0), true, 1.15, 0.04 * float(i) + 0.05 * float(side_i), MODE_NEON)
	# Hub drum and glowing decorative rings.
	_prop_prism(wst, PROP_XF, Vector3(0.0, 0.0, -3.0), Vector3(0.0, 0.0, 3.0), 4.5, 4.5, 20, steel_light, false)
	_prop_prism(wst, PROP_XF, Vector3(0.0, 0.0, 2.95), Vector3(0.0, 0.0, 3.35), 5.4, 5.4, 24, magenta, true, 2.2, 0.0, MODE_NEON)
	_prop_prism(wst, PROP_XF, Vector3(0.0, 0.0, -3.35), Vector3(0.0, 0.0, -2.95), 5.4, 5.4, 24, cyan, true, 2.0, 0.5, MODE_NEON)
	_prop_prism(wst, PROP_XF, Vector3(0.0, 0.0, 3.36), Vector3(0.0, 0.0, 3.62), 2.6, 2.6, 16, Color(0.95, 0.97, 1.0), true, 2.2, 0.1, MODE_NEON)
	_prop_prism(wst, PROP_XF, Vector3(0.0, 0.0, -3.62), Vector3(0.0, 0.0, -3.36), 2.6, 2.6, 16, Color(0.95, 0.97, 1.0), true, 2.0, 0.3, MODE_NEON)
	for hk in range(12):
		var ha := TAU * float(hk) / 12.0
		_prop_sphere(wst, PROP_XF, Vector3(cos(ha) * 5.4, sin(ha) * 5.4, 3.40), 0.36, Color(1.0, 0.90, 0.72), true, 3.0, 0.1 * float(hk), 6, 4)
	var wheel_ext := r + 12.0
	_ferris_wheel = MeshInstance3D.new()
	_ferris_wheel.name = "FerrisWheel"
	_ferris_wheel.mesh = wst.commit() as ArrayMesh
	_ferris_wheel.material_override = _prop_mat
	_ferris_wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ferris_wheel.layers = 1 | REFLECTION_LAYER
	_ferris_wheel.custom_aabb = AABB(Vector3(-wheel_ext, -wheel_ext, -8.0), Vector3(wheel_ext * 2.0, wheel_ext * 2.0, 16.0))
	add_child(_ferris_wheel)
	# Upright bubble gondolas orbited by a MultiMesh.
	var pst := _begin_prop_mesh()
	var pod_white := Color(0.88, 0.90, 0.92)
	var pod_glass := Color(1.0, 0.78, 0.48)
	var pod_warm := Color(1.0, 0.80, 0.52)
	_prop_sphere(pst, PROP_XF, Vector3(0.0, 0.0, 0.0), 0.36, steel_dark, false, 1.0, 0.0, 8, 5)
	_prop_box(pst, PROP_XF, Vector3(0.32, 1.15, 0.32), Vector3(0.0, -0.58, 0.0), steel_dark, false)
	_prop_prism(pst, PROP_XF, Vector3(0.0, -1.08, 0.0), Vector3(0.0, -1.46, 0.0), 1.42, 1.60, 12, pod_white, false)
	_prop_sphere(pst, PROP_XF, Vector3(0.0, -2.02, 0.0), 1.72, pod_glass, true, 0.62, 0.0, 14, 8, 1.05, MODE_WINDOW)
	var band_segs := 14
	for i in range(band_segs):
		var band_a := TAU * float(i) / float(band_segs)
		var band_p := Vector3(cos(band_a) * 1.74, -2.02, sin(band_a) * 1.74)
		_prop_box(pst, PROP_XF, Vector3(0.13, 0.18, 0.92), band_p, pod_white, false, 1.0, 0.0, Vector3(0.0, -band_a, 0.0))
		if i % 2 == 0:
			_prop_sphere(pst, PROP_XF, band_p * 1.04, 0.18, pod_warm, true, 2.2, 0.13 * float(i), 6, 4)
	_prop_prism(pst, PROP_XF, Vector3(0.0, -3.55, 0.0), Vector3(0.0, -3.86, 0.0), 0.95, 0.62, 10, pod_white, false)
	_prop_sphere(pst, PROP_XF, Vector3(0.0, -3.96, 0.0), 0.32, gold, true, 2.6, 0.2, 6, 4)
	_ferris_pod_mm = MultiMesh.new()
	_ferris_pod_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ferris_pod_mm.mesh = pst.commit() as ArrayMesh
	_ferris_pod_mm.instance_count = FERRIS_PODS
	_ferris_pods_node = MultiMeshInstance3D.new()
	_ferris_pods_node.name = "FerrisGondolas"
	_ferris_pods_node.multimesh = _ferris_pod_mm
	_ferris_pods_node.material_override = _prop_mat
	_ferris_pods_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ferris_pods_node.layers = 1 | REFLECTION_LAYER
	var pod_ext := FERRIS_RADIUS + 20.0
	_ferris_pods_node.custom_aabb = AABB(Vector3(px - pod_ext, WATER_Y, pz - pod_ext), Vector3(pod_ext * 2.0, FERRIS_HUB_H + FERRIS_RADIUS + 30.0, pod_ext * 2.0))
	add_child(_ferris_pods_node)
	_update_ferris(0.0)


func _update_ferris(delta: float) -> void:
	if _ferris_wheel == null or _ferris_pod_mm == null:
		return
	_ferris_angle = fposmod(_ferris_angle + delta * 0.12, TAU)
	_ferris_wheel.transform = Transform3D(_ferris_basis * Basis(Vector3(0.0, 0.0, 1.0), _ferris_angle), _ferris_hub)
	for i in range(FERRIS_PODS):
		var a := TAU * float(i) / float(FERRIS_PODS) + _ferris_angle
		var local := Vector3(cos(a) * (FERRIS_RADIUS - 0.15), sin(a) * (FERRIS_RADIUS - 0.15), 0.0)
		var pos := _ferris_hub + _ferris_basis * local
		var sway := sin(_ferris_angle * 2.0 + float(i)) * 0.04
		var basis := _ferris_basis * Basis(Vector3(0.0, 0.0, 1.0), sway)
		_ferris_pod_mm.set_instance_transform(i, Transform3D(basis, pos))


func _build_marina() -> void:
	var st := _get_st("props")
	var top_y := WATER_Y + 2.15
	var deck_len := MARINA_Z1 - MARINA_Z0
	var deck_cz := (MARINA_Z0 + MARINA_Z1) * 0.5
	var wood := Color(0.36, 0.26, 0.17)
	var wood_light := Color(0.52, 0.42, 0.30)
	var pile_col := Color(0.17, 0.12, 0.09)
	var rail_col := Color(0.66, 0.62, 0.55)
	# Main boardwalk along the far shore.
	_prop_box(st, PROP_XF, Vector3(5.2, 0.42, deck_len), Vector3(MARINA_X, top_y - 0.21, deck_cz), wood)
	for sx: float in [-2.5, 2.5]:
		_prop_box(st, PROP_XF, Vector3(0.18, 0.16, deck_len), Vector3(MARINA_X + sx, top_y + 0.04, deck_cz), wood_light)
		_prop_box(st, PROP_XF, Vector3(0.10, 0.10, deck_len), Vector3(MARINA_X + sx, top_y + 1.0, deck_cz), rail_col)
		for pz_i in range(int(deck_len / 6.0) + 1):
			var pz := MARINA_Z0 + float(pz_i) * 6.0
			_prop_box(st, PROP_XF, Vector3(0.14, 1.05, 0.14), Vector3(MARINA_X + sx, top_y + 0.55, pz), rail_col)
	for pz_i in range(int(deck_len / 8.0) + 1):
		var pz2 := MARINA_Z0 + 2.0 + float(pz_i) * 8.0
		for sx: float in [-2.2, 2.2]:
			_prop_prism(st, PROP_XF, Vector3(MARINA_X + sx, WATER_Y - 1.2, pz2), Vector3(MARINA_X + sx, top_y + 0.15, pz2), 0.26, 0.22, 6, pile_col)
	# Lamp posts and festoon bulb strings.
	for li in range(6):
		var lz := lerpf(MARINA_Z0 + 5.0, MARINA_Z1 - 4.0, float(li) / 5.0)
		for sx: float in [-2.35, 2.35]:
			_prop_prism(st, PROP_XF, Vector3(MARINA_X + sx, top_y, lz), Vector3(MARINA_X + sx, top_y + 4.1, lz), 0.09, 0.07, 5, Color(0.14, 0.15, 0.17))
			_prop_sphere(st, PROP_XF, Vector3(MARINA_X + sx, top_y + 4.3, lz), 0.34, Color(1.0, 0.76, 0.42), true, 5.4, 0.11 * float(li))
	var festoon: Array[Color] = [Color(1.0, 0.70, 0.36), Color(1.0, 0.36, 0.58), Color(0.42, 0.86, 1.0), Color(1.0, 0.86, 0.56)]
	var bulb_count := 46
	for bi in range(bulb_count):
		var bz := lerpf(MARINA_Z0 + 1.0, MARINA_Z1 - 1.0, float(bi) / float(bulb_count - 1))
		var sag := -0.55 * sin(PI * float(bi % 8) / 8.0)
		_prop_sphere(st, PROP_XF, Vector3(MARINA_X, top_y + 4.7 + sag, bz), 0.18, festoon[bi % 4], true, 5.0, 0.07 * float(bi))
	# Gangway linking the boardwalk to the quay.
	_prop_box(st, PROP_XF, Vector3(30.0, 0.36, 3.4), Vector3(MARINA_X + 13.0, 1.36, 86.0), wood)
	for gx in range(8):
		_prop_prism(st, PROP_XF, Vector3(MARINA_X + 2.0 + float(gx) * 4.2, WATER_Y - 1.2, 87.6), Vector3(MARINA_X + 2.0 + float(gx) * 4.2, 1.2, 87.6), 0.22, 0.18, 6, pile_col)
	# Floating finger piers for the moored boats.
	for fi in range(4):
		var fz := 30.0 + float(fi) * 18.0
		var dock_y := WATER_Y + 1.05
		_prop_box(st, PROP_XF, Vector3(23.0, 0.30, 2.4), Vector3(189.0, dock_y - 0.15, fz), wood)
		for fpx: float in [179.0, 189.5, 198.5]:
			for sz: float in [-1.05, 1.05]:
				_prop_prism(st, PROP_XF, Vector3(fpx, WATER_Y - 1.2, fz + sz), Vector3(fpx, dock_y + 0.25, fz + sz), 0.2, 0.17, 6, pile_col)
		_prop_sphere(st, PROP_XF, Vector3(178.0, dock_y + 0.32, fz), 0.2, Color(1.0, 0.70, 0.36), true, 5.0, 0.2 * float(fi))
		_prop_sphere(st, PROP_XF, Vector3(199.0, dock_y + 0.32, fz), 0.2, Color(1.0, 0.70, 0.36), true, 5.0, 0.2 * float(fi) + 0.5)
	# Warm kiosk at the shore end of the boardwalk.
	var kx := MARINA_X + 0.6
	var kz := 92.5
	_prop_box(st, PROP_XF, Vector3(4.4, 3.3, 4.4), Vector3(kx, top_y + 1.65, kz), Color(0.38, 0.26, 0.17))
	_prop_box(st, PROP_XF, Vector3(5.2, 0.34, 5.2), Vector3(kx, top_y + 3.46, kz), Color(0.16, 0.14, 0.16))
	_prop_box(st, PROP_XF, Vector3(0.16, 1.5, 3.0), Vector3(kx - 2.24, top_y + 1.8, kz), Color(1.0, 0.76, 0.42), true, 3.6, 0.0)
	_prop_box(st, PROP_XF, Vector3(3.0, 1.5, 0.16), Vector3(kx, top_y + 1.8, kz - 2.24), Color(1.0, 0.76, 0.42), true, 3.4, 0.3)
	_prop_box(st, PROP_XF, Vector3(2.6, 0.5, 0.15), Vector3(kx - 2.28, top_y + 3.0, kz), Color(1.0, 0.30, 0.58), true, 4.6, 0.15)


func _build_dynamics() -> void:
	_build_bridge_traffic()
	_build_boat_fleet()
	_anim_time = 0.0
	_update_dynamics(0.0)


func _build_bridge_traffic() -> void:
	var kinds: Array[String] = ["sedan_silver", "sedan_dark", "taxi", "van", "bus"]
	var counts: Array[int] = [54, 30, 26, 20, 10]
	var mms: Array[MultiMesh] = []
	for ki in range(kinds.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _build_car_mesh(kinds[ki])
		mm.instance_count = counts[ki]
		mms.append(mm)
		var node := MultiMeshInstance3D.new()
		node.name = "BridgeTraffic_" + kinds[ki]
		node.multimesh = mm
		node.material_override = _prop_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.layers = 1 | REFLECTION_LAYER
		node.custom_aabb = AABB(Vector3(-40.0, -30.0, -760.0), Vector3(360.0, 160.0, 1520.0))
		add_child(node)
	var lane_x: Array[float] = [-5.15, -2.45, 2.45, 5.15]
	var lane_dir: Array[float] = [1.0, 1.0, -1.0, -1.0]
	var lane_speed: Array[float] = [12.5, 15.2, 14.2, 11.6]
	var lane_items: Array[Array] = [[], [], [], []]
	for ki in range(kinds.size()):
		for n in range(counts[ki]):
			lane_items[(n + ki) % 4].append(Vector2i(ki, n))
	var rng := RandomNumberGenerator.new()
	rng.seed = 90917
	for li in range(4):
		var items: Array = lane_items[li]
		var per_lane := float(items.size())
		for slot in range(items.size()):
			var item: Vector2i = items[slot]
			var z := lerpf(BRIDGE_TRAFFIC_Z_MIN + 8.0, BRIDGE_CITY_ANCHOR_Z - 20.0, (float(slot) + 0.5) / per_lane) + rng.randf_range(-3.2, 3.2)
			var dir := lane_dir[li]
			_car_specs.append({
				"mm": mms[item.x],
				"idx": item.y,
				"x": lane_x[li],
				"z": z,
				"dir": dir,
				"speed": lane_speed[li] + rng.randf_range(-1.4, 1.8),
				"yaw_off": PI if dir > 0.0 else 0.0,
			})


func _build_car_mesh(kind: String) -> ArrayMesh:
	var st := _begin_prop_mesh()
	match kind:
		"sedan_silver":
			_car_sedan(st, Color(0.70, 0.73, 0.77), false)
		"sedan_dark":
			_car_sedan(st, Color(0.13, 0.15, 0.20), false)
		"taxi":
			_car_sedan(st, Color(0.88, 0.68, 0.12), true)
		"van":
			_car_van(st)
		"bus":
			_car_bus(st)
	return st.commit() as ArrayMesh


func _car_sedan(st: SurfaceTool, body: Color, taxi: bool) -> void:
	var glass := Color(0.06, 0.08, 0.12)
	var light_w := Color(1.0, 0.94, 0.80)
	var light_r := Color(1.0, 0.13, 0.09)
	_prop_box(st, PROP_XF, Vector3(1.66, 0.26, 4.1), Vector3(0.0, 0.32, 0.0), Color(0.04, 0.045, 0.05))
	_prop_box(st, PROP_XF, Vector3(1.82, 0.52, 4.4), Vector3(0.0, 0.66, 0.0), body)
	_prop_box(st, PROP_XF, Vector3(1.56, 0.52, 2.15), Vector3(0.0, 1.13, 0.22), body.darkened(0.12))
	_prop_box(st, PROP_XF, Vector3(1.60, 0.30, 2.16), Vector3(0.0, 1.16, 0.22), glass)
	for sx: float in [-0.62, 0.62]:
		_prop_box(st, PROP_XF, Vector3(0.36, 0.16, 0.12), Vector3(sx, 0.72, -2.2), light_w, true, 6.2, 0.0)
		_prop_box(st, PROP_XF, Vector3(0.40, 0.14, 0.1), Vector3(sx, 0.78, 2.2), light_r, true, 5.4, 0.4)
	if taxi:
		_prop_box(st, PROP_XF, Vector3(0.52, 0.18, 0.22), Vector3(0.0, 1.48, 0.15), Color(1.0, 0.86, 0.42), true, 4.4, 0.0)


func _car_van(st: SurfaceTool) -> void:
	var body := Color(0.74, 0.76, 0.78)
	var glass := Color(0.06, 0.08, 0.12)
	var light_w := Color(1.0, 0.94, 0.80)
	var light_r := Color(1.0, 0.13, 0.09)
	_prop_box(st, PROP_XF, Vector3(1.84, 0.32, 4.8), Vector3(0.0, 0.34, 0.0), Color(0.045, 0.05, 0.055))
	_prop_box(st, PROP_XF, Vector3(2.0, 1.45, 5.0), Vector3(0.0, 1.1, 0.0), body)
	_prop_box(st, PROP_XF, Vector3(2.04, 0.5, 0.12), Vector3(0.0, 1.5, -2.49), glass)
	_prop_box(st, PROP_XF, Vector3(2.12, 0.08, 4.2), Vector3(0.0, 1.85, 0.1), Color(0.16, 0.38, 0.52), true, 2.6, 0.1)
	for sx: float in [-0.72, 0.72]:
		_prop_box(st, PROP_XF, Vector3(0.38, 0.2, 0.1), Vector3(sx, 0.86, -2.52), light_w, true, 6.1, 0.0)
		_prop_box(st, PROP_XF, Vector3(0.4, 0.3, 0.1), Vector3(sx, 1.05, 2.52), light_r, true, 5.3, 0.4)
	for mx: float in [-0.6, 0.0, 0.6]:
		_prop_sphere(st, PROP_XF, Vector3(mx, 1.86, -2.2), 0.09, Color(1.0, 0.64, 0.28), true, 4.0, 0.15, 6, 4)


func _car_bus(st: SurfaceTool) -> void:
	var body := Color(0.16, 0.42, 0.58)
	var light_w := Color(1.0, 0.94, 0.80)
	var light_r := Color(1.0, 0.13, 0.09)
	_prop_box(st, PROP_XF, Vector3(2.4, 0.4, 11.0), Vector3(0.0, 0.42, 0.0), Color(0.045, 0.05, 0.06))
	_prop_box(st, PROP_XF, Vector3(2.5, 1.62, 11.5), Vector3(0.0, 1.3, 0.0), body)
	_prop_box(st, PROP_XF, Vector3(2.56, 0.74, 9.4), Vector3(0.0, 2.26, -0.05), Color(1.0, 0.86, 0.58), true, 3.4, 0.15)
	_prop_box(st, PROP_XF, Vector3(2.26, 0.26, 10.8), Vector3(0.0, 2.86, 0.0), Color(0.10, 0.13, 0.17))
	_prop_box(st, PROP_XF, Vector3(1.5, 0.32, 0.12), Vector3(0.0, 2.72, -5.76), Color(1.0, 0.80, 0.42), true, 4.2, 0.05)
	for sx: float in [-0.82, 0.82]:
		_prop_box(st, PROP_XF, Vector3(0.38, 0.2, 0.1), Vector3(sx, 0.82, -5.76), light_w, true, 6.2, 0.0)
		_prop_box(st, PROP_XF, Vector3(0.42, 0.18, 0.1), Vector3(sx, 1.0, 5.76), light_r, true, 5.4, 0.4)
	for mi in range(5):
		_prop_sphere(st, PROP_XF, Vector3(0.0, 2.98, lerpf(-4.2, 4.2, float(mi) / 4.0)), 0.12, Color(1.0, 0.70, 0.36), true, 3.6, 0.2 * float(mi), 6, 4)


func _build_boat_fleet() -> void:
	var kinds: Array[String] = ["cruise", "ferry", "yacht", "yacht_moor", "sailboat", "sailboat_moor", "speedboat", "speedboat_moor", "sampan", "sampan_moor"]
	var counts: Array[int] = [3, 4, 11, 4, 6, 4, 12, 2, 3, 2]
	var mms: Dictionary = {}
	var next: Dictionary = {}
	for ki in range(kinds.size()):
		var kind := kinds[ki]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _build_boat_mesh(kind)
		mm.instance_count = counts[ki]
		mms[kind] = mm
		next[kind] = 0
		var node := MultiMeshInstance3D.new()
		node.name = "Fleet_" + kind
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.layers = 1 | REFLECTION_LAYER
		node.custom_aabb = AABB(Vector3(-250.0, -10.0, -250.0), Vector3(500.0, 60.0, 500.0))
		add_child(node)
	# Assign consecutive instances to lanes so MultiMesh can skip unused hulls.
	var quay_routes: Dictionary = {}
	for lane: Array in QUAY_LANES:
		var fleet: MultiMesh = mms[lane[0]]
		var count: int = lane[1]
		var ellipse: Vector4 = lane[2]
		var omega: float = lane[3] / (0.5 * (ellipse.z + ellipse.w))
		var routes: Array = quay_routes.get(fleet, [])
		for slot in range(count):
			routes.append({"ellipse": ellipse, "omega": omega, "offset": lane[4] + TAU * slot / count})
		quay_routes[fleet] = routes
		_quay_counts[fleet] = routes.size()
		assert(routes.size() <= fleet.instance_count)

	# Cruise liners on the wide outer loops.
	_add_moving_boat(mms, next, "cruise", 30.0, 0.0, 100.0, 130.0, 2.1, 1.0, 1.0, 0.3)
	_add_moving_boat(mms, next, "cruise", 40.0, 5.0, 110.0, 110.0, 2.0, -1.0, 1.0, 1.7)
	_add_moving_boat(mms, next, "cruise", 45.0, -15.0, 100.0, 110.0, 2.2, 1.0, 0.96, 2.9)
	# Double-deck ferries on the main loops.
	_add_moving_boat(mms, next, "ferry", 30.0, 5.0, 70.0, 150.0, 3.4, 1.0, 1.0, 0.5)
	_add_moving_boat(mms, next, "ferry", 35.0, 5.0, 100.0, 125.0, 3.6, -1.0, 1.0, 1.4)
	_add_moving_boat(mms, next, "ferry", 15.0, 10.0, 50.0, 110.0, 3.2, 1.0, 1.0, 2.3)
	_add_moving_boat(mms, next, "ferry", 20.0, -10.0, 65.0, 120.0, 3.5, -1.0, 0.94, 3.6)
	# Private yachts weaving through the middle basin.
	_add_moving_boat(mms, next, "yacht", 40.0, 0.0, 110.0, 140.0, 5.4, -1.0, 1.0, 0.2)
	_add_moving_boat(mms, next, "yacht", 25.0, 0.0, 58.0, 150.0, 5.2, 1.0, 1.0, 1.1)
	_add_moving_boat(mms, next, "yacht", 25.0, 20.0, 65.0, 75.0, 5.6, 1.0, 1.0, 2.0)
	_add_moving_boat(mms, next, "yacht", 15.0, 10.0, 80.0, 70.0, 5.0, -1.0, 0.95, 2.8)
	_add_moving_boat(mms, next, "yacht", 15.0, -5.0, 60.0, 90.0, 5.8, 1.0, 1.0, 3.7)
	_add_moving_boat(mms, next, "yacht", 55.0, 0.0, 24.0, 32.0, 4.8, -1.0, 0.92, 4.4)
	_add_moving_boat(mms, next, "yacht", 60.0, -5.0, 30.0, 48.0, 5.0, 1.0, 1.0, 5.0)
	_add_moving_boat(mms, next, "yacht", 40.0, 0.0, 80.0, 70.0, 5.5, -1.0, 1.0, 5.6)
	_add_moving_boat(mms, next, "yacht", 15.0, 10.0, 60.0, 90.0, 5.3, 1.0, 0.94, 0.9)
	_add_moving_boat(mms, next, "yacht", 15.0, -5.0, 50.0, 130.0, 5.7, -1.0, 1.0, 1.9)
	_add_moving_boat(mms, next, "yacht", 15.0, 10.0, 70.0, 110.0, 5.1, 1.0, 0.96, 2.4)
	# Sailing boats under warm-lit canvas.
	_add_moving_boat(mms, next, "sailboat", 20.0, -15.0, 80.0, 70.0, 2.4, -1.0, 1.0, 1.3)
	_add_moving_boat(mms, next, "sailboat", 40.0, 0.0, 70.0, 110.0, 2.3, 1.0, 1.0, 0.4)
	_add_moving_boat(mms, next, "sailboat", 15.0, -5.0, 70.0, 110.0, 2.2, 1.0, 0.94, 2.2)
	_add_moving_boat(mms, next, "sailboat", 15.0, 10.0, 52.0, 118.0, 2.5, -1.0, 1.0, 3.1)
	_add_moving_boat(mms, next, "sailboat", 60.0, -5.0, 28.0, 70.0, 2.4, 1.0, 0.92, 4.0)
	_add_moving_boat(mms, next, "sailboat", 45.0, -15.0, 80.0, 70.0, 2.6, -1.0, 0.98, 4.9)
	# Speedboats zipping around the inner basin and the Ferris wheel.
	_add_moving_boat(mms, next, "speedboat", 10.0, 0.0, 44.0, 82.0, 8.6, 1.0, 1.0, 0.1)
	_add_moving_boat(mms, next, "speedboat", 15.0, -5.0, 58.0, 62.0, 9.0, -1.0, 1.0, 0.8)
	_add_moving_boat(mms, next, "speedboat", 10.0, 0.0, 40.0, 100.0, 8.2, 1.0, 0.92, 1.5)
	_add_moving_boat(mms, next, "speedboat", 60.0, -5.0, 26.0, 90.0, 9.4, -1.0, 1.0, 2.2)
	_add_moving_boat(mms, next, "speedboat", 25.0, 0.0, 55.0, 100.0, 8.8, 1.0, 0.96, 2.9)
	_add_moving_boat(mms, next, "speedboat", 20.0, -10.0, 62.0, 45.0, 8.4, -1.0, 1.0, 3.6)
	_add_moving_boat(mms, next, "speedboat", 35.0, 0.0, 65.0, 75.0, 9.2, 1.0, 0.94, 4.3)
	_add_moving_boat(mms, next, "speedboat", 15.0, 10.0, 62.0, 45.0, 8.5, -1.0, 1.0, 5.0)
	_add_moving_boat(mms, next, "speedboat", 50.0, -20.0, 18.0, 38.0, 7.8, 1.0, 1.0, 5.7)
	_add_moving_boat(mms, next, "speedboat", 200.0, -43.0, 14.0, 28.0, 9.0, 1.0, 0.95, 0.6)
	_add_moving_boat(mms, next, "speedboat", 202.0, -48.0, 10.0, 26.0, 8.6, -1.0, 1.0, 1.9)
	_add_moving_boat(mms, next, "speedboat", 196.0, -36.0, 10.0, 24.0, 8.2, 1.0, 0.92, 3.2)
	# Lantern-lit sampans drifting near the shore and the marina.
	_add_moving_boat(mms, next, "sampan", 30.0, -20.0, 70.0, 110.0, 1.6, -1.0, 1.0, 0.7)
	_add_moving_boat(mms, next, "sampan", 204.0, -40.0, 8.0, 30.0, 1.5, 1.0, 1.0, 2.1)
	_add_moving_boat(mms, next, "sampan", 199.0, -50.0, 12.0, 22.0, 1.4, -1.0, 0.95, 3.5)
	# Moored boats along the marina finger piers.
	_add_moored_boat(mms, next, "sailboat_moor", 184.5, 33.7, PI * 0.5, 1.0, 0.2)
	_add_moored_boat(mms, next, "sailboat_moor", 196.0, 33.7, -PI * 0.5, 0.94, 1.3)
	_add_moored_boat(mms, next, "sampan_moor", 183.2, 26.3, -PI * 0.5, 1.0, 2.4)
	_add_moored_boat(mms, next, "speedboat_moor", 194.2, 26.3, PI * 0.5, 1.0, 3.1)
	_add_moored_boat(mms, next, "yacht_moor", 186.0, 51.7, -PI * 0.5, 1.0, 0.9)
	_add_moored_boat(mms, next, "yacht_moor", 186.0, 44.3, PI * 0.5, 0.96, 1.8)
	_add_moored_boat(mms, next, "speedboat_moor", 195.3, 44.3, -PI * 0.5, 0.95, 2.7)
	_add_moored_boat(mms, next, "yacht_moor", 186.0, 69.7, PI * 0.5, 1.0, 3.6)
	_add_moored_boat(mms, next, "sailboat_moor", 186.0, 62.3, -PI * 0.5, 1.0, 4.2)
	_add_moored_boat(mms, next, "sampan_moor", 195.6, 62.3, PI * 0.5, 0.96, 5.0)
	_add_moored_boat(mms, next, "sailboat_moor", 196.0, 87.7, PI * 0.5, 0.92, 5.6)
	_add_moored_boat(mms, next, "yacht_moor", 186.0, 80.3, -PI * 0.5, 0.98, 0.4)
	for boat: Dictionary in _boat_specs:
		if not boat["moored"] and boat["idx"] < _quay_counts[boat["mm"]]:
			boat["quay"] = quay_routes[boat["mm"]][boat["idx"]]


func _add_moving_boat(mms: Dictionary, next: Dictionary, kind: String, cx: float, cz: float, rx: float, rz: float, speed: float, direction: float, scale: float, phase: float) -> void:
	var mm := mms[kind] as MultiMesh
	var idx := int(next[kind])
	next[kind] = idx + 1
	var mean_r := maxf((rx + rz) * 0.5, 1.0)
	_boat_specs.append({
		"kind": kind,
		"mm": mm,
		"idx": idx,
		"moored": false,
		"cx": cx,
		"cz": cz,
		"rx": rx,
		"rz": rz,
		"omega": direction * speed / mean_r,
		"angle": phase * 1.7,
		"scale": scale,
		"phase": phase,
		"bob_amp": 0.06 + 0.03 * scale,
	})


func _add_moored_boat(mms: Dictionary, next: Dictionary, kind: String, x: float, z: float, yaw: float, scale: float, phase: float) -> void:
	var mm := mms[kind] as MultiMesh
	var idx := int(next[kind])
	next[kind] = idx + 1
	_boat_specs.append({
		"kind": kind,
		"mm": mm,
		"idx": idx,
		"moored": true,
		"pos": Vector2(x, z),
		"yaw": yaw,
		"scale": scale,
		"phase": phase,
		"bob_amp": 0.05,
	})


func _build_boat_mesh(kind: String) -> ArrayMesh:
	var st := _begin_prop_mesh()
	_wake_st = _begin_prop_mesh()
	_wake_verts = 0
	match kind:
		"cruise":
			_boat_cruise(st)
		"ferry":
			_boat_ferry(st)
		"yacht":
			_boat_yacht(st, true)
		"yacht_moor":
			_boat_yacht(st, false)
		"sailboat":
			_boat_sailboat(st, true)
		"sailboat_moor":
			_boat_sailboat(st, false)
		"speedboat":
			_boat_speedboat(st, true)
		"speedboat_moor":
			_boat_speedboat(st, false)
		"sampan":
			_boat_sampan(st, true)
		"sampan_moor":
			_boat_sampan(st, false)
	var mesh := st.commit() as ArrayMesh
	mesh.surface_set_material(0, _prop_mat)
	if _wake_verts > 0 and _wake_st != null:
		var wmesh := _wake_st.commit() as ArrayMesh
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wmesh.surface_get_arrays(0))
		mesh.surface_set_material(mesh.get_surface_count() - 1, _wake_mat)
	_wake_st = null
	_wake_verts = 0
	return mesh


func _prop_hull(st: SurfaceTool, length: float, beam: float, y_top: float, y_bottom: float, bow_start: float, col: Color) -> void:
	var half := length * 0.5
	var hb := beam * 0.5
	# z, deck half-width, keel half-width, sheer height
	var secs: Array[Vector4] = [
		Vector4(half, hb * 0.80, hb * 0.50, y_top + 0.12),
		Vector4(half * 0.74, hb * 0.99, hb * 0.62, y_top + 0.06),
		Vector4(half * 0.30, hb, hb * 0.64, y_top),
		Vector4(bow_start, hb * 0.97, hb * 0.60, y_top + 0.07),
		Vector4(lerpf(bow_start, -half, 0.55), hb * 0.62, hb * 0.36, y_top + 0.28),
		Vector4(-half, hb * 0.05, hb * 0.03, y_top + 0.52),
	]
	var nl := Vector3(-1.0, 0.35, 0.0).normalized()
	var nr := Vector3(1.0, 0.35, 0.0).normalized()
	for i in range(secs.size() - 1):
		var s0: Vector4 = secs[i]
		var s1: Vector4 = secs[i + 1]
		var tl0 := Vector3(-s0.y, s0.w, s0.x)
		var tr0 := Vector3(s0.y, s0.w, s0.x)
		var bl0 := Vector3(-s0.z, y_bottom, s0.x)
		var br0 := Vector3(s0.z, y_bottom, s0.x)
		var tl1 := Vector3(-s1.y, s1.w, s1.x)
		var tr1 := Vector3(s1.y, s1.w, s1.x)
		var bl1 := Vector3(-s1.z, y_bottom, s1.x)
		var br1 := Vector3(s1.z, y_bottom, s1.x)
		_prop_quad(st, tl0, bl0, bl1, tl1, nl, col)
		_prop_quad(st, tr0, tr1, br1, br0, nr, col)
		_prop_quad(st, bl0, br0, br1, bl1, Vector3.DOWN, col)
		_prop_quad(st, tl0, tl1, tr1, tr0, Vector3.UP, col)
	var t0: Vector4 = secs[0]
	_prop_quad(st, Vector3(-t0.z, y_bottom, t0.x), Vector3(t0.z, y_bottom, t0.x), Vector3(t0.y, t0.w, t0.x), Vector3(-t0.y, t0.w, t0.x), Vector3(0.0, 0.0, 1.0), col)
	var tn: Vector4 = secs[secs.size() - 1]
	_prop_quad(st, Vector3(-tn.y, tn.w, tn.x), Vector3(tn.y, tn.w, tn.x), Vector3(tn.z, y_bottom, tn.x), Vector3(-tn.z, y_bottom, tn.x), Vector3(0.0, 0.0, -1.0), col)


func _boat_window_row(st: SurfaceTool, side_x: float, z_center: float, length: float, win_y: float, cols: int, win_h: float, energy: float, seed: float = 0.0, frame_w: float = 0.16) -> void:
	var step := length / float(cols)
	for side: float in [-1.0, 1.0]:
		for k in range(cols):
			var cz := z_center - length * 0.5 + step * (float(k) + 0.5)
			var roll := fposmod(sin(float(k) * 12.9898 + seed * 78.233) * 43758.5453, 1.0)
			var lit_roll := fposmod(sin(float(k) * 7.31 + seed * 31.7 + 1.3) * 27183.13, 1.0)
			var tint := Color(1.0, 0.60, 0.27).lerp(Color(1.0, 0.82, 0.52), roll)
			if roll > 0.88:
				tint = Color(0.62, 0.86, 1.0)
			var e := energy * 0.60 * (0.62 + 0.48 * roll)
			if lit_roll < 0.16:
				e = 0.03
			_prop_box(st, PROP_XF, Vector3(frame_w, win_h, step * 0.80), Vector3(side * side_x, win_y, cz), tint, true, e, 0.07 * float(k) + seed, Vector3.ZERO, MODE_WINDOW)


func _boat_window_trim(st: SurfaceTool, side_x: float, z_center: float, length: float, win_y: float, win_h: float, col: Color) -> void:
	for side: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.08, 0.11, length + 0.45), Vector3(side * side_x, win_y - win_h * 0.5 - 0.08, z_center), col)
		_prop_box(st, PROP_XF, Vector3(0.08, 0.11, length + 0.45), Vector3(side * side_x, win_y + win_h * 0.5 + 0.08, z_center), col)


func _boat_fenders(st: SurfaceTool, side_x: float, z0: float, z1: float, count: int, y: float, col: Color) -> void:
	for side: float in [-1.0, 1.0]:
		for k in range(count):
			var pz := lerpf(z0, z1, float(k) / float(maxi(count - 1, 1)))
			_prop_sphere(st, PROP_XF, Vector3(side * side_x, y, pz), 0.25, col, false, 1.0, 0.0, 6, 4, 1.5)
			_prop_box(st, PROP_XF, Vector3(0.05, 0.55, 0.05), Vector3(side * side_x, y + 0.52, pz), col)


func _boat_rail(st: SurfaceTool, x: float, z0: float, z1: float, y_base: float, height: float, posts: int, col: Color) -> void:
	_prop_box(st, PROP_XF, Vector3(0.09, 0.09, z1 - z0), Vector3(x, y_base + height, (z0 + z1) * 0.5), col)
	_prop_box(st, PROP_XF, Vector3(0.07, 0.07, z1 - z0), Vector3(x, y_base + height * 0.55, (z0 + z1) * 0.5), col)
	for k in range(posts):
		var pz := lerpf(z0, z1, float(k) / float(maxi(posts - 1, 1)))
		_prop_box(st, PROP_XF, Vector3(0.08, height, 0.08), Vector3(x, y_base + height * 0.5, pz), col)


func _boat_rail_line(st: SurfaceTool, p0: Vector3, p1: Vector3, height: float, posts: int, col: Color) -> void:
	var d := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var flat_len := d.length()
	var yaw := atan2(d.x, d.z)
	var mid := (p0 + p1) * 0.5
	for h_frac: float in [1.0, 0.55]:
		_prop_box(st, PROP_XF, Vector3(0.09, 0.09, flat_len), Vector3(mid.x, mid.y + height * h_frac, mid.z), col, false, 1.0, 0.0, Vector3(0.0, yaw, 0.0))
	for k in range(posts):
		var pt := p0.lerp(p1, float(k) / float(maxi(posts - 1, 1)))
		_prop_box(st, PROP_XF, Vector3(0.08, height, 0.08), Vector3(pt.x, pt.y + height * 0.5, pt.z), col)


func _wake_vert(p: Vector3, col: Color, alpha: float, u: float, v: float) -> void:
	if _wake_st == null:
		return
	_wake_st.set_normal(Vector3.UP)
	_wake_st.set_color(Color(col.r, col.g, col.b, alpha))
	_wake_st.set_uv(Vector2(u, v))
	_wake_st.add_vertex(p)
	_wake_verts += 1


func _wake_ribbon(stern_z: float, length: float, w0: float, w1: float, x0: float, x1: float, strength: float, stations: int = 5) -> void:
	var foam := Color(0.92, 0.96, 1.0)
	for i in range(stations):
		var t0 := float(i) / float(stations)
		var t1 := float(i + 1) / float(stations)
		var z0 := stern_z + length * t0
		var z1 := stern_z + length * t1
		var xc0 := lerpf(x0, x1, t0)
		var xc1 := lerpf(x0, x1, t1)
		var hw0 := lerpf(w0, w1, t0) * 0.5
		var hw1 := lerpf(w0, w1, t1) * 0.5
		_wake_vert(Vector3(xc0 - hw0, 0.05, z0), foam, strength, 0.0, t0)
		_wake_vert(Vector3(xc0 + hw0, 0.05, z0), foam, strength, 1.0, t0)
		_wake_vert(Vector3(xc1 + hw1, 0.05, z1), foam, strength, 1.0, t1)
		_wake_vert(Vector3(xc0 - hw0, 0.05, z0), foam, strength, 0.0, t0)
		_wake_vert(Vector3(xc1 + hw1, 0.05, z1), foam, strength, 1.0, t1)
		_wake_vert(Vector3(xc1 - hw1, 0.05, z1), foam, strength, 0.0, t1)


func _boat_wake(st: SurfaceTool, stern_z: float, length: float, beam: float) -> void:
	# Soft ribbon wakes rendered by harbor_wake.gdshader: a bright churned
	# centre trail that fades into a widening V of foam.
	if _wake_st == null:
		return
	_wake_ribbon(stern_z - beam * 0.25, length * 0.46, beam * 1.05, beam * 0.62, 0.0, 0.0, 0.42, 4)
	_wake_ribbon(stern_z, length * 0.95, beam * 0.56, beam * 0.24, 0.0, 0.0, 0.62, 6)
	for sgn: float in [-1.0, 1.0]:
		var arm_len := length * 0.92
		_wake_ribbon(stern_z - beam * 0.12, arm_len, beam * 0.16, beam * 0.05, sgn * beam * 0.34, sgn * (beam * 0.34 + length * 0.30), 0.34, 5)


func _boat_ferry(st: SurfaceTool) -> void:
	var white := Color(0.86, 0.88, 0.89)
	var cream := Color(0.92, 0.91, 0.86)
	var hull_green := Color(0.07, 0.26, 0.21)
	var navy := Color(0.07, 0.09, 0.13)
	var deck_col := Color(0.56, 0.52, 0.44)
	var warm := Color(1.0, 0.70, 0.36)
	var cyan := Color(0.30, 0.86, 1.0)
	var green := Color(0.24, 0.98, 0.56)
	var port_red := Color(1.0, 0.16, 0.10)
	var star_green := Color(0.20, 0.98, 0.45)
	var orange := Color(0.95, 0.42, 0.10)
	var steel := Color(0.72, 0.75, 0.78)
	_prop_hull(st, 26.0, 6.4, 1.85, -1.2, -5.0, white)
	# Classic ferry livery: green hull band, white rub rail, orange boot-top.
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.14, 0.94, 14.4), Vector3(sx * 2.31, -0.56, 2.2), hull_green, false, 1.0, 0.0, Vector3(0.0, 0.0, -sx * 0.36))
		_prop_box(st, PROP_XF, Vector3(0.16, 0.18, 14.2), Vector3(sx * 2.61, 0.25, 2.2), white, false, 1.0, 0.0, Vector3(0.0, 0.0, -sx * 0.36))
		_prop_box(st, PROP_XF, Vector3(0.10, 0.20, 13.6), Vector3(sx * 2.12, -1.06, 2.4), orange, false, 1.0, 0.0, Vector3(0.0, 0.0, -sx * 0.36))
	# Fore- and aft-deck rails hugging the tapered hull.
	for sx: float in [-1.0, 1.0]:
		_boat_rail_line(st, Vector3(sx * 2.95, 1.92, -5.8), Vector3(sx * 1.15, 2.35, -11.3), 0.95, 5, steel)
		_boat_rail_line(st, Vector3(sx * 3.02, 1.95, 9.2), Vector3(sx * 2.55, 2.02, 12.1), 0.9, 4, steel)
	_prop_box(st, PROP_XF, Vector3(2.2, 0.12, 0.12), Vector3(0.0, 3.28, -11.3), steel)
	_prop_box(st, PROP_XF, Vector3(5.0, 0.12, 0.12), Vector3(0.0, 2.85, 12.1), steel)
	# Lower saloon with individually lit window panes.
	_boat_fenders(st, 2.99, -4.2, 8.8, 7, 1.2, Color(0.05, 0.055, 0.065))
	_prop_box(st, PROP_XF, Vector3(5.5, 2.2, 15.6), Vector3(0.0, 3.0, 1.2), cream)
	_boat_window_row(st, 2.76, 1.2, 14.6, 3.22, 11, 1.02, 2.45, 0.3)
	_boat_window_trim(st, 2.86, 1.2, 14.6, 3.22, 1.02, Color(0.09, 0.18, 0.17))
	_prop_box(st, PROP_XF, Vector3(6.0, 0.22, 17.4), Vector3(0.0, 4.20, 1.2), white)
	_prop_box(st, PROP_XF, Vector3(6.06, 0.14, 17.5), Vector3(0.0, 4.06, 1.2), hull_green)
	# Main deck promenade rail and benches.
	for sx: float in [-1.0, 1.0]:
		_boat_rail(st, sx * 2.94, -7.9, 10.0, 4.32, 0.85, 13, steel)
		for bz: float in [-5.4, -2.2, 5.8, 8.4]:
			_prop_box(st, PROP_XF, Vector3(0.55, 0.32, 1.9), Vector3(sx * 2.35, 4.58, bz), deck_col)
	# Upper saloon.
	_prop_box(st, PROP_XF, Vector3(4.5, 1.95, 11.2), Vector3(0.0, 5.28, 1.6), cream)
	_boat_window_row(st, 2.26, 1.6, 10.2, 5.46, 8, 0.92, 2.35, 0.9)
	_boat_window_trim(st, 2.36, 1.6, 10.2, 5.46, 0.92, Color(0.09, 0.18, 0.17))
	_prop_box(st, PROP_XF, Vector3(5.1, 0.22, 12.6), Vector3(0.0, 6.36, 1.6), white)
	_prop_box(st, PROP_XF, Vector3(5.16, 0.14, 12.7), Vector3(0.0, 6.22, 1.6), hull_green)
	# Roof deck: rail, benches, twin funnels and the green brand boards.
	for sx: float in [-1.0, 1.0]:
		_boat_rail(st, sx * 2.42, -4.4, 7.6, 6.5, 0.75, 9, steel)
		_prop_box(st, PROP_XF, Vector3(0.6, 0.3, 2.4), Vector3(sx * 1.88, 6.62, 5.4), deck_col)
		_prop_box(st, PROP_XF, Vector3(0.9, 1.75, 1.15), Vector3(sx * 1.25, 7.35, 6.4), white)
		_prop_box(st, PROP_XF, Vector3(0.98, 0.42, 1.22), Vector3(sx * 1.25, 7.98, 6.4), hull_green)
		_prop_box(st, PROP_XF, Vector3(1.0, 0.22, 1.24), Vector3(sx * 1.25, 8.34, 6.4), orange, true, 2.2, 0.15, Vector3.ZERO, MODE_NEON)
	_prop_box(st, PROP_XF, Vector3(3.8, 0.9, 0.16), Vector3(0.0, 7.0, -4.42), green, true, 3.2, 0.1, Vector3.ZERO, MODE_NEON)
	_prop_box(st, PROP_XF, Vector3(3.8, 0.9, 0.16), Vector3(0.0, 7.0, 7.62), green, true, 3.2, 0.2, Vector3.ZERO, MODE_NEON)
	# Wheelhouse, radar mast and beacon.
	_prop_box(st, PROP_XF, Vector3(2.9, 1.5, 2.8), Vector3(0.0, 7.25, -1.6), white)
	_prop_box(st, PROP_XF, Vector3(2.98, 0.68, 2.5), Vector3(0.0, 7.43, -1.64), Color(1.0, 0.90, 0.68), true, 2.2, 0.1, Vector3.ZERO, MODE_WINDOW)
	_prop_box(st, PROP_XF, Vector3(3.2, 0.2, 3.1), Vector3(0.0, 8.07, -1.6), navy)
	_prop_prism(st, PROP_XF, Vector3(0.0, 8.07, -1.6), Vector3(0.0, 11.0, -1.6), 0.12, 0.07, 5, navy)
	_prop_box(st, PROP_XF, Vector3(1.9, 0.14, 0.14), Vector3(0.0, 10.2, -1.6), navy)
	_prop_box(st, PROP_XF, Vector3(0.9, 0.45, 0.5), Vector3(0.0, 10.32, -1.6), white)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 11.2, -1.6), 0.22, Color(1.0, 0.94, 0.82), true, 5.6, 0.2, 6, 4, 1.0, MODE_BEACON)
	# Deck glow strips, life rings and navigation lights.
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.10, 0.10, 10.8), Vector3(sx * 2.32, 4.34, 1.6), cyan, true, 3.8, 0.12, Vector3.ZERO, MODE_NEON)
		for lr_z: float in [-6.6, -3.0, 6.0, 9.0]:
			_prop_sphere(st, PROP_XF, Vector3(sx * 2.72, 4.62, lr_z), 0.34, orange, false, 1.0, 0.0, 6, 4)
	_prop_sphere(st, PROP_XF, Vector3(-2.6, 2.6, -9.9), 0.24, port_red, true, 5.8, 0.0, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(2.6, 2.6, -9.9), 0.24, star_green, true, 5.8, 0.5, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(-2.9, 3.2, 10.4), 0.18, warm, true, 3.6, 0.2, 6, 4, 1.0, MODE_WINDOW)
	_prop_sphere(st, PROP_XF, Vector3(2.9, 3.2, 10.4), 0.18, warm, true, 3.6, 0.2, 6, 4, 1.0, MODE_WINDOW)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 3.3, -11.3), 0.20, Color(1.0, 0.88, 0.68), true, 3.4, 0.3, 6, 4, 1.0, MODE_WINDOW)
	_boat_wake(st, 12.6, 14.0, 6.4)


func _boat_cruise(st: SurfaceTool) -> void:
	var white := Color(0.84, 0.86, 0.88)
	var navy := Color(0.08, 0.10, 0.15)
	var hull_blue := Color(0.10, 0.20, 0.34)
	var deck_col := Color(0.52, 0.50, 0.46)
	var warm := Color(1.0, 0.68, 0.34)
	var cyan := Color(0.30, 0.86, 1.0)
	var pink := Color(1.0, 0.34, 0.64)
	var amber := Color(1.0, 0.66, 0.30)
	var red := Color(1.0, 0.15, 0.10)
	var green := Color(0.2, 0.98, 0.45)
	var steel := Color(0.74, 0.77, 0.80)
	var orange := Color(0.95, 0.42, 0.10)
	var fest: Array[Color] = [Color(1.0, 0.74, 0.38), Color(1.0, 0.36, 0.60), Color(0.42, 0.86, 1.0), Color(1.0, 0.92, 0.78)]
	_prop_hull(st, 48.0, 9.0, 2.3, -1.7, -9.0, white)
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.18, 1.0, 25.8), Vector3(sx * 3.37, -0.55, 4.3), hull_blue, false, 1.0, 0.0, Vector3(0.0, 0.0, -sx * 0.385))
		_prop_box(st, PROP_XF, Vector3(0.20, 0.30, 25.8), Vector3(sx * 4.15, 1.35, 4.3), navy, false, 1.0, 0.0, Vector3(0.0, 0.0, -sx * 0.385))
		_prop_box(st, PROP_XF, Vector3(0.2, 0.18, 25.8), Vector3(sx * 4.54, 2.42, 4.3), white)
		for k in range(12):
			var hz := lerpf(-7.8, 16.6, float(k) / 11.0)
			_prop_box(st, PROP_XF, Vector3(0.10, 0.42, 0.95), Vector3(sx * 3.83, 0.55, hz), warm, true, 1.9, 0.07 * float(k), Vector3.ZERO, MODE_WINDOW)
	# Foredeck rails hugging the bow.
	for sx: float in [-1.0, 1.0]:
		_boat_rail_line(st, Vector3(sx * 3.95, 2.55, -14.6), Vector3(sx * 1.15, 3.05, -21.6), 0.95, 6, steel)
	_prop_box(st, PROP_XF, Vector3(2.2, 0.12, 0.12), Vector3(0.0, 4.0, -21.6), steel)
	# Deck 1 dining saloon.
	_boat_fenders(st, 4.36, -7.0, 15.8, 9, 1.85, Color(0.05, 0.055, 0.065))
	_prop_box(st, PROP_XF, Vector3(7.8, 3.1, 34.0), Vector3(0.0, 3.95, 2.5), white)
	_boat_window_row(st, 3.92, 2.5, 32.6, 4.25, 21, 1.42, 2.35, 0.4)
	_boat_window_trim(st, 4.02, 2.5, 32.6, 4.25, 1.42, navy)
	_prop_box(st, PROP_XF, Vector3(8.2, 0.24, 35.2), Vector3(0.0, 5.62, 2.5), navy)
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.16, 0.16, 34.4), Vector3(sx * 4.16, 5.56, 2.5), cyan, true, 4.2, 0.1, Vector3.ZERO, MODE_NEON)
		_boat_rail(st, sx * 4.12, -14.6, 19.6, 5.72, 0.82, 18, steel)
	_prop_box(st, PROP_XF, Vector3(8.4, 0.18, 0.18), Vector3(0.0, 5.56, -14.7), pink, true, 4.2, 0.4, Vector3.ZERO, MODE_NEON)
	_prop_box(st, PROP_XF, Vector3(8.4, 0.18, 0.18), Vector3(0.0, 5.56, 19.7), pink, true, 4.2, 0.4, Vector3.ZERO, MODE_NEON)
	# Deck 2 panoramic lounge with balcony walkway.
	_prop_box(st, PROP_XF, Vector3(6.9, 2.75, 27.6), Vector3(0.0, 7.12, 4.2), white)
	_boat_window_row(st, 3.52, 4.2, 26.4, 7.4, 17, 1.3, 2.25, 0.8)
	_boat_window_trim(st, 3.62, 4.2, 26.4, 7.4, 1.3, navy)
	_prop_box(st, PROP_XF, Vector3(7.3, 0.24, 28.8), Vector3(0.0, 8.62, 4.2), navy)
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.16, 0.16, 27.8), Vector3(sx * 3.68, 8.56, 4.2), pink, true, 4.2, 0.25, Vector3.ZERO, MODE_NEON)
		_boat_rail(st, sx * 3.66, -9.8, 18.2, 8.74, 0.78, 15, steel)
	# Deck 3 sky lounge and open sun deck.
	_prop_box(st, PROP_XF, Vector3(5.6, 2.4, 18.4), Vector3(0.0, 9.94, 6.6), white)
	_boat_window_row(st, 2.88, 6.6, 17.2, 10.16, 11, 1.1, 2.15, 1.2)
	_boat_window_trim(st, 2.98, 6.6, 17.2, 10.16, 1.1, navy)
	_prop_box(st, PROP_XF, Vector3(6.0, 0.24, 19.6), Vector3(0.0, 11.26, 6.6), navy)
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.16, 0.16, 19.0), Vector3(sx * 3.05, 11.2, 6.6), cyan, true, 4.4, 0.15, Vector3.ZERO, MODE_NEON)
		for sz: float in [-1.7, 2.4, 6.4, 10.4, 14.0]:
			_prop_box(st, PROP_XF, Vector3(0.5, 0.28, 1.6), Vector3(sx * 2.35, 11.5, sz), deck_col)
	_prop_box(st, PROP_XF, Vector3(6.0, 0.16, 0.16), Vector3(0.0, 11.2, -3.1), cyan, true, 4.4, 0.35, Vector3.ZERO, MODE_NEON)
	_prop_box(st, PROP_XF, Vector3(6.0, 0.16, 0.16), Vector3(0.0, 11.2, 16.3), cyan, true, 4.4, 0.35, Vector3.ZERO, MODE_NEON)
	# Wheelhouse, funnel stack and radar mast.
	_prop_box(st, PROP_XF, Vector3(5.0, 2.2, 4.6), Vector3(0.0, 6.85, -12.0), white)
	_prop_box(st, PROP_XF, Vector3(5.1, 0.85, 4.1), Vector3(0.0, 7.2, -12.05), Color(1.0, 0.90, 0.72), true, 2.2, 0.1, Vector3.ZERO, MODE_WINDOW)
	_prop_box(st, PROP_XF, Vector3(5.5, 0.22, 5.2), Vector3(0.0, 8.07, -12.0), navy)
	_prop_box(st, PROP_XF, Vector3(1.9, 3.0, 2.5), Vector3(0.0, 12.85, 12.6), navy)
	_prop_box(st, PROP_XF, Vector3(2.0, 0.55, 2.6), Vector3(0.0, 13.6, 12.6), amber, true, 3.8, 0.1, Vector3.ZERO, MODE_NEON)
	_prop_box(st, PROP_XF, Vector3(1.2, 0.8, 1.7), Vector3(0.0, 14.7, 12.6), navy)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 15.35, 12.6), 0.42, red, true, 5.4, 0.4, 7, 5, 1.0, MODE_BEACON)
	_prop_prism(st, PROP_XF, Vector3(0.0, 8.74, -4.6), Vector3(0.0, 16.6, -4.6), 0.2, 0.12, 6, navy)
	_prop_box(st, PROP_XF, Vector3(3.8, 0.16, 0.16), Vector3(0.0, 14.9, -4.6), navy)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 16.8, -4.6), 0.34, red, true, 6.0, 0.2, 6, 4, 1.0, MODE_BEACON)
	# Lifeboats with davits, deck festoons and navigation lights.
	for sx2: float in [-3.95, 3.95]:
		for lz: float in [-2.0, 4.5, 11.0]:
			_prop_box(st, PROP_XF, Vector3(0.78, 0.68, 3.2), Vector3(sx2, 6.18, lz), orange)
			_prop_box(st, PROP_XF, Vector3(0.2, 0.95, 0.2), Vector3(sx2 * 0.88, 6.85, lz - 1.2), steel)
			_prop_box(st, PROP_XF, Vector3(0.2, 0.95, 0.2), Vector3(sx2 * 0.88, 6.85, lz + 1.2), steel)
	for bi in range(18):
		var bz := lerpf(-3.8, 16.2, float(bi) / 17.0)
		for sx3: float in [-2.85, 2.85]:
			var ci := (bi + (1 if sx3 > 0.0 else 0)) % 4
			_prop_sphere(st, PROP_XF, Vector3(sx3, 11.68, bz), 0.18, fest[ci], true, 4.6, 0.08 * float(bi), 6, 4)
	_prop_sphere(st, PROP_XF, Vector3(-1.1, 2.95, -20.4), 0.3, red, true, 5.6, 0.0, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(1.1, 2.95, -20.4), 0.3, green, true, 5.6, 0.5, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 5.2, 22.6), 0.28, Color(1.0, 0.9, 0.75), true, 4.8, 0.3, 6, 4, 1.0, MODE_WINDOW)
	_prop_box(st, PROP_XF, Vector3(5.0, 0.85, 0.12), Vector3(0.0, 2.95, 22.95), amber, true, 3.2, 0.1, Vector3.ZERO, MODE_NEON)
	_boat_wake(st, 24.4, 26.0, 9.0)


func _boat_yacht(st: SurfaceTool, with_wake: bool) -> void:
	var white := Color(0.90, 0.92, 0.94)
	var glass_dark := Color(0.06, 0.09, 0.13)
	var navy := Color(0.08, 0.10, 0.15)
	var warm := Color(1.0, 0.66, 0.32)
	var cyan := Color(0.32, 0.88, 1.0)
	var red := Color(1.0, 0.15, 0.10)
	var green := Color(0.2, 0.98, 0.45)
	var steel := Color(0.78, 0.80, 0.83)
	var teak := Color(0.55, 0.38, 0.22)
	var fest: Array[Color] = [Color(1.0, 0.74, 0.38), Color(1.0, 0.36, 0.60), Color(0.42, 0.86, 1.0)]
	_prop_hull(st, 16.5, 4.3, 1.55, -0.95, -2.6, white)
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.12, 0.55, 8.4), Vector3(sx * 1.53, -0.48, 1.75), navy, false, 1.0, 0.0, Vector3(0.0, 0.0, -sx * 0.30))
		_prop_box(st, PROP_XF, Vector3(0.08, 0.16, 8.6), Vector3(sx * 1.74, 0.18, 1.75), cyan, true, 3.8, 0.2, Vector3(0.0, 0.0, -sx * 0.30), MODE_NEON)
		for k in range(4):
			var hz := lerpf(-2.0, 4.6, float(k) / 3.0)
			_prop_box(st, PROP_XF, Vector3(0.09, 0.40, 1.05), Vector3(sx * 1.93, 0.82, hz), glass_dark)
		_boat_rail_line(st, Vector3(sx * 1.98, 1.6, -2.6), Vector3(sx * 1.18, 1.92, -5.9), 0.58, 5, steel)
		_prop_box(st, PROP_XF, Vector3(0.10, 0.12, 7.4), Vector3(sx * 2.02, 1.62, 1.8), warm, true, 2.0, 0.0, Vector3.ZERO, MODE_WINDOW)
	# Teak swim platform at the stern.
	_prop_box(st, PROP_XF, Vector3(3.0, 0.16, 1.5), Vector3(0.0, -0.05, 8.55), teak)
	_boat_rail(st, 1.4, 7.9, 9.2, 0.05, 0.5, 3, steel)
	_boat_rail(st, -1.4, 7.9, 9.2, 0.05, 0.5, 3, steel)
	# Main cabin with lit saloon glazing.
	_prop_box(st, PROP_XF, Vector3(3.3, 1.35, 7.6), Vector3(0.0, 2.1, 1.6), white)
	_boat_window_row(st, 1.68, 1.6, 6.0, 2.26, 5, 0.58, 2.3, 0.6, 0.10)
	_prop_box(st, PROP_XF, Vector3(3.55, 0.16, 8.1), Vector3(0.0, 2.82, 1.6), navy)
	_prop_box(st, PROP_XF, Vector3(2.6, 0.95, 4.8), Vector3(0.0, 3.3, 3.0), white)
	_prop_box(st, PROP_XF, Vector3(2.68, 0.42, 3.8), Vector3(0.0, 3.42, 3.0), warm, true, 2.3, 0.4, Vector3.ZERO, MODE_WINDOW)
	_prop_box(st, PROP_XF, Vector3(2.9, 0.18, 5.3), Vector3(0.0, 3.86, 3.0), navy)
	# Radar arch, dome and twin whip antennas.
	for sx: float in [-1.05, 1.05]:
		_prop_prism(st, PROP_XF, Vector3(sx, 3.7, 1.6), Vector3(sx * 0.35, 5.15, 2.3), 0.12, 0.1, 5, navy)
		_prop_prism(st, PROP_XF, Vector3(sx * 0.5, 4.4, 2.4), Vector3(sx * 0.5, 6.1, 2.7), 0.04, 0.03, 4, steel)
	_prop_box(st, PROP_XF, Vector3(1.3, 0.16, 0.2), Vector3(0.0, 5.18, 2.3), navy)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 5.4, 2.3), 0.3, white, false, 1.0, 0.0, 8, 5)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 5.86, 2.3), 0.16, Color(1.0, 0.92, 0.78), true, 5.4, 0.1, 6, 4, 1.0, MODE_BEACON)
	# Navigation lights, cockpit glow and festive bulbs.
	_prop_sphere(st, PROP_XF, Vector3(-0.6, 1.75, -6.4), 0.2, red, true, 5.6, 0.0, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(0.6, 1.75, -6.4), 0.2, green, true, 5.6, 0.5, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 1.75, 8.0), 0.16, Color(1.0, 0.9, 0.75), true, 4.4, 0.3, 6, 4, 1.0, MODE_WINDOW)
	for k in range(6):
		var cz := lerpf(-1.0, 4.8, float(k) / 5.0)
		var lx := 1.68 if k % 2 == 0 else -1.68
		_prop_sphere(st, PROP_XF, Vector3(lx, 2.95 - 0.12 * float(k % 2), cz), 0.13, fest[k % 3], true, 4.4, 0.1 * float(k), 6, 4)
	if with_wake:
		_boat_wake(st, 8.3, 9.0, 4.3)


func _boat_sailboat(st: SurfaceTool, sails_up: bool) -> void:
	var white := Color(0.90, 0.92, 0.93)
	var navy := Color(0.08, 0.10, 0.15)
	var red := Color(1.0, 0.15, 0.10)
	var green := Color(0.2, 0.98, 0.45)
	var steel := Color(0.78, 0.80, 0.84)
	var mast_col := Color(0.80, 0.82, 0.86)
	var teak := Color(0.55, 0.38, 0.22)
	var sail_day := Color(0.95, 0.92, 0.85)
	var fest: Array[Color] = [Color(1.0, 0.74, 0.38), Color(0.42, 0.86, 1.0)]
	_prop_hull(st, 11.5, 3.3, 1.08, -0.8, -1.7, white)
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.10, 0.34, 5.6), Vector3(sx * 1.28, -0.12, 1.2), navy, false, 1.0, 0.0, Vector3(0.0, 0.0, -sx * 0.31))
		_boat_rail_line(st, Vector3(sx * 1.48, 1.1, -1.6), Vector3(sx * 0.78, 1.3, -4.8), 0.52, 4, steel)
	_prop_box(st, PROP_XF, Vector3(2.7, 0.35, 9.0), Vector3(0.0, -0.3, 0.3), teak)
	_prop_box(st, PROP_XF, Vector3(2.0, 0.62, 3.8), Vector3(0.0, 1.32, 0.8), white)
	_boat_window_row(st, 1.03, 0.8, 2.9, 1.40, 2, 0.28, 2.1, 0.2, 0.08)
	var mast_top := 15.4 if sails_up else 13.8
	_prop_prism(st, PROP_XF, Vector3(0.0, 1.0, -0.6), Vector3(0.0, mast_top, -0.6), 0.13, 0.07, 6, mast_col)
	_prop_prism(st, PROP_XF, Vector3(0.0, 2.55, -0.6), Vector3(0.0, 2.55, 4.6), 0.09, 0.07, 5, mast_col)
	_prop_prism(st, PROP_XF, Vector3(0.0, 7.6, -0.6), Vector3(-2.6, 7.6, -0.6), 0.05, 0.04, 4, steel)
	_prop_prism(st, PROP_XF, Vector3(0.0, 7.6, -0.6), Vector3(2.6, 7.6, -0.6), 0.05, 0.04, 4, steel)
	if sails_up:
		# Cream canvas by day, softly glowing warm canvas at night.
		_prop_tri(st, PROP_XF, Vector3(0.0, mast_top - 0.4, -0.55), Vector3(0.0, 2.9, 4.45), Vector3(0.0, 2.9, -0.5), Color(0.93, 0.89, 0.80), true, 0.32, 0.15, MODE_SOFT)
		_prop_tri(st, PROP_XF, Vector3(0.0, mast_top - 1.1, -0.75), Vector3(0.0, 1.3, -5.6), Vector3(0.0, 1.55, -1.1), Color(0.93, 0.89, 0.80), true, 0.29, 0.45, MODE_SOFT)
		_boat_wake(st, 5.9, 7.0, 3.3)
	else:
		_prop_prism(st, PROP_XF, Vector3(0.0, 2.68, -0.4), Vector3(0.0, 2.68, 4.2), 0.16, 0.13, 5, navy)
	_prop_sphere(st, PROP_XF, Vector3(0.0, mast_top + 0.25, -0.6), 0.16, Color(1.0, 0.92, 0.78), true, 5.2, 0.2, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(-0.6, 1.7, -4.8), 0.17, red, true, 5.0, 0.0, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(0.6, 1.7, -4.8), 0.17, green, true, 5.0, 0.5, 6, 4, 1.0, MODE_BEACON)
	for k in range(4):
		_prop_sphere(st, PROP_XF, Vector3(0.0, mast_top - 1.2 - float(k) * 1.6, -0.78), 0.11, fest[k % 2], true, 4.4, 0.15 * float(k), 6, 4)


func _boat_speedboat(st: SurfaceTool, with_wake: bool) -> void:
	var white := Color(0.92, 0.94, 0.96)
	var pink := Color(0.95, 0.26, 0.42)
	var navy := Color(0.08, 0.10, 0.15)
	var warm := Color(1.0, 0.62, 0.30)
	var cyan := Color(0.32, 0.88, 1.0)
	var glass := Color(0.10, 0.18, 0.26)
	_prop_hull(st, 7.8, 2.3, 0.88, -0.55, -1.3, white)
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.08, 0.24, 4.0), Vector3(sx * 1.0, 0.34, 0.8), pink, false, 1.0, 0.0, Vector3(0.0, 0.0, -sx * 0.28))
		_prop_box(st, PROP_XF, Vector3(0.07, 0.09, 4.0), Vector3(sx * 0.93, 0.10, 0.8), cyan, true, 3.8, 0.1, Vector3(0.0, 0.0, -sx * 0.28), MODE_NEON)
	_prop_box(st, PROP_XF, Vector3(1.5, 0.16, 5.0), Vector3(0.0, 0.90, 0.6), pink)
	_prop_box(st, PROP_XF, Vector3(2.0, 0.36, 3.0), Vector3(0.0, 0.25, 0.8), navy)
	_prop_box(st, PROP_XF, Vector3(1.78, 0.46, 0.10), Vector3(0.0, 1.14, -0.9), glass, false, 1.0, 0.0, Vector3(-0.35, 0.0, 0.0))
	_prop_box(st, PROP_XF, Vector3(1.5, 0.32, 2.1), Vector3(0.0, 1.04, 1.4), navy)
	_prop_box(st, PROP_XF, Vector3(0.12, 0.12, 2.0), Vector3(0.0, 1.24, 1.4), cyan, true, 4.2, 0.1, Vector3.ZERO, MODE_NEON)
	_prop_box(st, PROP_XF, Vector3(1.3, 0.10, 0.6), Vector3(0.0, 0.98, 1.75), warm, true, 2.1, 0.3, Vector3.ZERO, MODE_WINDOW)
	# Twin outboards and antenna.
	for sx: float in [-0.55, 0.55]:
		_prop_box(st, PROP_XF, Vector3(0.55, 0.72, 0.62), Vector3(sx, 0.52, 3.85), navy)
		_prop_box(st, PROP_XF, Vector3(0.58, 0.16, 0.66), Vector3(sx, 0.9, 3.85), pink)
	_prop_prism(st, PROP_XF, Vector3(0.0, 1.05, 0.3), Vector3(0.0, 2.25, 0.55), 0.04, 0.03, 4, navy)
	_prop_sphere(st, PROP_XF, Vector3(-0.45, 1.1, -3.2), 0.14, Color(1.0, 0.15, 0.10), true, 5.0, 0.0, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(0.45, 1.1, -3.2), 0.14, Color(0.2, 0.98, 0.45), true, 5.0, 0.5, 6, 4, 1.0, MODE_BEACON)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 1.35, 2.75), 0.14, Color(1.0, 0.9, 0.75), true, 4.6, 0.2, 6, 4, 1.0, MODE_BEACON)
	if with_wake:
		_boat_wake(st, 3.9, 11.0, 2.3)


func _boat_sampan(st: SurfaceTool, with_wake: bool) -> void:
	var teak := Color(0.46, 0.29, 0.15)
	var dark := Color(0.18, 0.12, 0.08)
	var red := Color(0.82, 0.16, 0.10)
	var warm := Color(1.0, 0.56, 0.24)
	var amber := Color(1.0, 0.62, 0.28)
	var sail_col := Color(0.74, 0.22, 0.14)
	_prop_hull(st, 10.0, 2.8, 1.05, -0.65, -1.4, teak)
	_prop_box(st, PROP_XF, Vector3(2.4, 0.3, 7.8), Vector3(0.0, -0.25, 0.3), Color(0.16, 0.10, 0.07))
	for sx: float in [-1.0, 1.0]:
		_prop_box(st, PROP_XF, Vector3(0.14, 0.14, 9.4), Vector3(sx * 1.15, 1.18, 0.0), dark)
	_prop_box(st, PROP_XF, Vector3(0.16, 0.16, 9.6), Vector3(0.0, 1.15, 0.0), dark)
	for k in range(4):
		var pz := lerpf(-1.6, 2.8, float(k) / 3.0)
		for sx: float in [-1.12, 1.12]:
			_prop_box(st, PROP_XF, Vector3(0.14, 1.3, 0.14), Vector3(sx, 1.62, pz), dark)
	_prop_box(st, PROP_XF, Vector3(2.1, 0.95, 4.4), Vector3(0.0, 1.72, 0.4), Color(1.0, 0.68, 0.38), true, 0.95, 0.0, Vector3.ZERO, MODE_WINDOW)
	for wk in range(7):
		var wz2 := lerpf(-1.5, 2.3, float(wk) / 6.0)
		for sxw: float in [-1.06, 1.06]:
			_prop_box(st, PROP_XF, Vector3(0.07, 0.99, 0.13), Vector3(sxw, 1.72, wz2), dark)
	_prop_box(st, PROP_XF, Vector3(2.8, 0.16, 5.4), Vector3(0.0, 2.42, 0.4), dark)
	_prop_box(st, PROP_XF, Vector3(2.4, 0.14, 4.8), Vector3(0.0, 2.56, 0.4), dark)
	_prop_box(st, PROP_XF, Vector3(0.1, 0.1, 5.2), Vector3(0.0, 2.66, 0.4), red, true, 4.4, 0.1, Vector3.ZERO, MODE_NEON)
	# Short battened junk sail: red canvas by day, lantern-lit at night.
	_prop_prism(st, PROP_XF, Vector3(0.0, 2.3, -1.6), Vector3(0.0, 8.6, -1.6), 0.09, 0.06, 5, dark)
	_prop_tri(st, PROP_XF, Vector3(0.0, 8.2, -1.55), Vector3(0.0, 3.2, 2.9), Vector3(0.0, 3.4, -1.45), sail_col, true, 0.30, 0.2, MODE_SOFT)
	for b_i in range(4):
		var bt := float(b_i) / 3.0
		var by := lerpf(7.4, 3.8, bt)
		var bz := lerpf(-0.9, 2.35, bt)
		_prop_box(st, PROP_XF, Vector3(0.12, 0.12, lerpf(1.0, 3.6, bt)), Vector3(0.0, by, bz), dark)
	var lanterns: Array[Vector3] = [
		Vector3(-0.95, 2.3, -2.7), Vector3(0.95, 2.3, -2.7),
		Vector3(-0.95, 2.3, 3.5), Vector3(0.95, 2.3, 3.5),
		Vector3(-1.42, 1.9, 0.4), Vector3(1.42, 1.9, 0.4),
	]
	for i in range(lanterns.size()):
		_prop_sphere(st, PROP_XF, lanterns[i], 0.26, red, true, 3.4, 0.13 * float(i), 7, 5)
	_prop_sphere(st, PROP_XF, Vector3(0.0, 1.55, -4.65), 0.2, amber, true, 3.0, 0.3, 6, 4)
	if with_wake:
		_boat_wake(st, 5.0, 6.0, 2.8)


func _update_dynamics(delta: float) -> void:
	_anim_time += delta
	_update_ferris(delta)
	_update_traffic(delta)
	_update_boats(delta)


func _update_traffic(delta: float) -> void:
	if _car_specs.is_empty():
		return
	var bridge_rot := _bridge_xform.basis.orthonormalized()
	var z_min := BRIDGE_TRAFFIC_Z_MIN
	var z_max := BRIDGE_CITY_ANCHOR_Z - 4.0
	for cv: Dictionary in _car_specs:
		var z := float(cv["z"]) + float(cv["speed"]) * float(cv["dir"]) * delta
		z = fposmod(z - z_min, z_max - z_min) + z_min
		cv["z"] = z
		var slope := (_deck_y(z + 0.6) - _deck_y(z - 0.6)) / 1.2
		var pitch := atan(slope * float(cv["dir"]))
		var local_basis := Basis(Vector3.UP, float(cv["yaw_off"])) * Basis(Vector3.RIGHT, pitch)
		var pos := _bridge_xform * Vector3(float(cv["x"]), _deck_y(z) + 0.64, z)
		var mm := cv["mm"] as MultiMesh
		mm.set_instance_transform(int(cv["idx"]), Transform3D(bridge_rot * local_basis, pos))


func _update_boats(delta: float) -> void:
	for s: Dictionary in _boat_specs:
		var mm := s["mm"] as MultiMesh
		var idx := int(s["idx"])
		var scale := float(s["scale"])
		var phase := float(s["phase"])
		var scale_basis := Basis.from_scale(Vector3.ONE * scale)
		if bool(s["moored"]):
			var p2: Vector2 = s["pos"]
			var bob := sin(_anim_time * 0.85 + phase) * float(s["bob_amp"])
			var roll := sin(_anim_time * 0.62 + phase * 1.7) * 0.022
			var basis := Basis(Vector3.UP, float(s["yaw"])) * Basis(Vector3(0.0, 0.0, 1.0), roll) * scale_basis
			mm.set_instance_transform(idx, Transform3D(basis, Vector3(p2.x, WATER_Y + 0.02 + bob, p2.y)))
		else:
			var omega: float
			var a: float
			var ellipse: Vector4
			if has_quay:
				if idx >= mm.visible_instance_count:
					continue
				var route: Dictionary = s["quay"]
				ellipse = route["ellipse"]
				omega = route["omega"]
				# Shared clock keeps same-lane vessels evenly spaced across camera changes.
				a = route["offset"] + omega * _anim_time
			else:
				ellipse = Vector4(s["cx"], s["cz"], s["rx"], s["rz"])
				omega = s["omega"]
				a = float(s["angle"]) + omega * delta
				s["angle"] = a
			var cx := ellipse.x
			var cz := ellipse.y
			var rx := ellipse.z
			var rz := ellipse.w
			var px := cx + rx * cos(a)
			var pz := cz + rz * sin(a)
			var hx := -rx * sin(a) * omega
			var hz := rz * cos(a) * omega
			var yaw := atan2(-hx, -hz)
			var bob2 := sin(_anim_time * 1.15 + phase) * float(s["bob_amp"])
			var roll2 := sin(_anim_time * 0.9 + phase * 1.3) * 0.03
			var pitch := sin(_anim_time * 1.3 + phase * 0.7) * 0.012
			var basis2 := Basis(Vector3.UP, yaw) * Basis(Vector3(0.0, 0.0, 1.0), roll2) * Basis(Vector3.RIGHT, pitch) * scale_basis
			mm.set_instance_transform(idx, Transform3D(basis2, Vector3(px, WATER_Y + 0.02 + bob2, pz)))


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
	_reflection_camera.cull_mask = REFLECTION_LAYER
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
