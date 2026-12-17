class_name ScavengePoints
extends Node3D

signal storm_patrol_nudged(push_dir: Vector3)

var nodes: Array[Dictionary] = []
var _root: Node3D
var _fx_root: Node3D
var _debris_chunks: Array[Dictionary] = []

# Storm patrol guardian around the storm_crate
var _patrol_root: Node3D
var _patrol_orb: MeshInstance3D
var _patrol_mat: StandardMaterial3D
var _patrol_light: OmniLight3D
var _patrol_center: Vector3 = Vector3.ZERO
var _patrol_angle: float = 0.0
var _patrol_nudge_cd: float = 0.0
var _patrol_deterred: bool = false


func _ready() -> void:
	name = "ScavengePoints"
	_root = Node3D.new()
	_root.name = "Landmarks"
	add_child(_root)

	_fx_root = Node3D.new()
	_fx_root.name = "GatherFX"
	add_child(_fx_root)


func rebuild(terrain: TerrainLake, biome: Dictionary) -> void:
	for child in _root.get_children():
		child.queue_free()
	for child in _fx_root.get_children():
		child.queue_free()
	nodes.clear()
	_debris_chunks.clear()
	_patrol_root = null
	_patrol_orb = null
	_patrol_mat = null
	_patrol_light = null

	var coords: Dictionary = biome["scavenge_coords"]
	var is_stream: bool = biome.get("water_mode", "lake") == "stream"
	var biome_id := str(biome.get("id", "lakeside"))
	_create_pine_logs(terrain, coords["pine_logs"], biome_id)
	_create_stone_vein(terrain, _find_safe_land_spot(terrain, Vector2(-6.8, 12.2)), biome_id)
	_create_boathouse(terrain, coords["boathouse"], is_stream, biome_id)
	_create_old_tent(terrain, coords["old_tent"], biome_id)
	_create_generator_shed(terrain, coords["generator_shed"], biome_id)

	# Farther exploration landmarks with soft vertical light beacons (Plan 1)
	var exp1_xz := _find_safe_land_spot(terrain, Vector2(24.5, 18.0))
	var exp2_xz := _find_safe_land_spot(terrain, Vector2(-24.0, 17.5))
	_create_expedition_station(terrain, exp1_xz, biome_id)
	_create_expedition_cache(terrain, exp2_xz, biome_id)

	# Dynamic weather/night crate + storm surge crate with patrol orb (Plan 1 + Plan 4)
	var wc_xz := _find_safe_land_spot(terrain, Vector2(9.2, 19.5))
	var sc_xz := _find_safe_land_spot(terrain, Vector2(-20.5, -13.5) if is_stream else Vector2(-21.5, 9.5))
	_create_weather_crate(terrain, wc_xz)
	_create_storm_crate(terrain, sc_xz)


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


func _create_beacon_beam(parent: Node3D, color: Color, height: float = 18.0, radius: float = 0.22) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * 0.45
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 10

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.22)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var beam := MeshInstance3D.new()
	beam.mesh = cyl
	beam.material_override = mat
	beam.position = Vector3(0.0, height * 0.5 + 0.4, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beam)
	return beam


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
	var log_name := "老城旧木箱堆" if biome_id == "rainy_rooftop" else ("青竹倒木堆" if biome_id == "bamboo_valley" else "松林倒木堆")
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
		"action_verb": "敲采",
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
	var tent_name := "露台旧货棚" if biome_id == "rainy_rooftop" else ("石阶旧帐篷" if biome_id == "bamboo_valley" else "岸边旧帐篷")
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
	nodes.append({
		"id": "generator_shed",
		"kind": "basic",
		"name": "树林废弃发电机棚",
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
		"cooldown": 0.0,
		"active": true,
	})


