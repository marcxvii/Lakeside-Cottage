class_name Cabin
extends Node3D

const WINDOW_RAIN_SHADER := preload("res://shaders/window_rain.gdshader")

const FLOOR_Y := 0.35
const HALF_W := 3.2
const HALF_D := 2.6
const WALL_H := 2.9

const DOOR_HITBOX_POS := Vector3(0.0, FLOOR_Y + 1.15, HALF_D)
const WORKBENCH_POS := Vector3(2.25, FLOOR_Y + 0.45, 1.55)
const CAMPFIRE_POS := Vector3(-4.2, 0.0, 2.8)
const CAMPFIRE_SEAT_POS := Vector3(-5.35, 0.36, 3.35)
const WIND_CHIME_POS := Vector3(-1.18, FLOOR_Y + 2.28, HALF_D + 0.36)

const EXPANSION_ORDER: Array[String] = ["lakeside_deck", "sunroom", "yard_fence", "string_lights"]

const EXPANSION_DEFS: Dictionary = {
	"lakeside_deck": {
		"id": "lakeside_deck",
		"name": "临水木露台",
		"description": "在木屋朝水一侧延伸出宽敞观景木露台与护栏，可摆摇椅听风看水。",
		"requirements": [
			{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
			{"materialId": "weathered_stone", "count": 2, "locationHint": "岸边旧帐篷"},
		],
	},
	"sunroom": {
		"id": "sunroom",
		"name": "东侧玻璃阳光房",
		"description": "在木屋东侧搭建通透玻璃花房与暖灯，雨雪天也能在玻璃顶下喝茶养绿植。",
		"requirements": [
			{"materialId": "salvaged_glass", "count": 3, "locationHint": "湖边船屋 / 溪畔木棚"},
			{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
		],
	},
	"yard_fence": {
		"id": "yard_fence",
		"name": "院落木栅栏与暖灯拱门",
		"description": "围绕前院与篝火区立起原木围栏、入口木拱门与两盏夜色暖灯柱。",
		"requirements": [
			{"materialId": "driftwood", "count": 3, "locationHint": "松林倒木堆"},
			{"materialId": "scrap_metal", "count": 2, "locationHint": "湖边船屋 / 发电机棚"},
		],
	},
	"string_lights": {
		"id": "string_lights",
		"name": "庭院暖光串灯与花箱",
		"description": "沿门廊屋檐垂挂暖金色露营串灯，台阶两侧添置常青木花箱，夜色氛围感拉满。",
		"requirements": [
			{"materialId": "copper_wire", "count": 2, "locationHint": "树林废弃发电机棚"},
			{"materialId": "salvaged_glass", "count": 1, "locationHint": "湖边船屋 / 溪畔木棚"},
		],
	},
}

# Collision layers for PlacementSystem raycasting
const LAYER_WORLD := 1
const LAYER_FLOOR := 2
const LAYER_WALL := 4
const LAYER_SURFACE := 8
const LAYER_CEILING := 16

var stage: int = 0
var house_style: String = "classic_log"
var door_open: bool = false
var campfire_lit: bool = true
var expansions: Dictionary = {
	"lakeside_deck": false,
	"sunroom": false,
	"yard_fence": false,
	"string_lights": false,
}

var _stage0_group: Node3D
var _stage1_group: Node3D
var _stage2_group: Node3D
var _roof_snow_group: Node3D
var _workbench_node: Node3D
var _camp_lantern_group: Node3D
var _camp_lantern_light: OmniLight3D
var _campfire_node: Node3D
var _expansion_groups: Dictionary = {}
var _door_pivot: Node3D
var _door_collider: CollisionShape3D

# Style-customizable materials & architectural variant groups
var _floor_mat: StandardMaterial3D
var _beam_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _roof_mat: StandardMaterial3D
var _west_wall_mesh: MeshInstance3D
var _east_wall_mesh: MeshInstance3D
var _nordic_glass_group: Node3D
var _wabi_accent_group: Node3D

var _warm_light: OmniLight3D
var _porch_light: OmniLight3D
var _lamp_bulb_mat: StandardMaterial3D
var _chimney_smoke: GPUParticles3D
var _campfire_light: OmniLight3D
var _campfire_flame: MeshInstance3D
var _campfire_sparks: GPUParticles3D
var _window_rain_mat: ShaderMaterial
var _rain_glass_amount: float = 0.0
var _wind_chime_pivot: Node3D
var _wind_chime_impulse: float = 0.0
var _expansion_lights: Array[OmniLight3D] = []
var _current_door_angle: float = 0.0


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
	_window_rain_mat.set_shader_parameter("streak_scale", 7.5)

	add_child(_stage0_group)
	_build_stage0_skeleton()
	_build_door()
	_build_workbench()
	_build_porch_lantern()
	_build_wind_chime()
	_build_interior_pendant()
	_build_yard_campfire()
	_build_stage1_walls_and_roof()
	_build_stage2_lakeside_window()
	_build_style_variants()
	_build_expansions()

	_stage1_group.add_child(_roof_snow_group)
	add_child(_stage1_group)
	add_child(_stage2_group)

	set_house_style("classic_log")
	set_stage(0)
	set_roof_snow(false)
	set_door_open(false)
	set_campfire_lit(true)
	for exp_id: String in EXPANSION_ORDER:
		set_expansion_built(exp_id, false)


func set_stage(new_stage: int) -> void:
	stage = clampi(new_stage, -1, 2)
	var has_house := stage >= 0
	_set_group_active(_stage0_group, has_house)
	_set_group_active(_stage1_group, stage >= 1)
	_set_group_active(_stage2_group, stage >= 2)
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


func set_house_style(style_id: String) -> void:
	if style_id != "classic_log" and style_id != "nordic_glass" and style_id != "wabi_tea":
		style_id = "classic_log"
	house_style = style_id

	if _wall_mat and _beam_mat and _roof_mat and _floor_mat:
		match house_style:
			"nordic_glass":
				_wall_mat.albedo_color = Color.hex(0xd3dae0ff)
				_beam_mat.albedo_color = Color.hex(0x3a424bff)
				_roof_mat.albedo_color = Color.hex(0x4b535cff)
				_floor_mat.albedo_color = Color.hex(0xe8e2d8ff)
			"wabi_tea":
				_wall_mat.albedo_color = Color.hex(0xe2dacaff)
				_beam_mat.albedo_color = Color.hex(0x4a3628ff)
				_roof_mat.albedo_color = Color.hex(0x3b4047ff)
				_floor_mat.albedo_color = Color.hex(0xd8cb9cff)
			_:
				_wall_mat.albedo_color = Color.hex(0xe8d5beff)
				_beam_mat.albedo_color = Color.hex(0x8c6340ff)
				_roof_mat.albedo_color = Color.hex(0xc9bdb2ff)
				_floor_mat.albedo_color = Color.hex(0xe6d3bcff)

	_apply_style_visibility()


func _apply_style_visibility() -> void:
	var is_nordic := house_style == "nordic_glass"
	var is_wabi := house_style == "wabi_tea"
	if _west_wall_mesh:
		_west_wall_mesh.visible = stage >= 1 and not is_nordic
	if _east_wall_mesh:
		_east_wall_mesh.visible = stage >= 1 and not is_nordic
	if _nordic_glass_group:
		_set_group_active(_nordic_glass_group, stage >= 1 and is_nordic)
	if _wabi_accent_group:
		_set_group_active(_wabi_accent_group, stage >= 1 and is_wabi)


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
	if _campfire_flame:
		_campfire_flame.visible = lit
	if _campfire_sparks:
		_campfire_sparks.emitting = lit
	if _campfire_light and not lit:
		_campfire_light.light_energy = 0.0


func toggle_campfire() -> bool:
	set_campfire_lit(not campfire_lit)
	return campfire_lit


func set_roof_snow(enabled: bool) -> void:
	_roof_snow_group.visible = enabled


func set_door_open(open: bool) -> void:
	door_open = open
	if _door_collider:
		_door_collider.disabled = door_open


func toggle_door() -> bool:
	set_door_open(not door_open)
	return door_open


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


func is_inside(world_pos: Vector3) -> bool:
	if stage < 0:
		return false
	var pos := to_local(world_pos)
	var in_main := (
		pos.x > -HALF_W + 0.15
		and pos.x < HALF_W - 0.15
		and pos.z > -HALF_D + 0.15
		and pos.z < HALF_D - 0.15
	)
	if in_main:
		return true
	if bool(expansions.get("sunroom", false)):
		return pos.x >= HALF_W - 0.1 and pos.x <= HALF_W + 2.55 and pos.z >= -1.95 and pos.z <= 1.95
	return false


func is_on_deck(world_pos: Vector3) -> bool:
	if stage < 2 or not bool(expansions.get("lakeside_deck", false)):
		return false
	var pos := to_local(world_pos)
	return pos.x >= -HALF_W - 0.2 and pos.x <= HALF_W + 0.2 and pos.z >= -5.25 and pos.z <= -HALF_D + 0.1


func update_cabin(dt: float, elapsed: float, night_factor: float, is_sheltered: bool, weather: String = "clear") -> void:
	var target_angle := -PI * 0.56 if door_open else 0.0
	_current_door_angle = lerpf(_current_door_angle, target_angle, minf(1.0, dt * 7.5))
	_door_pivot.rotation.y = _current_door_angle

	var flicker := 1.0 + sin(elapsed * 2.5) * 0.045 + sin(elapsed * 5.8) * 0.022
	_porch_light.light_energy = lerpf(0.65, 4.2, night_factor) * flicker

	var should_glow := stage >= 1 and (night_factor > 0.28 or is_sheltered)
	var target_energy := (
		(4.8 if is_sheltered else 3.6) * maxf(0.75, night_factor) * flicker
		if should_glow
		else (0.45 if stage >= 1 else 0.0)
	)
	_warm_light.light_energy = lerpf(_warm_light.light_energy, target_energy, minf(1.0, dt * 4.5))
	_lamp_bulb_mat.emission_energy_multiplier = 2.8 * flicker if should_glow else 0.3

	# Smoothly blend raindrops on panoramic & sunroom glass
	if _window_rain_mat:
		var target_rain := 1.0 if weather == "rain" else (0.22 if weather == "mist" else 0.0)
		_rain_glass_amount = lerpf(_rain_glass_amount, target_rain, minf(1.0, dt * 1.8))
		_window_rain_mat.set_shader_parameter("rain_intensity", _rain_glass_amount)

	# Gentle wind chime sway (stronger in rain/snow or when rung by player)
	if _wind_chime_pivot:
		_wind_chime_impulse = maxf(0.0, _wind_chime_impulse - dt * 0.65)
		var breeze := 1.45 if weather == "rain" else (1.15 if weather == "snow" else 0.72)
		var sway_amp := 0.065 * breeze + _wind_chime_impulse * 0.16
		_wind_chime_pivot.rotation.z = sin(elapsed * 2.4) * sway_amp + sin(elapsed * 5.3) * sway_amp * 0.35
		_wind_chime_pivot.rotation.x = cos(elapsed * 1.9 + 0.8) * sway_amp * 0.65

	# Expansion warm accent lights
	var exp_energy := lerpf(0.6, 2.5, night_factor) * flicker
	for el: OmniLight3D in _expansion_lights:
		el.light_energy = exp_energy

	# Camp workbench lantern glow in Free Build Camp-Only mode
	if _camp_lantern_light and stage < 0:
		_camp_lantern_light.light_energy = lerpf(1.2, 3.0, night_factor) * flicker

	# Cozy yard campfire flicker (becomes a warm visual focal point at night)
	if _campfire_light and campfire_lit:
		var fire_flicker := 1.0 + sin(elapsed * 7.5) * 0.14 + sin(elapsed * 13.7) * 0.08 + sin(elapsed * 21.3) * 0.04
		var target_fire := lerpf(1.6, 5.2, night_factor) * fire_flicker
		_campfire_light.light_energy = lerpf(_campfire_light.light_energy, target_fire, minf(1.0, dt * 9.0))
		if _campfire_flame:
			_campfire_flame.scale = Vector3(
				0.96 + sin(elapsed * 9.2) * 0.08,
				0.90 + sin(elapsed * 11.4) * 0.16,
				0.96 + cos(elapsed * 8.6) * 0.08
			)


func _build_stage0_skeleton() -> void:
	var foundation_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0xdad6ceff), 0.90, 0.0, Vector3(0.55, 0.55, 0.55), "stone_wall_normal", 0.95, true
	)
	_floor_mat = ProceduralTextures.make_material(
		"wood_floor", Color.hex(0xe6d3bcff), 0.78, 0.0, Vector3(0.45, 0.45, 0.45), "wood_floor_normal", 0.85, true
	)
	_beam_mat = ProceduralTextures.make_material(
		"bark", Color.hex(0x8c6340ff), 0.88, 0.0, Vector3(0.60, 0.60, 0.60), "bark_normal", 0.85, true
	)
	var floor_mat := _floor_mat
	var beam_mat := _beam_mat

	# Stone masonry foundation
	_stage0_group.add_child(_make_box(Vector3(HALF_W * 2.0 + 0.32, FLOOR_Y, HALF_D * 2.0 + 0.32), foundation_mat, Vector3(0.0, FLOOR_Y * 0.5 - 0.05, 0.0)))

	# Warm textured wooden floor planks + walkable & placement-floor collider
	var floor_size := Vector3(HALF_W * 2.0, 0.12, HALF_D * 2.0)
	var floor_pos := Vector3(0.0, FLOOR_Y - 0.06, 0.0)
	_stage0_group.add_child(_make_box(floor_size, floor_mat, floor_pos))
	_stage0_group.add_child(_make_collider(floor_size, floor_pos, LAYER_WORLD | LAYER_FLOOR))

	# Front wooden entry steps (2 visual tiers + smooth invisible ramp collider so walking inside never snags)
	var step_low_size := Vector3(1.9, 0.16, 0.72)
	var step_low_pos := Vector3(0.0, 0.08, HALF_D + 0.56)
	_stage0_group.add_child(_make_box(step_low_size, floor_mat, step_low_pos))

	var step_high_size := Vector3(1.8, 0.28, 0.42)
	var step_high_pos := Vector3(0.0, 0.14, HALF_D + 0.22)
	_stage0_group.add_child(_make_box(step_high_size, floor_mat, step_high_pos))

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
		_stage0_group.add_child(_make_box(Vector3(0.22, WALL_H, 0.22), beam_mat, Vector3(p.x, FLOOR_Y + WALL_H * 0.5, p.y)))

	# Top perimeter wall plates
	_stage0_group.add_child(_make_box(Vector3(HALF_W * 2.0 + 0.22, 0.2, 0.22), beam_mat, Vector3(0.0, FLOOR_Y + WALL_H, HALF_D)))
	_stage0_group.add_child(_make_box(Vector3(HALF_W * 2.0 + 0.22, 0.2, 0.22), beam_mat, Vector3(0.0, FLOOR_Y + WALL_H, -HALF_D)))
	_stage0_group.add_child(_make_box(Vector3(0.22, 0.2, HALF_D * 2.0 + 0.22), beam_mat, Vector3(-HALF_W, FLOOR_Y + WALL_H, 0.0)))
	_stage0_group.add_child(_make_box(Vector3(0.22, 0.2, HALF_D * 2.0 + 0.22), beam_mat, Vector3(HALF_W, FLOOR_Y + WALL_H, 0.0)))

	# Door frame posts & lintel
	_stage0_group.add_child(_make_box(Vector3(0.16, 2.25, 0.22), beam_mat, Vector3(-0.68, FLOOR_Y + 1.125, HALF_D)))
	_stage0_group.add_child(_make_box(Vector3(0.16, 2.25, 0.22), beam_mat, Vector3(0.68, FLOOR_Y + 1.125, HALF_D)))
	_stage0_group.add_child(_make_box(Vector3(1.52, 0.16, 0.22), beam_mat, Vector3(0.0, FLOOR_Y + 2.28, HALF_D)))

	# Panoramic north window frame
	_stage0_group.add_child(_make_box(Vector3(5.2, 0.14, 0.26), beam_mat, Vector3(0.0, FLOOR_Y + 0.45, -HALF_D)))
	_stage0_group.add_child(_make_box(Vector3(5.2, 0.14, 0.26), beam_mat, Vector3(0.0, FLOOR_Y + 2.65, -HALF_D)))
	_stage0_group.add_child(_make_box(Vector3(0.16, 2.25, 0.26), beam_mat, Vector3(-2.52, FLOOR_Y + 1.55, -HALF_D)))
	_stage0_group.add_child(_make_box(Vector3(0.16, 2.25, 0.26), beam_mat, Vector3(2.52, FLOOR_Y + 1.55, -HALF_D)))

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
		"wood_planks", Color.hex(0xd9be9eff), 0.80, 0.0, Vector3(1.5, 2.0, 1.5), "wood_planks_normal", 0.55
	)
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color.hex(0x7a5536ff)
	trim_mat.roughness = 0.84

	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color.hex(0xdcb368ff)
	handle_mat.roughness = 0.3
	handle_mat.metallic = 0.8

	_door_pivot.add_child(_make_box(Vector3(1.18, 2.18, 0.08), door_mat, Vector3(0.59, 1.09, 0.0)))
	_door_pivot.add_child(_make_box(Vector3(1.08, 0.14, 0.11), trim_mat, Vector3(0.59, 1.75, 0.0)))
	_door_pivot.add_child(_make_box(Vector3(1.08, 0.14, 0.11), trim_mat, Vector3(0.59, 0.45, 0.0)))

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
	glow_mat.emission_energy_multiplier = 2.0
	glow_mat.roughness = 0.25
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
	var roof_mat := _roof_mat
	var ceiling_mat := ProceduralTextures.make_material(
		"wood_floor", Color.hex(0xd9c0a3ff), 0.85, 0.0, Vector3(0.45, 0.45, 0.45), "wood_floor_normal", 0.70, true
	)
	var stone_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0xd6d2caff), 0.90, 0.0, Vector3(0.55, 0.55, 0.55), "stone_wall_normal", 0.95, true
	)

	var wall_center_y := FLOOR_Y + WALL_H * 0.5

	# West & East walls (stored so Nordic Glass style can swap them for panoramic glass)
	_west_wall_mesh = _make_box(Vector3(0.16, WALL_H, HALF_D * 2.0), wall_mat, Vector3(-HALF_W, wall_center_y, 0.0))
	_stage1_group.add_child(_west_wall_mesh)
	_east_wall_mesh = _make_box(Vector3(0.16, WALL_H, HALF_D * 2.0), wall_mat, Vector3(HALF_W, wall_center_y, 0.0))
	_stage1_group.add_child(_east_wall_mesh)

	# South wall segments around door
	var south_w := HALF_W - 0.68
	_stage1_group.add_child(_make_box(Vector3(south_w, WALL_H, 0.16), wall_mat, Vector3(-(HALF_W + 0.68) * 0.5, wall_center_y, HALF_D)))
	_stage1_group.add_child(_make_box(Vector3(south_w, WALL_H, 0.16), wall_mat, Vector3((HALF_W + 0.68) * 0.5, wall_center_y, HALF_D)))
	_stage1_group.add_child(_make_box(Vector3(1.4, 0.62, 0.16), wall_mat, Vector3(0.0, FLOOR_Y + 2.59, HALF_D)))

	# North wall framing around panoramic window
	_stage1_group.add_child(_make_box(Vector3(HALF_W * 2.0, 0.46, 0.16), wall_mat, Vector3(0.0, FLOOR_Y + 0.23, -HALF_D)))
	_stage1_group.add_child(_make_box(Vector3(HALF_W * 2.0, 0.28, 0.16), wall_mat, Vector3(0.0, FLOOR_Y + WALL_H - 0.14, -HALF_D)))
	_stage1_group.add_child(_make_box(Vector3(0.7, WALL_H, 0.16), wall_mat, Vector3(-HALF_W + 0.35, wall_center_y, -HALF_D)))
	_stage1_group.add_child(_make_box(Vector3(0.7, WALL_H, 0.16), wall_mat, Vector3(HALF_W - 0.35, wall_center_y, -HALF_D)))

	# Inner ceiling + ceiling placement collider
	var ceil_size := Vector3(HALF_W * 2.0, 0.1, HALF_D * 2.0)
	var ceil_pos := Vector3(0.0, FLOOR_Y + WALL_H - 0.04, 0.0)
	_stage1_group.add_child(_make_box(ceil_size, ceiling_mat, ceil_pos))
	_stage1_group.add_child(_make_collider(ceil_size, ceil_pos, LAYER_CEILING))

	# Sloped pitched gable roof
	var roof_slope_w := 4.05
	var roof_len := HALF_D * 2.0 + 1.25
	var roof_left := _make_box(Vector3(roof_slope_w, 0.16, roof_len), roof_mat, Vector3(-1.72, FLOOR_Y + WALL_H + 0.68, 0.0))
	roof_left.rotation.z = 0.36
	_stage1_group.add_child(roof_left)

	var roof_right := _make_box(Vector3(roof_slope_w, 0.16, roof_len), roof_mat, Vector3(1.72, FLOOR_Y + WALL_H + 0.68, 0.0))
	roof_right.rotation.z = -0.36
	_stage1_group.add_child(roof_right)

	# Stone chimney + realistic wispy billowing smoke (noise wisp texture + grow/rotate/fade-out)
	_stage1_group.add_child(_make_box(Vector3(0.68, 1.55, 0.68), stone_mat, Vector3(-1.55, FLOOR_Y + WALL_H + 1.35, -0.75)))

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

	# Gable triangles (using PrismMesh)
	var gable_prism := PrismMesh.new()
	gable_prism.size = Vector3(HALF_W * 2.0, 1.32, 0.16)
	var gable_front := MeshInstance3D.new()
	gable_front.mesh = gable_prism
	gable_front.material_override = wall_mat
	gable_front.position = Vector3(0.0, FLOOR_Y + WALL_H + 0.66, HALF_D)
	_stage1_group.add_child(gable_front)

	var gable_back := MeshInstance3D.new()
	gable_back.mesh = gable_prism
	gable_back.material_override = wall_mat
	gable_back.position = Vector3(0.0, FLOOR_Y + WALL_H + 0.66, -HALF_D)
	_stage1_group.add_child(gable_back)

	# Roof snow blanket (visible in snowy_mountain biome — CC0 Snow PBR)
	var snow_mat := ProceduralTextures.make_material(
		"snow", Color.hex(0xf4f8fcff), 0.78, 0.02, Vector3(1.6, 1.6, 1.6), "snow_normal", 0.65, true, "snow_rough"
	)

	var snow_left := _make_box(Vector3(roof_slope_w + 0.08, 0.14, roof_len + 0.08), snow_mat, Vector3(-1.72, FLOOR_Y + WALL_H + 0.80, 0.0))
	snow_left.rotation.z = 0.36
	_roof_snow_group.add_child(snow_left)

	var snow_right := _make_box(Vector3(roof_slope_w + 0.08, 0.14, roof_len + 0.08), snow_mat, Vector3(1.72, FLOOR_Y + WALL_H + 0.80, 0.0))
	snow_right.rotation.z = -0.36
	_roof_snow_group.add_child(snow_right)


