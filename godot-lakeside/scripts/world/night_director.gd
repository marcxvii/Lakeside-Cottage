extends Node

## M2 card 3 (v0.35-c): physical first night. Draws knock_01 / window_stare
## from data/night_events.json while the player is inside their own cabin at
## night, presents them with sound + small set dressing only (never a text
## choice popup), and settles them from real physical actions reported via
## main.night_physical_action plus distance/aim checks in the tick context.
##
## Decisions for this card:
## - knock_01 is guaranteed on the first eligible night (and stays guaranteed
##   until resolved if that night is missed); window_stare may follow the same
##   night after a short gap, otherwise on later nights. Max 2 events/night.
## - JSON "fuel" items/costs have no backpack material yet (no new currency):
##   they map to a persistent lamp_oil counter in night_flags, granted the
##   moment the bag is found (door_open) and deducted on knock timeout.
## - Sleeping / dawn with an event still open settles it as its timeout
##   outcome, so the result always lands in the morning summary.

signal event_warning(event_id: String, direction: String)
signal event_warning_cleared()
signal event_started(event_id: String)
signal event_resolved(event_id: String, trigger: String, result: Dictionary)

const RebootData := preload("res://scripts/core/reboot_data.gd")

const ID_KNOCK := "knock_01"
const ID_WINDOW := "window_stare"
const FALLBACK_DURATIONS: Dictionary = {"knock_01": 35.0, "window_stare": 40.0}

const INSIDE_NIGHT_GRACE_SEC := 8.0
const WARNING_LEAD_SEC := 10.0
const SECOND_EVENT_GAP_SEC := 6.0
const STAND_STILL_SEC := 4.0
const STAND_STILL_MAX_SPEED := 0.35
const PEEK_HOLD_SEC := 0.8
const FLASHLIGHT_HOLD_SEC := 0.5
const FLASHLIGHT_MAX_DIST := 9.0
const FADE_SEC := 1.2
const FROST_GROW_SEC := 9.0
const FROST_MAX_ALPHA := 0.5
const WINDOW_ROLL_CHANCE := 0.7
const FIGURE_X := 1.6

var _cabin: Cabin
var _audio: Node
var _flags: Dictionary = {}
var _events: Dictionary = {}

var _active_id: String = ""
var _active_night_day: int = -1
var _pending_id: String = ""
var _pending_night_day: int = -1
var _pending_timer: float = 0.0
var _elapsed: float = 0.0
var _duration: float = 0.0
var _tracked_night_day: int = -999
var _drawn_this_night: Dictionary = {}
var _inside_night_time: float = 0.0
var _gap_time: float = 0.0
var _resolving: bool = false
var _fade_time: float = 0.0
var _fade_from_alpha: float = 0.0
var _fade_from_frost: float = 0.0
var _last_ctx: Dictionary = {}

var _knock_replay_stage: int = 0
var _wiggle_t: float = 0.0
var _still_armed: bool = false
var _still_time: float = 0.0
var _peek_time: float = 0.0
var _flash_time: float = 0.0

var _paper_strip: MeshInstance3D
var _cloth_bag: Node3D
var _figure_root: Node3D
var _figure_mats: Array[StandardMaterial3D] = []
var _frost_strips: Array[MeshInstance3D] = []
var _frost_mat: StandardMaterial3D
var _figure_base_z: float = 0.0

var _rng := RandomNumberGenerator.new()


func setup(cabin: Cabin, audio: Node, flags: Dictionary) -> void:
	_cabin = cabin
	_audio = audio
	_load_events()
	_ensure_props()
	sync_flags(flags)


func sync_flags(flags: Dictionary) -> void:
	_flags = flags
	_clear_pending(false)
	_cancel_active()
	event_warning_cleared.emit()
	_tracked_night_day = -999
	_drawn_this_night.clear()
	_inside_night_time = 0.0
	_gap_time = 0.0
	_resolving = false
	var props_cleared := bool(_flags.get("night_props_cleared", false))
	if _paper_strip != null:
		_paper_strip.visible = not props_cleared and bool(_flags.get("note_under_door", false))
	if _cloth_bag != null:
		_cloth_bag.visible = not props_cleared and bool(_flags.get("found_bag", false))
	_hide_window_presence()


func has_flag(flag_id: String) -> bool:
	return bool(_flags.get(flag_id, false))


