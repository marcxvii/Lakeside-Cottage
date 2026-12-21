class_name HomeComputerUI
extends CanvasLayer

## Sitting-home computer: a light desktop-style app window over the 3D desk.
## All business data is prepared by main.gd and passed in; this layer only
## renders pages and forwards user intent (accept commission, open shop).

signal closed
signal accept_commission_requested(commission_id: String)
signal shop_requested

const INK := Color(0.16, 0.14, 0.12)
const MUTED := Color(0.45, 0.42, 0.38)
const PAPER := Color(0.98, 0.965, 0.94)
const CARD := Color(1.0, 0.995, 0.98)
const BORDER := Color(0.84, 0.81, 0.76)
const TILE_BLUE := Color(0.29, 0.50, 0.71)
const TILE_GREEN := Color(0.37, 0.56, 0.48)
const TILE_TAN := Color(0.69, 0.55, 0.37)
const TILE_PURPLE := Color(0.47, 0.47, 0.66)
const TILE_ROSE := Color(0.69, 0.48, 0.53)
const TILE_TEAL := Color(0.37, 0.54, 0.62)

var is_open: bool = false

var _dim: ColorRect
var _window: PanelContainer
var _clock_lbl: Label
var _nav_buttons: Dictionary = {}
var _pages: Dictionary = {}
var _comm_list: VBoxContainer
var _comm_detail_title_lbl: Label
var _comm_detail_lbl: Label
var _property_grid: GridContainer
var _finance_lbl: Label
var _portfolio_lbl: Label
var _portfolio_before: TextureRect
var _portfolio_after: TextureRect
var _mail_list: VBoxContainer
var _commissions: Array = []
var _photo_cache: Dictionary = {}
var _current_page: String = "home"


func _ready() -> void:
	name = "HomeComputerUI"
	layer = 11
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.03, 0.04, 0.42)
	_dim.visible = false
	add_child(_dim)

	_window = PanelContainer.new()
	_window.set_anchors_preset(Control.PRESET_CENTER)
	_window.custom_minimum_size = Vector2(920, 580)
	_window.clip_contents = true
	_window.add_theme_stylebox_override("panel", _panel_style(PAPER, BORDER, 18))
	_window.visible = false
	_dim.add_child(_window)
	# CenterContainer keeps the window centered at any window size.
	_dim.remove_child(_window)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.add_child(center)
	center.add_child(_window)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)
	_window.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)
	var title := Label.new()
	title.text = "Lakeside OS"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_clock_lbl = Label.new()
	_clock_lbl.add_theme_font_size_override("font_size", 14)
	_clock_lbl.add_theme_color_override("font_color", MUTED)
	header.add_child(_clock_lbl)
	var leave_btn := Button.new()
	leave_btn.text = "站起来离开"
	leave_btn.custom_minimum_size = Vector2(112, 34)
	leave_btn.add_theme_font_size_override("font_size", 14)
	_style_button(leave_btn, Color(0.16, 0.14, 0.12), INK, PAPER)
	leave_btn.pressed.connect(func() -> void: close())
	header.add_child(leave_btn)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	root.add_child(nav)
	var nav_defs: Array = [
		["home", "桌面"],
		["commissions", "装修委托"],
		["property", "房产交易"],
		["finance", "个人财务"],
		["portfolio", "装修作品"],
		["mail", "邮件"],
	]
	for def_v: Variant in nav_defs:
		var def: Array = def_v
		var page_id := str(def[0])
		var btn := Button.new()
		btn.text = str(def[1])
		btn.custom_minimum_size = Vector2(0, 34)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 14)
		var captured := page_id
		btn.pressed.connect(func() -> void: _show_page(captured))
		nav.add_child(btn)
		_nav_buttons[page_id] = btn

	var rule := HSeparator.new()
	root.add_child(rule)

	_build_home_page(root)
	_build_commissions_page(root)
	_build_property_page(root)
	_build_finance_page(root)
	_build_portfolio_page(root)
	_build_mail_page(root)


func _panel_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb


func _style_button(btn: Button, bg: Color, border: Color, font_color: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.10)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.10)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", normal.duplicate())
	btn.add_theme_stylebox_override("disabled", normal.duplicate())
	btn.add_theme_color_override("font_color", font_color)
	btn.add_theme_color_override("font_hover_color", font_color)
	btn.add_theme_color_override("font_disabled_color", MUTED)


