extends RefCounted
class_name CarDatabase

const Loc = preload("res://scripts/utils/Loc.gd")

const MAX_UPGRADE_STAGE := 4
const DEFAULT_CAR_ID := "mitsubishi_galant_1993"
const UPGRADE_STAGE3_REQ_LEVEL := 5
const UPGRADE_STAGE4_REQ_LEVEL := 10


static func get_all_cars() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{
			"id": "mitsubishi_galant_1993",
			"sound_profile": "jdm_i4",
			"name": "Mitsubishi Galant 1993",
			"tagline": Loc.t("car_tagline_galant"),
			"price": 0,
			"req_level": 1,
			"perk_type": "balanced",
			"perk_bonus": 0.0,
			"perk_key": "perk_galant",
			"perk_short_key": "perk_short_galant",
			"perk_accent": "cyan",
			"custom_model_path": "res://assets/custom_vehicles/1993_mitsubishi_galant/scene.gltf",
			"model_yaw_deg": 0.0,
			"target_length": 4.45,
			"target_width": 1.88,
			"showroom_cam_dist": 6.8,
			"preserve_livery": true,
			"mass": 1260.0,
			"peak_engine_torque": 240.0,
			"final_drive": 4.25,
			"max_rpm": 7200.0,
			"redline_rpm": 6700.0,
			"aero_drag_coeff": 0.39,
			"front_lateral_grip": 6.2,
			"rear_lateral_grip": 6.3,
			"brake_force_max": 7600.0,
			"suspension_rest_dist": 0.40
		},
		{
			"id": "toyota_hiace_2005",
			"sound_profile": "diesel_van",
			"name": "Toyota Hiace 2005",
			"tagline": Loc.t("car_tagline_hiace"),
			"price": 70000,
			"req_level": 2,
			"perk_type": "cargo",
			"perk_bonus": 0.25,
			"perk_key": "perk_hiace",
			"perk_short_key": "perk_short_hiace",
			"perk_accent": "cyan",
			"custom_model_path": "res://assets/custom_vehicles/2005_toyota_hiace/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 4.75,
			"target_width": 1.92,
			"showroom_cam_dist": 7.4,
			"preserve_livery": true,
			"mass": 1880.0,
			"peak_engine_torque": 320.0,
			"final_drive": 4.30,
			"max_rpm": 5500.0,
			"redline_rpm": 5000.0,
			"aero_drag_coeff": 0.54,
			"front_lateral_grip": 5.6,
			"rear_lateral_grip": 5.9,
			"brake_force_max": 9200.0,
			"suspension_rest_dist": 0.44
		},
		{
			"id": "ford_f150_2015",
			"sound_profile": "v8_truck",
			"name": "Ford F-150 2015",
			"tagline": Loc.t("car_tagline_f150"),
			"price": 170000,
			"req_level": 4,
			"perk_type": "cargo",
			"perk_bonus": 0.40,
			"perk_key": "perk_f150",
			"perk_short_key": "perk_short_f150",
			"perk_accent": "cyan",
			"custom_model_path": "res://assets/custom_vehicles/2015_ford_f-150/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 5.15,
			"target_width": 2.08,
			"showroom_cam_dist": 8.0,
			"preserve_livery": true,
			"mass": 2060.0,
			"peak_engine_torque": 445.0,
			"final_drive": 3.90,
			"max_rpm": 6500.0,
			"redline_rpm": 6000.0,
			"aero_drag_coeff": 0.48,
			"front_lateral_grip": 6.3,
			"rear_lateral_grip": 6.5,
			"brake_force_max": 10800.0,
			"suspension_rest_dist": 0.46
		},
		{
			"id": "nissan_silvia_s15",
			"sound_profile": "jdm_i4",
			"name": "Nissan Silvia S15",
			"tagline": Loc.t("car_tagline_silvia"),
			"price": 230000,
			"req_level": 5,
			"perk_type": "illegal_night",
			"perk_bonus": 0.20,
			"perk_key": "perk_silvia",
			"perk_short_key": "perk_short_silvia",
			"perk_accent": "gold",
			"custom_model_path": "res://assets/custom_vehicles/nissan_silvia_s15/scene.gltf",
			"model_yaw_deg": 180.0,
			"target_length": 4.44,
			"target_width": 1.88,
			"showroom_cam_dist": 6.6,
			"preserve_livery": true,
			"mass": 1210.0,
			"peak_engine_torque": 355.0,
			"final_drive": 4.15,
			"max_rpm": 8000.0,
			"redline_rpm": 7500.0,
			"aero_drag_coeff": 0.33,
			"front_lateral_grip": 7.2,
			"rear_lateral_grip": 6.4,
			"brake_force_max": 9800.0,
			"suspension_rest_dist": 0.35
		},
		{
			"id": "ford_f150_raptor_2010",
			"sound_profile": "v8_raptor",
			"name": "Ford F-150 SVT Raptor 2010",
			"tagline": Loc.t("car_tagline_raptor"),
			"price": 330000,
			"req_level": 7,
			"perk_type": "cargo",
			"perk_bonus": 0.50,
			"perk_key": "perk_raptor",
			"perk_short_key": "perk_short_raptor",
			"perk_accent": "cyan",
			"custom_model_path": "res://assets/custom_vehicles/2010_ford_f-150_raptor_svt/scene.gltf",
			"model_yaw_deg": 180.0,
			"target_length": 5.30,
			"target_width": 2.22,
			"showroom_cam_dist": 8.4,
			"preserve_livery": true,
			"mass": 2360.0,
			"peak_engine_torque": 545.0,
			"final_drive": 4.10,
			"max_rpm": 6800.0,
			"redline_rpm": 6300.0,
			"aero_drag_coeff": 0.45,
			"front_lateral_grip": 6.9,
			"rear_lateral_grip": 7.0,
			"brake_force_max": 12800.0,
			"suspension_rest_dist": 0.50
		},
		{
			"id": "ford_mustang_gt_2003",
			"sound_profile": "v8_raptor",
			"name": "Ford Mustang GT '03",
			"tagline": Loc.t("car_tagline_mustang03"),
			"price": 420000,
			"req_level": 8,
			"perk_type": "street_spont",
			"perk_bonus": 0.25,
			"perk_key": "perk_mustang03",
			"perk_short_key": "perk_short_mustang03",
			"perk_accent": "gold",
			"custom_model_path": "res://assets/custom_vehicles/ford_mustang_gt_2003/scene.gltf",
			"model_yaw_deg": 180.0,
			"target_length": 4.65,
			"target_width": 1.95,
			"showroom_cam_dist": 6.9,
			"preserve_livery": true,
			"mass": 1500.0,
			"peak_engine_torque": 510.0,
			"final_drive": 3.85,
			"max_rpm": 7100.0,
			"redline_rpm": 6600.0,
			"aero_drag_coeff": 0.34,
			"front_lateral_grip": 7.2,
			"rear_lateral_grip": 6.7,
			"brake_force_max": 11500.0,
			"suspension_rest_dist": 0.37
		},
		{
			"id": "kenworth_w900",
			"sound_profile": "heavy_diesel",
			"name": "Kenworth W900",
			"tagline": Loc.t("car_tagline_kenworth"),
			"price": 480000,
			"req_level": 9,
			"perk_type": "cargo",
			"perk_bonus": 0.70,
			"perk_key": "perk_kenworth",
			"perk_short_key": "perk_short_kenworth",
			"perk_accent": "cyan",
			"custom_model_path": "res://assets/custom_vehicles/kenworth_w900/scene.gltf",
			"model_yaw_deg": 90.0,
			"target_length": 7.40,
			"target_width": 2.38,
			"showroom_cam_dist": 10.6,
			"preserve_livery": true,
			"mass": 4200.0,
			"peak_engine_torque": 760.0,
			"final_drive": 4.65,
			"max_rpm": 4400.0,
			"redline_rpm": 3950.0,
			"aero_drag_coeff": 0.85,
			"front_lateral_grip": 5.4,
			"rear_lateral_grip": 6.0,
			"brake_force_max": 17200.0,
			"suspension_rest_dist": 0.52
		},
		{
			"id": "subaru_impreza_wrx_sti",
			"sound_profile": "jdm_i4",
			"name": "Subaru Impreza WRX STi",
			"tagline": Loc.t("car_tagline_wrx_sti"),
			"price": 570000,
			"req_level": 11,
			"perk_type": "rain_touge",
			"perk_bonus": 0.30,
			"perk_key": "perk_wrx_sti",
			"perk_short_key": "perk_short_wrx_sti",
			"perk_accent": "gold",
			"custom_model_path": "res://assets/custom_vehicles/subaru_impreza_wrx_sti/scene.gltf",
			"model_yaw_deg": 180.0,
			"target_length": 4.50,
			"target_width": 1.97,
			"showroom_cam_dist": 6.7,
			"preserve_livery": true,
			"mass": 1420.0,
			"peak_engine_torque": 470.0,
			"final_drive": 4.18,
			"max_rpm": 8000.0,
			"redline_rpm": 7500.0,
			"aero_drag_coeff": 0.33,
			"front_lateral_grip": 7.8,
			"rear_lateral_grip": 7.9,
			"brake_force_max": 12400.0,
			"suspension_rest_dist": 0.40
		},
		{
			"id": "lotus_evora_s",
			"sound_profile": "v6_sport",
			"name": "Lotus Evora S",
			"tagline": Loc.t("car_tagline_lotus"),
			"price": 840000,
			"req_level": 14,
			"perk_type": "all_races",
			"perk_bonus": 0.35,
			"perk_key": "perk_lotus",
			"perk_short_key": "perk_short_lotus",
			"perk_accent": "gold",
			"custom_model_path": "res://assets/custom_vehicles/Lotus_Evora_S/scene.gltf",
			"model_yaw_deg": 180.0,
			"target_length": 4.44,
			"target_width": 2.01,
			"showroom_cam_dist": 6.7,
			"preserve_livery": true,
			"mass": 1310.0,
			"peak_engine_torque": 480.0,
			"final_drive": 4.05,
			"max_rpm": 8300.0,
			"redline_rpm": 7800.0,
			"aero_drag_coeff": 0.30,
			"front_lateral_grip": 8.0,
			"rear_lateral_grip": 8.2,
			"brake_force_max": 13200.0,
			"suspension_rest_dist": 0.34
		},
		{
			"id": "lamborghini_murcielago_lp640",
			"sound_profile": "v6_sport",
			"name": "Lamborghini Murcielago LP640",
			"tagline": Loc.t("car_tagline_murcielago"),
			"price": 1500000,
			"req_level": 18,
			"perk_type": "all_races",
			"perk_bonus": 0.45,
			"perk_key": "perk_murcielago",
			"perk_short_key": "perk_short_murcielago",
			"perk_accent": "gold",
			"custom_model_path": "res://assets/custom_vehicles/lamborghini_murcielago_lp640/scene.gltf",
			"model_yaw_deg": 180.0,
			"target_length": 4.61,
			"target_width": 2.18,
			"showroom_cam_dist": 6.9,
			"preserve_livery": true,
			"mass": 1560.0,
			"peak_engine_torque": 630.0,
			"final_drive": 3.72,
			"max_rpm": 8600.0,
			"redline_rpm": 8100.0,
			"aero_drag_coeff": 0.27,
			"front_lateral_grip": 8.4,
			"rear_lateral_grip": 8.6,
			"brake_force_max": 15400.0,
			"suspension_rest_dist": 0.32
		},
		{
			"id": "pagani_zonda_f",
			"sound_profile": "v6_sport",
			"name": "Pagani Zonda F",
			"tagline": Loc.t("car_tagline_zonda_f"),
			"price": 3000000,
			"req_level": 23,
			"perk_type": "all_races",
			"perk_bonus": 0.60,
			"perk_key": "perk_zonda_f",
			"perk_short_key": "perk_short_zonda_f",
			"perk_accent": "gold",
			"custom_model_path": "res://assets/custom_vehicles/pagani_zonda_f/scene.gltf",
			"model_yaw_deg": 180.0,
			"target_length": 4.41,
			"target_width": 2.14,
			"showroom_cam_dist": 6.7,
			"preserve_livery": true,
			"mass": 1230.0,
			"peak_engine_torque": 710.0,
			"final_drive": 3.55,
			"max_rpm": 9000.0,
			"redline_rpm": 8500.0,
			"aero_drag_coeff": 0.23,
			"front_lateral_grip": 8.9,
			"rear_lateral_grip": 9.1,
			"brake_force_max": 17400.0,
			"suspension_rest_dist": 0.30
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


static func get_car_required_level(car_id: String) -> int:
	var car_info: Dictionary = get_car_by_id(car_id)
	return maxi(int(car_info.get("req_level", 1)), 1)


static func get_car_perk_info(car_id: String) -> Dictionary:
	var car_info: Dictionary = get_car_by_id(car_id)
	var p_key: String = str(car_info.get("perk_key", "perk_galant"))
	var s_key: String = str(car_info.get("perk_short_key", "perk_short_galant"))
	var out: Dictionary = {
		"type": str(car_info.get("perk_type", "balanced")),
		"bonus": float(car_info.get("perk_bonus", 0.0)),
		"label": Loc.t(p_key),
		"short_tag": Loc.t(s_key),
		"accent": str(car_info.get("perk_accent", "cyan"))
	}
	return out


static func get_upgrade_required_level(next_stage: int) -> int:
	if next_stage >= 4:
		return UPGRADE_STAGE4_REQ_LEVEL
	if next_stage == 3:
		return UPGRADE_STAGE3_REQ_LEVEL
	return 1


static func get_max_unlocked_upgrade_stage(player_level: int) -> int:
	if player_level >= UPGRADE_STAGE4_REQ_LEVEL:
		return MAX_UPGRADE_STAGE
	if player_level >= UPGRADE_STAGE3_REQ_LEVEL:
		return 3
	return 2


const VINYL_COLOR_CHANGE_COST := 1000
static var _cached_vinyl_shader: Shader = null


static func get_paint_swatches() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"name": Loc.t("paint_marine_blue"),    "color": Color(0.08, 0.22, 0.56), "price": 1500},
		{"name": Loc.t("paint_outlaw_red"),     "color": Color(0.78, 0.12, 0.14), "price": 1500},
		{"name": Loc.t("paint_stealth_black"),  "color": Color(0.11, 0.12, 0.15), "price": 1500},
		{"name": Loc.t("paint_sunset_orange"),  "color": Color(0.92, 0.38, 0.08), "price": 2500},
		{"name": Loc.t("paint_drift_green"),    "color": Color(0.10, 0.54, 0.32), "price": 2500},
		{"name": Loc.t("paint_pearl_white"),    "color": Color(0.90, 0.92, 0.95), "price": 1500},
		{"name": Loc.t("paint_titan_silver"),   "color": Color(0.56, 0.60, 0.66), "price": 1500},
		{"name": Loc.t("paint_cyber_gold"),     "color": Color(0.86, 0.68, 0.14), "price": 2500}
	]
	return out


