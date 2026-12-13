extends Node3D
class_name MissionManager

const Loc = preload("res://scripts/utils/Loc.gd")
const RacerAIScript = preload("res://scripts/ai/RacerAI.gd")

signal mission_state_changed(active: bool, title: String, detail: String, target_xz: Vector2)
signal mission_announcement(message: String)
signal race_setup_requested(race_def: Dictionary)
signal race_hud_updated(active: bool, info: Dictionary)
signal spontaneous_challenge_changed(available: bool, info: Dictionary)

const PAY_AND_SPRAY_WANTED_COST := 300
const MAX_AI_RACERS := 3
const COUNTDOWN_DURATION := 3.2

var player_car: CarPhysics
var player_character: Node3D = null
var wanted_sys: WantedSystem
var traffic_mgr: TrafficManager
var story_mgr: Node = null
var _beacons_suppressed_by_story: bool = false

# Active mission / race runtime state
var active_mission_id: String = ""
var active_mission_type: String = "" # "delivery", "sprint", "drift", "getaway", "race"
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

# Patch 6.27a AI Race runtime state
var active_race_def: Dictionary = {}
var active_race_is_legal: bool = false
var active_race_difficulty: int = 1 # 0 = Easy, 1 = Medium, 2 = Hard
var default_race_difficulty: int = 1
var active_race_laps: int = 1
var player_race_lap: int = 0
var _race_countdown: float = 0.0
var _last_countdown_num: int = 4
var _race_running: bool = false
var _race_elapsed: float = 0.0
var _race_active_rivals: int = 0
var _race_lock_notice_cd: float = 0.0
var _gps_preview_target: Vector2 = Vector2.INF

# Patch 6.28b: Spontaneous Highway Street Race Challenger (Night/Rain Free Roam)
var _active_race_is_spontaneous: bool = false
var _roam_active: bool = false
var _roam_diff: int = 1
var _roam_prize: int = 16000
var _roam_xp: int = 1000
var _roam_highway_z: float = -420.0
var _roam_dir_x: float = 1.0
var _roam_spawn_cd: float = 4.0
var _roam_spotted_announced: bool = false
var _spont_prompt_open: bool = false
var _spont_rng := RandomNumberGenerator.new()

var _mission_defs: Array[Dictionary] = []
var _race_defs: Array[Dictionary] = []
var _start_beacons: Array[MeshInstance3D] = []
var _race_beacons: Array[MeshInstance3D] = []
var _race_beacon_mats: Array[StandardMaterial3D] = []
var _active_beacon: MeshInstance3D
var _racer_pool: Array[RacerAIScript] = []
var _racer_scene_cache: Dictionary = {}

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


func setup(target_player: CarPhysics, target_wanted: WantedSystem, target_traffic: TrafficManager = null) -> void:
	player_car = target_player
	wanted_sys = target_wanted
	traffic_mgr = target_traffic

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
	_define_races()
	_spawn_mission_beacons()
	_spawn_race_beacons()
	_spawn_active_checkpoint_beacon()
	_spawn_hidden_crates()
	_spont_rng.seed = 62802 + int(Time.get_ticks_msec() % 9973)
	_build_racer_pool()
	_refresh_race_beacon_visuals()


func set_player_character(ch: Node3D) -> void:
	player_character = ch


func set_story_manager(mgr: Node) -> void:
	story_mgr = mgr


func _is_story_busy() -> bool:
	return story_mgr != null and story_mgr.has_method("has_active_story") and bool(story_mgr.call("has_active_story"))


func _is_player_on_foot() -> bool:
	return player_character != null and player_character.visible


func _get_active_player_pos() -> Vector3:
	if _is_player_on_foot():
		return player_character.global_position
	return player_car.global_position


func _exit_tree() -> void:
	_cleanup_race_state()
	if GameConfig.settings_changed.is_connected(_apply_audio_settings):
		GameConfig.settings_changed.disconnect(_apply_audio_settings)
	if GameData.language_changed.is_connected(_on_language_changed):
		GameData.language_changed.disconnect(_on_language_changed)
	_racer_scene_cache.clear()


func _on_language_changed(_new_lang: String) -> void:
	if active_mission_id != "" and active_mission_title_key != "":
		active_mission_title = Loc.t(active_mission_title_key)
	if _spont_prompt_open:
		var s_info: Dictionary = {
			"difficulty": _roam_diff,
			"diff_label": get_difficulty_label(_roam_diff),
			"prize": _roam_prize,
			"xp": _roam_xp
		}
		emit_signal("spontaneous_challenge_changed", true, s_info)


func _apply_audio_settings(cfg: Dictionary) -> void:
	_audio_enabled = bool(cfg.get("audio_enabled", true))
	_master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)
	_refresh_race_beacon_visuals()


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


func _create_racer_shadow_mat() -> StandardMaterial3D:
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


func _build_racer_pool() -> void:
	_racer_pool.clear()
	_racer_scene_cache.clear()
	var shared_shadow: StandardMaterial3D = _create_racer_shadow_mat()

	# Patch 6.30a: Feature 2010 Ford F-150 SVT Raptor in AI Racer lineup (Lotus Evora S remains player-exclusive)
	var car_ids: Array[String] = [
		"ford_f150_raptor_2010",
		"mitsubishi_galant_1993",
		"ford_f150_2015"
	]
	var accent_cols: Array[Color] = [
		Color(1.0, 0.34, 0.12),
		Color(0.14, 0.92, 0.88),
		Color(0.96, 0.22, 0.86)
	]

	for i in range(MAX_AI_RACERS):
		var cid: String = car_ids[i % car_ids.size()]
		var c_spec: Dictionary = CarDatabase.get_car_by_id(cid)
		var mpath: String = str(c_spec.get("custom_model_path", ""))
		var packed: PackedScene = null
		if mpath != "":
			if _racer_scene_cache.has(mpath):
				packed = _racer_scene_cache[mpath] as PackedScene
			elif ResourceLoader.exists(mpath):
				var res: Resource = ResourceLoader.load(mpath)
				if res is PackedScene:
					packed = res as PackedScene
					_racer_scene_cache[mpath] = packed

		var racer: RacerAIScript = RacerAIScript.new()
		racer.name = "RacerAI_%d" % i
		add_child(racer)
		racer.setup(player_car, c_spec, shared_shadow, i, accent_cols[i % accent_cols.size()], packed)
		_racer_pool.append(racer)