func _create_expedition_station(terrain: TerrainLake, coord: Vector2, biome_id: String) -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.76, 0.80, 0.84)
	steel_mat.metallic = 0.55
	steel_mat.roughness = 0.42
	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.86, 0.36, 0.24)
	accent_mat.roughness = 0.55

	var station := Node3D.new()
	station.position = Vector3(coord.x, y, coord.y)
	station.add_child(_make_box(Vector3(1.6, 0.24, 1.6), steel_mat, Vector3(0.0, 0.12, 0.0)))
	station.add_child(_make_box(Vector3(1.1, 1.25, 0.9), steel_mat, Vector3(0.0, 0.86, 0.0)))
	station.add_child(_make_box(Vector3(1.15, 0.16, 0.95), accent_mat, Vector3(0.0, 1.54, 0.0)))

	var mast := CylinderMesh.new()
	mast.top_radius = 0.04
	mast.bottom_radius = 0.07
	mast.height = 3.2
	var mast_mi := MeshInstance3D.new()
	mast_mi.mesh = mast
	mast_mi.material_override = steel_mat
	mast_mi.position = Vector3(0.45, 2.2, -0.25)
	station.add_child(mast_mi)

	var beam := _create_beacon_beam(station, Color(0.42, 0.88, 1.0), 20.0, 0.20)
	_root.add_child(station)

	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 2.25, Color(0.42, 0.88, 1.0, 0.58))
	var sname := "高坡旧信号站" if biome_id == "rainy_rooftop" else "远足打卡点：高坡旧气象站"
	nodes.append({
		"id": "expedition_station",
		"kind": "expedition",
		"name": sname,
		"required_tool": "crowbar",
		"action_verb": "搜寻拆解",
		"hits_needed": 2,
		"hits_done": 0,
		"debris_color": Color(0.48, 0.88, 1.0),
		"position": Vector3(coord.x, y + 1.0, coord.y),
		"base_pos": station.position,
		"visual_root": station,
		"beacon_beam": beam,
		"shake_timer": 0.0,
		"drops": ["copper_wire", "salvaged_glass", "scrap_metal"],
		"drop_count": 3,
		"relic_id": "relic_tube",
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(0.42, 0.88, 1.0),
		"cooldown": 0.0,
		"active": true,
	})


func _create_expedition_cache(terrain: TerrainLake, coord: Vector2, biome_id: String) -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var crate_mat := ProceduralTextures.make_material("wood_planks", Color(0.68, 0.52, 0.34), 0.86, 0.0, Vector3(1.5, 1.5, 1.5), "wood_planks_normal", 0.5)
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.32, 0.36, 0.40)
	band_mat.metallic = 0.65
	band_mat.roughness = 0.4

	var cache := Node3D.new()
	cache.position = Vector3(coord.x, y, coord.y)
	cache.add_child(_make_box(Vector3(1.3, 0.85, 1.0), crate_mat, Vector3(0.0, 0.42, 0.0)))
	cache.add_child(_make_box(Vector3(1.34, 0.12, 1.04), band_mat, Vector3(0.0, 0.72, 0.0)))
	cache.add_child(_make_box(Vector3(0.72, 0.55, 0.68), crate_mat, Vector3(0.95, 0.28, 0.22)))

	var beam := _create_beacon_beam(cache, Color(0.56, 0.96, 0.72), 18.0, 0.18)
	_root.add_child(cache)

	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 2.15, Color(0.56, 0.96, 0.72, 0.55))
	var cname := "旧巷遗落补给栈" if biome_id == "rainy_rooftop" else "远足打卡点：深林补给栈"
	nodes.append({
		"id": "expedition_cache",
		"kind": "expedition",
		"name": cname,
		"required_tool": "axe",
		"action_verb": "劈开木箱",
		"hits_needed": 2,
		"hits_done": 0,
		"debris_color": Color(0.72, 0.56, 0.36),
		"position": Vector3(coord.x, y + 0.8, coord.y),
		"base_pos": cache.position,
		"visual_root": cache,
		"beacon_beam": beam,
		"shake_timer": 0.0,
		"drops": ["driftwood", "rough_fabric", "weathered_stone"],
		"drop_count": 3,
		"relic_id": "relic_stained_glass",
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(0.56, 0.96, 0.72),
		"cooldown": 0.0,
		"active": true,
	})


func _create_weather_crate(terrain: TerrainLake, coord: Vector2) -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.48, 0.64, 0.74)
	wood_mat.roughness = 0.68
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.98, 0.88, 0.56)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.98, 0.84, 0.45)
	glow_mat.emission_energy_multiplier = 1.8

	var box_root := Node3D.new()
	box_root.position = Vector3(coord.x, y, coord.y)
	box_root.add_child(_make_box(Vector3(0.95, 0.68, 0.72), wood_mat, Vector3(0.0, 0.34, 0.0)))
	box_root.add_child(_make_box(Vector3(0.98, 0.08, 0.76), glow_mat, Vector3(0.0, 0.68, 0.0)))
	var beam := _create_beacon_beam(box_root, Color(0.98, 0.86, 0.50), 16.0, 0.16)
	_root.add_child(box_root)

	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 1.8, Color(0.98, 0.86, 0.50, 0.58))
	nodes.append({
		"id": "weather_crate",
		"kind": "weather_crate",
		"name": "雨雪奇遇漂流箱",
		"required_tool": "crowbar",
		"action_verb": "撬开奇遇箱",
		"hits_needed": 2,
		"hits_done": 0,
		"debris_color": Color(0.98, 0.86, 0.50),
		"position": Vector3(coord.x, y + 0.6, coord.y),
		"base_pos": box_root.position,
		"visual_root": box_root,
		"beacon_beam": beam,
		"shake_timer": 0.0,
		"drops": ["salvaged_glass", "driftwood", "rough_fabric"],
		"drop_count": 3,
		"relic_id": "relic_postcard",
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(0.98, 0.86, 0.50),
		"cooldown": 0.0,
		"active": false,
	})
	box_root.visible = false
	(ring["mesh"] as MeshInstance3D).visible = false


