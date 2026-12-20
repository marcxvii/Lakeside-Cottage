class_name ScavengePoints
extends Node3D

var nodes: Array[Dictionary] = []
var current_day: int = 0
var current_weather: String = "clear"
var _root: Node3D
var _fx_root: Node3D
var _debris_chunks: Array[Dictionary] = []

const BIOME_LANDMARK_DEFS: Dictionary = {
	"lakeside": {
		"id": "old_pier",
		"name": "湖湾旧木栈桥",
		"relic_id": "relic_boat_ticket",
		"tool": "crowbar",
		"verb": "拆解",
		"drops": ["driftwood", "driftwood", "rough_fabric"],
		"debris": Color(0.70, 0.56, 0.38),
		"pos": Vector2(-19.0, 20.5),
	},
	"snowy_mountain": {
		"id": "frozen_kiosk",
		"name": "雪道旧邮亭",
		"relic_id": "relic_frozen_key",
		"tool": "crowbar",
		"verb": "拆解",
		"drops": ["rough_fabric", "salvaged_glass", "copper_wire"],
		"debris": Color(0.78, 0.88, 0.94),
		"pos": Vector2(19.5, 19.5),
	},
	"autumn_valley": {
		"id": "orchard_cart",
		"name": "枫林旧果园推车",
		"relic_id": "relic_maple_jar",
		"tool": "axe",
		"verb": "劈拆",
		"drops": ["driftwood", "driftwood", "rough_fabric"],
		"debris": Color(0.72, 0.50, 0.30),
		"pos": Vector2(20.0, 19.0),
	},
	"coastal_lighthouse": {
		"id": "shipwreck",
		"name": "礁岸搁浅木船",
		"relic_id": "relic_compass",
		"tool": "crowbar",
		"verb": "拆解",
		"drops": ["driftwood", "salvaged_glass", "rough_fabric"],
		"debris": Color(0.68, 0.74, 0.78),
		"pos": Vector2(-19.5, 20.5),
	},
	"bamboo_valley": {
		"id": "stone_lantern_pavilion",
		"name": "竹径石灯废亭",
		"relic_id": "relic_bamboo_chime",
		"tool": "pickaxe",
		"verb": "开采",
		"drops": ["weathered_stone", "weathered_stone", "scrap_metal"],
		"debris": Color(0.64, 0.68, 0.64),
		"pos": Vector2(19.5, 20.0),
	},
	"rainy_rooftop": {
		"id": "rooftop_water_tank",
		"name": "天台旧水塔",
		"relic_id": "relic_neon_tube",
		"tool": "crowbar",
		"verb": "拆解",
		"drops": ["scrap_metal", "copper_wire", "salvaged_glass"],
		"debris": Color(0.66, 0.50, 0.40),
		"pos": Vector2(-19.0, 20.5),
	},
}


func _ready() -> void:
	name = "ScavengePoints"
	_root = Node3D.new()
	_root.name = "Landmarks"
	add_child(_root)

	_fx_root = Node3D.new()
	_fx_root.name = "GatherFX"
	add_child(_fx_root)


func is_node_available(node: Dictionary) -> bool:
	if not bool(node.get("active", true)):
		return false
	if float(node.get("cooldown", 0.0)) > 0.0:
		return false
	if int(node.get("collected_day", -1)) == current_day:
		return false
	var req_weather := str(node.get("weather_required", ""))
	if not req_weather.is_empty() and current_weather != req_weather:
		return false
	return true


func set_day(day: int) -> void:
	if day == current_day:
		return
	current_day = day
	for node: Dictionary in nodes:
		node["collected_day"] = -1
		node["cooldown"] = 0.0
		node["hits_done"] = 0
		node["active"] = true


func get_node_by_id(node_id: String) -> Dictionary:
	for node: Dictionary in nodes:
		if str(node.get("id", "")) == node_id:
			return node
	return {}


func get_biome_landmark_id() -> String:
	for node: Dictionary in nodes:
		if str(node.get("kind", "")) == "biome_landmark":
			return str(node["id"])
	return ""


var wildflowers: MeshInstance3D


func rebuild(terrain: TerrainLake, biome: Dictionary, trail_origin: Vector2 = Vector2.ZERO) -> void:
	for child in _root.get_children():
		child.queue_free()
	for child in _fx_root.get_children():
		child.queue_free()
	nodes.clear()
	_debris_chunks.clear()

	var coords: Dictionary = biome["scavenge_coords"]
	var is_stream: bool = biome.get("water_mode", "lake") == "stream"
	var biome_id := str(biome.get("id", "lakeside"))
	_create_pine_logs(terrain, coords["pine_logs"], biome_id)
	wildflowers = null
	if biome_id == "lakeside":
		var spot: Vector2 = coords["pine_logs"] + Vector2(-0.12, 1.25)
		wildflowers = MeshBuilder.plant_mesh(3, 0.0, 1.24, Color("#ffa9c7"))
		wildflowers.position = Vector3(spot.x, terrain.get_height_at(spot.x, spot.y), spot.y)
		wildflowers.visible = false
		_root.add_child(wildflowers)
	_create_stone_vein(terrain, _find_safe_land_spot(terrain, Vector2(-6.8, 12.2)), biome_id)
	_create_boathouse(terrain, coords["boathouse"], is_stream, biome_id)
	_create_old_tent(terrain, coords["old_tent"], biome_id)
	_create_generator_shed(terrain, coords["generator_shed"], biome_id)

	# Field-work landmarks: every reward now has a visible, physical source.
	# Old relay pole → copper wire / tube. Old window frames → timber, glass, cloth.
	var pole_xz := _find_open_land_spot(terrain, Vector2(24.5, 18.0))
	var windows_xz := _find_open_land_spot(terrain, Vector2(-24.0, 17.5))
	_create_old_relay_pole(terrain, pole_xz, biome_id)
	_create_old_window_pile(terrain, windows_xz, biome_id)

	# Tide wrack lives on the real shoreline; windfall lives on the windward slope.
	var wrack_x := 5.5
	var wrack_z := terrain.get_lake_edge_z(wrack_x) + 2.1
	if is_stream:
		wrack_z = terrain.get_stream_center_z(wrack_x) + 2.9
	var wrack_xz := _find_safe_land_spot(terrain, Vector2(wrack_x, wrack_z))
	var wind_xz := _find_open_land_spot(terrain, Vector2(-20.5, -13.5) if is_stream else Vector2(-21.5, 9.5))
	_create_tide_wrack(terrain, wrack_xz, biome_id)
	_create_windfall_tangle(terrain, wind_xz, biome_id)

	# One biome-exclusive relic landmark per map.
	var landmark_def: Dictionary = BIOME_LANDMARK_DEFS.get(biome_id, BIOME_LANDMARK_DEFS["lakeside"])
	var landmark_xz := _find_landmark_spot(terrain, landmark_def["pos"])
	_create_biome_landmark(terrain, landmark_xz, landmark_def)

	# Snow-day hidden relic: only appears while snow is falling, led by a trail of prints.
	_create_snow_hidden_relic(terrain, trail_origin)


func _find_safe_land_spot(terrain: TerrainLake, preferred: Vector2) -> Vector2:
	if not terrain.is_water_blocked(preferred.x, preferred.y):
		return preferred
	var fallbacks: Array[Vector2] = [
		preferred + Vector2(0.0, 5.0),
		preferred + Vector2(5.0, 4.0),
		preferred + Vector2(-5.0, 4.0),
		Vector2(18.0, 20.0),
		Vector2(-18.0, 20.0),
		Vector2(0.0, 22.0),
	]
	for fb: Vector2 in fallbacks:
		if not terrain.is_water_blocked(fb.x, fb.y):
			return fb
	return Vector2(0.0, 18.0)


func _find_open_land_spot(terrain: TerrainLake, preferred: Vector2, clearance: float = 3.0) -> Vector2:
	var offsets: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(0.0, 4.5),
		Vector2(4.5, 0.0),
		Vector2(-4.5, 0.0),
		Vector2(0.0, -4.5),
		Vector2(4.5, 4.5),
		Vector2(-4.5, 4.5),
		Vector2(4.5, -4.5),
		Vector2(-4.5, -4.5),
		Vector2(7.5, 1.5),
		Vector2(-7.5, 1.5),
	]
	for off: Vector2 in offsets:
		var c := preferred + off
		if terrain.is_water_blocked(c.x, c.y):
			continue
		var crowded := false
		for t: Dictionary in terrain.harvestable_trees:
			var tp: Vector3 = t["pos"]
			if Vector2(tp.x - c.x, tp.z - c.y).length() < clearance:
				crowded = true
				break
		if not crowded:
			return c
	return _find_safe_land_spot(terrain, preferred)


func _create_glow_ring(pos: Vector3, radius: float = 1.75, tint: Color = Color(1.0, 0.81, 0.47, 0.52)) -> Dictionary:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.12
	torus.outer_radius = radius
	torus.rings = 32
	torus.ring_segments = 8

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = Color(tint.r, tint.g, tint.b)
	mat.emission_energy_multiplier = 1.15

	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = mat
	ring.position = Vector3(pos.x, pos.y + 0.08, pos.z)
	ring.scale = Vector3(1.0, 0.18, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(ring)
	return {"mesh": ring, "mat": mat}


func _create_pine_logs(terrain: TerrainLake, coord: Vector2, biome_id: String = "") -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var log_mat := ProceduralTextures.make_material("bark", Color(0.61, 0.45, 0.31), 0.90, 0.0, Vector3(1.0, 2.0, 1.0), "bark_normal", 0.6)
	var bark_mat := ProceduralTextures.make_material("bark", Color(0.46, 0.33, 0.22), 0.94, 0.0, Vector3(1.0, 2.0, 1.0), "bark_normal", 0.6)

	var pile := Node3D.new()
	pile.position = Vector3(coord.x, y, coord.y)

	var offsets: Array[Vector4] = [
		Vector4(0.0, 0.22, 0.0, 0.15),
		Vector4(0.15, 0.22, 0.48, -0.08),
		Vector4(-0.1, 0.22, -0.45, 0.22),
		Vector4(0.05, 0.56, 0.18, 0.05),
		Vector4(-0.08, 0.54, -0.25, -0.14),
	]
	for o: Vector4 in offsets:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.20
		cyl.bottom_radius = 0.23
		cyl.height = 2.7
		cyl.radial_segments = 10
		var log := MeshInstance3D.new()
		log.mesh = cyl
		log.material_override = log_mat if o.x > 0.0 else bark_mat
		log.position = Vector3(o.x, o.y, o.z)
		log.rotation = Vector3(0.0, o.w, PI * 0.5)
		pile.add_child(log)

	_root.add_child(pile)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 1.95)
	var log_name := "江岸旧木梁堆" if biome_id == "rainy_rooftop" else ("青竹倒木堆" if biome_id == "bamboo_valley" else "松林倒木堆")
	nodes.append({
		"id": "pine_logs",
		"kind": "basic",
		"name": log_name,
		"required_tool": "axe",
		"action_verb": "砍伐",
		"hits_needed": 2,
		"hits_done": 0,
		"debris_color": Color(0.68, 0.48, 0.28),
		"position": Vector3(coord.x, y + 0.7, coord.y),
		"base_pos": pile.position,
		"visual_root": pile,
		"shake_timer": 0.0,
		"drops": ["driftwood"],
		"drop_count": 2,
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(1.0, 0.81, 0.47),
		"cooldown_on_complete": 30.0,
		"cooldown": 0.0,
		"active": true,
	})


