extends Node

const APP_NAME := "Asphalt Outlaw"
const CREATOR_NAME := "Musa Bin Sarudin"
const GITHUB_REPO := "MuzRC/Asphalt-Outlaw"
const VERSION_JSON_URL := "https://raw.githubusercontent.com/MuzRC/Asphalt-Outlaw/main/version.json"
const PATCH_DIR := "user://updates"
const PATCH_FILE_PATH := "user://updates/patch.pck"
const KENNEY_MANIFEST_PATH := "res://assets/kenney_manifest.json"

var app_version: String = "1.0.0"
var loaded_patch: bool = false


func _ready() -> void:
	app_version = str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	DirAccess.make_dir_recursive_absolute(PATCH_DIR)


func try_load_local_patch() -> bool:
	if FileAccess.file_exists(PATCH_FILE_PATH):
		var ok := ProjectSettings.load_resource_pack(PATCH_FILE_PATH, true)
		loaded_patch = ok
		return ok
	loaded_patch = false
	return false


func get_kenney_vehicle_paths() -> Array[String]:
	var result: Array[String] = []
	if not FileAccess.file_exists(KENNEY_MANIFEST_PATH):
		return result
	var f := FileAccess.open(KENNEY_MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return result
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("vehicles"):
		for item in parsed["vehicles"]:
			result.append(str(item))
	return result
