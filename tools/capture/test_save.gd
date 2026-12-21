extends SceneTree

const Store := preload("res://scripts/core/save_store.gd")
const Game := preload("res://scripts/main.gd")
const RebootData := preload("res://scripts/core/reboot_data.gd")


func _initialize() -> void:
	if OS.get_name() == "Windows" and DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--isolated-regression"):
		push_error("Use tools/capture/capture.ps1 -Regression save")
		quit(2)
		return
	create_timer(60.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	var path := OS.get_temp_dir().path_join("cottage-%s.json" % ResourceUID.create_id())
	var store := Store.new(path)
	var first := {"version": 1, "inventory": {"wood": 3}}
	var second := {"version": 2, "inventory": {"wood": 5}}
	assert(store.save(first) == OK)
	assert(store.save(second) == OK)
	assert(store.load_state().inventory.wood == 5)
	assert(DirAccess.make_dir_absolute(path + ".tmp") == OK)
	assert(store.save(first) != OK)
	assert(store.load_state().inventory.wood == 5)
	assert(DirAccess.remove_absolute(path + ".tmp") == OK)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version":2,')
	file.close()
	assert(store.load_state().inventory.wood == 3 and store.recovered)
	assert(store.save(second) == OK)
	assert(DirAccess.remove_absolute(path) == OK)
	assert(store.load_state().inventory.wood == 3)
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version":99}')
	file.close()
	assert(store.load_state().is_empty() and store.write_blocked)
	assert(store.save(first) != OK)
	assert(store.reset() == OK and store.load_state().is_empty())
	print("PASS backup, write failure, interrupted save, future version and reset")
	assert(store.save({"version":2, "gameMode":"free_build", "biomeId":"lakeside", "cabinStage":2}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_pointer_locked(true)
	assert(game.player.is_pointer_locked and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	game.player.set_physics_process(false)
	game.player.camera.current = true
	game.player.reset_pose(Vector3(0, 0.45, 1.5), 0, -0.85)
	assert(game._get_current_interact_target().kind == "door")
	game.hud.catalog_item_selected.emit("cat_floor_lamp")
	await physics_frame
	await physics_frame
	game.placement.update_preview()
	_click(MOUSE_BUTTON_LEFT)
	assert(game.placed_items.size() == 1)
	await physics_frame
	await physics_frame
	var original: Dictionary = game.placed_items[0]
	assert(game.placement.get_aimed_placed_item_id() == original.instanceId)
	assert(game._get_current_interact_target().kind == "furniture")
	_key(KEY_E)
	assert(original.get("isLit") == false)
	_key(KEY_F)
	assert(game.placement.is_active and game.placed_items.is_empty())
	game._save_timer = 9.0
	await process_frame
	await process_frame
	var items: Array = store.load_state().placedItems
	assert(items.size() == 1 and items[0].instanceId == original.instanceId and items[0].isLit == false)
	_click(MOUSE_BUTTON_RIGHT)
	assert(game.placed_items.size() == 1 and not game.placement.is_active)
	await physics_frame
	await physics_frame
	_key(KEY_F)
	assert(game.placement.is_active)
	game.player.reset_pose(Vector3(1, 0.45, 1.5), 0, -0.85)
	await physics_frame
	game.placement.update_preview()
	_click(MOUSE_BUTTON_LEFT)
	items = store.load_state().placedItems
	assert(items.size() == 1 and items[0].position[0] != original.position[0])
	assert(items[0].instanceId == original.instanceId and not items[0].isLit)
	game.player.reset_pose(Vector3(-1, 0.45, 1.5), 0, -0.85)
	game.hud.catalog_item_selected.emit("cat_rooftop_planter")
	await physics_frame
	game.placement.update_preview()
	_click(MOUSE_BUTTON_LEFT)
	await physics_frame
	await physics_frame
	assert(game.placed_items.size() == 2)
	_key(KEY_E)
	assert(game.placed_items[1].get("growthStage") == 1)
	_key(KEY_F)
	assert(game.placement.is_active)
	game.player.reset_pose(Vector3(0, 0.45, 1.5), 0, -0.85)
	await physics_frame
	game.placement.update_preview()
	_click(MOUSE_BUTTON_LEFT)
	items = store.load_state().placedItems
	assert(items.size() == 2 and items[1].growthStage == 1 and not items[0].isLit)
	print("PASS watering and moving a planter")
	game.inventory["driftwood"] = 42
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert(store.load_state().inventory.driftwood == 42)
	game.queue_free()
	await process_frame
	await process_frame
	var restored := Game.new()
	restored._save_store = Store.new(path)
	root.add_child(restored)
	assert(restored.placed_items.size() == 2)
	var lamp := restored.placement.get_placed_node(items[0].instanceId)
	var planter := restored.placement.get_placed_node(items[1].instanceId)
	assert(not lamp.get_node("BlueprintLight").visible)
	assert(planter.get_node("PlantGrowth").get_child_count() > 0)
	print("PASS reload into a fresh scene with the lamp off and sprouts visible")
	await _test_catalog(restored, store)
	restored.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS input, autosave while moving, cancel, confirm, lamp state and window close")
	if not await _test_wildflowers(store):
		quit(1)
		return
	if not await _test_reboot_m0(store):
		quit(1)
		return
	if not await _test_m1_card1(store) or not await _test_m1_card2(store) or not await _test_m1_card3():
		quit(1)
		return
	if not await _test_m2_card1(store):
		quit(1)
		return
	if not await _test_m2_card2(store):
		quit(1)
		return
	if not await _test_m2_card3(store):
		quit(1)
		return
	if not await _test_m2_trial():
		quit(1)
		return
	if not await _test_m3_shed(store):
		quit(1)
		return
	if not await _test_m3_delivery(store):
		quit(1)
		return
	if not await _test_m4_card1(store):
		quit(1)
		return
	if not await _test_m4_card2(store):
		quit(1)
		return
	if not await _test_m4_card3(store):
		quit(1)
		return
	if not await _test_m5_card1(store):
		quit(1)
		return
	if not await _test_v3_minimal_loop(store):
		quit(1)
		return
	if not await _test_placement_polish(store):
		quit(1)
		return
	quit()


func _test_reboot_m0(store: RefCounted) -> bool:
	# v1 -> v3 and v2 -> v3 migration keeps existing inventory and placed furniture.
	var placed := [{"instanceId": 1, "blueprint": {"id": "cat_floor_lamp_1", "catalogId": "cat_floor_lamp"}, "position": [0.0, 0.35, 0.0]}]
	assert(store.save({"version": 1, "inventory": {"wood": 4}, "placedItems": placed, "gameMode": "story"}) == OK)
	var loaded_v1: Dictionary = store.load_state()
	assert(store.migrated_from == 1 and int(loaded_v1.version) == 3)
	assert(int(loaded_v1.inventory.wood) == 4 and loaded_v1.placedItems.size() == 1)
	for key: String in ["properties", "commissions", "active_buffs", "horizon_lights", "night_flags", "tool_tiers"]:
		assert(loaded_v1.has(key), key)
	assert(loaded_v1.commissions.has("completed") and loaded_v1.commissions.has("active"))
	assert(store.save({"version": 2, "inventory": {"wood": 7}, "placedItems": placed, "gameMode": "story"}) == OK)
	var loaded_v2: Dictionary = store.load_state()
	assert(store.migrated_from == 2 and int(loaded_v2.version) == 3 and int(loaded_v2.inventory.wood) == 7)
	assert(loaded_v2.placedItems.size() == 1 and loaded_v2.tool_tiers is Dictionary)
	assert(store.save({"version": 4, "inventory": {}, "placedItems": []}) == OK)
	assert(store.load_state().is_empty() and store.write_blocked)

	# Catalog: all 99 entries expose 5 valid feature tags.
	var entries := CraftCatalog.get_all_items()
	assert(entries.size() == 99)
	var tagged := 0
	for entry: Dictionary in entries:
		assert(CraftCatalog.has_valid_catalog_tags(entry.get("catalog_tags")), "invalid catalog_tags on %s" % str(entry.get("id", "")))
		tagged += 1
	assert(tagged == 99)
	assert(CraftCatalog.get_tag_summary(CraftCatalog.get_by_id("cat_linen_curtains").get("catalog_tags")).contains("遮蔽"))

	# Data skeletons: commissions and physical night events parse and validate.
	var commission_raw: Dictionary = RebootData._read_json(RebootData.COMMISSION_PATH)
	assert(not commission_raw.is_empty() and RebootData.validate_commission_data(commission_raw).is_empty())
	var commission: Dictionary = RebootData.get_commission("comm_01_laogu")
	assert(commission.get("horizon_light_id") == "lakeside_laogu_shed")
	var tasks: Array = commission.get("required_tasks", [])
	var clean_ok := false
	var paint_any := false
	for task_v: Variant in tasks:
		var task: Dictionary = task_v
		if task.get("type") == "clean_decal":
			clean_ok = true
		if task.get("type") == "paint":
			paint_any = str(task.get("value", "")) == "any"
	assert(clean_ok and paint_any)
	var bonus_ids: Array = []
	for q_v: Variant in commission.get("quirk_bonus", []):
		bonus_ids.append(str((q_v as Dictionary).get("id", "")))
	assert(bonus_ids.has("wall_warm_gray") and not bonus_ids.has("paint_wall"))
	var night_raw: Dictionary = RebootData._read_json(RebootData.NIGHT_EVENTS_PATH)
	assert(not night_raw.is_empty() and RebootData.validate_night_events(night_raw).is_empty())
	assert(int(RebootData.get_night_event("knock_01").presentation.duration_sec) == 35)
	assert(int(RebootData.get_night_event("window_stare").presentation.duration_sec) == 40)

	# Booting the game from a migrated v2 save exposes the v3 skeleton and writes v3 back.
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "cabinStage": 1,
		"tutorialDone": true, "inventory": {"driftwood": 2}, "dayCount": 2}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	assert(game.properties is Dictionary and game.commissions_state is Dictionary)
	assert(game.active_buffs is Array and game.horizon_lights is Array)
	assert(game.night_flags is Dictionary and game.tool_tiers is Dictionary)
	assert(int(game.inventory.get("driftwood", 0)) == 2)
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var saved_v3: Dictionary = store.load_state()
	assert(int(saved_v3.version) == 3 and saved_v3.has("horizon_lights") and saved_v3.has("commissions"))
	assert(int(saved_v3.inventory.driftwood) == 2)
	# The migration scene must not leave a second closed door in the physics world.
	game.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M0 v1/v2 to v3 migration, 99 catalog_tags and commission/night data validation")
	return true


func _test_catalog(game: Game, store: RefCounted) -> void:
	game.hud.set_start_overlay_visible(false)
	game.player.set_pointer_locked(true)
	game.player.set_physics_process(false)
	game.player.camera.current = true
	game.placement.clear_all_placed()
	game.placed_items.clear()
	var entries := CraftCatalog.get_all_items()
	var ids := {}
	var min_levels := 100
	for entry in entries:
		assert(not ids.has(entry.id) and ResourceLoader.exists(entry.modelPath), entry.id)
		ids[entry.id] = true
		var bp := CraftCatalog.get_by_id(entry.id)
		var pitch := 1.42 if bp.placement == "ceiling" else -0.85
		if bp.placement == "wall":
			pitch = -0.25
			game.player.reset_pose(Vector3(-1.8, 0.45, 1.5), PI / 2, pitch)
		elif bp.placement == "ceiling":
			game.player.reset_pose(Vector3(0.0, 0.45, 0.5), 0.0, pitch)
		else:
			game.player.reset_pose(Vector3(0.0, 0.45, 1.6), 0.0, pitch)
		game._start_furniture_placement(bp, "navy")
		await physics_frame
		game.placement.update_preview()
		assert(game.placement._preview_node.visible, entry.id)
		_click(MOUSE_BUTTON_LEFT)
		assert(game.placed_items.size() == ids.size(), entry.id)
		var saved: Dictionary = game.placed_items.back()
		var node := game.placement.get_placed_node(saved.instanceId)
		assert(node and node.has_node("FurnitureCollider"), entry.id)
		assert(node.get_node("Content").get_child(0).scene_file_path == entry.modelPath, entry.id)
		var levels := 1
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh is ArrayMesh:
				for surface in mi.mesh.get("_surfaces"):
					levels = maxi(levels, 1 + int(surface.get("lods", []).size() / 2))
		min_levels = mini(min_levels, levels)
		assert(levels >= 3, entry.id)
		game.placement.remove_placed_item(saved.instanceId)
	var loaded: Array = store.load_state().placedItems
	assert(loaded.size() == entries.size())
	for item: Dictionary in loaded:
		var node := game.placement.spawn_placed_item(item)
		assert(node.get_meta("dye_id") == "navy" and node.has_node("FurnitureCollider"))
		await process_frame
		node.queue_free()
	var old := CraftCatalog.get_by_id("cat_cozy_sofa")
	old.erase("modelPath")
	old.erase("catalogId")
	var sofa := MeshBuilder.build_blueprint(old)
	assert(sofa.get_node("Content").get_child(0).scene_file_path.ends_with("/cozy_sofa.glb"))
	sofa.free()
	old.id = "custom_1"
	var imported := CraftApi.sanitize_blueprint(CraftApi.decode_blueprint_code(CraftApi.encode_blueprint_code(old)), "旧蓝图")
	var custom := MeshBuilder.build_blueprint(imported)
	assert(custom.get_node("Content").get_child_count() == old.parts.size())
	custom.free()
	game.placed_items.clear()
	game.cabin.set_house_style("nordic_glass")
	game._furnish_nordic_room()
	var room: Array = store.load_state().placedItems
	assert(room.size() == 10)
	game._furnish_nordic_room()
	assert(game.placed_items.size() == 10)
	var table := game.placement.get_placed_node(room[3].instanceId)
	var island := game.placement.get_placed_node(room[6].instanceId)
	assert(island.get_node("FurnitureCollider").get_child_count() == 2)
	game.player.reset_pose(table.global_position + Vector3(0, 0, 1.27), 0, -0.8)
	game._start_furniture_placement(CraftCatalog.get_by_id("cat_sunset_photo"))
	await physics_frame
	await physics_frame
	game.placement.update_preview()
	_click(MOUSE_BUTTON_LEFT)
	assert(game.placed_items.size() == 11)
	assert(absf(game.placed_items.back().position[1] - table.global_position.y - 0.38) < 0.012)
	print("CHECK empty room, duplicate prevention and framed photo on walnut table")
	print("CHECK catalog click, save, respawn, legacy model and local code ", ids.size(), " min levels ", min_levels)


func _test_wildflowers(store: RefCounted) -> bool:
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "cabinStage": 1,
		"dayCount": 4, "weather": "mist", "tutorialDone": true}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	game.hud.catalog_item_selected.emit("cat_window_wildflowers")
	var spot := game.scavenge.wildflowers.global_position
	game.player.reset_pose(spot + Vector3(0, 0, 1.3), 0, -0.8)
	_key(KEY_E)
	assert(game._flower_sample().day == 4 and game._flower_sample().weather == "mist")
	assert(not game.scavenge.wildflowers.visible)
	game.hud.catalog_item_selected.emit("cat_window_wildflowers")
	assert(game.flower_wish.is_empty())
	game.hud.catalog_item_selected.emit("cat_wildflower_vase")
	game.player.reset_pose(game.cabin.get_workbench_world_pos_for(spot))
	_key(KEY_E)
	assert(game.placement.is_active)
	_click(MOUSE_BUTTON_RIGHT)
	assert(not game.placement.is_active and game.journal_stats.flowers.vase.size() == 1)
	game.queue_free()
	await process_frame
	await process_frame
	game = Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	assert(game.flower_wish.flowerForm == "vase" and not game.scavenge.wildflowers.visible)
	game.player.reset_pose(game.cabin.get_workbench_world_pos_for(spot))
	_key(KEY_E)
	game.player.reset_pose(Vector3(0, 0.45, 1.5), 0, -0.85)
	await physics_frame
	await physics_frame
	game.placement.update_preview()
	_click(MOUSE_BUTTON_LEFT)
	assert(game.placed_items.size() == 1 and game.journal_stats.flowers.vase.is_empty())
	assert(game.mailbox.has_letter(game.journal_stats))
	assert(game._build_evening_summary_data(4).flowerNote.contains("松林倒木堆"))
	assert(game._build_evening_summary_data(5).flowerNote.is_empty())
	var vase: Dictionary = store.load_state().placedItems[0]
	game.hud.catalog_item_selected.emit("cat_wildflower_vase")
	assert(not game.scavenge.wildflowers.visible and game._flower_sample().is_empty())
	game.queue_free()
	await process_frame
	await process_frame
	game = Game.new()
	game._save_store = store
	root.add_child(game)
	assert(game.time_weather.day_count == 4 and not game.scavenge.wildflowers.visible)
	assert(game.mailbox.has_letter(game.journal_stats))
	assert(game.mailbox.claim_current_order(game.journal_stats).is_empty())
	assert(game.placed_items[0].position == vase.position and game.placed_items[0].blueprint.petals == "#ffa9c7")
	var memory: Dictionary = game.placed_items[0].blueprint.flowerMemory
	assert(memory.source == "松林倒木堆" and memory.weather == "mist" and memory.day == 4)
	assert(game.journal_stats.flowers.box.size() == 1 and game.journal_stats.flowers.vase.is_empty())
	game.hud.set_start_overlay_visible(false)
	# Simulate a v0.21 save with a vase but no letter fields.
	var legacy: Dictionary = store.load_state()
	legacy.journalStats.erase("firstVase")
	legacy.journalStats.erase("lastFlower")
	game.queue_free()
	await process_frame
	assert(store.save(legacy) == OK)
	game = Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	assert(game.mailbox.has_letter(game.journal_stats))
	var old_order: Dictionary = game.mailbox.serialize()
	game._apply_biome("snowy_mountain")
	game._apply_biome("lakeside")
	game.active_wish = CraftCatalog.get_by_id("cat_floor_lamp")
	var wish_id: String = game.active_wish.id
	game.player.reset_pose(game.mailbox.global_position + Vector3(0, 0, 1.5))
	_key(KEY_E)
	assert(game.hud.is_mailbox_open and game.hud._mailbox_body_lbl.text.contains("松林倒木堆"))
	_key(KEY_ESCAPE)
	assert(game.mailbox.has_letter(game.journal_stats))
	game.player.is_pointer_locked = true
	_joy_x()
	assert(game.hud.is_mailbox_open)
	_joy_x()
	assert(not game.hud.is_mailbox_open and game.hud.pressed_flower_available)
	assert(game.mailbox.serialize() == old_order and game.active_wish.id == wish_id)
	assert(game.flower_wish.flowerForm == "vase")
	game.hud.catalog_item_selected.emit(CraftCatalog.PRESSED_FLOWER)
	game.player.reset_pose(Vector3(-1.8, 0.45, 1.5), PI / 2, -1.45)
	await physics_frame
	await physics_frame
	game.placement.update_preview()
	assert(not game.placement.confirm())
	game.player.reset_pose(Vector3(-1.8, 0.45, 1.5), PI / 2, -0.25)
	await physics_frame
	game.placement.update_preview()
	_click(MOUSE_BUTTON_LEFT)
	assert(game.placed_items.size() == 2 and game.active_wish.id == wish_id)
	game.queue_free()
	await process_frame
	game = Game.new()
	game._save_store = store
	root.add_child(game)
	assert(game.hud.pressed_flower_available and not game.mailbox.has_letter(game.journal_stats))
	assert(game.placed_items.back().blueprint.catalogId == CraftCatalog.PRESSED_FLOWER)
	assert(game.flower_wish.flowerForm == "vase" and game.active_wish.id == wish_id)
	assert(not game.mailbox.remember_vase(game.journal_stats, vase.blueprint))
	game.hud.set_start_overlay_visible(false)
	print("PASS old vase, map roundtrip, deferred letter, controller claim, wall placement, wish and order preservation, no duplicate")
	game.time_weather.day_count += 1
	await process_frame
	await process_frame
	assert(game.scavenge.wildflowers.visible)
	game._clear_world_progress()
	assert(game.time_weather.day_count == 0 and game.flower_wish.is_empty())
	game.game_mode = "free_build"
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	game.player.reset_pose(Vector3(0, 0.45, 1.5), 0, -0.85)
	game.hud.catalog_item_selected.emit("cat_window_wildflowers")
	await physics_frame
	await physics_frame
	game.placement.update_preview()
	_click(MOUSE_BUTTON_LEFT)
	assert(game.placed_items.size() == 1 and not game.placed_items[0].blueprint.has("flowerMemory"))
	game.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS flower pause, cancel, reload, provenance, single harvest, next day and free build")
	return true


func _joy_x() -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_X
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _click(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func _test_m1_card1(store: RefCounted) -> bool:
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "cabinStage": 2,
		"houseStyle": "classic_log", "tutorialDone": true, "timeOfDay": 0.5, "weather": "clear"}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame
	assert(game.cleaning_decal.total >= 29 and game.cleaning_decal.total <= 35, "grime spot count")
	var decals := 0
	var quads := 0
	for sp: Dictionary in game.cleaning_decal.spots:
		if sp["kind"] == "decal":
			decals += 1
			var d: Decal = sp["node"]
			assert(d.cull_mask == (1 << Cabin.DECAL_SURFACE_LAYER_BIT) and d.cull_mask != 0xFFFFFFFF)
		elif sp["kind"] == "quad":
			quads += 1
	assert(decals >= 20 and quads == 4, "window grime must be alpha quads, walls/floor decals")
	assert(game.props_carry.items.size() >= 6 and game.props_carry.items.size() <= 8, "trash prop count")

	# Pick a west wall grime spot and stand in front of it.
	var target_idx := -1
	for i in range(game.cleaning_decal.spots.size()):
		var lp: Vector3 = game.cleaning_decal.spots[i]["local_pos"]
		if game.cleaning_decal.spots[i]["kind"] == "decal" and lp.x < -Cabin.HALF_W + 0.2 and absf(lp.z) < 1.5:
			target_idx = i
			break
	assert(target_idx >= 0)
	var center: Vector3 = game.cleaning_decal.to_global(game.cleaning_decal.spots[target_idx]["local_pos"])
	var cam_pos := center + game.cabin.global_basis.x * 0.95 + Vector3(0.0, 0.0, 0.0)
	var dir := (center - cam_pos).normalized()
	var yaw := atan2(-dir.x, -dir.z)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	game.player.reset_pose(cam_pos - Vector3(0.0, PlayerController.EYE_HEIGHT, 0.0), yaw, pitch)
	game.player.head.rotation.x = pitch
	# 6: pick up the mop via the keyboard path.
	_key(KEY_6)
	assert(game.equipped_tool == "mop")
	# Staring without pressing the button must not clean.
	var ratio_before: float = game.cleaning_decal.get_ratio()
	for i in range(12):
		game._update_reboot_cleaning(0.05)
	assert(is_equal_approx(game.cleaning_decal.get_ratio(), ratio_before), "looking alone must not clean")
	# Hold LMB and sweep the crosshair: one spot dissolves.
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	for i in range(10):
		game.player.rotation.y += 0.012
		game._update_reboot_cleaning(0.04)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	game._update_reboot_cleaning(0.016)
	assert(game.cleaning_decal.get_ratio() > ratio_before, "hold-LMB sweep should clean a spot")
	# Late-cleaning assist: remaining spots get a golden glint; cleaned ones stay dark.
	game.cleaning_decal.debug_leave_only([2, 7])
	assert(game.cleaning_decal.count_remaining() == 2 and game.cleaning_decal.spots[2]["glint"] != null)
	game.cleaning_decal.update_cleaning(0.016)
	assert(game.cleaning_decal.spots[2]["glint"].visible and game.cleaning_decal.spots[7]["glint"].visible)
	var done_glint: Sprite3D = game.cleaning_decal.spots[0]["glint"]
	assert(not done_glint.visible, "cleaned spots must not glint")
	var near: Dictionary = game.cleaning_decal.nearest_remaining_world(game.player.global_position)
	assert(not near.is_empty() and str(near["area"]) != "" and float(near["distance"]) > 0.0, "nearest remaining spot")
	game.cleaning_decal.auto_clear_all()
	game.cleaning_decal.update_cleaning(0.016)
	assert(game.cleaning_decal.count_remaining() == 0, "auto clear leaves nothing")
	game.cleaning_decal.build_for_cabin()
	assert(game.cleaning_decal.count_remaining() == game.cleaning_decal.total)
	# >=90% triggers the auto chain-clear and finishes within ~0.5s.
	game.cleaning_decal.debug_mark_progress(0.9)
	assert(game.cleaning_decal.trigger_chain_if_needed())
	for i in range(60):
		game.cleaning_decal.update_cleaning(1.0 / 60.0)
	assert(game.cleaning_decal.cleaned_count == game.cleaning_decal.total and game.cleaning_decal.chain_done)
	# E grabs a trash box; LMB lobs it into the bin and grants a material.
	var trash_idx := 1
	var trash_pos: Vector3 = game.props_carry.to_global(game.props_carry.items[trash_idx]["local_pos"] + Vector3(0.0, 0.2, 0.0))
	var tp := trash_pos + game.cabin.global_basis.x * 0.9 + Vector3(0.0, 0.45, 0.0)
	var tdir := (trash_pos - tp).normalized()
	var tpitch := asin(clampf(tdir.y, -1.0, 1.0))
	game.player.reset_pose(tp - Vector3(0.0, PlayerController.EYE_HEIGHT, 0.0), atan2(-tdir.x, -tdir.z), tpitch)
	game.player.head.rotation.x = tpitch
	game._update_reboot_cleaning(0.016)
	assert(game._get_current_interact_target().get("kind") == "trash_prop", "aimed trash prop")
	_key(KEY_E)
	assert(game.props_carry.is_carrying(), "E grabs trash")
	var material: String = str(game.props_carry.items[trash_idx]["material"])
	var mat_before := int(game.inventory.get(material, 0))
	var remain_before: int = game.props_carry.get_remaining_count()
	# A missed throw must not steal the next pickup or award a material.
	game.player.reset_pose(game.cabin.global_position + Vector3(0, Cabin.FLOOR_Y, 1.6), PI, -0.48)
	_click(MOUSE_BUTTON_LEFT)
	var other: Vector3 = game.props_carry.to_global(game.props_carry.items[0].local_pos + Vector3.UP * 0.2)
	_aim_from_floor(game, other)
	_key(KEY_E)
	for tick in range(120):
		game.props_carry.update_props(1.0 / 60)
	assert(game.props_carry.carried_index == 0 and game.props_carry.items[trash_idx].state == "rest")
	game.player.reset_pose(game.cabin.global_position + Vector3(0, Cabin.FLOOR_Y, 3.5), PI, 0)
	_click(MOUSE_BUTTON_RIGHT)
	assert(not game.props_carry.is_carrying() and game.props_carry.items[0].local_pos == game.props_carry.items[0].spawn_pos)
	_aim_from_floor(game, trash_pos)
	_key(KEY_E)
	assert(game.props_carry.carried_index == trash_idx and int(game.inventory.get(material, 0)) == mat_before)
	game.player.reset_pose(game.cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.02, 1.6), -2.443, -0.17)
	await physics_frame
	await physics_frame
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	assert(not game.props_carry.is_carrying(), "LMB throws carried trash")
	for i in range(240):
		game.props_carry.update_props(1.0 / 60.0)
	assert(game.props_carry.get_remaining_count() == remain_before - 1, "trash reached the bin")
	assert(int(game.inventory.get(material, 0)) == mat_before + 1, "bin grants one material")
	game.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M1 card1 mop sweep, chain auto-clear, trash grab and bin throw")
	return true


func _mouse_button(button: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	root.push_input(ev)



func _test_m1_card2(store: RefCounted) -> bool:
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "cabinStage": 2,
		"houseStyle": "classic_log", "tutorialDone": true, "timeOfDay": 0.5, "weather": "clear"}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame
	_key(KEY_0)
	_key(KEY_1)
	game.player.reset_pose(Vector3(0, 2.67, 9.5), 0, 0.05)
	for i in range(2):
		_click(MOUSE_BUTTON_LEFT)
		game.player._update_held_tool_anim(0.32)
		assert(not game.player._struck and game.player._stroke_time > 0)
		game.player._update_held_tool_anim(0.32)
	_key(KEY_4)
	game.player.apply_comfort("reduced", 1.0, false, false)
	assert(not game.player._tool_pivot.visible and game.player._flashlight_beam.is_visible_in_tree())
	_key(KEY_7)
	assert(game.equipped_tool == "hammer" and game.repairs.spots.size() == 4)
	for spot in game.repairs.spots:
		var mount: Node3D = spot.mount
		var feet := mount.global_position + mount.global_basis.z * 1.6
		feet.y = game.cabin.global_position.y + Cabin.FLOOR_Y
		var aim := (mount.global_position - feet - Vector3.UP * PlayerController.EYE_HEIGHT).normalized()
		game.player.reset_pose(feet, atan2(-aim.x, -aim.z), asin(aim.y))
		assert(mount.global_position.y - feet.y <= 2.4)
		_click(MOUSE_BUTTON_LEFT)
		_key(KEY_2)
		game.player._update_held_tool_anim(0.2)
		assert(spot.step == 0 and game.player._stroke_time < 0)
		_key(KEY_7)
		for i in range(spot.fixed.size()):
			game._update_reboot_cleaning(0.36)
			_mouse_button(MOUSE_BUTTON_LEFT, true)
			game._update_reboot_cleaning(0.15)
			game.player._update_held_tool_anim(0.15)
			assert(spot.step == i)
			_mouse_button(MOUSE_BUTTON_LEFT, false)
			_click(MOUSE_BUTTON_LEFT)
			_mouse_button(MOUSE_BUTTON_LEFT, true)
			game.player._update_held_tool_anim(0.03)
			assert(game.player._struck and spot.step == i + 1)
			game.player._update_held_tool_anim(0.22)
			game._update_reboot_cleaning(0.5)
			_mouse_button(MOUSE_BUTTON_LEFT, false)
			assert(spot.step == i + 1 and spot.fixed[i].visible and not spot.loose[i].visible, spot.id)
		game._update_reboot_cleaning(0.4)
		_click(MOUSE_BUTTON_LEFT)
		game.player._update_held_tool_anim(0.38)
		assert(spot.step == spot.fixed.size())
	game.player.apply_comfort("full", 1.0, false, true)
	_key(KEY_8)
	assert(game.equipped_tool == "roller" and game.paint.shade == "warm_gray")
	assert(game.paint.strips.size() == 21)
	var room := game.cabin.global_position
	assert(game.paint.aimed(room + Vector3(0, 1.8, 0), Vector3.FORWARD).is_empty(), "window")
	assert(game.paint.aimed(room + Vector3(0, 1.8, 0), Vector3.BACK).is_empty(), "door")
	assert(game.paint.aimed(room + Vector3(0, 1.8, 0), Vector3.LEFT).is_empty(), "out of range")
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	for i in range(5):
		game.player.reset_pose(room + Vector3(-1.3, Cabin.FLOOR_Y, 2 - i), PI/2, 0)
		var strip := game._aim_renovation()
		assert(not strip.is_empty())
		for tick in range(10):
			game._update_reboot_cleaning(0.05)
		assert(strip.color == "" and strip.progress > 0.89)
		game._update_reboot_cleaning(0.06)
		assert(strip.color == "warm_gray")
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	assert(game.paint.finished.size() == 1)
	for i in range(5):
		_key(KEY_C)
	assert(game.paint.shade == "warm_gray")
	_key(KEY_C)
	assert(game.paint.shade == "ivory")
	game._update_reboot_cleaning(0.6)
	assert(game._aim_renovation().color == "warm_gray")
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	game._update_reboot_cleaning(0.6)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	assert(game._aim_renovation().color == "ivory" and game.paint.finished.size() == 1)
	_key(KEY_6)
	assert(game.equipped_tool == "mop")
	game.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M1 card2 four repairs, timing, continuous rolling, openings and repaint")
	return true


func _test_m1_card3() -> bool:
	var folder := OS.get_temp_dir().path_join("cottage-trial-%s" % ResourceUID.create_id())
	assert(DirAccess.make_dir_absolute(folder) == OK)
	var launcher: Script = load(get_script().resource_path.get_base_dir().path_join("trial.gd"))
	var game: Game = launcher.start_trial(root, folder)
	assert(game != null and game._save_store.path == folder.path_join("trial.json"))
	var store := game._save_store
	assert(FileAccess.file_exists(store.path) and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	var timing := folder.path_join("timing.json")
	assert(JSON.parse_string(FileAccess.get_file_as_string(timing)).first_light_ms == null)
	assert(game.app_phase == "playing" and game.player.is_pointer_locked)
	assert(game._guiding_renovation() and game.cabin.stage == 2 and not game.tutorial_active)
	await physics_frame
	await physics_frame
	game.player.set_physics_process(false)
	var house := game.condition
	house.folder = OS.get_temp_dir().path_join("cottage-test-%s" % ResourceUID.create_id())
	house.before = null
	var gates := game.HouseCondition.new()
	gates.refresh(1, 1.0, game.repairs.spots, 0)
	assert(gates.stage == gates.Stage.RUIN)
	gates.refresh(0, 0.899, game.repairs.spots, 0)
	assert(gates.stage == gates.Stage.RUIN)
	gates.refresh(0, 0.9, game.repairs.spots, 0)
	assert(gates.stage == gates.Stage.CLEARED)
	gates.free()
	var stages := []
	house.stage_changed.connect(func(value): stages.append(value))
	var room := game.cabin.global_position
	var panel := room + Vector3(2.08, Cabin.FLOOR_Y, 0.55)
	game.player.reset_pose(room + Vector3(0, Cabin.FLOOR_Y, 1.45), PI, 0)
	var doorway := game.player.global_transform.translated(Vector3.UP * 0.03)
	assert(game.player.test_move(doorway, Vector3.BACK * 1.3))
	_key(KEY_E)
	assert(game.cabin.door_open)
	await physics_frame
	await physics_frame
	var contact := KinematicCollision3D.new()
	if game.player.test_move(doorway, Vector3.BACK * 1.3, contact):
		print("Door blocked by ", contact.get_collider().get_path(), " at ", contact.get_position(), " normal ", contact.get_normal())
		return false
	var near_bench := Transform3D(Basis.IDENTITY, panel + Vector3.UP * 0.03)
	assert(not game.player.test_move(near_bench, Vector3.BACK * 0.1))
	assert(game.player.test_move(near_bench, Vector3.BACK * 0.8))
	game.player.reset_pose(panel, PI, -0.11)
	for i in range(4):
		await process_frame
	assert(game.hud._quest_title.text.contains("清走垃圾"))
	assert(house.before != null and house.before.get_size() == Vector2i(1600, 900))
	var cottage_px: Color = house.before.get_pixel(800, 450)
	house.before.fill(Color.RED)
	house.before = null
	await game._record_before()
	assert(house.before != null and house.before.get_pixel(800, 450) == cottage_px, "cottage before image restored from disk after reload")
	assert(game._get_current_interact_target().get("kind") == "breaker")
	_key(KEY_E)
	for night in [0.0, 1.0]:
		game.cabin.update_cabin(0.35, 0.0, night, false, "clear", 0.5)
		assert(game.cabin._warm_light.light_energy == 0.0)
	assert(not house.breaker_on and house.hint().contains("缺保险丝"))
	_key(KEY_7)
	for spot in game.repairs.spots:
		var mount: Node3D = spot.mount
		var feet := mount.global_position + mount.global_basis.z * 1.95
		feet.y = room.y + Cabin.FLOOR_Y
		var aim := (mount.global_position - feet - Vector3.UP * PlayerController.EYE_HEIGHT).normalized()
		game.player.reset_pose(feet, atan2(-aim.x, -aim.z), asin(aim.y))
		for i in range(spot.fixed.size()):
			game._update_reboot_cleaning(0.36)
			_click(MOUSE_BUTTON_LEFT)
			game.player._update_held_tool_anim(0.38)
		assert(spot.step == spot.fixed.size())
	game.player.reset_pose(panel, PI, -0.11)
	_key(KEY_E)
	assert(house.breaker_on and house.stage == house.Stage.RUIN)
	var early: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(timing))
	assert(early.first_light_ms != null and early.powered_ms == null)
	_key(KEY_E)
	assert(not house.busy and house.last_pair.is_empty())
	for night in [0.0, 1.0]:
		await process_frame
		game.cabin.update_cabin(0.35, 0.0, night, false, "clear", 0.5)
		assert(game.cabin._warm_light.light_energy > 2.0)
	for item in game.props_carry.items:
		var center: Vector3 = game.props_carry.to_global(item.local_pos + Vector3.UP * 0.2)
		_aim_from_floor(game, center)
		_key(KEY_E)
		assert(game.props_carry.is_carrying())
		# Reproduce throwing straight out of the open door before finding the bin.
		var remaining := game.props_carry.get_remaining_count()
		var before := int(game.inventory.get(item.material, 0))
		game.player.reset_pose(room + Vector3(0, Cabin.FLOOR_Y, 1.6), PI, -0.48)
		_click(MOUSE_BUTTON_LEFT)
		assert(item.state == "flying")
		for tick in range(120):
			game.props_carry.update_props(1.0 / 60)
		assert(item.state == "carried" and item.node.get_parent() == game.player.camera and item.node.visible)
		assert(game.props_carry.get_remaining_count() == remaining and int(game.inventory.get(item.material, 0)) == before)
		game.player.reset_pose(room + Vector3(0, Cabin.FLOOR_Y + 0.02, 1.6), -2.443, -0.17)
		if remaining == 1:
			game.player.reset_pose(room + Vector3(0, Cabin.FLOOR_Y, 3.45), -PI / 2, -0.7)
		await physics_frame
		await physics_frame
		_click(MOUSE_BUTTON_LEFT)
		for tick in range(240):
			game.props_carry.update_props(1.0 / 60)
		assert(item.state == "gone")
		assert(int(game.inventory.get(item.material, 0)) == before + 1)
	game._refresh_condition()
	assert(house.stage == house.Stage.RUIN)
	# Late-cleaning guide: the quest card names the nearest remaining spot and its compass bearing.
	game.cleaning_decal.debug_leave_only([4, 12])
	game.cleaning_decal.update_cleaning(0.016)
	game.player.reset_pose(room + Vector3(0.4, Cabin.FLOOR_Y, 1.4), 0.0, 0.0)
	game._update_guide_hint()
	assert(game.hud._guide_lbl.visible and game.hud._guide_lbl.text.contains("只剩 2 处污渍") and game.hud._guide_lbl.text.contains("金色微光"), game.hud._guide_lbl.text)
	game.cleaning_decal.build_for_cabin()
	game._refresh_condition()
	game._update_guide_hint()
	assert(game.hud._guide_lbl.visible and game.hud._guide_lbl.text.contains("剩余"), game.hud._guide_lbl.text)
	game.condition.grime = 1.0
	game._update_guide_hint()
	assert(not game.hud._guide_lbl.visible, "guide hint clears once cleaning criteria are met")
	game._refresh_condition()
	_key(KEY_6)
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	for spot in game.cleaning_decal.spots:
		var center: Vector3 = game.cleaning_decal.to_global(spot.local_pos)
		_aim_from_floor(game, center)
		for tick in range(12):
			game._update_reboot_cleaning(0.05)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	_key(KEY_8)
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	for i in range(5):
		game.player.reset_pose(room + Vector3(-1.3, Cabin.FLOOR_Y, 2 - i), PI/2, 0)
		for tick in range(12):
			game._update_reboot_cleaning(0.05)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	assert(game.paint.finished.size() == 1)
	assert(game.hud._quest_title.text.contains("拍下"))
	assert(stages == [house.Stage.CLEARED, house.Stage.SEALED, house.Stage.POWERED], str(stages))
	var final_times: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(timing))
	assert(final_times.first_light_ms == early.first_light_ms and final_times.powered_ms >= early.first_light_ms)
	game.player.reset_pose(panel, PI, -0.11)
	var previous := ""
	for i in range(2):
		_key(KEY_E)
		await RenderingServer.frame_post_draw
		await process_frame
		assert(not house.last_pair.is_empty() and previous != house.last_pair)
		previous = house.last_pair
		var original := Image.load_from_file(previous + "_before.png")
		var result := Image.load_from_file(previous + "_after.png")
		assert(original.get_size() == result.get_size() and original.get_data() != result.get_data())
	assert(not game._guiding_renovation() and not game.active_wish.is_empty())
	game.player.reset_pose(panel, 0.0, 0.0)
	assert(game._get_current_interact_target().get("kind") == "workbench")
	game.player.reset_pose(room + Vector3(0, Cabin.FLOOR_Y, 1.45), PI, 0.0)
	assert(game._get_current_interact_target().get("kind") == "door")
	game._sync_reboot_cleaning_to_cabin(true)
	assert(not game.condition.breaker_on and game.condition.before == null)
	assert(game.repairs.spots[0].step == 0 and game.paint.finished.is_empty())
	game.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M1 card3 missing fuse, early power, cleanup, stage catch-up and two photo pairs")
	return true