func _create_stone_vein(terrain: TerrainLake, coord: Vector2, biome_id: String = "") -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var stone_mat := ProceduralTextures.make_material("stone_wall", Color(0.58, 0.61, 0.64), 0.90, 0.04, Vector3(1.6, 1.6, 1.6), "stone_wall_normal", 0.75)
	var ore_mat := StandardMaterial3D.new()
	ore_mat.albedo_color = Color(0.46, 0.52, 0.58)
	ore_mat.metallic = 0.48
	ore_mat.roughness = 0.52

	var cluster := Node3D.new()
	cluster.position = Vector3(coord.x, y, coord.y)

	var specs: Array[Vector4] = [
		Vector4(0.0, 0.46, 0.0, 0.72),
		Vector4(0.62, 0.34, 0.32, 0.52),
		Vector4(-0.56, 0.36, 0.26, 0.56),
		Vector4(0.18, 0.28, -0.58, 0.48),
	]
	for i in range(specs.size()):
		var s: Vector4 = specs[i]
		var rock_m := SphereMesh.new()
		rock_m.radius = s.w
		rock_m.height = s.w * 1.42
		rock_m.radial_segments = 7
		rock_m.rings = 4
		var mi := MeshInstance3D.new()
		mi.mesh = rock_m
		mi.material_override = ore_mat if i == 1 else stone_mat
		mi.position = Vector3(s.x, s.y, s.z)
		mi.rotation = Vector3(0.2 * i, 0.7 * i, 0.15 * i)
		cluster.add_child(mi)

	_root.add_child(cluster)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 1.95, Color(0.72, 0.84, 0.96, 0.52))
	var vein_name := "老城碎石堆" if biome_id == "rainy_rooftop" else "风化石矿堆"
	nodes.append({
		"id": "stone_vein",
		"kind": "basic",
		"name": vein_name,
		"required_tool": "pickaxe",
		"action_verb": "开采",
		"hits_needed": 2,
		"hits_done": 0,
		"debris_color": Color(0.62, 0.65, 0.69),
		"position": Vector3(coord.x, y + 0.7, coord.y),
		"base_pos": cluster.position,
		"visual_root": cluster,
		"shake_timer": 0.0,
		"drops": ["weathered_stone", "scrap_metal"],
		"drop_count": 2,
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(0.72, 0.84, 0.96),
		"cooldown_on_complete": 30.0,
		"cooldown": 0.0,
		"active": true,
	})


func _create_boathouse(terrain: TerrainLake, coord: Vector2, is_stream: bool, biome_id: String = "") -> void:
	var y := maxf(TerrainLake.WATER_LEVEL + 0.4, terrain.get_height_at(coord.x, coord.y))
	var wood_mat := ProceduralTextures.make_material("wood_planks", Color(0.73, 0.64, 0.55), 0.88, 0.0, Vector3(2.0, 2.0, 2.0), "wood_planks_normal", 0.5)
	var metal_mat := ProceduralTextures.make_material("roof_shingles", Color(0.54, 0.60, 0.64), 0.65, 0.35, Vector3(2.0, 2.0, 2.0))
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.80, 0.91, 0.98, 0.55)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.12

	var house := Node3D.new()
	house.position = Vector3(coord.x, y, coord.y)
	house.rotation.y = -0.28

	house.add_child(_make_box(Vector3(3.4, 0.18, 2.8), wood_mat, Vector3(0.0, 0.09, 0.0)))
	for p in [Vector2(-1.4, -1.1), Vector2(1.4, -1.1), Vector2(-1.4, 1.1), Vector2(1.4, 1.1)]:
		house.add_child(_make_box(Vector3(0.16, 2.1, 0.16), wood_mat, Vector3(p.x, 1.1, p.y)))

	var roof := _make_box(Vector3(3.8, 0.12, 3.2), metal_mat, Vector3(0.0, 2.22, 0.0))
	roof.rotation.z = 0.12
	house.add_child(roof)

	var pane := _make_box(Vector3(0.95, 1.15, 0.05), glass_mat, Vector3(-0.6, 0.72, 0.5))
	pane.rotation.x = -0.18
	house.add_child(pane)

	house.add_child(_make_box(Vector3(0.75, 0.65, 0.75), wood_mat, Vector3(0.7, 0.5, -0.2)))

	_root.add_child(house)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 2.3)
	var bh_name := "江畔旧渡栈" if biome_id == "rainy_rooftop" else ("溪畔竹木棚" if biome_id == "bamboo_valley" else ("溪畔旧木棚" if is_stream else "湖边废弃船屋"))
	nodes.append({
		"id": "boathouse",
		"kind": "basic",
		"name": bh_name,
		"required_tool": "crowbar",
		"action_verb": "撬拆",
		"hits_needed": 2,
		"hits_done": 0,
		"debris_color": Color(0.76, 0.88, 0.96),
		"position": Vector3(coord.x, y + 0.9, coord.y),
		"base_pos": house.position,
		"visual_root": house,
		"shake_timer": 0.0,
		"drops": ["salvaged_glass", "scrap_metal"],
		"drop_count": 2,
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(1.0, 0.81, 0.47),
		"cooldown_on_complete": 45.0,
		"cooldown": 0.0,
		"active": true,
	})


func _create_old_tent(terrain: TerrainLake, coord: Vector2, biome_id: String = "") -> void:
	var y := maxf(TerrainLake.WATER_LEVEL + 0.4, terrain.get_height_at(coord.x, coord.y))
	var canvas_mat := StandardMaterial3D.new()
	canvas_mat.albedo_color = Color(0.83, 0.76, 0.64)
	canvas_mat.roughness = 0.92
	canvas_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var stone_mat := ProceduralTextures.make_material("stone_wall", Color(0.62, 0.64, 0.63), 0.9, 0.0, Vector3(1.5, 1.5, 1.5), "stone_wall_normal", 0.7)

	var camp := Node3D.new()
	camp.position = Vector3(coord.x, y, coord.y)
	camp.rotation.y = 0.45

	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.45
	cone.height = 1.65
	cone.radial_segments = 4
	var tent := MeshInstance3D.new()
	tent.mesh = cone
	tent.material_override = canvas_mat
	tent.position.y = 0.82
	tent.rotation.y = PI * 0.25
	camp.add_child(tent)

	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.22
	rock_mesh.height = 0.44
	rock_mesh.radial_segments = 6
	rock_mesh.rings = 4
	for i in range(6):
		var a := float(i) / 6.0 * TAU
		var stone := MeshInstance3D.new()
		stone.mesh = rock_mesh
		stone.material_override = stone_mat
		stone.position = Vector3(1.55 + cos(a) * 0.45, 0.14, 0.5 + sin(a) * 0.45)
		camp.add_child(stone)

	_root.add_child(camp)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 2.05)
	var tent_name := "露台旧帆布棚" if biome_id == "rainy_rooftop" else ("石阶旧帐篷" if biome_id == "bamboo_valley" else "岸边旧帐篷")
	nodes.append({
		"id": "old_tent",
		"kind": "basic",
		"name": tent_name,
		"required_tool": "crowbar",
		"action_verb": "拆找",
		"hits_needed": 2,
		"hits_done": 0,
		"debris_color": Color(0.84, 0.77, 0.62),
		"position": Vector3(coord.x, y + 0.8, coord.y),
		"base_pos": camp.position,
		"visual_root": camp,
		"shake_timer": 0.0,
		"drops": ["rough_fabric", "weathered_stone"],
		"drop_count": 2,
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(1.0, 0.81, 0.47),
		"cooldown_on_complete": 45.0,
		"cooldown": 0.0,
		"active": true,
	})


