class_name Cabin
extends Node3D

const WINDOW_RAIN_SHADER := preload("res://shaders/window_rain.gdshader")
const CITY_BUILDING_SHADER := preload("res://shaders/city_building.gdshader")
const FLAME_SHADER := preload("res://shaders/flame.gdshader")
const LIGHT_SHAFT_SHADER := preload("res://shaders/light_shaft.gdshader")
const SUN_PATCH_SHADER := preload("res://shaders/sun_patch.gdshader")

const FLOOR_Y := 0.35
const HALF_W := 3.2
const HALF_D := 2.6
const WALL_H := 2.9

const PENTHOUSE_ALTITUDE := 42.0
# 1) Grand Sky Penthouse (18m x 15m = 270 m²)
const PH_HALF_W := 9.0
const PH_HALF_D := 7.5
const PH_WALL_H := 4.2
const PH_ELEVATOR_LOCAL_POS := Vector3(0.0, PENTHOUSE_ALTITUDE + 1.15, PH_HALF_D - 0.15)
const PH_SPAWN_LOCAL_POS := Vector3(0.0, PENTHOUSE_ALTITUDE + 0.12, PH_HALF_D - 1.55)
const PH_WORKBENCH_LOCAL_POS := Vector3(6.8, PENTHOUSE_ALTITUDE + 0.45, 5.2)
# 2) Cozy Sky Duplex Loft (10m x 8.4m lower + 10m x 3.8m mezzanine = 122 m²)
const LOFT_HALF_W := 5.0
const LOFT_HALF_D := 4.2
const LOFT_WALL_H := 5.6
const LOFT_ELEVATOR_LOCAL_POS := Vector3(0.0, PENTHOUSE_ALTITUDE + 1.15, LOFT_HALF_D - 0.15)
const LOFT_SPAWN_LOCAL_POS := Vector3(0.0, PENTHOUSE_ALTITUDE + 0.12, LOFT_HALF_D - 1.45)
const LOFT_WORKBENCH_LOCAL_POS := Vector3(3.55, PENTHOUSE_ALTITUDE + 0.45, 2.55)
# 3) Triangular Skylight Attic Penthouse (13.6m x 10.6m = 144 m²)
const ATTIC_HALF_W := 6.8
const ATTIC_HALF_D := 5.3
const ATTIC_PEAK_H := 5.2
const ATTIC_KNEE_H := 1.25
const ATTIC_ELEVATOR_LOCAL_POS := Vector3(-ATTIC_HALF_W + 0.18, PENTHOUSE_ALTITUDE + 1.15, 0.0)
const ATTIC_SPAWN_LOCAL_POS := Vector3(-ATTIC_HALF_W + 1.55, PENTHOUSE_ALTITUDE + 0.12, 0.0)
const ATTIC_WORKBENCH_LOCAL_POS := Vector3(-ATTIC_HALF_W + 1.65, PENTHOUSE_ALTITUDE + 0.45, 2.85)
const LOBBY_EXIT_LOCAL_POS := Vector3(0.0, 0.15, HALF_D + 1.85)

const DOOR_HITBOX_POS := Vector3(0.0, FLOOR_Y + 1.15, HALF_D)
const WORKBENCH_POS := Vector3(2.25, FLOOR_Y + 0.45, 1.55)
const CAMPFIRE_POS := Vector3(-4.2, 0.0, 2.8)
const CAMPFIRE_SEAT_POS := Vector3(-5.35, 0.36, 3.35)
const WIND_CHIME_POS := Vector3(-1.18, FLOOR_Y + 2.28, HALF_D + 0.36)

var wall_surface_style: String = "default"
var floor_surface_style: String = "default"

const WALL_SURFACE_ORDER: Array[String] = ["default", "cream", "wood_panel", "brick_red", "sage_green", "night_blue"]
const WALL_SURFACE_DEFS: Dictionary = {
	"default": {"name": "跟随房型", "desc": "恢复房屋原来的墙面", "tex": "", "normal": "", "color": "#ffffff"},
	"cream": {"name": "奶油灰泥", "desc": "奶油色灰泥，灯下偏黄", "tex": "plaster", "normal": "plaster_normal", "color": "#f0e4cf"},
	"wood_panel": {"name": "暖橡木护墙", "desc": "竖铺的原木护墙板", "tex": "wood_planks", "normal": "wood_planks_normal", "color": "#d9b488"},
	"brick_red": {"name": "复古红砖", "desc": "暖红砖墙，适合配黄铜壁灯", "tex": "brick", "normal": "brick_normal", "color": "#d49a80"},
	"sage_green": {"name": "鼠尾草绿", "desc": "略带灰调的浅绿灰泥", "tex": "plaster", "normal": "plaster_normal", "color": "#a9b89a"},
	"night_blue": {"name": "午夜蓝墙", "desc": "深蓝墙面，衬得灯光更亮", "tex": "plaster", "normal": "plaster_normal", "color": "#70819c"},
}

const FLOOR_SURFACE_ORDER: Array[String] = ["default", "oak", "parquet", "marble_light", "walnut_dark", "brick_floor"]
const FLOOR_SURFACE_DEFS: Dictionary = {
	"default": {"name": "跟随房型", "desc": "恢复房屋原来的地板", "tex": "", "normal": "", "color": "#ffffff"},
	"oak": {"name": "浅色原木", "desc": "浅色橡木能让小房间显得宽敞些", "tex": "wood_floor", "normal": "wood_floor_normal", "color": "#ecd9bd"},
	"parquet": {"name": "人字拼花", "desc": "木条交错铺成人字纹", "tex": "parquet", "normal": "parquet_normal", "color": "#dcc4a2"},
	"marble_light": {"name": "暖白大理石", "desc": "暖白大理石，会映出灯光", "tex": "marble", "normal": "marble_normal", "color": "#eae6df"},
	"walnut_dark": {"name": "深色胡桃木", "desc": "深色胡桃木，适合铺在壁炉前", "tex": "wood_floor", "normal": "wood_floor_normal", "color": "#b6916b"},
	"brick_floor": {"name": "陶土红砖地", "desc": "陶土红砖，和老城巷子里的砖一样", "tex": "brick", "normal": "brick_normal", "color": "#d7b09a"},
}

const EXPANSION_ORDER: Array[String] = [
	"lakeside_deck",
	"sunroom",
	"yard_fence",
	"string_lights",
	"modern_garage",
	"modern_garden",
	"indoor_spa_pool",
]