func get_active_event_id() -> String:
	return _active_id


func get_pending_event_id() -> String:
	return _pending_id


func get_pending_direction() -> String:
	return event_direction(_pending_id)


func get_pending_remaining() -> float:
	return _pending_timer


static func event_direction(event_id: String) -> String:
	if event_id == ID_KNOCK:
		return "door"
	if event_id == ID_WINDOW:
		return "window"
	return ""


func get_settlement_lines(night_day: int) -> Array[String]:
	var lines: Array[String] = []
	var store_v: Variant = _flags.get("night_result_lines", null)
	if store_v is Dictionary:
		var night_lines_v: Variant = (store_v as Dictionary).get(str(night_day), null)
		if night_lines_v is Array:
			for line_v: Variant in night_lines_v:
				lines.append(str(line_v))
	return lines


func finalize_at_settlement(night_day: int) -> Array[String]:
	_clear_pending(false)
	if not _active_id.is_empty():
		_resolve("timeout", _last_ctx)
	else:
		event_warning_cleared.emit()
	if _paper_strip != null:
		_paper_strip.visible = false
	if _cloth_bag != null:
		_cloth_bag.visible = false
	_flags["night_props_cleared"] = true
	return get_settlement_lines(night_day)


func debug_start_event(event_id: String, night_day: int = 0) -> bool:
	if _cabin == null or not _events.has(event_id):
		return false
	_clear_pending(false)
	_cancel_active()
	_start_event(event_id, night_day)
	return _active_id == event_id


func debug_start_warning(event_id: String, night_day: int = 0) -> bool:
	if _cabin == null or not _events.has(event_id):
		return false
	_clear_pending(false)
	_cancel_active()
	_begin_pending(event_id, night_day)
	return _pending_id == event_id


func on_physical_action(action_id: String) -> void:
	if _active_id == ID_KNOCK:
		match action_id:
			"door_bolt":
				_resolve("door_bolt", _last_ctx)
			"door_open":
				# Read the bolt fresh: toggle_door clears it before the signal is
				# emitted, while _last_ctx may still hold last frame's bolted=true
				# when the player unbolts and opens back-to-back.
				var bolted_now := _cabin.door_bolted if _cabin != null else bool(_last_ctx.get("door_bolted", false))
				if not bolted_now:
					_resolve("door_open", _last_ctx)
			"lights_off":
				_still_armed = true
				_still_time = 0.0
			"lights_on":
				_still_armed = false
				_still_time = 0.0
	elif _active_id == ID_WINDOW:
		if action_id == "curtain_draw" and bool(_last_ctx.get("has_shield_furniture", false)):
			_resolve("curtain_draw", _last_ctx)


func update_tick(dt: float, ctx: Dictionary) -> void:
	if dt <= 0.0 or _cabin == null:
		return
	_last_ctx = ctx
	var night_day := int(ctx.get("night_day", -1))
	var eligible_context := (
		bool(ctx.get("is_night", false))
		and bool(ctx.get("inside_cabin", false))
		and bool(ctx.get("playing", true))
		and bool(ctx.get("story_mode", true))
		and int(ctx.get("cabin_stage", 0)) >= 1
		and not bool(ctx.get("is_penthouse", false))
	)
	if night_day != _tracked_night_day:
		_tracked_night_day = night_day
		_drawn_this_night.clear()
		_gap_time = 0.0
	if eligible_context:
		_inside_night_time += dt
	else:
		_inside_night_time = 0.0

	if _resolving:
		_update_fade(dt)
		return

	if not _pending_id.is_empty():
		if not eligible_context or night_day != _pending_night_day:
			_clear_pending(true)
			return
		_pending_timer -= dt
		if _pending_timer <= 0.0:
			var next_id := _pending_id
			var next_day := _pending_night_day
			_clear_pending(false)
			if next_id == ID_WINDOW and bool(ctx.get("curtains_shielded", false)):
				# Player drew curtains during the 10s warning: resolve cleanly without spawning behind curtains.
				_active_id = ID_WINDOW
				_active_night_day = next_day
				_drawn_this_night[ID_WINDOW] = true
				_resolve("curtain_draw", ctx)
				_resolving = false
				_hide_window_presence()
				return
			_start_event(next_id, next_day)
			if next_id == ID_KNOCK:
				if bool(ctx.get("door_bolted", false)):
					_resolve("door_bolt", ctx)
				elif bool(ctx.get("interior_lights_off", false)):
					_still_armed = true
					_still_time = 0.0
		return

	if not _active_id.is_empty():
		_elapsed += dt
		if _active_id == ID_KNOCK:
			_update_knock(dt, ctx)
		elif _active_id == ID_WINDOW:
			_update_window(dt, ctx)
		if not _active_id.is_empty() and _elapsed >= _duration:
			_resolve("timeout", ctx)
		return

	if _gap_time > 0.0:
		_gap_time -= dt
		return
	if not eligible_context or _inside_night_time < INSIDE_NIGHT_GRACE_SEC or night_day < 0:
		return
	_try_draw(night_day, ctx)