func _create_generator_shed(terrain: TerrainLake, coord: Vector2, _biome_id: String = "") -> void:
	var y := terrain.get_height_at(coord.x, coord.y)

	var rust_mat := ProceduralTextures.make_material(
		"concrete", Color(0.57, 0.40, 0.31), 0.74, 0.42, Vector3(1.6, 1.6, 1.6), "concrete_normal", 0.72, true, "concrete_rough"
	)
	var copper_mat := StandardMaterial3D.new()
	copper_mat.albedo_color = Color(0.83, 0.52, 0.31)
	copper_mat.roughness = 0.34
	copper_mat.metallic = 0.82
	var frame_mat := ProceduralTextures.make_material(
		"concrete", Color(0.34, 0.38, 0.41), 0.64, 0.52, Vector3(1.8, 1.8, 1.8), "concrete_normal", 0.58, true, "concrete_rough"
	)

	var shed := Node3D.new()
	shed.position = Vector3(coord.x, y, coord.y)
	shed.rotation.y = -0.6

	shed.add_child(_make_box(Vector3(1.5, 1.05, 0.95), rust_mat, Vector3(0.0, 0.58, 0.0)))

	var pipe_mesh := CylinderMesh.new()
	pipe_mesh.top_radius = 0.06
	pipe_mesh.bottom_radius = 0.06
	pipe_mesh.height = 0.9
	var pipe := MeshInstance3D.new()
	pipe.mesh = pipe_mesh
	pipe.material_override = frame_mat
	pipe.position = Vector3(0.55, 1.25, -0.2)
	shed.add_child(pipe)

	var spool_mesh := TorusMesh.new()
	spool_mesh.inner_radius = 0.20
	spool_mesh.outer_radius = 0.36
	var spool := MeshInstance3D.new()
	spool.mesh = spool_mesh
	spool.material_override = copper_mat
	spool.position = Vector3(-1.1, 0.14, 0.4)
	shed.add_child(spool)

	var canopy := _make_box(Vector3(2.6, 0.1, 2.0), frame_mat, Vector3(0.0, 2.05, 0.0))
	canopy.rotation.z = -0.1
	shed.add_child(canopy)

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.05
	pole_mesh.bottom_radius = 0.05
	pole_mesh.height = 2.05
	for p in [Vector2(-1.1, -0.8), Vector2(1.1, -0.8), Vector2(-1.1, 0.8), Vector2(1.1, 0.8)]:
		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = frame_mat
		pole.position = Vector3(p.x, 1.02, p.y)
		shed.add_child(pole)

	_root.add_child(shed)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 2.1)
	var shed_name := "老城旧配电棚" if _biome_id == "rainy_rooftop" else "树林废弃发电机棚"
	nodes.append({
		"id": "generator_shed",
		"kind": "basic",
		"name": shed_name,
		"required_tool": "crowbar",
		"action_verb": "拆解",
		"hits_needed": 2,
		"hits_done": 0,
		"debris_color": Color(0.92, 0.62, 0.34),
		"position": Vector3(coord.x, y + 0.9, coord.y),
		"base_pos": shed.position,
		"visual_root": shed,
		"shake_timer": 0.0,
		"drops": ["copper_wire", "scrap_metal"],
		"drop_count": 2,
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(1.0, 0.81, 0.47),
		"cooldown_on_complete": 45.0,
		"cooldown": 0.0,
		"active": true,
	})


func _create_old_relay_pole(terrain: TerrainLake, coord: Vector2, biome_id: String) -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var wood_mat := ProceduralTextures.make_material("bark", Color(0.37, 0.31, 0.25), 0.93, 0.0, Vector3(1.2, 3.4, 1.2), "bark_normal", 0.62)
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.34, 0.39, 0.41)
	steel_mat.roughness = 0.56
	steel_mat.metallic = 0.58
	var rust_mat := StandardMaterial3D.new()
	rust_mat.albedo_color = Color(0.49, 0.31, 0.21)
	rust_mat.roughness = 0.74
	rust_mat.metallic = 0.35
	var ceramic_mat := StandardMaterial3D.new()
	ceramic_mat.albedo_color = Color(0.71, 0.82, 0.79)
	ceramic_mat.roughness = 0.20
	ceramic_mat.metallic = 0.10
	var copper_mat := StandardMaterial3D.new()
	copper_mat.albedo_color = Color(0.74, 0.43, 0.23)
	copper_mat.roughness = 0.30
	copper_mat.metallic = 0.82
	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.075, 0.082, 0.090)
	cable_mat.roughness = 0.72
	var amber_mat := StandardMaterial3D.new()
	amber_mat.albedo_color = Color(0.72, 0.54, 0.22)
	amber_mat.roughness = 0.85

	var pole_root := Node3D.new()
	pole_root.position = Vector3(coord.x, y, coord.y)
	pole_root.rotation.y = 0.22

	# Tapered, weathered timber pole with base stones
	_make_cyl(pole_root, 0.17, 0.10, 5.2, wood_mat, Vector3(0.0, 2.6, 0.0), Vector3.ZERO, 10)
	for stone_i in range(4):
		var sa := float(stone_i) * TAU / 4.0 + 0.4
		var stone_mesh := SphereMesh.new()
		stone_mesh.radius = 0.20
		stone_mesh.height = 0.26
		stone_mesh.radial_segments = 7
		stone_mesh.rings = 4
		var stone := MeshInstance3D.new()
		stone.mesh = stone_mesh
		stone.material_override = rust_mat
		stone.position = Vector3(cos(sa) * 0.27, 0.09, sin(sa) * 0.27)
		pole_root.add_child(stone)
	_make_cyl(pole_root, 0.185, 0.185, 0.14, amber_mat, Vector3(0.0, 1.92, 0.0), Vector3.ZERO, 10)

	# Upper cross-arm and its ceramic insulators
	var main_crossarm := _make_box(Vector3(2.25, 0.11, 0.13), wood_mat, Vector3(0.0, 4.48, 0.0))
	pole_root.add_child(main_crossarm)
	var cross_brace := _make_box(Vector3(0.75, 0.06, 0.06), steel_mat, Vector3(-0.30, 4.22, 0.0))
	cross_brace.rotation.z = 0.72
	pole_root.add_child(cross_brace)
	for ins_x: float in [-0.96, -0.47, 0.47, 0.96]:
		for ins_k in range(2):
			_make_cyl(pole_root, 0.064 - float(ins_k) * 0.010, 0.042 - float(ins_k) * 0.008, 0.075,
				ceramic_mat, Vector3(ins_x, 4.58 + float(ins_k) * 0.065, 0.0), Vector3.ZERO, 9)
	_make_cyl(pole_root, 0.05, 0.02, 0.26, ceramic_mat, Vector3(0.0, 4.72, 0.0), Vector3.ZERO, 8)

	# Rusty junction cabinet strapped to the pole, with a half-open latch door
	var cabinet := _make_box(Vector3(0.52, 0.78, 0.36), steel_mat, Vector3(0.43, 1.30, 0.15))
	pole_root.add_child(cabinet)
	pole_root.add_child(_make_box(Vector3(0.46, 0.05, 0.04), rust_mat, Vector3(0.43, 1.68, 0.34)))
	pole_root.add_child(_make_box(Vector3(0.46, 0.05, 0.04), rust_mat, Vector3(0.43, 0.92, 0.34)))
	_make_cyl(pole_root, 0.032, 0.032, 0.88, rust_mat, Vector3(0.43, 1.56, 0.337), Vector3.ZERO, 7)
	pole_root.add_child(_make_box(Vector3(0.22, 0.07, 0.025), amber_mat, Vector3(0.43, 1.25, 0.345)))
	pole_root.add_child(_make_box(Vector3(0.40, 0.025, 0.025), rust_mat, Vector3(0.43, 1.48, 0.34)))
	pole_root.add_child(_make_box(Vector3(0.40, 0.025, 0.025), rust_mat, Vector3(0.43, 1.04, 0.34)))

	# First breakaway stage: the loose left-hand cable and copper coil
	var part_a := Node3D.new()
	part_a.name = "LooseCableA"
	pole_root.add_child(part_a)
	_wire_chain(part_a, [Vector3(-0.96, 4.52, 0.0), Vector3(-1.10, 3.55, 0.08), Vector3(-0.82, 2.62, 0.16), Vector3(-0.42, 1.72, 0.19)], cable_mat, 0.026)
	_wire_chain(part_a, [Vector3(-0.96, 4.50, 0.0), Vector3(-1.28, 3.26, 0.09), Vector3(-1.14, 2.05, 0.17), Vector3(-1.30, 0.58, 0.27)], cable_mat, 0.023)
	_wire_chain(part_a, [Vector3(-1.30, 0.58, 0.27), Vector3(-1.23, 0.32, 0.31), Vector3(-1.06, 0.10, 0.36)], copper_mat, 0.018)
	for coil_i in range(3):
		var coil := TorusMesh.new()
		coil.inner_radius = 0.12 + float(coil_i) * 0.005
		coil.outer_radius = 0.20 + float(coil_i) * 0.005
		coil.rings = 16
		coil.ring_segments = 6
		var coil_mi := MeshInstance3D.new()
		coil_mi.mesh = coil
		coil_mi.material_override = copper_mat
		coil_mi.position = Vector3(-1.36, 0.055 + float(coil_i) * 0.032, 0.28)
		coil_mi.rotation.x = 0.12 * float(coil_i)
		part_a.add_child(coil_mi)

	# Second breakaway stage: right-hand cable run
	var part_b := Node3D.new()
	part_b.name = "LooseCableB"
	pole_root.add_child(part_b)
	_wire_chain(part_b, [Vector3(0.96, 4.52, 0.0), Vector3(1.02, 3.55, -0.05), Vector3(0.76, 2.66, -0.12), Vector3(0.59, 1.68, 0.04)], cable_mat, 0.026)
	_wire_chain(part_b, [Vector3(0.47, 4.52, 0.0), Vector3(0.56, 3.42, -0.03), Vector3(0.38, 2.64, -0.09), Vector3(0.54, 1.70, 0.12)], cable_mat, 0.021)

	# Third breakaway stage: the lower cross-arm and its cracked insulators
	var part_c := Node3D.new()
	part_c.name = "LowerCrossarm"
	pole_root.add_child(part_c)
	part_c.add_child(_make_box(Vector3(1.64, 0.09, 0.12), wood_mat, Vector3(0.0, 3.74, 0.0)))
	part_c.add_child(_make_box(Vector3(0.08, 0.46, 0.08), rust_mat, Vector3(0.0, 3.98, 0.0)))
	for ins2_x: float in [-0.68, 0.68]:
		for ins2_k in range(2):
			_make_cyl(part_c, 0.055 - float(ins2_k) * 0.008, 0.035, 0.068, ceramic_mat,
				Vector3(ins2_x, 3.82 + float(ins2_k) * 0.060, 0.0), Vector3.ZERO, 8)

	_root.add_child(pole_root)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 1.55, Color(0.84, 0.69, 0.42, 0.32))
	var pole_name := "旧巷中继线杆" if biome_id == "rainy_rooftop" else "山脊旧中继线杆"
	nodes.append({
		"id": "old_relay_pole",
		"kind": "landmark",
		"name": pole_name,
		"required_tool": "crowbar",
		"action_verb": "拆取旧线",
		"hits_needed": 3,
		"hits_done": 0,
		"debris_color": Color(0.70, 0.48, 0.27),
		"position": Vector3(coord.x, y + 1.1, coord.y),
		"base_pos": pole_root.position,
		"visual_root": pole_root,
		"breakaway_parts": [part_a, part_b, part_c],
		"shake_timer": 0.0,
		"drops": ["copper_wire", "salvaged_glass", "scrap_metal"],
		"drop_count": 3,
		"relic_id": "relic_tube",
		"journal_stat": "expeditionsCleared",
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(0.84, 0.69, 0.42),
		"cooldown_on_complete": 75.0,
		"cooldown": 0.0,
		"active": true,
	})


