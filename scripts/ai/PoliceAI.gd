extends AnimatableBody3D
class_name PoliceAI

signal rammed_player(impact_speed_kmh: float)

const INACTIVE_PARK_POS := Vector3(9000.0, 0.0, 9000.0)

var graph: WaypointGraph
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
var _route_timer: float = 0.0
var _cached_waypoint: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()

var _ray_ground: RayCast3D
var _ray_front: RayCast3D
var _ray_left: RayCast3D
var _ray_right: RayCast3D
var _hit_area: Area3D
var _visual_pivot: Node3D
var _light_red_mat: StandardMaterial3D
var _light_blue_mat: StandardMaterial3D


func setup(wp_graph: WaypointGraph, target_player: CarPhysics, model_path: String, shared_shadow_mat: StandardMaterial3D, idx: int) -> void:
	graph = wp_graph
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
	_ray_ground.position = Vector3(0.0, 2.4, 0.0)
	_ray_ground.target_position = Vector3(0.0, -5.0, 0.0)
	_ray_ground.enabled = false
	_ray_ground.exclude_parent = true
	add_child(_ray_ground)

	# Obstacle avoidance whiskers (Front, Front-Left, Front-Right)
	_ray_front = RayCast3D.new()
	_ray_front.position = Vector3(0.0, 0.72, -2.15)
	_ray_front.target_position = Vector3(0.0, 0.0, -9.0)
	_ray_front.enabled = false
	_ray_front.exclude_parent = true
	add_child(_ray_front)

	_ray_left = RayCast3D.new()
	_ray_left.position = Vector3(-0.85, 0.72, -1.95)
	_ray_left.target_position = Vector3(-3.0, 0.0, -7.5)
	_ray_left.enabled = false
	_ray_left.exclude_parent = true
	add_child(_ray_left)

	_ray_right = RayCast3D.new()
	_ray_right.position = Vector3(0.85, 0.72, -1.95)
	_ray_right.target_position = Vector3(3.0, 0.0, -7.5)
	_ray_right.enabled = false
	_ray_right.exclude_parent = true
	add_child(_ray_right)

	# Bumper contact Area3D for PIT/Ram feedback against PlayerCar
	_hit_area = Area3D.new()
	_hit_area.monitorable = false
	_hit_area.monitoring = false
	var acol := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(2.35, 1.25, 4.50)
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
				if rsize.z > 0.1 and rsize.x > 0.1:
					var sc: float = clampf(minf(3.95 / rsize.z, 1.92 / rsize.x), 0.75, 2.6)
					inst.scale = Vector3(sc, sc, sc)
					var cx_off: float = (merged.position.x + rsize.x * 0.5) * sc
					var cz_off: float = (merged.position.z + rsize.z * 0.5) * sc
					var by_off: float = merged.position.y * sc
					inst.position = Vector3(-cx_off, -by_off - 0.02, -cz_off)
					return clampf(rsize.y * sc, 1.25, 1.85)
				inst.queue_free()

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
	# Unshaded high-visibility lightbar so cruisers stand out clearly in GL Compatibility!
	_light_red_mat = StandardMaterial3D.new()
	_light_red_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light_red_mat.albedo_color = Color(1.0, 0.12, 0.12)

	_light_blue_mat = StandardMaterial3D.new()
	_light_blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light_blue_mat.albedo_color = Color(0.14, 0.54, 1.0)

	var bar_y: float = roof_y + 0.12
	var base_bar := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(1.24, 0.08, 0.32)
	base_bar.mesh = base_mesh
	base_bar.position = Vector3(0.0, bar_y - 0.06, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.08, 0.09, 0.12)
	base_bar.material_override = bmat
	base_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(base_bar)

	var red_box := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(0.58, 0.22, 0.34)
	red_box.mesh = rmesh
	red_box.position = Vector3(-0.32, bar_y + 0.05, 0.0)
	red_box.material_override = _light_red_mat
	red_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(red_box)

	var blue_box := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.58, 0.22, 0.34)
	blue_box.mesh = bmesh
	blue_box.position = Vector3(0.32, bar_y + 0.05, 0.0)
	blue_box.material_override = _light_blue_mat
	blue_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(blue_box)


func activate_pursuit(spawn_pos: Vector3, start_yaw: float, stars: int) -> void:
	is_active = true
	is_roadblock_unit = false
	aggression_level = clampi(stars, 1, 3)
	current_speed = 16.0
	_current_yaw = start_yaw
	_stuck_timer = 0.0
	_reverse_timer = 0.0
	_ram_cooldown = 0.0
	_route_timer = 0.0
	_cached_waypoint = Vector2(spawn_pos.x, spawn_pos.z)

	var safe_pos := Vector3(spawn_pos.x, maxf(spawn_pos.y, 0.05), spawn_pos.z)
	_last_check_pos = safe_pos
	global_position = safe_pos
	global_rotation = Vector3(0.0, start_yaw, 0.0)

	visible = true
	_ray_ground.enabled = true
	_ray_front.enabled = true
	_ray_left.enabled = true
	_ray_right.enabled = true
	_hit_area.monitoring = true
	collision_layer = 1
	set_physics_process(true)