func _load_events() -> void:
	_events.clear()
	var data := RebootData.load_night_events()
	var list_v: Variant = data.get("events", null)
	if list_v is Array:
		for entry_v: Variant in list_v:
			if entry_v is Dictionary:
				var entry: Dictionary = entry_v
				_events[str(entry.get("id", ""))] = entry.duplicate(true)


func _try_draw(night_day: int, ctx: Dictionary) -> void:
	var chosen := ""
	var knock_done := bool(_flags.get("knock_01_done", false)) or bool(_flags.get("knock_01_done_ignored", false))
	if not knock_done and not _drawn_this_night.has(ID_KNOCK) and _events.has(ID_KNOCK):
		chosen = ID_KNOCK
	elif not _drawn_this_night.has(ID_WINDOW):
		var has_window := int(ctx.get("cabin_stage", 0)) >= 2 and not bool(ctx.get("is_penthouse", false))
		if has_window and not bool(ctx.get("curtains_shielded", false)) and _events.has(ID_WINDOW):
			_rng.seed = 7919 + night_day * 101
			if _rng.randf() < WINDOW_ROLL_CHANCE:
				chosen = ID_WINDOW
			else:
				_drawn_this_night[ID_WINDOW] = true
	if chosen.is_empty():
		return
	if bool(ctx.get("cat_adopted", false)):
		_begin_pending(chosen, night_day)
	else:
		_start_event(chosen, night_day)


func _begin_pending(event_id: String, night_day: int) -> void:
	_pending_id = event_id
	_pending_night_day = night_day
	_pending_timer = WARNING_LEAD_SEC
	event_warning.emit(event_id, event_direction(event_id))


func _clear_pending(emit_clear: bool) -> void:
	var had := not _pending_id.is_empty()
	_pending_id = ""
	_pending_night_day = -1
	_pending_timer = 0.0
	if emit_clear and had:
		event_warning_cleared.emit()


func _start_event(event_id: String, night_day: int) -> void:
	var def: Dictionary = _events.get(event_id, {})
	if def.is_empty():
		return
	_active_id = event_id
	_active_night_day = night_day
	_elapsed = 0.0
	var presentation_v: Variant = def.get("presentation", {})
	var duration := float(FALLBACK_DURATIONS.get(event_id, 35.0))
	if presentation_v is Dictionary:
		duration = float((presentation_v as Dictionary).get("duration_sec", duration))
	_duration = maxf(duration, 1.0)
	_drawn_this_night[event_id] = true
	_still_armed = false
	_still_time = 0.0
	_peek_time = 0.0
	_flash_time = 0.0
	_knock_replay_stage = 0
	_wiggle_t = 0.0
	if event_id == ID_KNOCK:
		_play_knock(1.0)
	elif event_id == ID_WINDOW:
		_show_window_presence()
		if _audio != null and _audio.has_method("play_frost_creep"):
			_audio.call("play_frost_creep")
	event_started.emit(event_id)


