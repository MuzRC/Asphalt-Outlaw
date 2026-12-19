extends Node3D
class_name GarageController

const Loc = preload("res://scripts/utils/Loc.gd")
const TitleMenuUIScript = preload("res://scripts/ui/TitleMenuUI.gd")
const WORLD_SCENE_PATH: String = "res://scenes/main/World.tscn"

var _cars: Array[Dictionary] = []
var _preview_idx: int = 0
var _active_tab: int = 0 # 0 = Paint/Finish, 1 = Vinyl, 2 = Upgrades
var _orbit_yaw: float = 0.55
var _orbit_pitch: float = -0.22
var _is_dragging: bool = false
var _last_drag_pos: Vector2 = Vector2.ZERO
var _idle_spin_delay: float = 0.0
var _toast_timer: float = 0.0
var _pending_update_mode: String = ""
var _title_ui: Control = null
var _title_mode: bool = false
var _auto_entering_world: bool = false
var btn_back_menu: Button = null

var _showcase_model: Node3D
var _showcase_car_id: String = ""
var _showcase_dims: Vector3 = Vector3(1.90, 1.40, 4.40)
var _body_meshes: Array[MeshInstance3D] = []
var _turntable_ring: MeshInstance3D
var _turntable_glow: MeshInstance3D
var _base_cam_pos: Vector3 = Vector3(0.0, 1.5, 6.8)
var _target_cam_scale: float = 1.0
var _target_ring_scale: float = 1.0

# Patch 6.31: Unpaid Workshop Preview Draft State (Preview 360 before Buying)
var _draft_car_id: String = ""
var _draft_paint: int = -1
var _draft_finish: int = 1
var _draft_vinyl: int = 0
var _draft_vcol: int = 0

# Patch 6.42c: Floating XP Capsule (Option A), Large Solid BUY Button & Vehicle Perk Badge
var _xp_capsule: PanelContainer
var _lbl_xp_lvl: Label
var _xp_bar: ProgressBar
var _lbl_xp_bar_val: Label
var _lbl_xp_bonus: Label
var _xp_fill_normal: StyleBoxFlat
var _xp_fill_max: StyleBoxFlat

var _perk_badge_panel: PanelContainer
var _lbl_vehicle_perk: Label
var _perk_style_gold: StyleBoxFlat
var _perk_style_cyan: StyleBoxFlat

var _buy_style_green: StyleBoxFlat
var _buy_style_red: StyleBoxFlat
var _buy_style_blue: StyleBoxFlat
var _buy_style_grey: StyleBoxFlat

@onready var turntable: Node3D = $Turntable
@onready var cam_pivot: Node3D = $CameraPivot
@onready var garage_cam: Camera3D = $CameraPivot/Camera3D

@onready var lbl_title: Label = $GarageUI/TopBar/Margin/HBox/LblTitle
@onready var lbl_cash: Label = $GarageUI/TopBar/Margin/HBox/LblCash
@onready var lbl_level: Label = $GarageUI/TopBar/Margin/HBox/LblLevel
@onready var btn_update: Button = $GarageUI/TopBar/Margin/HBox/BtnUpdate
var btn_lang: Button

@onready var left_panel: PanelContainer = $GarageUI/LeftPanel
@onready var btn_prev_car: Button = $GarageUI/LeftPanel/Margin/VBox/CarNav/BtnPrevCar
@onready var lbl_car_name: Label = $GarageUI/LeftPanel/Margin/VBox/CarNav/LblCarName
@onready var btn_next_car: Button = $GarageUI/LeftPanel/Margin/VBox/CarNav/BtnNextCar
@onready var lbl_car_tagline: Label = $GarageUI/LeftPanel/Margin/VBox/LblCarTagline
@onready var lbl_stat_pwr: Label = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/LblPwr
@onready var lbl_stat_spd: Label = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/LblSpd
@onready var lbl_stat_grp: Label = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/LblGrp
@onready var lbl_stat_brk: Label = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/LblBrk
@onready var bar_power: ProgressBar = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/BarPower
@onready var bar_speed: ProgressBar = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/BarSpeed
@onready var bar_grip: ProgressBar = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/BarGrip
@onready var bar_brake: ProgressBar = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/BarBrake
@onready var btn_buy_select: Button = $GarageUI/LeftPanel/Margin/VBox/BtnBuySelect
@onready var lbl_progress_info: Label = $GarageUI/LeftPanel/Margin/VBox/LblProgressInfo

@onready var btn_tab_paint: Button = $GarageUI/RightPanel/Margin/VBox/TabRow/BtnTabPaint
var btn_tab_vinyl: Button
@onready var btn_tab_upg: Button = $GarageUI/RightPanel/Margin/VBox/TabRow/BtnTabUpg
@onready var paint_section: VBoxContainer = $GarageUI/RightPanel/Margin/VBox/PaintSection
@onready var paint_grid: GridContainer = $GarageUI/RightPanel/Margin/VBox/PaintSection/PaintGrid
var btn_orig_livery: Button
@onready var btn_fin_gloss: Button = $GarageUI/RightPanel/Margin/VBox/PaintSection/FinishRow/BtnGloss
@onready var btn_fin_metal: Button = $GarageUI/RightPanel/Margin/VBox/PaintSection/FinishRow/BtnMetallic
@onready var btn_fin_matte: Button = $GarageUI/RightPanel/Margin/VBox/PaintSection/FinishRow/BtnMatte
@onready var lbl_paint_name: Label = $GarageUI/RightPanel/Margin/VBox/PaintSection/LblPaintName

# Dynamic Patch 6.31 Vinyl Section & Shared Cosmetic Checkout Row
var vinyl_section: VBoxContainer
var lbl_vinyl_status: Label
var _btn_vinyl_patterns: Array[Button] = []
var lbl_vinyl_color: Label
var _btn_vinyl_colors: Array[Button] = []
var _paint_swatch_btns: Array[Button] = []
var cosmetic_checkout_row: HBoxContainer
var btn_cosmetic_reset: Button
var btn_cosmetic_buy: Button

@onready var upg_section: VBoxContainer = $GarageUI/RightPanel/Margin/VBox/UpgradeSection
@onready var btn_upg_eng: Button = $GarageUI/RightPanel/Margin/VBox/UpgradeSection/BtnUpgEngine
@onready var btn_upg_tire: Button = $GarageUI/RightPanel/Margin/VBox/UpgradeSection/BtnUpgTire
@onready var btn_upg_brake: Button = $GarageUI/RightPanel/Margin/VBox/UpgradeSection/BtnUpgBrake
@onready var btn_upg_weight: Button = $GarageUI/RightPanel/Margin/VBox/UpgradeSection/BtnUpgWeight

@onready var btn_drive: Button = $GarageUI/BtnDriveNow
@onready var lbl_toast: Label = $GarageUI/ToastLabel
@onready var lbl_credit: Label = $GarageUI/CreditLabel

# Update Modal inside Garage
@onready var update_overlay: Control = $GarageUI/UpdateOverlay
@onready var lbl_upd_title: Label = $GarageUI/UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/LblUpdTitle
@onready var lbl_upd_notes: Label = $GarageUI/UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/LblUpdNotes
@onready var upd_progress: ProgressBar = $GarageUI/UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/UpdProgress
@onready var lbl_upd_status: Label = $GarageUI/UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/LblUpdStatus
@onready var btn_upd_action: Button = $GarageUI/UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/BtnRow/BtnUpdAction
@onready var btn_upd_close: Button = $GarageUI/UpdateOverlay/CenterBox/UpdatePanel/Margin/VBox/BtnRow/BtnUpdClose


func _ready() -> void:
	Loc.set_lang(GameData.get_language())

	# Phase P1b: Quick Resume (Auto-Drive directly into Open World after Boot when enabled)
	var direct_garage: bool = GameData.open_garage_directly
	GameData.open_garage_directly = false
	if (not direct_garage) and GameData.is_quick_resume_enabled():
		_auto_entering_world = true
		var gui_root: CanvasLayer = get_node_or_null("GarageUI") as CanvasLayer
		if gui_root != null:
			gui_root.visible = false
		call_deferred("_enter_world_direct")
		return

	_cars = CarDatabase.get_all_cars()
	_sync_preview_idx_to_selected_car()

	if garage_cam != null and garage_cam.position.length() > 1.0:
		_base_cam_pos = garage_cam.position

	_setup_showroom_environment()
	_build_paint_buttons()
	_ensure_orig_livery_button()
	_ensure_lang_button()
	_ensure_back_menu_button()
	_build_vinyl_and_checkout_ui()
	_build_patch642_garage_ui()
	_build_title_menu_overlay()
	_connect_ui()

	lbl_toast.visible = false
	update_overlay.visible = false

	_load_draft_from_saved(_current_car_id())
	_apply_static_texts()
	_select_tab(0)
	_refresh_garage_view()
	_set_title_mode(not direct_garage)


