extends Node3D
class_name WantedSystem

const Loc = preload("res://scripts/utils/Loc.gd")

signal wanted_state_changed(stars: int, is_evading: bool, cooldown_ratio: float, busted_ratio: float)
signal pursuit_escaped(stars_cleared: int, bonus_points: int)
signal player_busted(stars_cleared: int)
signal wanted_announcement(message: String)

const MAX_PURSUIT_UNITS := 4
const ROADBLOCK_UNITS := 2
const ESCAPE_COOLDOWN_SEC := 12.0
const ESCAPE_COOLDOWN_MIN_SEC := 6.8
const BUSTED_HOLD_SEC := 3.0
const FINE_PER_STAR := 250

# Patch 6.35: Fairer Collision Sensitivity & Chain-Crash Escalation Cooldown
const TRAFFIC_IGNORE_KMH := 50.0
const TRAFFIC_SEVERE_KMH := 85.0
const TRAFFIC_HEAT_MED := 18.0
const TRAFFIC_HEAT_SEVERE := 34.0
const PED_IGNORE_KMH := 12.0
const POLICE_IGNORE_KMH := 18.0
const STAR_ESCALATION_COOLDOWN := 6.0
const TRAFFIC_HIT_DEBOUNCE := 1.4

var graph: WaypointGraph
var player_car: CarPhysics
var _rng := RandomNumberGenerator.new()

var wanted_level: int = 0 # 0..3
var heat_points: float = 0.0
var is_evading: bool = false
var escape_timer: float = 0.0
var busted_timer: float = 0.0
var nearest_police_dist: float = 999.0
var last_busted_fine_paid: int = 0
var in_legal_race: bool = false

var _immunity_timer: float = 0.0
var _escalation_cooldown: float = 0.0
var _traffic_hit_cd: float = 0.0
var _warn_toast_cd: float = 0.0
var _speeding_timer: float = 0.0
var _check_timer: float = 0.0
var _roadblock_active: bool = false
var _roadblock_pos: Vector2 = Vector2.ZERO
var _roadblock_cooldown: float = 0.0

var _police_scene_cache: PackedScene = null
var _pursuit_pool: Array[PoliceAI] = []
var _roadblock_pool: Array[PoliceAI] = []
var _roadblock_barriers: Array[StaticBody3D] = []

var _siren_player: AudioStreamPlayer
var _crash_player: AudioStreamPlayer
var _audio_enabled: bool = true
var _master_volume: float = 0.85
var _system_enabled: bool = true


func setup(wp_graph: WaypointGraph, target_player: CarPhysics) -> void:
	graph = wp_graph
	player_car = target_player
	_rng.seed = 99881

	_setup_audio()
	_build_police_pools()

	if not GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.connect(_apply_settings)
	_apply_settings(GameConfig.settings)


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.disconnect(_apply_settings)
	_police_scene_cache = null


func _apply_settings(cfg: Dictionary) -> void:
	_system_enabled = bool(cfg.get("traffic_enabled", true))
	_audio_enabled = bool(cfg.get("audio_enabled", true))
	_master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)
	if not _system_enabled and wanted_level > 0:
		clear_wanted(false)
	if (not _audio_enabled or wanted_level == 0) and _siren_player != null and _siren_player.playing:
		_siren_player.stop()


func set_legal_race_mode(active: bool) -> void:
	in_legal_race = active
	if active:
		if wanted_level > 0:
			clear_wanted(false)
		heat_points = 0.0
		_speeding_timer = 0.0


func get_escape_cooldown_sec() -> float:
	var upg: float = GameData.get_active_upgrade_ratio()
	return lerpf(ESCAPE_COOLDOWN_SEC, ESCAPE_COOLDOWN_MIN_SEC, upg)


func get_spotted_radius() -> float:
	var upg: float = GameData.get_active_upgrade_ratio()
	return lerpf(65.0, 46.0, upg)


func get_fine_amount(stars: int = -1) -> int:
	var s: int = wanted_level if stars < 0 else stars
	return maxi(s, 0) * FINE_PER_STAR