func _update_knock(dt: float, ctx: Dictionary) -> void:
	_wiggle_t += dt
	var wiggle := 0.05 * sin(_wiggle_t * 26.0) * exp(-_wiggle_t * 0.9)
	if is_instance_valid(_cabin):
		_cabin.door_wiggle_offset = wiggle
	# Fading repeat knocks fill the response window without fresh jump scares.
	var replay_times: Array[float] = [11.0, 22.0]
	var replay_volumes: Array[float] = [0.55, 0.3]
	while _knock_replay_stage < replay_times.size() and _elapsed >= replay_times[_knock_replay_stage]:
		_play_knock(replay_volumes[_knock_replay_stage])
		_wiggle_t = 0.0
		_knock_replay_stage += 1
	if _still_armed:
		var speed := Vector3.ZERO
		var vel_v: Variant = ctx.get("player_velocity", Vector3.ZERO)
		if vel_v is Vector3:
			speed = vel_v as Vector3
		var still := bool(ctx.get("interior_lights_off", false)) and Vector2(speed.x, speed.z).length() < STAND_STILL_MAX_SPEED
		if still:
			_still_time += dt
			if _still_time >= STAND_STILL_SEC:
				_resolve("lights_off_stand_still", ctx)
		else:
			_still_time = 0.0


func _update_window(dt: float, ctx: Dictionary) -> void:
	var frost_alpha := FROST_MAX_ALPHA * clampf(_elapsed / FROST_GROW_SEC, 0.0, 1.0)
	_set_frost_alpha(frost_alpha)
	if _figure_root != null and is_instance_valid(_figure_root):
		_figure_root.position.x = FIGURE_X + sin(_elapsed * 0.6) * 0.008

	# Handled first: a flashlight aimed at the figure beats a close peek.
	if bool(ctx.get("flashlight_active", false)) and bool(ctx.get("inside_cabin", false)) and _aimed_at_figure(ctx):
		_flash_time += dt
		if _flash_time >= FLASHLIGHT_HOLD_SEC:
			_resolve("flashlight_window", ctx)
			return
	else:
		_flash_time = 0.0

	if _is_peeking(ctx):
		_peek_time += dt
		if _peek_time >= PEEK_HOLD_SEC:
			_resolve("peek_window", ctx)
	else:
		_peek_time = 0.0


func _aimed_at_figure(ctx: Dictionary) -> bool:
	if _figure_root == null or not is_instance_valid(_figure_root):
		return false
	var fwd_v: Variant = ctx.get("player_forward", Vector3.ZERO)
	var pos_v: Variant = ctx.get("player_position", Vector3.ZERO)
	if not (fwd_v is Vector3) or not (pos_v is Vector3):
		return false
	var forward: Vector3 = fwd_v
	if forward.length_squared() < 0.0001:
		return false
	var target := _figure_root.global_position + Vector3.UP * 1.25
	var to_target: Vector3 = target - (pos_v as Vector3)
	var dist := to_target.length()
	if dist < 0.01 or dist > FLASHLIGHT_MAX_DIST:
		return false
	return forward.normalized().dot(to_target / dist) > 0.94


func _is_peeking(ctx: Dictionary) -> bool:
	var pos_v: Variant = ctx.get("player_position", Vector3.ZERO)
	var fwd_v: Variant = ctx.get("player_forward", Vector3.ZERO)
	if not (pos_v is Vector3) or not (fwd_v is Vector3) or _cabin == null:
		return false
	var local := _cabin.to_local(pos_v as Vector3)
	var near_glass := local.z <= -Cabin.HALF_D + 0.55 and local.z >= -Cabin.HALF_D + 0.05 and absf(local.x) <= 2.45
	if not near_glass:
		return false
	var fwd_local: Vector3 = _cabin.global_transform.basis.inverse() * (fwd_v as Vector3)
	return fwd_local.normalized().z < -0.55


