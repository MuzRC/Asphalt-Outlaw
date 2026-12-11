extends Node3D
class_name CarAudio

var car: CarPhysics
var engine_player: AudioStreamPlayer
var skid_player: AudioStreamPlayer
var crash_player: AudioStreamPlayer

var audio_enabled: bool = true
var master_volume: float = 0.85


func _ready() -> void:
	car = get_parent() as CarPhysics
	_setup_engine_audio()
	_setup_skid_audio()
	_setup_crash_audio()
	if car != null:
		car.vehicle_impacted.connect(_on_vehicle_impacted)
	_apply_settings(GameConfig.settings)
	GameConfig.settings_changed.connect(_apply_settings)


func _apply_settings(cfg: Dictionary) -> void:
	audio_enabled = bool(cfg.get("audio_enabled", true))
	master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)
	if not audio_enabled:
		if engine_player != null and engine_player.playing:
			engine_player.stop()
		if skid_player != null and skid_player.playing:
			skid_player.stop()
		if crash_player != null and crash_player.playing:
			crash_player.stop()
	else:
		if engine_player != null and not engine_player.playing:
			engine_player.play()
		if skid_player != null and not skid_player.playing:
			skid_player.play()


func _find_kenney_audio(keyword: String) -> String:
	var dir_path: String = "res://assets/kenney/audio"
	if not DirAccess.dir_exists_absolute(dir_path):
		return ""
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return ""
	dir.list_dir_begin()
	var fn: String = dir.get_next()
	while fn != "":
		if not dir.current_is_dir():
			var low: String = fn.to_lower()
			if keyword in low and (low.ends_with(".ogg") or low.ends_with(".wav")):
				dir.list_dir_end()
				return dir_path + "/" + fn
		fn = dir.get_next()
	dir.list_dir_end()
	return ""


func _create_baked_engine_wav() -> AudioStreamWAV:
	var mix_rate: int = 22050
	var sample_count: int = 8192
	var base_cycles: float = 42.0

	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var s: float = 0.0
		s += sin(t * TAU * base_cycles) * 0.36
		s += sin(t * TAU * base_cycles * 2.0) * 0.34
		s += sin(t * TAU * base_cycles * 3.0) * 0.22
		s += sin(t * TAU * base_cycles * 4.0) * 0.14
		s += sin(t * TAU * base_cycles * 6.0) * 0.08
		s = tanh(s * 1.45)
		var pcm: int = clampi(int(round(s * 30500.0)), -32768, 32767)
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
	# Punchy low thud + metallic crunch noise burst (~0.36s, pre-baked once)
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


func _setup_engine_audio() -> void:
	engine_player = AudioStreamPlayer.new()
	engine_player.volume_db = -2.0
	add_child(engine_player)

	var kenney_engine: String = _find_kenney_audio("engine")
	if kenney_engine != "" and ResourceLoader.exists(kenney_engine):
		var stream: Resource = ResourceLoader.load(kenney_engine)
		if stream is AudioStream:
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
			engine_player.stream = stream as AudioStream
			engine_player.play()
			return

	engine_player.stream = _create_baked_engine_wav()
	engine_player.play()


func _setup_skid_audio() -> void:
	skid_player = AudioStreamPlayer.new()
	skid_player.volume_db = -55.0
	add_child(skid_player)

	var kenney_skid: String = _find_kenney_audio("skid")
	if kenney_skid != "" and ResourceLoader.exists(kenney_skid):
		var stream: Resource = ResourceLoader.load(kenney_skid)
		if stream is AudioStream:
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
			skid_player.stream = stream as AudioStream
			skid_player.play()
			return

	skid_player.stream = _create_baked_skid_wav()
	skid_player.play()


func _setup_crash_audio() -> void:
	crash_player = AudioStreamPlayer.new()
	crash_player.stream = _create_baked_crash_wav()
	crash_player.volume_db = 2.0
	add_child(crash_player)


func _on_vehicle_impacted(impact_kmh: float, _impact_dir: Vector3, _world_pos: Vector3) -> void:
	if not audio_enabled or master_volume <= 0.01 or crash_player == null:
		return
	var intensity: float = clampf((impact_kmh - 20.0) / 65.0, 0.25, 1.0)
	var vol_offset_db: float = linear_to_db(maxf(master_volume, 0.02))
	crash_player.volume_db = lerpf(-3.0, 5.0, intensity) + vol_offset_db
	crash_player.pitch_scale = lerpf(1.12, 0.78, intensity)
	crash_player.play()


func _process(delta: float) -> void:
	if car == null or not audio_enabled or master_volume <= 0.01:
		return

	var rpm_norm: float = clampf((car.current_rpm - car.idle_rpm) / (car.max_rpm - car.idle_rpm), 0.0, 1.0)
	var vol_offset_db: float = linear_to_db(maxf(master_volume, 0.02))

	if engine_player != null:
		if not engine_player.playing:
			engine_player.play()
		var target_pitch: float = lerpf(0.72, 2.25, rpm_norm)
		if car.rev_limiter_active:
			target_pitch *= 0.88
		engine_player.pitch_scale = lerpf(engine_player.pitch_scale, target_pitch, clampf(delta * 10.0, 0.0, 1.0))
		var base_db: float = lerpf(-2.0, 3.5, clampf(car.input_throttle * 0.65 + rpm_norm * 0.35, 0.0, 1.0))
		engine_player.volume_db = base_db + vol_offset_db

	if skid_player != null:
		if not skid_player.playing:
			skid_player.play()
		var skidding: bool = car.is_drifting or (car.input_handbrake and car.speed_kmh > 18.0 and car.grounded_wheels >= 2)
		var target_skid_db: float = (0.5 + vol_offset_db) if skidding else -55.0
		skid_player.volume_db = move_toward(skid_player.volume_db, target_skid_db, delta * 110.0)