func _create_old_window_pile(terrain: TerrainLake, coord: Vector2, biome_id: String) -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var frame_mat := ProceduralTextures.make_material("wood_planks", Color(0.52, 0.44, 0.34), 0.88, 0.0, Vector3(1.5, 1.5, 1.5), "wood_planks_normal", 0.55)
	var plank_mat := ProceduralTextures.make_material("wood_planks", Color(0.43, 0.36, 0.28), 0.92, 0.0, Vector3(1.8, 1.2, 1.8), "wood_planks_normal", 0.60)
	var block_mat := ProceduralTextures.make_material("concrete", Color(0.48, 0.50, 0.49), 0.92, 0.0, Vector3(1.2, 1.2, 1.2), "concrete_normal", 0.7, true, "concrete_rough")
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.58, 0.79, 0.88, 0.46)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.10
	glass_mat.metallic = 0.25
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cloth_mat := ProceduralTextures.make_material("woven_rug", Color(0.65, 0.57, 0.44), 0.95, 0.0, Vector3(1.2, 1.2, 1.2), "woven_rug_normal", 0.5, true)

	var pile := Node3D.new()
	pile.position = Vector3(coord.x, y, coord.y)
	pile.rotation.y = -0.32

	# Foundations: old planks and two concrete blocks; clearly demolition timber, not a crate.
	for plank_i in range(3):
		var plank := _make_box(Vector3(1.72 - float(plank_i) * 0.10, 0.075, 0.28), plank_mat,
			Vector3(-0.06 + float(plank_i) * 0.05, 0.06 + float(plank_i) * 0.08, 0.42))
		plank.rotation.y = -0.18 + float(plank_i) * 0.11
		pile.add_child(plank)
	for block_x: float in [-0.63, 0.61]:
		pile.add_child(_make_box(Vector3(0.34, 0.24, 0.28), block_mat, Vector3(block_x, 0.12, 0.36)))

	# Three mismatched old sash windows leaning together under a folded canvas
	var frame_a := _make_old_window(pile, frame_mat, glass_mat)
	frame_a.position = Vector3(-0.42, 0.30, 0.09)
	frame_a.rotation = Vector3(-0.07, 0.12, 0.17)
	var frame_b := _make_old_window(pile, frame_mat, glass_mat)
	frame_b.position = Vector3(0.30, 0.28, 0.03)
	frame_b.rotation = Vector3(-0.05, -0.10, -0.19)
	frame_b.scale = Vector3(0.92, 0.88, 1.0)
	var frame_c := _make_old_window(pile, frame_mat, glass_mat)
	frame_c.position = Vector3(-0.02, 0.78, -0.14)
	frame_c.rotation = Vector3(0.20, 0.04, 0.03)
	frame_c.scale = Vector3(0.84, 0.72, 1.0)

	var canvas := _make_box(Vector3(0.86, 0.035, 0.60), cloth_mat, Vector3(0.12, 0.32, 0.38))
	canvas.rotation = Vector3(0.10, 0.28, -0.06)
	pile.add_child(canvas)
	var brace := _make_box(Vector3(0.09, 1.18, 0.09), plank_mat, Vector3(0.66, 0.64, -0.03))
	brace.rotation.z = -0.23
	pile.add_child(brace)

	_root.add_child(pile)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 1.50, Color(0.80, 0.72, 0.56, 0.30))
	var pile_name := "老巷旧窗料堆" if biome_id == "rainy_rooftop" else "旧屋窗框料堆"
	nodes.append({
		"id": "old_window_pile",
		"kind": "landmark",
		"name": pile_name,
		"required_tool": "axe",
		"action_verb": "劈拆",
		"hits_needed": 3,
		"hits_done": 0,
		"debris_color": Color(0.66, 0.52, 0.36),
		"position": Vector3(coord.x, y + 0.95, coord.y),
		"base_pos": pile.position,
		"visual_root": pile,
		"breakaway_parts": [frame_c, frame_b, frame_a],
		"shake_timer": 0.0,
		"drops": ["driftwood", "salvaged_glass", "rough_fabric"],
		"drop_count": 3,
		"relic_id": "relic_stained_glass",
		"journal_stat": "expeditionsCleared",
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(0.82, 0.74, 0.57),
		"cooldown_on_complete": 75.0,
		"cooldown": 0.0,
		"active": true,
	})


func _create_tide_wrack(terrain: TerrainLake, coord: Vector2, biome_id: String) -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var drift_mat := ProceduralTextures.make_material("bark", Color(0.59, 0.54, 0.46), 0.94, 0.0, Vector3(1.0, 1.4, 1.0), "bark_normal", 0.55)
	var dark_wood := ProceduralTextures.make_material("bark", Color(0.38, 0.33, 0.28), 0.95, 0.0, Vector3(1.0, 1.3, 1.0), "bark_normal", 0.55)
	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.64, 0.60, 0.49)
	net_mat.roughness = 0.96
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.49, 0.80, 0.88, 0.70)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.15
	var amber_glass := StandardMaterial3D.new()
	amber_glass.albedo_color = Color(0.82, 0.60, 0.27, 0.78)
	amber_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber_glass.roughness = 0.12
	var rust_mat := StandardMaterial3D.new()
	rust_mat.albedo_color = Color(0.42, 0.33, 0.25)
	rust_mat.roughness = 0.84
	rust_mat.metallic = 0.32
	var stone_mat := ProceduralTextures.make_material("stone_wall", Color(0.49, 0.52, 0.52), 0.92, 0.0, Vector3(1.3, 1.3, 1.3), "stone_wall_normal", 0.7)

	var wrack := Node3D.new()
	wrack.position = Vector3(coord.x, y, coord.y)
	wrack.rotation.y = 0.18

	# Pale driftwood washed up in a loose tangle
	_make_cyl(wrack, 0.090, 0.060, 2.45, drift_mat, Vector3(-0.10, 0.16, 0.10), Vector3(0.06, 0.36, 1.48), 9)
	_make_cyl(wrack, 0.068, 0.048, 1.85, dark_wood, Vector3(0.22, 0.26, -0.08), Vector3(0.10, -0.25, 1.32), 9)
	_make_cyl(wrack, 0.042, 0.026, 1.30, drift_mat, Vector3(-0.18, 0.09, 0.42), Vector3(0.05, 0.20, 1.68), 8)
	_make_cyl(wrack, 0.032, 0.016, 0.85, drift_mat, Vector3(0.50, 0.35, 0.26), Vector3(0.55, 0.25, 0.95), 7)
	# A frayed fishing net, drawn as a light woven grid lying over the timber
	var net_pivot := Node3D.new()
	net_pivot.position = Vector3(0.05, 0.075, 0.22)
	net_pivot.rotation.y = 0.30
	wrack.add_child(net_pivot)
	for net_i in range(5):
		var nz := -0.44 + float(net_i) * 0.22
		var lift := sin(float(net_i) * 1.7) * 0.022
		_wire_between(net_pivot, Vector3(-0.72, 0.012 + lift, nz), Vector3(0.72, 0.020 + lift, nz + 0.04), net_mat, 0.011)
	for net_j in range(7):
		var nx := -0.72 + float(net_j) * 0.24
		_wire_between(net_pivot, Vector3(nx, 0.016, -0.44), Vector3(nx + 0.03, 0.020, 0.44), net_mat, 0.010)
	# Sea-worn glass chunks, one amber bottle shoulder, and an old tin
	var glass_positions: Array[Vector4] = [
		Vector4(0.60, 0.085, 0.34, 0.24),
		Vector4(0.78, 0.07, 0.08, -0.35),
		Vector4(-0.58, 0.075, 0.12, 0.65),
	]
	for gi in range(glass_positions.size()):
		var gv: Vector4 = glass_positions[gi]
		var gm := BoxMesh.new()
		gm.size = Vector3(0.22, 0.055, 0.13)
		var glass_mi := MeshInstance3D.new()
		glass_mi.mesh = gm
		glass_mi.material_override = amber_glass if gi == 1 else glass_mat
		glass_mi.position = Vector3(gv.x, gv.y, gv.z)
		glass_mi.rotation = Vector3(0.05, gv.w, 0.14)
		wrack.add_child(glass_mi)
	_make_cyl(wrack, 0.095, 0.095, 0.23, rust_mat, Vector3(-0.76, 0.10, 0.34), Vector3(0.08, 0.62, 1.52), 10)
	for rock_i in range(2):
		var rock_mesh := SphereMesh.new()
		rock_mesh.radius = 0.22 - float(rock_i) * 0.05
		rock_mesh.height = 0.28 - float(rock_i) * 0.05
		rock_mesh.radial_segments = 7
		rock_mesh.rings = 4
		var rock := MeshInstance3D.new()
		rock.mesh = rock_mesh
		rock.material_override = stone_mat
		rock.position = Vector3(0.82 - float(rock_i) * 0.30, 0.09, -0.34 + float(rock_i) * 0.16)
		wrack.add_child(rock)

	_root.add_child(wrack)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 1.30, Color(0.50, 0.76, 0.78, 0.30))
	var wrack_name := "水岸潮线拾遗"
	match biome_id:
		"rainy_rooftop":
			wrack_name = "江岸潮线拾遗"
		"coastal_lighthouse":
			wrack_name = "海滩潮线拾遗"
		"lakeside":
			wrack_name = "湖岸潮线拾遗"
		"bamboo_valley", "autumn_valley":
			wrack_name = "溪岸潮线拾遗"
		"snowy_mountain":
			wrack_name = "雪岸冲积拾遗"
	nodes.append({
		"id": "tide_wrack",
		"kind": "wrack",
		"name": wrack_name,
		"required_tool": "",
		"action_verb": "拾取",
		"hits_needed": 1,
		"hits_done": 0,
		"debris_color": Color(0.66, 0.84, 0.84),
		"position": Vector3(coord.x, y + 0.34, coord.y),
		"base_pos": wrack.position,
		"visual_root": wrack,
		"shake_timer": 0.0,
		"drops": ["driftwood", "salvaged_glass", "rough_fabric"],
		"drop_count": 3,
		"relic_id": "relic_postcard",
		"journal_stat": "stormCratesOpened",
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(0.55, 0.79, 0.80),
		"cooldown_on_complete": 65.0,
		"cooldown": 0.0,
		"active": true,
	})


