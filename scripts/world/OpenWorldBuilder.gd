extends Node3D

const PlayerCharacterScript = preload("res://scripts/player/PlayerCharacter.gd")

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
var player_character: CharacterBody3D = null

var _current_zone: String = ""
var _zone_check_timer: float = 0.0
var _map_marker_timer: float = 0.0
var _traffic_light_timer: float = 0.0
var _zone_cull_timer: float = 0.0

# 4 Elongated Zone Visual Containers (Zone Culling keeps mobile GPU load low)
var _zone_port_root: Node3D
var _zone_city_root: Node3D
var _zone_airfield_root: Node3D
var _zone_village_root: Node3D
var _zone_suburb_root: Node3D
var _zone_s1_cape_root: Node3D
var _zone_s2_refinery_root: Node3D
var _zone_n1_dam_root: Node3D
var _zone_n2_quarry_root: Node3D
var _zone_n3_ind_root: Node3D
var _zone_n5_estate_root: Node3D
var _zone_n6_valley_root: Node3D
var _zone_n7_foothills_root: Node3D
var _zone_n8_touge2_root: Node3D
var _zone_s7_resort_root: Node3D
var _zone_s8_drift_root: Node3D
var _zone_cull_entries: Array[Dictionary] = []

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
var _mat_sidewalk: StandardMaterial3D
var _mat_curb: StandardMaterial3D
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
var _mat_building_podium: StandardMaterial3D
var _mat_building_roof: StandardMaterial3D
var _mat_shop_awning: StandardMaterial3D
var _mat_shop_glass: StandardMaterial3D
var _mat_beacon_red: StandardMaterial3D
var _mat_billboard: StandardMaterial3D
var _mat_neon_trim: StandardMaterial3D
var _mat_lamp_bulb: StandardMaterial3D
var _building_detail_med_group: Node3D
var _building_detail_high_group: Node3D
var _streetlamp_group: Node3D

# Working 3D Traffic Light Materials (Synced 1:1 with TrafficAI 14s cycle)
var _mat_tl_pole: StandardMaterial3D
var _mat_tl_housing: StandardMaterial3D
var _mat_tl_ns_red: StandardMaterial3D
var _mat_tl_ns_yellow: StandardMaterial3D
var _mat_tl_ns_green: StandardMaterial3D
var _mat_tl_ew_red: StandardMaterial3D
var _mat_tl_ew_yellow: StandardMaterial3D
var _mat_tl_ew_green: StandardMaterial3D

# Patch 6.28a Police HQ Flashing Beacon Materials
var _mat_police_hq_red: StandardMaterial3D
var _mat_police_hq_blue: StandardMaterial3D


func _ready() -> void:
	_setup_outlaw_atmosphere()
	_create_procedural_materials()
	_setup_zone_containers()
	_build_island_and_ocean()
	_build_flat_road_network()
	_build_central_roundabout()
	_build_pedestrian_sidewalks()
	_build_zebra_crossings_multimesh()
	_build_traffic_lights_multimesh()
	_build_mountain_touge_pass()
	_build_industrial_dockyard()
	_build_new_zone_pads()
	_build_zone_s3_port_details()
	_build_zone_s5_airfield_details()
	_build_zone_s6_village_details()
	_build_zone_n4_suburb_details()
	_build_zone_s1_west_cape_details()
	_build_zone_s2_refinery_details()
	_build_zone_n3_industrial_north_details()
	_build_zone_n2_quarry_details()
	_build_zone_n1_dam_details()
	_build_zone_n5_estate_details()
	_build_zone_n6_valley_river_details()
	_build_zone_n7_foothills_details()
	_build_zone_n8_touge2_details()
	_build_zone_s7_resort_details()
	_build_zone_s8_drift_park_details()
	_build_urban_buildings_multimesh()
	_build_downtown_streetlamps_multimesh()
	_build_trees_and_coastal_scenery_multimesh()
	_build_repair_stations()
	_build_player_coastal_safehouse()
	_build_police_station_hq()
	_build_outer_guardrails()
	_setup_weather_rain_and_audio()

	player_car.place_on_race_grid(WorldMapData.PLAYER_HOUSE_SPAWN, WorldMapData.PLAYER_HOUSE_YAW)
	player_car.set_spawn_transform(player_car.global_transform)
	_apply_garage_vehicle_build()
	hud.bind_vehicle(player_car)

	player_character = PlayerCharacterScript.new()
	player_character.name = "PlayerCharacter"
	add_child(player_character)
	player_character.call("setup", player_car)
	hud.bind_player_character(player_character)

	_setup_phase4_ai()
	_setup_phase5_missions()

	if not GameConfig.settings_changed.is_connected(_apply_graphics_settings):
		GameConfig.settings_changed.connect(_apply_graphics_settings)
	if not GameData.language_changed.is_connected(_on_language_changed):
		GameData.language_changed.connect(_on_language_changed)
	_apply_graphics_settings(GameConfig.settings)

	_current_zone = WorldMapData.get_zone_name(player_car.global_position)
	hud.set_zone_name(_current_zone, false)
	_update_traffic_lights()
	_update_zone_culling()


func _exit_tree() -> void:
	if GameConfig.settings_changed.is_connected(_apply_graphics_settings):
		GameConfig.settings_changed.disconnect(_apply_graphics_settings)
	if GameData.language_changed.is_connected(_on_language_changed):
		GameData.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_new_lang: String) -> void:
	if player_car != null and hud != null:
		_current_zone = WorldMapData.get_zone_name(player_car.global_position)
		hud.set_zone_name(_current_zone, false)


func _setup_phase4_ai() -> void:
	waypoint_graph = WaypointGraph.new()

	traffic_manager = TrafficManager.new()
	traffic_manager.name = "TrafficManager"
	add_child(traffic_manager)
	traffic_manager.setup(waypoint_graph, player_car)
	if player_character != null:
		traffic_manager.set_player_character(player_character)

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
	var saved_hp: float = GameData.get_car_health(GameData.selected_car_id)
	player_car.set_initial_health(100.0 if GameData.cheat_god_mode else saved_hp)


func _setup_phase5_missions() -> void:
	mission_manager = MissionManager.new()
	mission_manager.name = "MissionManager"
	add_child(mission_manager)
	mission_manager.setup(player_car, wanted_system, traffic_manager)
	if player_character != null:
		mission_manager.set_player_character(player_character)
	hud.bind_mission_manager(mission_manager)


func _process(delta: float) -> void:
	_zone_check_timer += delta
	if _zone_check_timer >= 0.45 and player_car != null:
		_zone_check_timer = 0.0
		var zname: String = WorldMapData.get_zone_name(_get_active_player_pos())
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
			if hud.has_method("update_racer_minimap"):
				hud.call("update_racer_minimap", mission_manager.get_active_racer_positions())

	_traffic_light_timer += delta
	if _traffic_light_timer >= 0.20:
		_traffic_light_timer = 0.0
		_update_traffic_lights()

	_zone_cull_timer += delta
	if _zone_cull_timer >= 0.35:
		_zone_cull_timer = 0.0
		_update_zone_culling()

	_update_weather_effects(delta)


func _update_traffic_lights() -> void:
	if _mat_tl_ns_red == null:
		return
	# Exact 14-second cycle matching TrafficAI.gd intersection stop logic
	var cycle_sec: float = fmod(float(Time.get_ticks_msec()) * 0.001, 14.0)
	var ns_red: bool = (cycle_sec >= 7.0 and cycle_sec < 12.0)
	var ns_yellow: bool = (cycle_sec >= 5.0 and cycle_sec < 7.0)
	var ns_green: bool = (not ns_red) and (not ns_yellow)

	var ew_red: bool = (cycle_sec < 5.0)
	var ew_yellow: bool = (cycle_sec >= 12.0)
	var ew_green: bool = (not ew_red) and (not ew_yellow)

	var dim_r := Color(0.22, 0.04, 0.04)
	var dim_y := Color(0.24, 0.18, 0.03)
	var dim_g := Color(0.04, 0.20, 0.08)

	_mat_tl_ns_red.albedo_color = Color(1.0, 0.14, 0.10) if ns_red else dim_r
	_mat_tl_ns_yellow.albedo_color = Color(1.0, 0.82, 0.12) if ns_yellow else dim_y
	_mat_tl_ns_green.albedo_color = Color(0.14, 0.98, 0.36) if ns_green else dim_g

	_mat_tl_ew_red.albedo_color = Color(1.0, 0.14, 0.10) if ew_red else dim_r
	_mat_tl_ew_yellow.albedo_color = Color(1.0, 0.82, 0.12) if ew_yellow else dim_y
	_mat_tl_ew_green.albedo_color = Color(0.14, 0.98, 0.36) if ew_green else dim_g

	if _mat_police_hq_red != null and _mat_police_hq_blue != null:
		var flash_red: bool = (int(Time.get_ticks_msec() / 250) % 2) == 0
		_mat_police_hq_red.albedo_color = Color(1.0, 0.14, 0.14) if flash_red else Color(0.28, 0.05, 0.06)
		_mat_police_hq_blue.albedo_color = Color(0.06, 0.12, 0.30) if flash_red else Color(0.14, 0.62, 1.0)


func _setup_zone_containers() -> void:
	_zone_cull_entries.clear()
	var col_bounds: Array[Vector2] = [
		Vector2(-3520.0, -2500.0),
		Vector2(-2500.0, -1500.0),
		Vector2(-1500.0, -500.0),
		Vector2(-500.0, 500.0),
		Vector2(500.0, 1500.0),
		Vector2(1500.0, 2500.0),
		Vector2(2500.0, 3500.0),
		Vector2(3500.0, 4520.0)
	]
	var row_bounds: Array[Vector2] = [
		Vector2(-1520.0, -500.0), # Row 0 = North
		Vector2(-500.0, 520.0)    # Row 1 = South
	]

	for r_i in range(2):
		var rb: Vector2 = row_bounds[r_i]
		var r_tag: String = "N" if r_i == 0 else "S"
		for c_i in range(8):
			var cb: Vector2 = col_bounds[c_i]
			var zroot := Node3D.new()
			zroot.name = "Zone_%s%d" % [r_tag, c_i + 1]
			add_child(zroot)
			_zone_cull_entries.append({
				"node": zroot,
				"min_x": cb.x,
				"max_x": cb.y,
				"min_z": rb.x,
				"max_z": rb.y
			})
			if r_i == 1 and c_i == 2:
				_zone_port_root = zroot
			elif r_i == 1 and c_i == 3:
				_zone_city_root = zroot
			elif r_i == 1 and c_i == 4:
				_zone_airfield_root = zroot
			elif r_i == 1 and c_i == 5:
				_zone_village_root = zroot
			elif r_i == 0 and c_i == 3:
				_zone_suburb_root = zroot
			elif r_i == 1 and c_i == 0:
				_zone_s1_cape_root = zroot
			elif r_i == 1 and c_i == 1:
				_zone_s2_refinery_root = zroot
			elif r_i == 0 and c_i == 0:
				_zone_n1_dam_root = zroot
			elif r_i == 0 and c_i == 1:
				_zone_n2_quarry_root = zroot
			elif r_i == 0 and c_i == 2:
				_zone_n3_ind_root = zroot
			elif r_i == 0 and c_i == 4:
				_zone_n5_estate_root = zroot
			elif r_i == 0 and c_i == 5:
				_zone_n6_valley_root = zroot
			elif r_i == 0 and c_i == 6:
				_zone_n7_foothills_root = zroot
			elif r_i == 0 and c_i == 7:
				_zone_n8_touge2_root = zroot
			elif r_i == 1 and c_i == 6:
				_zone_s7_resort_root = zroot
			elif r_i == 1 and c_i == 7:
				_zone_s8_drift_root = zroot


func _get_zone_root_for_xz(x: float, z: float) -> Node3D:
	for entry: Dictionary in _zone_cull_entries:
		if x >= float(entry["min_x"]) and x <= float(entry["max_x"]) and z >= float(entry["min_z"]) and z <= float(entry["max_z"]):
			return entry["node"] as Node3D
	return _zone_city_root


func _get_active_player_pos() -> Vector3:
	if player_character != null and player_character.visible:
		return player_character.global_position
	if player_car != null:
		return player_car.global_position
	return Vector3.ZERO


func _update_zone_culling() -> void:
	if player_car == null or _zone_cull_entries.is_empty():
		return
	var active_p: Vector3 = _get_active_player_pos()
	var px: float = active_p.x
	var pz: float = active_p.z
	var margin: float = 320.0 if _graphics_quality == 0 else (440.0 if _graphics_quality == 1 else 560.0)
	for entry: Dictionary in _zone_cull_entries:
		var znode: Node3D = entry["node"]
		var in_x: bool = (px >= float(entry["min_x"]) - margin and px <= float(entry["max_x"]) + margin)
		var in_z: bool = (pz >= float(entry["min_z"]) - margin and pz <= float(entry["max_z"]) + margin)
		var want_vis: bool = in_x and in_z
		if znode.visible != want_vis:
			znode.visible = want_vis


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
	_update_zone_culling()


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
	if _mat_shop_glass != null:
		_mat_shop_glass.emission_energy_multiplier = clampf(window_glow * 0.95, 0.18, 1.75)
	if _mat_billboard != null:
		_mat_billboard.emission_energy_multiplier = clampf(window_glow * 0.95, 0.35, 1.90)
	if _mat_neon_trim != null:
		_mat_neon_trim.emission_energy_multiplier = clampf(window_glow * 1.10, 0.25, 2.20)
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
	if _mat_sidewalk != null:
		_mat_sidewalk.roughness = lerpf(0.90, 0.38, wet_level)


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
		if player_character != null and player_character.visible:
			_rain_emitter.global_position = player_character.global_position + Vector3(0.0, 14.5, 0.0)
		else:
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
	# Crisp 128x128 architectural facade with framed windows, recessed mullions,
	# concrete spandrel panels & matching window-only emission map
	var sz: int = 128
	var img_alb: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var img_emi: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202614

	var lit_state: Array[int] = []
	lit_state.resize(64)
	for idx in range(64):
		var roll: float = rng.randf()
		if roll < 0.28:
			lit_state[idx] = 1 # Warm gold interior
		elif roll < 0.42:
			lit_state[idx] = 2 # Cool cyan/white office LED
		elif roll < 0.50:
			lit_state[idx] = 3 # Soft amber room glow
		else:
			lit_state[idx] = 0 # Dark reflective glass

	for y in range(sz):
		var cell_y: int = int(y / 16)
		var local_y: int = y % 16
		var is_spandrel: bool = (local_y <= 2 or local_y >= 14)
		var is_sill: bool = (local_y == 13)
		for x in range(sz):
			var cell_x: int = int(x / 16)
			var local_x: int = x % 16
			var is_mullion: bool = (local_x <= 1 or local_x >= 14)
			var is_center_bar: bool = (local_x == 7 or local_x == 8)
			var jitter: float = rng.randf_range(-0.022, 0.022)

			if is_spandrel or is_mullion:
				var wall_v: float = clampf((0.76 if local_y == 0 else 0.85) + jitter, 0.68, 0.94)
				img_alb.set_pixel(x, y, Color(wall_v, wall_v, wall_v * 1.02, 1.0))
				img_emi.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))
			elif is_sill or is_center_bar:
				var frame_v: float = clampf(0.42 + jitter, 0.34, 0.50)
				img_alb.set_pixel(x, y, Color(frame_v, frame_v * 1.02, frame_v * 1.06, 1.0))
				img_emi.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))
			else:
				var state: int = lit_state[cell_y * 8 + cell_x]
				var pane_grad: float = 1.0 - (float(local_y - 3) / 10.0) * 0.22
				if state == 1:
					img_alb.set_pixel(x, y, Color(0.98 * pane_grad, 0.80 * pane_grad, 0.44 * pane_grad, 1.0))
					img_emi.set_pixel(x, y, Color(0.95 * pane_grad, 0.72 * pane_grad, 0.30 * pane_grad, 1.0))
				elif state == 2:
					img_alb.set_pixel(x, y, Color(0.76 * pane_grad, 0.90 * pane_grad, 1.0 * pane_grad, 1.0))
					img_emi.set_pixel(x, y, Color(0.56 * pane_grad, 0.82 * pane_grad, 0.98 * pane_grad, 1.0))
				elif state == 3:
					img_alb.set_pixel(x, y, Color(0.92 * pane_grad, 0.62 * pane_grad, 0.32 * pane_grad, 1.0))
					img_emi.set_pixel(x, y, Color(0.84 * pane_grad, 0.50 * pane_grad, 0.20 * pane_grad, 1.0))
				else:
					var dark_v: float = clampf(0.22 * pane_grad + jitter, 0.14, 0.32)
					img_alb.set_pixel(x, y, Color(dark_v, dark_v * 1.08, dark_v * 1.26, 1.0))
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

	# Raised pedestrian sidewalk tile texture (light concrete paving blocks)
	var sidewalk_tex: ImageTexture = _make_speckled_texture(Color(0.56, 0.58, 0.60), 0.03, 16, 0.82, 314)
	_mat_sidewalk = StandardMaterial3D.new()
	_mat_sidewalk.albedo_texture = sidewalk_tex
	_mat_sidewalk.uv1_triplanar = true
	_mat_sidewalk.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_mat_sidewalk.roughness = 0.90

	_mat_curb = StandardMaterial3D.new()
	_mat_curb.albedo_color = Color(0.42, 0.44, 0.48)
	_mat_curb.roughness = 0.85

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
	_mat_stripe_white.albedo_color = Color(0.92, 0.94, 0.96)
	_mat_stripe_white.roughness = 0.72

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

	var podium_tex: ImageTexture = _make_speckled_texture(Color(0.32, 0.34, 0.38), 0.03, 16, 0.78, 714)
	_mat_building_podium = StandardMaterial3D.new()
	_mat_building_podium.albedo_texture = podium_tex
	_mat_building_podium.vertex_color_use_as_albedo = true
	_mat_building_podium.uv1_triplanar = true
	_mat_building_podium.uv1_scale = Vector3(0.20, 0.20, 0.20)
	_mat_building_podium.roughness = 0.74
	_mat_building_podium.metallic = 0.14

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

	_mat_shop_glass = StandardMaterial3D.new()
	_mat_shop_glass.vertex_color_use_as_albedo = true
	_mat_shop_glass.roughness = 0.25
	_mat_shop_glass.metallic = 0.25
	_mat_shop_glass.emission_enabled = true
	_mat_shop_glass.emission = Color(1.0, 0.90, 0.68)
	_mat_shop_glass.emission_energy_multiplier = 0.75

	_mat_beacon_red = StandardMaterial3D.new()
	_mat_beacon_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_beacon_red.albedo_color = Color(1.0, 0.16, 0.14)

	_mat_billboard = StandardMaterial3D.new()
	_mat_billboard.vertex_color_use_as_albedo = true
	_mat_billboard.roughness = 0.35
	_mat_billboard.emission_enabled = true
	_mat_billboard.emission = Color(0.95, 0.96, 1.0)
	_mat_billboard.emission_energy_multiplier = 0.95

	_mat_neon_trim = StandardMaterial3D.new()
	_mat_neon_trim.vertex_color_use_as_albedo = true
	_mat_neon_trim.emission_enabled = true
	_mat_neon_trim.emission = Color(0.95, 0.98, 1.0)
	_mat_neon_trim.emission_energy_multiplier = 1.0

	_mat_lamp_bulb = StandardMaterial3D.new()
	_mat_lamp_bulb.albedo_color = Color(1.0, 0.94, 0.78)
	_mat_lamp_bulb.emission_enabled = true
	_mat_lamp_bulb.emission = Color(1.0, 0.88, 0.62)
	_mat_lamp_bulb.emission_energy_multiplier = 1.2

	# Traffic Light Materials
	_mat_tl_pole = StandardMaterial3D.new()
	_mat_tl_pole.albedo_color = Color(0.24, 0.27, 0.32)
	_mat_tl_pole.metallic = 0.45
	_mat_tl_pole.roughness = 0.55

	_mat_tl_housing = StandardMaterial3D.new()
	_mat_tl_housing.albedo_color = Color(0.08, 0.09, 0.11)
	_mat_tl_housing.roughness = 0.65

	_mat_tl_ns_red = StandardMaterial3D.new()
	_mat_tl_ns_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tl_ns_yellow = StandardMaterial3D.new()
	_mat_tl_ns_yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tl_ns_green = StandardMaterial3D.new()
	_mat_tl_ns_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_mat_tl_ew_red = StandardMaterial3D.new()
	_mat_tl_ew_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tl_ew_yellow = StandardMaterial3D.new()
	_mat_tl_ew_yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tl_ew_green = StandardMaterial3D.new()
	_mat_tl_ew_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _add_solid_box(box_size: Vector3, pos: Vector3, rot_deg: Vector3, mat: StandardMaterial3D, cast_shadows: bool = false, parent_node: Node3D = null) -> StaticBody3D:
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

	var target_parent: Node = parent_node if parent_node != null else self
	target_parent.add_child(body)
	return body


