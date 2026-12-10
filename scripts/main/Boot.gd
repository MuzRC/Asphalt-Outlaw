extends Control

@onready var status_label: Label = $CenterContainer/VBoxContainer/StatusLabel
@onready var version_label: Label = $CenterContainer/VBoxContainer/VersionLabel

const WORLD_SCENE_PATH := "res://scenes/main/World.tscn"


func _ready() -> void:
	version_label.text = "v%s  |  By %s" % [GameConfig.app_version, GameConfig.CREATOR_NAME]
	status_label.text = "Menyemak pakej kemas kini (.pck)..."

	var patched := GameConfig.try_load_local_patch()
	if patched:
		status_label.text = "Patch dimuatkan! Memulakan enjin..."
	else:
		status_label.text = "Memuatkan dunia ujian Fasa 1..."

	await get_tree().create_timer(0.6).timeout
	get_tree().change_scene_to_file(WORLD_SCENE_PATH)