func _section_title(parent: Container, text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", INK)
	parent.add_child(lbl)


func _make_page(root: VBoxContainer, page_id: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	page.visible = false
	root.add_child(page)
	_pages[page_id] = page
	return page


func _build_home_page(root: VBoxContainer) -> void:
	var page := _make_page(root, "home")
	_section_title(page, "欢迎回家")
	var sub := Label.new()
	sub.text = "在这里查看装修委托、浏览家具与房产，规划接下来的生活。"
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", MUTED)
	page.add_child(sub)
	var tiles := [
		["装修委托", "委托大厅与进度", TILE_BLUE, "commissions"],
		["房产交易", "理想中的下一间家", TILE_GREEN, "property"],
		["家居商城", "家具与装饰", TILE_TAN, "shop"],
		["个人财务", "余额与收入", TILE_PURPLE, "finance"],
		["装修作品", "翻新前后对比", TILE_ROSE, "portfolio"],
		["邮件", "收件箱与联络", TILE_TEAL, "mail"],
	]
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	page.add_child(grid)
	for tile_v: Variant in tiles:
		var tile: Array = tile_v
		var btn := Button.new()
		btn.text = "%s\n%s" % [str(tile[0]), str(tile[1])]
		btn.custom_minimum_size = Vector2(252, 108)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 17)
		_style_button(btn, tile[2], tile[2], Color.WHITE)
		var target := str(tile[3])
		if target == "shop":
			btn.pressed.connect(func() -> void: shop_requested.emit())
		else:
			btn.pressed.connect(func() -> void: _show_page(target))
		grid.add_child(btn)


func _build_commissions_page(root: VBoxContainer) -> void:
	var page := _make_page(root, "commissions")
	_section_title(page, "装修委托")
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	page.add_child(split)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_stretch_ratio = 1.15
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(list_scroll)
	_comm_list = VBoxContainer.new()
	_comm_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_comm_list.add_theme_constant_override("separation", 10)
	list_scroll.add_child(_comm_list)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 0.85
	detail_panel.add_theme_stylebox_override("panel", _panel_style(CARD, BORDER, 12))
	split.add_child(detail_panel)
	var detail_v := VBoxContainer.new()
	detail_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_v.add_theme_constant_override("separation", 8)
	detail_panel.add_child(detail_v)
	_comm_detail_title_lbl = Label.new()
	_comm_detail_title_lbl.text = "委托详情"
	_comm_detail_title_lbl.add_theme_font_size_override("font_size", 16)
	_comm_detail_title_lbl.add_theme_color_override("font_color", INK)
	detail_v.add_child(_comm_detail_title_lbl)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_v.add_child(detail_scroll)
	_comm_detail_lbl = Label.new()
	_comm_detail_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_comm_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_comm_detail_lbl.add_theme_font_size_override("font_size", 14)
	_comm_detail_lbl.add_theme_color_override("font_color", INK)
	detail_scroll.add_child(_comm_detail_lbl)


func _build_property_page(root: VBoxContainer) -> void:
	var page := _make_page(root, "property")
	_section_title(page, "房产交易")
	var sub := Label.new()
	sub.text = "先看房。攒够钱、时机合适了，再谈买下其中一间。"
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", MUTED)
	page.add_child(sub)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_property_grid = GridContainer.new()
	_property_grid.columns = 3
	_property_grid.add_theme_constant_override("h_separation", 12)
	_property_grid.add_theme_constant_override("v_separation", 12)
	_property_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_property_grid)


func _build_finance_page(root: VBoxContainer) -> void:
	var page := _make_page(root, "finance")
	_section_title(page, "个人财务")
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _panel_style(CARD, BORDER, 12))
	page.add_child(card)
	_finance_lbl = Label.new()
	_finance_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_finance_lbl.add_theme_font_size_override("font_size", 16)
	_finance_lbl.add_theme_color_override("font_color", INK)
	card.add_child(_finance_lbl)


func _build_portfolio_page(root: VBoxContainer) -> void:
	var page := _make_page(root, "portfolio")
	_section_title(page, "装修作品")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	for pair: Array in [["装修前", 0], ["装修后", 1]]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var cap := Label.new()
		cap.text = str(pair[0])
		cap.add_theme_font_size_override("font_size", 14)
		cap.add_theme_color_override("font_color", MUTED)
		col.add_child(cap)
		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(360, 204)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		col.add_child(tex)
		if int(pair[1]) == 0:
			_portfolio_before = tex
		else:
			_portfolio_after = tex
	_portfolio_lbl = Label.new()
	_portfolio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_portfolio_lbl.add_theme_font_size_override("font_size", 15)
	_portfolio_lbl.add_theme_color_override("font_color", INK)
	page.add_child(_portfolio_lbl)