func pay_fine_now() -> Dictionary:
	if wanted_level <= 0:
		var empty_res: Dictionary = {"ok": false, "cost": 0, "message": Loc.t("pol_no_fine")}
		return empty_res
	var cost: int = get_fine_amount(wanted_level)
	if not GameData.spend_cash(cost):
		var lack_res: Dictionary = {"ok": false, "cost": cost, "message": Loc.t("pol_fine_short") % cost}
		return lack_res
	clear_wanted(false)
	_immunity_timer = 4.5
	var ok_res: Dictionary = {"ok": true, "cost": cost, "message": Loc.t("pol_fine_paid") % cost}
	return ok_res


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
			var alpha: float = clampf(1.0 - smoothstep(0.05, 0.38, d), 0.0, 1.0) * 0.80
			img.set_pixel(x, y, Color(0.01, 0.01, 0.02, alpha))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _create_baked_siren_wav() -> AudioStreamWAV:
	var mix_rate: int = 11025
	var sample_count: int = 17640
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase: float = 0.0
	for i in range(sample_count):
		var t_norm: float = float(i) / float(sample_count)
		var freq: float = 830.0 - 210.0 * cos(t_norm * TAU)
		phase = fmod(phase + freq / float(mix_rate), 1.0)
		var s: float = tanh((sin(phase * TAU) * 0.72 + sin(phase * TAU * 2.0) * 0.22 + sin(phase * TAU * 3.0) * 0.18) * 1.2)
		var pcm: int = clampi(int(round(s * 29800.0)), -32768, 32767)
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
	var sample_count: int = 2646
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 9091
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var env: float = exp(-t * 10.5)
		var boom: float = sin(t * TAU * 24.0) * 0.56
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
	_siren_player = AudioStreamPlayer.new()
	_siren_player.stream = _create_baked_siren_wav()
	_siren_player.volume_db = -6.0
	add_child(_siren_player)

	_crash_player = AudioStreamPlayer.new()
	_crash_player.stream = _create_baked_crash_wav()
	_crash_player.volume_db = 2.0
	add_child(_crash_player)


func _load_shared_police_scene(model_path: String) -> PackedScene:
	if _police_scene_cache != null:
		return _police_scene_cache
	if model_path != "" and ResourceLoader.exists(model_path):
		var loaded_res: Resource = ResourceLoader.load(model_path)
		if loaded_res is PackedScene:
			_police_scene_cache = loaded_res as PackedScene
	return _police_scene_cache


func _build_police_pools() -> void:
	var shared_shadow: StandardMaterial3D = _create_shared_shadow_material()
	var police_spec: Dictionary = CarDatabase.get_police_vehicle_spec()
	var police_model_path: String = str(police_spec.get("model_path", ""))
	var shared_scene: PackedScene = _load_shared_police_scene(police_model_path)

	for i in range(MAX_PURSUIT_UNITS):
		var unit := PoliceAI.new()
		unit.name = "PolicePursuit_%d" % i
		add_child(unit)
		unit.setup(graph, player_car, police_spec, shared_shadow, i, shared_scene)
		unit.rammed_player.connect(_on_police_rammed)
		_pursuit_pool.append(unit)

	for i in range(ROADBLOCK_UNITS):
		var rb := PoliceAI.new()
		rb.name = "PoliceRoadblock_%d" % i
		add_child(rb)
		rb.setup(graph, player_car, police_spec, shared_shadow, 10 + i, shared_scene)
		rb.rammed_player.connect(_on_police_rammed)
		_roadblock_pool.append(rb)

	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.95, 0.36, 0.10)
	bar_mat.roughness = 0.65
	for i in range(2):
		var sb := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(2.8, 1.0, 0.8)
		col.shape = bshape
		sb.add_child(col)
		var mi := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(2.8, 1.0, 0.8)
		mi.mesh = bmesh
		mi.material_override = bar_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sb.add_child(mi)
		sb.position = Vector3(9000.0, 0.0, 9000.0)
		sb.visible = false
		sb.collision_layer = 0
		add_child(sb)
		_roadblock_barriers.append(sb)


