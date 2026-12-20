extends SceneTree

# v3.0 minimal playable loop launcher (Play-V3.cmd only; never used by
# automated captures). Runs with an isolated save and v3_lifestyle = true:
# night horror & survival timers frozen, cash commission payout, furniture
# shop unlocked, in-game Before/After delivery modal, and Horizon Beacon.
class V3Trial extends "res://scripts/main.gd":
	var started := -1
	var timing_path: String
	var times := {
		"first_light_ms": null,
		"powered_ms": null,
		"commission_accepted_ms": null,
		"battery_carried_ms": null,
		"battery_installed_ms": null,
		"shed_powered_ms": null,
		"beacon_lit_ms": null,
		"delivered_ms": null,
		"first_home_purchase_ms": null,
		"window_ms": null,
		"funds": 0,
		"home_bought_count": 0,
		"performance": {},
	}

	var last_frame_us := 0
	var frame_count := 0
	var total_us := 0
	var worst_us := 0
	var slow_frames := 0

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
		times["funds"] = funds
		times["home_bought_count"] = _v3_home_bought
		times["performance"] = {
			"quality": graphics_quality,
			"window_px": [get_window().size.x, get_window().size.y],
			"frames": frame_count,
			"over_33ms": slow_frames,
			"worst_ms": worst_us / 1000.0,
			"mean_fps": frame_count * 1000000.0 / maxi(total_us, 1),
		}
		var file := FileAccess.open(timing_path, FileAccess.WRITE)
		if file:
			file.store_line(JSON.stringify(times))
			file.close()
		else:
			push_error("Cannot write v3 trial timing")

	func _elapsed_ms() -> int:
		return Time.get_ticks_msec() - started

	func _mark(key: String) -> void:
		if times.get(key) == null:
			times[key] = _elapsed_ms()
			record()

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
		if _v3_home_bought >= 1:
			_mark("first_home_purchase_ms")
		if _v3_seen_light:
			_mark("window_ms")


static func start_trial(parent: Window, folder: String) -> V3Trial:
	var game := V3Trial.new()
	game.v3_lifestyle = true
	game._save_store = game.SaveStore.new(folder.path_join("trial_v3.json"))
	game.timing_path = folder.path_join("timing.json")
	parent.add_child(game)
	if game.hud.is_onboarding_open:
		game.hud._onb_skip_btn.pressed.emit()
	if not game._guiding_renovation() or not game.cabin.is_inside(game.player.global_position):
		push_error("Expected a fresh lakeside cabin for v3 trial")
		game.queue_free()
		return null
	game.condition.folder = folder.path_join("photos")
	game.commission.folder = folder.path_join("photos")
	game.started = Time.get_ticks_msec()
	game.record()
	return game


func _initialize() -> void:
	call_deferred("_launch")


func _launch() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--manual-v3-trial" or not args[1].is_absolute_path():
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