func _add_visual_slab(slab_size: Vector3, pos: Vector3, mat: StandardMaterial3D, parent_node: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = slab_size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var target_parent: Node = parent_node if parent_node != null else self
	target_parent.add_child(mi)


func _build_island_and_ocean() -> void:
	var map_w: float = WorldMapData.MAP_MAX_X - WorldMapData.MAP_MIN_X
	var map_d: float = WorldMapData.MAP_MAX_Z - WorldMapData.MAP_MIN_Z
	var map_cx: float = (WorldMapData.MAP_MIN_X + WorldMapData.MAP_MAX_X) * 0.5
	var map_cz: float = (WorldMapData.MAP_MIN_Z + WorldMapData.MAP_MAX_Z) * 0.5

	# Main solid 4 km x 1 km elongated island base (top surface at Y = 0.0)
	_add_solid_box(Vector3(map_w, 2.0, map_d), Vector3(map_cx, -1.0, map_cz), Vector3.ZERO, _mat_grass, false)

	# South Coastal Sandy Beach (full 4 km length) + East Village Beach + West Port Concrete Quay
	_add_visual_slab(Vector3(map_w, 0.05, 86.0), Vector3(map_cx, 0.01, WorldMapData.MAP_MAX_Z - 43.0), _mat_sand)
	_add_visual_slab(Vector3(86.0, 0.05, map_d), Vector3(WorldMapData.MAP_MAX_X - 43.0, 0.01, map_cz), _mat_sand)
	_add_visual_slab(Vector3(86.0, 0.05, map_d), Vector3(WorldMapData.MAP_MIN_X + 43.0, 0.01, map_cz), _mat_sand)

	# Surrounding Ocean Plane
	var ocean := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12400.0, 5600.0)
	ocean.mesh = plane
	ocean.position = Vector3(map_cx, -1.4, map_cz)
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


# --- Dedicated Raised 3D Pedestrian Sidewalks (Synced 1:1 with PedestrianManager) ---
func _append_sidewalk_pair_xforms(a: Vector2, b: Vector2, offset: float, width: float, out_walk: Array[Transform3D], out_curb: Array[Transform3D]) -> void:
	var diff: Vector2 = b - a
	var seg_len: float = diff.length()
	if seg_len < 6.0:
		return
	var dir: Vector2 = diff / seg_len
	var perp := Vector2(-dir.y, dir.x)
	var mid: Vector2 = (a + b) * 0.5
	var yaw: float = atan2(-dir.x, -dir.y)
	var rot_b := Basis(Vector3.UP, yaw)
	var sides: Array[float] = [-1.0, 1.0]

	for s: float in sides:
		var center_2d: Vector2 = mid + perp * (s * offset)
		var walk_b: Basis = rot_b * Basis().scaled(Vector3(width, 0.11, seg_len))
		out_walk.append(Transform3D(walk_b, Vector3(center_2d.x, 0.055, center_2d.y)))

		# Raised curb lip along the road-facing inner edge
		var curb_2d: Vector2 = mid + perp * (s * (offset - width * 0.5 + 0.14))
		var curb_b: Basis = rot_b * Basis().scaled(Vector3(0.28, 0.13, seg_len))
		out_curb.append(Transform3D(curb_b, Vector3(curb_2d.x, 0.065, curb_2d.y)))


func _build_pedestrian_sidewalks() -> void:
	var walk_xforms: Array[Transform3D] = []
	var curb_xforms: Array[Transform3D] = []

	# 1. Central Arterial Spines (16m road -> sidewalk 3.4m wide centered at +/-9.8m)
	_append_sidewalk_pair_xforms(Vector2(0.0, 42.5), Vector2(0.0, 169.5), 9.8, 3.4, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(0.0, -42.5), Vector2(0.0, -169.5), 9.8, 3.4, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(42.5, 0.0), Vector2(149.5, 0.0), 9.8, 3.4, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(-42.5, 0.0), Vector2(-149.5, 0.0), 9.8, 3.4, walk_xforms, curb_xforms)

	# 2. Urban Core Grid Avenues (14m road -> sidewalk 3.2m wide centered at +/-8.8m)
	_append_sidewalk_pair_xforms(Vector2(-160.0, 12.5), Vector2(-160.0, 169.5), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(-160.0, -12.5), Vector2(-160.0, -169.5), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(160.0, 12.5), Vector2(160.0, 169.5), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(160.0, -12.5), Vector2(160.0, -169.5), 8.8, 3.2, walk_xforms, curb_xforms)

	_append_sidewalk_pair_xforms(Vector2(-149.5, 180.0), Vector2(-12.5, 180.0), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(12.5, 180.0), Vector2(149.5, 180.0), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(-149.5, -180.0), Vector2(-12.5, -180.0), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(12.5, -180.0), Vector2(149.5, -180.0), 8.8, 3.2, walk_xforms, curb_xforms)

	# 3. Outer Roundabout Promenade (4 quadrants safely outside 36m asphalt ring)
	var signs: Array[Vector2] = [
		Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0),
		Vector2(-1.0, -1.0),
		Vector2(1.0, -1.0)
	]
	for sg: Vector2 in signs:
		var pts: Array[Vector2] = [
			Vector2(39.0 * sg.x, 12.5 * sg.y),
			Vector2(30.5 * sg.x, 30.5 * sg.y),
			Vector2(12.5 * sg.x, 39.0 * sg.y)
		]
		for k in range(2):
			var p0: Vector2 = pts[k]
			var p1: Vector2 = pts[k + 1]
			var d: Vector2 = p1 - p0
			var slen: float = d.length() + 1.6
			var mid: Vector2 = (p0 + p1) * 0.5
			var yaw: float = atan2(-d.x, -d.y)
			var wb: Basis = Basis(Vector3.UP, yaw) * Basis().scaled(Vector3(3.4, 0.11, slen))
			walk_xforms.append(Transform3D(wb, Vector3(mid.x, 0.055, mid.y)))

	_build_multimesh_unit_boxes_plain(walk_xforms, _mat_sidewalk, _zone_city_root)
	_build_multimesh_unit_boxes_plain(curb_xforms, _mat_curb, _zone_city_root)


# --- Zebra Crossings & Stop Lines at Downtown Intersections ---
func _append_zebra_crossing(center: Vector2, road_width: float, across_x: bool, out_xforms: Array[Transform3D]) -> void:
	# across_x = true means stripes span along X axis (crossing a North-South road)
	var usable_w: float = road_width - 1.6
	var stripe_step: float = 1.35
	var count: int = maxi(int(usable_w / stripe_step), 4)
	var start_off: float = -0.5 * float(count - 1) * stripe_step

	for i in range(count):
		var off: float = start_off + float(i) * stripe_step
		if across_x:
			var b := Basis().scaled(Vector3(0.68, 0.02, 3.0))
			out_xforms.append(Transform3D(b, Vector3(center.x + off, 0.052, center.y)))
		else:
			var b := Basis().scaled(Vector3(3.0, 0.02, 0.68))
			out_xforms.append(Transform3D(b, Vector3(center.x, 0.052, center.y + off)))


func _build_zebra_crossings_multimesh() -> void:
	var xforms: Array[Transform3D] = []

	# 8 Main Urban Intersections: {"pos": Vector2, "ns_w": float, "ew_w": float}
	var intersections: Array[Dictionary] = [
		{"pos": Vector2(0.0, 180.0),    "ns_w": 16.0, "ew_w": 14.0},
		{"pos": Vector2(0.0, -180.0),   "ns_w": 16.0, "ew_w": 14.0},
		{"pos": Vector2(160.0, 0.0),    "ns_w": 14.0, "ew_w": 16.0},
		{"pos": Vector2(-160.0, 0.0),   "ns_w": 14.0, "ew_w": 16.0},
		{"pos": Vector2(160.0, 180.0),  "ns_w": 14.0, "ew_w": 14.0},
		{"pos": Vector2(-160.0, 180.0), "ns_w": 14.0, "ew_w": 14.0},
		{"pos": Vector2(160.0, -180.0), "ns_w": 14.0, "ew_w": 14.0},
		{"pos": Vector2(-160.0, -180.0),"ns_w": 14.0, "ew_w": 14.0}
	]

	for inter: Dictionary in intersections:
		var p: Vector2 = inter["pos"]
		var ns_w: float = float(inter["ns_w"])
		var ew_w: float = float(inter["ew_w"])
		var off_z: float = ew_w * 0.5 + 2.4
		var off_x: float = ns_w * 0.5 + 2.4

		# North & South crossings (spanning X across NS road)
		_append_zebra_crossing(Vector2(p.x, p.y - off_z), ns_w, true, xforms)
		_append_zebra_crossing(Vector2(p.x, p.y + off_z), ns_w, true, xforms)
		# East & West crossings (spanning Z across EW road)
		_append_zebra_crossing(Vector2(p.x - off_x, p.y), ew_w, false, xforms)
		_append_zebra_crossing(Vector2(p.x + off_x, p.y), ew_w, false, xforms)

		# White stop-lines just behind each zebra crossing
		var stop_ns := Basis().scaled(Vector3(ns_w - 0.8, 0.02, 0.42))
		xforms.append(Transform3D(stop_ns, Vector3(p.x, 0.052, p.y - off_z - 2.3)))
		xforms.append(Transform3D(stop_ns, Vector3(p.x, 0.052, p.y + off_z + 2.3)))
		var stop_ew := Basis().scaled(Vector3(0.42, 0.02, ew_w - 0.8))
		xforms.append(Transform3D(stop_ew, Vector3(p.x - off_x - 2.3, 0.052, p.y)))
		xforms.append(Transform3D(stop_ew, Vector3(p.x + off_x + 2.3, 0.052, p.y)))

	# 4 Central Roundabout Pedestrian Crossings (just outside 36m ring)
	_append_zebra_crossing(Vector2(0.0, 39.5), 16.0, true, xforms)
	_append_zebra_crossing(Vector2(0.0, -39.5), 16.0, true, xforms)
	_append_zebra_crossing(Vector2(39.5, 0.0), 16.0, false, xforms)
	_append_zebra_crossing(Vector2(-39.5, 0.0), 16.0, false, xforms)

	_build_multimesh_unit_boxes_plain(xforms, _mat_stripe_white, _zone_city_root)


# --- Working 3D Traffic Lights at Downtown Intersections (Synced with TrafficAI) ---
func _append_traffic_light_unit(
	pole_pos: Vector2,
	arm_dir: Vector2,
	is_ns_signal: bool,
	poles: Array[Transform3D],
	housings: Array[Transform3D],
	ns_r: Array[Transform3D],
	ns_y: Array[Transform3D],
	ns_g: Array[Transform3D],
	ew_r: Array[Transform3D],
	ew_y: Array[Transform3D],
	ew_g: Array[Transform3D]
) -> void:
	# Vertical pole (6.2m tall)
	poles.append(Transform3D(Basis().scaled(Vector3(0.28, 6.2, 0.28)), Vector3(pole_pos.x, 3.1, pole_pos.y)))

	# Horizontal cantilever overhang arm extending 4.2m over traffic lane
	var yaw: float = atan2(-arm_dir.x, -arm_dir.y)
	var rot_b := Basis(Vector3.UP, yaw)
	var arm_mid: Vector2 = pole_pos + arm_dir * 2.1
	poles.append(Transform3D(rot_b * Basis().scaled(Vector3(0.20, 0.20, 4.2)), Vector3(arm_mid.x, 5.95, arm_mid.y)))

	# Signal head housing suspended at tip of cantilever arm (faces incoming drivers)
	var head_xz: Vector2 = pole_pos + arm_dir * 3.55
	var head_y: float = 5.45
	# Face direction is perpendicular to arm_dir (aligned with road axis)
	var face_yaw: float = 0.0 if is_ns_signal else (PI * 0.5)
	var face_b := Basis(Vector3.UP, face_yaw)
	housings.append(Transform3D(face_b * Basis().scaled(Vector3(0.54, 1.38, 0.44)), Vector3(head_xz.x, head_y, head_xz.y)))

	# Glowing lenses protruding slightly on BOTH front and back of housing so always readable
	var lens_scale := Vector3(0.32, 0.30, 0.50)
	var r_xf := Transform3D(face_b * Basis().scaled(lens_scale), Vector3(head_xz.x, head_y + 0.40, head_xz.y))
	var y_xf := Transform3D(face_b * Basis().scaled(lens_scale), Vector3(head_xz.x, head_y, head_xz.y))
	var g_xf := Transform3D(face_b * Basis().scaled(lens_scale), Vector3(head_xz.x, head_y - 0.40, head_xz.y))

	if is_ns_signal:
		ns_r.append(r_xf)
		ns_y.append(y_xf)
		ns_g.append(g_xf)
	else:
		ew_r.append(r_xf)
		ew_y.append(y_xf)
		ew_g.append(g_xf)


func _build_traffic_lights_multimesh() -> void:
	var poles: Array[Transform3D] = []
	var housings: Array[Transform3D] = []
	var ns_r: Array[Transform3D] = []
	var ns_y: Array[Transform3D] = []
	var ns_g: Array[Transform3D] = []
	var ew_r: Array[Transform3D] = []
	var ew_y: Array[Transform3D] = []
	var ew_g: Array[Transform3D] = []

	var intersections: Array[Dictionary] = [
		{"pos": Vector2(0.0, 180.0),    "ns_w": 16.0, "ew_w": 14.0},
		{"pos": Vector2(0.0, -180.0),   "ns_w": 16.0, "ew_w": 14.0},
		{"pos": Vector2(160.0, 0.0),    "ns_w": 14.0, "ew_w": 16.0},
		{"pos": Vector2(-160.0, 0.0),   "ns_w": 14.0, "ew_w": 16.0},
		{"pos": Vector2(160.0, 180.0),  "ns_w": 14.0, "ew_w": 14.0},
		{"pos": Vector2(-160.0, 180.0), "ns_w": 14.0, "ew_w": 14.0},
		{"pos": Vector2(160.0, -180.0), "ns_w": 14.0, "ew_w": 14.0},
		{"pos": Vector2(-160.0, -180.0),"ns_w": 14.0, "ew_w": 14.0}
	]

	for inter: Dictionary in intersections:
		var p: Vector2 = inter["pos"]
		var cx: float = float(inter["ns_w"]) * 0.5 + 1.4
		var cz: float = float(inter["ew_w"]) * 0.5 + 1.4

		# NW & SE corners control North-South traffic; NE & SW corners control East-West traffic
		_append_traffic_light_unit(Vector2(p.x - cx, p.y - cz), Vector2(1.0, 0.0), true, poles, housings, ns_r, ns_y, ns_g, ew_r, ew_y, ew_g)
		_append_traffic_light_unit(Vector2(p.x + cx, p.y + cz), Vector2(-1.0, 0.0), true, poles, housings, ns_r, ns_y, ns_g, ew_r, ew_y, ew_g)
		_append_traffic_light_unit(Vector2(p.x + cx, p.y - cz), Vector2(0.0, 1.0), false, poles, housings, ns_r, ns_y, ns_g, ew_r, ew_y, ew_g)
		_append_traffic_light_unit(Vector2(p.x - cx, p.y + cz), Vector2(0.0, -1.0), false, poles, housings, ns_r, ns_y, ns_g, ew_r, ew_y, ew_g)

	_build_multimesh_unit_boxes_plain(poles, _mat_tl_pole, _zone_city_root)
	_build_multimesh_unit_boxes_plain(housings, _mat_tl_housing, _zone_city_root)
	_build_multimesh_unit_boxes_plain(ns_r, _mat_tl_ns_red, _zone_city_root)
	_build_multimesh_unit_boxes_plain(ns_y, _mat_tl_ns_yellow, _zone_city_root)
	_build_multimesh_unit_boxes_plain(ns_g, _mat_tl_ns_green, _zone_city_root)
	_build_multimesh_unit_boxes_plain(ew_r, _mat_tl_ew_red, _zone_city_root)
	_build_multimesh_unit_boxes_plain(ew_y, _mat_tl_ew_yellow, _zone_city_root)
	_build_multimesh_unit_boxes_plain(ew_g, _mat_tl_ew_green, _zone_city_root)


