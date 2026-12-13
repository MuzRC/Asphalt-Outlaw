extends Control

# Phase P1b — Main Title Menu Overlay + Player Profile, Career Stats & 3-Slot Save Manager
# Floats cleanly over the live 3D Garage turntable showcase (MainMenu.tscn) without modifying Boot.tscn.
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")

signal continue_requested
signal open_garage_requested
signal check_update_requested
signal language_toggled
signal quick_resume_toggled(enabled: bool)
signal toast_requested(message: String)

var _left_dock: PanelContainer
var _lbl_brand_sub: Label
var _lbl_ver_pill: Label

# Active Profile Mini-Card inside Title Menu
var _avatar_badge: PanelContainer
var _lbl_avatar_char: Label
var _lbl_prof_name: Label
var _lbl_prof_rank: Label
var _lbl_prof_slot: Label
var _lbl_prof_meta: Label
var _lbl_prof_cash: Label

# Primary Title Action Buttons
var _btn_continue: Button
var _lbl_continue_sub: Label
var _btn_garage: Button
var _btn_profile_slots: Button
var _btn_quick_resume: Button
var _btn_lang: Button
var _btn_update: Button
var _lbl_credit_bottom: Label

# Profile & 3-Slot Save Modal
var _profile_overlay: ColorRect
var _lbl_modal_title: Label
var _btn_modal_close: Button
var _btn_tab_profile: Button
var _btn_tab_slots: Button
var _modal_tab: int = 0 # 0 = Profile & Career, 1 = 3 Save Slots

# Tab 0: Profile Editor & Career Grid
var _profile_tab_box: VBoxContainer
var _lbl_callsign: Label
var _txt_callsign: LineEdit
var _btn_save_profile: Button
var _lbl_color_pick: Label
var _color_swatch_btns: Array[Button] = []
var _draft_color_idx: int = 0
var _lbl_career_hdr: Label
var _career_val_labels: Dictionary = {} # key -> Label

# Tab 1: 3 Save Slots List
var _slots_tab_box: VBoxContainer
var _confirm_action: String = "" # "delete" or "reset"
var _confirm_slot: int = 0
var _confirm_timer: float = 0.0

var _style_tab_active: StyleBoxFlat
var _style_tab_idle: StyleBoxFlat


