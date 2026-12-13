extends Node3D

# Phase S1c — Multi-Stage 72-Hour Storyline & 48-Zone Turf Control Engine
# Supports chained stages inside any Story Mission or Turf Contract:
#   "dialog" | "meet_npc" | "drive_to" | "delivery" | "sprint" | "drift" | "getaway" | "crew_race" | "boss_race"
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")
const StoryUIScript = preload("res://scripts/story/StoryUI.gd")
const StoryNPCScript = preload("res://scripts/story/StoryNPC.gd")
const StoryContractGen = preload("res://scripts/story/StoryContractGen.gd")
const RacerAIScript = preload("res://scripts/ai/RacerAI.gd")
const StoryAct1 = preload("res://scripts/story/StoryAct1.gd")
const StoryAct2 = preload("res://scripts/story/StoryAct2.gd")
const StoryAct3 = preload("res://scripts/story/StoryAct3.gd")
const StoryAct4 = preload("res://scripts/story/StoryAct4.gd")

signal story_state_changed(active: bool, title: String, detail: String, target_xz: Vector2)
signal story_announcement(message: String)
signal race_hud_updated(active: bool, info: Dictionary)
signal dialog_requested(lines: Array[Dictionary], dialog_id: String)
signal interact_prompt_changed(show_btn: bool, label_text: String, accent_col: Color)
signal banner_requested(title_txt: String, sub_txt: String, accent_col: Color)

const COUNTDOWN_DURATION := 3.2

var player_car: CarPhysics
var player_character: Node3D = null
var wanted_sys: WantedSystem
var traffic_mgr: TrafficManager
var mission_mgr: MissionManager

# Active multi-stage runtime state
var _active_def: Dictionary = {}
var _stages: Array[Dictionary] = []
var _stage_idx: int = -1
var _stage_type: String = ""
var _stage_timer: float = 0.0
var _checkpoints: Array[Vector2] = []
var _cp_idx: int = 0
var _drift_target: int = 0
var _drift_accum: int = 0
var _last_drift_chunk: int = 0
var _waiting_dialog_id: String = ""
var _interact_prompt_open: bool = false

# Boss / Crew Race runtime state
var _race_running: bool = false
var _race_countdown: float = 0.0
var _last_countdown_num: int = 4
var _race_laps: int = 1
var _player_lap: int = 0

# Dedicated Pooled Nodes (zero per-mission allocation overhead)
var _story_npc: Node3D = null
var _boss_racer: AnimatableBody3D = null
var _racer_scene_cache: Dictionary = {}
var _active_beacon: MeshInstance3D = null
var _active_beacon_mat: StandardMaterial3D = null

# Optional scripted chapter packs plugged in by Fasa S1d..S5
var _scripted_missions_by_chapter: Dictionary = {} # int(chapter) -> Array[Dictionary]

var _sfx_player: AudioStreamPlayer
var _wav_chime: AudioStreamWAV
var _wav_fanfare: AudioStreamWAV
var _audio_enabled: bool = true
var _master_volume: float = 0.85


func setup(
	target_player: CarPhysics,
	target_wanted: WantedSystem,
	target_traffic: TrafficManager,
	target_mission_mgr: MissionManager,
	target_char: Node3D = null
) -> void:
	player_car = target_player
	wanted_sys = target_wanted
	traffic_mgr = target_traffic
	mission_mgr = target_mission_mgr
	player_character = target_char

	if player_car != null and not player_car.drift_updated.is_connected(_on_player_drift_updated):
		player_car.drift_updated.connect(_on_player_drift_updated)
	if wanted_sys != null:
		if not wanted_sys.pursuit_escaped.is_connected(_on_pursuit_escaped):
			wanted_sys.pursuit_escaped.connect(_on_pursuit_escaped)
		if not wanted_sys.player_busted.is_connected(_on_player_busted):
			wanted_sys.player_busted.connect(_on_player_busted)

	_setup_audio()
	_apply_audio_settings(GameConfig.settings)
	if not GameConfig.settings_changed.is_connected(_apply_audio_settings):
		GameConfig.settings_changed.connect(_apply_audio_settings)

	_build_story_nodes()


func _exit_tree() -> void:
	_cleanup_runtime_nodes()
	if GameConfig.settings_changed.is_connected(_apply_audio_settings):
		GameConfig.settings_changed.disconnect(_apply_audio_settings)
	_racer_scene_cache.clear()


func register_chapter_missions(chapter_num: int, missions: Array[Dictionary]) -> void:
	_scripted_missions_by_chapter[clampi(chapter_num, 1, 12)] = missions


func has_active_story() -> bool:
	return not _active_def.is_empty()


