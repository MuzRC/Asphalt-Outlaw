extends Node3D
class_name CarVisuals

signal vehicle_model_loaded(model_name: String, index: int, total_count: int)

@export var default_paint_color: Color = Color(0.08, 0.24, 0.62)

var car: CarPhysics
var model_root: Node3D
var wheel_nodes: Array[Node3D] = [null, null, null, null] # FL, FR, RL, RR
var wheel_base_pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var wheel_base_basis: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY, Basis.IDENTITY, Basis.IDENTITY]
var wheel_spin_rad: float = 0.0
var model_flipped: bool = false
var model_uniform_scale: float = 1.0

var available_vehicles: Array[String] = []
var current_vehicle_idx: int = 0
var current_model_name: String = "Fallback Sedan"

var body_mesh_nodes: Array[MeshInstance3D] = []
var tail_light_root: Node3D
var brake_light_mat: StandardMaterial3D
var reverse_light_mat: StandardMaterial3D
var head_spot: SpotLight3D
var blob_shadow: MeshInstance3D
var blob_shadow_mat: StandardMaterial3D
var smoke_emitters: Array[CPUParticles3D] = []
var smoke_enabled: bool = true


func _ready() -> void:
	car = get_parent() as CarPhysics
	available_vehicles = GameConfig.get_kenney_vehicle_paths()
	current_vehicle_idx = int(GameConfig.get_setting("selected_vehicle_idx", 0))
	if available_vehicles.size() > 0:
		current_vehicle_idx = posmod(current_vehicle_idx, available_vehicles.size())

	_setup_blob_shadow()
	_setup_head_spot()
	_setup_drift_smoke()
	load_vehicle_by_index(current_vehicle_idx)

	_apply_graphics_settings(GameConfig.settings)
	GameConfig.settings_changed.connect(_apply_graphics_settings)


func _apply_graphics_settings(cfg: Dictionary) -> void:
	var quality := int(cfg.get("graphics_quality", 1))
	smoke_enabled = quality >= 1
	if not smoke_enabled:
		for p in smoke_emitters:
			p.emitting = false
	if head_spot != null:
		head_spot.visible = (quality >= 2)
	if blob_shadow != null:
		# Use ultra-cheap blob shadow on Low/Medium, hide when realtime directional shadow is active on High
		blob_shadow.visible = (quality < 2)


func cycle_vehicle_model(step: int) -> String:
	if available_vehicles.is_empty():
		return current_model_name
	current_vehicle_idx = posmod(current_vehicle_idx + step, available_vehicles.size())
	load_vehicle_by_index(current_vehicle_idx)
	GameConfig.set_setting("selected_vehicle_idx", current_vehicle_idx, true)
	return current_model_name


func get_vehicle_display_label() -> String:
	if available_vehicles.is_empty():
		return "Fallback Sedan (Lokal)"
	return "%d/%d: %s" % [current_vehicle_idx + 1, available_vehicles.size(), current_model_name]


func load_vehicle_by_index(idx: int) -> void:
	_clear_current_model()

	if available_vehicles.size() > 0:
		current_vehicle_idx = posmod(idx, available_vehicles.size())
		var path := available_vehicles[current_vehicle_idx]
		if ResourceLoader.exists(path):
			var packed = ResourceLoader.load(path)
			if packed is PackedScene:
				var inst := packed.instantiate() as Node3D
				if inst != null:
					model_root = inst
					add_child(model_root)
					current_model_name = path.get_file().get_basename()
					_fit_and_bind_kenney_model(model_root)
					emit_signal("vehicle_model_loaded", current_model_name, current_vehicle_idx, available_vehicles.size())
					return

	current_model_name = "Fallback Sedan"
	_build_fallback_sedan()
	emit_signal("vehicle_model_loaded", current_model_name, 0, 1)


func _clear_current_model() -> void:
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
	var has_bounds := false
	var merged := AABB()

	for mi in meshes:
		if mi.mesh == null:
			continue
		var local_box := mi.get_aabb()
		if local_box.size.length_squared() < 0.0001:
			continue
		var xf := _get_relative_transform(mi, self)
		for cx in [0.0, 1.0]:
			for cy in [0.0, 1.0]:
				for cz in [0.0, 1.0]:
					var corner := local_box.position + Vector3(
						local_box.size.x * cx,
						local_box.size.y * cy,
						local_box.size.z * cz
					)
					var p := xf * corner
					if not has_bounds:
						merged = AABB(p, Vector3.ZERO)
						has_bounds = true
					else:
						merged = merged.expand(p)
	return merged


