extends Node3D
class_name TrafficManager

signal player_hit_traffic(impact_speed_kmh: float, hit_pos: Vector3)

const MAX_POOL_SIZE := 16
const SPAWN_MIN_DIST := 78.0
const SPAWN_MAX_DIST := 220.0
const DESPAWN_DIST := 255.0
const MIN_SPAWN_CLEARANCE_SQ := 361.0 # 19m clearance for buses & trailers

var graph: WaypointGraph
var player_car: CarPhysics
var player_character: Node3D = null
var _pool: Array[TrafficAI] = []
var _scene_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _manage_timer: float = 0.0
var _target_active_count: int = 12
var _traffic_enabled: bool = true
var _race_exclusion_active: bool = false
var _race_exclusion_center: Vector2 = Vector2.ZERO
var _race_exclusion_radius: float = 0.0

var _horn_player: AudioStreamPlayer
var _crash_player: AudioStreamPlayer
var _audio_enabled: bool = true
var _master_volume: float = 0.85


func setup(wp_graph: WaypointGraph, target_player: CarPhysics) -> void:
	graph = wp_graph
	player_car = target_player
	_rng.seed = 202644

	_setup_audio()
	_preload_shared_scene_cache()
	_build_pool()

	if not GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.connect(_apply_settings)
	_apply_settings(GameConfig.settings)

	if _traffic_enabled:
		_fill_traffic_bubble(true)


func set_player_character(ch: Node3D) -> void:
	player_character = ch
	for car: TrafficAI in _pool:
		car.set_player_character(ch)


func _get_active_player_node() -> Node3D:
	if player_character != null and player_character.visible:
		return player_character
	return player_car


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.disconnect(_apply_settings)
	_scene_cache.clear()