const EXPANSION_DEFS: Dictionary = {
	"lakeside_deck": {
		"id": "lakeside_deck",
		"name": "临水木露台",
		"description": "朝水面搭一座带护栏的木露台",
		"requirements": [
			{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
			{"materialId": "weathered_stone", "count": 2, "locationHint": "岸边旧帐篷"},
		],
	},
	"sunroom": {
		"id": "sunroom",
		"name": "东侧玻璃阳光房",
		"description": "在木屋东侧搭间玻璃花房，装上暖灯",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 3, "locationHint": "湖边船屋或溪畔木棚"},
			{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
		],
	},
	"yard_fence": {
		"id": "yard_fence",
		"name": "院落木栅栏与暖灯拱门",
		"description": "沿前院和篝火区立木栅栏，拱门两边各装一盏灯",
		"requirements": [
			{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
			{"materialId": "scrap_metal", "count": 2, "locationHint": "湖边船屋或发电机棚"},
		],
	},
	"string_lights": {
		"id": "string_lights",
		"name": "庭院暖光串灯与花箱",
		"description": "在檐下挂串灯，台阶两侧摆上花箱",
		"requirements": [
			{"materialId": "copper_wire", "count": 2, "locationHint": "树林废弃发电机棚"},
			{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边船屋或溪畔木棚"},
		],
	},
	"modern_garage": {
		"id": "modern_garage",
		"name": "现代玻璃车库与轿跑",
		"description": "西侧的玻璃车库里停着一辆双门轿跑",
		"requirements": [
			{"materialId": "scrap_metal", "count": 4, "locationHint": "发电机棚或废弃船屋"},
			{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边船屋或江畔旧渡栈"},
			{"materialId": "weathered_stone", "count": 2, "locationHint": "岸边旧帐篷或露台旧货棚"},
		],
	},
	"modern_garden": {
		"id": "modern_garden",
		"name": "现代景观花园与步道",
		"description": "在前院东侧铺石路，沿树篱和水池装地灯",
		"requirements": [
			{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷或露台旧货棚"},
			{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆或旧屋窗框料堆"},
			{"materialId": "copper_wire", "count": 1, "locationHint": "发电机棚"},
		],
	},
	"indoor_spa_pool": {
		"id": "indoor_spa_pool",
		"name": "室内恒温泳池水疗房",
		"description": "在东北侧扩建室内恒温泳池和按摩池",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 4, "locationHint": "湖边船屋或江畔旧渡栈"},
			{"materialId": "weathered_stone", "count": 3, "locationHint": "岸边旧帐篷或露台旧货棚"},
			{"materialId": "copper_wire", "count": 2, "locationHint": "发电机棚"},
		],
	},
}

# Collision layers for PlacementSystem raycasting
const LAYER_WORLD := 1
const LAYER_FLOOR := 2
const LAYER_WALL := 4
const LAYER_SURFACE := 8
const LAYER_CEILING := 16
# Render layer 4: only the cabin's wall/floor visual surfaces for Decal grime (never arms, tools or furniture).
const DECAL_SURFACE_LAYER_BIT := 3

var stage: int = 0
var house_style: String = "classic_log"
var door_open: bool = false
var door_bolted: bool = false
## Extra pivot yaw (radians) driven by the night director while someone knocks
## from outside; update_cabin adds it on top of the open/closed angle.
var door_wiggle_offset: float = 0.0
var campfire_lit: bool = true
var _campfire_boost: float = 0.0
var _campfire_sparks_boosted: bool = false
var expansions: Dictionary = {
	"lakeside_deck": false,
	"sunroom": false,
	"yard_fence": false,
	"string_lights": false,
	"modern_garage": false,
	"modern_garden": false,
	"indoor_spa_pool": false,
}

var _stage0_group: Node3D
var _stage1_group: Node3D
var _stage2_group: Node3D
var _roof_snow_group: Node3D
var _snow_enabled := false
var _workbench_node: Node3D
var _computer_node: Node3D
var _camp_lantern_group: Node3D
var _camp_lantern_light: OmniLight3D
var _campfire_node: Node3D
var _expansion_groups: Dictionary = {}
var _door_pivot: Node3D
var _door_collider: CollisionShape3D
var _door_bolt_bar: Node3D
var _current_bolt: float = 0.0

# Style-customizable materials & architectural variant groups
var _floor_mat: StandardMaterial3D
var _beam_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _roof_mat: StandardMaterial3D
var _west_wall_mesh: MeshInstance3D
var _east_wall_mesh: MeshInstance3D
var _nordic_glass_group: Node3D
var _wabi_accent_group: Node3D
var _modern_villa_group: Node3D
var _european_manor_group: Node3D
var _penthouse_lobby_group: Node3D
var _penthouse_suite_group: Node3D
var _sky_loft_suite_group: Node3D
var _sky_attic_suite_group: Node3D
var _penthouse_skyline_group: Node3D
var _penthouse_workbench_node: Node3D
var _loft_workbench_node: Node3D
var _attic_workbench_node: Node3D
var _penthouse_lights: Array[OmniLight3D] = []
var _penthouse_skyline_mats: Array[ShaderMaterial] = []
var _penthouse_pano_mat: ShaderMaterial

var breaker_controls_lamp := false
var breaker_on := false
var _warm_light: OmniLight3D
var _porch_light: OmniLight3D
var _lamp_bulb_mat: StandardMaterial3D
var _chimney_smoke: GPUParticles3D
var _campfire_light: OmniLight3D
var _campfire_flame: MeshInstance3D
var _campfire_flame_mat: ShaderMaterial
var _campfire_sparks: GPUParticles3D
var _campfire_smoke: GPUParticles3D
var _porch_glow_mat: StandardMaterial3D
var _porch_lamp_auto: bool = false
var _porch_lamp_fade: float = 0.0
var _window_rain_mat: ShaderMaterial
var _rain_glass_amount: float = 0.0
var _glass_condensation: float = 0.0
var _tod_local: float = -1.0
var _wetness: float = 0.0
var _snow_accum: float = 0.0
var _eave_drips: Array[GPUParticles3D] = []
var _eave_drip_mat: StandardMaterial3D
var _window_shafts: Array[MeshInstance3D] = []
var _window_shaft_mat: ShaderMaterial
var _sun_patch_mesh: MeshInstance3D
var _sun_patch_mat: ShaderMaterial
var _interior_shafts: Array[MeshInstance3D] = []
var _interior_shaft_mat: ShaderMaterial
var _day_fill_light: OmniLight3D
var _interior_dust: GPUParticles3D
var _interior_traces_group: Node3D
var _interior_probe: ReflectionProbe
var _probe_refresh_frames: int = 0
var _probe_refresh_timer: float = 0.0
var _probe_settle_frames: int = 0
var _probe_was_warm: bool = false
var _wear_frame: Transform3D = Transform3D(Basis.IDENTITY, Vector3.INF)
var _warm_glow_mat: StandardMaterial3D
var _porch_glow_sprite_mat: StandardMaterial3D
var _warm_glow_sprite_mat: StandardMaterial3D
var _campfire_glow_mat: StandardMaterial3D
var _roof_blankets: Array[MeshInstance3D] = []
var _wind_chime_pivot: Node3D
var _wind_chime_impulse: float = 0.0
var _expansion_lights: Array[OmniLight3D] = []
var _current_door_angle: float = 0.0


# Separate display meshes from the physics shapes and attachment points.
const KIT_PATH := "res://assets/architecture/cabin.glb"
const SURFACE_SHADER := preload("res://shaders/cabin_surface.gdshader")
var _kit: Dictionary[String, Mesh] = {}
var _siding := ShaderMaterial.new()
var _slate := ShaderMaterial.new()
var _glazing := ShaderMaterial.new()
var _porch: MeshInstance3D
var _wall_sections: Array[MeshInstance3D] = []


func _load_kit() -> void:
	var source := MeshBuilder.build_blueprint({"id": "cabin", "modelPath": KIT_PATH})
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		_kit[part.name] = part.mesh
	source.free()
	_siding.shader = SURFACE_SHADER
	_slate.shader = SURFACE_SHADER
	_slate.set_shader_parameter("slate", true)
	for surface: ShaderMaterial in [_siding]:
		surface.set_shader_parameter("interior_half", Vector3(HALF_W, WALL_H * 0.5, HALF_D))
		surface.set_shader_parameter("interior_floor_y", FLOOR_Y)
		surface.set_shader_parameter("interior_wear", 1.0)
	_glazing.shader = preload("res://shaders/cabin_glass.gdshader")
	_glazing.next_pass = _window_rain_mat


func _sync_envelope() -> void:
	for surface: ShaderMaterial in [_siding, _slate]:
		var mat := _roof_mat if surface == _slate else _wall_mat
		surface.set_shader_parameter("base_map", mat.albedo_texture)
		surface.set_shader_parameter("normal_map", mat.normal_texture)
		surface.set_shader_parameter("rough_map", mat.roughness_texture)
		surface.set_shader_parameter("tint", mat.albedo_color)
	var wood := house_style in ["classic_log", "nordic_glass"] and wall_surface_style == "default"
	for section in _wall_sections:
		var size: Vector3 = section.get_meta("section_size")
		var rows := clampi(roundi(size.y / 0.242), 1, 12)
		section.mesh = _kit["Boards%d" % rows if wood else "Panel"]
		section.scale = size / section.mesh.get_aabb().size


func _part(key: String, mat: Material, pos: Vector3, size := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = _kit[key]
	part.material_override = mat
	part.position = pos
	if size != Vector3.ZERO:
		part.scale = size / part.mesh.get_aabb().size
	return part


func _mark_decal_surface(node: GeometryInstance3D) -> void:
	if node == null:
		return
	node.layers = node.layers | (1 << DECAL_SURFACE_LAYER_BIT)


func _joinery(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var sideways := size.z > size.x
	var span := Vector3(size.z, size.y, size.x) if sideways else size
	var key := "Rail"
	if mat == _wall_mat:
		key = "Panel"
		mat = _siding
	elif mat == _window_rain_mat:
		key = "Pane"
		mat = _glazing
	elif size.y > maxf(size.x, size.z):
		key = "Post"
	elif span.z > 0.35:
		key = "Slab"
	var piece := _part(key, mat, pos, span)
	if sideways:
		piece.rotation.y = PI * 0.5
	if key == "Panel":
		piece.set_meta("section_size", span)
		_wall_sections.append(piece)
	return piece


func _build_roof(stone: Material) -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color.html("#514b40")
	metal.metallic = 0.78
	metal.roughness = 0.44
	var top := FLOOR_Y + WALL_H
	var snow := ProceduralTextures.make_material("snow", Color.WHITE, 0.78, 0.02,
			Vector3.ONE * 1.6, "snow_normal", 0.65, true, "snow_rough")
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * 1.79, top + 0.67, 0)
		var plane := _part("Slate", _slate, center)
		plane.basis = Basis(Vector3.UP, PI if side > 0 else 0.0) * Basis(Vector3.BACK, 0.36)
		_stage1_group.add_child(plane)
		var blanket := _part("Slab", snow, center + Vector3.UP * 0.17, Vector3(3.89, 0.14, 6.53))
		blanket.rotation.z = -side * 0.36
		blanket.set_meta("base_scale", blanket.scale)
		_roof_snow_group.add_child(blanket)
		_roof_blankets.append(blanket)
		_stage1_group.add_child(_part("Gutter", metal, Vector3(3.69 * side, top - 0.07, 0)))
		for end: float in [-1.0, 1.0]:
			var fascia := _joinery(Vector3(3.87, 0.18, 0.104), _beam_mat,
					center + Vector3(0, -0.045, 3.205 * end))
			fascia.rotation.z = -side * 0.36
			_stage1_group.add_child(fascia)
		var base := Vector3(0, top, side * HALF_D)
		_stage1_group.add_child(_part("Gable", _siding, base))
		_stage1_group.add_child(_part("Truss", _beam_mat, base + Vector3(0, 0, side * 0.048)))
	_stage1_group.add_child(_part("Ridge", _slate, Vector3(0, top + 1.455, 0)))
	_stage1_group.add_child(_part("Chimney", stone, Vector3(-1.55, top + 1.35, -0.75)))


func _ready() -> void:
	name = "Cabin"
	_stage0_group = Node3D.new()
	_stage0_group.name = "Stage0Skeleton"
	_stage1_group = Node3D.new()
	_stage1_group.name = "Stage1WallsRoof"
	_stage2_group = Node3D.new()
	_stage2_group.name = "Stage2PanoramicWindow"
	_roof_snow_group = Node3D.new()
	_roof_snow_group.name = "RoofSnow"

	_window_rain_mat = ShaderMaterial.new()
	_window_rain_mat.shader = WINDOW_RAIN_SHADER
	_window_rain_mat.set_shader_parameter("glass_tint", Color(0.86, 0.94, 0.98, 0.055))
	_window_rain_mat.set_shader_parameter("rain_intensity", 0.0)
	_window_rain_mat.set_shader_parameter("streak_scale", 2.4)

	_load_kit()
	add_child(_stage0_group)
	_build_stage0_skeleton()
	_build_door()
	_build_workbench()
	_build_home_computer()
	_build_porch_lantern()
	_build_wind_chime()
	_build_interior_pendant()
	_build_yard_campfire()
	_build_stage1_walls_and_roof()
	_build_stage2_lakeside_window()
	_build_eave_drips()
	_build_window_shafts()
	_build_interior_day_light()
	_build_interior_traces()
	_build_style_variants()
	_build_expansions()

	_stage1_group.add_child(_roof_snow_group)
	add_child(_stage1_group)
	add_child(_stage2_group)

	# Indoor reflection probe: gives polished floors, glass & brass real warm-light reflections
	var interior_probe := ReflectionProbe.new()
	interior_probe.name = "CabinInteriorProbe"
	interior_probe.size = Vector3((HALF_W + 0.3) * 2.0, WALL_H + 0.4, (HALF_D + 0.3) * 2.0)
	interior_probe.position = Vector3(0.0, FLOOR_Y + WALL_H * 0.5, 0.0)
	interior_probe.intensity = 1.0
	interior_probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	interior_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	interior_probe.box_projection = true
	interior_probe.interior = true
	_stage1_group.add_child(interior_probe)
	_interior_probe = interior_probe

	set_house_style("classic_log")
	set_stage(0)
	set_roof_snow(false)
	set_door_open(false)
	set_campfire_lit(true)
	_build_porch_glow_sprite()
	for exp_id: String in EXPANSION_ORDER:
		set_expansion_built(exp_id, false)


func set_stage(new_stage: int) -> void:
	stage = clampi(new_stage, -1, 2)
	var has_house := stage >= 0
	_set_group_active(_stage0_group, has_house)
	_set_group_active(_stage1_group, stage >= 1)
	_set_group_active(_stage2_group, stage >= 2)
	set_roof_snow(_snow_enabled)
	if _chimney_smoke:
		_chimney_smoke.emitting = stage >= 1
	if _workbench_node:
		_workbench_node.position = Vector3(2.25, FLOOR_Y, 1.55) if has_house else Vector3(0.0, 0.0, -1.6)
	if _camp_lantern_group:
		_camp_lantern_group.visible = not has_house
	if _campfire_node:
		_set_group_active(_campfire_node, has_house)
	if has_house and _door_collider:
		_door_collider.disabled = door_open
	_apply_style_visibility()
	request_probe_refresh()


func set_quality_level(preset: String) -> void:
	# High quality turns on soft shadow filtering on the interior probe and
	# keeps the pendant's cube shadow map crisp; lower presets stay cheaper.
	var high := preset == "high"
	if _interior_probe:
		_interior_probe.enable_shadows = high
		_interior_probe.max_distance = 24.0 if high else 12.0
	if _warm_light:
		_warm_light.shadow_blur = 3.2 if high else (1.6 if preset == "balanced" else 0.6)
		_warm_light.shadow_normal_bias = 1.0 if high else 1.6
	request_probe_refresh()


func set_house_style(style_id: String) -> void:
	const VALID_STYLES: Array[String] = [
		"classic_log",
		"nordic_glass",
		"wabi_tea",
		"modern_villa",
		"nyc_penthouse",
		"sky_loft",
		"sky_attic",
		"european_manor",
	]
	if not VALID_STYLES.has(style_id):
		style_id = "classic_log"
	house_style = style_id

	var bundle := ProceduralTextures.get_bundle()
	if _wall_mat and _beam_mat and _roof_mat and _floor_mat:
		# Reset base textures before applying style-specific luxury PBR maps
		_wall_mat.albedo_texture = bundle.get("wood_planks", null)
		_wall_mat.normal_texture = bundle.get("wood_planks_normal", null)
		_floor_mat.albedo_texture = bundle.get("wood_floor", null)
		_floor_mat.normal_texture = bundle.get("wood_floor_normal", null)
		match house_style:
			"nordic_glass":
				_wall_mat.albedo_color = Color.hex(0xd3dae0ff)
				_beam_mat.albedo_color = Color.hex(0x3a424bff)
				_roof_mat.albedo_color = Color.hex(0x4b535cff)
				_floor_mat.albedo_color = Color.hex(0xe8e2d8ff)
			"wabi_tea":
				_wall_mat.albedo_texture = bundle.get("plaster", _wall_mat.albedo_texture)
				_wall_mat.normal_texture = bundle.get("plaster_normal", _wall_mat.normal_texture)
				_wall_mat.albedo_color = Color.hex(0xe2dacaff)
				_beam_mat.albedo_color = Color.hex(0x4a3628ff)
				_roof_mat.albedo_color = Color.hex(0x3b4047ff)
				_floor_mat.albedo_color = Color.hex(0xd8cb9cff)
			"modern_villa":
				_wall_mat.albedo_texture = bundle.get("plaster", _wall_mat.albedo_texture)
				_wall_mat.normal_texture = bundle.get("plaster_normal", _wall_mat.normal_texture)
				_floor_mat.albedo_texture = bundle.get("parquet", _floor_mat.albedo_texture)
				_floor_mat.normal_texture = bundle.get("parquet_normal", _floor_mat.normal_texture)
				_wall_mat.albedo_color = Color.hex(0xdad8d4ff)
				_beam_mat.albedo_color = Color.hex(0x20242aff)
				_roof_mat.albedo_color = Color.hex(0x262a30ff)
				_floor_mat.albedo_color = Color.hex(0xd2c3b0ff)
			"nyc_penthouse", "sky_loft", "sky_attic":
				_wall_mat.albedo_texture = bundle.get("concrete", _wall_mat.albedo_texture)
				_wall_mat.normal_texture = bundle.get("concrete_normal", _wall_mat.normal_texture)
				_floor_mat.albedo_texture = bundle.get("marble", _floor_mat.albedo_texture)
				_floor_mat.normal_texture = bundle.get("marble_normal", _floor_mat.normal_texture)
				_wall_mat.albedo_color = Color.hex(0x363b44ff)
				_beam_mat.albedo_color = Color.hex(0x1b1f26ff)
				_roof_mat.albedo_color = Color.hex(0x1f242cff)
				_floor_mat.albedo_color = Color.hex(0xe6e4e0ff)
			"european_manor":
				_wall_mat.albedo_texture = bundle.get("brick", _wall_mat.albedo_texture)
				_wall_mat.normal_texture = bundle.get("brick_normal", _wall_mat.normal_texture)
				_floor_mat.albedo_texture = bundle.get("parquet", _floor_mat.albedo_texture)
				_floor_mat.normal_texture = bundle.get("parquet_normal", _floor_mat.normal_texture)
				_wall_mat.albedo_color = Color.hex(0xe2cfc2ff)
				_beam_mat.albedo_color = Color.hex(0xf0eae0ff)
				_roof_mat.albedo_color = Color.hex(0x3a404aff)
				_floor_mat.albedo_color = Color.hex(0xd6bfa2ff)
			_:
				_wall_mat.albedo_color = Color.hex(0xe8d5beff)
				_beam_mat.albedo_color = Color.hex(0x8c6340ff)
				_roof_mat.albedo_color = Color.hex(0xc9bdb2ff)
				_floor_mat.albedo_color = Color.hex(0xe6d3bcff)

		_apply_surface_overrides()
		var finish := "wood_planks"
		if wall_surface_style != "default":
			finish = str(WALL_SURFACE_DEFS[wall_surface_style].get("tex", finish))
		elif house_style == "european_manor":
			finish = "brick"
		elif house_style in ["modern_villa", "wabi_tea"]:
			finish = "plaster"
		elif is_highrise_style_id(house_style):
			finish = "concrete"
		_wall_mat.roughness_texture = bundle.get(finish + "_rough")
		_sync_envelope()

	_apply_style_visibility()


func set_wall_surface(style_id: String) -> void:
	if not WALL_SURFACE_DEFS.has(style_id):
		style_id = "default"
	wall_surface_style = style_id
	set_house_style(house_style)
	request_probe_refresh()


func set_floor_surface(style_id: String) -> void:
	if not FLOOR_SURFACE_DEFS.has(style_id):
		style_id = "default"
	floor_surface_style = style_id
	set_house_style(house_style)
	request_probe_refresh()


func request_probe_refresh() -> void:
	# The interior reflection probe updates once, so re-capture it a few
	# frames later after furniture, lighting or surface changes settle.
	_probe_refresh_frames = maxi(_probe_refresh_frames, 2)


func _refresh_interior_probe() -> void:
	if _interior_probe == null or stage < 1:
		return
	# Re-assigning UPDATE_ONCE to a probe that is already ONCE is a no-op, so
	# flip to ALWAYS for a couple of frames and then back to ONCE — that value
	# change is what marks the probe dirty and forces a fresh capture.
	_interior_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
	_probe_settle_frames = 2
	_probe_was_warm = _warm_light != null and _warm_light.light_energy > 0.8
	_probe_refresh_timer = 3.0


func _apply_surface_overrides() -> void:
	if _wall_mat == null or _floor_mat == null:
		return
	var bundle := ProceduralTextures.get_bundle()
	if wall_surface_style != "default" and WALL_SURFACE_DEFS.has(wall_surface_style):
		var wd: Dictionary = WALL_SURFACE_DEFS[wall_surface_style]
		var wtex := str(wd.get("tex", ""))
		var wnor := str(wd.get("normal", ""))
		if not wtex.is_empty():
			_wall_mat.albedo_texture = bundle.get(wtex, _wall_mat.albedo_texture)
			_wall_mat.normal_texture = bundle.get(wnor, _wall_mat.normal_texture)
		_wall_mat.albedo_color = Color.html(str(wd.get("color", "#ffffff")))
	if floor_surface_style != "default" and FLOOR_SURFACE_DEFS.has(floor_surface_style):
		var fd: Dictionary = FLOOR_SURFACE_DEFS[floor_surface_style]
		var ftex := str(fd.get("tex", ""))
		var fnor := str(fd.get("normal", ""))
		if not ftex.is_empty():
			_floor_mat.albedo_texture = bundle.get(ftex, _floor_mat.albedo_texture)
			_floor_mat.normal_texture = bundle.get(fnor, _floor_mat.normal_texture)
		_floor_mat.albedo_color = Color.html(str(fd.get("color", "#ffffff")))


static func is_highrise_style_id(style_id: String) -> bool:
	return style_id == "nyc_penthouse" or style_id == "sky_loft" or style_id == "sky_attic"


func _apply_style_visibility() -> void:
	var is_nordic := house_style == "nordic_glass"
	var is_wabi := house_style == "wabi_tea"
	var is_villa := house_style == "modern_villa"
	var is_manor := house_style == "european_manor"
	var is_penthouse := house_style == "nyc_penthouse"
	var is_loft := house_style == "sky_loft"
	var is_attic := house_style == "sky_attic"
	var is_highrise := is_penthouse or is_loft or is_attic
	var use_panoramic_sides := is_nordic or is_villa
	if _porch:
		_porch.visible = stage >= 1 and house_style == "classic_log"
	if _west_wall_mesh:
		_west_wall_mesh.visible = stage >= 1 and not use_panoramic_sides
	if _east_wall_mesh:
		_east_wall_mesh.visible = stage >= 1 and not use_panoramic_sides
	if _nordic_glass_group:
		_set_group_active(_nordic_glass_group, stage >= 1 and use_panoramic_sides)
	if _wabi_accent_group:
		_set_group_active(_wabi_accent_group, stage >= 1 and is_wabi)
	if _modern_villa_group:
		_set_group_active(_modern_villa_group, stage >= 1 and is_villa)
	if _european_manor_group:
		_set_group_active(_european_manor_group, stage >= 1 and is_manor)
	if _penthouse_lobby_group:
		_set_group_active(_penthouse_lobby_group, stage >= 1 and is_highrise)
	if _penthouse_suite_group:
		_set_group_active(_penthouse_suite_group, stage >= 2 and is_penthouse)
	if _sky_loft_suite_group:
		_set_group_active(_sky_loft_suite_group, stage >= 2 and is_loft)
	if _sky_attic_suite_group:
		_set_group_active(_sky_attic_suite_group, stage >= 2 and is_attic)
	if _penthouse_skyline_group:
		_set_group_active(_penthouse_skyline_group, stage >= 2 and is_highrise)
	if _interior_traces_group:
		# Classic/Nordic/Wabi interiors show lived-in traces; high-rise suites keep their staged look.
		_set_group_active(_interior_traces_group, stage >= 1 and not is_highrise and not is_villa and not is_manor)
	if _computer_node:
		_set_group_active(_computer_node, stage >= 1 and house_style in ["classic_log", "nordic_glass", "wabi_tea"])


func is_penthouse_style() -> bool:
	return is_highrise_style_id(house_style) and stage >= 2


func is_in_penthouse(world_pos: Vector3) -> bool:
	if not is_penthouse_style():
		return false
	var pos := to_local(world_pos)
	return pos.y >= PENTHOUSE_ALTITUDE - 4.0


func get_penthouse_spawn_world_pos() -> Vector3:
	match house_style:
		"sky_loft":
			return to_global(LOFT_SPAWN_LOCAL_POS)
		"sky_attic":
			return to_global(ATTIC_SPAWN_LOCAL_POS)
		_:
			return to_global(PH_SPAWN_LOCAL_POS)


func get_lobby_exit_world_pos() -> Vector3:
	return to_global(LOBBY_EXIT_LOCAL_POS)


func get_penthouse_elevator_world_pos() -> Vector3:
	match house_style:
		"sky_loft":
			return to_global(LOFT_ELEVATOR_LOCAL_POS)
		"sky_attic":
			return to_global(ATTIC_ELEVATOR_LOCAL_POS)
		_:
			return to_global(PH_ELEVATOR_LOCAL_POS)


func get_workbench_world_pos_for(player_pos: Vector3) -> Vector3:
	if is_in_penthouse(player_pos):
		if house_style == "sky_loft" and _loft_workbench_node:
			return _loft_workbench_node.global_position + Vector3(0.0, 0.45, 0.0)
		if house_style == "sky_attic" and _attic_workbench_node:
			return _attic_workbench_node.global_position + Vector3(0.0, 0.45, 0.0)
		if _penthouse_workbench_node:
			return _penthouse_workbench_node.global_position + Vector3(0.0, 0.45, 0.0)
	return get_workbench_world_pos()


func get_workbench_world_pos() -> Vector3:
	if _workbench_node:
		return _workbench_node.global_position + Vector3(0.0, 0.45, 0.0)
	return to_global(WORKBENCH_POS)


func get_door_world_pos() -> Vector3:
	return to_global(DOOR_HITBOX_POS)


func get_campfire_world_pos() -> Vector3:
	return to_global(CAMPFIRE_POS)


func get_campfire_seat_world_pos() -> Vector3:
	return to_global(CAMPFIRE_SEAT_POS)


func get_wind_chime_world_pos() -> Vector3:
	return to_global(WIND_CHIME_POS)


func set_campfire_lit(lit: bool) -> void:
	campfire_lit = lit
	if not lit:
		_campfire_boost = 0.0
	if _campfire_flame:
		_campfire_flame.visible = lit
	if _campfire_sparks:
		_campfire_sparks.emitting = lit
		_campfire_sparks.amount = 34
		_campfire_sparks_boosted = false
	if _campfire_smoke:
		_campfire_smoke.emitting = lit
	if _campfire_glow_mat:
		_campfire_glow_mat.albedo_color.a = 0.0 if not lit else _campfire_glow_mat.albedo_color.a
	if _campfire_light and not lit:
		_campfire_light.light_energy = 0.0


func toggle_campfire() -> bool:
	set_campfire_lit(not campfire_lit)
	return campfire_lit


func stoke_campfire(duration: float = 75.0) -> void:
	if not campfire_lit:
		return
	_campfire_boost = minf(240.0, _campfire_boost + duration)


func get_campfire_boost() -> float:
	return _campfire_boost


func set_roof_snow(enabled: bool) -> void:
	_snow_enabled = enabled
	if enabled:
		_snow_accum = 1.0
	elif _snow_accum > 0.0 and stage < 1:
		_snow_accum = 0.0
	_roof_snow_group.visible = enabled and stage >= 1
	_apply_roof_snow_visual()


func _apply_roof_snow_visual() -> void:
	var visible_snow := _snow_enabled or _snow_accum > 0.02
	_roof_snow_group.visible = visible_snow and stage >= 1
	if not _roof_snow_group.visible:
		return
	var amount := 1.0 if _snow_enabled else _snow_accum
	for blanket in _roof_blankets:
		var base: Vector3 = blanket.get_meta("base_scale", Vector3.ONE)
		blanket.scale = Vector3(base.x, base.y * (0.04 + amount * 0.96), base.z)


func _build_eave_drips() -> void:
	# Water dripping off the gutter line along both long eaves
	var drip_tex := ProceduralTextures.create_water_drop_texture(32)
	var drop_mesh := QuadMesh.new()
	drop_mesh.size = Vector2(0.030, 0.17)
	_eave_drip_mat = StandardMaterial3D.new()
	_eave_drip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eave_drip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_eave_drip_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_eave_drip_mat.albedo_texture = drip_tex
	_eave_drip_mat.albedo_color = Color(0.80, 0.90, 1.0, 0.62)
	_eave_drip_mat.no_depth_test = false
	drop_mesh.material = _eave_drip_mat

	var top := FLOOR_Y + WALL_H
	var eave_y := top - 0.06
	var eave_x := 3.69
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var proc := ParticleProcessMaterial.new()
			proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			proc.emission_box_extents = Vector3(0.08, 0.02, 1.65)
			proc.direction = Vector3(0.0, -1.0, 0.0)
			proc.spread = 1.5
			proc.initial_velocity_min = 0.35
			proc.initial_velocity_max = 0.7
			proc.gravity = Vector3(0.0, -9.8, 0.0)
			proc.scale_min = 0.65
			proc.scale_max = 1.25
			proc.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT

			var drip := GPUParticles3D.new()
			drip.name = "EaveDrip"
			drip.position = Vector3(side * eave_x, eave_y, end * 1.75)
			drip.amount = 34
			drip.lifetime = 0.95
			drip.preprocess = 0.8
			drip.visibility_aabb = AABB(Vector3(-1.5, -4.5, -2.2), Vector3(3.0, 5.5, 4.4))
			drip.process_material = proc
			drip.draw_pass_1 = drop_mesh
			drip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			drip.emitting = false
			_stage1_group.add_child(drip)
			_eave_drips.append(drip)


func _build_window_shafts() -> void:
	# Soft night-time window-light beams spilling out across the porch and yard
	_window_shaft_mat = ShaderMaterial.new()
	_window_shaft_mat.shader = LIGHT_SHAFT_SHADER
	_window_shaft_mat.set_shader_parameter("u_color", Color(1.0, 0.82, 0.52, 1.0))
	_window_shaft_mat.set_shader_parameter("u_intensity", 0.0)

	var win_y := FLOOR_Y + 1.55
	var win_z := -HALF_D
	var quad := QuadMesh.new()
	quad.size = Vector2(3.4, 4.2)
	for i in range(3):
		var shaft := MeshInstance3D.new()
		shaft.name = "WindowLightShaft%d" % i
		shaft.mesh = quad
		shaft.material_override = _window_shaft_mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft.position = Vector3(float(i - 1) * 1.15, win_y + 0.1, win_z - 2.1)
		# Quad +Y is the far end: tilt down/away so the beam spills out over the yard
		shaft.rotation = Vector3(-1.02, PI + (float(i) - 1.0) * 0.16, 0.0)
		shaft.visible = false
		_stage2_group.add_child(shaft)
		_window_shafts.append(shaft)


func _build_interior_day_light() -> void:
	# Soft diffuse sky light entering the lake-facing window; replaces the
	# pendant lamp as the daytime key light so noon interiors read as daylight.
	_day_fill_light = OmniLight3D.new()
	_day_fill_light.name = "WindowSkyFill"
	_day_fill_light.light_color = Color(0.82, 0.90, 1.0)
	_day_fill_light.light_energy = 0.0
	_day_fill_light.omni_range = 8.0
	_day_fill_light.omni_attenuation = 1.3
	_day_fill_light.position = Vector3(0.0, FLOOR_Y + 1.62, -1.45)
	_day_fill_light.shadow_enabled = false
	_stage1_group.add_child(_day_fill_light)

	# Golden-hour shafts streaming from the panoramic window down onto the floor
	_interior_shaft_mat = ShaderMaterial.new()
	_interior_shaft_mat.shader = LIGHT_SHAFT_SHADER
	_interior_shaft_mat.set_shader_parameter("u_color", Color(1.0, 0.78, 0.48, 1.0))
	_interior_shaft_mat.set_shader_parameter("u_intensity", 0.0)
	_interior_shaft_mat.set_shader_parameter("u_dust", 0.8)

	var win_y := FLOOR_Y + 1.55
	var win_z := -HALF_D
	for i in range(3):
		var source := Vector3(float(i - 1) * 1.35, win_y + 0.45, win_z + 0.06)
		var target := Vector3(source.x * 1.25 + 0.35, FLOOR_Y + 0.04, win_z + 3.35)
		var y_axis := (source - target).normalized()
		var x_axis := Vector3.RIGHT
		var z_axis := x_axis.cross(y_axis).normalized()
		var length := source.distance_to(target)
		var quad := QuadMesh.new()
		quad.size = Vector2(1.18, length)
		var shaft := MeshInstance3D.new()
		shaft.name = "InteriorSunShaft%d" % i
		shaft.mesh = quad
		shaft.material_override = _interior_shaft_mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft.transform = Transform3D(Basis(x_axis, y_axis, z_axis), (source + target) * 0.5)
		shaft.visible = false
		_stage2_group.add_child(shaft)
		_interior_shafts.append(shaft)

	# Floating dust motes that catch the light inside the cabin
	var soft_tex := ProceduralTextures.create_soft_circle_texture(24)
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(1.7, 0.75, 1.25)
	proc.gravity = Vector3(0.012, 0.008, 0.006)
	proc.initial_velocity_min = 0.012
	proc.initial_velocity_max = 0.05
	proc.turbulence_enabled = true
	proc.turbulence_noise_strength = 0.22
	proc.turbulence_noise_scale = 0.9
	proc.scale_min = 0.35
	proc.scale_max = 0.9
	var quad_mesh := QuadMesh.new()
	quad_mesh.size = Vector2(0.022, 0.022)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dust_mat.albedo_texture = soft_tex
	dust_mat.albedo_color = Color(1.0, 0.92, 0.72, 0.30)
	quad_mesh.material = dust_mat
	_interior_dust = GPUParticles3D.new()
	_interior_dust.name = "InteriorDustMotes"
	_interior_dust.amount = 40
	_interior_dust.lifetime = 11.0
	_interior_dust.preprocess = 5.5
	_interior_dust.position = Vector3(0.0, FLOOR_Y + 1.35, -1.45)
	_interior_dust.visibility_aabb = AABB(Vector3(-2.4, -1.5, -1.9), Vector3(4.8, 3.0, 3.8))
	_interior_dust.process_material = proc
	_interior_dust.draw_pass_1 = quad_mesh
	_interior_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_interior_dust.emitting = false
	_interior_dust.visible = false
	_stage2_group.add_child(_interior_dust)

	# Warm mullioned sun pool laid on the plank floor beneath the window
	_sun_patch_mat = ShaderMaterial.new()
	_sun_patch_mat.shader = SUN_PATCH_SHADER
	_sun_patch_mat.set_shader_parameter("sun_tex", ProceduralTextures.create_sun_mottle_texture(128))
	_sun_patch_mat.set_shader_parameter("u_color", Color(1.0, 0.84, 0.58, 1.0))
	_sun_patch_mat.set_shader_parameter("u_intensity", 0.0)
	var patch_quad := QuadMesh.new()
	patch_quad.size = Vector2(4.1, 1.65)
	_sun_patch_mesh = MeshInstance3D.new()
	_sun_patch_mesh.name = "InteriorSunPatch"
	_sun_patch_mesh.mesh = patch_quad
	_sun_patch_mesh.material_override = _sun_patch_mat
	_sun_patch_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sun_patch_mesh.position = Vector3(0.0, FLOOR_Y + 0.006, -HALF_D + 0.92)
	_sun_patch_mesh.rotation.x = -PI * 0.5
	_stage2_group.add_child(_sun_patch_mesh)


func _build_interior_traces() -> void:
	# Lived-in details that make the cabin feel inhabited: doormat, slippers,
	# floor wear near the threshold and timber skirting along the walls.
	var grp := Node3D.new()
	grp.name = "InteriorTraces"
	_interior_traces_group = grp
	_stage1_group.add_child(grp)

	var doormat_mat := ProceduralTextures.make_material(
		"woven_rug", Color.hex(0x7a6650ff), 0.94, 0.0, Vector3(1.4, 1.4, 1.4), "woven_rug_normal", 0.85, false
	)
	var doormat := _make_box(Vector3(0.78, 0.022, 0.46), doormat_mat, Vector3(0.0, FLOOR_Y + 0.011, HALF_D - 0.48))
	doormat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(doormat)
	var border_mat := StandardMaterial3D.new()
	border_mat.albedo_color = Color.hex(0x44392cff)
	border_mat.roughness = 0.95
	for zz: float in [-0.212, 0.212]:
		var strip := _make_box(Vector3(0.74, 0.024, 0.032), border_mat, Vector3(0.0, FLOOR_Y + 0.012, HALF_D - 0.48 + zz))
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(strip)

	# Felt slippers tucked beside the doormat, angled as if just stepped out of
	var slipper_mat := ProceduralTextures.make_material(
		"fabric", Color.hex(0x9c8872ff), 0.96, 0.0, Vector3(3.5, 3.5, 3.5), "fabric_normal", 0.7, false
	)
	var slipper_dark := StandardMaterial3D.new()
	slipper_dark.albedo_color = Color.hex(0x4c3e30ff)
	slipper_dark.roughness = 0.96
	var slippers := Node3D.new()
	slippers.name = "Slippers"
	slippers.position = Vector3(-0.66, FLOOR_Y, HALF_D - 0.62)
	slippers.rotation.y = 0.32
	for side: float in [-0.075, 0.075]:
		var sole := _make_box(Vector3(0.105, 0.032, 0.25), slipper_dark, Vector3(side, 0.016, 0.0))
		sole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slippers.add_child(sole)
		var upper := _make_box(Vector3(0.108, 0.052, 0.15), slipper_mat, Vector3(side, 0.056, 0.028))
		slippers.add_child(upper)
		var toe := MeshInstance3D.new()
		var toe_mesh := SphereMesh.new()
		toe_mesh.radius = 0.054
		toe_mesh.height = 0.09
		toe.mesh = toe_mesh
		toe.material_override = slipper_mat
		toe.position = Vector3(side, 0.055, 0.082)
		toe.scale = Vector3(1.0, 0.78, 1.15)
		slippers.add_child(toe)
		slippers.add_child(_make_box(Vector3(0.076, 0.008, 0.11), slipper_dark, Vector3(side, 0.084, -0.004)))
	grp.add_child(slippers)

	# Worn darker tracks on the plank floor where feet pass every day
	var wear_tex := ProceduralTextures.create_wear_scuff_texture(128)
	var wear_mat := StandardMaterial3D.new()
	wear_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wear_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wear_mat.albedo_texture = wear_tex
	wear_mat.albedo_color = Color(0.26, 0.18, 0.12, 0.55)
	wear_mat.disable_fog = true
	wear_mat.no_depth_test = false
	wear_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wear_spots: Array[Vector4] = [
		Vector4(0.05, FLOOR_Y + 0.004, 1.25, 0.82),
		Vector4(-0.55, FLOOR_Y + 0.004, 0.35, 0.62),
		Vector4(1.95, FLOOR_Y + 0.004, 1.20, 0.56),
		Vector4(0.0, FLOOR_Y + 0.004, 2.05, 0.48),
	]
	for spot: Vector4 in wear_spots:
		var quad := QuadMesh.new()
		quad.size = Vector2(spot.w * 2.0, spot.w * 1.35)
		var wear := MeshInstance3D.new()
		wear.mesh = quad
		wear.material_override = wear_mat
		wear.position = Vector3(spot.x, spot.y, spot.z)
		wear.rotation.x = -PI * 0.5
		wear.rotation.z = spot.x * 1.7
		wear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(wear)

	# Painted timber skirting boards along the inner walls
	var skirt_mat := ProceduralTextures.make_material(
		"wood_planks", Color.hex(0x7b5a3bff), 0.82, 0.0, Vector3(0.8, 0.8, 0.8), "wood_planks_normal", 0.6, true
	)
	var skirt_h := 0.12
	var skirt_y := FLOOR_Y + skirt_h * 0.5
	for sx: float in [-1.0, 1.0]:
		var side_skirt := _make_box(Vector3(0.035, skirt_h, HALF_D * 2.0 - 0.28), skirt_mat,
				Vector3(sx * (HALF_W - 0.098), skirt_y, 0.0))
		side_skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(side_skirt)
	var seg_w := HALF_W - 0.86
	var seg_cx := -(HALF_W + 0.72) * 0.5
	for sx: float in [-1.0, 1.0]:
		var south_skirt := _make_box(Vector3(seg_w, skirt_h, 0.035), skirt_mat,
				Vector3(sx * absf(seg_cx), skirt_y, HALF_D - 0.098))
		south_skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(south_skirt)

	# Window-sill still life: clay pot with a succulent and a stacked pair of
	# books on the left end of the panoramic sill.
	var sill_y := FLOOR_Y + 0.46

	var pot_mat := StandardMaterial3D.new()
	pot_mat.albedo_color = Color.hex(0xb86a48ff)
	pot_mat.roughness = 0.86
	var pot := MeshInstance3D.new()
	var pot_mesh := CylinderMesh.new()
	pot_mesh.top_radius = 0.072
	pot_mesh.bottom_radius = 0.052
	pot_mesh.height = 0.10
	pot.mesh = pot_mesh
	pot.material_override = pot_mat
	pot.position = Vector3(-2.18, sill_y + 0.05, -HALF_D + 0.115)
	grp.add_child(pot)
	var soil_mat := StandardMaterial3D.new()
	soil_mat.albedo_color = Color.hex(0x3a2a1eff)
	soil_mat.roughness = 0.96
	var soil_mesh := CylinderMesh.new()
	soil_mesh.top_radius = 0.064
	soil_mesh.bottom_radius = 0.064
	soil_mesh.height = 0.012
	var soil := MeshInstance3D.new()
	soil.mesh = soil_mesh
	soil.material_override = soil_mat
	soil.position = Vector3(-2.18, sill_y + 0.097, -HALF_D + 0.115)
	grp.add_child(soil)
	var succulent_mesh := MeshBuilder.plant_mesh(3, 0.10, 0.82, Color("#7ea36a"))
	succulent_mesh.position = Vector3(-2.18, sill_y, -HALF_D + 0.115)
	succulent_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	succulent_mesh.name = "SillSucculent"
	grp.add_child(succulent_mesh)

	var book_red := StandardMaterial3D.new()
	book_red.albedo_color = Color.hex(0x8d4a3aff)
	book_red.roughness = 0.88
	var book_blue := StandardMaterial3D.new()
	book_blue.albedo_color = Color.hex(0x465b73ff)
	book_blue.roughness = 0.88
	var page_mat := StandardMaterial3D.new()
	page_mat.albedo_color = Color.hex(0xe6dcc4ff)
	page_mat.roughness = 0.92
	var books := Node3D.new()
	books.name = "SillBooks"
	books.position = Vector3(-1.86, sill_y, -HALF_D + 0.13)
	books.rotation.y = 0.14
	books.add_child(_make_box(Vector3(0.24, 0.034, 0.17), book_blue, Vector3(0.0, 0.017, 0.0)))
	books.add_child(_make_box(Vector3(0.21, 0.026, 0.15), page_mat, Vector3(0.012, 0.018, 0.0)))
	books.add_child(_make_box(Vector3(0.22, 0.030, 0.155), book_red, Vector3(0.018, 0.050, 0.004)))
	books.add_child(_make_box(Vector3(0.19, 0.022, 0.135), page_mat, Vector3(0.028, 0.051, 0.004)))
	grp.add_child(books)


func _sync_interior_wear_frame() -> void:
	# Interior wall weathering is evaluated in world space inside the shader,
	# so refresh the cabin frame whenever the cabin is moved or rotated.
	var xform := global_transform
	if xform == _wear_frame:
		return
	_wear_frame = xform
	var right := global_basis.x.normalized()
	var forward := global_basis.z.normalized()
	_siding.set_shader_parameter("interior_origin", global_position)
	_siding.set_shader_parameter("interior_right", right)
	_siding.set_shader_parameter("interior_forward", forward)


func _make_glow_sprite(size: float, color: Color, tex: Texture2D) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = tex
	mat.albedo_color = color
	mat.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_porch_glow_sprite() -> void:
	var soft_tex := ProceduralTextures.create_soft_circle_texture(64)
	# Porch lantern halo
	var porch_halo := _make_glow_sprite(1.5, Color(1.0, 0.72, 0.38, 0.0), soft_tex)
	porch_halo.name = "PorchLanternHalo"
	porch_halo.position = Vector3(1.05, FLOOR_Y + 2.02, HALF_D + 0.34)
	porch_halo.layers = 2
	_porch_glow_sprite_mat = porch_halo.material_override as StandardMaterial3D
	_stage0_group.add_child(porch_halo)
	# Interior pendant halo
	var warm_halo := _make_glow_sprite(2.0, Color(1.0, 0.76, 0.44, 0.0), soft_tex)
	warm_halo.name = "PendantHalo"
	warm_halo.position = Vector3(0.0, FLOOR_Y + WALL_H - 0.5, -0.1)
	warm_halo.layers = 2
	_warm_glow_sprite_mat = warm_halo.material_override as StandardMaterial3D
	_stage1_group.add_child(warm_halo)


func set_door_open(open: bool) -> void:
	door_open = open
	if open:
		# Opening the door always throws the bolt first.
		door_bolted = false
	if _door_collider:
		_door_collider.disabled = door_open


func toggle_door() -> bool:
	set_door_open(not door_open)
	return door_open


func set_door_bolted(bolted: bool) -> void:
	if bolted:
		door_open = false
	door_bolted = bolted
	if _door_collider:
		_door_collider.disabled = door_open


func toggle_door_bolt() -> bool:
	set_door_bolted(not door_bolted)
	return door_bolted


func is_door_bolted() -> bool:
	return door_bolted


func set_expansion_built(exp_id: String, built: bool) -> void:
	if not expansions.has(exp_id):
		return
	expansions[exp_id] = built
	if _expansion_groups.has(exp_id):
		var grp: Node3D = _expansion_groups[exp_id]
		_set_group_active(grp, built)


func is_expansion_built(exp_id: String) -> bool:
	return bool(expansions.get(exp_id, false))


func ring_wind_chime(strength: float = 1.0) -> void:
	_wind_chime_impulse = minf(1.6, _wind_chime_impulse + strength)


func ignite_porch_lamp() -> void:
	_porch_lamp_auto = true


func reset_porch_lamp() -> void:
	_porch_lamp_auto = false


func is_porch_lamp_lit() -> bool:
	return _porch_lamp_auto


func is_inside(world_pos: Vector3) -> bool:
	if stage < 0:
		return false
	var pos := to_local(world_pos)
	if is_penthouse_style() and pos.y >= PENTHOUSE_ALTITUDE - 4.0:
		var hw := PH_HALF_W
		var hd := PH_HALF_D
		if house_style == "sky_loft":
			hw = LOFT_HALF_W
			hd = LOFT_HALF_D
		elif house_style == "sky_attic":
			hw = ATTIC_HALF_W
			hd = ATTIC_HALF_D
		return (
			pos.x >= -hw + 0.1
			and pos.x <= hw - 0.1
			and pos.z >= -hd + 0.1
			and pos.z <= hd - 0.1
		)
	var in_main := (
		pos.x > -HALF_W + 0.15
		and pos.x < HALF_W - 0.15
		and pos.z > -HALF_D + 0.15
		and pos.z < HALF_D - 0.15
	)
	if in_main:
		return true
	if bool(expansions.get("sunroom", false)):
		if pos.x >= HALF_W - 0.1 and pos.x <= HALF_W + 2.55 and pos.z >= -1.95 and pos.z <= 1.95:
			return true
	if bool(expansions.get("indoor_spa_pool", false)):
		if pos.x >= 3.55 and pos.x <= 8.45 and pos.z >= -6.55 and pos.z <= -2.15:
			return true
	if bool(expansions.get("modern_garage", false)):
		if pos.x >= -8.35 and pos.x <= -3.65 and pos.z >= -2.95 and pos.z <= 1.55:
			return true
	return false


func is_on_deck(world_pos: Vector3) -> bool:
	if stage < 2 or not bool(expansions.get("lakeside_deck", false)):
		return false
	var pos := to_local(world_pos)
	return pos.x >= -HALF_W - 0.2 and pos.x <= HALF_W + 0.2 and pos.z >= -5.25 and pos.z <= -HALF_D + 0.1


func update_cabin(dt: float, elapsed: float, night_factor: float, is_sheltered: bool, weather: String = "clear", time_of_day: float = -1.0) -> void:
	_tod_local = time_of_day
	_sync_interior_wear_frame()
	var target_angle := -PI * 0.56 if door_open else 0.0
	_current_door_angle = lerpf(_current_door_angle, target_angle, minf(1.0, dt * 7.5))
	_door_pivot.rotation.y = _current_door_angle + door_wiggle_offset
	_current_bolt = lerpf(_current_bolt, 1.0 if door_bolted else 0.0, minf(1.0, dt * 6.0))
	if _door_bolt_bar:
		_door_bolt_bar.position.x = lerpf(0.60, 0.96, _current_bolt)

	var flicker := 1.0 + sin(elapsed * 2.5) * 0.045 + sin(elapsed * 5.8) * 0.022
	var lamp_target := 1.0 if _porch_lamp_auto else 0.0
	_porch_lamp_fade = move_toward(_porch_lamp_fade, lamp_target, dt * 2.5)
	var lamp_glow := _porch_lamp_fade * (0.92 + 0.08 * flicker)
	_porch_light.light_energy = lerpf(0.02, lerpf(0.65, 4.2, night_factor), _porch_lamp_fade) * flicker
	if _porch_glow_mat:
		_porch_glow_mat.emission_energy_multiplier = lerpf(0.12, 2.0, lamp_glow)

	var should_glow := stage >= 1 and (night_factor > 0.28 or is_sheltered)
	# In full daylight the warm pendant steps back behind the window sky fill;
	# once the sun drops or the player steps inside sheltered, it comes back up.
	var daylight_soft := clampf(1.0 - night_factor * 1.18, 0.0, 1.0)
	var day_pendant_scale := lerpf(1.0, 0.34, daylight_soft) if not is_sheltered else lerpf(1.0, 0.72, daylight_soft)
	var target_energy := (
		lerpf(0.42, 4.8 if is_sheltered else 3.6, smoothstep(0.0, 0.75, night_factor)) * flicker * day_pendant_scale
		if should_glow
		else (0.24 if stage >= 1 else 0.0)
	)
	if breaker_controls_lamp:
		should_glow = breaker_on
		target_energy = maxf(2.2, target_energy) if breaker_on else 0.0
	if breaker_controls_lamp and not breaker_on:
		_warm_light.light_energy = 0.0
	else:
		_warm_light.light_energy = lerpf(_warm_light.light_energy, target_energy, minf(1.0, dt * 4.5))
	_lamp_bulb_mat.emission_energy_multiplier = 2.8 * flicker if should_glow else (0.0 if breaker_controls_lamp else 0.3)

	# Daytime interior light: cool soft fill from the lake window replaces the
	# warm pendant as the key light, plus a sun pool and golden-hour shafts.
	var sun_day := clampf(1.0 - night_factor * 1.18, 0.0, 1.0)
	if _day_fill_light:
		_day_fill_light.light_energy = lerpf(_day_fill_light.light_energy, 1.15 * sun_day, minf(1.0, dt * 2.5))
	# Gentle breathing in the lamp/fire bounce so night walls feel alive
	if _warm_light:
		_warm_light.omni_range = 15.5 + 0.35 * sin(elapsed * 1.7) * clampf(1.0 - night_factor * 0.4, 0.5, 1.0)
	if _sun_patch_mat:
		var patch_w := clampf(1.0 - night_factor * 1.35, 0.0, 1.0)
		var patch_weather := 0.22 if weather == "heavy_rain" else (0.40 if weather == "rain" else (0.55 if weather == "snow" else (0.42 if weather == "mist" else 1.0)))
		_sun_patch_mat.set_shader_parameter("u_time", elapsed)
		_sun_patch_mat.set_shader_parameter("u_intensity", patch_w * patch_weather * 0.46)
		if _sun_patch_mesh:
			_sun_patch_mesh.visible = patch_w * patch_weather > 0.03
	if _interior_shaft_mat:
		var twilight := exp(-pow((night_factor - 0.5) * 3.4, 2.0))
		var shaft_w := twilight * (0.25 if weather == "heavy_rain" else (0.5 if weather in ["rain", "snow"] else 1.0))
		_interior_shaft_mat.set_shader_parameter("u_time", elapsed)
		_interior_shaft_mat.set_shader_parameter("u_intensity", shaft_w * 0.30)
		for shaft in _interior_shafts:
			shaft.visible = shaft_w > 0.05
	if _interior_dust:
		var dust_on := stage >= 2 and sun_day > 0.25 and weather != "heavy_rain" and not is_highrise_style_id(house_style)
		_interior_dust.visible = dust_on
		_interior_dust.emitting = dust_on

	# Smoothly blend raindrops on panoramic, skylight & sunroom glass
	if _window_rain_mat:
		var target_rain := 1.0 if weather == "heavy_rain" else (0.76 if weather == "rain" else (0.22 if weather == "mist" else 0.0))
		_rain_glass_amount = lerpf(_rain_glass_amount, target_rain, minf(1.0, dt * 1.8))
		_window_rain_mat.set_shader_parameter("rain_intensity", _rain_glass_amount)
		# Cold-morning mist clings to the lower pane; never shows on warm clear afternoons
		var morning_mist := exp(-pow((0.295 - _tod_local) * 22.0, 2.0)) if _tod_local >= 0.0 else 0.0
		var target_cond := clampf(maxf(morning_mist, 0.30 if weather in ["rain", "heavy_rain", "mist", "snow"] else 0.0), 0.0, 1.0)
		_glass_condensation = lerpf(_glass_condensation, target_cond, minf(1.0, dt * 0.8))
		_window_rain_mat.set_shader_parameter("condensation", _glass_condensation)
		_window_rain_mat.set_shader_parameter("sill_y", FLOOR_Y + 0.46)

	# Global surface wetness: rises fast in rain, dries slowly after it stops
	var target_wet := 1.0 if weather == "heavy_rain" else (0.78 if weather == "rain" else (0.42 if weather == "mist" else 0.0))
	_wetness = lerpf(_wetness, target_wet, minf(1.0, dt * (1.6 if target_wet > _wetness else 0.16)))
	_siding.set_shader_parameter("rain", _wetness)
	_slate.set_shader_parameter("rain", _wetness)

	# Dynamic roof snow: builds while snowing, melts back slowly when it stops
	var target_snow := 1.0 if (_snow_enabled or weather == "snow") else (0.55 if weather == "mist" else 0.0)
	_snow_accum = lerpf(_snow_accum, target_snow, minf(1.0, dt * (0.55 if target_snow > _snow_accum else 0.10)))
	_apply_roof_snow_visual()

	# Realistic flame shader time & eave drip intensity
	if _campfire_flame_mat:
		_campfire_flame_mat.set_shader_parameter("u_time", elapsed)
	for drip: GPUParticles3D in _eave_drips:
		var want_drip := (weather == "rain" or weather == "heavy_rain") and _wetness > 0.25
		if drip.emitting != want_drip:
			drip.emitting = want_drip
		drip.amount_ratio = 1.0 if weather == "heavy_rain" else 0.55

	# Night-time window light shafts only read against the dark
	if _window_shaft_mat:
		var shaft_energy := clampf(night_factor * 1.25, 0.0, 1.0) * (0.35 if weather == "heavy_rain" else (0.55 if weather == "rain" else 1.0))
		_window_shaft_mat.set_shader_parameter("u_time", elapsed)
		_window_shaft_mat.set_shader_parameter("u_intensity", shaft_energy * 0.42)
		for shaft in _window_shafts:
			shaft.visible = shaft_energy > 0.04

	# Warm light bloom sprites follow the lantern brightness
	if _porch_glow_sprite_mat:
		_porch_glow_sprite_mat.albedo_color.a = 0.34 * lamp_glow
	if _warm_glow_sprite_mat:
		_warm_glow_sprite_mat.albedo_color.a = 0.30 * clampf((_warm_light.light_energy - 0.3) / 3.5, 0.0, 1.0)

	# Gentle wind chime sway (stronger in rain/snow or when rung by player)
	if _wind_chime_pivot:
		_wind_chime_impulse = maxf(0.0, _wind_chime_impulse - dt * 0.65)
		var breeze := 1.85 if weather == "heavy_rain" else (1.45 if weather == "rain" else (1.15 if weather == "snow" else 0.72))
		var sway_amp := 0.065 * breeze + _wind_chime_impulse * 0.16
		_wind_chime_pivot.rotation.z = sin(elapsed * 2.4) * sway_amp + sin(elapsed * 5.3) * sway_amp * 0.35
		_wind_chime_pivot.rotation.x = cos(elapsed * 1.9 + 0.8) * sway_amp * 0.65

	# Expansion warm accent lights
	var exp_energy := lerpf(0.6, 2.5, night_factor) * flicker
	for el: OmniLight3D in _expansion_lights:
		el.light_energy = exp_energy

	# High-rise Penthouse / Loft / Attic bright House-Flipper architectural lighting & 4K real skyline sync
	if is_penthouse_style():
		var ph_energy := lerpf(4.2, 3.3, night_factor) * (0.98 + 0.02 * flicker)
		var ph_col := Color.hex(0xfffaf0ff).lerp(Color.hex(0xffe2beff), night_factor)
		for pl: OmniLight3D in _penthouse_lights:
			pl.light_energy = ph_energy
			pl.light_color = ph_col
		var ph_sky_night := clampf(night_factor, 0.0, 1.0)
		var ph_rain := 1.0 if weather == "heavy_rain" else (0.72 if weather == "rain" else (0.28 if weather == "mist" else 0.0))
		for sm: ShaderMaterial in _penthouse_skyline_mats:
			sm.set_shader_parameter("u_night_factor", ph_sky_night)
			sm.set_shader_parameter("u_rain_intensity", ph_rain)
		if _penthouse_pano_mat:
			_penthouse_pano_mat.set_shader_parameter("u_night_factor", ph_sky_night)
			_penthouse_pano_mat.set_shader_parameter("u_rain_intensity", ph_rain)

	# Camp workbench lantern glow in Free Build Camp-Only mode
	if _camp_lantern_light and stage < 0:
		_camp_lantern_light.light_energy = lerpf(1.2, 3.0, night_factor) * flicker

	# Cozy yard campfire flicker (becomes a warm visual focal point at night)
	if _campfire_light and campfire_lit:
		if _campfire_boost > 0.0:
			_campfire_boost = maxf(0.0, _campfire_boost - dt)
		var boost_ratio := clampf(_campfire_boost / 20.0, 0.0, 1.0)
		var fire_flicker := 1.0 + sin(elapsed * 7.5) * 0.14 + sin(elapsed * 13.7) * 0.08 + sin(elapsed * 21.3) * 0.04
		var target_fire := lerpf(1.6, 5.2, night_factor) * fire_flicker * (1.0 + boost_ratio * 0.38)
		_campfire_light.light_energy = lerpf(_campfire_light.light_energy, target_fire, minf(1.0, dt * 9.0))
		if _campfire_flame:
			_campfire_flame.scale = Vector3(
				0.96 + sin(elapsed * 9.2) * 0.08,
				(0.90 + sin(elapsed * 11.4) * 0.16) * (1.0 + boost_ratio * 0.24),
				0.96 + cos(elapsed * 8.6) * 0.08
			)
			if _campfire_flame_mat:
				_campfire_flame_mat.set_shader_parameter("u_intensity", 0.85 + boost_ratio * 0.35)
		if _campfire_glow_mat:
			_campfire_glow_mat.albedo_color.a = (0.16 + 0.06 * fire_flicker) * (1.0 + boost_ratio * 0.25)
		if _campfire_sparks:
			var want_boosted := _campfire_boost > 0.0
			if want_boosted != _campfire_sparks_boosted:
				_campfire_sparks_boosted = want_boosted
				_campfire_sparks.amount = 56 if want_boosted else 34

	# Deferred interior reflection probe refresh after surface/furniture changes
	if _probe_settle_frames > 0:
		_probe_settle_frames -= 1
		if _probe_settle_frames == 0 and _interior_probe:
			_interior_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	elif _probe_refresh_frames > 0:
		_probe_refresh_frames -= 1
		if _probe_refresh_frames == 0:
			_refresh_interior_probe()
	# While the player is inside, keep reflections in step with lamp/sun changes:
	# re-capture on a warm-light transition or at a slow cadence (UPDATE_ONCE is
	# a 6-face re-render, so never do it every frame).
	elif stage >= 1 and not is_highrise_style_id(house_style):
		_probe_refresh_timer -= dt
		var warm_now := _warm_light != null and _warm_light.light_energy > 0.8
		if warm_now != _probe_was_warm:
			request_probe_refresh()
		elif _probe_refresh_timer <= 0.0 and is_sheltered:
			request_probe_refresh()


func _build_stage0_skeleton() -> void:
	var foundation_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0xdad6ceff), 0.90, 0.0, Vector3(0.55, 0.55, 0.55), "stone_wall_normal", 0.95, true
	)
	_floor_mat = ProceduralTextures.make_material(
		"wood_floor", Color.hex(0xe6d3bcff), 0.78, 0.0, Vector3(0.45, 0.45, 0.45), "wood_floor_normal", 0.85, true
	)
	_beam_mat = ProceduralTextures.make_material(
		"wood_planks", Color.hex(0x8c6340ff), 0.88, 0.0, Vector3.ONE * 0.48, "wood_planks_normal", 0.85, true
	)
	var floor_mat := _floor_mat
	var beam_mat := _beam_mat

	# Stone masonry foundation
	_stage0_group.add_child(_part("Masonry", foundation_mat, Vector3(0, FLOOR_Y * 0.5 - 0.05, 0)))

	# Warm textured wooden floor planks + walkable & placement-floor collider
	var floor_size := Vector3(HALF_W * 2.0, 0.12, HALF_D * 2.0)
	var floor_pos := Vector3(0.0, FLOOR_Y - 0.06, 0.0)
	var floor_visual := _joinery(floor_size, floor_mat, floor_pos)
	_mark_decal_surface(floor_visual)
	_stage0_group.add_child(floor_visual)
	_stage0_group.add_child(_make_collider(floor_size, floor_pos, LAYER_WORLD | LAYER_FLOOR))

	# Front wooden entry steps (2 visual tiers + smooth invisible ramp collider so walking inside never snags)
	var step_low_size := Vector3(1.9, 0.16, 0.72)
	var step_low_pos := Vector3(0.0, 0.08, HALF_D + 0.56)
	_stage0_group.add_child(_joinery(step_low_size, floor_mat, step_low_pos))

	var step_high_size := Vector3(1.8, 0.28, 0.42)
	var step_high_pos := Vector3(0.0, 0.14, HALF_D + 0.22)
	_stage0_group.add_child(_joinery(step_high_size, floor_mat, step_high_pos))

	# Smooth walkable ramp from outdoor ground (z = HALF_D + 1.05, y = -0.04) up to cabin floor (z = HALF_D - 0.12, y = FLOOR_Y)
	_stage0_group.add_child(_make_ramp_collider(1.85, 1.25, -0.04, FLOOR_Y, Vector3(0.0, 0.0, HALF_D + 0.46), 0.0))

	# Corner & mid timber pillars
	var pillars := [
		Vector2(-HALF_W, -HALF_D),
		Vector2(HALF_W, -HALF_D),
		Vector2(-HALF_W, HALF_D),
		Vector2(HALF_W, HALF_D),
		Vector2(-HALF_W, 0.0),
		Vector2(HALF_W, 0.0),
	]
	for p in pillars:
		_stage0_group.add_child(_joinery(Vector3(0.22, WALL_H, 0.22), beam_mat, Vector3(p.x, FLOOR_Y + WALL_H * 0.5, p.y)))

	# Top perimeter wall plates
	_stage0_group.add_child(_joinery(Vector3(HALF_W * 2.0 + 0.22, 0.2, 0.22), beam_mat, Vector3(0.0, FLOOR_Y + WALL_H, HALF_D)))
	_stage0_group.add_child(_joinery(Vector3(HALF_W * 2.0 + 0.22, 0.2, 0.22), beam_mat, Vector3(0.0, FLOOR_Y + WALL_H, -HALF_D)))
	_stage0_group.add_child(_joinery(Vector3(0.22, 0.2, HALF_D * 2.0 + 0.22), beam_mat, Vector3(-HALF_W, FLOOR_Y + WALL_H, 0.0)))
	_stage0_group.add_child(_joinery(Vector3(0.22, 0.2, HALF_D * 2.0 + 0.22), beam_mat, Vector3(HALF_W, FLOOR_Y + WALL_H, 0.0)))

	# Door frame posts & lintel
	_stage0_group.add_child(_joinery(Vector3(0.16, 2.25, 0.22), beam_mat, Vector3(-0.68, FLOOR_Y + 1.125, HALF_D)))
	_stage0_group.add_child(_joinery(Vector3(0.16, 2.25, 0.22), beam_mat, Vector3(0.68, FLOOR_Y + 1.125, HALF_D)))
	_stage0_group.add_child(_joinery(Vector3(1.52, 0.215, 0.22), beam_mat, Vector3(0.0, FLOOR_Y + 2.28, HALF_D)))

	# Panoramic north window frame
	_stage0_group.add_child(_joinery(Vector3(5.2, 0.14, 0.26), beam_mat, Vector3(0.0, FLOOR_Y + 0.45, -HALF_D)))
	_stage0_group.add_child(_joinery(Vector3(5.2, 0.14, 0.26), beam_mat, Vector3(0.0, FLOOR_Y + 2.65, -HALF_D)))
	_stage0_group.add_child(_joinery(Vector3(0.16, 2.25, 0.26), beam_mat, Vector3(-2.52, FLOOR_Y + 1.55, -HALF_D)))
	_stage0_group.add_child(_joinery(Vector3(0.16, 2.25, 0.26), beam_mat, Vector3(2.52, FLOOR_Y + 1.55, -HALF_D)))

	# Perimeter wall colliders (leaving door opening clear)
	var wall_center_y := FLOOR_Y + WALL_H * 0.5
	_stage0_group.add_child(_make_collider(Vector3(HALF_W * 2.0 + 0.2, WALL_H, 0.24), Vector3(0.0, wall_center_y, -HALF_D), LAYER_WORLD))
	_stage0_group.add_child(_make_collider(Vector3(0.24, WALL_H, HALF_D * 2.0 + 0.2), Vector3(-HALF_W, wall_center_y, 0.0), LAYER_WORLD | LAYER_WALL))
	_stage0_group.add_child(_make_collider(Vector3(0.24, WALL_H, HALF_D * 2.0 + 0.2), Vector3(HALF_W, wall_center_y, 0.0), LAYER_WORLD | LAYER_WALL))
	var south_seg_w := HALF_W - 0.68
	_stage0_group.add_child(_make_collider(Vector3(south_seg_w, WALL_H, 0.24), Vector3(-(HALF_W + 0.68) * 0.5, wall_center_y, HALF_D), LAYER_WORLD | LAYER_WALL))
	_stage0_group.add_child(_make_collider(Vector3(south_seg_w, WALL_H, 0.24), Vector3((HALF_W + 0.68) * 0.5, wall_center_y, HALF_D), LAYER_WORLD | LAYER_WALL))


func _build_door() -> void:
	_door_pivot = Node3D.new()
	_door_pivot.name = "DoorPivot"
	_door_pivot.position = Vector3(-0.6, FLOOR_Y, HALF_D)

	var door_mat := ProceduralTextures.make_material(
		"wood_planks", Color.hex(0xd9be9eff), 0.80, 0.0, Vector3.ONE * 0.46, "wood_planks_normal", 0.55
	)
	var trim_mat := ProceduralTextures.make_material("wood_planks", Color.html("#986843"), 0.84, 0.0, Vector3.ONE * 0.45, "wood_planks_normal", 0.7, true)
	trim_mat.roughness = 0.84

	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color.hex(0xdcb368ff)
	handle_mat.roughness = 0.3
	handle_mat.metallic = 0.8

	_door_pivot.add_child(_part("Door", door_mat, Vector3(0.59, 1.09, 0.0)))
	_door_pivot.add_child(_part("Hardware", handle_mat, Vector3(0.59, 1.09, 0.0)))
	_door_pivot.add_child(_joinery(Vector3(1.08, 0.14, 0.11), trim_mat, Vector3(0.59, 1.75, 0.0)))
	_door_pivot.add_child(_joinery(Vector3(1.08, 0.14, 0.11), trim_mat, Vector3(0.59, 0.45, 0.0)))

	var knob := SphereMesh.new()
	knob.radius = 0.052
	knob.height = 0.104
	var handle_in := MeshInstance3D.new()
	handle_in.mesh = knob
	handle_in.material_override = handle_mat
	handle_in.position = Vector3(1.02, 1.04, -0.075)
	_door_pivot.add_child(handle_in)

	var handle_out := MeshInstance3D.new()
	handle_out.mesh = knob
	handle_out.material_override = handle_mat
	handle_out.position = Vector3(1.02, 1.04, 0.075)
	_door_pivot.add_child(handle_out)

	# Interior bolt bar: slides across the door/frame gap when bolted. The
	# room side of the south door faces -Z, so the bar sits just inside it.
	var bolt_mat := StandardMaterial3D.new()
	bolt_mat.albedo_color = Color.hex(0x62666eff)
	bolt_mat.metallic = 0.85
	bolt_mat.roughness = 0.42
	for guide_x: float in [0.72, 0.88]:
		var guide := _make_box(Vector3(0.07, 0.14, 0.035), bolt_mat, Vector3(guide_x, 1.18, -0.095))
		guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_door_pivot.add_child(guide)
	_door_bolt_bar = Node3D.new()
	_door_bolt_bar.name = "DoorBolt"
	_door_bolt_bar.position = Vector3(0.60, 1.18, -0.105)
	var bolt_bar := _make_box(Vector3(0.62, 0.078, 0.038), bolt_mat, Vector3.ZERO)
	bolt_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_door_bolt_bar.add_child(bolt_bar)
	var bolt_knob := MeshInstance3D.new()
	var bolt_knob_mesh := SphereMesh.new()
	bolt_knob_mesh.radius = 0.038
	bolt_knob_mesh.height = 0.076
	bolt_knob.mesh = bolt_knob_mesh
	bolt_knob.material_override = handle_mat
	bolt_knob.position = Vector3(0.24, 0.0, -0.05)
	_door_bolt_bar.add_child(bolt_knob)
	_door_pivot.add_child(_door_bolt_bar)
	# Receiver plate on the frame where the engaged bar lands.
	var receiver := _make_box(Vector3(0.12, 0.20, 0.06), bolt_mat, Vector3(0.68, FLOOR_Y + 1.18, HALF_D - 0.10))
	receiver.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage0_group.add_child(receiver)

	# Physical door collider (toggles with door_open state)
	var door_body := StaticBody3D.new()
	door_body.name = "DoorCollision"
	door_body.collision_layer = LAYER_WORLD
	_door_collider = CollisionShape3D.new()
	var d_shape := BoxShape3D.new()
	d_shape.size = Vector3(1.22, 2.2, 0.18)
	_door_collider.shape = d_shape
	_door_collider.position = Vector3(0.6, 1.1, 0.0)
	door_body.add_child(_door_collider)
	_door_pivot.add_child(door_body)

	_stage0_group.add_child(_door_pivot)


func _build_workbench() -> void:
	var bench := Node3D.new()
	bench.name = "Workbench"
	bench.position = Vector3(2.25, FLOOR_Y, 1.55)
	_workbench_node = bench

	var wood_mat := ProceduralTextures.make_material(
		"wood_floor", Color.hex(0xe3cba9ff), 0.82, 0.0, Vector3(1.5, 1.5, 1.5)
	)
	var dark_wood := ProceduralTextures.make_material(
		"bark", Color.hex(0x7c5838ff), 0.88, 0.0, Vector3(1.0, 1.5, 1.0)
	)
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color.hex(0x899199ff)
	metal_mat.roughness = 0.42
	metal_mat.metallic = 0.72

	bench.add_child(_make_box(Vector3(1.3, 0.09, 0.72), wood_mat, Vector3(0.0, 0.84, 0.0)))
	bench.add_child(_make_box(Vector3(1.16, 0.05, 0.58), dark_wood, Vector3(0.0, 0.28, 0.0)))

	for offset in [Vector2(-0.56, -0.28), Vector2(0.56, -0.28), Vector2(-0.56, 0.28), Vector2(0.56, 0.28)]:
		bench.add_child(_make_box(Vector3(0.08, 0.82, 0.08), dark_wood, Vector3(offset.x, 0.41, offset.y)))

	# Decorative hammer
	var handle_mesh := CylinderMesh.new()
	handle_mesh.top_radius = 0.018
	handle_mesh.bottom_radius = 0.02
	handle_mesh.height = 0.28
	var hammer_handle := MeshInstance3D.new()
	hammer_handle.mesh = handle_mesh
	hammer_handle.material_override = wood_mat
	hammer_handle.position = Vector3(-0.28, 0.91, 0.08)
	hammer_handle.rotation = Vector3(0.0, 0.4, PI * 0.45)
	bench.add_child(hammer_handle)

	var hammer_head := _make_box(Vector3(0.11, 0.05, 0.05), metal_mat, Vector3(-0.14, 0.92, 0.02))
	hammer_head.rotation.y = 0.4
	bench.add_child(hammer_head)

	# Cozy brass camp lantern sitting on the workbench (visible in Free Build camp-only stage -1)
	_camp_lantern_group = Node3D.new()
	_camp_lantern_group.name = "CampLantern"
	_camp_lantern_group.position = Vector3(0.38, 0.89, -0.10)
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color.hex(0xc49a52ff)
	brass_mat.roughness = 0.34
	brass_mat.metallic = 0.82
	var glow_core := StandardMaterial3D.new()
	glow_core.albedo_color = Color.hex(0xfff0c4ff)
	glow_core.emission_enabled = true
	glow_core.emission = Color.hex(0xffb44cff)
	glow_core.emission_energy_multiplier = 2.4
	_camp_lantern_group.add_child(_make_box(Vector3(0.18, 0.06, 0.18), brass_mat, Vector3(0.0, 0.03, 0.0)))
	_camp_lantern_group.add_child(_make_box(Vector3(0.13, 0.19, 0.13), glow_core, Vector3(0.0, 0.15, 0.0)))
	_camp_lantern_group.add_child(_make_box(Vector3(0.20, 0.05, 0.20), brass_mat, Vector3(0.0, 0.26, 0.0)))
	_camp_lantern_light = OmniLight3D.new()
	_camp_lantern_light.light_color = Color.hex(0xffbe68ff)
	_camp_lantern_light.light_energy = 2.0
	_camp_lantern_light.omni_range = 10.5
	_camp_lantern_light.omni_attenuation = 1.4
	_camp_lantern_light.position = Vector3(0.0, 0.24, 0.0)
	_camp_lantern_group.add_child(_camp_lantern_light)
	_camp_lantern_group.visible = false
	bench.add_child(_camp_lantern_group)

	# Workbench collider (also supports surface placement)
	bench.add_child(_make_collider(Vector3(1.32, 0.88, 0.74), Vector3(0.0, 0.44, 0.0), LAYER_WORLD | LAYER_SURFACE))
	add_child(bench)


func _build_home_computer() -> void:
	var desk := Node3D.new()
	desk.name = "HomeComputer"
	desk.position = Vector3(-2.45, FLOOR_Y, -2.02)
	_computer_node = desk

	var oak_mat := ProceduralTextures.make_material(
		"wood_floor", Color(0.74, 0.57, 0.39), 0.62, 0.0, Vector3(1.6, 1.6, 1.6)
	)
	var black_mat := StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.09, 0.09, 0.10)
	black_mat.roughness = 0.55
	black_mat.metallic = 0.35
	var drawer_mat := StandardMaterial3D.new()
	drawer_mat.albedo_color = Color(0.23, 0.23, 0.25)
	drawer_mat.roughness = 0.6
	drawer_mat.metallic = 0.2
	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = Color(0.62, 0.72, 0.80)
	screen_mat.emission_enabled = true
	screen_mat.emission = Color(0.55, 0.66, 0.76)
	screen_mat.emission_energy_multiplier = 0.55
	screen_mat.roughness = 0.35

	# Desktop by the lake window: oak top, black legs, drawer unit on the right.
	desk.add_child(_make_box(Vector3(1.45, 0.06, 0.62), oak_mat, Vector3(0.0, 0.76, 0.0)))
	for offset in [Vector2(-0.66, -0.24), Vector2(-0.66, 0.24)]:
		desk.add_child(_make_box(Vector3(0.05, 0.74, 0.05), black_mat, Vector3(offset.x, 0.38, offset.y)))
	desk.add_child(_make_box(Vector3(0.44, 0.66, 0.56), drawer_mat, Vector3(0.48, 0.41, 0.0)))
	for drawer_idx in range(2):
		desk.add_child(_make_box(Vector3(0.38, 0.02, 0.02), black_mat, Vector3(0.48, 0.58 - float(drawer_idx) * 0.28, 0.29)))

	# Monitor on a stand, screen tilted slightly back toward the chair.
	var monitor := Node3D.new()
	monitor.position = Vector3(0.18, 0.79, -0.18)
	desk.add_child(monitor)
	monitor.add_child(_make_box(Vector3(0.24, 0.02, 0.17), black_mat, Vector3(0.0, 0.01, 0.02)))
	monitor.add_child(_make_box(Vector3(0.09, 0.15, 0.04), black_mat, Vector3(0.0, 0.09, -0.02)))
	var screen_group := Node3D.new()
	screen_group.position = Vector3(0.0, 0.31, -0.03)
	screen_group.rotation.x = -0.10
	monitor.add_child(screen_group)
	screen_group.add_child(_make_box(Vector3(0.66, 0.40, 0.03), black_mat, Vector3.ZERO))
	screen_group.add_child(_make_box(Vector3(0.62, 0.36, 0.006), screen_mat, Vector3(0.0, 0.0, 0.018)))

	# Keyboard, mouse, mug and a small desk lamp.
	desk.add_child(_make_box(Vector3(0.46, 0.025, 0.17), black_mat, Vector3(-0.02, 0.805, 0.15)))
	desk.add_child(_make_box(Vector3(0.065, 0.032, 0.11), black_mat, Vector3(0.40, 0.81, 0.16)))
	var mug_mesh := CylinderMesh.new()
	mug_mesh.top_radius = 0.035
	mug_mesh.bottom_radius = 0.032
	mug_mesh.height = 0.09
	var mug := MeshInstance3D.new()
	mug.mesh = mug_mesh
	var mug_mat := StandardMaterial3D.new()
	mug_mat.albedo_color = Color(0.82, 0.76, 0.68)
	mug_mat.roughness = 0.5
	mug.material_override = mug_mat
	mug.position = Vector3(-0.52, 0.835, -0.08)
	desk.add_child(mug)
	var lamp_arm := _make_box(Vector3(0.035, 0.34, 0.035), black_mat, Vector3(-0.62, 0.95, -0.16))
	lamp_arm.rotation.x = 0.35
	desk.add_child(lamp_arm)
	var shade_mesh := CylinderMesh.new()
	shade_mesh.top_radius = 0.035
	shade_mesh.bottom_radius = 0.085
	shade_mesh.height = 0.11
	var shade := MeshInstance3D.new()
	shade.mesh = shade_mesh
	shade.material_override = black_mat
	shade.position = Vector3(-0.62, 1.10, -0.10)
	shade.rotation.x = 0.5
	desk.add_child(shade)

	# Office chair facing the desk: seat, backrest, armrests and a five-star base disc.
	var chair := Node3D.new()
	chair.position = Vector3(0.0, 0.0, 0.64)
	desk.add_child(chair)
	chair.add_child(_make_box(Vector3(0.48, 0.06, 0.46), black_mat, Vector3(0.0, 0.47, 0.0)))
	var chair_back := _make_box(Vector3(0.46, 0.56, 0.06), black_mat, Vector3(0.0, 0.84, 0.25))
	chair_back.rotation.x = 0.12
	chair.add_child(chair_back)
	for side in [-1.0, 1.0]:
		chair.add_child(_make_box(Vector3(0.06, 0.04, 0.32), black_mat, Vector3(side * 0.28, 0.69, 0.02)))
		chair.add_child(_make_box(Vector3(0.04, 0.18, 0.04), black_mat, Vector3(side * 0.28, 0.58, 0.10)))
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.03
	post_mesh.bottom_radius = 0.03
	post_mesh.height = 0.42
	var post := MeshInstance3D.new()
	post.mesh = post_mesh
	post.material_override = black_mat
	post.position = Vector3(0.0, 0.24, 0.02)
	chair.add_child(post)
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.30
	base_mesh.bottom_radius = 0.32
	base_mesh.height = 0.03
	var base := MeshInstance3D.new()
	base.mesh = base_mesh
	base.material_override = black_mat
	base.position = Vector3(0.0, 0.02, 0.02)
	chair.add_child(base)

	desk.add_child(_make_collider(Vector3(1.48, 0.92, 0.68), Vector3(0.0, 0.46, 0.0), LAYER_WORLD | LAYER_SURFACE))
	add_child(desk)


func is_computer_available() -> bool:
	return _computer_node != null and _computer_node.visible and stage >= 1


func get_computer_world_pos() -> Vector3:
	return to_global(Vector3(-2.27, FLOOR_Y + 1.10, -2.22))


func get_computer_seat_world_pos() -> Vector3:
	return to_global(Vector3(-2.45, FLOOR_Y + 0.50, -1.38))


func _build_porch_lantern() -> void:
	var porch := Node3D.new()
	porch.position = Vector3(1.05, FLOOR_Y + 2.02, HALF_D + 0.22)

	var bracket_mat := StandardMaterial3D.new()
	bracket_mat.albedo_color = Color.hex(0x3b332dff)
	bracket_mat.roughness = 0.7
	bracket_mat.metallic = 0.5
	porch.add_child(_make_box(Vector3(0.06, 0.06, 0.24), bracket_mat, Vector3(0.0, 0.12, -0.08)))

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color.hex(0xfff0c8ff)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color.hex(0xffb34dff)
	glow_mat.emission_energy_multiplier = 0.12
	glow_mat.roughness = 0.25
	_porch_glow_mat = glow_mat
	porch.add_child(_make_box(Vector3(0.16, 0.22, 0.16), glow_mat, Vector3.ZERO))

	_porch_light = OmniLight3D.new()
	_porch_light.light_color = Color.hex(0xffb458ff)
	_porch_light.light_energy = 2.2
	_porch_light.omni_range = 12.5
	_porch_light.omni_attenuation = 1.6
	_porch_light.position = Vector3(0.0, -0.05, 0.12)
	porch.add_child(_porch_light)

	_stage0_group.add_child(porch)


func _build_interior_pendant() -> void:
	var lamp := Node3D.new()
	lamp.position = Vector3(0.0, FLOOR_Y + WALL_H - 0.45, -0.1)

	var cord_mesh := CylinderMesh.new()
	cord_mesh.top_radius = 0.015
	cord_mesh.bottom_radius = 0.015
	cord_mesh.height = 0.55
	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color.hex(0x2c2621ff)
	var cord := MeshInstance3D.new()
	cord.mesh = cord_mesh
	cord.material_override = cord_mat
	cord.position.y = 0.25
	lamp.add_child(cord)

	var shade_mesh := CylinderMesh.new()
	shade_mesh.top_radius = 0.06
	shade_mesh.bottom_radius = 0.30
	shade_mesh.height = 0.22
	var shade_mat := StandardMaterial3D.new()
	shade_mat.albedo_color = Color.hex(0x5c4636ff)
	shade_mat.roughness = 0.7
	shade_mat.metallic = 0.2
	shade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shade := MeshInstance3D.new()
	shade.mesh = shade_mesh
	shade.material_override = shade_mat
	lamp.add_child(shade)

	_lamp_bulb_mat = StandardMaterial3D.new()
	_lamp_bulb_mat.albedo_color = Color.hex(0xffe8b8ff)
	_lamp_bulb_mat.emission_enabled = true
	_lamp_bulb_mat.emission = Color.hex(0xffb454ff)
	_lamp_bulb_mat.emission_energy_multiplier = 0.3
	_lamp_bulb_mat.roughness = 0.3

	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.08
	bulb_mesh.height = 0.16
	var bulb := MeshInstance3D.new()
	bulb.mesh = bulb_mesh
	bulb.material_override = _lamp_bulb_mat
	bulb.position.y = -0.05
	lamp.add_child(bulb)

	_warm_light = OmniLight3D.new()
	_warm_light.light_color = Color.hex(0xffb65eff)
	_warm_light.light_energy = 0.0
	_warm_light.omni_range = 15.5
	_warm_light.omni_attenuation = 1.45
	_warm_light.shadow_enabled = true
	_warm_light.shadow_bias = 0.04
	_warm_light.shadow_blur = 2.4
	_warm_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	_warm_light.position = Vector3(0.0, -0.16, 0.0)
	lamp.add_child(_warm_light)

	_stage1_group.add_child(lamp)


func _build_stage1_walls_and_roof() -> void:
	_wall_mat = ProceduralTextures.make_material(
		"wood_planks", Color.hex(0xe8d5beff), 0.80, 0.0, Vector3(0.42, 0.42, 0.42), "wood_planks_normal", 0.90, true
	)
	_roof_mat = ProceduralTextures.make_material(
		"roof_shingles", Color.hex(0xd6cfc8ff), 0.84, 0.0, Vector3(0.48, 0.48, 0.48), "roof_shingles_normal", 0.95, true
	)
	var wall_mat := _wall_mat
	var ceiling_mat := ProceduralTextures.make_material(
		"wood_floor", Color.hex(0xd9c0a3ff), 0.85, 0.0, Vector3(0.45, 0.45, 0.45), "wood_floor_normal", 0.70, true
	)
	var stone_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0xd6d2caff), 0.90, 0.0, Vector3(0.55, 0.55, 0.55), "stone_wall_normal", 0.95, true
	)

	var wall_center_y := FLOOR_Y + WALL_H * 0.5

	# West & East walls (stored so Nordic Glass style can swap them for panoramic glass)
	_west_wall_mesh = _joinery(Vector3(0.16, WALL_H, HALF_D * 2.0), wall_mat, Vector3(-HALF_W, wall_center_y, 0.0))
	_mark_decal_surface(_west_wall_mesh)
	_stage1_group.add_child(_west_wall_mesh)
	_east_wall_mesh = _joinery(Vector3(0.16, WALL_H, HALF_D * 2.0), wall_mat, Vector3(HALF_W, wall_center_y, 0.0))
	_mark_decal_surface(_east_wall_mesh)
	_stage1_group.add_child(_east_wall_mesh)

	# South wall segments around door
	var south_w := HALF_W - 0.68
	var south_west := _joinery(Vector3(south_w, WALL_H, 0.16), wall_mat, Vector3(-(HALF_W + 0.68) * 0.5, wall_center_y, HALF_D))
	var south_east := _joinery(Vector3(south_w, WALL_H, 0.16), wall_mat, Vector3((HALF_W + 0.68) * 0.5, wall_center_y, HALF_D))
	_mark_decal_surface(south_west)
	_mark_decal_surface(south_east)
	_stage1_group.add_child(south_west)
	_stage1_group.add_child(south_east)
	_stage1_group.add_child(_joinery(Vector3(1.36, 0.62, 0.16), wall_mat, Vector3(0.0, FLOOR_Y + 2.59, HALF_D)))

	# North wall framing around panoramic window
	_stage1_group.add_child(_joinery(Vector3(5.0, 0.46, 0.16), wall_mat, Vector3(0.0, FLOOR_Y + 0.23, -HALF_D)))
	_stage1_group.add_child(_joinery(Vector3(5.0, 0.28, 0.16), wall_mat, Vector3(0.0, FLOOR_Y + WALL_H - 0.14, -HALF_D)))
	_stage1_group.add_child(_joinery(Vector3(0.7, WALL_H, 0.16), wall_mat, Vector3(-HALF_W + 0.35, wall_center_y, -HALF_D)))
	_stage1_group.add_child(_joinery(Vector3(0.7, WALL_H, 0.16), wall_mat, Vector3(HALF_W - 0.35, wall_center_y, -HALF_D)))

	# Inner ceiling + ceiling placement collider
	var ceil_size := Vector3(HALF_W * 2.0, 0.1, HALF_D * 2.0)
	var ceil_pos := Vector3(0.0, FLOOR_Y + WALL_H - 0.04, 0.0)
	_stage1_group.add_child(_joinery(ceil_size, ceiling_mat, ceil_pos))
	_stage1_group.add_child(_make_collider(ceil_size, ceil_pos, LAYER_CEILING))

	_build_roof(stone_mat)

	var smoke_curve := Curve.new()
	smoke_curve.add_point(Vector2(0.0, 0.38))
	smoke_curve.add_point(Vector2(0.35, 0.95))
	smoke_curve.add_point(Vector2(1.0, 2.35))
	var smoke_scale_tex := CurveTexture.new()
	smoke_scale_tex.curve = smoke_curve

	var smoke_grad := Gradient.new()
	smoke_grad.offsets = PackedFloat32Array([0.0, 0.14, 0.58, 1.0])
	smoke_grad.colors = PackedColorArray([
		Color(0.86, 0.85, 0.83, 0.0),
		Color(0.88, 0.88, 0.90, 0.34),
		Color(0.90, 0.92, 0.95, 0.16),
		Color(0.92, 0.94, 0.98, 0.0),
	])
	var smoke_color_tex := GradientTexture1D.new()
	smoke_color_tex.gradient = smoke_grad

	var smoke_proc := ParticleProcessMaterial.new()
	smoke_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	smoke_proc.emission_sphere_radius = 0.14
	smoke_proc.direction = Vector3(0.24, 1.0, 0.12).normalized()
	smoke_proc.spread = 11.0
	smoke_proc.initial_velocity_min = 0.55
	smoke_proc.initial_velocity_max = 0.98
	smoke_proc.gravity = Vector3(0.20, 0.06, 0.09)
	smoke_proc.damping_min = 0.08
	smoke_proc.damping_max = 0.18
	smoke_proc.angle_min = -180.0
	smoke_proc.angle_max = 180.0
	smoke_proc.angular_velocity_min = -16.0
	smoke_proc.angular_velocity_max = 16.0
	smoke_proc.scale_min = 0.85
	smoke_proc.scale_max = 1.25
	smoke_proc.scale_curve = smoke_scale_tex
	smoke_proc.color_ramp = smoke_color_tex
	smoke_proc.turbulence_enabled = true
	smoke_proc.turbulence_noise_strength = 0.42
	smoke_proc.turbulence_noise_scale = 2.6

	var smoke_mesh := QuadMesh.new()
	smoke_mesh.size = Vector2(0.85, 0.85)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.billboard_keep_scale = true
	smoke_mat.albedo_texture = ProceduralTextures.create_smoke_wisp_texture(128)
	smoke_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	smoke_mesh.material = smoke_mat

	_chimney_smoke = GPUParticles3D.new()
	_chimney_smoke.name = "ChimneySmoke"
	_chimney_smoke.position = Vector3(-1.55, FLOOR_Y + WALL_H + 2.18, -0.75)
	_chimney_smoke.amount = 42
	_chimney_smoke.lifetime = 5.6
	_chimney_smoke.preprocess = 2.5
	_chimney_smoke.process_material = smoke_proc
	_chimney_smoke.draw_pass_1 = smoke_mesh
	_chimney_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chimney_smoke.emitting = false
	_stage1_group.add_child(_chimney_smoke)


