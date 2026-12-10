extends RigidBody3D
class_name CarPhysics

signal gear_changed(new_gear_label: String, gear_index: int)
signal drift_updated(is_drifting: bool, drift_angle_deg: float, current_points: int)
signal airtime_landed(air_seconds: float, bonus_points: int)

enum TransmissionMode { AUTO, MANUAL }

# --- Vehicle Profile Parameters (Ready for Phase 5 Garage Upgrades) ---
@export var peak_engine_torque: float = 215.0
@export var final_drive: float = 4.35
@export var max_rpm: float = 7400.0
@export var idle_rpm: float = 900.0
@export var redline_rpm: float = 6900.0
@export var brake_force_max: float = 6800.0
@export var handbrake_force: float = 4200.0

# --- Suspension Tuning (Calibrated for Ray Y = 0.65m -> Planted on Asphalt) ---
# Weight/wheel = 1150 * 9.8 / 4 = 2817.5 N -> eq compression = 2817.5 / 24500 = 0.115m
# Contact at rest = 0.65 - (0.42 + 0.32 - 0.115) = +0.025m (tires firmly kiss road)
@export var suspension_rest_dist: float = 0.42
@export var wheel_radius: float = 0.32
@export var spring_stiffness: float = 24500.0
@export var spring_damping: float = 3300.0

# --- Tire Grip & Progressive Steering ---
@export var front_lateral_grip: float = 5.8
@export var rear_lateral_grip: float = 6.2
@export var handbrake_rear_grip: float = 1.65
@export var drift_rear_grip: float = 3.1
@export var low_speed_steer_deg: float = 28.0
@export var high_speed_steer_deg: float = 9.0
@export var counter_steer_assist_strength: float = 0.35

# Runtime configurable via GameConfig Settings
var steering_sensitivity: float = 0.65
var steering_return_speed: float = 1.0

# --- Aerodynamics ---
@export var aero_drag_coeff: float = 0.44
@export var downforce_coeff: float = 0.95

# 6-Speed Gearbox: index 0 = R, 1 = N, 2..7 = Gears 1..6
var gear_ratios: Array[float] = [-3.20, 0.0, 3.35, 2.18, 1.56, 1.18, 0.91, 0.70]
var gear_labels: Array[String] = ["R", "N", "1", "2", "3", "4", "5", "6"]

# --- Live Inputs (Fed by HUDController / Keyboard) ---
var input_throttle: float = 0.0
var input_brake: float = 0.0
var input_steer: float = 0.0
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
var wheel_compression: Array[float] = [0.27, 0.27, 0.27, 0.27]
var wheel_grounded: Array[bool] = [false, false, false, false]
var wheel_contact_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var wheel_contact_normals: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]

var _steer_axis: float = 0.0
var _shift_cooldown: float = 0.0
var _rev_cut_timer: float = 0.0
var _air_timer: float = 0.0
var _was_airborne: bool = false
var _drift_hold_timer: float = 0.0
var _spawn_transform: Transform3D

@onready var wheel_rays: Array[RayCast3D] = [
	$Wheels/RayFL,
	$Wheels/RayFR,
	$Wheels/RayRL,
	$Wheels/RayRR
]


func _ready() -> void:
	mass = 1150.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.32, 0.0)
	linear_damp = 0.015
	angular_damp = 0.42
	can_sleep = false
	continuous_cd = true
	_spawn_transform = global_transform

	for ray in wheel_rays:
		ray.target_position = Vector3(0.0, -(suspension_rest_dist + wheel_radius), 0.0)
		ray.enabled = true
		ray.exclude_parent = true

	_apply_settings(GameConfig.settings)
	GameConfig.settings_changed.connect(_apply_settings)
	emit_signal("gear_changed", get_gear_label(), current_gear_idx)


func set_spawn_transform(xf: Transform3D) -> void:
	_spawn_transform = xf


func _apply_settings(cfg: Dictionary) -> void:
	steering_sensitivity = clampf(float(cfg.get("steer_sensitivity", 0.65)), 0.30, 1.50)
	steering_return_speed = clampf(float(cfg.get("steer_return", 1.0)), 0.50, 2.00)
	var saved_trans := int(cfg.get("transmission_mode", TransmissionMode.AUTO))
	if saved_trans != transmission_mode:
		set_transmission_mode(saved_trans)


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
	current_gear_idx = idx
	_shift_cooldown = 0.28
	emit_signal("gear_changed", get_gear_label(), current_gear_idx)


func recover_vehicle() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_steer_axis = 0.0
	current_steer_rad = 0.0
	var pos := global_position
	# Open-world island bounds check (±510m) or fell into ocean (y < -1.0)
	if pos.y < -1.0 or absf(pos.x) > 510.0 or absf(pos.z) > 510.0:
		global_transform = _spawn_transform
	else:
		var yaw := global_rotation.y
		global_position = Vector3(pos.x, maxf(pos.y + 0.9, 0.50), pos.z)
		global_rotation = Vector3(0.0, yaw, 0.0)
	if transmission_mode == TransmissionMode.AUTO:
		_set_gear(2)


