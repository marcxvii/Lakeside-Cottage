class_name Hud
extends CanvasLayer

signal start_clicked()
signal quit_clicked()
signal biome_selected(biome_id: String)
signal weather_selected(weather: String)
signal wish_submitted(wish_text: String)
signal wish_closed()
signal expansion_wished(exp_id: String)

var is_wish_open: bool = false

var _crosshair: ColorRect
var _prompt_panel: PanelContainer
var _prompt_key_label: Label
var _prompt_text_label: Label

var _status_dot: ColorRect
var _status_label: Label
var _inventory_box: HFlowContainer

var _quest_panel: PanelContainer
var _quest_label: Label
var _quest_title: Label
var _quest_flavor: Label
var _quest_reqs_box: VBoxContainer
var _quest_footer: Label

var _controls_panel: PanelContainer
var _placement_banner: PanelContainer
var _placement_label: Label
var _rest_banner: PanelContainer
var _rest_label: Label

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _start_overlay: ColorRect
var _biome_buttons: Dictionary = {}
var _weather_buttons: Dictionary = {}

var _wish_overlay: ColorRect
var _wish_input: LineEdit
var _wish_submit_btn: Button
var _wish_status_label: Label
var _expansion_buttons: Dictionary = {}


func _ready() -> void:
	name = "Hud"
	layer = 10
	_build_crosshair()
	_build_prompt()
	_build_status_and_inventory()
	_build_quest_card()
	_build_controls_hint()
	_build_placement_banner()
	_build_rest_banner()
	_build_toast()
	_build_start_overlay()
	_build_wish_modal()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func _make_glass_style(bg: Color, border: Color = Color(1.0, 1.0, 1.0, 0.16), radius: int = 12, pad_h: int = 14, pad_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _build_crosshair() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_crosshair = ColorRect.new()
	_crosshair.custom_minimum_size = Vector2(6, 6)
	_crosshair.color = Color(1.0, 1.0, 1.0, 0.78)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_crosshair)


func _build_prompt() -> void:
	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.11, 0.15, 0.78), Color(1.0, 0.82, 0.50, 0.45), 20, 14, 7)
	)
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_panel.offset_left = -180
	_prompt_panel.offset_right = 180
	_prompt_panel.offset_top = 34
	_prompt_panel.offset_bottom = 72
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_panel)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 8)
	_prompt_panel.add_child(hbox)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.95, 0.74, 0.40, 0.92), Color(1.0, 0.9, 0.65, 0.8), 6, 8, 2)
	)
	_prompt_key_label = Label.new()
	_prompt_key_label.text = "E"
	_prompt_key_label.add_theme_color_override("font_color", Color(0.12, 0.09, 0.05))
	_prompt_key_label.add_theme_font_size_override("font_size", 13)
	badge.add_child(_prompt_key_label)
	hbox.add_child(badge)

	_prompt_text_label = Label.new()
	_prompt_text_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	_prompt_text_label.add_theme_font_size_override("font_size", 14)
	hbox.add_child(_prompt_text_label)


func _build_status_and_inventory() -> void:
	var vbox := VBoxContainer.new()
	vbox.position = Vector2(20, 18)
	vbox.custom_minimum_size = Vector2(460, 0)
	vbox.add_theme_constant_override("separation", 8)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.11, 0.16, 0.68), Color(1.0, 1.0, 1.0, 0.16), 18, 14, 7)
	)
	vbox.add_child(pill)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	pill.add_child(hbox)

	_status_dot = ColorRect.new()
	_status_dot.custom_minimum_size = Vector2(10, 10)
	_status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_dot.color = Color(0.55, 0.84, 0.96)
	hbox.add_child(_status_dot)

	_status_label = Label.new()
	_status_label.text = "雪山溪畔 · 晴昼 10:30 · 飘雪 · 户外微风"
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	hbox.add_child(_status_label)

	_inventory_box = HFlowContainer.new()
	_inventory_box.custom_minimum_size = Vector2(460, 0)
	_inventory_box.add_theme_constant_override("h_separation", 6)
	_inventory_box.add_theme_constant_override("v_separation", 6)
	vbox.add_child(_inventory_box)


