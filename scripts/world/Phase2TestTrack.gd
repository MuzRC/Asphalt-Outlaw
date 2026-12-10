extends Node3D

@onready var sun_light: DirectionalLight3D = $SunLight
@onready var player_car: CarPhysics = $PlayerCar
@onready var hud: HUDController = $DrivingHUD

var world_env: WorldEnvironment
var _mat_cache: Dictionary = {}


func _ready() -> void:
	_setup_outlaw_atmosphere()
	_build_physics_ground()
	_build_hill_climb()
	_build_speed_bumps()
	_build_stunt_ramp()
	_build_drift_pad_markers()
	_build_guardrails()

	hud.bind_vehicle(player_car)
	_apply_graphics_settings(GameConfig.settings)
	GameConfig.settings_changed.connect(_apply_graphics_settings)


func _apply_graphics_settings(cfg: Dictionary) -> void:
	var quality := int(cfg.get("graphics_quality", 1))
	var vp := get_viewport()
	if quality == 0:
		# Rendah: paling laju untuk telefon bajet
		vp.scaling_3d_scale = 0.65
		if sun_light != null:
			sun_light.shadow_enabled = false
		if world_env != null and world_env.environment != null:
			world_env.environment.fog_density = 0.007
	elif quality == 1:
		# Sederhana (Default): tajam + stabil 50-60 FPS dengan blob shadow
		vp.scaling_3d_scale = 0.80
		if sun_light != null:
			sun_light.shadow_enabled = false
		if world_env != null and world_env.environment != null:
			world_env.environment.fog_density = 0.0045
	else:
		# Tinggi: resolusi penuh + bayang masa nyata
		vp.scaling_3d_scale = 1.0
		if sun_light != null:
			sun_light.shadow_enabled = true
			sun_light.directional_shadow_max_distance = 65.0
		if world_env != null and world_env.environment != null:
			world_env.environment.fog_density = 0.0035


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
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.28, 0.19, 0.22)
	env.fog_density = 0.0045

	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _get_shared_material(key: String, color: Color, roughness: float = 0.88) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	_mat_cache[key] = mat
	return mat


func _add_solid_box(size: Vector3, pos: Vector3, rot_deg: Vector3, mat: StandardMaterial3D) -> void:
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
	mi.material_override = mat
	body.add_child(mi)

	add_child(body)


func _build_physics_ground() -> void:
	var asphalt_mat := _get_shared_material("asphalt", Color(0.14, 0.15, 0.18), 0.92)
	_add_solid_box(Vector3(280.0, 1.0, 280.0), Vector3(0.0, -0.5, 0.0), Vector3.ZERO, asphalt_mat)

	# Straight runway lane markings (shared mesh & material, shadow OFF)
	var stripe_mat := _get_shared_material("stripe", Color(0.95, 0.72, 0.15), 0.8)
	var stripe_box := BoxMesh.new()
	stripe_box.size = Vector3(0.35, 0.02, 4.2)
	for z in range(-110, 111, 10):
		var stripe := MeshInstance3D.new()
		stripe.mesh = stripe_box
		stripe.material_override = stripe_mat
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stripe.position = Vector3(0.0, 0.012, float(z))
		add_child(stripe)


func _build_hill_climb() -> void:
	var road_mat := _get_shared_material("hill_road", Color(0.20, 0.22, 0.26), 0.88)
	var deck_mat := _get_shared_material("hill_deck", Color(0.24, 0.25, 0.30), 0.88)
	_add_solid_box(Vector3(14.0, 1.0, 32.0), Vector3(-34.0, 2.2, -16.0), Vector3(10.0, 0.0, 0.0), road_mat)
	_add_solid_box(Vector3(14.0, 1.0, 22.0), Vector3(-34.0, 4.95, -42.5), Vector3.ZERO, deck_mat)
	_add_solid_box(Vector3(14.0, 1.0, 32.0), Vector3(-34.0, 2.2, -69.0), Vector3(-10.0, 0.0, 0.0), road_mat)


func _build_speed_bumps() -> void:
	var bump_mat := _get_shared_material("bump", Color(0.92, 0.68, 0.12), 0.7)
	for i in range(6):
		var z_pos := -18.0 - float(i) * 9.0
		_add_solid_box(Vector3(10.0, 0.24, 1.4), Vector3(24.0, 0.08, z_pos), Vector3.ZERO, bump_mat)


func _build_stunt_ramp() -> void:
	var ramp_mat := _get_shared_material("ramp", Color(0.88, 0.32, 0.14), 0.75)
	_add_solid_box(Vector3(9.0, 0.8, 12.0), Vector3(0.0, 1.05, -62.0), Vector3(14.0, 0.0, 0.0), ramp_mat)


func _build_drift_pad_markers() -> void:
	var pillar_mat := _get_shared_material("pillar", Color(0.95, 0.35, 0.15), 0.6)
	var apex_mat := _get_shared_material("apex", Color(0.96, 0.76, 0.16), 0.6)
	for idx in range(12):
		var ang := float(idx) * (TAU / 12.0)
		var px := 68.0 + cos(ang) * 26.0
		var pz := -15.0 + sin(ang) * 26.0
		_add_solid_box(Vector3(1.1, 1.8, 1.1), Vector3(px, 0.9, pz), Vector3.ZERO, pillar_mat)

	_add_solid_box(Vector3(4.5, 0.6, 4.5), Vector3(68.0, 0.3, -15.0), Vector3.ZERO, apex_mat)


func _build_guardrails() -> void:
	var wall_mat := _get_shared_material("wall", Color(0.28, 0.32, 0.40), 0.88)
	_add_solid_box(Vector3(280.0, 2.5, 2.0), Vector3(0.0, 1.25, -139.0), Vector3.ZERO, wall_mat)
	_add_solid_box(Vector3(280.0, 2.5, 2.0), Vector3(0.0, 1.25, 139.0), Vector3.ZERO, wall_mat)
	_add_solid_box(Vector3(2.0, 2.5, 280.0), Vector3(-139.0, 1.25, 0.0), Vector3.ZERO, wall_mat)
	_add_solid_box(Vector3(2.0, 2.5, 280.0), Vector3(139.0, 1.25, 0.0), Vector3.ZERO, wall_mat)
