extends Node3D
class_name GarageController

const WORLD_SCENE_PATH := "res://scenes/main/World.tscn"

var _cars: Array[Dictionary] = []
var _preview_idx: int = 0
var _active_tab: int = 0 # 0 = Paint/Finish, 1 = Upgrades
var _orbit_yaw: float = 0.55
var _orbit_pitch: float = -0.22
var _is_dragging: bool = false
var _last_drag_pos: Vector2 = Vector2.ZERO
var _idle_spin_delay: float = 0.0
var _toast_timer: float = 0.0
var _pending_update_mode: String = ""

var _showcase_model: Node3D
var _body_meshes: Array[MeshInstance3D] = []

@onready var turntable: Node3D = $Turntable
@onready var cam_pivot: Node3D = $CameraPivot
@onready var garage_cam: Camera3D = $CameraPivot/Camera3D

@onready var lbl_cash: Label = $GarageUI/TopBar/Margin/HBox/LblCash
@onready var lbl_level: Label = $GarageUI/TopBar/Margin/HBox/LblLevel
@onready var btn_update: Button = $GarageUI/TopBar/Margin/HBox/BtnUpdate

@onready var btn_prev_car: Button = $GarageUI/LeftPanel/Margin/VBox/CarNav/BtnPrevCar
@onready var lbl_car_name: Label = $GarageUI/LeftPanel/Margin/VBox/CarNav/LblCarName
@onready var btn_next_car: Button = $GarageUI/LeftPanel/Margin/VBox/CarNav/BtnNextCar
@onready var lbl_car_tagline: Label = $GarageUI/LeftPanel/Margin/VBox/LblCarTagline
@onready var bar_power: ProgressBar = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/BarPower
@onready var bar_speed: ProgressBar = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/BarSpeed
@onready var bar_grip: ProgressBar = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/BarGrip
@onready var bar_brake: ProgressBar = $GarageUI/LeftPanel/Margin/VBox/StatsGrid/BarBrake
@onready var btn_buy_select: Button = $GarageUI/LeftPanel/Margin/VBox/BtnBuySelect
@onready var lbl_progress_info: Label = $GarageUI/LeftPanel/Margin/VBox/LblProgressInfo

@onready var btn_tab_paint: Button = $GarageUI/RightPanel/Margin/VBox/TabRow/BtnTabPaint
@onready var btn_tab_upg: Button = $GarageUI/RightPanel/Margin/VBox/TabRow/BtnTabUpg
@onready var paint_section: VBoxContainer = $GarageUI/RightPanel/Margin/VBox/PaintSection
@onready var paint_grid: GridContainer = $GarageUI/RightPanel/Margin/VBox/PaintSection/PaintGrid
var btn_orig_livery: Button
@onready var btn_fin_gloss: Button = $GarageUI/RightPanel/Margin/VBox/PaintSection/FinishRow/BtnGloss
@onready var btn_fin_metal: Button = $GarageUI/RightPanel/Margin/VBox/PaintSection/FinishRow/BtnMetallic
@onready var btn_fin_matte: Button = $GarageUI/RightPanel/Margin/VBox/PaintSection/FinishRow/BtnMatte
@onready var lbl_paint_name: Label = $GarageUI/RightPanel/Margin/VBox/PaintSection/LblPaintName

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
	_cars = CarDatabase.get_all_cars()
	_preview_idx = 0
	for i in range(_cars.size()):
		if str(_cars[i]["id"]) == GameData.selected_car_id:
			_preview_idx = i
			break

	_setup_showroom_environment()
	_build_paint_buttons()
	_ensure_orig_livery_button()
	_connect_ui()

	lbl_toast.visible = false
	update_overlay.visible = false
	lbl_credit.text = "Asphalt Outlaw v%s  |  Oleh %s  |  Seret skrin untuk pusing 360" % [
		GameConfig.app_version,
		GameConfig.CREATOR_NAME
	]

	_select_tab(0)
	_refresh_garage_view()


