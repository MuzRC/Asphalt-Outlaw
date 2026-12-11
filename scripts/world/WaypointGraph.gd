extends RefCounted
class_name WaypointGraph

# Directed road lane graph synchronized 1:1 with WorldMapData 8 km x 2 km road network.
# Uses Malaysian Left-Hand Traffic (LHT) lane offsets, clockwise Central Roundabout,
# close-range police spawning, and fast BFS road routing across all 16 zones.

var nodes: Array[Vector2] = []
var outgoing: Dictionary = {} # int(node_idx) -> Array[int] (edge indices)
var edges: Array[Dictionary] = []
var _node_lookup: Dictionary = {} # "x,z" -> int


func _init() -> void:
	_build_graph()


func _add_node(pos: Vector2) -> int:
	var key: String = "%d,%d" % [int(round(pos.x)), int(round(pos.y))]
	if _node_lookup.has(key):
		return int(_node_lookup[key])
	var idx: int = nodes.size()
	nodes.append(pos)
	_node_lookup[key] = idx
	outgoing[idx] = []
	return idx


func _add_directed_edge(from_idx: int, to_idx: int, speed_mps: float, lane_offset: float, is_roundabout: bool = false) -> void:
	if from_idx == to_idx:
		return
	var a: Vector2 = nodes[from_idx]
	var b: Vector2 = nodes[to_idx]
	var diff: Vector2 = b - a
	var seg_len: float = diff.length()
	if seg_len < 1.0:
		return
	var dir: Vector2 = diff / seg_len
	var left_norm := Vector2(dir.y, -dir.x)
	var p0: Vector2 = a + left_norm * lane_offset
	var p1: Vector2 = b + left_norm * lane_offset

	var edge_idx: int = edges.size()
	edges.append({
		"id": edge_idx,
		"from": from_idx,
		"to": to_idx,
		"p0": p0,
		"p1": p1,
		"dir": dir,
		"len": seg_len,
		"speed": speed_mps,
		"is_roundabout": is_roundabout
	})
	var list_ref: Array = outgoing[from_idx]
	list_ref.append(edge_idx)


func _add_two_way(p_a: Vector2, p_b: Vector2, speed_mps: float, lane_offset: float = 3.5) -> void:
	var ia: int = _add_node(p_a)
	var ib: int = _add_node(p_b)
	_add_directed_edge(ia, ib, speed_mps, lane_offset, false)
	_add_directed_edge(ib, ia, speed_mps, lane_offset, false)


func _add_chain(pts: Array[Vector2], speed_mps: float, lane_offset: float) -> void:
	for i in range(pts.size() - 1):
		_add_two_way(pts[i], pts[i + 1], speed_mps, lane_offset)


