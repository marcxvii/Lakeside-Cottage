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
	var idx := items.size()
	node.name = "Trash_%s_%d" % [kind, idx]
	node.position = local_pos
	node.rotation.y = rot_y
	match idx % 4:
		0:
			_build_cardboard_box(node)
		1:
			_build_newspaper_stack(node)
		2:
			_build_bottle_crate(node)
		_:
			_build_paint_bucket(node)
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


func _make_trash_mat(col: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_trash_box(root: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	root.add_child(mi)


func _build_cardboard_box(root: Node3D) -> void:
	var kraft := _make_trash_mat(Color(0.64, 0.50, 0.34), 0.92)
	var kraft_in := _make_trash_mat(Color(0.42, 0.32, 0.21), 0.95)
	var tape := _make_trash_mat(Color(0.76, 0.67, 0.50), 0.68)
	var label := _make_trash_mat(Color(0.88, 0.85, 0.78), 0.88)

	# Main corrugated moving carton, slightly crushed/askew
	_add_trash_box(root, Vector3(0.46, 0.30, 0.36), Vector3(0.0, 0.15, 0.0), kraft, Vector3(0.0, 0.0, 0.03))
	_add_trash_box(root, Vector3(0.42, 0.02, 0.32), Vector3(0.0, 0.295, 0.0), kraft_in)
	# Two open cardboard flaps
	_add_trash_box(root, Vector3(0.46, 0.016, 0.17), Vector3(0.0, 0.34, -0.19), kraft, Vector3(-0.55, 0.0, 0.02))
	_add_trash_box(root, Vector3(0.46, 0.016, 0.17), Vector3(0.0, 0.32, 0.21), kraft, Vector3(0.32, 0.0, -0.02))
	# Packing tape strip & faded shipping label
	_add_trash_box(root, Vector3(0.468, 0.04, 0.06), Vector3(0.0, 0.16, 0.152), tape)
	_add_trash_box(root, Vector3(0.14, 0.09, 0.008), Vector3(-0.11, 0.19, 0.182), label, Vector3(0.0, 0.0, -0.06))


func _build_newspaper_stack(root: Node3D) -> void:
	var paper_a := _make_trash_mat(Color(0.82, 0.78, 0.69), 0.94)
	var paper_b := _make_trash_mat(Color(0.76, 0.72, 0.63), 0.95)
	var magazine := _make_trash_mat(Color(0.55, 0.42, 0.34), 0.72)
	var twine := _make_trash_mat(Color(0.58, 0.48, 0.33), 0.92)

	# Layered bundles of old newspapers & magazines
	_add_trash_box(root, Vector3(0.38, 0.085, 0.30), Vector3(0.0, 0.043, 0.0), paper_a)
	_add_trash_box(root, Vector3(0.37, 0.075, 0.29), Vector3(0.01, 0.123, -0.008), paper_b, Vector3(0.0, 0.14, 0.0))
	_add_trash_box(root, Vector3(0.35, 0.065, 0.27), Vector3(-0.01, 0.193, 0.01), paper_a, Vector3(0.0, -0.11, 0.0))
	_add_trash_box(root, Vector3(0.24, 0.022, 0.30), Vector3(0.03, 0.236, 0.0), magazine, Vector3(0.0, 0.26, 0.0))
	# Cross twine tying the bundle
	_add_trash_box(root, Vector3(0.40, 0.24, 0.016), Vector3(0.0, 0.12, 0.0), twine)
	_add_trash_box(root, Vector3(0.016, 0.24, 0.32), Vector3(0.0, 0.12, 0.0), twine)


func _build_bottle_crate(root: Node3D) -> void:
	var crate_mat := _make_trash_mat(Color(0.34, 0.38, 0.40), 0.78)
	var green_glass := _make_trash_mat(Color(0.22, 0.44, 0.28), 0.18, 0.05)
	var amber_glass := _make_trash_mat(Color(0.54, 0.34, 0.16), 0.20, 0.05)
	var tin_mat := _make_trash_mat(Color(0.68, 0.66, 0.62), 0.42, 0.65)

	# Low plastic household bin holding empty bottles & cans
	_add_trash_box(root, Vector3(0.42, 0.03, 0.32), Vector3(0.0, 0.015, 0.0), crate_mat)
	_add_trash_box(root, Vector3(0.42, 0.16, 0.025), Vector3(0.0, 0.095, -0.148), crate_mat)
	_add_trash_box(root, Vector3(0.42, 0.16, 0.025), Vector3(0.0, 0.095, 0.148), crate_mat)
	_add_trash_box(root, Vector3(0.025, 0.16, 0.28), Vector3(-0.198, 0.095, 0.0), crate_mat)
	_add_trash_box(root, Vector3(0.025, 0.16, 0.28), Vector3(0.198, 0.095, 0.0), crate_mat)

	var bottle_specs: Array = [
		[Vector3(-0.11, 0.15, -0.05), green_glass, 0.25, 0.0],
		[Vector3(0.01, 0.14, 0.05), amber_glass, 0.23, 0.08],
		[Vector3(0.12, 0.15, -0.03), green_glass, 0.25, -0.06],
		[Vector3(-0.07, 0.09, 0.06), tin_mat, 0.13, 0.04],
		[Vector3(0.09, 0.09, 0.07), tin_mat, 0.13, -0.05],
	]
	for bs_v: Variant in bottle_specs:
		var bs: Array = bs_v
		var body := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.036
		cm.bottom_radius = 0.040
		cm.height = float(bs[2])
		cm.radial_segments = 10
		body.mesh = cm
		body.material_override = bs[1]
		body.position = bs[0]
		body.rotation.z = float(bs[3])
		root.add_child(body)
		if float(bs[2]) > 0.18:
			var neck := MeshInstance3D.new()
			var nm := CylinderMesh.new()
			nm.top_radius = 0.014
			nm.bottom_radius = 0.028
			nm.height = 0.085
			nm.radial_segments = 10
			neck.mesh = nm
			neck.material_override = bs[1]
			neck.position = (bs[0] as Vector3) + Vector3(0.0, float(bs[2]) * 0.5 + 0.035, 0.0)
			neck.rotation.z = float(bs[3])
			root.add_child(neck)


func _build_paint_bucket(root: Node3D) -> void:
	var metal := _make_trash_mat(Color(0.58, 0.56, 0.53), 0.45, 0.55)
	var paint_stain := _make_trash_mat(Color(0.84, 0.81, 0.74), 0.75)
	var rag := _make_trash_mat(Color(0.46, 0.42, 0.36), 0.94)
	var wood_handle := _make_trash_mat(Color(0.56, 0.42, 0.28), 0.86)

	var bucket := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.145
	bm.bottom_radius = 0.128
	bm.height = 0.28
	bm.radial_segments = 16
	bucket.mesh = bm
	bucket.material_override = metal
	bucket.position = Vector3(0.0, 0.14, 0.0)
	root.add_child(bucket)

	# Dried paint rim & drip patch
	var rim := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.152
	rm.bottom_radius = 0.152
	rm.height = 0.025
	rm.radial_segments = 16
	rim.mesh = rm
	rim.material_override = paint_stain
	rim.position = Vector3(0.0, 0.275, 0.0)
	root.add_child(rim)

	# Folded work rag draped over the rim
	_add_trash_box(root, Vector3(0.16, 0.035, 0.22), Vector3(0.10, 0.28, 0.04), rag, Vector3(0.18, 0.25, -0.35))
	# Old wooden paint stirrer sticking out
	_add_trash_box(root, Vector3(0.026, 0.36, 0.012), Vector3(-0.04, 0.26, -0.02), wood_handle, Vector3(0.14, 0.0, 0.32))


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
