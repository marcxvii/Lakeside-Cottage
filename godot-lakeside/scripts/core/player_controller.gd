class_name PlayerController
extends CharacterBody3D

signal pointer_lock_changed(locked: bool)
signal rest_state_changed(resting: bool, label: String)
signal jumped()
signal landed(impact_speed: float)

const EYE_HEIGHT := 1.66
const WALK_SPEED := 4.8
const SPRINT_SPEED := 7.0
const JUMP_VELOCITY := 6.85
const GRAVITY := 20.5
const COYOTE_TIME := 0.13
const JUMP_BUFFER_TIME := 0.15
const AIR_CONTROL := 2.8
const MOUSE_SENSITIVITY := 0.0021
const TOUCH_YAW_RAD_PER_SPAN := 1.95
const TOUCH_PITCH_RAD_PER_SPAN := 1.20
const JOY_LOOK_RAD_PER_SEC := 2.7
const JOY_LOOK_DEADZONE := 0.18
const WORLD_LIMIT := 52.0

var movement_enabled: bool = true
var is_pointer_locked: bool = false
var is_resting: bool = false
var rest_label: String = ""
var heavy_load := false
var water_blocker_callable: Callable
var touch_mode: bool = false
var touch_move_input: Vector2 = Vector2.ZERO
var touch_sprint: bool = false
var motion_comfort: String = "full"
var look_sensitivity_scale: float = 1.0
var invert_y: bool = false
var jump_blocked: bool = false

var head: Node3D
var camera: Camera3D
var interact_ray: RayCast3D

var _collider: CollisionShape3D
var _pitch: float = -0.05
var _bob_phase: float = 0.0
var _bob_amount: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _jump_lockout: float = 0.0
var _was_on_floor: bool = true
var _last_air_vy: float = 0.0
var _land_dip: float = 0.0
var _land_dip_vel: float = 0.0

var _rest_pose_type: String = "sit"
var _rest_target_pos: Vector3 = Vector3.ZERO
var _rest_return_pos: Vector3 = Vector3.ZERO
var _rest_base_yaw: float = 0.0
var _rest_yaw_offset: float = 0.0
var _rest_eye_height: float = 0.94
var _rest_phase: float = 0.0

var equipped_tool: String = "none"
var show_tools: bool = true
var _tool_pivot: Node3D
var _tool_models: Dictionary = {}
var _grip: Node3D
var _flashlight_beam: SpotLight3D
# Phase boundaries in seconds. Offsets are camera-space metres, angles in radians.
const STROKES := {
	"axe": {lift = 0.17, contact = 0.31, stop = 0.060, duration = 0.61,
		pull = Vector3(0.047, 0.012, 0.01), turn = Vector3(0.17, -0.17, -0.24),
		reach = Vector3(-0.066, -0.023, -0.01), arc = Vector3(-0.46, 0.16, 0.34)},
	"pickaxe": {lift = 0.22, contact = 0.37, stop = 0.075, duration = 0.69,
		pull = Vector3(0.012, 0.04, 0.0), turn = Vector3(0.06, -0.08, -0.10),
		reach = Vector3(-0.106, -0.035, -0.085), arc = Vector3(-1.02, 0.08, 0.18)},
	"crowbar": {lift = 0.12, contact = 0.23, stop = 0.038, duration = 0.46,
		pull = Vector3(0.06, -0.034, 0.04), turn = Vector3(0.08, -0.32, -0.29),
		reach = Vector3(-0.05, 0.035, -0.09), arc = Vector3(-0.52, 0.14, 0.43)},
	"hammer": {lift = 0.09, contact = 0.17, stop = 0.045, duration = 0.36,
		pull = Vector3(0.025, 0.035, 0.025), turn = Vector3(0.38, -0.06, -0.06),
		reach = Vector3(-0.12, 0.044, -0.064), arc = Vector3(-0.36, 0.1, 0.17)}
}
var _stroke_time := -1.0
var _contact_action: Callable
var _struck := false
var roller_lift := 0.0
var roller_rolling := false
var hammer_speed_mult := 1.0
var impact := 0.0
var _roller_head: MeshInstance3D = null
var _roller_mat: StandardMaterial3D = null
var _mop_scrubbing: bool = false
var _mop_scrub: float = 0.0
var _mop_phase: float = 0.0
var _tool_equip_t: float = 0.0
var _tool_sway: Vector2 = Vector2.ZERO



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
	var cam_attrs := CameraAttributesPractical.new()
	cam_attrs.auto_exposure_enabled = true
	cam_attrs.auto_exposure_scale = 0.42
	cam_attrs.auto_exposure_min_sensitivity = 60.0
	cam_attrs.auto_exposure_max_sensitivity = 420.0
	cam_attrs.dof_blur_far_enabled = false
	cam_attrs.dof_blur_near_enabled = false
	cam_attrs.dof_blur_amount = 0.06
	camera.attributes = cam_attrs
	head.add_child(camera)

	interact_ray = RayCast3D.new()
	interact_ray.name = "InteractRay"
	interact_ray.target_position = Vector3(0.0, 0.0, -4.5)
	interact_ray.enabled = true
	camera.add_child(interact_ray)

	_build_held_tools()
	head.rotation.x = _pitch


