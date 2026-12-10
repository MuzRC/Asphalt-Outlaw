extends CanvasLayer
class_name HUDController

enum SteerMode { BUTTONS, WHEEL, GYRO }

var car: CarPhysics
var car_visuals: CarVisuals
var follow_cam: FollowCamera
var steer_mode: int = SteerMode.BUTTONS

# Multi-touch tracking map: touch_index -> action_name
var _active_touches: Dictionary = {}
var _mouse_action: String = ""
var _wheel_touch_id: int = -1
var _wheel_steer_val: float = 0.0
var _toast_timer: float = 0.0
var _total_style_points: int = 0
var _syncing_ui: bool = false

@onready var lbl_meta: Label = $TopLeftBar/Margin/HBox/LblMeta
@onready var btn_trans: Button = $TopLeftBar/Margin/HBox/BtnTrans
@onready var btn_ctrl: Button = $TopLeftBar/Margin/HBox/BtnCtrl

@onready var btn_cam: Button = $TopRightBar/Margin/HBox/BtnCam
@onready var btn_reset: Button = $TopRightBar/Margin/HBox/BtnReset
@onready var btn_settings: Button = $TopRightBar/Margin/HBox/BtnSettings

@onready var lbl_toast: Label = $CenterToast

@onready var left_btn_box: Control = $LeftSteerButtons
@onready var pad_left: Panel = $LeftSteerButtons/PadLeft
@onready var pad_right: Panel = $LeftSteerButtons/PadRight
@onready var wheel_pad: Control = $VirtualWheelPad
@onready var wheel_visual: Label = $VirtualWheelPad/WheelVisual
@onready var gyro_panel: PanelContainer = $GyroIndicator
@onready var gyro_bar: ProgressBar = $GyroIndicator/Margin/VBox/GyroBar

@onready var lbl_speed: Label = $ClusterPanel/Margin/VBox/TopRow/LblSpeed
@onready var lbl_gear: Label = $ClusterPanel/Margin/VBox/TopRow/LblGear
@onready var rpm_bar: ProgressBar = $ClusterPanel/Margin/VBox/RpmBar
@onready var lbl_status: Label = $ClusterPanel/Margin/VBox/LblStatus

@onready var manual_box: Control = $ManualShiftBox
@onready var btn_shift_up: Button = $ManualShiftBox/BtnShiftUp
@onready var btn_shift_down: Button = $ManualShiftBox/BtnShiftDown

@onready var pad_handbrake: Panel = $RightPedals/PadHandbrake
@onready var pad_brake: Panel = $RightPedals/PadBrake
@onready var pad_gas: Panel = $RightPedals/PadGas

# Settings Modal Controls
@onready var settings_overlay: Control = $SettingsOverlay
@onready var sld_sens: HSlider = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/SensRow/SldSens
@onready var lbl_sens_val: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/SensRow/LblSensVal
@onready var sld_return: HSlider = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/ReturnRow/SldReturn
@onready var lbl_return_val: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/ReturnRow/LblReturnVal
@onready var btn_gfx_low: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/GfxRow/BtnGfxLow
@onready var btn_gfx_med: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/GfxRow/BtnGfxMed
@onready var btn_gfx_high: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/GfxRow/BtnGfxHigh
@onready var btn_audio_toggle: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/AudioRow/BtnAudioToggle
@onready var sld_vol: HSlider = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/AudioRow/SldVol
@onready var btn_car_prev: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/CarRow/BtnCarPrev
@onready var lbl_car_model: Label = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/CarRow/LblCarModel
@onready var btn_car_next: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/CarRow/BtnCarNext
@onready var btn_close_settings: Button = $SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox/BtnCloseSettings


func bind_vehicle(target_car: CarPhysics) -> void:
	car = target_car
	if car != null:
		follow_cam = car.get_node_or_null("CameraPivot") as FollowCamera
		car_visuals = car.get_node_or_null("VisualRoot") as CarVisuals
		car.gear_changed.connect(_on_gear_changed)
		car.drift_updated.connect(_on_drift_updated)
		car.airtime_landed.connect(_on_airtime_landed)
		_refresh_transmission_ui()
		if follow_cam != null:
			btn_cam.text = follow_cam.get_mode_label()
		if car_visuals != null:
			lbl_car_model.text = car_visuals.get_vehicle_display_label()


