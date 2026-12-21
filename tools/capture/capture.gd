extends SceneTree

# Real-GPU visual capture tool for Lakeside Cottage (Godot 4.8 Forward+).
# Use tools/capture/capture.ps1 for desktop isolation. Direct launches bypass it.

class CaptureGame extends "res://scripts/main.gd":
	var save_override: Dictionary = {}
	var locked_time := -1.0

	func _process(delta: float) -> void:
		if locked_time >= 0.0:
			# Compensate for the same clock tick main.gd passes to TimeWeather.
			time_weather.time_of_day = locked_time - minf(delta, 0.05) / TimeWeather.DAY_DURATION_SECONDS
		super(delta)

	# Fixed captures advance exactly the single tick compensated above.
	# Interactive trials and regressions use the real slice clock.
	func _slice_clock_rate() -> float:
		return 1.0 if locked_time >= 0.0 else super()

	func _load_save_data() -> Dictionary:
		return save_override.duplicate(true)

	func round_trip(path: String) -> bool:
		_save_store = SaveStore.new(path)
		var expected := commission.phase()
		var original := commission.battery.global_position
		var shed_before := commission.shed_snapshot()
		super._persist_state()
		var saved := _save_store.load_state()
		_load_reboot_state(saved)
		_sync_commission()
		var ok: bool = saved.get("version") == 3 and commission.phase() == expected \
			and commission.battery.global_position.is_equal_approx(original) \
			and commission.shed_snapshot() == shed_before \
			and not saved.inventory.has("old_battery")
		if not ok:
			print("round_trip failed: ver=", saved.get("version"), " phase=", commission.phase(), "/", expected, " bat=", commission.battery.global_position, "/", original, " snap_eq=", commission.shed_snapshot() == shed_before)
		return ok

	func _persist_state() -> void:
		pass

	func _reset_save() -> void:
		pass

var config: Dictionary = {}
var game: CaptureGame
var output: String
var failed := false

var samples := 0
var hold_frames := 0
var fixed := false
var records: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run_capture")

func capture(label: String) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		push_error("Unexpected OS mouse mode during capture: " + label)
		failed = true
		return
	for frame in range(12):
		await RenderingServer.frame_post_draw
	var stats := {}
	if samples > 0:
		var times: Array[float] = []
		var start := Time.get_ticks_usec()
		var last := start
		var calls := 0.0
		for frame in range(samples):
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
			calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		times.sort()
		var mean_ms := (last - start) / (1000.0 * samples)
		stats = {"frames": samples, "fps": 1000.0 / mean_ms, "mean_ms": mean_ms,
			"p95_ms": times[ceili(samples * 0.95) - 1], "draw_calls": calls / samples,
			"video_mib": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0}
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(output.path_join(label + ".png")) != OK:
		push_error("Capture failed: " + label)
		failed = true
		return
	var camera := game.player.camera
	var pos := camera.global_position
	var rot := camera.global_rotation
	var record := {"name": label, "size": [image.get_width(), image.get_height()],
		"camera": [pos.x, pos.y, pos.z], "rotation_rad": [rot.x, rot.y, rot.z], "fov": camera.fov,
		"biome": game.current_biome_id, "house": game.cabin.house_style, "stage": game.cabin.stage,
		"quality": game.graphics_quality, "scale": root.scaling_3d_scale, "hud": game.hud.visible,
		"weather": game.time_weather.weather, "time": game.time_weather.time_of_day,
		"rain": game.time_weather.get_rain_intensity(), "performance": stats}
	records.append(record)
	print("CAPTURE ", JSON.stringify(record))
	for frame in range(hold_frames):
		if label == "swing_demo":
			match frame:
				0:
					_key(KEY_0)
					_key(KEY_1)
				27: _face_resource("axe")
				48:
					game.player.reset_pose(Vector3(0, 2.67, 9.5), 0, 0.05)
					_key(KEY_2)
				79: _face_resource("pickaxe")
				100:
					game.player.reset_pose(Vector3(0, 2.67, 9.5), 0, 0.05)
					_key(KEY_3)
				124: _face_resource("crowbar")
				144:
					game.player.reset_pose(Vector3(-1.15, 0.35, -0.5), 1.570796, -0.12)
					_key(KEY_7)
			if frame in [10, 29, 59, 81, 110, 126, 156, 170, 184]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				game._input(click)
				click.pressed = false
				game._input(click)
			game.player._update_held_tool_anim(1.0 / 30.0)
			if frame in [20, 39, 71, 93, 117, 133, 162, 176, 190]:
				var expected := frame not in [20, 71, 117]
				print("STROKE ", frame, " ", game.equipped_tool, " hit=", game.player._struck)
				if game.player._stroke_time < 0 or game.player._struck != expected:
					push_error("Unexpected swing contact at frame %d" % frame)
					failed = true
		await RenderingServer.frame_post_draw

func _face_world_point(player: PlayerController, target: Vector3, feet: Vector3) -> void:
	var dir := (target - feet - Vector3.UP * PlayerController.EYE_HEIGHT).normalized()
	player.reset_pose(feet, atan2(-dir.x, -dir.z), asin(clampf(dir.y, -1.0, 1.0)))


func _mouse_button(pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	game._input(click)


func _face_resource(tool: String) -> void:
	for node: Dictionary in game.scavenge.nodes:
		if node.get("required_tool") == tool and game.scavenge.is_node_available(node):
			game.player.reset_pose(node.position + Vector3(0, 0, 3.4), 0, -0.35)
			return
	push_error("No resource for " + tool)
	failed = true

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)

func _press_button(button: Button) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = button.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)


func _find_button(text_part: String) -> Button:
	for btn in game.hud.find_children("*", "Button", true, false):
		if btn.is_visible_in_tree() and btn.text.contains(text_part):
			return btn
	return null


func _select_flower(index: int) -> bool:
	_key(KEY_TAB)
	if not game.hud.is_wish_open:
		return false
	await process_frame
	await process_frame
	var tab: Button = game.hud._catalog_tab_buttons["decor"]
	if not tab.visible:
		return false
	_press_button(tab)
	await process_frame
	await process_frame
	var card := game.hud._catalog_grid.get_child(index)
	var buttons := card.find_children("*", "Button", true, false)
	if buttons.is_empty():
		return false
	_press_button(buttons.back())
	game.player.is_pointer_locked = true
	if index == 2:
		return game.placement.is_active and not game.hud.is_wish_open
	return not game.flower_wish.is_empty() and not game.hud.is_wish_open


func _check_cold_hearth() -> bool:
	# Allow the cat to finish its return walk, then use the normal fireplace switch.
	await create_timer(1.6).timeout
	var cat := game.visitor_system
	if cat._hearth_start.is_finite():
		return false
	game.player.reset_pose(Vector3(0, Cabin.FLOOR_Y, 0), 0.0, -0.5)
	await physics_frame
	_key(KEY_E)
	if game._find_placed_item("cat_stone_fireplace").get("isLit", true):
		return false
	game.player.reset_pose(Vector3(-1.5, Cabin.FLOOR_Y, 1), -PI / 2, -0.65)
	await physics_frame
	_key(KEY_E)
	await process_frame
	await process_frame
	var alone := game.player.is_resting and game._hearth_checked and not cat._hearth_end.is_finite()
	_key(KEY_SPACE)
	return alone and not game.player.is_resting


