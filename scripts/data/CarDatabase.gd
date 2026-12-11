extends RefCounted
class_name CarDatabase

const MAX_UPGRADE_STAGE := 4
const DEFAULT_CAR_ID := "mitsubishi_galant_1993"


static func get_all_cars() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{
			"id": "mitsubishi_galant_1993",
			"name": "Mitsubishi Galant 1993",
			"tagline": "Sedan JDM klasik lincah yang seimbang untuk pemanduan bandar & selekoh.",
			"price": 0,
			"custom_model_path": "res://assets/custom_vehicles/1993_mitsubishi_galant/scene.gltf",
			"model_yaw_deg": 180.0,
			"target_length": 4.45,
			"target_width": 1.88,
			"showroom_cam_dist": 6.8,
			"preserve_livery": true,
			"mass": 1240.0,
			"peak_engine_torque": 255.0,
			"final_drive": 4.25,
			"max_rpm": 7400.0,
			"redline_rpm": 6900.0,
			"aero_drag_coeff": 0.39,
			"front_lateral_grip": 6.5,
			"rear_lateral_grip": 6.6,
			"brake_force_max": 7800.0,
			"suspension_rest_dist": 0.40
		},
		{
			"id": "toyota_hiace_2005",
			"name": "Toyota Hiace 2005",
			"tagline": "Van komersial serba boleh dengan tork diesel stabil dan pengendalian mudah.",
			"price": 30000,
			"custom_model_path": "res://assets/custom_vehicles/2005_toyota_hiace/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 4.75,
			"target_width": 1.92,
			"showroom_cam_dist": 7.4,
			"preserve_livery": true,
			"mass": 1850.0,
			"peak_engine_torque": 325.0,
			"final_drive": 4.30,
			"max_rpm": 5600.0,
			"redline_rpm": 5100.0,
			"aero_drag_coeff": 0.54,
			"front_lateral_grip": 5.8,
			"rear_lateral_grip": 6.1,
			"brake_force_max": 9400.0,
			"suspension_rest_dist": 0.44
		},
		{
			"id": "ford_f150_2015",
			"name": "Ford F-150 2015",
			"tagline": "Trak pikap lasak bertenaga tinggi dengan pecutan padu di bandar & lebuh raya.",
			"price": 70000,
			"custom_model_path": "res://assets/custom_vehicles/2015_ford_f-150/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 5.15,
			"target_width": 2.08,
			"showroom_cam_dist": 8.0,
			"preserve_livery": true,
			"mass": 2050.0,
			"peak_engine_torque": 450.0,
			"final_drive": 3.90,
			"max_rpm": 6600.0,
			"redline_rpm": 6100.0,
			"aero_drag_coeff": 0.48,
			"front_lateral_grip": 6.4,
			"rear_lateral_grip": 6.6,
			"brake_force_max": 11000.0,
			"suspension_rest_dist": 0.46
		},
		{
			"id": "kenworth_w900",
			"name": "Kenworth W900",
			"tagline": "Kepala treler berat klasik bertork raksasa dan casis kebal di lebuh raya.",
			"price": 150000,
			"custom_model_path": "res://assets/custom_vehicles/kenworth_w900/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 7.40,
			"target_width": 2.38,
			"showroom_cam_dist": 10.6,
			"preserve_livery": true,
			"mass": 4200.0,
			"peak_engine_torque": 740.0,
			"final_drive": 4.65,
			"max_rpm": 4400.0,
			"redline_rpm": 3950.0,
			"aero_drag_coeff": 0.85,
			"front_lateral_grip": 5.3,
			"rear_lateral_grip": 5.9,
			"brake_force_max": 16800.0,
			"suspension_rest_dist": 0.52
		}
	]
	return out