# --- Mathematically Smooth 3D Ramp Helper (Zero seams / steps between endpoints) ---
func _add_ramp_between(p1: Vector3, p2: Vector3, width: float, mat: StandardMaterial3D, parent_node: Node3D = null) -> void:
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

	var target_parent: Node = parent_node if parent_node != null else self
	target_parent.add_child(body)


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

	# Solid, terraced Touge mountain hills with procedural rock & mossy cap (clear of highways & ramps)
	var rock_tex: ImageTexture = _make_speckled_texture(Color(0.24, 0.25, 0.28), 0.06, 0, 1.0, 616)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_texture = rock_tex
	rock_mat.uv1_triplanar = true
	rock_mat.uv1_scale = Vector3(0.10, 0.10, 0.10)
	rock_mat.roughness = 0.94

	var ridge_mat := StandardMaterial3D.new()
	ridge_mat.albedo_texture = _mat_grass.albedo_texture
	ridge_mat.albedo_color = Color(0.74, 0.84, 0.72)
	ridge_mat.uv1_triplanar = true
	ridge_mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
	ridge_mat.roughness = 0.96

	var peaks: Array[Dictionary] = [
		{"xz": Vector2(-382.0, -384.0), "r": 24.0, "h": 42.0},
		{"xz": Vector2(-242.0, -256.0), "r": 40.0, "h": 38.0},
		{"xz": Vector2(-374.0, -258.0), "r": 30.0, "h": 44.0}
	]
	for pk: Dictionary in peaks:
		var xz: Vector2 = pk["xz"]
		var base_r: float = float(pk["r"])
		var total_h: float = float(pk["h"])
		var h1: float = total_h * 0.42
		var h2: float = total_h * 0.36
		var h3: float = total_h * 0.22

		var hill_body := StaticBody3D.new()
		hill_body.position = Vector3(xz.x, 0.0, xz.y)

		# Tier 1: Solid rocky mountain base
		var col1 := CollisionShape3D.new()
		var sh1 := CylinderShape3D.new()
		sh1.radius = base_r * 0.88
		sh1.height = h1
		col1.shape = sh1
		col1.position = Vector3(0.0, h1 * 0.5, 0.0)
		hill_body.add_child(col1)

		var mi1 := MeshInstance3D.new()
		var m1 := CylinderMesh.new()
		m1.bottom_radius = base_r
		m1.top_radius = base_r * 0.72
		m1.height = h1
		m1.radial_segments = 10
		mi1.mesh = m1
		mi1.position = Vector3(0.0, h1 * 0.5, 0.0)
		mi1.material_override = rock_mat
		mi1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hill_body.add_child(mi1)

		# Tier 2: Mid-slope rock cliff (also solid)
		var col2 := CollisionShape3D.new()
		var sh2 := CylinderShape3D.new()
		sh2.radius = base_r * 0.62
		sh2.height = h2
		col2.shape = sh2
		col2.position = Vector3(0.0, h1 + h2 * 0.5, 0.0)
		hill_body.add_child(col2)

		var mi2 := MeshInstance3D.new()
		var m2 := CylinderMesh.new()
		m2.bottom_radius = base_r * 0.74
		m2.top_radius = base_r * 0.42
		m2.height = h2
		m2.radial_segments = 10
		mi2.mesh = m2
		mi2.position = Vector3(0.0, h1 + h2 * 0.5, 0.0)
		mi2.material_override = rock_mat
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hill_body.add_child(mi2)

		# Tier 3: Green mossy ridge summit cap
		var mi3 := MeshInstance3D.new()
		var m3 := CylinderMesh.new()
		m3.bottom_radius = base_r * 0.44
		m3.top_radius = maxf(base_r * 0.14, 3.2)
		m3.height = h3
		m3.radial_segments = 10
		mi3.mesh = m3
		mi3.position = Vector3(0.0, h1 + h2 + h3 * 0.5, 0.0)
		mi3.material_override = ridge_mat
		mi3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hill_body.add_child(mi3)

		add_child(hill_body)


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


func _build_new_zone_pads() -> void:
	# Zone 1 Pelabuhan Barat concrete container apron
	var port_r: Rect2 = WorldMapData.get_port_pad_rect()
	var pcx: float = port_r.position.x + port_r.size.x * 0.5
	var pcz: float = port_r.position.y + port_r.size.y * 0.5
	_add_visual_slab(Vector3(port_r.size.x, 0.06, port_r.size.y), Vector3(pcx, 0.02, pcz), _mat_concrete, _zone_port_root)

	# Zone 3 Kawasan Lapang airstrip tarmac + white runway centerline & threshold markings
	var air_r: Rect2 = WorldMapData.get_airstrip_rect()
	var acx: float = air_r.position.x + air_r.size.x * 0.5
	var acz: float = air_r.position.y + air_r.size.y * 0.5
	_add_visual_slab(Vector3(air_r.size.x, 0.06, air_r.size.y), Vector3(acx, 0.02, acz), _mat_asphalt, _zone_airfield_root)

	var runway_marks: Array[Transform3D] = []
	var x_start: float = air_r.position.x + 28.0
	var x_end: float = air_r.end.x - 28.0
	var cur_x: float = x_start
	while cur_x < x_end:
		runway_marks.append(Transform3D(Basis().scaled(Vector3(12.0, 0.02, 0.9)), Vector3(cur_x, 0.056, acz)))
		cur_x += 24.0
	# Threshold stripes at both ends of runway
	var end_xs: Array[float] = [air_r.position.x + 12.0, air_r.end.x - 12.0]
	for ex: float in end_xs:
		for k in range(-3, 4):
			runway_marks.append(Transform3D(Basis().scaled(Vector3(12.0, 0.02, 2.2)), Vector3(ex, 0.056, acz + float(k) * 6.0)))
	_build_multimesh_unit_boxes_plain(runway_marks, _mat_stripe_white, _zone_airfield_root)

# ==============================================================================
# PATCH 6.19 — FASA 1 PENGISIAN 3D: ZON S3, S5, S6 & N4 (MESRA TELEFON / MULTIMESH)
# ==============================================================================
func _add_collider_only(box_size: Vector3, pos: Vector3, parent_node: Node3D) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	cs.shape = bs
	sb.add_child(cs)
	parent_node.add_child(sb)


