extends CanvasLayer
class_name HUDController

const Loc = preload("res://scripts/utils/Loc.gd")

enum SteerMode { BUTTONS, WHEEL, GYRO }

const DRIVE_EARN_METERS: float = 1000.0
const DRIVE_EARN_CASH: int = 10
const MILESTONE_5KM_BONUS: int = 250
const NEAR_MISS_BASE_CASH: int = 45
const CLEAN_STREAK_BASE_CASH: int = 120
const CLEAN_STREAK_INTERVAL: float = 15.0
const DEV_UNLOCK_TAPS: int = 7

var car: CarPhysics
var car_visuals: CarVisuals
var follow_cam: FollowCamera
var wanted_sys: WantedSystem
var mission_mgr: MissionManager
var steer_mode: int = SteerMode.BUTTONS

var _active_touches: Dictionary = {}
var _mouse_action: String = ""
var _wheel_touch_id: int = -1
var _wheel_steer_val: float = 0.0
var _toast_timer: float = 0.0
var _total_style_points: int = 0
var _syncing_ui: bool = false
var _silent_update_check: bool = false
var _pending_update_mode: String = "" # "pck", "apk", or "reload"
var _wanted_stars: int = 0
var _wanted_evading: bool = false
var _wanted_cd_ratio: float = 0.0
var _wanted_bust_ratio: float = 0.0
var _wanted_flash_t: float = 0.0

var _has_prev_car_pos: bool = false
var _prev_car_pos: Vector3 = Vector3.ZERO
var _drive_dist_m: float = 0.0
var _session_km: int = 0

# Earnings trackers: Near Miss & Clean Speed Streak
var _latest_traffic_positions: Array[Vector2] = []
var _near_miss_cooldown: float = 0.0
var _near_miss_combo: int = 0
var _near_miss_combo_timer: float = 0.0
var _recent_crash_timer: float = 0.0
var _clean_drive_timer: float = 0.0
var _clean_streak_tier: int = 0

# Hidden Dev Mode UI & Secret 7-Tap Trigger on Version Label
var _dev_tap_count: int = 0
var _dev_tap_reset_timer: float = 0.0
var _dev_tap_debounce: float = 0.0
var _dev_overlay: ColorRect
var _lbl_dev_title: Label
var _btn_dev_cash: Button
var _btn_dev_god: Button
var _btn_dev_wanted: Button
var _btn_dev_nos: Button
var _btn_dev_repair: Button
var _btn_dev_close: Button
var _lbl_dev_status: Label

var btn_pay_fine: Button
var lbl_lang_row: Label
var btn_lang_en: Button
var btn_lang_ms: Button

@onready var lbl_meta: Label = $TopLeftBar/Margin/HBox/LblMeta
@onready var lbl_cash: Label = $TopLeftBar/Margin/HBox/LblCash
@onready var btn_trans: Button = $TopLeftBar/Margin/HBox/BtnTrans
@onready var btn_ctrl: Button = $TopLeftBar/Margin/HBox/BtnCtrl

@onready var minimap: Minimap2D = $MinimapFrame/VBox/Minimap2D
@onready var lbl_zone: Label = $MinimapFrame/VBox/LblZone

@onready var wanted_panel: PanelContainer = $WantedPanel
@onready var lbl_wanted_stars: Label = $WantedPanel/Margin/VBox/TopRow/LblWantedStars
@onready var lbl_wanted_state: Label = $WantedPanel/Margin/VBox/TopRow/LblWantedState
@onready var wanted_bar: ProgressBar = $WantedPanel/Margin/VBox/WantedBar

@onready var mission_panel: PanelContainer = $MissionPanel
@onready var lbl_mission_title: Label = $MissionPanel/Margin/HBox/VBox/LblMissionTitle
@onready var lbl_mission_detail: Label = $MissionPanel/Margin/HBox/VBox/LblMissionDetail
@onready var btn_mission_cancel: Button = $MissionPanel/Margin/HBox/BtnCancelMission

@onready var btn_map: Button = $TopRightBar/Margin/HBox/BtnMap
@onready var btn_mission_quick: Button = $TopRightBar/Margin/HBox/BtnMission
@onready var btn_garage: Button = $TopRightBar/Margin/HBox/BtnGarage
@onready var btn_cam: Button = $TopRightBar/Margin/HBox/BtnCam
@onready var btn_reset: Button = $TopRightBar/Margin/HBox/BtnReset
@onready var btn_settings: Button = $TopRightBar/Margin/HBox/BtnSettings

@onready var world_map_overlay: Control = $WorldMapOverlay
@onready var lbl_map_title: Label = $WorldMapOverlay/CenterBox/MapPanel/Margin/VBox/TopRow/Title
@onready var lbl_map_legend: Label = $WorldMapOverlay/CenterBox/MapPanel/Margin/VBox/Legend
@onready var world_map_canvas: WorldMapOverlay = $WorldMapOverlay/CenterBox/MapPanel/Margin/VBox/MapCanvas
@onready var btn_close_map: Button = $WorldMapOverlay/CenterBox/MapPanel/Margin/VBox/TopRow/BtnCloseMap

@onready var lbl_toast: Label = $CenterToast

@onready var left_btn_box: Control = $LeftSteerButtons
@onready var pad_left: Panel = $LeftSteerButtons/PadLeft
@onready var pad_right: Panel = $LeftSteerButtons/PadRight
@onready var wheel_pad: Control = $VirtualWheelPad
@onready var wheel_visual: Label = $VirtualWheelPad/WheelVisual
@onready var gyro_panel: PanelContainer = $GyroIndicator
@onready var lbl_gyro_title: Label = $GyroIndicator/Margin/VBox/Lbl
@onready var gyro_bar: ProgressBar = $GyroIndicator/Margin/VBox/GyroBar

@onready var lbl_speed: Label = $ClusterPanel/Margin/VBox/TopRow/LblSpeed
@onready var lbl_unit: Label = $ClusterPanel/Margin/VBox/TopRow/LblUnit
@onready var lbl_gear: Label = $ClusterPanel/Margin/VBox/TopRow/LblGear
@onready var rpm_bar: ProgressBar = $ClusterPanel/Margin/VBox/RpmBar
@onready var lbl_status: Label = $ClusterPanel/Margin/VBox/LblStatus

@onready var manual_box: Control = $ManualShiftBox
@onready var btn_shift_up: Button = $ManualShiftBox/BtnShiftUp
@onready var btn_shift_down: Button = $ManualShiftBox/BtnShiftDown

@onready var pad_nos: Panel = $RightPedals/PadNos
@onready var lbl_nos: Label = $RightPedals/PadNos/Lbl
@onready var pad_handbrake: Panel = $RightPedals/PadHandbrake
@onready var pad_brake: Panel = $RightPedals/PadBrake
@onready var lbl_brake: Label = $RightPedals/PadBrake/Lbl
@onready var pad_gas: Panel = $RightPedals/PadGas
@onready var lbl_gas: Label = $RightPedals/PadGas/Lbl

# Settings Modal Controls
@onready var settings_overlay: Control = $SettingsOverlay
@onready var lbl_set_title: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/Title
@onready var lbl_set_sens: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/SensRow/Lbl
@onready var sld_sens: HSlider = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/SensRow/SldSens
@onready var lbl_sens_val: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/SensRow/LblSensVal
@onready var lbl_set_return: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/ReturnRow/Lbl
@onready var sld_return: HSlider = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/ReturnRow/SldReturn
@onready var lbl_return_val: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/ReturnRow/LblReturnVal
@onready var lbl_set_gfx: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/GfxRow/Lbl
@onready var btn_gfx_low: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/GfxRow/BtnGfxLow
@onready var btn_gfx_med: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/GfxRow/BtnGfxMed
@onready var btn_gfx_high: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/GfxRow/BtnGfxHigh
@onready var lbl_set_audio: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/AudioRow/Lbl
@onready var btn_audio_toggle: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/AudioRow/BtnAudioToggle
@onready var sld_vol: HSlider = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/AudioRow/SldVol
@onready var lbl_set_traffic: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/TrafficRow/Lbl
@onready var btn_traffic_toggle: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/TrafficRow/BtnTrafficToggle
@onready var lbl_set_weather: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/WeatherRow/Lbl
@onready var btn_weather_prev: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/WeatherRow/BtnWeatherPrev
@onready var lbl_weather: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/WeatherRow/LblWeather
@onready var btn_weather_next: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/WeatherRow/BtnWeatherNext
@onready var lbl_ver_info: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/UpdateRow/LblVerInfo
@onready var btn_check_update: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/UpdateRow/BtnCheckUpdate
@onready var btn_close_settings: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/BtnCloseSettings