func activate_roadblock(spawn_pos: Vector3, block_yaw: float) -> void:
	is_active = true
	is_roadblock_unit = true
	aggression_level = 3
	current_speed = 0.0
	_current_yaw = block_yaw
	_ram_cooldown = 0.0

	var safe_pos := Vector3(spawn_pos.x, maxf(spawn_pos.y, 0.04), spawn_pos.z)
	global_position = safe_pos
	global_rotation = Vector3(0.0, block_yaw, 0.0)

	visible = true
	_ray_ground.enabled = false
	_ray_front.enabled = false
	_ray_left.enabled = false
	_ray_right.enabled = false
	_hit_area.monitoring = true
	collision_layer = 1
	set_physics_process(true)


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
	global_position = INACTIVE_PARK_POS
	set_physics_process(false)


func _on_hit_body_entered(body: Node) -> void:
	if not is_active or _ram_cooldown > 0.0:
		return
	if body == player_car and player_car != null:
		_ram_cooldown = 3.0
		var push_dir: Vector3 = (player_car.global_position - global_position)
		push_dir.y = 0.0
		if push_dir.length_squared() > 0.01:
			push_dir = push_dir.normalized()
			var force_mag: float = 1550.0 if not is_roadblock_unit else 3200.0
			player_car.apply_central_impulse(push_dir * force_mag)
		emit_signal("rammed_player", maxf(player_car.speed_kmh, current_speed * 3.6))


