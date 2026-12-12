extends AnimatableBody3D
class_name TrafficAI

signal hit_by_player(impact_speed_kmh: float, hit_pos: Vector3)
signal hit_player_on_foot(impact_speed_kmh: float, hit_pos: Vector3)
signal horn_requested(world_pos: Vector3)

const POOL_PARK_POS := Vector3(9000.0, 0.0, 9000.0)
const MAX_ACTIVE_DEBRIS := 4
const SENSOR_ENABLE_DIST_SQ := 9025.0   # 95 m: full raycast + hit area enabled
const SENSOR_DISABLE_DIST_SQ := 11025.0 # 105 m: hysteresis to prevent toggling jitter

var graph: WaypointGraph
var player_car: CarPhysics
var player_character: Node3D = null
var rng: RandomNumberGenerator

var vehicle_id: String = "npc_vehicle"
var vehicle_name: String = "Kenderaan NPC"
var spec_index: int = 0
var model_yaw_deg: float = 0.0
var target_length: float = 4.75
var target_width: float = 1.92
var hitbox_height: float = 1.85
var speed_mult: float = 1.0
var max_hp: float = 90.0
var current_hp: float = 90.0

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
var _sensor_active: bool = false
var _ai_tick_accum: float = 0.0
var _cached_red_light: bool = false

var _visual_width: float = 1.92
var _visual_height: float = 1.85
var _visual_length: float = 4.75
var _stop_distance: float = 4.8
var _slow_distance: float = 10.8
var _weather_mode: int = GameConfig.WeatherMode.PETANG
var _vfx_enabled: bool = true
var _lights_needed: bool = false
var _fallback_color: Color = Color(0.75, 0.78, 0.82)

var _body_col: CollisionShape3D
var _body_box: BoxShape3D
var _ray_front: RayCast3D
var _hit_area: Area3D
var _hit_col: CollisionShape3D
var _hit_box: BoxShape3D
var _visual_pivot: Node3D
var _shadow_mesh: MeshInstance3D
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
	seed_offset: int,
	shared_packed_scene: PackedScene = null,
	in_spec_index: int = 0
) -> void:
	graph = wp_graph
	player_car = target_player
	spec_index = in_spec_index
	rng = RandomNumberGenerator.new()
	rng.seed = 4000 + seed_offset

	vehicle_id = str(vehicle_spec.get("id", "npc_vehicle"))
	vehicle_name = str(vehicle_spec.get("name", "Kenderaan NPC"))
	model_yaw_deg = float(vehicle_spec.get("model_yaw_deg", 0.0))
	target_length = clampf(float(vehicle_spec.get("target_length", 4.75)), 3.2, 12.0)
	target_width = clampf(float(vehicle_spec.get("target_width", 1.92)), 1.4, 3.0)
	hitbox_height = clampf(float(vehicle_spec.get("hitbox_height", 1.85)), 1.1, 3.6)
	speed_mult = clampf(float(vehicle_spec.get("speed_mult", 1.0)), 0.55, 1.25)
	max_hp = maxf(float(vehicle_spec.get("max_hp", 90.0)), 30.0)
	current_hp = max_hp

	var fb_val: Variant = vehicle_spec.get("fallback_color", Color(0.75, 0.78, 0.82))
	_fallback_color = fb_val if fb_val is Color else Color(0.75, 0.78, 0.82)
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

	_ray_front = RayCast3D.new()
	_ray_front.position = Vector3(0.0, clampf(hitbox_height * 0.38, 0.65, 1.25), -(target_length * 0.5 + 0.18))
	_ray_front.target_position = Vector3(0.0, 0.0, -12.0)
	_ray_front.collision_mask = 3
	_ray_front.enabled = false
	_ray_front.exclude_parent = true
	add_child(_ray_front)

	_hit_area = Area3D.new()
	_hit_area.collision_mask = 3
	_hit_area.monitorable = false
	_hit_area.monitoring = false
	_hit_col = CollisionShape3D.new()
	_hit_box = BoxShape3D.new()
	_hit_box.size = Vector3(target_width + 0.40, hitbox_height + 0.18, target_length + 0.50)
	_hit_col.shape = _hit_box
	_hit_col.position = Vector3(0.0, hitbox_height * 0.5 + 0.06, 0.0)
	_hit_area.add_child(_hit_col)
	_hit_area.body_entered.connect(_on_hit_area_body_entered)
	add_child(_hit_area)

	_shadow_mesh = MeshInstance3D.new()
	var splane := PlaneMesh.new()
	splane.size = Vector2(target_width * 1.12, target_length * 1.05)
	_shadow_mesh.mesh = splane
	_shadow_mesh.material_override = shared_shadow_mat
	_shadow_mesh.position = Vector3(0.0, 0.035, 0.0)
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)

	_visual_pivot = Node3D.new()
	add_child(_visual_pivot)

	_setup_damage_vfx()
	_load_visual(model_path, shared_packed_scene)
	_apply_fitted_dimensions()
	_build_npc_lights()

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
		var energy: float = 3.8 if (_weather_mode == GameConfig.WeatherMode.TENGAH_MALAM or _weather_mode == GameConfig.WeatherMode.KABUS_TEBAL) else 2.9
		_head_light_mat.emission_energy_multiplier = energy if _lights_needed else 0.0


