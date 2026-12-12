extends AnimatableBody3D
class_name PoliceAI

signal rammed_player(impact_speed_kmh: float)

const INACTIVE_PARK_POS := Vector3(9000.0, 0.0, 9000.0)
const MAX_ACTIVE_DEBRIS := 4

var graph: WaypointGraph
var player_car: CarPhysics
var is_active: bool = false
var is_roadblock_unit: bool = false
var aggression_level: int = 1 # 1..3 matching Wanted Stars
var unit_index: int = 0

var vehicle_id: String = "crown_vic_police_2003"
var vehicle_name: String = "Ford Crown Victoria Interceptor 2003"
var model_yaw_deg: float = 180.0
var target_length: float = 4.85
var target_width: float = 1.94
var hitbox_height: float = 1.45
var max_hp: float = 120.0
var current_hp: float = 120.0

var current_speed: float = 0.0
var _current_yaw: float = 0.0
var _siren_timer: float = 0.0
var _stuck_timer: float = 0.0
var _reverse_timer: float = 0.0
var _reverse_steer: float = 1.0
var _last_check_pos: Vector3 = Vector3.ZERO
var _ram_cooldown: float = 0.0
var _wobble_timer: float = 0.0
var _disabled_timer: float = 0.0
var _route_timer: float = 0.0
var _cached_waypoint: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()

var _visual_width: float = 1.94
var _visual_height: float = 1.45
var _visual_length: float = 4.85
var _weather_mode: int = GameConfig.WeatherMode.PETANG
var _vfx_enabled: bool = true
var _lights_needed: bool = false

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
var _light_red_mat: StandardMaterial3D
var _light_blue_mat: StandardMaterial3D
var _head_light_root: Node3D
var _head_light_mat: StandardMaterial3D
var _tail_light_root: Node3D
var _brake_light_mat: StandardMaterial3D

var _detachable_parts: Array[Dictionary] = []
var _active_debris: Array[Dictionary] = []
var _spark_emitter: CPUParticles3D
var _engine_smoke_emitter: CPUParticles3D
var _engine_smoke_mat: StandardMaterial3D
var _shard_mesh: BoxMesh
var _shard_mat: StandardMaterial3D
var _debris_phys_mat: PhysicsMaterial


func setup(
	wp_graph: WaypointGraph,
	target_player: CarPhysics,
	vehicle_spec: Dictionary,
	shared_shadow_mat: StandardMaterial3D,
	idx: int,
	shared_packed_scene: PackedScene = null
) -> void:
	graph = wp_graph
	player_car = target_player
	unit_index = idx
	_rng.seed = 7700 + idx

	vehicle_id = str(vehicle_spec.get("id", "crown_vic_police_2003"))
	vehicle_name = str(vehicle_spec.get("name", "Ford Crown Victoria Interceptor 2003"))
	model_yaw_deg = float(vehicle_spec.get("model_yaw_deg", 180.0))
	target_length = clampf(float(vehicle_spec.get("target_length", 4.85)), 3.6, 6.5)
	target_width = clampf(float(vehicle_spec.get("target_width", 1.94)), 1.5, 2.5)
	hitbox_height = clampf(float(vehicle_spec.get("hitbox_height", 1.45)), 1.1, 2.2)
	max_hp = maxf(float(vehicle_spec.get("max_hp", 120.0)), 60.0)
	current_hp = max_hp
	var model_path: String = str(vehicle_spec.get("model_path", ""))

	sync_to_physics = false
	collision_layer = 1
	collision_mask = 1

	_body_col = CollisionShape3D.new()
	_body_box = BoxShape3D.new()
	_body_box.size = Vector3(target_width, hitbox_height, target_length)
	_body_col.shape = _body_box
	_body_col.position = Vector3(0.0, hitbox_height * 0.5 + 0.04, 0.0)
	add_child(_body_col)

	# Ground-follow raycast so cruisers smoothly climb Mountain Touge ramps
	_ray_ground = RayCast3D.new()
	_ray_ground.position = Vector3(0.0, 2.4, 0.0)
	_ray_ground.target_position = Vector3(0.0, -5.0, 0.0)
	_ray_ground.enabled = false
	_ray_ground.exclude_parent = true
	add_child(_ray_ground)

	# Obstacle avoidance whiskers (Front, Front-Left, Front-Right)
	_ray_front = RayCast3D.new()
	_ray_front.position = Vector3(0.0, 0.72, -(target_length * 0.5 + 0.16))
	_ray_front.target_position = Vector3(0.0, 0.0, -9.5)
	_ray_front.enabled = false
	_ray_front.exclude_parent = true
	add_child(_ray_front)

	_ray_left = RayCast3D.new()
	_ray_left.position = Vector3(-(target_width * 0.45), 0.72, -(target_length * 0.46))
	_ray_left.target_position = Vector3(-3.0, 0.0, -7.8)
	_ray_left.enabled = false
	_ray_left.exclude_parent = true
	add_child(_ray_left)

	_ray_right = RayCast3D.new()
	_ray_right.position = Vector3(target_width * 0.45, 0.72, -(target_length * 0.46))
	_ray_right.target_position = Vector3(3.0, 0.0, -7.8)
	_ray_right.enabled = false
	_ray_right.exclude_parent = true
	add_child(_ray_right)

	# Bumper contact Area3D for PIT/Ram feedback & police damage
	_hit_area = Area3D.new()
	_hit_area.collision_mask = 3
	_hit_area.monitorable = false
	_hit_area.monitoring = false
	_hit_col = CollisionShape3D.new()
	_hit_box = BoxShape3D.new()
	_hit_box.size = Vector3(target_width + 0.42, hitbox_height + 0.18, target_length + 0.52)
	_hit_col.shape = _hit_box
	_hit_col.position = Vector3(0.0, hitbox_height * 0.5 + 0.06, 0.0)
	_hit_area.add_child(_hit_col)
	_hit_area.body_entered.connect(_on_hit_body_entered)
	add_child(_hit_area)

	# Grounded contact shadow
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

	_setup_damage_vfx()
	var roof_y: float = _load_police_visual(model_path, shared_packed_scene)
	_apply_fitted_dimensions()
	_setup_siren_lightbar(roof_y)
	_build_police_lights()

	if not GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.connect(_apply_settings)
	_apply_settings(GameConfig.settings)

	deactivate()


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_settings):
		GameConfig.settings_changed.disconnect(_apply_settings)
	_clear_all_debris()


