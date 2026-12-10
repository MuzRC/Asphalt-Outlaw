extends RefCounted
class_name CarDatabase

const MAX_UPGRADE_STAGE := 3


static func get_all_cars() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{
			"id": "sedan_compact",
			"name": "Saga Street 1.3",
			"tagline": "Sedan harian lasak, ringan & senang dikawal di bandar.",
			"price": 0,
			"model_hints": ["sedan", "hatchback", "compact"],
			"fallback_idx": 0,
			"mass": 1140.0,
			"peak_engine_torque": 188.0,
			"final_drive": 4.45,
			"front_lateral_grip": 5.8,
			"rear_lateral_grip": 6.2,
			"brake_force_max": 6800.0,
			"suspension_rest_dist": 0.42
		},
		{
			"id": "sedan_classic",
			"name": "Wira Klasik MT",
			"tagline": "Casis lincah dengan tork awal padu untuk selekoh bandar.",
			"price": 3200,
			"model_hints": ["hatchback", "taxi", "sedan"],
			"fallback_idx": 1,
			"mass": 1075.0,
			"peak_engine_torque": 218.0,
			"final_drive": 4.55,
			"front_lateral_grip": 6.3,
			"rear_lateral_grip": 6.4,
			"brake_force_max": 7200.0,
			"suspension_rest_dist": 0.41
		},
		{
			"id": "pickup_4x4",
			"name": "Outlaw 4x4 Pikap",
			"tagline": "Suspensi tinggi, kuat mendaki Bukit Touge & rempuh sekatan.",
			"price": 6200,
			"model_hints": ["truck", "pickup", "suv", "van", "delivery"],
			"fallback_idx": 2,
			"mass": 1390.0,
			"peak_engine_torque": 268.0,
			"final_drive": 4.60,
			"front_lateral_grip": 5.9,
			"rear_lateral_grip": 6.3,
			"brake_force_max": 7800.0,
			"suspension_rest_dist": 0.47
		},
		{
			"id": "coupe_drift",
			"name": "Touge Drift RWD",
			"tagline": "Ekor lembut khas untuk drift panjang di pelabuhan & bukit.",
			"price": 9500,
			"model_hints": ["sedan-sports", "sport", "racer", "coupe"],
			"fallback_idx": 3,
			"mass": 1110.0,
			"peak_engine_torque": 275.0,
			"final_drive": 4.40,
			"front_lateral_grip": 6.8,
			"rear_lateral_grip": 5.2,
			"brake_force_max": 7900.0,
			"suspension_rest_dist": 0.39
		},
		{
			"id": "sedan_exec",
			"name": "Executive Turbo",
			"tagline": "Stabil pada kelajuan tinggi, raja Lebuhraya Pesisir.",
			"price": 14500,
			"model_hints": ["suv", "sedan-sports", "sedan"],
			"fallback_idx": 4,
			"mass": 1210.0,
			"peak_engine_torque": 318.0,
			"final_drive": 4.25,
			"front_lateral_grip": 7.0,
			"rear_lateral_grip": 7.2,
			"brake_force_max": 8600.0,
			"suspension_rest_dist": 0.41
		},
		{
			"id": "supercar",
			"name": "Apex Outlaw GT",
			"tagline": "Pecutan ganas, cengkaman melekat & jauh tinggalkan polis.",
			"price": 24000,
			"model_hints": ["racer", "formula", "sport", "sedan-sports"],
			"fallback_idx": 5,
			"mass": 1040.0,
			"peak_engine_torque": 375.0,
			"final_drive": 4.10,
			"front_lateral_grip": 7.8,
			"rear_lateral_grip": 7.6,
			"brake_force_max": 9600.0,
			"suspension_rest_dist": 0.38
		}
	]
	return out


static func get_car_by_id(car_id: String) -> Dictionary:
	var cars: Array[Dictionary] = get_all_cars()
	for c: Dictionary in cars:
		if str(c["id"]) == car_id:
			return c
	return cars[0]