func _create_storm_crate(terrain: TerrainLake, coord: Vector2) -> void:
	var y := terrain.get_height_at(coord.x, coord.y)
	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.28, 0.32, 0.38)
	crate_mat.metallic = 0.65
	crate_mat.roughness = 0.36
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(1.0, 0.56, 0.20)
	stripe_mat.emission_enabled = true
	stripe_mat.emission = Color(1.0, 0.50, 0.14)
	stripe_mat.emission_energy_multiplier = 2.2

	var box_root := Node3D.new()
	box_root.position = Vector3(coord.x, y, coord.y)
	box_root.add_child(_make_box(Vector3(1.15, 0.78, 0.86), crate_mat, Vector3(0.0, 0.39, 0.0)))
	box_root.add_child(_make_box(Vector3(1.18, 0.12, 0.90), stripe_mat, Vector3(0.0, 0.68, 0.0)))
	var beam := _create_beacon_beam(box_root, Color(1.0, 0.55, 0.22), 22.0, 0.22)
	_root.add_child(box_root)

	var ring := _create_glow_ring(Vector3(coord.x, y, coord.y), 2.0, Color(1.0, 0.55, 0.22, 0.64))
	nodes.append({
		"id": "storm_crate",
		"kind": "storm_crate",
		"name": "风暴抢收补给箱",
		"required_tool": "crowbar",
		"action_verb": "抢收撬开",
		"hits_needed": 2,
		"hits_done": 0,
		"debris_color": Color(1.0, 0.58, 0.24),
		"position": Vector3(coord.x, y + 0.7, coord.y),
		"base_pos": box_root.position,
		"visual_root": box_root,
		"beacon_beam": beam,
		"shake_timer": 0.0,
		"drops": ["copper_wire", "salvaged_glass", "scrap_metal", "weathered_stone"],
		"drop_count": 4,
		"relic_id": "relic_tube",
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"ring_color": Color(1.0, 0.55, 0.22),
		"cooldown": 0.0,
		"active": false,
	})
	box_root.visible = false
	(ring["mesh"] as MeshInstance3D).visible = false

	# Orbiting mist patrol orb guarding the storm crate (Plan 4: deterred by flashlight!)
	_patrol_center = Vector3(coord.x, y, coord.y)
	_patrol_root = Node3D.new()
	_patrol_root.position = _patrol_center + Vector3(3.6, 1.35, 0.0)
	_patrol_root.visible = false
	_root.add_child(_patrol_root)

	var sph := SphereMesh.new()
	sph.radius = 0.42
	sph.height = 0.84
	_patrol_mat = StandardMaterial3D.new()
	_patrol_mat.albedo_color = Color(1.0, 0.42, 0.24, 0.82)
	_patrol_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_patrol_mat.emission_enabled = true
	_patrol_mat.emission = Color(1.0, 0.36, 0.18)
	_patrol_mat.emission_energy_multiplier = 2.4
	_patrol_orb = MeshInstance3D.new()
	_patrol_orb.mesh = sph
	_patrol_orb.material_override = _patrol_mat
	_patrol_root.add_child(_patrol_orb)

	_patrol_light = OmniLight3D.new()
	_patrol_light.light_color = Color(1.0, 0.44, 0.22)
	_patrol_light.light_energy = 2.4
	_patrol_light.omni_range = 7.5
	_patrol_root.add_child(_patrol_light)


