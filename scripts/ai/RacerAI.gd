extends AnimatableBody3D

# Lightweight AI Race Opponent (Patch 6.27a)
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().
# Strict GDScript 4.6 typing compliant.

const INACTIVE_PARK_POS := Vector3(9000.0, 0.0, 9000.0)

var player_car: CarPhysics
var racer_index: int = 0
var racer_name: String = "RIVAL"
var is_active: bool = false
var launch_locked: bool = false
var difficulty: int = 1 # 0 = Easy, 1 = Medium, 2 = Hard
var finished: bool = false
var finish_time: float = 0.0

var vehicle_id: String = "mitsubishi_galant_1993"
var model_yaw_deg: float = 0.0
var target_length: float = 4.45
var target_width: float = 1.88
var hitbox_height: float = 1.48

var current_speed: float = 0.0
var _current_yaw: float = 0.0
var _waypoints: Array[Vector2] = []
var total_laps: int = 1
var current_lap: int = 0
var wp_index: int = 0
var _race_elapsed: float = 0.0
var _pace_mult: float = 1.0
var _lane_offset: float = 0.0
var _is_drag_race: bool = false

# Phase S1a: Storyline Boss AI Support (Dynamic Vehicle Swap & 400+ km/h Boss Speed Scaling)
var is_boss_racer: bool = false
var boss_top_speed_mps: float = 0.0
var boss_accel_mps2: float = 0.0
var boss_rubberband_mult: float = 1.08

# Patch 6.28b: Spontaneous Highway Cruiser State
var is_roaming_challenger: bool = false
var _roam_highway_z: float = -420.0
var _roam_dir_x: float = 1.0
var _roam_lane_z_off: float = 4.2
var _roam_cruise_speed: float = 28.0

var _stuck_timer: float = 0.0
var _reverse_timer: float = 0.0
var _reverse_steer: float = 1.0
var _last_check_pos: Vector3 = Vector3.ZERO
var _bump_cooldown: float = 0.0
var _wobble_timer: float = 0.0
var _rng := RandomNumberGenerator.new()

var _visual_width: float = 1.88
var _visual_height: float = 1.48
var _visual_length: float = 4.45
var _lights_needed: bool = false
var _accent_color: Color = Color(0.98, 0.42, 0.14)

var _body_col: CollisionShape3D
var _body_box: BoxShape3D
var _ray_ground: RayCast3D
var _ray_front: RayCast3D
var _ray_left: RayCast3D
var _ray_right: RayCast3D
var _hit_area: Area3D
var _hit_col: CollisionShape3D
var _hit_box: BoxShape3D
var _shadow_mesh: MeshInstance3D
var _visual_pivot: Node3D
var _model_holder: Node3D
var _accent_mat: StandardMaterial3D
var _under_mat: StandardMaterial3D
var _under_mesh: MeshInstance3D
var _accent_bar: MeshInstance3D
var _head_light_root: Node3D
var _head_light_mat: StandardMaterial3D
var _tail_light_root: Node3D
var _brake_light_mat: StandardMaterial3D