func _build_mail_page(root: VBoxContainer) -> void:
	var page := _make_page(root, "mail")
	_section_title(page, "邮件")
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_mail_list = VBoxContainer.new()
	_mail_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mail_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_mail_list)


func _show_page(page_id: String) -> void:
	_current_page = page_id
	for key: String in _pages.keys():
		(_pages[key] as Control).visible = key == page_id
	for key: String in _nav_buttons.keys():
		var btn := _nav_buttons[key] as Button
		if key == page_id:
			_style_button(btn, TILE_GREEN, TILE_GREEN, Color.WHITE)
		else:
			_style_button(btn, Color(0.94, 0.92, 0.88), BORDER, INK)


func update_clock(clock_text: String) -> void:
	if _clock_lbl != null:
		_clock_lbl.text = clock_text


func open_computer(data: Dictionary) -> void:
	var vp := get_viewport().get_visible_rect().size
	var win_size := Vector2(minf(940.0, vp.x - 40.0), minf(600.0, vp.y - 40.0))
	_window.custom_minimum_size = win_size
	_window.size = win_size
	_clock_lbl.text = str(data.get("clock_text", ""))
	_fill_commissions(data.get("commissions", []), str(data.get("empty_commission_text", "")))
	_fill_properties(data.get("properties", []))
	_finance_lbl.text = str(data.get("finance_text", ""))
	_portfolio_lbl.text = str(data.get("portfolio_text", "完成第一单后，这里会留下对比照片。"))
	_fill_mail(data.get("mail_entries", []), str(data.get("mail_text", "还没有邮件")))
	var before_v: Variant = data.get("before_image", null)
	var after_v: Variant = data.get("after_image", null)
	_portfolio_before.texture = ImageTexture.create_from_image(before_v as Image) if before_v is Image else null
	_portfolio_after.texture = ImageTexture.create_from_image(after_v as Image) if after_v is Image else null
	_dim.visible = true
	_window.visible = true
	is_open = true
	move_child(_dim, -1)
	_show_page("home")


func refresh(data: Dictionary) -> void:
	if not is_open:
		return
	var page_id := _current_page
	open_computer(data)
	_show_page(page_id)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_dim.visible = false
	_window.visible = false
	closed.emit()


func _fill_commissions(entries_v: Variant, empty_hint: String = "") -> void:
	_commissions = entries_v if entries_v is Array else []
	_comm_detail_title_lbl.text = "委托详情"
	_comm_detail_lbl.text = ""
	for child in _comm_list.get_children():
		_comm_list.remove_child(child)
		child.queue_free()
	var idx := 0
	for entry_v: Variant in _commissions:
		if not entry_v is Dictionary:
			idx += 1
			continue
		var entry: Dictionary = entry_v
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_style(CARD, BORDER, 12))
		_comm_list.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		v.add_child(head)
		var title_lbl := Label.new()
		title_lbl.text = str(entry.get("title", "装修委托"))
		title_lbl.add_theme_font_size_override("font_size", 17)
		title_lbl.add_theme_color_override("font_color", INK)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title_lbl)
		var status_lbl := Label.new()
		status_lbl.text = str(entry.get("status_text", ""))
		status_lbl.add_theme_font_size_override("font_size", 13)
		status_lbl.add_theme_color_override("font_color", TILE_GREEN)
		head.add_child(status_lbl)
		var brief_lbl := Label.new()
		brief_lbl.text = str(entry.get("brief", ""))
		brief_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		brief_lbl.add_theme_font_size_override("font_size", 14)
		brief_lbl.add_theme_color_override("font_color", MUTED)
		v.add_child(brief_lbl)
		var meta_lbl := Label.new()
		meta_lbl.text = str(entry.get("meta_text", ""))
		meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta_lbl.add_theme_font_size_override("font_size", 14)
		meta_lbl.add_theme_color_override("font_color", INK)
		v.add_child(meta_lbl)
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 8)
		v.add_child(btn_row)
		var detail_btn := Button.new()
		detail_btn.text = "查看要求"
		detail_btn.custom_minimum_size = Vector2(104, 34)
		detail_btn.add_theme_font_size_override("font_size", 14)
		_style_button(detail_btn, Color(0.94, 0.92, 0.88), BORDER, INK)
		var captured_idx := idx
		detail_btn.pressed.connect(func() -> void: _show_commission_detail(captured_idx))
		btn_row.add_child(detail_btn)
		if bool(entry.get("can_accept", false)):
			var accept_btn := Button.new()
			accept_btn.text = "接下这单"
			accept_btn.custom_minimum_size = Vector2(114, 34)
			accept_btn.add_theme_font_size_override("font_size", 14)
			_style_button(accept_btn, TILE_GREEN, TILE_GREEN, Color.WHITE)
			var commission_id := str(entry.get("id", ""))
			accept_btn.pressed.connect(func() -> void: accept_commission_requested.emit(commission_id))
			btn_row.add_child(accept_btn)
		idx += 1
	if _commissions.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", _panel_style(CARD, BORDER, 12))
		_comm_list.add_child(empty_card)
		var empty := Label.new()
		empty.text = empty_hint if not empty_hint.is_empty() else "暂时还没有新的装修委托\n先把家里安顿好，回头老顾有活会联系你"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 14)
		empty.add_theme_color_override("font_color", MUTED)
		empty_card.add_child(empty)
		_comm_detail_title_lbl.text = "委托详情"
		_comm_detail_lbl.text = "有新委托时，在这里查看完整翻新清单与客户要求。"
	else:
		_show_commission_detail(0)


