extends RefCounted

# Phase S3c — Complete Act 2 Storyline Campaign Pack (Ch 4 Iron Haulers + Ch 5 Highway V8 + Ch 6 Chrome Outlaws)
# Act 2 Complete! Act 3 (Chapters 7-9) will live cleanly in scripts/story/StoryAct3.gd.
# Every coordinate sits strictly on verified flat expressways in WorldMapData (y = 0.0).
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")


static func get_chapter_missions(chapter_num: int) -> Array[Dictionary]:
	if chapter_num == 4:
		return _build_chapter_4_missions()
	if chapter_num == 5:
		return _build_chapter_5_missions()
	if chapter_num == 6:
		return _build_chapter_6_missions()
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
# CHAPTER 4: IRON HAULERS (Zones N1, N2, M1, M2 | Boss: TORQUE - F-150 Raptor)
#   - Act 2 Opener: 5 Multi-Stage Major Missions (ch04_m1 .. ch04_m5)
#   - 3 Bonus Side Missions (ch04_s1 .. ch04_s3)
# ==============================================================================
static func _build_chapter_4_missions() -> Array[Dictionary]:
	var col_ch4 := Color(0.94, 0.74, 0.16)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_torque := Color(0.98, 0.58, 0.10)

	# --- MAJOR 1: Dam Expressway Toll (Meet Elena at N1 -> Dam Perimeter Sprint -> Radio Taunt) ---
	var m1_pts: Array[Vector2] = [
		Vector2(-3420.0, -420.0),
		Vector2(-3420.0, -1420.0),
		Vector2(-2420.0, -1420.0),
		Vector2(-2420.0, -420.0)
	]
	var m1: Dictionary = {
		"id": "ch04_m1_dam_toll",
		"is_contract": false,
		"is_boss": false,
		"chapter": 4,
		"title": Loc.t("ch4_m1_title"),
		"start": Vector2(-2432.0, -432.0),
		"cash": 22000,
		"xp": 2800,
		"bonus_turf_zone": "N1",
		"bonus_turf_gain": 35,
		"color": col_ch4,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch4_elena_n1",
					"role": "elena",
					"pos": Vector3(-2432.0, 0.05, -432.0),
					"yaw": 0.45,
					"accent_color": col_ch4,
					"car_id": "ford_f150_raptor_2010",
					"car_offset": Vector3(-3.4, 0.0, -0.5),
					"car_yaw_offset": -0.22,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch4_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch4_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch4_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch4_m1_d3")
				]
			},
			{
				"type": "sprint",
				"points": m1_pts,
				"time": 150.0,
				"force_weather": -1,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m1_post",
				"lines": [
					_line("TORQUE", "boss", "ch4_role_boss", "ch4_m1_d4", col_torque),
					_line("ELENA", "elena", "story_role_elena", "ch4_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch4_major_sub_fmt") % [1, "N1", 35, 22000, 2800])

	# --- MAJOR 2: Quarry Thunder (On-Foot Vex at N2 -> Freight Sweep -> 1v1 vs Kenworth W900 Rig) ---
	var m2_deliv_pts: Array[Vector2] = [
		Vector2(-1420.0, -1420.0),
		Vector2(-2420.0, -1420.0),
		Vector2(-2420.0, -420.0),
		Vector2(-1420.0, -420.0)
	]
	var m2_race_pts: Array[Vector2] = [
		Vector2(-2420.0, -420.0),
		Vector2(-2420.0, -1420.0),
		Vector2(-1420.0, -1420.0),
		Vector2(-1420.0, -420.0)
	]
	var m2: Dictionary = {
		"id": "ch04_m2_quarry_thunder",
		"is_contract": false,
		"is_boss": false,
		"chapter": 4,
		"title": Loc.t("ch4_m2_title"),
		"start": Vector2(-1432.0, -948.0),
		"cash": 26000,
		"xp": 3300,
		"bonus_turf_zone": "N2",
		"bonus_turf_gain": 40,
		"color": col_ch4,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch4_vex_n2",
					"role": "vex",
					"pos": Vector3(-1432.0, 0.05, -948.0),
					"yaw": -0.4,
					"accent_color": Color(0.20, 0.90, 0.98),
					"car_id": "kenworth_w900",
					"car_offset": Vector3(-4.2, 0.0, -0.6),
					"car_yaw_offset": 0.18,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch4_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch4_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch4_m2_d2")
				]
			},
			{
				"type": "delivery",
				"points": m2_deliv_pts,
				"time": 165.0,
				"prompt_key": "story_stage_delivery"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m2_mid",
				"lines": [
					_line("IRON RIG", "crew", "ch4_role_rig", "ch4_m2_d3", col_torque),
					_line("VEX", "vex", "story_role_vex", "ch4_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "kenworth_w900",
				"racer_name": "IRON RIG (W900)",
				"accent_color": col_torque,
				"player_grid": Vector2(-1460.0, -424.0),
				"rival_grid": Vector2(-1460.0, -416.0),
				"points": m2_race_pts,
				"laps": 1,
				"time": 175.0,
				"top_speed_kmh": 228.0,
				"accel_mps2": 21.0,
				"force_weather": -1
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch4_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch04_m1_dam_toll", Loc.t("ch4_major_sub_fmt") % [2, "N2", 40, 26000, 3300])

	# --- MAJOR 3: Gorge Contraband (Meet Det. Vance at M1 -> Sweep 5 Logging Stashes -> 3-Star Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(-3420.0, -1420.0),
		Vector2(-3420.0, -1960.0),
		Vector2(-3420.0, -2420.0),
		Vector2(-2420.0, -2420.0),
		Vector2(-2420.0, -1960.0)
	]
	var m3: Dictionary = {
		"id": "ch04_m3_gorge_contraband",
		"is_contract": false,
		"is_boss": false,
		"chapter": 4,
		"title": Loc.t("ch4_m3_title"),
		"start": Vector2(-2432.0, -1432.0),
		"cash": 30000,
		"xp": 3800,
		"bonus_turf_zone": "M1",
		"bonus_turf_gain": 45,
		"color": col_ch4,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch4_vance_m1",
					"role": "vance",
					"variant_idx": 0,
					"pos": Vector3(-2432.0, 0.05, -1432.0),
					"yaw": 0.5,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch4_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch4_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch4_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch4_m3_d3")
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
				"heat": 165.0,
				"stars_label": 3,
				"time": 145.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch4_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch4_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch04_m2_quarry_thunder", Loc.t("ch4_major_sub_fmt") % [3, "M1", 45, 30000, 3800])

	# --- MAJOR 4: Ironstone Thunder (Meet Elena at M2 -> 900 Drift -> Heavy Fog 1v1 vs Diesel's Raptor) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(-1420.0, -1960.0),
		Vector2(-1420.0, -2420.0),
		Vector2(-2420.0, -2420.0),
		Vector2(-2420.0, -1420.0),
		Vector2(-1420.0, -1420.0)
	]
	var m4: Dictionary = {
		"id": "ch04_m4_ironstone_duel",
		"is_contract": false,
		"is_boss": false,
		"chapter": 4,
		"title": Loc.t("ch4_m4_title"),
		"start": Vector2(-1920.0, -1948.0),
		"cash": 34000,
		"xp": 4300,
		"bonus_turf_zone": "M2",
		"bonus_turf_gain": 45,
		"color": col_ch4,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch4_elena_m2",
					"role": "elena",
					"pos": Vector3(-1920.0, 0.05, -1948.0),
					"yaw": -0.8,
					"accent_color": col_ch4,
					"car_id": "ford_f150_raptor_2010",
					"car_offset": Vector3(3.5, 0.0, -0.5),
					"car_yaw_offset": 0.25,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch4_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch4_m4_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch4_m4_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(-1920.0, -1960.0)],
				"target_drift": 900,
				"time": 90.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m4_mid",
				"lines": [
					_line("DIESEL", "crew", "ch4_role_diesel", "ch4_m4_d3", col_torque),
					_line("ELENA", "elena", "story_role_elena", "ch4_m4_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "ford_f150_raptor_2010",
				"racer_name": "DIESEL (RAPTOR)",
				"accent_color": col_torque,
				"player_grid": Vector2(-1900.0, -1964.0),
				"rival_grid": Vector2(-1900.0, -1956.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 185.0,
				"top_speed_kmh": 242.0,
				"accel_mps2": 22.5,
				"force_weather": GameConfig.WeatherMode.KABUS_TEBAL
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m4_post",
				"lines": [
					_line("TORQUE", "boss", "ch4_role_boss", "ch4_m4_d5", col_torque),
					_line("VEX", "vex", "story_role_vex", "ch4_m4_d6")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch04_m3_gorge_contraband", Loc.t("ch4_major_sub_fmt") % [4, "M2", 45, 34000, 4300])

	# --- MAJOR 5: Iron Convoy Gauntlet (On-Foot Vex at N1/M1 -> 4-Zone Night Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(-3420.0, -1420.0),
		Vector2(-3420.0, -2420.0),
		Vector2(-1420.0, -2420.0),
		Vector2(-1420.0, -1420.0),
		Vector2(-1420.0, -420.0),
		Vector2(-2420.0, -420.0)
	]
	var m5: Dictionary = {
		"id": "ch04_m5_convoy_gauntlet",
		"is_contract": false,
		"is_boss": false,
		"chapter": 4,
		"title": Loc.t("ch4_m5_title"),
		"start": Vector2(-2432.0, -1432.0),
		"cash": 40000,
		"xp": 5000,
		"bonus_turf_zone": "N1",
		"bonus_turf_gain": 35,
		"color": col_torque,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch4_vex_gauntlet",
					"role": "vex",
					"pos": Vector3(-2432.0, 0.05, -1432.0),
					"yaw": 0.0,
					"accent_color": col_torque,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch4_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch4_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch4_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 245.0,
				"force_weather": GameConfig.WeatherMode.MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 185.0,
				"stars_label": 3,
				"time": 155.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch4_m5_post",
				"lines": [
					_line("TORQUE", "boss", "ch4_role_boss", "ch4_m5_d3", col_torque),
					_line("VEX", "vex", "story_role_vex", "ch4_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch04_m4_ironstone_duel", Loc.t("ch4_major_sub_fmt") % [5, "N1", 35, 40000, 5000])

	# ==========================================================================
	# 3 CHAPTER 4 SIDE MISSIONS (Open anytime in Ch4 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(-1420.0, -420.0),
		Vector2(-2420.0, -420.0),
		Vector2(-2420.0, -1420.0),
		Vector2(-1420.0, -1420.0)
	]
	var s1: Dictionary = {
		"id": "ch04_s1_quarry_spares",
		"is_contract": false,
		"is_boss": false,
		"chapter": 4,
		"title": Loc.t("ch4_s1_title"),
		"start": Vector2(-1420.0, -960.0),
		"cash": 14500,
		"xp": 1800,
		"bonus_turf_zone": "N2",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch4_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch4_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 145.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch4_side_sub_fmt") % ["N2", 35, 14500, 1800])

	var s2_pts: Array[Vector2] = [
		Vector2(-3420.0, -1960.0),
		Vector2(-3420.0, -2420.0),
		Vector2(-2420.0, -2420.0),
		Vector2(-2420.0, -1420.0)
	]
	var s2: Dictionary = {
		"id": "ch04_s2_gorge_timber_run",
		"is_contract": false,
		"is_boss": false,
		"chapter": 4,
		"title": Loc.t("ch4_s2_title"),
		"start": Vector2(-2920.0, -1960.0),
		"cash": 16000,
		"xp": 2000,
		"bonus_turf_zone": "M1",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch4_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch4_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 145.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch4_side_sub_fmt") % ["M1", 35, 16000, 2000])

	var s3: Dictionary = {
		"id": "ch04_s3_ironstone_drift",
		"is_contract": false,
		"is_boss": false,
		"chapter": 4,
		"title": Loc.t("ch4_s3_title"),
		"start": Vector2(-1920.0, -1960.0),
		"cash": 17500,
		"xp": 2200,
		"bonus_turf_zone": "M2",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch4_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch4_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(-1920.0, -1960.0)],
				"time": 125.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(-1920.0, -1960.0)],
				"target_drift": 880,
				"time": 85.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch4_side_sub_fmt") % ["M2", 35, 17500, 2200])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out


# ==============================================================================
# CHAPTER 5: HIGHWAY V8 (Zones M3, M4, M5, M6 | Boss: VEGA - Ford Mustang GT '03)
#   - 5 Multi-Stage Major Missions (ch05_m1 .. ch05_m5)
#   - 3 Bonus Side Missions (ch05_s1 .. ch05_s3)
# ==============================================================================
static func _build_chapter_5_missions() -> Array[Dictionary]:
	var col_ch5 := Color(0.98, 0.28, 0.24)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_vega := Color(1.0, 0.20, 0.16)

	# --- MAJOR 1: Corridor Burnout (Meet Elena at M3 -> Night Freight Corridor Sprint -> Vega Radio) ---
	var m1_pts: Array[Vector2] = [
		Vector2(-1420.0, -1960.0),
		Vector2(-1420.0, -2420.0),
		Vector2(-420.0, -2420.0),
		Vector2(-420.0, -1420.0),
		Vector2(-960.0, -1420.0)
	]
	var m1: Dictionary = {
		"id": "ch05_m1_freight_burn",
		"is_contract": false,
		"is_boss": false,
		"chapter": 5,
		"title": Loc.t("ch5_m1_title"),
		"start": Vector2(-952.0, -1948.0),
		"cash": 32000,
		"xp": 3800,
		"bonus_turf_zone": "M3",
		"bonus_turf_gain": 35,
		"color": col_ch5,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch5_elena_m3",
					"role": "elena",
					"pos": Vector3(-952.0, 0.05, -1948.0),
					"yaw": 0.4,
					"accent_color": col_ch5,
					"car_id": "ford_mustang_gt_2003",
					"car_offset": Vector3(3.4, 0.0, -0.5),
					"car_yaw_offset": 0.24,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch5_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch5_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch5_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch5_m1_d3")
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
				"dialog_id": "ch5_m1_post",
				"lines": [
					_line("VEGA", "boss", "ch5_role_boss", "ch5_m1_d4", col_vega),
					_line("ELENA", "elena", "story_role_elena", "ch5_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch5_major_sub_fmt") % [1, "M3", 35, 32000, 3800])

	# --- MAJOR 2: Crossroads Roar (On-Foot Vex at M4 -> 980 Drift -> 1v1 vs V8 Striker Mustang GT '03) ---
	var m2_race_pts: Array[Vector2] = [
		Vector2(420.0, -1960.0),
		Vector2(420.0, -2420.0),
		Vector2(-420.0, -2420.0),
		Vector2(-420.0, -1420.0),
		Vector2(420.0, -1420.0)
	]
	var m2: Dictionary = {
		"id": "ch05_m2_crossroads_roar",
		"is_contract": false,
		"is_boss": false,
		"chapter": 5,
		"title": Loc.t("ch5_m2_title"),
		"start": Vector2(148.0, -1948.0),
		"cash": 38000,
		"xp": 4400,
		"bonus_turf_zone": "M4",
		"bonus_turf_gain": 40,
		"color": col_ch5,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch5_vex_m4",
					"role": "vex",
					"pos": Vector3(148.0, 0.05, -1948.0),
					"yaw": -0.35,
					"accent_color": Color(0.20, 0.90, 0.98),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch5_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch5_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch5_m2_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(160.0, -1960.0)],
				"target_drift": 980,
				"time": 90.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m2_mid",
				"lines": [
					_line("V8 STRIKER", "crew", "ch5_role_striker", "ch5_m2_d3", col_vega),
					_line("VEX", "vex", "story_role_vex", "ch5_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "ford_mustang_gt_2003",
				"racer_name": "V8 STRIKER",
				"accent_color": col_vega,
				"player_grid": Vector2(180.0, -1964.0),
				"rival_grid": Vector2(180.0, -1956.0),
				"points": m2_race_pts,
				"laps": 1,
				"time": 175.0,
				"top_speed_kmh": 248.0,
				"accel_mps2": 23.4,
				"force_weather": -1
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch5_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch05_m1_freight_burn", Loc.t("ch5_major_sub_fmt") % [2, "M4", 40, 38000, 4400])

	# --- MAJOR 3: Greenwood Sweep (Meet Det. Vance at M5 -> Intercept 5 V8 Blower Drops -> 3-Star Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(420.0, -1960.0),
		Vector2(420.0, -2420.0),
		Vector2(1500.0, -2420.0),
		Vector2(1500.0, -1960.0),
		Vector2(1500.0, -1420.0)
	]
	var m3: Dictionary = {
		"id": "ch05_m3_greenwood_raid",
		"is_contract": false,
		"is_boss": false,
		"chapter": 5,
		"title": Loc.t("ch5_m3_title"),
		"start": Vector2(952.0, -1948.0),
		"cash": 44000,
		"xp": 5100,
		"bonus_turf_zone": "M5",
		"bonus_turf_gain": 45,
		"color": col_ch5,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch5_vance_m5",
					"role": "vance",
					"variant_idx": 1,
					"pos": Vector3(952.0, 0.05, -1948.0),
					"yaw": 0.55,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch5_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch5_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch5_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch5_m3_d3")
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
				"heat": 175.0,
				"stars_label": 3,
				"time": 150.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch5_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch5_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch05_m2_crossroads_roar", Loc.t("ch5_major_sub_fmt") % [3, "M5", 45, 44000, 5100])

	# --- MAJOR 4: Riverbend Midnight Rain (Meet Elena at M6 -> Heavy Rain 1v1 vs Colt's Mustang GT '03) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(2420.0, -1960.0),
		Vector2(2420.0, -2420.0),
		Vector2(1500.0, -2420.0),
		Vector2(1500.0, -1420.0),
		Vector2(2420.0, -1420.0)
	]
	var m4: Dictionary = {
		"id": "ch05_m4_riverbend_rain",
		"is_contract": false,
		"is_boss": false,
		"chapter": 5,
		"title": Loc.t("ch5_m4_title"),
		"start": Vector2(1512.0, -1948.0),
		"cash": 50000,
		"xp": 5800,
		"bonus_turf_zone": "M6",
		"bonus_turf_gain": 45,
		"color": col_ch5,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch5_elena_m6",
					"role": "elena",
					"pos": Vector3(1512.0, 0.05, -1948.0),
					"yaw": -1.1,
					"accent_color": col_ch5,
					"car_id": "ford_mustang_gt_2003",
					"car_offset": Vector3(3.4, 0.0, -0.5),
					"car_yaw_offset": 0.22,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch5_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch5_m4_d1"),
					_line("COLT", "crew", "ch5_role_colt", "ch5_m4_d2", col_vega)
				]
			},
			{
				"type": "crew_race",
				"car_id": "ford_mustang_gt_2003",
				"racer_name": "COLT (MUSTANG GT)",
				"accent_color": col_vega,
				"player_grid": Vector2(1545.0, -1964.0),
				"rival_grid": Vector2(1545.0, -1956.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 180.0,
				"top_speed_kmh": 262.0,
				"accel_mps2": 24.8,
				"force_weather": GameConfig.WeatherMode.HUJAN_LEBAT
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m4_post",
				"lines": [
					_line("VEGA", "boss", "ch5_role_boss", "ch5_m4_d3", col_vega),
					_line("VEX", "vex", "story_role_vex", "ch5_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch05_m3_greenwood_raid", Loc.t("ch5_major_sub_fmt") % [4, "M6", 45, 50000, 5800])

	# --- MAJOR 5: Highway V8 Gauntlet (On-Foot Vex at M3/M4 -> 4-Zone Midnight Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(-420.0, -2420.0),
		Vector2(1500.0, -2420.0),
		Vector2(2420.0, -1960.0),
		Vector2(2420.0, -1420.0),
		Vector2(420.0, -1420.0),
		Vector2(-1420.0, -1420.0)
	]
	var m5: Dictionary = {
		"id": "ch05_m5_v8_gauntlet",
		"is_contract": false,
		"is_boss": false,
		"chapter": 5,
		"title": Loc.t("ch5_m5_title"),
		"start": Vector2(-432.0, -1948.0),
		"cash": 58000,
		"xp": 6800,
		"bonus_turf_zone": "M3",
		"bonus_turf_gain": 35,
		"color": col_vega,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch5_vex_gauntlet",
					"role": "vex",
					"pos": Vector3(-432.0, 0.05, -1948.0),
					"yaw": 0.0,
					"accent_color": col_vega,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch5_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch5_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch5_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 240.0,
				"force_weather": GameConfig.WeatherMode.TENGAH_MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 195.0,
				"stars_label": 3,
				"time": 155.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch5_m5_post",
				"lines": [
					_line("VEGA", "boss", "ch5_role_boss", "ch5_m5_d3", col_vega),
					_line("VEX", "vex", "story_role_vex", "ch5_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch05_m4_riverbend_rain", Loc.t("ch5_major_sub_fmt") % [5, "M3", 35, 58000, 6800])

	# ==========================================================================
	# 3 CHAPTER 5 SIDE MISSIONS (Open anytime in Ch5 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(-420.0, -1420.0),
		Vector2(-420.0, -2420.0),
		Vector2(420.0, -2420.0),
		Vector2(420.0, -1420.0)
	]
	var s1: Dictionary = {
		"id": "ch05_s1_crossroads_parts",
		"is_contract": false,
		"is_boss": false,
		"chapter": 5,
		"title": Loc.t("ch5_s1_title"),
		"start": Vector2(160.0, -1960.0),
		"cash": 20000,
		"xp": 2500,
		"bonus_turf_zone": "M4",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch5_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch5_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 145.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch5_side_sub_fmt") % ["M4", 35, 20000, 2500])

	var s2_pts: Array[Vector2] = [
		Vector2(420.0, -1960.0),
		Vector2(1500.0, -1960.0),
		Vector2(1500.0, -2420.0),
		Vector2(420.0, -2420.0)
	]
	var s2: Dictionary = {
		"id": "ch05_s2_greenwood_sprint",
		"is_contract": false,
		"is_boss": false,
		"chapter": 5,
		"title": Loc.t("ch5_s2_title"),
		"start": Vector2(960.0, -1960.0),
		"cash": 22000,
		"xp": 2750,
		"bonus_turf_zone": "M5",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch5_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch5_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 140.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch5_side_sub_fmt") % ["M5", 35, 22000, 2750])

	var s3: Dictionary = {
		"id": "ch05_s3_riverbend_drift",
		"is_contract": false,
		"is_boss": false,
		"chapter": 5,
		"title": Loc.t("ch5_s3_title"),
		"start": Vector2(1960.0, -1960.0),
		"cash": 24000,
		"xp": 3000,
		"bonus_turf_zone": "M6",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch5_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch5_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(1960.0, -1960.0)],
				"time": 125.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(1960.0, -1960.0)],
				"target_drift": 960,
				"time": 85.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch5_side_sub_fmt") % ["M6", 35, 24000, 3000])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out


# ==============================================================================
# CHAPTER 6: CHROME OUTLAWS (Zones M7, M8, H1, H2 | Boss: BRICK - Plymouth Hemi Cuda)
#   - Act 2 Climax: 5 Multi-Stage Major Missions (ch06_m1 .. ch06_m5)
#   - 3 Bonus Side Missions (ch06_s1 .. ch06_s3)
# ==============================================================================
static func _build_chapter_6_missions() -> Array[Dictionary]:
	var col_ch6 := Color(0.84, 0.48, 0.98)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_brick := Color(0.92, 0.28, 1.0)

	# --- MAJOR 1: Timber Chrome (Meet Elena at M7 -> Night Timber Hills Sprint -> Brick Radio) ---
	var m1_pts: Array[Vector2] = [
		Vector2(3420.0, -1960.0),
		Vector2(3420.0, -2420.0),
		Vector2(2420.0, -2420.0),
		Vector2(2420.0, -1420.0),
		Vector2(2920.0, -1420.0)
	]
	var m1: Dictionary = {
		"id": "ch06_m1_timber_chrome",
		"is_contract": false,
		"is_boss": false,
		"chapter": 6,
		"title": Loc.t("ch6_m1_title"),
		"start": Vector2(2912.0, -1948.0),
		"cash": 45000,
		"xp": 5200,
		"bonus_turf_zone": "M7",
		"bonus_turf_gain": 35,
		"color": col_ch6,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch6_elena_m7",
					"role": "elena",
					"pos": Vector3(2912.0, 0.05, -1948.0),
					"yaw": -0.45,
					"accent_color": col_ch6,
					"car_id": "hemi_cuda",
					"car_offset": Vector3(3.5, 0.0, -0.5),
					"car_yaw_offset": 0.24,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch6_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch6_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch6_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch6_m1_d3")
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
				"dialog_id": "ch6_m1_post",
				"lines": [
					_line("BRICK", "boss", "ch6_role_boss", "ch6_m1_d4", col_brick),
					_line("ELENA", "elena", "story_role_elena", "ch6_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch6_major_sub_fmt") % [1, "M7", 35, 45000, 5200])

	# --- MAJOR 2: Sunrise Gate Burnout (On-Foot Vex at M8 -> 1050 Drift -> 1v1 vs Chrome Bruiser) ---
	var m2_race_pts: Array[Vector2] = [
		Vector2(4420.0, -1960.0),
		Vector2(4420.0, -2420.0),
		Vector2(3420.0, -2420.0),
		Vector2(3420.0, -1420.0),
		Vector2(4420.0, -1420.0)
	]
	var m2: Dictionary = {
		"id": "ch06_m2_sunrise_burnout",
		"is_contract": false,
		"is_boss": false,
		"chapter": 6,
		"title": Loc.t("ch6_m2_title"),
		"start": Vector2(3912.0, -1948.0),
		"cash": 52000,
		"xp": 6000,
		"bonus_turf_zone": "M8",
		"bonus_turf_gain": 40,
		"color": col_ch6,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch6_vex_m8",
					"role": "vex",
					"pos": Vector3(3912.0, 0.05, -1948.0),
					"yaw": -0.4,
					"accent_color": Color(0.20, 0.90, 0.98),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch6_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch6_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch6_m2_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(3920.0, -1960.0)],
				"target_drift": 1050,
				"time": 90.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m2_mid",
				"lines": [
					_line("CHROME BRUISER", "crew", "ch6_role_bruiser", "ch6_m2_d3", col_brick),
					_line("VEX", "vex", "story_role_vex", "ch6_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "ford_mustang_gt_2003",
				"racer_name": "CHROME BRUISER",
				"accent_color": col_brick,
				"player_grid": Vector2(3940.0, -1964.0),
				"rival_grid": Vector2(3940.0, -1956.0),
				"points": m2_race_pts,
				"laps": 1,
				"time": 175.0,
				"top_speed_kmh": 270.0,
				"accel_mps2": 25.8,
				"force_weather": -1
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch6_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch06_m1_timber_chrome", Loc.t("ch6_major_sub_fmt") % [2, "M8", 40, 52000, 6000])

	# --- MAJOR 3: Alpine Contraband (Meet Det. Vance at H1 -> Sweep 5 Highland Drops -> 3-Star Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(-3420.0, -2960.0),
		Vector2(-3420.0, -3420.0),
		Vector2(-2420.0, -3420.0),
		Vector2(-2420.0, -2960.0),
		Vector2(-2420.0, -2420.0)
	]
	var m3: Dictionary = {
		"id": "ch06_m3_alpine_sweep",
		"is_contract": false,
		"is_boss": false,
		"chapter": 6,
		"title": Loc.t("ch6_m3_title"),
		"start": Vector2(-2912.0, -2948.0),
		"cash": 60000,
		"xp": 7000,
		"bonus_turf_zone": "H1",
		"bonus_turf_gain": 45,
		"color": col_ch6,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch6_vance_h1",
					"role": "vance",
					"variant_idx": 2,
					"pos": Vector3(-2912.0, 0.05, -2948.0),
					"yaw": 0.5,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch6_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch6_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch6_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch6_m3_d3")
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
				"heat": 195.0,
				"stars_label": 3,
				"time": 150.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch6_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch6_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch06_m2_sunrise_burnout", Loc.t("ch6_major_sub_fmt") % [3, "H1", 45, 60000, 7000])

	# --- MAJOR 4: Misty Ridge Muscle (Meet Elena at H2 -> Heavy Fog 1v1 vs Knox's Hemi Cuda) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(-1420.0, -2960.0),
		Vector2(-1420.0, -3420.0),
		Vector2(-2420.0, -3420.0),
		Vector2(-2420.0, -2420.0),
		Vector2(-1420.0, -2420.0)
	]
	var m4: Dictionary = {
		"id": "ch06_m4_misty_ridge_duel",
		"is_contract": false,
		"is_boss": false,
		"chapter": 6,
		"title": Loc.t("ch6_m4_title"),
		"start": Vector2(-2408.0, -2948.0),
		"cash": 68000,
		"xp": 8000,
		"bonus_turf_zone": "H2",
		"bonus_turf_gain": 45,
		"color": col_ch6,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch6_elena_h2",
					"role": "elena",
					"pos": Vector3(-2408.0, 0.05, -2948.0),
					"yaw": -1.0,
					"accent_color": col_ch6,
					"car_id": "hemi_cuda",
					"car_offset": Vector3(3.5, 0.0, -0.5),
					"car_yaw_offset": 0.22,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch6_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch6_m4_d1"),
					_line("KNOX", "crew", "ch6_role_knox", "ch6_m4_d2", col_brick)
				]
			},
			{
				"type": "crew_race",
				"car_id": "hemi_cuda",
				"racer_name": "KNOX (HEMI CUDA)",
				"accent_color": col_brick,
				"player_grid": Vector2(-2375.0, -2964.0),
				"rival_grid": Vector2(-2375.0, -2956.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 180.0,
				"top_speed_kmh": 284.0,
				"accel_mps2": 27.2,
				"force_weather": GameConfig.WeatherMode.KABUS_TEBAL
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m4_post",
				"lines": [
					_line("BRICK", "boss", "ch6_role_boss", "ch6_m4_d3", col_brick),
					_line("VEX", "vex", "story_role_vex", "ch6_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch06_m3_alpine_sweep", Loc.t("ch6_major_sub_fmt") % [4, "H2", 45, 68000, 8000])

	# --- MAJOR 5: Act 2 Finale — Chrome Outlaw Run (On-Foot Vex at M7/M8 -> Cross-Highland Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(4420.0, -2420.0),
		Vector2(2420.0, -2420.0),
		Vector2(-1420.0, -2420.0),
		Vector2(-2420.0, -2420.0),
		Vector2(-3420.0, -3420.0),
		Vector2(-1420.0, -3420.0)
	]
	var m5: Dictionary = {
		"id": "ch06_m5_chrome_finale",
		"is_contract": false,
		"is_boss": false,
		"chapter": 6,
		"title": Loc.t("ch6_m5_title"),
		"start": Vector2(3408.0, -1948.0),
		"cash": 80000,
		"xp": 9500,
		"bonus_turf_zone": "M7",
		"bonus_turf_gain": 35,
		"color": col_brick,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch6_vex_finale",
					"role": "vex",
					"pos": Vector3(3408.0, 0.05, -1948.0),
					"yaw": 0.0,
					"accent_color": col_brick,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch6_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch6_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch6_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 260.0,
				"force_weather": GameConfig.WeatherMode.TENGAH_MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 210.0,
				"stars_label": 3,
				"time": 160.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch6_m5_post",
				"lines": [
					_line("BRICK", "boss", "ch6_role_boss", "ch6_m5_d3", col_brick),
					_line("VEX", "vex", "story_role_vex", "ch6_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch06_m4_misty_ridge_duel", Loc.t("ch6_major_sub_fmt") % [5, "M7", 35, 80000, 9500])

	# ==========================================================================
	# 3 CHAPTER 6 SIDE MISSIONS (Open anytime in Ch6 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(3420.0, -1420.0),
		Vector2(4420.0, -1420.0),
		Vector2(4420.0, -2420.0),
		Vector2(3420.0, -2420.0)
	]
	var s1: Dictionary = {
		"id": "ch06_s1_sunrise_parts",
		"is_contract": false,
		"is_boss": false,
		"chapter": 6,
		"title": Loc.t("ch6_s1_title"),
		"start": Vector2(3920.0, -1960.0),
		"cash": 28000,
		"xp": 3400,
		"bonus_turf_zone": "M8",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch6_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch6_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 145.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch6_side_sub_fmt") % ["M8", 35, 28000, 3400])

	var s2_pts: Array[Vector2] = [
		Vector2(-3420.0, -2420.0),
		Vector2(-3420.0, -3420.0),
		Vector2(-2420.0, -3420.0),
		Vector2(-2420.0, -2420.0)
	]
	var s2: Dictionary = {
		"id": "ch06_s2_alpine_sprint",
		"is_contract": false,
		"is_boss": false,
		"chapter": 6,
		"title": Loc.t("ch6_s2_title"),
		"start": Vector2(-2920.0, -2960.0),
		"cash": 31000,
		"xp": 3800,
		"bonus_turf_zone": "H1",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch6_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch6_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 145.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch6_side_sub_fmt") % ["H1", 35, 31000, 3800])

	var s3: Dictionary = {
		"id": "ch06_s3_misty_drift",
		"is_contract": false,
		"is_boss": false,
		"chapter": 6,
		"title": Loc.t("ch6_s3_title"),
		"start": Vector2(-1920.0, -2960.0),
		"cash": 34000,
		"xp": 4200,
		"bonus_turf_zone": "H2",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch6_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch6_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(-1920.0, -2960.0)],
				"time": 130.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(-1920.0, -2960.0)],
				"target_drift": 1050,
				"time": 90.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch6_side_sub_fmt") % ["H2", 35, 34000, 4200])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out
