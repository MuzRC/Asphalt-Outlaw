extends AnimatableBody3D
class_name PoliceAI

signal rammed_player(impact_speed_kmh: float)

var player_car: CarPhysics
var is_active: bool = false
var is_roadblock_unit: bool = false
var aggression_level: int = 1 # 1..3 matching Wanted Stars
var unit_index: int = 0

var current_speed: float = 0.0
var _current_yaw: float = 0.0
var _siren_timer: float = 0.0
var _stuck_timer: float = 0.0
var _reverse_timer: float = 0.0
var _reverse_steer: float = 1.0
var _last_check_pos: Vector3 = Vector3.ZERO
var _ram_cooldown: float = 0.0
var _rng := RandomNumberGenerator.new()

var _ray_ground: RayCast3D
var _ray_front: RayCast3D
var _ray_left: RayCast3D
var _ray_right: RayCast3D
var _hit_area: Area3D
var _visual_pivot: Node3D
var _light_red_mat: StandardMaterial3D
var _light_blue_mat: StandardMaterial3D


func setup(target_player: CarPhysics, model_path: String, shared_shadow_mat: StandardMaterial3D, idx: int) -> void:
	player_car = target_player
	unit_index = idx
	_rng.seed = 7700 + idx
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 1

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.92, 1.15, 4.05)
	col.shape = box
	col.position = Vector3(0.0, 0.65, 0.0)
	add_child(col)

	# Ground-follow raycast so police can smoothly climb Mountain Touge ramps too
	_ray_ground = RayCast3D.new()
	_ray_ground.position = Vector3(0.0, 2.2, 0.0)
	_ray_ground.target_position = Vector3(0.0, -5.5, 0.0)
	_ray_ground.enabled = false
	_ray_ground.exclude_parent = true
	add_child(_ray_ground)

	# Obstacle avoidance whiskers (Front, Front-Left, Front-Right)
	_ray_front = RayCast3D.new()
	_ray_front.position = Vector3(0.0, 0.72, -2.15)
	_ray_front.target_position = Vector3(0.0, 0.0, -8.5)
	_ray_front.enabled = false
	_ray_front.exclude_parent = true
	add_child(_ray_front)

	_ray_left = RayCast3D.new()
	_ray_left.position = Vector3(-0.85, 0.72, -1.95)
	_ray_left.target_position = Vector3(-2.8, 0.0, -7.2)
	_ray_left.enabled = false
	_ray_left.exclude_parent = true
	add_child(_ray_left)

	_ray_right = RayCast3D.new()
	_ray_right.position = Vector3(0.85, 0.72, -1.95)
	_ray_right.target_position = Vector3(2.8, 0.0, -7.2)
	_ray_right.enabled = false
	_ray_right.exclude_parent = true
	add_child(_ray_right)

	# Bumper contact Area3D for PIT/Ram feedback against PlayerCar
	_hit_area = Area3D.new()
	_hit_area.monitorable = false
	_hit_area.monitoring = false
	var acol := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(2.30, 1.25, 4.45)
	acol.shape = abox
	acol.position = Vector3(0.0, 0.68, 0.0)
	_hit_area.add_child(acol)
	_hit_area.body_entered.connect(_on_hit_body_entered)
	add_child(_hit_area)

	# Grounded shadow
	var smesh := MeshInstance3D.new()
	var splane := PlaneMesh.new()
	splane.size = Vector2(2.20, 4.25)
	smesh.mesh = splane
	smesh.material_override = shared_shadow_mat
	smesh.position = Vector3(0.0, 0.035, 0.0)
	smesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smesh)

	_visual_pivot = Node3D.new()
	add_child(_visual_pivot)
	var roof_y: float = _load_police_visual(model_path)
	_setup_siren_lightbar(roof_y)

	deactivate()