func _tr_warn_traffic() -> String:
	var val: String = Loc.t("pol_warn_traffic")
	if val != "pol_warn_traffic":
		return val
	if GameData.get_language() == "ms":
		return "AMARAN: LANGGAR TRAFIK! Pandu berhati-hati atau polis akan bertindak."
	return "CAUTION: TRAFFIC COLLISION! Drive carefully or police will respond."


func report_traffic_collision(impact_speed_kmh: float, _hit_pos: Vector3) -> void:
	if GameData.cheat_never_wanted or in_legal_race or not _system_enabled or _immunity_timer > 0.0 or _traffic_hit_cd > 0.0:
		return
	var p_spd: float = player_car.speed_kmh if player_car != null else impact_speed_kmh
	# Ignore minor scrapes (< 50 km/h) or slow parking/reverse bumps
	if impact_speed_kmh < TRAFFIC_IGNORE_KMH:
		return
	if p_spd < 18.0 and impact_speed_kmh < 65.0:
		return

	_traffic_hit_cd = TRAFFIC_HIT_DEBOUNCE
	if impact_speed_kmh >= TRAFFIC_SEVERE_KMH:
		add_heat(TRAFFIC_HEAT_SEVERE, Loc.t("pol_reason_traffic"))
	else:
		# Medium hit (50..84 km/h): 2-hit heat buffer when not yet wanted
		var prev_stars: int = wanted_level
		add_heat(TRAFFIC_HEAT_MED, Loc.t("pol_reason_traffic"))
		if prev_stars == 0 and wanted_level == 0 and _warn_toast_cd <= 0.0:
			_warn_toast_cd = 3.0
			emit_signal("wanted_announcement", _tr_warn_traffic())


func report_pedestrian_collision(impact_speed_kmh: float, _hit_pos: Vector3) -> void:
	if GameData.cheat_never_wanted or in_legal_race or not _system_enabled or _immunity_timer > 0.0:
		return
	var p_spd: float = player_car.speed_kmh if player_car != null else impact_speed_kmh
	if impact_speed_kmh < PED_IGNORE_KMH and p_spd < PED_IGNORE_KMH:
		return
	var added: float = 44.0 if impact_speed_kmh > 35.0 else 34.0
	add_heat(added, Loc.t("pol_reason_ped"))


func _on_police_rammed(impact_speed_kmh: float) -> void:
	if _audio_enabled and _master_volume > 0.01 and _crash_player != null:
		_crash_player.pitch_scale = _rng.randf_range(0.88, 1.12)
		_crash_player.volume_db = 2.0 + linear_to_db(maxf(_master_volume, 0.02))
		_crash_player.play()
	if GameData.cheat_never_wanted or in_legal_race or not _system_enabled or _immunity_timer > 0.0:
		return
	if wanted_level == 0 and impact_speed_kmh < POLICE_IGNORE_KMH:
		return
	add_heat(38.0, Loc.t("pol_reason_cruiser"))


func add_heat(amount: float, reason: String = "") -> void:
	if GameData.cheat_never_wanted or in_legal_race or not _system_enabled or _immunity_timer > 0.0:
		return
	var is_mission_burst: bool = (amount >= 75.0)
	var next_heat: float = clampf(heat_points + amount, 0.0, 260.0)
	var new_stars: int = 0
	if next_heat >= 150.0:
		new_stars = 3
	elif next_heat >= 75.0:
		new_stars = 2
	elif next_heat >= 30.0:
		new_stars = 1

	if not is_mission_burst:
		if wanted_level > 0 and new_stars > wanted_level:
			if _escalation_cooldown > 0.0:
				new_stars = wanted_level
				var cap_heat: float = 74.0 if wanted_level == 1 else 149.0
				next_heat = minf(next_heat, cap_heat)
			else:
				new_stars = mini(new_stars, wanted_level + 1)
				if new_stars == 2 and next_heat >= 150.0:
					next_heat = 149.0
		elif wanted_level == 0 and new_stars > 1:
			new_stars = 1
			next_heat = minf(next_heat, 74.0)

	heat_points = next_heat

	if new_stars > wanted_level:
		wanted_level = new_stars
		_escalation_cooldown = STAR_ESCALATION_COOLDOWN
		is_evading = false
		escape_timer = get_escape_cooldown_sec()
		for unit: PoliceAI in _pursuit_pool:
			if unit.is_active:
				unit.aggression_level = wanted_level
		var msg: String = Loc.t("pol_level_up") % wanted_level
		if reason != "":
			msg = Loc.t("pol_level_reason") % [reason, wanted_level]
		emit_signal("wanted_announcement", msg)
		_manage_pursuit_units()
		_manage_roadblock()
	elif wanted_level > 0:
		is_evading = false
		escape_timer = get_escape_cooldown_sec()


