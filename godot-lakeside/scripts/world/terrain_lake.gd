class_name TerrainLake
extends Node3D

const WATER_LEVEL := -0.55
const WATER_SHADER := preload("res://shaders/lake_water.gdshader")
const WATER_SHADER_WEB := preload("res://shaders/lake_water_web.gdshader")
const FOLIAGE_SHADER := preload("res://shaders/foliage_wind.gdshader")
const TERRAIN_SPLAT_SHADER := preload("res://shaders/terrain_splat.gdshader")

var _biome: Dictionary = {}
var camp_center: Vector2 = Vector2(0.0, 0.5)
var _root: Node3D
var _water_mat: ShaderMaterial
var _terrain_mat: Material
var _terrain_splat_mat: ShaderMaterial
var _terrain_base_roughness: float = 0.92
var _snow_cover: float = 0.0
var _snow_boost: float = 0.0
var _wetness: float = 0.0
var _wet_last_elapsed: float = -1.0
var _snow_weather_prev: String = ""
var _footprint_pushes: Array[Dictionary] = []
var _footprint_clock: float = 0.0
var _last_elapsed: float = 0.0
const FOOTPRINT_LIFETIME := 18.0
const FOOTPRINT_MAX := 16
var _quay_lights: Array[OmniLight3D] = []
var _quay_bulb: StandardMaterial3D
var _quay_halo: StandardMaterial3D
var _puddle_mat: StandardMaterial3D
var _bridge_center_z: float = -6.0
var _lighthouse_beam_pivot: Node3D
var _lighthouse_beam_mat: StandardMaterial3D
var _lighthouse_beacon: OmniLight3D
var _grass_multimesh: MultiMesh
var _grass_max_instances: int = 0
var _grass_density_scale: float = 0.58
var _grass_mat: ShaderMaterial
var _trample_pos: Vector4 = Vector4(0.0, 0.0, 0.0, 0.0)
var _trample_active: bool = false
var _glb_cache: Dictionary = {}
var _glb_mesh_cache: Dictionary = {}
static var _cosmo_tree_cache: Dictionary = {}
var harvestable_trees: Array[Dictionary] = []
var harvestable_rocks: Array[Dictionary] = []


func _load_nature_glb(path: String) -> PackedScene:
	if OS.has_feature("web"):
		return null
	if _glb_cache.has(path):
		return _glb_cache[path] as PackedScene
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is PackedScene:
			_glb_cache[path] = res
			return res as PackedScene
	_glb_cache[path] = null
	return null


func set_grass_density_scale(scale: float) -> void:
	_grass_density_scale = clampf(scale, 0.1, 1.0)
	if _grass_multimesh != null and _grass_max_instances > 0:
		_grass_multimesh.visible_instance_count = clampi(
			int(roundf(float(_grass_max_instances) * _grass_density_scale)),
			0,
			_grass_max_instances
		)


func set_trample_source(world_pos: Vector3, active: bool) -> void:
	_trample_active = active
	if active:
		_trample_pos = Vector4(world_pos.x, world_pos.y, world_pos.z, 0.95)


func is_deep_water(x: float, z: float) -> bool:
	return is_water_blocked(x, z)


func _ready() -> void:
	name = "TerrainLake"
	_root = Node3D.new()
	_root.name = "BiomeRoot"
	add_child(_root)


func get_biome() -> Dictionary:
	return _biome


func set_camp_center(center: Vector2) -> void:
	camp_center = center


func is_valid_camp_spot(pos: Vector3) -> bool:
	if absf(pos.x) > 26.0 or absf(pos.z) > 24.0:
		return false
	if is_water_blocked(pos.x, pos.z):
		return false
	var h := _get_terrain_only_height(pos.x, pos.z)
	if h < WATER_LEVEL + 0.32:
		return false
	if _biome.get("water_mode", "lake") == "stream":
		if absf(pos.z - get_stream_center_z(pos.x)) < 4.8:
			return false
	else:
		if pos.z < get_lake_edge_z(pos.x) + 3.2:
			return false
	var spots: Dictionary = _biome.get("scavenge_coords", {})
	for key in spots:
		var sc: Vector2 = spots[key]
		if Vector2(pos.x - sc.x, pos.z - sc.y).length() < 5.6:
			return false
	return true


func set_biome(biome: Dictionary) -> void:
	_biome = biome
	harvestable_trees.clear()
	harvestable_rocks.clear()
	_clear_root()
	_build_terrain()
	if bool(_biome.get("has_city_skyline", false)):
		_build_city_quay()
	else:
		_build_water()
	if _biome.get("water_mode", "lake") == "stream":
		_build_stream_bridge()
		_build_mountain_ring()
	if bool(_biome.get("has_lighthouse", false)):
		_build_coastal_lighthouse()
	if bool(_biome.get("has_bamboo", false)):
		_build_bamboo_lanterns()
	_build_vegetation()
	_build_ground_flora()
	_build_ground_scatter()
	_build_shore_rocks()


func _clear_root() -> void:
	if _root:
		for child in _root.get_children():
			child.queue_free()
	_water_mat = null
	_terrain_mat = null
	_terrain_splat_mat = null
	_snow_cover = 0.0
	_snow_boost = 0.0
	_snow_weather_prev = ""
	_footprint_pushes.clear()
	_footprint_clock = 0.0
	_last_elapsed = 0.0
	_quay_lights.clear()
	_quay_bulb = null
	_quay_halo = null
	_puddle_mat = null
	_lighthouse_beam_pivot = null
	_lighthouse_beam_mat = null
	_lighthouse_beacon = null
	_grass_multimesh = null
	_grass_max_instances = 0
	_grass_mat = null
	_trample_pos = Vector4(0.0, 0.0, 0.0, 0.0)
	_trample_active = false


func get_stream_center_z(x: float) -> float:
	return -6.0 + sin(x * 0.085) * 2.1 + cos(x * 0.04) * 0.85


func get_lake_edge_z(x: float) -> float:
	var shoreline_curve := sin(x * 0.09) * 1.1 + cos(x * 0.045) * 0.7
	return -6.5 + shoreline_curve


func get_bridge_height_at(x: float, z: float) -> float:
	if _biome.get("water_mode", "lake") != "stream":
		return -9999.0
	var bz := get_stream_center_z(0.0)
	if absf(x) <= 1.25 and absf(z - bz) <= 2.95:
		var t := 1.0 - absf(z - bz) / 2.95
		return 0.08 + sin(t * PI * 0.5) * 0.42
	return -9999.0


func get_height_at(x: float, z: float) -> float:
	var bridge_y := get_bridge_height_at(x, z)
	if bridge_y > -9000.0:
		return bridge_y

	var cabin_dist := sqrt(pow((x - camp_center.x) * 0.85, 2.0) + pow((z - camp_center.y) * 0.95, 2.0))
	var cabin_flat := smoothstep(4.8, 10.2, cabin_dist)

	var spots: Dictionary = _biome.get("scavenge_coords", {})
	var landmark_flat := 1.0
	for key in spots:
		var sc: Vector2 = spots[key]
		var d := sqrt(pow(x - sc.x, 2.0) + pow(z - sc.y, 2.0))
		landmark_flat = minf(landmark_flat, smoothstep(2.3, 5.2, d))

	var raw_hill := (
		(sin(x * 0.085) * cos(z * 0.08) + 1.0) * 0.65
		+ (sin(x * 0.19 + 1.2) * sin(z * 0.16) + 1.0) * 0.24
	)

	if _biome.get("water_mode", "lake") == "stream":
		var radial := sqrt(x * x + z * z)
		var valley_bowl := maxf(0.0, (radial - 18.0) * 0.16)
		var stream_z := get_stream_center_z(x)
		var dist_to_stream := absf(z - stream_z)

		var stream_channel := 1.0 - smoothstep(1.1, 3.6, dist_to_stream)
		var land_elev := (raw_hill * 0.9 + valley_bowl) * cabin_flat * landmark_flat
		var bank_fade := smoothstep(1.6, 4.2, dist_to_stream)
		return land_elev * bank_fade - stream_channel * 1.18

	var back_slope := maxf(0.0, (z - 8.0) * 0.08)
	var lake_edge_z := get_lake_edge_z(x)
	var lake_drop := 0.0
	if z < lake_edge_z:
		var d := lake_edge_z - z
		lake_drop = -minf(3.2, d * 0.3 + d * d * 0.012)

	var land_elevation := (raw_hill + back_slope) * cabin_flat * landmark_flat
	var shore_fade := smoothstep(lake_edge_z - 1.0, lake_edge_z + 2.5, z)
	return land_elevation * shore_fade + lake_drop


func is_water_blocked(x: float, z: float) -> bool:
	if get_bridge_height_at(x, z) > -9000.0:
		return false

	if _biome.get("water_mode", "lake") == "stream":
		var dist_to_stream := absf(z - get_stream_center_z(x))
		return dist_to_stream < 1.35 and get_height_at(x, z) < WATER_LEVEL - 0.12

	return z < get_lake_edge_z(x) - 0.8 and get_height_at(x, z) < WATER_LEVEL + 0.08


func _build_terrain() -> void:
	var size := 148.0
	var segs := 56 if OS.has_feature("web") else 132
	var half := size * 0.5
	var step := size / float(segs)

	var pal: Dictionary = _biome["palette"]
	var primary: Color = pal["ground_primary"]
	var secondary: Color = pal["ground_secondary"]
	var shore: Color = pal["shore_color"]
	var rock_tint: Color = pal.get("rock_color", Color.hex(0x6e6a64ff))
	var bed := Color.hex(0x22333dff)
	var snow_peak := Color.hex(0xf4f8fcff)
	var is_snow: bool = _biome["id"] == "snowy_mountain"

	var detail_noise := FastNoiseLite.new()
	detail_noise.seed = 4099
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail_noise.frequency = 0.095
	detail_noise.fractal_octaves = 4

	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize((segs + 1) * (segs + 1))
	colors.resize((segs + 1) * (segs + 1))
	uvs.resize((segs + 1) * (segs + 1))

	for iz in range(segs + 1):
		var z := -half + float(iz) * step
		for ix in range(segs + 1):
			var x := -half + float(ix) * step
			var idx := iz * (segs + 1) + ix
			# Terrain mesh itself does not include bridge height
			var y := _get_terrain_only_height(x, z)
			verts[idx] = Vector3(x, y, z)
			uvs[idx] = Vector2(float(ix) / float(segs) * 32.0, float(iz) / float(segs) * 32.0)

			var n_val := clampf((detail_noise.get_noise_2d(x, z) + 1.0) * 0.5, 0.0, 1.0)
			# Approximate local slope for realistic rock/soil exposure on hillsides
			var hx := _get_terrain_only_height(x + 0.9, z) - y
			var hz := _get_terrain_only_height(x, z + 0.9) - y
			var slope := clampf(sqrt(hx * hx + hz * hz) / 0.9, 0.0, 1.0)

			var col: Color
			if y < WATER_LEVEL - 0.15:
				col = bed
			elif y < WATER_LEVEL + 0.42:
				var t := clampf((y - (WATER_LEVEL - 0.15)) / 0.57, 0.0, 1.0)
				col = bed.lerp(shore.darkened(0.08 * (1.0 - n_val)), t)
			elif y < 0.34:
				var t := clampf((y - (WATER_LEVEL + 0.42)) / 0.50, 0.0, 1.0)
				col = shore.lerp(primary, t)
			else:
				col = primary.lerp(secondary, clampf(n_val * 0.78, 0.0, 1.0))
				# Expose realistic rocky/earthy texture on steeper terrain slopes
				if slope > 0.24:
					var rock_blend := clampf((slope - 0.24) * 2.4, 0.0, 0.78)
					col = col.lerp(rock_tint.darkened(0.10 * n_val), rock_blend)
				if is_snow and y > 2.6:
					col = col.lerp(snow_peak, clampf((y - 2.6) / 3.8 + n_val * 0.18, 0.0, 0.85))
			colors[idx] = col

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(segs):
		for ix in range(segs):
			var i0 := iz * (segs + 1) + ix
			var i1 := i0 + 1
			var i2 := i0 + (segs + 1)
			var i3 := i2 + 1

			st.set_color(colors[i0])
			st.set_uv(uvs[i0])
			st.add_vertex(verts[i0])

			st.set_color(colors[i1])
			st.set_uv(uvs[i1])
			st.add_vertex(verts[i1])

			st.set_color(colors[i2])
			st.set_uv(uvs[i2])
			st.add_vertex(verts[i2])

			st.set_color(colors[i1])
			st.set_uv(uvs[i1])
			st.add_vertex(verts[i1])

			st.set_color(colors[i3])
			st.set_uv(uvs[i3])
			st.add_vertex(verts[i3])

			st.set_color(colors[i2])
			st.set_uv(uvs[i2])
			st.add_vertex(verts[i2])

	st.generate_normals()
	var mesh := st.commit()

	var bundle := ProceduralTextures.get_bundle()
	var is_city: bool = bool(_biome.get("has_city_skyline", false))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	if is_city:
		mat.albedo_texture = bundle["asphalt"]
		mat.uv1_scale = Vector3(0.36, 0.36, 0.36)
		if bundle.has("asphalt_normal"):
			mat.normal_enabled = true
			mat.normal_texture = bundle["asphalt_normal"]
			mat.normal_scale = 0.95
		if bundle.has("asphalt_rough"):
			mat.roughness_texture = bundle["asphalt_rough"]
			mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			_terrain_base_roughness = 0.80
		else:
			_terrain_base_roughness = 0.78
		mat.metallic = 0.06
		mat.metallic_specular = 0.72
	elif is_snow:
		mat.albedo_texture = bundle["snow"]
		mat.uv1_scale = Vector3(0.28, 0.28, 0.28)
		if bundle.has("snow_normal"):
			mat.normal_enabled = true
			mat.normal_texture = bundle["snow_normal"]
			mat.normal_scale = 0.72
		if bundle.has("snow_rough"):
			mat.roughness_texture = bundle["snow_rough"]
			mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			_terrain_base_roughness = 0.82
		else:
			_terrain_base_roughness = 0.76
		mat.metallic = 0.02
	else:
		mat.albedo_texture = bundle["ground_detail"]
		mat.uv1_scale = Vector3(0.24, 0.24, 0.24)
		if bundle.has("ground_normal"):
			mat.normal_enabled = true
			mat.normal_texture = bundle["ground_normal"]
			mat.normal_scale = 1.15
		if bundle.has("ground_rough"):
			mat.roughness_texture = bundle["ground_rough"]
			mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			_terrain_base_roughness = 0.94
		else:
			_terrain_base_roughness = 0.90
		mat.metallic = 0.02
		mat.roughness = _terrain_base_roughness
		mat.uv1_triplanar = true
		mat.uv1_triplanar_sharpness = 1.8
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_terrain_mat = mat

	var terrain_inst := MeshInstance3D.new()
	terrain_inst.name = "TerrainMesh"
	terrain_inst.mesh = mesh
	if is_city:
		# City quay keeps the wet asphalt look; natural biomes use the 4-layer splat shader below.
		terrain_inst.material_override = _terrain_mat
	else:
		_terrain_splat_mat = _build_terrain_splat_material(is_snow)
		_terrain_mat = _terrain_splat_mat
		terrain_inst.material_override = _terrain_splat_mat
	terrain_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_root.add_child(terrain_inst)

	# Native physics trimesh collision
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1
	var col_shape := CollisionShape3D.new()
	col_shape.shape = mesh.create_trimesh_shape()
	body.add_child(col_shape)
	_root.add_child(body)


