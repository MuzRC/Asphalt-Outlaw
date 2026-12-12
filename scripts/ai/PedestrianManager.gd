extends Node3D
class_name PedestrianManager

signal player_hit_pedestrian(impact_speed_kmh: float, hit_pos: Vector3)

const MAX_POOL_SIZE := 22
const SPAWN_MIN_DIST := 28.0
const SPAWN_MAX_DIST := 92.0
const DESPAWN_DIST := 112.0

const NPC_PATH_SECRETARY := "res://assets/custom_characters/npcs/secretary/scene.gltf"
const NPC_PATH_SCIENTIST := "res://assets/custom_characters/npcs/scientist/scene.gltf"
const NPC_PATH_COP := "res://assets/custom_characters/npcs/cop/scene.gltf"

var player_car: CarPhysics
var _pool: Array[PedestrianAI] = []
var _sidewalks: Array[Dictionary] = [] # {"a": Vector2, "b": Vector2, "y": float, "away": Vector2}
var _rng := RandomNumberGenerator.new()
var _manage_timer: float = 0.0
var _target_active_count: int = 16
var _enabled: bool = true

var _hit_player: AudioStreamPlayer
var _audio_enabled: bool = true
var _master_volume: float = 0.85


func setup(target_player: CarPhysics) -> void:
	player_car = target_player
	_rng.seed = 202651

	_build_sidewalk_routes()
	_setup_hit_audio()
	_build_pool()

	_apply_settings(GameConfig.settings)
	if not GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.connect(_apply_settings)

	if _enabled:
		_fill_pedestrian_bubble(true)


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.disconnect(_apply_settings)


func _apply_settings(cfg: Dictionary) -> void:
	_enabled = bool(cfg.get("traffic_enabled", true))
	_audio_enabled = bool(cfg.get("audio_enabled", true))
	_master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)

	var quality: int = int(cfg.get("graphics_quality", 1))
	if quality == 0:
		_target_active_count = 10
	elif quality == 1:
		_target_active_count = 16
	else:
		_target_active_count = 22

	if not _enabled:
		for ped: PedestrianAI in _pool:
			ped.deactivate()


func _add_sidewalk_pair(a: Vector2, b: Vector2, offset: float, ground_y: float = 0.11) -> void:
	var diff: Vector2 = b - a
	if diff.length() < 12.0:
		return
	var dir: Vector2 = diff.normalized()
	var perp := Vector2(-dir.y, dir.x)
	_sidewalks.append({"a": a + perp * offset, "b": b + perp * offset, "y": ground_y, "away": perp})
	_sidewalks.append({"a": a - perp * offset, "b": b - perp * offset, "y": ground_y, "away": -perp})