func clear_wanted(award_escape: bool) -> void:
	var old_stars: int = wanted_level
	wanted_level = 0
	heat_points = 0.0
	is_evading = false
	escape_timer = 0.0
	busted_timer = 0.0
	nearest_police_dist = 999.0
	_speeding_timer = 0.0
	_escalation_cooldown = 0.0
	_traffic_hit_cd = 0.0
	_warn_toast_cd = 0.0

	for unit: PoliceAI in _pursuit_pool:
		unit.deactivate()
	_clear_roadblock()

	if _siren_player != null and _siren_player.playing:
		_siren_player.stop()

	emit_signal("wanted_state_changed", 0, false, 0.0, 0.0)
	if award_escape and old_stars > 0:
		var bonus: int = old_stars * 300
		emit_signal("pursuit_escaped", old_stars, bonus)


func _clear_roadblock() -> void:
	_roadblock_active = false
	for rb: PoliceAI in _roadblock_pool:
		rb.deactivate()
	for bar: StaticBody3D in _roadblock_barriers:
		bar.visible = false
		bar.collision_layer = 0
		bar.position = Vector3(9000.0, 0.0, 9000.0)


func get_active_police_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for unit: PoliceAI in _pursuit_pool:
		if unit.is_active:
			out.append(Vector2(unit.global_position.x, unit.global_position.z))
	if _roadblock_active:
		for rb: PoliceAI in _roadblock_pool:
			if rb.is_active:
				out.append(Vector2(rb.global_position.x, rb.global_position.z))
	return out


func get_roadblock_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _roadblock_active:
		out.append(_roadblock_pos)
	return out


func _desired_pursuit_count() -> int:
	if wanted_level <= 0:
		return 0
	if wanted_level == 1:
		return 1
	if wanted_level == 2:
		return 2
	return 3


