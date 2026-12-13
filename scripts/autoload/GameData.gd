extends Node

const Loc = preload("res://scripts/utils/Loc.gd")

signal data_changed
signal cash_changed(new_cash: int, delta_amount: int)
signal language_changed(new_lang: String)
signal story_changed
signal profile_changed
signal slot_changed(slot_idx: int)

const SAVE_FILE_PATH: String = "user://save_data.json"
const SAVE_META_PATH: String = "user://save_slots_meta.json"
const SAVE_SLOT_PREFIX: String = "user://save_slot_"
const MAX_SAVE_SLOTS: int = 3
# Patch 6.25 one-time reset for pre-schema-2 saves.
# DO NOT increment SAVE_SCHEMA_VERSION in future patches — preserve user saves going forward!
const SAVE_SCHEMA_VERSION: int = 2

# Patch 6.42b: Progressive LVL 1..25 Curve (3x XP, MAX = 308,700 XP)
const MAX_LEVEL: int = 25
const MAX_XP: int = 308700
const STORY_MAX_CHAPTER: int = 12

var _level_xp_thresholds: Array[int] = [
	0,
	1200,
	2850,
	5100,
	7950,
	11550,
	15900,
	21150,
	27300,
	34350,
	42450,
	51750,
	62250,
	74100,
	87300,
	101850,
	117900,
	135450,
	154650,
	175650,
	198450,
	223050,
	249600,
	278100,
	308700
]

var _level_bonus_pcts: Array[int] = [
	0, 1, 2, 3, 4,
	5, 6, 7, 8, 9,
	10, 11, 12, 13, 14,
	15, 16, 17, 18, 19,
	20, 21, 22, 23, 25
]

var save_schema_version: int = SAVE_SCHEMA_VERSION
var language: String = "en" # "en" (default) or "ms" (Bahasa Melayu Malaysia)
var cash: int = 2500
var xp: int = 0
var owned_cars: Array[String] = [CarDatabase.DEFAULT_CAR_ID]
var selected_car_id: String = CarDatabase.DEFAULT_CAR_ID
var car_customs: Dictionary = {} # car_id -> {paint_idx, finish_idx, vinyl_idx, vinyl_color_idx, engine_lvl, tire_lvl, brake_lvl, weight_lvl}
var car_healths: Dictionary = {} # car_id -> float (0.0..100.0) persisted across Garage & restarts
var collected_crates: Array[String] = []
var missions_completed: int = 0
# Phase S1a: 72-Hour Storyline & 48-Zone Turf Control (backwards-compatible in Schema v2)
var story_chapter: int = 1
var story_completed_missions: Array[String] = []
var story_defeated_bosses: Array[String] = []
var turf_zones: Dictionary = {} # zone_id (e.g. "S4") -> int (0..100)
var story_completed_campaign: bool = false

# Phase P1a: 3-Slot Save System, Player Profile, Career Stats & Last World Resume State
var active_slot: int = 1
var player_name: String = "OUTLAW"
var avatar_color_idx: int = 0
var total_playtime_sec: float = 0.0
var total_km_driven: float = 0.0
var top_speed_kmh: float = 0.0
var last_saved_at: String = ""
var has_last_world_pos: bool = false
var last_world_pos: Vector3 = WorldMapData.PLAYER_HOUSE_SPAWN
var last_world_yaw: float = WorldMapData.PLAYER_HOUSE_YAW
var last_world_zone: String = "S4"
var last_weather_mode: int = -1

# Hidden Dev Mode session-only cheat flags (not saved to save_data.json)
var dev_mode_unlocked: bool = false
var cheat_god_mode: bool = false
var cheat_never_wanted: bool = false
var cheat_unlimited_nos: bool = false
var open_garage_directly: bool = false # Session-only: true when returning from World to Garage


func _ready() -> void:
	_load_slots_meta()
	_migrate_legacy_save_if_needed()
	load_save()


func get_language() -> String:
	return language


func set_language(lang: String, persist: bool = true) -> void:
	var clean: String = "ms" if lang == "ms" else "en"
	language = clean
	Loc.set_lang(clean)
	if persist:
		save_game()
	emit_signal("language_changed", clean)
	emit_signal("data_changed")


func toggle_language() -> String:
	var next_lang: String = "ms" if language == "en" else "en"
	set_language(next_lang, true)
	return next_lang


func _reset_to_fresh_save() -> void:
	save_schema_version = SAVE_SCHEMA_VERSION
	language = "en"
	Loc.set_lang(language)
	cash = 2500
	xp = 0
	owned_cars.clear()
	owned_cars.append(CarDatabase.DEFAULT_CAR_ID)
	selected_car_id = CarDatabase.DEFAULT_CAR_ID
	car_customs.clear()
	car_healths.clear()
	collected_crates.clear()
	missions_completed = 0
	story_chapter = 1
	story_completed_missions.clear()
	story_defeated_bosses.clear()
	turf_zones.clear()
	story_completed_campaign = false
	player_name = "OUTLAW"
	avatar_color_idx = 0
	total_playtime_sec = 0.0
	total_km_driven = 0.0
	top_speed_kmh = 0.0
	last_saved_at = ""
	has_last_world_pos = false
	last_world_pos = WorldMapData.PLAYER_HOUSE_SPAWN
	last_world_yaw = WorldMapData.PLAYER_HOUSE_YAW
	last_world_zone = "S4"
	last_weather_mode = -1
	get_car_custom(CarDatabase.DEFAULT_CAR_ID)
	car_healths[CarDatabase.DEFAULT_CAR_ID] = 100.0


# Patch 6.42b: Dev Mode fresh reset while keeping active language (EN/MY)
func reset_save_keep_language() -> void:
	var keep_lang: String = language
	_reset_to_fresh_save()
	language = "ms" if keep_lang == "ms" else "en"
	Loc.set_lang(language)
	save_game()
	emit_signal("cash_changed", cash, 0)
	emit_signal("data_changed")