func set_pointer_locked(locked: bool) -> void:
	is_pointer_locked = locked
	# Scripted SceneTree runners simulate gameplay. Never change the OS cursor
	# from a test, even on a separate Windows desktop or via a direct --script.
	if Engine.get_main_loop().get_script() != null or DisplayServer.get_name() == "headless":
		pointer_lock_changed.emit(locked)
		return
	if touch_mode or (OS.has_feature("web") and DisplayServer.is_touchscreen_available()):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if locked else Input.MOUSE_MODE_VISIBLE
	pointer_lock_changed.emit(locked)


func apply_comfort(motion_level: String, sensitivity_scale: float, invert_y_axis: bool, tools_visible: bool = true) -> void:
	motion_comfort = "reduced" if motion_level == "reduced" else "full"
	look_sensitivity_scale = clampf(sensitivity_scale, 0.4, 2.5)
	invert_y = invert_y_axis
	show_tools = tools_visible
	if motion_comfort == "reduced":
		_land_dip = 0.0
		_land_dip_vel = 0.0
		_tool_sway = Vector2.ZERO
	_refresh_tool_visibility()


func _motion_scale() -> float:
	return 0.0 if motion_comfort == "reduced" else 1.0


func apply_touch_look(norm_delta: Vector2) -> void:
	if not is_pointer_locked or not movement_enabled:
		return
	var dx := clampf(norm_delta.x, -0.14, 0.14)
	var dy := clampf(norm_delta.y, -0.14, 0.14)
	if invert_y:
		dy = -dy
	if is_resting:
		_rest_yaw_offset = clampf(_rest_yaw_offset - dx * TOUCH_YAW_RAD_PER_SPAN, -1.65, 1.65)
		_pitch = clampf(_pitch - dy * TOUCH_PITCH_RAD_PER_SPAN, -0.78, 0.88)
	else:
		rotate_y(-dx * TOUCH_YAW_RAD_PER_SPAN)
		_pitch = clampf(_pitch - dy * TOUCH_PITCH_RAD_PER_SPAN, -PI * 0.47, PI * 0.47)
		head.rotation.x = _pitch


func block_jump_briefly(sec: float = 0.25) -> void:
	_jump_lockout = maxf(_jump_lockout, sec)
	_jump_buffer_timer = 0.0


func request_jump() -> void:
	if jump_blocked:
		return
	if is_resting:
		exit_rest(true)
		return
	if is_pointer_locked and movement_enabled and _jump_lockout <= 0.0:
		_jump_buffer_timer = JUMP_BUFFER_TIME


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