func _exercise(action: String) -> bool:
	var hud := game.hud
	hud.set_start_overlay_visible(false)
	game.player.is_pointer_locked = true  # Simulate gameplay without capturing the desktop mouse.
	match action:
		"pier_offer":
			game.v3_lifestyle = true
			var balance := game.funds
			if not await _exercise("m3_deliver_incomplete") or not await _exercise("m3_deliver_furnished"):
				return false
			_face_world_point(game.player, game.commission.shed_board, Vector3(6.2, 0, -47.2))
			await physics_frame
			_key(KEY_E)
			for i in 10:
				await process_frame
			if not hud.is_delivery_summary_open or game.funds <= balance:
				print("first delivery failed ", game.funds)
				return false
			hud.close_delivery_summary()
			game.player.is_pointer_locked = true
			game.player.reset_pose(Vector3(5.15, 0, 0), 0, -0.17)
			await physics_frame
			return game.commission.pier_enabled and not game.commission.pier_active()
		"pier_accept":
			game.player.reset_pose(Vector3(5.15, 0, 0), 0, -0.17)
			await physics_frame
			_key(KEY_E)
			if not game.commission.pier_active():
				print("no offer ", game._get_current_interact_target())
				return false
			_face_world_point(game.player, game.commission.shed_board, Vector3(6.2, 0, -47.2))
			await physics_frame
			var balance := game.funds
			_key(KEY_E)
			if game.funds != balance or game.commission.pier_done():
				return false
			_key(KEY_7)
			game.player.reset_pose(Vector3(6, 0, -11), 0.8, -0.6)
			return game.equipped_tool == "hammer"
		"pier_finish":
			var c := game.commission
			game.player.set_physics_process(true)
			var balance := game.funds
			for i in 3:
				var spot := c.pier_repairs.spots[i]
				var pos: Vector3 = spot.mount.global_position
				_face_world_point(game.player, pos, Vector3(6, 0, pos.z + 1))
				await physics_frame
				await process_frame
				_mouse_button(true)
				await create_timer(2.1).timeout
				_mouse_button(false)
				if not c.pier_lights[i].visible:
					print("failed lamp ", i, " steps ", c.pier_repairs.get_steps(), " tool ", game.equipped_tool)
					return false
				print("CHECK lamp ", i)
				if i == 0 and (not game.round_trip(output.path_join("pier_partial.json")) or not c.pier_active() or not c.pier_lights[0].visible or c.pier_lights[1].visible):
					return false
			game.player.set_physics_process(false)
			_key(KEY_7)
			_face_world_point(game.player, c.shed_board, Vector3(6.2, 0, -47.2))
			await physics_frame
			_key(KEY_E)
			_key(KEY_E)
			if not c.pier_done() or game.funds != balance + c.PIER_PAY:
				print("payment failed ", game.funds, " target ", game._get_current_interact_target())
				return false
			if not game.round_trip(output.path_join("pier_done.json")):
				return false
			_key(KEY_E)
			if game.funds != balance + c.PIER_PAY or not c.pier_done() or not c.pier_repairs.all_done():
				return false
			_face_world_point(game.player, Vector3(1.5, 0.35, -1.5), Vector3(0, 0.35, 0.5))
			await physics_frame
			game._on_catalog_item_selected("cat_rocking_chair")
			await physics_frame
			game.placement.update_preview()
			_mouse_button(true)
			_mouse_button(false)
			await process_frame
			if game.placed_items.size() != 1 or game.funds >= balance + c.PIER_PAY or game._pending_purchase_cost != 0:
				print("purchase failed ", game.funds, game.placed_items.size(), game.placement.is_active, game._pending_purchase_cost)
				return false
			game.player.reset_pose(Vector3(6, 0, -6), 0, -0.15)
			return true
		"m3_order":
			game._sync_commission()
			return game.commission.sheet.visible
		"m3_carry":
			game.player.reset_pose(Vector3(6,0,0),0,-0.35)
			var cloth := int(game.inventory.get("rough_fabric",0))
			var oil := int(game.night_flags.get("lamp_oil",0))
			_key(KEY_E)
			_key(KEY_E)
			if game.inventory.rough_fabric != cloth + 2 or game.night_flags.lamp_oil != oil + 1:
				return false
			game.player.reset_pose(Vector3(6,0.5,-2.1),-0.48,-0.65)
			_key(KEY_4)
			if not game.player.is_flashlight_active():
				return false
			_key(KEY_E)
			_key(KEY_4)
			_key(KEY_6)
			_key(KEY_7)
			if not game.player.heavy_load or game.player.is_flashlight_active() or game.equipped_tool != "none":
				return false
			hud._biome_buttons["coastal_lighthouse"].pressed.emit()
			if game.current_biome_id != "lakeside" or not hud._biome_buttons["lakeside"].text.begins_with("✓"):
				return false
			if not game.round_trip(output.path_join("held.json")):
				return false
			game.player.reset_pose(Vector3(6,0.7,-2),0,-0.08)
			game.player.set_physics_process(true)
			for i in 48:
				await physics_frame
			_key(KEY_E)
			if game.commission.phase() != "dropped" or not game.round_trip(output.path_join("dropped.json")):
				return false
			game.player.reset_pose(game.player.global_position,0,-1.38)
			_key(KEY_E)
			if not game.player.heavy_load:
				return false
			game.player.reset_pose(game.player.global_position,0,-0.08)
			Input.action_press("move_forward")
			for i in 100:
				await physics_frame
				if game.player.global_position.z <= -4:
					break
			Input.action_release("move_forward")
			if game.player.global_position.z > -4:
				return false
			game.player.reset_pose(Vector3(6,0,-4),0,-0.08)
			game.player.set_physics_process(false)
			return true
		"m3_walk":
			game.player.reset_pose(Vector3(6,0,-4),0,-0.08)
			game.player.set_physics_process(true)
			Input.action_press("move_forward")
			for i in 900:
				await physics_frame
				if game.player.global_position.z <= -47:
					break
			Input.action_release("move_forward")
			print("Pier walk ", game.player.global_position, " speed ", game.player.velocity.z)
			game.player.set_physics_process(false)
			if game.player.global_position.z > -47 or not is_equal_approx(game.player.velocity.z, -3.12) or not game.player.is_on_floor():
				return false
			game.player.reset_pose(Vector3(6,0,-41),0,-0.12)
			return true
		"m3_mount":
			_key(KEY_E)
			_key(KEY_E)
			if game.commission.phase() != "installed" or game.player.heavy_load or game.fishing.is_fishing:
				return false
			if not game.round_trip(output.path_join("installed.json")):
				return false
			_key(KEY_4)
			if not game.player.is_flashlight_active():
				return false
			_key(KEY_4)
			return true
		"m3_shed_trash":
			game.player.reset_pose(Vector3(6, 0, 0), 0, -0.35)
			await physics_frame
			_key(KEY_E)
			await process_frame
			if not game.commission.active():
				return false
			var props = game.commission.shed_props
			var first_item: Dictionary = props.items[0]
			var bag_pos: Vector3 = (first_item["node"] as Node3D).global_position + Vector3(0, 0.25, 0)
			_face_world_point(game.player, bag_pos, Vector3(4.95, 0, -48.15))
			await physics_frame
			await process_frame
			if game._get_current_interact_target().get("kind") != "trash_prop_shed":
				print("shed trash not aimed: ", game._get_current_interact_target())
				return false
			_key(KEY_E)
			await process_frame
			if not props.is_carrying():
				return false
			var bin_pos: Vector3 = props.get_bin_world_pos() + Vector3(0, 0.55, 0)
			_face_world_point(game.player, bin_pos, Vector3(6.75, 0, -46.35))
			await physics_frame
			var binned_before := props.get_binned_indices().size()
			for attempt in range(5):
				if props.get_binned_indices().size() > binned_before:
					break
				if not props.is_carrying():
					return false
				_mouse_button(true)
				_mouse_button(false)
				for i in range(90):
					await physics_frame
					if props.get_binned_indices().size() > binned_before:
						break
				if props.get_binned_indices().size() > binned_before:
					break
				_face_world_point(game.player, bin_pos, Vector3(7.1, 0, -45.9))
				await physics_frame
			if props.get_binned_indices().size() != binned_before + 1:
				return false
			if not game.round_trip(output.path_join("shed_trash.json")):
				return false
			game.player.reset_pose(Vector3(0, Cabin.FLOOR_Y, 0), 0, -0.1)
			await process_frame
			await process_frame
			if game.commission.shed_props.get_remaining_count() != 5 or game.props_carry.get_remaining_count() != 7:
				return false
			game.player.reset_pose(Vector3(6, 0, -45.2), 0, -0.28)
			return not game.commission.task_done("clear_all")
		"m3_shed_clean":
			var cleaning = game.commission.shed_cleaning
			_key(KEY_6)
			await process_frame
			if game.equipped_tool != "mop":
				return false
			for i in range(cleaning.spots.size()):
				var spot: Dictionary = cleaning.spots[i]
				if str(spot["state"]) == "done":
					continue
				var center: Vector3 = cleaning.to_global(spot["local_pos"])
				var toward_center := (Vector3(6, 0, -47) - Vector3(center.x, 0, center.z))
				if toward_center.length() < 0.05:
					toward_center = Vector3(0, 0, 1)
				var feet := Vector3(center.x, 0, center.z) + toward_center.normalized() * 1.55
				_face_world_point(game.player, center, feet)
				await physics_frame
				await process_frame
				_mouse_button(true)
				var start_cleaned: int = cleaning.cleaned_count
				for f in range(150):
					await physics_frame
					if cleaning.cleaned_count > start_cleaned:
						break
				_mouse_button(false)
				await process_frame
			for f in range(120):
				await physics_frame
				if cleaning.get_ratio() >= 1.0:
					break
			if cleaning.get_ratio() < 0.9 or not game.commission.task_done("clean_floor"):
				print("shed clean ratio ", cleaning.get_ratio())
				return false
			if not game.round_trip(output.path_join("shed_clean.json")):
				return false
			game.player.reset_pose(Vector3(6, 0, -45.2), 0, -0.28)
			return true
		"m3_shed_repair_paint":
			var shed_repairs = game.commission.shed_repairs
			var shed_paint = game.commission.shed_paint
			_key(KEY_7)
			await process_frame
			if game.equipped_tool != "hammer":
				return false
			for spot_value: Variant in shed_repairs.spots:
				var spot: Dictionary = spot_value
				var guard := 0
				while int(spot.step) < spot.fixed.size() and guard < 8:
					guard += 1
					var mount: Node3D = spot["mount"]
					var front := mount.global_basis.z
					front.y = 0.0
					var feet := mount.global_position + front.normalized() * 1.45
					feet.y = 0.0
					_face_world_point(game.player, mount.global_position, feet)
					await physics_frame
					await process_frame
					game._update_shed_renovation(0.4, true)
					_mouse_button(true)
					_mouse_button(false)
					game.player._update_held_tool_anim(0.17)
					game.player._update_held_tool_anim(0.22)
					await process_frame
					await process_frame
			if not shed_repairs.all_done() or not game.commission.task_done("seal_all"):
				print("shed repairs not done: ", shed_repairs.get_steps())
				return false
			_key(KEY_8)
			await process_frame
			if game.equipped_tool != "roller" or shed_paint.shade != "warm_gray":
				return false
			for i in range(shed_paint.strips.size()):
				var strip: Dictionary = shed_paint.strips[i]
				if str(strip.color) == shed_paint.shade:
					continue
				var base: Node3D = strip["base"]
				var center: Vector3 = base.global_position + Vector3(0, 1.4, 0)
				var front := base.global_basis.z
				front.y = 0.0
				var feet := center + front.normalized() * 1.6
				feet.y = 0.0
				_face_world_point(game.player, center, feet)
				await physics_frame
				await process_frame
				_mouse_button(true)
				var strip_done := false
				for f in range(240):
					await physics_frame
					if str(shed_paint.strips[i].color) == shed_paint.shade:
						strip_done = true
						break
				_mouse_button(false)
				await process_frame
				if not strip_done:
					print("shed paint strip stuck: ", i)
					return false
			if not shed_paint.all_painted() or not game.commission.task_done("paint_wall"):
				return false
			if str(game.commission.shed_snapshot().wall_color) != "warm_gray":
				return false
			if not game.round_trip(output.path_join("shed_paint.json")):
				return false
			if game.props_carry.get_remaining_count() != 7 or game.cleaning_decal.cleaned_count != 0 or not game.paint.finished.is_empty():
				return false
			for home_spot: Variant in game.repairs.spots:
				if int(home_spot.step) != 0:
					return false
			for i in range(10):
				game.player._update_held_tool_anim(0.1)
			game.player.reset_pose(Vector3(6, 0, -45.2), 0.3, -0.22)
			return true
		"m3_power_missing":
			game.player.reset_pose(Vector3(6, 0, 0), 0, -0.35)
			await physics_frame
			_key(KEY_E)
			await process_frame
			if not game.commission.active():
				return false
			_face_world_point(game.player, game.commission.POWER_BOX, Vector3(4.75, 0, -47.75))
			await physics_frame
			await process_frame
			if game.commission.powered() or game._get_current_interact_target().get("kind") != "commission":
				print("power box not prompted before battery: ", game._get_current_interact_target())
				return false
			_key(KEY_E)
			await process_frame
			if game.commission.powered() or game.commission.task_done("power_on"):
				return false
			if game.horizon_lights.has("lakeside_laogu_shed"):
				return false
			_face_world_point(game.player, game.commission.POWER_BOX, Vector3(4.75, 0, -47.75))
			return true
		"m3_power_install":
			game.player.reset_pose(Vector3(6, 0.5, -2.1), -0.48, -0.65)
			await physics_frame
			_key(KEY_E)
			if game.commission.phase() != "held":
				return false
			game.player.reset_pose(Vector3(6, 0, -47), 0, -0.46)
			await physics_frame
			_key(KEY_E)
			if game.commission.phase() != "installed":
				return false
			_face_world_point(game.player, game.commission.POWER_BOX, Vector3(5.4, 0, -47.8))
			await physics_frame
			await process_frame
			if game._get_current_interact_target().get("kind") != "commission":
				print("power box not prompted after install: ", game._get_current_interact_target())
				return false
			_key(KEY_E)
			await process_frame
			await process_frame
			if not game.commission.powered() or not game.commission.task_done("power_on"):
				return false
			if not game.horizon_lights.has("lakeside_laogu_shed") or not game.horizon_beacon.is_lit("lakeside_laogu_shed"):
				return false
			if not game.commission.shed_lamp_light.visible or game.condition.breaker_on:
				return false
			if not game.round_trip(output.path_join("shed_power.json")):
				return false
			if not game.commission.powered() or not game.horizon_beacon.is_lit("lakeside_laogu_shed"):
				return false
			game.player.reset_pose(Vector3(6, 0, -45.0), 0.12, -0.06)
			return true
		"m3_home_beacon":
			for i in range(45):
				await physics_frame
			if game.time_weather.get_night_factor() < 0.6:
				print("night factor too low: ", game.time_weather.get_night_factor())
				return false
			var shore_feet := Vector3(3.2, game.terrain.get_height_at(3.2, -5.2), -5.2)
			_face_world_point(game.player, Vector3(6, 1.75, -47), shore_feet)
			await physics_frame
			await process_frame
			await process_frame
			if not game.horizon_beacon.visible or not game.horizon_beacon.is_lit("lakeside_laogu_shed"):
				return false
			if not game.horizon_beacon.is_proxy_visible("lakeside_laogu_shed"):
				return false
			if not game.round_trip(output.path_join("home_beacon.json")):
				return false
			var saved_home: Variant = JSON.parse_string(FileAccess.get_file_as_string(output.path_join("home_beacon.json")))
			return saved_home is Dictionary and (saved_home as Dictionary).get("horizon_lights", []).has("lakeside_laogu_shed") \
				and game.horizon_beacon.is_lit("lakeside_laogu_shed")
		"m3_deliver_incomplete":
			game.commission.folder = output.path_join("photos")
			game.player.reset_pose(Vector3(6, 0, 0), 0, -0.35)
			await physics_frame
			_key(KEY_E)
			await process_frame
			if not game.commission.active():
				return false
			# Capture ruined before photo, then complete renovation + battery + power.
			await game.commission.capture_before()
			for i in range(game.commission.shed_props.items.size()):
				game.commission.shed_props._finish_binned(i)
			var all_grime: Array = []
			for i in range(game.commission.shed_cleaning.spots.size()):
				all_grime.append(i)
			game.commission.shed_cleaning.apply_saved_cleaned(all_grime)
			game.commissions_state["comm_01_laogu"]["shed"]["grime"] = all_grime
			for spot_v: Variant in game.commission.shed_repairs.spots:
				var sp: Dictionary = spot_v
				sp.step = sp.fixed.size()
				game.commission.record_repair(str(sp.id), int(sp.step))
			game.commission.shed_repairs.apply_saved_steps(game.commission.shed_repairs.get_steps())
			var warm_colors: Array = []
			for i in range(game.commission.shed_paint.strips.size()):
				warm_colors.append("warm_gray")
			game.commission.shed_paint.apply_saved_colors(warm_colors)
			game.commissions_state["comm_01_laogu"]["shed"]["paint"] = warm_colors
			game.commissions_state["comm_01_laogu"]["shed"]["wall_color"] = "warm_gray"
			game.commissions_state["comm_01_laogu"]["phase"] = "installed"
			game.commissions_state["comm_01_laogu"]["install_battery"] = true
			game.commissions_state["comm_01_laogu"]["shed"]["power_on"] = true
			game.commission.bind(game.commissions_state)
			game._on_shed_powered_on()
			# Place 1 of 3 checklist items via real input on supply box.
			_face_world_point(game.player, game.commission.SUPPLY_BOX, Vector3(5.3, 0, -45.6))
			await physics_frame
			await process_frame
			if game._get_current_interact_target().get("kind") != "commission_supply":
				print("supply box not prompted: ", game._get_current_interact_target())
				return false
			_key(KEY_E)
			await process_frame
			if not game.placement.is_active:
				return false
			_face_world_point(game.player, Vector3(4.5, 0.0, -48.2), Vector3(5.8, 0, -46.2))
			await physics_frame
			game.placement.update_preview()
			_mouse_button(true)
			_mouse_button(false)
			await process_frame
			if not game.commission.is_item_placed("warm_lamp_01") or game.commission.task_done("place_required"):
				return false
			# Aim at shed_board and press E with 2 items still missing.
			_face_world_point(game.player, game.commission.shed_board, Vector3(6.2, 0, -47.2))
			await physics_frame
			await process_frame
			if game._get_current_interact_target().get("kind") != "commission_deliver":
				return false
			_key(KEY_E)
			await process_frame
			if game.commission.delivered():
				return false
			_face_world_point(game.player, game.commission.shed_board, Vector3(6.2, 0, -47.2))
			return true
		"m3_deliver_furnished":
			# Place bed_simple via supply box, chair_wood via Tab catalog selection.
			_face_world_point(game.player, game.commission.SUPPLY_BOX, Vector3(5.3, 0, -45.6))
			await physics_frame
			await process_frame
			_key(KEY_E)
			await process_frame
			_face_world_point(game.player, Vector3(7.2, 0.0, -47.2), Vector3(5.4, 0, -45.8))
			await physics_frame
			game.placement.update_preview()
			_mouse_button(true)
			_mouse_button(false)
			await process_frame
			if not game.commission.is_item_placed("bed_simple"):
				return false
			game._on_catalog_item_selected("cat_rocking_chair")
			await process_frame
			_face_world_point(game.player, Vector3(4.8, 0.0, -46.8), Vector3(6.2, 0, -45.2))
			await physics_frame
			game.placement.update_preview()
			_mouse_button(true)
			_mouse_button(false)
			await process_frame
			if not game.commission.task_done("place_required") or not game.placed_items.is_empty():
				return false
			game.player.reset_pose(Vector3(6, 0, -44.9), 0, -0.18)
			return true
		"m3_deliver_done":
			_face_world_point(game.player, game.commission.shed_board, Vector3(6.2, 0, -47.2))
			await physics_frame
			await process_frame
			_key(KEY_E)
			for i in range(6):
				await process_frame
			if not game.commission.delivered():
				print("commission did not deliver")
				return false
			if game.radio_channel_id != "laogu_done":
				print("walkie talkie did not start: ", game.radio_channel_id)
				return false
			if game.commission.last_pair.is_empty() or not FileAccess.file_exists(game.commission.last_pair + "_before.png") or not FileAccess.file_exists(game.commission.last_pair + "_after.png"):
				print("before/after photos missing: ", game.commission.last_pair)
				return false
			if int(game.tool_tiers.get("mop", 0)) < 2 or not game.active_buffs.has("lakeside_porch_efficiency"):
				return false
			if not game.round_trip(output.path_join("shed_delivered.json")):
				return false
			if not game.commission.delivered() or not game.placed_items.is_empty():
				return false
			game._play_walkie_talkie("laogu_done")
			game.player.reset_pose(Vector3(6, 0, -44.9), 0, -0.14)
			return true
		"m4_laogu_inhabited":
			game.commission.folder = output.path_join("photos")
			game.time_weather.day_count = 1
			game.player.reset_pose(Vector3(6, 0, 0), 0, -0.35)
			await physics_frame
			_key(KEY_E)
			await process_frame
			if not game.commission.active():
				return false
			await game.commission.capture_before()
			for i in range(game.commission.shed_props.items.size()):
				game.commission.shed_props._finish_binned(i)
			var grime_m4: Array = []
			for i in range(game.commission.shed_cleaning.spots.size()):
				grime_m4.append(i)
			game.commission.shed_cleaning.apply_saved_cleaned(grime_m4)
			game.commissions_state["comm_01_laogu"]["shed"]["grime"] = grime_m4
			for spot_v: Variant in game.commission.shed_repairs.spots:
				var sp: Dictionary = spot_v
				sp.step = sp.fixed.size()
				game.commission.record_repair(str(sp.id), int(sp.step))
			game.commission.shed_repairs.apply_saved_steps(game.commission.shed_repairs.get_steps())
			var warm_m4: Array = []
			for i in range(game.commission.shed_paint.strips.size()):
				warm_m4.append("warm_gray")
			game.commissions_state["comm_01_laogu"]["shed"]["paint"] = warm_m4
			game.commissions_state["comm_01_laogu"]["shed"]["wall_color"] = "warm_gray"
			game.commissions_state["comm_01_laogu"]["phase"] = "installed"
			game.commissions_state["comm_01_laogu"]["install_battery"] = true
			game.commissions_state["comm_01_laogu"]["shed"]["power_on"] = true
			game.commissions_state["comm_01_laogu"]["shed"]["placed"] = {
				"warm_lamp_01": {"instanceId": "shed_warm_lamp_01", "commissionItem": "warm_lamp_01", "catalogId": "cat_floor_lamp", "position": [4.5, 0.0, -48.2], "rotationY": 0.0, "dyeId": "", "lightTag": "warm_yellow"},
				"bed_simple": {"instanceId": "shed_bed_simple", "commissionItem": "bed_simple", "catalogId": "cat_pine_bed", "position": [7.2, 0.0, -47.2], "rotationY": 0.0, "dyeId": "", "lightTag": ""},
				"chair_wood": {"instanceId": "shed_chair_wood", "commissionItem": "chair_wood", "catalogId": "cat_rocking_chair", "position": [4.8, 0.0, -46.8], "rotationY": 0.0, "dyeId": "", "lightTag": ""},
			}
			game.commission.bind(game.commissions_state)
			game._on_shed_powered_on()
			_face_world_point(game.player, game.commission.shed_board, Vector3(6.2, 0, -47.2))
			await physics_frame
			await process_frame
			_key(KEY_E)
			for i in range(6):
				await process_frame
			if not game.commission.inhabited() or not game.commission.shed_inhabited_group.visible:
				return false
			game._stop_radio()
			game.player.reset_pose(Vector3(6.0, 0.0, -44.75), 0.0, -0.10)
			return true
		"m4_home_beacon_buff":
			if not game.round_trip(output.path_join("m4_inhabited.json")):
				return false
			game.condition.breaker_on = true
			game.time_weather.time_of_day = 0.92
			game.time_weather.day_count = 1
			game.day_cycle.sync_state(0.92, 1)
			game._update_light_network(20.0, true)
			game.player.reset_pose(Vector3(3.2, game.terrain.get_height_at(3.2, -5.2), -5.2), 0.0, 0.0)
			await process_frame
			return game.commission.inhabited() and game.horizon_beacon.is_lit("lakeside_laogu_shed") and game.light_network.porch_efficiency_active and game.light_network.get_status_text().contains("门廊灯省油")
		"m4_morning_radio":
			if not game.day_cycle.sleep_until_morning(game.time_weather):
				return false
			game.player.reset_pose(Vector3(0.0, Cabin.FLOOR_Y, 1.2), 0.0, -0.02)
			await process_frame
			var settled := game.light_network.get_last_settlement()
			return game.radio_channel_id == "laogu_living" and bool(game.night_flags.get("laogu_living_played", false)) and bool(settled.get("porchEfficiency", false)) and str(settled.get("text", "")).contains("门廊省油减耗")
		"m4_cat_sniff_shed":
			game.visitor_system.set_cat_adopted(true)
			game.journal_stats["catAdopted"] = true
			game.journal_stats["catFinds"] = []
			game.visitor_system.sync_discovered_finds([])
			game.visitor_system.set_context("lakeside", true)
			game.time_weather.time_of_day = 0.48
			game.day_cycle.sync_state(0.48, 0)
			game.player.reset_pose(Vector3(6.15, 0.0, -47.25), -0.84, -0.42)
			for _i in 35:
				game.visitor_system.update_system(0.1, game._elapsed + _i * 0.1, 0, 0.0, game.player.global_position, false, false, false)
			await process_frame
			await process_frame
			var target := game._get_current_interact_target()
			return game.visitor_system.is_cat_sniffing() and target.get("kind") == "cat_hidden_find" and str(target.get("find", {}).get("id", "")) == "cat_find_laogu_note"
		"m4_cat_find_radio":
			_key(KEY_E)
			await process_frame
			var finds: Array = game.journal_stats.get("catFinds", [])
			return finds.has("cat_find_laogu_note") and game.radio_channel_id == "laogu_secret_note" and not game.visitor_system.is_cat_sniffing()
		"m4_cat_warn_door":
			game._stop_radio()
			game.hud._process(10.0)
			game.time_weather.time_of_day = 0.92
			game.day_cycle.sync_state(0.92, 0)
			game.condition.breaker_on = true
			game.cabin.breaker_on = true
			game.cabin.door_open = false
			game.cabin.door_bolted = false
			game.night_flags.clear()
			game.night_director.sync_flags(game.night_flags)
			game.player.reset_pose(Vector3(0.45, Cabin.FLOOR_Y, -0.85), 2.68, -0.26)
			game._update_light_network(0.0, false)
			game.night_director.update_tick(8.5, game._build_night_director_ctx())
			game.visitor_system.update_system(0.08, game._elapsed + 1.0, 0, 0.95, game.player.global_position, true, false, true)
			await process_frame
			return game.night_director.get_pending_event_id() == "knock_01" and game.night_director.get_active_event_id().is_empty() and game.visitor_system.is_night_warning_active() and game.visitor_system.get_night_warning_direction() == "door"
		"m4_cat_warn_window":
			game.time_weather.day_count = 1
			game.day_cycle.sync_state(0.92, 1)
			game.night_flags["knock_01_done"] = true
			game.night_director.sync_flags(game.night_flags)
			game.player.reset_pose(Vector3(-0.85, Cabin.FLOOR_Y, 0.55), -0.78, -0.22)
			game.night_director.debug_start_warning("window_stare", 1)
			game.visitor_system.update_system(0.08, game._elapsed + 2.0, 1, 0.95, game.player.global_position, true, false, true)
			await process_frame
			return game.night_director.get_pending_event_id() == "window_stare" and game.visitor_system.is_night_warning_active() and game.visitor_system.get_night_warning_direction() == "window"
		"m4_night_scratch_roof":
			game.time_weather.time_of_day = 0.92
			game.time_weather.day_count = 1
			game.day_cycle.sync_state(0.92, 1)
			game.condition.breaker_on = true
			game.cabin.breaker_on = true
			game.cabin.door_open = false
			game.night_flags = {"knock_01_done": true}
			game.night_director.sync_flags(game.night_flags)
			game._update_light_network(0.0, false)
			game.player.reset_pose(Vector3(0.85, Cabin.FLOOR_Y, 0.45), 1.45, 0.12)
			game.night_director.debug_start_event("scratch_roof", 1)
			game.night_director.update_tick(3.5, game._build_night_director_ctx())
			await process_frame
			var dust_node: Node3D = game.cabin.get_node_or_null("NightRoofDust")
			return game.night_director.get_active_event_id() == "scratch_roof" and dust_node != null and dust_node.visible
		"m4_night_radio_static":
			game.night_physical_action.emit("lights_on")
			game.player.reset_pose(Vector3(1.15, Cabin.FLOOR_Y, 0.85), -1.88, -0.48)
			game.night_director.debug_start_event("radio_static", 1)
			game.night_director.update_tick(0.4, game._build_night_director_ctx())
			await process_frame
			await process_frame
			var rnode: Node3D = game.cabin.get_node_or_null("NightCabinRadio")
			return game.night_director.get_active_event_id() == "radio_static" and rnode != null and rnode.visible and game._get_current_interact_target().get("kind") == "night_radio_static"
		"m4_night_radio_off":
			_key(KEY_E)
			await process_frame
			return game.night_director.get_active_event_id().is_empty() and bool(game.night_flags.get("radio_static_muted", false)) and not game.hud.is_radio_open
		"m4_night_morning":
			game._on_night_ended(1)
			await process_frame
			return game.hud._night_note.visible and game.hud._night_note.text.contains("屋顶") and game.hud._night_note.text.contains("收音机")
		"door_open", "door_close":
			var opening := action == "door_open"
			if game.cabin.door_open == opening or game._get_current_interact_target().get("kind") != "door":
				return false
			_key(KEY_E)
			await create_timer(0.75).timeout
			var angle: float = absf(game.cabin._door_pivot.rotation.y)
			return game.cabin.door_open == opening and game.cabin._door_collider.disabled == opening and (angle > 1.5 if opening else angle < 0.05)
		"cabin_frame", "cabin_shell", "cabin_glazed":
			var stage: int = ["cabin_frame", "cabin_shell", "cabin_glazed"].find(action)
			game.cabin.set_stage(stage)
			return game.cabin.stage == stage
		"cabin_extensions":
			for id: String in ["lakeside_deck", "sunroom", "yard_fence"]:
				game.cabin.set_expansion_built(id, true)
				if not game.cabin.is_expansion_built(id):
					return false
			return true
		"winter_room":
			var was_visible := hud.visible
			hud.visible = true
			_key(KEY_TAB)
			await process_frame
			await process_frame
			var button := _find_button("一键布置")
			if not button:
				return false
			_press_button(button)
			await process_frame
			hud.visible = was_visible
			return not hud.is_wish_open and game.placed_items.size() == 10
		"furnish":
			for spec: Array in [
				["cozy_sofa", 0.0, -1.15, 0.0], ["floor_lamp", -1.24, -1.26, 0.0],
				["potted_plant", 1.25, -1.2, 0.0], ["tea_table", 0.0, -0.14, 0.0],
				["woven_rug", 0.0, -0.18, 0.0], ["rocking_chair", 1.55, 0.05, -1.0],
				["bookshelf", -2.5, -0.6, PI / 2], ["pine_bed", 2.48, -0.85, 0.0],
			]:
				var id: String = "cat_" + spec[0]
				var item := {"instanceId": id, "blueprint": CraftCatalog.get_by_id(id),
					"rotationY": spec[3], "position": [spec[1], Cabin.FLOOR_Y + (0.03 if spec[0] == "tea_table" else 0.0), spec[2]]}
				game.placed_items.append(item)
				game.placement.spawn_placed_item(item)
			return true
		"furnish_v033":
			if not await _exercise("furnish"):
				return false
			for spec: Array in [
				["linen_curtains", -3.1, Cabin.FLOOR_Y, 0.42, PI / 2],
				["standing_mirror", -2.7, Cabin.FLOOR_Y, 1.95, PI / 2 - 0.35],
			]:
				var id: String = "cat_" + spec[0]
				var item := {"instanceId": id + "_v033", "blueprint": CraftCatalog.get_by_id(id),
					"rotationY": spec[4], "position": [spec[1], spec[2], spec[3]]}
				game.placed_items.append(item)
				game.placement.spawn_placed_item(item)
			return true
		"hearth_sit":
			game.visitor_system.set_cat_adopted(true)
			game._evening_summary_shown_day = game.time_weather.get_day_count()
			for id: String in ["cat_stone_fireplace", "cat_rocking_chair"]:
				var item := {"instanceId": id, "blueprint": CraftCatalog.get_by_id(id),
					"rotationY": PI if id == "cat_rocking_chair" else 0.0,
					"position": [0.0, Cabin.FLOOR_Y, -1.8 if id == "cat_stone_fireplace" else 1.0]}
				game.placed_items.append(item)
				game.placement.spawn_placed_item(item)
			await physics_frame
			await physics_frame
			_key(KEY_E)
			if not game.player.is_resting:
				print("Chair target ", game._get_current_interact_target().get("kind"))
				return false
			for frame in range(90):
				game.player._physics_process(1.0 / 60.0)
				if frame % 2 == 1:
					await physics_frame
					await physics_frame
			await create_timer(0.1).timeout
			var cat := game.visitor_system
			print("HEARTH ", cat._cat_root.position, " ", cat._hearth_end)
			return game.player.is_resting and game.player.camera.global_basis.z.z > 0.85 \
				and cat._cat_resting and cat._hearth_end.is_finite() \
				and cat._cat_root.position.distance_to(cat._hearth_end) < 0.08
		"hearth_leave":
			_key(KEY_E)
			return not game.player.is_resting and game._rocker == null
		"settings":
			hud.set_start_overlay_visible(true)
			return hud._start_overlay.visible
		"play":
			return game.app_phase == "playing" and not hud._start_overlay.visible
		"help":
			_key(KEY_F1)
			return hud.is_help_open
		"inventory":
			_key(KEY_B)
			return hud.is_backpack_open
		"catalog":
			_key(KEY_TAB)
			return hud.is_wish_open
		"v3_intro_prologue":
			game._on_onboarding_completed(JourneyProfile.create_default_profile())
			await process_frame
			await process_frame
			return game._v3_intro_active and hud.is_intro_active and not game._phone_incoming and game.phone_messages.is_empty()
		"v3_play":
			var saved_pos := game.player.global_position
			var saved_rot := game.player.rotation.y
			var saved_pitch := game.player._pitch
			if not game.v3_lifestyle:
				game._on_onboarding_completed(JourneyProfile.create_default_profile())
				game._finish_v3_intro()
			game.player.reset_pose(saved_pos, saved_rot, saved_pitch)
			game._process(0.05)
			await process_frame
			await process_frame
			return game.v3_lifestyle and not game._v3_intro_active and not game.scavenge.visible and not game.mailbox.visible
		"phone":
			hud.set_start_overlay_visible(false)
			game.v3_lifestyle = true
			game._phone_send_sms("老顾", "刚给你打电话没接上。见你家灯亮了，我栈桥对岸那间棚屋想找你翻新，工钱一千二起，要求发到你电脑平台上了。")
			game._play_walkie_talkie("v3_laogu_offer")
			if not game._phone_incoming:
				return false
			game._toggle_phone()
			return game.hud.is_phone_open
		"call_dialog":
			hud.set_start_overlay_visible(false)
			game.v3_lifestyle = true
			game._play_walkie_talkie("v3_laogu_offer")
			if not game._phone_incoming:
				return false
			game._phone_answer_call()
			return game._phone_call_active and game.hud.is_call_dialog_open and not game.hud.is_phone_open
		"computer":
			hud.set_start_overlay_visible(false)
			game.v3_lifestyle = true
			game.night_flags["laogu_commission_offered"] = true
			game._sit_at_computer()
			return game.computer_ui.is_open and game.player.is_resting
		"computer_commissions":
			hud.set_start_overlay_visible(false)
			game.v3_lifestyle = true
			game.night_flags["laogu_commission_offered"] = true
			game._sit_at_computer()
			if not game.computer_ui.is_open:
				return false
			game.computer_ui._show_page("commissions")
			await process_frame
			return game.computer_ui.is_open and game.computer_ui._current_page == "commissions"
		"catalog_lighting":
			_key(KEY_TAB)
			if not hud.is_wish_open:
				return false
			hud._select_catalog_tab("lighting")
			await process_frame
			await process_frame
			return hud._active_catalog_tab == "lighting"
		"breaker_missing":
			_key(KEY_E)
			game._update_interaction_prompt()
			return not game.condition.breaker_on and game.condition.hint().contains("缺保险丝")
		"breaker_power":
			_key(KEY_7)
			for spot in game.repairs.spots:
				var mount: Node3D = spot.mount
				var feet := mount.global_position + mount.global_basis.z * 1.6
				feet.y = game.cabin.global_position.y + Cabin.FLOOR_Y
				var aim := (mount.global_position - feet - Vector3.UP * PlayerController.EYE_HEIGHT).normalized()
				game.player.reset_pose(feet, atan2(-aim.x, -aim.z), asin(aim.y))
				for i in range(spot.fixed.size()):
					game._update_renovation(0.36, true)
					var click := InputEventMouseButton.new()
					click.button_index = MOUSE_BUTTON_LEFT
					click.pressed = true
					game._input(click)
					click.pressed = false
					game._input(click)
					game.player._update_held_tool_anim(0.38)
			game.player.reset_pose(Vector3(2.08, Cabin.FLOOR_Y, 1.25), PI, -0.18)
			_key(KEY_E)
			game._update_interaction_prompt()
			return game.condition.breaker_on and game.condition.stage == game.condition.Stage.RUIN
		"m2_room_furnish":
			for spec: Array in [["cat_pine_bed", 1.6, -0.8, 0.0], ["cat_floor_lamp", -1.5, -1.2, 0.0]]:
				var item := {"instanceId": "m2_" + str(spec[0]), "blueprint": CraftCatalog.get_by_id(str(spec[0])),
					"rotationY": float(spec[3]), "position": [float(spec[1]), Cabin.FLOOR_Y, float(spec[2])]}
				game.placed_items.append(item)
				game.placement.spawn_placed_item(item)
			return game.placed_items.size() == 2
		"m2_manual_furnish":
			var room0 := game.cabin.global_position
			var curtain := {"instanceId": "m2_curtains", "blueprint": CraftCatalog.get_by_id("cat_linen_curtains"),
				"rotationY": 0.0, "position": [room0.x, room0.y + Cabin.FLOOR_Y, room0.z - 2.42]}
			var lamp0 := {"instanceId": "m2_manual_lamp", "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"),
				"rotationY": 0.0, "position": [room0.x - 1.3, room0.y + Cabin.FLOOR_Y, room0.z - 1.5]}
			game.placed_items.append(curtain)
			game.placed_items.append(lamp0)
			game.placement.spawn_placed_item(curtain)
			game.placement.spawn_placed_item(lamp0)
			await process_frame
			await process_frame
			return game.placed_items.size() == 2 and game.get_night_physical_state().get("has_shield_furniture", false)
		"m2_lamp_off", "m2_lamp_on":
			var want_on := action == "m2_lamp_on"
			for item_v: Variant in game.placed_items:
				if item_v is Dictionary and str((item_v as Dictionary).get("instanceId", "")) == "m2_manual_lamp":
					(item_v as Dictionary)["isLit"] = want_on
					game.placement.set_placed_light("m2_manual_lamp", want_on)
			game._update_light_network(0.0, false)
			await process_frame
			return (game.light_network.indoor_tier == "none") if not want_on else (game.light_network.indoor_tier != "none")
		"m2_curtains_closed":
			for item_v: Variant in game.placed_items:
				if item_v is Dictionary and str((item_v as Dictionary).get("instanceId", "")) == "m2_curtains":
					(item_v as Dictionary)["shieldClosed"] = true
					game.placement.set_placed_shield("m2_curtains", true)
			game._persist_state()
			await process_frame
			var cnode := game.placement.get_placed_node("m2_curtains")
			return game.get_night_physical_state().get("curtains_shielded", false) and cnode != null and cnode.get_node_or_null("ShieldPanels") != null and (cnode.get_node("ShieldPanels") as Node3D).visible
		"m2_night_furnish":
			var nroom := game.cabin.global_position
			var ncurtain := {"instanceId": "m2_night_curtains", "blueprint": CraftCatalog.get_by_id("cat_linen_curtains"),
				"rotationY": 0.0, "position": [nroom.x, nroom.y + Cabin.FLOOR_Y, nroom.z - 2.42]}
			var nlamp := {"instanceId": "m2_night_lamp", "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"),
				"rotationY": 0.0, "position": [nroom.x - 1.3, nroom.y + Cabin.FLOOR_Y, nroom.z - 1.5]}
			game.placed_items.append(ncurtain)
			game.placed_items.append(nlamp)
			game.placement.spawn_placed_item(ncurtain)
			game.placement.spawn_placed_item(nlamp)
			game.cabin.set_door_open(false)
			game.cabin.set_door_bolted(false)
			await process_frame
			await process_frame
			return game.placed_items.size() == 2 and game.night_director != null
		"m2_night_knock":
			if game.night_director.get_active_event_id() != "knock_01":
				game.night_director.debug_start_event("knock_01", 0)
			# Advance to the first handle-wiggle pulse peak for the still frame.
			game.cabin.update_cabin(0.016, 1.0, 1.0, true, game.time_weather.weather, game.time_weather.time_of_day)
			game.night_director.update_tick(0.06, game._build_night_director_ctx())
			game.cabin.update_cabin(0.0, game._elapsed, 1.0, true, game.time_weather.weather, game.time_weather.time_of_day)
			await RenderingServer.frame_post_draw
			return game.night_director.get_active_event_id() == "knock_01"
		"m2_night_knock_bolt":
			if game.night_director.get_active_event_id() != "knock_01":
				game.night_director.debug_start_event("knock_01", 0)
			game.night_director.update_tick(0.05, game._build_night_director_ctx())
			game.cabin.set_door_bolted(true)
			game.night_physical_action.emit("door_bolt")
			game.night_director.update_tick(0.05, game._build_night_director_ctx())
			await process_frame
			var paper: Node3D = game.cabin.get_node_or_null("NightPaperStrip")
			return game.night_director.get_active_event_id().is_empty() \
				and game.night_flags.get("note_under_door", false) \
				and paper != null and paper.visible
		"m2_night_window":
			if game.night_director.get_active_event_id() != "window_stare":
				game.night_director.debug_start_event("window_stare", 0)
			game.night_director.update_tick(6.0, game._build_night_director_ctx())
			game.cabin.update_cabin(0.016, 1.0, 1.0, true, game.time_weather.weather, game.time_weather.time_of_day)
			await RenderingServer.frame_post_draw
			var figure: Node3D = game.cabin.get_node_or_null("NightWindowFigure")
			return game.night_director.get_active_event_id() == "window_stare" and figure != null and figure.visible
		"m2_night_window_curtain":
			if game.night_director.get_active_event_id() != "window_stare":
				game.night_director.debug_start_event("window_stare", 0)
				game.night_director.update_tick(6.0, game._build_night_director_ctx())
			for item_v: Variant in game.placed_items:
				if item_v is Dictionary and str((item_v as Dictionary).get("instanceId", "")) == "m2_night_curtains":
					(item_v as Dictionary)["shieldClosed"] = true
					game.placement.set_placed_shield("m2_night_curtains", true)
			game.night_director.update_tick(0.05, game._build_night_director_ctx())
			game.night_physical_action.emit("curtain_draw")
			game.night_director.update_tick(1.6, game._build_night_director_ctx())
			await process_frame
			var figure2: Node3D = game.cabin.get_node_or_null("NightWindowFigure")
			return game.night_director.get_active_event_id().is_empty() \
				and game.night_flags.get("stare_blocked", false) \
				and figure2 != null and not figure2.visible
		"m2_night_morning":
			if game.night_director.get_active_event_id() != "knock_01":
				game.night_director.debug_start_event("knock_01", 0)
			game.night_director.update_tick(0.05, game._build_night_director_ctx())
			game.cabin.set_door_bolted(true)
			game.night_physical_action.emit("door_bolt")
			game._on_night_ended(0)
			await process_frame
			await process_frame
			return game.hud._night_note.text.contains("湿纸条")
		"m2_bolt_door":
			game.cabin.set_door_open(false)
			game.cabin.set_door_bolted(true)
			for i in range(24):
				await process_frame
			return game.cabin.door_bolted and game.cabin._door_bolt_bar != null and game.cabin._door_bolt_bar.position.x > 0.9
		"breaker_photo":
			# Visual fixture only. test_save exercises each throw and mop stroke via input.
			for i in range(game.props_carry.items.size()):
				game.props_carry._finish_binned(i)
			game.cleaning_decal.debug_mark_progress(1.0)
			await process_frame
			game.condition.folder = output.path_join("photos")
			game.player.reset_pose(Vector3(2.08, Cabin.FLOOR_Y, 1.25), PI, -0.18)
			_key(KEY_E)
			await RenderingServer.frame_post_draw
			await process_frame
			game.player.reset_pose(Vector3(2.7, Cabin.FLOOR_Y, 1.98), 0.94, -0.23)
			return not game.condition.last_pair.is_empty() and game.cabin._warm_light.light_energy > 2.0
		"repair_ready", "repair_step", "repair_done", "paint_ready", "paint_step", "paint_done":
			var repair := action.begins_with("repair")
			if action.ends_with("ready"):
				_key(KEY_7 if repair else KEY_8)
			var target := game._aim_renovation()
			if target.is_empty():
				return false
			game.player.set_equipped_tool(game.equipped_tool)
			for i in range(12):
				game.player._update_held_tool_anim(0.04)
			if not action.ends_with("ready"):
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				for i in range(2 if action == "repair_done" else 1):
					game._update_renovation(0.36, true)
					click.pressed = true
					game._input(click)
					if repair:
						game.player._update_held_tool_anim(0.17)
						if action == "repair_done":
							game.player._update_held_tool_anim(0.22)
					else:
						game._update_renovation(0.32, true)
						game.player._update_held_tool_anim(0.04)
					click.pressed = false
					game._input(click)
			game._update_interaction_prompt()
			match action:
				"repair_step": return target.step == 1
				"repair_done": return target.step == 3
				"paint_step": return target.progress > 0
				"paint_done": return target.color == game.paint.shade
			return true
		"mop_last_five":
			# Late-cleaning visual fixture: only a handful of spots remain, showing glints and the guide hint.
			if not game.props_carry.items.is_empty():
				for i in range(game.props_carry.items.size()):
					game.props_carry._finish_binned(i)
			var keep: Array[int] = []
			for i in range(game.cleaning_decal.spots.size()):
				if str(game.cleaning_decal.spots[i]["kind"]) == "quad" and keep.size() < 2:
					keep.append(i)
			for i in range(game.cleaning_decal.spots.size()):
				if keep.size() >= 5:
					break
				if not (i in keep) and str(game.cleaning_decal.spots[i]["kind"]) == "decal":
					keep.append(i)
			game.cleaning_decal.debug_leave_only(keep)
			game._refresh_condition()
			game._on_select_tool("mop")
			game.player.set_equipped_tool("mop")
			for i in range(6):
				game.player._update_held_tool_anim(0.05)
			game._update_guide_hint()
			game._update_interaction_prompt()
			return game.cleaning_decal.count_remaining() == 5 and game.equipped_tool == "mop"
		"mop_equip":
			game._on_select_tool("mop")
			game.player.set_equipped_tool("mop")
			game.player._mop_scrubbing = true
			for i in range(8):
				game.player._update_held_tool_anim(0.05)
			return game.equipped_tool == "mop" and game.player._tool_models.has("mop")
		"mop_scrub_demo":
			var origin := game.player.camera.global_position
			var forward := -game.player.camera.global_basis.z
			var scrub_res: Dictionary = game.cleaning_decal.scrub_ray(origin, forward, 0.3, true)
			if not bool(scrub_res.get("hit", false)):
				return false
			game.cleaning_decal.debug_partial_dissolve(0.35)
			game.player.set_mop_scrubbing(true)
			hud.set_prompt("左键按住", "按住左键擦洗，已清理 %d%%（%d/%d）" % [int(round(game.cleaning_decal.get_ratio() * 100.0)), game.cleaning_decal.cleaned_count, game.cleaning_decal.total])
			hud.set_clean_meter("清洁度 %d%%" % int(round(game.cleaning_decal.get_ratio() * 100.0)), 0.55)
			return true
		"mop_clean_demo":
			game.cleaning_decal.debug_partial_dissolve(0.0)
			game.cleaning_decal.debug_mark_progress(0.9)
			if not game.cleaning_decal.chain_done:
				game.cleaning_decal.trigger_chain_if_needed()
			for i in range(70):
				game.cleaning_decal.update_cleaning(1.0 / 60.0)
			if game.cleaning_decal.cleaned_count != game.cleaning_decal.total:
				return false
			game._on_grime_all_cleaned()
			hud.set_prompt("✓", "屋内污渍已全部清理干净（%d / %d）" % [game.cleaning_decal.cleaned_count, game.cleaning_decal.total])
			hud.set_clean_meter("清洁度 100%", 1.0)
			return true
		"trash_grab_demo":
			var origin := game.player.camera.global_position
			var forward := -game.player.camera.global_basis.z
			var idx: int = game.props_carry.find_aimed_trash(origin, forward)
			if idx < 0:
				return false
			if not game.props_carry.grab_trash(idx):
				return false
			game._update_interaction_prompt()
			return true
		"trash_aim_out", "trash_miss":
			if not game.props_carry.is_carrying():
				return false
			if action == "trash_miss":
				var item: Dictionary = game.props_carry.items[game.props_carry.carried_index]
				game.props_carry.throw_carried(Vector3.ZERO)
				for i in range(120):
					game.props_carry.update_props(1.0 / 60.0)
				print("CHECK missed throw ", item.state, " at ", item.local_pos)
				if item.state != "carried" or not game.props_carry.is_carrying():
					return false
			game._update_interaction_prompt()
			return true
		"trash_throw_demo":
			if not game.props_carry.is_carrying():
				if not await _exercise("trash_grab_demo"):
					return false
			var carried_idx: int = game.props_carry.carried_index
			var material: String = str(game.props_carry.items[carried_idx]["material"])
			var before_mat: int = int(game.inventory.get(material, 0))
			var remaining_before: int = game.props_carry.get_remaining_count()
			# Stand inside the doorway and lob toward the outdoor scrap bin.
			game.player.reset_pose(game.cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.02, 1.6), -2.443, -0.35)
			await physics_frame
			game.props_carry.throw_carried(Vector3.ZERO)
			hud.set_clean_meter("", 0.0)
			for i in range(240):
				game.props_carry.update_props(1.0 / 60.0)
			game.player.reset_pose(game.cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.02, 1.6), -2.28, -0.22)
			await physics_frame
			var after_mat: int = int(game.inventory.get(material, 0))
			return remaining_before > 0 and game.props_carry.get_remaining_count() == remaining_before - 1 and after_mat >= before_mat
		"trash_pick_throw":
			var origin := game.player.camera.global_position
			var forward := -game.player.camera.global_basis.z
			var idx: int = game.props_carry.find_aimed_trash(origin, forward)
			if idx < 0:
				return false
			if not game.props_carry.grab_trash(idx):
				return false
			game.props_carry.throw_carried(Vector3.ZERO)
			return true
		"open", "close", "up", "down":
			var target := "penthouse_elevator" if action == "down" else "door"
			var point := game.cabin.get_penthouse_elevator_world_pos() if action == "down" else game.cabin.get_door_world_pos()
			game.player.reset_pose(point + Vector3(0, -0.85, 1.2))
			if game._get_current_interact_target().get("kind") != target:
				return false
			var previous := game.cabin.door_open
			_key(KEY_E)
			if action in ["up", "down"]:
				return game.cabin.is_in_penthouse(game.player.global_position) == (action == "up")
			return previous != game.cabin.door_open and game.cabin.door_open == (action == "open") and game.cabin._door_collider.disabled == game.cabin.door_open
		"place":
			var count := game.placed_items.size()
			hud.catalog_item_selected.emit("cat_floor_lamp")
			if not game.placement.is_active:
				return false
			await physics_frame
			game.placement.update_preview()
			return game.placement.confirm() and game.placed_items.size() == count + 1
		"preview_valid":
			game.placement.cancel(false)
			game._start_furniture_placement(CraftCatalog.get_by_id("cat_cozy_sofa"))
			game.placement.rotate_fine_left()
			await physics_frame
			game.placement.update_preview()
			return game.placement.is_active and game.placement.is_valid_position() and game.placement.get_preview_rotation_degrees() == 15
		"preview_invalid_wall":
			game.placement.cancel(false)
			game._start_furniture_placement(CraftCatalog.get_by_id("cat_cozy_sofa"))
			await physics_frame
			game.placement.update_preview()
			return game.placement.is_active and not game.placement.is_valid_position() and game.placement._preview_node.visible
		"preview_invalid_overlap":
			game.placement.cancel(false)
			game.placement.clear_all_placed()
			game.placed_items.clear()
			game._start_furniture_placement(CraftCatalog.get_by_id("cat_floor_lamp"))
			await physics_frame
			game.placement.update_preview()
			if not game.placement.confirm():
				return false
			await physics_frame
			await physics_frame
			game._start_furniture_placement(CraftCatalog.get_by_id("cat_tea_table"))
			await physics_frame
			game.placement.update_preview()
			return game.placement.is_active and not game.placement.is_valid_position() and game.placement.get_invalid_reason() == "与已有家具重叠"
		"flower_wish":
			return await _select_flower(0)
		"flower_find":
			return game._get_current_interact_target().get("kind") == "wildflower"
		"flower_pick":
			_key(KEY_E)
			return not game._flower_sample().is_empty() and not game.scavenge.wildflowers.visible
		"flower_box", "flower_vase":
			if action == "flower_vase" and not await _select_flower(1):
				return false
			var pos := game.player.global_position
			if action == "flower_vase":
				var table := {"blueprint": CraftCatalog.get_by_id("cat_dining_table"), "instanceId": "test_table",
					"position": [1.25, Cabin.FLOOR_Y, 0.625], "rotationY": 0.0}
				game.placed_items.append(table)
				game.placement.spawn_placed_item(table)
				await physics_frame
			var count := game.placed_items.size()
			game.player.reset_pose(game.cabin.get_workbench_world_pos_for(pos))
			if game._get_current_interact_target().get("kind") != "workbench":
				return false
			_key(KEY_E)
			game.player.reset_pose(pos, 0, -0.85)
			await physics_frame
			game.placement.update_preview()
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			game._input(click)
			if game.placed_items.size() != count + 1:
				return false
			if action == "flower_vase":
				game.player.reset_pose(Vector3(1.25, 0.45, 2.1), 0.0, -0.46)
			var placed: Dictionary = game.placed_items.back()
			return placed.blueprint.flowerMemory.weather == "clear" and (action != "flower_vase" or placed.position[1] > 1.0)
		"flower_evening":
			game._try_show_evening_summary(game.time_weather.day_count, true, 1.0)
			return hud._night_note.visible and hud._night_note.text.contains("松林倒木堆")
		"flower_mail":
			_key(KEY_ENTER)
			game.player.is_pointer_locked = true
			_key(KEY_E)
			return hud.is_mailbox_open and hud._mailbox_body_lbl.text.contains("松林倒木堆")
		"flower_art":
			_press_button(hud._mailbox_claim_btn)
			await process_frame
			game.player.is_pointer_locked = true
			if hud.is_mailbox_open or not await _select_flower(2):
				return false
			await physics_frame
			game.placement.update_preview()
			var button := InputEventJoypadButton.new()
			button.button_index = JOY_BUTTON_X
			button.pressed = true
			game._input(button)
			return game.placed_items.back().blueprint.get("catalogId") == CraftCatalog.PRESSED_FLOWER
		"flower_note":
			if game._get_current_interact_target().get("kind") != "furniture":
				return false
			_key(KEY_E)
			return game.time_weather.weather == "rain" and hud._toast_label.text.contains("晴朗") and hud._toast_label.text.contains("松林倒木堆")
		"plant_box":
			hud.catalog_item_selected.emit("cat_rooftop_planter")
			await physics_frame
			game.placement.update_preview()
			return game.placement.confirm()
		"water_box":
			var item: Dictionary = game.placed_items.back()
			var next := (int(item.get("growthStage", 0)) + 1) % 4
			_key(KEY_E)
			await process_frame
			var box := game.placement.get_placed_node(item.instanceId)
			return item.get("growthStage") == next and box.has_node("PlantGrowth") == (next > 0)
		"surface_apply":
			game._on_surface_style_selected("wall", "sage_green")
			game._on_surface_style_selected("floor", "parquet")
			return game.cabin.wall_surface_style == "sage_green" and game.cabin.floor_surface_style == "parquet"
		"surface_tab":
			_key(KEY_TAB)
			if not hud.is_wish_open:
				return false
			hud._select_catalog_tab("surface")
			return hud._active_catalog_tab == "surface"
		"dye_place":
			var count := game.placed_items.size()
			hud.catalog_item_selected.emit("cat_cozy_sofa")
			if not game.placement.is_active:
				return false
			for i in range(4):
				game.placement.cycle_dye()
			await physics_frame
			game.placement.update_preview()
			return game.placement.confirm() and game.placed_items.size() == count + 1 and str(game.placed_items.back().get("dyeId", "")) == "navy"
		"mywishes":
			var wish := CraftCatalog.get_by_id("cat_vinyl_player")
			wish["id"] = "wish_sofa_" + str(Time.get_ticks_msec())
			var code := CraftApi.encode_blueprint_code(wish)
			var decoded := CraftApi.decode_blueprint_code(code)
			if decoded.is_empty() or str(decoded.get("name", "")) != str(wish.get("name", "")):
				return false
			game._remember_my_wish(wish)
			_key(KEY_TAB)
			if not hud.is_wish_open:
				return false
			hud._select_catalog_tab("mywishes")
			return hud._active_catalog_tab == "mywishes" and not game.my_wishes.is_empty()
		"gather":
			var inventory := game.inventory.duplicate()
			for node: Dictionary in game.scavenge.nodes:
				var point: Vector3 = node["position"]
				game.player.reset_pose(point + Vector3(0, 0, 2.1), 0.0, -0.35)
				if game._get_current_interact_target().get("kind") != "scavenge":
					continue
				for hit in range(10):
					_key(KEY_E)
					if game.inventory != inventory:
						return true
		"firstday_collapse":
			if not hud._firstday_user_collapsed:
				_key(KEY_F3)
			return hud._firstday_user_collapsed and not hud._firstday_panel.visible
		"firstday_expand":
			if hud._firstday_user_collapsed:
				_key(KEY_F3)
			return not hud._firstday_user_collapsed and hud._firstday_panel.visible
		"tutorial_pick_wish":
			_key(KEY_TAB)
			return hud.is_wish_open and game.tutorial_active and game.tutorial_step == 1 and hud._firstday_panel.visible
		"tutorial_pick":
			if not await _exercise("tutorial_pick_wish"):
				return false
			hud.catalog_item_selected.emit("cat_floor_lamp")
			return game.tutorial_active and game.tutorial_step == 2 and game.placement.is_active and not hud.is_wish_open and hud._firstday_panel.visible
		"tutorial_complete":
			if game.tutorial_active and game.tutorial_step == 0:
				_key(KEY_TAB)
				if not hud.is_wish_open or game.tutorial_step != 1:
					return false
			if game.tutorial_active and game.tutorial_step == 1:
				hud.catalog_item_selected.emit("cat_floor_lamp")
				if not game.tutorial_active or game.tutorial_step != 2 or not game.placement.is_active:
					return false
			if not game.tutorial_active or game.tutorial_step != 2:
				return false
			if not game.placement.is_active:
				hud.catalog_item_selected.emit("cat_floor_lamp")
				if not game.placement.is_active:
					return false
			await physics_frame
			game.placement.update_preview()
			if not game.placement.confirm() or game.tutorial_step != 3:
				return false
			game._on_rest_state_changed(true, "歇息")
			var settled := game.tutorial_done and not game.tutorial_active and not hud._firstday_panel.visible
			game._on_rest_state_changed(false, "")
			return settled
		"comfort_reduced":
			game._on_comfort_changed({"motion": "reduced", "sensitivity": 1.5, "invertY": true, "showHands": false})
			return game.player.motion_comfort == "reduced" and is_equal_approx(game.player.look_sensitivity_scale, 1.5) and game.player.invert_y and game.player.show_tools == false and hud._comfort_motion == "reduced" and is_equal_approx(hud._comfort_sensitivity, 1.5) and hud._comfort_invert_y and hud._comfort_motion_buttons["reduced"].text.begins_with("✓") and hud._comfort_hands_btn.text.contains("隐藏") and not game.player._tool_pivot.visible
		"settings_reduced":
			if not await _exercise("comfort_reduced"):
				return false
			hud.set_start_overlay_visible(true)
			return hud._start_overlay.visible and is_equal_approx(hud._comfort_sensitivity_slider.value, 1.5) and hud._comfort_invert_btn.text.begins_with("✓")
		"comfort_reset":
			game._on_comfort_changed({"motion": "full", "sensitivity": 1.0, "invertY": false})
			hud.set_start_overlay_visible(false)
			return game.player.motion_comfort == "full" and not game.player.invert_y and game.player.show_tools
		"swing_demo": return true
		"tool_axe", "tool_pickaxe", "tool_crowbar", "tool_flashlight":
			var tid := action.trim_prefix("tool_")
			game._on_select_tool(tid)
			game.player.set_equipped_tool(tid)
			for i in range(8):
				game.player._update_held_tool_anim(0.06)
			return game.equipped_tool == tid and game.player._tool_pivot.visible and game.player._tool_models[tid].is_visible_in_tree() and not game.player._grip.has_node("FpArm")
		"tool_none":
			game._on_select_tool("none")
			game.player.set_equipped_tool("none")
			game.player._update_held_tool_anim(0.016)
			return game.equipped_tool == "none" and game.player._tool_pivot.visible and game.player._tool_models.values().all(func(m): return not m.visible)
		"tool_arc":
			game._on_select_tool("axe")
			game.player.set_equipped_tool("axe")
			game.player.set_physics_process(false)
			game.player.trigger_tool_swing()
			game.player._update_held_tool_anim(0.31)
			return is_equal_approx(game.player._stroke_time, 0.31) and game.player._tool_models.axe.visible
		"tool_hide":
			game._on_comfort_changed({"motion": "full", "sensitivity": 1.0, "invertY": false, "showHands": false})
			return not game.player.show_tools and not game.player._tool_pivot.visible
		"tool_restore":
			game._on_comfort_changed({"motion": "full", "sensitivity": 1.0, "invertY": false, "showHands": true})
			game.player._update_held_tool_anim(0.5)
			game.player.set_physics_process(false)
			game.player._update_held_tool_anim(0.016)
			return game.player.show_tools and game.player._tool_pivot.visible
		"cat_pet":
			var vs := game.visitor_system
			vs.set_cat_adopted(true)
			vs.pet_cat()
			vs._cat_pet_timer = 1.2
			return vs.is_cat_petting()
		"onboarding":
			game._on_new_journey_clicked()
			return game.app_phase == "onboarding" and hud.is_onboarding_open and hud._onb_questions.size() == 2 and hud._onb_questions[0].key == "biome" and hud._onb_questions[1].key == "weather" and hud._onb_skip_btn.visible and hud._onb_answers.biome == "lakeside" and hud._onb_answers.weather == "rain" and hud._onb_answers.house_style == "classic_log"
		"onboarding_weather":
			if not await _exercise("onboarding"):
				return false
			_press_button(hud._onb_next_btn)
			await process_frame
			await process_frame
			var snow_btn := _find_button("飘雪")
			if snow_btn == null:
				return false
			_press_button(snow_btn)
			await process_frame
			await process_frame
			return hud._onb_step == 1 and str(hud._onb_answers.weather) == "snow" and game.time_weather.weather == "snow" and hud._onb_next_btn.text.contains("开始游戏")
		"onboarding_start":
			if not await _exercise("onboarding_weather"):
				return false
			_press_button(hud._onb_next_btn)
			await process_frame
			await process_frame
			if game._v3_intro_active:
				game._finish_v3_intro()
				await process_frame
			print("CHECK entry ", game.app_phase, " ", game.time_weather.weather, " ", game.cabin.stage, " ", hud._quest_title.text, " starter=", hud._starter_dot_active)
			return game.app_phase == "playing" and not hud.is_onboarding_open and game.game_mode == "story" and game.journey_profile.house_style == "classic_log" and game.journey_profile.biome == "lakeside" and game.time_weather.weather == "snow" \
				and game._guiding_renovation() and game.equipped_tool == "none" and game.cabin.stage == 2 and not game.tutorial_active \
				and not game._starter_active and not hud._starter_dot_active and hud._quest_title.text == "推门看看新家"
		"starter_ready":
			return game._starter_active and hud._starter_dot_active and hud._guide_dot_lbl.text == "E" and not hud._firstday_panel.visible \
				and game.tutorial_active and game.tutorial_step == 0 and game._starter_recommended_items().size() == 3
		"starter_hint_line":
			for i in range(130):
				hud._process(1.0 / 30.0)
			hud._tick_guide_dot(0.0)
			return hud._firstday_line_shown and hud._firstday_line_alpha > 0.8 and not hud._firstday_panel.visible and hud._firstday_line_lbl.text.contains("第一日手记")
		"starter_pick":
			if not game._starter_active or not hud._starter_dot_active:
				return false
			_key(KEY_TAB)
			if not hud.is_wish_open:
				return false
			await process_frame
			await process_frame
			hud.catalog_item_selected.emit("cat_tea_table")
			await physics_frame
			await physics_frame
			return game.placement.is_active and not hud._starter_dot_active and game._starter_free_item and game.tutorial_step == 1 and not hud.is_wish_open
		"starter_place":
			if not await _exercise("starter_pick"):
				return false
			game.player.reset_pose(Vector3(0, 0.45, 1.3), 0, -85.0 / 100.0)
			await physics_frame
			await physics_frame
			game.placement.update_preview()
			var before_inv := game.inventory.duplicate(true)
			var confirmed := game.placement.confirm()
			await process_frame
			var no_decrease := true
			for mat_id in before_inv:
				if int(game.inventory.get(mat_id, 0)) < int(before_inv[mat_id]):
					no_decrease = false
			return confirmed and game.placed_items.size() == 1 and no_decrease and str(game.placed_items.back().blueprint.catalogId) == "cat_tea_table" and not game._starter_free_item and game.tutorial_step == 1 and hud._firstday_active
		"starter_skip":
			# After the free starter item, catalog picks follow the normal story rules.
			if game._starter_active or game.placement.is_active:
				return false
			_key(KEY_TAB)
			await process_frame
			if not hud.is_wish_open:
				return false
			hud.catalog_item_selected.emit("cat_floor_lamp")
			await process_frame
			await process_frame
			return str(game.active_wish.get("catalogId", "")) == "cat_floor_lamp" and not game.placement.is_active and not game._starter_active and not hud.is_wish_open
		"house_gate":
			_key(KEY_TAB)
			await process_frame
			await process_frame
			if not hud.is_wish_open:
				return false
			hud._select_catalog_tab("houses")
			await process_frame
			await process_frame
			var cards := hud._catalog_grid.get_children()
			var unlocked_style_buttons := 0
			for card in cards:
				var buttons := card.find_children("*", "Button", true, false)
				if buttons.is_empty():
					continue
				var txt := str(buttons.back().text)
				if txt.contains("选定建造房屋") or txt.contains("改造此风格") or txt.contains("✓ 当前已建"):
					unlocked_style_buttons += 1
			game._on_house_style_selected("nordic_glass")
			var ok := cards.size() > 1 and unlocked_style_buttons == 1 and hud._toast_label.text.contains("第一章") and game.active_house_style_wish == ""
			hud._wish_scroll.scroll_vertical = 100000
			await process_frame
			await process_frame
			return ok
	return false

