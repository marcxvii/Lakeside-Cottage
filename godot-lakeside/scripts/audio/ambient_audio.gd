class_name AmbientAudio
extends Node

var _mix_rate: float = 22050.0

var _ambient_player: AudioStreamPlayer
var _ambient_playback: AudioStreamGeneratorPlayback
var _vinyl_player: AudioStreamPlayer
var _vinyl_playback: AudioStreamGeneratorPlayback
var _sfx_player: AudioStreamPlayer
var _sfx_player_2: AudioStreamPlayer
var _sfx_player_3: AudioStreamPlayer

# Real Public Domain HD Multi-Layer Rain Audio Players (replaces harsh white noise!)
var _rain_drizzle_player: AudioStreamPlayer
var _rain_heavy_player: AudioStreamPlayer
var _rain_drops_player: AudioStreamPlayer
var _rain_window_player: AudioStreamPlayer
var _has_real_rain_audio: bool = false
var _cur_drizzle_gain: float = 0.0
var _cur_heavy_gain: float = 0.0
var _cur_drops_gain: float = 0.0
var _cur_window_gain: float = 0.0

var is_vinyl_playing: bool = false
var _vinyl_time: float = 0.0
var _vinyl_gain: float = 0.0

var _radio_player: AudioStreamPlayer
var _radio_playback: AudioStreamGeneratorPlayback
var _radio_channel: String = ""
var _radio_gain: float = 0.0
var _radio_time: float = 0.0
var _radio_lp: float = 0.0
# v0.38-a: walkie-talkie channels get a thin band-pass + squelch hiss so
# they read as a keyed handset, distinct from warm broadcast stations.
var _radio_walkie: bool = false
var _radio_hp: float = 0.0
var _radio_squelch: float = 0.0
# v0.38-a: night hush — lerped 1.0 (day) toward 0.16 (deep night bed).
var _night_mode: bool = false
var _night_duck: float = 1.0
var _last_sfx_pitch: float = 1.0

var _ambient_bus_idx: int = -1
var _lowpass_effect: AudioEffectLowPassFilter

var _target_cutoff: float = 12000.0
var _current_cutoff: float = 12000.0
var _target_wind: float = 0.20
var _current_wind: float = 0.20
var _target_rain: float = 0.0
var _current_rain: float = 0.0
var _target_stream: float = 0.0
var _current_stream: float = 0.0

# Procedural synthesis state
var _rng := RandomNumberGenerator.new()
var _b0: float = 0.0
var _b1: float = 0.0
var _b2: float = 0.0
var _b3: float = 0.0
var _b4: float = 0.0
var _b5: float = 0.0
var _b6: float = 0.0
var _wind_lp: float = 0.0
var _rain_hp: float = 0.0
var _rain_prev: float = 0.0
var _stream_lp: float = 0.0
var _lfo_time: float = 0.0


func _ready() -> void:
	name = "AmbientAudio"
	_rng.randomize()
	_mix_rate = 11025.0 if OS.has_feature("web") else 22050.0

	_ambient_bus_idx = AudioServer.get_bus_index("Ambient")
	if _ambient_bus_idx >= 0 and AudioServer.get_bus_effect_count(_ambient_bus_idx) > 0:
		var fx := AudioServer.get_bus_effect(_ambient_bus_idx, 0)
		if fx is AudioEffectLowPassFilter:
			_lowpass_effect = fx as AudioEffectLowPassFilter

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _mix_rate
	gen.buffer_length = 0.22

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientGenerator"
	_ambient_player.stream = gen
	_ambient_player.bus = "Ambient" if _ambient_bus_idx >= 0 else "Master"
	_ambient_player.volume_db = -3.0
	add_child(_ambient_player)
	_ambient_player.play()
	_ambient_playback = _ambient_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer1"
	_sfx_player.bus = "Master"
	add_child(_sfx_player)

	_sfx_player_2 = AudioStreamPlayer.new()
	_sfx_player_2.name = "SfxPlayer2"
	_sfx_player_2.bus = "Master"
	add_child(_sfx_player_2)

	# Third one-shot lane (v0.38-a review fix): delivery chains build +
	# sting + walkie squelch in one frame — two lanes let later calls
	# overwrite the 2.8s sting before it can sound.
	_sfx_player_3 = AudioStreamPlayer.new()
	_sfx_player_3.name = "SfxPlayer3"
	_sfx_player_3.bus = "Master"
	add_child(_sfx_player_3)

	var v_gen := AudioStreamGenerator.new()
	v_gen.mix_rate = _mix_rate
	v_gen.buffer_length = 0.25
	_vinyl_player = AudioStreamPlayer.new()
	_vinyl_player.name = "VinylMusicPlayer"
	_vinyl_player.stream = v_gen
	_vinyl_player.bus = "Master"
	_vinyl_player.volume_db = -8.5
	add_child(_vinyl_player)
	_vinyl_player.play()
	_vinyl_playback = _vinyl_player.get_stream_playback() as AudioStreamGeneratorPlayback

	var r_gen := AudioStreamGenerator.new()
	r_gen.mix_rate = _mix_rate
	r_gen.buffer_length = 0.25
	_radio_player = AudioStreamPlayer.new()
	_radio_player.name = "ShortwaveRadioPlayer"
	_radio_player.stream = r_gen
	_radio_player.bus = "Master"
	_radio_player.volume_db = -9.0
	add_child(_radio_player)
	_radio_player.play()
	_radio_playback = _radio_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_setup_hd_rain_players()