func _build_zone_s3_port_details() -> void:
	# Zone S3: Pelabuhan Barat (X: -1500..-500, Z: -500..+520)
	# Shipping containers, 3 cargo warehouses, 2 block gantry cranes & port floodlights
	var root: Node3D = _zone_port_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 61903

	var cont_xforms: Array[Transform3D] = []
	var cont_cols: Array[Color] = []
	var crane_xforms: Array[Transform3D] = []
	var crane_cols: Array[Color] = []
	var wh_xforms: Array[Transform3D] = []
	var wh_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var light_poles: Array[Transform3D] = []
	var light_bulbs: Array[Transform3D] = []

	var cont_palette: Array[Color] = [
		Color(0.78, 0.22, 0.16),
		Color(0.14, 0.40, 0.72),
		Color(0.86, 0.58, 0.14),
		Color(0.16, 0.54, 0.36),
		Color(0.68, 0.26, 0.20),
		Color(0.24, 0.38, 0.56)
	]

	# 1. Container stacks inside Port Yard (X: -1360..-1020, Z: -365..-235) with wide drift lanes
	var row_xs: Array[float] = [-1335.0, -1255.0, -1175.0, -1065.0]
	var row_zs: Array[float] = [-355.0, -325.0, -265.0, -235.0]
	for rx: float in row_xs:
		for rz: float in row_zs:
			var col1: Color = cont_palette[rng.randi() % cont_palette.size()]
			var c_size := Vector3(13.0, 3.2, 3.4)
			cont_xforms.append(Transform3D(Basis().scaled(c_size), Vector3(rx, 1.62, rz)))
			cont_cols.append(col1)
			var stack_h: float = 3.2
			if rng.randf() > 0.42:
				var col2: Color = cont_palette[rng.randi() % cont_palette.size()]
				cont_xforms.append(Transform3D(Basis().scaled(c_size), Vector3(rx, 4.82, rz)))
				cont_cols.append(col2)
				stack_h = 6.4
			_add_collider_only(Vector3(c_size.x, stack_h, c_size.z), Vector3(rx, stack_h * 0.5, rz), root)

	# Extra container stacks in southern port depot (X: -1320..-1100, Z: 250..350)
	var depot_xs: Array[float] = [-1300.0, -1200.0, -1100.0]
	var depot_zs: Array[float] = [260.0, 335.0]
	for dx: float in depot_xs:
		for dz: float in depot_zs:
			var d_col: Color = cont_palette[rng.randi() % cont_palette.size()]
			var c_dim := Vector3(14.0, 3.2, 3.6)
			cont_xforms.append(Transform3D(Basis().scaled(c_dim), Vector3(dx, 1.62, dz)))
			cont_cols.append(d_col)
			_add_collider_only(c_dim, Vector3(dx, 1.62, dz), root)

	# 2. 2 Large Block-Style Gantry Cranes over container yard
	var crane_xs: Array[float] = [-1295.0, -1120.0]
	for cx: float in crane_xs:
		var leg_col := Color(0.88, 0.42, 0.12)
		var boom_col := Color(0.20, 0.48, 0.74)
		var leg_zs: Array[float] = [-378.0, -212.0]
		for lz: float in leg_zs:
			var leg_pos := Vector3(cx, 11.0, lz)
			crane_xforms.append(Transform3D(Basis().scaled(Vector3(2.2, 22.0, 2.2)), leg_pos))
			crane_cols.append(leg_col)
			_add_collider_only(Vector3(2.4, 22.0, 2.4), leg_pos, root)
		# Overhead main girder beam spanning Z = -384..-206
		crane_xforms.append(Transform3D(Basis().scaled(Vector3(3.4, 2.6, 178.0)), Vector3(cx, 22.4, -295.0)))
		crane_cols.append(boom_col)
		# Trolley cabin under beam
		crane_xforms.append(Transform3D(Basis().scaled(Vector3(4.2, 2.2, 5.5)), Vector3(cx, 19.8, -295.0)))
		crane_cols.append(Color(0.92, 0.78, 0.18))

	# 3. 3 Large Cargo Warehouses (clear of X=-960, X=-620, Z=-180, Z=180 & repair station at -1040,90)
	var wh_defs: Array[Dictionary] = [
		{"pos": Vector3(-835.0, 0.0, -315.0), "dim": Vector3(68.0, 12.0, 34.0), "col": Color(0.32, 0.36, 0.42)},
		{"pos": Vector3(-745.0, 0.0, -245.0), "dim": Vector3(52.0, 10.5, 28.0), "col": Color(0.38, 0.36, 0.34)},
		{"pos": Vector3(-790.0, 0.0, 300.0),  "dim": Vector3(72.0, 12.5, 36.0), "col": Color(0.30, 0.35, 0.40)}
	]
	for wd: Dictionary in wh_defs:
		var wp: Vector3 = wd["pos"]
		var wdim: Vector3 = wd["dim"]
		var wcol: Color = wd["col"]
		wh_xforms.append(Transform3D(Basis().scaled(wdim), Vector3(wp.x, wdim.y * 0.5, wp.z)))
		wh_cols.append(wcol)
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(wdim.x + 1.8, 1.1, wdim.z + 1.8)), Vector3(wp.x, wdim.y + 0.55, wp.z)))
		roof_cols.append(wcol.darkened(0.24))
		_add_collider_only(wdim, Vector3(wp.x, wdim.y * 0.5, wp.z), root)

	# 4. Port Yard High-Mast Floodlights
	var mast_pts: Array[Vector2] = [
		Vector2(-1375.0, -385.0),
		Vector2(-1000.0, -385.0),
		Vector2(-1375.0, -205.0),
		Vector2(-1000.0, -205.0),
		Vector2(-910.0, 220.0),
		Vector2(-670.0, 220.0)
	]
	for mp: Vector2 in mast_pts:
		light_poles.append(Transform3D(Basis().scaled(Vector3(0.45, 14.0, 0.45)), Vector3(mp.x, 7.0, mp.y)))
		light_bulbs.append(Transform3D(Basis().scaled(Vector3(2.2, 0.55, 1.0)), Vector3(mp.x, 14.1, mp.y)))

	_build_multimesh_unit_boxes(cont_xforms, cont_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(crane_xforms, crane_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(wh_xforms, wh_cols, _mat_building_podium, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes_plain(light_poles, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(light_bulbs, _mat_lamp_bulb, root)


func _build_zone_s5_airfield_details() -> void:
	# Zone S5: Kawasan Lapang & Landasan Terbang (X: +500..+1500, Z: -500..+520)
	# 2 aircraft hangars, ATC control tower, glowing runway edge lights & 2 traffic-free stunt ramps
	var root: Node3D = _zone_airfield_root

	var body_xforms: Array[Transform3D] = []
	var body_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var glass_xforms: Array[Transform3D] = []
	var glass_cols: Array[Color] = []
	var runway_lights: Array[Transform3D] = []
	var beacon_xforms: Array[Transform3D] = []
	var beacon_cols: Array[Color] = []

	# 1. 2 Aircraft Hangars north of the runway (Z = -335, clear of Z=-420 & runway Z=-255)
	var hangar_xs: Array[float] = [940.0, 1110.0]
	for hx: float in hangar_xs:
		var h_dim := Vector3(48.0, 12.5, 34.0)
		var h_pos := Vector3(hx, h_dim.y * 0.5, -335.0)
		body_xforms.append(Transform3D(Basis().scaled(h_dim), h_pos))
		body_cols.append(Color(0.54, 0.58, 0.64))
		# Stepped vaulted roof cap
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(50.0, 1.6, 36.0)), Vector3(hx, 13.0, -335.0)))
		roof_cols.append(Color(0.24, 0.30, 0.38))
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(46.0, 2.2, 24.0)), Vector3(hx, 14.8, -335.0)))
		roof_cols.append(Color(0.28, 0.34, 0.42))
		# Hangar bay door facing runway (+Z)
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(34.0, 9.2, 0.5)), Vector3(hx, 4.6, -317.8)))
		roof_cols.append(Color(0.14, 0.17, 0.22))
		_add_collider_only(h_dim, h_pos, root)

	# 2. Air Traffic Control (ATC) Tower at (835, -335)
	var tx: float = 835.0
	var tz: float = -335.0
	body_xforms.append(Transform3D(Basis().scaled(Vector3(9.0, 22.0, 9.0)), Vector3(tx, 11.0, tz)))
	body_cols.append(Color(0.76, 0.78, 0.82))
	_add_collider_only(Vector3(9.5, 22.0, 9.5), Vector3(tx, 11.0, tz), root)
	# Cantilevered observation cab + glowing glass band + roof + radar mast + red aviation beacon
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(14.5, 1.4, 14.5)), Vector3(tx, 22.5, tz)))
	roof_cols.append(Color(0.26, 0.30, 0.36))
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(13.6, 3.2, 13.6)), Vector3(tx, 24.8, tz)))
	glass_cols.append(Color(0.62, 0.90, 1.0))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(15.2, 1.4, 15.2)), Vector3(tx, 27.0, tz)))
	roof_cols.append(Color(0.22, 0.26, 0.32))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(0.5, 6.0, 0.5)), Vector3(tx, 30.6, tz)))
	roof_cols.append(Color(0.55, 0.60, 0.66))
	beacon_xforms.append(Transform3D(Basis().scaled(Vector3(0.95, 0.95, 0.95)), Vector3(tx, 34.0, tz)))
	beacon_cols.append(Color(1.0, 0.16, 0.14))

	# 3. Glowing Runway Edge Lights along both sides of Airstrip (X: 805..1235, Z = -256 & -164)
	var lx: float = 805.0
	while lx <= 1236.0:
		runway_lights.append(Transform3D(Basis().scaled(Vector3(0.55, 0.55, 0.55)), Vector3(lx, 0.30, -256.5)))
		runway_lights.append(Transform3D(Basis().scaled(Vector3(0.55, 0.55, 0.55)), Vector3(lx, 0.30, -163.5)))
		lx += 36.0

	# 4. 2 Traffic-Free Stunt Launch Ramps south of runway (Z = -85, flush bottom lips)
	_add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(930.0, 0.96, -85.0), Vector3(14.0, -90.0, 0.0), _mat_ramp, false, root)
	_add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(1110.0, 0.96, -85.0), Vector3(14.0, 90.0, 0.0), _mat_ramp, false, root)

	# 5. Open Drift Practice Apexes in southern open field (X: 900..1140, Z = 300)
	var apex_xs: Array[float] = [920.0, 1020.0, 1120.0]
	for ax: float in apex_xs:
		_add_solid_box(Vector3(5.5, 0.7, 5.5), Vector3(ax, 0.35, 300.0), Vector3.ZERO, _mat_stripe_yellow, false, root)

	_build_multimesh_unit_boxes(body_xforms, body_cols, _mat_building_podium, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(glass_xforms, glass_cols, _mat_shop_glass, root)
	_build_multimesh_unit_boxes_plain(runway_lights, _mat_lamp_bulb, root)
	_build_multimesh_unit_boxes(beacon_xforms, beacon_cols, _mat_beacon_red, root)


func _build_zone_s6_village_details() -> void:
	# Zone S6: Desa Timur (X: +1500..+2500, Z: -500..+520)
	# Village houses with stepped roofs, roadside stalls, village trees & warm lamps
	var root: Node3D = _zone_village_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 61906

	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var awning_xforms: Array[Transform3D] = []
	var awning_cols: Array[Color] = []
	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []
	var tree_pts: Array[Vector3] = []

	var house_walls: Array[Color] = [
		Color(0.86, 0.80, 0.68),
		Color(0.76, 0.64, 0.50),
		Color(0.80, 0.84, 0.76),
		Color(0.84, 0.76, 0.66),
		Color(0.72, 0.78, 0.84)
	]
	var house_roofs: Array[Color] = [
		Color(0.62, 0.24, 0.16),
		Color(0.18, 0.42, 0.28),
		Color(0.32, 0.36, 0.44),
		Color(0.54, 0.30, 0.18)
	]
	var stall_cols: Array[Color] = [
		Color(0.92, 0.42, 0.16),
		Color(0.16, 0.68, 0.46),
		Color(0.20, 0.58, 0.88),
		Color(0.90, 0.72, 0.16)
	]

	# 12 Village Blocks safely between roads (X: 1500, 1820, 2160, 2420 | Z: -420, -180, 0, 180, 420)
	var block_xs: Array[float] = [1660.0, 1990.0, 2290.0]
	var block_zs: Array[float] = [-300.0, -90.0, 90.0, 300.0]
	var sub_offsets: Array[Vector2] = [
		Vector2(-56.0, -28.0),
		Vector2(56.0, -28.0),
		Vector2(-56.0, 28.0),
		Vector2(56.0, 28.0)
	]

	for bx: float in block_xs:
		for bz: float in block_zs:
			for off: Vector2 in sub_offsets:
				var hx: float = bx + off.x + rng.randf_range(-8.0, 8.0)
				var hz: float = bz + off.y + rng.randf_range(-6.0, 6.0)
				if rng.randf() < 0.30:
					# Open green yard with a small cluster of village trees
					tree_pts.append(Vector3(hx - 4.0, 0.0, hz - 3.0))
					tree_pts.append(Vector3(hx + 5.0, 0.0, hz + 4.0))
					continue

				var hw: float = rng.randf_range(10.0, 14.5)
				var hd: float = rng.randf_range(9.0, 13.0)
				var hh: float = rng.randf_range(4.2, 6.8)
				var wcol: Color = house_walls[rng.randi() % house_walls.size()]
				var rcol: Color = house_roofs[rng.randi() % house_roofs.size()]

				wall_xforms.append(Transform3D(Basis().scaled(Vector3(hw, hh, hd)), Vector3(hx, hh * 0.5, hz)))
				wall_cols.append(wcol)
				# Stepped pitched-style village roof (2 tiers)
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(hw + 1.8, 0.9, hd + 1.8)), Vector3(hx, hh + 0.45, hz)))
				roof_cols.append(rcol)
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(hw * 0.72, 1.3, hd * 0.72)), Vector3(hx, hh + 1.45, hz)))
				roof_cols.append(rcol.darkened(0.12))
				_add_collider_only(Vector3(hw, hh, hd), Vector3(hx, hh * 0.5, hz), root)

				# Backyard tree next to house
				tree_pts.append(Vector3(hx + hw * 0.5 + 4.5, 0.0, hz + rng.randf_range(-4.0, 4.0)))

	# Roadside Village Stalls / Warung along main rural spine (Z = 0 & X = 1820)
	var stall_pts: Array[Vector2] = [
		Vector2(1745.0, -24.0),
		Vector2(1895.0, 24.0),
		Vector2(2065.0, -24.0),
		Vector2(2235.0, 24.0),
		Vector2(1800.0, 120.0),
		Vector2(1842.0, -120.0)
	]
	for idx in range(stall_pts.size()):
		var sp: Vector2 = stall_pts[idx]
		wall_xforms.append(Transform3D(Basis().scaled(Vector3(9.0, 3.2, 5.5)), Vector3(sp.x, 1.6, sp.y)))
		wall_cols.append(Color(0.76, 0.68, 0.56))
		awning_xforms.append(Transform3D(Basis().scaled(Vector3(10.2, 0.55, 6.8)), Vector3(sp.x, 3.45, sp.y)))
		awning_cols.append(stall_cols[idx % stall_cols.size()])
		_add_collider_only(Vector3(9.0, 3.2, 5.5), Vector3(sp.x, 1.6, sp.y), root)

	# Warm Village Streetlamps along Z = 0
	for lx_i in range(1580, 2381, 80):
		var lxf: float = float(lx_i)
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.22, 6.0, 0.22)), Vector3(lxf, 3.0, -10.5)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(0.45, 0.22, 1.25)), Vector3(lxf, 5.95, -9.9)))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.22, 0.14)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.12, 0.36, 0.16)
	_spawn_tree_batch(tree_pts, root, rng, trunk_mat, crown_mat)

	_build_multimesh_unit_boxes(wall_xforms, wall_cols, _mat_building_facade, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(awning_xforms, awning_cols, _mat_shop_awning, root)
	_build_multimesh_unit_boxes_plain(pole_xforms, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(bulb_xforms, _mat_lamp_bulb, root)


func _build_zone_n4_suburb_details() -> void:
	# Zone N4: Pinggir Bandar & Taman Perumahan (X: -500..+500, Z: -1520..-500)
	# Terrace/bungalow housing rows, corner mini-markets, central suburban park & streetlamps
	var root: Node3D = _zone_suburb_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 61904

	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var awning_xforms: Array[Transform3D] = []
	var awning_cols: Array[Color] = []
	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []
	var tree_pts: Array[Vector3] = []

	var sub_walls: Array[Color] = [
		Color(0.84, 0.82, 0.78),
		Color(0.76, 0.80, 0.84),
		Color(0.86, 0.78, 0.70),
		Color(0.78, 0.84, 0.80)
	]
	var sub_roofs: Array[Color] = [
		Color(0.56, 0.24, 0.18),
		Color(0.28, 0.34, 0.42),
		Color(0.46, 0.32, 0.22)
	]
	var shop_awnings: Array[Color] = [
		Color(0.14, 0.66, 0.78),
		Color(0.92, 0.46, 0.16),
		Color(0.20, 0.74, 0.46)
	]

	# 1. Suburban Housing Quadrants (NW, NE, SW) — safely clear of roads (X=-420, 0, 420; Z=-1420, -960, -420)
	# and repair station at (210, -870)
	var quad_rects: Array[Dictionary] = [
		{"x0": -360.0, "x1": -75.0, "z0": -1350.0, "z1": -1025.0},
		{"x0": 75.0,   "x1": 360.0, "z0": -1350.0, "z1": -1025.0},
		{"x0": -360.0, "x1": -75.0, "z0": -895.0,  "z1": -565.0}
	]
	for qr: Dictionary in quad_rects:
		var x0: float = float(qr["x0"])
		var x1: float = float(qr["x1"])
		var z0: float = float(qr["z0"])
		var z1: float = float(qr["z1"])
		var cur_z: float = z0 + 28.0
		while cur_z <= z1 - 24.0:
			var cur_x: float = x0 + 30.0
			while cur_x <= x1 - 24.0:
				var is_terrace: bool = rng.randf() > 0.45
				var hw: float = 28.0 if is_terrace else 15.0
				var hd: float = 13.0 if is_terrace else 14.0
				var hh: float = rng.randf_range(6.8, 9.5)
				var wcol: Color = sub_walls[rng.randi() % sub_walls.size()]
				var rcol: Color = sub_roofs[rng.randi() % sub_roofs.size()]

				wall_xforms.append(Transform3D(Basis().scaled(Vector3(hw, hh, hd)), Vector3(cur_x, hh * 0.5, cur_z)))
				wall_cols.append(wcol)
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(hw + 1.4, 1.0, hd + 1.4)), Vector3(cur_x, hh + 0.5, cur_z)))
				roof_cols.append(rcol)
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(hw * 0.80, 1.2, hd * 0.72)), Vector3(cur_x, hh + 1.5, cur_z)))
				roof_cols.append(rcol.darkened(0.14))
				_add_collider_only(Vector3(hw, hh, hd), Vector3(cur_x, hh * 0.5, cur_z), root)

				if rng.randf() > 0.45:
					tree_pts.append(Vector3(cur_x, 0.0, cur_z + hd * 0.5 + 6.5))
				cur_x += 64.0
			cur_z += 72.0

	# 2. Suburban Corner Shop Rows along X = +/-36 facing the central X = 0 avenue
	var shop_zs: Array[float] = [-1240.0, -1110.0, -790.0, -640.0]
	var shop_sides: Array[float] = [-1.0, 1.0]
	for s_i in range(shop_zs.size()):
		var sz: float = shop_zs[s_i]
		for side: float in shop_sides:
			var sx: float = side * 34.0
			var s_dim := Vector3(16.0, 8.2, 34.0)
			wall_xforms.append(Transform3D(Basis().scaled(s_dim), Vector3(sx, s_dim.y * 0.5, sz)))
			wall_cols.append(Color(0.74, 0.78, 0.84))
			roof_xforms.append(Transform3D(Basis().scaled(Vector3(17.2, 0.9, 35.2)), Vector3(sx, 8.65, sz)))
			roof_cols.append(Color(0.26, 0.30, 0.36))
			awning_xforms.append(Transform3D(Basis().scaled(Vector3(1.8, 0.8, 30.0)), Vector3(sx - side * 8.8, 3.6, sz)))
			awning_cols.append(shop_awnings[s_i % shop_awnings.size()])
			_add_collider_only(s_dim, Vector3(sx, s_dim.y * 0.5, sz), root)

	# 3. Suburban Recreation Park in SE quadrant (X: 110..350, Z: -760..-540 — clear of repair station at 210,-870)
	_add_visual_slab(Vector3(70.0, 0.08, 70.0), Vector3(230.0, 0.04, -650.0), _mat_sidewalk, root)
	# Park gazebo canopy + pillars
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(12.0, 0.7, 12.0)), Vector3(230.0, 4.4, -650.0)))
	roof_cols.append(Color(0.18, 0.52, 0.36))
	var g_offs: Array[float] = [-5.0, 5.0]
	for gx: float in g_offs:
		for gz: float in g_offs:
			pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.45, 4.2, 0.45)), Vector3(230.0 + gx, 2.1, -650.0 + gz)))
	# Park trees ring
	for px in range(125, 341, 36):
		tree_pts.append(Vector3(float(px), 0.0, -745.0))
		tree_pts.append(Vector3(float(px), 0.0, -555.0))
	for pz in range(-715, -580, 36):
		tree_pts.append(Vector3(125.0, 0.0, float(pz)))
		tree_pts.append(Vector3(335.0, 0.0, float(pz)))

	# 4. Suburban Streetlamps along X = 0 and Z = -960
	for lz_i in range(-1360, -520, 90):
		var lzf: float = float(lz_i)
		if absf(lzf + 960.0) < 28.0:
			continue
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.24, 6.6, 0.24)), Vector3(-10.5, 3.3, lzf)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(1.35, 0.24, 0.42)), Vector3(-9.9, 6.55, lzf)))
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.24, 6.6, 0.24)), Vector3(10.5, 3.3, lzf)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(1.35, 0.24, 0.42)), Vector3(9.9, 6.55, lzf)))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.22, 0.14)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.11, 0.34, 0.16)
	_spawn_tree_batch(tree_pts, root, rng, trunk_mat, crown_mat)

	_build_multimesh_unit_boxes(wall_xforms, wall_cols, _mat_building_facade, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(awning_xforms, awning_cols, _mat_shop_awning, root)
	_build_multimesh_unit_boxes_plain(pole_xforms, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(bulb_xforms, _mat_lamp_bulb, root)

# ==============================================================================
# PATCH 6.20 — FASA 2 PENGISIAN 3D KELOMPOK BARAT (S1, S2, N1, N2 & N3) + MUKA BUMI
# ==============================================================================
func _add_solid_cylinder_collider(radius: float, height: float, pos: Vector3, parent_node: Node3D) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	sb.add_child(cs)
	parent_node.add_child(sb)


func _build_multimesh_cylinders(xforms: Array[Transform3D], cols: Array[Color], mat: StandardMaterial3D, parent_node: Node3D, radial_segs: int = 12) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = radial_segs
	mm.mesh = cyl
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(mmi)


func _spawn_terraced_hill(xz: Vector2, base_r: float, total_h: float, rock_mat: StandardMaterial3D, cap_mat: StandardMaterial3D, parent_node: Node3D) -> void:
	var h1: float = total_h * 0.44
	var h2: float = total_h * 0.34
	var h3: float = total_h * 0.22

	var hill_body := StaticBody3D.new()
	hill_body.position = Vector3(xz.x, 0.0, xz.y)

	var col1 := CollisionShape3D.new()
	var sh1 := CylinderShape3D.new()
	sh1.radius = base_r * 0.88
	sh1.height = h1
	col1.shape = sh1
	col1.position = Vector3(0.0, h1 * 0.5, 0.0)
	hill_body.add_child(col1)

	var mi1 := MeshInstance3D.new()
	var m1 := CylinderMesh.new()
	m1.bottom_radius = base_r
	m1.top_radius = base_r * 0.72
	m1.height = h1
	m1.radial_segments = 10
	mi1.mesh = m1
	mi1.position = Vector3(0.0, h1 * 0.5, 0.0)
	mi1.material_override = rock_mat
	mi1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hill_body.add_child(mi1)

	var col2 := CollisionShape3D.new()
	var sh2 := CylinderShape3D.new()
	sh2.radius = base_r * 0.62
	sh2.height = h2
	col2.shape = sh2
	col2.position = Vector3(0.0, h1 + h2 * 0.5, 0.0)
	hill_body.add_child(col2)

	var mi2 := MeshInstance3D.new()
	var m2 := CylinderMesh.new()
	m2.bottom_radius = base_r * 0.74
	m2.top_radius = base_r * 0.42
	m2.height = h2
	m2.radial_segments = 10
	mi2.mesh = m2
	mi2.position = Vector3(0.0, h1 + h2 * 0.5, 0.0)
	mi2.material_override = rock_mat
	mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hill_body.add_child(mi2)

	var mi3 := MeshInstance3D.new()
	var m3 := CylinderMesh.new()
	m3.bottom_radius = base_r * 0.44
	m3.top_radius = maxf(base_r * 0.14, 3.0)
	m3.height = h3
	m3.radial_segments = 10
	mi3.mesh = m3
	mi3.position = Vector3(0.0, h1 + h2 + h3 * 0.5, 0.0)
	mi3.material_override = cap_mat
	mi3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hill_body.add_child(mi3)

	parent_node.add_child(hill_body)


func _build_zone_s1_west_cape_details() -> void:
	# Zone S1: Tanjung Barat & Rumah Api (X: -3520..-2500, Z: -500..+520)
	# Elevated rocky headland plateau (Y=12m) with drivable ramps, striped Lighthouse, jetty & coastal stunt ramp
	var root: Node3D = _zone_s1_cape_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62001

	var rock_tex: ImageTexture = _make_speckled_texture(Color(0.30, 0.28, 0.26), 0.07, 0, 1.0, 621)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_texture = rock_tex
	rock_mat.uv1_triplanar = true
	rock_mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
	rock_mat.roughness = 0.94

	var grass_cap := StandardMaterial3D.new()
	grass_cap.albedo_texture = _mat_grass.albedo_texture
	grass_cap.albedo_color = Color(0.76, 0.86, 0.72)
	grass_cap.uv1_triplanar = true
	grass_cap.uv1_scale = Vector3(0.08, 0.08, 0.08)
	grass_cap.roughness = 0.96

	# 1. Elevated Headland Cliff Plateau (Y = 12.0) at (-3090, -220)
	_add_solid_box(Vector3(120.0, 12.0, 96.0), Vector3(-3090.0, 6.0, -220.0), Vector3.ZERO, rock_mat, false, root)
	_add_visual_slab(Vector3(116.0, 0.12, 92.0), Vector3(-3090.0, 12.06, -220.0), _mat_concrete, root)

	# Safety guardrails on North & West cliff edges
	_add_solid_box(Vector3(120.0, 1.3, 1.2), Vector3(-3090.0, 12.65, -267.5), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(1.2, 1.3, 96.0), Vector3(-3149.5, 12.65, -220.0), Vector3.ZERO, _mat_guardrail, false, root)

	# 2 Smooth Drivable Cliff Ramps (East approach & South approach, clear of Z=0 road)
	_add_ramp_between(Vector3(-2860.0, 0.02, -220.0), Vector3(-3030.0, 12.0, -220.0), 13.0, _mat_touge, root)
	_add_ramp_between(Vector3(-3090.0, 0.02, -32.0), Vector3(-3090.0, 12.0, -172.0), 13.0, _mat_touge, root)

	# Flanking rocky coastal hills around the headland
	_spawn_terraced_hill(Vector2(-3250.0, -295.0), 46.0, 32.0, rock_mat, grass_cap, root)
	_spawn_terraced_hill(Vector2(-3245.0, -145.0), 38.0, 26.0, rock_mat, grass_cap, root)
	_spawn_terraced_hill(Vector2(-2670.0, -295.0), 42.0, 28.0, rock_mat, grass_cap, root)

	# 2. Iconic Red-and-White Striped Lighthouse on top of the cliff at (-3120, 12.0, -225)
	var lh_x: float = -3120.0
	var lh_z: float = -225.0
	var cyl_xforms: Array[Transform3D] = []
	var cyl_cols: Array[Color] = []
	var band_h: float = 5.5
	for b_i in range(5):
		var col_b: Color = Color(0.92, 0.94, 0.96) if (b_i % 2 == 0) else Color(0.84, 0.16, 0.14)
		var rad_b: float = lerpf(8.4, 5.2, float(b_i) / 4.0)
		var y_b: float = 12.0 + float(b_i) * band_h + band_h * 0.5
		cyl_xforms.append(Transform3D(Basis().scaled(Vector3(rad_b, band_h, rad_b)), Vector3(lh_x, y_b, lh_z)))
		cyl_cols.append(col_b)
	_add_solid_cylinder_collider(4.2, 28.0, Vector3(lh_x, 26.0, lh_z), root)

	var lamp_xforms: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(4.2, 3.4, 4.2)), Vector3(lh_x, 41.2, lh_z))
	]
	var dome_xforms: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(6.2, 1.0, 6.2)), Vector3(lh_x, 39.6, lh_z)),
		Transform3D(Basis().scaled(Vector3(5.6, 2.2, 5.6)), Vector3(lh_x, 43.8, lh_z))
	]
	var dome_cols: Array[Color] = [Color(0.20, 0.24, 0.30), Color(0.82, 0.16, 0.14)]

	# Keeper's coastal cottage next to lighthouse
	var box_xforms: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(14.0, 5.2, 10.0)), Vector3(-3080.0, 14.6, -245.0))
	]
	var box_cols: Array[Color] = [Color(0.90, 0.88, 0.82)]
	_add_collider_only(Vector3(14.0, 5.2, 10.0), Vector3(-3080.0, 14.6, -245.0), root)

	# 3. West Coastal Pier / Jetty in SW open bay
	_add_solid_box(Vector3(96.0, 1.2, 22.0), Vector3(-3260.0, 0.6, 300.0), Vector3.ZERO, _mat_concrete, false, root)
	var jetty_posts: Array[Transform3D] = []
	for jx in range(-3300, -3219, 20):
		jetty_posts.append(Transform3D(Basis().scaled(Vector3(0.45, 5.5, 0.45)), Vector3(float(jx), 3.3, 290.0)))
		lamp_xforms.append(Transform3D(Basis().scaled(Vector3(0.8, 0.35, 0.8)), Vector3(float(jx), 6.2, 290.0)))

	# 4. Coastal Stunt Launch Ramp at (-2720, 310)
	_add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(-2720.0, 0.96, 310.0), Vector3(14.0, -90.0, 0.0), _mat_ramp, false, root)

	# Scattered coastal trees in SE meadow (away from repair station at -2920, 90)
	var cape_trees: Array[Vector3] = []
	for t_i in range(28):
		var tx: float = rng.randf_range(-3280.0, -2540.0)
		var tz: float = rng.randf_range(160.0, 375.0)
		if absf(tx + 2720.0) < 42.0 and absf(tz - 310.0) < 30.0:
			continue
		if absf(tx + 3260.0) < 62.0 and absf(tz - 300.0) < 28.0:
			continue
		cape_trees.append(Vector3(tx, 0.0, tz))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.22, 0.14)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.11, 0.34, 0.16)
	_spawn_tree_batch(cape_trees, root, rng, trunk_mat, crown_mat)

	_build_multimesh_cylinders(cyl_xforms, cyl_cols, _mat_building_roof, root, 14)
	_build_multimesh_cylinders(dome_xforms, dome_cols, _mat_building_roof, root, 12)
	_build_multimesh_unit_boxes(box_xforms, box_cols, _mat_building_facade, root)
	_build_multimesh_unit_boxes_plain(jetty_posts, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(lamp_xforms, _mat_lamp_bulb, root)


func _build_zone_s2_refinery_details() -> void:
	# Zone S2: Depoh Kontena & Loji Minyak (X: -2500..-1500, Z: -500..+520)
	var root: Node3D = _zone_s2_refinery_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62002

	_add_visual_slab(Vector3(760.0, 0.06, 300.0), Vector3(-1920.0, 0.02, -210.0), _mat_concrete, root)
	_add_visual_slab(Vector3(740.0, 0.06, 280.0), Vector3(-1920.0, 0.02, 210.0), _mat_concrete, root)

	var tank_xforms: Array[Transform3D] = []
	var tank_cols: Array[Color] = []
	var pipe_xforms: Array[Transform3D] = []
	var pipe_cols: Array[Color] = []
	var beacon_xforms: Array[Transform3D] = []
	var beacon_cols: Array[Color] = []
	var cont_xforms: Array[Transform3D] = []
	var cont_cols: Array[Color] = []
	var wh_xforms: Array[Transform3D] = []
	var wh_cols: Array[Color] = []
	var light_poles: Array[Transform3D] = []
	var light_bulbs: Array[Transform3D] = []

	# 1. 12 Large Cylindrical Oil Storage Tanks
	var tank_xs: Array[float] = [-2250.0, -2120.0, -1990.0, -1860.0, -1730.0, -1600.0]
	var tank_zs: Array[float] = [-295.0, -145.0]
	for tx: float in tank_xs:
		for tz: float in tank_zs:
			var t_diam: float = 28.0
			var t_h: float = 15.5
			var t_col := Color(0.84, 0.86, 0.89) if (int(absf(tx)) % 260 == 0) else Color(0.76, 0.80, 0.85)
			tank_xforms.append(Transform3D(Basis().scaled(Vector3(t_diam, t_h, t_diam)), Vector3(tx, t_h * 0.5, tz)))
			tank_cols.append(t_col)
			tank_xforms.append(Transform3D(Basis().scaled(Vector3(t_diam + 0.3, 1.4, t_diam + 0.3)), Vector3(tx, t_h * 0.65, tz)))
			tank_cols.append(Color(0.88, 0.44, 0.12))
			_add_solid_cylinder_collider(t_diam * 0.5, t_h, Vector3(tx, t_h * 0.5, tz), root)

	# 2. Refinery Distillation Towers & Overhead Pipe Bridges
	pipe_xforms.append(Transform3D(Basis().scaled(Vector3(680.0, 1.4, 2.2)), Vector3(-1925.0, 8.8, -220.0)))
	pipe_cols.append(Color(0.62, 0.66, 0.72))
	var tower_xs: Array[float] = [-2185.0, -1925.0, -1665.0]
	for rtx: float in tower_xs:
		tank_xforms.append(Transform3D(Basis().scaled(Vector3(7.5, 34.0, 7.5)), Vector3(rtx, 17.0, -220.0)))
		tank_cols.append(Color(0.58, 0.62, 0.68))
		_add_solid_cylinder_collider(3.8, 34.0, Vector3(rtx, 17.0, -220.0), root)
		beacon_xforms.append(Transform3D(Basis().scaled(Vector3(1.1, 1.1, 1.1)), Vector3(rtx, 34.8, -220.0)))
		beacon_cols.append(Color(1.0, 0.18, 0.14))

	# 3. Southern Container Depot & 2 Logistics Sheds
	var cont_palette: Array[Color] = [
		Color(0.78, 0.22, 0.16),
		Color(0.14, 0.42, 0.74),
		Color(0.86, 0.58, 0.14),
		Color(0.18, 0.54, 0.36)
	]
	var dep_xs: Array[float] = [-2230.0, -2140.0, -2050.0, -1960.0]
	var dep_zs: Array[float] = [145.0, 210.0, 275.0]
	for dx: float in dep_xs:
		for dz: float in dep_zs:
			var c_dim := Vector3(15.0, 3.2, 3.6)
			cont_xforms.append(Transform3D(Basis().scaled(c_dim), Vector3(dx, 1.62, dz)))
			cont_cols.append(cont_palette[rng.randi() % cont_palette.size()])
			var stack_h: float = 3.2
			if rng.randf() > 0.45:
				cont_xforms.append(Transform3D(Basis().scaled(c_dim), Vector3(dx, 4.82, dz)))
				cont_cols.append(cont_palette[rng.randi() % cont_palette.size()])
				stack_h = 6.4
			_add_collider_only(Vector3(c_dim.x, stack_h, c_dim.z), Vector3(dx, stack_h * 0.5, dz), root)

	var shed_zs: Array[float] = [145.0, 270.0]
	for sz: float in shed_zs:
		var s_dim := Vector3(64.0, 11.0, 32.0)
		wh_xforms.append(Transform3D(Basis().scaled(s_dim), Vector3(-1710.0, 5.5, sz)))
		wh_cols.append(Color(0.36, 0.40, 0.46))
		_add_collider_only(s_dim, Vector3(-1710.0, 5.5, sz), root)

	var flood_pts: Array[Vector2] = [
		Vector2(-2270.0, -70.0), Vector2(-1920.0, -70.0), Vector2(-1570.0, -70.0),
		Vector2(-2270.0, 95.0),  Vector2(-1920.0, 95.0),  Vector2(-1570.0, 95.0)
	]
	for fp: Vector2 in flood_pts:
		light_poles.append(Transform3D(Basis().scaled(Vector3(0.45, 13.5, 0.45)), Vector3(fp.x, 6.75, fp.y)))
		light_bulbs.append(Transform3D(Basis().scaled(Vector3(2.2, 0.55, 1.0)), Vector3(fp.x, 13.6, fp.y)))

	_build_multimesh_cylinders(tank_xforms, tank_cols, _mat_building_roof, root, 14)
	_build_multimesh_unit_boxes(pipe_xforms, pipe_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(beacon_xforms, beacon_cols, _mat_beacon_red, root)
	_build_multimesh_unit_boxes(cont_xforms, cont_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(wh_xforms, wh_cols, _mat_building_podium, root)
	_build_multimesh_unit_boxes_plain(light_poles, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(light_bulbs, _mat_lamp_bulb, root)


func _build_zone_n3_industrial_north_details() -> void:
	# Zone N3: Taman Perindustrian Utara (X: -1500..-500, Z: -1520..-500)
	var root: Node3D = _zone_n3_ind_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62003

	_add_visual_slab(Vector3(780.0, 0.06, 330.0), Vector3(-920.0, 0.02, -1190.0), _mat_concrete, root)
	_add_visual_slab(Vector3(780.0, 0.06, 360.0), Vector3(-920.0, 0.02, -700.0), _mat_concrete, root)

	var body_xforms: Array[Transform3D] = []
	var body_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var stack_xforms: Array[Transform3D] = []
	var stack_cols: Array[Color] = []
	var beacon_xforms: Array[Transform3D] = []
	var beacon_cols: Array[Color] = []
	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []

	var fac_cols: Array[Color] = [
		Color(0.38, 0.42, 0.48),
		Color(0.44, 0.42, 0.40),
		Color(0.34, 0.40, 0.46),
		Color(0.46, 0.48, 0.52)
	]

	var fac_centers: Array[Vector2] = [
		Vector2(-1230.0, -1260.0), Vector2(-1020.0, -1135.0), Vector2(-810.0, -1260.0), Vector2(-600.0, -1135.0),
		Vector2(-1230.0, -780.0),  Vector2(-1020.0, -610.0),  Vector2(-810.0, -780.0),  Vector2(-600.0, -610.0)
	]

	for i in range(fac_centers.size()):
		var fc: Vector2 = fac_centers[i]
		var fw: float = rng.randf_range(76.0, 96.0)
		var fd: float = rng.randf_range(42.0, 56.0)
		var fh: float = rng.randf_range(11.0, 15.0)
		var col: Color = fac_cols[i % fac_cols.size()]

		body_xforms.append(Transform3D(Basis().scaled(Vector3(fw, fh, fd)), Vector3(fc.x, fh * 0.5, fc.y)))
		body_cols.append(col)
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(fw + 2.0, 1.2, fd + 2.0)), Vector3(fc.x, fh + 0.6, fc.y)))
		roof_cols.append(col.darkened(0.24))
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(fw * 0.68, 2.0, fd * 0.28)), Vector3(fc.x, fh + 2.0, fc.y)))
		roof_cols.append(Color(0.26, 0.34, 0.42))
		_add_collider_only(Vector3(fw, fh, fd), Vector3(fc.x, fh * 0.5, fc.y), root)

		if i % 2 == 0:
			var sx: float = fc.x + fw * 0.35
			var sz: float = fc.y - fd * 0.30
			stack_xforms.append(Transform3D(Basis().scaled(Vector3(3.4, 28.0, 3.4)), Vector3(sx, 14.0, sz)))
			stack_cols.append(Color(0.56, 0.58, 0.62))
			beacon_xforms.append(Transform3D(Basis().scaled(Vector3(0.9, 0.9, 0.9)), Vector3(sx, 28.6, sz)))
			beacon_cols.append(Color(1.0, 0.16, 0.14))

	for lx_i in range(-1360, -480, 88):
		var lxf: float = float(lx_i)
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.26, 7.6, 0.26)), Vector3(lxf, 3.8, -948.5)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(0.50, 0.24, 1.35)), Vector3(lxf, 7.55, -949.2)))
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.26, 7.6, 0.26)), Vector3(lxf, 3.8, -971.5)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(0.50, 0.24, 1.35)), Vector3(lxf, 7.55, -970.8)))

	_build_multimesh_unit_boxes(body_xforms, body_cols, _mat_building_podium, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_cylinders(stack_xforms, stack_cols, _mat_building_roof, root, 10)
	_build_multimesh_unit_boxes(beacon_xforms, beacon_cols, _mat_beacon_red, root)
	_build_multimesh_unit_boxes_plain(pole_xforms, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(bulb_xforms, _mat_lamp_bulb, root)


func _build_zone_n2_quarry_details() -> void:
	# Zone N2: Kuari & Tapak Pembinaan (X: -2500..-1500, Z: -1520..-500)
	# 3-tier drivable rocky quarry terraces in North half + construction site & jump in South half
	var root: Node3D = _zone_n2_quarry_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62004

	var dirt_tex: ImageTexture = _make_speckled_texture(Color(0.46, 0.36, 0.25), 0.08, 0, 1.0, 622)
	var dirt_mat := StandardMaterial3D.new()
	dirt_mat.albedo_texture = dirt_tex
	dirt_mat.uv1_triplanar = true
	dirt_mat.uv1_scale = Vector3(0.08, 0.08, 0.08)
	dirt_mat.roughness = 0.96

	var quarry_rock_tex: ImageTexture = _make_speckled_texture(Color(0.36, 0.33, 0.30), 0.07, 0, 1.0, 623)
	var quarry_rock_mat := StandardMaterial3D.new()
	quarry_rock_mat.albedo_texture = quarry_rock_tex
	quarry_rock_mat.uv1_triplanar = true
	quarry_rock_mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
	quarry_rock_mat.roughness = 0.95

	_add_visual_slab(Vector3(820.0, 0.06, 360.0), Vector3(-1920.0, 0.02, -1190.0), dirt_mat, root)

	# Tier 1 Drivable Quarry Plateau (Y = 7.0)
	_add_solid_box(Vector3(240.0, 7.0, 210.0), Vector3(-2020.0, 3.5, -1185.0), Vector3.ZERO, dirt_mat, false, root)
	_add_ramp_between(Vector3(-1770.0, 0.02, -1185.0), Vector3(-1900.0, 7.0, -1185.0), 16.0, dirt_mat, root)

	# Tier 2 Drivable Upper Quarry Terrace (Y = 14.0)
	_add_solid_box(Vector3(190.0, 14.0, 190.0), Vector3(-2235.0, 7.0, -1185.0), Vector3.ZERO, quarry_rock_mat, false, root)
	_add_ramp_between(Vector3(-2015.0, 7.0, -1185.0), Vector3(-2140.0, 14.0, -1185.0), 14.0, dirt_mat, root)

	_add_solid_box(Vector3(1.2, 1.3, 190.0), Vector3(-2329.5, 14.65, -1185.0), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(190.0, 1.3, 1.2), Vector3(-2235.0, 14.65, -1279.5), Vector3.ZERO, _mat_guardrail, false, root)

	# Tier 3 Solid Quarry Cliff Backdrop Hills
	_spawn_terraced_hill(Vector2(-2250.0, -1335.0), 46.0, 36.0, quarry_rock_mat, dirt_mat, root)
	_spawn_terraced_hill(Vector2(-2040.0, -1340.0), 42.0, 32.0, quarry_rock_mat, dirt_mat, root)
	_spawn_terraced_hill(Vector2(-1820.0, -1335.0), 38.0, 26.0, quarry_rock_mat, dirt_mat, root)
	_spawn_terraced_hill(Vector2(-1620.0, -1330.0), 44.0, 30.0, quarry_rock_mat, dirt_mat, root)

	# South Half: Construction Site Materials & Dirt Jump (clear of repair station at -1920, -870)
	_add_visual_slab(Vector3(760.0, 0.06, 260.0), Vector3(-1920.0, 0.02, -650.0), dirt_mat, root)
	_add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(-2220.0, 0.96, -640.0), Vector3(14.0, -90.0, 0.0), _mat_ramp, false, root)

	var prop_xforms: Array[Transform3D] = []
	var prop_cols: Array[Color] = []
	var block_spots: Array[Vector2] = [
		Vector2(-2140.0, -720.0), Vector2(-2060.0, -580.0), Vector2(-1760.0, -720.0),
		Vector2(-1660.0, -640.0), Vector2(-1590.0, -570.0), Vector2(-1960.0, -590.0)
	]
	for idx in range(block_spots.size()):
		var bp: Vector2 = block_spots[idx]
		var bw: float = rng.randf_range(12.0, 22.0)
		var bd: float = rng.randf_range(8.0, 14.0)
		var bh: float = rng.randf_range(4.0, 9.0)
		var pcol := Color(0.62, 0.64, 0.66) if (idx % 2 == 0) else Color(0.86, 0.54, 0.14)
		prop_xforms.append(Transform3D(Basis().scaled(Vector3(bw, bh, bd)), Vector3(bp.x, bh * 0.5, bp.y)))
		prop_cols.append(pcol)
		_add_collider_only(Vector3(bw, bh, bd), Vector3(bp.x, bh * 0.5, bp.y), root)

	prop_xforms.append(Transform3D(Basis().scaled(Vector3(24.0, 6.2, 12.0)), Vector3(-1640.0, 3.1, -740.0)))
	prop_cols.append(Color(0.24, 0.46, 0.68))
	_add_collider_only(Vector3(24.0, 6.2, 12.0), Vector3(-1640.0, 3.1, -740.0), root)

	_build_multimesh_unit_boxes(prop_xforms, prop_cols, _mat_building_roof, root)


func _build_zone_n1_dam_details() -> void:
	# Zone N1: Empangan & Tasik Barat Laut (X: -3520..-2500, Z: -1520..-500)
	var root: Node3D = _zone_n1_dam_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62005

	var rock_tex: ImageTexture = _make_speckled_texture(Color(0.25, 0.27, 0.30), 0.06, 0, 1.0, 625)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_texture = rock_tex
	rock_mat.uv1_triplanar = true
	rock_mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
	rock_mat.roughness = 0.94

	var ridge_mat := StandardMaterial3D.new()
	ridge_mat.albedo_texture = _mat_grass.albedo_texture
	ridge_mat.albedo_color = Color(0.70, 0.84, 0.68)
	ridge_mat.uv1_triplanar = true
	ridge_mat.uv1_scale = Vector3(0.08, 0.08, 0.08)
	ridge_mat.roughness = 0.96

	# 1. Massive Concrete Dam Wall (Y = 14.0m) with Drivable Crest Road
	_add_solid_box(Vector3(520.0, 14.0, 18.0), Vector3(-2940.0, 7.0, -1115.0), Vector3.ZERO, _mat_concrete, false, root)
	_add_visual_slab(Vector3(520.0, 0.08, 13.0), Vector3(-2940.0, 14.04, -1115.0), _mat_asphalt, root)
	_add_solid_box(Vector3(520.0, 1.3, 1.2), Vector3(-2940.0, 14.65, -1123.5), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(520.0, 1.3, 1.2), Vector3(-2940.0, 14.65, -1106.5), Vector3.ZERO, _mat_guardrail, false, root)

	# 2 Smooth Drivable Approach Ramps onto Dam Crest
	_add_ramp_between(Vector3(-3360.0, 0.02, -1115.0), Vector3(-3200.0, 14.0, -1115.0), 14.0, _mat_asphalt, root)
	_add_ramp_between(Vector3(-2680.0, 14.0, -1115.0), Vector3(-2520.0, 0.02, -1115.0), 14.0, _mat_asphalt, root)

	# 2. Elevated Reservoir Lake behind Dam (Y = 12.1m) + Downstream Basin
	_add_solid_box(Vector3(520.0, 11.6, 226.0), Vector3(-2940.0, 5.8, -1238.0), Vector3.ZERO, rock_mat, false, root)
	var lake_mi := MeshInstance3D.new()
	var lake_plane := PlaneMesh.new()
	lake_plane.size = Vector2(512.0, 218.0)
	lake_mi.mesh = lake_plane
	lake_mi.position = Vector3(-2940.0, 12.1, -1238.0)
	lake_mi.material_override = _mat_water
	lake_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lake_mi)

	var basin_mi := MeshInstance3D.new()
	var basin_plane := PlaneMesh.new()
	basin_plane.size = Vector2(360.0, 68.0)
	basin_mi.mesh = basin_plane
	basin_mi.position = Vector3(-2940.0, 0.08, -1055.0)
	basin_mi.material_override = _mat_water
	basin_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(basin_mi)

	# 3. Solid Mountain Hills flanking the Dam & Lake
	_spawn_terraced_hill(Vector2(-3250.0, -1275.0), 54.0, 44.0, rock_mat, ridge_mat, root)
	_spawn_terraced_hill(Vector2(-2630.0, -1275.0), 54.0, 44.0, rock_mat, ridge_mat, root)
	_spawn_terraced_hill(Vector2(-3060.0, -1355.0), 42.0, 36.0, rock_mat, ridge_mat, root)
	_spawn_terraced_hill(Vector2(-2820.0, -1355.0), 42.0, 36.0, rock_mat, ridge_mat, root)

	# 4. Hydroelectric Powerhouse & Dam Crest Lights
	var ph_xforms: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(74.0, 11.0, 26.0)), Vector3(-2940.0, 5.5, -1090.0)),
		Transform3D(Basis().scaled(Vector3(46.0, 9.0, 22.0)), Vector3(-3120.0, 4.5, -760.0))
	]
	var ph_cols: Array[Color] = [Color(0.56, 0.60, 0.64), Color(0.46, 0.50, 0.56)]
	_add_collider_only(Vector3(74.0, 11.0, 26.0), Vector3(-2940.0, 5.5, -1090.0), root)
	_add_collider_only(Vector3(46.0, 9.0, 22.0), Vector3(-3120.0, 4.5, -760.0), root)

	var dam_poles: Array[Transform3D] = []
	var dam_bulbs: Array[Transform3D] = []
	for lx_i in range(-3180, -2699, 60):
		var lxf: float = float(lx_i)
		dam_poles.append(Transform3D(Basis().scaled(Vector3(0.24, 5.2, 0.24)), Vector3(lxf, 16.6, -1107.5)))
		dam_bulbs.append(Transform3D(Basis().scaled(Vector3(0.45, 0.24, 1.15)), Vector3(lxf, 19.2, -1108.1)))

	# Scenic Lakeside Forest in South half of N1
	var dam_trees: Array[Vector3] = []
	for t_i in range(42):
		var tx: float = rng.randf_range(-3340.0, -2510.0)
		var tz: float = rng.randf_range(-880.0, -510.0)
		if absf(tx + 3120.0) < 38.0 and absf(tz + 760.0) < 26.0:
			continue
		dam_trees.append(Vector3(tx, 0.0, tz))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.30, 0.21, 0.13)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.10, 0.32, 0.16)
	_spawn_tree_batch(dam_trees, root, rng, trunk_mat, crown_mat)

	_build_multimesh_unit_boxes(ph_xforms, ph_cols, _mat_building_podium, root)
	_build_multimesh_unit_boxes_plain(dam_poles, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(dam_bulbs, _mat_lamp_bulb, root)

# ==============================================================================
# PATCH 6.21 — FASA 3 PENGISIAN 3D KELOMPOK TIMUR (N5, N6, N7, N8, S7 & S8) + MUKA BUMI
# ==============================================================================
func _build_zone_n5_estate_details() -> void:
	# Zone N5: Ladang & Hutan Simpan (X: +500..+1500, Z: -1520..-500)
	var root: Node3D = _zone_n5_estate_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62105

	var tree_pts: Array[Vector3] = []
	for px in range(545, 1445, 42):
		if px >= 935 and px <= 1045:
			continue
		for pz in range(-1365, -1025, 44):
			tree_pts.append(Vector3(float(px) + rng.randf_range(-4.0, 4.0), 0.0, float(pz) + rng.randf_range(-4.0, 4.0)))

	for px in range(545, 1445, 44):
		if px >= 880 and px <= 1120:
			continue
		for pz in range(-885, -515, 46):
			tree_pts.append(Vector3(float(px) + rng.randf_range(-5.0, 5.0), 0.0, float(pz) + rng.randf_range(-5.0, 5.0)))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.22, 0.14)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.10, 0.35, 0.15)
	_spawn_tree_batch(tree_pts, root, rng, trunk_mat, crown_mat)

	var dirt_tex: ImageTexture = _make_speckled_texture(Color(0.42, 0.34, 0.24), 0.07, 0, 1.0, 6211)
	var dirt_mat := StandardMaterial3D.new()
	dirt_mat.albedo_texture = dirt_tex
	dirt_mat.uv1_triplanar = true
	dirt_mat.uv1_scale = Vector3(0.08, 0.08, 0.08)
	dirt_mat.roughness = 0.96
	_add_visual_slab(Vector3(190.0, 0.06, 270.0), Vector3(1000.0, 0.02, -715.0), dirt_mat, root)

	var barn_xforms: Array[Transform3D] = []
	var barn_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var silo_xforms: Array[Transform3D] = []
	var silo_cols: Array[Color] = []
	var poles: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []

	var barn_spots: Array[Dictionary] = [
		{"pos": Vector3(955.0, 0.0, -790.0), "dim": Vector3(38.0, 8.5, 22.0), "col": Color(0.56, 0.34, 0.20)},
		{"pos": Vector3(1045.0, 0.0, -700.0), "dim": Vector3(34.0, 7.8, 20.0), "col": Color(0.52, 0.36, 0.22)},
		{"pos": Vector3(960.0, 0.0, -615.0), "dim": Vector3(42.0, 8.2, 22.0), "col": Color(0.48, 0.32, 0.18)}
	]
	for bd: Dictionary in barn_spots:
		var bp: Vector3 = bd["pos"]
		var bdim: Vector3 = bd["dim"]
		var bcol: Color = bd["col"]
		barn_xforms.append(Transform3D(Basis().scaled(bdim), Vector3(bp.x, bdim.y * 0.5, bp.z)))
		barn_cols.append(bcol)
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(bdim.x + 2.2, 1.1, bdim.z + 2.2)), Vector3(bp.x, bdim.y + 0.55, bp.z)))
		roof_cols.append(Color(0.32, 0.36, 0.40))
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(bdim.x * 0.78, 1.6, bdim.z * 0.62)), Vector3(bp.x, bdim.y + 1.85, bp.z)))
		roof_cols.append(Color(0.26, 0.30, 0.34))
		_add_collider_only(bdim, Vector3(bp.x, bdim.y * 0.5, bp.z), root)

	var silo_pts: Array[Vector2] = [Vector2(1055.0, -790.0), Vector2(1055.0, -768.0)]
	for sp: Vector2 in silo_pts:
		silo_xforms.append(Transform3D(Basis().scaled(Vector3(10.5, 16.0, 10.5)), Vector3(sp.x, 8.0, sp.y)))
		silo_cols.append(Color(0.74, 0.78, 0.82))
		_add_solid_cylinder_collider(5.3, 16.0, Vector3(sp.x, 8.0, sp.y), root)

	for lx_i in range(620, 1381, 120):
		var lxf: float = float(lx_i)
		poles.append(Transform3D(Basis().scaled(Vector3(0.22, 6.2, 0.22)), Vector3(lxf, 3.1, -949.0)))
		bulbs.append(Transform3D(Basis().scaled(Vector3(0.45, 0.22, 1.2)), Vector3(lxf, 6.15, -949.6)))

	_build_multimesh_unit_boxes(barn_xforms, barn_cols, _mat_building_podium, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_cylinders(silo_xforms, silo_cols, _mat_building_roof, root, 12)
	_build_multimesh_unit_boxes_plain(poles, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(bulbs, _mat_lamp_bulb, root)


func _build_zone_n6_valley_river_details() -> void:
	# Zone N6: Lembah Desa & Sungai (X: +1500..+2500, Z: -1520..-500)
	# Scenic river with drivable arched bridge (Y=6.5m), valley pond, foothills & village houses
	var root: Node3D = _zone_n6_valley_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62106

	var rock_tex: ImageTexture = _make_speckled_texture(Color(0.28, 0.30, 0.28), 0.06, 0, 1.0, 6212)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_texture = rock_tex
	rock_mat.uv1_triplanar = true
	rock_mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
	rock_mat.roughness = 0.94

	var grass_cap := StandardMaterial3D.new()
	grass_cap.albedo_texture = _mat_grass.albedo_texture
	grass_cap.albedo_color = Color(0.72, 0.88, 0.70)
	grass_cap.uv1_triplanar = true
	grass_cap.uv1_scale = Vector3(0.08, 0.08, 0.08)
	grass_cap.roughness = 0.96

	var river_mi := MeshInstance3D.new()
	var river_plane := PlaneMesh.new()
	river_plane.size = Vector2(78.0, 380.0)
	river_mi.mesh = river_plane
	river_mi.position = Vector3(1960.0, 0.08, -1195.0)
	river_mi.material_override = _mat_water
	river_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(river_mi)

	_add_visual_slab(Vector3(14.0, 0.05, 380.0), Vector3(1914.0, 0.03, -1195.0), _mat_sand, root)
	_add_visual_slab(Vector3(14.0, 0.05, 380.0), Vector3(2006.0, 0.03, -1195.0), _mat_sand, root)

	# Drivable Arched Valley Bridge crossing River at Z = -1185 (Peak deck Y = 6.5m)
	_add_ramp_between(Vector3(1815.0, 0.02, -1185.0), Vector3(1910.0, 6.5, -1185.0), 14.0, _mat_asphalt, root)
	_add_solid_box(Vector3(102.0, 1.4, 14.0), Vector3(1960.0, 5.8, -1185.0), Vector3.ZERO, _mat_asphalt, false, root)
	_add_ramp_between(Vector3(2010.0, 6.5, -1185.0), Vector3(2105.0, 0.02, -1185.0), 14.0, _mat_asphalt, root)
	_add_solid_box(Vector3(102.0, 1.3, 1.0), Vector3(1960.0, 7.15, -1191.6), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(102.0, 1.3, 1.0), Vector3(1960.0, 7.15, -1178.4), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(4.5, 5.8, 12.0), Vector3(1922.0, 2.9, -1185.0), Vector3.ZERO, _mat_concrete, false, root)
	_add_solid_box(Vector3(4.5, 5.8, 12.0), Vector3(1998.0, 2.9, -1185.0), Vector3.ZERO, _mat_concrete, false, root)

	var pond_mi := MeshInstance3D.new()
	var pond_plane := PlaneMesh.new()
	pond_plane.size = Vector2(130.0, 96.0)
	pond_mi.mesh = pond_plane
	pond_mi.position = Vector3(2220.0, 0.08, -660.0)
	pond_mi.material_override = _mat_water
	pond_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pond_mi)

	_spawn_terraced_hill(Vector2(1660.0, -1310.0), 48.0, 28.0, rock_mat, grass_cap, root)
	_spawn_terraced_hill(Vector2(2260.0, -1310.0), 48.0, 30.0, rock_mat, grass_cap, root)
	_spawn_terraced_hill(Vector2(1675.0, -630.0), 42.0, 24.0, rock_mat, grass_cap, root)

	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var poles: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	var tree_pts: Array[Vector3] = []

	var house_pts: Array[Vector2] = [
		Vector2(1690.0, -1110.0), Vector2(1755.0, -1070.0), Vector2(2185.0, -1110.0), Vector2(2255.0, -1065.0),
		Vector2(1680.0, -810.0),  Vector2(1760.0, -740.0),  Vector2(2095.0, -760.0),  Vector2(2165.0, -830.0),
		Vector2(1845.0, -610.0),  Vector2(1980.0, -585.0)
	]
	for idx in range(house_pts.size()):
		var hp: Vector2 = house_pts[idx]
		var hw: float = rng.randf_range(11.0, 15.0)
		var hd: float = rng.randf_range(9.5, 13.0)
		var hh: float = rng.randf_range(4.4, 6.4)
		wall_xforms.append(Transform3D(Basis().scaled(Vector3(hw, hh, hd)), Vector3(hp.x, hh * 0.5, hp.y)))
		wall_cols.append(Color(0.86, 0.80, 0.68) if (idx % 2 == 0) else Color(0.78, 0.84, 0.76))
		var rcol := Color(0.60, 0.25, 0.16) if (idx % 2 == 0) else Color(0.18, 0.44, 0.30)
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(hw + 1.8, 0.9, hd + 1.8)), Vector3(hp.x, hh + 0.45, hp.y)))
		roof_cols.append(rcol)
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(hw * 0.72, 1.3, hd * 0.72)), Vector3(hp.x, hh + 1.45, hp.y)))
		roof_cols.append(rcol.darkened(0.14))
		_add_collider_only(Vector3(hw, hh, hd), Vector3(hp.x, hh * 0.5, hp.y), root)

	var bl_xs: Array[float] = [1920.0, 1960.0, 2000.0]
	for bx: float in bl_xs:
		poles.append(Transform3D(Basis().scaled(Vector3(0.22, 4.8, 0.22)), Vector3(bx, 9.0, -1191.2)))
		bulbs.append(Transform3D(Basis().scaled(Vector3(0.45, 0.24, 1.1)), Vector3(bx, 11.4, -1190.7)))

	for t_i in range(44):
		var tx: float = rng.randf_range(1545.0, 2370.0)
		var tz: float = rng.randf_range(-1360.0, -525.0)
		if absf(tz + 960.0) < 36.0:
			continue
		if absf(tx - 1960.0) < 62.0 and tz < -980.0:
			continue
		if absf(tz + 1185.0) < 28.0 and tx >= 1790.0 and tx <= 2130.0:
			continue
		if absf(tx - 1960.0) < 55.0 and absf(tz + 870.0) < 48.0:
			continue
		if absf(tx - 2220.0) < 76.0 and absf(tz + 660.0) < 58.0:
			continue
		tree_pts.append(Vector3(tx, 0.0, tz))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.22, 0.14)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.11, 0.36, 0.16)
	_spawn_tree_batch(tree_pts, root, rng, trunk_mat, crown_mat)

	_build_multimesh_unit_boxes(wall_xforms, wall_cols, _mat_building_facade, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes_plain(poles, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(bulbs, _mat_lamp_bulb, root)


func _build_zone_n7_foothills_details() -> void:
	# Zone N7: Kaki Bukit & Hutan Rimba (X: +2500..+3500, Z: -1520..-500)
	var root: Node3D = _zone_n7_foothills_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62107

	var rock_tex: ImageTexture = _make_speckled_texture(Color(0.24, 0.26, 0.28), 0.06, 0, 1.0, 6213)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_texture = rock_tex
	rock_mat.uv1_triplanar = true
	rock_mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
	rock_mat.roughness = 0.94

	var jungle_cap := StandardMaterial3D.new()
	jungle_cap.albedo_texture = _mat_grass.albedo_texture
	jungle_cap.albedo_color = Color(0.58, 0.78, 0.56)
	jungle_cap.uv1_triplanar = true
	jungle_cap.uv1_scale = Vector3(0.08, 0.08, 0.08)
	jungle_cap.roughness = 0.96

	var north_hills: Array[Dictionary] = [
		{"xz": Vector2(2660.0, -1210.0), "r": 58.0, "h": 42.0},
		{"xz": Vector2(2890.0, -1240.0), "r": 64.0, "h": 52.0},
		{"xz": Vector2(3120.0, -1200.0), "r": 56.0, "h": 46.0},
		{"xz": Vector2(3300.0, -1230.0), "r": 52.0, "h": 48.0}
	]
	for nh: Dictionary in north_hills:
		_spawn_terraced_hill(nh["xz"], float(nh["r"]), float(nh["h"]), rock_mat, jungle_cap, root)

	_spawn_terraced_hill(Vector2(2620.0, -680.0), 50.0, 36.0, rock_mat, jungle_cap, root)
	_spawn_terraced_hill(Vector2(3280.0, -680.0), 52.0, 38.0, rock_mat, jungle_cap, root)

	# Drivable Hillside Lookout Plateau (Y = 10.0m)
	_add_solid_box(Vector3(140.0, 10.0, 74.0), Vector3(2950.0, 5.0, -690.0), Vector3.ZERO, rock_mat, false, root)
	_add_visual_slab(Vector3(136.0, 0.10, 70.0), Vector3(2950.0, 10.05, -690.0), _mat_touge, root)
	_add_solid_box(Vector3(140.0, 1.3, 1.2), Vector3(2950.0, 10.65, -726.5), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(140.0, 1.3, 1.2), Vector3(2950.0, 10.65, -653.5), Vector3.ZERO, _mat_guardrail, false, root)
	_add_ramp_between(Vector3(2750.0, 0.02, -690.0), Vector3(2880.0, 10.0, -690.0), 13.0, _mat_touge, root)
	_add_ramp_between(Vector3(3020.0, 10.0, -690.0), Vector3(3150.0, 0.02, -690.0), 13.0, _mat_touge, root)

	var cabin_xforms: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(18.0, 5.5, 12.0)), Vector3(2950.0, 12.75, -710.0))
	]
	var cabin_cols: Array[Color] = [Color(0.54, 0.36, 0.22)]
	_add_collider_only(Vector3(18.0, 5.5, 12.0), Vector3(2950.0, 12.75, -710.0), root)
	_build_multimesh_unit_boxes(cabin_xforms, cabin_cols, _mat_building_podium, root)

	var rimba_trees: Array[Vector3] = []
	for t_i in range(68):
		var tx: float = rng.randf_range(2490.0, 3380.0)
		var tz: float = rng.randf_range(-1360.0, -510.0)
		if absf(tz + 960.0) < 34.0:
			continue
		if tz > -760.0 and tz < -620.0 and tx > 2720.0 and tx < 3180.0:
			continue
		rimba_trees.append(Vector3(tx, 0.0, tz))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.28, 0.20, 0.12)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.08, 0.28, 0.14)
	_spawn_tree_batch(rimba_trees, root, rng, trunk_mat, crown_mat)


