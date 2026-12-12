extends Node3D
class_name PedestrianManager

signal player_hit_pedestrian(impact_speed_kmh: float, hit_pos: Vector3)

# Phase N1 Thermal-Safe Pedestrian Pool (100% 3D PS1 Models, Shared Materials & Bone Animation LOD)
#   Low: 16  |  Med: 26  |  High: 38  (covers all core zones + South Bay/Peninsula & North Midlands)
const MAX_POOL_SIZE := 38
const SPAWN_MIN_DIST := 26.0
const SPAWN_MAX_DIST := 108.0
const DESPAWN_DIST := 128.0
const REAR_RECYCLE_DIST := 68.0

const NPC_PATH_SECRETARY := "res://assets/custom_characters/npcs/secretary/scene.gltf"
const NPC_PATH_SCIENTIST := "res://assets/custom_characters/npcs/scientist/scene.gltf"
const NPC_PATH_COP := "res://assets/custom_characters/npcs/cop/scene.gltf"

var player_car: CarPhysics
var player_character: Node3D = null
var _pool: Array[PedestrianAI] = []
var _sidewalks: Array[Dictionary] = [] # {"a", "b", "y", "away", "min_x", "max_x", "min_z", "max_z", "len"}
var _shared_npc_mat_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _manage_timer: float = 0.0
var _lod_timer: float = 0.0
var _target_active_count: int = 26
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


func set_player_character(ch: Node3D) -> void:
	player_character = ch


func _get_active_player_node() -> Node3D:
	if player_character == null and get_parent() != null:
		player_character = get_parent().get_node_or_null("PlayerCharacter") as Node3D
	if player_character != null and player_character.visible:
		return player_character
	return player_car


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.disconnect(_apply_settings)
	_shared_npc_mat_cache.clear()


func _apply_settings(cfg: Dictionary) -> void:
	_enabled = bool(cfg.get("traffic_enabled", true))
	_audio_enabled = bool(cfg.get("audio_enabled", true))
	_master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)

	var quality: int = int(cfg.get("graphics_quality", 1))
	if quality <= 0:
		_target_active_count = 16
	elif quality == 1:
		_target_active_count = 26
	else:
		_target_active_count = 38

	if not _enabled:
		for ped: PedestrianAI in _pool:
			ped.deactivate()
		return

	var active_now: int = 0
	for ped: PedestrianAI in _pool:
		if ped.is_active:
			if active_now >= _target_active_count:
				ped.deactivate()
			else:
				active_now += 1


func _append_sidewalk(a: Vector2, b: Vector2, ground_y: float, away_dir: Vector2) -> void:
	var seg_len: float = a.distance_to(b)
	if seg_len < 12.0:
		return
	_sidewalks.append({
		"a": a,
		"b": b,
		"y": ground_y,
		"away": away_dir,
		"len": seg_len,
		"min_x": minf(a.x, b.x),
		"max_x": maxf(a.x, b.x),
		"min_z": minf(a.y, b.y),
		"max_z": maxf(a.y, b.y)
	})


func _add_sidewalk_pair(a: Vector2, b: Vector2, offset: float, ground_y: float = 0.11) -> void:
	var diff: Vector2 = b - a
	if diff.length() < 12.0:
		return
	var dir: Vector2 = diff.normalized()
	var perp := Vector2(-dir.y, dir.x)
	_append_sidewalk(a + perp * offset, b + perp * offset, ground_y, perp)
	_append_sidewalk(a - perp * offset, b - perp * offset, ground_y, -perp)


func _add_segmented_ew_sidewalk(z_line: float, ground_y: float, away_dir: Vector2, block_spans: Array[Vector2]) -> void:
	# Strictly segmented between major N-S roads so NPCs never step into traffic or bridge portals
	for span: Vector2 in block_spans:
		var x0: float = span.x + 26.0
		var x1: float = span.y - 26.0
		if x1 - x0 >= 30.0:
			_append_sidewalk(Vector2(x0, z_line), Vector2(x1, z_line), ground_y, away_dir)


