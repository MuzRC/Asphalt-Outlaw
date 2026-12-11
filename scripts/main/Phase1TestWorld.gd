extends Node3D

@onready var vehicle_pivot: Node3D = $VehiclePivot
@onready var camera_rig: Node3D = $CameraRig
@onready var info_label: Label = $HUD/TopLeftPanel/MarginContainer/VBoxContainer/InfoLabel
@onready var asset_label: Label = $HUD/TopLeftPanel/MarginContainer/VBoxContainer/AssetLabel

const TEST_VEHICLE_PATH := "res://assets/custom_vehicles/1993_mitsubishi_galant/scene.gltf"
const MAX_SPEED := 28.0
const ACCEL := 18.0
const BRAKE_DECEL := 28.0
const DRAG := 6.0
const TURN_RATE := 2.1

var speed: float = 0.0
var steer_input: float = 0.0
var throttle_input: float = 0.0
var brake_input: float = 0.0


func _ready() -> void:
	_setup_environment()
	_build_test_ground()
	_spawn_vehicle_model()
	_connect_touch_buttons()


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.11, 0.13, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.70, 0.85)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.14, 0.16, 0.25)
	env.fog_density = 0.008

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _build_test_ground() -> void:
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(240.0, 240.0)
	ground_mesh.mesh = plane

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.18, 0.22)
	mat.roughness = 0.9
	ground_mesh.material_override = mat
	add_child(ground_mesh)

	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.95, 0.75, 0.20)
	for i in range(-10, 11):
		var stripe := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.4, 0.02, 4.0)
		stripe.mesh = box
		stripe.material_override = stripe_mat
		stripe.position = Vector3(0.0, 0.02, float(i) * 10.0)
		add_child(stripe)

	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.92, 0.32, 0.16)
	var pillar_xs: Array[float] = [-30.0, 30.0]
	for x_pos: float in pillar_xs:
		for z_idx in range(-60, 61, 20):
			var pillar := MeshInstance3D.new()
			var pbox := BoxMesh.new()
			pbox.size = Vector3(1.5, 3.0, 1.5)
			pillar.mesh = pbox
			pillar.material_override = pillar_mat
			pillar.position = Vector3(x_pos, 1.5, float(z_idx))
			add_child(pillar)


func _spawn_vehicle_model() -> void:
	if ResourceLoader.exists(TEST_VEHICLE_PATH):
		var packed: Resource = ResourceLoader.load(TEST_VEHICLE_PATH)
		if packed is PackedScene:
			var inst: Node3D = (packed as PackedScene).instantiate() as Node3D
			if inst != null:
				vehicle_pivot.add_child(inst)
				asset_label.text = "Aset 3D: 1993 Mitsubishi Galant (Tersuai)"
				return

	# Fallback low-poly sedan if custom model is unavailable
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.9, 0.65, 4.2)
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.55, 0.0)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.08, 0.25, 0.65)
	body_mat.metallic = 0.45
	body_mat.roughness = 0.3
	body.material_override = body_mat
	vehicle_pivot.add_child(body)

	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.6, 0.55, 2.1)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0.0, 1.12, -0.15)
	var cabin_mat := StandardMaterial3D.new()
	cabin_mat.albedo_color = Color(0.08, 0.10, 0.14)
	cabin.material_override = cabin_mat
	vehicle_pivot.add_child(cabin)

	asset_label.text = "Aset 3D: Sedan Sandaran (Lokal)"


func _connect_touch_buttons() -> void:
	var btn_left: Button = $HUD/LeftControls/BtnLeft
	var btn_right: Button = $HUD/LeftControls/BtnRight
	var btn_gas: Button = $HUD/RightControls/BtnGas
	var btn_brake: Button = $HUD/RightControls/BtnBrake

	btn_left.button_down.connect(func(): steer_input = 1.0)
	btn_left.button_up.connect(func(): if steer_input > 0.0: steer_input = 0.0)
	btn_right.button_down.connect(func(): steer_input = -1.0)
	btn_right.button_up.connect(func(): if steer_input < 0.0: steer_input = 0.0)

	btn_gas.button_down.connect(func(): throttle_input = 1.0)
	btn_gas.button_up.connect(func(): throttle_input = 0.0)
	btn_brake.button_down.connect(func(): brake_input = 1.0)
	btn_brake.button_up.connect(func(): brake_input = 0.0)


func _physics_process(delta: float) -> void:
	var key_throttle: float = 1.0 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.0
	var key_brake: float = 1.0 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.0
	var key_steer: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		key_steer += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		key_steer -= 1.0

	var active_throttle: float = maxf(throttle_input, key_throttle)
	var active_brake: float = maxf(brake_input, key_brake)
	var active_steer: float = clampf(steer_input + key_steer, -1.0, 1.0)

	if active_throttle > 0.0:
		speed = move_toward(speed, MAX_SPEED, ACCEL * delta)
	elif active_brake > 0.0:
		speed = move_toward(speed, -10.0, BRAKE_DECEL * delta)
	else:
		speed = move_toward(speed, 0.0, DRAG * delta)

	if absf(speed) > 0.2:
		var dir_sign: float = 1.0 if speed >= 0.0 else -1.0
		var speed_factor: float = clampf(absf(speed) / 8.0, 0.25, 1.0)
		vehicle_pivot.rotate_y(active_steer * TURN_RATE * speed_factor * dir_sign * delta)

	var forward: Vector3 = -vehicle_pivot.global_transform.basis.z
	vehicle_pivot.global_position += forward * speed * delta
	vehicle_pivot.global_position.x = clampf(vehicle_pivot.global_position.x, -110.0, 110.0)
	vehicle_pivot.global_position.z = clampf(vehicle_pivot.global_position.z, -110.0, 110.0)

	var target_pos: Vector3 = vehicle_pivot.global_position
	camera_rig.global_position = camera_rig.global_position.lerp(target_pos, clampf(delta * 8.0, 0.0, 1.0))
	var target_yaw: float = vehicle_pivot.rotation.y
	camera_rig.rotation.y = lerp_angle(camera_rig.rotation.y, target_yaw, clampf(delta * 5.0, 0.0, 1.0))

	var kmh: int = int(absf(speed) * 4.5)
	var fps: int = Engine.get_frames_per_second()
	info_label.text = "ASPHALT OUTLAW v%s | Ujian Asas\nKelajuan: %d KM/J | FPS: %d | Patch: %s" % [
		GameConfig.app_version,
		kmh,
		fps,
		"AKTIF" if GameConfig.loaded_patch else "TIADA"
	]
