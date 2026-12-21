class_name CleaningDecal
extends Node3D

## M1 Card 1: preset grime spots inside the cabin.
## Walls/floor use Godot Decals restricted by cull_mask to the cabin surface render layer.
## Window grime uses thin alpha quads because Decals cannot project onto the glass shader.

signal spot_cleaned(world_pos: Vector3, cleaned: int, total: int)
signal spot_cleaned_at(index: int)
signal chain_started(remaining: int)
signal all_cleaned()

const SCRUB_SECONDS_MIN := 0.25
const SCRUB_SECONDS_MAX := 0.35
const DISSOLVE_SECONDS := 0.24
const CHAIN_TOTAL_SECONDS := 0.5
const CHAIN_STAGGER_SECONDS := 0.14
const MAX_REACH := 3.3
const AIM_RADIUS_FLOOR := 0.46
const AIM_RADIUS_WALL := 0.44
const CHAIN_RATIO := 0.9
const ASSIST_REMAINING := 5
const TIER2_SPEED_MULT := 1.65
const TIER2_RADIUS_MULT := 1.35
const TIER2_REACH_BONUS := 0.6

const GRIME_COLORS: Array[Color] = [
	Color(0.24, 0.19, 0.14, 0.88),
	Color(0.20, 0.22, 0.18, 0.84),
	Color(0.28, 0.23, 0.16, 0.82),
]

var spots: Array[Dictionary] = []
var total: int = 0
var cleaned_count: int = 0
var chain_done: bool = false
var _all_emitted: bool = false
var _demo_freeze: bool = false
var _grime_tex: ImageTexture
var _glint_tex: ImageTexture
var _glint_time: float = 0.0
var _foam: GPUParticles3D
var _scrub_foam: GPUParticles3D
var _scrub_foam_cd: float = 0.0
var _active_scrub: Dictionary = {}
var _spot_nodes: Array[Node] = []
var shed_mode := false
var tool_tier: int = 1


func set_tool_tier(tier: int) -> void:
	tool_tier = maxi(1, tier)


func scrub_speed_mult() -> float:
	return TIER2_SPEED_MULT if tool_tier >= 2 else 1.0


func aim_radius_mult() -> float:
	return TIER2_RADIUS_MULT if tool_tier >= 2 else 1.0


func reach_distance() -> float:
	return MAX_REACH + (TIER2_REACH_BONUS if tool_tier >= 2 else 0.0)


func _ready() -> void:
	name = "CleaningDecal"
	_build_grime_texture()
	_build_glint_texture()
	_build_foam_particles()


func _build_grime_texture() -> void:
	if _grime_tex != null:
		return
	const SIZE := 128
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 7331
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	var half := SIZE * 0.5
	for y in range(SIZE):
		for x in range(SIZE):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var falloff := clampf(1.0 - smoothstep(0.35, 0.96, d), 0.0, 1.0)
			var nv := noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var a := falloff * smoothstep(0.22, 0.72, nv) * 0.92
			var shade := 0.75 + 0.25 * nv
			img.set_pixel(x, y, Color(shade, shade * 0.94, shade * 0.86, a))
	var tex := ImageTexture.create_from_image(img)
	_grime_tex = tex


func _build_glint_texture() -> void:
	if _glint_tex != null:
		return
	const SIZE := 64
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var half := SIZE * 0.5
	for y in range(SIZE):
		for x in range(SIZE):
			var dx := (float(x) + 0.5 - half) / half
			var dy := (float(y) + 0.5 - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var halo := clampf(1.0 - smoothstep(0.0, 0.55, d), 0.0, 1.0)
			var star_h := clampf(1.0 - absf(dy) * 9.0, 0.0, 1.0) * clampf(1.0 - absf(dx) * 1.15, 0.0, 1.0)
			var star_v := clampf(1.0 - absf(dx) * 9.0, 0.0, 1.0) * clampf(1.0 - absf(dy) * 1.15, 0.0, 1.0)
			var a := clampf(halo * halo * 0.8 + (star_h + star_v) * 0.8, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.93, 0.72, a))
	_glint_tex = ImageTexture.create_from_image(img)


