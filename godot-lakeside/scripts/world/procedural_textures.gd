class_name ProceduralTextures
extends RefCounted

static var _cache: Dictionary = {}


static func get_bundle() -> Dictionary:
	if not _cache.is_empty():
		return _cache

	var planks := _build_wood_planks(
		Color.html("#a87c52"),
		Color.html("#5b3c22"),
		Color.html("#4c321c"),
		7,
		101
	)
	var floor_planks := _build_wood_planks(
		Color.html("#b98c5f"),
		Color.html("#6b472a"),
		Color.html("#593b22"),
		8,
		202
	)
	var shingles := _build_roof_shingles(312)
	var stone := _build_stone_wall(719)
	var bark := _build_bark(991)
	var ground := _build_ground_detail(555)
	var ground_normal := _build_ground_normal(555)

	_cache = {
		"wood_planks": planks["albedo"],
		"wood_planks_normal": planks["normal"],
		"wood_floor": floor_planks["albedo"],
		"wood_floor_normal": floor_planks["normal"],
		"roof_shingles": shingles["albedo"],
		"roof_shingles_normal": shingles["normal"],
		"stone_wall": stone["albedo"],
		"stone_wall_normal": stone["normal"],
		"bark": bark["albedo"],
		"bark_normal": bark["normal"],
		"ground_detail": ground,
		"ground_normal": ground_normal,
	}
	return _cache


static func _tex_res(desktop_res: int, web_res: int) -> int:
	return web_res if OS.has_feature("web") else desktop_res


static func make_material(
	albedo_key: String,
	tint: Color = Color.WHITE,
	roughness: float = 0.85,
	metallic: float = 0.0,
	uv_scale: Vector3 = Vector3(2.0, 2.0, 2.0),
	normal_key: String = "",
	normal_scale: float = 0.65,
	triplanar: bool = false
) -> StandardMaterial3D:
	var bundle := get_bundle()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if bundle.has(albedo_key):
		mat.albedo_texture = bundle[albedo_key]
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if normal_key != "" and bundle.has(normal_key):
		mat.normal_enabled = true
		mat.normal_texture = bundle[normal_key]
		mat.normal_scale = normal_scale
	return mat


static func create_soft_circle_texture(size: int = 32) -> ImageTexture:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var half := size * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.1, 1.0, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)


