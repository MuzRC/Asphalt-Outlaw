extends Control

const Loc = preload("res://scripts/utils/Loc.gd")

@onready var godot_splash_layer: Control = $GodotSplashLayer
@onready var app_splash_layer: Control = $AppSplashLayer
@onready var version_label: Label = $AppSplashLayer/InfoMargin/InfoHBox/VersionLabel
@onready var status_label: Label = $AppSplashLayer/InfoMargin/InfoHBox/StatusLabel

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main/MainMenu.tscn"
const GODOT_SPLASH_DURATION: float = 5.0
const APP_SPLASH_DURATION: float = 5.0
const FADE_DURATION: float = 0.4


func _ready() -> void:
	Loc.set_lang(GameData.get_language())

	godot_splash_layer.visible = true
	godot_splash_layer.modulate = Color(1.0, 1.0, 1.0, 1.0)
	app_splash_layer.visible = false
	app_splash_layer.modulate = Color(1.0, 1.0, 1.0, 0.0)

	version_label.text = Loc.t("boot_ver_plain") % [GameConfig.app_version, GameConfig.CREATOR_NAME]
	status_label.text = Loc.t("boot_checking")

	var patched: bool = GameConfig.try_load_local_patch()
	if patched:
		version_label.text = Loc.t("boot_ver_patch") % [GameConfig.app_version, GameConfig.loaded_patch_version, GameConfig.CREATOR_NAME]
		status_label.text = Loc.t("boot_patch_active")
	elif GameConfig.cleaned_stale_patch:
		status_label.text = Loc.t("boot_apk_cleaned")
	else:
		status_label.text = Loc.t("boot_loading_garage")

	await get_tree().create_timer(GODOT_SPLASH_DURATION).timeout

	var fade_out_godot: Tween = create_tween()
	fade_out_godot.tween_property(godot_splash_layer, "modulate:a", 0.0, FADE_DURATION)
	await fade_out_godot.finished
	godot_splash_layer.visible = false

	app_splash_layer.visible = true
	var fade_in_app: Tween = create_tween()
	fade_in_app.tween_property(app_splash_layer, "modulate:a", 1.0, FADE_DURATION)
	await fade_in_app.finished

	await get_tree().create_timer(APP_SPLASH_DURATION).timeout

	var fade_out_app: Tween = create_tween()
	fade_out_app.tween_property(app_splash_layer, "modulate:a", 0.0, FADE_DURATION)
	await fade_out_app.finished

	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