func _build_graph() -> void:
	# 1. Far North Expressway (Z = -1420) & Mid-North Expressway (Z = -960)
	var north_xs: Array[float] = [-3420.0, -2420.0, -1420.0, -420.0, 0.0, 420.0, 1500.0, 2420.0, 3420.0, 4420.0]
	var fn_pts: Array[Vector2] = []
	var mn_pts: Array[Vector2] = []
	for x: float in north_xs:
		fn_pts.append(Vector2(x, -1420.0))
		mn_pts.append(Vector2(x, -960.0))
	_add_chain(fn_pts, 22.0, 4.4)
	_add_chain(mn_pts, 19.0, 3.6)

	# 2. Central-North Expressway (Z = -420, 8 km)
	var zn420_xs: Array[float] = [-3420.0, -2420.0, -1420.0, -960.0, -620.0, -420.0, 0.0, 160.0, 420.0, 760.0, 1280.0, 1500.0, 1820.0, 2160.0, 2420.0, 3420.0, 4420.0]
	var zn420_pts: Array[Vector2] = []
	for x: float in zn420_xs:
		zn420_pts.append(Vector2(x, -420.0))
	_add_chain(zn420_pts, 21.5, 4.4)

	# 3. South Coastal Highway (Z = 420, 8 km)
	var z420_xs: Array[float] = [-3420.0, -2420.0, -1420.0, -960.0, -620.0, -420.0, -160.0, 0.0, 160.0, 420.0, 760.0, 1280.0, 1500.0, 1820.0, 2160.0, 2420.0, 3420.0, 4420.0]
	var z420_pts: Array[Vector2] = []
	for x: float in z420_xs:
		z420_pts.append(Vector2(x, 420.0))
	_add_chain(z420_pts, 22.0, 4.4)

	# 4. Central East-West Spine (Z = 0, split at Central Roundabout -34..+34)
	var cw_xs: Array[float] = [-3420.0, -2420.0, -1420.0, -960.0, -620.0, -420.0, -160.0, -34.0]
	var cw_pts: Array[Vector2] = []
	for x: float in cw_xs:
		cw_pts.append(Vector2(x, 0.0))
	_add_chain(cw_pts, 16.5, 3.6)

	var ce_xs: Array[float] = [34.0, 160.0, 420.0, 760.0, 1280.0, 1500.0, 1820.0, 2160.0, 2420.0, 3420.0, 4420.0]
	var ce_pts: Array[Vector2] = []
	for x: float in ce_xs:
		ce_pts.append(Vector2(x, 0.0))
	_add_chain(ce_pts, 16.5, 3.6)

	# 5. Local South-Row Cross Avenues (Z = 180 and Z = -180)
	var z180_xs: Array[float] = [-1420.0, -960.0, -620.0, -420.0, -160.0, 0.0, 160.0, 420.0, 760.0, 1280.0, 1500.0, 1820.0, 2160.0, 2420.0]
	var z180_pts: Array[Vector2] = []
	for x: float in z180_xs:
		z180_pts.append(Vector2(x, 180.0))
	_add_chain(z180_pts, 14.0, 3.2)

	_add_chain([Vector2(-1420.0, -180.0), Vector2(-960.0, -180.0), Vector2(-620.0, -180.0)], 14.0, 3.2)
	_add_chain([Vector2(-160.0, -180.0), Vector2(0.0, -180.0), Vector2(160.0, -180.0), Vector2(420.0, -180.0)], 13.8, 3.2)
	_add_chain([Vector2(1500.0, -180.0), Vector2(1820.0, -180.0), Vector2(2160.0, -180.0), Vector2(2420.0, -180.0)], 13.5, 2.9)

	# 6. North-Row Vertical Expressways (Z: -1420 -> -960 -> -420)
	for x: float in north_xs:
		var spd: float = 20.0 if (absf(x) >= 3400.0 or absf(x) == 1420.0 or absf(x) == 420.0) else 17.0
		var off: float = 4.2 if spd >= 20.0 else 3.5
		_add_chain([Vector2(x, -1420.0), Vector2(x, -960.0), Vector2(x, -420.0)], spd, off)

	# 7. South-Row Vertical Expressways & Local Streets (Z: -420 .. +420)
	# Outer West & Far East (only cross Z = -420, 0, 420)
	var simple_ns_xs: Array[float] = [-3420.0, -2420.0, 3420.0, 4420.0]
	for x: float in simple_ns_xs:
		_add_chain([Vector2(x, -420.0), Vector2(x, 0.0), Vector2(x, 420.0)], 19.5, 4.0)

	# Full South-Row 5-point chains (-420, -180, 0, 180, 420)
	var full_south_ns: Array[Dictionary] = [
		{"x": -1420.0, "spd": 21.0, "off": 4.4},
		{"x": -960.0,  "spd": 15.0, "off": 3.5},
		{"x": -620.0,  "spd": 14.0, "off": 3.2},
		{"x": 160.0,   "spd": 14.0, "off": 3.2},
		{"x": 420.0,   "spd": 21.0, "off": 4.4},
		{"x": 1500.0,  "spd": 14.5, "off": 3.2},
		{"x": 1820.0,  "spd": 14.0, "off": 3.2},
		{"x": 2160.0,  "spd": 13.0, "off": 2.9},
		{"x": 2420.0,  "spd": 19.5, "off": 4.0}
	]
	for col: Dictionary in full_south_ns:
		var cx: float = float(col["x"])
		_add_chain([Vector2(cx, -420.0), Vector2(cx, -180.0), Vector2(cx, 0.0), Vector2(cx, 180.0), Vector2(cx, 420.0)], float(col["spd"]), float(col["off"]))

	# Bandar West Loop (X = -420, skips -180 due to Touge hills)
	_add_chain([Vector2(-420.0, -420.0), Vector2(-420.0, 0.0), Vector2(-420.0, 180.0), Vector2(-420.0, 420.0)], 20.5, 4.4)
	# Bandar West Avenue (X = -160, starts at -180)
	_add_chain([Vector2(-160.0, -180.0), Vector2(-160.0, 0.0), Vector2(-160.0, 180.0), Vector2(-160.0, 420.0)], 13.8, 3.2)
	# Bandar Central N-S Spine (X = 0, split around Roundabout)
	_add_two_way(Vector2(0.0, -420.0), Vector2(0.0, -180.0), 15.5, 3.6)
	_add_two_way(Vector2(0.0, -180.0), Vector2(0.0, -34.0), 14.5, 3.6)
	_add_two_way(Vector2(0.0, 34.0), Vector2(0.0, 180.0), 14.5, 3.6)
	_add_two_way(Vector2(0.0, 180.0), Vector2(0.0, 420.0), 15.5, 3.6)
	# Zone S4 Kawasan Lapang N-S Connectors (skip Z = -180 for airstrip)
	_add_chain([Vector2(760.0, -420.0), Vector2(760.0, 0.0), Vector2(760.0, 180.0), Vector2(760.0, 420.0)], 15.5, 3.2)
	_add_chain([Vector2(1280.0, -420.0), Vector2(1280.0, 0.0), Vector2(1280.0, 180.0), Vector2(1280.0, 420.0)], 15.5, 3.2)

	# 8. Central Roundabout Clockwise Ring (8 octant points at radius 25m)
	var rb_pts: Array[Vector2] = [
		Vector2(0.0, -25.0),
		Vector2(18.0, -18.0),
		Vector2(25.0, 0.0),
		Vector2(18.0, 18.0),
		Vector2(0.0, 25.0),
		Vector2(-18.0, 18.0),
		Vector2(-25.0, 0.0),
		Vector2(-18.0, -18.0)
	]
	var rb_ids: Array[int] = []
	for pt: Vector2 in rb_pts:
		rb_ids.append(_add_node(pt))
	for i in range(rb_ids.size()):
		var nxt: int = (i + 1) % rb_ids.size()
		_add_directed_edge(rb_ids[i], rb_ids[nxt], 11.0, 0.0, true)

	var n_sp: int = _add_node(Vector2(0.0, -34.0))
	var e_sp: int = _add_node(Vector2(34.0, 0.0))
	var s_sp: int = _add_node(Vector2(0.0, 34.0))
	var w_sp: int = _add_node(Vector2(-34.0, 0.0))

	_add_directed_edge(n_sp, rb_ids[0], 11.0, 2.2, true)
	_add_directed_edge(rb_ids[0], n_sp, 12.0, 2.2, true)
	_add_directed_edge(e_sp, rb_ids[2], 11.0, 2.2, true)
	_add_directed_edge(rb_ids[2], e_sp, 12.0, 2.2, true)
	_add_directed_edge(s_sp, rb_ids[4], 11.0, 2.2, true)
	_add_directed_edge(rb_ids[4], s_sp, 12.0, 2.2, true)
	_add_directed_edge(w_sp, rb_ids[6], 11.0, 2.2, true)
	_add_directed_edge(rb_ids[6], w_sp, 12.0, 2.2, true)


