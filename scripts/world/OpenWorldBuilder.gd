extends Node3D

@onready var sun_light: DirectionalLight3D = $SunLight
@onready var player_car: CarPhysics = $PlayerCar
@onready var hud: HUDController = $DrivingHUD

var world_env: WorldEnvironment
var waypoint_graph: WaypointGraph
var traffic_manager: TrafficManager
var pedestrian_manager: PedestrianManager
var wanted_system: WantedSystem
var mission_manager: MissionManager
var _current_zone: String = ""
var _zone_check_timer: float = 0.0
var _map_marker_timer: float = 0.0

var _mat_asphalt: StandardMaterial3D
var _mat_touge: StandardMaterial3D
var _mat_concrete: StandardMaterial3D
var _mat_grass: StandardMaterial3D
var _mat_sand: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_stripe_yellow: StandardMaterial3D
var _mat_stripe_white: StandardMaterial3D
var _mat_guardrail: StandardMaterial3D
var _mat_ramp: StandardMaterial3D


func _ready() -> void:
	_setup_outlaw_atmosphere()
	_create_procedural_materials()
	_build_island_and_ocean()
	_build_flat_road_network()
	_build_central_roundabout()
	_build_mountain_touge_pass()
	_build_industrial_dockyard()
	_build_urban_buildings_multimesh()
	_build_trees_and_coastal_scenery_multimesh()
	_build_repair_stations()
	_build_outer_guardrails()

	player_car.set_spawn_transform(player_car.global_transform)
	_apply_garage_vehicle_build()
	hud.bind_vehicle(player_car)

	_setup_phase4_ai()
	_setup_phase5_missions()

	_apply_graphics_settings(GameConfig.settings)
	GameConfig.settings_changed.connect(_apply_graphics_settings)

	_current_zone = WorldMapData.get_zone_name(player_car.global_position)
	hud.set_zone_name(_current_zone, false)


func _setup_phase4_ai() -> void:
	waypoint_graph = WaypointGraph.new()

	traffic_manager = TrafficManager.new()
	traffic_manager.name = "TrafficManager"
	add_child(traffic_manager)
	traffic_manager.setup(waypoint_graph, player_car)

	wanted_system = WantedSystem.new()
	wanted_system.name = "WantedSystem"
	add_child(wanted_system)
	wanted_system.setup(waypoint_graph, player_car)

	pedestrian_manager = PedestrianManager.new()
	pedestrian_manager.name = "PedestrianManager"
	add_child(pedestrian_manager)
	pedestrian_manager.setup(player_car)

	traffic_manager.player_hit_traffic.connect(wanted_system.report_traffic_collision)
	pedestrian_manager.player_hit_pedestrian.connect(wanted_system.report_pedestrian_collision)
	hud.bind_wanted_system(wanted_system)


func _apply_garage_vehicle_build() -> void:
	var phys_profile: Dictionary = GameData.get_active_physics_profile()
	player_car.apply_car_profile(phys_profile)
	var visuals: CarVisuals = player_car.get_node_or_null("VisualRoot") as CarVisuals
	if visuals != null:
		visuals.apply_garage_config(GameData.get_active_visual_config())


func _setup_phase5_missions() -> void:
	mission_manager = MissionManager.new()
	mission_manager.name = "MissionManager"
	add_child(mission_manager)
	mission_manager.setup(player_car, wanted_system)
	hud.bind_mission_manager(mission_manager)


func _process(delta: float) -> void:
	_zone_check_timer += delta
	if _zone_check_timer >= 0.45 and player_car != null:
		_zone_check_timer = 0.0
		var zname: String = WorldMapData.get_zone_name(player_car.global_position)
		if zname != _current_zone:
			_current_zone = zname
			hud.set_zone_name(_current_zone, true)

	_map_marker_timer += delta
	if _map_marker_timer >= 0.12 and hud != null:
		_map_marker_timer = 0.0
		if traffic_manager != null:
			hud.update_traffic_minimap(traffic_manager.get_active_positions())
		if wanted_system != null:
			hud.update_police_minimap(wanted_system.get_active_police_positions(), wanted_system.get_roadblock_positions())
		if mission_manager != null:
			hud.update_world_map_extras(mission_manager.get_mission_start_markers(), mission_manager.get_remaining_crate_xz())