static func get_npc_traffic_vehicles() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{
			"id": "npc_toyota_hiace",
			"name": "Toyota Hiace 2005",
			"model_path": "res://assets/custom_vehicles/2005_toyota_hiace/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 4.75,
			"target_width": 1.92,
			"hitbox_height": 1.85,
			"speed_mult": 1.00,
			"max_hp": 75.0,
			"fallback_color": Color(0.84, 0.86, 0.90)
		},
		{
			"id": "npc_isuzu_elf",
			"name": "Isuzu Elf 2006",
			"model_path": "res://assets/custom_vehicles/2006_isuzu_elf/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 5.80,
			"target_width": 2.15,
			"hitbox_height": 2.45,
			"speed_mult": 0.86,
			"max_hp": 105.0,
			"fallback_color": Color(0.76, 0.78, 0.82)
		},
		{
			"id": "npc_hino_dutro",
			"name": "Hino Dutro",
			"model_path": "res://assets/custom_vehicles/hino_dutro/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 5.10,
			"target_width": 2.05,
			"hitbox_height": 2.35,
			"speed_mult": 0.90,
			"max_hp": 95.0,
			"fallback_color": Color(0.24, 0.56, 0.36)
		},
		{
			"id": "npc_ud_quon",
			"name": "UD Quon",
			"model_path": "res://assets/custom_vehicles/ud_quon/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 6.90,
			"target_width": 2.35,
			"hitbox_height": 2.75,
			"speed_mult": 0.78,
			"max_hp": 135.0,
			"fallback_color": Color(0.82, 0.52, 0.16)
		},
		{
			"id": "npc_kenworth_w900",
			"name": "Kenworth W900",
			"model_path": "res://assets/custom_vehicles/kenworth_w900/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 7.40,
			"target_width": 2.38,
			"hitbox_height": 2.95,
			"speed_mult": 0.84,
			"max_hp": 150.0,
			"fallback_color": Color(0.68, 0.18, 0.18)
		},
		{
			"id": "npc_toyota_aeroace",
			"name": "Toyota AeroAce",
			"model_path": "res://assets/custom_vehicles/toyota_aeroace/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 9.20,
			"target_width": 2.40,
			"hitbox_height": 2.85,
			"speed_mult": 0.82,
			"max_hp": 140.0,
			"fallback_color": Color(0.26, 0.44, 0.72)
		},
		{
			"id": "npc_hino_selega",
			"name": "Hino Selega",
			"model_path": "res://assets/custom_vehicles/hino_selega/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 9.20,
			"target_width": 2.40,
			"hitbox_height": 2.80,
			"speed_mult": 0.82,
			"max_hp": 140.0,
			"fallback_color": Color(0.82, 0.68, 0.20)
		}
	]
	return out


static func get_police_vehicle_spec() -> Dictionary:
	var out: Dictionary = {
		"id": "crown_vic_police_2003",
		"name": "Ford Crown Victoria Interceptor 2003",
		"model_path": "res://assets/custom_vehicles/2003_ford_crown_victoria_interceptor/scene.gltf",
		"model_yaw_deg": 180.0,
		"target_length": 4.85,
		"target_width": 1.94,
		"hitbox_height": 1.45,
		"max_hp": 120.0
	}
	return out


static func has_car_id(car_id: String) -> bool:
	var cars: Array[Dictionary] = get_all_cars()
	for c: Dictionary in cars:
		if str(c["id"]) == car_id:
			return true
	return false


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
	var max_rpm_v: float = float(prof["max_rpm"])
	var grip: float = (float(prof["front_lateral_grip"]) + float(prof["rear_lateral_grip"])) * 0.5
	var brk: float = float(prof["brake_force_max"])

	var pwr_ratio: float = torque / maxf(mass_v * 0.001, 0.5)
	var speed_score: float = (pwr_ratio / 390.0) * 62.0 + (max_rpm_v / 8800.0) * 38.0
	var out: Dictionary = {
		"power": int(clampf((torque / 920.0) * 100.0, 22.0, 100.0)),
		"speed": int(clampf(speed_score, 26.0, 100.0)),
		"grip": int(clampf((grip / 9.2) * 100.0, 25.0, 100.0)),
		"brake": int(clampf((brk / 20500.0) * 100.0, 25.0, 100.0))
	}
	return out


static func resolve_vehicle_model_path(car_id: String) -> String:
	var car: Dictionary = get_car_by_id(car_id)
	var custom_path: String = str(car.get("custom_model_path", ""))
	if custom_path != "" and ResourceLoader.exists(custom_path):
		return custom_path
	return ""