func pick_next_edge(current_edge_idx: int, rng: RandomNumberGenerator) -> int:
	if current_edge_idx < 0 or current_edge_idx >= edges.size():
		return 0
	var cur: Dictionary = edges[current_edge_idx]
	var to_node: int = int(cur["to"])
	var from_node: int = int(cur["from"])
	var candidates: Array = outgoing.get(to_node, [])
	if candidates.is_empty():
		return current_edge_idx

	var valid: Array[int] = []
	for e_var in candidates:
		var e_idx: int = int(e_var)
		var ed: Dictionary = edges[e_idx]
		if int(ed["to"]) != from_node:
			valid.append(e_idx)

	if valid.is_empty():
		return int(candidates[0])
	return valid[rng.randi() % valid.size()]


func find_spawn_on_road(target_xz: Vector2, min_dist: float, max_dist: float, rng: RandomNumberGenerator, prefer_ahead_dir: Vector2 = Vector2.ZERO) -> Dictionary:
	var best_candidates: Array[Dictionary] = []
	var fallback_candidates: Array[Dictionary] = []
	var samples: Array[float] = [0.20, 0.50, 0.80]

	for e_idx in range(edges.size()):
		var ed: Dictionary = edges[e_idx]
		if bool(ed["is_roundabout"]):
			continue
		var p0: Vector2 = ed["p0"]
		var p1: Vector2 = ed["p1"]
		var seg_len: float = float(ed["len"])
		if seg_len < 30.0:
			continue

		for t: float in samples:
			var pt: Vector2 = p0.lerp(p1, t)
			var dist: float = pt.distance_to(target_xz)
			if dist >= min_dist and dist <= max_dist:
				var entry: Dictionary = {
					"edge_idx": e_idx,
					"progress": t * seg_len,
					"pos": pt,
					"dir": ed["dir"]
				}
				if prefer_ahead_dir.length_squared() > 0.1:
					var to_pt: Vector2 = (pt - target_xz).normalized()
					if to_pt.dot(prefer_ahead_dir) > 0.15:
						best_candidates.append(entry)
					else:
						fallback_candidates.append(entry)
				else:
					best_candidates.append(entry)

	if not best_candidates.is_empty():
		return best_candidates[rng.randi() % best_candidates.size()]
	if not fallback_candidates.is_empty():
		return fallback_candidates[rng.randi() % fallback_candidates.size()]
	return {}


