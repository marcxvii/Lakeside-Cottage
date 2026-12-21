class_name Hud
extends CanvasLayer

signal start_clicked()
signal showcase_clicked()
signal quit_clicked()
signal new_journey_clicked()
signal biome_selected(biome_id: String)
signal weather_selected(weather: String)
signal festival_selected(festival_id: String)
signal quality_selected(preset_id: String)
signal comfort_changed(comfort: Dictionary)
signal keybindings_changed()
signal wish_closed()
signal expansion_wished(exp_id: String)
signal catalog_item_selected(item_id: String)
signal my_wish_selected(wish_id: String)
signal blueprint_code_imported(code: String)
signal surface_style_selected(kind: String, style_id: String)
signal furnish_requested()
signal house_style_selected(style_id: String)
signal onboarding_preview_biome(biome_id: String)
signal onboarding_preview_weather(weather: String)
signal onboarding_preview_festival(festival_id: String)
signal onboarding_completed(profile: Dictionary)
signal mode_selected(mode: String)
signal story_switch_to_decorate_clicked()
signal story_keep_playing_clicked()
signal tool_selected(tool_id: String)
signal backpack_closed()
signal mailbox_claim_clicked()
signal mailbox_closed()
signal site_anchor_selected(index: int)
signal site_confirm_aerial_clicked()
signal site_switch_walk_clicked()
signal site_switch_aerial_clicked()
signal cabin_edit_requested()
signal cabin_edit_rotate_left()
signal cabin_edit_rotate_right()
signal cabin_edit_confirm()
signal cabin_edit_cancel()
signal update_action_clicked()
signal open_website_clicked()
signal help_closed()
signal reading_closed()
signal radio_channel_selected(channel_id: String)
signal radio_closed()
signal phone_closed()
signal phone_call_accepted()
signal phone_call_declined()
signal phone_call_next()
signal phone_shop_requested()
signal visitor_trade_clicked()
signal visitor_closed()
signal delivery_summary_closed()
signal intro_advance_requested()

const TEXT_WHITE := Color(0.957, 0.945, 0.902)
const TEXT_BRIGHT := Color(0.80, 0.835, 0.84)
const TEXT_GOLD := Color(0.94, 0.77, 0.52)
const TEXT_MINT := Color(0.66, 0.82, 0.74)
const TEXT_DARK := Color(0.045, 0.05, 0.05)
const HUD_MIST := Color(0.66, 0.71, 0.73)
const HUD_LINE := Color(1.0, 1.0, 1.0, 0.13)

var is_wish_open: bool = false
var is_onboarding_open: bool = false
var is_story_complete_open: bool = false
var is_backpack_open: bool = false
var is_mailbox_open: bool = false
var is_help_open: bool = false
var is_reading_open: bool = false
var is_radio_open: bool = false
var is_phone_open: bool = false
var is_call_dialog_open: bool = false
var is_intro_active: bool = false
var _computer_overlay_active: bool = false
var _quest_suppressed: bool = false
var is_visitor_open: bool = false
var is_delivery_summary_open: bool = false
var shop_mode: bool = false
var current_funds: int = 0
var current_tool_id: String = "axe"
var _is_touch_ui: bool = false
var game_mode: String = "story"
var story_completed: bool = false
var cabin_title: String = ""
var current_house_style: String = "classic_log"
var current_festival: String = "none"

var _crosshair: ColorRect
var _crosshair_ring: Panel
var _prompt_panel: PanelContainer
var _clean_meter_panel: PanelContainer
var _clean_meter_label: Label
var _clean_meter_fill: ColorRect
var _clean_meter_back: ColorRect
var _prompt_key_label: Label
var _prompt_text_label: Label

var _status_root: VBoxContainer
var _status_time_lbl: Label
var _status_period_lbl: Label
var _status_place_lbl: Label
var _status_weather_lbl: Label
var _status_shelter_lbl: Label
var _status_light_lbl: Label
var _status_funds_lbl: Label
var _delivery_overlay: ColorRect
var _delivery_title_lbl: Label
var _delivery_before_tex: TextureRect
var _delivery_after_tex: TextureRect
var _delivery_comment_lbl: Label
var _delivery_payout_lbl: Label
var _delivery_close_btn: Button
var _cozy_pill: Control
var _cozy_badge_label: Label
var _inventory_box: HFlowContainer

var _quest_panel: PanelContainer
var _quest_label: Label
var _quest_title: Label
var _quest_flavor: Label
var _quest_rule: ColorRect
var _quest_reqs_box: VBoxContainer
var _quest_footer: Label
var _guide_lbl: Label
var _quest_toggle_btn: Button
var _quest_collapsed: bool = false

var _controls_panel: PanelContainer
var _top_scrim: TextureRect
var _bottom_scrim: TextureRect
var _help_overlay: ColorRect
var _help_card: PanelContainer
var _help_scroll: ScrollContainer
var _help_right_col: PanelContainer
var _placement_banner: PanelContainer
var _placement_label: Label
var _placement_status_label: Label
var _placement_valid_style: StyleBoxFlat
var _placement_invalid_style: StyleBoxFlat
var _placement_item_name: String = ""
var _placement_dye_name: String = ""
var _placement_is_valid: bool = true
var _placement_reason: String = ""
var _placement_angle_deg: int = 0
var _rest_banner: PanelContainer
var _rest_label: Label

var _toast_panel: PanelContainer
var _photo_banner: PanelContainer
var _photo_label: Label
var is_photo_mode: bool = false
var _cached_cozy_summary: Dictionary = {}
var _cached_journal_stats: Dictionary = {}
var _cached_placed_items: Array = []
var _toast_label: Label
var _toast_timer: float = 0.0

var _chapter_banner: PanelContainer
var _chapter_title_lbl: Label
var _chapter_note_lbl: Label
var _chapter_timer: float = 0.0

var _start_overlay: ColorRect
var _start_card: PanelContainer
var _biome_grid: GridContainer
var _start_title_lbl: Label
var _start_desc_lbl: Label
var _update_status_lbl: Label
var _update_action_btn: Button
var _biome_buttons: Dictionary = {}
var _weather_buttons: Dictionary = {}
var _festival_buttons: Dictionary = {}
var _mode_buttons: Dictionary = {}
var _quality_buttons: Dictionary = {}
var _comfort_motion_buttons: Dictionary = {}
var _comfort_sensitivity_slider: HSlider
var _comfort_sensitivity_lbl: Label
var _comfort_invert_btn: Button
var _comfort_hands_btn: Button
var _comfort_motion: String = "full"
var _comfort_sensitivity: float = 1.0
var _comfort_invert_y: bool = false
var _comfort_show_hands: bool = true
var _comfort_syncing: bool = false
var _keybind_buttons: Dictionary = {}
var _keybind_capture_action: String = ""
var _keybind_status_lbl: Label

var _firstday_panel: PanelContainer
var _firstday_step_lbl: Label
var _firstday_steps_box: VBoxContainer
var _firstday_active: bool = false
var _firstday_mode: String = "story"
var _firstday_step: int = 0
var _firstday_user_collapsed: bool = true
var _firstday_compact: bool = false
var _firstday_line_panel: PanelContainer
var _firstday_line_lbl: Label
var _firstday_idle: float = 0.0
var _firstday_line_shown: bool = false
var _firstday_line_alpha: float = 0.0
var _firstday_line_fading_out: bool = false
var _firstday_line_cache: String = ""
var _firstday_line_key: String = ""

var _guide_dot: Panel
var _guide_dot_lbl: Label
var _guide_dot_style: StyleBoxFlat
var _guide_dot_target: Vector3 = Vector3.ZERO
var _onb_begin_btn: Button
var _onb_skip_btn: Button
var _guide_dot_near: bool = false
var _starter_dot_active: bool = false
var _starter_recommendations: Array = []
var _hud_elapsed: float = 0.0

var _wish_overlay: ColorRect
var _wish_panel: PanelContainer
var _wish_scroll: ScrollContainer
var _wish_title_lbl: Label
var _wish_desc_lbl: Label
var _wish_tab_row: HFlowContainer
var _wish_status_label: Label
var _wish_import_box: PanelContainer
var _wish_import_input: LineEdit
var pressed_flower_available := false
var tracked_flower_id := ""
var _catalog_tab_buttons: Dictionary = {}
var _catalog_grid: GridContainer
var _active_catalog_tab: String = "houses"
var _my_wishes: Array = []
var _cached_wall_surface: String = "default"
var _cached_floor_surface: String = "default"
var _cached_expansions: Dictionary = {}
var _cached_cabin_stage: int = 0
var _cached_story_chapters: Array = []
var _cached_story_chapter_idx: int = 0

var _onboarding_overlay: ColorRect
var _onb_card: PanelContainer
var _onb_step_lbl: Label
var _onb_question_lbl: Label
var _onb_subtitle_lbl: Label
var _onb_options_grid: GridContainer
var _onb_sub_section: VBoxContainer
var _onb_sub_title_lbl: Label
var _onb_sub_grid: GridContainer
var _onb_sub_hint_lbl: Label
var _onb_back_btn: Button
var _onb_next_btn: Button
var _onb_questions: Array[Dictionary] = []
var _onb_step: int = 0
var _onb_answers: Dictionary = {}
var _onb_weather_touched: bool = false

var _story_complete_overlay: ColorRect
var _story_complete_card: PanelContainer
var _story_complete_title_lbl: Label
var _story_complete_desc_lbl: Label

var _hotbar_panel: PanelContainer
var _hotbar_buttons: Dictionary = {}
var _hotbar_bag_btn: Button

var _backpack_overlay: ColorRect
var _backpack_card: PanelContainer
var _backpack_grid: GridContainer
var _backpack_detail_icon: TextureRect
var _backpack_detail_title: Label
var _backpack_detail_sub: Label
var _backpack_detail_desc: Label
var _backpack_selected_id: String = "axe"
var _cached_inventory: Dictionary = {}
var _cached_relics: Array = []

var _mailbox_overlay: ColorRect
var _mailbox_card: PanelContainer
var _mailbox_sender_lbl: Label
var _mailbox_title_lbl: Label
var _mailbox_body_lbl: Label
var _mailbox_goal_lbl: Label
var _mailbox_reward_lbl: Label
var _mailbox_clue_panel: PanelContainer
var _mailbox_clue_lbl: Label
var _mailbox_claim_btn: Button

var _night_note: Label

var _reading_overlay: ColorRect
var _reading_kicker_lbl: Label
var _reading_title_lbl: Label
var _reading_body_lbl: Label
var _reading_footer_lbl: Label
var _reading_close_btn: Button

var _radio_overlay: ColorRect
var _radio_now_lbl: Label
var _radio_list: VBoxContainer
var _radio_stop_btn: Button

var _visitor_overlay: ColorRect
var _visitor_kicker_lbl: Label
var _visitor_title_lbl: Label
var _visitor_body_lbl: Label
var _visitor_offer_lbl: Label
var _visitor_trade_btn: Button
var _visitor_leave_btn: Button

var _radio_caption_panel: PanelContainer
var _radio_caption_lbl: Label

var _phone_panel: PanelContainer
var _phone_caller_lbl: Label
var _phone_call_status_lbl: Label
var _phone_accept_btn: Button
var _phone_decline_btn: Button
var _phone_call_box: VBoxContainer
var _phone_sms_list: VBoxContainer
var _phone_commission_lbl: Label
var _phone_wallet_lbl: Label
var _phone_before_tex: TextureRect
var _phone_after_tex: TextureRect
var _phone_incoming_panel: PanelContainer
var _phone_incoming_lbl: Label
var _phone_incoming_hint_lbl: Label
var _phone_banner_pending: bool = false
var _controls_help_lbl: Label
var _controls_f3_group: Array[Control] = []
var _hotbar_divider: ColorRect

var _call_dialog_panel: PanelContainer
var _call_dialog_speaker_lbl: Label
var _call_dialog_line_lbl: Label
var _call_dialog_hint_lbl: Label
var _call_dialog_next_btn: Button
var _call_dialog_hangup_btn: Button

var _intro_overlay: Control
var _intro_title_lbl: Label
var _intro_line_lbl: Label
var _intro_hint_lbl: Label

var _monologue_panel: PanelContainer
var _monologue_lbl: Label
var _monologue_timer: float = 0.0

var _site_aerial_dock: PanelContainer
var _site_buttons_row: HBoxContainer
var _site_walk_banner: PanelContainer
var _site_walk_label: Label
var _cabin_edit_dock: PanelContainer
var _cabin_edit_status_lbl: Label
var _cabin_edit_confirm_btn: Button


func _ready() -> void:
	name = "Hud"
	layer = 10
	_build_atmosphere()
	_build_crosshair()
	_build_prompt()
	_build_status_and_inventory()
	_build_quest_card()
	_build_controls_hint()
	_build_first_day_guide()
	_build_first_day_line()
	_build_guide_dot()
	_build_placement_banner()
	_build_rest_banner()
	_build_photo_banner()
	_build_toast()
	_build_chapter_banner()
	_build_site_select_ui()
	_build_cabin_edit_ui()
	_build_start_overlay()
	_build_wish_modal()
	_build_onboarding_overlay()
	_build_story_complete_overlay()
	_build_tool_hotbar()
	_build_backpack_modal()
	_build_mailbox_modal()
	_build_reading_modal()
	_build_radio_modal()
	_build_visitor_modal()
	_build_delivery_summary_modal()
	_build_radio_caption()
	_build_phone_panel()
	_build_call_dialog()
	_build_intro_overlay()
	_build_monologue_panel()
	_build_help_overlay()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_update_responsive_layout()


func _style_action_button(btn: Button, bg: Color, border: Color, text_col: Color = TEXT_WHITE, radius: int = 9, pad_h: int = 12, pad_v: int = 6) -> void:
	var normal_sb := _make_glass_style(bg, border, radius, pad_h, pad_v)
	var hover_sb := _make_glass_style(bg.lightened(0.08), border.lightened(0.15), radius, pad_h, pad_v)
	var pressed_sb := _make_glass_style(bg.darkened(0.08), border, radius, pad_h, pad_v)
	var disabled_sb := _make_glass_style(Color(0.10, 0.13, 0.18, 0.65), Color(1.0, 1.0, 1.0, 0.12), radius, pad_h, pad_v)
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", normal_sb.duplicate())
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_focus_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.76, 0.80, 0.86))


func _process(delta: float) -> void:
	_hud_elapsed += delta
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
	if _chapter_timer > 0.0:
		_chapter_timer -= delta
		if _chapter_timer <= 0.0:
			_chapter_banner.visible = false
	if _monologue_timer > 0.0:
		_monologue_timer -= delta
		if _monologue_timer <= 0.0 and _monologue_panel != null:
			_monologue_panel.visible = false
	_tick_first_day_line(delta)
	_tick_guide_dot(delta)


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


func _apply_choice_button_style(btn: Button, selected: bool, pad_h: int = 14, pad_v: int = 10) -> void:
	var normal_sb := StyleBoxFlat.new()
	var hover_sb := StyleBoxFlat.new()
	var pressed_sb := StyleBoxFlat.new()
	var focus_sb := StyleBoxFlat.new()

	if selected:
		normal_sb.bg_color = Color(0.24, 0.30, 0.40, 0.96)
		normal_sb.border_color = Color(0.98, 0.78, 0.40, 1.0)
		normal_sb.set_border_width_all(2)
		normal_sb.border_width_left = 5
		hover_sb.bg_color = Color(0.28, 0.35, 0.46, 0.98)
		hover_sb.border_color = Color(1.0, 0.85, 0.50, 1.0)
		hover_sb.set_border_width_all(2)
		hover_sb.border_width_left = 5
		pressed_sb.bg_color = Color(0.21, 0.27, 0.36, 0.98)
		pressed_sb.border_color = Color(1.0, 0.85, 0.50, 1.0)
		pressed_sb.set_border_width_all(2)
		pressed_sb.border_width_left = 5
		btn.add_theme_color_override("font_color", TEXT_WHITE)
		btn.add_theme_color_override("font_hover_color", TEXT_WHITE)
		btn.add_theme_color_override("font_pressed_color", TEXT_WHITE)
		btn.add_theme_color_override("font_focus_color", TEXT_WHITE)
	else:
		normal_sb.bg_color = Color(0.11, 0.15, 0.22, 0.88)
		normal_sb.border_color = Color(1.0, 1.0, 1.0, 0.22)
		normal_sb.set_border_width_all(1)
		hover_sb.bg_color = Color(0.16, 0.22, 0.31, 0.95)
		hover_sb.border_color = Color(0.98, 0.82, 0.52, 0.68)
		hover_sb.set_border_width_all(1)
		pressed_sb.bg_color = Color(0.20, 0.26, 0.36, 0.98)
		pressed_sb.border_color = Color(0.98, 0.82, 0.48, 0.90)
		pressed_sb.set_border_width_all(1)
		btn.add_theme_color_override("font_color", TEXT_BRIGHT)
		btn.add_theme_color_override("font_hover_color", TEXT_WHITE)
		btn.add_theme_color_override("font_pressed_color", TEXT_WHITE)
		btn.add_theme_color_override("font_focus_color", TEXT_WHITE)

	for sb: StyleBoxFlat in [normal_sb, hover_sb, pressed_sb]:
		sb.set_corner_radius_all(11)
		sb.content_margin_left = pad_h
		sb.content_margin_right = pad_h
		sb.content_margin_top = pad_v
		sb.content_margin_bottom = pad_v

	focus_sb = normal_sb.duplicate()
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)


func _build_atmosphere() -> void:
	# Whisper-soft readability scrims instead of opaque mobile-style capsules.
	var top_grad := Gradient.new()
	top_grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	top_grad.colors = PackedColorArray([
		Color(0.006, 0.012, 0.020, 0.72),
		Color(0.006, 0.012, 0.020, 0.26),
		Color(0.006, 0.012, 0.020, 0.0),
	])
	var top_tex := GradientTexture2D.new()
	top_tex.gradient = top_grad
	top_tex.width = 8
	top_tex.height = 192
	top_tex.fill_from = Vector2(0.0, 0.0)
	top_tex.fill_to = Vector2(0.0, 1.0)
	_top_scrim = TextureRect.new()
	_top_scrim.texture = top_tex
	_top_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_top_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_top_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_scrim.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_scrim.offset_left = 0.0
	_top_scrim.offset_right = 0.0
	_top_scrim.offset_top = 0.0
	_top_scrim.offset_bottom = 216.0
	add_child(_top_scrim)

	var bottom_grad := Gradient.new()
	bottom_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	bottom_grad.colors = PackedColorArray([
		Color(0.006, 0.012, 0.020, 0.68),
		Color(0.006, 0.012, 0.020, 0.20),
		Color(0.006, 0.012, 0.020, 0.0),
	])
	var bottom_tex := GradientTexture2D.new()
	bottom_tex.gradient = bottom_grad
	bottom_tex.width = 8
	bottom_tex.height = 192
	bottom_tex.fill_from = Vector2(0.0, 1.0)
	bottom_tex.fill_to = Vector2(0.0, 0.0)
	_bottom_scrim = TextureRect.new()
	_bottom_scrim.texture = bottom_tex
	_bottom_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bottom_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_bottom_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_scrim.offset_left = 0.0
	_bottom_scrim.offset_right = 0.0
	_bottom_scrim.offset_top = -216.0
	_bottom_scrim.offset_bottom = 0.0
	add_child(_bottom_scrim)


func _hud_label(text_value: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_value
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.38))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.add_theme_constant_override("shadow_outline_size", 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _make_keycap(key_text: String, font_size: int = 11, accent: bool = false) -> PanelContainer:
	var cap := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.004, 0.010, 0.018, 0.66)
	sb.border_color = Color(0.94, 0.77, 0.52, 0.58) if accent else Color(1.0, 1.0, 1.0, 0.24)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 7.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	cap.add_theme_stylebox_override("panel", sb)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lbl := Label.new()
	lbl.text = key_text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", TEXT_GOLD if accent else TEXT_WHITE)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_child(lbl)
	return cap


func _make_hud_panel_style(bg: Color, accent: Color, pad_h: int = 16, pad_v: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = accent
	sb.border_width_left = 2
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = 0
	sb.set_corner_radius_all(2)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0.0, 4.0)
	return sb


func _make_hud_rule(color: Color = HUD_LINE) -> ColorRect:
	var rule := ColorRect.new()
	rule.color = color
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


func _build_crosshair() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(22.0, 22.0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(holder)

	_crosshair_ring = Panel.new()
	_crosshair_ring.position = Vector2(1.0, 1.0)
	_crosshair_ring.size = Vector2(20.0, 20.0)
	_crosshair_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_sb := StyleBoxFlat.new()
	ring_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	ring_sb.border_color = Color(1.0, 1.0, 1.0, 0.30)
	ring_sb.set_border_width_all(1)
	ring_sb.set_corner_radius_all(10)
	_crosshair_ring.add_theme_stylebox_override("panel", ring_sb)
	_crosshair_ring.visible = false
	holder.add_child(_crosshair_ring)

	_crosshair = ColorRect.new()
	_crosshair.position = Vector2(9.5, 9.5)
	_crosshair.size = Vector2(3.0, 3.0)
	_crosshair.color = Color(0.957, 0.945, 0.902, 0.82)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_crosshair)


func _build_prompt() -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	holder.offset_left = -430.0
	holder.offset_right = 430.0
	holder.offset_top = -132.0
	holder.offset_bottom = -84.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)

	# Minimal cleaning meter shown only while mopping / carrying trash.
	_clean_meter_panel = PanelContainer.new()
	_clean_meter_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_clean_meter_panel.offset_left = -150.0
	_clean_meter_panel.offset_right = 150.0
	_clean_meter_panel.offset_top = -180.0
	_clean_meter_panel.offset_bottom = -146.0
	_clean_meter_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.010, 0.018, 0.028, 0.78), Color(1.0, 1.0, 1.0, 0.10), 8, 10, 5)
	)
	_clean_meter_panel.visible = false
	_clean_meter_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clean_meter_panel)
	var meter_v := VBoxContainer.new()
	meter_v.add_theme_constant_override("separation", 4)
	meter_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clean_meter_panel.add_child(meter_v)
	_clean_meter_label = _hud_label("", 11, TEXT_WHITE)
	_clean_meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meter_v.add_child(_clean_meter_label)
	var meter_bar := Control.new()
	meter_bar.custom_minimum_size = Vector2(260.0, 6.0)
	meter_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter_v.add_child(meter_bar)
	_clean_meter_back = ColorRect.new()
	_clean_meter_back.color = Color(1.0, 1.0, 1.0, 0.16)
	_clean_meter_back.position = Vector2(0.0, 0.0)
	_clean_meter_back.size = Vector2(260.0, 6.0)
	_clean_meter_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter_bar.add_child(_clean_meter_back)
	_clean_meter_fill = ColorRect.new()
	_clean_meter_fill.color = Color(0.94, 0.77, 0.52, 0.96)
	_clean_meter_fill.position = Vector2(0.0, 0.0)
	_clean_meter_fill.size = Vector2(0.0, 6.0)
	_clean_meter_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter_bar.add_child(_clean_meter_fill)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.010, 0.018, 0.028, 0.74), Color(1.0, 1.0, 1.0, 0.10), 2, 13, 7)
	)
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_prompt_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(hbox)

	var accent := ColorRect.new()
	accent.custom_minimum_size = Vector2(2.0, 16.0)
	accent.color = TEXT_GOLD
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(accent)

	var badge := _make_keycap("E", 11, true)
	_prompt_key_label = badge.get_child(0) as Label
	hbox.add_child(badge)

	_prompt_text_label = _hud_label("", 13, TEXT_WHITE)
	_prompt_text_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(_prompt_text_label)


func _build_status_and_inventory() -> void:
	_status_root = VBoxContainer.new()
	_status_root.position = Vector2(28.0, 20.0)
	_status_root.custom_minimum_size = Vector2(390.0, 0.0)
	_status_root.add_theme_constant_override("separation", 2)
	_status_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_root)

	var primary := HBoxContainer.new()
	primary.add_theme_constant_override("separation", 11)
	primary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_root.add_child(primary)

	_status_time_lbl = _hud_label("--:--", 30, TEXT_WHITE)
	primary.add_child(_status_time_lbl)

	var meta := VBoxContainer.new()
	meta.add_theme_constant_override("separation", 0)
	meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	primary.add_child(meta)

	_status_period_lbl = _hud_label("星夜", 11, TEXT_GOLD)
	meta.add_child(_status_period_lbl)

	_status_place_lbl = _hud_label("雨夜老城", 12, TEXT_BRIGHT)
	meta.add_child(_status_place_lbl)

	var detail := HBoxContainer.new()
	detail.add_theme_constant_override("separation", 7)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_root.add_child(detail)

	var tick := ColorRect.new()
	tick.custom_minimum_size = Vector2(20.0, 1.0)
	tick.color = TEXT_GOLD
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(tick)

	_status_weather_lbl = _hud_label("细雨", 11, TEXT_BRIGHT)
	detail.add_child(_status_weather_lbl)

	_status_shelter_lbl = _hud_label("户外微风", 11, TEXT_MINT)
	detail.add_child(_status_shelter_lbl)

	_status_light_lbl = _hud_label("", 10, Color(0.78, 0.83, 0.84, 0.86))
	_status_light_lbl.visible = false
	_status_root.add_child(_status_light_lbl)

	_status_funds_lbl = _hud_label("", 13, TEXT_GOLD)
	_status_funds_lbl.visible = false
	_status_root.add_child(_status_funds_lbl)

	_cozy_pill = HBoxContainer.new()
	_cozy_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_cozy_pill.add_theme_constant_override("separation", 7)
	_cozy_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_root.add_child(_cozy_pill)

	var cozy_mark := ColorRect.new()
	cozy_mark.custom_minimum_size = Vector2(3.0, 11.0)
	cozy_mark.color = Color(0.94, 0.77, 0.52, 0.80)
	cozy_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cozy_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cozy_pill.add_child(cozy_mark)

	_cozy_badge_label = _hud_label("Lv.1 初临山野    温馨度 0", 11, TEXT_GOLD)
	_cozy_pill.add_child(_cozy_badge_label)

	_inventory_box = HFlowContainer.new()
	_inventory_box.custom_minimum_size = Vector2(390.0, 0.0)
	_inventory_box.add_theme_constant_override("h_separation", 6)
	_inventory_box.add_theme_constant_override("v_separation", 6)
	_inventory_box.visible = false
	_status_root.add_child(_inventory_box)