func setup(
	target_player: CarPhysics,
	vehicle_spec: Dictionary,
	shared_shadow_mat: StandardMaterial3D,
	idx: int,
	accent_col: Color,
	shared_packed_scene: PackedScene = null
) -> void:
	player_car = target_player
	racer_index = idx
	racer_name = "RIVAL %d" % (idx + 1)
	_accent_color = accent_col
	_rng.seed = 62700 + idx * 31

	vehicle_id = str(vehicle_spec.get("id", "mitsubishi_galant_1993"))
	model_yaw_deg = float(vehicle_spec.get("model_yaw_deg", 0.0))
	target_length = clampf(float(vehicle_spec.get("target_length", 4.45)), 3.6, 5.6)
	target_width = clampf(float(vehicle_spec.get("target_width", 1.88)), 1.5, 2.3)
	hitbox_height = clampf(float(vehicle_spec.get("hitbox_height", 1.52)), 1.15, 2.15)
	var model_path: String = str(vehicle_spec.get("custom_model_path", vehicle_spec.get("model_path", "")))

	sync_to_physics = false
	collision_layer = 1
	collision_mask = 1

	_body_col = CollisionShape3D.new()
	_body_box = BoxShape3D.new()
	_body_box.size = Vector3(target_width, hitbox_height, target_length)
	_body_col.shape = _body_box
	_body_col.position = Vector3(0.0, hitbox_height * 0.5 + 0.04, 0.0)
	add_child(_body_col)

	_ray_ground = RayCast3D.new()
	_ray_ground.position = Vector3(0.0, 2.6, 0.0)
	_ray_ground.target_position = Vector3(0.0, -5.6, 0.0)
	_ray_ground.enabled = false
	_ray_ground.exclude_parent = true
	add_child(_ray_ground)

	_ray_front = RayCast3D.new()
	_ray_front.position = Vector3(0.0, 0.72, -(target_length * 0.5 + 0.18))
	_ray_front.target_position = Vector3(0.0, 0.0, -11.0)
	_ray_front.enabled = false
	_ray_front.exclude_parent = true
	add_child(_ray_front)

	_ray_left = RayCast3D.new()
	_ray_left.position = Vector3(-(target_width * 0.45), 0.72, -(target_length * 0.45))
	_ray_left.target_position = Vector3(-3.2, 0.0, -8.5)
	_ray_left.enabled = false
	_ray_left.exclude_parent = true
	add_child(_ray_left)

	_ray_right = RayCast3D.new()
	_ray_right.position = Vector3(target_width * 0.45, 0.72, -(target_length * 0.45))
	_ray_right.target_position = Vector3(3.2, 0.0, -8.5)
	_ray_right.enabled = false
	_ray_right.exclude_parent = true
	add_child(_ray_right)

	_hit_area = Area3D.new()
	_hit_area.monitorable = false
	_hit_area.monitoring = false
	_hit_col = CollisionShape3D.new()
	_hit_box = BoxShape3D.new()
	_hit_box.size = Vector3(target_width + 0.36, hitbox_height + 0.16, target_length + 0.42)
	_hit_col.shape = _hit_box
	_hit_col.position = Vector3(0.0, hitbox_height * 0.5 + 0.06, 0.0)
	_hit_area.add_child(_hit_col)
	_hit_area.body_entered.connect(_on_hit_body_entered)
	add_child(_hit_area)

	_shadow_mesh = MeshInstance3D.new()
	var splane := PlaneMesh.new()
	splane.size = Vector2(target_width * 1.14, target_length * 1.06)
	_shadow_mesh.mesh = splane
	_shadow_mesh.material_override = shared_shadow_mat
	_shadow_mesh.position = Vector3(0.0, 0.035, 0.0)
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)

	_visual_pivot = Node3D.new()
	add_child(_visual_pivot)

	_model_holder = Node3D.new()
	_model_holder.name = "ModelHolder"
	_visual_pivot.add_child(_model_holder)

	_load_racer_visual(model_path, shared_packed_scene)
	_apply_fitted_dimensions()
	_build_racer_accents_and_lights()

	if not GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.connect(_apply_settings)
	_apply_settings(GameConfig.settings)

	deactivate()


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.disconnect(_apply_settings)


func _apply_settings(cfg: Dictionary) -> void:
	var w_mode: int = int(cfg.get("weather_mode", GameConfig.WeatherMode.PETANG))
	_lights_needed = GameConfig.should_headlights_be_on(w_mode)
	if _head_light_root != null:
		_head_light_root.visible = _lights_needed
	if _head_light_mat != null:
		var energy: float = 4.2 if (w_mode == GameConfig.WeatherMode.TENGAH_MALAM or w_mode == GameConfig.WeatherMode.KABUS_TEBAL) else 3.2
		_head_light_mat.emission_energy_multiplier = energy if _lights_needed else 0.0


func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out_list)