func _build_stage2_lakeside_window() -> void:
	var frame_mat := _beam_mat

	var win_w := 4.92
	var win_h := 2.16
	var win_y := FLOOR_Y + 1.55
	var win_z := -HALF_D

	var glass := _joinery(Vector3(win_w, win_h, 0.03), _window_rain_mat, Vector3(0.0, win_y, win_z))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage2_group.add_child(glass)

	for mx in [-1.22, 0.0, 1.22]:
		_stage2_group.add_child(_joinery(Vector3(0.08, win_h, 0.14), frame_mat, Vector3(mx, win_y, win_z)))

	_stage2_group.add_child(_joinery(Vector3(win_w, 0.07, 0.14), frame_mat, Vector3(0.0, win_y + 0.45, win_z)))


func _build_wind_chime() -> void:
	var anchor := Node3D.new()
	anchor.name = "PorchWindChime"
	anchor.position = WIND_CHIME_POS

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color.hex(0x825b38ff)
	wood_mat.roughness = 0.82

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color.hex(0xe2be74ff)
	brass_mat.roughness = 0.28
	brass_mat.metallic = 0.88

	# Bracket bar under porch eaves
	anchor.add_child(_make_box(Vector3(0.05, 0.05, 0.42), wood_mat, Vector3(0.0, 0.12, -0.18)))

	_wind_chime_pivot = Node3D.new()
	_wind_chime_pivot.name = "WindChimePivot"
	anchor.add_child(_wind_chime_pivot)

	# Top wooden disc
	var disc := CylinderMesh.new()
	disc.top_radius = 0.11
	disc.bottom_radius = 0.11
	disc.height = 0.025
	var crown := MeshInstance3D.new()
	crown.mesh = disc
	crown.material_override = wood_mat
	crown.position = Vector3(0.0, -0.05, 0.0)
	_wind_chime_pivot.add_child(crown)

	# 5 staggered brass tubes
	var lengths: Array[float] = [0.24, 0.29, 0.34, 0.31, 0.26]
	for i in range(lengths.size()):
		var a := float(i) / float(lengths.size()) * TAU
		var tube_h: float = lengths[i]
		var tm := CylinderMesh.new()
		tm.top_radius = 0.011
		tm.bottom_radius = 0.011
		tm.height = tube_h
		var tube := MeshInstance3D.new()
		tube.mesh = tm
		tube.material_override = brass_mat
		tube.position = Vector3(cos(a) * 0.075, -0.10 - tube_h * 0.5, sin(a) * 0.075)
		_wind_chime_pivot.add_child(tube)

	# Center wooden wind-catcher sail
	var sail := _make_box(Vector3(0.08, 0.13, 0.012), wood_mat, Vector3(0.0, -0.52, 0.0))
	_wind_chime_pivot.add_child(sail)

	_stage0_group.add_child(anchor)