func _build_quest_card() -> void:
	_quest_panel = PanelContainer.new()
	_quest_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_quest_panel.offset_left = -350.0
	_quest_panel.offset_right = -24.0
	_quest_panel.offset_top = 20.0
	_quest_panel.offset_bottom = 260.0
	_quest_panel.add_theme_stylebox_override(
		"panel",
		_make_hud_panel_style(Color(0.010, 0.018, 0.028, 0.52), Color(0.94, 0.77, 0.52, 0.78), 16, 14)
	)
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quest_panel)
	# Wrapped labels report their final height only after the container sorts.
	_quest_panel.minimum_size_changed.connect(_fit_quest_panel_to_content, CONNECT_DEFERRED)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_panel.add_child(vbox)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 6)
	head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(head_row)

	_quest_label = _hud_label("手记", 10, TEXT_GOLD)
	_quest_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(_quest_label)

	_quest_toggle_btn = Button.new()
	_quest_toggle_btn.text = "收起"
	_quest_toggle_btn.focus_mode = Control.FOCUS_NONE
	_quest_toggle_btn.custom_minimum_size = Vector2(42.0, 22.0)
	_quest_toggle_btn.add_theme_font_size_override("font_size", 10)
	_quest_toggle_btn.add_theme_color_override("font_color", TEXT_GOLD)
	_quest_toggle_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_quest_toggle_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	_quest_toggle_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	_quest_toggle_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_quest_toggle_btn.visible = false
	_quest_toggle_btn.pressed.connect(_on_quest_toggle_pressed)
	head_row.add_child(_quest_toggle_btn)

	_quest_title = _hud_label("布置新家", 20, TEXT_WHITE)
	_quest_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_quest_title)

	_quest_flavor = _hud_label("", 12, Color(0.79, 0.82, 0.82, 0.93))
	_quest_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_flavor.add_theme_constant_override("line_spacing", 3)
	vbox.add_child(_quest_flavor)

	_quest_rule = _make_hud_rule()
	vbox.add_child(_quest_rule)

	_quest_reqs_box = VBoxContainer.new()
	_quest_reqs_box.add_theme_constant_override("separation", 7)
	_quest_reqs_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_quest_reqs_box)

	_quest_footer = _hud_label("", 11, TEXT_GOLD)
	_quest_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_quest_footer)

	_guide_lbl = _hud_label("", 11, TEXT_MINT)
	_guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_lbl.visible = false
	vbox.add_child(_guide_lbl)

	_night_note = _hud_label("", 13, TEXT_GOLD)
	_night_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_night_note.visible = false
	vbox.add_child(_night_note)


func update_guide_hint(text: String) -> void:
	if _guide_lbl == null:
		return
	if _guide_lbl.text == text:
		return
	_guide_lbl.text = text
	_guide_lbl.visible = not text.is_empty()
	call_deferred("_fit_quest_panel_to_content")


func _fit_quest_panel_to_content() -> void:
	if _quest_panel == null or not _quest_panel.visible:
		return
	var min_h := _quest_panel.get_combined_minimum_size().y
	_quest_panel.offset_bottom = _quest_panel.offset_top + maxf(40.0, min_h)


func _build_controls_hint() -> void:
	_controls_panel = PanelContainer.new()
	_controls_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_controls_panel.offset_left = 26.0
	_controls_panel.offset_right = 430.0
	_controls_panel.offset_top = -46.0
	_controls_panel.offset_bottom = -16.0
	_controls_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_controls_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_panel.add_child(hbox)
	hbox.add_child(_make_keycap("F1", 10, true))
	_controls_help_lbl = _hud_label("键位与采集手册", 11, Color(0.72, 0.77, 0.78, 0.72))
	hbox.add_child(_controls_help_lbl)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(14.0, 0.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(gap)
	var f3_cap := _make_keycap("F3", 10, false)
	var f3_lbl := _hud_label("第一日手记", 11, Color(0.72, 0.77, 0.78, 0.72))
	hbox.add_child(f3_cap)
	hbox.add_child(f3_lbl)
	_controls_f3_group = [gap, f3_cap, f3_lbl]


func _build_first_day_guide() -> void:
	_firstday_panel = PanelContainer.new()
	_firstday_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_firstday_panel.add_theme_stylebox_override(
		"panel",
		_make_hud_panel_style(Color(0.010, 0.018, 0.028, 0.62), Color(0.66, 0.82, 0.74, 0.82), 16, 13)
	)
	_firstday_panel.visible = false
	add_child(_firstday_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_firstday_panel.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(head)
	_firstday_step_lbl = _hud_label("第一日手记    1 / 4", 10, TEXT_GOLD)
	_firstday_step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_firstday_step_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_firstday_step_lbl)
	head.add_child(_make_keycap("F3 收起", 9, false))

	_firstday_steps_box = VBoxContainer.new()
	_firstday_steps_box.add_theme_constant_override("separation", 5)
	_firstday_steps_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_firstday_steps_box)

	vbox.add_child(_make_hud_rule(Color(1.0, 1.0, 1.0, 0.10)))
	var foot := _hud_label("跟着眼前的状态走就好，不必赶时间", 10, Color(0.70, 0.76, 0.77, 0.82))
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(foot)


func _first_day_step_defs(mode: String) -> Array[Dictionary]:
	if mode == "free_build":
		return [
			{"title": "挑选", "text": "按 Tab 打开图鉴，挑选家具或木屋外观", "brief": "按 Tab 打开图鉴挑一件喜欢的", "key": "Tab"},
			{"title": "挑选", "text": "选一件家具，缺的材料会列在任务里", "brief": "点选一件家具进入摆放", "key": "左键"},
			{"title": "摆放", "text": "左键放下，Q/E 旋转，Shift+Q/E 微调 15°", "brief": "左键放下，Q / E 旋转", "key": "左键 / Q / E"},
			{"title": "安顿", "text": "回屋关门或坐下歇会儿", "brief": "关门或坐下歇一会儿", "key": "E / 坐下"},
		]
	return [
		{"title": "挑选", "text": "按 Tab 选家具，查看所需材料", "brief": "按 Tab 选家具", "key": "Tab / E"},
		{"title": "收集", "text": "按 B 查来源，数字键 1 到 4 换工具，岸边旧物按 E 捡", "brief": "按 1 至 4 换工具采集", "key": "1-4 / 左键 / E"},
		{"title": "打造", "text": "回工作台按 E 制作", "brief": "回工作台按 E 制作", "key": "E"},
		{"title": "摆放", "text": "左键放下，右键取消，Q/E 旋转，Shift+Q/E 微调 15°", "brief": "准星对准地面，左键放下", "key": "左键 / Q / E"},
	]


func _render_first_day_guide() -> void:
	if _firstday_steps_box == null:
		return
	for child in _firstday_steps_box.get_children():
		_firstday_steps_box.remove_child(child)
		child.queue_free()
	var defs := _first_day_step_defs(_firstday_mode)
	var total := defs.size()
	var mode_name := "自由建造" if _firstday_mode == "free_build" else "末世隐居"
	_firstday_step_lbl.text = "第一日手记    %s  %d / %d" % [mode_name, clampi(_firstday_step + 1, 1, total), total]
	for i in range(total):
		var def: Dictionary = defs[i]
		var done := i < _firstday_step
		var current := i == _firstday_step
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_firstday_steps_box.add_child(row)
		var mark_col := TEXT_MINT if done else (TEXT_GOLD if current else Color(0.62, 0.68, 0.70, 0.60))
		var mark := _hud_label("✓" if done else ("●" if current else "○"), 12, mark_col)
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(mark)
		var col_v := VBoxContainer.new()
		col_v.add_theme_constant_override("separation", 3)
		col_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col_v)
		var title_col := TEXT_WHITE if current else (Color(0.76, 0.86, 0.82, 0.92) if done else Color(0.72, 0.77, 0.79, 0.70))
		col_v.add_child(_hud_label(str(def.get("title", "")), 13 if current else 12, title_col))
		if current:
			var body := _hud_label(str(def.get("text", "")), 11, Color(0.84, 0.87, 0.88, 0.94))
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col_v.add_child(body)
			var keys := str(def.get("key", "")).split(" / ", false)
			if keys.size() > 0:
				var key_row := HBoxContainer.new()
				key_row.add_theme_constant_override("separation", 4)
				key_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
				col_v.add_child(key_row)
				for k_v in keys:
					key_row.add_child(_make_keycap(str(k_v), 9, true))


func _refresh_first_day_visibility() -> void:
	if _firstday_panel == null:
		return
	var blocked := is_photo_mode or is_onboarding_open or is_help_open
	if _start_overlay != null and _start_overlay.visible:
		blocked = true
	_firstday_panel.visible = _firstday_active and not _firstday_user_collapsed and not _firstday_compact and not blocked


func update_first_day_guide(active: bool, mode: String = "story", step: int = 0) -> void:
	var clean_mode := "free_build" if mode == "free_build" else "story"
	var clean_step := clampi(step, 0, 3)
	var changed := active != _firstday_active or clean_mode != _firstday_mode or clean_step != _firstday_step
	_firstday_active = active
	_firstday_mode = clean_mode
	_firstday_step = clean_step
	if changed:
		_render_first_day_guide()
	if active:
		var line := _first_day_current_line()
		var key := "%s:%d:%s" % [clean_mode, clean_step, line]
		if key != _firstday_line_key:
			_firstday_line_key = key
			_firstday_line_cache = line
			_firstday_idle = 0.0
			_firstday_line_shown = false
			_firstday_line_alpha = 0.0
			_firstday_line_fading_out = false
	else:
		_firstday_line_key = ""
		_firstday_line_shown = false
		_firstday_line_fading_out = false
	_firstday_line_lbl.text = _firstday_line_cache
	_refresh_first_day_line_visibility()
	_refresh_first_day_visibility()


func _first_day_current_line() -> String:
	var defs := _first_day_step_defs(_firstday_mode)
	var n := clampi(_firstday_step, 0, defs.size() - 1)
	var cur: Dictionary = defs[n]
	var title := str(cur.get("title", ""))
	var brief := str(cur.get("brief", ""))
	if brief.is_empty():
		var parts := str(cur.get("text", "")).split("")
		brief = str(parts[0]) if parts.size() > 0 else str(cur.get("text", ""))
	return "第一日手记  %d / %d    %s：%s" % [n + 1, defs.size(), title, brief]


func _refresh_first_day_line_visibility() -> void:
	if _firstday_line_panel == null:
		return
	var expanded_full := _firstday_active and not _firstday_user_collapsed and not _firstday_compact
	var blocked := is_photo_mode or is_onboarding_open or is_help_open or is_wish_open or is_any_modal_open() or expanded_full
	if _start_overlay != null and _start_overlay.visible:
		blocked = true
	var show := _firstday_active and _firstday_line_shown and not blocked and _firstday_line_alpha > 0.01
	_firstday_line_panel.visible = show
	if show:
		_firstday_line_panel.modulate.a = clampf(_firstday_line_alpha, 0.0, 1.0)


func _tick_first_day_line(delta: float) -> void:
	if _firstday_line_panel == null:
		return
	if not _firstday_active:
		_firstday_line_shown = false
		_firstday_line_alpha = 0.0
		_firstday_line_fading_out = false
		_refresh_first_day_line_visibility()
		return
	var paused := is_any_modal_open() or is_photo_mode or (_start_overlay != null and _start_overlay.visible)
	if paused:
		_firstday_idle = 0.0
		_refresh_first_day_line_visibility()
		return
	_firstday_idle += delta
	if not _firstday_line_shown:
		if _firstday_idle >= 3.0:
			_firstday_line_shown = true
		else:
			_refresh_first_day_line_visibility()
			return
	var target := 0.0 if _firstday_line_fading_out else 1.0
	_firstday_line_alpha = move_toward(_firstday_line_alpha, target, delta * (1.6 if target < _firstday_line_alpha else 2.6))
	if _firstday_line_fading_out and _firstday_line_alpha <= 0.01:
		_firstday_line_shown = false
		_firstday_line_fading_out = false
	_refresh_first_day_line_visibility()


func hide_first_day_line(immediate: bool = false) -> void:
	if _firstday_line_panel == null or not _firstday_line_shown:
		return
	if immediate:
		_firstday_line_shown = false
		_firstday_line_fading_out = false
		_firstday_line_alpha = 0.0
		_firstday_idle = 0.0
		_refresh_first_day_line_visibility()
		return
	_firstday_line_fading_out = true


func _build_first_day_line() -> void:
	_firstday_line_panel = PanelContainer.new()
	_firstday_line_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_firstday_line_panel.offset_left = -330.0
	_firstday_line_panel.offset_right = 330.0
	_firstday_line_panel.offset_top = -196.0
	_firstday_line_panel.offset_bottom = -148.0
	_firstday_line_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_firstday_line_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.03, 0.05, 0.08, 0.66), Color(0.66, 0.82, 0.74, 0.48), 20, 16, 7)
	)
	_firstday_line_panel.visible = false
	_firstday_line_panel.modulate.a = 0.0
	add_child(_firstday_line_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_firstday_line_panel.add_child(row)

	_firstday_line_lbl = _hud_label("", 12, Color(0.92, 0.95, 0.94, 0.96))
	_firstday_line_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_firstday_line_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_firstday_line_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_firstday_line_lbl.clip_text = true
	_firstday_line_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_firstday_line_lbl)

	row.add_child(_make_keycap("F3 展开", 10, false))


func _build_guide_dot() -> void:
	_guide_dot = Panel.new()
	_guide_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide_dot.size = Vector2(52.0, 52.0)
	_guide_dot.pivot_offset = Vector2(26.0, 26.0)
	_guide_dot.visible = false
	_guide_dot_style = StyleBoxFlat.new()
	_guide_dot_style.bg_color = Color(0.98, 0.78, 0.36, 0.16)
	_guide_dot_style.border_color = Color(1.0, 0.86, 0.52, 0.92)
	_guide_dot_style.set_border_width_all(2)
	_guide_dot_style.set_corner_radius_all(26)
	_guide_dot_style.shadow_color = Color(1.0, 0.74, 0.32, 0.36)
	_guide_dot_style.shadow_size = 14
	_guide_dot.add_theme_stylebox_override("panel", _guide_dot_style)
	add_child(_guide_dot)

	_guide_dot_lbl = _hud_label("E", 16, Color(1.0, 0.93, 0.74))
	_guide_dot_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_guide_dot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guide_dot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_guide_dot.add_child(_guide_dot_lbl)


func set_guide_dot(enabled: bool, world_pos: Vector3 = Vector3.ZERO, near: bool = false) -> void:
	_guide_dot_target = world_pos
	_guide_dot_near = enabled or near
	_starter_dot_active = enabled
	if _guide_dot == null:
		return
	if enabled:
		_guide_dot_lbl.text = "E"
	if not enabled and not near:
		_guide_dot.visible = false


func _tick_guide_dot(_delta: float) -> void:
	if _guide_dot == null:
		return
	var enabled := _guide_dot_near
	if not enabled or is_photo_mode or is_any_modal_open() or (_start_overlay != null and _start_overlay.visible):
		_guide_dot.visible = false
		return
	_guide_dot_lbl.text = "E" if _guide_dot_near else "◇"
	if _firstday_line_shown and _firstday_line_alpha > 0.05 and not _starter_dot_active:
		_guide_dot.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_guide_dot.visible = false
		return
	var to := _guide_dot_target - cam.global_position
	var fwd := -cam.global_basis.z
	if to.dot(fwd) <= 0.2:
		_guide_dot.visible = false
		return
	var vp := get_viewport().get_visible_rect().size
	var screen := cam.unproject_position(_guide_dot_target)
	if screen.x < -40.0 or screen.y < -40.0 or screen.x > vp.x + 40.0 or screen.y > vp.y + 40.0:
		_guide_dot.visible = false
		return
	var pulse := 0.5 + 0.5 * sin(_hud_elapsed * 3.4)
	var scale_now := 0.92 + 0.10 * pulse
	_guide_dot.size = Vector2(52.0, 52.0) * scale_now
	_guide_dot.pivot_offset = _guide_dot.size * 0.5
	_guide_dot.position = screen - _guide_dot.size * 0.5
	_guide_dot.visible = true
	_guide_dot_style.border_color = Color(1.0, 0.86, 0.52, 0.62 + 0.34 * pulse)
	_guide_dot_style.bg_color = Color(0.98, 0.78, 0.36, 0.10 + 0.12 * pulse)
	_guide_dot_style.shadow_size = int(8.0 + 12.0 * pulse)
	_guide_dot_lbl.add_theme_font_size_override("font_size", int(15 + 2 * pulse))


func set_first_day_idle_reset() -> void:
	_firstday_idle = 0.0
	if _firstday_line_shown and not _firstday_line_fading_out:
		_firstday_line_fading_out = true


func set_starter_recommendations(items: Array) -> void:
	_starter_recommendations = items.duplicate(true)
	if is_wish_open:
		_rebuild_catalog_grid()


func get_starter_recommendations() -> Array:
	return _starter_recommendations.duplicate(true)


func set_first_day_user_collapsed(collapsed: bool) -> void:
	_firstday_user_collapsed = collapsed
	_refresh_first_day_visibility()
	_refresh_first_day_line_visibility()


func toggle_first_day_guide() -> void:
	if not _firstday_active:
		show_toast("手记已完成，按 F1 查按键")
		return
	_firstday_user_collapsed = not _firstday_user_collapsed
	_refresh_first_day_visibility()
	_refresh_first_day_line_visibility()
	if _firstday_user_collapsed:
		show_toast("按 F3 重新打开手记")
	else:
		show_toast("第一日手记已展开")


func _build_help_overlay() -> void:
	_help_overlay = ColorRect.new()
	_help_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_overlay.color = Color(0.006, 0.012, 0.020, 0.86)
	_help_overlay.visible = false
	_help_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_help_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_overlay.add_child(center)

	_help_card = PanelContainer.new()
	_help_card.custom_minimum_size = Vector2(1040.0, 560.0)
	var card_sb := _make_glass_style(Color(0.032, 0.045, 0.058, 0.985), Color(0.96, 0.92, 0.84, 0.16), 3, 30, 24)
	card_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	card_sb.shadow_size = 28
	card_sb.shadow_offset = Vector2(0.0, 12.0)
	_help_card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(_help_card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	_help_card.add_child(root_v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root_v.add_child(head)
	var head_v := VBoxContainer.new()
	head_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_v.add_theme_constant_override("separation", 2)
	head.add_child(head_v)
	head_v.add_child(_hud_label("F1", 10, TEXT_GOLD))
	head_v.add_child(_hud_label("键位与采集手册", 28, TEXT_WHITE))
	var close_cap := _make_keycap("F1 / ESC 收起", 10, true)
	close_cap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(close_cap)
	root_v.add_child(_make_hud_rule())

	_help_scroll = ScrollContainer.new()
	_help_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_help_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(_help_scroll)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_scroll.add_child(cols)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 16)
	cols.add_child(left)

	var cat_grid := GridContainer.new()
	cat_grid.columns = 2
	cat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_grid.add_theme_constant_override("h_separation", 30)
	cat_grid.add_theme_constant_override("v_separation", 18)
	left.add_child(cat_grid)

	_build_help_category(cat_grid, "移动", [
		[[Keybindings.label("move_forward"), Keybindings.label("move_left"), Keybindings.label("move_backward"), Keybindings.label("move_right")], "移动"],
		[["Shift"], "奔跑"],
		[[Keybindings.label("jump")], "跳跃"],
		[["鼠标"], "环顾四周"],
	])
	_build_help_category(cat_grid, "采集", [
		[["1", "2", "3", "4"], "选择手斧、矿镐、撬棍或手电"],
		[[Keybindings.label("toggle_hammer")], "修补锤，点击左键敲击"],
		[[Keybindings.label("toggle_roller")], "滚筒，按住左键刷墙，%s 换色" % Keybindings.label("recolor")],
		[[Keybindings.label("toggle_mop")], "拿起或收起旧棉线拖把"],
		[["5"], "空手，收起所有工具"],
		[["左键"], "连续敲击，直到拆完"],
		[["左键按住"], "按住左键擦洗，擦到 90% 就够了"],
		[[Keybindings.label("interact")], "开门、拾取或使用工作台，拿起垃圾后左键扔，右键放下"],
		[[Keybindings.label("open_backpack")], "背囊、材料来源与工具说明"],
	])
	_build_help_category(cat_grid, "建造", [
		[[Keybindings.label("open_wish")], "图鉴与旅人手记"],
		[[Keybindings.label("relocate")], "重摆准星指向的家具"],
		[[Keybindings.label("dismantle")], "拆解家具并返还全部材料"],
		[[Keybindings.label("cabin_edit")], "移动并旋转整座房屋"],
		[[Keybindings.label("rotate_left"), Keybindings.label("rotate_right")], "摆放时旋转 45°；左键确认、右键取消"],
		[["Shift", Keybindings.label("rotate_left"), Keybindings.label("rotate_right")], "摆放时 15° 微调旋转"],
		[[Keybindings.label("recolor")], "摆放或准星指向家具时循环换色"],
	])
	_build_help_category(cat_grid, "环境", [
		[[Keybindings.label("toggle_time")], "昼夜切换"],
		[[Keybindings.label("cycle_weather")], "切换晴天、雨天、雪天和雾天"],
		[[Keybindings.label("cycle_biome")], "切换地点"],
		[[Keybindings.label("photo_mode")], "拍照模式，再按一次退出"],
		[["F3"], "切换第一日手记"],
		[["Esc"], "暂停游戏或关闭当前界面"],
	])

	var label_note := _hud_label("按 Esc 改键或调整视角灵敏度", 11, Color(0.68, 0.74, 0.76, 0.74))
	label_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_make_hud_rule())
	left.add_child(label_note)

	_help_right_col = PanelContainer.new()
	_help_right_col.custom_minimum_size = Vector2(292.0, 0.0)
	_help_right_col.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.050, 0.066, 0.076, 0.68), Color(0.94, 0.77, 0.52, 0.22), 2, 16, 14)
	)
	cols.add_child(_help_right_col)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 7)
	right_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_right_col.add_child(right_v)
	right_v.add_child(_hud_label("采集速查", 10, TEXT_GOLD))
	right_v.add_child(_hud_label("采集工具", 19, TEXT_WHITE))
	var intro := _hud_label("按 B 查看材料来源", 11, Color(0.76, 0.81, 0.82, 0.84))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_v.add_child(intro)
	right_v.add_child(_make_hud_rule())
	_add_help_quick(right_v, "手斧", Color(0.86, 0.62, 0.38), "砍树取木，拆旧窗框取玻璃")
	_add_help_quick(right_v, "矿镐", Color(0.62, 0.77, 0.86), "砸碎岩石能拿到石块，有时还能找到废金属")
	_add_help_quick(right_v, "撬棍", Color(0.88, 0.54, 0.42), "拆船屋、帐篷或电线杆，收集铜线、玻璃和麻布")
	_add_help_quick(right_v, "空手", Color(0.62, 0.82, 0.74), "在岸边按 E 拾取漂木、旧渔网和海玻璃")
	right_v.add_child(_make_hud_rule())
	var tips := _hud_label("连续敲击，拆完才有材料", 11, Color(0.82, 0.85, 0.85, 0.88))
	tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_v.add_child(tips)


func _build_help_category(parent: GridContainer, title_text: String, rows: Array) -> void:
	var cat := VBoxContainer.new()
	cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat.add_theme_constant_override("separation", 7)
	parent.add_child(cat)
	cat.add_child(_hud_label(title_text, 10, TEXT_GOLD))
	cat.add_child(_make_hud_rule())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 7)
	cat.add_child(grid)
	for row_v in rows:
		var row: Array = row_v
		var keys: Array = row[0]
		var key_row := HBoxContainer.new()
		key_row.add_theme_constant_override("separation", 4)
		key_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for key_v in keys:
			key_row.add_child(_make_keycap(str(key_v), 10))
		grid.add_child(key_row)
		var desc := _hud_label(str(row[1]), 12, TEXT_WHITE)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(desc)


func _add_help_quick(parent: VBoxContainer, badge: String, accent: Color, body: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)

	var tag_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r, accent.g, accent.b, 0.12)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.42)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 7.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	tag_panel.add_theme_stylebox_override("panel", sb)
	tag_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_lbl := _hud_label(badge, 10, accent)
	tag_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	tag_panel.add_child(tag_lbl)
	row.add_child(tag_panel)

	var body_lbl := _hud_label(body, 11, Color(0.88, 0.89, 0.87, 0.94))
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(body_lbl)


