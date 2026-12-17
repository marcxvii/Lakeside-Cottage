class_name HarborVista
extends Node3D

## 3D harbour diorama seen from the high-rise penthouses.
## Layers, back to front: procedural sky → curved skyline matte (520 m) →
## merged 3D skyscraper cluster (shore at ~310–470 m) → 3D suspension bridge
## (≈150 m) → planar-reflection water plane. Every layer sits at a real
## distance, so moving behind the glass produces true parallax.

const HARBOR_WATER_SHADER := preload("res://shaders/harbor_water.gdshader")
const HARBOR_BACKDROP_SHADER := preload("res://shaders/harbor_backdrop.gdshader")

const WATER_Y := -0.62
const SHORE_Y := 0.38
# The matte wall arc (1104 m radius-scaled span) is matched to the 3.356:1
# aspect of the photo crops so buildings are no longer stretched 2.4x wide.
const BACKDROP_RADIUS := 640.0
const BACKDROP_HALF_SPAN := 1.12
const BACKDROP_HEIGHT := 427.0
const HARBOR_FAR := 1380.0
# Curved waterfront shelf hugging the matte wall base: gives the skyline a real
# quay edge, hides the photo water line and receives the bridge landings.
const SHELF_INNER_RADIUS := 540.0
const SHELF_OUTER_RADIUS := 652.0

const BRIDGE_DECK_Y := 19.0
const BRIDGE_RAMP_START := 300.0
const BRIDGE_HALF_LEN := 500.0
const BRIDGE_END_Y := 4.4
const BRIDGE_HALF_SPAN := 112.0
const BRIDGE_ANCHOR_Z := 335.0
const BRIDGE_CABLE_TOP := 82.0
const BRIDGE_CABLE_MID := 34.0
const BRIDGE_ANCHOR_Y := 18.0

var _built: bool = false
var _active: bool = false
var _camera: Camera3D
var _world_env: Environment

var _reflection_viewport: SubViewport
var _reflection_camera: Camera3D
var _water_mat: ShaderMaterial
var _backdrop_mat: ShaderMaterial
var _emissive_base: Dictionary = {}

var _night_factor: float = -1.0
var _rain_intensity: float = -1.0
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