func _get_rel_xf(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _load_racer_visual(model_path: String, shared_packed_scene: PackedScene) -> void:
	var packed_scene: PackedScene = shared_packed_scene
	if packed_scene == null and model_path != "" and ResourceLoader.exists(model_path):
		var loaded_res: Resource = ResourceLoader.load(model_path)
		if loaded_res is PackedScene:
			packed_scene = loaded_res as PackedScene

	if packed_scene != null:
		var inst: Node3D = packed_scene.instantiate() as Node3D
		if inst != null:
			_model_holder.add_child(inst)
			_fit_custom_racer_model(inst)
			return

	_build_fallback_racer()


func _fit_custom_racer_model(root: Node3D) -> void:
	root.position = Vector3.ZERO
	root.rotation = Vector3.ZERO
	root.scale = Vector3.ONE

	if absf(model_yaw_deg) > 0.1:
		root.rotation.y = deg_to_rad(model_yaw_deg)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	var has_bounds: bool = false
	var merged := AABB()
	var steps: Array[float] = [0.0, 1.0]

	for mi: MeshInstance3D in meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh == null:
			continue
		var lb: AABB = mi.get_aabb()
		if lb.size.length_squared() < 0.0001:
			continue
		var xf: Transform3D = _get_rel_xf(mi, _visual_pivot)
		for cx: float in steps:
			for cy: float in steps:
				for cz: float in steps:
					var corner: Vector3 = lb.position + Vector3(lb.size.x * cx, lb.size.y * cy, lb.size.z * cz)
					var pt: Vector3 = xf * corner
					if not has_bounds:
						merged = AABB(pt, Vector3.ZERO)
						has_bounds = true
					else:
						merged = merged.expand(pt)

	var raw_dims: Vector3 = merged.size
	var sc: float = 1.0
	if raw_dims.z > 0.001 and raw_dims.x > 0.001:
		var scale_len: float = target_length / raw_dims.z
		var scale_wid: float = target_width / raw_dims.x
		sc = clampf(minf(scale_len, scale_wid), 0.004, 150.0)

	root.scale = Vector3(sc, sc, sc)
	var cx_off: float = (merged.position.x + raw_dims.x * 0.5) * sc
	var cz_off: float = (merged.position.z + raw_dims.z * 0.5) * sc
	var by_off: float = merged.position.y * sc
	root.position = Vector3(-cx_off, -by_off - 0.02, -cz_off)

	_visual_width = clampf(raw_dims.x * sc, target_width * 0.85, target_width * 1.08) if has_bounds else target_width
	_visual_height = clampf(raw_dims.y * sc, 1.25, 2.05) if has_bounds else hitbox_height
	_visual_length = clampf(raw_dims.z * sc, target_length * 0.85, target_length * 1.08) if has_bounds else target_length


func _build_fallback_racer() -> void:
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = _accent_color
	bmat.roughness = 0.35

	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(target_width * 0.96, 0.64, target_length * 0.96)
	body.mesh = bmesh
	body.position = Vector3(0.0, 0.52, 0.0)
	body.material_override = bmat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model_holder.add_child(body)

	var cabin := MeshInstance3D.new()
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(target_width * 0.80, 0.46, target_length * 0.46)
	cabin.mesh = cmesh
	cabin.position = Vector3(0.0, 1.02, 0.08)
	cabin.material_override = bmat
	cabin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model_holder.add_child(cabin)

	_visual_width = target_width
	_visual_height = 1.40
	_visual_length = target_length


func _apply_fitted_dimensions() -> void:
	var col_w: float = clampf(_visual_width, 1.55, 2.35)
	var col_h: float = clampf(hitbox_height, 1.15, 2.15)
	var col_l: float = clampf(_visual_length, 3.80, 7.60)

	_body_box.size = Vector3(col_w, col_h, col_l)
	_body_col.position = Vector3(0.0, col_h * 0.5 + 0.04, 0.0)

	_hit_box.size = Vector3(col_w + 0.36, col_h + 0.16, col_l + 0.42)
	_hit_col.position = Vector3(0.0, col_h * 0.5 + 0.06, 0.0)

	_ray_front.position = Vector3(0.0, clampf(col_h * 0.48, 0.65, 0.95), -(col_l * 0.5 + 0.18))
	_ray_left.position = Vector3(-(col_w * 0.45), clampf(col_h * 0.48, 0.65, 0.95), -(col_l * 0.45))
	_ray_right.position = Vector3(col_w * 0.45, clampf(col_h * 0.48, 0.65, 0.95), -(col_l * 0.45))

	if _shadow_mesh != null:
		var splane := PlaneMesh.new()
		splane.size = Vector2(col_w * 1.14, col_l * 1.06)
		_shadow_mesh.mesh = splane


func _build_racer_accents_and_lights() -> void:
	# Glowing neon underglow & roof racer beacon strip so rivals & Bosses stand out in night/rain races
	_accent_mat = StandardMaterial3D.new()
	_accent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_accent_mat.albedo_color = _accent_color

	_accent_bar = MeshInstance3D.new()
	var abox := BoxMesh.new()
	abox.size = Vector3(_visual_width * 0.72, 0.10, 0.24)
	_accent_bar.mesh = abox
	_accent_bar.position = Vector3(0.0, _visual_height + 0.14, 0.05)
	_accent_bar.material_override = _accent_mat
	_accent_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(_accent_bar)

	_under_mat = StandardMaterial3D.new()
	_under_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_under_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_under_mat.albedo_color = Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.42)
	_under_mesh = MeshInstance3D.new()
	var uplane := PlaneMesh.new()
	uplane.size = Vector2(_visual_width * 1.18, _visual_length * 0.96)
	_under_mesh.mesh = uplane
	_under_mesh.position = Vector3(0.0, 0.055, 0.0)
	_under_mesh.material_override = _under_mat
	_under_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(_under_mesh)

	var lamp_x: float = _visual_width * 0.34
	var lamp_y: float = clampf(_visual_height * 0.42, 0.54, 0.88)
	var front_z: float = -(_visual_length * 0.5 + 0.02)
	var rear_z: float = _visual_length * 0.5 + 0.02
	var sides: Array[float] = [-1.0, 1.0]

	_head_light_root = Node3D.new()
	_visual_pivot.add_child(_head_light_root)
	_head_light_mat = StandardMaterial3D.new()
	_head_light_mat.albedo_color = Color(1.0, 0.96, 0.88)
	_head_light_mat.emission_enabled = true
	_head_light_mat.emission = Color(1.0, 0.96, 0.84)
	_head_light_mat.emission_energy_multiplier = 0.0

	for side: float in sides:
		var hl := MeshInstance3D.new()
		var hbox := BoxMesh.new()
		hbox.size = Vector3(_visual_width * 0.19, 0.11, 0.05)
		hl.mesh = hbox
		hl.position = Vector3(side * lamp_x, lamp_y, front_z)
		hl.material_override = _head_light_mat
		hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_head_light_root.add_child(hl)

	_tail_light_root = Node3D.new()
	_visual_pivot.add_child(_tail_light_root)
	_brake_light_mat = StandardMaterial3D.new()
	_brake_light_mat.albedo_color = Color(0.75, 0.06, 0.06)
	_brake_light_mat.emission_enabled = true
	_brake_light_mat.emission = Color(1.0, 0.10, 0.06)
	_brake_light_mat.emission_energy_multiplier = 0.35

	for side: float in sides:
		var tl := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(_visual_width * 0.20, 0.10, 0.05)
		tl.mesh = tbox
		tl.position = Vector3(side * lamp_x, lamp_y, rear_z)
		tl.material_override = _brake_light_mat
		tl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tail_light_root.add_child(tl)