func _build_zone_n8_touge2_details() -> void:
	# Zone N8: Puncak Timur Laut — Touge 2 (X: +3500..+4520, Z: -1520..-500)
	# Highest mountain pass climb (Y = 36.0m) with 3 hairpins, summit pavilion & flanking peaks
	var root: Node3D = _zone_n8_touge2_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62108

	var rock_tex: ImageTexture = _make_speckled_texture(Color(0.22, 0.24, 0.28), 0.06, 0, 1.0, 6214)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_texture = rock_tex
	rock_mat.uv1_triplanar = true
	rock_mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
	rock_mat.roughness = 0.94

	var alpine_cap := StandardMaterial3D.new()
	alpine_cap.albedo_texture = _mat_grass.albedo_texture
	alpine_cap.albedo_color = Color(0.66, 0.80, 0.66)
	alpine_cap.uv1_triplanar = true
	alpine_cap.uv1_scale = Vector3(0.08, 0.08, 0.08)
	alpine_cap.roughness = 0.96

	# Segment 1: Entry -> Hairpin 1 Plateau (Y = 12.0m)
	_add_ramp_between(Vector3(3575.0, 0.02, -1055.0), Vector3(3758.0, 12.0, -1055.0), 13.5, _mat_touge, root)
	_add_solid_box(Vector3(46.0, 12.0, 46.0), Vector3(3780.0, 6.0, -1055.0), Vector3.ZERO, _mat_touge, false, root)
	_add_solid_box(Vector3(1.2, 1.4, 46.0), Vector3(3802.5, 12.7, -1055.0), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(46.0, 1.4, 1.2), Vector3(3780.0, 12.7, -1032.5), Vector3.ZERO, _mat_guardrail, false, root)

	# Segment 2: Hairpin 1 -> Hairpin 2 Plateau (Y = 24.0m)
	_add_ramp_between(Vector3(3780.0, 12.0, -1077.0), Vector3(3780.0, 24.0, -1268.0), 13.5, _mat_touge, root)
	_add_solid_box(Vector3(48.0, 24.0, 48.0), Vector3(3780.0, 12.0, -1290.0), Vector3.ZERO, _mat_touge, false, root)
	_add_solid_box(Vector3(1.2, 1.4, 48.0), Vector3(3756.5, 24.7, -1290.0), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(48.0, 1.4, 1.2), Vector3(3780.0, 24.7, -1313.5), Vector3.ZERO, _mat_guardrail, false, root)

	# Segment 3: Hairpin 2 -> GRAND SUMMIT PLATEAU (Y = 36.0m)
	_add_ramp_between(Vector3(3803.0, 24.0, -1290.0), Vector3(4083.0, 36.0, -1290.0), 14.0, _mat_touge, root)
	_add_solid_box(Vector3(76.0, 36.0, 56.0), Vector3(4120.0, 18.0, -1290.0), Vector3.ZERO, _mat_touge, false, root)
	_add_visual_slab(Vector3(72.0, 0.10, 52.0), Vector3(4120.0, 36.06, -1290.0), _mat_concrete, root)
	_add_solid_box(Vector3(76.0, 1.4, 1.2), Vector3(4120.0, 36.7, -1317.5), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(1.2, 1.4, 56.0), Vector3(4157.5, 36.7, -1290.0), Vector3.ZERO, _mat_guardrail, false, root)

	# Segment 4: Summit -> East Descent Hairpin 3 Plateau (Y = 18.0m)
	_add_ramp_between(Vector3(4145.0, 36.0, -1264.0), Vector3(4240.0, 18.0, -1182.0), 13.5, _mat_touge, root)
	_add_solid_box(Vector3(46.0, 18.0, 46.0), Vector3(4255.0, 9.0, -1165.0), Vector3.ZERO, _mat_touge, false, root)
	_add_solid_box(Vector3(1.2, 1.4, 46.0), Vector3(4277.5, 18.7, -1165.0), Vector3.ZERO, _mat_guardrail, false, root)

	# Segment 5: Hairpin 3 -> Smooth Exit down to flat ground
	_add_ramp_between(Vector3(4255.0, 18.0, -1142.0), Vector3(4255.0, 0.02, -1005.0), 13.5, _mat_touge, root)

	# Summit Observation Pavilion & Red Beacon
	var pav_xforms: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(16.0, 0.9, 12.0)), Vector3(4134.0, 41.2, -1302.0)),
		Transform3D(Basis().scaled(Vector3(0.55, 10.0, 0.55)), Vector3(4134.0, 46.2, -1302.0))
	]
	var pav_cols: Array[Color] = [Color(0.86, 0.44, 0.14), Color(0.70, 0.74, 0.78)]
	var pav_poles: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(0.45, 5.0, 0.45)), Vector3(4127.0, 38.5, -1297.0)),
		Transform3D(Basis().scaled(Vector3(0.45, 5.0, 0.45)), Vector3(4141.0, 38.5, -1297.0)),
		Transform3D(Basis().scaled(Vector3(0.45, 5.0, 0.45)), Vector3(4127.0, 38.5, -1307.0)),
		Transform3D(Basis().scaled(Vector3(0.45, 5.0, 0.45)), Vector3(4141.0, 38.5, -1307.0))
	]
	var beacon_xforms: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(1.2, 1.2, 1.2)), Vector3(4134.0, 51.6, -1302.0))
	]
	var beacon_cols: Array[Color] = [Color(1.0, 0.22, 0.16)]
	var summit_lights: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(1.2, 0.35, 1.2)), Vector3(4095.0, 37.8, -1314.0)),
		Transform3D(Basis().scaled(Vector3(1.2, 0.35, 1.2)), Vector3(4120.0, 37.8, -1314.0)),
		Transform3D(Basis().scaled(Vector3(1.2, 0.35, 1.2)), Vector3(4145.0, 37.8, -1314.0))
	]

	_spawn_terraced_hill(Vector2(3630.0, -1260.0), 54.0, 56.0, rock_mat, alpine_cap, root)
	_spawn_terraced_hill(Vector2(3960.0, -1165.0), 58.0, 62.0, rock_mat, alpine_cap, root)
	_spawn_terraced_hill(Vector2(4335.0, -1315.0), 46.0, 52.0, rock_mat, alpine_cap, root)
	_spawn_terraced_hill(Vector2(3640.0, -680.0), 54.0, 40.0, rock_mat, alpine_cap, root)
	_spawn_terraced_hill(Vector2(4220.0, -680.0), 56.0, 44.0, rock_mat, alpine_cap, root)

	var mtn_trees: Array[Vector3] = []
	for t_i in range(46):
		var tx: float = rng.randf_range(3490.0, 4340.0)
		var tz: float = rng.randf_range(-890.0, -505.0)
		if absf(tx - 3920.0) < 60.0 and absf(tz + 870.0) < 50.0:
			continue
		if Vector2(tx - 3640.0, tz + 680.0).length() < 62.0:
			continue
		if Vector2(tx - 4220.0, tz + 680.0).length() < 64.0:
			continue
		mtn_trees.append(Vector3(tx, 0.0, tz))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.28, 0.20, 0.13)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.09, 0.30, 0.16)
	_spawn_tree_batch(mtn_trees, root, rng, trunk_mat, crown_mat)

	_build_multimesh_unit_boxes(pav_xforms, pav_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes_plain(pav_poles, _mat_guardrail, root)
	_build_multimesh_unit_boxes(beacon_xforms, beacon_cols, _mat_beacon_red, root)
	_build_multimesh_unit_boxes_plain(summit_lights, _mat_lamp_bulb, root)


func _build_zone_s7_resort_details() -> void:
	# Zone S7: Pekan Pantai & Resort (X: +2500..+3500, Z: -500..+520)
	var root: Node3D = _zone_s7_resort_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62109

	var hotel_xforms: Array[Transform3D] = []
	var hotel_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var glass_xforms: Array[Transform3D] = []
	var glass_cols: Array[Color] = []
	var awning_xforms: Array[Transform3D] = []
	var awning_cols: Array[Color] = []
	var poles: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	var tree_pts: Array[Vector3] = []

	var resort_xs: Array[float] = [2610.0, 2810.0, 3030.0, 3230.0]
	var resort_tints: Array[Color] = [
		Color(0.92, 0.90, 0.86),
		Color(0.86, 0.92, 0.94),
		Color(0.94, 0.88, 0.80),
		Color(0.88, 0.90, 0.94)
	]
	for idx in range(resort_xs.size()):
		var rx: float = resort_xs[idx]
		var r_dim := Vector3(72.0, 22.0 if (idx % 2 == 0) else 17.0, 36.0)
		var r_pos := Vector3(rx, r_dim.y * 0.5, 245.0)
		hotel_xforms.append(Transform3D(Basis().scaled(r_dim), r_pos))
		hotel_cols.append(resort_tints[idx])
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(r_dim.x + 2.0, 1.2, r_dim.z + 2.0)), Vector3(rx, r_dim.y + 0.6, 245.0)))
		roof_cols.append(Color(0.20, 0.44, 0.56))
		glass_xforms.append(Transform3D(Basis().scaled(Vector3(44.0, 5.2, 0.6)), Vector3(rx, 2.8, 263.4)))
		glass_cols.append(Color(0.54, 0.92, 1.0))
		_add_collider_only(r_dim, r_pos, root)

		_add_visual_slab(Vector3(44.0, 0.08, 24.0), Vector3(rx, 0.03, 310.0), _mat_sidewalk, root)
		var pool_mi := MeshInstance3D.new()
		var pool_plane := PlaneMesh.new()
		pool_plane.size = Vector2(36.0, 16.0)
		pool_mi.mesh = pool_plane
		pool_mi.position = Vector3(rx, 0.10, 310.0)
		pool_mi.material_override = _mat_water
		pool_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pool_mi)

	var cabana_cols: Array[Color] = [
		Color(0.96, 0.44, 0.18),
		Color(0.14, 0.78, 0.86),
		Color(0.96, 0.80, 0.18),
		Color(0.22, 0.80, 0.52)
	]
	var cab_idx: int = 0
	for cx in range(2540, 3341, 64):
		var cxf: float = float(cx)
		poles.append(Transform3D(Basis().scaled(Vector3(0.28, 3.6, 0.28)), Vector3(cxf, 1.8, 365.0)))
		awning_xforms.append(Transform3D(Basis().scaled(Vector3(5.8, 0.45, 5.8)), Vector3(cxf, 3.7, 365.0)))
		awning_cols.append(cabana_cols[cab_idx % cabana_cols.size()])
		cab_idx += 1

	_add_visual_slab(Vector3(780.0, 0.06, 260.0), Vector3(2920.0, 0.02, -210.0), _mat_sidewalk, root)
	var chalet_xs: Array[float] = [2590.0, 2720.0, 2850.0, 2980.0, 3110.0, 3240.0]
	var chalet_zs: Array[float] = [-290.0, -140.0]
	for cx_i in range(chalet_xs.size()):
		var cx: float = chalet_xs[cx_i]
		for cz: float in chalet_zs:
			var cw: float = 34.0
			var cd: float = 22.0
			var ch: float = 7.5 if cz < -200.0 else 6.2
			hotel_xforms.append(Transform3D(Basis().scaled(Vector3(cw, ch, cd)), Vector3(cx, ch * 0.5, cz)))
			hotel_cols.append(Color(0.90, 0.86, 0.78))
			roof_xforms.append(Transform3D(Basis().scaled(Vector3(cw + 2.0, 1.0, cd + 2.0)), Vector3(cx, ch + 0.5, cz)))
			roof_cols.append(Color(0.76, 0.34, 0.18))
			awning_xforms.append(Transform3D(Basis().scaled(Vector3(cw * 0.80, 0.65, 3.2)), Vector3(cx, 3.3, cz + cd * 0.5 + 1.4)))
			awning_cols.append(cabana_cols[cx_i % cabana_cols.size()])
			_add_collider_only(Vector3(cw, ch, cd), Vector3(cx, ch * 0.5, cz), root)

	for lx_i in range(2520, 3361, 84):
		var lxf: float = float(lx_i)
		poles.append(Transform3D(Basis().scaled(Vector3(0.24, 6.8, 0.24)), Vector3(lxf, 3.4, 12.0)))
		bulbs.append(Transform3D(Basis().scaled(Vector3(0.50, 0.24, 1.25)), Vector3(lxf, 6.75, 11.4)))
		tree_pts.append(Vector3(lxf, 0.0, 386.0))
		tree_pts.append(Vector3(lxf, 0.0, -370.0))

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.25, 0.15)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.14, 0.42, 0.18)
	_spawn_tree_batch(tree_pts, root, rng, trunk_mat, crown_mat)

	_build_multimesh_unit_boxes(hotel_xforms, hotel_cols, _mat_building_facade, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(glass_xforms, glass_cols, _mat_shop_glass, root)
	_build_multimesh_unit_boxes(awning_xforms, awning_cols, _mat_shop_awning, root)
	_build_multimesh_unit_boxes_plain(poles, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(bulbs, _mat_lamp_bulb, root)


func _build_zone_s8_drift_park_details() -> void:
	# Zone S8: Tanjung Timur & Litar Drift (X: +3500..+4520, Z: -500..+520)
	var root: Node3D = _zone_s8_drift_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62110

	_add_visual_slab(Vector3(740.0, 0.06, 295.0), Vector3(3940.0, 0.02, -212.0), _mat_asphalt, root)

	var curb_xforms: Array[Transform3D] = []
	var curb_cols: Array[Color] = []
	_add_solid_box(Vector3(380.0, 0.55, 76.0), Vector3(3940.0, 0.275, -212.0), Vector3.ZERO, _mat_grass, false, root)
	var c_idx: int = 0
	for cx in range(3755, 4126, 20):
		var col_c := Color(0.90, 0.16, 0.16) if (c_idx % 2 == 0) else Color(0.94, 0.94, 0.96)
		curb_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 0.35, 3.0)), Vector3(float(cx), 0.18, -251.5)))
		curb_cols.append(col_c)
		curb_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 0.35, 3.0)), Vector3(float(cx), 0.18, -172.5)))
		curb_cols.append(col_c)
		c_idx += 1

	_add_solid_box(Vector3(640.0, 1.2, 1.4), Vector3(3940.0, 0.6, -360.0), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(240.0, 1.2, 1.4), Vector3(3720.0, 0.6, -64.0), Vector3.ZERO, _mat_guardrail, false, root)
	_add_solid_box(Vector3(240.0, 1.2, 1.4), Vector3(4160.0, 0.6, -64.0), Vector3.ZERO, _mat_guardrail, false, root)

	var stand_xforms: Array[Transform3D] = []
	var stand_cols: Array[Color] = []
	var canopy_xforms: Array[Transform3D] = []
	var canopy_cols: Array[Color] = []
	var light_poles: Array[Transform3D] = []
	var light_bulbs: Array[Transform3D] = []

	var stand_xs: Array[float] = [3760.0, 4120.0]
	for sx: float in stand_xs:
		stand_xforms.append(Transform3D(Basis().scaled(Vector3(110.0, 9.5, 22.0)), Vector3(sx, 4.75, -382.0)))
		stand_cols.append(Color(0.28, 0.32, 0.38))
		canopy_xforms.append(Transform3D(Basis().scaled(Vector3(114.0, 1.1, 26.0)), Vector3(sx, 11.4, -380.0)))
		canopy_cols.append(Color(0.94, 0.42, 0.12))
		_add_collider_only(Vector3(110.0, 9.5, 22.0), Vector3(sx, 4.75, -382.0), root)

	stand_xforms.append(Transform3D(Basis().scaled(Vector3(96.0, 7.2, 18.0)), Vector3(3940.0, 3.6, -382.0)))
	stand_cols.append(Color(0.84, 0.86, 0.90))
	_add_collider_only(Vector3(96.0, 7.2, 18.0), Vector3(3940.0, 3.6, -382.0), root)

	var mast_pts: Array[Vector2] = [
		Vector2(3600.0, -350.0), Vector2(3940.0, -350.0), Vector2(4280.0, -350.0),
		Vector2(3600.0, -76.0),  Vector2(4280.0, -76.0),
		Vector2(3680.0, 340.0),  Vector2(4200.0, 340.0)
	]
	for mp: Vector2 in mast_pts:
		light_poles.append(Transform3D(Basis().scaled(Vector3(0.45, 14.5, 0.45)), Vector3(mp.x, 7.25, mp.y)))
		light_bulbs.append(Transform3D(Basis().scaled(Vector3(2.4, 0.55, 1.1)), Vector3(mp.x, 14.6, mp.y)))

	# South Half: Gymkhana Concrete Pad, Drift Figure-8 Donuts & 2 Stunt Ramps
	_add_visual_slab(Vector3(680.0, 0.06, 250.0), Vector3(3940.0, 0.02, 220.0), _mat_concrete, root)
	_add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(3760.0, 0.96, 220.0), Vector3(14.0, -90.0, 0.0), _mat_ramp, false, root)
	_add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(4140.0, 0.96, 220.0), Vector3(14.0, 90.0, 0.0), _mat_ramp, false, root)

	var donut_xs: Array[float] = [3875.0, 4025.0]
	for dx: float in donut_xs:
		_add_solid_box(Vector3(6.0, 0.85, 6.0), Vector3(dx, 0.425, 220.0), Vector3.ZERO, _mat_stripe_yellow, false, root)

	var cape_trees: Array[Vector3] = []
	for tz in range(-320, 341, 48):
		cape_trees.append(Vector3(4360.0, 0.0, float(tz)))
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.22, 0.14)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.12, 0.36, 0.16)
	_spawn_tree_batch(cape_trees, root, rng, trunk_mat, crown_mat)

	_build_multimesh_unit_boxes(curb_xforms, curb_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(stand_xforms, stand_cols, _mat_building_podium, root)
	_build_multimesh_unit_boxes(canopy_xforms, canopy_cols, _mat_shop_awning, root)
	_build_multimesh_unit_boxes_plain(light_poles, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(light_bulbs, _mat_lamp_bulb, root)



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


func _build_multimesh_unit_boxes_plain(xforms: Array[Transform3D], mat: StandardMaterial3D, parent_node: Node3D) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	mm.mesh = unit_box
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])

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
	var podium_xforms: Array[Transform3D] = []
	var podium_cols: Array[Color] = []
	var crown_xforms: Array[Transform3D] = []
	var crown_cols: Array[Color] = []
	var awning_xforms: Array[Transform3D] = []
	var awning_cols: Array[Color] = []

	# Medium+ tier (Quality >= 1): HVAC/tanks, antenna spires, red beacons, floor ledges & lit shopfront glass
	var roof_prop_xforms: Array[Transform3D] = []
	var roof_prop_cols: Array[Color] = []
	var beacon_xforms: Array[Transform3D] = []
	var beacon_cols: Array[Color] = []
	var shop_glass_xforms: Array[Transform3D] = []
	var shop_glass_cols: Array[Color] = []

	# High tier (Quality == 2): facade fins, rooftop billboards, neon roof-edge accents & helipads
	var fin_xforms: Array[Transform3D] = []
	var fin_cols: Array[Color] = []
	var board_xforms: Array[Transform3D] = []
	var board_cols: Array[Color] = []
	var neon_xforms: Array[Transform3D] = []
	var neon_cols: Array[Color] = []
	var helipad_xforms: Array[Transform3D] = []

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

				# Main tower shaft
				main_xforms.append(Transform3D(Basis().scaled(Vector3(bw, bh, bd)), Vector3(px, bh * 0.5, pz)))
				main_cols.append(base_col)

				# Ground-floor architectural granite podium / lobby base (4.2m tall)
				podium_xforms.append(Transform3D(
					Basis().scaled(Vector3(bw + 0.85, 4.2, bd + 0.85)),
					Vector3(px, 2.1, pz)
				))
				podium_cols.append(base_col.darkened(0.28))

				# Rooftop cornice / parapet rim
				crown_xforms.append(Transform3D(
					Basis().scaled(Vector3(bw + 0.65, 0.75, bd + 0.65)),
					Vector3(px, bh + 0.35, pz)
				))
				crown_cols.append(base_col.darkened(0.22))

				# Physics Collider
				var sb := StaticBody3D.new()
				sb.position = Vector3(px, bh * 0.5, pz)
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(bw + 0.85, bh, bd + 0.85)
				cs.shape = bs
				sb.add_child(cs)
				add_child(sb)

				# Ground-Floor Shopfront Canopy / Glowing Signboard + Illuminated Shop Glass
				var aw_col: Color = awning_palette[rng.randi() % awning_palette.size()]
				var face_x: bool = absf(gx) >= absf(gz)
				if face_x:
					var side_x: float = signf(gx)
					awning_xforms.append(Transform3D(
						Basis().scaled(Vector3(1.5, 0.82, bd * 0.76)),
						Vector3(px + side_x * (bw * 0.5 + 0.95), 3.75, pz)
					))
					awning_cols.append(aw_col)
					shop_glass_xforms.append(Transform3D(
						Basis().scaled(Vector3(0.18, 2.55, bd * 0.70)),
						Vector3(px + side_x * (bw * 0.5 + 0.48), 1.55, pz)
					))
					shop_glass_cols.append(Color(0.96, 0.88, 0.70))
				else:
					var side_z: float = signf(gz)
					awning_xforms.append(Transform3D(
						Basis().scaled(Vector3(bw * 0.76, 0.82, 1.5)),
						Vector3(px, 3.75, pz + side_z * (bd * 0.5 + 0.95))
					))
					awning_cols.append(aw_col)
					shop_glass_xforms.append(Transform3D(
						Basis().scaled(Vector3(bw * 0.70, 2.55, 0.18)),
						Vector3(px, 1.55, pz + side_z * (bd * 0.5 + 0.48))
					))
					shop_glass_cols.append(Color(0.96, 0.88, 0.70))

				# Stepped Penthouse / Mechanical Crown on mid-to-tall buildings
				var top_y: float = bh + 0.72
				if bh >= 21.0:
					var cw: float = bw * 0.66
					var cd: float = bd * 0.66
					var ch: float = clampf(bh * 0.14, 2.4, 5.2)
					crown_xforms.append(Transform3D(
						Basis().scaled(Vector3(cw, ch, cd)),
						Vector3(px, top_y + ch * 0.5, pz)
					))
					crown_cols.append(base_col.darkened(0.16))
					top_y += ch

				# Medium+ Details: Horizontal Mid-Tower Ledge, Rooftop HVAC Banks, Antenna Spire & Red Beacon
				if bh >= 22.0:
					roof_prop_xforms.append(Transform3D(
						Basis().scaled(Vector3(bw + 0.75, 0.55, bd + 0.75)),
						Vector3(px, bh * 0.55, pz)
					))
					roof_prop_cols.append(base_col.darkened(0.26))

				var tank_w: float = clampf(bw * 0.22, 2.6, 4.4)
				var tank_h: float = 2.2
				roof_prop_xforms.append(Transform3D(
					Basis().scaled(Vector3(tank_w, tank_h, tank_w)),
					Vector3(px + bw * 0.16, top_y + tank_h * 0.5, pz - bd * 0.16)
				))
				roof_prop_cols.append(Color(0.42, 0.46, 0.52))
				# Secondary AC chiller unit
				roof_prop_xforms.append(Transform3D(
					Basis().scaled(Vector3(tank_w * 0.68, 1.4, tank_w * 0.85)),
					Vector3(px - bw * 0.18, top_y + 0.7, pz + bd * 0.14)
				))
				roof_prop_cols.append(Color(0.36, 0.40, 0.46))

				if bh >= 28.0:
					var spire_h: float = 5.4 if bh >= 36.0 else 3.4
					roof_prop_xforms.append(Transform3D(
						Basis().scaled(Vector3(0.28, spire_h, 0.28)),
						Vector3(px, top_y + spire_h * 0.5, pz)
					))
					roof_prop_cols.append(Color(0.52, 0.56, 0.62))
					beacon_xforms.append(Transform3D(
						Basis().scaled(Vector3(0.75, 0.75, 0.75)),
						Vector3(px, top_y + spire_h + 0.35, pz)
					))
					beacon_cols.append(Color(1.0, 0.16, 0.14))

				# High Quality Details: Vertical Facade Fins, Neon Roof Accent, Billboards & Helipad
				if bh >= 24.0:
					var fin_col: Color = base_col.darkened(0.24)
					fin_xforms.append(Transform3D(
						Basis().scaled(Vector3(bw + 0.55, bh * 0.94, 1.1)),
						Vector3(px, bh * 0.50, pz)
					))
					fin_cols.append(fin_col)
					fin_xforms.append(Transform3D(
						Basis().scaled(Vector3(1.1, bh * 0.94, bd + 0.55)),
						Vector3(px, bh * 0.50, pz)
					))
					fin_cols.append(fin_col)

				if bh >= 30.0:
					var neon_col: Color = billboard_palette[rng.randi() % billboard_palette.size()]
					neon_xforms.append(Transform3D(
						Basis().scaled(Vector3(bw + 0.80, 0.36, bd + 0.80)),
						Vector3(px, bh + 0.74, pz)
					))
					neon_cols.append(neon_col)

				if bh >= 36.0:
					# Rooftop Helipad "H" markings on tall towers
					var hy: float = top_y + 0.08
					helipad_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 0.08, 4.4)), Vector3(px - 1.5, hy, pz)))
					helipad_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 0.08, 4.4)), Vector3(px + 1.5, hy, pz)))
					helipad_xforms.append(Transform3D(Basis().scaled(Vector3(3.4, 0.08, 0.55)), Vector3(px, hy, pz)))

				if bh >= 26.0 and rng.randf() > 0.35:
					var bb_col: Color = billboard_palette[rng.randi() % billboard_palette.size()]
					if face_x:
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

	# Build Base Layer (Always visible across Low/Med/High, culled when leaving Bandar)
	_build_multimesh_unit_boxes(main_xforms, main_cols, _mat_building_facade, _zone_city_root)
	_build_multimesh_unit_boxes(podium_xforms, podium_cols, _mat_building_podium, _zone_city_root)
	_build_multimesh_unit_boxes(crown_xforms, crown_cols, _mat_building_roof, _zone_city_root)
	_build_multimesh_unit_boxes(awning_xforms, awning_cols, _mat_shop_awning, _zone_city_root)

	# Build Medium+ Layer
	_building_detail_med_group = Node3D.new()
	_building_detail_med_group.name = "BuildingDetailsMed"
	_zone_city_root.add_child(_building_detail_med_group)
	_build_multimesh_unit_boxes(roof_prop_xforms, roof_prop_cols, _mat_building_roof, _building_detail_med_group)
	_build_multimesh_unit_boxes(beacon_xforms, beacon_cols, _mat_beacon_red, _building_detail_med_group)
	_build_multimesh_unit_boxes(shop_glass_xforms, shop_glass_cols, _mat_shop_glass, _building_detail_med_group)

	# Build High Quality Layer
	_building_detail_high_group = Node3D.new()
	_building_detail_high_group.name = "BuildingDetailsHigh"
	_zone_city_root.add_child(_building_detail_high_group)
	_build_multimesh_unit_boxes(fin_xforms, fin_cols, _mat_building_roof, _building_detail_high_group)
	_build_multimesh_unit_boxes(board_xforms, board_cols, _mat_billboard, _building_detail_high_group)
	_build_multimesh_unit_boxes(neon_xforms, neon_cols, _mat_neon_trim, _building_detail_high_group)
	_build_multimesh_unit_boxes_plain(helipad_xforms, _mat_stripe_yellow, _building_detail_high_group)


