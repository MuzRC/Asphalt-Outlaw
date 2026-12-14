extends RigidBody3D
class_name CarPhysics

signal gear_changed(new_gear_label: String, gear_index: int)
signal drift_updated(is_drifting: bool, drift_angle_deg: float, current_points: int)
signal airtime_landed(air_seconds: float, bonus_points: int)
signal vehicle_impacted(impact_kmh: float, impact_dir: Vector3, world_pos: Vector3)
signal vehicle_health_changed(new_health: float)
signal vehicle_totalled
signal vehicle_repaired
signal sound_profile_changed(profile_name: String)
signal exhaust_pop_triggered(intensity: float)

enum TransmissionMode { AUTO, MANUAL }

# --- Vehicle Profile Parameters (Configured by Garage & Upgrades) ---
@export var peak_engine_torque: float = 255.0
@export var final_drive: float = 4.25
@export var max_rpm: float = 7400.0
@export var idle_rpm: float = 900.0
@export var redline_rpm: float = 6900.0
@export var brake_force_max: float = 7800.0
@export var handbrake_force: float = 4400.0

# --- Suspension & Anti-Roll Tuning (Firm, Planted, Minimal Body Roll) ---
@export var suspension_rest_dist: float = 0.42
@export var wheel_radius: float = 0.32
@export var spring_stiffness: float = 31000.0
@export var spring_damping: float = 4800.0
@export var anti_roll_stiffness: float = 14000.0

# --- Tire Grip & Progressive Steering (Grip-First, Handbrake-Only Drift) ---
@export var front_lateral_grip: float = 6.2
@export var rear_lateral_grip: float = 6.4
@export var handbrake_rear_grip: float = 2.25
@export var drift_rear_grip: float = 3.1
@export var low_speed_steer_deg: float = 28.0
@export var high_speed_steer_deg: float = 10.5
@export var counter_steer_assist_strength: float = 0.22

# Runtime configurable via GameConfig Settings (including Rain Slipperiness)
var steering_sensitivity: float = 0.65
var steering_return_speed: float = 1.0
var weather_grip_mult: float = 1.0
var weather_brake_mult: float = 1.0

# --- Aerodynamics ---
@export var aero_drag_coeff: float = 0.42
@export var downforce_coeff: float = 0.95

# 6-Speed Gearbox: index 0 = R, 1 = N, 2..7 = Gears 1..6
var gear_ratios: Array[float] = [-3.20, 0.0, 3.35, 2.18, 1.56, 1.18, 0.91, 0.70]
var gear_labels: Array[String] = ["R", "N", "1", "2", "3", "4", "5", "6"]

# --- Live Inputs (Fed by HUDController / Keyboard) ---
var input_throttle: float = 0.0
var input_brake: float = 0.0
var input_steer: float = 0.0
var analog_steer_direct: bool = false
var input_handbrake: bool = false
var input_nos: bool = false
var nos_charge: float = 100.0
var is_nos_active: bool = false

# --- Runtime Telemetry (Read by HUD, Audio, Visuals, Minimap, AI) ---
var transmission_mode: int = TransmissionMode.AUTO
var current_gear_idx: int = 2
var current_rpm: float = 900.0
var speed_kmh: float = 0.0
var forward_speed: float = 0.0
var current_steer_rad: float = 0.0
var is_drifting: bool = false
var drift_angle_deg: float = 0.0
var drift_combo_points: int = 0
var grounded_wheels: int = 0
var is_braking_visual: bool = false
var is_reversing_visual: bool = false
var rev_limiter_active: bool = false
var vehicle_health: float = 100.0
var is_engine_dead: bool = false
var is_limp_mode: bool = false
var is_nos_locked_by_damage: bool = false
var race_launch_lock: bool = false
var ui_hold_brake: bool = false
var sound_profile: String = "jdm_i4"
var _prev_eff_throttle: float = 0.0
var _exhaust_pop_cd: float = 0.0
var wheel_compression: Array[float] = [0.22, 0.22, 0.22, 0.22]
var wheel_grounded: Array[bool] = [false, false, false, false]
var wheel_contact_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var wheel_contact_normals: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]

var _steer_axis: float = 0.0
var _shift_cooldown: float = 0.0
var _rev_cut_timer: float = 0.0
var _air_timer: float = 0.0
var _was_airborne: bool = false
var _drift_hold_timer: float = 0.0
var _handbrake_drift_window: float = 0.0
var _spawn_transform: Transform3D
var _pending_teleport: bool = false
var _pending_teleport_xf: Transform3D = Transform3D.IDENTITY