func open_help() -> void:
	is_help_open = true
	_help_overlay.visible = true
	_start_overlay.visible = false
	_crosshair.visible = false
	_prompt_panel.visible = false
	_refresh_first_day_visibility()


func close_help() -> void:
	if not is_help_open:
		return
	is_help_open = false
	_help_overlay.visible = false
	_refresh_first_day_visibility()
	if not is_photo_mode and not is_onboarding_open and not is_wish_open and not is_backpack_open and not is_mailbox_open and not is_story_complete_open:
		_crosshair.visible = true
	help_closed.emit()


func _build_placement_banner() -> void:
	_placement_banner = PanelContainer.new()
	_placement_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_placement_banner.offset_left = -360.0
	_placement_banner.offset_right = 360.0
	_placement_banner.offset_top = -134.0
	_placement_banner.offset_bottom = -70.0
	_placement_valid_style = _make_glass_style(Color(0.10, 0.24, 0.17, 0.88), Color(0.45, 0.90, 0.60, 0.65), 16, 16, 8)
	_placement_invalid_style = _make_glass_style(Color(0.28, 0.11, 0.11, 0.90), Color(0.95, 0.36, 0.34, 0.78), 16, 16, 8)
	_placement_banner.add_theme_stylebox_override("panel", _placement_valid_style)
	_placement_banner.visible = false
	add_child(_placement_banner)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_placement_banner.add_child(vbox)

	_placement_status_label = Label.new()
	_placement_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placement_status_label.add_theme_font_size_override("font_size", 14)
	_placement_status_label.add_theme_color_override("font_color", Color(0.86, 1.0, 0.90))
	vbox.add_child(_placement_status_label)

	_placement_label = Label.new()
	_placement_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placement_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_placement_label.add_theme_font_size_override("font_size", 12)
	_placement_label.add_theme_color_override("font_color", Color(0.86, 0.94, 0.89))
	vbox.add_child(_placement_label)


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


func _build_photo_banner() -> void:
	_photo_banner = PanelContainer.new()
	_photo_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_photo_banner.offset_left = -260
	_photo_banner.offset_right = 260
	_photo_banner.offset_top = -62
	_photo_banner.offset_bottom = -22
	_photo_banner.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.06, 0.08, 0.12, 0.64), Color(1.0, 0.92, 0.72, 0.36), 18, 16, 7)
	)
	_photo_banner.visible = false
	_photo_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_photo_banner)

	_photo_label = Label.new()
	_photo_label.text = "[Space/F12] 拍照    [T] 昼夜    [R] 天气    [P/Esc] 退出"
	_photo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_photo_label.add_theme_font_size_override("font_size", 12)
	_photo_label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
	_photo_banner.add_child(_photo_label)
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


func _build_chapter_banner() -> void:
	_chapter_banner = PanelContainer.new()
	_chapter_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_chapter_banner.offset_left = -310
	_chapter_banner.offset_right = 310
	_chapter_banner.offset_top = 78
	_chapter_banner.offset_bottom = 152
	_chapter_banner.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.11, 0.13, 0.19, 0.92), Color(0.98, 0.80, 0.44, 0.78), 16, 22, 12)
	)
	_chapter_banner.visible = false
	_chapter_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chapter_banner)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_chapter_banner.add_child(v)

	_chapter_title_lbl = Label.new()
	_chapter_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chapter_title_lbl.add_theme_font_size_override("font_size", 17)
	_chapter_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.52))
	v.add_child(_chapter_title_lbl)

	_chapter_note_lbl = Label.new()
	_chapter_note_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chapter_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chapter_note_lbl.add_theme_font_size_override("font_size", 13)
	_chapter_note_lbl.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
	v.add_child(_chapter_note_lbl)


func _build_site_select_ui() -> void:
	# Aerial anchor selection dock (compact at bottom so 3D view stays wide open)
	_site_aerial_dock = PanelContainer.new()
	_site_aerial_dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_site_aerial_dock.offset_left = -400
	_site_aerial_dock.offset_right = 400
	_site_aerial_dock.offset_top = -182
	_site_aerial_dock.offset_bottom = -20
	_site_aerial_dock.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.07, 0.10, 0.15, 0.88), Color(0.98, 0.82, 0.52, 0.45), 16, 18, 14)
	)
	_site_aerial_dock.visible = false
	add_child(_site_aerial_dock)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_site_aerial_dock.add_child(v)

	var hdr := Label.new()
	hdr.text = "选好营地后按 Tab 建造，无需材料"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color(0.99, 0.92, 0.76))
	v.add_child(hdr)

	_site_buttons_row = HBoxContainer.new()
	_site_buttons_row.add_theme_constant_override("separation", 8)
	v.add_child(_site_buttons_row)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	v.add_child(act_row)

	var confirm_btn := Button.new()
	confirm_btn.text = "在此处直接扎营（放置工作台）"
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.custom_minimum_size = Vector2(0, 40)
	confirm_btn.add_theme_font_size_override("font_size", 14)
	confirm_btn.add_theme_stylebox_override(
		"normal",
		_make_glass_style(Color(0.86, 0.62, 0.30, 0.95), Color(1.0, 0.88, 0.62, 0.8), 10, 14, 8)
	)
	confirm_btn.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
	confirm_btn.pressed.connect(func() -> void: site_confirm_aerial_clicked.emit())
	act_row.add_child(confirm_btn)

	var walk_btn := Button.new()
	walk_btn.text = "落地自由步行选址"
	walk_btn.custom_minimum_size = Vector2(210, 40)
	walk_btn.add_theme_font_size_override("font_size", 14)
	walk_btn.add_theme_stylebox_override(
		"normal",
		_make_glass_style(Color(0.14, 0.22, 0.30, 0.92), Color(0.60, 0.84, 0.98, 0.45), 10, 14, 8)
	)
	walk_btn.pressed.connect(func() -> void: site_switch_walk_clicked.emit())
	act_row.add_child(walk_btn)

	# Walking site-selection banner
	_site_walk_banner = PanelContainer.new()
	_site_walk_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_site_walk_banner.offset_left = -330
	_site_walk_banner.offset_right = 330
	_site_walk_banner.offset_top = -78
	_site_walk_banner.offset_bottom = -28
	_site_walk_banner.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.09, 0.20, 0.16, 0.88), Color(0.45, 0.92, 0.62, 0.65), 18, 16, 8)
	)
	_site_walk_banner.visible = false
	_site_walk_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_site_walk_banner)

	_site_walk_label = Label.new()
	_site_walk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_site_walk_label.add_theme_font_size_override("font_size", 14)
	_site_walk_label.add_theme_color_override("font_color", Color(0.94, 1.0, 0.95))
	_site_walk_banner.add_child(_site_walk_label)


func _build_cabin_edit_ui() -> void:
	_cabin_edit_dock = PanelContainer.new()
	_cabin_edit_dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_cabin_edit_dock.offset_left = -390
	_cabin_edit_dock.offset_right = 390
	_cabin_edit_dock.offset_top = -132
	_cabin_edit_dock.offset_bottom = -20
	_cabin_edit_dock.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.06, 0.09, 0.14, 0.94), Color(0.98, 0.82, 0.50, 0.52), 16, 18, 12)
	)
	_cabin_edit_dock.visible = false
	add_child(_cabin_edit_dock)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_cabin_edit_dock.add_child(v)

	_cabin_edit_status_lbl = Label.new()
	_cabin_edit_status_lbl.text = "拖动鼠标或按 [WASD] 移动房屋    [Q/E] 旋转    家具随房屋移动"
	_cabin_edit_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cabin_edit_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cabin_edit_status_lbl.add_theme_font_size_override("font_size", 14)
	_cabin_edit_status_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_cabin_edit_status_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)

	var rot_l := Button.new()
	rot_l.text = "↺ 左转 15° (Q)"
	rot_l.custom_minimum_size = Vector2(126, 38)
	rot_l.add_theme_font_size_override("font_size", 14)
	_style_action_button(rot_l, Color(0.14, 0.20, 0.30, 0.96), Color(1.0, 1.0, 1.0, 0.30), TEXT_WHITE, 10, 12, 6)
	rot_l.pressed.connect(func() -> void: cabin_edit_rotate_left.emit())
	row.add_child(rot_l)

	var rot_r := Button.new()
	rot_r.text = "↻ 右转 15° (E)"
	rot_r.custom_minimum_size = Vector2(126, 38)
	rot_r.add_theme_font_size_override("font_size", 14)
	_style_action_button(rot_r, Color(0.14, 0.20, 0.30, 0.96), Color(1.0, 1.0, 1.0, 0.30), TEXT_WHITE, 10, 12, 6)
	rot_r.pressed.connect(func() -> void: cabin_edit_rotate_right.emit())
	row.add_child(rot_r)

	_cabin_edit_confirm_btn = Button.new()
	_cabin_edit_confirm_btn.text = "✓ 确认新位置 (Enter)"
	_cabin_edit_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cabin_edit_confirm_btn.custom_minimum_size = Vector2(170, 38)
	_cabin_edit_confirm_btn.add_theme_font_size_override("font_size", 14)
	_style_action_button(_cabin_edit_confirm_btn, Color(0.88, 0.64, 0.30, 0.96), Color(1.0, 0.90, 0.65, 0.90), TEXT_DARK, 10, 14, 6)
	_cabin_edit_confirm_btn.pressed.connect(func() -> void: cabin_edit_confirm.emit())
	row.add_child(_cabin_edit_confirm_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "✕ 取消 (ESC)"
	cancel_btn.custom_minimum_size = Vector2(114, 38)
	cancel_btn.add_theme_font_size_override("font_size", 14)
	_style_action_button(cancel_btn, Color(0.22, 0.14, 0.16, 0.94), Color(0.95, 0.50, 0.50, 0.50), TEXT_WHITE, 10, 12, 6)
	cancel_btn.pressed.connect(func() -> void: cabin_edit_cancel.emit())
	row.add_child(cancel_btn)


func set_cabin_edit_ui(active: bool, valid: bool = true, yaw_deg: int = 0) -> void:
	if _cabin_edit_dock:
		_cabin_edit_dock.visible = active
	if active:
		_quest_panel.visible = false
		_controls_panel.visible = false
		_crosshair.visible = false
		_prompt_panel.visible = false
		if _cabin_edit_status_lbl:
			if valid:
				_cabin_edit_status_lbl.text = "朝向 %d°    鼠标拖动或 [WASD] 移动    [Q/E] 旋转" % yaw_deg
				_cabin_edit_status_lbl.add_theme_color_override("font_color", TEXT_MINT)
			else:
				_cabin_edit_status_lbl.text = "太靠近水边或超出边界，另找块平地（朝向 %d°）" % yaw_deg
				_cabin_edit_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.58, 0.54))
		if _cabin_edit_confirm_btn:
			_cabin_edit_confirm_btn.disabled = not valid
	else:
		if not is_onboarding_open:
			_quest_panel.visible = true
			_controls_panel.visible = not _is_touch_ui and not is_photo_mode
			_crosshair.visible = not is_photo_mode


func _build_start_overlay() -> void:
	_start_overlay = ColorRect.new()
	_start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.color = Color(0.04, 0.07, 0.11, 0.54)
	add_child(_start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	var card := PanelContainer.new()
	_start_card = card
	card.custom_minimum_size = Vector2(740, 0)
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.07, 0.10, 0.15, 0.94), Color(1.0, 0.88, 0.68, 0.36), 18, 24, 20)
	)
	center.add_child(card)

	var card_scroll := ScrollContainer.new()
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(card_scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	card_scroll.add_child(vbox)

	_start_title_lbl = Label.new()
	_start_title_lbl.text = "Lakeside Cottage"
	_start_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_start_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_start_title_lbl.add_theme_font_size_override("font_size", 26)
	_start_title_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	vbox.add_child(_start_title_lbl)

	_start_desc_lbl = Label.new()
	_start_desc_lbl.text = "找个住处，把房子修好"
	_start_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_start_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_start_desc_lbl.add_theme_font_size_override("font_size", 14)
	_start_desc_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	vbox.add_child(_start_desc_lbl)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	vbox.add_child(action_row)

	var enter_btn := Button.new()
	enter_btn.text = "继续当前旅程"
	enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enter_btn.custom_minimum_size = Vector2(0, 46)
	enter_btn.add_theme_font_size_override("font_size", 15)
	enter_btn.add_theme_stylebox_override(
		"normal",
		_make_glass_style(Color(0.86, 0.62, 0.30, 0.95), Color(1.0, 0.88, 0.62, 0.8), 10, 16, 10)
	)
	enter_btn.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
	enter_btn.pressed.connect(func() -> void: start_clicked.emit())
	action_row.add_child(enter_btn)

	var showcase_btn := Button.new()
	showcase_btn.name = "ShowcaseBtn"
	showcase_btn.text = "湖景样板间"
	showcase_btn.custom_minimum_size = Vector2(126, 46)
	showcase_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(showcase_btn, Color(0.14, 0.30, 0.28, 0.94), Color(0.55, 0.90, 0.78, 0.58), TEXT_WHITE, 10, 12, 10)
	showcase_btn.pressed.connect(func() -> void: showcase_clicked.emit())
	action_row.add_child(showcase_btn)

	var edit_house_btn := Button.new()
	edit_house_btn.text = "编辑房屋 (H)"
	edit_house_btn.custom_minimum_size = Vector2(124, 46)
	edit_house_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(edit_house_btn, Color(0.16, 0.25, 0.36, 0.95), Color(0.72, 0.90, 1.0, 0.52), TEXT_WHITE, 10, 12, 10)
	edit_house_btn.pressed.connect(func() -> void: cabin_edit_requested.emit())
	action_row.add_child(edit_house_btn)

	var new_journey_btn := Button.new()
	new_journey_btn.text = "开启新旅程"
	new_journey_btn.custom_minimum_size = Vector2(215, 46)
	new_journey_btn.add_theme_font_size_override("font_size", 13)
	new_journey_btn.add_theme_stylebox_override(
		"normal",
		_make_glass_style(Color(0.14, 0.22, 0.32, 0.92), Color(0.58, 0.82, 0.98, 0.45), 10, 12, 10)
	)
	new_journey_btn.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0))
	new_journey_btn.pressed.connect(func() -> void: new_journey_clicked.emit())
	action_row.add_child(new_journey_btn)

	var quit_btn := Button.new()
	quit_btn.text = "退出游戏"
	quit_btn.custom_minimum_size = Vector2(115, 46)
	quit_btn.add_theme_font_size_override("font_size", 14)
	quit_btn.add_theme_stylebox_override(
		"normal",
		_make_glass_style(Color(0.20, 0.14, 0.15, 0.88), Color(0.95, 0.48, 0.48, 0.45), 10, 14, 10)
	)
	quit_btn.add_theme_color_override("font_color", Color(0.98, 0.82, 0.82))
	quit_btn.pressed.connect(func() -> void: quit_clicked.emit())
	action_row.add_child(quit_btn)

	var comfort_lbl := Label.new()
	comfort_lbl.text = "操作与辅助功能"
	comfort_lbl.add_theme_font_size_override("font_size", 13)
	comfort_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vbox.add_child(comfort_lbl)

	var comfort_panel := PanelContainer.new()
	comfort_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.06, 0.09, 0.14, 0.68), Color(1.0, 1.0, 1.0, 0.10), 10, 12, 9)
	)
	vbox.add_child(comfort_panel)

	var comfort_v := VBoxContainer.new()
	comfort_v.add_theme_constant_override("separation", 8)
	comfort_panel.add_child(comfort_v)

	var comfort_row_a := HBoxContainer.new()
	comfort_row_a.add_theme_constant_override("separation", 8)
	comfort_v.add_child(comfort_row_a)
	var motion_lbl := Label.new()
	motion_lbl.text = "镜头晃动"
	motion_lbl.add_theme_font_size_override("font_size", 12)
	motion_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	motion_lbl.custom_minimum_size = Vector2(70, 0)
	comfort_row_a.add_child(motion_lbl)
	for m_def: Array in [["full", "标准"], ["reduced", "减弱"]]:
		var mid := str(m_def[0])
		var mbtn := Button.new()
		mbtn.text = str(m_def[1])
		mbtn.custom_minimum_size = Vector2(74, 32)
		mbtn.add_theme_font_size_override("font_size", 12)
		mbtn.pressed.connect(func() -> void: _on_comfort_motion_pressed(mid))
		comfort_row_a.add_child(mbtn)
		_comfort_motion_buttons[mid] = mbtn
	var comfort_spacer := Control.new()
	comfort_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comfort_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	comfort_row_a.add_child(comfort_spacer)
	_comfort_invert_btn = Button.new()
	_comfort_invert_btn.text = "反转 Y 轴"
	_comfort_invert_btn.custom_minimum_size = Vector2(112, 32)
	_comfort_invert_btn.add_theme_font_size_override("font_size", 12)
	_comfort_invert_btn.pressed.connect(_on_comfort_invert_pressed)
	comfort_row_a.add_child(_comfort_invert_btn)
	_comfort_hands_btn = Button.new()
	_comfort_hands_btn.text = "显示手持工具"
	_comfort_hands_btn.custom_minimum_size = Vector2(140, 32)
	_comfort_hands_btn.add_theme_font_size_override("font_size", 12)
	_comfort_hands_btn.tooltip_text = "关闭后隐藏手持工具，仍可使用工具和手电照明"
	_comfort_hands_btn.pressed.connect(_on_comfort_hands_pressed)
	comfort_row_a.add_child(_comfort_hands_btn)

	var comfort_row_b := HBoxContainer.new()
	comfort_row_b.add_theme_constant_override("separation", 8)
	comfort_v.add_child(comfort_row_b)
	var sens_lbl := Label.new()
	sens_lbl.text = "鼠标灵敏度"
	sens_lbl.add_theme_font_size_override("font_size", 12)
	sens_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	sens_lbl.custom_minimum_size = Vector2(70, 0)
	comfort_row_b.add_child(sens_lbl)
	_comfort_sensitivity_slider = HSlider.new()
	_comfort_sensitivity_slider.min_value = 0.5
	_comfort_sensitivity_slider.max_value = 2.0
	_comfort_sensitivity_slider.step = 0.1
	_comfort_sensitivity_slider.value = 1.0
	_comfort_sensitivity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_comfort_sensitivity_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_comfort_sensitivity_slider.custom_minimum_size = Vector2(0, 24)
	_comfort_sensitivity_slider.value_changed.connect(_on_comfort_slider_changed)
	comfort_row_b.add_child(_comfort_sensitivity_slider)
	_comfort_sensitivity_lbl = Label.new()
	_comfort_sensitivity_lbl.text = "1.0×"
	_comfort_sensitivity_lbl.custom_minimum_size = Vector2(44, 0)
	_comfort_sensitivity_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_comfort_sensitivity_lbl.add_theme_font_size_override("font_size", 12)
	_comfort_sensitivity_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	comfort_row_b.add_child(_comfort_sensitivity_lbl)
	_refresh_comfort_controls()

	var keybind_lbl := Label.new()
	keybind_lbl.text = "自定义按键和手柄操作"
	keybind_lbl.add_theme_font_size_override("font_size", 13)
	keybind_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vbox.add_child(keybind_lbl)

	var keybind_panel := PanelContainer.new()
	keybind_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.06, 0.09, 0.14, 0.68), Color(1.0, 1.0, 1.0, 0.10), 10, 12, 9)
	)
	vbox.add_child(keybind_panel)

	var keybind_v := VBoxContainer.new()
	keybind_v.add_theme_constant_override("separation", 8)
	keybind_panel.add_child(keybind_v)

	var keybind_grid := GridContainer.new()
	keybind_grid.columns = 3
	keybind_grid.add_theme_constant_override("h_separation", 10)
	keybind_grid.add_theme_constant_override("v_separation", 6)
	keybind_v.add_child(keybind_grid)
	for meta: Dictionary in Keybindings.get_rebindable_actions():
		var aid := str(meta["id"])
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keybind_grid.add_child(cell)
		var albl := Label.new()
		albl.text = str(meta["label"])
		albl.add_theme_font_size_override("font_size", 12)
		albl.add_theme_color_override("font_color", TEXT_BRIGHT)
		albl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		albl.clip_text = true
		cell.add_child(albl)
		var kbtn := Button.new()
		kbtn.custom_minimum_size = Vector2(76, 28)
		kbtn.add_theme_font_size_override("font_size", 12)
		kbtn.focus_mode = Control.FOCUS_NONE
		kbtn.pressed.connect(func() -> void: _begin_keybind_capture(aid))
		cell.add_child(kbtn)
		_keybind_buttons[aid] = kbtn

	var keybind_footer := HBoxContainer.new()
	keybind_footer.add_theme_constant_override("separation", 10)
	keybind_v.add_child(keybind_footer)
	_keybind_status_lbl = Label.new()
	_keybind_status_lbl.text = "重复绑定会交换按键，Esc、Enter 和 F1 到 F3 不能改"
	_keybind_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keybind_status_lbl.clip_text = true
	_keybind_status_lbl.add_theme_font_size_override("font_size", 11)
	_keybind_status_lbl.add_theme_color_override("font_color", Color(0.76, 0.81, 0.82, 0.84))
	keybind_footer.add_child(_keybind_status_lbl)
	var keybind_reset_btn := Button.new()
	keybind_reset_btn.text = "恢复默认键位"
	keybind_reset_btn.custom_minimum_size = Vector2(112, 28)
	keybind_reset_btn.add_theme_font_size_override("font_size", 12)
	keybind_reset_btn.focus_mode = Control.FOCUS_NONE
	keybind_reset_btn.pressed.connect(_on_keybind_reset_pressed)
	keybind_footer.add_child(keybind_reset_btn)
	var pad_note := Label.new()
	pad_note.text = "左摇杆移动，右摇杆转向，RT/LT 跑，A 跳，X 互动，Y 图鉴，Back 背包，LB/RB 旋转，B/Start 返回"
	pad_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pad_note.add_theme_font_size_override("font_size", 11)
	pad_note.add_theme_color_override("font_color", Color(0.68, 0.74, 0.76, 0.74))
	keybind_v.add_child(pad_note)
	_refresh_keybind_buttons()

	var biome_lbl := Label.new()
	biome_lbl.text = "切换地点"
	biome_lbl.add_theme_font_size_override("font_size", 14)
	biome_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	vbox.add_child(biome_lbl)

	var biome_row := GridContainer.new()
	_biome_grid = biome_row
	biome_row.columns = 2
	biome_row.add_theme_constant_override("h_separation", 10)
	biome_row.add_theme_constant_override("v_separation", 10)
	vbox.add_child(biome_row)

	for b in BiomeConfig.get_biome_list():
		var bid: String = b["id"]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 68)
		btn.text = "%s    %s\n%s" % [b["name"], b["badge"], b["subtitle"]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(func() -> void:
			highlight_biome(bid)
			biome_selected.emit(bid)
		)
		biome_row.add_child(btn)
		_biome_buttons[bid] = btn

	var weather_lbl := Label.new()
	weather_lbl.text = "切换天气"
	weather_lbl.add_theme_font_size_override("font_size", 13)
	weather_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vbox.add_child(weather_lbl)

	var weather_row := HBoxContainer.new()
	weather_row.add_theme_constant_override("separation", 10)
	vbox.add_child(weather_row)

	for w in BiomeConfig.WEATHER_ORDER:
		var wbtn := Button.new()
		wbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wbtn.custom_minimum_size = Vector2(0, 40)
		wbtn.text = BiomeConfig.get_weather_label(w)
		wbtn.add_theme_font_size_override("font_size", 14)
		wbtn.pressed.connect(func() -> void:
			highlight_weather(w)
			weather_selected.emit(w)
		)
		weather_row.add_child(wbtn)
		_weather_buttons[w] = wbtn

	var fest_lbl := Label.new()
	fest_lbl.text = "节日"
	fest_lbl.add_theme_font_size_override("font_size", 13)
	fest_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vbox.add_child(fest_lbl)

	var fest_row := HBoxContainer.new()
	fest_row.add_theme_constant_override("separation", 10)
	vbox.add_child(fest_row)

	for f_def: Dictionary in FestivalSystem.get_festival_list():
		var fid := str(f_def["id"])
		var fbtn := Button.new()
		fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fbtn.custom_minimum_size = Vector2(0, 40)
		fbtn.text = "%s    %s" % [str(f_def["name"]), str(f_def["badge"])]
		fbtn.add_theme_font_size_override("font_size", 13)
		fbtn.pressed.connect(func() -> void:
			highlight_festival(fid)
			festival_selected.emit(fid)
		)
		fest_row.add_child(fbtn)
		_festival_buttons[fid] = fbtn

	var mode_lbl := Label.new()
	mode_lbl.text = "游戏模式（装修无需材料）"
	mode_lbl.add_theme_font_size_override("font_size", 13)
	mode_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vbox.add_child(mode_lbl)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	vbox.add_child(mode_row)

	for m_def: Array in [["story", "主线模式", "跟着剧情一步步搭起自己的家"], ["free_build", "装修模式", "免材料直接建造与摆放"]]:
		var mid := str(m_def[0])
		var mbtn := Button.new()
		mbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mbtn.custom_minimum_size = Vector2(0, 54)
		mbtn.text = "%s\n%s" % [str(m_def[1]), str(m_def[2])]
		mbtn.add_theme_font_size_override("font_size", 12)
		mbtn.pressed.connect(func() -> void:
			_highlight_mode(mid)
			mode_selected.emit(mid)
		)
		mode_row.add_child(mbtn)
		_mode_buttons[mid] = mbtn

	var qual_lbl := Label.new()
	qual_lbl.text = "画质（自动保存）"
	qual_lbl.add_theme_font_size_override("font_size", 13)
	qual_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vbox.add_child(qual_lbl)

	var qual_row := HBoxContainer.new()
	qual_row.add_theme_constant_override("separation", 10)
	vbox.add_child(qual_row)

	var quality_defs: Array[Array] = [
		["high", "精致", "原生分辨率，体积雾"],
		["balanced", "均衡（默认）", "FSR 80%，轻度 SSAO"],
		["low", "流畅", "FSR 67%，适合集显"],
	]
	for q_item: Array in quality_defs:
		var qid := str(q_item[0])
		var qbtn := Button.new()
		qbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qbtn.custom_minimum_size = Vector2(0, 44)
		qbtn.text = "%s\n%s" % [str(q_item[1]), str(q_item[2])]
		qbtn.add_theme_font_size_override("font_size", 12)
		qbtn.pressed.connect(func() -> void:
			highlight_quality(qid)
			quality_selected.emit(qid)
		)
		qual_row.add_child(qbtn)
		_quality_buttons[qid] = qbtn

	# Compact In-Game Auto-Update bar
	var upd_panel := PanelContainer.new()
	upd_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.06, 0.09, 0.14, 0.78), Color(1.0, 1.0, 1.0, 0.12), 10, 12, 8)
	)
	vbox.add_child(upd_panel)

	var upd_row := HBoxContainer.new()
	upd_row.add_theme_constant_override("separation", 10)
	upd_panel.add_child(upd_row)

	_update_status_lbl = Label.new()
	_update_status_lbl.text = "检查游戏更新"
	_update_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_update_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_status_lbl.add_theme_font_size_override("font_size", 13)
	_update_status_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	upd_row.add_child(_update_status_lbl)

	_update_action_btn = Button.new()
	_update_action_btn.text = "检查更新"
	_update_action_btn.custom_minimum_size = Vector2(116, 32)
	_update_action_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(_update_action_btn, Color(0.16, 0.23, 0.34, 0.94), Color(0.70, 0.86, 1.0, 0.42), TEXT_WHITE, 8, 10, 4)
	_update_action_btn.pressed.connect(func() -> void: update_action_clicked.emit())
	upd_row.add_child(_update_action_btn)

	var web_btn := Button.new()
	web_btn.text = "官网"
	web_btn.custom_minimum_size = Vector2(60, 32)
	web_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(web_btn, Color(0.14, 0.19, 0.28, 0.94), Color(1.0, 1.0, 1.0, 0.28), TEXT_WHITE, 8, 10, 4)
	web_btn.pressed.connect(func() -> void: open_website_clicked.emit())
	upd_row.add_child(web_btn)