func _setup_showroom_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.74, 0.88)
	env.ambient_light_energy = 0.78
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.08, 0.14)
	env.fog_density = 0.025

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Sleek glowing neon showroom ring around turntable
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.25
	cyl.bottom_radius = 3.40
	cyl.height = 0.14
	cyl.radial_segments = 32
	ring.mesh = cyl
	ring.position = Vector3(0.0, -0.07, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.14, 0.17, 0.24)
	rmat.metallic = 0.45
	rmat.roughness = 0.35
	ring.material_override = rmat
	turntable.add_child(ring)

	var glow_rim := MeshInstance3D.new()
	var gcyl := CylinderMesh.new()
	gcyl.top_radius = 3.44
	gcyl.bottom_radius = 3.44
	gcyl.height = 0.05
	gcyl.radial_segments = 32
	glow_rim.mesh = gcyl
	glow_rim.position = Vector3(0.0, -0.01, 0.0)
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(0.98, 0.48, 0.12)
	glow_rim.material_override = gmat
	turntable.add_child(glow_rim)

	# Dark reflective garage floor
	var floor_mi := MeshInstance3D.new()
	var fplane := PlaneMesh.new()
	fplane.size = Vector2(46.0, 46.0)
	floor_mi.mesh = fplane
	floor_mi.position = Vector3(0.0, -0.14, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.07, 0.09, 0.13)
	fmat.roughness = 0.65
	floor_mi.material_override = fmat
	add_child(floor_mi)