func _apply_graphics_settings(cfg: Dictionary) -> void:
	var quality: int = int(cfg.get("graphics_quality", 1))
	var vp: Viewport = get_viewport()
	var cam: Camera3D = player_car.get_node_or_null("CameraPivot/Camera3D") as Camera3D

	if quality == 0:
		vp.scaling_3d_scale = 0.65
		if sun_light != null:
			sun_light.shadow_enabled = false
		if world_env != null and world_env.environment != null:
			world_env.environment.fog_density = 0.0048
		if cam != null:
			cam.far = 240.0
	elif quality == 1:
		vp.scaling_3d_scale = 0.80
		if sun_light != null:
			sun_light.shadow_enabled = false
		if world_env != null and world_env.environment != null:
			world_env.environment.fog_density = 0.0032
		if cam != null:
			cam.far = 360.0
	else:
		vp.scaling_3d_scale = 1.0
		if sun_light != null:
			sun_light.shadow_enabled = true
			sun_light.directional_shadow_max_distance = 75.0
		if world_env != null and world_env.environment != null:
			world_env.environment.fog_density = 0.0024
		if cam != null:
			cam.far = 480.0


func _setup_outlaw_atmosphere() -> void:
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.06, 0.10, 0.22)
	sky_mat.sky_horizon_color = Color(0.58, 0.30, 0.20)
	sky_mat.ground_bottom_color = Color(0.05, 0.08, 0.14)
	sky_mat.ground_horizon_color = Color(0.24, 0.18, 0.18)
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.78
	env.fog_enabled = true
	env.fog_light_color = Color(0.26, 0.20, 0.24)
	env.fog_density = 0.0032

	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