func _exit_tree() -> void:
	if GameData.language_changed.is_connected(_on_language_changed):
		GameData.language_changed.disconnect(_on_language_changed)
	if GameData.data_changed.is_connected(_on_game_data_changed):
		GameData.data_changed.disconnect(_on_game_data_changed)
	if GameData.slot_changed.is_connected(_on_slot_changed):
		GameData.slot_changed.disconnect(_on_slot_changed)
	if GameData.profile_changed.is_connected(_on_profile_changed):
		GameData.profile_changed.disconnect(_on_profile_changed)
	if UpdateManager.check_completed.is_connected(_on_update_check_completed):
		UpdateManager.check_completed.disconnect(_on_update_check_completed)
	if UpdateManager.download_progress.is_connected(_on_update_download_progress):
		UpdateManager.download_progress.disconnect(_on_update_download_progress)
	if UpdateManager.download_finished.is_connected(_on_update_download_finished):
		UpdateManager.download_finished.disconnect(_on_update_download_finished)


func _setup_showroom_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.74, 0.88)
	env.ambient_light_energy = 0.80
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.08, 0.14)
	env.fog_density = 0.022

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_turntable_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.25
	cyl.bottom_radius = 3.40
	cyl.height = 0.14
	cyl.radial_segments = 32
	_turntable_ring.mesh = cyl
	_turntable_ring.position = Vector3(0.0, -0.07, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.14, 0.17, 0.24)
	rmat.metallic = 0.45
	rmat.roughness = 0.35
	_turntable_ring.material_override = rmat
	turntable.add_child(_turntable_ring)

	_turntable_glow = MeshInstance3D.new()
	var gcyl := CylinderMesh.new()
	gcyl.top_radius = 3.44
	gcyl.bottom_radius = 3.44
	gcyl.height = 0.05
	gcyl.radial_segments = 32
	_turntable_glow.mesh = gcyl
	_turntable_glow.position = Vector3(0.0, -0.01, 0.0)
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(0.98, 0.48, 0.12)
	_turntable_glow.material_override = gmat
	turntable.add_child(_turntable_glow)

	var floor_mi := MeshInstance3D.new()
	var fplane := PlaneMesh.new()
	fplane.size = Vector2(54.0, 54.0)
	floor_mi.mesh = fplane
	floor_mi.position = Vector3(0.0, -0.14, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.07, 0.09, 0.13)
	fmat.roughness = 0.65
	floor_mi.material_override = fmat
	add_child(floor_mi)


func _make_swatch_style(col: Color, border_col: Color, border_w: int = 2, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.border_color = border_col
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	return sb


func _format_int(val: int) -> String:
	var neg: bool = val < 0
	var s: String = str(absi(val))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s.substr(i, 1) + out
		count += 1
	return ("-" + out) if neg else out


func _build_patch642_garage_ui() -> void:
	var garage_ui: CanvasLayer = get_node_or_null("GarageUI") as CanvasLayer

	# 1. Hide old LblLevel in TopBar & create Floating XP Capsule (Option A: Top-Center under TopBar)
	if lbl_level != null:
		lbl_level.visible = false

	if garage_ui != null:
		_xp_capsule = PanelContainer.new()
		_xp_capsule.name = "FloatingXPCapsule"
		_xp_capsule.anchor_left = 0.5
		_xp_capsule.anchor_right = 0.5
		_xp_capsule.anchor_top = 0.0
		_xp_capsule.anchor_bottom = 0.0
		_xp_capsule.offset_left = -220.0
		_xp_capsule.offset_right = 220.0
		_xp_capsule.offset_top = 84.0
		_xp_capsule.offset_bottom = 134.0
		_xp_capsule.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_xp_capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_xp_capsule.add_theme_stylebox_override("panel", _make_swatch_style(
			Color(0.05, 0.08, 0.14, 0.90),
			Color(0.98, 0.62, 0.18, 0.80),
			2,
			14
		))
		garage_ui.add_child(_xp_capsule)
		if update_overlay != null:
			garage_ui.move_child(_xp_capsule, update_overlay.get_index())

		var cap_margin := MarginContainer.new()
		cap_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap_margin.add_theme_constant_override("margin_left", 14)
		cap_margin.add_theme_constant_override("margin_top", 6)
		cap_margin.add_theme_constant_override("margin_right", 14)
		cap_margin.add_theme_constant_override("margin_bottom", 6)
		_xp_capsule.add_child(cap_margin)

		var cap_hbox := HBoxContainer.new()
		cap_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap_hbox.add_theme_constant_override("separation", 10)
		cap_margin.add_child(cap_hbox)

		_lbl_xp_lvl = Label.new()
		_lbl_xp_lvl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl_xp_lvl.text = "LVL 1"
		_lbl_xp_lvl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl_xp_lvl.add_theme_font_size_override("font_size", 16)
		_lbl_xp_lvl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24))
		_lbl_xp_lvl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.10, 0.95))
		_lbl_xp_lvl.add_theme_constant_override("outline_size", 2)
		cap_hbox.add_child(_lbl_xp_lvl)

		_xp_bar = ProgressBar.new()
		_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_xp_bar.custom_minimum_size = Vector2(0, 24)
		_xp_bar.min_value = 0.0
		_xp_bar.max_value = 100.0
		_xp_bar.value = 0.0
		_xp_bar.show_percentage = false

		var bar_bg: StyleBoxFlat = _make_swatch_style(
			Color(0.09, 0.13, 0.22, 0.95),
			Color(0.32, 0.44, 0.60, 0.68),
			1,
			8
		)
		_xp_fill_normal = _make_swatch_style(
			Color(0.96, 0.56, 0.12, 0.96),
			Color(1.0, 0.84, 0.42, 0.90),
			1,
			8
		)
		_xp_fill_max = _make_swatch_style(
			Color(0.98, 0.78, 0.16, 0.98),
			Color(1.0, 0.95, 0.64, 0.96),
			1,
			8
		)
		_xp_bar.add_theme_stylebox_override("background", bar_bg)
		_xp_bar.add_theme_stylebox_override("fill", _xp_fill_normal)
		cap_hbox.add_child(_xp_bar)

		_lbl_xp_bar_val = Label.new()
		_lbl_xp_bar_val.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl_xp_bar_val.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lbl_xp_bar_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl_xp_bar_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl_xp_bar_val.text = "0 / 1,200 XP"
		_lbl_xp_bar_val.add_theme_font_size_override("font_size", 13)
		_lbl_xp_bar_val.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
		_lbl_xp_bar_val.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 1.0))
		_lbl_xp_bar_val.add_theme_constant_override("outline_size", 3)
		_xp_bar.add_child(_lbl_xp_bar_val)

		_lbl_xp_bonus = Label.new()
		_lbl_xp_bonus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl_xp_bonus.text = "+0% RM"
		_lbl_xp_bonus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl_xp_bonus.add_theme_font_size_override("font_size", 14)
		_lbl_xp_bonus.add_theme_color_override("font_color", Color(0.32, 0.96, 0.56))
		_lbl_xp_bonus.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.10, 0.95))
		_lbl_xp_bonus.add_theme_constant_override("outline_size", 2)
		cap_hbox.add_child(_lbl_xp_bonus)

	# 2. Shift ToastLabel cleanly below Floating XP Capsule to prevent any overlap
	if lbl_toast != null:
		lbl_toast.offset_top = 144.0
		lbl_toast.offset_bottom = 186.0

	# 3. Expand LeftPanel height to comfortably fit 52px BUY button + Vehicle Perk Badge
	if left_panel != null:
		left_panel.offset_bottom = 576.0

	# 4. Prepare Solid Styles & Bold Typography for Large BUY / SELECT / EQUIPPED Button
	_buy_style_green = _make_swatch_style(
		Color(0.08, 0.62, 0.34, 0.96),
		Color(0.42, 1.0, 0.68, 0.96),
		2,
		12
	)
	_buy_style_red = _make_swatch_style(
		Color(0.56, 0.12, 0.15, 0.94),
		Color(0.98, 0.38, 0.36, 0.92),
		2,
		12
	)
	_buy_style_blue = _make_swatch_style(
		Color(0.08, 0.44, 0.86, 0.96),
		Color(0.44, 0.86, 1.0, 0.96),
		2,
		12
	)
	_buy_style_grey = _make_swatch_style(
		Color(0.24, 0.29, 0.37, 0.92),
		Color(0.54, 0.62, 0.72, 0.80),
		2,
		12
	)

	if btn_buy_select != null:
		btn_buy_select.custom_minimum_size = Vector2(0, 52)
		btn_buy_select.add_theme_font_size_override("font_size", 17)
		btn_buy_select.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.92))
		btn_buy_select.add_theme_constant_override("outline_size", 2)

	# 5. Build Vehicle Perk Badge directly under Missions | Crates in LeftPanel
	var left_vbox: VBoxContainer = get_node_or_null("GarageUI/LeftPanel/Margin/VBox") as VBoxContainer
	if left_vbox != null:
		_perk_style_gold = _make_swatch_style(
			Color(0.24, 0.17, 0.04, 0.92),
			Color(0.98, 0.78, 0.20, 0.92),
			2,
			10
		)
		_perk_style_cyan = _make_swatch_style(
			Color(0.05, 0.18, 0.24, 0.92),
			Color(0.22, 0.86, 0.96, 0.90),
			2,
			10
		)

		_perk_badge_panel = PanelContainer.new()
		_perk_badge_panel.name = "VehiclePerkBadge"
		_perk_badge_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_perk_badge_panel.add_theme_stylebox_override("panel", _perk_style_cyan)
		left_vbox.add_child(_perk_badge_panel)

		var p_margin := MarginContainer.new()
		p_margin.add_theme_constant_override("margin_left", 10)
		p_margin.add_theme_constant_override("margin_top", 6)
		p_margin.add_theme_constant_override("margin_right", 10)
		p_margin.add_theme_constant_override("margin_bottom", 6)
		_perk_badge_panel.add_child(p_margin)

		_lbl_vehicle_perk = Label.new()
		_lbl_vehicle_perk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl_vehicle_perk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl_vehicle_perk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lbl_vehicle_perk.add_theme_font_size_override("font_size", 13)
		_lbl_vehicle_perk.add_theme_color_override("font_color", Color(0.58, 0.94, 1.0))
		p_margin.add_child(_lbl_vehicle_perk)