func _apply_settings(cfg: Dictionary) -> void:
	var quality: int = int(cfg.get("graphics_quality", 1))
	_vfx_enabled = quality >= 1
	_weather_mode = int(cfg.get("weather_mode", GameConfig.WeatherMode.PETANG))
	_lights_needed = GameConfig.should_headlights_be_on(_weather_mode)

	if not _vfx_enabled:
		if _spark_emitter != null:
			_spark_emitter.emitting = false
		if _engine_smoke_emitter != null:
			_engine_smoke_emitter.emitting = false

	if _head_light_root != null:
		_head_light_root.visible = _lights_needed
	if _head_light_mat != null:
		var energy: float = 4.0 if (_weather_mode == GameConfig.WeatherMode.TENGAH_MALAM or _weather_mode == GameConfig.WeatherMode.KABUS_TEBAL) else 3.0
		_head_light_mat.emission_energy_multiplier = energy if _lights_needed else 0.0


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


func _load_police_visual(model_path: String, shared_packed_scene: PackedScene) -> float:
	var packed_scene: PackedScene = shared_packed_scene
	if packed_scene == null and model_path != "" and ResourceLoader.exists(model_path):
		var loaded_res: Resource = ResourceLoader.load(model_path)
		if loaded_res is PackedScene:
			packed_scene = loaded_res as PackedScene

	if packed_scene != null:
		var inst: Node3D = packed_scene.instantiate() as Node3D
		if inst != null:
			_visual_pivot.add_child(inst)
			return _fit_custom_police_model(inst)

	return _build_fallback_cruiser()


func _fit_custom_police_model(root: Node3D) -> float:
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
	_visual_height = clampf(raw_dims.y * sc, 1.25, 1.95) if has_bounds else hitbox_height
	_visual_length = clampf(raw_dims.z * sc, target_length * 0.85, target_length * 1.08) if has_bounds else target_length

	_build_detachable_parts_list(root, _visual_width, _visual_length)
	return _visual_height


func _build_fallback_cruiser() -> float:
	var navy := StandardMaterial3D.new()
	navy.albedo_color = Color(0.08, 0.12, 0.24)
	navy.roughness = 0.35
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.94, 0.96)
	white.roughness = 0.35

	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(target_width * 0.96, 0.64, target_length * 0.96)
	body.mesh = bmesh
	body.position = Vector3(0.0, 0.52, 0.0)
	body.material_override = navy
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(body)

	var cabin := MeshInstance3D.new()
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(target_width * 0.82, 0.48, target_length * 0.48)
	cabin.mesh = cmesh
	cabin.position = Vector3(0.0, 1.04, 0.08)
	cabin.material_override = white
	cabin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(cabin)

	_visual_width = target_width
	_visual_height = 1.38
	_visual_length = target_length
	return _visual_height