func _build_sidewalk_routes() -> void:
	# Strictly aligned with raised 3D concrete sidewalks & safe off-road promenades.
	# Every segment terminates BEFORE intersections & roundabout edges so NPCs never step onto roads.

	# --- ZONE S4: PUSAT BANDAR ---
	# 1. Central Arterial Spines (road width 16m -> edges at +/-8.0m, sidewalk center +/-9.8m)
	_add_sidewalk_pair(Vector2(0.0, 44.0), Vector2(0.0, 168.0), 9.8, 0.11)
	_add_sidewalk_pair(Vector2(0.0, -44.0), Vector2(0.0, -168.0), 9.8, 0.11)
	_add_sidewalk_pair(Vector2(44.0, 0.0), Vector2(148.0, 0.0), 9.8, 0.11)
	_add_sidewalk_pair(Vector2(-44.0, 0.0), Vector2(-148.0, 0.0), 9.8, 0.11)

	# 2. Urban Core Grid Avenues (road width 14m -> edges at +/-7.0m, sidewalk center +/-8.8m)
	_add_sidewalk_pair(Vector2(-160.0, 14.0), Vector2(-160.0, 168.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(-160.0, -14.0), Vector2(-160.0, -168.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(160.0, 14.0), Vector2(160.0, 168.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(160.0, -14.0), Vector2(160.0, -168.0), 8.8, 0.11)

	_add_sidewalk_pair(Vector2(-148.0, 180.0), Vector2(-14.0, 180.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(14.0, 180.0), Vector2(148.0, 180.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(-148.0, -180.0), Vector2(-14.0, -180.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(14.0, -180.0), Vector2(148.0, -180.0), 8.8, 0.11)

	# 3. Outer Roundabout Promenade (strictly outside 36m roundabout road, Y = 0.11m)
	var signs: Array[Vector2] = [
		Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0),
		Vector2(-1.0, -1.0),
		Vector2(1.0, -1.0)
	]
	for sg: Vector2 in signs:
		var p_a := Vector2(39.0 * sg.x, 12.5 * sg.y)
		var p_mid := Vector2(30.5 * sg.x, 30.5 * sg.y)
		var p_b := Vector2(12.5 * sg.x, 39.0 * sg.y)
		var out_dir: Vector2 = p_mid.normalized()
		_sidewalks.append({"a": p_a, "b": p_mid, "y": 0.11, "away": out_dir})
		_sidewalks.append({"a": p_mid, "b": p_b, "y": 0.11, "away": out_dir})

	# 4. Bandar Beachfront Strollers & Dockyard Workers
	_sidewalks.append({"a": Vector2(-360.0, 442.0), "b": Vector2(360.0, 442.0), "y": 0.035, "away": Vector2(0.0, 1.0)})
	_sidewalks.append({"a": Vector2(442.0, -360.0), "b": Vector2(442.0, 360.0), "y": 0.035, "away": Vector2(1.0, 0.0)})
	_sidewalks.append({"a": Vector2(226.0, -215.0), "b": Vector2(226.0, -370.0), "y": 0.05, "away": Vector2.ZERO})
	_sidewalks.append({"a": Vector2(240.0, -210.0), "b": Vector2(355.0, -210.0), "y": 0.05, "away": Vector2.ZERO})

	# --- PATCH 6.22: ADDITIONAL PEDESTRIAN ROUTES ACROSS EXPANDED 8 KM x 2 KM ZONES ---
	# 5. Zone N4 Pinggir Bandar (Shopfront walkways along X = +/-21.5 & Recreation Park)
	_add_sidewalk_pair(Vector2(0.0, -1340.0), Vector2(0.0, -1010.0), 21.5, 0.04)
	_add_sidewalk_pair(Vector2(0.0, -900.0), Vector2(0.0, -520.0), 21.5, 0.04)
	_sidewalks.append({"a": Vector2(198.0, -682.0), "b": Vector2(262.0, -682.0), "y": 0.08, "away": Vector2(0.0, -1.0)})
	_sidewalks.append({"a": Vector2(198.0, -618.0), "b": Vector2(262.0, -618.0), "y": 0.08, "away": Vector2(0.0, 1.0)})

	# 6. Zone S3 Pelabuhan Barat (Port dockworkers safely beside warehouses & container lanes)
	_sidewalks.append({"a": Vector2(-880.0, -285.0), "b": Vector2(-780.0, -285.0), "y": 0.05, "away": Vector2(0.0, 1.0)})
	_sidewalks.append({"a": Vector2(-840.0, 270.0), "b": Vector2(-740.0, 270.0), "y": 0.05, "away": Vector2(0.0, -1.0)})
	_sidewalks.append({"a": Vector2(-1355.0, -295.0), "b": Vector2(-1035.0, -295.0), "y": 0.05, "away": Vector2.ZERO})

	# 7. Zone S6 Desa Timur (Village residents walking along roadside shoulders & warung)
	_add_sidewalk_pair(Vector2(1540.0, 0.0), Vector2(1785.0, 0.0), 13.5, 0.04)
	_add_sidewalk_pair(Vector2(1855.0, 0.0), Vector2(2125.0, 0.0), 13.5, 0.04)
	_add_sidewalk_pair(Vector2(2195.0, 0.0), Vector2(2385.0, 0.0), 13.5, 0.04)

	# 8. Zone S7 Pekan Pantai & Resort (Resort tourists on beachfront promenade & seaside cafes)
	_sidewalks.append({"a": Vector2(2540.0, 345.0), "b": Vector2(3340.0, 345.0), "y": 0.035, "away": Vector2(0.0, 1.0)})
	_sidewalks.append({"a": Vector2(2560.0, 280.0), "b": Vector2(3280.0, 280.0), "y": 0.04, "away": Vector2(0.0, 1.0)})
	_sidewalks.append({"a": Vector2(2560.0, -210.0), "b": Vector2(3280.0, -210.0), "y": 0.05, "away": Vector2.ZERO})

	# 9. Zone S8 Tanjung Timur & Litar Drift (Spectators behind North track barrier near grandstands)
	_sidewalks.append({"a": Vector2(3690.0, -366.0), "b": Vector2(4190.0, -366.0), "y": 0.04, "away": Vector2(0.0, -1.0)})

	# 10. Zone S1 Tanjung Barat (Pier strollers on West Jetty Y=1.22m & Lighthouse Cliff Y=12.12m)
	_sidewalks.append({"a": Vector2(-3300.0, 304.0), "b": Vector2(-3220.0, 304.0), "y": 1.22, "away": Vector2(0.0, 1.0)})
	_sidewalks.append({"a": Vector2(-3110.0, -195.0), "b": Vector2(-3050.0, -195.0), "y": 12.12, "away": Vector2(0.0, 1.0)})

	# 11. Zone N6 Lembah Desa (Quiet rural valley footpaths)
	_sidewalks.append({"a": Vector2(1660.0, -1080.0), "b": Vector2(1790.0, -1080.0), "y": 0.04, "away": Vector2(0.0, -1.0)})
	_sidewalks.append({"a": Vector2(2150.0, -1080.0), "b": Vector2(2280.0, -1080.0), "y": 0.04, "away": Vector2(0.0, -1.0)})


func _create_shared_shadow_material() -> StandardMaterial3D:
	var sz: int = 24
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		for x: int in range(sz):
			var nx: float = (float(x) / float(sz - 1)) * 2.0 - 1.0
			var ny: float = (float(y) / float(sz - 1)) * 2.0 - 1.0
			var d: float = sqrt(nx * nx + ny * ny)
			var alpha: float = clampf(1.0 - smoothstep(0.20, 0.95, d), 0.0, 1.0) * 0.70
			img.set_pixel(x, y, Color(0.01, 0.01, 0.02, alpha))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _create_baked_ped_hit_wav() -> AudioStreamWAV:
	var mix_rate: int = 11025
	var sample_count: int = 2866
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase_thump: float = 0.0
	var phase_yelp: float = 0.0
	for i: int in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var thump_env: float = exp(-t * 18.0)
		var f_thump: float = lerpf(190.0, 75.0, minf(t * 4.0, 1.0))
		phase_thump = fmod(phase_thump + f_thump / float(mix_rate), 1.0)
		var s_thump: float = sin(phase_thump * TAU) * thump_env * 0.72

		var yelp_env: float = sin(clampf(t * 1.25, 0.0, 1.0) * PI) * (1.0 - t * 0.65)
		var f_yelp: float = lerpf(560.0, 290.0, t)
		phase_yelp = fmod(phase_yelp + f_yelp / float(mix_rate), 1.0)
		var s_yelp: float = (sin(phase_yelp * TAU) * 0.45 + sin(phase_yelp * TAU * 2.0) * 0.25) * yelp_env * 0.52

		var pcm: int = clampi(int(round((s_thump + s_yelp) * 30000.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _setup_hit_audio() -> void:
	_hit_player = AudioStreamPlayer.new()
	_hit_player.stream = _create_baked_ped_hit_wav()
	_hit_player.volume_db = 2.0
	add_child(_hit_player)


func _load_npc_scene(path: String) -> PackedScene:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is PackedScene:
			return res as PackedScene
	return null


func _build_pool() -> void:
	var shared_shadow: StandardMaterial3D = _create_shared_shadow_material()
	var sec_scene: PackedScene = _load_npc_scene(NPC_PATH_SECRETARY)
	var sci_scene: PackedScene = _load_npc_scene(NPC_PATH_SCIENTIST)
	var cop_scene: PackedScene = _load_npc_scene(NPC_PATH_COP)

	# Mix: Secretary (~45%, 10), Scientist (~35%, 8), Cop Patrol 3 variants (~20%, 4)
	var roles: Array[String] = [
		"secretary", "scientist", "secretary", "cop", "scientist",
		"secretary", "scientist", "secretary", "cop", "scientist",
		"secretary", "scientist", "secretary", "cop", "scientist",
		"secretary", "scientist", "secretary", "cop", "scientist",
		"secretary", "secretary"
	]

	var shirts: Array[Color] = [
		Color(0.86, 0.22, 0.20),
		Color(0.18, 0.52, 0.88),
		Color(0.92, 0.74, 0.14),
		Color(0.18, 0.68, 0.36),
		Color(0.90, 0.44, 0.14),
		Color(0.88, 0.90, 0.94),
		Color(0.64, 0.28, 0.78),
		Color(0.14, 0.66, 0.68)
	]
	var pants_list: Array[Color] = [
		Color(0.14, 0.18, 0.26),
		Color(0.18, 0.16, 0.15),
		Color(0.24, 0.30, 0.42),
		Color(0.32, 0.26, 0.18)
	]
	var skins: Array[Color] = [
		Color(0.78, 0.58, 0.42),
		Color(0.88, 0.70, 0.54),
		Color(0.66, 0.46, 0.32)
	]

	var cop_variant_counter: int = 0
	for i: int in range(MAX_POOL_SIZE):
		var ped := PedestrianAI.new()
		ped.name = "Pedestrian_%d" % i
		add_child(ped)

		var role: String = roles[i % roles.size()]
		var chosen_scene: PackedScene = null
		var target_h: float = 1.70
		var v_idx: int = 0

		if role == "secretary":
			chosen_scene = sec_scene
			target_h = 1.66
		elif role == "scientist":
			chosen_scene = sci_scene
			target_h = 1.70
		elif role == "cop":
			chosen_scene = cop_scene
			target_h = 1.76
			v_idx = cop_variant_counter % 3
			cop_variant_counter += 1

		var sh: Color = shirts[i % shirts.size()]
		var pa: Color = pants_list[i % pants_list.size()]
		var sk: Color = skins[i % skins.size()]
		ped.setup(player_car, shared_shadow, sh, pa, sk, i, chosen_scene, target_h, v_idx)
		ped.hit_by_player.connect(_on_ped_hit)
		_pool.append(ped)


func _on_ped_hit(impact_speed_kmh: float, hit_pos: Vector3) -> void:
	if _audio_enabled and _master_volume > 0.01 and _hit_player != null:
		_hit_player.pitch_scale = _rng.randf_range(0.90, 1.18)
		_hit_player.volume_db = 2.0 + linear_to_db(maxf(_master_volume, 0.02))
		_hit_player.play()
	emit_signal("player_hit_pedestrian", impact_speed_kmh, hit_pos)


func _process(delta: float) -> void:
	if not _enabled or player_car == null:
		return
	_manage_timer += delta
	if _manage_timer >= 0.65:
		_manage_timer = 0.0
		_fill_pedestrian_bubble(false)


func _find_sidewalk_spot(player_xz: Vector2, min_d: float, max_d: float) -> Dictionary:
	var cands: Array[Dictionary] = []
	var samples: Array[float] = [0.15, 0.35, 0.55, 0.75, 0.90]
	for seg: Dictionary in _sidewalks:
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		for t: float in samples:
			var pt: Vector2 = a.lerp(b, t)
			var d: float = pt.distance_to(player_xz)
			if d >= min_d and d <= max_d:
				cands.append({
					"a": a,
					"b": b,
					"t": t,
					"pos": pt,
					"y": float(seg.get("y", 0.03)),
					"away": seg.get("away", Vector2.ZERO)
				})
	if cands.is_empty():
		return {}
	return cands[_rng.randi() % cands.size()]


func _is_spot_clear(pt: Vector2) -> bool:
	for ped: PedestrianAI in _pool:
		if ped.is_active:
			var p2 := Vector2(ped.global_position.x, ped.global_position.z)
			if p2.distance_squared_to(pt) < 25.0: # 5m spacing
				return false
	return true


func _fill_pedestrian_bubble(initial_burst: bool) -> void:
	var p3: Vector3 = player_car.global_position
	var player_xz := Vector2(p3.x, p3.z)

	var active_count: int = 0
	for ped: PedestrianAI in _pool:
		if ped.is_active:
			var d: float = Vector2(ped.global_position.x, ped.global_position.z).distance_to(player_xz)
			if d > DESPAWN_DIST or active_count >= _target_active_count:
				ped.deactivate()
			else:
				active_count += 1

	var budget: int = _target_active_count if initial_burst else 3
	var spawned: int = 0
	var min_d: float = 14.0 if initial_burst else SPAWN_MIN_DIST

	for ped: PedestrianAI in _pool:
		if active_count >= _target_active_count or spawned >= budget:
			break
		if ped.is_active:
			continue
		var spot: Dictionary = _find_sidewalk_spot(player_xz, min_d, SPAWN_MAX_DIST)
		if spot.is_empty():
			continue
		var pt: Vector2 = spot["pos"]
		if not _is_spot_clear(pt):
			continue
		var go_fwd: bool = _rng.randf() > 0.5
		ped.spawn_on_sidewalk(
			spot["a"],
			spot["b"],
			float(spot["t"]),
			go_fwd,
			float(spot["y"]),
			spot["away"]
		)
		active_count += 1
		spawned += 1
