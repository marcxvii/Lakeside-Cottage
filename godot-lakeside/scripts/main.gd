extends Node3D

const SAVE_PATH := "user://save_data.json"

const MAIN_QUEST_1_REQS: Array[Dictionary] = [
	{"materialId": "driftwood", "count": 4, "locationHint": "松林倒木堆"},
]

const MAIN_QUEST_2_REQS: Array[Dictionary] = [
	{"materialId": "salvaged_glass", "count": 2, "locationHint": "湖边船屋 / 溪畔木棚"},
	{"materialId": "driftwood", "count": 2, "locationHint": "松林倒木堆"},
]

var time_weather: TimeWeather
var terrain: TerrainLake
var cabin: Cabin
var scavenge: ScavengePoints
var footprints: SnowFootprints
var player: PlayerController
var placement: PlacementSystem
var audio: AmbientAudio
var craft_api: CraftApi
var hud: Hud

var current_biome_id: String = "snowy_mountain"
var current_biome: Dictionary = {}
var inventory: Dictionary = {}
var active_wish: Dictionary = {}
var active_expansion_id: String = ""
var placed_items: Array = []

var _elapsed: float = 0.0
var _save_timer: float = 0.0
var _chime_timer: float = 11.0
var _pending_placement_bp: Dictionary = {}
var _relocating_item: Dictionary = {}


