class_name PropsCarry
extends Node3D

## M1 Card 1: physical garbage props and the outdoor scrap bin.
## E grabs, LMB lobs with a light arc into the bin (+1 material), RMB sets down gently.

signal trash_binned(material_id: String, world_pos: Vector3)
signal trash_binned_indexed(index: int, material_id: String)
signal trash_picked(kind: String)
signal trash_dropped()
signal trash_returned(in_hand: bool)

const THROW_SPEED := 5.4
const THROW_LIFT := 1.15
const GRAVITY := 9.8
const BIN_CATCH_RADIUS := 1.25
const BIN_LOCAL_POS := Vector3(1.55, -0.04, Cabin.HALF_D + 0.85)
const MAX_REACH := 2.6
const AIM_RADIUS := 0.42
const CARRY_LOCAL := Vector3(0.20, -0.42, -0.80)
const CARRY_SCALE := 0.58

var items: Array[Dictionary] = []
var carried_index: int = -1
var _flying: Array[Dictionary] = []
var _bin_root: Node3D
var _rng := RandomNumberGenerator.new()
var _built := false
var floor_y := Cabin.FLOOR_Y
var half_w := Cabin.HALF_W
var half_d := Cabin.HALF_D
var bin_pos := BIN_LOCAL_POS
var shed_mode := false


func _ready() -> void:
	name = "PropsCarry"
	_rng.seed = 424242


func build_for_cabin() -> void:
	clear()
	floor_y = Cabin.FLOOR_Y
	half_w = Cabin.HALF_W
	half_d = Cabin.HALF_D
	bin_pos = BIN_LOCAL_POS
	shed_mode = false
	if _built:
		return
	_built = true
	_rng.seed = 424242
	# Seven indoor test props, kept clear of the door axis, workbench and regression placement spots.
	var specs: Array[Dictionary] = [
		{"kind": "bag", "pos": Vector3(-2.55, Cabin.FLOOR_Y, -1.65), "rot": 0.4, "material": "driftwood"},
		{"kind": "box", "pos": Vector3(-1.35, Cabin.FLOOR_Y, -2.12), "rot": -0.25, "material": "scrap_metal"},
		{"kind": "bag", "pos": Vector3(0.15, Cabin.FLOOR_Y, -2.2), "rot": 1.2, "material": "rough_fabric"},
		{"kind": "box", "pos": Vector3(1.72, Cabin.FLOOR_Y, -2.1), "rot": 0.32, "material": "driftwood"},
		{"kind": "bag", "pos": Vector3(2.68, Cabin.FLOOR_Y, -0.9), "rot": -0.6, "material": "copper_wire"},
		{"kind": "box", "pos": Vector3(-2.25, Cabin.FLOOR_Y, 0.6), "rot": 0.85, "material": "scrap_metal"},
		{"kind": "bag", "pos": Vector3(-2.72, Cabin.FLOOR_Y, 1.9), "rot": -0.15, "material": "rough_fabric"},
	]
	for sp: Dictionary in specs:
		_add_trash(sp["kind"], sp["pos"], float(sp["rot"]), str(sp["material"]))
	_build_bin()


