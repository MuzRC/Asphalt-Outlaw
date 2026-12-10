extends AnimatableBody3D
class_name TrafficAI

signal hit_by_player(impact_speed_kmh: float, hit_pos: Vector3)
signal horn_requested(world_pos: Vector3)

var graph: WaypointGraph
var player_car: CarPhysics
var rng: RandomNumberGenerator

var is_active: bool = false
var current_edge_idx: int = 0
var edge_progress: float = 0.0
var current_speed: float = 0.0
var cruise_speed: float = 13.0
var _current_yaw: float = 0.0
var _blocked_timer: float = 0.0
var _horn_cooldown: float = 0.0
var _hit_cooldown: float = 0.0
var _wobble_timer: float = 0.0
var _stalled_timer: float = 0.0

var _ray_front: RayCast3D
var _hit_area: Area3D
var _visual_pivot: Node3D
var _shadow_mesh: MeshInstance3D


func setup(wp_graph: WaypointGraph, target_player: CarPhysics, model_path: String, shared_shadow_mat: StandardMaterial3D, fallback_color: Color, seed_offset: int) -> void:
	graph = wp_graph
	player_car = target_player
	rng = RandomNumberGenerator.new()
	rng.seed = 4000 + seed_offset

	sync_to_physics = false
	collision_layer = 1
	collision_mask = 1

	# Simple low-cost box collider
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.85, 1.10, 3.90)
	col.shape = box
	col.position = Vector3(0.0, 0.65, 0.0)
	add_child(col)

	# Forward obstacle sensor (1 raycast per active car)
	_ray_front = RayCast3D.new()
	_ray_front.position = Vector3(0.0, 0.68, -2.05)
	_ray_front.target_position = Vector3(0.0, 0.0, -10.5)
	_ray_front.enabled = false
	_ray_front.exclude_parent = true
	add_child(_ray_front)

	# Lightweight bumper Area3D to detect PlayerCar collisions (triggers Wanted heat)
	_hit_area = Area3D.new()
	_hit_area.monitorable = false
	_hit_area.monitoring = false
	var area_col := CollisionShape3D.new()
	var area_box := BoxShape3D.new()
	area_box.size = Vector3(2.25, 1.25, 4.35)
	area_col.shape = area_box
	area_col.position = Vector3(0.0, 0.68, 0.0)
	_hit_area.add_child(area_col)
	_hit_area.body_entered.connect(_on_hit_area_body_entered)
	add_child(_hit_area)

	# Grounded contact shadow (shares one material across all traffic cars)
	_shadow_mesh = MeshInstance3D.new()
	var splane := PlaneMesh.new()
	splane.size = Vector2(2.15, 4.15)
	_shadow_mesh.mesh = splane
	_shadow_mesh.material_override = shared_shadow_mat
	_shadow_mesh.position = Vector3(0.0, 0.035, 0.0)
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)

	_visual_pivot = Node3D.new()
	add_child(_visual_pivot)
	_load_visual(model_path, fallback_color)

	deactivate()


func _load_visual(model_path: String, fallback_color: Color) -> void:
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: Resource = ResourceLoader.load(model_path)
		if packed is PackedScene:
			var inst: Node3D = (packed as PackedScene).instantiate() as Node3D
			if inst != null:
				_visual_pivot.add_child(inst)
				_fit_kenney_model(inst)
				return
	_build_fallback_car(fallback_color)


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


func _fit_kenney_model(root: Node3D) -> void:
	var fl: Node3D = _find_node_ci(root, "wheel-front-left")
	var rl: Node3D = _find_node_ci(root, "wheel-back-left")
	if fl != null and rl != null:
		var fl_z: float = _get_rel_xf(fl, root).origin.z
		var rl_z: float = _get_rel_xf(rl, root).origin.z
		if fl_z > rl_z:
			root.rotation.y = PI

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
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
	var sc: float = 1.40
	if rsize.z > 0.1 and rsize.x > 0.1:
		sc = clampf(minf(3.75 / rsize.z, 1.85 / rsize.x), 0.75, 2.6)
	root.scale = Vector3(sc, sc, sc)
	var cx_off: float = (merged.position.x + rsize.x * 0.5) * sc
	var cz_off: float = (merged.position.z + rsize.z * 0.5) * sc
	var by_off: float = merged.position.y * sc
	root.position = Vector3(-cx_off, -by_off - 0.02, -cz_off)


func _build_fallback_car(paint_col: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = paint_col
	mat.roughness = 0.45

	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.80, 0.62, 3.85)
	body.mesh = bmesh
	body.position = Vector3(0.0, 0.52, 0.0)
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(body)

	var cab := MeshInstance3D.new()
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(1.50, 0.46, 1.85)
	cab.mesh = cmesh
	cab.position = Vector3(0.0, 1.02, 0.10)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.10, 0.14, 0.20)
	cab.material_override = gmat
	cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(cab)