func _ready() -> void:
	# Allow shrinking to a cozy desktop companion window
	get_window().min_size = Vector2i(480, 300)

	var saved := _load_save_data()
	current_biome_id = str(saved.get("biomeId", "snowy_mountain")) if not saved.is_empty() else "snowy_mountain"
	if not BiomeConfig.is_valid_biome_id(current_biome_id):
		current_biome_id = "snowy_mountain"
	current_biome = BiomeConfig.get_biome(current_biome_id)

	# Instantiate all modular systems procedurally
	time_weather = TimeWeather.new()
	add_child(time_weather)
	time_weather.set_biome(current_biome, true)

	terrain = TerrainLake.new()
	add_child(terrain)
	terrain.set_biome(current_biome)

	cabin = Cabin.new()
	add_child(cabin)
	cabin.set_roof_snow(bool(current_biome.get("has_roof_snow", false)))

	scavenge = ScavengePoints.new()
	add_child(scavenge)
	scavenge.rebuild(terrain, current_biome)

	footprints = SnowFootprints.new()
	add_child(footprints)

	player = PlayerController.new()
	add_child(player)
	player.water_blocker_callable = Callable(self, "_is_water_blocked_for_player")
	player.rest_state_changed.connect(_on_rest_state_changed)
	player.reset_pose(Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.35), 0.0, -0.05)

	placement = PlacementSystem.new()
	add_child(placement)
	placement.setup(player.camera)
	placement.item_confirmed.connect(_on_placement_confirmed)
	placement.placement_cancelled.connect(_on_placement_cancelled)

	audio = AmbientAudio.new()
	add_child(audio)

	craft_api = CraftApi.new()
	add_child(craft_api)
	craft_api.blueprint_generated.connect(_on_blueprint_generated)

	hud = Hud.new()
	add_child(hud)
	hud.start_clicked.connect(_on_start_clicked)
	hud.quit_clicked.connect(func() -> void:
		_persist_state()
		get_tree().quit()
	)
	hud.biome_selected.connect(_on_select_biome)
	hud.weather_selected.connect(_on_select_weather)
	hud.wish_submitted.connect(_on_wish_submitted)
	hud.wish_closed.connect(_on_wish_closed)
	hud.expansion_wished.connect(_on_expansion_wished)
	hud.catalog_item_selected.connect(_on_catalog_item_selected)

	player.pointer_lock_changed.connect(func(locked: bool) -> void:
		if not hud.is_wish_open:
			hud.set_start_overlay_visible(not locked)
	)

	# Initialize game state & restore save if available
	inventory = CraftApi.create_empty_inventory()
	if not saved.is_empty():
		cabin.set_stage(int(saved.get("cabinStage", 0)))
		cabin.set_door_open(bool(saved.get("doorOpen", false)))
		cabin.set_campfire_lit(bool(saved.get("campfireLit", true)))
		var saved_inv: Variant = saved.get("inventory", {})
		if saved_inv is Dictionary:
			for k in CraftApi.MATERIAL_IDS:
				inventory[k] = int(saved_inv.get(k, 0))
		var saved_wish: Variant = saved.get("activeWish", null)
		if saved_wish is Dictionary:
			active_wish = saved_wish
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
		time_weather.time_of_day = float(saved.get("timeOfDay", current_biome["default_time_of_day"]))
		var saved_weather := str(saved.get("weather", current_biome["default_weather"]))
		if BiomeConfig.is_valid_weather(saved_weather):
			time_weather.set_weather(saved_weather)

	hud.highlight_biome(current_biome_id)
	hud.highlight_weather(time_weather.weather)
	hud.set_start_overlay_visible(true)
	_refresh_quest_and_inventory()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_elapsed += dt

	var has_roof := cabin.stage >= 1
	time_weather.update_weather(dt, player.global_position, has_roof)

	var inside := cabin.is_inside(player.global_position)
	var is_sheltered := inside and cabin.stage == 2 and not cabin.door_open
	var is_partially_sheltered := inside and cabin.stage >= 1 and not is_sheltered

	var night_factor := time_weather.get_night_factor()
	cabin.update_cabin(dt, _elapsed, night_factor, is_sheltered, time_weather.weather)
	scavenge.update_points(dt, _elapsed)
	terrain.update_water(_elapsed, time_weather.get_sun_direction(), time_weather.get_sky_horizon_color(), night_factor)
	placement.update_placed_animations(dt, audio.is_vinyl_playing)

	# Snow footprints in snowy biome or snowfall
	var is_snowy := current_biome_id == "snowy_mountain" or time_weather.weather == "snow"
	var on_wood_area := inside or cabin.is_on_deck(player.global_position)
	footprints.update_footprints(dt, player.global_position, player.rotation.y, player.is_on_floor() and not player.is_resting, on_wood_area, is_snowy, terrain)

	# Ambient porch wind chime triggered softly by breeze
	_chime_timer -= dt * (1.45 if time_weather.weather == "rain" or time_weather.weather == "snow" else 1.0)
	if _chime_timer <= 0.0:
		_chime_timer = randf_range(14.0, 25.0)
		var chime_dist := player.global_position.distance_to(Cabin.WIND_CHIME_POS)
		if chime_dist < 18.0:
			cabin.ring_wind_chime(0.55)
			audio.play_wind_chime(is_sheltered or chime_dist > 8.5)

	audio.update_acoustics(
		dt,
		is_sheltered,
		is_partially_sheltered,
		time_weather.weather,
		current_biome.get("water_mode", "lake") == "stream"
	)

	if player.is_resting:
		hud.set_prompt("")
	elif placement.is_active:
		placement.update_preview()
		hud.set_prompt("")
	elif player.is_pointer_locked and not hud.is_wish_open:
		_update_interaction_prompt()
	else:
		hud.set_prompt("")

	hud.update_status(time_weather.get_time_label(), is_sheltered)

	_save_timer += dt
	if _save_timer > 8.0:
		_save_timer = 0.0
		_persist_state()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey

		# F2: toggle Always-on-Top (great for keeping the cozy cabin in a corner while working)
		if key.keycode == KEY_F2:
			get_viewport().set_input_as_handled()
			var win := get_window()
			win.always_on_top = not win.always_on_top
			hud.show_toast("已开启窗口置顶（Always on Top）" if win.always_on_top else "已取消窗口置顶")
			return

		# Shift + Backspace: reset save
		if key.shift_pressed and key.keycode == KEY_BACKSPACE:
			get_viewport().set_input_as_handled()
			_reset_save()
			return

		# Tab: toggle AI Wish modal
		if key.keycode == KEY_TAB:
			get_viewport().set_input_as_handled()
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
				hud.open_wish()
			return

		# Escape: close wish, cancel placement, or toggle start/pause overlay
		if key.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if hud.is_wish_open:
				hud.close_wish()
			elif placement.is_active:
				placement.cancel(true)
			elif player.is_pointer_locked:
				player.set_pointer_locked(false)
			else:
				player.set_pointer_locked(true)
			return

		if hud.is_wish_open or not player.is_pointer_locked:
			return

		# Resting mode: Space or E stands up gracefully
		if player.is_resting:
			if key.keycode == KEY_E or key.keycode == KEY_SPACE:
				player.exit_rest(true)
				return
			# Allow T/R while resting to enjoy changing time & weather from your chair!
			if key.keycode != KEY_T and key.keycode != KEY_R:
				return

		# Placement mode keys
		if placement.is_active:
			if key.keycode == KEY_Q:
				placement.rotate_left()
			elif key.keycode == KEY_E:
				placement.rotate_right()
			return

		# T: toggle day/night
		if key.keycode == KEY_T:
			var now_night := time_weather.toggle_day_night()
			_persist_state()
			hud.show_toast("星夜降临，门廊与室内暖灯亮起" if now_night else "阳光洒满山谷与水岸")
			return

		# R: cycle weather (clear -> rain -> snow -> mist)
		if key.keycode == KEY_R:
			var next_w := time_weather.cycle_weather()
			hud.highlight_weather(next_w)
			_persist_state()
			hud.show_toast("天气已切换为：%s" % BiomeConfig.get_weather_label(next_w))
			return

		# B: cycle biome pack live
		if key.keycode == KEY_B:
			var idx := BiomeConfig.BIOME_ORDER.find(current_biome_id)
			var next_id := BiomeConfig.BIOME_ORDER[(idx + 1) % BiomeConfig.BIOME_ORDER.size()]
			_apply_biome(next_id, true)
			if not cabin.is_inside(player.global_position):
				player.reset_pose(Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.35), player.rotation.y)
			hud.show_toast("已切换地形包：「%s」· %s" % [current_biome["name"], BiomeConfig.get_weather_label(time_weather.weather)])
			return

		# E: interact
		if key.keycode == KEY_E:
			_handle_interact()
			return

		# F: pick up & relocate aimed placed furniture
		if key.keycode == KEY_F:
			_handle_relocate_furniture()
			return

		# X: dismantle aimed placed furniture & refund 100% materials
		if key.keycode == KEY_X:
			_handle_dismantle_furniture()
			return

	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if not player.is_pointer_locked or hud.is_wish_open:
			return
		if placement.is_active:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				placement.confirm()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				placement.cancel(true)