static func _make_style(bg_col: Color, border_col: Color, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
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


static func _format_int(val: int) -> String:
	var neg: bool = val < 0
	var s: String = str(absi(val))
	var out: String = ""
	var cnt: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		if cnt > 0 and cnt % 3 == 0:
			out = "," + out
		out = s.substr(i, 1) + out
		cnt += 1
	return ("-" + out) if neg else out


func _ready() -> void:
	name = "TitleMenuUI"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_style_tab_active = _make_style(Color(0.26, 0.14, 0.04, 0.96), Color(0.98, 0.58, 0.16, 0.98), 10, 2)
	_style_tab_idle = _make_style(Color(0.08, 0.12, 0.20, 0.90), Color(0.32, 0.42, 0.56, 0.62), 10, 1)

	_build_title_dock()
	_build_profile_modal()
	refresh_all()


func _process(delta: float) -> void:
	if _confirm_timer > 0.0:
		_confirm_timer -= delta
		if _confirm_timer <= 0.0:
			_confirm_action = ""
			_confirm_slot = 0
			if _profile_overlay != null and _profile_overlay.visible and _modal_tab == 1:
				_rebuild_slots_list()


func is_modal_open() -> bool:
	return _profile_overlay != null and _profile_overlay.visible


func close_modal() -> void:
	_confirm_action = ""
	_confirm_slot = 0
	_confirm_timer = 0.0
	if _txt_callsign != null:
		_txt_callsign.release_focus()
	if _profile_overlay != null:
		_profile_overlay.visible = false


func set_update_checking(checking: bool) -> void:
	if _btn_update == null:
		return
	_btn_update.disabled = checking
	_btn_update.text = Loc.t("upd_btn_checking") if checking else Loc.t("upd_btn_check")


# ==============================================================================
# 1. MAIN TITLE DOCK (LEFT COLUMN — KEEPS 3D CAR SHOWCASE CLEAR ON RIGHT)
# ==============================================================================
func _build_title_dock() -> void:
	_left_dock = PanelContainer.new()
	_left_dock.name = "TitleLeftDock"
	_left_dock.anchor_left = 0.0
	_left_dock.anchor_top = 0.0
	_left_dock.anchor_right = 0.0
	_left_dock.anchor_bottom = 1.0
	_left_dock.offset_left = 22.0
	_left_dock.offset_top = 20.0
	_left_dock.offset_right = 478.0
	_left_dock.offset_bottom = -20.0
	_left_dock.add_theme_stylebox_override("panel", _make_style(
		Color(0.04, 0.07, 0.13, 0.88),
		Color(0.98, 0.52, 0.14, 0.86),
		16,
		2
	))
	add_child(_left_dock)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 18)
	mg.add_theme_constant_override("margin_top", 16)
	mg.add_theme_constant_override("margin_right", 18)
	mg.add_theme_constant_override("margin_bottom", 14)
	_left_dock.add_child(mg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	mg.add_child(vb)

	# Title Header + Version Pill
	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 8)
	vb.add_child(brand_row)

	var lbl_logo := Label.new()
	lbl_logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_logo.text = "ASPHALT OUTLAW"
	lbl_logo.add_theme_font_size_override("font_size", 28)
	lbl_logo.add_theme_color_override("font_color", Color(0.98, 0.54, 0.14))
	lbl_logo.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	lbl_logo.add_theme_constant_override("outline_size", 4)
	brand_row.add_child(lbl_logo)

	_lbl_ver_pill = Label.new()
	_lbl_ver_pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_ver_pill.text = "v%s" % GameConfig.app_version
	_lbl_ver_pill.add_theme_font_size_override("font_size", 13)
	_lbl_ver_pill.add_theme_color_override("font_color", Color(0.66, 0.80, 0.94))
	brand_row.add_child(_lbl_ver_pill)

	_lbl_brand_sub = Label.new()
	_lbl_brand_sub.text = Loc.t("title_subtitle")
	_lbl_brand_sub.add_theme_font_size_override("font_size", 13)
	_lbl_brand_sub.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94))
	vb.add_child(_lbl_brand_sub)

	# Active Profile Mini-Card
	var prof_card := PanelContainer.new()
	prof_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prof_card.add_theme_stylebox_override("panel", _make_style(
		Color(0.07, 0.11, 0.20, 0.94),
		Color(0.28, 0.44, 0.64, 0.78),
		12,
		2
	))
	vb.add_child(prof_card)

	var pmg := MarginContainer.new()
	pmg.add_theme_constant_override("margin_left", 12)
	pmg.add_theme_constant_override("margin_top", 10)
	pmg.add_theme_constant_override("margin_right", 12)
	pmg.add_theme_constant_override("margin_bottom", 10)
	prof_card.add_child(pmg)

	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 12)
	pmg.add_child(phb)

	_avatar_badge = PanelContainer.new()
	_avatar_badge.custom_minimum_size = Vector2(54, 54)
	_avatar_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	phb.add_child(_avatar_badge)

	_lbl_avatar_char = Label.new()
	_lbl_avatar_char.text = "O"
	_lbl_avatar_char.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_avatar_char.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_avatar_char.add_theme_font_size_override("font_size", 26)
	_lbl_avatar_char.add_theme_color_override("font_color", Color(1.0, 0.99, 0.96))
	_avatar_badge.add_child(_lbl_avatar_char)

	var pinfo := VBoxContainer.new()
	pinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pinfo.add_theme_constant_override("separation", 2)
	phb.add_child(pinfo)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	pinfo.add_child(name_row)

	_lbl_prof_name = Label.new()
	_lbl_prof_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_prof_name.clip_text = true
	_lbl_prof_name.text = "OUTLAW"
	_lbl_prof_name.add_theme_font_size_override("font_size", 18)
	_lbl_prof_name.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	name_row.add_child(_lbl_prof_name)

	_lbl_prof_slot = Label.new()
	_lbl_prof_slot.text = "SLOT 1"
	_lbl_prof_slot.add_theme_font_size_override("font_size", 12)
	_lbl_prof_slot.add_theme_color_override("font_color", Color(0.98, 0.80, 0.24))
	name_row.add_child(_lbl_prof_slot)

	_lbl_prof_rank = Label.new()
	_lbl_prof_rank.text = ""
	_lbl_prof_rank.add_theme_font_size_override("font_size", 12)
	_lbl_prof_rank.add_theme_color_override("font_color", Color(0.28, 0.90, 1.0))
	pinfo.add_child(_lbl_prof_rank)

	_lbl_prof_meta = Label.new()
	_lbl_prof_meta.text = ""
	_lbl_prof_meta.add_theme_font_size_override("font_size", 12)
	_lbl_prof_meta.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94))
	pinfo.add_child(_lbl_prof_meta)

	_lbl_prof_cash = Label.new()
	_lbl_prof_cash.text = ""
	_lbl_prof_cash.add_theme_font_size_override("font_size", 13)
	_lbl_prof_cash.add_theme_color_override("font_color", Color(0.28, 0.96, 0.56))
	pinfo.add_child(_lbl_prof_cash)

	# 1. Primary Button: CONTINUE STORY / DRIVE
	_btn_continue = Button.new()
	_btn_continue.custom_minimum_size = Vector2(0, 62)
	_btn_continue.focus_mode = Control.FOCUS_NONE
	_btn_continue.add_theme_font_size_override("font_size", 21)
	_btn_continue.add_theme_color_override("font_color", Color(1.0, 0.99, 0.96))
	var cont_sb: StyleBoxFlat = _make_style(Color(0.90, 0.36, 0.08, 0.96), Color(1.0, 0.80, 0.38, 0.98), 14, 2)
	_btn_continue.add_theme_stylebox_override("normal", cont_sb)
	_btn_continue.add_theme_stylebox_override("hover", cont_sb)
	_btn_continue.add_theme_stylebox_override("pressed", cont_sb)
	_btn_continue.pressed.connect(func(): emit_signal("continue_requested"))
	vb.add_child(_btn_continue)

	_lbl_continue_sub = Label.new()
	_lbl_continue_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_continue_sub.clip_text = true
	_lbl_continue_sub.add_theme_font_size_override("font_size", 12)
	_lbl_continue_sub.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	vb.add_child(_lbl_continue_sub)

	# 2. Secondary Button: GARAGE
	_btn_garage = Button.new()
	_btn_garage.custom_minimum_size = Vector2(0, 50)
	_btn_garage.focus_mode = Control.FOCUS_NONE
	_btn_garage.add_theme_font_size_override("font_size", 18)
	var gar_sb: StyleBoxFlat = _make_style(Color(0.08, 0.34, 0.62, 0.94), Color(0.36, 0.82, 1.0, 0.92), 12, 2)
	_btn_garage.add_theme_stylebox_override("normal", gar_sb)
	_btn_garage.add_theme_stylebox_override("hover", gar_sb)
	_btn_garage.add_theme_stylebox_override("pressed", gar_sb)
	_btn_garage.pressed.connect(func(): emit_signal("open_garage_requested"))
	vb.add_child(_btn_garage)

	# 3. Third Button: PROFILE & 3 SAVE SLOTS
	_btn_profile_slots = Button.new()
	_btn_profile_slots.custom_minimum_size = Vector2(0, 48)
	_btn_profile_slots.focus_mode = Control.FOCUS_NONE
	_btn_profile_slots.add_theme_font_size_override("font_size", 17)
	var prof_sb: StyleBoxFlat = _make_style(Color(0.10, 0.20, 0.34, 0.94), Color(0.46, 0.72, 0.96, 0.84), 12, 2)
	_btn_profile_slots.add_theme_stylebox_override("normal", prof_sb)
	_btn_profile_slots.add_theme_stylebox_override("hover", prof_sb)
	_btn_profile_slots.add_theme_stylebox_override("pressed", prof_sb)
	_btn_profile_slots.pressed.connect(func(): open_profile_modal(0))
	vb.add_child(_btn_profile_slots)

	# 4. Auto-Drive (Quick Resume) Toggle Button
	_btn_quick_resume = Button.new()
	_btn_quick_resume.custom_minimum_size = Vector2(0, 42)
	_btn_quick_resume.focus_mode = Control.FOCUS_NONE
	_btn_quick_resume.add_theme_font_size_override("font_size", 14)
	_btn_quick_resume.pressed.connect(_on_toggle_quick_resume)
	vb.add_child(_btn_quick_resume)

	# 5. Bottom Utility Row: LANG + UPDATE
	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 10)
	vb.add_child(util_row)

	_btn_lang = Button.new()
	_btn_lang.custom_minimum_size = Vector2(0, 42)
	_btn_lang.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_lang.focus_mode = Control.FOCUS_NONE
	_btn_lang.add_theme_font_size_override("font_size", 14)
	_btn_lang.pressed.connect(func(): emit_signal("language_toggled"))
	util_row.add_child(_btn_lang)

	_btn_update = Button.new()
	_btn_update.custom_minimum_size = Vector2(0, 42)
	_btn_update.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_update.focus_mode = Control.FOCUS_NONE
	_btn_update.add_theme_font_size_override("font_size", 14)
	_btn_update.pressed.connect(func(): emit_signal("check_update_requested"))
	util_row.add_child(_btn_update)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)

	_lbl_credit_bottom = Label.new()
	_lbl_credit_bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_credit_bottom.add_theme_font_size_override("font_size", 12)
	_lbl_credit_bottom.add_theme_color_override("font_color", Color(0.62, 0.72, 0.84, 0.85))
	vb.add_child(_lbl_credit_bottom)


# ==============================================================================
# 2. PROFILE, CAREER STATS & 3-SLOT SAVE MANAGER MODAL
# ==============================================================================
func _build_profile_modal() -> void:
	_profile_overlay = ColorRect.new()
	_profile_overlay.name = "ProfileSlotsOverlay"
	_profile_overlay.visible = false
	_profile_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile_overlay.offset_left = 0.0
	_profile_overlay.offset_top = 0.0
	_profile_overlay.offset_right = 0.0
	_profile_overlay.offset_bottom = 0.0
	_profile_overlay.color = Color(0.02, 0.03, 0.06, 0.82)
	_profile_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_profile_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 520)
	panel.add_theme_stylebox_override("panel", _make_style(
		Color(0.05, 0.08, 0.14, 0.97),
		Color(0.98, 0.54, 0.16, 0.92),
		16,
		2
	))
	center.add_child(panel)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 22)
	mg.add_theme_constant_override("margin_top", 16)
	mg.add_theme_constant_override("margin_right", 22)
	mg.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(mg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	mg.add_child(vb)

	# Modal Header
	var top_row := HBoxContainer.new()
	vb.add_child(top_row)

	_lbl_modal_title = Label.new()
	_lbl_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_modal_title.add_theme_font_size_override("font_size", 22)
	_lbl_modal_title.add_theme_color_override("font_color", Color(0.98, 0.58, 0.16))
	top_row.add_child(_lbl_modal_title)

	_btn_modal_close = Button.new()
	_btn_modal_close.custom_minimum_size = Vector2(108, 40)
	_btn_modal_close.focus_mode = Control.FOCUS_NONE
	_btn_modal_close.add_theme_font_size_override("font_size", 15)
	_btn_modal_close.pressed.connect(close_modal)
	top_row.add_child(_btn_modal_close)

	# Modal Tabs: PROFILE & CAREER | 3 SAVE SLOTS
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	vb.add_child(tab_row)

	_btn_tab_profile = Button.new()
	_btn_tab_profile.custom_minimum_size = Vector2(0, 44)
	_btn_tab_profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tab_profile.focus_mode = Control.FOCUS_NONE
	_btn_tab_profile.add_theme_font_size_override("font_size", 16)
	_btn_tab_profile.pressed.connect(func(): _select_modal_tab(0))
	tab_row.add_child(_btn_tab_profile)

	_btn_tab_slots = Button.new()
	_btn_tab_slots.custom_minimum_size = Vector2(0, 44)
	_btn_tab_slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tab_slots.focus_mode = Control.FOCUS_NONE
	_btn_tab_slots.add_theme_font_size_override("font_size", 16)
	_btn_tab_slots.pressed.connect(func(): _select_modal_tab(1))
	tab_row.add_child(_btn_tab_slots)

	# --- TAB 0: PROFILE & CAREER ---
	_profile_tab_box = VBoxContainer.new()
	_profile_tab_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_profile_tab_box.add_theme_constant_override("separation", 12)
	vb.add_child(_profile_tab_box)

	var edit_row := HBoxContainer.new()
	edit_row.add_theme_constant_override("separation", 10)
	_profile_tab_box.add_child(edit_row)

	_lbl_callsign = Label.new()
	_lbl_callsign.custom_minimum_size = Vector2(180, 0)
	_lbl_callsign.add_theme_font_size_override("font_size", 16)
	edit_row.add_child(_lbl_callsign)

	_txt_callsign = LineEdit.new()
	_txt_callsign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_txt_callsign.custom_minimum_size = Vector2(0, 42)
	_txt_callsign.max_length = 18
	_txt_callsign.add_theme_font_size_override("font_size", 17)
	edit_row.add_child(_txt_callsign)

	_btn_save_profile = Button.new()
	_btn_save_profile.custom_minimum_size = Vector2(170, 42)
	_btn_save_profile.focus_mode = Control.FOCUS_NONE
	_btn_save_profile.add_theme_font_size_override("font_size", 15)
	var sp_sb: StyleBoxFlat = _make_style(Color(0.08, 0.50, 0.28, 0.96), Color(0.38, 0.96, 0.62, 0.95), 10, 2)
	_btn_save_profile.add_theme_stylebox_override("normal", sp_sb)
	_btn_save_profile.add_theme_stylebox_override("hover", sp_sb)
	_btn_save_profile.add_theme_stylebox_override("pressed", sp_sb)
	_btn_save_profile.pressed.connect(_on_save_profile_pressed)
	edit_row.add_child(_btn_save_profile)

	var col_row := HBoxContainer.new()
	col_row.add_theme_constant_override("separation", 8)
	_profile_tab_box.add_child(col_row)

	_lbl_color_pick = Label.new()
	_lbl_color_pick.custom_minimum_size = Vector2(180, 0)
	_lbl_color_pick.add_theme_font_size_override("font_size", 16)
	col_row.add_child(_lbl_color_pick)

	_color_swatch_btns.clear()
	var av_cols: Array[Color] = GameData.get_avatar_colors()
	for i: int in range(av_cols.size()):
		var b := Button.new()
		b.custom_minimum_size = Vector2(46, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		var c_idx: int = i
		b.pressed.connect(func(): _on_pick_avatar_color(c_idx))
		col_row.add_child(b)
		_color_swatch_btns.append(b)

	_lbl_career_hdr = Label.new()
	_lbl_career_hdr.add_theme_font_size_override("font_size", 15)
	_lbl_career_hdr.add_theme_color_override("font_color", Color(0.68, 0.82, 0.96))
	_profile_tab_box.add_child(_lbl_career_hdr)

	var stats_grid := GridContainer.new()
	stats_grid.columns = 2
	stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_grid.add_theme_constant_override("h_separation", 12)
	stats_grid.add_theme_constant_override("v_separation", 10)
	_profile_tab_box.add_child(stats_grid)

	var stat_keys: Array[String] = ["playtime", "distance", "top_speed", "story", "turf", "garage"]
	_career_val_labels.clear()
	for sk: String in stat_keys:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.11, 0.19, 0.94), Color(0.28, 0.40, 0.56, 0.72), 10, 1))
		stats_grid.add_child(card)

		var cmg := MarginContainer.new()
		cmg.add_theme_constant_override("margin_left", 14)
		cmg.add_theme_constant_override("margin_top", 8)
		cmg.add_theme_constant_override("margin_right", 14)
		cmg.add_theme_constant_override("margin_bottom", 8)
		card.add_child(cmg)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 2)
		cmg.add_child(cvb)

		var lbl_k := Label.new()
		lbl_k.name = "LblKey"
		lbl_k.add_theme_font_size_override("font_size", 12)
		lbl_k.add_theme_color_override("font_color", Color(0.66, 0.78, 0.90))
		cvb.add_child(lbl_k)

		var lbl_v := Label.new()
		lbl_v.name = "LblVal"
		lbl_v.add_theme_font_size_override("font_size", 18)
		lbl_v.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
		cvb.add_child(lbl_v)
		_career_val_labels[sk] = {"key": lbl_k, "val": lbl_v}

	# --- TAB 1: 3 SAVE SLOTS ---
	_slots_tab_box = VBoxContainer.new()
	_slots_tab_box.visible = false
	_slots_tab_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_tab_box.add_theme_constant_override("separation", 10)
	vb.add_child(_slots_tab_box)