func build_for_shed() -> void:
	clear()
	floor_y = Cabin.FLOOR_Y
	half_w = 2.5
	half_d = 2.5
	bin_pos = Vector3(2.0, Cabin.FLOOR_Y, 2.0)
	shed_mode = true
	if _built:
		return
	_built = true
	_rng.seed = 424243
	# Node sits at the shed centre with y = -FLOOR_Y so local floor_y is the deck top.
	var specs: Array[Dictionary] = [
		{"kind": "bag", "pos": Vector3(-1.85, Cabin.FLOOR_Y, -1.75), "rot": 0.5, "material": "driftwood"},
		{"kind": "box", "pos": Vector3(-0.75, Cabin.FLOOR_Y, -0.55), "rot": -0.3, "material": "scrap_metal"},
		{"kind": "bag", "pos": Vector3(0.55, Cabin.FLOOR_Y, 1.35), "rot": 1.1, "material": "rough_fabric"},
		{"kind": "box", "pos": Vector3(-1.95, Cabin.FLOOR_Y, 0.85), "rot": 0.8, "material": "scrap_metal"},
		{"kind": "bag", "pos": Vector3(1.25, Cabin.FLOOR_Y, -1.95), "rot": -0.5, "material": "copper_wire"},
		{"kind": "box", "pos": Vector3(1.05, Cabin.FLOOR_Y, 0.15), "rot": 0.25, "material": "driftwood"},
	]
	for sp: Dictionary in specs:
		_add_trash(sp["kind"], sp["pos"], float(sp["rot"]), str(sp["material"]))
	_build_bin()


func _add_trash(kind: String, local_pos: Vector3, rot_y: float, material: String) -> void:
	var node := Node3D.new()
	node.name = "Trash_%s_%d" % [kind, items.size()]
	node.position = local_pos
	node.rotation.y = rot_y
	if kind == "bag":
		_build_bag(node)
	else:
		_build_box(node)
	add_child(node)
	items.append({
		"node": node,
		"kind": kind,
		"local_pos": local_pos,
		"spawn_pos": local_pos,
		"rot_y": rot_y,
		"material": material,
		"state": "rest",
	})


func _build_bag(root: Node3D) -> void:
	var plastic := StandardMaterial3D.new()
	plastic.albedo_color = Color(0.16, 0.19, 0.17)
	plastic.roughness = 0.62
	plastic.metallic = 0.0
	var tie := StandardMaterial3D.new()
	tie.albedo_color = Color(0.78, 0.74, 0.64)
	tie.roughness = 0.85

	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.26
	body_mesh.height = 0.46
	body_mesh.radial_segments = 14
	body_mesh.rings = 8
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.material_override = plastic
	body.position = Vector3(0.0, 0.21, 0.0)
	body.scale = Vector3(1.0, 0.86, 0.92)
	root.add_child(body)

	var knot_mesh := CylinderMesh.new()
	knot_mesh.top_radius = 0.02
	knot_mesh.bottom_radius = 0.11
	knot_mesh.height = 0.16
	knot_mesh.radial_segments = 10
	var knot := MeshInstance3D.new()
	knot.mesh = knot_mesh
	knot.material_override = plastic
	knot.position = Vector3(0.02, 0.44, 0.0)
	knot.rotation.z = -0.22
	root.add_child(knot)

	var tie_mesh := TorusMesh.new()
	tie_mesh.inner_radius = 0.075
	tie_mesh.outer_radius = 0.115
	tie_mesh.rings = 12
	tie_mesh.ring_segments = 8
	var band := MeshInstance3D.new()
	band.mesh = tie_mesh
	band.material_override = tie
	band.position = Vector3(0.015, 0.425, 0.0)
	band.rotation.x = PI * 0.5
	root.add_child(band)


func _build_box(root: Node3D) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.56, 0.43, 0.29)
	wood.roughness = 0.88
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.38, 0.29, 0.20)
	dark.roughness = 0.9

	var crate := MeshInstance3D.new()
	var crate_mesh := BoxMesh.new()
	crate_mesh.size = Vector3(0.52, 0.36, 0.42)
	crate.mesh = crate_mesh
	crate.material_override = wood
	crate.position = Vector3(0.0, 0.18, 0.0)
	crate.rotation = Vector3(0.0, 0.0, 0.04)
	root.add_child(crate)

	for sz: float in [-0.215, 0.215]:
		var slat := MeshInstance3D.new()
		var slat_mesh := BoxMesh.new()
		slat_mesh.size = Vector3(0.56, 0.055, 0.03)
		slat.mesh = slat_mesh
		slat.material_override = dark
		slat.position = Vector3(0.0, 0.06, sz)
		root.add_child(slat)
		var top_slat := MeshInstance3D.new()
		top_slat.mesh = slat_mesh
		top_slat.material_override = dark
		top_slat.position = Vector3(0.0, 0.31, sz)
		root.add_child(top_slat)

	var lid := MeshInstance3D.new()
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(0.54, 0.035, 0.44)
	lid.mesh = lid_mesh
	lid.material_override = wood
	lid.position = Vector3(0.05, 0.39, 0.02)
	lid.rotation = Vector3(0.0, 0.12, -0.28)
	root.add_child(lid)