func _find_node_ci(node: Node, target_name: String) -> Node3D:
	if node.name.to_lower() == target_name.to_lower() and node is Node3D:
		return node as Node3D
	for child in node.get_children():
		var found: Node3D = _find_node_ci(child, target_name)
		if found != null:
			return found
	return null


func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out_list)


func _get_rel_xf(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _load_police_visual(model_path: String) -> float:
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: Resource = ResourceLoader.load(model_path)
		if packed is PackedScene:
			var inst: Node3D = (packed as PackedScene).instantiate() as Node3D
			if inst != null:
				_visual_pivot.add_child(inst)
				var fl: Node3D = _find_node_ci(inst, "wheel-front-left")
				var rl: Node3D = _find_node_ci(inst, "wheel-back-left")
				if fl != null and rl != null:
					if _get_rel_xf(fl, inst).origin.z > _get_rel_xf(rl, inst).origin.z:
						inst.rotation.y = PI

				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(inst, meshes)
				var has_b: bool = false
				var merged := AABB()
				var steps: Array[float] = [0.0, 1.0]
				for mi in meshes:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if mi.mesh == null:
						continue
					var lb: AABB = mi.get_aabb()
					var xf: Transform3D = _get_rel_xf(mi, _visual_pivot)
					for cx: float in steps:
						for cy: float in steps:
							for cz: float in steps:
								var c: Vector3 = lb.position + Vector3(lb.size.x * cx, lb.size.y * cy, lb.size.z * cz)
								var p: Vector3 = xf * c
								if not has_b:
									merged = AABB(p, Vector3.ZERO)
									has_b = true
								else:
									merged = merged.expand(p)

				var rsize: Vector3 = merged.size
				var sc: float = 1.45
				if rsize.z > 0.1 and rsize.x > 0.1:
					sc = clampf(minf(3.95 / rsize.z, 1.92 / rsize.x), 0.75, 2.6)
				inst.scale = Vector3(sc, sc, sc)
				var cx_off: float = (merged.position.x + rsize.x * 0.5) * sc
				var cz_off: float = (merged.position.z + rsize.z * 0.5) * sc
				var by_off: float = merged.position.y * sc
				inst.position = Vector3(-cx_off, -by_off - 0.02, -cz_off)
				return clampf(rsize.y * sc, 1.25, 1.85)

	# Clean dark-navy & white Patrol Cruiser fallback
	var navy := StandardMaterial3D.new()
	navy.albedo_color = Color(0.08, 0.12, 0.24)
	navy.roughness = 0.35
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.94, 0.96)
	white.roughness = 0.35

	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.88, 0.64, 4.00)
	body.mesh = bmesh
	body.position = Vector3(0.0, 0.52, 0.0)
	body.material_override = navy
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(body)

	var cabin := MeshInstance3D.new()
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(1.56, 0.48, 1.95)
	cabin.mesh = cmesh
	cabin.position = Vector3(0.0, 1.04, 0.08)
	cabin.material_override = white
	cabin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(cabin)
	return 1.32


func _setup_siren_lightbar(roof_y: float) -> void:
	_light_red_mat = StandardMaterial3D.new()
	_light_red_mat.albedo_color = Color(1.0, 0.12, 0.12)
	_light_red_mat.emission_enabled = true
	_light_red_mat.emission = Color(1.0, 0.10, 0.10)
	_light_red_mat.emission_energy_multiplier = 4.0

	_light_blue_mat = StandardMaterial3D.new()
	_light_blue_mat.albedo_color = Color(0.12, 0.45, 1.0)
	_light_blue_mat.emission_enabled = true
	_light_blue_mat.emission = Color(0.10, 0.52, 1.0)
	_light_blue_mat.emission_energy_multiplier = 0.2

	var bar_y: float = roof_y + 0.08
	var red_box := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(0.54, 0.15, 0.28)
	red_box.mesh = rmesh
	red_box.position = Vector3(-0.30, bar_y, 0.0)
	red_box.material_override = _light_red_mat
	red_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(red_box)

	var blue_box := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.54, 0.15, 0.28)
	blue_box.mesh = bmesh
	blue_box.position = Vector3(0.30, bar_y, 0.0)
	blue_box.material_override = _light_blue_mat
	blue_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(blue_box)