func _apply_fitted_dimensions() -> void:
	var col_w: float = clampf(_visual_width, 1.55, 2.35)
	var col_h: float = clampf(hitbox_height, 1.15, 2.00)
	var col_l: float = clampf(_visual_length, 3.80, 5.80)

	_body_box.size = Vector3(col_w, col_h, col_l)
	_body_col.position = Vector3(0.0, col_h * 0.5 + 0.04, 0.0)

	_hit_box.size = Vector3(col_w + 0.42, col_h + 0.18, col_l + 0.52)
	_hit_col.position = Vector3(0.0, col_h * 0.5 + 0.06, 0.0)

	_ray_front.position = Vector3(0.0, clampf(col_h * 0.48, 0.65, 0.95), -(col_l * 0.5 + 0.16))
	_ray_left.position = Vector3(-(col_w * 0.45), clampf(col_h * 0.48, 0.65, 0.95), -(col_l * 0.45))
	_ray_right.position = Vector3(col_w * 0.45, clampf(col_h * 0.48, 0.65, 0.95), -(col_l * 0.45))

	if _shadow_mesh != null:
		var splane := PlaneMesh.new()
		splane.size = Vector2(col_w * 1.14, col_l * 1.06)
		_shadow_mesh.mesh = splane

	if _engine_smoke_emitter != null:
		var ey: float = clampf(_visual_height * 0.56, 0.80, 1.35)
		var ez: float = -clampf(col_l * 0.36, 1.30, 2.10)
		_engine_smoke_emitter.position = Vector3(0.0, ey, ez)


func _setup_siren_lightbar(roof_y: float) -> void:
	# Unshaded high-visibility lightbar so Crown Victoria cruisers stand out in GL Compatibility
	_light_red_mat = StandardMaterial3D.new()
	_light_red_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light_red_mat.albedo_color = Color(1.0, 0.12, 0.12)

	_light_blue_mat = StandardMaterial3D.new()
	_light_blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light_blue_mat.albedo_color = Color(0.14, 0.54, 1.0)

	var bar_y: float = clampf(roof_y, 1.25, 1.85) + 0.06
	var bar_w: float = clampf(_visual_width * 0.64, 1.12, 1.36)
	var half_pod: float = bar_w * 0.24

	var base_bar := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(bar_w, 0.07, 0.30)
	base_bar.mesh = base_mesh
	base_bar.position = Vector3(0.0, bar_y - 0.04, 0.02)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.08, 0.09, 0.12)
	base_bar.material_override = bmat
	base_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(base_bar)

	var red_box := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(bar_w * 0.46, 0.20, 0.32)
	red_box.mesh = rmesh
	red_box.position = Vector3(-half_pod, bar_y + 0.05, 0.02)
	red_box.material_override = _light_red_mat
	red_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(red_box)

	var blue_box := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(bar_w * 0.46, 0.20, 0.32)
	blue_box.mesh = bmesh
	blue_box.position = Vector3(half_pod, bar_y + 0.05, 0.02)
	blue_box.material_override = _light_blue_mat
	blue_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(blue_box)


func _build_police_lights() -> void:
	var lamp_x: float = _visual_width * 0.34
	var lamp_y: float = clampf(_visual_height * 0.42, 0.54, 0.84)
	var front_z: float = -(_visual_length * 0.5 + 0.02)
	var rear_z: float = _visual_length * 0.5 + 0.02
	var sides: Array[float] = [-1.0, 1.0]

	_head_light_root = Node3D.new()
	_head_light_root.name = "PoliceHeadLights"
	_visual_pivot.add_child(_head_light_root)

	_head_light_mat = StandardMaterial3D.new()
	_head_light_mat.albedo_color = Color(1.0, 0.96, 0.86)
	_head_light_mat.emission_enabled = true
	_head_light_mat.emission = Color(1.0, 0.96, 0.82)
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
	_tail_light_root.name = "PoliceTailLights"
	_visual_pivot.add_child(_tail_light_root)

	_brake_light_mat = StandardMaterial3D.new()
	_brake_light_mat.albedo_color = Color(0.68, 0.06, 0.06)
	_brake_light_mat.emission_enabled = true
	_brake_light_mat.emission = Color(1.0, 0.08, 0.05)
	_brake_light_mat.emission_energy_multiplier = 0.25

	for side: float in sides:
		var tl := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(_visual_width * 0.19, 0.10, 0.05)
		tl.mesh = tbox
		tl.position = Vector3(side * lamp_x, lamp_y, rear_z)
		tl.material_override = _brake_light_mat
		tl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tail_light_root.add_child(tl)