func _apply_buy_button_style(sb: StyleBoxFlat, text_col: Color) -> void:
	if btn_buy_select == null:
		return
	btn_buy_select.modulate = Color(1.0, 1.0, 1.0, 1.0)
	btn_buy_select.add_theme_stylebox_override("normal", sb)
	btn_buy_select.add_theme_stylebox_override("hover", sb)
	btn_buy_select.add_theme_stylebox_override("pressed", sb)
	btn_buy_select.add_theme_stylebox_override("disabled", sb)
	btn_buy_select.add_theme_color_override("font_color", text_col)
	btn_buy_select.add_theme_color_override("font_hover_color", text_col)
	btn_buy_select.add_theme_color_override("font_pressed_color", text_col)
	btn_buy_select.add_theme_color_override("font_disabled_color", text_col)


func _refresh_xp_capsule() -> void:
	if _xp_capsule == null:
		return
	var cur_lvl: int = GameData.get_level()
	var is_max: bool = GameData.is_max_level()
	var bonus_pct: int = GameData.get_level_cash_bonus_pct()

	if is_max:
		_lbl_xp_lvl.text = Loc.t("garage_xp_max")
		_xp_bar.value = 100.0
		_xp_bar.add_theme_stylebox_override("fill", _xp_fill_max)
		_lbl_xp_bar_val.text = "%s XP" % _format_int(GameData.MAX_XP)
	else:
		var into_xp: int = GameData.get_xp_into_level()
		var need_xp: int = GameData.get_xp_for_next_level()
		_lbl_xp_lvl.text = Loc.t("garage_xp_lvl") % cur_lvl
		_xp_bar.value = GameData.get_level_progress_ratio() * 100.0
		_xp_bar.add_theme_stylebox_override("fill", _xp_fill_normal)
		_lbl_xp_bar_val.text = Loc.t("garage_xp_bar") % [_format_int(into_xp), _format_int(need_xp)]

	_lbl_xp_bonus.text = Loc.t("garage_xp_bonus") % bonus_pct
	if bonus_pct >= 25:
		_lbl_xp_bonus.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	else:
		_lbl_xp_bonus.add_theme_color_override("font_color", Color(0.32, 0.96, 0.56))


func _build_paint_buttons() -> void:
	_paint_swatch_btns.clear()
	var swatches: Array[Dictionary] = CarDatabase.get_paint_swatches()
	for i in range(swatches.size()):
		var sw: Dictionary = swatches[i]
		var col: Color = sw["color"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(58, 40)
		btn.focus_mode = Control.FOCUS_NONE
		var sb: StyleBoxFlat = _make_swatch_style(col, Color(0.92, 0.95, 1.0, 0.85), 2, 8)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		var captured_idx: int = i
		btn.pressed.connect(func(): _on_pick_paint(captured_idx))
		paint_grid.add_child(btn)
		_paint_swatch_btns.append(btn)


func _ensure_orig_livery_button() -> void:
	var finish_row: HBoxContainer = get_node_or_null("GarageUI/RightPanel/Margin/VBox/PaintSection/FinishRow") as HBoxContainer
	if finish_row == null:
		return
	var existing: Button = finish_row.get_node_or_null("BtnOrigLivery") as Button
	if existing != null:
		btn_orig_livery = existing
		return
	var b := Button.new()
	b.name = "BtnOrigLivery"
	b.text = Loc.t("garage_paint_stock_btn")
	b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	finish_row.add_child(b)
	finish_row.move_child(b, 0)
	btn_orig_livery = b


func _ensure_lang_button() -> void:
	var top_hbox: HBoxContainer = get_node_or_null("GarageUI/TopBar/Margin/HBox") as HBoxContainer
	if top_hbox == null:
		return
	var existing: Button = top_hbox.get_node_or_null("BtnLang") as Button
	if existing != null:
		btn_lang = existing
		return
	var b := Button.new()
	b.name = "BtnLang"
	b.text = Loc.t("lang_btn")
	b.custom_minimum_size = Vector2(116, 38)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	top_hbox.add_child(b)
	var upd_idx: int = btn_update.get_index()
	top_hbox.move_child(b, upd_idx)
	btn_lang = b


func _enter_world_direct() -> void:
	get_tree().change_scene_to_file(WORLD_SCENE_PATH)


func _sync_preview_idx_to_selected_car() -> void:
	_preview_idx = 0
	for i: int in range(_cars.size()):
		if str(_cars[i]["id"]) == GameData.selected_car_id:
			_preview_idx = i
			break


func _ensure_back_menu_button() -> void:
	var top_hbox: HBoxContainer = get_node_or_null("GarageUI/TopBar/Margin/HBox") as HBoxContainer
	if top_hbox == null:
		return
	var existing: Button = top_hbox.get_node_or_null("BtnBackMenu") as Button
	if existing != null:
		btn_back_menu = existing
		return
	var b := Button.new()
	b.name = "BtnBackMenu"
	b.text = Loc.t("garage_btn_menu")
	b.custom_minimum_size = Vector2(96, 38)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	var sb: StyleBoxFlat = _make_swatch_style(Color(0.14, 0.22, 0.34, 0.95), Color(0.46, 0.72, 0.96, 0.85), 2, 8)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	top_hbox.add_child(b)
	top_hbox.move_child(b, 0)
	btn_back_menu = b


func _build_title_menu_overlay() -> void:
	var garage_ui: CanvasLayer = get_node_or_null("GarageUI") as CanvasLayer
	if garage_ui == null:
		return
	_title_ui = TitleMenuUIScript.new()
	_title_ui.visible = false
	_title_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	garage_ui.add_child(_title_ui)
	# Keep ToastLabel & UpdateOverlay ABOVE TitleMenuUI so toasts and update modal stay visible!
	if lbl_toast != null:
		garage_ui.move_child(_title_ui, lbl_toast.get_index())
	elif update_overlay != null:
		garage_ui.move_child(_title_ui, update_overlay.get_index())

	_title_ui.connect("continue_requested", _on_title_continue)
	_title_ui.connect("open_garage_requested", func(): _set_title_mode(false))
	_title_ui.connect("check_update_requested", _on_check_update)
	_title_ui.connect("language_toggled", _on_toggle_language)
	_title_ui.connect("toast_requested", _show_toast)


func _set_title_mode(show_title: bool) -> void:
	_title_mode = show_title
	var show_gar: bool = not show_title
	var top_bar: Control = get_node_or_null("GarageUI/TopBar") as Control
	var right_panel: Control = get_node_or_null("GarageUI/RightPanel") as Control
	if top_bar != null:
		top_bar.visible = show_gar
	if left_panel != null:
		left_panel.visible = show_gar
	if right_panel != null:
		right_panel.visible = show_gar
	if _xp_capsule != null:
		_xp_capsule.visible = show_gar
	if btn_drive != null:
		btn_drive.visible = show_gar
	if lbl_credit != null:
		lbl_credit.visible = show_gar
	if _title_ui != null:
		_title_ui.visible = show_title
		if show_title:
			_title_ui.call("refresh_all")


func _on_title_continue() -> void:
	get_tree().change_scene_to_file(WORLD_SCENE_PATH)


func _build_vinyl_and_checkout_ui() -> void:
	var right_vbox: VBoxContainer = get_node_or_null("GarageUI/RightPanel/Margin/VBox") as VBoxContainer
	var tab_row: HBoxContainer = get_node_or_null("GarageUI/RightPanel/Margin/VBox/TabRow") as HBoxContainer
	if right_vbox == null or tab_row == null:
		return

	# 1. Insert VINYL tab button between PAINT and UPGRADES
	btn_tab_vinyl = Button.new()
	btn_tab_vinyl.name = "BtnTabVinyl"
	btn_tab_vinyl.text = Loc.t("garage_tab_vinyl")
	btn_tab_vinyl.custom_minimum_size = Vector2(0, 38)
	btn_tab_vinyl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_tab_vinyl.focus_mode = Control.FOCUS_NONE
	btn_tab_vinyl.add_theme_font_size_override("font_size", 13)
	tab_row.add_child(btn_tab_vinyl)
	tab_row.move_child(btn_tab_vinyl, 1)

	btn_tab_paint.add_theme_font_size_override("font_size", 13)
	btn_tab_upg.add_theme_font_size_override("font_size", 13)

	# 2. Build VinylSection VBoxContainer
	vinyl_section = VBoxContainer.new()
	vinyl_section.name = "VinylSection"
	vinyl_section.visible = false
	vinyl_section.add_theme_constant_override("separation", 8)
	right_vbox.add_child(vinyl_section)
	var upg_idx: int = upg_section.get_index()
	right_vbox.move_child(vinyl_section, upg_idx)

	var pat_grid := GridContainer.new()
	pat_grid.columns = 2
	pat_grid.add_theme_constant_override("h_separation", 6)
	pat_grid.add_theme_constant_override("v_separation", 6)
	vinyl_section.add_child(pat_grid)

	_btn_vinyl_patterns.clear()
	var patterns: Array[Dictionary] = CarDatabase.get_vinyl_patterns()
	for i in range(patterns.size()):
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 12)
		var captured_i: int = i
		b.pressed.connect(func(): _on_pick_vinyl_pattern(captured_i))
		pat_grid.add_child(b)
		_btn_vinyl_patterns.append(b)

	lbl_vinyl_color = Label.new()
	lbl_vinyl_color.text = Loc.t("garage_vinyl_color_lbl")
	lbl_vinyl_color.add_theme_font_size_override("font_size", 12)
	lbl_vinyl_color.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	vinyl_section.add_child(lbl_vinyl_color)

	var col_row := HBoxContainer.new()
	col_row.add_theme_constant_override("separation", 6)
	vinyl_section.add_child(col_row)

	_btn_vinyl_colors.clear()
	var vcols: Array[Dictionary] = CarDatabase.get_vinyl_colors()
	for i in range(vcols.size()):
		var vc: Dictionary = vcols[i]
		var btn_c := Button.new()
		btn_c.custom_minimum_size = Vector2(36, 34)
		btn_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_c.focus_mode = Control.FOCUS_NONE
		var sb_c: StyleBoxFlat = _make_swatch_style(vc["color"], Color(0.92, 0.95, 1.0, 0.85), 2, 7)
		btn_c.add_theme_stylebox_override("normal", sb_c)
		btn_c.add_theme_stylebox_override("hover", sb_c)
		btn_c.add_theme_stylebox_override("pressed", sb_c)
		var cap_c: int = i
		btn_c.pressed.connect(func(): _on_pick_vinyl_color(cap_c))
		col_row.add_child(btn_c)
		_btn_vinyl_colors.append(btn_c)

	lbl_vinyl_status = Label.new()
	lbl_vinyl_status.text = Loc.t("garage_vinyl_status_none")
	lbl_vinyl_status.add_theme_font_size_override("font_size", 13)
	lbl_vinyl_status.add_theme_color_override("font_color", Color(0.96, 0.84, 0.36))
	vinyl_section.add_child(lbl_vinyl_status)

	# 3. Build Shared Paid Cosmetic Checkout Bar (Reset Preview + Buy & Apply)
	cosmetic_checkout_row = HBoxContainer.new()
	cosmetic_checkout_row.name = "CosmeticCheckoutRow"
	cosmetic_checkout_row.add_theme_constant_override("separation", 8)
	right_vbox.add_child(cosmetic_checkout_row)

	btn_cosmetic_reset = Button.new()
	btn_cosmetic_reset.text = Loc.t("garage_btn_reset_preview")
	btn_cosmetic_reset.custom_minimum_size = Vector2(78, 40)
	btn_cosmetic_reset.focus_mode = Control.FOCUS_NONE
	btn_cosmetic_reset.add_theme_font_size_override("font_size", 13)
	btn_cosmetic_reset.pressed.connect(_on_reset_cosmetic_preview)
	cosmetic_checkout_row.add_child(btn_cosmetic_reset)

	btn_cosmetic_buy = Button.new()
	btn_cosmetic_buy.text = Loc.t("garage_btn_installed")
	btn_cosmetic_buy.custom_minimum_size = Vector2(0, 40)
	btn_cosmetic_buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_cosmetic_buy.focus_mode = Control.FOCUS_NONE
	btn_cosmetic_buy.add_theme_font_size_override("font_size", 14)
	btn_cosmetic_buy.pressed.connect(_on_buy_cosmetics)
	cosmetic_checkout_row.add_child(btn_cosmetic_buy)


func _connect_ui() -> void:
	btn_prev_car.pressed.connect(func(): _cycle_preview(-1))
	btn_next_car.pressed.connect(func(): _cycle_preview(1))
	btn_buy_select.pressed.connect(_on_buy_or_select)
	btn_tab_paint.pressed.connect(func(): _select_tab(0))
	if btn_tab_vinyl != null:
		btn_tab_vinyl.pressed.connect(func(): _select_tab(1))
	btn_tab_upg.pressed.connect(func(): _select_tab(2))

	if btn_orig_livery != null:
		btn_orig_livery.pressed.connect(_on_restore_livery)
	if btn_lang != null:
		btn_lang.pressed.connect(_on_toggle_language)
	btn_fin_gloss.pressed.connect(func(): _on_pick_finish(0))
	btn_fin_metal.pressed.connect(func(): _on_pick_finish(1))
	btn_fin_matte.pressed.connect(func(): _on_pick_finish(2))

	btn_upg_eng.pressed.connect(func(): _on_buy_upgrade("engine_lvl", "upg_short_engine"))
	btn_upg_tire.pressed.connect(func(): _on_buy_upgrade("tire_lvl", "upg_short_tire"))
	btn_upg_brake.pressed.connect(func(): _on_buy_upgrade("brake_lvl", "upg_short_brake"))
	btn_upg_weight.pressed.connect(func(): _on_buy_upgrade("weight_lvl", "upg_short_weight"))

	btn_drive.pressed.connect(_on_drive_now)
	btn_update.pressed.connect(_on_check_update)
	btn_upd_action.pressed.connect(_on_update_action_pressed)
	btn_upd_close.pressed.connect(func(): update_overlay.visible = false)

	GameData.language_changed.connect(_on_language_changed)
	if btn_back_menu != null:
		btn_back_menu.pressed.connect(func(): _set_title_mode(true))
	GameData.data_changed.connect(_on_game_data_changed)
	GameData.slot_changed.connect(_on_slot_changed)
	GameData.profile_changed.connect(_on_profile_changed)
	UpdateManager.check_completed.connect(_on_update_check_completed)
	UpdateManager.download_progress.connect(_on_update_download_progress)
	UpdateManager.download_finished.connect(_on_update_download_finished)