func _build_sidewalk_routes() -> void:
	_sidewalks.clear()

	# --- ZONE S4: PUSAT BANDAR ---
	_add_sidewalk_pair(Vector2(0.0, 44.0), Vector2(0.0, 168.0), 9.8, 0.11)
	_add_sidewalk_pair(Vector2(0.0, -44.0), Vector2(0.0, -168.0), 9.8, 0.11)
	_add_sidewalk_pair(Vector2(44.0, 0.0), Vector2(148.0, 0.0), 9.8, 0.11)
	_add_sidewalk_pair(Vector2(-44.0, 0.0), Vector2(-148.0, 0.0), 9.8, 0.11)

	_add_sidewalk_pair(Vector2(-160.0, 14.0), Vector2(-160.0, 168.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(-160.0, -14.0), Vector2(-160.0, -168.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(160.0, 14.0), Vector2(160.0, 168.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(160.0, -14.0), Vector2(160.0, -168.0), 8.8, 0.11)

	_add_sidewalk_pair(Vector2(-148.0, 180.0), Vector2(-14.0, 180.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(14.0, 180.0), Vector2(148.0, 180.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(-148.0, -180.0), Vector2(-14.0, -180.0), 8.8, 0.11)
	_add_sidewalk_pair(Vector2(14.0, -180.0), Vector2(148.0, -180.0), 8.8, 0.11)

	var signs: Array[Vector2] = [
		Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(-1.0, -1.0), Vector2(1.0, -1.0)
	]
	for sg: Vector2 in signs:
		var p_a := Vector2(39.0 * sg.x, 12.5 * sg.y)
		var p_mid := Vector2(30.5 * sg.x, 30.5 * sg.y)
		var p_b := Vector2(12.5 * sg.x, 39.0 * sg.y)
		var out_dir: Vector2 = p_mid.normalized()
		_append_sidewalk(p_a, p_mid, 0.11, out_dir)
		_append_sidewalk(p_mid, p_b, 0.11, out_dir)

	# Bandar Beachfront Strollers & Dockyard Workers
	_append_sidewalk(Vector2(-360.0, 442.0), Vector2(360.0, 442.0), 0.035, Vector2(0.0, 1.0))
	_append_sidewalk(Vector2(442.0, -360.0), Vector2(442.0, 360.0), 0.035, Vector2(1.0, 0.0))
	_append_sidewalk(Vector2(226.0, -215.0), Vector2(226.0, -370.0), 0.05, Vector2.ZERO)
	_append_sidewalk(Vector2(240.0, -210.0), Vector2(355.0, -210.0), 0.05, Vector2.ZERO)

	# --- ORIGINAL 8x2 OUTER CORE ZONES (N4, S3, S6, S7, S8, S1, N6) ---
	_add_sidewalk_pair(Vector2(0.0, -1340.0), Vector2(0.0, -1010.0), 21.5, 0.04)
	_add_sidewalk_pair(Vector2(0.0, -900.0), Vector2(0.0, -520.0), 21.5, 0.04)
	_append_sidewalk(Vector2(198.0, -682.0), Vector2(262.0, -682.0), 0.08, Vector2(0.0, -1.0))
	_append_sidewalk(Vector2(198.0, -618.0), Vector2(262.0, -618.0), 0.08, Vector2(0.0, 1.0))

	_append_sidewalk(Vector2(-880.0, -285.0), Vector2(-780.0, -285.0), 0.05, Vector2(0.0, 1.0))
	_append_sidewalk(Vector2(-840.0, 270.0), Vector2(-740.0, 270.0), 0.05, Vector2(0.0, -1.0))
	_append_sidewalk(Vector2(-1355.0, -295.0), Vector2(-1035.0, -295.0), 0.05, Vector2.ZERO)

	_add_sidewalk_pair(Vector2(1540.0, 0.0), Vector2(1785.0, 0.0), 13.5, 0.04)
	_add_sidewalk_pair(Vector2(1855.0, 0.0), Vector2(2125.0, 0.0), 13.5, 0.04)
	_add_sidewalk_pair(Vector2(2195.0, 0.0), Vector2(2385.0, 0.0), 13.5, 0.04)

	_append_sidewalk(Vector2(2540.0, 345.0), Vector2(3340.0, 345.0), 0.035, Vector2(0.0, 1.0))
	_append_sidewalk(Vector2(2560.0, 280.0), Vector2(3280.0, 280.0), 0.04, Vector2(0.0, 1.0))
	_append_sidewalk(Vector2(2560.0, -210.0), Vector2(3280.0, -210.0), 0.05, Vector2.ZERO)

	_append_sidewalk(Vector2(3690.0, -366.0), Vector2(4190.0, -366.0), 0.04, Vector2(0.0, -1.0))

	_append_sidewalk(Vector2(-3300.0, 304.0), Vector2(-3220.0, 304.0), 1.22, Vector2(0.0, 1.0))
	_append_sidewalk(Vector2(-3110.0, -195.0), Vector2(-3050.0, -195.0), 12.12, Vector2(0.0, 1.0))

	_append_sidewalk(Vector2(1660.0, -1080.0), Vector2(1790.0, -1080.0), 0.04, Vector2(0.0, -1.0))
	_append_sidewalk(Vector2(2150.0, -1080.0), Vector2(2280.0, -1080.0), 0.04, Vector2(0.0, -1.0))

	# --- PHASE N1: NEW 8x6 ARCHIPELAGO PEDESTRIAN PROMENADES (ROWS B, P, M & H) ---
	var all_x_blocks: Array[Vector2] = [
		Vector2(-3420.0, -2420.0), Vector2(-2420.0, -1420.0), Vector2(-1420.0, -420.0),
		Vector2(-420.0, 0.0), Vector2(0.0, 420.0), Vector2(420.0, 1500.0),
		Vector2(1500.0, 2420.0), Vector2(2420.0, 3420.0), Vector2(3420.0, 4420.0)
	]
	var south_bay_dense_blocks: Array[Vector2] = [
		Vector2(-1420.0, -420.0), Vector2(-420.0, 0.0), Vector2(0.0, 420.0),
		Vector2(420.0, 1500.0), Vector2(1500.0, 2420.0), Vector2(2420.0, 3420.0), Vector2(3420.0, 4420.0)
	]

	# Row B: South Bay Island (Waterfront boardwalk Z=904, Boulevard Z=936, Mid-Bay Z=1364.5 & Z=1392)
	_add_segmented_ew_sidewalk(904.0, 0.035, Vector2(0.0, -1.0), all_x_blocks)
	_add_segmented_ew_sidewalk(936.0, 0.04, Vector2(0.0, 1.0), south_bay_dense_blocks)
	_add_segmented_ew_sidewalk(1364.5, 0.04, Vector2(0.0, -1.0), south_bay_dense_blocks)
	_add_segmented_ew_sidewalk(1392.0, 0.04, Vector2(0.0, 1.0), south_bay_dense_blocks)

	# Row P: South Peninsula (Coastal Boardwalk Z=2756.5, Estate Shoulders Z=2304.5/2332, P7/P8 Spectators Z=1902)
	_add_segmented_ew_sidewalk(2756.5, 0.035, Vector2(0.0, 1.0), all_x_blocks)
	_add_segmented_ew_sidewalk(2304.5, 0.04, Vector2(0.0, -1.0), all_x_blocks)
	_add_segmented_ew_sidewalk(2332.0, 0.04, Vector2(0.0, 1.0), south_bay_dense_blocks)
	_append_sidewalk(Vector2(2720.0, 1902.0), Vector2(3280.0, 1902.0), 0.04, Vector2(0.0, -1.0))
	_append_sidewalk(Vector2(3680.0, 1902.0), Vector2(4220.0, 1902.0), 0.04, Vector2(0.0, -1.0))

	# Row M: Northern Midlands (Depots & Rural Estates along Z=-1945 & Z=-1972)
	_add_segmented_ew_sidewalk(-1945.0, 0.04, Vector2(0.0, 1.0), all_x_blocks)
	_add_segmented_ew_sidewalk(-1972.0, 0.04, Vector2(0.0, -1.0), south_bay_dense_blocks)

	# Row H: Northern Highlands (Sparse ranger/lodge paths near mountain chalets only)
	_append_sidewalk(Vector2(-2180.0, -2945.0), Vector2(-1760.0, -2945.0), 0.04, Vector2(0.0, 1.0))
	_append_sidewalk(Vector2(-240.0, -2945.0), Vector2(240.0, -2945.0), 0.04, Vector2(0.0, 1.0))
	_append_sidewalk(Vector2(1740.0, -2945.0), Vector2(2180.0, -2945.0), 0.04, Vector2(0.0, 1.0))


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
	_shared_npc_mat_cache.clear()
	var shared_shadow: StandardMaterial3D = _create_shared_shadow_material()
	var sec_scene: PackedScene = _load_npc_scene(NPC_PATH_SECRETARY)
	var sci_scene: PackedScene = _load_npc_scene(NPC_PATH_SCIENTIST)
	var cop_scene: PackedScene = _load_npc_scene(NPC_PATH_COP)

	var roles: Array[String] = [
		"secretary", "scientist", "secretary", "cop", "scientist",
		"secretary", "scientist", "secretary", "cop", "scientist"
	]

	var shirts: Array[Color] = [
		Color(0.86, 0.22, 0.20), Color(0.18, 0.52, 0.88), Color(0.92, 0.74, 0.14),
		Color(0.18, 0.68, 0.36), Color(0.90, 0.44, 0.14), Color(0.88, 0.90, 0.94),
		Color(0.64, 0.28, 0.78), Color(0.14, 0.66, 0.68)
	]
	var pants_list: Array[Color] = [
		Color(0.14, 0.18, 0.26), Color(0.18, 0.16, 0.15), Color(0.24, 0.30, 0.42), Color(0.32, 0.26, 0.18)
	]
	var skins: Array[Color] = [
		Color(0.78, 0.58, 0.42), Color(0.88, 0.70, 0.54), Color(0.66, 0.46, 0.32)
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
		ped.setup(player_car, shared_shadow, sh, pa, sk, i, chosen_scene, target_h, v_idx, _shared_npc_mat_cache)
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

	_lod_timer += delta
	if _lod_timer >= 0.20:
		_lod_timer = 0.0
		_update_pedestrian_lods()

	_manage_timer += delta
	if _manage_timer >= 0.50:
		_manage_timer = 0.0
		_fill_pedestrian_bubble(false)


func _update_pedestrian_lods() -> void:
	var ref_node: Node3D = _get_active_player_node()
	if ref_node == null:
		return
	var p3: Vector3 = ref_node.global_position
	var px: float = p3.x
	var pz: float = p3.z
	for ped: PedestrianAI in _pool:
		if ped.is_active:
			var dx: float = ped.global_position.x - px
			var dz: float = ped.global_position.z - pz
			ped.update_lod(dx * dx + dz * dz)


func _find_sidewalk_spot(player_xz: Vector2, min_d: float, max_d: float, prefer_fwd: Vector2) -> Dictionary:
	var best_cands: Array[Dictionary] = []
	var fallback_cands: Array[Dictionary] = []
	var q_min_x: float = player_xz.x - max_d
	var q_max_x: float = player_xz.x + max_d
	var q_min_z: float = player_xz.y - max_d
	var q_max_z: float = player_xz.y + max_d

	for seg: Dictionary in _sidewalks:
		if float(seg["max_x"]) < q_min_x or float(seg["min_x"]) > q_max_x:
			continue
		if float(seg["max_z"]) < q_min_z or float(seg["min_z"]) > q_max_z:
			continue
		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var seg_len: float = float(seg["len"])
		var sample_cnt: int = clampi(int(seg_len / 48.0), 4, 14)

		for s_i in range(sample_cnt):
			var t: float = lerpf(0.08, 0.92, float(s_i) / float(maxi(sample_cnt - 1, 1)))
			var pt: Vector2 = a.lerp(b, t)
			var d: float = pt.distance_to(player_xz)
			if d >= min_d and d <= max_d:
				var entry: Dictionary = {
					"a": a,
					"b": b,
					"t": t,
					"pos": pt,
					"y": float(seg.get("y", 0.03)),
					"away": seg.get("away", Vector2.ZERO)
				}
				if prefer_fwd.length_squared() > 0.1:
					if (pt - player_xz).normalized().dot(prefer_fwd) > 0.10:
						best_cands.append(entry)
					else:
						fallback_cands.append(entry)
				else:
					best_cands.append(entry)

	if not best_cands.is_empty():
		return best_cands[_rng.randi() % best_cands.size()]
	if not fallback_cands.is_empty():
		return fallback_cands[_rng.randi() % fallback_cands.size()]
	return {}


func _is_spot_clear(pt: Vector2) -> bool:
	for ped: PedestrianAI in _pool:
		if ped.is_active:
			var p2 := Vector2(ped.global_position.x, ped.global_position.z)
			if p2.distance_squared_to(pt) < 18.0: # 4.2m natural sidewalk spacing
				return false
	return true


func _fill_pedestrian_bubble(initial_burst: bool) -> void:
	var ref_node: Node3D = _get_active_player_node()
	if ref_node == null:
		return
	var p3: Vector3 = ref_node.global_position
	var player_xz := Vector2(p3.x, p3.z)
	var fwd3: Vector3 = -ref_node.global_transform.basis.z
	var fwd_xz := Vector2(fwd3.x, fwd3.z).normalized()
	var driving_fast: bool = (player_character == null or not player_character.visible) and player_car.speed_kmh > 22.0

	var active_count: int = 0
	for ped: PedestrianAI in _pool:
		if ped.is_active:
			var rel: Vector2 = Vector2(ped.global_position.x, ped.global_position.z) - player_xz
			var d: float = rel.length()
			var behind_far: bool = driving_fast and d > REAR_RECYCLE_DIST and rel.normalized().dot(fwd_xz) < -0.25
			if d > DESPAWN_DIST or behind_far or active_count >= _target_active_count:
				ped.deactivate()
			else:
				active_count += 1

	var budget: int = _target_active_count if initial_burst else 5
	var spawned: int = 0
	var min_d: float = 14.0 if initial_burst else SPAWN_MIN_DIST

	for ped: PedestrianAI in _pool:
		if active_count >= _target_active_count or spawned >= budget:
			break
		if ped.is_active:
			continue
		var prefer_dir: Vector2 = fwd_xz if (driving_fast and _rng.randf() < 0.78) else Vector2.ZERO
		var spot: Dictionary = _find_sidewalk_spot(player_xz, min_d, SPAWN_MAX_DIST, prefer_dir)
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
		ped.update_lod(pt.distance_squared_to(player_xz))
		active_count += 1
		spawned += 1
