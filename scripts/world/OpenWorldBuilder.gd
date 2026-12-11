extends Node3D

@onready var sun_light: DirectionalLight3D = $SunLight
@onready var player_car: CarPhysics = $PlayerCar
@onready var hud: HUDController = $DrivingHUD

const LIGHTNING_INTERVAL_SEC := 180.0
const LIGHTNING_DURATION_SEC := 0.30

var world_env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial
var waypoint_graph: WaypointGraph
var traffic_manager: TrafficManager
var pedestrian_manager: PedestrianManager
var wanted_system: WantedSystem
var mission_manager: MissionManager

var _current_zone: String = ""
var _zone_check_timer: float = 0.0
var _map_marker_timer: float = 0.0

var _weather_mode: int = GameConfig.WeatherMode.PETANG
var _graphics_quality: int = 1
var _audio_enabled: bool = true
var _master_volume: float = 0.85

var _rain_emitter: CPUParticles3D
var _rain_mat: StandardMaterial3D
var _rain_player: AudioStreamPlayer
var _thunder_player: AudioStreamPlayer

var _base_sun_energy: float = 1.0
var _base_sun_color: Color = Color(1.0, 0.85, 0.68)
var _base_ambient_energy: float = 0.78
var _lightning_timer: float = LIGHTNING_INTERVAL_SEC
var _lightning_flash_timer: float = 0.0
var _thunder_delay_timer: float = -1.0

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
var _mat_obelisk: StandardMaterial3D

# Living City Building Materials & Tiered Detail Layers
var _mat_building_facade: StandardMaterial3D
var _mat_building_roof: StandardMaterial3D
var _mat_shop_awning: StandardMaterial3D
var _mat_beacon_red: StandardMaterial3D
var _mat_billboard: StandardMaterial3D
var _mat_lamp_bulb: StandardMaterial3D
var _building_detail_med_group: Node3D
var _building_detail_high_group: Node3D
var _streetlamp_group: Node3D


func _ready() -> void:
	_setup_outlaw_atmosphere()
	_create_procedural_materials()
	_build_island_and_ocean()
	_build_flat_road_network()
	_build_central_roundabout()
	_build_mountain_touge_pass()
	_build_industrial_dockyard()
	_build_urban_buildings_multimesh()
	_build_downtown_streetlamps_multimesh()
	_build_trees_and_coastal_scenery_multimesh()
	_build_repair_stations()
	_build_outer_guardrails()
	_setup_weather_rain_and_audio()

	player_car.set_spawn_transform(player_car.global_transform)
	_apply_garage_vehicle_build()
	hud.bind_vehicle(player_car)

	_setup_phase4_ai()
	_setup_phase5_missions()

	if not GameConfig.settings_changed.is_connected(_apply_graphics_settings):
		GameConfig.settings_changed.connect(_apply_graphics_settings)
	_apply_graphics_settings(GameConfig.settings)

	_current_zone = WorldMapData.get_zone_name(player_car.global_position)
	hud.set_zone_name(_current_zone, false)


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_graphics_settings):
		GameConfig.settings_changed.disconnect(_apply_graphics_settings)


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

	_update_weather_effects(delta)


func _apply_graphics_settings(cfg: Dictionary) -> void:
	_graphics_quality = clampi(int(cfg.get("graphics_quality", 1)), 0, 2)
	_audio_enabled = bool(cfg.get("audio_enabled", true))
	_master_volume = clampf(float(cfg.get("audio_volume", 0.85)), 0.0, 1.2)
	var new_weather: int = posmod(int(cfg.get("weather_mode", GameConfig.WeatherMode.PETANG)), GameConfig.WEATHER_COUNT)

	var vp: Viewport = get_viewport()
	var cam: Camera3D = player_car.get_node_or_null("CameraPivot/Camera3D") as Camera3D if player_car != null else null

	if _graphics_quality == 0:
		vp.scaling_3d_scale = 0.65
		if cam != null:
			cam.far = 240.0
	elif _graphics_quality == 1:
		vp.scaling_3d_scale = 0.80
		if cam != null:
			cam.far = 360.0
	else:
		vp.scaling_3d_scale = 1.0
		if cam != null:
			cam.far = 480.0

	if _building_detail_med_group != null:
		_building_detail_med_group.visible = (_graphics_quality >= 1)
	if _building_detail_high_group != null:
		_building_detail_high_group.visible = (_graphics_quality >= 2)
	if _streetlamp_group != null:
		_streetlamp_group.visible = (_graphics_quality >= 1)

	_apply_weather_mode(new_weather)


func _setup_outlaw_atmosphere() -> void:
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.06, 0.10, 0.22)
	_sky_mat.sky_horizon_color = Color(0.58, 0.30, 0.20)
	_sky_mat.ground_bottom_color = Color(0.05, 0.08, 0.14)
	_sky_mat.ground_horizon_color = Color(0.24, 0.18, 0.18)
	sky.sky_material = _sky_mat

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


