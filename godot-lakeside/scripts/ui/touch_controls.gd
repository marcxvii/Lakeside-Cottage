class_name TouchControls
extends CanvasLayer

## Auto-detected mobile / iPhone touch overlay.
## Completely hidden on desktop (Windows/macOS) unless touchscreen input is detected.

signal touch_mode_activated()
signal look_delta(delta: Vector2)
signal move_changed(vec: Vector2, sprinting: bool)
signal interact_pressed()
signal jump_pressed()
signal catalog_pressed()
signal menu_pressed()
signal time_pressed()
signal weather_pressed()
signal biome_pressed()
signal place_rotate_left_pressed()
signal place_rotate_right_pressed()
signal place_confirm_pressed()
signal place_cancel_pressed()

const JOY_RADIUS := 64.0

var is_touch_device: bool = false
var gameplay_active: bool = false

var _root: Control
var _joy_base: Panel
var _joy_knob: Panel
var _joy_touch_idx: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _look_touch_idx: int = -1

var _btn_interact: Button
var _btn_jump: Button
var _btn_catalog: Button
var _place_bar: HBoxContainer
var _quick_bar: HBoxContainer


func _ready() -> void:
	name = "TouchControls"
	layer = 12
	_build_ui()
	if DisplayServer.is_touchscreen_available():
		_activate_touch_mode()
	else:
		_root.visible = false


func _activate_touch_mode() -> void:
	if is_touch_device:
		return
	is_touch_device = true
	_sync_visibility()
	touch_mode_activated.emit()


func set_gameplay_active(active: bool) -> void:
	gameplay_active = active
	if not active:
		_joy_touch_idx = -1
		_look_touch_idx = -1
		_reset_joystick()
	_sync_visibility()


func set_placement_mode(active: bool) -> void:
	if _place_bar:
		_place_bar.visible = active
	if _btn_interact:
		_btn_interact.visible = not active
	if _btn_jump:
		_btn_jump.visible = not active


func set_interact_highlighted(active: bool, label_text: String = "交互") -> void:
	if _btn_interact == null:
		return
	_btn_interact.text = label_text
	if active:
		_btn_interact.add_theme_stylebox_override("normal", _make_circle_style(Color(0.95, 0.72, 0.34, 0.90), Color(1.0, 0.92, 0.70, 0.95), 38))
		_btn_interact.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
	else:
		_btn_interact.add_theme_stylebox_override("normal", _make_circle_style(Color(0.10, 0.14, 0.20, 0.66), Color(1.0, 1.0, 1.0, 0.24), 38))
		_btn_interact.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))


func _sync_visibility() -> void:
	if _root:
		_root.visible = is_touch_device and gameplay_active


func _make_circle_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	return sb


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Bottom-left virtual joystick
	_joy_base = Panel.new()
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.offset_left = 34
	_joy_base.offset_top = -176
	_joy_base.offset_right = 174
	_joy_base.offset_bottom = -36
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.add_theme_stylebox_override("panel", _make_circle_style(Color(0.08, 0.12, 0.18, 0.44), Color(1.0, 1.0, 1.0, 0.22), 70))
	_root.add_child(_joy_base)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(54, 54)
	_joy_knob.position = Vector2(43, 43)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_theme_stylebox_override("panel", _make_circle_style(Color(0.96, 0.78, 0.46, 0.78), Color(1.0, 0.92, 0.72, 0.9), 27))
	_joy_base.add_child(_joy_knob)

	# Bottom-right primary action buttons (Interact, Jump, Catalog)
	_btn_interact = _make_round_btn("交互", 76, Vector2(-118, -194), func() -> void: interact_pressed.emit())
	_root.add_child(_btn_interact)

	_btn_jump = _make_round_btn("跳跃", 64, Vector2(-194, -112), func() -> void: jump_pressed.emit())
	_root.add_child(_btn_jump)

	_btn_catalog = _make_round_btn("图鉴", 62, Vector2(-104, -104), func() -> void: catalog_pressed.emit())
	_root.add_child(_btn_catalog)

	# Top-center compact quick bar (Time / Weather / Biome / Menu)
	_quick_bar = HBoxContainer.new()
	_quick_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_quick_bar.offset_top = 12
	_quick_bar.offset_bottom = 48
	_quick_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_quick_bar.add_theme_constant_override("separation", 8)
	_quick_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_quick_bar)

	_quick_bar.add_child(_make_pill_btn("昼夜", func() -> void: time_pressed.emit()))
	_quick_bar.add_child(_make_pill_btn("天气", func() -> void: weather_pressed.emit()))
	_quick_bar.add_child(_make_pill_btn("换景", func() -> void: biome_pressed.emit()))
	_quick_bar.add_child(_make_pill_btn("菜单", func() -> void: menu_pressed.emit()))

	# Placement mode touch controls bar
	_place_bar = HBoxContainer.new()
	_place_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_place_bar.offset_left = -220
	_place_bar.offset_right = 220
	_place_bar.offset_top = -132
	_place_bar.offset_bottom = -84
	_place_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_place_bar.add_theme_constant_override("separation", 10)
	_place_bar.visible = false
	_root.add_child(_place_bar)

	_place_bar.add_child(_make_pill_btn("↺ 左转", func() -> void: place_rotate_left_pressed.emit()))
	_place_bar.add_child(_make_pill_btn("↻ 右转", func() -> void: place_rotate_right_pressed.emit()))
	var ok_btn := _make_pill_btn("✓ 确认摆放", func() -> void: place_confirm_pressed.emit())
	ok_btn.add_theme_stylebox_override("normal", _make_circle_style(Color(0.24, 0.62, 0.36, 0.92), Color(0.65, 0.96, 0.72, 0.9), 14))
	_place_bar.add_child(ok_btn)
	_place_bar.add_child(_make_pill_btn("✕ 取消", func() -> void: place_cancel_pressed.emit()))