func _get_current_interact_target() -> Dictionary:
	var p := player.global_position
	var door_dist := Vector2(p.x - Cabin.DOOR_HITBOX_POS.x, p.z - Cabin.DOOR_HITBOX_POS.z).length()
	if door_dist < 2.25:
		return {"kind": "door"}

	var bench_dist := Vector2(p.x - Cabin.WORKBENCH_POS.x, p.z - Cabin.WORKBENCH_POS.z).length()
	if bench_dist < 2.35:
		return {"kind": "workbench"}

	var chime_dist := Vector2(p.x - Cabin.WIND_CHIME_POS.x, p.z - Cabin.WIND_CHIME_POS.z).length()
	if chime_dist < 1.85 and not cabin.is_inside(p):
		return {"kind": "wind_chime"}

	var seat_dist := Vector2(p.x - Cabin.CAMPFIRE_SEAT_POS.x, p.z - Cabin.CAMPFIRE_SEAT_POS.z).length()
	if seat_dist < 1.55:
		return {"kind": "campfire_seat"}

	var fire_dist := Vector2(p.x - Cabin.CAMPFIRE_POS.x, p.z - Cabin.CAMPFIRE_POS.z).length()
	if fire_dist < 2.25:
		return {"kind": "campfire"}

	var node := scavenge.get_nearest_interactable(p)
	if not node.is_empty():
		return {"kind": "scavenge", "node": node}

	var aimed_id := placement.get_aimed_placed_item_id()
	if not aimed_id.is_empty():
		var found := _find_placed_item(aimed_id)
		if not found.is_empty():
			return {"kind": "furniture", "item": found}

	return {}