func _create_baked_rain_wav() -> AudioStreamWAV:
	var mix_rate: int = 11025
	var sample_count: int = 27562
	var crossfade_len: int = 1200
	var rng := RandomNumberGenerator.new()
	rng.seed = 6901

	var raw_samples: PackedFloat32Array = PackedFloat32Array()
	raw_samples.resize(sample_count + crossfade_len)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(sample_count + crossfade_len):
		var white: float = rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.72 + white * 0.28
		lp2 = lp2 * 0.90 + lp1 * 0.10
		var patter: float = white * 0.16 if rng.randf() > 0.985 else 0.0
		raw_samples[i] = clampf((lp1 * 0.62 + lp2 * 0.45 + patter) * 1.15, -1.0, 1.0)

	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var s: float = raw_samples[i]
		if i < crossfade_len:
			var t: float = float(i) / float(crossfade_len)
			var tail_s: float = raw_samples[sample_count + i]
			s = lerpf(tail_s, s, t)
		var pcm: int = clampi(int(round(s * 26500.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	wav.data = data
	return wav


func _create_baked_thunder_wav() -> AudioStreamWAV:
	var mix_rate: int = 11025
	var sample_count: int = 30870
	var rng := RandomNumberGenerator.new()
	rng.seed = 6902
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var lp: float = 0.0
	for i in range(sample_count):
		var t_norm: float = float(i) / float(sample_count)
		var t_sec: float = float(i) / float(mix_rate)
		var attack: float = clampf(t_sec / 0.08, 0.0, 1.0)
		var decay: float = exp(-t_norm * 3.1)
		var roll_mod: float = 0.72 + 0.28 * sin(t_sec * TAU * 2.4)
		var noise_v: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.94 + noise_v * 0.06
		var sub_boom: float = sin(t_sec * TAU * 42.0) * 0.35 + sin(t_sec * TAU * 68.0) * 0.20
		var crack: float = noise_v * 0.45 * exp(-t_sec * 16.0)
		var s: float = clampf((lp * 2.1 + sub_boom + crack) * attack * decay * roll_mod, -1.0, 1.0)
		var pcm: int = clampi(int(round(s * 30500.0)), -32768, 32767)
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	return wav


func _setup_weather_rain_and_audio() -> void:
	_rain_mat = StandardMaterial3D.new()
	_rain_mat.albedo_color = Color(0.76, 0.84, 0.96, 0.46)
	_rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.028, 0.95, 0.028)
	drop_mesh.material = _rain_mat

	_rain_emitter = CPUParticles3D.new()
	_rain_emitter.name = "WeatherRainParticles"
	_rain_emitter.mesh = drop_mesh
	_rain_emitter.amount = 80
	_rain_emitter.lifetime = 0.78
	_rain_emitter.preprocess = 0.5
	_rain_emitter.emitting = false
	_rain_emitter.visible = false
	_rain_emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain_emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_emitter.emission_box_extents = Vector3(22.0, 2.0, 26.0)
	_rain_emitter.direction = Vector3(0.06, -1.0, 0.04)
	_rain_emitter.spread = 4.0
	_rain_emitter.gravity = Vector3(0.0, -12.0, 0.0)
	_rain_emitter.initial_velocity_min = 24.0
	_rain_emitter.initial_velocity_max = 32.0
	add_child(_rain_emitter)

	_rain_player = AudioStreamPlayer.new()
	_rain_player.stream = _create_baked_rain_wav()
	_rain_player.volume_db = -12.0
	add_child(_rain_player)

	_thunder_player = AudioStreamPlayer.new()
	_thunder_player.stream = _create_baked_thunder_wav()
	_thunder_player.volume_db = -2.0
	add_child(_thunder_player)


func _apply_weather_mode(mode: int) -> void:
	var prev_mode: int = _weather_mode
	_weather_mode = posmod(mode, GameConfig.WEATHER_COUNT)

	if world_env == null or world_env.environment == null or _sky_mat == null:
		return

	var env: Environment = world_env.environment
	var q_fog_mult: float = 1.25 if _graphics_quality == 0 else (1.0 if _graphics_quality == 1 else 0.85)

	var sun_rot_deg := Vector3(-28.0, -35.0, 0.0)
	var sun_col := Color(1.0, 0.88, 0.72)
	var sun_energy: float = 1.10
	var allow_sun_shadows: bool = true

	var sky_top := Color(0.06, 0.10, 0.22)
	var sky_hor := Color(0.58, 0.30, 0.20)
	var gnd_bot := Color(0.05, 0.08, 0.14)
	var gnd_hor := Color(0.24, 0.18, 0.18)

	var amb_source: Environment.AmbientSource = Environment.AMBIENT_SOURCE_SKY
	var amb_col := Color(0.65, 0.72, 0.85)
	var amb_energy: float = 0.78
	var fog_col := Color(0.26, 0.20, 0.24)
	var fog_dens: float = 0.0032
	var obelisk_glow: float = 0.75
	var window_glow: float = 0.85
	var lamp_glow: float = 0.45
	var wet_level: float = 0.0

	match _weather_mode:
		GameConfig.WeatherMode.PAGI:
			sun_rot_deg = Vector3(-24.0, 52.0, 0.0)
			sun_col = Color(1.0, 0.94, 0.82)
			sun_energy = 1.18
			sky_top = Color(0.22, 0.50, 0.84)
			sky_hor = Color(0.84, 0.88, 0.86)
			gnd_bot = Color(0.14, 0.20, 0.24)
			gnd_hor = Color(0.54, 0.60, 0.62)
			amb_energy = 0.88
			fog_col = Color(0.76, 0.84, 0.88)
			fog_dens = 0.0022
			obelisk_glow = 0.45
			window_glow = 0.22
			lamp_glow = 0.12
		GameConfig.WeatherMode.TENGAH_HARI:
			sun_rot_deg = Vector3(-72.0, -20.0, 0.0)
			sun_col = Color(1.0, 0.98, 0.92)
			sun_energy = 1.48
			sky_top = Color(0.14, 0.46, 0.90)
			sky_hor = Color(0.68, 0.84, 0.98)
			gnd_bot = Color(0.18, 0.24, 0.28)
			gnd_hor = Color(0.56, 0.66, 0.74)
			amb_energy = 1.00
			fog_col = Color(0.74, 0.85, 0.95)
			fog_dens = 0.0014
			obelisk_glow = 0.35
			window_glow = 0.08
			lamp_glow = 0.0
		GameConfig.WeatherMode.PETANG:
			sun_rot_deg = Vector3(-18.0, -48.0, 0.0)
			sun_col = Color(1.0, 0.68, 0.42)
			sun_energy = 1.12
			sky_top = Color(0.08, 0.12, 0.28)
			sky_hor = Color(0.66, 0.32, 0.20)
			gnd_bot = Color(0.06, 0.08, 0.14)
			gnd_hor = Color(0.28, 0.18, 0.18)
			amb_energy = 0.78
			fog_col = Color(0.32, 0.22, 0.24)
			fog_dens = 0.0030
			obelisk_glow = 0.85
			window_glow = 0.95
			lamp_glow = 1.10
		GameConfig.WeatherMode.MALAM:
			sun_rot_deg = Vector3(-42.0, 32.0, 0.0)
			sun_col = Color(0.66, 0.76, 0.96)
			sun_energy = 0.56
			allow_sun_shadows = false
			sky_top = Color(0.015, 0.025, 0.065)
			sky_hor = Color(0.045, 0.065, 0.130)
			gnd_bot = Color(0.020, 0.028, 0.050)
			gnd_hor = Color(0.045, 0.060, 0.105)
			amb_source = Environment.AMBIENT_SOURCE_COLOR
			amb_col = Color(0.56, 0.64, 0.80)
			amb_energy = 0.72
			fog_col = Color(0.05, 0.07, 0.13)
			fog_dens = 0.0022
			obelisk_glow = 1.55
			window_glow = 1.85
			lamp_glow = 2.40
		GameConfig.WeatherMode.TENGAH_MALAM:
			sun_rot_deg = Vector3(-56.0, 18.0, 0.0)
			sun_col = Color(0.58, 0.68, 0.88)
			sun_energy = 0.48
			allow_sun_shadows = false
			sky_top = Color(0.004, 0.008, 0.022)
			sky_hor = Color(0.018, 0.028, 0.058)
			gnd_bot = Color(0.008, 0.012, 0.024)
			gnd_hor = Color(0.020, 0.028, 0.050)
			amb_source = Environment.AMBIENT_SOURCE_COLOR
			amb_col = Color(0.50, 0.58, 0.72)
			amb_energy = 0.62
			fog_col = Color(0.025, 0.035, 0.065)
			fog_dens = 0.0025
			obelisk_glow = 1.85
			window_glow = 1.55
			lamp_glow = 2.60
		GameConfig.WeatherMode.KABUS_TEBAL:
			sun_rot_deg = Vector3(-40.0, -15.0, 0.0)
			sun_col = Color(0.86, 0.90, 0.92)
			sun_energy = 0.72
			allow_sun_shadows = false
			sky_top = Color(0.46, 0.52, 0.56)
			sky_hor = Color(0.68, 0.72, 0.75)
			gnd_bot = Color(0.32, 0.36, 0.38)
			gnd_hor = Color(0.62, 0.66, 0.70)
			amb_energy = 0.92
			fog_col = Color(0.66, 0.70, 0.74)
			fog_dens = 0.0145
			obelisk_glow = 1.25
			window_glow = 1.35
			lamp_glow = 1.85
		GameConfig.WeatherMode.HUJAN_RENYAI:
			sun_rot_deg = Vector3(-45.0, -30.0, 0.0)
			sun_col = Color(0.76, 0.82, 0.90)
			sun_energy = 0.68
			allow_sun_shadows = false
			sky_top = Color(0.18, 0.23, 0.30)
			sky_hor = Color(0.38, 0.43, 0.50)
			gnd_bot = Color(0.10, 0.13, 0.18)
			gnd_hor = Color(0.28, 0.32, 0.38)
			amb_energy = 0.84
			fog_col = Color(0.36, 0.41, 0.48)
			fog_dens = 0.0052
			obelisk_glow = 1.15
			window_glow = 1.25
			lamp_glow = 1.75
			wet_level = 0.55
		GameConfig.WeatherMode.HUJAN_LEBAT:
			sun_rot_deg = Vector3(-50.0, -25.0, 0.0)
			sun_col = Color(0.62, 0.69, 0.80)
			sun_energy = 0.54
			allow_sun_shadows = false
			sky_top = Color(0.08, 0.11, 0.17)
			sky_hor = Color(0.22, 0.26, 0.33)
			gnd_bot = Color(0.06, 0.08, 0.12)
			gnd_hor = Color(0.18, 0.22, 0.28)
			amb_source = Environment.AMBIENT_SOURCE_COLOR
			amb_col = Color(0.54, 0.60, 0.70)
			amb_energy = 0.74
			fog_col = Color(0.22, 0.26, 0.33)
			fog_dens = 0.0078
			obelisk_glow = 1.45
			window_glow = 1.65
			lamp_glow = 2.20
			wet_level = 1.00

	_sky_mat.sky_top_color = sky_top
	_sky_mat.sky_horizon_color = sky_hor
	_sky_mat.ground_bottom_color = gnd_bot
	_sky_mat.ground_horizon_color = gnd_hor

	env.ambient_light_source = amb_source
	env.ambient_light_color = amb_col
	env.ambient_light_energy = amb_energy
	env.fog_light_color = fog_col
	env.fog_density = fog_dens * q_fog_mult

	_base_sun_energy = sun_energy
	_base_sun_color = sun_col
	_base_ambient_energy = amb_energy

	if sun_light != null:
		sun_light.rotation_degrees = sun_rot_deg
		sun_light.light_color = sun_col
		sun_light.light_energy = sun_energy
		sun_light.shadow_enabled = (_graphics_quality >= 2) and allow_sun_shadows
		if sun_light.shadow_enabled:
			sun_light.directional_shadow_max_distance = 75.0

	if _mat_obelisk != null:
		_mat_obelisk.emission_energy_multiplier = obelisk_glow
	if _mat_building_facade != null:
		_mat_building_facade.emission_energy_multiplier = window_glow
	if _mat_shop_awning != null:
		_mat_shop_awning.emission_energy_multiplier = clampf(window_glow * 0.65, 0.15, 1.35)
	if _mat_billboard != null:
		_mat_billboard.emission_energy_multiplier = clampf(window_glow * 0.90, 0.35, 1.85)
	if _mat_lamp_bulb != null:
		_mat_lamp_bulb.emission_energy_multiplier = lamp_glow

	_apply_wet_surface_materials(wet_level)
	_apply_rain_emitter_and_audio()

	if _weather_mode == GameConfig.WeatherMode.HUJAN_LEBAT:
		if prev_mode != GameConfig.WeatherMode.HUJAN_LEBAT:
			_lightning_timer = LIGHTNING_INTERVAL_SEC
			_lightning_flash_timer = 0.0
			_thunder_delay_timer = -1.0
	else:
		_lightning_timer = LIGHTNING_INTERVAL_SEC
		_lightning_flash_timer = 0.0
		_thunder_delay_timer = -1.0


func _apply_wet_surface_materials(wet_level: float) -> void:
	if _mat_asphalt != null:
		_mat_asphalt.roughness = lerpf(0.92, 0.24, wet_level)
		_mat_asphalt.metallic = lerpf(0.0, 0.18, wet_level)
	if _mat_touge != null:
		_mat_touge.roughness = lerpf(0.90, 0.26, wet_level)
		_mat_touge.metallic = lerpf(0.0, 0.16, wet_level)
	if _mat_concrete != null:
		_mat_concrete.roughness = lerpf(0.88, 0.34, wet_level)


func _apply_rain_emitter_and_audio() -> void:
	var is_light_rain: bool = (_weather_mode == GameConfig.WeatherMode.HUJAN_RENYAI)
	var is_heavy_rain: bool = (_weather_mode == GameConfig.WeatherMode.HUJAN_LEBAT)
	var is_raining: bool = is_light_rain or is_heavy_rain

	if _rain_emitter != null:
		if is_raining:
			var target_amt: int = 80
			if is_heavy_rain:
				target_amt = 85 if _graphics_quality == 0 else (150 if _graphics_quality == 1 else 210)
			else:
				target_amt = 42 if _graphics_quality == 0 else (76 if _graphics_quality == 1 else 115)
			if _rain_emitter.amount != target_amt:
				_rain_emitter.amount = target_amt
			_rain_emitter.initial_velocity_min = 28.0 if is_heavy_rain else 20.0
			_rain_emitter.initial_velocity_max = 36.0 if is_heavy_rain else 26.0
			if _rain_mat != null:
				_rain_mat.albedo_color = Color(0.80, 0.87, 0.96, 0.56) if is_heavy_rain else Color(0.74, 0.82, 0.94, 0.36)
			_rain_emitter.visible = true
			_rain_emitter.emitting = true
		else:
			_rain_emitter.emitting = false
			_rain_emitter.visible = false

	if _rain_player != null:
		if is_raining and _audio_enabled and _master_volume > 0.01:
			var base_db: float = -6.5 if is_heavy_rain else -12.5
			_rain_player.volume_db = base_db + linear_to_db(maxf(_master_volume, 0.02))
			_rain_player.pitch_scale = 1.06 if is_heavy_rain else 0.94
			if not _rain_player.playing:
				_rain_player.play()
		elif _rain_player.playing:
			_rain_player.stop()


func _update_weather_effects(delta: float) -> void:
	var is_raining: bool = (_weather_mode == GameConfig.WeatherMode.HUJAN_RENYAI) or (_weather_mode == GameConfig.WeatherMode.HUJAN_LEBAT)
	if is_raining and _rain_emitter != null and player_car != null:
		var ahead: Vector3 = -player_car.global_transform.basis.z * clampf(player_car.forward_speed * 0.45, 0.0, 14.0)
		_rain_emitter.global_position = player_car.global_position + ahead + Vector3(0.0, 14.5, 0.0)

	if _weather_mode != GameConfig.WeatherMode.HUJAN_LEBAT:
		return

	# Kilat tepat setiap 3 minit (180 saat) semasa Hujan Lebat
	_lightning_timer -= delta
	if _lightning_timer <= 0.0:
		_lightning_timer = LIGHTNING_INTERVAL_SEC
		_lightning_flash_timer = LIGHTNING_DURATION_SEC
		_thunder_delay_timer = 0.65

	if _lightning_flash_timer > 0.0:
		_lightning_flash_timer = maxf(0.0, _lightning_flash_timer - delta)
		var norm: float = _lightning_flash_timer / LIGHTNING_DURATION_SEC
		var pulse: float = 1.0 if (norm > 0.72 or (norm > 0.22 and norm < 0.48)) else 0.25
		if sun_light != null:
			sun_light.light_color = _base_sun_color.lerp(Color(0.92, 0.96, 1.0), pulse)
			sun_light.light_energy = _base_sun_energy + pulse * 2.1
		if world_env != null and world_env.environment != null:
			world_env.environment.ambient_light_energy = _base_ambient_energy + pulse * 0.85
		if _lightning_flash_timer <= 0.0:
			if sun_light != null:
				sun_light.light_color = _base_sun_color
				sun_light.light_energy = _base_sun_energy
			if world_env != null and world_env.environment != null:
				world_env.environment.ambient_light_energy = _base_ambient_energy

	if _thunder_delay_timer >= 0.0:
		_thunder_delay_timer -= delta
		if _thunder_delay_timer <= 0.0:
			_thunder_delay_timer = -1.0
			if _audio_enabled and _master_volume > 0.01 and _thunder_player != null:
				_thunder_player.volume_db = -1.5 + linear_to_db(maxf(_master_volume, 0.02))
				_thunder_player.play()


# --- Procedural Tiled Textures ---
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


func _create_building_facade_textures() -> Array[ImageTexture]:
	# Generates 128x128 architectural window grid + matching window-only emission map
	var sz: int = 128
	var img_alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var img_emi: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202613

	# 8 rows (floors) x 8 columns (window bays) -> 16x16 px per cell
	var lit_state: Array[int] = []
	lit_state.resize(64)
	for idx in range(64):
		var roll: float = rng.randf()
		if roll < 0.30:
			lit_state[idx] = 1 # Warm gold office/apartment light
		elif roll < 0.44:
			lit_state[idx] = 2 # Cool cyan/white LED room light
		else:
			lit_state[idx] = 0 # Unlit reflective dark glass

	for y in range(sz):
		var cell_y: int = int(y / 16)
		var local_y: int = y % 16
		var is_spandrel: bool = (local_y <= 2 or local_y >= 14)
		for x in range(sz):
			var cell_x: int = int(x / 16)
			var local_x: int = x % 16
			var is_mullion: bool = (local_x <= 1 or local_x >= 14)
			var jitter: float = rng.randf_range(-0.025, 0.025)

			if is_spandrel or is_mullion:
				# Concrete wall / structural frame
				var wall_v: float = clampf(0.84 + jitter, 0.74, 0.94)
				img_alb.set_pixel(x, y, Color(wall_v, wall_v, wall_v * 1.02, 1.0))
				img_emi.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))
			else:
				var state: int = lit_state[cell_y * 8 + cell_x]
				# Subtle blind/curtain gradient inside window pane
				var pane_grad: float = 1.0 - (float(local_y - 3) / 11.0) * 0.18
				if state == 1:
					var warm_c := Color(0.98 * pane_grad, 0.80 * pane_grad, 0.46 * pane_grad, 1.0)
					img_alb.set_pixel(x, y, warm_c)
					img_emi.set_pixel(x, y, Color(0.95 * pane_grad, 0.72 * pane_grad, 0.32 * pane_grad, 1.0))
				elif state == 2:
					var cool_c := Color(0.76 * pane_grad, 0.90 * pane_grad, 1.0 * pane_grad, 1.0)
					img_alb.set_pixel(x, y, cool_c)
					img_emi.set_pixel(x, y, Color(0.58 * pane_grad, 0.82 * pane_grad, 0.98 * pane_grad, 1.0))
				else:
					var dark_v: float = clampf(0.24 * pane_grad + jitter, 0.15, 0.34)
					img_alb.set_pixel(x, y, Color(dark_v, dark_v * 1.08, dark_v * 1.24, 1.0))
					img_emi.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))

	img_alb.generate_mipmaps()
	img_emi.generate_mipmaps()
	var out: Array[ImageTexture] = [
		ImageTexture.create_from_image(img_alb),
		ImageTexture.create_from_image(img_emi)
	]
	return out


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

	# Architectural Building Materials
	var facade_textures: Array[ImageTexture] = _create_building_facade_textures()
	_mat_building_facade = StandardMaterial3D.new()
	_mat_building_facade.albedo_texture = facade_textures[0]
	_mat_building_facade.vertex_color_use_as_albedo = true
	_mat_building_facade.uv1_triplanar = true
	_mat_building_facade.uv1_scale = Vector3(0.055, 0.055, 0.055)
	_mat_building_facade.roughness = 0.52
	_mat_building_facade.metallic = 0.18
	_mat_building_facade.emission_enabled = true
	_mat_building_facade.emission = Color(1.0, 0.96, 0.88)
	_mat_building_facade.emission_texture = facade_textures[1]
	_mat_building_facade.emission_energy_multiplier = 0.85

	_mat_building_roof = StandardMaterial3D.new()
	_mat_building_roof.vertex_color_use_as_albedo = true
	_mat_building_roof.roughness = 0.76
	_mat_building_roof.metallic = 0.22

	_mat_shop_awning = StandardMaterial3D.new()
	_mat_shop_awning.vertex_color_use_as_albedo = true
	_mat_shop_awning.roughness = 0.45
	_mat_shop_awning.emission_enabled = true
	_mat_shop_awning.emission = Color(1.0, 0.92, 0.78)
	_mat_shop_awning.emission_energy_multiplier = 0.55

	_mat_beacon_red = StandardMaterial3D.new()
	_mat_beacon_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_beacon_red.albedo_color = Color(1.0, 0.16, 0.14)

	_mat_billboard = StandardMaterial3D.new()
	_mat_billboard.vertex_color_use_as_albedo = true
	_mat_billboard.roughness = 0.35
	_mat_billboard.emission_enabled = true
	_mat_billboard.emission = Color(0.95, 0.96, 1.0)
	_mat_billboard.emission_energy_multiplier = 0.95

	_mat_lamp_bulb = StandardMaterial3D.new()
	_mat_lamp_bulb.albedo_color = Color(1.0, 0.94, 0.78)
	_mat_lamp_bulb.emission_enabled = true
	_mat_lamp_bulb.emission = Color(1.0, 0.88, 0.62)
	_mat_lamp_bulb.emission_energy_multiplier = 1.2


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
	_add_solid_box(Vector3(1040.0, 2.0, 1040.0), Vector3(0.0, -1.0, 0.0), Vector3.ZERO, _mat_grass, false)

	_add_visual_slab(Vector3(1040.0, 0.05, 86.0), Vector3(0.0, 0.01, 477.0), _mat_sand)
	_add_visual_slab(Vector3(86.0, 0.05, 1040.0), Vector3(477.0, 0.01, 0.0), _mat_sand)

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
			continue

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
	_mat_obelisk = StandardMaterial3D.new()
	_mat_obelisk.albedo_color = Color(0.14, 0.18, 0.26)
	_mat_obelisk.emission_enabled = true
	_mat_obelisk.emission = Color(0.98, 0.48, 0.14)
	_mat_obelisk.emission_energy_multiplier = 0.75
	obelisk.material_override = _mat_obelisk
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
	# Ends flush at Z = -409.5 (southern edge of 20m North Highway centered at Z = -420.0)
	var p_exit := Vector3(-165.0, 0.02, -409.5)

	_add_ramp_between(p_entry, p_hp1_in, 13.0, _mat_touge)
	_add_ramp_between(p_hp1_out, p_sum_in, 13.0, _mat_touge)
	_add_ramp_between(p_sum_out, p_hp2_in, 13.0, _mat_touge)
	_add_ramp_between(p_hp2_out, p_exit, 13.0, _mat_touge)

	# T-junction safety guardrail on northern shoulder of North Highway (Z = -431.5)
	_add_solid_box(Vector3(24.0, 1.5, 1.2), Vector3(-165.0, 0.75, -431.5), Vector3.ZERO, _mat_guardrail)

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

	# Stunt Launch Ramps placed safely clear of main traffic roads with flush bottom lips
	var ramp_specs: Array[Dictionary] = [
		{"pos": Vector3(235.0, 0.96, -355.0), "rot": Vector3(14.0, 0.0, 0.0)},
		{"pos": Vector3(345.0, 0.96, -255.0), "rot": Vector3(14.0, 90.0, 0.0)},
		{"pos": Vector3(120.0, 0.85, 448.0),  "rot": Vector3(13.0, 90.0, 0.0)}
	]
	for rs: Dictionary in ramp_specs:
		var r_pos: Vector3 = rs["pos"]
		var r_rot: Vector3 = rs["rot"]
		_add_solid_box(Vector3(9.5, 0.8, 12.0), r_pos, r_rot, _mat_ramp)