func is_story_race_active() -> bool:
	return has_active_story() and (_stage_type == "boss_race" or _stage_type == "crew_race")


func get_active_racer_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _boss_racer != null and bool(_boss_racer.get("is_active")):
		var gp: Vector3 = _boss_racer.global_position
		out.append(Vector2(gp.x, gp.z))
	return out


func _apply_audio_settings(cfg: Dictionary) -> void:
	_audio_enabled = bool(cfg.get("audio_enabled", true))
	_master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)


func _bake_two_note_wav(f1: float, f2: float, dur: float) -> AudioStreamWAV:
	var mix_rate: int = 11025
	var count: int = int(float(mix_rate) * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var freq: float = f1 if t < 0.45 else f2
		phase = fmod(phase + freq / float(mix_rate), 1.0)
		var env: float = minf(t * 16.0, 1.0) * (1.0 - t * 0.80)
		var s: float = (sin(phase * TAU) * 0.72 + sin(phase * TAU * 2.0) * 0.25) * env
		data.encode_s16(i * 2, clampi(int(round(s * 29500.0)), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)
	_wav_chime = _bake_two_note_wav(830.0, 1245.0, 0.22)
	_wav_fanfare = _bake_two_note_wav(659.0, 988.0, 0.45)


func _play_sfx(wav: AudioStreamWAV, pitch: float = 1.0) -> void:
	if not _audio_enabled or _master_volume <= 0.01 or _sfx_player == null or wav == null:
		return
	_sfx_player.stream = wav
	_sfx_player.pitch_scale = pitch
	_sfx_player.volume_db = 2.0 + linear_to_db(maxf(_master_volume, 0.02))
	_sfx_player.play()


func _create_shadow_mat() -> StandardMaterial3D:
	var sz: int = 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		for x: int in range(sz):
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


func _get_cached_car_scene(car_id: String) -> PackedScene:
	var spec: Dictionary = CarDatabase.get_car_by_id(car_id)
	var mpath: String = str(spec.get("custom_model_path", ""))
	if mpath == "":
		return null
	if _racer_scene_cache.has(mpath):
		return _racer_scene_cache[mpath] as PackedScene
	if ResourceLoader.exists(mpath):
		var res: Resource = ResourceLoader.load(mpath)
		if res is PackedScene:
			_racer_scene_cache[mpath] = res
			return res as PackedScene
	return null


func _build_story_nodes() -> void:
	# 1. Story NPC Pool (1 active NPC + parked car at a time)
	_story_npc = StoryNPCScript.new()
	_story_npc.name = "StoryActiveNPC"
	add_child(_story_npc)
	_story_npc.call("set_player_refs", player_car, player_character)
	_story_npc.call("clear_npc")

	# 2. Dedicated Boss / Crew Rival RacerAI (dynamically reconfigured per chapter!)
	var base_spec: Dictionary = CarDatabase.get_car_by_id("mitsubishi_galant_1993")
	var base_scene: PackedScene = _get_cached_car_scene("mitsubishi_galant_1993")
	_boss_racer = RacerAIScript.new()
	_boss_racer.name = "StoryBossRacer"
	add_child(_boss_racer)
	_boss_racer.call("setup", player_car, base_spec, _create_shadow_mat(), 0, Color(1.0, 0.30, 0.22), base_scene)

	# 3. Tall Story Checkpoint Beacon (58m high so visible over mountains & towers)
	_active_beacon = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 6.2
	cyl.bottom_radius = 6.2
	cyl.height = 58.0
	cyl.radial_segments = 16
	_active_beacon.mesh = cyl
	_active_beacon_mat = StandardMaterial3D.new()
	_active_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_active_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_active_beacon_mat.albedo_color = Color(0.18, 0.88, 0.98, 0.44)
	_active_beacon.material_override = _active_beacon_mat
	_active_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_active_beacon.visible = false
	add_child(_active_beacon)


func _get_active_player_pos() -> Vector3:
	if player_character != null and player_character.visible:
		return player_character.global_position
	if player_car != null:
		return player_car.global_position
	return Vector3.ZERO


# ==============================================================================
# STORY TAB CATALOG (CALLED BY StoryUI.populate_story_tab)
# ==============================================================================
func _get_live_chapter_missions(ch: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if ch >= 1 and ch <= 3:
		var act1_list: Array[Dictionary] = StoryAct1.get_chapter_missions(ch)
		for m: Dictionary in act1_list:
			out.append(m)
	elif ch >= 4 and ch <= 6:
		var act2_list: Array[Dictionary] = StoryAct2.get_chapter_missions(ch)
		for m: Dictionary in act2_list:
			out.append(m)
	elif ch >= 7 and ch <= 9:
		var act3_list: Array[Dictionary] = StoryAct3.get_chapter_missions(ch)
		for m: Dictionary in act3_list:
			out.append(m)
	elif ch >= 10 and ch <= 12:
		var act4_list: Array[Dictionary] = StoryAct4.get_chapter_missions(ch)
		for m: Dictionary in act4_list:
			out.append(m)
	if _scripted_missions_by_chapter.has(ch):
		var raw_list: Array = _scripted_missions_by_chapter[ch] as Array
		for m_v: Variant in raw_list:
			if typeof(m_v) == TYPE_DICTIONARY:
				out.append((m_v as Dictionary).duplicate())
	return out


func get_story_tab_entries() -> Array[Dictionary]:
	var ch: int = GameData.get_story_chapter()
	var out: Array[Dictionary] = []

	# 1. Scripted Storyline Missions for current chapter (live localized from Act Packs)
	var ch_missions: Array[Dictionary] = _get_live_chapter_missions(ch)
	for md: Dictionary in ch_missions:
		var mid: String = str(md.get("id", ""))
		md["completed"] = GameData.is_story_mission_done(mid)
		md["is_contract"] = false
		out.append(md)

	# 2. Chapter Boss 1v1 Showdown (unlocked once all 4 zones of current chapter reach 100%)
	var boss_def: Dictionary = StoryContractGen.build_chapter_boss_showdown(ch)
	out.append(boss_def)

	# 2b. Phase S5c Post-Campaign Endgame Hub (Turf Defense Raids + Viktor Hyper-Zonda Apex Rematch)
	if GameData.story_completed_campaign:
		var eg_list: Array[Dictionary] = StoryAct4.get_endgame_missions()
		for eg_m: Dictionary in eg_list:
			out.append(eg_m)

	# 3. 4 Dynamic Turf Control Contracts for current chapter's 4 zones
	var contracts: Array[Dictionary] = StoryContractGen.build_chapter_turf_contracts(ch)
	for c: Dictionary in contracts:
		out.append(c)

	return out


func _can_start_story() -> bool:
	if player_car == null:
		return false
	if has_active_story():
		emit_signal("story_announcement", Loc.t("hud_mission_busy"))
		return false
	if mission_mgr != null and mission_mgr.active_mission_id != "":
		emit_signal("story_announcement", Loc.t("hud_mission_busy"))
		return false
	return true


func start_story_mission(mission_id: String) -> bool:
	if not _can_start_story():
		return false
	var ch: int = GameData.get_story_chapter()

	# Check scripted chapter missions first
	var ch_missions: Array[Dictionary] = _get_live_chapter_missions(ch)
	for md: Dictionary in ch_missions:
		if str(md.get("id", "")) == mission_id:
			if bool(md.get("locked", false)):
				emit_signal("story_announcement", Loc.t("story_locked_notice"))
				return false
			_begin_story_def(md)
			return true

	# Check Chapter Boss Showdown
	var boss_def: Dictionary = StoryContractGen.build_chapter_boss_showdown(ch)
	if str(boss_def.get("id", "")) == mission_id:
		if bool(boss_def.get("locked", false)):
			emit_signal("story_announcement", Loc.t("story_boss_locked_toast"))
			return false
		_begin_story_def(boss_def)
		return true

	# Check Post-Campaign Endgame Missions (Apex Rematch & Turf Defense)
	if GameData.story_completed_campaign:
		var eg_list: Array[Dictionary] = StoryAct4.get_endgame_missions()
		for eg_m: Dictionary in eg_list:
			if str(eg_m.get("id", "")) == mission_id:
				_begin_story_def(eg_m)
				return true

	return false


func start_turf_contract(contract_id: String) -> bool:
	if not _can_start_story():
		return false
	var ch: int = GameData.get_story_chapter()
	var contracts: Array[Dictionary] = StoryContractGen.build_chapter_turf_contracts(ch)
	for c: Dictionary in contracts:
		if str(c.get("id", "")) == contract_id:
			_begin_story_def(c)
			return true
	return false


# ==============================================================================
# MULTI-STAGE EXECUTION ENGINE
# ==============================================================================
func _begin_story_def(def: Dictionary) -> void:
	_cleanup_runtime_nodes()
	_active_def = def.duplicate(true)
	_stages.clear()
	var raw_stages: Array = _active_def.get("stages", []) as Array
	for st_v: Variant in raw_stages:
		if typeof(st_v) == TYPE_DICTIONARY:
			_stages.append(st_v as Dictionary)

	if _stages.is_empty():
		_active_def = {}
		return

	_stage_idx = -1
	var col_v: Variant = _active_def.get("color", Color(0.18, 0.88, 0.98))
	var acc_col: Color = col_v if col_v is Color else Color(0.18, 0.88, 0.98)
	if _active_beacon_mat != null:
		_active_beacon_mat.albedo_color = Color(acc_col.r, acc_col.g, acc_col.b, 0.46)

	_play_sfx(_wav_fanfare, 0.96)
	emit_signal("story_announcement", Loc.t("story_started_toast") % str(_active_def.get("title", "")))
	_advance_stage()


func _advance_stage() -> void:
	_cleanup_stage_nodes()
	_stage_idx += 1
	if _stage_idx >= _stages.size():
		_complete_active_story()
		return

	var st: Dictionary = _stages[_stage_idx]
	_stage_type = str(st.get("type", "drive_to"))
	_stage_timer = float(st.get("time", 120.0))
	_cp_idx = 0
	_drift_accum = 0
	_last_drift_chunk = 0
	_drift_target = int(st.get("target_drift", 500))
	_waiting_dialog_id = ""

	# Optional forced atmosphere/weather for dramatic street showdowns
	var force_w: int = int(st.get("force_weather", -1))
	if force_w >= 0 and force_w < GameConfig.WEATHER_COUNT:
		GameConfig.set_setting("weather_mode", force_w, true)

	var title_txt: String = str(_active_def.get("title", ""))

	if _stage_type == "dialog":
		var dlg_id: String = str(st.get("dialog_id", "story_dlg_%d" % _stage_idx))
		var raw_lines: Array = st.get("lines", []) as Array
		var lines: Array[Dictionary] = []
		for lv: Variant in raw_lines:
			if typeof(lv) == TYPE_DICTIONARY:
				lines.append(lv as Dictionary)
		_waiting_dialog_id = dlg_id
		emit_signal("story_state_changed", true, title_txt, Loc.t("story_stage_dialog"), Vector2.INF)
		emit_signal("dialog_requested", lines, dlg_id)
		return

	if _stage_type == "meet_npc":
		var npc_cfg: Dictionary = st.get("npc", {}) as Dictionary
		if _story_npc != null:
			_story_npc.call("setup_npc", npc_cfg, player_car, player_character)
		var npc_pos: Vector3 = npc_cfg.get("pos", Vector3.ZERO) as Vector3
		var tgt2 := Vector2(npc_pos.x, npc_pos.z)
		var p_key: String = str(st.get("prompt_key", "story_stage_meet_npc"))
		emit_signal("story_state_changed", true, title_txt, Loc.t(p_key), tgt2)
		return

	if _stage_type == "drive_to" or _stage_type == "delivery" or _stage_type == "sprint":
		_checkpoints.clear()
		var raw_pts: Array = st.get("points", []) as Array
		for pv: Variant in raw_pts:
			if pv is Vector2:
				_checkpoints.append(pv as Vector2)
		if _checkpoints.is_empty():
			_advance_stage()
			return
		var cp0: Vector2 = _checkpoints[0]
		_active_beacon.position = Vector3(cp0.x, 28.0, cp0.y)
		_active_beacon.visible = true
		emit_signal("story_state_changed", true, title_txt, Loc.t("mis_detail_cp_init") % [_checkpoints.size(), _stage_timer], cp0)
		return

	if _stage_type == "drift":
		var spot: Vector2 = Vector2.ZERO
		var raw_pts_d: Array = st.get("points", []) as Array
		if not raw_pts_d.is_empty() and raw_pts_d[0] is Vector2:
			spot = raw_pts_d[0] as Vector2
		_active_beacon.position = Vector3(spot.x, 28.0, spot.y)
		_active_beacon.visible = true
		emit_signal("story_announcement", Loc.t("mis_start_drift") % _drift_target)
		emit_signal("story_state_changed", true, title_txt, Loc.t("mis_detail_drift_init") % [_drift_target, _stage_timer], spot)
		return

	if _stage_type == "getaway":
		var heat_amt: float = float(st.get("heat", 85.0))
		var stars_lbl: int = int(st.get("stars_label", 2))
		if wanted_sys != null:
			wanted_sys.add_heat(heat_amt, title_txt + "!")
		emit_signal("story_announcement", Loc.t("mis_start_getaway") % stars_lbl)
		emit_signal("story_state_changed", true, title_txt, Loc.t("mis_detail_getaway_init"), Vector2.INF)
		return

	if _stage_type == "boss_race" or _stage_type == "crew_race":
		_start_boss_or_crew_race(st)
		return

	# Fallback for unknown stage type
	_advance_stage()


func _start_boss_or_crew_race(st: Dictionary) -> void:
	_checkpoints.clear()
	var raw_pts: Array = st.get("points", []) as Array
	for pv: Variant in raw_pts:
		if pv is Vector2:
			_checkpoints.append(pv as Vector2)
	if _checkpoints.is_empty():
		_advance_stage()
		return

	var car_id: String = str(st.get("car_id", "mitsubishi_galant_1993"))
	var r_name: String = str(st.get("racer_name", "BOSS"))
	var acc_v: Variant = st.get("accent_color", Color(1.0, 0.30, 0.22))
	var acc_col: Color = acc_v if acc_v is Color else Color(1.0, 0.30, 0.22)
	var p_grid: Vector2 = st.get("player_grid", Vector2(0.0, 420.0)) as Vector2
	var r_grid: Vector2 = st.get("rival_grid", Vector2(0.0, 426.0)) as Vector2
	_race_laps = maxi(int(st.get("laps", 1)), 1)
	_player_lap = 0
	_cp_idx = 0
	_race_countdown = COUNTDOWN_DURATION
	_last_countdown_num = 4
	_race_running = false

	var cp0: Vector2 = _checkpoints[0]
	var to_cp0: Vector2 = (cp0 - p_grid).normalized()
	var start_yaw: float = atan2(-to_cp0.x, -to_cp0.y)

	# Ensure player is inside car on grid with countdown lock
	if player_car != null:
		player_car.place_on_race_grid(Vector3(p_grid.x, 0.36, p_grid.y), start_yaw)
		player_car.set_race_launch_lock(true)

	# Dynamically swap Boss/Lieutenant 3D vehicle model & speed scaling
	var c_spec: Dictionary = CarDatabase.get_car_by_id(car_id)
	var packed_car: PackedScene = _get_cached_car_scene(car_id)
	var top_kmh: float = float(st.get("top_speed_kmh", 210.0))
	var accel_v: float = float(st.get("accel_mps2", 18.0))
	if _boss_racer != null:
		_boss_racer.call("reconfigure_vehicle", c_spec, acc_col, r_name, packed_car)
		_boss_racer.call(
			"activate_for_boss_race",
			Vector3(r_grid.x, 0.05, r_grid.y),
			start_yaw,
			_checkpoints,
			_race_laps,
			top_kmh,
			accel_v,
			-3.8,
			false,
			r_name
		)

	_active_beacon.position = Vector3(cp0.x, 28.0, cp0.y)
	_active_beacon.visible = true

	var title_txt: String = str(_active_def.get("title", ""))
	emit_signal("story_announcement", Loc.t("story_boss_race_start") % [r_name, str(c_spec.get("name", car_id))])
	emit_signal("story_state_changed", true, title_txt, Loc.t("race_detail_countdown") % [3, 1, 2], cp0)


func trigger_npc_interaction() -> void:
	if not has_active_story() or _stage_type != "meet_npc":
		return
	var st: Dictionary = _stages[_stage_idx]
	var req_foot: bool = bool(st.get("require_on_foot", false))
	if _story_npc != null and bool(_story_npc.call("is_player_in_interact_range", req_foot)):
		_set_interact_prompt(false)
		_play_sfx(_wav_chime, 1.10)
		_advance_stage()


func on_dialog_finished(dialog_id: String) -> void:
	if not has_active_story() or _stage_type != "dialog":
		return
	if _waiting_dialog_id == "" or dialog_id == _waiting_dialog_id:
		_waiting_dialog_id = ""
		_advance_stage()


func cancel_active_story() -> void:
	if not has_active_story():
		return
	_cleanup_runtime_nodes()
	_active_def = {}
	_stages.clear()
	_stage_idx = -1
	_stage_type = ""
	emit_signal("story_state_changed", false, "", "", Vector2.INF)
	emit_signal("story_announcement", Loc.t("mis_cancelled"))


func _fail_active_story(reason: String) -> void:
	_cleanup_runtime_nodes()
	_active_def = {}
	_stages.clear()
	_stage_idx = -1
	_stage_type = ""
	emit_signal("story_state_changed", false, "", "", Vector2.INF)
	emit_signal("story_announcement", Loc.t("mis_failed") % reason)


func _complete_active_story() -> void:
	var def: Dictionary = _active_def.duplicate(true)
	_cleanup_runtime_nodes()
	_active_def = {}
	_stages.clear()
	_stage_idx = -1
	_stage_type = ""

	var is_contract: bool = bool(def.get("is_contract", false))
	var is_boss: bool = bool(def.get("is_boss", false))
	var base_cash: int = int(def.get("cash", 2500))
	var base_xp: int = int(def.get("xp", 350))
	var lvl_mult: float = GameData.get_level_cash_bonus_mult()
	var final_cash: int = int(round(float(base_cash) * lvl_mult))
	var title_txt: String = str(def.get("title", ""))
	var col_v: Variant = def.get("color", Color(1.0, 0.80, 0.18))
	var acc_col: Color = col_v if col_v is Color else Color(1.0, 0.80, 0.18)

	_play_sfx(_wav_fanfare, 1.24)
	emit_signal("story_state_changed", false, "", "", Vector2.INF)

	var is_endgame: bool = bool(def.get("is_endgame", false))
	if is_endgame:
		GameData.record_story_rematch_reward(final_cash, base_xp, "", 0)
		emit_signal("story_announcement", Loc.t("story_mis_complete") % [title_txt, final_cash, base_xp])
		emit_signal("banner_requested", Loc.t("eg_banner_win_title"), Loc.t("eg_banner_win_sub") % [title_txt, final_cash], acc_col)
	elif is_contract:
		var zid: String = str(def.get("zone_id", ""))
		var zname: String = str(def.get("zone_name", zid))
		var t_gain: int = int(def.get("turf_gain", 35))
		var prev_pct: int = GameData.get_zone_turf(zid)
		GameData.record_story_rematch_reward(final_cash, base_xp, zid, t_gain)
		var new_pct: int = GameData.get_zone_turf(zid)

		emit_signal("story_announcement", Loc.t("story_con_complete") % [zid, new_pct, final_cash, base_xp])
		if prev_pct < 100 and new_pct >= 100:
			var ch: int = GameData.get_story_chapter()
			var ch_zones: Array[String] = StoryUIScript.get_chapter_zone_ids(ch)
			var t_sum: Dictionary = GameData.get_chapter_turf_summary(ch_zones)
			if bool(t_sum.get("ready", false)):
				emit_signal("banner_requested", Loc.t("story_banner_all_turf_title"), Loc.t("story_banner_all_turf_sub") % ch, Color(1.0, 0.78, 0.18))
			else:
				emit_signal("banner_requested", Loc.t("story_banner_zone_clear_title") % zid, Loc.t("story_banner_zone_clear_sub") % [zname, int(t_sum["conquered"]), int(t_sum["total"])], Color(0.24, 0.96, 0.56))
	else:
		var mid: String = str(def.get("id", ""))
		var boss_id: String = str(def.get("boss_id", ""))
		var adv_ch: int = int(def.get("advance_to_chapter", 0))
		var mark_done: bool = bool(def.get("mark_campaign_complete", false))
		var zone_turf_id: String = str(def.get("bonus_turf_zone", ""))
		var zone_turf_pct: int = int(def.get("bonus_turf_gain", 0))

		var prev_z_pct: int = GameData.get_zone_turf(zone_turf_id) if zone_turf_id != "" else 100
		GameData.complete_story_mission(mid, final_cash, base_xp, boss_id, adv_ch, mark_done)
		if zone_turf_id != "" and zone_turf_pct > 0:
			var new_z_pct: int = GameData.add_zone_turf(zone_turf_id, zone_turf_pct, true)
			if (not is_boss) and prev_z_pct < 100 and new_z_pct >= 100:
				var cur_c: int = GameData.get_story_chapter()
				var c_zones: Array[String] = StoryUIScript.get_chapter_zone_ids(cur_c)
				var ts: Dictionary = GameData.get_chapter_turf_summary(c_zones)
				if bool(ts.get("ready", false)):
					emit_signal("banner_requested", Loc.t("story_banner_all_turf_title"), Loc.t("story_banner_all_turf_sub") % cur_c, Color(1.0, 0.78, 0.18))
				else:
					var zn_lbl: String = Loc.t("zone_%s" % zone_turf_id.to_lower())
					emit_signal("banner_requested", Loc.t("story_banner_zone_clear_title") % zone_turf_id, Loc.t("story_banner_zone_clear_sub") % [zn_lbl, int(ts["conquered"]), int(ts["total"])], Color(0.24, 0.96, 0.56))

		emit_signal("story_announcement", Loc.t("story_mis_complete") % [title_txt, final_cash, base_xp])
		if is_boss:
			var boss_name: String = str(def.get("boss_name", "BOSS"))
			if mark_done:
				emit_signal("banner_requested", Loc.t("story_banner_king_title"), Loc.t("story_banner_king_sub"), Color(1.0, 0.84, 0.18))
			else:
				var next_meta: Dictionary = StoryUIScript.get_chapter_meta(GameData.get_story_chapter())
				emit_signal("banner_requested", Loc.t("story_banner_boss_win_title") % boss_name, Loc.t("story_banner_chapter_fmt") % [int(next_meta["act"]), int(next_meta["chapter"]), str(next_meta["crew"])], acc_col)


func _set_interact_prompt(show_btn: bool, label_text: String = "", accent_col: Color = Color(0.20, 0.88, 0.98)) -> void:
	if not show_btn and not _interact_prompt_open:
		return
	_interact_prompt_open = show_btn
	emit_signal("interact_prompt_changed", show_btn, label_text, accent_col)


func _cleanup_stage_nodes() -> void:
	_set_interact_prompt(false)
	_race_running = false
	_race_countdown = 0.0
	if _active_beacon != null:
		_active_beacon.visible = false
	if _story_npc != null:
		_story_npc.call("clear_npc")
	if _boss_racer != null:
		_boss_racer.call("deactivate")
	if player_car != null:
		player_car.set_race_launch_lock(false)
	var empty_info: Dictionary = {}
	emit_signal("race_hud_updated", false, empty_info)


func _cleanup_runtime_nodes() -> void:
	_cleanup_stage_nodes()


func _on_player_drift_updated(active: bool, _angle: float, points: int) -> void:
	if not has_active_story() or _stage_type != "drift":
		return
	if active:
		var delta_pts: int = maxi(points - _last_drift_chunk, 0)
		_last_drift_chunk = points
		_drift_accum += delta_pts
		if _drift_accum >= _drift_target:
			_play_sfx(_wav_chime, 1.18)
			_advance_stage()
	else:
		_last_drift_chunk = 0


func _on_pursuit_escaped(_stars: int, _bonus: int) -> void:
	if has_active_story() and _stage_type == "getaway":
		_play_sfx(_wav_chime, 1.18)
		_advance_stage()


func _on_player_busted(_stars: int) -> void:
	if has_active_story():
		_fail_active_story(Loc.t("mis_fail_busted"))


func _process(delta: float) -> void:
	if not has_active_story() or player_car == null:
		return
	if _stage_type == "dialog":
		return

	var p3: Vector3 = _get_active_player_pos()
	var p2 := Vector2(p3.x, p3.z)
	var title_txt: String = str(_active_def.get("title", ""))
	var st: Dictionary = _stages[_stage_idx]

	# 1. Meet NPC Stage (Drive or Walk up to StoryNPC, then tap Interact button)
	if _stage_type == "meet_npc":
		if _story_npc == null:
			_advance_stage()
			return
		var npc_pos: Vector3 = _story_npc.global_position
		var npc_xz := Vector2(npc_pos.x, npc_pos.z)
		var dist_m: int = int(round(p2.distance_to(npc_xz)))
		var req_foot: bool = bool(st.get("require_on_foot", false))
		var in_range: bool = bool(_story_npc.call("is_player_in_interact_range", req_foot))
		var col_v: Variant = _active_def.get("color", Color(0.20, 0.88, 0.98))
		var acc_col: Color = col_v if col_v is Color else Color(0.20, 0.88, 0.98)

		if in_range:
			var lbl: String = str(st.get("interact_label", Loc.t("story_btn_interact")))
			if not _interact_prompt_open:
				_set_interact_prompt(true, lbl, acc_col)
			emit_signal("story_state_changed", true, title_txt, Loc.t("story_stage_press_talk"), npc_xz)
		else:
			if _interact_prompt_open:
				_set_interact_prompt(false)
			var p_key: String = str(st.get("prompt_key", "story_stage_meet_npc"))
			if req_foot and dist_m <= 12:
				emit_signal("story_state_changed", true, title_txt, Loc.t("story_stage_exit_to_talk"), npc_xz)
			else:
				emit_signal("story_state_changed", true, title_txt, "%s (%dm)" % [Loc.t(p_key), dist_m], npc_xz)
		return

	# 2. Boss / Crew 1v1 Race Stage
	if _stage_type == "boss_race" or _stage_type == "crew_race":
		_update_story_race(delta, p2, title_txt)
		return

	# 3. Timed Stages (drive_to, delivery, sprint, drift, getaway)
	_stage_timer -= delta
	if _stage_timer <= 0.0:
		_fail_active_story(Loc.t("mis_fail_timeout"))
		return

	if _stage_type == "drive_to" or _stage_type == "delivery" or _stage_type == "sprint":
		var cp: Vector2 = _checkpoints[_cp_idx]
		if p2.distance_to(cp) < 12.5:
			_cp_idx += 1
			if _cp_idx >= _checkpoints.size():
				_play_sfx(_wav_chime, 1.18)
				_advance_stage()
				return
			var next_cp: Vector2 = _checkpoints[_cp_idx]
			_active_beacon.position = Vector3(next_cp.x, 28.0, next_cp.y)
			_play_sfx(_wav_chime, 1.08)
			emit_signal("story_announcement", Loc.t("mis_cp_reached") % [_cp_idx, _checkpoints.size()])
		var cur_cp: Vector2 = _checkpoints[_cp_idx]
		emit_signal("story_state_changed", true, title_txt, Loc.t("mis_detail_cp_run") % [
			_cp_idx + 1, _checkpoints.size(), int(p2.distance_to(cur_cp)), _stage_timer
		], cur_cp)
		return

	if _stage_type == "drift":
		var spot: Vector2 = Vector2.ZERO
		var raw_pts_d: Array = st.get("points", []) as Array
		if not raw_pts_d.is_empty() and raw_pts_d[0] is Vector2:
			spot = raw_pts_d[0] as Vector2
		emit_signal("story_state_changed", true, title_txt, Loc.t("mis_detail_drift_run") % [
			_drift_accum, _drift_target, _stage_timer
		], spot)
		return

	if _stage_type == "getaway":
		emit_signal("story_state_changed", true, title_txt, Loc.t("mis_detail_getaway_run") % _stage_timer, Vector2.INF)


func _update_story_race(delta: float, p2: Vector2, title_txt: String) -> void:
	if not _race_running:
		_race_countdown -= delta
		var cur_num: int = int(ceil(_race_countdown))
		if cur_num < _last_countdown_num and cur_num >= 1 and cur_num <= 3:
			_last_countdown_num = cur_num
			_play_sfx(_wav_chime, 0.85)
			if cur_num == 3:
				emit_signal("story_announcement", Loc.t("race_countdown_3"))
			elif cur_num == 2:
				emit_signal("story_announcement", Loc.t("race_countdown_2"))
			else:
				emit_signal("story_announcement", Loc.t("race_countdown_1"))

		var cp0: Vector2 = _checkpoints[0]
		var cd_disp: int = clampi(cur_num, 1, 3)
		emit_signal("story_state_changed", true, title_txt, Loc.t("race_detail_countdown") % [cd_disp, 1, 2], cp0)
		var cd_info: Dictionary = {
			"pos": 1, "total": 2, "lap": 1, "total_laps": _race_laps,
			"countdown": cd_disp, "is_legal": false, "difficulty": 2
		}
		emit_signal("race_hud_updated", true, cd_info)

		if _race_countdown <= 0.0:
			_race_running = true
			if player_car != null:
				player_car.set_race_launch_lock(false)
			if _boss_racer != null:
				_boss_racer.call("set_launch_locked", false)
			_play_sfx(_wav_fanfare, 1.18)
			emit_signal("story_announcement", Loc.t("race_countdown_go"))
		return

	_stage_timer -= delta
	if _stage_timer <= 0.0:
		_fail_active_story(Loc.t("mis_fail_timeout"))
		return

	var cp: Vector2 = _checkpoints[_cp_idx]
	if p2.distance_to(cp) < 16.5:
		_cp_idx += 1
		if _cp_idx >= _checkpoints.size():
			_player_lap += 1
			if _player_lap >= _race_laps:
				var boss_won: bool = (_boss_racer != null and bool(_boss_racer.get("finished")))
				if boss_won:
					_fail_active_story(Loc.t("story_boss_lost_reason"))
				else:
					_play_sfx(_wav_fanfare, 1.20)
					_advance_stage()
				return
			_cp_idx = 0
			_play_sfx(_wav_fanfare, 1.08)
			emit_signal("story_announcement", Loc.t("race_final_lap"))
		else:
			_play_sfx(_wav_chime, 1.12)
		var next_cp: Vector2 = _checkpoints[_cp_idx]
		_active_beacon.position = Vector3(next_cp.x, 28.0, next_cp.y)

	var cur_cp: Vector2 = _checkpoints[_cp_idx]
	var wp_cnt: int = _checkpoints.size()
	var player_prog: float = float(_player_lap * wp_cnt + _cp_idx) * 10000.0 - p2.distance_to(cur_cp)
	var boss_prog: float = -999999.0
	if _boss_racer != null and bool(_boss_racer.get("is_active")):
		boss_prog = float(_boss_racer.call("get_race_progress"))
	var live_pos: int = 2 if boss_prog > player_prog else 1
	var dist_cp: int = int(p2.distance_to(cur_cp))

	var detail_str: String = ""
	if _race_laps > 1:
		detail_str = Loc.t("race_detail_lap") % [live_pos, 2, _player_lap + 1, _race_laps, _cp_idx + 1, wp_cnt, dist_cp]
	else:
		detail_str = Loc.t("race_detail_sprint") % [live_pos, 2, _cp_idx + 1, wp_cnt, dist_cp, _stage_timer]

	emit_signal("story_state_changed", true, title_txt, detail_str, cur_cp)
	var hud_info: Dictionary = {
		"pos": live_pos, "total": 2, "lap": _player_lap + 1, "total_laps": _race_laps,
		"countdown": 0, "is_legal": false, "difficulty": 2
	}
	emit_signal("race_hud_updated", true, hud_info)