func _test_m2_card1(store: RefCounted) -> bool:
	# Day phases follow blueprint §3 proportions on a 12-minute day.
	assert(is_equal_approx(DayCycle.DAY_LENGTH_SECONDS, 720.0))
	assert(is_equal_approx(TimeWeather.DAY_DURATION_SECONDS, 720.0))
	assert(DayCycle.phase_for_time(0.20) == DayCycle.Phase.MORNING)
	assert(DayCycle.phase_for_time(0.50) == DayCycle.Phase.DAY)
	assert(DayCycle.phase_for_time(0.80) == DayCycle.Phase.DUSK)
	assert(DayCycle.phase_for_time(0.92) == DayCycle.Phase.NIGHT)
	assert(DayCycle.phase_for_time(0.02) == DayCycle.Phase.NIGHT)
	assert(DayCycle.phase_for_time(0.15) == DayCycle.Phase.MORNING)
	# Night factor stays continuous across phase boundaries (no lighting jump).
	var tw := TimeWeather.new()
	tw.time_of_day = 0.0
	var prev_nf := tw.get_night_factor()
	for step in range(1, 200):
		tw.time_of_day = float(step) / 200.0
		var nf := tw.get_night_factor()
		assert(absf(nf - prev_nf) < 0.06, "night factor jumps at %f: %f -> %f" % [tw.time_of_day, prev_nf, nf])
		prev_nf = nf
	tw.free()

	# Day cycle: dusk warning once, settlement on morning, continuous time_of_day.
	var cycle := DayCycle.new()
	var phases: Array = []
	var warnings: Array = []
	var settled: Array = []
	cycle.phase_changed.connect(func(p: int, _prev: int) -> void: phases.append(p))
	cycle.dusk_warning.connect(func() -> void: warnings.append(1))
	cycle.night_ended.connect(func(d: int) -> void: settled.append(d))
	cycle.sync_state(0.70, 3)
	var t := 0.70
	var day := 3
	cycle.update(0.1, t, day, true)
	assert(cycle.get_phase() == DayCycle.Phase.DAY)
	var steps := 0
	while cycle.get_phase() != DayCycle.Phase.NIGHT and steps < 400:
		t += 0.001
		if t >= 1.0:
			t = 0.0
			day += 1
		cycle.update(0.1, t, day, true)
		steps += 1
	assert(cycle.get_phase() == DayCycle.Phase.NIGHT and steps > 50, "should traverse dusk before night")
	assert(warnings.size() == 1, "dusk warning exactly once")
	assert(phases.has(DayCycle.Phase.DUSK), "dusk phase entered")
	# Dawn settlement holds, emits night_ended once and returns to morning.
	cycle.update(0.1, 0.125, 4, true)
	assert(cycle.get_phase() == DayCycle.Phase.DAWN_SETTLEMENT and settled == [3], str(settled))
	cycle.update(10.5, 0.125, 4, true)
	assert(cycle.get_phase() == DayCycle.Phase.MORNING)
	# Sleep available only at night and jumps to morning settlement once.
	cycle.update(0.1, 0.50, 4, true)
	assert(cycle.get_phase() == DayCycle.Phase.DAY and not cycle.can_sleep())
	cycle.sync_state(0.95, 4)
	assert(cycle.can_sleep() and cycle.get_phase() == DayCycle.Phase.NIGHT)
	var tw2 := TimeWeather.new()
	tw2.time_of_day = 0.95
	tw2.day_count = 4
	assert(cycle.sleep_until_morning(tw2))
	assert(tw2.day_count == 5 and is_equal_approx(tw2.time_of_day, DayCycle.MORNING_START))
	assert(cycle.get_phase() == DayCycle.Phase.DAWN_SETTLEMENT and settled.back() == 4)
	assert(not cycle.can_sleep())
	tw2.free()
	cycle.free()

	# Light network: top tier per tag (never summed), porch only when powered & dark.
	var net := LightNetwork.new()
	root.add_child(net)
	assert(LightNetwork.get_tier_from_blueprint(CraftCatalog.get_by_id("cat_floor_lamp")) == "mid")
	assert(LightNetwork.get_tier_from_blueprint(CraftCatalog.get_by_id("cat_stone_fireplace")) == "high")
	assert(LightNetwork.get_tier_from_blueprint(CraftCatalog.get_by_id("cat_brass_lantern")) == "low")
	assert(LightNetwork.get_tier_from_blueprint(CraftCatalog.get_by_id("cat_lake_desk")) == "low")
	assert(LightNetwork.get_tier_from_blueprint(CraftCatalog.get_by_id("cat_pine_bed")) == "")
	assert(LightNetwork.is_oil_source(CraftCatalog.get_by_id("cat_brass_lantern")))
	assert(not LightNetwork.is_oil_source(CraftCatalog.get_by_id("cat_floor_lamp")))
	var fake_cabin := Cabin.new()
	root.add_child(fake_cabin)
	fake_cabin.set_stage(2)
	var items := [
		{"instanceId": "lamp_low", "blueprint": CraftCatalog.get_by_id("cat_brass_lantern"), "position": [0.0, Cabin.FLOOR_Y, 0.0]},
		{"instanceId": "lamp_mid", "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"), "position": [1.0, Cabin.FLOOR_Y, 0.0]},
		{"instanceId": "lamp_mid2", "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"), "position": [-1.0, Cabin.FLOOR_Y, 0.0]},
	]
	net.update(0.0, [], null, fake_cabin, true, false, true, true, true)
	assert(net.indoor_tier == "none" and net.total_lit_count == 0 and not net.house_powered, "empty cabin unpowered")
	assert(not net.porch_lamp_lit, "unpowered porch stays dark")
	net.update(0.0, items, null, fake_cabin, true, false, true, true, true)
	assert(net.indoor_tier == "mid" and net.indoor_lit_count == 3, "sum not allowed: %s %d" % [net.indoor_tier, net.indoor_lit_count])
	assert(net.house_powered and net.porch_lamp_lit, "placed lit furniture supplies the cabin")
	assert(net.outdoor_tier == "mid" and net.total_lit_count == 4)
	items.append({"instanceId": "fire", "blueprint": CraftCatalog.get_by_id("cat_stone_fireplace"), "position": [1.0, Cabin.FLOOR_Y, -1.0]})
	net.update(0.0, items, null, fake_cabin, true, false, true, true, true)
	assert(net.indoor_tier == "high" and net.indoor_lit_count == 4)
	net.update(0.0, items, null, fake_cabin, true, true, true, true, true)
	assert(net.house_powered and net.main_lamp_lit and net.porch_lamp_lit)
	assert(net.indoor_lit_count == 5 and net.outdoor_tier == "mid" and net.total_lit_count == 6)
	net.update(0.0, items, null, fake_cabin, true, true, false, false, true)
	assert(not net.porch_lamp_lit, "porch lamp off in daylight")
	# Nightly burn accounting: 3 seconds of night with electric + oil lamps, porch lit.
	net.reset_state()
	net.update(1.5, items, null, fake_cabin, true, true, true, true, true)
	net.update(1.5, items, null, fake_cabin, true, true, true, true, true)
	var s := net.settle_night(0)
	assert(int(s.electricSeconds) == 12 and int(s.oilSeconds) == 6, str(s))
	assert(str(s.text).contains("耗电") and str(s.text).contains("耗油"), str(s.text))
	var again := net.settle_night(0)
	assert(int(again.electricSeconds) == 12, "one settlement per night")
	net.queue_free()
	fake_cabin.queue_free()
	await process_frame

	# Game integration: existing story save at lakeside morning starts in 清晨.
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "houseStyle": "classic_log",
		"cabinStage": 2, "tutorialDone": true, "weather": "clear", "timeOfDay": 0.20, "dayCount": 2,
		"storyChapter": 2, "journeyProfile": {"biome": "lakeside", "house_style": "classic_log", "mode": "story", "renovating": true}}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame
	await physics_frame
	assert(game._guiding_renovation())
	assert(game.day_cycle.get_phase() == DayCycle.Phase.MORNING)
	assert(game.day_cycle.get_phase_label() == "清晨")
	assert(game.light_network.outdoor_tier == "none" and not game.light_network.porch_lamp_lit)
	# Toggle T debug shortcut still flips to night and saves.
	_key(KEY_T)
	await process_frame
	assert(game.day_cycle.get_phase() == DayCycle.Phase.NIGHT)
	# Unpowered repair cabin: night porch stays off until breaker or a lit lamp supplies power.
	assert(not game.light_network.porch_lamp_lit and not game.light_network.house_powered)
	assert(not game.cabin.is_porch_lamp_lit())
	# Step through a full night + dawn settlement via _process
	game.time_weather.time_of_day = 0.95
	game.day_cycle.sync_state(0.95, 2)
	await process_frame
	assert(game.day_cycle.get_phase() == DayCycle.Phase.NIGHT)
	assert(not game.light_network.porch_lamp_lit, "renovation before breaker: porch dark at night")
	# A placed lit lamp supplies the cabin's light network; the porch turns on at night.
	var room := game.cabin.global_position
	var lamp_item := {"instanceId": "m2_lamp_test", "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"),
		"position": [room.x - 1.0, room.y + Cabin.FLOOR_Y, room.z - 0.5], "rotationY": 0.0}
	game.placed_items.append(lamp_item)
	game.placement.spawn_placed_item(lamp_item)
	await process_frame
	await process_frame
	assert(game.light_network.house_powered and game.light_network.porch_lamp_lit)
	assert(game.light_network.indoor_tier == "mid" and game.light_network.indoor_lit_count == 1)
	# The status bar shows phase + light summary.
	assert(game.hud._status_period_lbl.text == "夜晚")
	assert(game.hud._status_light_lbl.visible and game.hud._status_light_lbl.text.contains("亮度"))
	# Save/load roundtrip keeps time_of_day and day_count; phase is derived.
	game.time_weather.time_of_day = 0.80
	game.time_weather.day_count = 7
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var saved_state: Dictionary = store.load_state()
	assert(is_equal_approx(float(saved_state.timeOfDay), 0.80) and int(saved_state.dayCount) == 7)
	game.queue_free()
	await process_frame
	# Reload into a fresh scene restores dusk phase.
	var reloaded := Game.new()
	reloaded._save_store = store
	root.add_child(reloaded)
	reloaded.hud.set_start_overlay_visible(false)
	reloaded.player.set_physics_process(false)
	reloaded.player.is_pointer_locked = true
	reloaded.player.camera.current = true
	await physics_frame
	assert(reloaded.day_cycle.get_phase() == DayCycle.Phase.DUSK and reloaded.day_cycle.get_phase_label() == "黄昏")
	assert(reloaded.time_weather.day_count == 7)
	# Sleeping in the placed bed at night triggers the morning settlement and advances the day.
	reloaded.time_weather.time_of_day = 0.95
	reloaded.day_cycle.sync_state(0.95, 7)
	var room2 := reloaded.cabin.global_position
	var bed_item := {"instanceId": "m2_bed_test", "blueprint": CraftCatalog.get_by_id("cat_pine_bed"),
		"position": [room2.x + 1.5, room2.y + Cabin.FLOOR_Y, room2.z - 0.5], "rotationY": 0.0}
	reloaded.placed_items.append(bed_item)
	reloaded.placement.spawn_placed_item(bed_item)
	await physics_frame
	await physics_frame
	assert(reloaded._is_bed_furniture(bed_item) and reloaded._is_sleepable_rest(bed_item))
	var bed_pos := Vector3(room2.x + 1.5, room2.y + Cabin.FLOOR_Y + 0.55, room2.z - 0.5)
	_aim_from_floor(reloaded, bed_pos)
	await physics_frame
	await physics_frame
	assert(reloaded._get_current_interact_target().get("kind") == "furniture", str(reloaded._get_current_interact_target()))
	_key(KEY_E)
	assert(reloaded.day_cycle.get_phase() == DayCycle.Phase.DAWN_SETTLEMENT, "sleep enters dawn settlement")
	assert(reloaded.time_weather.day_count == 8 and is_equal_approx(reloaded.time_weather.time_of_day, DayCycle.MORNING_START))
	assert(reloaded.hud._night_note.visible and reloaded.hud._quest_panel.is_ancestor_of(reloaded.hud._night_note))
	assert(reloaded.hud._night_note.text.begins_with("昨夜："), reloaded.hud._night_note.text)
	reloaded._try_show_evening_summary(8, true, 1.0)
	assert(reloaded._evening_summary_shown_day != 8)
	# Settlement finishes after SETTLEMENT_SECONDS and returns to morning.
	reloaded.day_cycle.update(DayCycle.SETTLEMENT_SECONDS + 0.1, reloaded.time_weather.time_of_day, reloaded.time_weather.day_count, true)
	assert(reloaded.day_cycle.get_phase() == DayCycle.Phase.MORNING)
	assert(reloaded.hud._night_note.visible)
	assert(reloaded.hud._night_note.get_index() == 0)
	reloaded._on_dusk_warning()
	assert(not reloaded.hud._night_note.visible)
	assert(reloaded.hud._night_note.get_index() > 0)
	assert(reloaded.hud._night_note.get_theme_color("font_shadow_color") == Color(0.0, 0.0, 0.0, 0.38))
	reloaded.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M2 card1 day phases, dusk warning, settlement, sleep, light tiers, porch power, status and save")
	return true