func get_level() -> int:
	var clean_xp: int = maxi(xp, 0)
	var lvl: int = 1
	for i in range(1, _level_xp_thresholds.size()):
		if clean_xp >= _level_xp_thresholds[i]:
			lvl = i + 1
		else:
			break
	return clampi(lvl, 1, MAX_LEVEL)


func is_max_level() -> bool:
	return get_level() >= MAX_LEVEL


func get_xp_floor_for_level(lvl: int) -> int:
	var idx: int = clampi(lvl - 1, 0, _level_xp_thresholds.size() - 1)
	return _level_xp_thresholds[idx]


func get_xp_into_level() -> int:
	var cur_lvl: int = get_level()
	if cur_lvl >= MAX_LEVEL:
		return 0
	var floor_xp: int = _level_xp_thresholds[cur_lvl - 1]
	return maxi(xp - floor_xp, 0)


func get_xp_for_next_level() -> int:
	var cur_lvl: int = get_level()
	if cur_lvl >= MAX_LEVEL:
		return 0
	return maxi(_level_xp_thresholds[cur_lvl] - _level_xp_thresholds[cur_lvl - 1], 1)


func get_level_progress_ratio() -> float:
	if is_max_level():
		return 1.0
	var need: int = get_xp_for_next_level()
	if need <= 0:
		return 1.0
	return clampf(float(get_xp_into_level()) / float(need), 0.0, 1.0)


func get_level_cash_bonus_pct() -> int:
	var idx: int = clampi(get_level() - 1, 0, _level_bonus_pcts.size() - 1)
	return _level_bonus_pcts[idx]


func get_level_cash_bonus_mult() -> float:
	return 1.0 + float(get_level_cash_bonus_pct()) * 0.01


func add_one_level_xp() -> Dictionary:
	var cur_lvl: int = get_level()
	if cur_lvl >= MAX_LEVEL:
		var max_res: Dictionary = {
			"ok": false,
			"level": MAX_LEVEL,
			"xp_added": 0,
			"max": true
		}
		return max_res
	var next_floor: int = _level_xp_thresholds[cur_lvl]
	var delta_xp: int = maxi(next_floor - xp, 1)
	xp = mini(xp + delta_xp, MAX_XP)
	save_game()
	emit_signal("data_changed")
	var ok_res: Dictionary = {
		"ok": true,
		"level": get_level(),
		"xp_added": delta_xp,
		"max": is_max_level()
	}
	return ok_res

func set_max_level_xp() -> Dictionary:
	if is_max_level() and xp >= MAX_XP:
		var max_res: Dictionary = {
			"ok": false,
			"level": MAX_LEVEL,
			"xp_added": 0,
			"max": true
		}
		return max_res
	var delta_xp: int = maxi(MAX_XP - xp, 0)
	xp = MAX_XP
	save_game()
	emit_signal("data_changed")
	var ok_res: Dictionary = {
		"ok": true,
		"level": MAX_LEVEL,
		"xp_added": delta_xp,
		"max": true
	}
	return ok_res


func is_car_level_unlocked(car_id: String) -> bool:
	return get_level() >= CarDatabase.get_car_required_level(car_id)


func can_buy_car(car_id: String) -> Dictionary:
	if not CarDatabase.has_car_id(car_id):
		var bad: Dictionary = {"ok": false, "reason": "invalid", "req_level": 1, "price": 0, "short": 0}
		return bad
	var info: Dictionary = CarDatabase.get_car_by_id(car_id)
	var price: int = int(info["price"])
	var req_lvl: int = CarDatabase.get_car_required_level(car_id)
	if is_car_owned(car_id):
		var owned_res: Dictionary = {"ok": true, "reason": "owned", "req_level": req_lvl, "price": price, "short": 0}
		return owned_res
	if get_level() < req_lvl:
		var lvl_res: Dictionary = {"ok": false, "reason": "level", "req_level": req_lvl, "price": price, "short": 0}
		return lvl_res
	if cash < price:
		var cash_res: Dictionary = {"ok": false, "reason": "cash", "req_level": req_lvl, "price": price, "short": maxi(price - cash, 1)}
		return cash_res
	var ok_res: Dictionary = {"ok": true, "reason": "ok", "req_level": req_lvl, "price": price, "short": 0}
	return ok_res


func is_upgrade_stage_unlocked(next_stage: int) -> bool:
	return get_level() >= CarDatabase.get_upgrade_required_level(next_stage)


func _default_custom(car_id: String) -> Dictionary:
	var base_info: Dictionary = CarDatabase.get_car_by_id(car_id)
	var default_paint: int = -1 if bool(base_info.get("preserve_livery", false)) else 0
	return {
		"paint_idx": default_paint,
		"finish_idx": 1, # Metallic default
		"vinyl_idx": 0, # 0 = No vinyl (always stock clean on purchase)
		"vinyl_color_idx": 0, # 0 = White
		"engine_lvl": 0,
		"tire_lvl": 0,
		"brake_lvl": 0,
		"weight_lvl": 0
	}


func get_car_custom(car_id: String) -> Dictionary:
	if not car_customs.has(car_id):
		car_customs[car_id] = _default_custom(car_id)
	var c: Dictionary = car_customs[car_id]
	if not c.has("vinyl_idx"):
		c["vinyl_idx"] = 0
	if not c.has("vinyl_color_idx"):
		c["vinyl_color_idx"] = 0
	return c


func get_car_health(car_id: String = "") -> float:
	var cid: String = selected_car_id if car_id == "" else car_id
	if not car_healths.has(cid):
		car_healths[cid] = 100.0
	return clampf(float(car_healths[cid]), 0.0, 100.0)


func set_car_health(car_id: String, hp: float, persist: bool = true) -> void:
	var cid: String = selected_car_id if car_id == "" else car_id
	if cid == "":
		return
	car_healths[cid] = clampf(hp, 0.0, 100.0)
	if persist:
		save_game()