func _create_windfall_tangle(terrain: TerrainLake, coord: Vector2, _biome_id: String) -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var bark_mat := ProceduralTextures.make_material("bark", Color(0.36, 0.31, 0.25), 0.94, 0.0, Vector3(1.2, 2.8, 1.2), "bark_normal", 0.62)
	var heartwood_mat := ProceduralTextures.make_material("wood_planks", Color(0.67, 0.53, 0.37), 0.86, 0.0, Vector3(1.1, 1.1, 1.1), "wood_planks_normal", 0.48)
	var cloth_mat := ProceduralTextures.make_material("woven_rug", Color(0.37, 0.44, 0.43), 0.95, 0.0, Vector3(1.2, 1.2, 1.2), "woven_rug_normal", 0.50, true)
	var copper_mat := StandardMaterial3D.new()
	copper_mat.albedo_color = Color(0.74, 0.43, 0.23)
	copper_mat.roughness = 0.30
	copper_mat.metallic = 0.82
	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.07, 0.08, 0.09)
	cable_mat.roughness = 0.74

	var fall := Node3D.new()
	fall.position = Vector3(coord.x, y, coord.y)
	fall.rotation.y = 0.35

	# Root plate torn out of the soil, then the long trunk lying diagonally
	var root_board := Node3D.new()
	root_board.position = Vector3(-1.78, 0.66, 0.0)
	fall.add_child(root_board)
	_make_cyl(root_board, 0.52, 0.42, 0.18, bark_mat, Vector3.ZERO, Vector3(0.0, 0.0, PI * 0.5), 10)
	for root_i in range(7):
		var ra := -1.25 + float(root_i) * 0.42
		var tip := Vector3(-0.05 + float(root_i % 2) * 0.10, cos(ra) * 0.94, sin(ra) * 0.94)
		_wire_between(root_board, Vector3(0.0, cos(ra) * 0.25, sin(ra) * 0.25), tip, bark_mat, 0.055)
		_wire_between(root_board, tip, tip + Vector3(-0.18 + float(root_i % 3) * 0.13, cos(ra) * 0.22, sin(ra) * 0.22), bark_mat, 0.027)
	_make_cyl(fall, 0.24, 0.15, 4.25, bark_mat, Vector3(0.23, 0.60, 0.0), Vector3(0.0, 0.0, 1.50), 11)
	_make_cyl(fall, 0.195, 0.185, 0.075, heartwood_mat, Vector3(2.35, 1.01, 0.0), Vector3(0.0, 0.0, 1.50), 11)
	# A snapped limb stump and splintered strips along the trunk
	_make_cyl(fall, 0.075, 0.040, 0.62, bark_mat, Vector3(0.42, 0.78, 0.28), Vector3(0.92, 0.25, 0.20), 8)
	var heart_strip := _make_box(Vector3(0.86, 0.07, 0.11), heartwood_mat, Vector3(-0.38, 0.57, -0.19))
	heart_strip.rotation = Vector3(0.3, 0.2, 0.10)
	fall.add_child(heart_strip)

	# Stage 1 broken limb
	var part_a := Node3D.new()
	part_a.name = "BrokenLimbA"
	fall.add_child(part_a)
	_make_cyl(part_a, 0.088, 0.035, 1.28, bark_mat, Vector3(-0.10, 0.72, 0.28), Vector3(1.04, 0.24, 0.16), 8)
	_wire_between(part_a, Vector3(-0.42, 0.60, 0.27), Vector3(-0.20, 0.92, 0.73), bark_mat, 0.036)
	# Stage 2 second branch and splinters
	var part_b := Node3D.new()
	part_b.name = "BrokenLimbB"
	fall.add_child(part_b)
	_make_cyl(part_b, 0.066, 0.026, 0.98, bark_mat, Vector3(0.92, 0.72, -0.20), Vector3(-0.86, 0.18, 0.12), 8)
	var splinter := _make_box(Vector3(0.42, 0.055, 0.06), heartwood_mat, Vector3(0.26, 0.50, -0.20))
	splinter.rotation.z = 0.28
	part_b.add_child(splinter)
	# Stage 3: torn tarp and the old signal cable tangled in the crown
	var part_c := Node3D.new()
	part_c.name = "TarpAndCable"
	fall.add_child(part_c)
	var tarp := _make_box(Vector3(0.68, 0.028, 0.46), cloth_mat, Vector3(0.34, 1.17, 0.03))
	tarp.rotation = Vector3(0.44, 0.22, 0.10)
	part_c.add_child(tarp)
	_wire_chain(part_c, [Vector3(0.10, 1.18, 0.10), Vector3(0.46, 1.10, -0.24), Vector3(0.90, 1.16, -0.06), Vector3(1.30, 1.01, -0.18)], cable_mat, 0.022)
	_wire_chain(part_c, [Vector3(0.96, 1.06, -0.18), Vector3(1.12, 0.88, -0.30), Vector3(1.28, 0.73, -0.32)], copper_mat, 0.018)
	# Some small splinters already on the ground
	for debris_i in range(5):
		var sp := _make_box(Vector3(0.28, 0.045, 0.065), heartwood_mat,
			Vector3(-0.7 + float(debris_i) * 0.52, 0.075, 0.58 + sin(float(debris_i) * 1.8) * 0.12))
		sp.rotation = Vector3(0.06, float(debris_i) * 0.63, 0.10 * sin(float(debris_i)))
		fall.add_child(sp)

	_root.add_child(fall)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 1.80, Color(0.76, 0.62, 0.44, 0.30))
	nodes.append({
		"id": "windfall_tangle",
		"kind": "windfall",
		"name": "风倒木与断线",
		"required_tool": "axe",
		"action_verb": "截取",
		"hits_needed": 3,
		"hits_done": 0,
		"debris_color": Color(0.66, 0.50, 0.34),
		"position": Vector3(coord.x, y + 0.95, coord.y),
		"base_pos": fall.position,
		"visual_root": fall,
		"breakaway_parts": [part_a, part_b, part_c],
		"shake_timer": 0.0,
		"drops": ["driftwood", "driftwood", "rough_fabric", "copper_wire"],
		"drop_count": 4,
		"relic_id": "",
		"journal_stat": "",
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(0.78, 0.65, 0.45),
		"cooldown_on_complete": 70.0,
		"cooldown": 0.0,
		"active": true,
	})


func _find_landmark_spot(terrain: TerrainLake, preferred: Vector2) -> Vector2:
	var offsets: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(6.0, 0.0),
		Vector2(-6.0, 0.0),
		Vector2(0.0, 6.0),
		Vector2(0.0, -6.0),
		Vector2(6.0, 6.0),
		Vector2(-6.0, -6.0),
	]
	for off: Vector2 in offsets:
		var c := _find_open_land_spot(terrain, preferred + off, 3.2)
		var too_close := false
		for node: Dictionary in nodes:
			var np: Vector3 = node["position"]
			if Vector2(np.x - c.x, np.z - c.y).length() < 6.5:
				too_close = true
				break
		if not too_close:
			return c
	return _find_safe_land_spot(terrain, preferred)


func _create_biome_landmark(terrain: TerrainLake, coord: Vector2, def: Dictionary) -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var root := Node3D.new()
	root.position = Vector3(coord.x, y, coord.y)
	_root.add_child(root)
	var breakaway: Array = []
	match str(def["id"]):
		"old_pier":
			breakaway = _build_old_pier(root)
		"frozen_kiosk":
			breakaway = _build_frozen_kiosk(root)
		"orchard_cart":
			breakaway = _build_orchard_cart(root)
		"shipwreck":
			breakaway = _build_shipwreck(root)
		"stone_lantern_pavilion":
			breakaway = _build_stone_lantern_pavilion(root)
		"rooftop_water_tank":
			breakaway = _build_rooftop_water_tank(root)
	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 2.35, Color(1.0, 0.82, 0.52, 0.42))
	var drops: Array = def["drops"]
	nodes.append({
		"id": str(def["id"]),
		"kind": "biome_landmark",
		"name": str(def["name"]),
		"required_tool": str(def["tool"]),
		"action_verb": str(def["verb"]),
		"hits_needed": 3,
		"hits_done": 0,
		"debris_color": def["debris"],
		"position": Vector3(coord.x, y + 1.0, coord.y),
		"base_pos": root.position,
		"visual_root": root,
		"breakaway_parts": breakaway,
		"shake_timer": 0.0,
		"drops": drops,
		"drop_count": drops.size(),
		"relic_id": str(def["relic_id"]),
		"journal_stat": "biomeLandmarksCleared",
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(1.0, 0.82, 0.52),
		"cooldown_on_complete": 0.0,
		"cooldown": 0.0,
		"collected_day": -1,
		"active": true,
	})


func _create_snow_hidden_relic(terrain: TerrainLake, trail_origin: Vector2) -> void:
	var coord := _find_landmark_spot(terrain, trail_origin + Vector2(11.5, 12.5))
	var y := terrain.get_height_at(coord.x, coord.y)
	var root := Node3D.new()
	root.name = "SnowHiddenRelic"
	root.position = Vector3(coord.x, y, coord.y)
	_root.add_child(root)

	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.92, 0.95, 0.99)
	snow_mat.roughness = 0.78
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.90, 0.68, 0.30)
	brass_mat.metallic = 0.75
	brass_mat.roughness = 0.32
	brass_mat.emission_enabled = true
	brass_mat.emission = Color(0.62, 0.44, 0.16)
	brass_mat.emission_energy_multiplier = 0.25

	var mound_mesh := SphereMesh.new()
	mound_mesh.radius = 0.46
	mound_mesh.height = 0.36
	var mound := MeshInstance3D.new()
	mound.mesh = mound_mesh
	mound.material_override = snow_mat
	mound.position = Vector3(0.0, 0.08, 0.0)
	mound.scale = Vector3(1.15, 0.62, 1.0)
	root.add_child(mound)

	# Brass bell peeking out of the snow drift
	_make_cyl(root, 0.075, 0.135, 0.22, brass_mat, Vector3(0.04, 0.24, 0.02), Vector3(0.22, 0.4, -0.18), 12)
	_make_cyl(root, 0.022, 0.022, 0.09, brass_mat, Vector3(0.07, 0.39, -0.02), Vector3(0.22, 0.4, -0.18), 8)
	var clapper_mesh := SphereMesh.new()
	clapper_mesh.radius = 0.042
	clapper_mesh.height = 0.075
	var clapper := MeshInstance3D.new()
	clapper.mesh = clapper_mesh
	clapper.material_override = brass_mat
	clapper.position = Vector3(0.05, 0.14, 0.05)
	root.add_child(clapper)

	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.86, 0.58)
	glow.light_energy = 1.1
	glow.omni_range = 3.4
	glow.position = Vector3(0.0, 0.62, 0.0)
	root.add_child(glow)

	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 1.5, Color(0.82, 0.92, 1.0, 0.45))
	var trail_root := _build_snow_relic_trail(terrain, trail_origin, coord)
	_root.add_child(trail_root)
	nodes.append({
		"id": "snow_buried_relic",
		"kind": "weather_relic",
		"name": "雪地埋藏的旧铜铃",
		"required_tool": "",
		"action_verb": "拂雪拾起",
		"hits_needed": 1,
		"hits_done": 0,
		"debris_color": Color(0.86, 0.92, 0.98),
		"position": Vector3(coord.x, y + 0.42, coord.y),
		"base_pos": root.position,
		"visual_root": root,
		"trail_root": trail_root,
		"shake_timer": 0.0,
		"drops": ["copper_wire", "salvaged_glass"],
		"drop_count": 2,
		"next_drop_idx": 0,
		"relic_id": "relic_snow_bell",
		"journal_stat": "weatherRelicsFound",
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(0.82, 0.92, 1.0),
		"cooldown_on_complete": 0.0,
		"cooldown": 0.0,
		"collected_day": -1,
		"active": true,
		"weather_required": "snow",
	})