func enter_rest(seat_pos: Vector3, look_yaw: float, pose_type: String = "sit", label: String = "休憩观景", seated_pitch := -0.04) -> void:
	if is_resting:
		return
	_cancel_stroke()
	is_resting = true
	rest_label = label
	_rest_pose_type = pose_type
	_rest_return_pos = global_position
	_rest_target_pos = seat_pos
	_rest_base_yaw = look_yaw
	_rest_yaw_offset = 0.0
	_rest_phase = 0.0
	_rest_eye_height = 0.52 if pose_type == "lie" else 0.96
	_pitch = 0.08 if pose_type == "lie" else seated_pitch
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
	_jump_lockout = 0.24
	_jump_buffer_timer = 0.0
	rest_state_changed.emit(false, "")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump") and not jump_blocked and is_pointer_locked and movement_enabled and not is_resting and _jump_lockout <= 0.0:
		_jump_buffer_timer = JUMP_BUFFER_TIME
	if event is InputEventMouseMotion and is_pointer_locked and movement_enabled:
		if touch_mode or event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var mm := event as InputEventMouseMotion
		var sens := MOUSE_SENSITIVITY * look_sensitivity_scale
		var look_y := -mm.relative.y if invert_y else mm.relative.y
		if is_resting:
			_rest_yaw_offset = clampf(_rest_yaw_offset - mm.relative.x * sens, -1.65, 1.65)
			_pitch = clampf(_pitch - look_y * sens, -0.78, 0.88)
		else:
			rotate_y(-mm.relative.x * sens)
			_pitch = clampf(_pitch - look_y * sens, -PI * 0.47, PI * 0.47)
			head.rotation.x = _pitch
			if motion_comfort != "reduced":
				_tool_sway.x = clampf(_tool_sway.x - mm.relative.x * 0.00055 * look_sensitivity_scale, -0.045, 0.045)
				_tool_sway.y = clampf(_tool_sway.y + mm.relative.y * 0.00045 * look_sensitivity_scale, -0.035, 0.035)