func spawn_on_edge(edge_idx: int, progress: float) -> void:
	if graph == null or edge_idx < 0 or edge_idx >= graph.edges.size():
		return
	current_edge_idx = edge_idx
	edge_progress = progress
	var ed: Dictionary = graph.edges[current_edge_idx]
	var p0: Vector2 = ed["p0"]
	var dir: Vector2 = ed["dir"]
	var pos2d: Vector2 = p0 + dir * edge_progress
	cruise_speed = float(ed["speed"]) * rng.randf_range(0.84, 1.08)
	current_speed = cruise_speed * 0.75
	_current_yaw = atan2(-dir.x, -dir.y)
	_blocked_timer = 0.0
	_horn_cooldown = 0.0
	_hit_cooldown = 0.0
	_wobble_timer = 0.0
	_stalled_timer = 0.0

	global_position = Vector3(pos2d.x, 0.03, pos2d.y)
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
	_visual_pivot.rotation = Vector3.ZERO

	is_active = true
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	_ray_front.enabled = true
	_hit_area.monitoring = true
	collision_layer = 1


func deactivate() -> void:
	is_active = false
	visible = false
	_ray_front.enabled = false
	_hit_area.monitoring = false
	collision_layer = 0
	global_position = Vector3(0.0, -40.0, 0.0)
	process_mode = Node.PROCESS_MODE_DISABLED


func _on_hit_area_body_entered(body: Node) -> void:
	if not is_active or _hit_cooldown > 0.0:
		return
	if body == player_car and player_car != null:
		var spd: float = player_car.speed_kmh
		if spd > 14.0:
			_hit_cooldown = 2.0
			_wobble_timer = 0.75
			_stalled_timer = 1.4
			current_speed = 0.0
			emit_signal("hit_by_player", spd, global_position)
			emit_signal("horn_requested", global_position)


func _physics_process(delta: float) -> void:
	if not is_active or graph == null:
		return

	_horn_cooldown = maxf(0.0, _horn_cooldown - delta)
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	_stalled_timer = maxf(0.0, _stalled_timer - delta)

	if _wobble_timer > 0.0:
		_wobble_timer = maxf(0.0, _wobble_timer - delta)
		_visual_pivot.rotation.z = sin(_wobble_timer * 26.0) * 0.14 * _wobble_timer
	else:
		_visual_pivot.rotation.z = 0.0

	var ed: Dictionary = graph.edges[current_edge_idx]
	var seg_len: float = float(ed["len"])
	var p0: Vector2 = ed["p0"]
	var dir: Vector2 = ed["dir"]
	var target_speed: float = cruise_speed

	# Pause briefly after being hit by player
	if _stalled_timer > 0.0:
		target_speed = 0.0
	else:
		# Simple virtual urban intersection yield cycle (every 10s, alternate N/S vs E/W)
		var dist_to_end: float = seg_len - edge_progress
		if dist_to_end < 11.0 and dist_to_end > 2.0 and not bool(ed["is_roundabout"]) and cruise_speed < 18.0:
			var cycle_sec: float = fmod(float(Time.get_ticks_msec()) * 0.001, 14.0)
			var is_ns: bool = absf(dir.y) > absf(dir.x)
			var red_light: bool = (is_ns and cycle_sec >= 7.0 and cycle_sec < 12.0) or ((not is_ns) and cycle_sec < 5.0)
			if red_light:
				target_speed = 0.0

		# Forward obstacle raycast check (Player, other Traffic, Police, Roadblocks)
		if _ray_front.is_colliding():
			var hit_pt: Vector3 = _ray_front.get_collision_point()
			var d_hit: float = _ray_front.global_position.distance_to(hit_pt)
			if d_hit < 5.2:
				target_speed = 0.0
				_blocked_timer += delta
				var collider: Object = _ray_front.get_collider()
				if collider == player_car and _blocked_timer > 0.85 and _horn_cooldown <= 0.0:
					_horn_cooldown = 3.2
					emit_signal("horn_requested", global_position)
			elif d_hit < 10.2:
				var factor: float = clampf((d_hit - 5.2) / 5.0, 0.0, 1.0)
				target_speed = minf(target_speed, cruise_speed * factor)
		else:
			_blocked_timer = 0.0

	# Smooth acceleration / braking
	var accel_rate: float = 18.0 if target_speed < current_speed else 7.5
	current_speed = move_toward(current_speed, target_speed, accel_rate * delta)
	edge_progress += current_speed * delta

	# Advance to next connected road edge at intersections
	if edge_progress >= seg_len:
		var overflow: float = edge_progress - seg_len
		current_edge_idx = graph.pick_next_edge(current_edge_idx, rng)
		ed = graph.edges[current_edge_idx]
		seg_len = float(ed["len"])
		p0 = ed["p0"]
		dir = ed["dir"]
		cruise_speed = float(ed["speed"]) * rng.randf_range(0.84, 1.08)
		edge_progress = clampf(overflow, 0.0, seg_len * 0.5)

	var target_pos2d: Vector2 = p0 + dir * edge_progress
	var target_yaw: float = atan2(-dir.x, -dir.y)
	_current_yaw = lerp_angle(_current_yaw, target_yaw, clampf(delta * 7.5, 0.0, 1.0))

	var cur_pos2d := Vector2(global_position.x, global_position.z)
	var smooth_pos2d: Vector2 = cur_pos2d.lerp(target_pos2d, clampf(delta * 10.0, 0.0, 1.0))
	global_position = Vector3(smooth_pos2d.x, 0.03, smooth_pos2d.y)
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