func _build_stage2_lakeside_window() -> void:
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color.hex(0x6b4a2eff)
	frame_mat.roughness = 0.76

	var win_w := 4.92
	var win_h := 2.16
	var win_y := FLOOR_Y + 1.55
	var win_z := -HALF_D

	var glass := _make_box(Vector3(win_w, win_h, 0.03), _window_rain_mat, Vector3(0.0, win_y, win_z))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage2_group.add_child(glass)

	for mx in [-1.22, 0.0, 1.22]:
		_stage2_group.add_child(_make_box(Vector3(0.08, win_h, 0.14), frame_mat, Vector3(mx, win_y, win_z)))

	_stage2_group.add_child(_make_box(Vector3(win_w, 0.07, 0.14), frame_mat, Vector3(0.0, win_y + 0.45, win_z)))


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
		_nordic_glass_group.add_child(_make_box(Vector3(0.14, 0.42, HALF_D * 2.0), steel_mat, Vector3(sx, FLOOR_Y + 0.21, 0.0)))
		_nordic_glass_group.add_child(_make_box(Vector3(0.14, 0.22, HALF_D * 2.0), steel_mat, Vector3(sx, FLOOR_Y + WALL_H - 0.11, 0.0)))
		# Sleek vertical steel mullions
		for mz: float in [-1.6, 0.0, 1.6]:
			_nordic_glass_group.add_child(_make_box(Vector3(0.10, WALL_H - 0.5, 0.09), steel_mat, Vector3(sx, FLOOR_Y + 1.55, mz)))
		# Wide panoramic side glass
		var side_glass := _make_box(Vector3(0.03, 2.26, HALF_D * 2.0 - 0.2), _window_rain_mat, Vector3(sx, FLOOR_Y + 1.55, 0.0))
		side_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nordic_glass_group.add_child(side_glass)

	_stage1_group.add_child(_nordic_glass_group)

	# 2. Wabi-Sabi Tea House accents (shoji timber lattice + warm paper lantern + deep eave trim)
	_wabi_accent_group = Node3D.new()
	_wabi_accent_group.name = "StyleWabiTea"
	var dark_timber := StandardMaterial3D.new()
	dark_timber.albedo_color = Color.hex(0x3f2d21ff)
	dark_timber.roughness = 0.84

	# Fine shoji-style horizontal & vertical lattice across north panoramic window
	for lx: float in [-1.84, -0.61, 0.61, 1.84]:
		_wabi_accent_group.add_child(_make_box(Vector3(0.045, 2.16, 0.10), dark_timber, Vector3(lx, FLOOR_Y + 1.55, -HALF_D)))
	for ly: float in [FLOOR_Y + 0.95, FLOOR_Y + 1.55, FLOOR_Y + 2.15]:
		_wabi_accent_group.add_child(_make_box(Vector3(4.92, 0.045, 0.10), dark_timber, Vector3(0.0, ly, -HALF_D)))

	# Deep dark-wood front eave overhang beam & warm hanging paper lantern
	_wabi_accent_group.add_child(_make_box(Vector3(HALF_W * 2.0 + 0.8, 0.12, 0.55), dark_timber, Vector3(0.0, FLOOR_Y + WALL_H - 0.02, HALF_D + 0.35)))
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


