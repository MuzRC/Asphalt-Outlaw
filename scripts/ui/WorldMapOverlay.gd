extends Control
class_name WorldMapOverlay

var target_car: Node3D
var police_positions: Array[Vector2] = []
var mission_markers: Array[Dictionary] = []
var crate_positions: Array[Vector2] = []
var active_target: Vector2 = Vector2.INF

var _road_segments: Array[Dictionary] = []
var _repair_stations: Array[Vector2] = []
var _stunt_ramps: Array[Vector2] = []
var _industrial_rect: Rect2


func _ready() -> void:
	clip_contents = true
	_road_segments = WorldMapData.get_road_segments()
	_repair_stations = WorldMapData.get_repair_stations()
	_stunt_ramps = WorldMapData.get_stunt_ramps()
	_industrial_rect = WorldMapData.get_industrial_pad_rect()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _to_canvas(world_xz: Vector2, map_rect: Rect2) -> Vector2:
	var half: float = WorldMapData.ISLAND_HALF_SIZE + 30.0
	var nx: float = (world_xz.x + half) / (half * 2.0)
	var ny: float = (world_xz.y + half) / (half * 2.0)
	return Vector2(map_rect.position.x + nx * map_rect.size.x, map_rect.position.y + ny * map_rect.size.y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.11, 0.21, 1.0), true)

	var side: float = minf(size.x, size.y) - 16.0
	var map_rect := Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))
	var scale_px: float = side / ((WorldMapData.ISLAND_HALF_SIZE + 30.0) * 2.0)

	# Island landmass
	var h: float = WorldMapData.ISLAND_HALF_SIZE
	var p_tl: Vector2 = _to_canvas(Vector2(-h, -h), map_rect)
	var p_br: Vector2 = _to_canvas(Vector2(h, h), map_rect)
	draw_rect(Rect2(p_tl, p_br - p_tl), Color(0.11, 0.18, 0.15, 1.0), true)

	# Industrial Dockyard Pad
	var r: Rect2 = _industrial_rect
	var i_tl: Vector2 = _to_canvas(r.position, map_rect)
	var i_br: Vector2 = _to_canvas(r.end, map_rect)
	draw_rect(Rect2(i_tl, i_br - i_tl), Color(0.24, 0.26, 0.30, 1.0), true)

	# Road Network
	for seg: Dictionary in _road_segments:
		var pa: Vector2 = _to_canvas(seg["a"], map_rect)
		var pb: Vector2 = _to_canvas(seg["b"], map_rect)
		var rw: float = maxf(float(seg["w"]) * scale_px, 2.2)
		var kind_str: String = str(seg["kind"])
		var col := Color(0.50, 0.56, 0.66, 1.0)
		if kind_str == "coastal":
			col = Color(0.56, 0.72, 0.86, 1.0)
		elif kind_str == "touge":
			col = Color(0.86, 0.54, 0.22, 1.0)
		draw_line(pa, pb, col, rw, true)

	# Central Roundabout
	var rb_c: Vector2 = _to_canvas(Vector2.ZERO, map_rect)
	draw_circle(rb_c, WorldMapData.ROUNDABOUT_RADIUS * scale_px, Color(0.54, 0.60, 0.70, 1.0))
	draw_circle(rb_c, 15.0 * scale_px, Color(0.14, 0.22, 0.18, 1.0))

	# Uncollected Hidden Crates (Small Gold Squares)
	for cr: Vector2 in crate_positions:
		var cp: Vector2 = _to_canvas(cr, map_rect)
		draw_rect(Rect2(cp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.99, 0.82, 0.16, 0.90), true)

	# Repair Stations (Green)
	for st: Vector2 in _repair_stations:
		draw_circle(_to_canvas(st, map_rect), 6.0, Color(0.14, 0.94, 0.48, 1.0))

	# Mission Start Beacons
	for m: Dictionary in mission_markers:
		var mp: Vector2 = _to_canvas(m["pos"], map_rect)
		var mc: Color = m["color"]
		draw_circle(mp, 6.5, Color(1.0, 1.0, 1.0, 0.9))
		draw_circle(mp, 4.8, mc)

	# Police Cruisers
	for pol: Vector2 in police_positions:
		if pol.length() > 1200.0:
			continue
		draw_circle(_to_canvas(pol, map_rect), 5.0, Color(1.0, 0.18, 0.22, 1.0))

	# Active Mission GPS Target
	if active_target != Vector2.INF:
		var tp: Vector2 = _to_canvas(active_target, map_rect)
		draw_circle(tp, 8.0, Color(0.99, 0.84, 0.18, 0.95))

	# Player Arrow
	if target_car != null:
		var p3: Vector3 = target_car.global_position
		var pc: Vector2 = _to_canvas(Vector2(p3.x, p3.z), map_rect)
		var yaw: float = target_car.global_rotation.y
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var right := Vector2(cos(yaw), -sin(yaw))
		var arrow := PackedVector2Array([
			pc + fwd * 10.0,
			pc - fwd * 6.0 + right * 6.5,
			pc - fwd * 2.5,
			pc - fwd * 6.0 - right * 6.5
		])
		draw_colored_polygon(arrow, Color(1.0, 1.0, 1.0, 1.0))