func _build_terrain_splat_material(is_snow: bool) -> ShaderMaterial:
	var bundle := ProceduralTextures.get_bundle()
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SPLAT_SHADER
	var biome_id: String = str(_biome["id"])
	var is_autumn := biome_id == "autumn_valley"
	var is_bamboo := bool(_biome.get("has_bamboo", false))
	var is_coastal := bool(_biome.get("has_lighthouse", false))

	# Grass layer: autumn valley swaps in leaf litter, others use the meadow grass PBR set
	var grass_key := "terrain_leaves" if is_autumn else "terrain_grass"
	mat.set_shader_parameter("u_grass_albedo", bundle[grass_key])
	mat.set_shader_parameter("u_grass_normal", bundle[grass_key + "_normal"])
	mat.set_shader_parameter("u_grass_rough", bundle[grass_key + "_rough"])
	mat.set_shader_parameter("u_grass_height", bundle[grass_key + "_height"])
	mat.set_shader_parameter("u_dirt_albedo", bundle["terrain_dirt"])
	mat.set_shader_parameter("u_dirt_normal", bundle["terrain_dirt_normal"])
	mat.set_shader_parameter("u_dirt_rough", bundle["terrain_dirt_rough"])
	mat.set_shader_parameter("u_dirt_height", bundle["terrain_dirt_height"])
	mat.set_shader_parameter("u_sand_albedo", bundle["terrain_sand"])
	mat.set_shader_parameter("u_sand_normal", bundle["terrain_sand_normal"])
	mat.set_shader_parameter("u_sand_rough", bundle["terrain_sand_rough"])
	mat.set_shader_parameter("u_sand_height", bundle["terrain_sand_height"])
	mat.set_shader_parameter("u_rock_albedo", bundle.get("stone_wall", bundle["terrain_grass"]))
	mat.set_shader_parameter("u_rock_normal", bundle.get("stone_wall_normal", bundle["terrain_grass_normal"]))
	mat.set_shader_parameter("u_rock_rough", bundle.get("stone_wall_rough", bundle["terrain_grass_rough"]))
	mat.set_shader_parameter("u_rock_height", bundle["terrain_grass_height"])
	mat.set_shader_parameter("u_snow_albedo", bundle["snow"])
	mat.set_shader_parameter("u_snow_normal", bundle["snow_normal"])
	mat.set_shader_parameter("u_snow_rough", bundle["snow_rough"])
	mat.set_shader_parameter("u_water_level", WATER_LEVEL)

	var grass_tint := Color(0.74, 0.98, 0.62)
	var dirt_tint := Color(0.90, 0.86, 0.78)
	var sand_tint := Color(1.02, 0.96, 0.86)
	var rock_tint := Color(0.88, 0.92, 0.94)
	var snow_amount := 0.0
	if is_autumn:
		grass_tint = Color(1.08, 0.96, 0.84)
		dirt_tint = Color(1.05, 0.92, 0.80)
		sand_tint = Color(1.0, 0.94, 0.84)
		rock_tint = Color(0.98, 0.93, 0.88)
	elif is_snow:
		grass_tint = Color(0.84, 0.90, 0.88)
		dirt_tint = Color(0.80, 0.82, 0.86)
		sand_tint = Color(0.88, 0.90, 0.94)
		rock_tint = Color(0.88, 0.92, 0.98)
		snow_amount = 1.0
	elif is_bamboo:
		grass_tint = Color(0.88, 1.06, 0.84)
		dirt_tint = Color(0.92, 0.94, 0.88)
		rock_tint = Color(0.86, 0.92, 0.88)
	elif is_coastal:
		grass_tint = Color(0.96, 1.0, 0.84)
		sand_tint = Color(1.08, 1.02, 0.90)
	mat.set_shader_parameter("u_grass_tint", grass_tint)
	mat.set_shader_parameter("u_dirt_tint", dirt_tint)
	mat.set_shader_parameter("u_sand_tint", sand_tint)
	mat.set_shader_parameter("u_rock_tint", rock_tint)
	mat.set_shader_parameter("u_snow", snow_amount)
	mat.set_shader_parameter("u_wetness", 0.0)
	mat.set_shader_parameter("u_grass_tile", 0.24 if is_autumn else 0.30)
	mat.set_shader_parameter("u_dirt_tile", 0.26)
	mat.set_shader_parameter("u_sand_tile", 0.22)
	mat.set_shader_parameter("u_rock_tile", 0.16)
	mat.set_shader_parameter("u_snow_tile", 0.20)
	mat.set_shader_parameter("u_normal_strength", 1.15)
	_snow_cover = snow_amount
	return mat


func _get_terrain_only_height(x: float, z: float) -> float:
	var cabin_dist := sqrt(pow((x - camp_center.x) * 0.85, 2.0) + pow((z - camp_center.y) * 0.95, 2.0))
	var cabin_flat := smoothstep(4.8, 10.2, cabin_dist)

	var spots: Dictionary = _biome.get("scavenge_coords", {})
	var landmark_flat := 1.0
	for key in spots:
		var sc: Vector2 = spots[key]
		var d := sqrt(pow(x - sc.x, 2.0) + pow(z - sc.y, 2.0))
		landmark_flat = minf(landmark_flat, smoothstep(2.3, 5.2, d))

	var raw_hill := (
		(sin(x * 0.085) * cos(z * 0.08) + 1.0) * 0.65
		+ (sin(x * 0.19 + 1.2) * sin(z * 0.16) + 1.0) * 0.24
	)

	if _biome.get("water_mode", "lake") == "stream":
		var radial := sqrt(x * x + z * z)
		var valley_bowl := maxf(0.0, (radial - 18.0) * 0.16)
		var stream_z := get_stream_center_z(x)
		var dist_to_stream := absf(z - stream_z)
		var stream_channel := 1.0 - smoothstep(1.1, 3.6, dist_to_stream)
		var land_elev := (raw_hill * 0.9 + valley_bowl) * cabin_flat * landmark_flat
		var bank_fade := smoothstep(1.6, 4.2, dist_to_stream)
		return land_elev * bank_fade - stream_channel * 1.18

	var back_slope := maxf(0.0, (z - 8.0) * 0.08)
	var lake_edge_z := get_lake_edge_z(x)
	var lake_drop := 0.0
	if z < lake_edge_z:
		var d := lake_edge_z - z
		lake_drop = -minf(3.2, d * 0.3 + d * d * 0.012)

	var land_elevation := (raw_hill + back_slope) * cabin_flat * landmark_flat
	var shore_fade := smoothstep(lake_edge_z - 1.0, lake_edge_z + 2.5, z)
	return land_elevation * shore_fade + lake_drop


func _build_water() -> void:
	var is_stream: bool = _biome.get("water_mode", "lake") == "stream"
	var pal: Dictionary = _biome["palette"]

	var is_web := OS.has_feature("web")
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_SHADER_WEB if is_web else WATER_SHADER
	_water_mat.set_shader_parameter("u_time", 0.0)
	_water_mat.set_shader_parameter("u_flow_speed", 2.4 if is_stream else 0.0)
	_water_mat.set_shader_parameter("u_sky_color", pal["day_sky_horizon"])
	_water_mat.set_shader_parameter("u_deep_color", pal["water_deep"])
	_water_mat.set_shader_parameter("u_shallow_color", pal["water_shallow"])
	_water_mat.set_shader_parameter("u_spec_color", Color.hex(0xfff4dcff))
	_water_mat.set_shader_parameter("u_night_factor", 0.0)
	_water_mat.set_shader_parameter("u_rain_intensity", 0.0)
	_water_mat.set_shader_parameter("u_wind_strength", 0.35)
	if not is_web:
		_water_mat.set_shader_parameter("u_normal_tex_a", ProceduralTextures.create_water_normal_texture(3101, 0.038, 5.2))
		_water_mat.set_shader_parameter("u_normal_tex_b", ProceduralTextures.create_water_normal_texture(7417, 0.072, 4.4))

	var water_mesh_inst := MeshInstance3D.new()
	water_mesh_inst.name = "WaterSurface"
	water_mesh_inst.material_override = _water_mat
	water_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if is_stream:
		var length_segs := 84
		var width_segs := 6
		var width := 6.2
		var length := 140.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

		for ix in range(length_segs):
			var x0 := -length * 0.5 + float(ix) / float(length_segs) * length
			var x1 := -length * 0.5 + float(ix + 1) / float(length_segs) * length
			var cz0 := get_stream_center_z(x0)
			var cz1 := get_stream_center_z(x1)
			for iz in range(width_segs):
				var z0 := -width * 0.5 + float(iz) / float(width_segs) * width
				var z1 := -width * 0.5 + float(iz + 1) / float(width_segs) * width

				var p00 := Vector3(x0, 0.0, cz0 + z0)
				var p10 := Vector3(x1, 0.0, cz1 + z0)
				var p01 := Vector3(x0, 0.0, cz0 + z1)
				var p11 := Vector3(x1, 0.0, cz1 + z1)

				st.add_vertex(p00)
				st.add_vertex(p10)
				st.add_vertex(p01)
				st.add_vertex(p10)
				st.add_vertex(p11)
				st.add_vertex(p01)

		st.generate_normals()
		water_mesh_inst.mesh = st.commit()
		water_mesh_inst.position = Vector3(0.0, WATER_LEVEL, 0.0)
	else:
		var plane := PlaneMesh.new()
		plane.size = Vector2(156.0, 98.0)
		plane.subdivide_width = 28 if is_web else 88
		plane.subdivide_depth = 20 if is_web else 64
		water_mesh_inst.mesh = plane
		water_mesh_inst.position = Vector3(0.0, WATER_LEVEL, -51.0)

	_root.add_child(water_mesh_inst)


func _build_stream_bridge() -> void:
	_bridge_center_z = get_stream_center_z(0.0)
	var wood_mat := ProceduralTextures.make_material(
		"wood_planks", Color.hex(0xc2986bff), 0.85, 0.0, Vector3(1.5, 1.5, 1.5), "wood_planks_normal", 0.5
	)
	var post_mat := ProceduralTextures.make_material(
		"bark", Color.hex(0x7d593dff), 0.90, 0.0, Vector3(1.0, 2.0, 1.0), "bark_normal", 0.6
	)

	var bridge := Node3D.new()
	bridge.name = "StreamBridge"
	bridge.position = Vector3(0.0, 0.0, _bridge_center_z)

	var planks := 15
	var span := 5.6
	for i in range(planks):
		var u := float(i) / float(planks - 1)
		var z := (u - 0.5) * span
		var arch_y := 0.04 + sin(u * PI) * 0.42

		var plank := _make_box(Vector3(2.35, 0.09, 0.34), wood_mat, Vector3(0.0, arch_y, z))
		bridge.add_child(plank)

		# Walkable collider per plank
		var col_body := StaticBody3D.new()
		col_body.collision_layer = 1
		col_body.position = Vector3(0.0, arch_y, z)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.35, 0.14, 0.40)
		cs.shape = bs
		col_body.add_child(cs)
		bridge.add_child(col_body)

	var post_offsets: Array[float] = [-2.5, -1.25, 0.0, 1.25, 2.5]
	var sides: Array[float] = [-1.08, 1.08]
	for side: float in sides:
		for pz: float in post_offsets:
			var u: float = (pz + span * 0.5) / span
			var base_y: float = 0.04 + sin(u * PI) * 0.42
			var post := _make_box(Vector3(0.11, 0.95, 0.11), post_mat, Vector3(side, base_y + 0.45, pz))
			bridge.add_child(post)
		var rail := _make_box(Vector3(0.08, 0.08, 5.2), wood_mat, Vector3(side, 1.2, 0.0))
		bridge.add_child(rail)

	# Warm bridge lantern
	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.albedo_color = Color.hex(0xffe7b3ff)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color.hex(0xffb347ff)
	lantern_mat.emission_energy_multiplier = 2.0
	lantern_mat.roughness = 0.3
	var lantern := _make_box(Vector3(0.18, 0.24, 0.18), lantern_mat, Vector3(1.08, 1.48, -2.5))
	bridge.add_child(lantern)

	var lantern_light := OmniLight3D.new()
	lantern_light.light_color = Color.hex(0xffbe66ff)
	lantern_light.light_energy = 1.6
	lantern_light.omni_range = 7.5
	lantern_light.position = Vector3(1.08, 1.52, -2.5)
	bridge.add_child(lantern_light)

	_root.add_child(bridge)


func _build_mountain_ring() -> void:
	var is_snow: bool = _biome["id"] == "snowy_mountain"
	var is_autumn: bool = _biome["id"] == "autumn_valley"
	var bundle := ProceduralTextures.get_bundle()

	var mtn_mat := StandardMaterial3D.new()
	mtn_mat.vertex_color_use_as_albedo = true
	mtn_mat.albedo_texture = bundle["stone_wall"]
	mtn_mat.uv1_scale = Vector3(5.0, 4.0, 5.0)
	mtn_mat.uv1_triplanar = true
	mtn_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if bundle.has("stone_wall_normal"):
		mtn_mat.normal_enabled = true
		mtn_mat.normal_texture = bundle["stone_wall_normal"]
		mtn_mat.normal_scale = 0.85
	mtn_mat.roughness = 0.92
	mtn_mat.metallic = 0.03

	var rock_col := Color.hex(0x556475ff) if is_snow else (Color.hex(0x635b52ff) if is_autumn else Color.hex(0x4f5a56ff))
	var mid_col := Color.hex(0x7c8ea3ff) if is_snow else (Color.hex(0x8e6b48ff) if is_autumn else Color.hex(0x566b52ff))
	var cap_col := Color.hex(0xf2f7fcff) if is_snow else (Color.hex(0xc48b52ff) if is_autumn else Color.hex(0x76857dff))

	var is_web := OS.has_feature("web")
	var peak_count := 14 if is_web else 20
	for i in range(peak_count):
		var a := float(i) / float(peak_count) * TAU + float(i % 2) * 0.08
		var dist := 76.0 + float(i % 3) * 14.0
		var px := cos(a) * dist
		var pz := sin(a) * dist
		var h := 26.0 + float((i * 7) % 18)
		var r := 22.0 + float((i * 5) % 12)

		var mesh := _create_sculpted_mountain_mesh(r, h, 3100 + i * 73, rock_col, mid_col, cap_col, is_web)
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		inst.material_override = mtn_mat
		inst.position = Vector3(px, -2.5, pz)
		inst.rotation.y = float(i) * 1.13
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(inst)


## Sculpted ridged mountain peak with organic crags and height/slope-based snowline
func _create_sculpted_mountain_mesh(
	base_radius: float,
	height: float,
	seed_val: int,
	rock_col: Color,
	mid_col: Color,
	cap_col: Color,
	is_web: bool
) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.43
	noise.fractal_octaves = 4

	var rings := 6 if is_web else 20
	var slices := 12 if is_web else 42

	var grid: Array[Array] = []
	for r_i in range(rings + 1):
		var row: Array[Dictionary] = []
		var t := float(r_i) / float(rings)  # 0 at base, 1 at peak
		var radial_falloff := pow(1.0 - t, 1.18)
		for s_i in range(slices):
			var ang := float(s_i) / float(slices) * TAU
			var ridge := absf(noise.get_noise_2d(cos(ang) * 2.2 + t * 1.6, sin(ang) * 2.2 - t * 1.3))
			var crag := noise.get_noise_2d(cos(ang) * 5.0 + float(r_i), sin(ang) * 5.0)
			var rad := base_radius * radial_falloff * (0.76 + ridge * 0.48 + crag * 0.14)
			var y := height * pow(t, 0.92) + (1.0 - absf(t - 0.5) * 2.0) * crag * height * 0.12
			if r_i == rings:
				rad = 0.0
				y = height
			var lean := base_radius * t * t
			var pos := Vector3(cos(ang) * rad + lean * sin(seed_val) * 0.35, y,
				sin(ang) * rad + lean * cos(seed_val) * 0.27)

			var snow_line := 0.54 + crag * 0.14 - ridge * 0.10
			var col: Color
			if t < 0.35:
				col = rock_col.lerp(mid_col, clampf(t / 0.35 + ridge * 0.2, 0.0, 1.0))
			elif t < snow_line:
				col = mid_col.lerp(rock_col.darkened(0.08), clampf(ridge * 0.85, 0.0, 1.0))
			else:
				var cap_t := clampf((t - snow_line) / maxf(0.12, 1.0 - snow_line), 0.0, 1.0)
				col = rock_col.lerp(cap_col, clampf(cap_t * 1.35, 0.0, 1.0))
			row.append({"pos": pos, "col": col, "uv": Vector2(float(s_i) / float(slices) * 3.0, t * 2.5)})
		grid.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r_i in range(rings):
		for s_i in range(slices):
			var next_s := (s_i + 1) % slices
			var a: Dictionary = grid[r_i][s_i]
			var b: Dictionary = grid[r_i][next_s]
			var c: Dictionary = grid[r_i + 1][s_i]
			var d: Dictionary = grid[r_i + 1][next_s]

			st.set_color(a["col"])
			st.set_uv(a["uv"])
			st.add_vertex(a["pos"])
			st.set_color(b["col"])
			st.set_uv(b["uv"])
			st.add_vertex(b["pos"])
			st.set_color(c["col"])
			st.set_uv(c["uv"])
			st.add_vertex(c["pos"])

			st.set_color(b["col"])
			st.set_uv(b["uv"])
			st.add_vertex(b["pos"])
			st.set_color(d["col"])
			st.set_uv(d["uv"])
			st.add_vertex(d["pos"])
			st.set_color(c["col"])
			st.set_uv(c["uv"])
			st.add_vertex(c["pos"])

	st.generate_normals()
	return st.commit()