func _build_wish_modal() -> void:
	_wish_overlay = ColorRect.new()
	_wish_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wish_overlay.color = Color(0.03, 0.05, 0.09, 0.72)
	_wish_overlay.visible = false
	add_child(_wish_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wish_overlay.add_child(center)

	var panel := PanelContainer.new()
	_wish_panel = panel
	panel.custom_minimum_size = Vector2(820, 540)
	panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.07, 0.10, 0.15, 0.97), Color(1.0, 0.86, 0.58, 0.44), 16, 20, 16)
	)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	_wish_title_lbl = Label.new()
	_wish_title_lbl.text = "建造与装修图鉴"
	_wish_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wish_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wish_title_lbl.add_theme_font_size_override("font_size", 21)
	_wish_title_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	header.add_child(_wish_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "关闭 (ESC)"
	close_btn.custom_minimum_size = Vector2(96, 34)
	close_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(close_btn, Color(0.18, 0.23, 0.32, 0.96), Color(1.0, 1.0, 1.0, 0.32), TEXT_WHITE, 8, 12, 5)
	close_btn.pressed.connect(func() -> void: close_wish())
	header.add_child(close_btn)

	_wish_desc_lbl = Label.new()
	_wish_desc_lbl.text = "选好图纸，备齐材料后回工作台"
	_wish_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wish_desc_lbl.add_theme_font_size_override("font_size", 13)
	_wish_desc_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	vbox.add_child(_wish_desc_lbl)

	# Category filter tabs (HFlowContainer wraps cleanly on narrow mobile screens)
	_wish_tab_row = HFlowContainer.new()
	_wish_tab_row.add_theme_constant_override("h_separation", 6)
	_wish_tab_row.add_theme_constant_override("v_separation", 6)
	vbox.add_child(_wish_tab_row)

	var all_tabs: Array[String] = ["houses", "expansions", "surface"]
	for cat_id: String in CraftCatalog.CATEGORY_ORDER:
		all_tabs.append(cat_id)
	all_tabs.append("mywishes")
	all_tabs.append("journal")

	for tab_id: String in all_tabs:
		var tbtn := Button.new()
		tbtn.custom_minimum_size = Vector2(58, 34)
		if tab_id == "houses":
			tbtn.text = "房屋"
		elif tab_id == "expansions":
			tbtn.text = "套件"
		elif tab_id == "surface":
			tbtn.text = "墙面地板"
		elif tab_id == "mywishes":
			tbtn.text = "我的蓝图"
		elif tab_id == "all":
			tbtn.text = "全部(52)"
		elif tab_id == "journal":
			tbtn.text = "隐居日志"
		else:
			tbtn.text = str(CraftCatalog.CATEGORY_LABELS.get(tab_id, tab_id))
		tbtn.add_theme_font_size_override("font_size", 13)
		tbtn.pressed.connect(func() -> void:
			_select_catalog_tab(tab_id)
		)
		_wish_tab_row.add_child(tbtn)
		_catalog_tab_buttons[tab_id] = tbtn

	# Blueprint code import bar (visible on the My Wishes tab)
	_wish_import_box = PanelContainer.new()
	_wish_import_box.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.06, 0.09, 0.14, 0.92), Color(0.72, 0.88, 1.0, 0.30), 10, 12, 8)
	)
	_wish_import_box.visible = false
	vbox.add_child(_wish_import_box)

	var import_row := HBoxContainer.new()
	import_row.add_theme_constant_override("separation", 8)
	_wish_import_box.add_child(import_row)

	_wish_import_input = LineEdit.new()
	_wish_import_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wish_import_input.custom_minimum_size = Vector2(0, 34)
	_wish_import_input.max_length = 16000
	_wish_import_input.placeholder_text = "粘贴以 LCW1: 开头的蓝图码"
	_wish_import_input.add_theme_font_size_override("font_size", 13)
	_wish_import_input.add_theme_color_override("font_color", TEXT_WHITE)
	_wish_import_input.add_theme_color_override("font_placeholder_color", Color(0.76, 0.82, 0.90))
	_wish_import_input.add_theme_stylebox_override("normal", _make_glass_style(Color(0.05, 0.08, 0.12, 0.95), Color(1.0, 1.0, 1.0, 0.28), 8, 10, 5))
	_wish_import_input.add_theme_stylebox_override("focus", _make_glass_style(Color(0.07, 0.11, 0.17, 0.98), Color(0.98, 0.80, 0.46, 0.85), 8, 10, 5))
	_wish_import_input.text_submitted.connect(func(_t: String) -> void: _on_import_blueprint_code())
	import_row.add_child(_wish_import_input)

	var import_btn := Button.new()
	import_btn.text = "导入蓝图码"
	import_btn.custom_minimum_size = Vector2(104, 34)
	import_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(import_btn, Color(0.20, 0.30, 0.44, 0.96), Color(0.72, 0.88, 1.0, 0.55), TEXT_WHITE, 8, 12, 5)
	import_btn.pressed.connect(func() -> void: _on_import_blueprint_code())
	import_row.add_child(import_btn)

	# Scrollable catalog grid
	var scroll := ScrollContainer.new()
	_wish_scroll = scroll
	scroll.custom_minimum_size = Vector2(0, 290)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_catalog_grid = GridContainer.new()
	_catalog_grid.columns = 2
	_catalog_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalog_grid.add_theme_constant_override("h_separation", 10)
	_catalog_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_catalog_grid)

	_wish_status_label = Label.new()
	_wish_status_label.add_theme_font_size_override("font_size", 13)
	_wish_status_label.add_theme_color_override("font_color", TEXT_GOLD)
	_wish_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_wish_status_label)

	_select_catalog_tab("houses")


func _build_onboarding_overlay() -> void:
	_onboarding_overlay = ColorRect.new()
	_onboarding_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_onboarding_overlay.color = Color(0.03, 0.05, 0.09, 0.44)
	_onboarding_overlay.visible = false
	add_child(_onboarding_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_onboarding_overlay.add_child(center)

	var card := PanelContainer.new()
	_onb_card = card
	card.custom_minimum_size = Vector2(760, 0)
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.06, 0.09, 0.14, 0.94), Color(1.0, 0.86, 0.58, 0.44), 20, 24, 20)
	)
	center.add_child(card)

	var onb_scroll := ScrollContainer.new()
	onb_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	onb_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	onb_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(onb_scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	onb_scroll.add_child(v)

	_onb_step_lbl = Label.new()
	_onb_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_onb_step_lbl.add_theme_font_size_override("font_size", 13)
	_onb_step_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(_onb_step_lbl)

	_onb_question_lbl = Label.new()
	_onb_question_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_onb_question_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_onb_question_lbl.add_theme_font_size_override("font_size", 23)
	_onb_question_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_onb_question_lbl)

	_onb_subtitle_lbl = Label.new()
	_onb_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_onb_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_onb_subtitle_lbl.add_theme_font_size_override("font_size", 14)
	_onb_subtitle_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	v.add_child(_onb_subtitle_lbl)

	_onb_options_grid = GridContainer.new()
	_onb_options_grid.columns = 2
	_onb_options_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_onb_options_grid.add_theme_constant_override("h_separation", 10)
	_onb_options_grid.add_theme_constant_override("v_separation", 10)
	v.add_child(_onb_options_grid)

	_onb_sub_section = VBoxContainer.new()
	_onb_sub_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_onb_sub_section.add_theme_constant_override("separation", 6)
	_onb_sub_section.visible = false
	v.add_child(_onb_sub_section)

	var sub_sep := HSeparator.new()
	_onb_sub_section.add_child(sub_sep)

	_onb_sub_title_lbl = Label.new()
	_onb_sub_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_onb_sub_title_lbl.add_theme_font_size_override("font_size", 15)
	_onb_sub_title_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	_onb_sub_section.add_child(_onb_sub_title_lbl)

	_onb_sub_grid = GridContainer.new()
	_onb_sub_grid.columns = 2
	_onb_sub_grid.add_theme_constant_override("h_separation", 10)
	_onb_sub_grid.add_theme_constant_override("v_separation", 10)
	_onb_sub_section.add_child(_onb_sub_grid)

	_onb_sub_hint_lbl = Label.new()
	_onb_sub_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_onb_sub_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_onb_sub_hint_lbl.add_theme_font_size_override("font_size", 13)
	_onb_sub_hint_lbl.add_theme_color_override("font_color", TEXT_MINT)
	_onb_sub_section.add_child(_onb_sub_hint_lbl)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 12)
	v.add_child(nav)

	_onb_back_btn = Button.new()
	_onb_back_btn.text = "← 上一步"
	_onb_back_btn.custom_minimum_size = Vector2(130, 44)
	_onb_back_btn.add_theme_font_size_override("font_size", 14)
	_onb_back_btn.pressed.connect(func() -> void:
		if _onb_step > 0:
			_onb_step -= 1
			_render_onboarding_step()
	)
	nav.add_child(_onb_back_btn)

	_onb_next_btn = Button.new()
	_onb_next_btn.text = "开始游戏 →"
	_onb_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_onb_next_btn.custom_minimum_size = Vector2(0, 44)
	_onb_next_btn.add_theme_font_size_override("font_size", 15)
	_onb_next_btn.add_theme_stylebox_override(
		"normal",
		_make_glass_style(Color(0.86, 0.62, 0.30, 0.95), Color(1.0, 0.88, 0.62, 0.82), 10, 16, 8)
	)
	_onb_next_btn.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
	_onb_next_btn.pressed.connect(func() -> void:
		_onb_questions = JourneyProfile.get_quiz_steps(_onb_answers)
		if _onb_step < _onb_questions.size() - 1:
			_onb_step += 1
			_render_onboarding_step()
		else:
			_finish_onboarding()
	)
	nav.add_child(_onb_next_btn)

	_onb_skip_btn = Button.new()
	_onb_skip_btn.text = "跳过，直接开始"
	_onb_skip_btn.custom_minimum_size = Vector2(132, 44)
	_onb_skip_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(_onb_skip_btn, Color(0.14, 0.20, 0.29, 0.90), Color(1.0, 1.0, 1.0, 0.24), TEXT_BRIGHT, 9, 10, 6)
	_onb_skip_btn.pressed.connect(func() -> void:
		_finish_onboarding()
	)
	nav.add_child(_onb_skip_btn)


func _finish_onboarding() -> void:
	close_onboarding()
	onboarding_completed.emit(_onb_answers.duplicate(true))


func _build_story_complete_overlay() -> void:
	_story_complete_overlay = ColorRect.new()
	_story_complete_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_story_complete_overlay.color = Color(0.03, 0.05, 0.09, 0.60)
	_story_complete_overlay.visible = false
	add_child(_story_complete_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_story_complete_overlay.add_child(center)

	_story_complete_card = PanelContainer.new()
	_story_complete_card.custom_minimum_size = Vector2(560, 0)
	_story_complete_card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.07, 0.10, 0.16, 0.96), Color(1.0, 0.84, 0.50, 0.62), 20, 26, 22)
	)
	center.add_child(_story_complete_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_story_complete_card.add_child(v)

	var badge := Label.new()
	badge.text = "主线装修全部完成"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 14)
	badge.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(badge)

	_story_complete_title_lbl = Label.new()
	_story_complete_title_lbl.text = "房子建好了"
	_story_complete_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_complete_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_complete_title_lbl.add_theme_font_size_override("font_size", 23)
	_story_complete_title_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_story_complete_title_lbl)

	_story_complete_desc_lbl = Label.new()
	_story_complete_desc_lbl.text = "切换到装修模式？房子和家具都会保留，建造不再消耗材料"
	_story_complete_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_complete_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_complete_desc_lbl.add_theme_font_size_override("font_size", 14)
	_story_complete_desc_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	v.add_child(_story_complete_desc_lbl)

	var btn_row := VBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	v.add_child(btn_row)

	var switch_btn := Button.new()
	switch_btn.text = "切换到装修模式（免材料自由建造与摆放）"
	switch_btn.custom_minimum_size = Vector2(0, 46)
	switch_btn.add_theme_font_size_override("font_size", 15)
	_style_action_button(switch_btn, Color(0.86, 0.62, 0.30, 0.95), Color(1.0, 0.88, 0.62, 0.85), TEXT_DARK, 10, 16, 10)
	switch_btn.pressed.connect(func() -> void:
		close_story_complete_prompt()
		story_switch_to_decorate_clicked.emit()
	)
	btn_row.add_child(switch_btn)

	var stay_btn := Button.new()
	stay_btn.text = "先留在当前模式（继续慢慢收集与生活）"
	stay_btn.custom_minimum_size = Vector2(0, 42)
	stay_btn.add_theme_font_size_override("font_size", 14)
	_style_action_button(stay_btn, Color(0.16, 0.21, 0.30, 0.94), Color(1.0, 1.0, 1.0, 0.28), TEXT_WHITE, 10, 16, 8)
	stay_btn.pressed.connect(func() -> void:
		close_story_complete_prompt()
		story_keep_playing_clicked.emit()
	)
	btn_row.add_child(stay_btn)


func open_story_complete_prompt(house_name: String) -> void:
	is_story_complete_open = true
	_story_complete_title_lbl.text = "%s已完工" % house_name
	_story_complete_overlay.visible = true
	_start_overlay.visible = false
	_crosshair.visible = false


func close_story_complete_prompt() -> void:
	is_story_complete_open = false
	_story_complete_overlay.visible = false
	if not is_onboarding_open and not is_wish_open and not is_backpack_open and not is_mailbox_open:
		_crosshair.visible = true


func _make_hotbar_slot_style(selected: bool, hover: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if selected:
		sb.bg_color = Color(0.94, 0.77, 0.52, 0.13)
		sb.border_color = Color(0.94, 0.77, 0.52, 0.92)
	else:
		sb.bg_color = Color(0.04, 0.06, 0.075, 0.44) if not hover else Color(0.12, 0.15, 0.17, 0.64)
		sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
	sb.border_width_left = 0
	sb.border_width_right = 0
	sb.border_width_top = 0
	sb.border_width_bottom = 2 if selected else (1 if hover else 0)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 3.0
	sb.content_margin_right = 3.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	return sb


func _apply_hotbar_slot_style(btn: Button, selected: bool) -> void:
	btn.add_theme_stylebox_override("normal", _make_hotbar_slot_style(selected, false))
	btn.add_theme_stylebox_override("hover", _make_hotbar_slot_style(selected, true))
	btn.add_theme_stylebox_override("pressed", _make_hotbar_slot_style(selected, true))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _build_tool_hotbar() -> void:
	_hotbar_panel = PanelContainer.new()
	_hotbar_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar_panel.offset_left = -245.0
	_hotbar_panel.offset_right = 245.0
	_hotbar_panel.offset_top = -62.0
	_hotbar_panel.offset_bottom = -12.0
	_hotbar_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.008, 0.015, 0.024, 0.56), Color(1.0, 1.0, 1.0, 0.09), 2, 7, 5)
	)
	add_child(_hotbar_panel)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 4)
	_hotbar_panel.add_child(hbox)

	for tid: String in BackpackData.TOOL_ORDER:
		var tdef := BackpackData.get_tool_def(tid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(48.0, 46.0)
		btn.clip_contents = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.tooltip_text = "%s    按 %d\n%s" % [str(tdef["name"]), int(tdef["slot"]), str(tdef["desc"])]
		btn.pressed.connect(func() -> void: tool_selected.emit(tid))

		var slot_vb := VBoxContainer.new()
		slot_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		slot_vb.offset_left = 4.0
		slot_vb.offset_right = -4.0
		slot_vb.offset_top = 2.0
		slot_vb.offset_bottom = -3.0
		slot_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		slot_vb.add_theme_constant_override("separation", 0)
		slot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(slot_vb)

		var icon_tr := TextureRect.new()
		icon_tr.texture = ItemIcons.get_icon(tid)
		icon_tr.custom_minimum_size = Vector2(25.0, 25.0)
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vb.add_child(icon_tr)

		var name_l := _hud_label(str(tdef["shortName"]), 9, Color(0.86, 0.88, 0.87, 0.86))
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
		slot_vb.add_child(name_l)

		var num_l := _hud_label(str(int(tdef["slot"])), 9, TEXT_GOLD)
		num_l.position = Vector2(7.0, 3.0)
		num_l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
		btn.add_child(num_l)

		hbox.add_child(btn)
		_hotbar_buttons[tid] = btn

	# Slot 5: empty hand (the quiet, unobstructed way to admire the view)
	var hand_btn := Button.new()
	hand_btn.custom_minimum_size = Vector2(48.0, 46.0)
	hand_btn.clip_contents = true
	hand_btn.focus_mode = Control.FOCUS_NONE
	hand_btn.tooltip_text = "空手    按 5\n收起工具"
	hand_btn.pressed.connect(func() -> void: tool_selected.emit("none"))

	var hand_vb := VBoxContainer.new()
	hand_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hand_vb.offset_left = 4.0
	hand_vb.offset_right = -4.0
	hand_vb.offset_top = 2.0
	hand_vb.offset_bottom = -3.0
	hand_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_vb.add_theme_constant_override("separation", 0)
	hand_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_btn.add_child(hand_vb)

	var hand_icon := TextureRect.new()
	hand_icon.texture = ItemIcons.get_icon("none")
	hand_icon.custom_minimum_size = Vector2(25.0, 25.0)
	hand_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hand_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hand_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hand_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_vb.add_child(hand_icon)

	var hand_lbl := _hud_label("空手", 9, Color(0.86, 0.88, 0.87, 0.86))
	hand_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hand_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	hand_vb.add_child(hand_lbl)

	var hand_num := _hud_label("5", 9, TEXT_GOLD)
	hand_num.position = Vector2(7.0, 3.0)
	hand_num.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	hand_btn.add_child(hand_num)

	hbox.add_child(hand_btn)
	_hotbar_buttons["none"] = hand_btn

	_hotbar_divider = ColorRect.new()
	_hotbar_divider.custom_minimum_size = Vector2(1.0, 26.0)
	_hotbar_divider.color = Color(1.0, 1.0, 1.0, 0.13)
	_hotbar_divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hotbar_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_hotbar_divider)

	_hotbar_bag_btn = Button.new()
	_hotbar_bag_btn.text = "B\n背包"
	_hotbar_bag_btn.custom_minimum_size = Vector2(48.0, 46.0)
	_hotbar_bag_btn.focus_mode = Control.FOCUS_NONE
	_hotbar_bag_btn.add_theme_font_size_override("font_size", 9)
	_apply_hotbar_slot_style(_hotbar_bag_btn, false)
	_hotbar_bag_btn.add_theme_color_override("font_color", TEXT_MINT)
	_hotbar_bag_btn.add_theme_color_override("font_hover_color", TEXT_WHITE)
	_hotbar_bag_btn.add_theme_color_override("font_pressed_color", TEXT_WHITE)
	_hotbar_bag_btn.pressed.connect(func() -> void:
		if is_backpack_open:
			close_backpack()
		else:
			open_backpack()
	)
	hbox.add_child(_hotbar_bag_btn)
	highlight_tool("axe")


func set_v3_tool_mode(enabled: bool) -> void:
	var legacy_tools: Array[String] = ["axe", "pickaxe", "crowbar"]
	for tid: String in legacy_tools:
		if _hotbar_buttons.has(tid):
			(_hotbar_buttons[tid] as Control).visible = not enabled
	if _hotbar_divider != null:
		_hotbar_divider.visible = not enabled
	if _hotbar_bag_btn != null:
		_hotbar_bag_btn.visible = not enabled
	if _controls_help_lbl != null:
		_controls_help_lbl.text = "操作说明" if enabled else "键位与采集手册"
	for ctrl: Control in _controls_f3_group:
		ctrl.visible = not enabled


func highlight_tool(tool_id: String) -> void:
	current_tool_id = tool_id
	for tid: String in _hotbar_buttons:
		var btn: Button = _hotbar_buttons[tid]
		_apply_hotbar_slot_style(btn, tid == tool_id)


func _build_backpack_modal() -> void:
	_backpack_overlay = ColorRect.new()
	_backpack_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backpack_overlay.color = Color(0.03, 0.05, 0.09, 0.62)
	_backpack_overlay.visible = false
	add_child(_backpack_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backpack_overlay.add_child(center)

	_backpack_card = PanelContainer.new()
	_backpack_card.custom_minimum_size = Vector2(540, 560)
	_backpack_card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.07, 0.10, 0.15, 0.97), Color(0.98, 0.84, 0.52, 0.52), 18, 22, 18)
	)
	center.add_child(_backpack_card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	_backpack_card.add_child(root_v)

	var hdr := HBoxContainer.new()
	root_v.add_child(hdr)

	var title := Label.new()
	title.text = "背包（点击查看物品或切换工具）"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", TEXT_WHITE)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "关闭 (B / ESC)"
	close_btn.custom_minimum_size = Vector2(116, 32)
	close_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(close_btn, Color(0.18, 0.23, 0.32, 0.96), Color(1.0, 1.0, 1.0, 0.32), TEXT_WHITE, 8, 10, 4)
	close_btn.pressed.connect(func() -> void: close_backpack())
	hdr.add_child(close_btn)

	# Traditional 5x4 graphical inventory grid (20 square slots)
	var grid_center := CenterContainer.new()
	grid_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(grid_center)

	_backpack_grid = GridContainer.new()
	_backpack_grid.columns = 5
	_backpack_grid.add_theme_constant_override("h_separation", 8)
	_backpack_grid.add_theme_constant_override("v_separation", 8)
	grid_center.add_child(_backpack_grid)

	# Selected item inspection bar at the bottom
	var detail_panel := PanelContainer.new()
	detail_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.05, 0.08, 0.12, 0.94), Color(1.0, 1.0, 1.0, 0.20), 12, 14, 12)
	)
	root_v.add_child(detail_panel)

	var det_h := HBoxContainer.new()
	det_h.add_theme_constant_override("separation", 14)
	detail_panel.add_child(det_h)

	_backpack_detail_icon = TextureRect.new()
	_backpack_detail_icon.custom_minimum_size = Vector2(56, 56)
	_backpack_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_backpack_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	det_h.add_child(_backpack_detail_icon)

	var det_v := VBoxContainer.new()
	det_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det_v.add_theme_constant_override("separation", 3)
	det_h.add_child(det_v)

	_backpack_detail_title = Label.new()
	_backpack_detail_title.add_theme_font_size_override("font_size", 16)
	_backpack_detail_title.add_theme_color_override("font_color", TEXT_WHITE)
	det_v.add_child(_backpack_detail_title)

	_backpack_detail_sub = Label.new()
	_backpack_detail_sub.add_theme_font_size_override("font_size", 12)
	_backpack_detail_sub.add_theme_color_override("font_color", TEXT_GOLD)
	det_v.add_child(_backpack_detail_sub)

	_backpack_detail_desc = Label.new()
	_backpack_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_backpack_detail_desc.add_theme_font_size_override("font_size", 13)
	_backpack_detail_desc.add_theme_color_override("font_color", TEXT_BRIGHT)
	det_v.add_child(_backpack_detail_desc)


