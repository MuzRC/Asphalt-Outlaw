extends Node3D
class_name MissionManager

const Loc = preload("res://scripts/utils/Loc.gd")

signal mission_state_changed(active: bool, title: String, detail: String, target_xz: Vector2)
signal mission_announcement(message: String)

const PAY_AND_SPRAY_WANTED_COST := 300

var player_car: CarPhysics
var wanted_sys: WantedSystem

# Active mission runtime state
var active_mission_id: String = ""
var active_mission_type: String = "" # "delivery", "sprint", "drift", "getaway"
var active_mission_title: String = ""
var active_mission_title_key: String = ""
var active_reward_cash: int = 0
var active_reward_xp: int = 0
var mission_timer: float = 0.0
var mission_checkpoints: Array[Vector2] = []
var checkpoint_idx: int = 0
var drift_target_points: int = 0
var drift_accum_points: int = 0
var _last_drift_chunk: int = 0
var _mission_start_hp: float = 100.0

var _mission_defs: Array[Dictionary] = []
var _start_beacons: Array[MeshInstance3D] = []
var _active_beacon: MeshInstance3D
var _crate_nodes: Dictionary = {} # crate_id -> MeshInstance3D
var _crate_positions: Dictionary = {} # crate_id -> Vector3
var _crate_rewards: Dictionary = {} # crate_id -> int
var _total_crates_count: int = 40
var _repair_cooldown: float = 0.0
var _start_cooldown: float = 0.0
var _spin_t: float = 0.0

var _sfx_player: AudioStreamPlayer
var _wav_chime: AudioStreamWAV
var _wav_fanfare: AudioStreamWAV
var _audio_enabled: bool = true
var _master_volume: float = 0.85


func setup(target_player: CarPhysics, target_wanted: WantedSystem) -> void:
	player_car = target_player
	wanted_sys = target_wanted

	if player_car != null:
		player_car.drift_updated.connect(_on_player_drift_updated)
	if wanted_sys != null:
		wanted_sys.pursuit_escaped.connect(_on_pursuit_escaped)
		wanted_sys.player_busted.connect(_on_player_busted)

	_setup_mission_sfx()
	_apply_audio_settings(GameConfig.settings)
	if not GameConfig.settings_changed.is_connected(_apply_audio_settings):
		GameConfig.settings_changed.connect(_apply_audio_settings)
	if not GameData.language_changed.is_connected(_on_language_changed):
		GameData.language_changed.connect(_on_language_changed)

	_define_missions()
	_spawn_mission_beacons()
	_spawn_active_checkpoint_beacon()
	_spawn_hidden_crates()


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_audio_settings):
		GameConfig.settings_changed.disconnect(_apply_audio_settings)
	if GameData.language_changed.is_connected(_on_language_changed):
		GameData.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_new_lang: String) -> void:
	if active_mission_id != "" and active_mission_title_key != "":
		active_mission_title = Loc.t(active_mission_title_key)


func _apply_audio_settings(cfg: Dictionary) -> void:
	_audio_enabled = bool(cfg.get("audio_enabled", true))
	_master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)