func _build_bin() -> void:
	_bin_root = Node3D.new()
	_bin_root.name = "ScrapBin"
	_bin_root.position = bin_pos
	add_child(_bin_root)

	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.32, 0.36, 0.34)
	frame.roughness = 0.55
	frame.metallic = 0.55
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.50, 0.38, 0.25)
	wood.roughness = 0.86

	var floor_mi := MeshInstance3D.new()
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(0.86, 0.05, 0.62)
	floor_mi.mesh = floor_mesh
	floor_mi.material_override = wood
	floor_mi.position = Vector3(0.0, 0.05, 0.0)
	_bin_root.add_child(floor_mi)

	for sx: float in [-0.4, 0.4]:
		for sz: float in [-0.28, 0.28]:
			var post := MeshInstance3D.new()
			var post_mesh := BoxMesh.new()
			post_mesh.size = Vector3(0.055, 0.78, 0.055)
			post.mesh = post_mesh
			post.material_override = frame
			post.position = Vector3(sx, 0.39, sz)
			_bin_root.add_child(post)

	for sy: float in [0.26, 0.52]:
		for sz: float in [-0.28, 0.28]:
			var rail_x := MeshInstance3D.new()
			var rx_mesh := BoxMesh.new()
			rx_mesh.size = Vector3(0.82, 0.035, 0.035)
			rail_x.mesh = rx_mesh
			rail_x.material_override = frame
			rail_x.position = Vector3(0.0, sy, sz)
			_bin_root.add_child(rail_x)
		for sx: float in [-0.4, 0.4]:
			var rail_z := MeshInstance3D.new()
			var rz_mesh := BoxMesh.new()
			rz_mesh.size = Vector3(0.035, 0.035, 0.58)
			rail_z.mesh = rz_mesh
			rail_z.material_override = frame
			rail_z.position = Vector3(sx, sy, 0.0)
			_bin_root.add_child(rail_z)

	var sign_mi := MeshInstance3D.new()
	var sign_mesh := BoxMesh.new()
	sign_mesh.size = Vector3(0.5, 0.18, 0.02)
	sign_mi.mesh = sign_mesh
	sign_mi.material_override = wood
	sign_mi.position = Vector3(0.0, 0.74, 0.3)
	sign_mi.rotation.x = -0.28
	_bin_root.add_child(sign_mi)


func clear() -> void:
	for it: Dictionary in items:
		var node: Node = it.get("node", null)
		if node != null and is_instance_valid(node):
			node.queue_free()
	items.clear()
	_flying.clear()
	carried_index = -1
	if _bin_root != null and is_instance_valid(_bin_root):
		_bin_root.queue_free()
	_bin_root = null
	_built = false


func reset_all() -> void:
	_drop_carried_instant()
	for it: Dictionary in items:
		var node: Node = it.get("node", null)
		if node is Node3D:
			var n := node as Node3D
			n.reparent(self, false)
			n.visible = true
			n.scale = Vector3.ONE
			n.position = it["local_pos"]
			n.rotation = Vector3(0.0, float(it["rot_y"]), 0.0)
		it["state"] = "rest"
	for f: Dictionary in _flying:
		var fn: Node = f.get("node", null)
		if fn != null and is_instance_valid(fn):
			fn.queue_free()
	_flying.clear()