# Crash / Impact Detection (Fasa D1: Tuned 4-Stage Damage & Heavy Toughness)
const IMPACT_MIN_KMH := 32.0
const IMPACT_UNTOUCHED_KMH := 38.0
const IMPACT_COOLDOWN_SEC := 0.55
var _prev_velocity: Vector3 = Vector3.ZERO
var _prev_pos: Vector3 = Vector3.ZERO
var _has_prev_motion: bool = false
var _impact_cooldown: float = 0.0
var _ignore_impact_timer: float = 0.9

@onready var wheel_rays: Array[RayCast3D] = [
	$Wheels/RayFL,
	$Wheels/RayFR,
	$Wheels/RayRL,
	$Wheels/RayRR
]


func _ready() -> void:
	mass = 1240.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.32, 0.0)
	linear_damp = 0.015
	angular_damp = 0.85
	can_sleep = false
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	_spawn_transform = global_transform
	_prev_pos = global_position
	_prev_velocity = Vector3.ZERO
	_ignore_impact_timer = 0.9
	_sync_damage_state()

	for ray: RayCast3D in wheel_rays:
		ray.target_position = Vector3(0.0, -(suspension_rest_dist + wheel_radius), 0.0)
		ray.enabled = true
		ray.exclude_parent = true

	_apply_settings(GameConfig.settings)
	if not GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.connect(_apply_settings)
	emit_signal("gear_changed", get_gear_label(), current_gear_idx)


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.disconnect(_apply_settings)


func set_spawn_transform(xf: Transform3D) -> void:
	_spawn_transform = xf


func _sync_damage_state() -> void:
	is_engine_dead = (vehicle_health <= 0.0)
	is_limp_mode = (vehicle_health > 0.0 and vehicle_health <= 25.0)
	is_nos_locked_by_damage = (vehicle_health <= 25.0)
	if is_nos_locked_by_damage:
		is_nos_active = false


func get_damage_stage() -> int:
	if vehicle_health <= 0.0:
		return 3
	if vehicle_health <= 25.0:
		return 2
	if vehicle_health <= 59.0:
		return 1
	return 0


func set_initial_health(hp: float) -> void:
	vehicle_health = clampf(hp, 0.0, 100.0)
	_sync_damage_state()
	if is_engine_dead:
		current_rpm = 0.0
	emit_signal("vehicle_health_changed", vehicle_health)


func _apply_settings(cfg: Dictionary) -> void:
	steering_sensitivity = clampf(float(cfg.get("steer_sensitivity", 0.65)), 0.30, 1.50)
	steering_return_speed = clampf(float(cfg.get("steer_return", 1.0)), 0.50, 2.00)
	var saved_trans: int = int(cfg.get("transmission_mode", TransmissionMode.AUTO))
	if saved_trans != transmission_mode:
		set_transmission_mode(saved_trans)
	var w_mode: int = int(cfg.get("weather_mode", GameConfig.WeatherMode.PETANG))
	weather_grip_mult = GameConfig.get_weather_grip_multiplier(w_mode)
	weather_brake_mult = lerpf(0.76, 1.0, clampf((weather_grip_mult - 0.70) / 0.30, 0.0, 1.0))


func get_gear_label() -> String:
	return gear_labels[clampi(current_gear_idx, 0, gear_labels.size() - 1)]


func set_transmission_mode(mode: int) -> void:
	transmission_mode = clampi(mode, 0, 1)
	if transmission_mode == TransmissionMode.AUTO and current_gear_idx == 1:
		_set_gear(2)


func toggle_transmission_mode() -> int:
	if transmission_mode == TransmissionMode.AUTO:
		set_transmission_mode(TransmissionMode.MANUAL)
	else:
		set_transmission_mode(TransmissionMode.AUTO)
	GameConfig.set_setting("transmission_mode", transmission_mode, true)
	return transmission_mode


func shift_up() -> void:
	if transmission_mode != TransmissionMode.MANUAL:
		return
	if current_gear_idx < gear_ratios.size() - 1:
		_set_gear(current_gear_idx + 1)


func shift_down() -> void:
	if transmission_mode != TransmissionMode.MANUAL:
		return
	if current_gear_idx > 0:
		_set_gear(current_gear_idx - 1)


func _set_gear(idx: int) -> void:
	idx = clampi(idx, 0, gear_ratios.size() - 1)
	if idx == current_gear_idx:
		return
	var was_upshift: bool = (idx > current_gear_idx) and (current_gear_idx >= 2)
	current_gear_idx = idx
	_shift_cooldown = 0.28
	if (not is_engine_dead) and was_upshift and current_rpm >= redline_rpm * 0.72 and _exhaust_pop_cd <= 0.0:
		_exhaust_pop_cd = 0.42
		emit_signal("exhaust_pop_triggered", 0.85)
	emit_signal("gear_changed", get_gear_label(), current_gear_idx)