func _apply_static_texts() -> void:
	lbl_title.text = Loc.t("garage_title")
	if btn_back_menu != null:
		btn_back_menu.text = Loc.t("garage_btn_menu")
	if btn_lang != null:
		btn_lang.text = Loc.t("lang_btn")
	if not btn_update.disabled:
		btn_update.text = Loc.t("upd_btn_check")
	lbl_stat_pwr.text = Loc.t("garage_stat_power")
	lbl_stat_spd.text = Loc.t("garage_stat_speed")
	lbl_stat_grp.text = Loc.t("garage_stat_grip")
	lbl_stat_brk.text = Loc.t("garage_stat_brake")
	btn_tab_paint.text = Loc.t("garage_tab_paint_short")
	if btn_tab_vinyl != null:
		btn_tab_vinyl.text = Loc.t("garage_tab_vinyl")
	btn_tab_upg.text = Loc.t("garage_tab_upg_short")
	if btn_orig_livery != null:
		btn_orig_livery.text = Loc.t("garage_paint_stock_btn")
	if lbl_vinyl_color != null:
		lbl_vinyl_color.text = Loc.t("garage_vinyl_color_lbl")
	if btn_cosmetic_reset != null:
		btn_cosmetic_reset.text = Loc.t("garage_btn_reset_preview")
	btn_drive.text = Loc.t("garage_btn_drive")
	btn_upd_close.text = Loc.t("upd_btn_close")
	lbl_credit.text = Loc.t("garage_credit") % [
		GameConfig.app_version,
		GameConfig.CREATOR_NAME
	]


func _on_toggle_language() -> void:
	GameData.toggle_language()
	_show_toast(Loc.t("lang_toast"))


func _on_language_changed(_new_lang: String) -> void:
	if not is_inside_tree():
		return
	_cars = CarDatabase.get_all_cars()
	_apply_static_texts()
	_refresh_garage_view()
	if _title_ui != null:
		_title_ui.call("refresh_all")


func _on_game_data_changed() -> void:
	if not is_inside_tree():
		return
	_refresh_xp_capsule()
	if lbl_cash != null:
		lbl_cash.text = "RM %s" % _format_int(GameData.cash)
	if _title_ui != null:
		_title_ui.call("refresh_all")


func _on_slot_changed(_slot_idx: int) -> void:
	if not is_inside_tree() or _auto_entering_world:
		return
	_cars = CarDatabase.get_all_cars()
	_sync_preview_idx_to_selected_car()
	_load_draft_from_saved(_current_car_id())
	_apply_static_texts()
	_refresh_garage_view()
	if _title_ui != null:
		_title_ui.call("refresh_all")


func _on_profile_changed() -> void:
	if not is_inside_tree():
		return
	if _title_ui != null:
		_title_ui.call("refresh_all")


func _current_car_id() -> String:
	return str(_cars[_preview_idx]["id"])


func _load_draft_from_saved(car_id: String) -> void:
	var c: Dictionary = GameData.get_car_custom(car_id)
	_draft_car_id = car_id
	_draft_paint = int(c.get("paint_idx", -1))
	_draft_finish = int(c.get("finish_idx", 1))
	_draft_vinyl = int(c.get("vinyl_idx", 0))
	_draft_vcol = int(c.get("vinyl_color_idx", 0))


func _has_unsaved_cosmetic_changes(car_id: String) -> bool:
	var c: Dictionary = GameData.get_car_custom(car_id)
	var cur_p: int = int(c.get("paint_idx", -1))
	var cur_f: int = int(c.get("finish_idx", 1))
	var cur_v: int = int(c.get("vinyl_idx", 0))
	var cur_vc: int = int(c.get("vinyl_color_idx", 0))
	if _draft_paint != cur_p:
		return true
	if _draft_paint >= 0 and _draft_finish != cur_f:
		return true
	if _draft_vinyl != cur_v:
		return true
	if _draft_vinyl > 0 and _draft_vcol != cur_vc:
		return true
	return false


func _get_pending_cosmetic_cost(car_id: String) -> int:
	var c: Dictionary = GameData.get_car_custom(car_id)
	return CarDatabase.compute_cosmetic_change_cost(
		int(c.get("paint_idx", -1)),
		int(c.get("finish_idx", 1)),
		int(c.get("vinyl_idx", 0)),
		int(c.get("vinyl_color_idx", 0)),
		_draft_paint,
		_draft_finish,
		_draft_vinyl,
		_draft_vcol
	)


func _cycle_preview(step: int) -> void:
	_preview_idx = posmod(_preview_idx + step, _cars.size())
	_load_draft_from_saved(_current_car_id())
	_refresh_garage_view()


func _select_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 2)
	paint_section.visible = (_active_tab == 0)
	if vinyl_section != null:
		vinyl_section.visible = (_active_tab == 1)
	upg_section.visible = (_active_tab == 2)
	if cosmetic_checkout_row != null:
		cosmetic_checkout_row.visible = (_active_tab == 0 or _active_tab == 1)
	btn_tab_paint.modulate = Color(0.98, 0.56, 0.16) if _active_tab == 0 else Color(0.75, 0.80, 0.88)
	if btn_tab_vinyl != null:
		btn_tab_vinyl.modulate = Color(0.98, 0.56, 0.16) if _active_tab == 1 else Color(0.75, 0.80, 0.88)
	btn_tab_upg.modulate = Color(0.98, 0.56, 0.16) if _active_tab == 2 else Color(0.75, 0.80, 0.88)


