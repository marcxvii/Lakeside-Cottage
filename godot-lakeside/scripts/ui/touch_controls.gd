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
signal phone_pressed()
signal menu_pressed()
signal time_pressed()
signal weather_pressed()
signal biome_pressed()
signal place_rotate_left_pressed()
signal place_rotate_right_pressed()
signal place_confirm_pressed()
signal place_cancel_pressed()

const JOY_DIAMETER := 152.0
const JOY_KNOB_SIZE := 60.0
const JOY_RADIUS := 64.0
const JOY_IDLE_ALPHA := 0.76
const JOY_ACTIVE_ALPHA := 0.96

var is_touch_device: bool = false
var gameplay_active: bool = false

var _root: Control
var _joy_base: Panel
var _joy_knob: Panel
var _joy_touch_idx: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _look_touch_idx: int = -1
var _look_last_pos: Vector2 = Vector2.ZERO
var _look_has_last: bool = false

var _btn_interact: Button
var _btn_jump: Button
var _btn_catalog: Button
var _btn_phone: Button
var _place_bar: HBoxContainer
var _quick_bar: HBoxContainer


func _ready() -> void:
	name = "TouchControls"
	layer = 12
	_build_ui()
	get_viewport().size_changed.connect(_update_layout)
	_update_layout()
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
		_look_has_last = false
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
		_btn_interact.add_theme_stylebox_override("normal", _make_circle_style(Color(0.95, 0.72, 0.34, 0.62), Color(1.0, 0.94, 0.74, 0.82), 44))
		_btn_interact.add_theme_color_override("font_color", Color(0.08, 0.06, 0.03, 0.96))
	else:
		_btn_interact.add_theme_stylebox_override("normal", _make_circle_style(Color(0.08, 0.12, 0.18, 0.38), Color(1.0, 1.0, 1.0, 0.32), 44))
		_btn_interact.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.92))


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

	# Bottom-left semi-transparent virtual joystick
	_joy_base = Panel.new()
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.offset_left = 18
	_joy_base.offset_top = -(18 + JOY_DIAMETER)
	_joy_base.offset_right = 18 + JOY_DIAMETER
	_joy_base.offset_bottom = -18
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.modulate.a = JOY_IDLE_ALPHA
	_joy_base.add_theme_stylebox_override("panel", _make_circle_style(Color(0.06, 0.10, 0.16, 0.28), Color(1.0, 1.0, 1.0, 0.26), int(JOY_DIAMETER * 0.5)))
	_root.add_child(_joy_base)

	var knob_rest := (JOY_DIAMETER - JOY_KNOB_SIZE) * 0.5
	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(JOY_KNOB_SIZE, JOY_KNOB_SIZE)
	_joy_knob.position = Vector2(knob_rest, knob_rest)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_theme_stylebox_override("panel", _make_circle_style(Color(0.98, 0.80, 0.46, 0.58), Color(1.0, 0.95, 0.78, 0.74), int(JOY_KNOB_SIZE * 0.5)))
	_joy_base.add_child(_joy_knob)

	# Bottom-right semi-transparent action buttons (Interact, Jump, Catalog) — thumb-friendly yet see-through
	_btn_interact = _make_round_btn("交互", 88, 19, Vector2(-104, -202), func() -> void: interact_pressed.emit())
	_root.add_child(_btn_interact)

	_btn_jump = _make_round_btn("跳跃", 76, 17, Vector2(-194, -104), func() -> void: jump_pressed.emit())
	_root.add_child(_btn_jump)

	_btn_catalog = _make_round_btn("图鉴", 76, 17, Vector2(-98, -96), func() -> void: catalog_pressed.emit())
	_root.add_child(_btn_catalog)

	_btn_phone = _make_round_btn("手机", 76, 17, Vector2(-280, -202), func() -> void: phone_pressed.emit())
	_root.add_child(_btn_phone)

	# Top-right (landscape) / top-center (portrait) compact quick bar (Time / Weather / Biome / Menu)
	_quick_bar = HBoxContainer.new()
	_quick_bar.add_theme_constant_override("separation", 6)
	_quick_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_quick_bar)

	_quick_bar.add_child(_make_pill_btn("昼夜", func() -> void: time_pressed.emit()))
	_quick_bar.add_child(_make_pill_btn("天气", func() -> void: weather_pressed.emit()))
	_quick_bar.add_child(_make_pill_btn("换景", func() -> void: biome_pressed.emit()))
	_quick_bar.add_child(_make_pill_btn("菜单", func() -> void: menu_pressed.emit()))

	# Placement mode touch controls bar
	_place_bar = HBoxContainer.new()
	_place_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_place_bar.offset_left = -240
	_place_bar.offset_right = 240
	_place_bar.offset_top = -124
	_place_bar.offset_bottom = -78
	_place_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_place_bar.add_theme_constant_override("separation", 8)
	_place_bar.visible = false
	_root.add_child(_place_bar)

	_place_bar.add_child(_make_pill_btn("↺ 左转", func() -> void: place_rotate_left_pressed.emit()))
	_place_bar.add_child(_make_pill_btn("↻ 右转", func() -> void: place_rotate_right_pressed.emit()))
	var ok_btn := _make_pill_btn("✓ 确认摆放", func() -> void: place_confirm_pressed.emit())
	ok_btn.custom_minimum_size = Vector2(98, 38)
	ok_btn.add_theme_stylebox_override("normal", _make_circle_style(Color(0.24, 0.62, 0.36, 0.82), Color(0.68, 0.98, 0.75, 0.90), 16))
	_place_bar.add_child(ok_btn)
	_place_bar.add_child(_make_pill_btn("✕ 取消", func() -> void: place_cancel_pressed.emit()))