func _show_commission_detail(idx: int) -> void:
	if idx < 0 or idx >= _commissions.size():
		return
	var entry_v: Variant = _commissions[idx]
	if not entry_v is Dictionary:
		return
	var entry: Dictionary = entry_v
	_comm_detail_title_lbl.text = str(entry.get("title", "委托详情"))
	_comm_detail_lbl.text = str(entry.get("detail_text", ""))


func _fill_mail(entries_v: Variant, fallback_text: String) -> void:
	for child in _mail_list.get_children():
		_mail_list.remove_child(child)
		child.queue_free()
	var entries: Array = entries_v if entries_v is Array else []
	if entries.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", _panel_style(CARD, BORDER, 12))
		_mail_list.add_child(empty_card)
		var empty := Label.new()
		empty.text = fallback_text if not fallback_text.is_empty() else "收件箱里还没有邮件"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 14)
		empty.add_theme_color_override("font_color", MUTED)
		empty_card.add_child(empty)
		return
	for i in range(entries.size() - 1, -1, -1):
		var entry_v: Variant = entries[i]
		if not entry_v is Dictionary:
			continue
		var entry: Dictionary = entry_v
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_style(CARD, BORDER, 12))
		_mail_list.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)
		var from_lbl := Label.new()
		from_lbl.text = str(entry.get("from", "系统"))
		from_lbl.add_theme_font_size_override("font_size", 15)
		from_lbl.add_theme_color_override("font_color", TILE_GREEN)
		v.add_child(from_lbl)
		var body_lbl := Label.new()
		body_lbl.text = str(entry.get("text", ""))
		body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_lbl.add_theme_font_size_override("font_size", 14)
		body_lbl.add_theme_color_override("font_color", INK)
		v.add_child(body_lbl)


func _fill_properties(entries_v: Variant) -> void:
	for child in _property_grid.get_children():
		_property_grid.remove_child(child)
		child.queue_free()
	if not entries_v is Array:
		return
	for entry_v: Variant in entries_v:
		if not entry_v is Dictionary:
			continue
		var entry: Dictionary = entry_v
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_style(CARD, BORDER, 12))
		card.custom_minimum_size = Vector2(264, 0)
		_property_grid.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		card.add_child(v)
		var photo := TextureRect.new()
		photo.custom_minimum_size = Vector2(232, 126)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var photo_path := str(entry.get("photo_path", ""))
		if not photo_path.is_empty():
			photo.texture = _load_photo(photo_path)
		v.add_child(photo)
		var name_lbl := Label.new()
		name_lbl.text = str(entry.get("name", "住宅"))
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", INK)
		v.add_child(name_lbl)
		var desc_lbl := Label.new()
		desc_lbl.text = str(entry.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.custom_minimum_size = Vector2(232, 0)
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", MUTED)
		v.add_child(desc_lbl)
		var tags_lbl := Label.new()
		tags_lbl.text = str(entry.get("tags_text", ""))
		tags_lbl.add_theme_font_size_override("font_size", 13)
		tags_lbl.add_theme_color_override("font_color", MUTED)
		v.add_child(tags_lbl)
		var badge_lbl := Label.new()
		badge_lbl.text = str(entry.get("badge_text", "后续开放"))
		badge_lbl.add_theme_font_size_override("font_size", 13)
		badge_lbl.add_theme_color_override("font_color", TILE_TAN)
		v.add_child(badge_lbl)


func _load_photo(path: String) -> Texture2D:
	if _photo_cache.has(path):
		return _photo_cache[path] as Texture2D
	var res := load(path) as Texture2D
	if res != null:
		_photo_cache[path] = res
		return res
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		return null
	var tex := ImageTexture.create_from_image(img)
	_photo_cache[path] = tex
	return tex
