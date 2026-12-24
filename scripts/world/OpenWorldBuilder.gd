extends Node3D

const PlayerCharacterScript = preload("res://scripts/player/PlayerCharacter.gd")
const ZonePackCore = preload("res://scripts/world/ZonePackCore.gd")
const ZonePackNorth = preload("res://scripts/world/ZonePackNorth.gd")
const ZonePackSouth = preload("res://scripts/world/ZonePackSouth.gd")
const StoryManagerScript = preload("res://scripts/story/StoryManager.gd")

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
var story_manager: Node3D = null
var player_character: CharacterBody3D = null

var _current_zone: String = ""
var _zone_check_timer: float = 0.0
var _map_marker_timer: float = 0.0
var _traffic_light_timer: float = 0.0
var _chunk_stream_timer: float = 0.0
var _water_rescue_timer: float = 0.0
var _autosave_timer: float = 0.0

# 48-Zone Lazy Chunk Streaming Registry & Time-Sliced Queues (6 Rows x 8 Cols)
var _grid_col_xs: Array[float] = []
var _grid_rows: Array[Dictionary] = []
var _chunk_defs: Dictionary = {}          # String(key) -> Dictionary
var _chunk_grid_keys: Dictionary = {}     # Vector2i(col, row) -> String(key)
var _loaded_chunks: Dictionary = {}       # String(key) -> Node3D
var _chunk_build_queue: Array[String] = []
var _chunk_unload_queue: Array[String] = []
var _repair_stations_cache: Array[Vector2] = []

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

# Shared Pre-Baked World Materials (Created ONCE at startup -> zero shader stutter during streaming)
var mat_asphalt: ShaderMaterial
var mat_touge: ShaderMaterial
var mat_concrete: StandardMaterial3D
var mat_sidewalk: StandardMaterial3D
var mat_curb: StandardMaterial3D
var mat_grass: StandardMaterial3D
var mat_sand: StandardMaterial3D
var mat_water: StandardMaterial3D
var mat_stripe_yellow: StandardMaterial3D
var mat_stripe_white: StandardMaterial3D
var mat_guardrail: StandardMaterial3D
var mat_ramp: StandardMaterial3D
var mat_obelisk: StandardMaterial3D

var mat_building_facade: StandardMaterial3D
var mat_building_podium: StandardMaterial3D
var mat_building_roof: StandardMaterial3D
var mat_shop_awning: StandardMaterial3D
var mat_shop_glass: StandardMaterial3D
var mat_beacon_red: StandardMaterial3D
var mat_billboard: StandardMaterial3D
var mat_neon_trim: StandardMaterial3D
var mat_lamp_bulb: StandardMaterial3D

var mat_tl_pole: StandardMaterial3D
var mat_tl_housing: StandardMaterial3D
var mat_tl_ns_red: StandardMaterial3D
var mat_tl_ns_yellow: StandardMaterial3D
var mat_tl_ns_green: StandardMaterial3D
var mat_tl_ew_red: StandardMaterial3D
var mat_tl_ew_yellow: StandardMaterial3D
var mat_tl_ew_green: StandardMaterial3D

var mat_police_hq_red: StandardMaterial3D
var mat_police_hq_blue: StandardMaterial3D

# Pre-Baked Biome Materials (Shared across ZonePackCore, ZonePackNorth, ZonePackSouth)
var mat_rock_dark: StandardMaterial3D
var mat_rock_warm: StandardMaterial3D
var mat_rock_quarry: StandardMaterial3D
var mat_dirt: StandardMaterial3D
var mat_ridge_grass: StandardMaterial3D
var mat_jungle_cap: StandardMaterial3D
var mat_alpine_cap: StandardMaterial3D
var mat_tree_trunk: StandardMaterial3D
var mat_tree_crown: StandardMaterial3D
var mat_tree_crown_dark: StandardMaterial3D
var mat_tree_crown_palm: StandardMaterial3D
var mat_container_painted: StandardMaterial3D
var mat_warehouse_dark: StandardMaterial3D
var mat_repair_beacon: StandardMaterial3D
var mat_repair_canopy: StandardMaterial3D
var mat_safehouse_pad: StandardMaterial3D

# Streamed S4 Detail Groups (validated via is_instance_valid when S4 unloads/reloads)
var _building_detail_med_group: Node3D = null
var _building_detail_high_group: Node3D = null
var _streetlamp_group: Node3D = null


func _ready() -> void:
	_setup_outlaw_atmosphere()
	_create_procedural_materials()
	_setup_chunk_registry()
	_build_archipelago_and_ocean()
	_build_strait_causeway_bridges()
	_build_flat_road_network()
	_build_outer_guardrails()
	_setup_weather_rain_and_audio()

	# Phase P1a: Resume from saved last location (or Coastal Safehouse on fresh slot)
	var resume_info: Dictionary = GameData.get_safe_resume_transform()
	var spawn_pos: Vector3 = resume_info["pos"] as Vector3
	var spawn_yaw: float = float(resume_info["yaw"])
	var saved_w: int = int(resume_info.get("weather", -1))
	if saved_w >= 0 and saved_w < GameConfig.WEATHER_COUNT:
		GameConfig.set_setting("weather_mode", saved_w, false)

	# Build surrounding 3x3 zone geometry FIRST so colliders exist before placing the car
	_prime_initial_chunks(spawn_pos)

	player_car.place_on_race_grid(WorldMapData.PLAYER_HOUSE_SPAWN, WorldMapData.PLAYER_HOUSE_YAW)
	player_car.set_spawn_transform(player_car.global_transform)
	if bool(resume_info.get("resumed", false)):
		var safe_spawn := Vector3(spawn_pos.x, maxf(spawn_pos.y, 0.48), spawn_pos.z)
		player_car.place_on_race_grid(safe_spawn, spawn_yaw)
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


func _exit_tree() -> void:
	_try_save_world_snapshot(true)
	if GameConfig.settings_changed.is_connected(_apply_graphics_settings):
		GameConfig.settings_changed.disconnect(_apply_graphics_settings)
	if GameData.language_changed.is_connected(_on_language_changed):
		GameData.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_new_lang: String) -> void:
	if player_car != null and hud != null:
		_current_zone = WorldMapData.get_zone_name(_get_active_player_pos())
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

	story_manager = StoryManagerScript.new()
	story_manager.name = "StoryManager"
	add_child(story_manager)
	story_manager.call("setup", player_car, wanted_system, traffic_manager, mission_manager, player_character)
	mission_manager.set_story_manager(story_manager)
	if hud.has_method("bind_story_manager"):
		hud.call("bind_story_manager", story_manager)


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
				var racer_pts: Array[Vector2] = mission_manager.get_active_racer_positions()
				if story_manager != null and story_manager.has_method("get_active_racer_positions"):
					var s_pts: Array = story_manager.call("get_active_racer_positions") as Array
					for sp_v: Variant in s_pts:
						if sp_v is Vector2:
							racer_pts.append(sp_v as Vector2)
				hud.call("update_racer_minimap", racer_pts)

	_traffic_light_timer += delta
	if _traffic_light_timer >= 0.20:
		_traffic_light_timer = 0.0
		_update_traffic_lights()

	_chunk_stream_timer += delta
	if _chunk_stream_timer >= 0.25:
		_chunk_stream_timer = 0.0
		_refresh_chunk_queues()
	_step_chunk_queues()

	_water_rescue_timer += delta
	if _water_rescue_timer >= 0.30:
		_water_rescue_timer = 0.0
		_check_water_rescue()

	_update_weather_effects(delta)
	_autosave_timer += delta
	if _autosave_timer >= 45.0:
		_autosave_timer = 0.0
		_try_save_world_snapshot(false)