func _update_layout() -> void:
	if _quick_bar == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var is_portrait := vp.y > vp.x
	if is_portrait:
		_quick_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
		_quick_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		_quick_bar.offset_left = 10
		_quick_bar.offset_right = -10
		_quick_bar.offset_top = 52
		_quick_bar.offset_bottom = 90
	else:
		# Anchor to top-right in landscape so it never overlaps top-left status & cozy rank pills
		_quick_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_quick_bar.alignment = BoxContainer.ALIGNMENT_END
		_quick_bar.offset_left = -296
		_quick_bar.offset_right = -12
		_quick_bar.offset_top = 10
		_quick_bar.offset_bottom = 48


func _make_round_btn(label: String, diameter: int, font_sz: int, offset_br: Vector2, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.offset_left = offset_br.x
	btn.offset_top = offset_br.y
	btn.offset_right = offset_br.x + diameter
	btn.offset_bottom = offset_br.y + diameter
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.92))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 0.96))
	btn.add_theme_color_override("font_pressed_color", Color(0.08, 0.06, 0.03))
	btn.add_theme_stylebox_override("normal", _make_circle_style(Color(0.08, 0.12, 0.18, 0.38), Color(1.0, 1.0, 1.0, 0.32), diameter / 2))
	btn.add_theme_stylebox_override("hover", _make_circle_style(Color(0.10, 0.15, 0.22, 0.48), Color(1.0, 1.0, 1.0, 0.42), diameter / 2))
	btn.add_theme_stylebox_override("pressed", _make_circle_style(Color(0.96, 0.76, 0.40, 0.84), Color(1.0, 0.94, 0.74, 0.94), diameter / 2))
	btn.pressed.connect(on_press)
	return btn


