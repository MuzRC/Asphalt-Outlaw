extends Node3D
class_name TrafficManager

signal player_hit_traffic(impact_speed_kmh: float, hit_pos: Vector3)

# Phase N1 Thermal-Safe 2-Layer Traffic Engine:
#   Layer 1 (Near < 125m): 10 / 14 / 18 full glTF TrafficAI vehicles (with sensor LOD < 95m)
#   Layer 2 (Far 125..455m): +12 / +20 / +32 MultiMesh proxy silhouettes + headlights/taillights (3 draw calls total)
#   Total Visible Traffic: 22 (Low) / 34 (Med) / 50 (High) with seamless Promote/Demote & 80/20 forward focus!
const MAX_POOL_SIZE := 18
const MAX_PROXY_SIZE := 32
const PROMOTE_DIST := 125.0
const DEMOTE_DIST := 148.0
const REAR_RECYCLE_DIST := 80.0
const SPAWN_GLTF_MIN_DIST := 66.0
const SPAWN_GLTF_MAX_DIST := 134.0
const MIN_SPAWN_CLEARANCE_SQ := 441.0 # 21m clearance for buses, trailers & 500 km/h weaving

var graph: WaypointGraph
var player_car: CarPhysics
var player_character: Node3D = null
var _pool: Array[TrafficAI] = []
var _specs: Array[Dictionary] = []
var _scene_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()

var _manage_timer: float = 0.0
var _lod_timer: float = 0.0
var _target_active_count: int = 14
var _target_proxy_count: int = 20
var _proxy_max_dist: float = 345.0
var _proxy_despawn_dist: float = 385.0
var _traffic_enabled: bool = true
var _weather_mode: int = GameConfig.WeatherMode.PETANG
var _lights_needed: bool = false

var _race_exclusion_active: bool = false
var _race_exclusion_center: Vector2 = Vector2.ZERO
var _race_exclusion_radius: float = 0.0

# Distant MultiMesh Proxy Traffic Pool (zero physics, 3 draw calls total)
var _proxies: Array[Dictionary] = []
var _proxy_body_mm: MultiMesh
var _proxy_body_mmi: MultiMeshInstance3D
var _proxy_head_mm: MultiMesh
var _proxy_head_mmi: MultiMeshInstance3D
var _proxy_head_mat: StandardMaterial3D
var _proxy_tail_mm: MultiMesh
var _proxy_tail_mmi: MultiMeshInstance3D
var _proxy_tail_mat: StandardMaterial3D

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
	_build_proxy_multimeshes()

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
	_weather_mode = int(cfg.get("weather_mode", GameConfig.WeatherMode.PETANG))
	_lights_needed = GameConfig.should_headlights_be_on(_weather_mode)

	var quality: int = int(cfg.get("graphics_quality", 1))
	if quality <= 0:
		_target_active_count = 10
		_target_proxy_count = 12
		_proxy_max_dist = 232.0
		_proxy_despawn_dist = 265.0
	elif quality == 1:
		_target_active_count = 14
		_target_proxy_count = 20
		_proxy_max_dist = 345.0
		_proxy_despawn_dist = 385.0
	else:
		_target_active_count = 18
		_target_proxy_count = 32
		_proxy_max_dist = 455.0
		_proxy_despawn_dist = 500.0

	if _proxy_head_mmi != null:
		_proxy_head_mmi.visible = _traffic_enabled and _lights_needed
	if _proxy_tail_mmi != null:
		_proxy_tail_mmi.visible = _traffic_enabled
	if _proxy_body_mmi != null:
		_proxy_body_mmi.visible = _traffic_enabled
	if _proxy_head_mat != null:
		var hl_e: float = 3.8 if (_weather_mode == GameConfig.WeatherMode.TENGAH_MALAM or _weather_mode == GameConfig.WeatherMode.KABUS_TEBAL) else 2.8
		_proxy_head_mat.emission_energy_multiplier = hl_e if _lights_needed else 0.0
	if _proxy_tail_mat != null:
		_proxy_tail_mat.emission_energy_multiplier = 2.4 if _lights_needed else 0.55

	if not _traffic_enabled:
		for car: TrafficAI in _pool:
			car.deactivate()
		_clear_all_proxies()
		return

	var active_now: int = 0
	for car: TrafficAI in _pool:
		if car.is_active:
			if active_now >= _target_active_count:
				car.deactivate()
			else:
				active_now += 1

	var p_active: int = 0
	for pr: Dictionary in _proxies:
		if bool(pr["active"]):
			if p_active >= _target_proxy_count:
				pr["active"] = false
			else:
				p_active += 1
	_sync_proxy_multimeshes()


