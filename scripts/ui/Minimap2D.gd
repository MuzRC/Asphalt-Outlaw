extends Control
class_name Minimap2D

@export var zoom_scale: float = 0.26 # pixels per world meter

var target_car: Node3D
var _road_segments: Array[Dictionary] = []
var _repair_stations: Array[Vector2] = []
var _stunt_ramps: Array[Vector2] = []
var _industrial_rect: Rect2

# Phase 4 & 5 dynamic marker hooks
var police_positions: Array[Vector2] = []
var mission_target: Vector2 = Vector2.INF


func _ready() -> void:
	clip_contents = true
	_road_segments = WorldMapData.get_road_segments()
	_repair_stations = WorldMapData.get_repair_stations()
	_stunt_ramps = WorldMapData.get_stunt_ramps()
	_industrial_rect = WorldMapData.get_industrial_pad_rect()


func bind_vehicle(car_node: Node3D) -> void:
	target_car = car_node


# Hook for Phase 4 Police AI
func set_police_markers(positions: Array[Vector2]) -> void:
	police_positions = positions


# Hook for Phase 5 Missions
func set_mission_marker(world_xz: Vector2) -> void:
	mission_target = world_xz


func _process(_delta: float) -> void:
	if visible and target_car != null:
		queue_redraw()


func _world_to_map(world_xz: Vector2, player_xz: Vector2, cos_a: float, sin_a: float, center: Vector2) -> Vector2:
	var rel := world_xz - player_xz
	# Rotate by player's yaw so car's forward (-Z) always points UP (-Y) on minimap
	var rx := rel.x * cos_a - rel.y * sin_a
	var ry := rel.x * sin_a + rel.y * cos_a
	return center + Vector2(rx, ry) * zoom_scale


func _draw() -> void:
	var center := size * 0.5
	# Ocean backdrop
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.11, 0.21, 0.92), true)

	if target_car == null:
		return

	var p3 := target_car.global_position
	var player_xz := Vector2(p3.x, p3.z)
	var yaw := target_car.global_rotation.y
	var cos_a := cos(yaw)
	var sin_a := sin(yaw)

	# 1. Island Landmass Polygon
	var h := WorldMapData.ISLAND_HALF_SIZE
	var island_pts := PackedVector2Array([
		_world_to_map(Vector2(-h, -h), player_xz, cos_a, sin_a, center),
		_world_to_map(Vector2(h, -h), player_xz, cos_a, sin_a, center),
		_world_to_map(Vector2(h, h), player_xz, cos_a, sin_a, center),
		_world_to_map(Vector2(-h, h), player_xz, cos_a, sin_a, center)
	])
	draw_colored_polygon(island_pts, Color(0.11, 0.17, 0.15, 0.95))

	# 2. Industrial Dockyard Concrete Pad
	var r := _industrial_rect
	var ind_pts := PackedVector2Array([
		_world_to_map(Vector2(r.position.x, r.position.y), player_xz, cos_a, sin_a, center),
		_world_to_map(Vector2(r.end.x, r.position.y), player_xz, cos_a, sin_a, center),
		_world_to_map(Vector2(r.end.x, r.end.y), player_xz, cos_a, sin_a, center),
		_world_to_map(Vector2(r.position.x, r.end.y), player_xz, cos_a, sin_a, center)
	])
	draw_colored_polygon(ind_pts, Color(0.22, 0.24, 0.28, 0.95))

	# 3. Road Network
	for seg in _road_segments:
		var pa := _world_to_map(seg["a"], player_xz, cos_a, sin_a, center)
		var pb := _world_to_map(seg["b"], player_xz, cos_a, sin_a, center)
		var road_w := maxf(float(seg["w"]) * zoom_scale, 2.5)
		var col := Color(0.48, 0.54, 0.64, 0.95)
		if seg["kind"] == "coastal":
			col = Color(0.55, 0.68, 0.82, 0.95)
		elif seg["kind"] == "touge":
			col = Color(0.84, 0.54, 0.24, 0.95)
		draw_line(pa, pb, col, road_w, true)

	# 4. Central Roundabout Ring
	var rb_center := _world_to_map(Vector2.ZERO, player_xz, cos_a, sin_a, center)
	draw_circle(rb_center, WorldMapData.ROUNDABOUT_RADIUS * zoom_scale, Color(0.52, 0.58, 0.68, 0.95))
	draw_circle(rb_center, 15.0 * zoom_scale, Color(0.14, 0.22, 0.18, 0.95))

	# 5. Repair Stations (Green Dots)
	for st in _repair_stations:
		var sp := _world_to_map(st, player_xz, cos_a, sin_a, center)
		draw_circle(sp, 4.5, Color(0.14, 0.92, 0.48, 1.0))

	# 6. Stunt Ramps (Orange Dots)
	for rm in _stunt_ramps:
		var rp := _world_to_map(rm, player_xz, cos_a, sin_a, center)
		draw_circle(rp, 3.5, Color(0.98, 0.48, 0.14, 1.0))

	# 7. Police Markers (Phase 4 Hook)
	for pol in police_positions:
		var pp := _world_to_map(pol, player_xz, cos_a, sin_a, center)
		draw_circle(pp, 4.5, Color(1.0, 0.18, 0.22, 1.0))

	# 8. Mission GPS Line & Beacon (Phase 5 Hook)
	if mission_target != Vector2.INF:
		var mp := _world_to_map(mission_target, player_xz, cos_a, sin_a, center)
		draw_line(center, mp, Color(0.99, 0.82, 0.18, 0.85), 2.0, true)
		draw_circle(mp, 5.5, Color(0.99, 0.82, 0.18, 1.0))

	# 9. Player Arrow (Always centered pointing UP)
	var arrow := PackedVector2Array([
		center + Vector2(0.0, -8.5),
		center + Vector2(6.0, 6.5),
		center + Vector2(0.0, 3.0),
		center + Vector2(-6.0, 6.5)
	])
	draw_colored_polygon(arrow, Color(1.0, 1.0, 1.0, 1.0))

	# Subtle Compass North 'N' indicator around border
	var n_dir := Vector2(-sin_a, -cos_a).normalized()
	var n_pos := center + n_dir * (minf(size.x, size.y) * 0.44)
	draw_circle(n_pos, 3.5, Color(0.96, 0.30, 0.24, 0.95))