func _make_foliage_material(
	base_col: Color,
	tip_col: Color,
	wind_strength: float,
	sway_ref: float,
	backlight: float = 0.28,
	albedo_tex: Texture2D = null,
	alpha_scissor: float = 0.42,
	sway_from_uv: bool = false
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter("u_base_color", base_col)
	mat.set_shader_parameter("u_tip_color", tip_col)
	mat.set_shader_parameter("u_wind_strength", wind_strength)
	mat.set_shader_parameter("u_wind_speed", 1.55)
	mat.set_shader_parameter("u_sway_height_ref", sway_ref)
	mat.set_shader_parameter("u_roughness", 0.85)
	mat.set_shader_parameter("u_backlight", backlight)
	mat.set_shader_parameter("u_use_texture", albedo_tex != null)
	mat.set_shader_parameter("u_alpha_scissor", alpha_scissor)
	mat.set_shader_parameter("u_sway_from_uv", sway_from_uv)
	if albedo_tex != null:
		mat.set_shader_parameter("u_albedo_tex", albedo_tex)
	return mat


## Builds a multi-card layered pine bough whorl (replaces cone meshes with alpha-scissored needle cards)
func _create_pine_bough_whorl_mesh(radius: float, card_width: float, droop: float = 0.28, branches: int = 6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(branches):
		var a := float(i) / float(branches) * TAU + (0.28 if i % 2 == 1 else 0.0)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var hw := card_width * 0.5
		var pitch_offset := 0.16 if i % 2 == 0 else -0.05
		var tilt_roll := 0.22 if i % 2 == 0 else -0.22

		# Anchor slightly inside trunk, arch outward and droop naturally at the tip
		var p_root_l := dir * 0.06 - side * (hw * 0.55) + Vector3(0.0, 0.16 + pitch_offset, 0.0)
		var p_root_r := dir * 0.06 + side * (hw * 0.55) + Vector3(0.0, 0.16 + pitch_offset, 0.0)
		var p_mid_l := dir * (radius * 0.54) - side * hw + Vector3(0.0, 0.04 + pitch_offset + tilt_roll * hw, 0.0)
		var p_mid_r := dir * (radius * 0.54) + side * hw + Vector3(0.0, 0.04 + pitch_offset - tilt_roll * hw, 0.0)
		var p_tip_l := dir * radius - side * (hw * 0.68) + Vector3(0.0, -droop + pitch_offset + tilt_roll * hw * 0.6, 0.0)
		var p_tip_r := dir * radius + side * (hw * 0.68) + Vector3(0.0, -droop + pitch_offset - tilt_roll * hw * 0.6, 0.0)

		# First segment (root -> mid): UV.y 1.0 -> 0.48
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(p_root_l)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p_root_r)
		st.set_uv(Vector2(0.0, 0.48))
		st.add_vertex(p_mid_l)

		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p_root_r)
		st.set_uv(Vector2(1.0, 0.48))
		st.add_vertex(p_mid_r)
		st.set_uv(Vector2(0.0, 0.48))
		st.add_vertex(p_mid_l)

		# Second segment (mid -> tip): UV.y 0.48 -> 0.0
		st.set_uv(Vector2(0.0, 0.48))
		st.add_vertex(p_mid_l)
		st.set_uv(Vector2(1.0, 0.48))
		st.add_vertex(p_mid_r)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p_tip_l)

		st.set_uv(Vector2(1.0, 0.48))
		st.add_vertex(p_mid_r)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(p_tip_r)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p_tip_l)

	st.generate_normals()
	return st.commit()


## Builds a slightly crooked, organically tapered tree trunk with root flare
func _create_organic_trunk_mesh(bottom_r: float, top_r: float, height: float, bend_x: float, bend_z: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings := 6
	var sides := 8
	var ring_verts: Array[Array] = []

	for r_i in range(rings + 1):
		var t := float(r_i) / float(rings)
		var y := t * height
		# Root flare near t = 0
		var flare := pow(maxf(0.0, 1.0 - t * 4.2), 2.0) * bottom_r * 0.58
		var rad := lerpf(bottom_r, top_r, t) + flare
		var cx := sin(t * PI * 0.85) * bend_x
		var cz := sin(t * PI * 0.95) * bend_z
		var row: Array[Vector3] = []
		for s_i in range(sides):
			var a := float(s_i) / float(sides) * TAU
			var irreg := 1.0 + 0.07 * sin(a * 3.0 + t * 5.0)
			row.append(Vector3(cx + cos(a) * rad * irreg, y, cz + sin(a) * rad * irreg))
		ring_verts.append(row)

	for r_i in range(rings):
		var v0 := float(r_i) / float(rings) * 3.0
		var v1 := float(r_i + 1) / float(rings) * 3.0
		for s_i in range(sides):
			var ns := (s_i + 1) % sides
			var u0 := float(s_i) / float(sides)
			var u1 := float(s_i + 1) / float(sides)
			var p00: Vector3 = ring_verts[r_i][s_i]
			var p10: Vector3 = ring_verts[r_i][ns]
			var p01: Vector3 = ring_verts[r_i + 1][s_i]
			var p11: Vector3 = ring_verts[r_i + 1][ns]

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	st.generate_normals()
	return st.commit()


## Builds a crossed 3-quad star grass clump mesh with clean UVs for alpha-scissored grass texture
func _create_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Three intersecting cards plus a low skirt of two shorter cards so the clump reads full from every angle
	var planes := 3
	var w := 0.58
	var h := 0.42
	for i in range(planes):
		var a := float(i) / float(planes) * PI
		var side := Vector3(cos(a), 0.0, sin(a)) * (w * 0.5)
		var b0 := -side
		var b1 := side
		var t0 := -side * 0.78 + Vector3(0.0, h, 0.0)
		var t1 := side * 0.78 + Vector3(0.0, h, 0.0)

		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(b0)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(b1)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(t0)

		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(b1)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(t1)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(t0)

	# Low skirt cards for a denser base silhouette
	for i in range(2):
		var a2 := float(i) / 2.0 * PI + 0.6
		var side2 := Vector3(cos(a2), 0.0, sin(a2)) * (w * 0.62)
		var h2 := h * 0.62
		var b2 := -side2
		var b3 := side2
		var t2 := -side2 * 0.7 + Vector3(0.0, h2, 0.0)
		var t3 := side2 * 0.7 + Vector3(0.0, h2, 0.0)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(b2)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(b3)
		st.set_uv(Vector2(0.0, 0.35))
		st.add_vertex(t2)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(b3)
		st.set_uv(Vector2(1.0, 0.35))
		st.add_vertex(t3)
		st.set_uv(Vector2(0.0, 0.35))
		st.add_vertex(t2)

	st.generate_normals()
	return st.commit()


## Builds a crossed foliage card cluster for deciduous/maple canopies & fallback bushes (no smooth spheres)
func _create_foliage_card_cluster_mesh(radius: float = 0.85) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var angles: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.25),
		Vector3(0.22, 1.05, -0.18),
		Vector3(-0.20, 2.10, 0.20),
		Vector3(0.62, 0.52, 0.12),
	]
	for rot: Vector3 in angles:
		var basis := Basis.from_euler(rot)
		var sx := basis.x * radius
		var sy := basis.y * radius
		var p0 := -sx - sy * 0.65
		var p1 := sx - sy * 0.65
		var p2 := -sx + sy * 0.85
		var p3 := sx + sy * 0.85

		st.set_color(Color.WHITE)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p1)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p2)

		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(p3)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p2)

	st.generate_normals()
	return st.commit()


## Builds a slender waterfront reed clump mesh
func _create_reed_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(6):
		var a := float(i) / 6.0 * TAU
		var h := 0.95 + float(i % 3) * 0.28
		var lean := 0.16 + float(i % 2) * 0.12
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a)) * 0.032
		var off := dir * 0.09

		var b0 := off - side
		var b1 := off + side
		var m0 := off + dir * (lean * 0.45) - side * 0.7 + Vector3(0.0, h * 0.55, 0.0)
		var m1 := off + dir * (lean * 0.45) + side * 0.7 + Vector3(0.0, h * 0.55, 0.0)
		var tip := off + dir * lean + Vector3(0.0, h, 0.0)

		st.set_color(Color.WHITE)
		st.add_vertex(b0)
		st.add_vertex(b1)
		st.add_vertex(m0)
		st.add_vertex(b1)
		st.add_vertex(m1)
		st.add_vertex(m0)
		st.add_vertex(m0)
		st.add_vertex(m1)
		st.add_vertex(tip)

	st.generate_normals()
	return st.commit()


