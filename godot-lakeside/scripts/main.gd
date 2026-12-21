extends Node3D

const SaveStore := preload("res://scripts/core/save_store.gd")
const RebootData := preload("res://scripts/core/reboot_data.gd")
var _save_store := SaveStore.new("user://save_data.json")
var _save_failed := false

# Physical night actions consumed by night_director (M2 card 3):
# "door_bolt" / "door_unbolt" / "door_open" / "curtain_draw" / "curtain_open" /
# "lights_on" / "lights_off". Query state via get_night_physical_state().
signal night_physical_action(action_id: String)

const MAIN_QUEST_1_REQS: Array[Dictionary] = [
	{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
]

const MAIN_QUEST_2_REQS: Array[Dictionary] = [
	{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边船屋或溪畔木棚"},
	{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
]

var time_weather: TimeWeather
var day_cycle: DayCycle
var light_network: LightNetwork
var night_director
var terrain: TerrainLake
var cabin: Cabin
var scavenge: ScavengePoints
var mailbox: MailboxSystem
var story_relics: StoryRelics
var visitor_system: VisitorSystem
var _rocker: Node3D
var _hearth_checked := false
var radio_channel_id: String = ""
var _radio_caption_timer: float = 0.0
var _radio_line_idx: int = 0
var computer_ui
var phone_messages: Array = []
var _phone_incoming: bool = false
var _phone_call_active: bool = false
var _phone_channel: String = ""
var _phone_lines: Array = []
var _phone_line_idx: int = 0
var _phone_ring_timer: float = 0.0
var _phone_ring_sfx_timer: float = 0.0
var footprints: SnowFootprints
var fishing: FishingSystem
var festival: FestivalSystem
var player: PlayerController
var harbor_vista: HarborVista
var mist_lights: MistLights
var placement: PlacementSystem
var audio: AmbientAudio
var updater: AutoUpdater
var hud: Hud
var touch_controls: TouchControls

var current_biome_id: String = "lakeside"
var current_biome: Dictionary = {}
var current_festival_id: String = "none"
var graphics_quality: String = "balanced"
var inventory: Dictionary = {}
var active_wish: Dictionary = {}
# A walk temporarily takes priority without replacing the current story blueprint.
var flower_wish: Dictionary = {}
var active_expansion_id: String = ""
var active_house_style_wish: String = ""
var placed_items: Array = []
var my_wishes: Array = []
var cleaning_decal: CleaningDecal
var props_carry: PropsCarry
const NightDirectorScript := preload("res://scripts/world/night_director.gd")
const HorizonBeaconScript := preload("res://scripts/world/horizon_beacon.gd")
const HouseCondition := preload("res://scripts/world/house_condition.gd")
const RepairSpots := preload("res://scripts/world/repair_spot.gd")
const PaintStrips := preload("res://scripts/world/paint_strip.gd")
const LakesideShowcaseScript := preload("res://scripts/world/lakeside_showcase.gd")
const ComputerUIScript := preload("res://scripts/ui/computer_ui.gd")
var condition: HouseCondition
var repairs: RepairSpots
var paint: PaintStrips
var lakeside_showcase: LakesideShowcaseScript
var showcase_mode: bool = false
var _scrub_button_down := false
var _hammer_button_down := false
var _hammer_buffer := 0.0
var _renovation_step := ""
var _mop_swing_clock := 0.0
var _mop_was_scrubbing := false
var _last_scrub_pos := Vector3.INF
var _last_scrub_dir := Vector3.INF
var _cleaning_hint_shown := false
var _clean_complete_day := -1
var journal_stats: Dictionary = {}
var photo_mode: bool = false
var equipped_tool: String = "axe"

# v2.0 (save v3) persistent skeleton: world progress moved from legacy sandbox into commissions.
var properties: Dictionary = {}
var commission := preload("res://scripts/world/commission_manager.gd").new()
var commissions_state: Dictionary = {}
var active_buffs: Array = []
var horizon_lights: Array = []
var horizon_beacon
var night_flags: Dictionary = {}
var tool_tiers: Dictionary = {}
var funds: int = 0
var v3_lifestyle := false
var legacy_m1_trial := false
var _v3_home_bought := 0
var _v3_seen_light := false
var _pending_purchase_cost := 0
const V3_INTRO_LINES: Array[String] = [
	"在城里熬了七年，我辞了职，拿积蓄买下湖边这间空了两年的老木屋",
	"老朋友老顾在这边住了十几年，帮我找的房，前阵子还说以后帮他收拾几间老屋赚点生活费",
	"手续刚办完，钥匙留在屋里工作台上。先过去推门看看新家吧",
]
var _v3_intro_active: bool = false
var _v3_intro_idx: int = 0
var _v3_intro_timer: float = 0.0
var _v3_offer_call_delay: float = -1.0

# Dual-mode journey & onboarding state
const TUTORIAL_TOTAL_STEPS := 4

var app_phase: String = "playing" # "onboarding" | "site_aerial" | "site_walking" | "cabin_edit" | "playing"
var game_mode: String = "story" # "story" | "free_build"
var tutorial_done: bool = true
var tutorial_active: bool = false
var tutorial_step: int = 0
var comfort_motion: String = "full"
var comfort_sensitivity: float = 1.0
var comfort_invert_y: bool = false
var comfort_show_hands: bool = true
var journey_profile: Dictionary = {}
var story_chapter: int = 0
# Opt-in only for the isolated Play-M5 run and its capture fixture.
const SLICE_DUSK := DayCycle.NIGHT_START - 5.0 / TimeWeather.DAY_DURATION_SECONDS
var m5_slice := false
var _slice_dawn := false
var _slice_knock_over := false
var _slice_seen_light := false
var camp_center: Vector2 = Vector2(0.0, 0.5)
var camp_placed: bool = true
var cabin_yaw: float = 0.0

var _edit_orig_pos: Vector3 = Vector3.ZERO
var _edit_orig_yaw: float = 0.0
var _edit_target_pos: Vector3 = Vector3.ZERO
var _edit_target_yaw: float = 0.0
var _edit_valid: bool = true
var _edit_dragging: bool = false
var _last_day_seen: int = 0
var _guide_timer: float = 0.0
var _active_requirements: Array = []

var _preview_camera: Camera3D
var _site_marker: MeshInstance3D
var _site_marker_mat: StandardMaterial3D
var _selected_site_index: int = 0
var _walk_candidate_pos: Vector3 = Vector3.ZERO
var _walk_candidate_valid: bool = false

var _elapsed: float = 0.0
var _save_timer: float = 0.0
var _chime_timer: float = 11.0
var _pending_placement_bp: Dictionary = {}
var _relocating_item: Dictionary = {}
var _shed_placement_key: String = ""
var _relocating_shed_item: Dictionary = {}
var _placement_undo_stack: Array[Dictionary] = []
const MAX_PLACEMENT_UNDO := 20
var _evening_summary_shown_day: int = -2
var _today_placed_names: Array[String] = []
var _today_catches: int = 0
var _today_scavenges: int = 0
var _day_start_cozy: int = -1
var _starter_active: bool = false
var _starter_free_item: bool = false
var _door_just_unbolted: bool = false
var _door_unbolt_elapsed: float = 0.0


func _ready() -> void:
	# Allow shrinking to a cozy desktop companion window
	get_window().min_size = Vector2i(480, 300)

	# Web / mobile performance guard: keep 3D crisp yet cool & smooth on WebGL2 / iPhone Safari
	if OS.has_feature("web"):
		var is_mobile_web := DisplayServer.is_touchscreen_available()
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		get_viewport().scaling_3d_scale = 0.62 if is_mobile_web else 0.78
		Engine.max_fps = 30 if is_mobile_web else 60

	var saved := _load_save_data()
	RebootData.load_commission_data()
	RebootData.load_night_events()
	Keybindings.load_from_save(saved.get("keybinds", null))
	Keybindings.apply()
	journey_profile = JourneyProfile.create_default_profile()
	if not saved.is_empty():
		var saved_prof: Variant = saved.get("journeyProfile", null)
		if saved_prof is Dictionary:
			for k in saved_prof:
				journey_profile[k] = saved_prof[k]
		game_mode = str(saved.get("gameMode", journey_profile.get("mode", "story")))
		story_chapter = maxi(0, int(saved.get("storyChapter", int(saved.get("cabinStage", 0)))))
		camp_placed = bool(saved.get("campPlaced", true))
		var cp: Variant = saved.get("campCenter", [0.0, 0.5])
		if cp is Array and cp.size() >= 2:
			camp_center = Vector2(float(cp[0]), float(cp[1]))
		cabin_yaw = float(saved.get("cabinYaw", 0.0))

	current_biome_id = str(saved.get("biomeId", journey_profile.get("biome", "lakeside"))) if not saved.is_empty() else "lakeside"
	if not BiomeConfig.is_valid_biome_id(current_biome_id):
		current_biome_id = "lakeside"
	current_biome = BiomeConfig.get_biome(current_biome_id)

	# Instantiate all modular systems procedurally
	time_weather = TimeWeather.new()
	add_child(time_weather)
	time_weather.set_biome(current_biome, true)
	day_cycle = DayCycle.new()
	add_child(day_cycle)

	terrain = TerrainLake.new()
	add_child(terrain)
	terrain.set_camp_center(camp_center)
	terrain.set_biome(current_biome)

	cabin = Cabin.new()
	add_child(cabin)
	var camp_y := terrain.get_height_at(camp_center.x, camp_center.y)
	cabin.global_position = Vector3(camp_center.x, camp_y, camp_center.y)
	cabin.rotation.y = cabin_yaw
	cabin.set_roof_snow(bool(current_biome.get("has_roof_snow", false)))
	if festival:
		festival.sync_to_cabin(cabin.global_position, cabin.visible, cabin.stage, cabin_yaw)
	if mailbox:
		mailbox.sync_to_cabin(cabin.global_position, cabin.visible, cabin_yaw, terrain)
	time_weather.set_roof_collider_pos(cabin.global_position, cabin_yaw)

	scavenge = ScavengePoints.new()
	add_child(scavenge)
	scavenge.rebuild(terrain, current_biome, camp_center)

	mailbox = MailboxSystem.new()
	add_child(mailbox)
	mailbox.sync_to_cabin(cabin.global_position, cabin.visible, cabin_yaw, terrain)

	story_relics = StoryRelics.new()
	add_child(story_relics)
	story_relics.rebuild(terrain, current_biome, camp_center, cabin_yaw, {})

	visitor_system = VisitorSystem.new()
	add_child(visitor_system)
	visitor_system.sync_to_cabin(cabin.global_position, cabin.visible, cabin_yaw, terrain)
	visitor_system.cat_adopted.connect(_on_cat_adopted)
	visitor_system.traveler_arrived.connect(_on_traveler_arrived)

	footprints = SnowFootprints.new()
	add_child(footprints)

	mist_lights = MistLights.new()
	add_child(mist_lights)

	fishing = FishingSystem.new()
	add_child(fishing)
	fishing.fish_bite_started.connect(_on_fish_bite_started)
	fishing.fish_caught.connect(_on_fish_caught)
	fishing.fishing_cancelled.connect(_on_fishing_cancelled)

	festival = FestivalSystem.new()
	add_child(festival)
	festival.santa_flyby_started.connect(_on_santa_flyby_started)
	festival.santa_gift_dropped.connect(_on_santa_gift_dropped)
	festival.gift_opened.connect(_on_santa_gift_opened)
	festival.snowman_interacted.connect(_on_snowman_interacted)

	player = PlayerController.new()
	add_child(player)
	player.water_blocker_callable = Callable(self, "_is_water_blocked_for_player")
	player.rest_state_changed.connect(_on_rest_state_changed)
	player.jumped.connect(func() -> void: audio.play_jump())
	player.landed.connect(func(impact: float) -> void: audio.play_land(impact))
	player.reset_pose(cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.35), 0.0, -0.05)

	harbor_vista = HarborVista.new()
	harbor_vista.name = "HarborVista"
	add_child(harbor_vista)
	harbor_vista.attach_camera(player.camera)
	harbor_vista.attach_environment(time_weather.env)
	harbor_vista.set_vista_active(false)

	_build_preview_camera_and_marker()

	placement = PlacementSystem.new()
	add_child(placement)
	placement.setup(player.camera)
	light_network = LightNetwork.new()
	add_child(light_network)
	placement.item_confirmed.connect(_on_placement_confirmed)
	placement.placement_cancelled.connect(_on_placement_cancelled)
	placement.placed_items_changed.connect(_on_placed_items_changed)
	placement.preview_state_changed.connect(_on_placement_preview_state_changed)
	placement.placement_rejected.connect(_on_placement_rejected)

	cleaning_decal = CleaningDecal.new()
	cabin.add_child(cleaning_decal)
	cleaning_decal.spot_cleaned.connect(_on_grime_spot_cleaned)
	cleaning_decal.chain_started.connect(_on_grime_chain_started)
	cleaning_decal.all_cleaned.connect(_on_grime_all_cleaned)
	props_carry = PropsCarry.new()
	cabin.add_child(props_carry)
	props_carry.trash_binned.connect(_on_trash_binned)
	props_carry.trash_returned.connect(func(in_hand: bool) -> void:
		hud.show_toast("没扔进筐，筐在门外左边" if in_hand else "垃圾已放回屋内原位")
	)
	props_carry.trash_picked.connect(_on_trash_picked)
	props_carry.trash_dropped.connect(_on_trash_dropped)

	audio = AmbientAudio.new()
	add_child(audio)
	if visitor_system != null:
		visitor_system.set_audio(audio)

	night_director = NightDirectorScript.new()
	add_child(night_director)
	night_director.setup(cabin, audio, night_flags)

	updater = AutoUpdater.new()
	add_child(updater)
	updater.update_check_finished.connect(_on_update_check_finished)
	updater.download_progress.connect(_on_update_download_progress)
	updater.route_switched.connect(_on_update_route_switched)
	updater.update_ready.connect(_on_update_ready)
	updater.update_failed.connect(_on_update_failed)

	hud = Hud.new()
	add_child(hud)
	add_child(commission)
	commission.setup(player, terrain, hud)
	commission.progress_changed.connect(_persist_state)
	commission.shed_powered_on.connect(_on_shed_powered_on)
	horizon_beacon = HorizonBeaconScript.new()
	add_child(horizon_beacon)
	horizon_beacon.build()
	_apply_horizon_lights()
	lakeside_showcase = LakesideShowcaseScript.new()
	add_child(lakeside_showcase)
	if commission.shed_props != null:
		commission.shed_props.trash_binned.connect(_on_shed_trash_binned)
	hud.start_clicked.connect(_on_start_clicked)
	hud.showcase_clicked.connect(_on_showcase_clicked)
	hud.new_journey_clicked.connect(_on_new_journey_clicked)
	hud.quit_clicked.connect(func() -> void:
		_persist_state()
		get_tree().quit()
	)
	hud.biome_selected.connect(_on_select_biome)
	hud.weather_selected.connect(_on_select_weather)
	hud.festival_selected.connect(_on_select_festival)
	hud.quality_selected.connect(_on_select_quality)
	hud.wish_closed.connect(_on_wish_closed)
	hud.expansion_wished.connect(_on_expansion_wished)
	hud.catalog_item_selected.connect(_on_catalog_item_selected)
	hud.my_wish_selected.connect(_on_my_wish_selected)
	hud.blueprint_code_imported.connect(_on_blueprint_code_imported)
	hud.surface_style_selected.connect(_on_surface_style_selected)
	hud.furnish_requested.connect(_furnish_nordic_room)
	hud.house_style_selected.connect(_on_house_style_selected)
	hud.mode_selected.connect(_on_mode_selected)
	hud.onboarding_preview_biome.connect(_on_onboarding_preview_biome)
	hud.onboarding_preview_weather.connect(_on_onboarding_preview_weather)
	hud.onboarding_preview_festival.connect(_on_onboarding_preview_festival)
	hud.onboarding_completed.connect(_on_onboarding_completed)
	hud.story_switch_to_decorate_clicked.connect(_on_story_switch_to_decorate)
	hud.story_keep_playing_clicked.connect(_on_story_keep_playing)
	hud.tool_selected.connect(_on_select_tool)
	hud.backpack_closed.connect(_on_modal_closed)
	hud.mailbox_claim_clicked.connect(_on_mailbox_claim)
	hud.mailbox_closed.connect(_on_modal_closed)
	hud.site_anchor_selected.connect(_on_site_anchor_selected)
	hud.site_confirm_aerial_clicked.connect(_on_site_confirm_aerial)
	hud.site_switch_walk_clicked.connect(_enter_site_walking)
	hud.cabin_edit_requested.connect(_enter_cabin_edit)
	hud.cabin_edit_rotate_left.connect(func() -> void: _rotate_cabin_edit(15.0))
	hud.cabin_edit_rotate_right.connect(func() -> void: _rotate_cabin_edit(-15.0))
	hud.cabin_edit_confirm.connect(_confirm_cabin_edit)
	hud.cabin_edit_cancel.connect(_cancel_cabin_edit)
	hud.update_action_clicked.connect(_on_update_action_clicked)
	hud.open_website_clicked.connect(func() -> void: updater.open_download_website())
	hud.help_closed.connect(_on_modal_closed)
	hud.reading_closed.connect(_on_modal_closed)
	hud.radio_channel_selected.connect(_on_radio_channel_selected)
	hud.radio_closed.connect(_on_modal_closed)
	hud.phone_closed.connect(_on_modal_closed)
	hud.phone_call_accepted.connect(_phone_answer_call)
	hud.phone_call_declined.connect(_phone_decline_call)
	hud.phone_call_next.connect(_phone_advance_call)
	hud.phone_shop_requested.connect(_on_phone_shop_requested)
	hud.visitor_trade_clicked.connect(_on_visitor_trade)
	hud.visitor_closed.connect(_on_modal_closed)
	hud.delivery_summary_closed.connect(_on_modal_closed)
	computer_ui = ComputerUIScript.new()
	add_child(computer_ui)
	computer_ui.closed.connect(_on_computer_closed)
	computer_ui.accept_commission_requested.connect(_on_computer_accept_requested)
	computer_ui.shop_requested.connect(_on_computer_shop_requested)
	hud.comfort_changed.connect(_on_comfort_changed)
	hud.keybindings_changed.connect(_on_keybindings_changed)

	day_cycle.phase_changed.connect(_on_day_phase_changed)
	day_cycle.dusk_warning.connect(_on_dusk_warning)
	day_cycle.night_ended.connect(_on_night_ended)
	day_cycle.settlement_finished.connect(_on_settlement_finished)
	night_physical_action.connect(night_director.on_physical_action)
	night_director.event_warning.connect(_on_night_event_warning)
	night_director.event_warning_cleared.connect(_on_night_event_warning_cleared)
	night_director.event_resolved.connect(_on_night_event_resolved)

	touch_controls = TouchControls.new()
	add_child(touch_controls)
	touch_controls.touch_mode_activated.connect(func() -> void:
		player.touch_mode = true
		hud.set_touch_ui_mode(true)
		_update_mobile_viewport_scale()
		if OS.has_feature("web"):
			get_viewport().scaling_3d_scale = 0.62
			Engine.max_fps = 30
	)
	touch_controls.look_delta.connect(func(d: Vector2) -> void: player.apply_touch_look(d))
	touch_controls.move_changed.connect(func(v: Vector2, sp: bool) -> void:
		player.touch_move_input = v
		player.touch_sprint = sp
	)
	touch_controls.interact_pressed.connect(func() -> void:
		if app_phase == "site_walking":
			if _walk_candidate_valid:
				_confirm_camp_site(_walk_candidate_pos)
			else:
				hud.show_toast("换块平地扎营，离水边和拾荒点远些")
		elif player.is_resting:
			player.exit_rest(true)
		else:
			_handle_interact()
	)
	touch_controls.jump_pressed.connect(func() -> void: player.request_jump())
	touch_controls.phone_pressed.connect(func() -> void: _toggle_phone())
	touch_controls.catalog_pressed.connect(func() -> void:
		if _hands_busy():
			return
		if app_phase == "playing" and not hud.is_wish_open:
			if player.is_resting:
				player.exit_rest(true)
			if placement.is_active:
				placement.cancel(true)
			hud.update_expansions_ui(cabin.expansions, cabin.stage)
			player.movement_enabled = false
			player.set_pointer_locked(false)
			hud.set_start_overlay_visible(false)
			hud.set_starter_recommendations(_starter_recommended_items())
			hud.open_wish()
			_advance_tutorial(0)
	)
	touch_controls.menu_pressed.connect(func() -> void:
		if placement.is_active:
			placement.cancel(true)
		elif player.is_pointer_locked:
			player.set_pointer_locked(false)
		else:
			player.set_pointer_locked(true)
	)
	touch_controls.time_pressed.connect(_toggle_manual_time)
	touch_controls.weather_pressed.connect(func() -> void:
		var next_w := time_weather.cycle_weather()
		hud.highlight_weather(next_w)
		_persist_state()
		_show_weather_switched_toast(next_w)
	)
	touch_controls.biome_pressed.connect(func() -> void:
		if _hands_busy():
			return
		var idx := BiomeConfig.BIOME_ORDER.find(current_biome_id)
		var next_id := BiomeConfig.BIOME_ORDER[(idx + 1) % BiomeConfig.BIOME_ORDER.size()]
		_apply_biome(next_id, true)
		if not cabin.is_inside(player.global_position):
			var spawn_y := Cabin.FLOOR_Y + 0.05 if cabin.stage >= 0 else 0.12
			player.reset_pose(cabin.global_position + Vector3(0.0, spawn_y, 0.35), player.rotation.y)
		hud.show_toast("已到达%s" % current_biome["name"])
	)
	touch_controls.place_rotate_left_pressed.connect(func() -> void: placement.rotate_left())
	touch_controls.place_rotate_right_pressed.connect(func() -> void: placement.rotate_right())
	touch_controls.place_confirm_pressed.connect(func() -> void: placement.confirm())
	touch_controls.place_cancel_pressed.connect(func() -> void: placement.cancel(true))
	if touch_controls.is_touch_device:
		player.touch_mode = true
		hud.set_touch_ui_mode(true)

	get_viewport().size_changed.connect(_update_mobile_viewport_scale)
	_update_mobile_viewport_scale()

	if OS.has_feature("web"):
		hud.set_update_ui("网页版 %s（自动更新）" % updater.get_version_label(), "已为最新", true, true)
	else:
		hud.set_update_ui("单机版 %s" % updater.get_version_label(), "检查更新", false, false)

	player.pointer_lock_changed.connect(func(locked: bool) -> void:
		if app_phase == "playing" and not _v3_intro_active and not hud.is_wish_open and not hud.is_onboarding_open and not hud.is_story_complete_open and not hud.is_backpack_open and not hud.is_mailbox_open and not hud.is_help_open and not hud.is_reading_open and not hud.is_radio_open and not hud.is_phone_open and not hud.is_visitor_open and not hud.is_delivery_summary_open and not (computer_ui != null and computer_ui.is_open):
			hud.set_start_overlay_visible(not locked)
	)

	# Initialize game state & restore save if available
	inventory = CraftApi.create_empty_inventory()
	journal_stats = CozyJournal.create_default_stats()
	equipped_tool = "axe"
	_load_reboot_state({})
	if mailbox:
		mailbox.reset_for_new_journey(journal_stats)
	hud.highlight_tool(equipped_tool)
	hud.update_backpack_relics([])
	if not saved.is_empty():
		_load_reboot_state(saved)
		var saved_js: Variant = saved.get("journalStats", null)
		if saved_js is Dictionary:
			for k in saved_js:
				journal_stats[k] = saved_js[k]
		var saved_phone: Variant = saved.get("phoneMessages", [])
		if saved_phone is Array:
			phone_messages = saved_phone.duplicate(true)
		cabin.set_house_style(str(saved.get("houseStyle", JourneyProfile.get_recommended_house_style(journey_profile))))
		cabin.set_stage(int(saved.get("cabinStage", 0)))
		cabin.set_wall_surface(str(saved.get("wallSurface", "default")))
		cabin.set_floor_surface(str(saved.get("floorSurface", "default")))
		var saved_wishes: Variant = saved.get("myWishes", [])
		if saved_wishes is Array:
			my_wishes = saved_wishes
		hud.set_my_wishes(my_wishes)
		hud.set_surface_styles(cabin.wall_surface_style, cabin.floor_surface_style)
		cabin.set_door_open(bool(saved.get("doorOpen", false)))
		cabin.set_door_bolted(bool(saved.get("doorBolted", false)))
		cabin.set_campfire_lit(bool(saved.get("campfireLit", true)))
		var saved_inv: Variant = saved.get("inventory", {})
		if saved_inv is Dictionary:
			for k in CraftApi.MATERIAL_IDS:
				inventory[k] = int(saved_inv.get(k, 0))
		var saved_wish: Variant = saved.get("activeWish", null)
		if saved_wish is Dictionary:
			active_wish = saved_wish
		active_house_style_wish = str(saved.get("activeHouseStyleWish", ""))
		var saved_exps: Variant = saved.get("expansions", {})
		if saved_exps is Dictionary:
			for exp_id: String in Cabin.EXPANSION_ORDER:
				cabin.set_expansion_built(exp_id, bool(saved_exps.get(exp_id, false)))
		var saved_exp_id := str(saved.get("activeExpansionId", ""))
		if Cabin.EXPANSION_DEFS.has(saved_exp_id) and not cabin.is_expansion_built(saved_exp_id):
			active_expansion_id = saved_exp_id
		var saved_placed: Variant = saved.get("placedItems", [])
		if saved_placed is Array:
			placed_items = saved_placed
			for item in placed_items:
				if item is Dictionary:
					placement.spawn_placed_item(item)
					if game_mode == "story":
						mailbox.remember_vase(journal_stats, item.get("blueprint", {}))
		time_weather.day_count = maxi(0, int(saved.get("dayCount", 0)))
		_last_day_seen = time_weather.day_count
		scavenge.set_day(_last_day_seen)
		var flower_id := str(saved.get("flowerWish", ""))
		if flower_id in ["cat_window_wildflowers", "cat_wildflower_vase"] and game_mode == "story":
			flower_wish = CraftCatalog.get_by_id(flower_id)
			flower_wish["catalogId"] = flower_id
		time_weather.time_of_day = float(saved.get("timeOfDay", current_biome["default_time_of_day"]))
		var saved_weather := str(saved.get("weather", current_biome["default_weather"]))
		if BiomeConfig.is_valid_weather(saved_weather):
			time_weather.set_weather(saved_weather)

		var saved_fest := str(saved.get("festivalId", journey_profile.get("festival", "none")))
		_apply_festival(saved_fest, false)

		var saved_qual := str(saved.get("graphicsQuality", "balanced"))
		_apply_graphics_quality(saved_qual, false)
		tutorial_done = bool(saved.get("tutorialDone", true))
		tutorial_active = bool(saved.get("tutorialActive", false)) and not tutorial_done
		tutorial_step = clampi(int(saved.get("tutorialStep", 0)), 0, TUTORIAL_TOTAL_STEPS)
		_starter_active = bool(saved.get("starterActive", false)) and not tutorial_done
		_load_comfort(saved.get("comfort", {}))
		_sync_first_day_guide()
		_sync_starter_guide()

		if cabin.stage < 0:
			player.reset_pose(cabin.global_position + Vector3(0.0, 0.12, 0.4), 0.0, -0.05)

		var saved_tool := str(saved.get("equippedTool", "axe"))
		if saved_tool == "none" or BackpackData.TOOL_DEFS.has(saved_tool):
			equipped_tool = saved_tool
		hud.highlight_tool(equipped_tool)
		var saved_mb: Variant = saved.get("mailbox", {})
		if saved_mb is Dictionary:
			mailbox.deserialize(saved_mb, journal_stats)
		else:
			mailbox.reset_for_new_journey(journal_stats)
		hud.update_backpack_relics(journal_stats.get("relics", []))
		_sync_story_and_visitors()

		hud.highlight_biome(current_biome_id)
		hud.highlight_weather(time_weather.weather)
		hud.highlight_festival(current_festival_id)
		hud.highlight_quality(graphics_quality)
		_restore_story_target(true)
		_sync_hud_journey_mode()
		_sync_commission()
		_refresh_quest_and_inventory()

		if game_mode == "free_build" and not camp_placed:
			_enter_site_aerial()
		else:
			app_phase = "playing"
			hud.set_start_overlay_visible(true)
	else:
		# Brand new journey -> launch atmospheric 4-question onboarding quiz!
		_apply_graphics_quality("balanced", false)
		tutorial_done = true
		tutorial_active = false
		tutorial_step = 0
		_load_comfort({})
		_sync_first_day_guide()
		var saved_tool := str(saved.get("equippedTool", "axe"))
		if saved_tool == "none" or BackpackData.TOOL_DEFS.has(saved_tool):
			equipped_tool = saved_tool
		hud.highlight_tool(equipped_tool)
		var saved_mb: Variant = saved.get("mailbox", {})
		if saved_mb is Dictionary:
			mailbox.deserialize(saved_mb, journal_stats)
		else:
			mailbox.reset_for_new_journey(journal_stats)
		hud.update_backpack_relics(journal_stats.get("relics", []))
		_sync_story_and_visitors()

		hud.highlight_biome(current_biome_id)
		hud.highlight_weather(time_weather.weather)
		hud.highlight_festival(current_festival_id)
		hud.highlight_quality(graphics_quality)
		_enter_onboarding()

	_sync_reboot_cleaning_to_cabin(true)
	_sync_day_cycle()
	if _save_store.recovered:
		hud.show_toast("已从上一次备份恢复小屋进度")
	elif _save_store.write_blocked:
		hud.show_toast("存档无法读取或版本较新，已暂停保存以保护原进度")
	elif _save_store.migrated_from > 0:
		hud.show_toast("已迁移旧版存档进度至新版")

	if OS.get_cmdline_user_args().has("--showcase"):
		call_deferred("enter_showcase_mode")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and app_phase == "playing":
		_persist_state()


func _update_harbor(city: bool, in_penthouse: bool) -> void:
	var active := city or in_penthouse
	var far_clip := HarborVista.HARBOR_FAR + 80.0 if active else 260.0
	player.camera.far = far_clip
	_preview_camera.far = far_clip
	if active:
		# Keep the city fixed to its quay even when the player moves or rotates home.
		if city:
			harbor_vista.global_transform = Transform3D(Basis.IDENTITY, Vector3.UP * (TerrainLake.WATER_LEVEL - HarborVista.WATER_Y))
		else:
			var hero_yaw := 0.0 if cabin.house_style == "sky_attic" else PI * 0.5
			harbor_vista.global_transform = Transform3D(Basis(Vector3.UP, cabin.rotation.y + hero_yaw), cabin.global_position)
		harbor_vista.has_quay = city
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			harbor_vista.attach_camera(camera)
		harbor_vista.sync_environment(time_weather.get_night_factor(), time_weather.get_rain_intensity(), time_weather.get_sun_direction())
	harbor_vista.set_vista_active(active)


func _update_light_network(dt: float, allow_accounting: bool = true) -> void:
	# Recompute the light tiers immediately (dt = 0 after a switch toggle so
	# the HUD status and toasts reflect the new state in the same frame).
	var breaker_power := condition != null and condition.breaker_on
	var porch_buff := active_buffs.has("lakeside_porch_efficiency") and str(current_biome.get("id", "lakeside")) == "lakeside"
	light_network.update(
		dt,
		placed_items,
		placement,
		cabin,
		_guiding_renovation(),
		breaker_power,
		day_cycle.is_night(),
		day_cycle.is_dark(),
		allow_accounting and app_phase == "playing",
		porch_buff
	)
	if light_network.porch_lamp_lit:
		cabin.ignite_porch_lamp()
	else:
		cabin.reset_porch_lamp()


func _hands_busy() -> bool:
	if not commission.carrying():
		return false
	hud.show_toast("先放下蓄电池")
	return true


func _toggle_manual_time() -> void:
	if m5_slice and (not _slice_dawn or (_slice_seen_light and not night_flags.get("laogu_living_played", false))):
		hud.show_toast("天亮后才能切换昼夜")
		return
	var now_night := time_weather.toggle_day_night()
	day_cycle.sync_state(time_weather.time_of_day, time_weather.day_count)
	_persist_state()
	hud.show_toast("天黑了" if now_night else "天亮了")


func _sync_commission() -> void:
	var laogu_offered := bool(night_flags.get("laogu_commission_offered", false)) or commission.accepted() or commission.delivered()
	commission.board_locked = (m5_slice and (not _slice_dawn or _guiding_renovation())) or (v3_lifestyle and (_guiding_renovation() or not laogu_offered))
	commission.sync(_is_reboot_cabin_context() and cabin.stage >= 0 and cabin.visible, app_phase == "playing" and not photo_mode, v3_lifestyle and game_mode == "story")
	if commission.carrying() and equipped_tool != "none":
		_on_select_tool("none")
	if not _shed_placement_key.is_empty() and (not commission.visible or not commission.active() or not commission.on_shed_platform(player.global_position.x, player.global_position.z)):
		placement.cancel(true)
	if commission.visible and app_phase == "playing" and not commission.delivered() and commission.shed_before == null and not commission.photo_busy:
		commission.capture_before()


func _process(delta: float) -> void:
	_sync_commission()
	var dt := minf(delta, 0.05)
	_elapsed += dt

	# Update onboarding & site-selection preview cameras
	if app_phase == "onboarding":
		var angle := _elapsed * 0.12
		var cam_pos := Vector3(sin(angle) * 20.0, 9.5 + sin(_elapsed * 0.25) * 0.8, cos(angle) * 20.0)
		_preview_camera.global_position = cam_pos
		_preview_camera.look_at(Vector3(0.0, 1.4, -3.5), Vector3.UP)
	elif app_phase == "site_aerial":
		_update_site_aerial_camera(dt)
	elif app_phase == "site_walking":
		_update_site_walking_preview()
	elif app_phase == "cabin_edit":
		_update_cabin_edit(dt)

	var city := bool(current_biome.get("has_city_skyline", false))
	var in_penthouse := cabin.visible and cabin.is_in_penthouse(player.global_position)
	time_weather.set_harbor_sky(city or in_penthouse)
	var has_roof := (cabin.visible and cabin.stage >= 1) or showcase_mode
	var weather_focus_pos := _preview_camera.global_position if (app_phase == "onboarding" or app_phase == "site_aerial") else player.global_position
	var clock_rate := 1.0
	if m5_slice and app_phase == "playing":
		if _slice_dawn and commission.delivered() and not _slice_seen_light:
			_update_slice_window()
		clock_rate = _slice_clock_rate()
	elif v3_lifestyle and app_phase == "playing":
		if commission.delivered() and not _v3_seen_light:
			_update_v3_window()
	time_weather.update_weather(dt, weather_focus_pos, has_roof, clock_rate)
	if not showcase_mode:
		day_cycle.update(dt, time_weather.time_of_day, time_weather.day_count, app_phase == "playing")
	if time_weather.consume_thunder() and audio != null:
		var inside_thunder := (lakeside_showcase != null and lakeside_showcase.is_player_inside(player.global_position)) if showcase_mode else (cabin.visible and cabin.is_inside(player.global_position) and cabin.stage == 2)
		audio.play_thunder(0.55 if inside_thunder else 1.0)
	var day_now := time_weather.get_day_count()
	if not showcase_mode and day_now != _last_day_seen:
		var wrapped := day_now > _last_day_seen
		_last_day_seen = day_now
		if scavenge:
			scavenge.set_day(day_now)
		if wrapped and app_phase == "playing":
			_reset_daily_tracking()
			var clue_today := not _morning_clue_text().is_empty()
			hud.show_toast("野外有新物资" + ("，门口有信" if clue_today else ""))
			_refresh_quest_and_inventory()

	var inside := (lakeside_showcase != null and lakeside_showcase.is_player_inside(player.global_position)) if showcase_mode else (cabin.visible and cabin.is_inside(player.global_position))
	_update_harbor(city, in_penthouse)
	if terrain:
		terrain.visible = not in_penthouse
	if scavenge:
		scavenge.visible = (not in_penthouse) and (not showcase_mode) and (not v3_lifestyle)
	var is_sheltered := (inside and lakeside_showcase != null and not lakeside_showcase.terrace_door_open) if showcase_mode else (inside and cabin.stage == 2 and (not cabin.door_open or in_penthouse))
	var is_partially_sheltered := (inside and not is_sheltered) if showcase_mode else (inside and cabin.stage >= 1 and not is_sheltered)

	var night_factor := time_weather.get_night_factor()
	if showcase_mode and lakeside_showcase != null:
		var tod := time_weather.time_of_day
		var dusk_f := clampf(1.0 - minf(absf(tod - 0.78), absf(tod - 0.24)) / 0.09, 0.0, 1.0)
		lakeside_showcase.update_showcase(dt, night_factor, time_weather.get_rain_intensity(), dusk_f)
	var breaker_power := condition != null and condition.breaker_on
	if not showcase_mode:
		_update_light_network(dt, true)
	if horizon_beacon != null:
		horizon_beacon.sync_frame(current_biome_id == "lakeside" and terrain.visible, time_weather.get_night_factor(), player.camera.global_position)
	if _door_just_unbolted and _elapsed - _door_unbolt_elapsed > 5.0:
		_door_just_unbolted = false
	cabin.breaker_controls_lamp = _renovation_available()
	cabin.breaker_on = breaker_power
	cabin.update_cabin(dt, _elapsed, night_factor, is_sheltered, time_weather.weather, time_weather.time_of_day)
	if night_director != null and not v3_lifestyle and not showcase_mode:
		night_director.update_tick(dt, _build_night_director_ctx())
	placement.update_light_bounce(cabin, night_factor, time_weather.get_sun_direction())
	var holding_trash := (props_carry != null and props_carry.is_carrying()) or (commission.shed_props != null and commission.shed_props.is_carrying())
	var active_tool := equipped_tool if (not showcase_mode and game_mode == "story" and app_phase == "playing" and not photo_mode and not placement.is_active and not holding_trash) else "none"
	player.set_equipped_tool(active_tool)
	if not showcase_mode and scavenge and scavenge.visible:
		scavenge.update_points(
			dt,
			_elapsed,
			time_weather.weather,
			night_factor,
			player.global_position,
			-player.camera.global_basis.z,
			player.is_flashlight_active()
		)
	_guide_timer -= dt
	if _guide_timer <= 0.0:
		_guide_timer = 0.35
		if not showcase_mode:
			_update_guide_hint()
			_update_tutorial_tick()
	if mailbox:
		mailbox.visible = cabin.visible and cabin.stage >= 0 and (not in_penthouse) and (not showcase_mode) and (not v3_lifestyle)
		if mailbox.visible:
			mailbox.update_mailbox(dt, _elapsed, journal_stats, not _morning_clue_text().is_empty())
	if story_relics:
		story_relics.visible = (not in_penthouse) and (not showcase_mode) and (not v3_lifestyle)
		if story_relics.visible:
			story_relics.update_relics(dt, _elapsed)
	if visitor_system and not showcase_mode:
		visitor_system.traveler_enabled = not v3_lifestyle
		var cozy_night := is_sheltered and not in_penthouse and night_factor >= 0.55
		if not cozy_night or not is_instance_valid(_rocker):
			_hearth_checked = false
			visitor_system.leave_hearth()
		elif not _hearth_checked and visitor_system.is_cat_adopted():
			_hearth_checked = true
			_invite_cat_to_hearth()
		visitor_system.set_context(current_biome_id, game_mode == "story")
		visitor_system.update_system(dt, _elapsed, day_now, night_factor, player.global_position, inside, in_penthouse, is_sheltered)
	_update_radio_captions(dt)
	_update_phone(dt)
	_update_v3_intro_progression(dt)
	player.jump_blocked = _phone_call_active or _v3_intro_active
	if computer_ui != null and computer_ui.is_open:
		computer_ui.update_clock(_computer_clock_text())
	terrain.update_water(_elapsed, time_weather.get_sun_direction(), time_weather.get_sky_horizon_color(), night_factor, time_weather.get_rain_intensity(), time_weather.weather)
	terrain.set_trample_source(player.global_position, app_phase == "playing" and player.is_on_floor() and not player.is_resting and not in_penthouse)
	terrain.update_harvestables(dt, _elapsed, player.global_position)
	if mist_lights:
		mist_lights.global_position = Vector3(camp_center.x, terrain.get_height_at(camp_center.x, camp_center.y), camp_center.y)
		var mist_active := time_weather.weather == "mist" and app_phase == "playing" and not in_penthouse and not photo_mode
		mist_lights.update_mist_lights(dt, _elapsed, mist_active)
	placement.update_placed_animations(dt, audio.is_vinyl_playing)
	_update_reboot_cleaning(dt)
	if festival:
		festival.update_festival(dt, _elapsed, night_factor, cabin.global_position, cabin.visible, cabin.stage, terrain, placed_items, audio)
	if fishing and fishing.is_fishing:
		fishing.update_fishing(dt, player.global_position, player.camera.global_position, -player.camera.global_basis.z)

	# Snow footprints in snowy biome or snowfall
	var is_snowy := current_biome_id == "snowy_mountain" or time_weather.weather == "snow"
	var on_wood_area := inside or (cabin.visible and cabin.is_on_deck(player.global_position))
	footprints.update_footprints(dt, player.global_position, player.rotation.y, app_phase != "onboarding" and app_phase != "site_aerial" and player.is_on_floor() and not player.is_resting, on_wood_area, is_snowy, terrain)

	# Ambient porch wind chime triggered softly by breeze
	if cabin.visible and cabin.stage >= 0:
		_chime_timer -= dt * (1.65 if time_weather.weather == "heavy_rain" else (1.45 if time_weather.weather == "rain" or time_weather.weather == "snow" else 1.0))
		if _chime_timer <= 0.0:
			_chime_timer = randf_range(14.0, 25.0)
			var chime_dist := player.global_position.distance_to(cabin.get_wind_chime_world_pos())
			if chime_dist < 18.0:
				cabin.ring_wind_chime(0.55)
				audio.play_wind_chime(is_sheltered or chime_dist > 8.5)

	# v0.38-a night hush: driven every frame so loads/sleeps that jump
	# straight into night still collapse the daylight bed smoothly.
	audio.set_night_mode(day_cycle.is_night())
	audio.update_acoustics(
		dt,
		is_sheltered,
		is_partially_sheltered,
		time_weather.weather,
		current_biome.get("water_mode", "lake") == "stream"
	)

	if app_phase != "playing" or photo_mode:
		hud.set_prompt("")
	elif player.is_resting:
		hud.set_prompt("")
	elif placement.is_active:
		placement.update_preview()
		hud.set_prompt("")
	elif player.is_pointer_locked and not hud.is_wish_open:
		_update_interaction_prompt()
	else:
		hud.set_prompt("")

	var status_extra := ""
	if cabin.door_bolted:
		status_extra += "    门闩已拉"
	if get_night_physical_state().get("curtains_shielded", false):
		status_extra += "    窗帘已拉"
	hud.update_status(time_weather.get_time_label(), is_sheltered, day_cycle.get_phase_label(), light_network.get_status_text() + status_extra)
	if touch_controls:
		var touch_play := (app_phase == "playing" or app_phase == "site_walking") and player.is_pointer_locked and not hud.is_wish_open and not hud.is_onboarding_open
		touch_controls.set_gameplay_active(touch_play)
		touch_controls.set_placement_mode(placement.is_active)
		if touch_play and not placement.is_active:
			if player.is_resting:
				touch_controls.set_interact_highlighted(true, "起身")
			elif app_phase == "site_walking":
				touch_controls.set_interact_highlighted(_walk_candidate_valid, "扎营")
			else:
				var tgt := _get_current_interact_target()
				touch_controls.set_interact_highlighted(not tgt.is_empty(), "提竿" if (fishing and fishing.is_biting) else "交互")

	if app_phase == "playing":
		if _day_start_cozy < 0:
			_day_start_cozy = _current_cozy_score()
		_try_show_evening_summary(day_now, is_sheltered, night_factor)
		_save_timer += dt
		if _save_timer > 8.0:
			_save_timer = 0.0
			_persist_state()


func _current_cozy_score() -> int:
	if cabin == null:
		return 0
	var summary := CozyJournal.compute_cozy_summary(placed_items, cabin.expansions, cabin.stage, journal_stats)
	return int(summary.get("score", 0))


func _reset_daily_tracking() -> void:
	_today_placed_names.clear()
	_today_catches = 0
	_today_scavenges = 0
	_day_start_cozy = _current_cozy_score()


func _get_cat_finds_list() -> Array:
	var raw: Variant = journal_stats.get("catFinds", [])
	var out: Array = []
	if raw is Array:
		for item: Variant in raw:
			var s := str(item).strip_edges()
			if not s.is_empty() and not out.has(s):
				out.append(s)
	return out


func _sync_story_and_visitors() -> void:
	if story_relics:
		story_relics.rebuild(terrain, current_biome, camp_center, cabin_yaw, journal_stats)
	if visitor_system:
		visitor_system.set_context(current_biome_id, game_mode == "story")
		visitor_system.set_cat_adopted(bool(journal_stats.get("catAdopted", false)))
		visitor_system.sync_discovered_finds(_get_cat_finds_list())
		visitor_system.sync_to_cabin(cabin.global_position, cabin.visible, cabin_yaw, terrain)


func _update_radio_captions(dt: float) -> void:
	if radio_channel_id.is_empty():
		return
	var ch := StoryRelics.get_channel(radio_channel_id)
	var lines: Array = ch.get("lines", [])
	if lines.is_empty():
		hud.set_radio_caption("")
		return
	_radio_caption_timer -= dt
	if _radio_caption_timer <= 0.0:
		if bool(ch.get("oneShot", false)) and _radio_line_idx >= lines.size():
			_stop_radio()
			return
		_radio_caption_timer = 6.4
		var line := str(lines[_radio_line_idx % lines.size()])
		_radio_line_idx += 1
		hud.set_radio_caption("%s：%s" % [str(ch.get("title", "短波电台")), line])


func _play_walkie_talkie(channel_id: String) -> void:
	var ch := StoryRelics.get_channel(channel_id)
	if ch.is_empty():
		return
	if v3_lifestyle and (channel_id.begins_with("v3_") or channel_id in ["laogu_living", "laogu_secret_note"]):
		_start_phone_call(channel_id)
		return
	radio_channel_id = channel_id
	_radio_line_idx = 0
	_radio_caption_timer = 0.0
	if audio != null:
		# v0.38-a walkie layer: band-passed handset voice + PTT squelch
		# key-up, distinct from the warm broadcast tuning sweep below.
		audio.set_radio_channel(channel_id, true)
		audio.play_walkie_squelch(true)
	_update_radio_captions(0.0)


func _stop_radio() -> void:
	# Walkie key-down squelch tail before the channel drops (v0.38-a).
	if audio.is_radio_walkie():
		audio.play_walkie_squelch(false)
	_phone_incoming = false
	_phone_call_active = false
	_phone_channel = ""
	_phone_lines = []
	_phone_line_idx = 0
	_phone_ring_timer = 0.0
	if hud != null:
		hud.hide_phone_incoming()
		hud.close_call_dialog()
		if hud.is_phone_open:
			hud.close_phone()
	radio_channel_id = ""
	audio.stop_radio()
	hud.set_radio_caption("")
	if hud.is_radio_open:
		hud.open_radio(StoryRelics.get_radio_channels(journal_stats.get("relics", [])), "")


func _start_phone_call(channel_id: String) -> void:
	var ch := StoryRelics.get_channel(channel_id)
	if ch.is_empty():
		return
	if _phone_incoming or _phone_call_active:
		_phone_missed_call()
	if not radio_channel_id.is_empty():
		_stop_radio()
	_phone_channel = channel_id
	_phone_lines = ch.get("lines", [])
	_phone_line_idx = 0
	_phone_incoming = true
	_phone_call_active = false
	_phone_ring_timer = 60.0
	_phone_ring_sfx_timer = 0.0
	if audio != null:
		audio.play_wind_chime(false)
	hud.set_radio_caption("")
	hud.show_phone_incoming("老顾")


func _update_phone(dt: float) -> void:
	if not _phone_incoming:
		return
	_phone_ring_timer -= dt
	_phone_ring_sfx_timer -= dt
	if _phone_ring_sfx_timer <= 0.0:
		_phone_ring_sfx_timer = 8.0
		if audio != null:
			audio.play_wind_chime(true)
	if _phone_ring_timer <= 0.0:
		_phone_missed_call()


func _phone_missed_call() -> void:
	if not _phone_incoming and not _phone_call_active:
		return
	var missed_channel := _phone_channel
	var first_line := str(_phone_lines[0]) if not _phone_lines.is_empty() else ""
	_phone_incoming = false
	_phone_call_active = false
	_phone_channel = ""
	_phone_lines = []
	_phone_line_idx = 0
	hud.hide_phone_incoming()
	hud.close_call_dialog()
	player.block_jump_briefly(0.28)
	if hud.is_phone_open:
		hud.close_phone()
	if missed_channel == "v3_laogu_offer":
		_phone_send_sms("老顾", "刚给你打电话没接上。见你家灯亮了，我栈桥对岸那间棚屋想找你翻新，工钱一千二起，要求发到你电脑平台上了，空了打开电脑看看。")
		_mark_laogu_commission_offered()
	else:
		_phone_send_sms("老顾", "刚给你打电话没接上。" + (" " + first_line if not first_line.is_empty() else ""))


func _phone_answer_call() -> void:
	if not _phone_incoming:
		return
	_phone_incoming = false
	_phone_call_active = true
	_phone_line_idx = 0
	hud.hide_phone_incoming()
	if hud.is_phone_open:
		hud.close_phone()
	if app_phase == "playing" and not hud.is_any_modal_open() and (computer_ui == null or not computer_ui.is_open):
		player.movement_enabled = true
		player.set_pointer_locked(true)
	_update_phone_call_line()


func _phone_decline_call() -> void:
	if _phone_incoming:
		_phone_missed_call()
	elif _phone_call_active:
		_phone_end_call()


func _phone_advance_call() -> void:
	if not _phone_call_active:
		return
	_phone_line_idx += 1
	if _phone_line_idx >= _phone_lines.size():
		_phone_end_call()
		return
	_update_phone_call_line()


func _update_phone_call_line() -> void:
	if _phone_lines.is_empty():
		return
	var idx := clampi(_phone_line_idx, 0, _phone_lines.size() - 1)
	hud.set_phone_call_line("老顾", str(_phone_lines[idx]), idx >= _phone_lines.size() - 1, false)


func _phone_end_call() -> void:
	var ended_channel := _phone_channel
	_phone_call_active = false
	_phone_channel = ""
	_phone_lines = []
	_phone_line_idx = 0
	hud.close_call_dialog()
	player.block_jump_briefly(0.28)
	if hud.is_phone_open:
		hud.close_phone()
	if ended_channel == "v3_laogu_offer":
		_mark_laogu_commission_offered()


func _mark_laogu_commission_offered() -> void:
	var changed := not bool(night_flags.get("laogu_commission_offered", false))
	night_flags["laogu_commission_offered"] = true
	night_flags["v3_intro_phase"] = "laogu_introduced"
	_sync_commission()
	_refresh_quest_and_inventory()
	_persist_state()
	if changed:
		hud.show_toast("老顾的委托已发到电脑上，坐到书桌前查看")


func _phone_send_sms(from: String, text: String) -> void:
	phone_messages.append({"from": from, "text": text})
	_persist_state()
	if not hud.is_phone_open:
		hud.show_toast("%s发来短信，按 %s 查看" % [from, Keybindings.label("open_phone")])


func _toggle_phone() -> void:
	if hud.is_phone_open:
		hud.close_phone()
		return
	if app_phase != "playing" or showcase_mode or photo_mode or placement.is_active:
		return
	if hud.is_wish_open or hud.is_backpack_open or hud.is_mailbox_open or hud.is_reading_open or hud.is_radio_open or hud.is_visitor_open or hud.is_help_open or hud.is_delivery_summary_open or hud.is_story_complete_open or (computer_ui != null and computer_ui.is_open):
		return
	if player.is_resting:
		player.exit_rest(true)
	_open_phone_ui()


func _phone_messages_text() -> String:
	var parts := PackedStringArray()
	for entry_v: Variant in phone_messages:
		if entry_v is Dictionary:
			var entry: Dictionary = entry_v
			parts.append("%s：%s" % [str(entry.get("from", "")), str(entry.get("text", ""))])
	return "\n".join(parts) if not parts.is_empty() else "还没有短信"


func _commission_pair_prefix() -> String:
	if commission == null:
		return ""
	var pair_prefix := commission.last_pair
	if pair_prefix.is_empty() and commission.state.get("results") is Dictionary:
		var results: Dictionary = commission.state["results"]
		var entry_v: Variant = results.get(commission.ID, null)
		if entry_v is Dictionary:
			pair_prefix = str((entry_v as Dictionary).get("photo_pair", ""))
	return pair_prefix


func _open_phone_ui() -> void:
	var commission_text := "暂时没有进行中的委托\n有空按 Tab 逛逛家具商店"
	if commission != null and commission.active():
		commission_text = "老顾的棚屋委托进行中\n要求在电脑上能看，棚屋交房在后墙"
	elif commission != null and commission.delivered():
		commission_text = "老顾的棚屋已经交房了\n过些天有新活再联系"
	var data := {
		"messages": phone_messages,
		"messages_text": _phone_messages_text(),
		"commission_text": commission_text,
		"wallet_text": "余额 ¥%d" % funds,
		"call_ringing": _phone_incoming,
		"call_active": _phone_call_active,
		"call_caller": "老顾",
		"call_line": str(_phone_lines[clampi(_phone_line_idx, 0, max(0, _phone_lines.size() - 1))]) if not _phone_lines.is_empty() else "",
		"call_is_last": _phone_line_idx >= _phone_lines.size() - 1,
	}
	var pair_prefix := _commission_pair_prefix()
	if not pair_prefix.is_empty():
		data["before_image"] = Image.load_from_file(pair_prefix + "_before.png")
		data["after_image"] = Image.load_from_file(pair_prefix + "_after.png")
	hud.open_phone(data)
	player.movement_enabled = false
	player.set_pointer_locked(false)
	hud.set_start_overlay_visible(false)


func _on_phone_shop_requested() -> void:
	hud.close_phone()
	hud.update_expansions_ui(cabin.expansions, cabin.stage)
	player.movement_enabled = false
	player.set_pointer_locked(false)
	hud.set_start_overlay_visible(false)
	hud.set_starter_recommendations(_starter_recommended_items())
	hud.open_wish()


func _sit_at_computer() -> void:
	if computer_ui == null:
		return
	var seat := cabin.get_computer_seat_world_pos()
	var mon := cabin.get_computer_world_pos()
	var dir := mon - seat
	dir.y = 0.0
	player.enter_rest(seat, atan2(-dir.x, -dir.z), "sit", "电脑前坐下", -0.06)
	_open_computer_ui()


func _open_computer_ui() -> void:
	if computer_ui == null:
		return
	hud.set_computer_overlay_active(true)
	computer_ui.open_computer(_computer_data())
	player.movement_enabled = false
	player.set_pointer_locked(false)
	hud.set_start_overlay_visible(false)


func _on_computer_closed() -> void:
	hud.set_computer_overlay_active(false)
	if player.is_resting:
		player.exit_rest(true)
	if app_phase == "playing" and not hud.is_any_modal_open():
		player.movement_enabled = true
		player.set_pointer_locked(true)


func _on_computer_shop_requested() -> void:
	if computer_ui != null:
		computer_ui.close()
	hud.update_expansions_ui(cabin.expansions, cabin.stage)
	player.movement_enabled = false
	player.set_pointer_locked(false)
	hud.set_start_overlay_visible(false)
	hud.set_starter_recommendations(_starter_recommended_items())
	hud.open_wish()


func _on_computer_accept_requested(commission_id: String) -> void:
	if commission == null or commission_id != commission.ID:
		return
	if commission.active() or commission.delivered() or commission.board_locked:
		return
	if commission.accept_commission(inventory, night_flags):
		audio.play_pickup()
		_sync_commission()
		_refresh_quest_and_inventory()
		_persist_state()
		hud.show_toast("委托已接下，去栈桥对岸的棚屋看看")
		if computer_ui != null and computer_ui.is_open:
			computer_ui.refresh(_computer_data())


func _computer_clock_text() -> String:
	var total_hours := time_weather.time_of_day * 24.0
	var hours := int(floor(total_hours)) % 24
	var mins := int(floor((total_hours - floor(total_hours)) * 60.0))
	return "第 %d 天 %02d:%02d" % [time_weather.day_count + 1, hours, mins]


func _computer_data() -> Dictionary:
	var clock_text := _computer_clock_text()
	var income := 0
	var completed := 0
	if commission != null and commission.state.get("results") is Dictionary:
		for entry_v: Variant in (commission.state["results"] as Dictionary).values():
			if entry_v is Dictionary:
				income += int((entry_v as Dictionary).get("money_earned", 0))
				completed += 1
	var empty_comm := "暂时还没有新的装修委托\n先把家里安顿好，回头老顾有活会联系你" if v3_lifestyle and not bool(night_flags.get("laogu_commission_offered", false)) else "暂时没有新的装修委托"
	var data := {
		"clock_text": clock_text,
		"commissions": _computer_commissions(),
		"empty_commission_text": empty_comm,
		"properties": _computer_properties(),
		"finance_text": "当前余额 ¥%d\n累计委托收入 ¥%d\n已完成委托 %d 单\n家里已摆放 %d 件家具" % [funds, income, completed, placed_items.size()],
		"portfolio_text": _computer_portfolio_text(income),
		"mail_entries": phone_messages,
		"mail_text": _phone_messages_text(),
	}
	var pair_prefix := _commission_pair_prefix()
	if not pair_prefix.is_empty():
		data["before_image"] = Image.load_from_file(pair_prefix + "_before.png")
		data["after_image"] = Image.load_from_file(pair_prefix + "_after.png")
	return data


func _computer_portfolio_text(income: int) -> String:
	if commission == null or not (commission.state.get("results") is Dictionary):
		return "完成第一单交房后，这里会留下装修前后的对比照片。"
	var results: Dictionary = commission.state["results"]
	var entry_v: Variant = results.get(commission.ID, null)
	if not entry_v is Dictionary:
		return "完成第一单交房后，这里会留下装修前后的对比照片。"
	var entry: Dictionary = entry_v
	var verdict := "讲究全部达成，客户很满意" if bool(entry.get("quirks_all_met", false)) else "顺利交房，屋里亮堂多了"
	return "老顾的棚屋，%s\n收入 ¥%d" % [verdict, int(entry.get("money_earned", 0))]


func _computer_commissions() -> Array:
	var out: Array = []
	var laogu_visible := (not v3_lifestyle) or bool(night_flags.get("laogu_commission_offered", false)) or (commission != null and (commission.accepted() or commission.delivered()))
	if commission != null and not commission.order.is_empty() and laogu_visible:
		var reward: Dictionary = commission.order.get("reward", {})
		var status_text := "可接取"
		var can_accept := false
		if commission.delivered():
			status_text = "已完成"
		elif commission.active():
			status_text = "进行中"
		elif commission.board_locked:
			status_text = "收拾好自家木屋后接单"
		else:
			can_accept = true
		var detail_parts := PackedStringArray(["翻新清单"])
		for task_v: Variant in commission.order.get("required_tasks", []):
			if task_v is Dictionary:
				var task: Dictionary = task_v
				var tid := str(task.get("id", ""))
				detail_parts.append(("✓ " if commission.task_done(tid) else "□ ") + str(task.get("label", tid)))
		var quirks: Dictionary = commission.evaluate_quirks()
		var met_ids: Array = quirks.get("met", []) if quirks.get("met") is Array else []
		for bonus_v: Variant in commission.order.get("quirk_bonus", []):
			if bonus_v is Dictionary:
				var bonus: Dictionary = bonus_v
				var qid := str(bonus.get("id", ""))
				detail_parts.append(("✓ " if met_ids.has(qid) else "□ ") + str(bonus.get("label", qid)))
		detail_parts.append("基础报酬 ¥%d，讲究奖金 ¥%d，不限时" % [int(reward.get("money", 0)), int(reward.get("quirk_bonus_money", 0))])
		out.append({
			"id": commission.ID,
			"title": str(commission.order.get("title", "老顾的棚屋")),
			"brief": str(commission.order.get("brief", "")),
			"meta_text": "客户 老顾，报酬 ¥%d 起，地点 对岸栈桥棚屋" % int(reward.get("money", 0)),
			"status_text": status_text,
			"can_accept": can_accept,
			"detail_text": "\n".join(detail_parts),
		})
	if commission != null and commission.pier_enabled:
		var pier_status := "已完成"
		var pier_detail := "三处灯座都已修好，桥灯亮着。"
		if commission.pier_active():
			pier_status = "进行中"
			var spot_parts := PackedStringArray(["修好三处灯座"])
			for spot_v: Variant in commission.pier_repairs.spots:
				var done: bool = int(spot_v.step) >= (spot_v.fixed as Array).size()
				spot_parts.append(("✓ " if done else "□ ") + str(spot_v.label))
			pier_detail = "\n".join(spot_parts)
		elif not commission.pier_done():
			pier_status = "到桥头接单"
			pier_detail = "到桥头木牌前接下委托，先看左手边松动的木板。"
		out.append({
			"id": commission.PIER_ID,
			"title": "栈桥照明",
			"brief": "夜里看不清桥面，把三盏灯装回去。把松动的木板钉牢就行。",
			"meta_text": "客户 老顾，报酬 ¥%d，地点 自家门前栈桥" % commission.PIER_PAY,
			"status_text": pier_status,
			"can_accept": false,
			"detail_text": pier_detail,
		})
	return out


func _computer_properties() -> Array:
	var out: Array = []
	for style_id: String in ["classic_log", "nordic_glass", "wabi_tea", "modern_villa", "european_manor"]:
		if not JourneyProfile.HOUSE_STYLE_DEFS.has(style_id):
			continue
		var def: Dictionary = JourneyProfile.HOUSE_STYLE_DEFS[style_id]
		var badge := "后续开放"
		if style_id == cabin.house_style:
			badge = "你现在住的家"
		out.append({
			"name": str(def.get("name", style_id)),
			"desc": str(def.get("description", "")),
			"tags_text": "、".join(PackedStringArray(def.get("tags", []))),
			"badge_text": badge,
			"photo_path": "res://assets/property/%s.jpg" % style_id,
		})
	return out


func _on_radio_channel_selected(channel_id: String) -> void:
	if channel_id.is_empty() or channel_id == radio_channel_id:
		_stop_radio()
		audio.play_radio_tune()
		if hud.is_radio_open:
			hud.open_radio(StoryRelics.get_radio_channels(journal_stats.get("relics", [])), "")
		return
	radio_channel_id = channel_id
	_radio_line_idx = 0
	_radio_caption_timer = 0.0
	# Broadcast stations stay warm/full-range (v0.38-a walkie split).
	audio.set_radio_channel(channel_id, false)
	audio.play_radio_tune()
	var heard: Array = journal_stats.get("radioChannelsHeard", [])
	if not heard.has(channel_id):
		heard.append(channel_id)
		journal_stats["radioChannelsHeard"] = heard
		_persist_state()
		_evaluate_and_sync_journal()
	if hud.is_radio_open:
		hud.open_radio(StoryRelics.get_radio_channels(journal_stats.get("relics", [])), radio_channel_id)


func _open_radio_ui() -> void:
	player.movement_enabled = false
	player.set_pointer_locked(false)
	hud.set_start_overlay_visible(false)
	hud.open_radio(StoryRelics.get_radio_channels(journal_stats.get("relics", [])), radio_channel_id)


func _handle_read_note(entry: Dictionary) -> void:
	if story_relics:
		story_relics.mark_collected(entry)
	var biome_id := str(entry.get("biomeId", current_biome_id))
	var ndef := StoryRelics.get_note_def(biome_id)
	var notes: Array = journal_stats.get("notesRead", [])
	var is_new := not notes.has(biome_id)
	if is_new:
		notes.append(biome_id)
		journal_stats["notesRead"] = notes
		audio.play_paper_rustle()
		_persist_state()
		_evaluate_and_sync_journal()
	else:
		audio.play_paper_rustle()
	player.movement_enabled = false
	player.set_pointer_locked(false)
	hud.set_start_overlay_visible(false)
	hud.open_reading({
		"kicker": str(ndef.get("kicker", "手写便签")),
		"title": str(ndef.get("title", "旧便签")),
		"body": str(ndef.get("body", "")),
		"footer": "已记入日志，温馨度 +2" if is_new else "",
	})


func _handle_pickup_cassette(entry: Dictionary) -> void:
	if story_relics:
		story_relics.mark_collected(entry)
	var relic_id := str(entry.get("relicId", ""))
	var biome_id := str(entry.get("biomeId", current_biome_id))
	var cdef := StoryRelics.get_cassette_def(biome_id)
	var relics: Array = journal_stats.get("relics", [])
	var is_new := false
	if not relic_id.is_empty() and BackpackData.RELIC_DEFS.has(relic_id) and not relics.has(relic_id):
		relics.append(relic_id)
		journal_stats["relics"] = relics
		hud.update_backpack_relics(relics)
		is_new = true
	audio.play_gift_open()
	_persist_state()
	_refresh_quest_and_inventory()
	if is_new:
		hud.show_toast("拾到%s，收音机新增频道%s" % [str(BackpackData.RELIC_DEFS[relic_id]["name"]), str(cdef.get("title", "旧磁带频道"))])
	else:
		hud.show_toast("这盒旧磁带已经收进背包了")


func _handle_cat_hidden_find(find: Dictionary) -> void:
	if visitor_system == null or find.is_empty():
		return
	var find_id := str(find.get("id", ""))
	if find_id.is_empty():
		return
	var finds := _get_cat_finds_list()
	if finds.has(find_id):
		visitor_system.mark_find_discovered(find_id)
		return
	finds.append(find_id)
	journal_stats["catFinds"] = finds
	visitor_system.mark_find_discovered(find_id)
	audio.play_paper_rustle()
	_persist_state()
	var toast_text := str(find.get("toast", ""))
	if not toast_text.is_empty():
		hud.show_toast(toast_text)
	var radio_id := str(find.get("radio_id", ""))
	if not radio_id.is_empty():
		_play_walkie_talkie(radio_id)


func _handle_cat_interact() -> void:
	if visitor_system == null:
		return
	if visitor_system.is_cat_adopted():
		journal_stats["catPets"] = int(journal_stats.get("catPets", 0)) + 1
		audio.play_cat_meow()
		visitor_system.pet_cat()
		_persist_state()
		hud.show_toast("橘子舒服地眯起眼睛，尾巴轻轻扫过你的脚边")
	else:
		audio.play_cat_meow()
		visitor_system.adopt_cat()


func _on_cat_adopted() -> void:
	journal_stats["catAdopted"] = true
	audio.play_gift_open()
	_persist_state()
	_refresh_quest_and_inventory()
	hud.show_toast("橘子跟你回家了，温馨度 +15")


func _on_traveler_arrived(_day: int) -> void:
	if app_phase != "playing" or photo_mode:
		return
	hud.show_toast("阿远在篝火旁，按 [%s] 换图纸" % Keybindings.label("interact"))


func _open_traveler_modal() -> void:
	if visitor_system == null:
		return
	var day := time_weather.get_day_count()
	var offer := visitor_system.get_traveler_offer(day)
	if offer.is_empty():
		return
	var bp: Dictionary = offer.get("blueprint", {})
	var want_mat := str(offer.get("wantMat", "driftwood"))
	var want_cnt := int(offer.get("wantCount", 1))
	var have := int(inventory.get(want_mat, 0))
	var can_trade := have >= want_cnt
	var bonus_mat := str(offer.get("bonusMat", "driftwood"))
	var bonus_cnt := int(offer.get("bonusCount", 1))
	var offer_text := "%s\n\n交出%s ×%d（已有 %d）\n换取%s图纸和%s ×%d\n交易后可在工作台制作" % [
		str(offer.get("line", "")),
		CraftApi.get_material_name(want_mat), want_cnt, have,
		str(bp.get("name", "新家具")),
		CraftApi.get_material_name(bonus_mat), bonus_cnt,
	]
	var trade_label := ""
	if can_trade:
		trade_label = "用%s ×%d 换%s图纸" % [CraftApi.get_material_name(want_mat), want_cnt, str(bp.get("name", "新家具"))]
	else:
		trade_label = "材料不足：还差 %d 个%s" % [maxi(0, want_cnt - have), CraftApi.get_material_name(want_mat)]
	player.movement_enabled = false
	player.set_pointer_locked(false)
	visitor_system.greet_traveler()
	hud.set_start_overlay_visible(false)
	hud.open_visitor({
		"kicker": "旅人阿远",
		"title": "换点东西？",
		"body": "我隔天路过这儿，下回带点补给来换",
		"offerText": offer_text,
		"canTrade": can_trade,
		"tradeLabel": trade_label,
	})


func _on_visitor_trade() -> void:
	if visitor_system == null:
		return
	var offer := visitor_system.get_traveler_offer(time_weather.get_day_count())
	if offer.is_empty():
		return
	var want_mat := str(offer.get("wantMat", ""))
	var want_cnt := int(offer.get("wantCount", 1))
	if int(inventory.get(want_mat, 0)) < want_cnt:
		hud.show_toast("还缺%s" % CraftApi.get_material_name(want_mat))
		return
	inventory[want_mat] = int(inventory.get(want_mat, 0)) - want_cnt
	var bonus_mat := str(offer.get("bonusMat", "driftwood"))
	var bonus_cnt := int(offer.get("bonusCount", 1))
	inventory[bonus_mat] = int(inventory.get(bonus_mat, 0)) + bonus_cnt
	var bp: Dictionary = offer.get("blueprint", {})
	var bp_name := str(bp.get("name", "新家具"))
	if not bp.is_empty():
		active_house_style_wish = ""
		active_expansion_id = ""
		active_wish = bp.duplicate(true)
	journal_stats["travelerTrades"] = int(journal_stats.get("travelerTrades", 0)) + 1
	audio.play_gift_open()
	_persist_state()
	hud.close_visitor()
	_refresh_quest_and_inventory()
	hud.show_toast("用%s ×%d 换到%s图纸和%s ×%d" % [
		CraftApi.get_material_name(want_mat), want_cnt, bp_name,
		CraftApi.get_material_name(bonus_mat), bonus_cnt,
	])


func _try_show_evening_summary(day_now: int, is_sheltered: bool, night_factor: float) -> void:
	if _guiding_renovation():
		return
	# Dawn is still dark enough to pass the lighting threshold after sleep.
	if time_weather.time_of_day >= DayCycle.MORNING_START and time_weather.time_of_day < DayCycle.DUSK_START:
		return
	if not is_sheltered or night_factor < 0.55:
		return
	if cabin.stage < 2 or not cabin.visible:
		return
	if photo_mode or placement.is_active or player.is_resting or (fishing and fishing.is_fishing):
		return
	if _evening_summary_shown_day == day_now:
		return
	if hud.is_any_modal_open():
		return
	_evening_summary_shown_day = day_now
	for item: Dictionary in placed_items:
		if item.get("isLit", true) and CraftCatalog.catalog_id(item.get("blueprint", {})) == "cat_stone_fireplace":
			_note_night_use("fireplace")
			break
	_generate_morning_clue(day_now)
	hud.open_evening_summary(_build_evening_summary_data(day_now))
	audio.play_wind_chime(true)


func _note_night_use(kind: String) -> void:
	if kind.is_empty():
		return
	var d := time_weather.get_day_count()
	if int(journal_stats.get("nightUseDay", -1)) != d:
		journal_stats["nightUseDay"] = d
		journal_stats["nightUses"] = []
	var uses: Array = journal_stats.get("nightUses", [])
	if not uses.has(kind):
		uses.append(kind)
		journal_stats["nightUses"] = uses


func _pick_clue_scavenge_node() -> Dictionary:
	if scavenge == null:
		return {}
	var visited: Array = journal_stats.get("visitedScavenge", [])
	var available: Array[Dictionary] = []
	var unvisited: Array[Dictionary] = []
	for node: Dictionary in scavenge.nodes:
		if str(node.get("kind", "")) == "weather_relic":
			continue
		available.append(node)
		if not visited.has(str(node.get("id", ""))):
			unvisited.append(node)
	var pool: Array[Dictionary] = unvisited if not unvisited.is_empty() else available
	if pool.is_empty():
		return {}
	for node: Dictionary in pool:
		var kind := str(node.get("kind", ""))
		if kind == "biome_landmark" or kind == "landmark":
			return node
	return pool[0]


func _generate_morning_clue(day_now: int) -> void:
	if game_mode != "story" or scavenge == null:
		return
	var existing: Dictionary = journal_stats.get("morningClue", {})
	if not existing.is_empty() and not bool(existing.get("visited", false)):
		return
	if int(journal_stats.get("nightUseDay", -1)) != day_now:
		return
	var uses: Array = journal_stats.get("nightUses", [])
	if uses.is_empty():
		return
	var feature := str(uses[0])
	for f in ["rocker", "fireplace", "bath"]:
		if uses.has(f):
			feature = f
			break
	var node := _pick_clue_scavenge_node()
	if node.is_empty():
		return
	var node_id := str(node.get("id", ""))
	var node_name := str(node.get("name", "附近的旧迹"))
	var biome_name := str(current_biome.get("name", "这片山谷"))
	var text := "从窗边能看见%s的%s，明天去看看" % [biome_name, node_name]
	match feature:
		"fireplace":
			text = "柴快烧完了，%s的%s还有旧木料" % [biome_name, node_name]
		"bath":
			text = "听说%s的%s还留着些旧东西" % [biome_name, node_name]
	journal_stats["morningClue"] = {
		"nightDay": day_now,
		"feature": feature,
		"nodeId": node_id,
		"nodeName": node_name,
		"biomeId": current_biome_id,
		"biomeName": biome_name,
		"text": text,
	}


func _morning_clue_text() -> String:
	if game_mode != "story":
		return ""
	var clue: Dictionary = journal_stats.get("morningClue", {})
	if clue.is_empty() or bool(clue.get("visited", false)):
		return ""
	if time_weather.get_day_count() <= int(clue.get("nightDay", 0)):
		return ""
	return str(clue.get("text", ""))


func _night_clue_node() -> Dictionary:
	if scavenge == null or _morning_clue_text().is_empty():
		return {}
	var clue: Dictionary = journal_stats.get("morningClue", {})
	if str(clue.get("biomeId", "")) != current_biome_id:
		return {}
	return scavenge.get_node_by_id(str(clue.get("nodeId", "")))


func _build_evening_summary_data(day_now: int) -> Dictionary:
	var summary := CozyJournal.compute_cozy_summary(placed_items, cabin.expansions, cabin.stage, journal_stats)
	var score := int(summary.get("score", 0))
	var before := _day_start_cozy if _day_start_cozy >= 0 else score
	var mstatus: Dictionary = mailbox.get_order_status(journal_stats) if mailbox else {}
	var order: Dictionary = mstatus.get("order", {})
	var sample: Dictionary = journal_stats.get("lastFlower", {})
	var memory := ""
	if int(sample.get("day", -1)) == day_now:
		memory = "%s，在%s旁摘了朵野花" % [BiomeConfig.get_weather_label(sample.weather), sample.source]
	var clue_preview := ""
	var clue: Dictionary = journal_stats.get("morningClue", {})
	if not clue.is_empty() and int(clue.get("nightDay", -1)) == day_now:
		clue_preview = "明早看信，跟%s有关" % str(clue.get("nodeName", "附近的旧迹"))
	return {
		"day": day_now + 1,
		"flowerNote": memory,
		"hasLetter": mstatus.get("letter", false),
		"timeLabel": time_weather.get_time_label(),
		"placedToday": _today_placed_names.duplicate(),
		"cozyNow": score,
		"cozyDelta": score - before,
		"rankTitle": str(summary.get("rankTitle", "初临山野")),
		"catchesToday": _today_catches,
		"scavengesToday": _today_scavenges,
		"mailSender": str(order.get("sender", "")),
		"mailTitle": str(order.get("title", "")),
		"mailGoal": str(order.get("goalText", "")),
		"mailReady": bool(mstatus.get("ready", false)),
		"cluePreview": clue_preview,
	}


func _show_weather_switched_toast(weather: String) -> void:
	match weather:
		"mist":
			hud.show_toast("雾里能看见对岸的灯")
		"snow":
			hud.show_toast("顺着雪地脚印找遗物")
		"rain", "heavy_rain":
			hud.show_toast("%s，水里有稀有鱼" % BiomeConfig.get_weather_label(weather))
		_:
			hud.show_toast("天气已切换为：%s" % BiomeConfig.get_weather_label(weather))


func _is_action_key(key: InputEventKey, action: String) -> bool:
	return key.keycode == Keybindings.get_key(action)


func _handle_pause_action() -> void:
	if photo_mode:
		_set_photo_mode(false)
	elif fishing and fishing.is_fishing:
		fishing.cancel("已收起鱼竿")
	elif hud.is_backpack_open:
		hud.close_backpack()
	elif hud.is_mailbox_open:
		hud.close_mailbox()
	elif hud.is_wish_open:
		hud.close_wish()
	elif placement.is_active:
		placement.cancel(true)
	elif player.is_pointer_locked:
		player.set_pointer_locked(false)
	else:
		player.set_pointer_locked(true)


func _toggle_backpack_from_input() -> void:
	if player.is_resting:
		player.exit_rest(true)
	if placement.is_active:
		placement.cancel(true)
	if hud.is_backpack_open:
		hud.close_backpack()
	else:
		player.movement_enabled = false
		player.set_pointer_locked(false)
		hud.set_start_overlay_visible(false)
		hud.update_inventory(inventory)
		hud.update_backpack_relics(journal_stats.get("relics", []))
		hud.open_backpack()


func _toggle_wish_from_input() -> void:
	if _hands_busy():
		return
	if hud.is_backpack_open:
		hud.close_backpack()
	if hud.is_mailbox_open:
		hud.close_mailbox()
	if player.is_resting:
		player.exit_rest(true)
	if placement.is_active:
		placement.cancel(true)
	if hud.is_wish_open:
		hud.close_wish()
	else:
		hud.update_expansions_ui(cabin.expansions, cabin.stage)
		player.movement_enabled = false
		player.set_pointer_locked(false)
		hud.set_start_overlay_visible(false)
		hud.set_starter_recommendations(_starter_recommended_items())
		hud.open_wish()
		_advance_tutorial(0)


func _handle_joypad_pressed(btn: InputEventJoypadButton) -> void:
	if hud.is_capturing_key():
		return
	var action := Keybindings.action_for_joypad_button(btn.button_index)
	if action.is_empty() or action == "jump":
		return
	get_viewport().set_input_as_handled()
	if _v3_intro_active:
		if action == "pause":
			_finish_v3_intro()
		elif action == "interact":
			_advance_v3_intro()
		return
	if hud.is_mailbox_open and action == "interact":
		_on_mailbox_claim()
		return
	if hud.is_reading_open:
		if action == "pause" or action == "interact":
			hud.close_reading()
		return
	if hud.is_radio_open:
		if action == "pause" or action == "interact":
			hud.close_radio()
		return
	if computer_ui != null and computer_ui.is_open:
		if action == "pause":
			computer_ui.close()
		return
	if hud.is_phone_open:
		if action == "pause" or action == "open_phone":
			hud.close_phone()
		elif action == "interact":
			if _phone_incoming:
				_phone_answer_call()
			elif _phone_call_active:
				_phone_advance_call()
		return
	if hud.is_delivery_summary_open:
		if action == "pause" or action == "interact":
			hud.close_delivery_summary()
		return
	if hud.is_visitor_open:
		if action == "pause" or action == "interact":
			hud.close_visitor()
		return
	if hud.is_help_open:
		if action == "pause":
			hud.close_help()
		return
	if app_phase == "onboarding" or app_phase == "site_aerial":
		return
	if app_phase == "cabin_edit":
		if action == "rotate_left":
			_rotate_cabin_edit(15.0)
		elif action == "rotate_right":
			_rotate_cabin_edit(-15.0)
		elif action == "pause":
			_cancel_cabin_edit()
		return
	if app_phase == "site_walking":
		if action == "pause" or action == "open_wish":
			_enter_site_aerial()
		elif action == "interact":
			if _walk_candidate_valid:
				_confirm_camp_site(_walk_candidate_pos)
			else:
				hud.show_toast("换块平地按 [%s] 扎营，避开水边和拾荒点" % Keybindings.label("interact"))
		return
	if hud.is_story_complete_open:
		return
	if action == "pause":
		_handle_pause_action()
		return
	if action == "open_backpack":
		if not hud.is_wish_open and not hud.is_mailbox_open:
			_toggle_backpack_from_input()
		return
	if action == "open_wish":
		_toggle_wish_from_input()
		return
	if action == "open_phone":
		_toggle_phone()
		return
	if hud.is_wish_open or hud.is_backpack_open or hud.is_mailbox_open or not player.is_pointer_locked:
		return
	if photo_mode:
		if action == "interact" and not placement.is_active:
			_capture_photo()
		return
	if player.is_resting:
		if action == "interact":
			player.exit_rest(true)
		return
	if placement.is_active:
		if action == "rotate_left":
			placement.rotate_left()
		elif action == "rotate_right":
			placement.rotate_right()
		elif action == "interact":
			placement.confirm()
		return
	if action == "interact":
		_handle_interact()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_handle_joypad_pressed(event as InputEventJoypadButton)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if hud.is_capturing_key():
			return

		# F2: toggle Always-on-Top (great for keeping the cozy cabin in a corner while working)
		if key.keycode == KEY_F2:
			get_viewport().set_input_as_handled()
			var win := get_window()
			win.always_on_top = not win.always_on_top
			hud.show_toast("已开启窗口置顶（Always on Top）" if win.always_on_top else "已取消窗口置顶")
			return

		# Shift + Backspace: reset save (blocked in isolated showcase mode)
		if key.shift_pressed and key.keycode == KEY_BACKSPACE:
			get_viewport().set_input_as_handled()
			if not showcase_mode:
				_reset_save()
			return

		# Showcase mode: isolate inputs to safe viewing/strolling/atmosphere controls only
		if showcase_mode:
			if key.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				if photo_mode:
					_set_photo_mode(false)
				elif player.is_resting:
					player.exit_rest(true)
				elif player.is_pointer_locked:
					player.set_pointer_locked(false)
					player.movement_enabled = false
					hud.set_start_overlay_visible(true)
				else:
					hud.set_start_overlay_visible(false)
					player.movement_enabled = true
					player.set_pointer_locked(true)
				return
			if not player.is_pointer_locked and not player.is_resting:
				return
			if _is_action_key(key, "interact"):
				get_viewport().set_input_as_handled()
				if player.is_resting:
					player.exit_rest(true)
				else:
					_handle_interact()
				return
			if _is_action_key(key, "toggle_time"):
				get_viewport().set_input_as_handled()
				# Cycle Day -> Dusk -> Night cleanly in showcase mode
				var cur_t := time_weather.time_of_day
				if cur_t < 0.65:
					time_weather.time_of_day = 0.77
					hud.show_toast("黄昏暮色")
				elif cur_t < 0.85:
					time_weather.time_of_day = 0.94
					hud.show_toast("静谧夜晚")
				else:
					time_weather.time_of_day = 0.44
					hud.show_toast("晴朗白天")
				return
			if _is_action_key(key, "cycle_weather"):
				get_viewport().set_input_as_handled()
				var next_w := time_weather.cycle_weather()
				hud.highlight_weather(next_w)
				_show_weather_switched_toast(next_w)
				return
			if _is_action_key(key, "photo_mode"):
				get_viewport().set_input_as_handled()
				_set_photo_mode(not photo_mode)
				return
			# Block all main-game build/tool/inventory/relocate shortcuts while in showcase
			if key.keycode in [KEY_TAB, KEY_B, KEY_M, KEY_H, KEY_F, KEY_X, KEY_C, KEY_G, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]:
				get_viewport().set_input_as_handled()
				return

		if _v3_intro_active:
			if key.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_finish_v3_intro()
			elif key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] or _is_action_key(key, "interact"):
				get_viewport().set_input_as_handled()
				_advance_v3_intro()
			return
		if hud.is_mailbox_open and (_is_action_key(key, "interact") or key.keycode in [KEY_ENTER, KEY_KP_ENTER]):
			get_viewport().set_input_as_handled()
			_on_mailbox_claim()
			return
		if hud.is_reading_open:
			if key.keycode == KEY_ESCAPE or _is_action_key(key, "interact") or key.keycode == KEY_SPACE or key.keycode == KEY_ENTER:
				get_viewport().set_input_as_handled()
				hud.close_reading()
			return
		if hud.is_radio_open:
			if key.keycode == KEY_ESCAPE or _is_action_key(key, "interact"):
				get_viewport().set_input_as_handled()
				hud.close_radio()
			return
		if hud.is_phone_open:
			if key.keycode == KEY_ESCAPE or _is_action_key(key, "open_phone"):
				get_viewport().set_input_as_handled()
				hud.close_phone()
			return
		if computer_ui != null and computer_ui.is_open:
			if key.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				computer_ui.close()
			return
		if hud.is_delivery_summary_open:
			if key.keycode == KEY_ESCAPE or _is_action_key(key, "interact"):
				get_viewport().set_input_as_handled()
				hud.close_delivery_summary()
			return
		if hud.is_visitor_open:
			if key.keycode == KEY_ESCAPE or _is_action_key(key, "interact"):
				get_viewport().set_input_as_handled()
				hud.close_visitor()
			return

		# F1: field manual. The old always-on control block is gone; the full
		# key sheet and gathering guide now appear only when requested.
		if key.keycode == KEY_F1:
			get_viewport().set_input_as_handled()
			if app_phase == "playing" and not photo_mode:
				if hud.is_help_open:
					hud.close_help()
				elif not hud.is_wish_open and not hud.is_backpack_open and not hud.is_mailbox_open and not hud.is_story_complete_open and not hud.is_onboarding_open:
					if player.is_resting:
						player.exit_rest(true)
					if placement.is_active:
						placement.cancel(true)
					hud.set_start_overlay_visible(false)
					hud.open_help()
					player.movement_enabled = false
					player.set_pointer_locked(false)
			return
		if key.keycode == KEY_F3:
			get_viewport().set_input_as_handled()
			if app_phase == "playing" and not photo_mode and player.is_pointer_locked and not hud.is_wish_open and not hud.is_backpack_open and not hud.is_mailbox_open and not hud.is_help_open and not hud.is_reading_open and not hud.is_radio_open and not hud.is_visitor_open and not hud.is_story_complete_open:
				hud.toggle_first_day_guide()
			return
		if hud.is_help_open:
			if key.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				hud.close_help()
			return

		# Ignore gameplay keys during onboarding or aerial site select
		if app_phase == "onboarding" or app_phase == "site_aerial":
			return

		# House move & rotate editor keys
		if app_phase == "cabin_edit":
			if _is_action_key(key, "rotate_left"):
				_rotate_cabin_edit(15.0)
				get_viewport().set_input_as_handled()
			elif _is_action_key(key, "rotate_right"):
				_rotate_cabin_edit(-15.0)
				get_viewport().set_input_as_handled()
			elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
				_confirm_cabin_edit()
				get_viewport().set_input_as_handled()
			elif key.keycode == KEY_ESCAPE:
				_cancel_cabin_edit()
				get_viewport().set_input_as_handled()
			return

		# Walking site-selection mode keys
		if app_phase == "site_walking":
			if _is_action_key(key, "open_wish") or key.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_enter_site_aerial()
				return
			if _is_action_key(key, "interact"):
				get_viewport().set_input_as_handled()
				if _walk_candidate_valid:
					_confirm_camp_site(_walk_candidate_pos)
				else:
					hud.show_toast("换块平地按 [%s] 扎营，避开水边和拾荒点" % Keybindings.label("interact"))
				return
			return

		# Tab / B: toggle Wish or Backpack modal
		if hud.is_story_complete_open:
			return
		if (_is_action_key(key, "open_backpack") or (Keybindings.get_key("open_backpack") == KEY_B and key.keycode == KEY_I)) and not hud.is_wish_open and not hud.is_mailbox_open:
			get_viewport().set_input_as_handled()
			_toggle_backpack_from_input()
			return
		if _is_action_key(key, "open_wish"):
			get_viewport().set_input_as_handled()
			_toggle_wish_from_input()
			return
		if _phone_incoming and not hud.is_any_modal_open() and not photo_mode and player.is_pointer_locked and (computer_ui == null or not computer_ui.is_open):
			if key.keycode == KEY_Y:
				get_viewport().set_input_as_handled()
				_phone_answer_call()
				return
			if key.keycode == KEY_H:
				get_viewport().set_input_as_handled()
				_phone_decline_call()
				return
		if _phone_call_active and not hud.is_any_modal_open() and not photo_mode and player.is_pointer_locked and (computer_ui == null or not computer_ui.is_open):
			if key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				get_viewport().set_input_as_handled()
				_phone_advance_call()
				return
			if key.keycode == KEY_H:
				get_viewport().set_input_as_handled()
				_phone_decline_call()
				return
		if _is_action_key(key, "open_phone"):
			get_viewport().set_input_as_handled()
			_toggle_phone()
			return

		# Escape: exit photo mode, close wish, cancel placement/fishing, or toggle pause overlay
		if key.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_handle_pause_action()
			return

		if hud.is_wish_open or hud.is_backpack_open or hud.is_mailbox_open or hud.is_reading_open or hud.is_radio_open or hud.is_visitor_open or not player.is_pointer_locked:
			return

		# 1-4: switch tools (re-pressing current tool sheaths to empty hand); 5 / 0: empty hand
		if game_mode == "story" and not photo_mode and not placement.is_active:
			if key.keycode == KEY_1 and not v3_lifestyle:
				_on_select_tool("none" if equipped_tool == "axe" else "axe")
				return
			if key.keycode == KEY_2 and not v3_lifestyle:
				_on_select_tool("none" if equipped_tool == "pickaxe" else "pickaxe")
				return
			if key.keycode == KEY_3 and not v3_lifestyle:
				_on_select_tool("none" if equipped_tool == "crowbar" else "crowbar")
				return
			if key.keycode == KEY_4:
				_on_select_tool("none" if equipped_tool == "flashlight" else "flashlight")
				return
			if key.keycode == KEY_5 or key.keycode == KEY_0:
				_on_select_tool("none")
				return
			if _is_action_key(key, "toggle_hammer"):
				_on_select_tool("none" if equipped_tool == "hammer" else "hammer")
				return
			if _is_action_key(key, "toggle_roller"):
				_on_select_tool("none" if equipped_tool == "roller" else "roller")
				return
			if _is_action_key(key, "toggle_mop"):
				_on_select_tool("none" if equipped_tool == "mop" else "mop")
				return

		# P: toggle clean Photo Mode
		if _is_action_key(key, "photo_mode"):
			get_viewport().set_input_as_handled()
			if not placement.is_active:
				_set_photo_mode(not photo_mode)
			return

		# Photo mode shutter (Space or F12)
		if photo_mode:
			if key.keycode == KEY_SPACE or key.keycode == KEY_F12:
				get_viewport().set_input_as_handled()
				_capture_photo()
				return
			if not _is_action_key(key, "toggle_time") and not _is_action_key(key, "cycle_weather"):
				return

		# Resting mode: Space or interact stands up gracefully
		if player.is_resting:
			if _is_action_key(key, "interact") or key.keycode == KEY_SPACE:
				player.exit_rest(true)
				return
			# Allow T/R while resting to enjoy changing time & weather from your chair!
			if not _is_action_key(key, "toggle_time") and not _is_action_key(key, "cycle_weather"):
				return

		if equipped_tool == "roller" and _is_action_key(key, "recolor"):
			var roller_paint = commission.shed_paint if _at_shed() else paint
			var palette: Array = roller_paint.COLORS.keys()
			roller_paint.shade = palette[(palette.find(roller_paint.shade) + 1) % palette.size()]
			player.set_roller_color(roller_paint.COLORS[roller_paint.shade][1])
			audio.play_switch_click(true)
			hud.show_toast("滚筒颜色：" + str(roller_paint.COLORS[roller_paint.shade][0]))
			return

		# Placement mode keys
		if placement.is_active:
			if _is_action_key(key, "rotate_left"):
				if key.shift_pressed:
					placement.rotate_fine_left()
				else:
					placement.rotate_left()
				audio.play_switch_click(true)
			elif _is_action_key(key, "rotate_right"):
				if key.shift_pressed:
					placement.rotate_fine_right()
				else:
					placement.rotate_right()
				audio.play_switch_click(true)
			elif _is_action_key(key, "recolor"):
				var dye_id := placement.cycle_dye()
				audio.play_switch_click(true)
				hud.set_placement_mode(true, str(_pending_placement_bp.get("name", "家具")), CraftCatalog.get_dye_name(dye_id))
			return

		# Z / Ctrl+Z: undo last furniture placement / relocate / dismantle
		if key.keycode == KEY_Z and not showcase_mode and not _hands_busy():
			get_viewport().set_input_as_handled()
			undo_last_placement()
			return

		# T: toggle day/night
		if _is_action_key(key, "toggle_time"):
			_toggle_manual_time()
			return

		# R: cycle weather (clear -> rain -> snow -> mist)
		if _is_action_key(key, "cycle_weather"):
			var next_w := time_weather.cycle_weather()
			hud.highlight_weather(next_w)
			_persist_state()
			_show_weather_switched_toast(next_w)
			return

		# M: cycle biome pack live (B is now Backpack!)
		if _is_action_key(key, "cycle_biome"):
			if _hands_busy():
				return
			var idx := BiomeConfig.BIOME_ORDER.find(current_biome_id)
			var next_id := BiomeConfig.BIOME_ORDER[(idx + 1) % BiomeConfig.BIOME_ORDER.size()]
			_apply_biome(next_id, true)
			if not cabin.is_inside(player.global_position):
				var spawn_y := Cabin.FLOOR_Y + 0.05 if cabin.stage >= 0 else 0.12
				player.reset_pose(cabin.global_position + Vector3(0.0, spawn_y, 0.35), player.rotation.y)
			hud.show_toast("已切换地形：%s（%s）" % [current_biome["name"], BiomeConfig.get_weather_label(time_weather.weather)])
			return

		# H: enter live house move & rotate editor
		if _is_action_key(key, "cabin_edit"):
			get_viewport().set_input_as_handled()
			_enter_cabin_edit()
			return

		# E: interact
		if _is_action_key(key, "interact"):
			_handle_interact()
			return

		# F: pick up & relocate aimed placed furniture
		if _is_action_key(key, "relocate"):
			_handle_relocate_furniture()
			return

		# X: dismantle aimed placed furniture & refund 100% materials
		if _is_action_key(key, "dismantle"):
			_handle_dismantle_furniture()
			return

		# C: cycle the dye of the aimed placed furniture
		if _is_action_key(key, "recolor"):
			_handle_recolor_furniture()
			return

		# G: stoke a nearby campfire or aimed fireplace with one driftwood
		if _is_action_key(key, "stoke"):
			_handle_stoke_interact()
			return

	if event is InputEventMouseButton and not event.pressed:
		var rel := event as InputEventMouseButton
		if rel.button_index == MOUSE_BUTTON_LEFT:
			_scrub_button_down = false
			_hammer_button_down = false
		return

	if app_phase == "cabin_edit":
		if event is InputEventMouseButton:
			var emb := event as InputEventMouseButton
			if emb.button_index == MOUSE_BUTTON_LEFT:
				_edit_dragging = emb.pressed
				if emb.pressed:
					_drag_cabin_to_screen_pos(emb.position)
			elif emb.button_index == MOUSE_BUTTON_RIGHT and emb.pressed:
				_cancel_cabin_edit()
			return
		if event is InputEventMouseMotion and _edit_dragging:
			var emm := event as InputEventMouseMotion
			_drag_cabin_to_screen_pos(emm.position)
			return
		if event is InputEventScreenTouch:
			var ste := event as InputEventScreenTouch
			_edit_dragging = ste.pressed
			if ste.pressed:
				_drag_cabin_to_screen_pos(ste.position)
			return
		if event is InputEventScreenDrag and _edit_dragging:
			var sde := event as InputEventScreenDrag
			_drag_cabin_to_screen_pos(sde.position)
			return
		return

	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if _v3_intro_active and mb.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			_advance_v3_intro()
			return
		if not player.is_pointer_locked or hud.is_wish_open or hud.is_backpack_open or hud.is_mailbox_open or hud.is_story_complete_open:
			return
		if placement.is_active:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				placement.confirm()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				placement.cancel(true)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				if mb.shift_pressed:
					placement.rotate_fine_left()
				else:
					placement.rotate_left()
				audio.play_switch_click(true)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if mb.shift_pressed:
					placement.rotate_fine_right()
				else:
					placement.rotate_right()
				audio.play_switch_click(true)
			return
		if game_mode == "story" and not photo_mode and not player.is_resting:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_cycle_tool(-1)
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_cycle_tool(1)
				return
			if mb.button_index == MOUSE_BUTTON_LEFT:
				var active_props := _active_props()
				if active_props != null and active_props.is_carrying():
					active_props.throw_carried(player.velocity)
					audio.play_prop_throw()
					return
				if equipped_tool == "hammer":
					_hammer_button_down = true
					_hammer_buffer = 0.14
					_strike_repair()
					return
				if equipped_tool in ["mop", "roller"]:
					_scrub_button_down = true
					return
				_handle_primary_click()
				return
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				var right_props := _active_props()
				if right_props != null and right_props.is_carrying():
					right_props.drop_carried()
					audio.play_prop_drop()
					return


func _get_current_interact_target() -> Dictionary:
	if app_phase == "playing" and not photo_mode and not placement.is_active and not props_carry.is_carrying() and not (commission.shed_props != null and commission.shed_props.is_carrying()) and not fishing.is_fishing:
		var hint := commission.prompt()
		if not hint.is_empty():
			return {"kind": commission.prompt_kind(), "hint": hint}
	if fishing and fishing.is_fishing:
		return {"kind": "fishing_active"}

	if app_phase == "playing" and not photo_mode and _at_shed() and not commission.shed_props.is_carrying() and not props_carry.is_carrying():
		var shed_idx: int = commission.shed_props.find_aimed_trash(player.camera.global_position, -player.camera.global_basis.z)
		if shed_idx >= 0:
			return {"kind": "trash_prop_shed", "index": shed_idx}
	if app_phase == "playing" and commission.shed_props != null and commission.shed_props.is_carrying():
		return {"kind": "trash_carrying_shed"}
	if app_phase == "playing" and not photo_mode and props_carry and props_carry.visible and not props_carry.is_carrying():
		var cam_forward_early := -player.camera.global_basis.z
		var trash_idx: int = props_carry.find_aimed_trash(player.camera.global_position, cam_forward_early)
		if trash_idx >= 0:
			return {"kind": "trash_prop", "index": trash_idx}
	if app_phase == "playing" and props_carry and props_carry.is_carrying():
		return {"kind": "trash_carrying"}

	if app_phase == "playing" and not photo_mode and not placement.is_active and _renovation_available() and cabin.is_inside(player.global_position) and condition.aimed(player.camera):
		return {"kind": "breaker"}

	if app_phase == "playing" and not photo_mode and not placement.is_active and night_director != null and night_director.is_radio_static_active() and cabin.visible and cabin.is_inside(player.global_position):
		if night_director.is_aiming_cabin_radio(player.camera.global_position, -player.camera.global_basis.z, player.global_position):
			return {"kind": "night_radio_static"}

	# An explicit aim at usable furniture takes precedence over proximity triggers.
	var aimed_id := placement.get_aimed_placed_item_id()
	var aimed_item: Dictionary = _find_placed_item(aimed_id) if not aimed_id.is_empty() else {}
	if not aimed_item.is_empty() and not _get_furniture_action_kind(aimed_item).is_empty():
		return {"kind": "furniture", "item": aimed_item}

	var p := player.global_position
	var cam_forward := -player.camera.global_basis.z
	var in_penthouse := cabin.visible and cabin.is_in_penthouse(p)
	if in_penthouse:
		var elev_pos := cabin.get_penthouse_elevator_world_pos()
		if p.distance_to(elev_pos) < 2.65:
			return {"kind": "penthouse_elevator"}

	if cabin.visible and cabin.is_inside(p) and cabin.is_computer_available() and not placement.is_active and not (computer_ui != null and computer_ui.is_open):
		var comp_pos := cabin.get_computer_world_pos()
		if p.distance_to(comp_pos) < 2.6 and cam_forward.dot(player.camera.global_position.direction_to(comp_pos)) > 0.65:
			return {"kind": "home_computer"}

	if cabin.visible and cabin.stage >= 0 and not in_penthouse:
		var door_pos := cabin.get_door_world_pos()
		if p.distance_to(door_pos) < 2.45:
			# Both prompts overlap inside the cabin. Respect an explicit look at the bench.
			var bench := cabin.get_workbench_world_pos_for(p)
			if p.distance_to(bench) < 2.55 and cam_forward.dot(player.camera.global_position.direction_to(bench)) > 0.85:
				return {"kind": "workbench"}
			return {"kind": "door"}

	if cabin.visible:
		var bench_pos := cabin.get_workbench_world_pos_for(p)
		if p.distance_to(bench_pos) < 2.55:
			return {"kind": "workbench"}

	if not in_penthouse:
		if visitor_system:
			if visitor_system.is_traveler_near(p):
				return {"kind": "traveler"}
			var cat_find := visitor_system.get_interactable_hidden_find(p)
			if not cat_find.is_empty():
				return {"kind": "cat_hidden_find", "find": cat_find}
			if visitor_system.is_cat_near(p):
				return {"kind": "stray_cat"}
		if story_relics and story_relics.visible:
			var relic_entry := story_relics.get_nearest_interactable(p)
			if not relic_entry.is_empty():
				return {"kind": str(relic_entry.get("kind", "story_note")), "entry": relic_entry}

	if cabin.visible and cabin.stage >= 0 and not in_penthouse:
		var chime_pos := cabin.get_wind_chime_world_pos()
		var chime_dist := Vector2(p.x - chime_pos.x, p.z - chime_pos.z).length()
		if chime_dist < 1.85 and not cabin.is_inside(p):
			return {"kind": "wind_chime"}

		var seat_pos := cabin.get_campfire_seat_world_pos()
		var seat_dist := Vector2(p.x - seat_pos.x, p.z - seat_pos.z).length()
		if seat_dist < 1.55:
			return {"kind": "campfire_seat"}

		var fire_pos := cabin.get_campfire_world_pos()
		var fire_dist := Vector2(p.x - fire_pos.x, p.z - fire_pos.z).length()
		if fire_dist < 2.25:
			return {"kind": "campfire"}

	if mailbox and mailbox.visible and mailbox.is_player_near(p) and not in_penthouse:
		return {"kind": "mailbox"}

	if scavenge and scavenge.visible and scavenge.wildflowers and scavenge.wildflowers.is_visible_in_tree() and p.distance_to(scavenge.wildflowers.global_position) < 2.15:
		return {"kind": "wildflower"}

	if scavenge and scavenge.visible:
		var node := scavenge.get_nearest_interactable(p, cam_forward)
		if not node.is_empty():
			return {"kind": "scavenge", "node": node}

	if festival and current_festival_id != "none":
		var gift := festival.get_nearest_gift(p)
		if not gift.is_empty():
			return {"kind": "santa_gift", "gift": gift}
		if festival.is_snowman_available(cabin.visible, cabin.stage):
			var sm_pos := festival.get_snowman_world_pos()
			if Vector2(p.x - sm_pos.x, p.z - sm_pos.z).length() < 1.95:
				return {"kind": "snowman"}

	if not aimed_item.is_empty():
		return {"kind": "furniture", "item": aimed_item}

	if not cabin.is_inside(p) and not v3_lifestyle:
		var wild := terrain.get_nearest_harvestable_resource(p, cam_forward)
		if not wild.is_empty():
			return {"kind": "wild_harvest", "entry": wild}

	if fishing and not cabin.is_inside(p) and not commission.on_pier(p.x, p.z):
		var cast_pos := fishing.find_cast_target(p, cam_forward, terrain)
		if cast_pos != Vector3.INF:
			return {"kind": "fishing_spot", "waterPos": cast_pos}

	return {}


func _furniture_prompt(action: String, can_recolor := true, can_stoke := false) -> void:
	var text := action
	if can_stoke:
		text += "    [%s] 添柴" % Keybindings.label("stoke")
	text += "    [%s] 移动    [%s] 拆解" % [Keybindings.label("relocate"), Keybindings.label("dismantle")]
	if can_recolor:
		text += "    [%s] 换色" % Keybindings.label("recolor")
	hud.set_prompt(Keybindings.label("interact"), text)


func _update_interaction_prompt() -> void:
	if showcase_mode and lakeside_showcase != null:
		hud.set_clean_meter("", 0.0)
		if player.is_resting:
			hud.set_prompt("WASD 或 E", "起身继续漫步")
			return
		var sc_hit := lakeside_showcase.get_interaction_prompt(player.global_position, -player.camera.global_basis.z)
		if not sc_hit.is_empty():
			hud.set_prompt(Keybindings.label("interact"), str(sc_hit["prompt"]).trim_prefix("[E] "))
		else:
			hud.set_prompt("", "")
		return
	if commission.shed_props != null and commission.shed_props.is_carrying():
		hud.set_prompt("左键", "扔进棚屋入口右边的筐    [右键] 放下")
		hud.set_clean_meter("手中拿着棚屋垃圾", 1.0)
		return
	if props_carry and props_carry.is_carrying():
		hud.set_prompt("左键", "扔出    [右键] 放下" if _at_shed() else "扔进门外左边的筐    [右键] 放下")
		hud.set_clean_meter("手中拿着垃圾", 1.0)
		return
	var target := _get_current_interact_target()
	if target.get("kind") in ["commission", "commission_supply", "commission_deliver"]:
		hud.set_clean_meter("", 0.0)
		hud.set_prompt(Keybindings.label("interact"), target.hint)
		return
	if target.get("kind") == "breaker":
		hud.set_clean_meter("", 0.0)
		hud.set_prompt(Keybindings.label("interact"), condition.hint())
		return
	if target.get("kind") == "night_radio_static":
		hud.set_clean_meter("", 0.0)
		hud.set_prompt(Keybindings.label("interact"), "关掉收音机")
		return
	if target.get("kind", "") in ["", "door", "workbench"] and equipped_tool not in ["hammer", "roller", "mop"] and _renovation_available() and cabin.is_inside(player.global_position):
		var fault := repairs.aimed(player.camera.global_position, -player.camera.global_basis.z)
		if not fault.is_empty() and fault.step < fault.fixed.size():
			hud.set_prompt(Keybindings.label("toggle_hammer"), "用修补锤：" + str(fault.label))
			hud.set_clean_meter("", 0.0)
			return
	if target.get("kind", "") in ["", "door", "workbench"] and equipped_tool not in ["hammer", "roller", "mop"] and _at_shed():
		var shed_fault := commission.shed_repairs.aimed(player.camera.global_position, -player.camera.global_basis.z)
		if not shed_fault.is_empty() and shed_fault.step < shed_fault.fixed.size():
			hud.set_prompt(Keybindings.label("toggle_hammer"), "用修补锤：" + str(shed_fault.label))
			hud.set_clean_meter("", 0.0)
			return
	if target.get("kind") == "trash_prop":
		hud.set_prompt(Keybindings.label("interact"), "拿起垃圾，扔进门外左边的筐")
		hud.set_clean_meter("", 0.0)
		return
	if target.get("kind") == "trash_prop_shed":
		hud.set_prompt(Keybindings.label("interact"), "拿起垃圾，扔进棚屋入口右侧的筐")
		hud.set_clean_meter("", 0.0)
		return
	if _renovation_hint():
		return
	var mop_target := _mop_aim_hint()
	if not mop_target.is_empty() and (bool(mop_target.get("priority", false)) or target.is_empty()):
		hud.set_prompt("左键按住" if equipped_tool == "mop" else Keybindings.label("toggle_mop"), str(mop_target["text"]))
		hud.set_clean_meter(str(mop_target["meter"]), float(mop_target["value"]), Color(0.56, 0.88, 0.94, 0.96))
		return
	hud.set_clean_meter("", 0.0)
	if target.is_empty():
		hud.set_prompt("")
		return

	match target["kind"]:
		"fishing_active":
			if fishing.is_biting:
				hud.set_prompt(Keybindings.label("interact"), "提竿")
			else:
				hud.set_prompt(Keybindings.label("interact"), "收竿    [Esc] 取消钓鱼")
		"fishing_spot":
			if CozyJournal.is_rainy_weather(time_weather.weather):
				hud.set_prompt(Keybindings.label("interact"), "抛竿（雨天有稀有鱼）")
			elif time_weather.weather == "mist":
				hud.set_prompt(Keybindings.label("interact"), "抛竿钓鱼")
			else:
				hud.set_prompt(Keybindings.label("interact"), "抛竿钓鱼")
		"penthouse_elevator":
			hud.set_prompt(Keybindings.label("interact"), "乘电梯下楼")
		"door":
			if cabin.is_penthouse_style():
				hud.set_prompt(Keybindings.label("interact"), "乘电梯去 68 层")
			elif cabin.door_bolted:
				hud.set_prompt(Keybindings.label("interact"), "抽开门闩")
			elif cabin.door_open:
				hud.set_prompt(Keybindings.label("interact"), "关上木门")
			elif _door_just_unbolted and cabin.is_inside(player.global_position):
				hud.set_prompt(Keybindings.label("interact"), "推开木门")
			elif cabin.is_inside(player.global_position) and day_cycle.is_dark():
				hud.set_prompt(Keybindings.label("interact"), "拉上门闩（入夜挡风）")
			else:
				hud.set_prompt(Keybindings.label("interact"), "打开木门")
		"home_computer":
			hud.set_prompt(Keybindings.label("interact"), "坐到电脑前")
		"workbench":
			if v3_lifestyle and not bool(night_flags.get("house_file_read", false)):
				hud.set_prompt(Keybindings.label("interact"), "查看购房文件")
			elif not flower_wish.is_empty():
				hud.set_prompt(Keybindings.label("interact"), _flower_hint())
			elif _starter_active and tutorial_active and not tutorial_done:
				hud.set_prompt(Keybindings.label("interact"), "打开图鉴，选一件家具")
			elif not active_house_style_wish.is_empty() and JourneyProfile.HOUSE_STYLE_DEFS.has(active_house_style_wish):
				var sdef: Dictionary = JourneyProfile.HOUSE_STYLE_DEFS[active_house_style_wish]
				var s_reqs: Array = sdef.get("requirements", [])
				var s_name := str(sdef.get("name", "小屋"))
				hud.set_prompt(Keybindings.label("interact"), "建造%s" % s_name if _has_requirements(s_reqs) else "建%s还缺材料" % s_name)
			elif not active_wish.is_empty() and not str(active_wish.get("festival", "")).is_empty():
				var freq: Array = active_wish.get("quest", {}).get("requirements", [])
				var fbp_name := str(active_wish.get("name", "节日装饰"))
				hud.set_prompt(Keybindings.label("interact"), "制作%s" % fbp_name if _has_requirements(freq) else "还缺制作%s的材料" % fbp_name)
			elif game_mode == "story" and cabin.stage == 0:
				hud.set_prompt(Keybindings.label("interact"), "建造外墙与斜坡屋顶" if _has_requirements(MAIN_QUEST_1_REQS) else "工作台（需 4 浮木建造外墙）")
			elif game_mode == "story" and cabin.stage == 1:
				hud.set_prompt(Keybindings.label("interact"), "安装落地窗" if _has_requirements(MAIN_QUEST_2_REQS) else "工作台（需 2 旧玻璃 + 2 浮木）")
			elif not active_expansion_id.is_empty() and Cabin.EXPANSION_DEFS.has(active_expansion_id):
				var exp_def: Dictionary = Cabin.EXPANSION_DEFS[active_expansion_id]
				var exp_reqs: Array = exp_def.get("requirements", [])
				var exp_name := str(exp_def.get("name", "外观套件"))
				hud.set_prompt(Keybindings.label("interact"), "建造%s" % exp_name if _has_requirements(exp_reqs) else "建%s还缺材料" % exp_name)
			elif not active_wish.is_empty():
				var reqs: Array = active_wish.get("quest", {}).get("requirements", [])
				var bp_name := str(active_wish.get("name", "家具"))
				hud.set_prompt(Keybindings.label("interact"), "制作%s" % bp_name if _has_requirements(reqs) else "还缺制作%s的材料" % bp_name)
			elif game_mode == "free_build":
				hud.set_prompt("Tab", "打开装修图鉴")
			else:
				hud.set_prompt("Tab", "查看任务和家具")
		"wind_chime":
			hud.set_prompt(Keybindings.label("interact"), "拨动风铃")
		"campfire_seat":
			hud.set_prompt(Keybindings.label("interact"), "坐下烤火")
		"campfire":
			if cabin.campfire_lit:
				hud.set_prompt(Keybindings.label("interact"), "熄灭院前篝火    [G] 添柴（浮木）")
			else:
				hud.set_prompt(Keybindings.label("interact"), "点燃院前篝火")
		"furniture":
			var f_item: Dictionary = target["item"]
			var f_name := str(f_item.get("blueprint", {}).get("name", "家具"))
			var action_kind := _get_furniture_action_kind(f_item)
			match action_kind:
				"flower":
					_furniture_prompt("读野花手记", false)
				"rest":
					if _is_sleepable_rest(f_item):
						_furniture_prompt("睡到天亮")
					else:
						_furniture_prompt("躺下" if _get_furniture_rest_pose(f_name) == "lie" else "坐下")
				"radio":
					if night_director != null and night_director.is_radio_static_active() and _placed_item_inside_cabin(f_item):
						hud.set_prompt(Keybindings.label("interact"), "关掉收音机")
					else:
						_furniture_prompt("换台" if not radio_channel_id.is_empty() else "打开收音机")
				"vinyl":
					_furniture_prompt("暂停音乐" if audio.is_vinyl_playing else "播放音乐")
				"guitar":
					_furniture_prompt("弹吉他")
				"bathtub":
					_furniture_prompt("泡澡")
				"grow":
					var g_stage := int(f_item.get("growthStage", 0))
					_furniture_prompt("摘花并补种" if g_stage >= 3 else "浇水  %d/3" % (g_stage + 1))
				"brew":
					_furniture_prompt("生火")
				"xmas_tree":
					_furniture_prompt("关掉彩灯" if bool(f_item.get("isLit", true)) else "点亮圣诞树")
				"xmas_stocking":
					_furniture_prompt("取出礼物" if festival and festival.stocking_gift_ready else "塞入许愿纸条")
				"xmas_musicbox":
					_furniture_prompt("拧紧发条")
				"xmas_feast":
					_furniture_prompt("尝尝姜饼和热红酒")
				"shield":
					var closed := bool(f_item.get("shieldClosed", false))
					if CraftCatalog.catalog_id(f_item.get("blueprint", {})) == "cat_linen_curtains":
						_furniture_prompt("拉开窗帘" if closed else "拉上窗帘")
					else:
						_furniture_prompt("收起遮挡" if closed else "挡住视线")
				"light":
					_furniture_prompt("关灯" if bool(f_item.get("isLit", true)) else "开灯")
				"fireplace":
					var lit := bool(f_item.get("isLit", true))
					_furniture_prompt("熄火" if lit else "生火", true, lit)
				_:
					hud.set_prompt(Keybindings.label("relocate"), "移动%s    [%s] 拆解退料" % [f_name, Keybindings.label("dismantle")])
		"santa_gift":
			hud.set_prompt(Keybindings.label("interact"), "拆开圣诞礼物")
		"snowman":
			hud.set_prompt(Keybindings.label("interact"), "拍掉雪人帽子上的雪")
		"mailbox":
			var mstatus := mailbox.get_order_status(journal_stats)
			if mstatus.get("letter", false):
				hud.set_prompt(Keybindings.label("interact"), "读阿远的信，领取压花画图纸")
				return
			var mready := bool(mstatus.get("ready", false))
			var mail_prompt := "打开信箱领取回礼" if mready else "查看旅人的委托"
			if not _morning_clue_text().is_empty():
				mail_prompt = "查看新纸条" if mready else "重读昨夜的纸条"
			hud.set_prompt(Keybindings.label("interact"), mail_prompt)
		"story_note":
			var note_entry: Dictionary = target["entry"]
			var note_def := StoryRelics.get_note_def(str(note_entry.get("biomeId", current_biome_id)))
			hud.set_prompt(Keybindings.label("interact"), "阅读手写便签%s" % str(note_def.get("title", "旧便签")))
		"story_cassette":
			var cass_entry: Dictionary = target["entry"]
			var cass_def := StoryRelics.get_cassette_def(str(cass_entry.get("biomeId", current_biome_id)))
			hud.set_prompt(Keybindings.label("interact"), "拾取磁带，解锁%s" % str(cass_def.get("title", "旧磁带频道")))
		"traveler":
			hud.set_prompt(Keybindings.label("interact"), "和阿远换图纸")
		"cat_hidden_find":
			var find_entry: Dictionary = target["find"]
			hud.set_prompt(Keybindings.label("interact"), str(find_entry.get("prompt", "顺着橘子的视线翻看角落")))
		"stray_cat":
			if visitor_system and visitor_system.is_cat_adopted():
				hud.set_prompt(Keybindings.label("interact"), "轻抚流浪橘猫「橘子」")
			else:
				hud.set_prompt(Keybindings.label("interact"), "喂它小鱼干，带它回家")
		"wild_harvest":
			var entry: Dictionary = target["entry"]
			var req_t := str(entry.get("required_tool", "axe"))
			var tdef := BackpackData.get_tool_def(req_t)
			var wverb := "砍伐" if req_t == "axe" else "开采"
			if game_mode == "story" and equipped_tool != req_t:
				hud.set_prompt(str(int(tdef["slot"])), "换%s，%s%s" % [str(tdef["name"]), wverb, str(entry["name"])])
			else:
				hud.set_prompt("左键或 E", "用%s%s %s（耐久 %d/%d）" % [str(tdef["name"]), wverb, str(entry["name"]), int(entry["hp"]), int(entry["max_hp"])])
		"wildflower":
			hud.set_prompt(Keybindings.label("interact"), "摘一枝野花插瓶")
		"scavenge":
			var node: Dictionary = target["node"]
			var req_tool := str(node.get("required_tool", ""))
			if req_tool.is_empty():
				if str(node.get("kind", "")) == "weather_relic":
					hud.set_prompt(Keybindings.label("interact"), "拂雪拾起%s（雪天限定）" % str(node["name"]))
				else:
					hud.set_prompt(Keybindings.label("interact"), "%s%s" % [str(node.get("action_verb", "拾取")), str(node["name"])])
				return
			var tdef := BackpackData.get_tool_def(req_tool)
			var tool_name := str(tdef["name"])
			var verb := str(node.get("action_verb", "采集"))
			var hits_done := int(node.get("hits_done", 0))
			var hits_needed := int(node.get("hits_needed", 2))
			var prog_txt := "（进度 %d/%d）" % [hits_done, hits_needed] if hits_done > 0 else ""
			if game_mode == "story" and equipped_tool != req_tool:
				hud.set_prompt(str(int(tdef["slot"])), "换%s，%s%s" % [tool_name, verb, node["name"]])
			else:
				hud.set_prompt("左键或 E", "%s%s%s" % [verb, str(node["name"]), prog_txt])


func _handle_interact() -> void:
	if showcase_mode and lakeside_showcase != null:
		var sc_hit := lakeside_showcase.get_interaction_prompt(player.global_position, -player.camera.global_basis.z)
		if sc_hit.is_empty():
			return
		var kind := str(sc_hit.get("kind", ""))
		if kind == "terrace_door":
			var opened := lakeside_showcase.toggle_terrace_door()
			audio.play_door_creak(opened)
			hud.show_toast("已推开露台玻璃移门" if opened else "已关上露台玻璃移门")
		elif kind == "fireplace":
			var lit := lakeside_showcase.toggle_fireplace()
			audio.play_switch_click(lit)
			hud.show_toast("壁炉炉火已点燃" if lit else "壁炉炉火已熄灭")
		elif kind == "lamps":
			var on := lakeside_showcase.toggle_lamps()
			audio.play_switch_click(on)
			hud.show_toast("已打开室内氛围灯" if on else "已关闭室内氛围灯")
		elif kind == "seat":
			var seat: Dictionary = sc_hit.get("seat", {})
			var wpos := lakeside_showcase.to_global(seat["local_pos"])
			var pose_type := str(seat.get("pose_type", "sit"))
			player.enter_rest(wpos, float(seat.get("look_yaw", 0.0)), pose_type, str(seat.get("prompt", "休憩观景")), float(seat.get("pitch", -0.02)))
			audio.play_sit_down(true)
		return
	var target := _get_current_interact_target()
	if target.get("kind") == "commission":
		var message := commission.interact(inventory, night_flags)
		_sync_commission()
		_refresh_quest_and_inventory()
		_persist_state()
		hud.show_toast(message)
		return
	if target.get("kind") == "commission_supply":
		var next_key := commission.next_unplaced_item_key()
		if next_key.is_empty():
			hud.show_toast("按 [%s] 重摆家具，按 [%s] 收起" % [Keybindings.label("relocate"), Keybindings.label("dismantle")])
		else:
			_start_shed_placement(next_key)
		return
	if target.get("kind") == "pier_deliver":
		var payment := commission.settle_pier(time_weather.get_day_count())
		if payment > 0:
			if radio_channel_id in ["v3_laogu_done", "v3_laogu_done_partial"] or _phone_channel in ["v3_laogu_done", "v3_laogu_done_partial"] or _phone_incoming or _phone_call_active:
				_stop_radio()
			funds += payment
			hud.update_funds(funds, true)
			audio.play_delivery_sting()
			_refresh_quest_and_inventory()
			_persist_state()
			hud.show_toast("栈桥照明已验收，收到 ¥%d" % payment)
		return
	if target.get("kind") == "commission_deliver":
		var res := await commission.deliver_shed(inventory, night_flags, tool_tiers, active_buffs, journal_stats, time_weather.get_day_count())
		_sync_commission()
		if bool(res.get("ok", false)):
			var earned := int(res.get("money_earned", 0))
			if earned > 0:
				funds += earned
				hud.update_funds(funds, v3_lifestyle or funds > 0)
			_sync_tool_tiers()
			_update_light_network(0.0, false)
			audio.play_build()
			audio.play_delivery_sting()
			var radio_ch := str(res.get("radio_channel", "laogu_done"))
			if v3_lifestyle:
				radio_ch = "v3_laogu_done" if radio_ch == "laogu_done" else "v3_laogu_done_partial"
			_play_walkie_talkie(radio_ch)
			_refresh_quest_and_inventory()
			_persist_state()
			if v3_lifestyle:
				var summary := res.duplicate()
				summary["balance"] = funds
				hud.open_delivery_summary(summary)
				player.movement_enabled = false
				player.set_pointer_locked(false)
		hud.show_toast(str(res.get("message", "")))
		return
	if target.is_empty():
		return

	match target["kind"]:
		"breaker":
			_use_breaker()
			return
		"night_radio_static":
			night_physical_action.emit("radio_off")
			hud.show_toast("收音机已关闭")
			return
		"trash_prop":
			if equipped_tool in ["mop", "hammer", "roller"]:
				_on_select_tool("none")
			if props_carry.grab_trash(int(target["index"])):
				audio.play_prop_grab()
			return
		"trash_carrying":
			if props_carry.drop_carried():
				audio.play_prop_drop()
			return
		"trash_prop_shed":
			if equipped_tool in ["mop", "hammer", "roller"]:
				_on_select_tool("none")
			if commission.shed_props.grab_trash(int(target["index"])):
				audio.play_prop_grab()
			return
		"trash_carrying_shed":
			if commission.shed_props.drop_carried():
				audio.play_prop_drop()
			return
		"fishing_active":
			fishing.reel_in()
		"fishing_spot":
			var wp: Vector3 = target["waterPos"]
			fishing.start_cast(player.global_position, wp, current_biome_id, time_weather.get_night_factor() > 0.5, time_weather.weather)
			audio.play_fishing_splash(false)
			hud.show_toast("等鱼咬钩")
		"penthouse_elevator":
			player.reset_pose(cabin.get_lobby_exit_world_pos(), cabin.rotation.y + PI, -0.04)
			audio.play_switch_click(false)
			audio.play_wind_chime(false)
			hud.show_toast("已回到公寓门外")
		"door":
			if cabin.is_penthouse_style():
				player.reset_pose(cabin.get_penthouse_spawn_world_pos(), cabin.rotation.y, -0.04)
				audio.play_switch_click(true)
				audio.play_wind_chime(true)
				hud.show_toast("68 层到了")
			else:
				var inside_door := cabin.is_inside(player.global_position)
				if cabin.door_bolted and inside_door and not _door_just_unbolted:
					cabin.set_door_bolted(false)
					_door_just_unbolted = true
					_door_unbolt_elapsed = _elapsed
					audio.play_switch_click(false)
					night_physical_action.emit("door_unbolt")
					hud.show_toast("再按 [%s] 开门" % Keybindings.label("interact"))
				elif not cabin.door_open and not cabin.door_bolted and inside_door and day_cycle.is_dark() and not _door_just_unbolted:
					cabin.set_door_bolted(true)
					audio.play_switch_click(true)
					night_physical_action.emit("door_bolt")
					hud.show_toast("门闩已插好")
				else:
					_door_just_unbolted = false
					var opened := cabin.toggle_door()
					audio.play_door_creak(opened)
					if opened:
						night_physical_action.emit("door_open")
					_persist_state()
					if not opened and cabin.stage == 2 and inside_door:
						if day_cycle.is_dark():
							hud.show_toast("再按 [%s] 插上门闩" % Keybindings.label("interact"))
						else:
							hud.show_toast("门关好了")
						if game_mode == "free_build":
							_advance_tutorial(3)
					return
				if m5_slice and not _slice_dawn:
					_refresh_quest_and_inventory()
				_persist_state()
		"home_computer":
			_sit_at_computer()
		"workbench":
			_handle_workbench_interact()
		"wind_chime":
			cabin.ring_wind_chime(1.25)
			audio.play_wind_chime(false)
			hud.show_toast("风铃响了")
		"campfire_seat":
			var fire_pos := cabin.get_campfire_world_pos()
			var seat_pos := cabin.get_campfire_seat_world_pos()
			var fire_dir := fire_pos - seat_pos
			var look_yaw := atan2(-fire_dir.x, -fire_dir.z)
			player.enter_rest(seat_pos + Vector3(0.0, 0.15, 0.0), look_yaw, "sit", "篝火木桩")
		"campfire":
			var lit := cabin.toggle_campfire()
			audio.play_pickup()
			_persist_state()
			hud.show_toast("篝火已点燃" if lit else "院前篝火已熄灭")
		"furniture":
			var f_item: Dictionary = target["item"]
			var f_name := str(f_item.get("blueprint", {}).get("name", "家具"))
			var inst_id := str(f_item.get("instanceId", ""))
			var action_kind := _get_furniture_action_kind(f_item)
			match action_kind:
				"flower":
					var memory: Dictionary = f_item.blueprint.get("flowerMemory", {})
					if memory.is_empty():
						hud.show_toast("花是从湖边带回来的")
					else:
						hud.show_toast("第 %d 天，%s，在%s旁摘到这朵花" % [
							int(memory.day) + 1, BiomeConfig.get_weather_label(memory.weather), memory.source])
				"rest":
					if _try_sleep_in_bed(f_item):
						return
					var pose := _get_furniture_rest_pose(f_name)
					var pos_arr: Array = f_item.get("position", [0.0, Cabin.FLOOR_Y, 0.0])
					var seat_pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
					var yaw := float(f_item.get("rotationY", 0.0))
					journal_stats["restCount"] = int(journal_stats.get("restCount", 0)) + 1
					_evaluate_and_sync_journal()
					# The catalog rocker faces local +Z, opposite the camera's forward axis.
					if CraftCatalog.catalog_id(f_item.blueprint) == "cat_rocking_chair":
						yaw += PI
						_rocker = placement.get_placed_node(inst_id)
						_note_night_use("rocker")
					player.enter_rest(seat_pos, yaw, pose, f_name, -0.32 if _rocker else -0.04)
				"bathtub":
					var pos_arr: Array = f_item.get("position", [0.0, Cabin.FLOOR_Y, 0.0])
					var seat_pos := Vector3(float(pos_arr[0]), float(pos_arr[1]) + 0.12, float(pos_arr[2]))
					var yaw := float(f_item.get("rotationY", 0.0))
					var herbal_bath := int(inventory.get("rough_fabric", 0)) > 0
					if herbal_bath:
						inventory["rough_fabric"] = int(inventory.get("rough_fabric", 0)) - 1
						hud.update_inventory(inventory)
						placement.trigger_placed_steam(inst_id, Color(0.90, 0.96, 0.84, 0.46), 22.0, 0.74, 1.35)
						audio.play_water_pour()
					else:
						placement.trigger_placed_steam(inst_id, Color(0.98, 0.94, 0.90, 0.34), 14.0, 0.74, 1.0)
					journal_stats["restCount"] = int(journal_stats.get("restCount", 0)) + 1
					journal_stats["brewCount"] = int(journal_stats.get("brewCount", 0)) + 1
					journal_stats["bathCount"] = int(journal_stats.get("bathCount", 0)) + 1
					_note_night_use("bath")
					_evaluate_and_sync_journal()
					player.enter_rest(seat_pos, yaw, "sit", f_name)
					_persist_state()
					if herbal_bath:
						hud.show_toast("加了一包草药")
					else:
						hud.show_toast("用粗麻布包一份草药")
				"radio":
					if night_director != null and night_director.is_radio_static_active() and _placed_item_inside_cabin(f_item):
						night_physical_action.emit("radio_off")
						hud.show_toast("收音机已关闭")
					else:
						_open_radio_ui()
				"vinyl":
					var playing := audio.toggle_vinyl()
					audio.play_switch_click(playing)
					if playing:
						journal_stats["musicPlayed"] = int(journal_stats.get("musicPlayed", 0)) + 1
						_evaluate_and_sync_journal()
					hud.show_toast("音乐已开始播放" if playing else "音乐已暂停")
				"guitar":
					audio.play_guitar_chord()
					journal_stats["musicPlayed"] = int(journal_stats.get("musicPlayed", 0)) + 1
					_evaluate_and_sync_journal()
					hud.show_toast("弹了一段民谣")
				"grow":
					var stage := int(f_item.get("growthStage", 0))
					audio.play_water_pour()
					if stage < 3:
						stage += 1
						f_item["growthStage"] = stage
						placement.apply_plant_growth(inst_id, stage)
						if stage == 1:
							hud.show_toast("%s发芽了" % f_name)
						elif stage == 2:
							hud.show_toast("%s长出新叶了" % f_name)
						else:
							journal_stats["bloomsGrown"] = int(journal_stats.get("bloomsGrown", 0)) + 1
							hud.show_toast("%s开花了" % f_name)
					else:
						f_item["growthStage"] = 0
						placement.apply_plant_growth(inst_id, 0)
						inventory["rough_fabric"] = int(inventory.get("rough_fabric", 0)) + 1
						inventory["driftwood"] = int(inventory.get("driftwood", 0)) + 1
						hud.show_toast("花已摘下，种子也补上了")
					_persist_state()
					_refresh_quest_and_inventory()
				"brew":
					placement.trigger_placed_steam(inst_id)
					audio.play_pickup()
					journal_stats["brewCount"] = int(journal_stats.get("brewCount", 0)) + 1
					_evaluate_and_sync_journal()
					hud.show_toast("茶和汤都好了")
				"xmas_tree":
					var new_t_lit := not bool(f_item.get("isLit", true))
					f_item["isLit"] = new_t_lit
					placement.set_placed_light(inst_id, new_t_lit)
					_update_light_network(0.0, false)
					audio.play_christmas_chime()
					journal_stats["musicPlayed"] = int(journal_stats.get("musicPlayed", 0)) + 1
					if festival and current_festival_id == "christmas" and new_t_lit:
						festival.hasten_santa_visit(8.0)
					_persist_state()
					night_physical_action.emit("lights_on" if new_t_lit else "lights_off")
					_evaluate_and_sync_journal()
					hud.show_toast("彩灯已打开，留意雪橇声" if new_t_lit else "彩灯和八音盒已关闭")
				"xmas_stocking":
					if festival and festival.stocking_gift_ready:
						festival.stocking_gift_ready = false
						var bonus_mats: Array[String] = ["copper_wire", "salvaged_glass", "rough_fabric", "driftwood"]
						var pick: String = bonus_mats[randi() % bonus_mats.size()]
						inventory[pick] = int(inventory.get(pick, 0)) + 2
						audio.play_gift_open()
						_persist_state()
						_refresh_quest_and_inventory()
						hud.show_toast("圣诞袜里有%s ×2" % CraftApi.get_material_name(pick))
					else:
						audio.play_pickup()
						if festival and current_festival_id == "christmas":
							festival.hasten_santa_visit(10.0)
						hud.show_toast("纸条已塞进圣诞袜")
				"xmas_musicbox":
					audio.play_christmas_chime()
					journal_stats["musicPlayed"] = int(journal_stats.get("musicPlayed", 0)) + 1
					_evaluate_and_sync_journal()
					hud.show_toast("八音盒响了")
				"xmas_feast":
					placement.trigger_placed_steam(inst_id)
					audio.play_pickup()
					journal_stats["brewCount"] = int(journal_stats.get("brewCount", 0)) + 1
					if festival and current_festival_id == "christmas":
						festival.hasten_santa_visit(5.0)
					_evaluate_and_sync_journal()
					hud.show_toast("圣诞老人闻着味就能找来")
				"shield":
					var closed_now := not bool(f_item.get("shieldClosed", false))
					f_item["shieldClosed"] = closed_now
					placement.set_placed_shield(inst_id, closed_now)
					audio.play_switch_click(closed_now)
					_persist_state()
					var is_curtain := CraftCatalog.catalog_id(f_item.get("blueprint", {})) == "cat_linen_curtains"
					if closed_now:
						night_physical_action.emit("curtain_draw")
						hud.show_toast("窗帘已拉上" if is_curtain else "已挡住视线")
					else:
						night_physical_action.emit("curtain_open")
						hud.show_toast("窗帘已拉开" if is_curtain else "已收起遮挡")
				"light":
					var new_lit := not bool(f_item.get("isLit", true))
					f_item["isLit"] = new_lit
					placement.set_placed_light(inst_id, new_lit)
					_update_light_network(0.0, false)
					audio.play_switch_click(new_lit)
					_persist_state()
					night_physical_action.emit("lights_on" if new_lit else "lights_off")
					var light_tier_lbl := str(LightNetwork.TIER_LABELS.get(light_network.indoor_tier, "无"))
					hud.show_toast("已点亮%s，室内亮度%s" % [f_name, light_tier_lbl] if new_lit else "已关闭%s，室内亮度%s" % [f_name, light_tier_lbl])
				"fireplace":
					var new_lit := not bool(f_item.get("isLit", true))
					f_item["isLit"] = new_lit
					placement.set_placed_light(inst_id, new_lit)
					_update_light_network(0.0, false)
					if new_lit:
						_note_night_use("fireplace")
					audio.play_switch_click(new_lit)
					_persist_state()
					night_physical_action.emit("lights_on" if new_lit else "lights_off")
					var fire_tier_lbl := str(LightNetwork.TIER_LABELS.get(light_network.indoor_tier, "无"))
					hud.show_toast("%s生了火，室内亮度%s" % [f_name, fire_tier_lbl] if new_lit else "%s已熄火，室内亮度%s" % [f_name, fire_tier_lbl])
		"santa_gift":
			if festival:
				festival.open_gift(target["gift"])
		"snowman":
			if festival:
				festival.interact_snowman()
		"mailbox":
			if mailbox:
				var mstatus := mailbox.get_order_status(journal_stats)
				mstatus["targetHint"] = _order_target_hint(mstatus.get("order", {}))
				var clue_text := _morning_clue_text()
				if not clue_text.is_empty():
					mstatus["clueText"] = clue_text
				player.movement_enabled = false
				player.set_pointer_locked(false)
				hud.set_start_overlay_visible(false)
				hud.open_mailbox(mstatus)
		"story_note":
			_handle_read_note(target["entry"])
		"story_cassette":
			_handle_pickup_cassette(target["entry"])
		"traveler":
			_open_traveler_modal()
		"cat_hidden_find":
			_handle_cat_hidden_find(target["find"])
		"stray_cat":
			_handle_cat_interact()
		"wild_harvest":
			_handle_wild_harvest_hit(target["entry"])
		"wildflower":
			_pick_wildflower()
		"scavenge":
			_handle_scavenge_hit(target["node"])


func _flower_sample() -> Dictionary:
	var samples: Array = journal_stats.get("flowers", {}).get(flower_wish.get("flowerForm", ""), [])
	return samples.back() if not samples.is_empty() else {}


func _keep_flower(form: String, sample: Dictionary) -> void:
	var flowers: Dictionary = journal_stats.get("flowers", {})
	var samples: Array = flowers.get(form, [])
	samples.append(sample.duplicate())
	flowers[form] = samples
	journal_stats["flowers"] = flowers


func _flower_hint() -> String:
	if not _flower_sample().is_empty():
		return "在工作台种进花箱" if flower_wish.flowerForm == "box" else "在工作台插入青瓷瓶"
	if current_biome_id != "lakeside":
		return "按 [%s] 前往晴雨湖畔" % Keybindings.label("cycle_biome")
	if int(journal_stats.get("flowerDay", -1)) == time_weather.day_count:
		return "今天已采过，明天再去倒木旁看看"
	return "去松林倒木旁采一株粉色野花"


func _pick_wildflower() -> void:
	if flower_wish.is_empty() or not _flower_sample().is_empty() or int(journal_stats.get("flowerDay", -1)) == time_weather.day_count:
		return
	var sample := {"day": time_weather.day_count, "weather": time_weather.weather, "petals": "#ffa9c7",
		"source": scavenge.get_node_by_id("pine_logs")["name"]}
	# Use the newest cutting first, preserving older keepsakes.
	_keep_flower("box", sample)
	_keep_flower("vase", sample)
	journal_stats["flowerDay"] = time_weather.day_count
	journal_stats["lastFlower"] = sample.duplicate()
	audio.play_pickup()
	_persist_state()
	_refresh_quest_and_inventory()
	hud.show_toast("在图鉴里选一枝野花插瓶")


func _handle_workbench_interact() -> void:
	if v3_lifestyle and not bool(night_flags.get("house_file_read", false)):
		night_flags["house_file_read"] = true
		audio.play_paper_rustle()
		player.movement_enabled = false
		player.set_pointer_locked(false)
		hud.set_start_overlay_visible(false)
		hud.open_reading({
			"kicker": "湖畔房产过户文件",
			"title": "湖畔老木屋",
			"body": "买方一栏签的是你的名字。中介人栏留着老顾的联络方式。\n这间木屋空了两年，屋里堆着旧杂物，窗户蒙了灰，墙面和电路也得检修。\n买下这里花掉了大半积蓄。先把家收拾出个住处，安顿好再联系老顾看看活计。",
			"footer": "",
			"closeText": "收好文件",
		})
		_persist_state()
		return
	if _starter_active and tutorial_active and not tutorial_done:
		hud.update_expansions_ui(cabin.expansions, cabin.stage)
		player.movement_enabled = false
		player.set_pointer_locked(false)
		hud.set_start_overlay_visible(false)
		hud.set_starter_recommendations(_starter_recommended_items())
		hud.open_wish()
		_advance_tutorial(0)
		return
	if not flower_wish.is_empty():
		var sample := _flower_sample()
		if sample.is_empty():
			hud.show_toast(_flower_hint())
			return
		var bp := flower_wish.duplicate(true)
		bp["flowerMemory"] = sample.duplicate()
		bp["petals"] = sample.petals
		_start_furniture_placement(bp)
		return
	# Free Build house construction / style remodel
	if not active_house_style_wish.is_empty() and JourneyProfile.HOUSE_STYLE_DEFS.has(active_house_style_wish):
		var sdef: Dictionary = JourneyProfile.HOUSE_STYLE_DEFS[active_house_style_wish]
		var s_reqs: Array = sdef.get("requirements", [])
		var s_name := str(sdef.get("name", "小屋"))
		if not _has_requirements(s_reqs):
			hud.show_toast("建%s还缺材料，查看右上角清单" % s_name)
			return
		_consume_requirements(s_reqs)
		var was_camp_only := cabin.stage < 0
		var was_in_penthouse := cabin.is_in_penthouse(player.global_position)
		var built_style := active_house_style_wish
		cabin.set_house_style(built_style)
		cabin.set_stage(2)
		if festival:
			festival.sync_to_cabin(cabin.global_position, cabin.visible, cabin.stage)
		active_house_style_wish = ""
		if was_camp_only or (was_in_penthouse and not Cabin.is_highrise_style_id(built_style)):
			# Lift/return player safely onto the cabin floor so they never clip into the foundation
			player.reset_pose(cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.08, 0.45), player.rotation.y, -0.05)
		elif was_in_penthouse and Cabin.is_highrise_style_id(built_style):
			# Switching between high-rise layouts (Grand Flat / Duplex Loft / Skylight Attic): teleport cleanly to new spawn!
			player.reset_pose(cabin.get_penthouse_spawn_world_pos(), 0.0, -0.05)
		audio.play_build()
		_sync_hud_journey_mode()
		_advance_tutorial(1)
		_advance_tutorial(2)
		_persist_state()
		_refresh_quest_and_inventory()
		if Cabin.is_highrise_style_id(built_style):
			hud.show_chapter_banner("%s已建成" % s_name, "在大厦正门按 [%s] 乘电梯去 68 层" % Keybindings.label("interact"))
		else:
			hud.show_chapter_banner("%s已建成" % s_name, "按 [Tab] 选家具或扩建房屋")
		return

	# Allow crafting active festival decor anytime, even during Story Mode chapters!
	if not active_wish.is_empty() and not str(active_wish.get("festival", "")).is_empty():
		var f_reqs: Array = active_wish.get("quest", {}).get("requirements", [])
		if not _has_requirements(f_reqs):
			hud.show_toast("还缺材料，查看右上角清单")
			return
		_pending_placement_bp = active_wish.duplicate(true)
		audio.play_pickup()
		_start_furniture_placement(_pending_placement_bp)
		return

	if game_mode == "story" and cabin.stage == 0:
		if not _has_requirements(MAIN_QUEST_1_REQS):
			hud.show_toast("材料不足：去松林倒木堆收集 4 份浮木")
			return
		_consume_requirements(MAIN_QUEST_1_REQS)
		cabin.set_stage(1)
		audio.play_build()
		_advance_tutorial(2)
		_advance_story_if_matching("cabin_stage_1")
		_persist_state()
		_refresh_quest_and_inventory()
		return

	if game_mode == "story" and cabin.stage == 1:
		if not _has_requirements(MAIN_QUEST_2_REQS):
			hud.show_toast("材料不足：需要 2 份完整旧玻璃与 2 份浮木")
			return
		_consume_requirements(MAIN_QUEST_2_REQS)
		cabin.set_stage(2)
		audio.play_build()
		_advance_tutorial(2)
		_advance_story_if_matching("cabin_stage_2")
		_persist_state()
		_refresh_quest_and_inventory()
		return

	if not active_expansion_id.is_empty() and Cabin.EXPANSION_DEFS.has(active_expansion_id):
		var exp_def: Dictionary = Cabin.EXPANSION_DEFS[active_expansion_id]
		var exp_reqs: Array = exp_def.get("requirements", [])
		if not _has_requirements(exp_reqs):
			hud.show_toast("扩建还缺材料，查看右上角清单")
			return
		_consume_requirements(exp_reqs)
		var built_exp_id := active_expansion_id
		cabin.set_expansion_built(built_exp_id, true)
		var exp_name := str(exp_def.get("name", "扩建"))
		active_expansion_id = ""
		audio.play_build()
		_advance_tutorial(2)
		var advanced := _advance_story_if_matching("build_expansion", built_exp_id)
		_persist_state()
		_refresh_quest_and_inventory()
		if not advanced:
			hud.show_toast("%s已完工" % exp_name)
		return

	if active_wish.is_empty():
		if game_mode == "free_build":
			hud.show_toast("按 [Tab] 打开图鉴，建造无需材料")
		else:
			hud.show_toast("按 Tab 查看任务")
		return

	var reqs: Array = active_wish.get("quest", {}).get("requirements", [])
	if not _has_requirements(reqs):
		hud.show_toast("还缺材料，查看右上角清单")
		return

	_pending_placement_bp = active_wish.duplicate(true)
	audio.play_pickup()
	_start_furniture_placement(_pending_placement_bp)


func _on_placement_preview_state_changed(valid: bool, reason: String, angle_deg: int) -> void:
	hud.update_placement_feedback(valid, reason, angle_deg)


func _on_placement_rejected(reason: String) -> void:
	audio.play_switch_click(false)
	hud.show_toast(reason if not reason.is_empty() else "当前位置无法摆放")


func clear_placement_undo_history() -> void:
	_placement_undo_stack.clear()


func _push_placement_undo(entry: Dictionary) -> void:
	_placement_undo_stack.append(entry)
	while _placement_undo_stack.size() > MAX_PLACEMENT_UNDO:
		_placement_undo_stack.pop_front()


func undo_last_placement() -> bool:
	if placement.is_active:
		hud.show_toast("请先右键取消当前摆放，再按 Z 撤销")
		return false
	if _placement_undo_stack.is_empty():
		hud.show_toast("没有可撤销的摆放操作")
		return false

	var entry: Dictionary = _placement_undo_stack.back()
	var action := str(entry.get("action", ""))
	var is_shed := bool(entry.get("is_shed", false))

	if is_shed:
		if not commission.active() or commission.delivered():
			_placement_undo_stack.pop_back()
			hud.show_toast("棚屋已交房，无法撤销该操作")
			return false
		_placement_undo_stack.pop_back()
		var item_key := str(entry.get("item_key", ""))
		var label := str(entry.get("item_name", ""))
		if label.is_empty():
			label = commission.slot_label(item_key)
		if action == "place":
			var inst_id := str(entry.get("instance_id", "shed_" + item_key))
			var removed_shed := commission.remove_shed_item(inst_id)
			if removed_shed.is_empty():
				hud.show_toast("该棚屋家具已被改动，无法撤销")
				return false
			audio.play_pickup()
			_persist_state()
			_refresh_quest_and_inventory()
			hud.show_toast("已撤销棚屋摆放%s" % label)
			return true
		elif action == "relocate":
			var before_shed: Dictionary = entry.get("before_item", {})
			if not before_shed.is_empty():
				commission.restore_shed_item(before_shed)
				audio.play_pickup()
				_persist_state()
				_refresh_quest_and_inventory()
				hud.show_toast("已撤销棚屋移动%s" % label)
				return true
		elif action == "dismantle":
			var before_shed: Dictionary = entry.get("before_item", {})
			if not before_shed.is_empty():
				commission.restore_shed_item(before_shed)
				audio.play_build()
				_persist_state()
				_refresh_quest_and_inventory()
				hud.show_toast("已撤销棚屋收起%s" % label)
				return true
		return false

	# Home furniture undo
	if action == "place":
		var inst_id := str(entry.get("instance_id", ""))
		var removed := _remove_placed_record(inst_id)
		if removed.is_empty():
			_placement_undo_stack.pop_back()
			hud.show_toast("该家具已被改动，无法撤销")
			return false
		_placement_undo_stack.pop_back()
		placement.remove_placed_item(inst_id)
		var bp: Dictionary = removed.get("blueprint", {})
		var item_name := str(bp.get("name", "家具"))
		var purchase_cost := int(entry.get("purchase_cost", 0))
		if purchase_cost > 0:
			funds += purchase_cost
			_v3_home_bought = maxi(0, _v3_home_bought - 1)
			night_flags["v3_home_bought"] = _v3_home_bought
			hud.update_funds(funds, v3_lifestyle or funds > 0)
		var consumed_reqs: Array = entry.get("consumed_reqs", [])
		for r_v in consumed_reqs:
			if r_v is Dictionary:
				var r: Dictionary = r_v
				var mat_id := str(r.get("materialId", ""))
				var cnt := int(r.get("count", 0))
				if CraftApi.MATERIAL_IDS.has(mat_id) and cnt > 0:
					inventory[mat_id] = int(inventory.get(mat_id, 0)) + cnt
		if bp.has("flowerMemory"):
			_keep_flower(str(bp.get("flowerForm", "")), bp.get("flowerMemory", {}))
		if str(bp.get("id", "")).find("vinyl") != -1:
			audio.set_vinyl_playing(false)
		if cabin:
			cabin.request_probe_refresh()
		audio.play_pickup()
		_persist_state()
		_refresh_quest_and_inventory()
		if purchase_cost > 0:
			hud.show_toast("已撤销摆放%s，退回 ¥%d" % [item_name, purchase_cost])
		else:
			hud.show_toast("已撤销摆放%s" % item_name)
		return true

	elif action == "relocate":
		var inst_id := str(entry.get("instance_id", ""))
		var before_item: Dictionary = entry.get("before_item", {})
		if before_item.is_empty():
			_placement_undo_stack.pop_back()
			return false
		var removed := _remove_placed_record(inst_id)
		if removed.is_empty():
			_placement_undo_stack.pop_back()
			hud.show_toast("该家具已被改动，无法撤销")
			return false
		_placement_undo_stack.pop_back()
		placement.remove_placed_item(inst_id)
		var restored := before_item.duplicate(true)
		placed_items.append(restored)
		placement.spawn_placed_item(restored)
		if cabin:
			cabin.request_probe_refresh()
		audio.play_pickup()
		_persist_state()
		_refresh_quest_and_inventory()
		hud.show_toast("已撤销移动%s" % str(restored.get("blueprint", {}).get("name", "家具")))
		return true

	elif action == "dismantle":
		var before_item: Dictionary = entry.get("before_item", {})
		if before_item.is_empty():
			_placement_undo_stack.pop_back()
			return false
		var restore_id := str(before_item.get("instanceId", ""))
		if not restore_id.is_empty() and not _find_placed_item(restore_id).is_empty():
			_placement_undo_stack.pop_back()
			hud.show_toast("该家具已在场景中，无需撤销")
			return false
		var v3_refund := int(entry.get("v3_refund", 0))
		if v3_refund > 0 and funds < v3_refund:
			hud.show_toast("余额不足 ¥%d，无法撤销收起" % v3_refund)
			return false
		var refunded_reqs: Array = entry.get("refunded_reqs", [])
		for r_v in refunded_reqs:
			if r_v is Dictionary:
				var r: Dictionary = r_v
				var mat_id := str(r.get("materialId", ""))
				var cnt := int(r.get("count", 0))
				if CraftApi.MATERIAL_IDS.has(mat_id) and cnt > 0 and int(inventory.get(mat_id, 0)) < cnt:
					hud.show_toast("背包材料不足，无法撤销收起")
					return false
		var refunded_flower_form := str(entry.get("refunded_flower_form", ""))
		if not refunded_flower_form.is_empty():
			var flower_bucket: Array = journal_stats.get("flowers", {}).get(refunded_flower_form, [])
			if flower_bucket.is_empty():
				hud.show_toast("对应野花记录已使用，无法撤销收起")
				return false
		_placement_undo_stack.pop_back()
		if v3_refund > 0:
			funds -= v3_refund
			hud.update_funds(funds, v3_lifestyle or funds > 0)
		for r_v in refunded_reqs:
			if r_v is Dictionary:
				var r: Dictionary = r_v
				var mat_id := str(r.get("materialId", ""))
				var cnt := int(r.get("count", 0))
				if CraftApi.MATERIAL_IDS.has(mat_id) and cnt > 0:
					inventory[mat_id] = maxi(0, int(inventory.get(mat_id, 0)) - cnt)
		if not refunded_flower_form.is_empty():
			var flower_bucket: Array = journal_stats.get("flowers", {}).get(refunded_flower_form, [])
			if not flower_bucket.is_empty():
				flower_bucket.pop_back()
		var restored := before_item.duplicate(true)
		placed_items.append(restored)
		placement.spawn_placed_item(restored)
		if cabin:
			cabin.request_probe_refresh()
		audio.play_build()
		_persist_state()
		_refresh_quest_and_inventory()
		var item_name := str(restored.get("blueprint", {}).get("name", "家具"))
		if v3_refund > 0:
			hud.show_toast("已撤销收起%s，扣回 ¥%d" % [item_name, v3_refund])
		else:
			hud.show_toast("已撤销收起%s" % item_name)
		return true

	_placement_undo_stack.pop_back()
	return false


func _on_placement_confirmed(saved_item: Dictionary) -> void:
	if not _shed_placement_key.is_empty():
		if _shed_placement_key == "__extra__":
			var was_relocate_extra := not _relocating_shed_item.is_empty()
			var before_extra := _relocating_shed_item.duplicate(true)
			var extra_record: Dictionary = commission.place_shed_extra_item(saved_item)
			if extra_record.is_empty() and was_relocate_extra:
				commission.restore_shed_item(_relocating_shed_item)
			_shed_placement_key = ""
			_relocating_shed_item = {}
			_pending_placement_bp = {}
			hud.set_placement_mode(false)
			if not extra_record.is_empty():
				var extra_bp: Dictionary = CraftCatalog.get_by_id(str(extra_record.get("catalogId", "")))
				var extra_name := str(extra_bp.get("name", ""))
				if extra_name.is_empty():
					extra_name = "家具"
				_push_placement_undo({
					"action": "relocate" if was_relocate_extra else "place",
					"is_shed": true,
					"item_key": "",
					"instance_id": str(extra_record.get("instanceId", "")),
					"before_item": before_extra,
					"item_name": extra_name,
				})
				audio.play_build()
				_persist_state()
				hud.show_toast("棚屋已摆好%s" % extra_name)
			else:
				hud.show_toast("请摆放在老顾棚屋室内")
			return
		var item_key := _shed_placement_key
		var was_relocate := not _relocating_shed_item.is_empty()
		var before_shed := _relocating_shed_item.duplicate(true)
		var ok := commission.place_shed_item(item_key, saved_item)
		if not ok and was_relocate:
			commission.restore_shed_item(_relocating_shed_item)
		_shed_placement_key = ""
		_relocating_shed_item = {}
		_pending_placement_bp = {}
		hud.set_placement_mode(false)
		if ok:
			_push_placement_undo({
				"action": "relocate" if was_relocate else "place",
				"is_shed": true,
				"item_key": item_key,
				"instance_id": "shed_" + item_key,
				"before_item": before_shed,
			})
			audio.play_build()
			_persist_state()
			var label := commission.slot_label(item_key)
			hud.show_toast("棚屋已%s%s" % ["重新摆放" if was_relocate else "摆好", label])
		else:
			hud.show_toast("请摆放在老顾棚屋室内")
		return
	if cabin:
		cabin.request_probe_refresh()
	if not _relocating_item.is_empty():
		var before_reloc := _relocating_item.duplicate(true)
		placed_items.append(saved_item)
		_push_placement_undo({
			"action": "relocate",
			"is_shed": false,
			"instance_id": str(saved_item.get("instanceId", "")),
			"before_item": before_reloc,
		})
		var item_name := str(saved_item.get("blueprint", {}).get("name", "家具"))
		_relocating_item = {}
		_pending_placement_bp = {}
		audio.play_build()
		hud.set_placement_mode(false)
		_persist_state()
		_refresh_quest_and_inventory()
		hud.show_toast("已重摆%s" % item_name)
		return

	var was_starter_free := _starter_free_item
	var purchase_cost := _pending_purchase_cost
	var bought_with_funds := purchase_cost > 0
	var consumed_reqs: Array = []
	if game_mode != "free_build" and not was_starter_free and not bought_with_funds:
		var reqs: Array = _pending_placement_bp.get("quest", {}).get("requirements", [])
		consumed_reqs = reqs.duplicate(true)
		_consume_requirements(reqs)
	if bought_with_funds:
		_pending_purchase_cost = 0
		_v3_home_bought += 1
		night_flags["v3_home_bought"] = _v3_home_bought
	_starter_free_item = false
	# Stamp what was actually paid so dismantle refunds the purchase price,
	# never the current catalog price for free/crafted keepsakes.
	var saved_bp: Dictionary = saved_item.get("blueprint", {})
	if not saved_bp.is_empty():
		saved_bp["paidPrice"] = purchase_cost
	placed_items.append(saved_item)
	_push_placement_undo({
		"action": "place",
		"is_shed": false,
		"instance_id": str(saved_item.get("instanceId", "")),
		"purchase_cost": purchase_cost,
		"consumed_reqs": consumed_reqs,
		"was_starter_free": was_starter_free,
	})
	var item_name := str(_pending_placement_bp.get("name", "家具"))
	_today_placed_names.append(item_name)
	var item_id := CraftCatalog.catalog_id(_pending_placement_bp)
	var new_letter := game_mode == "story" and mailbox.remember_vase(journal_stats, _pending_placement_bp)
	if _pending_placement_bp.has("flowerMemory"):
		journal_stats["flowers"][_pending_placement_bp.flowerForm].pop_back()
		flower_wish = {}
	elif _pending_placement_bp.get("catalogId") != CraftCatalog.PRESSED_FLOWER:
		active_wish = {}
	_pending_placement_bp = {}
	audio.play_build()
	hud.set_placement_mode(false)
	if was_starter_free:
		# The free taste of placing must not swallow the full first-day loop.
		if tutorial_step == 0:
			_advance_tutorial(0)
		else:
			_sync_first_day_guide()
	else:
		if game_mode == "free_build":
			_advance_tutorial(2)
		else:
			_advance_tutorial(3)
	var advanced := _advance_story_if_matching("craft_item", item_id)
	if not advanced:
		_restore_story_target()
	_persist_state()
	_refresh_quest_and_inventory()
	if new_letter:
		hud.show_toast("去门口收阿远的信")
	elif not advanced:
		hud.show_toast("已摆好%s" % item_name)


func _on_placement_cancelled() -> void:
	if not _shed_placement_key.is_empty():
		var had_relocate := not _relocating_shed_item.is_empty()
		if had_relocate:
			commission.restore_shed_item(_relocating_shed_item)
		_shed_placement_key = ""
		_relocating_shed_item = {}
		_pending_placement_bp = {}
		hud.set_placement_mode(false)
		hud.show_toast("已取消棚屋家具重摆" if had_relocate else "已取消棚屋家具摆放")
		return
	if not _relocating_item.is_empty():
		# Restore original item untouched
		placed_items.append(_relocating_item)
		placement.spawn_placed_item(_relocating_item)
		_relocating_item = {}
		_pending_placement_bp = {}
		hud.set_placement_mode(false)
		hud.show_toast("已取消重摆，家具已恢复原位")
		return
	var starter_cancelled := _starter_free_item
	_starter_free_item = false
	if _pending_purchase_cost > 0:
		var refund := _pending_purchase_cost
		_pending_purchase_cost = 0
		funds += refund
		hud.update_funds(funds, v3_lifestyle or funds > 0)
		_pending_placement_bp = {}
		hud.set_placement_mode(false)
		hud.show_toast("已取消摆放，退回 ¥%d" % refund)
		return
	_pending_placement_bp = {}
	hud.set_placement_mode(false)
	if starter_cancelled and tutorial_active and not tutorial_done and app_phase == "playing":
		_starter_active = true
		_sync_starter_guide()
	hud.show_toast("已取消摆放，材料未消耗")


func _start_furniture_placement(bp: Dictionary, dye_id: String = "", free_starter: bool = false) -> void:
	_pending_placement_bp = bp.duplicate(true)
	if not free_starter:
		_starter_free_item = false
		if game_mode == "free_build":
			_advance_tutorial(1)
		else:
			_advance_tutorial(2)
	if _starter_active:
		_starter_active = false
		_sync_starter_guide()
	if not _relocating_shed_item.is_empty():
		commission.restore_shed_item(_relocating_shed_item)
		_relocating_shed_item = {}
	_shed_placement_key = ""
	hud.hide_first_day_line(true)
	hud.set_placement_mode(true, str(_pending_placement_bp.get("name", "家具")), CraftCatalog.get_dye_name(dye_id))
	placement.start_placement(_pending_placement_bp, dye_id, _relocating_item)
	placement.spawn_on_confirm = true
	placement.allow_fallback = true
	placement.position_validator = func(p: Vector3) -> bool: return not commission.on_shed_platform(p.x, p.z)
	placement.invalid_boundary_reason = "不能摆在老顾棚屋区域"


func _start_shed_placement(item_key: String, relocating_record: Dictionary = {}, chosen_catalog_id: String = "") -> void:
	if not commission.active() or commission.delivered():
		return
	var slot_id := commission.normalize_slot_id(item_key)
	if slot_id.is_empty():
		slot_id = item_key
	var bp: Dictionary = {}
	if not chosen_catalog_id.is_empty():
		bp = CraftCatalog.get_by_id(chosen_catalog_id)
	elif not relocating_record.is_empty() and not str(relocating_record.get("catalogId", "")).is_empty():
		bp = CraftCatalog.get_by_id(str(relocating_record.get("catalogId", "")))
	else:
		bp = commission.make_blueprint_for_item(slot_id)
	if bp.is_empty():
		return
	bp["commissionItem"] = slot_id
	if not _relocating_shed_item.is_empty():
		commission.restore_shed_item(_relocating_shed_item)
	_shed_placement_key = slot_id
	_relocating_shed_item = relocating_record.duplicate(true)
	_pending_placement_bp = bp.duplicate(true)
	var dye_id := str(relocating_record.get("dyeId", ""))
	audio.play_pickup()
	hud.set_placement_mode(true, "棚屋家具：" + str(bp.get("name", "家具")), CraftCatalog.get_dye_name(dye_id))
	placement.start_placement(_pending_placement_bp, dye_id, _relocating_shed_item)
	placement.spawn_on_confirm = false
	placement.allow_fallback = false
	placement.position_validator = func(p: Vector3) -> bool: return commission.inside_shed(p)
	placement.invalid_boundary_reason = "请摆放在老顾棚屋室内"


## 棚屋额外（非清单）家具起摆：镜像 _start_shed_placement 的边界/标志，_shed_placement_key 用哨兵 "__extra__"。
func _start_shed_extra_placement(catalog_id: String, relocating_record: Dictionary = {}) -> void:
	if not commission.active() or commission.delivered():
		return
	var bp: Dictionary = CraftCatalog.get_by_id(catalog_id)
	if bp.is_empty() and not relocating_record.is_empty() and not str(relocating_record.get("catalogId", "")).is_empty():
		bp = CraftCatalog.get_by_id(str(relocating_record.get("catalogId", "")))
	if bp.is_empty():
		if not relocating_record.is_empty():
			commission.restore_shed_item(relocating_record)
		return
	bp["commissionItem"] = ""
	if not _relocating_shed_item.is_empty():
		commission.restore_shed_item(_relocating_shed_item)
	_shed_placement_key = "__extra__"
	_relocating_shed_item = relocating_record.duplicate(true)
	_pending_placement_bp = bp.duplicate(true)
	var dye_id := str(relocating_record.get("dyeId", ""))
	audio.play_pickup()
	hud.set_placement_mode(true, "棚屋家具：" + str(bp.get("name", "家具")), CraftCatalog.get_dye_name(dye_id))
	placement.start_placement(_pending_placement_bp, dye_id, _relocating_shed_item)
	placement.spawn_on_confirm = false
	placement.allow_fallback = false
	placement.position_validator = func(p: Vector3) -> bool: return commission.inside_shed(p)
	placement.invalid_boundary_reason = "请摆放在老顾棚屋室内"


func _remember_my_wish(bp: Dictionary) -> void:
	if bp.is_empty():
		return
	var wname := str(bp.get("name", "")).strip_edges()
	var clean: Dictionary = bp.duplicate(true)
	for i in range(my_wishes.size()):
		if my_wishes[i] is Dictionary and str((my_wishes[i] as Dictionary).get("name", "")).strip_edges() == wname:
			my_wishes.remove_at(i)
			break
	my_wishes.push_front(clean)
	if my_wishes.size() > 24:
		my_wishes.resize(24)
	hud.set_my_wishes(my_wishes)
	_persist_state()


func _on_my_wish_selected(wish_id: String) -> void:
	var bp: Dictionary = {}
	for w_v in my_wishes:
		if w_v is Dictionary and str((w_v as Dictionary).get("id", "")) == wish_id:
			bp = (w_v as Dictionary).duplicate(true)
			break
	if bp.is_empty():
		return
	if game_mode == "free_build":
		active_house_style_wish = ""
		active_expansion_id = ""
		active_wish = {}
		hud.close_wish()
		audio.play_pickup()
		_start_furniture_placement(bp)
		return
	active_house_style_wish = ""
	active_expansion_id = ""
	flower_wish = {}
	active_wish = bp
	_persist_state()
	_refresh_quest_and_inventory()
	hud.close_wish()
	hud.show_toast("备齐材料后回工作台制作%s" % str(bp.get("name", "家具")))


func _on_blueprint_code_imported(code: String) -> void:
	var decoded := CraftApi.decode_blueprint_code(code)
	if decoded.is_empty():
		hud.set_wish_import_status("粘贴以 LCW1: 开头的完整蓝图码")
		hud.show_toast("蓝图码无法识别，请检查是否复制完整")
		return
	var bp := CraftApi.sanitize_blueprint(decoded, str(decoded.get("name", "好友分享蓝图")))
	if bp.is_empty():
		hud.set_wish_import_status("蓝图码不完整")
		return
	_remember_my_wish(bp)
	hud.clear_wish_import_input()
	hud.set_wish_import_status("已导入蓝图%s" % str(bp.get("name", "物件")))
	hud.show_toast("已导入好友分享的蓝图%s" % str(bp.get("name", "物件")))


func _on_placed_items_changed() -> void:
	if cabin:
		cabin.request_probe_refresh()


func _on_surface_style_selected(kind: String, style_id: String) -> void:
	if kind == "wall":
		cabin.set_wall_surface(style_id)
	else:
		cabin.set_floor_surface(style_id)
	hud.set_surface_styles(cabin.wall_surface_style, cabin.floor_surface_style)
	audio.play_pickup()
	_persist_state()
	if kind == "wall":
		hud.show_toast("墙面已换上%s" % str(Cabin.WALL_SURFACE_DEFS[cabin.wall_surface_style]["name"]))
	else:
		hud.show_toast("地板已铺设%s" % str(Cabin.FLOOR_SURFACE_DEFS[cabin.floor_surface_style]["name"]))


func _handle_recolor_furniture() -> void:
	if _hands_busy():
		return
	var aimed_id := placement.get_aimed_placed_item_id()
	if aimed_id.is_empty():
		return
	var item := _find_placed_item(aimed_id)
	if item.is_empty():
		if aimed_id.begins_with("shed_"):
			if commission.delivered():
				hud.show_toast("已交房的棚屋家具不能再改动")
				return
			var shed_recolored: Dictionary = commission.recolor_shed_item(aimed_id)
			if shed_recolored.is_empty():
				return
			audio.play_switch_click(true)
			_persist_state()
			hud.show_toast("%s已换上%s配色" % [str(shed_recolored.get("name", "家具")), CraftCatalog.get_dye_name(str(shed_recolored.get("dyeId", "")))])
		return
	var bp: Dictionary = item.get("blueprint", {})
	var next_id := CraftCatalog.get_next_dye_id(str(item.get("dyeId", "")))
	item["dyeId"] = next_id
	placement.remove_placed_item(aimed_id)
	placement.spawn_placed_item(item)
	audio.play_switch_click(true)
	_persist_state()
	hud.show_toast("%s已换上%s配色" % [str(bp.get("name", "家具")), CraftCatalog.get_dye_name(next_id)])


func _find_placed_item(instance_id: String) -> Dictionary:
	for item in placed_items:
		if item is Dictionary and str(item.get("instanceId", "")) == instance_id:
			return item
	return {}


## Cash actually paid for a placed item. Items placed before paidPrice stamping
## fall back to catalog price in v3 lifestyle, except keepsakes (pressed flower
## and flower-memory pieces) which were never bought and refund as materials.
func _placed_paid_price(bp: Dictionary) -> int:
	if bp.has("paidPrice"):
		return maxi(0, int(bp.get("paidPrice", 0)))
	if v3_lifestyle and game_mode != "free_build":
		if CraftCatalog.catalog_id(bp) != CraftCatalog.PRESSED_FLOWER and not bp.has("flowerMemory"):
			return CraftCatalog.get_item_price(bp)
	return 0


func _remove_placed_record(instance_id: String) -> Dictionary:
	for i in range(placed_items.size()):
		var item: Variant = placed_items[i]
		if item is Dictionary and str(item.get("instanceId", "")) == instance_id:
			var removed: Dictionary = item
			placed_items.remove_at(i)
			return removed
	return {}


func _handle_relocate_furniture() -> void:
	if _hands_busy():
		return
	var aimed_id := placement.get_aimed_placed_item_id()
	if aimed_id.is_empty():
		return
	if aimed_id.begins_with("shed_"):
		if commission.delivered():
			hud.show_toast("已交房的棚屋家具不能再改动")
			return
		var removed_shed := commission.remove_shed_item(aimed_id, false)
		if removed_shed.is_empty():
			return
		if commission.resolve_record_slot("", removed_shed).is_empty():
			_start_shed_extra_placement(str(removed_shed.get("catalogId", "")), removed_shed)
		else:
			_start_shed_placement(commission.resolve_record_slot("", removed_shed), removed_shed)
		return
	var removed := _remove_placed_record(aimed_id)
	if removed.is_empty():
		return
	placement.remove_placed_item(aimed_id)
	_relocating_item = removed
	_pending_placement_bp = removed.get("blueprint", {}).duplicate(true)
	audio.play_pickup()
	_start_furniture_placement(_pending_placement_bp, str(removed.get("dyeId", "")))


func _handle_dismantle_furniture() -> void:
	if _hands_busy():
		return
	var aimed_id := placement.get_aimed_placed_item_id()
	if aimed_id.is_empty():
		return
	if aimed_id.begins_with("shed_"):
		if commission.delivered():
			hud.show_toast("已交房的棚屋家具不能再拆回")
			return
		var removed_shed := commission.remove_shed_item(aimed_id)
		if removed_shed.is_empty():
			return
		var key := str(removed_shed.get("commissionItem", ""))
		var label := ""
		if key.is_empty():
			var dismantle_catalog_id := commission.resolve_record_catalog_id("", removed_shed)
			label = str(CraftCatalog.get_by_id(dismantle_catalog_id).get("name", ""))
			if label.is_empty():
				label = "家具"
		else:
			label = commission.slot_label(key)
		_push_placement_undo({
			"action": "dismantle",
			"is_shed": true,
			"item_key": key,
			"before_item": removed_shed.duplicate(true),
			"item_name": label,
		})
		audio.play_pickup()
		_persist_state()
		hud.show_toast("已收起棚屋家具%s" % label)
		return
	var removed := _remove_placed_record(aimed_id)
	if removed.is_empty():
		return
	placement.remove_placed_item(aimed_id)
	var bp: Dictionary = removed.get("blueprint", {})
	var v3_refund := 0
	var refunded_reqs: Array = []
	var refunded_flower_form := ""
	var paid_price := _placed_paid_price(bp)
	if paid_price > 0 and game_mode != "free_build":
		v3_refund = paid_price
		funds += v3_refund
		hud.update_funds(funds, true)
	else:
		if bp.has("flowerMemory"):
			refunded_flower_form = str(bp.get("flowerForm", ""))
			_keep_flower(refunded_flower_form, bp.flowerMemory)
		var reqs: Array = bp.get("quest", {}).get("requirements", [])
		for r in reqs:
			var mat_id := str(r.get("materialId", ""))
			var cnt := int(r.get("count", 0))
			if CraftApi.MATERIAL_IDS.has(mat_id) and cnt > 0:
				inventory[mat_id] = int(inventory.get(mat_id, 0)) + cnt
				refunded_reqs.append({"materialId": mat_id, "count": cnt})
	_push_placement_undo({
		"action": "dismantle",
		"is_shed": false,
		"before_item": removed.duplicate(true),
		"v3_refund": v3_refund,
		"refunded_reqs": refunded_reqs,
		"refunded_flower_form": refunded_flower_form,
	})
	if str(bp.get("id", "")).find("vinyl") != -1:
		audio.set_vinyl_playing(false)
	audio.play_pickup()
	_persist_state()
	_refresh_quest_and_inventory()
	if v3_refund > 0:
		hud.show_toast("已收起%s，退回 ¥%d" % [str(bp.get("name", "家具")), v3_refund])
	elif bp.get("catalogId") == CraftCatalog.PRESSED_FLOWER:
		hud.show_toast("画已收好，随时可以从图鉴再挂上")
	elif bp.has("flowerMemory"):
		hud.show_toast("野花和手记已收好，可从图鉴重新摆放")
	else:
		hud.show_toast("已拆解%s，材料已全额退还背包" % str(bp.get("name", "家具")))


func _on_start_clicked() -> void:
	player.movement_enabled = true
	player.set_pointer_locked(true)


func _on_showcase_clicked() -> void:
	if showcase_mode:
		exit_showcase_mode()
	else:
		enter_showcase_mode()


var _showcase_snapshot: Dictionary = {}
var _showcase_disabled_colliders: Array[CollisionShape3D] = []


func _toggle_world_colliders_for_showcase(disable: bool) -> void:
	if disable:
		_showcase_disabled_colliders.clear()
		for root_node: Node in [cabin, placement.placed_group if placement else null, mailbox]:
			if root_node == null:
				continue
			var stack: Array[Node] = [root_node]
			while not stack.is_empty():
				var cur: Node = stack.pop_back()
				if cur is CollisionShape3D:
					var cs := cur as CollisionShape3D
					if not cs.disabled:
						cs.disabled = true
						_showcase_disabled_colliders.append(cs)
				for child in cur.get_children():
					stack.append(child)
	else:
		for cs: CollisionShape3D in _showcase_disabled_colliders:
			if is_instance_valid(cs):
				cs.disabled = false
		_showcase_disabled_colliders.clear()


func enter_showcase_mode() -> void:
	if showcase_mode:
		return
	# Snapshot all main-game state BEFORE mutating anything so exit restores 100% cleanly
	_showcase_snapshot = {
		"biome_id": current_biome_id,
		"time_of_day": time_weather.time_of_day,
		"weather": time_weather.weather,
		"app_phase": app_phase,
		"cabin_visible": cabin.visible,
		"player_pos": player.global_position,
		"player_yaw": player.rotation.y,
	}
	showcase_mode = true
	if player.is_resting:
		player.exit_rest(false)
	if placement.is_active:
		placement.cancel(false)
	clear_placement_undo_history()
	if current_biome_id != "lakeside":
		_apply_biome("lakeside", false)
	var showcase_origin := Vector2(-1.8, 0.0)
	var ground_y := terrain.get_height_at(showcase_origin.x, showcase_origin.y)
	_toggle_world_colliders_for_showcase(true)
	cabin.visible = false
	if scavenge:
		scavenge.visible = false
	if mailbox:
		mailbox.visible = false
	if visitor_system:
		visitor_system.visible = false
	if story_relics:
		story_relics.visible = false
	if commission:
		commission.visible = false
	if placement and placement.placed_group:
		placement.placed_group.visible = false
	lakeside_showcase.global_position = Vector3(showcase_origin.x, ground_y, showcase_origin.y)
	lakeside_showcase.rotation.y = 0.0
	lakeside_showcase.activate()
	_set_showcase_reed_clearance(lakeside_showcase.global_position, true)
	time_weather.set_roof_collider_pos(lakeside_showcase.global_position + Vector3(-3.0, 0.0, 0.0), 0.0, Vector3(20.0, 7.0, 10.6))
	time_weather.time_of_day = 0.44
	time_weather.set_weather("clear")
	var pose := lakeside_showcase.get_spawn_pose()
	player.reset_pose(pose["pos"], float(pose["yaw"]), float(pose["pitch"]))
	player.camera.current = true
	app_phase = "playing"
	if hud.is_onboarding_open:
		hud.close_onboarding()
	hud.set_start_overlay_visible(false)
	hud.update_funds(0, false)
	hud.highlight_weather("clear")
	var btn := hud.find_child("ShowcaseBtn", true, false) as Button
	if btn:
		btn.text = "退出样板间"
	player.movement_enabled = true
	player.set_pointer_locked(true)
	hud.show_toast("样板间不影响存档。按 E 互动，T 切换昼夜，R 切换天气，P 拍照")


func exit_showcase_mode() -> void:
	if not showcase_mode:
		return
	if player.is_resting:
		player.exit_rest(false)
	if photo_mode:
		_set_photo_mode(false)
	_set_showcase_reed_clearance(lakeside_showcase.global_position, false)
	lakeside_showcase.deactivate()
	_toggle_world_colliders_for_showcase(false)
	showcase_mode = false
	var prev_biome := str(_showcase_snapshot.get("biome_id", current_biome_id))
	if prev_biome != current_biome_id:
		_apply_biome(prev_biome, false)
	time_weather.time_of_day = float(_showcase_snapshot.get("time_of_day", time_weather.time_of_day))
	var prev_weather := str(_showcase_snapshot.get("weather", time_weather.weather))
	if BiomeConfig.is_valid_weather(prev_weather):
		time_weather.set_weather(prev_weather)
		hud.highlight_weather(prev_weather)
	var prev_phase := str(_showcase_snapshot.get("app_phase", "playing"))
	app_phase = prev_phase
	cabin.visible = bool(_showcase_snapshot.get("cabin_visible", true))
	if scavenge:
		scavenge.visible = true
	if mailbox:
		mailbox.visible = true
	if visitor_system:
		visitor_system.visible = true
	if story_relics:
		story_relics.visible = true
	if placement and placement.placed_group:
		placement.placed_group.visible = true
	_sync_commission()
	hud.update_funds(funds, v3_lifestyle or funds > 0)
	var btn := hud.find_child("ShowcaseBtn", true, false) as Button
	if btn:
		btn.text = "湖景样板间"
	time_weather.set_roof_collider_pos(cabin.global_position, cabin_yaw)
	var prev_pos: Vector3 = _showcase_snapshot.get("player_pos", cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.35))
	var prev_yaw: float = float(_showcase_snapshot.get("player_yaw", 0.0))
	player.reset_pose(prev_pos, prev_yaw, -0.05)
	player.movement_enabled = false
	player.set_pointer_locked(false)
	_showcase_snapshot.clear()
	if prev_phase == "onboarding":
		_preview_camera.current = true
		_site_marker.visible = false
		hud.set_start_overlay_visible(false)
		hud.reopen_onboarding()
	elif prev_phase == "playing":
		hud.set_start_overlay_visible(true)
	else:
		hud.set_start_overlay_visible(false)
	hud.show_toast("已退出湖景样板间，主线存档未受影响")


func _deactivate_showcase_for_new_journey() -> void:
	if not showcase_mode:
		return
	if player.is_resting:
		player.exit_rest(false)
	_set_showcase_reed_clearance(lakeside_showcase.global_position, false)
	lakeside_showcase.deactivate()
	_toggle_world_colliders_for_showcase(false)
	showcase_mode = false
	_showcase_snapshot.clear()
	if placement and placement.placed_group:
		placement.placed_group.visible = true
	var btn := hud.find_child("ShowcaseBtn", true, false) as Button
	if btn:
		btn.text = "湖景样板间"


var _saved_reed_transforms: Dictionary = {}
var _saved_grass_transforms: Dictionary = {}


func _set_showcase_reed_clearance(center: Vector3, active: bool) -> void:
	if terrain == null:
		return
	var reeds := terrain.find_child("WaterfrontReeds", true, false) as MultiMeshInstance3D
	if reeds != null and reeds.multimesh != null:
		var mm := reeds.multimesh
		if active:
			_saved_reed_transforms.clear()
			for i in range(mm.instance_count):
				var xf := mm.get_instance_transform(i)
				var p := xf.origin
				if p.x >= center.x - 12.6 and p.x <= center.x + 6.5 and p.z >= center.z - 7.5 and p.z <= center.z + 4.4:
					_saved_reed_transforms[i] = xf
					mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -50.0, 0.0)))
		else:
			for i_key in _saved_reed_transforms.keys():
				var idx := int(i_key)
				if idx >= 0 and idx < mm.instance_count:
					mm.set_instance_transform(idx, _saved_reed_transforms[i_key])
			_saved_reed_transforms.clear()
	# Also clear tall ground grass tufts under the expanded L-shaped interior & bedroom wing
	var grass := terrain.find_child("MeadowGrass", true, false) as MultiMeshInstance3D
	if grass == null:
		for child in terrain.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := child as MultiMeshInstance3D
			if mmi != null and mmi != reeds and mmi.multimesh != null and mmi.multimesh.instance_count > 400:
				grass = mmi
				break
	if grass != null and grass.multimesh != null:
		var gmm := grass.multimesh
		if active:
			_saved_grass_transforms.clear()
			for i in range(gmm.instance_count):
				var xf := gmm.get_instance_transform(i)
				var p := xf.origin
				if p.x >= center.x - 12.4 and p.x <= center.x + 6.3 and p.z >= center.z - 7.3 and p.z <= center.z + 4.3:
					_saved_grass_transforms[i] = xf
					gmm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -50.0, 0.0)))
		else:
			for i_key in _saved_grass_transforms.keys():
				var idx := int(i_key)
				if idx >= 0 and idx < gmm.instance_count:
					gmm.set_instance_transform(idx, _saved_grass_transforms[i_key])
			_saved_grass_transforms.clear()


func _on_select_biome(biome_id: String) -> void:
	if _hands_busy():
		hud.highlight_biome(current_biome_id)
		return
	if not _shed_placement_key.is_empty():
		placement.cancel(true)
	var leaving_pier := biome_id != current_biome_id and commission.on_pier(player.global_position.x, player.global_position.z)
	_apply_biome(biome_id, true)
	if leaving_pier:
		player.reset_pose(cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.35), player.rotation.y)
	hud.show_toast("已到达%s" % current_biome["name"])


func _on_select_weather(weather: String) -> void:
	time_weather.set_weather(weather)
	_persist_state()
	_show_weather_switched_toast(weather)


func _on_select_festival(festival_id: String) -> void:
	_apply_festival(festival_id, true)
	if festival_id == "christmas":
		hud.show_toast("按 [Tab] 选圣诞装饰，夜里留意雪橇声")
	else:
		hud.show_toast("已关闭节日装饰")


func _apply_festival(festival_id: String, apply_preferred_weather: bool = false) -> void:
	current_festival_id = festival_id if FestivalSystem.is_valid_festival(festival_id) else "none"
	journey_profile["festival"] = current_festival_id
	if festival:
		festival.set_festival(current_festival_id)
		festival.sync_to_cabin(cabin.global_position, cabin.visible, cabin.stage)
	if hud:
		hud.highlight_festival(current_festival_id)
	if apply_preferred_weather and current_festival_id == "christmas":
		time_weather.set_weather("snow")
		if hud:
			hud.highlight_weather("snow")
	if app_phase == "playing":
		_persist_state()


func _on_santa_flyby_started() -> void:
	hud.show_chapter_banner("圣诞老人来了", "雪橇正飞过屋顶")


func _on_santa_gift_dropped(gift_count: int) -> void:
	hud.show_toast("门前有 %d 份礼物，记得再看看圣诞袜" % gift_count)


func _on_santa_gift_opened(reward: Dictionary) -> void:
	audio.play_gift_open()
	var mats: Array = reward.get("materials", [])
	var parts: PackedStringArray = []
	for m in mats:
		if m is Dictionary:
			var mid := str(m.get("materialId", "driftwood"))
			var cnt := int(m.get("count", 1))
			inventory[mid] = int(inventory.get(mid, 0)) + cnt
			parts.append("%s×%d" % [CraftApi.get_material_name(mid), cnt])
	journal_stats["santaGiftsOpened"] = int(journal_stats.get("santaGiftsOpened", 0)) + 1
	_persist_state()
	_refresh_quest_and_inventory()
	var msg := str(reward.get("message", "圣诞快乐"))
	hud.show_chapter_banner("拆开礼物，获得%s" % " + ".join(parts), msg)


func _on_snowman_interacted(message: String, bonus_mat: String) -> void:
	audio.play_christmas_chime()
	if not bonus_mat.is_empty():
		inventory[bonus_mat] = int(inventory.get(bonus_mat, 0)) + 1
		_persist_state()
		_refresh_quest_and_inventory()
		hud.show_toast("%s（获得 %s +1）" % [message, CraftApi.get_material_name(bonus_mat)])
	else:
		hud.show_toast(message)


func _on_expansion_wished(exp_id: String) -> void:
	if cabin.stage < 2:
		hud.show_toast("先盖好房子，再扩建庭院")
		return
	if cabin.is_expansion_built(exp_id) or not Cabin.EXPANSION_DEFS.has(exp_id):
		return
	var exp_name := str(Cabin.EXPANSION_DEFS[exp_id]["name"])
	if game_mode == "free_build":
		cabin.set_expansion_built(exp_id, true)
		active_expansion_id = ""
		audio.play_build()
		_persist_state()
		_refresh_quest_and_inventory()
		hud.close_wish()
		hud.show_toast("已免费建成%s" % exp_name)
		return
	active_house_style_wish = ""
	flower_wish = {}
	active_expansion_id = exp_id
	active_wish = {}
	_persist_state()
	_refresh_quest_and_inventory()
	hud.close_wish()
	hud.show_toast("备齐材料后回工作台建造%s" % exp_name)


func _furnish_nordic_room() -> void:
	if game_mode != "free_build" or cabin.house_style != "nordic_glass" or cabin.stage != 2:
		return
	if not placed_items.is_empty() or placement.is_active or not _relocating_item.is_empty():
		hud.show_toast("仅可在空屋里使用整套布置，已有摆设已保留")
		return
	var batch: Array[Dictionary] = []
	for spec: Array in [
		["cozy_sofa", -0.28, -1.85, 0.0], ["cc0_modern_armchair", 1.24, -1.82, -0.64],
		["olive_tree_pot", -1.83, -1.84, 0.0], ["modern_coffee_table", -0.12, -0.58, 0.0],
		["shaggy_rug", -0.1, -0.65, 0.0], ["cc0_potted_tall", -2.56, -1.97, 0.0],
		["modern_kitchen_island", 2.58, -0.32, -PI/2], ["coffee_bar", -2.76, 0.19, PI/2],
		["wood_chandelier", -0.16, -0.9, 0.0], ["floor_lamp", -2.48, -1.08, 0.0],
	]:
		var id: String = "cat_" + spec[0]
		var bp := CraftCatalog.get_by_id(id)
		if bp.is_empty():
			return
		bp["paidPrice"] = 0
		var height := Cabin.FLOOR_Y
		if bp.placement == "ceiling":
			height += Cabin.WALL_H - float(bp.boundingSize[1])
		elif spec[0] == "modern_coffee_table":
			height += 0.04
		var pos := cabin.to_global(Vector3(spec[1], height, spec[2]))
		batch.append({"instanceId": bp.id, "blueprint": bp,
			"rotationY": cabin.global_rotation.y + spec[3], "position": [pos.x, pos.y, pos.z]})
	for item in batch:
		placed_items.append(item)
		placement.spawn_placed_item(item)
	var local_player := cabin.to_local(player.global_position)
	if cabin.is_inside(player.global_position) and (local_player.z < 0.8 or absf(local_player.x) > 1.15):
		player.reset_pose(cabin.to_global(Vector3(0.0, Cabin.FLOOR_Y + 0.06, 1.8)), cabin.global_rotation.y, -0.32)
	hud.close_wish()
	audio.play_build()
	_persist_state()
	_refresh_quest_and_inventory()
	hud.show_toast("已布置客厅和厨房，靠近家具按 F 可单独移动")


func _on_house_style_selected(style_id: String) -> void:
	if not JourneyProfile.HOUSE_STYLE_DEFS.has(style_id):
		return
	if game_mode == "story" and not hud.story_completed and story_chapter < 1 and style_id != "classic_log":
		hud.show_toast("完成第一章后可换房型")
		return
	var s_name := str(JourneyProfile.HOUSE_STYLE_DEFS[style_id]["name"])
	if game_mode == "free_build":
		var was_camp := cabin.stage < 0
		var was_in_penthouse := cabin.is_in_penthouse(player.global_position)
		cabin.set_house_style(style_id)
		cabin.set_stage(2)
		cabin.visible = true
		if festival:
			festival.sync_to_cabin(cabin.global_position, cabin.visible, cabin.stage, cabin_yaw)
		time_weather.set_roof_collider_pos(cabin.global_position, cabin_yaw)
		if Cabin.is_highrise_style_id(style_id):
			player.reset_pose(cabin.get_penthouse_spawn_world_pos(), 0.0, -0.05)
		elif was_camp or was_in_penthouse:
			player.reset_pose(cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.08, 0.45), 0.0, -0.05)
		active_house_style_wish = ""
		audio.play_build()
		_sync_hud_journey_mode()
		_advance_tutorial(1)
		_advance_tutorial(2)
		_persist_state()
		_refresh_quest_and_inventory()
		hud.close_wish()
		hud.show_toast("已进入%s" % s_name if Cabin.is_highrise_style_id(style_id) else "已建成%s" % s_name)
		return
	flower_wish = {}
	active_house_style_wish = style_id
	active_expansion_id = ""
	active_wish = {}
	_persist_state()
	_refresh_quest_and_inventory()
	hud.close_wish()
	hud.show_toast("备齐材料后回工作台建造%s" % s_name)


func _on_catalog_item_selected(item_id: String) -> void:
	if _at_shed() and not commission.delivered():
		var shed_key := commission.item_key_for_catalog_id(item_id)
		if shed_key.is_empty():
			var extra_bp: Dictionary = CraftCatalog.get_by_id(item_id)
			if not extra_bp.is_empty() and str(extra_bp.get("placement", "")) == "floor":
				hud.close_wish()
				_start_shed_extra_placement(item_id)
				return
			hud.show_toast("棚屋只能摆地面的家具")
			return
		hud.close_wish()
		if commission.is_item_placed(shed_key):
			hud.show_toast("按 F 重摆%s" % commission.slot_label(shed_key))
			return
		_start_shed_placement(shed_key, {}, item_id)
		return
	var bp := CraftCatalog.get_by_id(item_id)
	if bp.is_empty():
		return
	if _starter_active and tutorial_active and not tutorial_done and _is_starter_recommended(item_id):
		_on_starter_item_selected(item_id)
		return
	if item_id == CraftCatalog.PRESSED_FLOWER:
		if game_mode == "free_build" or journal_stats.get("pressedFlower", false):
			hud.close_wish()
			_start_furniture_placement(bp)
			hud.show_toast("对准墙面挂上松林压花画")
		return
	if flower_wish.get("catalogId", "") == item_id:
		flower_wish = {}
		_persist_state()
		_refresh_quest_and_inventory()
		hud.close_wish()
		hud.show_toast("散步已暂停，采过的花会为你留着")
		return
	flower_wish = {}
	if bp.has("flowerForm") and game_mode == "story" and not v3_lifestyle:
		flower_wish = bp
		flower_wish["catalogId"] = item_id
		_persist_state()
		_refresh_quest_and_inventory()
		hud.close_wish()
		hud.show_toast(_flower_hint())
		return
	if game_mode == "free_build":
		active_house_style_wish = ""
		active_expansion_id = ""
		active_wish = {}
		hud.close_wish()
		_pending_placement_bp = bp.duplicate(true)
		audio.play_pickup()
		_start_furniture_placement(_pending_placement_bp)
		return
	if v3_lifestyle:
		var price := CraftCatalog.get_item_price(bp)
		if funds < price:
			hud.show_toast("余额不足，需要 ¥%d" % price)
			return
		funds -= price
		_pending_purchase_cost = price
		hud.update_funds(funds, true)
		active_house_style_wish = ""
		active_expansion_id = ""
		active_wish = {}
		hud.close_wish()
		_pending_placement_bp = bp.duplicate(true)
		audio.play_pickup()
		_start_furniture_placement(_pending_placement_bp)
		return
	active_house_style_wish = ""
	active_expansion_id = ""
	active_wish = bp
	_persist_state()
	_refresh_quest_and_inventory()
	hud.close_wish()
	hud.show_toast("备齐材料后回工作台制作%s" % str(bp.get("name", "家具")))


func _invite_cat_to_hearth() -> void:
	# Check the whole walking lane once per sitting, including both ends.
	var query := PhysicsShapeQueryParameters3D.new()
	var lane := BoxShape3D.new()
	query.shape = lane
	query.collision_mask = Cabin.LAYER_WORLD
	for item: Dictionary in placed_items:
		if not item.get("isLit", true) or CraftCatalog.catalog_id(item.blueprint) != "cat_stone_fireplace":
			continue
		var stove := placement.get_placed_node(item.instanceId)
		if not stove or not cabin.is_inside(stove.global_position):
			continue
		var floor_y := cabin.to_global(Vector3.UP * Cabin.FLOOR_Y).y
		if absf(stove.global_position.y - floor_y) > 0.1 or absf(_rocker.global_position.y - floor_y) > 0.1:
			continue
		for side: float in [1.0, -1.0]:
			var start := _rocker.to_global(Vector3(0.95 * side, 0.0, 0.0))
			var stove_side := -side if _rocker.global_basis.x.dot(stove.global_basis.x) < 0.0 else side
			var end := stove.to_global(Vector3(0.48 * stove_side, 0.0, 0.94))
			start.y = floor_y
			end.y = floor_y
			if not cabin.is_inside(start) or not cabin.is_inside(end) or start.distance_to(end) < 0.6:
				continue
			lane.size = Vector3(0.62, 0.62, start.distance_to(end) + 0.62)
			query.transform = Transform3D(Basis.looking_at(end - start), (start + end) * 0.5 + Vector3.UP * 0.34)
			if cabin.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				visitor_system.visit_hearth(start, end)
				return


func _on_rest_state_changed(resting: bool, label: String) -> void:
	if not resting:
		_rocker = null
	hud.set_rest_mode(resting, label)
	audio.play_sit_down(resting)
	if resting and game_mode == "free_build":
		_advance_tutorial(3)


func _sync_day_cycle() -> void:
	day_cycle.sync_state(time_weather.time_of_day, time_weather.day_count)
	light_network.reset_state()


func _on_day_phase_changed(phase: int, previous: int) -> void:
	if app_phase != "playing":
		return
	# v0.38-a: phase edge drives the night-hush duck immediately; the
	# per-frame call in _process keeps it correct across loads/sleeps.
	audio.set_night_mode(phase == DayCycle.Phase.NIGHT)
	if phase == DayCycle.Phase.DAY and previous == DayCycle.Phase.MORNING:
		if not v3_lifestyle:
			hud.show_toast("天亮了，可以出门找材料")
	elif phase == DayCycle.Phase.NIGHT:
		if m5_slice:
			_refresh_quest_and_inventory()
			return
		hud.show_toast("天黑了，有床就能按 [%s] 睡到天亮" % Keybindings.label("interact"))


func _on_dusk_warning() -> void:
	if app_phase != "playing":
		return
	hud.set_night_note("")
	hud.show_toast("快日落了")


func _on_night_ended(night_day: int) -> void:
	if m5_slice and not _slice_dawn and not _guiding_renovation():
		_play_walkie_talkie("laogu_offer")
		_slice_dawn = true
		_refresh_quest_and_inventory()
	var summary := light_network.settle_night(night_day)
	var night_lines: Array[String] = night_director.finalize_at_settlement(night_day) if night_director != null else []
	var note := str(summary.get("text", "")).trim_prefix("清晨结算：").trim_prefix("昨夜")
	if not night_lines.is_empty():
		note = "\n".join(PackedStringArray(night_lines))
	if player != null and player.is_resting:
		player.exit_rest(true)
	hud.set_night_note("昨夜：" + note, true)
	_maybe_play_laogu_move_in_radio(night_day)


func _maybe_play_laogu_move_in_radio(night_day: int) -> void:
	if app_phase != "playing" or game_mode != "story":
		return
	if commission == null or not commission.delivered():
		return
	if bool(night_flags.get("laogu_living_played", false)):
		return
	if int(night_flags.get("laogu_living_night", -1)) == night_day:
		return
	if m5_slice:
		# The window visit proves delivery even after midnight, when the
		# calendar day is already one ahead of the night being settled.
		if not _slice_seen_light:
			return
	elif night_day < commission.delivered_day():
		return
	night_flags["laogu_living_played"] = true
	night_flags["laogu_living_night"] = night_day
	_play_walkie_talkie("laogu_living")
	if m5_slice:
		_refresh_quest_and_inventory()
	_persist_state()


func _on_settlement_finished() -> void:
	if app_phase != "playing":
		return
	_refresh_quest_and_inventory()


func _try_sleep_in_bed(f_item: Dictionary) -> bool:
	if not day_cycle.can_sleep() or not _is_bed_furniture(f_item):
		return false
	var slept := day_cycle.sleep_until_morning(time_weather)
	if not slept:
		return false
	_persist_state()
	return true


func _is_bed_furniture(f_item: Dictionary) -> bool:
	var bp: Dictionary = f_item.get("blueprint", {})
	var cid := CraftCatalog.catalog_id(bp)
	if cid == "cat_pine_bed" or cid == "cat_attic_tatami_bed":
		return true
	var n := (str(bp.get("name", "")) + " " + cid).to_lower()
	return n.contains("床") or n.contains("bed")


func _is_sleepable_rest(f_item: Dictionary) -> bool:
	var bp: Dictionary = f_item.get("blueprint", {})
	var n := (str(bp.get("name", "")) + " " + CraftCatalog.catalog_id(bp)).to_lower()
	if not (n.contains("床") or n.contains("bed") or n.contains("躺椅") or n.contains("lounger")):
		return false
	return day_cycle.can_sleep()


func _is_water_blocked_for_player(x: float, z: float) -> bool:
	if showcase_mode and lakeside_showcase != null and lakeside_showcase.is_on_deck_or_interior(Vector3(x, LakesideShowcaseScript.FLOOR_Y, z)):
		return false
	if commission.on_pier(x, z):
		return false
	if cabin.is_in_penthouse(player.global_position):
		return false
	if cabin.is_on_deck(Vector3(x, Cabin.FLOOR_Y, z)):
		return false
	return terrain.is_water_blocked(x, z)


func _get_furniture_action_kind(f_item: Dictionary) -> String:
	var bp: Dictionary = f_item.get("blueprint", {})
	if bp.has("flowerForm"):
		return "flower"
	var f_name := str(bp.get("name", ""))
	var lower := (f_name + " " + str(bp.get("id", ""))).to_lower()
	if lower.contains("xmas_tree") or lower.contains("圣诞树"):
		return "xmas_tree"
	if lower.contains("xmas_stocking") or lower.contains("圣诞袜"):
		return "xmas_stocking"
	if lower.contains("xmas_snowglobe") or lower.contains("音乐球"):
		return "xmas_musicbox"
	if lower.contains("xmas_gingerbread") or lower.contains("姜饼"):
		return "xmas_feast"
	if bool(bp.get("growable", false)) or lower.contains("planter") or lower.contains("herb_box") or lower.contains("种植"):
		return "grow"
	if lower.contains("泡澡") or lower.contains("浴缸") or lower.contains("bathtub"):
		return "bathtub"
	if lower.contains("吉他") or lower.contains("guitar"):
		return "guitar"
	if not _get_furniture_rest_pose(f_name).is_empty():
		return "rest"
	if lower.contains("收音机") or lower.contains("radio"):
		return "radio"
	if lower.contains("唱片") or lower.contains("黑胶") or lower.contains("留声机") or lower.contains("gramophone") or lower.contains("vinyl"):
		return "vinyl"
	if lower.contains("咖啡") or lower.contains("暖茶") or lower.contains("茶席") or lower.contains("厨台") or lower.contains("coffee") or lower.contains("tea") or lower.contains("kitchen"):
		return "brew"
	if not _get_shield_tier(f_item).is_empty():
		return "shield"
	if lower.contains("壁炉") or lower.contains("fireplace"):
		return "fireplace"
	var ls: Variant = bp.get("lightSource", null)
	if ls is Dictionary and bool((ls as Dictionary).get("enabled", false)):
		return "light"
	return ""


static func _shield_tier_from_tags(tags_v: Variant) -> String:
	if tags_v is Dictionary:
		var tier: Variant = (tags_v as Dictionary).get("shield", null)
		if tier is String and LightNetwork.TIER_RANK.has(tier):
			return tier
	return ""


func _get_shield_tier(f_item: Dictionary) -> String:
	var bp: Dictionary = f_item.get("blueprint", {})
	var tier := _shield_tier_from_tags(bp.get("catalog_tags", null))
	if not tier.is_empty():
		return tier
	# Older saves may not carry catalog_tags; fall back to the catalog entry.
	var entry := CraftCatalog.get_by_id(CraftCatalog.catalog_id(bp))
	if entry.is_empty():
		return ""
	return _shield_tier_from_tags(entry.get("catalog_tags", null))


func _is_shield_furniture(f_item: Dictionary) -> bool:
	return not _get_shield_tier(f_item).is_empty()


func _placed_item_inside_cabin(f_item: Dictionary) -> bool:
	if cabin == null or not cabin.visible:
		return false
	var pos := Vector3.ZERO
	var node := placement.get_placed_node(str(f_item.get("instanceId", ""))) if placement != null else null
	if node != null:
		pos = node.global_position
	else:
		var pos_v: Variant = f_item.get("position", null)
		if pos_v is Array and (pos_v as Array).size() >= 3:
			pos = Vector3(float((pos_v as Array)[0]), float((pos_v as Array)[1]), float((pos_v as Array)[2]))
	return cabin.is_inside(pos)


## Unified physical-state query for the night_director (M2 card 3).
## Keys mirror night_events.json conditions: door_bolted, has_shield_furniture.
func get_night_physical_state() -> Dictionary:
	var shield_tier := "none"
	var has_shield := false
	var shielded := false
	for item_v: Variant in placed_items:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v
		var tier := _get_shield_tier(item)
		if tier.is_empty():
			continue
		has_shield = true
		if bool(item.get("shieldClosed", false)) and _placed_item_inside_cabin(item):
			shielded = true
			if int(LightNetwork.TIER_RANK.get(tier, 0)) > int(LightNetwork.TIER_RANK.get(shield_tier, 0)):
				shield_tier = tier
	var indoor_tier := "none"
	var outdoor_tier := "none"
	var lit_count := 0
	var powered := false
	if light_network != null:
		indoor_tier = light_network.indoor_tier
		outdoor_tier = light_network.outdoor_tier
		lit_count = light_network.total_lit_count
		powered = light_network.house_powered
	return {
		"door_open": cabin.door_open if cabin != null else false,
		"door_closed": not cabin.door_open if cabin != null else true,
		"door_bolted": cabin.door_bolted if cabin != null else false,
		"curtains_shielded": shielded,
		"shield_tier": shield_tier,
		"has_shield_furniture": has_shield,
		"interior_light_tier": indoor_tier,
		"interior_lights_off": indoor_tier == "none",
		"interior_lights_low": indoor_tier == "low",
		"interior_lights_at_most_low": indoor_tier == "none" or indoor_tier == "low",
		"outdoor_light_tier": outdoor_tier,
		"lit_count": lit_count,
		"house_powered": powered,
	}


func _find_indoor_radio_world_pos() -> Vector3:
	for item_v: Variant in placed_items:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v
		if _get_furniture_action_kind(item) != "radio":
			continue
		if not _placed_item_inside_cabin(item):
			continue
		var node: Node3D = placement.get_placed_node(str(item.get("instanceId", ""))) if placement != null else null
		if node != null:
			return node.global_position
		var pos_v: Variant = item.get("position", null)
		if pos_v is Array and (pos_v as Array).size() >= 3:
			return Vector3(float((pos_v as Array)[0]), float((pos_v as Array)[1]), float((pos_v as Array)[2]))
	return Vector3.INF


func _build_night_director_ctx() -> Dictionary:
	var phys := get_night_physical_state()
	var roof_unrepaired := repairs != null and repairs.visible and int(repairs.get_steps().get("fix_roof", 0)) < 3
	var precip := time_weather != null and (time_weather.weather == "rain" or time_weather.weather == "heavy_rain" or time_weather.weather == "snow")
	return {
		"is_night": day_cycle.is_night(),
		"slice_first_night": m5_slice and not _slice_dawn,
		"night_day": day_cycle.get_night_day(),
		"inside_cabin": cabin.visible and cabin.stage >= 1 and cabin.is_inside(player.global_position),
		"cabin_stage": cabin.stage,
		"is_penthouse": cabin.is_penthouse_style() or cabin.is_in_penthouse(player.global_position),
		"story_mode": game_mode == "story",
		"playing": app_phase == "playing",
		"curtains_shielded": bool(phys.get("curtains_shielded", false)),
		"has_shield_furniture": bool(phys.get("has_shield_furniture", false)),
		"door_bolted": bool(phys.get("door_bolted", false)),
		"interior_lights_off": bool(phys.get("interior_lights_off", false)),
		"house_powered": bool(phys.get("house_powered", false)),
		"roof_unrepaired": roof_unrepaired,
		"is_precip_weather": precip,
		"placed_radio_pos": _find_indoor_radio_world_pos(),
		"player_position": player.global_position,
		"player_velocity": player.velocity,
		"player_forward": -player.camera.global_basis.z,
		"flashlight_active": player.is_flashlight_active(),
		"cat_adopted": visitor_system != null and visitor_system.is_cat_adopted(),
	}


func _on_night_event_warning(event_id: String, direction: String) -> void:
	# Pure behavioral warning only: no popup, no subtitle, no toast.
	if visitor_system != null:
		visitor_system.trigger_night_warning(event_id, direction)


func _on_night_event_warning_cleared() -> void:
	if visitor_system != null:
		visitor_system.clear_night_warning()


func _on_night_event_resolved(event_id: String, trigger: String, _result: Dictionary) -> void:
	if m5_slice and not _slice_dawn and event_id == "knock_01":
		_slice_knock_over = true
		_refresh_quest_and_inventory()
	if event_id == "radio_static" and trigger == "radio_listen":
		var clues_v: Variant = journal_stats.get("clues", null)
		var clues: Array = clues_v if clues_v is Array else []
		if not clues.has("clue_night_callsign"):
			clues.append("clue_night_callsign")
			journal_stats["clues"] = clues
	_persist_state()
	if event_id == "knock_01" and trigger == "door_open":
		hud.show_toast("门外只有一袋灯油")
	elif event_id == "radio_static" and trigger == "radio_listen":
		hud.show_toast("断断续续的呼号已记入手记")


func _get_furniture_rest_pose(item_name: String) -> String:
	var n := item_name.to_lower()
	if n.contains("摇椅") or n.contains("吊篮") or n.contains("rocking") or n.contains("hanging"):
		return "rock"
	if n.contains("躺椅") or n.contains("lounger") or n.contains("床") or n.contains("bed") or n.contains("地毯") or n.contains("rug"):
		return "lie"
	if n.contains("椅") or n.contains("凳") or n.contains("沙发") or n.contains("蒲团") or n.contains("野餐") or n.contains("chair") or n.contains("sofa") or n.contains("stool") or n.contains("bench"):
		return "sit"
	return ""


func _on_wish_closed() -> void:
	player.movement_enabled = true
	hud.set_start_overlay_visible(false)
	player.set_pointer_locked(true)
	_sync_starter_guide()


func _apply_biome(biome_id: String, reset_weather_to_default: bool = true) -> void:
	clear_placement_undo_history()
	current_biome_id = biome_id
	current_biome = BiomeConfig.get_biome(biome_id)
	terrain.set_biome(current_biome)
	var camp_y := terrain.get_height_at(camp_center.x, camp_center.y)
	cabin.global_position = Vector3(camp_center.x, camp_y, camp_center.y)
	cabin.rotation.y = cabin_yaw
	cabin.set_roof_snow(bool(current_biome.get("has_roof_snow", false)))
	if festival:
		festival.sync_to_cabin(cabin.global_position, cabin.visible, cabin.stage, cabin_yaw)
	if mailbox:
		mailbox.sync_to_cabin(cabin.global_position, cabin.visible, cabin_yaw, terrain)
	if story_relics:
		story_relics.rebuild(terrain, current_biome, camp_center, cabin_yaw, journal_stats)
	if visitor_system:
		visitor_system.set_context(current_biome_id, game_mode == "story")
		visitor_system.sync_to_cabin(cabin.global_position, cabin.visible, cabin_yaw, terrain)
	if not radio_channel_id.is_empty():
		_stop_radio()
	_sync_reboot_cleaning_to_cabin(true)
	time_weather.set_roof_collider_pos(cabin.global_position, cabin_yaw)
	scavenge.rebuild(terrain, current_biome, camp_center)
	if footprints:
		footprints.clear_all()
	if fishing:
		fishing.cancel()
	if festival:
		festival.clear_gifts()
		festival.stocking_gift_ready = false
	time_weather.set_biome(current_biome, reset_weather_to_default)
	_sync_commission()
	hud.highlight_biome(biome_id)
	hud.highlight_weather(time_weather.weather)
	if app_phase == "playing":
		var visited: Array = journal_stats.get("visitedBiomes", [])
		if not visited.has(biome_id):
			visited.append(biome_id)
			journal_stats["visitedBiomes"] = visited
		_persist_state()
	_refresh_quest_and_inventory()


func _has_requirements(reqs: Array) -> bool:
	for r in reqs:
		var mat_id := str(r.get("materialId", ""))
		var needed := int(r.get("count", 1))
		if int(inventory.get(mat_id, 0)) < needed:
			return false
	return true


func _consume_requirements(reqs: Array) -> void:
	for r in reqs:
		var mat_id := str(r.get("materialId", ""))
		var needed := int(r.get("count", 1))
		inventory[mat_id] = maxi(0, int(inventory.get(mat_id, 0)) - needed)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _compass_dir(from_pos: Vector3, to_pos: Vector3) -> String:
	var dx := to_pos.x - from_pos.x
	var dz := to_pos.z - from_pos.z
	if absf(dx) < 0.001 and absf(dz) < 0.001:
		return "脚下"
	# North is -Z (toward the lake), south is +Z.
	var ang := atan2(dx, -dz)
	var idx := int(round(ang / (PI * 0.25))) % 8
	if idx < 0:
		idx += 8
	var dirs: Array[String] = ["正北", "东北", "正东", "东南", "正南", "西南", "正西", "西北"]
	return dirs[idx] + "方向"


func _scavenge_target_for_material(mat_id: String) -> Dictionary:
	if scavenge == null or player == null:
		return {}
	var p := player.global_position
	var best: Dictionary = {}
	var best_d := 1.0e9
	for node: Dictionary in scavenge.nodes:
		if not scavenge.is_node_available(node):
			continue
		var drops: Array = node.get("drops", [])
		if not drops.has(mat_id):
			continue
		var np: Vector3 = node["position"]
		var d := _flat_dist(p, np)
		if d < best_d:
			best_d = d
			best = node
	return best


func _resolve_order_target_node(order: Dictionary) -> Dictionary:
	if scavenge == null:
		return {}
	var target_id := str(order.get("targetNodeId", ""))
	if target_id.is_empty():
		return {}
	if target_id == "biome_landmark":
		target_id = scavenge.get_biome_landmark_id()
	return scavenge.get_node_by_id(target_id)


func _order_target_hint(order: Dictionary) -> String:
	var node := _resolve_order_target_node(order)
	if node.is_empty() or player == null:
		return ""
	var np: Vector3 = node["position"]
	var state := "待拆解" if scavenge.is_node_available(node) else "今日已拾完，明日刷新"
	return "%s，约 %d 米（%s，%s）" % [str(node["name"]), int(_flat_dist(player.global_position, np)), _compass_dir(player.global_position, np), state]


func _material_hint(mat_id: String, fallback: String) -> String:
	var node := _scavenge_target_for_material(mat_id)
	if not node.is_empty():
		var np: Vector3 = node["position"]
		return "%s，约 %d 米" % [str(node["name"]), int(_flat_dist(player.global_position, np))]
	return fallback


func _update_guide_hint() -> void:
	if hud == null or scavenge == null or player == null:
		return
	if _guiding_renovation():
		var renov_hint := _renovation_guide_hint()
		if not renov_hint.is_empty():
			hud.update_guide_hint(renov_hint)
			return
	if _guiding_renovation() or app_phase != "playing" or not scavenge.visible or photo_mode or hud.is_wish_open or hud.is_mailbox_open or hud.is_backpack_open or hud.is_help_open or hud.is_reading_open or hud.is_radio_open or hud.is_visitor_open:
		hud.update_guide_hint("")
		return
	if not flower_wish.is_empty():
		var hint := "打开图鉴可暂停散步"
		var p := player.global_position
		if scavenge.wildflowers and scavenge.wildflowers.visible:
			var pos := scavenge.wildflowers.global_position
			hint = "松林倒木，%d 米（%s）" % [roundi(_flat_dist(p, pos)), _compass_dir(p, pos)]
		elif not _flower_sample().is_empty():
			var bench := cabin.get_workbench_world_pos_for(p)
			hint = "工作台，%d 米（%s）" % [roundi(_flat_dist(p, bench)), _compass_dir(p, bench)]
		hud.update_guide_hint(hint)
		return
	if mailbox:
		var mstatus := mailbox.get_order_status(journal_stats)
		if mstatus.get("letter", false):
			hud.update_guide_hint("去门前信箱取阿远的压花画图纸")
			return
		if bool(mstatus.get("ready", false)):
			hud.update_guide_hint("去门前信箱领取回礼")
			return
		var order: Dictionary = mstatus.get("order", {})
		var target_node := _resolve_order_target_node(order)
		if not target_node.is_empty():
			var p := player.global_position
			var np: Vector3 = target_node["position"]
			if scavenge.is_node_available(target_node):
				hud.update_guide_hint("去%s，约 %d 米（%s）" % [str(target_node["name"]), int(_flat_dist(p, np)), _compass_dir(p, np)])
			else:
				hud.update_guide_hint("%s今天已搜完，明天再来" % str(target_node["name"]))
			return
	var missing_mat := ""
	for r_v in _active_requirements:
		if not (r_v is Dictionary):
			continue
		var req: Dictionary = r_v
		if int(req.get("current", 0)) < int(req.get("required", 1)):
			missing_mat = str(req.get("materialId", ""))
			break
	if missing_mat.is_empty():
		if not _active_requirements.is_empty():
			hud.update_guide_hint("材料齐了，回木屋工作台制作")
		else:
			var clue_node := _night_clue_node()
			if not clue_node.is_empty() and scavenge.is_node_available(clue_node):
				var pc := player.global_position
				var npc: Vector3 = clue_node["position"]
				hud.update_guide_hint("纸条提到的%s，约 %d 米（%s）" % [str(clue_node["name"]), int(_flat_dist(pc, npc)), _compass_dir(pc, npc)])
			else:
				hud.update_guide_hint("")
		return
	var node := _scavenge_target_for_material(missing_mat)
	if node.is_empty():
		hud.update_guide_hint("%s今天已搜完，明天再来" % CraftApi.get_material_name(missing_mat))
		return
	var p2 := player.global_position
	var np2: Vector3 = node["position"]
	hud.update_guide_hint("%s%s，约 %d 米（%s）" % [str(node.get("action_verb", "采集")), str(node["name"]), int(_flat_dist(p2, np2)), _compass_dir(p2, np2)])


func _refresh_quest_and_inventory() -> void:
	hud.update_inventory(inventory)

	var is_stream: bool = current_biome.get("water_mode", "lake") == "stream"
	var glass_hint := "江畔旧渡栈或老巷旧窗料堆" if current_biome_id == "rainy_rooftop" else ("溪畔旧木棚" if is_stream else "湖边废弃船屋")
	var chapters := JourneyProfile.get_story_chapters(journey_profile, current_biome)
	hud.pressed_flower_available = game_mode == "free_build" or journal_stats.get("pressedFlower", false)
	hud.tracked_flower_id = flower_wish.get("catalogId", "")
	if m5_slice:
		chapters.clear()
		if _guiding_renovation():
			hud.update_story_journal([{"title": "点亮木屋", "flavor": "修好木屋后去电闸旁拍照"}], 0)
		else:
			hud.update_story_journal([_slice_card()], 0)
	elif v3_lifestyle:
		hud.shop_mode = true
		hud.update_funds(funds, true)
		chapters.clear()
		if _guiding_renovation():
			hud.update_story_journal([{"title": "收拾湖畔小屋", "flavor": "清走垃圾、擦净污渍、修补漏点并合上电闸"}], 0)
		else:
			hud.update_story_journal([_v3_card()], 0)
	else:
		hud.update_story_journal(chapters, story_chapter)

	if scavenge.wildflowers:
		scavenge.wildflowers.visible = not flower_wish.is_empty() and _flower_sample().is_empty() and int(journal_stats.get("flowerDay", -1)) != time_weather.day_count
	var side_wish: bool = cabin.stage >= 2 and not active_wish.is_empty() and story_chapter < chapters.size() \
		and CraftCatalog.catalog_id(active_wish) != chapters[story_chapter].get("itemId", "")
	var view := {}
	if not flower_wish.is_empty():
		view = {"label": "湖畔散步", "title": flower_wish.name, "flavor": _flower_hint(),
			"requirements": [], "footerNote": "靠近后按 [%s] 互动" % Keybindings.label("interact")}
	elif not active_house_style_wish.is_empty() and JourneyProfile.HOUSE_STYLE_DEFS.has(active_house_style_wish):
		var sdef: Dictionary = JourneyProfile.HOUSE_STYLE_DEFS[active_house_style_wish]
		var s_reqs: Array = sdef.get("requirements", [])
		var ready := _has_requirements(s_reqs)
		var req_list: Array = []
		for r in s_reqs:
			req_list.append({
				"materialId": r["materialId"],
				"required": int(r["count"]),
				"current": int(inventory.get(r["materialId"], 0)),
				"hint": _material_hint(str(r["materialId"]), glass_hint if r["materialId"] == "salvaged_glass" else str(r.get("locationHint", ""))),
			})
		view = {
			"label": "房屋蓝图建造",
			"title": "建造%s" % str(sdef.get("name", "小屋")),
			"flavor": str(sdef.get("description", "")),
			"requirements": req_list,
			"footerNote": "回工作台按 [%s] 建房" % Keybindings.label("interact") if ready else "按 [Tab] 换房型",
		}
	elif not active_wish.is_empty() and not str(active_wish.get("festival", "")).is_empty():
		var fquest: Dictionary = active_wish.get("quest", {})
		var freqs: Array = fquest.get("requirements", [])
		var fready := _has_requirements(freqs)
		var freq_list: Array = []
		for r in freqs:
			freq_list.append({
				"materialId": r["materialId"],
				"required": int(r["count"]),
				"current": int(inventory.get(r["materialId"], 0)),
				"hint": _material_hint(str(r.get("materialId", "")), str(r.get("locationHint", ""))),
			})
		view = {
			"label": "圣诞限定装扮任务",
			"title": "%s：%s" % [fquest.get("title", "节日造物"), active_wish.get("name", "节日装饰")],
			"flavor": str(fquest.get("flavorText", "")),
			"requirements": freq_list,
			"footerNote": "回工作台按 [%s] 制作" % Keybindings.label("interact") if fready else "按 [Tab] 可随时切换其他圣诞限定造物",
		}
	elif game_mode == "story" and story_chapter < chapters.size() and not side_wish:
		var ch: Dictionary = chapters[story_chapter]
		var ch_kind := str(ch.get("kind", ""))
		if ch_kind == "cabin_stage_1" or ch_kind == "cabin_stage_2":
			var ch_reqs: Array = ch.get("requirements", [])
			var ready := _has_requirements(ch_reqs)
			var req_list: Array = []
			for r in ch_reqs:
				req_list.append({
					"materialId": r["materialId"],
					"required": int(r["count"]),
					"current": int(inventory.get(r["materialId"], 0)),
					"hint": _material_hint(str(r.get("materialId", "")), str(r.get("locationHint", ""))),
				})
			view = {
				"label": str(ch["label"]),
				"title": str(ch["title"]),
				"flavor": str(ch["flavor"]),
				"requirements": req_list,
				"footerNote": "回工作台按 [%s] 建造" % Keybindings.label("interact") if ready else "按 [B] 查看材料来源",
			}
		elif ch_kind == "craft_item" and not active_wish.is_empty():
			var reqs: Array = active_wish.get("quest", {}).get("requirements", [])
			var ready := _has_requirements(reqs)
			var req_list: Array = []
			for r in reqs:
				req_list.append({
					"materialId": r["materialId"],
					"required": int(r["count"]),
					"current": int(inventory.get(r["materialId"], 0)),
					"hint": _material_hint(str(r.get("materialId", "")), str(r.get("locationHint", ""))),
				})
			view = {
				"label": str(ch["label"]),
				"title": str(ch["title"]),
				"flavor": str(ch["flavor"]),
				"requirements": req_list,
				"footerNote": "回工作台按 [%s] 制作" % Keybindings.label("interact") if ready else "集齐材料，回工作台制作",
			}
		elif ch_kind == "build_expansion" and Cabin.EXPANSION_DEFS.has(active_expansion_id):
			var exp_def: Dictionary = Cabin.EXPANSION_DEFS[active_expansion_id]
			var exp_reqs: Array = exp_def.get("requirements", [])
			var ready := _has_requirements(exp_reqs)
			var req_list: Array = []
			for r in exp_reqs:
				req_list.append({
					"materialId": r["materialId"],
					"required": int(r["count"]),
					"current": int(inventory.get(r["materialId"], 0)),
					"hint": _material_hint(str(r.get("materialId", "")), str(r.get("locationHint", ""))),
				})
			view = {
				"label": str(ch["label"]),
				"title": str(ch["title"]),
				"flavor": str(ch["flavor"]),
				"requirements": req_list,
				"footerNote": "回工作台按 [%s] 扩建" % Keybindings.label("interact") if ready else "完工后解锁全部图鉴",
			}
	elif not active_expansion_id.is_empty() and Cabin.EXPANSION_DEFS.has(active_expansion_id):
		var exp_def: Dictionary = Cabin.EXPANSION_DEFS[active_expansion_id]
		var exp_reqs: Array = exp_def.get("requirements", [])
		var ready := _has_requirements(exp_reqs)
		var req_list: Array = []
		for r in exp_reqs:
			req_list.append({
				"materialId": r["materialId"],
				"required": int(r["count"]),
				"current": int(inventory.get(r["materialId"], 0)),
				"hint": _material_hint(str(r.get("materialId", "")), str(r.get("locationHint", ""))),
			})
		view = {
			"label": "外观套件建造",
			"title": "扩建%s" % str(exp_def.get("name", "")),
			"flavor": str(exp_def.get("description", "")),
			"requirements": req_list,
			"footerNote": "回工作台按 [%s] 建造" % Keybindings.label("interact") if ready else "按 [Tab] 可在图鉴中切换其他方案",
		}
	elif not active_wish.is_empty():
		var quest: Dictionary = active_wish.get("quest", {})
		var reqs: Array = quest.get("requirements", [])
		var ready := _has_requirements(reqs)
		var req_list: Array = []
		for r in reqs:
			req_list.append({
				"materialId": r["materialId"],
				"required": int(r["count"]),
				"current": int(inventory.get(r["materialId"], 0)),
				"hint": _material_hint(str(r.get("materialId", "")), str(r.get("locationHint", ""))),
			})
		view = {
			"label": "手作造物任务",
			"title": "%s：%s" % [quest.get("title", "手作蓝图"), active_wish.get("name", "家具")],
			"flavor": str(quest.get("flavorText", "")),
			"requirements": req_list,
			"footerNote": "回工作台按 [%s] 制作" % Keybindings.label("interact") if ready else ("摆好后继续主线" if side_wish and game_mode == "story" else "按 [Tab] 可更换图鉴"),
		}
	elif game_mode == "free_build":
		if cabin.stage < 0:
			view = {
				"label": "装修模式",
				"title": "在%s自由搭建" % current_biome["name"],
				"flavor": "按 Tab 选房子或家具，无需材料",
				"requirements": [],
				"footerNote": "按 F 移动家具，按 X 拆除",
			}
		else:
			view = {
				"label": "装修模式",
				"title": "随心装修你的家",
				"flavor": "按 Tab 选家具、建房或扩建庭院，无需材料",
				"requirements": [],
				"footerNote": "已摆放 %d 件家具" % placed_items.size(),
			}
	else:
		view = {
			"label": "主线已完成",
			"title": "%s的新家" % current_biome["name"],
			"flavor": "图鉴已全部解锁，可在暂停菜单重新开始",
			"requirements": [],
			"footerNote": "已摆放 %d 件家具，按 Tab 打开图鉴" % placed_items.size(),
		}

	_active_requirements = view.get("requirements", [])
	if _guiding_renovation():
		_active_requirements = []
		_update_renovation_card(true)
	elif v3_lifestyle:
		_active_requirements = []
		hud.update_quest(_v3_card())
	elif m5_slice and active_wish.is_empty() and flower_wish.is_empty() and active_house_style_wish.is_empty() and active_expansion_id.is_empty():
		_active_requirements = []
		hud.update_quest(_slice_card())
	else:
		hud.update_quest(view)
	hud.update_expansions_ui(cabin.expansions, cabin.stage)
	_evaluate_and_sync_journal()


func _evaluate_and_sync_journal() -> void:
	if journal_stats.is_empty():
		journal_stats = CozyJournal.create_default_stats()
	var visited: Array = journal_stats.get("visitedBiomes", [])
	if app_phase == "playing" and not visited.has(current_biome_id):
		visited.append(current_biome_id)
		journal_stats["visitedBiomes"] = visited

	var newly := CozyJournal.evaluate_milestones(placed_items, cabin.expansions, cabin.stage, journal_stats)
	if not newly.is_empty():
		for ms: Dictionary in newly:
			var r_mat := str(ms.get("rewardMat", "driftwood"))
			var r_cnt := int(ms.get("rewardCount", 2))
			inventory[r_mat] = int(inventory.get(r_mat, 0)) + r_cnt
		var first_ms: Dictionary = newly[0]
		hud.update_inventory(inventory)
		hud.show_chapter_banner(
			str(first_ms["title"]),
			"奖励已放进背包" if first_ms.id == "ms_first_craft" else "%s，奖励已放进背包" % str(first_ms["desc"])
		)
		audio.play_build()
		_persist_state()

	var summary := CozyJournal.compute_cozy_summary(placed_items, cabin.expansions, cabin.stage, journal_stats)
	hud.update_cozy_journal(summary, journal_stats, placed_items)


func _on_fish_bite_started() -> void:
	audio.play_fishing_splash(true)
	hud.show_toast("鱼咬钩了，按 [%s] 提竿" % Keybindings.label("interact"))


func _on_fish_caught(fish_def: Dictionary) -> void:
	audio.play_pickup()
	_today_catches += 1
	var fid := str(fish_def.get("id", ""))
	var fname := str(fish_def.get("name", "溪鱼"))
	var rarity := str(fish_def.get("rarity", "常见"))
	var bonus_mat := str(fish_def.get("bonusMat", "driftwood"))
	inventory[bonus_mat] = int(inventory.get(bonus_mat, 0)) + 1

	journal_stats["totalCatches"] = int(journal_stats.get("totalCatches", 0)) + 1
	var caught: Array = journal_stats.get("caughtFish", [])
	var is_new := not caught.has(fid)
	if is_new:
		caught.append(fid)
		journal_stats["caughtFish"] = caught

	_persist_state()
	_refresh_quest_and_inventory()
	var tag := "新发现：" if is_new else ""
	hud.show_toast("%s钓到[%s] %s，获得%s ×1" % [tag, rarity, fname, CraftApi.get_material_name(bonus_mat)])


func _on_fishing_cancelled(reason: String) -> void:
	if not reason.is_empty():
		hud.show_toast(reason)


func _set_photo_mode(active: bool) -> void:
	photo_mode = active
	if active and fishing and fishing.is_fishing:
		fishing.cancel()
	hud.set_photo_mode(active)
	if not active:
		hud.show_toast("已退出纯净摄影模式")


func _capture_photo() -> void:
	hud.set_photo_banner_hidden_for_capture(true)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	hud.set_photo_banner_hidden_for_capture(false)
	var dir_path := "user://screenshots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var ts := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var file_path := "%s/lakeside_%s.png" % [dir_path, ts]
	var err := img.save_png(file_path)
	audio.play_camera_shutter()
	if err == OK:
		journal_stats["photosTaken"] = int(journal_stats.get("photosTaken", 0)) + 1
		_persist_state()
		_evaluate_and_sync_journal()
		hud.show_toast("照片已保存至 %s" % ProjectSettings.globalize_path(file_path))
	else:
		hud.show_toast("截图保存失败（错误码 %d）" % err)


func _persist_state() -> void:
	if app_phase == "onboarding" or _save_store.write_blocked or showcase_mode:
		return
	# Moving a piece is a preview until confirmed. Keep its last committed pose.
	var furniture := placed_items
	if not _relocating_item.is_empty():
		furniture = placed_items.duplicate()
		furniture.append(_relocating_item)
	var commissions_payload := commissions_state
	if not _relocating_shed_item.is_empty() and commissions_state.get(commission.ID) is Dictionary:
		var rel_key := str(_relocating_shed_item.get("commissionItem", ""))
		if rel_key.is_empty():
			rel_key = commission.resolve_record_slot("", _relocating_shed_item)
		if rel_key.is_empty():
			rel_key = str(_relocating_shed_item.get("instanceId", ""))
		if not rel_key.is_empty():
			commissions_payload = commissions_state.duplicate(true)
			var cid_entry: Dictionary = commissions_payload[commission.ID]
			if cid_entry.get("shed") is Dictionary and (cid_entry["shed"] as Dictionary).get("placed") is Dictionary:
				(cid_entry["shed"]["placed"] as Dictionary)[rel_key] = _relocating_shed_item.duplicate(true)
	var data := {
		"version": SaveStore.CURRENT_VERSION,
		"properties": properties,
		"commissions": commissions_payload,
		"active_buffs": active_buffs,
		"horizon_lights": horizon_lights,
		"night_flags": night_flags,
		"tool_tiers": tool_tiers,
		"funds": funds + _pending_purchase_cost,
		"v3Lifestyle": v3_lifestyle,
		"phoneMessages": phone_messages,
		"gameMode": game_mode,
		"journeyProfile": journey_profile,
		"storyChapter": story_chapter,
		"campCenter": [camp_center.x, camp_center.y],
		"campPlaced": camp_placed,
		"cabinYaw": cabin_yaw,
		"houseStyle": cabin.house_style,
		"activeHouseStyleWish": active_house_style_wish,
		"biomeId": current_biome_id,
		"festivalId": current_festival_id,
		"graphicsQuality": graphics_quality,
		"tutorialDone": tutorial_done,
		"tutorialActive": tutorial_active,
		"tutorialStep": tutorial_step,
		"starterActive": _starter_active,
		"comfort": {"motion": comfort_motion, "sensitivity": comfort_sensitivity, "invertY": comfort_invert_y, "showHands": comfort_show_hands},
		"keybinds": Keybindings.to_dict(),
		"weather": time_weather.weather,
		"cabinStage": cabin.stage,
		"doorOpen": cabin.door_open,
		"doorBolted": cabin.door_bolted,
		"campfireLit": cabin.campfire_lit,
		"expansions": cabin.expansions,
		"activeExpansionId": active_expansion_id,
		"inventory": inventory,
		"activeWish": active_wish if not active_wish.is_empty() else null,
		"placedItems": furniture,
		"myWishes": my_wishes,
		"wallSurface": cabin.wall_surface_style,
		"floorSurface": cabin.floor_surface_style,
		"journalStats": journal_stats,
		"equippedTool": equipped_tool,
		"mailbox": mailbox.serialize() if mailbox else {},
		"timeOfDay": time_weather.time_of_day,
		"dayCount": time_weather.day_count,
		"flowerWish": flower_wish.get("catalogId", ""),
		"isRaining": time_weather.weather == "rain" or time_weather.weather == "heavy_rain",
	}
	var status := _save_store.save(data)
	if status != OK and not _save_failed:
		push_warning("Save failed (%s)" % error_string(status))
		hud.show_toast.call_deferred("未能保存小屋进度，请检查磁盘空间和存档权限")
	_save_failed = status != OK


func _load_save_data() -> Dictionary:
	return _save_store.load_state()


func _sync_reboot_cleaning_to_cabin(rebuild: bool = false) -> void:
	if cleaning_decal == null or props_carry == null or cabin == null:
		return
	if rebuild or cleaning_decal.total <= 0:
		# Repairs, power and photos belong to the same scene as the debris.
		if condition != null:
			for old in [condition, repairs, paint]:
				old.hide()
				old.queue_free()
		condition = HouseCondition.new()
		repairs = RepairSpots.new()
		paint = PaintStrips.new()
		cabin.add_child(repairs)
		repairs.build_for_cabin()
		cabin.add_child(condition)
		condition.build(repairs)
		condition.stage_changed.connect(_on_house_stage)
		cabin.add_child(paint)
		paint.build_for_cabin()
		cleaning_decal.build_for_cabin()
		props_carry.build_for_cabin()
	repairs.visible = _renovation_available()
	paint.visible = repairs.visible
	condition.visible = repairs.visible
	cleaning_decal.set_active(cabin.visible and cabin.stage >= 0 and not cabin.is_penthouse_style() and _is_reboot_cabin_context())
	props_carry.visible = cabin.visible and cabin.stage >= 0 and not cabin.is_penthouse_style() and _is_reboot_cabin_context()
	if condition != null and repairs != null and paint != null:
		condition.refresh(props_carry.get_remaining_count(), cleaning_decal.get_ratio(), repairs.spots, paint.finished.size())


func _is_reboot_cabin_context() -> bool:
	return game_mode == "story" and current_biome_id == "lakeside" and cabin.house_style == "classic_log" and not cabin.is_penthouse_style()


func _handle_primary_click() -> void:
	if _hands_busy():
		return
	var view_forward := -player.camera.global_basis.z
	var near_node := scavenge.get_nearest_interactable(player.global_position, view_forward, true)
	if not near_node.is_empty():
		_handle_scavenge_hit(near_node)
		return
	var wild := terrain.get_nearest_harvestable_resource(player.global_position, view_forward)
	if not wild.is_empty():
		_handle_wild_harvest_hit(wild)
		return
	if equipped_tool != "none" and equipped_tool != "flashlight" and equipped_tool != "mop":
		player.trigger_tool_swing()


func _mop_aim_hint() -> Dictionary:
	if cleaning_decal == null or props_carry == null:
		return {}
	var at_shed := _at_shed()
	var clean_sys: CleaningDecal = commission.shed_cleaning if at_shed else cleaning_decal
	if clean_sys == null:
		return {}
	if not _is_reboot_cabin_context() or cabin.stage < 0 or not player.is_pointer_locked:
		return {}
	var origin := player.camera.global_position
	var forward := -player.camera.global_basis.z
	var idx := clean_sys.find_aimed_spot(origin, forward)
	var pct := int(round(clean_sys.get_ratio() * 100.0))
	var remaining := clean_sys.count_remaining()
	if equipped_tool == "mop":
		if idx >= 0:
			var spot: Dictionary = clean_sys.spots[idx]
			var need := float(spot["need"])
			var prog := clampf(float(spot["scrub"]) / maxf(0.01, need), 0.0, 1.0)
			return {
				"text": "按住左键擦洗，已清理 %d%%（%d/%d）" % [pct, clean_sys.cleaned_count, clean_sys.total],
				"meter": "清洁度 %d%%" % pct,
				"value": prog,
				"priority": true,
			}
		var ready := "按住左键擦洗棚屋，已清理 %d%%" % pct if at_shed else "按住左键擦洗，已清理 %d%%" % pct
		if remaining > 0 and remaining <= CleaningDecal.ASSIST_REMAINING and not clean_sys.chain_done:
			ready += "（剩 %d 处）" % remaining
		return {
			"text": ready,
			"meter": "清洁度 %d%%" % pct,
			"value": 0.0,
			"priority": false,
		}
	if idx >= 0:
		return {
			"text": "按住左键擦洗，已清理 %d%%" % pct,
			"meter": "清洁度 %d%%" % pct,
			"value": 0.0,
			"priority": false,
		}
	return {}


func _on_house_stage(stage: int) -> void:
	match stage:
		condition.Stage.CLEARED: hud.show_toast("用修补锤补好窗台、墙洞和屋檐")
		condition.Stage.SEALED: hud.show_toast("检查门边的电箱")
		condition.Stage.POWERED: hud.show_toast("回电闸旁拍照")

func _use_breaker() -> void:
	_refresh_condition()
	if condition.pull():
		# 拉闸通电 gets the heavy breaker clunk + hum swell (v0.38-a),
		# not the light switch tick used for lamps/latches.
		audio.play_breaker_clunk()
		hud.show_toast(condition.hint())
		night_physical_action.emit("lights_on")
		_refresh_condition()
	elif condition.stage < condition.Stage.POWERED:
		hud.show_toast(condition.hint())
	elif not condition.busy:
		var ok := await condition.deliver()
		if ok and _guiding_renovation():
			journey_profile.erase("renovating")
			if m5_slice and not _slice_dawn and not day_cycle.is_night():
				# Fast renovators still see dusk. Never rewind a late finish.
				time_weather.time_of_day = maxf(time_weather.time_of_day, SLICE_DUSK)
			_restore_story_target()
			_refresh_quest_and_inventory()
			_persist_state()
		if ok and m5_slice:
			hud.show_toast("翻新照片已保存")
		else:
			hud.show_toast("翻新前后照片已存入 " + ProjectSettings.globalize_path(condition.folder) if ok else "照片保存失败，请检查截图目录")

func _guiding_renovation() -> bool:
	return bool(journey_profile.get("renovating", false)) and _renovation_available() and story_chapter == 2

# Advance only the sun. Physics, event responses and captions use real seconds.
func _slice_clock_rate() -> float:
	if _guiding_renovation():
		return 0.0 if time_weather.time_of_day >= SLICE_DUSK and not day_cycle.is_night() else 1.0
	if not _slice_dawn and day_cycle.is_night():
		return 48.0 if _slice_knock_over else 3.6
	if _slice_seen_light and day_cycle.is_night() and not bool(night_flags.get("laogu_living_played", false)):
		return 4.0
	return 1.0


func _update_slice_window() -> void:
	if day_cycle.is_settling() or not cabin.is_inside(player.global_position):
		return
	var pos := cabin.to_local(player.global_position)
	var view := -player.camera.global_basis.z
	var target := player.camera.global_position.direction_to(commission.LAOGU_POS + Vector3.UP * 1.5)
	if pos.z >= -0.6 or absf(pos.x) >= 2.6 or view.dot(target) <= 0.8:
		return
	_slice_seen_light = true
	if not day_cycle.is_night():
		time_weather.time_of_day = maxf(time_weather.time_of_day, SLICE_DUSK)
	_play_walkie_talkie("laogu_window")
	_refresh_quest_and_inventory()


func _update_v3_window() -> void:
	if not cabin.is_inside(player.global_position):
		return
	var pos := cabin.to_local(player.global_position)
	var view := -player.camera.global_basis.z
	var target := player.camera.global_position.direction_to(commission.LAOGU_POS + Vector3.UP * 1.5)
	if pos.z >= -0.6 or absf(pos.x) >= 2.6 or view.dot(target) <= 0.78:
		return
	_v3_seen_light = true
	night_flags["v3_seen_light"] = true
	_play_walkie_talkie("v3_laogu_window")
	_refresh_quest_and_inventory()
	_persist_state()


func _v3_intro_phase() -> String:
	return str(night_flags.get("v3_intro_phase", "settled"))


func _start_v3_intro() -> void:
	_v3_intro_active = true
	_v3_intro_idx = 0
	_v3_intro_timer = 4.2
	_v3_offer_call_delay = -1.0
	player.movement_enabled = false
	player.set_pointer_locked(false)
	hud.set_start_overlay_visible(false)
	hud.show_intro_line(V3_INTRO_LINES[0], true, false)


func _advance_v3_intro() -> void:
	if not _v3_intro_active:
		return
	_v3_intro_idx += 1
	if _v3_intro_idx >= V3_INTRO_LINES.size():
		_finish_v3_intro()
		return
	_v3_intro_timer = 4.2
	hud.show_intro_line(V3_INTRO_LINES[_v3_intro_idx], _v3_intro_idx == 0, _v3_intro_idx >= V3_INTRO_LINES.size() - 1)


func _finish_v3_intro() -> void:
	if not _v3_intro_active:
		return
	_v3_intro_active = false
	_v3_intro_timer = 0.0
	hud.hide_intro()
	player.block_jump_briefly(0.28)
	if app_phase == "playing" and not hud.is_any_modal_open() and (computer_ui == null or not computer_ui.is_open):
		player.movement_enabled = true
		player.set_pointer_locked(true)
	_refresh_quest_and_inventory()


func _update_v3_intro_progression(dt: float) -> void:
	if not v3_lifestyle or app_phase != "playing" or showcase_mode:
		return
	if _v3_intro_active:
		return
	var phase := _v3_intro_phase()
	if phase == "arrived" and cabin.visible and cabin.is_inside(player.global_position):
		night_flags["v3_intro_phase"] = "entered"
		hud.show_monologue("空了两年，屋里落了不少灰。先四处转转，工作台上有购房文件", 5.2)
		_refresh_quest_and_inventory()
		_persist_state()
	if not _guiding_renovation() and not bool(night_flags.get("laogu_commission_offered", false)) and not commission.accepted() and not commission.delivered() and _v3_offer_call_delay < 0.0 and not _phone_incoming and not _phone_call_active:
		_v3_offer_call_delay = 1.5
	if _v3_offer_call_delay > 0.0:
		_v3_offer_call_delay -= dt
		if _v3_offer_call_delay <= 0.0:
			_v3_offer_call_delay = -1.0
			if not bool(night_flags.get("laogu_commission_offered", false)) and not _phone_incoming and not _phone_call_active:
				_play_walkie_talkie("v3_laogu_offer")


func _v3_card() -> Dictionary:
	var title := "去接老顾的委托"
	var hint := "到屋里书桌前坐下，打开电脑在装修委托里接单。家具商店按 [Tab] 也能直接开"
	var note := "基础报酬 ¥1,200，满足暖灰墙与暖黄灯再加 ¥300，不限时"
	if not bool(night_flags.get("laogu_commission_offered", false)) and not commission.accepted() and not commission.delivered():
		title = "接听老顾的来电" if _phone_incoming or _phone_call_active else "稍微歇会儿"
		hint = "按 [Y] 接听电话，或者按 [%s] 打开手机" % Keybindings.label("open_phone") if _phone_incoming else "屋里亮堂起来了，等老顾来电话问问情况"
		note = ""
		return {"label": "湖畔生活", "title": title, "flavor": hint, "footerNote": note}
	if commission.delivered():
		title = "布置你的木屋" if _v3_seen_light else "给家里添件家具"
		hint = "按 [Tab] 打开家具商店"
		note = "栈桥的三盏灯已点亮"
		if commission.pier_active():
			title = "到棚屋后墙交单"
			hint = "对准工单按 [%s] 领取报酬" % Keybindings.label("interact")
			for spot in commission.pier_repairs.spots:
				if spot.step < spot.fixed.size():
					title = "加固" + str(spot.label)
					hint = "从家往棚屋走，找%s松动的木板。按 [%s] 拿锤，按住左键敲击" % ["右侧" if spot.id == "pier_1" else "左侧", Keybindings.label("toggle_hammer")]
					break
			note = "报酬 ¥%d" % commission.PIER_PAY
		elif not commission.pier_done():
			title = "到桥头接单"
			hint = "回到自家湖边，对准木牌按 [%s]" % Keybindings.label("interact")
			note = "修好三盏桥灯可得 ¥%d" % commission.PIER_PAY
	elif commission.accepted():
		note = "没有时间限制，按自己的节奏翻新"
		match commission.phase():
			"held":
				title = "把蓄电池送到棚屋"
				hint = "沿栈桥走到头，对准屋里的电池座按 [%s]" % Keybindings.label("interact")
			"dropped":
				title = "捡回蓄电池"
				hint = "回到放下电池的地方，低头按 [%s]" % Keybindings.label("interact")
			"installed":
				if commission.powered():
					title = "完成老顾的翻新清单"
					hint = "清单在棚屋后墙，全部做完后按 [%s] 交房结算" % Keybindings.label("interact")
				else:
					title = "给棚屋通电"
					hint = "对准后墙电箱按 [%s] 拉闸" % Keybindings.label("interact")
			_:
				title = "去桥头拿蓄电池"
				hint = "对准蓄电池按 [%s] 抱起，或先去棚屋清理" % Keybindings.label("interact")
	return {"label": "湖畔生活", "title": title, "flavor": hint, "footerNote": note}


func _slice_card() -> Dictionary:
	var title := "守好木屋"
	var hint := "天快黑了，关好门"
	var note := ""
	if _slice_dawn:
		title = "去看老顾的工单"
		hint = "出门左转，沿外墙走到湖边的木牌前按 [%s]" % Keybindings.label("interact")
		note = "修好对岸的棚屋，老顾拿灯油和工具升级件抵工钱"
		if commission.delivered():
			title = "回木屋看看对岸"
			hint = "走到朝湖的窗前，看向栈桥尽头的棚屋"
			if _slice_seen_light:
				title = "第一单已交付"
				hint = "今晚留意屋里的动静，天亮后听对讲机"
				if bool(night_flags.get("laogu_living_played", false)):
					title = "湖畔试玩结束"
					hint = "老顾已入住，按 Esc 退出试玩"
			note = ""
		elif commission.accepted():
			note = ""
			match commission.phase():
				"held":
					title = "把蓄电池送到棚屋"
					hint = "沿栈桥走到头，对准屋里的电池座按 [%s]" % Keybindings.label("interact")
				"dropped":
					title = "捡回蓄电池"
					hint = "回到放下电池的地方，低头按 [%s]" % Keybindings.label("interact")
				"installed":
					if commission.powered():
						title = "完成老顾的工单"
						hint = "工单在棚屋后墙，做完回去按 [%s] 交房" % Keybindings.label("interact")
					else:
						title = "给棚屋通电"
						hint = "对准后墙的电箱按 [%s] 拉闸" % Keybindings.label("interact")
				_:
					title = "去桥头拿蓄电池"
					hint = "对准蓄电池按 [%s] 抱起" % Keybindings.label("interact")
	elif day_cycle.is_night():
		title = "留意门外的动静"
		hint = "有人敲门时，对准门按 [%s] 插上门闩" % Keybindings.label("interact")
		if cabin.door_bolted:
			hint = "门闩已插好"
		if _slice_knock_over:
			title = "天快亮了"
			hint = "听听对讲机"
	return {"label": "湖畔手记", "title": title, "flavor": hint, "footerNote": note}


func _update_renovation_card(force := false) -> void:
	if not _guiding_renovation() or condition == null:
		return
	if v3_lifestyle:
		var intro_phase := _v3_intro_phase()
		if intro_phase == "arrived":
			_renovation_step = "v3_arrived"
			hud.update_quest({
				"label": "湖畔生活",
				"title": "推门看看新家",
				"flavor": "沿小路走到木屋门前，按 [%s] 推开门" % Keybindings.label("interact"),
				"footerNote": "",
			})
			return
		if intro_phase == "entered":
			_renovation_step = "v3_entered"
			hud.update_quest({
				"label": "湖畔生活",
				"title": "熟悉新家",
				"flavor": "看看工作台上的购房文件，或者四处转转",
				"footerNote": "",
			})
			return
	var step := "%d/%d/%s/%s/%s" % [condition.remaining, int(condition.grime * 100), condition.missing, condition.fuse_installed, condition.breaker_on]
	if not force and step == _renovation_step:
		return
	_renovation_step = step
	var title := "拍下修好的木屋"
	var hint := "在电闸旁按 [%s] 拍照，想先刷墙就按 [%s] 拿滚筒" % [Keybindings.label("interact"), Keybindings.label("toggle_roller")]
	if condition.remaining > 0:
		title = "清走垃圾  还剩 %d 件" % condition.remaining
		hint = "先开门再按 [%s] 拿起垃圾，左键扔进门外左侧的筐" % Keybindings.label("interact")
	elif condition.grime < CleaningDecal.CHAIN_RATIO:
		title = "擦净污渍  %d%%/90%%" % int(round(condition.grime * 100.0))
		hint = "按 [%s] 拿拖把，按住左键擦洗" % Keybindings.label("toggle_mop")
	elif not condition.missing.is_empty() or not condition.fuse_installed:
		title = condition.missing if not condition.missing.is_empty() else "装保险丝"
		var where := "门旁的电箱"
		match title:
			"补墙洞": where = "面向湖面时左手边的墙洞"
			"封檐口漏点": where = "墙洞同侧靠门的屋檐"
			"加固窗台": where = "朝湖的窗台下方"
		hint = "按 [%s] 拿修补锤，瞄准%s连续点击左键" % [Keybindings.label("toggle_hammer"), where]
	elif not condition.breaker_on:
		title = "拉闸通电"
		hint = "对准门边的橙色手柄按 [%s]" % Keybindings.label("interact")
	var footer := "退出会重置施工进度，照片保留"
	if m5_slice and condition.remaining > 0:
		footer = "长雾过后，我回到湖边的老屋。今晚得有个能住的地方"
	hud.update_quest({"label": "湖畔翻新", "title": title, "flavor": hint, "footerNote": footer})

func _renovation_guide_hint() -> String:
	if cleaning_decal == null or condition == null or app_phase != "playing" or photo_mode:
		return ""
	if _at_shed():
		return ""
	if condition.remaining > 0 or condition.grime >= CleaningDecal.CHAIN_RATIO:
		return ""
	var remaining := cleaning_decal.count_remaining()
	if remaining <= 0:
		return ""
	var near := cleaning_decal.nearest_remaining_world(player.global_position)
	if near.is_empty():
		return ""
	if remaining > CleaningDecal.ASSIST_REMAINING:
		return "剩余 %d 处污渍，最近在%s，约 %d 米" % [remaining, str(near["area"]), roundi(float(near["distance"]))]
	var np: Vector3 = near["world_pos"]
	return "只剩 %d 处污渍，找%s的金色微光（约 %d 米，%s）" % [remaining, str(near["area"]), roundi(float(near["distance"])), _compass_dir(player.global_position, np)]


func _refresh_condition() -> void:
	condition.refresh(props_carry.get_remaining_count(), cleaning_decal.get_ratio(), repairs.spots, paint.finished.size())
	if v3_lifestyle and app_phase == "playing" and _guiding_renovation():
		var intro_phase := _v3_intro_phase()
		if intro_phase in ["arrived", "entered"] and (condition.remaining < props_carry.items.size() or condition.grime > 0.05):
			night_flags["v3_intro_phase"] = "settled"
			_update_renovation_card(true)
			_persist_state()
	if v3_lifestyle and app_phase == "playing" and _guiding_renovation() and condition.stage >= condition.Stage.POWERED:
		journey_profile.erase("renovating")
		night_flags["v3_intro_phase"] = "settled"
		_v3_offer_call_delay = 1.8
		_sync_commission()
		_refresh_quest_and_inventory()
		_persist_state()
		hud.show_toast("木屋通电亮灯了")

func _record_before() -> void:
	var scene := condition
	if scene.load_persisted_before():
		return
	var original := await scene.snapshot()
	if scene == condition:
		scene.before = original
		scene.persist_before(original)

func _renovation_available() -> bool:
	return _is_reboot_cabin_context() and cabin.visible and cabin.stage >= 1

func _aim_renovation() -> Dictionary:
	var cam := player.camera
	if equipped_tool == "hammer" and commission.visible and commission.pier_active():
		var bracket := commission.pier_repairs.aimed(cam.global_position, -cam.global_basis.z)
		if not bracket.is_empty():
			return bracket
	if _at_shed():
		if equipped_tool == "hammer":
			return commission.shed_repairs.aimed(cam.global_position, -cam.global_basis.z)
		return commission.shed_paint.aimed(cam.global_position, -cam.global_basis.z)
	if not _renovation_available() or not cabin.is_inside(player.global_position):
		return {}
	if equipped_tool == "hammer":
		return repairs.aimed(cam.global_position, -cam.global_basis.z)
	return paint.aimed(cam.global_position, -cam.global_basis.z)

func _strike_repair() -> void:
	var was_swinging := player.is_tool_swinging()
	player.trigger_tool_swing(_repair_contact.bind(_aim_renovation()))
	if not was_swinging and player.is_tool_swinging():
		_hammer_buffer = 0.0


func _repair_contact(spot: Dictionary) -> bool:
	if equipped_tool != "hammer" or spot.is_empty() or not is_same(spot, _aim_renovation()):
		return false
	if commission.pier_active() and str(spot.id).begins_with("pier_"):
		if not commission.pier_repairs.strike(spot):
			return false
		audio.play_tool_hit("axe", 0.9 + 0.16 * spot.step)
		commission.record_pier_repair()
		if spot.step == spot.fixed.size():
			audio.play_switch_click(true)
			hud.show_toast("桥灯已点亮")
		_refresh_quest_and_inventory()
		_persist_state()
		return true
	if _at_shed():
		if not commission.shed_repairs.strike(spot):
			return false
		audio.play_tool_hit("axe", 0.9 + 0.16 * spot.step)
		commission.record_repair(str(spot.id), int(spot.step))
		if spot.step == spot.fixed.size():
			create_tween().tween_interval(0.12).finished.connect(audio.play_switch_click.bind(true))
			hud.show_toast(spot.label + "已修好")
		return true
	if not repairs.strike(spot):
		return false
	audio.play_tool_hit("pickaxe" if spot.id == "install_fuse" else "axe", 0.9 + 0.16 * spot.step)
	if spot.step == spot.fixed.size():
		create_tween().tween_interval(0.12).finished.connect(audio.play_switch_click.bind(true))
		hud.show_toast(spot.label + "已修好")
	return true


func _renovation_hint() -> bool:
	if equipped_tool not in ["hammer", "roller"]:
		return false
	if _at_shed():
		var shed_target := _aim_renovation()
		if shed_target.is_empty():
			return false
		if equipped_tool == "hammer":
			var shed_done: bool = shed_target.step == shed_target.fixed.size()
			var hammer_lbl := "修补锤 Lv.2" if _tool_tier("drill") >= 2 else "修补锤"
			hud.set_prompt(hammer_lbl, shed_target.label + ("已修好" if shed_done else "，点击或按住左键敲击"))
			hud.set_clean_meter("%d / %d" % [shed_target.step, shed_target.fixed.size()], float(shed_target.step) / float(shed_target.fixed.size()), Color(0.96, 0.76, 0.40, 0.96))
		else:
			var shed_paint = commission.shed_paint
			var shed_paint_done: bool = shed_target.color == shed_paint.shade
			var shed_col: Color = (shed_paint.COLORS[shed_paint.shade][1] as Color).lerp(Color.WHITE, 0.22)
			hud.set_prompt("滚筒", "%s    %s 换色，按住左键滚刷" % [shed_paint.COLORS[shed_paint.shade][0], Keybindings.label("recolor")])
			hud.set_clean_meter("已上色" if shed_paint_done else "滚涂", 1.0 if shed_paint_done else shed_target.progress, shed_col)
		return true
	var target := _aim_renovation()
	if target.is_empty():
		return false
	if equipped_tool == "hammer":
		var done: bool = target.step == target.fixed.size()
		var hammer_lbl := "修补锤 Lv.2" if _tool_tier("drill") >= 2 else "修补锤"
		hud.set_prompt(hammer_lbl, target.label + ("已修好" if done else "，点击或按住左键敲击"))
		hud.set_clean_meter("%d / %d" % [target.step, target.fixed.size()], float(target.step) / target.fixed.size(), Color(0.96, 0.76, 0.40, 0.96))
	else:
		var done: bool = target.color == paint.shade
		var paint_col: Color = (paint.COLORS[paint.shade][1] as Color).lerp(Color.WHITE, 0.22)
		hud.set_prompt("滚筒", "%s    %s 换色，按住左键滚刷" % [paint.COLORS[paint.shade][0], Keybindings.label("recolor")])
		hud.set_clean_meter("已上色" if done else "滚涂", 1.0 if done else target.progress, paint_col)
	return true

func _update_renovation(dt: float, can_work: bool) -> void:
	repairs.visible = _renovation_available() and not _at_shed()
	paint.visible = repairs.visible
	condition.visible = repairs.visible
	if condition.visible:
		_refresh_condition()
		_update_renovation_card()
	# Debris can already be removed from the bare frame.
	if props_carry.visible and app_phase == "playing" and condition.before == null and not condition.busy:
		_record_before()
	repairs.cooldown = maxf(0, repairs.cooldown - dt)
	_hammer_buffer = maxf(0.0, _hammer_buffer - dt)
	player.roller_lift = move_toward(player.roller_lift, 0, dt * 5)
	player.roller_rolling = false
	var active_paint = commission.shed_paint if _at_shed() else paint
	if active_paint != null and active_paint.COLORS.has(active_paint.shade):
		player.set_roller_color(active_paint.COLORS[active_paint.shade][1])
	var cabin_active := can_work and not _at_shed() and not props_carry.is_carrying()
	var hammer_target := _aim_renovation() if cabin_active and equipped_tool == "hammer" else {}
	var on_pier := str(hammer_target.get("id", "")).begins_with("pier_")
	var pier := commission.pier_repairs
	pier.cooldown = maxf(0, pier.cooldown - dt)
	if pier.visible:
		pier.update_aim_highlight(hammer_target if on_pier else {}, dt)
	repairs.update_aim_highlight({} if on_pier else hammer_target, dt)
	paint.update_aim_preview(_aim_renovation() if (cabin_active and equipped_tool == "roller") else {}, dt)
	var contact_lead := 0.17 / maxf(0.1, player.hammer_speed_mult)
	if cabin_active and equipped_tool == "hammer" and not player.is_tool_swinging() and (pier.cooldown if on_pier else repairs.cooldown) <= contact_lead and (_hammer_button_down or _hammer_buffer > 0.0):
		if not hammer_target.is_empty() and int(hammer_target.step) < hammer_target.fixed.size():
			_strike_repair()
	if not cabin_active or not _scrub_button_down or equipped_tool != "roller":
		return
	var strip := _aim_renovation()
	if strip.is_empty():
		return
	var prev_color := str(strip.color)
	if prev_color != paint.shade and strip.pending != paint.shade:
		audio.play_mop_scrub(true)
	if prev_color != paint.shade:
		player.roller_rolling = true
	if paint.roll(strip, dt):
		audio.play_stain_chain_finish()
		player.impact = 0.55
		hud.show_toast("整面墙焕然一新")
	elif str(strip.color) != prev_color:
		audio.play_switch_click(true)
		player.impact = maxf(player.impact, 0.16)
	if strip.progress > 0:
		player.roller_lift = strip.progress

func _at_shed() -> bool:
	return commission.shed_props != null and commission.shed_cleaning != null and commission.shed_repairs != null and commission.shed_paint != null and commission.visible and commission.active() and not commission.carrying() and commission.on_shed_platform(player.global_position.x, player.global_position.z)


func _any_trash_carrying() -> bool:
	if props_carry != null and props_carry.is_carrying():
		return true
	return commission.shed_props != null and commission.shed_props.is_carrying()


func _active_props() -> PropsCarry:
	if commission.shed_props != null and commission.shed_props.is_carrying():
		return commission.shed_props
	if props_carry != null and props_carry.is_carrying():
		return props_carry
	if commission.shed_props == null:
		return props_carry
	return commission.shed_props if _at_shed() else props_carry


func _update_shed_renovation(dt: float, can_work: bool) -> void:
	if commission.shed_repairs == null or commission.shed_paint == null or commission.shed_props == null:
		return
	commission.shed_repairs.cooldown = maxf(0, commission.shed_repairs.cooldown - dt)
	var shed_active := can_work and not _any_trash_carrying()
	commission.shed_repairs.update_aim_highlight(_aim_renovation() if (shed_active and equipped_tool == "hammer") else {}, dt)
	commission.shed_paint.update_aim_preview(_aim_renovation() if (shed_active and equipped_tool == "roller") else {}, dt)
	var contact_lead := 0.17 / maxf(0.1, player.hammer_speed_mult)
	if shed_active and equipped_tool == "hammer" and not player.is_tool_swinging() and commission.shed_repairs.cooldown <= contact_lead and (_hammer_button_down or _hammer_buffer > 0.0):
		var shed_spot := _aim_renovation()
		if not shed_spot.is_empty() and int(shed_spot.step) < shed_spot.fixed.size():
			_strike_repair()
	if not shed_active or not _scrub_button_down or equipped_tool != "roller":
		return
	var strip := _aim_renovation()
	if strip.is_empty():
		return
	var shed_paint = commission.shed_paint
	var prev_color := str(strip.color)
	if prev_color != shed_paint.shade and strip.pending != shed_paint.shade:
		audio.play_mop_scrub(true)
	if prev_color != shed_paint.shade:
		player.roller_rolling = true
	if shed_paint.roll(strip, dt):
		audio.play_stain_chain_finish()
		player.impact = 0.55
		hud.show_toast("棚屋整面墙焕然一新")
	elif str(strip.color) != prev_color:
		audio.play_switch_click(true)
		player.impact = maxf(player.impact, 0.16)
	if strip.progress > 0:
		player.roller_lift = strip.progress


func _update_reboot_cleaning(dt: float) -> void:
	if cleaning_decal == null or props_carry == null:
		return
	_sync_tool_tiers()
	var at_shed := _at_shed()
	var can_clean := not commission.carrying() and app_phase == "playing" and not photo_mode and not placement.is_active and not player.is_resting and player.is_pointer_locked and not hud.is_wish_open and not hud.is_backpack_open and _is_reboot_cabin_context() and cabin.stage >= 0
	cleaning_decal.set_active(cabin.visible and cabin.stage >= 0 and _is_reboot_cabin_context() and not at_shed)
	props_carry.visible = cabin.visible and cabin.stage >= 0 and _is_reboot_cabin_context() and not at_shed
	if commission.shed_props != null and commission.shed_props.is_carrying() and not commission.on_shed_platform(player.global_position.x, player.global_position.z):
		commission.shed_props.restore_carried()
		if hud != null:
			hud.show_toast("棚屋垃圾已放回原位")
	_update_renovation(dt, can_clean)
	_update_shed_renovation(dt, can_clean and at_shed)
	if cleaning_decal.total > 0:
		cleaning_decal.update_cleaning(dt)
	if commission.shed_cleaning != null and commission.shed_cleaning.total > 0:
		commission.shed_cleaning.update_cleaning(dt)
	props_carry.update_props(dt)
	if commission.shed_props != null:
		commission.shed_props.update_props(dt)
	if can_clean:
		var scrub_sys: CleaningDecal = commission.shed_cleaning if at_shed else cleaning_decal
		var scrubbing := _scrub_button_down and equipped_tool == "mop" and not _any_trash_carrying()
		player.set_mop_scrubbing(scrubbing)
		if scrubbing and scrub_sys != null:
			var origin := player.camera.global_position
			var forward := -player.camera.global_basis.z
			var moved := false
			if _last_scrub_pos == Vector3.INF:
				moved = true
			else:
				var moved_pos := origin.distance_to(_last_scrub_pos) > 0.002
				var moved_look := forward.dot(_last_scrub_dir) < 0.9998
				var walking := Input.get_vector("move_left", "move_right", "move_forward", "move_backward").length() > 0.15
				moved = moved_pos or moved_look or walking
			_last_scrub_pos = origin
			_last_scrub_dir = forward
			var res := scrub_sys.scrub_ray(origin, forward, dt, moved)
			if bool(res["hit"]):
				_mop_swing_clock -= dt
				if _mop_swing_clock <= 0.0:
					_mop_swing_clock = 0.28
					audio.play_mop_scrub()
			else:
				_mop_swing_clock = 0.0
			_mop_was_scrubbing = bool(res["hit"])
			if not scrub_sys.chain_done and scrub_sys.get_ratio() >= CleaningDecal.CHAIN_RATIO:
				scrub_sys.trigger_chain_if_needed()
		else:
			cleaning_decal.release_scrub()
			if commission.shed_cleaning != null:
				commission.shed_cleaning.release_scrub()
			_mop_was_scrubbing = false
			_mop_swing_clock = 0.0
			_last_scrub_pos = Vector3.INF
			_last_scrub_dir = Vector3.INF
			player.set_mop_scrubbing(false)
	else:
		_scrub_button_down = false
		_hammer_button_down = false
		_hammer_buffer = 0.0
		_mop_swing_clock = 0.0
		player.set_mop_scrubbing(false)


func _on_grime_spot_cleaned(world_pos: Vector3, cleaned: int, total: int) -> void:
	audio.play_stain_clean()
	player.impact = maxf(player.impact, 0.14)
	var remaining := cleaning_decal.count_remaining()
	if remaining == CleaningDecal.ASSIST_REMAINING and not cleaning_decal.chain_done:
		hud.show_toast("还剩 %d 处污渍，找金色微光" % remaining)


func _on_grime_chain_started(remaining: int) -> void:
	audio.play_stain_chain_finish()
	if remaining > 0:
		hud.show_toast("已清理 90%%，余下 %d 处自动冲净" % remaining)


func _on_grime_all_cleaned() -> void:
	_clean_complete_day = time_weather.get_day_count()
	hud.show_toast("清理完成")


func _on_trash_binned(material_id: String, world_pos: Vector3) -> void:
	var mat_name := CraftApi.get_material_name(material_id)
	inventory[material_id] = int(inventory.get(material_id, 0)) + 1
	hud.update_inventory(inventory)
	audio.play_prop_drop()
	audio.play_pickup()
	var remaining := props_carry.get_remaining_count() if props_carry else 0
	hud.show_toast("回收%s ×1，还剩 %d 件垃圾" % [mat_name, remaining])


func _on_shed_trash_binned(material_id: String, world_pos: Vector3) -> void:
	var mat_name := CraftApi.get_material_name(material_id)
	inventory[material_id] = int(inventory.get(material_id, 0)) + 1
	hud.update_inventory(inventory)
	audio.play_prop_drop()
	audio.play_pickup()
	var remaining := commission.shed_props.get_remaining_count() if commission.shed_props else 0
	hud.show_toast("回收%s ×1，棚屋还剩 %d 件垃圾" % [mat_name, remaining])
	_persist_state()


func _on_trash_picked(kind: String) -> void:
	pass


func _on_trash_dropped() -> void:
	pass


func _apply_horizon_lights() -> void:
	if horizon_beacon != null:
		horizon_beacon.set_lit_ids(horizon_lights)


func _on_shed_powered_on() -> void:
	var hid := str(commission.order.get("horizon_light_id", ""))
	if not hid.is_empty() and hid not in horizon_lights:
		horizon_lights.append(hid)
	_apply_horizon_lights()
	if audio != null:
		# Shed breaker throw + first-beacon sting (v0.38-a).
		audio.play_breaker_clunk()
		audio.play_delivery_sting()
	# Persisted by the progress_changed emit right after this handler and
	# by _handle_interact; avoid a third full save write of the same state.


func _load_reboot_state(saved: Dictionary) -> void:
	var normalized: Dictionary = save_store_normalized(saved)
	properties = normalized.properties
	commissions_state = normalized.commissions
	commission.bind(commissions_state)
	active_buffs = normalized.active_buffs
	horizon_lights = normalized.horizon_lights
	var cleaned_horizon: Array = []
	for entry: Variant in horizon_lights:
		var hid := str(entry)
		if not hid.is_empty() and hid not in cleaned_horizon:
			cleaned_horizon.append(hid)
	horizon_lights = cleaned_horizon
	if commission.powered() or commission.delivered():
		var order_hid := str(commission.order.get("horizon_light_id", ""))
		if not order_hid.is_empty() and order_hid not in horizon_lights:
			horizon_lights.append(order_hid)
	_apply_horizon_lights()
	night_flags = normalized.night_flags
	tool_tiers = normalized.tool_tiers
	funds = maxi(0, int(normalized.get("funds", 0)))
	if saved.has("v3Lifestyle"):
		v3_lifestyle = bool(saved.get("v3Lifestyle", false))
	if v3_lifestyle and not night_flags.has("v3_intro_phase"):
		if commission.accepted() or commission.delivered() or not bool(journey_profile.get("renovating", false)):
			night_flags["v3_intro_phase"] = "laogu_introduced"
			night_flags["laogu_commission_offered"] = true
		elif bool(night_flags.get("house_file_read", false)):
			night_flags["v3_intro_phase"] = "settled"
		else:
			night_flags["v3_intro_phase"] = "arrived"
	if v3_lifestyle and not bool(journey_profile.get("renovating", false)) and not bool(night_flags.get("laogu_commission_offered", false)) and not commission.accepted() and not commission.delivered():
		_v3_offer_call_delay = 1.5
	_v3_home_bought = maxi(0, int(night_flags.get("v3_home_bought", 0)))
	_v3_seen_light = bool(night_flags.get("v3_seen_light", false))
	if hud != null:
		hud.update_funds(funds, v3_lifestyle or funds > 0)
	_sync_tool_tiers()
	if night_director != null:
		night_director.sync_flags(night_flags)


func _tool_tier(tool_id: String) -> int:
	return maxi(1, int(tool_tiers.get(tool_id, 1)))


func _sync_tool_tiers() -> void:
	var mop_tier := _tool_tier("mop")
	var drill_tier := _tool_tier("drill")
	if cleaning_decal != null:
		cleaning_decal.set_tool_tier(mop_tier)
	if repairs != null:
		repairs.set_tool_tier(drill_tier)
	if player != null:
		player.hammer_speed_mult = 1.45 if drill_tier >= 2 else 1.0
	if commission != null:
		if commission.shed_cleaning != null:
			commission.shed_cleaning.set_tool_tier(mop_tier)
		commission.pier_repairs.set_tool_tier(drill_tier)
		if commission.shed_repairs != null:
			commission.shed_repairs.set_tool_tier(drill_tier)


func save_store_normalized(saved: Dictionary) -> Dictionary:
	if saved.is_empty():
		var empty := SaveStore.default_reboot_state()
		empty["version"] = SaveStore.CURRENT_VERSION
		return empty
	if int(saved.get("version", 0)) < SaveStore.CURRENT_VERSION:
		return SaveStore.normalize_state(saved.duplicate(true))
	var out := saved.duplicate(true)
	for key: String in SaveStore.default_reboot_state().keys():
		if not out.has(key):
			out[key] = SaveStore.default_reboot_state()[key]
	return out


func _reset_save() -> void:
	if _save_store.reset() != OK:
		hud.show_toast("无法重置存档，请检查存档权限")
		return
	_save_failed = false
	Keybindings.reset_defaults()
	Keybindings.apply()
	if hud:
		hud.cancel_keybind_capture()
		hud.refresh_keybindings()
	_clear_world_progress()
	_enter_onboarding()
	hud.show_toast("存档已重置，重新选择住处")


func _clear_world_progress() -> void:
	_deactivate_showcase_for_new_journey()
	_slice_dawn = false
	_slice_knock_over = false
	_slice_seen_light = false
	funds = 0
	_v3_home_bought = 0
	_v3_seen_light = false
	_pending_purchase_cost = 0
	_v3_intro_active = false
	_v3_intro_idx = 0
	_v3_intro_timer = 0.0
	_v3_offer_call_delay = -1.0
	if hud != null:
		hud.hide_intro()
		hud.close_call_dialog()
		hud.set_computer_overlay_active(false)
		hud.update_funds(0, v3_lifestyle)
	if day_cycle != null:
		day_cycle.reset_settlement_history()
	time_weather.day_count = 0
	_last_day_seen = 0
	scavenge.set_day(0)
	cabin.visible = true
	cabin.set_stage(0)
	cabin.set_house_style("classic_log")
	cabin.set_wall_surface("default")
	cabin.set_floor_surface("default")
	hud.set_surface_styles("default", "default")
	my_wishes = []
	hud.set_my_wishes(my_wishes)
	cabin.set_door_open(false)
	cabin.set_door_bolted(false)
	cabin.set_campfire_lit(true)
	for exp_id: String in Cabin.EXPANSION_ORDER:
		cabin.set_expansion_built(exp_id, false)
	inventory = CraftApi.create_empty_inventory()
	flower_wish = {}
	active_wish = {}
	active_expansion_id = ""
	active_house_style_wish = ""
	placed_items = []
	clear_placement_undo_history()
	journal_stats = CozyJournal.create_default_stats()
	equipped_tool = "axe"
	_load_reboot_state({})
	_sync_reboot_cleaning_to_cabin(true)
	if mailbox:
		mailbox.reset_for_new_journey(journal_stats)
	_stop_radio()
	phone_messages.clear()
	_phone_lines = []
	if computer_ui != null and computer_ui.is_open:
		computer_ui.close()
	if hud != null and hud.is_phone_open:
		hud.close_phone()
	if story_relics:
		story_relics.rebuild(terrain, current_biome, camp_center, cabin_yaw, journal_stats)
	if visitor_system:
		visitor_system.reset_progress()
		visitor_system.sync_to_cabin(cabin.global_position, cabin.visible, cabin_yaw, terrain)
	hud.highlight_tool(equipped_tool)
	hud.update_backpack_relics([])
	_relocating_item = {}
	_shed_placement_key = ""
	_relocating_shed_item = {}
	commission.shed_before = null
	commission.last_pair = ""
	commission.delete_persisted_before()
	if condition != null:
		condition.before = null
		condition.delete_persisted_before()
	story_chapter = 0
	hud.set_night_note("")
	_evening_summary_shown_day = -2
	cabin.reset_porch_lamp()
	if day_cycle != null:
		_sync_day_cycle()
	_today_placed_names.clear()
	_today_catches = 0
	_today_scavenges = 0
	_day_start_cozy = -1
	tutorial_done = true
	tutorial_active = false
	tutorial_step = 0
	_sync_first_day_guide()
	if footprints:
		footprints.clear_all()
	if fishing:
		fishing.cancel()
	if festival:
		festival.clear_gifts()
		festival.stocking_gift_ready = false
	if photo_mode:
		_set_photo_mode(false)
	placement.cancel(false)
	placement.clear_all_placed()
	audio.set_vinyl_playing(false)
	hud.set_placement_mode(false)


func _build_preview_camera_and_marker() -> void:
	_preview_camera = Camera3D.new()
	_preview_camera.name = "PreviewCamera"
	_preview_camera.fov = 62.0
	_preview_camera.near = 0.1
	_preview_camera.far = 260.0
	_preview_camera.current = false
	add_child(_preview_camera)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.6
	ring_mesh.outer_radius = 3.1
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 12

	_site_marker_mat = StandardMaterial3D.new()
	_site_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_site_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_site_marker_mat.albedo_color = Color(0.98, 0.78, 0.36, 0.78)

	_site_marker = MeshInstance3D.new()
	_site_marker.name = "CampSiteMarker"
	_site_marker.mesh = ring_mesh
	_site_marker.material_override = _site_marker_mat
	_site_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_site_marker.visible = false
	add_child(_site_marker)


func _sync_hud_journey_mode() -> void:
	var title := JourneyProfile.generate_cabin_title(journey_profile)
	var completed := story_chapter >= 5
	hud.set_journey_mode(game_mode, title, cabin.house_style, completed)
	hud.set_v3_tool_mode(v3_lifestyle)


func _start_tutorial() -> void:
	tutorial_done = false
	tutorial_active = true
	tutorial_step = 0
	_starter_active = true
	if hud:
		hud.set_first_day_user_collapsed(true)
		_sync_first_day_guide()
	_sync_starter_guide()


func _sync_first_day_guide() -> void:
	if hud:
		hud.update_first_day_guide(tutorial_active and not tutorial_done, game_mode, tutorial_step)


func _sync_starter_guide() -> void:
	if hud == null:
		return
	var show_starter := _starter_active and tutorial_active and not tutorial_done and app_phase == "playing"
	hud.set_guide_dot(show_starter, cabin.get_workbench_world_pos_for(player.global_position), show_starter)


func _starter_recommended_items() -> Array:
	return [
		{"id": "cat_floor_lamp", "name": "复古暖光落地灯", "tag": "点亮一角暖光"},
		{"id": "cat_tea_table", "name": "湖畔暖茶矮几", "tag": "摆一张小茶桌"},
		{"id": "cat_potted_plant", "name": "室内陶盆绿植", "tag": "添一抹新绿"},
	]


func _is_starter_recommended(item_id: String) -> bool:
	for item_v in _starter_recommended_items():
		if str((item_v as Dictionary).get("id", "")) == item_id:
			return true
	return false


func _on_starter_item_selected(item_id: String) -> void:
	if not _starter_active or tutorial_done:
		return
	var bp := CraftCatalog.get_by_id(item_id)
	if bp.is_empty():
		return
	_starter_active = false
	_starter_free_item = true
	hud.set_guide_dot(false)
	hud.set_starter_recommendations([])
	if hud.is_wish_open:
		hud.close_wish()
	player.movement_enabled = true
	player.set_pointer_locked(true)
	audio.play_pickup()
	# New-player shortcut: the first placement is free and jumps straight to placing.
	_start_furniture_placement(bp, "", true)
	hud.show_toast("免费放置%s，瞄准地面按左键" % str(bp.get("name", "家具")))


func _on_mode_selected(mode: String) -> void:
	if mode == game_mode:
		return
	if mode == "free_build":
		_on_story_switch_to_decorate()
		hud.set_start_overlay_visible(false)
		return
	if mode == "story" and game_mode == "free_build":
		clear_placement_undo_history()
		journey_profile["mode"] = "story"
		game_mode = "story"
		_sync_hud_journey_mode()
		_persist_state()
		_refresh_quest_and_inventory()
		hud.show_toast("已切换回主线模式，进度都已保留")


func _advance_tutorial(expected_step: int) -> void:
	if tutorial_done or not tutorial_active or tutorial_step != expected_step:
		return
	tutorial_step += 1
	if tutorial_step >= TUTORIAL_TOTAL_STEPS:
		_finish_tutorial()
	else:
		_sync_first_day_guide()


func _finish_tutorial() -> void:
	tutorial_done = true
	tutorial_active = false
	_starter_active = false
	_starter_free_item = false
	tutorial_step = TUTORIAL_TOTAL_STEPS
	_persist_state()
	_sync_starter_guide()
	_sync_first_day_guide()
	if hud:
		hud.show_chapter_banner("第一日手记完成", "按 F3 看手记，按 F1 查按键")


func _update_tutorial_tick() -> void:
	if tutorial_done or not tutorial_active or app_phase != "playing":
		return
	if game_mode == "free_build":
		if tutorial_step == 3 and (player.is_resting or (cabin.stage == 2 and not cabin.door_open and cabin.is_inside(player.global_position))):
			_advance_tutorial(3)
	elif tutorial_step == 0 and hud.is_wish_open:
		_advance_tutorial(0)
	if _starter_active and hud and hud.is_wish_open:
		# Keep the starter offer alive while the catalog is open so a recommended
		# pick can still jump straight into placement.
		if hud.get_starter_recommendations().is_empty():
			hud.set_starter_recommendations(_starter_recommended_items())
		_advance_tutorial(0)
	# The hint line waits for three seconds without input before it fades in.
	var moving := Input.get_vector("move_left", "move_right", "move_forward", "move_backward").length() > 0.1
	if moving or placement.is_active or hud.is_wish_open or hud.is_any_modal_open():
		hud.set_first_day_idle_reset()


func _on_keybindings_changed() -> void:
	Keybindings.apply()
	hud.refresh_keybindings()
	_persist_state()


func _on_comfort_changed(comfort: Dictionary) -> void:
	comfort_motion = "reduced" if str(comfort.get("motion", "full")) == "reduced" else "full"
	comfort_sensitivity = clampf(snappedf(float(comfort.get("sensitivity", 1.0)), 0.1), 0.5, 2.0)
	comfort_invert_y = bool(comfort.get("invertY", false))
	comfort_show_hands = bool(comfort.get("showHands", true))
	_apply_comfort()
	_persist_state()


func _apply_comfort() -> void:
	if player:
		player.apply_comfort(comfort_motion, comfort_sensitivity, comfort_invert_y, comfort_show_hands)
	if hud:
		hud.set_comfort_settings({"motion": comfort_motion, "sensitivity": comfort_sensitivity, "invertY": comfort_invert_y, "showHands": comfort_show_hands})


func _load_comfort(data: Variant) -> void:
	comfort_motion = "full"
	comfort_sensitivity = 1.0
	comfort_invert_y = false
	comfort_show_hands = true
	if data is Dictionary:
		var d: Dictionary = data
		comfort_motion = "reduced" if str(d.get("motion", "full")) == "reduced" else "full"
		var sens_v: Variant = d.get("sensitivity", 1.0)
		if sens_v is float or sens_v is int:
			comfort_sensitivity = clampf(snappedf(float(sens_v), 0.1), 0.5, 2.0)
		comfort_invert_y = bool(d.get("invertY", false))
		comfort_show_hands = bool(d.get("showHands", true))
	_apply_comfort()


func _enter_onboarding() -> void:
	journey_profile = JourneyProfile.create_default_profile()
	app_phase = "onboarding"
	player.movement_enabled = false
	player.set_pointer_locked(false)
	hud.set_site_select_ui("playing")
	hud.set_start_overlay_visible(false)
	_site_marker.visible = false
	_preview_camera.current = true
	var preview_biome := str(journey_profile.get("biome", "lakeside"))
	_apply_biome(preview_biome, true)
	var preview_weather := str(journey_profile.get("weather", "rain"))
	if BiomeConfig.is_valid_weather(preview_weather):
		time_weather.set_weather(preview_weather)
	hud.highlight_biome(preview_biome)
	hud.highlight_weather(preview_weather)
	hud.open_onboarding(journey_profile)


func _on_new_journey_clicked() -> void:
	_clear_world_progress()
	_enter_onboarding()


func _on_onboarding_preview_biome(biome_id: String) -> void:
	_apply_biome(biome_id, true)


func _on_onboarding_preview_weather(weather: String) -> void:
	if BiomeConfig.is_valid_weather(weather):
		time_weather.set_weather(weather)
		hud.highlight_weather(weather)


func _on_onboarding_preview_festival(festival_id: String) -> void:
	_apply_festival(festival_id, festival_id == "christmas")


func _on_onboarding_completed(profile: Dictionary) -> void:
	if hud.is_onboarding_open:
		hud.close_onboarding()
	_clear_world_progress()
	journey_profile = profile.duplicate(true)
	game_mode = str(journey_profile.get("mode", "story"))
	current_biome_id = str(journey_profile.get("biome", "lakeside"))
	if not BiomeConfig.is_valid_biome_id(current_biome_id):
		current_biome_id = "lakeside"

	camp_center = Vector2(0.0, 0.5)
	terrain.set_camp_center(camp_center)
	_apply_biome(current_biome_id, true)

	var season_mode := str(journey_profile.get("season_mode", "normal"))
	var chosen_fest := str(journey_profile.get("festival", "none")) if season_mode == "festival" else "none"
	if season_mode == "festival" and chosen_fest == "none":
		chosen_fest = "christmas"
		journey_profile["festival"] = "christmas"
	_apply_festival(chosen_fest, chosen_fest == "christmas")
	if season_mode != "festival":
		var chosen_weather := str(journey_profile.get("weather", current_biome.get("default_weather", "clear")))
		if BiomeConfig.is_valid_weather(chosen_weather):
			time_weather.set_weather(chosen_weather)
			hud.highlight_weather(chosen_weather)

	var title := JourneyProfile.generate_cabin_title(journey_profile)
	if game_mode == "story":
		camp_placed = true
		story_chapter = 0
		var ground_y := terrain.get_height_at(camp_center.x, camp_center.y)
		cabin.global_position = Vector3(camp_center.x, ground_y, camp_center.y)
		cabin.visible = true
		var chosen_style := JourneyProfile.get_recommended_house_style(journey_profile)
		journey_profile["house_style"] = chosen_style
		cabin.set_house_style(chosen_style)
		var renovate := _is_reboot_cabin_context()
		cabin.set_stage(2 if renovate else 0)
		if renovate:
			if not m5_slice and not legacy_m1_trial:
				v3_lifestyle = true
			journey_profile["renovating"] = true
			story_chapter = 2
			equipped_tool = "none"
			hud.highlight_tool(equipped_tool)
			_starter_active = false
			_sync_starter_guide()
			_sync_reboot_cleaning_to_cabin(true)
		if festival:
			festival.sync_to_cabin(cabin.global_position, cabin.visible, cabin.stage)
		if mailbox:
			mailbox.sync_to_cabin(cabin.global_position, cabin.visible, cabin_yaw, terrain)
		time_weather.set_roof_collider_pos(cabin.global_position)
		if renovate and v3_lifestyle:
			var spawn_pos := Vector3(camp_center.x + 3.0, 0.0, camp_center.y + 7.0)
			spawn_pos.y = terrain.get_height_at(spawn_pos.x, spawn_pos.z) + 0.05
			var to_cabin := cabin.global_position - spawn_pos
			to_cabin.y = 0.0
			player.reset_pose(spawn_pos, atan2(-to_cabin.x, -to_cabin.z), -0.03)
		else:
			player.reset_pose(cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.35), 0.0, -0.05)
		player.camera.current = true
		app_phase = "playing"
		player.movement_enabled = true
		player.set_pointer_locked(true)
		if v3_lifestyle and renovate:
			night_flags["v3_intro_phase"] = "arrived"
			night_flags["laogu_commission_offered"] = false
			phone_messages.clear()
		elif m5_slice and renovate:
			_play_walkie_talkie("laogu_return")
		if not renovate:
			_start_tutorial()
		_sync_hud_journey_mode()
		_persist_state()
		_refresh_quest_and_inventory()
		var open_note := (
			"按 Tab 选圣诞装饰，夜里留意雪橇声"
			if chosen_fest == "christmas"
			else "右上角显示当前任务，按 R 切换天气"
		)
		time_weather.time_of_day = DayCycle.MORNING_START
		time_weather.day_count = 0
		_sync_day_cycle()
		if renovate and v3_lifestyle:
			_start_v3_intro()
		elif renovate:
			hud.show_toast("修好木屋，接通电源")
		else:
			hud.show_chapter_banner("欢迎来到%s" % title, open_note)
	else:
		# Decoration Mode: pick camp site, then build any house & furniture with zero materials!
		camp_placed = false
		cabin.set_stage(-1)
		cabin.visible = false
		if festival:
			festival.sync_to_cabin(cabin.global_position, cabin.visible, cabin.stage)
		_sync_hud_journey_mode()
		_enter_site_aerial()


func _enter_site_aerial() -> void:
	app_phase = "site_aerial"
	player.movement_enabled = false
	player.set_pointer_locked(false)
	hud.set_start_overlay_visible(false)
	_preview_camera.current = true
	_site_marker.visible = true
	var sites: Array = current_biome.get("scenic_sites", [])
	_selected_site_index = clampi(_selected_site_index, 0, maxi(0, sites.size() - 1))
	hud.set_site_select_ui("site_aerial", sites, _selected_site_index, true)


func _on_site_anchor_selected(index: int) -> void:
	var sites: Array = current_biome.get("scenic_sites", [])
	if index < 0 or index >= sites.size():
		return
	_selected_site_index = index
	hud.set_site_select_ui("site_aerial", sites, _selected_site_index, true)


func _update_site_aerial_camera(dt: float) -> void:
	var sites: Array = current_biome.get("scenic_sites", [])
	var target_xz := Vector2(0.0, 0.5)
	if not sites.is_empty():
		var s: Dictionary = sites[clampi(_selected_site_index, 0, sites.size() - 1)]
		target_xz = s["pos"]
	var ty := terrain.get_height_at(target_xz.x, target_xz.y)
	var focus := Vector3(target_xz.x, ty + 0.3, target_xz.y)
	var orbit_x := sin(_elapsed * 0.28) * 3.5
	var desired_cam := Vector3(target_xz.x + orbit_x, ty + 11.5, target_xz.y + 14.5)
	_preview_camera.global_position = _preview_camera.global_position.lerp(desired_cam, minf(1.0, dt * 4.2))
	_preview_camera.look_at(focus + Vector3(0.0, 0.5, -2.5), Vector3.UP)

	_site_marker.global_position = Vector3(target_xz.x, ty + 0.14, target_xz.y)
	var pulse := 1.0 + sin(_elapsed * 3.2) * 0.06
	_site_marker.scale = Vector3(pulse, 1.0, pulse)
	_site_marker_mat.albedo_color = Color(0.98, 0.78, 0.36, 0.78)


func _on_site_confirm_aerial() -> void:
	var sites: Array = current_biome.get("scenic_sites", [])
	var target_xz := Vector2(0.0, 0.5)
	if not sites.is_empty():
		target_xz = sites[clampi(_selected_site_index, 0, sites.size() - 1)]["pos"]
	_confirm_camp_site(Vector3(target_xz.x, 0.0, target_xz.y))


func _enter_site_walking() -> void:
	app_phase = "site_walking"
	var sites: Array = current_biome.get("scenic_sites", [])
	var drop_xz := Vector2(0.0, 4.0)
	if not sites.is_empty():
		drop_xz = sites[clampi(_selected_site_index, 0, sites.size() - 1)]["pos"] + Vector2(0.0, 3.2)
	var dy := terrain.get_height_at(drop_xz.x, drop_xz.y)
	player.reset_pose(Vector3(drop_xz.x, dy + 0.15, drop_xz.y), 0.0, -0.08)
	player.camera.current = true
	player.movement_enabled = true
	player.set_pointer_locked(true)
	_site_marker.visible = true
	hud.set_site_select_ui("site_walking", [], 0, true)
	hud.show_toast("找块平地，按 [%s] 放下工作台" % Keybindings.label("interact"))


func _update_site_walking_preview() -> void:
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3(0.0, 0.0, -1.0)
	fwd = fwd.normalized()
	var cand_xz := Vector2(player.global_position.x + fwd.x * 3.6, player.global_position.z + fwd.z * 3.6)
	var cy := terrain.get_height_at(cand_xz.x, cand_xz.y)
	_walk_candidate_pos = Vector3(cand_xz.x, cy, cand_xz.y)
	_walk_candidate_valid = terrain.is_valid_camp_spot(_walk_candidate_pos)
	_site_marker.global_position = Vector3(cand_xz.x, cy + 0.14, cand_xz.y)
	var pulse := 1.0 + sin(_elapsed * 3.8) * 0.05
	_site_marker.scale = Vector3(pulse, 1.0, pulse)
	_site_marker_mat.albedo_color = Color(0.35, 0.94, 0.56, 0.80) if _walk_candidate_valid else Color(0.96, 0.36, 0.34, 0.80)
	hud.set_site_select_ui("site_walking", [], 0, _walk_candidate_valid)


func _confirm_camp_site(world_pos: Vector3) -> void:
	camp_center = Vector2(world_pos.x, world_pos.z)
	camp_placed = true
	terrain.set_camp_center(camp_center)
	terrain.set_biome(current_biome)
	scavenge.rebuild(terrain, current_biome, camp_center)

	var ground_y := terrain.get_height_at(camp_center.x, camp_center.y)
	cabin.global_position = Vector3(camp_center.x, ground_y, camp_center.y)
	cabin.visible = true
	cabin.set_stage(-1) # Camp-Only Mode: ONLY workbench + brass camp lantern, no house frame!
	if festival:
		festival.sync_to_cabin(cabin.global_position, cabin.visible, cabin.stage)
	time_weather.set_roof_collider_pos(cabin.global_position)

	_site_marker.visible = false
	hud.set_site_select_ui("playing")
	player.reset_pose(cabin.global_position + Vector3(0.0, 0.12, 0.55), 0.0, -0.06)
	player.camera.current = true
	app_phase = "playing"
	player.movement_enabled = true
	player.set_pointer_locked(true)
	audio.play_build()
	_start_tutorial()
	_sync_hud_journey_mode()
	_persist_state()
	_refresh_quest_and_inventory()
	var title := JourneyProfile.generate_cabin_title(journey_profile)
	hud.show_chapter_banner("营地已扎好：%s" % title, "按 Tab 选房子和家具，无需材料")


func _restore_story_target(recover_placed: bool = false) -> void:
	if m5_slice or _guiding_renovation():
		return
	if game_mode != "story" or not active_house_style_wish.is_empty() or not active_expansion_id.is_empty():
		return
	var chapters := JourneyProfile.get_story_chapters(journey_profile, current_biome)
	if recover_placed and active_wish.is_empty():
		# Old builds consumed the materials and saved the furniture but missed the chapter.
		var owned := {}
		for item in placed_items:
			if item is Dictionary and item.get("blueprint") is Dictionary:
				owned[CraftCatalog.catalog_id(item.blueprint)] = true
		while story_chapter < chapters.size() and owned.has(chapters[story_chapter].get("itemId", null)):
			story_chapter += 1
	if story_chapter >= chapters.size() or not active_wish.is_empty():
		return
	var ch: Dictionary = chapters[story_chapter]
	match ch.kind:
		"craft_item":
			active_wish = CraftCatalog.get_by_id(ch.itemId)
		"build_expansion":
			active_expansion_id = ch.expansionId


func _advance_story_if_matching(completed_kind: String, target_id: String = "") -> bool:
	if m5_slice or game_mode != "story":
		return false
	var chapters := JourneyProfile.get_story_chapters(journey_profile, current_biome)
	if story_chapter >= chapters.size():
		return false
	var ch: Dictionary = chapters[story_chapter]
	if str(ch.get("kind", "")) != completed_kind:
		return false
	if completed_kind == "craft_item" and str(ch.get("itemId", "")) != target_id:
		return false
	if completed_kind == "build_expansion" and str(ch.get("expansionId", "")) != target_id:
		return false

	hud.show_chapter_banner(str(ch.get("completeTitle", "进度完成")), str(ch.get("completeNote", "")))
	story_chapter += 1

	# Auto-dispatch next story chapter target!
	if story_chapter < chapters.size():
		_restore_story_target()
	else:
		# All story chapters completed -> ask player if they want to switch to Decoration Mode!
		var style_def: Dictionary = JourneyProfile.HOUSE_STYLE_DEFS.get(cabin.house_style, {})
		var house_name := str(style_def.get("name", JourneyProfile.generate_cabin_title(journey_profile)))
		player.movement_enabled = false
		player.set_pointer_locked(false)
		hud.open_story_complete_prompt(house_name)
	_sync_hud_journey_mode()
	return true


func _on_story_switch_to_decorate() -> void:
	clear_placement_undo_history()
	flower_wish = {}
	game_mode = "free_build"
	journey_profile["mode"] = "free_build"
	active_wish = {}
	active_expansion_id = ""
	active_house_style_wish = ""
	player.movement_enabled = true
	player.set_pointer_locked(true)
	_sync_hud_journey_mode()
	_persist_state()
	_refresh_quest_and_inventory()
	hud.show_toast("装修模式已开启，按 Tab 建造")


func _on_story_keep_playing() -> void:
	player.movement_enabled = true
	player.set_pointer_locked(true)
	_sync_hud_journey_mode()
	_persist_state()
	_refresh_quest_and_inventory()
	hud.show_toast("已解锁全部图鉴")


func _on_update_action_clicked() -> void:
	if updater.update_downloaded:
		_persist_state()
		updater.apply_and_restart()
	elif not updater.remote_info.is_empty() and updater._is_remote_newer(updater.remote_info):
		hud.set_update_ui("正在通过%s下载热更新包..." % updater.get_active_route_name(), "下载中...", true, true)
		updater.start_download_update()
	else:
		hud.set_update_ui("版本 %s，正在检查更新" % updater.get_version_label(), "检查中...", true, false)
		updater.check_for_updates()


func _on_update_check_finished(has_update: bool, r_info: Dictionary, err_msg: String) -> void:
	if not err_msg.is_empty():
		hud.set_update_ui("版本 %s，暂时无法检查更新" % updater.get_version_label(), "重新检查", false, false)
		return
	if has_update:
		var new_ver := str(r_info.get("version", "新版本"))
		var pck_sz := int(r_info.get("pckSize", 0))
		var sz_hint := "（约 %.1f MB）" % (float(pck_sz) / 1048576.0) if pck_sz > 0 else ""
		hud.set_update_ui("新版本 v%s，下载源%s%s" % [new_ver, updater.get_active_route_name(), sz_hint], "一键热更新", false, true)
		hud.show_toast("按 [Esc] 选择「一键热更新」安装 v%s" % new_ver)
	else:
		hud.set_update_ui("已是最新版本 %s" % updater.get_version_label(), "检查更新", false, false)


func _on_update_route_switched(route_name: String, reason: String) -> void:
	hud.set_update_ui("%s..." % reason, "切换线路", true, true)
	hud.show_toast("热更新已自动切换至%s" % route_name)


func _on_update_download_progress(received_bytes: int, total_bytes: int) -> void:
	var route_name := updater.get_active_route_name()
	var spd := updater.get_download_speed_bps()
	var spd_str := ""
	if spd >= 1048576.0:
		spd_str = "    %.1f MB/s" % (spd / 1048576.0)
	elif spd >= 1024.0:
		spd_str = "    %.0f KB/s" % (spd / 1024.0)
	if total_bytes > 0:
		var pct := int(roundf(float(received_bytes) / float(total_bytes) * 100.0))
		var mb_rec := float(received_bytes) / 1048576.0
		var mb_tot := float(total_bytes) / 1048576.0
		hud.set_update_ui("%s下载中：%.1f / %.1f MB (%d%%)%s" % [route_name, mb_rec, mb_tot, clampi(pct, 0, 100), spd_str], "下载中...", true, true)
	else:
		var mb_rec := float(received_bytes) / 1048576.0
		hud.set_update_ui("%s下载中：%.1f MB%s..." % [route_name, mb_rec, spd_str], "下载中...", true, true)


func _on_update_ready(r_info: Dictionary) -> void:
	var new_ver := str(r_info.get("version", "新版本"))
	hud.set_update_ui("v%s 已下载，重启后生效" % new_ver, "立即重启生效", false, true)
	hud.show_toast("v%s 已下载，选择「立即重启生效」" % new_ver)


func _on_update_failed(reason: String) -> void:
	hud.set_update_ui("更新失败：%s" % reason, "重试更新", false, false)
	hud.show_toast("更新失败：%s" % reason)


func _update_mobile_viewport_scale() -> void:
	var win := get_window()
	if win == null:
		return
	var win_size := Vector2(DisplayServer.window_get_size())
	if win_size.x <= 1.0 or win_size.y <= 1.0:
		return
	var is_touch := (touch_controls != null and touch_controls.is_touch_device) or DisplayServer.is_touchscreen_available()
	var is_portrait := win_size.y > win_size.x
	var target_scale := 1.0
	if OS.has_feature("web") and (is_touch or minf(win_size.x, win_size.y) < 760.0):
		if is_portrait:
			# Portrait phone with stretch=expand scales width to 1280px by default (making buttons tiny).
			# Raise content_scale_factor so logical width stays ~560px with large thumb-friendly buttons.
			target_scale = 2.25
		else:
			# Landscape phone: lift UI scale so touch controls and Chinese labels are large, crisp and easy to tap.
			target_scale = 1.52
	if absf(win.content_scale_factor - target_scale) > 0.03:
		win.content_scale_factor = target_scale
	if player and player.camera:
		player.camera.fov = 78.0 if (is_portrait and is_touch) else 70.0


func _enter_cabin_edit() -> void:
	if _hands_busy():
		return
	if not cabin.visible or cabin.stage < 0:
		hud.show_toast("请先完成选址或建造房屋后再编辑位置与朝向")
		return
	if app_phase == "cabin_edit":
		return
	if player.is_resting:
		player.exit_rest(true)
	if placement.is_active:
		placement.cancel(true)
	if hud.is_wish_open:
		hud.close_wish()
	hud.set_start_overlay_visible(false)

	app_phase = "cabin_edit"
	player.movement_enabled = false
	player.set_pointer_locked(false)
	_edit_orig_pos = cabin.global_position
	_edit_orig_yaw = cabin_yaw
	_edit_target_pos = _edit_orig_pos
	_edit_target_yaw = _edit_orig_yaw
	_edit_dragging = false
	_edit_valid = _is_cabin_edit_pos_valid(_edit_target_pos)
	_preview_camera.current = true
	hud.set_cabin_edit_ui(true, _edit_valid, int(roundf(rad_to_deg(_edit_target_yaw))))


func _is_cabin_edit_pos_valid(world_pos: Vector3) -> bool:
	if absf(world_pos.x) > 36.0 or absf(world_pos.z) > 36.0:
		return false
	if terrain.is_deep_water(world_pos.x, world_pos.z):
		return false
	# Sample 4 corners of the cabin footprint to avoid overlapping water
	var corners: Array[Vector2] = [
		Vector2(-3.2, -2.8),
		Vector2(3.2, -2.8),
		Vector2(-3.2, 2.8),
		Vector2(3.2, 2.8),
	]
	for c: Vector2 in corners:
		var rc := c.rotated(-_edit_target_yaw)
		if terrain.is_deep_water(world_pos.x + rc.x, world_pos.z + rc.y):
			return false
	return true


func _rotate_cabin_edit(delta_deg: float) -> void:
	if app_phase != "cabin_edit":
		return
	_edit_target_yaw = wrapf(_edit_target_yaw + deg_to_rad(delta_deg), -PI, PI)
	cabin.rotation.y = _edit_target_yaw
	_edit_valid = _is_cabin_edit_pos_valid(_edit_target_pos)
	hud.set_cabin_edit_ui(true, _edit_valid, int(roundf(rad_to_deg(_edit_target_yaw))))


func _drag_cabin_to_screen_pos(screen_pos: Vector2) -> void:
	if app_phase != "cabin_edit" or _preview_camera == null:
		return
	var ray_orig := _preview_camera.project_ray_origin(screen_pos)
	var ray_dir := _preview_camera.project_ray_normal(screen_pos)
	if absf(ray_dir.y) < 0.02:
		return
	var plane_y := _edit_target_pos.y
	var t := (plane_y - ray_orig.y) / ray_dir.y
	if t <= 0.0 or t > 140.0:
		return
	var hit := ray_orig + ray_dir * t
	var nx := clampf(hit.x, -36.0, 36.0)
	var nz := clampf(hit.z, -36.0, 36.0)
	var ny := terrain.get_height_at(nx, nz)
	_edit_target_pos = Vector3(nx, ny, nz)
	_edit_valid = _is_cabin_edit_pos_valid(_edit_target_pos)
	hud.set_cabin_edit_ui(true, _edit_valid, int(roundf(rad_to_deg(_edit_target_yaw))))


func _update_cabin_edit(dt: float) -> void:
	# Smooth WASD / Arrow key nudging while in house edit mode
	var f_in := Input.get_axis("move_backward", "move_forward")
	var r_in := Input.get_axis("move_left", "move_right")
	if absf(f_in) > 0.05 or absf(r_in) > 0.05:
		var move_spd := 9.5
		var nx := clampf(_edit_target_pos.x + r_in * move_spd * dt, -36.0, 36.0)
		var nz := clampf(_edit_target_pos.z - f_in * move_spd * dt, -36.0, 36.0)
		var ny := terrain.get_height_at(nx, nz)
		_edit_target_pos = Vector3(nx, ny, nz)
		_edit_valid = _is_cabin_edit_pos_valid(_edit_target_pos)
		hud.set_cabin_edit_ui(true, _edit_valid, int(roundf(rad_to_deg(_edit_target_yaw))))

	cabin.global_position = cabin.global_position.lerp(_edit_target_pos, minf(1.0, dt * 12.0))
	cabin.rotation.y = lerp_angle(cabin.rotation.y, _edit_target_yaw, minf(1.0, dt * 12.0))

	# Elevated angled preview camera tracking the cabin smoothly
	var desired_cam := _edit_target_pos + Vector3(0.0, 12.5, 14.5)
	_preview_camera.global_position = _preview_camera.global_position.lerp(desired_cam, minf(1.0, dt * 6.0))
	_preview_camera.look_at(_edit_target_pos + Vector3(0.0, 1.4, 0.0), Vector3.UP)


func _confirm_cabin_edit() -> void:
	if app_phase != "cabin_edit":
		return
	if not _edit_valid:
		hud.show_toast("此处靠近水域或超出范围，请先移动到平整陆地")
		return

	var new_pos := _edit_target_pos
	var delta_yaw := _edit_target_yaw - _edit_orig_yaw
	cabin_yaw = _edit_target_yaw
	camp_center = Vector2(new_pos.x, new_pos.z)

	# Re-flatten terrain pad under the new cabin location
	terrain.set_camp_center(camp_center)
	terrain.set_biome(current_biome)
	scavenge.rebuild(terrain, current_biome, camp_center)

	var ground_y := terrain.get_height_at(camp_center.x, camp_center.y)
	new_pos.y = ground_y
	cabin.global_position = new_pos
	cabin.rotation.y = cabin_yaw

	# Relocate & rotate placed furniture inside / immediately around the cabin together
	for item_v in placed_items:
		if item_v is Dictionary:
			var item: Dictionary = item_v
			var pos_arr: Array = item.get("position", [])
			if pos_arr.size() >= 3:
				var old_p := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
				if Vector2(old_p.x - _edit_orig_pos.x, old_p.z - _edit_orig_pos.z).length() <= 10.5:
					var rel := old_p - _edit_orig_pos
					var new_rel := rel.rotated(Vector3.UP, delta_yaw)
					var moved_p := new_pos + new_rel
					var new_rot := float(item.get("rotationY", 0.0)) + delta_yaw
					item["position"] = [moved_p.x, moved_p.y, moved_p.z]
					item["rotationY"] = new_rot
					var inst_id := str(item.get("instanceId", ""))
					var pnode := placement.get_placed_node(inst_id)
					if pnode:
						pnode.global_position = moved_p
						pnode.rotation.y = new_rot

	if festival:
		festival.sync_to_cabin(cabin.global_position, cabin.visible, cabin.stage, cabin_yaw)
	if mailbox:
		mailbox.sync_to_cabin(cabin.global_position, cabin.visible, cabin_yaw, terrain)
	_sync_reboot_cleaning_to_cabin(true)
	time_weather.set_roof_collider_pos(cabin.global_position, cabin_yaw)

	_edit_dragging = false
	hud.set_cabin_edit_ui(false)
	var spawn_offset := Vector3(0.0, Cabin.FLOOR_Y + 0.08, 0.45).rotated(Vector3.UP, cabin_yaw)
	player.reset_pose(cabin.global_position + spawn_offset, cabin_yaw, -0.05)
	player.camera.current = true
	app_phase = "playing"
	player.movement_enabled = true
	player.set_pointer_locked(true)
	audio.play_build()
	_persist_state()
	_refresh_quest_and_inventory()
	hud.show_toast("房屋和家具已搬好（朝向 %d°）" % int(roundf(rad_to_deg(cabin_yaw))))


func _cancel_cabin_edit() -> void:
	if app_phase != "cabin_edit":
		return
	cabin.global_position = _edit_orig_pos
	cabin.rotation.y = _edit_orig_yaw
	_edit_dragging = false
	hud.set_cabin_edit_ui(false)
	player.camera.current = true
	app_phase = "playing"
	player.movement_enabled = true
	player.set_pointer_locked(true)
	hud.show_toast("已取消房屋位置编辑")


func _on_select_quality(preset_id: String) -> void:
	_apply_graphics_quality(preset_id, true)
	_persist_state()


func _apply_graphics_quality(preset_id: String, show_feedback: bool = false) -> void:
	if preset_id != "high" and preset_id != "balanced" and preset_id != "low":
		preset_id = "balanced"
	graphics_quality = preset_id

	var vp := get_viewport()
	var is_web := OS.has_feature("web")
	var label := "均衡"

	match preset_id:
		"high":
			label = "精致（原生分辨率，SSAO，体积雾）"
			if vp and not is_web:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = 1.0
				vp.msaa_3d = Viewport.MSAA_4X
			if not is_web:
				RenderingServer.directional_shadow_atlas_set_size(4096, true)
			if terrain:
				terrain.set_grass_density_scale(1.0)
		"low":
			label = "流畅（FSR 67%，关闭 SSAO）"
			if vp and not is_web:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
				vp.scaling_3d_scale = 0.67
				vp.fsr_sharpness = 0.35
				vp.msaa_3d = Viewport.MSAA_DISABLED
			if not is_web:
				RenderingServer.directional_shadow_atlas_set_size(1024, true)
			if terrain:
				terrain.set_grass_density_scale(0.24)
		_:
			label = "均衡（FSR 2.2 80%，轻度 SSAO）"
			if vp and not is_web:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
				vp.scaling_3d_scale = 0.80
				vp.fsr_sharpness = 0.20
				vp.msaa_3d = Viewport.MSAA_DISABLED
			if not is_web:
				RenderingServer.directional_shadow_atlas_set_size(2048, true)
			if terrain:
				terrain.set_grass_density_scale(0.58)

	if time_weather:
		time_weather.apply_quality_preset(preset_id)
	if cabin:
		cabin.set_quality_level(preset_id)
	if hud:
		hud.highlight_quality(preset_id)
		if show_feedback:
			hud.show_toast("画质预设已切换：%s" % label)


func _on_select_tool(tool_id: String) -> void:
	if tool_id != "none" and _hands_busy():
		return
	if tool_id != "none" and not BackpackData.TOOL_DEFS.has(tool_id):
		return
	equipped_tool = tool_id
	player.set_equipped_tool(tool_id if game_mode == "story" else "none")
	_scrub_button_down = false
	_hammer_button_down = false
	_hammer_buffer = 0.0
	player.roller_rolling = false
	if tool_id == "roller":
		var active_paint = commission.shed_paint if _at_shed() else paint
		if active_paint != null and active_paint.COLORS.has(active_paint.shade):
			player.set_roller_color(active_paint.COLORS[active_paint.shade][1])
	hud.highlight_tool(tool_id)
	audio.play_switch_click(tool_id == "flashlight")
	if not hud.is_backpack_open:
		if tool_id == "none":
			hud.show_toast("已收起工具（空手）")
		elif tool_id == "hammer":
			hud.show_toast("对准松动的木板，按住左键敲击" if commission.pier_active() and commission.on_pier(player.position.x, player.position.z) else "对准破损处，按住左键敲击")
		elif tool_id == "roller":
			hud.show_toast("按住左键刷墙，%s 换色" % Keybindings.label("recolor"))
		elif tool_id == "mop":
			hud.show_toast("按住左键擦洗污渍")
		else:
			hud.show_toast("已手持：%s" % BackpackData.get_tool_name(tool_id))


func _cycle_tool(step: int) -> void:
	var order: Array[String] = (
		["flashlight", "mop", "hammer", "roller", "none"]
		if v3_lifestyle
		else ["axe", "pickaxe", "crowbar", "flashlight", "mop", "hammer", "roller", "none"]
	)
	var idx := order.find(equipped_tool)
	if idx < 0:
		idx = 0
	var next_idx := (idx + step + order.size()) % order.size()
	_on_select_tool(order[next_idx])


func _handle_scavenge_hit(node: Dictionary) -> void:
	if _hands_busy():
		return
	var req_tool := str(node.get("required_tool", ""))
	var verb := str(node.get("action_verb", "采集"))
	var node_name := str(node.get("name", "此处旧物"))
	if not req_tool.is_empty() and game_mode == "story" and equipped_tool != req_tool:
		var tdef := BackpackData.get_tool_def(req_tool)
		audio.play_switch_click(false)
		hud.show_toast("按 [%d] 换%s，%s%s" % [int(tdef["slot"]), str(tdef["name"]), verb, node_name])
		return

	if not req_tool.is_empty() and game_mode == "story":
		player.trigger_tool_swing(_resource_contact.bind(node, false))
		return
	_collect_node(node)


func _resource_contact(target: Dictionary, wild: bool) -> bool:
	if equipped_tool != target.get("required_tool", "axe"):
		return false
	var forward := -player.camera.global_basis.z
	if wild:
		if not is_same(target, terrain.get_nearest_harvestable_resource(player.global_position, forward)):
			return false
		_collect_wild(target)
	else:
		if not is_same(target, scavenge.get_nearest_interactable(player.global_position, forward, true)):
			return false
		_collect_node(target)
	return true


func _collect_node(node: Dictionary) -> void:
	var req_tool := str(node.get("required_tool", ""))
	var verb := str(node.get("action_verb", "采集"))
	var node_name := str(node.get("name", "此处旧物"))
	if not req_tool.is_empty():
		audio.play_tool_hit(req_tool)
	var res := scavenge.hit_node(node, req_tool)
	if res.is_empty():
		return

	if not bool(res.get("completed", false)):
		hud.show_toast("%s%s    %d / %d" % [verb, node_name, int(res["hitsDone"]), int(res["hitsNeeded"])])
		return
	_today_scavenges += 1
	var scav_node_id := str(res.get("nodeId", ""))
	if not scav_node_id.is_empty():
		var visited_nodes: Array = journal_stats.get("visitedScavenge", [])
		if not visited_nodes.has(scav_node_id):
			visited_nodes.append(scav_node_id)
			journal_stats["visitedScavenge"] = visited_nodes
		var clue: Dictionary = journal_stats.get("morningClue", {})
		if not clue.is_empty() and str(clue.get("nodeId", "")) == scav_node_id and not bool(clue.get("visited", false)):
			clue["visited"] = true
			journal_stats["morningClue"] = clue
			hud.show_toast("找到了纸条上说的%s" % str(clue.get("nodeName", node_name)))

	var awarded: Array = res.get("awarded", [])
	var parts: PackedStringArray = []
	for item_v in awarded:
		if item_v is Dictionary:
			var mat_id := str(item_v["materialId"])
			var cnt := int(item_v.get("count", 1))
			inventory[mat_id] = int(inventory.get(mat_id, 0)) + cnt
			parts.append("%s+%d" % [str(item_v["label"]), cnt])

	var relic_id := str(res.get("relicId", ""))
	if not relic_id.is_empty() and BackpackData.RELIC_DEFS.has(relic_id):
		var relics: Array = journal_stats.get("relics", [])
		if not relics.has(relic_id):
			relics.append(relic_id)
			journal_stats["relics"] = relics
			hud.update_backpack_relics(relics)
			parts.append("奇物%s" % str(BackpackData.RELIC_DEFS[relic_id]["name"]))

	journal_stats["gatherCompletions"] = int(journal_stats.get("gatherCompletions", 0)) + 1
	# Legacy stat keys are kept for save compatibility with older mailboxes.
	var stat_key := str(res.get("journalStat", ""))
	if not stat_key.is_empty():
		journal_stats[stat_key] = int(journal_stats.get(stat_key, 0)) + 1
	if not relic_id.is_empty():
		audio.play_gift_open()
	else:
		audio.play_pickup()

	_persist_state()
	_refresh_quest_and_inventory()
	if game_mode == "story":
		_advance_tutorial(1)

	if bool(res.get("handPickup", false)):
		if str(res.get("kind", "")) == "weather_relic":
			hud.show_toast("在雪里找到%s" % "、".join(parts))
		else:
			hud.show_toast("在岸边捡到%s" % "、".join(parts))
	else:
		hud.show_toast("%s%s，获得%s" % [verb, str(res.get("nodeName", node_name)), "、".join(parts)])


func _handle_stoke_interact() -> void:
	var target := _get_current_interact_target()
	if target.is_empty():
		return
	var kind := str(target.get("kind", ""))
	var is_campfire := kind == "campfire"
	var is_fireplace := false
	var f_item: Dictionary = {}
	var f_name := ""
	var inst_id := ""
	if kind == "furniture":
		f_item = target["item"]
		is_fireplace = _get_furniture_action_kind(f_item) == "fireplace"
		f_name = str(f_item.get("blueprint", {}).get("name", "壁炉"))
		inst_id = str(f_item.get("instanceId", ""))
	if not is_campfire and not is_fireplace:
		return

	var burning := cabin.campfire_lit if is_campfire else bool(f_item.get("isLit", true))
	if not burning:
		hud.show_toast("先按 [%s] 点燃%s再添柴" % [Keybindings.label("interact"), "院前篝火" if is_campfire else f_name])
		return
	if int(inventory.get("driftwood", 0)) < 1:
		hud.show_toast("去倒木堆找 1 份浮木")
		return

	inventory["driftwood"] = int(inventory.get("driftwood", 0)) - 1
	if is_campfire:
		cabin.stoke_campfire(75.0)
	else:
		placement.boost_placed_fire(inst_id, 75.0)
		_note_night_use("fireplace")
	journal_stats["stokeCount"] = int(journal_stats.get("stokeCount", 0)) + 1
	audio.play_pickup()
	hud.update_inventory(inventory)
	_persist_state()
	_evaluate_and_sync_journal()
	if is_campfire:
		hud.show_toast("已添 1 份浮木")
	else:
		hud.show_toast("给%s添了 1 份浮木" % f_name)


func _handle_wild_harvest_hit(entry: Dictionary) -> void:
	var req_tool := str(entry.get("required_tool", "axe"))
	var verb := "砍伐" if req_tool == "axe" else "开采"
	if game_mode == "story" and equipped_tool != req_tool:
		var tdef := BackpackData.get_tool_def(req_tool)
		audio.play_switch_click(false)
		hud.show_toast("按 [%d] 换%s，%s%s" % [int(tdef["slot"]), str(tdef["name"]), verb, str(entry.get("name", "资源"))])
		return

	if game_mode == "story":
		player.trigger_tool_swing(_resource_contact.bind(entry, true))
		return
	_collect_wild(entry)


func _collect_wild(entry: Dictionary) -> void:
	var req_tool := str(entry.get("required_tool", "axe"))
	var verb := "砍伐" if req_tool == "axe" else "开采"
	audio.play_tool_hit(req_tool)
	var res := terrain.hit_harvestable_resource(entry)
	if res.is_empty():
		return

	var debris_col := Color(0.68, 0.48, 0.28) if req_tool == "axe" else Color(0.62, 0.66, 0.70)
	var hit_pos: Vector3 = res["pos"]
	scavenge.spawn_burst(hit_pos, debris_col, 16 if bool(res.get("completed", false)) else 8)

	if not bool(res.get("completed", false)):
		hud.show_toast("%s%s（剩余 %d / %d 下）" % [verb, str(res["name"]), int(res["hp"]), int(res["maxHp"])])
		return

	var mat_id := str(res["materialId"])
	var cnt := int(res.get("count", 2))
	inventory[mat_id] = int(inventory.get(mat_id, 0)) + cnt
	journal_stats["gatherCompletions"] = int(journal_stats.get("gatherCompletions", 0)) + 1
	_today_scavenges += 1
	audio.play_pickup()
	_persist_state()
	_refresh_quest_and_inventory()
	if game_mode == "story":
		_advance_tutorial(1)
	hud.show_toast("砍倒%s，获得%s ×%d" % [str(res["name"]), CraftApi.get_material_name(mat_id), cnt] if req_tool == "axe" else "敲碎%s，获得%s ×%d" % [str(res["name"]), CraftApi.get_material_name(mat_id), cnt])


func _on_mailbox_claim() -> void:
	if mailbox == null or not hud.is_mailbox_open:
		return
	if mailbox.has_letter(journal_stats):
		journal_stats["pressedFlower"] = true
		audio.play_gift_open()
		_persist_state()
		_refresh_quest_and_inventory()
		hud.close_mailbox()
		hud.show_toast("在图鉴的%s里选「松林压花画」挂上" % ("绿植墙饰" if hud.story_completed else "湖畔散步"))
		return
	var rewards := mailbox.claim_current_order(journal_stats)
	if rewards.is_empty():
		return
	var parts: PackedStringArray = []
	for r: Dictionary in rewards:
		var mat_id := str(r["materialId"])
		var cnt := int(r.get("count", 1))
		inventory[mat_id] = int(inventory.get(mat_id, 0)) + cnt
		parts.append("%s+%d" % [CraftApi.get_material_name(mat_id), cnt])
	audio.play_gift_open()
	_persist_state()
	_refresh_quest_and_inventory()
	hud.close_mailbox()
	hud.show_toast("已收下旅人回礼并存入背包：%s" % "、".join(parts))


func _on_modal_closed() -> void:
	if v3_lifestyle and app_phase == "playing" and bool(night_flags.get("house_file_read", false)) and _v3_intro_phase() in ["arrived", "entered"]:
		night_flags["v3_intro_phase"] = "settled"
		hud.show_monologue("屋里太乱了，先清走垃圾、擦亮窗户、把电通上，让这里像个家", 5.2)
		_refresh_quest_and_inventory()
		_persist_state()
	if not _v3_intro_active and (computer_ui == null or not computer_ui.is_open):
		player.movement_enabled = true
		hud.set_start_overlay_visible(false)
		player.set_pointer_locked(true)
