class_name ScavengePoints
extends Node3D

var nodes: Array[Dictionary] = []
var _root: Node3D


func _ready() -> void:
	name = "ScavengePoints"
	_root = Node3D.new()
	_root.name = "Landmarks"
	add_child(_root)


func rebuild(terrain: TerrainLake, biome: Dictionary) -> void:
	for child in _root.get_children():
		child.queue_free()
	nodes.clear()

	var coords: Dictionary = biome["scavenge_coords"]
	var is_stream: bool = biome.get("water_mode", "lake") == "stream"
	var biome_id := str(biome.get("id", "lakeside"))
	_create_pine_logs(terrain, coords["pine_logs"], biome_id)
	_create_boathouse(terrain, coords["boathouse"], is_stream, biome_id)
	_create_old_tent(terrain, coords["old_tent"], biome_id)
	_create_generator_shed(terrain, coords["generator_shed"], biome_id)


func _create_glow_ring(pos: Vector3, radius: float = 1.75) -> Dictionary:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.12
	torus.outer_radius = radius
	torus.rings = 32
	torus.ring_segments = 8

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.81, 0.47, 0.52)
	mat.emission_enabled = true
	mat.emission = Color.hex(0xffcf78ff)
	mat.emission_energy_multiplier = 1.1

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
	var log_mat := ProceduralTextures.make_material("bark", Color.hex(0x9b724fff), 0.90, 0.0, Vector3(1.0, 2.0, 1.0), "bark_normal", 0.6)
	var bark_mat := ProceduralTextures.make_material("bark", Color.hex(0x765338ff), 0.94, 0.0, Vector3(1.0, 2.0, 1.0), "bark_normal", 0.6)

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
		"name": log_name,
		"position": Vector3(coord.x, y + 0.7, coord.y),
		"drops": ["driftwood"],
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"cooldown": 0.0,
	})


func _create_boathouse(terrain: TerrainLake, coord: Vector2, is_stream: bool, biome_id: String = "") -> void:
	var y := maxf(TerrainLake.WATER_LEVEL + 0.4, terrain.get_height_at(coord.x, coord.y))
	var wood_mat := ProceduralTextures.make_material("wood_planks", Color.hex(0xbba48dff), 0.88, 0.0, Vector3(2.0, 2.0, 2.0), "wood_planks_normal", 0.5)
	var metal_mat := ProceduralTextures.make_material("roof_shingles", Color.hex(0x8998a3ff), 0.65, 0.35, Vector3(2.0, 2.0, 2.0))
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
		"name": bh_name,
		"position": Vector3(coord.x, y + 0.9, coord.y),
		"drops": ["salvaged_glass", "scrap_metal"],
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"cooldown": 0.0,
	})


func _create_old_tent(terrain: TerrainLake, coord: Vector2, biome_id: String = "") -> void:
	var y := maxf(TerrainLake.WATER_LEVEL + 0.4, terrain.get_height_at(coord.x, coord.y))
	var canvas_mat := StandardMaterial3D.new()
	canvas_mat.albedo_color = Color.hex(0xd4c3a3ff)
	canvas_mat.roughness = 0.92
	canvas_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var stone_mat := ProceduralTextures.make_material("stone_wall", Color.hex(0x9fa3a1ff), 0.9, 0.0, Vector3(1.5, 1.5, 1.5), "stone_wall_normal", 0.7)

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
		"name": tent_name,
		"position": Vector3(coord.x, y + 0.8, coord.y),
		"drops": ["rough_fabric", "weathered_stone"],
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"cooldown": 0.0,
	})


func _create_generator_shed(terrain: TerrainLake, coord: Vector2, biome_id: String = "") -> void:
	var y := terrain.get_height_at(coord.x, coord.y)

	var rust_mat := ProceduralTextures.make_material(
		"concrete", Color.hex(0x91664fff), 0.74, 0.42, Vector3(1.6, 1.6, 1.6), "concrete_normal", 0.72, true, "concrete_rough"
	)

	var copper_mat := StandardMaterial3D.new()
	copper_mat.albedo_color = Color.hex(0xd4844eff)
	copper_mat.roughness = 0.34
	copper_mat.metallic = 0.82

	var frame_mat := ProceduralTextures.make_material(
		"concrete", Color.hex(0x576068ff), 0.64, 0.52, Vector3(1.8, 1.8, 1.8), "concrete_normal", 0.58, true, "concrete_rough"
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
		"name": "树林废弃发电机棚",
		"position": Vector3(coord.x, y + 0.9, coord.y),
		"drops": ["copper_wire", "scrap_metal"],
		"next_drop_idx": 0,
		"ring_mesh": ring["mesh"],
		"ring_mat": ring["mat"],
		"cooldown": 0.0,
	})


func get_nearest_interactable(player_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := 3.7
	for node in nodes:
		var np: Vector3 = node["position"]
		var d := Vector2(player_pos.x - np.x, player_pos.z - np.z).length()
		if d < best_dist:
			best_dist = d
			best = node
	return best


func scavenge(node: Dictionary) -> Dictionary:
	if float(node.get("cooldown", 0.0)) > 0.0:
		return {}
	var drops: Array = node["drops"]
	var idx: int = int(node["next_drop_idx"])
	var mat_id: String = drops[idx % drops.size()]
	node["next_drop_idx"] = idx + 1
	node["cooldown"] = 0.45
	return {
		"materialId": mat_id,
		"label": CraftApi.get_material_name(mat_id),
	}


func update_points(dt: float, elapsed: float) -> void:
	for i in range(nodes.size()):
		var node := nodes[i]
		if float(node["cooldown"]) > 0.0:
			node["cooldown"] = maxf(0.0, float(node["cooldown"]) - dt)
		var pulse := 0.34 + 0.24 * (0.5 + 0.5 * sin(elapsed * 2.4 + float(i) * 1.3))
		var mat: StandardMaterial3D = node["ring_mat"]
		mat.albedo_color = Color(1.0, 0.81, 0.47, pulse)
		var s := 0.96 + 0.06 * sin(elapsed * 2.4 + float(i) * 1.3)
		var ring: MeshInstance3D = node["ring_mesh"]
		ring.scale = Vector3(s, 0.18, s)


func _make_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi
