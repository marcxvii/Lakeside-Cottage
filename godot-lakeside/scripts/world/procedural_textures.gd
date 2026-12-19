class_name ProceduralTextures
extends RefCounted

static var _cache: Dictionary = {}
static var _util_cache: Dictionary = {}

const PBR_PATHS: Dictionary = {
	"wood_planks": "res://assets/textures/wood_planks/albedo.jpg",
	"wood_planks_normal": "res://assets/textures/wood_planks/nor_gl.jpg",
	"wood_planks_rough": "res://assets/textures/wood_planks/rough.jpg",
	"roof_shingles": "res://assets/textures/roof/albedo.jpg",
	"roof_shingles_normal": "res://assets/textures/roof/nor_gl.jpg",
	"roof_shingles_rough": "res://assets/textures/roof/rough.jpg",
	"ground_detail": "res://assets/textures/ground_grass/albedo.jpg",
	"ground_normal": "res://assets/textures/ground_grass/nor_gl.jpg",
	"ground_rough": "res://assets/textures/ground_grass/rough.jpg",
	"stone_wall": "res://assets/textures/rock/albedo.jpg",
	"stone_wall_normal": "res://assets/textures/rock/nor_gl.jpg",
	"stone_wall_rough": "res://assets/textures/rock/rough.jpg",
	"bark": "res://assets/textures/bark/albedo.jpg",
	"bark_normal": "res://assets/textures/bark/nor_gl.jpg",
	"bark_rough": "res://assets/textures/bark/rough.jpg",
	"asphalt": "res://assets/textures/asphalt/albedo.jpg",
	"asphalt_normal": "res://assets/textures/asphalt/nor_gl.jpg",
	"asphalt_rough": "res://assets/textures/asphalt/rough.jpg",
	"concrete": "res://assets/textures/concrete/albedo.jpg",
	"concrete_normal": "res://assets/textures/concrete/nor_gl.jpg",
	"concrete_rough": "res://assets/textures/concrete/rough.jpg",
	"brick": "res://assets/textures/brick/albedo.jpg",
	"brick_normal": "res://assets/textures/brick/nor_gl.jpg",
	"brick_rough": "res://assets/textures/brick/rough.jpg",
	"snow": "res://assets/textures/snow/albedo.jpg",
	"snow_normal": "res://assets/textures/snow/nor_gl.jpg",
	"snow_rough": "res://assets/textures/snow/rough.jpg",
	"marble": "res://assets/textures/marble/albedo.jpg",
	"marble_normal": "res://assets/textures/marble/nor_gl.jpg",
	"marble_rough": "res://assets/textures/marble/rough.jpg",
	"parquet": "res://assets/textures/parquet/albedo.jpg",
	"parquet_normal": "res://assets/textures/parquet/nor_gl.jpg",
	"parquet_rough": "res://assets/textures/parquet/rough.jpg",
	"plaster": "res://assets/textures/plaster/albedo.jpg",
	"plaster_normal": "res://assets/textures/plaster/nor_gl.jpg",
	"plaster_rough": "res://assets/textures/plaster/rough.jpg",
	"tiles": "res://assets/textures/tiles/albedo.jpg",
	"tiles_normal": "res://assets/textures/tiles/nor_gl.jpg",
	"tiles_rough": "res://assets/textures/tiles/rough.jpg",
	"fabric": "res://assets/textures/fabric/albedo.jpg",
	"fabric_normal": "res://assets/textures/fabric/nor_gl.jpg",
	"fabric_rough": "res://assets/textures/fabric/rough.jpg",
	"brushed_metal": "res://assets/textures/brushed_metal/albedo.jpg",
	"brushed_metal_normal": "res://assets/textures/brushed_metal/nor_gl.jpg",
	"brushed_metal_rough": "res://assets/textures/brushed_metal/rough.jpg",
	"woven_rug": "res://assets/textures/woven_rug/albedo.jpg",
	"woven_rug_normal": "res://assets/textures/woven_rug/nor_gl.jpg",
	"woven_rug_rough": "res://assets/textures/woven_rug/rough.jpg",
	# v0.28 terrain splat layers
	"terrain_grass": "res://assets/textures/terrain_grass/albedo.jpg",
	"terrain_grass_normal": "res://assets/textures/terrain_grass/nor_gl.jpg",
	"terrain_grass_rough": "res://assets/textures/terrain_grass/rough.jpg",
	"terrain_grass_height": "res://assets/textures/terrain_grass/height.jpg",
	"terrain_dirt": "res://assets/textures/terrain_dirt/albedo.jpg",
	"terrain_dirt_normal": "res://assets/textures/terrain_dirt/nor_gl.jpg",
	"terrain_dirt_rough": "res://assets/textures/terrain_dirt/rough.jpg",
	"terrain_dirt_height": "res://assets/textures/terrain_dirt/height.jpg",
	"terrain_sand": "res://assets/textures/terrain_sand/albedo.jpg",
	"terrain_sand_normal": "res://assets/textures/terrain_sand/nor_gl.jpg",
	"terrain_sand_rough": "res://assets/textures/terrain_sand/rough.jpg",
	"terrain_sand_height": "res://assets/textures/terrain_sand/height.jpg",
	"terrain_leaves": "res://assets/textures/terrain_leaves/albedo.jpg",
	"terrain_leaves_normal": "res://assets/textures/terrain_leaves/nor_gl.jpg",
	"terrain_leaves_rough": "res://assets/textures/terrain_leaves/rough.jpg",
	"terrain_leaves_height": "res://assets/textures/terrain_leaves/height.jpg",
}


