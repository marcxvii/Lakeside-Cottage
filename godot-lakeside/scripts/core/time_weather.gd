class_name TimeWeather
extends Node3D

## Normalized time of day in [0, 1): 0.25 = sunrise, 0.5 = noon, 0.75 = sunset, 0.0 = midnight
var time_of_day: float = 0.44
var weather: String = "snow"

var _biome: Dictionary = {}
const DAY_DURATION_SECONDS := 480.0

var world_env: WorldEnvironment
var env: Environment
var sky_mat: ProceduralSkyMaterial
var pano_sky_mat: PanoramaSkyMaterial
var _day_hdri: Texture2D
var _night_hdri: Texture2D
var _use_hdri: bool = false
var _hdri_showing_night: bool = false
var _quality_preset: String = "balanced"
var sun_light: DirectionalLight3D

var _celestial_disc: MeshInstance3D
var _celestial_mat: StandardMaterial3D
var _clouds_group: Node3D
var _stars_mesh: MultiMeshInstance3D
var _stars_mat: StandardMaterial3D

var _rain_particles: GPUParticles3D
var _snow_particles: GPUParticles3D
var _firefly_particles: GPUParticles3D
var _roof_collider: GPUParticlesCollisionBox3D
var _roof_base_pos: Vector3 = Vector3.ZERO
var _roof_yaw: float = 0.0

var _current_sky_horizon: Color = Color.hex(0xd5ecfaff)
var _current_fog_color: Color = Color.hex(0xc8e3f2ff)
var _sun_direction: Vector3 = Vector3(0.2, 0.6, -0.7).normalized()

const DAY_SUN_COLOR := Color(1.0, 0.957, 0.863, 1.0)
const DUSK_SUN_COLOR := Color(1.0, 0.710, 0.471, 1.0)
const MOON_COLOR := Color(0.651, 0.784, 0.961, 1.0)


func _ready() -> void:
	_biome = BiomeConfig.get_biome("snowy_mountain")
	_build_environment()
	_build_sun_light()
	_build_celestial_disc()
	_build_clouds()
	_build_stars()
	_build_weather_particles()


func _load_hdri_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _build_environment() -> void:
	var is_web := OS.has_feature("web")
	if not is_web:
		_day_hdri = _load_hdri_safe("res://assets/hdri/day.hdr")
		_night_hdri = _load_hdri_safe("res://assets/hdri/night.hdr")

	var sky := Sky.new()
	if _day_hdri != null or _night_hdri != null:
		_use_hdri = true
		pano_sky_mat = PanoramaSkyMaterial.new()
		pano_sky_mat.panorama = _day_hdri if _day_hdri != null else _night_hdri
		pano_sky_mat.energy_multiplier = 1.0
		sky.sky_material = pano_sky_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_256
	else:
		sky_mat = ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color.hex(0x6cb0ecff)
		sky_mat.sky_horizon_color = Color.hex(0xe6f2fbff)
		sky_mat.ground_bottom_color = Color.hex(0x3a4752ff)
		sky_mat.ground_horizon_color = Color.hex(0xdce8f2ff)
		sky_mat.sun_angle_max = 28.0
		sky_mat.sun_curve = 0.14
		sky.sky_material = sky_mat

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 0.92
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.78

	# Cost-effective filmic ACES Filmic tonemapping (Mac / iGPU / Web friendly)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.tonemap_white = 6.0

	# Restrained Glow affecting only bright lights, campfire flames & water highlights
	env.glow_enabled = not is_web
	env.glow_intensity = 0.36
	env.glow_strength = 0.78
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Grounded contact shadows via SSAO; keep SDFGI & SSIL disabled to protect Mac & iGPU FPS
	env.ssao_enabled = not is_web
	env.ssao_radius = 0.95
	env.ssao_intensity = 1.35
	env.ssao_power = 1.45
	env.ssil_enabled = false
	env.sdfgi_enabled = false

	# Subtle natural contrast & saturation
	env.adjustment_enabled = not is_web
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.04

	# Distance exponential fog + optional light Volumetric Fog (toggled by quality preset)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0082
	env.fog_light_color = Color.hex(0xdfedf8ff)
	env.fog_sky_affect = 0.38

	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.009
	env.volumetric_fog_albedo = Color.hex(0xe8f2faff)
	env.volumetric_fog_emission = Color(0.03, 0.04, 0.06)
	env.volumetric_fog_emission_energy = 0.25
	env.volumetric_fog_gi_inject = 0.35
	env.volumetric_fog_length = 68.0
	env.volumetric_fog_sky_affect = 0.30

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)


