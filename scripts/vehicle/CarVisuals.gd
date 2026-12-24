extends Node3D
class_name CarVisuals

signal vehicle_model_loaded(model_name: String)

@export var default_paint_color: Color = Color(0.08, 0.24, 0.62)

const TIRE_PLANT_OFFSET_Y := -0.055
const MAX_ACTIVE_DEBRIS := 10

var car: CarPhysics
var model_root: Node3D
var wheel_nodes: Array[Node3D] = [null, null, null, null]
var wheel_base_pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var wheel_base_basis: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY, Basis.IDENTITY, Basis.IDENTITY]
var wheel_spin_rad: float = 0.0
var model_flipped: bool = false
var model_uniform_scale: float = 1.0
var custom_model_yaw_deg: float = 0.0
var custom_target_length: float = 0.0
var custom_target_width: float = 0.0
var preserve_original_livery: bool = false
var _fitted_car_dims: Vector3 = Vector3(1.90, 1.40, 4.40)
var current_model_name: String = "Kenderaan Tersuai"

var body_mesh_nodes: Array[MeshInstance3D] = []
var tail_light_root: Node3D
var brake_light_mat: StandardMaterial3D
var reverse_light_mat: StandardMaterial3D
var head_spot: SpotLight3D
var manual_headlights_override: int = -1 # -1 = auto by weather, 0 = forced off, 1 = forced on
var blob_shadow: MeshInstance3D
var blob_shadow_mat: StandardMaterial3D
var smoke_emitters: Array[CPUParticles3D] = []
var smoke_enabled: bool = true
var _shadow_enabled_by_gfx: bool = true

# Universal Detachable Crash Parts & Damage VFX
var _detachable_parts: Array[Dictionary] = []
var _active_debris: Array[Dictionary] = []
var _spark_emitter: CPUParticles3D
var _engine_smoke_emitter: CPUParticles3D
var _engine_smoke_mat: StandardMaterial3D
var _shard_mesh: BoxMesh
var _shard_mat: StandardMaterial3D
var _debris_phys_mat: PhysicsMaterial
var _crash_rng := RandomNumberGenerator.new()


func _ready() -> void:
	car = get_parent() as CarPhysics
	_crash_rng.seed = 20261211

	_setup_blob_shadow()
	_setup_head_spot()
	_setup_drift_smoke()
	_setup_damage_vfx()

	if car != null:
		car.vehicle_impacted.connect(_on_vehicle_impacted)
		car.vehicle_repaired.connect(restore_all_parts)

	_apply_graphics_settings(GameConfig.settings)
	GameConfig.settings_changed.connect(_apply_graphics_settings)


func _apply_graphics_settings(cfg: Dictionary) -> void:
	var quality: int = int(cfg.get("graphics_quality", 1))
	var w_mode: int = int(cfg.get("weather_mode", GameConfig.WeatherMode.PETANG))
	smoke_enabled = quality >= 1
	if not smoke_enabled:
		for p: CPUParticles3D in smoke_emitters:
			p.emitting = false

	# Auto-activate headlights in night/midnight/fog/rain, or respect Fasa U2 manual toggle
	if head_spot != null:
		var need_lights: bool = GameConfig.should_headlights_be_on(w_mode)
		var auto_on: bool = need_lights or (quality >= 2 and w_mode == GameConfig.WeatherMode.PETANG)
		if manual_headlights_override == 1:
			head_spot.visible = true
		elif manual_headlights_override == 0:
			head_spot.visible = false
		else:
			head_spot.visible = auto_on
		if w_mode == GameConfig.WeatherMode.TENGAH_MALAM:
			head_spot.light_energy = 4.6
			head_spot.spot_range = 68.0
			head_spot.spot_angle = 44.0
		elif w_mode == GameConfig.WeatherMode.MALAM:
			head_spot.light_energy = 3.5
			head_spot.spot_range = 56.0
			head_spot.spot_angle = 40.0
		elif need_lights:
			head_spot.light_energy = 2.6
			head_spot.spot_range = 46.0
			head_spot.spot_angle = 38.0
		elif manual_headlights_override == 1:
			head_spot.light_energy = 2.8
			head_spot.spot_range = 46.0
			head_spot.spot_angle = 38.0
		else:
			head_spot.light_energy = 1.8
			head_spot.spot_range = 34.0
			head_spot.spot_angle = 34.0

	_shadow_enabled_by_gfx = true
	if blob_shadow != null:
		blob_shadow.visible = _shadow_enabled_by_gfx
	if blob_shadow_mat != null:
		blob_shadow_mat.albedo_color.a = 0.92 if quality < 2 else 0.55