func _build_style_variants() -> void:
	# 1. Nordic Glass House side panoramic walls (dark steel mullions + wide glass panes)
	_nordic_glass_group = Node3D.new()
	_nordic_glass_group.name = "StyleNordicGlass"
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color.hex(0x2f363eff)
	steel_mat.roughness = 0.42
	steel_mat.metallic = 0.68

	for sx: float in [-HALF_W, HALF_W]:
		# Lower kick wall & upper header
		_nordic_glass_group.add_child(_joinery(Vector3(0.14, 0.42, HALF_D * 2.0), steel_mat, Vector3(sx, FLOOR_Y + 0.21, 0.0)))
		_nordic_glass_group.add_child(_joinery(Vector3(0.14, 0.22, HALF_D * 2.0), steel_mat, Vector3(sx, FLOOR_Y + WALL_H - 0.11, 0.0)))
		# Sleek vertical steel mullions
		for mz: float in [-1.6, 0.0, 1.6]:
			_nordic_glass_group.add_child(_joinery(Vector3(0.10, WALL_H - 0.5, 0.09), steel_mat, Vector3(sx, FLOOR_Y + 1.55, mz)))
		# Wide panoramic side glass
		var side_glass := _joinery(Vector3(0.03, 2.26, HALF_D * 2.0 - 0.2), _window_rain_mat, Vector3(sx, FLOOR_Y + 1.55, 0.0))
		side_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nordic_glass_group.add_child(side_glass)

	var front := Vector3(0, 0, HALF_D)
	_porch = _part("Porch", _beam_mat, front)
	_stage1_group.add_child(_porch)
	_nordic_glass_group.add_child(_part("Fins", steel_mat, front))
	_stage1_group.add_child(_nordic_glass_group)

	# 2. Wabi-Sabi Tea House accents (shoji timber lattice + warm paper lantern + deep eave trim)
	_wabi_accent_group = Node3D.new()
	_wabi_accent_group.name = "StyleWabiTea"
	var dark_timber := ProceduralTextures.make_material("wood_planks", Color.WHITE, 0.84, 0.0, Vector3.ONE * 0.48, "wood_planks_normal", 0.7, true)
	dark_timber.albedo_color = Color.hex(0x3f2d21ff)
	dark_timber.roughness = 0.84

	_wabi_accent_group.add_child(_part("Lattice", dark_timber, front))

	# Fine shoji-style horizontal & vertical lattice across north panoramic window
	for lx: float in [-1.84, -0.61, 0.61, 1.84]:
		_wabi_accent_group.add_child(_joinery(Vector3(0.045, 2.16, 0.10), dark_timber, Vector3(lx, FLOOR_Y + 1.55, -HALF_D)))
	for ly: float in [FLOOR_Y + 0.95, FLOOR_Y + 1.55, FLOOR_Y + 2.15]:
		_wabi_accent_group.add_child(_joinery(Vector3(4.92, 0.045, 0.10), dark_timber, Vector3(0.0, ly, -HALF_D)))

	# Deep dark-wood front eave overhang beam & warm hanging paper lantern
	_wabi_accent_group.add_child(_joinery(Vector3(HALF_W * 2.0 + 0.8, 0.12, 0.55), dark_timber, Vector3(0.0, FLOOR_Y + WALL_H - 0.02, HALF_D + 0.35)))
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color.hex(0xfff1d6ff)
	paper_mat.emission_enabled = true
	paper_mat.emission = Color.hex(0xffb866ff)
	paper_mat.emission_energy_multiplier = 1.65
	paper_mat.roughness = 0.9
	var lantern_cyl := CylinderMesh.new()
	lantern_cyl.top_radius = 0.13
	lantern_cyl.bottom_radius = 0.13
	lantern_cyl.height = 0.32
	var paper_lantern := MeshInstance3D.new()
	paper_lantern.mesh = lantern_cyl
	paper_lantern.material_override = paper_mat
	paper_lantern.position = Vector3(-1.35, FLOOR_Y + 2.42, HALF_D + 0.42)
	_wabi_accent_group.add_child(paper_lantern)

	_stage1_group.add_child(_wabi_accent_group)

	# 3. Modern Luxury Mountain/Lake Villa (black steel I-beams, warm oak ceiling soffit, cantilevered canopy)
	_build_style_modern_villa()

	# 4. European Modern Manor (French window mullions, stone pilasters, wrought-iron accents & coach lamps)
	_build_style_european_manor()

	# 5. Modern High-Rise Skyscraper Apartments (270m² Grand Penthouse, 122m² Cozy Duplex Loft, 144m² Skylight Attic)
	_build_style_nyc_penthouse()
	_build_style_sky_loft()
	_build_style_sky_attic()


func _build_style_modern_villa() -> void:
	_modern_villa_group = Node3D.new()
	_modern_villa_group.name = "StyleModernVilla"

	var black_steel := StandardMaterial3D.new()
	black_steel.albedo_color = Color.hex(0x1d2127ff)
	black_steel.roughness = 0.38
	black_steel.metallic = 0.72

	var warm_oak_ceil := ProceduralTextures.make_material(
		"wood_planks", Color.hex(0xd6b082ff), 0.72, 0.0, Vector3(0.65, 0.65, 0.65), "wood_planks_normal", 0.55, true
	)
	var accent_stone := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0xcbbca6ff), 0.88, 0.0, Vector3(0.6, 0.6, 0.6), "stone_wall_normal", 0.85, true
	)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color.hex(0xfff4d8ff)
	led_mat.emission_enabled = true
	led_mat.emission = Color.hex(0xffcb82ff)
	led_mat.emission_energy_multiplier = 2.4

	# Sleek architectural flat roof fascia cantilevered overhang
	_modern_villa_group.add_child(_joinery(Vector3(HALF_W * 2.0 + 1.4, 0.24, HALF_D * 2.0 + 1.5), black_steel, Vector3(0.0, FLOOR_Y + WALL_H + 0.14, 0.0)))
	# Warm honey-oak ceiling soffit inside
	_modern_villa_group.add_child(_joinery(Vector3(HALF_W * 2.0 - 0.12, 0.08, HALF_D * 2.0 - 0.12), warm_oak_ceil, Vector3(0.0, FLOOR_Y + WALL_H - 0.04, 0.0)))
	# Exposed black steel interior ceiling I-beams (signature Image 1 chalet-modern look)
	for bz: float in [-1.65, 0.0, 1.65]:
		_modern_villa_group.add_child(_joinery(Vector3(HALF_W * 2.0 - 0.08, 0.16, 0.12), black_steel, Vector3(0.0, FLOOR_Y + WALL_H - 0.12, bz)))
	# Architectural stone accent pillar at northwest interior corner
	_modern_villa_group.add_child(_joinery(Vector3(0.55, WALL_H - 0.08, 0.55), accent_stone, Vector3(-HALF_W + 0.34, FLOOR_Y + (WALL_H - 0.08) * 0.5, -HALF_D + 0.34)))
	# Modern cantilevered front entrance glass/steel canopy + warm LED strip
	_modern_villa_group.add_child(_joinery(Vector3(2.8, 0.12, 1.35), black_steel, Vector3(0.0, FLOOR_Y + 2.52, HALF_D + 0.68)))
	_modern_villa_group.add_child(_joinery(Vector3(2.5, 0.03, 0.06), led_mat, Vector3(0.0, FLOOR_Y + 2.45, HALF_D + 1.22)))
	# Sleek recessed interior LED cove strips along north & south top beams
	_modern_villa_group.add_child(_joinery(Vector3(5.4, 0.03, 0.05), led_mat, Vector3(0.0, FLOOR_Y + WALL_H - 0.18, -HALF_D + 0.16)))
	_modern_villa_group.add_child(_joinery(Vector3(5.4, 0.03, 0.05), led_mat, Vector3(0.0, FLOOR_Y + WALL_H - 0.18, HALF_D - 0.16)))

	_stage1_group.add_child(_modern_villa_group)


