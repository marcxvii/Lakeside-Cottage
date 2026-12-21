extends Node3D

const INTERVAL := 0.35
const TIER2_INTERVAL_MULT := 0.55
const TIER2_STEPS_PER_STRIKE := 2
var spots: Array[Dictionary] = []
var cooldown := 0.0
var tool_tier: int = 1
var _aim_clock := 0.0
var wood: Material
var steel: Material


func set_tool_tier(tier: int) -> void:
	tool_tier = maxi(1, tier)


func effective_interval() -> float:
	return INTERVAL * TIER2_INTERVAL_MULT if tool_tier >= 2 else INTERVAL


func steps_per_strike() -> int:
	return TIER2_STEPS_PER_STRIKE if tool_tier >= 2 else 1

func _ready() -> void:
	_make_materials()


func _make_materials() -> void:
	if wood != null:
		return
	wood = ProceduralTextures.make_material("wood_planks", Color("#dfac72"), 0.72, 0.0, Vector3.ONE, "wood_planks_normal", 0.7, true)
	steel = StandardMaterial3D.new()
	steel.albedo_color = Color("#909697")
	steel.metallic = 0.68
	steel.roughness = 0.37


func _clear_spots() -> void:
	for child: Node in get_children():
		child.queue_free()
	spots.clear()
	cooldown = 0.0


func build_for_cabin() -> void:
	_make_materials()
	_clear_spots()
	_build("patch_hole", "补墙洞", Vector3(-3.11, 1.77, -1.0), PI / 2)
	_build("fix_roof", "封檐口漏点", Vector3(-3.11, 2.58, 1.72), PI / 2)
	_build("board_window", "加固窗台", Vector3(-1.6, 0.60, -2.51), 0)
	_build("install_fuse", "装保险丝", Vector3(1.65, 1.78, 2.51), PI)


func build_for_shed() -> void:
	_make_materials()
	_clear_spots()
	_build("patch_side_wall", "补西墙空槽", Vector3(-2.40, 1.82, -0.7), PI / 2)
	_build("fix_back_board", "换后墙翘板", Vector3(0.0, 2.10, -2.40), 0)
	_build("seal_roof_edge", "封东檐漏点", Vector3(2.40, 2.30, 0.8), -PI / 2)


func all_done() -> bool:
	if spots.is_empty():
		return false
	for spot: Dictionary in spots:
		if int(spot.step) < spot.fixed.size():
			return false
	return true


func get_steps() -> Dictionary:
	var out := {}
	for spot: Dictionary in spots:
		out[str(spot.id)] = int(spot.step)
	return out


func apply_saved_steps(saved: Dictionary) -> void:
	for spot: Dictionary in spots:
		var target := clampi(int(saved.get(str(spot.id), 0)), 0, spot.fixed.size())
		for i in range(spot.fixed.size()):
			var done_step := i < target
			(spot.loose[i] as Node3D).visible = not done_step
			(spot.fixed[i] as Node3D).visible = done_step
			(spot.fixed[i] as Node3D).position.z = 0.0
			(spot.fixed[i] as Node3D).scale = Vector3.ONE
		spot.step = target