func _get_weather_speed_factor() -> float:
	if _weather_mode == GameConfig.WeatherMode.HUJAN_LEBAT or _weather_mode == GameConfig.WeatherMode.KABUS_TEBAL:
		return 0.85
	if _weather_mode == GameConfig.WeatherMode.HUJAN_RENYAI:
		return 0.92
	return 1.0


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
	_specs = CarDatabase.get_npc_traffic_vehicles()
	for spec: Dictionary in _specs:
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

	var spec_count: int = _specs.size()
	for i in range(MAX_POOL_SIZE):
		var car := TrafficAI.new()
		car.name = "TrafficCar_%d" % i
		add_child(car)

		var s_idx: int = (i % spec_count) if spec_count > 0 else 0
		var spec: Dictionary = _specs[s_idx] if spec_count > 0 else fallback_spec
		var mpath: String = str(spec.get("model_path", ""))
		var packed_scene: PackedScene = _get_cached_scene(mpath)
		car.setup(graph, player_car, spec, shared_shadow, i, packed_scene, s_idx)
		car.set_player_character(player_character)
		car.hit_by_player.connect(_on_traffic_hit)
		car.hit_player_on_foot.connect(_on_traffic_hit_on_foot)
		car.horn_requested.connect(_on_horn_requested)
		_pool.append(car)


func _build_proxy_multimeshes() -> void:
	_proxies.clear()
	for _i in range(MAX_PROXY_SIZE):
		_proxies.append({
			"active": false,
			"edge_idx": 0,
			"progress": 0.0,
			"speed": 14.0,
			"cruise_speed": 14.0,
			"yaw": 0.0,
			"pos": Vector2.ZERO,
			"spec_idx": 0,
			"length": 4.8,
			"width": 1.95,
			"height": 1.85,
			"color": Color(0.76, 0.80, 0.85),
			"speed_mult": 1.0
		})

	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE

	# 1. Proxy Vehicle Silhouettes (per-instance color & exact vehicle proportions)
	_proxy_body_mm = MultiMesh.new()
	_proxy_body_mm.transform_format = MultiMesh.TRANSFORM_3D
	_proxy_body_mm.use_colors = true
	_proxy_body_mm.mesh = unit_box
	_proxy_body_mm.instance_count = MAX_PROXY_SIZE
	_proxy_body_mm.visible_instance_count = 0

	var body_mat := StandardMaterial3D.new()
	body_mat.vertex_color_use_as_albedo = true
	body_mat.roughness = 0.55
	body_mat.metallic = 0.18

	_proxy_body_mmi = MultiMeshInstance3D.new()
	_proxy_body_mmi.name = "ProxyTrafficBodies"
	_proxy_body_mmi.multimesh = _proxy_body_mm
	_proxy_body_mmi.material_override = body_mat
	_proxy_body_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_proxy_body_mmi)

	# 2. Proxy Headlights (2 glowing beams per proxy -> MAX_PROXY_SIZE * 2 instances)
	_proxy_head_mm = MultiMesh.new()
	_proxy_head_mm.transform_format = MultiMesh.TRANSFORM_3D
	_proxy_head_mm.mesh = unit_box
	_proxy_head_mm.instance_count = MAX_PROXY_SIZE * 2
	_proxy_head_mm.visible_instance_count = 0

	_proxy_head_mat = StandardMaterial3D.new()
	_proxy_head_mat.albedo_color = Color(1.0, 0.96, 0.84)
	_proxy_head_mat.emission_enabled = true
	_proxy_head_mat.emission = Color(1.0, 0.95, 0.80)
	_proxy_head_mat.emission_energy_multiplier = 2.8

	_proxy_head_mmi = MultiMeshInstance3D.new()
	_proxy_head_mmi.name = "ProxyTrafficHeadlights"
	_proxy_head_mmi.multimesh = _proxy_head_mm
	_proxy_head_mmi.material_override = _proxy_head_mat
	_proxy_head_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_proxy_head_mmi)

	# 3. Proxy Taillights (2 glowing red lamps per proxy -> MAX_PROXY_SIZE * 2 instances)
	_proxy_tail_mm = MultiMesh.new()
	_proxy_tail_mm.transform_format = MultiMesh.TRANSFORM_3D
	_proxy_tail_mm.mesh = unit_box
	_proxy_tail_mm.instance_count = MAX_PROXY_SIZE * 2
	_proxy_tail_mm.visible_instance_count = 0

	_proxy_tail_mat = StandardMaterial3D.new()
	_proxy_tail_mat.albedo_color = Color(0.90, 0.10, 0.08)
	_proxy_tail_mat.emission_enabled = true
	_proxy_tail_mat.emission = Color(1.0, 0.10, 0.06)
	_proxy_tail_mat.emission_energy_multiplier = 1.6

	_proxy_tail_mmi = MultiMeshInstance3D.new()
	_proxy_tail_mmi.name = "ProxyTrafficTaillights"
	_proxy_tail_mmi.multimesh = _proxy_tail_mm
	_proxy_tail_mmi.material_override = _proxy_tail_mat
	_proxy_tail_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_proxy_tail_mmi)