func _glint_offset(local_pos: Vector3, kind: String) -> Vector3:
	if kind == "quad":
		return Vector3(0.0, 0.0, 0.07)
	if local_pos.y < 0.7:
		return Vector3(0.0, 0.07, 0.0)
	if local_pos.x < -(Cabin.HALF_W - 0.4):
		return Vector3(0.09, 0.0, 0.0)
	if local_pos.x > Cabin.HALF_W - 0.4:
		return Vector3(-0.09, 0.0, 0.0)
	if local_pos.z > Cabin.HALF_D - 0.4:
		return Vector3(0.0, 0.0, -0.08)
	return Vector3(0.0, 0.0, 0.07)


func _add_glint(local_pos: Vector3, kind: String) -> Sprite3D:
	var glint := Sprite3D.new()
	glint.name = "GrimeGlint_%d" % spots.size()
	glint.texture = _glint_tex
	glint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glint.shaded = false
	glint.transparent = true
	glint.double_sided = true
	glint.pixel_size = 0.0068
	glint.position = local_pos + _glint_offset(local_pos, kind)
	glint.modulate = Color(1.0, 0.86, 0.46, 0.0)
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.visible = false
	add_child(glint)
	_spot_nodes.append(glint)
	return glint


func _build_foam_particles() -> void:
	_foam = GPUParticles3D.new()
	_foam.name = "ScrubFoam"
	_foam.amount = 14
	_foam.lifetime = 0.5
	_foam.one_shot = true
	_foam.explosiveness = 0.92
	_foam.emitting = false
	_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.16
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 78.0
	proc.initial_velocity_min = 0.5
	proc.initial_velocity_max = 1.3
	proc.gravity = Vector3(0.0, -1.4, 0.0)
	proc.scale_min = 0.55
	proc.scale_max = 1.15
	proc.color = Color(0.97, 0.98, 1.0, 0.94)
	_foam.process_material = proc
	var bubble := SphereMesh.new()
	bubble.radius = 0.026
	bubble.height = 0.052
	bubble.radial_segments = 8
	bubble.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.98, 1.0, 0.95)
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color(0.86, 0.94, 1.0)
	mat.emission_energy_multiplier = 0.35
	bubble.material = mat
	_foam.draw_pass_1 = bubble
	add_child(_foam)

	_scrub_foam = GPUParticles3D.new()
	_scrub_foam.name = "ScrubTrailFoam"
	_scrub_foam.amount = 7
	_scrub_foam.lifetime = 0.34
	_scrub_foam.one_shot = true
	_scrub_foam.explosiveness = 0.85
	_scrub_foam.emitting = false
	_scrub_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sproc := ParticleProcessMaterial.new()
	sproc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sproc.emission_sphere_radius = 0.14
	sproc.direction = Vector3(0.0, 0.85, 0.0)
	sproc.spread = 82.0
	sproc.initial_velocity_min = 0.25
	sproc.initial_velocity_max = 0.72
	sproc.gravity = Vector3(0.0, -0.95, 0.0)
	sproc.scale_min = 0.38
	sproc.scale_max = 0.75
	sproc.color = Color(0.95, 0.99, 1.0, 0.88)
	_scrub_foam.process_material = sproc
	_scrub_foam.draw_pass_1 = bubble
	add_child(_scrub_foam)


