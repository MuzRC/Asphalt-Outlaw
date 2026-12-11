extends RefCounted
class_name WorldMapData

# 4 km x 1 km Elongated Island Bounds (4 Distinct Zones along X-axis):
#   Zone 1 Pelabuhan Barat  : X [-1520 .. -500]
#   Zone 2 Pusat Bandar     : X [ -500 ..  +500] (centered at 0,0)
#   Zone 3 Kawasan Lapang   : X [ +500 .. +1500]
#   Zone 4 Desa Timur       : X [+1500 .. +2520]
const ISLAND_HALF_SIZE := 520.0
const MAP_MIN_X := -1520.0
const MAP_MAX_X := 2520.0
const MAP_MIN_Z := -520.0
const MAP_MAX_Z := 520.0

const DRIVE_MIN_X := -1450.0
const DRIVE_MAX_X := 2450.0
const DRIVE_MIN_Z := -450.0
const DRIVE_MAX_Z := 450.0

const OUTER_RAIL_MIN_X := -1456.0
const OUTER_RAIL_MAX_X := 2456.0
const OUTER_RAIL_MIN_Z := -456.0
const OUTER_RAIL_MAX_Z := 456.0

const LOOP_RADIUS := 420.0
const ROUNDABOUT_RADIUS := 36.0


static func is_out_of_bounds(pos: Vector3) -> bool:
	return pos.x < MAP_MIN_X + 10.0 or pos.x > MAP_MAX_X - 10.0 or pos.z < MAP_MIN_Z + 10.0 or pos.z > MAP_MAX_Z - 10.0


