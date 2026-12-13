extends RefCounted

# Phase S4c — Complete Act 3 Storyline Campaign Pack (Ch 7 Mist Runners + Ch 8 Alpine Apex + Ch 9 Bay Syndicate)
# Act 3 Complete! Act 4 Finale (Chapters 10-12) will live cleanly in scripts/story/StoryAct4.gd.
# Every coordinate sits strictly on verified flat expressways in WorldMapData (y = 0.0).
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")


static func get_chapter_missions(chapter_num: int) -> Array[Dictionary]:
	if chapter_num == 7:
		return _build_chapter_7_missions()
	if chapter_num == 8:
		return _build_chapter_8_missions()
	if chapter_num == 9:
		return _build_chapter_9_missions()
	var empty_arr: Array[Dictionary] = []
	return empty_arr


static func _line(speaker: String, role: String, role_key: String, text_key: String, col: Color = Color(-1.0, -1.0, -1.0)) -> Dictionary:
	var d: Dictionary = {
		"speaker": speaker,
		"role": role,
		"role_key": role_key,
		"text_key": text_key
	}
	if col.r >= 0.0:
		d["color"] = col
	return d


static func _apply_lock_meta(def: Dictionary, req_id: String, base_sub: String) -> Dictionary:
	var done: bool = GameData.is_story_mission_done(str(def["id"]))
	var locked: bool = (req_id != "") and (not GameData.is_story_mission_done(req_id)) and (not done)
	def["completed"] = done
	def["locked"] = locked
	if locked:
		def["subtitle"] = Loc.t("story_req_prev_mission")
	else:
		def["subtitle"] = base_sub
	return def