func is_headlights_on() -> bool:
	return head_spot != null and head_spot.visible


func toggle_headlights() -> bool:
	var next_on: bool = not is_headlights_on()
	manual_headlights_override = 1 if next_on else 0
	_apply_graphics_settings(GameConfig.settings)
	return next_on


func get_vehicle_display_label() -> String:
	return current_model_name


func load_vehicle_by_path(path: String) -> void:
	_clear_current_model()

	if path != "" and ResourceLoader.exists(path):
		var packed: Resource = ResourceLoader.load(path)
		if packed is PackedScene:
			var inst: Node3D = (packed as PackedScene).instantiate() as Node3D
			if inst != null:
				model_root = inst
				add_child(model_root)
				current_model_name = path.get_base_dir().get_file()
				if current_model_name == "":
					current_model_name = path.get_file().get_basename()
				_fit_and_bind_vehicle_model(model_root)
				emit_signal("vehicle_model_loaded", current_model_name)
				return

	current_model_name = "Sedan Sandaran"
	_build_fallback_sedan()
	emit_signal("vehicle_model_loaded", current_model_name)


func apply_garage_config(cfg: Dictionary) -> void:
	custom_model_yaw_deg = float(cfg.get("model_yaw_deg", 0.0))
	custom_target_length = float(cfg.get("target_length", 0.0))
	custom_target_width = float(cfg.get("target_width", 0.0))
	preserve_original_livery = bool(cfg.get("use_original_livery", false))
	var mpath: String = str(cfg.get("model_path", ""))
	load_vehicle_by_path(mpath)
	var col: Color = cfg.get("color", default_paint_color)
	var met: float = float(cfg.get("metallic", 0.45))
	var rgh: float = float(cfg.get("roughness", 0.28))
	var v_idx: int = int(cfg.get("vinyl_idx", 0))
	var v_col: Color = cfg.get("vinyl_color", Color(0.95, 0.96, 0.98))
	apply_paint_and_vinyl(preserve_original_livery, col, met, rgh, v_idx, v_col)


func _clear_current_model() -> void:
	_clear_all_debris()
	_detachable_parts.clear()
	if model_root != null and is_instance_valid(model_root):
		model_root.queue_free()
	model_root = null
	if tail_light_root != null and is_instance_valid(tail_light_root):
		tail_light_root.queue_free()
	tail_light_root = null
	wheel_nodes = [null, null, null, null]
	wheel_base_pos = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	wheel_base_basis = [Basis.IDENTITY, Basis.IDENTITY, Basis.IDENTITY, Basis.IDENTITY]
	body_mesh_nodes.clear()
	model_flipped = false
	model_uniform_scale = 1.0


func _get_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _compute_merged_aabb(root: Node3D) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	var has_bounds: bool = false
	var merged := AABB()
	var unit_steps: Array[float] = [0.0, 1.0]

	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var local_box: AABB = mi.get_aabb()
		if local_box.size.length_squared() < 0.0001:
			continue
		var xf: Transform3D = _get_relative_transform(mi, self)
		for cx: float in unit_steps:
			for cy: float in unit_steps:
				for cz: float in unit_steps:
					var corner: Vector3 = local_box.position + Vector3(
						local_box.size.x * cx,
						local_box.size.y * cy,
						local_box.size.z * cz
					)
					var p: Vector3 = xf * corner
					if not has_bounds:
						merged = AABB(p, Vector3.ZERO)
						has_bounds = true
					else:
						merged = merged.expand(p)
	return merged


