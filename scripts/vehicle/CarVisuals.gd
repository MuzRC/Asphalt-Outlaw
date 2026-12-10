extends Node3D
class_name CarVisuals

@export var default_paint_color: Color = Color(0.08, 0.24, 0.62)

var car: CarPhysics
var model_root: Node3D
var wheel_nodes: Array[Node3D] = [null, null, null, null] # FL, FR, RL, RR
var wheel_base_y: Array[float] = [0.32, 0.32, 0.32, 0.32]
var wheel_spin_rad: float = 0.0
var model_flipped: bool = false

var body_mesh_nodes: Array[MeshInstance3D] = []
var brake_light_mat: StandardMaterial3D
var reverse_light_mat: StandardMaterial3D
var smoke_emitters: Array[CPUParticles3D] = []


func _ready() -> void:
	car = get_parent() as CarPhysics
	_load_vehicle_model()
	_setup_lights()
	_setup_drift_smoke()


func _load_vehicle_model() -> void:
	var vehicles := GameConfig.get_kenney_vehicle_paths()
	for path in vehicles:
		if ResourceLoader.exists(path):
			var packed = ResourceLoader.load(path)
			if packed is PackedScene:
				var inst := packed.instantiate() as Node3D
				if inst != null:
					model_root = inst
					add_child(model_root)
					_bind_kenney_nodes(model_root)
					return

	_build_fallback_sedan()


func _bind_kenney_nodes(root: Node3D) -> void:
	var fl := _find_node_ci(root, "wheel-front-left")
	var fr := _find_node_ci(root, "wheel-front-right")
	var rl := _find_node_ci(root, "wheel-back-left")
	var rr := _find_node_ci(root, "wheel-back-right")

	# Auto-orient Kenney model so front wheels face Godot -Z forward
	if fl != null and rl != null and fl.position.z > rl.position.z:
		root.rotation.y = PI
		model_flipped = true

	# Slight scale boost so Kenney mini-racers match 1:1 road scale cleanly
	root.scale = Vector3(1.25, 1.25, 1.25)

	wheel_nodes = [fl, fr, rl, rr]
	for i in range(4):
		if wheel_nodes[i] != null:
			wheel_base_y[i] = wheel_nodes[i].position.y

	var body_node := _find_node_ci(root, "body")
	if body_node != null:
		_collect_meshes(body_node, body_mesh_nodes)
	else:
		_collect_meshes(root, body_mesh_nodes)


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
	paint_mat.metallic = 0.55
	paint_mat.roughness = 0.28

	var body := MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(1.82, 0.58, 4.15)
	body.mesh = body_box
	body.position = Vector3(0.0, 0.62, 0.0)
	body.material_override = paint_mat
	model_root.add_child(body)
	body_mesh_nodes.append(body)

	var cabin := MeshInstance3D.new()
	var cabin_box := BoxMesh.new()
	cabin_box.size = Vector3(1.52, 0.50, 2.05)
	cabin.mesh = cabin_box
	cabin.position = Vector3(0.0, 1.12, 0.12)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.07, 0.10, 0.16)
	glass_mat.roughness = 0.15
	glass_mat.metallic = 0.35
	cabin.material_override = glass_mat
	model_root.add_child(cabin)

	var wheel_positions := [
		Vector3(-0.88, 0.32, -1.28),
		Vector3(0.88, 0.32, -1.28),
		Vector3(-0.88, 0.32, 1.28),
		Vector3(0.88, 0.32, 1.28)
	]
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.11, 0.11, 0.13)
	tire_mat.roughness = 0.85

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.78, 0.82, 0.88)
	rim_mat.metallic = 0.7
	rim_mat.roughness = 0.25

	for i in range(4):
		var pivot := Node3D.new()
		pivot.position = wheel_positions[i]
		model_root.add_child(pivot)

		var tire := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.32
		cyl.bottom_radius = 0.32
		cyl.height = 0.24
		cyl.radial_segments = 14
		tire.mesh = cyl
		tire.rotation.z = PI * 0.5
		tire.material_override = tire_mat
		pivot.add_child(tire)

		var rim := MeshInstance3D.new()
		var rcyl := CylinderMesh.new()
		rcyl.top_radius = 0.19
		rcyl.bottom_radius = 0.19
		rcyl.height = 0.26
		rcyl.radial_segments = 10
		rim.mesh = rcyl
		rim.rotation.z = PI * 0.5
		rim.material_override = rim_mat
		pivot.add_child(rim)

		wheel_nodes[i] = pivot
		wheel_base_y[i] = pivot.position.y