# --- Procedural Tiled Textures (Generated ONCE at startup -> Eliminates floating illusion!) ---
func _make_speckled_texture(base_col: Color, variance: float, grid_every: int, grid_darken: float, seed_val: int) -> ImageTexture:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for y in range(sz):
		for x in range(sz):
			var n: float = rng.randf_range(-variance, variance)
			var r: float = clampf(base_col.r + n, 0.0, 1.0)
			var g: float = clampf(base_col.g + n, 0.0, 1.0)
			var b: float = clampf(base_col.b + n, 0.0, 1.0)
			if grid_every > 0 and (x % grid_every == 0 or y % grid_every == 0):
				r *= grid_darken
				g *= grid_darken
				b *= grid_darken
			img.set_pixel(x, y, Color(r, g, b, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_procedural_materials() -> void:
	var asphalt_tex: ImageTexture = _make_speckled_texture(Color(0.17, 0.18, 0.21), 0.045, 0, 1.0, 101)
	_mat_asphalt = StandardMaterial3D.new()
	_mat_asphalt.albedo_texture = asphalt_tex
	_mat_asphalt.uv1_triplanar = true
	_mat_asphalt.uv1_scale = Vector3(0.22, 0.22, 0.22)
	_mat_asphalt.roughness = 0.92

	var touge_tex: ImageTexture = _make_speckled_texture(Color(0.21, 0.22, 0.24), 0.055, 0, 1.0, 202)
	_mat_touge = StandardMaterial3D.new()
	_mat_touge.albedo_texture = touge_tex
	_mat_touge.uv1_triplanar = true
	_mat_touge.uv1_scale = Vector3(0.24, 0.24, 0.24)
	_mat_touge.roughness = 0.90

	var concrete_tex: ImageTexture = _make_speckled_texture(Color(0.30, 0.31, 0.33), 0.035, 16, 0.80, 303)
	_mat_concrete = StandardMaterial3D.new()
	_mat_concrete.albedo_texture = concrete_tex
	_mat_concrete.uv1_triplanar = true
	_mat_concrete.uv1_scale = Vector3(0.14, 0.14, 0.14)
	_mat_concrete.roughness = 0.88

	var grass_tex: ImageTexture = _make_speckled_texture(Color(0.14, 0.23, 0.14), 0.04, 0, 1.0, 404)
	_mat_grass = StandardMaterial3D.new()
	_mat_grass.albedo_texture = grass_tex
	_mat_grass.uv1_triplanar = true
	_mat_grass.uv1_scale = Vector3(0.08, 0.08, 0.08)
	_mat_grass.roughness = 0.96

	var sand_tex: ImageTexture = _make_speckled_texture(Color(0.62, 0.54, 0.38), 0.035, 0, 1.0, 505)
	_mat_sand = StandardMaterial3D.new()
	_mat_sand.albedo_texture = sand_tex
	_mat_sand.uv1_triplanar = true
	_mat_sand.uv1_scale = Vector3(0.12, 0.12, 0.12)
	_mat_sand.roughness = 0.94

	_mat_water = StandardMaterial3D.new()
	_mat_water.albedo_color = Color(0.05, 0.15, 0.28)
	_mat_water.metallic = 0.35
	_mat_water.roughness = 0.22

	_mat_stripe_yellow = StandardMaterial3D.new()
	_mat_stripe_yellow.albedo_color = Color(0.95, 0.74, 0.16)
	_mat_stripe_yellow.roughness = 0.75

	_mat_stripe_white = StandardMaterial3D.new()
	_mat_stripe_white.albedo_color = Color(0.90, 0.92, 0.95)
	_mat_stripe_white.roughness = 0.75

	_mat_guardrail = StandardMaterial3D.new()
	_mat_guardrail.albedo_color = Color(0.55, 0.58, 0.64)
	_mat_guardrail.metallic = 0.35
	_mat_guardrail.roughness = 0.65

	_mat_ramp = StandardMaterial3D.new()
	_mat_ramp.albedo_color = Color(0.90, 0.34, 0.14)
	_mat_ramp.roughness = 0.70


func _add_solid_box(box_size: Vector3, pos: Vector3, rot_deg: Vector3, mat: StandardMaterial3D, cast_shadows: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = mat
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)

	add_child(body)
	return body


func _add_visual_slab(slab_size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = slab_size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_island_and_ocean() -> void:
	# Main solid island base (1040m x 1040m, top surface at Y = 0.0)
	_add_solid_box(Vector3(1040.0, 2.0, 1040.0), Vector3(0.0, -1.0, 0.0), Vector3.ZERO, _mat_grass, false)

	# Coastal Sandy Beaches along South & East edges
	_add_visual_slab(Vector3(1040.0, 0.05, 86.0), Vector3(0.0, 0.01, 477.0), _mat_sand)
	_add_visual_slab(Vector3(86.0, 0.05, 1040.0), Vector3(477.0, 0.01, 0.0), _mat_sand)

	# Surrounding Ocean Plane (Visual only; car recovers if falling below y = -6)
	var ocean := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2800.0, 2800.0)
	ocean.mesh = plane
	ocean.position = Vector3(0.0, -1.4, 0.0)
	ocean.material_override = _mat_water
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)


func _build_flat_road_network() -> void:
	var dash_transforms: Array[Transform3D] = []

	for seg: Dictionary in WorldMapData.get_road_segments():
		var kind_str: String = str(seg["kind"])
		if kind_str == "touge":
			continue # Elevated mountain pass built separately with exact 3D ramps

		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var w: float = float(seg["w"])
		var mid: Vector2 = (a + b) * 0.5
		var diff: Vector2 = b - a
		var length: float = diff.length() + w * 0.85

		var is_horiz: bool = absf(diff.x) >= absf(diff.y)
		var road_size: Vector3 = Vector3(length, 0.06, w) if is_horiz else Vector3(w, 0.06, length)
		var y_off: float = 0.018 if (kind_str == "highway" or kind_str == "coastal") else 0.015
		_add_visual_slab(road_size, Vector3(mid.x, y_off, mid.y), _mat_asphalt)

		# Center lane dashes every 14m
		var dir: Vector2 = diff.normalized()
		var seg_len: float = diff.length()
		var steps: int = int(seg_len / 14.0)
		var rot_y: float = atan2(-dir.x, -dir.y)
		var b_rot := Basis(Vector3.UP, rot_y)
		for s in range(1, steps):
			var p: Vector2 = a + dir * (float(s) * 14.0)
			if p.length() < WorldMapData.ROUNDABOUT_RADIUS + 4.0:
				continue
			dash_transforms.append(Transform3D(b_rot, Vector3(p.x, y_off + 0.036, p.y)))

	if dash_transforms.size() > 0:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var dash_box := BoxMesh.new()
		dash_box.size = Vector3(0.32, 0.02, 5.0)
		mm.mesh = dash_box
		mm.instance_count = dash_transforms.size()
		for i in range(dash_transforms.size()):
			mm.set_instance_transform(i, dash_transforms[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _mat_stripe_yellow
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _build_central_roundabout() -> void:
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = WorldMapData.ROUNDABOUT_RADIUS
	cyl.bottom_radius = WorldMapData.ROUNDABOUT_RADIUS
	cyl.height = 0.06
	cyl.radial_segments = 28
	disc.mesh = cyl
	disc.position = Vector3(0.0, 0.02, 0.0)
	disc.material_override = _mat_asphalt
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)

	var curb_body := StaticBody3D.new()
	var curb_col := CollisionShape3D.new()
	var curb_shape := CylinderShape3D.new()
	curb_shape.radius = 15.0
	curb_shape.height = 1.2
	curb_col.shape = curb_shape
	curb_body.add_child(curb_col)
	curb_body.position = Vector3(0.0, 0.6, 0.0)

	var curb_mi := MeshInstance3D.new()
	var curb_cyl := CylinderMesh.new()
	curb_cyl.top_radius = 15.0
	curb_cyl.bottom_radius = 15.4
	curb_cyl.height = 1.0
	curb_cyl.radial_segments = 24
	curb_mi.mesh = curb_cyl
	curb_mi.material_override = _mat_grass
	curb_body.add_child(curb_mi)
	add_child(curb_body)

	var obelisk := MeshInstance3D.new()
	var obox := BoxMesh.new()
	obox.size = Vector3(3.2, 16.0, 3.2)
	obelisk.mesh = obox
	obelisk.position = Vector3(0.0, 8.5, 0.0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.14, 0.18, 0.26)
	omat.emission_enabled = true
	omat.emission = Color(0.98, 0.48, 0.14)
	omat.emission_energy_multiplier = 0.75
	obelisk.material_override = omat
	add_child(obelisk)


# --- Mathematically Smooth 3D Ramp Helper (Zero seams / steps between endpoints) ---
func _add_ramp_between(p1: Vector3, p2: Vector3, width: float, mat: StandardMaterial3D) -> void:
	var diff: Vector3 = p2 - p1
	var length: float = diff.length() + 1.8
	var horiz: float = Vector2(diff.x, diff.z).length()
	var pitch: float = atan2(diff.y, horiz)
	var yaw: float = atan2(-diff.x, -diff.z)

	var ramp_basis: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var thickness: float = 1.4
	var center: Vector3 = (p1 + p2) * 0.5 - ramp_basis.y * (thickness * 0.5)

	var body := StaticBody3D.new()
	body.transform = Transform3D(ramp_basis, center)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, thickness, length)
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, thickness, length)
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)

	var sides: Array[float] = [-1.0, 1.0]
	for side: float in sides:
		var rail_col := CollisionShape3D.new()
		var rshape := BoxShape3D.new()
		rshape.size = Vector3(0.6, 1.1, length)
		rail_col.shape = rshape
		rail_col.position = Vector3(side * (width * 0.5 + 0.25), thickness * 0.5 + 0.45, 0.0)
		body.add_child(rail_col)

		var rail_mi := MeshInstance3D.new()
		var rmesh := BoxMesh.new()
		rmesh.size = Vector3(0.5, 0.9, length)
		rail_mi.mesh = rmesh
		rail_mi.position = rail_col.position
		rail_mi.material_override = _mat_guardrail
		rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(rail_mi)

	add_child(body)