func _update_interaction_prompt() -> void:
	var target := _get_current_interact_target()
	if target.is_empty():
		hud.set_prompt("")
		return

	match target["kind"]:
		"door":
			hud.set_prompt("E", "关上木门" if cabin.door_open else "打开木门")
		"workbench":
			if cabin.stage == 0:
				hud.set_prompt("E", "建造外墙与斜坡屋顶" if _has_requirements(MAIN_QUEST_1_REQS) else "工作台（需 4 浮木建造外墙）")
			elif cabin.stage == 1:
				hud.set_prompt("E", "安装巨幅落地窗" if _has_requirements(MAIN_QUEST_2_REQS) else "工作台（需 2 旧玻璃 + 2 浮木）")
			elif not active_expansion_id.is_empty() and Cabin.EXPANSION_DEFS.has(active_expansion_id):
				var exp_def: Dictionary = Cabin.EXPANSION_DEFS[active_expansion_id]
				var exp_reqs: Array = exp_def.get("requirements", [])
				var exp_name := str(exp_def.get("name", "扩建"))
				hud.set_prompt("E", "一键扩建「%s」" % exp_name if _has_requirements(exp_reqs) else "工作台（「%s」材料未齐）" % exp_name)
			elif not active_wish.is_empty():
				var reqs: Array = active_wish.get("quest", {}).get("requirements", [])
				var bp_name := str(active_wish.get("name", "家具"))
				hud.set_prompt("E", "合成并摆放「%s」" % bp_name if _has_requirements(reqs) else "工作台（「%s」材料未齐）" % bp_name)
			else:
				hud.set_prompt("Tab", "工作台已就绪 · 按 Tab 打开手作造物图鉴")
		"wind_chime":
			hud.set_prompt("E", "轻拨门廊黄铜风铃")
		"campfire_seat":
			hud.set_prompt("E", "坐在篝火旁木桩烤火观景")
		"campfire":
			hud.set_prompt("E", "熄灭院前篝火" if cabin.campfire_lit else "点燃院前篝火")
		"furniture":
			var f_item: Dictionary = target["item"]
			var f_name := str(f_item.get("blueprint", {}).get("name", "家具"))
			var action_kind := _get_furniture_action_kind(f_item)
			match action_kind:
				"rest":
					var pose := _get_furniture_rest_pose(f_name)
					var act := "躺下休息" if pose == "lie" else "坐下观景"
					hud.set_prompt("E / F / X", "%s「%s」 · [F] 重摆 · [X] 拆解" % [act, f_name])
				"vinyl":
					var v_act := "暂停黑胶唱片" if audio.is_vinyl_playing else "播放黑胶唱片"
					hud.set_prompt("E / F / X", "%s · [F] 重摆 · [X] 拆解" % v_act)
				"brew":
					hud.set_prompt("E / F / X", "冲泡热饮「%s」 · [F] 重摆 · [X] 拆解" % f_name)
				"light":
					var lit := bool(f_item.get("isLit", true))
					var l_act := "关闭" if lit else "点亮"
					hud.set_prompt("E / F / X", "%s「%s」 · [F] 重摆 · [X] 拆解" % [l_act, f_name])
				_:
					hud.set_prompt("F / X", "重摆「%s」 · [X] 拆解退料" % f_name)
		"scavenge":
			var node: Dictionary = target["node"]
			var drop_names: PackedStringArray = []
			for mat_id in node["drops"]:
				drop_names.append(CraftApi.get_material_name(str(mat_id)))
			hud.set_prompt("E", "搜寻 %s（%s）" % [node["name"], " / ".join(drop_names)])


func _handle_interact() -> void:
	var target := _get_current_interact_target()
	if target.is_empty():
		return

	match target["kind"]:
		"door":
			var opened := cabin.toggle_door()
			audio.play_door_creak(opened)
			_persist_state()
			if not opened and cabin.stage == 2 and cabin.is_inside(player.global_position):
				hud.show_toast("木门合上，屋内暖灯轻摇，屋外风声瞬间温柔下来")
		"workbench":
			_handle_workbench_interact()
		"wind_chime":
			cabin.ring_wind_chime(1.25)
			audio.play_wind_chime(false)
			hud.show_toast("清脆的风铃声在门廊下轻轻回荡")
		"campfire_seat":
			var fire_dir := Cabin.CAMPFIRE_POS - Cabin.CAMPFIRE_SEAT_POS
			var look_yaw := atan2(-fire_dir.x, -fire_dir.z)
			player.enter_rest(Cabin.CAMPFIRE_SEAT_POS + Vector3(0.0, 0.15, 0.0), look_yaw, "sit", "篝火木桩")
		"campfire":
			var lit := cabin.toggle_campfire()
			if str(bp.get("id", "")).find("vinyl") != -1:
		audio.set_vinyl_playing(false)
	audio.play_pickup()
			_persist_state()
			hud.show_toast("院前篝火已点燃，火星在微风中轻轻跃动" if lit else "院前篝火已熄灭")
		"furniture":
			var f_item: Dictionary = target["item"]
			var f_name := str(f_item.get("blueprint", {}).get("name", "家具"))
			var inst_id := str(f_item.get("instanceId", ""))
			var action_kind := _get_furniture_action_kind(f_item)
			match action_kind:
				"rest":
					var pose := _get_furniture_rest_pose(f_name)
					var pos_arr: Array = f_item.get("position", [0.0, Cabin.FLOOR_Y, 0.0])
					var seat_pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
					var yaw := float(f_item.get("rotationY", 0.0))
					player.enter_rest(seat_pos, yaw, pose, f_name)
				"vinyl":
					var playing := audio.toggle_vinyl()
					audio.play_switch_click(playing)
					hud.show_toast("黑胶唱片缓缓转动，温暖的旋律在木屋里流淌" if playing else "黑胶唱片已暂停")
				"brew":
					placement.trigger_placed_steam(inst_id)
					audio.play_pickup()
					hud.show_toast("热气腾腾的饮品已泡好，满屋飘散着温暖香气")
				"light":
					var new_lit := not bool(f_item.get("isLit", true))
					f_item["isLit"] = new_lit
					placement.set_placed_light(inst_id, new_lit)
					audio.play_switch_click(new_lit)
					_persist_state()
					hud.show_toast("已点亮「%s」" % f_name if new_lit else "已关闭「%s」" % f_name)
		"scavenge":
			var drop := scavenge.scavenge(target["node"])
			if not drop.is_empty():
				var mat_id: String = drop["materialId"]
				inventory[mat_id] = int(inventory.get(mat_id, 0)) + 1
				if str(bp.get("id", "")).find("vinyl") != -1:
		audio.set_vinyl_playing(false)
	audio.play_pickup()
				_persist_state()
				_refresh_quest_and_inventory()
				hud.show_toast("获得 %s +1" % drop["label"])