# --- Sistem Kerosakan Polis Universal (Bahagian 3D Tercabut + Percikan + Asap) ---
func _get_hierarchy_tags(mi: MeshInstance3D, root: Node3D) -> String:
	var tags: String = mi.name.to_lower()
	var cur: Node = mi.get_parent()
	while cur != null and cur != root:
		tags += " " + cur.name.to_lower()
		cur = cur.get_parent()
	if mi.mesh != null and mi.mesh.get_surface_count() > 0:
		var mat: Material = mi.get_active_material(0)
		if mat != null and mat.resource_name != "":
			tags += " " + mat.resource_name.to_lower()
	return tags


func _is_protected_mesh(tags: String, local_center: Vector3, car_w: float) -> bool:
	if "wheel" in tags or "rim" in tags or "rotor" in tags or "caliper" in tags or "brake" in tags or "offroad" in tags:
		return true
	if "interior" in tags or "cockpit" in tags or "seat" in tags or "dash" in tags or "steering" in tags:
		return true
	if "chassis" in tags or "frame" in tags or "underbody" in tags or "engine" in tags or "suspension" in tags:
		return true
	if "siren" in tags or "lightbar" in tags or "beacon" in tags:
		return true
	if "tire" in tags or "tyre" in tags or "tread" in tags:
		if absf(local_center.x) > car_w * 0.28:
			return true
	return false


func _classify_part_tier(tags: String, world_vol: float, part_len: float, car_l: float) -> int:
	if "bumper" in tags or "pushbar" in tags or "bullbar" in tags or "mirror" in tags or "grille" in tags or "grill" in tags or "badge" in tags:
		return 1
	if "light" in tags or "lamp" in tags or "chrome" in tags or "exhaust" in tags or "spoiler" in tags or "front_" in tags:
		return 1
	if "hood" in tags or "bonnet" in tags or "boot" in tags or "trunk" in tags or "door" in tags or "fender" in tags or "rear_" in tags:
		return 2
	if "glass" in tags or "window" in tags or "windshield" in tags or "skirt" in tags or "tire" in tags or "tyre" in tags:
		return 2
	if part_len < car_l * 0.34 and world_vol < 1.3:
		return 1
	if part_len < car_l * 0.58:
		return 2
	return 3


func _build_detachable_parts_list(root: Node3D, car_w: float, car_l: float) -> void:
	_detachable_parts.clear()
	var all_meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, all_meshes)
	if all_meshes.size() <= 1:
		return

	var core_mesh: MeshInstance3D = null
	var core_vol: float = -1.0
	var candidates: Array[Dictionary] = []

	for mi: MeshInstance3D in all_meshes:
		if mi.mesh == null:
			continue
		var lb: AABB = mi.get_aabb()
		if lb.size.length_squared() < 0.0001:
			continue
		var xf: Transform3D = _get_rel_xf(mi, _visual_pivot)
		var l_center: Vector3 = xf * lb.get_center()
		var sx: float = xf.basis.x.length()
		var sy: float = xf.basis.y.length()
		var sz: float = xf.basis.z.length()
		var w_dims: Vector3 = Vector3(lb.size.x * sx, lb.size.y * sy, lb.size.z * sz)
		var vol: float = w_dims.x * w_dims.y * w_dims.z
		var tags: String = _get_hierarchy_tags(mi, root)

		if _is_protected_mesh(tags, l_center, car_w):
			continue

		if vol > core_vol:
			core_vol = vol
			core_mesh = mi

		var part_span: float = maxf(w_dims.x, w_dims.z)
		var tier: int = _classify_part_tier(tags, vol, part_span, car_l)
		candidates.append({
			"mesh": mi,
			"tier": tier,
			"local_center": l_center,
			"vol": vol,
			"detached": false
		})

	for entry: Dictionary in candidates:
		var mi: MeshInstance3D = entry["mesh"]
		if mi == core_mesh:
			continue
		var lb: AABB = mi.get_aabb()
		var xf: Transform3D = _get_rel_xf(mi, _visual_pivot)
		var span_z: float = maxf(lb.size.x * xf.basis.x.length(), lb.size.z * xf.basis.z.length())
		if span_z > car_l * 0.88 and float(entry["vol"]) > core_vol * 0.62:
			continue
		_detachable_parts.append(entry)


