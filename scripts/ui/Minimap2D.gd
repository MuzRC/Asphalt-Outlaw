extends Control
class_name Minimap2D

@export var zoom_scale: float = 0.26 # base pixels per world meter

var target_car: Node3D
var tracking_node: Node3D = null
var is_on_foot: bool = false
var circular_mode: bool = true
var _landmass_rects: Array[Rect2] = []
var _bridge_rects: Array[Rect2] = []
var _road_segments: Array[Dictionary] = []
var _repair_stations: Array[Vector2] = []
var _stunt_ramps: Array[Vector2] = []
var _industrial_rect: Rect2
var _port_rect: Rect2
var _airstrip_rect: Rect2

# Dynamic markers
var traffic_positions: Array[Vector2] = []
var police_positions: Array[Vector2] = []
var roadblock_positions: Array[Vector2] = []
var racer_positions: Array[Vector2] = []
var mission_target: Vector2 = Vector2.INF


func _ready() -> void:
	clip_contents = true
	_landmass_rects = WorldMapData.get_landmass_rects()
	_bridge_rects = WorldMapData.get_strait_bridge_rects()
	_road_segments = WorldMapData.get_road_segments()
	_repair_stations = WorldMapData.get_repair_stations()
	_stunt_ramps = WorldMapData.get_stunt_ramps()
	_industrial_rect = WorldMapData.get_industrial_pad_rect()
	_port_rect = WorldMapData.get_port_pad_rect()
	_airstrip_rect = WorldMapData.get_airstrip_rect()


func set_circular_mode(enabled: bool) -> void:
	circular_mode = enabled
	queue_redraw()


func bind_vehicle(car_node: Node3D) -> void:
	target_car = car_node
	if tracking_node == null:
		tracking_node = car_node


func set_tracking_node(node: Node3D, on_foot_mode: bool) -> void:
	tracking_node = node if node != null else target_car
	is_on_foot = on_foot_mode


func set_traffic_markers(positions: Array[Vector2]) -> void:
	traffic_positions = positions


func set_police_markers(positions: Array[Vector2]) -> void:
	police_positions = positions


func set_roadblock_markers(positions: Array[Vector2]) -> void:
	roadblock_positions = positions


func set_racer_markers(positions: Array[Vector2]) -> void:
	racer_positions = positions


func set_mission_marker(world_xz: Vector2) -> void:
	mission_target = world_xz


func _process(_delta: float) -> void:
	if visible and (tracking_node != null or target_car != null):
		queue_redraw()


func _get_active_zoom() -> float:
	if is_on_foot or target_car == null:
		return zoom_scale
	var spd: float = 0.0
	if "speed_kmh" in target_car:
		spd = absf(float(target_car.get("speed_kmh")))
	var t: float = clampf((spd - 90.0) / 260.0, 0.0, 1.0)
	return lerpf(zoom_scale, zoom_scale * 0.68, t)


func _world_to_map(world_xz: Vector2, player_xz: Vector2, cos_a: float, sin_a: float, center: Vector2, eff_zoom: float) -> Vector2:
	var rel: Vector2 = world_xz - player_xz
	var rx: float = rel.x * cos_a - rel.y * sin_a
	var ry: float = rel.x * sin_a + rel.y * cos_a
	return center + Vector2(rx, ry) * eff_zoom


func _draw_world_rect(r: Rect2, col: Color, player_xz: Vector2, cos_a: float, sin_a: float, center: Vector2, eff_zoom: float) -> void:
	var pts := PackedVector2Array([
		_world_to_map(Vector2(r.position.x, r.position.y), player_xz, cos_a, sin_a, center, eff_zoom),
		_world_to_map(Vector2(r.end.x, r.position.y), player_xz, cos_a, sin_a, center, eff_zoom),
		_world_to_map(Vector2(r.end.x, r.end.y), player_xz, cos_a, sin_a, center, eff_zoom),
		_world_to_map(Vector2(r.position.x, r.end.y), player_xz, cos_a, sin_a, center, eff_zoom)
	])
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var rad: float = minf(size.x, size.y) * 0.5
	if circular_mode:
		draw_circle(center, rad, Color(0.05, 0.11, 0.19, 0.94))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.11, 0.21, 0.92), true)

	var active_node: Node3D = tracking_node if tracking_node != null else target_car
	if active_node == null:
		if circular_mode:
			draw_arc(center, maxf(rad - 1.5, 4.0), 0.0, TAU, 64, Color(0.76, 0.84, 0.92, 0.48), 2.5, true)
		return

	var p3: Vector3 = active_node.global_position
	var player_xz := Vector2(p3.x, p3.z)
	var yaw: float = active_node.global_rotation.y
	var cos_a: float = cos(yaw)
	var sin_a: float = sin(yaw)
	var eff_zoom: float = _get_active_zoom()
	var cull_r: float = (maxf(size.x, size.y) / maxf(eff_zoom, 0.05)) * 0.85 + 220.0
	var c_min_x: float = player_xz.x - cull_r
	var c_max_x: float = player_xz.x + cull_r
	var c_min_z: float = player_xz.y - cull_r
	var c_max_z: float = player_xz.y + cull_r

	# 1. Archipelago Landmasses (Dark modern slate tone)
	for land_r: Rect2 in _landmass_rects:
		if land_r.end.x < c_min_x or land_r.position.x > c_max_x or land_r.end.y < c_min_z or land_r.position.y > c_max_z:
			continue
		_draw_world_rect(land_r, Color(0.11, 0.16, 0.18, 0.96), player_xz, cos_a, sin_a, center, eff_zoom)

	# 1b. 4 South Strait Sea Causeway Bridges
	for br: Rect2 in _bridge_rects:
		if br.end.x < c_min_x or br.position.x > c_max_x or br.end.y < c_min_z or br.position.y > c_max_z:
			continue
		_draw_world_rect(br, Color(0.28, 0.34, 0.42, 0.98), player_xz, cos_a, sin_a, center, eff_zoom)

	# 2. Zone Concrete Pads (Port Yard, Bandar Dockyard, Airstrip Runway)
	if _port_rect.end.x >= c_min_x and _port_rect.position.x <= c_max_x and _port_rect.end.y >= c_min_z and _port_rect.position.y <= c_max_z:
		_draw_world_rect(_port_rect, Color(0.19, 0.23, 0.28, 0.95), player_xz, cos_a, sin_a, center, eff_zoom)
	if _industrial_rect.end.x >= c_min_x and _industrial_rect.position.x <= c_max_x and _industrial_rect.end.y >= c_min_z and _industrial_rect.position.y <= c_max_z:
		_draw_world_rect(_industrial_rect, Color(0.19, 0.23, 0.28, 0.95), player_xz, cos_a, sin_a, center, eff_zoom)
	if _airstrip_rect.end.x >= c_min_x and _airstrip_rect.position.x <= c_max_x and _airstrip_rect.end.y >= c_min_z and _airstrip_rect.position.y <= c_max_z:
		_draw_world_rect(_airstrip_rect, Color(0.23, 0.27, 0.32, 0.95), player_xz, cos_a, sin_a, center, eff_zoom)

	# 3. Road Network (with fast 2D bounds culling)
	for seg: Dictionary in _road_segments:
		var seg_a: Vector2 = seg["a"]
		var seg_b: Vector2 = seg["b"]
		if maxf(seg_a.x, seg_b.x) < c_min_x or minf(seg_a.x, seg_b.x) > c_max_x:
			continue
		if maxf(seg_a.y, seg_b.y) < c_min_z or minf(seg_a.y, seg_b.y) > c_max_z:
			continue
		var pa: Vector2 = _world_to_map(seg_a, player_xz, cos_a, sin_a, center, eff_zoom)
		var pb: Vector2 = _world_to_map(seg_b, player_xz, cos_a, sin_a, center, eff_zoom)
		var road_w: float = maxf(float(seg["w"]) * eff_zoom, 2.2)
		var kind_str: String = str(seg["kind"])
		var col := Color(0.46, 0.54, 0.64, 0.95)
		if kind_str == "coastal":
			col = Color(0.52, 0.66, 0.80, 0.95)
		elif kind_str == "touge":
			col = Color(0.84, 0.54, 0.24, 0.95)
		elif kind_str == "rural":
			col = Color(0.58, 0.56, 0.46, 0.95)
		elif kind_str == "bridge":
			col = Color(0.72, 0.84, 0.94, 0.98)
		draw_line(pa, pb, col, road_w, true)

	# 4. Central Roundabout Ring (culled when far from downtown)
	if absf(player_xz.x) < cull_r and absf(player_xz.y) < cull_r:
		var rb_center: Vector2 = _world_to_map(Vector2.ZERO, player_xz, cos_a, sin_a, center, eff_zoom)
		draw_circle(rb_center, WorldMapData.ROUNDABOUT_RADIUS * eff_zoom, Color(0.50, 0.58, 0.68, 0.95))
		draw_circle(rb_center, 15.0 * eff_zoom, Color(0.13, 0.20, 0.18, 0.95))

	# 5. Repair Stations (Green Dots)
	for st: Vector2 in _repair_stations:
		if st.x < c_min_x or st.x > c_max_x or st.y < c_min_z or st.y > c_max_z:
			continue
		var sp: Vector2 = _world_to_map(st, player_xz, cos_a, sin_a, center, eff_zoom)
		draw_circle(sp, 3.8, Color(0.16, 0.92, 0.50, 1.0))

	# 5b. Player Coastal Safehouse (Cyan House Icon) & Police HQ (Navy Badge)
	var home_xz: Vector2 = WorldMapData.get_player_house_xz()
	if home_xz.x >= c_min_x and home_xz.x <= c_max_x and home_xz.y >= c_min_z and home_xz.y <= c_max_z:
		var home_p: Vector2 = _world_to_map(home_xz, player_xz, cos_a, sin_a, center, eff_zoom)
		var home_poly := PackedVector2Array([
			home_p + Vector2(0.0, -6.0),
			home_p + Vector2(5.0, -1.0),
			home_p + Vector2(3.8, 4.8),
			home_p + Vector2(-3.8, 4.8),
			home_p + Vector2(-5.0, -1.0)
		])
		draw_colored_polygon(home_poly, Color(0.24, 0.90, 1.0, 1.0))

	var pol_hq_xz: Vector2 = WorldMapData.get_police_station_xz()
	if pol_hq_xz.x >= c_min_x and pol_hq_xz.x <= c_max_x and pol_hq_xz.y >= c_min_z and pol_hq_xz.y <= c_max_z:
		var pol_hq_p: Vector2 = _world_to_map(pol_hq_xz, player_xz, cos_a, sin_a, center, eff_zoom)
		draw_rect(Rect2(pol_hq_p - Vector2(4.8, 4.8), Vector2(9.6, 9.6)), Color(1.0, 1.0, 1.0, 0.92), true)
		draw_rect(Rect2(pol_hq_p - Vector2(3.6, 3.6), Vector2(7.2, 7.2)), Color(0.10, 0.28, 0.72, 1.0), true)
		draw_rect(Rect2(pol_hq_p - Vector2(3.6, 3.6), Vector2(3.6, 2.2)), Color(1.0, 0.18, 0.18, 1.0), true)
		draw_rect(Rect2(pol_hq_p - Vector2(0.0, 3.6), Vector2(3.6, 2.2)), Color(0.20, 0.68, 1.0, 1.0), true)

	# 6. Stunt Ramps (Orange Dots)
	for rm: Vector2 in _stunt_ramps:
		if rm.x < c_min_x or rm.x > c_max_x or rm.y < c_min_z or rm.y > c_max_z:
			continue
		var rp: Vector2 = _world_to_map(rm, player_xz, cos_a, sin_a, center, eff_zoom)
		draw_circle(rp, 3.0, Color(0.98, 0.48, 0.14, 1.0))

	# 7. Civilian Traffic Dots
	for tr: Vector2 in traffic_positions:
		if tr.length() > 8000.0:
			continue
		var tp: Vector2 = _world_to_map(tr, player_xz, cos_a, sin_a, center, eff_zoom)
		draw_circle(tp, 2.4, Color(0.82, 0.88, 0.94, 0.72))

	# 8. Roadblock Warning Bar
	for rb: Vector2 in roadblock_positions:
		var rbp: Vector2 = _world_to_map(rb, player_xz, cos_a, sin_a, center, eff_zoom)
		draw_rect(Rect2(rbp - Vector2(6.0, 2.8), Vector2(12.0, 5.6)), Color(1.0, 0.42, 0.08, 1.0), true)

	# 9. Police Cruisers (Flashing Red/Blue)
	var flash_red: bool = (Time.get_ticks_msec() / 160) % 2 == 0
	var pol_col: Color = Color(1.0, 0.14, 0.18, 1.0) if flash_red else Color(0.16, 0.58, 1.0, 1.0)
	for pol: Vector2 in police_positions:
		if pol.length() > 8000.0:
			continue
		var pp: Vector2 = _world_to_map(pol, player_xz, cos_a, sin_a, center, eff_zoom)
		draw_circle(pp, 5.8, Color(1.0, 1.0, 1.0, 0.92))
		draw_circle(pp, 4.4, pol_col)

	# 9b. Active AI Race Opponents
	for rc: Vector2 in racer_positions:
		if rc.length() > 8000.0:
			continue
		var rcp: Vector2 = _world_to_map(rc, player_xz, cos_a, sin_a, center, eff_zoom)
		draw_circle(rcp, 5.0, Color(1.0, 1.0, 1.0, 0.95))
		draw_circle(rcp, 3.6, Color(1.0, 0.34, 0.14, 1.0))

	# 10. Mission GPS Line (Bright Cyan) & Beacon (Gold)
	if mission_target != Vector2.INF:
		var mp: Vector2 = _world_to_map(mission_target, player_xz, cos_a, sin_a, center, eff_zoom)
		draw_line(center, mp, Color(0.22, 0.80, 1.0, 0.92), 2.8, true)
		draw_circle(mp, 5.5, Color(0.99, 0.82, 0.18, 1.0))

	# 10b. Parked Player Vehicle Marker (when walking on foot)
	if is_on_foot and target_car != null:
		var car_p: Vector2 = _world_to_map(Vector2(target_car.global_position.x, target_car.global_position.z), player_xz, cos_a, sin_a, center, eff_zoom)
		draw_rect(Rect2(car_p - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), Color(1.0, 1.0, 1.0, 0.95), true)
		draw_rect(Rect2(car_p - Vector2(3.6, 3.6), Vector2(7.2, 7.2)), Color(0.16, 0.86, 1.0, 1.0), true)

	# 11. Player Arrow (Crisp Dark-Outlined White Arrow)
	var arrow_out := PackedVector2Array([
		center + Vector2(0.0, -9.5),
		center + Vector2(6.8, 7.2),
		center + Vector2(0.0, 3.4),
		center + Vector2(-6.8, 7.2)
	])
	draw_colored_polygon(arrow_out, Color(0.06, 0.12, 0.20, 0.92))
	var arrow := PackedVector2Array([
		center + Vector2(0.0, -7.8),
		center + Vector2(5.4, 5.8),
		center + Vector2(0.0, 2.6),
		center + Vector2(-5.4, 5.8)
	])
	draw_colored_polygon(arrow, Color(1.0, 1.0, 1.0, 1.0))

	# 12. Compass North (-Z) Badge ("N" inside dark circular pill)
	var n_dir: Vector2 = Vector2(sin_a, -cos_a).normalized()
	var n_dist: float = (rad - 15.0) if circular_mode else (minf(size.x, size.y) * 0.44)
	var n_pos: Vector2 = center + n_dir * n_dist
	draw_circle(n_pos, 9.0, Color(0.07, 0.10, 0.15, 0.92))
	draw_arc(n_pos, 9.0, 0.0, TAU, 24, Color(0.98, 0.82, 0.24, 0.88), 1.4, true)
	var fnt: Font = ThemeDB.fallback_font
	if fnt != null:
		draw_string(fnt, n_pos + Vector2(-4.2, 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.98, 0.96, 0.92, 1.0))

	# 13. Subtle Bottom Clock Pill + Circular Rim (Fasa U1)
	if circular_mode:
		var t_dict: Dictionary = Time.get_time_dict_from_system()
		var t_str: String = "%02d:%02d" % [int(t_dict.get("hour", 0)), int(t_dict.get("minute", 0))]
		var pill_w: float = 44.0
		var pill_h: float = 16.0
		var pill_rect := Rect2(center.x - pill_w * 0.5, size.y - pill_h - 8.0, pill_w, pill_h)
		draw_rect(pill_rect, Color(0.05, 0.08, 0.12, 0.82), true)
		if fnt != null:
			draw_string(fnt, Vector2(pill_rect.position.x + 6.5, pill_rect.position.y + 12.0), t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.90, 0.94, 0.98, 0.95))
		draw_arc(center, maxf(rad - 1.5, 4.0), 0.0, TAU, 64, Color(0.76, 0.84, 0.92, 0.52), 2.5, true)