func _clear_all_proxies() -> void:
	for pr: Dictionary in _proxies:
		pr["active"] = false
	_sync_proxy_multimeshes()


func _sync_proxy_multimeshes() -> void:
	if _proxy_body_mm == null:
		return
	var vis_idx: int = 0
	var lamp_idx: int = 0
	var sides: Array[float] = [-1.0, 1.0]

	for pr: Dictionary in _proxies:
		if not bool(pr["active"]):
			continue
		var p2: Vector2 = pr["pos"]
		var yaw: float = float(pr["yaw"])
		var w: float = float(pr["width"])
		var h: float = float(pr["height"])
		var l: float = float(pr["length"])
		var col: Color = pr["color"]

		var rot_b := Basis(Vector3.UP, yaw)
		var body_xf := Transform3D(rot_b * Basis().scaled(Vector3(w * 0.94, h * 0.78, l * 0.96)), Vector3(p2.x, h * 0.44, p2.y))
		_proxy_body_mm.set_instance_transform(vis_idx, body_xf)
		_proxy_body_mm.set_instance_color(vis_idx, col)
		vis_idx += 1

		var lamp_y: float = clampf(h * 0.34, 0.50, 1.05)
		var lamp_x: float = w * 0.34
		var front_z: float = -(l * 0.49)
		var rear_z: float = l * 0.49
		var lamp_scale := Basis().scaled(Vector3(w * 0.20, 0.16, 0.14))
		var base_origin := Vector3(p2.x, 0.0, p2.y)

		for s: float in sides:
			var h_pos: Vector3 = base_origin + rot_b * Vector3(s * lamp_x, lamp_y, front_z)
			var t_pos: Vector3 = base_origin + rot_b * Vector3(s * lamp_x, lamp_y, rear_z)
			_proxy_head_mm.set_instance_transform(lamp_idx, Transform3D(rot_b * lamp_scale, h_pos))
			_proxy_tail_mm.set_instance_transform(lamp_idx, Transform3D(rot_b * lamp_scale, t_pos))
			lamp_idx += 1

	_proxy_body_mm.visible_instance_count = vis_idx
	_proxy_head_mm.visible_instance_count = lamp_idx
	_proxy_tail_mm.visible_instance_count = lamp_idx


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
	for pr: Dictionary in _proxies:
		if bool(pr["active"]):
			var pp: Vector2 = pr["pos"]
			if pp.distance_squared_to(_race_exclusion_center) < r_sq:
				pr["active"] = false
	_sync_proxy_multimeshes()


func clear_race_exclusion_zone() -> void:
	_race_exclusion_active = false
	_race_exclusion_radius = 0.0