func _load_visual(model_path: String, shared_packed_scene: PackedScene) -> void:
	var packed_scene: PackedScene = shared_packed_scene
	if packed_scene == null and model_path != "" and ResourceLoader.exists(model_path):
		var loaded_res: Resource = ResourceLoader.load(model_path)
		if loaded_res is PackedScene:
			packed_scene = loaded_res as PackedScene

	if packed_scene != null:
		var inst: Node3D = packed_scene.instantiate() as Node3D
		if inst != null:
			_visual_pivot.add_child(inst)
			_fit_custom_model(inst)
			return

	_build_fallback_vehicle(_fallback_color)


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


func _fit_custom_model(root: Node3D) -> void:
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

	_visual_width = clampf(raw_dims.x * sc, target_width * 0.82, target_width * 1.06) if has_bounds else target_width
	_visual_height = clampf(raw_dims.y * sc, 1.15, 3.80) if has_bounds else hitbox_height
	_visual_length = clampf(raw_dims.z * sc, target_length * 0.82, target_length * 1.06) if has_bounds else target_length

	_build_detachable_parts_list(root, _visual_width, _visual_length)


func _build_fallback_vehicle(paint_col: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = paint_col
	mat.roughness = 0.45

	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(target_width * 0.94, hitbox_height * 0.52, target_length * 0.96)
	body.mesh = bmesh
	body.position = Vector3(0.0, hitbox_height * 0.30, 0.0)
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(body)

	var cab := MeshInstance3D.new()
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(target_width * 0.86, hitbox_height * 0.40, target_length * 0.54)
	cab.mesh = cmesh
	cab.position = Vector3(0.0, hitbox_height * 0.72, -target_length * 0.08)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.10, 0.14, 0.20)
	cab.material_override = gmat
	cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_pivot.add_child(cab)

	_visual_width = target_width
	_visual_height = hitbox_height
	_visual_length = target_length