func _collect_exterior_paint_meshes(root: Node3D, out_list: Array[MeshInstance3D]) -> void:
	var all_m: Array[MeshInstance3D] = []
	_collect_meshes(root, all_m)
	var paint_tagged: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in all_m:
		var tags: String = _get_hierarchy_tags(mi, root)
		if "paint" in tags or "carpaint" in tags or "carskin" in tags or "color.004" in tags or "material.002" in tags:
			if not ("glass" in tags or "window" in tags or "tire" in tags or "tyre" in tags or "wheel" in tags or "rim" in tags or "carpaint_black" in tags or "regpaintblack" in tags):
				paint_tagged.append(mi)
	if paint_tagged.size() > 0:
		out_list.append_array(paint_tagged)
	else:
		for mi: MeshInstance3D in all_m:
			var tags: String = _get_hierarchy_tags(mi, root)
			if not ("glass" in tags or "window" in tags or "tire" in tags or "tyre" in tags or "wheel" in tags or "rotor" in tags or "interior" in tags or "light" in tags or "lamp" in tags or "chrome" in tags or "offroad" in tags or "regpaintblack" in tags):
				out_list.append(mi)


func _fit_and_bind_vehicle_model(root: Node3D) -> void:
	root.position = Vector3.ZERO
	root.rotation = Vector3.ZERO
	root.scale = Vector3.ONE

	if absf(custom_model_yaw_deg) > 0.1:
		root.rotation.y = deg_to_rad(custom_model_yaw_deg)
		model_flipped = absf(wrapf(custom_model_yaw_deg, -180.0, 180.0)) > 90.0

	var raw_aabb: AABB = _compute_merged_aabb(root)
	var raw_size: Vector3 = raw_aabb.size
	if raw_size.z > 0.001 and raw_size.x > 0.001:
		var target_len: float = custom_target_length if custom_target_length > 0.1 else 4.35
		var target_wid: float = custom_target_width if custom_target_width > 0.1 else 1.95
		var scale_len: float = target_len / raw_size.z
		var scale_wid: float = target_wid / raw_size.x
		model_uniform_scale = clampf(minf(scale_len, scale_wid), 0.004, 150.0)
	else:
		model_uniform_scale = 1.0

	root.scale = Vector3(model_uniform_scale, model_uniform_scale, model_uniform_scale)

	var center_x: float = (raw_aabb.position.x + raw_size.x * 0.5) * model_uniform_scale
	var center_z: float = (raw_aabb.position.z + raw_size.z * 0.5) * model_uniform_scale
	var bottom_y: float = raw_aabb.position.y * model_uniform_scale
	root.position = Vector3(-center_x, -bottom_y + TIRE_PLANT_OFFSET_Y, -center_z)

	_collect_exterior_paint_meshes(root, body_mesh_nodes)

	var final_w: float = raw_size.x * model_uniform_scale
	var final_h: float = raw_size.y * model_uniform_scale
	var final_l: float = raw_size.z * model_uniform_scale
	_fitted_car_dims = Vector3(final_w, final_h, final_l)
	_fit_blob_shadow_to_car(final_w, final_l)
	_build_flush_tail_lights(final_w, final_h, final_l)
	_position_head_spot(final_h, final_l)
	_position_smoke_emitters(final_w, final_l)
	_position_engine_smoke(final_h, final_l)
	_build_detachable_parts_list(root, final_w, final_l)


func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out_list)


# --- Universal Detachable Crash Parts System (Works for ALL Vehicles) ---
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
	if part_len < car_l * 0.34 and world_vol < 1.2:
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
		var xf: Transform3D = _get_relative_transform(mi, self)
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
		var xf: Transform3D = _get_relative_transform(mi, self)
		var span_z: float = maxf(lb.size.x * xf.basis.x.length(), lb.size.z * xf.basis.z.length())
		if span_z > car_l * 0.90 and float(entry["vol"]) > core_vol * 0.65:
			continue
		_detachable_parts.append(entry)


