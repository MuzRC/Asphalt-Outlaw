extends RefCounted

# Phase S1d — Act 1 Storyline Campaign Pack (Chapter 1: Neon Rookies)
# Structured cleanly for expansion: Fasa S2 will append Chapters 2 & 3 here.
# Every coordinate sits strictly on verified flat roads & open concrete pads in WorldMapData.
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")


static func get_chapter_missions(chapter_num: int) -> Array[Dictionary]:
	if chapter_num == 1:
		return _build_chapter_1_missions()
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
