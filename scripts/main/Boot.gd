extends Control

@onready var status_label: Label = $CenterContainer/VBoxContainer/StatusLabel
@onready var version_label: Label = $CenterContainer/VBoxContainer/VersionLabel

const MAIN_MENU_SCENE_PATH := "res://scenes/main/MainMenu.tscn"


func _ready() -> void:
	version_label.text = "v%s  |  By %s" % [GameConfig.app_version, GameConfig.CREATOR_NAME]
	status_label.text = "Menyemak pakej kemas kini (.pck)..."

	var patched: bool = GameConfig.try_load_local_patch()
	if patched:
		status_label.text = "Patch dimuatkan! Membuka Garaj..."
	else:
		status_label.text = "Memuatkan Garaj Asphalt Outlaw..."

	await get_tree().create_timer(0.55).timeout
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