func _build_style_european_manor() -> void:
	_european_manor_group = Node3D.new()
	_european_manor_group.name = "StyleEuropeanManor"

	var cream_trim := ProceduralTextures.make_material(
		"plaster", Color.hex(0xf4efe6ff), 0.72, 0.0, Vector3(0.8, 0.8, 0.8), "plaster_normal", 0.45, true
	)
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color.hex(0x1f2226ff)
	iron_mat.roughness = 0.42
	iron_mat.metallic = 0.78

	var lamp_glow := StandardMaterial3D.new()
	lamp_glow.albedo_color = Color.hex(0xfff1ccff)
	lamp_glow.emission_enabled = true
	lamp_glow.emission = Color.hex(0xffbe66ff)
	lamp_glow.emission_energy_multiplier = 2.2

	# Classic cream stone cornice band & corner pilasters
	_european_manor_group.add_child(_joinery(Vector3(HALF_W * 2.0 + 0.42, 0.22, HALF_D * 2.0 + 0.42), cream_trim, Vector3(0.0, FLOOR_Y + WALL_H + 0.04, 0.0)))
	for cx: float in [-HALF_W - 0.05, HALF_W + 0.05]:
		for cz: float in [-HALF_D - 0.05, HALF_D + 0.05]:
			_european_manor_group.add_child(_joinery(Vector3(0.32, WALL_H + 0.1, 0.32), cream_trim, Vector3(cx, FLOOR_Y + WALL_H * 0.5, cz)))

	# French-grid white mullions across north panoramic window
	for lx: float in [-1.84, -0.61, 0.61, 1.84]:
		_european_manor_group.add_child(_joinery(Vector3(0.055, 2.16, 0.12), cream_trim, Vector3(lx, FLOOR_Y + 1.55, -HALF_D)))
	for ly: float in [FLOOR_Y + 1.05, FLOOR_Y + 1.65, FLOOR_Y + 2.22]:
		_european_manor_group.add_child(_joinery(Vector3(4.92, 0.055, 0.12), cream_trim, Vector3(0.0, ly, -HALF_D)))

	# Wrought-iron Juliet balcony rail outside the north window
	_european_manor_group.add_child(_joinery(Vector3(5.0, 0.05, 0.05), iron_mat, Vector3(0.0, FLOOR_Y + 1.02, -HALF_D - 0.24)))
	_european_manor_group.add_child(_joinery(Vector3(5.0, 0.05, 0.05), iron_mat, Vector3(0.0, FLOOR_Y + 0.42, -HALF_D - 0.24)))
	for bx_i in range(-10, 11):
		_european_manor_group.add_child(_joinery(Vector3(0.025, 0.60, 0.025), iron_mat, Vector3(float(bx_i) * 0.24, FLOOR_Y + 0.72, -HALF_D - 0.24)))

	# Classical front door pediment & dual bronze coach lanterns
	_european_manor_group.add_child(_joinery(Vector3(2.2, 0.18, 0.48), cream_trim, Vector3(0.0, FLOOR_Y + 2.48, HALF_D + 0.20)))
	for lx_s: float in [-1.05, 1.05]:
		_european_manor_group.add_child(_joinery(Vector3(0.16, 0.28, 0.16), iron_mat, Vector3(lx_s, FLOOR_Y + 1.92, HALF_D + 0.18)))
		_european_manor_group.add_child(_joinery(Vector3(0.11, 0.18, 0.11), lamp_glow, Vector3(lx_s, FLOOR_Y + 1.92, HALF_D + 0.18)))

	_european_manor_group.add_child(_part("Portico", cream_trim, Vector3(0, 0, HALF_D)))
	_stage1_group.add_child(_european_manor_group)


func _build_style_nyc_penthouse() -> void:
	# 1) Ground-floor Manhattan Skyscraper Lobby Entrance (at cabin ground footprint)
	_penthouse_lobby_group = Node3D.new()
	_penthouse_lobby_group.name = "StylePenthouseLobby"

	var granite_mat := ProceduralTextures.make_material(
		"concrete", Color.hex(0x282d36ff), 0.48, 0.12, Vector3(0.5, 0.5, 0.5), "concrete_normal", 0.55, true
	)
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color.hex(0xd6ae62ff)
	brass_mat.roughness = 0.26
	brass_mat.metallic = 0.88

	var black_steel := StandardMaterial3D.new()
	black_steel.albedo_color = Color.hex(0x181c22ff)
	black_steel.roughness = 0.34
	black_steel.metallic = 0.76

	var marquee_glow := StandardMaterial3D.new()
	marquee_glow.albedo_color = Color.hex(0xfff4d6ff)
	marquee_glow.emission_enabled = true
	marquee_glow.emission = Color.hex(0xffca72ff)
	marquee_glow.emission_energy_multiplier = 2.8

	# Sleek skyscraper entrance surround & illuminated Art-Deco marquee canopy
	_penthouse_lobby_group.add_child(_make_box(Vector3(HALF_W * 2.0 + 0.6, 0.42, HALF_D * 2.0 + 0.6), granite_mat, Vector3(0.0, FLOOR_Y + WALL_H + 0.20, 0.0)))
	_penthouse_lobby_group.add_child(_make_box(Vector3(3.6, 0.26, 1.75), black_steel, Vector3(0.0, FLOOR_Y + 2.55, HALF_D + 0.85)))
	_penthouse_lobby_group.add_child(_make_box(Vector3(3.68, 0.05, 1.82), brass_mat, Vector3(0.0, FLOOR_Y + 2.68, HALF_D + 0.85)))
	_penthouse_lobby_group.add_child(_make_box(Vector3(3.1, 0.04, 0.08), marquee_glow, Vector3(0.0, FLOOR_Y + 2.42, HALF_D + 1.56)))

	# Fluted brass entrance columns flanking the lobby door
	for cx: float in [-1.15, 1.15]:
		_penthouse_lobby_group.add_child(_make_box(Vector3(0.24, WALL_H, 0.28), granite_mat, Vector3(cx, FLOOR_Y + WALL_H * 0.5, HALF_D + 0.14)))
		_penthouse_lobby_group.add_child(_make_box(Vector3(0.06, WALL_H - 0.2, 0.06), brass_mat, Vector3(cx, FLOOR_Y + WALL_H * 0.5, HALF_D + 0.29)))
	# Glowing brass elevator call plaque beside front entrance
	_penthouse_lobby_group.add_child(_make_box(Vector3(0.18, 0.34, 0.04), brass_mat, Vector3(0.92, FLOOR_Y + 1.32, HALF_D + 0.15)))
	_penthouse_lobby_group.add_child(_make_box(Vector3(0.06, 0.06, 0.05), marquee_glow, Vector3(0.92, FLOOR_Y + 1.36, HALF_D + 0.16)))

	# Skyscraper tower shaft rising upward above the lobby up to the 42m penthouse!
	var shaft_mat := _create_penthouse_skyline_mat(Color.hex(0x3a4250ff), 0.14, 0.62, 101.0)
	_penthouse_lobby_group.add_child(_make_box(Vector3(HALF_W * 2.0 + 0.1, PENTHOUSE_ALTITUDE - (FLOOR_Y + WALL_H + 0.4), HALF_D * 2.0 + 0.1), shaft_mat, Vector3(0.0, (PENTHOUSE_ALTITUDE + FLOOR_Y + WALL_H) * 0.5, 0.0)))

	_stage1_group.add_child(_penthouse_lobby_group)

	# 2) High-Altitude 270m² House-Flipper Luxury Sky Penthouse Suite (at y = PENTHOUSE_ALTITUDE = 42m)
	_penthouse_suite_group = Node3D.new()
	_penthouse_suite_group.name = "NYCPenthouseSuite"
	_penthouse_suite_group.position = Vector3(0.0, PENTHOUSE_ALTITUDE, 0.0)

	var ph_floor_mat := ProceduralTextures.make_material(
		"parquet", Color.hex(0xdac6abff), 0.44, 0.03, Vector3(0.45, 0.45, 0.45), "parquet_normal", 0.58, true, "parquet_rough"
	)
	var ph_marble_mat := ProceduralTextures.make_material(
		"marble", Color.hex(0xf8f6f2ff), 0.22, 0.05, Vector3(0.45, 0.45, 0.45), "marble_normal", 0.35, true, "marble_rough"
	)
	var ph_gallery_white := ProceduralTextures.make_material(
		"plaster", Color.hex(0xf3efe8ff), 0.78, 0.01, Vector3(0.55, 0.55, 0.55), "plaster_normal", 0.32, true, "plaster_rough"
	)
	var ph_ceil_white := StandardMaterial3D.new()
	ph_ceil_white.albedo_color = Color.hex(0xf9f7f3ff)
	ph_ceil_white.roughness = 0.84
	var ph_oak_slat := ProceduralTextures.make_material(
		"wood_planks", Color.hex(0xb88f64ff), 0.58, 0.0, Vector3(0.55, 0.55, 0.55), "wood_planks_normal", 0.48, true
	)
	var ph_champagne := StandardMaterial3D.new()
	ph_champagne.albedo_color = Color.hex(0xdcb97aff)
	ph_champagne.roughness = 0.24
	ph_champagne.metallic = 0.88
	var ph_curtain_mat := ProceduralTextures.make_material(
		"woven_rug", Color.hex(0xf4efe6ff), 0.90, 0.0, Vector3(1.2, 1.2, 1.2), "woven_rug_normal", 0.35, false
	)
	var ph_cove_glow := StandardMaterial3D.new()
	ph_cove_glow.albedo_color = Color.hex(0xfffaf0ff)
	ph_cove_glow.emission_enabled = true
	ph_cove_glow.emission = Color.hex(0xffe6bcff)
	ph_cove_glow.emission_energy_multiplier = 2.8
	var ph_fire_glow := StandardMaterial3D.new()
	ph_fire_glow.albedo_color = Color.hex(0xffdf9eff)
	ph_fire_glow.emission_enabled = true
	ph_fire_glow.emission = Color.hex(0xff8c38ff)
	ph_fire_glow.emission_energy_multiplier = 4.2

	# Indoor ReflectionProbe for photorealistic marble, parquet & brass highlights
	var ph_probe := ReflectionProbe.new()
	ph_probe.name = "PenthouseReflectionProbe"
	ph_probe.size = Vector3(PH_HALF_W * 2.0 + 2.0, PH_WALL_H + 2.0, PH_HALF_D * 2.0 + 2.0)
	ph_probe.position = Vector3(0.0, PH_WALL_H * 0.5, 0.0)
	ph_probe.intensity = 1.15
	ph_probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	ph_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_penthouse_suite_group.add_child(ph_probe)

	# Main spacious 270m² Grand Penthouse floor slab (18m x 15m) + floor/placement collider
	var ph_floor_size := Vector3(PH_HALF_W * 2.0, 0.24, PH_HALF_D * 2.0)
	_penthouse_suite_group.add_child(_make_box(ph_floor_size, ph_floor_mat, Vector3(0.0, -0.12, 0.0)))
	_penthouse_suite_group.add_child(_make_collider(ph_floor_size, Vector3(0.0, -0.12, 0.0), LAYER_WORLD | LAYER_FLOOR))

	# Grand Calacatta marble foyer inlay + woven living room area rug
	_penthouse_suite_group.add_child(_make_box(Vector3(5.4, 0.018, 3.2), ph_marble_mat, Vector3(0.0, 0.012, PH_HALF_D - 1.65)))
	var rug_inlay_mat := ProceduralTextures.make_material(
		"woven_rug", Color.hex(0xefe8dcff), 0.94, 0.0, Vector3(2.2, 2.2, 2.2), "woven_rug_normal", 0.52, false
	)
	_penthouse_suite_group.add_child(_make_box(Vector3(6.8, 0.022, 4.8), rug_inlay_mat, Vector3(-2.4, 0.012, -1.6)))

	# Bright Gallery-White Dropped Gypsum Ceiling Bulkhead + Recessed Indirect Cove Lighting + Flush Downlights!
	var ph_ceil_size := Vector3(PH_HALF_W * 2.0 + 0.6, 0.26, PH_HALF_D * 2.0 + 0.6)
	_penthouse_suite_group.add_child(_make_box(ph_ceil_size, ph_ceil_white, Vector3(0.0, PH_WALL_H + 0.13, 0.0)))
	_penthouse_suite_group.add_child(_make_collider(ph_ceil_size, Vector3(0.0, PH_WALL_H + 0.13, 0.0), LAYER_WORLD | LAYER_CEILING))
	# Recessed floating central gypsum island ceiling with golden cove light slot
	_penthouse_suite_group.add_child(_make_box(Vector3(PH_HALF_W * 2.0 - 2.4, 0.16, PH_HALF_D * 2.0 - 2.4), ph_ceil_white, Vector3(0.0, PH_WALL_H - 0.16, 0.0)))
	_penthouse_suite_group.add_child(_make_box(Vector3(PH_HALF_W * 2.0 - 2.2, 0.03, 0.06), ph_cove_glow, Vector3(0.0, PH_WALL_H - 0.08, -(PH_HALF_D - 1.18))))
	_penthouse_suite_group.add_child(_make_box(Vector3(PH_HALF_W * 2.0 - 2.2, 0.03, 0.06), ph_cove_glow, Vector3(0.0, PH_WALL_H - 0.08, PH_HALF_D - 1.18)))
	_penthouse_suite_group.add_child(_make_box(Vector3(0.06, 0.03, PH_HALF_D * 2.0 - 2.2), ph_cove_glow, Vector3(-(PH_HALF_W - 1.18), PH_WALL_H - 0.08, 0.0)))
	_penthouse_suite_group.add_child(_make_box(Vector3(0.06, 0.03, PH_HALF_D * 2.0 - 2.2), ph_cove_glow, Vector3(PH_HALF_W - 1.18, PH_WALL_H - 0.08, 0.0)))
	# Physical flush recessed ceiling downlights
	for dx: float in [-5.8, -2.0, 2.0, 5.8]:
		for dz: float in [-4.0, 0.0, 4.0]:
			_add_downlight(_penthouse_suite_group, Vector3(dx, PH_WALL_H - 0.24, dz), ph_champagne, ph_cove_glow)

	# South Gallery-White Designer Wall + White Architectural Baseboard + Marble Fireplace Feature Wall + Luxury Kitchen!
	_penthouse_suite_group.add_child(_make_box(Vector3(PH_HALF_W * 2.0, PH_WALL_H, 0.24), ph_gallery_white, Vector3(0.0, PH_WALL_H * 0.5, PH_HALF_D)))
	_penthouse_suite_group.add_child(_make_collider(Vector3(PH_HALF_W * 2.0, PH_WALL_H, 0.28), Vector3(0.0, PH_WALL_H * 0.5, PH_HALF_D), LAYER_WORLD | LAYER_WALL))
	_penthouse_suite_group.add_child(_make_box(Vector3(PH_HALF_W * 2.0 - 0.2, 0.14, 0.05), ph_ceil_white, Vector3(0.0, 0.07, PH_HALF_D - 0.14)))

	# West-South Wing: Architectural Calacatta Marble Linear Fireplace & Acoustic Oak-Slat Wall
	_penthouse_suite_group.add_child(_make_box(Vector3(4.6, PH_WALL_H - 0.28, 0.22), ph_marble_mat, Vector3(-5.2, PH_WALL_H * 0.5 - 0.06, PH_HALF_D - 0.22)))
	_penthouse_suite_group.add_child(_make_box(Vector3(2.2, 0.34, 0.14), black_steel, Vector3(-5.2, 0.62, PH_HALF_D - 0.30)))
	_penthouse_suite_group.add_child(_make_box(Vector3(1.85, 0.12, 0.08), ph_fire_glow, Vector3(-5.2, 0.56, PH_HALF_D - 0.34)))
	_penthouse_suite_group.add_child(_make_box(Vector3(4.8, 0.32, 0.52), ph_marble_mat, Vector3(-5.2, 0.16, PH_HALF_D - 0.38)))
	for slat_i in range(8):
		_penthouse_suite_group.add_child(_make_box(Vector3(0.08, PH_WALL_H - 0.32, 0.08), ph_oak_slat, Vector3(-2.55 + float(slat_i) * 0.16, PH_WALL_H * 0.5 - 0.06, PH_HALF_D - 0.15)))

	# East-South Wing: Built-in Calacatta Marble Kitchen Island & Back-Wall Luxury Cabinetry!
	_penthouse_suite_group.add_child(_make_box(Vector3(4.8, 0.90, 0.68), ph_gallery_white, Vector3(5.2, 0.45, PH_HALF_D - 0.46)))
	_penthouse_suite_group.add_child(_make_box(Vector3(4.85, 0.06, 0.72), ph_marble_mat, Vector3(5.2, 0.93, PH_HALF_D - 0.46)))
	_penthouse_suite_group.add_child(_make_box(Vector3(4.8, 1.15, 0.42), ph_oak_slat, Vector3(5.2, 2.85, PH_HALF_D - 0.33)))
	_penthouse_suite_group.add_child(_make_box(Vector3(4.6, 0.03, 0.05), ph_cove_glow, Vector3(5.2, 2.26, PH_HALF_D - 0.48)))
	# Waterfall Marble Kitchen Island (with collider so you can place drinks/coffee makers on it!)
	_penthouse_suite_group.add_child(_make_box(Vector3(3.4, 0.92, 1.10), ph_marble_mat, Vector3(4.8, 0.46, 3.3)))
	_penthouse_suite_group.add_child(_make_box(Vector3(3.46, 0.05, 1.16), ph_champagne, Vector3(4.8, 0.025, 3.3)))
	_penthouse_suite_group.add_child(_make_collider(Vector3(3.4, 0.94, 1.10), Vector3(4.8, 0.47, 3.3), LAYER_WORLD | LAYER_SURFACE))

	# Private Brushed-Champagne-Brass Elevator Doors on South Wall
	_penthouse_suite_group.add_child(_make_box(Vector3(2.4, 2.82, 0.12), ph_marble_mat, Vector3(0.0, 1.41, PH_HALF_D - 0.16)))
	_penthouse_suite_group.add_child(_make_box(Vector3(0.80, 2.40, 0.05), ph_champagne, Vector3(-0.42, 1.20, PH_HALF_D - 0.24)))
	_penthouse_suite_group.add_child(_make_box(Vector3(0.80, 2.40, 0.05), ph_champagne, Vector3(0.42, 1.20, PH_HALF_D - 0.24)))
	_penthouse_suite_group.add_child(_make_box(Vector3(0.04, 2.42, 0.04), black_steel, Vector3(0.0, 1.21, PH_HALF_D - 0.26)))
	_penthouse_suite_group.add_child(_make_box(Vector3(0.48, 0.12, 0.04), ph_cove_glow, Vector3(0.0, 2.60, PH_HALF_D - 0.24)))
	_penthouse_suite_group.add_child(_make_box(Vector3(0.14, 0.28, 0.04), ph_champagne, Vector3(1.32, 1.25, PH_HALF_D - 0.16)))
	_penthouse_suite_group.add_child(_make_box(Vector3(0.05, 0.05, 0.03), ph_cove_glow, Vector3(1.32, 1.28, PH_HALF_D - 0.19)))

	# 270° Floor-to-Ceiling Frameless Panoramic Glass Walls + Marble Window Sills + Flowing Linen Curtains!
	var ph_n_glass := _make_box(Vector3(PH_HALF_W * 2.0 - 0.2, PH_WALL_H - 0.22, 0.04), _window_rain_mat, Vector3(0.0, PH_WALL_H * 0.5, -PH_HALF_D))
	ph_n_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_penthouse_suite_group.add_child(ph_n_glass)
	_penthouse_suite_group.add_child(_make_collider(Vector3(PH_HALF_W * 2.0 + 0.2, PH_WALL_H, 0.22), Vector3(0.0, PH_WALL_H * 0.5, -PH_HALF_D), LAYER_WORLD))
	_penthouse_suite_group.add_child(_make_box(Vector3(PH_HALF_W * 2.0, 0.14, 0.32), ph_marble_mat, Vector3(0.0, 0.07, -PH_HALF_D + 0.12)))
	for mx: float in [-PH_HALF_W, -6.0, -3.0, 0.0, 3.0, 6.0, PH_HALF_W]:
		_penthouse_suite_group.add_child(_make_box(Vector3(0.09, PH_WALL_H, 0.12), black_steel, Vector3(mx, PH_WALL_H * 0.5, -PH_HALF_D)))
	_add_curtain_pair(_penthouse_suite_group, Vector3(0.0, 0.0, -PH_HALF_D + 0.24), PH_HALF_W * 2.0 - 0.5, PH_WALL_H - 0.22, 0.0, ph_curtain_mat, ph_champagne)

	for sx: float in [-PH_HALF_W, PH_HALF_W]:
		var ph_s_glass := _make_box(Vector3(0.04, PH_WALL_H - 0.22, PH_HALF_D * 2.0 - 0.2), _window_rain_mat, Vector3(sx, PH_WALL_H * 0.5, 0.0))
		ph_s_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_penthouse_suite_group.add_child(ph_s_glass)
		_penthouse_suite_group.add_child(_make_collider(Vector3(0.22, PH_WALL_H, PH_HALF_D * 2.0 + 0.2), Vector3(sx, PH_WALL_H * 0.5, 0.0), LAYER_WORLD | LAYER_WALL))
		_penthouse_suite_group.add_child(_make_box(Vector3(0.32, 0.14, PH_HALF_D * 2.0), ph_marble_mat, Vector3(sx - sign(sx) * 0.12, 0.07, 0.0)))
		for mz: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
			_penthouse_suite_group.add_child(_make_box(Vector3(0.12, PH_WALL_H, 0.09), black_steel, Vector3(sx, PH_WALL_H * 0.5, mz)))

	# Clean frameless panoramic edge (removed obstructing balcony slab & horizontal bar so 100% of floor-to-ceiling view is unobstructed!)

	# Built-in Designer Workbench inside 270m² Penthouse
	_penthouse_workbench_node = Node3D.new()
	_penthouse_workbench_node.name = "PenthouseWorkbench"
	_penthouse_workbench_node.position = Vector3(PH_WORKBENCH_LOCAL_POS.x, 0.0, PH_WORKBENCH_LOCAL_POS.z)
	_penthouse_workbench_node.add_child(_make_box(Vector3(1.50, 0.08, 0.78), ph_marble_mat, Vector3(0.0, 0.86, 0.0)))
	_penthouse_workbench_node.add_child(_make_box(Vector3(1.38, 0.82, 0.68), ph_oak_slat, Vector3(0.0, 0.41, 0.0)))
	_penthouse_workbench_node.add_child(_make_box(Vector3(0.36, 0.04, 0.24), ph_champagne, Vector3(-0.25, 0.92, 0.0)))
	_penthouse_workbench_node.add_child(_make_collider(Vector3(1.50, 0.90, 0.78), Vector3(0.0, 0.45, 0.0), LAYER_WORLD | LAYER_SURFACE))
	_penthouse_suite_group.add_child(_penthouse_workbench_node)

	# Pre-Staged Poly Haven CC0 Luxury Living Room Showcase (facing the Ocean & Bay Bridge!)
	_spawn_staged_glb(_penthouse_suite_group, "res://assets/models/furniture/sofa_modern.glb", Vector3(-2.4, 0.02, -0.2), 180.0, 1.15)
	_spawn_staged_glb(_penthouse_suite_group, "res://assets/models/furniture/coffee_table_modern.glb", Vector3(-2.4, 0.02, -2.1), 0.0, 1.15)
	_spawn_staged_glb(_penthouse_suite_group, "res://assets/models/furniture/lounge_chair.glb", Vector3(-5.0, 0.02, -2.0), 55.0, 1.10)
	_spawn_staged_glb(_penthouse_suite_group, "res://assets/models/furniture/modern_armchair.glb", Vector3(0.2, 0.02, -2.0), -55.0, 1.10)
	_spawn_staged_glb(_penthouse_suite_group, "res://assets/models/furniture/potted_plant_tall.glb", Vector3(-7.4, 0.0, -5.8), 25.0, 1.25)
	_spawn_staged_glb(_penthouse_suite_group, "res://assets/models/furniture/potted_plant_monstera.glb", Vector3(7.4, 0.0, -5.8), -35.0, 1.15)
	_spawn_staged_glb(_penthouse_suite_group, "res://assets/models/furniture/modern_cabinet.glb", Vector3(5.0, 0.0, -5.2), 0.0, 1.15)

	# Rain/snow particle roof collider so weather never penetrates the penthouse ceiling!
	var ph_rain_blocker := GPUParticlesCollisionBox3D.new()
	ph_rain_blocker.name = "PenthouseWeatherBlocker"
	ph_rain_blocker.size = Vector3(PH_HALF_W * 2.0 + 2.4, 1.4, PH_HALF_D * 2.0 + 2.4)
	ph_rain_blocker.position = Vector3(0.0, PH_WALL_H + 0.6, 0.0)
	_penthouse_suite_group.add_child(ph_rain_blocker)

	# Bright, even House-Flipper architectural ceiling lighting across the 270m² grand penthouse
	for lp: Vector3 in [
		Vector3(-5.2, PH_WALL_H - 0.55, -3.8),
		Vector3(0.0, PH_WALL_H - 0.55, -3.8),
		Vector3(5.2, PH_WALL_H - 0.55, -3.8),
		Vector3(-5.0, PH_WALL_H - 0.55, 2.8),
		Vector3(0.0, PH_WALL_H - 0.55, 2.8),
		Vector3(5.0, PH_WALL_H - 0.55, 2.8),
	]:
		var pl := OmniLight3D.new()
		pl.light_color = Color.hex(0xfffaf0ff)
		pl.light_energy = 3.8
		pl.omni_range = 16.5
		pl.omni_attenuation = 1.15
		pl.position = lp
		_penthouse_suite_group.add_child(pl)
		_penthouse_lights.append(pl)

	add_child(_penthouse_suite_group)

	# 3) High-rise skyline is now rendered via Godot's infinite-distance 4K City Skybox (city_skybox.gdshader)
	# in TimeWeather — ZERO cylinder curvature, ZERO dark floor disc, ZERO empty gap!
	_penthouse_skyline_group = Node3D.new()
	_penthouse_skyline_group.name = "NYCPenthouseSkyline"
	add_child(_penthouse_skyline_group)