func open_backpack() -> void:
	is_backpack_open = true
	_backpack_overlay.visible = true
	_crosshair.visible = false
	_backpack_selected_id = current_tool_id
	_rebuild_backpack_contents()


func close_backpack() -> void:
	if not is_backpack_open:
		return
	is_backpack_open = false
	_backpack_overlay.visible = false
	if not is_onboarding_open and not is_wish_open and not is_story_complete_open and not is_mailbox_open:
		_crosshair.visible = true
	backpack_closed.emit()


func update_backpack_relics(relics: Array) -> void:
	_cached_relics = relics.duplicate()
	if is_backpack_open:
		_rebuild_backpack_contents()


func _rebuild_backpack_contents() -> void:
	if _backpack_grid == null:
		return
	for c in _backpack_grid.get_children():
		c.queue_free()

	# Build ordered list of occupied slots: 4 starter tools -> collected materials -> collected relics
	var slot_entries: Array[Dictionary] = []
	for tid: String in BackpackData.TOOL_ORDER:
		var tdef := BackpackData.get_tool_def(tid)
		slot_entries.append({
			"kind": "tool",
			"id": tid,
			"name": str(tdef["name"]),
			"short": str(tdef["shortName"]),
			"topTag": str(int(tdef["slot"])),
			"botTag": "手持" if tid == current_tool_id else "工具",
			"equipped": tid == current_tool_id,
		})
	for mat_id: String in CraftApi.MATERIAL_IDS:
		var cnt := int(_cached_inventory.get(mat_id, 0))
		if cnt > 0:
			var meta: Dictionary = BackpackData.MATERIAL_BACKPACK_META.get(mat_id, {})
			slot_entries.append({
				"kind": "material",
				"id": mat_id,
				"name": str(meta.get("name", CraftApi.get_material_name(mat_id))),
				"short": str(meta.get("name", "")),
				"topTag": "",
				"botTag": "×%d" % cnt,
				"count": cnt,
			})
	for rid_v in _cached_relics:
		var rid := str(rid_v)
		var rdef: Dictionary = BackpackData.RELIC_DEFS.get(rid, {})
		if not rdef.is_empty():
			slot_entries.append({
				"kind": "relic",
				"id": rid,
				"name": str(rdef["name"]),
				"short": "奇物",
				"topTag": "★",
				"botTag": "奇物",
			})

	# Render 20 traditional square slots (5 columns x 4 rows)
	var total_slots := maxi(20, slot_entries.size())
	for idx in range(total_slots):
		if idx < slot_entries.size():
			var entry: Dictionary = slot_entries[idx]
			var eid := str(entry["id"])
			var is_tool := str(entry["kind"]) == "tool"
			var is_equipped := bool(entry.get("equipped", false))
			var is_sel := eid == _backpack_selected_id

			var btn := Button.new()
			btn.custom_minimum_size = Vector2(88, 88)
			btn.clip_contents = true
			if is_equipped:
				_style_action_button(btn, Color(0.30, 0.23, 0.12, 0.98), Color(1.0, 0.84, 0.42, 1.0), TEXT_WHITE, 10, 4, 4)
			elif is_sel:
				_style_action_button(btn, Color(0.18, 0.25, 0.35, 0.96), Color(0.68, 0.92, 1.0, 0.90), TEXT_WHITE, 10, 4, 4)
			else:
				_style_action_button(btn, Color(0.11, 0.15, 0.22, 0.94), Color(1.0, 1.0, 1.0, 0.22), TEXT_BRIGHT, 10, 4, 4)

			var icon_tr := TextureRect.new()
			icon_tr.texture = ItemIcons.get_icon(eid)
			icon_tr.set_anchors_preset(Control.PRESET_CENTER)
			icon_tr.offset_left = -26
			icon_tr.offset_right = 26
			icon_tr.offset_top = -30
			icon_tr.offset_bottom = 22
			icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(icon_tr)

			var top_tag := str(entry.get("topTag", ""))
			if not top_tag.is_empty():
				var tl := Label.new()
				tl.text = top_tag
				tl.position = Vector2(7, 4)
				tl.add_theme_font_size_override("font_size", 12)
				tl.add_theme_color_override("font_color", TEXT_GOLD)
				tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				btn.add_child(tl)

			var short_l := Label.new()
			short_l.text = str(entry.get("short", ""))
			short_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			short_l.offset_left = 6
			short_l.offset_top = -20
			short_l.offset_right = 56
			short_l.offset_bottom = -3
			short_l.add_theme_font_size_override("font_size", 11)
			short_l.add_theme_color_override("font_color", TEXT_BRIGHT)
			short_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(short_l)

			var bot_l := Label.new()
			bot_l.text = str(entry.get("botTag", ""))
			bot_l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			bot_l.offset_left = -46
			bot_l.offset_right = -6
			bot_l.offset_top = -20
			bot_l.offset_bottom = -3
			bot_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			bot_l.add_theme_font_size_override("font_size", 12)
			bot_l.add_theme_color_override("font_color", TEXT_GOLD if is_equipped else TEXT_MINT)
			bot_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(bot_l)

			btn.pressed.connect(func() -> void:
				_backpack_selected_id = eid
				if is_tool:
					tool_selected.emit("none" if is_equipped else eid)
				_rebuild_backpack_contents()
			)
			_backpack_grid.add_child(btn)
		else:
			# Empty recessed inventory slot
			var empty_slot := PanelContainer.new()
			empty_slot.custom_minimum_size = Vector2(88, 88)
			empty_slot.add_theme_stylebox_override(
				"panel",
				_make_glass_style(Color(0.05, 0.08, 0.12, 0.72), Color(1.0, 1.0, 1.0, 0.10), 10, 4, 4)
			)
			_backpack_grid.add_child(empty_slot)

	_update_backpack_detail_bar()


func _update_backpack_detail_bar() -> void:
	if _backpack_detail_icon == null:
		return
	var sid := _backpack_selected_id
	_backpack_detail_icon.texture = ItemIcons.get_icon(sid)
	if sid == "none":
		_backpack_detail_title.text = "空手"
		_backpack_detail_sub.text = "按 5 或再按一次当前工具键"
		_backpack_detail_desc.text = "收起手中的工具"
	elif BackpackData.TOOL_DEFS.has(sid):
		var tdef := BackpackData.get_tool_def(sid)
		var eq := "（当前手持，再次点击可收起为空手）" if sid == current_tool_id else "（左键点击格子即可切换手持）"
		_backpack_detail_title.text = "%s %s" % [str(tdef["name"]), eq]
		_backpack_detail_sub.text = "快捷栏槽位：数字键 %d" % int(tdef["slot"])
		_backpack_detail_desc.text = str(tdef["desc"])
	elif BackpackData.MATERIAL_BACKPACK_META.has(sid):
		var meta: Dictionary = BackpackData.MATERIAL_BACKPACK_META[sid]
		var cnt := int(_cached_inventory.get(sid, 0))
		_backpack_detail_title.text = "%s（库存：%d）" % [str(meta["name"]), cnt]
		_backpack_detail_sub.text = "对应工具：%s    采集来源：%s" % [str(meta["tool"]), str(meta["source"])]
		_backpack_detail_desc.text = str(meta["desc"])
	elif BackpackData.RELIC_DEFS.has(sid):
		var rdef: Dictionary = BackpackData.RELIC_DEFS[sid]
		_backpack_detail_title.text = "途中找到的物品：%s" % str(rdef["name"])
		_backpack_detail_sub.text = "已收藏于随身背包"
		_backpack_detail_desc.text = str(rdef["desc"])
	else:
		_backpack_detail_title.text = "点击任意格子查看物品"
		_backpack_detail_sub.text = "左键点击工具图标即可立即切换手持"
		_backpack_detail_desc.text = ""


func _build_mailbox_modal() -> void:
	_mailbox_overlay = ColorRect.new()
	_mailbox_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mailbox_overlay.color = Color(0.03, 0.05, 0.09, 0.56)
	_mailbox_overlay.visible = false
	add_child(_mailbox_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mailbox_overlay.add_child(center)

	_mailbox_card = PanelContainer.new()
	_mailbox_card.custom_minimum_size = Vector2(540, 0)
	_mailbox_card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.08, 0.10, 0.15, 0.96), Color(1.0, 0.84, 0.50, 0.56), 18, 24, 20)
	)
	center.add_child(_mailbox_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_mailbox_card.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)

	_mailbox_sender_lbl = Label.new()
	_mailbox_sender_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mailbox_sender_lbl.add_theme_font_size_override("font_size", 13)
	_mailbox_sender_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	hdr.add_child(_mailbox_sender_lbl)

	var close_btn := Button.new()
	close_btn.text = "收起信件 (ESC)"
	close_btn.custom_minimum_size = Vector2(110, 32)
	close_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(close_btn, Color(0.18, 0.23, 0.32, 0.96), Color(1.0, 1.0, 1.0, 0.30), TEXT_WHITE, 8, 10, 4)
	close_btn.pressed.connect(func() -> void: close_mailbox())
	hdr.add_child(close_btn)

	_mailbox_title_lbl = Label.new()
	_mailbox_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mailbox_title_lbl.add_theme_font_size_override("font_size", 20)
	_mailbox_title_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_mailbox_title_lbl)

	_mailbox_body_lbl = Label.new()
	_mailbox_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mailbox_body_lbl.add_theme_font_size_override("font_size", 14)
	_mailbox_body_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	v.add_child(_mailbox_body_lbl)

	_mailbox_goal_lbl = Label.new()
	_mailbox_goal_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mailbox_goal_lbl.add_theme_font_size_override("font_size", 14)
	_mailbox_goal_lbl.add_theme_color_override("font_color", TEXT_MINT)
	v.add_child(_mailbox_goal_lbl)

	_mailbox_reward_lbl = Label.new()
	_mailbox_reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mailbox_reward_lbl.add_theme_font_size_override("font_size", 13)
	_mailbox_reward_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(_mailbox_reward_lbl)

	_mailbox_clue_panel = PanelContainer.new()
	_mailbox_clue_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.16, 0.13, 0.08, 0.86), Color(1.0, 0.80, 0.48, 0.50), 10, 12, 9)
	)
	_mailbox_clue_panel.visible = false
	v.add_child(_mailbox_clue_panel)

	var clue_v := VBoxContainer.new()
	clue_v.add_theme_constant_override("separation", 5)
	_mailbox_clue_panel.add_child(clue_v)

	var clue_title := Label.new()
	clue_title.text = "昨夜的线索"
	clue_title.add_theme_font_size_override("font_size", 12)
	clue_title.add_theme_color_override("font_color", TEXT_GOLD)
	clue_v.add_child(clue_title)

	_mailbox_clue_lbl = Label.new()
	_mailbox_clue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mailbox_clue_lbl.add_theme_font_size_override("font_size", 13)
	_mailbox_clue_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	clue_v.add_child(_mailbox_clue_lbl)

	_mailbox_claim_btn = Button.new()
	_mailbox_claim_btn.custom_minimum_size = Vector2(0, 44)
	_mailbox_claim_btn.add_theme_font_size_override("font_size", 15)
	_mailbox_claim_btn.pressed.connect(func() -> void: mailbox_claim_clicked.emit())
	v.add_child(_mailbox_claim_btn)


func open_mailbox(status: Dictionary) -> void:
	if status.is_empty():
		return
	var order: Dictionary = status["order"]
	var prog := int(status.get("progress", 0))
	var tgt := int(status.get("target", 1))
	var ready := bool(status.get("ready", false))
	_mailbox_sender_lbl.text = "门前旧木信箱  来信人：%s" % str(order.get("sender", "路过的旅人"))
	_mailbox_title_lbl.text = str(order.get("title", "旅人来信"))
	_mailbox_body_lbl.text = str(order.get("body", ""))
	_mailbox_goal_lbl.text = "%s（%d/%d）" % [str(order.get("goalText", "")), prog, tgt]
	var target_hint := str(status.get("targetHint", ""))
	if not target_hint.is_empty():
		_mailbox_goal_lbl.text += "\n目标旧迹：%s" % target_hint

	var rew_parts: PackedStringArray = []
	for r_v in order.get("rewards", []):
		if r_v is Dictionary:
			rew_parts.append("%s ×%d" % [CraftApi.get_material_name(str(r_v["materialId"])), int(r_v["count"])])
	_mailbox_reward_lbl.text = "回礼材料：%s" % "、".join(rew_parts)

	_mailbox_claim_btn.disabled = not ready
	if ready:
		_mailbox_claim_btn.text = "交付并把回礼材料收入背包"
		_style_action_button(_mailbox_claim_btn, Color(0.86, 0.62, 0.30, 0.96), Color(1.0, 0.88, 0.62, 0.86), TEXT_DARK, 10, 14, 8)
	else:
		_mailbox_claim_btn.text = "完成委托后再来领报酬"
		_style_action_button(_mailbox_claim_btn, Color(0.14, 0.18, 0.25, 0.85), Color(1.0, 1.0, 1.0, 0.18), Color(0.75, 0.80, 0.86), 10, 14, 8)

	if status.get("letter", false):
		_mailbox_goal_lbl.text = "附上松林压花画图纸"
		_mailbox_reward_lbl.text = "画可以直接挂，原来的委托还在信箱里"
		_mailbox_claim_btn.text = "收下图纸  (%s / 手柄 X)" % Keybindings.label("interact")
	_mailbox_clue_panel.visible = not str(status.get("clueText", "")).is_empty()
	if _mailbox_clue_panel.visible:
		_mailbox_clue_lbl.text = str(status.get("clueText", ""))
	is_mailbox_open = true
	_mailbox_overlay.visible = true
	_crosshair.visible = false


func close_mailbox() -> void:
	if not is_mailbox_open:
		return
	is_mailbox_open = false
	_mailbox_overlay.visible = false
	if not is_onboarding_open and not is_wish_open and not is_story_complete_open and not is_backpack_open:
		_crosshair.visible = true
	mailbox_closed.emit()


func set_night_note(note: String, morning: bool = false) -> void:
	# Keep the morning result above the task, and evening reminders in the footer.
	var column := _night_note.get_parent()
	column.move_child(_night_note, 0 if morning else column.get_child_count() - 1)
	_night_note.add_theme_font_size_override("font_size", 17 if morning else 13)
	_night_note.add_theme_color_override("font_color", Color(0.14, 0.09, 0.04) if morning else TEXT_GOLD)
	if morning:
		_night_note.add_theme_stylebox_override("normal", _make_glass_style(
			Color(1.0, 0.84, 0.56, 0.96), TEXT_GOLD, 5, 10, 7))
		_night_note.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	else:
		_night_note.remove_theme_stylebox_override("normal")
		_night_note.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.38))
	_night_note.text = note
	_night_note.visible = not note.is_empty()
	call_deferred("_fit_quest_panel_to_content")


func open_evening_summary(data: Dictionary) -> void:
	# Give priority to one actionable reminder. Keep the task visible.
	var note := str(data.get("flowerNote", ""))
	if note.is_empty():
		if data.get("hasLetter", false):
			note = "明早去信箱取阿远的压花画图纸"
		elif data.get("mailReady", false):
			note = "明早去信箱取回礼"
		else:
			note = str(data.get("cluePreview", ""))
	set_night_note(note)


func _build_reading_modal() -> void:
	_reading_overlay = ColorRect.new()
	_reading_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reading_overlay.color = Color(0.03, 0.03, 0.04, 0.52)
	_reading_overlay.visible = false
	add_child(_reading_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reading_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.16, 0.14, 0.11, 0.96), Color(0.92, 0.82, 0.62, 0.50), 12, 26, 22)
	)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	_reading_kicker_lbl = Label.new()
	_reading_kicker_lbl.add_theme_font_size_override("font_size", 12)
	_reading_kicker_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(_reading_kicker_lbl)

	_reading_title_lbl = Label.new()
	_reading_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reading_title_lbl.add_theme_font_size_override("font_size", 21)
	_reading_title_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_reading_title_lbl)

	_reading_body_lbl = Label.new()
	_reading_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reading_body_lbl.add_theme_font_size_override("font_size", 15)
	_reading_body_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	v.add_child(_reading_body_lbl)

	_reading_footer_lbl = Label.new()
	_reading_footer_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reading_footer_lbl.add_theme_font_size_override("font_size", 13)
	_reading_footer_lbl.add_theme_color_override("font_color", TEXT_MINT)
	v.add_child(_reading_footer_lbl)

	_reading_close_btn = Button.new()
	_reading_close_btn.custom_minimum_size = Vector2(0, 42)
	_reading_close_btn.add_theme_font_size_override("font_size", 14)
	_reading_close_btn.pressed.connect(func() -> void: close_reading())
	v.add_child(_reading_close_btn)


func open_reading(data: Dictionary) -> void:
	if data.is_empty():
		return
	_reading_kicker_lbl.text = str(data.get("kicker", "手写便签"))
	_reading_title_lbl.text = str(data.get("title", "一张旧便签"))
	_reading_body_lbl.text = str(data.get("body", ""))
	_reading_footer_lbl.text = str(data.get("footer", ""))
	_reading_footer_lbl.visible = not _reading_footer_lbl.text.is_empty()
	_reading_close_btn.text = str(data.get("closeText", "把纸页轻轻折好 (E / ESC)"))
	_style_action_button(_reading_close_btn, Color(0.80, 0.60, 0.36, 0.96), Color(1.0, 0.88, 0.62, 0.86), TEXT_DARK, 10, 14, 8)
	is_reading_open = true
	_reading_overlay.visible = true
	_crosshair.visible = false


func close_reading() -> void:
	if not is_reading_open:
		return
	is_reading_open = false
	_reading_overlay.visible = false
	if not is_onboarding_open and not is_wish_open and not is_story_complete_open and not is_backpack_open and not is_mailbox_open and not is_radio_open and not is_visitor_open:
		_crosshair.visible = true
	reading_closed.emit()


func _build_radio_modal() -> void:
	_radio_overlay = ColorRect.new()
	_radio_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radio_overlay.color = Color(0.02, 0.03, 0.05, 0.55)
	_radio_overlay.visible = false
	add_child(_radio_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_radio_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.09, 0.08, 0.07, 0.96), Color(1.0, 0.76, 0.44, 0.52), 16, 24, 20)
	)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var hdr := Label.new()
	hdr.text = "短波收音机"
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(hdr)

	_radio_now_lbl = Label.new()
	_radio_now_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_now_lbl.add_theme_font_size_override("font_size", 19)
	_radio_now_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_radio_now_lbl)

	var hint := Label.new()
	hint.text = "关掉面板不会停播，找到磁带能收听新频道"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", TEXT_BRIGHT)
	v.add_child(hint)

	v.add_child(_make_hud_rule(Color(1.0, 0.76, 0.44, 0.24)))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_radio_list = VBoxContainer.new()
	_radio_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_radio_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_radio_list)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	v.add_child(btn_row)

	_radio_stop_btn = Button.new()
	_radio_stop_btn.text = "关闭电台"
	_radio_stop_btn.custom_minimum_size = Vector2(130, 38)
	_radio_stop_btn.add_theme_font_size_override("font_size", 14)
	_radio_stop_btn.pressed.connect(func() -> void: radio_channel_selected.emit(""))
	btn_row.add_child(_radio_stop_btn)

	var close_btn := Button.new()
	close_btn.text = "留着电波，关上面板 (ESC)"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.custom_minimum_size = Vector2(0, 38)
	close_btn.add_theme_font_size_override("font_size", 14)
	_style_action_button(close_btn, Color(0.20, 0.24, 0.32, 0.96), Color(1.0, 1.0, 1.0, 0.28), TEXT_WHITE, 8, 10, 6)
	close_btn.pressed.connect(func() -> void: close_radio())
	btn_row.add_child(close_btn)


func open_radio(channels: Array, active_channel_id: String) -> void:
	for child in _radio_list.get_children():
		_radio_list.remove_child(child)
		child.queue_free()
	var active_title := ""
	for ch_v in channels:
		if not (ch_v is Dictionary):
			continue
		var ch: Dictionary = ch_v
		var cid := str(ch.get("id", ""))
		var is_active := cid == active_channel_id
		if is_active:
			active_title = str(ch.get("title", "电台"))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 38)
		btn.add_theme_font_size_override("font_size", 14)
		var sub := str(ch.get("subtitle", ""))
		btn.text = str(ch.get("title", "频道")) + ("\n" + sub if not sub.is_empty() else "")
		if is_active:
			_style_action_button(btn, Color(0.86, 0.60, 0.28, 0.96), Color(1.0, 0.88, 0.62, 0.88), TEXT_DARK, 8, 12, 6)
		else:
			_style_action_button(btn, Color(0.16, 0.19, 0.25, 0.92), Color(1.0, 1.0, 1.0, 0.22), TEXT_WHITE, 8, 12, 6)
		btn.pressed.connect(func() -> void: radio_channel_selected.emit(cid))
		_radio_list.add_child(btn)

	if active_title.is_empty():
		_radio_now_lbl.text = "转动旋钮选台"
		_style_action_button(_radio_stop_btn, Color(0.14, 0.16, 0.20, 0.8), Color(1.0, 1.0, 1.0, 0.16), Color(0.72, 0.76, 0.82), 8, 10, 6)
	else:
		_radio_now_lbl.text = "正在播放：%s" % active_title
		_style_action_button(_radio_stop_btn, Color(0.40, 0.24, 0.20, 0.94), Color(0.98, 0.62, 0.48, 0.7), Color(0.98, 0.92, 0.86), 8, 10, 6)

	is_radio_open = true
	_radio_overlay.visible = true
	_crosshair.visible = false


func close_radio() -> void:
	if not is_radio_open:
		return
	is_radio_open = false
	_radio_overlay.visible = false
	if not is_onboarding_open and not is_wish_open and not is_story_complete_open and not is_backpack_open and not is_mailbox_open and not is_reading_open and not is_visitor_open:
		_crosshair.visible = true
	radio_closed.emit()


func _build_visitor_modal() -> void:
	_visitor_overlay = ColorRect.new()
	_visitor_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visitor_overlay.color = Color(0.03, 0.04, 0.06, 0.52)
	_visitor_overlay.visible = false
	add_child(_visitor_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visitor_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.10, 0.10, 0.09, 0.96), Color(0.94, 0.74, 0.42, 0.50), 16, 24, 20)
	)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	_visitor_kicker_lbl = Label.new()
	_visitor_kicker_lbl.add_theme_font_size_override("font_size", 13)
	_visitor_kicker_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(_visitor_kicker_lbl)

	_visitor_title_lbl = Label.new()
	_visitor_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_visitor_title_lbl.add_theme_font_size_override("font_size", 20)
	_visitor_title_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_visitor_title_lbl)

	_visitor_body_lbl = Label.new()
	_visitor_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_visitor_body_lbl.add_theme_font_size_override("font_size", 14)
	_visitor_body_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	v.add_child(_visitor_body_lbl)

	_visitor_offer_lbl = Label.new()
	_visitor_offer_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_visitor_offer_lbl.add_theme_font_size_override("font_size", 14)
	_visitor_offer_lbl.add_theme_color_override("font_color", TEXT_MINT)
	v.add_child(_visitor_offer_lbl)

	_visitor_trade_btn = Button.new()
	_visitor_trade_btn.custom_minimum_size = Vector2(0, 44)
	_visitor_trade_btn.add_theme_font_size_override("font_size", 15)
	_visitor_trade_btn.pressed.connect(func() -> void: visitor_trade_clicked.emit())
	v.add_child(_visitor_trade_btn)

	_visitor_leave_btn = Button.new()
	_visitor_leave_btn.text = "只是打声招呼，目送旅人歇息 (ESC)"
	_visitor_leave_btn.custom_minimum_size = Vector2(0, 38)
	_visitor_leave_btn.add_theme_font_size_override("font_size", 14)
	_style_action_button(_visitor_leave_btn, Color(0.18, 0.22, 0.30, 0.94), Color(1.0, 1.0, 1.0, 0.24), TEXT_WHITE, 8, 10, 6)
	_visitor_leave_btn.pressed.connect(func() -> void: close_visitor())
	v.add_child(_visitor_leave_btn)


func open_visitor(data: Dictionary) -> void:
	if data.is_empty():
		return
	_visitor_kicker_lbl.text = str(data.get("kicker", "院前篝火旁的旅人"))
	_visitor_title_lbl.text = str(data.get("title", "旅人来访"))
	_visitor_body_lbl.text = str(data.get("body", ""))
	_visitor_offer_lbl.text = str(data.get("offerText", ""))
	var can_trade := bool(data.get("canTrade", false))
	_visitor_trade_btn.disabled = not can_trade
	_visitor_trade_btn.text = str(data.get("tradeLabel", "以物易物"))
	if can_trade:
		_style_action_button(_visitor_trade_btn, Color(0.86, 0.62, 0.30, 0.96), Color(1.0, 0.88, 0.62, 0.86), TEXT_DARK, 10, 14, 8)
	else:
		_style_action_button(_visitor_trade_btn, Color(0.14, 0.18, 0.25, 0.85), Color(1.0, 1.0, 1.0, 0.18), Color(0.75, 0.80, 0.86), 10, 14, 8)
	is_visitor_open = true
	_visitor_overlay.visible = true
	_crosshair.visible = false


