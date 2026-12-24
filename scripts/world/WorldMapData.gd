extends RefCounted
class_name WorldMapData

const Loc = preload("res://scripts/utils/Loc.gd")

# 8 km x 6 km Archipelago World Bounds (6 Land Rows x 8 Columns = 48 Zones of 1 km x 1 km)
# Plus a 300 m South Strait (Z: +520 .. +820) crossed by 4 flat Sea Causeway Bridges.
#
#   X columns (unchanged from 8x2 so all original 16 zones stay at exact coordinates):
#     0: [-3520 .. -2500]  Col 1 (West)
#     1: [-2500 .. -1500]  Col 2
#     2: [-1500 ..  -500]  Col 3
#     3: [ -500 ..  +500]  Col 4 (City Center at 0,0)
#     4: [ +500 .. +1500]  Col 5
#     5: [+1500 .. +2500]  Col 6
#     6: [+2500 .. +3500]  Col 7
#     7: [+3500 .. +4520]  Col 8 (East)
#
#   Z rows:
#     Row 0 (H1..H8): [-3520 .. -2500]  Northern Highlands (Mainland)
#     Row 1 (M1..M8): [-2500 .. -1500]  Northern Midlands (Mainland)
#     Row 2 (N1..N8): [-1500 ..  -500]  Original North Row (Mainland)
#     Row 3 (S1..S8): [ -500 ..  +520]  Original South Row (Mainland)
#     --- South Strait Ocean Channel: [+520 .. +820] (4 Causeway Bridges) ---
#     Row 4 (B1..B8): [ +820 .. +1820]  South Bay Island (North half)
#     Row 5 (P1..P8): [+1820 .. +2840]  South Peninsula (South half)

const ISLAND_HALF_SIZE := 520.0
const MAP_MIN_X := -3520.0
const MAP_MAX_X := 4520.0
const MAP_MIN_Z := -3520.0
const MAP_MAX_Z := 2840.0

const MAINLAND_MIN_Z := -3520.0
const MAINLAND_MAX_Z := 520.0
const SOUTH_ISLAND_MIN_Z := 820.0
const SOUTH_ISLAND_MAX_Z := 2840.0

const DRIVE_MIN_X := -3450.0
const DRIVE_MAX_X := 4450.0
const DRIVE_MIN_Z := -3450.0
const DRIVE_MAX_Z := 2770.0

const OUTER_RAIL_MIN_X := -3456.0
const OUTER_RAIL_MAX_X := 4456.0
const OUTER_RAIL_MIN_Z := -3456.0
const OUTER_RAIL_MAX_Z := 2776.0

const MAINLAND_SOUTH_RAIL_Z := 456.0
const SOUTH_ISLAND_NORTH_RAIL_Z := 884.0
const STRAIT_BRIDGE_XS: Array[float] = [-2420.0, -420.0, 1500.0, 3420.0]

const LOOP_RADIUS := 420.0
const ROUNDABOUT_RADIUS := 36.0

# Landmarks preserved 1:1 from 8x2: Player Coastal Safehouse & City Police HQ (Zone S4 SE Quadrant)
const PLAYER_HOUSE_SPAWN := Vector3(342.0, 0.36, 368.0)
const PLAYER_HOUSE_YAW := PI
const PLAYER_GARAGE_PAD_XZ := Vector2(342.0, 368.0)

const POLICE_STATION_SPAWN := Vector3(235.0, 0.36, 208.0)
const POLICE_STATION_YAW := 0.0
const POLICE_STATION_XZ := Vector2(235.0, 236.0)


static func get_player_house_xz() -> Vector2:
	return PLAYER_GARAGE_PAD_XZ


static func get_police_station_xz() -> Vector2:
	return POLICE_STATION_XZ


static func is_out_of_bounds(pos: Vector3) -> bool:
	return pos.x < MAP_MIN_X + 10.0 or pos.x > MAP_MAX_X - 10.0 or pos.z < MAP_MIN_Z + 10.0 or pos.z > MAP_MAX_Z - 10.0


