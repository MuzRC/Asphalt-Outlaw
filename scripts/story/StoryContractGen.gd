extends RefCounted

# Phase S1c — Dynamic 48-Zone Turf Control Contract & Chapter Boss Showdown Generator
# Every coordinate sits strictly on paved flat expressways from WorldMapData (8x6 km)
# so contracts & Boss 1v1 races across all 12 chapters (48 zones) stay clean & crash-free.
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")
const StoryUIScript = preload("res://scripts/story/StoryUI.gd")

# Flat road X centerlines & column edge roads per column 1..8 (aligned 1:1 with WorldMapData)
const COL_WEST_X: Array[float] = [-3420.0, -2420.0, -1420.0, -420.0, 420.0, 1500.0, 2420.0, 3420.0]
const COL_EAST_X: Array[float] = [-2420.0, -1420.0, -420.0, 420.0, 1500.0, 2420.0, 3420.0, 4420.0]
const COL_MID_X: Array[float]  = [-2920.0, -1920.0, -960.0, 160.0, 960.0, 1960.0, 2920.0, 3920.0]

# Flat road Z centerlines per row tag (H, M, N, S, B, P)
const ROW_ROAD_ZS: Dictionary = {
	"H": {"north": -3420.0, "mid": -2960.0, "south": -2420.0},
	"M": {"north": -2420.0, "mid": -1960.0, "south": -1420.0},
	"N": {"north": -1420.0, "mid": -960.0,  "south": -420.0},
	"S": {"north": -420.0,  "mid": 0.0,     "south": 420.0},
	"B": {"north": 920.0,   "mid": 1380.0,  "south": 1860.0},
	"P": {"north": 1860.0,  "mid": 2320.0,  "south": 2740.0}
}

# Chapter Lieutenant Crew Cars (scales Tier 1 -> Tier 5 alongside Chapter Boss)
const CREW_LIEUTENANT_CARS: Array[String] = [
	"mitsubishi_galant_1993",
	"ford_f150_2015",
	"nissan_silvia_s15",
	"ford_f150_raptor_2010",
	"ford_mustang_gt_2003",
	"hemi_cuda",
	"subaru_impreza_wrx_sti",
	"evo9_mr",
	"lotus_evora_s",
	"gtr_r34",
	"lamborghini_murcielago_lp640",
	"gtr_r35"
]


static func _parse_zone_id(zone_id: String) -> Dictionary:
	var clean: String = zone_id.strip_edges().to_upper()
	var row_tag: String = "S"
	var col_idx: int = 4
	if clean.length() >= 2:
		var r_ch: String = clean.substr(0, 1)
		if ROW_ROAD_ZS.has(r_ch):
			row_tag = r_ch
		col_idx = clampi(int(clean.substr(1)), 1, 8)
	var ci: int = col_idx - 1
	var rz: Dictionary = ROW_ROAD_ZS[row_tag]
	var z_mid: float = float(rz["mid"])
	# In Zone S4, Z=0 X=0 is the Central Roundabout, so shift mid-Z to 180.0 (flat city avenue)
	if row_tag == "S" and col_idx == 4:
		z_mid = 180.0
	var out: Dictionary = {
		"zone_id": "%s%d" % [row_tag, col_idx],
		"row_tag": row_tag,
		"col_idx": col_idx,
		"west_x": COL_WEST_X[ci],
		"east_x": COL_EAST_X[ci],
		"mid_x": COL_MID_X[ci],
		"north_z": float(rz["north"]),
		"mid_z": z_mid,
		"south_z": float(rz["south"])
	}
	return out


static func get_zone_anchor(zone_id: String) -> Vector2:
	var zd: Dictionary = _parse_zone_id(zone_id)
	return Vector2(float(zd["mid_x"]), float(zd["mid_z"]))


static func _boss_speed_kmh_for_chapter(chapter_num: int) -> float:
	# Smooth 12-chapter progression: Ch1 ~190 km/h (Galant) -> Ch12 ~415 km/h (Pagani Zonda F)
	var ch: int = clampi(chapter_num, 1, 12)
	return 170.0 + float(ch) * 20.5