func close_visitor() -> void:
	if not is_visitor_open:
		return
	is_visitor_open = false
	_visitor_overlay.visible = false
	if not is_onboarding_open and not is_wish_open and not is_story_complete_open and not is_backpack_open and not is_mailbox_open and not is_reading_open and not is_radio_open:
		_crosshair.visible = true
	visitor_closed.emit()


func _build_radio_caption() -> void:
	_radio_caption_panel = PanelContainer.new()
	_radio_caption_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_radio_caption_panel.offset_left = -340
	_radio_caption_panel.offset_right = 340
	_radio_caption_panel.offset_top = -238
	_radio_caption_panel.offset_bottom = -196
	_radio_caption_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.10, 0.09, 0.07, 0.80), Color(1.0, 0.78, 0.46, 0.40), 14, 16, 6)
	)
	_radio_caption_panel.visible = false
	_radio_caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_radio_caption_panel)

	_radio_caption_lbl = Label.new()
	_radio_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radio_caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_caption_lbl.add_theme_font_size_override("font_size", 13)
	_radio_caption_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.80))
	_radio_caption_panel.add_child(_radio_caption_lbl)


func set_radio_caption(text: String) -> void:
	if _radio_caption_panel == null:
		return
	if text.is_empty():
		_radio_caption_panel.visible = false
		return
	_radio_caption_lbl.text = text
	_radio_caption_panel.visible = true


func _build_phone_panel() -> void:
	_phone_panel = PanelContainer.new()
	_phone_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_phone_panel.offset_left = -356
	_phone_panel.offset_right = -24
	_phone_panel.offset_top = -300
	_phone_panel.offset_bottom = 300
	_phone_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.05, 0.06, 0.08, 0.97), Color(0.66, 0.82, 0.74, 0.45), 18, 18, 14))
	_phone_panel.visible = false
	add_child(_phone_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_phone_panel.add_child(v)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	v.add_child(header)
	var title := Label.new()
	title.text = "手机"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", TEXT_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "收起"
	close_btn.custom_minimum_size = Vector2(64, 32)
	close_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(close_btn, Color(0.16, 0.19, 0.25, 0.92), Color(1.0, 1.0, 1.0, 0.22), TEXT_WHITE, 8, 10, 5)
	close_btn.pressed.connect(func() -> void: close_phone())
	header.add_child(close_btn)

	_phone_call_box = VBoxContainer.new()
	_phone_call_box.add_theme_constant_override("separation", 6)
	v.add_child(_phone_call_box)
	_phone_caller_lbl = Label.new()
	_phone_caller_lbl.add_theme_font_size_override("font_size", 17)
	_phone_caller_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	_phone_call_box.add_child(_phone_caller_lbl)
	_phone_call_status_lbl = Label.new()
	_phone_call_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phone_call_status_lbl.add_theme_font_size_override("font_size", 13)
	_phone_call_status_lbl.add_theme_color_override("font_color", TEXT_MINT)
	_phone_call_box.add_child(_phone_call_status_lbl)
	var call_row := HBoxContainer.new()
	call_row.add_theme_constant_override("separation", 8)
	_phone_call_box.add_child(call_row)
	_phone_accept_btn = Button.new()
	_phone_accept_btn.text = "接听"
	_phone_accept_btn.custom_minimum_size = Vector2(96, 36)
	_phone_accept_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phone_accept_btn.add_theme_font_size_override("font_size", 14)
	_style_action_button(_phone_accept_btn, Color(0.20, 0.42, 0.30, 0.96), Color(0.66, 0.82, 0.74, 0.6), TEXT_WHITE, 8, 10, 6)
	_phone_accept_btn.pressed.connect(func() -> void: phone_call_accepted.emit())
	call_row.add_child(_phone_accept_btn)
	_phone_decline_btn = Button.new()
	_phone_decline_btn.text = "挂断"
	_phone_decline_btn.custom_minimum_size = Vector2(96, 36)
	_phone_decline_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phone_decline_btn.add_theme_font_size_override("font_size", 14)
	_style_action_button(_phone_decline_btn, Color(0.40, 0.24, 0.20, 0.94), Color(0.98, 0.62, 0.48, 0.7), TEXT_WHITE, 8, 10, 6)
	_phone_decline_btn.pressed.connect(func() -> void: phone_call_declined.emit())
	call_row.add_child(_phone_decline_btn)
	_phone_call_box.visible = false

	var sms_hdr := Label.new()
	sms_hdr.text = "短信"
	sms_hdr.add_theme_font_size_override("font_size", 13)
	sms_hdr.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(sms_hdr)

	var sms_scroll := ScrollContainer.new()
	sms_scroll.custom_minimum_size = Vector2(0, 152)
	sms_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sms_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sms_scroll)
	_phone_sms_list = VBoxContainer.new()
	_phone_sms_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phone_sms_list.add_theme_constant_override("separation", 6)
	sms_scroll.add_child(_phone_sms_list)

	v.add_child(_make_hud_rule(Color(0.66, 0.82, 0.74, 0.25)))

	_phone_commission_lbl = Label.new()
	_phone_commission_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phone_commission_lbl.add_theme_font_size_override("font_size", 14)
	_phone_commission_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_phone_commission_lbl)

	_phone_wallet_lbl = Label.new()
	_phone_wallet_lbl.add_theme_font_size_override("font_size", 15)
	_phone_wallet_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(_phone_wallet_lbl)

	var shop_btn := Button.new()
	shop_btn.text = "打开家具商店"
	shop_btn.custom_minimum_size = Vector2(0, 38)
	shop_btn.add_theme_font_size_override("font_size", 14)
	_style_action_button(shop_btn, Color(0.20, 0.24, 0.32, 0.96), Color(1.0, 1.0, 1.0, 0.28), TEXT_WHITE, 8, 10, 6)
	shop_btn.pressed.connect(func() -> void: phone_shop_requested.emit())
	v.add_child(shop_btn)

	var album_lbl := Label.new()
	album_lbl.text = "装修相册"
	album_lbl.add_theme_font_size_override("font_size", 13)
	album_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(album_lbl)
	var album_row := HBoxContainer.new()
	album_row.add_theme_constant_override("separation", 8)
	v.add_child(album_row)
	for pair: Array in [[0, _phone_before_tex], [1, _phone_after_tex]]:
		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(148, 84)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		album_row.add_child(tex)
		if int(pair[0]) == 0:
			_phone_before_tex = tex
		else:
			_phone_after_tex = tex

	_phone_incoming_panel = PanelContainer.new()
	_phone_incoming_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_phone_incoming_panel.offset_left = -336
	_phone_incoming_panel.offset_right = -24
	_phone_incoming_panel.offset_top = -126
	_phone_incoming_panel.offset_bottom = -24
	_phone_incoming_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.05, 0.08, 0.09, 0.95), Color(0.56, 0.86, 0.72, 0.65), 14, 16, 12))
	_phone_incoming_panel.visible = false
	add_child(_phone_incoming_panel)
	var inc_v := VBoxContainer.new()
	inc_v.add_theme_constant_override("separation", 4)
	_phone_incoming_panel.add_child(inc_v)
	_phone_incoming_lbl = Label.new()
	_phone_incoming_lbl.add_theme_font_size_override("font_size", 16)
	_phone_incoming_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	inc_v.add_child(_phone_incoming_lbl)
	_phone_incoming_hint_lbl = Label.new()
	_phone_incoming_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phone_incoming_hint_lbl.add_theme_font_size_override("font_size", 13)
	_phone_incoming_hint_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	inc_v.add_child(_phone_incoming_hint_lbl)


func _build_call_dialog() -> void:
	_call_dialog_panel = PanelContainer.new()
	_call_dialog_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_call_dialog_panel.offset_left = -340
	_call_dialog_panel.offset_right = 340
	_call_dialog_panel.offset_top = -196
	_call_dialog_panel.offset_bottom = -74
	_call_dialog_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.04, 0.06, 0.08, 0.92), Color(0.58, 0.84, 0.72, 0.55), 14, 20, 14)
	)
	_call_dialog_panel.visible = false
	add_child(_call_dialog_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_call_dialog_panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(9, 9)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = Color(0.42, 0.88, 0.62)
	top.add_child(dot)
	_call_dialog_speaker_lbl = Label.new()
	_call_dialog_speaker_lbl.add_theme_font_size_override("font_size", 15)
	_call_dialog_speaker_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	_call_dialog_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_call_dialog_speaker_lbl)
	_call_dialog_hangup_btn = Button.new()
	_call_dialog_hangup_btn.text = "挂断"
	_call_dialog_hangup_btn.custom_minimum_size = Vector2(68, 28)
	_call_dialog_hangup_btn.add_theme_font_size_override("font_size", 12)
	_style_action_button(_call_dialog_hangup_btn, Color(0.38, 0.22, 0.19, 0.90), Color(0.96, 0.60, 0.48, 0.6), TEXT_WHITE, 7, 10, 4)
	_call_dialog_hangup_btn.pressed.connect(func() -> void: phone_call_declined.emit())
	top.add_child(_call_dialog_hangup_btn)

	_call_dialog_line_lbl = Label.new()
	_call_dialog_line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_call_dialog_line_lbl.custom_minimum_size = Vector2(0, 44)
	_call_dialog_line_lbl.add_theme_font_size_override("font_size", 16)
	_call_dialog_line_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_call_dialog_line_lbl)

	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 10)
	v.add_child(bot)
	_call_dialog_hint_lbl = Label.new()
	_call_dialog_hint_lbl.add_theme_font_size_override("font_size", 12)
	_call_dialog_hint_lbl.add_theme_color_override("font_color", HUD_MIST)
	_call_dialog_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(_call_dialog_hint_lbl)
	_call_dialog_next_btn = Button.new()
	_call_dialog_next_btn.text = "下一句"
	_call_dialog_next_btn.custom_minimum_size = Vector2(88, 30)
	_call_dialog_next_btn.add_theme_font_size_override("font_size", 13)
	_style_action_button(_call_dialog_next_btn, Color(0.18, 0.34, 0.28, 0.94), Color(0.66, 0.82, 0.74, 0.55), TEXT_WHITE, 7, 12, 4)
	_call_dialog_next_btn.pressed.connect(func() -> void: phone_call_next.emit())
	bot.add_child(_call_dialog_next_btn)


func _build_intro_overlay() -> void:
	_intro_overlay = Control.new()
	_intro_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_overlay.visible = false
	add_child(_intro_overlay)

	_intro_title_lbl = Label.new()
	_intro_title_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_intro_title_lbl.offset_left = -260
	_intro_title_lbl.offset_right = 260
	_intro_title_lbl.offset_top = 48
	_intro_title_lbl.offset_bottom = 94
	_intro_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_title_lbl.text = "Lakeside Cottage"
	_intro_title_lbl.add_theme_font_size_override("font_size", 26)
	_intro_title_lbl.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90, 0.92))
	_intro_overlay.add_child(_intro_title_lbl)

	var sub_box := PanelContainer.new()
	sub_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sub_box.offset_left = -380
	sub_box.offset_right = 380
	sub_box.offset_top = -152
	sub_box.offset_bottom = -42
	sub_box.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.03, 0.04, 0.06, 0.84), Color(1.0, 1.0, 1.0, 0.16), 14, 24, 16)
	)
	_intro_overlay.add_child(sub_box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	sub_box.add_child(v)
	_intro_line_lbl = Label.new()
	_intro_line_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_line_lbl.add_theme_font_size_override("font_size", 18)
	_intro_line_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_intro_line_lbl)
	_intro_hint_lbl = Label.new()
	_intro_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_hint_lbl.text = "按 空格 继续"
	_intro_hint_lbl.add_theme_font_size_override("font_size", 12)
	_intro_hint_lbl.add_theme_color_override("font_color", HUD_MIST)
	v.add_child(_intro_hint_lbl)


func _build_monologue_panel() -> void:
	_monologue_panel = PanelContainer.new()
	_monologue_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_monologue_panel.offset_left = -340
	_monologue_panel.offset_right = 340
	_monologue_panel.offset_top = -132
	_monologue_panel.offset_bottom = -82
	_monologue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monologue_panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.04, 0.05, 0.07, 0.84), Color(1.0, 1.0, 1.0, 0.14), 12, 20, 10)
	)
	_monologue_panel.visible = false
	add_child(_monologue_panel)

	_monologue_lbl = Label.new()
	_monologue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_monologue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_monologue_lbl.add_theme_font_size_override("font_size", 15)
	_monologue_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	_monologue_panel.add_child(_monologue_lbl)


func show_intro_line(line_text: String, show_title: bool = true, is_last: bool = false) -> void:
	is_intro_active = true
	_intro_title_lbl.visible = show_title
	_intro_line_lbl.text = line_text
	_intro_hint_lbl.text = "按 空格 或点击左键开始探索" if is_last else "按 空格 或点击左键继续"
	_intro_overlay.visible = true
	move_child(_intro_overlay, -1)
	_apply_hud_chrome_visibility()


func hide_intro() -> void:
	is_intro_active = false
	if _intro_overlay != null:
		_intro_overlay.visible = false
	_apply_hud_chrome_visibility()


func show_monologue(line_text: String, duration: float = 4.6) -> void:
	if _monologue_panel == null or line_text.is_empty():
		return
	_monologue_lbl.text = line_text
	_monologue_panel.visible = true
	_monologue_timer = duration


func set_computer_overlay_active(active: bool) -> void:
	_computer_overlay_active = active
	_apply_hud_chrome_visibility()


func set_quest_panel_suppressed(suppressed: bool) -> void:
	_quest_suppressed = suppressed
	_apply_hud_chrome_visibility()


func _apply_hud_chrome_visibility() -> void:
	var hide_all := is_photo_mode or is_intro_active or _computer_overlay_active or is_onboarding_open
	if _status_root:
		_status_root.visible = not hide_all
	if _quest_panel:
		_quest_panel.visible = not hide_all and not _quest_suppressed
	if _controls_panel:
		_controls_panel.visible = not hide_all and not _is_touch_ui
	if _crosshair:
		_crosshair.visible = not hide_all and not is_any_modal_open()
	if _hotbar_panel:
		_hotbar_panel.visible = not hide_all and game_mode != "free_build"
	if hide_all:
		if _prompt_panel:
			_prompt_panel.visible = false
		if _crosshair_ring:
			_crosshair_ring.visible = false
		if _toast_panel:
			_toast_panel.visible = false
		if _rest_banner:
			_rest_banner.visible = false
	elif _toast_timer > 0.0 and _toast_panel:
		_toast_panel.visible = true


func show_phone_incoming(caller: String) -> void:
	_phone_incoming_lbl.text = "%s 来电" % caller
	_phone_incoming_hint_lbl.text = (
		"点手机按钮接听"
		if _is_touch_ui
		else "按 Y 接听，按 H 挂断，或按 %s 打开手机" % Keybindings.label("open_phone")
	)
	_phone_banner_pending = true
	if not is_phone_open and not is_call_dialog_open:
		_phone_incoming_panel.visible = true
		move_child(_phone_incoming_panel, -1)


func hide_phone_incoming() -> void:
	_phone_banner_pending = false
	if _phone_incoming_panel != null:
		_phone_incoming_panel.visible = false


func set_phone_call_line(caller: String, line_text: String, is_last: bool, ringing: bool = false) -> void:
	if ringing:
		_phone_caller_lbl.text = "%s 来电" % caller
		_phone_call_status_lbl.text = "接听后将在屏幕下方显示通话内容"
		_phone_accept_btn.visible = true
		_phone_decline_btn.visible = true
		return
	_phone_caller_lbl.text = "正在与 %s 通话" % caller
	_phone_call_status_lbl.text = "通话对话框已显示在屏幕下方"
	_phone_accept_btn.visible = false
	_phone_decline_btn.visible = true
	_call_dialog_speaker_lbl.text = "通话中    %s" % caller
	_call_dialog_line_lbl.text = line_text
	_call_dialog_next_btn.text = "挂断" if is_last else "下一句"
	_call_dialog_hint_lbl.text = "按 空格 挂断" if is_last else "按 空格 下一句，按 H 挂断"
	_call_dialog_panel.visible = true
	is_call_dialog_open = true
	move_child(_call_dialog_panel, -1)
	if _monologue_panel != null:
		_monologue_panel.visible = false


func close_call_dialog() -> void:
	is_call_dialog_open = false
	if _call_dialog_panel != null:
		_call_dialog_panel.visible = false


func _fill_phone_sms(entries_v: Variant) -> void:
	for child in _phone_sms_list.get_children():
		_phone_sms_list.remove_child(child)
		child.queue_free()
	var entries: Array = entries_v if entries_v is Array else []
	if entries.is_empty():
		var empty := Label.new()
		empty.text = "还没有短信"
		empty.add_theme_font_size_override("font_size", 13)
		empty.add_theme_color_override("font_color", HUD_MIST)
		_phone_sms_list.add_child(empty)
		return
	for i in range(entries.size() - 1, -1, -1):
		var entry_v: Variant = entries[i]
		if not entry_v is Dictionary:
			continue
		var entry: Dictionary = entry_v
		var bubble := PanelContainer.new()
		bubble.add_theme_stylebox_override("panel", _make_glass_style(Color(0.11, 0.14, 0.18, 0.90), Color(1.0, 1.0, 1.0, 0.12), 10, 10, 8))
		_phone_sms_list.add_child(bubble)
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 3)
		bubble.add_child(bv)
		var from_lbl := Label.new()
		from_lbl.text = str(entry.get("from", ""))
		from_lbl.add_theme_font_size_override("font_size", 12)
		from_lbl.add_theme_color_override("font_color", TEXT_GOLD)
		bv.add_child(from_lbl)
		var body_lbl := Label.new()
		body_lbl.text = str(entry.get("text", ""))
		body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_lbl.add_theme_font_size_override("font_size", 13)
		body_lbl.add_theme_color_override("font_color", TEXT_WHITE)
		bv.add_child(body_lbl)


func open_phone(data: Dictionary) -> void:
	_fill_phone_sms(data.get("messages", []))
	_phone_commission_lbl.text = str(data.get("commission_text", "暂时没有进行中的委托"))
	_phone_wallet_lbl.text = str(data.get("wallet_text", ""))
	var before_v: Variant = data.get("before_image", null)
	var after_v: Variant = data.get("after_image", null)
	_phone_before_tex.texture = ImageTexture.create_from_image(before_v as Image) if before_v is Image else null
	_phone_after_tex.texture = ImageTexture.create_from_image(after_v as Image) if after_v is Image else null
	var ringing := bool(data.get("call_ringing", false))
	var in_call := bool(data.get("call_active", false))
	_phone_call_box.visible = ringing or in_call
	if ringing:
		set_phone_call_line(str(data.get("call_caller", "老顾")), "", false, true)
	elif in_call:
		_phone_caller_lbl.text = "正在与 %s 通话" % str(data.get("call_caller", "老顾"))
		_phone_call_status_lbl.text = "通话对话框已显示在屏幕下方"
		_phone_accept_btn.visible = false
		_phone_decline_btn.visible = true
	_phone_panel.visible = true
	is_phone_open = true
	_crosshair.visible = false
	move_child(_phone_panel, -1)
	_phone_incoming_panel.visible = false


func close_phone() -> void:
	if not is_phone_open:
		return
	is_phone_open = false
	_phone_panel.visible = false
	if _phone_banner_pending and not is_call_dialog_open:
		_phone_incoming_panel.visible = true
	if not is_onboarding_open and not is_wish_open and not is_story_complete_open and not is_backpack_open and not is_mailbox_open and not is_radio_open and not is_visitor_open and not is_delivery_summary_open and not is_intro_active and not _computer_overlay_active:
		_crosshair.visible = true
	phone_closed.emit()


func is_any_modal_open() -> bool:
	return (
		is_wish_open
		or is_onboarding_open
		or is_story_complete_open
		or is_backpack_open
		or is_mailbox_open
		or is_help_open
		or is_reading_open
		or is_radio_open
		or is_phone_open
		or is_visitor_open
		or is_delivery_summary_open
	)


func update_funds(amount: int, show_label: bool = true) -> void:
	current_funds = maxi(0, amount)
	if _status_funds_lbl != null:
		_status_funds_lbl.text = "资金  ¥%d" % current_funds
		_status_funds_lbl.visible = show_label
	if is_wish_open and shop_mode:
		_wish_title_lbl.text = "家具商店    余额 ¥%d" % current_funds
		_rebuild_catalog_grid()


func _build_delivery_summary_modal() -> void:
	_delivery_overlay = ColorRect.new()
	_delivery_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_delivery_overlay.color = Color(0.03, 0.05, 0.08, 0.78)
	_delivery_overlay.visible = false
	add_child(_delivery_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_delivery_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.06, 0.09, 0.13, 0.96), Color(0.96, 0.80, 0.52, 0.52), 18, 24, 20)
	)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	_delivery_title_lbl = Label.new()
	_delivery_title_lbl.text = "委托交付完成"
	_delivery_title_lbl.add_theme_font_size_override("font_size", 22)
	_delivery_title_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_delivery_title_lbl)

	var photos_row := HBoxContainer.new()
	photos_row.add_theme_constant_override("separation", 14)
	v.add_child(photos_row)

	for pair: Array in [["装修前", true], ["装修后", false]]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		photos_row.add_child(col)

		var cap := Label.new()
		cap.text = str(pair[0])
		cap.add_theme_font_size_override("font_size", 13)
		cap.add_theme_color_override("font_color", TEXT_GOLD if not bool(pair[1]) else TEXT_BRIGHT)
		col.add_child(cap)

		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", _make_glass_style(Color(0.03, 0.04, 0.06, 0.92), HUD_LINE, 8, 4, 4))
		col.add_child(frame)

		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(340, 192)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(tex)
		if bool(pair[1]):
			_delivery_before_tex = tex
		else:
			_delivery_after_tex = tex

	_delivery_comment_lbl = Label.new()
	_delivery_comment_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_delivery_comment_lbl.add_theme_font_size_override("font_size", 15)
	_delivery_comment_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	v.add_child(_delivery_comment_lbl)

	_delivery_payout_lbl = Label.new()
	_delivery_payout_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_delivery_payout_lbl.add_theme_font_size_override("font_size", 15)
	_delivery_payout_lbl.add_theme_color_override("font_color", TEXT_GOLD)
	v.add_child(_delivery_payout_lbl)

	_delivery_close_btn = Button.new()
	_delivery_close_btn.text = "收下报酬，回去装扮自己的家"
	_delivery_close_btn.custom_minimum_size = Vector2(0, 44)
	_delivery_close_btn.add_theme_font_size_override("font_size", 15)
	_style_action_button(_delivery_close_btn, Color(0.84, 0.60, 0.28, 0.96), Color(1.0, 0.88, 0.62, 0.88), TEXT_DARK, 10, 16, 8)
	_delivery_close_btn.pressed.connect(close_delivery_summary)
	v.add_child(_delivery_close_btn)


func open_delivery_summary(data: Dictionary) -> void:
	var title := str(data.get("title", "委托房屋"))
	var client := str(data.get("client_name", "客户"))
	var comment := str(data.get("client_comment", ""))
	var base_money := int(data.get("base_money", 0))
	var bonus_money := int(data.get("bonus_money", 0))
	var total_money := int(data.get("money_earned", base_money + bonus_money))
	var balance := int(data.get("balance", current_funds))
	var quirk_note := str(data.get("quirk_note", ""))
	_delivery_title_lbl.text = "委托交付完成  %s" % title
	_delivery_comment_lbl.text = "%s：%s" % [client, comment] if not comment.is_empty() else ""
	var payout := "基础报酬 ¥%d" % base_money
	if bonus_money > 0:
		payout += "  +  客户讲究奖金 ¥%d" % bonus_money
	payout += "  =  本次收入 +¥%d    当前余额 ¥%d" % [total_money, balance]
	if not quirk_note.is_empty():
		payout += "\n%s    已获得二级拖把与修补锤" % quirk_note
	_delivery_payout_lbl.text = payout
	var before_v: Variant = data.get("before_image", null)
	var after_v: Variant = data.get("after_image", null)
	_delivery_before_tex.texture = ImageTexture.create_from_image(before_v as Image) if before_v is Image else null
	_delivery_after_tex.texture = ImageTexture.create_from_image(after_v as Image) if after_v is Image else null
	is_delivery_summary_open = true
	_delivery_overlay.visible = true
	_crosshair.visible = false


func close_delivery_summary() -> void:
	if not is_delivery_summary_open:
		return
	is_delivery_summary_open = false
	_delivery_overlay.visible = false
	if not is_any_modal_open():
		_crosshair.visible = true
	delivery_summary_closed.emit()


func open_onboarding(initial_profile: Dictionary = {}) -> void:
	_onb_answers = JourneyProfile.create_default_profile()
	for k in initial_profile:
		_onb_answers[k] = initial_profile[k]
	if not _onb_answers.has("season_mode"):
		_onb_answers["season_mode"] = "festival" if str(_onb_answers.get("festival", "none")) != "none" else "normal"
	if str(_onb_answers.get("weather", "")).is_empty():
		var b := BiomeConfig.get_biome(str(_onb_answers.get("biome", "lakeside")))
		_onb_answers["weather"] = str(b.get("default_weather", "rain"))
	# Late house selection: a fresh journey always starts in the classic log cabin.
	_onb_answers["house_style"] = "classic_log"
	_onb_answers["mode"] = "story"
	_onb_weather_touched = false
	_onb_questions = JourneyProfile.get_quiz_steps(_onb_answers)
	_onb_step = 0
	is_onboarding_open = true
	_onboarding_overlay.visible = true
	_start_overlay.visible = false
	_quest_panel.visible = false
	_controls_panel.visible = false
	_crosshair.visible = false
	if _hotbar_panel:
		_hotbar_panel.visible = false
	_render_onboarding_step()


