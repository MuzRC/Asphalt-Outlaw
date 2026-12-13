extends RefCounted

# Phase S2b — Complete Act 1 Storyline Campaign Pack (Ch 1 Neon Rookies + Ch 2 Harbor Drift + Ch 3 Midnight Rotary)
# Act 1 Complete! Act 2 (Chapters 4-6) will live cleanly in scripts/story/StoryAct2.gd.
# Every coordinate sits strictly on verified flat roads & open concrete pads in WorldMapData.
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")


static func get_chapter_missions(chapter_num: int) -> Array[Dictionary]:
	if chapter_num == 1:
		return _build_chapter_1_missions()
	if chapter_num == 2:
		return _build_chapter_2_missions()
	if chapter_num == 3:
		return _build_chapter_3_missions()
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
# CHAPTER 1: NEON ROOKIES (Zones S4, S5, N4, S6 | Boss: RICO - Galant Tuned)
#   - 5 Multi-Stage Major Missions (ch01_m1 .. ch01_m5)
#   - 3 Repeatable/Bonus Side Missions (ch01_s1 .. ch01_s3)
# ==============================================================================
static func _build_chapter_1_missions() -> Array[Dictionary]:
	var col_ch1 := Color(0.18, 0.88, 0.98)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_rico := Color(1.0, 0.36, 0.18)

	# --- MAJOR 1: First Spark (Meet Vex at Safehouse -> Downtown Test Sprint -> Dialog) ---
	var m1_pts: Array[Vector2] = [
		Vector2(420.0, 420.0),
		Vector2(420.0, 0.0),
		Vector2(160.0, 0.0),
		Vector2(160.0, 180.0),
		Vector2(342.0, 420.0)
	]
	var m1: Dictionary = {
		"id": "ch01_m1_first_spark",
		"is_contract": false,
		"is_boss": false,
		"chapter": 1,
		"title": Loc.t("ch1_m1_title"),
		"start": Vector2(334.0, 392.0),
		"cash": 3500,
		"xp": 450,
		"bonus_turf_zone": "S4",
		"bonus_turf_gain": 35,
		"color": col_ch1,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch1_vex_home",
					"role": "vex",
					"pos": Vector3(334.0, 0.06, 392.0),
					"yaw": 0.0,
					"accent_color": col_ch1,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": false,
				"prompt_key": "ch1_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m1_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch1_m1_d1"),
					_line("VEX", "vex", "story_role_vex", "ch1_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch1_m1_d3")
				]
			},
			{
				"type": "sprint",
				"points": m1_pts,
				"time": 115.0,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m1_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch1_m1_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch1_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch1_major_sub_fmt") % [1, "S4", 35, 3500, 450])

	# --- MAJOR 2: Street Intel (Walk up to Elena at Dockyard -> Airstrip Delivery -> 1v1 Scout Duel) ---
	var m2_deliv_pts: Array[Vector2] = [
		Vector2(420.0, -180.0),
		Vector2(760.0, -180.0),
		Vector2(1020.0, -210.0),
		Vector2(1220.0, -210.0)
	]
	var m2_race_pts: Array[Vector2] = [
		Vector2(1225.0, -210.0),
		Vector2(1500.0, -420.0),
		Vector2(1500.0, 0.0),
		Vector2(760.0, 0.0)
	]
	var m2: Dictionary = {
		"id": "ch01_m2_elena_intel",
		"is_contract": false,
		"is_boss": false,
		"chapter": 1,
		"title": Loc.t("ch1_m2_title"),
		"start": Vector2(248.0, -225.0),
		"cash": 4800,
		"xp": 620,
		"bonus_turf_zone": "S5",
		"bonus_turf_gain": 40,
		"color": col_ch1,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch1_elena_dock",
					"role": "elena",
					"pos": Vector3(248.0, 0.05, -225.0),
					"yaw": 0.4,
					"accent_color": Color(0.98, 0.36, 0.78),
					"car_id": "nissan_silvia_s15",
					"car_offset": Vector3(3.4, 0.0, -0.5),
					"car_yaw_offset": 0.2,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": true,
				"prompt_key": "ch1_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m2_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch1_m2_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch1_m2_d2")
				]
			},
			{
				"type": "delivery",
				"points": m2_deliv_pts,
				"time": 120.0,
				"prompt_key": "story_stage_delivery"
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m2_mid",
				"lines": [
					_line("NEON SCOUT", "crew", "ch1_role_scout", "ch1_m2_d3", col_rico),
					_line("ELENA", "elena", "story_role_elena", "ch1_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "mitsubishi_galant_1993",
				"racer_name": "NEON SCOUT",
				"accent_color": col_rico,
				"player_grid": Vector2(815.0, -206.0),
				"rival_grid": Vector2(815.0, -214.0),
				"points": m2_race_pts,
				"laps": 1,
				"time": 135.0,
				"top_speed_kmh": 168.0,
				"accel_mps2": 14.8,
				"force_weather": -1
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m2_post",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch1_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch01_m1_first_spark", Loc.t("ch1_major_sub_fmt") % [2, "S5", 40, 4800, 620])

	# --- MAJOR 3: Suburb Heat (Meet Det. Vance in N4 -> Intercept 4 Stashes -> 2-Star Police Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(0.0, -560.0),
		Vector2(0.0, -960.0),
		Vector2(-420.0, -960.0),
		Vector2(-420.0, -1420.0),
		Vector2(420.0, -1420.0)
	]
	var m3: Dictionary = {
		"id": "ch01_m3_suburb_heat",
		"is_contract": false,
		"is_boss": false,
		"chapter": 1,
		"title": Loc.t("ch1_m3_title"),
		"start": Vector2(204.0, -636.0),
		"cash": 5600,
		"xp": 740,
		"bonus_turf_zone": "N4",
		"bonus_turf_gain": 45,
		"color": col_ch1,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch1_vance_n4",
					"role": "vance",
					"variant_idx": 0,
					"pos": Vector3(204.0, 0.06, -636.0),
					"yaw": -0.6,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch1_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch1_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch1_m3_d2"),
					_line("VEX", "vex", "story_role_vex", "ch1_m3_d3")
				]
			},
			{
				"type": "delivery",
				"points": m3_pts,
				"time": 165.0,
				"prompt_key": "story_stage_delivery"
			},
			{
				"type": "getaway",
				"heat": 90.0,
				"stars_label": 2,
				"time": 125.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m3_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch1_m3_d4"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch1_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch01_m2_elena_intel", Loc.t("ch1_major_sub_fmt") % [3, "N4", 45, 5600, 740])

	# --- MAJOR 4: East Side Smoke (Meet Elena in S6 -> Drift Takeover -> Night 1v1 Runner Race) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(2420.0, 0.0),
		Vector2(2420.0, -420.0),
		Vector2(1500.0, -420.0),
		Vector2(1500.0, 420.0),
		Vector2(2420.0, 420.0)
	]
	var m4: Dictionary = {
		"id": "ch01_m4_village_drift",
		"is_contract": false,
		"is_boss": false,
		"chapter": 1,
		"title": Loc.t("ch1_m4_title"),
		"start": Vector2(1836.0, -30.0),
		"cash": 6500,
		"xp": 860,
		"bonus_turf_zone": "S6",
		"bonus_turf_gain": 45,
		"color": col_ch1,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch1_elena_s6",
					"role": "elena",
					"pos": Vector3(1836.0, 0.04, -30.0),
					"yaw": 0.2,
					"accent_color": Color(0.98, 0.36, 0.78),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch1_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch1_m4_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch1_m4_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(1820.0, 0.0)],
				"target_drift": 520,
				"time": 75.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "crew_race",
				"car_id": "ford_f150_2015",
				"racer_name": "NEON DRIFTER",
				"accent_color": col_rico,
				"player_grid": Vector2(1540.0, -3.5),
				"rival_grid": Vector2(1540.0, 3.5),
				"points": m4_race_pts,
				"laps": 1,
				"time": 165.0,
				"top_speed_kmh": 182.0,
				"accel_mps2": 16.2,
				"force_weather": GameConfig.WeatherMode.MALAM
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m4_post",
				"lines": [
					_line("RICO", "boss", "story_role_boss_ch1", "ch1_m4_d3", col_rico),
					_line("VEX", "vex", "story_role_vex", "ch1_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch01_m3_suburb_heat", Loc.t("ch1_major_sub_fmt") % [4, "S6", 45, 6500, 860])

	# --- MAJOR 5: Neon Gauntlet (On-foot Briefing with Vex -> 4-Zone Gauntlet Sprint -> 2-Star Police Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(420.0, 420.0),
		Vector2(1500.0, 420.0),
		Vector2(2420.0, 0.0),
		Vector2(2420.0, -420.0),
		Vector2(420.0, -960.0),
		Vector2(0.0, -420.0)
	]
	var m5: Dictionary = {
		"id": "ch01_m5_neon_gauntlet",
		"is_contract": false,
		"is_boss": false,
		"chapter": 1,
		"title": Loc.t("ch1_m5_title"),
		"start": Vector2(334.0, 392.0),
		"cash": 8500,
		"xp": 1100,
		"bonus_turf_zone": "S4",
		"bonus_turf_gain": 35,
		"color": col_rico,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch1_vex_gauntlet",
					"role": "vex",
					"pos": Vector3(334.0, 0.06, 392.0),
					"yaw": 0.0,
					"accent_color": col_rico,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch1_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch1_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch1_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 210.0,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 100.0,
				"stars_label": 2,
				"time": 135.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch1_m5_post",
				"lines": [
					_line("RICO", "boss", "story_role_boss_ch1", "ch1_m5_d3", col_rico),
					_line("VEX", "vex", "story_role_vex", "ch1_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch01_m4_village_drift", Loc.t("ch1_major_sub_fmt") % [5, "S4", 35, 8500, 1100])

	# ==========================================================================
	# 3 CHAPTER 1 SIDE MISSIONS (Open anytime in Ch1 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(0.0, -420.0),
		Vector2(0.0, -960.0),
		Vector2(420.0, -960.0),
		Vector2(420.0, -420.0)
	]
	var s1: Dictionary = {
		"id": "ch01_s1_vex_parts",
		"is_contract": false,
		"is_boss": false,
		"chapter": 1,
		"title": Loc.t("ch1_s1_title"),
		"start": Vector2(0.0, -420.0),
		"cash": 3200,
		"xp": 420,
		"bonus_turf_zone": "N4",
		"bonus_turf_gain": 30,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch1_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch1_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 125.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch1_side_sub_fmt") % ["N4", 30, 3200, 420])

	var s2_pts: Array[Vector2] = [
		Vector2(1225.0, -210.0),
		Vector2(1280.0, 180.0),
		Vector2(760.0, 180.0),
		Vector2(815.0, -210.0)
	]
	var s2: Dictionary = {
		"id": "ch01_s2_airstrip_tune",
		"is_contract": false,
		"is_boss": false,
		"chapter": 1,
		"title": Loc.t("ch1_s2_title"),
		"start": Vector2(815.0, -210.0),
		"cash": 3400,
		"xp": 440,
		"bonus_turf_zone": "S5",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch1_s2_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch1_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 115.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch1_side_sub_fmt") % ["S5", 35, 3400, 440])

	var s3_pts: Array[Vector2] = [
		Vector2(1820.0, 180.0),
		Vector2(2160.0, 180.0),
		Vector2(2160.0, -180.0),
		Vector2(1820.0, -180.0)
	]
	var s3: Dictionary = {
		"id": "ch01_s3_village_supply",
		"is_contract": false,
		"is_boss": false,
		"chapter": 1,
		"title": Loc.t("ch1_s3_title"),
		"start": Vector2(1820.0, 180.0),
		"cash": 3600,
		"xp": 460,
		"bonus_turf_zone": "S6",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch1_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch1_s3_d1")]
			},
			{
				"type": "delivery",
				"points": s3_pts,
				"time": 120.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch1_side_sub_fmt") % ["S6", 35, 3600, 460])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out


# ==============================================================================
# CHAPTER 2: HARBOR DRIFT (Zones S1, S2, S3, N3 | Boss: KIRA - Nissan Silvia S15)
#   - 5 Multi-Stage Major Missions (ch02_m1 .. ch02_m5)
#   - 3 Bonus Side Missions (ch02_s1 .. ch02_s3)
# ==============================================================================
static func _build_chapter_2_missions() -> Array[Dictionary]:
	var col_ch2 := Color(0.96, 0.34, 0.72)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_kira := Color(0.98, 0.22, 0.66)

	# --- MAJOR 1: Harbor Gatecrash (Meet Elena at S3 Port -> Night Port Circuit Sprint -> Dialog) ---
	var m1_pts: Array[Vector2] = [
		Vector2(-1420.0, 180.0),
		Vector2(-1420.0, -420.0),
		Vector2(-620.0, -420.0),
		Vector2(-620.0, 180.0),
		Vector2(-960.0, 180.0)
	]
	var m1: Dictionary = {
		"id": "ch02_m1_harbor_welcome",
		"is_contract": false,
		"is_boss": false,
		"chapter": 2,
		"title": Loc.t("ch2_m1_title"),
		"start": Vector2(-952.0, 168.0),
		"cash": 7500,
		"xp": 950,
		"bonus_turf_zone": "S3",
		"bonus_turf_gain": 35,
		"color": col_ch2,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch2_elena_s3",
					"role": "elena",
					"pos": Vector3(-952.0, 0.05, 168.0),
					"yaw": 0.3,
					"accent_color": col_ch2,
					"car_id": "nissan_silvia_s15",
					"car_offset": Vector3(3.3, 0.0, -0.5),
					"car_yaw_offset": 0.22,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch2_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch2_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch2_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch2_m1_d3")
				]
			},
			{
				"type": "sprint",
				"points": m1_pts,
				"time": 135.0,
				"force_weather": GameConfig.WeatherMode.MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m1_post",
				"lines": [
					_line("KIRA", "boss", "ch2_role_boss", "ch2_m1_d4", col_kira),
					_line("ELENA", "elena", "story_role_elena", "ch2_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch2_major_sub_fmt") % [1, "S3", 35, 7500, 950])

	# --- MAJOR 2: Refinery Smoke (Walk up to Vex at S2 Depot -> 650 Drift -> 1v1 Harbor Enforcer) ---
	var m2_race_pts: Array[Vector2] = [
		Vector2(-1420.0, 0.0),
		Vector2(-1420.0, -420.0),
		Vector2(-2420.0, -420.0),
		Vector2(-2420.0, 420.0),
		Vector2(-1920.0, 420.0)
	]
	var m2: Dictionary = {
		"id": "ch02_m2_refinery_burn",
		"is_contract": false,
		"is_boss": false,
		"chapter": 2,
		"title": Loc.t("ch2_m2_title"),
		"start": Vector2(-1912.0, 14.0),
		"cash": 9200,
		"xp": 1200,
		"bonus_turf_zone": "S2",
		"bonus_turf_gain": 40,
		"color": col_ch2,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch2_vex_s2",
					"role": "vex",
					"pos": Vector3(-1912.0, 0.05, 14.0),
					"yaw": -0.5,
					"accent_color": Color(0.20, 0.90, 0.98),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch2_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch2_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch2_m2_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(-1920.0, 0.0)],
				"target_drift": 650,
				"time": 80.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m2_mid",
				"lines": [
					_line("HARBOR ENFORCER", "crew", "ch2_role_enforcer", "ch2_m2_d3", col_kira),
					_line("VEX", "vex", "story_role_vex", "ch2_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "ford_f150_2015",
				"racer_name": "HARBOR ENFORCER",
				"accent_color": col_kira,
				"player_grid": Vector2(-1900.0, -3.5),
				"rival_grid": Vector2(-1900.0, 3.5),
				"points": m2_race_pts,
				"laps": 1,
				"time": 165.0,
				"top_speed_kmh": 196.0,
				"accel_mps2": 17.5,
				"force_weather": -1
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch2_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch02_m1_harbor_welcome", Loc.t("ch2_major_sub_fmt") % [2, "S2", 40, 9200, 1200])

	# --- MAJOR 3: Industrial Lockdown (Meet Det. Vance in N3 -> Sweep 5 N3 Drops -> 2-Star Police Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(-1420.0, -960.0),
		Vector2(-1420.0, -1420.0),
		Vector2(-420.0, -1420.0),
		Vector2(-420.0, -960.0),
		Vector2(-420.0, -420.0)
	]
	var m3: Dictionary = {
		"id": "ch02_m3_industrial_raid",
		"is_contract": false,
		"is_boss": false,
		"chapter": 2,
		"title": Loc.t("ch2_m3_title"),
		"start": Vector2(-952.0, -948.0),
		"cash": 10800,
		"xp": 1400,
		"bonus_turf_zone": "N3",
		"bonus_turf_gain": 45,
		"color": col_ch2,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch2_vance_n3",
					"role": "vance",
					"variant_idx": 1,
					"pos": Vector3(-952.0, 0.05, -948.0),
					"yaw": 0.6,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch2_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch2_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch2_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch2_m3_d3")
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
				"heat": 105.0,
				"stars_label": 2,
				"time": 130.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch2_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch2_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch02_m2_refinery_burn", Loc.t("ch2_major_sub_fmt") % [3, "N3", 45, 10800, 1400])

	# --- MAJOR 4: West Cape Midnight (Meet Elena at S1 -> Wet Road 1v1 vs Kenji's Silvia S15) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(-3420.0, 420.0),
		Vector2(-3420.0, 0.0),
		Vector2(-3420.0, -420.0),
		Vector2(-2420.0, -420.0),
		Vector2(-2420.0, 420.0)
	]
	var m4: Dictionary = {
		"id": "ch02_m4_cape_midnight",
		"is_contract": false,
		"is_boss": false,
		"chapter": 2,
		"title": Loc.t("ch2_m4_title"),
		"start": Vector2(-2432.0, 408.0),
		"cash": 12500,
		"xp": 1650,
		"bonus_turf_zone": "S1",
		"bonus_turf_gain": 45,
		"color": col_ch2,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch2_elena_s1",
					"role": "elena",
					"pos": Vector3(-2432.0, 0.05, 408.0),
					"yaw": 1.2,
					"accent_color": col_ch2,
					"car_id": "nissan_silvia_s15",
					"car_offset": Vector3(-3.2, 0.0, -0.5),
					"car_yaw_offset": -0.2,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch2_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch2_m4_d1"),
					_line("KENJI", "crew", "ch2_role_kenji", "ch2_m4_d2", col_kira)
				]
			},
			{
				"type": "crew_race",
				"car_id": "nissan_silvia_s15",
				"racer_name": "KENJI",
				"accent_color": col_kira,
				"player_grid": Vector2(-2460.0, 416.0),
				"rival_grid": Vector2(-2460.0, 424.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 185.0,
				"top_speed_kmh": 205.0,
				"accel_mps2": 18.6,
				"force_weather": GameConfig.WeatherMode.HUJAN_RENYAI
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m4_post",
				"lines": [
					_line("KIRA", "boss", "ch2_role_boss", "ch2_m4_d3", col_kira),
					_line("VEX", "vex", "story_role_vex", "ch2_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch02_m3_industrial_raid", Loc.t("ch2_major_sub_fmt") % [4, "S1", 45, 12500, 1650])

	# --- MAJOR 5: Harbor Drift Gauntlet (On-Foot Briefing Vex -> 4-Zone Night Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(-1420.0, -420.0),
		Vector2(-1420.0, -1420.0),
		Vector2(-2420.0, -420.0),
		Vector2(-3420.0, 0.0),
		Vector2(-2420.0, 420.0),
		Vector2(-960.0, 180.0)
	]
	var m5: Dictionary = {
		"id": "ch02_m5_harbor_gauntlet",
		"is_contract": false,
		"is_boss": false,
		"chapter": 2,
		"title": Loc.t("ch2_m5_title"),
		"start": Vector2(-952.0, 168.0),
		"cash": 15000,
		"xp": 2000,
		"bonus_turf_zone": "S3",
		"bonus_turf_gain": 35,
		"color": col_kira,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch2_vex_gauntlet",
					"role": "vex",
					"pos": Vector3(-952.0, 0.05, 168.0),
					"yaw": 0.0,
					"accent_color": col_kira,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch2_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch2_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch2_m5_d2")
				]
			},
			{
				"type": "sprint",
				"points": m5_pts,
				"time": 230.0,
				"force_weather": GameConfig.WeatherMode.MALAM,
				"prompt_key": "story_stage_sprint"
			},
			{
				"type": "getaway",
				"heat": 155.0,
				"stars_label": 3,
				"time": 145.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch2_m5_post",
				"lines": [
					_line("KIRA", "boss", "ch2_role_boss", "ch2_m5_d3", col_kira),
					_line("ELENA", "elena", "story_role_elena", "ch2_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch02_m4_cape_midnight", Loc.t("ch2_major_sub_fmt") % [5, "S3", 35, 15000, 2000])

	# ==========================================================================
	# 3 CHAPTER 2 SIDE MISSIONS (Open anytime in Ch2 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(-1420.0, -420.0),
		Vector2(-1420.0, -960.0),
		Vector2(-420.0, -960.0),
		Vector2(-420.0, -420.0)
	]
	var s1: Dictionary = {
		"id": "ch02_s1_industrial_cargo",
		"is_contract": false,
		"is_boss": false,
		"chapter": 2,
		"title": Loc.t("ch2_s1_title"),
		"start": Vector2(-960.0, -420.0),
		"cash": 5800,
		"xp": 720,
		"bonus_turf_zone": "N3",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch2_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch2_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 135.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch2_side_sub_fmt") % ["N3", 35, 5800, 720])

	var s2_pts: Array[Vector2] = [
		Vector2(-2420.0, 0.0),
		Vector2(-2420.0, -420.0),
		Vector2(-1420.0, -420.0),
		Vector2(-1420.0, 420.0)
	]
	var s2: Dictionary = {
		"id": "ch02_s2_refinery_octane",
		"is_contract": false,
		"is_boss": false,
		"chapter": 2,
		"title": Loc.t("ch2_s2_title"),
		"start": Vector2(-1920.0, 0.0),
		"cash": 6400,
		"xp": 780,
		"bonus_turf_zone": "S2",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch2_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch2_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 135.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch2_side_sub_fmt") % ["S2", 35, 6400, 780])

	var s3: Dictionary = {
		"id": "ch02_s3_cape_drift_run",
		"is_contract": false,
		"is_boss": false,
		"chapter": 2,
		"title": Loc.t("ch2_s3_title"),
		"start": Vector2(-2920.0, 420.0),
		"cash": 6900,
		"xp": 850,
		"bonus_turf_zone": "S1",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch2_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch2_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(-2920.0, 420.0)],
				"time": 120.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(-2920.0, 420.0)],
				"target_drift": 600,
				"time": 75.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch2_side_sub_fmt") % ["S1", 35, 6900, 850])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out


# ==============================================================================
# CHAPTER 3: MIDNIGHT ROTARY (Zones S7, S8, N5, N6 | Boss: REN - Mazda RX-7 FD3S)
#   - Act 1 Climax: 5 Multi-Stage Major Missions (ch03_m1 .. ch03_m5)
#   - 3 Bonus Side Missions (ch03_s1 .. ch03_s3)
# ==============================================================================
static func _build_chapter_3_missions() -> Array[Dictionary]:
	var col_ch3 := Color(0.98, 0.46, 0.16)
	var col_side := Color(0.32, 0.92, 0.62)
	var col_ren := Color(1.0, 0.34, 0.10)

	# --- MAJOR 1: Beachfront Echo (Meet Elena at S7 -> Midnight Resort Loop Sprint -> Dialog) ---
	var m1_pts: Array[Vector2] = [
		Vector2(2920.0, 420.0),
		Vector2(3420.0, 420.0),
		Vector2(3420.0, -420.0),
		Vector2(2420.0, -420.0),
		Vector2(2920.0, 0.0)
	]
	var m1: Dictionary = {
		"id": "ch03_m1_resort_echo",
		"is_contract": false,
		"is_boss": false,
		"chapter": 3,
		"title": Loc.t("ch3_m1_title"),
		"start": Vector2(2912.0, 14.0),
		"cash": 13500,
		"xp": 1750,
		"bonus_turf_zone": "S7",
		"bonus_turf_gain": 35,
		"color": col_ch3,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch3_elena_s7",
					"role": "elena",
					"pos": Vector3(2912.0, 0.05, 14.0),
					"yaw": -0.35,
					"accent_color": col_ch3,
					"car_id": "rx7_fd3s",
					"car_offset": Vector3(3.3, 0.0, -0.5),
					"car_yaw_offset": 0.25,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch3_m1_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m1_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch3_m1_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch3_m1_d2"),
					_line("VEX", "vex", "story_role_vex", "ch3_m1_d3")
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
				"dialog_id": "ch3_m1_post",
				"lines": [
					_line("REN", "boss", "ch3_role_boss", "ch3_m1_d4", col_ren),
					_line("ELENA", "elena", "story_role_elena", "ch3_m1_d5")
				]
			}
		]
	}
	_apply_lock_meta(m1, "", Loc.t("ch3_major_sub_fmt") % [1, "S7", 35, 13500, 1750])

	# --- MAJOR 2: East Cape Rotary (Walk up to Vex at S8 -> 800 Drift -> 2-Lap Oval Duel vs Rotary Ace) ---
	var m2_oval_pts: Array[Vector2] = [
		Vector2(4170.0, -118.0),
		Vector2(4225.0, -212.0),
		Vector2(4170.0, -306.0),
		Vector2(3710.0, -306.0),
		Vector2(3655.0, -212.0),
		Vector2(3835.0, -118.0)
	]
	var m2: Dictionary = {
		"id": "ch03_m2_cape_apex",
		"is_contract": false,
		"is_boss": false,
		"chapter": 3,
		"title": Loc.t("ch3_m2_title"),
		"start": Vector2(3842.0, -104.0),
		"cash": 16200,
		"xp": 2100,
		"bonus_turf_zone": "S8",
		"bonus_turf_gain": 40,
		"color": col_ch3,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch3_vex_s8",
					"role": "vex",
					"pos": Vector3(3842.0, 0.05, -104.0),
					"yaw": 0.4,
					"accent_color": Color(0.20, 0.90, 0.98),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch3_m2_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m2_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch3_m2_d1"),
					_line("VEX", "vex", "story_role_vex", "ch3_m2_d2")
				]
			},
			{
				"type": "drift",
				"points": [Vector2(3940.0, -212.0)],
				"target_drift": 800,
				"time": 85.0,
				"prompt_key": "story_stage_drift"
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m2_mid",
				"lines": [
					_line("ROTARY ACE", "crew", "ch3_role_ace", "ch3_m2_d3", col_ren),
					_line("VEX", "vex", "story_role_vex", "ch3_m2_d4")
				]
			},
			{
				"type": "crew_race",
				"car_id": "nissan_silvia_s15",
				"racer_name": "ROTARY ACE",
				"accent_color": col_ren,
				"player_grid": Vector2(3830.0, -112.0),
				"rival_grid": Vector2(3830.0, -124.0),
				"points": m2_oval_pts,
				"laps": 2,
				"time": 185.0,
				"top_speed_kmh": 214.0,
				"accel_mps2": 19.6,
				"force_weather": GameConfig.WeatherMode.MALAM
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m2_post",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch3_m2_d5")
				]
			}
		]
	}
	_apply_lock_meta(m2, "ch03_m1_resort_echo", Loc.t("ch3_major_sub_fmt") % [2, "S8", 40, 16200, 2100])

	# --- MAJOR 3: Forest Reserve Sweep (Meet Det. Vance in N5 -> Intercept 5 ECU Drops -> 2-Star Police Escape) ---
	var m3_pts: Array[Vector2] = [
		Vector2(1500.0, -960.0),
		Vector2(1500.0, -1420.0),
		Vector2(420.0, -1420.0),
		Vector2(420.0, -960.0),
		Vector2(420.0, -420.0)
	]
	var m3: Dictionary = {
		"id": "ch03_m3_forest_intercept",
		"is_contract": false,
		"is_boss": false,
		"chapter": 3,
		"title": Loc.t("ch3_m3_title"),
		"start": Vector2(952.0, -948.0),
		"cash": 18500,
		"xp": 2400,
		"bonus_turf_zone": "N5",
		"bonus_turf_gain": 45,
		"color": col_ch3,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch3_vance_n5",
					"role": "vance",
					"variant_idx": 2,
					"pos": Vector3(952.0, 0.05, -948.0),
					"yaw": -0.5,
					"accent_color": Color(0.32, 0.62, 1.0),
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vance"),
				"require_on_foot": false,
				"prompt_key": "ch3_m3_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m3_pre",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch3_m3_d1"),
					_line("DET. VANCE", "vance", "story_role_vance", "ch3_m3_d2"),
					_line("ELENA", "elena", "story_role_elena", "ch3_m3_d3")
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
				"heat": 120.0,
				"stars_label": 2,
				"time": 135.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m3_post",
				"lines": [
					_line("DET. VANCE", "vance", "story_role_vance", "ch3_m3_d4"),
					_line("ELENA", "elena", "story_role_elena", "ch3_m3_d5")
				]
			}
		]
	}
	_apply_lock_meta(m3, "ch03_m2_cape_apex", Loc.t("ch3_major_sub_fmt") % [3, "N5", 45, 18500, 2400])

	# --- MAJOR 4: Midnight Valley Storm (Meet Elena in N6 -> Heavy Rain 1v1 vs Taka's RX-7 FD3S) ---
	var m4_race_pts: Array[Vector2] = [
		Vector2(2420.0, -960.0),
		Vector2(2420.0, -1420.0),
		Vector2(1500.0, -1420.0),
		Vector2(1500.0, -420.0),
		Vector2(2420.0, -420.0)
	]
	var m4: Dictionary = {
		"id": "ch03_m4_valley_storm",
		"is_contract": false,
		"is_boss": false,
		"chapter": 3,
		"title": Loc.t("ch3_m4_title"),
		"start": Vector2(1512.0, -948.0),
		"cash": 21000,
		"xp": 2750,
		"bonus_turf_zone": "N6",
		"bonus_turf_gain": 45,
		"color": col_ch3,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch3_elena_n6",
					"role": "elena",
					"pos": Vector3(1512.0, 0.05, -948.0),
					"yaw": -1.1,
					"accent_color": col_ch3,
					"car_id": "rx7_fd3s",
					"car_offset": Vector3(3.2, 0.0, -0.5),
					"car_yaw_offset": 0.2,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_elena"),
				"require_on_foot": false,
				"prompt_key": "ch3_m4_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m4_pre",
				"lines": [
					_line("ELENA", "elena", "story_role_elena", "ch3_m4_d1"),
					_line("TAKA", "crew", "ch3_role_taka", "ch3_m4_d2", col_ren)
				]
			},
			{
				"type": "crew_race",
				"car_id": "rx7_fd3s",
				"racer_name": "TAKA",
				"accent_color": col_ren,
				"player_grid": Vector2(1545.0, -964.0),
				"rival_grid": Vector2(1545.0, -956.0),
				"points": m4_race_pts,
				"laps": 1,
				"time": 185.0,
				"top_speed_kmh": 224.0,
				"accel_mps2": 20.6,
				"force_weather": GameConfig.WeatherMode.HUJAN_LEBAT
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m4_post",
				"lines": [
					_line("REN", "boss", "ch3_role_boss", "ch3_m4_d3", col_ren),
					_line("VEX", "vex", "story_role_vex", "ch3_m4_d4")
				]
			}
		]
	}
	_apply_lock_meta(m4, "ch03_m3_forest_intercept", Loc.t("ch3_major_sub_fmt") % [4, "N6", 45, 21000, 2750])

	# --- MAJOR 5: Act 1 Finale — Rotary Gauntlet (On-Foot Vex at S7 -> 4-Zone Midnight Blitz -> 3-Star Escape) ---
	var m5_pts: Array[Vector2] = [
		Vector2(3420.0, -420.0),
		Vector2(4420.0, -420.0),
		Vector2(2420.0, -960.0),
		Vector2(1500.0, -1420.0),
		Vector2(420.0, -960.0),
		Vector2(2920.0, 0.0)
	]
	var m5: Dictionary = {
		"id": "ch03_m5_rotary_finale",
		"is_contract": false,
		"is_boss": false,
		"chapter": 3,
		"title": Loc.t("ch3_m5_title"),
		"start": Vector2(2912.0, 14.0),
		"cash": 25000,
		"xp": 3200,
		"bonus_turf_zone": "S7",
		"bonus_turf_gain": 35,
		"color": col_ren,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_ch3_vex_finale",
					"role": "vex",
					"pos": Vector3(2912.0, 0.05, 14.0),
					"yaw": 0.0,
					"accent_color": col_ren,
					"show_beacon": true
				},
				"interact_label": Loc.t("ch1_talk_vex"),
				"require_on_foot": true,
				"prompt_key": "ch3_m5_stage_meet"
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m5_pre",
				"lines": [
					_line("VEX", "vex", "story_role_vex", "ch3_m5_d1"),
					_line("ELENA", "elena", "story_role_elena", "ch3_m5_d2")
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
				"heat": 170.0,
				"stars_label": 3,
				"time": 150.0,
				"prompt_key": "story_stage_getaway"
			},
			{
				"type": "dialog",
				"dialog_id": "ch3_m5_post",
				"lines": [
					_line("REN", "boss", "ch3_role_boss", "ch3_m5_d3", col_ren),
					_line("VEX", "vex", "story_role_vex", "ch3_m5_d4")
				]
			}
		]
	}
	_apply_lock_meta(m5, "ch03_m4_valley_storm", Loc.t("ch3_major_sub_fmt") % [5, "S7", 35, 25000, 3200])

	# ==========================================================================
	# 3 CHAPTER 3 SIDE MISSIONS (Open anytime in Ch3 to earn Cash, XP & Turf%)
	# ==========================================================================
	var s1_pts: Array[Vector2] = [
		Vector2(420.0, -960.0),
		Vector2(420.0, -1420.0),
		Vector2(1500.0, -1420.0),
		Vector2(1500.0, -420.0)
	]
	var s1: Dictionary = {
		"id": "ch03_s1_forest_parts",
		"is_contract": false,
		"is_boss": false,
		"chapter": 3,
		"title": Loc.t("ch3_s1_title"),
		"start": Vector2(960.0, -960.0),
		"cash": 9500,
		"xp": 1200,
		"bonus_turf_zone": "N5",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch3_s1_pre",
				"lines": [_line("VEX", "vex", "story_role_vex", "ch3_s1_d1")]
			},
			{
				"type": "delivery",
				"points": s1_pts,
				"time": 140.0,
				"prompt_key": "story_stage_delivery"
			}
		]
	}
	_apply_lock_meta(s1, "", Loc.t("ch3_side_sub_fmt") % ["N5", 35, 9500, 1200])

	var s2_pts: Array[Vector2] = [
		Vector2(1500.0, -960.0),
		Vector2(2420.0, -960.0),
		Vector2(2420.0, -420.0),
		Vector2(1500.0, -420.0)
	]
	var s2: Dictionary = {
		"id": "ch03_s2_valley_sprint",
		"is_contract": false,
		"is_boss": false,
		"chapter": 3,
		"title": Loc.t("ch3_s2_title"),
		"start": Vector2(1500.0, -960.0),
		"cash": 10500,
		"xp": 1350,
		"bonus_turf_zone": "N6",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch3_s2_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch3_s2_d1")]
			},
			{
				"type": "sprint",
				"points": s2_pts,
				"time": 135.0,
				"prompt_key": "story_stage_sprint"
			}
		]
	}
	_apply_lock_meta(s2, "", Loc.t("ch3_side_sub_fmt") % ["N6", 35, 10500, 1350])

	var s3: Dictionary = {
		"id": "ch03_s3_cape_drift_king",
		"is_contract": false,
		"is_boss": false,
		"chapter": 3,
		"title": Loc.t("ch3_s3_title"),
		"start": Vector2(3940.0, -212.0),
		"cash": 11500,
		"xp": 1500,
		"bonus_turf_zone": "S8",
		"bonus_turf_gain": 35,
		"color": col_side,
		"stages": [
			{
				"type": "dialog",
				"dialog_id": "ch3_s3_pre",
				"lines": [_line("ELENA", "elena", "story_role_elena", "ch3_s3_d1")]
			},
			{
				"type": "drive_to",
				"points": [Vector2(3940.0, -212.0)],
				"time": 120.0,
				"prompt_key": "story_stage_arrive_zone"
			},
			{
				"type": "drift",
				"points": [Vector2(3940.0, -212.0)],
				"target_drift": 780,
				"time": 80.0,
				"prompt_key": "story_stage_drift"
			}
		]
	}
	_apply_lock_meta(s3, "", Loc.t("ch3_side_sub_fmt") % ["S8", 35, 11500, 1500])

	var out: Array[Dictionary] = [m1, m2, m3, m4, m5, s1, s2, s3]
	return out