func apply_quality_preset(preset: String) -> void:
	_quality_preset = preset
	var is_web := OS.has_feature("web")
	if env == null or sun_light == null:
		return
	match preset:
		"high":
			env.ssao_enabled = not is_web
			env.ssao_radius = 1.15
			env.ssao_intensity = 1.65
			env.ssao_power = 1.55
			env.volumetric_fog_enabled = not is_web
			env.glow_enabled = not is_web
			sun_light.shadow_enabled = not is_web
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun_light.directional_shadow_max_distance = 115.0
		"low":
			env.ssao_enabled = false
			env.volumetric_fog_enabled = false
			env.glow_enabled = false
			sun_light.shadow_enabled = not is_web
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun_light.directional_shadow_max_distance = 55.0
		_:
			# "balanced" (default for Mac / thin-and-light laptops)
			env.ssao_enabled = not is_web
			env.ssao_radius = 0.92
			env.ssao_intensity = 1.25
			env.ssao_power = 1.40
			env.volumetric_fog_enabled = false
			env.glow_enabled = not is_web
			sun_light.shadow_enabled = not is_web
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun_light.directional_shadow_max_distance = 85.0


func _build_sun_light() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunMoonLight"
	sun_light.light_color = DAY_SUN_COLOR
	sun_light.light_energy = 1.75
	sun_light.shadow_enabled = not OS.has_feature("web")
	sun_light.shadow_bias = 0.03
	sun_light.shadow_normal_bias = 1.4
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if OS.has_feature("web") else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 75.0 if OS.has_feature("web") else 110.0
	sun_light.directional_shadow_blend_splits = true
	add_child(sun_light)


func _build_celestial_disc() -> void:
	_celestial_mat = StandardMaterial3D.new()
	_celestial_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_celestial_mat.albedo_color = Color.hex(0xfff5d6ff)
	_celestial_mat.disable_fog = true

	var sphere := SphereMesh.new()
	sphere.radius = 2.8
	sphere.height = 5.6
	sphere.radial_segments = 16
	sphere.rings = 10

	_celestial_disc = MeshInstance3D.new()
	_celestial_disc.mesh = sphere
	_celestial_disc.material_override = _celestial_mat
	_celestial_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_celestial_disc)


func _build_clouds() -> void:
	_clouds_group = Node3D.new()
	_clouds_group.name = "Clouds"
	add_child(_clouds_group)

	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.86)
	cloud_mat.roughness = 1.0
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.disable_fog = true

	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 2.0
	puff_mesh.radial_segments = 10
	puff_mesh.rings = 6

	var positions: Array[Vector4] = [
		Vector4(-45.0, 36.0, -55.0, 1.3),
		Vector4(18.0, 40.0, -68.0, 1.6),
		Vector4(62.0, 34.0, -35.0, 1.15),
		Vector4(-68.0, 38.0, 10.0, 1.25),
		Vector4(35.0, 42.0, 40.0, 1.4),
		Vector4(-20.0, 39.0, 55.0, 1.1),
		Vector4(0.0, 44.0, -90.0, 1.8),
	]
	var puffs: Array[Vector4] = [
		Vector4(0.0, 0.0, 0.0, 5.2),
		Vector4(-4.2, -0.6, 0.8, 3.8),
		Vector4(4.5, -0.5, -0.5, 4.1),
		Vector4(1.4, 1.5, -0.9, 3.4),
	]

	for c: Vector4 in positions:
		var cluster := Node3D.new()
		cluster.position = Vector3(c.x, c.y, c.z)
		var s: float = c.w
		for p: Vector4 in puffs:
			var m := MeshInstance3D.new()
			m.mesh = puff_mesh
			m.material_override = cloud_mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.scale = Vector3(1.25, 0.58, 0.9) * p.w * s
			m.position = Vector3(p.x, p.y, p.z) * s
			cluster.add_child(m)
		_clouds_group.add_child(cluster)