static func _boss_accel_for_chapter(chapter_num: int) -> float:
	var ch: int = clampi(chapter_num, 1, 12)
	return 14.5 + float(ch) * 2.35


static func _contract_reward_cash(chapter_num: int, slot_idx: int) -> int:
	var base_rm: int = 2400 + chapter_num * 2100 + slot_idx * 450
	return int(round(float(base_rm) / 100.0)) * 100


static func _contract_reward_xp(chapter_num: int, slot_idx: int) -> int:
	return 320 + chapter_num * 185 + slot_idx * 45


# Generates 4 dynamic Turf Control contracts (one per zone of the active chapter)
static func build_chapter_turf_contracts(chapter_num: int) -> Array[Dictionary]:
	var ch: int = clampi(chapter_num, 1, 12)
	var meta: Dictionary = StoryUIScript.get_chapter_meta(ch)
	var zones: Array[String] = StoryUIScript.get_chapter_zone_ids(ch)
	var accent: Color = meta["color"]
	var crew_name: String = str(meta["crew"])
	var lt_car_id: String = CREW_LIEUTENANT_CARS[ch - 1]
	var out: Array[Dictionary] = []

	for idx: int in range(zones.size()):
		var zid: String = zones[idx]
		var zd: Dictionary = _parse_zone_id(zid)
		var z_name: String = Loc.t("zone_%s" % zid.to_lower())
		var wx: float = float(zd["west_x"])
		var ex: float = float(zd["east_x"])
		var mx: float = float(zd["mid_x"])
		var nz: float = float(zd["north_z"])
		var mz: float = float(zd["mid_z"])
		var sz: float = float(zd["south_z"])

		var cash_rm: int = _contract_reward_cash(ch, idx)
		var xp_val: int = _contract_reward_xp(ch, idx)
		var turf_pct: int = GameData.get_zone_turf(zid)
		var contract_id: String = "turf_ch%02d_%s" % [ch, zid.to_lower()]
		var mode_kind: int = (ch + idx) % 4

		var c_def: Dictionary = {
			"id": contract_id,
			"is_contract": true,
			"is_boss": false,
			"chapter": ch,
			"zone_id": zid,
			"zone_name": z_name,
			"turf_gain": 35 if mode_kind != 3 else 40,
			"turf_pct": turf_pct,
			"completed": turf_pct >= 100,
			"locked": false,
			"cash": cash_rm,
			"xp": xp_val,
			"color": accent,
			"crew": crew_name
		}

		if mode_kind == 0:
			# 1. Turf Circuit Sprint (4 flat road junctions around the zone perimeter)
			var pts_s: Array[Vector2] = [
				Vector2(ex, mz),
				Vector2(ex, nz),
				Vector2(wx, nz),
				Vector2(wx, sz)
			]
			c_def["title"] = Loc.t("story_con_sprint_title") % [zid, z_name]
			c_def["subtitle"] = Loc.t("story_con_sub_fmt") % [Loc.t("story_con_type_sprint"), int(c_def["turf_gain"]), cash_rm, xp_val]
			c_def["start"] = Vector2(mx, mz)
			c_def["stages"] = [
				{
					"type": "sprint",
					"points": pts_s,
					"time": 125.0,
					"prompt_key": "story_stage_sprint"
				}
			]
		elif mode_kind == 1:
			# 2. Syndicate Drift Takeover (score drift combo inside the zone)
			var drift_goal: int = 500 + ch * 110
			c_def["title"] = Loc.t("story_con_drift_title") % [zid, z_name]
			c_def["subtitle"] = Loc.t("story_con_sub_fmt") % [Loc.t("story_con_type_drift"), int(c_def["turf_gain"]), cash_rm, xp_val]
			c_def["start"] = Vector2(mx, mz)
			c_def["stages"] = [
				{
					"type": "drive_to",
					"points": [Vector2(mx, mz)],
					"time": 110.0,
					"prompt_key": "story_stage_arrive_zone"
				},
				{
					"type": "drift",
					"points": [Vector2(mx, mz)],
					"target_drift": drift_goal,
					"time": 70.0,
					"prompt_key": "story_stage_drift"
				}
			]
		elif mode_kind == 2:
			# 3. Underground Parts / Cargo Run + Police Escape Heat
			var pts_d: Array[Vector2] = [
				Vector2(wx, mz),
				Vector2(mx, sz),
				Vector2(ex, sz),
				Vector2(ex, nz)
			]
			var heat_amt: float = 55.0 if ch <= 3 else (95.0 if ch <= 7 else 155.0)
			var stars_lbl: int = 1 if ch <= 3 else (2 if ch <= 7 else 3)
			c_def["title"] = Loc.t("story_con_smuggle_title") % [zid, z_name]
			c_def["subtitle"] = Loc.t("story_con_sub_fmt") % [Loc.t("story_con_type_smuggle"), int(c_def["turf_gain"]), cash_rm, xp_val]
			c_def["start"] = Vector2(wx, mz)
			c_def["stages"] = [
				{
					"type": "delivery",
					"points": pts_d,
					"time": 150.0,
					"prompt_key": "story_stage_delivery"
				},
				{
					"type": "getaway",
					"heat": heat_amt,
					"stars_label": stars_lbl,
					"time": 120.0,
					"prompt_key": "story_stage_getaway"
				}
			]
		else:
			# 4. Crew Lieutenant 1v1 Street Duel (rolling/grid race along the zone highway)
			var grid_p := Vector2(wx + 60.0, nz)
			var grid_r := Vector2(wx + 60.0, nz + 5.0)
			var race_pts: Array[Vector2] = [
				Vector2(mx, nz),
				Vector2(ex, nz),
				Vector2(ex, sz),
				Vector2(mx, sz)
			]
			c_def["title"] = Loc.t("story_con_duel_title") % [zid, crew_name]
			c_def["subtitle"] = Loc.t("story_con_sub_fmt") % [Loc.t("story_con_type_duel"), int(c_def["turf_gain"]), cash_rm, xp_val]
			c_def["start"] = grid_p
			c_def["stages"] = [
				{
					"type": "crew_race",
					"car_id": lt_car_id,
					"racer_name": "%s LIEUTENANT" % crew_name,
					"accent_color": accent,
					"player_grid": grid_p,
					"rival_grid": grid_r,
					"points": race_pts,
					"laps": 1,
					"time": 155.0,
					"top_speed_kmh": _boss_speed_kmh_for_chapter(ch) * 0.88,
					"accel_mps2": _boss_accel_for_chapter(ch) * 0.88,
					"force_weather": GameConfig.WeatherMode.MALAM if (ch % 2 == 0) else -1
				}
			]

		out.append(c_def)

	return out