func _refresh_accents_and_lights_geometry() -> void:
	if _accent_mat != null:
		_accent_mat.albedo_color = _accent_color
	if _under_mat != null:
		_under_mat.albedo_color = Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.46 if is_boss_racer else 0.42)
	if _accent_bar != null:
		var abox := BoxMesh.new()
		abox.size = Vector3(_visual_width * 0.72, 0.10, 0.24)
		_accent_bar.mesh = abox
		_accent_bar.position = Vector3(0.0, _visual_height + 0.14, 0.05)
	if _under_mesh != null:
		var uplane := PlaneMesh.new()
		uplane.size = Vector2(_visual_width * 1.18, _visual_length * 0.96)
		_under_mesh.mesh = uplane

	var lamp_x: float = _visual_width * 0.34
	var lamp_y: float = clampf(_visual_height * 0.42, 0.54, 0.88)
	var front_z: float = -(_visual_length * 0.5 + 0.02)
	var rear_z: float = _visual_length * 0.5 + 0.02
	var sides: Array[float] = [-1.0, 1.0]

	if _head_light_root != null:
		var h_children: Array[Node] = _head_light_root.get_children()
		for i: int in range(mini(h_children.size(), 2)):
			var hl: MeshInstance3D = h_children[i] as MeshInstance3D
			if hl != null:
				var hbox := BoxMesh.new()
				hbox.size = Vector3(_visual_width * 0.19, 0.11, 0.05)
				hl.mesh = hbox
				hl.position = Vector3(sides[i] * lamp_x, lamp_y, front_z)

	if _tail_light_root != null:
		var t_children: Array[Node] = _tail_light_root.get_children()
		for i: int in range(mini(t_children.size(), 2)):
			var tl: MeshInstance3D = t_children[i] as MeshInstance3D
			if tl != null:
				var tbox := BoxMesh.new()
				tbox.size = Vector3(_visual_width * 0.20, 0.10, 0.05)
				tl.mesh = tbox
				tl.position = Vector3(sides[i] * lamp_x, lamp_y, rear_z)


func reconfigure_vehicle(
	vehicle_spec: Dictionary,
	accent_col: Color,
	display_name: String = "",
	shared_packed_scene: PackedScene = null
) -> void:
	var new_id: String = str(vehicle_spec.get("id", "mitsubishi_galant_1993"))
	_accent_color = accent_col
	if display_name != "":
		racer_name = display_name

	if new_id == vehicle_id and _model_holder != null and _model_holder.get_child_count() > 0:
		_refresh_accents_and_lights_geometry()
		return

	vehicle_id = new_id
	model_yaw_deg = float(vehicle_spec.get("model_yaw_deg", 0.0))
	target_length = clampf(float(vehicle_spec.get("target_length", 4.45)), 3.6, 7.6)
	target_width = clampf(float(vehicle_spec.get("target_width", 1.88)), 1.5, 2.5)
	hitbox_height = clampf(float(vehicle_spec.get("hitbox_height", 1.52)), 1.15, 3.0)
	var model_path: String = str(vehicle_spec.get("custom_model_path", vehicle_spec.get("model_path", "")))

	if _model_holder != null:
		for child: Node in _model_holder.get_children():
			_model_holder.remove_child(child)
			child.queue_free()

	_load_racer_visual(model_path, shared_packed_scene)
	_apply_fitted_dimensions()
	_refresh_accents_and_lights_geometry()


func activate_for_boss_race(
	spawn_pos: Vector3,
	start_yaw: float,
	waypoints: Array[Vector2],
	laps: int,
	top_speed_kmh: float,
	accel_mps2: float,
	lane_off: float = -3.8,
	is_drag: bool = false,
	boss_display_name: String = ""
) -> void:
	activate_for_race(spawn_pos, start_yaw, waypoints, laps, 2, lane_off, is_drag)
	is_boss_racer = true
	_pace_mult = 1.0
	boss_top_speed_mps = clampf(top_speed_kmh / 3.6, 36.0, 145.0)
	boss_accel_mps2 = clampf(accel_mps2, 12.0, 52.0)
	if boss_display_name != "":
		racer_name = boss_display_name
	_refresh_accents_and_lights_geometry()


func activate_for_race(
	spawn_pos: Vector3,
	start_yaw: float,
	waypoints: Array[Vector2],
	laps: int,
	diff_level: int,
	lane_off: float,
	is_drag: bool
) -> void:
	_waypoints.clear()
	for pt: Vector2 in waypoints:
		_waypoints.append(pt)
	total_laps = maxi(laps, 1)
	current_lap = 0
	wp_index = 0
	difficulty = clampi(diff_level, 0, 2)
	_lane_offset = lane_off
	_is_drag_race = is_drag
	finished = false
	finish_time = 0.0
	_race_elapsed = 0.0
	launch_locked = true
	current_speed = 0.0
	_current_yaw = start_yaw
	_stuck_timer = 0.0
	_reverse_timer = 0.0
	_bump_cooldown = 0.0
	_wobble_timer = 0.0

	# Natural pack spread: Rival 0 is the fastest ace, Rival 1 & 2 trail slightly
	if racer_index == 0:
		_pace_mult = 1.03
	elif racer_index == 1:
		_pace_mult = 0.96
	else:
		_pace_mult = 0.91

	var safe_pos := Vector3(spawn_pos.x, maxf(spawn_pos.y, 0.04), spawn_pos.z)
	_last_check_pos = safe_pos
	global_position = safe_pos
	global_rotation = Vector3(0.0, start_yaw, 0.0)
	if _visual_pivot != null:
		_visual_pivot.rotation = Vector3.ZERO

	is_boss_racer = false
	boss_top_speed_mps = 0.0
	boss_accel_mps2 = 0.0
	is_roaming_challenger = false
	is_active = true
	visible = true
	_ray_ground.enabled = true
	_ray_front.enabled = not _is_drag_race
	_ray_left.enabled = not _is_drag_race
	_ray_right.enabled = not _is_drag_race
	_hit_area.monitoring = true
	collision_layer = 1
	set_physics_process(true)
	set_process(false)


func activate_highway_roam(
	spawn_pos: Vector3,
	dir_x: float,
	highway_z: float,
	lane_z_off: float,
	diff_level: int
) -> void:
	_waypoints.clear()
	total_laps = 1
	current_lap = 0
	wp_index = 0
	difficulty = clampi(diff_level, 0, 2)
	_is_drag_race = false
	finished = false
	finish_time = 0.0
	_race_elapsed = 0.0
	launch_locked = false
	is_boss_racer = false
	boss_top_speed_mps = 0.0
	boss_accel_mps2 = 0.0
	is_roaming_challenger = true

	_roam_dir_x = 1.0 if dir_x >= 0.0 else -1.0
	_roam_highway_z = highway_z
	_roam_lane_z_off = lane_z_off
	_roam_cruise_speed = 24.0 if difficulty == 0 else (28.0 if difficulty == 1 else 32.0)
	_pace_mult = 1.03

	_current_yaw = atan2(-_roam_dir_x, 0.0)
	current_speed = _roam_cruise_speed * 0.85
	_stuck_timer = 0.0
	_reverse_timer = 0.0
	_bump_cooldown = 0.0
	_wobble_timer = 0.0

	var safe_pos := Vector3(spawn_pos.x, maxf(spawn_pos.y, 0.05), spawn_pos.z)
	_last_check_pos = safe_pos
	global_position = safe_pos
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
	if _visual_pivot != null:
		_visual_pivot.rotation = Vector3.ZERO

	is_active = true
	visible = true
	_ray_ground.enabled = true
	_ray_front.enabled = true
	_ray_left.enabled = true
	_ray_right.enabled = true
	_hit_area.monitoring = true
	collision_layer = 1
	set_physics_process(true)
	set_process(false)


func promote_roam_to_race(waypoints: Array[Vector2], diff_level: int) -> void:
	_waypoints.clear()
	for pt: Vector2 in waypoints:
		_waypoints.append(pt)
	is_roaming_challenger = false
	launch_locked = false
	finished = false
	finish_time = 0.0
	_race_elapsed = 0.0
	total_laps = 1
	current_lap = 0
	wp_index = 0
	difficulty = clampi(diff_level, 0, 2)
	_is_drag_race = false
	_pace_mult = 1.02
	_lane_offset = -3.8 if _roam_dir_x > 0.0 else 3.8
	current_speed = maxf(current_speed, 26.0)
	_stuck_timer = 0.0
	_reverse_timer = 0.0


func set_launch_locked(locked: bool) -> void:
	launch_locked = locked
	if locked:
		current_speed = 0.0


func deactivate() -> void:
	is_active = false
	is_boss_racer = false
	boss_top_speed_mps = 0.0
	boss_accel_mps2 = 0.0
	is_roaming_challenger = false
	launch_locked = false
	finished = false
	visible = false
	_ray_ground.enabled = false
	_ray_front.enabled = false
	_ray_left.enabled = false
	_ray_right.enabled = false
	_hit_area.monitoring = false
	collision_layer = 0
	global_position = INACTIVE_PARK_POS
	set_physics_process(false)
	set_process(false)


func get_race_progress() -> float:
	var wp_cnt: int = maxi(_waypoints.size(), 1)
	if finished:
		return float(total_laps * wp_cnt + 2) * 10000.0 - finish_time
	var cur_wp: Vector2 = _waypoints[clampi(wp_index, 0, wp_cnt - 1)]
	var my_xz := Vector2(global_position.x, global_position.z)
	var dist_rem: float = my_xz.distance_to(cur_wp)
	var completed_nodes: int = current_lap * wp_cnt + wp_index
	return float(completed_nodes) * 10000.0 - dist_rem