func _build_snow_relic_trail(terrain: TerrainLake, origin: Vector2, target: Vector2) -> Node3D:
	var trail := Node3D.new()
	trail.name = "SnowRelicTrail"
	trail.visible = false
	var delta := target - origin
	var total := delta.length()
	if total < 2.0:
		return trail
	var dir := delta / total
	var perp := Vector2(-dir.y, dir.x)
	var start := origin + dir * 3.6
	var end := target - dir * 1.6
	var steps := 18
	var soft_tex := ProceduralTextures.create_soft_circle_texture(24)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.19, 0.34)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = soft_tex
	mat.albedo_color = Color(0.72, 0.83, 0.96, 0.62)
	mat.roughness = 0.95
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var yaw := atan2(-dir.x, -dir.y)
	for i in range(steps):
		var t := float(i) / float(steps - 1)
		var curve := sin(t * PI) * 1.15 + sin(t * PI * 2.0) * 0.35
		var p := start.lerp(end, t) + perp * curve
		if terrain.is_water_blocked(p.x, p.y):
			continue
		var gy := terrain.get_height_at(p.x, p.y)
		if gy < TerrainLake.WATER_LEVEL + 0.12:
			continue
		var side := 0.14 if i % 2 == 0 else -0.14
		var px := p.x + perp.x * side
		var pz := p.y + perp.y * side
		var py := terrain.get_height_at(px, pz) + 0.032
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.position = Vector3(px, py, pz)
		mi.rotation = Vector3(-PI * 0.5, yaw, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail.add_child(mi)
	return trail


func _build_old_pier(root: Node3D) -> Array:
	var wood := ProceduralTextures.make_material("wood_planks", Color(0.60, 0.52, 0.43), 0.90, 0.0, Vector3(2.0, 2.0, 2.0), "wood_planks_normal", 0.55)
	var dark := ProceduralTextures.make_material("wood_planks", Color(0.42, 0.35, 0.28), 0.94, 0.0, Vector3(2.0, 2.0, 2.0), "wood_planks_normal", 0.6)
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.72, 0.62, 0.44)
	rope_mat.roughness = 0.95
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.86, 0.56, 0.9)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.74, 0.36)
	lamp_mat.emission_energy_multiplier = 1.4
	root.rotation.y = 0.35
	for i in range(6):
		var plank := _make_box(Vector3(1.5, 0.08, 0.42), wood, Vector3(0.0, 0.44, float(i) * 0.46))
		plank.rotation.z = 0.045 * sin(float(i) * 1.4)
		root.add_child(plank)
	for p: Vector2 in [Vector2(-0.62, 0.1), Vector2(0.62, 0.1), Vector2(-0.62, 1.35), Vector2(0.62, 1.35), Vector2(0.15, 2.45)]:
		_make_cyl(root, 0.09, 0.075, 1.0, dark, Vector3(p.x, 0.38, p.y), Vector3(0.05 * sin(p.y * 3.0), 0.0, 0.06 * cos(p.y * 5.0)))
	root.add_child(_make_box(Vector3(1.7, 0.10, 0.12), dark, Vector3(0.0, 0.34, 0.35)))
	root.add_child(_make_box(Vector3(1.7, 0.10, 0.12), dark, Vector3(0.0, 0.34, 1.9)))
	var broken := _make_box(Vector3(0.78, 0.08, 0.42), dark, Vector3(0.44, 0.50, 2.62))
	broken.rotation = Vector3(0.12, 0.28, -0.34)
	root.add_child(broken)
	_make_cyl(root, 0.20, 0.20, 0.10, rope_mat, Vector3(-0.72, 0.99, 1.9), Vector3.ZERO, 12)
	root.add_child(_make_box(Vector3(0.14, 1.15, 0.14), dark, Vector3(0.70, 1.0, 1.55)))
	root.add_child(_make_box(Vector3(0.20, 0.24, 0.20), lamp_mat, Vector3(0.70, 1.66, 1.55)))
	return [broken]


func _build_frozen_kiosk(root: Node3D) -> Array:
	var wood := ProceduralTextures.make_material("wood_planks", Color(0.47, 0.44, 0.42), 0.92, 0.0, Vector3(1.8, 1.8, 1.8), "wood_planks_normal", 0.6)
	var roof := ProceduralTextures.make_material("roof_shingles", Color(0.44, 0.56, 0.60), 0.72, 0.25, Vector3(2.0, 2.0, 2.0))
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color(0.93, 0.96, 0.99)
	snow.roughness = 0.72
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.74, 0.90, 0.98, 0.72)
	ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice.roughness = 0.08
	ice.metallic = 0.2
	root.rotation.y = -0.42
	root.add_child(_make_box(Vector3(1.7, 0.14, 1.15), wood, Vector3(0.0, 0.07, 0.0)))
	for x: float in [-0.72, 0.72]:
		root.add_child(_make_box(Vector3(0.13, 2.05, 0.13), wood, Vector3(x, 1.08, -0.42)))
		root.add_child(_make_box(Vector3(0.11, 1.55, 0.11), wood, Vector3(x, 0.85, 0.36)))
	root.add_child(_make_box(Vector3(1.55, 0.10, 0.95), wood, Vector3(0.0, 2.12, 0.0)))
	var awning := _make_box(Vector3(1.95, 0.09, 1.35), roof, Vector3(0.0, 2.30, 0.08))
	awning.rotation.x = 0.16
	root.add_child(awning)
	var snow_cap := _make_box(Vector3(1.90, 0.11, 1.22), snow, Vector3(0.0, 2.40, 0.08))
	snow_cap.rotation.x = 0.16
	root.add_child(snow_cap)
	root.add_child(_make_box(Vector3(1.05, 0.72, 0.06), wood, Vector3(0.0, 1.42, -0.38)))
	for i in range(3):
		var note := _make_box(Vector3(0.20, 0.26, 0.02), snow, Vector3(-0.32 + float(i) * 0.30, 1.44 + 0.04 * sin(float(i) * 2.0), -0.34))
		note.rotation.z = 0.08 * (float(i) - 1.0)
		root.add_child(note)
	for i in range(5):
		var ic := _make_cyl(root, 0.012, 0.045, 0.34 + 0.08 * float(i % 3), ice, Vector3(-0.72 + float(i) * 0.36, 2.10, 0.68), Vector3(PI, 0.0, 0.0), 5)
		ic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crate := _make_box(Vector3(0.62, 0.46, 0.46), wood, Vector3(0.36, 0.38, 0.12))
	crate.rotation.y = 0.32
	root.add_child(crate)
	return [crate, snow_cap]


func _build_orchard_cart(root: Node3D) -> Array:
	var wood := ProceduralTextures.make_material("wood_planks", Color(0.62, 0.42, 0.26), 0.88, 0.0, Vector3(1.8, 1.8, 1.8), "wood_planks_normal", 0.55)
	var dark := ProceduralTextures.make_material("bark", Color(0.40, 0.30, 0.22), 0.92, 0.0, Vector3(1.6, 1.6, 1.6), "bark_normal", 0.5)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.86, 0.42, 0.18)
	leaf_mat.roughness = 0.78
	var jar_mat := StandardMaterial3D.new()
	jar_mat.albedo_color = Color(0.74, 0.40, 0.24)
	jar_mat.roughness = 0.42
	root.rotation.y = 0.55
	root.add_child(_make_box(Vector3(1.55, 0.10, 0.92), wood, Vector3(0.0, 0.62, 0.0)))
	root.add_child(_make_box(Vector3(1.55, 0.36, 0.07), wood, Vector3(0.0, 0.80, 0.46)))
	root.add_child(_make_box(Vector3(1.55, 0.36, 0.07), wood, Vector3(0.0, 0.80, -0.46)))
	for x: float in [-0.74, 0.74]:
		root.add_child(_make_box(Vector3(0.07, 0.36, 0.92), wood, Vector3(x, 0.80, 0.0)))
	for z: float in [-0.56, 0.56]:
		_make_cyl(root, 0.42, 0.42, 0.09, dark, Vector3(0.18, 0.43, z), Vector3(PI * 0.5, 0.0, 0.0), 14)
		_make_cyl(root, 0.11, 0.11, 0.12, wood, Vector3(0.18, 0.43, z), Vector3(PI * 0.5, 0.0, 0.0), 10)
	for z: float in [-0.32, 0.32]:
		var shaft := _make_box(Vector3(1.45, 0.07, 0.07), wood, Vector3(-1.28, 0.38, z))
		shaft.rotation.z = 0.24
		root.add_child(shaft)
	var crate_a := _make_box(Vector3(0.52, 0.44, 0.52), wood, Vector3(-0.42, 0.90, 0.08))
	crate_a.rotation.y = 0.22
	root.add_child(crate_a)
	var crate_b := _make_box(Vector3(0.46, 0.38, 0.46), dark, Vector3(0.22, 0.86, -0.12))
	crate_b.rotation = Vector3(0.08, -0.34, 0.14)
	root.add_child(crate_b)
	_make_cyl(root, 0.13, 0.10, 0.24, jar_mat, Vector3(0.56, 0.82, 0.20), Vector3(0.22, 0.0, -0.30), 10)
	for i in range(9):
		var a := float(i) * 0.71
		var r := 0.85 + 0.35 * float(i % 3)
		var leaf := _make_box(Vector3(0.16, 0.025, 0.11), leaf_mat, Vector3(cos(a) * r, 0.04, sin(a) * r))
		leaf.rotation.y = a * 1.7
		root.add_child(leaf)
	return [crate_b, crate_a]


