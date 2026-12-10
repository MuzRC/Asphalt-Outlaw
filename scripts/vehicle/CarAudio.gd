extends Node3D
class_name CarAudio

var car: CarPhysics
var engine_player: AudioStreamPlayer
var skid_player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var using_synth_engine: bool = false
var _phase: float = 0.0
var _sample_rate: float = 22050.0


func _ready() -> void:
	car = get_parent() as CarPhysics
	_setup_engine_audio()
	_setup_skid_audio()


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


func _setup_engine_audio() -> void:
	engine_player = AudioStreamPlayer.new()
	engine_player.volume_db = -14.0
	add_child(engine_player)

	var kenney_engine := _find_kenney_audio("engine")
	if kenney_engine != "" and ResourceLoader.exists(kenney_engine):
		var stream = ResourceLoader.load(kenney_engine)
		if stream is AudioStream:
			engine_player.stream = stream
			engine_player.play()
			using_synth_engine = false
			return

	# Lightweight procedural engine hum (zero external asset needed)
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.08
	engine_player.stream = gen
	engine_player.volume_db = -18.0
	engine_player.play()
	playback = engine_player.get_stream_playback() as AudioStreamGeneratorPlayback
	using_synth_engine = true


func _setup_skid_audio() -> void:
	var kenney_skid := _find_kenney_audio("skid")
	if kenney_skid == "" or not ResourceLoader.exists(kenney_skid):
		return
	var stream = ResourceLoader.load(kenney_skid)
	if stream is AudioStream:
		skid_player = AudioStreamPlayer.new()
		skid_player.stream = stream
		skid_player.volume_db = -40.0
		add_child(skid_player)
		skid_player.play()


func _process(delta: float) -> void:
	if car == null:
		return

	var rpm_norm := clampf((car.current_rpm - car.idle_rpm) / (car.max_rpm - car.idle_rpm), 0.0, 1.0)

	if using_synth_engine and playback != null:
		_fill_engine_synth(rpm_norm, car.input_throttle, car.rev_limiter_active)
	elif engine_player != null:
		var target_pitch := lerpf(0.70, 2.05, rpm_norm)
		if car.rev_limiter_active:
			target_pitch *= 0.90
		engine_player.pitch_scale = lerpf(engine_player.pitch_scale, target_pitch, clampf(delta * 10.0, 0.0, 1.0))
		engine_player.volume_db = lerpf(-16.0, -9.0, clampf(car.input_throttle * 0.7 + rpm_norm * 0.3, 0.0, 1.0))

	if skid_player != null:
		var target_skid_db := -10.0 if (car.is_drifting or (car.input_handbrake and car.speed_kmh > 20.0)) else -45.0
		skid_player.volume_db = move_toward(skid_player.volume_db, target_skid_db, delta * 90.0)


func _fill_engine_synth(rpm_norm: float, throttle: float, limiter: bool) -> void:
	var frames := playback.get_frames_available()
	if frames <= 0:
		return
	var base_freq := lerpf(46.0, 185.0, rpm_norm)
	if limiter:
		base_freq *= 0.82
	var amp := lerpf(0.14, 0.30, clampf(throttle * 0.65 + rpm_norm * 0.35, 0.0, 1.0))
	var step := base_freq / _sample_rate

	for _i in range(frames):
		_phase = fmod(_phase + step, 1.0)
		var f1 := sin(_phase * TAU)
		var f2 := sin(_phase * TAU * 2.0) * 0.45
		var f3 := sin(_phase * TAU * 3.0) * 0.22
		var sample := clampf((f1 + f2 + f3) * amp, -0.8, 0.8)
		playback.push_frame(Vector2(sample, sample))
