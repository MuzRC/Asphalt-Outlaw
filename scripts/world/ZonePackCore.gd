extends RefCounted

# Modular 3D Zone Builders for the 16 Core Original Zones (Rows N & S).
# All visual meshes & StaticBody3D colliders attach strictly inside `root`
# so Lazy Chunk Streaming frees 100% of GPU + PhysicsServer memory when unloaded.
# Kept intentionally without class_name for clean .pck hot-loading via preload().


static func build_zone(builder: Node3D, zone_id: String, root: Node3D) -> void:
	match zone_id:
		"S1":
			_build_s1_west_cape(builder, root)
			_add_coastal_trees_for_core(builder, root, -3520.0, -2500.0, true, true, false)
		"S2":
			_build_s2_refinery(builder, root)
			_add_coastal_trees_for_core(builder, root, -2500.0, -1500.0, true, false, false)
		"S3":
			_build_s3_port(builder, root)
			_add_coastal_trees_for_core(builder, root, -1500.0, -500.0, true, false, false)
		"S4":
			_build_s4_city_center(builder, root)
			_add_coastal_trees_for_core(builder, root, -500.0, 500.0, true, false, false)
		"S5":
			_build_s5_airfield(builder, root)
			_add_coastal_trees_for_core(builder, root, 500.0, 1500.0, true, false, false)
		"S6":
			_build_s6_village(builder, root)
			_add_coastal_trees_for_core(builder, root, 1500.0, 2500.0, true, false, false)
		"S7":
			_build_s7_resort(builder, root)
			_add_coastal_trees_for_core(builder, root, 2500.0, 3500.0, true, false, false)
		"S8":
			_build_s8_drift_park(builder, root)
			_add_coastal_trees_for_core(builder, root, 3500.0, 4520.0, true, false, true)
		"N1":
			_build_n1_dam(builder, root)
			_add_side_coast_trees(builder, root, -3444.0, -1480.0, -520.0, 9101)
		"N2":
			_build_n2_quarry(builder, root)
		"N3":
			_build_n3_industrial_north(builder, root)
		"N4":
			_build_n4_suburb(builder, root)
		"N5":
			_build_n5_estate(builder, root)
		"N6":
			_build_n6_valley_river(builder, root)
		"N7":
			_build_n7_foothills(builder, root)
		"N8":
			_build_n8_touge2(builder, root)
			_add_side_coast_trees(builder, root, 4444.0, -1480.0, -520.0, 9108)


static func _add_coastal_trees_for_core(builder: Node3D, root: Node3D, min_x: float, max_x: float, south_shore: bool, west_shore: bool, east_shore: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(min_x)) + 909
	var pts: Array[Vector3] = []

	if south_shore:
		var x_cur: float = maxf(min_x + 40.0, -3400.0)
		var x_end: float = minf(max_x - 20.0, 4400.0)
		while x_cur <= x_end:
			var clear_bridge: bool = true
			for bx: float in WorldMapData.STRAIT_BRIDGE_XS:
				if absf(x_cur - bx) < 28.0:
					clear_bridge = false
					break
			if clear_bridge:
				pts.append(Vector3(x_cur, 0.0, 444.0))
			x_cur += 50.0

	if west_shore:
		var z_w: float = -480.0
		while z_w <= 400.0:
			pts.append(Vector3(-3444.0, 0.0, z_w))
			z_w += 48.0

	if east_shore:
		var z_e: float = -480.0
		while z_e <= 400.0:
			pts.append(Vector3(4444.0, 0.0, z_e))
			z_e += 48.0

	builder.spawn_tree_batch(pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)


static func _add_side_coast_trees(builder: Node3D, root: Node3D, coast_x: float, min_z: float, max_z: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var pts: Array[Vector3] = []
	var z_cur: float = min_z
	while z_cur <= max_z:
		pts.append(Vector3(coast_x, 0.0, z_cur))
		z_cur += 48.0
	builder.spawn_tree_batch(pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)


# ==============================================================================
# ZONE S4 — CITY CENTER, ROUNDABOUT, TOUGE 1, DOCKYARD, SAFEHOUSE & POLICE HQ
# ==============================================================================
static func _build_s4_city_center(builder: Node3D, root: Node3D) -> void:
	_build_central_roundabout(builder, root)
	_build_pedestrian_sidewalks(builder, root)
	_build_zebra_crossings_multimesh(builder, root)
	_build_traffic_lights_multimesh(builder, root)
	_build_mountain_touge_pass(builder, root)
	_build_industrial_dockyard(builder, root)
	_build_urban_buildings_multimesh(builder, root)
	_build_downtown_streetlamps_multimesh(builder, root)
	_build_player_coastal_safehouse(builder, root)
	_build_police_station_hq(builder, root)


static func _build_central_roundabout(builder: Node3D, root: Node3D) -> void:
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = WorldMapData.ROUNDABOUT_RADIUS
	cyl.bottom_radius = WorldMapData.ROUNDABOUT_RADIUS
	cyl.height = 0.06
	cyl.radial_segments = 28
	disc.mesh = cyl
	disc.position = Vector3(0.0, 0.02, 0.0)
	disc.material_override = builder.mat_asphalt
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)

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
	curb_mi.material_override = builder.mat_grass
	curb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curb_body.add_child(curb_mi)
	root.add_child(curb_body)

	var obelisk := MeshInstance3D.new()
	var obox := BoxMesh.new()
	obox.size = Vector3(3.2, 16.0, 3.2)
	obelisk.mesh = obox
	obelisk.position = Vector3(0.0, 8.5, 0.0)
	obelisk.material_override = builder.mat_obelisk
	obelisk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(obelisk)


static func _append_sidewalk_pair_xforms(a: Vector2, b: Vector2, offset: float, width: float, out_walk: Array[Transform3D], out_curb: Array[Transform3D]) -> void:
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

		var curb_2d: Vector2 = mid + perp * (s * (offset - width * 0.5 + 0.14))
		var curb_b: Basis = rot_b * Basis().scaled(Vector3(0.28, 0.13, seg_len))
		out_curb.append(Transform3D(curb_b, Vector3(curb_2d.x, 0.065, curb_2d.y)))