func _handle_workbench_interact() -> void:
	if cabin.stage == 0:
		if not _has_requirements(MAIN_QUEST_1_REQS):
			hud.show_toast("材料不足：去松林倒木堆收集 4 份浮木")
			return
		_consume_requirements(MAIN_QUEST_1_REQS)
		cabin.set_stage(1)
		audio.play_build()
		_persist_state()
		_refresh_quest_and_inventory()
		hud.show_toast("外墙与斜坡屋顶完工！雨雪不再落入屋内")
		return

	if cabin.stage == 1:
		if not _has_requirements(MAIN_QUEST_2_REQS):
			hud.show_toast("材料不足：需要 2 份完整旧玻璃与 2 份浮木")
			return
		_consume_requirements(MAIN_QUEST_2_REQS)
		cabin.set_stage(2)
		audio.play_build()
		_persist_state()
		_refresh_quest_and_inventory()
		hud.show_toast("巨幅落地窗完工！关上木门听雨看雪，或按 [Tab] 许愿造物")
		return

	if not active_expansion_id.is_empty() and Cabin.EXPANSION_DEFS.has(active_expansion_id):
		var exp_def: Dictionary = Cabin.EXPANSION_DEFS[active_expansion_id]
		var exp_reqs: Array = exp_def.get("requirements", [])
		if not _has_requirements(exp_reqs):
			hud.show_toast("当前扩建材料尚未集齐，请查看右上角清单")
			return
		_consume_requirements(exp_reqs)
		cabin.set_expansion_built(active_expansion_id, true)
		var exp_name := str(exp_def.get("name", "扩建"))
		active_expansion_id = ""
		audio.play_build()
		_persist_state()
		_refresh_quest_and_inventory()
		hud.show_toast("「%s」扩建完工！出门去看看崭新的空间吧" % exp_name)
		return

	if active_wish.is_empty():
		hud.show_toast("按 [Tab] 输入想造的家具或选择木屋扩建，生成蓝图后再来工作台合成")
		return

	var reqs: Array = active_wish.get("quest", {}).get("requirements", [])
	if not _has_requirements(reqs):
		hud.show_toast("当前许愿蓝图材料尚未集齐，请查看右上角清单")
		return

	_pending_placement_bp = active_wish.duplicate(true)
	if str(bp.get("id", "")).find("vinyl") != -1:
		audio.set_vinyl_playing(false)
	audio.play_pickup()
	hud.set_placement_mode(true, str(_pending_placement_bp.get("name", "家具")))
	placement.start_placement(_pending_placement_bp)