func build_for_cabin() -> void:
	clear()
	shed_mode = false
	_grime_tex = null
	_build_grime_texture()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219

	# Floor grime: 12 overlapping decals across the cabin floor.
	var floor_spots: Array[Vector3] = [
		Vector3(-1.9, 0.0, -1.7), Vector3(-1.35, 0.0, -1.15), Vector3(-0.65, 0.0, -1.75),
		Vector3(-2.25, 0.0, -0.35), Vector3(-1.55, 0.0, 0.25), Vector3(-0.4, 0.0, -0.75),
		Vector3(0.65, 0.0, -1.6), Vector3(1.45, 0.0, -1.0), Vector3(2.35, 0.0, -1.55),
		Vector3(1.9, 0.0, -0.1), Vector3(-2.2, 0.0, 0.95), Vector3(0.85, 0.0, 0.45),
	]
	for p: Vector3 in floor_spots:
		var w := rng.randf_range(0.72, 1.08)
		var d := rng.randf_range(0.72, 1.08)
		_add_decal_spot(Vector3(p.x, Cabin.FLOOR_Y + 0.03, p.z), Vector3(w, 0.22, d), Vector3.ZERO, AIM_RADIUS_FLOOR, 0.3)

	# West wall (x = -HALF_W): rotation.z = +PI/2 lays the decal footprint on the wall plane.
	var west_spots: Array[Vector3] = [
		Vector3(-Cabin.HALF_W + 0.14, Cabin.FLOOR_Y + 1.05, -1.55),
		Vector3(-Cabin.HALF_W + 0.14, Cabin.FLOOR_Y + 1.55, -0.55),
		Vector3(-Cabin.HALF_W + 0.14, Cabin.FLOOR_Y + 0.95, 0.55),
		Vector3(-Cabin.HALF_W + 0.14, Cabin.FLOOR_Y + 1.75, 1.45),
		Vector3(-Cabin.HALF_W + 0.14, Cabin.FLOOR_Y + 1.15, -2.0),
	]
	for p: Vector3 in west_spots:
		var h := rng.randf_range(0.66, 0.95)
		var w := rng.randf_range(0.78, 1.05)
		_add_decal_spot(p, Vector3(h, 0.3, w), Vector3(0.0, 0.0, -PI * 0.5), AIM_RADIUS_WALL, 0.34)

	# East wall (x = +HALF_W)
	var east_spots: Array[Vector3] = [
		Vector3(Cabin.HALF_W - 0.14, Cabin.FLOOR_Y + 1.2, -1.7),
		Vector3(Cabin.HALF_W - 0.14, Cabin.FLOOR_Y + 1.65, -0.85),
		Vector3(Cabin.HALF_W - 0.14, Cabin.FLOOR_Y + 1.0, 0.05),
		Vector3(Cabin.HALF_W - 0.14, Cabin.FLOOR_Y + 1.5, -2.1),
	]
	for p: Vector3 in east_spots:
		var h := rng.randf_range(0.66, 0.92)
		var w := rng.randf_range(0.78, 1.05)
		_add_decal_spot(p, Vector3(h, 0.3, w), Vector3(0.0, 0.0, PI * 0.5), AIM_RADIUS_WALL, 0.42)

	# South wall (z = +HALF_D) either side of the door opening.
	var south_spots: Array[Vector3] = [
		Vector3(-2.15, Cabin.FLOOR_Y + 1.25, Cabin.HALF_D - 0.14),
		Vector3(-1.65, Cabin.FLOOR_Y + 0.95, Cabin.HALF_D - 0.14),
		Vector3(1.8, Cabin.FLOOR_Y + 1.2, Cabin.HALF_D - 0.14),
		Vector3(2.35, Cabin.FLOOR_Y + 1.65, Cabin.HALF_D - 0.14),
	]
	for p: Vector3 in south_spots:
		var h := rng.randf_range(0.62, 0.88)
		var w := rng.randf_range(0.72, 0.98)
		_add_decal_spot(p, Vector3(w, 0.3, h), Vector3(-PI * 0.5, 0.0, 0.0), AIM_RADIUS_WALL, 0.5)

	# North panoramic window: thin alpha quads (never Decals on glass).
	var win_spots: Array[Vector2] = [
		Vector2(-1.55, 2.12), Vector2(-0.45, 1.72), Vector2(0.62, 2.18), Vector2(1.62, 1.78),
	]
	for wp: Vector2 in win_spots:
		var qw := rng.randf_range(0.62, 0.86)
		var qh := rng.randf_range(0.5, 0.72)
		_add_quad_spot(Vector3(wp.x, wp.y, -Cabin.HALF_D + 0.085), Vector2(qw, qh), rng.randf_range(-0.3, 0.3))

	total = spots.size()
	cleaned_count = 0
	chain_done = false
	_all_emitted = false
	_demo_freeze = false
	_glint_time = 0.0