func _apply_gamepad_look(dt: float) -> void:
	if touch_mode or not is_pointer_locked or not movement_enabled:
		return
	var raw := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	var strength := raw.length()
	if strength <= JOY_LOOK_DEADZONE:
		return
	var look := raw / strength * ((strength - JOY_LOOK_DEADZONE) / (1.0 - JOY_LOOK_DEADZONE))
	var sens := JOY_LOOK_RAD_PER_SEC * look_sensitivity_scale * dt
	var look_y := -look.y if invert_y else look.y
	if is_resting:
		_rest_yaw_offset = clampf(_rest_yaw_offset - look.x * sens, -1.65, 1.65)
		_pitch = clampf(_pitch - look_y * sens, -0.78, 0.88)
	else:
		rotate_y(-look.x * sens)
		_pitch = clampf(_pitch - look_y * sens, -PI * 0.47, PI * 0.47)
		head.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_apply_gamepad_look(dt)

	if is_resting:
		if is_pointer_locked and movement_enabled:
			var f_in := Input.get_axis("move_backward", "move_forward") + touch_move_input.y
			var r_in := Input.get_axis("move_left", "move_right") + touch_move_input.x
			if absf(f_in) > 0.15 or absf(r_in) > 0.15:
				exit_rest(true)
				return
		_rest_phase += dt
		global_position = global_position.lerp(_rest_target_pos, minf(1.0, dt * 6.0))
		var target_yaw := _rest_base_yaw + _rest_yaw_offset
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, dt * 8.0))
		var rest_motion := _motion_scale()
		var breath := sin(_rest_phase * 1.15) * 0.016 * rest_motion
		var rock_pitch := (sin(_rest_phase * 1.55) * 0.032 if _rest_pose_type == "rock" else 0.0) * rest_motion
		var rock_z := (sin(_rest_phase * 1.55) * 0.045 if _rest_pose_type == "rock" else 0.0) * rest_motion
		head.position = head.position.lerp(Vector3(0.0, _rest_eye_height + breath, rock_z), minf(1.0, dt * 6.0))
		head.rotation.x = lerpf(head.rotation.x, _pitch + rock_pitch, minf(1.0, dt * 10.0))
		_refresh_tool_visibility()
		return

	if _jump_lockout > 0.0:
		_jump_lockout = maxf(0.0, _jump_lockout - dt)
	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - dt)

	var on_floor_now := is_on_floor()
	if on_floor_now:
		_coyote_timer = COYOTE_TIME
		if not _was_on_floor and _last_air_vy < -2.2:
			var impact := clampf(absf(_last_air_vy) / 11.0, 0.25, 1.0)
			_land_dip_vel = -impact * 1.65 * _motion_scale()
			landed.emit(impact)
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - dt)
		velocity.y -= GRAVITY * dt
		_last_air_vy = velocity.y

	# WoW-style snappy jump: supports jump buffer, coyote time, and holding Space to bunny-hop!
	if jump_blocked:
		_jump_buffer_timer = 0.0
	var want_jump := (not jump_blocked) and (_jump_buffer_timer > 0.0 or (on_floor_now and is_pointer_locked and movement_enabled and _jump_lockout <= 0.0 and Input.is_action_pressed("jump")))
	if want_jump and _coyote_timer > 0.0 and is_pointer_locked and movement_enabled and _jump_lockout <= 0.0:
		velocity.y = JUMP_VELOCITY
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		_land_dip_vel = 0.72 * _motion_scale()
		on_floor_now = false
		jumped.emit()

	var move_dir := Vector3.ZERO
	if is_pointer_locked and movement_enabled:
		var forward := clampf(Input.get_axis("move_backward", "move_forward") + touch_move_input.y, -1.0, 1.0)
		var right := clampf(Input.get_axis("move_left", "move_right") + touch_move_input.x, -1.0, 1.0)
		if absf(forward) > 0.05 or absf(right) > 0.05:
			var local_dir := Vector3(right, 0.0, -forward).normalized()
			move_dir = (global_basis * local_dir).normalized()

	var speed := SPRINT_SPEED if (Input.is_action_pressed("sprint") or touch_sprint) else WALK_SPEED
	if heavy_load:
		speed *= 0.65
	var is_moving := move_dir.length_squared() > 0.001

	if on_floor_now:
		if is_moving:
			velocity.x = move_dir.x * speed
			velocity.z = move_dir.z * speed
			_bob_phase += dt * (11.5 if speed > 5.5 else 8.5)
			_bob_amount = lerpf(_bob_amount, 1.0, minf(1.0, dt * 10.0))
		else:
			velocity.x = move_toward(velocity.x, 0.0, speed * 12.0 * dt)
			velocity.z = move_toward(velocity.z, 0.0, speed * 12.0 * dt)
			_bob_amount = lerpf(_bob_amount, 0.0, minf(1.0, dt * 8.0))
	else:
		# Preserve horizontal WoW-style momentum in mid-air with gentle steering
		if is_moving:
			velocity.x = lerpf(velocity.x, move_dir.x * speed, minf(1.0, dt * AIR_CONTROL))
			velocity.z = lerpf(velocity.z, move_dir.z * speed, minf(1.0, dt * AIR_CONTROL))
		_bob_amount = lerpf(_bob_amount, 0.0, minf(1.0, dt * 10.0))

	# Keep water boundary safe both on ground and mid-air
	if water_blocker_callable.is_valid():
		var candidate_x := clampf(global_position.x + velocity.x * dt, -WORLD_LIMIT, WORLD_LIMIT)
		var candidate_z := clampf(global_position.z + velocity.z * dt, -WORLD_LIMIT, WORLD_LIMIT)
		if water_blocker_callable.call(candidate_x, global_position.z):
			velocity.x = 0.0
		if water_blocker_callable.call(global_position.x, candidate_z):
			velocity.z = 0.0

	_was_on_floor = on_floor_now
	move_and_slide()

	# Keep player within world bounds
	global_position.x = clampf(global_position.x, -WORLD_LIMIT, WORLD_LIMIT)
	global_position.z = clampf(global_position.z, -WORLD_LIMIT, WORLD_LIMIT)

	# Springy landing / takeoff camera offset + head bobbing
	var motion := _motion_scale()
	if motion > 0.0:
		_land_dip_vel += (-_land_dip * 115.0 - _land_dip_vel * 16.0) * dt
		_land_dip = clampf(_land_dip + _land_dip_vel * dt, -0.14, 0.09)
	else:
		_land_dip = 0.0
		_land_dip_vel = 0.0
	var bob_y := sin(_bob_phase) * 0.042 * _bob_amount * motion
	var bob_x := cos(_bob_phase * 0.5) * 0.018 * _bob_amount * motion
	impact = move_toward(impact, 0, dt * 8)
	head.position = Vector3(bob_x, EYE_HEIGHT + bob_y + _land_dip + 0.022 * motion * impact * sin(impact * TAU), 0.0)
	_update_held_tool_anim(dt)


func set_equipped_tool(tool_id: String) -> void:
	var clean := tool_id if _tool_models.has(tool_id) else "none"
	if clean != equipped_tool:
		_cancel_stroke()
		_tool_equip_t = 1.0
	equipped_tool = clean
	if clean != "mop":
		_mop_scrubbing = false
	_refresh_tool_visibility()


func set_mop_scrubbing(active: bool) -> void:
	_mop_scrubbing = active and equipped_tool == "mop"