func get_active_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for car: TrafficAI in _pool:
		if car.is_active:
			out.append(Vector2(car.global_position.x, car.global_position.z))
	for pr: Dictionary in _proxies:
		if bool(pr["active"]):
			out.append(pr["pos"])
	return out


func get_cached_model_count() -> int:
	return _scene_cache.size()


func _process(delta: float) -> void:
	if not _traffic_enabled or player_car == null or graph == null:
		return

	_step_proxies(delta)

	_lod_timer += delta
	if _lod_timer >= 0.15:
		_lod_timer = 0.0
		_update_vehicle_lods()

	_manage_timer += delta
	if _manage_timer >= 0.35:
		_manage_timer = 0.0
		_fill_traffic_bubble(false)


func _step_proxies(delta: float) -> void:
	var any_active: bool = false
	var w_fac: float = _get_weather_speed_factor()
	for pr: Dictionary in _proxies:
		if not bool(pr["active"]):
			continue
		any_active = true
		var e_idx: int = int(pr["edge_idx"])
		var ed: Dictionary = graph.edges[e_idx]
		var seg_len: float = float(ed["len"])
		var prog: float = float(pr["progress"]) + float(pr["speed"]) * delta

		if prog >= seg_len:
			var overflow: float = prog - seg_len
			e_idx = graph.pick_next_edge(e_idx, _rng)
			ed = graph.edges[e_idx]
			seg_len = float(ed["len"])
			prog = clampf(overflow, 0.0, seg_len * 0.5)
			var s_mult: float = float(pr["speed_mult"])
			var new_spd: float = float(ed["speed"]) * s_mult * w_fac * _rng.randf_range(0.88, 1.05)
			pr["edge_idx"] = e_idx
			pr["speed"] = new_spd
			pr["cruise_speed"] = new_spd

		var p0: Vector2 = ed["p0"]
		var dir: Vector2 = ed["dir"]
		pr["progress"] = prog
		pr["pos"] = p0 + dir * prog
		pr["yaw"] = atan2(-dir.x, -dir.y)

	if any_active:
		_sync_proxy_multimeshes()
	elif _proxy_body_mm != null and _proxy_body_mm.visible_instance_count != 0:
		_proxy_body_mm.visible_instance_count = 0
		_proxy_head_mm.visible_instance_count = 0
		_proxy_tail_mm.visible_instance_count = 0


func _update_vehicle_lods() -> void:
	var ref_node: Node3D = _get_active_player_node()
	if ref_node == null:
		return
	var p3: Vector3 = ref_node.global_position
	var px: float = p3.x
	var pz: float = p3.z
	for car: TrafficAI in _pool:
		if car.is_active:
			var dx: float = car.global_position.x - px
			var dz: float = car.global_position.z - pz
			car.update_lod_distance(dx * dx + dz * dz)


func _is_spot_clear(pos2d: Vector2) -> bool:
	for car: TrafficAI in _pool:
		if car.is_active:
			var cp := Vector2(car.global_position.x, car.global_position.z)
			if cp.distance_squared_to(pos2d) < MIN_SPAWN_CLEARANCE_SQ:
				return false
	for pr: Dictionary in _proxies:
		if bool(pr["active"]):
			var pp: Vector2 = pr["pos"]
			if pp.distance_squared_to(pos2d) < MIN_SPAWN_CLEARANCE_SQ:
				return false
	return true


func _collect_inactive_pool() -> Array[TrafficAI]:
	var out: Array[TrafficAI] = []
	for car: TrafficAI in _pool:
		if not car.is_active:
			out.append(car)
	return out


func _find_inactive_car_for_spec(preferred_spec_idx: int) -> TrafficAI:
	var fallback: TrafficAI = null
	for car: TrafficAI in _pool:
		if car.is_active:
			continue
		if car.spec_index == preferred_spec_idx:
			return car
		if fallback == null:
			fallback = car
	return fallback


func _find_free_proxy_slot() -> int:
	for i in range(_proxies.size()):
		if not bool(_proxies[i]["active"]):
			return i
	return -1


func _count_active_proxies() -> int:
	var cnt: int = 0
	for pr: Dictionary in _proxies:
		if bool(pr["active"]):
			cnt += 1
	return cnt