# Update Dialog Controls
@onready var update_overlay: Control = $UpdateOverlay
@onready var lbl_upd_title: Label = $UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/LblUpdTitle
@onready var lbl_upd_notes: Label = $UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/LblUpdNotes
@onready var upd_progress: ProgressBar = $UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/UpdProgress
@onready var lbl_upd_status: Label = $UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/LblUpdStatus
@onready var btn_upd_action: Button = $UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/BtnRow/BtnUpdAction
@onready var btn_upd_close: Button = $UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/BtnRow/BtnUpdClose


func bind_vehicle(target_car: CarPhysics) -> void:
	car = target_car
	_has_prev_car_pos = false
	_drive_dist_m = 0.0
	_clean_drive_timer = 0.0
	_clean_streak_tier = 0
	_near_miss_combo = 0
	if car != null:
		follow_cam = car.get_node_or_null("CameraPivot") as FollowCamera
		car_visuals = car.get_node_or_null("VisualRoot") as CarVisuals
		minimap.bind_vehicle(car)
		world_map_canvas.target_car = car
		car.gear_changed.connect(_on_gear_changed)
		car.drift_updated.connect(_on_drift_updated)
		car.airtime_landed.connect(_on_airtime_landed)
		car.vehicle_impacted.connect(_on_vehicle_impacted)
		_refresh_transmission_ui()
		if follow_cam != null:
			btn_cam.text = follow_cam.get_mode_label()


func bind_wanted_system(target_wanted: WantedSystem) -> void:
	wanted_sys = target_wanted
	if wanted_sys != null:
		wanted_sys.wanted_state_changed.connect(_on_wanted_state_changed)
		wanted_sys.pursuit_escaped.connect(_on_pursuit_escaped)
		wanted_sys.player_busted.connect(_on_player_busted)
		wanted_sys.wanted_announcement.connect(_show_toast)


func update_traffic_minimap(positions: Array[Vector2]) -> void:
	_latest_traffic_positions = positions
	if minimap != null:
		minimap.set_traffic_markers(positions)


func bind_mission_manager(target_mgr: MissionManager) -> void:
	mission_mgr = target_mgr
	if mission_mgr != null:
		mission_mgr.mission_state_changed.connect(_on_mission_state_changed)
		mission_mgr.mission_announcement.connect(_show_toast)


func update_police_minimap(police_pos: Array[Vector2], roadblock_pos: Array[Vector2]) -> void:
	if minimap != null:
		minimap.set_police_markers(police_pos)
		minimap.set_roadblock_markers(roadblock_pos)
	if world_map_canvas != null:
		world_map_canvas.police_positions = police_pos


func update_world_map_extras(missions: Array[Dictionary], crates: Array[Vector2]) -> void:
	if world_map_canvas != null:
		world_map_canvas.mission_markers = missions
		world_map_canvas.crate_positions = crates


func set_zone_name(zone_text: String, announce: bool = false) -> void:
	lbl_zone.text = zone_text
	if announce:
		_show_toast(zone_text)


func _get_weather_bonus_mult() -> float:
	var w_mode: int = GameConfig.get_weather_mode()
	if w_mode == GameConfig.WeatherMode.HUJAN_RENYAI or w_mode == GameConfig.WeatherMode.HUJAN_LEBAT:
		return 1.35
	if w_mode == GameConfig.WeatherMode.MALAM or w_mode == GameConfig.WeatherMode.TENGAH_MALAM or w_mode == GameConfig.WeatherMode.KABUS_TEBAL:
		return 1.20
	return 1.0


func _get_weather_bonus_suffix(mult: float) -> String:
	if mult > 1.30:
		return Loc.t("bonus_rain_tag")
	if mult > 1.15:
		return Loc.t("bonus_night_tag")
	return ""


func _ensure_lang_row() -> void:
	var vbox: VBoxContainer = get_node_or_null("SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox") as VBoxContainer
	if vbox == null:
		return
	var existing_row: HBoxContainer = vbox.get_node_or_null("LangRow") as HBoxContainer
	if existing_row != null:
		lbl_lang_row = existing_row.get_node_or_null("Lbl") as Label
		btn_lang_en = existing_row.get_node_or_null("BtnLangEn") as Button
		btn_lang_ms = existing_row.get_node_or_null("BtnLangMs") as Button
		return

	var row := HBoxContainer.new()
	row.name = "LangRow"
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	vbox.move_child(row, 1)

	lbl_lang_row = Label.new()
	lbl_lang_row.name = "Lbl"
	lbl_lang_row.custom_minimum_size = Vector2(200, 0)
	lbl_lang_row.add_theme_font_size_override("font_size", 17)
	lbl_lang_row.text = Loc.t("set_lang_label")
	row.add_child(lbl_lang_row)

	btn_lang_en = Button.new()
	btn_lang_en.name = "BtnLangEn"
	btn_lang_en.custom_minimum_size = Vector2(150, 36)
	btn_lang_en.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_lang_en.focus_mode = Control.FOCUS_NONE
	btn_lang_en.add_theme_font_size_override("font_size", 15)
	btn_lang_en.text = Loc.t("set_lang_en")
	row.add_child(btn_lang_en)

	btn_lang_ms = Button.new()
	btn_lang_ms.name = "BtnLangMs"
	btn_lang_ms.custom_minimum_size = Vector2(150, 36)
	btn_lang_ms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_lang_ms.focus_mode = Control.FOCUS_NONE
	btn_lang_ms.add_theme_font_size_override("font_size", 15)
	btn_lang_ms.text = Loc.t("set_lang_ms")
	row.add_child(btn_lang_ms)


func _ensure_pay_fine_button() -> void:
	var vbox: VBoxContainer = get_node_or_null("WantedPanel/Margin/VBox") as VBoxContainer
	if vbox == null:
		return
	var existing: Button = vbox.get_node_or_null("BtnPayFine") as Button
	if existing != null:
		btn_pay_fine = existing
		return
	var b := Button.new()
	b.name = "BtnPayFine"
	b.text = Loc.t("pol_btn_pay_fine") % 250
	b.custom_minimum_size = Vector2(0, 34)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.84, 0.44, 0.08, 0.94)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(1.0, 0.82, 0.42, 0.90)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_right = 8
	sb.corner_radius_bottom_left = 8
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	vbox.add_child(b)
	btn_pay_fine = b