func set_roller_color(color: Color) -> void:
	if _roller_mat == null:
		return
	_roller_mat.albedo_color = color.lerp(Color(0.96, 0.96, 0.94), 0.14)


func is_tool_swinging() -> bool:
	return _stroke_time >= 0.0


func _refresh_tool_visibility() -> void:
	if _tool_pivot:
		_tool_pivot.visible = show_tools and not is_resting
	for tid: String in _tool_models:
		var m: Node3D = _tool_models[tid]
		m.visible = (tid == equipped_tool)
	if _flashlight_beam:
		# The beam remains active when the tool model is hidden.
		_flashlight_beam.visible = (equipped_tool == "flashlight" and not is_resting)


func is_flashlight_active() -> bool:
	return equipped_tool == "flashlight" and _flashlight_beam != null and _flashlight_beam.visible


func _cancel_stroke() -> void:
	_stroke_time = -1.0
	_contact_action = Callable()
	_struck = false


func trigger_tool_swing(contact_action := Callable()) -> void:
	if _stroke_time >= 0.0 or not STROKES.has(equipped_tool) or is_resting:
		return
	_stroke_time = 0.0
	_contact_action = contact_action


func _advance_stroke(dt: float) -> void:
	if _stroke_time < 0.0:
		return
	if is_resting or not is_pointer_locked:
		_cancel_stroke()
		return
	var stroke: Dictionary = STROKES[equipped_tool]
	var previous := _stroke_time
	var speed := hammer_speed_mult if equipped_tool == "hammer" else 1.0
	_stroke_time += dt * speed
	if previous < stroke.contact and _stroke_time >= stroke.contact:
		_struck = _contact_action.is_valid() and _contact_action.call()
		_contact_action = Callable()
		if _struck:
			impact = 1.0
	if _stroke_time >= stroke.duration:
		_cancel_stroke()


func _pose_stroke(held: Node3D, motion: float) -> void:
	var stroke: Dictionary = STROKES[equipped_tool]
	var wind := smoothstep(0.0, stroke.lift, _stroke_time)
	var drive := clampf(inverse_lerp(stroke.lift, stroke.contact, _stroke_time), 0.0, 1.0)
	drive *= drive
	wind *= (1.0 - drive) * motion
	if _stroke_time >= stroke.contact:
		var follow := _stroke_time - float(stroke.contact)
		var span := float(stroke.duration) - float(stroke.contact)
		if _struck:
			# Hold on impact, then release the wrist before returning to rest.
			drive = 1.0 - smoothstep(stroke.stop, span, follow)
			wind = motion * 0.16 * sin(PI * smoothstep(stroke.stop, span * 0.68, follow))
		else:
			# A miss carries past the contact plane.
			drive = (1.0 + motion * 0.32 * (1.0 - pow(1.0 - minf(follow / (span * 0.28), 1.0), 2))) * (1.0 - smoothstep(span * 0.28, span, follow))
	drive *= lerpf(0.45, 1.0, motion)
	_tool_pivot.position += stroke.pull * wind + stroke.reach * drive
	held.rotation += stroke.turn * wind + stroke.arc * drive


func is_scrubbing() -> bool:
	return _mop_scrub > 0.01


func _update_mop_scrub(dt: float) -> void:
	if _mop_scrubbing and equipped_tool == "mop":
		_mop_scrub = minf(1.0, _mop_scrub + dt * 5.5)
		_mop_phase += dt * 12.0
	else:
		_mop_scrub = maxf(0.0, _mop_scrub - dt * 5.0)
		_mop_phase += dt * 2.0


func _load_tool_glb(res_path: String) -> Node3D:
	if OS.has_feature("web") or not ResourceLoader.exists(res_path):
		return null
	var packed := load(res_path)
	if packed is PackedScene:
		var inst := (packed as PackedScene).instantiate()
		if inst is Node3D:
			var n := inst as Node3D
			_disable_shadows_recursive(n)
			return n
	return null


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)


