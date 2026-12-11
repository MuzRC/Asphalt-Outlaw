extends Node

signal settings_changed(new_settings: Dictionary)

const APP_NAME := "Asphalt Outlaw"
const CREATOR_NAME := "Musa Bin Sarudin"
const GITHUB_REPO := "MuzRC/Asphalt-Outlaw"
const VERSION_JSON_URL := "https://raw.githubusercontent.com/MuzRC/Asphalt-Outlaw/main/version.json"
const PATCH_DIR := "user://updates"
const PATCH_FILE_PATH := "user://updates/patch.pck"
const PATCH_META_PATH := "user://updates/patch_meta.json"
const SETTINGS_FILE_PATH := "user://settings.json"
const KENNEY_MANIFEST_PATH := "res://assets/kenney_manifest.json"

var apk_version: String = "1.0.0"
var app_version: String = "1.0.0"
var loaded_patch: bool = false
var loaded_patch_version: int = 0
var cleaned_stale_patch: bool = false

# Default settings tuned for smooth 50-60 FPS & gentle steering on Android
var settings: Dictionary = {
	"steer_sensitivity": 0.65,
	"steer_return": 1.0,
	"graphics_quality": 1, # 0 = Rendah, 1 = Sederhana, 2 = Tinggi
	"audio_enabled": true,
	"audio_volume": 0.85,
	"steer_mode": 0,       # 0 = Butang, 1 = Stereng Virtual, 2 = Gyro
	"transmission_mode": 0,# 0 = Auto, 1 = Manual
	"selected_vehicle_idx": 0,
	"traffic_enabled": true
}


# CRITICAL: Runs BEFORE UpdateManager, GameData, CarDatabase, and Boot.tscn load!
# Mounting patch.pck here ensures ALL autoloads and scenes receive patched scripts.
func _init() -> void:
	apk_version = str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	app_version = apk_version
	DirAccess.make_dir_recursive_absolute(PATCH_DIR)
	try_load_local_patch(true)


func _ready() -> void:
	if apk_version == "":
		apk_version = str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	if not loaded_patch:
		app_version = apk_version
	DirAccess.make_dir_recursive_absolute(PATCH_DIR)
	load_settings()


static func parse_version_to_code(ver_str: String) -> int:
	var clean: String = ver_str.strip_edges().trim_prefix("v")
	var parts: PackedStringArray = clean.split(".")
	if parts.size() >= 3:
		var major: int = int(parts[0])
		var minor: int = int(parts[1])
		var patch: int = int(parts[2])
		if major == 1 and minor == 0:
			return maxi(patch, 1)
		return maxi(major * 100 + minor * 10 + patch, 1)
	return 1


func _read_patch_meta() -> Dictionary:
	var empty_meta: Dictionary = {}
	if not FileAccess.file_exists(PATCH_META_PATH):
		return empty_meta
	var f: FileAccess = FileAccess.open(PATCH_META_PATH, FileAccess.READ)
	if f == null:
		return empty_meta
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return empty_meta


func clear_local_patch_files() -> void:
	if FileAccess.file_exists(PATCH_FILE_PATH):
		DirAccess.remove_absolute(PATCH_FILE_PATH)
	if FileAccess.file_exists(PATCH_META_PATH):
		DirAccess.remove_absolute(PATCH_META_PATH)
	loaded_patch = false
	loaded_patch_version = 0
	app_version = apk_version


func try_load_local_patch(force_mount: bool = false) -> bool:
	if loaded_patch and not force_mount:
		return true

	if not FileAccess.file_exists(PATCH_FILE_PATH):
		loaded_patch = false
		loaded_patch_version = 0
		app_version = apk_version
		return false

	var meta: Dictionary = _read_patch_meta()
	var meta_patch_ver: int = int(meta.get("patchVersion", 0))
	var meta_latest_ver: String = str(meta.get("latestVersion", "")).strip_edges()
	var apk_code: int = parse_version_to_code(apk_version)

	# Auto-clean stale patch.pck when user installs a newer or equal Full APK
	if apk_code > 1 and meta_patch_ver > 0 and apk_code >= meta_patch_ver:
		clear_local_patch_files()
		cleaned_stale_patch = true
		return false

	var ok: bool = ProjectSettings.load_resource_pack(PATCH_FILE_PATH, true)
	loaded_patch = ok
	if ok:
		loaded_patch_version = meta_patch_ver
		if meta_latest_ver != "":
			app_version = meta_latest_ver
	else:
		loaded_patch_version = 0
		app_version = apk_version
	return ok


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_FILE_PATH):
		return
	var f: FileAccess = FileAccess.open(SETTINGS_FILE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		for key in settings.keys():
			if parsed.has(key):
				settings[key] = parsed[key]


func save_settings() -> void:
	var f: FileAccess = FileAccess.open(SETTINGS_FILE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(settings, "\t"))
	f.close()


func set_setting(key: String, value: Variant, persist: bool = true) -> void:
	settings[key] = value
	if persist:
		save_settings()
	emit_signal("settings_changed", settings)


func get_setting(key: String, default_val: Variant = null) -> Variant:
	return settings.get(key, default_val)


func _vehicle_priority(path: String) -> int:
	var low: String = path.get_file().to_lower()
	if "sedan-sports" in low or "racer" in low or "sport" in low:
		return 0
	if "sedan" in low or "hatchback" in low or "coupe" in low:
		return 1
	if "suv" in low or "taxi" in low or "police" in low:
		return 2
	if "van" in low or "delivery" in low or "pickup" in low:
		return 3
	if "truck" in low or "garbage" in low or "tractor" in low or "bulldozer" in low:
		return 5
	return 4


func get_kenney_vehicle_paths() -> Array[String]:
	var result: Array[String] = []
	if not FileAccess.file_exists(KENNEY_MANIFEST_PATH):
		return result
	var f: FileAccess = FileAccess.open(KENNEY_MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return result
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("vehicles"):
		for item in parsed["vehicles"]:
			var p: String = str(item)
			var low: String = p.get_file().to_lower()
			if "trailer" in low or "debris" in low:
				continue
			result.append(p)
	result.sort_custom(func(a: String, b: String) -> bool:
		var pa: int = _vehicle_priority(a)
		var pb: int = _vehicle_priority(b)
		if pa != pb:
			return pa < pb
		return a < b
	)
	return result


func get_kenney_police_vehicle_path() -> String:
	var paths: Array[String] = get_kenney_vehicle_paths()
	for p: String in paths:
		var low: String = p.get_file().to_lower()
		if "police" in low:
			return p
	for p: String in paths:
		var low: String = p.get_file().to_lower()
		if "sedan" in low or "suv" in low:
			return p
	if paths.size() > 0:
		return paths[0]
	return ""