func get_nearest_interactable(player_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := 3.9
	for node in nodes:
		if not bool(node.get("active", true)):
			continue
		if float(node.get("cooldown", 0.0)) > 0.0:
			continue
		var np: Vector3 = node["position"]
		var d := Vector2(player_pos.x - np.x, player_pos.z - np.z).length()
		if d < best_dist:
			best_dist = d
			best = node
	return best


func hit_node(node: Dictionary, tool_id: String) -> Dictionary:
	if not bool(node.get("active", true)) or float(node.get("cooldown", 0.0)) > 0.0:
		return {}

	var req_tool := str(node.get("required_tool", "crowbar"))
	var used_tool := tool_id if not tool_id.is_empty() else req_tool
	var hits_done := int(node.get("hits_done", 0)) + 1
	var hits_needed := int(node.get("hits_needed", 2))
	node["hits_done"] = hits_done
	node["shake_timer"] = 0.24

	var pos: Vector3 = node["position"]
	var debris_col: Color = node.get("debris_color", Color(0.85, 0.72, 0.48))
	_spawn_hit_burst(pos, debris_col, 14 if hits_done >= hits_needed else 7)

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
	if kind == "basic":
		node["cooldown"] = 1.6
	elif kind == "expedition":
		node["cooldown"] = 45.0
	else:
		node["cooldown"] = 60.0

	return {
		"completed": true,
		"kind": kind,
		"usedTool": used_tool,
		"nodeName": str(node.get("name", "资源点")),
		"awarded": awarded,
		"relicId": relic_id,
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
	night_factor: float = 0.0,
	player_pos: Vector3 = Vector3.ZERO,
	player_forward: Vector3 = Vector3.FORWARD,
	flashlight_on: bool = false
) -> void:
	var event_active := (weather == "rain" or weather == "heavy_rain" or weather == "snow" or night_factor > 0.42)

	for i in range(nodes.size()):
		var node := nodes[i]
		var kind := str(node.get("kind", "basic"))
		if float(node["cooldown"]) > 0.0:
			node["cooldown"] = maxf(0.0, float(node["cooldown"]) - dt)

		var should_be_active := true
		if kind == "weather_crate" or kind == "storm_crate":
			should_be_active = event_active and float(node["cooldown"]) <= 0.0
		node["active"] = should_be_active

		var vis_root: Node3D = node.get("visual_root", null)
		var ring: MeshInstance3D = node["ring_mesh"]
		var ready_vis := should_be_active and float(node["cooldown"]) <= 0.0
		if vis_root:
			if kind == "weather_crate" or kind == "storm_crate":
				vis_root.visible = ready_vis
			else:
				vis_root.visible = true
			var shake_t := float(node.get("shake_timer", 0.0))
			if shake_t > 0.0:
				shake_t = maxf(0.0, shake_t - dt)
				node["shake_timer"] = shake_t
				var amp := (shake_t / 0.24) * 0.09
				var base_p: Vector3 = node["base_pos"]
				vis_root.position = base_p + Vector3(sin(elapsed * 58.0) * amp, absf(cos(elapsed * 44.0)) * amp * 0.5, cos(elapsed * 52.0) * amp)
			else:
				vis_root.position = node["base_pos"]

		var beam: Variant = node.get("beacon_beam", null)
		if beam is MeshInstance3D:
			(beam as MeshInstance3D).visible = ready_vis

		ring.visible = ready_vis
		if ready_vis:
			var pulse := 0.34 + 0.24 * (0.5 + 0.5 * sin(elapsed * 2.4 + float(i) * 1.3))
			var rc: Color = node.get("ring_color", Color(1.0, 0.81, 0.47))
			var mat: StandardMaterial3D = node["ring_mat"]
			mat.albedo_color = Color(rc.r, rc.g, rc.b, pulse)
			var s := 0.96 + 0.06 * sin(elapsed * 2.4 + float(i) * 1.3)
			ring.scale = Vector3(s, 0.18, s)

	# Update storm patrol orb
	if _patrol_root != null:
		var storm_active := false
		for n in nodes:
			if str(n.get("id", "")) == "storm_crate":
				storm_active = bool(n.get("active", false)) and float(n.get("cooldown", 0.0)) <= 0.0
				break
		_patrol_root.visible = storm_active
		if storm_active:
			if _patrol_nudge_cd > 0.0:
				_patrol_nudge_cd = maxf(0.0, _patrol_nudge_cd - dt)
			var to_orb := _patrol_root.global_position - player_pos
			var dist_orb := to_orb.length()
			_patrol_deterred = flashlight_on and dist_orb < 14.0 and to_orb.normalized().dot(player_forward.normalized()) > 0.55
			var speed := 0.32 if _patrol_deterred else 1.25
			_patrol_angle += dt * speed
			var orbit_r := 4.4 if _patrol_deterred else 3.2
			_patrol_root.position = _patrol_center + Vector3(cos(_patrol_angle) * orbit_r, 1.3 + sin(elapsed * 2.6) * 0.22, sin(_patrol_angle) * orbit_r)
			if _patrol_light:
				_patrol_light.light_energy = 0.7 if _patrol_deterred else 2.5
			if _patrol_mat:
				_patrol_mat.emission_energy_multiplier = 0.8 if _patrol_deterred else 2.4
			var horiz_d := Vector2(player_pos.x - _patrol_root.global_position.x, player_pos.z - _patrol_root.global_position.z).length()
			if not _patrol_deterred and horiz_d < 2.15 and _patrol_nudge_cd <= 0.0:
				_patrol_nudge_cd = 2.6
				var push := Vector3(player_pos.x - _patrol_root.global_position.x, 0.0, player_pos.z - _patrol_root.global_position.z)
				if push.length_squared() < 0.01:
					push = Vector3(1.0, 0.0, 0.0)
				storm_patrol_nudged.emit(push.normalized())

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


func is_patrol_deterred() -> bool:
	return _patrol_deterred


func _make_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi
