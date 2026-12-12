extends RefCounted

# Modular 3D Zone Builders for the 16 Northern Expansion Zones (Rows H & M).
# Phase M1 Foundation: MultiMesh alpine ridges, timber/midland depots, roadside lamps & forests.
# Guaranteed road-corridor & repair-station clearance across every chunk.
# Kept intentionally without class_name for clean .pck hot-loading via preload().

const NORTH_ROAD_XS: Array[float] = [-3420.0, -2420.0, -1420.0, -420.0, 0.0, 420.0, 1500.0, 2420.0, 3420.0, 4420.0]
const NORTH_ROAD_ZS: Array[float] = [-3420.0, -2960.0, -2420.0, -1960.0, -1420.0]


static func _is_clear(x: float, z: float, margin: float, repairs: Array[Vector2]) -> bool:
	for rx: float in NORTH_ROAD_XS:
		if absf(x - rx) < margin:
			return false
	for rz: float in NORTH_ROAD_ZS:
		if absf(z - rz) < margin:
			return false
	for rp: Vector2 in repairs:
		if absf(x - rp.x) < margin + 26.0 and absf(z - rp.y) < margin + 24.0:
			return false
	return true


static func build_zone(builder: Node3D, row_tag: String, col_idx: int, min_x: float, max_x: float, min_z: float, max_z: float, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (71000 if row_tag == "H" else 72000) + col_idx * 97
	var repairs: Array[Vector2] = WorldMapData.get_repair_stations()

	if row_tag == "H":
		_build_highland_chunk(builder, col_idx, min_x, max_x, min_z, max_z, rng, repairs, root)
	else:
		_build_midland_chunk(builder, col_idx, min_x, max_x, min_z, max_z, rng, repairs, root)


static func _build_highland_chunk(
	builder: Node3D, col_idx: int, min_x: float, max_x: float, min_z: float, max_z: float,
	rng: RandomNumberGenerator, repairs: Array[Vector2], root: Node3D
) -> void:
	var cx: float = clampf((min_x + max_x) * 0.5, -3300.0, 4300.0)
	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var poles: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	var tree_pts: Array[Vector3] = []

	# 1. Alpine Terraced Mountain Peaks in North & South half of chunk (safe of roads)
	var peak_candidates: Array[Vector2] = [
		Vector2(min_x + 260.0, -3200.0),
		Vector2(max_x - 260.0, -3180.0),
		Vector2(min_x + 310.0, -2720.0),
		Vector2(max_x - 290.0, -2700.0)
	]
	for pc: Vector2 in peak_candidates:
		var px: float = clampf(pc.x + rng.randf_range(-40.0, 40.0), -3320.0, 4320.0)
		var pz: float = pc.y + rng.randf_range(-25.0, 25.0)
		var rad: float = rng.randf_range(44.0, 62.0)
		if _is_clear(px, pz, rad + 26.0, repairs):
			builder.spawn_terraced_hill(Vector2(px, pz), rad, rng.randf_range(38.0, 62.0), builder.mat_rock_dark, builder.mat_alpine_cap, root)

	# 2. Highland Mountain Chalets / Ranger Outposts along mid-highland corridor
	var lodge_xs: Array[float] = [cx - 210.0, cx + 210.0]
	for lx: float in lodge_xs:
		var lz: float = -2865.0 if (col_idx % 2 == 0) else -3055.0
		if _is_clear(lx, lz, 42.0, repairs):
			var lw: float = rng.randf_range(22.0, 34.0)
			var ld: float = rng.randf_range(14.0, 20.0)
			var lh: float = rng.randf_range(6.5, 10.0)
			wall_xforms.append(Transform3D(Basis().scaled(Vector3(lw, lh, ld)), Vector3(lx, lh * 0.5, lz)))
			wall_cols.append(Color(0.56, 0.42, 0.30) if (col_idx % 2 == 0) else Color(0.76, 0.78, 0.82))
			roof_xforms.append(Transform3D(Basis().scaled(Vector3(lw + 2.4, 1.2, ld + 2.4)), Vector3(lx, lh + 0.6, lz)))
			roof_cols.append(Color(0.24, 0.30, 0.38))
			roof_xforms.append(Transform3D(Basis().scaled(Vector3(lw * 0.72, 1.8, ld * 0.68)), Vector3(lx, lh + 1.9, lz)))
			roof_cols.append(Color(0.18, 0.24, 0.32))
			builder.add_collider_only(Vector3(lw, lh, ld), Vector3(lx, lh * 0.5, lz), root)

	# 3. Northern Coastal Tree Line along Z = -3444 + West/East Coast Trees
	var tx_cur: float = maxf(min_x + 40.0, -3400.0)
	var tx_end: float = minf(max_x - 20.0, 4400.0)
	while tx_cur <= tx_end:
		tree_pts.append(Vector3(tx_cur, 0.0, -3444.0))
		tx_cur += 52.0

	if col_idx == 1:
		var zw: float = -3400.0
		while zw <= -2520.0:
			tree_pts.append(Vector3(-3444.0, 0.0, zw))
			zw += 50.0
	elif col_idx == 8:
		var ze: float = -3400.0
		while ze <= -2520.0:
			tree_pts.append(Vector3(4444.0, 0.0, ze))
			ze += 50.0

	# 4. Highland Pine Forest Clusters (MultiMesh)
	for _i in range(44):
		var tx: float = rng.randf_range(maxf(min_x + 35.0, -3380.0), minf(max_x - 35.0, 4380.0))
		var tz: float = rng.randf_range(min_z + 135.0, max_z - 35.0)
		if _is_clear(tx, tz, 26.0, repairs):
			tree_pts.append(Vector3(tx, 0.0, tz))

	# 5. Highland Highway Streetlamps along Z = -2960
	var lx_cur: float = maxf(min_x + 60.0, -3340.0)
	var lx_end: float = minf(max_x - 60.0, 4340.0)
	while lx_cur <= lx_end:
		if _is_clear(lx_cur, -2948.5, 16.0, repairs):
			poles.append(Transform3D(Basis().scaled(Vector3(0.24, 6.8, 0.24)), Vector3(lx_cur, 3.4, -2948.5)))
			bulbs.append(Transform3D(Basis().scaled(Vector3(0.48, 0.24, 1.30)), Vector3(lx_cur, 6.75, -2949.2)))
		lx_cur += 120.0

	builder.spawn_tree_batch(tree_pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown_dark)
	builder.build_multimesh_unit_boxes(wall_xforms, wall_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes_plain(poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulbs, builder.mat_lamp_bulb, root)


static func _build_midland_chunk(
	builder: Node3D, col_idx: int, min_x: float, max_x: float, min_z: float, max_z: float,
	rng: RandomNumberGenerator, repairs: Array[Vector2], root: Node3D
) -> void:
	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var poles: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	var tree_pts: Array[Vector3] = []

	# 1. Rolling Midland Hills in corners of open blocks
	var hill_pts: Array[Vector2] = [
		Vector2(min_x + 280.0, -2190.0),
		Vector2(max_x - 280.0, -1730.0)
	]
	for hp: Vector2 in hill_pts:
		var hx: float = clampf(hp.x + rng.randf_range(-35.0, 35.0), -3320.0, 4320.0)
		var hz: float = hp.y + rng.randf_range(-20.0, 20.0)
		var rad: float = rng.randf_range(38.0, 52.0)
		if _is_clear(hx, hz, rad + 24.0, repairs):
			builder.spawn_terraced_hill(Vector2(hx, hz), rad, rng.randf_range(24.0, 38.0), builder.mat_rock_dark, builder.mat_ridge_grass, root)

	# 2. Timber Depots / Warehouses (West/Center) or Rural Estate Compounds (East)
	var is_industrial_side: bool = (col_idx <= 4)
	var site_zs: Array[float] = [-2190.0, -1730.0]
	var site_offs: Array[float] = [250.0, 500.0, 750.0]
	for sz: float in site_zs:
		for ox: float in site_offs:
			var bx: float = clampf(min_x + ox + rng.randf_range(-24.0, 24.0), -3340.0, 4340.0)
			var bz: float = sz + rng.randf_range(-32.0, 32.0)
			if not _is_clear(bx, bz, 44.0, repairs):
				continue
			if is_industrial_side:
				var fw: float = rng.randf_range(42.0, 62.0)
				var fd: float = rng.randf_range(22.0, 32.0)
				var fh: float = rng.randf_range(8.5, 13.0)
				wall_xforms.append(Transform3D(Basis().scaled(Vector3(fw, fh, fd)), Vector3(bx, fh * 0.5, bz)))
				wall_cols.append(Color(0.42, 0.45, 0.50) if (rng.randf() > 0.5) else Color(0.50, 0.44, 0.38))
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(fw + 2.0, 1.1, fd + 2.0)), Vector3(bx, fh + 0.55, bz)))
				roof_cols.append(Color(0.24, 0.28, 0.34))
				builder.add_collider_only(Vector3(fw, fh, fd), Vector3(bx, fh * 0.5, bz), root)
			else:
				var hw: float = rng.randf_range(14.0, 24.0)
				var hd: float = rng.randf_range(12.0, 18.0)
				var hh: float = rng.randf_range(5.2, 8.2)
				wall_xforms.append(Transform3D(Basis().scaled(Vector3(hw, hh, hd)), Vector3(bx, hh * 0.5, bz)))
				wall_cols.append(Color(0.84, 0.78, 0.68))
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(hw + 1.8, 0.95, hd + 1.8)), Vector3(bx, hh + 0.48, bz)))
				roof_cols.append(Color(0.58, 0.26, 0.18) if (col_idx % 2 == 0) else Color(0.20, 0.44, 0.30))
				builder.add_collider_only(Vector3(hw, hh, hd), Vector3(bx, hh * 0.5, bz), root)

	# 3. West / East Coastal Trees
	if col_idx == 1:
		var zw: float = -2460.0
		while zw <= -1520.0:
			tree_pts.append(Vector3(-3444.0, 0.0, zw))
			zw += 50.0
	elif col_idx == 8:
		var ze: float = -2460.0
		while ze <= -1520.0:
			tree_pts.append(Vector3(4444.0, 0.0, ze))
			ze += 50.0

	# 4. Woodland Tree Clusters
	for _i in range(42):
		var tx: float = rng.randf_range(maxf(min_x + 35.0, -3380.0), minf(max_x - 35.0, 4380.0))
		var tz: float = rng.randf_range(min_z + 35.0, max_z - 35.0)
		if _is_clear(tx, tz, 28.0, repairs):
			tree_pts.append(Vector3(tx, 0.0, tz))

	# 5. Streetlamps along Z = -1960
	var lx_cur: float = maxf(min_x + 60.0, -3340.0)
	var lx_end: float = minf(max_x - 60.0, 4340.0)
	while lx_cur <= lx_end:
		if _is_clear(lx_cur, -1948.5, 16.0, repairs):
			poles.append(Transform3D(Basis().scaled(Vector3(0.24, 6.6, 0.24)), Vector3(lx_cur, 3.3, -1948.5)))
			bulbs.append(Transform3D(Basis().scaled(Vector3(0.48, 0.24, 1.25)), Vector3(lx_cur, 6.55, -1949.2)))
		lx_cur += 120.0

	builder.spawn_tree_batch(tree_pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)
	builder.build_multimesh_unit_boxes(wall_xforms, wall_cols, builder.mat_building_facade, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes_plain(poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulbs, builder.mat_lamp_bulb, root)