func _on_placement_confirmed(saved_item: Dictionary) -> void:
	if not _relocating_item.is_empty():
		placed_items.append(saved_item)
		var item_name := str(saved_item.get("blueprint", {}).get("name", "家具"))
		_relocating_item = {}
		_pending_placement_bp = {}
		audio.play_build()
		hud.set_placement_mode(false)
		_persist_state()
		_refresh_quest_and_inventory()
		hud.show_toast("已重新摆放「%s」并自动存档" % item_name)
		return

	var reqs: Array = _pending_placement_bp.get("quest", {}).get("requirements", [])
	_consume_requirements(reqs)
	placed_items.append(saved_item)
	var item_name := str(_pending_placement_bp.get("name", "家具"))
	active_wish = {}
	_pending_placement_bp = {}
	audio.play_build()
	hud.set_placement_mode(false)
	_persist_state()
	_refresh_quest_and_inventory()
	hud.show_toast("已将「%s」摆进木屋并自动存档" % item_name)


func _on_placement_cancelled() -> void:
	if not _relocating_item.is_empty():
		# Restore original item untouched
		placed_items.append(_relocating_item)
		placement.spawn_placed_item(_relocating_item)
		_relocating_item = {}
		_pending_placement_bp = {}
		hud.set_placement_mode(false)
		hud.show_toast("已取消重摆，家具已恢复原位")
		return
	_pending_placement_bp = {}
	hud.set_placement_mode(false)
	hud.show_toast("已取消摆放，材料未消耗")


func _find_placed_item(instance_id: String) -> Dictionary:
	for item in placed_items:
		if item is Dictionary and str(item.get("instanceId", "")) == instance_id:
			return item
	return {}


func _remove_placed_record(instance_id: String) -> Dictionary:
	for i in range(placed_items.size()):
		var item: Variant = placed_items[i]
		if item is Dictionary and str(item.get("instanceId", "")) == instance_id:
			var removed: Dictionary = item
			placed_items.remove_at(i)
			return removed
	return {}


func _handle_relocate_furniture() -> void:
	var aimed_id := placement.get_aimed_placed_item_id()
	if aimed_id.is_empty():
		return
	var removed := _remove_placed_record(aimed_id)
	if removed.is_empty():
		return
	placement.remove_placed_item(aimed_id)
	_relocating_item = removed
	_pending_placement_bp = removed.get("blueprint", {}).duplicate(true)
	if str(bp.get("id", "")).find("vinyl") != -1:
		audio.set_vinyl_playing(false)
	audio.play_pickup()
	hud.set_placement_mode(true, str(_pending_placement_bp.get("name", "家具")))
	placement.start_placement(_pending_placement_bp)


func _handle_dismantle_furniture() -> void:
	var aimed_id := placement.get_aimed_placed_item_id()
	if aimed_id.is_empty():
		return
	var removed := _remove_placed_record(aimed_id)
	if removed.is_empty():
		return
	placement.remove_placed_item(aimed_id)
	var bp: Dictionary = removed.get("blueprint", {})
	var reqs: Array = bp.get("quest", {}).get("requirements", [])
	for r in reqs:
		var mat_id := str(r.get("materialId", ""))
		var cnt := int(r.get("count", 0))
		if CraftApi.MATERIAL_IDS.has(mat_id) and cnt > 0:
			inventory[mat_id] = int(inventory.get(mat_id, 0)) + cnt
	if str(bp.get("id", "")).find("vinyl") != -1:
		audio.set_vinyl_playing(false)
	audio.play_pickup()
	_persist_state()
	_refresh_quest_and_inventory()
	hud.show_toast("已拆解「%s」，材料已全额退还背包" % str(bp.get("name", "家具")))


func _on_start_clicked() -> void:
	player.movement_enabled = true
	player.set_pointer_locked(true)


func _on_select_biome(biome_id: String) -> void:
	_apply_biome(biome_id, true)
	hud.show_toast("已切换地形包：「%s」" % current_biome["name"])


func _on_select_weather(weather: String) -> void:
	time_weather.set_weather(weather)
	_persist_state()
	hud.show_toast("天气已切换为：%s" % BiomeConfig.get_weather_label(weather))


func _on_wish_submitted(wish_text: String) -> void:
	# Support natural-language expansion wishes directly from the wish input!
	if cabin.stage >= 2:
		var lower := wish_text.to_lower()
		var matched_exp := ""
		if lower.contains("露台") or lower.contains("甲板") or lower.contains("deck"):
			matched_exp = "lakeside_deck"
		elif lower.contains("阳光房") or lower.contains("花房") or lower.contains("玻璃房") or lower.contains("sunroom"):
			matched_exp = "sunroom"
		elif lower.contains("栅栏") or lower.contains("围栏") or lower.contains("拱门") or lower.contains("fence"):
			matched_exp = "yard_fence"
		if not matched_exp.is_empty() and not cabin.is_expansion_built(matched_exp):
			_on_expansion_wished(matched_exp)
			return
	craft_api.request_blueprint(wish_text)


