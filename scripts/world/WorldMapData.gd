extends RefCounted
class_name WorldMapData

const ISLAND_HALF_SIZE := 520.0
const LOOP_RADIUS := 420.0
const ROUNDABOUT_RADIUS := 36.0


# 2D road polylines (x, z) + width + kind ("highway", "coastal", "street", "touge")
# Shared 1:1 between OpenWorldBuilder (3D) and Minimap2D (2D)
static func get_road_segments() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		# --- Outer Main Loop Highway (4 lanes, 20m wide) ---
		{"a": Vector2(-420.0, -420.0), "b": Vector2(420.0, -420.0), "w": 20.0, "kind": "highway"},
		{"a": Vector2(-420.0, 420.0),  "b": Vector2(420.0, 420.0),  "w": 20.0, "kind": "coastal"},
		{"a": Vector2(-420.0, -420.0), "b": Vector2(-420.0, 420.0), "w": 20.0, "kind": "highway"},
		{"a": Vector2(420.0, -420.0),  "b": Vector2(420.0, 420.0),  "w": 20.0, "kind": "coastal"},

		# --- Central Arterial Spines (16m wide, crossing Central Roundabout at 0,0) ---
		{"a": Vector2(0.0, -420.0),    "b": Vector2(0.0, -34.0),    "w": 16.0, "kind": "street"},
		{"a": Vector2(0.0, 34.0),      "b": Vector2(0.0, 420.0),    "w": 16.0, "kind": "street"},
		{"a": Vector2(-420.0, 0.0),    "b": Vector2(-34.0, 0.0),    "w": 16.0, "kind": "street"},
		{"a": Vector2(34.0, 0.0),      "b": Vector2(420.0, 0.0),    "w": 16.0, "kind": "street"},

		# --- Urban Core Grid Avenues (14m wide) ---
		{"a": Vector2(-160.0, -180.0), "b": Vector2(-160.0, 420.0), "w": 14.0, "kind": "street"},
		{"a": Vector2(160.0, -420.0),  "b": Vector2(160.0, 420.0),  "w": 14.0, "kind": "street"},
		{"a": Vector2(-420.0, 180.0),  "b": Vector2(420.0, 180.0),  "w": 14.0, "kind": "street"},
		{"a": Vector2(-180.0, -180.0), "b": Vector2(420.0, -180.0), "w": 14.0, "kind": "street"},

		# --- Mountain Pass / Touge (NW Quadrant, Elevated Switchbacks, flush at North Highway edge Z=-409.5) ---
		{"a": Vector2(-180.0, -180.0), "b": Vector2(-320.0, -180.0), "w": 13.0, "kind": "touge"},
		{"a": Vector2(-320.0, -180.0), "b": Vector2(-320.0, -335.0), "w": 13.0, "kind": "touge"},
		{"a": Vector2(-320.0, -335.0), "b": Vector2(-165.0, -335.0), "w": 13.0, "kind": "touge"},
		{"a": Vector2(-165.0, -335.0), "b": Vector2(-165.0, -409.5), "w": 13.0, "kind": "touge"}
	]
	return out


# Industrial Dockyard & Drift Arena Pad (NE Quadrant)
static func get_industrial_pad_rect() -> Rect2:
	return Rect2(185.0, -395.0, 210.0, 190.0)


# Repair / Fuel Stations (x, z)
static func get_repair_stations() -> Array[Vector2]:
	var out: Array[Vector2] = [
		Vector2(-115.0, 95.0),
		Vector2(265.0, 265.0)
	]
	return out


# Stunt Launch Ramps (x, z) - placed safely clear of main traffic lanes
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
	if x <= -155.0 and z <= -155.0:
		if pos.y > 18.0:
			return "PUNCAK BUKIT TOUGE"
		return "ZON BUKIT TOUGE"
	if x >= 165.0 and z <= -170.0:
		return "PELABUHAN & ARENA DRIFT"
	if z >= 350.0 or x >= 350.0:
		return "LEBUHRAYA PESISIR"
	if z <= -350.0 or x <= -350.0:
		return "LEBUHRAYA LINGKARAN"
	return "PUSAT BANDAR"