func _build_mountain_touge_pass() -> void:
	var p_entry := Vector3(-180.0, 0.02, -180.0)
	var p_hp1_in := Vector3(-302.0, 14.0, -180.0)
	var p_hp1_out := Vector3(-320.0, 14.0, -198.0)
	var p_sum_in := Vector3(-320.0, 26.0, -315.0)
	var p_sum_out := Vector3(-298.0, 26.0, -335.0)
	var p_hp2_in := Vector3(-183.0, 13.0, -335.0)
	var p_hp2_out := Vector3(-165.0, 13.0, -352.0)
	var p_exit := Vector3(-165.0, 0.02, -420.0)

	_add_ramp_between(p_entry, p_hp1_in, 13.0, _mat_touge)
	_add_ramp_between(p_hp1_out, p_sum_in, 13.0, _mat_touge)
	_add_ramp_between(p_sum_out, p_hp2_in, 13.0, _mat_touge)
	_add_ramp_between(p_hp2_out, p_exit, 13.0, _mat_touge)

	_add_solid_box(Vector3(40.0, 14.0, 40.0), Vector3(-320.0, 7.0, -180.0), Vector3.ZERO, _mat_touge, false)
	_add_solid_box(Vector3(48.0, 26.0, 44.0), Vector3(-320.0, 13.0, -335.0), Vector3.ZERO, _mat_touge, false)
	_add_solid_box(Vector3(38.0, 13.0, 38.0), Vector3(-165.0, 6.5, -335.0), Vector3.ZERO, _mat_touge, false)

	_add_solid_box(Vector3(1.2, 1.4, 40.0), Vector3(-340.0, 14.7, -180.0), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(40.0, 1.4, 1.2), Vector3(-320.0, 14.7, -160.0), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(1.2, 1.4, 44.0), Vector3(-344.0, 26.7, -335.0), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(48.0, 1.4, 1.2), Vector3(-320.0, 26.7, -357.0), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(1.2, 1.4, 38.0), Vector3(-146.0, 13.7, -335.0), Vector3.ZERO, _mat_guardrail)

	var peak_mat := StandardMaterial3D.new()
	peak_mat.albedo_color = Color(0.14, 0.16, 0.19)
	peak_mat.roughness = 0.95
	var peaks: Array[Dictionary] = [
		{"pos": Vector3(-390.0, 22.0, -385.0), "r": 55.0, "h": 62.0},
		{"pos": Vector3(-245.0, 16.0, -258.0), "r": 46.0, "h": 42.0},
		{"pos": Vector3(-390.0, 18.0, -265.0), "r": 48.0, "h": 50.0}
	]
	for pk: Dictionary in peaks:
		var mi := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 4.0
		cone.bottom_radius = float(pk["r"])
		cone.height = float(pk["h"])
		cone.radial_segments = 7
		mi.mesh = cone
		var pk_pos: Vector3 = pk["pos"]
		mi.position = pk_pos
		mi.material_override = peak_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_industrial_dockyard() -> void:
	var pad: Rect2 = WorldMapData.get_industrial_pad_rect()
	var cx: float = pad.position.x + pad.size.x * 0.5
	var cz: float = pad.position.y + pad.size.y * 0.5
	_add_visual_slab(Vector3(pad.size.x, 0.06, pad.size.y), Vector3(cx, 0.02, cz), _mat_concrete)

	var container_defs: Array[Dictionary] = [
		{"pos": Vector3(210.0, 1.6, -225.0), "col": Color(0.76, 0.22, 0.16)},
		{"pos": Vector3(210.0, 1.6, -242.0), "col": Color(0.16, 0.38, 0.68)},
		{"pos": Vector3(210.0, 1.6, -259.0), "col": Color(0.84, 0.56, 0.14)},
		{"pos": Vector3(368.0, 1.6, -330.0), "col": Color(0.16, 0.50, 0.34)},
		{"pos": Vector3(368.0, 1.6, -347.0), "col": Color(0.74, 0.24, 0.18)},
		{"pos": Vector3(368.0, 1.6, -364.0), "col": Color(0.22, 0.36, 0.56)}
	]
	var c_mm := MultiMesh.new()
	c_mm.transform_format = MultiMesh.TRANSFORM_3D
	c_mm.use_colors = true
	var c_mesh := BoxMesh.new()
	c_mesh.size = Vector3(12.0, 3.2, 3.4)
	c_mm.mesh = c_mesh
	c_mm.instance_count = container_defs.size()

	for i in range(container_defs.size()):
		var cd: Dictionary = container_defs[i]
		var c_pos: Vector3 = cd["pos"]
		var c_col: Color = cd["col"]
		c_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, c_pos))
		c_mm.set_instance_color(i, c_col)
		var sb := StaticBody3D.new()
		sb.position = c_pos
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(12.0, 3.2, 3.4)
		cs.shape = bs
		sb.add_child(cs)
		add_child(sb)

	var c_mat := StandardMaterial3D.new()
	c_mat.vertex_color_use_as_albedo = true
	c_mat.roughness = 0.72
	var c_mmi := MultiMeshInstance3D.new()
	c_mmi.multimesh = c_mm
	c_mmi.material_override = c_mat
	add_child(c_mmi)

	var wh_mat := StandardMaterial3D.new()
	wh_mat.albedo_color = Color(0.24, 0.27, 0.32)
	wh_mat.roughness = 0.85
	_add_solid_box(Vector3(38.0, 11.0, 22.0), Vector3(325.0, 5.5, -365.0), Vector3.ZERO, wh_mat)

	_add_solid_box(Vector3(7.0, 0.7, 7.0), Vector3(285.0, 0.35, -285.0), Vector3.ZERO, _mat_stripe_yellow)

	var ramp_specs: Array[Dictionary] = [
		{"pos": Vector3(235.0, 1.15, -355.0), "rot": Vector3(14.0, 0.0, 0.0)},
		{"pos": Vector3(345.0, 1.15, -255.0), "rot": Vector3(14.0, 90.0, 0.0)},
		{"pos": Vector3(0.0, 1.05, 310.0),    "rot": Vector3(13.0, 180.0, 0.0)}
	]
	for rs: Dictionary in ramp_specs:
		var r_pos: Vector3 = rs["pos"]
		var r_rot: Vector3 = rs["rot"]
		_add_solid_box(Vector3(9.5, 0.8, 12.0), r_pos, r_rot, _mat_ramp)