func _build_downtown_streetlamps_multimesh() -> void:
	_streetlamp_group = Node3D.new()
	_streetlamp_group.name = "DowntownStreetlamps"
	_zone_city_root.add_child(_streetlamp_group)

	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []
	var ns_coords: Array[int] = [-340, -260, -110, -56, 56, 110, 260, 340]
	var side_signs: Array[float] = [-1.0, 1.0]

	# Placed along outer sidewalk edge (X/Z = +/-10.8m) so pedestrians have clear walking space
	for z_i: int in ns_coords:
		var zf: float = float(z_i)
		for s: float in side_signs:
			var px: float = s * 10.8
			pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.24, 6.8, 0.24)), Vector3(px, 3.4, zf)))
			bulb_xforms.append(Transform3D(Basis().scaled(Vector3(1.55, 0.24, 0.42)), Vector3(px - s * 0.72, 6.75, zf)))

	for x_i: int in ns_coords:
		var xf: float = float(x_i)
		for s: float in side_signs:
			var pz: float = s * 10.8
			pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.24, 6.8, 0.24)), Vector3(xf, 3.4, pz)))
			bulb_xforms.append(Transform3D(Basis().scaled(Vector3(0.42, 0.24, 1.55)), Vector3(xf, 6.75, pz - s * 0.72)))

	_build_multimesh_unit_boxes_plain(pole_xforms, _mat_guardrail, _streetlamp_group)
	_build_multimesh_unit_boxes_plain(bulb_xforms, _mat_lamp_bulb, _streetlamp_group)