func get_repair_cost(is_emergency_reset: bool = false) -> int:
	var missing_hp: float = clampf(100.0 - vehicle_health, 0.0, 100.0)
	if missing_hp < 1.0:
		return 0
	var workshop_cost: int = clampi(int(round(missing_hp * 3.0)), 30, 300)
	if is_emergency_reset:
		return clampi(int(round(float(workshop_cost) * 1.5)), 50, 450)
	return workshop_cost


func repair_vehicle() -> void:
	vehicle_health = 100.0
	_sync_damage_state()
	_ignore_impact_timer = 0.5
	if current_rpm < idle_rpm:
		current_rpm = idle_rpm
	GameData.set_car_health(GameData.selected_car_id, 100.0, true)
	emit_signal("vehicle_health_changed", vehicle_health)
	emit_signal("vehicle_repaired")


func trigger_external_impact(impact_kmh: float, world_hit_pos: Vector3) -> void:
	if GameData.cheat_god_mode:
		return
	if _ignore_impact_timer > 0.0 or _impact_cooldown > 0.0 or impact_kmh < IMPACT_MIN_KMH:
		return
	var dir_to_hit: Vector3 = world_hit_pos - global_position
	dir_to_hit.y = 0.0
	if dir_to_hit.length_squared() < 0.01:
		dir_to_hit = -global_transform.basis.z
	else:
		dir_to_hit = dir_to_hit.normalized()
	_process_crash_event(impact_kmh, dir_to_hit, world_hit_pos)


func _compute_mass_damage_multiplier() -> float:
	# Heavier utility/truck chassis (Hiace, F-150, Raptor, Kenworth W900) resist up to 28% crash damage
	var heavy_t: float = clampf((mass - 1600.0) / 1400.0, 0.0, 1.0)
	return lerpf(1.0, 0.72, heavy_t)


func _process_crash_event(impact_kmh: float, impact_dir: Vector3, world_pos: Vector3) -> void:
	if GameData.cheat_god_mode:
		return
	_impact_cooldown = IMPACT_COOLDOWN_SEC
	var was_dead: bool = (vehicle_health <= 0.0)
	var raw_dmg: float = clampf((impact_kmh - 24.0) * 0.30, 3.0, 26.0)
	var dmg: float = clampf(raw_dmg * _compute_mass_damage_multiplier(), 2.5, 26.0)
	vehicle_health = maxf(0.0, vehicle_health - dmg)
	_sync_damage_state()
	GameData.set_car_health(GameData.selected_car_id, vehicle_health, true)
	emit_signal("vehicle_health_changed", vehicle_health)
	emit_signal("vehicle_impacted", impact_kmh, impact_dir, world_pos)
	if (not was_dead) and is_engine_dead:
		emit_signal("vehicle_totalled")


func set_race_launch_lock(locked: bool) -> void:
	race_launch_lock = locked
	if locked:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		_steer_axis = 0.0
		current_steer_rad = 0.0
		_ignore_impact_timer = 0.8
		_has_prev_motion = false


func _apply_body_teleport(target_xf: Transform3D) -> void:
	_pending_teleport = true
	_pending_teleport_xf = target_xf
	global_transform = target_xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_pos = target_xf.origin
	_prev_velocity = Vector3.ZERO
	_has_prev_motion = false
	if is_inside_tree():
		var body_rid: RID = get_rid()
		PhysicsServer3D.body_set_state(body_rid, PhysicsServer3D.BODY_STATE_TRANSFORM, target_xf)
		PhysicsServer3D.body_set_state(body_rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
		PhysicsServer3D.body_set_state(body_rid, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _pending_teleport:
		state.transform = _pending_teleport_xf
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_pending_teleport = false
		_prev_pos = _pending_teleport_xf.origin
		_prev_velocity = Vector3.ZERO
		_has_prev_motion = false


func place_on_race_grid(pos: Vector3, yaw_rad: float) -> void:
	_steer_axis = 0.0
	current_steer_rad = 0.0
	_handbrake_drift_window = 0.0
	_ignore_impact_timer = 1.2
	var target_pos := Vector3(pos.x, maxf(pos.y, 0.42), pos.z)
	var target_xf := Transform3D(Basis(Vector3.UP, yaw_rad), target_pos)
	_apply_body_teleport(target_xf)
	if transmission_mode == TransmissionMode.AUTO:
		_set_gear(2)


func recover_vehicle(with_repair: bool = true) -> void:
	_steer_axis = 0.0
	current_steer_rad = 0.0
	_handbrake_drift_window = 0.0
	_ignore_impact_timer = 0.8
	var pos: Vector3 = global_position
	var target_xf: Transform3D = _spawn_transform
	if not (pos.y < -1.0 or WorldMapData.is_out_of_bounds(pos)):
		var yaw: float = global_rotation.y
		target_xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, maxf(pos.y + 0.9, 0.50), pos.z))
	_apply_body_teleport(target_xf)
	if transmission_mode == TransmissionMode.AUTO:
		_set_gear(2)
	if with_repair:
		repair_vehicle()