func _build_urban_buildings_multimesh() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	var block_centers: Array[Vector2] = [
		Vector2(-80.0, -90.0),
		Vector2(80.0, -90.0),
		Vector2(-65.0, 68.0),
		Vector2(80.0, 90.0),
		Vector2(-265.0, 88.0),
		Vector2(-265.0, -88.0),
		Vector2(-265.0, 285.0),
		Vector2(-80.0, 285.0),
		Vector2(80.0, 285.0),
		Vector2(265.0, 88.0),
		Vector2(265.0, -88.0)
	]

	var palette: Array[Color] = [
		Color(0.22, 0.26, 0.34),
		Color(0.28, 0.25, 0.30),
		Color(0.19, 0.23, 0.30),
		Color(0.32, 0.28, 0.26),
		Color(0.24, 0.30, 0.36)
	]

	var grid_offsets: Array[float] = [-26.0, 26.0]
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []

	for bc: Vector2 in block_centers:
		for gx: float in grid_offsets:
			for gz: float in grid_offsets:
				var px: float = bc.x + gx + rng.randf_range(-3.0, 3.0)
				var pz: float = bc.y + gz + rng.randf_range(-3.0, 3.0)
				if Vector2(px, pz).length() < 56.0:
					continue
				if Vector2(px, pz).distance_to(Vector2(-115.0, 95.0)) < 32.0:
					continue

				var bw: float = rng.randf_range(16.0, 26.0)
				var bd: float = rng.randf_range(16.0, 26.0)
				var bh: float = rng.randf_range(12.0, 42.0)
				var xf := Transform3D(Basis().scaled(Vector3(bw, bh, bd)), Vector3(px, bh * 0.5, pz))
				transforms.append(xf)
				colors.append(palette[rng.randi() % palette.size()])

				var sb := StaticBody3D.new()
				sb.position = Vector3(px, bh * 0.5, pz)
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(bw, bh, bd)
				cs.shape = bs
				sb.add_child(cs)
				add_child(sb)

	var b_tex: ImageTexture = _make_speckled_texture(Color(0.85, 0.88, 0.94), 0.04, 16, 0.55, 707)
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_texture = b_tex
	b_mat.vertex_color_use_as_albedo = true
	b_mat.uv1_triplanar = true
	b_mat.uv1_scale = Vector3(0.18, 0.18, 0.18)
	b_mat.roughness = 0.78

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	mm.mesh = unit_box
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = b_mat
	add_child(mmi)