func _define_missions() -> void:
	# Original 6 Pusat Bandar Missions
	var pts_express: Array[Vector2] = [Vector2(160.0, 0.0), Vector2(285.0, -240.0)]
	var pts_coastal: Array[Vector2] = [Vector2(416.0, 416.0), Vector2(416.0, 0.0), Vector2(416.0, -416.0), Vector2(160.0, -416.0)]
	var pts_drift: Array[Vector2] = [Vector2(285.0, -285.0)]
	var pts_getaway: Array[Vector2] = [Vector2(-160.0, 0.0)]
	var pts_touge: Array[Vector2] = [Vector2(-320.0, -180.0), Vector2(-320.0, -335.0), Vector2(-165.0, -420.0)]
	var pts_courier: Array[Vector2] = [Vector2(-160.0, 412.0), Vector2(-160.0, 160.0), Vector2(0.0, 95.0)]

	# Patch 6.22: 6 Long-Distance & Cross-Zone Missions across 8 km x 2 km (16 Zones)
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


func _define_races() -> void:
	# 1. Official Drag 400m (Zone S5 Airstrip, 1v1, 24h)
	var drag_pts: Array[Vector2] = [
		Vector2(1015.0, -210.0),
		Vector2(1225.0, -210.0)
	]
	var drag_rivals: Array[Vector2] = [Vector2(815.0, -216.0)]
	var drag_prizes: Array[int] = [4500, 8500, 15000]
	var drag_xps: Array[int] = [300, 550, 950]

	# 2. Official Circuit 2 Laps (Zone S8 Drift Park Oval, 3 AI, 24h)
	var s8_pts: Array[Vector2] = [
		Vector2(4170.0, -118.0),
		Vector2(4225.0, -212.0),
		Vector2(4170.0, -306.0),
		Vector2(3710.0, -306.0),
		Vector2(3655.0, -212.0),
		Vector2(3835.0, -118.0)
	]
	var s8_rivals: Array[Vector2] = [
		Vector2(3830.0, -124.0),
		Vector2(3842.0, -112.0),
		Vector2(3842.0, -124.0)
	]
	var s8_prizes: Array[int] = [7000, 13500, 24000]
	var s8_xps: Array[int] = [450, 800, 1400]

	# 3. Illegal Street Circuit (Zone S3 West Port, 2 AI, Night/Rain)
	var s3_pts: Array[Vector2] = [
		Vector2(-1420.0, 180.0),
		Vector2(-1420.0, -180.0),
		Vector2(-1420.0, -420.0),
		Vector2(-620.0, -420.0),
		Vector2(-620.0, 180.0),
		Vector2(-960.0, 180.0)
	]
	var s3_rivals: Array[Vector2] = [
		Vector2(-975.0, 176.0),
		Vector2(-988.0, 180.0)
	]
	var s3_prizes: Array[int] = [11000, 20000, 35000]
	var s3_xps: Array[int] = [650, 1150, 2000]

	# 4. Illegal Touge 2 Mountain Showdown (Zone N8 36m Summit, 1v1, Night/Rain)
	var n8_pts: Array[Vector2] = [
		Vector2(3776.0, -1055.0),
		Vector2(3780.0, -1286.0),
		Vector2(4115.0, -1290.0),
		Vector2(4145.0, -1264.0),
		Vector2(4252.0, -1165.0),
		Vector2(4255.0, -1005.0)
	]
	var n8_rivals: Array[Vector2] = [Vector2(3548.0, -1058.0)]
	var n8_prizes: Array[int] = [12500, 23000, 40000]
	var n8_xps: Array[int] = [750, 1300, 2300]

	# 5. Illegal East Highway 2.8 KM Sprint (Zone S4 -> S6, 2 AI, Night/Rain)
	var hw_pts: Array[Vector2] = [
		Vector2(160.0, -420.0),
		Vector2(820.0, -420.0),
		Vector2(1500.0, -420.0),
		Vector2(2420.0, -420.0)
	]
	var hw_rivals: Array[Vector2] = [
		Vector2(-375.0, -425.0),
		Vector2(-362.0, -420.0)
	]
	var hw_prizes: Array[int] = [15000, 28000, 50000]
	var hw_xps: Array[int] = [900, 1600, 3000]

	_race_defs = [
		{
			"id": "race_s5_drag",
			"type": "race",
			"title_key": "race_s5_drag",
			"is_legal": true,
			"is_drag": true,
			"start": Vector2(808.0, -182.0),
			"player_grid": Vector2(815.0, -204.0),
			"rival_grids": drag_rivals,
			"points": drag_pts,
			"laps": 1,
			"time": 48.0,
			"prizes": drag_prizes,
			"xps": drag_xps,
			"excl_center": Vector2(1020.0, -210.0),
			"excl_radius": 320.0,
			"color": Color(0.10, 0.92, 0.98)
		},
		{
			"id": "race_s8_circuit",
			"type": "race",
			"title_key": "race_s8_circuit",
			"is_legal": true,
			"is_drag": false,
			"start": Vector2(3850.0, -118.0),
			"player_grid": Vector2(3830.0, -112.0),
			"rival_grids": s8_rivals,
			"points": s8_pts,
			"laps": 2,
			"time": 175.0,
			"prizes": s8_prizes,
			"xps": s8_xps,
			"excl_center": Vector2(3940.0, -212.0),
			"excl_radius": 440.0,
			"color": Color(0.14, 0.96, 0.62)
		},
		{
			"id": "race_s3_port",
			"type": "race",
			"title_key": "race_s3_port",
			"is_legal": false,
			"is_drag": false,
			"start": Vector2(-960.0, 180.0),
			"player_grid": Vector2(-975.0, 184.0),
			"rival_grids": s3_rivals,
			"points": s3_pts,
			"laps": 1,
			"time": 155.0,
			"prizes": s3_prizes,
			"xps": s3_xps,
			"excl_center": Vector2.ZERO,
			"excl_radius": 0.0,
			"color": Color(0.98, 0.18, 0.42)
		},
		{
			"id": "race_n8_touge2",
			"type": "race",
			"title_key": "race_n8_touge2",
			"is_legal": false,
			"is_drag": false,
			"start": Vector2(3545.0, -1055.0),
			"player_grid": Vector2(3548.0, -1052.0),
			"rival_grids": n8_rivals,
			"points": n8_pts,
			"laps": 1,
			"time": 145.0,
			"prizes": n8_prizes,
			"xps": n8_xps,
			"excl_center": Vector2.ZERO,
			"excl_radius": 0.0,
			"color": Color(0.86, 0.16, 0.98)
		},
		{
			"id": "race_highway_east",
			"type": "race",
			"title_key": "race_highway_east",
			"is_legal": false,
			"is_drag": false,
			"start": Vector2(-380.0, -420.0),
			"player_grid": Vector2(-375.0, -415.0),
			"rival_grids": hw_rivals,
			"points": hw_pts,
			"laps": 1,
			"time": 145.0,
			"prizes": hw_prizes,
			"xps": hw_xps,
			"excl_center": Vector2.ZERO,
			"excl_radius": 0.0,
			"color": Color(1.0, 0.16, 0.28)
		}
	]