func _build_stars() -> void:
	var count := 360
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count

	var star_quad := SphereMesh.new()
	star_quad.radius = 0.35
	star_quad.height = 0.7
	star_quad.radial_segments = 6
	star_quad.rings = 4
	mm.mesh = star_quad

	var rng := RandomNumberGenerator.new()
	rng.seed = 2025
	for i in range(count):
		var theta := rng.randf() * TAU
		var phi := acos(0.15 + rng.randf() * 0.85)
		var r := 155.0
		var pos := Vector3(
			r * sin(phi) * cos(theta),
			r * cos(phi),
			r * sin(phi) * sin(theta)
		)
		var s := rng.randf_range(0.65, 1.45)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s), pos))

	_stars_mat = StandardMaterial3D.new()
	_stars_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stars_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stars_mat.albedo_color = Color(1.0, 0.96, 0.86, 0.0)
	_stars_mat.disable_fog = true

	_stars_mesh = MultiMeshInstance3D.new()
	_stars_mesh.name = "Stars"
	_stars_mesh.multimesh = mm
	_stars_mesh.material_override = _stars_mat
	_stars_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stars_mesh)


func _build_weather_particles() -> void:
	# Roof collision mask so rain & snow particles disappear on contact with completed cabin roof
	_roof_collider = GPUParticlesCollisionBox3D.new()
	_roof_collider.name = "CabinRoofPrecipMask"
	_roof_collider.size = Vector3(7.5, 1.6, 6.3)
	_roof_collider.position = Vector3(0.0, 3.6, 0.0)
	_roof_collider.cull_mask = 0xFFFFFFFF
	add_child(_roof_collider)

	# 1. Slanted Rain GPUParticles3D
	var rain_proc := ParticleProcessMaterial.new()
	rain_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rain_proc.emission_box_extents = Vector3(24.0, 1.5, 24.0)
	rain_proc.direction = Vector3(0.18, -1.0, 0.12).normalized()
	rain_proc.spread = 2.5
	rain_proc.initial_velocity_min = 17.0
	rain_proc.initial_velocity_max = 22.0
	rain_proc.gravity = Vector3(1.8, -12.0, 1.2)
	rain_proc.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT

	var rain_mesh := BoxMesh.new()
	rain_mesh.size = Vector3(0.018, 0.72, 0.018)
	var rain_mat := StandardMaterial3D.new()
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.albedo_color = Color(0.83, 0.91, 0.98, 0.42)
	rain_mesh.material = rain_mat

	var is_web := OS.has_feature("web")
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "RainParticles"
	_rain_particles.amount = 360 if is_web else 2200
	_rain_particles.lifetime = 1.45
	_rain_particles.preprocess = 1.2
	_rain_particles.visibility_aabb = AABB(Vector3(-32, -26, -32), Vector3(64, 34, 64))
	_rain_particles.process_material = rain_proc
	_rain_particles.draw_pass_1 = rain_mesh
	_rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain_particles.emitting = false
	add_child(_rain_particles)

	# 2. Gentle Snowfall GPUParticles3D
	var soft_tex := ProceduralTextures.create_soft_circle_texture(32)
	var snow_proc := ParticleProcessMaterial.new()
	snow_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	snow_proc.emission_box_extents = Vector3(24.0, 2.0, 24.0)
	snow_proc.direction = Vector3(0.15, -1.0, 0.08).normalized()
	snow_proc.spread = 18.0
	snow_proc.initial_velocity_min = 1.4
	snow_proc.initial_velocity_max = 2.6
	snow_proc.gravity = Vector3(0.25, -0.45, 0.15)
	snow_proc.turbulence_enabled = true
	snow_proc.turbulence_noise_strength = 1.4
	snow_proc.turbulence_noise_scale = 3.5
	snow_proc.scale_min = 0.65
	snow_proc.scale_max = 1.35
	snow_proc.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT

	var snow_mesh := QuadMesh.new()
	snow_mesh.size = Vector2(0.16, 0.16)
	var snow_mat := StandardMaterial3D.new()
	snow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	snow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	snow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	snow_mat.albedo_texture = soft_tex
	snow_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.9)
	snow_mesh.material = snow_mat

	_snow_particles = GPUParticles3D.new()
	_snow_particles.name = "SnowParticles"
	_snow_particles.amount = 280 if is_web else 1800
	_snow_particles.lifetime = 8.5
	_snow_particles.preprocess = 4.0
	_snow_particles.visibility_aabb = AABB(Vector3(-32, -26, -32), Vector3(64, 34, 64))
	_snow_particles.process_material = snow_proc
	_snow_particles.draw_pass_1 = snow_mesh
	_snow_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow_particles.emitting = false
	add_child(_snow_particles)

	# 3. Warm golden fireflies / sunlight motes
	var ff_proc := ParticleProcessMaterial.new()
	ff_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ff_proc.emission_box_extents = Vector3(20.0, 2.2, 20.0)
	ff_proc.gravity = Vector3.ZERO
	ff_proc.initial_velocity_min = 0.1
	ff_proc.initial_velocity_max = 0.35
	ff_proc.turbulence_enabled = true
	ff_proc.turbulence_noise_strength = 0.85
	ff_proc.turbulence_noise_scale = 2.0

	var ff_mesh := QuadMesh.new()
	ff_mesh.size = Vector2(0.18, 0.18)
	var ff_mat := StandardMaterial3D.new()
	ff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ff_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	ff_mat.albedo_texture = soft_tex
	ff_mat.albedo_color = Color(1.0, 0.90, 0.58, 0.68)
	ff_mesh.material = ff_mat

	_firefly_particles = GPUParticles3D.new()
	_firefly_particles.name = "FireflyParticles"
	_firefly_particles.amount = 90
	_firefly_particles.lifetime = 6.0
	_firefly_particles.preprocess = 3.0
	_firefly_particles.position = Vector3(0.0, 2.2, 0.0)
	_firefly_particles.visibility_aabb = AABB(Vector3(-28, -4, -28), Vector3(56, 10, 56))
	_firefly_particles.process_material = ff_proc
	_firefly_particles.draw_pass_1 = ff_mesh
	_firefly_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_firefly_particles.emitting = true
	add_child(_firefly_particles)