func _setup_damage_vfx() -> void:
	_debris_phys_mat = PhysicsMaterial.new()
	_debris_phys_mat.bounce = 0.25
	_debris_phys_mat.friction = 0.72

	_shard_mat = StandardMaterial3D.new()
	_shard_mat.albedo_color = Color(0.18, 0.22, 0.30)
	_shard_mat.metallic = 0.72
	_shard_mat.roughness = 0.34

	_shard_mesh = BoxMesh.new()
	_shard_mesh.size = Vector3(0.24, 0.06, 0.32)
	_shard_mesh.material = _shard_mat

	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.82, 0.24)
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var spark_box := BoxMesh.new()
	spark_box.size = Vector3(0.06, 0.06, 0.16)
	spark_box.material = spark_mat

	_spark_emitter = CPUParticles3D.new()
	_spark_emitter.mesh = spark_box
	_spark_emitter.amount = 10
	_spark_emitter.lifetime = 0.38
	_spark_emitter.one_shot = true
	_spark_emitter.explosiveness = 0.92
	_spark_emitter.emitting = false
	_spark_emitter.direction = Vector3(0.0, 1.0, 0.0)
	_spark_emitter.spread = 75.0
	_spark_emitter.gravity = Vector3(0.0, -14.0, 0.0)
	_spark_emitter.initial_velocity_min = 3.2
	_spark_emitter.initial_velocity_max = 8.0
	_spark_emitter.top_level = true
	add_child(_spark_emitter)

	_engine_smoke_mat = StandardMaterial3D.new()
	_engine_smoke_mat.albedo_color = Color(0.75, 0.78, 0.82, 0.50)
	_engine_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_engine_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var es_mesh := SphereMesh.new()
	es_mesh.radius = 0.25
	es_mesh.height = 0.50
	es_mesh.radial_segments = 5
	es_mesh.rings = 3
	es_mesh.material = _engine_smoke_mat

	_engine_smoke_emitter = CPUParticles3D.new()
	_engine_smoke_emitter.position = Vector3(0.0, 0.95, -1.7)
	_engine_smoke_emitter.mesh = es_mesh
	_engine_smoke_emitter.amount = 8
	_engine_smoke_emitter.lifetime = 0.72
	_engine_smoke_emitter.emitting = false
	_engine_smoke_emitter.direction = Vector3(0.0, 1.0, 0.35)
	_engine_smoke_emitter.spread = 28.0
	_engine_smoke_emitter.gravity = Vector3(0.0, 2.2, 0.0)
	_engine_smoke_emitter.initial_velocity_min = 1.0
	_engine_smoke_emitter.initial_velocity_max = 2.1
	_engine_smoke_emitter.scale_amount_min = 0.6
	_engine_smoke_emitter.scale_amount_max = 1.7
	_visual_pivot.add_child(_engine_smoke_emitter)


func _apply_damage_visuals(impact_kmh: float, impact_dir: Vector3, world_pos: Vector3) -> void:
	if _spark_emitter != null and _vfx_enabled:
		_spark_emitter.global_position = world_pos
		_spark_emitter.restart()
		_spark_emitter.emitting = true

	var hp_ratio: float = current_hp / maxf(max_hp, 1.0)
	var max_tier: int = 1
	var parts_to_drop: int = 1
	var shards_to_spawn: int = 1

	if impact_kmh >= 68.0 or hp_ratio <= 0.30:
		max_tier = 3
		parts_to_drop = 2
		shards_to_spawn = 2
	elif impact_kmh >= 42.0 or hp_ratio <= 0.62:
		max_tier = 2
		parts_to_drop = 1
		shards_to_spawn = 2

	var local_hit_dir: Vector3 = (global_transform.basis.inverse() * impact_dir).normalized()
	var detached_now: int = 0

	for _step in range(parts_to_drop):
		var best_idx: int = -1
		var best_score: float = -9999.0
		for idx in range(_detachable_parts.size()):
			var entry: Dictionary = _detachable_parts[idx]
			if bool(entry["detached"]):
				continue
			var tier: int = int(entry["tier"])
			if tier > max_tier:
				continue
			var l_center: Vector3 = entry["local_center"]
			var side_align: float = l_center.normalized().dot(local_hit_dir) if l_center.length_squared() > 0.01 else 0.0
			var score: float = side_align * 2.2 - float(tier) * 0.85 + _rng.randf_range(-0.35, 0.35)
			if score > best_score:
				best_score = score
				best_idx = idx
		if best_idx >= 0:
			var picked: Dictionary = _detachable_parts[best_idx]
			picked["detached"] = true
			var src_mi: MeshInstance3D = picked["mesh"]
			if is_instance_valid(src_mi) and src_mi.visible:
				_spawn_detached_mesh_debris(src_mi, impact_kmh, impact_dir)
				src_mi.visible = false
				detached_now += 1

	var extra_shards: int = shards_to_spawn if detached_now == 0 else maxi(shards_to_spawn - 1, 1)
	_spawn_procedural_shards(world_pos, impact_kmh, impact_dir, extra_shards)
	_update_engine_smoke_state()