func activate_pursuit(spawn_pos: Vector3, start_yaw: float, stars: int) -> void:
	is_active = true
	is_roadblock_unit = false
	aggression_level = clampi(stars, 1, 3)
	current_speed = 14.0
	_current_yaw = start_yaw
	_stuck_timer = 0.0
	_reverse_timer = 0.0
	_ram_cooldown = 0.0
	_last_check_pos = spawn_pos

	global_position = spawn_pos
	global_rotation = Vector3(0.0, start_yaw, 0.0)
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	_ray_ground.enabled = true
	_ray_front.enabled = true
	_ray_left.enabled = true
	_ray_right.enabled = true
	_hit_area.monitoring = true
	collision_layer = 1


func activate_roadblock(spawn_pos: Vector3, block_yaw: float) -> void:
	is_active = true
	is_roadblock_unit = true
	aggression_level = 3
	current_speed = 0.0
	_current_yaw = block_yaw
	_ram_cooldown = 0.0

	global_position = spawn_pos
	global_rotation = Vector3(0.0, block_yaw, 0.0)
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	_ray_ground.enabled = false
	_ray_front.enabled = false
	_ray_left.enabled = false
	_ray_right.enabled = false
	_hit_area.monitoring = true
	collision_layer = 1


func deactivate() -> void:
	is_active = false
	is_roadblock_unit = false
	visible = false
	_ray_ground.enabled = false
	_ray_front.enabled = false
	_ray_left.enabled = false
	_ray_right.enabled = false
	_hit_area.monitoring = false
	collision_layer = 0
	global_position = Vector3(0.0, -50.0, 0.0)
	process_mode = Node.PROCESS_MODE_DISABLED


func _on_hit_body_entered(body: Node) -> void:
	if not is_active or _ram_cooldown > 0.0:
		return
	if body == player_car and player_car != null:
		_ram_cooldown = 1.6
		var push_dir: Vector3 = (player_car.global_position - global_position)
		push_dir.y = 0.0
		if push_dir.length_squared() > 0.01:
			push_dir = push_dir.normalized()
			var force_mag: float = 2800.0 if not is_roadblock_unit else 3800.0
			player_car.apply_central_impulse(push_dir * force_mag)
		emit_signal("rammed_player", maxf(player_car.speed_kmh, current_speed * 3.6))