static func is_illegal_race_weather_open() -> bool:
	var w_mode: int = GameConfig.get_weather_mode()
	return (
		w_mode == GameConfig.WeatherMode.MALAM
		or w_mode == GameConfig.WeatherMode.TENGAH_MALAM
		or w_mode == GameConfig.WeatherMode.HUJAN_RENYAI
		or w_mode == GameConfig.WeatherMode.HUJAN_LEBAT
	)


static func get_difficulty_label(diff: int) -> String:
	if diff == 0:
		return Loc.t("diff_easy")
	if diff == 2:
		return Loc.t("diff_hard")
	return Loc.t("diff_med")


func _get_weather_reward_mult() -> float:
	var w_mode: int = GameConfig.get_weather_mode()
	if w_mode == GameConfig.WeatherMode.HUJAN_RENYAI or w_mode == GameConfig.WeatherMode.HUJAN_LEBAT:
		return 1.35
	if w_mode == GameConfig.WeatherMode.MALAM or w_mode == GameConfig.WeatherMode.TENGAH_MALAM or w_mode == GameConfig.WeatherMode.KABUS_TEBAL:
		return 1.20
	return 1.0


func _is_rain_weather() -> bool:
	var w_mode: int = GameConfig.get_weather_mode()
	return w_mode == GameConfig.WeatherMode.HUJAN_RENYAI or w_mode == GameConfig.WeatherMode.HUJAN_LEBAT


func _is_night_weather() -> bool:
	var w_mode: int = GameConfig.get_weather_mode()
	return (
		w_mode == GameConfig.WeatherMode.MALAM
		or w_mode == GameConfig.WeatherMode.TENGAH_MALAM
		or w_mode == GameConfig.WeatherMode.KABUS_TEBAL
	)


# Patch 6.42b: Unified 11-Vehicle Perk Evaluator for Missions, Official/Illegal Races & Spontaneous Challenges
func _get_active_vehicle_perk_bonus(context: String, event_id: String, is_legal_race: bool, is_spont: bool) -> Dictionary:
	var perk: Dictionary = CarDatabase.get_car_perk_info(GameData.selected_car_id)
	var p_type: String = str(perk.get("type", "balanced"))
	var p_bonus: float = float(perk.get("bonus", 0.0))
	var p_tag: String = str(perk.get("short_tag", ""))
	if p_bonus <= 0.001 or p_type == "balanced":
		var none_res: Dictionary = {"bonus": 0.0, "tag": ""}
		return none_res

	var active: bool = false
	var id_low: String = event_id.to_lower()
	var is_touge: bool = ("touge" in id_low) or (id_low == "trans_island_cargo")

	if p_type == "cargo":
		active = (context == "delivery")
	elif p_type == "illegal_night":
		if context == "race":
			active = (not is_legal_race) or is_spont or _is_night_weather()
		elif context == "sprint" or context == "drift":
			active = _is_night_weather()
	elif p_type == "street_spont":
		if context == "race":
			active = is_spont or (not is_legal_race)
		elif context == "sprint":
			active = true
	elif p_type == "rain_touge":
		if context == "race" or context == "sprint" or context == "delivery":
			active = _is_rain_weather() or is_touge
	elif p_type == "all_races":
		active = (context == "race" or context == "sprint")

	if active:
		var ok_res: Dictionary = {"bonus": p_bonus, "tag": p_tag}
		return ok_res
	var zero_res: Dictionary = {"bonus": 0.0, "tag": ""}
	return zero_res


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


func _spawn_race_beacons() -> void:
	_race_beacons.clear()
	_race_beacon_mats.clear()
	for r: Dictionary in _race_defs:
		var st: Vector2 = r["start"]
		var col: Color = r["color"]
		var mi: MeshInstance3D = _make_beacon_cylinder(5.2, 11.5, col)
		mi.position = Vector3(st.x, 5.75, st.y)
		add_child(mi)
		_race_beacons.append(mi)
		_race_beacon_mats.append(mi.material_override as StandardMaterial3D)


func _refresh_race_beacon_visuals() -> void:
	var illegal_open: bool = is_illegal_race_weather_open()
	for i in range(_race_defs.size()):
		if i >= _race_beacon_mats.size():
			break
		var r: Dictionary = _race_defs[i]
		var mat: StandardMaterial3D = _race_beacon_mats[i]
		if mat == null:
			continue
		var col: Color = r["color"]
		var is_leg: bool = bool(r["is_legal"])
		var alpha_v: float = 0.48 if (is_leg or illegal_open) else 0.16
		mat.albedo_color = Color(col.r, col.g, col.b, alpha_v)


func _spawn_active_checkpoint_beacon() -> void:
	# Tall vertical column (58m) so checkpoints tower clearly even on 36m Touge 2 Summit
	_active_beacon = _make_beacon_cylinder(6.4, 58.0, Color(0.99, 0.84, 0.16))
	_active_beacon.visible = false
	add_child(_active_beacon)