static func get_paint_finishes() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"name": "GLOSS",    "metallic": 0.22, "roughness": 0.18, "price": 500},
		{"name": "METALLIC", "metallic": 0.72, "roughness": 0.26, "price": 1500},
		{"name": "MATTE",    "metallic": 0.05, "roughness": 0.84, "price": 2500}
	]
	return out


static func get_vinyl_patterns() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"id": 0, "name": Loc.t("vinyl_none"),         "price": 0},
		{"id": 1, "name": Loc.t("vinyl_gt_stripe"),    "price": 3500},
		{"id": 2, "name": Loc.t("vinyl_twin_stripes"), "price": 4500},
		{"id": 3, "name": Loc.t("vinyl_side_slash"),   "price": 5500},
		{"id": 4, "name": Loc.t("vinyl_two_tone"),     "price": 6500},
		{"id": 5, "name": Loc.t("vinyl_carbon_hood"),  "price": 8000}
	]
	return out


static func get_vinyl_colors() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"name": Loc.t("vcol_white"),  "color": Color(0.95, 0.96, 0.98), "price": VINYL_COLOR_CHANGE_COST},
		{"name": Loc.t("vcol_black"),  "color": Color(0.08, 0.09, 0.11), "price": VINYL_COLOR_CHANGE_COST},
		{"name": Loc.t("vcol_gold"),   "color": Color(0.94, 0.76, 0.18), "price": VINYL_COLOR_CHANGE_COST},
		{"name": Loc.t("vcol_red"),    "color": Color(0.88, 0.14, 0.14), "price": VINYL_COLOR_CHANGE_COST},
		{"name": Loc.t("vcol_cyan"),   "color": Color(0.12, 0.86, 0.96), "price": VINYL_COLOR_CHANGE_COST},
		{"name": Loc.t("vcol_orange"), "color": Color(0.98, 0.44, 0.08), "price": VINYL_COLOR_CHANGE_COST}
	]
	return out