func _refresh_garage_view() -> void:
	var car_id: String = _current_car_id()
	if _draft_car_id != car_id:
		_load_draft_from_saved(car_id)

	var info: Dictionary = _cars[_preview_idx]
	var custom: Dictionary = GameData.get_car_custom(car_id)
	var owned: bool = GameData.is_car_owned(car_id)
	var selected: bool = (GameData.selected_car_id == car_id)
	var req_lvl: int = CarDatabase.get_car_required_level(car_id)
	var lvl_ok: bool = GameData.get_level() >= req_lvl

	lbl_cash.text = "RM %s" % _format_int(GameData.cash)
	_refresh_xp_capsule()
	lbl_car_name.text = str(info["name"])
	lbl_car_tagline.text = str(info["tagline"])

	var bars: Dictionary = CarDatabase.compute_stat_bars(car_id, custom)
	bar_power.value = float(bars["power"])
	bar_speed.value = float(bars["speed"])
	bar_grip.value = float(bars["grip"])
	bar_brake.value = float(bars["brake"])

	# Patch 6.42c: Large Solid BUY / LOCKED / SELECT / EQUIPPED Button
	if selected:
		btn_buy_select.text = Loc.t("garage_btn_equipped")
		btn_buy_select.disabled = true
		_apply_buy_button_style(_buy_style_grey, Color(0.86, 0.90, 0.96))
	elif owned:
		btn_buy_select.text = Loc.t("garage_btn_select")
		btn_buy_select.disabled = false
		_apply_buy_button_style(_buy_style_blue, Color(0.98, 0.99, 1.0))
	else:
		var price: int = int(info["price"])
		btn_buy_select.disabled = false
		if not lvl_ok:
			btn_buy_select.text = Loc.t("garage_btn_buy_locked_lvl") % [req_lvl, _format_int(price)]
			_apply_buy_button_style(_buy_style_red, Color(1.0, 0.90, 0.88))
		elif GameData.cash >= price:
			var raw_buy_ok: String = Loc.t("garage_btn_buy") % price
			btn_buy_select.text = raw_buy_ok.replace("RM %d" % price, "RM %s" % _format_int(price))
			_apply_buy_button_style(_buy_style_green, Color(0.98, 1.0, 0.98))
		else:
			var raw_buy_no: String = Loc.t("garage_btn_buy") % price
			btn_buy_select.text = raw_buy_no.replace("RM %d" % price, "RM %s" % _format_int(price))
			_apply_buy_button_style(_buy_style_red, Color(1.0, 0.92, 0.90))

	lbl_progress_info.text = Loc.t("garage_progress") % [
		GameData.missions_completed,
		GameData.collected_crates.size()
	]

	# Vehicle Perk Badge (Gold for race/sport perks, Cyan for starter/cargo perks)
	if _perk_badge_panel != null and _lbl_vehicle_perk != null:
		var perk: Dictionary = CarDatabase.get_car_perk_info(car_id)
		var is_gold: bool = (str(perk.get("accent", "cyan")) == "gold")
		_perk_badge_panel.add_theme_stylebox_override("panel", _perk_style_gold if is_gold else _perk_style_cyan)
		_lbl_vehicle_perk.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44) if is_gold else Color(0.58, 0.94, 1.0))
		_lbl_vehicle_perk.text = Loc.t("garage_perk_prefix") % str(perk.get("label", ""))

	# Paint & Finish Preview Labels & Button Highlights
	var swatches: Array[Dictionary] = CarDatabase.get_paint_swatches()
	var finishes: Array[Dictionary] = CarDatabase.get_paint_finishes()
	var vinyls: Array[Dictionary] = CarDatabase.get_vinyl_patterns()
	var vcols: Array[Dictionary] = CarDatabase.get_vinyl_colors()

	var use_orig: bool = (_draft_paint < 0)
	var p_idx: int = 0 if use_orig else posmod(_draft_paint, swatches.size())
	var f_idx: int = posmod(_draft_finish, finishes.size())
	var v_idx: int = clampi(_draft_vinyl, 0, vinyls.size() - 1)
	var vc_idx: int = posmod(_draft_vcol, vcols.size())
	var has_diff: bool = _has_unsaved_cosmetic_changes(car_id)

	var prev_suffix: String = (" " + Loc.t("garage_preview_tag")) if has_diff else ""
	if use_orig:
		lbl_paint_name.text = Loc.t("garage_paint_orig") + prev_suffix
	else:
		lbl_paint_name.text = (Loc.t("garage_paint_price_tag") % [
			str(swatches[p_idx]["name"]),
			str(finishes[f_idx]["name"]),
			int(swatches[p_idx]["price"])
		]) + prev_suffix

	for i in range(mini(_paint_swatch_btns.size(), swatches.size())):
		var is_sel_p: bool = (not use_orig and i == p_idx)
		var b_p: Button = _paint_swatch_btns[i]
		var bd_c: Color = Color(1.0, 0.84, 0.22, 1.0) if is_sel_p else Color(0.85, 0.90, 0.98, 0.65)
		var sb_p: StyleBoxFlat = _make_swatch_style(swatches[i]["color"], bd_c, 3 if is_sel_p else 1, 8)
		b_p.add_theme_stylebox_override("normal", sb_p)
		b_p.add_theme_stylebox_override("hover", sb_p)
		b_p.add_theme_stylebox_override("pressed", sb_p)

	if btn_orig_livery != null:
		btn_orig_livery.modulate = Color(0.98, 0.56, 0.16) if use_orig else Color(0.75, 0.80, 0.88)
	btn_fin_gloss.text = "GLOSS\nRM 500"
	btn_fin_metal.text = "METAL\nRM 1.5k"
	btn_fin_matte.text = "MATTE\nRM 2.5k"
	btn_fin_gloss.add_theme_font_size_override("font_size", 11)
	btn_fin_metal.add_theme_font_size_override("font_size", 11)
	btn_fin_matte.add_theme_font_size_override("font_size", 11)
	btn_fin_gloss.modulate = Color(0.98, 0.56, 0.16) if (not use_orig and f_idx == 0) else Color(0.75, 0.80, 0.88)
	btn_fin_metal.modulate = Color(0.98, 0.56, 0.16) if (not use_orig and f_idx == 1) else Color(0.75, 0.80, 0.88)
	btn_fin_matte.modulate = Color(0.98, 0.56, 0.16) if (not use_orig and f_idx == 2) else Color(0.75, 0.80, 0.88)

	# Vinyl Pattern & Color Buttons
	for i in range(mini(_btn_vinyl_patterns.size(), vinyls.size())):
		var vp: Dictionary = vinyls[i]
		var bp: Button = _btn_vinyl_patterns[i]
		var vp_price: int = int(vp["price"])
		if vp_price <= 0:
			bp.text = str(vp["name"])
		else:
			bp.text = "%s\nRM %d" % [str(vp["name"]), vp_price]
		bp.modulate = Color(0.98, 0.58, 0.16) if i == v_idx else Color(0.78, 0.84, 0.92)

	for i in range(mini(_btn_vinyl_colors.size(), vcols.size())):
		var is_sel_vc: bool = (v_idx > 0 and i == vc_idx)
		var b_vc: Button = _btn_vinyl_colors[i]
		var bd_vc: Color = Color(1.0, 0.84, 0.22, 1.0) if is_sel_vc else Color(0.85, 0.90, 0.98, 0.55)
		var sb_vc: StyleBoxFlat = _make_swatch_style(vcols[i]["color"], bd_vc, 3 if is_sel_vc else 1, 7)
		b_vc.add_theme_stylebox_override("normal", sb_vc)
		b_vc.add_theme_stylebox_override("hover", sb_vc)
		b_vc.add_theme_stylebox_override("pressed", sb_vc)
		b_vc.modulate.a = 1.0 if v_idx > 0 else 0.40

	if lbl_vinyl_status != null:
		if v_idx == 0:
			lbl_vinyl_status.text = Loc.t("garage_vinyl_status_none") + prev_suffix
		else:
			lbl_vinyl_status.text = (Loc.t("garage_vinyl_status") % [
				str(vinyls[v_idx]["name"]),
				str(vcols[vc_idx]["name"])
			]) + prev_suffix

	# Cosmetic Checkout Bar (Buy & Apply / Free / Installed)
	if btn_cosmetic_reset != null and btn_cosmetic_buy != null:
		btn_cosmetic_reset.disabled = not has_diff
		if not owned:
			btn_cosmetic_buy.text = Loc.t("toast_buy_first")
			btn_cosmetic_buy.disabled = true
			btn_cosmetic_buy.modulate = Color(0.72, 0.76, 0.84)
		elif not has_diff:
			btn_cosmetic_buy.text = Loc.t("garage_btn_installed")
			btn_cosmetic_buy.disabled = true
			btn_cosmetic_buy.modulate = Color(0.76, 0.84, 0.92)
		else:
			var bill: int = _get_pending_cosmetic_cost(car_id)
			btn_cosmetic_buy.disabled = false
			if bill <= 0:
				btn_cosmetic_buy.text = Loc.t("garage_btn_apply_free")
				btn_cosmetic_buy.modulate = Color(0.32, 0.88, 1.0)
			else:
				btn_cosmetic_buy.text = Loc.t("garage_btn_buy_apply") % bill
				if GameData.cash >= bill:
					btn_cosmetic_buy.modulate = Color(0.28, 0.98, 0.54)
				else:
					btn_cosmetic_buy.modulate = Color(1.0, 0.52, 0.44)

	# Upgrade Buttons (with Stage 3/4 Level Lock Status & Model A Car-Scaled Pricing)
	_update_upgrade_btn(btn_upg_eng, Loc.t("upg_engine"), int(custom.get("engine_lvl", 0)), owned, car_id)
	_update_upgrade_btn(btn_upg_tire, Loc.t("upg_tire"), int(custom.get("tire_lvl", 0)), owned, car_id)
	_update_upgrade_btn(btn_upg_brake, Loc.t("upg_brake"), int(custom.get("brake_lvl", 0)), owned, car_id)
	_update_upgrade_btn(btn_upg_weight, Loc.t("upg_weight"), int(custom.get("weight_lvl", 0)), owned, car_id)

	# Dynamically frame showroom camera & turntable ring
	var cam_dist: float = float(info.get("showroom_cam_dist", 6.8))
	_target_cam_scale = clampf(cam_dist / 6.8, 0.95, 1.68)
	var t_len: float = float(info.get("target_length", 4.4))
	_target_ring_scale = clampf(maxf(t_len * 0.58, 3.25) / 3.25, 1.0, 1.48)

	# Only respawn 3D mesh when car_id changes; otherwise update shader/paint instantly!
	if _showcase_car_id != car_id or _showcase_model == null or not is_instance_valid(_showcase_model):
		_spawn_showcase_car(car_id)

	_apply_preview_cosmetics(
		use_orig,
		swatches[p_idx]["color"],
		float(finishes[f_idx]["metallic"]),
		float(finishes[f_idx]["roughness"]),
		v_idx,
		vcols[vc_idx]["color"]
	)


