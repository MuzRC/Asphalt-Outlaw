extends Node3D
class_name CarAudio

var car: CarPhysics
var engine_player: AudioStreamPlayer
var skid_player: AudioStreamPlayer

var audio_enabled: bool = true
var master_volume: float = 0.70


func _ready() -> void:
	car = get_parent() as CarPhysics
	_setup_engine_audio()
	_setup_skid_audio()
	_apply_settings(GameConfig.settings)
	GameConfig.settings_changed.connect(_apply_settings)


func _apply_settings(cfg: Dictionary) -> void:
	audio_enabled = bool(cfg.get("audio_enabled", true))
	master_volume = clampf(float(cfg.get("audio_volume", 0.70)), 0.0, 1.0)
	if not audio_enabled:
		if engine_player != null and engine_player.playing:
			engine_player.stop()
		if skid_player != null and skid_player.playing:
			skid_player.stop()
	else:
		if engine_player != null and not engine_player.playing:
			engine_player.play()
		if skid_player != null and not skid_player.playing:
			skid_player.play()


func _find_kenney_audio(keyword: String) -> String:
	var dir_path := "res://assets/kenney/audio"
	if not DirAccess.dir_exists_absolute(dir_path):
		return ""
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return ""
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if not dir.current_is_dir():
			var low := fn.to_lower()
			if keyword in low and (low.ends_with(".ogg") or low.ends_with(".wav")):
				dir.list_dir_end()
				return dir_path + "/" + fn
		fn = dir.get_next()
	dir.list_dir_end()
	return ""


func _create_baked_engine_wav() -> AudioStreamWAV:
	# Pre-bake a seamless 0.37s looping engine hum ONCE at startup (~0.5ms).
	# Zero per-frame GDScript DSP -> completely eliminates the 9 FPS Android bottleneck!
	var mix_rate := 11025
	var sample_count := 4096
	var base_cycles := 20.0 # ~53.8 Hz fundamental, exact integer cycles = zero loop click

	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t := float(i) / float(sample_count)
		var s := 0.0
		s += sin(t * TAU * base_cycles) * 0.48
		s += sin(t * TAU * base_cycles * 2.0) * 0.28
		s += sin(t * TAU * base_cycles * 3.0) * 0.14
		s += sin(t * TAU * base_cycles * 4.0) * 0.07
		var pcm := clampi(int(round(s * 24000.0)), -32768, 32767)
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


func _setup_engine_audio() -> void:
	engine_player = AudioStreamPlayer.new()
	engine_player.volume_db = -14.0
	add_child(engine_player)

	var kenney_engine := _find_kenney_audio("engine")
	if kenney_engine != "" and ResourceLoader.exists(kenney_engine):
		var stream = ResourceLoader.load(kenney_engine)
		if stream is AudioStream:
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
			engine_player.stream = stream
			engine_player.play()
			return

	# Lightweight pre-baked WAV loop (0% per-frame CPU overhead)
	engine_player.stream = _create_baked_engine_wav()
	engine_player.play()


func _setup_skid_audio() -> void:
	var kenney_skid := _find_kenney_audio("skid")
	if kenney_skid == "" or not ResourceLoader.exists(kenney_skid):
		return
	var stream = ResourceLoader.load(kenney_skid)
	if stream is AudioStream:
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		skid_player = AudioStreamPlayer.new()
		skid_player.stream = stream
		skid_player.volume_db = -50.0
		add_child(skid_player)
		skid_player.play()


func _process(delta: float) -> void:
	if car == null or not audio_enabled or master_volume <= 0.01:
		return

	var rpm_norm := clampf((car.current_rpm - car.idle_rpm) / (car.max_rpm - car.idle_rpm), 0.0, 1.0)
	var vol_offset_db := linear_to_db(maxf(master_volume, 0.02))

	if engine_player != null:
		if not engine_player.playing:
			engine_player.play()
		var target_pitch := lerpf(0.75, 2.35, rpm_norm)
		if car.rev_limiter_active:
			target_pitch *= 0.88
		engine_player.pitch_scale = lerpf(engine_player.pitch_scale, target_pitch, clampf(delta * 10.0, 0.0, 1.0))
		var base_db := lerpf(-17.0, -9.5, clampf(car.input_throttle * 0.65 + rpm_norm * 0.35, 0.0, 1.0))
		engine_player.volume_db = base_db + vol_offset_db

	if skid_player != null:
		if not skid_player.playing:
			skid_player.play()
		var skidding := car.is_drifting or (car.input_handbrake and car.speed_kmh > 20.0 and car.grounded_wheels >= 2)
		var target_skid_db := (-11.0 + vol_offset_db) if skidding else -55.0
		skid_player.volume_db = move_toward(skid_player.volume_db, target_skid_db, delta * 95.0)