func _build_dev_mode_overlay() -> void:
	_dev_overlay = ColorRect.new()
	_dev_overlay.name = "DevModeOverlay"
	_dev_overlay.visible = false
	_dev_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dev_overlay.color = Color(0.02, 0.03, 0.06, 0.80)
	add_child(_dev_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dev_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.97)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.24, 0.92, 0.62, 0.90)
	sb.corner_radius_top_left = 16
	sb.corner_radius_top_right = 16
	sb.corner_radius_bottom_right = 16
	sb.corner_radius_bottom_left = 16
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_lbl_dev_title = Label.new()
	_lbl_dev_title.text = Loc.t("dev_title")
	_lbl_dev_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_dev_title.add_theme_font_size_override("font_size", 22)
	_lbl_dev_title.add_theme_color_override("font_color", Color(0.28, 0.96, 0.64))
	vbox.add_child(_lbl_dev_title)

	_btn_dev_cash = Button.new()
	_btn_dev_cash.text = Loc.t("dev_btn_cash")
	_btn_dev_cash.custom_minimum_size = Vector2(0, 44)
	_btn_dev_cash.focus_mode = Control.FOCUS_NONE
	_btn_dev_cash.add_theme_font_size_override("font_size", 16)
	_btn_dev_cash.pressed.connect(_on_dev_add_cash)
	vbox.add_child(_btn_dev_cash)

	_btn_dev_god = Button.new()
	_btn_dev_god.custom_minimum_size = Vector2(0, 44)
	_btn_dev_god.focus_mode = Control.FOCUS_NONE
	_btn_dev_god.add_theme_font_size_override("font_size", 16)
	_btn_dev_god.pressed.connect(_on_dev_toggle_god)
	vbox.add_child(_btn_dev_god)

	_btn_dev_wanted = Button.new()
	_btn_dev_wanted.custom_minimum_size = Vector2(0, 44)
	_btn_dev_wanted.focus_mode = Control.FOCUS_NONE
	_btn_dev_wanted.add_theme_font_size_override("font_size", 16)
	_btn_dev_wanted.pressed.connect(_on_dev_toggle_never_wanted)
	vbox.add_child(_btn_dev_wanted)

	_btn_dev_nos = Button.new()
	_btn_dev_nos.custom_minimum_size = Vector2(0, 44)
	_btn_dev_nos.focus_mode = Control.FOCUS_NONE
	_btn_dev_nos.add_theme_font_size_override("font_size", 16)
	_btn_dev_nos.pressed.connect(_on_dev_toggle_nos)
	vbox.add_child(_btn_dev_nos)

	_btn_dev_repair = Button.new()
	_btn_dev_repair.text = Loc.t("dev_btn_repair")
	_btn_dev_repair.custom_minimum_size = Vector2(0, 44)
	_btn_dev_repair.focus_mode = Control.FOCUS_NONE
	_btn_dev_repair.add_theme_font_size_override("font_size", 16)
	_btn_dev_repair.pressed.connect(_on_dev_repair_now)
	vbox.add_child(_btn_dev_repair)

	_lbl_dev_status = Label.new()
	_lbl_dev_status.text = Loc.t("dev_status_session")
	_lbl_dev_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_dev_status.add_theme_font_size_override("font_size", 14)
	_lbl_dev_status.add_theme_color_override("font_color", Color(0.74, 0.84, 0.94))
	vbox.add_child(_lbl_dev_status)

	_btn_dev_close = Button.new()
	_btn_dev_close.text = Loc.t("dev_btn_close")
	_btn_dev_close.custom_minimum_size = Vector2(0, 44)
	_btn_dev_close.focus_mode = Control.FOCUS_NONE
	_btn_dev_close.add_theme_font_size_override("font_size", 16)
	_btn_dev_close.pressed.connect(func(): _dev_overlay.visible = false)
	vbox.add_child(_btn_dev_close)

	_refresh_dev_mode_ui()


func _refresh_dev_mode_ui() -> void:
	if _lbl_dev_title != null:
		_lbl_dev_title.text = Loc.t("dev_title")
	if _btn_dev_cash != null:
		_btn_dev_cash.text = Loc.t("dev_btn_cash")
	if _btn_dev_god != null:
		_btn_dev_god.text = Loc.t("dev_btn_god_on") if GameData.cheat_god_mode else Loc.t("dev_btn_god_off")
		_btn_dev_god.modulate = Color(0.32, 0.98, 0.56) if GameData.cheat_god_mode else Color(0.84, 0.88, 0.94)
	if _btn_dev_wanted != null:
		_btn_dev_wanted.text = Loc.t("dev_btn_wanted_on") if GameData.cheat_never_wanted else Loc.t("dev_btn_wanted_off")
		_btn_dev_wanted.modulate = Color(0.32, 0.98, 0.56) if GameData.cheat_never_wanted else Color(0.84, 0.88, 0.94)
	if _btn_dev_nos != null:
		_btn_dev_nos.text = Loc.t("dev_btn_nos_on") if GameData.cheat_unlimited_nos else Loc.t("dev_btn_nos_off")
		_btn_dev_nos.modulate = Color(0.32, 0.98, 0.56) if GameData.cheat_unlimited_nos else Color(0.84, 0.88, 0.94)
	if _btn_dev_repair != null:
		_btn_dev_repair.text = Loc.t("dev_btn_repair")
	if _btn_dev_close != null:
		_btn_dev_close.text = Loc.t("dev_btn_close")


func _on_ver_info_gui_input(event: InputEvent) -> void:
	var pressed_now: bool = false
	if event is InputEventScreenTouch:
		pressed_now = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		pressed_now = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if not pressed_now or _dev_tap_debounce > 0.0:
		return

	_dev_tap_debounce = 0.14
	_dev_tap_reset_timer = 2.5

	if GameData.dev_mode_unlocked:
		_open_dev_mode_panel()
		return

	_dev_tap_count += 1
	if _dev_tap_count >= DEV_UNLOCK_TAPS:
		_dev_tap_count = 0
		GameData.dev_mode_unlocked = true
		_open_dev_mode_panel()
		_show_toast(Loc.t("dev_unlocked"))
	elif _dev_tap_count >= 4:
		var rem: int = DEV_UNLOCK_TAPS - _dev_tap_count
		_show_toast(Loc.t("dev_tap_more") % rem)


func _open_dev_mode_panel() -> void:
	if _dev_overlay == null:
		return
	settings_overlay.visible = false
	_clear_inputs()
	if _lbl_dev_status != null:
		_lbl_dev_status.text = Loc.t("dev_status_session")
	_refresh_dev_mode_ui()
	_dev_overlay.visible = true


func _on_dev_add_cash() -> void:
	GameData.add_cash(1000000)
	if _lbl_dev_status != null:
		_lbl_dev_status.text = Loc.t("dev_cash_added") % GameData.cash
	_show_toast(Loc.t("dev_toast_cash"))


func _on_dev_toggle_god() -> void:
	GameData.cheat_god_mode = not GameData.cheat_god_mode
	if GameData.cheat_god_mode and car != null:
		car.repair_vehicle()
	_refresh_dev_mode_ui()
	if _lbl_dev_status != null:
		var st: String = Loc.t("dev_state_on") if GameData.cheat_god_mode else Loc.t("dev_state_off")
		_lbl_dev_status.text = Loc.t("dev_status_god") % st


func _on_dev_toggle_never_wanted() -> void:
	GameData.cheat_never_wanted = not GameData.cheat_never_wanted
	if GameData.cheat_never_wanted and wanted_sys != null and wanted_sys.wanted_level > 0:
		wanted_sys.clear_wanted(false)
	_refresh_dev_mode_ui()
	if _lbl_dev_status != null:
		var st: String = Loc.t("dev_state_on") if GameData.cheat_never_wanted else Loc.t("dev_state_off")
		_lbl_dev_status.text = Loc.t("dev_status_wanted") % st


func _on_dev_toggle_nos() -> void:
	GameData.cheat_unlimited_nos = not GameData.cheat_unlimited_nos
	if GameData.cheat_unlimited_nos and car != null:
		car.nos_charge = 100.0
	_refresh_dev_mode_ui()
	if _lbl_dev_status != null:
		var st: String = Loc.t("dev_state_on") if GameData.cheat_unlimited_nos else Loc.t("dev_state_off")
		_lbl_dev_status.text = Loc.t("dev_status_nos") % st


func _on_dev_repair_now() -> void:
	if car != null:
		car.repair_vehicle()
	if _lbl_dev_status != null:
		_lbl_dev_status.text = Loc.t("dev_status_repaired")
	_show_toast(Loc.t("dev_toast_repaired"))