# 2D road polylines (x, z) + width + kind ("highway", "coastal", "street", "touge", "rural")
# Shared 1:1 between OpenWorldBuilder (3D), WaypointGraph (AI), Minimap2D & WorldMapOverlay
static func get_road_segments() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		# --- 4 km Continuous East-West Expressways (North & South Coastal) ---
		{"a": Vector2(-1420.0, -420.0), "b": Vector2(2420.0, -420.0), "w": 20.0, "kind": "highway"},
		{"a": Vector2(-1420.0, 420.0),  "b": Vector2(2420.0, 420.0),  "w": 20.0, "kind": "coastal"},

		# --- Central East-West Arterial Spine (crossing Central Roundabout at 0,0) ---
		{"a": Vector2(-1420.0, 0.0),    "b": Vector2(-420.0, 0.0),    "w": 16.0, "kind": "highway"},
		{"a": Vector2(-420.0, 0.0),     "b": Vector2(-34.0, 0.0),     "w": 16.0, "kind": "street"},
		{"a": Vector2(34.0, 0.0),       "b": Vector2(420.0, 0.0),     "w": 16.0, "kind": "street"},
		{"a": Vector2(420.0, 0.0),      "b": Vector2(1500.0, 0.0),    "w": 16.0, "kind": "highway"},
		{"a": Vector2(1500.0, 0.0),     "b": Vector2(2420.0, 0.0),    "w": 14.0, "kind": "rural"},

		# --- Zone 1: Pelabuhan Barat (-1500..-500) ---
		{"a": Vector2(-1420.0, -420.0), "b": Vector2(-1420.0, 420.0), "w": 20.0, "kind": "highway"},
		{"a": Vector2(-960.0, -420.0),  "b": Vector2(-960.0, 420.0),  "w": 16.0, "kind": "street"},
		{"a": Vector2(-620.0, -420.0),  "b": Vector2(-620.0, 420.0),  "w": 14.0, "kind": "street"},
		{"a": Vector2(-1420.0, 180.0),  "b": Vector2(-420.0, 180.0),  "w": 14.0, "kind": "street"},
		{"a": Vector2(-1420.0, -180.0), "b": Vector2(-620.0, -180.0), "w": 14.0, "kind": "street"},

		# --- Zone 2: Pusat Bandar (-500..+500) ---
		{"a": Vector2(-420.0, -420.0),  "b": Vector2(-420.0, 420.0),  "w": 20.0, "kind": "highway"},
		{"a": Vector2(420.0, -420.0),   "b": Vector2(420.0, 420.0),   "w": 20.0, "kind": "coastal"},
		{"a": Vector2(0.0, -420.0),     "b": Vector2(0.0, -34.0),     "w": 16.0, "kind": "street"},
		{"a": Vector2(0.0, 34.0),       "b": Vector2(0.0, 420.0),     "w": 16.0, "kind": "street"},
		{"a": Vector2(-160.0, -180.0),  "b": Vector2(-160.0, 420.0),  "w": 14.0, "kind": "street"},
		{"a": Vector2(160.0, -420.0),   "b": Vector2(160.0, 420.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(-420.0, 180.0),   "b": Vector2(420.0, 180.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(-180.0, -180.0),  "b": Vector2(420.0, -180.0),  "w": 14.0, "kind": "street"},

		# --- Mountain Pass / Touge (NW Quadrant of Bandar, flush at North Highway Z=-409.5) ---
		{"a": Vector2(-180.0, -180.0),  "b": Vector2(-320.0, -180.0), "w": 13.0, "kind": "touge"},
		{"a": Vector2(-320.0, -180.0),  "b": Vector2(-320.0, -335.0), "w": 13.0, "kind": "touge"},
		{"a": Vector2(-320.0, -335.0),  "b": Vector2(-165.0, -335.0), "w": 13.0, "kind": "touge"},
		{"a": Vector2(-165.0, -335.0),  "b": Vector2(-165.0, -409.5), "w": 13.0, "kind": "touge"},

		# --- Zone 3: Kawasan Lapang & Landasan Terbang (+500..+1500) ---
		{"a": Vector2(760.0, -420.0),   "b": Vector2(760.0, 420.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(1280.0, -420.0),  "b": Vector2(1280.0, 420.0),  "w": 14.0, "kind": "street"},
		{"a": Vector2(420.0, 180.0),    "b": Vector2(1500.0, 180.0),  "w": 14.0, "kind": "street"},

		# --- Zone 4: Desa Timur (+1500..+2500) ---
		{"a": Vector2(1500.0, -420.0),  "b": Vector2(1500.0, 420.0),  "w": 14.0, "kind": "rural"},
		{"a": Vector2(1820.0, -420.0),  "b": Vector2(1820.0, 420.0),  "w": 14.0, "kind": "rural"},
		{"a": Vector2(2160.0, -420.0),  "b": Vector2(2160.0, 420.0),  "w": 12.0, "kind": "rural"},
		{"a": Vector2(2420.0, -420.0),  "b": Vector2(2420.0, 420.0),  "w": 18.0, "kind": "coastal"},
		{"a": Vector2(1500.0, -180.0),  "b": Vector2(2420.0, -180.0), "w": 12.0, "kind": "rural"},
		{"a": Vector2(1500.0, 180.0),   "b": Vector2(2420.0, 180.0),  "w": 12.0, "kind": "rural"}
	]
	return out


# Existing NE Dockyard & Drift Arena Pad inside Bandar
static func get_industrial_pad_rect() -> Rect2:
	return Rect2(185.0, -395.0, 210.0, 190.0)


# Zone 1 Pelabuhan Barat Main Container Yard Pad
static func get_port_pad_rect() -> Rect2:
	return Rect2(-1390.0, -395.0, 405.0, 195.0)


# Zone 3 Kawasan Lapang Airstrip Runway Pad
static func get_airstrip_rect() -> Rect2:
	return Rect2(790.0, -255.0, 460.0, 90.0)


# Repair / Pay&Spray Stations (1 in each of the 4 zones)
static func get_repair_stations() -> Array[Vector2]:
	var out: Array[Vector2] = [
		Vector2(-990.0, 90.0),
		Vector2(-115.0, 95.0),
		Vector2(1020.0, 90.0),
		Vector2(1855.0, -90.0)
	]
	return out


# Stunt Launch Ramps (x, z) - safely clear of main traffic lanes
static func get_stunt_ramps() -> Array[Vector2]:
	var out: Array[Vector2] = [
		Vector2(235.0, -355.0),
		Vector2(345.0, -255.0),
		Vector2(120.0, 448.0)
	]
	return out


# Determine current driving zone name from player's 3D position
static func get_zone_name(pos: Vector3) -> String:
	var x: float = pos.x
	var z: float = pos.z
	if x < -500.0:
		return "ZON PELABUHAN BARAT"
	if x > 1500.0:
		return "ZON DESA TIMUR"
	if x > 500.0:
		return "ZON KAWASAN LAPANG"
	if x <= -155.0 and z <= -155.0:
		if pos.y > 18.0:
			return "PUNCAK BUKIT TOUGE"
		return "ZON BUKIT TOUGE"
	if x >= 165.0 and z <= -170.0:
		return "PELABUHAN & ARENA DRIFT"
	if z >= 350.0:
		return "LEBUHRAYA PESISIR"
	if z <= -350.0:
		return "LEBUHRAYA LINGKARAN"
	return "PUSAT BANDAR"