static func _build_wood_planks(
	base_col: Color,
	grain_col: Color,
	seam_col: Color,
	planks_count: int,
	seed_val: int
) -> Dictionary:
	var size := _tex_res(512, 256)
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var height_img := Image.create_empty(size, size, false, Image.FORMAT_RF)

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.026 if size >= 512 else 0.045
	noise.fractal_octaves = 4

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var plank_h := float(size) / float(planks_count)
	var plank_shades: Array[float] = []
	var plank_joints: Array[int] = []
	for i in range(planks_count):
		plank_shades.append(rng.randf_range(-0.06, 0.06))
		plank_joints.append(((i * 97 + 40) % (size - 40)) + 20)

	for y in range(size):
		var plank_idx := mini(planks_count - 1, int(float(y) / plank_h))
		var local_y := float(y) - float(plank_idx) * plank_h
		var is_h_seam := local_y < 2.2
		var joint_x := plank_joints[plank_idx]
		var shade := plank_shades[plank_idx]

		for x in range(size):
			var is_v_seam := absi(x - joint_x) <= 1
			if is_h_seam or is_v_seam:
				img.set_pixel(x, y, seam_col)
				height_img.set_pixel(x, y, Color(0.12, 0.12, 0.12, 1.0))
				continue

			# Stretched horizontal wood grain via FastNoiseLite
			var g := noise.get_noise_2d(float(x) * 0.22, float(y) * 2.6)
			var grain_t := clampf((g + 1.0) * 0.5, 0.0, 1.0)
			var c := base_col.lerp(grain_col, grain_t * 0.34)
			c = Color(
				clampf(c.r + shade, 0.0, 1.0),
				clampf(c.g + shade * 0.85, 0.0, 1.0),
				clampf(c.b + shade * 0.65, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, c)
			var h := 0.58 + grain_t * 0.25
			height_img.set_pixel(x, y, Color(h, h, h, 1.0))

	img.generate_mipmaps()
	height_img.bump_map_to_normal_map(2.2)
	height_img.generate_mipmaps()

	return {
		"albedo": ImageTexture.create_from_image(img),
		"normal": ImageTexture.create_from_image(height_img),
	}


static func _build_roof_shingles(seed_val: int) -> Dictionary:
	var size := 256
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var height_img := Image.create_empty(size, size, false, Image.FORMAT_RF)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var rows := 8
	var cols := 6
	var rh := float(size) / float(rows)
	var cw := float(size) / float(cols)

	var tile_tones: Array[float] = []
	for _i in range(rows * (cols + 2)):
		tile_tones.append(rng.randf_range(0.28, 0.40))

	for y in range(size):
		var r := mini(rows - 1, int(float(y) / rh))
		var ly := float(y) - float(r) * rh
		var offset_x := (r % 2) * (cw * 0.5)

		for x in range(size):
			var shifted_x := fposmod(float(x) + offset_x, float(size))
			var c := int(shifted_x / cw)
			var lx := shifted_x - float(c) * cw

			var is_bottom_lip := ly >= rh - 3.0
			var is_gap := lx < 1.5 or ly < 1.2
			var tone := tile_tones[(r * (cols + 2) + c) % tile_tones.size()]

			if is_bottom_lip or is_gap:
				img.set_pixel(x, y, Color(0.14, 0.11, 0.09, 1.0))
				height_img.set_pixel(x, y, Color(0.18, 0.18, 0.18, 1.0))
			else:
				var col := Color(tone + 0.055, tone + 0.01, tone - 0.015, 1.0)
				img.set_pixel(x, y, col)
				var h := 0.45 + (ly / rh) * 0.42
				height_img.set_pixel(x, y, Color(h, h, h, 1.0))

	img.generate_mipmaps()
	height_img.bump_map_to_normal_map(2.8)
	height_img.generate_mipmaps()

	return {
		"albedo": ImageTexture.create_from_image(img),
		"normal": ImageTexture.create_from_image(height_img),
	}


static func _build_stone_wall(seed_val: int) -> Dictionary:
	var size := _tex_res(512, 256)
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var height_img := Image.create_empty(size, size, false, Image.FORMAT_RF)

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.018 if size >= 512 else 0.032
	noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB

	var grain := FastNoiseLite.new()
	grain.seed = seed_val + 17
	grain.frequency = 0.055 if size >= 512 else 0.09
	grain.fractal_octaves = 4

	var mortar := Color.html("#8b877f")
	for y in range(size):
		for x in range(size):
			var edge := clampf(noise.get_noise_2d(float(x), float(y)) + 0.65, 0.0, 1.0)
			var g := grain.get_noise_2d(float(x), float(y)) * 0.08
			if edge < 0.18:
				img.set_pixel(x, y, mortar)
				height_img.set_pixel(x, y, Color(0.18, 0.18, 0.18, 1.0))
			else:
				var v := clampf(0.56 + g + edge * 0.14, 0.0, 1.0)
				img.set_pixel(x, y, Color(v * 1.02, v, v * 0.96, 1.0))
				var h := clampf(0.55 + edge * 0.4, 0.0, 1.0)
				height_img.set_pixel(x, y, Color(h, h, h, 1.0))

	img.generate_mipmaps()
	height_img.bump_map_to_normal_map(3.2)
	height_img.generate_mipmaps()

	return {
		"albedo": ImageTexture.create_from_image(img),
		"normal": ImageTexture.create_from_image(height_img),
	}


static func _build_bark(seed_val: int) -> Dictionary:
	var size := 128
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var height_img := Image.create_empty(size, size, false, Image.FORMAT_RF)

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.09

	var base := Color.html("#6c503a")
	var dark := Color.html("#3a2617")
	var light := Color.html("#96785c")

	for y in range(size):
		for x in range(size):
			var n := noise.get_noise_2d(float(x) * 2.4, float(y) * 0.25)
			var t := clampf((n + 1.0) * 0.5, 0.0, 1.0)
			var col := dark.lerp(base, clampf(t * 1.4, 0.0, 1.0))
			if t > 0.65:
				col = col.lerp(light, (t - 0.65) * 0.9)
			img.set_pixel(x, y, col)
			height_img.set_pixel(x, y, Color(t, t, t, 1.0))

	img.generate_mipmaps()
	height_img.bump_map_to_normal_map(2.5)
	height_img.generate_mipmaps()

	return {
		"albedo": ImageTexture.create_from_image(img),
		"normal": ImageTexture.create_from_image(height_img),
	}


static func _build_ground_detail(seed_val: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.055
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.55

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.80, 0.80, 0.78, 1.0), Color(0.93, 0.93, 0.91, 1.0), Color(1.0, 1.0, 0.98, 1.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])

	var res := _tex_res(512, 256)
	var tex := NoiseTexture2D.new()
	tex.width = res
	tex.height = res
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	return tex


static func _build_ground_normal(seed_val: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val + 31
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.075
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.58

	var res := _tex_res(512, 256)
	var tex := NoiseTexture2D.new()
	tex.width = res
	tex.height = res
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 4.2
	tex.noise = noise
	return tex