func _test_m2_card2(store: RefCounted) -> bool:
	# Cabin door bolt invariants: bolted implies closed; opening throws the bolt.
	var fake_cabin := Cabin.new()
	root.add_child(fake_cabin)
	fake_cabin.set_stage(2)
	fake_cabin.set_door_bolted(true)
	assert(fake_cabin.door_bolted and not fake_cabin.door_open and fake_cabin.is_door_bolted())
	fake_cabin.set_door_open(true)
	assert(fake_cabin.door_open and not fake_cabin.door_bolted, "opening the door throws the bolt")
	fake_cabin.set_door_open(false)
	assert(fake_cabin.toggle_door_bolt() and fake_cabin.door_bolted)
	fake_cabin.queue_free()
	await process_frame

	# Game integration on a lakeside story cabin (renovating, daytime start).
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "houseStyle": "classic_log",
		"cabinStage": 2, "tutorialDone": true, "weather": "clear", "timeOfDay": 0.50, "dayCount": 3,
		"storyChapter": 2, "journeyProfile": {"biome": "lakeside", "house_style": "classic_log", "mode": "story", "renovating": true}}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame
	await physics_frame
	assert(not game.cabin.door_bolted and not game.get_night_physical_state().get("curtains_shielded", true))
	var actions: Array = []
	game.night_physical_action.connect(func(a: String) -> void: actions.append(a))

	# Curtains: shield-tagged furniture toggles its closed state with E.
	var room := game.cabin.global_position
	var curtain_item := {"instanceId": "m2_curtains_test", "blueprint": CraftCatalog.get_by_id("cat_linen_curtains"),
		"position": [room.x, room.y + Cabin.FLOOR_Y, room.z - 2.42], "rotationY": 0.0}
	game.placed_items.append(curtain_item)
	game.placement.spawn_placed_item(curtain_item)
	await physics_frame
	await physics_frame
	assert(game._is_shield_furniture(curtain_item) and game._get_shield_tier(curtain_item) == "high")
	var curtain_node := game.placement.get_placed_node("m2_curtains_test")
	assert(curtain_node != null and curtain_node.get_node_or_null("ShieldPanels") != null)
	assert(not (curtain_node.get_node("ShieldPanels") as Node3D).visible, "curtains start drawn open")
	assert(game.get_night_physical_state().get("has_shield_furniture", false))
	assert(not game.get_night_physical_state().get("curtains_shielded", true))
	_aim_from_floor(game, Vector3(room.x, room.y + Cabin.FLOOR_Y + 0.9, room.z - 2.42))
	await physics_frame
	await physics_frame
	assert(game._get_current_interact_target().get("kind") == "furniture", str(game._get_current_interact_target()))
	assert(game._get_furniture_action_kind(curtain_item) == "shield")
	_key(KEY_E)
	assert(bool(curtain_item.get("shieldClosed", false)), "E draws the curtains")
	assert((curtain_node.get_node("ShieldPanels") as Node3D).visible, "centre panels cover the gap")
	assert(actions.has("curtain_draw"))
	var shielded_state: Dictionary = game.get_night_physical_state()
	assert(shielded_state.get("curtains_shielded", false) and shielded_state.get("shield_tier") == "high")
	game._process(0.016)
	assert(str(game.hud._status_light_lbl.text).contains("窗帘已拉"), game.hud._status_light_lbl.text)
	_key(KEY_E)
	assert(not bool(curtain_item.get("shieldClosed", false)), "E opens the curtains again")
	assert(not (curtain_node.get_node("ShieldPanels") as Node3D).visible)
	assert(actions.has("curtain_open"))
	# Draw them again so the reload below restores the closed state.
	_key(KEY_E)
	assert(bool(curtain_item.get("shieldClosed", false)))

	# Lights: toggling a lamp updates the light network in the same frame.
	var lamp_item := {"instanceId": "m2_lamp_card2", "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"),
		"position": [room.x - 1.0, room.y + Cabin.FLOOR_Y, room.z - 0.5], "rotationY": 0.0}
	game.placed_items.append(lamp_item)
	game.placement.spawn_placed_item(lamp_item)
	await physics_frame
	await physics_frame
	game._process(0.016)
	assert(game.light_network.indoor_tier == "mid" and game.light_network.total_lit_count == 1,
		"lamp lit tier: %s count %d" % [game.light_network.indoor_tier, game.light_network.total_lit_count])
	_aim_from_floor(game, Vector3(room.x - 1.0, room.y + Cabin.FLOOR_Y + 0.7, room.z - 0.5))
	await physics_frame
	await physics_frame
	assert(game._get_current_interact_target().get("kind") == "furniture", str(game._get_current_interact_target()))
	_key(KEY_E)
	assert(not bool(lamp_item.get("isLit", true)), "E switches the lamp off")
	assert(game.light_network.indoor_tier == "none" and game.light_network.total_lit_count == 0,
		"same-frame sync: tier drops to none, got %s %d" % [game.light_network.indoor_tier, game.light_network.total_lit_count])
	assert(actions.has("lights_off"))
	var dark_state: Dictionary = game.get_night_physical_state()
	assert(dark_state.get("interior_lights_off", false) and dark_state.get("interior_lights_at_most_low", false))
	_key(KEY_E)
	assert(bool(lamp_item.get("isLit", true)) and game.light_network.indoor_tier == "mid")
	assert(actions.has("lights_on"))
	_key(KEY_E)
	assert(not bool(lamp_item.get("isLit", true)) and game.light_network.indoor_tier == "none")

	# Door bolt ritual at night from inside: close -> bolt -> unbolt -> open -> close -> bolt.
	game.cabin.set_door_open(false)
	game.cabin.set_door_bolted(false)
	game._door_just_unbolted = false
	game.time_weather.time_of_day = 0.95
	game.day_cycle.sync_state(0.95, game.time_weather.day_count)
	game.player.reset_pose(room + Vector3(0, Cabin.FLOOR_Y, 1.45), PI, 0.0)
	await physics_frame
	await physics_frame
	assert(game._get_current_interact_target().get("kind") == "door", str(game._get_current_interact_target()))
	_key(KEY_E)
	assert(game.cabin.door_bolted and not game.cabin.door_open, "first E at night bolts the door")
	assert(actions.has("door_bolt"))
	game._process(0.016)
	assert(str(game.hud._status_light_lbl.text).contains("门闩已拉"), game.hud._status_light_lbl.text)
	_key(KEY_E)
	assert(not game.cabin.door_bolted and not game.cabin.door_open, "second E throws the bolt")
	assert(actions.has("door_unbolt"))
	_key(KEY_E)
	assert(game.cabin.door_open and not game.cabin.door_bolted, "third E pushes the door open")
	assert(actions.has("door_open"))
	_key(KEY_E)
	assert(not game.cabin.door_open and not game.cabin.door_bolted, "fourth E closes the door")
	_key(KEY_E)
	assert(game.cabin.door_bolted and not game.cabin.door_open, "fifth E bolts it again")

	# Save roundtrip: bolt, curtain and lamp states persist; reload restores them.
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var saved_state: Dictionary = store.load_state()
	assert(bool(saved_state.get("doorBolted", false)), "doorBolted persisted")
	var saved_curtain: Dictionary = {}
	var saved_lamp: Dictionary = {}
	for item_v: Variant in saved_state.get("placedItems", []):
		if item_v is Dictionary:
			if str((item_v as Dictionary).get("instanceId", "")) == "m2_curtains_test":
				saved_curtain = item_v
			elif str((item_v as Dictionary).get("instanceId", "")) == "m2_lamp_card2":
				saved_lamp = item_v
	assert(bool(saved_curtain.get("shieldClosed", false)), "shieldClosed persisted in placedItems")
	assert(saved_lamp.has("isLit") and not bool(saved_lamp.get("isLit", true)), "lamp off persisted")
	game.queue_free()
	await process_frame
	await process_frame
	var reloaded := Game.new()
	reloaded._save_store = store
	root.add_child(reloaded)
	reloaded.hud.set_start_overlay_visible(false)
	reloaded.player.set_physics_process(false)
	reloaded.player.is_pointer_locked = true
	reloaded.player.camera.current = true
	await physics_frame
	await physics_frame
	await process_frame
	assert(reloaded.cabin.door_bolted and not reloaded.cabin.door_open, "bolt restored on load")
	var restored_curtain := reloaded.placement.get_placed_node("m2_curtains_test")
	assert(restored_curtain != null and (restored_curtain.get_node("ShieldPanels") as Node3D).visible,
		"closed curtains restored on load")
	assert(reloaded.get_night_physical_state().get("curtains_shielded", false))
	var restored_lamp := reloaded.placement.get_placed_node("m2_lamp_card2")
	assert(restored_lamp != null and not restored_lamp.get_node("BlueprintLight").visible, "lamp off restored on load")
	reloaded.queue_free()
	await process_frame

	# Old saves without the new keys default to unbolted / curtains open.
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "houseStyle": "classic_log",
		"cabinStage": 2, "tutorialDone": true, "weather": "clear", "timeOfDay": 0.50, "dayCount": 1,
		"storyChapter": 2, "journeyProfile": {"biome": "lakeside", "house_style": "classic_log", "mode": "story", "renovating": true}}) == OK)
	var legacy := Game.new()
	legacy._save_store = store
	root.add_child(legacy)
	legacy.hud.set_start_overlay_visible(false)
	await physics_frame
	await physics_frame
	assert(not legacy.cabin.door_bolted, "legacy save defaults to unbolted")
	legacy.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M2 card2 door bolt ritual, curtain shield, same-frame light switching, persistence and legacy defaults")
	return true


func _test_m2_card3(store: RefCounted) -> bool:
	# Night director: first-night guarantee, physical branches, timeouts,
	# same-night anti-retrigger, save restore and the morning summary line.
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "houseStyle": "classic_log",
		"cabinStage": 2, "tutorialDone": true, "weather": "clear", "timeOfDay": 0.50, "dayCount": 0,
		"storyChapter": 2, "journeyProfile": {"biome": "lakeside", "house_style": "classic_log", "mode": "story", "renovating": true}}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame
	await physics_frame
	var room := game.cabin.global_position
	var curtain_item := {"instanceId": "m2_curtains_card3", "blueprint": CraftCatalog.get_by_id("cat_linen_curtains"),
		"position": [room.x, room.y + Cabin.FLOOR_Y, room.z - 2.42], "rotationY": 0.0}
	game.placed_items.append(curtain_item)
	game.placement.spawn_placed_item(curtain_item)
	await physics_frame
	await physics_frame
	assert(game.night_director != null and game.night_director.get_active_event_id().is_empty())

	# Daytime never draws.
	var day_ctx: Dictionary = game._build_night_director_ctx()
	assert(not bool(day_ctx.get("is_night", true)))
	game.night_director.update_tick(20.0, day_ctx)
	assert(game.night_director.get_active_event_id().is_empty(), "daytime must not draw night events")

	# Night outside the cabin and penthouse context never draw.
	game.time_weather.time_of_day = 0.95
	game.day_cycle.sync_state(0.95, 0)
	game.player.reset_pose(room + Vector3(0, 0.1, 6.0), 0.0, 0.0)
	await physics_frame
	assert(not bool(game._build_night_director_ctx().get("inside_cabin", true)))
	game.night_director.update_tick(20.0, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id().is_empty(), "outside at night must not draw")
	game.player.reset_pose(room + Vector3(0, Cabin.FLOOR_Y, 0.5), 0.0, 0.0)
	await physics_frame
	var pent_ctx: Dictionary = game._build_night_director_ctx()
	pent_ctx["is_penthouse"] = true
	game.night_director.update_tick(20.0, pent_ctx)
	assert(game.night_director.get_active_event_id().is_empty(), "penthouse must not draw")

	# First night inside the own cabin: knock_01 is guaranteed after the grace.
	game.night_director.update_tick(8.5, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id() == "knock_01", "first night guarantees knock_01")
	game.night_director.update_tick(0.06, game._build_night_director_ctx())
	assert(absf(game.cabin.door_wiggle_offset) > 0.03, "knock shakes the door pivot: %f" % game.cabin.door_wiggle_offset)

	# Branch: bolt the door -> wet paper strip + flags + settlement line.
	game.cabin.set_door_bolted(true)
	game.night_director.update_tick(0.05, game._build_night_director_ctx())
	game.night_physical_action.emit("door_bolt")
	assert(game.night_director.get_active_event_id().is_empty(), "bolt resolves the knock")
	assert(bool(game.night_flags.get("knock_01_done", false)) and bool(game.night_flags.get("note_under_door", false)))
	var paper: Node3D = game.cabin.get_node_or_null("NightPaperStrip")
	assert(paper != null and paper.visible, "paper strip appears under the door")
	var doortext := false
	for line_text: String in game.night_director.get_settlement_lines(0):
		doortext = doortext or line_text.contains("纸条")
	assert(doortext, "bolt result recorded for the morning summary")

	# Morning summary splices the night line after the light-network text.
	game._on_night_ended(0)
	assert(game.hud._night_note.text.begins_with("昨夜："), game.hud._night_note.text)
	assert(game.hud._night_note.text.contains("湿纸条"), game.hud._night_note.text)
	assert(not paper.visible, "paper strip is taken in by morning")

	# Branch: timeout pays the lamp-oil cost (1 -> 0, never negative).
	game.night_flags = {"lamp_oil": 1}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.95, 1)
	assert(game.night_director.debug_start_event("knock_01", 1))
	game.night_director.update_tick(3.0, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id() == "knock_01")
	game.night_director.update_tick(33.0, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id().is_empty(), "knock times out at 35s")
	assert(bool(game.night_flags.get("knock_01_done_ignored", false)))
	assert(int(game.night_flags.get("lamp_oil", -1)) == 0, "timeout cost deducts lamp oil once")

	# Branch: lights off + stand still. Moving resets the still timer.
	game.night_flags = {}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.95, 2)
	assert(game.night_director.debug_start_event("knock_01", 2))
	game.night_director.update_tick(0.05, game._build_night_director_ctx())
	game.night_physical_action.emit("lights_off")
	var move_ctx: Dictionary = game._build_night_director_ctx()
	move_ctx["interior_lights_off"] = true
	move_ctx["player_velocity"] = Vector3(2.0, 0.0, 0.0)
	game.night_director.update_tick(3.0, move_ctx)
	assert(game.night_director.get_active_event_id() == "knock_01", "moving breaks the stand-still")
	var still_ctx: Dictionary = game._build_night_director_ctx()
	still_ctx["interior_lights_off"] = true
	still_ctx["player_velocity"] = Vector3.ZERO
	game.night_director.update_tick(4.2, still_ctx)
	assert(game.night_director.get_active_event_id().is_empty(), "dark and still resolves the knock")
	assert(bool(game.night_flags.get("played_dead", false)))

	# Branch: unbolt then open -> cloth bag, lamp oil granted on the spot.
	game.night_flags = {}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.95, 3)
	game.cabin.set_door_open(false)
	game.cabin.set_door_bolted(true)
	assert(game.night_director.debug_start_event("knock_01", 3))
	game.night_director.update_tick(0.05, game._build_night_director_ctx())
	game.night_physical_action.emit("door_unbolt")
	assert(game.night_director.get_active_event_id() == "knock_01", "unbolting alone does not resolve")
	# No tick between unbolt and open: _last_ctx still says bolted=true, so the
	# director must read the fresh cabin state instead of the stale context.
	game.cabin.set_door_bolted(false)
	game.night_physical_action.emit("door_open")
	assert(game.night_director.get_active_event_id().is_empty(), "opening resolves the knock")
	assert(bool(game.night_flags.get("found_bag", false)) and int(game.night_flags.get("lamp_oil", 0)) == 1)
	var bag: Node3D = game.cabin.get_node_or_null("NightClothBag")
	assert(bag != null and bag.visible, "cloth bag left outside the door")

	# Window branch: curtain draw retreats frost and figure; no same-night redraw.
	game.night_flags = {}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.95, 4)
	assert(game.night_director.debug_start_event("window_stare", 4))
	game.night_director.update_tick(3.0, game._build_night_director_ctx())
	var figure: Node3D = game.cabin.get_node_or_null("NightWindowFigure")
	assert(figure != null and figure.visible, "figure stands outside the window")
	game.night_director.update_tick(0.05, game._build_night_director_ctx())
	game.night_physical_action.emit("curtain_draw")
	assert(bool(game.night_flags.get("stare_blocked", false)))
	game.night_director.update_tick(1.6, game._build_night_director_ctx())
	assert(not figure.visible, "figure fades after the curtain draw")
	game.night_director.update_tick(20.0, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id() != "window_stare", "window event cannot redraw the same night")

	# Window branch: peeking close to the glass at night gets noticed.
	game.night_flags = {}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.95, 5)
	game.player.reset_pose(room + Vector3(0.95, Cabin.FLOOR_Y, -2.15), 0.0, 0.0)
	await physics_frame
	assert(game.night_director.debug_start_event("window_stare", 5))
	game.night_director.update_tick(0.9, game._build_night_director_ctx())
	assert(bool(game.night_flags.get("stare_noticed", false)), "peeking resolves as noticed")
	assert(game.night_director.get_active_event_id().is_empty())

	# Window branch: flashlight aimed at the figure scares it off (+ noise).
	game.night_flags = {}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.95, 6)
	game.player.reset_pose(room + Vector3(0.95, Cabin.FLOOR_Y, 0.8), 0.0, 0.0)
	await physics_frame
	var flash_figure: Node3D = game.cabin.get_node_or_null("NightWindowFigure")
	assert(game.night_director.debug_start_event("window_stare", 6))
	var flash_ctx: Dictionary = game._build_night_director_ctx()
	flash_ctx["flashlight_active"] = true
	flash_ctx["player_forward"] = Vector3(0, 0, 1)
	game.night_director.update_tick(0.6, flash_ctx)
	assert(game.night_director.get_active_event_id() == "window_stare", "flashlight aimed away must not resolve")
	flash_ctx["player_forward"] = (flash_figure.global_position + Vector3.UP * 1.25 - game.player.global_position).normalized()
	game.night_director.update_tick(0.6, flash_ctx)
	assert(bool(game.night_flags.get("stare_scared", false)), "flashlight resolves as scared")
	assert(int(game.night_flags.get("noise_pollution", 0)) == 1)

	# Window timeout: it leaves on its own near dawn.
	game.night_flags = {}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.95, 7)
	assert(game.night_director.debug_start_event("window_stare", 7))
	game.night_director.update_tick(41.0, game._build_night_director_ctx())
	assert(bool(game.night_flags.get("stare_timeout", false)))
	assert(game.night_director.get_active_event_id().is_empty())

	# Slice-only knock timing, including a bolt thrown before the sound.
	for bolted: bool in [false, true]:
		game.night_flags = {}
		game.night_director.sync_flags(game.night_flags)
		game.day_cycle.sync_state(0.95, 8)
		assert(game.night_director.debug_start_event("knock_01", 8))
		var ctx := game._build_night_director_ctx()
		ctx.slice_first_night = true
		ctx.door_bolted = bolted
		game.night_director.update_tick(1.9 if bolted else 17.9, ctx)
		assert(game.night_director.get_active_event_id() == "knock_01")
		game.night_director.update_tick(0.2, ctx)
		assert(game.night_director.get_active_event_id().is_empty())
		assert(bool(game.night_flags.get("note_under_door" if bolted else "knock_01_done_ignored", false)))

	# Settlement while an event is still open: finalize applies its timeout.
	game.night_flags = {"lamp_oil": 1}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.95, 9)
	assert(game.night_director.debug_start_event("knock_01", 9))
	game.night_director.update_tick(2.0, game._build_night_director_ctx())
	game._on_night_ended(9)
	assert(game.night_director.get_active_event_id().is_empty(), "settlement closes the open knock")
	assert(bool(game.night_flags.get("knock_01_done_ignored", false)))
	assert(int(game.night_flags.get("lamp_oil", -1)) == 0, "finalized timeout pays the lamp-oil cost")
	assert(game.hud._night_note.text.contains("敲门声持续了一会儿"), game.hud._night_note.text)

	# Natural draw path: with knock already done, window_stare draws on its own
	# (seeded per night) and cannot redraw once resolved the same night.
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	game.player.reset_pose(room + Vector3(0, Cabin.FLOOR_Y, 0.5), PI, 0.0)
	await physics_frame
	var found_night := -1
	for n in range(20, 40):
		game.day_cycle.sync_state(0.95, n)
		game.night_director.update_tick(9.0, game._build_night_director_ctx())
		if game.night_director.get_active_event_id() == "window_stare":
			found_night = n
			break
	assert(found_night >= 20, "window_stare draws naturally within 20 nights")
	game.night_director.update_tick(41.0, game._build_night_director_ctx())
	assert(bool(game.night_flags.get("stare_timeout", false)))
	game.night_director.update_tick(20.0, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id().is_empty(), "no third event the same night")

	# Save roundtrip: resolved flags and morning lines survive a reload.
	game.night_flags = {"lamp_oil": 2}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.95, 8)
	game.cabin.set_door_bolted(true)
	assert(game.night_director.debug_start_event("knock_01", 8))
	game.night_director.update_tick(0.05, game._build_night_director_ctx())
	game.night_physical_action.emit("door_bolt")
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var saved_state: Dictionary = store.load_state()
	assert(bool(saved_state.night_flags.get("knock_01_done", false)), "knock flags persisted")
	assert(int(saved_state.night_flags.get("lamp_oil", 0)) == 2)
	assert(saved_state.night_flags.get("night_result_lines", {}).has("8"), "morning lines persisted")
	game.queue_free()
	await process_frame
	await process_frame
	var reloaded := Game.new()
	reloaded._save_store = store
	root.add_child(reloaded)
	reloaded.hud.set_start_overlay_visible(false)
	await physics_frame
	await physics_frame
	await process_frame
	assert(bool(reloaded.night_flags.get("knock_01_done", false)), "knock flags restored")
	assert(reloaded.night_director.has_flag("note_under_door"))
	var restored_paper: Node3D = reloaded.cabin.get_node_or_null("NightPaperStrip")
	assert(restored_paper != null and restored_paper.visible, "paper strip restored on load")
	var restored_line := false
	for line_text2: String in reloaded.night_director.get_settlement_lines(8):
		restored_line = restored_line or line_text2.contains("纸条")
	assert(restored_line, "morning line restored on load")
	# After that night's settlement the paper is taken in for good: re-syncing
	# the same flags (a later reload) must not resurrect it.
	reloaded._on_night_ended(8)
	assert(not restored_paper.visible)
	reloaded.night_director.sync_flags(reloaded.night_flags)
	assert(not restored_paper.visible, "settled paper strip stays hidden after reload")
	reloaded.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M2 card3 knock and window-stare physical events, first night, settlement lines and save restore")
	return true


func _test_m2_trial() -> bool:
	# Human first-night launcher (Play-M2.cmd): isolated save, glazed cabin
	# at dusk with curtains/lamp placed, timing recorded, and the base
	# morning settlement still runs (trial callback must not shadow it).
	var folder := OS.get_temp_dir().path_join("cottage-m2trial-%s" % ResourceUID.create_id())
	assert(DirAccess.make_dir_absolute(folder) == OK)
	var launcher: Script = load(get_script().resource_path.get_base_dir().path_join("trial_m2.gd"))
	var game: Game = launcher.start_trial(root, folder)
	assert(game != null and game._save_store.path == folder.path_join("trial.json"))
	assert(not game.v3_lifestyle, "M2 trial keeps the legacy night director live")
	await physics_frame
	await physics_frame
	game.player.set_physics_process(false)
	assert(game.cabin.stage == 2 and game.night_director != null)
	assert(game.condition.folder == folder.path_join("photos"))
	var mask := game.time_weather._roof_collider
	assert(mask.visible)
	for corner: Vector3 in [Vector3(-3.2, -0.4, -2.6), Vector3(3.2, 3.4, 2.6)]:
		assert(AABB(-mask.size * 0.5, mask.size).has_point(mask.to_local(game.cabin.to_global(corner))))
	assert(game.get_night_physical_state().get("has_shield_furniture", false))
	var timing_path := folder.path_join("timing.json")
	assert(FileAccess.file_exists(timing_path))
	var timing: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(timing_path))
	assert(timing.knock_started_ms == null and timing.morning_ms == null)
	assert(timing.performance.quality == game.graphics_quality and timing.performance.frames == 0)
	game.hud.mode_selected.emit("free_build")
	assert(game.game_mode == "story" and game.journey_profile.mode == "story")
	game.hud.story_switch_to_decorate_clicked.emit()
	assert(game.game_mode == "story" and game.player.movement_enabled)
	game.day_cycle.sync_state(0.92, 0)
	game.night_director.update_tick(8.5, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id() == "knock_01")
	game.night_physical_action.emit("door_bolt")
	game.day_cycle.night_ended.emit(0)
	assert(bool(game.night_flags.get("night_props_cleared", false)), "base _on_night_ended ran finalize")
	assert(game.hud._night_note.text.begins_with("昨夜："), game.hud._night_note.text)
	timing = JSON.parse_string(FileAccess.get_file_as_string(timing_path))
	assert(timing.morning_ms != null and int(timing.morning_night_day) == 0)
	assert(timing.first_sandbox_request_ms != null and timing.knock_started_ms != null)
	assert(timing.knock_trigger == "door_bolt" and not timing.settlement_lines.is_empty())
	# Verify the draw mask follows a rotated home and releases a roofless frame.
	var weather := game.time_weather
	var origin := Vector3(20.0, 3.0, -5.0)
	weather.set_roof_collider_pos(origin, PI / 2.0)
	weather.update_weather(0.0, origin, true)
	var layers := [weather._rain_mat, weather._rain_veil_mat, weather._rain_splash_mat, weather._mist_mat]
	for layer: ShaderMaterial in layers:
		var to_local_space: Transform3D = layer.get_shader_parameter("world_to_cabin")
		assert((to_local_space * (origin + Vector3(0, 1.8, -3))).is_equal_approx(Vector3(3, 0, 0)))
		assert(layer.get_shader_parameter("shelter_half_size") == mask.size * 0.5)
	weather.update_weather(0.0, origin, false)
	for layer: ShaderMaterial in layers:
		assert(layer.get_shader_parameter("shelter_half_size") == Vector3.ZERO)
	var final_quality := game.graphics_quality
	game.graphics_quality = "low" if final_quality != "low" else "balanced"
	var exit_quality := game.graphics_quality
	game.queue_free()
	await process_frame
	await process_frame
	timing = JSON.parse_string(FileAccess.get_file_as_string(timing_path))
	assert(timing.performance.quality == exit_quality and timing.morning_ms != null)
	print("PASS M2 first-night human launcher isolation, staging and settlement recording")
	return true