func find_aimed_trash(origin: Vector3, forward: Vector3) -> int:
	if carried_index >= 0:
		return -1
	var best := -1
	var best_margin := 0.0
	for i in range(items.size()):
		var it: Dictionary = items[i]
		if str(it["state"]) != "rest":
			continue
		var node: Node3D = it["node"]
		var center := node.global_position + Vector3(0.0, 0.2, 0.0)
		var to := center - origin
		var dist := to.length()
		if dist <= 0.05 or dist > MAX_REACH:
			continue
		var d := (to / dist).dot(forward)
		if d <= 0.0:
			continue
		var max_angle := atan2(AIM_RADIUS, dist) + 0.04
		var margin := acos(clampf(d, -1.0, 1.0)) - max_angle
		if margin <= 0.0 and (best < 0 or margin < best_margin):
			best = i
			best_margin = margin
	return best


func is_carrying() -> bool:
	return carried_index >= 0 and carried_index < items.size()


func get_carried_kind() -> String:
	if not is_carrying():
		return ""
	return str(items[carried_index]["kind"])


func grab_trash(index: int) -> bool:
	if is_carrying() or index < 0 or index >= items.size():
		return false
	var it: Dictionary = items[index]
	if str(it["state"]) != "rest":
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var node: Node3D = it["node"]
	node.reparent(camera, false)
	node.position = CARRY_LOCAL
	node.rotation = Vector3(0.22, 0.42, 0.06)
	node.scale = Vector3.ONE * CARRY_SCALE
	it["state"] = "carried"
	carried_index = index
	trash_picked.emit(str(it["kind"]))
	return true


func throw_carried(player_velocity: Vector3 = Vector3.ZERO) -> bool:
	if not is_carrying():
		return false
	var idx := carried_index
	var it: Dictionary = items[idx]
	var node: Node3D = it["node"]
	var camera := get_viewport().get_camera_3d()
	var origin := node.global_position
	node.reparent(self, true)
	node.scale = Vector3.ONE
	node.global_position = origin
	var forward := -camera.global_basis.z
	var vel := forward * THROW_SPEED + Vector3.UP * THROW_LIFT + player_velocity * 0.45
	it["state"] = "flying"
	carried_index = -1
	_flying.append({"index": idx, "vel": vel, "spin": Vector3(1.6, _rng.randf_range(-1.4, 1.4), 0.7), "age": 0.0})
	trash_dropped.emit()
	return true


func drop_carried() -> bool:
	if not is_carrying():
		return false
	var idx := carried_index
	var it: Dictionary = items[idx]
	var node: Node3D = it["node"]
	var camera := get_viewport().get_camera_3d()
	node.reparent(self, true)
	node.scale = Vector3.ONE
	var forward := -camera.global_basis.z
	var flat := Vector3(forward.x, 0.0, forward.z)
	if flat.length() < 0.01:
		flat = Vector3(0.0, 0.0, -1.0)
	flat = flat.normalized()
	var local := to_local(camera.global_position + flat * 0.85)
	carried_index = -1
	# Outdoor ground, walls and the workbench can hide a dropped prop.
	var blocked := absf(local.x) > half_w - 0.4 or absf(local.z) > half_d - 0.4
	if blocked or (not shed_mode and local.x > 1.0 and local.z > 0.65):
		_restore_trash(idx, false)
	else:
		local.y = floor_y
		node.position = local
		node.rotation = Vector3(0.0, float(it["rot_y"]), 0.0)
		it["local_pos"] = local
		it["state"] = "rest"
	trash_dropped.emit()
	return true


func _drop_carried_instant() -> void:
	if not is_carrying():
		return
	var it: Dictionary = items[carried_index]
	var node: Node3D = it["node"]
	node.reparent(self, false)
	node.position = it["local_pos"]
	node.rotation = Vector3(0.0, float(it["rot_y"]), 0.0)
	node.scale = Vector3.ONE
	it["state"] = "rest"
	carried_index = -1


func _restore_trash(idx: int, retry: bool) -> void:
	var it: Dictionary = items[idx]
	var node: Node3D = it.node
	it.state = "rest"
	it.local_pos = it.spawn_pos
	node.position = it.spawn_pos
	node.rotation = Vector3(0.0, float(it.rot_y), 0.0)
	# A second pickup during flight must not be displaced by a missed throw.
	var in_hand := retry and not is_carrying() and grab_trash(idx)
	trash_returned.emit(in_hand)


func update_props(dt: float) -> void:
	if _flying.is_empty():
		return
	var keep: Array[Dictionary] = []
	for f: Dictionary in _flying:
		var idx := int(f["index"])
		var it: Dictionary = items[idx]
		var node: Node3D = it["node"]
		var vel: Vector3 = f["vel"]
		var global_pos := node.global_position
		vel.y -= GRAVITY * dt
		global_pos += vel * dt
		var local := to_local(global_pos)
		# Cabin wall planes: stop against them and settle. The south doorway lets a lobbed bag pass out.
		var hit_wall := false
		if local.y > floor_y - 0.2 and local.z <= half_d + 0.32:
			if local.y > floor_y + 2.62:
				local.y = floor_y + 2.62
				hit_wall = true
			if absf(local.x) > half_w - 0.32:
				local.x = signf(local.x) * (half_w - 0.32)
				hit_wall = true
			if local.z < -(half_d - 0.32):
				local.z = -(half_d - 0.32)
				hit_wall = true
			elif local.z > half_d - 0.32 and absf(local.x) > 0.78 and not shed_mode:
				local.z = half_d - 0.32
				hit_wall = true
		var bin_local := bin_pos + Vector3(0.0, 0.42, 0.0)
		var bin_dist := Vector2(local.x - bin_local.x, local.z - bin_local.z).length()
		if bin_dist < BIN_CATCH_RADIUS and local.y < bin_local.y + 1.15 and local.y > bin_local.y - 0.55:
			_finish_binned(idx)
			continue
		if local.y <= floor_y or hit_wall or float(f["age"]) > 4.0:
			_restore_trash(idx, true)
			continue
		node.global_position = to_global(local)
		var spin: Vector3 = f["spin"]
		node.rotate_x(spin.x * dt)
		node.rotate_y(spin.y * dt)
		node.rotate_z(spin.z * dt)
		f["vel"] = vel
		f["age"] = float(f["age"]) + dt
		keep.append(f)
	_flying = keep


func _finish_binned(idx: int) -> void:
	var it: Dictionary = items[idx]
	var node: Node3D = it["node"]
	node.visible = false
	it["state"] = "gone"
	it["local_pos"] = bin_pos + Vector3(0.0, 0.12, 0.0)
	var material := str(it["material"])
	trash_binned.emit(material, to_global(bin_pos + Vector3(0.0, 0.5, 0.0)))
	trash_binned_indexed.emit(idx, material)


func get_remaining_count() -> int:
	var n := 0
	for it: Dictionary in items:
		if str(it["state"]) != "gone":
			n += 1
	return n


func get_bin_world_pos() -> Vector3:
	return to_global(bin_pos)


func restore_carried() -> void:
	_drop_carried_instant()


func get_binned_indices() -> Array[int]:
	var out: Array[int] = []
	for i in range(items.size()):
		if str(items[i]["state"]) == "gone":
			out.append(i)
	return out


func apply_saved_binned(indices: Array) -> void:
	reset_all()
	for v: Variant in indices:
		var idx := int(v)
		if idx < 0 or idx >= items.size():
			continue
		var it: Dictionary = items[idx]
		var node: Node3D = it["node"]
		node.visible = false
		it["state"] = "gone"
		it["local_pos"] = bin_pos + Vector3(0.0, 0.12, 0.0)