func build_for_shed() -> void:
	clear()
	shed_mode = true
	_grime_tex = null
	_build_grime_texture()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261220
	# Node sits at the shed centre on the deck top (local y = 0). Alpha quads everywhere:
	# the pier timber is not on the cabin decal layer, and quads share the cabin dissolve.
	var floor_spots: Array[Vector2] = [
		Vector2(-1.8, -1.7), Vector2(-0.7, -0.9), Vector2(0.9, -1.8), Vector2(1.9, -0.7),
		Vector2(-1.9, 0.4), Vector2(-0.2, 0.9), Vector2(1.4, 1.2), Vector2(-1.2, 1.9),
	]
	for p: Vector2 in floor_spots:
		var pos := Vector3(p.x, 0.03, p.y)
		_add_quad_spot(pos, Vector2(rng.randf_range(0.72, 1.0), rng.randf_range(0.72, 1.0)), 0.0, Vector3(-PI * 0.5, 0.0, 0.0))
		_fix_glint_normal(pos, Vector3.UP)
	var west_spots: Array[Vector2] = [Vector2(1.35, -1.5), Vector2(1.05, -0.2), Vector2(1.6, 1.0), Vector2(0.95, 1.9)]
	for p: Vector2 in west_spots:
		var pos := Vector3(-2.42, p.x, p.y)
		_add_quad_spot(pos, Vector2(rng.randf_range(0.7, 0.95), rng.randf_range(0.62, 0.85)), 0.0, Vector3(0.0, PI * 0.5, 0.0))
		_fix_glint_normal(pos, Vector3.RIGHT)
	var east_spots: Array[Vector2] = [Vector2(1.5, -1.4), Vector2(1.0, -0.1), Vector2(1.65, 1.1), Vector2(1.2, 2.0)]
	for p: Vector2 in east_spots:
		var pos := Vector3(2.42, p.x, p.y)
		_add_quad_spot(pos, Vector2(rng.randf_range(0.7, 0.95), rng.randf_range(0.62, 0.85)), 0.0, Vector3(0.0, -PI * 0.5, 0.0))
		_fix_glint_normal(pos, Vector3.LEFT)
	var back_spots: Array[Vector2] = [Vector2(-1.5, 1.45), Vector2(0.2, 1.1), Vector2(1.5, 1.55)]
	for p: Vector2 in back_spots:
		var pos := Vector3(p.x, p.y, -2.42)
		_add_quad_spot(pos, Vector2(rng.randf_range(0.75, 1.0), rng.randf_range(0.62, 0.85)), 0.0)
		_fix_glint_normal(pos, Vector3.BACK)
	total = spots.size()
	cleaned_count = 0
	chain_done = false
	_all_emitted = false
	_demo_freeze = false
	_glint_time = 0.0


func _fix_glint_normal(local_pos: Vector3, normal: Vector3) -> void:
	if spots.is_empty():
		return
	var glint: Sprite3D = spots[spots.size() - 1].get("glint", null)
	if glint != null and is_instance_valid(glint):
		glint.position = local_pos + normal * 0.09