func _load_looping_audio(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res is AudioStreamMP3:
		var mp3 := (res as AudioStreamMP3).duplicate() as AudioStreamMP3
		mp3.loop = true
		return mp3
	if res is AudioStreamOggVorbis:
		var ogg := (res as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		ogg.loop = true
		return ogg
	if res is AudioStream:
		return res as AudioStream
	return null


func _make_rain_layer(layer_name: String, path: String, bus_name: String) -> AudioStreamPlayer:
	var stream := _load_looping_audio(path)
	if stream == null:
		return null
	var p := AudioStreamPlayer.new()
	p.name = layer_name
	p.stream = stream
	p.bus = bus_name
	p.volume_db = -80.0
	add_child(p)
	_has_real_rain_audio = true
	return p


func _setup_hd_rain_players() -> void:
	var amb_bus := "Ambient" if _ambient_bus_idx >= 0 else "Master"
	_rain_drizzle_player = _make_rain_layer("RainDrizzlePlayer", "res://assets/audio/rain_drizzle.mp3", amb_bus)
	_rain_heavy_player = _make_rain_layer("RainHeavyPlayer", "res://assets/audio/rain_heavy.mp3", amb_bus)
	_rain_drops_player = _make_rain_layer("RainDropsPlayer", "res://assets/audio/rain_drops.mp3", amb_bus)
	# Window glass tapping layer routes to Master so indoor glass-patter stays crisp & cozy while outdoor storm is muffled!
	_rain_window_player = _make_rain_layer("RainWindowPlayer", "res://assets/audio/rain_window.ogg", "Master")


func _update_rain_layer(player: AudioStreamPlayer, current_gain: float, target_gain: float, dt: float, base_db: float) -> float:
	if player == null:
		return 0.0
	var next_gain := lerpf(current_gain, target_gain, minf(1.0, dt * 2.8))
	if next_gain > 0.008:
		if not player.playing:
			player.play()
		player.volume_db = linear_to_db(next_gain) + base_db
	else:
		if player.playing:
			player.stop()
		player.volume_db = -80.0
	return next_gain


func update_acoustics(
	dt: float,
	is_sheltered: bool,
	is_partially_sheltered: bool,
	weather: String,
	has_stream: bool
) -> void:
	_target_cutoff = 350.0 if is_sheltered else (1800.0 if is_partially_sheltered else 12000.0)

	# Night hush (v0.38-a): entering night collapses the daylight bed
	# (wind/stream) toward a very low floor over ~2s so knocks, roof
	# scratches and radio static cut through. Rain keeps a higher floor.
	_night_duck = lerpf(_night_duck, 0.16 if _night_mode else 1.0, minf(1.0, dt * 1.4))
	var rain_duck := lerpf(0.55, 1.0, _night_duck)

	var is_heavy := weather == "heavy_rain"
	var is_raining := weather == "rain" or is_heavy

	var wind_base := 0.42 if is_heavy else (0.28 if weather == "rain" else (0.17 if weather == "snow" else 0.20))
	_target_wind = wind_base * (0.48 if is_sheltered else (0.76 if is_partially_sheltered else 1.0)) * _night_duck

	if not is_raining or _has_real_rain_audio:
		_target_rain = 0.0
	else:
		var fallback_base := 0.28 if is_heavy else 0.18
		_target_rain = fallback_base * (0.55 if is_sheltered else (0.78 if is_partially_sheltered else 1.0)) * rain_duck

	if _has_real_rain_audio:
		var t_drizzle := 0.0
		var t_heavy := 0.0
		var t_drops := 0.0
		var t_window := 0.0
		if weather == "rain":
			t_drizzle = 0.34 if is_sheltered else (0.60 if is_partially_sheltered else 0.84)
			t_drops = 0.14 if is_sheltered else (0.38 if is_partially_sheltered else 0.56)
			t_window = 0.72 if is_sheltered else (0.35 if is_partially_sheltered else 0.0)
		elif is_heavy:
			t_drizzle = 0.24 if is_sheltered else (0.32 if is_partially_sheltered else 0.40)
			t_heavy = 0.52 if is_sheltered else (0.76 if is_partially_sheltered else 1.0)
			t_drops = 0.16 if is_sheltered else (0.36 if is_partially_sheltered else 0.50)
			t_window = 0.96 if is_sheltered else (0.52 if is_partially_sheltered else 0.0)
		_cur_drizzle_gain = _update_rain_layer(_rain_drizzle_player, _cur_drizzle_gain, t_drizzle * rain_duck, dt, -5.5)
		_cur_heavy_gain = _update_rain_layer(_rain_heavy_player, _cur_heavy_gain, t_heavy * rain_duck, dt, -3.5)
		_cur_drops_gain = _update_rain_layer(_rain_drops_player, _cur_drops_gain, t_drops * rain_duck, dt, -7.0)
		_cur_window_gain = _update_rain_layer(_rain_window_player, _cur_window_gain, t_window * rain_duck, dt, -5.0)

	if not has_stream:
		_target_stream = 0.0
	else:
		_target_stream = (0.10 if is_sheltered else (0.15 if is_partially_sheltered else 0.20)) * _night_duck

	var smooth := minf(1.0, dt * 4.5)
	_current_cutoff = lerpf(_current_cutoff, _target_cutoff, smooth)
	_current_wind = lerpf(_current_wind, _target_wind, smooth)
	_current_rain = lerpf(_current_rain, _target_rain, smooth)
	_current_stream = lerpf(_current_stream, _target_stream, smooth)

	if _lowpass_effect:
		_lowpass_effect.cutoff_hz = _current_cutoff

	_fill_ambient_buffer()
	_vinyl_gain = lerpf(_vinyl_gain, 1.0 if is_vinyl_playing else 0.0, minf(1.0, dt * 3.0))
	_fill_vinyl_buffer()
	_radio_gain = lerpf(_radio_gain, 1.0 if not _radio_channel.is_empty() else 0.0, minf(1.0, dt * 4.5))
	_fill_radio_buffer()


func set_radio_channel(channel_id: String, walkie: bool = false) -> void:
	if channel_id == _radio_channel and walkie == _radio_walkie:
		return
	_radio_channel = channel_id
	_radio_walkie = walkie and not channel_id.is_empty()
	if not channel_id.is_empty():
		_radio_time = 0.0
		_radio_hp = 0.0
		# Opening squelch burst when a walkie channel keys up.
		_radio_squelch = 1.0 if _radio_walkie else 0.0


func get_radio_channel() -> String:
	return _radio_channel


func is_radio_walkie() -> bool:
	return _radio_walkie and not _radio_channel.is_empty()


func toggle_radio_channel(channel_id: String, walkie: bool = false) -> String:
	if _radio_channel == channel_id:
		_radio_channel = ""
		_radio_walkie = false
		return ""
	_radio_channel = channel_id
	_radio_walkie = walkie and not channel_id.is_empty()
	_radio_time = 0.0
	_radio_hp = 0.0
	_radio_squelch = 1.0 if _radio_walkie else 0.0
	return _radio_channel


func stop_radio() -> void:
	_radio_channel = ""
	_radio_walkie = false
	_radio_squelch = 0.0


func set_night_mode(active: bool) -> void:
	_night_mode = active


func is_night_mode() -> bool:
	return _night_mode


func get_night_duck() -> float:
	return _night_duck


func get_last_sfx_pitch() -> float:
	return _last_sfx_pitch


func _radio_mode_for(channel: String) -> int:
	match channel:
		"radio_weather":
			return 0
		"radio_night":
			return 1
		"ch_lake":
			return 2
		"ch_snow":
			return 3
		"ch_maple":
			return 4
		"ch_coast":
			return 5
		"ch_bamboo":
			return 6
		"ch_city":
			return 7
	return 0


func _fill_radio_buffer() -> void:
	if _radio_playback == null:
		return
	var frames := _radio_playback.get_frames_available()
	if frames <= 0:
		return
	if _radio_gain < 0.002 and _radio_channel.is_empty():
		for _i in range(frames):
			_radio_playback.push_frame(Vector2.ZERO)
		return

	var mode := _radio_mode_for(_radio_channel)
	# Each station has its own warm pentatonic scale and tempo so flipping
	# channels feels like tuning across old broadcast bands.
	var scales: Array[Array] = [
		[0, 4, 7, 9, 12, 14, 16],      # weather station: bright major pentatonic
		[0, 3, 5, 7, 10, 12, 15],      # night old-town: soft minor pentatonic
		[0, 4, 7, 11, 12, 14, 16],     # lake ferry: warm major 7th
		[0, 2, 4, 7, 9, 12, 14],       # snow post: bell-like
		[0, 3, 7, 10, 12, 15, 19],     # maple orchard: mellow minor
		[0, 5, 7, 12, 14, 17, 19],     # coast lighthouse: open fifths
		[0, 2, 5, 7, 9, 12, 14],       # bamboo path: airy pentatonic
		[0, 4, 5, 7, 11, 12, 16],      # city rooftop: nostalgic major
	]
	var roots: Array[float] = [293.66, 220.0, 261.63, 329.63, 246.94, 196.0, 277.18, 233.08]
	var tempos: Array[float] = [0.62, 0.72, 0.56, 0.48, 0.66, 0.80, 0.58, 0.68]
	var scale: Array = scales[clampi(mode, 0, scales.size() - 1)]
	var root: float = roots[clampi(mode, 0, roots.size() - 1)]
	var step_len: float = tempos[clampi(mode, 0, tempos.size() - 1)]
	var inv_rate := 1.0 / _mix_rate

	for _i in range(frames):
		_radio_time += inv_rate
		# Soft band-limited tape hiss
		var white := _rng.randf_range(-1.0, 1.0)
		_radio_lp += (white - _radio_lp) * 0.10
		var sample := _radio_lp * 0.055 + sin(_radio_time * TAU * 55.0) * 0.008

		# Muffled broadcast voice murmur (formant-ish AM)
		var murmur_env := (0.5 + 0.5 * sin(_radio_time * 2.1 + float(mode))) * (0.5 + 0.5 * sin(_radio_time * 0.73 + 1.3))
		murmur_env *= 0.55 + 0.45 * sin(_radio_time * 5.3)
		sample += (sin(_radio_time * TAU * 174.0 + sin(_radio_time * 4.0) * 0.6) + 0.45 * sin(_radio_time * TAU * 348.0)) * murmur_env * 0.014

		# Gentle station melody
		var step_idx := int(floor(_radio_time / step_len))
		var t_in := fmod(_radio_time, step_len)
		var note_idx := int(abs(step_idx * 3 + mode * 2)) % scale.size()
		var semis := int(scale[note_idx])
		var f: float = root * pow(2.0, float(semis) / 12.0)
		var env := minf(1.0, t_in / 0.02) * exp(-t_in * 2.4)
		sample += (sin(_radio_time * TAU * f) + 0.22 * sin(_radio_time * TAU * f * 2.0)) * env * 0.075

		# Occasional tuning crackle
		if _rng.randf() < 0.0009:
			sample += _rng.randf_range(-0.05, 0.05)

		if _radio_walkie:
			# Walkie-talkie band-pass: strip lows/highs vs broadcast warmth,
			# add decaying squelch hiss + a soft AM flutter so voices read
			# as a keyed handset a valley away, not a studio mic.
			_radio_hp += (sample - _radio_hp) * 0.28
			var band := (sample - _radio_hp) * 1.35
			_radio_squelch = maxf(0.0, _radio_squelch - inv_rate * 2.6)
			var squelch := _rng.randf_range(-1.0, 1.0) * (0.020 + 0.09 * _radio_squelch)
			var flutter := 0.86 + 0.14 * sin(_radio_time * TAU * 7.0)
			sample = band * 0.85 * flutter + squelch * 0.5

		sample = clampf(sample * _radio_gain, -0.85, 0.85)
		_radio_playback.push_frame(Vector2(sample, sample))


func set_vinyl_playing(playing: bool) -> void:
	is_vinyl_playing = playing


func toggle_vinyl() -> bool:
	is_vinyl_playing = not is_vinyl_playing
	return is_vinyl_playing


func _fill_vinyl_buffer() -> void:
	if _vinyl_playback == null:
		return
	var frames := _vinyl_playback.get_frames_available()
	if frames <= 0:
		return
	if _vinyl_gain < 0.002 and not is_vinyl_playing:
		for _i in range(frames):
			_vinyl_playback.push_frame(Vector2.ZERO)
		return

	# Warm cozy 4-chord lo-fi progression (Dmaj7 -> Bm7 -> Gmaj7 -> A6)
	var chords: Array[Array] = [
		[293.66, 369.99, 440.00, 554.37],
		[246.94, 293.66, 369.99, 440.00],
		[196.00, 293.66, 369.99, 493.88],
		[220.00, 277.18, 329.63, 440.00],
	]
	var melody: Array[float] = [587.33, 659.25, 739.99, 554.37, 493.88, 587.33, 440.00, 493.88]
	var inv_rate := 1.0 / _mix_rate
	var bar_len := 2.6

	for _i in range(frames):
		_vinyl_time += inv_rate
		var chord_idx := int(floor(_vinyl_time / bar_len)) % chords.size()
		var bar_t := fmod(_vinyl_time, bar_len)
		var chord_env := minf(1.0, bar_t / 0.08) * exp(-bar_t * 0.72)

		var sample := 0.0
		var c: Array = chords[chord_idx]
		for f_var in c:
			var f: float = float(f_var)
			sample += (sin(_vinyl_time * TAU * f) + 0.18 * sin(_vinyl_time * TAU * f * 2.0)) * chord_env * 0.055

		# Gentle Rhodes/music-box melody note every half-bar
		var step_len := bar_len * 0.5
		var note_idx := int(floor(_vinyl_time / step_len)) % melody.size()
		var nt := fmod(_vinyl_time, step_len)
		var mel_env := minf(1.0, nt / 0.025) * exp(-nt * 2.2)
		var mf: float = melody[note_idx]
		sample += sin(_vinyl_time * TAU * mf) * mel_env * 0.075

		# Subtle warm vinyl crackle
		if _rng.randf() < 0.0018:
			sample += _rng.randf_range(-0.04, 0.04)

		sample = clampf(sample * _vinyl_gain, -0.85, 0.85)
		_vinyl_playback.push_frame(Vector2(sample, sample))


func _fill_ambient_buffer() -> void:
	if _ambient_playback == null:
		return
	var frames := _ambient_playback.get_frames_available()
	if frames <= 0:
		return

	var inv_rate := 1.0 / _mix_rate
	for _i in range(frames):
		_lfo_time += inv_rate
		var white := _rng.randf_range(-1.0, 1.0)

		# Paul Kellet pink noise approximation
		_b0 = 0.99886 * _b0 + white * 0.0555179
		_b1 = 0.99332 * _b1 + white * 0.0750759
		_b2 = 0.96900 * _b2 + white * 0.1538520
		_b3 = 0.86650 * _b3 + white * 0.3104856
		_b4 = 0.55000 * _b4 + white * 0.5329522
		_b5 = -0.7616 * _b5 - white * 0.0168980
		var pink := (_b0 + _b1 + _b2 + _b3 + _b4 + _b5 + _b6 + white * 0.5362) * 0.06
		_b6 = white * 0.115926

		# Wind: gentle LFO-modulated lowpass on pink noise
		var wind_alpha := 0.055 + 0.025 * sin(_lfo_time * TAU * 0.12)
		_wind_lp += (pink - _wind_lp) * wind_alpha
		var sample := _wind_lp * _current_wind * 2.2

		# Rain: soft high-passed white noise
		if _current_rain > 0.001:
			_rain_hp = 0.72 * (_rain_hp + white - _rain_prev)
			_rain_prev = white
			sample += _rain_hp * _current_rain * 0.42

		# Stream: babbling brook modulated mid-band pink noise
		if _current_stream > 0.001:
			var brook_mod := 0.78 + 0.22 * sin(_lfo_time * TAU * 0.42)
			_stream_lp += (pink - _stream_lp) * 0.18
			var brook := (pink - _stream_lp) * brook_mod
			sample += brook * _current_stream * 2.6

		sample = clampf(sample, -0.95, 0.95)
		_ambient_playback.push_frame(Vector2(sample, sample))


func play_door_creak(opening: bool) -> void:
	var duration := 0.44
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	var phase := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var freq := lerpf(135.0, 215.0, t / 0.36) if opening else lerpf(195.0, 118.0, t / 0.36)
		phase += TAU * freq / _mix_rate
		# Soft sawtooth-like creak
		var env := sin(clampf(t / 0.36, 0.0, 1.0) * PI) * exp(-t * 3.2)
		var val := (sin(phase) + 0.35 * sin(phase * 2.0) + 0.15 * sin(phase * 3.0)) * env * 0.14

		if not opening and t >= 0.32:
			var ct := t - 0.32
			var c_freq := lerpf(110.0, 42.0, clampf(ct / 0.10, 0.0, 1.0))
			var c_env := exp(-ct * 28.0)
			val += sin(ct * TAU * c_freq) * c_env * 0.24

		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_door_knock(count: int = 3, volume: float = 1.0) -> void:
	# Soft wooden knocks on the cabin door (night event knock_01). Each knock is
	# a short pitch-dropping thud with a faint wood resonance; volume fades
	# across repeats so a long unanswered knock sounds like it is giving up.
	var safe_count := clampi(count, 1, 5)
	var gain := clampf(volume, 0.08, 1.0)
	var spacing := 0.26
	var duration := spacing * float(safe_count) + 0.35
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		for k in range(safe_count):
			var kt := t - float(k) * spacing
			if kt >= 0.0 and kt < 0.22:
				var freq := lerpf(185.0, 58.0, clampf(kt / 0.14, 0.0, 1.0))
				var env := exp(-kt * 26.0)
				val += sin(kt * TAU * freq) * env * 0.5
				val += sin(kt * TAU * 640.0) * exp(-kt * 55.0) * 0.05
				if kt < 0.012:
					val += _rng.randf_range(-1.0, 1.0) * 0.06 * (1.0 - kt / 0.012)
		val *= gain
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_frost_creep() -> void:
	# Faint glass-frost crackle when the window-presence event starts.
	var duration := 2.2
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.08
		var env := pow(sin(u * PI), 1.5)
		var val := lp * 0.14 * env
		if _rng.randf() < 0.0016:
			val += _rng.randf_range(-1.0, 1.0) * 0.10 * env
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_roof_scratch(volume: float = 1.0) -> void:
	# Muffled overhead wood-shingle scraping and dry ceiling dust patters (scratch_roof).
	var gain := clampf(volume, 0.1, 1.0)
	var duration := 1.85
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	var bp := 0.0
	var strokes: Array[float] = [0.06, 0.54, 1.12]
	for i in range(samples):
		var t := float(i) / _mix_rate
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.09
		bp += (lp - bp) * 0.16
		var grain := lp - bp
		var val := 0.0
		for idx in range(strokes.size()):
			var st := t - strokes[idx]
			if st >= 0.0 and st < 0.36:
				var u := st / 0.36
				var env := sin(u * PI) * (0.75 + 0.25 * sin(st * TAU * 19.0))
				var thud := sin(st * TAU * lerpf(135.0, 74.0, u)) * exp(-st * 11.0) * 0.14
				val += (grain * 0.32 * env + thud)
		if _rng.randf() < 0.0012:
			val += _rng.randf_range(-1.0, 1.0) * 0.05
		val *= gain
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_radio_static_burst(volume: float = 1.0) -> void:
	# Shortwave white-noise hiss with a slowly drifting heterodyne carrier (radio_static).
	var gain := clampf(volume, 0.1, 1.0)
	var duration := 2.4
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	var phase := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var env := minf(1.0, t / 0.12) * minf(1.0, (duration - t) / 0.28)
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.24
		var carrier_f := 760.0 + sin(t * 2.7) * 140.0 + sin(t * 7.3) * 28.0
		phase += TAU * carrier_f / _mix_rate
		var hiss := lp * 0.19
		var whistle := sin(phase) * 0.045 * (0.55 + 0.45 * sin(t * 4.2))
		var crackle := _rng.randf_range(-1.0, 1.0) * 0.11 if _rng.randf() < 0.0025 else 0.0
		var val := (hiss + whistle + crackle) * env * gain * (0.85 + 0.15 * sin(u * PI))
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_pickup() -> void:
	var duration := 0.30
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	var notes: Array[float] = [440.0, 587.33]
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		for idx in range(notes.size()):
			var nt := t - float(idx) * 0.065
			if nt >= 0.0:
				var env := minf(1.0, nt / 0.015) * exp(-nt * 12.0)
				val += sin(nt * TAU * notes[idx]) * env * 0.15
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_build() -> void:
	var duration := 1.05
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	var chord: Array[float] = [293.66, 369.99, 440.0, 587.33]
	var hit_offsets: Array[float] = [0.0, 0.14]
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0

		# Two soft wooden hammer thuds
		for offset: float in hit_offsets:
			var ht: float = t - offset
			if ht >= 0.0 and ht < 0.14:
				var hf: float = lerpf(145.0, 52.0, ht / 0.14)
				val += sin(ht * TAU * hf) * exp(-ht * 24.0) * 0.26

		# Warm resolving D-major chime
		for idx in range(chord.size()):
			var ct := t - (0.26 + float(idx) * 0.04)
			if ct >= 0.0:
				var env := minf(1.0, ct / 0.04) * exp(-ct * 4.2)
				val += sin(ct * TAU * chord[idx]) * env * 0.09

		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_wind_chime(soft: bool = false) -> void:
	var duration := 1.65
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	var scale_notes: Array[float] = [587.33, 659.25, 739.99, 880.0, 1174.66, 1318.51]
	var chosen: Array[float] = []
	var offsets: Array[float] = []
	var note_count := 3 if soft else 4
	for k in range(note_count):
		chosen.append(scale_notes[_rng.randi_range(0, scale_notes.size() - 1)])
		offsets.append(float(k) * _rng.randf_range(0.09, 0.16))

	var gain := 0.045 if soft else 0.095
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		for idx in range(chosen.size()):
			var nt: float = t - offsets[idx]
			if nt >= 0.0:
				var f: float = chosen[idx]
				var env := minf(1.0, nt / 0.008) * exp(-nt * 2.8)
				var overtone := sin(nt * TAU * f * 2.756) * 0.22 * exp(-nt * 6.0)
				val += (sin(nt * TAU * f) + overtone) * env * gain
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_sit_down(sitting: bool) -> void:
	var duration := 0.22
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in range(samples):
		var t := float(i) / _mix_rate
		var freq := lerpf(160.0, 95.0, t / duration) if sitting else lerpf(110.0, 185.0, t / duration)
		var env := sin(clampf(t / duration, 0.0, 1.0) * PI) * exp(-t * 8.0)
		var val := sin(t * TAU * freq) * env * 0.12
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_switch_click(on: bool) -> void:
	var duration := 0.11
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	# Slight per-click pitch/noise variation (v0.38-a) so repeated light
	# and latch clicks stay mechanical rather than identical samples.
	var f0 := (680.0 if on else 460.0) * _rng.randf_range(0.93, 1.09)
	var tick_gain := _rng.randf_range(0.05, 0.13)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var env := exp(-t * 48.0)
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.45
		var val := sin(t * TAU * f0) * env * 0.18 + (white - lp) * exp(-t * 85.0) * tick_gain
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data, _rng.randf_range(0.96, 1.05))


func play_jump() -> void:
	var duration := 0.13
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var freq := lerpf(135.0, 290.0, u)
		var env := sin(u * PI) * exp(-t * 10.0)
		var air := (_rng.randf() * 2.0 - 1.0) * 0.035 * env
		var val := (sin(t * TAU * freq) * 0.11 + air) * env
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_land(impact: float = 0.6) -> void:
	var duration := 0.14
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var gain := clampf(impact, 0.25, 1.0) * 0.18

	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var freq := lerpf(118.0, 52.0, u)
		var env := exp(-t * 28.0)
		var grit := (_rng.randf() * 2.0 - 1.0) * 0.04 * exp(-t * 36.0)
		var val := (sin(t * TAU * freq) * gain + grit) * env
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_guitar_chord() -> void:
	var duration := 1.15
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	# Warm acoustic guitar arpeggio strum (Gmaj7 / Cadd9 alternating)
	var notes: Array[float] = [196.0, 246.94, 293.66, 369.99, 493.88] if _rng.randf() > 0.5 else [261.63, 329.63, 392.00, 493.88, 587.33]
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		for idx in range(notes.size()):
			var delay := float(idx) * 0.055
			if t >= delay:
				var nt := t - delay
				var f: float = notes[idx]
				var env := minf(1.0, nt / 0.008) * exp(-nt * 2.8)
				val += (sin(nt * TAU * f) + 0.42 * sin(nt * TAU * f * 2.0) + 0.18 * sin(nt * TAU * f * 3.0)) * env * 0.095
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_water_pour() -> void:
	var duration := 0.52
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	var lp := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var env := sin(u * PI)
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.24
		var bubble := sin(t * TAU * lerpf(520.0, 960.0, u)) * 0.06
		var val := (lp * 0.20 + bubble) * env
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_fishing_splash(is_bite: bool = false) -> void:
	var duration := 0.36 if is_bite else 0.28
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	var lp := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var env := exp(-t * (8.0 if is_bite else 12.0))
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.30
		var plop_f := lerpf(420.0, 780.0, u) if is_bite else lerpf(280.0, 150.0, u)
		var val := (lp * 0.24 + sin(t * TAU * plop_f) * 0.16) * env
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_camera_shutter() -> void:
	var duration := 0.16
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in range(samples):
		var t := float(i) / _mix_rate
		var click1 := exp(-t * 95.0) * (_rng.randf_range(-1.0, 1.0) * 0.26 + sin(t * TAU * 1400.0) * 0.14)
		var click2 := 0.0
		if t > 0.065:
			var t2 := t - 0.065
			click2 = exp(-t2 * 85.0) * (_rng.randf_range(-1.0, 1.0) * 0.20 + sin(t2 * TAU * 1050.0) * 0.12)
		var s16 := int(clampf(click1 + click2, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_sleigh_bells() -> void:
	var duration := 1.45
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	var freqs: Array[float] = [2637.0, 3136.0, 3520.0, 4186.0, 5274.0]
	var shake_times: Array[float] = [0.0, 0.22, 0.44, 0.72, 0.94, 1.16]
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		for st: float in shake_times:
			if t >= st and t < st + 0.24:
				var dt := t - st
				var env := minf(1.0, dt / 0.008) * exp(-dt * 15.0)
				var jingle := 0.0
				for f: float in freqs:
					jingle += sin(dt * TAU * f)
				var shimmer := _rng.randf_range(-0.18, 0.18)
				val += (jingle * 0.045 + shimmer * 0.08) * env
		var overall := sin(clampf(t / duration, 0.0, 1.0) * PI)
		var s16 := int(clampf(val * (0.45 + 0.55 * overall), -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_christmas_chime() -> void:
	# Gentle music-box phrase ("Jingle Bells" opening motif: E5 E5 E5 | E5 G5 C5 D5 E5)
	var duration := 2.15
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	var notes: Array[float] = [659.25, 659.25, 659.25, 659.25, 783.99, 523.25, 587.33, 659.25]
	var times: Array[float] = [0.0, 0.20, 0.40, 0.76, 0.96, 1.16, 1.38, 1.56]
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		for idx in range(notes.size()):
			var st: float = times[idx]
			if t >= st:
				var nt := t - st
				if nt < 0.75:
					var f: float = notes[idx]
					var env := minf(1.0, nt / 0.006) * exp(-nt * 4.8)
					val += (sin(nt * TAU * f) + 0.35 * sin(nt * TAU * f * 2.0) + 0.12 * sin(nt * TAU * f * 3.0)) * env * 0.11
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_gift_open() -> void:
	# Sparkly ascending holiday harp arpeggio (C5 - E5 - G5 - B5 - C6 - E6)
	var duration := 0.95
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	var notes: Array[float] = [523.25, 659.25, 783.99, 987.77, 1046.50, 1318.51]
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		for idx in range(notes.size()):
			var st := float(idx) * 0.075
			if t >= st:
				var nt := t - st
				var f: float = notes[idx]
				var env := minf(1.0, nt / 0.006) * exp(-nt * 4.4)
				val += (sin(nt * TAU * f) + 0.30 * sin(nt * TAU * f * 2.0)) * env * 0.105
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_walkie_squelch(opening: bool = true) -> void:
	# PTT key-up/down: a mechanical "ka-da" click wrapped in a short
	# static gate burst, so walkie lines audibly key before they speak.
	var duration := 0.18
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	var click_freq := _rng.randf_range(1500.0, 2100.0)
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.5
		var gate := (white - lp) * 0.20 * exp(-t * 16.0)
		var click := sin(t * TAU * click_freq) * exp(-t * 55.0) * 0.16
		var tail := 0.0
		if not opening:
			tail = sin(t * TAU * 920.0) * exp(-t * 30.0) * 0.05 * (1.0 - u * 0.5)
		var val := (gate + click + tail) * (0.7 + 0.3 * sin(t * TAU * 31.0))
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data, _rng.randf_range(0.94, 1.08))


func play_breaker_clunk() -> void:
	# Heavy breaker throw for 拉闸通电: low mechanical thud + latch click,
	# then a brief mains-hum swell as the lamps come alive (no spike).
	var duration := 0.60
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var thud_freq := _rng.randf_range(150.0, 175.0)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.4
		var thud := sin(t * TAU * lerpf(thud_freq, 58.0, clampf(t / 0.30, 0.0, 1.0))) * exp(-t * 13.0) * 0.42
		var latch := (white - lp) * exp(-t * 60.0) * 0.22
		var hum_env := 0.0
		if t > 0.09:
			hum_env = minf(1.0, (t - 0.09) / 0.06) * exp(-(t - 0.09) * 5.5)
		var hum := (sin(t * TAU * 50.0) * 0.6 + sin(t * TAU * 100.0) * 0.3) * hum_env * 0.10
		var val := thud + latch + hum
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data, _rng.randf_range(0.96, 1.04))


func play_delivery_sting() -> void:
	# Warm resolving motif on delivery / first beacon light (blueprint
	# §11.2: no looped BGM — one short earned sting). Gentle D-major
	# pentatonic ascent with a soft pad tail, well under any peak.
	var duration := 2.8
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var notes: Array[float] = [293.66, 369.99, 440.0, 587.33, 739.99]
	var jitter := _rng.randf_range(0.99, 1.02)
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		for idx in range(notes.size()):
			var nt := t - float(idx) * 0.16
			if nt >= 0.0:
				var env := minf(1.0, nt / 0.05) * exp(-nt * 1.9)
				val += sin(nt * TAU * notes[idx] * jitter) * env * 0.075
				val += sin(nt * TAU * notes[idx] * jitter * 2.0) * env * 0.018
		var pad_env := minf(1.0, t / 0.5) * exp(-maxf(t - 0.6, 0.0) * 1.4)
		val += (sin(t * TAU * 293.66 * jitter) + sin(t * TAU * 440.0 * jitter) * 0.7) * pad_env * 0.030
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_tool_hit(tool_id: String, pitch: float = 1.0) -> void:
	var duration := 0.22
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	# ASMR variation (v0.38-a): per-strike tone/noise jitter on top of the
	# caller's step progression so repeated hammering never sounds canned.
	var tone_jitter := _rng.randf_range(0.94, 1.07)
	var noise_gain := _rng.randf_range(0.78, 1.28)

	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		if tool_id == "axe":
			# Crisp woody chop thud + splinter crack
			var thud := sin(t * TAU * (135.0 * tone_jitter - t * 240.0)) * exp(-t * 24.0) * 0.42
			var crack := _rng.randf_range(-1.0, 1.0) * exp(-t * 42.0) * 0.28 * noise_gain
			val = thud + crack
		elif tool_id == "pickaxe":
			# Bright metallic clink + stone chip
			var clink := (sin(t * TAU * 1480.0 * tone_jitter) * 0.24 + sin(t * TAU * 2310.0 * tone_jitter) * 0.16) * exp(-t * 18.0)
			var chip := _rng.randf_range(-1.0, 1.0) * exp(-t * 36.0) * 0.20 * noise_gain
			val = clink + chip
		else:
			# Crowbar metallic pry crunch
			var clang := (sin(t * TAU * 620.0 * tone_jitter) * 0.22 + sin(t * TAU * 990.0 * tone_jitter) * 0.18) * exp(-t * 20.0)
			var scrape := _rng.randf_range(-1.0, 1.0) * exp(-t * 28.0) * 0.22 * noise_gain
			val = clang + scrape
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data, pitch)


func play_storm_alert() -> void:
	var duration := 0.34
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in range(samples):
		var t := float(i) / _mix_rate
		var f := 760.0 if t < 0.14 else 560.0
		var env := minf(1.0, t / 0.01) * exp(-fmod(t, 0.16) * 14.0)
		var val := sin(t * TAU * f) * env * 0.20
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	_play_pcm_wav(data)


func play_cat_meow() -> void:
	# Soft two-syllable kitten meow with gentle pitch arc
	var duration := 0.62
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var base := 560.0
		if u < 0.45:
			base = lerpf(520.0, 780.0, u / 0.45)
		else:
			base = lerpf(780.0, 470.0, (u - 0.45) / 0.55)
		base += sin(t * TAU * 5.5) * 16.0
		phase += base / _mix_rate
		var env := sin(clampf(u, 0.0, 1.0) * PI)
		env *= 0.55 + 0.45 * (1.0 - u)
		var val := (sin(phase * TAU) * 0.55 + sin(phase * TAU * 2.0) * 0.22 + sin(phase * TAU * 3.0) * 0.08) * env * 0.20
		# Breathy 'mrr' onset
		if t < 0.09:
			val += _rng.randf_range(-1.0, 1.0) * 0.05 * (1.0 - t / 0.09)
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_cat_hiss(volume: float = 1.0) -> void:
	# Tense, airy feline hiss (no jump-scare spike): high-passed breath + low throat rasp.
	var vol := clampf(volume, 0.1, 1.5)
	var duration := 0.46
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	var hp_prev := 0.0
	var phase := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var env := minf(1.0, u / 0.12) * pow(maxf(0.0, 1.0 - u), 1.35)
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.55
		var hiss := (white - lp) - hp_prev * 0.25
		hp_prev = white - lp
		var growl_freq := lerpf(190.0, 145.0, u)
		phase += growl_freq / _mix_rate
		var rasp := sin(phase * TAU) * 0.22 + sin(phase * TAU * 2.0) * 0.12
		var val := (hiss * 0.24 + rasp * 0.07) * env * vol
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_paper_rustle() -> void:
	var duration := 0.26
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.42
		var env := sin(u * PI) * (0.6 + 0.4 * sin(t * TAU * 22.0))
		var val := (white - lp) * 0.055 * env + sin(t * TAU * 660.0) * 0.025 * sin(u * PI)
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_mop_scrub(rolling: bool = false) -> void:
	# Wet cloth swish with a randomized pitch so repeated scrubs stay lively.
	var duration := 0.52 if rolling else 0.24
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var band := 0.0
	var band2 := 0.0
	var pitch_bias := _rng.randf_range(0.86, 1.22)
	# Second ASMR layer per stroke (v0.38-a): foam hiss on the roller,
	# deeper wet body on the mop — both re-rolled every stroke.
	var layer_gain := _rng.randf_range(0.65, 1.25)
	var foam_gain := _rng.randf_range(0.5, 1.2)
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var white := _rng.randf_range(-1.0, 1.0)
		band += (white - band) * 0.36
		band2 += (band - band2) * 0.12
		var env := sin(u * PI) * (0.55 + 0.45 * sin(t * TAU * 7.0 * pitch_bias))
		var wet := band2 * 0.34 * layer_gain + band * 0.05
		var squeak := sin(t * TAU * 1240.0 * pitch_bias) * 0.012 * exp(-t * 14.0)
		if rolling:
			squeak = 0
			env = sin(u * PI) * (0.8 + 0.2 * sin(t * TAU * 22 * pitch_bias))
			wet += (white - band) * 0.045 * foam_gain
		var val := (wet + squeak) * env * 0.72
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_stain_clean() -> void:
	# Bright "sparkle" pop when one grime spot finishes dissolving; random pitch per spot.
	var duration := 0.34
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var root_hz := _rng.randf_range(1180.0, 1520.0)
	var notes: Array[float] = [root_hz, root_hz * 1.5]
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		var pop := sin(t * TAU * (260.0 - t * 180.0)) * exp(-t * 38.0) * 0.18
		val += pop
		for idx in range(notes.size()):
			var nt := t - float(idx) * 0.055
			if nt >= 0.0:
				var env := minf(1.0, nt / 0.006) * exp(-nt * 16.0)
				val += sin(nt * TAU * notes[idx]) * env * 0.11
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_stain_chain_finish() -> void:
	# Clean finishing sparkle once >=90% grime triggers the auto-clear chain.
	var duration := 0.85
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var notes: Array[float] = [1174.66, 1479.98, 1760.0, 2349.32]
	for i in range(samples):
		var t := float(i) / _mix_rate
		var val := 0.0
		for idx in range(notes.size()):
			var nt := t - float(idx) * 0.085
			if nt >= 0.0:
				var env := minf(1.0, nt / 0.01) * exp(-nt * 5.2)
				val += sin(nt * TAU * notes[idx]) * env * 0.085
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func play_prop_grab() -> void:
	var duration := 0.18
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	# Two-layer grab (v0.38-a): cloth/body thump + a randomised rattle
	# tick so each handful of trash lifts differently.
	var lp_alpha := _rng.randf_range(0.13, 0.26)
	var rattle_freq := _rng.randf_range(700.0, 1500.0)
	var rattle_gain := _rng.randf_range(0.02, 0.07)
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * lp_alpha
		var env := sin(u * PI)
		var val := lp * 0.42 * env * (0.7 + 0.3 * sin(t * TAU * 28.0))
		val += sin(t * TAU * rattle_freq) * exp(-t * 26.0) * rattle_gain
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data, _rng.randf_range(0.90, 1.14))


func play_prop_drop() -> void:
	var duration := 0.26
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var pitch := _rng.randf_range(0.9, 1.12)
	for i in range(samples):
		var t := float(i) / _mix_rate
		var thud := sin(t * TAU * (110.0 * pitch - t * 190.0)) * exp(-t * 22.0) * 0.46
		var rattle := _rng.randf_range(-1.0, 1.0) * exp(-t * 46.0) * 0.16
		var val := thud + rattle
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data, _rng.randf_range(0.94, 1.08))