func _ready() -> void:
	steer_mode = clampi(int(GameConfig.get_setting("steer_mode", SteerMode.BUTTONS)), 0, 2)

	btn_trans.pressed.connect(_on_toggle_trans)
	btn_ctrl.pressed.connect(_on_cycle_steer_mode)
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
	btn_car_prev.pressed.connect(func(): _cycle_car_model(-1))
	btn_car_next.pressed.connect(func(): _cycle_car_model(1))

	lbl_toast.visible = false
	settings_overlay.visible = false
	_apply_steer_mode_ui()
	_refresh_transmission_ui()
	_sync_settings_ui()


func _sync_settings_ui() -> void:
	_syncing_ui = true
	var sens := float(GameConfig.get_setting("steer_sensitivity", 0.65))
	var ret := float(GameConfig.get_setting("steer_return", 1.0))
	var gfx := int(GameConfig.get_setting("graphics_quality", 1))
	var aud := bool(GameConfig.get_setting("audio_enabled", true))
	var vol := float(GameConfig.get_setting("audio_volume", 0.70))

	sld_sens.value = sens
	lbl_sens_val.text = "%d%%" % int(round(sens * 100.0))
	sld_return.value = ret
	lbl_return_val.text = "%d%%" % int(round(ret * 100.0))
	sld_vol.value = vol
	btn_audio_toggle.text = "BUNYI: ON" if aud else "BUNYI: OFF"

	btn_gfx_low.modulate = Color(0.98, 0.58, 0.16) if gfx == 0 else Color(0.75, 0.80, 0.88)
	btn_gfx_med.modulate = Color(0.98, 0.58, 0.16) if gfx == 1 else Color(0.75, 0.80, 0.88)
	btn_gfx_high.modulate = Color(0.98, 0.58, 0.16) if gfx == 2 else Color(0.75, 0.80, 0.88)

	if car_visuals != null:
		lbl_car_model.text = car_visuals.get_vehicle_display_label()
	_syncing_ui = false


func _on_open_settings() -> void:
	_active_touches.clear()
	_mouse_action = ""
	_wheel_touch_id = -1
	_wheel_steer_val = 0.0
	_sync_settings_ui()
	settings_overlay.visible = true


func _on_close_settings() -> void:
	GameConfig.save_settings()
	settings_overlay.visible = false
	_show_toast("Tetapan disimpan")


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
	var cur := bool(GameConfig.get_setting("audio_enabled", true))
	GameConfig.set_setting("audio_enabled", not cur, true)
	_sync_settings_ui()


func _on_vol_changed(val: float) -> void:
	if _syncing_ui:
		return
	GameConfig.set_setting("audio_volume", val, false)


func _cycle_car_model(step: int) -> void:
	if car_visuals == null:
		return
	car_visuals.cycle_vehicle_model(step)
	lbl_car_model.text = car_visuals.get_vehicle_display_label()


func _on_toggle_trans() -> void:
	if car == null:
		return
	car.toggle_transmission_mode()
	_refresh_transmission_ui()
	var mode_txt := "AUTOMATIK (AT)" if car.transmission_mode == CarPhysics.TransmissionMode.AUTO else "MANUAL (MT)"
	_show_toast("Transmisi: %s" % mode_txt)


func _refresh_transmission_ui() -> void:
	if car == null:
		manual_box.visible = false
		return
	var is_manual := car.transmission_mode == CarPhysics.TransmissionMode.MANUAL
	btn_trans.text = "MT" if is_manual else "AT"
	manual_box.visible = is_manual
	lbl_gear.text = car.get_gear_label()


func _on_cycle_steer_mode() -> void:
	steer_mode = (steer_mode + 1) % 3
	_active_touches.clear()
	_wheel_touch_id = -1
	_wheel_steer_val = 0.0
	GameConfig.set_setting("steer_mode", steer_mode, true)
	_apply_steer_mode_ui()


func _apply_steer_mode_ui() -> void:
	left_btn_box.visible = (steer_mode == SteerMode.BUTTONS)
	wheel_pad.visible = (steer_mode == SteerMode.WHEEL)
	gyro_panel.visible = (steer_mode == SteerMode.GYRO)
	match steer_mode:
		SteerMode.BUTTONS:
			btn_ctrl.text = "KAWAL: BTN"
		SteerMode.WHEEL:
			btn_ctrl.text = "KAWAL: STERENG"
		SteerMode.GYRO:
			btn_ctrl.text = "KAWAL: GYRO"


func _on_cycle_camera() -> void:
	if follow_cam != null:
		btn_cam.text = follow_cam.cycle_view_mode()


func _on_reset_car() -> void:
	if car != null:
		car.recover_vehicle()
		_show_toast("Kereta dipulihkan")


func _on_gear_changed(label: String, _idx: int) -> void:
	lbl_gear.text = label