func _build_style_sky_loft() -> void:
	## Bright 122m² House-Flipper Cozy Duplex Loft with 5.6m double-height window,
	## butter-smooth walkable oak staircase (FIXED landing!), and staged CC0 furniture!
	_sky_loft_suite_group = Node3D.new()
	_sky_loft_suite_group.name = "SkyDuplexLoftSuite"
	_sky_loft_suite_group.position = Vector3(0.0, PENTHOUSE_ALTITUDE, 0.0)

	var floor_mat := ProceduralTextures.make_material(
		"parquet", Color.hex(0xdcc6a8ff), 0.44, 0.03, Vector3(0.48, 0.48, 0.48), "parquet_normal", 0.56, true, "parquet_rough"
	)
	var plaster_warm := ProceduralTextures.make_material(
		"plaster", Color.hex(0xf5f1eaff), 0.78, 0.01, Vector3(0.55, 0.55, 0.55), "plaster_normal", 0.30, true, "plaster_rough"
	)
	var ceil_white := StandardMaterial3D.new()
	ceil_white.albedo_color = Color.hex(0xfaf8f4ff)
	ceil_white.roughness = 0.84
	var wood_oak := ProceduralTextures.make_material(
		"wood_planks", Color.hex(0xb99166ff), 0.58, 0.0, Vector3(0.55, 0.55, 0.55), "wood_planks_normal", 0.48, true
	)
	var marble_mat := ProceduralTextures.make_material(
		"marble", Color.hex(0xf8f6f2ff), 0.22, 0.05, Vector3(0.45, 0.45, 0.45), "marble_normal", 0.35, true, "marble_rough"
	)
	var curtain_mat := ProceduralTextures.make_material(
		"woven_rug", Color.hex(0xf3eee6ff), 0.90, 0.0, Vector3(1.2, 1.2, 1.2), "woven_rug_normal", 0.35, false
	)
	var black_steel := StandardMaterial3D.new()
	black_steel.albedo_color = Color.hex(0x22272eff)
	black_steel.roughness = 0.32
	black_steel.metallic = 0.78
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color.hex(0xdcb97aff)
	brass_mat.roughness = 0.24
	brass_mat.metallic = 0.88
	var warm_glow := StandardMaterial3D.new()
	warm_glow.albedo_color = Color.hex(0xfffaf0ff)
	warm_glow.emission_enabled = true
	warm_glow.emission = Color.hex(0xffe6bcff)
	warm_glow.emission_energy_multiplier = 2.8

	var hw := LOFT_HALF_W
	var hd := LOFT_HALF_D
	var wh := LOFT_WALL_H
	var mezz_y := 2.85

	var loft_probe := ReflectionProbe.new()
	loft_probe.size = Vector3(hw * 2.0 + 2.0, wh + 2.0, hd * 2.0 + 2.0)
	loft_probe.position = Vector3(0.0, wh * 0.5, 0.0)
	loft_probe.intensity = 1.15
	loft_probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	loft_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_sky_loft_suite_group.add_child(loft_probe)

	# Lower floor slab + woven living rug + collider
	var floor_sz := Vector3(hw * 2.0, 0.22, hd * 2.0)
	_sky_loft_suite_group.add_child(_make_box(floor_sz, floor_mat, Vector3(0.0, -0.11, 0.0)))
	_sky_loft_suite_group.add_child(_make_collider(floor_sz, Vector3(0.0, -0.11, 0.0), LAYER_WORLD | LAYER_FLOOR))
	_sky_loft_suite_group.add_child(_make_box(Vector3(4.2, 0.02, 3.2), curtain_mat, Vector3(0.8, 0.012, -1.6)))

	# Upper bright white ceiling + dropped cove lighting + flush downlights
	var ceil_sz := Vector3(hw * 2.0 + 0.5, 0.26, hd * 2.0 + 0.5)
	_sky_loft_suite_group.add_child(_make_box(ceil_sz, ceil_white, Vector3(0.0, wh + 0.13, 0.0)))
	_sky_loft_suite_group.add_child(_make_collider(ceil_sz, Vector3(0.0, wh + 0.13, 0.0), LAYER_WORLD | LAYER_CEILING))
	_sky_loft_suite_group.add_child(_make_box(Vector3(hw * 2.0 - 1.2, 0.03, 0.05), warm_glow, Vector3(0.0, wh - 0.06, -hd + 0.35)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(hw * 2.0 - 1.2, 0.03, 0.05), warm_glow, Vector3(0.0, wh - 0.06, hd - 0.35)))
	for dx: float in [-2.6, 0.0, 2.6]:
		_add_downlight(_sky_loft_suite_group, Vector3(dx, wh - 0.04, -1.6), brass_mat, warm_glow)
		_add_downlight(_sky_loft_suite_group, Vector3(dx, wh - 0.04, 2.2), brass_mat, warm_glow)

	# South bright gallery-white wall + white baseboards + private champagne-brass elevator
	_sky_loft_suite_group.add_child(_make_box(Vector3(hw * 2.0, wh, 0.24), plaster_warm, Vector3(0.0, wh * 0.5, hd)))
	_sky_loft_suite_group.add_child(_make_collider(Vector3(hw * 2.0, wh, 0.28), Vector3(0.0, wh * 0.5, hd), LAYER_WORLD | LAYER_WALL))
	_sky_loft_suite_group.add_child(_make_box(Vector3(hw * 2.0 - 0.2, 0.14, 0.05), ceil_white, Vector3(0.0, 0.07, hd - 0.14)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(hw * 2.0 - 0.2, 0.14, 0.05), ceil_white, Vector3(0.0, mezz_y + 0.07, hd - 0.14)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(2.1, 2.55, 0.10), marble_mat, Vector3(0.0, 1.275, hd - 0.16)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(0.74, 2.26, 0.05), brass_mat, Vector3(-0.39, 1.13, hd - 0.23)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(0.74, 2.26, 0.05), brass_mat, Vector3(0.39, 1.13, hd - 0.23)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(0.40, 0.10, 0.04), warm_glow, Vector3(0.0, 2.42, hd - 0.23)))

	# West bright wall + warm oak vertical acoustic wood slats behind the floating staircase
	_sky_loft_suite_group.add_child(_make_box(Vector3(0.24, wh, hd * 2.0), plaster_warm, Vector3(-hw, wh * 0.5, 0.0)))
	_sky_loft_suite_group.add_child(_make_collider(Vector3(0.28, wh, hd * 2.0), Vector3(-hw, wh * 0.5, 0.0), LAYER_WORLD | LAYER_WALL))
	_sky_loft_suite_group.add_child(_make_box(Vector3(0.05, 0.14, hd * 2.0 - 0.2), ceil_white, Vector3(-hw + 0.14, 0.07, 0.0)))
	for si in range(12):
		_sky_loft_suite_group.add_child(_make_box(Vector3(0.06, wh - 0.3, 0.10), wood_oak, Vector3(-hw + 0.15, wh * 0.5, -3.5 + float(si) * 0.36)))

	# Double-Height North Panoramic Rain-Reactive Glass Wall (-Z) & East Panoramic Glass (+X) + Linen Curtains!
	var n_glass := _make_box(Vector3(hw * 2.0 - 0.2, wh - 0.16, 0.04), _window_rain_mat, Vector3(0.0, wh * 0.5, -hd))
	n_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky_loft_suite_group.add_child(n_glass)
	_sky_loft_suite_group.add_child(_make_collider(Vector3(hw * 2.0 + 0.2, wh, 0.22), Vector3(0.0, wh * 0.5, -hd), LAYER_WORLD))
	_sky_loft_suite_group.add_child(_make_box(Vector3(hw * 2.0, 0.14, 0.30), marble_mat, Vector3(0.0, 0.07, -hd + 0.12)))
	for mx: float in [-hw, -2.5, 0.0, 2.5, hw]:
		_sky_loft_suite_group.add_child(_make_box(Vector3(0.09, wh, 0.12), black_steel, Vector3(mx, wh * 0.5, -hd)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(hw * 2.0, 0.10, 0.12), black_steel, Vector3(0.0, mezz_y, -hd)))
	_add_curtain_pair(_sky_loft_suite_group, Vector3(0.0, 0.0, -hd + 0.24), hw * 2.0 - 0.5, wh - 0.18, 0.0, curtain_mat, brass_mat)

	var e_glass := _make_box(Vector3(0.04, wh - 0.16, hd * 2.0 - 0.2), _window_rain_mat, Vector3(hw, wh * 0.5, 0.0))
	e_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky_loft_suite_group.add_child(e_glass)
	_sky_loft_suite_group.add_child(_make_collider(Vector3(0.22, wh, hd * 2.0 + 0.2), Vector3(hw, wh * 0.5, 0.0), LAYER_WORLD | LAYER_WALL))
	_sky_loft_suite_group.add_child(_make_box(Vector3(0.30, 0.14, hd * 2.0), marble_mat, Vector3(hw - 0.12, 0.07, 0.0)))
	for mz: float in [-2.1, 0.0, 2.1]:
		_sky_loft_suite_group.add_child(_make_box(Vector3(0.12, wh, 0.09), black_steel, Vector3(hw, wh * 0.5, mz)))

	# Upper Mezzanine Loft Deck (South half: z in [0.40, 4.20], y = mezz_y) + Seamless Staircase Landing!
	var mezz_d := hd - 0.40
	var mezz_center_z := 0.40 + mezz_d * 0.5
	var mezz_sz := Vector3(hw * 2.0 - 0.2, 0.18, mezz_d)
	_sky_loft_suite_group.add_child(_make_box(mezz_sz, floor_mat, Vector3(0.0, mezz_y - 0.09, mezz_center_z)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(hw * 2.0 - 0.2, 0.20, 0.12), ceil_white, Vector3(0.0, mezz_y - 0.10, 0.42)))
	# Split mezzanine collider so stair landing entry (x < -3.20, z < 0.58) NEVER snags player capsule!
	var main_mezz_w := hw - (-3.20)
	_sky_loft_suite_group.add_child(_make_collider(Vector3(main_mezz_w, 0.18, mezz_d), Vector3((-3.20 + hw) * 0.5, mezz_y - 0.09, mezz_center_z), LAYER_WORLD | LAYER_FLOOR))
	var land_d := hd - 0.56
	_sky_loft_suite_group.add_child(_make_collider(Vector3(1.85, 0.18, land_d), Vector3(-hw + 0.92, mezz_y - 0.09, 0.56 + land_d * 0.5), LAYER_WORLD | LAYER_FLOOR))

	# Mezzanine glass balustrade (leaving wide open staircase landing on West x in [-5.0, -3.20])
	var rail_w := hw - (-3.15)
	var rail_cx := (-3.15 + hw) * 0.5
	var mezz_rail := _make_box(Vector3(rail_w, 1.02, 0.04), _window_rain_mat, Vector3(rail_cx, mezz_y + 0.51, 0.44))
	mezz_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky_loft_suite_group.add_child(mezz_rail)
	_sky_loft_suite_group.add_child(_make_box(Vector3(rail_w + 0.06, 0.05, 0.07), wood_oak, Vector3(rail_cx, mezz_y + 1.03, 0.44)))
	_sky_loft_suite_group.add_child(_make_collider(Vector3(rail_w, 1.05, 0.12), Vector3(rail_cx, mezz_y + 0.52, 0.44), LAYER_WORLD))

	# FIXED Butter-Smooth Walkable Floating Oak Staircase along West wall!
	# Gentle 38° slope rising smoothly from z = -3.08 (y = -0.02) to z = +0.58 (y = mezz_y + 0.03), overlapping flush onto 2F!
	var stair_x := -hw + 0.92
	var stair_steps := 14
	for st in range(stair_steps):
		var frac := float(st + 1) / float(stair_steps)
		var sy := frac * mezz_y - 0.06
		var sz := lerpf(-2.98, 0.36, frac)
		_sky_loft_suite_group.add_child(_make_box(Vector3(1.56, 0.07, 0.28), wood_oak, Vector3(stair_x, sy, sz)))
		_sky_loft_suite_group.add_child(_make_box(Vector3(1.56, 0.015, 0.03), brass_mat, Vector3(stair_x, sy + 0.04, sz - 0.13)))
	_sky_loft_suite_group.add_child(_make_ramp_collider(1.66, 3.66, -0.02, mezz_y + 0.03, Vector3(stair_x, 0.0, -1.25), PI))

	# Built-in Upstairs Floating Oak Desk facing the Bay Bridge (mezzanine study nook!)
	_sky_loft_suite_group.add_child(_make_box(Vector3(2.2, 0.06, 0.72), wood_oak, Vector3(2.2, mezz_y + 0.74, 1.05)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(0.06, 0.72, 0.64), black_steel, Vector3(1.18, mezz_y + 0.36, 1.05)))
	_sky_loft_suite_group.add_child(_make_box(Vector3(0.06, 0.72, 0.64), black_steel, Vector3(3.22, mezz_y + 0.36, 1.05)))
	_sky_loft_suite_group.add_child(_make_collider(Vector3(2.2, 0.78, 0.72), Vector3(2.2, mezz_y + 0.39, 1.05), LAYER_WORLD | LAYER_SURFACE))

	# Pre-Staged Poly Haven CC0 Luxury Loft Furniture (Downstairs lounge + Upstairs study!)
	_spawn_staged_glb(_sky_loft_suite_group, "res://assets/models/furniture/sofa_modern.glb", Vector3(0.8, 0.02, -0.5), 180.0, 1.05)
	_spawn_staged_glb(_sky_loft_suite_group, "res://assets/models/furniture/coffee_table_round.glb", Vector3(0.8, 0.02, -2.0), 0.0, 1.05)
	_spawn_staged_glb(_sky_loft_suite_group, "res://assets/models/furniture/potted_plant_monstera.glb", Vector3(3.8, 0.0, -3.1), -25.0, 1.05)
	_spawn_staged_glb(_sky_loft_suite_group, "res://assets/models/furniture/lounge_chair.glb", Vector3(2.2, mezz_y, 2.05), 180.0, 1.0)
	_spawn_staged_glb(_sky_loft_suite_group, "res://assets/models/furniture/desk_lamp_arm.glb", Vector3(1.45, mezz_y + 0.77, 1.02), -35.0, 1.0)

	# Cozy Designer Workbench under the mezzanine
	_loft_workbench_node = Node3D.new()
	_loft_workbench_node.name = "LoftWorkbench"
	_loft_workbench_node.position = Vector3(LOFT_WORKBENCH_LOCAL_POS.x, 0.0, LOFT_WORKBENCH_LOCAL_POS.z)
	_loft_workbench_node.add_child(_make_box(Vector3(1.30, 0.07, 0.68), marble_mat, Vector3(0.0, 0.86, 0.0)))
	_loft_workbench_node.add_child(_make_box(Vector3(1.20, 0.82, 0.58), wood_oak, Vector3(0.0, 0.41, 0.0)))
	_loft_workbench_node.add_child(_make_collider(Vector3(1.30, 0.90, 0.68), Vector3(0.0, 0.45, 0.0), LAYER_WORLD | LAYER_SURFACE))
	_sky_loft_suite_group.add_child(_loft_workbench_node)

	var loft_blocker := GPUParticlesCollisionBox3D.new()
	loft_blocker.size = Vector3(hw * 2.0 + 2.0, 1.4, hd * 2.0 + 2.0)
	loft_blocker.position = Vector3(0.0, wh + 0.6, 0.0)
	_sky_loft_suite_group.add_child(loft_blocker)

	# Bright, airy architectural loft lighting (both 1F atrium & 2F mezzanine!)
	for lp: Vector3 in [
		Vector3(0.5, wh - 0.85, -1.8),
		Vector3(-1.8, mezz_y - 0.35, 2.2),
		Vector3(2.0, mezz_y - 0.35, 2.2),
		Vector3(0.5, wh - 0.55, 2.3),
	]:
		var pl := OmniLight3D.new()
		pl.light_color = Color.hex(0xfffaf0ff)
		pl.light_energy = 3.6
		pl.omni_range = 13.5
		pl.omni_attenuation = 1.18
		pl.position = lp
		_sky_loft_suite_group.add_child(pl)
		_penthouse_lights.append(pl)

	add_child(_sky_loft_suite_group)


func _build_style_sky_attic() -> void:
	## 144m² Sunlit House-Flipper Triangular Skylight Attic Penthouse (1:1 inspired by User Image 4!)
	## Features bright vaulted white plaster ceiling, DEEP RECESSED angled rain-reactive skylight light-well,
	## warm herringbone parquet floor, woven headboard wainscoting, low window bench, and pre-staged cozy suite!
	_sky_attic_suite_group = Node3D.new()
	_sky_attic_suite_group.name = "SkyAtticSuite"
	_sky_attic_suite_group.position = Vector3(0.0, PENTHOUSE_ALTITUDE, 0.0)

	var parquet_mat := ProceduralTextures.make_material(
		"parquet", Color.hex(0xdcc39eff), 0.44, 0.03, Vector3(0.45, 0.45, 0.45), "parquet_normal", 0.56, true, "parquet_rough"
	)
	var white_plaster := ProceduralTextures.make_material(
		"plaster", Color.hex(0xf7f3ecff), 0.78, 0.01, Vector3(0.52, 0.52, 0.52), "plaster_normal", 0.28, true, "plaster_rough"
	)
	var wainscoting_mat := ProceduralTextures.make_material(
		"woven_rug", Color.hex(0xcfae84ff), 0.76, 0.02, Vector3(1.4, 0.9, 1.4), "woven_rug_normal", 0.58, true
	)
	var marble_mat := ProceduralTextures.make_material(
		"marble", Color.hex(0xf8f6f2ff), 0.22, 0.05, Vector3(0.45, 0.45, 0.45), "marble_normal", 0.35, true, "marble_rough"
	)
	var dark_alu := StandardMaterial3D.new()
	dark_alu.albedo_color = Color.hex(0x252a32ff)
	dark_alu.roughness = 0.30
	dark_alu.metallic = 0.78
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color.hex(0xdcb97aff)
	brass_mat.roughness = 0.24
	brass_mat.metallic = 0.88
	var warm_cove := StandardMaterial3D.new()
	warm_cove.albedo_color = Color.hex(0xfffaf0ff)
	warm_cove.emission_enabled = true
	warm_cove.emission = Color.hex(0xffe4b8ff)
	warm_cove.emission_energy_multiplier = 2.8

	var hw := ATTIC_HALF_W
	var hd := ATTIC_HALF_D
	var knee_h := ATTIC_KNEE_H
	var peak_h := ATTIC_PEAK_H
	var rise := peak_h - knee_h
	var slope_len := sqrt(hd * hd + rise * rise)
	var slope_ang := atan2(rise, hd)

	var attic_probe := ReflectionProbe.new()
	attic_probe.size = Vector3(hw * 2.0 + 2.0, peak_h + 2.0, hd * 2.0 + 2.0)
	attic_probe.position = Vector3(0.0, peak_h * 0.45, 0.0)
	attic_probe.intensity = 1.2
	attic_probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	attic_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_sky_attic_suite_group.add_child(attic_probe)

	# Warm herringbone parquet floor + collider
	var fl_sz := Vector3(hw * 2.0, 0.22, hd * 2.0)
	_sky_attic_suite_group.add_child(_make_box(fl_sz, parquet_mat, Vector3(0.0, -0.11, 0.0)))
	_sky_attic_suite_group.add_child(_make_collider(fl_sz, Vector3(0.0, -0.11, 0.0), LAYER_WORLD | LAYER_FLOOR))

	# Low Knee Walls on North (-Z) and South (+Z) with cozy woven headboard wainscoting & warm hidden LED cove!
	for sz_sign: float in [-1.0, 1.0]:
		var kz := sz_sign * hd
		_sky_attic_suite_group.add_child(_make_box(Vector3(hw * 2.0, knee_h, 0.24), white_plaster, Vector3(0.0, knee_h * 0.5, kz)))
		_sky_attic_suite_group.add_child(_make_collider(Vector3(hw * 2.0, knee_h, 0.28), Vector3(0.0, knee_h * 0.5, kz), LAYER_WORLD | LAYER_WALL))
		_sky_attic_suite_group.add_child(_make_box(Vector3(hw * 2.0 - 0.3, knee_h - 0.14, 0.06), wainscoting_mat, Vector3(0.0, knee_h * 0.5 - 0.04, kz - sz_sign * 0.14)))
		_sky_attic_suite_group.add_child(_make_box(Vector3(hw * 2.0 - 0.5, 0.03, 0.05), warm_cove, Vector3(0.0, knee_h - 0.02, kz - sz_sign * 0.16)))

	# South Sloped Vaulted Ceiling (bright sunlit white plaster)
	var s_roof := _make_box(Vector3(hw * 2.0 + 0.4, 0.22, slope_len + 0.3), white_plaster, Vector3(0.0, (knee_h + peak_h) * 0.5, hd * 0.5))
	s_roof.rotation.x = slope_ang
	_sky_attic_suite_group.add_child(s_roof)
	var s_roof_col := _make_collider(Vector3(hw * 2.0 + 0.4, 0.24, slope_len + 0.3), Vector3(0.0, (knee_h + peak_h) * 0.5, hd * 0.5), LAYER_WORLD | LAYER_CEILING)
	s_roof_col.rotation.x = slope_ang
	_sky_attic_suite_group.add_child(s_roof_col)

	# North Sloped Vaulted Ceiling with DEEP RECESSED SKYLIGHT LIGHT-WELL (like User Image 4!)
	var n_roof_pivot := Node3D.new()
	n_roof_pivot.position = Vector3(0.0, (knee_h + peak_h) * 0.5, -hd * 0.5)
	n_roof_pivot.rotation.x = -slope_ang
	_sky_attic_suite_group.add_child(n_roof_pivot)

	var sky_w := 7.6
	var sky_h := 3.55
	var side_w := (hw * 2.0 - sky_w) * 0.5
	var top_bot_h := (slope_len - sky_h) * 0.5
	n_roof_pivot.add_child(_make_box(Vector3(side_w + 0.2, 0.26, slope_len + 0.3), white_plaster, Vector3(-(sky_w + side_w) * 0.5, 0.0, 0.0)))
	n_roof_pivot.add_child(_make_box(Vector3(side_w + 0.2, 0.26, slope_len + 0.3), white_plaster, Vector3((sky_w + side_w) * 0.5, 0.0, 0.0)))
	n_roof_pivot.add_child(_make_box(Vector3(sky_w + 0.1, 0.26, top_bot_h + 0.2), white_plaster, Vector3(0.0, 0.0, -(sky_h + top_bot_h) * 0.5)))
	n_roof_pivot.add_child(_make_box(Vector3(sky_w + 0.1, 0.26, top_bot_h + 0.2), white_plaster, Vector3(0.0, 0.0, (sky_h + top_bot_h) * 0.5)))
	# Deep beveled white plaster skylight light-well reveal (adds genuine architectural thickness!)
	n_roof_pivot.add_child(_make_box(Vector3(0.10, 0.42, sky_h + 0.14), white_plaster, Vector3(-sky_w * 0.5 - 0.04, 0.14, 0.0)))
	n_roof_pivot.add_child(_make_box(Vector3(0.10, 0.42, sky_h + 0.14), white_plaster, Vector3(sky_w * 0.5 + 0.04, 0.14, 0.0)))
	n_roof_pivot.add_child(_make_box(Vector3(sky_w + 0.14, 0.42, 0.10), white_plaster, Vector3(0.0, 0.14, -sky_h * 0.5 - 0.04)))
	n_roof_pivot.add_child(_make_box(Vector3(sky_w + 0.14, 0.42, 0.10), white_plaster, Vector3(0.0, 0.14, sky_h * 0.5 + 0.04)))
	# Rain-Reactive Sloped Skylight Glass recessed at the top of the light-well
	var skylight_glass := _make_box(Vector3(sky_w, 0.04, sky_h), _window_rain_mat, Vector3(0.0, 0.28, 0.0))
	skylight_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n_roof_pivot.add_child(skylight_glass)
	n_roof_pivot.add_child(_make_box(Vector3(sky_w + 0.14, 0.12, 0.09), dark_alu, Vector3(0.0, 0.26, -sky_h * 0.5)))
	n_roof_pivot.add_child(_make_box(Vector3(sky_w + 0.14, 0.12, 0.09), dark_alu, Vector3(0.0, 0.26, sky_h * 0.5)))
	for smx: float in [-sky_w * 0.5, -sky_w * 0.17, sky_w * 0.17, sky_w * 0.5]:
		n_roof_pivot.add_child(_make_box(Vector3(0.09, 0.12, sky_h + 0.09), dark_alu, Vector3(smx, 0.26, 0.0)))
	n_roof_pivot.add_child(_make_box(Vector3(sky_w, 0.07, 0.07), dark_alu, Vector3(0.0, 0.26, 0.0)))
	n_roof_pivot.add_child(_make_collider(Vector3(hw * 2.0 + 0.4, 0.24, slope_len + 0.3), Vector3.ZERO, LAYER_WORLD | LAYER_CEILING))

	# West Gable Wall (-X): Bright white plaster + Private Champagne-Brass Elevator Portal
	_sky_attic_suite_group.add_child(_make_box(Vector3(0.24, peak_h, hd * 2.0), white_plaster, Vector3(-hw, peak_h * 0.5, 0.0)))
	_sky_attic_suite_group.add_child(_make_collider(Vector3(0.28, peak_h, hd * 2.0), Vector3(-hw, peak_h * 0.5, 0.0), LAYER_WORLD | LAYER_WALL))
	_sky_attic_suite_group.add_child(_make_box(Vector3(0.10, 2.68, 2.25), marble_mat, Vector3(-hw + 0.16, 1.34, 0.0)))
	_sky_attic_suite_group.add_child(_make_box(Vector3(0.05, 2.34, 0.78), brass_mat, Vector3(-hw + 0.23, 1.17, -0.41)))
	_sky_attic_suite_group.add_child(_make_box(Vector3(0.05, 2.34, 0.78), brass_mat, Vector3(-hw + 0.23, 1.17, 0.41)))
	_sky_attic_suite_group.add_child(_make_box(Vector3(0.04, 0.11, 0.44), warm_cove, Vector3(-hw + 0.23, 2.50, 0.0)))

	# East Gable Wall (+X): Large Panoramic Gable Window + Built-in White Low Floating Media/Book Bench (Image 4!)
	_sky_attic_suite_group.add_child(_make_box(Vector3(0.24, 0.72, hd * 2.0), white_plaster, Vector3(hw, 0.36, 0.0)))
	_sky_attic_suite_group.add_child(_make_box(Vector3(0.24, peak_h, 1.55), white_plaster, Vector3(hw, peak_h * 0.5, -hd + 0.775)))
	_sky_attic_suite_group.add_child(_make_box(Vector3(0.24, peak_h, 1.55), white_plaster, Vector3(hw, peak_h * 0.5, hd - 0.775)))
	_sky_attic_suite_group.add_child(_make_box(Vector3(0.42, 0.10, hd * 2.0 - 2.8), marble_mat, Vector3(hw - 0.24, 0.42, 0.0)))
	var e_gable_glass := _make_box(Vector3(0.04, peak_h - 0.72, hd * 2.0 - 3.1), _window_rain_mat, Vector3(hw, 0.72 + (peak_h - 0.72) * 0.5, 0.0))
	e_gable_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky_attic_suite_group.add_child(e_gable_glass)
	for emz: float in [-hd + 1.55, -1.2, 1.2, hd - 1.55]:
		_sky_attic_suite_group.add_child(_make_box(Vector3(0.11, peak_h, 0.09), dark_alu, Vector3(hw, peak_h * 0.5, emz)))
	_sky_attic_suite_group.add_child(_make_collider(Vector3(0.24, peak_h, hd * 2.0), Vector3(hw, peak_h * 0.5, 0.0), LAYER_WORLD | LAYER_WALL))

	# Pre-Staged Image 4 Cozy Attic Suite (Tatami Bed under Skylight + Botanical Rug + Telescope + CC0 Lounge Chair!)
	var tatami_bp := CraftCatalog.get_by_id("cat_attic_tatami_bed")
	if not tatami_bp.is_empty():
		var bed_node := MeshBuilder.build_blueprint(tatami_bp, false)
		bed_node.position = Vector3(0.4, 0.0, -3.55)
		_sky_attic_suite_group.add_child(bed_node)
	var rug_bp := CraftCatalog.get_by_id("cat_attic_botanical_rug")
	if not rug_bp.is_empty():
		var rug_node := MeshBuilder.build_blueprint(rug_bp, false)
		rug_node.position = Vector3(0.4, 0.0, -0.6)
		_sky_attic_suite_group.add_child(rug_node)
	var scope_bp := CraftCatalog.get_by_id("cat_attic_telescope")
	if not scope_bp.is_empty():
		var scope_node := MeshBuilder.build_blueprint(scope_bp, false)
		scope_node.position = Vector3(3.6, 0.0, -1.6)
		scope_node.rotation.y = -0.55
		_sky_attic_suite_group.add_child(scope_node)
	_spawn_staged_glb(_sky_attic_suite_group, "res://assets/models/furniture/lounge_chair.glb", Vector3(-1.8, 0.02, 0.9), 35.0, 1.05)
	_spawn_staged_glb(_sky_attic_suite_group, "res://assets/models/furniture/coffee_table_round.glb", Vector3(-0.3, 0.02, 0.6), 0.0, 0.95)
	_spawn_staged_glb(_sky_attic_suite_group, "res://assets/models/furniture/potted_plant_monstera.glb", Vector3(5.2, 0.0, 3.2), -20.0, 1.05)

	# Built-in Designer Workbench inside Attic
	_attic_workbench_node = Node3D.new()
	_attic_workbench_node.name = "AtticWorkbench"
	_attic_workbench_node.position = Vector3(ATTIC_WORKBENCH_LOCAL_POS.x, 0.0, ATTIC_WORKBENCH_LOCAL_POS.z)
	_attic_workbench_node.add_child(_make_box(Vector3(0.72, 0.07, 1.35), marble_mat, Vector3(0.0, 0.86, 0.0)))
	_attic_workbench_node.add_child(_make_box(Vector3(0.62, 0.82, 1.24), dark_alu, Vector3(0.0, 0.41, 0.0)))
	_attic_workbench_node.add_child(_make_collider(Vector3(0.72, 0.90, 1.35), Vector3(0.0, 0.45, 0.0), LAYER_WORLD | LAYER_SURFACE))
	_sky_attic_suite_group.add_child(_attic_workbench_node)

	var attic_blocker := GPUParticlesCollisionBox3D.new()
	attic_blocker.size = Vector3(hw * 2.0 + 2.0, 1.4, hd * 2.0 + 2.0)
	attic_blocker.position = Vector3(0.0, peak_h + 0.5, 0.0)
	_sky_attic_suite_group.add_child(attic_blocker)

	# Bright, sunlit House-Flipper Attic Lighting (skylight fill + warm indirect ridge lights)
	for lp: Vector3 in [
		Vector3(-2.8, peak_h - 1.0, 0.0),
		Vector3(2.8, peak_h - 1.0, 0.0),
		Vector3(0.0, 2.3, -2.6),
		Vector3(0.0, 2.3, 2.6),
	]:
		var pl := OmniLight3D.new()
		pl.light_color = Color.hex(0xfffaf0ff)
		pl.light_energy = 3.8
		pl.omni_range = 14.5
		pl.omni_attenuation = 1.15
		pl.position = lp
		_sky_attic_suite_group.add_child(pl)
		_penthouse_lights.append(pl)

	add_child(_sky_attic_suite_group)