func close_onboarding() -> void:
	is_onboarding_open = false
	_onboarding_overlay.visible = false
	_quest_panel.visible = true
	_controls_panel.visible = not _is_touch_ui and not is_photo_mode
	_crosshair.visible = true
	if _hotbar_panel:
		_hotbar_panel.visible = (game_mode != "free_build")


func reopen_onboarding() -> void:
	is_onboarding_open = true
	_onboarding_overlay.visible = true
	_start_overlay.visible = false
	_quest_panel.visible = false
	_controls_panel.visible = false
	_crosshair.visible = false
	if _hotbar_panel:
		_hotbar_panel.visible = false
	_render_onboarding_step()


func _render_onboarding_step() -> void:
	_onb_questions = JourneyProfile.get_quiz_steps(_onb_answers)
	if _onb_questions.is_empty():
		return
	_onb_step = clampi(_onb_step, 0, _onb_questions.size() - 1)
	var q: Dictionary = _onb_questions[_onb_step]
	var q_key := str(q["key"])
	var current_choice := str(_onb_answers.get(q_key, ""))

	_onb_step_lbl.text = "第 %d 步，共 %d 步" % [_onb_step + 1, _onb_questions.size()]
	_onb_question_lbl.text = str(q["question"])
	_onb_subtitle_lbl.text = str(q["subtitle"])

	for child in _onb_options_grid.get_children():
		child.queue_free()

	var opts: Array = q["options"]
	var vp_w := get_viewport().get_visible_rect().size.x
	_onb_options_grid.columns = 1 if vp_w < 580.0 else 2
	for opt_v in opts:
		var opt: Dictionary = opt_v
		var opt_id := str(opt["id"])
		var selected := opt_id == current_choice
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 62 if q_key == "weather" else 64)
		var mark := "✓  " if selected else ""
		var sel_tag := "  [已选]" if selected else ""
		btn.text = "%s%s%s\n%s" % [mark, opt["title"], sel_tag, opt["desc"]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 14)
		_apply_choice_button_style(btn, selected, 16, 10)
		btn.pressed.connect(func() -> void:
			_onb_answers[q_key] = opt_id
			if q_key == "biome":
				if not _onb_weather_touched:
					var bdef := BiomeConfig.get_biome(opt_id)
					_onb_answers["weather"] = str(bdef.get("default_weather", "rain"))
				onboarding_preview_biome.emit(opt_id)
				onboarding_preview_weather.emit(str(_onb_answers.get("weather", "rain")))
			elif q_key == "weather":
				_onb_weather_touched = true
				onboarding_preview_weather.emit(opt_id)
			_render_onboarding_step()
		)
		_onb_options_grid.add_child(btn)

	_render_onboarding_sub_section(q_key, vp_w)

	_onb_back_btn.visible = _onb_step > 0
	var is_last := _onb_step == _onb_questions.size() - 1
	_onb_next_btn.text = "开始游戏 →" if is_last else "下一步 →"
	_onb_skip_btn.visible = _onb_step == 0


func _render_onboarding_sub_section(q_key: String, _vp_w: float) -> void:
	for child in _onb_sub_grid.get_children():
		child.queue_free()

	if q_key != "biome":
		_onb_sub_section.visible = false
		return

	_onb_sub_hint_lbl.visible = true
	_onb_sub_section.visible = true
	_onb_sub_title_lbl.text = "这些选项以后都能改"
	_onb_sub_hint_lbl.text = ""
	_onb_sub_hint_lbl.visible = false
	_onb_sub_grid.columns = 1
	for info: Array in [
		["房屋", "先住原木小屋，完成第一章就能换房"],
		["天气", "按 R 或打开暂停菜单切换天气"],
		["模式", "主线结束后可免费装修，节日在菜单里切换"],
	]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_onb_sub_grid.add_child(row)
		var tag := _hud_label(str(info[0]), 12, TEXT_GOLD)
		tag.custom_minimum_size = Vector2(38, 0)
		row.add_child(tag)
		var txt := _hud_label(str(info[1]), 12, TEXT_BRIGHT)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.clip_text = true
		txt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(txt)


func _select_catalog_tab(tab_id: String) -> void:
	_active_catalog_tab = tab_id
	for tid: String in _catalog_tab_buttons:
		var btn: Button = _catalog_tab_buttons[tid]
		var selected := tid == tab_id
		if selected:
			_style_action_button(btn, Color(0.28, 0.40, 0.56, 0.98), Color(1.0, 0.82, 0.46, 0.98), TEXT_WHITE, 8, 10, 5)
		else:
			_style_action_button(btn, Color(0.11, 0.15, 0.22, 0.88), Color(1.0, 1.0, 1.0, 0.22), TEXT_BRIGHT, 8, 10, 5)
	if _wish_import_box:
		_wish_import_box.visible = tab_id == "mywishes"
	_rebuild_catalog_grid()


func _rebuild_catalog_grid() -> void:
	if _catalog_grid == null:
		return
	for child in _catalog_grid.get_children():
		child.queue_free()

	if game_mode == "story" and not story_completed and not shop_mode and _active_catalog_tab not in ["journal", "festival", "decor"]:
		_catalog_grid.columns = 1
		_render_recommended_strip()
		for ch_v in _cached_story_chapters:
			var ch: Dictionary = ch_v
			var idx := int(ch.get("index", 0))
			var state_tag := "✓ 已完成" if idx < _cached_story_chapter_idx else ("进行中" if idx == _cached_story_chapter_idx else "待开启")
			var req_str := ""
			if ch.get("kind", "") == "craft_item":
				var bp := CraftCatalog.get_by_id(str(ch.get("itemId", "")))
				req_str = _format_reqs_short(bp.get("quest", {}).get("requirements", []))
			elif ch.get("kind", "") == "build_expansion":
				var edef: Dictionary = Cabin.EXPANSION_DEFS.get(str(ch.get("expansionId", "")), {})
				req_str = _format_reqs_short(edef.get("requirements", []))
			else:
				req_str = _format_reqs_short(ch.get("requirements", []))
			_add_catalog_card(
				"%s  %s" % [str(ch.get("label", "")), str(ch.get("title", ""))],
				[state_tag],
				str(ch.get("flavor", "")),
				req_str,
				state_tag,
				true,
				func() -> void: pass
			)
		if _active_catalog_tab == "houses":
			_render_house_style_cards(false)
		return

	if _active_catalog_tab == "journal":
		_render_cozy_journal_tab()
		return

	var is_decorate := game_mode == "free_build"
	_catalog_grid.columns = 1 if get_viewport().get_visible_rect().size.x < 680.0 else 2

	if _active_catalog_tab == "surface":
		_render_surface_tab()
		return

	if _active_catalog_tab == "mywishes":
		_render_my_wishes_tab(is_decorate)
		return

	if _active_catalog_tab not in ["houses", "expansions", "surface", "mywishes"]:
		_render_recommended_strip()
	if _active_catalog_tab == "houses":
		if is_decorate and current_house_style == "nordic_glass" and _cached_cabin_stage == 2:
			_add_catalog_card("冬日会客厅", ["北欧全景玻璃屋", "10 件"],
				"沙发、茶几、橄榄树、咖啡吧和厨房中岛都能单独移动",
				"仅限空屋使用，保留已有摆设", "一键布置", false, func() -> void: furnish_requested.emit())
		_render_house_style_cards(is_decorate)
		return

	if _active_catalog_tab == "expansions":
		for exp_id: String in Cabin.EXPANSION_ORDER:
			var def: Dictionary = Cabin.EXPANSION_DEFS[exp_id]
			var built := bool(_cached_expansions.get(exp_id, false))
			var locked := _cached_cabin_stage < 2
			var reqs: Array = def.get("requirements", [])
			var req_str := "装修模式免材料，点击直接建成" if is_decorate else _format_reqs_short(reqs)
			var btn_text := "✓ 已建成" if built else ("需先建房屋" if locked else ("立即建成" if is_decorate else "选定外观套件"))
			_add_catalog_card(
				str(def["name"]),
				["外观与庭院套件"],
				str(def["description"]),
				req_str,
				btn_text,
				built or locked,
				func() -> void: expansion_wished.emit(exp_id)
			)
		return

	var items := CraftCatalog.get_by_category(_active_catalog_tab, current_festival)
	for item: Dictionary in items:
		var is_print: bool = item.get("id") == CraftCatalog.PRESSED_FLOWER
		if is_print and not pressed_flower_available:
			continue
		if not is_print and game_mode == "story" and not story_completed and not shop_mode and _active_catalog_tab == "decor" and not item.has("flowerForm"):
			continue
		var item_id := str(item.get("id", ""))
		var item_name := str(item.get("name", "家具"))
		var tags: Array = item.get("tags", [])
		var flavor := str(item.get("quest", {}).get("flavorText", ""))
		if shop_mode and not is_decorate:
			var price := CraftCatalog.get_item_price(item)
			var can_buy := current_funds >= price
			_add_catalog_card(
				item_name,
				tags,
				flavor,
				"价格  ¥%d" % price,
				"购买并摆放  ¥%d" % price if can_buy else "还差  ¥%d" % (price - current_funds),
				not can_buy,
				func() -> void: catalog_item_selected.emit(item_id),
				[],
				{}
			)
			continue
		var reqs: Array = item.get("quest", {}).get("requirements", [])
		var req_str := "装修模式免材料，点击直接摆放" if is_decorate else _format_reqs_short(reqs)
		_add_catalog_card(
			item_name,
			tags,
			flavor,
			"阿远送的，无需材料" if is_print else ("在松林倒木旁摘一枝野花" if item.has("flowerForm") and not is_decorate else req_str),
			"立即摆放" if is_decorate or is_print else ("暂停散步" if tracked_flower_id == item_id else "选定建造"),
			false,
			func() -> void: catalog_item_selected.emit(item_id),
			[],
			item.get("catalog_tags", {})
		)


func _render_house_style_cards(is_decorate: bool) -> void:
	var all_styles := JourneyProfile.HOUSE_STYLE_ORDER
	var unlocked_count := 0
	for style_id: String in all_styles:
		if JourneyProfile.is_house_style_unlocked(style_id, game_mode, _cached_story_chapter_idx, story_completed):
			unlocked_count += 1
	if unlocked_count < all_styles.size():
		_add_catalog_card(
			"已解锁房型 %d/%d" % [unlocked_count, all_styles.size()],
			["随主线解锁"],
			"搭好木屋的外墙和屋顶就能换房型",
			"下一批房型：搭好外墙与屋顶后开放",
			"尚未开放",
			true,
			func() -> void: pass
		)
	for style_id: String in all_styles:
		var unlocked := JourneyProfile.is_house_style_unlocked(style_id, game_mode, _cached_story_chapter_idx, story_completed)
		if not unlocked:
			continue
		var sdef: Dictionary = JourneyProfile.HOUSE_STYLE_DEFS[style_id]
		var is_built_same := _cached_cabin_stage >= 2 and current_house_style == style_id
		var btn_text := "✓ 当前已建" if is_built_same else (
			("直接切换" if _cached_cabin_stage >= 2 else "立即建造")
			if is_decorate
			else ("改造此风格" if _cached_cabin_stage >= 2 else "选定建造房屋")
		)
		var req_txt := "装修模式免材料，点击直接建成" if is_decorate else _format_reqs_short(sdef.get("requirements", []))
		_add_catalog_card(
			str(sdef["name"]),
			sdef.get("tags", []),
			str(sdef["description"]),
			req_txt,
			btn_text,
			is_built_same,
			func() -> void: house_style_selected.emit(style_id)
		)


func _render_recommended_strip() -> void:
	if _starter_recommendations.is_empty() or game_mode == "free_build" or story_completed:
		return
	if _active_catalog_tab in ["journal", "festival", "decor"]:
		return
	for item_v in _starter_recommendations:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v
		var item_id := str(item.get("id", ""))
		var bp := CraftCatalog.get_by_id(item_id)
		if bp.is_empty():
			continue
		var reqs: Array = bp.get("quest", {}).get("requirements", [])
		_add_catalog_card(
			"推荐%s" % str(item.get("name", bp.get("name", "家具"))),
			["新手推荐", str(item.get("tag", ""))],
			str(bp.get("quest", {}).get("flavorText", "")),
			"第一件免费（通常需要%s）" % _format_reqs_short(reqs),
			"直接摆放",
			false,
			func() -> void: catalog_item_selected.emit(item_id)
		)


func _render_surface_tab() -> void:
	for wall_id: String in Cabin.WALL_SURFACE_ORDER:
		var wd: Dictionary = Cabin.WALL_SURFACE_DEFS[wall_id]
		var active := wall_id == _cached_wall_surface
		_add_catalog_card(
			"墙面：%s" % str(wd["name"]),
			["墙面壁纸"],
			str(wd["desc"]),
			"✓ 当前墙面" if active else "免费更换，立即生效",
			"使用中" if active else "贴上墙面",
			active,
			func() -> void: surface_style_selected.emit("wall", wall_id)
		)
	for floor_id: String in Cabin.FLOOR_SURFACE_ORDER:
		var fd: Dictionary = Cabin.FLOOR_SURFACE_DEFS[floor_id]
		var active_f := floor_id == _cached_floor_surface
		_add_catalog_card(
			"地板：%s" % str(fd["name"]),
			["地板"],
			str(fd["desc"]),
			"✓ 当前地板" if active_f else "免费更换，立即生效",
			"使用中" if active_f else "铺设地板",
			active_f,
			func() -> void: surface_style_selected.emit("floor", floor_id)
		)


func _render_my_wishes_tab(is_decorate: bool) -> void:
	if _my_wishes.is_empty():
		_add_catalog_card(
			"还没有收藏的蓝图",
			["我的蓝图"],
			"粘贴以 LCW1: 开头的蓝图码",
			"蓝图保存在本机，可重复使用",
			"等待导入",
			true,
			func() -> void: pass
		)
		return
	for w_v in _my_wishes:
		if not (w_v is Dictionary):
			continue
		var wish: Dictionary = w_v
		var wish_id := str(wish.get("id", ""))
		var wish_name := str(wish.get("name", "蓝图物件"))
		var flavor := str(wish.get("quest", {}).get("flavorText", "收藏的家具图纸"))
		var reqs: Array = wish.get("quest", {}).get("requirements", [])
		var req_str := "装修模式免材料，点击直接摆放" if is_decorate else _format_reqs_short(reqs)
		var share_bp: Dictionary = wish.duplicate(true)
		_add_catalog_card(
			wish_name,
			["我的蓝图"],
			flavor,
			req_str,
			"立即摆放" if is_decorate else "选用制作",
			false,
			func() -> void: my_wish_selected.emit(wish_id),
			[{
				"text": "复制蓝图码",
				"on_click": func() -> void: _copy_blueprint_code(share_bp),
			}]
		)


func _copy_blueprint_code(bp: Dictionary) -> void:
	var code := CraftApi.encode_blueprint_code(bp)
	DisplayServer.clipboard_set(code)
	_wish_status_label.text = "已复制%s的蓝图码（%d 字符）" % [str(bp.get("name", "物件")), code.length()]


func _on_import_blueprint_code() -> void:
	if _wish_import_input == null:
		return
	var code := _wish_import_input.text.strip_edges()
	if code.is_empty():
		_wish_status_label.text = "粘贴以 LCW1: 开头的蓝图码"
		return
	blueprint_code_imported.emit(code)


func set_wish_import_status(text_value: String) -> void:
	if _wish_status_label:
		_wish_status_label.text = text_value


func clear_wish_import_input() -> void:
	if _wish_import_input:
		_wish_import_input.text = ""


func set_my_wishes(wishes: Array) -> void:
	_my_wishes = wishes.duplicate(true)
	if _catalog_tab_buttons.has("mywishes"):
		(_catalog_tab_buttons["mywishes"] as Button).text = "我的蓝图(%d)" % _my_wishes.size() if not _my_wishes.is_empty() else "我的蓝图"
	if is_wish_open and _active_catalog_tab == "mywishes":
		_rebuild_catalog_grid()


func set_surface_styles(wall_id: String, floor_id: String) -> void:
	_cached_wall_surface = wall_id
	_cached_floor_surface = floor_id
	if is_wish_open and _active_catalog_tab == "surface":
		_rebuild_catalog_grid()


func _format_reqs_short(reqs: Array) -> String:
	var parts: PackedStringArray = []
	for r in reqs:
		if r is Dictionary:
			var mat_name := CraftApi.get_material_name(str(r.get("materialId", "")))
			var cnt := int(r.get("count", 1))
			parts.append("%s×%d" % [mat_name, cnt])
	return "材料：" + "、".join(parts)


func _add_catalog_card(
	title_text: String,
	tags: Array,
	flavor_text: String,
	reqs_text: String,
	button_text: String,
	disabled: bool,
	on_click: Callable,
	extra_actions: Array = [],
	catalog_tags: Variant = {}
) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		_make_glass_style(Color(0.10, 0.14, 0.21, 0.92), Color(1.0, 0.90, 0.72, 0.26), 10, 14, 12)
	)
	_catalog_grid.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	v.add_child(top)

	var name_lbl := Label.new()
	name_lbl.text = title_text
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", TEXT_WHITE)
	top.add_child(name_lbl)

	if not tags.is_empty():
		var tag_parts: PackedStringArray = []
		for t in tags:
			tag_parts.append(str(t))
		var tag_lbl := Label.new()
		tag_lbl.text = "  ".join(tag_parts)
		tag_lbl.add_theme_font_size_override("font_size", 12)
		tag_lbl.add_theme_color_override("font_color", TEXT_GOLD)
		top.add_child(tag_lbl)

	if catalog_tags is Dictionary:
		var tag_summary := CraftCatalog.get_tag_summary(catalog_tags)
		if not tag_summary.is_empty():
			var tag_row := Label.new()
			tag_row.text = "家具效果：" + tag_summary
			tag_row.add_theme_font_size_override("font_size", 12)
			tag_row.add_theme_color_override("font_color", Color(0.74, 0.86, 0.95))
			v.add_child(tag_row)

	var desc_lbl := Label.new()
	desc_lbl.text = flavor_text
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", TEXT_BRIGHT)
	v.add_child(desc_lbl)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	v.add_child(bottom)

	var req_lbl := Label.new()
	req_lbl.text = reqs_text
	req_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	req_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	req_lbl.add_theme_font_size_override("font_size", 12)
	req_lbl.add_theme_color_override("font_color", TEXT_MINT)
	bottom.add_child(req_lbl)

	for extra_v in extra_actions:
		if not (extra_v is Dictionary):
			continue
		var extra: Dictionary = extra_v
		var extra_btn := Button.new()
		extra_btn.text = str(extra.get("text", ""))
		extra_btn.disabled = bool(extra.get("disabled", false))
		extra_btn.custom_minimum_size = Vector2(86, 32)
		extra_btn.add_theme_font_size_override("font_size", 12)
		_style_action_button(extra_btn, Color(0.16, 0.22, 0.30, 0.94), Color(0.72, 0.88, 1.0, 0.42), TEXT_BRIGHT, 8, 8, 5)
		var cb: Variant = extra.get("on_click", null)
		if cb is Callable:
			extra_btn.pressed.connect(cb as Callable)
		bottom.add_child(extra_btn)

	var btn := Button.new()
	btn.text = button_text
	btn.disabled = disabled
	btn.custom_minimum_size = Vector2(98, 32)
	btn.add_theme_font_size_override("font_size", 13)
	if disabled:
		_style_action_button(btn, Color(0.13, 0.17, 0.23, 0.72), Color(1.0, 1.0, 1.0, 0.16), Color(0.80, 0.85, 0.90), 8, 10, 5)
	else:
		_style_action_button(btn, Color(0.20, 0.30, 0.44, 0.96), Color(0.98, 0.82, 0.50, 0.65), TEXT_WHITE, 8, 10, 5)
	btn.pressed.connect(on_click)
	bottom.add_child(btn)


func open_wish() -> void:
	is_wish_open = true
	_wish_overlay.visible = true
	_wish_status_label.text = ""
	var full_catalog := game_mode == "free_build" or story_completed or shop_mode
	var has_festival := current_festival != "none"
	var fest_def := FestivalSystem.get_festival_def(current_festival)
	var fest_tab_label := str(fest_def.get("catalogTab", "节日限定"))
	_wish_tab_row.visible = true
	for tab_id in _catalog_tab_buttons:
		var btn: Button = _catalog_tab_buttons[tab_id]
		if shop_mode and game_mode != "free_build" and tab_id in ["houses", "expansions", "mywishes", "journal"]:
			btn.visible = false
		elif tab_id == "festival":
			btn.visible = has_festival
			btn.text = fest_tab_label if not fest_tab_label.is_empty() else "节日限定"
		elif tab_id == "decor":
			btn.visible = true
			btn.text = "绿植墙饰" if full_catalog else "湖畔散步"
		elif full_catalog:
			btn.visible = true
		else:
			btn.visible = (tab_id == "houses" or tab_id == "journal")
			if tab_id == "houses":
				btn.text = "主线进度"
	if full_catalog and _catalog_tab_buttons.has("houses"):
		(_catalog_tab_buttons["houses"] as Button).text = "房屋"
	if _catalog_tab_buttons.has("all"):
		var all_cnt := CraftCatalog.get_by_category("all", current_festival).size() - int(not pressed_flower_available)
		(_catalog_tab_buttons["all"] as Button).text = "全部(%d)" % all_cnt
	if _catalog_tab_buttons.has("mywishes"):
		(_catalog_tab_buttons["mywishes"] as Button).text = "我的蓝图(%d)" % _my_wishes.size() if not _my_wishes.is_empty() else "我的蓝图"
	if shop_mode and game_mode != "free_build" and _active_catalog_tab in ["houses", "expansions", "mywishes", "journal"]:
		_active_catalog_tab = "lighting" if _catalog_tab_buttons.has("lighting") else "all"
	if not has_festival and _active_catalog_tab == "festival":
		_active_catalog_tab = "lighting" if shop_mode else "houses"
	var fest_suffix := "（%s）" % str(fest_def.get("name", "")) if has_festival else ""
	if game_mode == "free_build":
		_wish_title_lbl.text = "装修图鉴：%s%s" % [cabin_title, fest_suffix]
		_wish_desc_lbl.text = "建造无需材料%s" % ("（已包含圣诞限定装饰）" if has_festival else "")
	elif shop_mode:
		_wish_title_lbl.text = "家具商店    余额 ¥%d" % current_funds
		_wish_desc_lbl.text = "选好家具买下后直接摆放，取消摆放全额退回"
	elif full_catalog:
		_wish_title_lbl.text = "建造图鉴与生活日志：%s%s" % [cabin_title, fest_suffix]
		_wish_desc_lbl.text = "所有房型、庭院套件和家具均已解锁%s" % ("（含圣诞限定装饰）" if has_festival else "")
	else:
		_wish_title_lbl.text = "主线进度与生活日志：%s%s" % [cabin_title, fest_suffix]
		_wish_desc_lbl.text = (
			"圣诞装饰已开放"
			if has_festival
			else "查看任务和材料清单"
		)
	_rebuild_catalog_grid()


func set_journey_mode(mode: String, title_text: String, style_id: String, completed: bool) -> void:
	game_mode = mode
	cabin_title = title_text
	current_house_style = style_id
	story_completed = completed
	_highlight_mode(mode)
	if _inventory_box:
		_inventory_box.visible = false
	if _hotbar_panel:
		_hotbar_panel.visible = (mode != "free_build" and not is_onboarding_open and not is_photo_mode)
	var mode_tag := "装修模式" if mode == "free_build" else "主线模式"
	if _start_title_lbl:
		_start_title_lbl.text = "%s（%s）" % [cabin_title, mode_tag]
	if _start_desc_lbl:
		_start_desc_lbl.text = (
			"按 Tab 建造房屋或摆放家具，无需材料"
			if mode == "free_build"
			else "按 Tab 查看任务进度"
		)


func update_story_journal(chapters: Array, current_idx: int) -> void:
	_cached_story_chapters = chapters
	_cached_story_chapter_idx = current_idx
	if is_wish_open and game_mode == "story":
		_rebuild_catalog_grid()


func set_site_select_ui(phase: String, sites: Array = [], active_idx: int = 0, walk_valid: bool = true) -> void:
	var is_aerial := phase == "site_aerial"
	var is_walk := phase == "site_walking"
	_site_aerial_dock.visible = is_aerial
	_site_walk_banner.visible = is_walk
	if is_aerial or is_walk:
		_quest_panel.visible = false
		_controls_panel.visible = false
		_crosshair.visible = is_walk
	else:
		if not is_onboarding_open:
			_quest_panel.visible = true
			_controls_panel.visible = not _is_touch_ui and not is_photo_mode
			_crosshair.visible = true

	if is_aerial and _site_buttons_row:
		for child in _site_buttons_row.get_children():
			child.queue_free()
		for i in range(sites.size()):
			var s: Dictionary = sites[i]
			var selected := i == active_idx
			var btn := Button.new()
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(0, 62)
			var prefix := "✓ " if selected else ""
			btn.text = "%s%s\n%s" % [prefix, str(s["name"]), str(s["subtitle"])]
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.add_theme_font_size_override("font_size", 12)
			_apply_choice_button_style(btn, selected, 10, 8)
			var idx := i
			btn.pressed.connect(func() -> void: site_anchor_selected.emit(idx))
			_site_buttons_row.add_child(btn)

	if is_walk and _site_walk_label:
		if walk_valid:
			_site_walk_label.text = "按 [E] 放下工作台扎营    [Tab] 返回鸟瞰"
			_site_walk_banner.add_theme_stylebox_override(
				"panel",
				_make_glass_style(Color(0.09, 0.22, 0.16, 0.90), Color(0.42, 0.92, 0.58, 0.72), 18, 16, 8)
			)
		else:
			_site_walk_label.text = "太靠近水边或拾荒点，换块平地    [Tab] 返回鸟瞰"
			_site_walk_banner.add_theme_stylebox_override(
				"panel",
				_make_glass_style(Color(0.25, 0.12, 0.11, 0.90), Color(0.96, 0.48, 0.42, 0.72), 18, 16, 8)
			)


