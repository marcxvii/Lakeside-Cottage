extends SceneTree

const Game := preload("res://scripts/main.gd")
const Store := preload("res://scripts/core/save_store.gd")


var _scratch: String


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--isolated-regression" or not DirAccess.dir_exists_absolute(args[1]):
		push_error("Use tools/capture/capture.ps1 -Regression story")
		quit(2)
		return
	_scratch = args[1]
	create_timer(35.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	for style in JourneyProfile.HOUSE_STYLE_ORDER:
		var chapters := JourneyProfile.get_story_chapters({"house_style": style}, BiomeConfig.get_biome("lakeside"))
		for ch in chapters:
			if ch.kind == "craft_item":
				var bp := CraftCatalog.get_by_id(ch.itemId)
				assert(CraftCatalog.catalog_id(bp) == ch.itemId)
				bp.erase("catalogId")
				assert(CraftCatalog.catalog_id(bp) == ch.itemId)
			elif ch.kind == "build_expansion":
				assert(Cabin.EXPANSION_DEFS.has(ch.expansionId))
	print("PASS current and legacy story targets for ", JourneyProfile.HOUSE_STYLE_ORDER.size(), " house styles")
	var store := Store.new(_scratch.path_join("cottage-story-%s.json" % ResourceUID.create_id()))
	var inventory := {}
	for mat in CraftApi.MATERIAL_IDS:
		inventory[mat] = 30
	var profile := {"house_style":"classic_log", "mode":"story", "biome":"lakeside"}
	assert(store.save({"version":2, "journeyProfile":profile, "gameMode":"story", "biomeId":"lakeside",
		"cabinStage":1, "storyChapter":1, "inventory":inventory, "tutorialDone":true}) == OK)
	var game := Game.new()
	game._save_store = store
	root.add_child(game)
	game.hud.set_start_overlay_visible(false)
	game.player.set_physics_process(false)
	game.player.set_pointer_locked(true)
	assert(game.player.is_pointer_locked and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	game.player.camera.current = true
	_bench(game)
	assert(game.story_chapter == 2 and game.active_wish.id.begins_with("cat_stone_fireplace_"))
	_bench(game)
	await _place(game)
	print("Fireplace placed: chapter index ", game.story_chapter, " remaining wish ", game.active_wish.get("id", "none"))
	if game.story_chapter != 3:
		store.reset()
		quit(1)
		return
	assert(game.active_wish.catalogId == "cat_rocking_chair")
	var legacy := store.load_state()
	legacy.storyChapter = 2
	legacy.activeWish = {}
	legacy.placedItems[0].blueprint.erase("catalogId")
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
	assert(game.story_chapter == 3 and game.active_wish.catalogId == "cat_rocking_chair")
	assert(game.placed_items.size() == 1 and game.inventory.weathered_stone == 27)
	game.hud.catalog_item_selected.emit("cat_xmas_tree")
	_bench(game)
	await _place(game, -1.5)
	assert(game.story_chapter == 3 and game.active_wish.catalogId == "cat_rocking_chair")
	_bench(game)
	await _place(game, 1.5)
	assert(game.story_chapter == 4 and game.active_expansion_id == "yard_fence")
	_bench(game)
	assert(game.story_chapter == 5 and game.cabin.is_expansion_built("yard_fence"))
	assert(store.load_state().storyChapter == 5)
	_check_fishing_prompts(game)
	game.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS window, fireplace, legacy recovery, festival detour, chair, fence and completion")
	quit()


func _check_fishing_prompts(game: Node) -> void:
	var saved := Keybindings.to_dict()
	Keybindings.load_from_save({"interact": KEY_J})
	var pos: Vector3 = game.player.global_position
	game.fishing.start_cast(pos, pos + Vector3.FORWARD * 4, "lakeside", false)
	game._update_interaction_prompt()
	assert(game.hud._prompt_key_label.text == "J" and game.hud._prompt_text_label.text.begins_with("收竿"))
	game.fishing.update_fishing(7.0, pos, game.player.camera.global_position, Vector3.FORWARD)
	game._update_interaction_prompt()
	assert(game.hud._prompt_key_label.text == "J" and game.hud._prompt_text_label.text == "提竿")
	assert(game.hud._toast_label.text.contains("[J]"))
	game.fishing.cancel()
	Keybindings.load_from_save(saved)


func _bench(game: Node) -> void:
	game.player.reset_pose(Vector3(0.9, 0.45, 1.55), -PI / 2, -0.35)
	assert(game._get_current_interact_target().kind == "workbench")
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	root.push_input(key)
	key.pressed = false
	root.push_input(key)


func _place(game: Node, x: float = 0.0) -> void:
	assert(game.placement.is_active)
	game.player.reset_pose(Vector3(x, 0.45, 1.5), 0, -0.70)
	await physics_frame
	await physics_frame
	game.placement.update_preview()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	click.pressed = false
	root.push_input(click)
	assert(not game.placement.is_active)