func open_profile_modal(tab_idx: int = 0) -> void:
	_draft_color_idx = GameData.avatar_color_idx
	if _txt_callsign != null:
		_txt_callsign.text = GameData.player_name
	_confirm_action = ""
	_confirm_slot = 0
	_confirm_timer = 0.0
	_select_modal_tab(tab_idx)
	refresh_all()
	if _profile_overlay != null:
		_profile_overlay.visible = true


func _select_modal_tab(tab_idx: int) -> void:
	_modal_tab = clampi(tab_idx, 0, 1)
	if _profile_tab_box != null:
		_profile_tab_box.visible = (_modal_tab == 0)
	if _slots_tab_box != null:
		_slots_tab_box.visible = (_modal_tab == 1)

	if _btn_tab_profile != null:
		var s0: StyleBoxFlat = _style_tab_active if _modal_tab == 0 else _style_tab_idle
		_btn_tab_profile.add_theme_stylebox_override("normal", s0)
		_btn_tab_profile.add_theme_stylebox_override("hover", s0)
		_btn_tab_profile.add_theme_stylebox_override("pressed", s0)
	if _btn_tab_slots != null:
		var s1: StyleBoxFlat = _style_tab_active if _modal_tab == 1 else _style_tab_idle
		_btn_tab_slots.add_theme_stylebox_override("normal", s1)
		_btn_tab_slots.add_theme_stylebox_override("hover", s1)
		_btn_tab_slots.add_theme_stylebox_override("pressed", s1)

	if _modal_tab == 1:
		_rebuild_slots_list()


