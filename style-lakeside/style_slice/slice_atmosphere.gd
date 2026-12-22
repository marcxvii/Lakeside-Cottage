class_name SliceAtmosphere
extends Node3D

var _presets: Array[Dictionary] = []
var preset_index: int = 0

var world_env: WorldEnvironment
var env: Environment
var sky_mat: ShaderMaterial
var sun_light: DirectionalLight3D

var _fog_materials: Array[ShaderMaterial] = []
var _mountain_near_mat: ShaderMaterial
var _mountain_far_mat: ShaderMaterial
var _lake_mat: ShaderMaterial
var _window_glow_mats: Array[ShaderMaterial] = []
var _porch_lights: Array[OmniLight3D] = []

var _dust_particles: GPUParticles3D
var _dust_mat: StandardMaterial3D
var _smoke_particles: GPUParticles3D
var _firefly_particles: GPUParticles3D
var _time_sec: float = 0.0

signal preset_changed(preset_name: String)


func _ready() -> void:
	_presets = StylePalette.get_presets()
	_build_environment()
	_build_sun()
	_build_particles()


func register_fog_material(mat: ShaderMaterial) -> void:
	if mat != null and not _fog_materials.has(mat):
		_fog_materials.append(mat)


func register_mountain_materials(near_mat: ShaderMaterial, far_mat: ShaderMaterial) -> void:
	_mountain_near_mat = near_mat
	_mountain_far_mat = far_mat
	register_fog_material(near_mat)
	register_fog_material(far_mat)


func register_lake_material(mat: ShaderMaterial) -> void:
	_lake_mat = mat
	register_fog_material(mat)


func register_window_glow_material(mat: ShaderMaterial) -> void:
	if mat != null and not _window_glow_mats.has(mat):
		_window_glow_mats.append(mat)


func register_porch_lights(lights: Array[OmniLight3D]) -> void:
	_porch_lights = lights


func _build_environment() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://style_slice/shaders/sky_gradient.gdshader")

	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = StylePalette.SKY_COLD
	env.ambient_light_energy = 0.68
	env.ambient_light_sky_contribution = 0.35

	# Subtle SSAO for crisp stylized contact shadows without muddying textures
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.35

	# Restrained warm glow on amber lamps and dusk horizon sun only
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_strength = 0.72
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.05

	# Keep native fog very gentle so custom Firewatch depth+height ramp does the clean layering
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0028
	env.fog_light_color = StylePalette.SKY_COLD
	env.fog_sky_affect = 0.08

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)


func _build_sun() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.name = "DirectionalSun"
	sun_light.shadow_enabled = true
	sun_light.shadow_bias = 0.04
	sun_light.shadow_normal_bias = 1.4
	sun_light.shadow_opacity = 0.78
	sun_light.directional_shadow_max_distance = 68.0
	sun_light.directional_shadow_blend_splits = true
	sun_light.light_angular_distance = 2.2
	add_child(sun_light)


