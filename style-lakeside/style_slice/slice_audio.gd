class_name SliceAudio
extends Node

const BUS_NAME := "Ambience"
const INDOOR_CUTOFF_HZ := 540.0
const OUTDOOR_CUTOFF_HZ := 18000.0

var _amb_bus_idx: int = -1
var _lowpass: AudioEffectLowPassFilter
var _wind_player: AudioStreamPlayer
var _lake_player: AudioStreamPlayer3D
var _hearth_player: AudioStreamPlayer3D
var _step_player: AudioStreamPlayer

var _step_wood: AudioStream
var _step_ground: AudioStream
var _current_cutoff: float = INDOOR_CUTOFF_HZ
var _target_cutoff: float = INDOOR_CUTOFF_HZ
var _is_inside: bool = true
var _door_open: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ensure_ambience_bus()
	_load_and_start_loops()


func _ensure_ambience_bus() -> void:
	_amb_bus_idx = AudioServer.get_bus_index(BUS_NAME)
	if _amb_bus_idx < 0:
		AudioServer.add_bus()
		_amb_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_amb_bus_idx, BUS_NAME)
		AudioServer.set_bus_send(_amb_bus_idx, "Master")

	var eff_count := AudioServer.get_bus_effect_count(_amb_bus_idx)
	for i in range(eff_count):
		var eff := AudioServer.get_bus_effect(_amb_bus_idx, i)
		if eff is AudioEffectLowPassFilter:
			_lowpass = eff as AudioEffectLowPassFilter
			break
	if _lowpass == null:
		_lowpass = AudioEffectLowPassFilter.new()
		_lowpass.resonance = 0.55
		AudioServer.add_bus_effect(_amb_bus_idx, _lowpass)
	_lowpass.cutoff_hz = _current_cutoff


func _load_wav(path: String, loop: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res is AudioStreamWAV and loop:
		var wav := res.duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var channels := 2 if wav.stereo else 1
		wav.loop_end = int(wav.data.size() / max(1, bytes_per_sample * channels))
		return wav
	return res as AudioStream


func _load_and_start_loops() -> void:
	_wind_player = AudioStreamPlayer.new()
	_wind_player.name = "WindAmbience"
	_wind_player.bus = BUS_NAME
	_wind_player.stream = _load_wav("res://style_slice/audio/wind_loop.wav", true)
	_wind_player.volume_db = -8.5
	add_child(_wind_player)
	if _wind_player.stream != null:
		_wind_player.play()

	# 3D spatial lake shore sound positioned along the wooden pier shoreline
	_lake_player = AudioStreamPlayer3D.new()
	_lake_player.name = "LakeShore3D"
	_lake_player.bus = BUS_NAME
	_lake_player.position = Vector3(1.2, 0.2, -16.5)
	_lake_player.unit_size = 9.0
	_lake_player.max_distance = 58.0
	_lake_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_lake_player.stream = _load_wav("res://style_slice/audio/lake_shore_loop.wav", true)
	_lake_player.volume_db = -4.5
	add_child(_lake_player)
	if _lake_player.stream != null:
		_lake_player.play()

	# Warm hearth stays on Master so it remains intimate and clear inside closed cabin
	_hearth_player = AudioStreamPlayer3D.new()
	_hearth_player.name = "HearthWarm3D"
	_hearth_player.bus = "Master"
	_hearth_player.position = Vector3(-2.35, 1.0, -0.35)
	_hearth_player.unit_size = 4.2
	_hearth_player.max_distance = 18.0
	_hearth_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_hearth_player.stream = _load_wav("res://style_slice/audio/hearth_warm_loop.wav", true)
	_hearth_player.volume_db = -7.0
	add_child(_hearth_player)
	if _hearth_player.stream != null:
		_hearth_player.play()

	_step_player = AudioStreamPlayer.new()
	_step_player.name = "FootstepPlayer"
	_step_player.bus = "Master"
	_step_player.volume_db = -7.5
	add_child(_step_player)

	_step_wood = _load_wav("res://style_slice/audio/step_wood.wav", false)
	_step_ground = _load_wav("res://style_slice/audio/step_ground.wav", false)


func set_acoustic_state(is_inside: bool, door_open: bool) -> void:
	_is_inside = is_inside
	_door_open = door_open
	if _is_inside and not _door_open:
		_target_cutoff = INDOOR_CUTOFF_HZ
	elif _is_inside and _door_open:
		_target_cutoff = 11500.0
	else:
		_target_cutoff = OUTDOOR_CUTOFF_HZ


func _process(dt: float) -> void:
	if _lowpass == null:
		return
	var speed := 4.5
	# Smooth logarithmic-feeling cutoff transition so opening/closing door feels real
	var log_cur := log(maxf(80.0, _current_cutoff))
	var log_tgt := log(maxf(80.0, _target_cutoff))
	var log_next := lerpf(log_cur, log_tgt, clampf(dt * speed, 0.0, 1.0))
	_current_cutoff = exp(log_next)
	_lowpass.cutoff_hz = _current_cutoff

	# Subtle hearth attenuation when walking outside with closed door
	if _hearth_player != null:
		var target_h_db := -6.5 if _is_inside else (-12.5 if _door_open else -20.0)
		_hearth_player.volume_db = lerpf(_hearth_player.volume_db, target_h_db, clampf(dt * 4.0, 0.0, 1.0))

	if _wind_player != null:
		var target_w_db := -10.5 if (_is_inside and not _door_open) else -7.5
		_wind_player.volume_db = lerpf(_wind_player.volume_db, target_w_db, clampf(dt * 3.5, 0.0, 1.0))


func play_footstep(on_wood: bool, sprinting: bool) -> void:
	if _step_player == null:
		return
	var stream := _step_wood if on_wood else _step_ground
	if stream == null:
		return
	_step_player.stream = stream
	_step_player.pitch_scale = _rng.randf_range(0.91, 1.09)
	_step_player.volume_db = (-5.2 if sprinting else -8.2) + _rng.randf_range(-1.2, 1.0)
	_step_player.play()


func get_cutoff_hz() -> float:
	return _current_cutoff
