class_name SlicePlayer
extends CharacterBody3D

const EYE_HEIGHT := 1.66
const WALK_SPEED := 3.6
const SPRINT_SPEED := 5.8
const GRAVITY := 14.0
const MOUSE_SENS := 0.0022

var head: Node3D
var camera: Camera3D
var _ray: RayCast3D

var _yaw: float = 0.0
var _pitch: float = 0.0
var _bob_phase: float = 0.0
var _step_dist: float = 0.0
var _mouse_captured: bool = false
var _capture_mode: bool = false
var _hovered_type: String = ""

var cabin_ref: SliceCabin
var world_ref: SliceWorld

signal interact_requested(interact_type: String)
signal hover_changed(interact_type: String)
signal footstep_fired(on_wood: bool, sprinting: bool)
signal preset_cycle_requested


func _ready() -> void:
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.25

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.76
	col.shape = cap
	col.position = Vector3(0.0, 0.88, 0.0)
	add_child(col)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	add_child(head)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 68.0
	camera.near = 0.08
	camera.far = 260.0
	head.add_child(camera)

	_ray = RayCast3D.new()
	_ray.name = "InteractRay"
	_ray.target_position = Vector3(0.0, 0.0, -3.6)
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	camera.add_child(_ray)

	if not _capture_mode:
		_set_mouse_captured(true)


func set_capture_mode(enabled: bool) -> void:
	_capture_mode = enabled
	if enabled:
		_set_mouse_captured(false)


func set_pose(world_pos: Vector3, look_target: Vector3) -> void:
	global_position = world_pos
	var eye_pos := world_pos + Vector3(0.0, EYE_HEIGHT, 0.0)
	var dir := (look_target - eye_pos).normalized()
	_yaw = atan2(-dir.x, -dir.z)
	_pitch = clampf(asin(clampf(dir.y, -0.99, 0.99)), deg_to_rad(-82.0), deg_to_rad(82.0))
	rotation.y = _yaw
	if head != null:
		head.rotation.x = _pitch
		head.position = Vector3(0.0, EYE_HEIGHT, 0.0)


func _set_mouse_captured(captured: bool) -> void:
	_mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if _capture_mode:
		return
	if event is InputEventMouseMotion and _mouse_captured:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * MOUSE_SENS
		_pitch = clampf(_pitch - mm.relative.y * MOUSE_SENS, deg_to_rad(-82.0), deg_to_rad(82.0))
		rotation.y = _yaw
		head.rotation.x = _pitch
	elif event is InputEventMouseButton and not _mouse_captured:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_set_mouse_captured(true)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_ESCAPE:
				_set_mouse_captured(not _mouse_captured)
			elif ke.keycode == KEY_E:
				if not _hovered_type.is_empty():
					interact_requested.emit(_hovered_type)
			elif ke.keycode == KEY_T:
				preset_cycle_requested.emit()


func _physics_process(dt: float) -> void:
	if not _capture_mode:
		_update_movement(dt)
	_update_hover()


func _update_movement(dt: float) -> void:
	var ix := 0.0
	var iz := 0.0
	if Input.is_key_pressed(KEY_D):
		ix += 1.0
	if Input.is_key_pressed(KEY_A):
		ix -= 1.0
	if Input.is_key_pressed(KEY_W):
		iz -= 1.0
	if Input.is_key_pressed(KEY_S):
		iz += 1.0

	var input_dir := Vector3(ix, 0.0, iz)
	if input_dir.length_squared() > 0.001:
		input_dir = input_dir.normalized()

	var sprinting := Input.is_key_pressed(KEY_SHIFT)
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	var wish := (global_transform.basis * input_dir) * speed

	var next_x := global_position.x + wish.x * dt
	var next_z := global_position.z + wish.z * dt
	# Keep player from wading into deep lake water outside the pier
	var on_pier := world_ref != null and world_ref.is_on_pier(Vector3(next_x, global_position.y, next_z))
	if not on_pier and SliceWorld.get_terrain_height(next_x, next_z) < SliceWorld.WATER_Y + 0.04:
		wish = Vector3.ZERO

	velocity.x = lerpf(velocity.x, wish.x, clampf(dt * 12.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, wish.z, clampf(dt * 12.0, 0.0, 1.0))
	if not is_on_floor():
		velocity.y -= GRAVITY * dt
	else:
		velocity.y = 0.0

	move_and_slide()

	# Gentle natural head bob + floor-material-aware footsteps
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.35:
		var bob_freq := 9.2 if sprinting else 6.6
		var bob_amp := 0.042 if sprinting else 0.026
		_bob_phase += dt * bob_freq
		head.position.y = EYE_HEIGHT + sin(_bob_phase) * bob_amp
		head.position.x = cos(_bob_phase * 0.5) * bob_amp * 0.45

		_step_dist += horiz_speed * dt
		var step_interval := 1.48 if sprinting else 1.75
		if _step_dist >= step_interval:
			_step_dist = 0.0
			var on_wood := (cabin_ref != null and cabin_ref.is_on_wood(global_position)) or on_pier
			footstep_fired.emit(on_wood, sprinting)
	else:
		head.position.y = lerpf(head.position.y, EYE_HEIGHT, clampf(dt * 8.0, 0.0, 1.0))
		head.position.x = lerpf(head.position.x, 0.0, clampf(dt * 8.0, 0.0, 1.0))


func _update_hover() -> void:
	var new_type := ""
	if _ray.is_colliding():
		var col := _ray.get_collider()
		if col is Node:
			var n := col as Node
			if n.is_in_group("interactable") and n.has_meta("interact_type"):
				new_type = str(n.get_meta("interact_type"))
	if new_type != _hovered_type:
		_hovered_type = new_type
		hover_changed.emit(_hovered_type)