func _build_vegetation() -> void:
	var rng := RandomNumberGenerator.new()
	match _biome["id"]:
		"snowy_mountain":
			rng.seed = 7331
		"autumn_valley":
			rng.seed = 5119
		_:
			rng.seed = 4219

	var pal: Dictionary = _biome["palette"]
	var trunk_mat := ProceduralTextures.make_material(
		"bark", pal["trunk_color"], 0.92, 0.0, Vector3(0.75, 0.75, 0.75), "bark_normal", 0.95, true
	)
	var pine_tex := ProceduralTextures.create_pine_bough_texture(256)

	var foliage_mats: Array[ShaderMaterial] = []
	for col: Color in pal["foliage_colors"]:
		var tip_col := col.lightened(0.20)
		foliage_mats.append(
			_make_foliage_material(col.darkened(0.18), tip_col, 0.055, 1.0, 0.32, pine_tex, 0.40, true)
		)

	var snow_cap_mat := _make_foliage_material(
		Color(0.84, 0.90, 0.96, 1.0),
		Color(0.98, 0.99, 1.0, 1.0),
		0.045,
		1.0,
		0.18,
		pine_tex,
		0.45,
		true
	)

	# Pre-build reusable layered alpha-cutout pine bough whorls (6 staggered tiers, zero cones!)
	var pine_tiers: Array[ArrayMesh] = []
	var snow_tiers: Array[ArrayMesh] = []
	for t in range(6):
		var frac := float(t) / 5.0
		var r := lerpf(2.05, 0.58, frac)
		var cw := lerpf(1.55, 0.55, frac)
		var droop := lerpf(0.46, 0.06, frac)
		var br_count := 7 if t < 2 else (6 if t < 4 else 5)
		pine_tiers.append(_create_pine_bough_whorl_mesh(r, cw, droop, br_count))
		snow_tiers.append(_create_pine_bough_whorl_mesh(r * 0.88, cw * 0.86, droop * 0.65, br_count))

	# Pre-build 3 slightly crooked organic trunk variants
	var trunk_variants: Array[ArrayMesh] = [
		_create_organic_trunk_mesh(0.24, 0.05, 5.8, 0.16, 0.08),
		_create_organic_trunk_mesh(0.22, 0.05, 5.4, -0.14, 0.12),
		_create_organic_trunk_mesh(0.26, 0.06, 6.2, 0.09, -0.15),
	]
	var leaf_cluster_mesh := _create_foliage_card_cluster_mesh(0.95)

	var clear_zones: Array[Vector3] = [
		Vector3(camp_center.x, camp_center.y, 9.2),
		Vector3(0.0, -6.0, 7.0),
		Vector3(camp_center.x - 4.2, camp_center.y + 2.3, 3.2), # Yard campfire clearing
	]
	var spots: Dictionary = _biome["scavenge_coords"]
	for key in spots:
		var sc: Vector2 = spots[key]
		clear_zones.append(Vector3(sc.x, sc.y, 4.6))

	var is_autumn: bool = _biome["id"] == "autumn_valley"
	var is_snow: bool = _biome["id"] == "snowy_mountain"
	var is_bamboo: bool = bool(_biome.get("has_bamboo", false))
	var is_city: bool = bool(_biome.get("has_city_skyline", false))
	var is_stream: bool = _biome["water_mode"] == "stream"

	var bamboo_stalk_mat := StandardMaterial3D.new()
	bamboo_stalk_mat.albedo_color = Color.hex(0x63994cff)
	bamboo_stalk_mat.roughness = 0.52
	var bamboo_node_mat := StandardMaterial3D.new()
	bamboo_node_mat.albedo_color = Color.hex(0x3f6632ff)
	bamboo_node_mat.roughness = 0.68

	var is_web := OS.has_feature("web")
	var tree_count := (20 if is_city else (52 if is_bamboo else 46)) if is_web else (36 if is_city else (128 if is_bamboo else 118))

	# Desktop Forward+: build real multi-branch CosmoTreeGen meshes (golden-angle branches + botanical branchlet cards + inner AO)
	# and batch-render the entire forest in MultiMeshInstance3D (only ~2 draw calls per tree species!)
	var cosmo_meshes: Array[ArrayMesh] = []
	if not is_web:
		cosmo_meshes = _get_or_build_cosmo_tree_variants(_biome["id"], trunk_mat, pal)
	var cosmo_buckets: Array[Array] = []
	for _v in range(cosmo_meshes.size()):
		cosmo_buckets.append([])

	for i in range(tree_count):
		var x := (rng.randf() - 0.5) * 96.0
		var z := (rng.randf() - 0.5) * 86.0 if is_stream else (-5.0 + rng.randf() * 54.0)

		if is_stream and absf(z - get_stream_center_z(x)) < 4.4:
			continue
		if is_city and z < 1.5 and absf(x) < 22.0:
			continue

		var y := _get_terrain_only_height(x, z)
		if y < WATER_LEVEL + 0.55:
			continue

		var blocked := false
		for zone in clear_zones:
			if Vector2(x - zone.x, z - zone.y).length() < zone.z:
				blocked = true
				break
		if blocked:
			continue

		if is_bamboo and i % 5 != 0:
			var grove := Node3D.new()
			grove.position = Vector3(x, y - 0.06, z)
			var stalks := 3 + (i % 3)
			for st_idx in range(stalks):
				var ox := rng.randf_range(-0.65, 0.65)
				var oz := rng.randf_range(-0.65, 0.65)
				var h := rng.randf_range(5.2, 8.8)
				var rad := rng.randf_range(0.055, 0.088)
				var stalk_root := Node3D.new()
				stalk_root.position = Vector3(ox, 0.0, oz)
				stalk_root.rotation = Vector3(rng.randf_range(-0.07, 0.07), rng.randf() * TAU, rng.randf_range(-0.07, 0.07))

				var cm := CylinderMesh.new()
				cm.top_radius = rad * 0.72
				cm.bottom_radius = rad
				cm.height = h
				cm.radial_segments = 7
				var smi := MeshInstance3D.new()
				smi.mesh = cm
				smi.material_override = bamboo_stalk_mat
				smi.position.y = h * 0.5
				stalk_root.add_child(smi)

				# Bamboo nodes (rings)
				var ring_mesh := CylinderMesh.new()
				ring_mesh.top_radius = rad * 1.18
				ring_mesh.bottom_radius = rad * 1.18
				ring_mesh.height = 0.05
				ring_mesh.radial_segments = 7
				for seg in range(1, 5):
					var ry := h * (float(seg) / 5.2)
					var rmi := MeshInstance3D.new()
					rmi.mesh = ring_mesh
					rmi.material_override = bamboo_node_mat
					rmi.position.y = ry
					stalk_root.add_child(rmi)

				# Airy bamboo leaf clusters near top (alpha-scissored cards)
				var b_fmat := foliage_mats[(i + st_idx) % foliage_mats.size()]
				for lf in range(3):
					var lp := MeshInstance3D.new()
					lp.mesh = leaf_cluster_mesh
					lp.material_override = b_fmat
					var lsc := rng.randf_range(0.55, 0.92)
					lp.scale = Vector3(lsc * 1.35, lsc * 0.55, lsc * 1.15)
					lp.position = Vector3(rng.randf_range(-0.45, 0.45), h * rng.randf_range(0.72, 0.98), rng.randf_range(-0.45, 0.45))
					lp.rotation.y = rng.randf() * TAU
					stalk_root.add_child(lp)
				grove.add_child(stalk_root)

			var col_body := StaticBody3D.new()
			col_body.collision_layer = 1
			var cs := CollisionShape3D.new()
			var cyl_shape := CylinderShape3D.new()
			cyl_shape.radius = 0.38
			cyl_shape.height = 4.0
			cs.shape = cyl_shape
			cs.position.y = 2.0
			col_body.add_child(cs)
			grove.add_child(col_body)
			_root.add_child(grove)
			harvestable_trees.append({
				"kind": "tree",
				"name": "山谷翠竹",
				"required_tool": "axe",
				"pos": Vector3(x, y + 1.0, z),
				"node": grove,
				"orig_scale": grove.scale,
				"col_body": col_body,
				"hp": 3,
				"max_hp": 3,
				"respawn": 0.0,
				"shake_t": 0.0,
			})
			continue

		var s := 0.85 + rng.randf() * 0.65

		if not cosmo_meshes.is_empty():
			var v_idx := i % cosmo_meshes.size()
			var rot_b := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), rng.randf() * TAU, rng.randf_range(-0.04, 0.04)))
			var tree_sc := Vector3(s * rng.randf_range(0.92, 1.12), s * rng.randf_range(0.90, 1.18), s * rng.randf_range(0.92, 1.12))
			var t_xform := Transform3D(rot_b.scaled(tree_sc), Vector3(x, y - 0.14, z))
			var inst_idx: int = (cosmo_buckets[v_idx] as Array).size()
			cosmo_buckets[v_idx].append(t_xform)

			var col_body := StaticBody3D.new()
			col_body.collision_layer = 1
			col_body.position = Vector3(x, y, z)
			var col := CollisionShape3D.new()
			var cyl_shape := CylinderShape3D.new()
			cyl_shape.radius = 0.32 * s
			cyl_shape.height = 2.8 * s
			col.shape = cyl_shape
			col.position.y = 1.4 * s
			col_body.add_child(col)
			_root.add_child(col_body)
			harvestable_trees.append({
				"kind": "tree",
				"name": "秋日枫树" if is_autumn else ("雪松" if is_snow else "林间松树"),
				"required_tool": "axe",
				"pos": Vector3(x, y + 1.1, z),
				"v_idx": v_idx,
				"inst_idx": inst_idx,
				"orig_xform": t_xform,
				"multimesh": null,
				"col_body": col_body,
				"hp": 3,
				"max_hp": 3,
				"respawn": 0.0,
				"shake_t": 0.0,
			})
			continue

		var tree := Node3D.new()
		tree.position = Vector3(x, y - 0.08, z)
		# Natural slight trunk lean
		tree.rotation = Vector3(rng.randf_range(-0.045, 0.045), rng.randf() * TAU, rng.randf_range(-0.045, 0.045))

		# Crooked organic bark-textured main trunk with root flare
		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_variants[i % trunk_variants.size()]
		trunk.material_override = trunk_mat
		var trunk_h_scale := s * (0.62 if (is_autumn and i % 3 != 0) else 1.0)
		trunk.scale = Vector3(s, trunk_h_scale, s)
		tree.add_child(trunk)

		var f_mat := foliage_mats[i % foliage_mats.size()]

		if is_autumn and i % 3 != 0:
			# Spreading wooden primary branches
			var branch_dirs: Array[Vector3] = [
				Vector3(0.45, 0.55, 0.15),
				Vector3(-0.42, 0.52, -0.22),
				Vector3(0.12, 0.58, -0.45),
			]
			for bdir: Vector3 in branch_dirs:
				var b_mesh := CylinderMesh.new()
				b_mesh.top_radius = 0.045 * s
				b_mesh.bottom_radius = 0.095 * s
				b_mesh.height = 1.25 * s
				b_mesh.radial_segments = 6
				var br := MeshInstance3D.new()
				br.mesh = b_mesh
				br.material_override = trunk_mat
				br.position = Vector3(bdir.x * 0.7, 2.05 + bdir.y * 0.55, bdir.z * 0.7) * s
				br.rotation = Vector3(bdir.z * 1.1, 0.0, -bdir.x * 1.1)
				tree.add_child(br)

			# Rich asymmetric layered autumn maple canopy using alpha-cutout foliage cards
			var clusters: Array[Vector4] = [
				Vector4(0.0, 3.05, 0.0, 1.42),
				Vector4(-0.90, 2.50, 0.45, 1.08),
				Vector4(0.92, 2.58, -0.38, 1.12),
				Vector4(0.22, 3.75, -0.18, 1.02),
				Vector4(-0.38, 2.70, -0.80, 0.96),
				Vector4(0.55, 2.42, 0.75, 0.92),
				Vector4(-0.48, 3.46, 0.36, 0.85),
			]
			for idx_c in range(clusters.size()):
				var c: Vector4 = clusters[idx_c]
				var puff := MeshInstance3D.new()
				puff.mesh = leaf_cluster_mesh
				puff.material_override = foliage_mats[(i + idx_c) % foliage_mats.size()]
				var sc_x := c.w * s * rng.randf_range(0.92, 1.18)
				var sc_y := c.w * s * rng.randf_range(0.75, 0.98)
				var sc_z := c.w * s * rng.randf_range(0.92, 1.18)
				puff.scale = Vector3(sc_x, sc_y, sc_z)
				puff.position = Vector3(c.x, c.y, c.z) * s
				puff.rotation = Vector3(rng.randf_range(-0.18, 0.18), rng.randf() * TAU, rng.randf_range(-0.18, 0.18))
				tree.add_child(puff)
		else:
			# Realistic multi-tier layered evergreen pine with alpha-scissored needle bough cards
			var base_y := 1.42 * s
			var tier_count := 4 if is_web else 6
			for t in range(tier_count):
				var tier := MeshInstance3D.new()
				tier.mesh = pine_tiers[t]
				tier.material_override = f_mat
				var tier_s := s * rng.randf_range(0.92, 1.12)
				tier.scale = Vector3(tier_s, s, tier_s)
				tier.position = Vector3(
					rng.randf_range(-0.08, 0.08) * s,
					base_y + float(t) * 0.74 * s,
					rng.randf_range(-0.08, 0.08) * s
				)
				tier.rotation = Vector3(
					rng.randf_range(-0.06, 0.06),
					rng.randf() * TAU + float(t) * 0.55,
					rng.randf_range(-0.06, 0.06)
				)
				tree.add_child(tier)

				if is_snow:
					var cap := MeshInstance3D.new()
					cap.mesh = snow_tiers[t]
					cap.material_override = snow_cap_mat
					cap.scale = tier.scale
					cap.position = tier.position + Vector3(0.0, 0.09 * s, 0.0)
					cap.rotation = tier.rotation
					tree.add_child(cap)

		# Native trunk physics collider
		var col_body := StaticBody3D.new()
		col_body.collision_layer = 1
		var col := CollisionShape3D.new()
		var cyl_shape := CylinderShape3D.new()
		cyl_shape.radius = 0.34 * s
		cyl_shape.height = 2.4 * s
		col.shape = cyl_shape
		col.position.y = 1.2 * s
		col_body.add_child(col)
		tree.add_child(col_body)

		_root.add_child(tree)
		harvestable_trees.append({
			"kind": "tree",
			"name": "秋日枫树" if is_autumn else ("雪松" if is_snow else "林间松树"),
			"required_tool": "axe",
			"pos": Vector3(x, y + 1.1, z),
			"node": tree,
			"orig_scale": tree.scale,
			"col_body": col_body,
			"hp": 3,
			"max_hp": 3,
			"respawn": 0.0,
			"shake_t": 0.0,
		})

	# Commit batched MultiMeshInstance3D forest for all CosmoTreeGen species variants
	var v_multimeshes: Dictionary = {}
	for v_idx in range(cosmo_meshes.size()):
		var xforms: Array = cosmo_buckets[v_idx]
		if xforms.is_empty():
			continue
		var tmm := MultiMesh.new()
		tmm.transform_format = MultiMesh.TRANSFORM_3D
		tmm.use_colors = false # Preserve baked CosmoTreeGen inner-canopy AO in vertex COLOR.r!
		tmm.mesh = cosmo_meshes[v_idx]
		tmm.instance_count = xforms.size()
		for j in range(xforms.size()):
			tmm.set_instance_transform(j, xforms[j] as Transform3D)
		var t_inst := MultiMeshInstance3D.new()
		t_inst.name = "CosmoForestVariant_%d" % v_idx
		t_inst.multimesh = tmm
		_root.add_child(t_inst)
		v_multimeshes[v_idx] = tmm

	for ht: Dictionary in harvestable_trees:
		if ht.has("v_idx") and v_multimeshes.has(int(ht["v_idx"])):
			ht["multimesh"] = v_multimeshes[int(ht["v_idx"])]


## Generates and caches realistic multi-branch CosmoTreeGen ArrayMeshes per biome (2 surfaces: Poly Haven bark + botanical leaf cards)
func _get_or_build_cosmo_tree_variants(biome_id: String, trunk_mat: Material, pal: Dictionary) -> Array[ArrayMesh]:
	if _cosmo_tree_cache.has(biome_id):
		return _cosmo_tree_cache[biome_id] as Array[ArrayMesh]

	var preset_specs: Array[Dictionary] = []
	match biome_id:
		"snowy_mountain":
			preset_specs = [
				{"path": "res://addons/cosmo_tree_gen/extra_presets/spruce.tres", "seed": 1041, "tint": Color(0.76, 0.86, 0.84, 1.0), "backlight": Color(0.45, 0.56, 0.54)},
				{"path": "res://addons/cosmo_tree_gen/extra_presets/pine.tres", "seed": 2087, "tint": Color(0.72, 0.82, 0.80, 1.0), "backlight": Color(0.42, 0.52, 0.50)},
				{"path": "res://addons/cosmo_tree_gen/extra_presets/winter_oak.tres", "seed": 3119, "tint": Color(0.88, 0.92, 0.96, 1.0), "backlight": Color(0.50, 0.55, 0.62)},
			]
		"autumn_valley":
			preset_specs = [
				{"path": "res://addons/cosmo_tree_gen/presets/ash.tres", "seed": 4127, "tint": Color(0.95, 0.44, 0.22, 1.0), "backlight": Color(0.72, 0.36, 0.14)},
				{"path": "res://addons/cosmo_tree_gen/extra_presets/cherry.tres", "seed": 5233, "tint": Color(0.96, 0.66, 0.22, 1.0), "backlight": Color(0.74, 0.52, 0.18)},
				{"path": "res://addons/cosmo_tree_gen/extra_presets/winter_oak.tres", "seed": 6311, "tint": Color(0.82, 0.52, 0.26, 1.0), "backlight": Color(0.55, 0.35, 0.18)},
				{"path": "res://addons/cosmo_tree_gen/extra_presets/pine.tres", "seed": 7451, "tint": Color(0.62, 0.72, 0.56, 1.0), "backlight": Color(0.35, 0.42, 0.26)},
			]
		"coastal_cliff":
			preset_specs = [
				{"path": "res://addons/cosmo_tree_gen/extra_presets/pine.tres", "seed": 8111, "tint": Color(0.74, 0.84, 0.72, 1.0), "backlight": Color(0.42, 0.52, 0.30)},
				{"path": "res://addons/cosmo_tree_gen/extra_presets/laurel.tres", "seed": 8222, "tint": Color(0.78, 0.88, 0.72, 1.0), "backlight": Color(0.45, 0.56, 0.32)},
			]
		"old_city_rain":
			preset_specs = [
				{"path": "res://addons/cosmo_tree_gen/presets/ash.tres", "seed": 9101, "tint": Color(0.66, 0.78, 0.68, 1.0), "backlight": Color(0.32, 0.42, 0.32)},
				{"path": "res://addons/cosmo_tree_gen/extra_presets/willow.tres", "seed": 9202, "tint": Color(0.68, 0.80, 0.68, 1.0), "backlight": Color(0.36, 0.48, 0.32)},
			]
		_:
			# lakeside & bamboo accent trees
			preset_specs = [
				{"path": "res://addons/cosmo_tree_gen/extra_presets/spruce.tres", "seed": 1103, "tint": Color(0.78, 0.88, 0.74, 1.0), "backlight": Color(0.42, 0.54, 0.30)},
				{"path": "res://addons/cosmo_tree_gen/extra_presets/pine.tres", "seed": 2207, "tint": Color(0.80, 0.90, 0.76, 1.0), "backlight": Color(0.44, 0.56, 0.32)},
				{"path": "res://addons/cosmo_tree_gen/presets/ash.tres", "seed": 3309, "tint": Color(0.86, 0.94, 0.76, 1.0), "backlight": Color(0.50, 0.60, 0.30)},
				{"path": "res://addons/cosmo_tree_gen/extra_presets/willow.tres", "seed": 4411, "tint": Color(0.84, 0.92, 0.74, 1.0), "backlight": Color(0.48, 0.58, 0.30)},
			]

	var out: Array[ArrayMesh] = []
	var gen_script_path := "res://addons/cosmo_tree_gen/core/cosmo_tree_gen.gd"
	if not ResourceLoader.exists(gen_script_path):
		return out
	var gen_script: Script = load(gen_script_path) as Script
	if gen_script == null:
		return out

	for spec: Dictionary in preset_specs:
		var p_path: String = str(spec["path"])
		if not ResourceLoader.exists(p_path):
			continue
		var preset_res: Resource = load(p_path) as Resource
		if preset_res == null:
			continue
		var gen: Node3D = gen_script.new() as Node3D
		if gen == null:
			continue
		gen.set("auto_generate", false)
		gen.set("combine_trunk_and_foliage", true)
		gen.set("generate_lod", false)
		gen.set("collision_type", 0)
		gen.set("foliage_collision_type", 0)
		gen.call("apply_preset", preset_res)
		gen.set("noise_seed", int(spec["seed"]))
		gen.set("trunk_material", trunk_mat)

		var existing_fmat: Variant = gen.get("foliage_material")
		if existing_fmat is ShaderMaterial:
			var fmat := (existing_fmat as ShaderMaterial).duplicate() as ShaderMaterial
			fmat.set_shader_parameter("albedo", spec["tint"] as Color)
			fmat.set_shader_parameter("backlight", spec["backlight"] as Color)
			fmat.set_shader_parameter("wind_strength", 0.08)
			fmat.set_shader_parameter("wind_speed", 1.15)
			if biome_id == "snowy_mountain":
				fmat.set_shader_parameter("snow_cover", 0.74)
			gen.set("foliage_material", fmat)

		gen.call("generate")
		var built: Array = gen.call("get_meshes", 0)
		if not built.is_empty():
			var first_mi: Variant = built[0]
			if first_mi is MeshInstance3D and (first_mi as MeshInstance3D).mesh is ArrayMesh:
				out.append((first_mi as MeshInstance3D).mesh as ArrayMesh)
		gen.free()

	_cosmo_tree_cache[biome_id] = out
	return out