func _test_m3_shed(store: RefCounted) -> bool:
	# M3 card 2: the Laogu shed has its own trash/grime/repairs/paint saved
	# under commissions.comm_01_laogu.shed; home renovation stays untouched
	# and installing the battery afterwards keeps the shed progress.
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "cabinStage": 2,
		"houseStyle": "classic_log", "tutorialDone": true, "timeOfDay": 0.5, "weather": "clear"}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame
	var comm = game.commission
	assert(comm.shed_props.items.size() == 6 and comm.shed_cleaning.total == 19
		and comm.shed_repairs.spots.size() == 3 and comm.shed_paint.strips.size() == 12, "shed systems built")
	# Rebuilding the spot sets is idempotent, and shed progress handlers
	# stay inert before the order is accepted.
	comm.shed_repairs.build_for_shed()
	comm.shed_repairs.build_for_shed()
	comm.shed_paint.build_for_shed()
	comm.shed_paint.build_for_shed()
	game.repairs.build_for_cabin()
	game.repairs.build_for_cabin()
	assert(comm.shed_repairs.spots.size() == 3 and comm.shed_paint.strips.size() == 12 and game.repairs.spots.size() == 4, "spot rebuilds are idempotent")
	comm.shed_props._finish_binned(5)
	comm.shed_paint.roll(comm.shed_paint.strips[0], 1.0)
	assert(game.commissions_state.get("comm_01_laogu") == null, "no shed state written before accepting")
	comm.bind(game.commissions_state)
	game.player.reset_pose(Vector3(6, 0, 0), 0, -0.35)
	game._sync_commission()
	assert(game._get_current_interact_target().get("kind") == "commission", "board prompt")
	_key(KEY_E)
	await process_frame
	assert(comm.active() and comm.phase() == "waiting", "order accepted")
	assert(game.commissions_state["comm_01_laogu"].get("shed") is Dictionary, "shed progress slot created")
	assert(int(game.inventory.get("rough_fabric", 0)) == 2, "prepaid cloth kept")
	# Grab the first shed trash with E and lob it into the shed bin.
	var item0_pos: Vector3 = (comm.shed_props.items[0]["node"] as Node3D).global_position + Vector3(0, 0.25, 0)
	_aim_shed_point(game, item0_pos, Vector3(4.95, 0, -48.15))
	game._update_reboot_cleaning(0.016)
	assert(game._get_current_interact_target().get("kind") == "trash_prop_shed", "aimed shed trash")
	_key(KEY_E)
	assert(comm.shed_props.is_carrying(), "E grabs shed trash")
	var mat0: String = str(comm.shed_props.items[0]["material"])
	var mat_before := int(game.inventory.get(mat0, 0))
	_aim_shed_point(game, comm.shed_props.get_bin_world_pos() + Vector3(0, 0.55, 0), Vector3(6.75, 0, -46.35))
	game._update_reboot_cleaning(0.016)
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	assert(not comm.shed_props.is_carrying(), "LMB throws shed trash")
	for i in range(240):
		comm.shed_props.update_props(1.0 / 60.0)
	assert(comm.shed_props.get_binned_indices().size() == 1 and comm.shed_props.get_binned_indices()[0] == 0, "shed trash binned and indexed")
	assert(int(game.inventory.get(mat0, 0)) == mat_before + 1, "shed bin grants a material")
	assert((game.commissions_state["comm_01_laogu"].shed.trash as Array).size() == 1, "binned index persisted in state")
	assert(not comm.task_done("clear_all"), "clear_all not done yet")
	# Carrying home trash into the shed must not hijack the shed systems:
	# the home trash stays active and shed trash cannot be grabbed meanwhile.
	var home_pos: Vector3 = game.props_carry.to_global(game.props_carry.items[0]["local_pos"] + Vector3(0.0, 0.2, 0.0))
	_aim_from_floor(game, home_pos)
	game._update_reboot_cleaning(0.016)
	assert(game._get_current_interact_target().get("kind") == "trash_prop", "aimed home trash")
	_key(KEY_E)
	assert(game.props_carry.is_carrying(), "E grabs home trash")
	var shed_item1_pos: Vector3 = (comm.shed_props.items[1]["node"] as Node3D).global_position + Vector3(0, 0.25, 0)
	_aim_shed_point(game, shed_item1_pos, Vector3(shed_item1_pos.x + 0.8, 0, shed_item1_pos.z + 1.1))
	game._update_reboot_cleaning(0.016)
	assert(game._active_props() == game.props_carry, "home trash stays active at the shed")
	assert(game._get_current_interact_target().get("kind") == "trash_carrying", "shed trash not grabbable while carrying home trash")
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	for i in range(240):
		game.props_carry.update_props(1.0 / 60.0)
	assert(game.props_carry.is_carrying(), "thrown home trash at the shed misses and returns to hand")
	_click(MOUSE_BUTTON_RIGHT)
	assert(not game.props_carry.is_carrying() and not comm.shed_props.is_carrying(), "right-click puts home trash down")
	# Right-click gently places shed trash; walking off the platform puts it back.
	shed_item1_pos = (comm.shed_props.items[1]["node"] as Node3D).global_position + Vector3(0, 0.25, 0)
	_aim_shed_point(game, shed_item1_pos, Vector3(shed_item1_pos.x + 0.8, 0, shed_item1_pos.z + 1.1))
	game._update_reboot_cleaning(0.016)
	assert(game._get_current_interact_target().get("kind") == "trash_prop_shed", "aimed shed trash again")
	_key(KEY_E)
	assert(comm.shed_props.is_carrying(), "E grabs shed trash again")
	_click(MOUSE_BUTTON_RIGHT)
	assert(not comm.shed_props.is_carrying() and str(comm.shed_props.items[1]["state"]) == "rest", "right-click places shed trash")
	shed_item1_pos = (comm.shed_props.items[1]["node"] as Node3D).global_position + Vector3(0, 0.25, 0)
	_aim_shed_point(game, shed_item1_pos, Vector3(shed_item1_pos.x + 0.8, 0, shed_item1_pos.z + 1.1))
	game._update_reboot_cleaning(0.016)
	_key(KEY_E)
	assert(comm.shed_props.is_carrying(), "shed trash re-grabbed after placing")
	game.player.reset_pose(Vector3(0, Cabin.FLOOR_Y, 0), 0, -0.1)
	game._update_reboot_cleaning(0.016)
	assert(not comm.shed_props.is_carrying() and str(comm.shed_props.items[1]["state"]) == "rest", "leaving the platform puts shed trash back")
	# Throw the second shed trash into the bin for real.
	shed_item1_pos = (comm.shed_props.items[1]["node"] as Node3D).global_position + Vector3(0, 0.25, 0)
	_aim_shed_point(game, shed_item1_pos, Vector3(shed_item1_pos.x + 0.8, 0, shed_item1_pos.z + 1.1))
	game._update_reboot_cleaning(0.016)
	_key(KEY_E)
	assert(comm.shed_props.is_carrying(), "shed trash grabbed for the bin")
	_aim_shed_point(game, comm.shed_props.get_bin_world_pos() + Vector3(0, 0.55, 0), Vector3(6.75, 0, -46.35))
	game._update_reboot_cleaning(0.016)
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	for i in range(240):
		comm.shed_props.update_props(1.0 / 60.0)
	assert(comm.shed_props.get_binned_indices().size() == 2, "second shed trash binned")
	# Scrub every shed grime spot with the mop; the >=90% chain finishes the rest.
	_key(KEY_6)
	assert(game.equipped_tool == "mop")
	for i in range(comm.shed_cleaning.spots.size()):
		if str(comm.shed_cleaning.spots[i]["state"]) == "done":
			continue
		var spot_center: Vector3 = comm.shed_cleaning.to_global(comm.shed_cleaning.spots[i]["local_pos"])
		var toward := Vector3(6, 0, -47) - Vector3(spot_center.x, 0, spot_center.z)
		if toward.length() < 0.05:
			toward = Vector3(0, 0, 1)
		var scrub_feet := Vector3(spot_center.x, 0, spot_center.z) + toward.normalized() * 1.55
		_aim_shed_point(game, spot_center, scrub_feet)
		_mouse_button(MOUSE_BUTTON_LEFT, true)
		var start_count: int = comm.shed_cleaning.cleaned_count
		for tick in range(30):
			game._update_reboot_cleaning(0.05)
			if comm.shed_cleaning.cleaned_count > start_count:
				break
		_mouse_button(MOUSE_BUTTON_LEFT, false)
		game._update_reboot_cleaning(0.016)
	for tick in range(60):
		comm.shed_cleaning.update_cleaning(1.0 / 60.0)
	assert(comm.shed_cleaning.get_ratio() >= 0.9 and comm.task_done("clean_floor"), "shed grime cleaned to 90%+")
	# Hammer every shed repair spot to completion.
	_key(KEY_7)
	assert(game.equipped_tool == "hammer")
	for spot_value: Variant in comm.shed_repairs.spots:
		var repair_spot: Dictionary = spot_value
		var guard := 0
		while int(repair_spot.step) < repair_spot.fixed.size() and guard < 8:
			guard += 1
			var mount: Node3D = repair_spot["mount"]
			var front := mount.global_basis.z
			front.y = 0.0
			var repair_feet := mount.global_position + front.normalized() * 1.45
			repair_feet.y = 0.0
			_aim_shed_point(game, mount.global_position, repair_feet)
			game._update_shed_renovation(0.4, true)
			_click(MOUSE_BUTTON_LEFT)
			game.player._update_held_tool_anim(0.17)
			game.player._update_held_tool_anim(0.22)
			game._update_reboot_cleaning(0.016)
	assert(comm.shed_repairs.all_done() and comm.task_done("seal_all"), "shed repairs done")
	assert((game.commissions_state["comm_01_laogu"].shed.repairs as Dictionary).size() == 3, "repair steps persisted")
	# Roll every shed strip in the default warm gray and record the wall color.
	_key(KEY_8)
	assert(game.equipped_tool == "roller" and comm.shed_paint.shade == "warm_gray")
	_key(KEY_C)
	assert(comm.shed_paint.shade == "ivory" and game.paint.shade == "warm_gray", "C cycles only the shed roller at the shed")
	for i in range(4):
		_key(KEY_C)
	assert(comm.shed_paint.shade == "warm_gray", "C cycles back to warm gray")
	for i in range(comm.shed_paint.strips.size()):
		var paint_strip: Dictionary = comm.shed_paint.strips[i]
		var base: Node3D = paint_strip["base"]
		var strip_center: Vector3 = base.global_position + Vector3(0, 1.4, 0)
		var strip_front := base.global_basis.z
		strip_front.y = 0.0
		var paint_feet := strip_center + strip_front.normalized() * 1.6
		paint_feet.y = 0.0
		_aim_shed_point(game, strip_center, paint_feet)
		_mouse_button(MOUSE_BUTTON_LEFT, true)
		for tick in range(10):
			game._update_shed_renovation(0.2, true)
			if str(comm.shed_paint.strips[i].color) == "warm_gray":
				break
		_mouse_button(MOUSE_BUTTON_LEFT, false)
	assert(comm.shed_paint.all_painted() and comm.task_done("paint_wall"), "shed walls painted")
	assert(str(comm.shed_snapshot().wall_color) == "warm_gray", "wall color recorded for quirk settlement")
	# Bin the rest of the shed trash so clear_all ticks.
	for i in range(comm.shed_props.items.size()):
		if str(comm.shed_props.items[i]["state"]) != "gone":
			comm.shed_props._finish_binned(i)
	assert(comm.shed_props.get_remaining_count() == 0 and comm.task_done("clear_all"), "clear_all ticks")
	# Home renovation is untouched by all of the shed work.
	assert(game.props_carry.get_remaining_count() == 7 and game.cleaning_decal.cleaned_count == 0, "home debris untouched")
	assert(game.paint.finished.is_empty(), "home paint untouched")
	for home_spot: Variant in game.repairs.spots:
		assert(int(home_spot.step) == 0, "home repairs untouched")
	# Persist and reload into a fresh scene: shed progress returns, home stays ruined.
	game._persist_state()
	var saved_shed: Dictionary = store.load_state().commissions["comm_01_laogu"]["shed"]
	assert(str(saved_shed.wall_color) == "warm_gray" and (saved_shed.paint as Array).size() == 12
		and (saved_shed.trash as Array).size() == 6, "shed progress in the save file")
	game.queue_free()
	await process_frame
	var game2 := Game.new()
	game2._save_store = store
	root.add_child(game2)
	game2.hud.set_start_overlay_visible(false)
	game2.player.set_physics_process(false)
	game2.player.is_pointer_locked = true
	game2.player.camera.current = true
	await physics_frame
	var comm2 = game2.commission
	assert(comm2.active() and comm2.phase() == "waiting", "order still waiting after reload")
	assert(comm2.shed_props.get_remaining_count() == 0 and comm2.shed_cleaning.get_ratio() >= 0.99, "shed trash/grime restored")
	assert(comm2.shed_repairs.all_done() and comm2.shed_paint.all_painted(), "shed repairs/paint restored")
	assert(str(comm2.shed_snapshot().wall_color) == "warm_gray", "wall color restored")
	assert(game2.props_carry.get_remaining_count() == 7 and game2.cleaning_decal.cleaned_count == 0, "home still untouched after reload")
	# Installing the battery afterwards keeps the shed renovation (save v3 compat).
	game2.player.reset_pose(Vector3(6, 0.5, -2.1), -0.48, -0.65)
	game2._sync_commission()
	assert(game2._get_current_interact_target().get("kind") == "commission", "battery prompt")
	_key(KEY_E)
	assert(comm2.phase() == "held" and game2.player.heavy_load, "battery carried two-handed")
	game2.player.reset_pose(Vector3(6, 0, -47), 0, -0.46)
	game2._sync_commission()
	_key(KEY_E)
	assert(comm2.phase() == "installed" and comm2.task_done("install_battery"), "battery installed")
	assert(comm2.shed_paint.all_painted() and str(comm2.shed_snapshot().wall_color) == "warm_gray", "install keeps shed paint")
	# Pulling the shed breaker (renovate-first order): power_on ticks, the
	# shed lamp lights, the horizon id is recorded and home stays untouched.
	_aim_shed_point(game2, comm2.POWER_BOX, Vector3(5.4, 0, -47.8))
	game2._sync_commission()
	assert(game2._get_current_interact_target().get("kind") == "commission", "power box prompt")
	_key(KEY_E)
	assert(comm2.powered() and comm2.task_done("power_on"), "shed powered")
	assert(comm2.shed_lamp_light.visible, "shed lamp lit")
	assert(game2.horizon_lights.has("lakeside_laogu_shed"), "horizon id recorded")
	assert(game2.horizon_beacon.is_lit("lakeside_laogu_shed"), "beacon proxy lit")
	assert(not game2.condition.breaker_on, "home breaker untouched")
	assert(comm2.shed_paint.all_painted(), "power keeps shed paint")
	_key(KEY_E)
	assert(comm2.powered() and game2.horizon_lights.count("lakeside_laogu_shed") == 1, "second pull keeps one horizon id")
	game2._persist_state()
	var saved2: Dictionary = store.load_state()
	assert(str(saved2.commissions["comm_01_laogu"]["phase"]) == "installed", "installed phase persisted")
	assert((saved2.commissions["comm_01_laogu"]["shed"]["paint"] as Array).size() == 12, "shed paint persisted with install")
	assert(saved2.horizon_lights.has("lakeside_laogu_shed"), "horizon id persisted")
	assert(bool(saved2.commissions["comm_01_laogu"]["shed"]["power_on"]), "power_on persisted")
	# Legacy/partial shed saves: missing shed defaults are created on bind,
	# an invalid dropped position falls back to waiting keeping shed progress,
	# and a save taken mid-chain resumes the chain after load.
	game2._load_reboot_state({"version": 3, "commissions": {"active": "comm_01_laogu", "comm_01_laogu": {"phase": "held"}}, "inventory": {}, "placedItems": []})
	assert(comm2.phase() == "held" and comm2.shed_props.get_remaining_count() == 6, "held without shed defaults")
	assert(not comm2.powered(), "legacy shed without power_on defaults to dark")
	assert(game2.commissions_state["comm_01_laogu"].get("shed") is Dictionary, "shed defaults created on bind")
	game2._load_reboot_state({"version": 3, "commissions": {"active": "comm_01_laogu", "comm_01_laogu": {"phase": "dropped", "shed": {"trash": [1], "grime": [], "repairs": {}, "paint": [], "wall_color": ""}}}, "inventory": {}, "placedItems": []})
	assert(comm2.phase() == "waiting" and comm2.shed_props.get_remaining_count() == 5, "invalid dropped falls back keeping shed")
	game2._load_reboot_state({"version": 3, "commissions": {"active": "comm_01_laogu", "comm_01_laogu": {"phase": "dropped", "position": [6, 1, -20], "shed": {"trash": [2], "grime": [], "repairs": {}, "paint": [], "wall_color": ""}}}, "inventory": {}, "placedItems": []})
	assert(comm2.phase() == "dropped" and comm2.shed_props.get_remaining_count() == 5, "valid dropped kept with shed")
	var almost_clean: Array = []
	for i in range(18):
		almost_clean.append(i)
	game2._load_reboot_state({"version": 3, "commissions": {"active": "comm_01_laogu", "comm_01_laogu": {"phase": "waiting", "shed": {"trash": [], "grime": almost_clean, "repairs": {}, "paint": [], "wall_color": ""}}}, "inventory": {}, "placedItems": []})
	assert(comm2.shed_cleaning.get_ratio() >= 0.9, "mid-chain save restored at 90%+")
	for tick in range(120):
		comm2.shed_cleaning.update_cleaning(1.0 / 60.0)
	assert(comm2.shed_cleaning.cleaned_count == comm2.shed_cleaning.total, "remaining spots chain-clear after load")
	# Battery dropped beside the power box: aiming between the two must
	# pick the battery up (prompt priority), not pull the dead breaker.
	game2._load_reboot_state({"version": 3, "commissions": {"active": "comm_01_laogu", "comm_01_laogu": {"phase": "dropped", "position": [5.3, 0.2, -48.3], "shed": {"trash": [], "grime": [], "repairs": {}, "paint": [], "wall_color": ""}}}, "horizon_lights": [], "inventory": {}, "placedItems": []})
	assert(comm2.phase() == "dropped", "battery dropped by the breaker")
	game2._sync_commission()
	_aim_shed_point(game2, Vector3(5.06, 0.82, -48.8), Vector3(4.9, 0, -47.2))
	game2._sync_commission()
	var overlap_target: Dictionary = game2._get_current_interact_target()
	assert(overlap_target.get("kind") == "commission" and str(overlap_target.get("hint", "")).contains("抱起"), "overlap prompt prefers the battery")
	_key(KEY_E)
	assert(comm2.phase() == "held" and not comm2.powered(), "overlap E picks up the battery")
	# Missing-battery order: the breaker does nothing until the battery is
	# in; after installing (battery-first order) the same box powers up.
	game2._load_reboot_state({"version": 3, "commissions": {"active": "comm_01_laogu", "comm_01_laogu": {"phase": "waiting", "shed": {"trash": [], "grime": [], "repairs": {}, "paint": [], "wall_color": ""}}}, "horizon_lights": [], "inventory": {}, "placedItems": []})
	assert(not comm2.powered() and comm2.phase() == "waiting", "fresh shed unpowered")
	_aim_shed_point(game2, comm2.POWER_BOX, Vector3(5.4, 0, -47.8))
	game2._sync_commission()
	assert(game2._get_current_interact_target().get("kind") == "commission", "unpowered box prompt")
	_key(KEY_E)
	assert(not comm2.powered() and not game2.horizon_lights.has("lakeside_laogu_shed"), "no battery, no power")
	game2.player.reset_pose(Vector3(6, 0.5, -2.1), -0.48, -0.65)
	game2._sync_commission()
	_key(KEY_E)
	assert(comm2.phase() == "held", "battery carried (power order)")
	game2.player.reset_pose(Vector3(6, 0, -47), 0, -0.46)
	game2._sync_commission()
	_key(KEY_E)
	assert(comm2.phase() == "installed", "battery installed (power order)")
	_aim_shed_point(game2, comm2.POWER_BOX, Vector3(5.4, 0, -47.8))
	game2._sync_commission()
	_key(KEY_E)
	assert(comm2.powered() and game2.horizon_beacon.is_lit("lakeside_laogu_shed"), "powered in battery-first order")
	# A save whose horizon list lost the id self-heals from shed power_on,
	# and the lamp + lever + beacon proxy all rebuild on load. Duplicate,
	# blank and non-string entries are cleaned on the way in.
	game2._load_reboot_state({"version": 3, "commissions": {"active": "comm_01_laogu", "comm_01_laogu": {"phase": "installed", "shed": {"trash": [], "grime": [], "repairs": {}, "paint": [], "wall_color": "", "power_on": true}}}, "horizon_lights": ["", "lakeside_laogu_shed", "lakeside_laogu_shed", 7], "inventory": {}, "placedItems": []})
	assert(game2.horizon_lights.count("lakeside_laogu_shed") == 1, "horizon id self-heals and dedupes on load")
	assert(comm2.powered() and comm2.shed_lamp_light.visible, "lamp relit after load")
	assert(is_equal_approx(comm2.shed_lever.rotation.x, PI - 0.82), "lever up after load")
	assert(game2.horizon_beacon.is_proxy_visible("lakeside_laogu_shed"), "beacon rebuilt after load")
	game2.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M3 shed trash, scrub chain, repairs, warm-gray paint, wall color, save/reload, home isolation, battery install, shed power-on and horizon beacon")
	return true


