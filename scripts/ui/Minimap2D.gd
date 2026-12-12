extends Control
class_name Minimap2D

@export var zoom_scale: float = 0.26 # pixels per world meter

var target_car: Node3D
var tracking_node: Node3D = null
var is_on_foot: bool = false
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
	_road_segments = WorldMapData.get_road_segments()
	_repair_stations = WorldMapData.get_repair_stations()
	_stunt_ramps = WorldMapData.get_stunt_ramps()
	_industrial_rect = WorldMapData.get_industrial_pad_rect()
	_port_rect = WorldMapData.get_port_pad_rect()
	_airstrip_rect = WorldMapData.get_airstrip_rect()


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


func _world_to_map(world_xz: Vector2, player_xz: Vector2, cos_a: float, sin_a: float, center: Vector2) -> Vector2:
	var rel: Vector2 = world_xz - player_xz
	var rx: float = rel.x * cos_a - rel.y * sin_a
	var ry: float = rel.x * sin_a + rel.y * cos_a
	return center + Vector2(rx, ry) * zoom_scale


func _draw_world_rect(r: Rect2, col: Color, player_xz: Vector2, cos_a: float, sin_a: float, center: Vector2) -> void:
	var pts := PackedVector2Array([
		_world_to_map(Vector2(r.position.x, r.position.y), player_xz, cos_a, sin_a, center),
		_world_to_map(Vector2(r.end.x, r.position.y), player_xz, cos_a, sin_a, center),
		_world_to_map(Vector2(r.end.x, r.end.y), player_xz, cos_a, sin_a, center),
		_world_to_map(Vector2(r.position.x, r.end.y), player_xz, cos_a, sin_a, center)
	])
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var center: Vector2 = size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.11, 0.21, 0.92), true)

	var active_node: Node3D = tracking_node if tracking_node != null else target_car
	if active_node == null:
		return

	var p3: Vector3 = active_node.global_position
	var player_xz := Vector2(p3.x, p3.z)
	var yaw: float = active_node.global_rotation.y
	var cos_a: float = cos(yaw)
	var sin_a: float = sin(yaw)

	# 1. 4 km x 1 km Elongated Island Landmass Polygon
	var island_rect := Rect2(
		WorldMapData.MAP_MIN_X,
		WorldMapData.MAP_MIN_Z,
		WorldMapData.MAP_MAX_X - WorldMapData.MAP_MIN_X,
		WorldMapData.MAP_MAX_Z - WorldMapData.MAP_MIN_Z
	)
	_draw_world_rect(island_rect, Color(0.11, 0.17, 0.15, 0.95), player_xz, cos_a, sin_a, center)

	# 2. Zone Concrete Pads (Port Yard, Bandar Dockyard, Airstrip Runway)
	_draw_world_rect(_port_rect, Color(0.22, 0.24, 0.29, 0.95), player_xz, cos_a, sin_a, center)
	_draw_world_rect(_industrial_rect, Color(0.22, 0.24, 0.28, 0.95), player_xz, cos_a, sin_a, center)
	_draw_world_rect(_airstrip_rect, Color(0.26, 0.28, 0.32, 0.95), player_xz, cos_a, sin_a, center)

	# 3. Road Network
	for seg: Dictionary in _road_segments:
		var seg_a: Vector2 = seg["a"]
		var seg_b: Vector2 = seg["b"]
		var pa: Vector2 = _world_to_map(seg_a, player_xz, cos_a, sin_a, center)
		var pb: Vector2 = _world_to_map(seg_b, player_xz, cos_a, sin_a, center)
		var road_w: float = maxf(float(seg["w"]) * zoom_scale, 2.5)
		var kind_str: String = str(seg["kind"])
		var col := Color(0.48, 0.54, 0.64, 0.95)
		if kind_str == "coastal":
			col = Color(0.55, 0.68, 0.82, 0.95)
		elif kind_str == "touge":
			col = Color(0.84, 0.54, 0.24, 0.95)
		elif kind_str == "rural":
			col = Color(0.62, 0.58, 0.46, 0.95)
		draw_line(pa, pb, col, road_w, true)

	# 4. Central Roundabout Ring
	var rb_center: Vector2 = _world_to_map(Vector2.ZERO, player_xz, cos_a, sin_a, center)
	draw_circle(rb_center, WorldMapData.ROUNDABOUT_RADIUS * zoom_scale, Color(0.52, 0.58, 0.68, 0.95))
	draw_circle(rb_center, 15.0 * zoom_scale, Color(0.14, 0.22, 0.18, 0.95))

	# 5. Repair Stations (Green Dots)
	for st: Vector2 in _repair_stations:
		var sp: Vector2 = _world_to_map(st, player_xz, cos_a, sin_a, center)
		draw_circle(sp, 4.2, Color(0.14, 0.92, 0.48, 1.0))

	# 5b. Player Coastal Safehouse (Cyan House Icon) & Police HQ (Navy Badge)
	var home_p: Vector2 = _world_to_map(WorldMapData.get_player_house_xz(), player_xz, cos_a, sin_a, center)
	var home_poly := PackedVector2Array([
		home_p + Vector2(0.0, -6.5),
		home_p + Vector2(5.5, -1.0),
		home_p + Vector2(4.2, 5.2),
		home_p + Vector2(-4.2, 5.2),
		home_p + Vector2(-5.5, -1.0)
	])
	draw_colored_polygon(home_poly, Color(0.24, 0.90, 1.0, 1.0))

	var pol_hq_p: Vector2 = _world_to_map(WorldMapData.get_police_station_xz(), player_xz, cos_a, sin_a, center)
	draw_rect(Rect2(pol_hq_p - Vector2(5.2, 5.2), Vector2(10.4, 10.4)), Color(1.0, 1.0, 1.0, 0.92), true)
	draw_rect(Rect2(pol_hq_p - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color(0.10, 0.28, 0.72, 1.0), true)
	draw_rect(Rect2(pol_hq_p - Vector2(4.0, 4.0), Vector2(4.0, 2.4)), Color(1.0, 0.18, 0.18, 1.0), true)
	draw_rect(Rect2(pol_hq_p - Vector2(0.0, 4.0), Vector2(4.0, 2.4)), Color(0.20, 0.68, 1.0, 1.0), true)

	# 6. Stunt Ramps (Orange Dots)
	for rm: Vector2 in _stunt_ramps:
		var rp: Vector2 = _world_to_map(rm, player_xz, cos_a, sin_a, center)
		draw_circle(rp, 3.2, Color(0.98, 0.48, 0.14, 1.0))

	# 7. Civilian Traffic Dots (skip inactive units parked at 9000,9000)
	for tr: Vector2 in traffic_positions:
		if tr.length() > 8000.0:
			continue
		var tp: Vector2 = _world_to_map(tr, player_xz, cos_a, sin_a, center)
		draw_circle(tp, 2.6, Color(0.80, 0.85, 0.92, 0.72))

	# 8. Roadblock Warning Bar
	for rb: Vector2 in roadblock_positions:
		var rbp: Vector2 = _world_to_map(rb, player_xz, cos_a, sin_a, center)
		draw_rect(Rect2(rbp - Vector2(6.5, 3.0), Vector2(13.0, 6.0)), Color(1.0, 0.42, 0.08, 1.0), true)

	# 9. Police Cruisers (Flashing Red/Blue)
	var flash_red: bool = (Time.get_ticks_msec() / 160) % 2 == 0
	var pol_col: Color = Color(1.0, 0.14, 0.18, 1.0) if flash_red else Color(0.16, 0.58, 1.0, 1.0)
	for pol: Vector2 in police_positions:
		if pol.length() > 8000.0:
			continue
		var pp: Vector2 = _world_to_map(pol, player_xz, cos_a, sin_a, center)
		draw_circle(pp, 6.2, Color(1.0, 1.0, 1.0, 0.92))
		draw_circle(pp, 4.8, pol_col)

	# 9b. Active AI Race Opponents (Bright Cyan/Orange Outlined Dots)
	for rc: Vector2 in racer_positions:
		if rc.length() > 8000.0:
			continue
		var rcp: Vector2 = _world_to_map(rc, player_xz, cos_a, sin_a, center)
		draw_circle(rcp, 5.4, Color(1.0, 1.0, 1.0, 0.95))
		draw_circle(rcp, 3.9, Color(1.0, 0.34, 0.14, 1.0))

	# 10. Mission GPS Line & Beacon
	if mission_target != Vector2.INF:
		var mp: Vector2 = _world_to_map(mission_target, player_xz, cos_a, sin_a, center)
		draw_line(center, mp, Color(0.99, 0.82, 0.18, 0.85), 2.0, true)
		draw_circle(mp, 5.5, Color(0.99, 0.82, 0.18, 1.0))

	# 10b. Parked Player Vehicle Marker (when walking on foot)
	if is_on_foot and target_car != null:
		var car_p: Vector2 = _world_to_map(Vector2(target_car.global_position.x, target_car.global_position.z), player_xz, cos_a, sin_a, center)
		draw_rect(Rect2(car_p - Vector2(5.2, 5.2), Vector2(10.4, 10.4)), Color(1.0, 1.0, 1.0, 0.95), true)
		draw_rect(Rect2(car_p - Vector2(3.8, 3.8), Vector2(7.6, 7.6)), Color(0.16, 0.86, 1.0, 1.0), true)

	# 11. Player Arrow
	var arrow := PackedVector2Array([
		center + Vector2(0.0, -8.5),
		center + Vector2(6.0, 6.5),
		center + Vector2(0.0, 3.0),
		center + Vector2(-6.0, 6.5)
	])
	draw_colored_polygon(arrow, Color(1.0, 1.0, 1.0, 1.0))

	# Compass North (-Z) Gold Diamond
	var n_dir: Vector2 = Vector2(sin_a, -cos_a).normalized()
	var n_pos: Vector2 = center + n_dir * (minf(size.x, size.y) * 0.44)
	var n_diamond := PackedVector2Array([
		n_pos + Vector2(0.0, -4.5),
		n_pos + Vector2(3.5, 0.0),
		n_pos + Vector2(0.0, 4.5),
		n_pos + Vector2(-3.5, 0.0)
	])
	draw_colored_polygon(n_diamond, Color(0.99, 0.82, 0.22, 0.92))