func _make_round_btn(label: String, diameter: int, offset_br: Vector2, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.offset_left = offset_br.x
	btn.offset_top = offset_br.y
	btn.offset_right = offset_br.x + diameter
	btn.offset_bottom = offset_br.y + diameter
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	btn.add_theme_stylebox_override("normal", _make_circle_style(Color(0.10, 0.14, 0.20, 0.66), Color(1.0, 1.0, 1.0, 0.24), diameter / 2))
	btn.add_theme_stylebox_override("pressed", _make_circle_style(Color(0.95, 0.74, 0.38, 0.88), Color(1.0, 0.92, 0.70, 0.95), diameter / 2))
	btn.pressed.connect(on_press)
	return btn


func _make_pill_btn(label: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(68, 34)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	btn.add_theme_stylebox_override("normal", _make_circle_style(Color(0.08, 0.12, 0.18, 0.72), Color(1.0, 1.0, 1.0, 0.22), 14))
	btn.add_theme_stylebox_override("pressed", _make_circle_style(Color(0.95, 0.74, 0.38, 0.88), Color(1.0, 0.92, 0.70, 0.95), 14))
	btn.pressed.connect(on_press)
	return btn


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_activate_touch_mode()
		if not gameplay_active:
			return
		var te := event as InputEventScreenTouch
		var vp_size := get_viewport().get_visible_rect().size
		if te.pressed:
			# Left-bottom quadrant -> virtual joystick
			if _joy_touch_idx == -1 and te.position.x < vp_size.x * 0.42 and te.position.y > vp_size.y * 0.35:
				_joy_touch_idx = te.index
				_joy_origin = _joy_base.get_global_rect().get_center()
				_update_joystick(te.position)
			# Right side open area -> camera look drag
			elif _look_touch_idx == -1 and te.position.x >= vp_size.x * 0.40 and te.position.y > 58.0:
				if not _is_over_action_button(te.position):
					_look_touch_idx = te.index
		else:
			if te.index == _joy_touch_idx:
				_joy_touch_idx = -1
				_reset_joystick()
			elif te.index == _look_touch_idx:
				_look_touch_idx = -1

	elif event is InputEventScreenDrag and gameplay_active:
		var de := event as InputEventScreenDrag
		if de.index == _joy_touch_idx:
			_update_joystick(de.position)
		elif de.index == _look_touch_idx:
			look_delta.emit(de.relative)


func _is_over_action_button(pos: Vector2) -> bool:
	for b in [_btn_interact, _btn_jump, _btn_catalog]:
		if b and b.visible and b.get_global_rect().grow(8.0).has_point(pos):
			return true
	if _place_bar and _place_bar.visible and _place_bar.get_global_rect().grow(8.0).has_point(pos):
		return true
	return false


func _update_joystick(finger_pos: Vector2) -> void:
	var offset := finger_pos - _joy_origin
	var dist := offset.length()
	var clamped := offset if dist <= JOY_RADIUS else offset.normalized() * JOY_RADIUS
	var center := Vector2(70.0, 70.0) - Vector2(27.0, 27.0)
	_joy_knob.position = center + clamped
	var norm := clamped / JOY_RADIUS
	# Convert screen Y-down to forward Y-up
	move_changed.emit(Vector2(norm.x, -norm.y), norm.length() > 0.86)


func _reset_joystick() -> void:
	if _joy_knob:
		_joy_knob.position = Vector2(43.0, 43.0)
	move_changed.emit(Vector2.ZERO, false)