func _setup_damage_vfx() -> void:
	_debris_phys_mat = PhysicsMaterial.new()
	_debris_phys_mat.bounce = 0.28
	_debris_phys_mat.friction = 0.72

	_shard_mat = StandardMaterial3D.new()
	_shard_mat.albedo_color = Color(0.55, 0.58, 0.64)
	_shard_mat.metallic = 0.75
	_shard_mat.roughness = 0.35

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
	_spark_emitter.amount = 14
	_spark_emitter.lifetime = 0.42
	_spark_emitter.one_shot = true
	_spark_emitter.explosiveness = 0.92
	_spark_emitter.emitting = false
	_spark_emitter.direction = Vector3(0.0, 1.0, 0.0)
	_spark_emitter.spread = 75.0
	_spark_emitter.gravity = Vector3(0.0, -14.0, 0.0)
	_spark_emitter.initial_velocity_min = 3.5
	_spark_emitter.initial_velocity_max = 8.5
	_spark_emitter.top_level = true
	add_child(_spark_emitter)

	_engine_smoke_mat = StandardMaterial3D.new()
	_engine_smoke_mat.albedo_color = Color(0.75, 0.78, 0.82, 0.52)
	_engine_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_engine_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var es_mesh := SphereMesh.new()
	es_mesh.radius = 0.26
	es_mesh.height = 0.52
	es_mesh.radial_segments = 5
	es_mesh.rings = 3
	es_mesh.material = _engine_smoke_mat

	_engine_smoke_emitter = CPUParticles3D.new()
	_engine_smoke_emitter.position = Vector3(0.0, 1.05, -1.6)
	_engine_smoke_emitter.mesh = es_mesh
	_engine_smoke_emitter.amount = 10
	_engine_smoke_emitter.lifetime = 0.75
	_engine_smoke_emitter.emitting = false
	_engine_smoke_emitter.direction = Vector3(0.0, 1.0, 0.35)
	_engine_smoke_emitter.spread = 28.0
	_engine_smoke_emitter.gravity = Vector3(0.0, 2.2, 0.0)
	_engine_smoke_emitter.initial_velocity_min = 1.0
	_engine_smoke_emitter.initial_velocity_max = 2.2
	_engine_smoke_emitter.scale_amount_min = 0.6
	_engine_smoke_emitter.scale_amount_max = 1.8
	add_child(_engine_smoke_emitter)


func _position_engine_smoke(car_h: float, car_l: float) -> void:
	if _engine_smoke_emitter == null:
		return
	var ey: float = clampf(car_h * 0.55, 0.85, 1.75)
	var ez: float = -clampf(car_l * 0.38, 1.25, 3.00)
	_engine_smoke_emitter.position = Vector3(0.0, ey, ez)


func _on_vehicle_impacted(impact_kmh: float, impact_dir: Vector3, world_pos: Vector3) -> void:
	if car == null:
		return

	if _spark_emitter != null and smoke_enabled:
		_spark_emitter.global_position = world_pos
		_spark_emitter.restart()
		_spark_emitter.emitting = true

	# Fasa D1: Light scrapes (<38 km/h while HP > 50%) emit sparks + 1 shard without detaching body panels
	if impact_kmh < 38.0 and car.vehicle_health > 50.0:
		_spawn_procedural_shards(world_pos, impact_kmh, impact_dir, 1)
		return

	var max_tier: int = 1
	var parts_to_drop: int = 1
	var shards_to_spawn: int = 2
	if impact_kmh >= 78.0 or car.vehicle_health <= 25.0:
		max_tier = 3
		parts_to_drop = 2
		shards_to_spawn = 3
	elif impact_kmh >= 58.0 or car.vehicle_health <= 50.0:
		max_tier = 2
		parts_to_drop = 1 if impact_kmh < 68.0 else 2
		shards_to_spawn = 2

	var local_hit_dir: Vector3 = (car.global_transform.basis.inverse() * impact_dir).normalized()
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
			var score: float = side_align * 2.2 - float(tier) * 0.85 + _crash_rng.randf_range(-0.35, 0.35)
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
	var rot_basis: Basis = src_gxf.basis.orthonormalized()
	var world_center: Vector3 = src_gxf * local_center

	var w_ext: Vector3 = Vector3(
		clampf(lb.size.x * sx, 0.22, 2.2),
		clampf(lb.size.y * sy, 0.16, 1.8),
		clampf(lb.size.z * sz, 0.22, 2.4)
	)

	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = clampf(w_ext.x * w_ext.y * w_ext.z * 26.0, 5.0, 85.0)
	rb.physics_material_override = _debris_phys_mat
	rb.linear_damp = 0.18
	rb.angular_damp = 0.25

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
	rb.global_transform = Transform3D(rot_basis, world_center + Vector3(0.0, 0.08, 0.0))

	var launch_spd: float = clampf(impact_kmh * 0.12, 3.0, 12.0)
	var scatter := Vector3(
		_crash_rng.randf_range(-1.0, 1.0),
		0.0,
		_crash_rng.randf_range(-1.0, 1.0)
	).normalized()
	var base_vel: Vector3 = car.linear_velocity * 0.55 if car != null else Vector3.ZERO
	rb.linear_velocity = base_vel + (impact_dir * 0.55 + scatter * 0.45) * launch_spd + Vector3(0.0, _crash_rng.randf_range(2.8, 5.8), 0.0)
	rb.angular_velocity = Vector3(
		_crash_rng.randf_range(-7.5, 7.5),
		_crash_rng.randf_range(-7.5, 7.5),
		_crash_rng.randf_range(-7.5, 7.5)
	)

	_register_debris(rb, 6.5)


