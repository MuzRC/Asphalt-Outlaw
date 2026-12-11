extends RefCounted
class_name WorldMapData

# 8 km x 2 km Elongated Island Bounds (2 Rows x 8 Columns = 16 Zones of 1 km x 1 km):
#   X columns:
#     0: [-3520 .. -2500]  Barat 3
#     1: [-2500 .. -1500]  Barat 2
#     2: [-1500 ..  -500]  Pelabuhan Barat (S) / Utara 2 (N)
#     3: [ -500 ..  +500]  Pusat Bandar (S, centered at 0,0) / Utara 3 (N)
#     4: [ +500 .. +1500]  Kawasan Lapang (S) / Utara 4 (N)
#     5: [+1500 .. +2500]  Desa Timur (S) / Utara 5 (N)
#     6: [+2500 .. +3500]  Timur 2
#     7: [+3500 .. +4520]  Timur 3
#   Z rows:
#     North Row: [-1520 .. -500]
#     South Row: [ -500 .. +520]
const ISLAND_HALF_SIZE := 520.0
const MAP_MIN_X := -3520.0
const MAP_MAX_X := 4520.0
const MAP_MIN_Z := -1520.0
const MAP_MAX_Z := 520.0

const DRIVE_MIN_X := -3450.0
const DRIVE_MAX_X := 4450.0
const DRIVE_MIN_Z := -1450.0
const DRIVE_MAX_Z := 450.0

const OUTER_RAIL_MIN_X := -3456.0
const OUTER_RAIL_MAX_X := 4456.0
const OUTER_RAIL_MIN_Z := -1456.0
const OUTER_RAIL_MAX_Z := 456.0

const LOOP_RADIUS := 420.0
const ROUNDABOUT_RADIUS := 36.0


static func is_out_of_bounds(pos: Vector3) -> bool:
	return pos.x < MAP_MIN_X + 10.0 or pos.x > MAP_MAX_X - 10.0 or pos.z < MAP_MIN_Z + 10.0 or pos.z > MAP_MAX_Z - 10.0