func _build_expansions() -> void:
	_build_expansion_lakeside_deck()
	_build_expansion_sunroom()
	_build_expansion_yard_fence()
	_build_expansion_string_lights()


func _build_expansion_lakeside_deck() -> void:
	var grp := Node3D.new()
	grp.name = "ExpansionLakesideDeck"

	var plank_mat := ProceduralTextures.make_material(
		"wood_floor", Color.hex(0xdcb892ff), 0.82, 0.0, Vector3(2.8, 1.8, 2.8), "wood_floor_normal", 0.55
	)
	var post_mat := ProceduralTextures.make_material(
		"bark", Color.hex(0x7d5837ff), 0.86, 0.0, Vector3(1.0, 2.0, 1.0), "bark_normal", 0.55
	)
	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.albedo_color = Color.hex(0xfff1c9ff)
	lantern_mat.emission_enabled = true
	lantern_mat.emission = Color.hex(0xffb85cff)
	lantern_mat.emission_energy_multiplier = 2.0

	# Deck floor extending toward lake/stream (-Z)
	var deck_size := Vector3(HALF_W * 2.0, 0.14, 2.45)
	var deck_pos := Vector3(0.0, FLOOR_Y - 0.07, -HALF_D - 1.25)
	grp.add_child(_make_box(deck_size, plank_mat, deck_pos))
	grp.add_child(_make_collider(deck_size, deck_pos, LAYER_WORLD | LAYER_FLOOR))

	# Support pilings into shoreline
	for px: float in [-3.0, -1.0, 1.0, 3.0]:
		grp.add_child(_make_box(Vector3(0.18, 1.45, 0.18), post_mat, Vector3(px, FLOOR_Y - 0.78, -HALF_D - 2.32)))

	# North & east railings (west side has open steps to yard)
	for rx: float in [-3.1, -1.55, 0.0, 1.55, 3.1]:
		grp.add_child(_make_box(Vector3(0.11, 0.92, 0.11), post_mat, Vector3(rx, FLOOR_Y + 0.46, -HALF_D - 2.42)))
	grp.add_child(_make_box(Vector3(6.36, 0.08, 0.12), plank_mat, Vector3(0.0, FLOOR_Y + 0.90, -HALF_D - 2.42)))
	grp.add_child(_make_box(Vector3(6.36, 0.06, 0.08), post_mat, Vector3(0.0, FLOOR_Y + 0.48, -HALF_D - 2.42)))
	grp.add_child(_make_collider(Vector3(6.36, 0.95, 0.16), Vector3(0.0, FLOOR_Y + 0.48, -HALF_D - 2.42), LAYER_WORLD))

	# East side railing
	grp.add_child(_make_box(Vector3(0.12, 0.08, 2.45), plank_mat, Vector3(3.12, FLOOR_Y + 0.90, -HALF_D - 1.22)))
	grp.add_child(_make_box(Vector3(0.08, 0.06, 2.45), post_mat, Vector3(3.12, FLOOR_Y + 0.48, -HALF_D - 1.22)))

	# West side access steps down to ground + smooth ramp collider
	var step1 := Vector3(0.68, 0.18, 1.65)
	var step1_pos := Vector3(-HALF_W - 0.34, 0.09, -HALF_D - 1.15)
	grp.add_child(_make_box(step1, plank_mat, step1_pos))
	grp.add_child(_make_ramp_collider(1.65, 1.25, -0.04, FLOOR_Y, Vector3(-HALF_W - 0.46, 0.0, -HALF_D - 1.15), -PI * 0.5))

	# Cozy deck corner lantern
	grp.add_child(_make_box(Vector3(0.14, 0.20, 0.14), lantern_mat, Vector3(3.10, FLOOR_Y + 1.04, -HALF_D - 2.42)))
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
		"wood_floor", Color.hex(0xe4cfb6ff), 0.80, 0.0, Vector3(1.8, 2.0, 1.8), "wood_floor_normal", 0.55
	)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color.hex(0x6e4e33ff)
	frame_mat.roughness = 0.78

	var sr_x := HALF_W + 1.32
	var sr_w := 2.60
	var sr_d := 4.00
	var sr_h := 2.55

	# Floor platform & walkable/placement collider
	var fl_size := Vector3(sr_w, 0.14, sr_d)
	var fl_pos := Vector3(sr_x, FLOOR_Y - 0.07, 0.0)
	grp.add_child(_make_box(fl_size, floor_mat, fl_pos))
	grp.add_child(_make_collider(fl_size, fl_pos, LAYER_WORLD | LAYER_FLOOR))

	# Stone base beneath sunroom
	var stone_mat := ProceduralTextures.make_material(
		"stone_wall", Color.hex(0xd6d2caff), 0.92, 0.0, Vector3(1.5, 1.0, 2.0)
	)
	grp.add_child(_make_box(Vector3(sr_w + 0.16, FLOOR_Y, sr_d + 0.16), stone_mat, Vector3(sr_x, FLOOR_Y * 0.5 - 0.06, 0.0)))

	# South entry step so player can walk in smoothly from front yard
	var step_size := Vector3(1.55, 0.18, 0.64)
	var step_pos := Vector3(sr_x, 0.09, sr_d * 0.5 + 0.32)
	grp.add_child(_make_box(step_size, floor_mat, step_pos))
	grp.add_child(_make_ramp_collider(1.55, 1.25, -0.04, FLOOR_Y, Vector3(sr_x, 0.0, sr_d * 0.5 + 0.46), 0.0))

	# Outer corner timber posts
	for pz: float in [-2.0, 0.0, 2.0]:
		grp.add_child(_make_box(Vector3(0.14, sr_h, 0.14), frame_mat, Vector3(HALF_W + sr_w, FLOOR_Y + sr_h * 0.5, pz)))
	grp.add_child(_make_box(Vector3(0.14, 0.14, sr_d + 0.16), frame_mat, Vector3(HALF_W + sr_w, FLOOR_Y + sr_h, 0.0)))
	grp.add_child(_make_box(Vector3(sr_w, 0.12, 0.12), frame_mat, Vector3(sr_x, FLOOR_Y + sr_h + 0.22, -2.0)))
	grp.add_child(_make_box(Vector3(sr_w, 0.12, 0.12), frame_mat, Vector3(sr_x, FLOOR_Y + sr_h + 0.22, 2.0)))

	# Rain-reactive glass walls (East & North) + sloped skylight roof
	var east_glass := _make_box(Vector3(0.04, sr_h - 0.12, sr_d - 0.16), _window_rain_mat, Vector3(HALF_W + sr_w, FLOOR_Y + sr_h * 0.5, 0.0))
	east_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(east_glass)
	grp.add_child(_make_collider(Vector3(0.14, sr_h, sr_d), Vector3(HALF_W + sr_w, FLOOR_Y + sr_h * 0.5, 0.0), LAYER_WORLD | LAYER_WALL))

	var north_glass := _make_box(Vector3(sr_w - 0.16, sr_h - 0.12, 0.04), _window_rain_mat, Vector3(sr_x, FLOOR_Y + sr_h * 0.5, -2.0))
	north_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(north_glass)
	grp.add_child(_make_collider(Vector3(sr_w, sr_h, 0.14), Vector3(sr_x, FLOOR_Y + sr_h * 0.5, -2.0), LAYER_WORLD))

	var roof_glass := _make_box(Vector3(sr_w + 0.26, 0.05, sr_d + 0.2), _window_rain_mat, Vector3(sr_x, FLOOR_Y + sr_h + 0.22, 0.0))
	roof_glass.rotation.z = -0.18
	roof_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(roof_glass)

	# Warm sunroom pendant light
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
		"bark", Color.hex(0x7c5838ff), 0.88, 0.0, Vector3(1.0, 1.5, 1.0), "bark_normal", 0.55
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
		grp.add_child(_make_box(Vector3(0.14, h, 0.14), post_mat, Vector3(px, h * 0.5, south_z)))

	# Entrance timber arch beam + two warm gate lanterns
	grp.add_child(_make_box(Vector3(2.9, 0.14, 0.18), post_mat, Vector3(0.0, 2.38, south_z)))
	for lx: float in [-1.25, 1.25]:
		grp.add_child(_make_box(Vector3(0.16, 0.22, 0.16), lamp_mat, Vector3(lx, 2.52, south_z)))
		var g_light := OmniLight3D.new()
		g_light.light_color = Color.hex(0xffbc68ff)
		g_light.light_energy = 1.6
		g_light.omni_range = 8.5
		g_light.omni_attenuation = 1.5
		g_light.position = Vector3(lx, 2.58, south_z + 0.1)
		grp.add_child(g_light)
		_expansion_lights.append(g_light)

	# South fence horizontal rails + colliders
	grp.add_child(_make_box(Vector3(5.15, 0.09, 0.07), rail_mat, Vector3(-3.82, 0.82, south_z)))
	grp.add_child(_make_box(Vector3(5.15, 0.09, 0.07), rail_mat, Vector3(-3.82, 0.42, south_z)))
	grp.add_child(_make_collider(Vector3(5.15, 1.0, 0.18), Vector3(-3.82, 0.5, south_z), LAYER_WORLD))

	grp.add_child(_make_box(Vector3(4.95, 0.09, 0.07), rail_mat, Vector3(3.72, 0.82, south_z)))
	grp.add_child(_make_box(Vector3(4.95, 0.09, 0.07), rail_mat, Vector3(3.72, 0.42, south_z)))
	grp.add_child(_make_collider(Vector3(4.95, 1.0, 0.18), Vector3(3.72, 0.5, south_z), LAYER_WORLD))

	# West yard fence enclosing campfire area
	var west_x := -6.4
	for pz: float in [-1.2, 0.4, 2.0, 3.7]:
		grp.add_child(_make_box(Vector3(0.14, 1.05, 0.14), post_mat, Vector3(west_x, 0.525, pz)))
	grp.add_child(_make_box(Vector3(0.07, 0.09, 6.6), rail_mat, Vector3(west_x, 0.82, 2.1)))
	grp.add_child(_make_box(Vector3(0.07, 0.09, 6.6), rail_mat, Vector3(west_x, 0.42, 2.1)))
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

	# Glowing flame core
	var flame_mesh := CylinderMesh.new()
	flame_mesh.top_radius = 0.0
	flame_mesh.bottom_radius = 0.22
	flame_mesh.height = 0.52
	flame_mesh.radial_segments = 8
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.62, 0.18, 0.92)
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.emission_enabled = true
	flame_mat.emission = Color.hex(0xff7a1cff)
	flame_mat.emission_energy_multiplier = 2.4
	_campfire_flame = MeshInstance3D.new()
	_campfire_flame.mesh = flame_mesh
	_campfire_flame.material_override = flame_mat
	_campfire_flame.position = Vector3(0.0, 0.34, 0.0)
	_campfire_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camp.add_child(_campfire_flame)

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