static func compute_cosmetic_change_cost(
	cur_paint: int,
	cur_finish: int,
	cur_vinyl: int,
	cur_vcol: int,
	new_paint: int,
	new_finish: int,
	new_vinyl: int,
	new_vcol: int
) -> int:
	var total: int = 0
	var swatches: Array[Dictionary] = get_paint_swatches()
	var finishes: Array[Dictionary] = get_paint_finishes()
	var vinyls: Array[Dictionary] = get_vinyl_patterns()

	var cp: int = -1 if cur_paint < 0 else posmod(cur_paint, swatches.size())
	var np: int = -1 if new_paint < 0 else posmod(new_paint, swatches.size())
	var cf: int = posmod(cur_finish, finishes.size())
	var nf: int = posmod(new_finish, finishes.size())
	var cv: int = clampi(cur_vinyl, 0, vinyls.size() - 1)
	var nv: int = clampi(new_vinyl, 0, vinyls.size() - 1)
	var cvc: int = posmod(cur_vcol, get_vinyl_colors().size())
	var nvc: int = posmod(new_vcol, get_vinyl_colors().size())

	# 1. Paint charge (Way A: pay each time paint changes; STOCK is free)
	if np != cp and np >= 0:
		total += int(swatches[np]["price"])

	# 2. Finish charge (applies when custom paint is active and finish changes)
	if np >= 0 and nf != cf:
		total += int(finishes[nf]["price"])

	# 3. Vinyl pattern charge (removing vinyl is free)
	if nv != cv and nv > 0:
		total += int(vinyls[nv]["price"])

	# 4. Vinyl color charge (charged separately whenever vinyl color changes on an active vinyl)
	if nv > 0 and nvc != cvc:
		total += VINYL_COLOR_CHANGE_COST

	return total