func _test_m3_delivery(store: RefCounted) -> bool:
	# M3 card 4: checklist placement (warm_lamp_01, bed_simple, chair_wood),
	# shed-only bounds & home isolation, incomplete inspection warning,
	# partial-quirk vs full-quirk delivery, rewards, before/after photos,
	# walkie-talkie banter, and save/reload recovery.
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "cabinStage": 2,
		"houseStyle": "classic_log", "tutorialDone": true, "timeOfDay": 0.5, "weather": "clear"}) == OK)
	var photo_dir := OS.get_cache_dir().path_join("lakeside-m3-delivery-%d" % Time.get_ticks_msec())
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame
	var comm = game.commission
	comm.folder = photo_dir
	comm.shed_before = null
	# Accept commission at bridge board.
	game.player.reset_pose(Vector3(6, 0, 0), 0, -0.35)
	game._sync_commission()
	_key(KEY_E)
	await process_frame
	assert(comm.active(), "commission accepted")
	await comm.capture_before()
	for _try in range(10):
		if comm.shed_before != null:
			break
		await process_frame
		await comm.capture_before()
	assert(comm.shed_before != null, "before snapshot captured")
	assert(FileAccess.file_exists(comm.before_image_path()), "shed before image persisted to disk")
	var shed_px: Color = comm.shed_before.get_pixel(800, 450)
	comm.shed_before.fill(Color.RED)
	comm.shed_before = null
	await comm.capture_before()
	assert(comm.shed_before != null and comm.shed_before.get_pixel(800, 450) == shed_px, "shed before image restored from disk after reload")
	# Finish renovation + battery + power (ivory walls first to test partial quirk).
	for i in range(comm.shed_props.items.size()):
		comm.shed_props._finish_binned(i)
	var all_grime: Array = []
	for i in range(comm.shed_cleaning.spots.size()):
		all_grime.append(i)
	comm.shed_cleaning.apply_saved_cleaned(all_grime)
	game.commissions_state["comm_01_laogu"]["shed"]["grime"] = all_grime
	for spot_v: Variant in comm.shed_repairs.spots:
		var sp: Dictionary = spot_v
		sp.step = sp.fixed.size()
		comm.record_repair(str(sp.id), int(sp.step))
	comm.shed_repairs.apply_saved_steps(comm.shed_repairs.get_steps())
	var ivory_colors: Array = []
	for i in range(comm.shed_paint.strips.size()):
		ivory_colors.append("ivory")
	comm.shed_paint.apply_saved_colors(ivory_colors)
	game.commissions_state["comm_01_laogu"]["shed"]["paint"] = ivory_colors
	game.commissions_state["comm_01_laogu"]["shed"]["wall_color"] = "ivory"
	game.commissions_state["comm_01_laogu"]["phase"] = "installed"
	game.commissions_state["comm_01_laogu"]["install_battery"] = true
	game.commissions_state["comm_01_laogu"]["shed"]["power_on"] = true
	comm.bind(game.commissions_state)
	game._on_shed_powered_on()
	# Non-qualifying catalog item rejected at shed (home active_wish untouched);
	# qualifying alternatives resolve by category+attributes, not by fixed model.
	game.player.reset_pose(Vector3(6, 0, -46.5), 0, -0.1)
	game._sync_commission()
	var wish_before: Dictionary = game.active_wish.duplicate(true)
	game._on_catalog_item_selected("cat_pressed_flower")
	assert(not game.placement.is_active and game.active_wish == wish_before, "non-qualifying item rejected at shed")
	assert(comm.slot_for_catalog_id("cat_cozy_sofa") == "chair_wood", "sittable sofa fills chair slot")
	assert(comm.slot_for_catalog_id("cat_deck_lounger") == "bed_simple", "lie-down lounger fills bed slot")
	assert(comm.slot_for_catalog_id("cat_brass_lantern") == "warm_lamp_01", "warm lantern fills lamp slot")
	assert(comm.slot_for_catalog_id("cat_aquarium_tank") == "", "cold/non-lighting item fills no slot")
	assert(comm.slot_for_catalog_id("cat_woven_rug") == "", "rug with lie-down tag but decor category fills no slot")
	assert(comm.slot_for_catalog_id("cat_attic_tatami_bed") == "bed_simple", "tatami bed fills bed slot")
	assert(comm.slot_for_catalog_id("cat_modern_l_sofa") == "chair_wood", "modern L sofa fills chair slot")
	assert(comm.slot_for_catalog_id("cat_sunken_lounge_nook") == "chair_wood", "sunken lounge fills chair slot")
	assert(comm.slot_for_catalog_id("cat_xmas_sleigh_bench") == "chair_wood", "sleigh bench fills chair slot")
	assert(comm.slot_for_catalog_id("cat_cc0_modern_sofa") == "chair_wood", "cc0 sofa fills chair slot")
	assert(comm.slot_for_catalog_id("cat_cc0_modern_armchair") == "chair_wood", "cc0 armchair fills chair slot")
	assert(comm.slot_for_catalog_id("cat_cc0_lounge_chair") == "chair_wood", "cc0 lounge chair fills chair slot")
	assert(comm.slot_for_catalog_id("cat_cc0_ottoman") == "chair_wood", "cc0 ottoman fills chair slot")
	assert(comm.slot_for_catalog_id("cat_freestanding_bathtub") == "", "bathtub with sit-in-soak tag fills no slot")
	assert(comm.slot_for_catalog_id("cat_garden_lamp_post") == "warm_lamp_01", "garden lamp post fills lamp slot")
	assert(comm.slot_for_catalog_id("cat_iron_chandelier") == "warm_lamp_01", "iron chandelier fills lamp slot")
	assert(comm.slot_for_catalog_id("cat_cc0_desk_lamp") == "warm_lamp_01", "cc0 desk lamp fills lamp slot")
	assert(comm.slot_for_catalog_id("cat_cc0_ceiling_lamp") == "warm_lamp_01", "cc0 ceiling lamp fills lamp slot")
	assert(comm.slot_for_catalog_id("cat_xmas_snowman_lamp") == "warm_lamp_01", "festival lamp fills lamp slot")
	assert(comm.slot_for_catalog_id("cat_lake_desk") == "", "desk with built-in lamp fills no slot")
	assert(comm.slot_for_catalog_id("cat_stone_fireplace") == "", "fireplace does not take lamp slot")
	assert(comm.slot_for_catalog_id("cat_modern_stone_fireplace") == "", "modern fireplace fills no slot")
	assert(comm.resolve_record_slot("warm_lamp_01", {"catalogId": "cat_aquarium_tank", "commissionItem": "warm_lamp_01"}) == "", "known ineligible catalogId does not phantom-complete via fallback")
	assert(not comm.place_shed_item("warm_lamp_01", {"position": [6.0, 0.35, -47.0], "rotationY": 0.0}), "place without blueprint or catalogId rejected")
	assert(not comm.is_item_placed("warm_lamp_01"), "rejected no-info place wrote no lamp record")
	assert(not comm.place_shed_item("warm_lamp_01", {"blueprint": CraftCatalog.get_by_id("cat_aquarium_tank"), "position": [6.0, 0.35, -47.0], "rotationY": 0.0}), "known ineligible aquarium place rejected")
	assert(not comm.place_shed_item("warm_lamp_01", {"blueprint": CraftCatalog.get_by_id("cat_pressed_flower"), "position": [6.0, 0.35, -47.0], "rotationY": 0.0}), "known ineligible pressed flower place rejected")
	assert(CraftCatalog.catalog_id(comm.make_blueprint_for_item("chair_wood")) == "cat_rocking_chair", "slot blueprint issues default rocking chair")
	# Extra (non-slot) shed furniture: floor items may be placed freely in the shed
	# without counting toward the three required slots or quirk light tags.
	var extra_before_children: int = comm.shed_furniture_group.get_child_count()
	var extra_before_missing_count: int = (comm.missing_required_items() as Array).size()
	var extra_rec: Dictionary = comm.place_shed_extra_item({"catalogId": "cat_woven_rug", "blueprint": CraftCatalog.get_by_id("cat_woven_rug"), "position": [6.0, 0.35, -47.0], "rotationY": 0.0, "dyeId": ""})
	assert(not extra_rec.is_empty() and str(extra_rec.get("catalogId", "")) == "cat_woven_rug" and str(extra_rec.get("commissionItem", "x")) == "" and str(extra_rec.get("lightTag", "x")) == "", "extra rug placed inside shed with empty slot/light tags")
	assert(comm.shed_furniture_group.get_child_count() == extra_before_children + 1, "extra rug adds one shed node")
	assert(comm.missing_required_items().size() == extra_before_missing_count and not comm.is_item_placed("warm_lamp_01") and not comm.is_item_placed("bed_simple") and not comm.is_item_placed("chair_wood"), "extra rug leaves three-slot missing list unchanged")
	assert(comm.place_shed_extra_item({"catalogId": "cat_woven_rug", "blueprint": CraftCatalog.get_by_id("cat_woven_rug"), "position": [0.0, 0.35, 0.0], "rotationY": 0.0}).is_empty(), "extra rug outside shed rejected")
	assert(comm.place_shed_extra_item({"catalogId": "cat_nope_extra_rug", "position": [6.0, 0.35, -47.0], "rotationY": 0.0}).is_empty(), "extra rug with unknown catalog rejected")
	assert(comm.place_shed_extra_item({"catalogId": "cat_pressed_flower", "blueprint": CraftCatalog.get_by_id("cat_pressed_flower"), "position": [6.0, 0.35, -47.0], "rotationY": 0.0}).is_empty(), "wall item rejected by extra API")
	# Slot catalog item must not enter through the extra API (symmetric with place_shed_item rejecting slotless items).
	var extra_placed_before_lamp_reject := (game.commissions_state["comm_01_laogu"]["shed"]["placed"] as Dictionary).size()
	assert(comm.place_shed_extra_item({"catalogId": "cat_floor_lamp", "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"), "position": [6.0, 0.35, -47.0], "rotationY": 0.0}).is_empty() and comm.shed_furniture_group.get_child_count() == extra_before_children + 1 and (game.commissions_state["comm_01_laogu"]["shed"]["placed"] as Dictionary).size() == extra_placed_before_lamp_reject and not comm.is_item_placed("warm_lamp_01"), "slot floor lamp rejected by extra API without new record or lamp slot completion")
	game._on_catalog_item_selected("cat_woven_rug")
	assert(game.placement.is_active and game._shed_placement_key == "__extra__" and CraftCatalog.catalog_id(game._pending_placement_bp) == "cat_woven_rug", "catalog rug starts shed extra placement")
	game.placement.cancel(true)
	assert(not game.placement.is_active and game._shed_placement_key == "" and comm.shed_furniture_group.get_child_count() == extra_before_children + 1, "cancelled extra placement adds no record")
	game._on_catalog_item_selected("cat_pressed_flower")
	assert(not game.placement.is_active and game._shed_placement_key == "", "wall catalog item rejected at shed extra entry")
	var extra_inst_id := str(extra_rec.get("instanceId", ""))
	assert(extra_inst_id.begins_with("shed_extra_"), "extra instance id uses shed_extra prefix")
	var extra_dye_before := str(extra_rec.get("dyeId", ""))
	var extra_next_dye := CraftCatalog.get_next_dye_id(extra_dye_before)
	var extra_recolored: Dictionary = comm.recolor_shed_item(extra_inst_id)
	assert(extra_next_dye != extra_dye_before and not extra_recolored.is_empty() and str(extra_recolored.get("dyeId", "")) == extra_next_dye, "extra rug recolors by instance id")
	var extra_removed: Dictionary = comm.remove_shed_item(extra_inst_id)
	assert(not extra_removed.is_empty() and comm.shed_furniture_group.get_child_count() == extra_before_children, "extra rug removed by instance id")
	comm.restore_shed_item(extra_removed)
	assert(comm.shed_furniture_group.get_child_count() == extra_before_children + 1, "restored extra rug rebuilds its node")
	# Real F relocate of the extra: aim at its node (same _aim_shed_point pattern as the KEY_C lamp segment),
	# start relocate, then persist before confirming — the autosave must keep the extra by its instanceId key.
	var extra_node: Node3D = null
	for child_v: Variant in comm.shed_furniture_group.get_children():
		var child_node := child_v as Node3D
		if child_node != null and str(child_node.get_meta("instance_id", "")) == extra_inst_id:
			extra_node = child_node
			break
	assert(extra_node != null, "extra rug node exists for KEY_F relocate")
	var extra_pos: Vector3 = extra_node.global_position
	var extra_center_y := 0.15
	if extra_node.has_meta("local_aabb"):
		var extra_aabb_v: Variant = extra_node.get_meta("local_aabb")
		if extra_aabb_v is AABB:
			var extra_aabb: AABB = extra_aabb_v
			extra_center_y = clampf(extra_aabb.get_center().y, 0.05, 1.4)
	var extra_xz := Vector3(extra_pos.x, 0.0, extra_pos.z)
	var extra_feet_candidates: Array[Vector3] = [extra_xz + Vector3(1.13, 0.0, 1.13), extra_xz + Vector3(1.6, 0.0, 0.0), extra_xz + Vector3(0.0, 0.0, 1.6), extra_xz + Vector3(-1.13, 0.0, 1.13), extra_xz + Vector3(1.13, 0.0, -1.13), extra_xz + Vector3(-1.6, 0.0, 0.0), extra_xz + Vector3(0.0, 0.0, -1.6), extra_xz + Vector3(-1.13, 0.0, -1.13)]
	var aimed_extra := false
	for feet_v: Vector3 in extra_feet_candidates:
		_aim_shed_point(game, Vector3(extra_pos.x, extra_pos.y + extra_center_y, extra_pos.z), feet_v)
		await physics_frame
		if game.placement.get_aimed_placed_item_id() == extra_inst_id:
			aimed_extra = true
			break
	assert(aimed_extra, "aimed extra rug node for KEY_F relocate")
	game._sync_commission()
	_key(KEY_F)
	await process_frame
	assert(game.placement.is_active and game._shed_placement_key == "__extra__" and not game._relocating_shed_item.is_empty(), "KEY_F started extra relocate")
	game._persist_state()
	var extra_mid_saved: Dictionary = store.load_state()
	assert((extra_mid_saved.commissions["comm_01_laogu"]["shed"]["placed"] as Dictionary).has(extra_inst_id), "mid-relocate persist keeps shed extra by instance id")
	game.placement.cancel(true)
	await process_frame
	assert(not game.placement.is_active and comm.shed_furniture_group.get_child_count() == extra_before_children + 1, "cancelled extra relocate restores rug")
	# Second distinct extra: ids must be unique, non-empty and shed_extra_-prefixed; cleaned up in this segment.
	var extra2_rec: Dictionary = comm.place_shed_extra_item({"catalogId": "cat_potted_plant", "blueprint": CraftCatalog.get_by_id("cat_potted_plant"), "position": [7.5, 0.35, -48.5], "rotationY": 0.0, "dyeId": ""})
	var extra2_inst_id := str(extra2_rec.get("instanceId", ""))
	assert(not extra2_rec.is_empty() and not extra2_inst_id.is_empty() and not extra_inst_id.is_empty() and extra2_inst_id != extra_inst_id and extra2_inst_id.begins_with("shed_extra_") and extra_inst_id.begins_with("shed_extra_"), "second extra gets a distinct shed_extra instance id")
	assert(not comm.remove_shed_item(extra2_inst_id).is_empty() and comm.shed_furniture_group.get_child_count() == extra_before_children + 1, "second extra cleaned up in segment")
	# First extra is retained through slot placement, delivery and the full reload below;
	# later child-count expectations include it (3 slots + 1 extra) until the tail cleanup.
	game._on_catalog_item_selected("cat_cozy_sofa")
	assert(game.placement.is_active and game._shed_placement_key == "chair_wood" and CraftCatalog.catalog_id(game._pending_placement_bp) == "cat_cozy_sofa", "catalog choice starts placement with chosen sofa")
	game.placement.cancel(true)
	assert(not game.placement.is_active and not comm.is_item_placed("chair_wood"), "cancelled sofa choice leaves chair slot empty")
	# Place warm_lamp_01 via real input on supply box; verify outside-shed rejection first.
	_aim_shed_point(game, comm.SUPPLY_BOX, Vector3(5.3, 0, -45.6))
	game._sync_commission()
	assert(game._get_current_interact_target().get("kind") == "commission_supply", "supply box prompt")
	var supply_hint_empty := str(game._get_current_interact_target().get("hint", ""))
	assert(supply_hint_empty.contains("暖光灯具") and supply_hint_empty.contains("（0/3）") and supply_hint_empty.contains("自选同类"), "supply prompt guides Tab catalog self-select at 0/3")
	var place_label := ""
	for task_v: Variant in comm.order.get("required_tasks", []):
		if str((task_v as Dictionary).get("id", "")) == "place_required":
			place_label = str((task_v as Dictionary).get("label", ""))
	assert(place_label == "摆放家具（同类就行）", "place_required label uses category tone")
	assert(str(comm.sheet.text).contains("摆放家具（同类就行）"), "sheet shows category-tone label")
	_key(KEY_E)
	await process_frame
	assert(game.placement.is_active and game._shed_placement_key == "warm_lamp_01", "started warm_lamp_01 placement")
	assert(not comm.place_shed_item("warm_lamp_01", {"blueprint": CraftCatalog.get_by_id("cat_floor_lamp"), "position": [0.0, 0.35, 0.0], "rotationY": 0.0}), "home coords rejected for shed item")
	_aim_shed_point(game, Vector3(4.5, 0.0, -48.2), Vector3(5.8, 0, -46.2))
	await physics_frame
	game.placement.update_preview()
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	await process_frame
	assert(comm.is_item_placed("warm_lamp_01") and not comm.task_done("place_required"), "warm_lamp_01 placed, 2 still missing")
	assert(game.placed_items.is_empty() and game.placement.placed_group.get_child_count() == 0, "home placed_items untouched")
	# Attempting to deliver with 2 missing items fails and names the missing items.
	_aim_shed_point(game, comm.shed_board, Vector3(6.2, 0, -47.2))
	game._sync_commission()
	var deliver_target := game._get_current_interact_target()
	assert(deliver_target.get("kind") == "commission_deliver", "shed_board is delivery point")
	var deliver_hint := str(deliver_target.get("hint", ""))
	assert(deliver_hint.contains("摆放家具（同类就行，缺：") and deliver_hint.contains("能躺的床") and deliver_hint.contains("能坐的椅子"), "prompt names missing furniture in category tone")
	_key(KEY_E)
	await process_frame
	assert(not comm.delivered() and comm.active(), "incomplete shed cannot deliver")
	# Place bed_simple via supply box and chair_wood via Tab catalog selection.
	_aim_shed_point(game, comm.SUPPLY_BOX, Vector3(5.3, 0, -45.6))
	game._sync_commission()
	var supply_hint_one := str(game._get_current_interact_target().get("hint", ""))
	assert(supply_hint_one.contains("能躺的床") and supply_hint_one.contains("（1/3）") and supply_hint_one.contains("自选同类"), "supply prompt keeps count and self-select guidance at 1/3")
	_key(KEY_E)
	await process_frame
	_aim_shed_point(game, Vector3(7.2, 0.0, -47.2), Vector3(5.4, 0, -45.8))
	await physics_frame
	game.placement.update_preview()
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	await process_frame
	assert(comm.is_item_placed("bed_simple"), "bed_simple placed")
	game._on_catalog_item_selected("cat_rocking_chair")
	await process_frame
	assert(game.placement.is_active and game._shed_placement_key == "chair_wood", "catalog starts chair_wood placement")
	_aim_shed_point(game, Vector3(4.8, 0.0, -46.8), Vector3(6.2, 0, -45.2))
	await physics_frame
	game.placement.update_preview()
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	await process_frame
	# Retained extra rug is still present: 3 required slots + 1 extra = 4 nodes.
	assert(comm.task_done("place_required") and comm.shed_furniture_group.get_child_count() == 4, "all 3 shed items placed plus retained extra")
	assert(game.placed_items.is_empty(), "home still empty after placing 3 shed items")
	var shed_lamp_before: Dictionary = comm.placed_record_for_slot("warm_lamp_01")
	var shed_lamp_old_dye := str(shed_lamp_before.get("dyeId", ""))
	var shed_lamp_next_dye := CraftCatalog.get_next_dye_id(shed_lamp_old_dye)
	assert(shed_lamp_next_dye != shed_lamp_old_dye, "next dye differs from old dye (get_next_dye_id is not identity)")
	var shed_recolored: Dictionary = comm.recolor_shed_item("shed_warm_lamp_01")
	assert(not shed_recolored.is_empty() and str(shed_recolored.get("dyeId", "")) == shed_lamp_next_dye, "shed lamp recolor returns next dye")
	assert(str(comm.placed_record_for_slot("warm_lamp_01").get("dyeId", "")) == shed_lamp_next_dye, "shed lamp record dye updated after recolor")
	assert(comm.recolor_shed_item("shed_unknown_xyz").is_empty() and comm.shed_furniture_group.get_child_count() == 4, "unknown shed recolor is no-op (3 slots + retained extra)")
	# Old save fallback: a lamp record without instanceId still recolors by its slot-derived id.
	var fallback_before_dye := str(comm.placed_record_for_slot("warm_lamp_01").get("dyeId", ""))
	var fallback_next_dye := CraftCatalog.get_next_dye_id(fallback_before_dye)
	var lamp_placed: Dictionary = (game.commissions_state["comm_01_laogu"]["shed"]["placed"] as Dictionary)
	var lamp_record: Dictionary = (lamp_placed.get("warm_lamp_01", {}) as Dictionary)
	assert(not lamp_record.is_empty(), "shed lamp placed record exists for fallback recolor")
	lamp_record.erase("instanceId")
	lamp_placed["warm_lamp_01"] = lamp_record
	game.commissions_state["comm_01_laogu"]["shed"]["placed"] = lamp_placed
	var fallback_recolored: Dictionary = comm.recolor_shed_item("shed_warm_lamp_01")
	assert(fallback_next_dye != fallback_before_dye and not fallback_recolored.is_empty() and str(fallback_recolored.get("dyeId", "")) == fallback_next_dye, "old save lamp without instanceId recolors via slot fallback")
	assert(str(comm.placed_record_for_slot("warm_lamp_01").get("dyeId", "")) == fallback_next_dye, "fallback recolor updated lamp record dye")
	# Real input path: aim at the shed lamp node and press C (recolor key).
	var shed_lamp_node: Node3D = null
	for child_v: Variant in comm.shed_furniture_group.get_children():
		var child_node := child_v as Node3D
		if child_node != null and str(child_node.get_meta("instance_id", "")) == "shed_warm_lamp_01":
			shed_lamp_node = child_node
			break
	assert(shed_lamp_node != null, "shed lamp node exists for KEY_C routing")
	var keyc_before_dye := str(comm.placed_record_for_slot("warm_lamp_01").get("dyeId", ""))
	var keyc_next_dye := CraftCatalog.get_next_dye_id(keyc_before_dye)
	var shed_lamp_final_dye := keyc_next_dye
	var shed_lamp_pos: Vector3 = shed_lamp_node.global_position
	var lamp_center_y := 0.9
	if shed_lamp_node.has_meta("local_aabb"):
		var lamp_aabb_v: Variant = shed_lamp_node.get_meta("local_aabb")
		if lamp_aabb_v is AABB:
			var lamp_aabb: AABB = lamp_aabb_v
			lamp_center_y = clampf(lamp_aabb.get_center().y, 0.3, 1.4)
	var to_shed_centre := Vector3(6.0, 0.0, -47.0) - Vector3(shed_lamp_pos.x, 0.0, shed_lamp_pos.z)
	if to_shed_centre.length() < 0.3:
		to_shed_centre = Vector3(1.0, 0.0, 1.0)
	var lamp_xz := Vector3(shed_lamp_pos.x, 0.0, shed_lamp_pos.z)
	var lamp_feet_candidates: Array[Vector3] = [lamp_xz + to_shed_centre.normalized() * 1.6, lamp_xz + Vector3(1.6, 0.0, 0.0), lamp_xz + Vector3(0.0, 0.0, 1.6)]
	var aimed_lamp := false
	for feet_v: Vector3 in lamp_feet_candidates:
		_aim_shed_point(game, Vector3(shed_lamp_pos.x, shed_lamp_pos.y + lamp_center_y, shed_lamp_pos.z), feet_v)
		await physics_frame
		if game.placement.get_aimed_placed_item_id() == "shed_warm_lamp_01":
			aimed_lamp = true
			break
	assert(aimed_lamp, "aimed shed lamp node for KEY_C routing")
	game._sync_commission()
	_key(KEY_C)
	await process_frame
	assert(keyc_next_dye != keyc_before_dye and str(comm.placed_record_for_slot("warm_lamp_01").get("dyeId", "")) == keyc_next_dye, "KEY_C routing recolors shed lamp")
	_aim_shed_point(game, comm.SUPPLY_BOX, Vector3(5.3, 0, -45.6))
	game._sync_commission()
	var supply_hint_full := str(game._get_current_interact_target().get("hint", ""))
	assert(supply_hint_full.contains("家具已摆齐（3/3）"), "supply prompt keeps count when furniture complete")
	# Relocate chair_wood: autosaving mid-relocate preserves it on disk,
	# switching via catalog while active preserves shed bounds/spawn flags & restores it,
	# and cancelling restores it to shed without leaking to home.
	var removed_chair: Dictionary = comm.remove_shed_item("shed_chair_wood", false)
	assert(not removed_chair.is_empty() and not comm.is_item_placed("chair_wood"), "chair removed for relocate")
	game._start_shed_placement("chair_wood", removed_chair)
	game._persist_state()
	var mid_saved: Dictionary = store.load_state()
	assert((mid_saved.commissions["comm_01_laogu"]["shed"]["placed"] as Dictionary).has("chair_wood"), "mid-relocate persist keeps shed chair")
	game._start_shed_placement("warm_lamp_01")
	assert(not game.placement.spawn_on_confirm and not game.placement.allow_fallback and game.placement.position_validator.is_valid(), "switching active shed placement keeps flags/validator")
	assert(comm.is_item_placed("chair_wood"), "switching active shed placement restores previous relocating item")
	game.placement.cancel(true)
	assert(comm.is_item_placed("chair_wood") and game.placed_items.is_empty() and game.placement.placed_group.get_child_count() == 0, "cancelled placement leaves shed intact and home empty")
	# Partial-quirk delivery (ivory wall + cold_white lamp): succeeds with quirks_all_met = false and partial banter.
	game.commissions_state["comm_01_laogu"]["shed"]["lamp_tone"] = "cold_white"
	var q_partial: Dictionary = comm.evaluate_quirks()
	assert(not bool(q_partial.all_met) and "wall_warm_gray" in q_partial.missed and "no_cold_white" in q_partial.missed, "partial quirks detected")
	var partial_res: Dictionary = await comm.deliver_shed(game.inventory, game.night_flags, game.tool_tiers, game.active_buffs, game.journal_stats)
	assert(bool(partial_res.ok) and str(partial_res.radio_channel) == "laogu_done_partial", "partial delivery uses partial walkie-talkie")
	assert(not bool(game.commissions_state.results["comm_01_laogu"].quirks_all_met), "partial quirk persisted in results")
	assert(not comm.last_pair.is_empty() and FileAccess.file_exists(comm.last_pair + "_before.png") and FileAccess.file_exists(comm.last_pair + "_after.png"), "partial before/after saved")
	# Reset to undelivered full-quirk state (warm_gray + warm_yellow + no cold_white) and deliver via E key.
	game.commissions_state["active"] = "comm_01_laogu"
	game.commissions_state["completed"] = []
	game.commissions_state["results"] = {}
	game.commissions_state["comm_01_laogu"]["delivered"] = false
	var warm_colors: Array = []
	for i in range(comm.shed_paint.strips.size()):
		warm_colors.append("warm_gray")
	game.commissions_state["comm_01_laogu"]["shed"]["paint"] = warm_colors
	game.commissions_state["comm_01_laogu"]["shed"]["wall_color"] = "warm_gray"
	game.commissions_state["comm_01_laogu"]["shed"]["lamp_tone"] = "warm_yellow"
	game.tool_tiers.clear()
	game.active_buffs.clear()
	game.journal_stats["clues"] = []
	comm.bind(game.commissions_state)
	var oil_before := int(game.night_flags.get("lamp_oil", 0))
	var metal_before := int(game.inventory.get("scrap_metal", 0))
	var cloth_before := int(game.inventory.get("rough_fabric", 0))
	var q_full: Dictionary = comm.evaluate_quirks()
	assert(bool(q_full.all_met) and (q_full.met as Array).size() == 3, "all 3 quirks satisfied")
	_aim_shed_point(game, comm.shed_board, Vector3(6.2, 0, -47.2))
	game._sync_commission()
	_key(KEY_E)
	for i in range(6):
		await process_frame
	assert(comm.delivered() and not comm.active(), "full delivery succeeded via E")
	var delivered_lamp_dye := str(comm.placed_record_for_slot("warm_lamp_01").get("dyeId", ""))
	assert(comm.recolor_shed_item("shed_warm_lamp_01").is_empty(), "delivered shed lamp cannot recolor")
	assert(str(comm.placed_record_for_slot("warm_lamp_01").get("dyeId", "")) == delivered_lamp_dye and delivered_lamp_dye == shed_lamp_final_dye, "delivered shed lamp dye unchanged")
	assert(int(game.night_flags.get("lamp_oil", 0)) == oil_before + 2, "reward fuel granted")
	assert(int(game.inventory.get("scrap_metal", 0)) == metal_before + 3, "reward metal_parts granted")
	assert(int(game.inventory.get("rough_fabric", 0)) == cloth_before + 2, "reward cloth granted")
	assert(int(game.tool_tiers.get("mop", 0)) == 2 and int(game.tool_tiers.get("drill", 0)) == 2, "tool upgrades granted")
	assert(game.active_buffs.has("lakeside_porch_efficiency"), "region buff granted")
	assert((game.journal_stats.get("clues", []) as Array).has("clue_laogu_ledger"), "story clue granted")
	assert(bool(game.commissions_state.results["comm_01_laogu"].quirks_all_met), "full quirks recorded in results")
	assert(FileAccess.file_exists(comm.last_pair + "_before.png") and FileAccess.file_exists(comm.last_pair + "_after.png"), "full delivery before/after saved")
	assert(game.radio_channel_id == "laogu_done", "walkie-talkie plays laogu_done")
	# Walkie-talkie one-shot advances through move-in line and stops cleanly.
	game._update_radio_captions(7.0)
	assert(game.radio_channel_id == "laogu_done", "second walkie-talkie line plays")
	game._update_radio_captions(7.0)
	assert(game.radio_channel_id == "", "one-shot walkie-talkie stops cleanly")
	# Second E on shed_board does not double-grant rewards.
	_key(KEY_E)
	await process_frame
	assert(int(game.inventory.get("scrap_metal", 0)) == metal_before + 3, "no double reward on second E")
	# Save and reload into a fresh scene: delivered state, furniture, rewards, beacon all restored, home isolated.
	game._persist_state()
	game.queue_free()
	await process_frame
	var game2 := Game.new()
	game2._save_store = store
	root.add_child(game2)
	game2.hud.set_start_overlay_visible(false)
	game2.player.set_physics_process(false)
	game2.player.is_pointer_locked = true
	game2.player.camera.current = true
	await physics_frame
	var comm2 = game2.commission
	assert(comm2.delivered() and comm2.powered() and comm2.task_done("place_required"), "delivered & powered restored")
	# Retained extra survives reload too: 3 required slots + 1 extra = 4 nodes (was == 3 before the extra was kept).
	assert(comm2.shed_furniture_group.get_child_count() == 4, "3 shed furniture nodes plus retained extra rebuilt after load")
	var extra_reloaded: Dictionary = {}
	var comm2_placed: Dictionary = (game2.commissions_state["comm_01_laogu"]["shed"]["placed"] as Dictionary)
	for rec_v: Variant in comm2_placed.values():
		if rec_v is Dictionary and str((rec_v as Dictionary).get("instanceId", "")) == extra_inst_id:
			extra_reloaded = rec_v as Dictionary
			break
	assert(not extra_reloaded.is_empty() and str(extra_reloaded.get("dyeId", "")) == extra_next_dye, "retained extra rug survives save/reload by instance id with recolored dye")
	assert(str(comm2.placed_record_for_slot("warm_lamp_01").get("dyeId", "")) == shed_lamp_final_dye, "shed lamp dye persisted across save/reload")
	assert(int(game2.tool_tiers.get("mop", 0)) == 2 and int(game2.tool_tiers.get("drill", 0)) == 2, "tool upgrades persisted")
	assert(game2.active_buffs.has("lakeside_porch_efficiency"), "region buff persisted")
	assert((game2.journal_stats.get("clues", []) as Array).has("clue_laogu_ledger"), "story clue persisted")
	assert(game2.horizon_beacon.is_lit("lakeside_laogu_shed"), "horizon beacon still lit after delivery reload")
	assert(game2.placed_items.is_empty() and game2.placement.placed_group.get_child_count() == 0, "home furniture completely isolated after reload")
	# Tail cleanup: delivered sheds lock furniture against remove_shed_item, so roll back to the
	# undelivered state first (same reset pattern as the full-quirk retry above), then remove the
	# retained extra with emit_change=false and restore the plain 3-slot node count.
	game2.commissions_state["active"] = "comm_01_laogu"
	game2.commissions_state["completed"] = []
	game2.commissions_state["comm_01_laogu"]["delivered"] = false
	comm2.bind(game2.commissions_state)
	assert(not comm2.remove_shed_item(extra_inst_id, false).is_empty() and comm2.shed_furniture_group.get_child_count() == 3, "tail cleanup removes retained extra back to 3 slot nodes")
	# Delivery with no before image in memory or on disk still pays out but must not fabricate a pair.
	for _try in range(10):
		if comm2.shed_before != null:
			break
		await process_frame
	comm2.shed_before = null
	comm2.delete_persisted_before()
	comm2.last_pair = ""
	var missing_before_res: Dictionary = await comm2.deliver_shed(game2.inventory, game2.night_flags, game2.tool_tiers, game2.active_buffs, game2.journal_stats)
	assert(bool(missing_before_res.get("ok", false)) and missing_before_res.get("before_image") == null and str(missing_before_res.get("photo_pair", "")) == "" and comm2.last_pair == "", "delivery without a before image pays out without fabricating a photo pair")
	game2.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M3 shed checklist placement, inspection, partial/full quirk delivery, rewards, before/after photos, walkie-talkie and save/reload isolation")
	return true