func _try_save_world_snapshot(force_persist_stats: bool) -> void:
	if player_car == null:
		return
	var wanted_busy: bool = (wanted_system != null and wanted_system.wanted_level > 0)
	var mis_busy: bool = (mission_manager != null and mission_manager.active_mission_id != "")
	var story_busy: bool = (story_manager != null and story_manager.has_method("has_active_story") and bool(story_manager.call("has_active_story")))
	var car_stable: bool = (player_car.grounded_wheels >= 2) and (player_car.get_contact_count() == 0)
	if not wanted_busy and not mis_busy and not story_busy and car_stable:
		GameData.save_world_resume_state(
			player_car.global_position,
			player_car.global_rotation.y,
			GameConfig.get_weather_mode(),
			player_car.vehicle_health,
			true
		)
	elif force_persist_stats:
		GameData.set_car_health(GameData.selected_car_id, player_car.vehicle_health, false)
		GameData.save_game()


func _check_water_rescue() -> void:
	if player_car != null:
		var cp: Vector3 = player_car.global_position
		if cp.y < -1.1 or (WorldMapData.is_in_strait_water(cp) and cp.y < -0.4):
			if cp.z > 400.0 and cp.z < 960.0:
				var safe_p: Vector3 = WorldMapData.get_nearest_bridge_safe_pos(cp)
				player_car.place_on_race_grid(safe_p, 0.0 if safe_p.z < 670.0 else PI)
			else:
				player_car.recover_vehicle(false)
	if player_character != null and player_character.visible:
		var chp: Vector3 = player_character.global_position
		if chp.y < -1.2:
			if player_car != null:
				player_character.global_position = player_car.global_position + Vector3(2.4, 0.6, 0.0)
			else:
				player_character.global_position = WorldMapData.PLAYER_HOUSE_SPAWN + Vector3(0.0, 0.5, 0.0)


# ==============================================================================
# 48-ZONE LAZY CHUNK STREAMER (3x3 ACTIVE WINDOW + VELOCITY LOOK-AHEAD + QUEUE)
# ==============================================================================
func _setup_chunk_registry() -> void:
	_chunk_defs.clear()
	_chunk_grid_keys.clear()
	_loaded_chunks.clear()
	_chunk_build_queue.clear()
	_chunk_unload_queue.clear()
	_repair_stations_cache = WorldMapData.get_repair_stations()

	var grid_def: Dictionary = WorldMapData.get_zone_grid_def()
	var raw_cols: Array = grid_def.get("col_xs", [])
	_grid_col_xs.clear()
	for v in raw_cols:
		_grid_col_xs.append(float(v))

	var raw_rows: Array = grid_def.get("rows", [])
	_grid_rows.clear()
	for r_i in range(raw_rows.size()):
		var rd: Dictionary = raw_rows[r_i]
		_grid_rows.append(rd)
		var r_tag: String = str(rd["tag"])
		var min_z: float = float(rd["min_z"])
		var max_z: float = float(rd["max_z"])
		for c_i in range(_grid_col_xs.size() - 1):
			var min_x: float = _grid_col_xs[c_i]
			var max_x: float = _grid_col_xs[c_i + 1]
			var key: String = "%s%d" % [r_tag, c_i + 1]
			_chunk_defs[key] = {
				"key": key,
				"row": r_i,
				"col": c_i,
				"row_tag": r_tag,
				"col_idx": c_i + 1,
				"min_x": min_x,
				"max_x": max_x,
				"min_z": min_z,
				"max_z": max_z,
				"center": Vector2((min_x + max_x) * 0.5, (min_z + max_z) * 0.5)
			}
			_chunk_grid_keys[Vector2i(c_i, r_i)] = key


func _pos_to_grid_cell(pos: Vector3) -> Vector2i:
	var c_idx: int = 0
	for i in range(_grid_col_xs.size() - 1):
		if pos.x >= _grid_col_xs[i] and pos.x <= _grid_col_xs[i + 1]:
			c_idx = i
			break
		if pos.x > _grid_col_xs[i + 1]:
			c_idx = i + 1
	c_idx = clampi(c_idx, 0, _grid_col_xs.size() - 2)

	var r_idx: int = 3
	var best_dz: float = 999999.0
	for j in range(_grid_rows.size()):
		var rd: Dictionary = _grid_rows[j]
		var z0: float = float(rd["min_z"])
		var z1: float = float(rd["max_z"])
		if pos.z >= z0 and pos.z <= z1:
			r_idx = j
			break
		var mid_z: float = (z0 + z1) * 0.5
		var dz: float = absf(pos.z - mid_z)
		if dz < best_dz:
			best_dz = dz
			r_idx = j
	return Vector2i(c_idx, r_idx)


func _prime_initial_chunks(spawn_pos: Vector3) -> void:
	var p_cell: Vector2i = _pos_to_grid_cell(spawn_pos)
	var center_key: String = str(_chunk_grid_keys.get(p_cell, "S4"))
	_build_chunk(center_key)
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			if dr == 0 and dc == 0:
				continue
			var n_cell := Vector2i(p_cell.x + dc, p_cell.y + dr)
			if _chunk_grid_keys.has(n_cell):
				_build_chunk(str(_chunk_grid_keys[n_cell]))


func _dist_to_chunk_rect(px: float, pz: float, cd: Dictionary) -> float:
	var dx: float = 0.0
	if px < float(cd["min_x"]):
		dx = float(cd["min_x"]) - px
	elif px > float(cd["max_x"]):
		dx = px - float(cd["max_x"])
	var dz: float = 0.0
	if pz < float(cd["min_z"]):
		dz = float(cd["min_z"]) - pz
	elif pz > float(cd["max_z"]):
		dz = pz - float(cd["max_z"])
	return sqrt(dx * dx + dz * dz)


