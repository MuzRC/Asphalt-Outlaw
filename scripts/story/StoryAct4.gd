extends RefCounted

# Phase S5b — Act 4 Finale Storyline Campaign Pack (Chapter 10: Showdown Kings + Chapter 11: Apex Guard)
# Structured cleanly for expansion: Fasa S5c will append Chapter 12 (Crown of Asphalt — Grand Finale) here.
# Every coordinate sits strictly on verified flat expressways in WorldMapData (y = 0.0).
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")


static func get_chapter_missions(chapter_num: int) -> Array[Dictionary]:
	if chapter_num == 10:
		return _build_chapter_10_missions()
	if chapter_num == 11:
		return _build_chapter_11_missions()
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
# CHAPTER 10: SHOWDOWN KINGS (Zones B5, B6, B7, B8 | Boss: DANTE - Skyline GT-R R34)
#   - Act 4 Opener: 5 Multi-Stage Major Missions (ch10_m1 .. ch10_m5)
#   - 3 Bonus Side Missions (ch10_s1 .. ch10_s3)
# ==============================================================================
static func _build_chapter_10_missions() -> Array[Dictionary]:
	var col_ch10 := Color(0.22, 0.78, 1.0)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_dante := Color(0.14, 0.62, 1.0)

	# --- MAJOR 1: Marina Neon Flash (Meet Elena at B5 -> Midnight Tower Sprint -> Dante Radio) ---
	var m1_pts: Array[Vector2] = [
		Vector2(420.0, 920.0),
		Vector2(420.0, 1860.0),
		Vector2(1500.0, 1860.0),
		Vector2(1500.0, 920.0),
		Vector2(960.0, 920.0)
	]
	var m1: Dictionary = {
		"id": "ch10_m1_marina_flash",
		"is_contract": false,
		"is_boss": false,
		"chapter": 10,
		"title": Loc.t("ch10_m1_title"),
		"start": Vector2(952.0, 932.0),
		"cash": 150000,
		"xp": 16500,
		"bonus_turf_zone": "B5",
		"bonus_turf_gain": 35,
		"color": col_ch10,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch10_elena_b5",
					"role": "elena",
					"pos": Vector3(952.0, 0.05, 932.0),
					"yaw": -0.45,
					"accent_color": col_ch10,
					"car_id": "gtr_r34",
					"car_offset": Vector3(3.4, 0.0, 0.5),
					"car_yaw_offset": 0.24,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch10_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch10_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch10_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch10_m1_d3")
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
				"dialog_id": "ch10_m1_post",
				"lines": [
					_line("DANTE", "boss", "ch10_role_boss", "ch10_m1_d4", col_dante),
					_line("ELENA", "elena", "story_role_elena", "ch10_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch10_major_sub_fmt") % [1, "B5", 35, 150000, 16500])

	# --- MAJOR 2: Palm Cove Burnout (On-Foot Vex at B6 -> 1450 Drift -> Wet 1v1 vs Showdown Ace) ---
	var m2_race_pts: Array[Vector2] = [
		Vector2(2420.0, 1380.0),
		Vector2(2420.0, 920.0),
		Vector2(1500.0, 920.0),
		Vector2(1500.0, 1860.0),
		Vector2(2420.0, 1860.0)
	]
	var m2: Dictionary = {
		"id": "ch10_m2_palm_cove_burn",
		"is_contract": false,
		"is_boss": false,
		"chapter": 10,
		"title": Loc.t("ch10_m2_title"),
		"start": Vector2(1952.0, 1392.0),
		"cash": 175000,
		"xp": 19500,
		"bonus_turf_zone": "B6",
		"bonus_turf_gain": 40,
		"color": col_ch10,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch10_vex_b6",
					"role": "vex",
					"pos": Vector3(1952.0, 0.05, 1392.0),
					"yaw": -0.4,
					"accent_color": Color(0.20, 0.90, 0.98),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch10_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch10_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch10_m2_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(1960.0, 1380.0)],
				"target_drift": 1450,
				"time": 95.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m2_mid",
				"lines": [
					_line("SHOWDOWN ACE", "crew", "ch10_role_ace", "ch10_m2_d3", col_dante),
					_line("VEX", "vex", "story_role_vex", "ch10_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "lotus_evora_s",
				"racer_name": "SHOWDOWN ACE",
				"accent_color": col_dante,
				"player_grid": Vector2(1980.0, 1376.0),
				"rival_grid": Vector2(1980.0, 1384.0),
				"points": m2_race_pts,
				"laps": 1,
				"time": 165.0,
				"top_speed_kmh": 352.0,
				"accel_mps2": 35.4,
				"force_weather": GameConfig.WeatherMode.HUJAN_RENYAI
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch10_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch10_m1_marina_flash", Loc.t("ch10_major_sub_fmt") % [2, "B6", 40, 175000, 19500])

	# --- MAJOR 3: Lagoon Intercept (Meet Det. Vance at B7 -> Sweep 5 Nitrous Stashes -> 3-Star Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(2420.0, 1380.0),
		Vector2(2420.0, 920.0),
		Vector2(3420.0, 920.0),
		Vector2(3420.0, 1380.0),
		Vector2(3420.0, 1860.0)
	]
	var m3: Dictionary = {
		"id": "ch10_m3_lagoon_intercept",
		"is_contract": false,
		"is_boss": false,
		"chapter": 10,
		"title": Loc.t("ch10_m3_title"),
		"start": Vector2(2912.0, 1392.0),
		"cash": 200000,
		"xp": 22500,
		"bonus_turf_zone": "B7",
		"bonus_turf_gain": 45,
		"color": col_ch10,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch10_vance_b7",
					"role": "vance",
					"variant_idx": 0,
					"pos": Vector3(2912.0, 0.05, 1392.0),
					"yaw": 0.5,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch10_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch10_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch10_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch10_m3_d3")
				]
			},
			{
				"type": "delivery",
				"points": m3_pts,
				"time": 175.0,
				"prompt_key": "story_stage_delivery"
			},
			{
				"type": "getaway",
				"heat": 275.0,
				"stars_label": 3,
				"time": 165.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch10_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch10_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch10_m2_palm_cove_burn", Loc.t("ch10_major_sub_fmt") % [3, "B7", 45, 200000, 22500])

	# --- MAJOR 4: East Bay Thunder (Meet Elena at B8 -> Heavy Rain 1v1 vs Rei's Skyline GT-R R34) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(4420.0, 1380.0),
		Vector2(4420.0, 920.0),
		Vector2(3420.0, 920.0),
		Vector2(3420.0, 1860.0),
		Vector2(4420.0, 1860.0)
	]
	var m4: Dictionary = {
		"id": "ch10_m4_east_bay_thunder",
		"is_contract": false,
		"is_boss": false,
		"chapter": 10,
		"title": Loc.t("ch10_m4_title"),
		"start": Vector2(3432.0, 1392.0),
		"cash": 230000,
		"xp": 26000,
		"bonus_turf_zone": "B8",
		"bonus_turf_gain": 45,
		"color": col_ch10,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch10_elena_b8",
					"role": "elena",
					"pos": Vector3(3432.0, 0.05, 1392.0),
					"yaw": -1.0,
					"accent_color": col_ch10,
					"car_id": "gtr_r34",
					"car_offset": Vector3(3.4, 0.0, -0.5),
					"car_yaw_offset": 0.22,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch10_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch10_m4_d1"),
					_line("REI", "crew", "ch10_role_rei", "ch10_m4_d2", col_dante)
				]
			},
			{
				"type": "crew_race",
				"car_id": "gtr_r34",
				"racer_name": "REI (GT-R R34)",
				"accent_color": col_dante,
				"player_grid": Vector2(3465.0, 1376.0),
				"rival_grid": Vector2(3465.0, 1384.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 165.0,
				"top_speed_kmh": 365.0,
				"accel_mps2": 36.8,
				"force_weather": GameConfig.WeatherMode.HUJAN_LEBAT
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m4_post",
				"lines": [
					_line("DANTE", "boss", "ch10_role_boss", "ch10_m4_d3", col_dante),
					_line("VEX", "vex", "story_role_vex", "ch10_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch10_m3_lagoon_intercept", Loc.t("ch10_major_sub_fmt") % [4, "B8", 45, 230000, 26000])

	# --- MAJOR 5: Showdown Kings Gauntlet (On-Foot Vex at B5/B6 -> 4-Zone Midnight Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(2420.0, 920.0),
		Vector2(4420.0, 920.0),
		Vector2(4420.0, 1860.0),
		Vector2(2420.0, 1860.0),
		Vector2(420.0, 1860.0),
		Vector2(420.0, 920.0)
	]
	var m5: Dictionary = {
		"id": "ch10_m5_showdown_gauntlet",
		"is_contract": false,
		"is_boss": false,
		"chapter": 10,
		"title": Loc.t("ch10_m5_title"),
		"start": Vector2(1512.0, 932.0),
		"cash": 265000,
		"xp": 30000,
		"bonus_turf_zone": "B5",
		"bonus_turf_gain": 35,
		"color": col_dante,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch10_vex_gauntlet",
					"role": "vex",
					"pos": Vector3(1512.0, 0.05, 932.0),
					"yaw": 0.0,
					"accent_color": col_dante,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch10_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch10_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch10_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 255.0,
				"force_weather": GameConfig.WeatherMode.TENGAH_MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 290.0,
				"stars_label": 3,
				"time": 165.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch10_m5_post",
				"lines": [
					_line("DANTE", "boss", "ch10_role_boss", "ch10_m5_d3", col_dante),
					_line("VEX", "vex", "story_role_vex", "ch10_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch10_m4_east_bay_thunder", Loc.t("ch10_major_sub_fmt") % [5, "B5", 35, 265000, 30000])

	# ==========================================================================
	# 3 CHAPTER 10 SIDE MISSIONS (Open anytime in Ch10 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(1500.0, 920.0),
		Vector2(2420.0, 920.0),
		Vector2(2420.0, 1860.0),
		Vector2(1500.0, 1860.0)
	]
	var s1: Dictionary = {
		"id": "ch10_s1_palm_cove_parts",
		"is_contract": false,
		"is_boss": false,
		"chapter": 10,
		"title": Loc.t("ch10_s1_title"),
		"start": Vector2(1960.0, 1380.0),
		"cash": 88000,
		"xp": 9800,
		"bonus_turf_zone": "B6",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch10_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch10_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 140.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch10_side_sub_fmt") % ["B6", 35, 88000, 9800])

	var s2_pts: Array[Vector2] = [
		Vector2(2420.0, 920.0),
		Vector2(3420.0, 920.0),
		Vector2(3420.0, 1860.0),
		Vector2(2420.0, 1860.0)
	]
	var s2: Dictionary = {
		"id": "ch10_s2_lagoon_sprint",
		"is_contract": false,
		"is_boss": false,
		"chapter": 10,
		"title": Loc.t("ch10_s2_title"),
		"start": Vector2(2920.0, 1380.0),
		"cash": 96000,
		"xp": 10800,
		"bonus_turf_zone": "B7",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch10_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch10_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 140.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch10_side_sub_fmt") % ["B7", 35, 96000, 10800])

	var s3: Dictionary = {
		"id": "ch10_s3_east_bay_drift",
		"is_contract": false,
		"is_boss": false,
		"chapter": 10,
		"title": Loc.t("ch10_s3_title"),
		"start": Vector2(3920.0, 1380.0),
		"cash": 105000,
		"xp": 11800,
		"bonus_turf_zone": "B8",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch10_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch10_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(3920.0, 1380.0)],
				"time": 125.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(3920.0, 1380.0)],
				"target_drift": 1420,
				"time": 95.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch10_side_sub_fmt") % ["B8", 35, 105000, 11800])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out


# ==============================================================================
# CHAPTER 11: APEX GUARD (Zones P1, P2, P3, P4 | Boss: ZANE - Murcielago -> GT-R R35)
#   - Penultimate Chapter: 5 Multi-Stage Major Missions (ch11_m1 .. ch11_m5)
#   - 3 Bonus Side Missions (ch11_s1 .. ch11_s3)
# ==============================================================================
static func _build_chapter_11_missions() -> Array[Dictionary]:
	var col_ch11 := Color(1.0, 0.58, 0.12)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_zane := Color(1.0, 0.44, 0.06)

	# --- MAJOR 1: Cape Sentinel (Meet Elena + Murcielago at P1 -> Midnight Lighthouse Sprint -> Zane Radio) ---
	var m1_pts: Array[Vector2] = [
		Vector2(-3420.0, 1860.0),
		Vector2(-3420.0, 2740.0),
		Vector2(-2420.0, 2740.0),
		Vector2(-2420.0, 2320.0),
		Vector2(-2920.0, 2320.0)
	]
	var m1: Dictionary = {
		"id": "ch11_m1_cape_sentinel",
		"is_contract": false,
		"is_boss": false,
		"chapter": 11,
		"title": Loc.t("ch11_m1_title"),
		"start": Vector2(-2432.0, 1872.0),
		"cash": 210000,
		"xp": 23000,
		"bonus_turf_zone": "P1",
		"bonus_turf_gain": 35,
		"color": col_ch11,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch11_elena_p1",
					"role": "elena",
					"pos": Vector3(-2432.0, 0.05, 1872.0),
					"yaw": 0.45,
					"accent_color": col_ch11,
					"car_id": "lamborghini_murcielago_lp640",
					"car_offset": Vector3(-3.6, 0.0, 0.5),
					"car_yaw_offset": -0.24,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch11_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch11_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch11_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch11_m1_d3")
				]
			},
			{
				"type": "sprint",
				"points": m1_pts,
				"time": 140.0,
				"force_weather": GameConfig.WeatherMode.MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m1_post",
				"lines": [
					_line("ZANE", "boss", "ch11_role_boss", "ch11_m1_d4", col_zane),
					_line("ELENA", "elena", "story_role_elena", "ch11_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch11_major_sub_fmt") % [1, "P1", 35, 210000, 23000])

	# --- MAJOR 2: Coral Cliff Roar (On-Foot Vex at P2 -> 1550 Drift -> Wet 1v1 vs Apex Vanguard Murcielago) ---
	var m2_race_pts: Array[Vector2] = [
		Vector2(-1420.0, 2320.0),
		Vector2(-1420.0, 1860.0),
		Vector2(-2420.0, 1860.0),
		Vector2(-2420.0, 2740.0),
		Vector2(-1420.0, 2740.0)
	]
	var m2: Dictionary = {
		"id": "ch11_m2_coral_cliff_drift",
		"is_contract": false,
		"is_boss": false,
		"chapter": 11,
		"title": Loc.t("ch11_m2_title"),
		"start": Vector2(-1912.0, 2332.0),
		"cash": 245000,
		"xp": 27000,
		"bonus_turf_zone": "P2",
		"bonus_turf_gain": 40,
		"color": col_ch11,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch11_vex_p2",
					"role": "vex",
					"pos": Vector3(-1912.0, 0.05, 2332.0),
					"yaw": -0.4,
					"accent_color": Color(0.20, 0.90, 0.98),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch11_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch11_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch11_m2_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(-1920.0, 2320.0)],
				"target_drift": 1550,
				"time": 95.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m2_mid",
				"lines": [
					_line("APEX VANGUARD", "crew", "ch11_role_vanguard", "ch11_m2_d3", col_zane),
					_line("VEX", "vex", "story_role_vex", "ch11_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "lamborghini_murcielago_lp640",
				"racer_name": "APEX VANGUARD (V12)",
				"accent_color": col_zane,
				"player_grid": Vector2(-1900.0, 2316.0),
				"rival_grid": Vector2(-1900.0, 2324.0),
				"points": m2_race_pts,
				"laps": 1,
				"time": 160.0,
				"top_speed_kmh": 376.0,
				"accel_mps2": 38.0,
				"force_weather": GameConfig.WeatherMode.HUJAN_RENYAI
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch11_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch11_m1_cape_sentinel", Loc.t("ch11_major_sub_fmt") % [2, "P2", 40, 245000, 27000])

	# --- MAJOR 3: Ridge Lockdown (Meet Det. Vance at P3 -> Sweep 5 Security Relays -> 3-Star Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(-1420.0, 2320.0),
		Vector2(-1420.0, 1860.0),
		Vector2(-420.0, 1860.0),
		Vector2(-420.0, 2320.0),
		Vector2(-420.0, 2740.0)
	]
	var m3: Dictionary = {
		"id": "ch11_m3_ridge_lockdown",
		"is_contract": false,
		"is_boss": false,
		"chapter": 11,
		"title": Loc.t("ch11_m3_title"),
		"start": Vector2(-952.0, 2332.0),
		"cash": 280000,
		"xp": 31000,
		"bonus_turf_zone": "P3",
		"bonus_turf_gain": 45,
		"color": col_ch11,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch11_vance_p3",
					"role": "vance",
					"variant_idx": 1,
					"pos": Vector3(-952.0, 0.05, 2332.0),
					"yaw": 0.55,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch11_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch11_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch11_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch11_m3_d3")
				]
			},
			{
				"type": "delivery",
				"points": m3_pts,
				"time": 170.0,
				"prompt_key": "story_stage_delivery"
			},
			{
				"type": "getaway",
				"heat": 305.0,
				"stars_label": 3,
				"time": 165.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch11_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch11_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch11_m2_coral_cliff_drift", Loc.t("ch11_major_sub_fmt") % [3, "P3", 45, 280000, 31000])

	# --- MAJOR 4: Sunset Apex Storm (Meet Elena + GT-R R35 at P4 -> Heavy Rain 1v1 vs Kai's GT-R R35) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(420.0, 2320.0),
		Vector2(420.0, 1860.0),
		Vector2(-420.0, 1860.0),
		Vector2(-420.0, 2740.0),
		Vector2(420.0, 2740.0)
	]
	var m4: Dictionary = {
		"id": "ch11_m4_sunset_apex",
		"is_contract": false,
		"is_boss": false,
		"chapter": 11,
		"title": Loc.t("ch11_m4_title"),
		"start": Vector2(-408.0, 2332.0),
		"cash": 320000,
		"xp": 35500,
		"bonus_turf_zone": "P4",
		"bonus_turf_gain": 45,
		"color": col_ch11,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch11_elena_p4",
					"role": "elena",
					"pos": Vector3(-408.0, 0.05, 2332.0),
					"yaw": -1.0,
					"accent_color": col_ch11,
					"car_id": "gtr_r35",
					"car_offset": Vector3(3.5, 0.0, -0.5),
					"car_yaw_offset": 0.22,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch11_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch11_m4_d1"),
					_line("KAI", "crew", "ch11_role_kai", "ch11_m4_d2", col_zane)
				]
			},
			{
				"type": "crew_race",
				"car_id": "gtr_r35",
				"racer_name": "KAI (GT-R R35)",
				"accent_color": col_zane,
				"player_grid": Vector2(-375.0, 2316.0),
				"rival_grid": Vector2(-375.0, 2324.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 160.0,
				"top_speed_kmh": 386.0,
				"accel_mps2": 39.2,
				"force_weather": GameConfig.WeatherMode.HUJAN_LEBAT
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m4_post",
				"lines": [
					_line("ZANE", "boss", "ch11_role_boss", "ch11_m4_d3", col_zane),
					_line("VEX", "vex", "story_role_vex", "ch11_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch11_m3_ridge_lockdown", Loc.t("ch11_major_sub_fmt") % [4, "P4", 45, 320000, 35500])

	# --- MAJOR 5: Apex Guard Gauntlet (On-Foot Vex at P2/P3 -> 4-Zone Peninsula Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(-420.0, 1860.0),
		Vector2(420.0, 1860.0),
		Vector2(420.0, 2740.0),
		Vector2(-1420.0, 2740.0),
		Vector2(-3420.0, 2740.0),
		Vector2(-3420.0, 1860.0)
	]
	var m5: Dictionary = {
		"id": "ch11_m5_guard_gauntlet",
		"is_contract": false,
		"is_boss": false,
		"chapter": 11,
		"title": Loc.t("ch11_m5_title"),
		"start": Vector2(-1408.0, 1872.0),
		"cash": 375000,
		"xp": 42000,
		"bonus_turf_zone": "P1",
		"bonus_turf_gain": 35,
		"color": col_zane,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch11_vex_gauntlet",
					"role": "vex",
					"pos": Vector3(-1408.0, 0.05, 1872.0),
					"yaw": 0.0,
					"accent_color": col_zane,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch11_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch11_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch11_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 245.0,
				"force_weather": GameConfig.WeatherMode.TENGAH_MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 325.0,
				"stars_label": 3,
				"time": 170.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch11_m5_post",
				"lines": [
					_line("ZANE", "boss", "ch11_role_boss", "ch11_m5_d3", col_zane),
					_line("VEX", "vex", "story_role_vex", "ch11_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch11_m4_sunset_apex", Loc.t("ch11_major_sub_fmt") % [5, "P1", 35, 375000, 42000])

	# ==========================================================================
	# 3 CHAPTER 11 SIDE MISSIONS (Open anytime in Ch11 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(-2420.0, 1860.0),
		Vector2(-1420.0, 1860.0),
		Vector2(-1420.0, 2740.0),
		Vector2(-2420.0, 2740.0)
	]
	var s1: Dictionary = {
		"id": "ch11_s1_coral_carbon_run",
		"is_contract": false,
		"is_boss": false,
		"chapter": 11,
		"title": Loc.t("ch11_s1_title"),
		"start": Vector2(-1920.0, 2320.0),
		"cash": 125000,
		"xp": 13500,
		"bonus_turf_zone": "P2",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch11_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch11_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 135.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch11_side_sub_fmt") % ["P2", 35, 125000, 13500])

	var s2_pts: Array[Vector2] = [
		Vector2(-1420.0, 1860.0),
		Vector2(-420.0, 1860.0),
		Vector2(-420.0, 2740.0),
		Vector2(-1420.0, 2740.0)
	]
	var s2: Dictionary = {
		"id": "ch11_s2_ridge_time_attack",
		"is_contract": false,
		"is_boss": false,
		"chapter": 11,
		"title": Loc.t("ch11_s2_title"),
		"start": Vector2(-960.0, 2320.0),
		"cash": 138000,
		"xp": 15000,
		"bonus_turf_zone": "P3",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch11_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch11_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 135.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch11_side_sub_fmt") % ["P3", 35, 138000, 15000])

	var s3: Dictionary = {
		"id": "ch11_s3_sunset_drift_king",
		"is_contract": false,
		"is_boss": false,
		"chapter": 11,
		"title": Loc.t("ch11_s3_title"),
		"start": Vector2(160.0, 2320.0),
		"cash": 150000,
		"xp": 16500,
		"bonus_turf_zone": "P4",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch11_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch11_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(160.0, 2320.0)],
				"time": 125.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(160.0, 2320.0)],
				"target_drift": 1520,
				"time": 95.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch11_side_sub_fmt") % ["P4", 35, 150000, 16500])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out