func _on_pick_avatar_color(idx: int) -> void:
	_draft_color_idx = idx
	_refresh_avatar_swatches()


func _refresh_avatar_swatches() -> void:
	var av_cols: Array[Color] = GameData.get_avatar_colors()
	for i: int in range(mini(_color_swatch_btns.size(), av_cols.size())):
		var is_sel: bool = (i == _draft_color_idx)
		var bd: Color = Color(1.0, 0.96, 0.56, 1.0) if is_sel else Color(0.84, 0.90, 0.98, 0.55)
		var sb: StyleBoxFlat = _make_style(av_cols[i], bd, 8, 3 if is_sel else 1)
		_color_swatch_btns[i].add_theme_stylebox_override("normal", sb)
		_color_swatch_btns[i].add_theme_stylebox_override("hover", sb)
		_color_swatch_btns[i].add_theme_stylebox_override("pressed", sb)


func _on_save_profile_pressed() -> void:
	var entered: String = _txt_callsign.text if _txt_callsign != null else GameData.player_name
	GameData.set_player_profile(entered, _draft_color_idx, true)
	if _txt_callsign != null:
		_txt_callsign.text = GameData.player_name
		_txt_callsign.release_focus()
	refresh_all()
	emit_signal("toast_requested", Loc.t("prof_saved_toast") % GameData.player_name)


func _on_toggle_quick_resume() -> void:
	var next_val: bool = not GameData.is_quick_resume_enabled()
	GameConfig.set_setting("quick_resume", next_val, true)
	refresh_all()
	emit_signal("quick_resume_toggled", next_val)
	emit_signal("toast_requested", Loc.t("toast_quick_resume_on") if next_val else Loc.t("toast_quick_resume_off"))