func _build_multimesh_unit_boxes(xforms: Array[Transform3D], cols: Array[Color], mat: StandardMaterial3D, parent_node: Node3D) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	mm.mesh = unit_box
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(mmi)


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

	var facade_palette: Array[Color] = [
		Color(0.56, 0.64, 0.76),
		Color(0.68, 0.62, 0.66),
		Color(0.52, 0.60, 0.72),
		Color(0.74, 0.68, 0.60),
		Color(0.58, 0.70, 0.76),
		Color(0.64, 0.66, 0.70)
	]

	var awning_palette: Array[Color] = [
		Color(0.92, 0.42, 0.16),
		Color(0.14, 0.66, 0.76),
		Color(0.88, 0.68, 0.16),
		Color(0.18, 0.72, 0.44),
		Color(0.82, 0.24, 0.36)
	]

	var billboard_palette: Array[Color] = [
		Color(0.16, 0.76, 0.96),
		Color(0.98, 0.54, 0.18),
		Color(0.24, 0.90, 0.56),
		Color(0.94, 0.28, 0.56)
	]

	var grid_offsets: Array[float] = [-26.0, 26.0]

	# Base tier (All Quality Levels: 0, 1, 2)
	var main_xforms: Array[Transform3D] = []
	var main_cols: Array[Color] = []
	var crown_xforms: Array[Transform3D] = []
	var crown_cols: Array[Color] = []
	var awning_xforms: Array[Transform3D] = []
	var awning_cols: Array[Color] = []

	# Medium+ tier (Quality >= 1): rooftop water tanks/HVAC + red aviation warning beacons
	var roof_prop_xforms: Array[Transform3D] = []
	var roof_prop_cols: Array[Color] = []
	var beacon_xforms: Array[Transform3D] = []
	var beacon_cols: Array[Color] = []

	# High tier (Quality == 2): vertical facade architectural fins + glowing rooftop billboards
	var fin_xforms: Array[Transform3D] = []
	var fin_cols: Array[Color] = []
	var board_xforms: Array[Transform3D] = []
	var board_cols: Array[Color] = []

	for bc: Vector2 in block_centers:
		for gx: float in grid_offsets:
			for gz: float in grid_offsets:
				var px: float = bc.x + gx + rng.randf_range(-2.8, 2.8)
				var pz: float = bc.y + gz + rng.randf_range(-2.8, 2.8)
				if Vector2(px, pz).length() < 56.0:
					continue
				if Vector2(px, pz).distance_to(Vector2(-115.0, 95.0)) < 32.0:
					continue

				var bw: float = rng.randf_range(16.5, 25.5)
				var bd: float = rng.randf_range(16.5, 25.5)
				var bh: float = rng.randf_range(14.0, 46.0)
				var base_col: Color = facade_palette[rng.randi() % facade_palette.size()]

				main_xforms.append(Transform3D(Basis().scaled(Vector3(bw, bh, bd)), Vector3(px, bh * 0.5, pz)))
				main_cols.append(base_col)

				# Physics Collider
				var sb := StaticBody3D.new()
				sb.position = Vector3(px, bh * 0.5, pz)
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(bw, bh, bd)
				cs.shape = bs
				sb.add_child(cs)
				add_child(sb)

				# Ground-Floor Shopfront Canopy / Glowing Signboard (facing road side)
				var aw_col: Color = awning_palette[rng.randi() % awning_palette.size()]
				if absf(gx) >= absf(gz):
					var side_x: float = signf(gx)
					awning_xforms.append(Transform3D(
						Basis().scaled(Vector3(1.4, 0.85, bd * 0.72)),
						Vector3(px + side_x * (bw * 0.5 + 0.65), 3.6, pz)
					))
					awning_cols.append(aw_col)
				else:
					var side_z: float = signf(gz)
					awning_xforms.append(Transform3D(
						Basis().scaled(Vector3(bw * 0.72, 0.85, 1.4)),
						Vector3(px, 3.6, pz + side_z * (bd * 0.5 + 0.65))
					))
					awning_cols.append(aw_col)

				# Stepped Penthouse / Mechanical Crown on mid-to-tall buildings
				var top_y: float = bh
				if bh >= 21.0:
					var cw: float = bw * 0.66
					var cd: float = bd * 0.66
					var ch: float = clampf(bh * 0.14, 2.4, 5.2)
					crown_xforms.append(Transform3D(
						Basis().scaled(Vector3(cw, ch, cd)),
						Vector3(px, bh + ch * 0.5, pz)
					))
					crown_cols.append(base_col.darkened(0.14))
					top_y = bh + ch

				# Medium+ Details: Rooftop Water Tank / HVAC Unit & Red Aviation Beacon
				var tank_w: float = clampf(bw * 0.22, 2.6, 4.4)
				var tank_h: float = 2.2
				roof_prop_xforms.append(Transform3D(
					Basis().scaled(Vector3(tank_w, tank_h, tank_w)),
					Vector3(px + bw * 0.16, top_y + tank_h * 0.5, pz - bd * 0.16)
				))
				roof_prop_cols.append(Color(0.42, 0.46, 0.52))

				if bh >= 28.0:
					beacon_xforms.append(Transform3D(
						Basis().scaled(Vector3(0.75, 0.75, 0.75)),
						Vector3(px, top_y + 0.45, pz)
					))
					beacon_cols.append(Color(1.0, 0.16, 0.14))

				# High Quality Details: Vertical Facade Fins & Glowing Rooftop Billboards
				if bh >= 24.0:
					var fin_col: Color = base_col.darkened(0.24)
					fin_xforms.append(Transform3D(
						Basis().scaled(Vector3(bw + 0.55, bh * 0.96, 1.1)),
						Vector3(px, bh * 0.48, pz)
					))
					fin_cols.append(fin_col)
					fin_xforms.append(Transform3D(
						Basis().scaled(Vector3(1.1, bh * 0.96, bd + 0.55)),
						Vector3(px, bh * 0.48, pz)
					))
					fin_cols.append(fin_col)

				if bh >= 26.0 and rng.randf() > 0.35:
					var bb_col: Color = billboard_palette[rng.randi() % billboard_palette.size()]
					if absf(gx) >= absf(gz):
						var sx: float = signf(gx)
						board_xforms.append(Transform3D(
							Basis().scaled(Vector3(0.45, 2.8, bd * 0.64)),
							Vector3(px + sx * (bw * 0.46), bh - 2.2, pz)
						))
						board_cols.append(bb_col)
					else:
						var sz: float = signf(gz)
						board_xforms.append(Transform3D(
							Basis().scaled(Vector3(bw * 0.64, 2.8, 0.45)),
							Vector3(px, bh - 2.2, pz + sz * (bd * 0.46))
						))
						board_cols.append(bb_col)

	# Build Base Layer (Always visible across Low/Med/High)
	_build_multimesh_unit_boxes(main_xforms, main_cols, _mat_building_facade, self)
	_build_multimesh_unit_boxes(crown_xforms, crown_cols, _mat_building_roof, self)
	_build_multimesh_unit_boxes(awning_xforms, awning_cols, _mat_shop_awning, self)

	# Build Medium+ Layer
	_building_detail_med_group = Node3D.new()
	_building_detail_med_group.name = "BuildingDetailsMed"
	add_child(_building_detail_med_group)
	_build_multimesh_unit_boxes(roof_prop_xforms, roof_prop_cols, _mat_building_roof, _building_detail_med_group)
	_build_multimesh_unit_boxes(beacon_xforms, beacon_cols, _mat_beacon_red, _building_detail_med_group)

	# Build High Quality Layer
	_building_detail_high_group = Node3D.new()
	_building_detail_high_group.name = "BuildingDetailsHigh"
	add_child(_building_detail_high_group)
	_build_multimesh_unit_boxes(fin_xforms, fin_cols, _mat_building_roof, _building_detail_high_group)
	_build_multimesh_unit_boxes(board_xforms, board_cols, _mat_billboard, _building_detail_high_group)