func _resolve(trigger: String, _ctx: Dictionary) -> void:
	if _active_id.is_empty():
		return
	var event_id := _active_id
	var night_day := _active_night_day
	var def: Dictionary = _events.get(event_id, {})
	var outcome: Dictionary = {}
	var outcomes_v: Variant = def.get("physical_outcomes", null)
	if outcomes_v is Array:
		for out_v: Variant in outcomes_v:
			if out_v is Dictionary and str((out_v as Dictionary).get("trigger", "")) == trigger:
				outcome = (out_v as Dictionary).duplicate(true)
				break
	if outcome.is_empty():
		if event_id == ID_WINDOW:
			_hide_window_presence()
		_cancel_active()
		return
	var result_v: Variant = outcome.get("result", {})
	var result: Dictionary = result_v if result_v is Dictionary else {}
	var flags_v: Variant = result.get("flags", null)
	if flags_v is Array:
		for flag_v: Variant in flags_v:
			_flags[str(flag_v)] = true
	var items_v: Variant = result.get("items", null)
	if items_v is Dictionary and (items_v as Dictionary).has("fuel"):
		_flags["lamp_oil"] = int(_flags.get("lamp_oil", 0)) + int((items_v as Dictionary)["fuel"])
	var cost_v: Variant = result.get("cost", null)
	if cost_v is Dictionary:
		var cost: Dictionary = cost_v
		if cost.has("fuel"):
			_flags["lamp_oil"] = maxi(0, int(_flags.get("lamp_oil", 0)) - int(cost["fuel"]))
		if cost.has("noise_pollution"):
			_flags["noise_pollution"] = int(_flags.get("noise_pollution", 0)) + int(cost["noise_pollution"])
	var text := str(result.get("text", ""))
	if not text.is_empty():
		var store_v: Variant = _flags.get("night_result_lines", null)
		var store: Dictionary = store_v if store_v is Dictionary else {}
		var key := str(night_day)
		var lines: Array = store.get(key, [])
		if not lines.has(text):
			lines.append(text)
		store[key] = lines
		_flags["night_result_lines"] = store

	if event_id == ID_KNOCK and trigger == "door_bolt":
		if _paper_strip != null:
			_paper_strip.visible = true
		if _audio != null and _audio.has_method("play_paper_rustle"):
			_audio.call("play_paper_rustle")
	elif event_id == ID_KNOCK and trigger == "door_open":
		if _cloth_bag != null:
			_cloth_bag.visible = true

	_cancel_active()
	if event_id == ID_WINDOW:
		_resolving = true
		_fade_time = 0.0
		_fade_from_alpha = _figure_alpha()
		_fade_from_frost = _frost_mat.albedo_color.a if _frost_mat != null else 0.0
	_gap_time = SECOND_EVENT_GAP_SEC
	event_resolved.emit(event_id, trigger, result)
	event_warning_cleared.emit()


func _cancel_active() -> void:
	_active_id = ""
	_active_night_day = -1
	_elapsed = 0.0
	_duration = 0.0
	_still_armed = false
	_still_time = 0.0
	_peek_time = 0.0
	_flash_time = 0.0
	if _cabin != null and is_instance_valid(_cabin):
		_cabin.door_wiggle_offset = 0.0


func _play_knock(volume: float) -> void:
	if _audio != null and _audio.has_method("play_door_knock"):
		_audio.call("play_door_knock", 3, volume)


func _figure_alpha() -> float:
	if _figure_mats.is_empty():
		return 0.0
	return _figure_mats[0].albedo_color.a


func _set_figure_alpha(alpha: float) -> void:
	for mat: StandardMaterial3D in _figure_mats:
		var c := mat.albedo_color
		c.a = clampf(alpha, 0.0, 1.0)
		mat.albedo_color = c


func _set_frost_alpha(alpha: float) -> void:
	if _frost_mat == null:
		return
	var c := _frost_mat.albedo_color
	c.a = clampf(alpha, 0.0, 1.0)
	_frost_mat.albedo_color = c


func _show_window_presence() -> void:
	if _figure_root != null:
		_figure_root.visible = true
		_figure_root.position = Vector3(FIGURE_X, Cabin.FLOOR_Y, _figure_base_z)
	_set_figure_alpha(0.92)
	_set_frost_alpha(0.0)
	for strip: MeshInstance3D in _frost_strips:
		strip.visible = true


func _hide_window_presence() -> void:
	if _figure_root != null:
		_figure_root.visible = false
	for strip: MeshInstance3D in _frost_strips:
		strip.visible = false
	_set_frost_alpha(0.0)


func _update_fade(dt: float) -> void:
	_fade_time += dt
	var k := clampf(_fade_time / FADE_SEC, 0.0, 1.0)
	_set_figure_alpha(lerpf(_fade_from_alpha, 0.0, k))
	_set_frost_alpha(lerpf(_fade_from_frost, 0.0, k))
	if _figure_root != null and is_instance_valid(_figure_root):
		_figure_root.position.z = _figure_base_z - 0.55 * k
	if k >= 1.0:
		_resolving = false
		_hide_window_presence()