static func _load_pbr_texture(path: String) -> Texture2D:
	# Web / mobile PWA excludes heavy desktop PBR maps and uses lightweight procedural PBR for instant initial load
	if OS.has_feature("web"):
		return null
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	return null


static func get_bundle() -> Dictionary:
	if not _cache.is_empty():
		return _cache

	# Load real CC0 Poly Haven PBR sets first, falling back to procedural PBR if any file is absent
	var real_wood := _load_pbr_texture(PBR_PATHS["wood_planks"])
	var real_wood_nor := _load_pbr_texture(PBR_PATHS["wood_planks_normal"])
	var real_wood_rough := _load_pbr_texture(PBR_PATHS["wood_planks_rough"])

	var real_roof := _load_pbr_texture(PBR_PATHS["roof_shingles"])
	var real_roof_nor := _load_pbr_texture(PBR_PATHS["roof_shingles_normal"])
	var real_roof_rough := _load_pbr_texture(PBR_PATHS["roof_shingles_rough"])

	var real_ground := _load_pbr_texture(PBR_PATHS["ground_detail"])
	var real_ground_nor := _load_pbr_texture(PBR_PATHS["ground_normal"])
	var real_ground_rough := _load_pbr_texture(PBR_PATHS["ground_rough"])

	var real_stone := _load_pbr_texture(PBR_PATHS["stone_wall"])
	var real_stone_nor := _load_pbr_texture(PBR_PATHS["stone_wall_normal"])
	var real_stone_rough := _load_pbr_texture(PBR_PATHS["stone_wall_rough"])

	var real_bark := _load_pbr_texture(PBR_PATHS["bark"])
	var real_bark_nor := _load_pbr_texture(PBR_PATHS["bark_normal"])
	var real_bark_rough := _load_pbr_texture(PBR_PATHS["bark_rough"])

	var real_asphalt := _load_pbr_texture(PBR_PATHS["asphalt"])
	var real_asphalt_nor := _load_pbr_texture(PBR_PATHS["asphalt_normal"])
	var real_asphalt_rough := _load_pbr_texture(PBR_PATHS["asphalt_rough"])

	var real_concrete := _load_pbr_texture(PBR_PATHS["concrete"])
	var real_concrete_nor := _load_pbr_texture(PBR_PATHS["concrete_normal"])
	var real_concrete_rough := _load_pbr_texture(PBR_PATHS["concrete_rough"])

	var real_brick := _load_pbr_texture(PBR_PATHS["brick"])
	var real_brick_nor := _load_pbr_texture(PBR_PATHS["brick_normal"])
	var real_brick_rough := _load_pbr_texture(PBR_PATHS["brick_rough"])

	var real_snow := _load_pbr_texture(PBR_PATHS["snow"])
	var real_snow_nor := _load_pbr_texture(PBR_PATHS["snow_normal"])
	var real_snow_rough := _load_pbr_texture(PBR_PATHS["snow_rough"])

	var planks := {} if (real_wood != null and real_wood_nor != null) else _build_wood_planks(
		Color.html("#a87c52"),
		Color.html("#5b3c22"),
		Color.html("#4c321c"),
		7,
		101
	)
	var floor_planks := {} if (real_wood != null and real_wood_nor != null) else _build_wood_planks(
		Color.html("#b98c5f"),
		Color.html("#6b472a"),
		Color.html("#593b22"),
		8,
		202
	)
	var shingles := {} if (real_roof != null and real_roof_nor != null) else _build_roof_shingles(312)
	var stone := {} if (real_stone != null and real_stone_nor != null) else _build_stone_wall(719)
	var bark := {} if (real_bark != null and real_bark_nor != null) else _build_bark(991)
	var ground: Texture2D = real_ground if real_ground != null else _build_ground_detail(555)
	var ground_normal: Texture2D = real_ground_nor if real_ground_nor != null else _build_ground_normal(555)

	_cache = {
		"wood_planks": real_wood if real_wood != null else planks["albedo"],
		"wood_planks_normal": real_wood_nor if real_wood_nor != null else planks["normal"],
		"wood_floor": real_wood if real_wood != null else floor_planks["albedo"],
		"wood_floor_normal": real_wood_nor if real_wood_nor != null else floor_planks["normal"],
		"roof_shingles": real_roof if real_roof != null else shingles["albedo"],
		"roof_shingles_normal": real_roof_nor if real_roof_nor != null else shingles["normal"],
		"stone_wall": real_stone if real_stone != null else stone["albedo"],
		"stone_wall_normal": real_stone_nor if real_stone_nor != null else stone["normal"],
		"bark": real_bark if real_bark != null else bark["albedo"],
		"bark_normal": real_bark_nor if real_bark_nor != null else bark["normal"],
		"ground_detail": ground,
		"ground_normal": ground_normal,
	}
	if real_wood_rough != null:
		_cache["wood_planks_rough"] = real_wood_rough
		_cache["wood_floor_rough"] = real_wood_rough
	if real_roof_rough != null:
		_cache["roof_shingles_rough"] = real_roof_rough
	if real_stone_rough != null:
		_cache["stone_wall_rough"] = real_stone_rough
	if real_bark_rough != null:
		_cache["bark_rough"] = real_bark_rough
	if real_ground_rough != null:
		_cache["ground_rough"] = real_ground_rough

	_cache["asphalt"] = real_asphalt if real_asphalt != null else _cache["stone_wall"]
	_cache["asphalt_normal"] = real_asphalt_nor if real_asphalt_nor != null else _cache["stone_wall_normal"]
	if real_asphalt_rough != null:
		_cache["asphalt_rough"] = real_asphalt_rough

	_cache["concrete"] = real_concrete if real_concrete != null else _cache["stone_wall"]
	_cache["concrete_normal"] = real_concrete_nor if real_concrete_nor != null else _cache["stone_wall_normal"]
	if real_concrete_rough != null:
		_cache["concrete_rough"] = real_concrete_rough

	_cache["brick"] = real_brick if real_brick != null else _cache["stone_wall"]
	_cache["brick_normal"] = real_brick_nor if real_brick_nor != null else _cache["stone_wall_normal"]
	if real_brick_rough != null:
		_cache["brick_rough"] = real_brick_rough

	_cache["snow"] = real_snow if real_snow != null else _cache["ground_detail"]
	_cache["snow_normal"] = real_snow_nor if real_snow_nor != null else _cache["ground_normal"]
	if real_snow_rough != null:
		_cache["snow_rough"] = real_snow_rough

	var luxury_sets: Array[Dictionary] = [
		{"key": "marble", "fallback": "concrete"},
		{"key": "parquet", "fallback": "wood_floor"},
		{"key": "plaster", "fallback": "concrete"},
		{"key": "tiles", "fallback": "concrete"},
		{"key": "fabric", "fallback": ""},
		{"key": "brushed_metal", "fallback": "concrete"},
		{"key": "woven_rug", "fallback": "fabric"},
		{"key": "terrain_grass", "fallback": "ground_detail"},
		{"key": "terrain_dirt", "fallback": "ground_detail"},
		{"key": "terrain_sand", "fallback": "ground_detail"},
		{"key": "terrain_leaves", "fallback": "ground_detail"},
	]
	for item: Dictionary in luxury_sets:
		var k: String = str(item["key"])
		var fb: String = str(item["fallback"])
		var tex_a := _load_pbr_texture(PBR_PATHS[k])
		var tex_n := _load_pbr_texture(PBR_PATHS[k + "_normal"])
		var tex_r := _load_pbr_texture(PBR_PATHS[k + "_rough"])
		var fb_tex: Texture2D = _cache.get(fb, _cache["ground_detail"])
		var fb_nor: Texture2D = _cache.get(fb + "_normal", _cache["ground_normal"])
		var fb_rgh: Texture2D = _cache.get(fb + "_rough", _cache["ground_rough"])
		if tex_a != null:
			_cache[k] = tex_a
		elif not fb.is_empty():
			_cache[k] = fb_tex
		if tex_n != null:
			_cache[k + "_normal"] = tex_n
		elif not fb.is_empty():
			_cache[k + "_normal"] = fb_nor
		if tex_r != null:
			_cache[k + "_rough"] = tex_r
		elif not fb.is_empty():
			_cache[k + "_rough"] = fb_rgh
		var tex_h := _load_pbr_texture(PBR_PATHS.get(k + "_height", ""))
		if tex_h != null:
			_cache[k + "_height"] = tex_h
		elif not fb.is_empty():
			_cache[k + "_height"] = fb_tex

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
	normal_scale: float = 0.75,
	triplanar: bool = false,
	rough_key: String = ""
) -> StandardMaterial3D:
	var bundle := get_bundle()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if bundle.has(albedo_key):
		mat.albedo_texture = bundle[albedo_key]
	mat.metallic = metallic
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.uv1_triplanar_sharpness = 2.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var eff_normal_key := normal_key if normal_key != "" else (albedo_key + "_normal")
	if bundle.has(eff_normal_key):
		mat.normal_enabled = true
		mat.normal_texture = bundle[eff_normal_key]
		mat.normal_scale = normal_scale

	var eff_rough_key := rough_key if rough_key != "" else (albedo_key + "_rough")
	if bundle.has(eff_rough_key):
		mat.roughness_texture = bundle[eff_rough_key]
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.roughness = clampf(roughness * 1.12, 0.55, 1.0)
	else:
		mat.roughness = roughness
	return mat