func _get_all_crate_coords() -> Array[Vector3]:
	var out: Array[Vector3] = [
		# Original 20 Pusat Bandar & Touge 1 Crates (crate_00..crate_19 - kept identical for save compatibility)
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
		Vector3(-3090.0, 13.2, -210.0),
		Vector3(-3260.0, 2.3, 300.0),
		Vector3(-1925.0, 1.1, -220.0),
		Vector3(-1180.0, 1.1, -295.0),
		Vector3(-790.0, 1.1, 240.0),
		Vector3(-2940.0, 15.2, -1115.0),
		Vector3(-2235.0, 15.2, -1185.0),
		Vector3(-1920.0, 1.1, -660.0),
		Vector3(-920.0, 1.1, -1190.0),
		Vector3(230.0, 1.2, -650.0),
		Vector3(1020.0, 1.1, -210.0),
		Vector3(1020.0, 1.1, 300.0),
		Vector3(1990.0, 1.1, 180.0),
		Vector3(1000.0, 1.1, -715.0),
		Vector3(1960.0, 7.6, -1185.0),
		Vector3(2950.0, 11.2, -690.0),
		Vector3(4120.0, 37.2, -1290.0),
		Vector3(2920.0, 1.1, 355.0),
		Vector3(3940.0, 1.1, -290.0),
		Vector3(3950.0, 1.1, 220.0)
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
			"title": Loc.t(str(m["title_key"])),
			"is_race": false,
			"is_legal": false
		})
	for r: Dictionary in _race_defs:
		out.append({
			"pos": r["start"],
			"color": r["color"],
			"title": Loc.t(str(r["title_key"])),
			"is_race": true,
			"is_legal": bool(r["is_legal"])
		})
	return out


func get_all_mission_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var illegal_open: bool = is_illegal_race_weather_open()
	for r: Dictionary in _race_defs:
		var rivals_arr: Array = r["rival_grids"]
		var is_leg: bool = bool(r["is_legal"])
		out.append({
			"id": str(r["id"]),
			"type": "race",
			"title_key": str(r["title_key"]),
			"title": Loc.t(str(r["title_key"])),
			"is_race": true,
			"is_legal": is_leg,
			"weather_open": true if is_leg else illegal_open,
			"start": r["start"],
			"color": r["color"],
			"rivals_count": rivals_arr.size(),
			"laps": int(r["laps"]),
			"prizes": r["prizes"],
			"xps": r["xps"]
		})
	for m: Dictionary in _mission_defs:
		var single_prize: Array[int] = [int(m["cash"])]
		var single_xp: Array[int] = [int(m["xp"])]
		out.append({
			"id": str(m["id"]),
			"type": str(m["type"]),
			"title_key": str(m["title_key"]),
			"title": Loc.t(str(m["title_key"])),
			"is_race": false,
			"is_legal": false,
			"weather_open": true,
			"start": m["start"],
			"color": m["color"],
			"rivals_count": 0,
			"laps": 1,
			"prizes": single_prize,
			"xps": single_xp
		})
	return out


func get_race_def_by_id(race_id: String) -> Dictionary:
	for r: Dictionary in _race_defs:
		if str(r["id"]) == race_id:
			return r
	var empty_d: Dictionary = {}
	return empty_d


func get_remaining_crate_xz() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for cid_var: Variant in _crate_positions.keys():
		var cid: String = str(cid_var)
		var p3: Vector3 = _crate_positions[cid]
		out.append(Vector2(p3.x, p3.z))
	return out


func get_active_racer_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for r: RacerAIScript in _racer_pool:
		if r.is_active:
			out.append(Vector2(r.global_position.x, r.global_position.z))
	return out


func is_race_active() -> bool:
	if active_mission_id != "" and active_mission_type == "race":
		return true
	return story_mgr != null and story_mgr.has_method("is_story_race_active") and bool(story_mgr.call("is_story_race_active"))


func set_gps_preview(target_xz: Vector2) -> void:
	_gps_preview_target = target_xz


func clear_gps_preview() -> void:
	_gps_preview_target = Vector2.INF


func start_mission_by_id(mission_id: String) -> bool:
	if active_mission_id != "" or _is_story_busy() or player_car == null:
		return false
	for m: Dictionary in _mission_defs:
		if str(m["id"]) == mission_id:
			_begin_mission(m)
			return true
	return false


func can_enter_race(race_def: Dictionary, announce_reason: bool = true) -> bool:
	if race_def.is_empty():
		return false
	var is_leg: bool = bool(race_def.get("is_legal", false))
	if is_leg:
		if wanted_sys != null and wanted_sys.wanted_level > 0 and not GameData.cheat_never_wanted:
			if announce_reason:
				emit_signal("mission_announcement", Loc.t("race_locked_wanted"))
			return false
	else:
		if not is_illegal_race_weather_open():
			if announce_reason:
				emit_signal("mission_announcement", Loc.t("race_locked_weather"))
			return false
	return true


func start_race_by_id(race_id: String, difficulty: int = -1) -> bool:
	if active_mission_id != "" or _is_story_busy() or player_car == null:
		return false
	var r_def: Dictionary = get_race_def_by_id(race_id)
	if r_def.is_empty():
		return false
	if not can_enter_race(r_def, true):
		return false
	var chosen_diff: int = default_race_difficulty if difficulty < 0 else clampi(difficulty, 0, 2)
	_begin_race(r_def, chosen_diff)
	return true


func request_race_entry(race_def: Dictionary) -> void:
	if active_mission_id != "" or _is_story_busy() or race_def.is_empty():
		return
	if not can_enter_race(race_def, true):
		_race_lock_notice_cd = 4.0
		return
	# If Patch 6.27b UI modal is connected, let player pick Easy / Medium / Hard;
	# otherwise (Patch 6.27a standalone) launch directly at default Medium difficulty.
	if race_setup_requested.get_connections().size() > 0:
		_start_cooldown = 3.0
		emit_signal("race_setup_requested", race_def)
	else:
		_begin_race(race_def, default_race_difficulty)


func start_nearest_mission() -> void:
	if active_mission_id != "" or _is_story_busy() or player_car == null:
		return
	var p2 := Vector2(player_car.global_position.x, player_car.global_position.z)
	var best_is_race: bool = false
	var best_idx: int = 0
	var best_d: float = 99999999.0

	for i in range(_mission_defs.size()):
		var st: Vector2 = _mission_defs[i]["start"]
		var d: float = p2.distance_to(st)
		if d < best_d:
			best_d = d
			best_idx = i
			best_is_race = false

	for i in range(_race_defs.size()):
		var r_def: Dictionary = _race_defs[i]
		if not can_enter_race(r_def, false):
			continue
		var st: Vector2 = r_def["start"]
		var d: float = p2.distance_to(st)
		if d < best_d:
			best_d = d
			best_idx = i
			best_is_race = true

	if best_is_race:
		request_race_entry(_race_defs[best_idx])
	else:
		_begin_mission(_mission_defs[best_idx])


func cancel_active_mission() -> void:
	if active_mission_id == "":
		return
	_cleanup_race_state()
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
	for rb: MeshInstance3D in _race_beacons:
		rb.visible = vis