func _build_shipwreck(root: Node3D) -> Array:
	var hull := ProceduralTextures.make_material("wood_planks", Color(0.42, 0.36, 0.30), 0.92, 0.0, Vector3(2.0, 2.0, 2.0), "wood_planks_normal", 0.65)
	var pale := ProceduralTextures.make_material("wood_planks", Color(0.62, 0.57, 0.48), 0.90, 0.0, Vector3(2.0, 2.0, 2.0), "wood_planks_normal", 0.55)
	var cloth := ProceduralTextures.make_material("woven_rug", Color(0.82, 0.78, 0.68), 0.95, 0.0, Vector3(1.5, 1.5, 1.5), "woven_rug_normal", 0.5, true)
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.66, 0.56, 0.40)
	rope_mat.roughness = 0.95
	root.rotation = Vector3(0.10, -0.62, 0.16)
	root.add_child(_make_box(Vector3(3.1, 0.18, 0.9), hull, Vector3(0.0, 0.28, 0.0)))
	for i in range(5):
		var t := float(i) - 2.0
		var x := t * 0.62
		var h := 1.25 - absf(t) * 0.18
		var rib_a := _make_box(Vector3(0.12, h, 0.12), pale, Vector3(x, 0.30 + h * 0.42, -0.52))
		rib_a.rotation.x = -0.32
		root.add_child(rib_a)
		var rib_b := _make_box(Vector3(0.12, h * 0.85, 0.12), hull, Vector3(x, 0.30 + h * 0.36, 0.52))
		rib_b.rotation.x = 0.30
		root.add_child(rib_b)
	root.add_child(_make_box(Vector3(2.8, 0.34, 0.09), hull, Vector3(-0.05, 0.88, -0.74)))
	root.add_child(_make_box(Vector3(2.6, 0.30, 0.09), pale, Vector3(0.1, 0.60, 0.80)))
	var fallen := _make_box(Vector3(1.5, 0.32, 0.09), hull, Vector3(1.05, 0.30, 1.18))
	fallen.rotation = Vector3(0.25, 0.4, -0.12)
	root.add_child(fallen)
	_make_cyl(root, 0.11, 0.08, 2.6, pale, Vector3(-0.35, 1.9, 0.0), Vector3(0.0, 0.0, 0.42), 10)
	var sail := _make_box(Vector3(1.15, 0.95, 0.04), cloth, Vector3(0.28, 1.82, 0.12))
	sail.rotation = Vector3(0.18, 0.12, -0.32)
	root.add_child(sail)
	_make_cyl(root, 0.09, 0.07, 1.45, hull, Vector3(1.5, 0.98, 0.0), Vector3(0.0, 0.0, -0.18), 8)
	_make_cyl(root, 0.22, 0.22, 0.12, rope_mat, Vector3(-1.1, 0.50, 0.36), Vector3.ZERO, 12)
	_wire_between(root, Vector3(1.5, 1.62, 0.0), Vector3(-0.35, 2.55, 0.0), rope_mat, 0.022)
	return [sail, fallen]


func _build_stone_lantern_pavilion(root: Node3D) -> Array:
	var stone := ProceduralTextures.make_material("stone_wall", Color(0.52, 0.56, 0.50), 0.92, 0.04, Vector3(1.6, 1.6, 1.6), "stone_wall_normal", 0.78)
	var tile := ProceduralTextures.make_material("roof_shingles", Color(0.30, 0.34, 0.36), 0.80, 0.08, Vector3(2.0, 2.0, 2.0))
	var bamboo := StandardMaterial3D.new()
	bamboo.albedo_color = Color(0.50, 0.64, 0.38)
	bamboo.roughness = 0.62
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.86, 0.56)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.74, 0.38)
	glow.emission_energy_multiplier = 1.6
	root.rotation.y = 0.28
	root.add_child(_make_box(Vector3(2.3, 0.2, 2.1), stone, Vector3(0.0, 0.10, 0.0)))
	for x: float in [-0.82, 0.82]:
		root.add_child(_make_box(Vector3(0.46, 0.22, 0.46), stone, Vector3(x, 0.31, 0.0)))
		_make_cyl(root, 0.14, 0.12, 0.78, stone, Vector3(x, 0.80, 0.0), Vector3.ZERO, 8)
		root.add_child(_make_box(Vector3(0.42, 0.10, 0.42), stone, Vector3(x, 1.23, 0.0)))
		root.add_child(_make_box(Vector3(0.30, 0.30, 0.30), glow, Vector3(x, 1.43, 0.0)))
		_make_cyl(root, 0.40, 0.08, 0.26, tile, Vector3(x, 1.72, 0.0), Vector3(0.0, PI * 0.25, 0.0), 4)
	root.add_child(_make_box(Vector3(2.4, 0.13, 0.24), tile, Vector3(0.0, 2.02, 0.0)))
	var roof_a := _make_box(Vector3(2.6, 0.09, 1.0), tile, Vector3(0.0, 2.22, 0.32))
	roof_a.rotation.x = 0.42
	root.add_child(roof_a)
	var roof_b := _make_box(Vector3(2.6, 0.09, 1.0), tile, Vector3(0.0, 2.22, -0.32))
	roof_b.rotation.x = -0.42
	root.add_child(roof_b)
	_make_cyl(root, 0.012, 0.012, 0.34, bamboo, Vector3(0.42, 1.86, 0.44), Vector3.ZERO, 5)
	for i in range(3):
		var tube := _make_cyl(root, 0.022, 0.022, 0.20 + 0.05 * float(i), bamboo, Vector3(0.30 + float(i) * 0.12, 1.60, 0.44), Vector3(0.0, 0.0, 0.08 * (float(i) - 1.0)), 6)
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var block := _make_box(Vector3(0.52, 0.36, 0.44), stone, Vector3(-0.95, 0.40, 0.86))
	block.rotation = Vector3(0.2, 0.5, 0.12)
	root.add_child(block)
	return [block, roof_a, roof_b]


func _build_rooftop_water_tank(root: Node3D) -> Array:
	var steel := ProceduralTextures.make_material("roof_shingles", Color(0.46, 0.52, 0.56), 0.68, 0.42, Vector3(2.0, 2.0, 2.0))
	var rust := ProceduralTextures.make_material("concrete", Color(0.58, 0.38, 0.28), 0.78, 0.36, Vector3(1.6, 1.6, 1.6), "concrete_normal", 0.7, true, "concrete_rough")
	var wood := ProceduralTextures.make_material("wood_planks", Color(0.48, 0.42, 0.36), 0.92, 0.0, Vector3(1.8, 1.8, 1.8), "wood_planks_normal", 0.6)
	var neon := StandardMaterial3D.new()
	neon.albedo_color = Color(1.0, 0.48, 0.32)
	neon.emission_enabled = true
	neon.emission = Color(1.0, 0.42, 0.26)
	neon.emission_energy_multiplier = 1.8
	root.rotation.y = -0.5
	for p: Vector2 in [Vector2(-0.72, -0.72), Vector2(0.72, -0.72), Vector2(-0.72, 0.72), Vector2(0.72, 0.72)]:
		root.add_child(_make_box(Vector3(0.12, 1.25, 0.12), rust, Vector3(p.x, 0.62, p.y)))
	root.add_child(_make_box(Vector3(1.75, 0.10, 1.75), rust, Vector3(0.0, 1.24, 0.0)))
	for i in range(5):
		var slat := _make_box(Vector3(0.16, 1.05, 0.05), wood, Vector3(-0.56 + float(i) * 0.28, 1.86, 0.86))
		slat.rotation.x = -0.09
		root.add_child(slat)
	_make_cyl(root, 0.84, 0.84, 1.55, steel, Vector3(0.0, 2.05, 0.0), Vector3.ZERO, 14)
	_make_cyl(root, 0.86, 0.86, 0.10, rust, Vector3(0.0, 1.44, 0.0), Vector3.ZERO, 14)
	_make_cyl(root, 0.14, 0.78, 0.42, steel, Vector3(0.0, 3.02, 0.0), Vector3.ZERO, 14)
	_make_cyl(root, 0.07, 0.07, 1.15, rust, Vector3(0.96, 1.42, 0.2), Vector3.ZERO, 8)
	_make_cyl(root, 0.07, 0.07, 0.55, rust, Vector3(0.99, 0.86, 0.48), Vector3(PI * 0.5, 0.0, 0.0), 8)
	var sign_frame := _make_box(Vector3(0.10, 1.15, 0.86), wood, Vector3(-1.18, 0.62, 0.30))
	sign_frame.rotation = Vector3(0.0, 0.0, 0.18)
	root.add_child(sign_frame)
	for i in range(3):
		var tube := _make_box(Vector3(0.05, 0.72, 0.06), neon, Vector3(-1.06 - 0.04 * float(i), 0.66 + 0.02 * float(i), 0.02 + float(i) * 0.28))
		tube.rotation.z = 0.18
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(tube)
	var ladder := _make_box(Vector3(0.08, 1.65, 0.30), rust, Vector3(0.88, 1.35, -0.78))
	ladder.rotation.z = -0.16
	root.add_child(ladder)
	return [ladder, sign_frame]