func _spawn_detached_mesh_debris(src_mi: MeshInstance3D, impact_kmh: float, impact_dir: Vector3) -> void:
	var root_parent: Node = get_tree().current_scene
	if root_parent == null or src_mi.mesh == null:
		return

	var lb: AABB = src_mi.get_aabb()
	var local_center: Vector3 = lb.get_center()
	var src_gxf: Transform3D = src_mi.global_transform
	var sx: float = maxf(src_gxf.basis.x.length(), 0.001)
	var sy: float = maxf(src_gxf.basis.y.length(), 0.001)
	var sz: float = maxf(src_gxf.basis.z.length(), 0.001)
	var rot_mat: Basis = src_gxf.basis.orthonormalized()
	var world_center: Vector3 = src_gxf * local_center

	var w_ext: Vector3 = Vector3(
		clampf(lb.size.x * sx, 0.22, 2.2),
		clampf(lb.size.y * sy, 0.16, 1.8),
		clampf(lb.size.z * sz, 0.22, 2.4)
	)

	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = clampf(w_ext.x * w_ext.y * w_ext.z * 24.0, 5.0, 80.0)
	rb.physics_material_override = _debris_phys_mat
	rb.linear_damp = 0.20
	rb.angular_damp = 0.28

	var col := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = w_ext
	col.shape = bshape
	rb.add_child(col)

	var dmi := MeshInstance3D.new()
	dmi.mesh = src_mi.mesh
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if src_mi.material_override != null:
		dmi.material_override = src_mi.material_override
	var surf_cnt: int = src_mi.get_surface_override_material_count()
	for s_i in range(surf_cnt):
		var smat: Material = src_mi.get_surface_override_material(s_i)
		if smat != null:
			dmi.set_surface_override_material(s_i, smat)
	dmi.scale = Vector3(sx, sy, sz)
	dmi.position = Vector3(-local_center.x * sx, -local_center.y * sy, -local_center.z * sz)
	rb.add_child(dmi)

	root_parent.add_child(rb)
	rb.global_transform = Transform3D(rot_mat, world_center + Vector3(0.0, 0.08, 0.0))

	var launch_spd: float = clampf(impact_kmh * 0.11, 3.0, 11.5)
	var scatter := Vector3(
		_rng.randf_range(-1.0, 1.0),
		0.0,
		_rng.randf_range(-1.0, 1.0)
	).normalized()
	rb.linear_velocity = (impact_dir * 0.60 + scatter * 0.40) * launch_spd + Vector3(0.0, _rng.randf_range(2.6, 5.4), 0.0)
	rb.angular_velocity = Vector3(
		_rng.randf_range(-7.0, 7.0),
		_rng.randf_range(-7.0, 7.0),
		_rng.randf_range(-7.0, 7.0)
	)

	_register_debris(rb, 4.5)


func _spawn_procedural_shards(world_pos: Vector3, impact_kmh: float, impact_dir: Vector3, count: int) -> void:
	var root_parent: Node = get_tree().current_scene
	if root_parent == null:
		return
	var launch_spd: float = clampf(impact_kmh * 0.13, 3.2, 12.0)
	for _i in range(count):
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 2.4
		rb.physics_material_override = _debris_phys_mat

		var col := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(0.24, 0.08, 0.30)
		col.shape = bshape
		rb.add_child(col)

		var mi := MeshInstance3D.new()
		mi.mesh = _shard_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rb.add_child(mi)

		root_parent.add_child(rb)
		var jitter := Vector3(
			_rng.randf_range(-0.55, 0.55),
			_rng.randf_range(0.15, 0.70),
			_rng.randf_range(-0.55, 0.55)
		)
		rb.global_position = world_pos + jitter
		var scatter := Vector3(
			_rng.randf_range(-1.0, 1.0),
			0.0,
			_rng.randf_range(-1.0, 1.0)
		).normalized()
		rb.linear_velocity = (impact_dir * 0.45 + scatter * 0.55) * launch_spd + Vector3(0.0, _rng.randf_range(2.4, 5.6), 0.0)
		rb.angular_velocity = Vector3(
			_rng.randf_range(-11.0, 11.0),
			_rng.randf_range(-11.0, 11.0),
			_rng.randf_range(-11.0, 11.0)
		)
		_register_debris(rb, 3.2)


func _register_debris(rb: RigidBody3D, ttl: float) -> void:
	while _active_debris.size() >= MAX_ACTIVE_DEBRIS:
		var oldest: Dictionary = _active_debris.pop_front()
		var old_n: RigidBody3D = oldest["node"]
		if old_n != null and is_instance_valid(old_n):
			old_n.queue_free()
	_active_debris.append({"node": rb, "ttl": ttl})


func _clear_all_debris() -> void:
	for item: Dictionary in _active_debris:
		var n: RigidBody3D = item["node"]
		if n != null and is_instance_valid(n):
			n.queue_free()
	_active_debris.clear()


