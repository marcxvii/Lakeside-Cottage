class_name DayCycle
extends Node

## 12-minute day (v0.35): 清晨 1.5 / 白天 6 / 黄昏 1.5 / 夜晚 3 minutes,
## followed by a 10-second 清晨结算 pause before the new morning begins.
signal phase_changed(phase: int, previous: int)
signal dusk_warning()
signal night_ended(night_day: int)
signal settlement_started()
signal settlement_finished()

enum Phase { MORNING, DAY, DUSK, NIGHT, DAWN_SETTLEMENT }

const DAY_LENGTH_SECONDS := 720.0
const MORNING_START := 0.125
const DAY_START := 0.25
const DUSK_START := 0.75
const NIGHT_START := 0.875
const SETTLEMENT_SECONDS := 10.0

const PHASE_IDS: Array[String] = ["morning", "day", "dusk", "night", "settlement"]
const PHASE_LABELS: Array[String] = ["清晨", "白天", "黄昏", "夜晚", "清晨结算"]

var phase: int = Phase.DAY
var _settling := false
var _settlement_timer := 0.0
var _dusk_warned_day := -1
var _night_day := -1
var _settled_night_day := -1


static func phase_for_time(time_of_day: float) -> int:
	var t := fposmod(time_of_day, 1.0)
	if t >= MORNING_START and t < DAY_START:
		return Phase.MORNING
	if t >= DAY_START and t < DUSK_START:
		return Phase.DAY
	if t >= DUSK_START and t < NIGHT_START:
		return Phase.DUSK
	return Phase.NIGHT


func reset_settlement_history() -> void:
	_settled_night_day = -1


func sync_state(time_of_day: float, day_count: int) -> void:
	_settling = false
	_settlement_timer = 0.0
	phase = phase_for_time(time_of_day)
	_night_day = -1
	if phase == Phase.NIGHT:
		_night_day = day_count - 1 if time_of_day < MORNING_START else day_count
	_dusk_warned_day = day_count if phase == Phase.DUSK else -1


func update(dt: float, time_of_day: float, day_count: int, allow_settlement: bool = true) -> void:
	if _settling:
		_settlement_timer -= dt
		if _settlement_timer <= 0.0:
			_settling = false
			_settlement_timer = 0.0
			var prev := phase
			phase = Phase.MORNING
			phase_changed.emit(phase, prev)
			settlement_finished.emit()
		return

	var next := phase_for_time(time_of_day)
	if next == Phase.MORNING and phase == Phase.NIGHT and allow_settlement:
		if _night_day < 0 or _settled_night_day != _night_day:
			_begin_settlement(day_count, _night_day)
			return
	if next == Phase.NIGHT and (phase != Phase.NIGHT or _night_day < 0):
		_night_day = day_count - 1 if time_of_day < MORNING_START else day_count
	if next != phase:
		var prev := phase
		phase = next
		if phase == Phase.DUSK and _dusk_warned_day != day_count:
			_dusk_warned_day = day_count
			dusk_warning.emit()
		phase_changed.emit(phase, prev)


func can_sleep() -> bool:
	return phase == Phase.NIGHT and not _settling


func sleep_until_morning(time_weather: TimeWeather) -> bool:
	if not can_sleep():
		return false
	var night_day := _night_day
	if night_day < 0:
		night_day = int(time_weather.day_count) - 1 if time_weather.time_of_day < MORNING_START else int(time_weather.day_count)
	if time_weather.time_of_day >= NIGHT_START:
		time_weather.day_count = int(time_weather.day_count) + 1
	time_weather.time_of_day = MORNING_START
	_begin_settlement(int(time_weather.day_count), night_day)
	return true


func _begin_settlement(day_count: int, night_day: int = -1) -> void:
	var resolved := night_day
	if resolved < 0:
		resolved = _night_day if _night_day >= 0 else day_count - 1
	var prev := phase
	_settling = true
	_settlement_timer = SETTLEMENT_SECONDS
	phase = Phase.DAWN_SETTLEMENT
	_settled_night_day = resolved
	_night_day = -1
	phase_changed.emit(phase, prev)
	night_ended.emit(resolved)
	settlement_started.emit()


func is_settling() -> bool:
	return _settling


func is_night() -> bool:
	return phase == Phase.NIGHT


func is_dark() -> bool:
	return phase == Phase.DUSK or phase == Phase.NIGHT


func get_phase() -> int:
	return phase


func get_phase_id() -> String:
	return PHASE_IDS[clampi(phase, 0, PHASE_IDS.size() - 1)]


func get_phase_label() -> String:
	return PHASE_LABELS[clampi(phase, 0, PHASE_LABELS.size() - 1)]


func get_night_day() -> int:
	return _night_day


func get_settlement_day() -> int:
	return _settled_night_day


func get_settlement_remaining() -> float:
	return maxf(0.0, _settlement_timer) if _settling else 0.0