# Hook for Phase 5 Garage Upgrades / Car Profiles
func apply_car_profile(profile: Dictionary) -> void:
	if profile.has("mass"):
		mass = float(profile["mass"])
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
		for ray in wheel_rays:
			ray.target_position = Vector3(0.0, -(suspension_rest_dist + wheel_radius), 0.0)


func _physics_process(delta: float) -> void:
	_shift_cooldown = maxf(0.0, _shift_cooldown - delta)
	_rev_cut_timer = maxf(0.0, _rev_cut_timer - delta)
	rev_limiter_active = _rev_cut_timer > 0.0

	# Auto-recover if car plunges deep into ocean
	if global_position.y < -6.0:
		recover_vehicle()
		return

	var fwd_dir := -global_transform.basis.z
	var right_dir := global_transform.basis.x
	var up_dir := global_transform.basis.y

	forward_speed = linear_velocity.dot(fwd_dir)
	var lateral_speed := linear_velocity.dot(right_dir)
	speed_kmh = absf(forward_speed) * 3.6

	# --- 1. Progressive Speed-Sensitive Steering (Smooth & Tunable via Settings) ---
	var raw_steer := clampf(input_steer, -1.0, 1.0)
	var sens_t := clampf((steering_sensitivity - 0.30) / 1.20, 0.0, 1.0)
	var ramp_rate := lerpf(1.35, 4.40, sens_t)
	var return_rate := 3.20 * steering_return_speed

	if absf(raw_steer) > 0.03:
		var rate := ramp_rate * (1.6 if signf(raw_steer) != signf(_steer_axis) and absf(_steer_axis) > 0.1 else 1.0)
		_steer_axis = move_toward(_steer_axis, raw_steer, rate * delta)
	else:
		_steer_axis = move_toward(_steer_axis, 0.0, return_rate * delta)

	var curved_axis := signf(_steer_axis) * pow(absf(_steer_axis), 1.35)

	var speed_ratio := clampf(speed_kmh / 145.0, 0.0, 1.0)
	var max_steer_deg := lerpf(low_speed_steer_deg, high_speed_steer_deg, speed_ratio)
	var max_steer_rad := deg_to_rad(max_steer_deg * lerpf(0.82, 1.12, sens_t))
	var target_steer := curved_axis * max_steer_rad

	if absf(lateral_speed) > 2.4 and forward_speed > 5.0 and grounded_wheels >= 2:
		var assist := clampf(-lateral_speed * 0.032 * counter_steer_assist_strength, -0.22, 0.22)
		if signf(target_steer) == 0.0 or signf(target_steer) == signf(assist):
			target_steer = clampf(target_steer + assist, -max_steer_rad, max_steer_rad)

	current_steer_rad = target_steer

	# --- 2. Resolve Effective Throttle & Brake (with Auto-Reverse in AT Mode) ---
	var eff_throttle := clampf(input_throttle, 0.0, 1.0)
	var eff_brake := clampf(input_brake, 0.0, 1.0)
	var drive_sign := 1.0

	if transmission_mode == TransmissionMode.AUTO:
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

	is_reversing_visual = (current_gear_idx == 0)
	is_braking_visual = (eff_brake > 0.1) or input_handbrake

	# --- 3. Engine RPM & Automatic Shifting / Kickdown ---
	var gear_ratio := gear_ratios[current_gear_idx]
	var wheel_rpm := (absf(forward_speed) / (TAU * wheel_radius)) * 60.0
	var target_rpm := idle_rpm

	if current_gear_idx == 1:
		target_rpm = lerpf(idle_rpm, max_rpm, eff_throttle)
	else:
		var coupled_rpm := wheel_rpm * absf(gear_ratio) * final_drive
		var clutch_slip_rpm := lerpf(idle_rpm, 2500.0, eff_throttle)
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

	# --- 4. Torque Curve Calculation ---
	var rpm_norm := clampf((current_rpm - idle_rpm) / (max_rpm - idle_rpm), 0.0, 1.0)
	var torque_curve := 0.55 + 0.45 * sin(rpm_norm * PI * 0.85)
	if input_nos and nos_charge > 2.0 and eff_throttle > 0.1 and current_gear_idx >= 2:
		is_nos_active = true
		nos_charge = maxf(0.0, nos_charge - delta * 26.0)
	else:
		is_nos_active = false
		var regen_rate: float = 16.0 if is_drifting else (9.5 if speed_kmh > 65.0 else 5.5)
		nos_charge = minf(100.0, nos_charge + delta * regen_rate)

	var engine_torque: float = 0.0
	if not rev_limiter_active and current_gear_idx != 1 and _shift_cooldown <= 0.08:
		var nos_mult: float = 1.42 if is_nos_active else 1.0
		engine_torque = peak_engine_torque * torque_curve * eff_throttle * nos_mult
		if current_rpm > redline_rpm:
			var taper: float = clampf(1.0 - (current_rpm - redline_rpm) / (max_rpm - redline_rpm), 0.0, 1.0)
			engine_torque *= taper

	var total_drive_force := (engine_torque * absf(gear_ratio) * final_drive) / wheel_radius

	# --- 5. Per-Wheel Raycast Suspension & Tire Forces ---
	grounded_wheels = 0
	var rear_slip_active := false

	for i in range(4):
		var ray: RayCast3D = wheel_rays[i]
		ray.force_raycast_update()
		var is_front := i < 2

		if not ray.is_colliding():
			wheel_grounded[i] = false
			wheel_compression[i] = move_toward(wheel_compression[i], 0.0, delta * 5.0)
			continue

		grounded_wheels += 1
		wheel_grounded[i] = true
		var contact := ray.get_collision_point()
		wheel_contact_points[i] = contact
		wheel_contact_normals[i] = ray.get_collision_normal()

		var hit_dist := ray.global_position.distance_to(contact)
		var spring_len := clampf(hit_dist - wheel_radius, 0.0, suspension_rest_dist)
		var compression_dist := suspension_rest_dist - spring_len
		wheel_compression[i] = clampf(compression_dist / suspension_rest_dist, 0.0, 1.0)

		var wheel_offset := ray.global_position - global_position
		var wheel_vel := linear_velocity + angular_velocity.cross(wheel_offset)

		var spring_vel := wheel_vel.dot(up_dir)
		var susp_force_mag := compression_dist * spring_stiffness - spring_vel * spring_damping
		susp_force_mag = clampf(susp_force_mag, 0.0, mass * 26.0)
		apply_force(up_dir * susp_force_mag, wheel_offset)

		var w_fwd := fwd_dir
		var w_right := right_dir
		if is_front:
			var steer_basis := Basis(up_dir, current_steer_rad)
			w_fwd = (steer_basis * fwd_dir).normalized()
			w_right = (steer_basis * right_dir).normalized()

		var horiz_offset := wheel_offset - up_dir * 0.20

		var w_lat_speed := wheel_vel.dot(w_right)
		var grip := front_lateral_grip
		if not is_front:
			if input_handbrake:
				grip = handbrake_rear_grip
			elif absf(w_lat_speed) > 3.2 and eff_throttle > 0.45:
				grip = drift_rear_grip
			else:
				grip = rear_lateral_grip

		var desired_lat_force := -w_lat_speed * (mass * 0.25) * grip
		var max_lat_grip := maxf(susp_force_mag, mass * 2.4) * (1.28 if is_front else (0.42 if input_handbrake else 1.15))
		var lat_force := clampf(desired_lat_force, -max_lat_grip, max_lat_grip)
		apply_force(w_right * lat_force, horiz_offset)

		if not is_front and absf(w_lat_speed) > 2.6 and speed_kmh > 22.0:
			rear_slip_active = true

		var drive_share := 0.15 if is_front else 0.35
		if total_drive_force > 0.0 and not (not is_front and input_handbrake):
			var long_force := total_drive_force * drive_share * drive_sign
			apply_force(w_fwd * long_force, horiz_offset)

		var w_fwd_speed := wheel_vel.dot(w_fwd)
		if eff_brake > 0.05 and absf(w_fwd_speed) > 0.15:
			var brake_share := 0.30 if is_front else 0.20
			var b_force := -signf(w_fwd_speed) * brake_force_max * eff_brake * brake_share
			apply_force(w_fwd * b_force, horiz_offset)
		elif input_handbrake and not is_front and absf(w_fwd_speed) > 0.2:
			var hb_force := -signf(w_fwd_speed) * handbrake_force * 0.5
			apply_force(w_fwd * hb_force, horiz_offset)
		elif eff_throttle < 0.05 and absf(w_fwd_speed) > 0.1:
			var roll_drag := -w_fwd_speed * 26.0
			apply_force(w_fwd * roll_drag, horiz_offset)

	# --- 6. Aerodynamic Drag & Dynamic Downforce ---
	var speed_sq := linear_velocity.length_squared()
	if speed_sq > 0.5:
		var drag_vec := -linear_velocity.normalized() * speed_sq * aero_drag_coeff
		apply_central_force(drag_vec)

	if grounded_wheels >= 2 and speed_kmh > 40.0:
		apply_central_force(-up_dir * (forward_speed * forward_speed) * downforce_coeff)

	# --- 7. Drift Detection & Airtime Tracker ---
	if grounded_wheels >= 2 and speed_kmh > 24.0 and rear_slip_active:
		var vel_flat := Vector2(lateral_speed, forward_speed)
		drift_angle_deg = absf(rad_to_deg(atan2(absf(vel_flat.x), maxf(absf(vel_flat.y), 0.1))))
		if drift_angle_deg > 11.0:
			is_drifting = true
			_drift_hold_timer = 0.5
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
			var bonus := int(_air_timer * 120.0)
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