func _make_pill_btn(label: String, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(64, 38)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.08, 0.06, 0.03))
	btn.add_theme_stylebox_override("normal", _make_circle_style(Color(0.07, 0.11, 0.17, 0.56), Color(1.0, 1.0, 1.0, 0.28), 16))
	btn.add_theme_stylebox_override("hover", _make_circle_style(Color(0.10, 0.15, 0.22, 0.68), Color(1.0, 1.0, 1.0, 0.38), 16))
	btn.add_theme_stylebox_override("pressed", _make_circle_style(Color(0.96, 0.76, 0.40, 0.88), Color(1.0, 0.94, 0.74, 0.95), 16))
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
			# Never assign an already-tracked finger index to another role
			if te.index == _joy_touch_idx or te.index == _look_touch_idx:
				return
			# Left-bottom quadrant -> virtual joystick
			if _joy_touch_idx == -1 and te.position.x < vp_size.x * 0.44 and te.position.y > vp_size.y * 0.32:
				_joy_touch_idx = te.index
				_joy_origin = _joy_base.get_global_rect().get_center()
				if _joy_base:
					_joy_base.modulate.a = JOY_ACTIVE_ALPHA
				_update_joystick(te.position)
				get_viewport().set_input_as_handled()
			# Right side open area -> camera look drag (independent finger position tracking)
			elif _look_touch_idx == -1 and te.position.x >= vp_size.x * 0.38 and te.position.y > 54.0:
				if not _is_over_action_button(te.position):
					_look_touch_idx = te.index
					_look_last_pos = te.position
					_look_has_last = true
					get_viewport().set_input_as_handled()
		else:
			if te.index == _joy_touch_idx:
				_joy_touch_idx = -1
				_reset_joystick()
				get_viewport().set_input_as_handled()
			elif te.index == _look_touch_idx:
				_look_touch_idx = -1
				_look_has_last = false
				get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag and gameplay_active:
		var de := event as InputEventScreenDrag
		if de.index == _joy_touch_idx:
			_update_joystick(de.position)
			get_viewport().set_input_as_handled()
		elif de.index == _look_touch_idx:
			# Compute delta solely from this finger's own position history (immune to Web multi-touch relative glitches)
			if not _look_has_last:
				_look_last_pos = de.position
				_look_has_last = true
				get_viewport().set_input_as_handled()
				return
			var delta := de.position - _look_last_pos
			_look_last_pos = de.position
			var vp_size := get_viewport().get_visible_rect().size
			var ref_span := maxf(320.0, minf(vp_size.x, vp_size.y))
			# Discard impossible single-frame teleports caused by browser touch index glitches
			if delta.length() <= ref_span * 0.18:
				look_delta.emit(delta / ref_span)
			get_viewport().set_input_as_handled()


func _is_over_action_button(pos: Vector2) -> bool:
	for b in [_btn_interact, _btn_jump, _btn_catalog, _btn_phone]:
		if b and b.visible and b.get_global_rect().grow(10.0).has_point(pos):
			return true
	if _place_bar and _place_bar.visible and _place_bar.get_global_rect().grow(10.0).has_point(pos):
		return true
	if _quick_bar and _quick_bar.visible and _quick_bar.get_global_rect().grow(6.0).has_point(pos):
		return true
	# Reserve top-right quest collapse toggle button tap area so camera drag never swallows it
	var vp_size := get_viewport().get_visible_rect().size
	if pos.x >= vp_size.x - 86.0 and pos.y >= 48.0 and pos.y <= 142.0:
		return true
	return false


func _update_joystick(finger_pos: Vector2) -> void:
	var offset := finger_pos - _joy_origin
	var dist := offset.length()
	var clamped := offset if dist <= JOY_RADIUS else offset.normalized() * JOY_RADIUS
	var center_val := (JOY_DIAMETER - JOY_KNOB_SIZE) * 0.5
	_joy_knob.position = Vector2(center_val, center_val) + clamped
	var norm := clamped / JOY_RADIUS
	# Convert screen Y-down to forward Y-up
	move_changed.emit(Vector2(norm.x, -norm.y), norm.length() > 0.86)


func _reset_joystick() -> void:
	if _joy_base:
		_joy_base.modulate.a = JOY_IDLE_ALPHA
	if _joy_knob:
		var center_val := (JOY_DIAMETER - JOY_KNOB_SIZE) * 0.5
		_joy_knob.position = Vector2(center_val, center_val)
	move_changed.emit(Vector2.ZERO, false)
