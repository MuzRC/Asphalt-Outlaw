extends RefCounted

# Modular 3D Zone Builders for the 16 South Island Zones (Rows B & P).
# Phase M1 Foundation: South Bay waterfront skyline/port/resorts, South Peninsula cliffs,
# Endurance Circuit apron (P7/P8), coastal palm avenues & boulevard lighting via MultiMesh.
# Kept intentionally without class_name for clean .pck hot-loading via preload().

const SOUTH_ROAD_XS: Array[float] = [-3420.0, -2420.0, -1420.0, -420.0, 0.0, 420.0, 1500.0, 2420.0, 3420.0, 4420.0]
const SOUTH_ROAD_ZS: Array[float] = [920.0, 1380.0, 1860.0, 2320.0, 2740.0]


static func _is_clear(x: float, z: float, margin: float, repairs: Array[Vector2]) -> bool:
	for rx: float in SOUTH_ROAD_XS:
		if absf(x - rx) < margin:
			return false
	for rz: float in SOUTH_ROAD_ZS:
		if absf(z - rz) < margin:
			return false
	for rp: Vector2 in repairs:
		if absf(x - rp.x) < margin + 26.0 and absf(z - rp.y) < margin + 24.0:
			return false
	return true


static func build_zone(builder: Node3D, row_tag: String, col_idx: int, min_x: float, max_x: float, min_z: float, max_z: float, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (73000 if row_tag == "B" else 74000) + col_idx * 101
	var repairs: Array[Vector2] = WorldMapData.get_repair_stations()

	if row_tag == "B":
		_build_south_bay_chunk(builder, col_idx, min_x, max_x, min_z, max_z, rng, repairs, root)
	else:
		_build_south_peninsula_chunk(builder, col_idx, min_x, max_x, min_z, max_z, rng, repairs, root)


static func _build_south_bay_chunk(
	builder: Node3D, col_idx: int, min_x: float, max_x: float, min_z: float, max_z: float,
	rng: RandomNumberGenerator, repairs: Array[Vector2], root: Node3D
) -> void:
	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var awning_xforms: Array[Transform3D] = []
	var awning_cols: Array[Color] = []
	var poles: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	var tree_pts: Array[Vector3] = []

	var urban_palette: Array[Color] = [
		Color(0.62, 0.72, 0.84), Color(0.76, 0.80, 0.86), Color(0.54, 0.68, 0.78), Color(0.86, 0.84, 0.78)
	]
	var accent_palette: Array[Color] = [
		Color(0.14, 0.76, 0.88), Color(0.96, 0.50, 0.18), Color(0.20, 0.82, 0.54), Color(0.94, 0.76, 0.18)
	]

	# 1. Themed District Blocks (West=Port/Logistics, Center=South Bay Skyline, East=Waterfront Resort)
	var row_zs: Array[float] = [1150.0, 1620.0]
	var col_offs: Array[float] = [210.0, 420.0, 640.0, 820.0]
	for rz: float in row_zs:
		for ox: float in col_offs:
			var bx: float = clampf(min_x + ox + rng.randf_range(-18.0, 18.0), -3340.0, 4340.0)
			var bz: float = rz + rng.randf_range(-28.0, 28.0)
			if not _is_clear(bx, bz, 44.0, repairs):
				continue

			if col_idx <= 2:
				# South Logistics & Port Warehouses
				var fw: float = rng.randf_range(44.0, 64.0)
				var fd: float = rng.randf_range(24.0, 34.0)
				var fh: float = rng.randf_range(10.0, 14.0)
				wall_xforms.append(Transform3D(Basis().scaled(Vector3(fw, fh, fd)), Vector3(bx, fh * 0.5, bz)))
				wall_cols.append(Color(0.36, 0.42, 0.48))
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(fw + 2.0, 1.1, fd + 2.0)), Vector3(bx, fh + 0.55, bz)))
				roof_cols.append(Color(0.20, 0.28, 0.36))
				builder.add_collider_only(Vector3(fw, fh, fd), Vector3(bx, fh * 0.5, bz), root)
			elif col_idx <= 5:
				# South Bay Modern Waterfront Towers
				var tw: float = rng.randf_range(22.0, 32.0)
				var td: float = rng.randf_range(22.0, 30.0)
				var th: float = rng.randf_range(18.0, 42.0)
				var col: Color = urban_palette[rng.randi() % urban_palette.size()]
				wall_xforms.append(Transform3D(Basis().scaled(Vector3(tw, th, td)), Vector3(bx, th * 0.5, bz)))
				wall_cols.append(col)
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(tw + 1.2, 1.0, td + 1.2)), Vector3(bx, th + 0.5, bz)))
				roof_cols.append(col.darkened(0.24))
				awning_xforms.append(Transform3D(Basis().scaled(Vector3(tw + 1.4, 0.7, td + 1.4)), Vector3(bx, 4.2, bz)))
				awning_cols.append(accent_palette[rng.randi() % accent_palette.size()])
				builder.add_collider_only(Vector3(tw, th, td), Vector3(bx, th * 0.5, bz), root)
			else:
				# Waterfront Resort Hotels & Villas
				var rw: float = rng.randf_range(28.0, 44.0)
				var rd: float = rng.randf_range(18.0, 26.0)
				var rh: float = rng.randf_range(9.0, 19.0)
				wall_xforms.append(Transform3D(Basis().scaled(Vector3(rw, rh, rd)), Vector3(bx, rh * 0.5, bz)))
				wall_cols.append(Color(0.92, 0.89, 0.83))
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(rw + 2.0, 1.1, rd + 2.0)), Vector3(bx, rh + 0.55, bz)))
				roof_cols.append(Color(0.18, 0.44, 0.56))
				awning_xforms.append(Transform3D(Basis().scaled(Vector3(rw * 0.78, 0.6, 2.4)), Vector3(bx, 3.6, bz - rd * 0.5 - 1.0)))
				awning_cols.append(accent_palette[rng.randi() % accent_palette.size()])
				builder.add_collider_only(Vector3(rw, rh, rd), Vector3(bx, rh * 0.5, bz), root)

	# 2. North Strait Beachfront Palm Line (Z = 895, skipping the 4 Causeway Bridge portals!)
	var tx_cur: float = maxf(min_x + 40.0, -3400.0)
	var tx_end: float = minf(max_x - 20.0, 4400.0)
	while tx_cur <= tx_end:
		var clear_bridge: bool = true
		for bx_br: float in WorldMapData.STRAIT_BRIDGE_XS:
			if absf(tx_cur - bx_br) < 28.0:
				clear_bridge = false
				break
		if clear_bridge:
			tree_pts.append(Vector3(tx_cur, 0.0, 895.0))
		tx_cur += 54.0

	if col_idx == 1:
		var zw: float = 940.0
		while zw <= 1800.0:
			tree_pts.append(Vector3(-3444.0, 0.0, zw))
			zw += 52.0
	elif col_idx == 8:
		var ze: float = 940.0
		while ze <= 1800.0:
			tree_pts.append(Vector3(4444.0, 0.0, ze))
			ze += 52.0

	for _i in range(26):
		var tx: float = rng.randf_range(maxf(min_x + 35.0, -3380.0), minf(max_x - 35.0, 4380.0))
		var tz: float = rng.randf_range(min_z + 130.0, max_z - 35.0)
		if _is_clear(tx, tz, 34.0, repairs):
			tree_pts.append(Vector3(tx, 0.0, tz))

	# 3. South Bay Coastal & Mid-Bay Boulevard Streetlamps (Z = 920 & Z = 1380)
	var lx_cur: float = maxf(min_x + 60.0, -3340.0)
	var lx_end: float = minf(max_x - 60.0, 4340.0)
	while lx_cur <= lx_end:
		if _is_clear(lx_cur, 932.0, 14.0, repairs):
			poles.append(Transform3D(Basis().scaled(Vector3(0.24, 6.8, 0.24)), Vector3(lx_cur, 3.4, 932.0)))
			bulbs.append(Transform3D(Basis().scaled(Vector3(0.50, 0.24, 1.35)), Vector3(lx_cur, 6.75, 931.3)))
		if _is_clear(lx_cur, 1368.5, 14.0, repairs):
			poles.append(Transform3D(Basis().scaled(Vector3(0.24, 6.8, 0.24)), Vector3(lx_cur, 3.4, 1368.5)))
			bulbs.append(Transform3D(Basis().scaled(Vector3(0.50, 0.24, 1.35)), Vector3(lx_cur, 6.75, 1369.2)))
		lx_cur += 110.0

	builder.spawn_tree_batch(tree_pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown_palm)
	builder.build_multimesh_unit_boxes(wall_xforms, wall_cols, builder.mat_building_facade, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(awning_xforms, awning_cols, builder.mat_shop_awning, root)
	builder.build_multimesh_unit_boxes_plain(poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulbs, builder.mat_lamp_bulb, root)


static func _build_south_peninsula_chunk(
	builder: Node3D, col_idx: int, min_x: float, max_x: float, min_z: float, max_z: float,
	rng: RandomNumberGenerator, repairs: Array[Vector2], root: Node3D
) -> void:
	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var awning_xforms: Array[Transform3D] = []
	var awning_cols: Array[Color] = []
	var poles: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	var tree_pts: Array[Vector3] = []

	if col_idx >= 7:
		# P7 & P8: South Endurance Motorsport Arena Foundation (large open asphalt paddock + grandstands)
		var pad_cx: float = (min_x + max_x) * 0.5
		if col_idx == 8:
			pad_cx = 3940.0
		builder.add_visual_slab(Vector3(700.0, 0.06, 300.0), Vector3(pad_cx, 0.02, 2090.0), builder.mat_asphalt, root)
		builder.add_visual_slab(Vector3(640.0, 0.06, 240.0), Vector3(pad_cx, 0.02, 2530.0), builder.mat_concrete, root)

		var gs_xs: Array[float] = [pad_cx - 170.0, pad_cx + 170.0]
		for gx: float in gs_xs:
			wall_xforms.append(Transform3D(Basis().scaled(Vector3(110.0, 10.5, 22.0)), Vector3(gx, 5.25, 1922.0)))
			wall_cols.append(Color(0.28, 0.34, 0.42))
			awning_xforms.append(Transform3D(Basis().scaled(Vector3(116.0, 1.2, 28.0)), Vector3(gx, 12.2, 1924.0)))
			awning_cols.append(Color(0.96, 0.36, 0.12) if (col_idx == 7) else Color(0.14, 0.78, 0.90))
			builder.add_collider_only(Vector3(110.0, 10.5, 22.0), Vector3(gx, 5.25, 1922.0), root)
	else:
		# P1..P6: Coastal Cliffs, Scenic Cape Hills & Peninsula Estates
		var hill_pts: Array[Vector2] = [
			Vector2(min_x + 280.0, 2090.0),
			Vector2(max_x - 270.0, 2530.0)
		]
		for hp: Vector2 in hill_pts:
			var hx: float = clampf(hp.x + rng.randf_range(-30.0, 30.0), -3320.0, 4320.0)
			var hz: float = hp.y + rng.randf_range(-20.0, 20.0)
			var rad: float = rng.randf_range(40.0, 56.0)
			if _is_clear(hx, hz, rad + 24.0, repairs):
				builder.spawn_terraced_hill(Vector2(hx, hz), rad, rng.randf_range(26.0, 42.0), builder.mat_rock_warm, builder.mat_ridge_grass, root)

		var estate_zs: Array[float] = [2090.0, 2530.0]
		var estate_offs: Array[float] = [240.0, 520.0, 760.0]
		for ez: float in estate_zs:
			for ox: float in estate_offs:
				var bx: float = clampf(min_x + ox + rng.randf_range(-20.0, 20.0), -3340.0, 4340.0)
				var bz: float = ez + rng.randf_range(-25.0, 25.0)
				if not _is_clear(bx, bz, 44.0, repairs):
					continue
				var vw: float = rng.randf_range(18.0, 30.0)
				var vd: float = rng.randf_range(14.0, 22.0)
				var vh: float = rng.randf_range(6.5, 12.5)
				wall_xforms.append(Transform3D(Basis().scaled(Vector3(vw, vh, vd)), Vector3(bx, vh * 0.5, bz)))
				wall_cols.append(Color(0.92, 0.88, 0.80))
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(vw + 2.0, 1.0, vd + 2.0)), Vector3(bx, vh + 0.5, bz)))
				roof_cols.append(Color(0.68, 0.28, 0.18) if (col_idx % 2 == 0) else Color(0.18, 0.42, 0.52))
				builder.add_collider_only(Vector3(vw, vh, vd), Vector3(bx, vh * 0.5, bz), root)

	# Far-South Oceanfront Palm Line (Z = 2764) + West/East Coast
	var tx_cur: float = maxf(min_x + 40.0, -3400.0)
	var tx_end: float = minf(max_x - 20.0, 4400.0)
	while tx_cur <= tx_end:
		tree_pts.append(Vector3(tx_cur, 0.0, 2764.0))
		tx_cur += 52.0

	if col_idx == 1:
		var zw: float = 1860.0
		while zw <= 2720.0:
			tree_pts.append(Vector3(-3444.0, 0.0, zw))
			zw += 52.0
	elif col_idx == 8:
		var ze: float = 1860.0
		while ze <= 2720.0:
			tree_pts.append(Vector3(4444.0, 0.0, ze))
			ze += 52.0

	for _i in range(28):
		var tx: float = rng.randf_range(maxf(min_x + 35.0, -3380.0), minf(max_x - 35.0, 4380.0))
		var tz: float = rng.randf_range(min_z + 35.0, max_z - 125.0)
		if col_idx >= 7:
			continue
		if _is_clear(tx, tz, 30.0, repairs):
			tree_pts.append(Vector3(tx, 0.0, tz))

	# Streetlamps along Z = 2320
	var lx_cur: float = maxf(min_x + 60.0, -3340.0)
	var lx_end: float = minf(max_x - 60.0, 4340.0)
	while lx_cur <= lx_end:
		if _is_clear(lx_cur, 2308.5, 16.0, repairs):
			poles.append(Transform3D(Basis().scaled(Vector3(0.24, 6.6, 0.24)), Vector3(lx_cur, 3.3, 2308.5)))
			bulbs.append(Transform3D(Basis().scaled(Vector3(0.48, 0.24, 1.25)), Vector3(lx_cur, 6.55, 2309.2)))
		lx_cur += 120.0

	builder.spawn_tree_batch(tree_pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown_palm)
	builder.build_multimesh_unit_boxes(wall_xforms, wall_cols, builder.mat_building_facade, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(awning_xforms, awning_cols, builder.mat_shop_awning, root)
	builder.build_multimesh_unit_boxes_plain(poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulbs, builder.mat_lamp_bulb, root)