static func _build_pedestrian_sidewalks(builder: Node3D, root: Node3D) -> void:
	var walk_xforms: Array[Transform3D] = []
	var curb_xforms: Array[Transform3D] = []

	_append_sidewalk_pair_xforms(Vector2(0.0, 42.5), Vector2(0.0, 169.5), 9.8, 3.4, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(0.0, -42.5), Vector2(0.0, -169.5), 9.8, 3.4, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(42.5, 0.0), Vector2(149.5, 0.0), 9.8, 3.4, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(-42.5, 0.0), Vector2(-149.5, 0.0), 9.8, 3.4, walk_xforms, curb_xforms)

	_append_sidewalk_pair_xforms(Vector2(-160.0, 12.5), Vector2(-160.0, 169.5), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(-160.0, -12.5), Vector2(-160.0, -169.5), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(160.0, 12.5), Vector2(160.0, 169.5), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(160.0, -12.5), Vector2(160.0, -169.5), 8.8, 3.2, walk_xforms, curb_xforms)

	_append_sidewalk_pair_xforms(Vector2(-149.5, 180.0), Vector2(-12.5, 180.0), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(12.5, 180.0), Vector2(149.5, 180.0), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(-149.5, -180.0), Vector2(-12.5, -180.0), 8.8, 3.2, walk_xforms, curb_xforms)
	_append_sidewalk_pair_xforms(Vector2(12.5, -180.0), Vector2(149.5, -180.0), 8.8, 3.2, walk_xforms, curb_xforms)

	var signs: Array[Vector2] = [
		Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(-1.0, -1.0), Vector2(1.0, -1.0)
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

	builder.build_multimesh_unit_boxes_plain(walk_xforms, builder.mat_sidewalk, root)
	builder.build_multimesh_unit_boxes_plain(curb_xforms, builder.mat_curb, root)


static func _append_zebra_crossing(center: Vector2, road_width: float, across_x: bool, out_xforms: Array[Transform3D]) -> void:
	var usable_w: float = road_width - 1.6
	var stripe_step: float = 1.35
	var count: int = maxi(int(usable_w / stripe_step), 4)
	var start_off: float = -0.5 * float(count - 1) * stripe_step

	for i in range(count):
		var off: float = start_off + float(i) * stripe_step
		if across_x:
			out_xforms.append(Transform3D(Basis().scaled(Vector3(0.68, 0.02, 3.0)), Vector3(center.x + off, 0.052, center.y)))
		else:
			out_xforms.append(Transform3D(Basis().scaled(Vector3(3.0, 0.02, 0.68)), Vector3(center.x, 0.052, center.y + off)))


static func _build_zebra_crossings_multimesh(builder: Node3D, root: Node3D) -> void:
	var xforms: Array[Transform3D] = []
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

		_append_zebra_crossing(Vector2(p.x, p.y - off_z), ns_w, true, xforms)
		_append_zebra_crossing(Vector2(p.x, p.y + off_z), ns_w, true, xforms)
		_append_zebra_crossing(Vector2(p.x - off_x, p.y), ew_w, false, xforms)
		_append_zebra_crossing(Vector2(p.x + off_x, p.y), ew_w, false, xforms)

		var stop_ns := Basis().scaled(Vector3(ns_w - 0.8, 0.02, 0.42))
		xforms.append(Transform3D(stop_ns, Vector3(p.x, 0.052, p.y - off_z - 2.3)))
		xforms.append(Transform3D(stop_ns, Vector3(p.x, 0.052, p.y + off_z + 2.3)))
		var stop_ew := Basis().scaled(Vector3(0.42, 0.02, ew_w - 0.8))
		xforms.append(Transform3D(stop_ew, Vector3(p.x - off_x - 2.3, 0.052, p.y)))
		xforms.append(Transform3D(stop_ew, Vector3(p.x + off_x + 2.3, 0.052, p.y)))

	_append_zebra_crossing(Vector2(0.0, 39.5), 16.0, true, xforms)
	_append_zebra_crossing(Vector2(0.0, -39.5), 16.0, true, xforms)
	_append_zebra_crossing(Vector2(39.5, 0.0), 16.0, false, xforms)
	_append_zebra_crossing(Vector2(-39.5, 0.0), 16.0, false, xforms)

	builder.build_multimesh_unit_boxes_plain(xforms, builder.mat_stripe_white, root)


static func _append_traffic_light_unit(
	pole_pos: Vector2, arm_dir: Vector2, is_ns_signal: bool,
	poles: Array[Transform3D], housings: Array[Transform3D],
	ns_r: Array[Transform3D], ns_y: Array[Transform3D], ns_g: Array[Transform3D],
	ew_r: Array[Transform3D], ew_y: Array[Transform3D], ew_g: Array[Transform3D]
) -> void:
	poles.append(Transform3D(Basis().scaled(Vector3(0.28, 6.2, 0.28)), Vector3(pole_pos.x, 3.1, pole_pos.y)))
	var yaw: float = atan2(-arm_dir.x, -arm_dir.y)
	var rot_b := Basis(Vector3.UP, yaw)
	var arm_mid: Vector2 = pole_pos + arm_dir * 2.1
	poles.append(Transform3D(rot_b * Basis().scaled(Vector3(0.20, 0.20, 4.2)), Vector3(arm_mid.x, 5.95, arm_mid.y)))

	var head_xz: Vector2 = pole_pos + arm_dir * 3.55
	var head_y: float = 5.45
	var face_yaw: float = 0.0 if is_ns_signal else (PI * 0.5)
	var face_b := Basis(Vector3.UP, face_yaw)
	housings.append(Transform3D(face_b * Basis().scaled(Vector3(0.54, 1.38, 0.44)), Vector3(head_xz.x, head_y, head_xz.y)))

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


static func _build_traffic_lights_multimesh(builder: Node3D, root: Node3D) -> void:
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

		_append_traffic_light_unit(Vector2(p.x - cx, p.y - cz), Vector2(1.0, 0.0), true, poles, housings, ns_r, ns_y, ns_g, ew_r, ew_y, ew_g)
		_append_traffic_light_unit(Vector2(p.x + cx, p.y + cz), Vector2(-1.0, 0.0), true, poles, housings, ns_r, ns_y, ns_g, ew_r, ew_y, ew_g)
		_append_traffic_light_unit(Vector2(p.x + cx, p.y - cz), Vector2(0.0, 1.0), false, poles, housings, ns_r, ns_y, ns_g, ew_r, ew_y, ew_g)
		_append_traffic_light_unit(Vector2(p.x - cx, p.y + cz), Vector2(0.0, -1.0), false, poles, housings, ns_r, ns_y, ns_g, ew_r, ew_y, ew_g)

	builder.build_multimesh_unit_boxes_plain(poles, builder.mat_tl_pole, root)
	builder.build_multimesh_unit_boxes_plain(housings, builder.mat_tl_housing, root)
	builder.build_multimesh_unit_boxes_plain(ns_r, builder.mat_tl_ns_red, root)
	builder.build_multimesh_unit_boxes_plain(ns_y, builder.mat_tl_ns_yellow, root)
	builder.build_multimesh_unit_boxes_plain(ns_g, builder.mat_tl_ns_green, root)
	builder.build_multimesh_unit_boxes_plain(ew_r, builder.mat_tl_ew_red, root)
	builder.build_multimesh_unit_boxes_plain(ew_y, builder.mat_tl_ew_yellow, root)
	builder.build_multimesh_unit_boxes_plain(ew_g, builder.mat_tl_ew_green, root)


static func _build_mountain_touge_pass(builder: Node3D, root: Node3D) -> void:
	var p_entry := Vector3(-180.0, 0.02, -180.0)
	var p_hp1_in := Vector3(-302.0, 14.0, -180.0)
	var p_hp1_out := Vector3(-320.0, 14.0, -198.0)
	var p_sum_in := Vector3(-320.0, 26.0, -315.0)
	var p_sum_out := Vector3(-298.0, 26.0, -335.0)
	var p_hp2_in := Vector3(-183.0, 13.0, -335.0)
	var p_hp2_out := Vector3(-165.0, 13.0, -352.0)
	var p_exit := Vector3(-165.0, 0.02, -409.5)

	builder.add_ramp_between(p_entry, p_hp1_in, 13.0, builder.mat_touge, root)
	builder.add_ramp_between(p_hp1_out, p_sum_in, 13.0, builder.mat_touge, root)
	builder.add_ramp_between(p_sum_out, p_hp2_in, 13.0, builder.mat_touge, root)
	builder.add_ramp_between(p_hp2_out, p_exit, 13.0, builder.mat_touge, root)

	builder.add_solid_box(Vector3(24.0, 1.5, 1.2), Vector3(-165.0, 0.75, -431.5), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(40.0, 14.0, 40.0), Vector3(-320.0, 7.0, -180.0), Vector3.ZERO, builder.mat_touge, false, root)
	builder.add_solid_box(Vector3(48.0, 26.0, 44.0), Vector3(-320.0, 13.0, -335.0), Vector3.ZERO, builder.mat_touge, false, root)
	builder.add_solid_box(Vector3(38.0, 13.0, 38.0), Vector3(-165.0, 6.5, -335.0), Vector3.ZERO, builder.mat_touge, false, root)

	builder.add_solid_box(Vector3(1.2, 1.4, 40.0), Vector3(-340.0, 14.7, -180.0), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(40.0, 1.4, 1.2), Vector3(-320.0, 14.7, -160.0), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(1.2, 1.4, 44.0), Vector3(-344.0, 26.7, -335.0), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(48.0, 1.4, 1.2), Vector3(-320.0, 26.7, -357.0), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(1.2, 1.4, 38.0), Vector3(-146.0, 13.7, -335.0), Vector3.ZERO, builder.mat_guardrail, false, root)

	var peaks: Array[Dictionary] = [
		{"xz": Vector2(-382.0, -384.0), "r": 24.0, "h": 42.0},
		{"xz": Vector2(-242.0, -256.0), "r": 40.0, "h": 38.0},
		{"xz": Vector2(-374.0, -258.0), "r": 30.0, "h": 44.0}
	]
	for pk: Dictionary in peaks:
		builder.spawn_terraced_hill(pk["xz"], float(pk["r"]), float(pk["h"]), builder.mat_rock_dark, builder.mat_ridge_grass, root)


static func _build_industrial_dockyard(builder: Node3D, root: Node3D) -> void:
	var pad: Rect2 = WorldMapData.get_industrial_pad_rect()
	var cx: float = pad.position.x + pad.size.x * 0.5
	var cz: float = pad.position.y + pad.size.y * 0.5
	builder.add_visual_slab(Vector3(pad.size.x, 0.06, pad.size.y), Vector3(cx, 0.02, cz), builder.mat_concrete, root)

	var container_defs: Array[Dictionary] = [
		{"pos": Vector3(210.0, 1.6, -225.0), "col": Color(0.76, 0.22, 0.16)},
		{"pos": Vector3(210.0, 1.6, -242.0), "col": Color(0.16, 0.38, 0.68)},
		{"pos": Vector3(210.0, 1.6, -259.0), "col": Color(0.84, 0.56, 0.14)},
		{"pos": Vector3(368.0, 1.6, -330.0), "col": Color(0.16, 0.50, 0.34)},
		{"pos": Vector3(368.0, 1.6, -347.0), "col": Color(0.74, 0.24, 0.18)},
		{"pos": Vector3(368.0, 1.6, -364.0), "col": Color(0.22, 0.36, 0.56)}
	]
	var c_xforms: Array[Transform3D] = []
	var c_cols: Array[Color] = []
	for cd: Dictionary in container_defs:
		var c_pos: Vector3 = cd["pos"]
		c_xforms.append(Transform3D(Basis().scaled(Vector3(12.0, 3.2, 3.4)), c_pos))
		c_cols.append(cd["col"])
		builder.add_collider_only(Vector3(12.0, 3.2, 3.4), c_pos, root)

	builder.build_multimesh_unit_boxes(c_xforms, c_cols, builder.mat_container_painted, root)
	builder.add_solid_box(Vector3(38.0, 11.0, 22.0), Vector3(325.0, 5.5, -365.0), Vector3.ZERO, builder.mat_warehouse_dark, false, root)
	builder.add_solid_box(Vector3(7.0, 0.7, 7.0), Vector3(285.0, 0.35, -285.0), Vector3.ZERO, builder.mat_stripe_yellow, false, root)

	var ramp_specs: Array[Dictionary] = [
		{"pos": Vector3(235.0, 0.96, -355.0), "rot": Vector3(14.0, 0.0, 0.0)},
		{"pos": Vector3(345.0, 0.96, -255.0), "rot": Vector3(14.0, 90.0, 0.0)},
		{"pos": Vector3(120.0, 0.85, 448.0),  "rot": Vector3(13.0, 90.0, 0.0)}
	]
	for rs: Dictionary in ramp_specs:
		builder.add_solid_box(Vector3(9.5, 0.8, 12.0), rs["pos"], rs["rot"], builder.mat_ramp, false, root)


static func _build_urban_buildings_multimesh(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	var block_centers: Array[Vector2] = [
		Vector2(-80.0, -90.0), Vector2(80.0, -90.0), Vector2(-65.0, 68.0), Vector2(80.0, 90.0),
		Vector2(-265.0, 88.0), Vector2(-265.0, -88.0), Vector2(-265.0, 285.0), Vector2(-80.0, 285.0),
		Vector2(80.0, 285.0), Vector2(265.0, 88.0), Vector2(265.0, -88.0)
	]
	var facade_palette: Array[Color] = [
		Color(0.56, 0.64, 0.76), Color(0.68, 0.62, 0.66), Color(0.52, 0.60, 0.72),
		Color(0.74, 0.68, 0.60), Color(0.58, 0.70, 0.76), Color(0.64, 0.66, 0.70)
	]
	var awning_palette: Array[Color] = [
		Color(0.92, 0.42, 0.16), Color(0.14, 0.66, 0.76), Color(0.88, 0.68, 0.16),
		Color(0.18, 0.72, 0.44), Color(0.82, 0.24, 0.36)
	]
	var billboard_palette: Array[Color] = [
		Color(0.16, 0.76, 0.96), Color(0.98, 0.54, 0.18), Color(0.24, 0.90, 0.56), Color(0.94, 0.28, 0.56)
	]
	var grid_offsets: Array[float] = [-26.0, 26.0]

	var main_xforms: Array[Transform3D] = []
	var main_cols: Array[Color] = []
	var podium_xforms: Array[Transform3D] = []
	var podium_cols: Array[Color] = []
	var crown_xforms: Array[Transform3D] = []
	var crown_cols: Array[Color] = []
	var awning_xforms: Array[Transform3D] = []
	var awning_cols: Array[Color] = []

	var roof_prop_xforms: Array[Transform3D] = []
	var roof_prop_cols: Array[Color] = []
	var beacon_xforms: Array[Transform3D] = []
	var beacon_cols: Array[Color] = []
	var shop_glass_xforms: Array[Transform3D] = []
	var shop_glass_cols: Array[Color] = []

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

				main_xforms.append(Transform3D(Basis().scaled(Vector3(bw, bh, bd)), Vector3(px, bh * 0.5, pz)))
				main_cols.append(base_col)
				podium_xforms.append(Transform3D(Basis().scaled(Vector3(bw + 0.85, 4.2, bd + 0.85)), Vector3(px, 2.1, pz)))
				podium_cols.append(base_col.darkened(0.28))
				crown_xforms.append(Transform3D(Basis().scaled(Vector3(bw + 0.65, 0.75, bd + 0.65)), Vector3(px, bh + 0.35, pz)))
				crown_cols.append(base_col.darkened(0.22))

				# Collider strictly inside Zone S4 root so it frees when S4 unloads!
				builder.add_collider_only(Vector3(bw + 0.85, bh, bd + 0.85), Vector3(px, bh * 0.5, pz), root)

				var aw_col: Color = awning_palette[rng.randi() % awning_palette.size()]
				var face_x: bool = absf(gx) >= absf(gz)
				if face_x:
					var side_x: float = signf(gx)
					awning_xforms.append(Transform3D(Basis().scaled(Vector3(1.5, 0.82, bd * 0.76)), Vector3(px + side_x * (bw * 0.5 + 0.95), 3.75, pz)))
					awning_cols.append(aw_col)
					shop_glass_xforms.append(Transform3D(Basis().scaled(Vector3(0.18, 2.55, bd * 0.70)), Vector3(px + side_x * (bw * 0.5 + 0.48), 1.55, pz)))
					shop_glass_cols.append(Color(0.96, 0.88, 0.70))
				else:
					var side_z: float = signf(gz)
					awning_xforms.append(Transform3D(Basis().scaled(Vector3(bw * 0.76, 0.82, 1.5)), Vector3(px, 3.75, pz + side_z * (bd * 0.5 + 0.95))))
					awning_cols.append(aw_col)
					shop_glass_xforms.append(Transform3D(Basis().scaled(Vector3(bw * 0.70, 2.55, 0.18)), Vector3(px, 1.55, pz + side_z * (bd * 0.5 + 0.48))))
					shop_glass_cols.append(Color(0.96, 0.88, 0.70))

				var top_y: float = bh + 0.72
				if bh >= 21.0:
					var cw: float = bw * 0.66
					var cd: float = bd * 0.66
					var ch: float = clampf(bh * 0.14, 2.4, 5.2)
					crown_xforms.append(Transform3D(Basis().scaled(Vector3(cw, ch, cd)), Vector3(px, top_y + ch * 0.5, pz)))
					crown_cols.append(base_col.darkened(0.16))
					top_y += ch

				if bh >= 22.0:
					roof_prop_xforms.append(Transform3D(Basis().scaled(Vector3(bw + 0.75, 0.55, bd + 0.75)), Vector3(px, bh * 0.55, pz)))
					roof_prop_cols.append(base_col.darkened(0.26))

				var tank_w: float = clampf(bw * 0.22, 2.6, 4.4)
				var tank_h: float = 2.2
				roof_prop_xforms.append(Transform3D(Basis().scaled(Vector3(tank_w, tank_h, tank_w)), Vector3(px + bw * 0.16, top_y + tank_h * 0.5, pz - bd * 0.16)))
				roof_prop_cols.append(Color(0.42, 0.46, 0.52))
				roof_prop_xforms.append(Transform3D(Basis().scaled(Vector3(tank_w * 0.68, 1.4, tank_w * 0.85)), Vector3(px - bw * 0.18, top_y + 0.7, pz + bd * 0.14)))
				roof_prop_cols.append(Color(0.36, 0.40, 0.46))

				if bh >= 28.0:
					var spire_h: float = 5.4 if bh >= 36.0 else 3.4
					roof_prop_xforms.append(Transform3D(Basis().scaled(Vector3(0.28, spire_h, 0.28)), Vector3(px, top_y + spire_h * 0.5, pz)))
					roof_prop_cols.append(Color(0.52, 0.56, 0.62))
					beacon_xforms.append(Transform3D(Basis().scaled(Vector3(0.75, 0.75, 0.75)), Vector3(px, top_y + spire_h + 0.35, pz)))
					beacon_cols.append(Color(1.0, 0.16, 0.14))

				if bh >= 24.0:
					var fin_col: Color = base_col.darkened(0.24)
					fin_xforms.append(Transform3D(Basis().scaled(Vector3(bw + 0.55, bh * 0.94, 1.1)), Vector3(px, bh * 0.50, pz)))
					fin_cols.append(fin_col)
					fin_xforms.append(Transform3D(Basis().scaled(Vector3(1.1, bh * 0.94, bd + 0.55)), Vector3(px, bh * 0.50, pz)))
					fin_cols.append(fin_col)

				if bh >= 30.0:
					var neon_col: Color = billboard_palette[rng.randi() % billboard_palette.size()]
					neon_xforms.append(Transform3D(Basis().scaled(Vector3(bw + 0.80, 0.36, bd + 0.80)), Vector3(px, bh + 0.74, pz)))
					neon_cols.append(neon_col)

				if bh >= 36.0:
					var hy: float = top_y + 0.08
					helipad_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 0.08, 4.4)), Vector3(px - 1.5, hy, pz)))
					helipad_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 0.08, 4.4)), Vector3(px + 1.5, hy, pz)))
					helipad_xforms.append(Transform3D(Basis().scaled(Vector3(3.4, 0.08, 0.55)), Vector3(px, hy, pz)))

				if bh >= 26.0 and rng.randf() > 0.35:
					var bb_col: Color = billboard_palette[rng.randi() % billboard_palette.size()]
					if face_x:
						var sx: float = signf(gx)
						board_xforms.append(Transform3D(Basis().scaled(Vector3(0.45, 2.8, bd * 0.64)), Vector3(px + sx * (bw * 0.46), bh - 2.2, pz)))
						board_cols.append(bb_col)
					else:
						var sz: float = signf(gz)
						board_xforms.append(Transform3D(Basis().scaled(Vector3(bw * 0.64, 2.8, 0.45)), Vector3(px, bh - 2.2, pz + sz * (bd * 0.46))))
						board_cols.append(bb_col)

	builder.build_multimesh_unit_boxes(main_xforms, main_cols, builder.mat_building_facade, root)
	builder.build_multimesh_unit_boxes(podium_xforms, podium_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes(crown_xforms, crown_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(awning_xforms, awning_cols, builder.mat_shop_awning, root)

	var med_group := Node3D.new()
	med_group.name = "BuildingDetailsMed"
	root.add_child(med_group)
	builder.build_multimesh_unit_boxes(roof_prop_xforms, roof_prop_cols, builder.mat_building_roof, med_group)
	builder.build_multimesh_unit_boxes(beacon_xforms, beacon_cols, builder.mat_beacon_red, med_group)
	builder.build_multimesh_unit_boxes(shop_glass_xforms, shop_glass_cols, builder.mat_shop_glass, med_group)

	var high_group := Node3D.new()
	high_group.name = "BuildingDetailsHigh"
	root.add_child(high_group)
	builder.build_multimesh_unit_boxes(fin_xforms, fin_cols, builder.mat_building_roof, high_group)
	builder.build_multimesh_unit_boxes(board_xforms, board_cols, builder.mat_billboard, high_group)
	builder.build_multimesh_unit_boxes(neon_xforms, neon_cols, builder.mat_neon_trim, high_group)
	builder.build_multimesh_unit_boxes_plain(helipad_xforms, builder.mat_stripe_yellow, high_group)

	builder.register_city_detail_groups(med_group, high_group, null)


static func _build_downtown_streetlamps_multimesh(builder: Node3D, root: Node3D) -> void:
	var lamp_group := Node3D.new()
	lamp_group.name = "DowntownStreetlamps"
	root.add_child(lamp_group)

	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []
	var ns_coords: Array[int] = [-340, -260, -110, -56, 56, 110, 260, 340]
	var side_signs: Array[float] = [-1.0, 1.0]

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

	builder.build_multimesh_unit_boxes_plain(pole_xforms, builder.mat_guardrail, lamp_group)
	builder.build_multimesh_unit_boxes_plain(bulb_xforms, builder.mat_lamp_bulb, lamp_group)
	builder.register_city_detail_groups(null, null, lamp_group)


static func _build_player_coastal_safehouse(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62801

	builder.add_visual_slab(Vector3(62.0, 0.08, 48.0), Vector3(334.0, 0.03, 366.0), builder.mat_sidewalk, root)
	builder.add_visual_slab(Vector3(24.0, 0.08, 36.0), Vector3(342.0, 0.035, 396.0), builder.mat_concrete, root)

	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var glass_xforms: Array[Transform3D] = []
	var glass_cols: Array[Color] = []
	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []

	var villa_dim := Vector3(24.0, 8.8, 16.0)
	var villa_pos := Vector3(320.0, 4.4, 350.0)
	wall_xforms.append(Transform3D(Basis().scaled(villa_dim), villa_pos))
	wall_cols.append(Color(0.94, 0.92, 0.87))
	builder.add_collider_only(villa_dim, villa_pos, root)

	roof_xforms.append(Transform3D(Basis().scaled(Vector3(25.4, 0.65, 17.4)), Vector3(320.0, 4.55, 350.0)))
	roof_cols.append(Color(0.36, 0.24, 0.16))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(26.6, 0.90, 19.0)), Vector3(320.0, 9.25, 351.0)))
	roof_cols.append(Color(0.20, 0.24, 0.30))
	wall_xforms.append(Transform3D(Basis().scaled(Vector3(14.0, 3.2, 10.0)), Vector3(317.0, 11.2, 348.0)))
	wall_cols.append(Color(0.90, 0.88, 0.84))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(15.6, 0.70, 11.6)), Vector3(317.0, 13.1, 348.0)))
	roof_cols.append(Color(0.18, 0.22, 0.28))

	glass_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 3.1, 0.28)), Vector3(320.0, 2.2, 358.15)))
	glass_cols.append(Color(1.0, 0.88, 0.58))
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 3.0, 0.28)), Vector3(320.0, 6.7, 358.15)))
	glass_cols.append(Color(1.0, 0.86, 0.54))
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(10.0, 2.2, 0.28)), Vector3(317.0, 11.2, 353.15)))
	glass_cols.append(Color(0.96, 0.88, 0.64))

	var back_wall := Vector3(16.0, 5.2, 1.0)
	wall_xforms.append(Transform3D(Basis().scaled(back_wall), Vector3(342.0, 2.6, 347.5)))
	wall_cols.append(Color(0.84, 0.82, 0.78))
	builder.add_collider_only(back_wall, Vector3(342.0, 2.6, 347.5), root)

	var east_wall := Vector3(1.0, 5.2, 16.0)
	wall_xforms.append(Transform3D(Basis().scaled(east_wall), Vector3(350.5, 2.6, 355.5)))
	wall_cols.append(Color(0.84, 0.82, 0.78))
	builder.add_collider_only(east_wall, Vector3(350.5, 2.6, 355.5), root)

	roof_xforms.append(Transform3D(Basis().scaled(Vector3(18.6, 0.75, 18.0)), Vector3(342.0, 5.45, 356.0)))
	roof_cols.append(Color(0.18, 0.24, 0.32))
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(16.0, 0.36, 0.25)), Vector3(342.0, 5.15, 365.1)))
	glass_cols.append(Color(0.24, 0.92, 0.98))

	var pad_ring := MeshInstance3D.new()
	var pad_cyl := CylinderMesh.new()
	pad_cyl.top_radius = 5.4
	pad_cyl.bottom_radius = 5.4
	pad_cyl.height = 0.22
	pad_cyl.radial_segments = 20
	pad_ring.mesh = pad_cyl
	pad_ring.position = Vector3(WorldMapData.PLAYER_GARAGE_PAD_XZ.x, 0.12, WorldMapData.PLAYER_GARAGE_PAD_XZ.y)
	pad_ring.material_override = builder.mat_safehouse_pad
	pad_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pad_ring)

	var pool_mi := MeshInstance3D.new()
	var pool_plane := PlaneMesh.new()
	pool_plane.size = Vector2(14.0, 8.0)
	pool_mi.mesh = pool_plane
	pool_mi.position = Vector3(316.0, 0.11, 372.0)
	pool_mi.material_override = builder.mat_water
	pool_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pool_mi)

	builder.add_solid_box(Vector3(60.0, 1.4, 0.8), Vector3(334.0, 0.7, 336.0), Vector3.ZERO, builder.mat_concrete, false, root)
	builder.add_solid_box(Vector3(0.8, 1.4, 48.0), Vector3(303.0, 0.7, 360.0), Vector3.ZERO, builder.mat_concrete, false, root)
	builder.add_solid_box(Vector3(0.8, 1.4, 48.0), Vector3(365.0, 0.7, 360.0), Vector3.ZERO, builder.mat_concrete, false, root)

	var lamp_pts: Array[Vector2] = [
		Vector2(329.0, 384.0), Vector2(355.0, 384.0), Vector2(329.0, 404.0), Vector2(355.0, 404.0)
	]
	for lp: Vector2 in lamp_pts:
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.26, 4.4, 0.26)), Vector3(lp.x, 2.2, lp.y)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(0.60, 0.35, 0.60)), Vector3(lp.x, 4.5, lp.y)))

	var home_trees: Array[Vector3] = [
		Vector3(307.0, 0.0, 384.0), Vector3(361.0, 0.0, 384.0), Vector3(308.0, 0.0, 340.0), Vector3(360.0, 0.0, 340.0)
	]
	builder.spawn_tree_batch(home_trees, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown_palm)

	builder.build_multimesh_unit_boxes(wall_xforms, wall_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(glass_xforms, glass_cols, builder.mat_shop_glass, root)
	builder.build_multimesh_unit_boxes_plain(pole_xforms, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulb_xforms, builder.mat_lamp_bulb, root)


static func _build_police_station_hq(builder: Node3D, root: Node3D) -> void:
	builder.add_visual_slab(Vector3(82.0, 0.08, 76.0), Vector3(235.0, 0.03, 226.0), builder.mat_concrete, root)

	var wall_xforms: Array[Transform3D] = []
	var wall_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var glass_xforms: Array[Transform3D] = []
	var glass_cols: Array[Color] = []
	var pole_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []
	var bay_lines: Array[Transform3D] = []

	var hq_dim := Vector3(54.0, 11.0, 24.0)
	var hq_pos := Vector3(235.0, 5.5, 244.0)
	wall_xforms.append(Transform3D(Basis().scaled(hq_dim), hq_pos))
	wall_cols.append(Color(0.90, 0.93, 0.97))
	builder.add_collider_only(hq_dim, hq_pos, root)

	roof_xforms.append(Transform3D(Basis().scaled(Vector3(55.0, 2.8, 25.0)), Vector3(235.0, 1.4, 244.0)))
	roof_cols.append(Color(0.10, 0.18, 0.36))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(55.6, 1.2, 25.6)), Vector3(235.0, 11.4, 244.0)))
	roof_cols.append(Color(0.08, 0.16, 0.34))

	wall_xforms.append(Transform3D(Basis().scaled(Vector3(14.0, 4.0, 12.0)), Vector3(235.0, 13.8, 246.0)))
	wall_cols.append(Color(0.84, 0.88, 0.94))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(15.2, 0.8, 13.2)), Vector3(235.0, 16.0, 246.0)))
	roof_cols.append(Color(0.10, 0.18, 0.36))
	pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.35, 8.0, 0.35)), Vector3(235.0, 20.0, 246.0)))

	glass_xforms.append(Transform3D(Basis().scaled(Vector3(38.0, 3.0, 0.30)), Vector3(235.0, 7.6, 231.85)))
	glass_cols.append(Color(0.38, 0.78, 1.0))
	glass_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 3.2, 0.30)), Vector3(235.0, 2.2, 231.85)))
	glass_cols.append(Color(0.48, 0.86, 1.0))

	roof_xforms.append(Transform3D(Basis().scaled(Vector3(20.0, 0.7, 7.0)), Vector3(235.0, 4.6, 228.5)))
	roof_cols.append(Color(0.10, 0.22, 0.46))
	pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 4.6, 0.55)), Vector3(226.0, 2.3, 225.8)))
	pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 4.6, 0.55)), Vector3(244.0, 2.3, 225.8)))

	var red_mi := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(11.0, 1.1, 1.2)
	red_mi.mesh = rbox
	red_mi.position = Vector3(228.5, 12.5, 231.5)
	red_mi.material_override = builder.mat_police_hq_red
	red_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(red_mi)

	var blue_mi := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(11.0, 1.1, 1.2)
	blue_mi.mesh = bbox
	blue_mi.position = Vector3(241.5, 12.5, 231.5)
	blue_mi.material_override = builder.mat_police_hq_blue
	blue_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(blue_mi)

	var gh_dim := Vector3(5.5, 3.6, 4.8)
	wall_xforms.append(Transform3D(Basis().scaled(gh_dim), Vector3(204.0, 1.8, 196.0)))
	wall_cols.append(Color(0.90, 0.93, 0.96))
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(6.6, 0.55, 5.8)), Vector3(204.0, 3.85, 196.0)))
	roof_cols.append(Color(0.10, 0.20, 0.42))
	builder.add_collider_only(gh_dim, Vector3(204.0, 1.8, 196.0), root)

	var bay_xs: Array[float] = [212.0, 219.0, 226.0, 244.0, 251.0, 258.0]
	for bx: float in bay_xs:
		bay_lines.append(Transform3D(Basis().scaled(Vector3(0.24, 0.03, 7.5)), Vector3(bx, 0.08, 212.0)))

	var fl_pts: Array[Vector2] = [Vector2(198.0, 218.0), Vector2(272.0, 218.0), Vector2(272.0, 194.0)]
	for fp: Vector2 in fl_pts:
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.32, 8.5, 0.32)), Vector3(fp.x, 4.25, fp.y)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(1.5, 0.42, 0.8)), Vector3(fp.x, 8.6, fp.y)))

	builder.build_multimesh_unit_boxes(wall_xforms, wall_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(glass_xforms, glass_cols, builder.mat_shop_glass, root)
	builder.build_multimesh_unit_boxes_plain(pole_xforms, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulb_xforms, builder.mat_lamp_bulb, root)
	builder.build_multimesh_unit_boxes_plain(bay_lines, builder.mat_stripe_white, root)


# ==============================================================================
# OTHER SOUTH CORE ZONES: S1, S2, S3, S5, S6, S7, S8
# ==============================================================================
static func _build_s3_port(builder: Node3D, root: Node3D) -> void:
	var port_r: Rect2 = WorldMapData.get_port_pad_rect()
	var pcx: float = port_r.position.x + port_r.size.x * 0.5
	var pcz: float = port_r.position.y + port_r.size.y * 0.5
	builder.add_visual_slab(Vector3(port_r.size.x, 0.06, port_r.size.y), Vector3(pcx, 0.02, pcz), builder.mat_concrete, root)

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
		Color(0.78, 0.22, 0.16), Color(0.14, 0.40, 0.72), Color(0.86, 0.58, 0.14),
		Color(0.16, 0.54, 0.36), Color(0.68, 0.26, 0.20), Color(0.24, 0.38, 0.56)
	]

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
			builder.add_collider_only(Vector3(c_size.x, stack_h, c_size.z), Vector3(rx, stack_h * 0.5, rz), root)

	var depot_xs: Array[float] = [-1300.0, -1200.0, -1100.0]
	var depot_zs: Array[float] = [260.0, 335.0]
	for dx: float in depot_xs:
		for dz: float in depot_zs:
			var d_col: Color = cont_palette[rng.randi() % cont_palette.size()]
			var c_dim := Vector3(14.0, 3.2, 3.6)
			cont_xforms.append(Transform3D(Basis().scaled(c_dim), Vector3(dx, 1.62, dz)))
			cont_cols.append(d_col)
			builder.add_collider_only(c_dim, Vector3(dx, 1.62, dz), root)

	var crane_xs: Array[float] = [-1295.0, -1120.0]
	for cx: float in crane_xs:
		var leg_col := Color(0.88, 0.42, 0.12)
		var boom_col := Color(0.20, 0.48, 0.74)
		var leg_zs: Array[float] = [-378.0, -212.0]
		for lz: float in leg_zs:
			var leg_pos := Vector3(cx, 11.0, lz)
			crane_xforms.append(Transform3D(Basis().scaled(Vector3(2.2, 22.0, 2.2)), leg_pos))
			crane_cols.append(leg_col)
			builder.add_collider_only(Vector3(2.4, 22.0, 2.4), leg_pos, root)
		crane_xforms.append(Transform3D(Basis().scaled(Vector3(3.4, 2.6, 178.0)), Vector3(cx, 22.4, -295.0)))
		crane_cols.append(boom_col)
		crane_xforms.append(Transform3D(Basis().scaled(Vector3(4.2, 2.2, 5.5)), Vector3(cx, 19.8, -295.0)))
		crane_cols.append(Color(0.92, 0.78, 0.18))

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
		builder.add_collider_only(wdim, Vector3(wp.x, wdim.y * 0.5, wp.z), root)

	var mast_pts: Array[Vector2] = [
		Vector2(-1375.0, -385.0), Vector2(-1000.0, -385.0), Vector2(-1375.0, -205.0),
		Vector2(-1000.0, -205.0), Vector2(-910.0, 220.0), Vector2(-670.0, 220.0)
	]
	for mp: Vector2 in mast_pts:
		light_poles.append(Transform3D(Basis().scaled(Vector3(0.45, 14.0, 0.45)), Vector3(mp.x, 7.0, mp.y)))
		light_bulbs.append(Transform3D(Basis().scaled(Vector3(2.2, 0.55, 1.0)), Vector3(mp.x, 14.1, mp.y)))

	builder.build_multimesh_unit_boxes(cont_xforms, cont_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(crane_xforms, crane_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(wh_xforms, wh_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes_plain(light_poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(light_bulbs, builder.mat_lamp_bulb, root)


static func _build_s5_airfield(builder: Node3D, root: Node3D) -> void:
	var air_r: Rect2 = WorldMapData.get_airstrip_rect()
	var acx: float = air_r.position.x + air_r.size.x * 0.5
	var acz: float = air_r.position.y + air_r.size.y * 0.5
	builder.add_visual_slab(Vector3(air_r.size.x, 0.06, air_r.size.y), Vector3(acx, 0.02, acz), builder.mat_asphalt, root)

	var runway_marks: Array[Transform3D] = []
	var cur_x: float = air_r.position.x + 28.0
	var x_end: float = air_r.end.x - 28.0
	while cur_x < x_end:
		runway_marks.append(Transform3D(Basis().scaled(Vector3(12.0, 0.02, 0.9)), Vector3(cur_x, 0.056, acz)))
		cur_x += 24.0
	var end_xs: Array[float] = [air_r.position.x + 12.0, air_r.end.x - 12.0]
	for ex: float in end_xs:
		for k in range(-3, 4):
			runway_marks.append(Transform3D(Basis().scaled(Vector3(12.0, 0.02, 2.2)), Vector3(ex, 0.056, acz + float(k) * 6.0)))
	builder.build_multimesh_unit_boxes_plain(runway_marks, builder.mat_stripe_white, root)

	var body_xforms: Array[Transform3D] = []
	var body_cols: Array[Color] = []
	var roof_xforms: Array[Transform3D] = []
	var roof_cols: Array[Color] = []
	var glass_xforms: Array[Transform3D] = []
	var glass_cols: Array[Color] = []
	var runway_lights: Array[Transform3D] = []
	var beacon_xforms: Array[Transform3D] = []
	var beacon_cols: Array[Color] = []

	var hangar_xs: Array[float] = [940.0, 1110.0]
	for hx: float in hangar_xs:
		var h_dim := Vector3(48.0, 12.5, 34.0)
		var h_pos := Vector3(hx, h_dim.y * 0.5, -335.0)
		body_xforms.append(Transform3D(Basis().scaled(h_dim), h_pos))
		body_cols.append(Color(0.54, 0.58, 0.64))
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(50.0, 1.6, 36.0)), Vector3(hx, 13.0, -335.0)))
		roof_cols.append(Color(0.24, 0.30, 0.38))
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(46.0, 2.2, 24.0)), Vector3(hx, 14.8, -335.0)))
		roof_cols.append(Color(0.28, 0.34, 0.42))
		roof_xforms.append(Transform3D(Basis().scaled(Vector3(34.0, 9.2, 0.5)), Vector3(hx, 4.6, -317.8)))
		roof_cols.append(Color(0.14, 0.17, 0.22))
		builder.add_collider_only(h_dim, h_pos, root)

	var tx: float = 835.0
	var tz: float = -335.0
	body_xforms.append(Transform3D(Basis().scaled(Vector3(9.0, 22.0, 9.0)), Vector3(tx, 11.0, tz)))
	body_cols.append(Color(0.76, 0.78, 0.82))
	builder.add_collider_only(Vector3(9.5, 22.0, 9.5), Vector3(tx, 11.0, tz), root)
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

	var lx: float = 805.0
	while lx <= 1236.0:
		runway_lights.append(Transform3D(Basis().scaled(Vector3(0.55, 0.55, 0.55)), Vector3(lx, 0.30, -256.5)))
		runway_lights.append(Transform3D(Basis().scaled(Vector3(0.55, 0.55, 0.55)), Vector3(lx, 0.30, -163.5)))
		lx += 36.0

	builder.add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(930.0, 0.96, -85.0), Vector3(14.0, -90.0, 0.0), builder.mat_ramp, false, root)
	builder.add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(1110.0, 0.96, -85.0), Vector3(14.0, 90.0, 0.0), builder.mat_ramp, false, root)

	var apex_xs: Array[float] = [920.0, 1020.0, 1120.0]
	for ax: float in apex_xs:
		builder.add_solid_box(Vector3(5.5, 0.7, 5.5), Vector3(ax, 0.35, 300.0), Vector3.ZERO, builder.mat_stripe_yellow, false, root)

	builder.build_multimesh_unit_boxes(body_xforms, body_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(glass_xforms, glass_cols, builder.mat_shop_glass, root)
	builder.build_multimesh_unit_boxes_plain(runway_lights, builder.mat_lamp_bulb, root)
	builder.build_multimesh_unit_boxes(beacon_xforms, beacon_cols, builder.mat_beacon_red, root)


static func _build_s6_village(builder: Node3D, root: Node3D) -> void:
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
		Color(0.86, 0.80, 0.68), Color(0.76, 0.64, 0.50), Color(0.80, 0.84, 0.76),
		Color(0.84, 0.76, 0.66), Color(0.72, 0.78, 0.84)
	]
	var house_roofs: Array[Color] = [
		Color(0.62, 0.24, 0.16), Color(0.18, 0.42, 0.28), Color(0.32, 0.36, 0.44), Color(0.54, 0.30, 0.18)
	]
	var stall_cols: Array[Color] = [
		Color(0.92, 0.42, 0.16), Color(0.16, 0.68, 0.46), Color(0.20, 0.58, 0.88), Color(0.90, 0.72, 0.16)
	]

	var block_xs: Array[float] = [1660.0, 1990.0, 2290.0]
	var block_zs: Array[float] = [-300.0, -90.0, 90.0, 300.0]
	var sub_offsets: Array[Vector2] = [
		Vector2(-56.0, -28.0), Vector2(56.0, -28.0), Vector2(-56.0, 28.0), Vector2(56.0, 28.0)
	]

	for bx: float in block_xs:
		for bz: float in block_zs:
			for off: Vector2 in sub_offsets:
				var hx: float = bx + off.x + rng.randf_range(-8.0, 8.0)
				var hz: float = bz + off.y + rng.randf_range(-6.0, 6.0)
				if rng.randf() < 0.30:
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
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(hw + 1.8, 0.9, hd + 1.8)), Vector3(hx, hh + 0.45, hz)))
				roof_cols.append(rcol)
				roof_xforms.append(Transform3D(Basis().scaled(Vector3(hw * 0.72, 1.3, hd * 0.72)), Vector3(hx, hh + 1.45, hz)))
				roof_cols.append(rcol.darkened(0.12))
				builder.add_collider_only(Vector3(hw, hh, hd), Vector3(hx, hh * 0.5, hz), root)
				tree_pts.append(Vector3(hx + hw * 0.5 + 4.5, 0.0, hz + rng.randf_range(-4.0, 4.0)))

	var stall_pts: Array[Vector2] = [
		Vector2(1745.0, -24.0), Vector2(1895.0, 24.0), Vector2(2065.0, -24.0),
		Vector2(2235.0, 24.0), Vector2(1800.0, 120.0), Vector2(1842.0, -120.0)
	]
	for idx in range(stall_pts.size()):
		var sp: Vector2 = stall_pts[idx]
		wall_xforms.append(Transform3D(Basis().scaled(Vector3(9.0, 3.2, 5.5)), Vector3(sp.x, 1.6, sp.y)))
		wall_cols.append(Color(0.76, 0.68, 0.56))
		awning_xforms.append(Transform3D(Basis().scaled(Vector3(10.2, 0.55, 6.8)), Vector3(sp.x, 3.45, sp.y)))
		awning_cols.append(stall_cols[idx % stall_cols.size()])
		builder.add_collider_only(Vector3(9.0, 3.2, 5.5), Vector3(sp.x, 1.6, sp.y), root)

	for lx_i in range(1580, 2381, 80):
		var lxf: float = float(lx_i)
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.22, 6.0, 0.22)), Vector3(lxf, 3.0, -10.5)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(0.45, 0.22, 1.25)), Vector3(lxf, 5.95, -9.9)))

	builder.spawn_tree_batch(tree_pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)
	builder.build_multimesh_unit_boxes(wall_xforms, wall_cols, builder.mat_building_facade, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(awning_xforms, awning_cols, builder.mat_shop_awning, root)
	builder.build_multimesh_unit_boxes_plain(pole_xforms, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulb_xforms, builder.mat_lamp_bulb, root)


static func _build_s1_west_cape(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62001

	builder.add_solid_box(Vector3(120.0, 12.0, 96.0), Vector3(-3090.0, 6.0, -220.0), Vector3.ZERO, builder.mat_rock_warm, false, root)
	builder.add_visual_slab(Vector3(116.0, 0.12, 92.0), Vector3(-3090.0, 12.06, -220.0), builder.mat_concrete, root)
	builder.add_solid_box(Vector3(120.0, 1.3, 1.2), Vector3(-3090.0, 12.65, -267.5), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(1.2, 1.3, 96.0), Vector3(-3149.5, 12.65, -220.0), Vector3.ZERO, builder.mat_guardrail, false, root)

	builder.add_ramp_between(Vector3(-2860.0, 0.02, -220.0), Vector3(-3030.0, 12.0, -220.0), 13.0, builder.mat_touge, root)
	builder.add_ramp_between(Vector3(-3090.0, 0.02, -32.0), Vector3(-3090.0, 12.0, -172.0), 13.0, builder.mat_touge, root)

	builder.spawn_terraced_hill(Vector2(-3250.0, -295.0), 46.0, 32.0, builder.mat_rock_warm, builder.mat_ridge_grass, root)
	builder.spawn_terraced_hill(Vector2(-3245.0, -145.0), 38.0, 26.0, builder.mat_rock_warm, builder.mat_ridge_grass, root)
	builder.spawn_terraced_hill(Vector2(-2670.0, -295.0), 42.0, 28.0, builder.mat_rock_warm, builder.mat_ridge_grass, root)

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
	builder.add_solid_cylinder_collider(4.2, 28.0, Vector3(lh_x, 26.0, lh_z), root)

	var lamp_xforms: Array[Transform3D] = [Transform3D(Basis().scaled(Vector3(4.2, 3.4, 4.2)), Vector3(lh_x, 41.2, lh_z))]
	var dome_xforms: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(6.2, 1.0, 6.2)), Vector3(lh_x, 39.6, lh_z)),
		Transform3D(Basis().scaled(Vector3(5.6, 2.2, 5.6)), Vector3(lh_x, 43.8, lh_z))
	]
	var dome_cols: Array[Color] = [Color(0.20, 0.24, 0.30), Color(0.82, 0.16, 0.14)]

	var box_xforms: Array[Transform3D] = [Transform3D(Basis().scaled(Vector3(14.0, 5.2, 10.0)), Vector3(-3080.0, 14.6, -245.0))]
	var box_cols: Array[Color] = [Color(0.90, 0.88, 0.82)]
	builder.add_collider_only(Vector3(14.0, 5.2, 10.0), Vector3(-3080.0, 14.6, -245.0), root)

	builder.add_solid_box(Vector3(96.0, 1.2, 22.0), Vector3(-3260.0, 0.6, 300.0), Vector3.ZERO, builder.mat_concrete, false, root)
	var jetty_posts: Array[Transform3D] = []
	for jx in range(-3300, -3219, 20):
		jetty_posts.append(Transform3D(Basis().scaled(Vector3(0.45, 5.5, 0.45)), Vector3(float(jx), 3.3, 290.0)))
		lamp_xforms.append(Transform3D(Basis().scaled(Vector3(0.8, 0.35, 0.8)), Vector3(float(jx), 6.2, 290.0)))

	builder.add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(-2720.0, 0.96, 310.0), Vector3(14.0, -90.0, 0.0), builder.mat_ramp, false, root)

	var cape_trees: Array[Vector3] = []
	for _t_i in range(28):
		var tx: float = rng.randf_range(-3280.0, -2540.0)
		var tz: float = rng.randf_range(160.0, 375.0)
		if absf(tx + 2720.0) < 42.0 and absf(tz - 310.0) < 30.0:
			continue
		if absf(tx + 3260.0) < 62.0 and absf(tz - 300.0) < 28.0:
			continue
		cape_trees.append(Vector3(tx, 0.0, tz))

	builder.spawn_tree_batch(cape_trees, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)
	builder.build_multimesh_cylinders(cyl_xforms, cyl_cols, builder.mat_building_roof, root, 14)
	builder.build_multimesh_cylinders(dome_xforms, dome_cols, builder.mat_building_roof, root, 12)
	builder.build_multimesh_unit_boxes(box_xforms, box_cols, builder.mat_building_facade, root)
	builder.build_multimesh_unit_boxes_plain(jetty_posts, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(lamp_xforms, builder.mat_lamp_bulb, root)


static func _build_s2_refinery(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62002

	builder.add_visual_slab(Vector3(760.0, 0.06, 300.0), Vector3(-1920.0, 0.02, -210.0), builder.mat_concrete, root)
	builder.add_visual_slab(Vector3(740.0, 0.06, 280.0), Vector3(-1920.0, 0.02, 210.0), builder.mat_concrete, root)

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
			builder.add_solid_cylinder_collider(t_diam * 0.5, t_h, Vector3(tx, t_h * 0.5, tz), root)

	pipe_xforms.append(Transform3D(Basis().scaled(Vector3(680.0, 1.4, 2.2)), Vector3(-1925.0, 8.8, -220.0)))
	pipe_cols.append(Color(0.62, 0.66, 0.72))
	var tower_xs: Array[float] = [-2185.0, -1925.0, -1665.0]
	for rtx: float in tower_xs:
		tank_xforms.append(Transform3D(Basis().scaled(Vector3(7.5, 34.0, 7.5)), Vector3(rtx, 17.0, -220.0)))
		tank_cols.append(Color(0.58, 0.62, 0.68))
		builder.add_solid_cylinder_collider(3.8, 34.0, Vector3(rtx, 17.0, -220.0), root)
		beacon_xforms.append(Transform3D(Basis().scaled(Vector3(1.1, 1.1, 1.1)), Vector3(rtx, 34.8, -220.0)))
		beacon_cols.append(Color(1.0, 0.18, 0.14))

	var cont_palette: Array[Color] = [
		Color(0.78, 0.22, 0.16), Color(0.14, 0.42, 0.74), Color(0.86, 0.58, 0.14), Color(0.18, 0.54, 0.36)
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
			builder.add_collider_only(Vector3(c_dim.x, stack_h, c_dim.z), Vector3(dx, stack_h * 0.5, dz), root)

	var shed_zs: Array[float] = [145.0, 270.0]
	for sz: float in shed_zs:
		var s_dim := Vector3(64.0, 11.0, 32.0)
		wh_xforms.append(Transform3D(Basis().scaled(s_dim), Vector3(-1710.0, 5.5, sz)))
		wh_cols.append(Color(0.36, 0.40, 0.46))
		builder.add_collider_only(s_dim, Vector3(-1710.0, 5.5, sz), root)

	var flood_pts: Array[Vector2] = [
		Vector2(-2270.0, -70.0), Vector2(-1920.0, -70.0), Vector2(-1570.0, -70.0),
		Vector2(-2270.0, 95.0),  Vector2(-1920.0, 95.0),  Vector2(-1570.0, 95.0)
	]
	for fp: Vector2 in flood_pts:
		light_poles.append(Transform3D(Basis().scaled(Vector3(0.45, 13.5, 0.45)), Vector3(fp.x, 6.75, fp.y)))
		light_bulbs.append(Transform3D(Basis().scaled(Vector3(2.2, 0.55, 1.0)), Vector3(fp.x, 13.6, fp.y)))

	builder.build_multimesh_cylinders(tank_xforms, tank_cols, builder.mat_building_roof, root, 14)
	builder.build_multimesh_unit_boxes(pipe_xforms, pipe_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(beacon_xforms, beacon_cols, builder.mat_beacon_red, root)
	builder.build_multimesh_unit_boxes(cont_xforms, cont_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(wh_xforms, wh_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes_plain(light_poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(light_bulbs, builder.mat_lamp_bulb, root)


static func _build_s7_resort(builder: Node3D, root: Node3D) -> void:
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
		Color(0.92, 0.90, 0.86), Color(0.86, 0.92, 0.94), Color(0.94, 0.88, 0.80), Color(0.88, 0.90, 0.94)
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
		builder.add_collider_only(r_dim, r_pos, root)

		builder.add_visual_slab(Vector3(44.0, 0.08, 24.0), Vector3(rx, 0.03, 310.0), builder.mat_sidewalk, root)
		var pool_mi := MeshInstance3D.new()
		var pool_plane := PlaneMesh.new()
		pool_plane.size = Vector2(36.0, 16.0)
		pool_mi.mesh = pool_plane
		pool_mi.position = Vector3(rx, 0.10, 310.0)
		pool_mi.material_override = builder.mat_water
		pool_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pool_mi)

	var cabana_cols: Array[Color] = [
		Color(0.96, 0.44, 0.18), Color(0.14, 0.78, 0.86), Color(0.96, 0.80, 0.18), Color(0.22, 0.80, 0.52)
	]
	var cab_idx: int = 0
	for cx in range(2540, 3341, 64):
		var cxf: float = float(cx)
		poles.append(Transform3D(Basis().scaled(Vector3(0.28, 3.6, 0.28)), Vector3(cxf, 1.8, 365.0)))
		awning_xforms.append(Transform3D(Basis().scaled(Vector3(5.8, 0.45, 5.8)), Vector3(cxf, 3.7, 365.0)))
		awning_cols.append(cabana_cols[cab_idx % cabana_cols.size()])
		cab_idx += 1

	builder.add_visual_slab(Vector3(780.0, 0.06, 260.0), Vector3(2920.0, 0.02, -210.0), builder.mat_sidewalk, root)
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
			builder.add_collider_only(Vector3(cw, ch, cd), Vector3(cx, ch * 0.5, cz), root)

	for lx_i in range(2520, 3361, 84):
		var lxf: float = float(lx_i)
		poles.append(Transform3D(Basis().scaled(Vector3(0.24, 6.8, 0.24)), Vector3(lxf, 3.4, 12.0)))
		bulbs.append(Transform3D(Basis().scaled(Vector3(0.50, 0.24, 1.25)), Vector3(lxf, 6.75, 11.4)))
		tree_pts.append(Vector3(lxf, 0.0, 386.0))
		tree_pts.append(Vector3(lxf, 0.0, -370.0))

	builder.spawn_tree_batch(tree_pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown_palm)
	builder.build_multimesh_unit_boxes(hotel_xforms, hotel_cols, builder.mat_building_facade, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(glass_xforms, glass_cols, builder.mat_shop_glass, root)
	builder.build_multimesh_unit_boxes(awning_xforms, awning_cols, builder.mat_shop_awning, root)
	builder.build_multimesh_unit_boxes_plain(poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulbs, builder.mat_lamp_bulb, root)


static func _build_s8_drift_park(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62110

	builder.add_visual_slab(Vector3(740.0, 0.06, 295.0), Vector3(3940.0, 0.02, -212.0), builder.mat_asphalt, root)

	var curb_xforms: Array[Transform3D] = []
	var curb_cols: Array[Color] = []
	builder.add_solid_box(Vector3(380.0, 0.55, 76.0), Vector3(3940.0, 0.275, -212.0), Vector3.ZERO, builder.mat_grass, false, root)
	var c_idx: int = 0
	for cx in range(3755, 4126, 20):
		var col_c := Color(0.90, 0.16, 0.16) if (c_idx % 2 == 0) else Color(0.94, 0.94, 0.96)
		curb_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 0.35, 3.0)), Vector3(float(cx), 0.18, -251.5)))
		curb_cols.append(col_c)
		curb_xforms.append(Transform3D(Basis().scaled(Vector3(18.0, 0.35, 3.0)), Vector3(float(cx), 0.18, -172.5)))
		curb_cols.append(col_c)
		c_idx += 1

	builder.add_solid_box(Vector3(640.0, 1.2, 1.4), Vector3(3940.0, 0.6, -360.0), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(240.0, 1.2, 1.4), Vector3(3720.0, 0.6, -64.0), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(240.0, 1.2, 1.4), Vector3(4160.0, 0.6, -64.0), Vector3.ZERO, builder.mat_guardrail, false, root)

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
		builder.add_collider_only(Vector3(110.0, 9.5, 22.0), Vector3(sx, 4.75, -382.0), root)

	stand_xforms.append(Transform3D(Basis().scaled(Vector3(96.0, 7.2, 18.0)), Vector3(3940.0, 3.6, -382.0)))
	stand_cols.append(Color(0.84, 0.86, 0.90))
	builder.add_collider_only(Vector3(96.0, 7.2, 18.0), Vector3(3940.0, 3.6, -382.0), root)

	var mast_pts: Array[Vector2] = [
		Vector2(3600.0, -350.0), Vector2(3940.0, -350.0), Vector2(4280.0, -350.0),
		Vector2(3600.0, -76.0),  Vector2(4280.0, -76.0),
		Vector2(3680.0, 340.0),  Vector2(4200.0, 340.0)
	]
	for mp: Vector2 in mast_pts:
		light_poles.append(Transform3D(Basis().scaled(Vector3(0.45, 14.5, 0.45)), Vector3(mp.x, 7.25, mp.y)))
		light_bulbs.append(Transform3D(Basis().scaled(Vector3(2.4, 0.55, 1.1)), Vector3(mp.x, 14.6, mp.y)))

	builder.add_visual_slab(Vector3(680.0, 0.06, 250.0), Vector3(3940.0, 0.02, 220.0), builder.mat_concrete, root)
	builder.add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(3760.0, 0.96, 220.0), Vector3(14.0, -90.0, 0.0), builder.mat_ramp, false, root)
	builder.add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(4140.0, 0.96, 220.0), Vector3(14.0, 90.0, 0.0), builder.mat_ramp, false, root)

	var donut_xs: Array[float] = [3875.0, 4025.0]
	for dx: float in donut_xs:
		builder.add_solid_box(Vector3(6.0, 0.85, 6.0), Vector3(dx, 0.425, 220.0), Vector3.ZERO, builder.mat_stripe_yellow, false, root)

	var cape_trees: Array[Vector3] = []
	for tz in range(-320, 341, 48):
		cape_trees.append(Vector3(4360.0, 0.0, float(tz)))
	builder.spawn_tree_batch(cape_trees, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)

	builder.build_multimesh_unit_boxes(curb_xforms, curb_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(stand_xforms, stand_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes(canopy_xforms, canopy_cols, builder.mat_shop_awning, root)
	builder.build_multimesh_unit_boxes_plain(light_poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(light_bulbs, builder.mat_lamp_bulb, root)


# ==============================================================================
# NORTH CORE ZONES: N1, N2, N3, N4, N5, N6, N7, N8
# ==============================================================================
static func _build_n4_suburb(builder: Node3D, root: Node3D) -> void:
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
		Color(0.84, 0.82, 0.78), Color(0.76, 0.80, 0.84), Color(0.86, 0.78, 0.70), Color(0.78, 0.84, 0.80)
	]
	var sub_roofs: Array[Color] = [
		Color(0.56, 0.24, 0.18), Color(0.28, 0.34, 0.42), Color(0.46, 0.32, 0.22)
	]
	var shop_awnings: Array[Color] = [
		Color(0.14, 0.66, 0.78), Color(0.92, 0.46, 0.16), Color(0.20, 0.74, 0.46)
	]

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
				builder.add_collider_only(Vector3(hw, hh, hd), Vector3(cur_x, hh * 0.5, cur_z), root)
				if rng.randf() > 0.45:
					tree_pts.append(Vector3(cur_x, 0.0, cur_z + hd * 0.5 + 6.5))
				cur_x += 64.0
			cur_z += 72.0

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
			builder.add_collider_only(s_dim, Vector3(sx, s_dim.y * 0.5, sz), root)

	builder.add_visual_slab(Vector3(70.0, 0.08, 70.0), Vector3(230.0, 0.04, -650.0), builder.mat_sidewalk, root)
	roof_xforms.append(Transform3D(Basis().scaled(Vector3(12.0, 0.7, 12.0)), Vector3(230.0, 4.4, -650.0)))
	roof_cols.append(Color(0.18, 0.52, 0.36))
	var g_offs: Array[float] = [-5.0, 5.0]
	for gx: float in g_offs:
		for gz: float in g_offs:
			pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.45, 4.2, 0.45)), Vector3(230.0 + gx, 2.1, -650.0 + gz)))

	for px in range(125, 341, 36):
		tree_pts.append(Vector3(float(px), 0.0, -745.0))
		tree_pts.append(Vector3(float(px), 0.0, -555.0))
	for pz in range(-715, -580, 36):
		tree_pts.append(Vector3(125.0, 0.0, float(pz)))
		tree_pts.append(Vector3(335.0, 0.0, float(pz)))

	for lz_i in range(-1360, -520, 90):
		var lzf: float = float(lz_i)
		if absf(lzf + 960.0) < 28.0:
			continue
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.24, 6.6, 0.24)), Vector3(-10.5, 3.3, lzf)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(1.35, 0.24, 0.42)), Vector3(-9.9, 6.55, lzf)))
		pole_xforms.append(Transform3D(Basis().scaled(Vector3(0.24, 6.6, 0.24)), Vector3(10.5, 3.3, lzf)))
		bulb_xforms.append(Transform3D(Basis().scaled(Vector3(1.35, 0.24, 0.42)), Vector3(9.9, 6.55, lzf)))

	builder.spawn_tree_batch(tree_pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)
	builder.build_multimesh_unit_boxes(wall_xforms, wall_cols, builder.mat_building_facade, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes(awning_xforms, awning_cols, builder.mat_shop_awning, root)
	builder.build_multimesh_unit_boxes_plain(pole_xforms, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulb_xforms, builder.mat_lamp_bulb, root)


static func _build_n3_industrial_north(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62003

	builder.add_visual_slab(Vector3(780.0, 0.06, 330.0), Vector3(-920.0, 0.02, -1190.0), builder.mat_concrete, root)
	builder.add_visual_slab(Vector3(780.0, 0.06, 360.0), Vector3(-920.0, 0.02, -700.0), builder.mat_concrete, root)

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
		Color(0.38, 0.42, 0.48), Color(0.44, 0.42, 0.40), Color(0.34, 0.40, 0.46), Color(0.46, 0.48, 0.52)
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
		builder.add_collider_only(Vector3(fw, fh, fd), Vector3(fc.x, fh * 0.5, fc.y), root)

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

	builder.build_multimesh_unit_boxes(body_xforms, body_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_cylinders(stack_xforms, stack_cols, builder.mat_building_roof, root, 10)
	builder.build_multimesh_unit_boxes(beacon_xforms, beacon_cols, builder.mat_beacon_red, root)
	builder.build_multimesh_unit_boxes_plain(pole_xforms, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulb_xforms, builder.mat_lamp_bulb, root)


static func _build_n2_quarry(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62004

	builder.add_visual_slab(Vector3(820.0, 0.06, 360.0), Vector3(-1920.0, 0.02, -1190.0), builder.mat_dirt, root)
	builder.add_solid_box(Vector3(240.0, 7.0, 210.0), Vector3(-2020.0, 3.5, -1185.0), Vector3.ZERO, builder.mat_dirt, false, root)
	builder.add_ramp_between(Vector3(-1770.0, 0.02, -1185.0), Vector3(-1900.0, 7.0, -1185.0), 16.0, builder.mat_dirt, root)

	builder.add_solid_box(Vector3(190.0, 14.0, 190.0), Vector3(-2235.0, 7.0, -1185.0), Vector3.ZERO, builder.mat_rock_quarry, false, root)
	builder.add_ramp_between(Vector3(-2015.0, 7.0, -1185.0), Vector3(-2140.0, 14.0, -1185.0), 14.0, builder.mat_dirt, root)

	builder.add_solid_box(Vector3(1.2, 1.3, 190.0), Vector3(-2329.5, 14.65, -1185.0), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(190.0, 1.3, 1.2), Vector3(-2235.0, 14.65, -1279.5), Vector3.ZERO, builder.mat_guardrail, false, root)

	builder.spawn_terraced_hill(Vector2(-2250.0, -1335.0), 46.0, 36.0, builder.mat_rock_quarry, builder.mat_dirt, root)
	builder.spawn_terraced_hill(Vector2(-2040.0, -1340.0), 42.0, 32.0, builder.mat_rock_quarry, builder.mat_dirt, root)
	builder.spawn_terraced_hill(Vector2(-1820.0, -1335.0), 38.0, 26.0, builder.mat_rock_quarry, builder.mat_dirt, root)
	builder.spawn_terraced_hill(Vector2(-1620.0, -1330.0), 44.0, 30.0, builder.mat_rock_quarry, builder.mat_dirt, root)

	builder.add_visual_slab(Vector3(760.0, 0.06, 260.0), Vector3(-1920.0, 0.02, -650.0), builder.mat_dirt, root)
	builder.add_solid_box(Vector3(9.5, 0.8, 12.0), Vector3(-2220.0, 0.96, -640.0), Vector3(14.0, -90.0, 0.0), builder.mat_ramp, false, root)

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
		builder.add_collider_only(Vector3(bw, bh, bd), Vector3(bp.x, bh * 0.5, bp.y), root)

	prop_xforms.append(Transform3D(Basis().scaled(Vector3(24.0, 6.2, 12.0)), Vector3(-1640.0, 3.1, -740.0)))
	prop_cols.append(Color(0.24, 0.46, 0.68))
	builder.add_collider_only(Vector3(24.0, 6.2, 12.0), Vector3(-1640.0, 3.1, -740.0), root)

	builder.build_multimesh_unit_boxes(prop_xforms, prop_cols, builder.mat_building_roof, root)


static func _build_n1_dam(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62005

	builder.add_solid_box(Vector3(520.0, 14.0, 18.0), Vector3(-2940.0, 7.0, -1115.0), Vector3.ZERO, builder.mat_concrete, false, root)
	builder.add_visual_slab(Vector3(520.0, 0.08, 13.0), Vector3(-2940.0, 14.04, -1115.0), builder.mat_asphalt, root)
	builder.add_solid_box(Vector3(520.0, 1.3, 1.2), Vector3(-2940.0, 14.65, -1123.5), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(520.0, 1.3, 1.2), Vector3(-2940.0, 14.65, -1106.5), Vector3.ZERO, builder.mat_guardrail, false, root)

	builder.add_ramp_between(Vector3(-3360.0, 0.02, -1115.0), Vector3(-3200.0, 14.0, -1115.0), 14.0, builder.mat_asphalt, root)
	builder.add_ramp_between(Vector3(-2680.0, 14.0, -1115.0), Vector3(-2520.0, 0.02, -1115.0), 14.0, builder.mat_asphalt, root)

	builder.add_solid_box(Vector3(520.0, 11.6, 226.0), Vector3(-2940.0, 5.8, -1238.0), Vector3.ZERO, builder.mat_rock_dark, false, root)
	var lake_mi := MeshInstance3D.new()
	var lake_plane := PlaneMesh.new()
	lake_plane.size = Vector2(512.0, 218.0)
	lake_mi.mesh = lake_plane
	lake_mi.position = Vector3(-2940.0, 12.1, -1238.0)
	lake_mi.material_override = builder.mat_water
	lake_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lake_mi)

	var basin_mi := MeshInstance3D.new()
	var basin_plane := PlaneMesh.new()
	basin_plane.size = Vector2(360.0, 68.0)
	basin_mi.mesh = basin_plane
	basin_mi.position = Vector3(-2940.0, 0.08, -1055.0)
	basin_mi.material_override = builder.mat_water
	basin_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(basin_mi)

	builder.spawn_terraced_hill(Vector2(-3250.0, -1275.0), 54.0, 44.0, builder.mat_rock_dark, builder.mat_ridge_grass, root)
	builder.spawn_terraced_hill(Vector2(-2630.0, -1275.0), 54.0, 44.0, builder.mat_rock_dark, builder.mat_ridge_grass, root)
	builder.spawn_terraced_hill(Vector2(-3060.0, -1355.0), 42.0, 36.0, builder.mat_rock_dark, builder.mat_ridge_grass, root)
	builder.spawn_terraced_hill(Vector2(-2820.0, -1355.0), 42.0, 36.0, builder.mat_rock_dark, builder.mat_ridge_grass, root)

	var ph_xforms: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(74.0, 11.0, 26.0)), Vector3(-2940.0, 5.5, -1090.0)),
		Transform3D(Basis().scaled(Vector3(46.0, 9.0, 22.0)), Vector3(-3120.0, 4.5, -760.0))
	]
	var ph_cols: Array[Color] = [Color(0.56, 0.60, 0.64), Color(0.46, 0.50, 0.56)]
	builder.add_collider_only(Vector3(74.0, 11.0, 26.0), Vector3(-2940.0, 5.5, -1090.0), root)
	builder.add_collider_only(Vector3(46.0, 9.0, 22.0), Vector3(-3120.0, 4.5, -760.0), root)

	var dam_poles: Array[Transform3D] = []
	var dam_bulbs: Array[Transform3D] = []
	for lx_i in range(-3180, -2699, 60):
		var lxf: float = float(lx_i)
		dam_poles.append(Transform3D(Basis().scaled(Vector3(0.24, 5.2, 0.24)), Vector3(lxf, 16.6, -1107.5)))
		dam_bulbs.append(Transform3D(Basis().scaled(Vector3(0.45, 0.24, 1.15)), Vector3(lxf, 19.2, -1108.1)))

	var dam_trees: Array[Vector3] = []
	for _t_i in range(42):
		var tx: float = rng.randf_range(-3340.0, -2510.0)
		var tz: float = rng.randf_range(-880.0, -510.0)
		if absf(tx + 3120.0) < 38.0 and absf(tz + 760.0) < 26.0:
			continue
		dam_trees.append(Vector3(tx, 0.0, tz))

	builder.spawn_tree_batch(dam_trees, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)
	builder.build_multimesh_unit_boxes(ph_xforms, ph_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes_plain(dam_poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(dam_bulbs, builder.mat_lamp_bulb, root)


static func _build_n5_estate(builder: Node3D, root: Node3D) -> void:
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

	builder.spawn_tree_batch(tree_pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)
	builder.add_visual_slab(Vector3(190.0, 0.06, 270.0), Vector3(1000.0, 0.02, -715.0), builder.mat_dirt, root)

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
		builder.add_collider_only(bdim, Vector3(bp.x, bdim.y * 0.5, bp.z), root)

	var silo_pts: Array[Vector2] = [Vector2(1055.0, -790.0), Vector2(1055.0, -768.0)]
	for sp: Vector2 in silo_pts:
		silo_xforms.append(Transform3D(Basis().scaled(Vector3(10.5, 16.0, 10.5)), Vector3(sp.x, 8.0, sp.y)))
		silo_cols.append(Color(0.74, 0.78, 0.82))
		builder.add_solid_cylinder_collider(5.3, 16.0, Vector3(sp.x, 8.0, sp.y), root)

	for lx_i in range(620, 1381, 120):
		var lxf: float = float(lx_i)
		poles.append(Transform3D(Basis().scaled(Vector3(0.22, 6.2, 0.22)), Vector3(lxf, 3.1, -949.0)))
		bulbs.append(Transform3D(Basis().scaled(Vector3(0.45, 0.22, 1.2)), Vector3(lxf, 6.15, -949.6)))

	builder.build_multimesh_unit_boxes(barn_xforms, barn_cols, builder.mat_building_podium, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_cylinders(silo_xforms, silo_cols, builder.mat_building_roof, root, 12)
	builder.build_multimesh_unit_boxes_plain(poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulbs, builder.mat_lamp_bulb, root)


static func _build_n6_valley_river(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62106

	var river_mi := MeshInstance3D.new()
	var river_plane := PlaneMesh.new()
	river_plane.size = Vector2(78.0, 380.0)
	river_mi.mesh = river_plane
	river_mi.position = Vector3(1960.0, 0.08, -1195.0)
	river_mi.material_override = builder.mat_water
	river_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(river_mi)

	builder.add_visual_slab(Vector3(14.0, 0.05, 380.0), Vector3(1914.0, 0.03, -1195.0), builder.mat_sand, root)
	builder.add_visual_slab(Vector3(14.0, 0.05, 380.0), Vector3(2006.0, 0.03, -1195.0), builder.mat_sand, root)

	builder.add_ramp_between(Vector3(1815.0, 0.02, -1185.0), Vector3(1910.0, 6.5, -1185.0), 14.0, builder.mat_asphalt, root)
	builder.add_solid_box(Vector3(102.0, 1.4, 14.0), Vector3(1960.0, 5.8, -1185.0), Vector3.ZERO, builder.mat_asphalt, false, root)
	builder.add_ramp_between(Vector3(2010.0, 6.5, -1185.0), Vector3(2105.0, 0.02, -1185.0), 14.0, builder.mat_asphalt, root)
	builder.add_solid_box(Vector3(102.0, 1.3, 1.0), Vector3(1960.0, 7.15, -1191.6), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(102.0, 1.3, 1.0), Vector3(1960.0, 7.15, -1178.4), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(4.5, 5.8, 12.0), Vector3(1922.0, 2.9, -1185.0), Vector3.ZERO, builder.mat_concrete, false, root)
	builder.add_solid_box(Vector3(4.5, 5.8, 12.0), Vector3(1998.0, 2.9, -1185.0), Vector3.ZERO, builder.mat_concrete, false, root)

	var pond_mi := MeshInstance3D.new()
	var pond_plane := PlaneMesh.new()
	pond_plane.size = Vector2(130.0, 96.0)
	pond_mi.mesh = pond_plane
	pond_mi.position = Vector3(2220.0, 0.08, -660.0)
	pond_mi.material_override = builder.mat_water
	pond_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pond_mi)

	builder.spawn_terraced_hill(Vector2(1660.0, -1310.0), 48.0, 28.0, builder.mat_rock_dark, builder.mat_ridge_grass, root)
	builder.spawn_terraced_hill(Vector2(2260.0, -1310.0), 48.0, 30.0, builder.mat_rock_dark, builder.mat_ridge_grass, root)
	builder.spawn_terraced_hill(Vector2(1675.0, -630.0), 42.0, 24.0, builder.mat_rock_dark, builder.mat_ridge_grass, root)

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
		builder.add_collider_only(Vector3(hw, hh, hd), Vector3(hp.x, hh * 0.5, hp.y), root)

	var bl_xs: Array[float] = [1920.0, 1960.0, 2000.0]
	for bx: float in bl_xs:
		poles.append(Transform3D(Basis().scaled(Vector3(0.22, 4.8, 0.22)), Vector3(bx, 9.0, -1191.2)))
		bulbs.append(Transform3D(Basis().scaled(Vector3(0.45, 0.24, 1.1)), Vector3(bx, 11.4, -1190.7)))

	for _t_i in range(44):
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

	builder.spawn_tree_batch(tree_pts, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown)
	builder.build_multimesh_unit_boxes(wall_xforms, wall_cols, builder.mat_building_facade, root)
	builder.build_multimesh_unit_boxes(roof_xforms, roof_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes_plain(poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes_plain(bulbs, builder.mat_lamp_bulb, root)


static func _build_n7_foothills(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62107

	var north_hills: Array[Dictionary] = [
		{"xz": Vector2(2660.0, -1210.0), "r": 58.0, "h": 42.0},
		{"xz": Vector2(2890.0, -1240.0), "r": 64.0, "h": 52.0},
		{"xz": Vector2(3120.0, -1200.0), "r": 56.0, "h": 46.0},
		{"xz": Vector2(3300.0, -1230.0), "r": 52.0, "h": 48.0}
	]
	for nh: Dictionary in north_hills:
		builder.spawn_terraced_hill(nh["xz"], float(nh["r"]), float(nh["h"]), builder.mat_rock_dark, builder.mat_jungle_cap, root)

	builder.spawn_terraced_hill(Vector2(2620.0, -680.0), 50.0, 36.0, builder.mat_rock_dark, builder.mat_jungle_cap, root)
	builder.spawn_terraced_hill(Vector2(3280.0, -680.0), 52.0, 38.0, builder.mat_rock_dark, builder.mat_jungle_cap, root)

	builder.add_solid_box(Vector3(140.0, 10.0, 74.0), Vector3(2950.0, 5.0, -690.0), Vector3.ZERO, builder.mat_rock_dark, false, root)
	builder.add_visual_slab(Vector3(136.0, 0.10, 70.0), Vector3(2950.0, 10.05, -690.0), builder.mat_touge, root)
	builder.add_solid_box(Vector3(140.0, 1.3, 1.2), Vector3(2950.0, 10.65, -726.5), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(140.0, 1.3, 1.2), Vector3(2950.0, 10.65, -653.5), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_ramp_between(Vector3(2750.0, 0.02, -690.0), Vector3(2880.0, 10.0, -690.0), 13.0, builder.mat_touge, root)
	builder.add_ramp_between(Vector3(3020.0, 10.0, -690.0), Vector3(3150.0, 0.02, -690.0), 13.0, builder.mat_touge, root)

	var cabin_xforms: Array[Transform3D] = [Transform3D(Basis().scaled(Vector3(18.0, 5.5, 12.0)), Vector3(2950.0, 12.75, -710.0))]
	var cabin_cols: Array[Color] = [Color(0.54, 0.36, 0.22)]
	builder.add_collider_only(Vector3(18.0, 5.5, 12.0), Vector3(2950.0, 12.75, -710.0), root)
	builder.build_multimesh_unit_boxes(cabin_xforms, cabin_cols, builder.mat_building_podium, root)

	var rimba_trees: Array[Vector3] = []
	for _t_i in range(68):
		var tx: float = rng.randf_range(2490.0, 3380.0)
		var tz: float = rng.randf_range(-1360.0, -510.0)
		if absf(tz + 960.0) < 34.0:
			continue
		if tz > -760.0 and tz < -620.0 and tx > 2720.0 and tx < 3180.0:
			continue
		rimba_trees.append(Vector3(tx, 0.0, tz))

	builder.spawn_tree_batch(rimba_trees, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown_dark)


static func _build_n8_touge2(builder: Node3D, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62108

	builder.add_ramp_between(Vector3(3575.0, 0.02, -1055.0), Vector3(3758.0, 12.0, -1055.0), 13.5, builder.mat_touge, root)
	builder.add_solid_box(Vector3(46.0, 12.0, 46.0), Vector3(3780.0, 6.0, -1055.0), Vector3.ZERO, builder.mat_touge, false, root)
	builder.add_solid_box(Vector3(1.2, 1.4, 46.0), Vector3(3802.5, 12.7, -1055.0), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(46.0, 1.4, 1.2), Vector3(3780.0, 12.7, -1032.5), Vector3.ZERO, builder.mat_guardrail, false, root)

	builder.add_ramp_between(Vector3(3780.0, 12.0, -1077.0), Vector3(3780.0, 24.0, -1268.0), 13.5, builder.mat_touge, root)
	builder.add_solid_box(Vector3(48.0, 24.0, 48.0), Vector3(3780.0, 12.0, -1290.0), Vector3.ZERO, builder.mat_touge, false, root)
	builder.add_solid_box(Vector3(1.2, 1.4, 48.0), Vector3(3756.5, 24.7, -1290.0), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(48.0, 1.4, 1.2), Vector3(3780.0, 24.7, -1313.5), Vector3.ZERO, builder.mat_guardrail, false, root)

	builder.add_ramp_between(Vector3(3803.0, 24.0, -1290.0), Vector3(4083.0, 36.0, -1290.0), 14.0, builder.mat_touge, root)
	builder.add_solid_box(Vector3(76.0, 36.0, 56.0), Vector3(4120.0, 18.0, -1290.0), Vector3.ZERO, builder.mat_touge, false, root)
	builder.add_visual_slab(Vector3(72.0, 0.10, 52.0), Vector3(4120.0, 36.06, -1290.0), builder.mat_concrete, root)
	builder.add_solid_box(Vector3(76.0, 1.4, 1.2), Vector3(4120.0, 36.7, -1317.5), Vector3.ZERO, builder.mat_guardrail, false, root)
	builder.add_solid_box(Vector3(1.2, 1.4, 56.0), Vector3(4157.5, 36.7, -1290.0), Vector3.ZERO, builder.mat_guardrail, false, root)

	builder.add_ramp_between(Vector3(4145.0, 36.0, -1264.0), Vector3(4240.0, 18.0, -1182.0), 13.5, builder.mat_touge, root)
	builder.add_solid_box(Vector3(46.0, 18.0, 46.0), Vector3(4255.0, 9.0, -1165.0), Vector3.ZERO, builder.mat_touge, false, root)
	builder.add_solid_box(Vector3(1.2, 1.4, 46.0), Vector3(4277.5, 18.7, -1165.0), Vector3.ZERO, builder.mat_guardrail, false, root)

	builder.add_ramp_between(Vector3(4255.0, 18.0, -1142.0), Vector3(4255.0, 0.02, -1005.0), 13.5, builder.mat_touge, root)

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
	var beacon_xforms: Array[Transform3D] = [Transform3D(Basis().scaled(Vector3(1.2, 1.2, 1.2)), Vector3(4134.0, 51.6, -1302.0))]
	var beacon_cols: Array[Color] = [Color(1.0, 0.22, 0.16)]
	var summit_lights: Array[Transform3D] = [
		Transform3D(Basis().scaled(Vector3(1.2, 0.35, 1.2)), Vector3(4095.0, 37.8, -1314.0)),
		Transform3D(Basis().scaled(Vector3(1.2, 0.35, 1.2)), Vector3(4120.0, 37.8, -1314.0)),
		Transform3D(Basis().scaled(Vector3(1.2, 0.35, 1.2)), Vector3(4145.0, 37.8, -1314.0))
	]

	builder.spawn_terraced_hill(Vector2(3630.0, -1260.0), 54.0, 56.0, builder.mat_rock_dark, builder.mat_alpine_cap, root)
	builder.spawn_terraced_hill(Vector2(3960.0, -1165.0), 58.0, 62.0, builder.mat_rock_dark, builder.mat_alpine_cap, root)
	builder.spawn_terraced_hill(Vector2(4335.0, -1315.0), 46.0, 52.0, builder.mat_rock_dark, builder.mat_alpine_cap, root)
	builder.spawn_terraced_hill(Vector2(3640.0, -680.0), 54.0, 40.0, builder.mat_rock_dark, builder.mat_alpine_cap, root)
	builder.spawn_terraced_hill(Vector2(4220.0, -680.0), 56.0, 44.0, builder.mat_rock_dark, builder.mat_alpine_cap, root)

	var mtn_trees: Array[Vector3] = []
	for _t_i in range(46):
		var tx: float = rng.randf_range(3490.0, 4340.0)
		var tz: float = rng.randf_range(-890.0, -505.0)
		if absf(tx - 3920.0) < 60.0 and absf(tz + 870.0) < 50.0:
			continue
		if Vector2(tx - 3640.0, tz + 680.0).length() < 62.0:
			continue
		if Vector2(tx - 4220.0, tz + 680.0).length() < 64.0:
			continue
		mtn_trees.append(Vector3(tx, 0.0, tz))

	builder.spawn_tree_batch(mtn_trees, root, rng, builder.mat_tree_trunk, builder.mat_tree_crown_dark)
	builder.build_multimesh_unit_boxes(pav_xforms, pav_cols, builder.mat_building_roof, root)
	builder.build_multimesh_unit_boxes_plain(pav_poles, builder.mat_guardrail, root)
	builder.build_multimesh_unit_boxes(beacon_xforms, beacon_cols, builder.mat_beacon_red, root)
	builder.build_multimesh_unit_boxes_plain(summit_lights, builder.mat_lamp_bulb, root)