func _on_expansion_wished(exp_id: String) -> void:
	if cabin.stage < 2:
		hud.show_toast("请先完成主线任务，装好落地窗后再进行外部扩建")
		return
	if cabin.is_expansion_built(exp_id) or not Cabin.EXPANSION_DEFS.has(exp_id):
		return
	active_expansion_id = exp_id
	active_wish = {}
	_persist_state()
	_refresh_quest_and_inventory()
	hud.finish_wish_submission()
	var exp_name := str(Cabin.EXPANSION_DEFS[exp_id]["name"])
	hud.show_toast("已接取扩建任务：「%s」，收集材料后回工作台一键建成" % exp_name)


func _on_catalog_item_selected(item_id: String) -> void:
	var bp := CraftCatalog.get_by_id(item_id)
	if bp.is_empty():
		return
	active_expansion_id = ""
	active_wish = bp
	_persist_state()
	_refresh_quest_and_inventory()
	hud.finish_wish_submission()
	hud.show_toast("已选定图鉴蓝图：「%s」，收集材料后回工作台打造摆放" % str(bp.get("name", "家具")))


func _on_blueprint_generated(blueprint: Dictionary, source: String) -> void:
	active_expansion_id = ""
	active_wish = blueprint
	_persist_state()
	_refresh_quest_and_inventory()
	hud.finish_wish_submission()
	var mode_tag := "AI 灵感蓝图" if source == "llm" else "精选图鉴蓝图"
	hud.show_toast("已生成%s：「%s」，快去收集材料吧" % [mode_tag, blueprint.get("name", "家具")])


func _on_rest_state_changed(resting: bool, label: String) -> void:
	hud.set_rest_mode(resting, label)
	audio.play_sit_down(resting)


func _is_water_blocked_for_player(x: float, z: float) -> bool:
	if cabin.is_on_deck(Vector3(x, Cabin.FLOOR_Y, z)):
		return false
	return terrain.is_water_blocked(x, z)


func _get_furniture_action_kind(f_item: Dictionary) -> String:
	var bp: Dictionary = f_item.get("blueprint", {})
	var f_name := str(bp.get("name", ""))
	if not _get_furniture_rest_pose(f_name).is_empty():
		return "rest"
	var lower := (f_name + " " + str(bp.get("id", ""))).to_lower()
	if lower.contains("唱片") or lower.contains("黑胶") or lower.contains("vinyl"):
		return "vinyl"
	if lower.contains("咖啡") or lower.contains("暖茶") or lower.contains("coffee") or lower.contains("tea"):
		return "brew"
	var ls: Variant = bp.get("lightSource", null)
	if ls is Dictionary and bool((ls as Dictionary).get("enabled", false)):
		return "light"
	return ""


func _get_furniture_rest_pose(item_name: String) -> String:
	var n := item_name.to_lower()
	if n.contains("摇椅") or n.contains("rocking"):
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


func _apply_biome(biome_id: String, reset_weather_to_default: bool = true) -> void:
	current_biome_id = biome_id
	current_biome = BiomeConfig.get_biome(biome_id)
	terrain.set_biome(current_biome)
	cabin.set_roof_snow(bool(current_biome.get("has_roof_snow", false)))
	scavenge.rebuild(terrain, current_biome)
	if footprints:
		footprints.clear_all()
	time_weather.set_biome(current_biome, reset_weather_to_default)
	hud.highlight_biome(biome_id)
	hud.highlight_weather(time_weather.weather)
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


