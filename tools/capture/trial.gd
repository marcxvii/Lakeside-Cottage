extends SceneTree

# Standalone human playtest. No changes to the shipped game or its user save.
class Trial extends "res://scripts/main.gd":
	var started := -1
	var timing_path: String
	var times := {"first_light_ms": null, "powered_ms": null}

	func record() -> void:
		var file := FileAccess.open(timing_path, FileAccess.WRITE)
		if file:
			file.store_line(JSON.stringify(times))
			file.close()
		else:
			push_error("Cannot write trial timing")

	func _refresh_condition() -> void:
		super()
		if started < 0 or times.powered_ms != null:
			return
		var elapsed := Time.get_ticks_msec() - started
		var changed := false
		if condition.breaker_on and times.first_light_ms == null:
			times.first_light_ms = elapsed
			changed = true
		if condition.stage >= HouseCondition.Stage.POWERED:
			times.powered_ms = elapsed
			changed = true
		if changed:
			record()


static func start_trial(parent: Window, folder: String) -> Trial:
	var game := Trial.new()
	game.legacy_m1_trial = true
	game._save_store = game.SaveStore.new(folder.path_join("trial.json"))
	game.timing_path = folder.path_join("timing.json")
	parent.add_child(game)
	if game.hud.is_onboarding_open:
		game.hud._onb_skip_btn.pressed.emit()
	if not game._guiding_renovation() or not game.cabin.is_inside(game.player.global_position):
		push_error("Expected a fresh lakeside renovation")
		game.queue_free()
		return null
	game.condition.folder = folder.path_join("photos")
	game.started = Time.get_ticks_msec()
	game.record()
	return game


func _initialize() -> void:
	call_deferred("_launch")


func _launch() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--manual-trial" or not args[1].is_absolute_path():
		quit(2)
		return
	var game := start_trial(root, args[1])
	if game == null:
		quit(1)
		return
	# Script runners normally simulate pointer lock. Only the human launcher
	# owns an interactive window. Regression calls start_trial directly.
	if not game.player.touch_mode and DisplayServer.get_name() != "headless":
		game.player.pointer_lock_changed.connect(_manual_pointer)
		root.focus_exited.connect(_manual_pointer.bind(false))
		root.focus_entered.connect(func() -> void: _manual_pointer(game.player.is_pointer_locked))
		_manual_pointer(game.player.is_pointer_locked)


func _manual_pointer(locked: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if locked and root.has_focus() else Input.MOUSE_MODE_VISIBLE
