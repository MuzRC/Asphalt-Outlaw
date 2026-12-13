extends RefCounted

# Phase S5a — Act 4 Finale Storyline Campaign Pack (Chapter 10: Showdown Kings)
# Structured cleanly for expansion: Fasa S5b will append Chapter 11 (Apex Guard)
# and Fasa S5c will append Chapter 12 (Crown of Asphalt — Grand Finale) here.
# Every coordinate sits strictly on verified flat expressways in WorldMapData (y = 0.0).
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")


static func get_chapter_missions(chapter_num: int) -> Array[Dictionary]:
	if chapter_num == 10:
		return _build_chapter_10_missions()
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
