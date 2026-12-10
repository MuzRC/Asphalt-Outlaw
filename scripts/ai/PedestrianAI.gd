extends Node3D
class_name PedestrianAI

signal hit_by_player(impact_speed_kmh: float, hit_pos: Vector3)

enum PedState { WALK, PANIC_RUN, LAUNCHED, DOWNED }

const INACTIVE_PARK_POS := Vector3(9000.0, 0.0, 9000.0)
const GRAVITY := 24.0

var player_car: CarPhysics
var is_active: bool = false
var state: int = PedState.WALK

var _seg_a: Vector2 = Vector2.ZERO
var _seg_b: Vector2 = Vector2.ZERO
var _walk_forward: bool = true
var _walk_speed: float = 1.75
var _panic_speed: float = 5.4
var _current_yaw: float = 0.0
var _anim_t: float = 0.0
var _panic_timer: float = 0.0
var _down_timer: float = 0.0
var _hit_cooldown: float = 0.0
var _launch_vel: Vector3 = Vector3.ZERO
var _tumble_axis: Vector3 = Vector3.RIGHT
var _tumble_speed: float = 0.0
var _dodge_dir: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()

var _body_root: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _shadow_mesh: MeshInstance3D


func setup(target_player: CarPhysics, shared_shadow_mat: StandardMaterial3D, shirt_col: Color, pants_col: Color, skin_col: Color, seed_id: int) -> void:
	player_car = target_player
	_rng.seed = 6100 + seed_id

	# Grounded oval contact shadow
	_shadow_mesh = MeshInstance3D.new()
	var splane := PlaneMesh.new()
	splane.size = Vector2(0.85, 0.85)
	_shadow_mesh.mesh = splane
	_shadow_mesh.material_override = shared_shadow_mat
	_shadow_mesh.position = Vector3(0.0, 0.035, 0.0)
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)

	_body_root = Node3D.new()
	add_child(_body_root)
	_build_blocky_character(shirt_col, pants_col, skin_col)

	deactivate()


func _make_mat(col: Color, rough: float = 0.82) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _build_blocky_character(shirt_col: Color, pants_col: Color, skin_col: Color) -> void:
	var shirt_mat: StandardMaterial3D = _make_mat(shirt_col, 0.78)
	var pants_mat: StandardMaterial3D = _make_mat(pants_col, 0.86)
	var skin_mat: StandardMaterial3D = _make_mat(skin_col, 0.75)
	var hair_mat: StandardMaterial3D = _make_mat(Color(0.11, 0.10, 0.10), 0.90)

	# Torso (height ~1.72m total character so clearly visible next to cars)
	var torso := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(0.46, 0.56, 0.26)
	torso.mesh = tbox
	torso.position = Vector3(0.0, 1.00, 0.0)
	torso.material_override = shirt_mat
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(torso)

	# Head + Hair cap
	var head := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.32, 0.32, 0.32)
	head.mesh = hbox
	head.position = Vector3(0.0, 1.48, 0.0)
	head.material_override = skin_mat
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(head)

	var hair := MeshInstance3D.new()
	var cap_box := BoxMesh.new()
	cap_box.size = Vector3(0.34, 0.11, 0.34)
	hair.mesh = cap_box
	hair.position = Vector3(0.0, 1.62, 0.0)
	hair.material_override = hair_mat
	hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_root.add_child(hair)

	# Left & Right Arms (pivoted at shoulder)
	_arm_l = _create_limb(Vector3(-0.32, 1.24, 0.0), Vector3(0.15, 0.50, 0.15), -0.23, shirt_mat)
	_arm_r = _create_limb(Vector3(0.32, 1.24, 0.0), Vector3(0.15, 0.50, 0.15), -0.23, shirt_mat)

	# Left & Right Legs (pivoted at hip)
	_leg_l = _create_limb(Vector3(-0.13, 0.72, 0.0), Vector3(0.18, 0.70, 0.18), -0.35, pants_mat)
	_leg_r = _create_limb(Vector3(0.13, 0.72, 0.0), Vector3(0.18, 0.70, 0.18), -0.35, pants_mat)