func _build_held_tools() -> void:
	_tool_pivot = Node3D.new()
	_tool_pivot.name = "HeldToolRig"
	_tool_pivot.position = Vector3(0.34, -0.34, -0.46)
	_tool_pivot.visible = false
	camera.add_child(_tool_pivot)

	# Grip node: tools are positioned so their handle passes through the hand.
	_grip = Node3D.new()
	_grip.name = "Grip"
	_grip.position = Vector3(-0.020, 0.012, -0.010)
	_tool_pivot.add_child(_grip)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.54, 0.34, 0.19)
	wood_mat.roughness = 0.85

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.70, 0.74, 0.79)
	steel_mat.metallic = 0.75
	steel_mat.roughness = 0.32

	var red_iron_mat := StandardMaterial3D.new()
	red_iron_mat.albedo_color = Color(0.74, 0.24, 0.20)
	red_iron_mat.metallic = 0.55
	red_iron_mat.roughness = 0.40

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.24, 0.27, 0.31)
	brass_mat.metallic = 0.65
	brass_mat.roughness = 0.36

	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(1.0, 0.96, 0.82)
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(1.0, 0.92, 0.68)
	lens_mat.emission_energy_multiplier = 2.6

	# 1. Axe (Prefer real Poly Haven CC0 hatchet.glb, grip centered in hand at origin)
	var axe := Node3D.new()
	var axe_glb := _load_tool_glb("res://assets/models/tools/axe.glb")
	if axe_glb != null:
		axe_glb.scale = Vector3.ONE * 1.83
		axe_glb.position = Vector3(-0.005, -0.003, -0.006)
		axe_glb.rotation = Vector3(-0.14, PI - 0.12, 0.05)
		axe.add_child(axe_glb)
	else:
		axe.add_child(_make_tool_cyl(0.020, 0.022, 0.44, wood_mat, Vector3(0.0, 0.08, 0.0), Vector3(0.08, 0.0, 0.0)))
		axe.add_child(_make_tool_box(Vector3(0.024, 0.11, 0.14), steel_mat, Vector3(0.0, 0.25, -0.055), Vector3(0.08, 0.0, 0.0)))
		axe.add_child(_make_tool_box(Vector3(0.012, 0.125, 0.045), steel_mat, Vector3(0.0, 0.25, -0.135), Vector3(0.08, 0.0, 0.0)))
	axe.visible = false
	_grip.add_child(axe)
	_tool_models["axe"] = axe

	# 2. Pickaxe (Prefer real Poly Haven CC0 picke_dirty_01.glb, grip centered in hand)
	var pick := Node3D.new()
	var pick_glb := _load_tool_glb("res://assets/models/tools/pickaxe.glb")
	if pick_glb != null:
		pick_glb.scale = Vector3.ONE * 0.54
		pick_glb.position = Vector3(-0.005, 0.04, -0.008)
		pick_glb.rotation = Vector3(-0.14, PI * 0.5 - 0.12, 0.05)
		pick.add_child(pick_glb)
	else:
		pick.add_child(_make_tool_cyl(0.019, 0.022, 0.46, wood_mat, Vector3(0.0, 0.08, 0.0), Vector3(0.08, 0.0, 0.0)))
		pick.add_child(_make_tool_box(Vector3(0.036, 0.038, 0.28), steel_mat, Vector3(0.0, 0.27, -0.02), Vector3(0.08, 0.0, 0.0)))
		pick.add_child(_make_tool_box(Vector3(0.024, 0.028, 0.09), steel_mat, Vector3(0.0, 0.245, -0.17), Vector3(0.46, 0.0, 0.0)))
		pick.add_child(_make_tool_box(Vector3(0.024, 0.028, 0.09), steel_mat, Vector3(0.0, 0.245, 0.13), Vector3(-0.34, 0.0, 0.0)))
	pick.visible = false
	_grip.add_child(pick)
	_tool_models["pickaxe"] = pick

	# 3. Crowbar (Prefer real Poly Haven CC0 crowbar_01.glb, grip centered in hand)
	var crow := Node3D.new()
	var crow_glb := _load_tool_glb("res://assets/models/tools/crowbar.glb")
	if crow_glb != null:
		crow_glb.scale = Vector3.ONE * 0.86
		crow_glb.position = Vector3(-0.005, 0.06, -0.008)
		crow_glb.rotation = Vector3(-0.18, PI - 0.12, 0.06)
		crow.add_child(crow_glb)
	else:
		crow.add_child(_make_tool_cyl(0.015, 0.015, 0.44, red_iron_mat, Vector3(0.0, 0.08, 0.0), Vector3(0.16, 0.0, 0.0)))
		crow.add_child(_make_tool_box(Vector3(0.036, 0.014, 0.11), steel_mat, Vector3(0.0, 0.28, -0.075), Vector3(0.80, 0.0, 0.0)))
	crow.visible = false
	_grip.add_child(crow)
	_tool_models["crowbar"] = crow

	# 4. Flashlight (Prefer real Poly Haven CC0 vintage_flashlight.glb, body held in hand)
	var flash := Node3D.new()
	var flash_glb := _load_tool_glb("res://assets/models/tools/flashlight.glb")
	if flash_glb != null:
		# The vintage flashlight lens faces +Z in the source mesh.
		flash_glb.scale = Vector3.ONE * 0.9
		flash_glb.position = Vector3(0.0, 0.012, -0.01)
		flash_glb.rotation = Vector3(-0.05, PI + 0.22, 0.0)
		flash.add_child(flash_glb)
	else:
		flash.add_child(_make_tool_cyl(0.024, 0.026, 0.24, brass_mat, Vector3(-0.006, 0.005, -0.02), Vector3(PI * 0.5, 0.0, 0.0)))
		flash.add_child(_make_tool_cyl(0.036, 0.026, 0.06, brass_mat, Vector3(-0.006, 0.005, -0.15), Vector3(PI * 0.5, 0.0, 0.0)))
		flash.add_child(_make_tool_cyl(0.032, 0.032, 0.012, lens_mat, Vector3(-0.006, 0.005, -0.182), Vector3(PI * 0.5, 0.0, 0.0)))
	flash.visible = false
	_grip.add_child(flash)
	_tool_models["flashlight"] = flash

	# 5. Old cotton mop (M1 Card 1 scrubbing tool; built procedurally, no external asset needed)
	var mop := Node3D.new()
	var mop_wood := StandardMaterial3D.new()
	mop_wood.albedo_color = Color(0.56, 0.40, 0.24)
	mop_wood.roughness = 0.82
	var mop_clamp := StandardMaterial3D.new()
	mop_clamp.albedo_color = Color(0.62, 0.68, 0.72)
	mop_clamp.metallic = 0.72
	mop_clamp.roughness = 0.38
	var mop_cotton := StandardMaterial3D.new()
	mop_cotton.albedo_color = Color(0.86, 0.88, 0.85)
	mop_cotton.roughness = 0.96
	mop.add_child(_make_tool_cyl(0.017, 0.019, 0.92, mop_wood, Vector3(0.0, 0.20, -0.10), Vector3(0.62, 0.0, 0.0)))
	mop.add_child(_make_tool_box(Vector3(0.26, 0.035, 0.06), mop_clamp, Vector3(0.0, -0.20, -0.50), Vector3(0.62, 0.0, 0.0)))
	for strand in range(5):
		var sx := (float(strand) - 2.0) * 0.058
		mop.add_child(_make_tool_cyl(0.026, 0.034, 0.17, mop_cotton, Vector3(sx, -0.29, -0.55 + float(strand % 2) * 0.025), Vector3(0.62, 0.0, 0.0)))
	mop.visible = false
	_grip.add_child(mop)
	_tool_models["mop"] = mop

	var hammer := Node3D.new()
	hammer.add_child(_make_tool_cyl(0.019, 0.022, 0.46, mop_wood, Vector3(0, 0.11, 0), Vector3.ZERO))
	hammer.add_child(_make_tool_box(Vector3(0.069, 0.073, 0.17), mop_clamp, Vector3(0, 0.295, 0.018), Vector3.ZERO))
	hammer.add_child(_make_tool_cyl(0.038, 0.032, 0.055, mop_clamp, Vector3(0, 0.295, -0.085), Vector3(PI/2, 0, 0)))
	hammer.hide()
	_grip.add_child(hammer)
	_tool_models["hammer"] = hammer

	var roller := Node3D.new()
	_roller_mat = StandardMaterial3D.new()
	_roller_mat.albedo_color = Color("#95877d").lerp(Color(0.96, 0.96, 0.94), 0.14)
	_roller_mat.roughness = 0.62
	roller.add_child(_make_tool_cyl(0.023, 0.026, 0.24, mop_wood, Vector3.ZERO, Vector3.ZERO))
	roller.add_child(_make_tool_cyl(0.008, 0.008, 0.16, mop_clamp, Vector3(0.066, 0.16, 0), Vector3(0, 0, -1.0)))
	roller.add_child(_make_tool_cyl(0.008, 0.008, 0.14, mop_clamp, Vector3(0.133, 0.27, 0), Vector3.ZERO))
	_roller_head = _make_tool_cyl(0.046, 0.046, 0.27, _roller_mat, Vector3(0, 0.335, 0), Vector3(0, 0, PI/2))
	roller.add_child(_roller_head)
	roller.hide()
	_grip.add_child(roller)
	_tool_models["roller"] = roller


	_flashlight_beam = SpotLight3D.new()
	_flashlight_beam.name = "FlashlightBeam"
	_flashlight_beam.position = Vector3(0.16, -0.22, -0.59)
	_flashlight_beam.light_color = Color(1.0, 0.94, 0.80)
	_flashlight_beam.light_energy = 4.6
	_flashlight_beam.spot_range = 30.0
	_flashlight_beam.spot_angle = 38.0
	_flashlight_beam.spot_attenuation = 1.12
	_flashlight_beam.shadow_enabled = false
	_flashlight_beam.visible = false
	camera.add_child(_flashlight_beam)
	# Keep first-person tools out of the independent renovation camera.
	for mesh: MeshInstance3D in _tool_pivot.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = 1 << 18