func _load_skyline_tex(path: String) -> Texture2D:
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


func _add_downlight(parent: Node3D, pos: Vector3, trim_mat: Material, glow_mat: Material) -> void:
	var bezel := CylinderMesh.new()
	bezel.top_radius = 0.095
	bezel.bottom_radius = 0.095
	bezel.height = 0.025
	bezel.radial_segments = 14
	var bmi := MeshInstance3D.new()
	bmi.mesh = bezel
	bmi.material_override = trim_mat
	bmi.position = pos
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bmi)

	var disc := CylinderMesh.new()
	disc.top_radius = 0.072
	disc.bottom_radius = 0.072
	disc.height = 0.015
	disc.radial_segments = 14
	var dmi := MeshInstance3D.new()
	dmi.mesh = disc
	dmi.material_override = glow_mat
	dmi.position = pos + Vector3(0.0, -0.008, 0.0)
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(dmi)


func _add_curtain_pair(parent: Node3D, center_pos: Vector3, span_w: float, height: float, rot_y: float, fabric_mat: Material, rod_mat: Material) -> void:
	var grp := Node3D.new()
	grp.position = center_pos
	grp.rotation.y = rot_y
	# Recessed curtain rod
	grp.add_child(_make_box(Vector3(span_w, 0.035, 0.035), rod_mat, Vector3(0.0, height - 0.05, 0.0)))
	# Soft pleated linen drapery panels framing left & right edges of the panoramic window
	for side: float in [-1.0, 1.0]:
		var base_x := side * (span_w * 0.5 - 0.55)
		for pleat in range(4):
			var px := base_x + float(pleat - 1.5) * 0.22
			var pz := sin(float(pleat) * 1.4) * 0.04
			var panel := _make_box(Vector3(0.24, height - 0.12, 0.07), fabric_mat, Vector3(px, height * 0.5 - 0.04, pz))
			panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grp.add_child(panel)
	parent.add_child(grp)


func _spawn_staged_glb(parent: Node3D, glb_path: String, local_pos: Vector3, yaw_deg: float, scale_factor: float = 1.0) -> void:
	if OS.has_feature("web") or not ResourceLoader.exists(glb_path):
		return
	var res := load(glb_path)
	if not (res is PackedScene):
		return
	var inst := (res as PackedScene).instantiate()
	if not (inst is Node3D):
		return
	var wrapper := Node3D.new()
	wrapper.position = local_pos
	wrapper.rotation_degrees.y = yaw_deg
	var node3d := inst as Node3D
	node3d.scale = Vector3.ONE * scale_factor
	wrapper.add_child(node3d)
	# Align lowest mesh vertex cleanly to y = 0 inside wrapper
	var aabb := _compute_staged_aabb(node3d)
	if aabb.size != Vector3.ZERO:
		node3d.position.y -= aabb.position.y
	parent.add_child(wrapper)


func _compute_staged_aabb(root: Node3D) -> AABB:
	var has_any := false
	var combined := AABB()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var la := mi.mesh.get_aabb()
				var xf := Transform3D.IDENTITY
				var p: Node = mi
				while p != null and p != root:
					if p is Node3D:
						xf = (p as Node3D).transform * xf
					p = p.get_parent()
				xf = root.transform * xf
				var corners: Array[Vector3] = [
					la.position,
					la.position + Vector3(la.size.x, 0, 0),
					la.position + Vector3(0, la.size.y, 0),
					la.position + Vector3(0, 0, la.size.z),
					la.position + Vector3(la.size.x, la.size.y, 0),
					la.position + Vector3(la.size.x, 0, la.size.z),
					la.position + Vector3(0, la.size.y, la.size.z),
					la.position + la.size,
				]
				for c: Vector3 in corners:
					var wc := xf * c
					if not has_any:
						combined = AABB(wc, Vector3.ZERO)
						has_any = true
					else:
						combined = combined.expand(wc)
		for child in cur.get_children():
			stack.append(child)
	return combined


func _create_penthouse_skyline_mat(
	tint: Color,
	uv_scale: float,
	lit_chance: float,
	seed_off: float,
	facade_style: int = 0,
	albedo_key: String = "brushed_metal"
) -> ShaderMaterial:
	var bundle := ProceduralTextures.get_bundle()
	var sm := ShaderMaterial.new()
	sm.shader = CITY_BUILDING_SHADER
	var base_key := albedo_key if bundle.has(albedo_key) else "concrete"
	sm.set_shader_parameter("u_albedo_tex", bundle[base_key])
	var nor_key := base_key + "_normal"
	sm.set_shader_parameter("u_normal_tex", bundle.get(nor_key, bundle["concrete_normal"]))
	var rough_key := base_key + "_rough"
	sm.set_shader_parameter("u_rough_tex", bundle.get(rough_key, bundle.get("concrete_rough", bundle["concrete"])))
	sm.set_shader_parameter("u_facade_style", facade_style)
	sm.set_shader_parameter("u_wall_tint", tint)
	sm.set_shader_parameter("u_uv_scale", uv_scale)
	sm.set_shader_parameter("u_floor_height", 3.15)
	sm.set_shader_parameter("u_bay_width", 2.15)
	sm.set_shader_parameter("u_win_width_ratio", 0.86 if facade_style < 2 else 0.58)
	sm.set_shader_parameter("u_win_height_ratio", 0.78 if facade_style < 2 else 0.60)
	sm.set_shader_parameter("u_lit_chance", lit_chance)
	sm.set_shader_parameter("u_night_factor", 0.85)
	sm.set_shader_parameter("u_rain_intensity", 0.25)
	sm.set_shader_parameter("u_seed_offset", seed_off)
	_penthouse_skyline_mats.append(sm)
	return sm


func _build_expansions() -> void:
	_build_expansion_lakeside_deck()
	_build_expansion_sunroom()
	_build_expansion_yard_fence()
	_build_expansion_string_lights()
	_build_expansion_modern_garage()
	_build_expansion_modern_garden()
	_build_expansion_indoor_spa_pool()


func _build_expansion_lakeside_deck() -> void:
	var grp := Node3D.new()
	grp.name = "ExpansionLakesideDeck"

	var plank_mat := ProceduralTextures.make_material(
		"wood_floor", Color.hex(0xdcb892ff), 0.82, 0.0, Vector3.ONE * 0.48, "wood_floor_normal", 0.55, true
	)
	var post_mat := ProceduralTextures.make_material(
		"bark", Color.hex(0x7d5837ff), 0.86, 0.0, Vector3.ONE * 0.48, "bark_normal", 0.55, true
	)
	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.albedo_color = Color.hex(0xfff1c9ff)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color.hex(0xffb85cff)
	lantern_mat.emission_energy_multiplier = 2.0

	# Deck floor extending toward lake/stream (-Z)
	var deck_size := Vector3(HALF_W * 2.0, 0.14, 2.45)
	var deck_pos := Vector3(0.0, FLOOR_Y - 0.07, -HALF_D - 1.25)
	grp.add_child(_part("Deck", plank_mat, deck_pos))
	grp.add_child(_make_collider(deck_size, deck_pos, LAYER_WORLD | LAYER_FLOOR))

	# Support pilings into shoreline
	for px: float in [-3.0, -1.0, 1.0, 3.0]:
		grp.add_child(_joinery(Vector3(0.18, 1.45, 0.18), post_mat, Vector3(px, FLOOR_Y - 0.78, -HALF_D - 2.32)))

	# North & east railings (west side has open steps to yard)
	for rx: float in [-3.1, -1.55, 0.0, 1.55, 3.1]:
		grp.add_child(_joinery(Vector3(0.11, 0.92, 0.11), post_mat, Vector3(rx, FLOOR_Y + 0.46, -HALF_D - 2.42)))
	grp.add_child(_joinery(Vector3(6.36, 0.08, 0.12), plank_mat, Vector3(0.0, FLOOR_Y + 0.90, -HALF_D - 2.42)))
	grp.add_child(_joinery(Vector3(6.36, 0.06, 0.08), post_mat, Vector3(0.0, FLOOR_Y + 0.48, -HALF_D - 2.42)))
	grp.add_child(_make_collider(Vector3(6.36, 0.95, 0.16), Vector3(0.0, FLOOR_Y + 0.48, -HALF_D - 2.42), LAYER_WORLD))

	# East side railing
	grp.add_child(_joinery(Vector3(0.12, 0.08, 2.45), plank_mat, Vector3(3.12, FLOOR_Y + 0.90, -HALF_D - 1.22)))
	grp.add_child(_joinery(Vector3(0.08, 0.06, 2.45), post_mat, Vector3(3.12, FLOOR_Y + 0.48, -HALF_D - 1.22)))

	# West side access steps down to ground + smooth ramp collider
	var step1 := Vector3(0.68, 0.18, 1.65)
	var step1_pos := Vector3(-HALF_W - 0.34, 0.09, -HALF_D - 1.15)
	grp.add_child(_joinery(step1, plank_mat, step1_pos))
	grp.add_child(_make_ramp_collider(1.65, 1.25, -0.04, FLOOR_Y, Vector3(-HALF_W - 0.46, 0.0, -HALF_D - 1.15), -PI * 0.5))

	# Cozy deck corner lantern
	grp.add_child(_joinery(Vector3(0.14, 0.20, 0.14), lantern_mat, Vector3(3.10, FLOOR_Y + 1.04, -HALF_D - 2.42)))
	var d_light := OmniLight3D.new()
	d_light.light_color = Color.hex(0xffbf70ff)
	d_light.light_energy = 1.6
	d_light.omni_range = 9.0
	d_light.omni_attenuation = 1.45
	d_light.position = Vector3(3.05, FLOOR_Y + 1.18, -HALF_D - 2.32)
	grp.add_child(d_light)
	_expansion_lights.append(d_light)

	add_child(grp)
	_expansion_groups["lakeside_deck"] = grp


func _build_expansion_sunroom() -> void:
	var grp := Node3D.new()
	grp.name = "ExpansionSunroom"

	var floor_mat := ProceduralTextures.make_material(
		"wood_floor", Color.hex(0xe4cfb6ff), 0.80, 0.0, Vector3.ONE * 0.48, "wood_floor_normal", 0.55, true
	)
	var frame_mat := ProceduralTextures.make_material("wood_planks", Color.WHITE, 0.78, 0.0, Vector3.ONE * 0.5, "wood_planks_normal", 0.7, true)
	frame_mat.albedo_color = Color.hex(0x6e4e33ff)
	frame_mat.roughness = 0.78

	var sr_x := HALF_W + 1.32
	var sr_w := 2.60
	var sr_d := 4.00
	var sr_h := 2.55

	# Floor platform & walkable/placement collider
	var fl_size := Vector3(sr_w, 0.14, sr_d)
	var fl_pos := Vector3(sr_x, FLOOR_Y - 0.07, 0.0)
	grp.add_child(_joinery(fl_size, floor_mat, fl_pos))
	grp.add_child(_make_collider(fl_size, fl_pos, LAYER_WORLD | LAYER_FLOOR))

	# Stone base beneath sunroom
	var stone_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0xd6d2caff), 0.92, 0.0, Vector3(1.5, 1.0, 2.0)
	)
	grp.add_child(_part("Masonry", stone_mat, Vector3(sr_x, FLOOR_Y * 0.5 - 0.06, 0.0), Vector3(sr_w + 0.16, FLOOR_Y, sr_d + 0.16)))

	# South entry step so player can walk in smoothly from front yard
	var step_size := Vector3(1.55, 0.18, 0.64)
	var step_pos := Vector3(sr_x, 0.09, sr_d * 0.5 + 0.32)
	grp.add_child(_joinery(step_size, floor_mat, step_pos))
	grp.add_child(_make_ramp_collider(1.55, 1.25, -0.04, FLOOR_Y, Vector3(sr_x, 0.0, sr_d * 0.5 + 0.46), 0.0))

	# Outer corner timber posts
	for pz: float in [-2.0, 0.0, 2.0]:
		grp.add_child(_joinery(Vector3(0.14, sr_h, 0.14), frame_mat, Vector3(HALF_W + sr_w, FLOOR_Y + sr_h * 0.5, pz)))
	grp.add_child(_joinery(Vector3(0.14, 0.14, sr_d + 0.16), frame_mat, Vector3(HALF_W + sr_w, FLOOR_Y + sr_h, 0.0)))
	# Keep the high edge below the gutter and the low edge on the outer plate.
	var pitch := -0.055
	var roof_y := FLOOR_Y + sr_h + 0.155
	for z: float in [-2.0, 0.0, 2.0]:
		var rafter := _joinery(Vector3(sr_w, 0.12, 0.12), frame_mat, Vector3(sr_x, roof_y - 0.075, z))
		rafter.rotation.z = pitch
		grp.add_child(rafter)

	# Rain-reactive glass walls (East & North) + sloped skylight roof
	var east_glass := _joinery(Vector3(0.04, sr_h - 0.12, sr_d - 0.16), _window_rain_mat, Vector3(HALF_W + sr_w, FLOOR_Y + sr_h * 0.5, 0.0))
	east_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(east_glass)
	grp.add_child(_make_collider(Vector3(0.14, sr_h, sr_d), Vector3(HALF_W + sr_w, FLOOR_Y + sr_h * 0.5, 0.0), LAYER_WORLD | LAYER_WALL))

	var north_glass := _joinery(Vector3(sr_w - 0.16, sr_h - 0.12, 0.04), _window_rain_mat, Vector3(sr_x, FLOOR_Y + sr_h * 0.5, -2.0))
	north_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(north_glass)
	grp.add_child(_make_collider(Vector3(sr_w, sr_h, 0.14), Vector3(sr_x, FLOOR_Y + sr_h * 0.5, -2.0), LAYER_WORLD))

	var roof_glass := _part("Pane", _glazing, Vector3(sr_x, roof_y, 0), Vector3(sr_w + 0.26, sr_d + 0.2, 0.05))
	roof_glass.rotation.x = PI * 0.5
	roof_glass.rotate(Vector3.BACK, pitch)
	roof_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(roof_glass)

	# Warm sunroom pendant light
	grp.add_child(_joinery(Vector3(0.018, 0.21, 0.018), frame_mat, Vector3(sr_x, roof_y - 0.207, 0)))
	grp.add_child(_joinery(Vector3(0.09, 0.065, 0.09), frame_mat, Vector3(sr_x, roof_y - 0.255, 0)))
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color.hex(0xfff0c8ff)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color.hex(0xffb858ff)
	bulb_mat.emission_energy_multiplier = 2.0
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.075
	bulb_mesh.height = 0.15
	var bulb := MeshInstance3D.new()
	bulb.mesh = bulb_mesh
	bulb.material_override = bulb_mat
	bulb.position = Vector3(sr_x, FLOOR_Y + sr_h - 0.18, 0.0)
	grp.add_child(bulb)

	var sr_light := OmniLight3D.new()
	sr_light.light_color = Color.hex(0xffc070ff)
	sr_light.light_energy = 1.8
	sr_light.omni_range = 9.5
	sr_light.omni_attenuation = 1.4
	sr_light.position = Vector3(sr_x, FLOOR_Y + sr_h - 0.28, 0.0)
	grp.add_child(sr_light)
	_expansion_lights.append(sr_light)

	add_child(grp)
	_expansion_groups["sunroom"] = grp


func _build_expansion_yard_fence() -> void:
	var grp := Node3D.new()
	grp.name = "ExpansionYardFence"

	var post_mat := ProceduralTextures.make_material(
		"bark", Color.hex(0x7c5838ff), 0.88, 0.0, Vector3.ONE * 0.48, "bark_normal", 0.55, true
	)
	var rail_mat := ProceduralTextures.make_material(
		"wood_planks", Color.hex(0xb88f64ff), 0.84, 0.0, Vector3(2.0, 1.0, 1.0)
	)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color.hex(0xfff2ccff)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color.hex(0xffb95cff)
	lamp_mat.emission_energy_multiplier = 2.2

	# South fence (left and right of 2.4m entrance arch at x = 0, z = 5.4)
	var south_z := 5.4
	for px: float in [-6.4, -4.6, -2.8, -1.25, 1.25, 2.8, 4.6, 6.2]:
		var h := 2.35 if absf(px) < 1.3 else 1.05
		grp.add_child(_joinery(Vector3(0.14, h, 0.14), post_mat, Vector3(px, h * 0.5, south_z)))

	# Entrance timber arch beam + two warm gate lanterns
	grp.add_child(_part("Arch", post_mat, Vector3(0.0, 2.38, south_z)))
	for lx: float in [-1.25, 1.25]:
		grp.add_child(_joinery(Vector3(0.16, 0.22, 0.16), lamp_mat, Vector3(lx, 2.52, south_z)))
		var g_light := OmniLight3D.new()
		g_light.light_color = Color.hex(0xffbc68ff)
		g_light.light_energy = 1.6
		g_light.omni_range = 8.5
		g_light.omni_attenuation = 1.5
		g_light.position = Vector3(lx, 2.58, south_z + 0.1)
		grp.add_child(g_light)
		_expansion_lights.append(g_light)

	# South fence horizontal rails + colliders
	grp.add_child(_joinery(Vector3(5.15, 0.09, 0.07), rail_mat, Vector3(-3.82, 0.82, south_z)))
	grp.add_child(_joinery(Vector3(5.15, 0.09, 0.07), rail_mat, Vector3(-3.82, 0.42, south_z)))
	grp.add_child(_make_collider(Vector3(5.15, 1.0, 0.18), Vector3(-3.82, 0.5, south_z), LAYER_WORLD))

	grp.add_child(_joinery(Vector3(4.95, 0.09, 0.07), rail_mat, Vector3(3.72, 0.82, south_z)))
	grp.add_child(_joinery(Vector3(4.95, 0.09, 0.07), rail_mat, Vector3(3.72, 0.42, south_z)))
	grp.add_child(_make_collider(Vector3(4.95, 1.0, 0.18), Vector3(3.72, 0.5, south_z), LAYER_WORLD))

	# West yard fence enclosing campfire area
	var west_x := -6.4
	for pz: float in [-1.2, 0.4, 2.0, 3.7]:
		grp.add_child(_joinery(Vector3(0.14, 1.05, 0.14), post_mat, Vector3(west_x, 0.525, pz)))
	grp.add_child(_joinery(Vector3(0.07, 0.09, 6.6), rail_mat, Vector3(west_x, 0.82, 2.1)))
	grp.add_child(_joinery(Vector3(0.07, 0.09, 6.6), rail_mat, Vector3(west_x, 0.42, 2.1)))
	grp.add_child(_make_collider(Vector3(0.18, 1.0, 6.6), Vector3(west_x, 0.5, 2.1), LAYER_WORLD))

	add_child(grp)
	_expansion_groups["yard_fence"] = grp


func _build_expansion_string_lights() -> void:
	var grp := Node3D.new()
	grp.name = "ExpansionStringLights"

	var wire_mat := StandardMaterial3D.new()
	wire_mat.albedo_color = Color.hex(0x282624ff)
	wire_mat.roughness = 0.7

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color.hex(0xfff4d2ff)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color.hex(0xffbe5cff)
	bulb_mat.emission_energy_multiplier = 2.6
	bulb_mat.roughness = 0.2

	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.055
	bulb_mesh.height = 0.11

	# Front eaves string lights
	grp.add_child(_make_box(Vector3(HALF_W * 2.0 + 0.4, 0.02, 0.02), wire_mat, Vector3(0.0, FLOOR_Y + WALL_H - 0.14, HALF_D + 0.32)))
	for i in range(9):
		var t := float(i) / 8.0
		var bx := lerpf(-HALF_W - 0.1, HALF_W + 0.1, t)
		var sag := sin(t * PI) * 0.18
		var bulb := MeshInstance3D.new()
		bulb.mesh = bulb_mesh
		bulb.material_override = bulb_mat
		bulb.position = Vector3(bx, FLOOR_Y + WALL_H - 0.22 - sag, HALF_D + 0.32)
		grp.add_child(bulb)

	# Warm string light fill OmniLight3D
	var sl := OmniLight3D.new()
	sl.light_color = Color.hex(0xffc26eff)
	sl.light_energy = 1.6
	sl.omni_range = 10.0
	sl.omni_attenuation = 1.4
	sl.position = Vector3(0.0, FLOOR_Y + WALL_H - 0.35, HALF_D + 0.75)
	grp.add_child(sl)
	_expansion_lights.append(sl)

	# Flanking porch wooden flower boxes with evergreen bushes
	var box_mat := ProceduralTextures.make_material("wood_planks", Color.hex(0x8d6340ff), 0.84, 0.0, Vector3(1.5, 1.5, 1.5))
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color.hex(0x4c7c4dff)
	leaf_mat.roughness = 0.9
	var flower_mat := StandardMaterial3D.new()
	flower_mat.albedo_color = Color.hex(0xf4b96eff)
	flower_mat.roughness = 0.75

	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 0.24
	bush_mesh.height = 0.36
	var blossom_mesh := SphereMesh.new()
	blossom_mesh.radius = 0.055
	blossom_mesh.height = 0.11

	for fx: float in [-1.55, 1.55]:
		var fz := HALF_D + 0.56
		grp.add_child(_make_box(Vector3(0.88, 0.34, 0.38), box_mat, Vector3(fx, 0.17, fz)))
		for ox: float in [-0.24, 0.0, 0.24]:
			var bush := MeshInstance3D.new()
			bush.mesh = bush_mesh
			bush.material_override = leaf_mat
			bush.position = Vector3(fx + ox, 0.42, fz)
			grp.add_child(bush)
			var fl := MeshInstance3D.new()
			fl.mesh = blossom_mesh
			fl.material_override = flower_mat
			fl.position = Vector3(fx + ox + 0.05, 0.54, fz + 0.08)
			grp.add_child(fl)

	add_child(grp)
	_expansion_groups["string_lights"] = grp