func _rebuild_slots_list() -> void:
	if _slots_tab_box == null:
		return
	for ch: Node in _slots_tab_box.get_children():
		ch.queue_free()

	for slot_i: int in range(1, GameData.MAX_SAVE_SLOTS + 1):
		var s: Dictionary = GameData.get_slot_summary(slot_i)
		var exists: bool = bool(s.get("exists", false))
		var is_act: bool = bool(s.get("is_active", false))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bd_col: Color = Color(0.24, 0.94, 0.54, 0.95) if is_act else (Color(0.36, 0.54, 0.78, 0.80) if exists else Color(0.26, 0.32, 0.42, 0.65))
		card.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.11, 0.19, 0.95), bd_col, 12, 2))
		_slots_tab_box.add_child(card)

		var mg := MarginContainer.new()
		mg.add_theme_constant_override("margin_left", 14)
		mg.add_theme_constant_override("margin_top", 10)
		mg.add_theme_constant_override("margin_right", 14)
		mg.add_theme_constant_override("margin_bottom", 10)
		card.add_child(mg)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		mg.add_child(hb)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 3)
		hb.add_child(info_vb)

		var lbl_h := Label.new()
		lbl_h.add_theme_font_size_override("font_size", 17)
		var lbl_sub := Label.new()
		lbl_sub.add_theme_font_size_override("font_size", 13)
		var lbl_sub2 := Label.new()
		lbl_sub2.add_theme_font_size_override("font_size", 12)

		if exists:
			var pname: String = str(s.get("player_name", "OUTLAW"))
			var tag_s: String = ("  " + Loc.t("slot_active_tag")) if is_act else ""
			lbl_h.text = "%s %d — %s%s" % [Loc.t("slot_word"), slot_i, pname, tag_s]
			lbl_h.add_theme_color_override("font_color", Color(0.34, 0.98, 0.62) if is_act else Color(0.96, 0.98, 1.0))

			var ch_v: int = int(s.get("story_chapter", 1))
			var z_cnt: int = int(s.get("conquered_zones", 0))
			var lvl_v: int = int(s.get("level", 1))
			var rm_v: int = int(s.get("cash", 2500))
			lbl_sub.text = "LVL %d  |  RM %s  |  %s %02d  |  %d/48 %s" % [
				lvl_v, _format_int(rm_v), Loc.t("slot_ch_short"), ch_v, z_cnt, Loc.t("slot_zones_short")
			]
			lbl_sub.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))

			var pt_str: String = GameData.format_playtime(float(s.get("playtime_sec", 0.0)))
			var saved_at: String = str(s.get("last_saved_at", ""))
			var saved_part: String = ("  |  " + saved_at) if saved_at != "" else ""
			lbl_sub2.text = "%s: %s  |  %d/16 %s%s" % [
				Loc.t("career_playtime"), pt_str, int(s.get("owned_cars_count", 1)), Loc.t("slot_cars_short"), saved_part
			]
			lbl_sub2.add_theme_color_override("font_color", Color(0.64, 0.76, 0.88))
		else:
			lbl_h.text = "%s %d — %s" % [Loc.t("slot_word"), slot_i, Loc.t("slot_empty")]
			lbl_h.add_theme_color_override("font_color", Color(0.64, 0.70, 0.80))
			lbl_sub.text = Loc.t("slot_empty_hint")
			lbl_sub.add_theme_color_override("font_color", Color(0.56, 0.64, 0.74))
			lbl_sub2.visible = false

		info_vb.add_child(lbl_h)
		info_vb.add_child(lbl_sub)
		info_vb.add_child(lbl_sub2)

		var btn_vb := VBoxContainer.new()
		btn_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		btn_vb.add_theme_constant_override("separation", 6)
		hb.add_child(btn_vb)

		var captured_slot: int = slot_i
		if not exists:
			var btn_new := Button.new()
			btn_new.text = Loc.t("slot_btn_new")
			btn_new.custom_minimum_size = Vector2(142, 42)
			btn_new.focus_mode = Control.FOCUS_NONE
			btn_new.add_theme_font_size_override("font_size", 14)
			var nsb: StyleBoxFlat = _make_style(Color(0.08, 0.48, 0.28, 0.95), Color(0.38, 0.96, 0.62, 0.92), 9, 2)
			btn_new.add_theme_stylebox_override("normal", nsb)
			btn_new.add_theme_stylebox_override("hover", nsb)
			btn_new.add_theme_stylebox_override("pressed", nsb)
			btn_new.pressed.connect(func(): _on_slot_new_game(captured_slot))
			btn_vb.add_child(btn_new)
		elif is_act:
			var confirming_r: bool = (_confirm_action == "reset" and _confirm_slot == slot_i and _confirm_timer > 0.0)
			var btn_rst := Button.new()
			btn_rst.text = Loc.t("slot_btn_confirm") if confirming_r else Loc.t("slot_btn_reset_slot")
			btn_rst.custom_minimum_size = Vector2(142, 42)
			btn_rst.focus_mode = Control.FOCUS_NONE
			btn_rst.add_theme_font_size_override("font_size", 13)
			var rsb: StyleBoxFlat = _make_style(
				Color(0.76, 0.14, 0.14, 0.98) if confirming_r else Color(0.42, 0.12, 0.14, 0.92),
				Color(1.0, 0.78, 0.28, 0.98) if confirming_r else Color(0.90, 0.34, 0.34, 0.85),
				9,
				2
			)
			btn_rst.add_theme_stylebox_override("normal", rsb)
			btn_rst.add_theme_stylebox_override("hover", rsb)
			btn_rst.add_theme_stylebox_override("pressed", rsb)
			btn_rst.pressed.connect(func(): _on_slot_reset_or_delete(captured_slot, "reset"))
			btn_vb.add_child(btn_rst)
		else:
			var btn_load := Button.new()
			btn_load.text = Loc.t("slot_btn_load")
			btn_load.custom_minimum_size = Vector2(142, 36)
			btn_load.focus_mode = Control.FOCUS_NONE
			btn_load.add_theme_font_size_override("font_size", 14)
			var lsb: StyleBoxFlat = _make_style(Color(0.08, 0.42, 0.74, 0.95), Color(0.40, 0.84, 1.0, 0.92), 9, 2)
			btn_load.add_theme_stylebox_override("normal", lsb)
			btn_load.add_theme_stylebox_override("hover", lsb)
			btn_load.add_theme_stylebox_override("pressed", lsb)
			btn_load.pressed.connect(func(): _on_slot_load(captured_slot))
			btn_vb.add_child(btn_load)

			var confirming_d: bool = (_confirm_action == "delete" and _confirm_slot == slot_i and _confirm_timer > 0.0)
			var btn_del := Button.new()
			btn_del.text = Loc.t("slot_btn_confirm") if confirming_d else Loc.t("slot_btn_delete")
			btn_del.custom_minimum_size = Vector2(142, 34)
			btn_del.focus_mode = Control.FOCUS_NONE
			btn_del.add_theme_font_size_override("font_size", 13)
			var dsb: StyleBoxFlat = _make_style(
				Color(0.76, 0.14, 0.14, 0.98) if confirming_d else Color(0.36, 0.10, 0.12, 0.90),
				Color(1.0, 0.78, 0.28, 0.98) if confirming_d else Color(0.84, 0.30, 0.30, 0.80),
				9,
				1
			)
			btn_del.add_theme_stylebox_override("normal", dsb)
			btn_del.add_theme_stylebox_override("hover", dsb)
			btn_del.add_theme_stylebox_override("pressed", dsb)
			btn_del.pressed.connect(func(): _on_slot_reset_or_delete(captured_slot, "delete"))
			btn_vb.add_child(btn_del)