func sync_environment(night_factor: float, rain_intensity: float) -> void:
	if not _built:
		return
	if absf(night_factor - _night_factor) < 0.002 and absf(rain_intensity - _rain_intensity) < 0.002:
		return
	_night_factor = night_factor
	_rain_intensity = rain_intensity
	if _water_mat != null:
		_water_mat.set_shader_parameter("u_night_factor", night_factor)
		_water_mat.set_shader_parameter("u_rain_intensity", rain_intensity)
	if _backdrop_mat != null:
		_backdrop_mat.set_shader_parameter("u_night_factor", night_factor)
		_backdrop_mat.set_shader_parameter("u_rain_intensity", rain_intensity)
	var night_on := smoothstep(0.18, 0.82, night_factor)
	for mat_v: Variant in _emissive_base.keys():
		var mat := mat_v as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = float(_emissive_base[mat_v]) * lerpf(0.18, 1.0, night_on)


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
	_bridge_xform = Transform3D(Basis(Vector3.UP, 0.19), Vector3(198.0, 0.0, -16.0))

	_build_materials()
	_build_harbor_shore()
	_build_bridge()
	_build_backdrop()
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
	land.albedo_color = Color(0.095, 0.115, 0.105)
	land.roughness = 0.95
	land.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["land"] = land

	var facade := StandardMaterial3D.new()
	facade.albedo_color = Color(0.15, 0.16, 0.18)
	facade.roughness = 0.85
	facade.metallic = 0.12
	_materials["facade"] = facade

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
	_make_light_material("windows_warm", Color(1.0, 0.72, 0.40), 2.4)
	_make_light_material("windows_cool", Color(0.72, 0.86, 1.0), 1.9)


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
	# Curved waterfront shelf following the matte wall base, with a low quay
	# parapet, a continuous necklace of warm lamps, two headlands that receive
	# the bridge landings, and low-rise waterfront blocks with lit windows so
	# the giant photo skyline never meets the water as a bare wallpaper edge.
	var r_in := SHELF_INNER_RADIUS
	var r_out := SHELF_OUTER_RADIUS
	var segs := 96
	var st_land := _get_st("land")
	var st_trim := _get_st("trim")
	for i in range(segs):
		var a0 := lerpf(-BACKDROP_HALF_SPAN, BACKDROP_HALF_SPAN, float(i) / float(segs))
		var a1 := lerpf(-BACKDROP_HALF_SPAN, BACKDROP_HALF_SPAN, float(i + 1) / float(segs))
		var c0 := Vector3(cos(a0), 0.0, sin(a0))
		var c1 := Vector3(cos(a1), 0.0, sin(a1))
		# shelf top
		_quad(st_land,
			c0 * r_in + Vector3(0.0, SHORE_Y, 0.0), c1 * r_in + Vector3(0.0, SHORE_Y, 0.0),
			c1 * r_out + Vector3(0.0, SHORE_Y, 0.0), c0 * r_out + Vector3(0.0, SHORE_Y, 0.0),
			Vector3.UP)
		# quay wall from below the waterline up to the parapet cap
		var cap_y := SHORE_Y + 0.85
		var cap_in := r_in + 1.8
		var n0 := Vector3(-c0.x, 0.0, -c0.z)
		var n1 := Vector3(-c1.x, 0.0, -c1.z)
		var n_mid := (n0 + n1).normalized()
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
	for li in range(112):
		var t := (float(li) + 0.5) / 112.0
		var a := lerpf(-BACKDROP_HALF_SPAN, BACKDROP_HALF_SPAN, t)
		var r := r_in + 0.9
		_st_sphere("lights_warm", Vector3(cos(a) * r, SHORE_Y + 1.5, sin(a) * r), 0.5)

	# Headlands receiving the bridge ends (world bridge ends ≈ (292,475) and (104,-507)).
	_st_box("land", Vector3(240.0, 3.2, 140.0), Vector3(350.0, SHORE_Y - 1.6, 490.0))
	_st_box("land", Vector3(220.0, 3.2, 120.0), Vector3(150.0, SHORE_Y - 1.6, -500.0))

	# Low-rise waterfront blocks along the shelf.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var win_mats: Array[String] = ["windows_warm", "windows_warm", "windows_cool"]
	for row in range(2):
		var rad := 582.0 if row == 0 else 612.0
		var count := 44 if row == 0 else 40
		for bi in range(count):
			if rng.randf() < 0.18:
				continue
			var a := lerpf(-BACKDROP_HALF_SPAN + 0.04, BACKDROP_HALF_SPAN - 0.04, (float(bi) + rng.randf_range(-0.25, 0.25)) / float(count))
			var r := rad + rng.randf_range(-4.0, 4.0)
			var px := cos(a) * r
			var pz := sin(a) * r
			var w := rng.randf_range(10.0, 20.0)
			var d := rng.randf_range(8.0, 16.0)
			var h := rng.randf_range(7.0, 15.0) if row == 0 else rng.randf_range(12.0, 30.0)
			var yaw := PI * 0.5 - a
			_st_box("facade", Vector3(w, h, d), Vector3(px, SHORE_Y + h * 0.5, pz), yaw)
			_st_box("trim", Vector3(w * 0.96, 0.5, d * 0.96), Vector3(px, SHORE_Y + h + 0.2, pz), yaw)
			if h > 9.0:
				var inward := -Vector3(cos(a), 0.0, sin(a))
				var face_c := Vector3(px, 0.0, pz) + inward * (d * 0.5 + 0.16)
				var floors := int((h - 4.0) / 2.4)
				for fi in range(floors):
					if rng.randf() < 0.28:
						continue
					var wy := SHORE_Y + 3.2 + float(fi) * 2.4
					if wy > SHORE_Y + h - 1.6:
						break
					var wkey: String = win_mats[rng.randi_range(0, win_mats.size() - 1)]
					var span_w := w * (0.55 + 0.35 * rng.randf())
					_st_box(wkey, Vector3(span_w, 0.62, 0.18), face_c + Vector3(0.0, wy, 0.0), yaw)

	# A handful of mid-rise blocks on the two headlands.
	var headland_blocks: Array[Vector4] = [
		Vector4(345.0, 446.0, 15.0, 14.0),
		Vector4(398.0, 466.0, 20.0, 22.0),
		Vector4(366.0, 522.0, 12.0, 11.0),
		Vector4(414.0, 528.0, 16.0, 18.0),
		Vector4(318.0, 542.0, 10.0, 9.0),
		Vector4(64.0, -545.0, 12.0, 12.0),
		Vector4(150.0, -548.0, 16.0, 18.0),
		Vector4(222.0, -520.0, 13.0, 14.0),
		Vector4(196.0, -464.0, 9.0, 9.0),
		Vector4(58.0, -476.0, 11.0, 10.0),
	]
	for hb: Vector4 in headland_blocks:
		var bx := hb.x
		var bz := hb.y
		var bw := hb.z
		var bh := hb.w
		_st_box("facade", Vector3(bw, bh, bw * 0.82), Vector3(bx, SHORE_Y + bh * 0.5, bz))
		_st_box("trim", Vector3(bw * 0.96, 0.5, bw * 0.78), Vector3(bx, SHORE_Y + bh + 0.2, bz))
		for fi in range(int((bh - 4.0) / 2.6)):
			if rng.randf() < 0.25:
				continue
			var wy2 := SHORE_Y + 3.4 + float(fi) * 2.6
			if wy2 > SHORE_Y + bh - 1.8:
				break
			var wkey2: String = win_mats[rng.randi_range(0, win_mats.size() - 1)]
			_st_box(wkey2, Vector3(bw * 0.62, 0.66, 0.2), Vector3(bx, wy2, bz - bw * 0.41 - 0.12))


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