func _test_m4_card1(store: RefCounted) -> bool:
	# M4 card 1: Laogu move-in visuals & reload, next-morning laogu_living radio
	# with anti-replay, lakeside_porch_efficiency night fuel reduction, and
	# tier-2 mop / drill efficiency without breaking undelivered old saves.
	# 1) LightNetwork unit comparison: porch_efficiency cuts porch & outdoor oil burn by 50%.
	var net := LightNetwork.new()
	root.add_child(net)
	var fake_cabin := Cabin.new()
	root.add_child(fake_cabin)
	fake_cabin.set_stage(2)
	var outdoor_oil := [
		{"instanceId": "yard_lantern", "blueprint": CraftCatalog.get_by_id("cat_brass_lantern"), "position": [0.0, Cabin.FLOOR_Y, 4.5]},
	]
	net.reset_state()
	net.update(10.0, outdoor_oil, null, fake_cabin, true, true, true, true, true, false)
	net.update(10.0, outdoor_oil, null, fake_cabin, true, true, true, true, true, false)
	var status_plain := net.get_status_text()
	assert(status_plain.contains("（门廊灯）") and not status_plain.contains("省油"), status_plain)
	var s_plain := net.settle_night(1)
	assert(int(s_plain.porchBurnSeconds) == 20 and int(s_plain.porchSavedSeconds) == 0, str(s_plain))
	assert(int(s_plain.electricSeconds) == 40 and int(s_plain.oilSeconds) == 20, str(s_plain))
	assert(not str(s_plain.text).contains("门廊省油减耗"), str(s_plain.text))
	net.reset_state()
	net.update(10.0, outdoor_oil, null, fake_cabin, true, true, true, true, true, true)
	net.update(10.0, outdoor_oil, null, fake_cabin, true, true, true, true, true, true)
	var status_buff := net.get_status_text()
	assert(status_buff.contains("（门廊灯省油）"), status_buff)
	var s_buff := net.settle_night(1)
	assert(bool(s_buff.porchEfficiency) and int(s_buff.porchBurnSeconds) == 10 and int(s_buff.porchSavedSeconds) == 20, str(s_buff))
	assert(int(s_buff.electricSeconds) == 30 and int(s_buff.oilSeconds) == 10, str(s_buff))
	assert(str(s_buff.text).contains("门廊省油减耗"), str(s_buff.text))
	net.queue_free()
	fake_cabin.queue_free()
	await process_frame

	# 2) Undelivered old save: not inhabited, tier-1 tools, no move-in radio on night end.
	assert(store.reset() == OK)
	assert(store.save({"version": 2, "gameMode": "story", "biomeId": "lakeside", "cabinStage": 2,
		"houseStyle": "classic_log", "tutorialDone": true, "timeOfDay": 0.5, "weather": "clear"}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame
	var comm = game.commission
	assert(not comm.inhabited() and not comm.shed_inhabited_group.visible, "undelivered shed is not inhabited")
	assert(game.cleaning_decal.tool_tier == 1 and game.repairs.tool_tier == 1, "old save starts at tier 1")
	game._on_night_ended(0)
	assert(game.radio_channel_id == "" and not bool(game.night_flags.get("laogu_living_played", false)), "undelivered save does not trigger laogu_living")

	# 3) Deliver comm_01_laogu on day 1: inhabited visuals appear, greeting works, tier-2 tools activate.
	var photo_dir := OS.get_cache_dir().path_join("lakeside-m4-card1-%d" % Time.get_ticks_msec())
	comm.folder = photo_dir
	game.time_weather.day_count = 1
	game.player.reset_pose(Vector3(6, 0, 0), 0, -0.35)
	game._sync_commission()
	_key(KEY_E)
	await process_frame
	await comm.capture_before()
	for i in range(comm.shed_props.items.size()):
		comm.shed_props._finish_binned(i)
	var all_grime: Array = []
	for i in range(comm.shed_cleaning.spots.size()):
		all_grime.append(i)
	comm.shed_cleaning.apply_saved_cleaned(all_grime)
	game.commissions_state["comm_01_laogu"]["shed"]["grime"] = all_grime
	for spot_v: Variant in comm.shed_repairs.spots:
		var sp: Dictionary = spot_v
		sp.step = sp.fixed.size()
		comm.record_repair(str(sp.id), int(sp.step))
	comm.shed_repairs.apply_saved_steps(comm.shed_repairs.get_steps())
	var warm_colors: Array = []
	for i in range(comm.shed_paint.strips.size()):
		warm_colors.append("warm_gray")
	game.commissions_state["comm_01_laogu"]["shed"]["paint"] = warm_colors
	game.commissions_state["comm_01_laogu"]["shed"]["wall_color"] = "warm_gray"
	game.commissions_state["comm_01_laogu"]["phase"] = "installed"
	game.commissions_state["comm_01_laogu"]["install_battery"] = true
	game.commissions_state["comm_01_laogu"]["shed"]["power_on"] = true
	game.commissions_state["comm_01_laogu"]["shed"]["placed"] = {
		"warm_lamp_01": {"instanceId": "shed_warm_lamp_01", "commissionItem": "warm_lamp_01", "catalogId": "cat_floor_lamp", "position": [4.5, 0.0, -48.2], "rotationY": 0.0, "dyeId": "", "lightTag": "warm_yellow"},
		"bed_simple": {"instanceId": "shed_bed_simple", "commissionItem": "bed_simple", "catalogId": "cat_pine_bed", "position": [7.2, 0.0, -47.2], "rotationY": 0.0, "dyeId": "", "lightTag": ""},
		"chair_wood": {"instanceId": "shed_chair_wood", "commissionItem": "chair_wood", "catalogId": "cat_rocking_chair", "position": [4.8, 0.0, -46.8], "rotationY": 0.0, "dyeId": "", "lightTag": ""},
	}
	comm.bind(game.commissions_state)
	game._on_shed_powered_on()
	_aim_shed_point(game, comm.shed_board, Vector3(6.2, 0, -47.2))
	game._sync_commission()
	_key(KEY_E)
	for i in range(6):
		await process_frame
	assert(comm.delivered() and comm.inhabited() and comm.shed_inhabited_group.visible, "Laogu moved in after delivery")
	assert(comm.delivered_day() == 1, "delivered_day recorded")
	assert(game.cleaning_decal.tool_tier == 2 and game.repairs.tool_tier == 2, "tier-2 tools active on home cabin")
	assert(comm.shed_cleaning.tool_tier == 2 and comm.shed_repairs.tool_tier == 2, "tier-2 tools active on shed")
	# Greet Laogu directly via E.
	_aim_shed_point(game, comm.LAOGU_POS + Vector3.UP * 1.35, Vector3(5.95, 0, -45.6))
	game._sync_commission()
	assert(comm.prompt() == "和老顾打声招呼", "Laogu greeting prompt: " + comm.prompt())
	var metal_snap := int(game.inventory.get("scrap_metal", 0))
	_key(KEY_E)
	await process_frame
	assert(int(game.inventory.get("scrap_metal", 0)) == metal_snap, "greeting Laogu does not double-grant rewards")

	# 4) Tier-2 mop speed/reach & tier-2 drill repair efficiency verification.
	game.cleaning_decal.debug_leave_only([0])
	var spot0: Dictionary = game.cleaning_decal.spots[0]
	var c0: Vector3 = game.cleaning_decal.to_global(spot0["local_pos"])
	var far_origin := c0 + Vector3(0.0, 0.3, 3.55)
	var far_dir := (c0 - far_origin).normalized()
	game.cleaning_decal.set_tool_tier(1)
	assert(game.cleaning_decal.find_aimed_spot(far_origin, far_dir) == -1, "tier-1 mop cannot reach 3.56m")
	game.cleaning_decal.set_tool_tier(2)
	assert(game.cleaning_decal.find_aimed_spot(far_origin, far_dir) == 0, "tier-2 mop reaches 3.56m")
	var close_origin := c0 + Vector3(0.0, 0.4, 1.2)
	var close_dir := (c0 - close_origin).normalized()
	spot0["scrub"] = 0.0
	spot0["state"] = "dirty"
	var scrub_t2 := game.cleaning_decal.scrub_ray(close_origin, close_dir, 0.22, true)
	assert(bool(scrub_t2["hit"]) and bool(scrub_t2["cleaned_now"]), "tier-2 mop cleans spot in 0.22s")
	# Tier-2 repair hammer completes 2 steps in 1 strike with shorter cooldown.
	var rspot: Dictionary = game.repairs.spots[0]
	assert(rspot.fixed.size() == 3 and int(rspot.step) == 0)
	game.repairs.cooldown = 0.0
	assert(game.repairs.strike(rspot), "tier-2 repair strike succeeds")
	assert(int(rspot.step) == 2 and rspot.fixed[0].visible and rspot.fixed[1].visible and not rspot.loose[0].visible and not rspot.loose[1].visible, "tier-2 advances 2 steps in 1 hit")
	assert(game.repairs.cooldown < 0.25, "tier-2 cooldown shorter than tier-1")
	game.repairs.cooldown = 0.0
	assert(game.repairs.strike(rspot) and int(rspot.step) == 3, "second strike finishes 3-step spot")

	# Viewing the lake from home must finish the return objective exactly once.
	game.m5_slice = true
	game.active_wish = {}  # The legacy fixture above starts with a furniture wish.
	game._slice_dawn = true
	game.time_weather.time_of_day = 0.48
	game.day_cycle.sync_state(0.48, 1)
	var window := game.cabin.to_global(Vector3(0, Cabin.FLOOR_Y, -1.6))
	game.player.reset_pose(window, PI, 0.0)
	game._process(0.0)
	assert(not game._slice_seen_light and game.time_weather.time_of_day == 0.48)
	game.player.reset_pose(window, 0.0, 0.0)
	game._process(0.0)
	assert(game._slice_seen_light and game.radio_channel_id == "laogu_window")
	assert(game.hud._quest_title.text == "第一单已交付")
	assert(game.time_weather.time_of_day > 0.86)
	# 5) Next morning after delivery: laogu_living plays once, porch buff reduces night burn, anti-replay holds across reload.
	game._stop_radio()
	game.condition.breaker_on = true
	game.time_weather.time_of_day = 0.92
	game.time_weather.day_count = 1
	game.day_cycle.sync_state(0.92, 1)
	game._update_light_network(20.0, true)
	assert(game.light_network.porch_efficiency_active and game.light_network.porch_lamp_lit, "porch buff active at lakeside night")
	assert(game.light_network.get_status_text().contains("（门廊灯省油）"), game.light_network.get_status_text())
	assert(game.day_cycle.sleep_until_morning(game.time_weather), "sleep to next morning")
	assert(game.hud._quest_title.text == "湖畔试玩结束")
	game.m5_slice = false
	assert(game.radio_channel_id == "laogu_living", "next morning auto-plays laogu_living: " + game.radio_channel_id)
	assert(bool(game.night_flags.get("laogu_living_played", false)) and int(game.night_flags.get("laogu_living_night", -1)) == 1, "move-in radio flag persisted")
	var last_settle: Dictionary = game.light_network.get_last_settlement()
	assert(bool(last_settle.get("porchEfficiency", false)) and int(last_settle.get("porchSavedSeconds", 0)) == 10, str(last_settle))
	assert(str(last_settle.get("text", "")).contains("门廊省油减耗"), str(last_settle.get("text", "")))
	game._update_radio_captions(7.0)
	assert(game.radio_channel_id == "", "laogu_living one-shot stops cleanly")
	# Same night & next night must not replay.
	game._on_night_ended(1)
	assert(game.radio_channel_id == "", "same night does not replay laogu_living")
	game._on_night_ended(2)
	assert(game.radio_channel_id == "", "subsequent night does not replay laogu_living")
	game._persist_state()
	game.queue_free()
	await process_frame

	# 6) Reload into fresh scene (also verify horizon_lights self-heal when delivered).
	var raw_saved: Dictionary = store.load_state()
	raw_saved["horizon_lights"] = []
	assert(store.save(raw_saved) == OK)
	var game2 := Game.new()
	game2._save_store = store
	root.add_child(game2)
	game2.hud.set_start_overlay_visible(false)
	game2.player.set_physics_process(false)
	game2.player.is_pointer_locked = true
	game2.player.camera.current = true
	await physics_frame
	assert(game2.commission.inhabited() and game2.commission.shed_inhabited_group.visible, "Laogu inhabited restored on reload")
	assert(game2.horizon_lights.has("lakeside_laogu_shed") and game2.horizon_beacon.is_lit("lakeside_laogu_shed"), "horizon beacon self-healed and lit on reload")
	assert(game2.cleaning_decal.tool_tier == 2 and game2.repairs.tool_tier == 2, "tier-2 tools restored on reload")
	game2._on_night_ended(3)
	assert(game2.radio_channel_id == "", "laogu_living does not replay after reload")

	# Delivery after midnight belongs to the previous evening's settlement.
	game2.m5_slice = true
	game2._slice_dawn = true
	game2.active_wish = {}
	game2.night_flags.erase("laogu_living_played")
	game2.night_flags.erase("laogu_living_night")
	game2.time_weather.day_count = game2.commission.delivered_day()
	game2.time_weather.time_of_day = 0.06
	game2.day_cycle.sync_state(0.06, game2.time_weather.day_count)
	assert(game2.day_cycle.get_night_day() == game2.commission.delivered_day() - 1)
	game2.player.reset_pose(game2.cabin.to_global(Vector3(0, Cabin.FLOOR_Y, -1.6)), 0.0, 0.0)
	game2._process(0.0)
	assert(game2._slice_seen_light and game2.time_weather.time_of_day == 0.06)
	assert(game2.day_cycle.sleep_until_morning(game2.time_weather))
	assert(game2.radio_channel_id == "laogu_living" and game2.hud._quest_title.text == "湖畔试玩结束")
	game2.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M4 card1 Laogu move-in, morning laogu_living radio anti-replay, porch efficiency buff, tier-2 tools and reload compatibility")
	return true


func _test_m4_card2(store: RefCounted) -> bool:
	# M4 card 2: Juzi daytime hidden-curio sniffing (shed note + lakeside tin,
	# persisted anti-repeat, zero stat bonus, preserves adoption & petting) and
	# ~10s night behavioral warning (door & window directions, calm after resolve,
	# unadopted / free-build / old-save compatibility).
	assert(store.reset() == OK)
	assert(store.save({
		"version": 2,
		"gameMode": "story",
		"biomeId": "lakeside",
		"cabinStage": 2,
		"houseStyle": "classic_log",
		"tutorialDone": true,
		"timeOfDay": 0.48,
		"weather": "clear",
	}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame

	# 1) Old save without catFinds & unadopted cat: no sniffing, no 10s warning lead-in.
	assert(not game.visitor_system.is_cat_adopted(), "fresh old save starts unadopted")
	assert(game._get_cat_finds_list().is_empty(), "old save defaults to empty catFinds")
	game.player.reset_pose(Vector3(6.2, 0.0, -47.2), -2.35, -0.3)
	for _i in 15:
		game.visitor_system.update_system(0.1, _i * 0.1, 0, 0.0, game.player.global_position, false, false, false)
	assert(not game.visitor_system.is_cat_sniffing(), "unadopted cat does not sniff hidden finds")
	# Unadopted cat at night: knock_01 starts immediately after 8.5s grace (no warning delay).
	game.time_weather.time_of_day = 0.92
	game.day_cycle.sync_state(0.92, 0)
	game.player.reset_pose(Vector3(0.0, Cabin.FLOOR_Y, 0.0), 0.0, 0.0)
	game.night_director.update_tick(8.5, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id() == "knock_01" and game.night_director.get_pending_event_id().is_empty(), "unadopted cat keeps immediate night draw")
	assert(not game.visitor_system.is_night_warning_active(), "unadopted cat never enters night warning")
	game.night_flags.clear()
	game.night_director.sync_flags(game.night_flags)

	# 2) Adopt cat via normal interaction path (existing adoption preserved).
	game.time_weather.time_of_day = 0.48
	game.day_cycle.sync_state(0.48, 0)
	var cat_spawn_pos: Vector3 = game.visitor_system.get_cat_world_pos()
	game.player.reset_pose(cat_spawn_pos + Vector3(0.0, 0.0, 1.2), 0.0, -0.2)
	assert(game._get_current_interact_target().get("kind") == "stray_cat", "unadopted cat prompt works")
	_key(KEY_E)
	await process_frame
	assert(game.visitor_system.is_cat_adopted() and bool(game.journal_stats.get("catAdopted", false)), "cat adopted via E")

	# 3) Daytime sniff at Laogu shed corner + interact discovery + radio easter egg + zero stat bonus.
	var inv_before: Dictionary = game.inventory.duplicate(true)
	var cozy_before: int = game._current_cozy_score()
	game.player.reset_pose(Vector3(6.15, 0.0, -47.25), -2.35, -0.34)
	for _i in 35:
		game.visitor_system.update_system(0.1, 2.0 + _i * 0.1, 0, 0.0, game.player.global_position, false, false, false)
	assert(game.visitor_system.is_cat_sniffing(), "adopted cat sniffs Laogu hidden note")
	assert(absf(game.visitor_system.get_cat_world_pos().y) < 0.08, "cat stays on pier deck height y=0")
	var sniff_target: Dictionary = game._get_current_interact_target()
	assert(sniff_target.get("kind") == "cat_hidden_find" and str(sniff_target.get("find", {}).get("id", "")) == "cat_find_laogu_note", str(sniff_target))
	_key(KEY_E)
	await process_frame
	assert(game._get_cat_finds_list().has("cat_find_laogu_note"), "laogu hidden note persisted")
	assert(game.radio_channel_id == "laogu_secret_note", "walkie-talkie secret note played: " + game.radio_channel_id)
	assert(not game.visitor_system.is_cat_sniffing(), "sniff cleared after discovery")
	assert(game.inventory == inv_before and game._current_cozy_score() == cozy_before, "no material or cozy bonus from hidden find")
	# Petting cat immediately after discovery still works cleanly.
	var pets_before: int = int(game.journal_stats.get("catPets", 0))
	game.player.reset_pose(game.visitor_system.get_cat_world_pos() + Vector3(0.0, 0.0, 1.0), 0.0, -0.2)
	assert(game._get_current_interact_target().get("kind") == "stray_cat", "normal petting restored after find")
	_key(KEY_E)
	await process_frame
	assert(int(game.journal_stats.get("catPets", 0)) == pets_before + 1 and game.visitor_system.is_cat_petting(), "petting preserved")

	# 4) Lakeside tin find near cabin east corner.
	game._stop_radio()
	game.visitor_system._cat_pet_timer = 0.0
	var tin_near := game.cabin.global_position + Vector3(5.4, 0.0, 3.7)
	tin_near.y = game.terrain.get_height_at(tin_near.x, tin_near.z)
	game.player.reset_pose(tin_near, 0.0, -0.25)
	for _i in 35:
		game.visitor_system.update_system(0.1, 6.0 + _i * 0.1, 0, 0.0, game.player.global_position, false, false, false)
	assert(game.visitor_system.is_cat_sniffing() and str(game.visitor_system.get_active_sniff_find().get("id", "")) == "cat_find_lakeside_tin", "cat sniffs lakeside tin")
	_key(KEY_E)
	await process_frame
	assert(game._get_cat_finds_list().has("cat_find_lakeside_tin"), "lakeside tin discovered")

	# 5) Night 10s behavioral warning: door (knock_01) then window (window_stare), calm after resolve.
	game.time_weather.time_of_day = 0.92
	game.day_cycle.sync_state(0.92, 0)
	game.cabin.door_open = false
	game.cabin.door_bolted = false
	game.night_flags.clear()
	game.night_director.sync_flags(game.night_flags)
	game.player.reset_pose(Vector3(0.0, Cabin.FLOOR_Y, 0.0), 0.0, 0.0)
	# Grace 8.5s draws knock_01 into 10s warning lead-in (active stays empty).
	game.night_director.update_tick(8.5, game._build_night_director_ctx())
	assert(game.night_director.get_pending_event_id() == "knock_01" and game.night_director.get_active_event_id().is_empty(), "adopted cat triggers 10s pending warning before knock_01")
	assert(game.visitor_system.is_night_warning_active() and game.visitor_system.get_night_warning_direction() == "door", "cat bristles toward door")
	var door_pos := game.cabin.to_global(VisitorSystem.CAT_DOOR_TARGET_LOCAL)
	var cat_pos := game.visitor_system.get_cat_world_pos()
	var door_yaw := atan2(door_pos.x - cat_pos.x, door_pos.z - cat_pos.z)
	assert(absf(angle_difference(game.visitor_system.get_cat_yaw(), door_yaw)) < 0.15, "cat faces door during knock warning")
	# Mid-warning (5s elapsed): still pending, not active yet.
	game.night_director.update_tick(5.0, game._build_night_director_ctx())
	game.visitor_system.update_system(5.0, 12.0, 0, 0.95, game.player.global_position, true, false, true)
	assert(game.night_director.get_pending_event_id() == "knock_01" and game.night_director.get_active_event_id().is_empty(), "still in 10s warning at 5s")
	# Remaining 5.2s elapses: knock_01 starts, cat stays alert until door bolt resolves it.
	game.night_director.update_tick(5.2, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id() == "knock_01" and game.night_director.get_pending_event_id().is_empty(), "knock_01 starts after ~10s warning")
	assert(game.visitor_system.is_night_warning_active(), "cat stays alert while knock_01 is active")
	game.cabin.set_door_bolted(true)
	game.night_physical_action.emit("door_bolt")
	assert(game.night_director.get_active_event_id().is_empty(), "knock_01 resolved by door_bolt")
	assert(not game.visitor_system.is_night_warning_active(), "cat calms down after knock_01 resolves")

	# Window warning direction & calm after resolution.
	game.time_weather.day_count = 1
	game.day_cycle.sync_state(0.92, 1)
	assert(game.night_director.debug_start_warning("window_stare", 1), "window warning started")
	assert(game.visitor_system.is_night_warning_active() and game.visitor_system.get_night_warning_direction() == "window", "cat bristles toward window")
	var win_pos := game.cabin.to_global(VisitorSystem.CAT_WINDOW_TARGET_LOCAL)
	var cat_win_pos := game.visitor_system.get_cat_world_pos()
	var win_yaw := atan2(win_pos.x - cat_win_pos.x, win_pos.z - cat_win_pos.z)
	assert(absf(angle_difference(game.visitor_system.get_cat_yaw(), win_yaw)) < 0.15, "cat faces window during window warning")
	game.night_director.update_tick(10.2, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id() == "window_stare", "window_stare starts after 10s warning")
	game.night_director.finalize_at_settlement(1)
	assert(not game.visitor_system.is_night_warning_active(), "cat calms down after settlement")
	# Indoor calm after warning must keep cat on cabin floor (no sinking/wall clipping).
	game.visitor_system.update_system(0.5, 25.0, 1, 0.95, game.player.global_position, true, false, true)
	assert(absf(game.visitor_system.get_cat_world_pos().y - (game.cabin.global_position.y + Cabin.FLOOR_Y)) < 0.06, "indoor calm cat stays on cabin floor")

	# Preemptive physical actions during 10s warning: bolt before knock & curtains before window, plus non-lakeside biome retention.
	game.time_weather.day_count = 2
	game.day_cycle.sync_state(0.92, 2)
	game.night_flags.clear()
	game.night_director.sync_flags(game.night_flags)
	game.cabin.set_door_bolted(false)
	assert(game.night_director.debug_start_warning("knock_01", 2), "preemptive knock warning")
	game.visitor_system.set_context("snowy_mountain", true)
	assert(game.visitor_system.is_night_warning_active(), "non-lakeside story biome preserves night warning")
	game.visitor_system.set_context("lakeside", true)
	game.cabin.set_door_bolted(true)
	game.night_director.update_tick(10.2, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id().is_empty() and bool(game.night_flags.get("note_under_door", false)), "preemptive door_bolt resolves knock_01 immediately")
	assert(not game.visitor_system.is_night_warning_active(), "cat calms after preemptive bolt resolve")

	game.night_flags["knock_01_done"] = true
	game.night_director.sync_flags(game.night_flags)
	assert(game.night_director.debug_start_warning("window_stare", 2), "preemptive window warning")
	var pre_win_ctx: Dictionary = game._build_night_director_ctx()
	pre_win_ctx["curtains_shielded"] = true
	game.night_director.update_tick(10.2, pre_win_ctx)
	assert(game.night_director.get_active_event_id().is_empty() and not game.visitor_system.is_night_warning_active(), "preemptive curtain_draw resolves window_stare cleanly without spawning figure")
	assert(game.night_director._figure_root == null or not game.night_director._figure_root.visible, "window figure stays hidden when curtains closed during warning")

	# 6) Save & reload: discovered finds do not re-sniff; free_build disables sniffing & warning.
	game._persist_state()
	game.queue_free()
	await process_frame
	var game2 := Game.new()
	game2._save_store = store
	root.add_child(game2)
	game2.hud.set_start_overlay_visible(false)
	game2.player.set_physics_process(false)
	game2.player.is_pointer_locked = true
	game2.player.camera.current = true
	await physics_frame
	assert(game2.visitor_system.is_cat_adopted() and game2._get_cat_finds_list().has("cat_find_laogu_note"), "cat adoption & finds restored on reload")
	game2.time_weather.time_of_day = 0.48
	game2.day_cycle.sync_state(0.48, 0)
	game2.player.reset_pose(Vector3(6.15, 0.0, -47.25), -2.35, -0.34)
	for _i in 20:
		game2.visitor_system.update_system(0.1, _i * 0.1, 0, 0.0, game2.player.global_position, false, false, false)
	assert(not game2.visitor_system.is_cat_sniffing(), "already discovered find is not re-sniffed after reload")
	# Free-build mode disables both daytime sniff and night warning.
	game2.game_mode = "free_build"
	game2.visitor_system.set_context("lakeside", false)
	game2.visitor_system.sync_discovered_finds([])
	for _i in 15:
		game2.visitor_system.update_system(0.1, 3.0 + _i * 0.1, 0, 0.0, game2.player.global_position, false, false, false)
	assert(not game2.visitor_system.is_cat_sniffing(), "free_build disables daytime sniff")
	assert(not game2.visitor_system.trigger_night_warning("knock_01", "door"), "free_build blocks night warning")
	game2.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M4 card2 Juzi daytime sniff, persisted finds, 10s night door/window warning, calm recovery and mode/old-save compatibility")
	return true


func _test_m4_card3(store: RefCounted) -> bool:
	# M4 card 3: scratch_roof & radio_static physical night events — JSON validation,
	# natural/debug draw, physical outcomes & timeouts, real E input on tabletop/placed
	# radio (zero popup), Juzi 10s roof/radio warnings, max 2 events/night cap,
	# morning settlement, save reload & free_build isolation.
	var night_raw: Dictionary = RebootData._read_json(RebootData.NIGHT_EVENTS_PATH)
	assert(not night_raw.is_empty() and RebootData.validate_night_events(night_raw).is_empty(), "night_events.json validates cleanly")
	assert(int(RebootData.get_night_event("scratch_roof").presentation.duration_sec) == 35)
	assert(int(RebootData.get_night_event("radio_static").presentation.duration_sec) == 35)

	assert(store.reset() == OK)
	assert(store.save({
		"version": 2,
		"gameMode": "story",
		"biomeId": "lakeside",
		"cabinStage": 2,
		"houseStyle": "classic_log",
		"tutorialDone": true,
		"timeOfDay": 0.92,
		"weather": "rain",
		"dayCount": 0,
	}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	await physics_frame
	await physics_frame

	var room := game.cabin.global_position
	game.player.reset_pose(room + Vector3(0.0, Cabin.FLOOR_Y, 0.2), 0.0, 0.0)
	await physics_frame

	# 1) scratch_roof: keep_warm_light via lights_on, lights_off_stand_still, and timeout (roof_leak + dust pile).
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.92, 1)
	assert(game.night_director.debug_start_event("scratch_roof", 1))
	game.night_director.update_tick(1.0, game._build_night_director_ctx())
	var dust_root: Node3D = game.cabin.get_node_or_null("NightRoofDust")
	var dust_pile: Node3D = game.cabin.get_node_or_null("NightRoofDustPile")
	assert(dust_root != null and dust_root.visible, "falling ceiling dust visible during scratch_roof")
	game.night_physical_action.emit("lights_on")
	assert(game.night_director.get_active_event_id().is_empty(), "lights_on resolves scratch_roof")
	assert(bool(game.night_flags.get("roof_scratch_calmed", false)) and not dust_root.visible)

	# scratch_roof lights_off_stand_still branch.
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.92, 2)
	assert(game.night_director.debug_start_event("scratch_roof", 2))
	game.night_director.update_tick(0.1, game._build_night_director_ctx())
	game.night_physical_action.emit("lights_off")
	var dark_ctx: Dictionary = game._build_night_director_ctx()
	dark_ctx["interior_lights_off"] = true
	dark_ctx["player_velocity"] = Vector3.ZERO
	game.night_director.update_tick(4.2, dark_ctx)
	assert(game.night_director.get_active_event_id().is_empty() and bool(game.night_flags.get("roof_scratch_quieted", false)), "dark still resolves scratch_roof")

	# scratch_roof timeout branch: roof_leak cost + floor dust pile persists until morning settlement.
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.92, 3)
	assert(game.night_director.debug_start_event("scratch_roof", 3))
	game.night_director.update_tick(36.0, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id().is_empty() and bool(game.night_flags.get("roof_scratch_leak", false)))
	assert(int(game.night_flags.get("roof_leak", 0)) == 1, "scratch_roof timeout records roof_leak cost")
	assert(dust_pile != null and dust_pile.visible, "dust pile remains on floor after timeout until morning")
	game.night_director.finalize_at_settlement(3)
	assert(not dust_pile.visible, "dust pile clears at morning settlement")

	# 2) radio_static: real E on tabletop NightCabinRadio (zero popup), placed radio E (zero popup),
	# 5s close listen -> callsign clue, and far timeout -> noise_pollution.
	game.condition.breaker_on = true
	game.cabin.breaker_on = true
	game._update_light_network(0.0, false)
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.92, 4)
	assert(game.night_director.debug_start_event("radio_static", 4))
	game.night_director.update_tick(0.2, game._build_night_director_ctx())
	var cabin_radio: Node3D = game.cabin.get_node_or_null("NightCabinRadio")
	assert(cabin_radio != null and cabin_radio.visible, "tabletop cabin radio visible during radio_static")
	_aim_from_floor(game, cabin_radio.global_position + Vector3(0.0, 0.1, 0.0))
	await physics_frame
	assert(game._get_current_interact_target().get("kind") == "night_radio_static", "aiming tabletop radio targets night_radio_static")
	_key(KEY_E)
	await process_frame
	assert(game.night_director.get_active_event_id().is_empty() and bool(game.night_flags.get("radio_static_muted", false)), "E silences tabletop radio_static")
	assert(not game.hud.is_radio_open and not cabin_radio.visible, "no popup opened and radio hides after silencing")

	# radio_static listen 5s near radio -> truncated callsign clue.
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.92, 5)
	assert(game.night_director.debug_start_event("radio_static", 5))
	game.night_director.update_tick(5.2, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id().is_empty() and bool(game.night_flags.get("radio_static_clue", false)), "listening 5s resolves radio_listen")
	assert(bool(game.night_flags.get("clue_night_callsign", false)) and (game.journal_stats.get("clues", []) as Array).has("clue_night_callsign"), "callsign clue recorded")

	# radio_static timeout from far side of cabin -> noise_pollution.
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.92, 6)
	game.player.reset_pose(room + Vector3(-2.2, Cabin.FLOOR_Y, -1.6), 0.0, 0.0)
	await physics_frame
	assert(game.night_director.debug_start_event("radio_static", 6))
	game.night_director.update_tick(36.0, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id().is_empty() and bool(game.night_flags.get("radio_static_attracted", false)))
	assert(int(game.night_flags.get("noise_pollution", 0)) == 1, "radio_static timeout adds noise_pollution")

	# radio_static with placed cat_arcade_radio furniture: E silences without opening radio UI.
	var placed_radio := {"instanceId": "m4_placed_radio", "blueprint": CraftCatalog.get_by_id("cat_arcade_radio"),
		"position": [room.x + 1.4, room.y + Cabin.FLOOR_Y, room.z + 0.6], "rotationY": 0.0}
	game.placed_items.append(placed_radio)
	game.placement.spawn_placed_item(placed_radio)
	await physics_frame
	await physics_frame
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.92, 7)
	assert(game.night_director.debug_start_event("radio_static", 7))
	game.night_director.update_tick(0.2, game._build_night_director_ctx())
	assert(not cabin_radio.visible, "tabletop fallback radio hides when placed radio exists")
	var placed_radio_node: Node3D = game.placement.get_placed_node("m4_placed_radio")
	_aim_from_floor(game, placed_radio_node.global_position + Vector3(0.0, 0.35, 0.0))
	await physics_frame
	_key(KEY_E)
	await process_frame
	assert(game.night_director.get_active_event_id().is_empty() and bool(game.night_flags.get("radio_static_muted", false)), "placed radio E silences radio_static")
	assert(not game.hud.is_radio_open, "placed radio E during static never opens radio modal")

	# 3) Natural draw for both scratch_roof & radio_static + max 2 events/night cap.
	var curtain_item := {"instanceId": "m4_curtains_c3", "blueprint": CraftCatalog.get_by_id("cat_linen_curtains"),
		"position": [room.x, room.y + Cabin.FLOOR_Y, room.z - 2.42], "rotationY": 0.0, "shieldClosed": true}
	game.placed_items.append(curtain_item)
	game.placement.spawn_placed_item(curtain_item)
	game.placement.set_placed_shield("m4_curtains_c3", true)
	await physics_frame
	game.player.reset_pose(room + Vector3(-1.8, Cabin.FLOOR_Y, -1.2), 0.0, 0.0)
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	var saw_roof := false
	var saw_radio := false
	for n in range(10, 30):
		game.day_cycle.sync_state(0.92, n)
		game.night_director.update_tick(9.0, game._build_night_director_ctx())
		var ev: String = game.night_director.get_active_event_id()
		if ev == "scratch_roof":
			saw_roof = true
			game.night_physical_action.emit("lights_on")
		elif ev == "radio_static":
			saw_radio = true
			game.night_physical_action.emit("radio_off")
		if saw_roof and saw_radio:
			break
	assert(saw_roof and saw_radio, "both scratch_roof and radio_static draw naturally when eligible")

	# Verify <= 2 events per night cap even when all 4 events are eligible.
	game.night_flags = {}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.92, 50)
	var drawn_night_50: Array[String] = []
	for _step in 6:
		game.night_director.update_tick(9.0, game._build_night_director_ctx())
		var active_ev: String = game.night_director.get_active_event_id()
		if not active_ev.is_empty():
			drawn_night_50.append(active_ev)
			game.night_director.update_tick(45.0, game._build_night_director_ctx())
			game.night_director.update_tick(2.0, game._build_night_director_ctx())
	assert(drawn_night_50.size() <= 2 and drawn_night_50.size() >= 1, "max 2 events per night enforced: %s" % str(drawn_night_50))

	# 4) Juzi 10s behavioral warning compatibility for roof & radio + preemptive lights_on.
	game.visitor_system.set_cat_adopted(true)
	game.journal_stats["catAdopted"] = true
	game.night_flags = {"knock_01_done": true}
	game.night_director.sync_flags(game.night_flags)
	game.day_cycle.sync_state(0.92, 60)
	assert(game.night_director.debug_start_warning("scratch_roof", 60))
	assert(game.visitor_system.is_night_warning_active() and game.visitor_system.get_night_warning_direction() == "roof", "Juzi warns upward for scratch_roof")
	game.night_physical_action.emit("lights_on")
	game.night_director.update_tick(10.2, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id().is_empty() and bool(game.night_flags.get("roof_scratch_calmed", false)), "preemptive lights_on resolves scratch_roof")
	assert(not game.visitor_system.is_night_warning_active(), "Juzi calms after roof resolve")

	assert(game.night_director.debug_start_warning("radio_static", 60))
	assert(game.visitor_system.is_night_warning_active() and game.visitor_system.get_night_warning_direction() == "radio", "Juzi warns toward radio for radio_static")
	game.night_director.update_tick(10.2, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id() == "radio_static", "radio_static activates after 10s Juzi warning")
	game.night_physical_action.emit("radio_off")
	assert(not game.visitor_system.is_night_warning_active(), "Juzi calms after radio_static silenced")

	# 5) Morning settlement & save reload restore of both settlement lines + free_build isolation.
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	game.queue_free()
	await process_frame
	var reloaded := Game.new()
	reloaded._save_store = store
	root.add_child(reloaded)
	reloaded.hud.set_start_overlay_visible(false)
	await physics_frame
	await process_frame
	var lines60: Array[String] = reloaded.night_director.get_settlement_lines(60)
	var has_roof_line := false
	var has_radio_line := false
	for l: String in lines60:
		has_roof_line = has_roof_line or l.contains("屋顶")
		has_radio_line = has_radio_line or l.contains("收音机")
	assert(has_roof_line and has_radio_line, "both scratch_roof and radio_static settlement lines survive reload: %s" % str(lines60))
	reloaded._on_night_ended(60)
	assert(reloaded.hud._night_note.text.contains("屋顶") and reloaded.hud._night_note.text.contains("收音机"), reloaded.hud._night_note.text)
	# free_build must never draw new events.
	reloaded.game_mode = "free_build"
	reloaded.night_flags = {"knock_01_done": true}
	reloaded.night_director.sync_flags(reloaded.night_flags)
	reloaded.day_cycle.sync_state(0.92, 61)
	reloaded.night_director.update_tick(12.0, reloaded._build_night_director_ctx())
	assert(reloaded.night_director.get_active_event_id().is_empty(), "free_build isolates scratch_roof & radio_static")
	reloaded.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS M4 card3 scratch_roof and radio_static physical events, real input, Juzi warning, cap, settlement and save restore")
	return true