func is_car_owned(car_id: String) -> bool:
	return owned_cars.has(car_id)


func add_cash(amount: int) -> void:
	if amount <= 0:
		return
	cash += amount
	save_game()
	emit_signal("cash_changed", cash, amount)
	emit_signal("data_changed")


func spend_cash(amount: int) -> bool:
	if amount <= 0:
		return true
	if cash < amount:
		return false
	cash -= amount
	save_game()
	emit_signal("cash_changed", cash, -amount)
	emit_signal("data_changed")
	return true


func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	if xp < MAX_XP:
		xp = mini(xp + amount, MAX_XP)
	save_game()
	emit_signal("data_changed")


func buy_car(car_id: String) -> bool:
	if not CarDatabase.has_car_id(car_id):
		return false
	if is_car_owned(car_id):
		select_car(car_id)
		return true
	if not is_car_level_unlocked(car_id):
		return false
	var info: Dictionary = CarDatabase.get_car_by_id(car_id)
	var price: int = int(info["price"])
	if not spend_cash(price):
		return false
	owned_cars.append(car_id)
	selected_car_id = car_id
	get_car_custom(car_id)
	car_healths[car_id] = 100.0
	save_game()
	emit_signal("data_changed")
	return true


func select_car(car_id: String) -> bool:
	if not is_car_owned(car_id) or not CarDatabase.has_car_id(car_id):
		return false
	selected_car_id = car_id
	get_car_custom(car_id)
	save_game()
	emit_signal("data_changed")
	return true


func set_car_paint(car_id: String, paint_idx: int, finish_idx: int) -> void:
	var c: Dictionary = get_car_custom(car_id)
	var swatches: Array[Dictionary] = CarDatabase.get_paint_swatches()
	var finishes: Array[Dictionary] = CarDatabase.get_paint_finishes()
	if paint_idx < 0:
		c["paint_idx"] = -1
	else:
		c["paint_idx"] = posmod(paint_idx, swatches.size())
	c["finish_idx"] = posmod(finish_idx, finishes.size())
	car_customs[car_id] = c
	save_game()
	emit_signal("data_changed")


func purchase_car_cosmetics(car_id: String, paint_idx: int, finish_idx: int, vinyl_idx: int, vinyl_color_idx: int) -> Dictionary:
	if not is_car_owned(car_id):
		var not_own: Dictionary = {"ok": false, "cost": 0, "reason": "not_owned"}
		return not_own

	var c: Dictionary = get_car_custom(car_id)
	var swatches: Array[Dictionary] = CarDatabase.get_paint_swatches()
	var finishes: Array[Dictionary] = CarDatabase.get_paint_finishes()
	var vinyls: Array[Dictionary] = CarDatabase.get_vinyl_patterns()
	var vcols: Array[Dictionary] = CarDatabase.get_vinyl_colors()

	var cur_p: int = int(c.get("paint_idx", -1))
	var cur_f: int = posmod(int(c.get("finish_idx", 1)), finishes.size())
	var cur_v: int = clampi(int(c.get("vinyl_idx", 0)), 0, vinyls.size() - 1)
	var cur_vc: int = posmod(int(c.get("vinyl_color_idx", 0)), vcols.size())

	var clean_p: int = -1 if paint_idx < 0 else posmod(paint_idx, swatches.size())
	var clean_f: int = cur_f if clean_p < 0 else posmod(finish_idx, finishes.size())
	var clean_v: int = clampi(vinyl_idx, 0, vinyls.size() - 1)
	var clean_vc: int = cur_vc if clean_v == 0 else posmod(vinyl_color_idx, vcols.size())

	var cost: int = CarDatabase.compute_cosmetic_change_cost(
		cur_p, cur_f, cur_v, cur_vc,
		clean_p, clean_f, clean_v, clean_vc
	)
	if cost > 0 and not spend_cash(cost):
		var lack: Dictionary = {"ok": false, "cost": cost, "short": maxi(cost - cash, 1), "reason": "cash"}
		return lack

	c["paint_idx"] = clean_p
	c["finish_idx"] = clean_f
	c["vinyl_idx"] = clean_v
	c["vinyl_color_idx"] = clean_vc
	car_customs[car_id] = c
	save_game()
	emit_signal("data_changed")
	var ok_res: Dictionary = {"ok": true, "cost": cost}
	return ok_res


func buy_upgrade(car_id: String, stat_key: String) -> bool:
	if not is_car_owned(car_id):
		return false
	var c: Dictionary = get_car_custom(car_id)
	var cur_lvl: int = int(c.get(stat_key, 0))
	if cur_lvl >= CarDatabase.MAX_UPGRADE_STAGE:
		return false
	var next_stage: int = cur_lvl + 1
	if not is_upgrade_stage_unlocked(next_stage):
		return false
	var cost: int = CarDatabase.get_upgrade_cost(cur_lvl, car_id)
	if not spend_cash(cost):
		return false
	c[stat_key] = next_stage
	car_customs[car_id] = c
	save_game()
	emit_signal("data_changed")
	return true


func is_crate_collected(crate_id: String) -> bool:
	return collected_crates.has(crate_id)


func mark_crate_collected(crate_id: String, reward_cash: int = 400, reward_xp: int = 80) -> bool:
	if collected_crates.has(crate_id):
		return false
	collected_crates.append(crate_id)
	cash += reward_cash
	if xp < MAX_XP and reward_xp > 0:
		xp = mini(xp + reward_xp, MAX_XP)
	save_game()
	emit_signal("cash_changed", cash, reward_cash)
	emit_signal("data_changed")
	return true


func record_mission_complete(reward_cash: int, reward_xp: int) -> void:
	missions_completed += 1
	cash += reward_cash
	if xp < MAX_XP and reward_xp > 0:
		xp = mini(xp + reward_xp, MAX_XP)
	save_game()
	emit_signal("cash_changed", cash, reward_cash)
	emit_signal("data_changed")