func apply_car_profile(profile: Dictionary) -> void:
	if profile.has("mass"):
		mass = float(profile["mass"])
		var mass_scale: float = clampf(mass / 1200.0, 0.90, 3.60)
		spring_stiffness = 31000.0 * mass_scale
		spring_damping = 4800.0 * sqrt(mass_scale)
		anti_roll_stiffness = 14000.0 * mass_scale
	if profile.has("peak_engine_torque"):
		peak_engine_torque = float(profile["peak_engine_torque"])
	if profile.has("final_drive"):
		final_drive = float(profile["final_drive"])
	if profile.has("front_lateral_grip"):
		front_lateral_grip = float(profile["front_lateral_grip"])
	if profile.has("rear_lateral_grip"):
		rear_lateral_grip = float(profile["rear_lateral_grip"])
	if profile.has("brake_force_max"):
		brake_force_max = float(profile["brake_force_max"])
	if profile.has("max_rpm"):
		max_rpm = float(profile["max_rpm"])
	if profile.has("redline_rpm"):
		redline_rpm = float(profile["redline_rpm"])
	if profile.has("aero_drag_coeff"):
		aero_drag_coeff = float(profile["aero_drag_coeff"])
	if profile.has("suspension_rest_dist"):
		suspension_rest_dist = float(profile["suspension_rest_dist"])
		for ray: RayCast3D in wheel_rays:
			ray.target_position = Vector3(0.0, -(suspension_rest_dist + wheel_radius), 0.0)
	if profile.has("sound_profile"):
		sound_profile = str(profile["sound_profile"])
	else:
		sound_profile = "jdm_i4"
	emit_signal("sound_profile_changed", sound_profile)


func _check_collision_impact(car_basis: Basis) -> void:
	if not _has_prev_motion:
		_prev_velocity = linear_velocity
		_prev_pos = global_position
		_has_prev_motion = true
		return

	if global_position.distance_squared_to(_prev_pos) > 16.0:
		_prev_velocity = linear_velocity
		_prev_pos = global_position
		return

	if (not GameData.cheat_god_mode) and _ignore_impact_timer <= 0.0 and _impact_cooldown <= 0.0:
		var dv: Vector3 = linear_velocity - _prev_velocity
		var horiz_dv_ms: float = Vector2(dv.x, dv.z).length()
		var vert_dv_ms: float = absf(dv.y)
		var impact_kmh: float = horiz_dv_ms * 3.6
		if vert_dv_ms > 15.0:
			impact_kmh = maxf(impact_kmh, (vert_dv_ms - 6.5) * 3.0)

		var touching: bool = get_contact_count() > 0
		if impact_kmh >= IMPACT_MIN_KMH and (touching or impact_kmh >= IMPACT_UNTOUCHED_KMH):
			var impact_dir: Vector3 = Vector3(-dv.x, 0.0, -dv.z)
			if impact_dir.length_squared() < 0.01:
				impact_dir = -car_basis.z
			else:
				impact_dir = impact_dir.normalized()
			var approx_hit: Vector3 = global_position + impact_dir * 1.9 + Vector3(0.0, 0.75, 0.0)
			_process_crash_event(impact_kmh, impact_dir, approx_hit)

	_prev_velocity = linear_velocity
	_prev_pos = global_position