func can_see_player() -> bool:
	if not is_active or player_car == null:
		return false
	var diff: Vector3 = player_car.global_position - global_position
	var dist: float = diff.length()
	if dist < 44.0:
		return true
	if dist > 95.0:
		return false
	var fwd: Vector3 = -global_transform.basis.z
	var dir_to_p: Vector3 = diff / dist
	return fwd.dot(dir_to_p) > 0.30


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	_ram_cooldown = maxf(0.0, _ram_cooldown - delta)

	# Alternating Red / Blue Siren Lightbar Flash (7 Hz)
	_siren_timer += delta * 7.0
	var red_on: bool = fmod(_siren_timer + float(unit_index) * 0.35, 1.0) < 0.5
	_light_red_mat.emission_energy_multiplier = 4.2 if red_on else 0.15
	_light_blue_mat.emission_energy_multiplier = 0.15 if red_on else 4.2

	if is_roadblock_unit or player_car == null:
		return

	# --- Anti-Stuck Reverse Logic ---
	if _reverse_timer > 0.0:
		_reverse_timer -= delta
		current_speed = move_toward(current_speed, -8.5, 18.0 * delta)
		_current_yaw += _reverse_steer * 1.6 * delta
	else:
		# Pursuit target prediction & PIT maneuver flank offset
		var to_player: Vector3 = player_car.global_position - global_position
		var dist: float = Vector2(to_player.x, to_player.z).length()

		var lead_time: float = 0.25 if aggression_level == 1 else (0.55 if aggression_level == 2 else 0.80)
		var predicted: Vector3 = player_car.global_position + player_car.linear_velocity * clampf(lead_time * clampf(dist / 35.0, 0.15, 1.0), 0.0, 1.0)

		# Flank slightly left/right when close at Star 2-3 to perform PIT maneuver
		if aggression_level >= 2 and dist < 24.0 and dist > 6.5:
			var side_sign: float = -1.0 if (unit_index % 2 == 0) else 1.0
			predicted += player_car.global_transform.basis.x * (side_sign * 2.2)

		var aim_vec := Vector2(predicted.x - global_position.x, predicted.z - global_position.z)
		var desired_yaw: float = atan2(-aim_vec.x, -aim_vec.y)
		var yaw_err: float = wrapf(desired_yaw - _current_yaw, -PI, PI)

		# Obstacle avoidance steering (ignore PlayerCar so police WILL ram/box player!)
		var avoid_steer: float = 0.0
		var front_blocked: bool = false
		if _ray_front.is_colliding() and _ray_front.get_collider() != player_car:
			front_blocked = true
			avoid_steer += 1.0 if (unit_index % 2 == 0) else -1.0
		if _ray_left.is_colliding() and _ray_left.get_collider() != player_car:
			avoid_steer -= 0.9
		if _ray_right.is_colliding() and _ray_right.get_collider() != player_car:
			avoid_steer += 0.9

		var turn_rate: float = 2.2 + float(aggression_level) * 0.25
		var steer_cmd: float = clampf(yaw_err * 1.9 + avoid_steer * 1.3, -1.0, 1.0)
		_current_yaw += steer_cmd * turn_rate * delta

		# Speed control (scales smoothly with Wanted Stars + rubber-band catchup)
		var base_top: float = 22.0 if aggression_level == 1 else (27.5 if aggression_level == 2 else 32.0)
		var catchup_bonus: float = clampf((dist - 40.0) * 0.12, 0.0, 8.0)
		var corner_factor: float = clampf(1.0 - absf(yaw_err) * 0.45, 0.48, 1.0)
		var target_spd: float = (base_top + catchup_bonus) * corner_factor
		if front_blocked:
			target_spd = minf(target_spd, 7.5)
		elif dist < 5.5 and player_car.speed_kmh < 12.0:
			# Box player in tightly when arresting
			target_spd = 4.0

		var accel: float = 16.0 if target_spd > current_speed else 24.0
		current_speed = move_toward(current_speed, target_spd, accel * delta)

		# Check if stuck against building/container
		_stuck_timer += delta
		if _stuck_timer >= 1.7:
			var moved: float = global_position.distance_to(_last_check_pos)
			_last_check_pos = global_position
			_stuck_timer = 0.0
			if moved < 1.2 and dist > 7.5:
				_reverse_timer = 1.05
				_reverse_steer = 1.0 if _rng.randf() > 0.5 else -1.0

	# Move along heading & snap cleanly to ground / Mountain Touge slope
	var fwd_vec := Vector3(-sin(_current_yaw), 0.0, -cos(_current_yaw))
	var next_pos: Vector3 = global_position + fwd_vec * current_speed * delta
	next_pos.x = clampf(next_pos.x, -450.0, 450.0)
	next_pos.z = clampf(next_pos.z, -450.0, 450.0)

	if _ray_ground.is_colliding():
		var g_y: float = _ray_ground.get_collision_point().y
		next_pos.y = lerpf(global_position.y, g_y + 0.03, clampf(delta * 14.0, 0.0, 1.0))
	else:
		next_pos.y = lerpf(global_position.y, 0.03, clampf(delta * 6.0, 0.0, 1.0))

	global_position = next_pos
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