func _test_m5_card1(store: RefCounted) -> bool:
	# M5 card 1: vertical-slice audio (ASMR variants, walkie vs broadcast
	# layering, night hush ducking) and the Play-M5 human launcher
	# (isolated fresh save, milestone/warning/morning recording, story
	# lock). Full M1-M4 gameplay chains stay covered by tests 8-19.
	var folder := OS.get_temp_dir().path_join("cottage-m5trial-%s" % ResourceUID.create_id())
	assert(DirAccess.make_dir_absolute(folder) == OK)
	var launcher: Script = load(get_script().resource_path.get_base_dir().path_join("trial_m5.gd"))
	var game: Game = launcher.start_trial(root, folder)
	assert(game != null and game._save_store.path == folder.path_join("trial.json"))
	await physics_frame
	await physics_frame
	game.player.set_physics_process(false)
	assert(game._guiding_renovation(), "slice starts as a fresh lakeside renovation")
	assert(game.condition.folder == folder.path_join("photos"))
	assert(game.radio_channel_id == "laogu_return")
	assert(game.hud._quest_footer.text.contains("长雾"))
	var timing_path := folder.path_join("timing.json")
	assert(FileAccess.file_exists(timing_path))
	var timing: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(timing_path))
	for key: String in ["first_light_ms", "powered_ms", "commission_accepted_ms", "battery_carried_ms",
			"battery_installed_ms", "shed_powered_ms", "delivered_ms", "beacon_lit_ms", "window_ms",
			"laogu_living_ms", "morning_ms", "first_sandbox_request_ms"]:
		assert(timing.has(key) and timing[key] == null, key)
	assert(timing.events_started.is_empty() and timing.mornings.is_empty())

	# --- Night hush ducking: day bed full, night bed collapsed. ---
	var audio: AmbientAudio = game.audio
	audio.set_night_mode(false)
	for _i in range(4):
		audio.update_acoustics(0.5, false, false, "clear", true)
	var day_duck := audio.get_night_duck()
	var day_wind := audio._target_wind
	var day_stream := audio._target_stream
	assert(day_duck > 0.9 and day_wind > 0.1 and day_stream > 0.1, "day bed: duck=%f wind=%f stream=%f" % [day_duck, day_wind, day_stream])
	audio.set_night_mode(true)
	for _i in range(8):
		audio.update_acoustics(0.5, false, false, "clear", true)
	assert(audio.is_night_mode() and audio.get_night_duck() < 0.35, "night duck=%f" % audio.get_night_duck())
	assert(audio._target_wind < day_wind * 0.35 and audio._target_stream < day_stream * 0.35, "night targets collapse: wind=%f stream=%f" % [audio._target_wind, audio._target_stream])
	audio.set_night_mode(false)
	for _i in range(4):
		audio.update_acoustics(0.5, false, false, "clear", true)
	assert(audio.get_night_duck() > 0.85, "dawn restores the bed: duck=%f" % audio.get_night_duck())

	# Rain layers duck to a higher floor than wind/stream (never fully
	# silenced): day drizzle gain vs night drizzle gain after settling.
	for _i in range(5):
		audio.update_acoustics(0.5, false, false, "rain", false)
	var day_drizzle := audio._cur_drizzle_gain
	assert(day_drizzle > 0.3, "day rain layer audible: gain=%f" % day_drizzle)
	audio.set_night_mode(true)
	for _i in range(8):
		audio.update_acoustics(0.5, false, false, "rain", false)
	assert(audio._cur_drizzle_gain < day_drizzle * 0.8 and audio._cur_drizzle_gain > 0.05,
		"night rain ducks but keeps its floor: day=%f night=%f" % [day_drizzle, audio._cur_drizzle_gain])
	audio.set_night_mode(false)
	for _i in range(4):
		audio.update_acoustics(0.5, false, false, "clear", false)

	# --- Walkie vs broadcast layering through the real main paths. ---
	game._play_walkie_talkie("laogu_living")
	assert(game.radio_channel_id == "laogu_living" and audio.is_radio_walkie(), "walkie channel keys as handset")
	game._stop_radio()
	assert(game.radio_channel_id == "" and not audio.is_radio_walkie(), "walkie key-down clears handset mode")
	game._on_radio_channel_selected("radio_weather")
	assert(game.radio_channel_id == "radio_weather" and not audio.is_radio_walkie(), "broadcast stays full-range")
	game._stop_radio()

	# --- ASMR entry points all render without error; pitch varies. ---
	audio.play_walkie_squelch(true)
	audio.play_walkie_squelch(false)
	audio.play_breaker_clunk()
	audio.play_delivery_sting()
	audio.play_tool_hit("axe", 1.0)
	audio.play_tool_hit("pickaxe", 1.0)
	audio.play_mop_scrub(true)
	audio.play_mop_scrub(false)
	var pitch_min := 99.0
	var pitch_max := 0.0
	for _i in range(6):
		audio.play_prop_grab()
		var grab_pitch := audio.get_last_sfx_pitch()
		assert(grab_pitch > 0.85 and grab_pitch < 1.25, "grab pitch variant=%f" % grab_pitch)
		pitch_min = minf(pitch_min, grab_pitch)
		pitch_max = maxf(pitch_max, grab_pitch)
	assert(pitch_max - pitch_min > 0.01, "grab pitch actually varies across strikes: %f..%f" % [pitch_min, pitch_max])
	audio.play_prop_throw()
	audio.play_prop_drop()
	audio.play_switch_click(true)
	audio.play_radio_tune()
	audio.play_stain_clean()

	# --- Story lock + milestone recording on the slice launcher. ---
	game.hud.story_switch_to_decorate_clicked.emit()
	assert(game.game_mode == "story" and game.journey_profile.mode == "story")
	timing = JSON.parse_string(FileAccess.get_file_as_string(timing_path))
	assert(timing.first_sandbox_request_ms != null, "sandbox request recorded")

	# Fast finish through the real breaker and photo inputs.
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	game.player.reset_pose(Vector3(6, 0, 0), 0, -0.35)
	game._sync_commission()
	_key(KEY_E)
	assert(not game.commission.accepted())
	for i in range(game.props_carry.items.size()):
		game.props_carry._finish_binned(i)
	game.cleaning_decal.debug_mark_progress(1.0)
	var steps := game.repairs.get_steps()
	for id in steps:
		steps[id] = 3
	game.repairs.apply_saved_steps(steps)
	game.player.reset_pose(Vector3(2.08, Cabin.FLOOR_Y, 1.25), PI, -0.18)
	await process_frame
	_key(KEY_E)
	assert(game.condition.breaker_on)
	_key(KEY_E)
	await RenderingServer.frame_post_draw
	await process_frame
	assert(not game._guiding_renovation() and game.active_wish.is_empty())
	assert(game.hud._quest_title.text.contains("守好木屋"))
	assert(game.time_weather.time_of_day >= DayCycle.NIGHT_START - 5.0 / TimeWeather.DAY_DURATION_SECONDS)
	game._sync_commission()
	assert(game.commission.board_locked)
	var chapter: Dictionary = JourneyProfile.get_story_chapters(game.journey_profile, game.current_biome)[2]
	assert(not game._advance_story_if_matching(chapter.kind, chapter.itemId))
	assert(game.story_chapter == 2)

	# --- Slice smoke: first-night knock -> bolt -> morning recorded. ---
	game.cabin.set_stage(2)
	game.cabin.set_door_open(false)
	game.day_cycle.update(0.01, 0.92, 0)
	assert(game.hud._quest_title.text.contains("留意门外的动静"))
	game.time_weather.time_of_day = 0.92
	_key(KEY_T)
	assert(game.day_cycle.is_night() and game.time_weather.time_of_day == 0.92)
	game.night_director.update_tick(8.5, game._build_night_director_ctx())
	assert(game.night_director.get_active_event_id() == "knock_01")
	assert(game._slice_clock_rate() == 3.6)
	game.player.reset_pose(game.cabin.global_position + Vector3(0, Cabin.FLOOR_Y, 1.45), PI, 0.0)
	await physics_frame
	await physics_frame
	_key(KEY_E)
	assert(game.cabin.door_bolted and game._slice_clock_rate() == 48.0)
	for i in range(90):
		game.time_weather.update_weather(0.05, game.player.global_position, true, game._slice_clock_rate())
		game.day_cycle.update(0.05, game.time_weather.time_of_day, game.time_weather.day_count)
		if game.day_cycle.is_settling():
			break
	assert(game.day_cycle.is_settling() and game.radio_channel_id == "laogu_offer")
	assert(game.hud._quest_title.text.contains("去看老顾的工单"))
	assert(bool(game.night_flags.get("night_props_cleared", false)), "base _on_night_ended ran finalize")
	timing = JSON.parse_string(FileAccess.get_file_as_string(timing_path))
	assert(timing.morning_ms != null and timing.mornings.size() == 1, "morning recorded once")
	assert(timing.events_resolved.size() == 1 and str(timing.events_resolved[0].trigger) == "door_bolt")

	# --- Commission accept + beacon state poll into timing. ---
	game.player.is_pointer_locked = true
	game.player.camera.current = true
	game.time_weather.day_count = 1
	game.player.reset_pose(Vector3(6, 0, 0), 0, -0.35)
	game._sync_commission()
	_key(KEY_E)
	await process_frame
	assert(game.commission.accepted(), "letters accepts the slice commission")
	assert(game.hud._quest_title.text == "去桥头拿蓄电池")
	game.player.reset_pose(Vector3(6, 0.5, -2.1), -0.48, -0.65)
	game._sync_commission()
	_key(KEY_E)
	assert(game.commission.carrying() and game.hud._quest_title.text == "把蓄电池送到棚屋")
	game._poll_milestones()
	game.player.reset_pose(Vector3(6, 0.1, -8), 0, -0.3)
	game.player.set_physics_process(true)
	for i in 30:
		await physics_frame
		if game.player.is_on_floor():
			break
	game.player.set_physics_process(false)
	game._sync_commission()
	_key(KEY_E)
	assert(game.commission.phase() == "dropped" and game.hud._quest_title.text == "捡回蓄电池")
	game.player.reset_pose(game.player.global_position, 0, -1.45)
	game._sync_commission()
	_key(KEY_E)
	assert(game.commission.carrying() and game.hud._quest_title.text == "把蓄电池送到棚屋")
	game.player.reset_pose(Vector3(6, 0, -47), 0, -0.46)
	game._sync_commission()
	_key(KEY_E)
	assert(game.commission.phase() == "installed" and game.hud._quest_title.text == "给棚屋通电")
	_aim_shed_point(game, game.commission.POWER_BOX, Vector3(5.4, 0, -47.8))
	game._sync_commission()
	_key(KEY_E)
	assert(game.commission.powered() and game.hud._quest_title.text == "完成老顾的工单")
	assert(game.hud._cached_story_chapters[0].title == game.hud._quest_title.text)
	game._poll_milestones()
	timing = JSON.parse_string(FileAccess.get_file_as_string(timing_path))
	assert(timing.battery_carried_ms != null and timing.battery_installed_ms != null and timing.shed_powered_ms != null)
	assert(timing.commission_accepted_ms != null and timing.beacon_lit_ms != null, "commission + beacon milestones recorded: %s" % str(timing))

	game._slice_seen_light = true
	game._clear_world_progress()
	assert(not game._slice_dawn and not game._slice_seen_light and not game._slice_knock_over)
	assert(game.day_cycle.get_settlement_day() == -1)
	game.queue_free()
	await process_frame
	await process_frame
	assert(store.reset() == OK)
	print("PASS M5 card1 night hush ducking, walkie/broadcast layering, ASMR variants and 30-minute slice launcher recording")
	return true