func _cleanup_race_state() -> void:
	_race_running = false
	_race_countdown = 0.0
	_race_active_rivals = 0
	active_race_def = {}
	active_race_is_legal = false
	_active_race_is_spontaneous = false
	_roam_active = false
	_roam_spotted_announced = false
	if _spont_prompt_open:
		_spont_prompt_open = false
		var empty_sp: Dictionary = {}
		emit_signal("spontaneous_challenge_changed", false, empty_sp)
	if player_car != null:
		player_car.set_race_launch_lock(false)
	if wanted_sys != null:
		wanted_sys.set_legal_race_mode(false)
	if traffic_mgr != null:
		traffic_mgr.clear_race_exclusion_zone()
	for r: RacerAIScript in _racer_pool:
		r.deactivate()
	var empty_info: Dictionary = {}
	emit_signal("race_hud_updated", false, empty_info)


func _begin_mission(def: Dictionary) -> void:
	_cleanup_race_state()
	_gps_preview_target = Vector2.INF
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


func _begin_race(r_def: Dictionary, difficulty: int) -> void:
	_cleanup_race_state()
	_gps_preview_target = Vector2.INF

	active_race_def = r_def
	active_mission_id = str(r_def["id"])
	active_mission_type = "race"
	active_mission_title_key = str(r_def["title_key"])
	active_mission_title = Loc.t(active_mission_title_key)
	active_race_is_legal = bool(r_def["is_legal"])
	active_race_difficulty = clampi(difficulty, 0, 2)
	active_race_laps = maxi(int(r_def.get("laps", 1)), 1)
	player_race_lap = 0
	checkpoint_idx = 0
	mission_timer = float(r_def["time"])
	_race_countdown = COUNTDOWN_DURATION
	_last_countdown_num = 4
	_race_running = false
	_race_elapsed = 0.0
	_mission_start_hp = player_car.vehicle_health if player_car != null else 100.0

	var prizes: Array = r_def["prizes"]
	var xps: Array = r_def["xps"]
	active_reward_cash = int(prizes[mini(active_race_difficulty, prizes.size() - 1)])
	active_reward_xp = int(xps[mini(active_race_difficulty, xps.size() - 1)])

	mission_checkpoints.clear()
	var pts: Array = r_def["points"]
	for pt: Variant in pts:
		mission_checkpoints.append(pt as Vector2)

	# Official Race: disable police & clear civilian track traffic
	if active_race_is_legal:
		if wanted_sys != null:
			wanted_sys.set_legal_race_mode(true)
		var excl_rad: float = float(r_def.get("excl_radius", 0.0))
		if traffic_mgr != null and excl_rad > 10.0:
			traffic_mgr.set_race_exclusion_zone(r_def["excl_center"], excl_rad)

	# Compute starting yaw facing first checkpoint
	var p_grid: Vector2 = r_def["player_grid"]
	var cp0: Vector2 = mission_checkpoints[0]
	var to_cp0: Vector2 = (cp0 - p_grid).normalized()
	var start_yaw: float = atan2(-to_cp0.x, -to_cp0.y)

	# Place player on grid & engage countdown launch lock
	if player_car != null:
		player_car.place_on_race_grid(Vector3(p_grid.x, 0.36, p_grid.y), start_yaw)
		player_car.set_race_launch_lock(true)

	# Activate AI rivals on grid slots
	var rival_grids: Array = r_def["rival_grids"]
	var is_drag: bool = bool(r_def.get("is_drag", false))
	_race_active_rivals = mini(rival_grids.size(), _racer_pool.size())
	var lane_offsets: Array[float] = [-3.6, 3.6, -1.8]
	for i in range(_race_active_rivals):
		var rg: Vector2 = rival_grids[i] as Vector2
		var lane_off: float = -6.0 if is_drag else lane_offsets[i % lane_offsets.size()]
		_racer_pool[i].activate_for_race(
			Vector3(rg.x, 0.05, rg.y),
			start_yaw,
			mission_checkpoints,
			active_race_laps,
			active_race_difficulty,
			lane_off,
			is_drag
		)

	_set_start_beacons_visible(false)
	_active_beacon.position = Vector3(cp0.x, 28.0, cp0.y)
	_active_beacon.visible = true

	var diff_lbl: String = get_difficulty_label(active_race_difficulty)
	var start_key: String = "race_start_legal" if active_race_is_legal else "race_start_illegal"
	emit_signal("mission_announcement", Loc.t(start_key) % [diff_lbl, active_mission_title])
	emit_signal("mission_state_changed", true, active_mission_title, Loc.t("race_detail_countdown") % [3, 1, _race_active_rivals + 1], cp0)


func _compute_player_race_position() -> int:
	if player_car == null or mission_checkpoints.is_empty():
		return 1
	var wp_cnt: int = mission_checkpoints.size()
	var cur_cp: Vector2 = mission_checkpoints[clampi(checkpoint_idx, 0, wp_cnt - 1)]
	var p_xz := Vector2(player_car.global_position.x, player_car.global_position.z)
	var player_prog: float = float(player_race_lap * wp_cnt + checkpoint_idx) * 10000.0 - p_xz.distance_to(cur_cp)

	var pos: int = 1
	for i in range(_race_active_rivals):
		var r: RacerAIScript = _racer_pool[i]
		if not r.is_active:
			continue
		if r.get_race_progress() > player_prog:
			pos += 1
	return pos


