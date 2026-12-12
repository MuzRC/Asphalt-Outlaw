extends Node3D
class_name FollowCamera

const Loc = preload("res://scripts/utils/Loc.gd")

enum ViewMode { CHASE_FAR, CHASE_CLOSE, HOOD }

var current_mode: int = ViewMode.CHASE_FAR
var car: CarPhysics

@onready var camera: Camera3D = $Camera3D

var _smoothed_pos: Vector3 = Vector3.ZERO
var _smoothed_yaw: float = 0.0
var _shake_trauma: float = 0.0
var _shake_t: float = 0.0
var _nos_blend: float = 0.0
var _nos_vib_t: float = 0.0

# Patch 6.36: On-Foot GTA 360-Degree Orbit Camera Mode
var _on_foot_target: Node3D = null
var _orbit_yaw: float = 0.0
var _orbit_pitch: float = -0.24
var _orbit_dist: float = 4.2


func _ready() -> void:
	car = get_parent() as CarPhysics
	top_level = true
	if car != null:
		_smoothed_pos = car.global_position
		_smoothed_yaw = car.global_rotation.y
		car.vehicle_impacted.connect(_on_vehicle_impacted)
	_apply_mode_instant()


func _on_vehicle_impacted(impact_kmh: float, _impact_dir: Vector3, _world_pos: Vector3) -> void:
	var add_t: float = clampf((impact_kmh - 20.0) / 70.0, 0.25, 1.0)
	_shake_trauma = clampf(_shake_trauma + add_t, 0.0, 1.0)


func cycle_view_mode() -> String:
	current_mode = (current_mode + 1) % 3
	return get_mode_label()


func get_mode_label() -> String:
	match current_mode:
		ViewMode.CHASE_FAR:
			return Loc.t("cam_far")
		ViewMode.CHASE_CLOSE:
			return Loc.t("cam_close")
		ViewMode.HOOD:
			return Loc.t("cam_hood")
	return "CAM"


func set_on_foot_target(char_node: Node3D, initial_yaw: float) -> void:
	_on_foot_target = char_node
	_orbit_yaw = initial_yaw
	_orbit_pitch = -0.24
	if char_node != null:
		_smoothed_pos = char_node.global_position + Vector3(0.0, 1.48, 0.0)


func clear_on_foot_target() -> void:
	_on_foot_target = null
	if car != null:
		_smoothed_pos = car.global_position
		_smoothed_yaw = car.global_rotation.y


func is_on_foot_mode() -> bool:
	return _on_foot_target != null


func add_orbit_delta(dx_px: float, dy_px: float) -> void:
	_orbit_yaw = wrapf(_orbit_yaw - dx_px * 0.0068, -PI, PI)
	_orbit_pitch = clampf(_orbit_pitch - dy_px * 0.0052, deg_to_rad(-42.0), deg_to_rad(18.0))


func add_camera_shake(amount: float) -> void:
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 1.0)


func get_active_yaw() -> float:
	if _on_foot_target != null:
		return _orbit_yaw
	return _smoothed_yaw


func _apply_mode_instant() -> void:
	if camera == null:
		return
	camera.current = true


func _physics_process(delta: float) -> void:
	if camera == null:
		return

	if _on_foot_target != null:
		var foot_shake := Vector3.ZERO
		if _shake_trauma > 0.005:
			_shake_t += delta * 52.0
			var f_mag: float = _shake_trauma * _shake_trauma * 0.28
			foot_shake = Vector3(sin(_shake_t * 1.3) * f_mag, cos(_shake_t * 1.9) * f_mag * 0.7, 0.0)
			_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.4)
		var focus_pt: Vector3 = _on_foot_target.global_position + Vector3(0.0, 1.42, 0.0)
		_smoothed_pos = _smoothed_pos.lerp(focus_pt, clampf(delta * 15.0, 0.0, 1.0))
		global_position = _smoothed_pos
		global_rotation = Vector3(_orbit_pitch, _orbit_yaw, 0.0)
		camera.position = Vector3(0.0, 0.16, _orbit_dist) + foot_shake
		camera.rotation = Vector3.ZERO
		camera.fov = lerpf(camera.fov, 66.0, clampf(delta * 8.0, 0.0, 1.0))
		return

	if car == null:
		return

	var speed_ratio: float = clampf(car.speed_kmh / 185.0, 0.0, 1.0)
	var target_nos: float = 1.0 if car.is_nos_active else 0.0
	var nos_rate: float = 6.5 if car.is_nos_active else 3.8
	_nos_blend = move_toward(_nos_blend, target_nos, delta * nos_rate)

	var shake_off := Vector3.ZERO
	if _shake_trauma > 0.005:
		_shake_t += delta * 52.0
		var mag: float = _shake_trauma * _shake_trauma * 0.34
		shake_off = Vector3(sin(_shake_t * 1.3) * mag, cos(_shake_t * 1.9) * mag * 0.7, 0.0)
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.4)

	if _nos_blend > 0.02:
		_nos_vib_t += delta * 68.0
		var vib: float = 0.032 * _nos_blend
		shake_off += Vector3(sin(_nos_vib_t * 1.1) * vib, cos(_nos_vib_t * 1.7) * vib * 0.65, 0.0)

	if current_mode == ViewMode.HOOD:
		global_transform = car.global_transform
		camera.position = Vector3(0.0, 1.38, -0.55) + shake_off * 0.45
		camera.rotation = Vector3(deg_to_rad(-3.0), 0.0, 0.0)
		camera.fov = lerpf(68.0, 82.0, speed_ratio) + _nos_blend * 10.5
		return

	# Chase Far / Chase Close smooth rig
	var target_pos: Vector3 = car.global_position
	_smoothed_pos = _smoothed_pos.lerp(target_pos, clampf(delta * 14.0, 0.0, 1.0))

	var target_yaw: float = car.global_rotation.y
	if car.forward_speed < -4.0:
		target_yaw += PI
	_smoothed_yaw = lerp_angle(_smoothed_yaw, target_yaw, clampf(delta * 6.5, 0.0, 1.0))

	global_position = _smoothed_pos
	global_rotation = Vector3(0.0, _smoothed_yaw, 0.0)

	if current_mode == ViewMode.CHASE_FAR:
		camera.position = Vector3(0.0, 3.6 - _nos_blend * 0.14, 7.6 + speed_ratio * 1.1 + _nos_blend * 0.85) + shake_off
		camera.rotation = Vector3(deg_to_rad(-16.0), 0.0, 0.0)
		camera.fov = lerpf(64.0, 76.0, speed_ratio) + _nos_blend * 12.5
	else:
		camera.position = Vector3(0.0, 2.55 - _nos_blend * 0.10, 5.2 + speed_ratio * 0.7 + _nos_blend * 0.65) + shake_off
		camera.rotation = Vector3(deg_to_rad(-12.0), 0.0, 0.0)
		camera.fov = lerpf(66.0, 78.0, speed_ratio) + _nos_blend * 11.5