func find_police_spawn_near(player_xz: Vector2, min_dist: float, max_dist: float, rng: RandomNumberGenerator, avoid_positions: Array[Vector2]) -> Dictionary:
	var candidates: Array[Dictionary] = []
	var wide_candidates: Array[Dictionary] = []
	var dense_samples: Array[float] = [0.10, 0.25, 0.40, 0.55, 0.70, 0.85]

	for e_idx in range(edges.size()):
		var ed: Dictionary = edges[e_idx]
		if bool(ed["is_roundabout"]):
			continue
		var p0: Vector2 = ed["p0"]
		var p1: Vector2 = ed["p1"]
		var seg_len: float = float(ed["len"])
		if seg_len < 24.0:
			continue

		for t: float in dense_samples:
			var pt: Vector2 = p0.lerp(p1, t)
			if pt.length() < 22.0:
				continue
			var too_close: bool = false
			for ap: Vector2 in avoid_positions:
				if ap.distance_squared_to(pt) < 196.0:
					too_close = true
					break
			if too_close:
				continue

			var dist: float = pt.distance_to(player_xz)
			if dist >= min_dist and dist <= max_dist:
				candidates.append({"pos": pt, "dir": ed["dir"], "dist": dist})
			elif dist >= 22.0 and dist <= 150.0:
				wide_candidates.append({"pos": pt, "dir": ed["dir"], "dist": dist})

	if not candidates.is_empty():
		return candidates[rng.randi() % candidates.size()]
	if not wide_candidates.is_empty():
		wide_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["dist"]) < float(b["dist"])
		)
		var top_n: int = mini(wide_candidates.size(), 4)
		return wide_candidates[rng.randi() % top_n]
	return {}


func _find_nearest_node(pos: Vector2) -> int:
	var best_idx: int = 0
	var best_d2: float = 999999999.0
	for i in range(nodes.size()):
		var d2: float = nodes[i].distance_squared_to(pos)
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	return best_idx


func get_pursuit_waypoint(from_xz: Vector2, target_xz: Vector2) -> Vector2:
	if nodes.is_empty():
		return target_xz
	var start_id: int = _find_nearest_node(from_xz)
	var goal_id: int = _find_nearest_node(target_xz)
	if start_id == goal_id:
		return target_xz

	var queue: Array[int] = [start_id]
	var visited: Dictionary = {start_id: true}
	var parent: Dictionary = {}
	var head: int = 0
	var found: bool = false

	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		if cur == goal_id:
			found = true
			break
		var out_edges: Array = outgoing.get(cur, [])
		for e_var in out_edges:
			var ed: Dictionary = edges[int(e_var)]
			var nxt: int = int(ed["to"])
			if not visited.has(nxt):
				visited[nxt] = true
				parent[nxt] = cur
				queue.append(nxt)

	if not found:
		return target_xz

	var step_id: int = goal_id
	var guard: int = 0
	while parent.has(step_id) and int(parent[step_id]) != start_id and guard < 192:
		step_id = int(parent[step_id])
		guard += 1

	var start_pos: Vector2 = nodes[start_id]
	var step_pos: Vector2 = nodes[step_id]
	if from_xz.distance_to(start_pos) > 16.0 and from_xz.distance_to(start_pos) < from_xz.distance_to(step_pos):
		return start_pos
	return step_pos


func find_roadblock_spot_ahead(player_xz: Vector2, player_fwd_xz: Vector2, target_dist: float = 105.0) -> Dictionary:
	var aim_pt: Vector2 = player_xz + player_fwd_xz.normalized() * target_dist
	var best_score: float = 999999.0
	var best_result: Dictionary = {}

	for e_idx in range(edges.size()):
		var ed: Dictionary = edges[e_idx]
		if bool(ed["is_roundabout"]):
			continue
		var a: Vector2 = nodes[int(ed["from"])]
		var b: Vector2 = nodes[int(ed["to"])]
		var ab: Vector2 = b - a
		var ab_len_sq: float = ab.length_squared()
		if ab_len_sq < 400.0:
			continue
		var t: float = clampf((aim_pt - a).dot(ab) / ab_len_sq, 0.18, 0.82)
		var proj: Vector2 = a + ab * t
		var dist_from_player: float = proj.distance_to(player_xz)
		if dist_from_player < 65.0 or dist_from_player > 175.0:
			continue
		var to_proj: Vector2 = (proj - player_xz).normalized()
		if to_proj.dot(player_fwd_xz.normalized()) < 0.35:
			continue

		var dist_to_aim: float = proj.distance_to(aim_pt)
		if dist_to_aim < best_score:
			best_score = dist_to_aim
			best_result = {
				"pos": proj,
				"dir": ab.normalized()
			}

	return best_result