func set_biome(biome: Dictionary, apply_defaults: bool = false) -> void:
	_biome = biome
	if apply_defaults:
		weather = biome.get("default_weather", "clear")
		time_of_day = float(biome.get("default_time_of_day", 0.42))


func set_weather(new_weather: String) -> void:
	if BiomeConfig.is_valid_weather(new_weather):
		weather = new_weather


func set_roof_collider_pos(cabin_world_pos: Vector3, cabin_yaw: float = 0.0) -> void:
	_roof_base_pos = cabin_world_pos
	_roof_yaw = cabin_yaw
	if _roof_collider:
		_roof_collider.position = cabin_world_pos + Vector3(0.0, 3.6, 0.0)
		_roof_collider.rotation.y = cabin_yaw


func cycle_weather() -> String:
	var idx := BiomeConfig.WEATHER_ORDER.find(weather)
	if idx < 0:
		idx = 0
	weather = BiomeConfig.WEATHER_ORDER[(idx + 1) % BiomeConfig.WEATHER_ORDER.size()]
	return weather


func is_night() -> bool:
	return time_of_day < 0.23 or time_of_day > 0.77


func get_night_factor() -> float:
	var raw := cos(time_of_day * TAU)
	return clampf((raw + 0.16) / 0.64, 0.0, 1.0)