func _build_ground_flora() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3041 if _biome["id"] == "lakeside" else (6199 if _biome["id"] == "snowy_mountain" else 8821)

	var is_snow: bool = _biome["id"] == "snowy_mountain"
	var is_autumn: bool = _biome["id"] == "autumn_valley"
	var is_stream: bool = _biome["water_mode"] == "stream"

	var city_quay := bool(_biome.get("has_city_skyline", false))
	# 1. Lush Dense Meadow Grass Sea (Alpha-Scissored Crossed-Quad MultiMesh + Distance Shrink Fade)
	var grass_tex := ProceduralTextures.create_grass_blade_texture(256)
	var pal: Dictionary = _biome["palette"]
	var ground_p: Color = pal["ground_primary"]
	var grass_base := Color(0.30, 0.46, 0.26) if is_snow else (Color(0.58, 0.42, 0.22) if is_autumn else Color(0.30, 0.46, 0.24))
	var grass_tip := Color(0.80, 0.86, 0.84) if is_snow else (Color(0.90, 0.66, 0.28) if is_autumn else Color(0.54, 0.70, 0.36))
	var grass_mat := _make_foliage_material(grass_base, grass_tip, 0.13, 0.56, 0.40, grass_tex, 0.36, true)
	grass_mat.set_shader_parameter("u_fade_start", 26.0)
	grass_mat.set_shader_parameter("u_fade_end", 48.0)
	grass_mat.set_shader_parameter("u_normal_up", 0.72)
	_grass_mat = grass_mat

	var clump_noise := FastNoiseLite.new()
	clump_noise.seed = 7717
	clump_noise.frequency = 0.085

	var grass_transforms: Array[Transform3D] = []
	var grass_colors: Array[Color] = []
	var is_web := OS.has_feature("web")
	var grass_attempts := (160 if is_snow else 320) if is_web else (1150 if is_snow else 13000)

	for i in range(grass_attempts):
		# Concentrate 72% of grass in the lush 28m foreground around cabin & shoreline, 28% across wider valley
		var near_ring := (i % 4 != 0)
		var spread := 34.0 if near_ring else 70.0
		var x := (camp_center.x if near_ring else 0.0) + (rng.randf() - 0.5) * spread
		var z := (
			(camp_center.y if near_ring else 0.0) + (rng.randf() - 0.5) * spread
			if is_stream
			else (-6.5 + rng.randf() * (34.0 if near_ring else 52.0))
		)
		if city_quay and absf(x) < 26.0 and z < 12.0:
			continue
		# Keep cabin interior & immediate doorway clear around camp_center
		if absf(x - camp_center.x) < 4.3 and absf(z - camp_center.y) < 3.8:
			continue
		if Vector2(x - (camp_center.x - 4.2), z - (camp_center.y + 2.8)).length() < 1.9:
			continue
		if is_stream and absf(z - get_stream_center_z(x)) < 2.2:
			continue
		var y := _get_terrain_only_height(x, z)
		if y < WATER_LEVEL + 0.28:
			continue
		# Thin out on the sandy shoreline band, keep the meadow lush further inland
		if y < WATER_LEVEL + 0.62 and rng.randf() > 0.18:
			continue

		var n_clump := clampf((clump_noise.get_noise_2d(x, z) + 1.0) * 0.5, 0.0, 1.0)
		var sc := rng.randf_range(0.86, 1.62) * lerpf(0.80, 1.24, n_clump)
		var b := Basis.from_euler(Vector3(0.0, rng.randf() * TAU, 0.0)).scaled(Vector3(sc, sc * rng.randf_range(0.75, 1.32), sc))
		grass_transforms.append(Transform3D(b, Vector3(x, y - 0.05, z)))
		var tint := rng.randf_range(0.82, 1.12)
		grass_colors.append(Color(tint, tint * rng.randf_range(0.96, 1.04), tint * 0.96, 1.0))

	if not grass_transforms.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _create_grass_tuft_mesh()
		mm.instance_count = grass_transforms.size()
		for i in range(grass_transforms.size()):
			mm.set_instance_transform(i, grass_transforms[i])
			mm.set_instance_color(i, grass_colors[i])
		_grass_multimesh = mm
		_grass_max_instances = grass_transforms.size()
		set_grass_density_scale(_grass_density_scale)
		var g_inst := MultiMeshInstance3D.new()
		g_inst.name = "GroundGrassTufts"
		g_inst.multimesh = mm
		g_inst.material_override = grass_mat
		g_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(g_inst)

	# 1.5 Wildflower patches (meadow biomes only, denser near the cabin)
	if not is_snow and not is_autumn:
		var flower_tex := ProceduralTextures.create_wildflower_texture(256)
		var flower_base := Color(0.34, 0.52, 0.26)
		var flower_tip := Color(0.72, 0.82, 0.46) if not city_quay else Color(0.56, 0.68, 0.42)
		var flower_mat := _make_foliage_material(flower_base, flower_tip, 0.14, 0.44, 0.30, flower_tex, 0.36, true)
		flower_mat.set_shader_parameter("u_fade_start", 22.0)
		flower_mat.set_shader_parameter("u_fade_end", 40.0)
		flower_mat.set_shader_parameter("u_normal_up", 0.60)
		var flower_noise := FastNoiseLite.new()
		flower_noise.seed = 5521
		flower_noise.frequency = 0.11
		var flower_transforms: Array[Transform3D] = []
		var flower_colors: Array[Color] = []
		var flower_attempts := 90 if is_web else 1100
		for i in range(flower_attempts):
			var near := i % 4 != 0
			var spread_f := 26.0 if near else 58.0
			var fx := (camp_center.x if near else 0.0) + (rng.randf() - 0.5) * spread_f
			var fz := (
				(camp_center.y if near else 0.0) + (rng.randf() - 0.5) * spread_f
				if is_stream
				else (-4.0 + rng.randf() * (26.0 if near else 44.0))
			)
			if city_quay and absf(fx) < 26.0 and fz < 12.0:
				continue
			if absf(fx - camp_center.x) < 4.6 and absf(fz - camp_center.y) < 4.0:
				continue
			if is_stream and absf(fz - get_stream_center_z(fx)) < 2.4:
				continue
			var fy := _get_terrain_only_height(fx, fz)
			if fy < WATER_LEVEL + 0.55:
				continue
			var patch := clampf((flower_noise.get_noise_2d(fx, fz) + 1.0) * 0.5, 0.0, 1.0)
			if patch < 0.52:
				continue
			var fsc := rng.randf_range(0.62, 1.05) * lerpf(0.8, 1.15, patch)
			var fb := Basis.from_euler(Vector3(0.0, rng.randf() * TAU, 0.0)).scaled(Vector3(fsc, fsc * rng.randf_range(0.85, 1.2), fsc))
			flower_transforms.append(Transform3D(fb, Vector3(fx, fy - 0.03, fz)))
			var ft := rng.randf_range(0.88, 1.10)
			flower_colors.append(Color(ft, ft * rng.randf_range(0.95, 1.05), ft, 1.0))
		if not flower_transforms.is_empty():
			var fmm := MultiMesh.new()
			fmm.transform_format = MultiMesh.TRANSFORM_3D
			fmm.use_colors = true
			fmm.mesh = _create_grass_tuft_mesh()
			fmm.instance_count = flower_transforms.size()
			for i in range(flower_transforms.size()):
				fmm.set_instance_transform(i, flower_transforms[i])
				fmm.set_instance_color(i, flower_colors[i])
			var f_inst := MultiMeshInstance3D.new()
			f_inst.name = "GroundWildflowers"
			f_inst.multimesh = fmm
			f_inst.material_override = flower_mat
			f_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_root.add_child(f_inst)

	# 2. Waterfront Swaying Reeds along shore / stream banks
	var reed_base := Color(0.42, 0.48, 0.44) if is_snow else (Color(0.46, 0.42, 0.24) if is_autumn else Color(0.24, 0.42, 0.24))
	var reed_tip := Color(0.76, 0.78, 0.74) if is_snow else (Color(0.76, 0.64, 0.36) if is_autumn else Color(0.52, 0.64, 0.34))
	var reed_mat := _make_foliage_material(reed_base, reed_tip, 0.20, 1.05, 0.34)

	var reed_transforms: Array[Transform3D] = []
	for _i in range(60 if is_web else 160):
		var x := (rng.randf() - 0.5) * 62.0
		if city_quay and absf(x) < 26.0:
			continue
		if is_stream and absf(x) < 2.2:
			continue
		var z := (
			get_stream_center_z(x) + (1.0 if rng.randf() > 0.5 else -1.0) * rng.randf_range(1.65, 3.0)
			if is_stream
			else get_lake_edge_z(x) + rng.randf_range(-0.65, 1.55)
		)
		var y := _get_terrain_only_height(x, z)
		if y < WATER_LEVEL - 0.15 or y > WATER_LEVEL + 0.85:
			continue
		var sc := rng.randf_range(0.85, 1.35)
		var b := Basis.from_euler(Vector3(0.0, rng.randf() * TAU, 0.0)).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.25), sc))
		if Vector2(x, z).distance_squared_to(camp_center) < 22.0:
			continue
		reed_transforms.append(Transform3D(b, Vector3(x, y - 0.05, z)))

	if not reed_transforms.is_empty():
		var rmm := MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.use_colors = true
		rmm.mesh = _create_reed_clump_mesh()
		rmm.instance_count = reed_transforms.size()
		for i in range(reed_transforms.size()):
			rmm.set_instance_transform(i, reed_transforms[i])
			var t := rng.randf_range(0.88, 1.10)
			rmm.set_instance_color(i, Color(t, t, t, 1.0))
		var r_inst := MultiMeshInstance3D.new()
		r_inst.name = "WaterfrontReeds"
		r_inst.multimesh = rmm
		r_inst.material_override = reed_mat
		r_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(r_inst)

	# 3. Realistic Forest Ferns & Shrubs (CC0 Poly Haven .glb, with alpha-card fallback — zero smooth spheres!)
	var bush_scene := _load_nature_glb("res://assets/models/nature/bush_shrub.glb")
	if bush_scene != null and not is_web:
		var bush_count := 38 if is_snow else 56
		var placed_bushes := 0
		for _i in range(bush_count * 2):
			if placed_bushes >= bush_count:
				break
			var x := (rng.randf() - 0.5) * 66.0
			var z := (rng.randf() - 0.5) * 60.0 if is_stream else (-5.5 + rng.randf() * 44.0)
			if absf(x - camp_center.x) < 5.6 and absf(z - camp_center.y) < 4.8:
				continue
			if is_stream and absf(z - get_stream_center_z(x)) < 3.0:
				continue
			var y := _get_terrain_only_height(x, z)
			if y < WATER_LEVEL + 0.45:
				continue
			var inst := bush_scene.instantiate()
			if inst is Node3D:
				var n3 := inst as Node3D
				var sc := rng.randf_range(0.75, 1.55)
				n3.position = Vector3(x, y - 0.03, z)
				n3.rotation = Vector3(rng.randf_range(-0.08, 0.08), rng.randf() * TAU, rng.randf_range(-0.08, 0.08))
				n3.scale = Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc)
				_root.add_child(n3)
				placed_bushes += 1
	else:
		var bush_tex := ProceduralTextures.create_pine_bough_texture(256)
		var bush_base := Color(0.24, 0.40, 0.32) if is_snow else (Color(0.58, 0.34, 0.20) if is_autumn else Color(0.22, 0.42, 0.24))
		var bush_tip := Color(0.86, 0.92, 0.96) if is_snow else (Color(0.86, 0.58, 0.26) if is_autumn else Color(0.42, 0.62, 0.32))
		var bush_mat := _make_foliage_material(bush_base, bush_tip, 0.06, 0.75, 0.28, bush_tex, 0.40, true)
		var bush_mesh := _create_foliage_card_cluster_mesh(0.55)

		var bush_transforms: Array[Transform3D] = []
		var bush_colors: Array[Color] = []
		for _i in range(70):
			var x := (rng.randf() - 0.5) * 66.0
			var z := (rng.randf() - 0.5) * 60.0 if is_stream else (-5.5 + rng.randf() * 44.0)
			if absf(x - camp_center.x) < 5.6 and absf(z - camp_center.y) < 4.8:
				continue
			if is_stream and absf(z - get_stream_center_z(x)) < 3.0:
				continue
			var y := _get_terrain_only_height(x, z)
			if y < WATER_LEVEL + 0.5:
				continue
			var sc := rng.randf_range(0.75, 1.35)
			var b := Basis.from_euler(Vector3(0.0, rng.randf() * TAU, 0.0)).scaled(Vector3(sc * 1.15, sc * 0.85, sc))
			bush_transforms.append(Transform3D(b, Vector3(x, y + 0.28 * sc, z)))
			var v := rng.randf_range(0.84, 1.12)
			bush_colors.append(Color(v, v, v, 1.0))

		if not bush_transforms.is_empty():
			var bmm := MultiMesh.new()
			bmm.transform_format = MultiMesh.TRANSFORM_3D
			bmm.use_colors = true
			bmm.mesh = bush_mesh
			bmm.instance_count = bush_transforms.size()
			for i in range(bush_transforms.size()):
				bmm.set_instance_transform(i, bush_transforms[i])
				bmm.set_instance_color(i, bush_colors[i])
			var b_inst := MultiMeshInstance3D.new()
			b_inst.name = "ForestBushes"
			b_inst.multimesh = bmm
			b_inst.material_override = bush_mat
			_root.add_child(b_inst)

	# 3.5. Mossy Fallen Forest Logs (Poly Haven CC0 dead_tree_trunk .glb)
	var log_scene := _load_nature_glb("res://assets/models/nature/fallen_log.glb")
	if log_scene != null and not is_web:
		var placed_logs := 0
		for _i in range(28):
			if placed_logs >= 9:
				break
			var x := (rng.randf() - 0.5) * 60.0
			var z := (rng.randf() - 0.5) * 54.0 if is_stream else (-4.5 + rng.randf() * 42.0)
			if Vector2(x - camp_center.x, z - camp_center.y).length() < 8.0:
				continue
			if is_stream and absf(z - get_stream_center_z(x)) < 3.6:
				continue
			var y := _get_terrain_only_height(x, z)
			if y < WATER_LEVEL + 0.55:
				continue
			var l_inst := log_scene.instantiate()
			if l_inst is Node3D:
				var ln := l_inst as Node3D
				var sc := rng.randf_range(0.65, 1.25)
				ln.position = Vector3(x, y - 0.06, z)
				ln.rotation = Vector3(rng.randf_range(-0.08, 0.08), rng.randf() * TAU, rng.randf_range(-0.08, 0.08))
				ln.scale = Vector3(sc, sc, sc)
				_root.add_child(ln)
				placed_logs += 1

	# 4. Biome Ground Detail: Realistic CC0 Fieldstones & Mossy Meadow Pebbles
	if not is_snow:
		var glb_pebbles: Array[PackedScene] = []
		if not is_web:
			var pr1 := _load_nature_glb("res://assets/models/nature/boulder_rock_1.glb")
			var pr2 := _load_nature_glb("res://assets/models/nature/boulder_rock_2.glb")
			if pr1 != null:
				glb_pebbles.append(pr1)
			if pr2 != null:
				glb_pebbles.append(pr2)

		var rock_tint: Color = (pal["rock_color"] as Color).darkened(0.14)
		var pebble_mat := ProceduralTextures.make_material(
			"stone_wall", rock_tint, 0.90, 0.04, Vector3(1.2, 1.2, 1.2), "stone_wall_normal", 0.9, true, "stone_wall_rough"
		)
		var pebble_mesh := _create_natural_rock_mesh(971)

		var placed_glb := 0
		var mm_xforms: Array[Transform3D] = []
		for i in range(95):
			var x := (rng.randf() - 0.5) * 54.0
			var z := (rng.randf() - 0.5) * 48.0 if is_stream else (-5.5 + rng.randf() * 38.0)
			if Vector2(x - camp_center.x, z - camp_center.y).length() < 5.5:
				continue
			if is_stream and absf(z - get_stream_center_z(x)) < 2.6:
				continue
			var y := _get_terrain_only_height(x, z)
			if y < WATER_LEVEL + 0.42:
				continue

			# Place real CC0 Poly Haven boulder models as medium fieldstones (first 36)
			if not glb_pebbles.is_empty() and placed_glb < 36:
				var p_inst := glb_pebbles[placed_glb % glb_pebbles.size()].instantiate()
				if p_inst is Node3D:
					var pn := p_inst as Node3D
					var sc := rng.randf_range(0.14, 0.30)
					pn.position = Vector3(x, y - 0.03, z)
					pn.rotation = Vector3(rng.randf_range(-0.22, 0.22), rng.randf() * TAU, rng.randf_range(-0.22, 0.22))
					pn.scale = Vector3(sc * rng.randf_range(0.85, 1.25), sc * rng.randf_range(0.65, 1.05), sc * rng.randf_range(0.85, 1.25))
					_root.add_child(pn)
					placed_glb += 1
					continue

			# Remaining micro-stones batched in MultiMesh using sculpted organic rock mesh + CC0 stone PBR
			var sc_m := rng.randf_range(0.10, 0.22)
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(
				Vector3(sc_m * rng.randf_range(0.85, 1.3), sc_m * rng.randf_range(0.55, 0.9), sc_m * rng.randf_range(0.85, 1.3))
			)
			mm_xforms.append(Transform3D(b, Vector3(x, y + 0.01, z)))

		if not mm_xforms.is_empty():
			var amm := MultiMesh.new()
			amm.transform_format = MultiMesh.TRANSFORM_3D
			amm.mesh = pebble_mesh
			amm.instance_count = mm_xforms.size()
			for i in range(mm_xforms.size()):
				amm.set_instance_transform(i, mm_xforms[i])
			var a_inst := MultiMeshInstance3D.new()
			a_inst.name = "GroundFieldstones"
			a_inst.multimesh = amm
			a_inst.material_override = pebble_mat
			a_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_root.add_child(a_inst)