# ==============================================================================
# PHASE S1a — 12-CHAPTER STORYLINE & 48-ZONE TURF CONTROL HELPERS (SCHEMA v2)
# ==============================================================================
func get_story_chapter() -> int:
	return clampi(story_chapter, 1, STORY_MAX_CHAPTER)


func is_story_mission_done(mission_id: String) -> bool:
	return story_completed_missions.has(mission_id)


func is_boss_defeated(boss_id: String) -> bool:
	return story_defeated_bosses.has(boss_id)


func get_zone_turf(zone_id: String) -> int:
	var key: String = zone_id.strip_edges().to_upper()
	if not turf_zones.has(key):
		return 0
	return clampi(int(turf_zones[key]), 0, 100)


func is_zone_conquered(zone_id: String) -> bool:
	return get_zone_turf(zone_id) >= 100


func add_zone_turf(zone_id: String, delta_pct: int, persist: bool = true) -> int:
	var key: String = zone_id.strip_edges().to_upper()
	if key == "":
		return 0
	var cur: int = get_zone_turf(key)
	var nxt: int = clampi(cur + delta_pct, 0, 100)
	turf_zones[key] = nxt
	if persist:
		save_game()
	emit_signal("story_changed")
	emit_signal("data_changed")
	return nxt


func set_zone_turf(zone_id: String, pct: int, persist: bool = true) -> int:
	var key: String = zone_id.strip_edges().to_upper()
	if key == "":
		return 0
	var clean_pct: int = clampi(pct, 0, 100)
	turf_zones[key] = clean_pct
	if persist:
		save_game()
	emit_signal("story_changed")
	emit_signal("data_changed")
	return clean_pct


func get_chapter_turf_summary(zone_ids: Array[String]) -> Dictionary:
	var total_cnt: int = zone_ids.size()
	if total_cnt <= 0:
		var empty_sum: Dictionary = {"conquered": 0, "total": 0, "avg_pct": 100, "ready": true}
		return empty_sum
	var conquered: int = 0
	var sum_pct: int = 0
	for zid: String in zone_ids:
		var p: int = get_zone_turf(zid)
		sum_pct += p
		if p >= 100:
			conquered += 1
	var avg_pct: int = int(round(float(sum_pct) / float(total_cnt)))
	var res: Dictionary = {
		"conquered": conquered,
		"total": total_cnt,
		"avg_pct": avg_pct,
		"ready": conquered >= total_cnt
	}
	return res


func get_total_conquered_zones() -> int:
	var count: int = 0
	for k: Variant in turf_zones.keys():
		if int(turf_zones[k]) >= 100:
			count += 1
	return count


func complete_story_mission(
	mission_id: String,
	reward_cash: int,
	reward_xp: int,
	boss_id: String = "",
	advance_to_chapter: int = 0,
	mark_campaign_complete: bool = false
) -> bool:
	var first_clear: bool = not story_completed_missions.has(mission_id)
	if first_clear and mission_id != "":
		story_completed_missions.append(mission_id)
	if boss_id != "" and not story_defeated_bosses.has(boss_id):
		story_defeated_bosses.append(boss_id)
	if advance_to_chapter > story_chapter:
		story_chapter = clampi(advance_to_chapter, 1, STORY_MAX_CHAPTER)
	if mark_campaign_complete:
		story_completed_campaign = true

	missions_completed += 1
	var grant_cash: int = maxi(reward_cash, 0)
	var grant_xp: int = maxi(reward_xp, 0)
	cash += grant_cash
	if xp < MAX_XP and grant_xp > 0:
		xp = mini(xp + grant_xp, MAX_XP)

	save_game()
	if grant_cash > 0:
		emit_signal("cash_changed", cash, grant_cash)
	emit_signal("story_changed")
	emit_signal("data_changed")
	return first_clear


func record_story_rematch_reward(reward_cash: int, reward_xp: int, zone_id: String = "", turf_gain: int = 0) -> void:
	missions_completed += 1
	var grant_cash: int = maxi(reward_cash, 0)
	var grant_xp: int = maxi(reward_xp, 0)
	cash += grant_cash
	if xp < MAX_XP and grant_xp > 0:
		xp = mini(xp + grant_xp, MAX_XP)
	if zone_id != "" and turf_gain != 0:
		var key: String = zone_id.strip_edges().to_upper()
		turf_zones[key] = clampi(get_zone_turf(key) + turf_gain, 0, 100)
	save_game()
	if grant_cash > 0:
		emit_signal("cash_changed", cash, grant_cash)
	emit_signal("story_changed")
	emit_signal("data_changed")


func dev_advance_story_chapter(chapter_zone_ids: Array[String] = []) -> int:
	for zid: String in chapter_zone_ids:
		var key: String = zid.strip_edges().to_upper()
		if key != "":
			turf_zones[key] = 100
	if story_chapter < STORY_MAX_CHAPTER:
		story_chapter += 1
	else:
		story_completed_campaign = true
	save_game()
	emit_signal("story_changed")
	emit_signal("data_changed")
	return story_chapter


func dev_reset_story_only() -> void:
	story_chapter = 1
	story_completed_missions.clear()
	story_defeated_bosses.clear()
	turf_zones.clear()
	story_completed_campaign = false
	save_game()
	emit_signal("story_changed")
	emit_signal("data_changed")


func get_active_upgrade_ratio() -> float:
	var c: Dictionary = get_car_custom(selected_car_id)
	var eng: int = clampi(int(c.get("engine_lvl", 0)), 0, CarDatabase.MAX_UPGRADE_STAGE)
	var tire: int = clampi(int(c.get("tire_lvl", 0)), 0, CarDatabase.MAX_UPGRADE_STAGE)
	var brk: int = clampi(int(c.get("brake_lvl", 0)), 0, CarDatabase.MAX_UPGRADE_STAGE)
	var wgt: int = clampi(int(c.get("weight_lvl", 0)), 0, CarDatabase.MAX_UPGRADE_STAGE)
	var total_max: float = float(CarDatabase.MAX_UPGRADE_STAGE * 4)
	if total_max <= 0.0:
		return 0.0
	return clampf(float(eng + tire + brk + wgt) / total_max, 0.0, 1.0)