func _ready() -> void:
	Loc.set_lang(GameData.get_language())
	steer_mode = clampi(int(GameConfig.get_setting("steer_mode", SteerMode.BUTTONS)), 0, 2)
	_ensure_lang_row()
	_ensure_pay_fine_button()
	_build_dev_mode_overlay()

	if btn_pay_fine != null:
		btn_pay_fine.pressed.connect(_on_pay_fine_pressed)
	if btn_lang_en != null:
		btn_lang_en.pressed.connect(func(): _on_select_language("en"))
	if btn_lang_ms != null:
		btn_lang_ms.pressed.connect(func(): _on_select_language("ms"))

	if lbl_ver_info != null:
		lbl_ver_info.mouse_filter = Control.MOUSE_FILTER_STOP
		lbl_ver_info.gui_input.connect(_on_ver_info_gui_input)

	btn_trans.pressed.connect(_on_toggle_trans)
	btn_ctrl.pressed.connect(_on_cycle_steer_mode)
	btn_map.pressed.connect(_on_open_world_map)
	btn_close_map.pressed.connect(func(): world_map_overlay.visible = false)
	btn_mission_quick.pressed.connect(_on_quick_mission)
	btn_mission_cancel.pressed.connect(func(): if mission_mgr != null: mission_mgr.cancel_active_mission())
	btn_garage.pressed.connect(_on_go_garage)
	btn_cam.pressed.connect(_on_cycle_camera)
	btn_reset.pressed.connect(_on_reset_car)
	btn_settings.pressed.connect(_on_open_settings)
	btn_close_settings.pressed.connect(_on_close_settings)
	btn_shift_up.pressed.connect(func(): if car != null: car.shift_up())
	btn_shift_down.pressed.connect(func(): if car != null: car.shift_down())

	sld_sens.value_changed.connect(_on_sens_changed)
	sld_return.value_changed.connect(_on_return_changed)
	btn_gfx_low.pressed.connect(func(): _set_graphics_quality(0))
	btn_gfx_med.pressed.connect(func(): _set_graphics_quality(1))
	btn_gfx_high.pressed.connect(func(): _set_graphics_quality(2))
	btn_audio_toggle.pressed.connect(_on_toggle_audio)
	sld_vol.value_changed.connect(_on_vol_changed)
	btn_traffic_toggle.pressed.connect(_on_toggle_traffic)
	btn_weather_prev.pressed.connect(func(): _cycle_weather_mode(-1))
	btn_weather_next.pressed.connect(func(): _cycle_weather_mode(1))
	btn_check_update.pressed.connect(_on_manual_check_update)

	btn_upd_action.pressed.connect(_on_update_action_pressed)
	btn_upd_close.pressed.connect(func(): update_overlay.visible = false)

	if not GameData.data_changed.is_connected(_refresh_cash_label):
		GameData.data_changed.connect(_refresh_cash_label)
	if not GameData.language_changed.is_connected(_on_language_changed):
		GameData.language_changed.connect(_on_language_changed)
	if not UpdateManager.check_completed.is_connected(_on_update_check_completed):
		UpdateManager.check_completed.connect(_on_update_check_completed)
	if not UpdateManager.download_progress.is_connected(_on_update_download_progress):
		UpdateManager.download_progress.connect(_on_update_download_progress)
	if not UpdateManager.download_finished.is_connected(_on_update_download_finished):
		UpdateManager.download_finished.connect(_on_update_download_finished)

	lbl_toast.visible = false
	wanted_panel.visible = false
	mission_panel.visible = false
	world_map_overlay.visible = false
	settings_overlay.visible = false
	update_overlay.visible = false

	_apply_static_texts()
	_refresh_cash_label()
	_apply_steer_mode_ui()
	_refresh_transmission_ui()
	_sync_settings_ui()

	_schedule_silent_update_check()


func _exit_tree() -> void:
	if GameData.data_changed.is_connected(_refresh_cash_label):
		GameData.data_changed.disconnect(_refresh_cash_label)
	if GameData.language_changed.is_connected(_on_language_changed):
		GameData.language_changed.disconnect(_on_language_changed)
	if UpdateManager.check_completed.is_connected(_on_update_check_completed):
		UpdateManager.check_completed.disconnect(_on_update_check_completed)
	if UpdateManager.download_progress.is_connected(_on_update_download_progress):
		UpdateManager.download_progress.disconnect(_on_update_download_progress)
	if UpdateManager.download_finished.is_connected(_on_update_download_finished):
		UpdateManager.download_finished.disconnect(_on_update_download_finished)


func _apply_static_texts() -> void:
	btn_map.text = Loc.t("hud_btn_map")
	btn_mission_quick.text = Loc.t("hud_btn_mission")
	btn_garage.text = Loc.t("hud_btn_garage")
	btn_reset.text = Loc.t("hud_btn_reset")
	btn_settings.text = Loc.t("hud_btn_settings")
	if follow_cam != null:
		btn_cam.text = follow_cam.get_mode_label()
	else:
		btn_cam.text = Loc.t("cam_far")

	lbl_gyro_title.text = Loc.t("hud_gyro_label")
	lbl_unit.text = Loc.t("hud_unit_kmh")
	lbl_brake.text = Loc.t("hud_pedal_brake")
	lbl_gas.text = Loc.t("hud_pedal_gas")

	lbl_set_title.text = Loc.t("set_title")
	if lbl_lang_row != null:
		lbl_lang_row.text = Loc.t("set_lang_label")
	if btn_lang_en != null:
		btn_lang_en.text = Loc.t("set_lang_en")
	if btn_lang_ms != null:
		btn_lang_ms.text = Loc.t("set_lang_ms")
	lbl_set_sens.text = Loc.t("set_sens_label")
	lbl_set_return.text = Loc.t("set_return_label")
	lbl_set_gfx.text = Loc.t("set_gfx_label")
	btn_gfx_low.text = Loc.t("set_gfx_low")
	btn_gfx_med.text = Loc.t("set_gfx_med")
	btn_gfx_high.text = Loc.t("set_gfx_high")
	lbl_set_audio.text = Loc.t("set_audio_label")
	lbl_set_traffic.text = Loc.t("set_traffic_label")
	lbl_set_weather.text = Loc.t("set_weather_label")
	if not btn_check_update.disabled:
		btn_check_update.text = Loc.t("set_btn_check_upd")
	btn_close_settings.text = Loc.t("set_btn_save_close")

	btn_upd_close.text = Loc.t("upd_btn_later")
	lbl_map_title.text = Loc.t("map_title")
	btn_close_map.text = Loc.t("map_btn_close")
	lbl_map_legend.text = Loc.t("map_legend")


func _on_select_language(lang_code: String) -> void:
	if GameData.get_language() == lang_code:
		return
	GameData.set_language(lang_code, true)
	_show_toast(Loc.t("lang_toast"))


func _on_language_changed(_new_lang: String) -> void:
	if not is_inside_tree():
		return
	_apply_static_texts()
	_apply_steer_mode_ui()
	_sync_settings_ui()
	_refresh_dev_mode_ui()
	_refresh_pay_fine_button()
	if _wanted_stars > 0:
		_on_wanted_state_changed(_wanted_stars, _wanted_evading, _wanted_cd_ratio, _wanted_bust_ratio)


func _refresh_pay_fine_button() -> void:
	if btn_pay_fine == null:
		return
	if _wanted_stars <= 0:
		btn_pay_fine.visible = false
		return
	var cost: int = wanted_sys.get_fine_amount(_wanted_stars) if wanted_sys != null else (_wanted_stars * 250)
	btn_pay_fine.visible = true
	btn_pay_fine.text = Loc.t("pol_btn_pay_fine") % cost
	if GameData.cash >= cost:
		btn_pay_fine.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		btn_pay_fine.modulate = Color(0.85, 0.55, 0.55, 0.85)


