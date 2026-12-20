extends SceneTree

# M5 30-minute vertical-slice human playtest (Play-M5.cmd only; never used
# by automated captures). Starts a fresh isolated story save in the ruined
# lakeside cabin — the player then plays the whole slice blind: home
# renovation -> first night -> Laogu commission + battery carry -> shed
# delivery + Horizon Beacon -> second night. Records milestone timings
# plus every night event/warning/morning so the Go/No-Go questions in
# trial_m5.py can be scored from timing.json. No shipped-game changes.
class SliceTrial extends "res://scripts/main.gd":
	var started := -1
	var timing_path: String
	var times := {
		"first_sandbox_request_ms": null,
		"first_light_ms": null, "powered_ms": null,
		"events_started": [], "events_resolved": [], "warnings": [],
		"mornings": [], "morning_ms": null, "settlement_lines": [],
		"commission_accepted_ms": null, "battery_carried_ms": null,
		"battery_installed_ms": null, "shed_powered_ms": null,
		"delivered_ms": null, "beacon_lit_ms": null, "window_ms": null, "laogu_living_ms": null,
		"performance": {},
	}

	# Wall-clock intervals include stalls that the game simulation clamps away.
	var last_frame_us := 0
	var frame_count := 0
	var total_us := 0
	var worst_us := 0
	var slow_frames := 0

	# The pause menu and chapter completion can leave the story. Keep the
	# real story rules for this isolated slice session, exactly like M2.
	func _on_story_switch_to_decorate() -> void:
		if started >= 0 and times.first_sandbox_request_ms == null:
			times.first_sandbox_request_ms = _elapsed_ms()
			record()
		_on_story_keep_playing()
		hud.show_toast("试玩期间只能玩主线")

	func _refresh_condition() -> void:
		super()
		if started < 0:
			return
		var changed := false
		if condition.breaker_on and times.first_light_ms == null:
			times.first_light_ms = _elapsed_ms()
			changed = true
		if condition.stage >= HouseCondition.Stage.POWERED and times.powered_ms == null:
			times.powered_ms = _elapsed_ms()
			changed = true
		if changed:
			record()

	func _process(delta: float) -> void:
		super(delta)
		var now := Time.get_ticks_usec()
		if started < 0 or app_phase != "playing":
			last_frame_us = 0
			_poll_milestones()
			return
		if get_window().has_focus() and last_frame_us > 0:
			var elapsed := now - last_frame_us
			frame_count += 1
			total_us += elapsed
			worst_us = maxi(worst_us, elapsed)
			if elapsed > 33333:
				slow_frames += 1
		last_frame_us = now if get_window().has_focus() else 0
		_poll_milestones()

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

	func _mark(key: String) -> void:
		if times.get(key) == null:
			times[key] = _elapsed_ms()
			record()

	# Slice milestones polled from public commission/save state so the
	# trial stays correct however the player orders the work.
	func _poll_milestones() -> void:
		if started < 0:
			return
		if commission != null:
			if commission.accepted():
				_mark("commission_accepted_ms")
			var ph := commission.phase()
			if ph == "held":
				_mark("battery_carried_ms")
			elif ph == "installed":
				_mark("battery_installed_ms")
			if commission.powered():
				_mark("shed_powered_ms")
			if commission.delivered():
				_mark("delivered_ms")
		if not horizon_lights.is_empty():
			_mark("beacon_lit_ms")
		if _slice_seen_light:
			_mark("window_ms")
		if bool(night_flags.get("laogu_living_played", false)):
			_mark("laogu_living_ms")

	func _on_event_warning(event_id: String, direction: String) -> void:
		if started < 0:
			return
		var list: Array = times.warnings
		list.append({"id": event_id, "direction": direction, "ms": _elapsed_ms()})
		times.warnings = list
		record()

	func _on_event_started(event_id: String) -> void:
		if started < 0:
			return
		var list: Array = times.events_started
		list.append({"id": event_id, "ms": _elapsed_ms()})
		times.events_started = list
		record()

	func _on_event_resolved(event_id: String, trigger: String, _result: Dictionary) -> void:
		if started < 0:
			return
		var list: Array = times.events_resolved
		list.append({"id": event_id, "trigger": trigger, "ms": _elapsed_ms()})
		times.events_resolved = list
		record()

	# Named _trial_* on purpose: main._on_night_ended owns the real morning
	# settlement (already connected in main._ready). Shadowing that name
	# without super() would silently swallow the settlement card.
	func _trial_on_night_ended(night_day: int) -> void:
		if started < 0:
			return
		var lines: Array[String] = []
		if night_director != null:
			lines = night_director.get_settlement_lines(night_day)
		var flat: Array = []
		for line: String in lines:
			flat.append(line)
		var mornings: Array = times.mornings
		mornings.append({"night_day": night_day, "ms": _elapsed_ms(), "lines": flat})
		times.mornings = mornings
		if times.morning_ms == null:
			times.morning_ms = _elapsed_ms()
			times.settlement_lines = flat
		record()


static func start_trial(parent: Window, folder: String) -> SliceTrial:
	var game := SliceTrial.new()
	game.m5_slice = true
	game._save_store = game.SaveStore.new(folder.path_join("trial.json"))
	game.timing_path = folder.path_join("timing.json")
	parent.add_child(game)
	if game.hud.is_onboarding_open:
		game.hud._onb_skip_btn.pressed.emit()
	if not game._guiding_renovation() or not game.cabin.is_inside(game.player.global_position):
		push_error("Expected a fresh lakeside renovation")
		game.queue_free()
		return null
	# Delivery photos go to the trial folder, never the player's screenshots.
	game.condition.folder = folder.path_join("photos")
	if game.night_director == null:
		push_error("Expected night_director")
		game.queue_free()
		return null
	game.night_director.event_warning.connect(game._on_event_warning)
	game.night_director.event_started.connect(game._on_event_started)
	game.night_director.event_resolved.connect(game._on_event_resolved)
	game.day_cycle.night_ended.connect(game._trial_on_night_ended)
	game.started = Time.get_ticks_msec()
	game.record()
	return game


func _initialize() -> void:
	call_deferred("_launch")


func _launch() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--manual-slice-trial" or not args[1].is_absolute_path():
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
