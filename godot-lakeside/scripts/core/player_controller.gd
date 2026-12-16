class_name PlayerController
extends CharacterBody3D

signal pointer_lock_changed(locked: bool)
signal rest_state_changed(resting: bool, label: String)

const EYE_HEIGHT := 1.66
const WALK_SPEED := 4.6
const SPRINT_SPEED := 6.8
const JUMP_VELOCITY := 5.6
const GRAVITY := 22.0
const MOUSE_SENSITIVITY := 0.0021
const WORLD_LIMIT := 52.0

var movement_enabled: bool = true
var is_pointer_locked: bool = false
var is_resting: bool = false
var rest_label: String = ""
var water_blocker_callable: Callable

var head: Node3D
var camera: Camera3D
var interact_ray: RayCast3D

var _collider: CollisionShape3D
var _pitch: float = -0.05
var _bob_phase: float = 0.0
var _bob_amount: float = 0.0

var _rest_pose_type: String = "sit"
var _rest_target_pos: Vector3 = Vector3.ZERO
var _rest_return_pos: Vector3 = Vector3.ZERO
var _rest_base_yaw: float = 0.0
var _rest_yaw_offset: float = 0.0
var _rest_eye_height: float = 0.94
var _rest_phase: float = 0.0


func _ready() -> void:
	name = "Player"
	floor_max_angle = deg_to_rad(56.0)
	floor_snap_length = 0.30

	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.76

	_collider = CollisionShape3D.new()
	_collider.shape = shape
	_collider.position = Vector3(0.0, 0.88, 0.0)
	add_child(_collider)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	add_child(head)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 70.0
	camera.near = 0.08
	camera.far = 260.0
	camera.current = true
	head.add_child(camera)

	interact_ray = RayCast3D.new()
	interact_ray.name = "InteractRay"
	interact_ray.target_position = Vector3(0.0, 0.0, -4.5)
	interact_ray.enabled = true
	camera.add_child(interact_ray)

	head.rotation.x = _pitch


func set_pointer_locked(locked: bool) -> void:
	is_pointer_locked = locked
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if locked else Input.MOUSE_MODE_VISIBLE
	pointer_lock_changed.emit(locked)


func reset_pose(pos: Vector3, yaw_rad: float = 0.0, pitch_rad: float = -0.05) -> void:
	if is_resting:
		exit_rest(false)
	global_position = pos
	velocity = Vector3.ZERO
	rotation.y = yaw_rad
	_pitch = pitch_rad
	if head:
		head.rotation.x = _pitch
		head.position = Vector3(0.0, EYE_HEIGHT, 0.0)


func enter_rest(seat_pos: Vector3, look_yaw: float, pose_type: String = "sit", label: String = "休憩观景") -> void:
	if is_resting:
		return
	is_resting = true
	rest_label = label
	_rest_pose_type = pose_type
	_rest_return_pos = global_position
	_rest_target_pos = seat_pos
	_rest_base_yaw = look_yaw
	_rest_yaw_offset = 0.0
	_rest_phase = 0.0
	_rest_eye_height = 0.52 if pose_type == "lie" else 0.96
	_pitch = 0.08 if pose_type == "lie" else -0.04
	velocity = Vector3.ZERO
	if _collider:
		_collider.disabled = true
	rest_state_changed.emit(true, label)


func exit_rest(restore_pos: bool = true) -> void:
	if not is_resting:
		return
	is_resting = false
	rest_label = ""
	if restore_pos:
		global_position = _rest_return_pos
	velocity = Vector3.ZERO
	if _collider:
		_collider.disabled = false
	rest_state_changed.emit(false, "")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and is_pointer_locked and movement_enabled:
		var mm := event as InputEventMouseMotion
		if is_resting:
			_rest_yaw_offset = clampf(_rest_yaw_offset - mm.relative.x * MOUSE_SENSITIVITY, -1.65, 1.65)
			_pitch = clampf(_pitch - mm.relative.y * MOUSE_SENSITIVITY, -0.78, 0.88)
		else:
			rotate_y(-mm.relative.x * MOUSE_SENSITIVITY)
			_pitch = clampf(_pitch - mm.relative.y * MOUSE_SENSITIVITY, -PI * 0.47, PI * 0.47)
			head.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	var dt := minf(delta, 0.05)

	if is_resting:
		if is_pointer_locked and movement_enabled:
			var f_in := Input.get_axis("move_backward", "move_forward")
			var r_in := Input.get_axis("move_left", "move_right")
			if absf(f_in) > 0.1 or absf(r_in) > 0.1:
				exit_rest(true)
				return
		_rest_phase += dt
		global_position = global_position.lerp(_rest_target_pos, minf(1.0, dt * 6.0))
		var target_yaw := _rest_base_yaw + _rest_yaw_offset
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, dt * 8.0))
		var breath := sin(_rest_phase * 1.15) * 0.016
		var rock_pitch := sin(_rest_phase * 1.55) * 0.032 if _rest_pose_type == "rock" else 0.0
		var rock_z := sin(_rest_phase * 1.55) * 0.045 if _rest_pose_type == "rock" else 0.0
		head.position = head.position.lerp(Vector3(0.0, _rest_eye_height + breath, rock_z), minf(1.0, dt * 6.0))
		head.rotation.x = lerpf(head.rotation.x, _pitch + rock_pitch, minf(1.0, dt * 10.0))
		return

	if not is_on_floor():
		velocity.y -= GRAVITY * dt
	else:
		if is_pointer_locked and movement_enabled and Input.is_key_pressed(KEY_SPACE):
			velocity.y = JUMP_VELOCITY
		else:
			velocity.y = 0.0

	var move_dir := Vector3.ZERO
	if is_pointer_locked and movement_enabled:
		var forward := Input.get_axis("move_backward", "move_forward")
		var right := Input.get_axis("move_left", "move_right")
		if forward != 0.0 or right != 0.0:
			var local_dir := Vector3(right, 0.0, -forward).normalized()
			move_dir = (global_basis * local_dir).normalized()

	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	var is_moving := move_dir.length_squared() > 0.001

	if is_moving:
		var candidate_x := clampf(global_position.x + move_dir.x * speed * dt, -WORLD_LIMIT, WORLD_LIMIT)
		var candidate_z := clampf(global_position.z + move_dir.z * speed * dt, -WORLD_LIMIT, WORLD_LIMIT)

		var vx := move_dir.x * speed
		var vz := move_dir.z * speed
		if water_blocker_callable.is_valid():
			if water_blocker_callable.call(candidate_x, global_position.z):
				vx = 0.0
			if water_blocker_callable.call(global_position.x, candidate_z):
				vz = 0.0

		velocity.x = vx
		velocity.z = vz

		_bob_phase += dt * (11.5 if speed > 5.5 else 8.5)
		_bob_amount = lerpf(_bob_amount, 1.0, minf(1.0, dt * 10.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 12.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, speed * 12.0 * dt)
		_bob_amount = lerpf(_bob_amount, 0.0, minf(1.0, dt * 8.0))

	move_and_slide()

	# Keep player within world bounds
	global_position.x = clampf(global_position.x, -WORLD_LIMIT, WORLD_LIMIT)
	global_position.z = clampf(global_position.z, -WORLD_LIMIT, WORLD_LIMIT)

	# Head bobbing
	var bob_y := sin(_bob_phase) * 0.042 * _bob_amount
	var bob_x := cos(_bob_phase * 0.5) * 0.018 * _bob_amount
	head.position = Vector3(bob_x, EYE_HEIGHT + bob_y, 0.0)