func _spawn_tree_batch(tree_positions: Array[Vector3], parent_node: Node3D, rng: RandomNumberGenerator, trunk_mat: StandardMaterial3D, crown_mat: StandardMaterial3D) -> void:
	if tree_positions.is_empty():
		return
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

	var trunk_mmi := MultiMeshInstance3D.new()
	trunk_mmi.multimesh = trunk_mm
	trunk_mmi.material_override = trunk_mat
	trunk_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(trunk_mmi)

	var crown_mmi := MultiMeshInstance3D.new()
	crown_mmi.multimesh = crown_mm
	crown_mmi.material_override = crown_mat
	crown_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(crown_mmi)


func _build_trees_and_coastal_scenery_multimesh() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.22, 0.14)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.11, 0.32, 0.16)

	var per_zone: Dictionary = {} # Node3D -> Array[Vector3]
	var all_pts: Array[Vector3] = []

	# South & Far-North 8 km coastal tree lines (every 50m)
	for x in range(-3400, 4401, 50):
		var xf: float = float(x)
		all_pts.append(Vector3(xf, 0.0, 444.0))
		all_pts.append(Vector3(xf, 0.0, -1444.0))

	# West & East 2 km coastal tree lines (every 48m)
	for z in range(-1400, 401, 48):
		var zf: float = float(z)
		all_pts.append(Vector3(-3444.0, 0.0, zf))
		all_pts.append(Vector3(4444.0, 0.0, zf))

	for p: Vector3 in all_pts:
		var zroot: Node3D = _get_zone_root_for_xz(p.x, p.z)
		if not per_zone.has(zroot):
			var fresh: Array[Vector3] = []
			per_zone[zroot] = fresh
		var arr_ref: Array[Vector3] = per_zone[zroot]
		arr_ref.append(p)

	for z_key: Variant in per_zone.keys():
		var zn: Node3D = z_key as Node3D
		var pts_arr: Array[Vector3] = per_zone[z_key]
		_spawn_tree_batch(pts_arr, zn, rng, trunk_mat, crown_mat)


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
	var min_x: float = WorldMapData.OUTER_RAIL_MIN_X
	var max_x: float = WorldMapData.OUTER_RAIL_MAX_X
	var min_z: float = WorldMapData.OUTER_RAIL_MIN_Z
	var max_z: float = WorldMapData.OUTER_RAIL_MAX_Z
	var span_x: float = max_x - min_x
	var span_z: float = max_z - min_z
	var cx: float = (min_x + max_x) * 0.5
	var cz: float = (min_z + max_z) * 0.5

	_add_solid_box(Vector3(span_x, 2.0, 1.6), Vector3(cx, 1.0, min_z), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(span_x, 2.0, 1.6), Vector3(cx, 1.0, max_z), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(1.6, 2.0, span_z), Vector3(min_x, 1.0, cz), Vector3.ZERO, _mat_guardrail)
	_add_solid_box(Vector3(1.6, 2.0, span_z), Vector3(max_x, 1.0, cz), Vector3.ZERO, _mat_guardrail)