func _finish_active_race() -> void:
	# Count how many rivals already crossed the finish line ahead of player
	var final_pos: int = 1
	for i in range(_race_active_rivals):
		var r: RacerAIScript = _racer_pool[i]
		if r.is_active and r.finished:
			final_pos += 1

	var total_racers: int = _race_active_rivals + 1
	var is_1v1: bool = (_race_active_rivals <= 1)
	var race_id: String = active_mission_id
	var title: String = active_mission_title
	var diff_lbl: String = get_difficulty_label(active_race_difficulty)
	var base_cash: int = active_reward_cash
	var base_xp: int = active_reward_xp
	var start_hp: float = _mission_start_hp
	var was_legal: bool = active_race_is_legal
	var was_spont: bool = _active_race_is_spontaneous

	_cleanup_race_state()
	active_mission_id = ""
	active_mission_type = ""
	active_mission_title_key = ""
	_active_beacon.visible = false
	_set_start_beacons_visible(true)
	_start_cooldown = 5.0
	emit_signal("mission_state_changed", false, "", "", Vector2.INF)

	# Calculate podium payout ratio
	var prize_ratio: float = 0.0
	if final_pos == 1:
		prize_ratio = 1.0
	elif not is_1v1 and final_pos == 2:
		prize_ratio = 0.40
	elif not is_1v1 and final_pos == 3:
		prize_ratio = 0.15

	if was_spont:
		_roam_spawn_cd = 12.0

	if prize_ratio <= 0.0:
		_play_sfx(_wav_chime, 0.72)
		if was_spont:
			emit_signal("mission_announcement", Loc.t("spont_loss"))
		elif is_1v1:
			emit_signal("mission_announcement", Loc.t("race_1v1_loss"))
		else:
			emit_signal("mission_announcement", Loc.t("race_finish_loss") % [final_pos, total_racers])
		return

	# Wet track (+25%), Clean Drive (+15%), Vehicle Perk & Passive Level Bonus (+0%..+25%)
	var bonus_tags: Array[String] = []
	var bonus_mult: float = 1.0
	if _is_rain_weather():
		bonus_mult += 0.25
		bonus_tags.append(Loc.t("race_bonus_wet"))

	if player_car != null:
		var hp_lost: float = maxf(0.0, start_hp - player_car.vehicle_health)
		if hp_lost < 10.0:
			bonus_mult += 0.15
			bonus_tags.append(Loc.t("race_bonus_clean"))

	var perk_res: Dictionary = _get_active_vehicle_perk_bonus("race", race_id, was_legal, was_spont)
	var perk_add: float = float(perk_res.get("bonus", 0.0))
	var perk_tag: String = str(perk_res.get("tag", ""))
	if perk_add > 0.001:
		bonus_mult += perk_add
		if perk_tag != "":
			bonus_tags.append(perk_tag)

	var cur_lvl: int = GameData.get_level()
	var lvl_pct: int = GameData.get_level_cash_bonus_pct()
	if lvl_pct > 0:
		bonus_mult += float(lvl_pct) * 0.01
		bonus_tags.append(Loc.t("bonus_level_tag") % [cur_lvl, lvl_pct])

	var final_cash: int = int(round(float(base_cash) * prize_ratio * bonus_mult))
	var final_xp: int = int(round(float(base_xp) * prize_ratio))
	GameData.record_mission_complete(final_cash, final_xp)
	_play_sfx(_wav_fanfare, 1.22 if final_pos == 1 else 1.02)

	var tag_suffix: String = ""
	if not bonus_tags.is_empty():
		tag_suffix = " [" + ", ".join(bonus_tags) + "]"

	if final_pos == 1:
		if was_spont:
			emit_signal("mission_announcement", Loc.t("spont_win") % [diff_lbl, final_cash, tag_suffix])
		else:
			emit_signal("mission_announcement", Loc.t("race_win_1st") % [title, diff_lbl, final_cash, tag_suffix])
	else:
		emit_signal("mission_announcement", Loc.t("race_finish_podium") % [final_pos, title, diff_lbl, final_cash, tag_suffix])


func _complete_active_mission() -> void:
	var m_id: String = active_mission_id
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
	var perk_res: Dictionary = _get_active_vehicle_perk_bonus(m_type, m_id, false, false)
	var perk_add: float = float(perk_res.get("bonus", 0.0))
	var perk_tag: String = str(perk_res.get("tag", ""))
	if perk_add > 0.001 and perk_tag != "":
		bonus_tags.append(perk_tag)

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

	var cur_lvl: int = GameData.get_level()
	var lvl_pct: int = GameData.get_level_cash_bonus_pct()
	if lvl_pct > 0:
		bonus_tags.append(Loc.t("bonus_level_tag") % [cur_lvl, lvl_pct])

	var veh_mult: float = 1.0 + perk_add
	var total_mult: float = (veh_mult * w_mult) + (0.30 if safe_cargo else 0.0) + (float(lvl_pct) * 0.01)
	var final_cash: int = int(round(float(base_cash) * total_mult))

	GameData.record_mission_complete(final_cash, r_xp)
	_play_sfx(_wav_fanfare, 1.15)
	emit_signal("mission_state_changed", false, "", "", Vector2.INF)

	var tag_suffix: String = ""
	if not bonus_tags.is_empty():
		tag_suffix = " [" + ", ".join(bonus_tags) + "]"
	emit_signal("mission_announcement", Loc.t("mis_complete") % [title, final_cash, tag_suffix])


func _fail_active_mission(reason: String) -> void:
	_cleanup_race_state()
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


func _update_active_race(delta: float, p2: Vector2) -> void:
	var total_racers: int = _race_active_rivals + 1

	# Phase A: Starting Grid Countdown (3 - 2 - 1 - GO!)
	if not _race_running:
		_race_countdown -= delta
		var cur_num: int = int(ceil(_race_countdown))
		if cur_num < _last_countdown_num and cur_num >= 1 and cur_num <= 3:
			_last_countdown_num = cur_num
			_play_sfx(_wav_chime, 0.85)
			if cur_num == 3:
				emit_signal("mission_announcement", Loc.t("race_countdown_3"))
			elif cur_num == 2:
				emit_signal("mission_announcement", Loc.t("race_countdown_2"))
			else:
				emit_signal("mission_announcement", Loc.t("race_countdown_1"))

		var cp0: Vector2 = mission_checkpoints[0]
		var cd_disp: int = clampi(cur_num, 1, 3)
		emit_signal("mission_state_changed", true, active_mission_title, Loc.t("race_detail_countdown") % [cd_disp, 1, total_racers], cp0)
		var cd_info: Dictionary = {
			"pos": 1,
			"total": total_racers,
			"lap": 1,
			"total_laps": active_race_laps,
			"countdown": cd_disp,
			"is_legal": active_race_is_legal,
			"difficulty": active_race_difficulty
		}
		emit_signal("race_hud_updated", true, cd_info)

		if _race_countdown <= 0.0:
			_race_running = true
			if player_car != null:
				player_car.set_race_launch_lock(false)
			for i in range(_race_active_rivals):
				_racer_pool[i].set_launch_locked(false)
			_play_sfx(_wav_fanfare, 1.18)
			emit_signal("mission_announcement", Loc.t("race_countdown_go"))
		return

	# Phase B: Active Racing
	_race_elapsed += delta
	mission_timer -= delta
	if mission_timer <= 0.0:
		_fail_active_mission(Loc.t("mis_fail_timeout"))
		return

	var cp: Vector2 = mission_checkpoints[checkpoint_idx]
	var cp_radius: float = 16.0
	if p2.distance_to(cp) < cp_radius:
		checkpoint_idx += 1
		if checkpoint_idx >= mission_checkpoints.size():
			player_race_lap += 1
			if player_race_lap >= active_race_laps:
				_finish_active_race()
				return
			checkpoint_idx = 0
			_play_sfx(_wav_fanfare, 1.08)
			if player_race_lap == active_race_laps - 1:
				emit_signal("mission_announcement", Loc.t("race_final_lap"))
			else:
				emit_signal("mission_announcement", Loc.t("race_lap_complete") % [player_race_lap, active_race_laps])
		else:
			_play_sfx(_wav_chime, 1.12)
		var next_cp: Vector2 = mission_checkpoints[checkpoint_idx]
		_active_beacon.position = Vector3(next_cp.x, 28.0, next_cp.y)

	var cur_cp: Vector2 = mission_checkpoints[checkpoint_idx]
	var live_pos: int = _compute_player_race_position()
	var dist_cp: int = int(p2.distance_to(cur_cp))

	var detail_str: String = ""
	if active_race_laps > 1:
		detail_str = Loc.t("race_detail_lap") % [
			live_pos, total_racers, player_race_lap + 1, active_race_laps,
			checkpoint_idx + 1, mission_checkpoints.size(), dist_cp
		]
	else:
		detail_str = Loc.t("race_detail_sprint") % [
			live_pos, total_racers, checkpoint_idx + 1, mission_checkpoints.size(), dist_cp, mission_timer
		]

	emit_signal("mission_state_changed", true, active_mission_title, detail_str, cur_cp)
	var hud_info: Dictionary = {
		"pos": live_pos,
		"total": total_racers,
		"lap": player_race_lap + 1,
		"total_laps": active_race_laps,
		"countdown": 0,
		"is_legal": active_race_is_legal,
		"difficulty": active_race_difficulty
	}
	emit_signal("race_hud_updated", true, hud_info)


