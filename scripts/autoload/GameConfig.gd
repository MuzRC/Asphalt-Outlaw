extends Node

signal settings_changed(new_settings: Dictionary)

# Hotfix 6.33b: Lazy-load Loc.gd AFTER patch.pck is mounted so future pck_patch
# updates always override localization cleanly without APK preload cache lock.
static var _loc_script: GDScript = null

enum WeatherMode {
	PAGI,
	TENGAH_HARI,
	PETANG,
	MALAM,
	TENGAH_MALAM,
	KABUS_TEBAL,
	HUJAN_RENYAI,
	HUJAN_LEBAT
}

const APP_NAME := "Asphalt Outlaw"
const CREATOR_NAME := "Musa Bin Sarudin"
const GITHUB_REPO := "MuzRC/Asphalt-Outlaw"
const VERSION_JSON_URL := "https://raw.githubusercontent.com/MuzRC/Asphalt-Outlaw/main/version.json"
const PATCH_DIR := "user://updates"
const PATCH_FILE_PATH := "user://updates/patch.pck"
const PATCH_META_PATH := "user://updates/patch_meta.json"
const SETTINGS_FILE_PATH := "user://settings.json"
const WEATHER_COUNT := 8

var apk_version: String = "1.0.0"
var app_version: String = "1.0.0"
var loaded_patch: bool = false
var loaded_patch_version: int = 0
var cleaned_stale_patch: bool = false
var open_garage_directly: bool = false # Session-only flag: true when returning from World to Garage

# Default settings tuned for smooth FPS & gentle steering on Android
var settings: Dictionary = {
	"steer_sensitivity": 0.65,
	"steer_return": 1.0,
	"graphics_quality": 1, # 0 = Rendah, 1 = Sederhana, 2 = Tinggi
	"audio_enabled": true,
	"audio_volume": 0.85,
	"steer_mode": 0,       # 0 = Butang, 1 = Stereng Virtual, 2 = Joystick, 3 = Gyro
	"auto_accel": false,   # false = Manual Gas, true = Auto Acceleration
	"transmission_mode": 0,# 0 = Auto, 1 = Manual
	"traffic_enabled": true,
	"weather_mode": WeatherMode.PETANG,
	"quick_resume": false   # false = Show Title Menu, true = Auto-enter World directly after Boot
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


static func _get_loc_script() -> GDScript:
	if _loc_script == null:
		_loc_script = load("res://scripts/utils/Loc.gd") as GDScript
	return _loc_script


static func get_weather_label(mode: int) -> String:
	var loc_s: GDScript = _get_loc_script()
	if loc_s != null:
		return str(loc_s.call("weather_label", mode))
	return "Weather %d" % posmod(mode, WEATHER_COUNT)


static func get_weather_grip_multiplier(mode: int) -> float:
	var m: int = posmod(mode, WEATHER_COUNT)
	if m == WeatherMode.HUJAN_LEBAT:
		return 0.72
	if m == WeatherMode.HUJAN_RENYAI:
		return 0.86
	return 1.0


static func should_headlights_be_on(mode: int) -> bool:
	var m: int = posmod(mode, WEATHER_COUNT)
	return m == WeatherMode.MALAM or m == WeatherMode.TENGAH_MALAM or m == WeatherMode.KABUS_TEBAL or m == WeatherMode.HUJAN_RENYAI or m == WeatherMode.HUJAN_LEBAT


func get_weather_mode() -> int:
	return posmod(int(settings.get("weather_mode", WeatherMode.PETANG)), WEATHER_COUNT)


func is_quick_resume_enabled() -> bool:
	return bool(settings.get("quick_resume", false))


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
	_loc_script = null


func try_load_local_patch(force_mount: bool = false) -> bool:
	# Phase W1: Guard AndroidPatch (.pck without assets/*) strictly to Android builds.
	if not OS.has_feature("android"):
		loaded_patch = false
		loaded_patch_version = 0
		app_version = apk_version
		return false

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
	_loc_script = null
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
		var parsed_dict: Dictionary = parsed
		for key: Variant in parsed_dict.keys():
			var k_str: String = str(key)
			settings[k_str] = parsed_dict[key]
	settings["weather_mode"] = posmod(int(settings.get("weather_mode", WeatherMode.PETANG)), WEATHER_COUNT)


func save_settings() -> void:
	var f: FileAccess = FileAccess.open(SETTINGS_FILE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(settings, "\t"))
	f.close()


func set_setting(key: String, value: Variant, persist: bool = true) -> void:
	if key == "weather_mode":
		settings[key] = posmod(int(value), WEATHER_COUNT)
	else:
		settings[key] = value
	if persist:
		save_settings()
	emit_signal("settings_changed", settings)


func get_setting(key: String, default_val: Variant = null) -> Variant:
	return settings.get(key, default_val)