## Extracts centered mesh parts from a scanned Poly Haven .glb for MultiMesh scattering.
func _load_glb_parts(path: String) -> Array[Dictionary]:
	if _glb_mesh_cache.has(path):
		return _glb_mesh_cache[path] as Array[Dictionary]
	var out: Array[Dictionary] = []
	var scene := _load_nature_glb(path)
	if scene != null:
		var inst := scene.instantiate()
		if inst is Node3D:
			for child in (inst as Node3D).find_children("*", "MeshInstance3D", true, false):
				var mi := child as MeshInstance3D
				if mi.mesh == null:
					continue
				var mat: Material = mi.get_active_material(0)
				if mat == null and mi.mesh.get_surface_count() > 0:
					mat = mi.mesh.surface_get_material(0)
				var aabb := mi.mesh.get_aabb()
				out.append({
					"mesh": mi.mesh,
					"material": mat,
					"height": maxf(0.05, aabb.size.y),
					"radius": maxf(0.05, maxf(aabb.size.x, aabb.size.z) * 0.5),
				})
		inst.free()
	_glb_mesh_cache[path] = out
	return out


func _scatter_multimesh(parts: Array[Dictionary], node_name: String, transforms: Array[Transform3D], cast_shadow: bool = false) -> void:
	if parts.is_empty() or transforms.is_empty():
		return
	for p_idx in range(parts.size()):
		var part: Dictionary = parts[p_idx]
		var xforms: Array[Transform3D] = []
		for i in range(transforms.size()):
			if i % parts.size() == p_idx:
				xforms.append(transforms[i])
		if xforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part["mesh"] as Mesh
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		var inst := MultiMeshInstance3D.new()
		inst.name = "%s_%d" % [node_name, p_idx]
		inst.multimesh = mm
		var mat: Variant = part.get("material")
		if mat is Material:
			inst.material_override = mat as Material
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(inst)


## v0.28 ground scatter: mossy rocks, stumps, dry twigs, meadow shrubs and seashells (scanned CC0 .glb, MultiMesh batched)
func _build_ground_scatter() -> void:
	if OS.has_feature("web"):
		return
	var rng := RandomNumberGenerator.new()
	var biome_id: String = str(_biome["id"])
	rng.seed = 17491 if biome_id == "lakeside" else (28903 if biome_id == "snowy_mountain" else (33767 if biome_id == "autumn_valley" else (41193 if biome_id == "coastal_lighthouse" else 52341)))
	var is_snow: bool = biome_id == "snowy_mountain"
	var is_stream: bool = _biome["water_mode"] == "stream"
	var is_city: bool = bool(_biome.get("has_city_skyline", false))
	var is_coastal: bool = bool(_biome.get("has_lighthouse", false))

	var spots: Dictionary = _biome["scavenge_coords"]
	var blocked_points: Array[Vector3] = [Vector3(camp_center.x, camp_center.y, 5.8)]
	for key in spots:
		var sc: Vector2 = spots[key]
		blocked_points.append(Vector3(sc.x, sc.y, 3.4))

	var blocked := func(x: float, z: float, y: float, pad: float) -> bool:
		if y < WATER_LEVEL + 0.35:
			return true
		if absf(x - camp_center.x) < 4.8 + pad and absf(z - camp_center.y) < 4.2 + pad:
			return true
		if is_stream and absf(z - get_stream_center_z(x)) < 2.4 + pad:
			return true
		if is_city and absf(x) < 26.0 and z < 12.0:
			return true
		for bp in blocked_points:
			if Vector2(x - bp.x, z - bp.y).length() < bp.z + pad:
				return true
		return false

	var sample_pos := func(spread: float, z_center: float, z_span: float) -> Vector2:
		var x := (rng.randf() - 0.5) * spread
		var z := (rng.randf() - 0.5) * spread if is_stream else (z_center + rng.randf() * z_span)
		return Vector2(x, z)

	# 1. Mossy rocks (6 scanned variants) — natural ground cover, more on snowy/coastal/bamboo biomes
	var moss_parts := _load_glb_parts("res://assets/models/nature/moss_rocks.glb")
	if not moss_parts.is_empty():
		var rock_xforms: Array[Transform3D] = []
		var rock_target := 26 if is_snow else (34 if is_coastal else 44)
		for _i in range(rock_target * 5):
			if rock_xforms.size() >= rock_target:
				break
			var p: Vector2 = sample_pos.call(64.0, -5.0, 46.0)
			var y := _get_terrain_only_height(p.x, p.y)
			if blocked.call(p.x, p.y, y, 0.4):
				continue
			var part: Dictionary = moss_parts[rock_xforms.size() % moss_parts.size()]
			var target_r := rng.randf_range(0.22, 0.62) if not is_coastal else rng.randf_range(0.3, 0.85)
			var s := target_r / maxf(float(part["radius"]), 0.1)
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12))).scaled(Vector3(s, s * rng.randf_range(0.75, 1.15), s))
			rock_xforms.append(Transform3D(b, Vector3(p.x, y - float(part["height"]) * s * 0.12, p.y)))
		_scatter_multimesh(moss_parts, "MossyRocks", rock_xforms)

	# 2. Meadow shrubs (4 scanned variants) — replaces sparse procedural bushes on natural biomes
	var shrub_parts := _load_glb_parts("res://assets/models/nature/shrub_meadow.glb")
	if not shrub_parts.is_empty() and not is_snow:
		var shrub_xforms: Array[Transform3D] = []
		var shrub_target := 120 if biome_id == "bamboo_valley" else 80
		for _i in range(shrub_target * 4):
			if shrub_xforms.size() >= shrub_target:
				break
			var near := (shrub_xforms.size() % 3) != 0
			var p: Vector2 = sample_pos.call(34.0 if near else 68.0, -4.0, 30.0 if near else 48.0)
			var y := _get_terrain_only_height(p.x, p.y)
			if blocked.call(p.x, p.y, y, 0.2):
				continue
			var part: Dictionary = shrub_parts[shrub_xforms.size() % shrub_parts.size()]
			var h_target := rng.randf_range(0.32, 0.72)
			var s := h_target / maxf(float(part["height"]), 0.1)
			var b := Basis.from_euler(Vector3(0.0, rng.randf() * TAU, 0.0)).scaled(Vector3(s, s, s))
			shrub_xforms.append(Transform3D(b, Vector3(p.x, y - 0.02, p.y)))
		_scatter_multimesh(shrub_parts, "MeadowShrubs", shrub_xforms)

	# 3. Dry twigs & fallen branches scattered on the forest floor
	var twig_parts := _load_glb_parts("res://assets/models/nature/dry_branches.glb")
	if not twig_parts.is_empty():
		var twig_xforms: Array[Transform3D] = []
		var twig_target := 16 if is_snow else 26
		for _i in range(twig_target * 5):
			if twig_xforms.size() >= twig_target:
				break
			var p: Vector2 = sample_pos.call(58.0, -4.0, 44.0)
			var y := _get_terrain_only_height(p.x, p.y)
			if blocked.call(p.x, p.y, y, 0.2):
				continue
			var part: Dictionary = twig_parts[twig_xforms.size() % twig_parts.size()]
			var s := rng.randf_range(0.75, 1.45)
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1))).scaled(Vector3(s, s, s))
			twig_xforms.append(Transform3D(b, Vector3(p.x, y + 0.015, p.y)))
		_scatter_multimesh(twig_parts, "DryTwigs", twig_xforms)

	# 4. Tree stumps near forest edges (not on snow)
	var stump_parts := _load_glb_parts("res://assets/models/nature/tree_stump.glb")
	if not stump_parts.is_empty() and not is_snow:
		var stump_xforms: Array[Transform3D] = []
		var stump_target := 4 if is_city else 7
		for _i in range(stump_target * 8):
			if stump_xforms.size() >= stump_target:
				break
			var p: Vector2 = sample_pos.call(52.0, -2.0, 38.0)
			if Vector2(p.x - camp_center.x, p.y - camp_center.y).length() < 9.5:
				continue
			var y := _get_terrain_only_height(p.x, p.y)
			if blocked.call(p.x, p.y, y, 0.8):
				continue
			var part: Dictionary = stump_parts[0]
			var s := rng.randf_range(0.55, 0.95) / maxf(float(part["radius"]), 0.3)
			s = clampf(s, 0.5, 1.6)
			var b := Basis.from_euler(Vector3(0.0, rng.randf() * TAU, 0.0)).scaled(Vector3(s, s, s))
			stump_xforms.append(Transform3D(b, Vector3(p.x, y - float(part["height"]) * s * 0.28, p.y)))
		_scatter_multimesh(stump_parts, "TreeStumps", stump_xforms, true)

	# 5. Seashells along the sandy shoreline of coastal / lakeside biomes
	if is_coastal or biome_id == "lakeside":
		var shell_parts := _load_glb_parts("res://assets/models/nature/seashell.glb")
		if not shell_parts.is_empty():
			var shell_xforms: Array[Transform3D] = []
			var shell_target := 26 if is_coastal else 12
			for _i in range(shell_target * 8):
				if shell_xforms.size() >= shell_target:
					break
				var x := (rng.randf() - 0.5) * 54.0
				var z := get_lake_edge_z(x) + rng.randf_range(0.2, 2.6)
				var y := _get_terrain_only_height(x, z)
				if y < WATER_LEVEL + 0.06 or y > WATER_LEVEL + 0.75:
					continue
				if Vector2(x - camp_center.x, z - camp_center.y).length() < 5.2:
					continue
				var part: Dictionary = shell_parts[0]
				var s := rng.randf_range(0.55, 1.15) / maxf(float(part["radius"]), 0.05)
				var b := Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))).scaled(Vector3(s, s, s))
				shell_xforms.append(Transform3D(b, Vector3(x, y + 0.012, z)))
			_scatter_multimesh(shell_parts, "ShoreSeashells", shell_xforms)


func _build_shore_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9187

	var pal: Dictionary = _biome["palette"]
	var rock_mat := ProceduralTextures.make_material(
		"stone_wall", pal["rock_color"], 0.88, 0.04, Vector3(0.8, 0.8, 0.8), "stone_wall_normal", 0.95, true
	)
	var is_stream: bool = _biome["water_mode"] == "stream"
	var is_web := OS.has_feature("web")

	# Prefer real CC0 Poly Haven weathered boulder .glb models, with sculpted procedural fallback
	var glb_rocks: Array[PackedScene] = []
	if not is_web:
		var r1 := _load_nature_glb("res://assets/models/nature/boulder_rock_1.glb")
		var r2 := _load_nature_glb("res://assets/models/nature/boulder_rock_2.glb")
		if r1 != null:
			glb_rocks.append(r1)
		if r2 != null:
			glb_rocks.append(r2)

	var rock_meshes: Array[ArrayMesh] = []
	if glb_rocks.is_empty():
		rock_meshes = [
			_create_natural_rock_mesh(901),
			_create_natural_rock_mesh(902),
			_create_natural_rock_mesh(903),
		]

	for i in range(36):
		var x := (rng.randf() - 0.5) * 68.0
		var z := (
			get_stream_center_z(x) + (1.0 if rng.randf() > 0.5 else -1.0) * (1.8 + rng.randf() * 1.9)
			if is_stream
			else (-9.0 + rng.randf() * 7.5)
		)
		if Vector2(x - camp_center.x, z - camp_center.y).length() < 5.5:
			continue
		if is_stream and absf(x) < 2.2:
			continue

		var y := _get_terrain_only_height(x, z)
		var sx := 0.55 + rng.randf() * 0.95
		var sy := 0.42 + rng.randf() * 0.62
		var sz := 0.52 + rng.randf() * 0.90

		var rock_visual: Node3D = null
		if not glb_rocks.is_empty():
			var inst := glb_rocks[i % glb_rocks.size()].instantiate()
			if inst is Node3D:
				var rock_n := inst as Node3D
				var base_sc := 0.68 if (i % glb_rocks.size() == 0) else 0.85
				rock_n.scale = Vector3(sx, sy, sz) * base_sc
				rock_n.position = Vector3(x, y - 0.08, z)
				rock_n.rotation = Vector3(rng.randf_range(-0.14, 0.14), rng.randf() * TAU, rng.randf_range(-0.14, 0.14))
				_root.add_child(rock_n)
				rock_visual = rock_n
		else:
			var rock := MeshInstance3D.new()
			rock.mesh = rock_meshes[i % rock_meshes.size()]
			rock.material_override = rock_mat
			rock.scale = Vector3(sx, sy, sz)
			rock.position = Vector3(x, y + sy * 0.16, z)
			rock.rotation = Vector3(rng.randf_range(-0.22, 0.22), rng.randf() * TAU, rng.randf_range(-0.22, 0.22))
			_root.add_child(rock)
			rock_visual = rock

		var rock_col: StaticBody3D = null
		if sx > 0.85:
			var body := StaticBody3D.new()
			body.collision_layer = 1
			body.position = Vector3(x, y + sy * 0.3, z)
			var col := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = sx * 0.46
			col.shape = sp
			body.add_child(col)
			_root.add_child(body)
			rock_col = body

		if rock_visual != null:
			harvestable_rocks.append({
				"kind": "rock",
				"name": "野外岩石",
				"required_tool": "pickaxe",
				"pos": Vector3(x, y + 0.45, z),
				"node": rock_visual,
				"orig_scale": rock_visual.scale,
				"col_body": rock_col,
				"hp": 3,
				"max_hp": 3,
				"respawn": 0.0,
				"shake_t": 0.0,
			})