func _build_quest_card() -> void:
	_quest_panel = PanelContainer.new()
	_quest_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_quest_panel.offset_left = -336
	_quest_panel.offset_right = -20
	_quest_panel.offset_top = 18
	_quest_panel.offset_bottom = 260
	_quest_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.11, 0.16, 0.72), Color(1.0, 0.86, 0.62, 0.24), 14, 16, 14)
	)
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quest_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_quest_panel.add_child(vbox)

	_quest_label = Label.new()
	_quest_label.add_theme_font_size_override("font_size", 11)
	_quest_label.add_theme_color_override("font_color", Color(0.95, 0.76, 0.45))
	vbox.add_child(_quest_label)

	_quest_title = Label.new()
	_quest_title.add_theme_font_size_override("font_size", 17)
	_quest_title.add_theme_color_override("font_color", Color(0.98, 0.97, 0.95))
	_quest_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_quest_title)

	_quest_flavor = Label.new()
	_quest_flavor.add_theme_font_size_override("font_size", 12)
	_quest_flavor.add_theme_color_override("font_color", Color(0.82, 0.86, 0.90))
	_quest_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_quest_flavor)

	_quest_reqs_box = VBoxContainer.new()
	_quest_reqs_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_quest_reqs_box)

	_quest_footer = Label.new()
	_quest_footer.add_theme_font_size_override("font_size", 12)
	_quest_footer.add_theme_color_override("font_color", Color(0.94, 0.75, 0.45))
	_quest_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_quest_footer)


func _build_controls_hint() -> void:
	_controls_panel = PanelContainer.new()
	_controls_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_controls_panel.offset_left = 20
	_controls_panel.offset_right = 490
	_controls_panel.offset_top = -96
	_controls_panel.offset_bottom = -18
	_controls_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.07, 0.10, 0.14, 0.62), Color(1.0, 1.0, 1.0, 0.12), 12, 14, 10)
	)
	_controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_controls_panel)

	var lbl := Label.new()
	lbl.text = "[WASD] 移动 · [Shift] 疾走 · [E] 交互/坐下观景/风铃/篝火\n[T] 晴昼/星夜 · [R] 天气(晴/雨/雪/雾) · [B] 地形包 · [F2] 窗口置顶\n[Tab] AI 许愿与木屋扩建 · [F] 重摆家具 · [X] 拆解退料 · [Shift+Backspace] 重置"
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	_controls_panel.add_child(lbl)


func _build_placement_banner() -> void:
	_placement_banner = PanelContainer.new()
	_placement_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_placement_banner.offset_left = -280
	_placement_banner.offset_right = 280
	_placement_banner.offset_top = -76
	_placement_banner.offset_bottom = -34
	_placement_banner.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.10, 0.24, 0.17, 0.86), Color(0.45, 0.90, 0.60, 0.6), 18, 16, 8)
	)
	_placement_banner.visible = false
	add_child(_placement_banner)

	_placement_label = Label.new()
	_placement_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placement_label.add_theme_font_size_override("font_size", 14)
	_placement_label.add_theme_color_override("font_color", Color(0.92, 1.0, 0.94))
	_placement_banner.add_child(_placement_label)


func _build_rest_banner() -> void:
	_rest_banner = PanelContainer.new()
	_rest_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_rest_banner.offset_left = -290
	_rest_banner.offset_right = 290
	_rest_banner.offset_top = -70
	_rest_banner.offset_bottom = -28
	_rest_banner.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.09, 0.12, 0.16, 0.72), Color(0.96, 0.80, 0.50, 0.42), 18, 16, 8)
	)
	_rest_banner.visible = false
	_rest_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rest_banner)

	_rest_label = Label.new()
	_rest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rest_label.add_theme_font_size_override("font_size", 13)
	_rest_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	_rest_banner.add_child(_rest_label)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -260
	_toast_panel.offset_right = 260
	_toast_panel.offset_top = 24
	_toast_panel.offset_bottom = 66
	_toast_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.12, 0.14, 0.18, 0.88), Color(0.96, 0.78, 0.45, 0.55), 20, 18, 8)
	)
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.86))
	_toast_panel.add_child(_toast_label)