static func create_soft_circle_texture(size: int = 32) -> ImageTexture:
	var key := "_soft_circle_%d" % size
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var half := size * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.1, 1.0, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex


## Organic billowing smoke wisp texture with multi-octave noise & soft radial edge falloff
static func create_smoke_wisp_texture(size: int = 128) -> ImageTexture:
	var key := "_smoke_wisp_%d" % size
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var n1 := FastNoiseLite.new()
	n1.seed = 4073
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n1.frequency = 0.036
	n1.fractal_octaves = 4
	n1.fractal_gain = 0.55

	var n2 := FastNoiseLite.new()
	n2.seed = 8129
	n2.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n2.frequency = 0.075
	n2.fractal_octaves = 3

	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var dist := sqrt(dx * dx + dy * dy)
			var radial := clampf(1.0 - smoothstep(0.16, 0.96, dist), 0.0, 1.0)
			var fbm := clampf((n1.get_noise_2d(float(x), float(y)) + 1.0) * 0.5, 0.0, 1.0)
			var detail := clampf((n2.get_noise_2d(float(x), float(y)) + 1.0) * 0.5, 0.0, 1.0)
			var wisp := clampf(radial * (0.48 + fbm * 0.55 + detail * 0.22) - 0.14 * dist, 0.0, 1.0)
			var alpha := pow(wisp, 1.45)
			var shade := lerpf(0.84, 1.0, fbm * 0.65 + (1.0 - dist) * 0.35)
			img.set_pixel(x, y, Color(shade, shade, shade * 1.01, alpha))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex


## Procedural high-detail feathered pine bough alpha-cutout texture (central twig + radiating needles)
static func create_pine_bough_texture(size: int = 256) -> ImageTexture:
	var key := "_pine_bough_%d" % size
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var rng := RandomNumberGenerator.new()
	rng.seed = 9411

	var f_size := float(size)

	# Helper closure to paint a soft-edged needle stroke
	var draw_needle := func(x0: float, y0: float, x1: float, y1: float, radius: float, col: Color) -> void:
		var steps := maxi(6, int(Vector2(x1 - x0, y1 - y0).length() * 1.35))
		for s in range(steps + 1):
			var t := float(s) / float(steps)
			var px := lerpf(x0, x1, t)
			var py := lerpf(y0, y1, t)
			var r := radius * (1.0 - t * 0.55)
			var ir := maxi(1, int(ceil(r)))
			var shade := lerpf(0.76, 1.12, t)
			var c := Color(
				clampf(col.r * shade, 0.0, 1.0),
				clampf(col.g * shade, 0.0, 1.0),
				clampf(col.b * shade, 0.0, 1.0),
				1.0
			)
			for oy in range(-ir, ir + 1):
				var iy := int(py) + oy
				if iy < 0 or iy >= size:
					continue
				for ox in range(-ir, ir + 1):
					var ix := int(px) + ox
					if ix < 0 or ix >= size:
						continue
					var d := sqrt(float(ox * ox + oy * oy))
					if d <= r:
						var a := clampf(1.0 - (d / maxf(r, 0.5)) * 0.35, 0.0, 1.0)
						var prev := img.get_pixel(ix, iy)
						if a >= prev.a:
							img.set_pixel(ix, iy, Color(c.r, c.g, c.b, maxf(prev.a, a)))

	# Draw 5 sub-twigs fanning out from base (bottom-center v=1.0 -> tip v=0.06)
	var sub_branches: Array[Vector4] = [
		Vector4(0.50, 0.96, 0.50, 0.06), # main central spine
		Vector4(0.50, 0.80, 0.14, 0.32), # left lower bough
		Vector4(0.50, 0.80, 0.86, 0.32), # right lower bough
		Vector4(0.50, 0.52, 0.20, 0.14), # left upper bough
		Vector4(0.50, 0.52, 0.80, 0.14), # right upper bough
	]

	for b_idx in range(sub_branches.size()):
		var br: Vector4 = sub_branches[b_idx]
		var bx0 := br.x * f_size
		var by0 := br.y * f_size
		var bx1 := br.z * f_size
		var by1 := br.w * f_size
		var b_vec := Vector2(bx1 - bx0, by1 - by0)
		var b_len := b_vec.length()
		var b_dir := b_vec.normalized()
		var b_perp := Vector2(-b_dir.y, b_dir.x)

		# Woody twig core
		draw_needle.call(bx0, by0, bx1, by1, 2.6 if b_idx == 0 else 1.8, Color(0.46, 0.36, 0.25, 1.0))

		# Dense clusters of pine needles along both sides of the twig
		var pairs := 34 if b_idx == 0 else 22
		for p in range(pairs):
			var u := float(p) / float(pairs)
			var origin := Vector2(bx0, by0) + b_dir * (u * b_len)
			var taper := sin(clampf(u, 0.05, 0.98) * PI)
			var n_len := f_size * (0.12 + taper * 0.11) * (1.0 if b_idx == 0 else 0.78)
			for side_sign: float in [-1.0, 1.0]:
				var ang_spread := rng.randf_range(0.45, 0.85)
				var n_dir := (b_dir * (1.0 - ang_spread * 0.45) + b_perp * (side_sign * ang_spread)).normalized()
				var tip := origin + n_dir * (n_len * rng.randf_range(0.75, 1.15))
				var v_tone := rng.randf_range(0.78, 1.05)
				var col := Color(v_tone * 0.86, v_tone, v_tone * 0.82, 1.0)
				draw_needle.call(origin.x, origin.y, tip.x, tip.y, 1.75, col)

	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex


## Procedural realistic wild meadow grass tuft alpha-cutout texture (curved tapered blades)
static func create_grass_blade_texture(size: int = 256) -> ImageTexture:
	var key := "_grass_blades_%d" % size
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var rng := RandomNumberGenerator.new()
	rng.seed = 6217
	var f_size := float(size)

	# A fuller meadow tuft: more slender curved blades fanning from a common root
	var blade_count := 30
	for i in range(blade_count):
		var root_x := f_size * (0.50 + rng.randf_range(-0.30, 0.30))
		var base_x := f_size * (0.10 + float(i) / float(blade_count - 1) * 0.80 + rng.randf_range(-0.03, 0.03))
		var base_y := f_size - 1.0
		var height := f_size * rng.randf_range(0.42, 0.95)
		var lean := f_size * rng.randf_range(-0.26, 0.26)
		var base_w := f_size * rng.randf_range(0.012, 0.024)
		var tone := rng.randf_range(0.72, 1.08)

		var steps := int(height * 1.4)
		for s in range(steps + 1):
			var t := float(s) / float(max(steps, 1))
			var cx := lerpf(root_x, base_x, t) + lean * t * t
			var cy := base_y - height * t
			var half_w := maxf(0.7, base_w * (1.0 - pow(t, 1.15)))
			var iy := int(cy)
			if iy < 0 or iy >= size:
				continue
			var shade := lerpf(0.52, 1.10, t) * tone
			var col := Color(
				clampf(shade * 0.90, 0.0, 1.0),
				clampf(shade, 0.0, 1.0),
				clampf(shade * 0.80, 0.0, 1.0),
				1.0
			)
			var x_start := maxi(0, int(floor(cx - half_w)))
			var x_end := mini(size - 1, int(ceil(cx + half_w)))
			for ix in range(x_start, x_end + 1):
				var edge := absf(float(ix) - cx) / maxf(half_w, 0.5)
				var a := clampf(1.0 - smoothstep(0.65, 1.05, edge), 0.0, 1.0)
				if a > 0.05:
					var prev := img.get_pixel(ix, iy)
					if a >= prev.a:
						img.set_pixel(ix, iy, Color(col.r, col.g, col.b, maxf(prev.a, a)))

	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex


## Procedural tiny meadow wildflower cluster (stems + 5-petal blossoms) alpha-cutout texture
static func create_wildflower_texture(size: int = 256) -> ImageTexture:
	var key := "_wildflowers_%d" % size
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4483
	var fs := float(size)

	var paint := func(cx: float, cy: float, r: float, col: Color) -> void:
		var ir := int(ceil(r))
		for oy in range(-ir, ir + 1):
			for ox in range(-ir, ir + 1):
				var ix := int(cx) + ox
				var iy := int(cy) + oy
				if ix < 0 or ix >= size or iy < 0 or iy >= size:
					continue
				var d := sqrt(float(ox * ox + oy * oy))
				if d <= r:
					var a := clampf(1.0 - d / maxf(r, 0.5) * 0.45, 0.0, 1.0)
					var prev := img.get_pixel(ix, iy)
					if a >= prev.a:
						img.set_pixel(ix, iy, Color(col.r, col.g, col.b, maxf(prev.a, a)))

	var stems := 7
	for i in range(stems):
		var sx := fs * (0.16 + float(i) / float(stems - 1) * 0.68 + rng.randf_range(-0.04, 0.04))
		var sh := fs * rng.randf_range(0.42, 0.86)
		var lean := fs * rng.randf_range(-0.12, 0.12)
		var steps := int(sh * 1.2)
		for s in range(steps + 1):
			var t := float(s) / float(max(steps, 1))
			var cx := sx + lean * t * t
			var cy := fs - 2.0 - sh * t
			paint.call(cx, cy, 1.7, Color(0.34, 0.48, 0.24, 1.0))
		var hx := sx + lean
		var hy := fs - 2.0 - sh
		# Blossom colour: warm white, pale yellow, or soft lavender
		var palette := [Color(0.98, 0.96, 0.88, 1.0), Color(0.98, 0.84, 0.36, 1.0), Color(0.84, 0.74, 0.96, 1.0)]
		var petal: Color = palette[rng.randi_range(0, 2)]
		for p in range(5):
			var ang := float(p) / 5.0 * TAU + rng.randf_range(-0.2, 0.2)
			paint.call(hx + cos(ang) * fs * 0.036, hy + sin(ang) * fs * 0.036, fs * 0.028, petal)
		paint.call(hx, hy, fs * 0.018, Color(0.96, 0.70, 0.18, 1.0))

	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex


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


## Seamless multi-octave normal map for realistic capillary water ripples
static func create_water_normal_texture(seed_val: int = 3101, freq: float = 0.042, bump: float = 5.5) -> NoiseTexture2D:
	var key := "_water_nor_%d_%.3f_%.1f" % [seed_val, freq, bump]
	if _util_cache.has(key):
		return _util_cache[key] as NoiseTexture2D
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.fractal_lacunarity = 2.15
	noise.fractal_gain = 0.52

	var res := _tex_res(256, 128)
	var tex := NoiseTexture2D.new()
	tex.width = res
	tex.height = res
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = bump
	tex.noise = noise
	_util_cache[key] = tex
	return tex