## Generates an angular, naturally weathered boulder mesh instead of a uniform sphere
func _create_natural_rock_mesh(seed_val: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 1.65
	noise.fractal_octaves = 3

	var lat_steps := 7
	var lon_steps := 10
	var grid: Array[Array] = []
	for iy in range(lat_steps + 1):
		var row: Array[Vector3] = []
		var v := float(iy) / float(lat_steps)
		var phi := v * PI
		for ix in range(lon_steps):
			var u := float(ix) / float(lon_steps)
			var theta := u * TAU
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var n := noise.get_noise_3d(dir.x, dir.y, dir.z)
			var rad := 0.62 * (0.78 + absf(n) * 0.42 + n * 0.14)
			var pos := dir * rad
			# Slightly flatten bottom so boulder sits naturally in soil/shore
			if pos.y < -0.18:
				pos.y = lerpf(pos.y, -0.22, 0.55)
			row.append(pos)
		grid.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iy in range(lat_steps):
		for ix in range(lon_steps):
			var nx := (ix + 1) % lon_steps
			var p0: Vector3 = grid[iy][ix]
			var p1: Vector3 = grid[iy][nx]
			var p2: Vector3 = grid[iy + 1][ix]
			var p3: Vector3 = grid[iy + 1][nx]

			st.set_uv(Vector2(float(ix) / float(lon_steps), float(iy) / float(lat_steps)))
			st.add_vertex(p0)
			st.set_uv(Vector2(float(ix + 1) / float(lon_steps), float(iy) / float(lat_steps)))
			st.add_vertex(p1)
			st.set_uv(Vector2(float(ix) / float(lon_steps), float(iy + 1) / float(lat_steps)))
			st.add_vertex(p2)

			st.set_uv(Vector2(float(ix + 1) / float(lon_steps), float(iy) / float(lat_steps)))
			st.add_vertex(p1)
			st.set_uv(Vector2(float(ix + 1) / float(lon_steps), float(iy + 1) / float(lat_steps)))
			st.add_vertex(p3)
			st.set_uv(Vector2(float(ix) / float(lon_steps), float(iy + 1) / float(lat_steps)))
			st.add_vertex(p2)

	st.generate_normals()
	return st.commit()


func has_splat_material() -> bool:
	return _terrain_splat_mat != null


func push_snow_footprint(x: float, z: float, yaw: float) -> void:
	if _terrain_splat_mat == null:
		return
	_footprint_pushes.append({"x": x, "z": z, "yaw": yaw, "age": 0.0})
	while _footprint_pushes.size() > FOOTPRINT_MAX:
		_footprint_pushes.pop_front()


func clear_snow_footprints() -> void:
	_footprint_pushes.clear()


func _update_footprint_uniforms(elapsed: float) -> void:
	if _terrain_splat_mat == null:
		return
	var dt := clampf(elapsed - _last_elapsed, 0.0, 0.25)
	_last_elapsed = elapsed
	if dt > 0.0:
		for i in range(_footprint_pushes.size() - 1, -1, -1):
			var age: float = float(_footprint_pushes[i]["age"]) + dt
			if age >= FOOTPRINT_LIFETIME:
				_footprint_pushes.remove_at(i)
			else:
				_footprint_pushes[i]["age"] = age
	var packed: Array[Vector4] = []
	var max_fade := 0.0
	for item: Dictionary in _footprint_pushes:
		var age: float = float(item["age"])
		var fade := 1.0 - smoothstep(FOOTPRINT_LIFETIME * 0.45, FOOTPRINT_LIFETIME, age)
		packed.append(Vector4(float(item["x"]), float(item["z"]), float(item["yaw"]), fade))
		max_fade = maxf(max_fade, fade)
	while packed.size() < FOOTPRINT_MAX:
		packed.append(Vector4.ZERO)
	_terrain_splat_mat.set_shader_parameter("u_footprints", packed)
	_terrain_splat_mat.set_shader_parameter("u_footprint_count", float(_footprint_pushes.size()))
	_terrain_splat_mat.set_shader_parameter("u_footprint_fade", max_fade if _footprint_pushes.size() > 0 else 0.0)


func update_water(elapsed: float, sun_dir: Vector3, sky_color: Color, night_factor: float, rain_intensity: float = 0.0, weather: String = "") -> void:
	# Persistent wetness: tracks rain intensity with fast wetting and slow drying
	var target_wet := clampf(rain_intensity, 0.0, 1.0)
	var wet_dt := clampf(elapsed - _wet_last_elapsed, 0.0, 0.25) if _wet_last_elapsed >= 0.0 else 0.016
	_wet_last_elapsed = elapsed
	var wet_rate := 1.8 if target_wet > _wetness else 0.09
	_wetness = move_toward(_wetness, target_wet, wet_dt * wet_rate)
	if _water_mat != null:
		_water_mat.set_shader_parameter("u_time", elapsed)
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam != null:
			_water_mat.set_shader_parameter("u_projection", cam.get_camera_projection())
			_water_mat.set_shader_parameter("u_view", cam.global_transform.affine_inverse())
		_water_mat.set_shader_parameter("u_sun_dir", sun_dir)
		_water_mat.set_shader_parameter("u_sky_color", sky_color)
		_water_mat.set_shader_parameter("u_night_factor", night_factor)
		_water_mat.set_shader_parameter("u_rain_intensity", rain_intensity)
		var wind_strength := 0.30
		if weather == "heavy_rain":
			wind_strength = 0.85
		elif weather == "rain":
			wind_strength = 0.65
		elif weather == "snow":
			wind_strength = 0.42
		_water_mat.set_shader_parameter("u_wind_strength", wind_strength)
		_water_mat.set_shader_parameter(
			"u_spec_color",
			Color.hex(0xdbeeffff) if night_factor > 0.5 else Color.hex(0xfff5dcff)
		)

	# Dynamic rain wetness on terrain (glossy wet asphalt in city, darkened damp earth in nature)
	if _terrain_mat is StandardMaterial3D:
		var std_mat := _terrain_mat as StandardMaterial3D
		var is_city: bool = bool(_biome.get("has_city_skyline", false))
		var wet_rough := 0.22 if is_city else 0.58
		std_mat.roughness = lerpf(_terrain_base_roughness, wet_rough, _wetness)
		var damp_tint := lerpf(1.0, 0.76 if is_city else 0.88, _wetness)
		std_mat.albedo_color = Color(damp_tint, damp_tint, damp_tint, 1.0)

	if _terrain_splat_mat != null:
		_terrain_splat_mat.set_shader_parameter("u_wetness", _wetness)
		# Non-snow biomes accumulate a light snow blanket during snowfall and melt it back afterwards
		var snow_target := 0.0
		if _biome["id"] != "snowy_mountain" and weather == "snow":
			snow_target = 0.62
		if weather != _snow_weather_prev:
			_snow_weather_prev = weather
			if snow_target <= 0.0:
				_snow_boost = minf(_snow_boost, 0.25)
		_snow_boost = move_toward(_snow_boost, snow_target, 0.06)
		_terrain_splat_mat.set_shader_parameter("u_snow", clampf(maxf(_snow_cover, _snow_boost), 0.0, 1.0))
		_update_footprint_uniforms(elapsed)

	if _grass_mat != null:
		_grass_mat.set_shader_parameter("u_trample_pos", _trample_pos)
		_grass_mat.set_shader_parameter("u_trample_strength", 1.0 if _trample_active else 0.0)

	if _puddle_mat != null:
		var lamps := smoothstep(0.20, 0.72, night_factor)
		_quay_bulb.emission_energy_multiplier = lamps * 3.0
		_quay_halo.albedo_color.a = lamps * (0.018 + rain_intensity * 0.065)
		for light: OmniLight3D in _quay_lights:
			light.light_energy = lamps * 1.95
		var puddle_alpha := clampf(0.16 + rain_intensity * 0.56, 0.0, 0.74)
		_puddle_mat.albedo_color = Color(0.06, 0.09, 0.14, puddle_alpha)

	if _lighthouse_beam_pivot != null:
		_lighthouse_beam_pivot.rotation.y = elapsed * 0.48
		var beam_alpha := lerpf(0.08, 0.26, night_factor)
		if _lighthouse_beam_mat != null:
			_lighthouse_beam_mat.albedo_color = Color(1.0, 0.90, 0.62, beam_alpha)
		if _lighthouse_beacon != null:
			_lighthouse_beacon.light_energy = lerpf(2.2, 6.5, night_factor)


func _build_coastal_lighthouse() -> void:
	var root := Node3D.new()
	root.name = "CoastalLighthouse"
	root.position = Vector3(19.0, WATER_LEVEL, -40.0)

	var cliff_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0x6e747aff), 0.94, 0.0, Vector3(2.2, 2.2, 2.2), "stone_wall_normal", 0.85, true
	)
	var white_mat := ProceduralTextures.make_material(
		"concrete", Color.hex(0xf2efe8ff), 0.82, 0.0, Vector3(2.4, 2.4, 2.4), "concrete_normal", 0.55, true, "concrete_rough"
	)
	var red_mat := ProceduralTextures.make_material(
		"concrete", Color.hex(0xc44536ff), 0.78, 0.0, Vector3(2.4, 2.4, 2.4), "concrete_normal", 0.50, true, "concrete_rough"
	)
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color.hex(0x282d33ff)
	iron_mat.roughness = 0.48
	iron_mat.metallic = 0.75

	# Rocky coastal headland islet
	var cliff_parts: Array[Vector4] = [
		Vector4(0.0, 1.4, 0.0, 5.2),
		Vector4(-4.2, 0.6, 1.8, 3.6),
		Vector4(4.5, 0.8, -1.2, 3.9),
		Vector4(1.2, 0.5, 4.0, 3.2),
		Vector4(-2.4, 0.4, -3.8, 3.4),
	]
	for cp: Vector4 in cliff_parts:
		var sm := SphereMesh.new()
		sm.radius = cp.w
		sm.height = cp.w * 1.15
		sm.radial_segments = 10
		sm.rings = 6
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = cliff_mat
		mi.position = Vector3(cp.x, cp.y, cp.z)
		root.add_child(mi)

	# Red & white striped lighthouse tower (5 tapered bands)
	var base_y := 3.6
	var bands: Array[Array] = [
		[1.95, 2.25, 2.6, white_mat],
		[1.70, 1.95, 2.6, red_mat],
		[1.46, 1.70, 2.6, white_mat],
		[1.24, 1.46, 2.6, red_mat],
		[1.06, 1.24, 2.4, white_mat],
	]
	var cur_y := base_y
	for b: Array in bands:
		var cm := CylinderMesh.new()
		cm.top_radius = float(b[0])
		cm.bottom_radius = float(b[1])
		cm.height = float(b[2])
		cm.radial_segments = 16
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = b[3]
		mi.position = Vector3(0.0, cur_y + cm.height * 0.5, 0.0)
		root.add_child(mi)
		cur_y += cm.height

	# Gallery deck & railing
	var deck := CylinderMesh.new()
	deck.top_radius = 1.48
	deck.bottom_radius = 1.32
	deck.height = 0.35
	var deck_mi := MeshInstance3D.new()
	deck_mi.mesh = deck
	deck_mi.material_override = iron_mat
	deck_mi.position = Vector3(0.0, cur_y + 0.17, 0.0)
	root.add_child(deck_mi)
	cur_y += 0.35

	# Glowing glass lantern room
	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.albedo_color = Color.hex(0xfff4ccff)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color.hex(0xffcc66ff)
	lantern_mat.emission_energy_multiplier = 3.2
	lantern_mat.roughness = 0.15

	var lantern := CylinderMesh.new()
	lantern.top_radius = 0.96
	lantern.bottom_radius = 0.96
	lantern.height = 1.85
	var lantern_mi := MeshInstance3D.new()
	lantern_mi.mesh = lantern
	lantern_mi.material_override = lantern_mat
	lantern_mi.position = Vector3(0.0, cur_y + 0.92, 0.0)
	root.add_child(lantern_mi)

	# Conical red roof dome
	var cap := CylinderMesh.new()
	cap.top_radius = 0.0
	cap.bottom_radius = 1.28
	cap.height = 1.45
	var cap_mi := MeshInstance3D.new()
	cap_mi.mesh = cap
	cap_mi.material_override = red_mat
	cap_mi.position = Vector3(0.0, cur_y + 1.85 + 0.72, 0.0)
	root.add_child(cap_mi)

	# Rotating twin volumetric-style light beams + OmniLight beacon
	_lighthouse_beam_pivot = Node3D.new()
	_lighthouse_beam_pivot.name = "LighthouseBeamPivot"
	_lighthouse_beam_pivot.position = Vector3(0.0, cur_y + 0.95, 0.0)
	root.add_child(_lighthouse_beam_pivot)

	_lighthouse_beam_mat = StandardMaterial3D.new()
	_lighthouse_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lighthouse_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lighthouse_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_lighthouse_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lighthouse_beam_mat.albedo_color = Color(1.0, 0.90, 0.62, 0.16)
	_lighthouse_beam_mat.disable_fog = true

	var beam_cone := CylinderMesh.new()
	beam_cone.top_radius = 0.25
	beam_cone.bottom_radius = 4.2
	beam_cone.height = 38.0
	beam_cone.radial_segments = 14

	for dir_sign: float in [-1.0, 1.0]:
		var b_mi := MeshInstance3D.new()
		b_mi.mesh = beam_cone
		b_mi.material_override = _lighthouse_beam_mat
		b_mi.position = Vector3(0.0, -1.2, dir_sign * 19.5)
		b_mi.rotation.x = dir_sign * (PI * 0.5 - 0.07)
		b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lighthouse_beam_pivot.add_child(b_mi)

	_lighthouse_beacon = OmniLight3D.new()
	_lighthouse_beacon.light_color = Color.hex(0xffcc70ff)
	_lighthouse_beacon.light_energy = 3.5
	_lighthouse_beacon.omni_range = 36.0
	_lighthouse_beacon.omni_attenuation = 1.2
	_lighthouse_beacon.position = Vector3(0.0, cur_y + 0.95, 0.0)
	root.add_child(_lighthouse_beacon)

	_root.add_child(root)


func _build_bamboo_lanterns() -> void:
	var stone_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0x889088ff), 0.92, 0.0, Vector3(1.2, 1.2, 1.2), "stone_wall_normal", 0.65
	)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color.hex(0xfff0ccff)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color.hex(0xffbe66ff)
	glow_mat.emission_energy_multiplier = 2.1
	glow_mat.roughness = 0.35

	var lantern_coords: Array[Vector2] = [
		Vector2(-3.2, -3.2),
		Vector2(3.4, -3.6),
		Vector2(-2.6, -9.2),
		Vector2(8.8, -4.6),
		Vector2(-9.5, 4.2),
	]
	for idx in range(lantern_coords.size()):
		var c: Vector2 = lantern_coords[idx]
		var y := _get_terrain_only_height(c.x, c.y)
		if y < WATER_LEVEL + 0.25:
			continue
		var lantern := Node3D.new()
		lantern.name = "StoneLantern_%d" % idx
		lantern.position = Vector3(c.x, y, c.y)
		lantern.add_child(_make_box(Vector3(0.46, 0.14, 0.46), stone_mat, Vector3(0.0, 0.07, 0.0)))
		lantern.add_child(_make_box(Vector3(0.22, 0.72, 0.22), stone_mat, Vector3(0.0, 0.50, 0.0)))
		lantern.add_child(_make_box(Vector3(0.44, 0.10, 0.44), stone_mat, Vector3(0.0, 0.91, 0.0)))
		lantern.add_child(_make_box(Vector3(0.26, 0.28, 0.26), glow_mat, Vector3(0.0, 1.10, 0.0)))
		var cap := CylinderMesh.new()
		cap.top_radius = 0.04
		cap.bottom_radius = 0.42
		cap.height = 0.24
		cap.radial_segments = 4
		var cap_mi := MeshInstance3D.new()
		cap_mi.mesh = cap
		cap_mi.material_override = stone_mat
		cap_mi.position = Vector3(0.0, 1.35, 0.0)
		cap_mi.rotation.y = PI * 0.25
		lantern.add_child(cap_mi)

		if idx < 3:
			var light := OmniLight3D.new()
			light.light_color = Color.hex(0xffc06bff)
			light.light_energy = 1.35
			light.omni_range = 6.5
			light.position = Vector3(0.0, 1.12, 0.0)
			lantern.add_child(light)
		_root.add_child(lantern)