func play_prop_throw() -> void:
	var duration := 0.2
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	var whoosh_freq := _rng.randf_range(165.0, 225.0)
	var whoosh_alpha := _rng.randf_range(0.24, 0.38)
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var white := _rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * whoosh_alpha
		var env := sin(u * PI)
		var val := lp * 0.3 * env + sin(t * TAU * whoosh_freq) * 0.08 * env
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data, _rng.randf_range(0.92, 1.18))


func play_radio_tune() -> void:
	# Broadcast tuning sweep (v0.38-a): randomised landing pitch + static
	# wash so channel-hopping feels like sliding a dial, never identical.
	var duration := 0.22
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var sweep_end := _rng.randf_range(760.0, 980.0)
	var static_gain := _rng.randf_range(0.09, 0.16)
	for i in range(samples):
		var t := float(i) / _mix_rate
		var u := t / duration
		var white := _rng.randf_range(-1.0, 1.0)
		var sweep := sin(t * TAU * lerpf(420.0, sweep_end, u)) * 0.16
		var env := minf(1.0, t / 0.01) * exp(-t * 9.0)
		var val := (white * static_gain + sweep) * env
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data, _rng.randf_range(0.97, 1.05))


func play_thunder(volume: float = 1.0) -> void:
	# Distant rolling thunder: low rumble with a quick crackle onset and a long
	# filtered tail. Pitch-randomised per strike so repeats don't sound canned.
	var duration := 2.6
	var samples := int(_mix_rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var lp := 0.0
	var lp2 := 0.0
	var crack := 0.0
	var crack_phase := _rng.randf_range(0.0, 0.18)
	for i in range(samples):
		var t := float(i) / _mix_rate
		var white := _rng.randf_range(-1.0, 1.0)
		# Two-stage low-pass for a deep rolling rumble
		lp += (white - lp) * 0.022
		lp2 += (lp - lp2) * 0.10
		var env := minf(1.0, t / 0.04) * exp(-t * 1.35) * (0.65 + 0.35 * sin(t * 5.2 + 0.7))
		var crackle := 0.0
		if t > crack_phase and t < crack_phase + 0.22:
			crack += (white - crack) * 0.55
			crackle = crack * exp(-(t - crack_phase) * 14.0) * 0.55
		var val := (lp2 * 4.2 * env + crackle * env) * 0.62 * volume
		var s16 := int(clampf(val, -1.0, 1.0) * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	_play_pcm_wav(data)


func _play_pcm_wav(pcm_data: PackedByteArray, pitch: float = 1.0) -> void:
	_last_sfx_pitch = pitch
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(_mix_rate * pitch)
	wav.stereo = false
	wav.data = pcm_data

	# Prefer an idle lane so same-frame chains (delivery sting etc.)
	# never overwrite a sound that just started; only when every lane
	# is busy does the oldest lane get replaced.
	var player := _sfx_player
	if player.playing:
		player = _sfx_player_2
	if player.playing:
		player = _sfx_player_3
	if player.playing:
		player = _sfx_player
	player.stream = wav
	player.play()