func _make_old_window(parent: Node3D, frame_mat: Material, glass_mat: Material) -> Node3D:
	var win := Node3D.new()
	var w := 1.08
	var h := 1.42
	var bar := 0.085
	var depth := 0.105
	win.add_child(_make_box(Vector3(bar, h, depth), frame_mat, Vector3(-w * 0.5 + bar * 0.5, h * 0.5, 0.0)))
	win.add_child(_make_box(Vector3(bar, h, depth), frame_mat, Vector3(w * 0.5 - bar * 0.5, h * 0.5, 0.0)))
	win.add_child(_make_box(Vector3(w, bar, depth), frame_mat, Vector3(0.0, bar * 0.5, 0.0)))
	win.add_child(_make_box(Vector3(w, bar, depth), frame_mat, Vector3(0.0, h - bar * 0.5, 0.0)))
	win.add_child(_make_box(Vector3(w - bar * 1.6, bar * 0.62, depth * 0.72), frame_mat, Vector3(0.0, h * 0.50, 0.0)))
	win.add_child(_make_box(Vector3(bar * 0.62, h - bar * 1.6, depth * 0.72), frame_mat, Vector3(0.0, h * 0.5, 0.0)))
	var pane := BoxMesh.new()
	pane.size = Vector3(w - bar * 1.5, h - bar * 1.5, 0.022)
	var pane_mi := MeshInstance3D.new()
	pane_mi.mesh = pane
	pane_mi.material_override = glass_mat
	pane_mi.position = Vector3(0.0, h * 0.5, 0.012)
	pane_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	win.add_child(pane_mi)
	parent.add_child(win)
	return win


func _make_cyl(parent: Node3D, bottom_radius: float, top_radius: float, height: float, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, radial: int = 8) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom_radius
	mesh.top_radius = top_radius
	mesh.height = height
	mesh.radial_segments = radial
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _wire_between(parent: Node3D, a: Vector3, b: Vector3, mat: Material, radius: float = 0.025) -> MeshInstance3D:
	var delta := b - a
	var length := delta.length()
	if length < 0.002:
		return null
	var mi := _make_cyl(parent, radius, radius, length, mat, (a + b) * 0.5, Vector3.ZERO, 6)
	mi.basis = Basis(Quaternion(Vector3.UP, delta.normalized()))
	return mi


func _wire_chain(parent: Node3D, points: Array, mat: Material, radius: float = 0.025) -> void:
	for i in range(points.size() - 1):
		var pa: Vector3 = points[i]
		var pb: Vector3 = points[i + 1]
		_wire_between(parent, pa, pb, mat, radius)

func get_nearest_interactable(player_pos: Vector3, cam_forward: Vector3 = Vector3.ZERO, tools_only: bool = false) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := 4.1
	var fwd_xz := Vector2(cam_forward.x, cam_forward.z)
	if fwd_xz.length_squared() > 0.001:
		fwd_xz = fwd_xz.normalized()
	else:
		fwd_xz = Vector2.ZERO
	for node: Dictionary in nodes:
		if not is_node_available(node):
			continue
		if tools_only and str(node.get("required_tool", "")).is_empty():
			continue
		var np: Vector3 = node["position"]
		var to_xz := Vector2(np.x - player_pos.x, np.z - player_pos.z)
		var d := to_xz.length()
		if d >= best_dist:
			continue
		# When far enough to aim, the object has to be roughly in front of the
		# camera. Standing right beside it still works for a forgiving prompt.
		if fwd_xz != Vector2.ZERO and d > 1.55 and to_xz.normalized().dot(fwd_xz) < 0.08:
			continue
		best_dist = d
		best = node
	return best


func hit_node(node: Dictionary, tool_id: String) -> Dictionary:
	if not is_node_available(node):
		return {}

	var used_tool := tool_id if not tool_id.is_empty() else "hand"
	var hits_done := int(node.get("hits_done", 0)) + 1
	var hits_needed := int(node.get("hits_needed", 2))
	node["hits_done"] = hits_done
	node["shake_timer"] = 0.24

	var pos: Vector3 = node["position"]
	var debris_col: Color = node.get("debris_color", Color(0.85, 0.72, 0.48))
	_spawn_hit_burst(pos, debris_col, 14 if hits_done >= hits_needed else 7)
	# Remove one visible layer per hit so the environment visibly comes apart.
	var parts: Array = node.get("breakaway_parts", [])
	var part_i := hits_done - 1
	if part_i >= 0 and part_i < parts.size():
		var part_v: Variant = parts[part_i]
		if part_v is Node3D:
			(part_v as Node3D).visible = false

	if hits_done < hits_needed:
		return {
			"completed": false,
			"usedTool": used_tool,
			"hitsDone": hits_done,
			"hitsNeeded": hits_needed,
			"nodeName": str(node.get("name", "资源点")),
		}

	# Final hit -> award materials!
	node["hits_done"] = 0
	var kind := str(node.get("kind", "basic"))
	var drops: Array = node["drops"]
	var drop_count := int(node.get("drop_count", 2))
	var awarded: Array[Dictionary] = []
	var idx := int(node.get("next_drop_idx", 0))
	for _k in range(drop_count):
		var mat_id := str(drops[idx % drops.size()])
		idx += 1
		awarded.append({
			"materialId": mat_id,
			"label": CraftApi.get_material_name(mat_id),
			"count": 1,
		})
	node["next_drop_idx"] = idx

	var relic_id := str(node.get("relic_id", ""))
	# Each landmark yields once per in-game day and returns at dawn.
	node["collected_day"] = current_day
	node["cooldown"] = 0.0
	node["active"] = false

	return {
		"completed": true,
		"kind": kind,
		"nodeId": str(node.get("id", "")),
		"usedTool": used_tool,
		"handPickup": used_tool == "hand",
		"nodeName": str(node.get("name", "资源点")),
		"awarded": awarded,
		"relicId": relic_id,
		"journalStat": str(node.get("journal_stat", "")),
	}


func spawn_burst(origin: Vector3, col: Color, count: int) -> void:
	_spawn_hit_burst(origin, col, count)


func _spawn_hit_burst(origin: Vector3, col: Color, count: int) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.75
	for _i in range(count):
		var bm := BoxMesh.new()
		var sz := randf_range(0.055, 0.115)
		bm.size = Vector3(sz, sz * 0.7, sz * 1.2)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = mat
		mi.position = origin + Vector3(randf_range(-0.35, 0.35), randf_range(-0.1, 0.35), randf_range(-0.35, 0.35))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fx_root.add_child(mi)
		var vel := Vector3(randf_range(-2.6, 2.6), randf_range(2.2, 4.8), randf_range(-2.6, 2.6))
		_debris_chunks.append({
			"mesh": mi,
			"vel": vel,
			"life": randf_range(0.35, 0.55),
		})


func update_points(
	dt: float,
	elapsed: float,
	weather: String = "clear",
	_night_factor: float = 0.0,
	player_pos: Vector3 = Vector3.ZERO,
	player_forward: Vector3 = Vector3.FORWARD,
	_flashlight_on: bool = false
) -> void:
	current_weather = weather
	for i in range(nodes.size()):
		var node: Dictionary = nodes[i]
		var cd := float(node.get("cooldown", 0.0))
		if cd > 0.0:
			cd = maxf(0.0, cd - dt)
			node["cooldown"] = cd
		var ready_vis: bool = is_node_available(node)
		# Weather-gated nodes keep their base active flag so they can surface
		# again automatically when the weather changes.
		if str(node.get("weather_required", "")).is_empty():
			node["active"] = ready_vis
		var trail_v: Variant = node.get("trail_root", null)
		if trail_v is Node3D:
			(trail_v as Node3D).visible = ready_vis

		var vis_root: Node3D = node.get("visual_root", null)
		var ring: MeshInstance3D = node["ring_mesh"]
		if vis_root != null:
			vis_root.visible = ready_vis
		if ready_vis:
			var parts: Array = node.get("breakaway_parts", [])
			var hits_done := int(node.get("hits_done", 0))
			for pi in range(parts.size()):
				var part_v: Variant = parts[pi]
				if part_v is Node3D:
					(part_v as Node3D).visible = pi >= hits_done
			var shake_t := float(node.get("shake_timer", 0.0))
			if shake_t > 0.0:
				shake_t = maxf(0.0, shake_t - dt)
				node["shake_timer"] = shake_t
				var amp := (shake_t / 0.24) * 0.075
				var base_p: Vector3 = node["base_pos"]
				if vis_root != null:
					vis_root.position = base_p + Vector3(sin(elapsed * 58.0) * amp, absf(cos(elapsed * 44.0)) * amp * 0.45, cos(elapsed * 52.0) * amp)
			elif vis_root != null:
				vis_root.position = node["base_pos"]

		# The old tall beacons and glowing pickup halos are gone. A close, faint
		# ground ring only appears within arm's reach to help readability.
		var node_pos: Vector3 = node["position"]
		var to_node_xz := Vector2(node_pos.x - player_pos.x, node_pos.z - player_pos.z)
		var near_dist := to_node_xz.length()
		var ring_vis := ready_vis and near_dist < 8.0
		if ring_vis and near_dist > 1.35 and player_forward.length_squared() > 0.01:
			var flat_fwd := Vector2(player_forward.x, player_forward.z).normalized()
			if flat_fwd.length_squared() > 0.5 and to_node_xz.normalized().dot(flat_fwd) < 0.22:
				ring_vis = false
		ring.visible = ring_vis
		if ring_vis:
			var proximity := clampf(1.0 - near_dist / 8.0, 0.0, 1.0)
			var pulse := 0.035 + 0.035 * (0.5 + 0.5 * sin(elapsed * 2.2 + float(i) * 1.3)) + proximity * 0.045
			var rc: Color = node.get("ring_color", Color(1.0, 0.81, 0.47))
			var mat: StandardMaterial3D = node["ring_mat"]
			mat.albedo_color = Color(rc.r, rc.g, rc.b, pulse)
			mat.emission_energy_multiplier = 0.08 + proximity * 0.15
			var s := 0.96 + 0.06 * sin(elapsed * 2.4 + float(i) * 1.3)
			ring.scale = Vector3(s, 0.14, s)

	# Update 3D debris particles
	var keep: Array[Dictionary] = []
	for d: Dictionary in _debris_chunks:
		var life := float(d["life"]) - dt
		var mi: MeshInstance3D = d["mesh"]
		if life <= 0.0:
			mi.queue_free()
			continue
		var vel: Vector3 = d["vel"]
		vel.y -= 12.5 * dt
		mi.position += vel * dt
		mi.rotation += Vector3(dt * 8.0, dt * 6.5, dt * 7.2)
		mi.scale = Vector3.ONE * clampf(life * 2.2, 0.1, 1.0)
		d["vel"] = vel
		d["life"] = life
		keep.append(d)
	_debris_chunks = keep


func _make_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi
