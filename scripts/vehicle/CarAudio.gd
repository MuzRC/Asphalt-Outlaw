extends Node3D
class_name CarAudio

# Patch 6.30b + Fasa D1: Multi-Profile Procedural Vehicle Audio Engine (Zero External Audio Files)
# Profiles:
#   - v6_sport     : Lotus Evora S (Exotic high-revving V6 + supercharger whine + exhaust pops)
#   - v8_raptor / v8_truck : Ford F-150 & SVT Raptor (Deep throaty crossplane V8 rumble)
#   - diesel_van / heavy_diesel : Toyota Hiace & Kenworth W900 (Heavy diesel chug + turbo spool)
#   - jdm_i4       : Mitsubishi Galant 1993 (Agile sporty 4-cylinder rasp + shift pops)

var car: CarPhysics
var engine_player: AudioStreamPlayer
var whine_player: AudioStreamPlayer
var nos_player: AudioStreamPlayer
var pop_player: AudioStreamPlayer
var skid_player: AudioStreamPlayer
var crash_player: AudioStreamPlayer

var _engine_streams: Dictionary = {} # profile_group -> AudioStreamWAV
var _active_profile: String = "jdm_i4"
var _pitch_min: float = 0.72
var _pitch_max: float = 2.25
var _whine_mode: int = 0 # 0 = off, 1 = supercharger (V6 Lotus), 2 = turbo spool (Diesel/JDM)
var _allows_pop: bool = true

var audio_enabled: bool = true
var driver_occupied: bool = true
var master_volume: float = 0.85
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 63002
	car = get_parent() as CarPhysics
	_bake_all_engine_profiles()
	_setup_audio_players()

	if car != null:
		car.vehicle_impacted.connect(_on_vehicle_impacted)
		car.sound_profile_changed.connect(_apply_sound_profile)
		car.exhaust_pop_triggered.connect(_on_exhaust_pop)
		_apply_sound_profile(car.sound_profile)

	_apply_settings(GameConfig.settings)
	if not GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.connect(_apply_settings)


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.disconnect(_apply_settings)


func set_driver_occupied(occupied: bool) -> void:
	driver_occupied = occupied


func _apply_settings(cfg: Dictionary) -> void:
	audio_enabled = bool(cfg.get("audio_enabled", true))
	master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)
	if not audio_enabled:
		_stop_all_loops()
	else:
		_ensure_loops_playing()


func _stop_all_loops() -> void:
	if engine_player != null and engine_player.playing:
		engine_player.stop()
	if whine_player != null and whine_player.playing:
		whine_player.stop()
	if nos_player != null and nos_player.playing:
		nos_player.stop()
	if skid_player != null and skid_player.playing:
		skid_player.stop()
	if crash_player != null and crash_player.playing:
		crash_player.stop()
	if pop_player != null and pop_player.playing:
		pop_player.stop()


func _ensure_loops_playing() -> void:
	if engine_player != null and not engine_player.playing:
		engine_player.play()
	if whine_player != null and not whine_player.playing:
		whine_player.play()
	if nos_player != null and not nos_player.playing:
		nos_player.play()
	if skid_player != null and not skid_player.playing:
		skid_player.play()


func _apply_sound_profile(profile_name: String) -> void:
	_active_profile = profile_name if profile_name != "" else "jdm_i4"
	var stream_key: String = "jdm_i4"

	if _active_profile == "v6_sport":
		stream_key = "v6_sport"
		_pitch_min = 0.78
		_pitch_max = 2.62
		_whine_mode = 1 # Supercharger whine
		_allows_pop = true
	elif _active_profile == "v8_raptor" or _active_profile == "v8_truck":
		stream_key = "v8_rumble"
		_pitch_min = 0.64 if _active_profile == "v8_raptor" else 0.60
		_pitch_max = 2.05 if _active_profile == "v8_raptor" else 1.88
		_whine_mode = 0
		_allows_pop = (_active_profile == "v8_raptor")
	elif _active_profile == "diesel_van" or _active_profile == "heavy_diesel":
		stream_key = "diesel"
		_pitch_min = 0.56 if _active_profile == "heavy_diesel" else 0.66
		_pitch_max = 1.48 if _active_profile == "heavy_diesel" else 1.72
		_whine_mode = 2 # Diesel turbo spool
		_allows_pop = false
	else:
		stream_key = "jdm_i4"
		_pitch_min = 0.74
		_pitch_max = 2.30
		_whine_mode = 2 # Subtle JDM turbo spool
		_allows_pop = true

	if engine_player != null and _engine_streams.has(stream_key):
		var target_stream: AudioStreamWAV = _engine_streams[stream_key] as AudioStreamWAV
		if engine_player.stream != target_stream:
			engine_player.stream = target_stream
			if audio_enabled:
				engine_player.play()


func _make_loop_wav(samples: PackedFloat32Array, mix_rate: int) -> AudioStreamWAV:
	var count: int = samples.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var pcm: int = clampi(int(round(clampf(samples[i], -1.0, 1.0) * 30500.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


func _bake_engine_jdm_i4() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var count: int = 8192
	var c: float = 40.0 # Integer cycles -> seamless zero-click loop
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(count)
		var s: float = 0.0
		s += sin(t * TAU * c) * 0.34
		s += sin(t * TAU * c * 2.0) * 0.40
		s += sin(t * TAU * c * 3.0) * 0.22
		s += sin(t * TAU * c * 4.0) * 0.18
		s += sin(t * TAU * c * 6.0) * 0.11
		s += sin(t * TAU * c * 8.0) * 0.06
		buf[i] = tanh(s * 1.48)
	return _make_loop_wav(buf, mix_rate)


func _bake_engine_v6_sport() -> AudioStreamWAV:
	# Exotic Lotus Evora S 3.5L Supercharged V6 harmonic profile (musical 3rd/6th/9th orders + crisp exhaust bark)
	var mix_rate: int = 22050
	var count: int = 8192
	var c: float = 36.0 # Integer base (half-order = 18, 1.5x = 54, 3x = 108 -> all exact integers!)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(count)
		var pulse: float = 0.90 + 0.10 * sin(t * TAU * 18.0)
		var s: float = 0.0
		s += sin(t * TAU * c) * 0.26
		s += sin(t * TAU * c * 1.5) * 0.42 # Signature V6 firing order
		s += sin(t * TAU * c * 3.0) * 0.38 # Exotic upper-mid howl
		s += sin(t * TAU * c * 4.5) * 0.24
		s += sin(t * TAU * c * 6.0) * 0.17
		s += sin(t * TAU * c * 9.0) * 0.09
		buf[i] = tanh(s * pulse * 1.55)
	return _make_loop_wav(buf, mix_rate)


func _bake_engine_v8_rumble() -> AudioStreamWAV:
	# Deep crossplane V8 burble for Ford F-150 & SVT Raptor
	var mix_rate: int = 22050
	var count: int = 8192
	var c: float = 28.0 # Low bass fundamental
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(count)
		# Uneven crossplane firing modulation (7 cycles = burble)
		var lope: float = 0.80 + 0.20 * sin(t * TAU * 7.0)
		var s: float = 0.0
		s += sin(t * TAU * c) * 0.50
		s += sin(t * TAU * c * 1.5) * 0.34
		s += sin(t * TAU * c * 2.0) * 0.32
		s += sin(t * TAU * c * 3.0) * 0.22
		s += sin(t * TAU * c * 4.0) * 0.18
		s += sin(t * TAU * c * 5.0) * 0.10
		buf[i] = tanh(s * lope * 1.65)
	return _make_loop_wav(buf, mix_rate)


func _bake_engine_diesel() -> AudioStreamWAV:
	# Heavy torquey diesel clatter for Toyota Hiace & Kenworth W900
	var mix_rate: int = 22050
	var count: int = 8192
	var c: float = 22.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 63011
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var knock_env: float = pow(0.5 + 0.5 * sin(t * TAU * c * 2.0), 4.0)
		var grit: float = rng.randf_range(-0.32, 0.32)
		lp = lp * 0.78 + grit * 0.22
		var s: float = sin(t * TAU * c) * 0.52 + sin(t * TAU * c * 2.0) * 0.34 + sin(t * TAU * c * 3.0) * 0.18
		s += lp * 0.55 + knock_env * 0.20 * sin(t * TAU * c * 9.0)
		buf[i] = tanh(s * 1.50)
	return _make_loop_wav(buf, mix_rate)


func _bake_whine_wav() -> AudioStreamWAV:
	# Pure high-harmonic supercharger / turbo spool tone
	var mix_rate: int = 22050
	var count: int = 4096
	var c: float = 136.0 # ~732 Hz base, sweeps up to ~1900 Hz with RPM
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(count)
		var s: float = sin(t * TAU * c) * 0.65 + sin(t * TAU * c * 2.0) * 0.25 + sin(t * TAU * c * 3.0) * 0.10
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_loop_wav(buf, mix_rate)


func _bake_nos_wav() -> AudioStreamWAV:
	# Seamless rushing jet/nitrous boost whoosh + low rocket rumble
	var mix_rate: int = 11025
	var count: int = 11025
	var xfade: int = 800
	var rng := RandomNumberGenerator.new()
	rng.seed = 63022
	var raw := PackedFloat32Array()
	raw.resize(count + xfade)
	var lp_low: float = 0.0
	var lp_mid: float = 0.0
	for i in range(count + xfade):
		var w: float = rng.randf_range(-1.0, 1.0)
		lp_low = lp_low * 0.90 + w * 0.10
		lp_mid = lp_mid * 0.55 + w * 0.45
		var hiss: float = (w - lp_mid) * 0.42
		var t_s: float = float(i) / float(mix_rate)
		var jet_tone: float = sin(t_s * TAU * 185.0) * 0.16 + sin(t_s * TAU * 370.0) * 0.10
		raw[i] = tanh((lp_low * 1.65 + lp_mid * 0.55 + hiss + jet_tone) * 1.35)

	var out_buf := PackedFloat32Array()
	out_buf.resize(count)
	for i in range(count):
		var s: float = raw[i]
		if i < xfade:
			var a: float = float(i) / float(xfade)
			s = lerpf(raw[count + i], s, a)
		out_buf[i] = s
	return _make_loop_wav(out_buf, mix_rate)


func _bake_exhaust_pop_wav() -> AudioStreamWAV:
	# Crisp dual sport-exhaust backfire crackle (0.22s one-shot)
	var mix_rate: int = 11025
	var count: int = 2425
	var rng := RandomNumberGenerator.new()
	rng.seed = 63033
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(count)
		var p1: float = exp(-t * 28.0)
		var p2: float = exp(-maxf(t - 0.34, 0.0) * 32.0) if t >= 0.34 else 0.0
		var env: float = clampf(p1 + p2 * 0.72, 0.0, 1.0)
		var crack: float = rng.randf_range(-0.95, 0.95)
		var boom: float = sin(t * TAU * 48.0) * 0.52
		var s: float = tanh((crack * 0.72 + boom) * env * 1.8)
		var pcm: int = clampi(int(round(s * 30500.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _create_baked_skid_wav() -> AudioStreamWAV:
	var mix_rate: int = 11025
	var sample_count: int = 4096
	var rng := RandomNumberGenerator.new()
	rng.seed = 31415
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var screech: float = sin(t * TAU * 340.0) * 0.35 + sin(t * TAU * 512.0) * 0.28
		var grit: float = rng.randf_range(-0.35, 0.35)
		var s: float = clampf(screech + grit, -1.0, 1.0)
		var pcm: int = clampi(int(round(s * 26000.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	wav.data = data
	return wav


func _create_baked_crash_wav() -> AudioStreamWAV:
	var mix_rate: int = 11025
	var sample_count: int = 4000
	var rng := RandomNumberGenerator.new()
	rng.seed = 80899
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var env: float = pow(1.0 - t, 2.2)
		var thud: float = sin(t * TAU * (26.0 - t * 14.0)) * 0.65 * pow(1.0 - t, 3.2)
		var clang: float = (sin(t * TAU * 145.0) * 0.25 + sin(t * TAU * 238.0) * 0.20) * env
		var crunch: float = rng.randf_range(-0.65, 0.65) * env
		var s: float = tanh((thud + clang + crunch) * 1.65)
		var pcm: int = clampi(int(round(s * 31000.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _bake_all_engine_profiles() -> void:
	_engine_streams.clear()
	_engine_streams["jdm_i4"] = _bake_engine_jdm_i4()
	_engine_streams["v6_sport"] = _bake_engine_v6_sport()
	_engine_streams["v8_rumble"] = _bake_engine_v8_rumble()
	_engine_streams["diesel"] = _bake_engine_diesel()


func _setup_audio_players() -> void:
	engine_player = AudioStreamPlayer.new()
	engine_player.volume_db = -2.0
	engine_player.stream = _engine_streams["jdm_i4"] as AudioStreamWAV
	add_child(engine_player)
	engine_player.play()

	whine_player = AudioStreamPlayer.new()
	whine_player.volume_db = -60.0
	whine_player.stream = _bake_whine_wav()
	add_child(whine_player)
	whine_player.play()

	nos_player = AudioStreamPlayer.new()
	nos_player.volume_db = -60.0
	nos_player.stream = _bake_nos_wav()
	add_child(nos_player)
	nos_player.play()

	pop_player = AudioStreamPlayer.new()
	pop_player.volume_db = 0.0
	pop_player.stream = _bake_exhaust_pop_wav()
	add_child(pop_player)

	skid_player = AudioStreamPlayer.new()
	skid_player.volume_db = -55.0
	skid_player.stream = _create_baked_skid_wav()
	add_child(skid_player)
	skid_player.play()

	crash_player = AudioStreamPlayer.new()
	crash_player.stream = _create_baked_crash_wav()
	crash_player.volume_db = 2.0
	add_child(crash_player)


func _on_exhaust_pop(intensity: float) -> void:
	if (car != null and car.is_engine_dead) or not _allows_pop or not audio_enabled or master_volume <= 0.01 or pop_player == null:
		return
	var vol_offset_db: float = linear_to_db(maxf(master_volume, 0.02))
	var base_db: float = lerpf(-7.5, -1.0, clampf(intensity, 0.0, 1.0))
	if _active_profile == "v6_sport":
		base_db += 1.5
		pop_player.pitch_scale = _rng.randf_range(1.06, 1.24)
	elif _active_profile == "v8_raptor":
		pop_player.pitch_scale = _rng.randf_range(0.76, 0.92)
	else:
		pop_player.pitch_scale = _rng.randf_range(0.95, 1.12)
	pop_player.volume_db = base_db + vol_offset_db
	pop_player.play()


func _on_vehicle_impacted(impact_kmh: float, _impact_dir: Vector3, _world_pos: Vector3) -> void:
	if not audio_enabled or master_volume <= 0.01 or crash_player == null:
		return
	var intensity: float = clampf((impact_kmh - 24.0) / 65.0, 0.25, 1.0)
	var vol_offset_db: float = linear_to_db(maxf(master_volume, 0.02))
	crash_player.volume_db = lerpf(-3.0, 5.0, intensity) + vol_offset_db
	crash_player.pitch_scale = lerpf(1.12, 0.78, intensity)
	crash_player.play()


func _process(delta: float) -> void:
	if car == null or not audio_enabled or master_volume <= 0.01:
		return

	if not driver_occupied:
		if engine_player != null:
			engine_player.volume_db = move_toward(engine_player.volume_db, -60.0, delta * 95.0)
		if whine_player != null:
			whine_player.volume_db = move_toward(whine_player.volume_db, -60.0, delta * 120.0)
		if nos_player != null:
			nos_player.volume_db = move_toward(nos_player.volume_db, -60.0, delta * 150.0)
		if skid_player != null:
			skid_player.volume_db = move_toward(skid_player.volume_db, -60.0, delta * 140.0)
		return

	var vol_offset_db: float = linear_to_db(maxf(master_volume, 0.02))

	# Fasa D1: Engine stalled at 0% HP -> silence engine, whine & NOS smoothly while keeping coast skid active
	if car.is_engine_dead:
		if engine_player != null:
			engine_player.volume_db = move_toward(engine_player.volume_db, -60.0, delta * 110.0)
			engine_player.pitch_scale = move_toward(engine_player.pitch_scale, 0.35, delta * 1.8)
		if whine_player != null:
			whine_player.volume_db = move_toward(whine_player.volume_db, -60.0, delta * 140.0)
		if nos_player != null:
			nos_player.volume_db = move_toward(nos_player.volume_db, -60.0, delta * 160.0)
		if skid_player != null:
			if not skid_player.playing:
				skid_player.play()
			var coast_skid: bool = car.is_drifting or (car.input_handbrake and car.speed_kmh > 18.0 and car.grounded_wheels >= 2)
			var target_skid_db: float = (0.5 + vol_offset_db) if coast_skid else -55.0
			skid_player.volume_db = move_toward(skid_player.volume_db, target_skid_db, delta * 110.0)
		return

	var rpm_norm: float = clampf((car.current_rpm - car.idle_rpm) / maxf(car.max_rpm - car.idle_rpm, 100.0), 0.0, 1.0)
	var thr_load: float = 1.0 if car.is_nos_active else clampf(car.input_throttle, 0.0, 1.0)

	# 1. Primary Engine Synth Pitch & Load Volume
	if engine_player != null:
		if not engine_player.playing:
			engine_player.play()
		var target_pitch: float = lerpf(_pitch_min, _pitch_max, rpm_norm)
		if car.is_nos_active:
			target_pitch *= 1.08
		if car.rev_limiter_active:
			target_pitch *= 0.88
		if car.is_limp_mode:
			target_pitch *= 0.92
		engine_player.pitch_scale = lerpf(engine_player.pitch_scale, target_pitch, clampf(delta * 12.0, 0.0, 1.0))
		var base_db: float = lerpf(-3.0, 3.8, clampf(thr_load * 0.62 + rpm_norm * 0.38, 0.0, 1.0))
		if car.is_nos_active:
			base_db += 1.6
		elif car.is_limp_mode:
			base_db -= 1.2
		engine_player.volume_db = base_db + vol_offset_db

	# 2. Supercharger Whine (Lotus V6) / Turbo Spool (Diesel & JDM)
	if whine_player != null:
		if not whine_player.playing:
			whine_player.play()
		var target_whine_db: float = -60.0
		if _whine_mode == 1:
			# Lotus Evora S supercharger whine scales smoothly with RPM & throttle
			var sc_load: float = clampf(rpm_norm * 0.72 + thr_load * 0.28, 0.0, 1.0)
			if sc_load > 0.22:
				target_whine_db = lerpf(-26.0, -10.5, (sc_load - 0.22) / 0.78) + vol_offset_db
			whine_player.pitch_scale = lerpf(whine_player.pitch_scale, lerpf(0.85, 2.45, rpm_norm), clampf(delta * 10.0, 0.0, 1.0))
		elif _whine_mode == 2:
			# Subtle turbo whistle under throttle
			var tb_load: float = clampf(thr_load * rpm_norm, 0.0, 1.0)
			if tb_load > 0.30:
				target_whine_db = lerpf(-30.0, -15.5, (tb_load - 0.30) / 0.70) + vol_offset_db
			whine_player.pitch_scale = lerpf(whine_player.pitch_scale, lerpf(1.10, 2.15, tb_load), clampf(delta * 8.0, 0.0, 1.0))
		whine_player.volume_db = move_toward(whine_player.volume_db, target_whine_db, delta * 95.0)

	# 3. Active NOS Boost Jet-Whoosh Audio
	if nos_player != null:
		if not nos_player.playing:
			nos_player.play()
		var target_nos_db: float = (2.2 + vol_offset_db) if car.is_nos_active else -60.0
		nos_player.volume_db = move_toward(nos_player.volume_db, target_nos_db, delta * 150.0)
		var nos_pitch: float = lerpf(0.92, 1.38, clampf(car.speed_kmh / 240.0, 0.0, 1.0))
		nos_player.pitch_scale = lerpf(nos_player.pitch_scale, nos_pitch, clampf(delta * 8.0, 0.0, 1.0))

	# 4. Tire Skid Audio
	if skid_player != null:
		if not skid_player.playing:
			skid_player.play()
		var skidding: bool = car.is_drifting or (car.input_handbrake and car.speed_kmh > 18.0 and car.grounded_wheels >= 2)
		var target_skid_db: float = (0.5 + vol_offset_db) if skidding else -55.0
		skid_player.volume_db = move_toward(skid_player.volume_db, target_skid_db, delta * 110.0)