func get_active_physics_profile() -> Dictionary:
	var custom: Dictionary = get_car_custom(selected_car_id)
	return CarDatabase.compute_upgraded_profile(selected_car_id, custom)


func get_active_visual_config() -> Dictionary:
	var base_info: Dictionary = CarDatabase.get_car_by_id(selected_car_id)
	var custom: Dictionary = get_car_custom(selected_car_id)
	var swatches: Array[Dictionary] = CarDatabase.get_paint_swatches()
	var finishes: Array[Dictionary] = CarDatabase.get_paint_finishes()
	var vinyls: Array[Dictionary] = CarDatabase.get_vinyl_patterns()
	var vcols: Array[Dictionary] = CarDatabase.get_vinyl_colors()
	var raw_p: int = int(custom.get("paint_idx", -1))
	var f_idx: int = posmod(int(custom.get("finish_idx", 1)), finishes.size())
	var finish: Dictionary = finishes[f_idx]
	var use_orig: bool = (raw_p < 0)
	var p_idx: int = 0 if use_orig else posmod(raw_p, swatches.size())
	var swatch: Dictionary = swatches[p_idx]
	var v_idx: int = clampi(int(custom.get("vinyl_idx", 0)), 0, vinyls.size() - 1)
	var vc_idx: int = posmod(int(custom.get("vinyl_color_idx", 0)), vcols.size())
	var vcol_dict: Dictionary = vcols[vc_idx]
	var out: Dictionary = {
		"car_id": selected_car_id,
		"model_path": CarDatabase.resolve_vehicle_model_path(selected_car_id),
		"model_yaw_deg": float(base_info.get("model_yaw_deg", 0.0)),
		"target_length": float(base_info.get("target_length", 0.0)),
		"target_width": float(base_info.get("target_width", 0.0)),
		"use_original_livery": use_orig,
		"color": swatch["color"],
		"metallic": float(finish["metallic"]),
		"roughness": float(finish["roughness"]),
		"vinyl_idx": v_idx,
		"vinyl_color": vcol_dict["color"]
	}
	return out


# ==============================================================================
# PHASE P1a — 3-SLOT SAVE SYSTEM, PLAYER PROFILE, CAREER STATS & LAST LOCATION
# ==============================================================================
static func get_avatar_colors() -> Array[Color]:
	var out: Array[Color] = [
		Color(0.98, 0.52, 0.14), # Outlaw Orange
		Color(0.18, 0.88, 0.98), # Street Cyan
		Color(0.24, 0.94, 0.52), # Drift Green
		Color(0.96, 0.24, 0.62), # Neon Magenta
		Color(0.98, 0.80, 0.18), # Apex Gold
		Color(0.46, 0.58, 1.00)  # Midnight Blue
	]
	return out


func get_slot_file_path(slot_idx: int = -1) -> String:
	var idx: int = clampi(active_slot if slot_idx < 0 else slot_idx, 1, MAX_SAVE_SLOTS)
	return "%s%d.json" % [SAVE_SLOT_PREFIX, idx]


func slot_exists(slot_idx: int) -> bool:
	return FileAccess.file_exists(get_slot_file_path(slot_idx))