func _bake_two_note_wav(f1: float, f2: float, dur: float) -> AudioStreamWAV:
	var mix_rate: int = 11025
	var count: int = int(float(mix_rate) * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(count)
		var freq: float = f1 if t < 0.42 else f2
		phase = fmod(phase + freq / float(mix_rate), 1.0)
		var env: float = minf(t * 16.0, 1.0) * (1.0 - t * 0.82)
		var s: float = (sin(phase * TAU) * 0.72 + sin(phase * TAU * 2.0) * 0.25) * env
		var pcm: int = clampi(int(round(s * 29500.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _setup_mission_sfx() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)
	_wav_chime = _bake_two_note_wav(784.0, 1175.0, 0.24)
	_wav_fanfare = _bake_two_note_wav(587.0, 880.0, 0.42)


func _play_sfx(wav: AudioStreamWAV, pitch: float = 1.0) -> void:
	if not _audio_enabled or _master_volume <= 0.01 or _sfx_player == null or wav == null:
		return
	_sfx_player.stream = wav
	_sfx_player.pitch_scale = pitch
	_sfx_player.volume_db = 2.0 + linear_to_db(maxf(_master_volume, 0.02))
	_sfx_player.play()


func _define_missions() -> void:
	# Original 6 Pusat Bandar Missions
	var pts_express: Array[Vector2] = [Vector2(160.0, 0.0), Vector2(285.0, -240.0)]
	var pts_coastal: Array[Vector2] = [Vector2(416.0, 416.0), Vector2(416.0, 0.0), Vector2(416.0, -416.0), Vector2(160.0, -416.0)]
	var pts_drift: Array[Vector2] = [Vector2(285.0, -285.0)]
	var pts_getaway: Array[Vector2] = [Vector2(-160.0, 0.0)]
	var pts_touge: Array[Vector2] = [Vector2(-320.0, -180.0), Vector2(-320.0, -335.0), Vector2(-165.0, -420.0)]
	var pts_courier: Array[Vector2] = [Vector2(-160.0, 412.0), Vector2(-160.0, 160.0), Vector2(0.0, 95.0)]

	# Patch 6.22: 6 New Long-Distance & Cross-Zone Missions across 8 km x 2 km (16 Zones)
	var pts_trans_island: Array[Vector2] = [
		Vector2(-420.0, -420.0),
		Vector2(420.0, -960.0),
		Vector2(2420.0, -960.0),
		Vector2(3780.0, -1055.0),
		Vector2(4120.0, -1290.0)
	]
	var pts_west_fuel: Array[Vector2] = [
		Vector2(-2420.0, 0.0),
		Vector2(-3090.0, -220.0),
		Vector2(-2940.0, -1115.0),
		Vector2(-2235.0, -1185.0)
	]
	var pts_airstrip_drag: Array[Vector2] = [
		Vector2(1235.0, -210.0),
		Vector2(1500.0, -420.0),
		Vector2(2420.0, -420.0),
		Vector2(3420.0, -420.0),
		Vector2(2920.0, 0.0)
	]
	var pts_east_drift: Array[Vector2] = [Vector2(3940.0, -212.0)]
	var pts_village_resort: Array[Vector2] = [
		Vector2(1500.0, -960.0),
		Vector2(1960.0, -1185.0),
		Vector2(2950.0, -690.0),
		Vector2(2920.0, 180.0)
	]
	var pts_highway_getaway: Array[Vector2] = [Vector2(0.0, -960.0)]

	_mission_defs = [
		{
			"id": "express_dock",
			"type": "delivery",
			"title_key": "mis_express_dock",
			"start": Vector2(0.0, 128.0),
			"points": pts_express,
			"time": 58.0,
			"cash": 1400,
			"xp": 180,
			"color": Color(0.98, 0.78, 0.16)
		},
		{
			"id": "coastal_sprint",
			"type": "sprint",
			"title_key": "mis_coastal_sprint",
			"start": Vector2(160.0, 412.0),
			"points": pts_coastal,
			"time": 75.0,
			"cash": 2100,
			"xp": 260,
			"color": Color(0.20, 0.78, 0.98)
		},
		{
			"id": "dock_drift",
			"type": "drift",
			"title_key": "mis_dock_drift",
			"start": Vector2(285.0, -250.0),
			"points": pts_drift,
			"target_drift": 480,
			"time": 40.0,
			"cash": 1600,
			"xp": 220,
			"color": Color(0.95, 0.36, 0.16)
		},
		{
			"id": "getaway_contract",
			"type": "getaway",
			"title_key": "mis_getaway_contract",
			"start": Vector2(-160.0, 0.0),
			"points": pts_getaway,
			"heat": 85.0,
			"stars_label": 2,
			"time": 90.0,
			"cash": 2600,
			"xp": 320,
			"color": Color(0.86, 0.24, 0.94)
		},
		{
			"id": "touge_cargo",
			"type": "delivery",
			"title_key": "mis_touge_cargo",
			"start": Vector2(-160.0, -160.0),
			"points": pts_touge,
			"time": 78.0,
			"cash": 1800,
			"xp": 240,
			"color": Color(0.24, 0.90, 0.48)
		},
		{
			"id": "coastal_courier",
			"type": "delivery",
			"title_key": "mis_coastal_courier",
			"start": Vector2(0.0, 412.0),
			"points": pts_courier,
			"time": 68.0,
			"cash": 1500,
			"xp": 200,
			"color": Color(0.98, 0.56, 0.24)
		},
		{
			"id": "trans_island_cargo",
			"type": "delivery",
			"title_key": "mis_trans_island_cargo",
			"start": Vector2(-1040.0, -180.0),
			"points": pts_trans_island,
			"time": 260.0,
			"cash": 6500,
			"xp": 750,
			"color": Color(0.99, 0.84, 0.14)
		},
		{
			"id": "west_fuel_run",
			"type": "delivery",
			"title_key": "mis_west_fuel_run",
			"start": Vector2(-1920.0, 0.0),
			"points": pts_west_fuel,
			"time": 195.0,
			"cash": 4200,
			"xp": 480,
			"color": Color(0.96, 0.48, 0.14)
		},
		{
			"id": "airstrip_drag",
			"type": "sprint",
			"title_key": "mis_airstrip_drag",
			"start": Vector2(815.0, -210.0),
			"points": pts_airstrip_drag,
			"time": 135.0,
			"cash": 3400,
			"xp": 380,
			"color": Color(0.18, 0.82, 0.98)
		},
		{
			"id": "east_drift_pro",
			"type": "drift",
			"title_key": "mis_east_drift_pro",
			"start": Vector2(3940.0, -120.0),
			"points": pts_east_drift,
			"target_drift": 750,
			"time": 55.0,
			"cash": 2800,
			"xp": 340,
			"color": Color(0.98, 0.30, 0.18)
		},
		{
			"id": "village_resort_courier",
			"type": "delivery",
			"title_key": "mis_village_resort_courier",
			"start": Vector2(1820.0, 0.0),
			"points": pts_village_resort,
			"time": 175.0,
			"cash": 3800,
			"xp": 440,
			"color": Color(0.22, 0.92, 0.54)
		},
		{
			"id": "highway_getaway_pro",
			"type": "getaway",
			"title_key": "mis_highway_getaway_pro",
			"start": Vector2(0.0, -960.0),
			"points": pts_highway_getaway,
			"heat": 165.0,
			"stars_label": 3,
			"time": 135.0,
			"cash": 4500,
			"xp": 520,
			"color": Color(0.92, 0.20, 0.88)
		}
	]


func _get_weather_reward_mult() -> float:
	var w_mode: int = GameConfig.get_weather_mode()
	if w_mode == GameConfig.WeatherMode.HUJAN_RENYAI or w_mode == GameConfig.WeatherMode.HUJAN_LEBAT:
		return 1.35
	if w_mode == GameConfig.WeatherMode.MALAM or w_mode == GameConfig.WeatherMode.TENGAH_MALAM or w_mode == GameConfig.WeatherMode.KABUS_TEBAL:
		return 1.20
	return 1.0


func _get_commercial_vehicle_bonus() -> Dictionary:
	var vis_cfg: Dictionary = GameData.get_active_visual_config()
	var mpath: String = str(vis_cfg.get("model_path", "")).to_lower()
	if "kenworth" in mpath:
		var out_kw: Dictionary = {"mult": 1.60, "tag": "Kenworth +60%"}
		return out_kw
	if "f-150" in mpath or "f150" in mpath:
		var out_f150: Dictionary = {"mult": 1.35, "tag": "F-150 +35%"}
		return out_f150
	if "hiace" in mpath:
		var out_hiace: Dictionary = {"mult": 1.20, "tag": "Hiace +20%"}
		return out_hiace
	var out_base: Dictionary = {"mult": 1.0, "tag": ""}
	return out_base


func _make_beacon_cylinder(radius: float, height: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 16
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.42)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _spawn_mission_beacons() -> void:
	for m: Dictionary in _mission_defs:
		var st: Vector2 = m["start"]
		var col: Color = m["color"]
		var mi: MeshInstance3D = _make_beacon_cylinder(4.8, 7.0, col)
		mi.position = Vector3(st.x, 3.5, st.y)
		add_child(mi)
		_start_beacons.append(mi)


func _spawn_active_checkpoint_beacon() -> void:
	# Tall vertical column (58m) so checkpoints tower clearly even on 36m Touge 2 Summit
	_active_beacon = _make_beacon_cylinder(6.4, 58.0, Color(0.99, 0.84, 0.16))
	_active_beacon.visible = false
	add_child(_active_beacon)


func _get_all_crate_coords() -> Array[Vector3]:
	var out: Array[Vector3] = [
		# Original 20 Pusat Bandar & Touge 1 Crates (crate_00..crate_19 — kept identical for save compatibility)
		Vector3(0.0, 1.1, -180.0),
		Vector3(-160.0, 1.1, 180.0),
		Vector3(160.0, 1.1, 180.0),
		Vector3(160.0, 1.1, -180.0),
		Vector3(-420.0, 1.1, 0.0),
		Vector3(420.0, 1.1, 0.0),
		Vector3(0.0, 1.1, 420.0),
		Vector3(0.0, 1.1, -420.0),
		Vector3(-420.0, 1.1, 420.0),
		Vector3(420.0, 1.1, 420.0),
		Vector3(420.0, 1.1, -420.0),
		Vector3(-420.0, 1.1, -420.0),
		Vector3(240.0, 1.1, -310.0),
		Vector3(345.0, 1.1, -355.0),
		Vector3(-320.0, 15.1, -180.0),
		Vector3(-320.0, 27.1, -335.0),
		Vector3(-165.0, 14.1, -335.0),
		Vector3(465.0, 1.1, 220.0),
		Vector3(180.0, 1.1, 465.0),
		Vector3(-265.0, 1.1, 180.0),

		# Patch 6.22: 20 New Crates across the 15 Expanded Zones (crate_20..crate_39, +RM 500 each)
		Vector3(-3090.0, 13.2, -210.0),  # S1 Tebing Rumah Api (elevated Y=12m)
		Vector3(-3260.0, 2.3, 300.0),    # S1 Jeti Barat
		Vector3(-1925.0, 1.1, -220.0),   # S2 Loji Minyak (bawah jambatan paip)
		Vector3(-1180.0, 1.1, -295.0),   # S3 Pelabuhan Barat (celah kontena)
		Vector3(-790.0, 1.1, 240.0),     # S3 Depoh Selatan
		Vector3(-2940.0, 15.2, -1115.0), # N1 Puncak Empangan (elevated Y=14m)
		Vector3(-2235.0, 15.2, -1185.0), # N2 Teres Atas Kuari (elevated Y=14m)
		Vector3(-1920.0, 1.1, -660.0),   # N2 Tapak Pembinaan Selatan
		Vector3(-920.0, 1.1, -1190.0),   # N3 Taman Perindustrian Utara
		Vector3(230.0, 1.2, -650.0),     # N4 Taman Rekreasi Pinggir Bandar
		Vector3(1020.0, 1.1, -210.0),    # S5 Tengah Landasan Terbang (Airstrip)
		Vector3(1020.0, 1.1, 300.0),     # S5 Padang Latihan Drift
		Vector3(1990.0, 1.1, 180.0),     # S6 Desa Timur
		Vector3(1000.0, 1.1, -715.0),    # N5 Laman Bangsal Ladang
		Vector3(1960.0, 7.6, -1185.0),   # N6 Puncak Jambatan Lembah Desa (Y=6.5m)
		Vector3(2950.0, 11.2, -690.0),   # N7 Pelantar Tinjauan Kaki Bukit (Y=10m)
		Vector3(4120.0, 37.2, -1290.0),  # N8 Puncak Tertinggi Touge 2 (Y=36m)
		Vector3(2920.0, 1.1, 355.0),     # S7 Pantai Resort Timur
		Vector3(3940.0, 1.1, -290.0),    # S8 Litar Drift Park
		Vector3(3950.0, 1.1, 220.0)      # S8 Arena Gymkhana Timur
	]
	return out


func _spawn_hidden_crates() -> void:
	var coords: Array[Vector3] = _get_all_crate_coords()
	_total_crates_count = coords.size()
	var crate_mat := StandardMaterial3D.new()
	crate_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crate_mat.albedo_color = Color(0.99, 0.80, 0.14)

	var box := BoxMesh.new()
	box.size = Vector3(1.5, 1.5, 1.5)

	for i in range(coords.size()):
		var cid: String = "crate_%02d" % i
		if GameData.is_crate_collected(cid):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = crate_mat
		mi.position = coords[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_crate_nodes[cid] = mi
		_crate_positions[cid] = coords[i]
		_crate_rewards[cid] = 500 if i >= 20 else 400


func get_mission_start_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m: Dictionary in _mission_defs:
		out.append({
			"pos": m["start"],
			"color": m["color"],
			"title": Loc.t(str(m["title_key"]))
		})
	return out


func get_remaining_crate_xz() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for cid_var: Variant in _crate_positions.keys():
		var cid: String = str(cid_var)
		var p3: Vector3 = _crate_positions[cid]
		out.append(Vector2(p3.x, p3.z))
	return out


func start_nearest_mission() -> void:
	if active_mission_id != "" or player_car == null:
		return
	var p2 := Vector2(player_car.global_position.x, player_car.global_position.z)
	var best_idx: int = 0
	var best_d: float = 99999999.0
	for i in range(_mission_defs.size()):
		var st: Vector2 = _mission_defs[i]["start"]
		var d: float = p2.distance_to(st)
		if d < best_d:
			best_d = d
			best_idx = i
	_begin_mission(_mission_defs[best_idx])


func cancel_active_mission() -> void:
	if active_mission_id == "":
		return
	active_mission_id = ""
	active_mission_type = ""
	active_mission_title_key = ""
	_active_beacon.visible = false
	_set_start_beacons_visible(true)
	_start_cooldown = 4.0
	emit_signal("mission_state_changed", false, "", "", Vector2.INF)
	emit_signal("mission_announcement", Loc.t("mis_cancelled"))


func _set_start_beacons_visible(vis: bool) -> void:
	for b: MeshInstance3D in _start_beacons:
		b.visible = vis


func _begin_mission(def: Dictionary) -> void:
	active_mission_id = str(def["id"])
	active_mission_type = str(def["type"])
	active_mission_title_key = str(def["title_key"])
	active_mission_title = Loc.t(active_mission_title_key)
	active_reward_cash = int(def["cash"])
	active_reward_xp = int(def["xp"])
	mission_timer = float(def["time"])
	checkpoint_idx = 0
	drift_accum_points = 0
	_last_drift_chunk = 0
	drift_target_points = int(def.get("target_drift", 0))
	_mission_start_hp = player_car.vehicle_health if player_car != null else 100.0

	mission_checkpoints.clear()
	var pts: Array = def["points"]
	for pt: Variant in pts:
		mission_checkpoints.append(pt as Vector2)

	_set_start_beacons_visible(false)
	_play_sfx(_wav_fanfare, 0.92)

	if active_mission_type == "getaway":
		_active_beacon.visible = false
		var heat_amt: float = float(def.get("heat", 85.0))
		var stars_lbl: int = int(def.get("stars_label", 2))
		if wanted_sys != null:
			wanted_sys.add_heat(heat_amt, active_mission_title + "!")
		emit_signal("mission_announcement", Loc.t("mis_start_getaway") % stars_lbl)
		emit_signal("mission_state_changed", true, active_mission_title, Loc.t("mis_detail_getaway_init"), Vector2.INF)
	elif active_mission_type == "drift":
		var spot: Vector2 = mission_checkpoints[0]
		_active_beacon.position = Vector3(spot.x, 28.0, spot.y)
		_active_beacon.visible = true
		emit_signal("mission_announcement", Loc.t("mis_start_drift") % drift_target_points)
		emit_signal("mission_state_changed", true, active_mission_title, Loc.t("mis_detail_drift_init") % [drift_target_points, mission_timer], spot)
	else:
		var cp: Vector2 = mission_checkpoints[0]
		_active_beacon.position = Vector3(cp.x, 28.0, cp.y)
		_active_beacon.visible = true
		emit_signal("mission_announcement", Loc.t("mis_start_cp") % active_mission_title)
		emit_signal("mission_state_changed", true, active_mission_title, Loc.t("mis_detail_cp_init") % [mission_checkpoints.size(), mission_timer], cp)


func _complete_active_mission() -> void:
	var title: String = active_mission_title
	var m_type: String = active_mission_type
	var base_cash: int = active_reward_cash
	var r_xp: int = active_reward_xp
	active_mission_id = ""
	active_mission_type = ""
	active_mission_title_key = ""
	_active_beacon.visible = false
	_set_start_beacons_visible(true)
	_start_cooldown = 5.0

	var bonus_tags: Array[String] = []
	var veh_bonus: Dictionary = _get_commercial_vehicle_bonus()
	var veh_mult: float = float(veh_bonus.get("mult", 1.0))
	var veh_tag: String = str(veh_bonus.get("tag", ""))
	if veh_tag != "":
		bonus_tags.append(veh_tag)

	var w_mult: float = _get_weather_reward_mult()
	if w_mult > 1.30:
		bonus_tags.append(Loc.t("bonus_rain_plain"))
	elif w_mult > 1.15:
		bonus_tags.append(Loc.t("bonus_night_plain"))

	var safe_cargo: bool = false
	if (m_type == "delivery" or m_type == "sprint") and player_car != null:
		var hp_lost: float = maxf(0.0, _mission_start_hp - player_car.vehicle_health)
		if hp_lost < 10.0:
			safe_cargo = true
			bonus_tags.append(Loc.t("bonus_safe_cargo"))

	var total_mult: float = (veh_mult * w_mult) + (0.30 if safe_cargo else 0.0)
	var final_cash: int = int(round(float(base_cash) * total_mult))

	GameData.record_mission_complete(final_cash, r_xp)
	_play_sfx(_wav_fanfare, 1.15)
	emit_signal("mission_state_changed", false, "", "", Vector2.INF)

	var tag_suffix: String = ""
	if not bonus_tags.is_empty():
		tag_suffix = " [" + ", ".join(bonus_tags) + "]"
	emit_signal("mission_announcement", Loc.t("mis_complete") % [title, final_cash, tag_suffix])


func _fail_active_mission(reason: String) -> void:
	active_mission_id = ""
	active_mission_type = ""
	active_mission_title_key = ""
	_active_beacon.visible = false
	_set_start_beacons_visible(true)
	_start_cooldown = 4.0
	emit_signal("mission_state_changed", false, "", "", Vector2.INF)
	emit_signal("mission_announcement", Loc.t("mis_failed") % reason)


func _on_player_drift_updated(active: bool, _angle: float, points: int) -> void:
	if active_mission_type != "drift" or active_mission_id == "":
		return
	if active:
		var delta_pts: int = maxi(points - _last_drift_chunk, 0)
		_last_drift_chunk = points
		drift_accum_points += delta_pts
		if drift_accum_points >= drift_target_points:
			_complete_active_mission()
	else:
		_last_drift_chunk = 0


func _on_pursuit_escaped(_stars: int, _bonus: int) -> void:
	if active_mission_type == "getaway" and active_mission_id != "":
		_complete_active_mission()


func _on_player_busted(_stars: int) -> void:
	if active_mission_id != "":
		_fail_active_mission(Loc.t("mis_fail_busted"))


func _process(delta: float) -> void:
	if player_car == null:
		return

	_spin_t += delta
	_repair_cooldown = maxf(0.0, _repair_cooldown - delta)
	_start_cooldown = maxf(0.0, _start_cooldown - delta)

	var p3: Vector3 = player_car.global_position
	var p2 := Vector2(p3.x, p3.z)

	# 1. Spin nearby crates & check collection (distance-gated for mobile CPU efficiency)
	var collected_now: Array[String] = []
	for cid_var: Variant in _crate_nodes.keys():
		var cid: String = str(cid_var)
		var cpos: Vector3 = _crate_positions[cid]
		var d_sq: float = p3.distance_squared_to(cpos)
		if d_sq < 102400.0: # Within 320m
			var mi: MeshInstance3D = _crate_nodes[cid]
			mi.rotation.y = _spin_t * 2.2
			if d_sq < 18.0:
				collected_now.append(cid)

	for cid: String in collected_now:
		var mi: MeshInstance3D = _crate_nodes[cid]
		mi.queue_free()
		_crate_nodes.erase(cid)
		_crate_positions.erase(cid)
		var reward_rm: int = int(_crate_rewards.get(cid, 400))
		_crate_rewards.erase(cid)
		if GameData.mark_crate_collected(cid, reward_rm, 80):
			_play_sfx(_wav_chime, 1.05)
			emit_signal("mission_announcement", Loc.t("mis_crate_found") % [GameData.collected_crates.size(), _total_crates_count, reward_rm])

	# 2. Check Paid Repair / Pay-and-Spray Stations
	if _repair_cooldown <= 0.0:
		for st: Vector2 in WorldMapData.get_repair_stations():
			if p2.distance_to(st) < 7.5 and player_car.speed_kmh < 35.0:
				_trigger_repair_station()
				break

	# 3. Check Mission Start Beacons (when no mission active)
	if active_mission_id == "":
		if _start_cooldown <= 0.0:
			for m: Dictionary in _mission_defs:
				var st: Vector2 = m["start"]
				if p2.distance_to(st) < 6.5:
					_begin_mission(m)
					break
		return

	# 4. Update Active Mission
	mission_timer -= delta
	if mission_timer <= 0.0:
		_fail_active_mission(Loc.t("mis_fail_timeout"))
		return

	if active_mission_type == "delivery" or active_mission_type == "sprint":
		var cp: Vector2 = mission_checkpoints[checkpoint_idx]
		var d_cp: float = p2.distance_to(cp)
		if d_cp < 10.5:
			checkpoint_idx += 1
			if checkpoint_idx >= mission_checkpoints.size():
				_complete_active_mission()
				return
			var next_cp: Vector2 = mission_checkpoints[checkpoint_idx]
			_active_beacon.position = Vector3(next_cp.x, 28.0, next_cp.y)
			_play_sfx(_wav_chime, 1.12)
			emit_signal("mission_announcement", Loc.t("mis_cp_reached") % [checkpoint_idx, mission_checkpoints.size()])
		var cur_cp: Vector2 = mission_checkpoints[checkpoint_idx]
		emit_signal("mission_state_changed", true, active_mission_title, Loc.t("mis_detail_cp_run") % [
			checkpoint_idx + 1, mission_checkpoints.size(), int(p2.distance_to(cur_cp)), mission_timer
		], cur_cp)
	elif active_mission_type == "drift":
		var spot: Vector2 = mission_checkpoints[0]
		emit_signal("mission_state_changed", true, active_mission_title, Loc.t("mis_detail_drift_run") % [
			drift_accum_points, drift_target_points, mission_timer
		], spot)
	elif active_mission_type == "getaway":
		emit_signal("mission_state_changed", true, active_mission_title, Loc.t("mis_detail_getaway_run") % mission_timer, Vector2.INF)


func _trigger_repair_station() -> void:
	if player_car == null:
		return

	var repair_cost: int = player_car.get_repair_cost(false)
	var has_wanted: bool = (wanted_sys != null and wanted_sys.wanted_level > 0)

	if repair_cost <= 0 and not has_wanted:
		_repair_cooldown = 3.5
		emit_signal("mission_announcement", Loc.t("shop_good"))
		return

	if has_wanted and repair_cost > 0:
		var total_cost: int = repair_cost + PAY_AND_SPRAY_WANTED_COST
		if GameData.spend_cash(total_cost):
			_repair_cooldown = 8.0
			player_car.repair_vehicle()
			wanted_sys.clear_wanted(false)
			_play_sfx(_wav_chime, 0.85)
			emit_signal("mission_announcement", Loc.t("shop_pns_both") % total_cost)
		elif GameData.spend_cash(repair_cost):
			_repair_cooldown = 6.0
			player_car.repair_vehicle()
			_play_sfx(_wav_chime, 1.0)
			emit_signal("mission_announcement", Loc.t("shop_rep_need_wanted") % [repair_cost, PAY_AND_SPRAY_WANTED_COST])
		else:
			_repair_cooldown = 4.0
			emit_signal("mission_announcement", Loc.t("shop_short_both") % [repair_cost, total_cost])
		return

	if has_wanted:
		if GameData.spend_cash(PAY_AND_SPRAY_WANTED_COST):
			_repair_cooldown = 8.0
			wanted_sys.clear_wanted(false)
			_play_sfx(_wav_chime, 0.85)
			emit_signal("mission_announcement", Loc.t("shop_pns_wanted") % PAY_AND_SPRAY_WANTED_COST)
		else:
			_repair_cooldown = 4.0
			emit_signal("mission_announcement", Loc.t("shop_short_wanted") % PAY_AND_SPRAY_WANTED_COST)
		return

	# Repair only (not wanted)
	if GameData.spend_cash(repair_cost):
		_repair_cooldown = 8.0
		player_car.repair_vehicle()
		_play_sfx(_wav_chime, 1.0)
		emit_signal("mission_announcement", Loc.t("shop_repaired") % repair_cost)
	else:
		_repair_cooldown = 4.0
		emit_signal("mission_announcement", Loc.t("shop_short_rep") % repair_cost)
