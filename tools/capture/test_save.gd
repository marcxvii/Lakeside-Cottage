extends SceneTree

const Store := preload("res://scripts/core/save_store.gd")
const Game := preload("res://scripts/main.gd")


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void: quit(1))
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
	game.player.is_pointer_locked = true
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
	restored.queue_free()
	await process_frame
	assert(store.reset() == OK)
	print("PASS input, autosave while moving, cancel, confirm, lamp state and window close")
	quit()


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