static func is_on_strait_bridge(x: float, z: float, half_w: float = 13.5) -> bool:
	if z < 410.0 or z > 930.0:
		return false
	for bx: float in STRAIT_BRIDGE_XS:
		if absf(x - bx) <= half_w:
			return true
	return false


static func is_in_strait_water(pos: Vector3) -> bool:
	if pos.z <= MAINLAND_MAX_Z - 4.0 or pos.z >= SOUTH_ISLAND_MIN_Z + 4.0:
		return false
	return not is_on_strait_bridge(pos.x, pos.z, 12.5)


static func get_nearest_bridge_safe_pos(pos: Vector3) -> Vector3:
	var best_x: float = STRAIT_BRIDGE_XS[0]
	var best_dx: float = absf(pos.x - best_x)
	for bx: float in STRAIT_BRIDGE_XS:
		var dx: float = absf(pos.x - bx)
		if dx < best_dx:
			best_dx = dx
			best_x = bx
	var safe_z: float = 420.0 if pos.z < 670.0 else 920.0
	return Vector3(best_x, 0.42, safe_z)


static func get_landmass_rects() -> Array[Rect2]:
	return [
		Rect2(MAP_MIN_X, MAINLAND_MIN_Z, MAP_MAX_X - MAP_MIN_X, MAINLAND_MAX_Z - MAINLAND_MIN_Z),
		Rect2(MAP_MIN_X, SOUTH_ISLAND_MIN_Z, MAP_MAX_X - MAP_MIN_X, SOUTH_ISLAND_MAX_Z - SOUTH_ISLAND_MIN_Z)
	]


static func get_strait_bridge_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for bx: float in STRAIT_BRIDGE_XS:
		out.append(Rect2(bx - 12.0, MAINLAND_MAX_Z - 8.0, 24.0, (SOUTH_ISLAND_MIN_Z - MAINLAND_MAX_Z) + 16.0))
	return out


static func get_zone_grid_def() -> Dictionary:
	return {
		"col_xs": [-3520.0, -2500.0, -1500.0, -500.0, 500.0, 1500.0, 2500.0, 3500.0, 4520.0],
		"rows": [
			{"tag": "H", "min_z": -3520.0, "max_z": -2500.0, "is_south_island": false},
			{"tag": "M", "min_z": -2500.0, "max_z": -1500.0, "is_south_island": false},
			{"tag": "N", "min_z": -1500.0, "max_z": -500.0,  "is_south_island": false},
			{"tag": "S", "min_z": -500.0,  "max_z": 520.0,   "is_south_island": false},
			{"tag": "B", "min_z": 820.0,   "max_z": 1820.0,  "is_south_island": true},
			{"tag": "P", "min_z": 1820.0,  "max_z": 2840.0,  "is_south_island": true}
		]
	}


