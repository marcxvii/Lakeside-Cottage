class_name SliceWorld
extends Node3D

const WATER_Y := -0.38
const TERRAIN_HALF := 88.0
const TERRAIN_STEPS := 104

# Compact walkable trail loop polyline (XZ coordinates)
const TRAIL_POINTS: Array[Vector2] = [
	Vector2(1.75, -5.2),
	Vector2(2.6, -7.2),
	Vector2(4.4, -9.2),
	Vector2(3.8, -11.6),
	Vector2(1.2, -13.2),
	Vector2(-2.2, -12.4),
	Vector2(-5.2, -10.8),
	Vector2(-5.6, -7.8),
	Vector2(-4.0, -5.4),
	Vector2(-1.2, -5.2),
	Vector2(1.75, -5.2),
]

var _registered_fog_mats: Array[ShaderMaterial] = []
var _mountain_near_mat: ShaderMaterial
var _mountain_far_mat: ShaderMaterial
var _lake_mat: ShaderMaterial
var _pier_lantern_lights: Array[OmniLight3D] = []
var _pier_glow_mats: Array[ShaderMaterial] = []

var _surface_shader: Shader = preload("res://style_slice/shaders/stylized_surface.gdshader")
var _foliage_shader: Shader = preload("res://style_slice/shaders/foliage_stylized.gdshader")
var _lake_shader: Shader = preload("res://style_slice/shaders/lake_stylized.gdshader")
var _mountain_shader: Shader = preload("res://style_slice/shaders/mountain_ridge.gdshader")


func _ready() -> void:
	_build_terrain()
	_build_lake()
	_build_pier()
	_build_mountains()
	_build_forest_and_rocks()


func get_registered_fog_materials() -> Array[ShaderMaterial]:
	return _registered_fog_mats


func get_mountain_near_mat() -> ShaderMaterial:
	return _mountain_near_mat


func get_mountain_far_mat() -> ShaderMaterial:
	return _mountain_far_mat


func get_lake_mat() -> ShaderMaterial:
	return _lake_mat


func get_pier_lights() -> Array[OmniLight3D]:
	return _pier_lantern_lights


func get_pier_glow_mats() -> Array[ShaderMaterial]:
	return _pier_glow_mats


func is_on_pier(world_pos: Vector3) -> bool:
	return world_pos.x >= 0.0 and world_pos.x <= 2.45 and world_pos.z <= -12.6 and world_pos.z >= -24.2


static func _dist_to_trail(p: Vector2) -> float:
	var best := 999.0
	for i in range(TRAIL_POINTS.size() - 1):
		var a: Vector2 = TRAIL_POINTS[i]
		var b: Vector2 = TRAIL_POINTS[i + 1]
		var ab := b - a
		var denom := maxf(0.0001, ab.length_squared())
		var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
		var proj := a + ab * t
		best = minf(best, p.distance_to(proj))
	return best