func _build_trees_and_coastal_scenery_multimesh() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var tree_positions: Array[Vector3] = []

	for x in range(-390, 391, 34):
		tree_positions.append(Vector3(float(x), 0.0, 444.0))
	for z in range(-390, 391, 34):
		tree_positions.append(Vector3(444.0, 0.0, float(z)))
	for z in range(-380, 381, 42):
		tree_positions.append(Vector3(-444.0, 0.0, float(z)))
	for x in range(-380, 381, 42):
		tree_positions.append(Vector3(float(x), 0.0, -444.0))

	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	var trunk_cyl := CylinderMesh.new()
	trunk_cyl.top_radius = 0.22
	trunk_cyl.bottom_radius = 0.34
	trunk_cyl.height = 4.6
	trunk_cyl.radial_segments = 6
	trunk_mm.mesh = trunk_cyl
	trunk_mm.instance_count = tree_positions.size()

	var crown_mm := MultiMesh.new()
	crown_mm.transform_format = MultiMesh.TRANSFORM_3D
	var crown_cone := CylinderMesh.new()
	crown_cone.top_radius = 0.2
	crown_cone.bottom_radius = 2.6
	crown_cone.height = 4.8
	crown_cone.radial_segments = 6
	crown_mm.mesh = crown_cone
	crown_mm.instance_count = tree_positions.size()

	for i in range(tree_positions.size()):
		var p: Vector3 = tree_positions[i]
		var sc: float = rng.randf_range(0.85, 1.35)
		trunk_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc, sc)), p + Vector3(0.0, 2.3 * sc, 0.0)))
		crown_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc, sc)), p + Vector3(0.0, 5.4 * sc, 0.0)))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.22, 0.14)
	var trunk_mmi := MultiMeshInstance3D.new()
	trunk_mmi.multimesh = trunk_mm
	trunk_mmi.material_override = trunk_mat
	trunk_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trunk_mmi)

	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.11, 0.32, 0.16)
	var crown_mmi := MultiMeshInstance3D.new()
	crown_mmi.multimesh = crown_mm
	crown_mmi.material_override = crown_mat
	crown_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crown_mmi)