func _refresh_chunk_queues() -> void:
	if player_car == null:
		return
	var active_p: Vector3 = _get_active_player_pos()
	var p_cell: Vector2i = _pos_to_grid_cell(active_p)

	# Safety guarantee: if player teleported (busted / race start / reset), build current chunk immediately
	var cur_key: String = str(_chunk_grid_keys.get(p_cell, ""))
	if cur_key != "" and not _loaded_chunks.has(cur_key):
		_build_chunk(cur_key)

	# Velocity look-ahead (pre-streams next chunks 2.0s ahead for 500+ km/h hypercars)
	var ahead_p: Vector3 = active_p
	if player_character == null or not player_character.visible:
		var vel_xz := Vector3(player_car.linear_velocity.x, 0.0, player_car.linear_velocity.z)
		var lead_vec: Vector3 = vel_xz * 2.0
		if lead_vec.length() > 420.0:
			lead_vec = lead_vec.normalized() * 420.0
		ahead_p = active_p + lead_vec
	var a_cell: Vector2i = _pos_to_grid_cell(ahead_p)

	var desired: Dictionary = {}
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			var c_pt := Vector2i(p_cell.x + dc, p_cell.y + dr)
			if _chunk_grid_keys.has(c_pt):
				desired[str(_chunk_grid_keys[c_pt])] = true

	if a_cell != p_cell:
		for dr in range(-1, 2):
			for dc in range(-1, 2):
				var a_pt := Vector2i(a_cell.x + dc, a_cell.y + dr)
				if _chunk_grid_keys.has(a_pt):
					desired[str(_chunk_grid_keys[a_pt])] = true

	for key_v: Variant in desired.keys():
		var k: String = str(key_v)
		_chunk_unload_queue.erase(k)
		if not _loaded_chunks.has(k) and not _chunk_build_queue.has(k):
			_chunk_build_queue.append(k)

	# Sort build queue nearest to player first
	var p2 := Vector2(active_p.x, active_p.z)
	if _chunk_build_queue.size() > 1:
		_chunk_build_queue.sort_custom(func(ka: String, kb: String) -> bool:
			var ca: Vector2 = _chunk_defs[ka]["center"]
			var cb: Vector2 = _chunk_defs[kb]["center"]
			return ca.distance_squared_to(p2) < cb.distance_squared_to(p2)
		)

	# Unload hysteresis prevents border thrashing when turning around
	var unload_margin: float = 520.0 if _graphics_quality == 0 else (640.0 if _graphics_quality == 1 else 760.0)
	for loaded_v: Variant in _loaded_chunks.keys():
		var lk: String = str(loaded_v)
		if desired.has(lk):
			continue
		var cd: Dictionary = _chunk_defs[lk]
		var r_i: int = int(cd["row"])
		var c_i: int = int(cd["col"])
		var cheb_p: int = maxi(absi(c_i - p_cell.x), absi(r_i - p_cell.y))
		var cheb_a: int = maxi(absi(c_i - a_cell.x), absi(r_i - a_cell.y))
		if cheb_p >= 2 and cheb_a >= 2:
			if _dist_to_chunk_rect(active_p.x, active_p.z, cd) > unload_margin:
				_chunk_build_queue.erase(lk)
				if not _chunk_unload_queue.has(lk):
					_chunk_unload_queue.append(lk)


func _step_chunk_queues() -> void:
	# Time-sliced: max 1 chunk build OR 1 chunk unload per frame for smooth mobile FPS
	if not _chunk_build_queue.is_empty():
		var next_key: String = _chunk_build_queue.pop_front()
		if not _loaded_chunks.has(next_key):
			_build_chunk(next_key)
		return
	if not _chunk_unload_queue.is_empty():
		var dead_key: String = _chunk_unload_queue.pop_front()
		_unload_chunk(dead_key)


func _build_chunk(key: String) -> void:
	if _loaded_chunks.has(key) or not _chunk_defs.has(key):
		return
	var cd: Dictionary = _chunk_defs[key]
	var zroot := Node3D.new()
	zroot.name = "Zone_%s" % key
	add_child(zroot)
	_loaded_chunks[key] = zroot

	var r_tag: String = str(cd["row_tag"])
	var col_idx: int = int(cd["col_idx"])
	var min_x: float = float(cd["min_x"])
	var max_x: float = float(cd["max_x"])
	var min_z: float = float(cd["min_z"])
	var max_z: float = float(cd["max_z"])

	if r_tag == "N" or r_tag == "S":
		ZonePackCore.build_zone(self, key, zroot)
	elif r_tag == "H" or r_tag == "M":
		ZonePackNorth.build_zone(self, r_tag, col_idx, min_x, max_x, min_z, max_z, zroot)
	else:
		ZonePackSouth.build_zone(self, r_tag, col_idx, min_x, max_x, min_z, max_z, zroot)

	_build_chunk_repair_stations(min_x, max_x, min_z, max_z, zroot)


func _unload_chunk(key: String) -> void:
	if not _loaded_chunks.has(key):
		return
	var znode: Node3D = _loaded_chunks[key] as Node3D
	_loaded_chunks.erase(key)
	if is_instance_valid(znode):
		znode.queue_free()
	if key == "S4":
		_building_detail_med_group = null
		_building_detail_high_group = null
		_streetlamp_group = null


func register_city_detail_groups(med_group: Node3D, high_group: Node3D, lamp_group: Node3D) -> void:
	if med_group != null:
		_building_detail_med_group = med_group
		_building_detail_med_group.visible = (_graphics_quality >= 1)
	if high_group != null:
		_building_detail_high_group = high_group
		_building_detail_high_group.visible = (_graphics_quality >= 2)
	if lamp_group != null:
		_streetlamp_group = lamp_group
		_streetlamp_group.visible = (_graphics_quality >= 1)


func _build_chunk_repair_stations(min_x: float, max_x: float, min_z: float, max_z: float, root: Node3D) -> void:
	var post_offsets: Array[float] = [-6.0, 6.0]
	for st: Vector2 in _repair_stations_cache:
		if st.x < min_x or st.x >= max_x or st.y < min_z or st.y >= max_z:
			continue
		var ring := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 5.5
		cyl.bottom_radius = 5.5
		cyl.height = 0.25
		cyl.radial_segments = 16
		ring.mesh = cyl
		ring.position = Vector3(st.x, 0.14, st.y)
		ring.material_override = mat_repair_beacon
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)

		add_visual_slab(Vector3(14.0, 0.6, 8.0), Vector3(st.x, 4.8, st.y), mat_repair_canopy, root)
		for p_x: float in post_offsets:
			add_solid_box(Vector3(0.7, 4.8, 0.7), Vector3(st.x + p_x, 2.4, st.y - 3.2), Vector3.ZERO, mat_guardrail, false, root)


func _get_active_player_pos() -> Vector3:
	if player_character != null and player_character.visible:
		return player_character.global_position
	if player_car != null:
		return player_car.global_position
	return Vector3.ZERO