func _apply_fitted_dimensions() -> void:
	var col_w: float = clampf(_visual_width, 1.45, 2.80)
	var col_h: float = clampf(hitbox_height, 1.15, 3.50)
	var col_l: float = clampf(_visual_length, 3.40, 11.50)

	_body_box.size = Vector3(col_w, col_h, col_l)
	_body_col.position = Vector3(0.0, col_h * 0.5 + 0.04, 0.0)

	_hit_box.size = Vector3(col_w + 0.40, col_h + 0.18, col_l + 0.50)
	_hit_col.position = Vector3(0.0, col_h * 0.5 + 0.06, 0.0)

	var sensor_len: float = clampf(9.6 + col_l * 0.42, 11.4, 14.5)
	_stop_distance = clampf(4.2 + col_l * 0.14, 4.8, 5.9)
	_slow_distance = maxf(sensor_len - 0.8, _stop_distance + 4.5)
	_ray_front.position = Vector3(0.0, clampf(col_h * 0.36, 0.65, 1.25), -(col_l * 0.5 + 0.18))
	_ray_front.target_position = Vector3(0.0, 0.0, -sensor_len)

	if _shadow_mesh != null:
		var splane := PlaneMesh.new()
		splane.size = Vector2(col_w * 1.12, col_l * 1.05)
		_shadow_mesh.mesh = splane

	if _engine_smoke_emitter != null:
		var ey: float = clampf(_visual_height * 0.54, 0.85, 1.85)
		var ez: float = -clampf(col_l * 0.38, 1.35, 3.60)
		_engine_smoke_emitter.position = Vector3(0.0, ey, ez)


func _build_npc_lights() -> void:
	var lamp_x: float = _visual_width * 0.34
	var lamp_y: float = clampf(_visual_height * 0.32, 0.50, 1.05)
	var front_z: float = -(_visual_length * 0.5 + 0.02)
	var rear_z: float = _visual_length * 0.5 + 0.02
	var sides: Array[float] = [-1.0, 1.0]

	_head_light_root = Node3D.new()
	_head_light_root.name = "NpcHeadLights"
	_visual_pivot.add_child(_head_light_root)

	_head_light_mat = StandardMaterial3D.new()
	_head_light_mat.albedo_color = Color(1.0, 0.96, 0.84)
	_head_light_mat.emission_enabled = true
	_head_light_mat.emission = Color(1.0, 0.95, 0.80)
	_head_light_mat.emission_energy_multiplier = 0.0

	for side: float in sides:
		var hl := MeshInstance3D.new()
		var hbox := BoxMesh.new()
		hbox.size = Vector3(_visual_width * 0.18, 0.12, 0.05)
		hl.mesh = hbox
		hl.position = Vector3(side * lamp_x, lamp_y, front_z)
		hl.material_override = _head_light_mat
		hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_head_light_root.add_child(hl)

	_tail_light_root = Node3D.new()
	_tail_light_root.name = "NpcTailLights"
	_visual_pivot.add_child(_tail_light_root)

	_brake_light_mat = StandardMaterial3D.new()
	_brake_light_mat.albedo_color = Color(0.68, 0.06, 0.06)
	_brake_light_mat.emission_enabled = true
	_brake_light_mat.emission = Color(1.0, 0.08, 0.05)
	_brake_light_mat.emission_energy_multiplier = 0.25

	for side: float in sides:
		var tl := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(_visual_width * 0.18, 0.11, 0.05)
		tl.mesh = tbox
		tl.position = Vector3(side * lamp_x, lamp_y, rear_z)
		tl.material_override = _brake_light_mat
		tl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tail_light_root.add_child(tl)


# --- Sistem Kerosakan NPC Universal (Bahagian 3D Tercabut + Percikan + Asap) ---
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
	if "tire" in tags or "tyre" in tags or "tread" in tags:
		if absf(local_center.x) > car_w * 0.28:
			return true
	return false