func _spawn_procedural_shards(world_pos: Vector3, impact_kmh: float, impact_dir: Vector3, count: int) -> void:
	var root_parent: Node = get_tree().current_scene
	if root_parent == null:
		return
	var launch_spd: float = clampf(impact_kmh * 0.14, 3.5, 13.0)
	for _i in range(count):
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		rb.mass = 2.5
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
			_crash_rng.randf_range(-0.6, 0.6),
			_crash_rng.randf_range(0.1, 0.7),
			_crash_rng.randf_range(-0.6, 0.6)
		)
		rb.global_position = world_pos + jitter
		var scatter := Vector3(
			_crash_rng.randf_range(-1.0, 1.0),
			0.0,
			_crash_rng.randf_range(-1.0, 1.0)
		).normalized()
		var base_vel: Vector3 = car.linear_velocity * 0.45 if car != null else Vector3.ZERO
		rb.linear_velocity = base_vel + (impact_dir * 0.4 + scatter * 0.6) * launch_spd + Vector3(0.0, _crash_rng.randf_range(2.5, 6.2), 0.0)
		rb.angular_velocity = Vector3(
			_crash_rng.randf_range(-12.0, 12.0),
			_crash_rng.randf_range(-12.0, 12.0),
			_crash_rng.randf_range(-12.0, 12.0)
		)
		_register_debris(rb, 4.2)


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


func restore_all_parts() -> void:
	for entry: Dictionary in _detachable_parts:
		entry["detached"] = false
		var mi: MeshInstance3D = entry["mesh"]
		if mi != null and is_instance_valid(mi):
			mi.visible = true
	if _engine_smoke_emitter != null:
		_engine_smoke_emitter.emitting = false


func _update_debris_and_damage_vfx(delta: float) -> void:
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

	if _engine_smoke_emitter != null and car != null:
		if not smoke_enabled or car.vehicle_health > 59.0:
			_engine_smoke_emitter.emitting = false
		else:
			_engine_smoke_emitter.emitting = true
			if _engine_smoke_mat != null:
				if car.vehicle_health <= 0.0:
					_engine_smoke_mat.albedo_color = Color(0.06, 0.06, 0.07, 0.84)
					_engine_smoke_emitter.scale_amount_max = 2.4
				elif car.vehicle_health <= 25.0:
					_engine_smoke_mat.albedo_color = Color(0.12, 0.12, 0.14, 0.72)
					_engine_smoke_emitter.scale_amount_max = 2.0
				else:
					_engine_smoke_mat.albedo_color = Color(0.76, 0.78, 0.82, 0.48)
					_engine_smoke_emitter.scale_amount_max = 1.6