func _setup_lights() -> void:
	# Headlight beams (lightweight SpotLight3D pair for dusk/night Outlaw vibe)
	for x_off in [-0.62, 0.62]:
		var lamp := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.36, 0.14, 0.08)
		lamp.mesh = box
		lamp.position = Vector3(x_off, 0.66, -2.06)
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(1.0, 0.96, 0.82)
		lmat.emission_enabled = true
		lmat.emission = Color(1.0, 0.94, 0.72)
		lmat.emission_energy_multiplier = 2.0
		lamp.material_override = lmat
		add_child(lamp)

	var head_spot := SpotLight3D.new()
	head_spot.position = Vector3(0.0, 0.75, -2.0)
	head_spot.light_color = Color(1.0, 0.95, 0.82)
	head_spot.light_energy = 2.2
	head_spot.spot_range = 36.0
	head_spot.spot_angle = 34.0
	head_spot.shadow_enabled = false
	add_child(head_spot)

	# Brake lights
	brake_light_mat = StandardMaterial3D.new()
	brake_light_mat.albedo_color = Color(0.55, 0.06, 0.06)
	brake_light_mat.emission_enabled = true
	brake_light_mat.emission = Color(1.0, 0.08, 0.05)
	brake_light_mat.emission_energy_multiplier = 0.35

	for x_off in [-0.64, 0.64]:
		var tail := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.42, 0.14, 0.08)
		tail.mesh = tbox
		tail.position = Vector3(x_off, 0.68, 2.06)
		tail.material_override = brake_light_mat
		add_child(tail)

	# Reverse light strip
	reverse_light_mat = StandardMaterial3D.new()
	reverse_light_mat.albedo_color = Color(0.75, 0.75, 0.75)
	reverse_light_mat.emission_enabled = true
	reverse_light_mat.emission = Color(1.0, 1.0, 1.0)
	reverse_light_mat.emission_energy_multiplier = 0.0

	var rev := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(0.32, 0.10, 0.08)
	rev.mesh = rbox
	rev.position = Vector3(0.0, 0.66, 2.07)
	rev.material_override = reverse_light_mat
	add_child(rev)


func _setup_drift_smoke() -> void:
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.86, 0.88, 0.92, 0.55)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.24
	smoke_mesh.height = 0.48
	smoke_mesh.radial_segments = 6
	smoke_mesh.rings = 4
	smoke_mesh.material = smoke_mat

	for x_off in [-0.82, 0.82]:
		var p := CPUParticles3D.new()
		p.position = Vector3(x_off, 0.18, 1.28)
		p.mesh = smoke_mesh
		p.amount = 14
		p.lifetime = 0.55
		p.emitting = false
		p.direction = Vector3(0.0, 1.0, 0.4)
		p.spread = 28.0
		p.gravity = Vector3(0.0, 1.2, 0.0)
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 1.8
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.6
		add_child(p)
		smoke_emitters.append(p)


# Hook for Phase 5 Garage Paint System (Gloss / Metallic / Matte)
func apply_paint(color: Color, metallic: float = 0.45, roughness: float = 0.28) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = clampf(metallic, 0.0, 1.0)
	mat.roughness = clampf(roughness, 0.05, 1.0)
	for mesh_node in body_mesh_nodes:
		mesh_node.material_override = mat


func _process(delta: float) -> void:
	if car == null:
		return

	# Spin wheels proportional to forward speed
	var spin_dir := 1.0 if model_flipped else -1.0
	wheel_spin_rad += (car.forward_speed / maxf(car.wheel_radius, 0.1)) * delta * spin_dir

	for i in range(4):
		var wn := wheel_nodes[i]
		if wn == null:
			continue
		var steer_y := car.current_steer_rad if i < 2 else 0.0
		wn.rotation = Vector3(wheel_spin_rad, steer_y, 0.0)
		var susp_lift := (car.wheel_compression[i] - 0.30) * 0.22
		wn.position.y = wheel_base_y[i] + susp_lift

	# Brake & Reverse lights
	if brake_light_mat != null:
		brake_light_mat.emission_energy_multiplier = 3.2 if car.is_braking_visual else 0.35
	if reverse_light_mat != null:
		reverse_light_mat.emission_energy_multiplier = 2.2 if car.is_reversing_visual else 0.0

	# Drift smoke on rear wheels
	var emit_smoke := car.is_drifting or (car.input_handbrake and car.speed_kmh > 18.0 and car.grounded_wheels >= 2)
	for p in smoke_emitters:
		p.emitting = emit_smoke