func _on_hit_body_entered(body: Node) -> void:
	if not is_active or _bump_cooldown > 0.0:
		return
	if body == player_car and player_car != null:
		_bump_cooldown = 1.2
		_wobble_timer = 0.55
		var push_dir: Vector3 = player_car.global_position - global_position
		push_dir.y = 0.0
		if push_dir.length_squared() > 0.01:
			push_dir = push_dir.normalized()
			player_car.apply_central_impulse(push_dir * 950.0)


func _get_base_top_speed() -> float:
	if is_boss_racer and boss_top_speed_mps > 1.0:
		return boss_top_speed_mps
	if difficulty == 0:
		return 34.5 * _pace_mult # ~124 km/h (Amateur / Easy)
	if difficulty == 1:
		return 46.5 * _pace_mult # ~167 km/h (Pro / Medium)
	return 59.5 * _pace_mult     # ~214 km/h (Outlaw / Hard)


func _get_base_accel() -> float:
	if is_boss_racer and boss_accel_mps2 > 1.0:
		return boss_accel_mps2
	if difficulty == 0:
		return 11.2 * _pace_mult
	if difficulty == 1:
		return 15.8 * _pace_mult
	return 21.8 * _pace_mult


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	_bump_cooldown = maxf(0.0, _bump_cooldown - delta)

	if _wobble_timer > 0.0:
		_wobble_timer = maxf(0.0, _wobble_timer - delta)
		_visual_pivot.rotation.z = sin(_wobble_timer * 24.0) * 0.10 * _wobble_timer
	else:
		_visual_pivot.rotation.z = 0.0

	if launch_locked:
		current_speed = 0.0
		if _brake_light_mat != null:
			_brake_light_mat.emission_energy_multiplier = 2.8
		return

	if is_roaming_challenger:
		_process_highway_roam(delta)
		return

	_race_elapsed += delta

	if finished or _waypoints.is_empty():
		current_speed = move_toward(current_speed, 0.0, 18.0 * delta)
		var slow_fwd := Vector3(-sin(_current_yaw), 0.0, -cos(_current_yaw))
		global_position += slow_fwd * current_speed * delta
		if _brake_light_mat != null:
			_brake_light_mat.emission_energy_multiplier = 3.0
		return

	var my_xz := Vector2(global_position.x, global_position.z)
	var cur_wp: Vector2 = _waypoints[wp_index]
	var reach_radius: float = 16.0 if not _is_drag_race else 14.0

	if my_xz.distance_to(cur_wp) < reach_radius:
		wp_index += 1
		if wp_index >= _waypoints.size():
			current_lap += 1
			if current_lap >= total_laps:
				finished = true
				finish_time = _race_elapsed
				return
			wp_index = 0
		cur_wp = _waypoints[wp_index]

	var prev_speed: float = current_speed

	if _reverse_timer > 0.0:
		_reverse_timer -= delta
		current_speed = move_toward(current_speed, -8.5, 22.0 * delta)
		_current_yaw += _reverse_steer * 1.9 * delta
	else:
		# Apply subtle lane offset so multi-car pack looks realistic without stacking
		var aim_xz: Vector2 = cur_wp
		var to_wp_raw: Vector2 = cur_wp - my_xz
		var dist_wp: float = to_wp_raw.length()
		if _is_drag_race:
			aim_xz = Vector2(cur_wp.x, cur_wp.y + _lane_offset)
		elif dist_wp > 18.0:
			var seg_dir: Vector2 = to_wp_raw / maxf(dist_wp, 0.01)
			var perp := Vector2(-seg_dir.y, seg_dir.x)
			aim_xz = cur_wp + perp * _lane_offset

		var aim_vec: Vector2 = aim_xz - my_xz
		var desired_yaw: float = _current_yaw
		if aim_vec.length_squared() > 0.25:
			desired_yaw = atan2(-aim_vec.x, -aim_vec.y)
		var yaw_err: float = wrapf(desired_yaw - _current_yaw, -PI, PI)

		# Obstacle avoidance whiskers (skip PlayerCar on straights so side-by-side battles stay tight)
		var avoid_steer: float = 0.0
		var front_blocked: bool = false
		if not _is_drag_race:
			if _ray_front.is_colliding() and _ray_front.get_collider() != player_car:
				front_blocked = true
				avoid_steer += 1.25 if (racer_index % 2 == 0) else -1.25
			if _ray_left.is_colliding() and _ray_left.get_collider() != player_car:
				avoid_steer -= 1.05
			if _ray_right.is_colliding() and _ray_right.get_collider() != player_car:
				avoid_steer += 1.05

		var turn_rate: float = (3.65 if is_boss_racer else (2.6 + float(difficulty) * 0.35))
		var steer_cmd: float = clampf(yaw_err * 2.35 + avoid_steer * 1.35, -1.0, 1.0)
		_current_yaw += steer_cmd * turn_rate * delta

		# Look-ahead corner braking scaled for Touge hairpins & 400+ km/h Boss runs
		var corner_factor: float = clampf(1.0 - absf(yaw_err) * 0.56, 0.36, 1.0)
		var look_dist: float = clampf(current_speed * 1.45, 58.0, 145.0) if is_boss_racer else 58.0
		var next_idx: int = wp_index + 1
		if next_idx >= _waypoints.size() and current_lap + 1 < total_laps:
			next_idx = 0
		if not _is_drag_race and next_idx < _waypoints.size() and dist_wp < look_dist:
			var next_wp: Vector2 = _waypoints[next_idx]
			var v1: Vector2 = (cur_wp - my_xz).normalized()
			var v2: Vector2 = (next_wp - cur_wp).normalized()
			var turn_dot: float = clampf(v1.dot(v2), -1.0, 1.0)
			if turn_dot < 0.65:
				var min_c: float = 0.42 if difficulty == 0 else (0.50 if difficulty == 1 else (0.54 if is_boss_racer else 0.58))
				var brake_t: float = clampf(1.0 - (dist_wp / look_dist), 0.0, 1.0)
				corner_factor = minf(corner_factor, lerpf(1.0, min_c, brake_t * (0.65 - turn_dot) * 1.15))

		var top_spd: float = _get_base_top_speed()
		# Rain slightly reduces AI grip/speed too so weather feels fair
		var w_grip: float = GameConfig.get_weather_grip_multiplier(GameConfig.get_weather_mode())
		top_spd *= lerpf(0.90, 1.0, clampf((w_grip - 0.70) / 0.30, 0.0, 1.0))

		# Gentle bounded competitiveness on Medium/Hard when trailing far behind
		if not _is_drag_race and player_car != null and difficulty >= 1:
			var p_dist_gap: float = my_xz.distance_to(Vector2(player_car.global_position.x, player_car.global_position.z))
			if p_dist_gap > 95.0:
				var my_fwd := Vector2(-sin(_current_yaw), -cos(_current_yaw))
				var to_p := Vector2(player_car.global_position.x - my_xz.x, player_car.global_position.z - my_xz.y).normalized()
				if my_fwd.dot(to_p) > 0.35:
					top_spd *= 1.06 if difficulty == 1 else 1.08

		var target_spd: float = top_spd * corner_factor
		if front_blocked:
			target_spd = minf(target_spd, 11.0)

		var brake_rate: float = 48.0 if is_boss_racer else 34.0
		var accel_rate: float = _get_base_accel() if target_spd > current_speed else brake_rate
		current_speed = move_toward(current_speed, target_spd, accel_rate * delta)

		# Anti-stuck recovery
		_stuck_timer += delta
		if _stuck_timer >= 1.8:
			var moved: float = global_position.distance_to(_last_check_pos)
			_last_check_pos = global_position
			_stuck_timer = 0.0
			if moved < 1.5 and not _is_drag_race:
				_reverse_timer = 0.85
				_reverse_steer = 1.0 if _rng.randf() > 0.5 else -1.0

	if _brake_light_mat != null:
		var braking_now: bool = (current_speed < prev_speed - 0.20)
		if braking_now:
			_brake_light_mat.emission_energy_multiplier = 3.2
		elif _lights_needed:
			_brake_light_mat.emission_energy_multiplier = 1.25
		else:
			_brake_light_mat.emission_energy_multiplier = 0.25

	var fwd_vec := Vector3(-sin(_current_yaw), 0.0, -cos(_current_yaw))
	var next_pos: Vector3 = global_position + fwd_vec * current_speed * delta
	next_pos.x = clampf(next_pos.x, WorldMapData.DRIVE_MIN_X, WorldMapData.DRIVE_MAX_X)
	next_pos.z = clampf(next_pos.z, WorldMapData.DRIVE_MIN_Z, WorldMapData.DRIVE_MAX_Z)

	if _ray_ground.is_colliding():
		var g_y: float = maxf(_ray_ground.get_collision_point().y, 0.0)
		next_pos.y = lerpf(global_position.y, g_y + 0.03, clampf(delta * 16.0, 0.0, 1.0))
	else:
		next_pos.y = lerpf(global_position.y, 0.03, clampf(delta * 8.0, 0.0, 1.0))
	next_pos.y = maxf(next_pos.y, 0.03)

	# Keep gentle non-overlapping separation from PlayerCar
	if player_car != null:
		var p_xz := Vector2(player_car.global_position.x, player_car.global_position.z)
		var sep := Vector2(next_pos.x - p_xz.x, next_pos.z - p_xz.y)
		var sep_d: float = sep.length()
		if sep_d < 3.6 and absf(next_pos.y - player_car.global_position.y) < 2.2:
			var push_out: Vector2 = (sep / sep_d) if sep_d > 0.05 else Vector2(1.0, 0.0)
			next_pos.x = p_xz.x + push_out.x * 3.6
			next_pos.z = p_xz.y + push_out.y * 3.6

	global_position = next_pos
	global_rotation = Vector3(0.0, _current_yaw, 0.0)