func _build_start_overlay() -> void:
	_start_overlay = ColorRect.new()
	_start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.color = Color(0.04, 0.07, 0.11, 0.54)
	add_child(_start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(740, 0)
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.11, 0.16, 0.88), Color(1.0, 0.88, 0.68, 0.28), 18, 28, 24)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "Lakeside Cottage · Godot 4"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.99, 0.95, 0.88))
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = "挑选一处心仪的隐居地形包与天气组合，亲手修好木屋与落地窗，关上门享受温暖静谧的自然时光。"
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color(0.84, 0.88, 0.92))
	vbox.add_child(desc)

	var biome_lbl := Label.new()
	biome_lbl.text = "选择初始地形包（实时预览背景）"
	biome_lbl.add_theme_font_size_override("font_size", 13)
	biome_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vbox.add_child(biome_lbl)

	var biome_row := HBoxContainer.new()
	biome_row.add_theme_constant_override("separation", 10)
	vbox.add_child(biome_row)

	for b in BiomeConfig.get_biome_list():
		var bid: String = b["id"]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 96)
		btn.text = "%s [%s]\n%s\n%s" % [b["name"], b["badge"], b["subtitle"], b["description"]]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func() -> void:
			highlight_biome(bid)
			biome_selected.emit(bid)
		)
		biome_row.add_child(btn)
		_biome_buttons[bid] = btn

	var weather_lbl := Label.new()
	weather_lbl.text = "搭配天气氛围"
	weather_lbl.add_theme_font_size_override("font_size", 13)
	weather_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vbox.add_child(weather_lbl)

	var weather_row := HBoxContainer.new()
	weather_row.add_theme_constant_override("separation", 10)
	vbox.add_child(weather_row)

	for w in BiomeConfig.WEATHER_ORDER:
		var wbtn := Button.new()
		wbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wbtn.custom_minimum_size = Vector2(0, 38)
		wbtn.text = BiomeConfig.get_weather_label(w)
		wbtn.add_theme_font_size_override("font_size", 14)
		wbtn.pressed.connect(func() -> void:
			highlight_weather(w)
			weather_selected.emit(w)
		)
		weather_row.add_child(wbtn)
		_weather_buttons[w] = wbtn

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	vbox.add_child(action_row)

	var enter_btn := Button.new()
	enter_btn.text = "进入第一人称视角"
	enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enter_btn.custom_minimum_size = Vector2(0, 48)
	enter_btn.add_theme_font_size_override("font_size", 16)
	enter_btn.add_theme_stylebox_override(
		"normal",
		_make_glass_style(Color(0.86, 0.62, 0.30, 0.95), Color(1.0, 0.88, 0.62, 0.8), 10, 16, 10)
	)
	enter_btn.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
	enter_btn.pressed.connect(func() -> void: start_clicked.emit())
	action_row.add_child(enter_btn)

	var quit_btn := Button.new()
	quit_btn.text = "退出游戏"
	quit_btn.custom_minimum_size = Vector2(130, 48)
	quit_btn.add_theme_font_size_override("font_size", 15)
	quit_btn.add_theme_stylebox_override(
		"normal",
		_make_glass_style(Color(0.20, 0.14, 0.15, 0.88), Color(0.95, 0.48, 0.48, 0.45), 10, 14, 10)
	)
	quit_btn.add_theme_color_override("font_color", Color(0.98, 0.82, 0.82))
	quit_btn.pressed.connect(func() -> void: quit_clicked.emit())
	action_row.add_child(quit_btn)


