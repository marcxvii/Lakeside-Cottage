extends Node3D

const INTERVAL := 0.35
var spots: Array[Dictionary] = []
var cooldown := 0.0
var wood: Material
var steel: Material

func _ready() -> void:
	wood = ProceduralTextures.make_material("wood_planks", Color("#dfac72"), 0.72, 0.0, Vector3.ONE, "wood_planks_normal", 0.7, true)
	steel = StandardMaterial3D.new()
	steel.albedo_color = Color("#909697")
	steel.metallic = 0.68
	steel.roughness = 0.37
	_build("patch_hole", "补墙洞", Vector3(-3.11, 1.77, -1.0), PI / 2)
	_build("fix_roof", "封檐口漏点", Vector3(-3.11, 2.58, 1.72), PI / 2)
	_build("board_window", "加固窗台", Vector3(-1.6, 0.60, -2.51), 0)
	_build("install_fuse", "装保险丝", Vector3(1.65, 1.78, 2.51), PI)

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
	spots.append({"id": id, "label": label, "mount": mount, "step": 0, "fixed": fixed, "loose": loose})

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
	cooldown = INTERVAL
	spot.loose[spot.step].hide()
	var part: Node3D = spot.fixed[spot.step]
	part.show()
	part.position.z = 0.09
	create_tween().tween_property(part, "position:z", 0.0, 0.11)
	spot.step += 1
	var chips := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.007, 0.032)
	mesh.material = spot.loose[0].get_child(0).material_override if spot.id == "install_fuse" else wood
	chips.mesh = mesh
	chips.amount = 14
	chips.one_shot = true
	chips.explosiveness = 0.95
	chips.lifetime = 0.38
	chips.direction = Vector3(0, 0.6, 1)
	chips.spread = 72
	chips.initial_velocity_min = 0.8
	chips.initial_velocity_max = 2.4
	part.add_child(chips)
	chips.position.z = 0.1
	chips.finished.connect(chips.queue_free)
	chips.restart()
	return true