func _fit_and_bind_kenney_model(root: Node3D) -> void:
	root.position = Vector3.ZERO
	root.rotation = Vector3.ZERO
	root.scale = Vector3.ONE

	var fl := _find_node_ci(root, "wheel-front-left")
	var fr := _find_node_ci(root, "wheel-front-right")
	var rl := _find_node_ci(root, "wheel-back-left")
	var rr := _find_node_ci(root, "wheel-back-right")

	# Auto-orient Kenney model so front wheels face Godot -Z forward
	if fl != null and rl != null:
		var fl_pos := _get_relative_transform(fl, root).origin
		var rl_pos := _get_relative_transform(rl, root).origin
		if fl_pos.z > rl_pos.z:
			root.rotation.y = PI
			model_flipped = true

	# Measure exact unscaled AABB after orientation flip
	var raw_aabb := _compute_merged_aabb(root)
	var raw_size := raw_aabb.size
	if raw_size.z > 0.1 and raw_size.x > 0.1:
		var scale_len := 3.90 / raw_size.z
		var scale_wid := 1.92 / raw_size.x
		model_uniform_scale = clampf(minf(scale_len, scale_wid), 0.75, 2.8)
	else:
		model_uniform_scale = 1.45

	root.scale = Vector3(model_uniform_scale, model_uniform_scale, model_uniform_scale)

	# Align centered X/Z and pin bottom of tires to EXACT y = 0.0 (zero floating!)
	var center_x := (raw_aabb.position.x + raw_size.x * 0.5) * model_uniform_scale
	var center_z := (raw_aabb.position.z + raw_size.z * 0.5) * model_uniform_scale
	var bottom_y := raw_aabb.position.y * model_uniform_scale
	root.position = Vector3(-center_x, -bottom_y, -center_z)

	# Bind wheels safely (preserve original base position & basis)
	wheel_nodes = [fl, fr, rl, rr]
	for i in range(4):
		var wn := wheel_nodes[i]
		if wn != null:
			wheel_base_pos[i] = wn.position
			wheel_base_basis[i] = wn.transform.basis

	var body_node := _find_node_ci(root, "body")
	if body_node != null:
		_collect_meshes(body_node, body_mesh_nodes)
	else:
		_collect_meshes(root, body_mesh_nodes)

	# Build sleek, flush AABB-fitted brake/reverse light strips (no floating boxes, shadows OFF)
	var final_w := raw_size.x * model_uniform_scale
	var final_h := raw_size.y * model_uniform_scale
	var final_l := raw_size.z * model_uniform_scale
	_build_flush_tail_lights(final_w, final_h, final_l)
	_position_smoke_emitters(final_w, final_l)


func _find_node_ci(node: Node, target_name: String) -> Node3D:
	if node.name.to_lower() == target_name.to_lower() and node is Node3D:
		return node as Node3D
	for child in node.get_children():
		var found := _find_node_ci(child, target_name)
		if found != null:
			return found
	return null