func _refresh_quest_and_inventory() -> void:
	hud.update_inventory(inventory)

	var is_stream: bool = current_biome.get("water_mode", "lake") == "stream"
	var water_word := "山间小溪" if is_stream else "开阔湖面"
	var glass_hint := "溪畔旧木棚" if is_stream else "湖边废弃船屋"

	var view := {}
	if cabin.stage == 0:
		var ready := _has_requirements(MAIN_QUEST_1_REQS)
		var req_list: Array = []
		for r in MAIN_QUEST_1_REQS:
			req_list.append({
				"materialId": r["materialId"],
				"required": r["count"],
				"current": int(inventory.get(r["materialId"], 0)),
				"hint": r["locationHint"],
			})
		view = {
			"label": "主线任务 1 / 2",
			"title": "遮风挡雨",
			"flavor": "你身处「%s」的木屋骨架中。去松林倒木堆收集浮木，回工作台补齐外墙与斜坡屋顶。" % current_biome["name"],
			"requirements": req_list,
			"footerNote": "材料已齐备！回到室内角落工作台按 [E] 建造" if ready else "",
		}
	elif cabin.stage == 1:
		var ready := _has_requirements(MAIN_QUEST_2_REQS)
		var req_list: Array = []
		for r in MAIN_QUEST_2_REQS:
			req_list.append({
				"materialId": r["materialId"],
				"required": r["count"],
				"current": int(inventory.get(r["materialId"], 0)),
				"hint": glass_hint if r["materialId"] == "salvaged_glass" else r["locationHint"],
			})
		view = {
			"label": "主线任务 2 / 2",
			"title": "面朝%s" % water_word,
			"flavor": "外墙与屋顶已经立起。去%s找些完整旧玻璃和浮木，装上正对%s的巨幅落地窗。" % [glass_hint, water_word],
			"requirements": req_list,
			"footerNote": "材料已齐备！回到工作台按 [E] 安装落地窗" if ready else "",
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
				"hint": str(r.get("locationHint", "")),
			})
		view = {
			"label": "木屋扩建任务",
			"title": "扩建 · %s" % str(exp_def.get("name", "")),
			"flavor": str(exp_def.get("description", "")),
			"requirements": req_list,
			"footerNote": "材料已齐备！回工作台按 [E] 一键扩建完工" if ready else "也可随时按 [Tab] 切换其他扩建或家具许愿",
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
				"hint": str(r.get("locationHint", "")),
			})
		view = {
			"label": "手作造物任务",
			"title": "%s · %s" % [quest.get("title", "手作蓝图"), active_wish.get("name", "家具")],
			"flavor": str(quest.get("flavorText", "")),
			"requirements": req_list,
			"footerNote": "材料已齐备！回工作台按 [E] 合成并进入摆放模式" if ready else "也可随时按 [Tab] 更换其他图鉴或 AI 许愿",
		}
	else:
		view = {
			"label": "自由装修模式",
			"title": "打造你的%s小屋" % current_biome["name"],
			"flavor": "落地窗已完工！按 [Tab] 打开手作造物图鉴挑选家具与扩建（支持室内、露台、阳光房与院落自由摆放），或用 AI 自由许愿。",
			"requirements": [],
			"footerNote": "已摆放物件：%d 件 · 按 [Tab] 打开造物图鉴" % placed_items.size(),
		}

	hud.update_quest(view)
	hud.update_expansions_ui(cabin.expansions, cabin.stage)


func _persist_state() -> void:
	var data := {
		"version": 1,
		"biomeId": current_biome_id,
		"weather": time_weather.weather,
		"cabinStage": cabin.stage,
		"doorOpen": cabin.door_open,
		"campfireLit": cabin.campfire_lit,
		"expansions": cabin.expansions,
		"activeExpansionId": active_expansion_id,
		"inventory": inventory,
		"activeWish": active_wish if not active_wish.is_empty() else null,
		"placedItems": placed_items,
		"timeOfDay": time_weather.time_of_day,
		"isRaining": time_weather.weather == "rain",
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()


func _load_save_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var raw := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary and int(parsed.get("version", 0)) == 1:
		return parsed
	return {}


func _reset_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	cabin.set_stage(0)
	cabin.set_door_open(false)
	cabin.set_campfire_lit(true)
	for exp_id: String in Cabin.EXPANSION_ORDER:
		cabin.set_expansion_built(exp_id, false)
	inventory = CraftApi.create_empty_inventory()
	active_wish = {}
	active_expansion_id = ""
	placed_items = []
	_relocating_item = {}
	if footprints:
		footprints.clear_all()
	placement.cancel(false)
	placement.clear_all_placed()
	audio.set_vinyl_playing(false)
	_apply_biome(current_biome_id, true)
	player.reset_pose(Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.35), 0.0, -0.05)
	hud.set_placement_mode(false)
	_refresh_quest_and_inventory()
	hud.show_toast("存档已重置，回到木屋骨架开局")
