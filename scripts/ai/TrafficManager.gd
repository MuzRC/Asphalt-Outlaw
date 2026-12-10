extends Node3D
class_name TrafficManager

signal player_hit_traffic(impact_speed_kmh: float, hit_pos: Vector3)

const MAX_POOL_SIZE := 14
const SPAWN_MIN_DIST := 95.0
const SPAWN_MAX_DIST := 215.0
const DESPAWN_DIST := 250.0

var graph: WaypointGraph
var player_car: CarPhysics
var _pool: Array[TrafficAI] = []
var _rng := RandomNumberGenerator.new()
var _manage_timer: float = 0.0
var _target_active_count: int = 11
var _traffic_enabled: bool = true

var _horn_player: AudioStreamPlayer
var _audio_enabled: bool = true
var _master_volume: float = 0.70


func setup(wp_graph: WaypointGraph, target_player: CarPhysics) -> void:
	graph = wp_graph
	player_car = target_player
	_rng.seed = 202644

	_setup_horn_audio()
	_build_pool()

	_apply_settings(GameConfig.settings)
	GameConfig.settings_changed.connect(_apply_settings)

	# Initial immediate spawn wave so city feels alive on load
	if _traffic_enabled:
		_fill_traffic_bubble(true)


func _apply_settings(cfg: Dictionary) -> void:
	_traffic_enabled = bool(cfg.get("traffic_enabled", true))
	_audio_enabled = bool(cfg.get("audio_enabled", true))
	_master_volume = clampf(float(cfg.get("audio_volume", 0.70)), 0.0, 1.0)

	var quality: int = int(cfg.get("graphics_quality", 1))
	if quality == 0:
		_target_active_count = 8
	elif quality == 1:
		_target_active_count = 11
	else:
		_target_active_count = 14

	if not _traffic_enabled:
		for car: TrafficAI in _pool:
			car.deactivate()


func _create_shared_shadow_material() -> StandardMaterial3D:
	var sz: int = 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var nx: float = (float(x) / float(sz - 1)) * 2.0 - 1.0
			var ny: float = (float(y) / float(sz - 1)) * 2.0 - 1.0
			var qx: float = maxf(absf(nx) - 0.55, 0.0)
			var qy: float = maxf(absf(ny) - 0.62, 0.0)
			var d: float = sqrt(qx * qx + qy * qy)
			var alpha: float = clampf(1.0 - smoothstep(0.05, 0.38, d), 0.0, 1.0) * 0.78
			img.set_pixel(x, y, Color(0.01, 0.01, 0.02, alpha))

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _create_baked_horn_wav() -> AudioStreamWAV:
	# Pre-baked dual-tone car horn (400 Hz + 500 Hz, 0.28s) -> 0% per-frame CPU!
	var mix_rate: int = 11025
	var sample_count: int = 3087
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = 1.0
		if i < 220:
			env = float(i) / 220.0
		elif i > sample_count - 350:
			env = float(sample_count - i) / 350.0
		var s: float = (sin(t * TAU * 400.0) * 0.45 + sin(t * TAU * 500.0) * 0.40 + sin(t * TAU * 800.0) * 0.15) * env
		var pcm: int = clampi(int(round(s * 22000.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _setup_horn_audio() -> void:
	_horn_player = AudioStreamPlayer.new()
	_horn_player.stream = _create_baked_horn_wav()
	_horn_player.volume_db = -12.0
	add_child(_horn_player)


func _build_pool() -> void:
	var shared_shadow: StandardMaterial3D = _create_shared_shadow_material()
	var kenney_paths: Array[String] = GameConfig.get_kenney_vehicle_paths()
	# Exclude police cars from civilian pool if multiple models exist
	var civ_paths: Array[String] = []
	for p: String in kenney_paths:
		if not ("police" in p.get_file().to_lower()):
			civ_paths.append(p)
	if civ_paths.is_empty():
		civ_paths = kenney_paths

	var fallback_colors: Array[Color] = [
		Color(0.76, 0.22, 0.20),
		Color(0.84, 0.68, 0.18),
		Color(0.24, 0.56, 0.36),
		Color(0.78, 0.80, 0.84),
		Color(0.32, 0.42, 0.58),
		Color(0.64, 0.36, 0.18)
	]

	for i in range(MAX_POOL_SIZE):
		var car := TrafficAI.new()
		car.name = "TrafficCar_%d" % i
		add_child(car)
		var mpath: String = civ_paths[i % civ_paths.size()] if civ_paths.size() > 0 else ""
		var col: Color = fallback_colors[i % fallback_colors.size()]
		car.setup(graph, player_car, mpath, shared_shadow, col, i)
		car.hit_by_player.connect(_on_traffic_hit)
		car.horn_requested.connect(_on_horn_requested)
		_pool.append(car)


func _on_traffic_hit(impact_speed_kmh: float, hit_pos: Vector3) -> void:
	emit_signal("player_hit_traffic", impact_speed_kmh, hit_pos)


func _on_horn_requested(world_pos: Vector3) -> void:
	if not _audio_enabled or _master_volume <= 0.01 or _horn_player == null or player_car == null:
		return
	var d: float = player_car.global_position.distance_to(world_pos)
	if d > 55.0:
		return
	if not _horn_player.playing:
		_horn_player.pitch_scale = _rng.randf_range(0.92, 1.12)
		_horn_player.volume_db = -10.0 + linear_to_db(maxf(_master_volume, 0.02))
		_horn_player.play()


func get_active_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for car: TrafficAI in _pool:
		if car.is_active:
			out.append(Vector2(car.global_position.x, car.global_position.z))
	return out


func _process(delta: float) -> void:
	if not _traffic_enabled or player_car == null or graph == null:
		return
	_manage_timer += delta
	if _manage_timer >= 0.55:
		_manage_timer = 0.0
		_fill_traffic_bubble(false)


func _is_spot_clear(pos2d: Vector2) -> bool:
	for car: TrafficAI in _pool:
		if car.is_active:
			var cp := Vector2(car.global_position.x, car.global_position.z)
			if cp.distance_squared_to(pos2d) < 324.0: # 18m spacing
				return false
	return true


func _fill_traffic_bubble(initial_burst: bool) -> void:
	var p3: Vector3 = player_car.global_position
	var player_xz := Vector2(p3.x, p3.z)
	var fwd3: Vector3 = -player_car.global_transform.basis.z
	var fwd_xz := Vector2(fwd3.x, fwd3.z).normalized()

	var active_count: int = 0
	for car: TrafficAI in _pool:
		if car.is_active:
			var dist: float = Vector2(car.global_position.x, car.global_position.z).distance_to(player_xz)
			if dist > DESPAWN_DIST or active_count >= _target_active_count:
				car.deactivate()
			else:
				active_count += 1

	var spawn_budget: int = _target_active_count if initial_burst else 2
	var spawned: int = 0
	var min_d: float = 55.0 if initial_burst else SPAWN_MIN_DIST

	for car: TrafficAI in _pool:
		if active_count >= _target_active_count or spawned >= spawn_budget:
			break
		if car.is_active:
			continue
		var spot: Dictionary = graph.find_spawn_on_road(player_xz, min_d, SPAWN_MAX_DIST, _rng, fwd_xz)
		if spot.is_empty():
			continue
		var s_pos: Vector2 = spot["pos"]
		if not _is_spot_clear(s_pos):
			continue
		car.spawn_on_edge(int(spot["edge_idx"]), float(spot["progress"]))
		active_count += 1
		spawned += 1