func _update_debris(delta: float) -> void:
	if _active_debris.is_empty():
		return
	var keep: Array[Dictionary] = []
	for item: Dictionary in _active_debris:
		var n: RigidBody3D = item["node"]
		var ttl: float = float(item["ttl"]) - delta
		if n == null or not is_instance_valid(n) or ttl <= 0.0:
			if n != null and is_instance_valid(n):
				n.queue_free()
		else:
			item["ttl"] = ttl
			keep.append(item)
	_active_debris = keep


func _update_engine_smoke_state() -> void:
	if _engine_smoke_emitter == null:
		return
	var hp_ratio: float = current_hp / maxf(max_hp, 1.0)
	if not _vfx_enabled or hp_ratio > 0.55:
		_engine_smoke_emitter.emitting = false
		return
	_engine_smoke_emitter.emitting = true
	if _engine_smoke_mat != null:
		if hp_ratio <= 0.25:
			_engine_smoke_mat.albedo_color = Color(0.10, 0.10, 0.12, 0.76)
		else:
			_engine_smoke_mat.albedo_color = Color(0.74, 0.76, 0.80, 0.50)


func restore_all_parts() -> void:
	current_hp = max_hp
	_wobble_timer = 0.0
	_disabled_timer = 0.0
	if _visual_pivot != null:
		_visual_pivot.rotation = Vector3.ZERO
	for entry: Dictionary in _detachable_parts:
		entry["detached"] = false
		var mi: MeshInstance3D = entry["mesh"]
		if mi != null and is_instance_valid(mi):
			mi.visible = true
	if _engine_smoke_emitter != null:
		_engine_smoke_emitter.emitting = false
	_clear_all_debris()


func activate_pursuit(spawn_pos: Vector3, start_yaw: float, stars: int) -> void:
	restore_all_parts()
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
	set_process(false)


func activate_roadblock(spawn_pos: Vector3, block_yaw: float) -> void:
	restore_all_parts()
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
	set_process(false)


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
	if _engine_smoke_emitter != null:
		_engine_smoke_emitter.emitting = false
	if _spark_emitter != null:
		_spark_emitter.emitting = false
		_spark_emitter.global_position = INACTIVE_PARK_POS
	_clear_all_debris()
	global_position = INACTIVE_PARK_POS
	set_physics_process(false)
	set_process(false)


func _on_hit_body_entered(body: Node) -> void:
	if not is_active:
		return
	if body.has_method("trigger_knockdown") and body is Node3D:
		var ch_node: Node3D = body as Node3D
		if ch_node.visible:
			var cruiser_kmh: float = current_speed * 3.6
			current_speed = 0.0
			_disabled_timer = maxf(_disabled_timer, 2.0)
			if cruiser_kmh >= 8.0 and _ram_cooldown <= 0.0:
				_ram_cooldown = 2.4
				var fwd_vec: Vector3 = -global_transform.basis.z
				var away: Vector3 = ch_node.global_position - global_position
				away.y = 0.0
				var push_dir: Vector3 = (fwd_vec * 0.70 + (away.normalized() if away.length_squared() > 0.01 else fwd_vec) * 0.30).normalized()
				ch_node.call("trigger_knockdown", push_dir, maxf(cruiser_kmh, 22.0))
		return
	if _ram_cooldown > 0.0:
		return
	if body == player_car and player_car != null:
		_ram_cooldown = 2.4
		var push_dir: Vector3 = player_car.global_position - global_position
		push_dir.y = 0.0
		if push_dir.length_squared() > 0.01:
			push_dir = push_dir.normalized()
			var force_mag: float = 1550.0 if not is_roadblock_unit else 3200.0
			player_car.apply_central_impulse(push_dir * force_mag)

		var impact_spd: float = maxf(player_car.speed_kmh, current_speed * 3.6)
		if impact_spd > 14.0:
			_wobble_timer = 0.78
			var dmg: float = clampf(impact_spd * 0.65, 10.0, 75.0)
			current_hp = maxf(0.0, current_hp - dmg)
			if current_hp <= 0.0 and not is_roadblock_unit:
				_disabled_timer = 5.5
				current_speed = 0.0

			var raw_dir: Vector3 = global_position - player_car.global_position
			raw_dir.y = 0.18
			var impact_dir: Vector3 = raw_dir.normalized() if raw_dir.length_squared() > 0.01 else -player_car.global_transform.basis.z
			var hit_pos: Vector3 = (global_position + player_car.global_position) * 0.5 + Vector3(0.0, 0.80, 0.0)
			_apply_damage_visuals(impact_spd, impact_dir, hit_pos)

		emit_signal("rammed_player", impact_spd)