func _make_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _grime_tex
	mat.albedo_color = Color(0.62, 0.56, 0.48, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.96
	mat.metallic = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


func _add_decal_spot(local_pos: Vector3, size: Vector3, rot: Vector3, aim_radius: float, hardness: float) -> void:
	var decal := Decal.new()
	decal.name = "GrimeDecal_%d" % spots.size()
	decal.texture_albedo = _grime_tex
	decal.albedo_mix = 1.0
	decal.modulate = GRIME_COLORS[spots.size() % GRIME_COLORS.size()]
	decal.size = size
	decal.position = local_pos
	decal.rotation = rot
	decal.cull_mask = 1 << Cabin.DECAL_SURFACE_LAYER_BIT
	decal.distance_fade_enabled = false
	decal.upper_fade = 0.15
	decal.lower_fade = 0.15
	add_child(decal)
	decal.top_level = false
	_spot_nodes.append(decal)
	var glint := _add_glint(local_pos, "decal")
	spots.append({
		"kind": "decal",
		"node": decal,
		"glint": glint,
		"local_pos": local_pos,
		"base_size": size,
		"base_rot": rot,
		"aim_radius": aim_radius,
		"hardness": hardness,
		"scrub": 0.0,
		"need": lerpf(SCRUB_SECONDS_MIN, SCRUB_SECONDS_MAX, hardness),
		"state": "dirty",
		"dissolve": 0.0,
		"chain_delay": -1.0,
	})


func _add_quad_spot(local_pos: Vector3, quad_size: Vector2, rot_z: float, rot: Vector3 = Vector3.ZERO) -> void:
	var mesh := QuadMesh.new()
	mesh.size = quad_size
	var mi := MeshInstance3D.new()
	mi.name = "WindowGrime_%d" % spots.size()
	mi.mesh = mesh
	mi.material_override = _make_material()
	mi.position = local_pos
	mi.rotation = rot if rot != Vector3.ZERO else Vector3(0.0, 0.0, rot_z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_spot_nodes.append(mi)
	var glint := _add_glint(local_pos, "quad")
	spots.append({
		"kind": "quad",
		"node": mi,
		"glint": glint,
		"local_pos": local_pos,
		"base_size": Vector3(quad_size.x, quad_size.y, 1.0),
		"base_rot": mi.rotation,
		"aim_radius": 0.36,
		"hardness": 0.25,
		"scrub": 0.0,
		"need": lerpf(SCRUB_SECONDS_MIN, SCRUB_SECONDS_MAX, 0.25),
		"state": "dirty",
		"dissolve": 0.0,
		"chain_delay": -1.0,
	})


func clear() -> void:
	for n: Node in _spot_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_spot_nodes.clear()
	spots.clear()
	total = 0
	cleaned_count = 0
	chain_done = false
	_all_emitted = false
	_active_scrub = {}
	_demo_freeze = false
	_glint_time = 0.0


func set_active(active: bool) -> void:
	visible = active
	if not active:
		_active_scrub = {}


func get_ratio() -> float:
	return float(cleaned_count) / float(maxi(1, total))


func get_stats() -> Dictionary:
	return {"total": total, "cleaned": cleaned_count, "ratio": get_ratio(), "chain_done": chain_done}


func get_cleaned_indices() -> Array[int]:
	var out: Array[int] = []
	for i in range(spots.size()):
		var st := str(spots[i]["state"])
		if st == "done" or st == "dissolving" or st == "queued":
			out.append(i)
	return out


func apply_saved_cleaned(indices: Array) -> void:
	var wanted := {}
	for v: Variant in indices:
		wanted[int(v)] = true
	cleaned_count = 0
	_all_emitted = false
	_active_scrub = {}
	for i in range(spots.size()):
		var spot: Dictionary = spots[i]
		spot["scrub"] = 0.0
		spot["dissolve"] = 0.0
		spot["chain_delay"] = -1.0
		var node: Node = spot["node"]
		if wanted.has(i):
			spot["state"] = "done"
			spot["dissolve"] = 1.0
			if node is Node3D:
				(node as Node3D).visible = false
			cleaned_count += 1
		else:
			spot["state"] = "dirty"
			if node is Node3D:
				(node as Node3D).visible = true
			_apply_dissolve_visual(spot, 0.0)
	chain_done = total > 0 and cleaned_count >= total
	update_cleaning(0.0)
	if total > 0 and cleaned_count < total and get_ratio() >= CHAIN_RATIO:
		# Saved mid-chain: queue the remaining spots instead of stranding them dirty.
		chain_done = false
		trigger_chain_if_needed()


func _world_center(spot: Dictionary) -> Vector3:
	var local_pos: Vector3 = spot["local_pos"]
	return to_global(local_pos)


func count_remaining() -> int:
	return total - cleaned_count


func nearest_remaining_world(origin_world: Vector3) -> Dictionary:
	var best := -1
	var best_dist := INF
	for i in range(spots.size()):
		var st := str(spots[i]["state"])
		if st != "dirty" and st != "scrubbing":
			continue
		var c := _world_center(spots[i])
		var d := c.distance_to(origin_world)
		if d < best_dist:
			best_dist = d
			best = i
	if best < 0:
		return {}
	var spot: Dictionary = spots[best]
	var local_pos: Vector3 = spot["local_pos"]
	var area := "地板"
	if shed_mode:
		area = "棚屋墙面" if local_pos.y >= 0.4 else "棚屋地板"
	elif str(spot["kind"]) == "quad":
		area = "窗玻璃"
	elif local_pos.y >= 0.7:
		if local_pos.x < -(Cabin.HALF_W - 0.4):
			area = "西墙"
		elif local_pos.x > Cabin.HALF_W - 0.4:
			area = "东墙"
		elif local_pos.z > Cabin.HALF_D - 0.4:
			area = "南墙"
		else:
			area = "墙面"
	return {"local_pos": local_pos, "world_pos": _world_center(spot), "area": area, "distance": best_dist}


func _update_glints() -> void:
	var remaining := count_remaining()
	var assist := remaining <= ASSIST_REMAINING and remaining > 0 and not chain_done
	for i in range(spots.size()):
		var spot: Dictionary = spots[i]
		var glint: Sprite3D = spot.get("glint", null)
		if glint == null or not is_instance_valid(glint):
			continue
		var st := str(spot["state"])
		if not assist or (st != "dirty" and st != "scrubbing"):
			if glint.visible:
				glint.visible = false
			continue
		glint.visible = true
		var pulse := 0.62 + 0.38 * sin(_glint_time * 3.2 + float(i) * 1.7)
		var a := 0.55 + 0.42 * pulse
		if st == "scrubbing":
			a = 1.0
		glint.modulate = Color(1.0, 0.86, 0.46, clampf(a, 0.0, 1.0))
		var sc := 0.92 + 0.22 * pulse
		glint.scale = Vector3(sc, sc, sc)


func find_aimed_spot(origin: Vector3, forward: Vector3) -> int:
	var best := -1
	var best_margin := 0.0
	for i in range(spots.size()):
		var spot: Dictionary = spots[i]
		if str(spot["state"]) != "dirty" and str(spot["state"]) != "scrubbing":
			continue
		var c := _world_center(spot)
		var to := c - origin
		var dist := to.length()
		if dist <= 0.05 or dist > reach_distance():
			continue
		var dir := to / dist
		var d := dir.dot(forward)
		if d <= 0.0:
			continue
		# Angular radius scaled by the spot's physical aim radius at its distance.
		var radius: float = float(spot["aim_radius"]) * aim_radius_mult()
		var max_angle := atan2(radius, dist) + 0.05
		var ang := acos(clampf(d, -1.0, 1.0))
		var margin := ang - max_angle
		if margin <= 0.0 and (best < 0 or margin < best_margin):
			best = i
			best_margin = margin
	return best


func scrub_ray(origin: Vector3, forward: Vector3, dt: float, moved: bool) -> Dictionary:
	var result := {"hit": false, "spot": -1, "cleaned_now": false, "chain": false}
	var idx := find_aimed_spot(origin, forward)
	if idx < 0:
		if not _active_scrub.is_empty():
			var prev: Dictionary = spots[int(_active_scrub["index"])]
			if str(prev["state"]) == "scrubbing":
				prev["state"] = "dirty"
			_active_scrub = {}
		return result
	result["hit"] = true
	result["spot"] = idx
	var spot: Dictionary = spots[idx]
	# Sweeping the crosshair onto a dirty spot is itself movement; holding the button on it scrubs it down.
	spot["state"] = "scrubbing"
	spot["scrub"] = float(spot["scrub"]) + dt * scrub_speed_mult()
	_active_scrub = {"index": idx}
	var scrub_ratio := clampf(float(spot["scrub"]) / maxf(0.01, float(spot["need"])), 0.0, 1.0)
	_apply_dissolve_visual(spot, scrub_ratio * 0.35)
	_scrub_foam_cd -= dt
	if _scrub_foam_cd <= 0.0:
		_scrub_foam_cd = 0.14
		_emit_scrub_foam(_world_center(spot))
	if float(spot["scrub"]) >= float(spot["need"]):
		_begin_dissolve(idx, false)
		result["cleaned_now"] = true
		result["chain"] = chain_done
	return result


func release_scrub() -> void:
	if not _active_scrub.is_empty():
		var idx := int(_active_scrub["index"])
		if idx >= 0 and idx < spots.size():
			var spot: Dictionary = spots[idx]
			if str(spot["state"]) == "scrubbing":
				spot["state"] = "dirty"
	_active_scrub = {}
	_scrub_foam_cd = 0.0


func _begin_dissolve(idx: int, chained: bool) -> void:
	var spot: Dictionary = spots[idx]
	if str(spot["state"]) == "done" or str(spot["state"]) == "dissolving":
		return
	spot["state"] = "dissolving"
	var partial_t := clampf(float(spot["scrub"]) / maxf(0.01, float(spot["need"])), 0.0, 1.0) * 0.35
	spot["dissolve"] = partial_t if chained else 0.35
	spot["chained"] = chained
	cleaned_count += 1
	var pos := _world_center(spot)
	_emit_foam(pos)
	spot_cleaned.emit(pos, cleaned_count, total)
	spot_cleaned_at.emit(idx)


func debug_leave_only(indices: Array[int]) -> void:
	_demo_freeze = false
	_emit_all_cleaned_guard_reset()
	chain_done = false
	cleaned_count = 0
	for i in range(spots.size()):
		var spot: Dictionary = spots[i]
		var node: Node = spot["node"]
		if i in indices:
			spot["state"] = "dirty"
			spot["dissolve"] = 0.0
			spot["scrub"] = 0.0
			if node is Node3D:
				(node as Node3D).visible = true
			_apply_dissolve_visual(spot, 0.0)
		else:
			spot["state"] = "done"
			spot["dissolve"] = 1.0
			if node is Node3D:
				(node as Node3D).visible = false
			cleaned_count += 1
	update_cleaning(0.0)


func debug_mark_progress(ratio: float) -> void:
	# Capture helper: instantly dissolve spots up to the requested completion ratio.
	_demo_freeze = false
	_emit_all_cleaned_guard_reset()
	var target := int(ceil(float(total) * clampf(ratio, 0.0, 1.0)))
	var cleaned_now := 0
	for i in range(spots.size()):
		var spot: Dictionary = spots[i]
		if str(spot["state"]) != "dirty" and str(spot["state"]) != "scrubbing":
			continue
		if cleaned_now >= target:
			break
		spot["state"] = "done"
		spot["dissolve"] = 1.0
		var node: Node = spot["node"]
		if node is Node3D:
			(node as Node3D).visible = false
		cleaned_count += 1
		cleaned_now += 1


func _emit_all_cleaned_guard_reset() -> void:
	_all_emitted = false


func debug_partial_dissolve(fraction: float) -> void:
	# Capture helper: freeze a few spots mid-dissolve (scaled + foam + visible meter) for the "during" screenshot.
	_demo_freeze = false
	var shown := 0
	for i in range(spots.size()):
		var spot: Dictionary = spots[i]
		if str(spot["state"]) != "dirty":
			continue
		if shown >= 4:
			break
		_begin_dissolve(i, false)
		spot["dissolve"] = fraction
		_apply_dissolve_visual(spot, clampf(fraction, 0.0, 1.0))
		shown += 1
	_demo_freeze = true


func _emit_foam(world_pos: Vector3) -> void:
	if _foam == null:
		return
	_foam.global_position = world_pos
	_foam.restart()
	_foam.emitting = true


func _emit_scrub_foam(world_pos: Vector3) -> void:
	if _scrub_foam == null:
		return
	_scrub_foam.global_position = world_pos
	_scrub_foam.restart()
	_scrub_foam.emitting = true


func trigger_chain_if_needed() -> bool:
	if chain_done or total <= 0:
		return false
	if get_ratio() < CHAIN_RATIO:
		return false
	var remaining: Array[int] = []
	for i in range(spots.size()):
		var st := str(spots[i]["state"])
		if st == "dirty" or st == "scrubbing":
			remaining.append(i)
	chain_done = true
	_active_scrub = {}
	chain_started.emit(remaining.size())
	if remaining.is_empty():
		_emit_all_cleaned()
		return true
	var step := 0.0
	if remaining.size() > 1:
		var budget := maxf(0.05, CHAIN_TOTAL_SECONDS - DISSOLVE_SECONDS)
		step = minf(CHAIN_STAGGER_SECONDS, budget / float(remaining.size() - 1))
	for idx: int in remaining:
		var spot: Dictionary = spots[idx]
		spot["chain_delay"] = 0.0
		spot["state"] = "queued"
	for i in range(remaining.size()):
		spots[remaining[i]]["chain_delay"] = step * float(i)
	return true


func _emit_all_cleaned() -> void:
	if _all_emitted:
		return
	_all_emitted = true
	all_cleaned.emit()


func _apply_dissolve_visual(spot: Dictionary, t: float) -> void:
	var ease_t := t * t * (3.0 - 2.0 * t)
	var node: Node = spot["node"]
	if node is Decal:
		var decal := node as Decal
		var base_size: Vector3 = spot["base_size"]
		var shrink := maxf(1.0 - ease_t * 0.82, 0.18)
		decal.size = base_size * shrink
		decal.albedo_mix = maxf(0.0, 1.0 - ease_t)
		decal.modulate.a = maxf(0.0, 1.0 - ease_t * 0.9)
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var sc := lerpf(1.0, 0.12, ease_t)
		mi.scale = Vector3(sc, sc, 1.0)
		if mi.material_override is StandardMaterial3D:
			(mi.material_override as StandardMaterial3D).albedo_color.a = maxf(0.0, 1.0 - ease_t)


func update_cleaning(dt: float) -> void:
	if _demo_freeze:
		return
	_glint_time += dt
	# Queue chain-clears so the last few spots dissolve one after another within ~0.5s.
	for i in range(spots.size()):
		var spot: Dictionary = spots[i]
		if str(spot["state"]) == "queued":
			spot["chain_delay"] = float(spot["chain_delay"]) - dt
			if float(spot["chain_delay"]) <= 0.0:
				spot["state"] = "dirty"
				_begin_dissolve(i, true)
		elif str(spot["state"]) == "dissolving":
			spot["dissolve"] = float(spot["dissolve"]) + dt / DISSOLVE_SECONDS
			var t := clampf(float(spot["dissolve"]), 0.0, 1.0)
			_apply_dissolve_visual(spot, t)
			if t >= 1.0:
				spot["state"] = "done"
				if spot["node"] is Node3D:
					(spot["node"] as Node3D).visible = false
				if chain_done and cleaned_count >= total:
					_emit_all_cleaned()
	if chain_done and cleaned_count >= total:
		_emit_all_cleaned()
	_update_glints()


func auto_clear_all() -> void:
	for i in range(spots.size()):
		_begin_dissolve(i, true)
	chain_done = true
	_emit_all_cleaned()