func _load_slots_meta() -> void:
	active_slot = 1
	if not FileAccess.file_exists(SAVE_META_PATH):
		return
	var f: FileAccess = FileAccess.open(SAVE_META_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed as Dictionary
		active_slot = clampi(int(d.get("active_slot", 1)), 1, MAX_SAVE_SLOTS)


func _save_slots_meta() -> void:
	var f: FileAccess = FileAccess.open(SAVE_META_PATH, FileAccess.WRITE)
	if f == null:
		return
	var meta: Dictionary = {
		"active_slot": clampi(active_slot, 1, MAX_SAVE_SLOTS)
	}
	f.store_string(JSON.stringify(meta, "\t"))
	f.close()


func _migrate_legacy_save_if_needed() -> void:
	var slot1_path: String = get_slot_file_path(1)
	if FileAccess.file_exists(slot1_path):
		return
	if not FileAccess.file_exists(SAVE_FILE_PATH):
		return
	var f_in: FileAccess = FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
	if f_in == null:
		return
	var raw_txt: String = f_in.get_as_text()
	f_in.close()
	var parsed: Variant = JSON.parse_string(raw_txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var f_out: FileAccess = FileAccess.open(slot1_path, FileAccess.WRITE)
	if f_out == null:
		return
	f_out.store_string(raw_txt)
	f_out.close()
	active_slot = 1
	_save_slots_meta()


func _sanitize_callsign(raw_name: String) -> String:
	var clean: String = raw_name.strip_edges()
	if clean == "":
		return "OUTLAW"
	if clean.length() > 18:
		clean = clean.substr(0, 18)
	return clean


func set_player_profile(new_name: String, color_idx: int = -1, persist: bool = true) -> void:
	player_name = _sanitize_callsign(new_name)
	if color_idx >= 0:
		avatar_color_idx = posmod(color_idx, get_avatar_colors().size())
	if persist:
		save_game()
	emit_signal("profile_changed")
	emit_signal("data_changed")


func get_player_rank_key(chapter_val: int = -1, campaign_done: bool = false) -> String:
	var ch: int = get_story_chapter() if chapter_val < 0 else clampi(chapter_val, 1, STORY_MAX_CHAPTER)
	var done_all: bool = story_completed_campaign if chapter_val < 0 else campaign_done
	if done_all:
		return "rank_apex_king"
	if ch >= 11:
		return "rank_syndicate_legend"
	if ch >= 9:
		return "rank_bay_phantom"
	if ch >= 7:
		return "rank_touge_master"
	if ch >= 5:
		return "rank_highway_outlaw"
	if ch >= 3:
		return "rank_midnight_runner"
	if ch == 2:
		return "rank_harbor_challenger"
	return "rank_street_rookie"


static func format_playtime(sec_val: float) -> String:
	var total_min: int = maxi(int(floor(sec_val / 60.0)), 0)
	var hrs: int = int(total_min / 60)
	var mins: int = total_min % 60
	return Loc.t("prof_playtime_fmt") % [hrs, mins]


func record_world_session_stats(dt_sec: float, dist_km: float, cur_speed_kmh: float) -> void:
	if dt_sec > 0.0 and dt_sec < 2.0:
		total_playtime_sec += dt_sec
	if dist_km > 0.0 and dist_km < 0.5:
		total_km_driven += dist_km
	if cur_speed_kmh > top_speed_kmh and cur_speed_kmh < 700.0:
		top_speed_kmh = cur_speed_kmh


func is_quick_resume_enabled() -> bool:
	return bool(GameConfig.get_setting("quick_resume", false))


func _is_position_safe_for_resume(pos: Vector3) -> bool:
	if pos.y < -0.2 or pos.y > 55.0:
		return false
	if WorldMapData.is_out_of_bounds(pos):
		return false
	if WorldMapData.is_in_strait_water(pos):
		return false
	# Reject Central Roundabout island & monument at (0, 0) so cars never spawn inside the pillar
	var center_dist_sq: float = pos.x * pos.x + pos.z * pos.z
	if center_dist_sq < 1296.0: # 36m radius around (0, 0)
		return false
	return true


func save_world_resume_state(pos: Vector3, yaw: float, weather_mode: int, car_hp: float, persist: bool = true) -> bool:
	set_car_health(selected_car_id, car_hp, false)
	if _is_position_safe_for_resume(pos):
		has_last_world_pos = true
		last_world_pos = Vector3(pos.x, maxf(pos.y, 0.36), pos.z)
		last_world_yaw = yaw
		last_world_zone = WorldMapData.get_zone_name(pos)
		last_weather_mode = posmod(weather_mode, GameConfig.WEATHER_COUNT)
	if persist:
		save_game()
	return has_last_world_pos


func get_safe_resume_transform() -> Dictionary:
	if has_last_world_pos and _is_position_safe_for_resume(last_world_pos):
		var res_ok: Dictionary = {
			"pos": Vector3(last_world_pos.x, maxf(last_world_pos.y, 0.36), last_world_pos.z),
			"yaw": last_world_yaw,
			"resumed": true,
			"weather": last_weather_mode
		}
		return res_ok
	var fallback: Dictionary = {
		"pos": WorldMapData.PLAYER_HOUSE_SPAWN,
		"yaw": WorldMapData.PLAYER_HOUSE_YAW,
		"resumed": false,
		"weather": -1
	}
	return fallback


func clear_last_world_pos() -> void:
	has_last_world_pos = false
	last_world_pos = WorldMapData.PLAYER_HOUSE_SPAWN
	last_world_yaw = WorldMapData.PLAYER_HOUSE_YAW
	last_world_zone = "S4"
	last_weather_mode = -1


func _level_from_xp_value(xp_val: int) -> int:
	var clean_xp: int = maxi(xp_val, 0)
	var lvl: int = 1
	for i: int in range(1, _level_xp_thresholds.size()):
		if clean_xp >= _level_xp_thresholds[i]:
			lvl = i + 1
		else:
			break
	return clampi(lvl, 1, MAX_LEVEL)


func get_slot_summary(slot_idx: int) -> Dictionary:
	var idx: int = clampi(slot_idx, 1, MAX_SAVE_SLOTS)
	if idx == active_slot:
		var active_out: Dictionary = {
			"slot": idx,
			"exists": true,
			"is_active": true,
			"player_name": player_name,
			"avatar_color_idx": avatar_color_idx,
			"level": get_level(),
			"cash": cash,
			"story_chapter": get_story_chapter(),
			"story_completed_campaign": story_completed_campaign,
			"conquered_zones": get_total_conquered_zones(),
			"bosses_defeated": story_defeated_bosses.size(),
			"owned_cars_count": owned_cars.size(),
			"selected_car_id": selected_car_id,
			"playtime_sec": total_playtime_sec,
			"total_km": total_km_driven,
			"top_speed_kmh": top_speed_kmh,
			"last_saved_at": last_saved_at,
			"last_world_zone": last_world_zone
		}
		return active_out

	var path: String = get_slot_file_path(idx)
	if not FileAccess.file_exists(path):
		var empty_out: Dictionary = {
			"slot": idx,
			"exists": false,
			"is_active": false,
			"player_name": "",
			"avatar_color_idx": (idx - 1) % get_avatar_colors().size(),
			"level": 1,
			"cash": 2500,
			"story_chapter": 1,
			"story_completed_campaign": false,
			"conquered_zones": 0,
			"bosses_defeated": 0,
			"owned_cars_count": 1,
			"selected_car_id": CarDatabase.DEFAULT_CAR_ID,
			"playtime_sec": 0.0,
			"total_km": 0.0,
			"top_speed_kmh": 0.0,
			"last_saved_at": "",
			"last_world_zone": ""
		}
		return empty_out

	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"slot": idx, "exists": false, "is_active": false}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"slot": idx, "exists": false, "is_active": false}

	var d: Dictionary = parsed as Dictionary
	var conq: int = 0
	var raw_t: Variant = d.get("turf_zones", {})
	if typeof(raw_t) == TYPE_DICTIONARY:
		var td: Dictionary = raw_t as Dictionary
		for tk: Variant in td.keys():
			if int(td[tk]) >= 100:
				conq += 1

	var bosses_cnt: int = 0
	var raw_b: Variant = d.get("story_defeated_bosses", [])
	if typeof(raw_b) == TYPE_ARRAY:
		bosses_cnt = (raw_b as Array).size()

	var owned_cnt: int = 1
	var raw_o: Variant = d.get("owned_cars", [])
	if typeof(raw_o) == TYPE_ARRAY:
		owned_cnt = maxi((raw_o as Array).size(), 1)

	var out: Dictionary = {
		"slot": idx,
		"exists": true,
		"is_active": false,
		"player_name": _sanitize_callsign(str(d.get("player_name", "OUTLAW"))),
		"avatar_color_idx": posmod(int(d.get("avatar_color_idx", 0)), get_avatar_colors().size()),
		"level": _level_from_xp_value(int(d.get("xp", 0))),
		"cash": maxi(int(d.get("cash", 2500)), 0),
		"story_chapter": clampi(int(d.get("story_chapter", 1)), 1, STORY_MAX_CHAPTER),
		"story_completed_campaign": bool(d.get("story_completed_campaign", false)),
		"conquered_zones": conq,
		"bosses_defeated": bosses_cnt,
		"owned_cars_count": owned_cnt,
		"selected_car_id": str(d.get("selected_car_id", CarDatabase.DEFAULT_CAR_ID)),
		"playtime_sec": maxf(float(d.get("total_playtime_sec", 0.0)), 0.0),
		"total_km": maxf(float(d.get("total_km_driven", 0.0)), 0.0),
		"top_speed_kmh": maxf(float(d.get("top_speed_kmh", 0.0)), 0.0),
		"last_saved_at": str(d.get("last_saved_at", "")),
		"last_world_zone": str(d.get("last_world_zone", ""))
	}
	return out