func _build_wish_modal() -> void:
	_wish_overlay = ColorRect.new()
	_wish_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wish_overlay.color = Color(0.04, 0.06, 0.10, 0.64)
	_wish_overlay.visible = false
	add_child(_wish_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wish_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.09, 0.12, 0.17, 0.92), Color(1.0, 0.84, 0.56, 0.36), 16, 24, 20)
	)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	var title := Label.new()
	title.text = "AI 许愿造物"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.99, 0.94, 0.84))
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "ESC / Tab 关闭"
	close_btn.pressed.connect(func() -> void: close_wish())
	header.add_child(close_btn)

	var desc := Label.new()
	desc.text = "写下任何想为湖畔木屋添置的家具或灯饰，系统会为你生成专属建造蓝图与拾荒清单。"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.84, 0.88, 0.92))
	vbox.add_child(desc)

	var form := HBoxContainer.new()
	form.add_theme_constant_override("separation", 8)
	vbox.add_child(form)

	_wish_input = LineEdit.new()
	_wish_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wish_input.max_length = 40
	_wish_input.placeholder_text = "例如：暖光落地灯、靠窗木摇椅、复古小壁炉..."
	_wish_input.text_submitted.connect(func(_t: String) -> void: _on_submit_wish())
	form.add_child(_wish_input)

	_wish_submit_btn = Button.new()
	_wish_submit_btn.text = "生成蓝图"
	_wish_submit_btn.custom_minimum_size = Vector2(108, 38)
	_wish_submit_btn.pressed.connect(func() -> void: _on_submit_wish())
	form.add_child(_wish_submit_btn)

	var presets_row := HFlowContainer.new()
	presets_row.add_theme_constant_override("h_separation", 8)
	presets_row.add_theme_constant_override("v_separation", 8)
	vbox.add_child(presets_row)

	for preset in ["暖光落地灯", "靠窗木摇椅", "复古石砌小壁炉", "湖景木书桌", "松木暖被单人床", "复古黑胶唱片机", "手作原木书架", "室内陶盆绿植", "手工编织暖绒地毯"]:
		var pbtn := Button.new()
		pbtn.text = preset
		pbtn.pressed.connect(func() -> void:
			_wish_input.text = preset
			_wish_input.grab_focus()
		)
		presets_row.add_child(pbtn)

	var exp_title := Label.new()
	exp_title.text = "木屋外部扩建（完工落地窗后解锁 · 一键生成扩建任务）"
	exp_title.add_theme_font_size_override("font_size", 13)
	exp_title.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vbox.add_child(exp_title)

	var exp_row := HBoxContainer.new()
	exp_row.add_theme_constant_override("separation", 8)
	vbox.add_child(exp_row)

	for exp_id: String in Cabin.EXPANSION_ORDER:
		var def: Dictionary = Cabin.EXPANSION_DEFS[exp_id]
		var ebtn := Button.new()
		ebtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ebtn.custom_minimum_size = Vector2(0, 42)
		ebtn.text = str(def["name"])
		ebtn.add_theme_font_size_override("font_size", 13)
		ebtn.pressed.connect(func() -> void:
			expansion_wished.emit(exp_id)
		)
		exp_row.add_child(ebtn)
		_expansion_buttons[exp_id] = ebtn

	_wish_status_label = Label.new()
	_wish_status_label.add_theme_font_size_override("font_size", 13)
	_wish_status_label.add_theme_color_override("font_color", Color(0.96, 0.80, 0.48))
	vbox.add_child(_wish_status_label)


func _on_submit_wish() -> void:
	var text := _wish_input.text.strip_edges()
	if text.is_empty():
		_wish_status_label.text = "请先输入你想制作的家具或装饰名称。"
		return
	_wish_submit_btn.disabled = true
	_wish_status_label.text = "正在构思蓝图与所需材料..."
	wish_submitted.emit(text)


func finish_wish_submission() -> void:
	_wish_submit_btn.disabled = false
	_wish_input.text = ""
	_wish_status_label.text = ""
	close_wish()


func open_wish() -> void:
	is_wish_open = true
	_wish_overlay.visible = true
	_wish_status_label.text = ""
	_wish_submit_btn.disabled = false
	_wish_input.grab_focus()


func close_wish() -> void:
	if not is_wish_open:
		return
	is_wish_open = false
	_wish_overlay.visible = false
	wish_closed.emit()


func set_start_overlay_visible(visible_state: bool) -> void:
	_start_overlay.visible = visible_state


func highlight_biome(biome_id: String) -> void:
	for bid in _biome_buttons:
		var btn: Button = _biome_buttons[bid]
		var selected: bool = bid == biome_id
		btn.add_theme_stylebox_override(
			"normal",
			_make_glass_style(
				Color(0.24, 0.34, 0.46, 0.92) if selected else Color(0.11, 0.15, 0.21, 0.78),
				Color(0.96, 0.76, 0.42, 0.95) if selected else Color(1.0, 1.0, 1.0, 0.16),
				10, 12, 10
			)
		)


func highlight_weather(weather: String) -> void:
	for w in _weather_buttons:
		var btn: Button = _weather_buttons[w]
		var selected: bool = w == weather
		btn.add_theme_stylebox_override(
			"normal",
			_make_glass_style(
				Color(0.24, 0.34, 0.46, 0.92) if selected else Color(0.11, 0.15, 0.21, 0.78),
				Color(0.96, 0.76, 0.42, 0.95) if selected else Color(1.0, 1.0, 1.0, 0.16),
				10, 12, 6
			)
		)