func _classify_part_tier(tags: String, world_vol: float, part_len: float, car_l: float) -> int:
	if "bumper" in tags or "mirror" in tags or "spoiler" in tags or "wing" in tags or "grille" in tags or "grill" in tags or "mudflap" in tags or "badge" in tags:
		return 1
	if "light" in tags or "lamp" in tags or "chrome" in tags or "exhaust" in tags or "splitter" in tags or "diffuser" in tags or "front_" in tags:
		return 1
	if "hood" in tags or "bonnet" in tags or "boot" in tags or "trunk" in tags or "door" in tags or "fender" in tags or "rear_" in tags:
		return 2
	if "glass" in tags or "window" in tags or "windshield" in tags or "skirt" in tags or "tire" in tags or "tyre" in tags:
		return 2
	if part_len < car_l * 0.34 and world_vol < 1.6:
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
	_shard_mat.albedo_color = _fallback_color.lerp(Color(0.35, 0.38, 0.42), 0.35)
	_shard_mat.metallic = 0.65
	_shard_mat.roughness = 0.40

	_shard_mesh = BoxMesh.new()
	_shard_mesh.size = Vector3(0.24, 0.06, 0.32)
	_shard_mesh.material = _shard_mat

	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.80, 0.22)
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
	_spark_emitter.initial_velocity_max = 7.8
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
	_engine_smoke_emitter.position = Vector3(0.0, 1.05, -1.8)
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

	if impact_kmh >= 65.0 or hp_ratio <= 0.30:
		max_tier = 3
		parts_to_drop = 2
		shards_to_spawn = 2
	elif impact_kmh >= 40.0 or hp_ratio <= 0.62:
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
			var score: float = side_align * 2.2 - float(tier) * 0.85 + rng.randf_range(-0.35, 0.35)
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
		rng.randf_range(-1.0, 1.0),
		0.0,
		rng.randf_range(-1.0, 1.0)
	).normalized()
	rb.linear_velocity = (impact_dir * 0.60 + scatter * 0.40) * launch_spd + Vector3(0.0, rng.randf_range(2.6, 5.4), 0.0)
	rb.angular_velocity = Vector3(
		rng.randf_range(-7.0, 7.0),
		rng.randf_range(-7.0, 7.0),
		rng.randf_range(-7.0, 7.0)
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
			rng.randf_range(-0.55, 0.55),
			rng.randf_range(0.15, 0.70),
			rng.randf_range(-0.55, 0.55)
		)
		rb.global_position = world_pos + jitter
		var scatter := Vector3(
			rng.randf_range(-1.0, 1.0),
			0.0,
			rng.randf_range(-1.0, 1.0)
		).normalized()
		rb.linear_velocity = (impact_dir * 0.45 + scatter * 0.55) * launch_spd + Vector3(0.0, rng.randf_range(2.4, 5.6), 0.0)
		rb.angular_velocity = Vector3(
			rng.randf_range(-11.0, 11.0),
			rng.randf_range(-11.0, 11.0),
			rng.randf_range(-11.0, 11.0)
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
			_engine_smoke_mat.albedo_color = Color(0.10, 0.10, 0.12, 0.74)
		else:
			_engine_smoke_mat.albedo_color = Color(0.74, 0.76, 0.80, 0.50)


func restore_all_parts() -> void:
	current_hp = max_hp
	for entry: Dictionary in _detachable_parts:
		entry["detached"] = false
		var mi: MeshInstance3D = entry["mesh"]
		if mi != null and is_instance_valid(mi):
			mi.visible = true
	if _engine_smoke_emitter != null:
		_engine_smoke_emitter.emitting = false
	_clear_all_debris()


func _get_weather_speed_factor() -> float:
	if _weather_mode == GameConfig.WeatherMode.HUJAN_LEBAT or _weather_mode == GameConfig.WeatherMode.KABUS_TEBAL:
		return 0.85
	if _weather_mode == GameConfig.WeatherMode.HUJAN_RENYAI:
		return 0.92
	return 1.0


func _set_sensors_enabled(enable: bool) -> void:
	if _sensor_active == enable:
		return
	_sensor_active = enable
	_ray_front.enabled = enable
	_hit_area.monitoring = enable


func update_lod_distance(dist_sq: float) -> void:
	if not is_active:
		return
	if dist_sq <= SENSOR_ENABLE_DIST_SQ:
		_set_sensors_enabled(true)
	elif dist_sq >= SENSOR_DISABLE_DIST_SQ:
		_set_sensors_enabled(false)


func can_demote_to_proxy() -> bool:
	return is_active and _stalled_timer <= 0.0 and current_hp >= max_hp * 0.95 and _active_debris.is_empty()


func get_proxy_state() -> Dictionary:
	return {
		"edge_idx": current_edge_idx,
		"progress": edge_progress,
		"speed": maxf(current_speed, 6.0),
		"cruise_speed": cruise_speed,
		"yaw": _current_yaw,
		"spec_idx": spec_index,
		"length": _visual_length,
		"width": _visual_width,
		"height": _visual_height,
		"color": _fallback_color,
		"speed_mult": speed_mult
	}


func spawn_on_edge(edge_idx: int, progress: float) -> void:
	if graph == null or edge_idx < 0 or edge_idx >= graph.edges.size():
		return
	var ed: Dictionary = graph.edges[edge_idx]
	var dir: Vector2 = ed["dir"]
	var init_cruise: float = float(ed["speed"]) * speed_mult * _get_weather_speed_factor() * rng.randf_range(0.86, 1.06)
	spawn_from_proxy(edge_idx, progress, init_cruise * 0.82, init_cruise, atan2(-dir.x, -dir.y))


func spawn_from_proxy(edge_idx: int, progress: float, init_speed: float, target_cruise: float, init_yaw: float) -> void:
	if graph == null or edge_idx < 0 or edge_idx >= graph.edges.size():
		return
	restore_all_parts()

	current_edge_idx = edge_idx
	edge_progress = progress
	var ed: Dictionary = graph.edges[current_edge_idx]
	var p0: Vector2 = ed["p0"]
	var dir: Vector2 = ed["dir"]
	var pos2d: Vector2 = p0 + dir * edge_progress
	cruise_speed = target_cruise if target_cruise > 1.0 else (float(ed["speed"]) * speed_mult * _get_weather_speed_factor())
	current_speed = clampf(init_speed, 0.0, cruise_speed * 1.15)
	_current_yaw = init_yaw
	_blocked_timer = 0.0
	_horn_cooldown = 0.0
	_hit_cooldown = 0.0
	_wobble_timer = 0.0
	_stalled_timer = 0.0
	_ai_tick_accum = rng.randf_range(0.0, 0.08)
	_cached_red_light = false

	global_position = Vector3(pos2d.x, 0.03, pos2d.y)
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
	_visual_pivot.rotation = Vector3.ZERO

	is_active = true
	visible = true
	set_physics_process(true)
	set_process(false)
	collision_layer = 1

	var start_close: bool = true
	if player_car != null:
		var d2: float = Vector2(player_car.global_position.x - pos2d.x, player_car.global_position.z - pos2d.y).length_squared()
		start_close = d2 <= SENSOR_DISABLE_DIST_SQ
	_sensor_active = not start_close
	_set_sensors_enabled(start_close)


func deactivate() -> void:
	is_active = false
	visible = false
	_sensor_active = false
	_ray_front.enabled = false
	_hit_area.monitoring = false
	collision_layer = 0
	if _engine_smoke_emitter != null:
		_engine_smoke_emitter.emitting = false
	if _spark_emitter != null:
		_spark_emitter.emitting = false
		_spark_emitter.global_position = POOL_PARK_POS
	_clear_all_debris()
	global_position = POOL_PARK_POS
	set_physics_process(false)
	set_process(false)


func set_player_character(ch: Node3D) -> void:
	player_character = ch


func _get_on_foot_corridor_dist() -> float:
	if player_character == null or not player_character.visible:
		return -1.0
	var rel: Vector3 = global_transform.affine_inverse() * player_character.global_position
	var half_l: float = _visual_length * 0.5
	var half_w: float = _visual_width * 0.55 + 0.72
	if absf(rel.y) > 2.4 or absf(rel.x) > half_w:
		return -1.0
	var front_d: float = -rel.z - half_l
	if front_d >= -0.75 and front_d <= _slow_distance:
		return maxf(front_d, 0.0)
	return -1.0


func _on_hit_area_body_entered(body: Node) -> void:
	if not is_active:
		return
	if (body == player_character or body.has_method("trigger_knockdown")) and body is Node3D:
		var ch_node: Node3D = body as Node3D
		if not ch_node.visible:
			return
		var car_kmh: float = current_speed * 3.6
		current_speed = 0.0
		_stalled_timer = maxf(_stalled_timer, 3.4)
		if car_kmh >= 8.0 and _hit_cooldown <= 0.0:
			_hit_cooldown = 1.8
			var fwd_vec: Vector3 = -global_transform.basis.z
			var away: Vector3 = ch_node.global_position - global_position
			away.y = 0.0
			var push_dir: Vector3 = (fwd_vec * 0.70 + (away.normalized() if away.length_squared() > 0.01 else fwd_vec) * 0.30).normalized()
			if ch_node.has_method("trigger_knockdown"):
				ch_node.call("trigger_knockdown", push_dir, maxf(car_kmh, 20.0))
			emit_signal("hit_player_on_foot", car_kmh, ch_node.global_position + Vector3(0.0, 0.9, 0.0))
			emit_signal("horn_requested", global_position)
		return

	if _hit_cooldown > 0.0:
		return
	if body == player_car and player_car != null:
		var spd: float = player_car.speed_kmh
		if spd > 14.0:
			_hit_cooldown = 1.6
			_wobble_timer = 0.85
			var dmg: float = clampf(spd * 0.72, 12.0, 85.0)
			current_hp = maxf(0.0, current_hp - dmg)
			_stalled_timer = 6.5 if current_hp <= 0.0 else 1.6
			current_speed = 0.0

			var raw_dir: Vector3 = global_position - player_car.global_position
			raw_dir.y = 0.18
			var impact_dir: Vector3 = raw_dir.normalized() if raw_dir.length_squared() > 0.01 else -player_car.global_transform.basis.z
			var hit_pos: Vector3 = (global_position + player_car.global_position) * 0.5 + Vector3(0.0, 0.85, 0.0)

			_apply_damage_visuals(spd, impact_dir, hit_pos)
			emit_signal("hit_by_player", spd, hit_pos)
			if current_hp > 0.0:
				emit_signal("horn_requested", global_position)


func _physics_process(delta: float) -> void:
	if not is_active or graph == null:
		return

	_horn_cooldown = maxf(0.0, _horn_cooldown - delta)
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	_stalled_timer = maxf(0.0, _stalled_timer - delta)
	_update_debris(delta)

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

	if _stalled_timer > 0.0:
		target_speed = 0.0
	elif _sensor_active:
		# Full near-field logic (< 95m): traffic light, front raycast, on-foot corridor & horn
		var dist_to_end: float = seg_len - edge_progress
		if dist_to_end < 11.5 and dist_to_end > 2.0 and not bool(ed["is_roundabout"]) and cruise_speed < 18.0:
			var cycle_sec: float = fmod(float(Time.get_ticks_msec()) * 0.001, 14.0)
			var is_ns: bool = absf(dir.y) > absf(dir.x)
			var red_light: bool = (is_ns and cycle_sec >= 7.0 and cycle_sec < 12.0) or ((not is_ns) and cycle_sec < 5.0)
			if red_light:
				target_speed = 0.0

		var any_blocked: bool = false
		if _ray_front.is_colliding():
			var hit_pt: Vector3 = _ray_front.get_collision_point()
			var d_hit: float = _ray_front.global_position.distance_to(hit_pt)
			var collider: Object = _ray_front.get_collider()
			if d_hit < _stop_distance:
				target_speed = 0.0
				any_blocked = true
				if (collider == player_car or collider == player_character) and _blocked_timer > 0.85 and _horn_cooldown <= 0.0:
					_horn_cooldown = 3.2
					emit_signal("horn_requested", global_position)
			elif d_hit < _slow_distance:
				var span: float = maxf(_slow_distance - _stop_distance, 1.0)
				var factor: float = clampf((d_hit - _stop_distance) / span, 0.0, 1.0)
				target_speed = minf(target_speed, cruise_speed * factor)

		var ped_d: float = _get_on_foot_corridor_dist()
		if ped_d >= 0.0:
			var ped_kd: bool = player_character != null and player_character.has_method("is_knocked_down") and bool(player_character.call("is_knocked_down"))
			var ped_stop: float = 5.8 if ped_kd else 3.6
			if ped_d < ped_stop:
				target_speed = 0.0
				any_blocked = true
				if not ped_kd and _blocked_timer > 0.85 and _horn_cooldown <= 0.0:
					_horn_cooldown = 3.2
					emit_signal("horn_requested", global_position)
			elif ped_d < _slow_distance:
				var p_span: float = maxf(_slow_distance - ped_stop, 1.0)
				var p_fac: float = clampf((ped_d - ped_stop) / p_span, 0.0, 1.0)
				target_speed = minf(target_speed, cruise_speed * p_fac)

		if any_blocked:
			_blocked_timer += delta
		else:
			_blocked_timer = 0.0
	else:
		# Mid-range LOD (95m..148m): staggered 12 Hz traffic-light check, zero raycasts!
		_blocked_timer = 0.0
		_ai_tick_accum += delta
		if _ai_tick_accum >= 0.08:
			_ai_tick_accum = 0.0
			var dist_to_end_m: float = seg_len - edge_progress
			if dist_to_end_m < 11.5 and dist_to_end_m > 2.0 and not bool(ed["is_roundabout"]) and cruise_speed < 18.0:
				var cycle_sec_m: float = fmod(float(Time.get_ticks_msec()) * 0.001, 14.0)
				var is_ns_m: bool = absf(dir.y) > absf(dir.x)
				_cached_red_light = (is_ns_m and cycle_sec_m >= 7.0 and cycle_sec_m < 12.0) or ((not is_ns_m) and cycle_sec_m < 5.0)
			else:
				_cached_red_light = false
		if _cached_red_light:
			target_speed = 0.0

	if _brake_light_mat != null:
		var is_braking_now: bool = (target_speed < current_speed - 0.8) or (current_speed < 0.8)
		if is_braking_now:
			_brake_light_mat.emission_energy_multiplier = 3.2
		elif _lights_needed:
			_brake_light_mat.emission_energy_multiplier = 1.15
		else:
			_brake_light_mat.emission_energy_multiplier = 0.22

	var accel_rate: float = 24.0 if target_speed < current_speed else 6.8
	current_speed = move_toward(current_speed, target_speed, accel_rate * delta)
	edge_progress += current_speed * delta

	if edge_progress >= seg_len:
		var overflow: float = edge_progress - seg_len
		current_edge_idx = graph.pick_next_edge(current_edge_idx, rng)
		ed = graph.edges[current_edge_idx]
		seg_len = float(ed["len"])
		p0 = ed["p0"]
		dir = ed["dir"]
		cruise_speed = float(ed["speed"]) * speed_mult * _get_weather_speed_factor() * rng.randf_range(0.86, 1.06)
		edge_progress = clampf(overflow, 0.0, seg_len * 0.5)

	var target_pos2d: Vector2 = p0 + dir * edge_progress
	var target_yaw: float = atan2(-dir.x, -dir.y)
	_current_yaw = lerp_angle(_current_yaw, target_yaw, clampf(delta * 7.5, 0.0, 1.0))

	var cur_pos2d := Vector2(global_position.x, global_position.z)
	var smooth_pos2d: Vector2 = cur_pos2d.lerp(target_pos2d, clampf(delta * 10.0, 0.0, 1.0))
	global_position = Vector3(smooth_pos2d.x, 0.03, smooth_pos2d.y)
	global_rotation = Vector3(0.0, _current_yaw, 0.0)