func _on_slot_load(slot_idx: int) -> void:
	_confirm_action = ""
	_confirm_slot = 0
	_confirm_timer = 0.0
	if GameData.select_slot(slot_idx, false):
		_draft_color_idx = GameData.avatar_color_idx
		if _txt_callsign != null:
			_txt_callsign.text = GameData.player_name
		refresh_all()
		emit_signal("toast_requested", Loc.t("slot_loaded_toast") % [slot_idx, GameData.player_name])


func _on_slot_new_game(slot_idx: int) -> void:
	_confirm_action = ""
	_confirm_slot = 0
	_confirm_timer = 0.0
	GameData.start_new_slot_game(slot_idx, "OUTLAW %d" % slot_idx, slot_idx - 1)
	_draft_color_idx = GameData.avatar_color_idx
	if _txt_callsign != null:
		_txt_callsign.text = GameData.player_name
	refresh_all()
	emit_signal("toast_requested", Loc.t("slot_created_toast") % slot_idx)


func _on_slot_reset_or_delete(slot_idx: int, action_name: String) -> void:
	if _confirm_action == action_name and _confirm_slot == slot_idx and _confirm_timer > 0.0:
		_confirm_action = ""
		_confirm_slot = 0
		_confirm_timer = 0.0
		GameData.delete_slot(slot_idx)
		_draft_color_idx = GameData.avatar_color_idx
		if _txt_callsign != null:
			_txt_callsign.text = GameData.player_name
		refresh_all()
		emit_signal("toast_requested", Loc.t("slot_deleted_toast") % slot_idx)
		return
	_confirm_action = action_name
	_confirm_slot = slot_idx
	_confirm_timer = 3.5
	_rebuild_slots_list()
	emit_signal("toast_requested", Loc.t("slot_confirm_toast"))