# ==============================================================================
# CHAPTER 7: MIST RUNNERS (Zones N7, N8, H3, H4 | Boss: SORA - Subaru WRX STi)
#   - Act 3 Opener: 5 Multi-Stage Major Missions (ch07_m1 .. ch07_m5)
#   - 3 Bonus Side Missions (ch07_s1 .. ch07_s3)
# ==============================================================================
static func _build_chapter_7_missions() -> Array[Dictionary]:
	var col_ch7 := Color(0.24, 0.64, 1.0)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_sora := Color(0.14, 0.54, 1.0)

	# --- MAJOR 1: Foothills Mist (Meet Elena at N7 -> Heavy Fog Foothills Sprint -> Sora Radio) ---
	var m1_pts: Array[Vector2] = [
		Vector2(2420.0, -420.0),
		Vector2(3420.0, -420.0),
		Vector2(3420.0, -1420.0),
		Vector2(2420.0, -1420.0),
		Vector2(2420.0, -960.0)
	]
	var m1: Dictionary = {
		"id": "ch07_m1_foothills_mist",
		"is_contract": false,
		"is_boss": false,
		"chapter": 7,
		"title": Loc.t("ch7_m1_title"),
		"start": Vector2(2432.0, -948.0),
		"cash": 62000,
		"xp": 7200,
		"bonus_turf_zone": "N7",
		"bonus_turf_gain": 35,
		"color": col_ch7,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch7_elena_n7",
					"role": "elena",
					"pos": Vector3(2432.0, 0.05, -948.0),
					"yaw": -0.45,
					"accent_color": col_ch7,
					"car_id": "subaru_impreza_wrx_sti",
					"car_offset": Vector3(3.4, 0.0, -0.5),
					"car_yaw_offset": 0.24,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch7_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch7_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch7_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch7_m1_d3")
				]
			},
			{
				"type": "sprint",
				"points": m1_pts,
				"time": 150.0,
				"force_weather": GameConfig.WeatherMode.KABUS_TEBAL,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m1_post",
				"lines": [
					_line("SORA", "boss", "ch7_role_boss", "ch7_m1_d4", col_sora),
					_line("ELENA", "elena", "story_role_elena", "ch7_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch7_major_sub_fmt") % [1, "N7", 35, 62000, 7200])

	# --- MAJOR 2: Touge Gate Shakedown (On-Foot Vex at N8 Flat Gate -> 1150 Drift -> Rain 1v1 vs Mist Scout) ---
	var m2_race_pts: Array[Vector2] = [
		Vector2(4420.0, -420.0),
		Vector2(4420.0, -1420.0),
		Vector2(3420.0, -1420.0),
		Vector2(3420.0, -420.0)
	]
	var m2: Dictionary = {
		"id": "ch07_m2_touge_gate",
		"is_contract": false,
		"is_boss": false,
		"chapter": 7,
		"title": Loc.t("ch7_m2_title"),
		"start": Vector2(3432.0, -432.0),
		"cash": 72000,
		"xp": 8400,
		"bonus_turf_zone": "N8",
		"bonus_turf_gain": 40,
		"color": col_ch7,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch7_vex_n8",
					"role": "vex",
					"pos": Vector3(3432.0, 0.05, -432.0),
					"yaw": -0.4,
					"accent_color": Color(0.20, 0.90, 0.98),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch7_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch7_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch7_m2_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(3420.0, -420.0)],
				"target_drift": 1150,
				"time": 95.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m2_mid",
				"lines": [
					_line("MIST SCOUT", "crew", "ch7_role_scout", "ch7_m2_d3", col_sora),
					_line("VEX", "vex", "story_role_vex", "ch7_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "subaru_impreza_wrx_sti",
				"racer_name": "MIST SCOUT (WRX)",
				"accent_color": col_sora,
				"player_grid": Vector2(3455.0, -424.0),
				"rival_grid": Vector2(3455.0, -416.0),
				"points": m2_race_pts,
				"laps": 1,
				"time": 175.0,
				"top_speed_kmh": 292.0,
				"accel_mps2": 28.5,
				"force_weather": GameConfig.WeatherMode.HUJAN_RENYAI
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch7_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch07_m1_foothills_mist", Loc.t("ch7_major_sub_fmt") % [2, "N8", 40, 72000, 8400])

	# --- MAJOR 3: Radar Blackout (Meet Det. Vance at H3 -> Sweep 5 Jammer Relays -> 3-Star Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(-1420.0, -2960.0),
		Vector2(-1420.0, -3420.0),
		Vector2(-420.0, -3420.0),
		Vector2(-420.0, -2960.0),
		Vector2(-420.0, -2420.0)
	]
	var m3: Dictionary = {
		"id": "ch07_m3_radar_blackout",
		"is_contract": false,
		"is_boss": false,
		"chapter": 7,
		"title": Loc.t("ch7_m3_title"),
		"start": Vector2(-952.0, -2948.0),
		"cash": 82000,
		"xp": 9600,
		"bonus_turf_zone": "H3",
		"bonus_turf_gain": 45,
		"color": col_ch7,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch7_vance_h3",
					"role": "vance",
					"variant_idx": 0,
					"pos": Vector3(-952.0, 0.05, -2948.0),
					"yaw": 0.5,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch7_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch7_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch7_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch7_m3_d3")
				]
			},
			{
				"type": "delivery",
				"points": m3_pts,
				"time": 185.0,
				"prompt_key": "story_stage_delivery"
			},
			{
				"type": "getaway",
				"heat": 215.0,
				"stars_label": 3,
				"time": 155.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch7_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch7_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch07_m2_touge_gate", Loc.t("ch7_major_sub_fmt") % [3, "H3", 45, 82000, 9600])

	# --- MAJOR 4: North Crown Downpour (Meet Elena at H4 -> Heavy Rain 1v1 vs Haru's WRX STi) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(420.0, -2960.0),
		Vector2(420.0, -3420.0),
		Vector2(-420.0, -3420.0),
		Vector2(-420.0, -2420.0),
		Vector2(420.0, -2420.0)
	]
	var m4: Dictionary = {
		"id": "ch07_m4_crown_storm",
		"is_contract": false,
		"is_boss": false,
		"chapter": 7,
		"title": Loc.t("ch7_m4_title"),
		"start": Vector2(-408.0, -2948.0),
		"cash": 92000,
		"xp": 10800,
		"bonus_turf_zone": "H4",
		"bonus_turf_gain": 45,
		"color": col_ch7,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch7_elena_h4",
					"role": "elena",
					"pos": Vector3(-408.0, 0.05, -2948.0),
					"yaw": -1.0,
					"accent_color": col_ch7,
					"car_id": "subaru_impreza_wrx_sti",
					"car_offset": Vector3(3.4, 0.0, -0.5),
					"car_yaw_offset": 0.22,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch7_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch7_m4_d1"),
					_line("HARU", "crew", "ch7_role_haru", "ch7_m4_d2", col_sora)
				]
			},
			{
				"type": "crew_race",
				"car_id": "subaru_impreza_wrx_sti",
				"racer_name": "HARU (WRX STi)",
				"accent_color": col_sora,
				"player_grid": Vector2(-375.0, -2964.0),
				"rival_grid": Vector2(-375.0, -2956.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 175.0,
				"top_speed_kmh": 305.0,
				"accel_mps2": 29.8,
				"force_weather": GameConfig.WeatherMode.HUJAN_LEBAT
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m4_post",
				"lines": [
					_line("SORA", "boss", "ch7_role_boss", "ch7_m4_d3", col_sora),
					_line("VEX", "vex", "story_role_vex", "ch7_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch07_m3_radar_blackout", Loc.t("ch7_major_sub_fmt") % [4, "H4", 45, 92000, 10800])

	# --- MAJOR 5: Mist Runners Gauntlet (On-Foot Vex at N7/N8 -> 4-Zone Fog Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(4420.0, -1420.0),
		Vector2(2420.0, -1420.0),
		Vector2(420.0, -2420.0),
		Vector2(420.0, -3420.0),
		Vector2(-1420.0, -3420.0),
		Vector2(-420.0, -2420.0)
	]
	var m5: Dictionary = {
		"id": "ch07_m5_mist_gauntlet",
		"is_contract": false,
		"is_boss": false,
		"chapter": 7,
		"title": Loc.t("ch7_m5_title"),
		"start": Vector2(3408.0, -1408.0),
		"cash": 110000,
		"xp": 12800,
		"bonus_turf_zone": "N7",
		"bonus_turf_gain": 35,
		"color": col_sora,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch7_vex_gauntlet",
					"role": "vex",
					"pos": Vector3(3408.0, 0.05, -1408.0),
					"yaw": 0.0,
					"accent_color": col_sora,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch7_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch7_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch7_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 265.0,
				"force_weather": GameConfig.WeatherMode.KABUS_TEBAL,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 225.0,
				"stars_label": 3,
				"time": 160.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch7_m5_post",
				"lines": [
					_line("SORA", "boss", "ch7_role_boss", "ch7_m5_d3", col_sora),
					_line("VEX", "vex", "story_role_vex", "ch7_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch07_m4_crown_storm", Loc.t("ch7_major_sub_fmt") % [5, "N7", 35, 110000, 12800])

	# ==========================================================================
	# 3 CHAPTER 7 SIDE MISSIONS (Open anytime in Ch7 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(3420.0, -420.0),
		Vector2(4420.0, -420.0),
		Vector2(4420.0, -1420.0),
		Vector2(3420.0, -1420.0)
	]
	var s1: Dictionary = {
		"id": "ch07_s1_touge_tires",
		"is_contract": false,
		"is_boss": false,
		"chapter": 7,
		"title": Loc.t("ch7_s1_title"),
		"start": Vector2(3420.0, -960.0),
		"cash": 38000,
		"xp": 4500,
		"bonus_turf_zone": "N8",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch7_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch7_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 145.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch7_side_sub_fmt") % ["N8", 35, 38000, 4500])

	var s2_pts: Array[Vector2] = [
		Vector2(-1420.0, -2420.0),
		Vector2(-1420.0, -3420.0),
		Vector2(-420.0, -3420.0),
		Vector2(-420.0, -2420.0)
	]
	var s2: Dictionary = {
		"id": "ch07_s2_radar_sprint",
		"is_contract": false,
		"is_boss": false,
		"chapter": 7,
		"title": Loc.t("ch7_s2_title"),
		"start": Vector2(-960.0, -2960.0),
		"cash": 42000,
		"xp": 5000,
		"bonus_turf_zone": "H3",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch7_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch7_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 145.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch7_side_sub_fmt") % ["H3", 35, 42000, 5000])

	var s3: Dictionary = {
		"id": "ch07_s3_crown_drift",
		"is_contract": false,
		"is_boss": false,
		"chapter": 7,
		"title": Loc.t("ch7_s3_title"),
		"start": Vector2(160.0, -2960.0),
		"cash": 46000,
		"xp": 5500,
		"bonus_turf_zone": "H4",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch7_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch7_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(160.0, -2960.0)],
				"time": 130.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(160.0, -2960.0)],
				"target_drift": 1120,
				"time": 90.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch7_side_sub_fmt") % ["H4", 35, 46000, 5500])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out


# ==============================================================================
# CHAPTER 8: ALPINE APEX (Zones H5, H6, H7, H8 | Boss: KURO - Lancer Evo IX MR)
#   - 5 Multi-Stage Major Missions (ch08_m1 .. ch08_m5)
#   - 3 Bonus Side Missions (ch08_s1 .. ch08_s3)
# ==============================================================================
static func _build_chapter_8_missions() -> Array[Dictionary]:
	var col_ch8 := Color(0.98, 0.22, 0.34)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_kuro := Color(1.0, 0.16, 0.26)

	# --- MAJOR 1: Pine Canyon Blitz (Meet Elena at H5 -> Midnight Canyon Sprint -> Kuro Radio) ---
	var m1_pts: Array[Vector2] = [
		Vector2(1500.0, -2960.0),
		Vector2(1500.0, -3420.0),
		Vector2(420.0, -3420.0),
		Vector2(420.0, -2420.0),
		Vector2(960.0, -2420.0)
	]
	var m1: Dictionary = {
		"id": "ch08_m1_pine_canyon_run",
		"is_contract": false,
		"is_boss": false,
		"chapter": 8,
		"title": Loc.t("ch8_m1_title"),
		"start": Vector2(952.0, -2948.0),
		"cash": 82000,
		"xp": 9500,
		"bonus_turf_zone": "H5",
		"bonus_turf_gain": 35,
		"color": col_ch8,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch8_elena_h5",
					"role": "elena",
					"pos": Vector3(952.0, 0.05, -2948.0),
					"yaw": -0.45,
					"accent_color": col_ch8,
					"car_id": "evo9_mr",
					"car_offset": Vector3(3.4, 0.0, -0.5),
					"car_yaw_offset": 0.24,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch8_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch8_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch8_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch8_m1_d3")
				]
			},
			{
				"type": "sprint",
				"points": m1_pts,
				"time": 145.0,
				"force_weather": GameConfig.WeatherMode.MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m1_post",
				"lines": [
					_line("KURO", "boss", "ch8_role_boss", "ch8_m1_d4", col_kuro),
					_line("ELENA", "elena", "story_role_elena", "ch8_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch8_major_sub_fmt") % [1, "H5", 35, 82000, 9500])

	# --- MAJOR 2: Cloud Valley Apex (On-Foot Vex at H6 -> 1250 Drift -> Wet 1v1 vs Apex Striker) ---
	var m2_race_pts: Array[Vector2] = [
		Vector2(2420.0, -2960.0),
		Vector2(2420.0, -3420.0),
		Vector2(1500.0, -3420.0),
		Vector2(1500.0, -2420.0),
		Vector2(2420.0, -2420.0)
	]
	var m2: Dictionary = {
		"id": "ch08_m2_cloud_valley_apex",
		"is_contract": false,
		"is_boss": false,
		"chapter": 8,
		"title": Loc.t("ch8_m2_title"),
		"start": Vector2(1952.0, -2948.0),
		"cash": 96000,
		"xp": 11200,
		"bonus_turf_zone": "H6",
		"bonus_turf_gain": 40,
		"color": col_ch8,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch8_vex_h6",
					"role": "vex",
					"pos": Vector3(1952.0, 0.05, -2948.0),
					"yaw": -0.4,
					"accent_color": Color(0.20, 0.90, 0.98),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch8_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch8_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch8_m2_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(1960.0, -2960.0)],
				"target_drift": 1250,
				"time": 95.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m2_mid",
				"lines": [
					_line("APEX STRIKER", "crew", "ch8_role_striker", "ch8_m2_d3", col_kuro),
					_line("VEX", "vex", "story_role_vex", "ch8_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "subaru_impreza_wrx_sti",
				"racer_name": "APEX STRIKER (AWD)",
				"accent_color": col_kuro,
				"player_grid": Vector2(1980.0, -2964.0),
				"rival_grid": Vector2(1980.0, -2956.0),
				"points": m2_race_pts,
				"laps": 1,
				"time": 170.0,
				"top_speed_kmh": 312.0,
				"accel_mps2": 30.8,
				"force_weather": GameConfig.WeatherMode.HUJAN_RENYAI
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch8_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch08_m1_pine_canyon_run", Loc.t("ch8_major_sub_fmt") % [2, "H6", 40, 96000, 11200])

	# --- MAJOR 3: Eagle Crest Sweep (Meet Det. Vance at H7 -> Sweep 5 Telemetry Drops -> 3-Star Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(2420.0, -2960.0),
		Vector2(2420.0, -3420.0),
		Vector2(3420.0, -3420.0),
		Vector2(3420.0, -2960.0),
		Vector2(3420.0, -2420.0)
	]
	var m3: Dictionary = {
		"id": "ch08_m3_eagle_crest_sweep",
		"is_contract": false,
		"is_boss": false,
		"chapter": 8,
		"title": Loc.t("ch8_m3_title"),
		"start": Vector2(2912.0, -2948.0),
		"cash": 110000,
		"xp": 13000,
		"bonus_turf_zone": "H7",
		"bonus_turf_gain": 45,
		"color": col_ch8,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch8_vance_h7",
					"role": "vance",
					"variant_idx": 1,
					"pos": Vector3(2912.0, 0.05, -2948.0),
					"yaw": 0.55,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch8_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch8_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch8_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch8_m3_d3")
				]
			},
			{
				"type": "delivery",
				"points": m3_pts,
				"time": 180.0,
				"prompt_key": "story_stage_delivery"
			},
			{
				"type": "getaway",
				"heat": 230.0,
				"stars_label": 3,
				"time": 155.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch8_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch8_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch08_m2_cloud_valley_apex", Loc.t("ch8_major_sub_fmt") % [3, "H7", 45, 110000, 13000])

	# --- MAJOR 4: Northeast Storm (Meet Elena at H8 -> Heavy Rain 1v1 vs Ryu's Evo IX MR) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(4420.0, -2960.0),
		Vector2(4420.0, -3420.0),
		Vector2(3420.0, -3420.0),
		Vector2(3420.0, -2420.0),
		Vector2(4420.0, -2420.0)
	]
	var m4: Dictionary = {
		"id": "ch08_m4_northeast_storm",
		"is_contract": false,
		"is_boss": false,
		"chapter": 8,
		"title": Loc.t("ch8_m4_title"),
		"start": Vector2(3432.0, -2948.0),
		"cash": 125000,
		"xp": 14800,
		"bonus_turf_zone": "H8",
		"bonus_turf_gain": 45,
		"color": col_ch8,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch8_elena_h8",
					"role": "elena",
					"pos": Vector3(3432.0, 0.05, -2948.0),
					"yaw": -1.0,
					"accent_color": col_ch8,
					"car_id": "evo9_mr",
					"car_offset": Vector3(3.4, 0.0, -0.5),
					"car_yaw_offset": 0.22,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch8_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch8_m4_d1"),
					_line("RYU", "crew", "ch8_role_ryu", "ch8_m4_d2", col_kuro)
				]
			},
			{
				"type": "crew_race",
				"car_id": "evo9_mr",
				"racer_name": "RYU (EVO IX MR)",
				"accent_color": col_kuro,
				"player_grid": Vector2(3465.0, -2964.0),
				"rival_grid": Vector2(3465.0, -2956.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 175.0,
				"top_speed_kmh": 325.0,
				"accel_mps2": 32.0,
				"force_weather": GameConfig.WeatherMode.HUJAN_LEBAT
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m4_post",
				"lines": [
					_line("KURO", "boss", "ch8_role_boss", "ch8_m4_d3", col_kuro),
					_line("VEX", "vex", "story_role_vex", "ch8_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch08_m3_eagle_crest_sweep", Loc.t("ch8_major_sub_fmt") % [4, "H8", 45, 125000, 14800])

	# --- MAJOR 5: Alpine Apex Gauntlet (On-Foot Vex at H5/H6 -> 4-Zone Fog Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(2420.0, -3420.0),
		Vector2(4420.0, -3420.0),
		Vector2(4420.0, -2420.0),
		Vector2(2420.0, -2420.0),
		Vector2(420.0, -2420.0),
		Vector2(420.0, -3420.0)
	]
	var m5: Dictionary = {
		"id": "ch08_m5_alpine_gauntlet",
		"is_contract": false,
		"is_boss": false,
		"chapter": 8,
		"title": Loc.t("ch8_m5_title"),
		"start": Vector2(1488.0, -2948.0),
		"cash": 148000,
		"xp": 17500,
		"bonus_turf_zone": "H5",
		"bonus_turf_gain": 35,
		"color": col_kuro,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch8_vex_gauntlet",
					"role": "vex",
					"pos": Vector3(1488.0, 0.05, -2948.0),
					"yaw": 0.0,
					"accent_color": col_kuro,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch8_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch8_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch8_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 265.0,
				"force_weather": GameConfig.WeatherMode.KABUS_TEBAL,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 245.0,
				"stars_label": 3,
				"time": 165.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch8_m5_post",
				"lines": [
					_line("KURO", "boss", "ch8_role_boss", "ch8_m5_d3", col_kuro),
					_line("VEX", "vex", "story_role_vex", "ch8_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch08_m4_northeast_storm", Loc.t("ch8_major_sub_fmt") % [5, "H5", 35, 148000, 17500])

	# ==========================================================================
	# 3 CHAPTER 8 SIDE MISSIONS (Open anytime in Ch8 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(1500.0, -2420.0),
		Vector2(1500.0, -3420.0),
		Vector2(2420.0, -3420.0),
		Vector2(2420.0, -2420.0)
	]
	var s1: Dictionary = {
		"id": "ch08_s1_cloud_valley_parts",
		"is_contract": false,
		"is_boss": false,
		"chapter": 8,
		"title": Loc.t("ch8_s1_title"),
		"start": Vector2(1960.0, -2960.0),
		"cash": 50000,
		"xp": 5800,
		"bonus_turf_zone": "H6",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch8_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch8_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 145.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch8_side_sub_fmt") % ["H6", 35, 50000, 5800])

	var s2_pts: Array[Vector2] = [
		Vector2(2420.0, -2420.0),
		Vector2(2420.0, -3420.0),
		Vector2(3420.0, -3420.0),
		Vector2(3420.0, -2420.0)
	]
	var s2: Dictionary = {
		"id": "ch08_s2_eagle_crest_sprint",
		"is_contract": false,
		"is_boss": false,
		"chapter": 8,
		"title": Loc.t("ch8_s2_title"),
		"start": Vector2(2920.0, -2960.0),
		"cash": 55000,
		"xp": 6400,
		"bonus_turf_zone": "H7",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch8_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch8_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 145.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch8_side_sub_fmt") % ["H7", 35, 55000, 6400])

	var s3: Dictionary = {
		"id": "ch08_s3_northeast_drift",
		"is_contract": false,
		"is_boss": false,
		"chapter": 8,
		"title": Loc.t("ch8_s3_title"),
		"start": Vector2(3920.0, -2960.0),
		"cash": 60000,
		"xp": 7000,
		"bonus_turf_zone": "H8",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch8_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch8_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(3920.0, -2960.0)],
				"time": 130.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(3920.0, -2960.0)],
				"target_drift": 1220,
				"time": 95.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch8_side_sub_fmt") % ["H8", 35, 60000, 7000])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out


# ==============================================================================
# CHAPTER 9: BAY SYNDICATE (Zones B1, B2, B3, B4 | Boss: LUKAS - Lotus Evora S)
#   - Act 3 Climax (South Island Landing): 5 Multi-Stage Major Missions (ch09_m1 .. ch09_m5)
#   - 3 Bonus Side Missions (ch09_s1 .. ch09_s3)
# ==============================================================================
static func _build_chapter_9_missions() -> Array[Dictionary]:
	var col_ch9 := Color(0.20, 0.94, 0.58)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_lukas := Color(0.12, 0.96, 0.66)

	# --- MAJOR 1: South Bridge Landing (Meet Elena at B1 -> Midnight Container Port Sprint -> Lukas Radio) ---
	var m1_pts: Array[Vector2] = [
		Vector2(-3420.0, 920.0),
		Vector2(-3420.0, 1860.0),
		Vector2(-2420.0, 1860.0),
		Vector2(-2420.0, 1380.0),
		Vector2(-2920.0, 1380.0)
	]
	var m1: Dictionary = {
		"id": "ch09_m1_bridge_landing",
		"is_contract": false,
		"is_boss": false,
		"chapter": 9,
		"title": Loc.t("ch9_m1_title"),
		"start": Vector2(-2432.0, 932.0),
		"cash": 110000,
		"xp": 12500,
		"bonus_turf_zone": "B1",
		"bonus_turf_gain": 35,
		"color": col_ch9,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch9_elena_b1",
					"role": "elena",
					"pos": Vector3(-2432.0, 0.05, 932.0),
					"yaw": 0.45,
					"accent_color": col_ch9,
					"car_id": "lotus_evora_s",
					"car_offset": Vector3(-3.4, 0.0, 0.5),
					"car_yaw_offset": -0.24,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch9_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch9_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch9_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch9_m1_d3")
				]
			},
			{
				"type": "sprint",
				"points": m1_pts,
				"time": 145.0,
				"force_weather": GameConfig.WeatherMode.MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m1_post",
				"lines": [
					_line("LUKAS", "boss", "ch9_role_boss", "ch9_m1_d4", col_lukas),
					_line("ELENA", "elena", "story_role_elena", "ch9_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch9_major_sub_fmt") % [1, "B1", 35, 110000, 12500])

	# --- MAJOR 2: Shipyard Smoke (On-Foot Vex at B2 -> 1350 Drift -> Wet 1v1 vs Bay Enforcer Evo IX) ---
	var m2_race_pts: Array[Vector2] = [
		Vector2(-1420.0, 1380.0),
		Vector2(-1420.0, 920.0),
		Vector2(-2420.0, 920.0),
		Vector2(-2420.0, 1860.0),
		Vector2(-1420.0, 1860.0)
	]
	var m2: Dictionary = {
		"id": "ch09_m2_shipyard_smoke",
		"is_contract": false,
		"is_boss": false,
		"chapter": 9,
		"title": Loc.t("ch9_m2_title"),
		"start": Vector2(-1912.0, 1392.0),
		"cash": 128000,
		"xp": 14800,
		"bonus_turf_zone": "B2",
		"bonus_turf_gain": 40,
		"color": col_ch9,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch9_vex_b2",
					"role": "vex",
					"pos": Vector3(-1912.0, 0.05, 1392.0),
					"yaw": -0.4,
					"accent_color": Color(0.20, 0.90, 0.98),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch9_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch9_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch9_m2_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(-1920.0, 1380.0)],
				"target_drift": 1350,
				"time": 95.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m2_mid",
				"lines": [
					_line("BAY ENFORCER", "crew", "ch9_role_enforcer", "ch9_m2_d3", col_lukas),
					_line("VEX", "vex", "story_role_vex", "ch9_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "evo9_mr",
				"racer_name": "BAY ENFORCER (EVO IX)",
				"accent_color": col_lukas,
				"player_grid": Vector2(-1900.0, 1376.0),
				"rival_grid": Vector2(-1900.0, 1384.0),
				"points": m2_race_pts,
				"laps": 1,
				"time": 170.0,
				"top_speed_kmh": 332.0,
				"accel_mps2": 33.2,
				"force_weather": GameConfig.WeatherMode.HUJAN_RENYAI
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch9_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch09_m1_bridge_landing", Loc.t("ch9_major_sub_fmt") % [2, "B2", 40, 128000, 14800])

	# --- MAJOR 3: South Bay Wiretap (Meet Det. Vance at B3 -> Sweep 5 Offshore Drops -> 3-Star Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(-1420.0, 1380.0),
		Vector2(-1420.0, 920.0),
		Vector2(-420.0, 920.0),
		Vector2(-420.0, 1380.0),
		Vector2(-420.0, 1860.0)
	]
	var m3: Dictionary = {
		"id": "ch09_m3_bay_wiretap",
		"is_contract": false,
		"is_boss": false,
		"chapter": 9,
		"title": Loc.t("ch9_m3_title"),
		"start": Vector2(-952.0, 1392.0),
		"cash": 146000,
		"xp": 17000,
		"bonus_turf_zone": "B3",
		"bonus_turf_gain": 45,
		"color": col_ch9,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch9_vance_b3",
					"role": "vance",
					"variant_idx": 2,
					"pos": Vector3(-952.0, 0.05, 1392.0),
					"yaw": 0.55,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch9_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch9_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch9_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch9_m3_d3")
				]
			},
			{
				"type": "delivery",
				"points": m3_pts,
				"time": 180.0,
				"prompt_key": "story_stage_delivery"
			},
			{
				"type": "getaway",
				"heat": 250.0,
				"stars_label": 3,
				"time": 160.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch9_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch9_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch09_m2_shipyard_smoke", Loc.t("ch9_major_sub_fmt") % [3, "B3", 45, 146000, 17000])

	# --- MAJOR 4: Harborview Monsoon (Meet Elena at B4 -> Heavy Rain 1v1 vs Marco's Lotus Evora S) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(420.0, 1380.0),
		Vector2(420.0, 920.0),
		Vector2(-420.0, 920.0),
		Vector2(-420.0, 1860.0),
		Vector2(420.0, 1860.0)
	]
	var m4: Dictionary = {
		"id": "ch09_m4_harborview_monsoon",
		"is_contract": false,
		"is_boss": false,
		"chapter": 9,
		"title": Loc.t("ch9_m4_title"),
		"start": Vector2(-408.0, 1392.0),
		"cash": 168000,
		"xp": 19500,
		"bonus_turf_zone": "B4",
		"bonus_turf_gain": 45,
		"color": col_ch9,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch9_elena_b4",
					"role": "elena",
					"pos": Vector3(-408.0, 0.05, 1392.0),
					"yaw": -1.0,
					"accent_color": col_ch9,
					"car_id": "lotus_evora_s",
					"car_offset": Vector3(3.4, 0.0, -0.5),
					"car_yaw_offset": 0.22,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch9_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch9_m4_d1"),
					_line("MARCO", "crew", "ch9_role_marco", "ch9_m4_d2", col_lukas)
				]
			},
			{
				"type": "crew_race",
				"car_id": "lotus_evora_s",
				"racer_name": "MARCO (EVORA S)",
				"accent_color": col_lukas,
				"player_grid": Vector2(-375.0, 1376.0),
				"rival_grid": Vector2(-375.0, 1384.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 170.0,
				"top_speed_kmh": 345.0,
				"accel_mps2": 34.4,
				"force_weather": GameConfig.WeatherMode.HUJAN_LEBAT
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m4_post",
				"lines": [
					_line("LUKAS", "boss", "ch9_role_boss", "ch9_m4_d3", col_lukas),
					_line("VEX", "vex", "story_role_vex", "ch9_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch09_m3_bay_wiretap", Loc.t("ch9_major_sub_fmt") % [4, "B4", 45, 168000, 19500])

	# --- MAJOR 5: Act 3 Finale — Bay Syndicate Gauntlet (On-Foot Vex at B2/B3 -> 4-Zone South Bay Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(-420.0, 920.0),
		Vector2(420.0, 920.0),
		Vector2(420.0, 1860.0),
		Vector2(-1420.0, 1860.0),
		Vector2(-3420.0, 1860.0),
		Vector2(-3420.0, 920.0)
	]
	var m5: Dictionary = {
		"id": "ch09_m5_syndicate_finale",
		"is_contract": false,
		"is_boss": false,
		"chapter": 9,
		"title": Loc.t("ch9_m5_title"),
		"start": Vector2(-1408.0, 932.0),
		"cash": 195000,
		"xp": 22500,
		"bonus_turf_zone": "B1",
		"bonus_turf_gain": 35,
		"color": col_lukas,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch9_vex_finale",
					"role": "vex",
					"pos": Vector3(-1408.0, 0.05, 932.0),
					"yaw": 0.0,
					"accent_color": col_lukas,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch9_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch9_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch9_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 265.0,
				"force_weather": GameConfig.WeatherMode.TENGAH_MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 265.0,
				"stars_label": 3,
				"time": 165.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch9_m5_post",
				"lines": [
					_line("LUKAS", "boss", "ch9_role_boss", "ch9_m5_d3", col_lukas),
					_line("VEX", "vex", "story_role_vex", "ch9_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch09_m4_harborview_monsoon", Loc.t("ch9_major_sub_fmt") % [5, "B1", 35, 195000, 22500])

	# ==========================================================================
	# 3 CHAPTER 9 SIDE MISSIONS (Open anytime in Ch9 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(-2420.0, 920.0),
		Vector2(-1420.0, 920.0),
		Vector2(-1420.0, 1860.0),
		Vector2(-2420.0, 1860.0)
	]
	var s1: Dictionary = {
		"id": "ch09_s1_drydock_parts",
		"is_contract": false,
		"is_boss": false,
		"chapter": 9,
		"title": Loc.t("ch9_s1_title"),
		"start": Vector2(-1920.0, 1380.0),
		"cash": 66000,
		"xp": 7600,
		"bonus_turf_zone": "B2",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch9_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch9_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 145.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch9_side_sub_fmt") % ["B2", 35, 66000, 7600])

	var s2_pts: Array[Vector2] = [
		Vector2(-1420.0, 920.0),
		Vector2(-420.0, 920.0),
		Vector2(-420.0, 1860.0),
		Vector2(-1420.0, 1860.0)
	]
	var s2: Dictionary = {
		"id": "ch09_s2_downtown_sprint",
		"is_contract": false,
		"is_boss": false,
		"chapter": 9,
		"title": Loc.t("ch9_s2_title"),
		"start": Vector2(-960.0, 1380.0),
		"cash": 72000,
		"xp": 8400,
		"bonus_turf_zone": "B3",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch9_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch9_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 145.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch9_side_sub_fmt") % ["B3", 35, 72000, 8400])

	var s3: Dictionary = {
		"id": "ch09_s3_harborview_drift",
		"is_contract": false,
		"is_boss": false,
		"chapter": 9,
		"title": Loc.t("ch9_s3_title"),
		"start": Vector2(160.0, 1380.0),
		"cash": 78000,
		"xp": 9200,
		"bonus_turf_zone": "B4",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch9_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch9_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(160.0, 1380.0)],
				"time": 130.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(160.0, 1380.0)],
				"target_drift": 1320,
				"time": 95.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch9_side_sub_fmt") % ["B4", 35, 78000, 9200])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out
