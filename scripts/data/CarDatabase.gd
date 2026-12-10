extends RefCounted
class_name CarDatabase

const MAX_UPGRADE_STAGE := 4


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
			"peak_engine_torque": 215.0,
			"final_drive": 4.35,
			"max_rpm": 7400.0,
			"redline_rpm": 6900.0,
			"aero_drag_coeff": 0.45,
			"front_lateral_grip": 5.9,
			"rear_lateral_grip": 6.3,
			"brake_force_max": 7200.0,
			"suspension_rest_dist": 0.42
		},
		{
			"id": "nascar_mustang",
			"name": "Mustang NASCAR #22",
			"tagline": "Jentera V8 NASCAR 2019 dengan kelajuan puncak & aerodinamik litar.",
			"price": 1000,
			"custom_model_path": "res://assets/custom_vehicles/2019_nascar_ford_mustang.glb",
			"model_yaw_deg": 180.0,
			"preserve_livery": true,
			"model_hints": ["sedan-sports", "racer", "sport"],
			"fallback_idx": 3,
			"mass": 1120.0,
			"peak_engine_torque": 355.0,
			"final_drive": 3.95,
			"max_rpm": 7800.0,
			"redline_rpm": 7300.0,
			"aero_drag_coeff": 0.37,
			"front_lateral_grip": 7.3,
			"rear_lateral_grip": 7.2,
			"brake_force_max": 9000.0,
			"suspension_rest_dist": 0.39
		},
		{
			"id": "sedan_classic",
			"name": "Wira Klasik MT",
			"tagline": "Casis lincah dengan tork awal padu untuk selekoh bandar.",
			"price": 3200,
			"model_hints": ["hatchback", "taxi", "sedan"],
			"fallback_idx": 1,
			"mass": 1075.0,
			"peak_engine_torque": 250.0,
			"final_drive": 4.30,
			"max_rpm": 7500.0,
			"redline_rpm": 7000.0,
			"aero_drag_coeff": 0.43,
			"front_lateral_grip": 6.4,
			"rear_lateral_grip": 6.5,
			"brake_force_max": 7600.0,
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
			"peak_engine_torque": 310.0,
			"final_drive": 4.35,
			"max_rpm": 7400.0,
			"redline_rpm": 6900.0,
			"aero_drag_coeff": 0.48,
			"front_lateral_grip": 6.0,
			"rear_lateral_grip": 6.4,
			"brake_force_max": 8200.0,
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
			"peak_engine_torque": 320.0,
			"final_drive": 4.20,
			"max_rpm": 7700.0,
			"redline_rpm": 7200.0,
			"aero_drag_coeff": 0.40,
			"front_lateral_grip": 7.0,
			"rear_lateral_grip": 5.3,
			"brake_force_max": 8400.0,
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
			"peak_engine_torque": 365.0,
			"final_drive": 4.05,
			"max_rpm": 7800.0,
			"redline_rpm": 7300.0,
			"aero_drag_coeff": 0.39,
			"front_lateral_grip": 7.2,
			"rear_lateral_grip": 7.4,
			"brake_force_max": 9000.0,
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
			"peak_engine_torque": 435.0,
			"final_drive": 3.85,
			"max_rpm": 8100.0,
			"redline_rpm": 7600.0,
			"aero_drag_coeff": 0.36,
			"front_lateral_grip": 8.0,
			"rear_lateral_grip": 7.8,
			"brake_force_max": 10200.0,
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
		return 700
	if current_stage == 1:
		return 1500
	if current_stage == 2:
		return 2800
	if current_stage == 3:
		return 4500
	return 0


static func compute_upgraded_profile(car_id: String, custom: Dictionary) -> Dictionary:
	var base: Dictionary = get_car_by_id(car_id)
	var eng_lvl: int = clampi(int(custom.get("engine_lvl", 0)), 0, MAX_UPGRADE_STAGE)
	var tire_lvl: int = clampi(int(custom.get("tire_lvl", 0)), 0, MAX_UPGRADE_STAGE)
	var brake_lvl: int = clampi(int(custom.get("brake_lvl", 0)), 0, MAX_UPGRADE_STAGE)
	var weight_lvl: int = clampi(int(custom.get("weight_lvl", 0)), 0, MAX_UPGRADE_STAGE)

	var rpm_bonus: float = float(eng_lvl) * 350.0
	var out: Dictionary = {
		"mass": float(base["mass"]) * (1.0 - float(weight_lvl) * 0.055),
		"peak_engine_torque": float(base["peak_engine_torque"]) * (1.0 + float(eng_lvl) * 0.20),
		"final_drive": float(base["final_drive"]) * (1.0 - float(eng_lvl) * 0.025),
		"max_rpm": float(base.get("max_rpm", 7400.0)) + rpm_bonus,
		"redline_rpm": float(base.get("redline_rpm", 6900.0)) + rpm_bonus,
		"aero_drag_coeff": float(base.get("aero_drag_coeff", 0.44)) * (1.0 - float(eng_lvl) * 0.055),
		"front_lateral_grip": float(base["front_lateral_grip"]) + float(tire_lvl) * 0.48,
		"rear_lateral_grip": float(base["rear_lateral_grip"]) + float(tire_lvl) * 0.42,
		"brake_force_max": float(base["brake_force_max"]) * (1.0 + float(brake_lvl) * 0.16),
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
		"power": int(clampf((torque / 760.0) * 100.0, 20.0, 100.0)),
		"speed": int(clampf((pwr_ratio / 860.0) * 100.0, 24.0, 100.0)),
		"grip": int(clampf((grip / 9.8) * 100.0, 25.0, 100.0)),
		"brake": int(clampf((brk / 16500.0) * 100.0, 25.0, 100.0))
	}
	return out


# Maps car profile to custom .glb if present, otherwise best Kenney .glb from manifest
static func resolve_kenney_model_path(car_id: String) -> String:
	var car: Dictionary = get_car_by_id(car_id)
	var custom_path: String = str(car.get("custom_model_path", ""))
	if custom_path != "" and ResourceLoader.exists(custom_path):
		return custom_path

	var paths: Array[String] = GameConfig.get_kenney_vehicle_paths()
	if paths.is_empty():
		return ""
	var hints: Array = car.get("model_hints", [])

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