func _spawn_proxy_on_spot(slot_idx: int, spot: Dictionary) -> void:
	var s_idx: int = _rng.randi() % _specs.size() if not _specs.is_empty() else 0
	var spec: Dictionary = _specs[s_idx] if not _specs.is_empty() else {}
	var e_idx: int = int(spot["edge_idx"])
	var ed: Dictionary = graph.edges[e_idx]
	var dir: Vector2 = ed["dir"]
	var s_mult: float = clampf(float(spec.get("speed_mult", 1.0)), 0.55, 1.25)
	var spd: float = float(ed["speed"]) * s_mult * _get_weather_speed_factor() * _rng.randf_range(0.86, 1.06)
	var fb_val: Variant = spec.get("fallback_color", Color(0.76, 0.80, 0.85))
	var col: Color = fb_val if fb_val is Color else Color(0.76, 0.80, 0.85)

	var pr: Dictionary = _proxies[slot_idx]
	pr["active"] = true
	pr["edge_idx"] = e_idx
	pr["progress"] = float(spot["progress"])
	pr["speed"] = spd
	pr["cruise_speed"] = spd
	pr["yaw"] = atan2(-dir.x, -dir.y)
	pr["pos"] = spot["pos"]
	pr["spec_idx"] = s_idx
	pr["length"] = clampf(float(spec.get("target_length", 4.8)), 3.4, 11.5)
	pr["width"] = clampf(float(spec.get("target_width", 1.95)), 1.45, 2.8)
	pr["height"] = clampf(float(spec.get("hitbox_height", 1.85)), 1.2, 3.5)
	pr["color"] = col
	pr["speed_mult"] = s_mult


func _demote_car_to_proxy(car: TrafficAI) -> bool:
	if _count_active_proxies() >= _target_proxy_count:
		return false
	var slot_idx: int = _find_free_proxy_slot()
	if slot_idx < 0:
		return false
	var st: Dictionary = car.get_proxy_state()
	var pr: Dictionary = _proxies[slot_idx]
	pr["active"] = true
	pr["edge_idx"] = int(st["edge_idx"])
	pr["progress"] = float(st["progress"])
	pr["speed"] = float(st["speed"])
	pr["cruise_speed"] = float(st["cruise_speed"])
	pr["yaw"] = float(st["yaw"])
	pr["pos"] = Vector2(car.global_position.x, car.global_position.z)
	pr["spec_idx"] = int(st["spec_idx"])
	pr["length"] = float(st["length"])
	pr["width"] = float(st["width"])
	pr["height"] = float(st["height"])
	pr["color"] = st["color"]
	pr["speed_mult"] = float(st["speed_mult"])
	car.deactivate()
	return true