# ==============================================================================
# PATCH 6.28a — PLAYER COASTAL SAFEHOUSE & CITY POLICE HQ (ZONE S4 SE QUADRANT)
# ==============================================================================
func _build_player_coastal_safehouse() -> void:
	# Modern 2-Story Coastal Villa + High-Clearance Covered Garage facing Coastal Highway (Z = 420)
	var root: Node3D = _zone_city_root
	var rng := RandomNumberGenerator.new()
	rng.seed = 62801

	# 1. Paved Courtyard & Wide Concrete Driveway flush with Coastal Highway (Z = 410)
	_add_visual_slab(Vector3(62.0, 0.08, 48.0), Vector3(334.0, 0.03, 366.0), _mat_sidewalk, root)
	_add_visual_slab(Vector3(24.0, 0.08, 36.0), Vector3(342.0, 0.035, 396.0), _mat_concrete, root)

	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var glass_xforms: Array[Transform3D] = []
	var glass_cols: Array[Color] = []
	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []

	# 2. Main 2-Story Coastal Villa Body (X: 308..332, Z: 342..358)
	var villa_dim := Vector3(24.0, 8.8, 16.0)
	var villa_pos := Vector3(320.0, 4.4, 350.0)
	wall_xforms.append(Transform3D(Basis().scaled(villa_dim), villa_pos))
	wall_cols.append(Color(0.94, 0.92, 0.87))
	_add_collider_only(villa_dim, villa_pos, root)

	# Modern dark-timber mid-floor accent & cantilevered ocean-view roof overhang
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(25.4, 0.65, 17.4)), Vector3(320.0, 4.55, 350.0)))
	roof_cols.append(Color(0.36, 0.24, 0.16))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(26.6, 0.90, 19.0)), Vector3(320.0, 9.25, 351.0)))
	roof_cols.append(Color(0.20, 0.24, 0.30))
	# Upper penthouse lounge room
	wall_xforms.append(Transform3D(Basis().scaled(Vector3(14.0, 3.2, 10.0)), Vector3(317.0, 11.2, 348.0)))
	wall_cols.append(Color(0.90, 0.88, 0.84))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(15.6, 0.70, 11.6)), Vector3(317.0, 13.1, 348.0)))
	roof_cols.append(Color(0.18, 0.22, 0.28))

	# Warm Glowing Ocean-View Floor-to-Ceiling Windows (South face +Z)
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 3.1, 0.28)), Vector3(320.0, 2.2, 358.15)))
	glass_cols.append(Color(1.0, 0.88, 0.58))
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 3.0, 0.28)), Vector3(320.0, 6.7, 358.15)))
	glass_cols.append(Color(1.0, 0.86, 0.54))
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(10.0, 2.2, 0.28)), Vector3(317.0, 11.2, 353.15)))
	glass_cols.append(Color(0.96, 0.88, 0.64))

	# 3. High-Clearance Open-Front Covered Garage Carport (X: 334..350, Z: 348..364, 5.1m tall)
	# Rear solid wall + East side wall + wide overhang canopy (fits Galant up to Kenworth W900!)
	var back_wall := Vector3(16.0, 5.2, 1.0)
	wall_xforms.append(Transform3D(Basis().scaled(back_wall), Vector3(342.0, 2.6, 347.5)))
	wall_cols.append(Color(0.84, 0.82, 0.78))
	_add_collider_only(back_wall, Vector3(342.0, 2.6, 347.5), root)

	var east_wall := Vector3(1.0, 5.2, 16.0)
	wall_xforms.append(Transform3D(Basis().scaled(east_wall), Vector3(350.5, 2.6, 355.5)))
	wall_cols.append(Color(0.84, 0.82, 0.78))
	_add_collider_only(east_wall, Vector3(350.5, 2.6, 355.5), root)

	roof_xforms.append(Transform3D(Basis().scaled(Vector3(18.6, 0.75, 18.0)), Vector3(342.0, 5.45, 356.0)))
	roof_cols.append(Color(0.18, 0.24, 0.32))
	# Garage accent cyan fascia bar facing South
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(16.0, 0.36, 0.25)), Vector3(342.0, 5.15, 365.1)))
	glass_cols.append(Color(0.24, 0.92, 0.98))

	# 4. Glowing Home Garage Shortcut Ring at PLAYER_GARAGE_PAD_XZ (342, 368)
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.18, 0.76, 0.98, 0.44)
	pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.24, 0.88, 1.0)
	pad_mat.emission_energy_multiplier = 1.5
	var pad_ring := MeshInstance3D.new()
	var pad_cyl := CylinderMesh.new()
	pad_cyl.top_radius = 5.4
	pad_cyl.bottom_radius = 5.4
	pad_cyl.height = 0.22
	pad_cyl.radial_segments = 20
	pad_ring.mesh = pad_cyl
	pad_ring.position = Vector3(WorldMapData.PLAYER_GARAGE_PAD_XZ.x, 0.12, WorldMapData.PLAYER_GARAGE_PAD_XZ.y)
	pad_ring.material_override = pad_mat
	pad_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pad_ring)

	# 5. Decorative Pool Deck on West Yard + Perimeter Low Wall + Warm Driveway Lamps
	var pool_mi := MeshInstance3D.new()
	var pool_plane := PlaneMesh.new()
	pool_plane.size = Vector2(14.0, 8.0)
	pool_mi.mesh = pool_plane
	pool_mi.position = Vector3(316.0, 0.11, 372.0)
	pool_mi.material_override = _mat_water
	pool_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool_mi)

	# Low perimeter walls (North & West, clear of driveway)
	_add_solid_box(Vector3(60.0, 1.4, 0.8), Vector3(334.0, 0.7, 336.0), Vector3.ZERO, _mat_concrete, false, root)
	_add_solid_box(Vector3(0.8, 1.4, 48.0), Vector3(303.0, 0.7, 360.0), Vector3.ZERO, _mat_concrete, false, root)
	_add_solid_box(Vector3(0.8, 1.4, 48.0), Vector3(365.0, 0.7, 360.0), Vector3.ZERO, _mat_concrete, false, root)

	var lamp_pts: Array[Vector2] = [
		Vector2(329.0, 384.0),
		Vector2(355.0, 384.0),
		Vector2(329.0, 404.0),
		Vector2(355.0, 404.0)
	]
	for lp: Vector2 in lamp_pts:
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.26, 4.4, 0.26)), Vector3(lp.x, 2.2, lp.y)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(0.60, 0.35, 0.60)), Vector3(lp.x, 4.5, lp.y)))

	# Coastal palm/yard trees flanking the Safehouse
	var home_trees: Array[Vector3] = [
		Vector3(307.0, 0.0, 384.0),
		Vector3(361.0, 0.0, 384.0),
		Vector3(308.0, 0.0, 340.0),
		Vector3(360.0, 0.0, 340.0)
	]
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.24, 0.14)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.12, 0.40, 0.18)
	_spawn_tree_batch(home_trees, root, rng, trunk_mat, crown_mat)

	_build_multimesh_unit_boxes(wall_xforms, wall_cols, _mat_building_podium, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(glass_xforms, glass_cols, _mat_shop_glass, root)
	_build_multimesh_unit_boxes_plain(pole_xforms, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(bulb_xforms, _mat_lamp_bulb, root)


func _build_police_station_hq() -> void:
	# City Police Headquarters (IPD Pusat Bandar) at (235, 236) facing North toward Z = 180 road
	var root: Node3D = _zone_city_root

	# 1. Concrete Police Parking Plaza flush with Z = 180 street (road edge at Z = 187)
	_add_visual_slab(Vector3(82.0, 0.08, 76.0), Vector3(235.0, 0.03, 226.0), _mat_concrete, root)

	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var glass_xforms: Array[Transform3D] = []
	var glass_cols: Array[Color] = []
	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []
	var bay_lines: Array[Transform3D] = []

	# 2. Main 2-Story IPD HQ Building (X: 208..262, Z: 232..256)
	var hq_dim := Vector3(54.0, 11.0, 24.0)
	var hq_pos := Vector3(235.0, 5.5, 244.0)
	wall_xforms.append(Transform3D(Basis().scaled(hq_dim), hq_pos))
	wall_cols.append(Color(0.90, 0.93, 0.97))
	_add_collider_only(hq_dim, hq_pos, root)

	# Navy-blue police podium stripe & roof parapet
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(55.0, 2.8, 25.0)), Vector3(235.0, 1.4, 244.0)))
	roof_cols.append(Color(0.10, 0.18, 0.36))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(55.6, 1.2, 25.6)), Vector3(235.0, 11.4, 244.0)))
	roof_cols.append(Color(0.08, 0.16, 0.34))

	# Upper Police Communications Tower & Helipad Deck
	wall_xforms.append(Transform3D(Basis().scaled(Vector3(14.0, 4.0, 12.0)), Vector3(235.0, 13.8, 246.0)))
	wall_cols.append(Color(0.84, 0.88, 0.94))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(15.2, 0.8, 13.2)), Vector3(235.0, 16.0, 246.0)))
	roof_cols.append(Color(0.10, 0.18, 0.36))
	pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.35, 8.0, 0.35)), Vector3(235.0, 20.0, 246.0)))

	# Glowing Cyan Police Reception Glass Facade (North face -Z)
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(38.0, 3.0, 0.30)), Vector3(235.0, 7.6, 231.85)))
	glass_cols.append(Color(0.38, 0.78, 1.0))
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 3.2, 0.30)), Vector3(235.0, 2.2, 231.85)))
	glass_cols.append(Color(0.48, 0.86, 1.0))

	# Entrance Canopy & Pillars (clear of respawn lane at Z = 208)
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(20.0, 0.7, 7.0)), Vector3(235.0, 4.6, 228.5)))
	roof_cols.append(Color(0.10, 0.22, 0.46))
	pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 4.6, 0.55)), Vector3(226.0, 2.3, 225.8)))
	pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 4.6, 0.55)), Vector3(244.0, 2.3, 225.8)))

	# 3. Iconic Alternating Red/Blue Police Roof Beacon Bar
	_mat_police_hq_red = StandardMaterial3D.new()
	_mat_police_hq_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_police_hq_red.albedo_color = Color(1.0, 0.14, 0.14)

	_mat_police_hq_blue = StandardMaterial3D.new()
	_mat_police_hq_blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_police_hq_blue.albedo_color = Color(0.14, 0.62, 1.0)

	var red_mi := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(11.0, 1.1, 1.2)
	red_mi.mesh = rbox
	red_mi.position = Vector3(228.5, 12.5, 231.5)
	red_mi.material_override = _mat_police_hq_red
	red_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(red_mi)

	var blue_mi := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(11.0, 1.1, 1.2)
	blue_mi.mesh = bbox
	blue_mi.position = Vector3(241.5, 12.5, 231.5)
	blue_mi.material_override = _mat_police_hq_blue
	blue_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(blue_mi)

	# 4. Guardhouse at West Entry + White Parking Bay Lines + Plaza Floodlights
	var gh_dim := Vector3(5.5, 3.6, 4.8)
	wall_xforms.append(Transform3D(Basis().scaled(gh_dim), Vector3(204.0, 1.8, 196.0)))
	wall_cols.append(Color(0.90, 0.93, 0.96))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(6.6, 0.55, 5.8)), Vector3(204.0, 3.85, 196.0)))
	roof_cols.append(Color(0.10, 0.20, 0.42))
	_add_collider_only(gh_dim, Vector3(204.0, 1.8, 196.0), root)

	var bay_xs: Array[float] = [212.0, 219.0, 226.0, 244.0, 251.0, 258.0]
	for bx: float in bay_xs:
		bay_lines.append(Transform3D(Basis().scaled(Vector3(0.24, 0.03, 7.5)), Vector3(bx, 0.08, 212.0)))

	var fl_pts: Array[Vector2] = [
		Vector2(198.0, 218.0),
		Vector2(272.0, 218.0),
		Vector2(272.0, 194.0)
	]
	for fp: Vector2 in fl_pts:
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.32, 8.5, 0.32)), Vector3(fp.x, 4.25, fp.y)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(1.5, 0.42, 0.8)), Vector3(fp.x, 8.6, fp.y)))

	_build_multimesh_unit_boxes(wall_xforms, wall_cols, _mat_building_podium, root)
	_build_multimesh_unit_boxes(roof_xforms, roof_cols, _mat_building_roof, root)
	_build_multimesh_unit_boxes(glass_xforms, glass_cols, _mat_shop_glass, root)
	_build_multimesh_unit_boxes_plain(pole_xforms, _mat_guardrail, root)
	_build_multimesh_unit_boxes_plain(bulb_xforms, _mat_lamp_bulb, root)
	_build_multimesh_unit_boxes_plain(bay_lines, _mat_stripe_white, root)