func _test_v3_minimal_loop(store: RefCounted) -> bool:
	assert(store.reset() == OK)
	var trial_dir := OS.get_temp_dir().path_join("cottage-v3-%s" % ResourceUID.create_id())
	assert(DirAccess.make_dir_recursive_absolute(trial_dir) == OK)
	var v3_trial := load("res://../tools/capture/trial_v3.gd")
	var game: Node = v3_trial.start_trial(root, trial_dir)
	assert(game != null and game.v3_lifestyle and game.funds == 0)
	assert(game._v3_intro_active and game.hud.is_intro_active, "v3 trial starts with background prologue")
	game._finish_v3_intro()
	game.player.set_physics_process(false)
	game.player.set_pointer_locked(true)
	game.player.camera.current = true
	await process_frame

	# 1. Night horror is frozen in v3_lifestyle: even at night inside cabin, no night event starts.
	game.time_weather.time_of_day = DayCycle.NIGHT_START + 0.02
	game.day_cycle.sync_state(game.time_weather.time_of_day, game.time_weather.day_count)
	for _i in range(10):
		game._process(0.05)
	assert(game.night_director.get_active_event_id().is_empty(), "v3_lifestyle must freeze night horror events")
	game.time_weather.time_of_day = DayCycle.DAY_START + 0.1
	game.day_cycle.sync_state(game.time_weather.time_of_day, game.time_weather.day_count)

	# 2. Finishing home renovation triggers delayed Laogu offer call; answering/completing unlocks Laogu commission.
	assert(game.commission.board_locked)
	assert(game._computer_commissions().is_empty(), "computer commissions must stay empty before Laogu introduces work")
	for i in range(game.props_carry.items.size()):
		game.props_carry._finish_binned(i)
	game.cleaning_decal.debug_mark_progress(1.0)
	var rep_steps: Dictionary = game.repairs.get_steps()
	for rep_id: Variant in rep_steps:
		rep_steps[rep_id] = 3
	game.repairs.apply_saved_steps(rep_steps)
	game.condition.breaker_on = true
	game._refresh_condition()
	game._sync_commission()
	assert(not game._guiding_renovation(), "v3 home renovation finishes on POWERED without forced night")
	assert(not game._phone_incoming, "Laogu call waits briefly after power-on instead of firing on the exact frame")
	# Simulate reloading right after power-on before Laogu's call finishes: must reschedule call, never deadlock.
	game._v3_offer_call_delay = -1.0
	game._update_v3_intro_progression(0.05)
	assert(game._v3_offer_call_delay > 0.0, "reloading between power-on and Laogu call must reschedule call instead of deadlocking")
	game._update_v3_intro_progression(2.0)
	assert(game._phone_incoming, "Laogu calls after home is settled and powered")
	game._phone_answer_call()
	assert(game._phone_call_active and game.hud.is_call_dialog_open and not game.hud.is_phone_open, "answering opens separated call dialog without locking phone panel")
	while game._phone_call_active:
		game._phone_advance_call()
	assert(not game._phone_call_active and not game.hud.is_call_dialog_open, "finishing call closes call dialog")
	game._sync_commission()
	assert(not game.commission.board_locked, "commission unlocks after Laogu introduces it")
	assert(game.hud._quest_title.text == "去接老顾的委托")
	assert(not game._computer_commissions().is_empty(), "computer shows Laogu commission after his call")
	game._handle_workbench_interact()
	assert(game.hud.is_reading_open and bool(game.night_flags.get("house_file_read", false)), "workbench first use opens the house purchase file")
	game.hud.close_reading()

	# 3. Accept Laogu commission at the home computer, complete shed requirements + warm_gray quirk, deliver for ¥1,500.
	var v3_oil_before := int(game.night_flags.get("lamp_oil", 0))
	var v3_fabric_before := int(game.inventory.get("rough_fabric", 0))
	var v3_metal_before := int(game.inventory.get("scrap_metal", 0))
	var desk_stand: Vector3 = game.cabin.get_computer_seat_world_pos() + Vector3(0.0, 0.0, 0.45)
	game.player.reset_pose(desk_stand, 0.0, -0.05)
	game._sync_commission()
	assert(game._get_current_interact_target().get("kind") == "home_computer", "desk interact target")
	game._handle_interact()
	assert(game.computer_ui.is_open and game.player.is_resting, "desk interact seats and opens the computer")
	game._on_computer_accept_requested(game.commission.ID)
	assert(game.commission.accepted())
	assert(int(game.night_flags.get("lamp_oil", 0)) == v3_oil_before and int(game.inventory.get("rough_fabric", 0)) == v3_fabric_before, "v3 accept must not grant legacy lamp oil or cloth")
	assert(not game.commission.sheet.text.contains("预付灯油"), "v3 work order must not show prepaid lamp oil")
	assert(game.hud._toast_label.text.contains("委托已接下") and not game.hud._toast_label.text.contains("预付款已收"), "v3 accept toast must not claim a prepaid reward: " + game.hud._toast_label.text)
	game.computer_ui.close()
	assert(not game.computer_ui.is_open and not game.player.is_resting and game.player.movement_enabled, "leaving the computer stands the player up with movement restored")
	var shed_entry: Dictionary = game.commissions_state[game.commission.ID]
	shed_entry["phase"] = "installed"
	shed_entry["install_battery"] = true
	var sh: Dictionary = shed_entry["shed"]
	sh["trash"] = [0, 1, 2, 3, 4, 5]
	var all_grime: Array = []
	for gi in range(game.commission.shed_cleaning.spots.size()):
		all_grime.append(gi)
	sh["grime"] = all_grime
	var s_rep: Dictionary = game.commission.shed_repairs.get_steps()
	for rk: Variant in s_rep:
		s_rep[rk] = 3
	sh["repairs"] = s_rep
	var paint_arr: Array = []
	for _pi in range(game.commission.shed_paint.strips.size()):
		paint_arr.append("warm_gray")
	sh["paint"] = paint_arr
	sh["wall_color"] = "warm_gray"
	sh["power_on"] = true
	sh["placed"] = {
		"warm_lamp_01": {"instanceId": 901, "commissionItem": "warm_lamp_01", "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"), "position": [5.2, 0.0, -47.2]},
		"bed_simple": {"instanceId": 902, "commissionItem": "bed_simple", "blueprint": CraftCatalog.get_by_id("cat_pine_bed"), "position": [6.8, 0.0, -47.2]},
		"chair_wood": {"instanceId": 903, "commissionItem": "chair_wood", "blueprint": CraftCatalog.get_by_id("cat_rocking_chair"), "position": [6.0, 0.0, -46.2]},
	}
	game.commission.bind(game.commissions_state)
	game.horizon_lights.append("lakeside_laogu_shed")
	game._apply_horizon_lights()

	_aim_shed_point(game, game.commission.shed_board, Vector3(6.0, 0.0, -47.5))
	game._sync_commission()
	assert(game._get_current_interact_target().get("kind") == "commission_deliver")
	_key(KEY_E)
	for _w in range(25):
		await process_frame
		if game.commission.delivered():
			break
	assert(game.commission.delivered(), "commission should deliver")
	assert(game.funds == 1500, "expected ¥1500 (1200 base + 300 quirk), got %d" % game.funds)
	assert(int(game.night_flags.get("lamp_oil", 0)) == v3_oil_before and int(game.inventory.get("rough_fabric", 0)) == v3_fabric_before and int(game.inventory.get("scrap_metal", 0)) == v3_metal_before, "v3 delivery must not grant legacy lamp oil or materials")
	assert(not game.active_buffs.has("lakeside_porch_efficiency"), "v3 delivery must not grant legacy porch buff")
	assert(game.hud.is_delivery_summary_open, "v3 must open in-game Before/After delivery summary")
	assert(game.hud._status_funds_lbl.visible and game.hud._status_funds_lbl.text.contains("1500"))
	var finance_text := str(game._computer_data().get("finance_text", ""))
	assert(finance_text.contains("累计委托收入 ¥1500") and finance_text.contains("已完成委托 1 单"), "finance page totals income once: " + finance_text)
	game.hud.close_delivery_summary()
	assert(not game.hud.is_delivery_summary_open)

	# 4. Verify funds persist in save file.
	var saved_v3: Dictionary = game._save_store.load_state()
	assert(int(saved_v3.get("funds", 0)) == 1500, "funds must persist in save v3")

	# 5. Open Tab furniture shop, buy cat_floor_lamp (¥260), cancel refunds ¥260, confirm keeps deduction.
	assert(game.hud.shop_mode)
	var lamp_price := CraftCatalog.get_item_price(CraftCatalog.get_by_id("cat_floor_lamp"))
	assert(lamp_price == 260)
	game.player.reset_pose(game.cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.3), 0.0, -0.35)
	game._sync_commission()
	game.hud.open_wish()
	game.hud.catalog_item_selected.emit("cat_floor_lamp")
	assert(game.funds == 1500 - lamp_price and game.placement.is_active)
	# Auto-save during preview must preserve uncommitted funds.
	game._persist_state()
	assert(int(game._save_store.load_state().get("funds", 0)) == 1500, "mid-preview save must not burn funds")
	assert(bool(game._save_store.load_state().get("v3Lifestyle", false)), "v3Lifestyle must persist in save")
	game.placement.cancel(true)
	assert(game.funds == 1500, "canceling furniture placement must refund full price")

	game.hud.open_wish()
	game.hud.catalog_item_selected.emit("cat_floor_lamp")
	assert(game.funds == 1500 - lamp_price and game.placement.is_active)
	game._on_placement_confirmed({"instanceId": 999, "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"), "position": [0.0, 0.35, 0.0]})
	assert(game.funds == 1500 - lamp_price and game._v3_home_bought == 1)
	assert(game.hud._quest_title.text == "到桥头接单")

	# 6. Voluntary window view toward the lit shed triggers greeting and keeps open-ended anticipation.
	var win_pos: Vector3 = game.cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.05, -1.6)
	var look_dir: Vector3 = (game.commission.LAOGU_POS + Vector3.UP * 1.5 - (win_pos + Vector3.UP * PlayerController.EYE_HEIGHT)).normalized()
	game.player.reset_pose(win_pos, atan2(-look_dir.x, -look_dir.z), asin(clampf(look_dir.y, -1.0, 1.0)))
	game._update_v3_window()
	assert(game._v3_seen_light, "looking at lit shed from home window should trigger Laogu greeting")
	assert(game.hud._quest_title.text == "到桥头接单")

	# 7. Normal onboarding entry runs the 5-step opening narrative (no immediate Laogu call/SMS/checklist).
	var normal_game := Game.new()
	normal_game._save_store = store
	root.add_child(normal_game)
	normal_game._on_onboarding_completed(JourneyProfile.create_default_profile())
	assert(normal_game.v3_lifestyle, "normal lakeside story entry must run v3_lifestyle")
	assert(normal_game.hud.shop_mode, "shop must be browsable before first commission")
	assert(not normal_game.cabin.is_inside(normal_game.player.global_position), "v3 arrival spawns outside on the lakeside path")
	assert(normal_game._v3_intro_active and normal_game.hud.is_intro_active, "fresh new game starts with background prologue subtitles")
	normal_game._update_v3_intro_progression(10.0)
	assert(normal_game._v3_intro_active and normal_game._v3_intro_idx == 0, "prologue must wait for player key/click instead of auto-advancing")
	normal_game._process(0.05)
	assert(normal_game.player.jump_blocked, "jump must be blocked during prologue")
	assert(not normal_game.scavenge.visible and not normal_game.mailbox.visible and not normal_game.visitor_system.traveler_enabled, "v3 main story must hide legacy scavenge cones, mailbox, and traveler")
	assert(normal_game.commission._pier_board_group != null and not normal_game.commission._pier_board_group.visible, "v3 main story hides legacy pier text billboard")
	assert(normal_game.phone_messages.is_empty(), "fresh arrival must not pre-seed Laogu SMS")
	assert(not normal_game._phone_incoming, "fresh arrival must not ring Laogu call immediately")
	assert(normal_game._computer_commissions().is_empty(), "fresh arrival must not show Laogu commission on computer")
	while normal_game._v3_intro_active:
		normal_game._advance_v3_intro()
	assert(not normal_game.hud.is_intro_active and normal_game.player.movement_enabled, "finishing prologue restores player control")
	assert(normal_game.hud._quest_title.text == "推门看看新家", "after prologue, guide asks player to enter home, not checklist")
	# Step 2: walk inside cabin -> entered phase.
	normal_game.player.reset_pose(normal_game.cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.35), 0.0, -0.05)
	normal_game._update_v3_intro_progression(0.05)
	assert(str(normal_game.night_flags.get("v3_intro_phase", "")) == "entered", "stepping inside transitions to entered phase")
	assert(normal_game.hud._quest_title.text == "熟悉新家", "inside home before deed prompts settling in")
	# Step 3: inspect purchase deed at workbench -> settled phase -> natural renovation guide.
	normal_game._handle_workbench_interact()
	assert(normal_game.hud.is_reading_open and bool(normal_game.night_flags.get("house_file_read", false)), "workbench opens purchase deed")
	normal_game.hud.close_reading()
	assert(str(normal_game.night_flags.get("v3_intro_phase", "")) == "settled", "closing purchase deed transitions to settled phase")
	assert(normal_game.hud._quest_title.text.contains("清走垃圾"), "renovation guidance appears only after settling in")
	# Step 4: Laogu offer call uses separated bottom call dialog and falls back to SMS if missed.
	normal_game._play_walkie_talkie("v3_laogu_offer")
	assert(normal_game._phone_incoming, "offer arrives as a phone call, not the walkie")
	normal_game._phone_answer_call()
	normal_game._process(0.05)
	assert(normal_game._phone_call_active and normal_game.hud.is_call_dialog_open and not normal_game.hud.is_phone_open, "answering opens separated call dialog")
	assert(normal_game.player.jump_blocked, "jump must be blocked while in phone call")
	while normal_game._phone_call_active:
		normal_game._phone_advance_call()
	assert(not normal_game._phone_call_active and not normal_game.hud.is_call_dialog_open, "walking through call lines ends the call and closes dialog")
	assert(bool(normal_game.night_flags.get("laogu_commission_offered", false)), "completing offer call unlocks commission on computer")
	normal_game._play_walkie_talkie("v3_laogu_offer")
	assert(normal_game._phone_incoming, "second test call rings")
	normal_game._update_phone(61.0)
	assert(not normal_game._phone_incoming, "unanswered call expires")
	var missed_found := false
	for m_v: Variant in normal_game.phone_messages:
		if m_v is Dictionary and str(m_v.get("text", "")).contains("没接上"):
			missed_found = true
	assert(missed_found, "unanswered call falls back to a text")
	normal_game.queue_free()
	await process_frame
	# 7b. A v3 save reloaded fresh must refresh the work order without the prepaid line before any shed event.
	var reloaded := Game.new()
	reloaded._save_store = store
	root.add_child(reloaded)
	await process_frame
	reloaded._sync_commission()
	assert(reloaded.v3_lifestyle, "reloaded save keeps v3_lifestyle")
	assert(not reloaded.commission.sheet.text.contains("预付灯油"), "reloaded v3 work order must not show prepaid lamp oil")
	var phone_found := false
	for m_v: Variant in reloaded.phone_messages:
		if m_v is Dictionary and str(m_v.get("text", "")).contains("没接上"):
			phone_found = true
	assert(phone_found, "missed-call text persists across reload")
	# 7c. Showcase entered from playing restores playing, the start overlay and prior cabin visibility.
	reloaded.cabin.visible = false
	reloaded.enter_showcase_mode()
	assert(reloaded.showcase_mode, "showcase entered from playing")
	assert(not reloaded.hud.is_onboarding_open, "showcase entry leaves onboarding closed")
	reloaded.exit_showcase_mode()
	assert(reloaded.app_phase == "playing" and reloaded.hud._start_overlay.visible and not reloaded.cabin.visible, "showcase exit from playing restores start overlay and cabin visibility")
	reloaded.enter_showcase_mode()
	reloaded._clear_world_progress()
	assert(not reloaded.showcase_mode and not reloaded.lakeside_showcase.is_showcase_active, "clearing world progress from showcase deactivates showcase")
	assert(reloaded.placement.placed_group.visible, "clearing world progress restores placed furniture group visibility")
	reloaded.queue_free()
	await process_frame

	game.queue_free()
	await process_frame
	await process_frame
	# 8. Showcase entered from a fresh onboarding entry must restore onboarding and prior cabin visibility on exit.
	assert(store.reset() == OK)
	var showcase_game := Game.new()
	showcase_game._save_store = store
	root.add_child(showcase_game)
	await process_frame
	assert(showcase_game.app_phase == "onboarding", "fresh entry starts at onboarding")
	assert(showcase_game.current_biome_id == "lakeside", "fresh entry default biome is lakeside")
	showcase_game.hud._onb_answers["weather"] = "snow"
	showcase_game.hud._onb_step = 1
	showcase_game.cabin.visible = false
	showcase_game.enter_showcase_mode()
	assert(showcase_game.showcase_mode, "showcase entered from onboarding")
	assert(not showcase_game.hud.is_onboarding_open, "showcase entry closes the onboarding overlay")
	var sc := showcase_game.lakeside_showcase
	showcase_game.player.reset_pose(sc.to_global(Vector3(3.55, sc.FLOOR_Y + 1.2, -sc.HALF_D)), 0.0, 0.0)
	showcase_game._handle_interact()
	assert(sc.terrace_door_open and showcase_game.hud._toast_label.text.contains("已推开露台玻璃移门"), "showcase terrace door toggles with toast")
	var lit_before: bool = sc.fireplace_lit
	showcase_game.player.reset_pose(sc.to_global(Vector3(-4.85, sc.FLOOR_Y + 0.9, 0.0)), PI * 0.5, 0.0)
	showcase_game._handle_interact()
	assert(sc.fireplace_lit != lit_before and showcase_game.hud._toast_label.text.contains("壁炉炉火已"), "showcase fireplace toggles with toast")
	var lamps_before: bool = sc.lamps_on
	showcase_game.player.reset_pose(sc.to_global(Vector3(1.95, sc.FLOOR_Y + 1.25, sc.HALF_D - 0.15)), PI, 0.0)
	showcase_game._handle_interact()
	assert(sc.lamps_on != lamps_before and showcase_game.hud._toast_label.text.contains("室内氛围灯"), "showcase lamps toggle with toast")
	showcase_game.player.reset_pose(sc.to_global(Vector3(1.36, sc.FLOOR_Y + 0.42, 0.28)), 0.0, 0.0)
	showcase_game._handle_interact()
	assert(showcase_game.player.is_resting, "showcase seat interaction rests the player")
	showcase_game.player.exit_rest(false)
	showcase_game.exit_showcase_mode()
	assert(showcase_game.app_phase == "onboarding" and showcase_game.hud.is_onboarding_open, "showcase exit from onboarding reopens onboarding")
	assert(not showcase_game.cabin.visible, "showcase exit restores pre-entry cabin visibility")
	assert(showcase_game.hud._onb_step == 1 and str(showcase_game.hud._onb_answers.get("weather", "")) == "snow", "showcase round trip preserves onboarding answers and step")
	showcase_game._clear_world_progress()
	assert(showcase_game.condition.before == null and showcase_game.commission.shed_before == null, "new journey clears in-memory before images")
	assert(not FileAccess.file_exists(showcase_game.condition.before_image_path()) and not FileAccess.file_exists(showcase_game.commission.before_image_path()), "new journey deletes persisted before images")
	showcase_game.queue_free()
	await process_frame
	await process_frame
	print("PASS v3.0 minimal playable loop (frozen night horror, cash commission, Before/After modal, furniture shop buy/refund, window beacon)")
	return true


func _test_placement_polish(store: RefCounted) -> bool:
	assert(store.save({
		"version": 3,
		"gameMode": "story",
		"biomeId": "lakeside",
		"cabinStage": 2,
		"tutorialDone": true,
		"v3Lifestyle": true,
		"funds": 1500,
		"placedItems": [],
	}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_pointer_locked(true)
	game.player.set_physics_process(false)
	game.player.camera.current = true
	await physics_frame
	await physics_frame

	# 1. Wall penetration rejection keeps red preview visible with clear reason.
	var sofa_bp := CraftCatalog.get_by_id("cat_cozy_sofa")
	game.player.reset_pose(Vector3(-1.8, 0.45, 0.2), PI / 2.0, -0.78)
	game._start_furniture_placement(sofa_bp)
	await physics_frame
	game.placement.update_preview()
	assert(game.placement._preview_node.visible, "invalid placement must keep preview visible")
	assert(not game.placement.is_valid_position(), "wall-penetrating sofa must be invalid")
	assert(not game.placement.get_invalid_reason().is_empty(), "invalid placement must report reason")
	assert(not game.placement.confirm(), "invalid placement must block confirm")
	game.placement.cancel(true)

	# 2. Rotation precision: 45 deg and 15 deg fine rotation.
	game.player.reset_pose(Vector3(0.0, 0.45, 1.6), 0.0, -0.85)
	game._start_furniture_placement(CraftCatalog.get_by_id("cat_floor_lamp"))
	await physics_frame
	game.placement.update_preview()
	assert(game.placement.is_valid_position(), "open floor should be valid")
	assert(game.placement.get_preview_rotation_degrees() == 0)
	game.placement.rotate_left()
	assert(game.placement.get_preview_rotation_degrees() == 45)
	game.placement.rotate_fine_left()
	assert(game.placement.get_preview_rotation_degrees() == 60)
	game.placement.rotate_fine_right()
	assert(game.placement.get_preview_rotation_degrees() == 45)
	game.placement.rotate_right()
	assert(game.placement.get_preview_rotation_degrees() == 0)
	game.placement.cancel(true)

	# 3. Purchase + place -> overlap detection -> undo place refunds funds cleanly.
	var lamp_price := CraftCatalog.get_item_price(CraftCatalog.get_by_id("cat_floor_lamp"))
	game.hud.open_wish()
	game.hud.catalog_item_selected.emit("cat_floor_lamp")
	assert(game.funds == 1500 - lamp_price and game.placement.is_active)
	await physics_frame
	game.placement.update_preview()
	assert(game.placement.is_valid_position())
	assert(game.placement.confirm())
	assert(game.placed_items.size() == 1)
	assert(int(game.placed_items[0].blueprint.get("paidPrice", -1)) == lamp_price, "bought item must record paid price for dismantle refund")
	await physics_frame
	await physics_frame

	# Overlap check on the exact same spot with another solid furniture item.
	game._start_furniture_placement(CraftCatalog.get_by_id("cat_tea_table"))
	await physics_frame
	game.placement.update_preview()
	assert(game.placement._preview_node.visible, "overlapping preview must stay visible in red")
	assert(not game.placement.is_valid_position(), "overlapping furniture must be rejected")
	assert(game.placement.get_invalid_reason() == "与已有家具重叠", "overlap reason mismatch: " + game.placement.get_invalid_reason())
	assert(not game.placement.confirm())
	game.placement.cancel(true)

	# 4. Relocate -> undo relocate restores original coordinates.
	var orig_pos: Array = game.placed_items[0].position.duplicate()
	var lamp_id: String = str(game.placed_items[0].instanceId)
	game._handle_relocate_furniture()
	assert(game.placement.is_active)
	game.player.reset_pose(Vector3(1.1, 0.45, 1.6), 0.0, -0.85)
	await physics_frame
	game.placement.update_preview()
	assert(game.placement.is_valid_position())
	assert(game.placement.confirm())
	assert(game.placed_items.size() == 1 and absf(float(game.placed_items[0].position[0]) - float(orig_pos[0])) > 0.3)
	assert(int(game.placed_items[0].blueprint.get("paidPrice", -1)) == lamp_price, "relocate must keep the paid price stamp")
	assert(game.undo_last_placement(), "undo relocate must succeed")
	assert(game.placed_items.size() == 1 and absf(float(game.placed_items[0].position[0]) - float(orig_pos[0])) < 0.01)

	# 5. Dismantle -> refund -> insufficient funds blocks undo -> sufficient funds restores item.
	await physics_frame
	await physics_frame
	game.player.reset_pose(Vector3(0.0, 0.45, 1.6), 0.0, -0.85)
	await physics_frame
	game._handle_dismantle_furniture()
	assert(game.placed_items.is_empty() and game.funds == 1500, "dismantle must refund full price")
	game.funds = 100
	assert(not game.undo_last_placement(), "undo dismantle must fail when funds insufficient")
	assert(game.placed_items.is_empty() and game.funds == 100)
	game.funds = 1500
	assert(game.undo_last_placement(), "undo dismantle must succeed when funds sufficient")
	assert(game.placed_items.size() == 1 and game.funds == 1500 - lamp_price and str(game.placed_items[0].instanceId) == lamp_id)

	# 6. Undo original place -> removes item & refunds purchase price & persists cleanly.
	assert(game.undo_last_placement(), "undo initial place must succeed")
	assert(game.placed_items.is_empty() and game.funds == 1500)
	var saved_after_undo: Dictionary = store.load_state()
	assert(int(saved_after_undo.get("funds", 0)) == 1500 and (saved_after_undo.get("placedItems", []) as Array).is_empty())

	# 7. Free placement refunds nothing on dismantle; fireplace stays the ¥1600 flagship.
	assert(CraftCatalog.get_item_price(CraftCatalog.get_by_id("cat_stone_fireplace")) == 1600, "fireplace must top the price ladder at 1600")
	game.player.reset_pose(Vector3(0.0, 0.45, 1.6), 0.0, -0.85)
	game._start_furniture_placement(CraftCatalog.get_by_id("cat_floor_lamp"))
	await physics_frame
	game.placement.update_preview()
	assert(game.placement.is_valid_position())
	assert(game.placement.confirm())
	assert(game.placed_items.size() == 1 and int(game.placed_items[0].blueprint.get("paidPrice", -1)) == 0, "free placement must record paid price 0")
	await physics_frame
	await physics_frame
	game._handle_dismantle_furniture()
	assert(game.placed_items.is_empty() and game.funds == 1500, "dismantling a free item must not mint cash")

	# 8. Paid price survives a save/load round trip and still drives the refund.
	game.hud.open_wish()
	game.hud.catalog_item_selected.emit("cat_floor_lamp")
	assert(game.funds == 1500 - lamp_price and game.placement.is_active)
	await physics_frame
	game.placement.update_preview()
	assert(game.placement.is_valid_position())
	assert(game.placement.confirm())
	await physics_frame
	var saved_round: Dictionary = store.load_state()
	var saved_items: Array = saved_round.get("placedItems", [])
	assert(saved_items.size() == 1 and int(saved_items[0].blueprint.get("paidPrice", -1)) == lamp_price, "paid price must survive save round trip")

	game.queue_free()
	await process_frame
	await process_frame
	print("PASS Round 2 placement polish (wall penetration, overlap red/green preview, 45/15 rotation, undo place/relocate/dismantle)")
	return true


func _aim_from_floor(game: Game, center: Vector3) -> void:
	var room := game.cabin.global_position
	var feet := center.move_toward(Vector3(room.x, center.y, room.z), 1.0)
	feet.y = room.y + Cabin.FLOOR_Y
	var aim := (center - feet - Vector3.UP * PlayerController.EYE_HEIGHT).normalized()
	game.player.reset_pose(feet, atan2(-aim.x, -aim.z), asin(aim.y))


func _aim_shed_point(game: Game, target: Vector3, feet: Vector3) -> void:
	var aim := (target - feet - Vector3.UP * PlayerController.EYE_HEIGHT).normalized()
	var pitch := asin(clampf(aim.y, -1.0, 1.0))
	game.player.reset_pose(feet, atan2(-aim.x, -aim.z), pitch)
	game.player.head.rotation.x = pitch