func _fill_traffic_bubble(initial_burst: bool) -> void:
	var ref_node: Node3D = _get_active_player_node()
	if ref_node == null:
		return
	var p3: Vector3 = ref_node.global_position
	var player_xz := Vector2(p3.x, p3.z)
	var fwd3: Vector3 = -ref_node.global_transform.basis.z
	var fwd_xz := Vector2(fwd3.x, fwd3.z).normalized()
	var moving_fast: bool = (player_character == null or not player_character.visible) and player_car.speed_kmh > 26.0

	# 1. Manage Near-Field glTF Pool: Fast rear recycle + seamless Demote beyond 148m
	var active_gltf: int = 0
	for car: TrafficAI in _pool:
		if not car.is_active:
			continue
		var car_xz := Vector2(car.global_position.x, car.global_position.z)
		var rel: Vector2 = car_xz - player_xz
		var dist: float = rel.length()
		var in_excl: bool = _race_exclusion_active and car_xz.distance_to(_race_exclusion_center) < _race_exclusion_radius
		var behind_far: bool = moving_fast and dist > REAR_RECYCLE_DIST and rel.normalized().dot(fwd_xz) < -0.25

		if in_excl or behind_far or dist > _proxy_despawn_dist or active_gltf >= _target_active_count:
			car.deactivate()
		elif dist > DEMOTE_DIST:
			if car.can_demote_to_proxy() and _demote_car_to_proxy(car):
				continue
			car.deactivate()
		else:
			active_gltf += 1

	# 2. Manage Distant Proxy Pool: Despawn out-of-range/behind + Promote approaching proxies < 125m
	var active_proxies: int = 0
	for pr: Dictionary in _proxies:
		if not bool(pr["active"]):
			continue
		var pp: Vector2 = pr["pos"]
		var rel_p: Vector2 = pp - player_xz
		var dist_p: float = rel_p.length()
		var in_excl_p: bool = _race_exclusion_active and pp.distance_to(_race_exclusion_center) < _race_exclusion_radius
		var behind_p: bool = moving_fast and dist_p > 120.0 and rel_p.normalized().dot(fwd_xz) < -0.35

		if in_excl_p or behind_p or dist_p > _proxy_despawn_dist:
			pr["active"] = false
			continue

		if dist_p < PROMOTE_DIST:
			if active_gltf < _target_active_count:
				var free_car: TrafficAI = _find_inactive_car_for_spec(int(pr["spec_idx"]))
				if free_car != null:
					free_car.spawn_from_proxy(
						int(pr["edge_idx"]),
						float(pr["progress"]),
						float(pr["speed"]),
						float(pr["cruise_speed"]),
						float(pr["yaw"])
					)
					pr["active"] = false
					active_gltf += 1
					continue
			# Never let a blocky proxy drive right beside the player
			if dist_p < 92.0:
				pr["active"] = false
				continue

		if active_proxies >= _target_proxy_count:
			pr["active"] = false
		else:
			active_proxies += 1

	# 3. Top up Near-Field glTF Pool (80/20 forward-focused spawn)
	if active_gltf < _target_active_count:
		var inactive_cars: Array[TrafficAI] = _collect_inactive_pool()
		var n_inact: int = inactive_cars.size()
		for idx in range(n_inact - 1, 0, -1):
			var swap_idx: int = _rng.randi_range(0, idx)
			var tmp: TrafficAI = inactive_cars[idx]
			inactive_cars[idx] = inactive_cars[swap_idx]
			inactive_cars[swap_idx] = tmp

		var spawn_budget: int = _target_active_count if initial_burst else 3
		var spawned: int = 0
		var min_d: float = 52.0 if initial_burst else SPAWN_GLTF_MIN_DIST

		for car: TrafficAI in inactive_cars:
			if active_gltf >= _target_active_count or spawned >= spawn_budget:
				break
			var use_fwd: Vector2 = fwd_xz if (not initial_burst and _rng.randf() < 0.82) else Vector2.ZERO
			var spot: Dictionary = graph.find_spawn_on_road(player_xz, min_d, SPAWN_GLTF_MAX_DIST, _rng, use_fwd)
			if spot.is_empty():
				continue
			var s_pos: Vector2 = spot["pos"]
			if _race_exclusion_active and s_pos.distance_to(_race_exclusion_center) < _race_exclusion_radius:
				continue
			if not _is_spot_clear(s_pos):
				continue
			car.spawn_on_edge(int(spot["edge_idx"]), float(spot["progress"]))
			active_gltf += 1
			spawned += 1

	# 4. Top up Distant MultiMesh Proxy Pool (135m .. _proxy_max_dist, heavily ahead-biased)
	if active_proxies < _target_proxy_count:
		var p_budget: int = _target_proxy_count if initial_burst else 5
		var p_spawned: int = 0
		while active_proxies < _target_proxy_count and p_spawned < p_budget:
			var slot_idx: int = _find_free_proxy_slot()
			if slot_idx < 0:
				break
			var use_fwd_p: Vector2 = fwd_xz if (not initial_burst and _rng.randf() < 0.85) else Vector2.ZERO
			var spot_p: Dictionary = graph.find_spawn_on_road(player_xz, 134.0, _proxy_max_dist, _rng, use_fwd_p)
			if spot_p.is_empty():
				break
			var sp_pos: Vector2 = spot_p["pos"]
			if _race_exclusion_active and sp_pos.distance_to(_race_exclusion_center) < _race_exclusion_radius:
				p_spawned += 1
				continue
			if not _is_spot_clear(sp_pos):
				p_spawned += 1
				continue
			_spawn_proxy_on_spot(slot_idx, spot_p)
			active_proxies += 1
			p_spawned += 1

	_sync_proxy_multimeshes()