func _build_city_quay() -> void:
	var root := Node3D.new()
	root.name = "CityQuay"
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color.hex(0x242a32ff)
	steel_mat.roughness = 0.42
	steel_mat.metallic = 0.78

	# 2. Concrete Waterfront Quay Embankment Wall, Iron Railing & Mooring Bollards along south bank
	var quay_wall_mat := ProceduralTextures.make_material(
		"concrete", Color.hex(0x525a64ff), 0.78, 0.04, Vector3(0.45, 0.45, 0.45), "concrete_normal", 0.85, true, "concrete_rough"
	)
	var quay_cap_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0x6e757dff), 0.72, 0.05, Vector3(0.6, 0.6, 0.6), "stone_wall_normal", 0.7, true, "stone_wall_rough"
	)
	var seg_step := 2.6
	var prev_post := Vector3.ZERO
	var has_prev := false
	for sx_i in range(-10, 11):
		var sx := float(sx_i) * seg_step
		var sz := get_lake_edge_z(sx) + 0.65
		var sy := _get_terrain_only_height(sx, sz)
		var wall_top := maxf(sy + 0.12, WATER_LEVEL + 0.92)
		var wall_h := maxf(1.2, wall_top - (WATER_LEVEL - 0.8))

		# Embankment wall segment + stone coping lip
		var wseg := _make_box(Vector3(seg_step + 0.18, wall_h, 0.68), quay_wall_mat, Vector3(sx, wall_top - wall_h * 0.5, sz))
		wseg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wseg)
		var cap := _make_box(Vector3(seg_step + 0.22, 0.14, 0.82), quay_cap_mat, Vector3(sx, wall_top + 0.04, sz))
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cap)

		# Leave a small central waterfront viewing gap right in front of the cabin, rail the rest
		var post_pos := Vector3(sx, wall_top + 0.10, sz)
		if absf(sx) >= 3.2:
			var post := _make_box(Vector3(0.08, 0.92, 0.08), steel_mat, post_pos + Vector3(0.0, 0.46, 0.0))
			root.add_child(post)
			if has_prev and absf(prev_post.x) >= 3.2 and absf(post_pos.x - prev_post.x) < seg_step * 1.4:
				var mid := (prev_post + post_pos) * 0.5
				var span_v := post_pos - prev_post
				var span_len := span_v.length()
				var rail := _make_box(Vector3(span_len, 0.055, 0.055), steel_mat, mid + Vector3(0.0, 0.88, 0.0))
				rail.rotation.y = -atan2(span_v.z, span_v.x)
				root.add_child(rail)
				var mid_rail := _make_box(Vector3(span_len, 0.035, 0.035), steel_mat, mid + Vector3(0.0, 0.48, 0.0))
				mid_rail.rotation.y = -atan2(span_v.z, span_v.x)
				root.add_child(mid_rail)
		elif absf(sx) < 0.2:
			# Mooring bollard at the central waterfront edge
			var bollard := CylinderMesh.new()
			bollard.top_radius = 0.15
			bollard.bottom_radius = 0.19
			bollard.height = 0.46
			var bmi := MeshInstance3D.new()
			bmi.mesh = bollard
			bmi.material_override = steel_mat
			bmi.position = post_pos + Vector3(2.4, 0.23, 0.0)
			root.add_child(bmi)
		prev_post = post_pos
		has_prev = true

	# 3. Glossy Rain-Slicked Asphalt Puddles along the quay (reflects sky & warm streetlamps)
	_puddle_mat = StandardMaterial3D.new()
	_puddle_mat.albedo_color = Color(0.06, 0.09, 0.14, 0.56)
	_puddle_mat.roughness = 0.03
	_puddle_mat.metallic = 0.14
	_puddle_mat.metallic_specular = 0.96
	_puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puddle_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var puddle_coords: Array[Vector4] = [
		Vector4(-9.2, 1.8, 2.8, 1.7),
		Vector4(-4.5, 2.6, 2.2, 1.4),
		Vector4(5.2, 2.1, 2.6, 1.8),
		Vector4(10.8, 1.4, 3.0, 1.6),
		Vector4(-1.8, 5.4, 2.1, 1.3),
		Vector4(7.6, 5.8, 2.4, 1.5),
	]
	for pc: Vector4 in puddle_coords:
		var pz := get_lake_edge_z(pc.x) + pc.y
		var py := _get_terrain_only_height(pc.x, pz)
		if py < WATER_LEVEL + 0.35:
			continue
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = 0.012
		disc.radial_segments = 18
		var pmi := MeshInstance3D.new()
		pmi.mesh = disc
		pmi.material_override = _puddle_mat
		pmi.position = Vector3(pc.x, py + 0.025, pz)
		pmi.scale = Vector3(pc.z, 1.0, pc.w)
		pmi.rotation.y = pc.x * 0.37
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pmi)

	# 4. Vintage Arched Waterfront Streetlamps with warm lantern hoods & volumetric haze cones
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color.hex(0xffe6b3ff)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color.hex(0xffb44cff)
	bulb_mat.emission_energy_multiplier = 3.0
	bulb_mat.roughness = 0.18

	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	halo_mat.albedo_color = Color(1.0, 0.78, 0.42, 0.075)
	halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_quay_bulb = bulb_mat
	_quay_halo = halo_mat
	var lamp_xs: Array[float] = [-16.0, -10.4, -4.6, 5.0, 10.8, 16.5]
	for l_idx in range(lamp_xs.size()):
		var lx: float = lamp_xs[l_idx]
		var lz := get_lake_edge_z(lx) + 1.45
		var ly := _get_terrain_only_height(lx, lz)
		var pole := Node3D.new()
		pole.position = Vector3(lx, ly, lz)

		# Cast-iron base plinth + tapered pole + curved arm
		pole.add_child(_make_box(Vector3(0.28, 0.42, 0.28), steel_mat, Vector3(0.0, 0.21, 0.0)))
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.042
		cyl.bottom_radius = 0.078
		cyl.height = 3.55
		var pmi := MeshInstance3D.new()
		pmi.mesh = cyl
		pmi.material_override = steel_mat
		pmi.position.y = 1.98
		pole.add_child(pmi)

		# Gooseneck overhang toward the waterfront
		pole.add_child(_make_box(Vector3(0.06, 0.06, 0.62), steel_mat, Vector3(0.0, 3.74, -0.26)))
		# Lantern hood cap + glowing warm glass globe
		var hood := CylinderMesh.new()
		hood.top_radius = 0.06
		hood.bottom_radius = 0.28
		hood.height = 0.16
		hood.radial_segments = 8
		var hmi := MeshInstance3D.new()
		hmi.mesh = hood
		hmi.material_override = steel_mat
		hmi.position = Vector3(0.0, 3.66, -0.52)
		pole.add_child(hmi)
		pole.add_child(_make_box(Vector3(0.24, 0.30, 0.24), bulb_mat, Vector3(0.0, 3.46, -0.52)))

		# Soft volumetric rain-mist light cone beneath the streetlamp
		var cone := CylinderMesh.new()
		cone.top_radius = 0.16
		cone.bottom_radius = 1.65
		cone.height = 3.3
		cone.radial_segments = 12
		var cmi := MeshInstance3D.new()
		cmi.mesh = cone
		cmi.material_override = halo_mat
		cmi.position = Vector3(0.0, 1.82, -0.52)
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pole.add_child(cmi)

		# Keep real-time OmniLights on the 4 central waterfront lamps (Mac/iGPU friendly)
		if l_idx >= 1 and l_idx <= 4:
			var sl := OmniLight3D.new()
			sl.light_color = Color.hex(0xffbe68ff)
			sl.light_energy = 1.95
			sl.omni_range = 10.0
			sl.omni_attenuation = 1.35
			sl.position = Vector3(0.0, 3.35, -0.52)
			_quay_lights.append(sl)
			pole.add_child(sl)
		root.add_child(pole)

	_root.add_child(root)


func _make_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi


func get_nearest_harvestable_resource(player_pos: Vector3, cam_forward: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_score := 999.0
	var fwd_xz := Vector2(cam_forward.x, cam_forward.z)
	if fwd_xz.length_squared() > 0.001:
		fwd_xz = fwd_xz.normalized()
	else:
		fwd_xz = Vector2(0.0, -1.0)

	for list in [harvestable_trees, harvestable_rocks]:
		for item: Dictionary in list:
			if float(item.get("respawn", 0.0)) > 0.0:
				continue
			var pos: Vector3 = item["pos"]
			var delta := Vector2(pos.x - player_pos.x, pos.z - player_pos.z)
			var dist := delta.length()
			if dist > 3.75 or dist < 0.25:
				continue
			var dot := delta.normalized().dot(fwd_xz)
			if dot < 0.42:
				continue
			var score := dist - dot * 1.4
			if score < best_score:
				best_score = score
				best = item
	return best


func hit_harvestable_resource(entry: Dictionary) -> Dictionary:
	if entry.is_empty() or float(entry.get("respawn", 0.0)) > 0.0:
		return {}
	var hp := int(entry.get("hp", 3)) - 1
	entry["hp"] = hp
	entry["shake_t"] = 0.26
	var kind := str(entry.get("kind", "tree"))

	if hp > 0:
		return {
			"completed": false,
			"kind": kind,
			"name": str(entry.get("name", "树木")),
			"hp": hp,
			"maxHp": int(entry.get("max_hp", 3)),
			"pos": entry["pos"],
		}

	# Felled / shattered!
	entry["respawn"] = 90.0
	entry["hp"] = int(entry.get("max_hp", 3))
	entry["shake_t"] = 0.0
	var mm: Variant = entry.get("multimesh", null)
	if mm is MultiMesh:
		var orig: Transform3D = entry["orig_xform"]
		(mm as MultiMesh).set_instance_transform(int(entry["inst_idx"]), Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), orig.origin))
	var node: Variant = entry.get("node", null)
	if node is Node3D:
		(node as Node3D).visible = false
	var col_body: Variant = entry.get("col_body", null)
	if col_body is StaticBody3D:
		(col_body as StaticBody3D).collision_layer = 0

	var mat_id := "driftwood" if kind == "tree" else "weathered_stone"
	return {
		"completed": true,
		"kind": kind,
		"name": str(entry.get("name", "树木")),
		"materialId": mat_id,
		"count": 2,
		"pos": entry["pos"],
	}


func update_harvestables(dt: float, elapsed: float, player_pos: Vector3) -> void:
	for list in [harvestable_trees, harvestable_rocks]:
		for item: Dictionary in list:
			var rsp := float(item.get("respawn", 0.0))
			if rsp > 0.0:
				rsp -= dt
				item["respawn"] = maxf(0.0, rsp)
				if rsp <= 0.0:
					var pos: Vector3 = item["pos"]
					if Vector2(player_pos.x - pos.x, player_pos.z - pos.z).length() < 3.5:
						item["respawn"] = 5.0
						continue
					var mm: Variant = item.get("multimesh", null)
					if mm is MultiMesh:
						(mm as MultiMesh).set_instance_transform(int(item["inst_idx"]), item["orig_xform"] as Transform3D)
					var node: Variant = item.get("node", null)
					if node is Node3D:
						(node as Node3D).visible = true
						(node as Node3D).scale = item["orig_scale"] as Vector3
					var col_body: Variant = item.get("col_body", null)
					if col_body is StaticBody3D:
						(col_body as StaticBody3D).collision_layer = 1
				continue

			var sh := float(item.get("shake_t", 0.0))
			if sh > 0.0:
				sh = maxf(0.0, sh - dt)
				item["shake_t"] = sh
				var tilt := sin(elapsed * 52.0) * (sh / 0.26) * 0.11
				var mm: Variant = item.get("multimesh", null)
				if mm is MultiMesh:
					var orig: Transform3D = item["orig_xform"]
					var b := orig.basis.rotated(Vector3.RIGHT, tilt).rotated(Vector3.FORWARD, tilt * 0.7) if sh > 0.0 else orig.basis
					(mm as MultiMesh).set_instance_transform(int(item["inst_idx"]), Transform3D(b, orig.origin))
				else:
					var node: Variant = item.get("node", null)
					if node is Node3D:
						var orig_sc: Vector3 = item["orig_scale"]
						var pulse := 1.0 - (sh / 0.26) * 0.08
						(node as Node3D).scale = orig_sc * Vector3(pulse, 1.0 / pulse, pulse) if sh > 0.0 else orig_sc


func _build_bay_bridge(parent: Node3D, bridge_pos: Vector3, yaw: float, span_length: float, deck_y: float, tower_height: float) -> void:
	var bridge := build_suspension_bridge(span_length, deck_y, tower_height)
	bridge.position = bridge_pos
	bridge.rotation.y = yaw
	parent.add_child(bridge)


static func build_suspension_bridge(span_length: float = 120.0, deck_y: float = 10.0, tower_height: float = 34.0) -> Node3D:
	## Iconic American Suspension Bay Bridge (inspired by San Francisco-Oakland Bay Bridge / Queensboro)
	var root := Node3D.new()
	root.name = "AmericanBayBridge"

	var steel_silver := StandardMaterial3D.new()
	steel_silver.albedo_color = Color(0.76, 0.80, 0.85, 1.0)
	steel_silver.roughness = 0.34
	steel_silver.metallic = 0.78

	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.84, 0.88, 0.92, 1.0)
	cable_mat.roughness = 0.28
	cable_mat.metallic = 0.84

	var pier_mat := StandardMaterial3D.new()
	pier_mat.albedo_color = Color(0.56, 0.59, 0.62, 1.0)
	pier_mat.roughness = 0.82

	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.22, 0.25, 0.30, 1.0)
	deck_mat.roughness = 0.65
	deck_mat.metallic = 0.25

	var lamp_warm := StandardMaterial3D.new()
	lamp_warm.albedo_color = Color(1.0, 0.92, 0.72, 1.0)
	lamp_warm.emission_enabled = true
	lamp_warm.emission = Color(1.0, 0.82, 0.48, 1.0)
	lamp_warm.emission_energy_multiplier = 3.6

	var cable_led := StandardMaterial3D.new()
	cable_led.albedo_color = Color(0.92, 0.97, 1.0, 1.0)
	cable_led.emission_enabled = true
	cable_led.emission = Color(0.84, 0.94, 1.0, 1.0)
	cable_led.emission_energy_multiplier = 2.6

	var beacon_red := StandardMaterial3D.new()
	beacon_red.albedo_color = Color(1.0, 0.25, 0.22, 1.0)
	beacon_red.emission_enabled = true
	beacon_red.emission = Color(1.0, 0.18, 0.14, 1.0)
	beacon_red.emission_energy_multiplier = 5.0

	var mk_box := func(sz: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
		var m := BoxMesh.new()
		m.size = sz
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.position = pos
		mi.rotation = rot
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi

	var half_span := span_length * 0.5
	var deck_w := 4.4
	var tower_x := span_length * 0.24

	# Main double-deck roadway truss
	root.add_child(mk_box.call(Vector3(span_length, 1.15, deck_w), deck_mat, Vector3(0.0, deck_y, 0.0)))
	root.add_child(mk_box.call(Vector3(span_length, 0.35, 0.26), steel_silver, Vector3(0.0, deck_y + 0.78, deck_w * 0.5)))
	root.add_child(mk_box.call(Vector3(span_length, 0.35, 0.26), steel_silver, Vector3(0.0, deck_y + 0.78, -deck_w * 0.5)))
	# Glowing golden roadway light ribbon along deck
	root.add_child(mk_box.call(Vector3(span_length * 0.96, 0.14, 0.16), lamp_warm, Vector3(0.0, deck_y + 0.88, deck_w * 0.42)))
	root.add_child(mk_box.call(Vector3(span_length * 0.96, 0.14, 0.16), lamp_warm, Vector3(0.0, deck_y + 0.88, -deck_w * 0.42)))

	# Twin Iconic X-Braced Suspension Towers (Bay Bridge silhouette!)
	for tx: float in [-tower_x, tower_x]:
		# Concrete water caisson pier
		root.add_child(mk_box.call(Vector3(3.6, deck_y + 4.0, deck_w + 2.4), pier_mat, Vector3(tx, (deck_y - 4.0) * 0.5, 0.0)))
		# Twin vertical steel legs
		for tz: float in [-deck_w * 0.56, deck_w * 0.56]:
			root.add_child(mk_box.call(Vector3(1.15, tower_height, 1.15), steel_silver, Vector3(tx, tower_height * 0.5, tz)))
			# Aviation beacon on each tower pinnacle
			root.add_child(mk_box.call(Vector3(0.45, 0.45, 0.45), beacon_red, Vector3(tx, tower_height + 0.45, tz)))
		# Horizontal struts & X-bracing bays above deck (iconic SF Bay Bridge lattice!)
		var bay_levels: Array[float] = [deck_y + 3.2, deck_y + (tower_height - deck_y) * 0.42, deck_y + (tower_height - deck_y) * 0.74, tower_height - 1.0]
		for bi in range(bay_levels.size()):
			var ly: float = bay_levels[bi]
			root.add_child(mk_box.call(Vector3(0.85, 0.72, deck_w * 1.12), steel_silver, Vector3(tx, ly, 0.0)))
			if bi < bay_levels.size() - 1:
				var ny: float = bay_levels[bi + 1]
				var mid_y := (ly + ny) * 0.5
				var diag_h := ny - ly
				var diag_len := sqrt(diag_h * diag_h + (deck_w * 1.05) * (deck_w * 1.05))
				var diag_ang := atan2(diag_h, deck_w * 1.05)
				root.add_child(mk_box.call(Vector3(0.36, 0.36, diag_len), steel_silver, Vector3(tx, mid_y, 0.0), Vector3(diag_ang, 0.0, 0.0)))
				root.add_child(mk_box.call(Vector3(0.36, 0.36, diag_len), steel_silver, Vector3(tx, mid_y, 0.0), Vector3(-diag_ang, 0.0, 0.0)))

	# Sweeping Parabolic Main Suspension Cables + Vertical Suspender Ropes (front & back sides)
	var segs := 28
	var sag_mid := (tower_height - deck_y) * 0.78
	for side_z: float in [-deck_w * 0.52, deck_w * 0.52]:
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var x0 := lerpf(-half_span, half_span, t0)
			var x1 := lerpf(-half_span, half_span, t1)

			var calc_cable_y := func(x: float) -> float:
				if absf(x) <= tower_x:
					var u := x / maxf(tower_x, 0.01)
					return (tower_height - sag_mid) + sag_mid * (u * u)
				else:
					var u := (absf(x) - tower_x) / maxf(half_span - tower_x, 0.01)
					return lerpf(tower_height, deck_y + 0.6, pow(clampf(u, 0.0, 1.0), 1.35))

			var y0: float = calc_cable_y.call(x0)
			var y1: float = calc_cable_y.call(x1)
			var p0 := Vector3(x0, y0, side_z)
			var p1 := Vector3(x1, y1, side_z)
			var diff := p1 - p0
			var seg_len := diff.length()
			var mid := (p0 + p1) * 0.5
			var pitch := atan2(diff.y, diff.x)
			root.add_child(mk_box.call(Vector3(seg_len + 0.12, 0.28, 0.28), cable_mat, mid, Vector3(0.0, 0.0, pitch)))

			# Vertical suspender cable + Bay Lights LED node on every second segment
			if i % 2 == 0 and y0 > deck_y + 1.2:
				var susp_h := y0 - deck_y
				root.add_child(mk_box.call(Vector3(0.10, susp_h, 0.10), cable_mat, Vector3(x0, deck_y + susp_h * 0.5, side_z)))
				root.add_child(mk_box.call(Vector3(0.24, 0.24, 0.24), cable_led, Vector3(x0, y0, side_z)))

	return root