# Generates the Chapter Boss 1v1 Showdown (Meet Boss NPC -> Pre-Race Dialog -> 1v1 Boss Race -> Victory Dialog)
static func build_chapter_boss_showdown(chapter_num: int) -> Dictionary:
	var ch: int = clampi(chapter_num, 1, 12)
	var meta: Dictionary = StoryUIScript.get_chapter_meta(ch)
	var zones: Array[String] = StoryUIScript.get_chapter_zone_ids(ch)
	var turf_sum: Dictionary = GameData.get_chapter_turf_summary(zones)
	var turf_ready: bool = bool(turf_sum.get("ready", false))

	var boss_id: String = "boss_ch%d" % ch
	var boss_done: bool = GameData.is_boss_defeated(boss_id)
	var boss_name: String = str(meta["boss"])
	var crew_name: String = str(meta["crew"])
	var car_id: String = str(meta["car_id"])
	var car_name: String = str(meta["car_name"])
	var accent: Color = meta["color"]

	var anchor_zd: Dictionary = _parse_zone_id(zones[0])
	var end_zd: Dictionary = _parse_zone_id(zones[zones.size() - 1])
	var start_x: float = float(anchor_zd["west_x"]) + 90.0
	var start_z: float = float(anchor_zd["south_z"])
	var mid_z: float = float(anchor_zd["north_z"])
	var far_x: float = float(end_zd["east_x"])

	var meet_pos := Vector3(start_x - 16.0, 0.04, start_z + 10.5)
	var player_grid := Vector2(start_x, start_z - 3.5)
	var boss_grid := Vector2(start_x, start_z + 3.5)
	var race_pts: Array[Vector2] = [
		Vector2(float(anchor_zd["east_x"]), start_z),
		Vector2(far_x, start_z),
		Vector2(far_x, mid_z),
		Vector2(float(anchor_zd["east_x"]), mid_z),
		Vector2(start_x, mid_z)
	]

	var boss_cash: int = int(round(float(9500 + ch * 8500) / 500.0)) * 500
	var boss_xp: int = 1200 + ch * 750
	var top_kmh: float = _boss_speed_kmh_for_chapter(ch)
	var accel_v: float = _boss_accel_for_chapter(ch)
	var next_ch: int = mini(ch + 1, 12)
	var is_finale: bool = (ch == 12)

	var pre_dialog: Array[Dictionary] = [
		{
			"speaker": boss_name,
			"role": "boss",
			"role_text": "%s BOSS" % crew_name,
			"text": Loc.t("story_boss_pre_line_1") % [crew_name, car_name],
			"color": accent
		},
		{
			"speaker": "VEX",
			"role": "vex",
			"role_key": "story_role_vex",
			"text": Loc.t("story_boss_pre_line_2") % [boss_name, int(round(top_kmh))]
		}
	]
	var post_dialog: Array[Dictionary] = [
		{
			"speaker": boss_name,
			"role": "boss",
			"role_text": "%s BOSS" % crew_name,
			"text": Loc.t("story_boss_post_line_1") % crew_name,
			"color": accent
		},
		{
			"speaker": "ELENA",
			"role": "elena",
			"role_key": "story_role_elena",
			"text": Loc.t("story_boss_post_finale") if is_finale else (Loc.t("story_boss_post_line_2") % next_ch)
		}
	]

	var sub_txt: String = ""
	if not turf_ready and not boss_done:
		sub_txt = Loc.t("story_boss_req_turf") % [int(turf_sum["conquered"]), int(turf_sum["total"])]
	else:
		sub_txt = Loc.t("story_boss_sub_fmt") % [car_name, boss_cash, boss_xp]

	var out: Dictionary = {
		"id": "story_ch%02d_boss" % ch,
		"is_contract": false,
		"is_boss": true,
		"boss_id": boss_id,
		"boss_name": boss_name,
		"crew": crew_name,
		"car_name": car_name,
		"chapter": ch,
		"advance_to_chapter": 0 if is_finale else next_ch,
		"mark_campaign_complete": is_finale,
		"completed": boss_done,
		"locked": (not turf_ready) and (not boss_done),
		"title": Loc.t("story_boss_mission_title") % [ch, boss_name, crew_name],
		"subtitle": sub_txt,
		"start": Vector2(meet_pos.x, meet_pos.z),
		"cash": boss_cash,
		"xp": boss_xp,
		"color": accent,
		"stages": [
			{
				"type": "meet_npc",
				"npc": {
					"id": "npc_" + boss_id,
					"role": "boss",
					"pos": meet_pos,
					"yaw": 0.0,
					"accent_color": accent,
					"car_id": car_id,
					"car_offset": Vector3(3.1, 0.0, -0.6),
					"car_yaw_offset": 0.25,
					"show_beacon": true
				},
				"interact_label": Loc.t("story_interact_boss") % boss_name,
				"require_on_foot": false,
				"prompt_key": "story_stage_meet_boss"
			},
			{
				"type": "dialog",
				"dialog_id": "pre_" + boss_id,
				"lines": pre_dialog
			},
			{
				"type": "boss_race",
				"car_id": car_id,
				"racer_name": boss_name,
				"accent_color": accent,
				"player_grid": player_grid,
				"rival_grid": boss_grid,
				"points": race_pts,
				"laps": 2 if is_finale else 1,
				"time": 240.0 if is_finale else 185.0,
				"top_speed_kmh": top_kmh,
				"accel_mps2": accel_v,
				"force_weather": GameConfig.WeatherMode.MALAM if ch >= 2 else -1
			},
			{
				"type": "dialog",
				"dialog_id": "post_" + boss_id,
				"lines": post_dialog
			}
		]
	}
	return out