func _create_limb(pivot_pos: Vector3, box_dim: Vector3, mesh_y_off: float, mat: StandardMaterial3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	_body_root.add_child(pivot)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_dim
	mi.mesh = bm
	mi.position = Vector3(0.0, mesh_y_off, 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	return pivot


func spawn_on_sidewalk(seg_a: Vector2, seg_b: Vector2, t_pos: float, forward_dir: bool) -> void:
	_seg_a = seg_a
	_seg_b = seg_b
	_walk_forward = forward_dir
	_walk_speed = _rng.randf_range(1.45, 2.25)
	_panic_speed = _rng.randf_range(5.0, 6.2)
	state = PedState.WALK
	_panic_timer = 0.0
	_down_timer = 0.0
	_hit_cooldown = 0.0
	_anim_t = _rng.randf_range(0.0, TAU)

	var p2: Vector2 = _seg_a.lerp(_seg_b, clampf(t_pos, 0.05, 0.95))
	var dir: Vector2 = (_seg_b - _seg_a).normalized()
	if not _walk_forward:
		dir = -dir
	_current_yaw = atan2(-dir.x, -dir.y)

	global_position = Vector3(p2.x, 0.03, p2.y)
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
	_reset_pose()

	is_active = true
	visible = true
	set_physics_process(true)


func deactivate() -> void:
	is_active = false
	visible = false
	global_position = INACTIVE_PARK_POS
	set_physics_process(false)


func _reset_pose() -> void:
	_body_root.position = Vector3.ZERO
	_body_root.rotation = Vector3.ZERO
	_arm_l.rotation = Vector3.ZERO
	_arm_r.rotation = Vector3.ZERO
	_leg_l.rotation = Vector3.ZERO
	_leg_r.rotation = Vector3.ZERO
	_shadow_mesh.visible = true


func _trigger_hit_knockback(car_vel: Vector3, car_pos: Vector3, car_spd_kmh: float) -> void:
	state = PedState.LAUNCHED
	_hit_cooldown = 2.6
	_down_timer = 3.2

	var push: Vector3 = global_position - car_pos
	push.y = 0.0
	if push.length_squared() < 0.01:
		push = Vector3(1.0, 0.0, 0.0)
	else:
		push = push.normalized()

	var vel_flat := Vector3(car_vel.x, 0.0, car_vel.z)
	var launch_horiz: Vector3 = (vel_flat * 0.65) + push * clampf(4.5 + car_spd_kmh * 0.14, 5.0, 16.0)
	var up_pop: float = clampf(4.2 + car_spd_kmh * 0.09, 4.5, 11.5)
	_launch_vel = Vector3(launch_horiz.x, up_pop, launch_horiz.z)

	_tumble_axis = Vector3(-push.z, 0.25, push.x).normalized()
	_tumble_speed = clampf(5.5 + car_spd_kmh * 0.12, 6.0, 15.0)

	# Flail limbs on impact
	_arm_l.rotation.x = -2.2
	_arm_r.rotation.x = -2.2
	_leg_l.rotation.x = 0.6
	_leg_r.rotation.x = -0.6

	emit_signal("hit_by_player", car_spd_kmh, global_position)


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)

	# --- State 1: Arcade Knockback Flight ---
	if state == PedState.LAUNCHED:
		_launch_vel.y -= GRAVITY * delta
		var next_p: Vector3 = global_position + _launch_vel * delta
		_body_root.rotate(_tumble_axis, _tumble_speed * delta)

		if next_p.y <= 0.18 and _launch_vel.y < 0.0:
			next_p.y = 0.18
			_launch_vel *= 0.35
			if absf(_launch_vel.y) < 2.2:
				state = PedState.DOWNED
				_body_root.rotation = Vector3(PI * 0.5, 0.0, 0.0)
				_body_root.position = Vector3(0.0, 0.18, 0.0)
			else:
				_launch_vel.y = absf(_launch_vel.y) * 0.45

		next_p.x = clampf(next_p.x, -455.0, 455.0)
		next_p.z = clampf(next_p.z, -455.0, 455.0)
		global_position = next_p
		_shadow_mesh.global_position = Vector3(next_p.x, 0.035, next_p.z)
		return

	# --- State 2: Lying Down Briefly -> Stand Up & Run Away ---
	if state == PedState.DOWNED:
		_down_timer -= delta
		if _down_timer <= 0.0:
			global_position.y = 0.03
			_reset_pose()
			state = PedState.PANIC_RUN
			_panic_timer = 4.0
			if player_car != null:
				var away := Vector2(global_position.x - player_car.global_position.x, global_position.z - player_car.global_position.z)
				_dodge_dir = away.normalized() if away.length_squared() > 0.1 else Vector2(1.0, 0.0)
			else:
				_dodge_dir = Vector2(1.0, 0.0)
		return

	# --- Collision & Danger Check Against PlayerCar (Ultra-lightweight math check) ---
	if player_car != null and _hit_cooldown <= 0.0:
		var cp: Vector3 = player_car.global_position
		if absf(cp.y - global_position.y) < 2.2:
			var rel_world: Vector3 = global_position - cp
			var rel_xz_sq: float = rel_world.x * rel_world.x + rel_world.z * rel_world.z

			# Check direct OBB hit against PlayerCar body (~1.18m half-width x 2.28m half-length)
			if rel_xz_sq < 9.0:
				var local_x: float = rel_world.dot(player_car.global_transform.basis.x)
				var local_z: float = rel_world.dot(player_car.global_transform.basis.z)
				if absf(local_x) < 1.28 and absf(local_z) < 2.38:
					var hit_spd: float = maxf(player_car.speed_kmh, player_car.linear_velocity.length() * 3.6)
					if hit_spd > 6.5:
						_trigger_hit_knockback(player_car.linear_velocity, cp, hit_spd)
						return

			# Panic & dodge if car rushes fast or drifts within 13.5m!
			if rel_xz_sq < 182.0 and player_car.speed_kmh > 22.0:
				var car_vel_xz := Vector2(player_car.linear_velocity.x, player_car.linear_velocity.z)
				var to_ped := Vector2(rel_world.x, rel_world.z)
				var approaching: bool = car_vel_xz.dot(to_ped) > 0.0
				if approaching or player_car.is_drifting or rel_xz_sq < 42.0:
					state = PedState.PANIC_RUN
					_panic_timer = 2.8
					# Jump perpendicular away from car's velocity vector
					if car_vel_xz.length_squared() > 1.0:
						var v_dir: Vector2 = car_vel_xz.normalized()
						var perp := Vector2(-v_dir.y, v_dir.x)
						if perp.dot(to_ped) < 0.0:
							perp = -perp
						_dodge_dir = (perp * 0.78 + to_ped.normalized() * 0.22).normalized()
					else:
						_dodge_dir = to_ped.normalized()

	# --- State 3: Panic Run Away ---
	var move_dir := Vector2.ZERO
	var move_spd: float = _walk_speed

	if state == PedState.PANIC_RUN:
		_panic_timer -= delta
		move_dir = _dodge_dir
		move_spd = _panic_speed
		if _panic_timer <= 0.0:
			state = PedState.WALK
	else:
		# --- State 4: Relaxed Sidewalk Patrol ---
		var target_pt: Vector2 = _seg_b if _walk_forward else _seg_a
		var cur2 := Vector2(global_position.x, global_position.z)
		var diff: Vector2 = target_pt - cur2
		if diff.length_squared() < 4.0:
			_walk_forward = not _walk_forward
			target_pt = _seg_b if _walk_forward else _seg_a
			diff = target_pt - cur2
		move_dir = diff.normalized() if diff.length_squared() > 0.01 else Vector2(0.0, -1.0)
		move_spd = _walk_speed

	var next_x: float = clampf(global_position.x + move_dir.x * move_spd * delta, -452.0, 452.0)
	var next_z: float = clampf(global_position.z + move_dir.y * move_spd * delta, -452.0, 452.0)
	var target_yaw: float = atan2(-move_dir.x, -move_dir.y)
	_current_yaw = lerp_angle(_current_yaw, target_yaw, clampf(delta * 9.0, 0.0, 1.0))

	global_position = Vector3(next_x, 0.03, next_z)
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
	_shadow_mesh.position = Vector3(0.0, 0.035, 0.0)

	# Smooth procedural walk / panic-run limb animation
	var anim_rate: float = 12.5 if state == PedState.PANIC_RUN else 5.8
	var swing_amp: float = 0.85 if state == PedState.PANIC_RUN else 0.45
	_anim_t += delta * anim_rate
	var sw: float = sin(_anim_t) * swing_amp

	_leg_l.rotation.x = sw
	_leg_r.rotation.x = -sw
	if state == PedState.PANIC_RUN:
		# Raised panicked arms while running away
		_arm_l.rotation.x = -1.9 + sw * 0.45
		_arm_r.rotation.x = -1.9 - sw * 0.45
		_body_root.position.y = absf(sin(_anim_t)) * 0.10
	else:
		_arm_l.rotation.x = -sw * 0.75
		_arm_r.rotation.x = sw * 0.75
		_body_root.position.y = absf(sin(_anim_t)) * 0.04