func _update_held_tool_anim(dt: float) -> void:
	if _tool_pivot == null:
		return
	_update_mop_scrub(dt)
	var show_tool := show_tools and not is_resting
	_tool_pivot.visible = show_tool
	if _flashlight_beam:
		_flashlight_beam.visible = (not is_resting) and equipped_tool == "flashlight"
	_advance_stroke(dt)
	if _tool_equip_t > 0.0:
		_tool_equip_t = maxf(0.0, _tool_equip_t - dt * 4.6)
	var motion := _motion_scale()
	if motion > 0.0:
		_tool_sway = _tool_sway.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
	else:
		_tool_sway = Vector2.ZERO
	if equipped_tool == "none":
		return

	var bob_x := cos(_bob_phase * 0.5) * 0.015 * _bob_amount * motion
	var bob_y := sin(_bob_phase) * 0.013 * _bob_amount * motion
	var equip_drop := _tool_equip_t * _tool_equip_t * 0.24
	var sway_x := _tool_sway.x * motion
	var sway_y := _tool_sway.y * motion

	_tool_pivot.position = Vector3(
		0.245 + bob_x + sway_x,
		-0.30 + bob_y + sway_y - equip_drop,
		-0.46
	)
	_tool_pivot.rotation = Vector3(
		-_tool_equip_t * 0.42 + sway_y * 1.2,
		sway_x * 1.4,
		0.0
	)
	var held: Node3D = _tool_models.get(equipped_tool)
	if held:
		var held_rot := Vector3.ZERO
		if equipped_tool == "flashlight":
			_tool_pivot.position.y -= 0.044
		if equipped_tool == "roller":
			_tool_pivot.position.y += roller_lift * 0.115
			if roller_rolling:
				_tool_pivot.position.z -= 0.032
				if _roller_head != null:
					_roller_head.rotation.x = wrapf(_roller_head.rotation.x + dt * 11.0, 0.0, TAU)
			held_rot.x = -0.94
		if equipped_tool == "hammer":
			held_rot.x = -0.36
		if equipped_tool == "mop":
			# Left/right scrubbing sweep while pressing the button, with a forward lunge.
			var sweep := sin(_mop_phase) * _mop_scrub
			held_rot = Vector3(-0.22 * _mop_scrub + sweep * 0.10, sweep * 0.46, sweep * 0.30)
			_tool_pivot.position = Vector3(
				0.30 + bob_x + sway_x + sweep * 0.11,
				-0.30 + bob_y + sway_y - equip_drop - _mop_scrub * 0.05,
				-0.46 - _mop_scrub * 0.10
			)
			_tool_pivot.rotation = Vector3(-_tool_equip_t * 0.42 + sway_y * 1.2 - _mop_scrub * 0.16, sway_x * 1.4 + sweep * 0.26, sweep * 0.08)
		held.rotation = held_rot
		if _stroke_time >= 0.0:
			_pose_stroke(held, motion)


func _make_tool_box(size: Vector3, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_tool_cyl(top_r: float, bot_r: float, h: float, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_tool_cap(radius: float, height: float, mat: Material, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 5
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_tool_sphere(radius: float, sc: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