# 2D road polylines (x, z) + width + kind ("highway", "coastal", "street", "touge", "rural", "bridge")
# Shared 1:1 between OpenWorldBuilder (3D), WaypointGraph (AI), Minimap2D & WorldMapOverlay
static func get_road_segments() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		# --- New Northern Expansion East-West Expressways (Rows H & M) ---
		{"a": Vector2(-3420.0, -3420.0), "b": Vector2(4420.0, -3420.0), "w": 20.0, "kind": "coastal"},
		{"a": Vector2(-3420.0, -2960.0), "b": Vector2(4420.0, -2960.0), "w": 16.0, "kind": "touge"},
		{"a": Vector2(-3420.0, -2420.0), "b": Vector2(4420.0, -2420.0), "w": 20.0, "kind": "highway"},
		{"a": Vector2(-3420.0, -1960.0), "b": Vector2(4420.0, -1960.0), "w": 16.0, "kind": "rural"},

		# --- Original 8 km Continuous East-West Expressways (Rows N & S) ---
		{"a": Vector2(-3420.0, -1420.0), "b": Vector2(4420.0, -1420.0), "w": 20.0, "kind": "highway"},
		{"a": Vector2(-3420.0, -960.0),  "b": Vector2(4420.0, -960.0),  "w": 16.0, "kind": "highway"},
		{"a": Vector2(-3420.0, -420.0),  "b": Vector2(4420.0, -420.0),  "w": 20.0, "kind": "highway"},
		{"a": Vector2(-3420.0, 420.0),   "b": Vector2(4420.0, 420.0),   "w": 20.0, "kind": "coastal"},

		# --- New South Island East-West Expressways (Rows B & P) ---
		{"a": Vector2(-3420.0, 920.0),   "b": Vector2(4420.0, 920.0),   "w": 20.0, "kind": "coastal"},
		{"a": Vector2(-3420.0, 1380.0),  "b": Vector2(4420.0, 1380.0),  "w": 16.0, "kind": "highway"},
		{"a": Vector2(-3420.0, 1860.0),  "b": Vector2(4420.0, 1860.0),  "w": 20.0, "kind": "highway"},
		{"a": Vector2(-3420.0, 2320.0),  "b": Vector2(4420.0, 2320.0),  "w": 16.0, "kind": "rural"},
		{"a": Vector2(-3420.0, 2740.0),  "b": Vector2(4420.0, 2740.0),  "w": 20.0, "kind": "coastal"},

		# --- Central South-Row East-West Spine (Z = 0, crossing Central Roundabout at 0,0) ---
		{"a": Vector2(-3420.0, 0.0),     "b": Vector2(-420.0, 0.0),     "w": 16.0, "kind": "highway"},
		{"a": Vector2(-420.0, 0.0),      "b": Vector2(-34.0, 0.0),      "w": 16.0, "kind": "street"},
		{"a": Vector2(34.0, 0.0),        "b": Vector2(420.0, 0.0),      "w": 16.0, "kind": "street"},
		{"a": Vector2(420.0, 0.0),       "b": Vector2(1500.0, 0.0),     "w": 16.0, "kind": "highway"},
		{"a": Vector2(1500.0, 0.0),      "b": Vector2(4420.0, 0.0),     "w": 14.0, "kind": "rural"},

		# --- Mainland North-South Full-Height Expressways (Z: -3420 .. +420) ---
		{"a": Vector2(-3420.0, -3420.0), "b": Vector2(-3420.0, 420.0),  "w": 20.0, "kind": "highway"},
		{"a": Vector2(-2420.0, -3420.0), "b": Vector2(-2420.0, 420.0),  "w": 18.0, "kind": "highway"},
		{"a": Vector2(-1420.0, -3420.0), "b": Vector2(-1420.0, 420.0),  "w": 20.0, "kind": "highway"},
		{"a": Vector2(-420.0, -3420.0),  "b": Vector2(-420.0, 420.0),   "w": 20.0, "kind": "highway"},
		{"a": Vector2(0.0, -3420.0),     "b": Vector2(0.0, -34.0),      "w": 16.0, "kind": "street"},
		{"a": Vector2(0.0, 34.0),        "b": Vector2(0.0, 420.0),      "w": 16.0, "kind": "street"},
		{"a": Vector2(420.0, -3420.0),   "b": Vector2(420.0, 420.0),    "w": 20.0, "kind": "coastal"},
		{"a": Vector2(1500.0, -3420.0),  "b": Vector2(1500.0, 420.0),   "w": 18.0, "kind": "rural"},
		{"a": Vector2(2420.0, -3420.0),  "b": Vector2(2420.0, 420.0),   "w": 18.0, "kind": "rural"},
		{"a": Vector2(3420.0, -3420.0),  "b": Vector2(3420.0, 420.0),   "w": 18.0, "kind": "rural"},
		{"a": Vector2(4420.0, -3420.0),  "b": Vector2(4420.0, 420.0),   "w": 20.0, "kind": "coastal"},

		# --- 4 South Strait Sea Causeway Bridges (Z: +420 .. +920) ---
		{"a": Vector2(-2420.0, 420.0),   "b": Vector2(-2420.0, 920.0),  "w": 20.0, "kind": "bridge"},
		{"a": Vector2(-420.0, 420.0),    "b": Vector2(-420.0, 920.0),   "w": 20.0, "kind": "bridge"},
		{"a": Vector2(1500.0, 420.0),    "b": Vector2(1500.0, 920.0),   "w": 20.0, "kind": "bridge"},
		{"a": Vector2(3420.0, 420.0),    "b": Vector2(3420.0, 920.0),   "w": 20.0, "kind": "bridge"},

		# --- South Island North-South Expressways (Z: +920 .. +2740) ---
		{"a": Vector2(-3420.0, 920.0),   "b": Vector2(-3420.0, 2740.0), "w": 20.0, "kind": "coastal"},
		{"a": Vector2(-2420.0, 920.0),   "b": Vector2(-2420.0, 2740.0), "w": 18.0, "kind": "highway"},
		{"a": Vector2(-1420.0, 920.0),   "b": Vector2(-1420.0, 2740.0), "w": 18.0, "kind": "highway"},
		{"a": Vector2(-420.0, 920.0),    "b": Vector2(-420.0, 2740.0),  "w": 20.0, "kind": "highway"},
		{"a": Vector2(0.0, 920.0),       "b": Vector2(0.0, 2740.0),     "w": 16.0, "kind": "street"},
		{"a": Vector2(420.0, 920.0),     "b": Vector2(420.0, 2740.0),   "w": 18.0, "kind": "highway"},
		{"a": Vector2(1500.0, 920.0),    "b": Vector2(1500.0, 2740.0),  "w": 18.0, "kind": "highway"},
		{"a": Vector2(2420.0, 920.0),    "b": Vector2(2420.0, 2740.0),  "w": 16.0, "kind": "rural"},
		{"a": Vector2(3420.0, 920.0),    "b": Vector2(3420.0, 2740.0),  "w": 18.0, "kind": "highway"},
		{"a": Vector2(4420.0, 920.0),    "b": Vector2(4420.0, 2740.0),  "w": 20.0, "kind": "coastal"},

		# --- Zone S3: Pelabuhan Barat local streets (-1500..-500) ---
		{"a": Vector2(-960.0, -420.0),   "b": Vector2(-960.0, 420.0),   "w": 16.0, "kind": "street"},
		{"a": Vector2(-620.0, -420.0),   "b": Vector2(-620.0, 420.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(-1420.0, 180.0),   "b": Vector2(-420.0, 180.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(-1420.0, -180.0),  "b": Vector2(-620.0, -180.0),  "w": 14.0, "kind": "street"},

		# --- Zone S4: Pusat Bandar local grid (-500..+500) ---
		{"a": Vector2(-160.0, -180.0),   "b": Vector2(-160.0, 420.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(160.0, -420.0),    "b": Vector2(160.0, 420.0),    "w": 14.0, "kind": "street"},
		{"a": Vector2(-420.0, 180.0),    "b": Vector2(420.0, 180.0),    "w": 14.0, "kind": "street"},
		{"a": Vector2(-180.0, -180.0),   "b": Vector2(420.0, -180.0),   "w": 14.0, "kind": "street"},

		# --- Mountain Pass / Touge (NW Quadrant of Bandar, flush at Z=-409.5) ---
		{"a": Vector2(-180.0, -180.0),   "b": Vector2(-320.0, -180.0),  "w": 13.0, "kind": "touge"},
		{"a": Vector2(-320.0, -180.0),   "b": Vector2(-320.0, -335.0),  "w": 13.0, "kind": "touge"},
		{"a": Vector2(-320.0, -335.0),   "b": Vector2(-165.0, -335.0),  "w": 13.0, "kind": "touge"},
		{"a": Vector2(-165.0, -335.0),   "b": Vector2(-165.0, -409.5),  "w": 13.0, "kind": "touge"},

		# --- Zone S5: Kawasan Lapang & Airstrip (+500..+1500) ---
		{"a": Vector2(760.0, -420.0),    "b": Vector2(760.0, 420.0),    "w": 14.0, "kind": "street"},
		{"a": Vector2(1280.0, -420.0),   "b": Vector2(1280.0, 420.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(420.0, 180.0),     "b": Vector2(1500.0, 180.0),   "w": 14.0, "kind": "street"},

		# --- Zone S6: Desa Timur (+1500..+2500) ---
		{"a": Vector2(1820.0, -420.0),   "b": Vector2(1820.0, 420.0),   "w": 14.0, "kind": "rural"},
		{"a": Vector2(2160.0, -420.0),   "b": Vector2(2160.0, 420.0),   "w": 12.0, "kind": "rural"},
		{"a": Vector2(1500.0, -180.0),   "b": Vector2(2420.0, -180.0),  "w": 12.0, "kind": "rural"},
		{"a": Vector2(1500.0, 180.0),    "b": Vector2(2420.0, 180.0),   "w": 12.0, "kind": "rural"}
	]
	return out


# Existing NE Dockyard & Drift Arena Pad inside Bandar
static func get_industrial_pad_rect() -> Rect2:
	return Rect2(185.0, -395.0, 210.0, 190.0)


# Zone S3 Pelabuhan Barat Main Container Yard Pad
static func get_port_pad_rect() -> Rect2:
	return Rect2(-1390.0, -395.0, 405.0, 195.0)


# Zone S5 Kawasan Lapang Airstrip Runway Pad
static func get_airstrip_rect() -> Rect2:
	return Rect2(790.0, -255.0, 460.0, 90.0)


# Repair / Pay&Spray Stations distributed across the 8 km x 6 km archipelago (21 stations)
# First 9 stations preserved at exact original 8x2 coordinates + 12 new expansion stations
static func get_repair_stations() -> Array[Vector2]:
	var out: Array[Vector2] = [
		# Original 9 stations (S & N rows)
		Vector2(-2920.0, 90.0),
		Vector2(-1040.0, 90.0),
		Vector2(-115.0, 95.0),
		Vector2(1020.0, 90.0),
		Vector2(2920.0, 90.0),
		Vector2(-1920.0, -870.0),
		Vector2(210.0, -870.0),
		Vector2(1960.0, -870.0),
		Vector2(3920.0, -870.0),

		# New Northern Highlands (Row H: 3 stations)
		Vector2(-2920.0, -2870.0),
		Vector2(210.0, -2870.0),
		Vector2(3920.0, -2870.0),

		# New Northern Midlands (Row M: 3 stations)
		Vector2(-1920.0, -1870.0),
		Vector2(1020.0, -1870.0),
		Vector2(2920.0, -1870.0),

		# New South Bay Island (Row B: 3 stations)
		Vector2(-2920.0, 1290.0),
		Vector2(210.0, 1290.0),
		Vector2(3920.0, 1290.0),

		# New South Peninsula (Row P: 3 stations)
		Vector2(-1920.0, 2230.0),
		Vector2(1020.0, 2230.0),
		Vector2(2920.0, 2230.0)
	]
	return out


# Stunt Launch Ramps (x, z) - safely clear of main traffic lanes
static func get_stunt_ramps() -> Array[Vector2]:
	var out: Array[Vector2] = [
		Vector2(235.0, -355.0),
		Vector2(345.0, -255.0),
		Vector2(120.0, 448.0),
		Vector2(930.0, -85.0),
		Vector2(1110.0, -85.0),
		Vector2(-2720.0, 310.0),
		Vector2(-2220.0, -640.0),
		Vector2(3760.0, 220.0),
		Vector2(4140.0, 220.0)
	]
	return out


# Language-independent check for downtown speeding enforcement (WantedSystem)
static func is_city_center(pos: Vector3) -> bool:
	var x: float = pos.x
	var z: float = pos.z
	if z < -500.0 or z > 520.0:
		return false
	if x < -500.0 or x >= 500.0:
		return false
	if x <= -155.0 and z <= -155.0:
		return false
	if x >= 165.0 and z <= -170.0:
		return false
	if z >= 350.0 or z <= -350.0:
		return false
	return true


static func _col_index_from_x(x: float) -> int:
	if x < -2500.0:
		return 1
	if x < -1500.0:
		return 2
	if x < -500.0:
		return 3
	if x < 500.0:
		return 4
	if x < 1500.0:
		return 5
	if x < 2500.0:
		return 6
	if x < 3500.0:
		return 7
	return 8


# Fasa U1: Short zone code badge (H1..H8, M1..M8, N1..N8, S1..S8, B1..B8, P1..P8, BR)
static func get_zone_code(pos: Vector3) -> String:
	var col: int = _col_index_from_x(pos.x)
	var z: float = pos.z
	if z < -2500.0:
		return "H%d" % col
	if z < -1500.0:
		return "M%d" % col
	if z < -500.0:
		return "N%d" % col
	if z <= MAINLAND_MAX_Z:
		return "S%d" % col
	if z < SOUTH_ISLAND_MIN_Z:
		return "BR"
	if z < 1820.0:
		return "B%d" % col
	return "P%d" % col


# Determine current driving zone name from player's 3D position (48 Zones + Strait Bridge, Bilingual)
static func get_zone_name(pos: Vector3) -> String:
	var x: float = pos.x
	var z: float = pos.z

	# Row H: Northern Highlands (Z < -2500)
	if z < -2500.0:
		return Loc.t("zone_h%d" % _col_index_from_x(x))

	# Row M: Northern Midlands (-2500 <= Z < -1500)
	if z < -1500.0:
		return Loc.t("zone_m%d" % _col_index_from_x(x))

	# Row N: Original North Row (-1500 <= Z < -500)
	if z < -500.0:
		if x < -2500.0:
			if pos.y > 10.0:
				return Loc.t("zone_n1_summit")
			return Loc.t("zone_n1")
		if x < -1500.0:
			if pos.y > 10.0:
				return Loc.t("zone_n2_upper")
			return Loc.t("zone_n2")
		if x < -500.0:
			return Loc.t("zone_n3")
		if x < 500.0:
			return Loc.t("zone_n4")
		if x < 1500.0:
			return Loc.t("zone_n5")
		if x < 2500.0:
			if pos.y > 4.5:
				return Loc.t("zone_n6_bridge")
			return Loc.t("zone_n6")
		if x < 3500.0:
			if pos.y > 8.0:
				return Loc.t("zone_n7_overlook")
			return Loc.t("zone_n7")
		if pos.y > 26.0:
			return Loc.t("zone_n8_summit")
		if pos.y > 8.0:
			return Loc.t("zone_n8_pass")
		return Loc.t("zone_n8")

	# Row S: Original South Row (-500 <= Z <= 520)
	if z <= MAINLAND_MAX_Z:
		if x < -2500.0:
			if pos.y > 8.0:
				return Loc.t("zone_s1_cliff")
			return Loc.t("zone_s1")
		if x < -1500.0:
			return Loc.t("zone_s2")
		if x < -500.0:
			return Loc.t("zone_s3")
		if x < 500.0:
			if x <= -155.0 and z <= -155.0:
				if pos.y > 18.0:
					return Loc.t("zone_s4_touge_summit")
				return Loc.t("zone_s4_touge")
			if x >= 165.0 and z <= -170.0:
				return Loc.t("zone_s4_dock")
			if x >= 295.0 and x <= 385.0 and z >= 325.0 and z <= 405.0:
				return Loc.t("zone_s4_home")
			if x >= 190.0 and x <= 280.0 and z >= 186.0 and z <= 272.0:
				return Loc.t("zone_s4_police")
			if z >= 350.0:
				return Loc.t("zone_s4_coastal")
			if z <= -350.0:
				return Loc.t("zone_s4_ring")
			return Loc.t("zone_s4_city")
		if x < 1500.0:
			return Loc.t("zone_s5")
		if x < 2500.0:
			return Loc.t("zone_s6")
		if x < 3500.0:
			return Loc.t("zone_s7")
		return Loc.t("zone_s8")

	# South Strait Crossing (520 < Z < 820)
	if z < SOUTH_ISLAND_MIN_Z:
		return Loc.t("zone_strait_bridge")

	# Row B: South Bay Island (820 <= Z < 1820)
	if z < 1820.0:
		return Loc.t("zone_b%d" % _col_index_from_x(x))

	# Row P: South Peninsula (Z >= 1820)
	return Loc.t("zone_p%d" % _col_index_from_x(x))