func _build_paint_buttons() -> void:
	var swatches: Array[Dictionary] = CarDatabase.get_paint_swatches()
	for i in range(swatches.size()):
		var sw: Dictionary = swatches[i]
		var col: Color = sw["color"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(58, 42)
		btn.focus_mode = Control.FOCUS_NONE
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.border_width_left = 2
		sb.border_width_top = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 2
		sb.border_color = Color(0.92, 0.95, 1.0, 0.85)
		sb.corner_radius_top_left = 8
		sb.corner_radius_top_right = 8
		sb.corner_radius_bottom_right = 8
		sb.corner_radius_bottom_left = 8
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		var captured_idx: int = i
		btn.pressed.connect(func(): _on_pick_paint(captured_idx))
		paint_grid.add_child(btn)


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
	b.text = "ASAL"
	b.custom_minimum_size = Vector2(0, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	finish_row.add_child(b)
	finish_row.move_child(b, 0)
	btn_orig_livery = b


func _connect_ui() -> void:
	btn_prev_car.pressed.connect(func(): _cycle_preview(-1))
	btn_next_car.pressed.connect(func(): _cycle_preview(1))
	btn_buy_select.pressed.connect(_on_buy_or_select)
	btn_tab_paint.pressed.connect(func(): _select_tab(0))
	btn_tab_upg.pressed.connect(func(): _select_tab(1))

	if btn_orig_livery != null:
		btn_orig_livery.pressed.connect(_on_restore_livery)
	btn_fin_gloss.pressed.connect(func(): _on_pick_finish(0))
	btn_fin_metal.pressed.connect(func(): _on_pick_finish(1))
	btn_fin_matte.pressed.connect(func(): _on_pick_finish(2))

	btn_upg_eng.pressed.connect(func(): _on_buy_upgrade("engine_lvl", "Enjin"))
	btn_upg_tire.pressed.connect(func(): _on_buy_upgrade("tire_lvl", "Tayar"))
	btn_upg_brake.pressed.connect(func(): _on_buy_upgrade("brake_lvl", "Brek"))
	btn_upg_weight.pressed.connect(func(): _on_buy_upgrade("weight_lvl", "Ringan Casis"))

	btn_drive.pressed.connect(_on_drive_now)
	btn_update.pressed.connect(_on_check_update)
	btn_upd_action.pressed.connect(_on_update_action_pressed)
	btn_upd_close.pressed.connect(func(): update_overlay.visible = false)

	UpdateManager.check_completed.connect(_on_update_check_completed)
	UpdateManager.download_progress.connect(_on_update_download_progress)
	UpdateManager.download_finished.connect(_on_update_download_finished)


func _current_car_id() -> String:
	return str(_cars[_preview_idx]["id"])


func _cycle_preview(step: int) -> void:
	_preview_idx = posmod(_preview_idx + step, _cars.size())
	_refresh_garage_view()


func _select_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
	paint_section.visible = (tab_idx == 0)
	upg_section.visible = (tab_idx == 1)
	btn_tab_paint.modulate = Color(0.98, 0.56, 0.16) if tab_idx == 0 else Color(0.75, 0.80, 0.88)
	btn_tab_upg.modulate = Color(0.98, 0.56, 0.16) if tab_idx == 1 else Color(0.75, 0.80, 0.88)


func _refresh_garage_view() -> void:
	var car_id: String = _current_car_id()
	var info: Dictionary = _cars[_preview_idx]
	var custom: Dictionary = GameData.get_car_custom(car_id)
	var owned: bool = GameData.is_car_owned(car_id)
	var selected: bool = (GameData.selected_car_id == car_id)

	lbl_cash.text = "RM %d" % GameData.cash
	lbl_level.text = "LVL %d  (%d/500 XP)" % [GameData.get_level(), GameData.get_xp_into_level()]
	lbl_car_name.text = str(info["name"])
	lbl_car_tagline.text = str(info["tagline"])

	var bars: Dictionary = CarDatabase.compute_stat_bars(car_id, custom)
	bar_power.value = float(bars["power"])
	bar_speed.value = float(bars["speed"])
	bar_grip.value = float(bars["grip"])
	bar_brake.value = float(bars["brake"])

	if selected:
		btn_buy_select.text = "KERETA DIPILIH"
		btn_buy_select.disabled = true
		btn_buy_select.modulate = Color(0.85, 0.90, 0.96)
	elif owned:
		btn_buy_select.text = "GUNA KERETA INI"
		btn_buy_select.disabled = false
		btn_buy_select.modulate = Color(0.35, 0.85, 1.0)
	else:
		var price: int = int(info["price"])
		btn_buy_select.text = "BELI (RM %d)" % price
		btn_buy_select.disabled = false
		if GameData.cash >= price:
			btn_buy_select.modulate = Color(0.28, 0.96, 0.52)
		else:
			btn_buy_select.modulate = Color(1.0, 0.56, 0.45)

	lbl_progress_info.text = "Misi Siap: %d  |  Peti: %d/20" % [
		GameData.missions_completed,
		GameData.collected_crates.size()
	]

	# Paint & Finish Labels
	var swatches: Array[Dictionary] = CarDatabase.get_paint_swatches()
	var finishes: Array[Dictionary] = CarDatabase.get_paint_finishes()
	var raw_p: int = int(custom.get("paint_idx", 0))
	var use_orig: bool = (raw_p < 0)
	var p_idx: int = 0 if use_orig else posmod(raw_p, swatches.size())
	var f_idx: int = posmod(int(custom.get("finish_idx", 1)), finishes.size())
	if use_orig:
		lbl_paint_name.text = "Cat: Livery Asal (Stiker)"
	else:
		lbl_paint_name.text = "Cat: %s (%s)" % [str(swatches[p_idx]["name"]), str(finishes[f_idx]["name"])]
	if btn_orig_livery != null:
		btn_orig_livery.modulate = Color(0.98, 0.56, 0.16) if use_orig else Color(0.75, 0.80, 0.88)
	btn_fin_gloss.modulate = Color(0.98, 0.56, 0.16) if (not use_orig and f_idx == 0) else Color(0.75, 0.80, 0.88)
	btn_fin_metal.modulate = Color(0.98, 0.56, 0.16) if (not use_orig and f_idx == 1) else Color(0.75, 0.80, 0.88)
	btn_fin_matte.modulate = Color(0.98, 0.56, 0.16) if (not use_orig and f_idx == 2) else Color(0.75, 0.80, 0.88)

	# Upgrade Buttons
	_update_upgrade_btn(btn_upg_eng, "Enjin & Turbo", int(custom.get("engine_lvl", 0)), owned)
	_update_upgrade_btn(btn_upg_tire, "Tayar & Cengkaman", int(custom.get("tire_lvl", 0)), owned)
	_update_upgrade_btn(btn_upg_brake, "Sistem Brek", int(custom.get("brake_lvl", 0)), owned)
	_update_upgrade_btn(btn_upg_weight, "Ringan Casis", int(custom.get("weight_lvl", 0)), owned)

	# Rebuild 3D car preview on turntable
	_spawn_showcase_car(car_id, use_orig, swatches[p_idx]["color"], float(finishes[f_idx]["metallic"]), float(finishes[f_idx]["roughness"]))


func _update_upgrade_btn(btn: Button, title: String, lvl: int, owned: bool) -> void:
	if lvl >= CarDatabase.MAX_UPGRADE_STAGE:
		btn.text = "%s  [MAX]" % title
		btn.disabled = true
	else:
		var cost: int = CarDatabase.get_upgrade_cost(lvl)
		btn.text = "%s  Lv.%d->%d  (RM %d)" % [title, lvl, lvl + 1, cost]
		btn.disabled = (not owned) or (GameData.cash < cost)


func _on_buy_or_select() -> void:
	var car_id: String = _current_car_id()
	if GameData.is_car_owned(car_id):
		GameData.select_car(car_id)
		_show_toast("Kereta aktif ditukar!")
	else:
		var info: Dictionary = CarDatabase.get_car_by_id(car_id)
		var price: int = int(info["price"])
		if GameData.buy_car(car_id):
			_show_toast("Tahniah! %s berjaya dibeli!" % str(info["name"]))
		else:
			var kur: int = maxi(price - GameData.cash, 1)
			_show_toast("Duit kurang! Perlukan RM %d lagi." % kur)
	_refresh_garage_view()


func _on_restore_livery() -> void:
	var car_id: String = _current_car_id()
	if not GameData.is_car_owned(car_id):
		_show_toast("Beli kereta ini dulu.")
		return
	var custom: Dictionary = GameData.get_car_custom(car_id)
	GameData.set_car_paint(car_id, -1, int(custom.get("finish_idx", 1)))
	_refresh_garage_view()


func _on_pick_paint(paint_idx: int) -> void:
	var car_id: String = _current_car_id()
	if not GameData.is_car_owned(car_id):
		_show_toast("Beli kereta ini dulu untuk tukar cat.")
		return
	var custom: Dictionary = GameData.get_car_custom(car_id)
	var f_idx: int = int(custom.get("finish_idx", 1))
	GameData.set_car_paint(car_id, paint_idx, f_idx)
	_refresh_garage_view()


func _on_pick_finish(finish_idx: int) -> void:
	var car_id: String = _current_car_id()
	if not GameData.is_car_owned(car_id):
		_show_toast("Beli kereta ini dulu untuk tukar kemasan.")
		return
	var custom: Dictionary = GameData.get_car_custom(car_id)
	var p_idx: int = int(custom.get("paint_idx", 0))
	GameData.set_car_paint(car_id, p_idx, finish_idx)
	_refresh_garage_view()


func _on_buy_upgrade(stat_key: String, label_name: String) -> void:
	var car_id: String = _current_car_id()
	if GameData.buy_upgrade(car_id, stat_key):
		_show_toast("Naik taraf %s berjaya!" % label_name)
	else:
		_show_toast("Duit tidak cukup atau sudah tahap MAX.")
	_refresh_garage_view()


func _on_drive_now() -> void:
	var car_id: String = _current_car_id()
	if GameData.is_car_owned(car_id):
		GameData.select_car(car_id)
	get_tree().change_scene_to_file(WORLD_SCENE_PATH)


# --- 3D Showcase Model Loader & Live Paint Preview ---
func _find_node_ci(node: Node, target_name: String) -> Node3D:
	if node.name.to_lower() == target_name.to_lower() and node is Node3D:
		return node as Node3D
	for child in node.get_children():
		var found: Node3D = _find_node_ci(child, target_name)
		if found != null:
			return found
	return null


func _collect_meshes(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out_list)


func _get_rel_xf(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _spawn_showcase_car(car_id: String, use_orig_livery: bool, paint_col: Color, metallic: float, roughness: float) -> void:
	if _showcase_model != null and is_instance_valid(_showcase_model):
		_showcase_model.queue_free()
	_showcase_model = null
	_body_meshes.clear()

	var car_info: Dictionary = CarDatabase.get_car_by_id(car_id)
	var custom_yaw: float = float(car_info.get("model_yaw_deg", 0.0))
	var custom_tlen: float = float(car_info.get("target_length", 0.0))
	var custom_twid: float = float(car_info.get("target_width", 0.0))
	var mpath: String = CarDatabase.resolve_kenney_model_path(car_id)
	if mpath != "" and ResourceLoader.exists(mpath):
		var packed: Resource = ResourceLoader.load(mpath)
		if packed is PackedScene:
			var inst: Node3D = (packed as PackedScene).instantiate() as Node3D
			if inst != null:
				_showcase_model = inst
				turntable.add_child(inst)
				var fl: Node3D = _find_node_ci(inst, "wheel-front-left")
				var rl: Node3D = _find_node_ci(inst, "wheel-back-left")
				if absf(custom_yaw) > 0.1:
					inst.rotation.y = deg_to_rad(custom_yaw)
				elif fl != null and rl != null:
					if _get_rel_xf(fl, inst).origin.z > _get_rel_xf(rl, inst).origin.z:
						inst.rotation.y = PI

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
				var sc: float = 1.55
				if rsize.z > 0.001 and rsize.x > 0.001:
					var tlen: float = custom_tlen if custom_tlen > 0.1 else 4.20
					var twid: float = custom_twid if custom_twid > 0.1 else 2.05
					sc = clampf(minf(tlen / rsize.z, twid / rsize.x), 0.004, 150.0)
				inst.scale = Vector3(sc, sc, sc)
				var cx_off: float = (merged.position.x + rsize.x * 0.5) * sc
				var cz_off: float = (merged.position.z + rsize.z * 0.5) * sc
				var by_off: float = merged.position.y * sc
				inst.position = Vector3(-cx_off, -by_off, -cz_off)

				if not use_orig_livery:
					var body_n: Node3D = _find_node_ci(inst, "body")
					if body_n != null:
						_collect_meshes(body_n, _body_meshes)
					else:
						for mi: MeshInstance3D in meshes:
							var low: String = mi.name.to_lower()
							if not ("glass" in low or "window" in low or "tyre" in low or "wheel" in low or "rotor" in low or "interior" in low):
								_body_meshes.append(mi)
					_apply_preview_paint(paint_col, metallic, roughness)
				return

	# Clean procedural fallback preview car
	var root := Node3D.new()
	_showcase_model = root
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

	_apply_preview_paint(paint_col, metallic, roughness)


func _apply_preview_paint(col: Color, metallic: float, roughness: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = clampf(metallic, 0.0, 1.0)
	mat.roughness = clampf(roughness, 0.05, 1.0)
	for mi: MeshInstance3D in _body_meshes:
		if is_instance_valid(mi):
			mi.material_override = mat


# --- 360-Degree Touch & Mouse Orbit Camera ---
func _unhandled_input(event: InputEvent) -> void:
	if update_overlay.visible:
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


func _show_toast(msg: String) -> void:
	lbl_toast.text = msg
	lbl_toast.visible = true
	_toast_timer = 2.0


# --- In-Garage Update Checker Hooks ---
func _on_check_update() -> void:
	btn_update.disabled = true
	btn_update.text = "MENYEMAK..."
	UpdateManager.check_for_updates()


func _on_update_check_completed(status: String, info: Dictionary) -> void:
	if not is_inside_tree():
		return
	btn_update.disabled = false
	btn_update.text = "KEMAS KINI"

	if status == "up_to_date":
		_show_toast("Game sudah versi terkini!")
		return
	if status == "error":
		_show_toast(str(info.get("error", "Gagal semak kemas kini.")))
		return

	upd_progress.visible = false
	upd_progress.value = 0.0
	btn_upd_action.disabled = false
	var notes: String = str(info.get("releaseNotes", "- Penambahbaikan permainan."))

	if status == "pck_available":
		var psize_mb: float = float(info.get("pckSize", 0)) / 1048576.0
		lbl_upd_title.text = "PATCH KECIL TERSEDIA (v%s)" % str(info.get("latestVersion", ""))
		lbl_upd_notes.text = notes
		lbl_upd_status.text = "Saiz patch .pck: %.2f MB" % maxf(psize_mb, 0.01)
		btn_upd_action.text = "MUAT TURUN PATCH (.PCK)"
		_pending_update_mode = "pck"
		update_overlay.visible = true
	elif status == "apk_available":
		var asize_mb: float = float(info.get("size", 0)) / 1048576.0
		lbl_upd_title.text = "KEMAS KINI APK TERSEDIA (v%s)" % str(info.get("apkVersionName", ""))
		lbl_upd_notes.text = notes
		lbl_upd_status.text = "Saiz APK: %.1f MB" % maxf(asize_mb, 0.1)
		btn_upd_action.text = "MUAT TURUN APK"
		_pending_update_mode = "apk"
		update_overlay.visible = true


func _on_update_action_pressed() -> void:
	if _pending_update_mode == "pck":
		btn_upd_action.disabled = true
		upd_progress.visible = true
		UpdateManager.start_pck_download()
	elif _pending_update_mode == "apk":
		UpdateManager.start_apk_download()
	elif _pending_update_mode == "reload":
		UpdateManager.apply_downloaded_patch_and_reload()


func _on_update_download_progress(percent: float, downloaded_bytes: int, total_bytes: int) -> void:
	if not is_inside_tree():
		return
	upd_progress.visible = true
	upd_progress.value = percent
	var got_mb: float = float(downloaded_bytes) / 1048576.0
	if total_bytes > 0:
		lbl_upd_status.text = "Memuat turun: %.2f / %.2f MB (%d%%)" % [got_mb, float(total_bytes) / 1048576.0, int(percent)]
	else:
		lbl_upd_status.text = "Memuat turun: %.2f MB..." % got_mb


func _on_update_download_finished(success: bool, mode: String, message: String) -> void:
	if not is_inside_tree():
		return
	lbl_upd_status.text = message
	btn_upd_action.disabled = false
	if success and mode == "pck":
		_pending_update_mode = "reload"
		btn_upd_action.text = "MUAT SEMULA SEKARANG"