func _apply_settings(cfg: Dictionary) -> void:
	_traffic_enabled = bool(cfg.get("traffic_enabled", true))
	_audio_enabled = bool(cfg.get("audio_enabled", true))
	_master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)

	var quality: int = int(cfg.get("graphics_quality", 1))
	if quality <= 0:
		_target_active_count = 8
	elif quality == 1:
		_target_active_count = 12
	else:
		_target_active_count = 16

	if not _traffic_enabled:
		for car: TrafficAI in _pool:
			car.deactivate()
		return

	var active_now: int = 0
	for car: TrafficAI in _pool:
		if car.is_active:
			if active_now >= _target_active_count:
				car.deactivate()
			else:
				active_now += 1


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
	# Dual-tone vehicle horn (420 Hz + 525 Hz, 0.30s procedural PCM)
	var mix_rate: int = 11025
	var sample_count: int = 3307
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(mix_rate)
		var env: float = 1.0
		if i < 180:
			env = float(i) / 180.0
		elif i > sample_count - 320:
			env = float(sample_count - i) / 320.0
		var s: float = (sin(t * TAU * 420.0) * 0.45 + sin(t * TAU * 525.0) * 0.42 + sin(t * TAU * 840.0) * 0.20) * env
		s = tanh(s * 1.25)
		var pcm: int = clampi(int(round(s * 30500.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _create_baked_crash_wav() -> AudioStreamWAV:
	# Punchy metal-crunch impact thud (0.24s procedural PCM)
	var mix_rate: int = 11025
	var sample_count: int = 2646
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 8080
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var env: float = exp(-t * 11.0)
		var boom: float = sin(t * TAU * 22.0) * 0.55
		var crunch: float = noise_rng.randf_range(-0.65, 0.65)
		var s: float = clampf((boom + crunch) * env, -1.0, 1.0)
		var pcm: int = clampi(int(round(s * 31000.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _setup_audio() -> void:
	_horn_player = AudioStreamPlayer.new()
	_horn_player.stream = _create_baked_horn_wav()
	_horn_player.volume_db = 1.5
	add_child(_horn_player)

	_crash_player = AudioStreamPlayer.new()
	_crash_player.stream = _create_baked_crash_wav()
	_crash_player.volume_db = 2.5
	add_child(_crash_player)


func _preload_shared_scene_cache() -> void:
	_scene_cache.clear()
	var specs: Array[Dictionary] = CarDatabase.get_npc_traffic_vehicles()
	for spec: Dictionary in specs:
		var mpath: String = str(spec.get("model_path", ""))
		if mpath == "" or _scene_cache.has(mpath):
			continue
		if ResourceLoader.exists(mpath):
			var loaded_res: Resource = ResourceLoader.load(mpath)
			if loaded_res is PackedScene:
				_scene_cache[mpath] = loaded_res as PackedScene


func _get_cached_scene(model_path: String) -> PackedScene:
	if model_path == "":
		return null
	if _scene_cache.has(model_path):
		var cached: Variant = _scene_cache[model_path]
		if cached is PackedScene:
			return cached as PackedScene
	return null


func _build_pool() -> void:
	var shared_shadow: StandardMaterial3D = _create_shared_shadow_material()
	var specs: Array[Dictionary] = CarDatabase.get_npc_traffic_vehicles()
	var fallback_spec: Dictionary = {
		"id": "npc_fallback",
		"name": "Kenderaan Trafik",
		"model_path": "",
		"model_yaw_deg": 0.0,
		"target_length": 4.75,
		"target_width": 1.92,
		"hitbox_height": 1.85,
		"speed_mult": 1.0,
		"max_hp": 85.0,
		"fallback_color": Color(0.78, 0.80, 0.84)
	}

	var spec_count: int = specs.size()
	for i in range(MAX_POOL_SIZE):
		var car := TrafficAI.new()
		car.name = "TrafficCar_%d" % i
		add_child(car)

		var spec: Dictionary = specs[i % spec_count] if spec_count > 0 else fallback_spec
		var mpath: String = str(spec.get("model_path", ""))
		var packed_scene: PackedScene = _get_cached_scene(mpath)
		car.setup(graph, player_car, spec, shared_shadow, i, packed_scene)
		car.set_player_character(player_character)
		car.hit_by_player.connect(_on_traffic_hit)
		car.hit_player_on_foot.connect(_on_traffic_hit_on_foot)
		car.horn_requested.connect(_on_horn_requested)
		_pool.append(car)


func _on_traffic_hit(impact_speed_kmh: float, hit_pos: Vector3) -> void:
	if _audio_enabled and _master_volume > 0.01 and _crash_player != null:
		_crash_player.pitch_scale = _rng.randf_range(0.88, 1.12)
		_crash_player.volume_db = 2.5 + linear_to_db(maxf(_master_volume, 0.02))
		_crash_player.play()
	emit_signal("player_hit_traffic", impact_speed_kmh, hit_pos)


func _on_traffic_hit_on_foot(_impact_speed_kmh: float, _hit_pos: Vector3) -> void:
	if _audio_enabled and _master_volume > 0.01 and _crash_player != null:
		_crash_player.pitch_scale = _rng.randf_range(0.76, 0.92)
		_crash_player.volume_db = 1.5 + linear_to_db(maxf(_master_volume, 0.02))
		_crash_player.play()


func _on_horn_requested(world_pos: Vector3) -> void:
	var ref_node: Node3D = _get_active_player_node()
	if not _audio_enabled or _master_volume <= 0.01 or _horn_player == null or ref_node == null:
		return
	var d: float = ref_node.global_position.distance_to(world_pos)
	if d > 65.0:
		return
	if not _horn_player.playing:
		_horn_player.pitch_scale = _rng.randf_range(0.82, 1.10)
		_horn_player.volume_db = 1.5 + linear_to_db(maxf(_master_volume, 0.02))
		_horn_player.play()


func set_race_exclusion_zone(center_xz: Vector2, radius: float) -> void:
	_race_exclusion_active = true
	_race_exclusion_center = center_xz
	_race_exclusion_radius = maxf(radius, 40.0)
	var r_sq: float = _race_exclusion_radius * _race_exclusion_radius
	for car: TrafficAI in _pool:
		if car.is_active:
			var cp := Vector2(car.global_position.x, car.global_position.z)
			if cp.distance_squared_to(_race_exclusion_center) < r_sq:
				car.deactivate()


func clear_race_exclusion_zone() -> void:
	_race_exclusion_active = false
	_race_exclusion_radius = 0.0


func get_active_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for car: TrafficAI in _pool:
		if car.is_active:
			out.append(Vector2(car.global_position.x, car.global_position.z))
	return out


func get_cached_model_count() -> int:
	return _scene_cache.size()


func _process(delta: float) -> void:
	if not _traffic_enabled or player_car == null or graph == null:
		return
	_manage_timer += delta
	if _manage_timer >= 0.45:
		_manage_timer = 0.0
		_fill_traffic_bubble(false)


func _is_spot_clear(pos2d: Vector2) -> bool:
	for car: TrafficAI in _pool:
		if car.is_active:
			var cp := Vector2(car.global_position.x, car.global_position.z)
			if cp.distance_squared_to(pos2d) < MIN_SPAWN_CLEARANCE_SQ:
				return false
	return true


func _collect_inactive_pool() -> Array[TrafficAI]:
	var out: Array[TrafficAI] = []
	for car: TrafficAI in _pool:
		if not car.is_active:
			out.append(car)
	return out


func _fill_traffic_bubble(initial_burst: bool) -> void:
	var ref_node: Node3D = _get_active_player_node()
	if ref_node == null:
		return
	var p3: Vector3 = ref_node.global_position
	var player_xz := Vector2(p3.x, p3.z)
	var fwd3: Vector3 = -ref_node.global_transform.basis.z
	var fwd_xz := Vector2(fwd3.x, fwd3.z).normalized()

	var active_count: int = 0
	for car: TrafficAI in _pool:
		if car.is_active:
			var car_xz := Vector2(car.global_position.x, car.global_position.z)
			var dist: float = car_xz.distance_to(player_xz)
			var in_excl: bool = _race_exclusion_active and car_xz.distance_to(_race_exclusion_center) < _race_exclusion_radius
			if in_excl or dist > DESPAWN_DIST or active_count >= _target_active_count:
				car.deactivate()
			else:
				active_count += 1

	if active_count >= _target_active_count:
		return

	var inactive_cars: Array[TrafficAI] = _collect_inactive_pool()
	if inactive_cars.is_empty():
		return

	# Randomize selection order so all custom NPC models appear evenly across Low/Med/High tiers
	var n_inact: int = inactive_cars.size()
	for idx in range(n_inact - 1, 0, -1):
		var swap_idx: int = _rng.randi_range(0, idx)
		var tmp: TrafficAI = inactive_cars[idx]
		inactive_cars[idx] = inactive_cars[swap_idx]
		inactive_cars[swap_idx] = tmp

	var spawn_budget: int = _target_active_count if initial_burst else 3
	var spawned: int = 0
	var min_d: float = 52.0 if initial_burst else SPAWN_MIN_DIST

	for car: TrafficAI in inactive_cars:
		if active_count >= _target_active_count or spawned >= spawn_budget:
			break
		var spot: Dictionary = graph.find_spawn_on_road(player_xz, min_d, SPAWN_MAX_DIST, _rng, fwd_xz)
		if spot.is_empty():
			continue
		var s_pos: Vector2 = spot["pos"]
		if _race_exclusion_active and s_pos.distance_to(_race_exclusion_center) < _race_exclusion_radius:
			continue
		if not _is_spot_clear(s_pos):
			continue
		car.spawn_on_edge(int(spot["edge_idx"]), float(spot["progress"]))
		active_count += 1
		spawned += 1