func _build_fallback_sedan() -> void:
	model_root = Node3D.new()
	model_root.name = "FallbackSedan"
	add_child(model_root)

	var paint_mat := StandardMaterial3D.new()
	paint_mat.albedo_color = default_paint_color
	paint_mat.metallic = 0.50
	paint_mat.roughness = 0.30

	var body := MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(1.82, 0.58, 4.00)
	body.mesh = body_box
	body.position = Vector3(0.0, 0.56, 0.0)
	body.material_override = paint_mat
	model_root.add_child(body)
	body_mesh_nodes.append(body)

	var cabin := MeshInstance3D.new()
	var cabin_box := BoxMesh.new()
	cabin_box.size = Vector3(1.52, 0.48, 1.98)
	cabin.mesh = cabin_box
	cabin.position = Vector3(0.0, 1.06, 0.12)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.07, 0.10, 0.16)
	glass_mat.roughness = 0.18
	cabin.material_override = glass_mat
	model_root.add_child(cabin)

	var wheel_positions: Array[Vector3] = [
		Vector3(-0.86, 0.30, -1.25),
		Vector3(0.86, 0.30, -1.25),
		Vector3(-0.86, 0.30, 1.25),
		Vector3(0.86, 0.30, 1.25)
	]
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.10, 0.10, 0.12)
	tire_mat.roughness = 0.88

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.78, 0.82, 0.88)
	rim_mat.metallic = 0.65
	rim_mat.roughness = 0.28

	for i in range(4):
		var pivot := Node3D.new()
		pivot.position = wheel_positions[i]
		model_root.add_child(pivot)

		var tire := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.32
		cyl.bottom_radius = 0.32
		cyl.height = 0.24
		cyl.radial_segments = 12
		tire.mesh = cyl
		tire.rotation.z = PI * 0.5
		tire.material_override = tire_mat
		pivot.add_child(tire)

		var rim := MeshInstance3D.new()
		var rcyl := CylinderMesh.new()
		rcyl.top_radius = 0.18
		rcyl.bottom_radius = 0.18
		rcyl.height = 0.26
		rcyl.radial_segments = 10
		rim.mesh = rcyl
		rim.rotation.z = PI * 0.5
		rim.material_override = rim_mat
		pivot.add_child(rim)

		wheel_nodes[i] = pivot
		wheel_base_pos[i] = pivot.position
		wheel_base_basis[i] = pivot.transform.basis

	model_root.position.y = TIRE_PLANT_OFFSET_Y
	_fit_blob_shadow_to_car(1.82, 4.00)
	_build_flush_tail_lights(1.82, 1.32, 4.00)
	_position_head_spot(1.32, 4.00)
	_position_smoke_emitters(1.82, 4.00)
	_position_engine_smoke(1.32, 4.00)


func _build_flush_tail_lights(car_w: float, car_h: float, car_l: float) -> void:
	tail_light_root = Node3D.new()
	tail_light_root.name = "FlushTailLights"
	add_child(tail_light_root)

	brake_light_mat = StandardMaterial3D.new()
	brake_light_mat.albedo_color = Color(0.65, 0.05, 0.05)
	brake_light_mat.emission_enabled = true
	brake_light_mat.emission = Color(1.0, 0.08, 0.05)
	brake_light_mat.emission_energy_multiplier = 0.35

	var rear_z: float = car_l * 0.5 + 0.015
	var lamp_y: float = clampf(car_h * 0.36, 0.38, 0.88)
	var lamp_x: float = car_w * 0.34
	var sides: Array[float] = [-1.0, 1.0]

	for side: float in sides:
		var tail := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(car_w * 0.20, 0.10, 0.04)
		tail.mesh = tbox
		tail.position = Vector3(side * lamp_x, lamp_y, rear_z)
		tail.material_override = brake_light_mat
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tail_light_root.add_child(tail)

	reverse_light_mat = StandardMaterial3D.new()
	reverse_light_mat.albedo_color = Color(0.85, 0.85, 0.85)
	reverse_light_mat.emission_enabled = true
	reverse_light_mat.emission = Color(1.0, 1.0, 1.0)
	reverse_light_mat.emission_energy_multiplier = 0.0

	var rev := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(car_w * 0.18, 0.07, 0.04)
	rev.mesh = rbox
	rev.position = Vector3(0.0, lamp_y, rear_z + 0.005)
	rev.material_override = reverse_light_mat
	rev.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail_light_root.add_child(rev)