func _physics_process(delta: float) -> void:
	if _pending_teleport:
		return
	_shift_cooldown = maxf(0.0, _shift_cooldown - delta)
	_rev_cut_timer = maxf(0.0, _rev_cut_timer - delta)
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	_ignore_impact_timer = maxf(0.0, _ignore_impact_timer - delta)
	_exhaust_pop_cd = maxf(0.0, _exhaust_pop_cd - delta)
	_sync_damage_state()
	rev_limiter_active = (not is_engine_dead) and (_rev_cut_timer > 0.0)

	if input_handbrake:
		_handbrake_drift_window = 0.45
	else:
		_handbrake_drift_window = maxf(0.0, _handbrake_drift_window - delta)

	# Out-of-bounds / ocean recovery returns car to road WITHOUT free repair
	if global_position.y < -6.0:
		recover_vehicle(false)
		return

	var car_basis: Basis = global_transform.basis
	var fwd_dir: Vector3 = -car_basis.z
	var right_dir: Vector3 = car_basis.x
	var up_dir: Vector3 = car_basis.y

	_check_collision_impact(car_basis)

	forward_speed = linear_velocity.dot(fwd_dir)
	var lateral_speed: float = linear_velocity.dot(right_dir)
	speed_kmh = absf(forward_speed) * 3.6

	# --- 1. Progressive Speed-Sensitive Steering (Patch 6.33: Analog / Joystick Direct Tuning) ---
	var raw_steer: float = clampf(input_steer, -1.0, 1.0)
	var sens_t: float = clampf((steering_sensitivity - 0.30) / 1.20, 0.0, 1.0)
	var ramp_rate: float = lerpf(9.5, 14.5, sens_t) if analog_steer_direct else lerpf(1.35, 4.40, sens_t)
	var return_rate: float = (6.5 if analog_steer_direct else 3.20) * steering_return_speed
	var steer_threshold: float = 0.005 if analog_steer_direct else 0.03

	if absf(raw_steer) > steer_threshold:
		var rate: float = ramp_rate * (1.6 if signf(raw_steer) != signf(_steer_axis) and absf(_steer_axis) > 0.1 else 1.0)
		_steer_axis = move_toward(_steer_axis, raw_steer, rate * delta)
	else:
		_steer_axis = move_toward(_steer_axis, 0.0, return_rate * delta)

	var curve_exp: float = 1.15 if analog_steer_direct else 1.35
	var curved_axis: float = signf(_steer_axis) * pow(absf(_steer_axis), curve_exp)

	var speed_ratio: float = clampf(speed_kmh / 175.0, 0.0, 1.0)
	var eff_high_steer_deg: float = maxf(high_speed_steer_deg, 10.5)
	var max_steer_deg: float = lerpf(low_speed_steer_deg, eff_high_steer_deg, speed_ratio)
	var max_steer_rad: float = deg_to_rad(max_steer_deg * lerpf(0.82, 1.12, sens_t))
	var target_steer: float = curved_axis * max_steer_rad

	if (_handbrake_drift_window > 0.0 or weather_grip_mult < 0.80) and absf(lateral_speed) > 2.8 and forward_speed > 5.0 and grounded_wheels >= 2:
		var assist: float = clampf(-lateral_speed * 0.028 * counter_steer_assist_strength, -0.16, 0.16)
		if signf(target_steer) == 0.0 or signf(target_steer) == signf(assist):
			target_steer = clampf(target_steer + assist, -max_steer_rad, max_steer_rad)

	current_steer_rad = target_steer

	# --- 2. Resolve Effective Throttle & Brake (with Auto-Reverse, 1-Thumb NOS & 0% HP Stall) ---
	var eff_throttle: float = clampf(input_throttle, 0.0, 1.0)
	var eff_brake: float = clampf(input_brake, 0.0, 1.0)
	var drive_sign: float = 1.0

	# Patch 6.30b + Fasa D1: NOS locked in Limp Mode (<=25% HP) or Dead Engine (0% HP)
	var nos_has_fuel: bool = GameData.cheat_unlimited_nos or (nos_charge > 2.0)
	var nos_trigger_ok: bool = (not is_engine_dead) and (not is_nos_locked_by_damage) and (not ui_hold_brake) and (not race_launch_lock) and input_nos and nos_has_fuel and (eff_brake < 0.1) and (not input_handbrake)
	if nos_trigger_ok:
		eff_throttle = 1.0

	if ui_hold_brake:
		eff_throttle = 0.0
		eff_brake = 1.0
		drive_sign = 1.0
		if transmission_mode == TransmissionMode.AUTO and current_gear_idx == 0:
			_set_gear(2)
	elif is_engine_dead:
		# Engine stalled at 0% HP: throttle disabled, brake & handbrake remain active to stop safely
		eff_throttle = 0.0
		drive_sign = 1.0
	elif transmission_mode == TransmissionMode.AUTO:
		if eff_brake > 0.1 and eff_throttle < 0.1:
			if forward_speed > 1.2 and current_gear_idx >= 2:
				drive_sign = 1.0
			else:
				if current_gear_idx != 0:
					_set_gear(0)
				eff_throttle = eff_brake
				eff_brake = 0.0
				drive_sign = -1.0
		elif eff_throttle > 0.1:
			if current_gear_idx == 0:
				if forward_speed < -1.2:
					eff_brake = eff_throttle
					eff_throttle = 0.0
				else:
					_set_gear(2)
					drive_sign = 1.0
			else:
				drive_sign = 1.0
	else:
		if current_gear_idx == 0:
			drive_sign = -1.0
		elif current_gear_idx == 1:
			drive_sign = 0.0
		else:
			drive_sign = 1.0

	is_reversing_visual = (not is_engine_dead) and (current_gear_idx == 0)
	is_braking_visual = (eff_brake > 0.1) or input_handbrake

	# --- 3. Engine RPM & Automatic Shifting / Kickdown ---
	var gear_ratio: float = gear_ratios[current_gear_idx]
	var wheel_rpm: float = (absf(forward_speed) / (TAU * wheel_radius)) * 60.0

	if is_engine_dead:
		current_rpm = move_toward(current_rpm, 0.0, delta * 4200.0)
	else:
		var target_rpm: float = idle_rpm
		if current_gear_idx == 1:
			target_rpm = lerpf(idle_rpm, max_rpm, eff_throttle)
		else:
			var coupled_rpm: float = wheel_rpm * absf(gear_ratio) * final_drive
			var clutch_slip_rpm: float = lerpf(idle_rpm, 2500.0, eff_throttle)
			target_rpm = maxf(coupled_rpm, clutch_slip_rpm)

		current_rpm = move_toward(current_rpm, clampf(target_rpm, idle_rpm, max_rpm + 150.0), delta * 6800.0)

		var upshift_rpm: float = redline_rpm * 0.94
		var downshift_rpm: float = maxf(redline_rpm * 0.34, 2100.0)
		var kickdown_ceiling: float = redline_rpm * 0.86
		if transmission_mode == TransmissionMode.AUTO and current_gear_idx >= 2 and _shift_cooldown <= 0.0:
			if current_rpm >= upshift_rpm and current_gear_idx < gear_ratios.size() - 1 and eff_throttle > 0.15:
				_set_gear(current_gear_idx + 1)
			elif current_rpm <= downshift_rpm and current_gear_idx > 2:
				_set_gear(current_gear_idx - 1)
			elif eff_throttle > 0.85 and current_rpm < redline_rpm * 0.56 and current_gear_idx > 2:
				var lower_ratio: float = absf(gear_ratios[current_gear_idx - 1])
				var predicted_rpm: float = wheel_rpm * lower_ratio * final_drive
				if predicted_rpm < kickdown_ceiling:
					_set_gear(current_gear_idx - 1)
		elif transmission_mode == TransmissionMode.MANUAL:
			if current_rpm >= max_rpm - 80.0 and eff_throttle > 0.1:
				_rev_cut_timer = 0.085

	# --- 4. Torque Curve Calculation, 4-Stage Damage Power & Exhaust Lift-Off Pop ---
	var rpm_norm: float = clampf((current_rpm - idle_rpm) / maxf(max_rpm - idle_rpm, 100.0), 0.0, 1.0)
	if (not is_engine_dead) and _prev_eff_throttle > 0.65 and eff_throttle < 0.15 and rpm_norm > 0.55 and _exhaust_pop_cd <= 0.0 and not ui_hold_brake:
		_exhaust_pop_cd = 0.55
		emit_signal("exhaust_pop_triggered", clampf(rpm_norm, 0.55, 1.0))
	_prev_eff_throttle = eff_throttle

	var torque_curve: float = 0.55 + 0.45 * sin(rpm_norm * PI * 0.85)
	var can_fire_nos: bool = nos_trigger_ok and current_gear_idx >= 2
	if is_engine_dead or is_nos_locked_by_damage:
		is_nos_active = false
	elif GameData.cheat_unlimited_nos:
		nos_charge = 100.0
		is_nos_active = can_fire_nos
	elif can_fire_nos and nos_charge > 2.0:
		is_nos_active = true
		nos_charge = maxf(0.0, nos_charge - delta * 24.0)
	else:
		is_nos_active = false
		var regen_rate: float = 16.0 if is_drifting else (9.5 if speed_kmh > 65.0 else 5.5)
		nos_charge = minf(100.0, nos_charge + delta * regen_rate)

	# Fasa D1: 4-Stage Power Curve (60-100%: 100% | 26-59%: 86-96% | 1-25%: 45-56% Limp | 0%: Dead)
	var health_mult: float = 1.0
	if is_engine_dead:
		health_mult = 0.0
	elif is_limp_mode:
		health_mult = lerpf(0.45, 0.56, clampf(vehicle_health / 25.0, 0.0, 1.0))
	elif vehicle_health < 60.0:
		health_mult = lerpf(0.86, 0.96, clampf((vehicle_health - 25.0) / 35.0, 0.0, 1.0))

	var engine_torque: float = 0.0
	if (not is_engine_dead) and (not rev_limiter_active) and current_gear_idx != 1 and _shift_cooldown <= 0.08:
		var nos_mult: float = 1.55 if is_nos_active else 1.0
		engine_torque = peak_engine_torque * torque_curve * eff_throttle * nos_mult * health_mult
		if current_rpm > redline_rpm:
			var taper: float = clampf(1.0 - (current_rpm - redline_rpm) / (max_rpm - redline_rpm), 0.0, 1.0)
			engine_torque *= taper

	var wet_traction: float = lerpf(0.86, 1.0, clampf((weather_grip_mult - 0.70) / 0.30, 0.0, 1.0))
	var total_drive_force: float = ((engine_torque * absf(gear_ratio) * final_drive) / wheel_radius) * wet_traction
	if is_engine_dead:
		total_drive_force = 0.0
	if race_launch_lock:
		total_drive_force = 0.0
		eff_brake = 1.0
		is_braking_visual = true
		linear_velocity = Vector3(linear_velocity.x * 0.12, minf(linear_velocity.y, 0.2), linear_velocity.z * 0.12)
		angular_velocity *= 0.12
		if not is_engine_dead:
			current_rpm = move_toward(current_rpm, lerpf(idle_rpm, redline_rpm * 0.88, clampf(input_throttle, 0.0, 1.0)), delta * 7500.0)
	elif ui_hold_brake:
		total_drive_force = 0.0
		eff_brake = 1.0
		is_braking_visual = true
		if speed_kmh < 4.5:
			linear_velocity = Vector3(linear_velocity.x * 0.20, minf(linear_velocity.y, 0.2), linear_velocity.z * 0.20)
			angular_velocity *= 0.20

	# --- 5. Per-Wheel Raycast Suspension, Anti-Roll Bar & Wet/Dry Tire Forces ---
	grounded_wheels = 0
	var rear_slip_active: bool = false
	var comp_dists: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var wheel_offsets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var susp_forces: Array[float] = [0.0, 0.0, 0.0, 0.0]

	for i in range(4):
		var ray: RayCast3D = wheel_rays[i]
		ray.force_raycast_update()

		if not ray.is_colliding():
			wheel_grounded[i] = false
			wheel_compression[i] = move_toward(wheel_compression[i], 0.0, delta * 5.0)
			continue

		grounded_wheels += 1
		wheel_grounded[i] = true
		var contact: Vector3 = ray.get_collision_point()
		wheel_contact_points[i] = contact
		wheel_contact_normals[i] = ray.get_collision_normal()

		var hit_dist: float = ray.global_position.distance_to(contact)
		var spring_len: float = clampf(hit_dist - wheel_radius, 0.0, suspension_rest_dist)
		var compression_dist: float = suspension_rest_dist - spring_len
		comp_dists[i] = compression_dist
		wheel_compression[i] = clampf(compression_dist / suspension_rest_dist, 0.0, 1.0)

		var w_off: Vector3 = ray.global_position - global_position
		wheel_offsets[i] = w_off
		var wheel_vel: Vector3 = linear_velocity + angular_velocity.cross(w_off)
		var spring_vel: float = wheel_vel.dot(up_dir)
		var s_force: float = compression_dist * spring_stiffness - spring_vel * spring_damping
		susp_forces[i] = clampf(s_force, 0.0, mass * 26.0)

	if wheel_grounded[0] and wheel_grounded[1]:
		var arb_front: float = (comp_dists[0] - comp_dists[1]) * anti_roll_stiffness
		susp_forces[0] = clampf(susp_forces[0] + arb_front, 0.0, mass * 28.0)
		susp_forces[1] = clampf(susp_forces[1] - arb_front, 0.0, mass * 28.0)
	if wheel_grounded[2] and wheel_grounded[3]:
		var arb_rear: float = (comp_dists[2] - comp_dists[3]) * anti_roll_stiffness
		susp_forces[2] = clampf(susp_forces[2] + arb_rear, 0.0, mass * 28.0)
		susp_forces[3] = clampf(susp_forces[3] - arb_rear, 0.0, mass * 28.0)

	for i in range(4):
		if not wheel_grounded[i]:
			continue

		var ray: RayCast3D = wheel_rays[i]
		var is_front: bool = i < 2
		var w_off: Vector3 = wheel_offsets[i]
		var susp_force_mag: float = susp_forces[i]
		apply_force(up_dir * susp_force_mag, w_off)

		var wheel_vel: Vector3 = linear_velocity + angular_velocity.cross(w_off)

		var w_fwd: Vector3 = fwd_dir
		var w_right: Vector3 = right_dir
		if is_front:
			var steer_rot: Basis = Basis(up_dir, current_steer_rad)
			w_fwd = (steer_rot * fwd_dir).normalized()
			w_right = (steer_rot * right_dir).normalized()

		var local_force_pt: Vector3 = Vector3(ray.position.x, center_of_mass.y - 0.05, ray.position.z)
		var horiz_offset: Vector3 = car_basis * local_force_pt

		var w_lat_speed: float = wheel_vel.dot(w_right)
		var grip: float = front_lateral_grip * weather_grip_mult
		if not is_front:
			if input_handbrake:
				grip = handbrake_rear_grip * weather_grip_mult
			else:
				grip = rear_lateral_grip * weather_grip_mult

		var desired_lat_force: float = -w_lat_speed * (mass * 0.25) * grip
		var lat_mult: float = (1.22 if is_front else (0.58 if input_handbrake else 1.32)) * weather_grip_mult
		var max_lat_grip: float = maxf(susp_force_mag, mass * 2.5) * lat_mult
		var lat_force: float = clampf(desired_lat_force, -max_lat_grip, max_lat_grip)
		apply_force(w_right * lat_force, horiz_offset)

		var wet_slide: bool = (weather_grip_mult < 0.80 and absf(w_lat_speed) > 4.2 and speed_kmh > 38.0)
		if not is_front and ((_handbrake_drift_window > 0.0 and absf(w_lat_speed) > 2.6 and speed_kmh > 22.0) or wet_slide):
			rear_slip_active = true

		var drive_share: float = 0.22 if is_front else 0.28
		if total_drive_force > 0.0 and not (not is_front and input_handbrake):
			var long_force: float = total_drive_force * drive_share * drive_sign
			apply_force(w_fwd * long_force, horiz_offset)

		var w_fwd_speed: float = wheel_vel.dot(w_fwd)
		if eff_brake > 0.05 and absf(w_fwd_speed) > 0.15:
			var brake_share: float = 0.30 if is_front else 0.20
			var b_force: float = -signf(w_fwd_speed) * brake_force_max * weather_brake_mult * eff_brake * brake_share
			apply_force(w_fwd * b_force, horiz_offset)
		elif input_handbrake and not is_front and absf(w_fwd_speed) > 0.2:
			var hb_force: float = -signf(w_fwd_speed) * handbrake_force * weather_brake_mult * 0.5
			apply_force(w_fwd * hb_force, horiz_offset)
		elif eff_throttle < 0.05 and absf(w_fwd_speed) > 0.1:
			var roll_coeff: float = 42.0 if is_engine_dead else 26.0
			var roll_drag: float = -w_fwd_speed * roll_coeff
			apply_force(w_fwd * roll_drag, horiz_offset)

	# --- 6. Active Roll/Pitch Stabilizer, Aero Drag & Downforce ---
	if grounded_wheels >= 2:
		var local_ang_vel: Vector3 = car_basis.inverse() * angular_velocity
		var stab_torque_local: Vector3 = Vector3(
			-local_ang_vel.x * mass * 0.95,
			0.0,
			-local_ang_vel.z * mass * 1.95
		)
		apply_torque(car_basis * stab_torque_local)

	var speed_sq: float = linear_velocity.length_squared()
	if speed_sq > 0.5:
		var drag_vec: Vector3 = -linear_velocity.normalized() * speed_sq * aero_drag_coeff
		apply_central_force(drag_vec)

	if grounded_wheels >= 2 and speed_kmh > 40.0:
		apply_central_force(-up_dir * (forward_speed * forward_speed) * downforce_coeff)

	if is_nos_active and (not is_engine_dead) and (not is_nos_locked_by_damage) and grounded_wheels >= 2 and not race_launch_lock and not ui_hold_brake:
		var nos_thrust: float = mass * 5.2 * wet_traction
		apply_central_force(fwd_dir * nos_thrust)

	# --- 7. Drift Detection (Handbrake or Wet Heavy Rain Slide) & Airtime Tracker ---
	var allow_drift: bool = (_handbrake_drift_window > 0.0) or (weather_grip_mult < 0.80)
	if allow_drift and grounded_wheels >= 2 and speed_kmh > 24.0 and rear_slip_active:
		var vel_flat: Vector2 = Vector2(lateral_speed, forward_speed)
		drift_angle_deg = absf(rad_to_deg(atan2(absf(vel_flat.x), maxf(absf(vel_flat.y), 0.1))))
		if drift_angle_deg > 13.0:
			is_drifting = true
			_drift_hold_timer = 0.35
			drift_combo_points += int(delta * (drift_angle_deg * 2.2 + speed_kmh * 0.6))
			emit_signal("drift_updated", true, drift_angle_deg, drift_combo_points)
		else:
			_decay_drift(delta)
	else:
		_decay_drift(delta)

	if grounded_wheels == 0:
		_air_timer += delta
		if _air_timer > 0.35:
			_was_airborne = true
	else:
		if _was_airborne and _air_timer > 0.45:
			var bonus: int = int(_air_timer * 120.0)
			emit_signal("airtime_landed", _air_timer, bonus)
		_air_timer = 0.0
		_was_airborne = false


func _decay_drift(delta: float) -> void:
	if _drift_hold_timer > 0.0:
		_drift_hold_timer -= delta
	elif is_drifting:
		is_drifting = false
		drift_angle_deg = 0.0
		emit_signal("drift_updated", false, 0.0, drift_combo_points)
		drift_combo_points = 0