func _update_traffic_lights() -> void:
	if mat_tl_ns_red == null:
		return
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

	mat_tl_ns_red.albedo_color = Color(1.0, 0.14, 0.10) if ns_red else dim_r
	mat_tl_ns_yellow.albedo_color = Color(1.0, 0.82, 0.12) if ns_yellow else dim_y
	mat_tl_ns_green.albedo_color = Color(0.14, 0.98, 0.36) if ns_green else dim_g

	mat_tl_ew_red.albedo_color = Color(1.0, 0.14, 0.10) if ew_red else dim_r
	mat_tl_ew_yellow.albedo_color = Color(1.0, 0.82, 0.12) if ew_yellow else dim_y
	mat_tl_ew_green.albedo_color = Color(0.14, 0.98, 0.36) if ew_green else dim_g

	if mat_police_hq_red != null and mat_police_hq_blue != null:
		var flash_red: bool = (int(Time.get_ticks_msec() / 250) % 2) == 0
		mat_police_hq_red.albedo_color = Color(1.0, 0.14, 0.14) if flash_red else Color(0.28, 0.05, 0.06)
		mat_police_hq_blue.albedo_color = Color(0.06, 0.12, 0.30) if flash_red else Color(0.14, 0.62, 1.0)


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

	if is_instance_valid(_building_detail_med_group):
		_building_detail_med_group.visible = (_graphics_quality >= 1)
	if is_instance_valid(_building_detail_high_group):
		_building_detail_high_group.visible = (_graphics_quality >= 2)
	if is_instance_valid(_streetlamp_group):
		_streetlamp_group.visible = (_graphics_quality >= 1)

	_apply_weather_mode(new_weather)
	_refresh_chunk_queues()


# ==============================================================================
# ATMOSPHERE, WEATHER, RAIN & AUDIO
# ==============================================================================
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
			wet_level = 0.28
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
			wet_level = 0.35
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
			wet_level = 0.62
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

	if mat_obelisk != null:
		mat_obelisk.emission_energy_multiplier = obelisk_glow
	if mat_building_facade != null:
		mat_building_facade.emission_energy_multiplier = window_glow
	if mat_shop_awning != null:
		mat_shop_awning.emission_energy_multiplier = clampf(window_glow * 0.65, 0.15, 1.35)
	if mat_shop_glass != null:
		mat_shop_glass.emission_energy_multiplier = clampf(window_glow * 0.95, 0.18, 1.75)
	if mat_billboard != null:
		mat_billboard.emission_energy_multiplier = clampf(window_glow * 0.95, 0.35, 1.90)
	if mat_neon_trim != null:
		mat_neon_trim.emission_energy_multiplier = clampf(window_glow * 1.10, 0.25, 2.20)
	if mat_lamp_bulb != null:
		mat_lamp_bulb.emission_energy_multiplier = lamp_glow

	_apply_wet_surface_materials(wet_level, sky_top, sky_hor)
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


func _apply_wet_surface_materials(wet_level: float, sky_top: Color = Color(0.18, 0.23, 0.30), sky_hor: Color = Color(0.38, 0.43, 0.50)) -> void:
	var is_heavy: bool = (_weather_mode == GameConfig.WeatherMode.HUJAN_LEBAT)
	var is_light: bool = (_weather_mode == GameConfig.WeatherMode.HUJAN_RENYAI)
	var ripple_amt: float = 0.0
	if _graphics_quality >= 1:
		if is_heavy:
			ripple_amt = 1.0
		elif is_light:
			ripple_amt = 0.55

	for road_mat: ShaderMaterial in [mat_asphalt, mat_touge]:
		if road_mat != null:
			road_mat.set_shader_parameter("wet_level", clampf(wet_level, 0.0, 1.0))
			road_mat.set_shader_parameter("rain_ripple", ripple_amt)
			road_mat.set_shader_parameter("sky_top_col", sky_top)
			road_mat.set_shader_parameter("sky_horizon_col", sky_hor)
	if mat_concrete != null:
		mat_concrete.roughness = lerpf(0.88, 0.30, wet_level)
		mat_concrete.metallic = lerpf(0.0, 0.10, wet_level)
	if mat_sidewalk != null:
		mat_sidewalk.roughness = lerpf(0.90, 0.36, wet_level)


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


# ==============================================================================
# PROCEDURAL TEXTURES & PRE-BAKED SHARED MATERIALS
# ==============================================================================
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
			lit_state[idx] = 1
		elif roll < 0.42:
			lit_state[idx] = 2
		elif roll < 0.50:
			lit_state[idx] = 3
		else:
			lit_state[idx] = 0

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
	return [ImageTexture.create_from_image(img_alb), ImageTexture.create_from_image(img_emi)]