func _setup_head_spot() -> void:
	head_spot = SpotLight3D.new()
	head_spot.position = Vector3(0.0, 0.82, -2.20)
	head_spot.rotation_degrees = Vector3(-5.0, 0.0, 0.0)
	head_spot.light_color = Color(1.0, 0.96, 0.85)
	head_spot.light_energy = 2.6
	head_spot.spot_range = 48.0
	head_spot.spot_angle = 38.0
	head_spot.shadow_enabled = false
	head_spot.visible = false
	add_child(head_spot)


func _position_head_spot(car_h: float, car_l: float) -> void:
	if head_spot == null:
		return
	var hy: float = clampf(car_h * 0.42, 0.68, 1.25)
	var hz: float = -(car_l * 0.5 + 0.08)
	head_spot.position = Vector3(0.0, hy, hz)


func _setup_blob_shadow() -> void:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var wheel_uvs: Array[Vector2] = [
		Vector2(-0.62, -0.56),
		Vector2(0.62, -0.56),
		Vector2(-0.62, 0.56),
		Vector2(0.62, 0.56)
	]

	for y in range(sz):
		for x in range(sz):
			var nx: float = (float(x) / float(sz - 1)) * 2.0 - 1.0
			var ny: float = (float(y) / float(sz - 1)) * 2.0 - 1.0
			var qx: float = maxf(absf(nx) - 0.56, 0.0)
			var qy: float = maxf(absf(ny) - 0.62, 0.0)
			var box_d: float = sqrt(qx * qx + qy * qy)
			var body_alpha: float = clampf(1.0 - smoothstep(0.04, 0.34, box_d), 0.0, 1.0) * 0.72

			var tire_alpha: float = 0.0
			for wu: Vector2 in wheel_uvs:
				var dx: float = (nx - wu.x) * 1.45
				var dy: float = (ny - wu.y) * 1.15
				var wd: float = sqrt(dx * dx + dy * dy)
				tire_alpha = maxf(tire_alpha, clampf(1.0 - smoothstep(0.05, 0.24, wd), 0.0, 1.0) * 0.90)

			var alpha: float = clampf(maxf(body_alpha, tire_alpha), 0.0, 0.92)
			img.set_pixel(x, y, Color(0.01, 0.01, 0.02, alpha))

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	blob_shadow_mat = StandardMaterial3D.new()
	blob_shadow_mat.albedo_texture = tex
	blob_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blob_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blob_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	blob_shadow = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.05, 4.05)
	blob_shadow.mesh = plane
	blob_shadow.material_override = blob_shadow_mat
	blob_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob_shadow.top_level = true
	add_child(blob_shadow)


func _fit_blob_shadow_to_car(car_w: float, car_l: float) -> void:
	if blob_shadow == null:
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(car_w * 1.10, car_l * 1.04)
	blob_shadow.mesh = plane


func _setup_drift_smoke() -> void:
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.86, 0.88, 0.92, 0.48)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.22
	smoke_mesh.height = 0.44
	smoke_mesh.radial_segments = 5
	smoke_mesh.rings = 3
	smoke_mesh.material = smoke_mat

	var smoke_xs: Array[float] = [-0.78, 0.78]
	for x_off: float in smoke_xs:
		var p := CPUParticles3D.new()
		p.position = Vector3(x_off, 0.14, 1.25)
		p.mesh = smoke_mesh
		p.amount = 8
		p.lifetime = 0.48
		p.emitting = false
		p.direction = Vector3(0.0, 1.0, 0.4)
		p.spread = 24.0
		p.gravity = Vector3(0.0, 1.0, 0.0)
		p.initial_velocity_min = 0.7
		p.initial_velocity_max = 1.5
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.4
		add_child(p)
		smoke_emitters.append(p)


func _position_smoke_emitters(car_w: float, car_l: float) -> void:
	if smoke_emitters.size() < 2:
		return
	var sx: float = clampf(car_w * 0.42, 0.55, 1.05)
	var sz: float = clampf(car_l * 0.32, 0.85, 2.35)
	smoke_emitters[0].position = Vector3(-sx, 0.14, sz)
	smoke_emitters[1].position = Vector3(sx, 0.14, sz)


func apply_paint(color: Color, metallic: float = 0.45, roughness: float = 0.28) -> void:
	apply_paint_and_vinyl(false, color, metallic, roughness, 0, Color(0.95, 0.96, 0.98))