## Tapered, feathered teardrop raindrop streak texture (brighter lower head, soft-fading tail)
static func create_rain_streak_texture(width: int = 24, height: int = 96) -> ImageTexture:
	var key := "_rain_streak_%dx%d" % [width, height]
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	for y in range(height):
		var v := float(y) / float(height - 1) # 0 = top tail, 1 = bottom drop head
		var taper := lerpf(0.18, 0.92, pow(v, 0.65))
		var v_alpha := smoothstep(0.0, 0.35, v) * smoothstep(1.0, 0.84, v)
		var head_boost := 1.0 + smoothstep(0.68, 0.90, v) * 0.45
		for x in range(width):
			var u := (float(x) + 0.5) / float(width) * 2.0 - 1.0
			var h_alpha := clampf(1.0 - smoothstep(0.0, taper, absf(u)), 0.0, 1.0)
			var a := clampf(h_alpha * h_alpha * v_alpha * head_boost, 0.0, 1.0)
			var shade := lerpf(0.84, 1.0, h_alpha * 0.6 + v * 0.4)
			img.set_pixel(x, y, Color(shade * 0.92, shade * 0.97, shade, a))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex


## Thin bright water-film / drip streak used by eave drips and splash droplets
static func create_water_drop_texture(size: int = 32) -> ImageTexture:
	var key := "_water_drop_%d" % size
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			# Elongated teardrop: narrow top, round bright bottom head
			var stretch_y := (dy + 0.25) / 1.25
			var d := sqrt(dx * dx * 2.6 + stretch_y * stretch_y * 1.4)
			var a := clampf(1.0 - smoothstep(0.22, 0.88, d), 0.0, 1.0)
			var head := clampf(1.0 - smoothstep(0.0, 0.42, Vector2(dx, dy - 0.34).length()), 0.0, 1.0)
			var alpha := clampf(pow(a, 1.6) + head * 0.55, 0.0, 1.0)
			var shade := lerpf(0.80, 1.0, head)
			img.set_pixel(x, y, Color(shade * 0.86, shade * 0.94, shade, alpha))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex


## Delicate 6-fold soft crystalline snowflake texture for immersive snowfall
static func create_snowflake_texture(size: int = 48) -> ImageTexture:
	var key := "_snowflake_%d" % size
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var spoke := pow(absf(cos(ang * 3.0)), 6.0)
			var soft_core := clampf(1.0 - smoothstep(0.08, 0.78, r), 0.0, 1.0)
			var crystal := clampf(1.0 - smoothstep(0.15, 0.95, r), 0.0, 1.0) * spoke * 0.55
			var a := clampf(soft_core * soft_core * 0.82 + crystal, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.97, 0.99, 1.0, a))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex


## Soft mottled sunlight variation for the indoor floor sun pool.
static func create_sun_mottle_texture(size: int = 128) -> ImageTexture:
	var key := "_sun_mottle_%d" % size
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var n1 := FastNoiseLite.new()
	n1.seed = 3517
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n1.frequency = 0.035
	n1.fractal_octaves = 3
	var inv := 1.0 / float(size)
	for y in range(size):
		for x in range(size):
			var v := clampf(0.5 + n1.get_noise_2d(float(x), float(y)) * 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex


## Subtle foot-worn scuff mask (worn patches near the door and workbench).
static func create_wear_scuff_texture(size: int = 128) -> ImageTexture:
	var key := "_wear_scuff_%d" % size
	if _util_cache.has(key):
		return _util_cache[key] as ImageTexture
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var n1 := FastNoiseLite.new()
	n1.seed = 6121
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n1.frequency = 0.05
	n1.fractal_octaves = 3
	var half := float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var radial := clampf(1.0 - smoothstep(0.22, 1.0, r), 0.0, 1.0)
			var n := clampf(0.5 + n1.get_noise_2d(float(x) * 0.7, float(y) * 1.6) * 0.5, 0.0, 1.0)
			var grain := lerpf(0.45, 1.0, smoothstep(0.2, 0.85, n))
			var a := radial * radial * 0.75 * grain
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_util_cache[key] = tex
	return tex