func _layout_top_center_panels() -> void:
	if wanted_panel.visible:
		mission_panel.offset_top = 122.0
		mission_panel.offset_bottom = 180.0
		lbl_toast.offset_top = 186.0 if mission_panel.visible else 132.0
		lbl_toast.offset_bottom = lbl_toast.offset_top + 46.0
	else:
		mission_panel.offset_top = 80.0
		mission_panel.offset_bottom = 138.0
		lbl_toast.offset_top = 144.0
		lbl_toast.offset_bottom = 190.0


func _on_pay_fine_pressed() -> void:
	if wanted_sys == null:
		return
	var res: Dictionary = wanted_sys.pay_fine_now()
	_show_toast(str(res.get("message", "")))


func _on_vehicle_impacted(impact_kmh: float, _impact_dir: Vector3, _world_pos: Vector3) -> void:
	_recent_crash_timer = 2.2
	_clean_drive_timer = 0.0
	_clean_streak_tier = 0
	_near_miss_combo = 0
	_near_miss_combo_timer = 0.0
	if car == null:
		return
	if car.vehicle_health <= 25.0:
		var shop_cost: int = car.get_repair_cost(false)
		_show_toast(Loc.t("hud_dmg_heavy") % [int(round(car.vehicle_health)), shop_cost])
	elif impact_kmh >= 42.0:
		_show_toast(Loc.t("hud_dmg_impact") % int(round(car.vehicle_health)))


func _on_wanted_state_changed(stars: int, is_evading: bool, cooldown_ratio: float, busted_ratio: float) -> void:
	_wanted_stars = stars
	_wanted_evading = is_evading
	_wanted_cd_ratio = cooldown_ratio
	_wanted_bust_ratio = busted_ratio
	if stars <= 0:
		wanted_panel.visible = false
		_refresh_pay_fine_button()
		_layout_top_center_panels()
		return

	wanted_panel.visible = true
	var star_str: String = ""
	for i in range(3):
		star_str += "[*]" if i < stars else "[ ]"
	lbl_wanted_stars.text = Loc.t("pol_prefix") + star_str

	if busted_ratio > 0.05:
		lbl_wanted_state.text = Loc.t("pol_state_busted") % int(busted_ratio * 100.0)
		wanted_bar.visible = true
		wanted_bar.value = busted_ratio * 100.0
		wanted_bar.modulate = Color(1.0, 0.22, 0.20)
	elif is_evading:
		var total_esc: float = wanted_sys.get_escape_cooldown_sec() if wanted_sys != null else WantedSystem.ESCAPE_COOLDOWN_SEC
		var rem_sec: float = cooldown_ratio * total_esc
		lbl_wanted_state.text = Loc.t("pol_state_evading") % rem_sec
		wanted_bar.visible = true
		wanted_bar.value = (1.0 - cooldown_ratio) * 100.0
		wanted_bar.modulate = Color(0.24, 0.88, 0.52)
	else:
		var p_dist: int = int(round(wanted_sys.nearest_police_dist)) if wanted_sys != null else 0
		if p_dist > 0 and p_dist < 500:
			lbl_wanted_state.text = Loc.t("pol_state_pursuit_dist") % p_dist
		else:
			lbl_wanted_state.text = Loc.t("pol_state_pursuit")
		wanted_bar.visible = false

	_refresh_pay_fine_button()
	_layout_top_center_panels()


func _refresh_cash_label() -> void:
	if lbl_cash != null:
		lbl_cash.text = "RM %d" % GameData.cash
	_refresh_pay_fine_button()


func _on_open_world_map() -> void:
	_clear_inputs()
	world_map_overlay.visible = true


func _on_quick_mission() -> void:
	if mission_mgr == null:
		return
	if mission_mgr.active_mission_id != "":
		_show_toast(Loc.t("hud_mission_busy"))
	else:
		mission_mgr.start_nearest_mission()


func _on_go_garage() -> void:
	if wanted_sys != null and wanted_sys.wanted_level > 0 and not GameData.cheat_never_wanted:
		_show_toast(Loc.t("hud_garage_locked"))
		return
	if car != null:
		GameData.set_car_health(GameData.selected_car_id, car.vehicle_health, false)
	GameData.save_game()
	get_tree().change_scene_to_file("res://scenes/main/MainMenu.tscn")


func _on_mission_state_changed(active: bool, title: String, detail: String, target_xz: Vector2) -> void:
	mission_panel.visible = active
	if active:
		lbl_mission_title.text = title
		lbl_mission_detail.text = detail
	if minimap != null:
		minimap.set_mission_marker(target_xz)
	if world_map_canvas != null:
		world_map_canvas.active_target = target_xz
	_layout_top_center_panels()


func _on_pursuit_escaped(stars_cleared: int, bonus_points: int) -> void:
	_total_style_points += bonus_points
	var w_mult: float = _get_weather_bonus_mult()
	var cash_bonus: int = int(round(float(stars_cleared * 250) * w_mult))
	GameData.add_cash(cash_bonus)
	GameData.add_xp(stars_cleared * 60)
	_show_toast(Loc.t("pol_escaped_toast") % [stars_cleared, cash_bonus, _get_weather_bonus_suffix(w_mult)])


func _on_player_busted(_stars_cleared: int) -> void:
	_clean_drive_timer = 0.0
	_clean_streak_tier = 0
	_near_miss_combo = 0
	var fine_paid: int = wanted_sys.last_busted_fine_paid if wanted_sys != null else 0
	if fine_paid > 0:
		_show_toast(Loc.t("pol_busted_fine") % fine_paid)
	else:
		_show_toast(Loc.t("pol_busted_recover"))


func _schedule_silent_update_check() -> void:
	await get_tree().create_timer(2.5).timeout
	if is_inside_tree() and not UpdateManager.is_checking and not UpdateManager.is_downloading:
		_silent_update_check = true
		UpdateManager.check_for_updates()


func _on_manual_check_update() -> void:
	_silent_update_check = false
	btn_check_update.disabled = true
	btn_check_update.text = Loc.t("upd_btn_checking")
	UpdateManager.check_for_updates()


func _on_update_check_completed(status: String, info: Dictionary) -> void:
	btn_check_update.disabled = false
	btn_check_update.text = Loc.t("set_btn_check_upd")
	lbl_ver_info.text = UpdateManager.get_version_summary()

	if status == "up_to_date":
		if not _silent_update_check:
			_show_toast(Loc.t("toast_up_to_date"))
		return
	if status == "error":
		if not _silent_update_check:
			_show_toast(str(info.get("error", Loc.t("toast_upd_fail"))))
		return

	settings_overlay.visible = false
	_clear_inputs()
	upd_progress.visible = false
	upd_progress.value = 0.0
	btn_upd_action.disabled = false
	var notes: String = str(info.get("releaseNotes", Loc.t("upd_notes_default")))

	if status == "pck_available":
		var psize_mb: float = float(info.get("pckSize", 0)) / 1048576.0
		var ver_txt: String = str(info.get("latestVersion", ""))
		lbl_upd_title.text = Loc.t("upd_title_pck") % ver_txt
		lbl_upd_notes.text = notes
		lbl_upd_status.text = Loc.t("upd_status_pck_fast") % maxf(psize_mb, 0.01)
		btn_upd_action.text = Loc.t("upd_btn_dl_pck")
		_pending_update_mode = "pck"
		update_overlay.visible = true
	elif status == "apk_available":
		var asize_mb: float = float(info.get("size", 0)) / 1048576.0
		var aver_txt: String = str(info.get("apkVersionName", info.get("versionName", "")))
		lbl_upd_title.text = Loc.t("upd_title_apk") % aver_txt
		lbl_upd_notes.text = notes
		lbl_upd_status.text = Loc.t("upd_status_apk_bg") % maxf(asize_mb, 0.1)
		btn_upd_action.text = Loc.t("upd_btn_dl_apk")
		_pending_update_mode = "apk"
		update_overlay.visible = true