func _make_soft_circle_texture(size: int = 64, hardness: float = 2.0) -> ImageTexture:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var d := clampf(sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var a := pow(1.0 - d, hardness)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _build_particles() -> void:
	var soft_orb := _make_soft_circle_texture(32, 2.2)
	var soft_puff := _make_soft_circle_texture(64, 1.75)

	# 1. Slow sunlit floating dust motes inside the cabin window beam
	_dust_particles = GPUParticles3D.new()
	_dust_particles.name = "WindowDustMotes"
	_dust_particles.position = Vector3(-0.35, 1.75, -1.35)
	_dust_particles.amount = 28
	_dust_particles.lifetime = 8.5
	_dust_particles.preprocess = 4.0
	_dust_particles.randomness = 0.65

	var dust_proc := ParticleProcessMaterial.new()
	dust_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dust_proc.emission_box_extents = Vector3(1.85, 0.90, 1.05)
	dust_proc.direction = Vector3(0.25, 0.15, 0.1)
	dust_proc.spread = 180.0
	dust_proc.initial_velocity_min = 0.02
	dust_proc.initial_velocity_max = 0.06
	dust_proc.gravity = Vector3(0.0, 0.008, 0.0)
	dust_proc.scale_min = 0.6
	dust_proc.scale_max = 1.25
	_dust_particles.process_material = dust_proc

	var dust_mesh := QuadMesh.new()
	dust_mesh.size = Vector2(0.032, 0.032)
	_dust_mat = StandardMaterial3D.new()
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_dust_mat.albedo_texture = soft_orb
	_dust_mat.albedo_color = Color(1.0, 0.85, 0.64, 0.26)
	dust_mesh.material = _dust_mat
	_dust_particles.draw_pass_1 = dust_mesh
	add_child(_dust_particles)

	# 2. Silky rising chimney smoke drifting over the dusk pines (soft radial puff billboards)
	_smoke_particles = GPUParticles3D.new()
	_smoke_particles.name = "ChimneySmoke"
	_smoke_particles.position = Vector3(-2.82, 5.75, -0.30)
	_smoke_particles.amount = 36
	_smoke_particles.lifetime = 8.0
	_smoke_particles.preprocess = 5.0

	var smoke_proc := ParticleProcessMaterial.new()
	smoke_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	smoke_proc.emission_sphere_radius = 0.14
	smoke_proc.direction = Vector3(0.35, 0.90, -0.18).normalized()
	smoke_proc.spread = 12.0
	smoke_proc.initial_velocity_min = 0.45
	smoke_proc.initial_velocity_max = 0.72
	smoke_proc.gravity = Vector3(0.22, 0.04, -0.04)
	smoke_proc.damping_min = 0.08
	smoke_proc.damping_max = 0.14
	var smoke_curve := Curve.new()
	smoke_curve.add_point(Vector2(0.0, 0.55))
	smoke_curve.add_point(Vector2(0.45, 1.45))
	smoke_curve.add_point(Vector2(1.0, 2.55))
	var smoke_curve_tex := CurveTexture.new()
	smoke_curve_tex.curve = smoke_curve
	smoke_proc.scale_curve = smoke_curve_tex

	var smoke_grad := Gradient.new()
	smoke_grad.colors = PackedColorArray([
		Color(0.84, 0.87, 0.90, 0.0),
		Color(0.84, 0.87, 0.90, 0.22),
		Color(0.76, 0.81, 0.86, 0.12),
		Color(0.72, 0.78, 0.84, 0.0),
	])
	smoke_grad.offsets = PackedFloat32Array([0.0, 0.18, 0.62, 1.0])
	var smoke_grad_tex := GradientTexture1D.new()
	smoke_grad_tex.gradient = smoke_grad
	smoke_proc.color_ramp = smoke_grad_tex
	_smoke_particles.process_material = smoke_proc

	var smoke_mesh := QuadMesh.new()
	smoke_mesh.size = Vector2(0.95, 0.95)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.albedo_texture = soft_puff
	smoke_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.9)
	smoke_mesh.material = smoke_mat
	_smoke_particles.draw_pass_1 = smoke_mesh
	add_child(_smoke_particles)

	# 3. Sparse dusk / blue-hour fireflies drifting gently near the shoreline & path
	_firefly_particles = GPUParticles3D.new()
	_firefly_particles.name = "ShoreFireflies"
	_firefly_particles.position = Vector3(0.5, 1.15, -10.5)
	_firefly_particles.amount = 18
	_firefly_particles.lifetime = 6.5
	_firefly_particles.preprocess = 3.0

	var ff_proc := ParticleProcessMaterial.new()
	ff_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ff_proc.emission_box_extents = Vector3(9.5, 1.15, 5.5)
	ff_proc.direction = Vector3(0.2, 0.1, 0.2)
	ff_proc.spread = 180.0
	ff_proc.initial_velocity_min = 0.08
	ff_proc.initial_velocity_max = 0.20
	ff_proc.gravity = Vector3(0.0, 0.015, 0.0)
	var ff_grad := Gradient.new()
	ff_grad.colors = PackedColorArray([
		Color(1.0, 0.78, 0.42, 0.0),
		Color(1.0, 0.80, 0.46, 0.82),
		Color(1.0, 0.74, 0.38, 0.0),
	])
	ff_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var ff_grad_tex := GradientTexture1D.new()
	ff_grad_tex.gradient = ff_grad
	ff_proc.color_ramp = ff_grad_tex
	_firefly_particles.process_material = ff_proc

	var ff_mesh := QuadMesh.new()
	ff_mesh.size = Vector2(0.095, 0.095)
	var ff_mat := StandardMaterial3D.new()
	ff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	ff_mat.vertex_color_use_as_albedo = true
	ff_mat.albedo_texture = soft_orb
	ff_mat.albedo_color = Color(1.0, 0.82, 0.45, 0.90)
	ff_mesh.material = ff_mat
	_firefly_particles.draw_pass_1 = ff_mesh
	add_child(_firefly_particles)