func refresh_all() -> void:
	if _lbl_brand_sub == null:
		return

	_lbl_ver_pill.text = "v%s" % GameConfig.app_version
	_lbl_brand_sub.text = Loc.t("title_subtitle")

	# Active Profile Card
	var av_cols: Array[Color] = GameData.get_avatar_colors()
	var av_col: Color = av_cols[posmod(GameData.avatar_color_idx, av_cols.size())]
	_avatar_badge.add_theme_stylebox_override("panel", _make_style(av_col, Color(1.0, 0.98, 0.92, 0.92), 12, 2))
	var pname: String = GameData.player_name
	_lbl_avatar_char.text = pname.substr(0, 1).to_upper() if pname.length() > 0 else "O"
	_lbl_prof_name.text = pname
	_lbl_prof_slot.text = "%s %d" % [Loc.t("slot_word"), GameData.active_slot]
	_lbl_prof_rank.text = Loc.t(GameData.get_player_rank_key())

	var ch_num: int = GameData.get_story_chapter()
	var conq_z: int = GameData.get_total_conquered_zones()
	var pt_txt: String = GameData.format_playtime(GameData.total_playtime_sec)
	_lbl_prof_meta.text = "%s %02d  |  %d/48 %s  |  %s" % [
		Loc.t("slot_ch_short"), ch_num, conq_z, Loc.t("slot_zones_short"), pt_txt
	]
	_lbl_prof_cash.text = "LVL %d  |  RM %s" % [GameData.get_level(), _format_int(GameData.cash)]

	# Primary Action Buttons
	_btn_continue.text = Loc.t("title_btn_continue")
	if GameData.has_last_world_pos and GameData.last_world_zone != "":
		_lbl_continue_sub.text = Loc.t("title_resume_zone") % GameData.last_world_zone
	else:
		_lbl_continue_sub.text = Loc.t("title_resume_safehouse")

	_btn_garage.text = Loc.t("title_btn_garage")
	_btn_profile_slots.text = Loc.t("title_btn_profile_slots")

	var qr_on: bool = GameData.is_quick_resume_enabled()
	_btn_quick_resume.text = Loc.t("set_quick_resume_on") if qr_on else Loc.t("set_quick_resume_off")
	var qr_sb: StyleBoxFlat = _make_style(
		Color(0.08, 0.40, 0.24, 0.94) if qr_on else Color(0.10, 0.14, 0.22, 0.92),
		Color(0.32, 0.98, 0.56, 0.92) if qr_on else Color(0.38, 0.48, 0.62, 0.72),
		10,
		2
	)
	_btn_quick_resume.add_theme_stylebox_override("normal", qr_sb)
	_btn_quick_resume.add_theme_stylebox_override("hover", qr_sb)
	_btn_quick_resume.add_theme_stylebox_override("pressed", qr_sb)

	_btn_lang.text = Loc.t("lang_btn")
	if not _btn_update.disabled:
		_btn_update.text = Loc.t("upd_btn_check")
	_lbl_credit_bottom.text = Loc.t("title_credit_line") % GameConfig.CREATOR_NAME

	# Modal Texts & Career Stats
	_lbl_modal_title.text = Loc.t("prof_modal_title")
	_btn_modal_close.text = Loc.t("upd_btn_close")
	_btn_tab_profile.text = Loc.t("prof_tab_profile")
	_btn_tab_slots.text = Loc.t("prof_tab_slots")
	_lbl_callsign.text = Loc.t("prof_callsign_label")
	_txt_callsign.placeholder_text = Loc.t("prof_callsign_placeholder")
	_btn_save_profile.text = Loc.t("prof_btn_save")
	_lbl_color_pick.text = Loc.t("prof_color_label")
	_lbl_career_hdr.text = Loc.t("prof_career_header")
	_refresh_avatar_swatches()

	var stat_map: Dictionary = {
		"playtime": [Loc.t("career_playtime"), pt_txt],
		"distance": [Loc.t("career_distance"), "%.1f KM" % GameData.total_km_driven],
		"top_speed": [Loc.t("career_top_speed"), "%d KM/H" % int(round(GameData.top_speed_kmh))],
		"story": [Loc.t("career_story"), "%s %02d/12  |  %d/12 Boss" % [Loc.t("slot_ch_short"), ch_num, GameData.story_defeated_bosses.size()]],
		"turf": [Loc.t("career_turf"), "%d / 48 %s" % [conq_z, Loc.t("slot_zones_short")]],
		"garage": [Loc.t("career_garage"), "%d/16 %s  |  %d/40 %s" % [
			GameData.owned_cars.size(), Loc.t("slot_cars_short"), GameData.collected_crates.size(), Loc.t("slot_crates_short")
		]]
	}
	var stat_order: Array[String] = ["playtime", "distance", "top_speed", "story", "turf", "garage"]
	for sk: String in stat_order:
		if _career_val_labels.has(sk) and stat_map.has(sk):
			var pair: Dictionary = _career_val_labels[sk]
			var arr: Array = stat_map[sk]
			var lbl_k: Label = pair.get("key") as Label
			var lbl_v: Label = pair.get("val") as Label
			if lbl_k != null and arr.size() >= 1:
				lbl_k.text = str(arr[0])
			if lbl_v != null and arr.size() >= 2:
				lbl_v.text = str(arr[1])

	if _profile_overlay != null and _profile_overlay.visible and _modal_tab == 1:
		_rebuild_slots_list()