func _process(delta: float) -> void:
	if player_car == null:
		return

	_spin_t += delta
	_repair_cooldown = maxf(0.0, _repair_cooldown - delta)
	_start_cooldown = maxf(0.0, _start_cooldown - delta)
	_race_lock_notice_cd = maxf(0.0, _race_lock_notice_cd - delta)

	var on_foot_now: bool = _is_player_on_foot()
	var p3: Vector3 = _get_active_player_pos()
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
	if not on_foot_now and _repair_cooldown <= 0.0 and not is_race_active():
		for st: Vector2 in WorldMapData.get_repair_stations():
			if p2.distance_to(st) < 7.5 and player_car.speed_kmh < 35.0:
				_trigger_repair_station()
				break

	# 3. Check Mission & AI Race Start Beacons (when no mission/race/story active)
	if active_mission_id == "":
		if _is_story_busy():
			if not _beacons_suppressed_by_story:
				_beacons_suppressed_by_story = true
				_set_start_beacons_visible(false)
				_clear_roaming_challenger()
			return
		elif _beacons_suppressed_by_story:
			_beacons_suppressed_by_story = false
			_set_start_beacons_visible(true)
		if on_foot_now:
			return
		if _start_cooldown <= 0.0:
			var started_any: bool = false
			for r: Dictionary in _race_defs:
				var rst: Vector2 = r["start"]
				if p2.distance_to(rst) < 7.0:
					if can_enter_race(r, false):
						request_race_entry(r)
						started_any = true
					elif _race_lock_notice_cd <= 0.0:
						can_enter_race(r, true)
						_race_lock_notice_cd = 4.0
					break

			if not started_any:
				for m: Dictionary in _mission_defs:
					var st: Vector2 = m["start"]
					if p2.distance_to(st) < 6.5:
						_begin_mission(m)
						break
		if active_mission_id == "":
			_update_spontaneous_challenger(delta, p2)
		return

	# 4. Update Active AI Race
	if active_mission_type == "race":
		_update_active_race(delta, p2)
		return

	# 5. Update Active Standard Mission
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


# ==============================================================================
# PATCH 6.28b — SPONTANEOUS HIGHWAY STREET RACE CHALLENGER (FREE ROAM NIGHT/RAIN)
# ==============================================================================
func _clear_roaming_challenger() -> void:
	if _roam_active and _racer_pool.size() > 0:
		var r: RacerAIScript = _racer_pool[0]
		if r.is_active and r.is_roaming_challenger:
			r.deactivate()
	_roam_active = false
	_roam_spotted_announced = false
	if _spont_prompt_open:
		_spont_prompt_open = false
		var empty_info: Dictionary = {}
		emit_signal("spontaneous_challenge_changed", false, empty_info)


func _build_spontaneous_highway_route(start_x: float, highway_z: float, dir_x: float) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var step_len: float = 450.0
	var cur_x: float = start_x
	var cur_z: float = highway_z
	var cur_dir: float = 1.0 if dir_x >= 0.0 else -1.0

	# Check if 1800m fits straight on the current expressway
	var end_x: float = cur_x + cur_dir * 1820.0
	if end_x >= -3380.0 and end_x <= 4380.0:
		for k in range(1, 5):
			pts.append(Vector2(cur_x + cur_dir * step_len * float(k), cur_z))
		return pts

	# Otherwise follow highway to the island end expressway, turn onto a parallel highway & finish!
	var edge_x: float = 4420.0 if cur_dir > 0.0 else -3420.0
	var next_z: float = -420.0 if cur_z > 0.0 else (-960.0 if cur_z > -700.0 else -420.0)
	var dist_to_edge: float = absf(edge_x - cur_x)
	if dist_to_edge > 520.0:
		pts.append(Vector2(cur_x + cur_dir * (dist_to_edge * 0.5), cur_z))
	pts.append(Vector2(edge_x, cur_z))
	pts.append(Vector2(edge_x, next_z))
	var rem_len: float = clampf(1800.0 - dist_to_edge - absf(next_z - cur_z), 480.0, 1200.0)
	var back_dir: float = -cur_dir
	pts.append(Vector2(edge_x + back_dir * (rem_len * 0.5), next_z))
	pts.append(Vector2(edge_x + back_dir * rem_len, next_z))
	return pts


