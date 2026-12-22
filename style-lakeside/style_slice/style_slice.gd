extends Node3D

var _atmosphere: SliceAtmosphere
var _world: SliceWorld
var _cabin: SliceCabin
var _audio: SliceAudio
var _player: SlicePlayer

var _hud_layer: CanvasLayer
var _crosshair: Control
var _crosshair_dot: ColorRect
var _prompt_label: Label
var _preset_label: Label
var _preset_fade_timer: float = 0.0
var _capture_out_dir: String = ""


func _ready() -> void:
	_capture_out_dir = _parse_capture_arg()

	_atmosphere = SliceAtmosphere.new()
	_atmosphere.name = "SliceAtmosphere"
	add_child(_atmosphere)

	_world = SliceWorld.new()
	_world.name = "SliceWorld"
	add_child(_world)

	_cabin = SliceCabin.new()
	_cabin.name = "SliceCabin"
	add_child(_cabin)

	_audio = SliceAudio.new()
	_audio.name = "SliceAudio"
	add_child(_audio)

	_player = SlicePlayer.new()
	_player.name = "SlicePlayer"
	_player.cabin_ref = _cabin
	_player.world_ref = _world
	if not _capture_out_dir.is_empty():
		_player.set_capture_mode(true)
	add_child(_player)

	# Register all shader materials with atmosphere controller before applying preset 0
	for m in _cabin.get_registered_fog_materials():
		_atmosphere.register_fog_material(m)
	for m in _world.get_registered_fog_materials():
		_atmosphere.register_fog_material(m)
	_atmosphere.register_mountain_materials(_world.get_mountain_near_mat(), _world.get_mountain_far_mat())
	_atmosphere.register_lake_material(_world.get_lake_mat())
	for wm in _cabin.get_window_glow_materials():
		_atmosphere.register_window_glow_material(wm)
	for wm in _world.get_pier_glow_mats():
		_atmosphere.register_window_glow_material(wm)

	var ext_lights: Array[OmniLight3D] = []
	for l in _cabin.get_porch_lights():
		ext_lights.append(l)
	for l in _world.get_pier_lights():
		ext_lights.append(l)
	_atmosphere.register_porch_lights(ext_lights)

	# Signals
	_player.interact_requested.connect(_on_interact)
	_player.hover_changed.connect(_on_hover_changed)
	_player.footstep_fired.connect(_on_footstep)
	_player.preset_cycle_requested.connect(_on_cycle_preset)
	_atmosphere.preset_changed.connect(_on_preset_changed)

	_build_hud()
	_atmosphere.apply_preset(0)

	# First-frame hero framing: standing inside cabin looking across warm desk + amber lamp
	# through wide panoramic mullioned lake window toward cold misty lake, pines & dusk ridges
	_player.set_pose(Vector3(0.42, SliceCabin.FLOOR_Y + 0.02, 1.15), Vector3(-0.62, 1.62, -2.55))

	if not _capture_out_dir.is_empty():
		call_deferred("_run_capture_sequence")


func _parse_capture_arg() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--slice-capture="):
			return arg.trim_prefix("--slice-capture=")
	return ""


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "MinimalHUD"
	add_child(_hud_layer)

	# Center tiny dot crosshair
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_crosshair)

	_crosshair_dot = ColorRect.new()
	_crosshair_dot.color = Color(0.95, 0.92, 0.86, 0.58)
	_crosshair_dot.size = Vector2(4.0, 4.0)
	_crosshair_dot.position = Vector2(-2.0, -2.0)
	_crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(_crosshair_dot)

	# Interact hover prompt (short, no trailing period, no separators)
	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_label.position = Vector2(-120.0, 20.0)
	_prompt_label.size = Vector2(240.0, 28.0)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 14)
	_prompt_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.88, 0.92))
	_prompt_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	_prompt_label.add_theme_constant_override("shadow_offset_y", 1)
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_label.text = ""
	_hud_layer.add_child(_prompt_label)

	# Dim single-line corner key hint (clean spacing, zero AI separators)
	var hint := Label.new()
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(20.0, -34.0)
	hint.size = Vector2(680.0, 24.0)
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.95, 0.93, 0.89, 0.64))
	hint.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.42))
	hint.add_theme_constant_override("shadow_offset_y", 1)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.text = "WASD 移动  Shift 慢跑  E 交互  T 切换氛围  Esc 释放鼠标"
	_hud_layer.add_child(hint)

	# Subtle fading preset name badge at top-left
	_preset_label = Label.new()
	_preset_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_preset_label.position = Vector2(22.0, 18.0)
	_preset_label.size = Vector2(220.0, 26.0)
	_preset_label.add_theme_font_size_override("font_size", 14)
	_preset_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.85, 0.82))
	_preset_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
	_preset_label.add_theme_constant_override("shadow_offset_y", 1)
	_preset_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_preset_label)