func _create_wet_road_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.22;
uniform float wet_level : hint_range(0.0, 1.0) = 0.0;
uniform float rain_ripple : hint_range(0.0, 1.0) = 0.0;
uniform float base_roughness = 0.92;
uniform vec3 sky_top_col : source_color = vec3(0.18, 0.23, 0.30);
uniform vec3 sky_horizon_col : source_color = vec3(0.38, 0.43, 0.50);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 grain = texture(asphalt_tex, world_pos.xz * uv_scale).rgb;
	vec3 col = grain;
	float rough = base_roughness;
	float metal = 0.0;
	float spec = 0.45;
	vec3 refl_add = vec3(0.0);

	if (wet_level > 0.01) {
		// Seamless world-space puddles (2-octave lightweight value noise)
		float n1 = vnoise(world_pos.xz * 0.075);
		float n2 = vnoise(world_pos.xz * 0.22 + vec2(13.7, 7.3));
		float puddle_n = n1 * 0.68 + n2 * 0.32;

		// Rain forms standing puddles; morning dew / fog creates subtle damp sheen only
		float puddle_strength = smoothstep(0.32, 0.95, wet_level);
		float thresh = mix(0.76, 0.44, puddle_strength);
		float puddle = smoothstep(thresh, thresh + 0.13, puddle_n) * puddle_strength;

		// Darken damp asphalt & deepen puddle pockets
		float damp = wet_level * 0.52;
		col *= mix(1.0, 0.54, clamp(damp + puddle * 0.48, 0.0, 0.92));

		// Smooth glossy roughness inside puddles, damp sheen outside
		float damp_rough = mix(base_roughness, 0.42, wet_level);
		rough = mix(damp_rough, 0.06, puddle);
		metal = mix(wet_level * 0.08, 0.22, puddle);
		spec = mix(0.55, 0.92, puddle);

		// Fresnel sky reflection on wet film & puddles (mobile-friendly SSR alternative)
		float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float fresnel = pow(1.0 - ndotv, 2.8);
		vec3 sky_refl = mix(sky_top_col, sky_horizon_col, clamp(fresnel * 1.15 + 0.22, 0.0, 1.0));

		float refl_weight = (puddle * (0.30 + 0.58 * fresnel)) + (wet_level * 0.10 * fresnel);
		col = mix(col, sky_refl * 1.08, clamp(refl_weight * 0.72, 0.0, 0.78));
		refl_add = sky_refl * (puddle * (0.14 + 0.22 * fresnel) + wet_level * 0.04 * fresnel);

		// Subtle animated raindrop rings inside puddles (disabled on LOW quality or dry/dew)
		if (rain_ripple > 0.01 && puddle > 0.15) {
			vec2 cell_uv = world_pos.xz * 0.72;
			vec2 cell_id = floor(cell_uv);
			vec2 local_uv = fract(cell_uv) - 0.5;
			float phase = fract(TIME * 1.45 + hash21(cell_id));
			float d = length(local_uv);
			float ring = smoothstep(0.055, 0.0, abs(d - phase * 0.44)) * (1.0 - phase);
			float rip = ring * rain_ripple * puddle;
			rough = clamp(rough + rip * 0.22, 0.05, 0.65);
			refl_add += vec3(0.24, 0.28, 0.34) * rip;
		}
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = refl_add;
}
"""
	return sh


func _make_wet_road_material(sh: Shader, tex: ImageTexture, uv_sc: float, base_rgh: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("asphalt_tex", tex)
	sm.set_shader_parameter("uv_scale", uv_sc)
	sm.set_shader_parameter("base_roughness", base_rgh)
	sm.set_shader_parameter("wet_level", 0.0)
	sm.set_shader_parameter("rain_ripple", 0.0)
	return sm


func _create_procedural_materials() -> void:
	var road_shader: Shader = _create_wet_road_shader()
	var asphalt_tex: ImageTexture = _make_speckled_texture(Color(0.17, 0.18, 0.21), 0.045, 0, 1.0, 101)
	mat_asphalt = _make_wet_road_material(road_shader, asphalt_tex, 0.22, 0.92)

	var touge_tex: ImageTexture = _make_speckled_texture(Color(0.21, 0.22, 0.24), 0.055, 0, 1.0, 202)
	mat_touge = _make_wet_road_material(road_shader, touge_tex, 0.24, 0.90)

	mat_concrete = StandardMaterial3D.new()
	mat_concrete.albedo_texture = _make_speckled_texture(Color(0.30, 0.31, 0.33), 0.035, 16, 0.80, 303)
	mat_concrete.uv1_triplanar = true
	mat_concrete.uv1_scale = Vector3(0.14, 0.14, 0.14)
	mat_concrete.roughness = 0.88

	mat_sidewalk = StandardMaterial3D.new()
	mat_sidewalk.albedo_texture = _make_speckled_texture(Color(0.56, 0.58, 0.60), 0.03, 16, 0.82, 314)
	mat_sidewalk.uv1_triplanar = true
	mat_sidewalk.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat_sidewalk.roughness = 0.90

	mat_curb = StandardMaterial3D.new()
	mat_curb.albedo_color = Color(0.42, 0.44, 0.48)
	mat_curb.roughness = 0.85

	var grass_tex: ImageTexture = _make_speckled_texture(Color(0.14, 0.23, 0.14), 0.04, 0, 1.0, 404)
	mat_grass = StandardMaterial3D.new()
	mat_grass.albedo_texture = grass_tex
	mat_grass.uv1_triplanar = true
	mat_grass.uv1_scale = Vector3(0.08, 0.08, 0.08)
	mat_grass.roughness = 0.96

	mat_sand = StandardMaterial3D.new()
	mat_sand.albedo_texture = _make_speckled_texture(Color(0.62, 0.54, 0.38), 0.035, 0, 1.0, 505)
	mat_sand.uv1_triplanar = true
	mat_sand.uv1_scale = Vector3(0.12, 0.12, 0.12)
	mat_sand.roughness = 0.94

	mat_water = StandardMaterial3D.new()
	mat_water.albedo_color = Color(0.05, 0.15, 0.28)
	mat_water.metallic = 0.35
	mat_water.roughness = 0.22

	mat_stripe_yellow = StandardMaterial3D.new()
	mat_stripe_yellow.albedo_color = Color(0.95, 0.74, 0.16)
	mat_stripe_yellow.roughness = 0.75

	mat_stripe_white = StandardMaterial3D.new()
	mat_stripe_white.albedo_color = Color(0.92, 0.94, 0.96)
	mat_stripe_white.roughness = 0.72

	mat_guardrail = StandardMaterial3D.new()
	mat_guardrail.albedo_color = Color(0.55, 0.58, 0.64)
	mat_guardrail.metallic = 0.35
	mat_guardrail.roughness = 0.65

	mat_ramp = StandardMaterial3D.new()
	mat_ramp.albedo_color = Color(0.90, 0.34, 0.14)
	mat_ramp.roughness = 0.70

	mat_obelisk = StandardMaterial3D.new()
	mat_obelisk.albedo_color = Color(0.14, 0.18, 0.26)
	mat_obelisk.emission_enabled = true
	mat_obelisk.emission = Color(0.98, 0.48, 0.14)
	mat_obelisk.emission_energy_multiplier = 0.75

	var facade_textures: Array[ImageTexture] = _create_building_facade_textures()
	mat_building_facade = StandardMaterial3D.new()
	mat_building_facade.albedo_texture = facade_textures[0]
	mat_building_facade.vertex_color_use_as_albedo = true
	mat_building_facade.uv1_triplanar = true
	mat_building_facade.uv1_scale = Vector3(0.055, 0.055, 0.055)
	mat_building_facade.roughness = 0.52
	mat_building_facade.metallic = 0.18
	mat_building_facade.emission_enabled = true
	mat_building_facade.emission = Color(1.0, 0.96, 0.88)
	mat_building_facade.emission_texture = facade_textures[1]
	mat_building_facade.emission_energy_multiplier = 0.85

	mat_building_podium = StandardMaterial3D.new()
	mat_building_podium.albedo_texture = _make_speckled_texture(Color(0.32, 0.34, 0.38), 0.03, 16, 0.78, 714)
	mat_building_podium.vertex_color_use_as_albedo = true
	mat_building_podium.uv1_triplanar = true
	mat_building_podium.uv1_scale = Vector3(0.20, 0.20, 0.20)
	mat_building_podium.roughness = 0.74
	mat_building_podium.metallic = 0.14

	mat_building_roof = StandardMaterial3D.new()
	mat_building_roof.vertex_color_use_as_albedo = true
	mat_building_roof.roughness = 0.76
	mat_building_roof.metallic = 0.22

	mat_shop_awning = StandardMaterial3D.new()
	mat_shop_awning.vertex_color_use_as_albedo = true
	mat_shop_awning.roughness = 0.45
	mat_shop_awning.emission_enabled = true
	mat_shop_awning.emission = Color(1.0, 0.92, 0.78)
	mat_shop_awning.emission_energy_multiplier = 0.55

	mat_shop_glass = StandardMaterial3D.new()
	mat_shop_glass.vertex_color_use_as_albedo = true
	mat_shop_glass.roughness = 0.25
	mat_shop_glass.metallic = 0.25
	mat_shop_glass.emission_enabled = true
	mat_shop_glass.emission = Color(1.0, 0.90, 0.68)
	mat_shop_glass.emission_energy_multiplier = 0.75

	mat_beacon_red = StandardMaterial3D.new()
	mat_beacon_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_beacon_red.albedo_color = Color(1.0, 0.16, 0.14)

	mat_billboard = StandardMaterial3D.new()
	mat_billboard.vertex_color_use_as_albedo = true
	mat_billboard.roughness = 0.35
	mat_billboard.emission_enabled = true
	mat_billboard.emission = Color(0.95, 0.96, 1.0)
	mat_billboard.emission_energy_multiplier = 0.95

	mat_neon_trim = StandardMaterial3D.new()
	mat_neon_trim.vertex_color_use_as_albedo = true
	mat_neon_trim.emission_enabled = true
	mat_neon_trim.emission = Color(0.95, 0.98, 1.0)
	mat_neon_trim.emission_energy_multiplier = 1.0

	mat_lamp_bulb = StandardMaterial3D.new()
	mat_lamp_bulb.albedo_color = Color(1.0, 0.94, 0.78)
	mat_lamp_bulb.emission_enabled = true
	mat_lamp_bulb.emission = Color(1.0, 0.88, 0.62)
	mat_lamp_bulb.emission_energy_multiplier = 1.2

	mat_tl_pole = StandardMaterial3D.new()
	mat_tl_pole.albedo_color = Color(0.24, 0.27, 0.32)
	mat_tl_pole.metallic = 0.45
	mat_tl_pole.roughness = 0.55

	mat_tl_housing = StandardMaterial3D.new()
	mat_tl_housing.albedo_color = Color(0.08, 0.09, 0.11)
	mat_tl_housing.roughness = 0.65

	mat_tl_ns_red = StandardMaterial3D.new()
	mat_tl_ns_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_tl_ns_yellow = StandardMaterial3D.new()
	mat_tl_ns_yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_tl_ns_green = StandardMaterial3D.new()
	mat_tl_ns_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_tl_ew_red = StandardMaterial3D.new()
	mat_tl_ew_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_tl_ew_yellow = StandardMaterial3D.new()
	mat_tl_ew_yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_tl_ew_green = StandardMaterial3D.new()
	mat_tl_ew_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	mat_police_hq_red = StandardMaterial3D.new()
	mat_police_hq_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_police_hq_red.albedo_color = Color(1.0, 0.14, 0.14)

	mat_police_hq_blue = StandardMaterial3D.new()
	mat_police_hq_blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_police_hq_blue.albedo_color = Color(0.14, 0.62, 1.0)

	# Pre-baked biome & utility materials (zero allocations during streaming!)
	mat_rock_dark = StandardMaterial3D.new()
	mat_rock_dark.albedo_texture = _make_speckled_texture(Color(0.24, 0.25, 0.28), 0.06, 0, 1.0, 616)
	mat_rock_dark.uv1_triplanar = true
	mat_rock_dark.uv1_scale = Vector3(0.09, 0.09, 0.09)
	mat_rock_dark.roughness = 0.94

	mat_rock_warm = StandardMaterial3D.new()
	mat_rock_warm.albedo_texture = _make_speckled_texture(Color(0.30, 0.28, 0.26), 0.07, 0, 1.0, 621)
	mat_rock_warm.uv1_triplanar = true
	mat_rock_warm.uv1_scale = Vector3(0.09, 0.09, 0.09)
	mat_rock_warm.roughness = 0.94

	mat_rock_quarry = StandardMaterial3D.new()
	mat_rock_quarry.albedo_texture = _make_speckled_texture(Color(0.36, 0.33, 0.30), 0.07, 0, 1.0, 623)
	mat_rock_quarry.uv1_triplanar = true
	mat_rock_quarry.uv1_scale = Vector3(0.09, 0.09, 0.09)
	mat_rock_quarry.roughness = 0.95

	mat_dirt = StandardMaterial3D.new()
	mat_dirt.albedo_texture = _make_speckled_texture(Color(0.46, 0.36, 0.25), 0.08, 0, 1.0, 622)
	mat_dirt.uv1_triplanar = true
	mat_dirt.uv1_scale = Vector3(0.08, 0.08, 0.08)
	mat_dirt.roughness = 0.96

	mat_ridge_grass = StandardMaterial3D.new()
	mat_ridge_grass.albedo_texture = grass_tex
	mat_ridge_grass.albedo_color = Color(0.74, 0.85, 0.72)
	mat_ridge_grass.uv1_triplanar = true
	mat_ridge_grass.uv1_scale = Vector3(0.09, 0.09, 0.09)
	mat_ridge_grass.roughness = 0.96

	mat_jungle_cap = StandardMaterial3D.new()
	mat_jungle_cap.albedo_texture = grass_tex
	mat_jungle_cap.albedo_color = Color(0.58, 0.78, 0.56)
	mat_jungle_cap.uv1_triplanar = true
	mat_jungle_cap.uv1_scale = Vector3(0.08, 0.08, 0.08)
	mat_jungle_cap.roughness = 0.96

	mat_alpine_cap = StandardMaterial3D.new()
	mat_alpine_cap.albedo_texture = grass_tex
	mat_alpine_cap.albedo_color = Color(0.66, 0.80, 0.68)
	mat_alpine_cap.uv1_triplanar = true
	mat_alpine_cap.uv1_scale = Vector3(0.08, 0.08, 0.08)
	mat_alpine_cap.roughness = 0.96

	mat_tree_trunk = StandardMaterial3D.new()
	mat_tree_trunk.albedo_color = Color(0.32, 0.22, 0.14)

	mat_tree_crown = StandardMaterial3D.new()
	mat_tree_crown.albedo_color = Color(0.11, 0.34, 0.16)

	mat_tree_crown_dark = StandardMaterial3D.new()
	mat_tree_crown_dark.albedo_color = Color(0.08, 0.28, 0.14)

	mat_tree_crown_palm = StandardMaterial3D.new()
	mat_tree_crown_palm.albedo_color = Color(0.14, 0.42, 0.18)

	mat_container_painted = StandardMaterial3D.new()
	mat_container_painted.vertex_color_use_as_albedo = true
	mat_container_painted.roughness = 0.72

	mat_warehouse_dark = StandardMaterial3D.new()
	mat_warehouse_dark.albedo_color = Color(0.24, 0.27, 0.32)
	mat_warehouse_dark.roughness = 0.85

	mat_repair_beacon = StandardMaterial3D.new()
	mat_repair_beacon.albedo_color = Color(0.12, 0.88, 0.45, 0.45)
	mat_repair_beacon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_repair_beacon.emission_enabled = true
	mat_repair_beacon.emission = Color(0.15, 0.95, 0.50)
	mat_repair_beacon.emission_energy_multiplier = 1.6

	mat_repair_canopy = StandardMaterial3D.new()
	mat_repair_canopy.albedo_color = Color(0.14, 0.54, 0.38)

	mat_safehouse_pad = StandardMaterial3D.new()
	mat_safehouse_pad.albedo_color = Color(0.18, 0.76, 0.98, 0.44)
	mat_safehouse_pad.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_safehouse_pad.emission_enabled = true
	mat_safehouse_pad.emission = Color(0.24, 0.88, 1.0)
	mat_safehouse_pad.emission_energy_multiplier = 1.5


# ==============================================================================
# SHARED GEOMETRY & MULTIMESH HELPERS (USED BY ALL ZONEPACKS)
# ==============================================================================
func add_solid_box(box_size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material, cast_shadows: bool = false, parent_node: Node3D = null) -> StaticBody3D:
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


func add_visual_slab(slab_size: Vector3, pos: Vector3, mat: Material, parent_node: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = slab_size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var target_parent: Node = parent_node if parent_node != null else self
	target_parent.add_child(mi)


func add_collider_only(box_size: Vector3, pos: Vector3, parent_node: Node3D) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	cs.shape = bs
	sb.add_child(cs)
	parent_node.add_child(sb)


func add_solid_cylinder_collider(radius: float, height: float, pos: Vector3, parent_node: Node3D) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	sb.add_child(cs)
	parent_node.add_child(sb)


func add_ramp_between(p1: Vector3, p2: Vector3, width: float, mat: Material, parent_node: Node3D = null) -> void:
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
		rail_mi.material_override = mat_guardrail
		rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(rail_mi)

	var target_parent: Node = parent_node if parent_node != null else self
	target_parent.add_child(body)


func build_multimesh_unit_boxes(xforms: Array[Transform3D], cols: Array[Color], mat: Material, parent_node: Node3D) -> void:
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


func build_multimesh_unit_boxes_plain(xforms: Array[Transform3D], mat: Material, parent_node: Node3D) -> void:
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


func build_multimesh_cylinders(xforms: Array[Transform3D], cols: Array[Color], mat: Material, parent_node: Node3D, radial_segs: int = 12) -> void:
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


func spawn_terraced_hill(xz: Vector2, base_r: float, total_h: float, rock_mat: StandardMaterial3D, cap_mat: StandardMaterial3D, parent_node: Node3D) -> void:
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


func spawn_tree_batch(tree_positions: Array[Vector3], parent_node: Node3D, rng: RandomNumberGenerator, trunk_mat: StandardMaterial3D, crown_mat: StandardMaterial3D) -> void:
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


# ==============================================================================
# PERSISTENT ARCHIPELAGO SKELETON (2 LANDMASSES, 4 SEA BRIDGES, FLAT ROADS)
# ==============================================================================
func _build_archipelago_and_ocean() -> void:
	var map_w: float = WorldMapData.MAP_MAX_X - WorldMapData.MAP_MIN_X
	var map_cx: float = (WorldMapData.MAP_MIN_X + WorldMapData.MAP_MAX_X) * 0.5

	# 1. North Mainland Base (8 km x 4 km: Rows H, M, N, S -> top at Y = 0.0)
	var main_d: float = WorldMapData.MAINLAND_MAX_Z - WorldMapData.MAINLAND_MIN_Z
	var main_cz: float = (WorldMapData.MAINLAND_MIN_Z + WorldMapData.MAINLAND_MAX_Z) * 0.5
	add_solid_box(Vector3(map_w, 2.0, main_d), Vector3(map_cx, -1.0, main_cz), Vector3.ZERO, mat_grass, false)

	# Mainland sandy coastlines (South Strait beach, Far-North beach, West & East shores)
	add_visual_slab(Vector3(map_w, 0.05, 86.0), Vector3(map_cx, 0.01, WorldMapData.MAINLAND_MAX_Z - 43.0), mat_sand)
	add_visual_slab(Vector3(map_w, 0.05, 86.0), Vector3(map_cx, 0.01, WorldMapData.MAINLAND_MIN_Z + 43.0), mat_sand)
	add_visual_slab(Vector3(86.0, 0.05, main_d), Vector3(WorldMapData.MAP_MAX_X - 43.0, 0.01, main_cz), mat_sand)
	add_visual_slab(Vector3(86.0, 0.05, main_d), Vector3(WorldMapData.MAP_MIN_X + 43.0, 0.01, main_cz), mat_sand)

	# 2. South Island Base (8 km x 2 km: Rows B, P -> top at Y = 0.0)
	var south_d: float = WorldMapData.SOUTH_ISLAND_MAX_Z - WorldMapData.SOUTH_ISLAND_MIN_Z
	var south_cz: float = (WorldMapData.SOUTH_ISLAND_MIN_Z + WorldMapData.SOUTH_ISLAND_MAX_Z) * 0.5
	add_solid_box(Vector3(map_w, 2.0, south_d), Vector3(map_cx, -1.0, south_cz), Vector3.ZERO, mat_grass, false)

	# South Island sandy coastlines (North Strait beach, Far-South beach, West & East shores)
	add_visual_slab(Vector3(map_w, 0.05, 86.0), Vector3(map_cx, 0.01, WorldMapData.SOUTH_ISLAND_MIN_Z + 43.0), mat_sand)
	add_visual_slab(Vector3(map_w, 0.05, 86.0), Vector3(map_cx, 0.01, WorldMapData.SOUTH_ISLAND_MAX_Z - 43.0), mat_sand)
	add_visual_slab(Vector3(86.0, 0.05, south_d), Vector3(WorldMapData.MAP_MAX_X - 43.0, 0.01, south_cz), mat_sand)
	add_visual_slab(Vector3(86.0, 0.05, south_d), Vector3(WorldMapData.MAP_MIN_X + 43.0, 0.01, south_cz), mat_sand)

	# 3. Surrounding Ocean Plane (covers entire 8x6 archipelago + South Strait channel)
	var ocean := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(16000.0, 14000.0)
	ocean.mesh = plane
	ocean.position = Vector3(map_cx, -1.4, (WorldMapData.MAP_MIN_Z + WorldMapData.MAP_MAX_Z) * 0.5)
	ocean.material_override = mat_water
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)


func _build_strait_causeway_bridges() -> void:
	# 4 Flat Sea Causeway Bridges crossing the 300m South Strait (Z = +520 .. +820)
	# Flat Y=0.0 deck ensures NPC traffic, police, racers & 500+ km/h supercars cross seamlessly.
	var pier_xforms: Array[Transform3D] = []
	var lamp_poles: Array[Transform3D] = []
	var lamp_bulbs: Array[Transform3D] = []

	var rail_len: float = WorldMapData.SOUTH_ISLAND_NORTH_RAIL_Z - WorldMapData.MAINLAND_SOUTH_RAIL_Z
	var rail_cz: float = (WorldMapData.MAINLAND_SOUTH_RAIL_Z + WorldMapData.SOUTH_ISLAND_NORTH_RAIL_Z) * 0.5
	var deck_len: float = (WorldMapData.SOUTH_ISLAND_MIN_Z - WorldMapData.MAINLAND_MAX_Z) + 24.0
	var deck_cz: float = (WorldMapData.MAINLAND_MAX_Z + WorldMapData.SOUTH_ISLAND_MIN_Z) * 0.5

	for bx: float in WorldMapData.STRAIT_BRIDGE_XS:
		# Solid causeway foundation slab (top flush at Y = 0.0)
		add_solid_box(Vector3(24.0, 2.0, deck_len), Vector3(bx, -1.0, deck_cz), Vector3.ZERO, mat_concrete, false)
		# Continuous bridge side guardrails sealing seamlessly into coastal rails at Z=456 & Z=884
		add_solid_box(Vector3(1.4, 2.0, rail_len), Vector3(bx - 11.4, 1.0, rail_cz), Vector3.ZERO, mat_guardrail, false)
		add_solid_box(Vector3(1.4, 2.0, rail_len), Vector3(bx + 11.4, 1.0, rail_cz), Vector3.ZERO, mat_guardrail, false)

		# Support piers & bridge lighting every 60m across the strait
		for pz_i in range(490, 860, 60):
			var pzf: float = float(pz_i)
			pier_xforms.append(Transform3D(Basis().scaled(Vector3(2.8, 3.6, 2.8)), Vector3(bx - 9.2, -2.0, pzf)))
			pier_xforms.append(Transform3D(Basis().scaled(Vector3(2.8, 3.6, 2.8)), Vector3(bx + 9.2, -2.0, pzf)))
			lamp_poles.append(Transform3D(Basis().scaled(Vector3(0.26, 7.2, 0.26)), Vector3(bx - 10.6, 3.6, pzf)))
			lamp_bulbs.append(Transform3D(Basis().scaled(Vector3(1.5, 0.26, 0.45)), Vector3(bx - 9.9, 7.15, pzf)))
			lamp_poles.append(Transform3D(Basis().scaled(Vector3(0.26, 7.2, 0.26)), Vector3(bx + 10.6, 3.6, pzf)))
			lamp_bulbs.append(Transform3D(Basis().scaled(Vector3(1.5, 0.26, 0.45)), Vector3(bx + 9.9, 7.15, pzf)))

	build_multimesh_unit_boxes_plain(pier_xforms, mat_concrete, self)
	build_multimesh_unit_boxes_plain(lamp_poles, mat_guardrail, self)
	build_multimesh_unit_boxes_plain(lamp_bulbs, mat_lamp_bulb, self)


func _build_flat_road_network() -> void:
	var dash_transforms: Array[Transform3D] = []

	for seg: Dictionary in WorldMapData.get_road_segments():
		var kind_str: String = str(seg["kind"])
		if kind_str == "touge":
			var seg_a_t: Vector2 = seg["a"]
			# Only skip the elevated Touge 1 mountain pass inside S4; keep flat Highland Z=-2960 road!
			if seg_a_t.y > -500.0:
				continue

		var a: Vector2 = seg["a"]
		var b: Vector2 = seg["b"]
		var w: float = float(seg["w"])
		var mid: Vector2 = (a + b) * 0.5
		var diff: Vector2 = b - a
		var length: float = diff.length() + w * 0.85

		var is_horiz: bool = absf(diff.x) >= absf(diff.y)
		var road_size: Vector3 = Vector3(length, 0.06, w) if is_horiz else Vector3(w, 0.06, length)
		var y_off: float = 0.022 if kind_str == "bridge" else (0.018 if (kind_str == "highway" or kind_str == "coastal") else 0.015)
		var r_mat: Material = mat_touge if kind_str == "touge" else mat_asphalt
		add_visual_slab(road_size, Vector3(mid.x, y_off, mid.y), r_mat)

		var dir: Vector2 = diff.normalized()
		var seg_len: float = diff.length()
		var dash_step: float = 18.0 if seg_len > 2000.0 else 14.0
		var steps: int = int(seg_len / dash_step)
		var rot_y: float = atan2(-dir.x, -dir.y)
		var b_rot := Basis(Vector3.UP, rot_y)
		for s in range(1, steps):
			var p: Vector2 = a + dir * (float(s) * dash_step)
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
		mmi.material_override = mat_stripe_yellow
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _build_segmented_strait_guardrail(rail_z: float) -> void:
	# Builds coastal guardrail along X from OUTER_RAIL_MIN_X to OUTER_RAIL_MAX_X
	# with clean 22.8m portals at each of the 4 Causeway Bridges.
	var cur_x: float = WorldMapData.OUTER_RAIL_MIN_X
	var max_x: float = WorldMapData.OUTER_RAIL_MAX_X
	var sorted_bx: Array[float] = WorldMapData.STRAIT_BRIDGE_XS.duplicate()
	sorted_bx.sort()

	for bx: float in sorted_bx:
		var seg_end: float = bx - 11.4
		var seg_w: float = seg_end - cur_x
		if seg_w > 2.0:
			add_solid_box(Vector3(seg_w, 2.0, 1.6), Vector3((cur_x + seg_end) * 0.5, 1.0, rail_z), Vector3.ZERO, mat_guardrail)
		cur_x = bx + 11.4

	var tail_w: float = max_x - cur_x
	if tail_w > 2.0:
		add_solid_box(Vector3(tail_w, 2.0, 1.6), Vector3((cur_x + max_x) * 0.5, 1.0, rail_z), Vector3.ZERO, mat_guardrail)


func _build_outer_guardrails() -> void:
	var min_x: float = WorldMapData.OUTER_RAIL_MIN_X
	var max_x: float = WorldMapData.OUTER_RAIL_MAX_X
	var span_x: float = max_x - min_x
	var cx: float = (min_x + max_x) * 0.5

	# North Mainland Perimeter (North, West, East, and South Strait Shoreline with 4 Bridge Portals)
	var m_min_z: float = WorldMapData.OUTER_RAIL_MIN_Z
	var m_max_z: float = WorldMapData.MAINLAND_SOUTH_RAIL_Z
	var m_span_z: float = m_max_z - m_min_z
	var m_cz: float = (m_min_z + m_max_z) * 0.5

	add_solid_box(Vector3(span_x, 2.0, 1.6), Vector3(cx, 1.0, m_min_z), Vector3.ZERO, mat_guardrail)
	add_solid_box(Vector3(1.6, 2.0, m_span_z), Vector3(min_x, 1.0, m_cz), Vector3.ZERO, mat_guardrail)
	add_solid_box(Vector3(1.6, 2.0, m_span_z), Vector3(max_x, 1.0, m_cz), Vector3.ZERO, mat_guardrail)
	_build_segmented_strait_guardrail(m_max_z)

	# South Island Perimeter (South, West, East, and North Strait Shoreline with 4 Bridge Portals)
	var s_min_z: float = WorldMapData.SOUTH_ISLAND_NORTH_RAIL_Z
	var s_max_z: float = WorldMapData.OUTER_RAIL_MAX_Z
	var s_span_z: float = s_max_z - s_min_z
	var s_cz: float = (s_min_z + s_max_z) * 0.5

	add_solid_box(Vector3(span_x, 2.0, 1.6), Vector3(cx, 1.0, s_max_z), Vector3.ZERO, mat_guardrail)
	add_solid_box(Vector3(1.6, 2.0, s_span_z), Vector3(min_x, 1.0, s_cz), Vector3.ZERO, mat_guardrail)
	add_solid_box(Vector3(1.6, 2.0, s_span_z), Vector3(max_x, 1.0, s_cz), Vector3.ZERO, mat_guardrail)
	_build_segmented_strait_guardrail(s_min_z)