func _process(delta: float) -> void:
	if GameData.cheat_never_wanted or in_legal_race:
		if wanted_level > 0:
			clear_wanted(false)
		heat_points = 0.0
		_speeding_timer = 0.0
		return

	if not _system_enabled or player_car == null or graph == null:
		return

	_immunity_timer = maxf(0.0, _immunity_timer - delta)
	_escalation_cooldown = maxf(0.0, _escalation_cooldown - delta)
	_traffic_hit_cd = maxf(0.0, _traffic_hit_cd - delta)
	_warn_toast_cd = maxf(0.0, _warn_toast_cd - delta)
	_roadblock_cooldown = maxf(0.0, _roadblock_cooldown - delta)

	# 1. Reckless speeding detector inside Pusat Bandar (> 128 km/h for 3.5s -> 1 Star)
	if wanted_level == 0 and _immunity_timer <= 0.0:
		if WorldMapData.is_city_center(player_car.global_position) and player_car.speed_kmh > 128.0:
			_speeding_timer += delta
			if _speeding_timer >= 3.5:
				_speeding_timer = 0.0
				add_heat(35.0, Loc.t("pol_reason_speed"))
		else:
			_speeding_timer = maxf(0.0, _speeding_timer - delta * 1.5)
			heat_points = maxf(0.0, heat_points - delta * 1.6)
		return

	if wanted_level <= 0:
		return

	# 2. Periodic Spawner, Recycler & 3-Star Roadblock Manager (every 0.35s)
	_check_timer += delta
	if _check_timer >= 0.35:
		_check_timer = 0.0
		_manage_pursuit_units()
		_manage_roadblock()

	# 3. Vision Cone / Spotted Check & Escape Cooldown + Busted Timer
	var spotted: bool = false
	var active_units: int = 0
	nearest_police_dist = 999.0

	for unit: PoliceAI in _pursuit_pool:
		if not unit.is_active:
			continue
		active_units += 1
		var d: float = unit.global_position.distance_to(player_car.global_position)
		nearest_police_dist = minf(nearest_police_dist, d)
		if unit.can_see_player():
			spotted = true

	if _roadblock_active:
		for rb: PoliceAI in _roadblock_pool:
			if rb.is_active:
				active_units += 1
				var rd: float = rb.global_position.distance_to(player_car.global_position)
				nearest_police_dist = minf(nearest_police_dist, rd)
				if rb.can_see_player():
					spotted = true

	var spot_r: float = get_spotted_radius()
	var esc_total: float = get_escape_cooldown_sec()
	var player_staying_put: bool = (player_car.speed_kmh < 22.0 and nearest_police_dist < 130.0)
	if spotted or nearest_police_dist < spot_r or player_staying_put:
		is_evading = false
		escape_timer = esc_total
	else:
		is_evading = true
		escape_timer = maxf(0.0, escape_timer - delta)
		if escape_timer <= 0.0:
			clear_wanted(true)
			return

	# Busted check: pinned by police (< 8.5m) while nearly stopped (< 12 km/h)
	if nearest_police_dist < 8.5 and player_car.speed_kmh < 12.0:
		busted_timer += delta
		if busted_timer >= BUSTED_HOLD_SEC:
			_trigger_busted()
			return
	else:
		busted_timer = maxf(0.0, busted_timer - delta * 2.0)

	# 4. Dynamic Siren Audio (ONLY plays when real active police units are within 160m)
	if _audio_enabled and _master_volume > 0.01 and _siren_player != null and active_units > 0 and nearest_police_dist < 160.0:
		if not _siren_player.playing:
			_siren_player.play()
		var prox: float = clampf(1.0 - (nearest_police_dist / 150.0), 0.12, 1.0)
		var base_db: float = lerpf(-9.0, 3.5, prox)
		_siren_player.volume_db = base_db + linear_to_db(maxf(_master_volume, 0.02))
	elif _siren_player != null and _siren_player.playing:
		_siren_player.stop()

	var cd_ratio: float = clampf(escape_timer / maxf(esc_total, 1.0), 0.0, 1.0)
	var bust_ratio: float = clampf(busted_timer / BUSTED_HOLD_SEC, 0.0, 1.0)
	emit_signal("wanted_state_changed", wanted_level, is_evading, cd_ratio, bust_ratio)


func _trigger_busted() -> void:
	var old_stars: int = wanted_level
	var fine_due: int = get_fine_amount(old_stars)
	var fine_paid: int = mini(fine_due, GameData.cash)
	if fine_paid > 0:
		GameData.spend_cash(fine_paid)
	last_busted_fine_paid = fine_paid

	clear_wanted(false)
	_immunity_timer = 4.5
	if player_car != null:
		player_car.place_on_race_grid(WorldMapData.POLICE_STATION_SPAWN, WorldMapData.POLICE_STATION_YAW)
	emit_signal("player_busted", old_stars)


func _manage_pursuit_units() -> void:
	var p3: Vector3 = player_car.global_position
	var player_xz := Vector2(p3.x, p3.z)
	var desired: int = _desired_pursuit_count()
	var active_count: int = 0
	var active_positions: Array[Vector2] = []

	for unit: PoliceAI in _pursuit_pool:
		if unit.is_active:
			var dist: float = unit.global_position.distance_to(p3)
			if dist > 185.0 or active_count >= desired:
				unit.deactivate()
			else:
				unit.aggression_level = wanted_level
				active_count += 1
				active_positions.append(Vector2(unit.global_position.x, unit.global_position.z))

	if active_count >= desired:
		return

	# While player is actively evading, do NOT magically teleport fresh police right next to them
	if is_evading and active_count > 0:
		return

	var upg_ratio: float = GameData.get_active_upgrade_ratio()
	var spawn_min_d: float = lerpf(34.0, 48.0, upg_ratio) if not is_evading else 98.0
	var spawn_max_d: float = lerpf(60.0, 82.0, upg_ratio) if not is_evading else 148.0

	for unit: PoliceAI in _pursuit_pool:
		if active_count >= desired:
			break
		if unit.is_active:
			continue

		var spawn_3d := Vector3.ZERO
		var found_spot: bool = false

		if p3.y < 4.0:
			var spot: Dictionary = graph.find_police_spawn_near(player_xz, spawn_min_d, spawn_max_d, _rng, active_positions)
			if not spot.is_empty():
				var s2: Vector2 = spot["pos"]
				spawn_3d = Vector3(s2.x, 0.05, s2.y)
				found_spot = true

		if not found_spot:
			var back_dir: Vector3 = player_car.global_transform.basis.z
			back_dir.y = 0.0
			if back_dir.length_squared() < 0.05:
				back_dir = Vector3(0.0, 0.0, 1.0)
			back_dir = back_dir.normalized()
			var side_jit: Vector3 = player_car.global_transform.basis.x * float((active_count - 1) * 5)
			spawn_3d = p3 + back_dir * 34.0 + side_jit
			spawn_3d.x = clampf(spawn_3d.x, WorldMapData.DRIVE_MIN_X + 10.0, WorldMapData.DRIVE_MAX_X - 10.0)
			spawn_3d.z = clampf(spawn_3d.z, WorldMapData.DRIVE_MIN_Z + 10.0, WorldMapData.DRIVE_MAX_Z - 10.0)
			spawn_3d.y = maxf(p3.y + 0.15, 0.05)

		var s2_final := Vector2(spawn_3d.x, spawn_3d.z)
		var to_p: Vector2 = (player_xz - s2_final).normalized()
		var yaw: float = atan2(-to_p.x, -to_p.y)
		unit.activate_pursuit(spawn_3d, yaw, wanted_level)
		active_positions.append(s2_final)
		active_count += 1


func _manage_roadblock() -> void:
	if wanted_level < 3:
		if _roadblock_active:
			_clear_roadblock()
		return

	var p3: Vector3 = player_car.global_position
	var player_xz := Vector2(p3.x, p3.z)

	if _roadblock_active:
		if _roadblock_pos.distance_to(player_xz) > 190.0:
			_clear_roadblock()
			_roadblock_cooldown = 8.0
		return

	if _roadblock_cooldown > 0.0 or player_car.speed_kmh < 35.0:
		return

	var fwd3: Vector3 = -player_car.global_transform.basis.z
	var fwd_xz := Vector2(fwd3.x, fwd3.z)
	var spot: Dictionary = graph.find_roadblock_spot_ahead(player_xz, fwd_xz, 105.0)
	if spot.is_empty():
		return

	var pos2: Vector2 = spot["pos"]
	var road_dir: Vector2 = spot["dir"]
	var perp := Vector2(-road_dir.y, road_dir.x)
	var block_yaw: float = atan2(-perp.x, -perp.y)

	_roadblock_pool[0].activate_roadblock(Vector3(pos2.x - perp.x * 3.0, 0.04, pos2.y - perp.y * 3.0), block_yaw + 0.18)
	_roadblock_pool[1].activate_roadblock(Vector3(pos2.x + perp.x * 3.0, 0.04, pos2.y + perp.y * 3.0), block_yaw - 0.18)

	var bar_yaw: float = atan2(-road_dir.x, -road_dir.y)
	_roadblock_barriers[0].position = Vector3(pos2.x - road_dir.x * 2.2, 0.50, pos2.y - road_dir.y * 2.2)
	_roadblock_barriers[0].rotation = Vector3(0.0, bar_yaw, 0.0)
	_roadblock_barriers[0].visible = true
	_roadblock_barriers[0].collision_layer = 1

	_roadblock_barriers[1].position = Vector3(pos2.x + perp.x * 6.0, 0.50, pos2.y + perp.y * 6.0)
	_roadblock_barriers[1].rotation = Vector3(0.0, bar_yaw, 0.0)
	_roadblock_barriers[1].visible = true
	_roadblock_barriers[1].collision_layer = 1

	_roadblock_active = true
	_roadblock_pos = pos2
	emit_signal("wanted_announcement", Loc.t("pol_roadblock"))