static func get_vinyl_shader() -> Shader:
	if _cached_vinyl_shader != null:
		return _cached_vinyl_shader
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.10, 0.24, 0.56, 1.0);
uniform float base_metallic = 0.50;
uniform float base_roughness = 0.26;
uniform bool use_base_tex = false;
uniform sampler2D base_tex : source_color;

uniform int vinyl_pattern = 0;
uniform vec4 vinyl_color : source_color = vec4(0.95, 0.96, 0.98, 1.0);
uniform mat4 mesh_to_car;
uniform vec3 car_dims = vec3(1.90, 1.40, 4.40);

varying vec3 v_car_pos;
varying vec3 v_car_nrm;

void vertex() {
	vec4 cp = mesh_to_car * vec4(VERTEX, 1.0);
	v_car_pos = cp.xyz;
	v_car_nrm = normalize(mat3(mesh_to_car) * NORMAL);
}

void fragment() {
	vec3 col = base_color.rgb;
	if (use_base_tex) {
		col = texture(base_tex, UV).rgb * base_color.rgb;
	}
	float met = base_metallic;
	float rgh = base_roughness;

	float half_w = max(car_dims.x * 0.5, 0.5);
	float car_h = max(car_dims.y, 0.8);
	float half_l = max(car_dims.z * 0.5, 1.0);

	float nx = v_car_pos.x / half_w;
	float ny = v_car_pos.y / car_h;
	float nz = v_car_pos.z / half_l;
	vec3 nrm = normalize(v_car_nrm);
	float top_mask = smoothstep(0.16, 0.42, nrm.y);
	float end_mask = smoothstep(0.55, 0.82, abs(nz));
	float side_mask = smoothstep(0.32, 0.58, abs(nrm.x));
	float mask = 0.0;

	if (vinyl_pattern == 1) {
		float ax = abs(nx);
		float main_band = 1.0 - smoothstep(0.145, 0.162, ax);
		float pin_band = smoothstep(0.195, 0.208, ax) * (1.0 - smoothstep(0.232, 0.245, ax));
		mask = max(main_band, pin_band) * max(top_mask, end_mask);
	} else if (vinyl_pattern == 2) {
		float ax = abs(nx);
		float inner_e = smoothstep(0.055, 0.070, ax);
		float outer_e = 1.0 - smoothstep(0.215, 0.230, ax);
		mask = inner_e * outer_e * max(top_mask, end_mask);
	} else if (vinyl_pattern == 3) {
		float diag1 = (nz * 0.85) + (ny * 1.15);
		float slash1 = smoothstep(0.22, 0.25, diag1) * (1.0 - smoothstep(0.46, 0.49, diag1));
		float slash2 = smoothstep(0.56, 0.59, diag1) * (1.0 - smoothstep(0.68, 0.71, diag1));
		float lower_pin = smoothstep(0.18, 0.20, ny) * (1.0 - smoothstep(0.26, 0.28, ny)) * (1.0 - smoothstep(0.76, 0.84, abs(nz)));
		mask = max(max(slash1, slash2), lower_pin) * side_mask;
	} else if (vinyl_pattern == 4) {
		mask = smoothstep(0.50, 0.55, ny);
	} else if (vinyl_pattern == 5) {
		float hood_z = smoothstep(-0.96, -0.88, nz) * (1.0 - smoothstep(-0.20, -0.12, nz));
		float hood_x = 1.0 - smoothstep(0.64, 0.70, abs(nx));
		float hood_mask = hood_z * hood_x * smoothstep(0.32, 0.58, nrm.y) * smoothstep(0.28, 0.38, ny);
		if (hood_mask > 0.01) {
			float wx = floor(v_car_pos.x * 42.0);
			float wz = floor(v_car_pos.z * 42.0);
			float checker = mod(wx + wz, 2.0);
			vec3 carbon_col = mix(vec3(0.055, 0.060, 0.068), vec3(0.145, 0.155, 0.170), checker);
			float edge_x = smoothstep(0.58, 0.61, abs(nx)) * (1.0 - smoothstep(0.64, 0.67, abs(nx)));
			vec3 hood_final = mix(carbon_col, vinyl_color.rgb, edge_x * 0.85);
			col = mix(col, hood_final, hood_mask);
			met = mix(met, 0.36, hood_mask);
			rgh = mix(rgh, 0.28, hood_mask);
		}
	}

	if (vinyl_pattern >= 1 && vinyl_pattern <= 4 && mask > 0.005) {
		col = mix(col, vinyl_color.rgb, mask);
		met = mix(met, 0.18, mask);
		rgh = mix(rgh, 0.22, mask);
	}

	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = rgh;
}
"""
	_cached_vinyl_shader = sh
	return _cached_vinyl_shader


static func apply_paint_and_vinyl_to_meshes(
	meshes: Array[MeshInstance3D],
	car_root: Node3D,
	car_dims: Vector3,
	use_orig_livery: bool,
	paint_col: Color,
	metallic: float,
	roughness: float,
	vinyl_idx: int,
	vinyl_col: Color
) -> void:
	var clean_vinyl: int = clampi(vinyl_idx, 0, get_vinyl_patterns().size() - 1)
	if use_orig_livery and clean_vinyl == 0:
		for mi: MeshInstance3D in meshes:
			if is_instance_valid(mi):
				mi.material_override = null
		return

	if not use_orig_livery and clean_vinyl == 0:
		var std_mat := StandardMaterial3D.new()
		std_mat.albedo_color = paint_col
		std_mat.metallic = clampf(metallic, 0.0, 1.0)
		std_mat.roughness = clampf(roughness, 0.05, 1.0)
		for mi: MeshInstance3D in meshes:
			if is_instance_valid(mi):
				mi.material_override = std_mat
		return

	var sh: Shader = get_vinyl_shader()
	var safe_dims := Vector3(maxf(car_dims.x, 1.4), maxf(car_dims.y, 1.0), maxf(car_dims.z, 3.2))
	for mi: MeshInstance3D in meshes:
		if not is_instance_valid(mi):
			continue
		var rel_xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != car_root:
			if cur is Node3D:
				rel_xf = (cur as Node3D).transform * rel_xf
			cur = cur.get_parent()

		var smat := ShaderMaterial.new()
		smat.shader = sh
		smat.set_shader_parameter("mesh_to_car", rel_xf)
		smat.set_shader_parameter("car_dims", safe_dims)
		smat.set_shader_parameter("vinyl_pattern", clean_vinyl)
		smat.set_shader_parameter("vinyl_color", vinyl_col)

		if use_orig_livery:
			var src_mat: Material = mi.get_surface_override_material(0)
			if src_mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
				src_mat = mi.mesh.surface_get_material(0)
			if src_mat is BaseMaterial3D:
				var bm: BaseMaterial3D = src_mat as BaseMaterial3D
				smat.set_shader_parameter("base_color", bm.albedo_color)
				smat.set_shader_parameter("base_metallic", bm.metallic)
				smat.set_shader_parameter("base_roughness", bm.roughness)
				if bm.albedo_texture != null:
					smat.set_shader_parameter("use_base_tex", true)
					smat.set_shader_parameter("base_tex", bm.albedo_texture)
				else:
					smat.set_shader_parameter("use_base_tex", false)
			else:
				smat.set_shader_parameter("base_color", paint_col)
				smat.set_shader_parameter("base_metallic", clampf(metallic, 0.0, 1.0))
				smat.set_shader_parameter("base_roughness", clampf(roughness, 0.05, 1.0))
				smat.set_shader_parameter("use_base_tex", false)
		else:
			smat.set_shader_parameter("base_color", paint_col)
			smat.set_shader_parameter("base_metallic", clampf(metallic, 0.0, 1.0))
			smat.set_shader_parameter("base_roughness", clampf(roughness, 0.05, 1.0))
			smat.set_shader_parameter("use_base_tex", false)

		mi.material_override = smat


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
		"max_rpm": float(base.get("max_rpm", 7200.0)) + rpm_bonus,
		"redline_rpm": float(base.get("redline_rpm", 6700.0)) + rpm_bonus,
		"aero_drag_coeff": float(base.get("aero_drag_coeff", 0.44)) * (1.0 - float(eng_lvl) * 0.055),
		"front_lateral_grip": float(base["front_lateral_grip"]) + float(tire_lvl) * 0.48,
		"rear_lateral_grip": float(base["rear_lateral_grip"]) + float(tire_lvl) * 0.42,
		"brake_force_max": float(base["brake_force_max"]) * (1.0 + float(brake_lvl) * 0.16),
		"suspension_rest_dist": float(base["suspension_rest_dist"]),
		"sound_profile": str(base.get("sound_profile", "jdm_i4"))
	}
	return out


# Patch 6.42a: Calibrated 0..100 Garage stat bars across all 11 vehicles
# Galant RM 0 stays well below Speed 100 even at Max 4; only Pagani Zonda F hits Speed 100 at Stock.
static func compute_stat_bars(car_id: String, custom: Dictionary) -> Dictionary:
	var prof: Dictionary = compute_upgraded_profile(car_id, custom)
	var torque: float = float(prof["peak_engine_torque"])
	var mass_v: float = float(prof["mass"])
	var max_rpm_v: float = float(prof["max_rpm"])
	var grip: float = (float(prof["front_lateral_grip"]) + float(prof["rear_lateral_grip"])) * 0.5
	var brk: float = float(prof["brake_force_max"])

	var pwr_ratio: float = torque / maxf(mass_v * 0.001, 0.5)
	var speed_score: float = (pwr_ratio / 550.0) * 65.0 + ((max_rpm_v - 1500.0) / 7200.0) * 35.0
	var out: Dictionary = {
		"power": int(clampf((torque / 960.0) * 100.0, 20.0, 100.0)),
		"speed": int(clampf(speed_score, 20.0, 100.0)),
		"grip": int(clampf(((grip - 4.2) / 5.4) * 100.0, 20.0, 100.0)),
		"brake": int(clampf((brk / 20500.0) * 100.0, 20.0, 100.0))
	}
	return out


static func resolve_vehicle_model_path(car_id: String) -> String:
	var car: Dictionary = get_car_by_id(car_id)
	var custom_path: String = str(car.get("custom_model_path", ""))
	if custom_path != "" and ResourceLoader.exists(custom_path):
		return custom_path
	return ""