func _on_interact(interact_type: String) -> void:
	match interact_type:
		"door":
			_cabin.toggle_door()
		"lamp":
			_cabin.toggle_lamp()
		"test_wall":
			_cabin.cycle_test_wall()
	_prompt_label.text = _cabin.get_interact_prompt(interact_type)


func _on_hover_changed(interact_type: String) -> void:
	if interact_type.is_empty():
		_crosshair_dot.size = Vector2(4.0, 4.0)
		_crosshair_dot.position = Vector2(-2.0, -2.0)
		_crosshair_dot.color = Color(0.95, 0.92, 0.86, 0.58)
		_prompt_label.text = ""
	else:
		_crosshair_dot.size = Vector2(6.0, 6.0)
		_crosshair_dot.position = Vector2(-3.0, -3.0)
		_crosshair_dot.color = StylePalette.AMBER_WARM
		_prompt_label.text = _cabin.get_interact_prompt(interact_type)


func _on_footstep(on_wood: bool, sprinting: bool) -> void:
	_audio.play_footstep(on_wood, sprinting)


func _on_cycle_preset() -> void:
	_atmosphere.cycle_preset()


func _on_preset_changed(preset_name: String) -> void:
	if _preset_label != null:
		_preset_label.text = preset_name
		_preset_label.modulate.a = 1.0
		_preset_fade_timer = 3.2


func _process(dt: float) -> void:
	# Continuously update indoor/outdoor low-pass acoustic filter state
	var is_inside := _cabin.is_inside_cabin(_player.global_position)
	_audio.set_acoustic_state(is_inside, _cabin.door_open)

	if _preset_fade_timer > 0.0:
		_preset_fade_timer -= dt
		if _preset_fade_timer < 1.0 and _preset_label != null:
			_preset_label.modulate.a = clampf(_preset_fade_timer, 0.0, 1.0)
	elif _preset_label != null:
		_preset_label.modulate.a = 0.0


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _save_shot(filename: String) -> void:
	await _wait_frames(14)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var out_path := _capture_out_dir.path_join(filename)
		var err := img.save_png(out_path)
		print("SLICE_SHOT ", out_path, " err=", err, " size=", img.get_width(), "x", img.get_height())
	else:
		print("SLICE_SHOT_FAIL ", filename)


func _run_capture_sequence() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_out_dir)
	await _wait_frames(20)

	# 1. Default dusk spawn (inside cabin looking out through panoramic lake window)
	_atmosphere.apply_preset(0)
	_preset_fade_timer = 5.0
	_preset_label.modulate.a = 1.0
	_player.set_pose(Vector3(0.42, SliceCabin.FLOOR_Y + 0.02, 1.15), Vector3(-0.62, 1.62, -2.55))
	await _save_shot("01_spawn_dusk.png")

	# 2. Test renovation wall (dirty state)
	_player.set_pose(Vector3(-0.15, SliceCabin.FLOOR_Y + 0.02, 0.35), Vector3(2.85, 1.72, -0.05))
	await _save_shot("02_test_wall_dirty.png")

	# 3. Test renovation wall (sage grey-green painted state)
	_cabin.test_wall_state = 2
	_cabin._apply_test_wall_state()
	_prompt_label.text = _cabin.get_interact_prompt("test_wall")
	await _save_shot("03_test_wall_sage.png")

	# 4. Pier lookback (dusk shelter contrast)
	_cabin.test_wall_state = 0
	_cabin._apply_test_wall_state()
	_player.set_pose(Vector3(1.2, 0.22, -22.2), Vector3(-0.2, 2.0, -1.8))
	await _save_shot("04_pier_lookback_dusk.png")

	# 5. Pier lookback (blue-hour night contrast)
	_atmosphere.apply_preset(2)
	_preset_fade_timer = 5.0
	_preset_label.modulate.a = 1.0
	await _save_shot("05_pier_lookback_night.png")

	# 6. Morning mist spawn view
	_atmosphere.apply_preset(1)
	_preset_fade_timer = 5.0
	_preset_label.modulate.a = 1.0
	_player.set_pose(Vector3(0.42, SliceCabin.FLOOR_Y + 0.02, 1.15), Vector3(-0.62, 1.62, -2.55))
	await _save_shot("06_spawn_morning.png")

	print("SLICE_CAPTURE_DONE cutoff_indoor_closed=", _audio.get_cutoff_hz())
	get_tree().quit(0)