static func get_terrain_height(x: float, z: float) -> float:
	# Flat cozy shelf around cabin & porch
	var cabin_dx := maxf(0.0, absf(x) - 4.4)
	var cabin_dz := maxf(0.0, maxf(-5.8 - z, z - 4.2))
	var pad_dist := sqrt(cabin_dx * cabin_dx + cabin_dz * cabin_dz)
	var pad_blend := smoothstep(0.0, 5.2, pad_dist)

	# Lake shoreline curves naturally across -Z (with shallow cove near the pier at x=1.2)
	var shore_z := -13.6 + sin(x * 0.085 + 0.5) * 2.2 + cos(x * 0.042) * 1.4
	if z < shore_z + 2.5:
		var depth_t := clampf((shore_z + 2.5 - z) / 11.5, 0.0, 1.0)
		var bed := lerpf(0.05, -2.05, smoothstep(0.0, 1.0, depth_t))
		# Soft organic undulation underwater
		bed += sin(x * 0.14) * cos(z * 0.11) * 0.12
		# Keep cabin shelf crisp near shore
		return lerpf(0.0, bed, pad_blend)

	# Gentle sheltered forested basin rising behind (+Z) and beside (±X) the cabin
	var gentle := (sin(x * 0.075) * cos(z * 0.068) * 0.48 + sin((x + z) * 0.041) * 0.52)
	var back_rise := smoothstep(3.0, 42.0, z) * 6.8
	var side_rise := smoothstep(10.0, 50.0, absf(x)) * 5.2
	var raw_h := (0.14 + gentle * 0.55 + back_rise + side_rise) * pad_blend
	return raw_h


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var step := (TERRAIN_HALF * 2.0) / float(TERRAIN_STEPS)
	for gz in range(TERRAIN_STEPS):
		for gx in range(TERRAIN_STEPS):
			var x0 := -TERRAIN_HALF + float(gx) * step
			var z0 := -TERRAIN_HALF + float(gz) * step
			var x1 := x0 + step
			var z1 := z0 + step

			var p00 := Vector3(x0, get_terrain_height(x0, z0), z0)
			var p10 := Vector3(x1, get_terrain_height(x1, z0), z0)
			var p01 := Vector3(x0, get_terrain_height(x0, z1), z1)
			var p11 := Vector3(x1, get_terrain_height(x1, z1), z1)

			_add_terrain_vert(st, p00)
			_add_terrain_vert(st, p10)
			_add_terrain_vert(st, p01)

			_add_terrain_vert(st, p10)
			_add_terrain_vert(st, p11)
			_add_terrain_vert(st, p01)

	st.generate_normals()
	var mesh := st.commit()

	var tmat := ShaderMaterial.new()
	tmat.shader = _surface_shader
	tmat.set_shader_parameter("albedo_color", StylePalette.PINE_DEEP.lightened(0.06))
	tmat.set_shader_parameter("secondary_tint", StylePalette.FOREST_DARK)
	tmat.set_shader_parameter("grass_color", StylePalette.FOREST_DARK)
	tmat.set_shader_parameter("path_color", StylePalette.DIRT_PATH)
	tmat.set_shader_parameter("rock_color", StylePalette.SHORE_ROCK)
	tmat.set_shader_parameter("use_vertex_terrain", true)
	tmat.set_shader_parameter("grain_scale", 0.34)
	tmat.set_shader_parameter("grain_strength", 0.12)
	tmat.set_shader_parameter("roughness_val", 0.94)
	tmat.set_shader_parameter("fog_bias", 1.0)
	_registered_fog_mats.append(tmat)

	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = mesh
	mi.material_override = tmat
	add_child(mi)

	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	mi.add_child(body)


func _add_terrain_vert(st: SurfaceTool, p: Vector3) -> void:
	var trail_d := _dist_to_trail(Vector2(p.x, p.z))
	var path_mask := 1.0 - smoothstep(0.68, 1.55, trail_d)
	var shore_rock := 1.0 - smoothstep(WATER_Y + 0.05, WATER_Y + 1.05, p.y)
	# Also tint steep slopes subtly toward cold shore rock
	var slope_est := absf(get_terrain_height(p.x + 0.7, p.z) - p.y) + absf(get_terrain_height(p.x, p.z + 0.7) - p.y)
	var rock_mask := clampf(maxf(shore_rock * 0.92, smoothstep(0.32, 0.72, slope_est)), 0.0, 1.0)
	st.set_color(Color(path_mask, rock_mask, shore_rock, 1.0))
	st.add_vertex(p)