func select_slot(slot_idx: int, create_if_empty: bool = true) -> bool:
	var target_slot: int = clampi(slot_idx, 1, MAX_SAVE_SLOTS)
	if not create_if_empty and not slot_exists(target_slot):
		return false
	var prev_lang: String = language
	active_slot = target_slot
	_save_slots_meta()
	if not slot_exists(active_slot):
		_reset_to_fresh_save()
		language = prev_lang
		Loc.set_lang(language)
		save_game()
	else:
		load_save()
	emit_signal("slot_changed", active_slot)
	emit_signal("profile_changed")
	emit_signal("story_changed")
	emit_signal("cash_changed", cash, 0)
	emit_signal("data_changed")
	return true


func start_new_slot_game(slot_idx: int, callsign: String = "OUTLAW", color_idx: int = 0) -> void:
	var keep_lang: String = language
	active_slot = clampi(slot_idx, 1, MAX_SAVE_SLOTS)
	_save_slots_meta()
	_reset_to_fresh_save()
	language = "ms" if keep_lang == "ms" else "en"
	Loc.set_lang(language)
	player_name = _sanitize_callsign(callsign)
	avatar_color_idx = posmod(color_idx, get_avatar_colors().size())
	save_game()
	emit_signal("slot_changed", active_slot)
	emit_signal("profile_changed")
	emit_signal("story_changed")
	emit_signal("cash_changed", cash, 0)
	emit_signal("data_changed")


func delete_slot(slot_idx: int) -> void:
	var target: int = clampi(slot_idx, 1, MAX_SAVE_SLOTS)
	var path: String = get_slot_file_path(target)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if target == active_slot:
		var keep_lang: String = language
		_reset_to_fresh_save()
		language = "ms" if keep_lang == "ms" else "en"
		Loc.set_lang(language)
		save_game()
		emit_signal("story_changed")
		emit_signal("cash_changed", cash, 0)
	emit_signal("profile_changed")
	emit_signal("data_changed")