func _on_update_action_pressed() -> void:
	if _pending_update_mode == "pck":
		btn_upd_action.disabled = true
		upd_progress.visible = true
		upd_progress.value = 0.0
		lbl_upd_status.text = Loc.t("upd_status_dl_pck")
		UpdateManager.start_pck_download()
	elif _pending_update_mode == "apk":
		UpdateManager.start_apk_download()
	elif _pending_update_mode == "reload":
		UpdateManager.apply_downloaded_patch_and_reload()


func _on_update_download_progress(percent: float, downloaded_bytes: int, total_bytes: int) -> void:
	upd_progress.visible = true
	upd_progress.value = percent
	var got_mb: float = float(downloaded_bytes) / 1048576.0
	if total_bytes > 0:
		var tot_mb: float = float(total_bytes) / 1048576.0
		lbl_upd_status.text = Loc.t("upd_dl_progress") % [got_mb, tot_mb, int(percent)]
	else:
		lbl_upd_status.text = Loc.t("upd_dl_progress_unk") % got_mb


func _on_update_download_finished(success: bool, mode: String, message: String) -> void:
	lbl_upd_status.text = message
	btn_upd_action.disabled = false
	if success and mode == "pck":
		_pending_update_mode = "reload"
		btn_upd_action.text = Loc.t("upd_btn_apply")
		lbl_ver_info.text = UpdateManager.get_version_summary()
	elif success and mode == "apk":
		btn_upd_action.text = Loc.t("upd_btn_reopen_apk")


func _clear_inputs() -> void:
	_active_touches.clear()
	_mouse_action = ""
	_wheel_touch_id = -1
	_wheel_steer_val = 0.0


func _refresh_weather_label(mode: int) -> void:
	if lbl_weather == null:
		return
	var clean_mode: int = posmod(mode, GameConfig.WEATHER_COUNT)
	var label_txt: String = GameConfig.get_weather_label(clean_mode)
	if clean_mode == GameConfig.WeatherMode.HUJAN_RENYAI or clean_mode == GameConfig.WeatherMode.HUJAN_LEBAT:
		lbl_weather.text = Loc.t("set_weather_rain_tag") % label_txt
		lbl_weather.add_theme_color_override("font_color", Color(0.48, 0.84, 1.0))
	elif clean_mode == GameConfig.WeatherMode.MALAM or clean_mode == GameConfig.WeatherMode.TENGAH_MALAM or clean_mode == GameConfig.WeatherMode.KABUS_TEBAL:
		lbl_weather.text = Loc.t("set_weather_night_tag") % label_txt
		lbl_weather.add_theme_color_override("font_color", Color(0.76, 0.82, 1.0))
	else:
		lbl_weather.text = label_txt
		lbl_weather.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))


func _sync_settings_ui() -> void:
	_syncing_ui = true
	var sens: float = float(GameConfig.get_setting("steer_sensitivity", 0.65))
	var ret: float = float(GameConfig.get_setting("steer_return", 1.0))
	var gfx: int = int(GameConfig.get_setting("graphics_quality", 1))
	var aud: bool = bool(GameConfig.get_setting("audio_enabled", true))
	var vol: float = float(GameConfig.get_setting("audio_volume", 0.85))
	var traf: bool = bool(GameConfig.get_setting("traffic_enabled", true))
	var w_mode: int = GameConfig.get_weather_mode()
	var cur_lang: String = GameData.get_language()

	if btn_lang_en != null:
		btn_lang_en.modulate = Color(0.98, 0.58, 0.16) if cur_lang == "en" else Color(0.75, 0.80, 0.88)
	if btn_lang_ms != null:
		btn_lang_ms.modulate = Color(0.98, 0.58, 0.16) if cur_lang == "ms" else Color(0.75, 0.80, 0.88)

	sld_sens.value = sens
	lbl_sens_val.text = "%d%%" % int(round(sens * 100.0))
	sld_return.value = ret
	lbl_return_val.text = "%d%%" % int(round(ret * 100.0))
	sld_vol.value = vol
	btn_audio_toggle.text = Loc.t("set_audio_on") if aud else Loc.t("set_audio_off")
	btn_traffic_toggle.text = Loc.t("set_traffic_on") if traf else Loc.t("set_traffic_off")

	btn_gfx_low.modulate = Color(0.98, 0.58, 0.16) if gfx == 0 else Color(0.75, 0.80, 0.88)
	btn_gfx_med.modulate = Color(0.98, 0.58, 0.16) if gfx == 1 else Color(0.75, 0.80, 0.88)
	btn_gfx_high.modulate = Color(0.98, 0.58, 0.16) if gfx == 2 else Color(0.75, 0.80, 0.88)

	_refresh_weather_label(w_mode)
	lbl_ver_info.text = UpdateManager.get_version_summary()
	_syncing_ui = false


func _on_open_settings() -> void:
	_clear_inputs()
	_sync_settings_ui()
	settings_overlay.visible = true


func _on_close_settings() -> void:
	GameConfig.save_settings()
	settings_overlay.visible = false
	_show_toast(Loc.t("set_toast_saved"))


func _on_sens_changed(val: float) -> void:
	if _syncing_ui:
		return
	lbl_sens_val.text = "%d%%" % int(round(val * 100.0))
	GameConfig.set_setting("steer_sensitivity", val, false)


func _on_return_changed(val: float) -> void:
	if _syncing_ui:
		return
	lbl_return_val.text = "%d%%" % int(round(val * 100.0))
	GameConfig.set_setting("steer_return", val, false)


func _set_graphics_quality(q: int) -> void:
	GameConfig.set_setting("graphics_quality", q, true)
	_sync_settings_ui()


func _on_toggle_audio() -> void:
	var cur: bool = bool(GameConfig.get_setting("audio_enabled", true))
	GameConfig.set_setting("audio_enabled", not cur, true)
	_sync_settings_ui()


func _on_toggle_traffic() -> void:
	var cur: bool = bool(GameConfig.get_setting("traffic_enabled", true))
	GameConfig.set_setting("traffic_enabled", not cur, true)
	_sync_settings_ui()


func _on_vol_changed(val: float) -> void:
	if _syncing_ui:
		return
	GameConfig.set_setting("audio_volume", val, false)


func _cycle_weather_mode(step: int) -> void:
	var cur_mode: int = GameConfig.get_weather_mode()
	var next_mode: int = posmod(cur_mode + step, GameConfig.WEATHER_COUNT)
	GameConfig.set_setting("weather_mode", next_mode, true)
	_refresh_weather_label(next_mode)
	var w_label: String = GameConfig.get_weather_label(next_mode)
	if next_mode == GameConfig.WeatherMode.HUJAN_RENYAI or next_mode == GameConfig.WeatherMode.HUJAN_LEBAT:
		_show_toast(Loc.t("set_toast_weather_rain") % w_label)
	elif next_mode == GameConfig.WeatherMode.MALAM or next_mode == GameConfig.WeatherMode.TENGAH_MALAM or next_mode == GameConfig.WeatherMode.KABUS_TEBAL:
		_show_toast(Loc.t("set_toast_weather_night") % w_label)
	else:
		_show_toast(Loc.t("set_toast_weather_plain") % w_label)


func _on_toggle_trans() -> void:
	if car == null:
		return
	car.toggle_transmission_mode()
	_refresh_transmission_ui()
	var mode_txt: String = Loc.t("hud_trans_auto") if car.transmission_mode == CarPhysics.TransmissionMode.AUTO else Loc.t("hud_trans_manual")
	_show_toast(Loc.t("hud_toast_trans") % mode_txt)


func _refresh_transmission_ui() -> void:
	if car == null:
		manual_box.visible = false
		return
	var is_manual: bool = car.transmission_mode == CarPhysics.TransmissionMode.MANUAL
	btn_trans.text = "MT" if is_manual else "AT"
	manual_box.visible = is_manual
	lbl_gear.text = car.get_gear_label()


func _on_cycle_steer_mode() -> void:
	steer_mode = (steer_mode + 1) % 3
	_clear_inputs()
	GameConfig.set_setting("steer_mode", steer_mode, true)
	_apply_steer_mode_ui()