func apply_preset(idx: int) -> void:
	if _presets.is_empty():
		return
	preset_index = posmod(idx, _presets.size())
	var p: Dictionary = _presets[preset_index]

	var sun_dir: Vector3 = p["sun_dir"]
	sun_light.basis = Basis.looking_at(-sun_dir, Vector3.UP)
	sun_light.light_color = p["sun_color"]
	sun_light.light_energy = float(p["sun_energy"])

	env.ambient_light_color = p["ambient_color"]
	env.ambient_light_energy = float(p["ambient_energy"])
	env.tonemap_exposure = float(p["exposure"])
	env.fog_light_color = p["fog_cold"]

	sky_mat.set_shader_parameter("sky_zenith", p["sky_zenith"])
	sky_mat.set_shader_parameter("sky_mid", p["sky_mid"])
	sky_mat.set_shader_parameter("sky_horizon", p["sky_horizon"])
	sky_mat.set_shader_parameter("sky_nadir", p["sky_nadir"])
	sky_mat.set_shader_parameter("sun_color", p["sun_color"])
	sky_mat.set_shader_parameter("sun_dir", sun_dir)
	sky_mat.set_shader_parameter("horizon_warmth", float(p["warm_amount"]))
	sky_mat.set_shader_parameter("cloud_opacity", float(p["cloud_opacity"]))
	sky_mat.set_shader_parameter("star_amount", float(p["star_amount"]))

	for m in _fog_materials:
		m.set_shader_parameter("fw_fog_cold", p["fog_cold"])
		m.set_shader_parameter("fw_fog_mid", p["fog_mid"])
		m.set_shader_parameter("fw_fog_warm", p["fog_warm"])
		m.set_shader_parameter("fw_sun_dir", sun_dir)
		m.set_shader_parameter("fw_warm_amount", float(p["warm_amount"]))
		m.set_shader_parameter("fw_fog_strength", float(p["fog_strength"]))

	if _mountain_near_mat != null:
		_mountain_near_mat.set_shader_parameter("ridge_color", p["mountain_near"])
		_mountain_near_mat.set_shader_parameter("ridge_top_color", p["mountain_far"])
		_mountain_near_mat.set_shader_parameter("warm_rim_color", p["fog_warm"])
	if _mountain_far_mat != null:
		_mountain_far_mat.set_shader_parameter("ridge_color", p["mountain_far"])
		_mountain_far_mat.set_shader_parameter("ridge_top_color", p["sky_mid"])
		_mountain_far_mat.set_shader_parameter("warm_rim_color", p["fog_warm"])

	if _lake_mat != null:
		_lake_mat.set_shader_parameter("shallow_color", p["lake_shallow"])
		_lake_mat.set_shader_parameter("deep_color", p["lake_deep"])
		_lake_mat.set_shader_parameter("reflect_sky_color", p["sky_mid"])
		_lake_mat.set_shader_parameter("reflect_warm_color", p["fog_warm"])
		_lake_mat.set_shader_parameter("cabin_glow_strength", float(p["cabin_reflect"]))

	var porch_e := float(p["porch_energy"])
	for l in _porch_lights:
		l.light_energy = porch_e

	var win_e := float(p["window_glow_energy"])
	for wm in _window_glow_mats:
		wm.set_shader_parameter("emission_energy", win_e)

	if _dust_mat != null:
		_dust_mat.albedo_color = Color(1.0, 0.85, 0.64, float(p["dust_alpha"]))

	if _firefly_particles != null:
		var ff_amt := float(p["firefly_amount"])
		_firefly_particles.emitting = ff_amt > 0.05
		_firefly_particles.visible = ff_amt > 0.05

	preset_changed.emit(str(p["name"]))


func cycle_preset() -> void:
	apply_preset(preset_index + 1)


func get_current_preset_name() -> String:
	if _presets.is_empty():
		return ""
	return str(_presets[preset_index]["name"])


func _process(dt: float) -> void:
	_time_sec += dt
	if sky_mat != null:
		sky_mat.set_shader_parameter("time_sec", _time_sec)