func can_see_player() -> bool:
	if not is_active or player_car == null:
		return false
	var diff: Vector3 = player_car.global_position - global_position
	var dist: float = diff.length()
	if dist < 58.0:
		return true
	if dist > 118.0:
		return false
	var fwd: Vector3 = -global_transform.basis.z
	var dir_to_p: Vector3 = diff / maxf(dist, 0.01)
	return fwd.dot(dir_to_p) > 0.12


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	_ram_cooldown = maxf(0.0, _ram_cooldown - delta)

	# Alternating Bright Red / Blue Siren Lightbar Flash (7 Hz)
	_siren_timer += delta * 7.0
	var red_on: bool = fmod(_siren_timer + float(unit_index) * 0.35, 1.0) < 0.5
	_light_red_mat.albedo_color = Color(1.0, 0.14, 0.14) if red_on else Color(0.28, 0.04, 0.04)
	_light_blue_mat.albedo_color = Color(0.04, 0.10, 0.28) if red_on else Color(0.18, 0.62, 1.0)

	if is_roadblock_unit or player_car == null:
		return

	var my_xz := Vector2(global_position.x, global_position.z)
	var player_xz := Vector2(player_car.global_position.x, player_car.global_position.z)
	var dist: float = my_xz.distance_to(player_xz)

	# --- Anti-Stuck Reverse Logic ---
	if _reverse_timer > 0.0:
		_reverse_timer -= delta
		current_speed = move_toward(current_speed, -8.5, 20.0 * delta)
		_current_yaw += _reverse_steer * 1.8 * delta
	else:
		# Decide aim target: follow road graph via BFS when far (> 42m), direct intercept when close!
		var aim_xz: Vector2 = player_xz
		if dist > 42.0 and graph != null and player_car.global_position.y < 4.0:
			_route_timer -= delta
			if _route_timer <= 0.0:
				_route_timer = 0.55
				_cached_waypoint = graph.get_pursuit_waypoint(my_xz, player_xz)
			aim_xz = _cached_waypoint
		else:
			var lead_time: float = 0.20 if aggression_level == 1 else (0.45 if aggression_level == 2 else 0.70)
			var pred3: Vector3 = player_car.global_position + player_car.linear_velocity * clampf(lead_time * clampf(dist / 35.0, 0.1, 1.0), 0.0, 0.9)
			# Flank offset at Star 2-3 when moving fast for PIT maneuver
			if aggression_level >= 2 and dist < 24.0 and dist > 7.0 and player_car.speed_kmh > 25.0:
				var side_sign: float = -1.0 if (unit_index % 2 == 0) else 1.0
				pred3 += player_car.global_transform.basis.x * (side_sign * 2.1)
			aim_xz = Vector2(pred3.x, pred3.z)

		# Keep clear of the central roundabout curb island (radius 15m at 0,0)
		if my_xz.length() < 22.0 and aim_xz.length() > 16.0:
			var radial: Vector2 = my_xz.normalized() if my_xz.length_squared() > 0.1 else Vector2(1.0, 0.0)
			var tangent := Vector2(-radial.y, radial.x) # Clockwise around roundabout
			aim_xz = radial * 24.0 + tangent * 18.0

		var aim_vec: Vector2 = aim_xz - my_xz
		var desired_yaw: float = _current_yaw
		if aim_vec.length_squared() > 0.25:
			desired_yaw = atan2(-aim_vec.x, -aim_vec.y)
		var yaw_err: float = wrapf(desired_yaw - _current_yaw, -PI, PI)

		# Obstacle avoidance steering (ignore PlayerCar so police WILL intercept/box player)
		var avoid_steer: float = 0.0
		var front_blocked: bool = false
		if _ray_front.is_colliding() and _ray_front.get_collider() != player_car:
			front_blocked = true
			avoid_steer += 1.15 if (unit_index % 2 == 0) else -1.15
		if _ray_left.is_colliding() and _ray_left.get_collider() != player_car:
			avoid_steer -= 1.0
		if _ray_right.is_colliding() and _ray_right.get_collider() != player_car:
			avoid_steer += 1.0

		var turn_rate: float = 2.4 + float(aggression_level) * 0.25
		var steer_cmd: float = clampf(yaw_err * 2.1 + avoid_steer * 1.35, -1.0, 1.0)
		_current_yaw += steer_cmd * turn_rate * delta

		# Balanced pursuit speed so upgraded cars can genuinely outrun cruisers on highways
		var base_top: float = 21.5 if aggression_level == 1 else (26.0 if aggression_level == 2 else 30.5)
		var catchup_bonus: float = clampf((dist - 48.0) * 0.09, 0.0, 6.0)
		var corner_factor: float = clampf(1.0 - absf(yaw_err) * 0.45, 0.45, 1.0)
		var target_spd: float = (base_top + catchup_bonus) * corner_factor
		var player_mps: float = maxf(player_car.forward_speed, 0.0)

		if player_car.speed_kmh < 16.0 and dist < 16.0:
			# Pull up beside parked player smoothly (stop at ~5.6m so Busted timer completes cleanly)
			if dist < 5.8:
				target_spd = 0.0
			else:
				target_spd = clampf((dist - 5.2) * 1.4, 2.5, 11.0)
		elif dist < 9.5:
			# Match player pace when close instead of gluing/ramming into rear bumper
			var pace_offset: float = 1.2 if (aggression_level >= 2 and _ram_cooldown <= 0.0) else -1.5
			target_spd = clampf(player_mps + pace_offset, 4.0, base_top)
		elif front_blocked:
			target_spd = minf(target_spd, 8.0)

		var accel: float = 16.0 if target_spd > current_speed else 32.0
		current_speed = move_toward(current_speed, target_spd, accel * delta)

		# Anti-stuck check (only when far from player so boxing-in doesn't trigger reverse)
		_stuck_timer += delta
		if _stuck_timer >= 1.6:
			var moved: float = global_position.distance_to(_last_check_pos)
			_last_check_pos = global_position
			_stuck_timer = 0.0
			if moved < 1.3 and dist > 9.0:
				_reverse_timer = 0.95
				_reverse_steer = 1.0 if _rng.randf() > 0.5 else -1.0

	# Move along heading & keep safely ABOVE road surface (never sink underground!)
	var fwd_vec := Vector3(-sin(_current_yaw), 0.0, -cos(_current_yaw))
	var next_pos: Vector3 = global_position + fwd_vec * current_speed * delta
	next_pos.x = clampf(next_pos.x, -450.0, 450.0)
	next_pos.z = clampf(next_pos.z, -450.0, 450.0)

	if _ray_ground.is_colliding():
		var g_y: float = maxf(_ray_ground.get_collision_point().y, 0.0)
		next_pos.y = lerpf(global_position.y, g_y + 0.03, clampf(delta * 14.0, 0.0, 1.0))
	else:
		next_pos.y = lerpf(global_position.y, 0.03, clampf(delta * 8.0, 0.0, 1.0))
	next_pos.y = maxf(next_pos.y, 0.03)

	# Hard minimum 5.35m separation from PlayerCar center so police NEVER overlap or stick onto rear bumper
	var sep_vec := Vector2(next_pos.x - player_xz.x, next_pos.z - player_xz.y)
	var sep_d: float = sep_vec.length()
	if sep_d < 5.35:
		var push_out: Vector2 = (sep_vec / sep_d) if sep_d > 0.05 else Vector2(1.0, 0.0)
		next_pos.x = player_xz.x + push_out.x * 5.35
		next_pos.z = player_xz.y + push_out.y * 5.35
		current_speed = minf(current_speed, maxf(player_car.forward_speed, 0.0))

	global_position = next_pos
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
