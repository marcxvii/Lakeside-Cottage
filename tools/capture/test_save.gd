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

func _aim_from_floor(game: Game, center: Vector3) -> void:
	var room := game.cabin.global_position
	var feet := center.move_toward(Vector3(room.x, center.y, room.z), 1.0)
	feet.y = room.y + Cabin.FLOOR_Y
	var aim := (center - feet - Vector3.UP * PlayerController.EYE_HEIGHT).normalized()
	game.player.reset_pose(feet, atan2(-aim.x, -aim.z), asin(aim.y))