func can_see_player() -> bool:
	if not is_active or player_car == null:
		return false
	var diff: Vector3 = player_car.global_position - global_position
	var dist: float = diff.length()
	var upg: float = GameData.get_active_upgrade_ratio()
	var close_r: float = lerpf(56.0, 42.0, upg)
	var max_r: float = lerpf(116.0, 90.0, upg)
	if dist < close_r:
		return true
	if dist > max_r:
		return false
	var fwd: Vector3 = -global_transform.basis.z
	var dir_to_p: Vector3 = diff / maxf(dist, 0.01)
	return fwd.dot(dir_to_p) > 0.16


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	_ram_cooldown = maxf(0.0, _ram_cooldown - delta)
	_disabled_timer = maxf(0.0, _disabled_timer - delta)
	_update_debris(delta)

	if _wobble_timer > 0.0:
		_wobble_timer = maxf(0.0, _wobble_timer - delta)
		_visual_pivot.rotation.z = sin(_wobble_timer * 26.0) * 0.13 * _wobble_timer
	else:
		_visual_pivot.rotation.z = 0.0

	# Alternating Bright Red / Blue Siren Lightbar Flash (7 Hz)
	_siren_timer += delta * 7.0
	var red_on: bool = fmod(_siren_timer + float(unit_index) * 0.35, 1.0) < 0.5
	_light_red_mat.albedo_color = Color(1.0, 0.14, 0.14) if red_on else Color(0.28, 0.04, 0.04)
	_light_blue_mat.albedo_color = Color(0.04, 0.10, 0.28) if red_on else Color(0.18, 0.62, 1.0)

	if is_roadblock_unit or player_car == null:
		if _brake_light_mat != null:
			_brake_light_mat.emission_energy_multiplier = 2.6 if _lights_needed else 1.2
		return

	if _disabled_timer > 0.0:
		current_speed = move_toward(current_speed, 0.0, 22.0 * delta)
		if _brake_light_mat != null:
			_brake_light_mat.emission_energy_multiplier = 3.0
		return

	var my_xz := Vector2(global_position.x, global_position.z)
	var player_xz := Vector2(player_car.global_position.x, player_car.global_position.z)
	var dist: float = my_xz.distance_to(player_xz)
	var prev_speed: float = current_speed

	# --- Anti-Stuck Reverse Logic ---
	if _reverse_timer > 0.0:
		_reverse_timer -= delta
		current_speed = move_toward(current_speed, -8.5, 20.0 * delta)
		_current_yaw += _reverse_steer * 1.8 * delta
	else:
		# Decide aim target: follow road graph via BFS when far (> 42m), direct intercept when close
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
			var tangent := Vector2(-radial.y, radial.x)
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

		# Balanced pursuit speed scaled by player upgrade level (reduced rubber-banding for upgraded cars)
		var upg_ratio: float = GameData.get_active_upgrade_ratio()
		var base_top: float = 21.5 if aggression_level == 1 else (25.5 if aggression_level == 2 else 29.5)
		var hp_factor: float = 0.82 if (current_hp / maxf(max_hp, 1.0) <= 0.25) else 1.0
		var max_catchup: float = lerpf(5.5, 1.5, upg_ratio)
		var catchup_bonus: float = clampf((dist - 52.0) * lerpf(0.08, 0.03, upg_ratio), 0.0, max_catchup)
		var corner_factor: float = clampf(1.0 - absf(yaw_err) * 0.48, 0.42, 1.0)
		var target_spd: float = (base_top + catchup_bonus) * corner_factor * hp_factor
		var player_mps: float = maxf(player_car.forward_speed, 0.0)

		if player_car.speed_kmh < 16.0 and dist < 16.0:
			if dist < 5.8:
				target_spd = 0.0
			else:
				target_spd = clampf((dist - 5.2) * 1.4, 2.5, 11.0)
		elif dist < 9.5:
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

	if _brake_light_mat != null:
		var braking_now: bool = (current_speed < prev_speed - 0.15) or (current_speed < 0.8)
		if braking_now:
			_brake_light_mat.emission_energy_multiplier = 3.2
		elif _lights_needed:
			_brake_light_mat.emission_energy_multiplier = 1.2
		else:
			_brake_light_mat.emission_energy_multiplier = 0.24

	# Move along heading & keep safely ABOVE road surface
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

	# Hard minimum 5.35m separation from PlayerCar center so police never overlap rear bumper
	var sep_vec := Vector2(next_pos.x - player_xz.x, next_pos.z - player_xz.y)
	var sep_d: float = sep_vec.length()
	if sep_d < 5.35:
		var push_out: Vector2 = (sep_vec / sep_d) if sep_d > 0.05 else Vector2(1.0, 0.0)
		next_pos.x = player_xz.x + push_out.x * 5.35
		next_pos.z = player_xz.y + push_out.y * 5.35
		current_speed = minf(current_speed, maxf(player_car.forward_speed, 0.0))

	global_position = next_pos
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