static func get_paint_swatches() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"name": "Biru Marin",    "color": Color(0.08, 0.22, 0.56)},
		{"name": "Merah Outlaw",  "color": Color(0.78, 0.12, 0.14)},
		{"name": "Hitam Stealth", "color": Color(0.11, 0.12, 0.15)},
		{"name": "Jingga Senja",  "color": Color(0.92, 0.38, 0.08)},
		{"name": "Hijau Drift",   "color": Color(0.10, 0.54, 0.32)},
		{"name": "Putih Mutiara", "color": Color(0.90, 0.92, 0.95)},
		{"name": "Perak Titan",   "color": Color(0.56, 0.60, 0.66)},
		{"name": "Emas Siber",    "color": Color(0.86, 0.68, 0.14)}
	]
	return out


static func get_paint_finishes() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"name": "GLOSS",    "metallic": 0.22, "roughness": 0.18},
		{"name": "METALLIC", "metallic": 0.72, "roughness": 0.26},
		{"name": "MATTE",    "metallic": 0.05, "roughness": 0.84}
	]
	return out


static func get_upgrade_cost(current_stage: int) -> int:
	if current_stage == 0:
		return 800
	if current_stage == 1:
		return 1800
	if current_stage == 2:
		return 3500
	return 0


static func compute_upgraded_profile(car_id: String, custom: Dictionary) -> Dictionary:
	var base: Dictionary = get_car_by_id(car_id)
	var eng_lvl: int = clampi(int(custom.get("engine_lvl", 0)), 0, MAX_UPGRADE_STAGE)
	var tire_lvl: int = clampi(int(custom.get("tire_lvl", 0)), 0, MAX_UPGRADE_STAGE)
	var brake_lvl: int = clampi(int(custom.get("brake_lvl", 0)), 0, MAX_UPGRADE_STAGE)
	var weight_lvl: int = clampi(int(custom.get("weight_lvl", 0)), 0, MAX_UPGRADE_STAGE)

	var out: Dictionary = {
		"mass": float(base["mass"]) * (1.0 - float(weight_lvl) * 0.055),
		"peak_engine_torque": float(base["peak_engine_torque"]) * (1.0 + float(eng_lvl) * 0.14),
		"final_drive": float(base["final_drive"]),
		"front_lateral_grip": float(base["front_lateral_grip"]) + float(tire_lvl) * 0.45,
		"rear_lateral_grip": float(base["rear_lateral_grip"]) + float(tire_lvl) * 0.40,
		"brake_force_max": float(base["brake_force_max"]) * (1.0 + float(brake_lvl) * 0.14),
		"suspension_rest_dist": float(base["suspension_rest_dist"])
	}
	return out


# Computes normalized 0..100 UI bar scores for Garage display
static func compute_stat_bars(car_id: String, custom: Dictionary) -> Dictionary:
	var prof: Dictionary = compute_upgraded_profile(car_id, custom)
	var torque: float = float(prof["peak_engine_torque"])
	var mass_v: float = float(prof["mass"])
	var grip: float = (float(prof["front_lateral_grip"]) + float(prof["rear_lateral_grip"])) * 0.5
	var brk: float = float(prof["brake_force_max"])

	var pwr_ratio: float = torque / maxf(mass_v * 0.001, 0.5)
	var out: Dictionary = {
		"power": int(clampf((torque / 500.0) * 100.0, 18.0, 100.0)),
		"speed": int(clampf((pwr_ratio / 460.0) * 100.0, 22.0, 100.0)),
		"grip": int(clampf((grip / 9.2) * 100.0, 25.0, 100.0)),
		"brake": int(clampf((brk / 13000.0) * 100.0, 25.0, 100.0))
	}
	return out


# Maps car profile to the best available Kenney .glb model path from manifest
static func resolve_kenney_model_path(car_id: String) -> String:
	var paths: Array[String] = GameConfig.get_kenney_vehicle_paths()
	if paths.is_empty():
		return ""
	var car: Dictionary = get_car_by_id(car_id)
	var hints: Array = car.get("model_hints", [])

	# Exclude police cars for player garage selection unless only police exists
	var non_police: Array[String] = []
	for p: String in paths:
		if not ("police" in p.get_file().to_lower()):
			non_police.append(p)
	var pool: Array[String] = non_police if not non_police.is_empty() else paths

	for h_var in hints:
		var h: String = str(h_var).to_lower()
		for p: String in pool:
			if h in p.get_file().to_lower():
				return p

	var fb_idx: int = int(car.get("fallback_idx", 0))
	return pool[fb_idx % pool.size()]
