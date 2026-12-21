extends SceneTree

# M2 first-night human playtest. Standalone launcher only (Play-M2.cmd);
# never used by automated captures. Starts a fresh isolated save at dusk
# inside a glazed (stage 2) cabin with curtains + floor lamp already
# placed, then records when knock_01 / window_stare start and resolve
# and when the morning settlement fires. No shipped-game changes.
class NightTrial extends "res://scripts/main.gd":
	var started := -1
	var timing_path: String
	var times := {
		"first_sandbox_request_ms": null,
		"knock_started_ms": null, "knock_resolved_ms": null, "knock_trigger": null,
		"window_started_ms": null, "window_resolved_ms": null, "window_trigger": null,
		"morning_ms": null, "morning_night_day": null, "settlement_lines": [],
	}

	# Wall-clock intervals include stalls that the game simulation clamps away.
	var last_frame_us := 0
	var frame_count := 0
	var total_us := 0
	var worst_us := 0
	var slow_frames := 0

	# Both the pause menu and chapter completion can leave the story.
	# Keep the real story rules for this isolated first-night session.
	func _on_story_switch_to_decorate() -> void:
		if started >= 0 and times.first_sandbox_request_ms == null:
			times.first_sandbox_request_ms = _elapsed_ms()
			record()
		_on_story_keep_playing()
		hud.show_toast("请留在屋里过夜，天亮后试玩结束")

	func _process(delta: float) -> void:
		super(delta)
		var now := Time.get_ticks_usec()
		if started < 0 or app_phase != "playing" or not get_window().has_focus():
			last_frame_us = 0
			return
		if last_frame_us > 0:
			var elapsed := now - last_frame_us
			frame_count += 1
			total_us += elapsed
			worst_us = maxi(worst_us, elapsed)
			if elapsed > 33333:
				slow_frames += 1
		last_frame_us = now

	func _exit_tree() -> void:
		if started >= 0:
			record()

	func record() -> void:
		times["performance"] = {
			"quality": graphics_quality, "window_px": [get_window().size.x, get_window().size.y],
			"frames": frame_count, "over_33ms": slow_frames, "worst_ms": worst_us / 1000.0,
			"mean_fps": frame_count * 1000000.0 / maxi(total_us, 1),
		}
		var file := FileAccess.open(timing_path, FileAccess.WRITE)
		if file:
			file.store_line(JSON.stringify(times))
			file.close()
		else:
			push_error("Cannot write trial timing")

	func _elapsed_ms() -> int:
		return Time.get_ticks_msec() - started

	func _on_event_started(event_id: String) -> void:
		if started < 0:
			return
		if event_id == "knock_01" and times.knock_started_ms == null:
			times.knock_started_ms = _elapsed_ms()
			record()
		elif event_id == "window_stare" and times.window_started_ms == null:
			times.window_started_ms = _elapsed_ms()
			record()

	func _on_event_resolved(event_id: String, trigger: String, _result: Dictionary) -> void:
		if started < 0:
			return
		if event_id == "knock_01" and times.knock_resolved_ms == null:
			times.knock_resolved_ms = _elapsed_ms()
			times.knock_trigger = trigger
			record()
		elif event_id == "window_stare" and times.window_resolved_ms == null:
			times.window_resolved_ms = _elapsed_ms()
			times.window_trigger = trigger
			record()

	# Named _trial_* on purpose: main._on_night_ended owns the real morning
	# settlement (already connected in main._ready). Shadowing that name
	# without super() would silently swallow the settlement card.
	func _trial_on_night_ended(night_day: int) -> void:
		if started < 0 or times.morning_ms != null:
			return
		times.morning_ms = _elapsed_ms()
		times.morning_night_day = night_day
		var lines: Array[String] = []
		if night_director != null:
			lines = night_director.get_settlement_lines(night_day)
		var flat: Array = []
		for line: String in lines:
			flat.append(line)
		times.settlement_lines = flat
		record()


static func start_trial(parent: Window, folder: String) -> NightTrial:
	var game := NightTrial.new()
	game.legacy_m1_trial = true
	game._save_store = game.SaveStore.new(folder.path_join("trial.json"))
	game.timing_path = folder.path_join("timing.json")
	parent.add_child(game)
	if game.hud.is_onboarding_open:
		game.hud._onb_skip_btn.pressed.emit()
	game.player.reset_pose(game.cabin.global_position + Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.35), 0.0, -0.05)
	if not game._guiding_renovation() or not game.cabin.is_inside(game.player.global_position):
		push_error("Expected a fresh lakeside renovation")
		game.queue_free()
		return null
	# Delivery photos go to the trial folder, never the player's screenshots.
	game.condition.folder = folder.path_join("photos")
	# Stage the first night: glazed cabin, curtains + lamp placed, door shut.
	game.cabin.set_stage(2)
	if game.cabin.stage != 2:
		push_error("Expected glazed cabin stage 2")
		game.queue_free()
		return null
	var room := game.cabin.global_position
	var curtain := {"instanceId": "m2_trial_curtains", "blueprint": CraftCatalog.get_by_id("cat_linen_curtains"),
		"rotationY": 0.0, "position": [room.x, room.y + Cabin.FLOOR_Y, room.z - 2.42]}
	var lamp := {"instanceId": "m2_trial_lamp", "blueprint": CraftCatalog.get_by_id("cat_floor_lamp"),
		"rotationY": 0.0, "position": [room.x - 1.3, room.y + Cabin.FLOOR_Y, room.z - 1.5]}
	game.placed_items.append(curtain)
	game.placed_items.append(lamp)
	game.placement.spawn_placed_item(curtain)
	game.placement.spawn_placed_item(lamp)
	game.cabin.set_door_open(false)
	game.cabin.set_door_bolted(false)
	if game.night_director == null:
		push_error("Expected night_director")
		game.queue_free()
		return null
	game.night_director.event_started.connect(game._on_event_started)
	game.night_director.event_resolved.connect(game._on_event_resolved)
	game.day_cycle.night_ended.connect(game._trial_on_night_ended)
	# Dusk (0.75-0.875 of the 12-minute day): ~83 s of light left before night.
	game.time_weather.time_of_day = 0.76
	game._sync_day_cycle()
	game.started = Time.get_ticks_msec()
	game.record()
	return game


func _initialize() -> void:
	call_deferred("_launch")


func _launch() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--manual-night-trial" or not args[1].is_absolute_path():
		quit(2)
		return
	var game := start_trial(root, args[1])
	if game == null:
		quit(1)
		return
	if not game.player.touch_mode and DisplayServer.get_name() != "headless":
		game.player.pointer_lock_changed.connect(_manual_pointer)
		root.focus_exited.connect(_manual_pointer.bind(false))
		root.focus_entered.connect(func() -> void: _manual_pointer(game.player.is_pointer_locked))
		_manual_pointer(game.player.is_pointer_locked)


func _manual_pointer(locked: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if locked and root.has_focus() else Input.MOUSE_MODE_VISIBLE