func toggle_day_night() -> bool:
	if is_night():
		time_of_day = 0.42
	else:
		time_of_day = 0.91
	return is_night()


func get_time_label() -> String:
	var total_hours := time_of_day * 24.0
	var hours := int(floor(total_hours)) % 24
	var mins := int(floor((total_hours - floor(total_hours)) * 60.0))
	var period := "星夜" if is_night() else "晴昼"
	var biome_name: String = _biome.get("name", "晴雨湖畔")
	return "%s · %s %02d:%02d · %s" % [biome_name, period, hours, mins, BiomeConfig.get_weather_label(weather)]


func get_sun_direction() -> Vector3:
	return _sun_direction


func get_sky_horizon_color() -> Color:
	return _current_sky_horizon


func update_weather(dt: float, player_pos: Vector3, has_roof: bool) -> void:
	time_of_day = fposmod(time_of_day + dt / DAY_DURATION_SECONDS, 1.0)

	var night_factor := get_night_factor()
	var angle := (time_of_day - 0.25) * TAU
	var sun_height := sin(angle)
	var night_now := night_factor > 0.55

	var elev := maxf(0.32, -sun_height * 0.7 + 0.28) if night_now else maxf(0.24, sun_height)
	var orbit_pos := Vector3(cos(angle) * 44.0, elev * 46.0, -26.0)
	_sun_direction = orbit_pos.normalized()

	sun_light.position = orbit_pos
	sun_light.look_at(Vector3.ZERO, Vector3.UP)
	_celestial_disc.position = Vector3(orbit_pos.x * 2.2, orbit_pos.y * 2.2, orbit_pos.z * 2.4)
	_celestial_mat.albedo_color = Color.hex(0xe6f0ffff) if night_now else Color.hex(0xfff5d4ff)

	var pal: Dictionary = _biome["palette"]
	var twilight := exp(-pow((night_factor - 0.5) * 4.0, 2.0))

	var top_col: Color = (pal["day_sky_top"] as Color).lerp(pal["night_sky_top"], night_factor)
	var horizon_col: Color = (pal["day_sky_horizon"] as Color).lerp(pal["night_sky_horizon"], night_factor)

	if twilight > 0.05:
		horizon_col = horizon_col.lerp(Color.hex(0xf7b98bff), twilight * 0.45)

	if weather == "rain":
		var tint := Color.hex(0x2a3b52ff) if night_now else Color.hex(0x9cb4c7ff)
		top_col = top_col.lerp(tint, 0.36)
		horizon_col = horizon_col.lerp(tint, 0.28)
	elif weather == "snow":
		var tint := Color.hex(0x354d6eff) if night_now else Color.hex(0xdce9f5ff)
		top_col = top_col.lerp(tint, 0.26)
		horizon_col = horizon_col.lerp(tint, 0.24)
	elif weather == "mist":
		var tint := Color.hex(0x2d4261ff) if night_now else Color.hex(0xf4eadbff)
		horizon_col = horizon_col.lerp(tint, 0.35)

	if _use_hdri and pano_sky_mat != null:
		var want_night := night_factor >= 0.56
		if want_night != _hdri_showing_night:
			_hdri_showing_night = want_night
			var target_tex: Texture2D = _night_hdri if (want_night and _night_hdri != null) else _day_hdri
			if target_tex != null:
				pano_sky_mat.panorama = target_tex
		var weather_sky_dim := 0.72 if weather == "rain" else (0.84 if weather == "snow" else (0.80 if weather == "mist" else 1.0))
		# Smooth twilight dip across the day/night HDRI swap so transitions feel natural
		var twilight_dip := 1.0 - twilight * 0.38
		var bg_energy := lerpf(0.95, 0.36, night_factor) * weather_sky_dim * twilight_dip
		env.background_energy_multiplier = bg_energy
		pano_sky_mat.energy_multiplier = lerpf(1.0, 0.85, night_factor)
	elif sky_mat != null:
		sky_mat.sky_top_color = top_col
		sky_mat.sky_horizon_color = horizon_col
		sky_mat.ground_horizon_color = horizon_col.darkened(0.12)
		sky_mat.ground_bottom_color = top_col.darkened(0.55)
	_current_sky_horizon = horizon_col

	var fog_col: Color = (pal["fog_day"] as Color).lerp(pal["fog_night"], night_factor).lerp(horizon_col, 0.45)
	if night_now:
		fog_col = fog_col.darkened(0.45)
	_current_fog_color = fog_col
	env.fog_light_color = fog_col

	var base_fog := 0.0068
	var vol_fog := 0.0075
	match weather:
		"mist":
			base_fog = 0.0145
			vol_fog = 0.020
		"rain":
			base_fog = 0.0118
			vol_fog = 0.014
		"snow":
			base_fog = 0.0105
			vol_fog = 0.012

	env.fog_density = base_fog * lerpf(1.0, 1.15, night_factor)
	env.volumetric_fog_density = vol_fog * lerpf(1.0, 1.2, night_factor)
	env.volumetric_fog_albedo = fog_col.lightened(0.05)
	env.volumetric_fog_emission = fog_col * (0.02 if night_now else 0.12)

	# High-contrast warm/cool lighting rig: deep dark night shadows so cabin & campfire glow pop
	var sun_col := DAY_SUN_COLOR.lerp(MOON_COLOR, night_factor).lerp(DUSK_SUN_COLOR, twilight * 0.55)
	sun_light.light_color = sun_col

	var weather_sun_scale := 0.72 if weather == "rain" else (0.86 if weather == "snow" else 1.0)
	sun_light.light_energy = lerpf(1.82, 0.18, night_factor) * weather_sun_scale
	env.ambient_light_energy = lerpf(0.78, 0.13, night_factor) * lerpf(1.0, 0.85, 1.0 - weather_sun_scale)
	env.ambient_light_sky_contribution = lerpf(0.75, 0.55, night_factor)

	# Hide low-poly sphere clouds & dot stars when realistic HDRI sky is active
	if _use_hdri:
		_clouds_group.visible = false
		_stars_mesh.visible = false
		_celestial_disc.visible = false
	else:
		_clouds_group.rotation.y += dt * 0.006
		_clouds_group.visible = night_factor < 0.85
		var star_alpha := clampf((night_factor - 0.35) * 1.4, 0.0, 0.88)
		_stars_mat.albedo_color = Color(1.0, 0.96, 0.86, star_alpha)
		_stars_mesh.visible = star_alpha > 0.02
		_celestial_disc.visible = true

	# Follow player with precipitation emitters
	var emitter_pos := Vector3(player_pos.x, player_pos.y + 16.0, player_pos.z)
	_rain_particles.position = emitter_pos
	_snow_particles.position = emitter_pos

	# Enable roof mask only when cabin has roof (stage >= 1), following cabin position & yaw
	_roof_collider.visible = has_roof
	_roof_collider.position = (_roof_base_pos + Vector3(0.0, 3.6, 0.0)) if has_roof else Vector3(0.0, -80.0, 0.0)
	_roof_collider.rotation.y = _roof_yaw

	_rain_particles.emitting = weather == "rain"
	_snow_particles.emitting = weather == "snow"