func _build_backdrop() -> void:
	var day_tex: Texture2D = load("res://assets/textures/skyline/skyline_day.jpg") as Texture2D
	var night_tex: Texture2D = load("res://assets/textures/skyline/skyline_night.jpg") as Texture2D
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = HARBOR_BACKDROP_SHADER
	_backdrop_mat.set_shader_parameter("u_day_pano", day_tex)
	_backdrop_mat.set_shader_parameter("u_night_pano", night_tex)
	_backdrop_mat.set_shader_parameter("u_night_factor", 0.75)
	_backdrop_mat.set_shader_parameter("u_rain_intensity", 0.4)
	# Crops match the 3.356:1 wall aspect exactly and stop just above the tallest
	# towers so the top alpha feather only eats pure sky, never a spire.
	# Day: full Manhattan panorama. Night: city-only right half (no duplicate
	# Bay Bridge, because our bridge is 3D).
	_backdrop_mat.set_shader_parameter("u_day_crop", Vector4(0.0, 0.088, 1.0, 0.833))
	_backdrop_mat.set_shader_parameter("u_night_crop", Vector4(0.56, 0.3836, 1.0, 0.777))
	_backdrop_mat.set_shader_parameter("u_top_fade_end", 0.030)
	_backdrop_mat.set_shader_parameter("u_night_fade_end", 0.30)
	_backdrop_mat.set_shader_parameter("u_haze_amount", 0.05)

	var segs := 64
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := lerpf(-BACKDROP_HALF_SPAN, BACKDROP_HALF_SPAN, t0)
		var a1 := lerpf(-BACKDROP_HALF_SPAN, BACKDROP_HALF_SPAN, t1)
		var p0 := Vector3(cos(a0) * BACKDROP_RADIUS, 0.0, sin(a0) * BACKDROP_RADIUS)
		var p1 := Vector3(cos(a1) * BACKDROP_RADIUS, 0.0, sin(a1) * BACKDROP_RADIUS)
		var top_y := WATER_Y + BACKDROP_HEIGHT
		# Two triangles per segment; UV.y=0 top, 1 bottom.
		st.set_uv(Vector2(t0, 0.0)); st.add_vertex(Vector3(p0.x, top_y, p0.z))
		st.set_uv(Vector2(t1, 0.0)); st.add_vertex(Vector3(p1.x, top_y, p1.z))
		st.set_uv(Vector2(t1, 1.0)); st.add_vertex(Vector3(p1.x, WATER_Y, p1.z))
		st.set_uv(Vector2(t0, 0.0)); st.add_vertex(Vector3(p0.x, top_y, p0.z))
		st.set_uv(Vector2(t1, 1.0)); st.add_vertex(Vector3(p1.x, WATER_Y, p1.z))
		st.set_uv(Vector2(t0, 1.0)); st.add_vertex(Vector3(p0.x, WATER_Y, p0.z))
	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "SkylineMatte640m"
	mi.mesh = mesh
	mi.material_override = _backdrop_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1
	add_child(mi)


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