func _apply_steer_mode_ui() -> void:
	left_btn_box.visible = (steer_mode == SteerMode.BUTTONS)
	wheel_pad.visible = (steer_mode == SteerMode.WHEEL)
	gyro_panel.visible = (steer_mode == SteerMode.GYRO)
	match steer_mode:
		SteerMode.BUTTONS:
			btn_ctrl.text = Loc.t("hud_ctrl_btn")
		SteerMode.WHEEL:
			btn_ctrl.text = Loc.t("hud_ctrl_wheel")
		SteerMode.GYRO:
			btn_ctrl.text = Loc.t("hud_ctrl_gyro")


func _on_cycle_camera() -> void:
	if follow_cam != null:
		btn_cam.text = follow_cam.cycle_view_mode()


func _on_reset_car() -> void:
	if car == null:
		return
	_has_prev_car_pos = false
	var emerg_cost: int = car.get_repair_cost(true)
	if emerg_cost <= 0:
		car.recover_vehicle(false)
		_show_toast(Loc.t("hud_reset_free"))
		return

	if GameData.spend_cash(emerg_cost):
		car.recover_vehicle(true)
		_show_toast(Loc.t("hud_reset_tow") % emerg_cost)
	else:
		var shop_cost: int = car.get_repair_cost(false)
		car.recover_vehicle(false)
		_show_toast(Loc.t("hud_reset_short") % [emerg_cost, shop_cost])


func _on_gear_changed(label: String, _idx: int) -> void:
	lbl_gear.text = label


func _on_drift_updated(active: bool, angle_deg: float, points: int) -> void:
	if active:
		lbl_toast.visible = true
		lbl_toast.text = Loc.t("hud_drift_live") % [points, int(angle_deg)]
		_toast_timer = 0.8
	elif points > 25:
		_total_style_points += points
		var w_mult: float = _get_weather_bonus_mult()
		var base_rm: int = maxi(int(points / 4), 15)
		var drift_rm: int = int(round(float(base_rm) * w_mult))
		GameData.add_cash(drift_rm)
		GameData.add_xp(maxi(int(points / 10), 5))
		_show_toast(Loc.t("hud_drift_combo") % [points, drift_rm, _get_weather_bonus_suffix(w_mult)])


func _on_airtime_landed(air_sec: float, bonus: int) -> void:
	_total_style_points += bonus
	var w_mult: float = _get_weather_bonus_mult()
	var base_rm: int = maxi(int(bonus / 2), 40)
	var jump_rm: int = int(round(float(base_rm) * w_mult))
	GameData.add_cash(jump_rm)
	GameData.add_xp(30)
	_show_toast(Loc.t("hud_airtime") % [air_sec, jump_rm, _get_weather_bonus_suffix(w_mult)])


func _show_toast(msg: String) -> void:
	if msg == "":
		return
	lbl_toast.text = msg
	lbl_toast.visible = true
	_toast_timer = 2.2


func _modal_open() -> bool:
	var dev_open: bool = (_dev_overlay != null and _dev_overlay.visible)
	return settings_overlay.visible or update_overlay.visible or world_map_overlay.visible or dev_open


func _input(event: InputEvent) -> void:
	if _modal_open():
		if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
			if _dev_overlay != null and _dev_overlay.visible:
				_dev_overlay.visible = false
			elif update_overlay.visible:
				update_overlay.visible = false
			elif world_map_overlay.visible:
				world_map_overlay.visible = false
			elif settings_overlay.visible:
				_on_close_settings()
		return

	if event is InputEventScreenTouch:
		var ev: InputEventScreenTouch = event as InputEventScreenTouch
		if ev.pressed:
			var act: String = _hit_test_pad(ev.position)
			if act == "wheel":
				_wheel_touch_id = ev.index
				_update_wheel_from_pos(ev.position)
			elif act != "":
				_active_touches[ev.index] = act
		else:
			if ev.index == _wheel_touch_id:
				_wheel_touch_id = -1
				_wheel_steer_val = 0.0
			_active_touches.erase(ev.index)
	elif event is InputEventScreenDrag:
		var ev: InputEventScreenDrag = event as InputEventScreenDrag
		if ev.index == _wheel_touch_id:
			_update_wheel_from_pos(ev.position)
		elif _active_touches.has(ev.index):
			var new_act: String = _hit_test_pad(ev.position)
			if new_act != "" and new_act != "wheel":
				_active_touches[ev.index] = new_act
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var act: String = _hit_test_pad(mb.position)
				if act == "wheel":
					_mouse_action = "wheel"
					_update_wheel_from_pos(mb.position)
				else:
					_mouse_action = act
			else:
				if _mouse_action == "wheel":
					_wheel_steer_val = 0.0
				_mouse_action = ""
	elif event is InputEventMouseMotion and _mouse_action == "wheel":
		_update_wheel_from_pos((event as InputEventMouseMotion).position)
	elif event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event as InputEventKey
		if ke.keycode == KEY_C:
			_on_cycle_camera()
		elif ke.keycode == KEY_R:
			_on_reset_car()
		elif ke.keycode == KEY_M:
			_on_toggle_trans()
		elif ke.keycode == KEY_ESCAPE:
			_on_open_settings()
		elif ke.keycode == KEY_E and car != null:
			car.shift_up()
		elif ke.keycode == KEY_Q and car != null:
			car.shift_down()
		elif ke.keycode == KEY_P and _wanted_stars > 0:
			_on_pay_fine_pressed()


func _hit_test_pad(pos: Vector2) -> String:
	if pad_gas.get_global_rect().has_point(pos):
		return "gas"
	if pad_brake.get_global_rect().has_point(pos):
		return "brake"
	if pad_nos.get_global_rect().has_point(pos):
		return "nos"
	if pad_handbrake.get_global_rect().has_point(pos):
		return "handbrake"
	if steer_mode == SteerMode.BUTTONS:
		if pad_left.get_global_rect().has_point(pos):
			return "left"
		if pad_right.get_global_rect().has_point(pos):
			return "right"
	elif steer_mode == SteerMode.WHEEL:
		if wheel_pad.get_global_rect().has_point(pos):
			return "wheel"
	return ""


func _update_wheel_from_pos(pos: Vector2) -> void:
	var rect: Rect2 = wheel_pad.get_global_rect()
	var center: Vector2 = rect.position + rect.size * 0.5
	var dx: float = (pos.x - center.x) / maxf(rect.size.x * 0.42, 1.0)
	_wheel_steer_val = clampf(-dx, -1.0, 1.0)


func _has_action(act: String) -> bool:
	if _mouse_action == act:
		return true
	for k: Variant in _active_touches.keys():
		if str(_active_touches[k]) == act:
			return true
	return false


func _update_drive_distance_earnings() -> void:
	if car == null:
		return
	var cur_pos: Vector3 = car.global_position
	if _has_prev_car_pos:
		var step_m: float = cur_pos.distance_to(_prev_car_pos)
		if car.grounded_wheels >= 1 and step_m > 0.01 and step_m < 25.0:
			_drive_dist_m += step_m
			if _drive_dist_m >= DRIVE_EARN_METERS:
				var km_gained: int = int(_drive_dist_m / DRIVE_EARN_METERS)
				_drive_dist_m = fmod(_drive_dist_m, DRIVE_EARN_METERS)
				var old_milestones: int = int(_session_km / 5)
				_session_km += km_gained
				var new_milestones: int = int(_session_km / 5)
				var w_mult: float = _get_weather_bonus_mult()

				var earn_rm: int = int(round(float(km_gained * DRIVE_EARN_CASH) * w_mult))
				var milestone_count: int = maxi(new_milestones - old_milestones, 0)
				if milestone_count > 0:
					var bonus_rm: int = int(round(float(milestone_count * MILESTONE_5KM_BONUS) * w_mult))
					var total_rm: int = earn_rm + bonus_rm
					GameData.add_cash(total_rm)
					GameData.add_xp(50 * milestone_count)
					_show_toast(Loc.t("hud_milestone_km") % [_session_km, total_rm, _get_weather_bonus_suffix(w_mult)])
				else:
					GameData.add_cash(earn_rm)
					_show_toast(Loc.t("hud_drive_km") % [km_gained, earn_rm, _get_weather_bonus_suffix(w_mult)])
	_prev_car_pos = cur_pos
	_has_prev_car_pos = true