func _update_upgrade_btn(btn: Button, title: String, lvl: int, owned: bool, car_id: String) -> void:
	if lvl >= CarDatabase.MAX_UPGRADE_STAGE:
		btn.text = Loc.t("upg_btn_max") % title
		btn.disabled = true
		btn.modulate = Color(0.78, 0.86, 0.94)
		return
	var next_stage: int = lvl + 1
	var req_lvl: int = CarDatabase.get_upgrade_required_level(next_stage)
	if not GameData.is_upgrade_stage_unlocked(next_stage):
		btn.text = Loc.t("upg_btn_locked_lvl") % [title, lvl, next_stage, req_lvl]
		btn.disabled = not owned
		btn.modulate = Color(1.0, 0.62, 0.56)
		return
	var cost: int = CarDatabase.get_upgrade_cost(lvl, car_id)
	var raw_txt: String = Loc.t("upg_btn_step") % [title, lvl, next_stage, cost]
	btn.text = raw_txt.replace("RM %d" % cost, "RM %s" % _format_int(cost))
	btn.disabled = (not owned) or (GameData.cash < cost)
	btn.modulate = Color(1.0, 1.0, 1.0)


func _on_buy_or_select() -> void:
	var car_id: String = _current_car_id()
	if GameData.is_car_owned(car_id):
		GameData.select_car(car_id)
		_show_toast(Loc.t("toast_car_switched"))
	else:
		var info: Dictionary = CarDatabase.get_car_by_id(car_id)
		var check: Dictionary = GameData.can_buy_car(car_id)
		var reason: String = str(check.get("reason", ""))
		if reason == "level":
			var req_lvl: int = int(check.get("req_level", 1))
			_show_toast(Loc.t("toast_need_level_car") % [req_lvl, str(info["name"])])
		elif GameData.buy_car(car_id):
			_load_draft_from_saved(car_id)
			_show_toast(Loc.t("toast_car_bought") % str(info["name"]))
		else:
			var kur: int = maxi(int(info["price"]) - GameData.cash, 1)
			_show_toast(Loc.t("toast_need_cash") % kur)
	_refresh_garage_view()


func _on_restore_livery() -> void:
	_draft_paint = -1
	_refresh_garage_view()


func _on_pick_paint(paint_idx: int) -> void:
	_draft_paint = paint_idx
	_refresh_garage_view()


func _on_pick_finish(finish_idx: int) -> void:
	if _draft_paint < 0:
		_draft_paint = 0
	_draft_finish = finish_idx
	_refresh_garage_view()


func _on_pick_vinyl_pattern(vinyl_idx: int) -> void:
	_draft_vinyl = vinyl_idx
	_refresh_garage_view()


func _on_pick_vinyl_color(color_idx: int) -> void:
	if _draft_vinyl <= 0:
		_draft_vinyl = 1
	_draft_vcol = color_idx
	_refresh_garage_view()


func _on_reset_cosmetic_preview() -> void:
	_load_draft_from_saved(_current_car_id())
	_show_toast(Loc.t("toast_preview_reset"))
	_refresh_garage_view()


func _on_buy_cosmetics() -> void:
	var car_id: String = _current_car_id()
	if not GameData.is_car_owned(car_id):
		_show_toast(Loc.t("toast_buy_first"))
		return
	var res: Dictionary = GameData.purchase_car_cosmetics(
		car_id,
		_draft_paint,
		_draft_finish,
		_draft_vinyl,
		_draft_vcol
	)
	if bool(res.get("ok", false)):
		var paid: int = int(res.get("cost", 0))
		_load_draft_from_saved(car_id)
		if paid > 0:
			_show_toast(Loc.t("toast_cosmetic_bought") % paid)
		else:
			_show_toast(Loc.t("toast_cosmetic_free"))
	else:
		var short_rm: int = int(res.get("short", 1))
		_show_toast(Loc.t("toast_cosmetic_short") % short_rm)
	_refresh_garage_view()


func _on_buy_upgrade(stat_key: String, label_key: String) -> void:
	var car_id: String = _current_car_id()
	if not GameData.is_car_owned(car_id):
		_show_toast(Loc.t("toast_buy_first"))
		return
	var c: Dictionary = GameData.get_car_custom(car_id)
	var cur_lvl: int = int(c.get(stat_key, 0))
	if cur_lvl < CarDatabase.MAX_UPGRADE_STAGE:
		var next_stage: int = cur_lvl + 1
		if not GameData.is_upgrade_stage_unlocked(next_stage):
			var req_lvl: int = CarDatabase.get_upgrade_required_level(next_stage)
			_show_toast(Loc.t("toast_upg_need_lvl") % [req_lvl, next_stage])
			return
	if GameData.buy_upgrade(car_id, stat_key):
		_show_toast(Loc.t("toast_upg_ok") % Loc.t(label_key))
	else:
		_show_toast(Loc.t("toast_upg_fail"))
	_refresh_garage_view()


func _on_drive_now() -> void:
	var car_id: String = _current_car_id()
	if GameData.is_car_owned(car_id):
		GameData.select_car(car_id)
	get_tree().change_scene_to_file(WORLD_SCENE_PATH)


# --- 3D Showcase Model Loader & Live Paint/Vinyl Preview ---
func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out_list)


func _get_rel_xf(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _mesh_tag_str(mi: MeshInstance3D, root: Node3D) -> String:
	var tags: String = mi.name.to_lower()
	var cur: Node = mi.get_parent()
	while cur != null and cur != root:
		tags += " " + cur.name.to_lower()
		cur = cur.get_parent()
	if mi.mesh != null and mi.mesh.get_surface_count() > 0:
		var m: Material = mi.get_active_material(0)
		if m != null and m.resource_name != "":
			tags += " " + m.resource_name.to_lower()
	return tags


func _spawn_showcase_car(car_id: String) -> void:
	if _showcase_model != null and is_instance_valid(_showcase_model):
		_showcase_model.queue_free()
	_showcase_model = null
	_showcase_car_id = car_id
	_body_meshes.clear()

	var car_info: Dictionary = CarDatabase.get_car_by_id(car_id)
	var custom_yaw: float = float(car_info.get("model_yaw_deg", 0.0))
	var custom_tlen: float = float(car_info.get("target_length", 4.35))
	var custom_twid: float = float(car_info.get("target_width", 1.95))
	var mpath: String = CarDatabase.resolve_vehicle_model_path(car_id)
	if mpath != "" and ResourceLoader.exists(mpath):
		var packed: Resource = ResourceLoader.load(mpath)
		if packed is PackedScene:
			var inst: Node3D = (packed as PackedScene).instantiate() as Node3D
			if inst != null:
				_showcase_model = inst
				turntable.add_child(inst)
				if absf(custom_yaw) > 0.1:
					inst.rotation.y = deg_to_rad(custom_yaw)

				var meshes: Array[MeshInstance3D] = []
				_collect_meshes(inst, meshes)
				var has_b: bool = false
				var merged := AABB()
				var steps: Array[float] = [0.0, 1.0]
				for mi: MeshInstance3D in meshes:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if mi.mesh == null:
						continue
					var lb: AABB = mi.get_aabb()
					if lb.size.length_squared() < 0.0001:
						continue
					var xf: Transform3D = _get_rel_xf(mi, turntable)
					for cx: float in steps:
						for cy: float in steps:
							for cz: float in steps:
								var c: Vector3 = lb.position + Vector3(lb.size.x * cx, lb.size.y * cy, lb.size.z * cz)
								var p: Vector3 = xf * c
								if not has_b:
									merged = AABB(p, Vector3.ZERO)
									has_b = true
								else:
									merged = merged.expand(p)

				var rsize: Vector3 = merged.size
				var sc: float = 1.0
				if rsize.z > 0.001 and rsize.x > 0.001:
					sc = clampf(minf(custom_tlen / rsize.z, custom_twid / rsize.x), 0.004, 150.0)
				inst.scale = Vector3(sc, sc, sc)
				var cx_off: float = (merged.position.x + rsize.x * 0.5) * sc
				var cz_off: float = (merged.position.z + rsize.z * 0.5) * sc
				var by_off: float = merged.position.y * sc
				inst.position = Vector3(-cx_off, -by_off, -cz_off)
				_showcase_dims = Vector3(rsize.x * sc, rsize.y * sc, rsize.z * sc)

				var paint_tagged: Array[MeshInstance3D] = []
				for mi: MeshInstance3D in meshes:
					var tags: String = _mesh_tag_str(mi, inst)
					if "paint" in tags or "carpaint" in tags or "carskin" in tags or "color.004" in tags or "material.002" in tags:
						if not ("glass" in tags or "window" in tags or "tire" in tags or "tyre" in tags or "wheel" in tags or "rim" in tags or "carpaint_black" in tags or "regpaintblack" in tags):
							paint_tagged.append(mi)
				if paint_tagged.size() > 0:
					_body_meshes.append_array(paint_tagged)
				else:
					for mi: MeshInstance3D in meshes:
						var tags: String = _mesh_tag_str(mi, inst)
						if not ("glass" in tags or "window" in tags or "tyre" in tags or "tire" in tags or "wheel" in tags or "rotor" in tags or "interior" in tags or "light" in tags or "lamp" in tags or "chrome" in tags or "offroad" in tags or "regpaintblack" in tags):
							_body_meshes.append(mi)
				return

	# Clean procedural fallback preview vehicle
	var root := Node3D.new()
	_showcase_model = root
	_showcase_dims = Vector3(1.88, 1.32, 4.05)
	turntable.add_child(root)

	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.88, 0.62, 4.05)
	body.mesh = bmesh
	body.position = Vector3(0.0, 0.58, 0.0)
	root.add_child(body)
	_body_meshes.append(body)

	var cab := MeshInstance3D.new()
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(1.56, 0.48, 2.0)
	cab.mesh = cmesh
	cab.position = Vector3(0.0, 1.08, 0.12)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.08, 0.11, 0.18)
	gmat.roughness = 0.2
	cab.material_override = gmat
	root.add_child(cab)