func _build_downtown_streetlamps_multimesh() -> void:
	# Streetlight poles + glowing heads along main downtown avenues (active on Med & High quality)
	_streetlamp_group = Node3D.new()
	_streetlamp_group.name = "DowntownStreetlamps"
	add_child(_streetlamp_group)

	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []
	var ns_coords: Array[int] = [-340, -260, -110, -56, 56, 110, 260, 340]
	var side_signs: Array[float] = [-1.0, 1.0]

	# North-South Central Spine (X = 0, road half-width = 8m -> poles at X = +/-9.2m)
	for z_i: int in ns_coords:
		var zf: float = float(z_i)
		for s: float in side_signs:
			var px: float = s * 9.2
			pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.24, 6.8, 0.24)), Vector3(px, 3.4, zf)))
			bulb_xforms.append(Transform3D(Basis().scaled(Vector3(1.35, 0.24, 0.42)), Vector3(px - s * 0.55, 6.75, zf)))

	# East-West Central Spine (Z = 0, poles at Z = +/-9.2m)
	for x_i: int in ns_coords:
		var xf: float = float(x_i)
		for s: float in side_signs:
			var pz: float = s * 9.2
			pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.24, 6.8, 0.24)), Vector3(xf, 3.4, pz)))
			bulb_xforms.append(Transform3D(Basis().scaled(Vector3(0.42, 0.24, 1.35)), Vector3(xf, 6.75, pz - s * 0.55)))

	if pole_xforms.is_empty():
		return

	var pole_mm := MultiMesh.new()
	pole_mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	pole_mm.mesh = unit_box
	pole_mm.instance_count = pole_xforms.size()
	for i in range(pole_xforms.size()):
		pole_mm.set_instance_transform(i, pole_xforms[i])

	var pole_mmi := MultiMeshInstance3D.new()
	pole_mmi.multimesh = pole_mm
	pole_mmi.material_override = _mat_guardrail
	pole_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streetlamp_group.add_child(pole_mmi)

	var bulb_mm := MultiMesh.new()
	bulb_mm.transform_format = MultiMesh.TRANSFORM_3D
	bulb_mm.mesh = unit_box
	bulb_mm.instance_count = bulb_xforms.size()
	for i in range(bulb_xforms.size()):
		bulb_mm.set_instance_transform(i, bulb_xforms[i])

	var bulb_mmi := MultiMeshInstance3D.new()
	bulb_mmi.multimesh = bulb_mm
	bulb_mmi.material_override = _mat_lamp_bulb
	bulb_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streetlamp_group.add_child(bulb_mmi)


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