# 2D road polylines (x, z) + width + kind ("highway", "coastal", "street", "touge", "rural")
# Shared 1:1 between OpenWorldBuilder (3D), WaypointGraph (AI), Minimap2D & WorldMapOverlay
static func get_road_segments() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		# --- 8 km Continuous East-West Expressways ---
		{"a": Vector2(-3420.0, -1420.0), "b": Vector2(4420.0, -1420.0), "w": 20.0, "kind": "highway"},
		{"a": Vector2(-3420.0, -960.0),  "b": Vector2(4420.0, -960.0),  "w": 16.0, "kind": "highway"},
		{"a": Vector2(-3420.0, -420.0),  "b": Vector2(4420.0, -420.0),  "w": 20.0, "kind": "highway"},
		{"a": Vector2(-3420.0, 420.0),   "b": Vector2(4420.0, 420.0),   "w": 20.0, "kind": "coastal"},

		# --- Central South-Row East-West Spine (Z = 0, crossing Central Roundabout at 0,0) ---
		{"a": Vector2(-3420.0, 0.0),     "b": Vector2(-420.0, 0.0),     "w": 16.0, "kind": "highway"},
		{"a": Vector2(-420.0, 0.0),      "b": Vector2(-34.0, 0.0),      "w": 16.0, "kind": "street"},
		{"a": Vector2(34.0, 0.0),        "b": Vector2(420.0, 0.0),      "w": 16.0, "kind": "street"},
		{"a": Vector2(420.0, 0.0),       "b": Vector2(1500.0, 0.0),     "w": 16.0, "kind": "highway"},
		{"a": Vector2(1500.0, 0.0),      "b": Vector2(4420.0, 0.0),     "w": 14.0, "kind": "rural"},

		# --- Major North-South Full-Height Expressways (Z: -1420 .. +420) ---
		{"a": Vector2(-3420.0, -1420.0), "b": Vector2(-3420.0, 420.0),  "w": 20.0, "kind": "highway"},
		{"a": Vector2(-2420.0, -1420.0), "b": Vector2(-2420.0, 420.0),  "w": 16.0, "kind": "highway"},
		{"a": Vector2(-1420.0, -1420.0), "b": Vector2(-1420.0, 420.0),  "w": 20.0, "kind": "highway"},
		{"a": Vector2(-420.0, -1420.0),  "b": Vector2(-420.0, 420.0),   "w": 20.0, "kind": "highway"},
		{"a": Vector2(0.0, -1420.0),     "b": Vector2(0.0, -34.0),      "w": 16.0, "kind": "street"},
		{"a": Vector2(0.0, 34.0),        "b": Vector2(0.0, 420.0),      "w": 16.0, "kind": "street"},
		{"a": Vector2(420.0, -1420.0),   "b": Vector2(420.0, 420.0),    "w": 20.0, "kind": "coastal"},
		{"a": Vector2(1500.0, -1420.0),  "b": Vector2(1500.0, 420.0),   "w": 16.0, "kind": "rural"},
		{"a": Vector2(2420.0, -1420.0),  "b": Vector2(2420.0, 420.0),   "w": 18.0, "kind": "rural"},
		{"a": Vector2(3420.0, -1420.0),  "b": Vector2(3420.0, 420.0),   "w": 16.0, "kind": "rural"},
		{"a": Vector2(4420.0, -1420.0),  "b": Vector2(4420.0, 420.0),   "w": 20.0, "kind": "coastal"},

		# --- Zone S2: Pelabuhan Barat local streets (-1500..-500) ---
		{"a": Vector2(-960.0, -420.0),   "b": Vector2(-960.0, 420.0),   "w": 16.0, "kind": "street"},
		{"a": Vector2(-620.0, -420.0),   "b": Vector2(-620.0, 420.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(-1420.0, 180.0),   "b": Vector2(-420.0, 180.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(-1420.0, -180.0),  "b": Vector2(-620.0, -180.0),  "w": 14.0, "kind": "street"},

		# --- Zone S3: Pusat Bandar local grid (-500..+500) ---
		{"a": Vector2(-160.0, -180.0),   "b": Vector2(-160.0, 420.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(160.0, -420.0),    "b": Vector2(160.0, 420.0),    "w": 14.0, "kind": "street"},
		{"a": Vector2(-420.0, 180.0),    "b": Vector2(420.0, 180.0),    "w": 14.0, "kind": "street"},
		{"a": Vector2(-180.0, -180.0),   "b": Vector2(420.0, -180.0),   "w": 14.0, "kind": "street"},

		# --- Mountain Pass / Touge (NW Quadrant of Bandar, flush at Z=-409.5) ---
		{"a": Vector2(-180.0, -180.0),   "b": Vector2(-320.0, -180.0),  "w": 13.0, "kind": "touge"},
		{"a": Vector2(-320.0, -180.0),   "b": Vector2(-320.0, -335.0),  "w": 13.0, "kind": "touge"},
		{"a": Vector2(-320.0, -335.0),   "b": Vector2(-165.0, -335.0),  "w": 13.0, "kind": "touge"},
		{"a": Vector2(-165.0, -335.0),   "b": Vector2(-165.0, -409.5),  "w": 13.0, "kind": "touge"},

		# --- Zone S4: Kawasan Lapang & Airstrip (+500..+1500) ---
		{"a": Vector2(760.0, -420.0),    "b": Vector2(760.0, 420.0),    "w": 14.0, "kind": "street"},
		{"a": Vector2(1280.0, -420.0),   "b": Vector2(1280.0, 420.0),   "w": 14.0, "kind": "street"},
		{"a": Vector2(420.0, 180.0),     "b": Vector2(1500.0, 180.0),   "w": 14.0, "kind": "street"},

		# --- Zone S5: Desa Timur (+1500..+2500) ---
		{"a": Vector2(1820.0, -420.0),   "b": Vector2(1820.0, 420.0),   "w": 14.0, "kind": "rural"},
		{"a": Vector2(2160.0, -420.0),   "b": Vector2(2160.0, 420.0),   "w": 12.0, "kind": "rural"},
		{"a": Vector2(1500.0, -180.0),   "b": Vector2(2420.0, -180.0),  "w": 12.0, "kind": "rural"},
		{"a": Vector2(1500.0, 180.0),    "b": Vector2(2420.0, 180.0),   "w": 12.0, "kind": "rural"}
	]
	return out


# Existing NE Dockyard & Drift Arena Pad inside Bandar
static func get_industrial_pad_rect() -> Rect2:
	return Rect2(185.0, -395.0, 210.0, 190.0)


# Zone S2 Pelabuhan Barat Main Container Yard Pad
static func get_port_pad_rect() -> Rect2:
	return Rect2(-1390.0, -395.0, 405.0, 195.0)


# Zone S4 Kawasan Lapang Airstrip Runway Pad
static func get_airstrip_rect() -> Rect2:
	return Rect2(790.0, -255.0, 460.0, 90.0)


# Repair / Pay&Spray Stations distributed across the 8 km x 2 km island (9 stations)
static func get_repair_stations() -> Array[Vector2]:
	var out: Array[Vector2] = [
		Vector2(-2920.0, 90.0),
		Vector2(-1040.0, 90.0),
		Vector2(-115.0, 95.0),
		Vector2(1020.0, 90.0),
		Vector2(2920.0, 90.0),
		Vector2(-1920.0, -870.0),
		Vector2(210.0, -870.0),
		Vector2(1960.0, -870.0),
		Vector2(3920.0, -870.0)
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


# Determine current driving zone name from player's 3D position (16 Zones)
static func get_zone_name(pos: Vector3) -> String:
	var x: float = pos.x
	var z: float = pos.z

	# North Row (Z < -500): 8 Zones
	if z < -500.0:
		if x < -2500.0:
			if pos.y > 10.0:
				return "PUNCAK EMPANGAN BARAT LAUT"
			return "ZON EMPANGAN & TASIK"
		if x < -1500.0:
			if pos.y > 10.0:
				return "TERES ATAS KUARI"
			return "ZON KUARI & PEMBINAAN"
		if x < -500.0:
			return "ZON TAMAN PERINDUSTRIAN"
		if x < 500.0:
			return "ZON PINGGIR BANDAR"
		if x < 1500.0:
			return "ZON LADANG & HUTAN SIMPAN"
		if x < 2500.0:
			if pos.y > 4.5:
				return "JAMBATAN LEMBAH DESA"
			return "ZON LEMBAH DESA & SUNGAI"
		if x < 3500.0:
			if pos.y > 8.0:
				return "TINJAUAN KAKI BUKIT"
			return "ZON KAKI BUKIT & RIMBA"
		if pos.y > 26.0:
			return "PUNCAK TOUGE TIMUR LAUT"
		if pos.y > 8.0:
			return "LALUAN GUNUNG TOUGE 2"
		return "ZON PUNCAK TIMUR LAUT"

	# South Row (Z >= -500): 8 Zones
	if x < -2500.0:
		if pos.y > 8.0:
			return "TEBING RUMAH API BARAT"
		return "ZON TANJUNG BARAT & RUMAH API"
	if x < -1500.0:
		return "ZON DEPOH & LOJI MINYAK"
	if x < -500.0:
		return "ZON PELABUHAN BARAT"
	if x < 500.0:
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
	if x < 1500.0:
		return "ZON KAWASAN LAPANG"
	if x < 2500.0:
		return "ZON DESA TIMUR"
	if x < 3500.0:
		return "ZON PEKAN PANTAI & RESORT"
	return "ZON TANJUNG TIMUR & LITAR DRIFT"