func _update_bonus_income_trackers(delta: float) -> void:
	if car == null:
		return

	_recent_crash_timer = maxf(0.0, _recent_crash_timer - delta)
	_near_miss_cooldown = maxf(0.0, _near_miss_cooldown - delta)

	if _near_miss_combo_timer > 0.0:
		_near_miss_combo_timer = maxf(0.0, _near_miss_combo_timer - delta)
		if _near_miss_combo_timer <= 0.0:
			_near_miss_combo = 0

	# 1. Near Miss Bonus (>= 70 km/h close overtake without collision)
	if car.speed_kmh >= 70.0 and car.grounded_wheels >= 2 and _recent_crash_timer <= 0.0 and _near_miss_cooldown <= 0.0 and car.get_contact_count() == 0:
		var car_xz := Vector2(car.global_position.x, car.global_position.z)
		for tp: Vector2 in _latest_traffic_positions:
			var d_sq: float = car_xz.distance_squared_to(tp)
			if d_sq >= 4.41 and d_sq <= 33.64:
				_near_miss_cooldown = 1.25
				_near_miss_combo = mini(_near_miss_combo + 1, 4)
				_near_miss_combo_timer = 4.5
				var w_mult: float = _get_weather_bonus_mult()
				var nm_cash: int = int(round(float(NEAR_MISS_BASE_CASH * _near_miss_combo) * w_mult))
				_total_style_points += 35 * _near_miss_combo
				GameData.add_cash(nm_cash)
				GameData.add_xp(15 * _near_miss_combo)
				_show_toast(Loc.t("hud_near_miss") % [_near_miss_combo, nm_cash, _get_weather_bonus_suffix(w_mult)])
				break

	# 2. Clean Speed Streak (>= 90 km/h for 15s without crashing)
	if car.speed_kmh >= 90.0 and car.grounded_wheels >= 2 and _recent_crash_timer <= 0.0:
		_clean_drive_timer += delta
		if _clean_drive_timer >= CLEAN_STREAK_INTERVAL:
			_clean_drive_timer = 0.0
			_clean_streak_tier = mini(_clean_streak_tier + 1, 3)
			var w_mult: float = _get_weather_bonus_mult()
			var clean_cash: int = int(round(float(CLEAN_STREAK_BASE_CASH * _clean_streak_tier) * w_mult))
			_total_style_points += 80 * _clean_streak_tier
			GameData.add_cash(clean_cash)
			GameData.add_xp(35 * _clean_streak_tier)
			_show_toast(Loc.t("hud_clean_speed") % [_clean_streak_tier, clean_cash, _get_weather_bonus_suffix(w_mult)])
	elif car.speed_kmh < 45.0:
		_clean_drive_timer = maxf(0.0, _clean_drive_timer - delta * 2.0)


func _process(delta: float) -> void:
	if _dev_tap_debounce > 0.0:
		_dev_tap_debounce = maxf(0.0, _dev_tap_debounce - delta)
	if _dev_tap_reset_timer > 0.0:
		_dev_tap_reset_timer -= delta
		if _dev_tap_reset_timer <= 0.0:
			_dev_tap_count = 0

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			lbl_toast.visible = false

	# Animate Wanted Panel flashing (Red/Blue during chase, pulse alpha during escape cooldown)
	if wanted_panel.visible and _wanted_stars > 0:
		_wanted_flash_t += delta * (4.0 if _wanted_evading else 7.0)
		if _wanted_evading:
			lbl_wanted_stars.modulate = Color(0.95, 0.98, 1.0, 0.45 + 0.55 * absf(sin(_wanted_flash_t)))
		else:
			var is_red: bool = fmod(_wanted_flash_t, 2.0) < 1.0
			lbl_wanted_stars.modulate = Color(1.0, 0.24, 0.24, 1.0) if is_red else Color(0.28, 0.62, 1.0, 1.0)

	if car == null:
		return

	if _modal_open():
		car.input_throttle = 0.0
		car.input_brake = 0.4
		car.input_steer = 0.0
		car.input_handbrake = false
		car.input_nos = false
		_prev_car_pos = car.global_position
		_has_prev_car_pos = true
		lbl_meta.text = "v%s  |  %d FPS" % [GameConfig.app_version, Engine.get_frames_per_second()]
		return

	_update_drive_distance_earnings()
	_update_bonus_income_trackers(delta)

	var gas: float = 1.0 if (_has_action("gas") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0
	var brake: float = 1.0 if (_has_action("brake") or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0
	var hb: bool = _has_action("handbrake") or Input.is_key_pressed(KEY_SPACE)
	var nos_pressed: bool = _has_action("nos") or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_N)

	var steer: float = 0.0
	if steer_mode == SteerMode.BUTTONS:
		if _has_action("left"):
			steer += 1.0
		if _has_action("right"):
			steer -= 1.0
	elif steer_mode == SteerMode.WHEEL:
		steer = _wheel_steer_val
		wheel_visual.rotation = -_wheel_steer_val * 1.45
	elif steer_mode == SteerMode.GYRO:
		var accel: Vector3 = Input.get_accelerometer()
		var tilt: float = clampf(-accel.y / 5.2, -1.0, 1.0)
		if absf(tilt) < 0.07:
			tilt = 0.0
		steer = tilt
		gyro_bar.value = 50.0 - steer * 50.0

	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer = clampf(steer + 1.0, -1.0, 1.0)
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer = clampf(steer - 1.0, -1.0, 1.0)

	car.input_throttle = gas
	car.input_brake = brake
	car.input_handbrake = hb
	car.input_nos = nos_pressed
	car.input_steer = steer

	pad_gas.modulate.a = 1.0 if gas > 0.1 else 0.72
	pad_brake.modulate.a = 1.0 if brake > 0.1 else 0.72
	pad_handbrake.modulate.a = 1.0 if hb else 0.72
	pad_nos.modulate.a = 1.0 if car.is_nos_active else 0.78
	lbl_nos.text = "NOS %d%%" % int(round(car.nos_charge))
	pad_left.modulate.a = 1.0 if steer > 0.1 else 0.72
	pad_right.modulate.a = 1.0 if steer < -0.1 else 0.72

	lbl_speed.text = "%03d" % int(round(car.speed_kmh))
	lbl_gear.text = car.get_gear_label()

	var rpm_pct: float = clampf((car.current_rpm / car.max_rpm) * 100.0, 0.0, 100.0)
	rpm_bar.value = rpm_pct
	if car.current_rpm >= car.redline_rpm:
		rpm_bar.modulate = Color(1.0, 0.22, 0.18)
	elif car.current_rpm >= car.redline_rpm * 0.78:
		rpm_bar.modulate = Color(1.0, 0.65, 0.12)
	else:
		rpm_bar.modulate = Color(0.92, 0.96, 1.0)

	var state_tag: String = "NOS!" if car.is_nos_active else ("DRIFT" if car.is_drifting else ("HB" if hb else ("LIMITER" if car.rev_limiter_active else "RPM %d" % int(car.current_rpm))))
	var total_km_f: float = float(_session_km) + (_drive_dist_m / DRIVE_EARN_METERS)
	if car.vehicle_health < 99.5:
		lbl_status.text = Loc.t("hud_status_hp") % [state_tag, int(round(car.vehicle_health)), total_km_f]
	else:
		lbl_status.text = Loc.t("hud_status_style") % [state_tag, total_km_f, _total_style_points]

	lbl_meta.text = "v%s  |  %d FPS" % [GameConfig.app_version, Engine.get_frames_per_second()]