func _build_expansion_modern_garage() -> void:
	var grp := Node3D.new()
	grp.name = "ExpansionModernGarage"

	var concrete_mat := ProceduralTextures.make_material(
		"concrete", Color.hex(0xb8bec6ff), 0.78, 0.05, Vector3(0.55, 0.55, 0.55), "concrete_normal", 0.65, true, "concrete_rough"
	)
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color.hex(0x1f242bff)
	steel_mat.roughness = 0.36
	steel_mat.metallic = 0.74

	var plaster_mat := ProceduralTextures.make_material(
		"plaster", Color.hex(0xe2e0dcff), 0.80, 0.0, Vector3(0.5, 0.5, 0.5), "plaster_normal", 0.45, true, "plaster_rough"
	)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color.hex(0xfff5dcff)
	led_mat.emission_enabled = true
	led_mat.emission = Color.hex(0xffe0a8ff)
	led_mat.emission_energy_multiplier = 2.4

	# Garage located on the West side (x in [-8.2, -3.8], z in [-2.8, 1.4])
	var gx := -6.0
	var gz := -0.7
	var gw := 4.4
	var gd := 4.2
	var gh := 2.75

	# Concrete slab floor + walkable/placement collider
	var floor_pos := Vector3(gx, 0.08, gz)
	grp.add_child(_make_box(Vector3(gw, 0.16, gd), concrete_mat, floor_pos))
	grp.add_child(_make_collider(Vector3(gw, 0.16, gd), floor_pos, LAYER_WORLD | LAYER_FLOOR))
	# Approach driveway apron in front (+Z)
	grp.add_child(_make_box(Vector3(gw - 0.3, 0.08, 1.8), concrete_mat, Vector3(gx, 0.04, gz + gd * 0.5 + 0.9)))

	# Flat modern roof + west/north plaster walls + steel columns
	grp.add_child(_make_box(Vector3(gw + 0.4, 0.22, gd + 0.5), steel_mat, Vector3(gx, gh + 0.11, gz)))
	grp.add_child(_make_box(Vector3(0.18, gh, gd), plaster_mat, Vector3(gx - gw * 0.5, gh * 0.5, gz)))
	grp.add_child(_make_collider(Vector3(0.22, gh, gd), Vector3(gx - gw * 0.5, gh * 0.5, gz), LAYER_WORLD | LAYER_WALL))
	grp.add_child(_make_box(Vector3(gw, gh, 0.18), plaster_mat, Vector3(gx, gh * 0.5, gz - gd * 0.5)))
	grp.add_child(_make_collider(Vector3(gw, gh, 0.22), Vector3(gx, gh * 0.5, gz - gd * 0.5), LAYER_WORLD | LAYER_WALL))

	# Front glass-paneled modern overhead door header & corner steel posts
	grp.add_child(_make_box(Vector3(0.16, gh, 0.16), steel_mat, Vector3(gx + gw * 0.5, gh * 0.5, gz + gd * 0.5)))
	grp.add_child(_make_box(Vector3(0.16, gh, 0.16), steel_mat, Vector3(gx + gw * 0.5, gh * 0.5, gz - gd * 0.5)))
	grp.add_child(_make_box(Vector3(gw, 0.42, 0.16), steel_mat, Vector3(gx, gh - 0.21, gz + gd * 0.5)))

	# Overhead warm LED ceiling strip + light
	grp.add_child(_make_box(Vector3(2.8, 0.04, 0.12), led_mat, Vector3(gx, gh - 0.04, gz)))
	var g_light := OmniLight3D.new()
	g_light.light_color = Color.hex(0xffe6b8ff)
	g_light.light_energy = 1.9
	g_light.omni_range = 8.5
	g_light.omni_attenuation = 1.5
	g_light.position = Vector3(gx, gh - 0.25, gz)
	grp.add_child(g_light)
	_expansion_lights.append(g_light)

	# Stylized modern luxury metallic coupe parked inside!
	var car_root := Node3D.new()
	car_root.position = Vector3(gx, 0.16, gz - 0.15)
	var paint_mat := StandardMaterial3D.new()
	paint_mat.albedo_color = Color.hex(0x283848ff)
	paint_mat.roughness = 0.20
	paint_mat.metallic = 0.82
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.12, 0.18, 0.24, 0.82)
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.45
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color.hex(0x181a1dff)
	tire_mat.roughness = 0.85
	var headlight_mat := StandardMaterial3D.new()
	headlight_mat.albedo_color = Color.hex(0xfff6e0ff)
	headlight_mat.emission_enabled = true
	headlight_mat.emission = Color.hex(0xffeec4ff)
	headlight_mat.emission_energy_multiplier = 2.6
	var taillight_mat := StandardMaterial3D.new()
	taillight_mat.albedo_color = Color.hex(0xff3838ff)
	taillight_mat.emission_enabled = true
	taillight_mat.emission = Color.hex(0xff2424ff)
	taillight_mat.emission_energy_multiplier = 2.4

	# Car lower body & sleek fastback cabin
	car_root.add_child(_make_box(Vector3(1.86, 0.56, 3.35), paint_mat, Vector3(0.0, 0.48, 0.0)))
	car_root.add_child(_make_box(Vector3(1.58, 0.46, 1.72), paint_mat, Vector3(0.0, 0.96, -0.18)))
	car_root.add_child(_make_box(Vector3(1.52, 0.36, 1.56), glass_mat, Vector3(0.0, 0.95, -0.16)))
	# Headlights (+Z front) & Taillight bar (-Z rear)
	car_root.add_child(_make_box(Vector3(0.42, 0.11, 0.06), headlight_mat, Vector3(-0.62, 0.56, 1.67)))
	car_root.add_child(_make_box(Vector3(0.42, 0.11, 0.06), headlight_mat, Vector3(0.62, 0.56, 1.67)))
	car_root.add_child(_make_box(Vector3(1.64, 0.08, 0.05), taillight_mat, Vector3(0.0, 0.58, -1.67)))
	# 4 Wheels
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.31
	wheel_mesh.bottom_radius = 0.31
	wheel_mesh.height = 0.22
	wheel_mesh.radial_segments = 16
	for wp: Vector3 in [
		Vector3(-0.92, 0.31, 1.05),
		Vector3(0.92, 0.31, 1.05),
		Vector3(-0.92, 0.31, -1.05),
		Vector3(0.92, 0.31, -1.05),
	]:
		var wm := MeshInstance3D.new()
		wm.mesh = wheel_mesh
		wm.material_override = tire_mat
		wm.position = wp
		wm.rotation.z = PI * 0.5
		car_root.add_child(wm)
	car_root.add_child(_make_collider(Vector3(1.9, 1.25, 3.4), Vector3(0.0, 0.65, 0.0), LAYER_WORLD))
	grp.add_child(car_root)

	add_child(grp)
	_expansion_groups["modern_garage"] = grp


func _build_expansion_modern_garden() -> void:
	var grp := Node3D.new()
	grp.name = "ExpansionModernGarden"

	var stone_mat := ProceduralTextures.make_material(
		"concrete", Color.hex(0xd0cec8ff), 0.76, 0.02, Vector3(0.6, 0.6, 0.6), "concrete_normal", 0.55, true
	)
	var dark_slate := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0x525860ff), 0.82, 0.04, Vector3(0.7, 0.7, 0.7), "stone_wall_normal", 0.65, true
	)
	var hedge_mat := StandardMaterial3D.new()
	hedge_mat.albedo_color = Color.hex(0x3a643eff)
	hedge_mat.roughness = 0.88

	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.14, 0.42, 0.54, 0.82)
	water_mat.roughness = 0.06
	water_mat.metallic = 0.25
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var bollard_mat := StandardMaterial3D.new()
	bollard_mat.albedo_color = Color.hex(0x23272eff)
	bollard_mat.roughness = 0.42
	bollard_mat.metallic = 0.7

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color.hex(0xfff2ccff)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color.hex(0xffc066ff)
	glow_mat.emission_energy_multiplier = 2.6

	# South-East architectural garden courtyard (x in [2.2, 7.6], z in [3.2, 7.4])
	# Stepping stone path from front steps into garden
	for i in range(6):
		var sx := 2.0 + float(i) * 0.92
		var sz := 3.6 + sin(float(i) * 0.6) * 0.35
		grp.add_child(_make_box(Vector3(0.72, 0.06, 0.52), stone_mat, Vector3(sx, 0.03, sz)))

	# Reflective Zen/Modern Garden Water Basin
	var basin_pos := Vector3(5.2, 0.18, 5.4)
	grp.add_child(_make_box(Vector3(2.8, 0.36, 2.0), dark_slate, basin_pos))
	grp.add_child(_make_box(Vector3(2.5, 0.06, 1.7), water_mat, Vector3(5.2, 0.34, 5.4)))
	grp.add_child(_make_collider(Vector3(2.8, 0.36, 2.0), basin_pos, LAYER_WORLD))

	# Architectural clipped hedge planters around garden perimeter
	for hp: Vector4 in [
		Vector4(3.2, 0.32, 6.9, 2.2),
		Vector4(6.9, 0.32, 5.4, 2.6),
		Vector4(5.4, 0.32, 3.0, 2.2),
	]:
		var is_ns := hp.x > 6.5
		var box_sz := Vector3(0.62, 0.36, hp.w) if is_ns else Vector3(hp.w, 0.36, 0.62)
		var hedge_sz := Vector3(0.52, 0.58, hp.w - 0.14) if is_ns else Vector3(hp.w - 0.14, 0.58, 0.52)
		grp.add_child(_make_box(box_sz, stone_mat, Vector3(hp.x, 0.18, hp.z)))
		grp.add_child(_make_box(hedge_sz, hedge_mat, Vector3(hp.x, 0.62, hp.z)))
		grp.add_child(_make_collider(box_sz + Vector3(0.0, 0.55, 0.0), Vector3(hp.x, 0.45, hp.z), LAYER_WORLD))

	# Modern wooden/stone garden bench facing the water basin
	var wood_mat := ProceduralTextures.make_material("wood_planks", Color.hex(0xb88d62ff), 0.78, 0.0, Vector3(1.2, 1.2, 1.2))
	grp.add_child(_make_box(Vector3(1.55, 0.10, 0.46), wood_mat, Vector3(3.1, 0.44, 5.4)))
	grp.add_child(_make_box(Vector3(0.14, 0.42, 0.42), dark_slate, Vector3(2.52, 0.21, 5.4)))
	grp.add_child(_make_box(Vector3(0.14, 0.42, 0.42), dark_slate, Vector3(3.68, 0.21, 5.4)))

	# 3 Warm architectural bollard path lights
	for bp: Vector3 in [Vector3(2.4, 0.0, 4.1), Vector3(4.8, 0.0, 4.1), Vector3(6.4, 0.0, 6.7)]:
		grp.add_child(_make_box(Vector3(0.12, 0.62, 0.12), bollard_mat, bp + Vector3(0.0, 0.31, 0.0)))
		grp.add_child(_make_box(Vector3(0.13, 0.14, 0.13), glow_mat, bp + Vector3(0.0, 0.56, 0.0)))

	var garden_light := OmniLight3D.new()
	garden_light.light_color = Color.hex(0xffc675ff)
	garden_light.light_energy = 1.6
	garden_light.omni_range = 10.0
	garden_light.omni_attenuation = 1.5
	garden_light.position = Vector3(4.8, 1.2, 5.2)
	grp.add_child(garden_light)
	_expansion_lights.append(garden_light)

	add_child(grp)
	_expansion_groups["modern_garden"] = grp


func _build_expansion_indoor_spa_pool() -> void:
	var grp := Node3D.new()
	grp.name = "ExpansionIndoorSpaPool"

	# Inspired directly by Image 2: indoor luxury heated spa pool + elevated hot tub + panoramic view window!
	var tile_mat := ProceduralTextures.make_material(
		"tiles", Color.hex(0xdce2e8ff), 0.42, 0.04, Vector3(0.85, 0.85, 0.85), "tiles_normal", 0.55, true, "tiles_rough"
	)
	var marble_mat := ProceduralTextures.make_material(
		"marble", Color.hex(0xf0eeeaff), 0.26, 0.05, Vector3(0.55, 0.55, 0.55), "marble_normal", 0.42, true, "marble_rough"
	)
	var plaster_mat := ProceduralTextures.make_material(
		"plaster", Color.hex(0xf2f0ecff), 0.78, 0.0, Vector3(0.6, 0.6, 0.6), "plaster_normal", 0.42, true
	)
	var ceil_slats := ProceduralTextures.make_material(
		"wood_planks", Color.hex(0x9a9c9eff), 0.74, 0.0, Vector3(0.7, 0.7, 0.7), "wood_planks_normal", 0.5, true
	)
	var black_frame := StandardMaterial3D.new()
	black_frame.albedo_color = Color.hex(0x20242aff)
	black_frame.roughness = 0.36
	black_frame.metallic = 0.7

	var pool_water := StandardMaterial3D.new()
	pool_water.albedo_color = Color(0.12, 0.52, 0.76, 0.82)
	pool_water.roughness = 0.05
	pool_water.metallic = 0.15
	pool_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_water.emission_enabled = true
	pool_water.emission = Color.hex(0x186694ff)
	pool_water.emission_energy_multiplier = 0.55

	# Located at North-East wing: x in [3.6, 8.4], z in [-6.5, -2.2]
	var sx := 6.0
	var sz := -4.35
	var sw := 4.8
	var sd := 4.3
	var sh := 2.85

	# Tiled spa floor deck + collider
	var floor_pos := Vector3(sx, FLOOR_Y - 0.07, sz)
	grp.add_child(_make_box(Vector3(sw, 0.14, sd), tile_mat, floor_pos))
	grp.add_child(_make_collider(Vector3(sw, 0.14, sd), floor_pos, LAYER_WORLD | LAYER_FLOOR))
	# Stone foundation skirt down to ground
	grp.add_child(_make_box(Vector3(sw + 0.16, FLOOR_Y, sd + 0.16), marble_mat, Vector3(sx, FLOOR_Y * 0.5 - 0.06, sz)))

	# South entry steps from yard/sunroom side
	grp.add_child(_make_box(Vector3(1.6, 0.18, 0.56), marble_mat, Vector3(sx - 1.1, 0.09, sz + sd * 0.5 + 0.28)))
	grp.add_child(_make_ramp_collider(1.6, 1.2, -0.04, FLOOR_Y, Vector3(sx - 1.1, 0.0, sz + sd * 0.5 + 0.42), 0.0))

	# Modern grey-slat ceiling + flat roof
	grp.add_child(_make_box(Vector3(sw + 0.3, 0.18, sd + 0.3), ceil_slats, Vector3(sx, FLOOR_Y + sh + 0.09, sz)))
	grp.add_child(_make_collider(Vector3(sw, 0.2, sd), Vector3(sx, FLOOR_Y + sh + 0.09, sz), LAYER_WORLD | LAYER_CEILING))

	# Solid East & West white plaster walls (leaving South entrance open)
	grp.add_child(_make_box(Vector3(0.16, sh, sd), plaster_mat, Vector3(sx + sw * 0.5, FLOOR_Y + sh * 0.5, sz)))
	grp.add_child(_make_collider(Vector3(0.22, sh, sd), Vector3(sx + sw * 0.5, FLOOR_Y + sh * 0.5, sz), LAYER_WORLD | LAYER_WALL))
	grp.add_child(_make_box(Vector3(0.16, sh, sd), plaster_mat, Vector3(sx - sw * 0.5, FLOOR_Y + sh * 0.5, sz)))
	grp.add_child(_make_collider(Vector3(0.22, sh, sd), Vector3(sx - sw * 0.5, FLOOR_Y + sh * 0.5, sz), LAYER_WORLD | LAYER_WALL))

	# Panoramic North Floor-to-Ceiling Window overlooking lake/snow/city!
	var spa_win := _make_box(Vector3(sw - 0.24, sh - 0.22, 0.04), _window_rain_mat, Vector3(sx, FLOOR_Y + sh * 0.5, sz - sd * 0.5))
	spa_win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(spa_win)
	grp.add_child(_make_collider(Vector3(sw, sh, 0.18), Vector3(sx, FLOOR_Y + sh * 0.5, sz - sd * 0.5), LAYER_WORLD))
	for mx: float in [-sw * 0.5 + 0.08, 0.0, sw * 0.5 - 0.08]:
		grp.add_child(_make_box(Vector3(0.09, sh, 0.12), black_frame, Vector3(sx + mx, FLOOR_Y + sh * 0.5, sz - sd * 0.5)))

	# Main heated lap pool basin with marble coping & shimmering blue water (Image 2 signature!)
	grp.add_child(_make_box(Vector3(2.9, 0.26, 2.35), marble_mat, Vector3(sx + 0.45, FLOOR_Y + 0.13, sz - 0.35)))
	grp.add_child(_make_box(Vector3(2.58, 0.08, 2.04), pool_water, Vector3(sx + 0.45, FLOOR_Y + 0.24, sz - 0.35)))
	# Elevated corner Jacuzzi hot tub (Image 2 top-right raised spa block!)
	grp.add_child(_make_box(Vector3(1.55, 0.72, 1.35), marble_mat, Vector3(sx + 1.45, FLOOR_Y + 0.36, sz - 1.25)))
	grp.add_child(_make_box(Vector3(1.22, 0.08, 1.02), pool_water, Vector3(sx + 1.45, FLOOR_Y + 0.71, sz - 1.25)))
	grp.add_child(_make_collider(Vector3(1.55, 0.72, 1.35), Vector3(sx + 1.45, FLOOR_Y + 0.36, sz - 1.25), LAYER_WORLD))

	# Rising gentle warm spa steam over the hot tub
	var steam_proc := ParticleProcessMaterial.new()
	steam_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	steam_proc.emission_box_extents = Vector3(0.55, 0.04, 0.45)
	steam_proc.direction = Vector3(0.0, 1.0, 0.0)
	steam_proc.spread = 15.0
	steam_proc.initial_velocity_min = 0.18
	steam_proc.initial_velocity_max = 0.36
	steam_proc.gravity = Vector3(0.02, 0.06, 0.01)
	var steam_quad := QuadMesh.new()
	steam_quad.size = Vector2(0.32, 0.32)
	var steam_mat := StandardMaterial3D.new()
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	steam_mat.albedo_texture = ProceduralTextures.create_soft_circle_texture(24)
	steam_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.26)
	steam_quad.material = steam_mat
	var spa_steam := GPUParticles3D.new()
	spa_steam.position = Vector3(sx + 1.45, FLOOR_Y + 0.78, sz - 1.25)
	spa_steam.amount = 20
	spa_steam.lifetime = 3.2
	spa_steam.process_material = steam_proc
	spa_steam.draw_pass_1 = steam_quad
	spa_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(spa_steam)

	# Warm underwater turquoise glow + soft spa ceiling light
	var spa_light := OmniLight3D.new()
	spa_light.light_color = Color.hex(0xb8e6ffff)
	spa_light.light_energy = 1.8
	spa_light.omni_range = 9.0
	spa_light.omni_attenuation = 1.4
	spa_light.position = Vector3(sx + 0.45, FLOOR_Y + 1.85, sz - 0.35)
	grp.add_child(spa_light)
	_expansion_lights.append(spa_light)

	add_child(grp)
	_expansion_groups["indoor_spa_pool"] = grp


func _set_group_active(node: Node, active: bool) -> void:
	if node is Node3D:
		(node as Node3D).visible = active
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = not active
	for child in node.get_children():
		_set_group_active(child, active)


func _build_yard_campfire() -> void:
	var camp := Node3D.new()
	camp.name = "YardCampfire"
	camp.position = CAMPFIRE_POS
	_campfire_node = camp

	var stone_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0x888782ff), 0.92, 0.0, Vector3(1.5, 1.5, 1.5), "stone_wall_normal", 0.7
	)
	var log_mat := ProceduralTextures.make_material(
		"bark", Color.hex(0x523622ff), 0.94, 0.0, Vector3(1.0, 1.5, 1.0)
	)

	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.16
	rock_mesh.height = 0.26
	rock_mesh.radial_segments = 7
	rock_mesh.rings = 4
	for i in range(9):
		var a := float(i) / 9.0 * TAU
		var r := MeshInstance3D.new()
		r.mesh = rock_mesh
		r.material_override = stone_mat
		r.position = Vector3(cos(a) * 0.62, 0.11, sin(a) * 0.62)
		camp.add_child(r)

	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.055
	log_mesh.bottom_radius = 0.065
	log_mesh.height = 0.85
	for i in range(3):
		var l := MeshInstance3D.new()
		l.mesh = log_mesh
		l.material_override = log_mat
		l.position = Vector3(0.0, 0.14, 0.0)
		l.rotation = Vector3(0.28, float(i) * (TAU / 3.0), PI * 0.5 - 0.25)
		camp.add_child(l)

	# Procedural flame tongues: two crossed quads with the shared flame shader
	var flame_quad := QuadMesh.new()
	flame_quad.size = Vector2(0.78, 1.05)
	_campfire_flame_mat = ShaderMaterial.new()
	_campfire_flame_mat.shader = FLAME_SHADER
	_campfire_flame_mat.set_shader_parameter("u_time", 0.0)
	_campfire_flame_mat.set_shader_parameter("u_speed", 1.15)
	_campfire_flame_mat.set_shader_parameter("u_intensity", 0.9)
	_campfire_flame = MeshInstance3D.new()
	_campfire_flame.name = "CampfireFlame"
	_campfire_flame.mesh = flame_quad
	_campfire_flame.material_override = _campfire_flame_mat
	_campfire_flame.position = Vector3(0.0, 0.52, 0.0)
	_campfire_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camp.add_child(_campfire_flame)
	var flame_cross := MeshInstance3D.new()
	flame_cross.mesh = flame_quad
	flame_cross.material_override = _campfire_flame_mat
	flame_cross.position = Vector3(0.0, 0.0, 0.0)
	flame_cross.rotation.y = PI * 0.5
	flame_cross.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_campfire_flame.add_child(flame_cross)

	# Rising glowing embers with warm color ramp fade-out
	var spark_grad := Gradient.new()
	spark_grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	spark_grad.colors = PackedColorArray([
		Color(1.0, 0.88, 0.45, 1.0),
		Color(1.0, 0.50, 0.15, 0.85),
		Color(0.85, 0.22, 0.05, 0.0),
	])
	var spark_color_tex := GradientTexture1D.new()
	spark_color_tex.gradient = spark_grad

	var spark_proc := ParticleProcessMaterial.new()
	spark_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spark_proc.emission_sphere_radius = 0.24
	spark_proc.direction = Vector3(0.1, 1.0, 0.05).normalized()
	spark_proc.spread = 24.0
	spark_proc.initial_velocity_min = 0.75
	spark_proc.initial_velocity_max = 1.75
	spark_proc.gravity = Vector3(0.15, 0.28, 0.1)
	spark_proc.turbulence_enabled = true
	spark_proc.turbulence_noise_strength = 0.65
	spark_proc.color_ramp = spark_color_tex

	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.065, 0.065)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.vertex_color_use_as_albedo = true
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_mat.albedo_texture = ProceduralTextures.create_soft_circle_texture(16)
	spark_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	spark_mesh.material = spark_mat

	_campfire_sparks = GPUParticles3D.new()
	_campfire_sparks.position = Vector3(0.0, 0.32, 0.0)
	_campfire_sparks.amount = 34
	_campfire_sparks.lifetime = 2.1
	_campfire_sparks.process_material = spark_proc
	_campfire_sparks.draw_pass_1 = spark_mesh
	_campfire_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camp.add_child(_campfire_sparks)

	# Thin rising wood smoke above the flames
	var fire_smoke_proc := ParticleProcessMaterial.new()
	fire_smoke_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fire_smoke_proc.emission_sphere_radius = 0.12
	fire_smoke_proc.direction = Vector3(0.12, 1.0, 0.06).normalized()
	fire_smoke_proc.spread = 10.0
	fire_smoke_proc.initial_velocity_min = 0.45
	fire_smoke_proc.initial_velocity_max = 0.85
	fire_smoke_proc.gravity = Vector3(0.16, 0.10, 0.06)
	fire_smoke_proc.damping_min = 0.05
	fire_smoke_proc.damping_max = 0.12
	fire_smoke_proc.scale_min = 0.45
	fire_smoke_proc.scale_max = 0.85
	fire_smoke_proc.turbulence_enabled = true
	fire_smoke_proc.turbulence_noise_strength = 0.35
	fire_smoke_proc.turbulence_noise_scale = 2.4
	var fire_smoke_grad := Gradient.new()
	fire_smoke_grad.offsets = PackedFloat32Array([0.0, 0.2, 0.65, 1.0])
	fire_smoke_grad.colors = PackedColorArray([
		Color(0.95, 0.72, 0.46, 0.0),
		Color(0.82, 0.80, 0.78, 0.20),
		Color(0.78, 0.80, 0.84, 0.10),
		Color(0.80, 0.84, 0.88, 0.0),
	])
	var fire_smoke_ramp := GradientTexture1D.new()
	fire_smoke_ramp.gradient = fire_smoke_grad
	fire_smoke_proc.color_ramp = fire_smoke_ramp
	var fire_smoke_mesh := QuadMesh.new()
	fire_smoke_mesh.size = Vector2(0.75, 0.75)
	var fire_smoke_mat := StandardMaterial3D.new()
	fire_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire_smoke_mat.vertex_color_use_as_albedo = true
	fire_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fire_smoke_mat.billboard_keep_scale = true
	fire_smoke_mat.albedo_texture = ProceduralTextures.create_smoke_wisp_texture(128)
	fire_smoke_mesh.material = fire_smoke_mat
	_campfire_smoke = GPUParticles3D.new()
	_campfire_smoke.name = "CampfireSmoke"
	_campfire_smoke.position = Vector3(0.0, 0.78, 0.0)
	_campfire_smoke.amount = 18
	_campfire_smoke.lifetime = 4.2
	_campfire_smoke.preprocess = 2.0
	_campfire_smoke.visibility_aabb = AABB(Vector3(-2.5, -1.0, -2.5), Vector3(5.0, 7.0, 5.0))
	_campfire_smoke.process_material = fire_smoke_proc
	_campfire_smoke.draw_pass_1 = fire_smoke_mesh
	_campfire_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camp.add_child(_campfire_smoke)

	# Soft additive glow halo around the flame core
	var camp_glow := _make_glow_sprite(1.9, Color(1.0, 0.60, 0.26, 0.0), ProceduralTextures.create_soft_circle_texture(64))
	camp_glow.name = "CampfireHalo"
	camp_glow.position = Vector3(0.0, 0.62, 0.0)
	camp_glow.layers = 2
	_campfire_glow_mat = camp_glow.material_override as StandardMaterial3D
	camp.add_child(camp_glow)

	_campfire_light = OmniLight3D.new()
	_campfire_light.light_color = Color.hex(0xff8c38ff)
	_campfire_light.light_energy = 2.8
	_campfire_light.omni_range = 12.5
	_campfire_light.omni_attenuation = 1.65
	_campfire_light.position = Vector3(0.0, 0.68, 0.0)
	camp.add_child(_campfire_light)

	# Cozy wooden sitting log beside the campfire
	var seat_log := CylinderMesh.new()
	seat_log.top_radius = 0.18
	seat_log.bottom_radius = 0.20
	seat_log.height = 1.35
	var seat := MeshInstance3D.new()
	seat.mesh = seat_log
	seat.material_override = log_mat
	seat.position = Vector3(-1.15, 0.18, 0.55)
	seat.rotation = Vector3(0.0, 0.52, PI * 0.5)
	camp.add_child(seat)

	add_child(camp)


func _make_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi


func _make_collider(size: Vector3, pos: Vector3, layers: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layers
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	return body


## Creates a gentle sloped ramp collider ascending along local -Z from y_low to y_high.
func _make_ramp_collider(width: float, length: float, y_low: float, y_high: float, center_xz: Vector3, rot_y: float) -> StaticBody3D:
	var dy := y_high - y_low
	var slope_len := sqrt(length * length + dy * dy)
	var pitch := atan2(dy, length)
	var thickness := 0.14

	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.position = Vector3(center_xz.x, (y_low + y_high) * 0.5 - thickness * 0.5, center_xz.z)
	body.rotation.y = rot_y

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, thickness, slope_len)
	col.shape = shape
	# Local -Z rises upward: positive rotation around X tilts -Z up and +Z down
	col.rotation.x = pitch
	body.add_child(col)
	return body