func apply_paint_and_vinyl(use_orig: bool, color: Color, metallic: float, roughness: float, vinyl_idx: int, vinyl_col: Color) -> void:
	if _shard_mat != null and not use_orig:
		_shard_mat.albedo_color = color
	CarDatabase.apply_paint_and_vinyl_to_meshes(
		body_mesh_nodes,
		self,
		_fitted_car_dims,
		use_orig,
		color,
		metallic,
		roughness,
		vinyl_idx,
		vinyl_col
	)


func _update_grounded_shadow(delta: float) -> void:
	if blob_shadow == null or not _shadow_enabled_by_gfx or car == null:
		return

	if car.grounded_wheels >= 1:
		var sum_pos := Vector3.ZERO
		var sum_nrm := Vector3.ZERO
		var cnt: int = 0
		for i in range(4):
			if car.wheel_grounded[i]:
				sum_pos += car.wheel_contact_points[i]
				sum_nrm += car.wheel_contact_normals[i]
				cnt += 1
		var avg_y: float = (sum_pos.y / float(cnt)) if cnt > 0 else car.global_position.y
		var nrm: Vector3 = (sum_nrm / float(cnt)).normalized() if cnt > 0 else Vector3.UP
		if nrm.length_squared() < 0.2:
			nrm = Vector3.UP

		var fwd: Vector3 = -car.global_transform.basis.z
		var proj_fwd: Vector3 = (fwd - nrm * fwd.dot(nrm)).normalized()
		if proj_fwd.length_squared() < 0.1:
			proj_fwd = Vector3.FORWARD
		var right: Vector3 = proj_fwd.cross(nrm).normalized()

		blob_shadow.global_position = Vector3(car.global_position.x, avg_y + 0.025, car.global_position.z)
		blob_shadow.global_transform.basis = Basis(right, nrm, -proj_fwd)
		blob_shadow.visible = true
		var target_a: float = 0.92 if int(GameConfig.get_setting("graphics_quality", 1)) < 2 else 0.55
		blob_shadow_mat.albedo_color.a = move_toward(blob_shadow_mat.albedo_color.a, target_a, delta * 5.0)
	else:
		blob_shadow.global_position = Vector3(car.global_position.x, maxf(car.global_position.y - 0.35, 0.03), car.global_position.z)
		blob_shadow_mat.albedo_color.a = move_toward(blob_shadow_mat.albedo_color.a, 0.12, delta * 5.0)


func _process(delta: float) -> void:
	if car == null:
		return

	var spin_dir: float = 1.0 if model_flipped else -1.0
	wheel_spin_rad = fmod(wheel_spin_rad + (car.forward_speed / maxf(car.wheel_radius, 0.1)) * delta * spin_dir, TAU)
	var inv_scale_y: float = 1.0 / maxf(model_uniform_scale, 0.1)

	for i in range(4):
		var wn: Node3D = wheel_nodes[i]
		if wn == null or not is_instance_valid(wn):
			continue
		var steer_y: float = car.current_steer_rad if i < 2 else 0.0
		var rot_steer := Basis(Vector3.UP, steer_y)
		var rot_spin := Basis(Vector3.RIGHT, wheel_spin_rad)
		wn.transform.basis = rot_steer * rot_spin * wheel_base_basis[i]

		var susp_world: float = clampf((car.wheel_compression[i] - 0.27) * 0.11, -0.04, 0.05)
		wn.position = Vector3(
			wheel_base_pos[i].x,
			wheel_base_pos[i].y + susp_world * inv_scale_y,
			wheel_base_pos[i].z
		)

	_update_grounded_shadow(delta)
	_update_debris_and_damage_vfx(delta)

	if brake_light_mat != null:
		brake_light_mat.emission_energy_multiplier = 3.2 if car.is_braking_visual else 0.35
	if reverse_light_mat != null:
		reverse_light_mat.emission_energy_multiplier = 2.2 if car.is_reversing_visual else 0.0

	var emit_smoke: bool = smoke_enabled and (car.is_drifting or (car.input_handbrake and car.speed_kmh > 18.0 and car.grounded_wheels >= 2))
	for p: CPUParticles3D in smoke_emitters:
		p.emitting = emit_smoke