func _apply_preview_cosmetics(use_orig: bool, col: Color, metallic: float, roughness: float, vinyl_idx: int, vinyl_col: Color) -> void:
	CarDatabase.apply_paint_and_vinyl_to_meshes(
		_body_meshes,
		turntable,
		_showcase_dims,
		use_orig,
		col,
		metallic,
		roughness,
		vinyl_idx,
		vinyl_col
	)


# --- 360-Degree Touch & Mouse Orbit Camera ---
func _unhandled_input(event: InputEvent) -> void:
	if _auto_entering_world or update_overlay.visible:
		return
	if _title_ui != null and bool(_title_ui.call("is_modal_open")):
		if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
			_title_ui.call("close_modal")
		return
	if event is InputEventScreenTouch:
		var ev: InputEventScreenTouch = event as InputEventScreenTouch
		_is_dragging = ev.pressed
		_last_drag_pos = ev.position
		if ev.pressed:
			_idle_spin_delay = 3.0
	elif event is InputEventScreenDrag and _is_dragging:
		var ev: InputEventScreenDrag = event as InputEventScreenDrag
		_orbit_yaw -= ev.relative.x * 0.0085
		_orbit_pitch = clampf(_orbit_pitch - ev.relative.y * 0.005, -0.58, -0.08)
		_idle_spin_delay = 3.0
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_dragging = mb.pressed
			_last_drag_pos = mb.position
			if mb.pressed:
				_idle_spin_delay = 3.0
	elif event is InputEventMouseMotion and _is_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_orbit_yaw -= mm.relative.x * 0.0085
		_orbit_pitch = clampf(_orbit_pitch - mm.relative.y * 0.005, -0.58, -0.08)
		_idle_spin_delay = 3.0


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			lbl_toast.visible = false

	if _idle_spin_delay > 0.0:
		_idle_spin_delay -= delta
	elif not _is_dragging:
		_orbit_yaw += delta * 0.28

	cam_pivot.rotation = Vector3(_orbit_pitch, _orbit_yaw, 0.0)

	if garage_cam != null:
		var target_cam_pos: Vector3 = _base_cam_pos * _target_cam_scale
		garage_cam.position = garage_cam.position.lerp(target_cam_pos, clampf(delta * 6.0, 0.0, 1.0))

	if _turntable_ring != null and _turntable_glow != null:
		var cur_s: float = lerpf(_turntable_ring.scale.x, _target_ring_scale, clampf(delta * 6.0, 0.0, 1.0))
		_turntable_ring.scale = Vector3(cur_s, 1.0, cur_s)
		_turntable_glow.scale = Vector3(cur_s, 1.0, cur_s)


func _show_toast(msg: String) -> void:
	lbl_toast.text = msg
	lbl_toast.visible = true
	_toast_timer = 2.0


# --- In-Garage Update Checker Hooks ---
func _on_check_update() -> void:
	btn_update.disabled = true
	btn_update.text = Loc.t("upd_btn_checking")
	if _title_ui != null:
		_title_ui.call("set_update_checking", true)
	UpdateManager.check_for_updates()


func _on_update_check_completed(status: String, info: Dictionary) -> void:
	if not is_inside_tree():
		return
	btn_update.disabled = false
	btn_update.text = Loc.t("upd_btn_check")
	if _title_ui != null:
		_title_ui.call("set_update_checking", false)

	if status == "up_to_date":
		_show_toast(Loc.t("toast_up_to_date"))
		return
	if status == "error":
		_show_toast(str(info.get("error", Loc.t("toast_upd_fail"))))
		return

	upd_progress.visible = false
	upd_progress.value = 0.0
	btn_upd_action.disabled = false
	var notes: String = str(info.get("releaseNotes", Loc.t("upd_notes_default")))

	if status == "pck_available":
		var psize_mb: float = float(info.get("pckSize", 0)) / 1048576.0
		lbl_upd_title.text = Loc.t("upd_title_pck") % str(info.get("latestVersion", ""))
		lbl_upd_notes.text = notes
		lbl_upd_status.text = Loc.t("upd_size_pck") % maxf(psize_mb, 0.01)
		btn_upd_action.text = Loc.t("upd_btn_dl_pck")
		_pending_update_mode = "pck"
		update_overlay.visible = true
	elif status == "apk_available":
		var asize_mb: float = float(info.get("size", 0)) / 1048576.0
		lbl_upd_title.text = Loc.t("upd_title_apk") % str(info.get("apkVersionName", ""))
		lbl_upd_notes.text = notes
		lbl_upd_status.text = Loc.t("upd_size_apk") % maxf(asize_mb, 0.1)
		btn_upd_action.text = Loc.t("upd_btn_dl_apk")
		_pending_update_mode = "apk"
		update_overlay.visible = true
	elif status == "windows_available":
		var is_ms: bool = (GameData.get_language() == "ms")
		var wsize_mb: float = float(info.get("windowsSize", 0)) / 1048576.0
		var wver: String = str(info.get("windowsVersion", ""))
		var wnotes: String = str(info.get("windowsReleaseNotes", notes))
		lbl_upd_title.text = ("Kemas Kini Windows win-v%s" if is_ms else "Windows Update win-v%s") % wver
		lbl_upd_notes.text = wnotes
		lbl_upd_status.text = ("Saiz fail (.exe): %.1f MB" if is_ms else "File size (.exe): %.1f MB") % maxf(wsize_mb, 0.1)
		btn_upd_action.text = "MUAT TURUN .EXE" if is_ms else "DOWNLOAD .EXE"
		_pending_update_mode = "windows"
		update_overlay.visible = true


func _on_update_action_pressed() -> void:
	if _pending_update_mode == "pck":
		btn_upd_action.disabled = true
		upd_progress.visible = true
		UpdateManager.start_pck_download()
	elif _pending_update_mode == "apk":
		UpdateManager.start_apk_download()
	elif _pending_update_mode == "windows":
		UpdateManager.start_windows_download()
	elif _pending_update_mode == "reload":
		UpdateManager.apply_downloaded_patch_and_reload()


func _on_update_download_progress(percent: float, downloaded_bytes: int, total_bytes: int) -> void:
	if not is_inside_tree():
		return
	upd_progress.visible = true
	upd_progress.value = percent
	var got_mb: float = float(downloaded_bytes) / 1048576.0
	if total_bytes > 0:
		lbl_upd_status.text = Loc.t("upd_dl_progress") % [got_mb, float(total_bytes) / 1048576.0, int(percent)]
	else:
		lbl_upd_status.text = Loc.t("upd_dl_progress_unk") % got_mb


func _on_update_download_finished(success: bool, mode: String, message: String) -> void:
	if not is_inside_tree():
		return
	lbl_upd_status.text = message
	btn_upd_action.disabled = false
	if success and mode == "pck":
		_pending_update_mode = "reload"
		btn_upd_action.text = Loc.t("upd_btn_apply")