func _process_highway_roam(delta: float) -> void:
	var my_xz := Vector2(global_position.x, global_position.z)
	if _roam_dir_x > 0.0 and my_xz.x > 4260.0:
		_roam_dir_x = -1.0
		_roam_lane_z_off = -absf(_roam_lane_z_off)
	elif _roam_dir_x < 0.0 and my_xz.x < -3260.0:
		_roam_dir_x = 1.0
		_roam_lane_z_off = absf(_roam_lane_z_off)

	var prev_speed: float = current_speed
	if _reverse_timer > 0.0:
		_reverse_timer -= delta
		current_speed = move_toward(current_speed, -8.0, 20.0 * delta)
		_current_yaw += _reverse_steer * 1.8 * delta
	else:
		var aim_xz := Vector2(my_xz.x + _roam_dir_x * 58.0, _roam_highway_z + _roam_lane_z_off)
		var aim_vec: Vector2 = aim_xz - my_xz
		var desired_yaw: float = _current_yaw
		if aim_vec.length_squared() > 0.25:
			desired_yaw = atan2(-aim_vec.x, -aim_vec.y)
		var yaw_err: float = wrapf(desired_yaw - _current_yaw, -PI, PI)

		var avoid_steer: float = 0.0
		var front_blocked: bool = false
		if _ray_front.is_colliding() and _ray_front.get_collider() != player_car:
			front_blocked = true
			avoid_steer += 1.2
		if _ray_left.is_colliding() and _ray_left.get_collider() != player_car:
			avoid_steer -= 1.0
		if _ray_right.is_colliding() and _ray_right.get_collider() != player_car:
			avoid_steer += 1.0

		var steer_cmd: float = clampf(yaw_err * 2.2 + avoid_steer * 1.25, -1.0, 1.0)
		_current_yaw += steer_cmd * 2.5 * delta

		var target_spd: float = _roam_cruise_speed
		# Gently pace alongside the player when close so pulling up to challenge feels natural
		if player_car != null:
			var p_xz := Vector2(player_car.global_position.x, player_car.global_position.z)
			var d_p: float = my_xz.distance_to(p_xz)
			if d_p < 32.0 and player_car.speed_kmh >= 35.0:
				var p_mps: float = clampf(player_car.forward_speed, 16.0, _roam_cruise_speed + 4.0)
				target_spd = lerpf(target_spd, p_mps, 0.55)
		if front_blocked:
			target_spd = minf(target_spd, 11.0)

		var accel_r: float = 12.0 if target_spd > current_speed else 26.0
		current_speed = move_toward(current_speed, target_spd, accel_r * delta)

		_stuck_timer += delta
		if _stuck_timer >= 2.0:
			var moved: float = global_position.distance_to(_last_check_pos)
			_last_check_pos = global_position
			_stuck_timer = 0.0
			if moved < 1.2:
				_reverse_timer = 0.8
				_reverse_steer = 1.0 if _rng.randf() > 0.5 else -1.0

	if _brake_light_mat != null:
		var braking_now: bool = (current_speed < prev_speed - 0.25)
		if braking_now:
			_brake_light_mat.emission_energy_multiplier = 3.0
		elif _lights_needed:
			_brake_light_mat.emission_energy_multiplier = 1.25
		else:
			_brake_light_mat.emission_energy_multiplier = 0.25

	var fwd_vec := Vector3(-sin(_current_yaw), 0.0, -cos(_current_yaw))
	var next_pos: Vector3 = global_position + fwd_vec * current_speed * delta
	next_pos.x = clampf(next_pos.x, WorldMapData.DRIVE_MIN_X, WorldMapData.DRIVE_MAX_X)
	next_pos.z = clampf(next_pos.z, WorldMapData.DRIVE_MIN_Z, WorldMapData.DRIVE_MAX_Z)

	if _ray_ground.is_colliding():
		var g_y: float = maxf(_ray_ground.get_collision_point().y, 0.0)
		next_pos.y = lerpf(global_position.y, g_y + 0.03, clampf(delta * 14.0, 0.0, 1.0))
	else:
		next_pos.y = lerpf(global_position.y, 0.03, clampf(delta * 8.0, 0.0, 1.0))
	next_pos.y = maxf(next_pos.y, 0.03)

	if player_car != null:
		var p_xz := Vector2(player_car.global_position.x, player_car.global_position.z)
		var sep := Vector2(next_pos.x - p_xz.x, next_pos.z - p_xz.y)
		var sep_d: float = sep.length()
		if sep_d < 3.8 and absf(next_pos.y - player_car.global_position.y) < 2.2:
			var push_out: Vector2 = (sep / sep_d) if sep_d > 0.05 else Vector2(0.0, 1.0)
			next_pos.x = p_xz.x + push_out.x * 3.8
			next_pos.z = p_xz.y + push_out.y * 3.8

	global_position = next_pos
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