func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out_list)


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
	body_box.size = Vector3(1.82, 0.58, 4.05)
	body.mesh = body_box
	body.position = Vector3(0.0, 0.58, 0.0)
	body.material_override = paint_mat
	model_root.add_child(body)
	body_mesh_nodes.append(body)

	var cabin := MeshInstance3D.new()
	var cabin_box := BoxMesh.new()
	cabin_box.size = Vector3(1.52, 0.48, 2.0)
	cabin.mesh = cabin_box
	cabin.position = Vector3(0.0, 1.08, 0.12)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.07, 0.10, 0.16)
	glass_mat.roughness = 0.18
	cabin.material_override = glass_mat
	model_root.add_child(cabin)

	var wheel_positions := [
		Vector3(-0.86, 0.32, -1.26),
		Vector3(0.86, 0.32, -1.26),
		Vector3(-0.86, 0.32, 1.26),
		Vector3(0.86, 0.32, 1.26)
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

	_build_flush_tail_lights(1.82, 1.32, 4.05)
	_position_smoke_emitters(1.82, 4.05)


func _build_flush_tail_lights(car_w: float, car_h: float, car_l: float) -> void:
	tail_light_root = Node3D.new()
	tail_light_root.name = "FlushTailLights"
	add_child(tail_light_root)

	brake_light_mat = StandardMaterial3D.new()
	brake_light_mat.albedo_color = Color(0.65, 0.05, 0.05)
	brake_light_mat.emission_enabled = true
	brake_light_mat.emission = Color(1.0, 0.08, 0.05)
	brake_light_mat.emission_energy_multiplier = 0.35

	var rear_z := car_l * 0.5 + 0.02
	var lamp_y := clampf(car_h * 0.38, 0.42, 0.85)
	var lamp_x := car_w * 0.34

	for side in [-1.0, 1.0]:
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
	head_spot.position = Vector3(0.0, 0.72, -1.95)
	head_spot.light_color = Color(1.0, 0.95, 0.82)
	head_spot.light_energy = 1.8
	head_spot.spot_range = 32.0
	head_spot.spot_angle = 32.0
	head_spot.shadow_enabled = false
	head_spot.visible = false
	add_child(head_spot)


func _setup_blob_shadow() -> void:
	# Soft oval shadow texture generated once (zero GPU shadow-map overhead on Low/Medium)
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var nx := (float(x) / float(sz - 1)) * 2.0 - 1.0
			var ny := (float(y) / float(sz - 1)) * 2.0 - 1.0
			var d := sqrt(nx * nx * 1.15 + ny * ny * 0.95)
			var alpha := clampf(1.0 - smoothstep(0.45, 0.98, d), 0.0, 1.0) * 0.62
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha))

	var tex := ImageTexture.create_from_image(img)
	blob_shadow_mat = StandardMaterial3D.new()
	blob_shadow_mat.albedo_texture = tex
	blob_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blob_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blob_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	blob_shadow = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.45, 4.55)
	blob_shadow.mesh = plane
	blob_shadow.material_override = blob_shadow_mat
	blob_shadow.position = Vector3(0.0, 0.03, 0.0)
	blob_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blob_shadow)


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

	for x_off in [-0.78, 0.78]:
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
	var sx := clampf(car_w * 0.42, 0.55, 0.95)
	var sz := clampf(car_l * 0.32, 0.85, 1.45)
	smoke_emitters[0].position = Vector3(-sx, 0.14, sz)
	smoke_emitters[1].position = Vector3(sx, 0.14, sz)


# Hook for Phase 5 Garage Paint System (Gloss / Metallic / Matte)
func apply_paint(color: Color, metallic: float = 0.45, roughness: float = 0.28) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = clampf(metallic, 0.0, 1.0)
	mat.roughness = clampf(roughness, 0.05, 1.0)
	for mesh_node in body_mesh_nodes:
		if is_instance_valid(mesh_node):
			mesh_node.material_override = mat


func _process(delta: float) -> void:
	if car == null:
		return

	# Spin wheels proportionally to speed without breaking original GLB wheel basis
	var spin_dir := 1.0 if model_flipped else -1.0
	wheel_spin_rad = fmod(wheel_spin_rad + (car.forward_speed / maxf(car.wheel_radius, 0.1)) * delta * spin_dir, TAU)
	var inv_scale_y := 1.0 / maxf(model_uniform_scale, 0.1)

	for i in range(4):
		var wn := wheel_nodes[i]
		if wn == null or not is_instance_valid(wn):
			continue
		var steer_y := car.current_steer_rad if i < 2 else 0.0
		var rot_steer := Basis(Vector3.UP, steer_y)
		var rot_spin := Basis(Vector3.RIGHT, wheel_spin_rad)
		wn.transform.basis = rot_steer * rot_spin * wheel_base_basis[i]

		# Conservative wheel travel centered at equilibrium sag (0.26) -> never hides inside fenders
		var susp_world := clampf((car.wheel_compression[i] - 0.26) * 0.14, -0.05, 0.06)
		wn.position = Vector3(
			wheel_base_pos[i].x,
			wheel_base_pos[i].y + susp_world * inv_scale_y,
			wheel_base_pos[i].z
		)

	# Keep blob shadow gently fading when airborne
	if blob_shadow != null and blob_shadow.visible and blob_shadow_mat != null:
		var target_alpha := 1.0 if car.grounded_wheels >= 2 else 0.22
		blob_shadow_mat.albedo_color.a = move_toward(blob_shadow_mat.albedo_color.a, target_alpha, delta * 4.0)

	# Brake & Reverse lights
	if brake_light_mat != null:
		brake_light_mat.emission_energy_multiplier = 3.2 if car.is_braking_visual else 0.35
	if reverse_light_mat != null:
		reverse_light_mat.emission_energy_multiplier = 2.2 if car.is_reversing_visual else 0.0

	# Drift smoke on rear wheels
	var emit_smoke := smoke_enabled and (car.is_drifting or (car.input_handbrake and car.speed_kmh > 18.0 and car.grounded_wheels >= 2))
	for p in smoke_emitters:
		p.emitting = emit_smoke