func _on_drift_updated(active: bool, angle_deg: float, points: int) -> void:
	if active:
		lbl_toast.visible = true
		lbl_toast.text = "DRIFT  +%d  (%d deg)" % [points, int(angle_deg)]
		_toast_timer = 0.8
	elif points > 20:
		_total_style_points += points
		_show_toast("KOMBO DRIFT +%d!" % points)


func _on_airtime_landed(air_sec: float, bonus: int) -> void:
	_total_style_points += bonus
	_show_toast("LOMPATAN %.1fs  +%d!" % [air_sec, bonus])


func _show_toast(msg: String) -> void:
	lbl_toast.text = msg
	lbl_toast.visible = true
	_toast_timer = 1.6


# --- Multi-Touch Input Router (Blocked cleanly when Settings Overlay is open) ---
func _input(event: InputEvent) -> void:
	if settings_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
			_on_close_settings()
		return

	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			var act := _hit_test_pad(ev.position)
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
		var ev := event as InputEventScreenDrag
		if ev.index == _wheel_touch_id:
			_update_wheel_from_pos(ev.position)
		elif _active_touches.has(ev.index):
			var new_act := _hit_test_pad(ev.position)
			if new_act != "" and new_act != "wheel":
				_active_touches[ev.index] = new_act
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var act := _hit_test_pad(mb.position)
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
		var ke := event as InputEventKey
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


func _hit_test_pad(pos: Vector2) -> String:
	if pad_gas.get_global_rect().has_point(pos):
		return "gas"
	if pad_brake.get_global_rect().has_point(pos):
		return "brake"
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
	var rect := wheel_pad.get_global_rect()
	var center := rect.position + rect.size * 0.5
	var dx := (pos.x - center.x) / maxf(rect.size.x * 0.42, 1.0)
	_wheel_steer_val = clampf(-dx, -1.0, 1.0)


func _has_action(act: String) -> bool:
	if _mouse_action == act:
		return true
	for k in _active_touches:
		if _active_touches[k] == act:
			return true
	return false


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			lbl_toast.visible = false

	if car == null:
		return

	if settings_overlay.visible:
		car.input_throttle = 0.0
		car.input_brake = 0.4
		car.input_steer = 0.0
		car.input_handbrake = false
		lbl_meta.text = "v%s  |  %d FPS" % [GameConfig.app_version, Engine.get_frames_per_second()]
		return

	var gas := 1.0 if (_has_action("gas") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0
	var brake := 1.0 if (_has_action("brake") or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0
	var hb := _has_action("handbrake") or Input.is_key_pressed(KEY_SPACE)

	var steer := 0.0
	if steer_mode == SteerMode.BUTTONS:
		if _has_action("left"):
			steer += 1.0
		if _has_action("right"):
			steer -= 1.0
	elif steer_mode == SteerMode.WHEEL:
		steer = _wheel_steer_val
		wheel_visual.rotation = -_wheel_steer_val * 1.45
	elif steer_mode == SteerMode.GYRO:
		var accel := Input.get_accelerometer()
		var tilt := clampf(-accel.y / 5.2, -1.0, 1.0)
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
	car.input_steer = steer

	pad_gas.modulate.a = 1.0 if gas > 0.1 else 0.72
	pad_brake.modulate.a = 1.0 if brake > 0.1 else 0.72
	pad_handbrake.modulate.a = 1.0 if hb else 0.72
	pad_left.modulate.a = 1.0 if steer > 0.1 else 0.72
	pad_right.modulate.a = 1.0 if steer < -0.1 else 0.72

	lbl_speed.text = "%03d" % int(round(car.speed_kmh))
	lbl_gear.text = car.get_gear_label()

	var rpm_pct := clampf((car.current_rpm / car.max_rpm) * 100.0, 0.0, 100.0)
	rpm_bar.value = rpm_pct
	if car.current_rpm >= car.redline_rpm:
		rpm_bar.modulate = Color(1.0, 0.22, 0.18)
	elif car.current_rpm >= car.redline_rpm * 0.78:
		rpm_bar.modulate = Color(1.0, 0.65, 0.12)
	else:
		rpm_bar.modulate = Color(0.92, 0.96, 1.0)

	var state_tag := "DRIFT" if car.is_drifting else ("HB" if hb else ("LIMITER" if car.rev_limiter_active else "RPM %d" % int(car.current_rpm)))
	lbl_status.text = "%s  |  GAYA: %d" % [state_tag, _total_style_points]

	lbl_meta.text = "v%s  |  %d FPS" % [GameConfig.app_version, Engine.get_frames_per_second()]
