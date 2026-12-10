extends Node3D

@onready var player_car: CarPhysics = $PlayerCar
@onready var hud: HUDController = $DrivingHUD


func _ready() -> void:
	_setup_outlaw_atmosphere()
	_build_physics_ground()
	_build_hill_climb()
	_build_speed_bumps()
	_build_stunt_ramp()
	_build_drift_pad_markers()
	_build_guardrails()
	hud.bind_vehicle(player_car)


func _setup_outlaw_atmosphere() -> void:
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.06, 0.09, 0.19)
	sky_mat.sky_horizon_color = Color(0.55, 0.28, 0.22)
	sky_mat.ground_bottom_color = Color(0.06, 0.07, 0.10)
	sky_mat.ground_horizon_color = Color(0.24, 0.16, 0.16)
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color(0.28, 0.19, 0.22)
	env.fog_density = 0.0045

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _add_solid_box(size: Vector3, pos: Vector3, rot_deg: Vector3, color: Color, roughness: float = 0.88) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mi.material_override = mat
	body.add_child(mi)

	add_child(body)


func _build_physics_ground() -> void:
	# Main 280m x 280m asphalt base
	_add_solid_box(Vector3(280.0, 1.0, 280.0), Vector3(0.0, -0.5, 0.0), Vector3.ZERO, Color(0.14, 0.15, 0.18), 0.92)

	# Straight runway center lane markings along Z axis
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.95, 0.72, 0.15)
	for z in range(-110, 111, 10):
		var stripe := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.35, 0.02, 4.2)
		stripe.mesh = box
		stripe.material_override = stripe_mat
		stripe.position = Vector3(0.0, 0.015, float(z))
		add_child(stripe)


func _build_hill_climb() -> void:
	# Uphill ramp -> Flat deck -> Downhill ramp at X = -34 (Test torque curve & kickdown)
	var col_road := Color(0.20, 0.22, 0.26)
	_add_solid_box(Vector3(14.0, 1.0, 32.0), Vector3(-34.0, 2.2, -16.0), Vector3(10.0, 0.0, 0.0), col_road)
	_add_solid_box(Vector3(14.0, 1.0, 22.0), Vector3(-34.0, 4.95, -42.5), Vector3.ZERO, Color(0.24, 0.25, 0.30))
	_add_solid_box(Vector3(14.0, 1.0, 32.0), Vector3(-34.0, 2.2, -69.0), Vector3(-10.0, 0.0, 0.0), col_road)


func _build_speed_bumps() -> void:
	# Series of suspension test bumps at X = +24
	for i in range(6):
		var z_pos := -18.0 - float(i) * 9.0
		_add_solid_box(Vector3(10.0, 0.24, 1.4), Vector3(24.0, 0.08, z_pos), Vector3.ZERO, Color(0.92, 0.68, 0.12), 0.7)


func _build_stunt_ramp() -> void:
	# Launch ramp along main runway ahead of spawn
	_add_solid_box(Vector3(9.0, 0.8, 12.0), Vector3(0.0, 1.05, -62.0), Vector3(14.0, 0.0, 0.0), Color(0.88, 0.32, 0.14), 0.75)


func _build_drift_pad_markers() -> void:
	# Wide open drift circle & slalom pillars on East side (X = +68)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.95, 0.35, 0.15)
	for idx in range(12):
		var ang := float(idx) * (TAU / 12.0)
		var px := 68.0 + cos(ang) * 26.0
		var pz := -15.0 + sin(ang) * 26.0
		_add_solid_box(Vector3(1.1, 1.8, 1.1), Vector3(px, 0.9, pz), Vector3.ZERO, Color(0.95, 0.35, 0.15), 0.6)

	# Center drift apex island
	_add_solid_box(Vector3(4.5, 0.6, 4.5), Vector3(68.0, 0.3, -15.0), Vector3.ZERO, Color(0.96, 0.76, 0.16), 0.6)


func _build_guardrails() -> void:
	var wall_col := Color(0.28, 0.32, 0.40)
	_add_solid_box(Vector3(280.0, 2.5, 2.0), Vector3(0.0, 1.25, -139.0), Vector3.ZERO, wall_col)
	_add_solid_box(Vector3(280.0, 2.5, 2.0), Vector3(0.0, 1.25, 139.0), Vector3.ZERO, wall_col)
	_add_solid_box(Vector3(2.0, 2.5, 280.0), Vector3(-139.0, 1.25, 0.0), Vector3.ZERO, wall_col)
	_add_solid_box(Vector3(2.0, 2.5, 280.0), Vector3(139.0, 1.25, 0.0), Vector3.ZERO, wall_col)