func _ensure_props() -> void:
	if _cabin == null or _paper_strip != null:
		return
	# Wet paper strip slid under the door (knock_01 door_bolt outcome).
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.82, 0.80, 0.72, 1.0)
	paper_mat.roughness = 0.95
	_paper_strip = MeshInstance3D.new()
	_paper_strip.name = "NightPaperStrip"
	var paper_mesh := BoxMesh.new()
	paper_mesh.size = Vector3(0.42, 0.014, 0.27)
	_paper_strip.mesh = paper_mesh
	_paper_strip.material_override = paper_mat
	_paper_strip.position = Vector3(0.88, Cabin.FLOOR_Y + 0.02, Cabin.HALF_D - 0.24)
	_paper_strip.rotation.y = -0.5
	_paper_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paper_strip.visible = false
	_cabin.add_child(_paper_strip)

	# Old cloth bag left outside the door (knock_01 door_open outcome).
	_cloth_bag = Node3D.new()
	_cloth_bag.name = "NightClothBag"
	_cloth_bag.position = Vector3(0.25, Cabin.FLOOR_Y, Cabin.HALF_D + 0.55)
	var bag_mat := StandardMaterial3D.new()
	bag_mat.albedo_color = Color(0.45, 0.38, 0.28, 1.0)
	bag_mat.roughness = 0.95
	var bag_body := MeshInstance3D.new()
	var sack := SphereMesh.new()
	sack.radius = 0.24
	sack.height = 0.42
	bag_body.mesh = sack
	bag_body.material_override = bag_mat
	bag_body.scale = Vector3(1.0, 0.78, 0.85)
	bag_body.position = Vector3(0.0, 0.16, 0.0)
	_cloth_bag.add_child(bag_body)
	var knot := MeshInstance3D.new()
	var knot_mesh := CylinderMesh.new()
	knot_mesh.top_radius = 0.05
	knot_mesh.bottom_radius = 0.09
	knot_mesh.height = 0.14
	knot.mesh = knot_mesh
	knot.material_override = bag_mat
	knot.position = Vector3(0.0, 0.36, 0.0)
	_cloth_bag.add_child(knot)
	_cloth_bag.visible = false
	_cabin.add_child(_cloth_bag)

	# Motionless figure outside the north window (window_stare presentation).
	_figure_base_z = -Cabin.HALF_D - 0.42
	_figure_root = Node3D.new()
	_figure_root.name = "NightWindowFigure"
	_figure_root.position = Vector3(FIGURE_X, Cabin.FLOOR_Y, _figure_base_z)
	var figure_mat := StandardMaterial3D.new()
	figure_mat.albedo_color = Color(0.004, 0.008, 0.016, 0.92)
	figure_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	figure_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_figure_mats.append(figure_mat)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.19
	capsule.height = 1.45
	body.mesh = capsule
	body.material_override = figure_mat
	body.position = Vector3(0.0, 0.85, 0.0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_figure_root.add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.135
	head_mesh.height = 0.27
	head.mesh = head_mesh
	head.material_override = figure_mat
	head.position = Vector3(0.0, 1.68, 0.0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_figure_root.add_child(head)
	_figure_root.visible = false
	_cabin.add_child(_figure_root)

	# Frost creeping in from the glass edges (window_stare presentation).
	_frost_mat = StandardMaterial3D.new()
	_frost_mat.albedo_color = Color(0.88, 0.94, 1.0, 0.0)
	_frost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_frost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var win_y := Cabin.FLOOR_Y + 1.55
	var win_z := -Cabin.HALF_D + 0.045
	var strip_specs: Array = [
		[Vector3(4.92, 0.30, 0.012), Vector3(0.0, win_y + 0.98, win_z)],
		[Vector3(4.92, 0.30, 0.012), Vector3(0.0, win_y - 0.98, win_z)],
		[Vector3(0.30, 2.16, 0.012), Vector3(-2.36, win_y, win_z)],
		[Vector3(0.30, 2.16, 0.012), Vector3(2.36, win_y, win_z)],
	]
	for spec_v: Variant in strip_specs:
		var spec: Array = spec_v
		var strip_size: Vector3 = spec[0]
		var strip_pos: Vector3 = spec[1]
		var strip := MeshInstance3D.new()
		var strip_mesh := BoxMesh.new()
		strip_mesh.size = strip_size
		strip.mesh = strip_mesh
		strip.material_override = _frost_mat
		strip.position = strip_pos
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.visible = false
		_cabin.add_child(strip)
		_frost_strips.append(strip)
