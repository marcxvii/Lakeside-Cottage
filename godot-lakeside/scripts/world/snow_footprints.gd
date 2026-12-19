class_name SnowFootprints
extends Node3D

const POOL_SIZE := 48
const STEP_DISTANCE := 0.74
const LIFETIME := 18.0
const FOOT_OFFSET_X := 0.14

var _meshes: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _ages: Array[float] = []
var _active: Array[bool] = []

var _cursor: int = 0
var _distance_accum: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _has_last_pos: bool = false
var _left_foot: bool = true
var _terrain_ref: TerrainLake = null


func _ready() -> void:
	name = "SnowFootprints"
	var soft_tex := ProceduralTextures.create_soft_circle_texture(24)

	var quad := QuadMesh.new()
	quad.size = Vector2(0.19, 0.32)

	for i in range(POOL_SIZE):
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = soft_tex
		mat.albedo_color = Color(0.56, 0.65, 0.78, 0.0)
		mat.roughness = 0.96
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED

		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.rotation.x = -PI * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)

		_meshes.append(mi)
		_materials.append(mat)
		_ages.append(0.0)
		_active.append(false)


func clear_all() -> void:
	for i in range(POOL_SIZE):
		_active[i] = false
		_ages[i] = 0.0
		_meshes[i].visible = false
	_distance_accum = 0.0
	_has_last_pos = false
	if _terrain_ref != null:
		_terrain_ref.clear_snow_footprints()


func update_footprints(
	dt: float,
	player_pos: Vector3,
	player_yaw: float,
	is_on_floor: bool,
	is_sheltered_area: bool,
	is_snowy: bool,
	terrain: TerrainLake
) -> void:
	_terrain_ref = terrain
	# Fade existing footprints smoothly
	for i in range(POOL_SIZE):
		if not _active[i]:
			continue
		_ages[i] += dt
		if _ages[i] >= LIFETIME:
			_active[i] = false
			_meshes[i].visible = false
		else:
			var fade := 1.0 - smoothstep(LIFETIME * 0.45, LIFETIME, _ages[i])
			_materials[i].albedo_color = Color(0.54, 0.64, 0.78, 0.42 * fade)

	if not is_snowy or not is_on_floor or is_sheltered_area or terrain == null:
		_has_last_pos = false
		return

	var ground_y := terrain.get_height_at(player_pos.x, player_pos.z)
	# Only leave footprints on actual snowy terrain (not raised wooden deck/porch/bridge)
	if absf(player_pos.y - ground_y) > 0.24 or ground_y < TerrainLake.WATER_LEVEL + 0.15:
		_has_last_pos = false
		return

	if not _has_last_pos:
		_last_pos = player_pos
		_has_last_pos = true
		return

	var horiz_dist := Vector2(player_pos.x - _last_pos.x, player_pos.z - _last_pos.z).length()
	_last_pos = player_pos
	if horiz_dist > 2.5:
		# Teleport / biome reset guard
		_distance_accum = 0.0
		return

	_distance_accum += horiz_dist
	if _distance_accum >= STEP_DISTANCE:
		_distance_accum = 0.0
		_spawn_print(player_pos, player_yaw, terrain)


func _spawn_print(pos: Vector3, yaw: float, terrain: TerrainLake) -> void:
	var side := -FOOT_OFFSET_X if _left_foot else FOOT_OFFSET_X
	_left_foot = not _left_foot

	var right_vec := Vector3(cos(yaw), 0.0, -sin(yaw))
	var px := pos.x + right_vec.x * side
	var pz := pos.z + right_vec.z * side
	if terrain.has_splat_material():
		terrain.push_snow_footprint(px, pz, yaw)
		return
	var py := terrain.get_height_at(px, pz) + 0.032

	var idx := _cursor
	_cursor = (_cursor + 1) % POOL_SIZE

	var mi := _meshes[idx]
	mi.position = Vector3(px, py, pz)
	mi.rotation = Vector3(-PI * 0.5, yaw, 0.0)
	mi.visible = true

	_ages[idx] = 0.0
	_active[idx] = true
	_materials[idx].albedo_color = Color(0.54, 0.64, 0.78, 0.42)