func save_game() -> void:
	last_saved_at = Time.get_datetime_string_from_system(false, true).substr(0, 16)
	var payload: Dictionary = {
		"save_schema_version": SAVE_SCHEMA_VERSION,
		"language": language,
		"player_name": player_name,
		"avatar_color_idx": avatar_color_idx,
		"total_playtime_sec": snappedf(total_playtime_sec, 0.1),
		"total_km_driven": snappedf(total_km_driven, 0.01),
		"top_speed_kmh": snappedf(top_speed_kmh, 0.1),
		"last_saved_at": last_saved_at,
		"has_last_world_pos": has_last_world_pos,
		"last_world_pos": {"x": snappedf(last_world_pos.x, 0.01), "y": snappedf(last_world_pos.y, 0.01), "z": snappedf(last_world_pos.z, 0.01)},
		"last_world_yaw": snappedf(last_world_yaw, 0.001),
		"last_world_zone": last_world_zone,
		"last_weather_mode": last_weather_mode,
		"cash": cash,
		"xp": xp,
		"owned_cars": owned_cars,
		"selected_car_id": selected_car_id,
		"car_customs": car_customs,
		"car_healths": car_healths,
		"collected_crates": collected_crates,
		"missions_completed": missions_completed,
		"story_chapter": story_chapter,
		"story_completed_missions": story_completed_missions,
		"story_defeated_bosses": story_defeated_bosses,
		"turf_zones": turf_zones,
		"story_completed_campaign": story_completed_campaign
	}
	var slot_path: String = get_slot_file_path(active_slot)
	var f: FileAccess = FileAccess.open(slot_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	_save_slots_meta()


func load_save() -> void:
	var slot_path: String = get_slot_file_path(active_slot)
	if not FileAccess.file_exists(slot_path):
		_reset_to_fresh_save()
		save_game()
		return
	var f: FileAccess = FileAccess.open(slot_path, FileAccess.READ)
	if f == null:
		_reset_to_fresh_save()
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		DirAccess.remove_absolute(slot_path)
		_reset_to_fresh_save()
		save_game()
		return

	var data: Dictionary = parsed as Dictionary
	var file_schema: int = int(data.get("save_schema_version", 1))
	if file_schema < SAVE_SCHEMA_VERSION:
		DirAccess.remove_absolute(slot_path)
		_reset_to_fresh_save()
		save_game()
		return

	save_schema_version = file_schema
	var raw_lang: String = str(data.get("language", "en")).strip_edges().to_lower()
	language = "ms" if raw_lang == "ms" else "en"
	Loc.set_lang(language)

	cash = maxi(int(data.get("cash", 2500)), 0)
	xp = maxi(int(data.get("xp", 0)), 0)
	missions_completed = maxi(int(data.get("missions_completed", 0)), 0)

	var migrated: bool = false
	var raw_owned: Variant = data.get("owned_cars", [])
	owned_cars.clear()
	if typeof(raw_owned) == TYPE_ARRAY:
		var owned_arr: Array = raw_owned as Array
		for item: Variant in owned_arr:
			var cid: String = str(item)
			if CarDatabase.has_car_id(cid) and not owned_cars.has(cid):
				owned_cars.append(cid)
			else:
				migrated = true

	# Always guarantee starter car (1993 Mitsubishi Galant) is owned after migration
	if not owned_cars.has(CarDatabase.DEFAULT_CAR_ID):
		owned_cars.insert(0, CarDatabase.DEFAULT_CAR_ID)
		migrated = true

	var raw_selected: String = str(data.get("selected_car_id", owned_cars[0]))
	if not owned_cars.has(raw_selected) or not CarDatabase.has_car_id(raw_selected):
		selected_car_id = owned_cars[0]
		migrated = true
	else:
		selected_car_id = raw_selected

	var raw_customs: Variant = data.get("car_customs", {})
	car_customs.clear()
	if typeof(raw_customs) == TYPE_DICTIONARY:
		var customs_dict: Dictionary = raw_customs as Dictionary
		for k: Variant in customs_dict.keys():
			var cid_key: String = str(k)
			if CarDatabase.has_car_id(cid_key):
				car_customs[cid_key] = customs_dict[k]
			else:
				migrated = true
	get_car_custom(selected_car_id)

	var raw_healths: Variant = data.get("car_healths", {})
	car_healths.clear()
	if typeof(raw_healths) == TYPE_DICTIONARY:
		var healths_dict: Dictionary = raw_healths as Dictionary
		for hk: Variant in healths_dict.keys():
			var h_cid: String = str(hk)
			if CarDatabase.has_car_id(h_cid):
				car_healths[h_cid] = clampf(float(healths_dict[hk]), 0.0, 100.0)
	if not car_healths.has(selected_car_id):
		car_healths[selected_car_id] = 100.0

	var raw_crates: Variant = data.get("collected_crates", [])
	collected_crates.clear()
	if typeof(raw_crates) == TYPE_ARRAY:
		var crates_arr: Array = raw_crates as Array
		for item: Variant in crates_arr:
			collected_crates.append(str(item))

	story_chapter = clampi(int(data.get("story_chapter", 1)), 1, STORY_MAX_CHAPTER)
	story_completed_campaign = bool(data.get("story_completed_campaign", false))

	story_completed_missions.clear()
	var raw_story_done: Variant = data.get("story_completed_missions", [])
	if typeof(raw_story_done) == TYPE_ARRAY:
		var sd_arr: Array = raw_story_done as Array
		for s_item: Variant in sd_arr:
			var sid: String = str(s_item)
			if sid != "" and not story_completed_missions.has(sid):
				story_completed_missions.append(sid)

	story_defeated_bosses.clear()
	var raw_bosses: Variant = data.get("story_defeated_bosses", [])
	if typeof(raw_bosses) == TYPE_ARRAY:
		var b_arr: Array = raw_bosses as Array
		for b_item: Variant in b_arr:
			var bid: String = str(b_item)
			if bid != "" and not story_defeated_bosses.has(bid):
				story_defeated_bosses.append(bid)

	turf_zones.clear()
	var raw_turf: Variant = data.get("turf_zones", {})
	if typeof(raw_turf) == TYPE_DICTIONARY:
		var t_dict: Dictionary = raw_turf as Dictionary
		for tk: Variant in t_dict.keys():
			var z_key: String = str(tk).strip_edges().to_upper()
			if z_key != "":
				turf_zones[z_key] = clampi(int(t_dict[tk]), 0, 100)

	player_name = _sanitize_callsign(str(data.get("player_name", "OUTLAW")))
	avatar_color_idx = posmod(int(data.get("avatar_color_idx", 0)), get_avatar_colors().size())
	total_playtime_sec = maxf(float(data.get("total_playtime_sec", 0.0)), 0.0)
	total_km_driven = maxf(float(data.get("total_km_driven", 0.0)), 0.0)
	top_speed_kmh = maxf(float(data.get("top_speed_kmh", 0.0)), 0.0)
	last_saved_at = str(data.get("last_saved_at", ""))
	has_last_world_pos = bool(data.get("has_last_world_pos", false))
	last_world_yaw = float(data.get("last_world_yaw", WorldMapData.PLAYER_HOUSE_YAW))
	last_world_zone = str(data.get("last_world_zone", "S4"))
	last_weather_mode = int(data.get("last_weather_mode", -1))

	last_world_pos = WorldMapData.PLAYER_HOUSE_SPAWN
	var raw_pos: Variant = data.get("last_world_pos", null)
	if typeof(raw_pos) == TYPE_DICTIONARY:
		var pd: Dictionary = raw_pos as Dictionary
		var cand_p := Vector3(
			float(pd.get("x", WorldMapData.PLAYER_HOUSE_SPAWN.x)),
			float(pd.get("y", WorldMapData.PLAYER_HOUSE_SPAWN.y)),
			float(pd.get("z", WorldMapData.PLAYER_HOUSE_SPAWN.z))
		)
		if _is_position_safe_for_resume(cand_p):
			last_world_pos = cand_p
		else:
			has_last_world_pos = false

	if migrated:
		save_game()