func _build_lake() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(220.0, 175.0)
	pm.subdivide_width = 76
	pm.subdivide_depth = 60

	_lake_mat = ShaderMaterial.new()
	_lake_mat.shader = _lake_shader
	_lake_mat.set_shader_parameter("shallow_color", Color(0.24, 0.37, 0.44, 1.0))
	_lake_mat.set_shader_parameter("deep_color", StylePalette.LAKE_BLUE)
	_lake_mat.set_shader_parameter("reflect_sky_color", StylePalette.MOUNTAIN_FAR)
	_lake_mat.set_shader_parameter("reflect_warm_color", StylePalette.DUSK_WARM)
	_lake_mat.set_shader_parameter("cabin_glow_pos", Vector3(0.0, 2.0, -2.5))
	_lake_mat.set_shader_parameter("cabin_glow_color", StylePalette.AMBER_WARM)
	_registered_fog_mats.append(_lake_mat)

	var mi := MeshInstance3D.new()
	mi.name = "LakeWater"
	mi.mesh = pm
	mi.material_override = _lake_mat
	mi.position = Vector3(0.0, WATER_Y, -92.0)
	add_child(mi)


func _build_pier() -> void:
	var wood := ShaderMaterial.new()
	wood.shader = _surface_shader
	wood.set_shader_parameter("albedo_color", StylePalette.CABIN_WALNUT.darkened(0.08))
	wood.set_shader_parameter("secondary_tint", StylePalette.CABIN_WALNUT.darkened(0.24))
	wood.set_shader_parameter("grain_scale", 2.2)
	wood.set_shader_parameter("grain_strength", 0.09)
	wood.set_shader_parameter("roughness_val", 0.90)
	_registered_fog_mats.append(wood)

	var iron := ShaderMaterial.new()
	iron.shader = _surface_shader
	iron.set_shader_parameter("albedo_color", Color(0.14, 0.16, 0.18, 1.0))
	iron.set_shader_parameter("secondary_tint", Color(0.10, 0.12, 0.13, 1.0))
	iron.set_shader_parameter("roughness_val", 0.65)
	_registered_fog_mats.append(iron)

	var glow_mat := ShaderMaterial.new()
	glow_mat.shader = _surface_shader
	glow_mat.set_shader_parameter("albedo_color", StylePalette.AMBER_WARM)
	glow_mat.set_shader_parameter("secondary_tint", StylePalette.DUSK_WARM)
	glow_mat.set_shader_parameter("emission_color", Vector3(StylePalette.AMBER_WARM.r, StylePalette.AMBER_WARM.g, StylePalette.AMBER_WARM.b))
	glow_mat.set_shader_parameter("emission_energy", 2.25)
	glow_mat.set_shader_parameter("fog_bias", 0.25)
	_pier_glow_mats.append(glow_mat)
	_registered_fog_mats.append(glow_mat)

	var pier := Node3D.new()
	pier.name = "WoodenPier"
	add_child(pier)

	var px := 1.2
	var z_start := -12.8
	var z_end := -23.6
	var pier_len := z_start - z_end
	var pier_y := 0.16

	# Main timber deck with plank seams
	var deck := MeshInstance3D.new()
	var dbox := BoxMesh.new()
	dbox.size = Vector3(2.25, 0.12, pier_len)
	deck.mesh = dbox
	deck.material_override = wood
	deck.position = Vector3(px, pier_y, (z_start + z_end) * 0.5)
	pier.add_child(deck)
	var dbody := StaticBody3D.new()
	var dcs := CollisionShape3D.new()
	var dshape := BoxShape3D.new()
	dshape.size = dbox.size
	dcs.shape = dshape
	dbody.add_child(dcs)
	deck.add_child(dbody)

	# Pilings & rope-rail posts along both edges
	var post_zs: Array[float] = [-13.4, -15.9, -18.4, -20.9, -23.3]
	for pz in post_zs:
		for sx in [-1.02, 1.02]:
			var post := MeshInstance3D.new()
			var pmesh := CylinderMesh.new()
			pmesh.top_radius = 0.105
			pmesh.bottom_radius = 0.115
			pmesh.height = 2.95
			pmesh.radial_segments = 8
			post.mesh = pmesh
			post.material_override = wood
			post.position = Vector3(px + sx, -0.36, pz)
			pier.add_child(post)

	# Side wooden guardrails (stop right before pier end for open lake view!)
	for sx in [-1.02, 1.02]:
		var rail := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(0.08, 0.06, 9.85)
		rail.mesh = rbox
		rail.material_override = wood
		rail.position = Vector3(px + sx, pier_y + 0.88, -18.3)
		pier.add_child(rail)

	# Small lakeside bench near pier end
	var bench := MeshInstance3D.new()
	var bench_m := BoxMesh.new()
	bench_m.size = Vector3(1.15, 0.07, 0.42)
	bench.mesh = bench_m
	bench.material_override = wood
	bench.position = Vector3(px - 0.35, pier_y + 0.44, -22.2)
	pier.add_child(bench)

	# Warm amber bollard lantern at pier end post (frames the return view to cabin!)
	var lpos := Vector3(px + 1.02, pier_y + 1.24, -23.3)
	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.24, 0.06, 0.24)
	cap.mesh = cm
	cap.material_override = iron
	cap.position = lpos + Vector3(0.0, 0.14, 0.0)
	pier.add_child(cap)
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.14, 0.22, 0.14)
	glass.mesh = gm
	glass.material_override = glow_mat
	glass.position = lpos
	pier.add_child(glass)

	var pl := OmniLight3D.new()
	pl.name = "PierLanternLight"
	pl.position = lpos + Vector3(-0.35, 0.25, 0.45)
	pl.light_color = StylePalette.AMBER_WARM
	pl.light_energy = 2.6
	pl.omni_range = 14.0
	pl.omni_attenuation = 1.25
	pl.shadow_enabled = false
	pier.add_child(pl)
	_pier_lantern_lights.append(pl)