func _update_spontaneous_challenger(delta: float, p2: Vector2) -> void:
	if player_car == null or _racer_pool.is_empty():
		return

	var weather_ok: bool = is_illegal_race_weather_open()
	var police_free: bool = (wanted_sys == null or wanted_sys.wanted_level == 0)
	var on_flat_road: bool = player_car.global_position.y < 4.0

	if not weather_ok or not police_free or not on_flat_road:
		if _roam_active or _spont_prompt_open:
			_clear_roaming_challenger()
		return

	# Track active roaming challenger
	if _roam_active:
		var r: RacerAIScript = _racer_pool[0]
		if not r.is_active or not r.is_roaming_challenger:
			_clear_roaming_challenger()
			return

		var r_xz := Vector2(r.global_position.x, r.global_position.z)
		var dist_r: float = p2.distance_to(r_xz)

		if dist_r > 360.0:
			_clear_roaming_challenger()
			_roam_spawn_cd = 6.0
			return

		if dist_r < 95.0 and not _roam_spotted_announced:
			_roam_spotted_announced = true
			emit_signal("mission_announcement", Loc.t("spont_nearby_toast"))

		var height_ok: bool = absf(player_car.global_position.y - r.global_position.y) < 3.0
		if dist_r <= 26.0 and player_car.speed_kmh >= 38.0 and height_ok:
			if not _spont_prompt_open:
				_spont_prompt_open = true
				_play_sfx(_wav_chime, 1.05)
				var s_info: Dictionary = {
					"difficulty": _roam_diff,
					"diff_label": get_difficulty_label(_roam_diff),
					"prize": _roam_prize,
					"xp": _roam_xp
				}
				emit_signal("spontaneous_challenge_changed", true, s_info)
		elif _spont_prompt_open and (dist_r > 34.0 or player_car.speed_kmh < 22.0 or not height_ok):
			_spont_prompt_open = false
			var empty_info: Dictionary = {}
			emit_signal("spontaneous_challenge_changed", false, empty_info)
		return

	# Spawn a new roaming highway racer when player cruises near any of the 4 East-West expressways
	_roam_spawn_cd = maxf(0.0, _roam_spawn_cd - delta)
	if _roam_spawn_cd > 0.0 or player_car.speed_kmh < 35.0:
		return

	var hw_zs: Array[float] = [-1420.0, -960.0, -420.0, 420.0]
	var best_z: float = -420.0
	var best_dz: float = 99999.0
	for hz: float in hw_zs:
		var dz: float = absf(p2.y - hz)
		if dz < best_dz:
			best_dz = dz
			best_z = hz

	if best_dz > 44.0:
		return

	var fwd3: Vector3 = -player_car.global_transform.basis.z
	var dir_x: float = 1.0 if fwd3.x >= 0.0 else -1.0
	if dir_x > 0.0 and p2.x > 3800.0:
		dir_x = -1.0
	elif dir_x < 0.0 and p2.x < -2800.0:
		dir_x = 1.0

	var spawn_x: float = clampf(p2.x + dir_x * 115.0, -3200.0, 4200.0)
	var lane_off: float = 4.2 if dir_x > 0.0 else -4.2

	# Random rival tier: Amateur (RM 8k), Pro (RM 16k), Outlaw (RM 30k)
	var roll: float = _spont_rng.randf()
	if roll < 0.35:
		_roam_diff = 0
		_roam_prize = 8000
		_roam_xp = 500
	elif roll < 0.75:
		_roam_diff = 1
		_roam_prize = 16000
		_roam_xp = 1000
	else:
		_roam_diff = 2
		_roam_prize = 30000
		_roam_xp = 1800

	_roam_highway_z = best_z
	_roam_dir_x = dir_x
	_roam_spotted_announced = false
	_roam_active = true

	var spawn_pos := Vector3(spawn_x, 0.05, best_z + lane_off)
	_racer_pool[0].activate_highway_roam(spawn_pos, dir_x, best_z, lane_off, _roam_diff)


func accept_spontaneous_challenge() -> bool:
	if active_mission_id != "" or _is_story_busy() or not _roam_active or _racer_pool.is_empty() or player_car == null:
		return false

	var r: RacerAIScript = _racer_pool[0]
	if not r.is_active or not r.is_roaming_challenger:
		_clear_roaming_challenger()
		return false

	# Hide challenge button & promote seamlessly into a live rolling-start 1v1 Illegal Street Race
	_spont_prompt_open = false
	var empty_sp: Dictionary = {}
	emit_signal("spontaneous_challenge_changed", false, empty_sp)

	var lead_x: float = maxf(player_car.global_position.x, r.global_position.x) if _roam_dir_x > 0.0 else minf(player_car.global_position.x, r.global_position.x)
	var route: Array[Vector2] = _build_spontaneous_highway_route(lead_x, _roam_highway_z, _roam_dir_x)
	if route.is_empty():
		_clear_roaming_challenger()
		return false

	_roam_active = false
	_roam_spotted_announced = false
	_gps_preview_target = Vector2.INF
	_active_race_is_spontaneous = true
	active_race_is_legal = false
	active_race_def = {}
	active_mission_id = "spontaneous_highway_race"
	active_mission_type = "race"
	active_mission_title_key = "spont_race_title"
	active_mission_title = Loc.t("spont_race_title")
	active_race_difficulty = _roam_diff
	active_reward_cash = _roam_prize
	active_reward_xp = _roam_xp
	active_race_laps = 1
	player_race_lap = 0
	checkpoint_idx = 0
	mission_timer = 110.0
	_race_countdown = 0.0
	_race_running = true
	_race_elapsed = 0.0
	_race_active_rivals = 1
	_mission_start_hp = player_car.vehicle_health

	mission_checkpoints.clear()
	for pt: Vector2 in route:
		mission_checkpoints.append(pt)

	r.promote_roam_to_race(mission_checkpoints, active_race_difficulty)

	_set_start_beacons_visible(false)
	var cp0: Vector2 = mission_checkpoints[0]
	_active_beacon.position = Vector3(cp0.x, 28.0, cp0.y)
	_active_beacon.visible = true

	var diff_lbl: String = get_difficulty_label(active_race_difficulty)
	_play_sfx(_wav_fanfare, 1.16)
	emit_signal("mission_announcement", Loc.t("spont_started") % [diff_lbl, active_reward_cash])
	emit_signal("mission_state_changed", true, active_mission_title, Loc.t("race_detail_sprint") % [
		1, 2, 1, mission_checkpoints.size(), int(Vector2(player_car.global_position.x, player_car.global_position.z).distance_to(cp0)), mission_timer
	], cp0)
	return true