func _build_repair_stations() -> void:
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(0.12, 0.88, 0.45, 0.45)
	beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(0.15, 0.95, 0.50)
	beacon_mat.emission_energy_multiplier = 1.6

	var canopy_mat := StandardMaterial3D.new()
	canopy_mat.albedo_color = Color(0.14, 0.54, 0.38)
	var post_offsets: Array[float] = [-6.0, 6.0]

	for st: Vector2 in WorldMapData.get_repair_stations():
		var ring := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 5.5
		cyl.bottom_radius = 5.5
		cyl.height = 0.25
		cyl.radial_segments = 16
		ring.mesh = cyl
		ring.position = Vector3(st.x, 0.14, st.y)
		ring.material_override = beacon_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)

		_add_visual_slab(Vector3(14.0, 0.6, 8.0), Vector3(st.x, 4.8, st.y), canopy_mat)
		for p_x: float in post_offsets:
			_add_solid_box(Vector3(0.7, 4.8, 0.7), Vector3(st.x + p_x, 2.4, st.y - 3.2), Vector3.ZERO, _mat_guardrail)


func _build_outer_guardrails() -> void:
	var edge: float = 456.0
	var span: float = edge * 2.0
	_add_solid_box(Vector3(span, 2.0, 1.6), Vector3(0.0, 1.0, -edge), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(span, 2.0, 1.6), Vector3(0.0, 1.0, edge), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(1.6, 2.0, span), Vector3(-edge, 1.0, 0.0), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(1.6, 2.0, span), Vector3(edge, 1.0, 0.0), Vector3.ZERO, _mat_guardrail)