func set_prompt(key_label: String, text: String = "") -> void:
	if key_label.is_empty() or text.is_empty():
		_prompt_panel.visible = false
		_crosshair.color = Color(1.0, 1.0, 1.0, 0.78)
		return
	_prompt_key_label.text = key_label
	_prompt_text_label.text = text
	_prompt_panel.visible = true
	_crosshair.color = Color(1.0, 0.82, 0.45, 0.98)


func set_placement_mode(active: bool, item_name: String = "") -> void:
	_placement_banner.visible = active
	if active:
		_placement_label.text = "正在摆放「%s」：Q / E 旋转 45° · 左键 确认 · 右键 取消" % item_name


func set_rest_mode(resting: bool, label: String = "") -> void:
	_rest_banner.visible = resting
	_crosshair.visible = not resting
	if resting:
		_rest_label.text = "正在「%s」观景听风 · 移动鼠标环顾 · [E] / [Space] / [WASD] 起身" % label
		_quest_panel.modulate.a = 0.16
		_controls_panel.modulate.a = 0.14
	else:
		_quest_panel.modulate.a = 1.0
		_controls_panel.modulate.a = 1.0


func update_expansions_ui(expansions: Dictionary, cabin_stage: int) -> void:
	for exp_id: String in _expansion_buttons:
		var btn: Button = _expansion_buttons[exp_id]
		var def: Dictionary = Cabin.EXPANSION_DEFS[exp_id]
		var built := bool(expansions.get(exp_id, false))
		if built:
			btn.text = "✓ %s（已建成）" % str(def["name"])
			btn.disabled = true
		elif cabin_stage < 2:
			btn.text = "%s（需先装落地窗）" % str(def["name"])
			btn.disabled = true
		else:
			btn.text = "+ 扩建：%s" % str(def["name"])
			btn.disabled = false


func update_status(time_weather_label: String, sheltered: bool) -> void:
	var shelter_tag := "屋内暖光庇护" if sheltered else "户外微风"
	_status_label.text = "%s · %s" % [time_weather_label, shelter_tag]
	_status_dot.color = Color(1.0, 0.76, 0.38) if sheltered else Color(0.55, 0.84, 0.96)


func update_inventory(inv: Dictionary) -> void:
	for child in _inventory_box.get_children():
		child.queue_free()

	var any := false
	for id in CraftApi.MATERIAL_IDS:
		var count := int(inv.get(id, 0))
		if count > 0:
			any = true
			_add_inv_chip("%s ×%d" % [CraftApi.get_material_name(id), count])

	if not any:
		_add_inv_chip("背包空空如也 · 去周边光圈拾荒")


func _add_inv_chip(text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.11, 0.16, 0.66), Color(1.0, 1.0, 1.0, 0.14), 10, 10, 4)
	)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
	p.add_child(lbl)
	_inventory_box.add_child(p)


func update_quest(view: Dictionary) -> void:
	_quest_label.text = str(view.get("label", ""))
	_quest_title.text = str(view.get("title", ""))
	_quest_flavor.text = str(view.get("flavor", ""))

	for child in _quest_reqs_box.get_children():
		child.queue_free()

	var reqs: Array = view.get("requirements", [])
	for r in reqs:
		var cur := int(r.get("current", 0))
		var req := int(r.get("required", 1))
		var done := cur >= req
		var mat_name := CraftApi.get_material_name(str(r.get("materialId", "")))
		var hint := str(r.get("hint", ""))

		var row := HBoxContainer.new()
		var left := Label.new()
		left.text = "%s (%s)" % [mat_name, hint]
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_theme_font_size_override("font_size", 12)
		left.add_theme_color_override("font_color", Color(0.55, 0.92, 0.65) if done else Color(0.92, 0.93, 0.95))
		row.add_child(left)

		var right := Label.new()
		right.text = "%d / %d" % [mini(cur, req), req]
		right.add_theme_font_size_override("font_size", 12)
		right.add_theme_color_override("font_color", Color(0.55, 0.92, 0.65) if done else Color(0.98, 0.84, 0.55))
		row.add_child(right)
		_quest_reqs_box.add_child(row)

	var footer := str(view.get("footerNote", ""))
	_quest_footer.text = footer
	_quest_footer.visible = not footer.is_empty()


func show_toast(message: String) -> void:
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = 2.8