func _build_ridge_mesh(radius: float, base_y: float, amp_a: float, amp_b: float, seed_off: float, segments: int, min_ang: float, max_ang: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var a0 := lerpf(min_ang, max_ang, t0)
		var a1 := lerpf(min_ang, max_ang, t1)

		var h0 := base_y + amp_a * (0.5 + 0.5 * sin(a0 * 5.2 + seed_off)) + amp_b * (0.5 + 0.5 * sin(a0 * 13.7 - seed_off * 1.4))
		var h1 := base_y + amp_a * (0.5 + 0.5 * sin(a1 * 5.2 + seed_off)) + amp_b * (0.5 + 0.5 * sin(a1 * 13.7 - seed_off * 1.4))

		# Sharp stylized alpine ridge silhouettes
		var x0 := sin(a0) * radius
		var z0 := -cos(a0) * radius
		var x1 := sin(a1) * radius
		var z1 := -cos(a1) * radius

		var b0 := Vector3(x0, -8.0, z0)
		var b1 := Vector3(x1, -8.0, z1)
		var p0 := Vector3(x0, h0, z0)
		var p1 := Vector3(x1, h1, z1)

		st.add_vertex(b0)
		st.add_vertex(p0)
		st.add_vertex(p1)

		st.add_vertex(b0)
		st.add_vertex(p1)
		st.add_vertex(b1)

	st.generate_normals()
	return st.commit()


func _build_mountains() -> void:
	_mountain_near_mat = ShaderMaterial.new()
	_mountain_near_mat.shader = _mountain_shader
	_mountain_near_mat.set_shader_parameter("ridge_color", StylePalette.MOUNTAIN_NEAR)
	_mountain_near_mat.set_shader_parameter("ridge_top_color", StylePalette.MOUNTAIN_FAR)
	_mountain_near_mat.set_shader_parameter("layer_blend", 0.35)
	_mountain_near_mat.set_shader_parameter("ridge_min_y", 0.0)
	_mountain_near_mat.set_shader_parameter("ridge_max_y", 22.0)

	_mountain_far_mat = ShaderMaterial.new()
	_mountain_far_mat.shader = _mountain_shader
	_mountain_far_mat.set_shader_parameter("ridge_color", StylePalette.MOUNTAIN_FAR)
	_mountain_far_mat.set_shader_parameter("ridge_top_color", StylePalette.SKY_COLD.lightened(0.18))
	_mountain_far_mat.set_shader_parameter("layer_blend", 0.85)
	_mountain_far_mat.set_shader_parameter("ridge_min_y", 2.0)
	_mountain_far_mat.set_shader_parameter("ridge_max_y", 38.0)

	var mid_mat := ShaderMaterial.new()
	mid_mat.shader = _mountain_shader
	mid_mat.set_shader_parameter("ridge_color", StylePalette.MOUNTAIN_NEAR.lerp(StylePalette.MOUNTAIN_FAR, 0.52))
	mid_mat.set_shader_parameter("ridge_top_color", StylePalette.MOUNTAIN_FAR)
	mid_mat.set_shader_parameter("layer_blend", 0.62)
	mid_mat.set_shader_parameter("ridge_min_y", 1.0)
	mid_mat.set_shader_parameter("ridge_max_y", 30.0)

	_registered_fog_mats.append(_mountain_near_mat)
	_registered_fog_mats.append(mid_mat)
	_registered_fog_mats.append(_mountain_far_mat)

	# 3 sweeping silhouette mountain ridge layers framing the lake horizon and flanks
	var r1 := MeshInstance3D.new()
	r1.name = "MountainRidgeNear"
	r1.mesh = _build_ridge_mesh(78.0, 6.2, 11.5, 6.0, 0.6, 84, -PI * 0.98, PI * 0.98)
	r1.material_override = _mountain_near_mat
	add_child(r1)

	var r2 := MeshInstance3D.new()
	r2.name = "MountainRidgeMid"
	r2.mesh = _build_ridge_mesh(112.0, 12.0, 16.5, 8.2, 2.3, 96, -PI, PI)
	r2.material_override = mid_mat
	add_child(r2)

	var r3 := MeshInstance3D.new()
	r3.name = "MountainRidgeFar"
	r3.mesh = _build_ridge_mesh(152.0, 18.0, 23.0, 11.0, 4.1, 108, -PI, PI)
	r3.material_override = _mountain_far_mat
	add_child(r3)


func _build_pine_mesh(tiers: int, height: float, base_rad: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7
	for t in range(tiers):
		var frac := float(t) / float(tiers)
		var y0 := height * (0.16 + frac * 0.62)
		var y1 := y0 + height * (0.44 - frac * 0.08)
		var r := base_rad * (1.0 - frac * 0.56)
		var tip := Vector3(0.0, y1, 0.0)
		for s in range(sides):
			var a0 := float(s) / float(sides) * TAU
			var a1 := float(s + 1) / float(sides) * TAU
			var p0 := Vector3(cos(a0) * r, y0, sin(a0) * r)
			var p1 := Vector3(cos(a1) * r, y0, sin(a1) * r)
			# Side face
			st.add_vertex(p0)
			st.add_vertex(tip)
			st.add_vertex(p1)
			# Soft closed base cap
			st.add_vertex(Vector3(0.0, y0, 0.0))
			st.add_vertex(p1)
			st.add_vertex(p0)
	st.generate_normals()
	return st.commit()


func _build_trunk_mesh(height: float, radius: float) -> ArrayMesh:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * 0.52
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 6
	var st := SurfaceTool.new()
	st.create_from(cyl, 0)
	return st.commit()


func _build_rock_mesh(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var sph := SphereMesh.new()
	sph.radial_segments = 9
	sph.rings = 5
	sph.radius = 0.72
	sph.height = 0.96
	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sph.get_mesh_arrays())
	var arrays := arr_mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in range(verts.size()):
		var v: Vector3 = verts[i]
		var jitter := 0.86 + 0.28 * sin(v.x * 3.1 + float(seed_val)) * cos(v.z * 2.7 - float(seed_val))
		v.x *= jitter
		v.z *= jitter * 0.96
		v.y = maxf(-0.18, v.y * (0.76 + 0.16 * sin(v.x * 2.0)))
		verts[i] = v
	arrays[Mesh.ARRAY_VERTEX] = verts
	var out_st := SurfaceTool.new()
	var temp := ArrayMesh.new()
	temp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out_st.create_from(temp, 0)
	out_st.generate_normals()
	return out_st.commit()


func _build_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(4):
		var a := float(i) * (PI / 4.0) + 0.2
		var dir := Vector3(cos(a), 0.0, sin(a))
		var h := 0.34 + 0.12 * float(i % 2)
		var lean := dir * 0.08
		var w := 0.09
		st.add_vertex(-dir * w)
		st.add_vertex(lean + Vector3(0.0, h, 0.0))
		st.add_vertex(dir * w)
	st.generate_normals()
	return st.commit()


func _build_forest_and_rocks() -> void:
	var pine_mat_a := ShaderMaterial.new()
	pine_mat_a.shader = _foliage_shader
	pine_mat_a.set_shader_parameter("dark_color", StylePalette.PINE_DEEP)
	pine_mat_a.set_shader_parameter("light_color", StylePalette.FOREST_DARK)
	pine_mat_a.set_shader_parameter("rim_warm_color", StylePalette.DUSK_WARM)
	pine_mat_a.set_shader_parameter("sway_strength", 0.13)
	pine_mat_a.set_shader_parameter("height_sway_start", 1.2)
	_registered_fog_mats.append(pine_mat_a)

	var trunk_mat := ShaderMaterial.new()
	trunk_mat.shader = _surface_shader
	trunk_mat.set_shader_parameter("albedo_color", StylePalette.CABIN_WALNUT.darkened(0.32))
	trunk_mat.set_shader_parameter("secondary_tint", StylePalette.CABIN_WALNUT.darkened(0.45))
	trunk_mat.set_shader_parameter("roughness_val", 0.94)
	_registered_fog_mats.append(trunk_mat)

	var rock_mat := ShaderMaterial.new()
	rock_mat.shader = _surface_shader
	rock_mat.set_shader_parameter("albedo_color", StylePalette.SHORE_ROCK)
	rock_mat.set_shader_parameter("secondary_tint", StylePalette.SHORE_ROCK.darkened(0.18))
	rock_mat.set_shader_parameter("grain_scale", 1.1)
	rock_mat.set_shader_parameter("grain_strength", 0.10)
	rock_mat.set_shader_parameter("roughness_val", 0.92)
	_registered_fog_mats.append(rock_mat)

	var grass_mat := ShaderMaterial.new()
	grass_mat.shader = _foliage_shader
	grass_mat.set_shader_parameter("dark_color", StylePalette.PINE_DEEP.lightened(0.05))
	grass_mat.set_shader_parameter("light_color", StylePalette.FOREST_DARK.lightened(0.14))
	grass_mat.set_shader_parameter("rim_warm_color", StylePalette.DUSK_WARM)
	grass_mat.set_shader_parameter("sway_strength", 0.08)
	grass_mat.set_shader_parameter("sway_speed", 1.75)
	grass_mat.set_shader_parameter("height_sway_start", 0.04)
	grass_mat.set_shader_parameter("rim_amount", 0.42)
	_registered_fog_mats.append(grass_mat)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222

	# 2 distinct layered pine silhouettes via MultiMeshInstance3D
	var tree_transforms_a: Array[Transform3D] = []
	var tree_transforms_b: Array[Transform3D] = []
	var trunk_transforms: Array[Transform3D] = []

	for i in range(185):
		var x := rng.randf_range(-62.0, 62.0)
		var z := rng.randf_range(-58.0, 46.0)
		var y := get_terrain_height(x, z)
		# Keep trees above water, off the cabin pad, off the dirt path, and clear of the lake hero sightline from window/pier!
		if y < WATER_Y + 0.35:
			continue
		if absf(x) < 6.4 and z > -7.2 and z < 6.0:
			continue
		# Keep hero sightline channel open from cabin window toward pier & sunset ridges
		if x > -5.5 and x < 5.5 and z <= -4.5 and z >= -26.0:
			continue
		if _dist_to_trail(Vector2(x, z)) < 1.85:
			continue

		var scale := rng.randf_range(0.78, 1.48)
		var yaw := rng.randf_range(0.0, TAU)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale * rng.randf_range(0.92, 1.18), scale))
		var xf := Transform3D(basis, Vector3(x, y - 0.15, z))
		if i % 2 == 0:
			tree_transforms_a.append(xf)
		else:
			tree_transforms_b.append(xf)
		var tbasis := Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale, scale))
		trunk_transforms.append(Transform3D(tbasis, Vector3(x, y + 1.0 * scale, z)))

	# Add a few deliberate dark pines framing far left & far right edges of the lake view
	var frame_spots: Array[Vector3] = [
		Vector3(-9.5, get_terrain_height(-9.5, -10.5), -10.5),
		Vector3(-12.2, get_terrain_height(-12.2, -12.2), -12.2),
		Vector3(9.4, get_terrain_height(9.4, -10.2), -10.2),
		Vector3(12.5, get_terrain_height(12.5, -12.0), -12.0),
		Vector3(-7.6, get_terrain_height(-7.6, -4.0), -4.0),
		Vector3(7.4, get_terrain_height(7.4, -4.2), -4.2),
	]
	for idx in range(frame_spots.size()):
		var fp: Vector3 = frame_spots[idx]
		var sc := 1.12 + 0.16 * float(idx % 3)
		var xf := Transform3D(Basis(Vector3.UP, float(idx) * 1.1).scaled(Vector3(sc, sc, sc)), fp + Vector3(0.0, -0.15, 0.0))
		tree_transforms_a.append(xf)
		trunk_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), fp + Vector3(0.0, 1.0 * sc, 0.0)))

	_spawn_multimesh("PinesTall", _build_pine_mesh(4, 7.6, 2.25), pine_mat_a, tree_transforms_a)
	_spawn_multimesh("PinesCompact", _build_pine_mesh(3, 6.1, 2.05), pine_mat_a, tree_transforms_b)
	_spawn_multimesh("PineTrunks", _build_trunk_mesh(2.6, 0.24), trunk_mat, trunk_transforms)

	# Shore & forest boulders (2 silhouettes)
	var rock_a: Array[Transform3D] = []
	var rock_b: Array[Transform3D] = []
	for i in range(68):
		var x := rng.randf_range(-34.0, 34.0)
		var z := rng.randf_range(-20.0, 18.0)
		var y := get_terrain_height(x, z)
		if y < WATER_Y - 0.15:
			continue
		if absf(x) < 4.8 and z > -6.0 and z < 4.5:
			continue
		if _dist_to_trail(Vector2(x, z)) < 1.35:
			continue
		var sc := rng.randf_range(0.45, 1.45)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * 1.15, sc * 0.72, sc)), Vector3(x, y + 0.05, z))
		if i % 2 == 0:
			rock_a.append(xf)
		else:
			rock_b.append(xf)
	_spawn_multimesh("RocksA", _build_rock_mesh(11), rock_mat, rock_a)
	_spawn_multimesh("RocksB", _build_rock_mesh(29), rock_mat, rock_b)

	# Wind-swaying grass tufts along trail edges & shoreline
	var grass_xfs: Array[Transform3D] = []
	for i in range(340):
		var x := rng.randf_range(-24.0, 24.0)
		var z := rng.randf_range(-16.0, 14.0)
		var y := get_terrain_height(x, z)
		if y < WATER_Y + 0.18:
			continue
		if absf(x) < 4.1 and z > -5.2 and z < 3.6:
			continue
		if _dist_to_trail(Vector2(x, z)) < 0.78:
			continue
		var sc := rng.randf_range(0.75, 1.45)
		grass_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(x, y - 0.02, z)))
	_spawn_multimesh("GrassTufts", _build_grass_tuft_mesh(), grass_mat, grass_xfs)


func _spawn_multimesh(node_name: String, mesh: Mesh, mat: Material, transforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