func _piece(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.material_override = mat
	part.position = pos
	parent.add_child(part)
	return part

func _build(id: String, label: String, pos: Vector3, angle: float) -> void:
	var mount := Node3D.new()
	add_child(mount)
	mount.position = pos
	mount.rotation.y = angle
	var fuse := id == "install_fuse"
	var count := 2 if fuse or id == "board_window" else 3
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#30221e")
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color("#ffad4d")
	amber.emission_enabled = true
	amber.emission = Color("#c55915")
	var width := 0.32 if fuse else 0.72
	var pitch := 0.155 if fuse else 0.135
	_piece(mount, Vector3.ZERO, Vector3(width - 0.06, pitch * count, 0.045), dark)
	var loose: Array[Node3D] = []
	var fixed: Array[Node3D] = []
	for i in range(count):
		var y := (i - (count - 1) * 0.5) * pitch
		var step := Node3D.new()
		mount.add_child(step)
		step.position.y = y
		step.hide()
		fixed.append(step)
		var fault := Node3D.new()
		mount.add_child(fault)
		fault.position.y = y
		loose.append(fault)
		if fuse:
			_piece(step, Vector3(0, 0, 0.055), Vector3(0.21, 0.084, 0.06), steel)
			_piece(step, Vector3(0, 0, 0.061), Vector3(0.14, 0.09, 0.065), wood)
		else:
			for side in [-1, 1]:
				var shard := _piece(fault, Vector3(side * 0.246, 0, 0.052), Vector3(0.21, pitch - 0.02, 0.05), wood)
				shard.rotation.z = side * (0.26 if i % 2 else -0.18)
			_piece(step, Vector3(0, 0, 0.05), Vector3(width, pitch - 0.004, 0.05), wood)
		for side in [-1, 1]:
			var x: float = side * (width / 2 - 0.067)
			_piece(fault, Vector3(x, 0, 0.089), Vector3(0.025, 0.037, 0.035), amber)
			_piece(step, Vector3(x, 0, 0.078), Vector3(0.023, 0.023, 0.009), steel)
	spots.append({"id": id, "label": label, "mount": mount, "step": 0, "fixed": fixed, "loose": loose, "amber": amber})


func update_aim_highlight(aimed_spot: Dictionary, dt: float) -> void:
	_aim_clock += dt
	var pulse := 0.5 + 0.5 * sin(_aim_clock * 7.5)
	for spot: Dictionary in spots:
		var mat: StandardMaterial3D = spot.get("amber", null)
		if mat == null:
			continue
		var active: bool = (not aimed_spot.is_empty()) and is_same(spot, aimed_spot) and int(spot.step) < (spot.fixed as Array).size()
		if active:
			mat.emission = Color("#ff9836")
			mat.emission_energy_multiplier = lerpf(1.45, 2.35, pulse)
		else:
			mat.emission = Color("#c55915")
			mat.emission_energy_multiplier = move_toward(mat.emission_energy_multiplier, 1.0, dt * 6.0)

func aimed(origin: Vector3, direction: Vector3) -> Dictionary:
	for spot in spots:
		var mount: Node3D = spot.mount
		var local := mount.to_local(origin)
		var ray := mount.global_basis.inverse() * direction
		if ray.z >= -0.001 or local.z < 0 or local.z > -3.0 * ray.z:
			continue
		var hit := local - ray * (local.z / ray.z)
		if absf(hit.x) < 0.42 and absf(hit.y) < 0.28:
			return spot
	return {}

func strike(spot: Dictionary) -> bool:
	if cooldown > 0 or spot.is_empty() or spot.step >= spot.fixed.size():
		return false
	cooldown = effective_interval()
	var gain := mini(steps_per_strike(), spot.fixed.size() - int(spot.step))
	var last_part: Node3D = null
	for _k in range(gain):
		spot.loose[spot.step].hide()
		var part: Node3D = spot.fixed[spot.step]
		part.show()
		part.position.z = 0.11
		part.scale = Vector3(1.04, 1.04, 1.0)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(part, "position:z", 0.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(part, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		spot.step += 1
		last_part = part
	if last_part == null:
		return false
	var completed: bool = int(spot.step) >= (spot.fixed as Array).size()
	var chips := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.007, 0.032)
	mesh.material = spot.loose[0].get_child(0).material_override if spot.id == "install_fuse" else wood
	chips.mesh = mesh
	chips.amount = 20 if completed else 14
	chips.one_shot = true
	chips.explosiveness = 0.95
	chips.lifetime = 0.44 if completed else 0.38
	chips.direction = Vector3(0, 0.6, 1)
	chips.spread = 78 if completed else 72
	chips.initial_velocity_min = 1.0 if completed else 0.8
	chips.initial_velocity_max = 2.8 if completed else 2.4
	last_part.add_child(chips)
	chips.position.z = 0.1
	chips.finished.connect(chips.queue_free)
	chips.restart()
	if completed:
		var gleam := CPUParticles3D.new()
		var gmesh := SphereMesh.new()
		gmesh.radius = 0.014
		gmesh.height = 0.028
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(1.0, 0.94, 0.72)
		gmat.emission_enabled = true
		gmat.emission = Color(1.0, 0.88, 0.56)
		gmat.emission_energy_multiplier = 1.8
		gmesh.material = gmat
		gleam.mesh = gmesh
		gleam.amount = 10
		gleam.one_shot = true
		gleam.explosiveness = 0.92
		gleam.lifetime = 0.34
		gleam.gravity = Vector3(0.0, -0.4, 0.0)
		gleam.direction = Vector3(0.0, 0.5, 1.0)
		gleam.spread = 85.0
		gleam.initial_velocity_min = 0.5
		gleam.initial_velocity_max = 1.4
		last_part.add_child(gleam)
		gleam.position.z = 0.11
		gleam.finished.connect(gleam.queue_free)
		gleam.restart()
	return true
