extends Control
class_name WorldMapOverlay

var target_car: Node3D
var tracking_node: Node3D = null
var is_on_foot: bool = false
var police_positions: Array[Vector2] = []
var racer_positions: Array[Vector2] = []
var mission_markers: Array[Dictionary] = []
var crate_positions: Array[Vector2] = []
var active_target: Vector2 = Vector2.INF

var _road_segments: Array[Dictionary] = []
var _repair_stations: Array[Vector2] = []
var _stunt_ramps: Array[Vector2] = []
var _industrial_rect: Rect2
var _port_rect: Rect2
var _airstrip_rect: Rect2


func _ready() -> void:
	clip_contents = true
	_road_segments = WorldMapData.get_road_segments()
	_repair_stations = WorldMapData.get_repair_stations()
	_stunt_ramps = WorldMapData.get_stunt_ramps()
	_industrial_rect = WorldMapData.get_industrial_pad_rect()
	_port_rect = WorldMapData.get_port_pad_rect()
	_airstrip_rect = WorldMapData.get_airstrip_rect()


func set_tracking_node(node: Node3D, on_foot_mode: bool) -> void:
	tracking_node = node if node != null else target_car
	is_on_foot = on_foot_mode


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _to_canvas(world_xz: Vector2, map_rect: Rect2, min_x: float, span_x: float, min_z: float, span_z: float) -> Vector2:
	var nx: float = (world_xz.x - min_x) / span_x
	var ny: float = (world_xz.y - min_z) / span_z
	return Vector2(map_rect.position.x + nx * map_rect.size.x, map_rect.position.y + ny * map_rect.size.y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.11, 0.21, 1.0), true)

	var pad_m: float = 120.0
	var min_x: float = WorldMapData.MAP_MIN_X - pad_m
	var max_x: float = WorldMapData.MAP_MAX_X + pad_m
	var min_z: float = WorldMapData.MAP_MIN_Z - pad_m
	var max_z: float = WorldMapData.MAP_MAX_Z + pad_m
	var span_x: float = max_x - min_x
	var span_z: float = max_z - min_z

	var avail_w: float = maxf(size.x - 16.0, 64.0)
	var avail_h: float = maxf(size.y - 16.0, 64.0)
	var scale_px: float = minf(avail_w / span_x, avail_h / span_z)
	var map_w: float = span_x * scale_px
	var map_h: float = span_z * scale_px
	var map_rect := Rect2((size - Vector2(map_w, map_h)) * 0.5, Vector2(map_w, map_h))

	# 1. 8 km x 2 km Island Landmass (2 Rows x 8 Cols subtle zone tiles)
	var col_xs: Array[float] = [-3520.0, -2500.0, -1500.0, -500.0, 500.0, 1500.0, 2500.0, 3500.0, 4520.0]
	var row_zs: Array[float] = [-1520.0, -500.0, 520.0]
	for r_i in range(2):
		for c_i in range(8):
			var z_tl: Vector2 = _to_canvas(Vector2(col_xs[c_i], row_zs[r_i]), map_rect, min_x, span_x, min_z, span_z)
			var z_br: Vector2 = _to_canvas(Vector2(col_xs[c_i + 1], row_zs[r_i + 1]), map_rect, min_x, span_x, min_z, span_z)
			var alt: bool = ((r_i + c_i) % 2 == 0)
			var tile_col := Color(0.11, 0.18, 0.15, 1.0) if alt else Color(0.13, 0.20, 0.16, 1.0)
			if r_i == 1 and c_i == 2:
				tile_col = Color(0.15, 0.17, 0.20, 1.0)
			elif r_i == 1 and c_i == 3:
				tile_col = Color(0.12, 0.16, 0.20, 1.0)
			draw_rect(Rect2(z_tl, z_br - z_tl), tile_col, true)

	# 2. Port Yard, Industrial Pad & Airstrip Runway
	var pads: Array[Dictionary] = [
		{"r": _port_rect,       "col": Color(0.24, 0.27, 0.32, 1.0)},
		{"r": _industrial_rect, "col": Color(0.24, 0.26, 0.30, 1.0)},
		{"r": _airstrip_rect,   "col": Color(0.30, 0.32, 0.36, 1.0)}
	]
	for pd: Dictionary in pads:
		var r: Rect2 = pd["r"]
		var i_tl: Vector2 = _to_canvas(r.position, map_rect, min_x, span_x, min_z, span_z)
		var i_br: Vector2 = _to_canvas(r.end, map_rect, min_x, span_x, min_z, span_z)
		draw_rect(Rect2(i_tl, i_br - i_tl), pd["col"], true)

	# 3. Road Network
	for seg: Dictionary in _road_segments:
		var pa: Vector2 = _to_canvas(seg["a"], map_rect, min_x, span_x, min_z, span_z)
		var pb: Vector2 = _to_canvas(seg["b"], map_rect, min_x, span_x, min_z, span_z)
		var rw: float = maxf(float(seg["w"]) * scale_px, 1.4)
		var kind_str: String = str(seg["kind"])
		var col := Color(0.50, 0.56, 0.66, 1.0)
		if kind_str == "coastal":
			col = Color(0.56, 0.72, 0.86, 1.0)
		elif kind_str == "touge":
			col = Color(0.86, 0.54, 0.22, 1.0)
		elif kind_str == "rural":
			col = Color(0.66, 0.60, 0.46, 1.0)
		draw_line(pa, pb, col, rw, true)

	# 4. Central Roundabout
	var rb_c: Vector2 = _to_canvas(Vector2.ZERO, map_rect, min_x, span_x, min_z, span_z)
	draw_circle(rb_c, maxf(WorldMapData.ROUNDABOUT_RADIUS * scale_px, 3.0), Color(0.54, 0.60, 0.70, 1.0))
	draw_circle(rb_c, maxf(15.0 * scale_px, 1.5), Color(0.14, 0.22, 0.18, 1.0))

	# 5. Uncollected Hidden Crates
	for cr: Vector2 in crate_positions:
		var cp: Vector2 = _to_canvas(cr, map_rect, min_x, span_x, min_z, span_z)
		draw_rect(Rect2(cp - Vector2(2.2, 2.2), Vector2(4.4, 4.4)), Color(0.99, 0.82, 0.16, 0.90), true)

	# 6. Repair Stations (Green)
	for st: Vector2 in _repair_stations:
		draw_circle(_to_canvas(st, map_rect, min_x, span_x, min_z, span_z), 4.2, Color(0.14, 0.94, 0.48, 1.0))

	# 6b. Player Coastal Safehouse & City Police HQ
	var home_mp: Vector2 = _to_canvas(WorldMapData.get_player_house_xz(), map_rect, min_x, span_x, min_z, span_z)
	var home_outer := PackedVector2Array([
		home_mp + Vector2(0.0, -7.8),
		home_mp + Vector2(6.8, -1.2),
		home_mp + Vector2(5.2, 6.2),
		home_mp + Vector2(-5.2, 6.2),
		home_mp + Vector2(-6.8, -1.2)
	])
	var home_inner := PackedVector2Array([
		home_mp + Vector2(0.0, -5.8),
		home_mp + Vector2(5.0, -0.8),
		home_mp + Vector2(3.8, 4.6),
		home_mp + Vector2(-3.8, 4.6),
		home_mp + Vector2(-5.0, -0.8)
	])
	draw_colored_polygon(home_outer, Color(1.0, 1.0, 1.0, 0.95))
	draw_colored_polygon(home_inner, Color(0.20, 0.88, 1.0, 1.0))

	var pol_mp: Vector2 = _to_canvas(WorldMapData.get_police_station_xz(), map_rect, min_x, span_x, min_z, span_z)
	draw_rect(Rect2(pol_mp - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), Color(1.0, 1.0, 1.0, 0.95), true)
	draw_rect(Rect2(pol_mp - Vector2(4.6, 4.6), Vector2(9.2, 9.2)), Color(0.10, 0.26, 0.72, 1.0), true)
	draw_rect(Rect2(pol_mp - Vector2(4.6, 4.6), Vector2(4.6, 2.8)), Color(1.0, 0.18, 0.18, 1.0), true)
	draw_rect(Rect2(pol_mp - Vector2(0.0, 4.6), Vector2(4.6, 2.8)), Color(0.20, 0.68, 1.0, 1.0), true)

	# 7. Mission & AI Race Start Beacons (Distinct Diamonds for Official/Illegal Races)
	for m: Dictionary in mission_markers:
		var mp: Vector2 = _to_canvas(m["pos"], map_rect, min_x, span_x, min_z, span_z)
		var mc: Color = m["color"]
		var is_race: bool = bool(m.get("is_race", false))
		if is_race:
			var is_leg: bool = bool(m.get("is_legal", false))
			var fill_c: Color = Color(0.10, 0.94, 0.88, 1.0) if is_leg else Color(0.96, 0.18, 0.84, 1.0)
			var outer_d := PackedVector2Array([
				mp + Vector2(0.0, -7.2),
				mp + Vector2(7.2, 0.0),
				mp + Vector2(0.0, 7.2),
				mp + Vector2(-7.2, 0.0)
			])
			var inner_d := PackedVector2Array([
				mp + Vector2(0.0, -5.0),
				mp + Vector2(5.0, 0.0),
				mp + Vector2(0.0, 5.0),
				mp + Vector2(-5.0, 0.0)
			])
			draw_colored_polygon(outer_d, Color(1.0, 1.0, 1.0, 0.95))
			draw_colored_polygon(inner_d, fill_c)
		else:
			draw_circle(mp, 4.6, Color(1.0, 1.0, 1.0, 0.88))
			draw_circle(mp, 3.2, mc)

	# 7b. Active AI Race Opponents
	for rc: Vector2 in racer_positions:
		if rc.length() > 8000.0:
			continue
		var rcp: Vector2 = _to_canvas(rc, map_rect, min_x, span_x, min_z, span_z)
		draw_circle(rcp, 5.0, Color(1.0, 1.0, 1.0, 0.95))
		draw_circle(rcp, 3.6, Color(1.0, 0.36, 0.14, 1.0))

	# 8. Police Cruisers
	for pol: Vector2 in police_positions:
		if pol.length() > 8000.0:
			continue
		draw_circle(_to_canvas(pol, map_rect, min_x, span_x, min_z, span_z), 4.0, Color(1.0, 0.18, 0.22, 1.0))

	# 9. Active Mission GPS Target
	if active_target != Vector2.INF:
		var tp: Vector2 = _to_canvas(active_target, map_rect, min_x, span_x, min_z, span_z)
		draw_circle(tp, 6.2, Color(0.99, 0.84, 0.18, 0.95))

	# 9b. Parked Player Vehicle Marker (when walking on foot)
	if is_on_foot and target_car != null:
		var cp3: Vector3 = target_car.global_position
		var c_pt: Vector2 = _to_canvas(Vector2(cp3.x, cp3.z), map_rect, min_x, span_x, min_z, span_z)
		draw_rect(Rect2(c_pt - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), Color(1.0, 1.0, 1.0, 0.95), true)
		draw_rect(Rect2(c_pt - Vector2(3.6, 3.6), Vector2(7.2, 7.2)), Color(0.16, 0.86, 1.0, 1.0), true)

	# 10. Player Arrow
	var active_node: Node3D = tracking_node if tracking_node != null else target_car
	if active_node != null:
		var p3: Vector3 = active_node.global_position
		var pc: Vector2 = _to_canvas(Vector2(p3.x, p3.z), map_rect, min_x, span_x, min_z, span_z)
		var yaw: float = active_node.global_rotation.y
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var right := Vector2(cos(yaw), -sin(yaw))
		var arrow := PackedVector2Array([
			pc + fwd * 8.5,
			pc - fwd * 5.0 + right * 5.5,
			pc - fwd * 2.0,
			pc - fwd * 5.0 - right * 5.5
		])
		draw_colored_polygon(arrow, Color(1.0, 1.0, 1.0, 1.0))