func show_chapter_banner(title_text: String, note_text: String) -> void:
	_chapter_title_lbl.text = title_text
	_chapter_note_lbl.text = note_text
	_chapter_banner.visible = true
	_chapter_timer = 4.6


func set_update_ui(status_text: String, btn_text: String, btn_disabled: bool = false, highlight: bool = false) -> void:
	if _update_status_lbl:
		_update_status_lbl.text = status_text
		_update_status_lbl.add_theme_color_override(
			"font_color",
			Color(0.58, 0.96, 0.68) if highlight else Color(0.82, 0.88, 0.94)
		)
	if _update_action_btn:
		_update_action_btn.text = btn_text
		_update_action_btn.disabled = btn_disabled


func close_wish() -> void:
	if not is_wish_open:
		return
	is_wish_open = false
	_wish_overlay.visible = false
	wish_closed.emit()


func set_start_overlay_visible(visible_state: bool) -> void:
	if not visible_state:
		cancel_keybind_capture()
	_start_overlay.visible = visible_state
	_refresh_first_day_visibility()


func _input(event: InputEvent) -> void:
	if _keybind_capture_action.is_empty():
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		get_viewport().set_input_as_handled()
		if key.keycode == KEY_ESCAPE:
			cancel_keybind_capture()
			_set_keybind_status("已取消改键")
			return
		var action := _keybind_capture_action
		var result := Keybindings.rebind(action, key.keycode)
		if bool(result.get("ok", false)):
			_keybind_capture_action = ""
			refresh_keybindings()
			_set_keybind_status(str(result.get("message", "")))
			keybindings_changed.emit()
		else:
			_set_keybind_status(str(result.get("message", "该键位不可用")))
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		cancel_keybind_capture()
		_set_keybind_status("已取消改键")


func is_capturing_key() -> bool:
	return not _keybind_capture_action.is_empty()


func cancel_keybind_capture() -> void:
	if _keybind_capture_action.is_empty():
		return
	_keybind_capture_action = ""
	_refresh_keybind_buttons()


func refresh_keybindings() -> void:
	_refresh_keybind_buttons()


func _refresh_keybind_buttons() -> void:
	for action: String in _keybind_buttons:
		var btn: Button = _keybind_buttons[action]
		var capturing := action == _keybind_capture_action
		btn.text = "请按新键…" if capturing else Keybindings.label(action)
		_apply_choice_button_style(btn, capturing, 12, 5)


func _begin_keybind_capture(action: String) -> void:
	_keybind_capture_action = action
	_refresh_keybind_buttons()
	_set_keybind_status("为%s按下新键，Esc 取消" % Keybindings.action_label(action))


func _set_keybind_status(text: String) -> void:
	if _keybind_status_lbl:
		_keybind_status_lbl.text = text


func _on_keybind_reset_pressed() -> void:
	_keybind_capture_action = ""
	Keybindings.reset_defaults()
	refresh_keybindings()
	_set_keybind_status("已恢复默认键位")
	keybindings_changed.emit()


func get_comfort_settings() -> Dictionary:
	return {"motion": _comfort_motion, "sensitivity": _comfort_sensitivity, "invertY": _comfort_invert_y, "showHands": _comfort_show_hands}


func set_comfort_settings(comfort: Dictionary) -> void:
	_comfort_motion = "reduced" if str(comfort.get("motion", "full")) == "reduced" else "full"
	_comfort_sensitivity = clampf(snappedf(float(comfort.get("sensitivity", 1.0)), 0.1), 0.5, 2.0)
	_comfort_invert_y = bool(comfort.get("invertY", false))
	_comfort_show_hands = bool(comfort.get("showHands", true))
	_refresh_comfort_controls()


func _refresh_comfort_controls() -> void:
	_comfort_syncing = true
	for level: String in _comfort_motion_buttons:
		var btn: Button = _comfort_motion_buttons[level]
		var selected := level == _comfort_motion
		btn.text = ("✓ " if selected else "") + ("标准" if level == "full" else "减弱")
		_apply_choice_button_style(btn, selected, 12, 5)
	if _comfort_sensitivity_slider:
		_comfort_sensitivity_slider.value = _comfort_sensitivity
	if _comfort_sensitivity_lbl:
		_comfort_sensitivity_lbl.text = "%.1f×" % _comfort_sensitivity
	if _comfort_invert_btn:
		_comfort_invert_btn.text = "✓ 反转 Y 轴" if _comfort_invert_y else "反转 Y 轴"
		_apply_choice_button_style(_comfort_invert_btn, _comfort_invert_y, 12, 5)
	if _comfort_hands_btn:
		_comfort_hands_btn.text = "✓ 显示手持工具" if _comfort_show_hands else "隐藏手持工具"
		_apply_choice_button_style(_comfort_hands_btn, _comfort_show_hands, 12, 5)
	_comfort_syncing = false


func _on_comfort_motion_pressed(level: String) -> void:
	_comfort_motion = "reduced" if level == "reduced" else "full"
	_refresh_comfort_controls()
	comfort_changed.emit(get_comfort_settings())


func _on_comfort_slider_changed(value: float) -> void:
	if _comfort_syncing:
		return
	_comfort_sensitivity = clampf(snappedf(value, 0.1), 0.5, 2.0)
	_refresh_comfort_controls()
	comfort_changed.emit(get_comfort_settings())


func _on_comfort_invert_pressed() -> void:
	_comfort_invert_y = not _comfort_invert_y
	_refresh_comfort_controls()
	comfort_changed.emit(get_comfort_settings())


func _on_comfort_hands_pressed() -> void:
	_comfort_show_hands = not _comfort_show_hands
	_refresh_comfort_controls()
	comfort_changed.emit(get_comfort_settings())


func highlight_biome(biome_id: String) -> void:
	for b in BiomeConfig.get_biome_list():
		var bid: String = b["id"]
		if not _biome_buttons.has(bid):
			continue
		var btn: Button = _biome_buttons[bid]
		var selected: bool = bid == biome_id
		var prefix := "✓  " if selected else ""
		var suffix := "  [已选]" if selected else ""
		btn.text = "%s%s    %s%s\n%s" % [prefix, b["name"], b["badge"], suffix, b["subtitle"]]
		_apply_choice_button_style(btn, selected, 14, 10)


func highlight_weather(weather: String) -> void:
	for w in _weather_buttons:
		var btn: Button = _weather_buttons[w]
		var selected: bool = w == weather
		var label := BiomeConfig.get_weather_label(w)
		btn.text = "✓ %s" % label if selected else label
		_apply_choice_button_style(btn, selected, 10, 6)


func highlight_festival(festival_id: String) -> void:
	current_festival = festival_id
	for fid: String in _festival_buttons:
		var btn: Button = _festival_buttons[fid]
		var f_def := FestivalSystem.get_festival_def(fid)
		var selected: bool = fid == festival_id
		btn.text = "%s%s    %s" % ["✓ " if selected else "", str(f_def["name"]), str(f_def["badge"])]
		_apply_choice_button_style(btn, selected, 12, 6)


func _highlight_mode(mode: String) -> void:
	for mid: String in _mode_buttons:
		var btn: Button = _mode_buttons[mid]
		var selected: bool = mid == mode
		var label := "✓ 主线模式" if mid == "story" else "✓ 装修模式"
		var plain := "主线模式" if mid == "story" else "装修模式"
		var sub := "跟着剧情一步步搭起自己的家" if mid == "story" else "免材料直接建造与摆放"
		btn.text = "%s\n%s" % [label if selected else plain, sub]
		_apply_choice_button_style(btn, selected, 10, 6)


func highlight_quality(preset_id: String) -> void:
	var labels: Dictionary = {
		"high": ["精致", "原生分辨率，体积雾"],
		"balanced": ["均衡（默认）", "FSR 80%，轻度 SSAO"],
		"low": ["流畅", "FSR 67%，适合集显"],
	}
	for qid: String in _quality_buttons:
		var btn: Button = _quality_buttons[qid]
		var selected: bool = qid == preset_id
		var pair: Array = labels.get(qid, [qid, ""])
		btn.text = "%s%s\n%s" % ["✓ " if selected else "", str(pair[0]), str(pair[1])]
		_apply_choice_button_style(btn, selected, 10, 6)


func set_prompt(key_label: String, text: String = "") -> void:
	if key_label.is_empty() or text.is_empty():
		_prompt_panel.visible = false
		_crosshair_ring.visible = false
		_crosshair.color = Color(0.957, 0.945, 0.902, 0.82)
		return
	_prompt_key_label.text = key_label
	_prompt_text_label.text = text
	_prompt_panel.visible = true
	_crosshair_ring.visible = true
	var ring_sb := _crosshair_ring.get_theme_stylebox("panel") as StyleBoxFlat
	if ring_sb != null:
		ring_sb.border_color = Color(0.94, 0.77, 0.52, 0.66)
	_crosshair.color = Color(0.94, 0.77, 0.52, 0.98)


func set_clean_meter(label_text: String, value: float, accent: Color = Color(0.94, 0.77, 0.52, 0.96)) -> void:
	if _clean_meter_panel == null:
		return
	if label_text.is_empty():
		_clean_meter_panel.visible = false
		return
	_clean_meter_panel.visible = true
	_clean_meter_label.text = label_text
	_clean_meter_fill.color = accent
	_clean_meter_fill.size.x = 260.0 * clampf(value, 0.0, 1.0)


func set_placement_mode(active: bool, item_name: String = "", dye_name: String = "") -> void:
	_placement_banner.visible = active
	if active:
		_placement_item_name = item_name
		_placement_dye_name = dye_name
		_refresh_placement_banner()


func update_placement_feedback(valid: bool, reason: String, angle_deg: int) -> void:
	_placement_is_valid = valid
	_placement_reason = reason
	_placement_angle_deg = angle_deg
	if _placement_banner != null and _placement_banner.visible:
		_refresh_placement_banner()


func _refresh_placement_banner() -> void:
	if _placement_banner == null:
		return
	var dye_part := "    C 换色(%s)" % _placement_dye_name if not _placement_dye_name.is_empty() else "    C 换色"
	if _placement_is_valid:
		_placement_banner.add_theme_stylebox_override("panel", _placement_valid_style)
		_placement_status_label.add_theme_color_override("font_color", Color(0.84, 1.0, 0.89))
		_placement_status_label.text = "摆放 %s    角度 %d°    可摆放" % [_placement_item_name, _placement_angle_deg]
	else:
		_placement_banner.add_theme_stylebox_override("panel", _placement_invalid_style)
		_placement_status_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.80))
		var why := _placement_reason if not _placement_reason.is_empty() else "当前位置无法摆放"
		_placement_status_label.text = "无法摆放 %s    %s    角度 %d°" % [_placement_item_name, why, _placement_angle_deg]
	_placement_label.text = "Q/E 或滚轮 旋转 45°    Shift+Q/E 或 Shift+滚轮 精细 15°%s    左键放下    右键取消" % dye_part


func set_rest_mode(resting: bool, label: String = "") -> void:
	_rest_banner.visible = resting
	_crosshair.visible = not resting
	if resting:
		_rest_label.text = "在%s歇息    鼠标环顾    [E]、[Space] 或 [WASD] 起身" % label
		_quest_panel.modulate.a = 0.16
		_controls_panel.modulate.a = 0.14
	else:
		_quest_panel.modulate.a = 1.0
		_controls_panel.modulate.a = 1.0


func update_expansions_ui(expansions: Dictionary, cabin_stage: int) -> void:
	_cached_expansions = expansions.duplicate()
	_cached_cabin_stage = cabin_stage
	if is_wish_open and _active_catalog_tab == "expansions":
		_rebuild_catalog_grid()


func update_status(time_weather_label: String, sheltered: bool, phase_label: String = "", light_text: String = "") -> void:
	var parts := time_weather_label.split("\t", false)
	var place_txt := parts[0] if parts.size() > 0 else time_weather_label
	var period_time_txt := parts[1] if parts.size() > 1 else ""
	var weather_txt := parts[2] if parts.size() > 2 else ""
	var pt := period_time_txt.split(" ", false)
	var period_txt := pt[0] if pt.size() > 0 else ""
	var time_txt := pt[1] if pt.size() > 1 else "--:--"
	_status_time_lbl.text = time_txt
	_status_period_lbl.text = phase_label if not phase_label.is_empty() else period_txt
	_status_place_lbl.text = place_txt
	_status_weather_lbl.text = weather_txt
	_status_shelter_lbl.text = "室内暖光" if sheltered else "户外微风"
	_status_shelter_lbl.add_theme_color_override("font_color", TEXT_GOLD if sheltered else TEXT_MINT)
	if _status_light_lbl != null:
		_status_light_lbl.text = light_text
		_status_light_lbl.visible = not light_text.is_empty()


func update_inventory(inv: Dictionary) -> void:
	_cached_inventory = inv.duplicate(true)
	var total := BackpackData.get_total_material_count(inv)
	if _hotbar_bag_btn:
		_hotbar_bag_btn.tooltip_text = "按 B 打开背包\n已有 %d 份材料" % total
	if is_backpack_open:
		_rebuild_backpack_contents()


func update_quest(view: Dictionary) -> void:
	_quest_label.text = str(view.get("label", "手记"))
	_quest_title.text = str(view.get("title", ""))
	_quest_flavor.text = str(view.get("flavor", ""))
	_quest_flavor.visible = not _quest_flavor.text.is_empty() and not _is_touch_ui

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
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_quest_reqs_box.add_child(row)

		var mark := _hud_label("●" if done else "○", 9, TEXT_MINT if done else Color(0.60, 0.66, 0.68, 0.62))
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(mark)

		var text_v := VBoxContainer.new()
		text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_v.add_theme_constant_override("separation", 0)
		text_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(text_v)

		var name_l := _hud_label(mat_name, 12, TEXT_MINT if done else TEXT_WHITE)
		text_v.add_child(name_l)
		if not hint.is_empty():
			var hint_l := _hud_label(hint, 10, Color(0.64, 0.70, 0.71, 0.80))
			hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text_v.add_child(hint_l)

		var right := _hud_label("%d / %d" % [mini(cur, req), req], 12, TEXT_MINT if done else TEXT_GOLD)
		right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(right)

	_quest_rule.visible = not reqs.is_empty() and not (_is_touch_ui and _quest_collapsed)
	_quest_reqs_box.visible = not (_is_touch_ui and _quest_collapsed)
	_quest_title.visible = not (_is_touch_ui and _quest_collapsed)

	var footer := str(view.get("footerNote", ""))
	_quest_footer.text = footer
	_quest_footer.visible = (not footer.is_empty()) and not (_is_touch_ui and _quest_collapsed)
	call_deferred("_fit_quest_panel_to_content")


func update_cozy_journal(summary: Dictionary, stats: Dictionary, placed_items: Array) -> void:
	_cached_cozy_summary = summary.duplicate(true)
	_cached_journal_stats = stats.duplicate(true)
	_cached_placed_items = placed_items
	if _cozy_badge_label:
		_cozy_badge_label.text = "%s %s    温馨度 %d" % [
			str(summary.get("rankBadge", "Lv.1")),
			str(summary.get("rankTitle", "初临山野")),
			int(summary.get("score", 0)),
		]
	call_deferred("_fit_quest_panel_to_content")
	if is_wish_open and _active_catalog_tab == "journal":
		_rebuild_catalog_grid()


func set_photo_mode(active: bool) -> void:
	is_photo_mode = active
	_photo_banner.visible = active
	if _top_scrim:
		_top_scrim.visible = not active
	if _bottom_scrim:
		_bottom_scrim.visible = not active
	_apply_hud_chrome_visibility()
	_refresh_first_day_visibility()


func set_photo_banner_hidden_for_capture(hidden: bool) -> void:
	if _photo_banner:
		_photo_banner.visible = not hidden and is_photo_mode


func _on_quest_toggle_pressed() -> void:
	_quest_collapsed = not _quest_collapsed
	_update_responsive_layout()


func set_touch_ui_mode(enabled: bool) -> void:
	_is_touch_ui = enabled
	if _controls_panel:
		_controls_panel.visible = not enabled and not is_photo_mode
	_update_responsive_layout()


func _update_responsive_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var is_compact := vp.x < 780.0 or _is_touch_ui
	var is_portrait := vp.y > vp.x

	if _status_root:
		_status_root.position = Vector2(14.0, 12.0) if is_compact else Vector2(28.0, 20.0)
		var status_w := clampf(vp.x * 0.92, 220.0, 390.0) if is_portrait else clampf(vp.x - 330.0, 230.0, 390.0)
		_status_root.custom_minimum_size = Vector2(status_w, 0.0)
	if _cozy_pill:
		_cozy_pill.visible = not (is_compact and is_portrait)

	if _quest_panel:
		var margin := 12.0 if is_compact else 24.0
		var q_w := clampf(vp.x * (0.44 if is_portrait else 0.36), 250.0, 300.0) if is_compact else 326.0
		var q_top := 98.0 if (is_compact and is_portrait) else (64.0 if _is_touch_ui else 20.0)
		_quest_panel.offset_left = -(q_w + margin)
		_quest_panel.offset_right = -margin
		_quest_panel.offset_top = q_top
	if _quest_label:
		_quest_label.add_theme_font_size_override("font_size", 9 if is_compact else 10)
	if _quest_title:
		_quest_title.add_theme_font_size_override("font_size", 17 if is_compact else 20)
		_quest_title.visible = not (_is_touch_ui and _quest_collapsed)
	if _quest_flavor:
		_quest_flavor.add_theme_font_size_override("font_size", 11 if is_compact else 12)
		_quest_flavor.visible = not _quest_flavor.text.is_empty() and not _is_touch_ui
	if _quest_rule:
		_quest_rule.visible = _quest_reqs_box.get_child_count() > 0 and not (_is_touch_ui and _quest_collapsed)
	if _quest_reqs_box:
		_quest_reqs_box.visible = not (_is_touch_ui and _quest_collapsed)
	if _quest_footer:
		_quest_footer.add_theme_font_size_override("font_size", 11)
		_quest_footer.visible = (not _quest_footer.text.is_empty()) and not (_is_touch_ui and _quest_collapsed)
	if _quest_toggle_btn:
		_quest_toggle_btn.visible = _is_touch_ui
		_quest_toggle_btn.text = "展开" if _quest_collapsed else "收起"
	call_deferred("_fit_quest_panel_to_content")

	if _help_card:
		_help_card.custom_minimum_size = Vector2(
			minf(1040.0, maxf(320.0, vp.x - 24.0)),
			minf(560.0, maxf(260.0, vp.y - 24.0))
		)
	if _help_right_col:
		_help_right_col.visible = vp.x >= 920.0

	# Adapt modal cards to fit safely inside mobile / narrow viewports
	if _start_card:
		var sw := minf(740.0, maxf(300.0, vp.x - 24.0))
		var sh := minf(640.0, maxf(260.0, vp.y - 24.0))
		_start_card.custom_minimum_size = Vector2(sw, sh)
	if _biome_grid:
		_biome_grid.columns = 1 if vp.x < 560.0 else 2
	if _firstday_panel:
		_firstday_compact = is_compact or is_portrait
		var fd_left := 12.0 if is_compact else 24.0
		var fd_width := clampf(vp.x * 0.32, 268.0, 320.0)
		_firstday_panel.offset_left = fd_left
		_firstday_panel.offset_right = fd_left + fd_width
		_firstday_panel.offset_top = clampf(vp.y * 0.5 - 130.0, 140.0, 360.0)
		_firstday_panel.offset_bottom = _firstday_panel.offset_top + 120.0
		_refresh_first_day_visibility()

	if _wish_panel:
		var ww := minf(820.0, maxf(300.0, vp.x - 24.0))
		var wh := minf(560.0, maxf(280.0, vp.y - 24.0))
		_wish_panel.custom_minimum_size = Vector2(ww, wh)
	if _wish_scroll:
		_wish_scroll.custom_minimum_size = Vector2(0, maxf(120.0, minf(300.0, vp.y - 250.0)))

	if _onb_card:
		var ow := minf(780.0, maxf(300.0, vp.x - 24.0))
		var oh := minf(620.0, maxf(260.0, vp.y - 24.0))
		_onb_card.custom_minimum_size = Vector2(ow, oh)
	if _story_complete_card:
		var scw := minf(560.0, maxf(300.0, vp.x - 28.0))
		_story_complete_card.custom_minimum_size = Vector2(scw, 0)

	if _site_aerial_dock:
		var dock_half := minf(400.0, maxf(150.0, vp.x * 0.47))
		_site_aerial_dock.offset_left = -dock_half
		_site_aerial_dock.offset_right = dock_half
	if _cabin_edit_dock:
		var edit_half := minf(390.0, maxf(150.0, vp.x * 0.47))
		_cabin_edit_dock.offset_left = -edit_half
		_cabin_edit_dock.offset_right = edit_half

	if is_wish_open:
		_rebuild_catalog_grid()
	if is_onboarding_open:
		_render_onboarding_step()


func _render_cozy_journal_tab() -> void:
	_catalog_grid.columns = 1
	var score := int(_cached_cozy_summary.get("score", 0))
	var rank_badge := str(_cached_cozy_summary.get("rankBadge", "Lv.1"))
	var rank_title := str(_cached_cozy_summary.get("rankTitle", "初临山野"))
	var next_score := int(_cached_cozy_summary.get("nextScore", 25))
	var item_count := int(_cached_cozy_summary.get("itemCount", 0))
	var caught_fish: Array = _cached_journal_stats.get("caughtFish", [])
	var unlocked_ms: Array = _cached_journal_stats.get("unlockedMilestones", [])
	var visited: Array = _cached_journal_stats.get("visitedBiomes", [])

	_add_catalog_card(
		"%s %s（温馨度 %d/%d）" % [rank_badge, rank_title, score, maxi(score, next_score)],
		["已摆 %d 件" % item_count, "游历 %d/6 风景" % visited.size()],
		"添置不同种类的家具、扩建、钓鱼和种花都能提高温馨度",
		"渔获 %d/%d    里程碑 %d/%d" % [caught_fish.size(), CozyJournal.FISH_CATALOG.size(), unlocked_ms.size(), CozyJournal.MILESTONES.size()],
		"持续成长",
		true,
		func() -> void: pass
	)

	var done_ch := 0
	for ch: Dictionary in CozyJournal.COZY_CHALLENGES:
		if CozyJournal.is_challenge_done(ch, _cached_placed_items, _cached_journal_stats):
			done_ch += 1
	_add_catalog_card(
		"心愿单（%d/%d）" % [done_ch, CozyJournal.COZY_CHALLENGES.size()],
		["自由灵感"],
		"没有时间限制",
		"",
		"心愿单",
		true,
		func() -> void: pass
	)
	for ch: Dictionary in CozyJournal.COZY_CHALLENGES:
		var ok := CozyJournal.is_challenge_done(ch, _cached_placed_items, _cached_journal_stats)
		_add_catalog_card(
			("%s %s" % ["✓" if ok else "○", str(ch["title"])]),
			["已完成" if ok else "待体验"],
			str(ch["desc"]),
			str(ch["hint"]),
			"✓ 达成" if ok else "进行中",
			true,
			func() -> void: pass
		)

	var fish_lines: PackedStringArray = []
	for f: Dictionary in CozyJournal.FISH_CATALOG:
		var fid := str(f["id"])
		if caught_fish.has(fid):
			fish_lines.append("✓ %s [%s]" % [str(f["name"]), str(f["rarity"])])
		else:
			fish_lines.append("? 未知水畔发现 [%s]" % str(f["rarity"]))
	_add_catalog_card(
		"鱼和漂流物（%d/%d）" % [caught_fish.size(), CozyJournal.FISH_CATALOG.size()],
		["水畔按 [E] 垂钓"],
		"、".join(fish_lines),
		"已钓到 %d 次，雨天有机会钓到稀有鱼" % int(_cached_journal_stats.get("totalCatches", 0)),
		"图鉴",
		true,
		func() -> void: pass
	)

	for ms: Dictionary in CozyJournal.MILESTONES:
		var ms_id := str(ms["id"])
		var ok := unlocked_ms.has(ms_id)
		var reward_str := "奖励：%s ×%d" % [CraftApi.get_material_name(str(ms["rewardMat"])), int(ms["rewardCount"])]
		_add_catalog_card(
			("%s 里程碑：%s" % ["★" if ok else "☆", str(ms["title"])]),
			["已解锁" if ok else "未解锁"],
			str(ms["desc"]),
			reward_str,
			"已领取" if ok else "探索中",
			true,
			func() -> void: pass
		)


func show_toast(message: String) -> void:
	if is_intro_active:
		return
	_toast_label.text = message
	_toast_panel.visible = not _computer_overlay_active
	_toast_timer = 2.8