func _valid_shots(shots: Array) -> bool:
	var names := {}
	var pattern := RegEx.create_from_string("^[a-zA-Z0-9_-]{1,80}$")
	for shot in shots:
		if not shot is Dictionary or not shot.get("name") is String:
			return false
		var key := str(shot.name).to_lower()
		if pattern.search(key) == null or names.has(key):
			return false
		names[key] = true
	return not names.is_empty()

func _merge_scenario(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_error("Scenario not found: " + path)
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot read scenario: " + path)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		push_error("Scenario must be a JSON object: " + path)
		return false
	var data: Dictionary = parsed
	for key in data:
		config[key] = data[key]
	return true

func run_capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path() or DisplayServer.get_name() == "headless":
		push_error("Use a graphical renderer and pass -- <absolute output directory>")
		quit(2)
		return
	output = args[0]
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Provide a new output directory: " + output)
		quit(2)
		return

	var scenario_path := ""
	var show_hud := false
	var quality_override := ""
	var i := 1
	while i < args.size():
		if args[i] == "--fixed":
			fixed = true
		elif args[i] == "--samples" and i + 1 < args.size():
			i += 1
			samples = int(args[i])
		elif args[i] == "--hold" and i + 1 < args.size():
			i += 1
			hold_frames = int(args[i])
		elif args[i] == "--hud":
			show_hud = true
		elif args[i] == "--scenario" and i + 1 < args.size():
			scenario_path = args[i + 1]
			i += 1
		elif args[i] == "--quality" and i + 1 < args.size():
			quality_override = args[i + 1]
			i += 1
		i += 1

	if scenario_path.is_empty():
		scenario_path = get_script().resource_path.get_base_dir().path_join("scenarios/default.json")
	if not _merge_scenario(scenario_path):
		quit(2)
		return
	if show_hud:
		config["hud"] = true
	if not quality_override.is_empty():
		config["graphicsQuality"] = quality_override

	var shots: Array = config.get("shots", [])
	if not _valid_shots(shots):
		push_error("Invalid or duplicate shot names: " + scenario_path)
		quit(2)
		return

	if fixed:
		seed(93284)
	game = CaptureGame.new()
	game.m5_slice = bool(config.get("m5Slice", false))
	game.save_override = {
		"journeyProfile": {"biome": config.get("biome", "rainy_rooftop"),
			"renovating": bool(config.get("renovating", not shots.is_empty() and shots[0].get("action", "") in ["breaker_missing", "repair_ready", "mop_last_five"])),
			"house_style": config.get("houseStyle", "nyc_penthouse"),
			"weather": config.get("weather", "clear"), "mode": config.get("gameMode", "free_build")},
		"biomeId": str(config.get("biome", "rainy_rooftop")),
		"houseStyle": str(config.get("houseStyle", "nyc_penthouse")),
		"cabinStage": int(config.get("cabinStage", 2)),
		"weather": str(config.get("weather", "clear")),
		"timeOfDay": float(config.get("timeOfDay", 0.5)),
		"gameMode": str(config.get("gameMode", "free_build")),
		"graphicsQuality": str(config.get("graphicsQuality", "balanced")),
		"tutorialDone": not bool(config.get("tutorial", false)),
		"tutorialActive": bool(config.get("tutorial", false)),
		"tutorialStep": int(config.get("tutorialStep", 0)),
		"starterActive": bool(config.get("starterActive", false)),
		"comfort": config.get("comfort", {}),
	}
	root.add_child(game)
	if bool(config.get("showcase", false)):
		game.enter_showcase_mode()
		game.player.set_pointer_locked(false)
	game.hud.visible = bool(config.get("hud", false))
	game.player.set_physics_process(false)
	# Desktop pointer motion can otherwise rotate the camera during fixed shots.
	if fixed:
		game.player.set_process_unhandled_input(false)
	game.player.camera.current = true

	var yaw := 0.0
	var pitch := 0.0
	var tod := game.time_weather.time_of_day
	var rain_override := -1.0
	for shot: Dictionary in shots:
		var label: String = shot["name"]
		if shot.has("biome") and str(shot["biome"]) != game.current_biome_id:
			game._apply_biome(str(shot["biome"]), false)
		if shot.has("houseStyle"):
			var style := str(shot["houseStyle"])
			if game.game_mode == "free_build":
				game._on_house_style_selected(style)
			else:
				game.cabin.set_house_style(style)
		if shot.has("biome") or shot.has("houseStyle"):
			game.journey_profile["biome"] = game.current_biome_id
			game.journey_profile["house_style"] = game.cabin.house_style
			game._sync_hud_journey_mode()
		if shot.has("quality") and quality_override.is_empty():
			game._apply_graphics_quality(str(shot["quality"]), false)
		if shot.has("hud") and not show_hud:
			game.hud.visible = bool(shot["hud"])
		tod = float(shot.get("time", tod))
		game.time_weather.time_of_day = tod
		game.locked_time = tod if fixed else -1.0
		if shot.has("weather"):
			game.time_weather.set_weather(str(shot["weather"]))
			rain_override = -1.0
		var rain := 1.0 if game.time_weather.weather == "heavy_rain" else (0.72 if game.time_weather.weather == "rain" else 0.0)
		rain_override = float(shot.get("rainIntensity", rain_override))
		game.time_weather._rain_intensity = rain if rain_override < 0.0 else rain_override
		yaw = float(shot.get("yaw", yaw))
		pitch = float(shot.get("pitch", pitch))
		var position := game.player.global_position
		if shot.has("pos"):
			var p: Array = shot["pos"]
			var px := float(p[0])
			var py := float(p[1])
			var pz := float(p[2])
			if bool(shot.get("ground", false)):
				py = game.terrain.get_height_at(px, pz) + py
			position = Vector3(px, py, pz)
		if shot.has("pos") or shot.has("yaw") or shot.has("pitch"):
			game.player.reset_pose(position, yaw, pitch)
		if fixed:
			game.harbor_vista._anim_time = 0.0
			if game.time_weather.weather == "heavy_rain":
				game.time_weather.trigger_lightning_now()
			var particle_id := 0
			for particles: GPUParticles3D in game.find_children("*", "GPUParticles3D", true, false):
				particle_id += 1
				particles.use_fixed_seed = true
				particles.seed = particle_id
				if particles.emitting:
					particles.restart(true)
		var action := str(shot.get("action", ""))
		if not action.is_empty():
			if not await _exercise(action):
				push_error("Interaction failed: " + action)
				quit(1)
				return
			if action.begins_with("pier_"):
				game.player.reset_pose(position, yaw, pitch)
			print("CHECK ", action)
		await capture(label)
		if failed:
			quit(1)
			return
		if action == "m3_mount":
			game.hud._biome_buttons["coastal_lighthouse"].pressed.emit()
			await process_frame
			if game.current_biome_id != "coastal_lighthouse" or game.commission.visible or not game.cabin.is_inside(game.player.global_position):
				push_error("Leaving pier via biome menu did not return player home")
				quit(1)
				return
			print("CHECK pier biome switch")
		if action == "hearth_leave":
			if not await _check_cold_hearth():
				push_error("Cold fireplace or Space exit failed")
				quit(1)
				return
			print("CHECK cold fireplace and Space exit")
		records.back()["action"] = action
		records.back()["target_time"] = tod
		match action:
			"help": game.hud.close_help()
			"catalog": game.hud.close_wish()
			"catalog_lighting": game.hud.close_wish()
			"mop_clean_demo": game.hud.set_clean_meter("", 0.0)
			"trash_grab_demo": game.hud.set_clean_meter("", 0.0)
			"trash_throw_demo": game.hud.set_clean_meter("", 0.0)
			"trash_pick_throw": game.hud.set_clean_meter("", 0.0)
			"onboarding": game.hud.close_onboarding()
			"onboarding_weather": game.hud.close_onboarding()
			"onboarding_start": game.hud.set_start_overlay_visible(false)
			"starter_hint_line": game.hud.set_first_day_user_collapsed(true)
			"starter_place": game.hud.set_start_overlay_visible(false)
			"house_gate": game.hud.close_wish()
			"inventory": game.hud.close_backpack()
			"v3_intro_prologue": game._finish_v3_intro()
			"phone": game.hud.close_phone()
			"call_dialog": game._phone_end_call()
			"computer": game.computer_ui.close()
			"computer_commissions": game.computer_ui.close()
			"surface_tab": game.hud.close_wish()
			"mywishes": game.hud.close_wish()
			"tutorial_pick": game.placement.cancel(true)
			"starter_pick": game.placement.cancel(true)
			"settings_reduced": game.hud.set_start_overlay_visible(false)

	var file := FileAccess.open(output.path_join("shots.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(records, "\t"))
	file.close()
	quit(1 if failed else 0)
