extends Control

# Phase S1b — Modular Street Racing Storyline UI
# Owns:
#   1. Cinematic bottom Street Racing Dialog Overlay (Speaker badge, role, typing/paging, Skip/Next)
#   2. Floating Story NPC Interact Button (e.g., TALK TO VEX)
#   3. Non-blocking Chapter / Boss / Turf Conquest Banner
#   4. Tab STORY + 4-Zone Turf Control Builder for Mission Menu
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

const Loc = preload("res://scripts/utils/Loc.gd")

signal interact_pressed
signal dialog_finished(dialog_id: String)
signal dialog_state_changed(is_open: bool)
signal intro_action_selected(start_campaign: bool)

# Canonical 12-Chapter x 4-Act Campaign Metadata (48/48 Zones + 16 Vehicles)
const CHAPTER_META: Array[Dictionary] = [
	{
		"chapter": 1, "act": 1, "req_lvl": 1,
		"crew": "NEON ROOKIES", "boss": "RICO", "car_id": "mitsubishi_galant_1993",
		"car_name": "Mitsubishi Galant 1993 (Tuned)",
		"zones": ["S4", "S5", "N4", "S6"],
		"color": Color(0.18, 0.88, 0.98)
	},
	{
		"chapter": 2, "act": 1, "req_lvl": 3,
		"crew": "HARBOR DRIFT", "boss": "KIRA", "car_id": "nissan_silvia_s15",
		"car_name": "Nissan Silvia S15",
		"zones": ["S1", "S2", "S3", "N3"],
		"color": Color(0.96, 0.34, 0.72)
	},
	{
		"chapter": 3, "act": 1, "req_lvl": 6,
		"crew": "MIDNIGHT ROTARY", "boss": "REN", "car_id": "rx7_fd3s",
		"car_name": "Mazda RX-7 (FD3S)",
		"zones": ["S7", "S8", "N5", "N6"],
		"color": Color(0.98, 0.46, 0.16)
	},
	{
		"chapter": 4, "act": 2, "req_lvl": 8,
		"crew": "IRON HAULERS", "boss": "TORQUE", "car_id": "ford_f150_raptor_2010",
		"car_name": "Ford F-150 SVT Raptor",
		"zones": ["N1", "N2", "M1", "M2"],
		"color": Color(0.94, 0.74, 0.16)
	},
	{
		"chapter": 5, "act": 2, "req_lvl": 10,
		"crew": "HIGHWAY V8", "boss": "VEGA", "car_id": "ford_mustang_gt_2003",
		"car_name": "Ford Mustang GT '03",
		"zones": ["M3", "M4", "M5", "M6"],
		"color": Color(0.98, 0.28, 0.24)
	},
	{
		"chapter": 6, "act": 2, "req_lvl": 12,
		"crew": "CHROME OUTLAWS", "boss": "BRICK", "car_id": "hemi_cuda",
		"car_name": "Plymouth Hemi Cuda",
		"zones": ["M7", "M8", "H1", "H2"],
		"color": Color(0.84, 0.48, 0.98)
	},
	{
		"chapter": 7, "act": 3, "req_lvl": 14,
		"crew": "MIST RUNNERS", "boss": "SORA", "car_id": "subaru_impreza_wrx_sti",
		"car_name": "Subaru Impreza WRX STi",
		"zones": ["N7", "N8", "H3", "H4"],
		"color": Color(0.24, 0.64, 1.0)
	},
	{
		"chapter": 8, "act": 3, "req_lvl": 16,
		"crew": "ALPINE APEX", "boss": "KURO", "car_id": "evo9_mr",
		"car_name": "Mitsubishi Lancer Evo IX MR",
		"zones": ["H5", "H6", "H7", "H8"],
		"color": Color(0.98, 0.22, 0.34)
	},
	{
		"chapter": 9, "act": 3, "req_lvl": 18,
		"crew": "BAY SYNDICATE", "boss": "LUKAS", "car_id": "lotus_evora_s",
		"car_name": "Lotus Evora S",
		"zones": ["B1", "B2", "B3", "B4"],
		"color": Color(0.20, 0.94, 0.58)
	},
	{
		"chapter": 10, "act": 4, "req_lvl": 20,
		"crew": "SHOWDOWN KINGS", "boss": "DANTE", "car_id": "gtr_r34",
		"car_name": "Nissan Skyline GT-R (R34)",
		"zones": ["B5", "B6", "B7", "B8"],
		"color": Color(0.22, 0.78, 1.0)
	},
	{
		"chapter": 11, "act": 4, "req_lvl": 22,
		"crew": "APEX GUARD", "boss": "ZANE", "car_id": "gtr_r35",
		"car_name": "Murcielago LP640 / GT-R R35",
		"zones": ["P1", "P2", "P3", "P4"],
		"color": Color(1.0, 0.58, 0.12)
	},
	{
		"chapter": 12, "act": 4, "req_lvl": 24,
		"crew": "CROWN OF ASPHALT", "boss": "VIKTOR (APEX KING)", "car_id": "pagani_zonda_f",
		"car_name": "Pagani Zonda F",
		"zones": ["P5", "P6", "P7", "P8"],
		"color": Color(1.0, 0.84, 0.18)
	}
]

const ROLE_COLORS: Dictionary = {
	"vex": Color(0.20, 0.90, 0.98),
	"elena": Color(0.98, 0.36, 0.78),
	"vance": Color(0.32, 0.62, 1.0),
	"boss": Color(1.0, 0.30, 0.24),
	"crew": Color(0.98, 0.64, 0.16),
	"player": Color(0.30, 0.96, 0.56)
}

var _dialog_overlay: ColorRect
var _dialog_panel: PanelContainer
var _dialog_accent_bar: ColorRect
var _lbl_speaker: Label
var _lbl_role: Label
var _lbl_page: Label
var _lbl_body: Label
var _btn_skip: Button
var _btn_next: Button

var _dialog_open: bool = false
var _dialog_id: String = ""
var _dialog_lines: Array[Dictionary] = []
var _dialog_idx: int = 0
var _dialog_callback: Callable = Callable()

var _btn_interact: Button
var _interact_visible: bool = false
var _interact_pulse_t: float = 0.0

var _banner_panel: PanelContainer
var _lbl_banner_title: Label
var _lbl_banner_sub: Label
var _banner_timer: float = 0.0

# Phase P2: First-Time Story Intro Card Overlay
var _intro_overlay: ColorRect
var _lbl_intro_badge: Label
var _lbl_intro_title: Label
var _lbl_intro_b1: Label
var _lbl_intro_b2: Label
var _lbl_intro_b3: Label
var _btn_intro_start: Button
var _btn_intro_roam: Button
var _banner_total: float = 4.2


static func get_chapter_meta(chapter_num: int) -> Dictionary:
	var idx: int = clampi(chapter_num - 1, 0, CHAPTER_META.size() - 1)
	return CHAPTER_META[idx]


static func get_chapter_zone_ids(chapter_num: int) -> Array[String]:
	var meta: Dictionary = get_chapter_meta(chapter_num)
	var raw_arr: Array = meta.get("zones", [])
	var out: Array[String] = []
	for item: Variant in raw_arr:
		out.append(str(item))
	return out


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


func _ready() -> void:
	name = "StoryUI"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_banner()
	_build_interact_button()
	_build_dialog_overlay()
	_build_intro_overlay()


func _process(delta: float) -> void:
	if _interact_visible and _btn_interact != null and _btn_interact.visible:
		_interact_pulse_t += delta * 5.2
		var g: float = 0.88 + 0.12 * absf(sin(_interact_pulse_t))
		_btn_interact.modulate = Color(1.0, g, g, 1.0)

	if _banner_timer > 0.0 and _banner_panel != null:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_panel.visible = false
		elif _banner_timer < 0.75:
			_banner_panel.modulate.a = clampf(_banner_timer / 0.75, 0.0, 1.0)
		else:
			_banner_panel.modulate.a = 1.0


func is_dialog_open() -> bool:
	return _dialog_open


func is_intro_open() -> bool:
	return _intro_overlay != null and _intro_overlay.visible


func refresh_texts() -> void:
	if _btn_skip != null:
		_btn_skip.text = Loc.t("story_btn_skip")
	if _dialog_open:
		_render_current_dialog_line()
	_refresh_intro_texts()


# ==============================================================================
# 1. STREET RACING CINEMATIC DIALOG OVERLAY
# ==============================================================================
func _build_dialog_overlay() -> void:
	_dialog_overlay = ColorRect.new()
	_dialog_overlay.name = "StoryDialogOverlay"
	_dialog_overlay.visible = false
	_dialog_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog_overlay.offset_left = 0.0
	_dialog_overlay.offset_top = 0.0
	_dialog_overlay.offset_right = 0.0
	_dialog_overlay.offset_bottom = 0.0
	_dialog_overlay.color = Color(0.01, 0.02, 0.05, 0.42)
	_dialog_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dialog_overlay)

	_dialog_panel = PanelContainer.new()
	_dialog_panel.name = "DialogCard"
	_dialog_panel.anchor_left = 0.5
	_dialog_panel.anchor_right = 0.5
	_dialog_panel.anchor_top = 1.0
	_dialog_panel.anchor_bottom = 1.0
	_dialog_panel.offset_left = -430.0
	_dialog_panel.offset_right = 430.0
	_dialog_panel.offset_top = -238.0
	_dialog_panel.offset_bottom = -22.0
	_dialog_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dialog_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dialog_panel.add_theme_stylebox_override("panel", _make_style(
		Color(0.04, 0.07, 0.13, 0.96),
		Color(0.98, 0.54, 0.16, 0.92),
		14,
		2
	))
	_dialog_overlay.add_child(_dialog_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 0)
	_dialog_panel.add_child(hbox)

	_dialog_accent_bar = ColorRect.new()
	_dialog_accent_bar.custom_minimum_size = Vector2(9, 0)
	_dialog_accent_bar.color = Color(0.20, 0.90, 0.98)
	hbox.add_child(_dialog_accent_bar)

	var mg := MarginContainer.new()
	mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mg.add_theme_constant_override("margin_left", 20)
	mg.add_theme_constant_override("margin_top", 14)
	mg.add_theme_constant_override("margin_right", 20)
	mg.add_theme_constant_override("margin_bottom", 14)
	hbox.add_child(mg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	mg.add_child(vb)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vb.add_child(header)

	_lbl_speaker = Label.new()
	_lbl_speaker.text = "VEX"
	_lbl_speaker.add_theme_font_size_override("font_size", 21)
	_lbl_speaker.add_theme_color_override("font_color", Color(0.20, 0.90, 0.98))
	header.add_child(_lbl_speaker)

	_lbl_role = Label.new()
	_lbl_role.text = ""
	_lbl_role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_role.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_role.add_theme_font_size_override("font_size", 14)
	_lbl_role.add_theme_color_override("font_color", Color(0.68, 0.78, 0.90))
	header.add_child(_lbl_role)

	_lbl_page = Label.new()
	_lbl_page.text = "1/1"
	_lbl_page.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_page.add_theme_font_size_override("font_size", 14)
	_lbl_page.add_theme_color_override("font_color", Color(0.62, 0.72, 0.84))
	header.add_child(_lbl_page)

	_lbl_body = Label.new()
	_lbl_body.text = ""
	_lbl_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lbl_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_body.add_theme_font_size_override("font_size", 18)
	_lbl_body.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	vb.add_child(_lbl_body)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	vb.add_child(foot)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)

	_btn_skip = Button.new()
	_btn_skip.text = Loc.t("story_btn_skip")
	_btn_skip.custom_minimum_size = Vector2(118, 42)
	_btn_skip.focus_mode = Control.FOCUS_NONE
	_btn_skip.add_theme_font_size_override("font_size", 15)
	_btn_skip.pressed.connect(skip_dialog)
	foot.add_child(_btn_skip)

	_btn_next = Button.new()
	_btn_next.text = Loc.t("story_btn_next")
	_btn_next.custom_minimum_size = Vector2(170, 42)
	_btn_next.focus_mode = Control.FOCUS_NONE
	_btn_next.add_theme_font_size_override("font_size", 16)
	var next_sb: StyleBoxFlat = _make_style(Color(0.86, 0.42, 0.08, 0.96), Color(1.0, 0.80, 0.36, 0.96), 10, 2)
	_btn_next.add_theme_stylebox_override("normal", next_sb)
	_btn_next.add_theme_stylebox_override("hover", next_sb)
	_btn_next.add_theme_stylebox_override("pressed", next_sb)
	_btn_next.pressed.connect(advance_dialog)
	foot.add_child(_btn_next)


func show_dialog(lines: Array[Dictionary], dialog_id: String = "", on_done: Callable = Callable()) -> void:
	if lines.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	_dialog_lines = lines
	_dialog_id = dialog_id
	_dialog_idx = 0
	_dialog_callback = on_done
	_dialog_open = true
	_dialog_overlay.visible = true
	if _btn_interact != null:
		_btn_interact.visible = false
	_render_current_dialog_line()
	emit_signal("dialog_state_changed", true)


func show_preview_dialog() -> void:
	var demo_lines: Array[Dictionary] = [
		{
			"speaker": "VEX",
			"role_key": "story_role_vex",
			"role": "vex",
			"text_key": "story_demo_line_1"
		},
		{
			"speaker": "ELENA",
			"role_key": "story_role_elena",
			"role": "elena",
			"text_key": "story_demo_line_2"
		},
		{
			"speaker": "RICO",
			"role_key": "story_role_boss_ch1",
			"role": "boss",
			"text_key": "story_demo_line_3"
		}
	]
	show_dialog(demo_lines, "preview_demo", func():
		var meta: Dictionary = get_chapter_meta(GameData.get_story_chapter())
		show_banner(
			Loc.t("story_banner_chapter_fmt") % [int(meta["act"]), int(meta["chapter"]), str(meta["crew"])],
			Loc.t("story_banner_boss_fmt") % [str(meta["boss"]), str(meta["car_name"])],
			meta["color"],
			4.0
		)
	)


func _render_current_dialog_line() -> void:
	if _dialog_idx < 0 or _dialog_idx >= _dialog_lines.size():
		return
	var entry: Dictionary = _dialog_lines[_dialog_idx]
	var role_str: String = str(entry.get("role", "vex")).to_lower()
	var accent: Color = ROLE_COLORS[role_str] if ROLE_COLORS.has(role_str) else Color(0.98, 0.56, 0.16)
	if entry.has("color") and entry["color"] is Color:
		accent = entry["color"]

	var speaker_txt: String = str(entry.get("speaker", ""))
	if speaker_txt == "" and entry.has("speaker_key"):
		speaker_txt = Loc.t(str(entry["speaker_key"]))

	var role_txt: String = str(entry.get("role_text", ""))
	if role_txt == "" and entry.has("role_key"):
		role_txt = Loc.t(str(entry["role_key"]))

	var body_txt: String = str(entry.get("text", ""))
	if body_txt == "" and entry.has("text_key"):
		body_txt = Loc.t(str(entry["text_key"]))

	_dialog_accent_bar.color = accent
	_dialog_panel.add_theme_stylebox_override("panel", _make_style(
		Color(0.04, 0.07, 0.13, 0.96),
		Color(accent.r, accent.g, accent.b, 0.92),
		14,
		2
	))
	_lbl_speaker.text = speaker_txt
	_lbl_speaker.add_theme_color_override("font_color", accent)
	_lbl_role.text = ("|  " + role_txt) if role_txt != "" else ""
	_lbl_page.text = "%d / %d" % [_dialog_idx + 1, _dialog_lines.size()]
	_lbl_body.text = body_txt

	var is_last: bool = (_dialog_idx >= _dialog_lines.size() - 1)
	_btn_next.text = Loc.t("story_btn_done") if is_last else Loc.t("story_btn_next")
	_btn_skip.text = Loc.t("story_btn_skip")


func advance_dialog() -> void:
	if not _dialog_open:
		return
	_dialog_idx += 1
	if _dialog_idx >= _dialog_lines.size():
		_finish_dialog()
	else:
		_render_current_dialog_line()


func skip_dialog() -> void:
	if not _dialog_open:
		return
	_finish_dialog()


func _finish_dialog() -> void:
	var finished_id: String = _dialog_id
	var cb: Callable = _dialog_callback
	_dialog_open = false
	_dialog_id = ""
	_dialog_lines.clear()
	_dialog_callback = Callable()
	_dialog_overlay.visible = false
	emit_signal("dialog_state_changed", false)
	emit_signal("dialog_finished", finished_id)
	if cb.is_valid():
		cb.call()


# ==============================================================================
# 2. FLOATING STORY INTERACT BUTTON (TALK TO NPC / START BOSS MEET)
# ==============================================================================
func _build_interact_button() -> void:
	_btn_interact = Button.new()
	_btn_interact.name = "BtnStoryInteract"
	_btn_interact.visible = false
	_btn_interact.focus_mode = Control.FOCUS_NONE
	_btn_interact.anchor_left = 0.5
	_btn_interact.anchor_right = 0.5
	_btn_interact.anchor_top = 1.0
	_btn_interact.anchor_bottom = 1.0
	var btn_half_w: float = 250.0 if OS.has_feature("windows") else 205.0
	_btn_interact.offset_left = -btn_half_w
	_btn_interact.offset_right = btn_half_w
	_btn_interact.offset_top = -152.0
	_btn_interact.offset_bottom = -86.0
	_btn_interact.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_btn_interact.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_btn_interact.add_theme_font_size_override("font_size", 19)
	_btn_interact.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
	_btn_interact.pressed.connect(func(): emit_signal("interact_pressed"))
	add_child(_btn_interact)


func set_interact_prompt(show_btn: bool, label_text: String = "", accent_col: Color = Color(0.20, 0.88, 0.98)) -> void:
	_interact_visible = show_btn
	if _btn_interact == null:
		return
	if not show_btn:
		_btn_interact.visible = false
		return
	var raw_lbl: String = label_text if label_text != "" else Loc.t("story_btn_interact")
	_btn_interact.text = ("%s  [ENTER]" % raw_lbl) if OS.has_feature("windows") else raw_lbl
	var bg := Color(accent_col.r * 0.28, accent_col.g * 0.28, accent_col.b * 0.28, 0.95)
	var sb: StyleBoxFlat = _make_style(bg, Color(accent_col.r, accent_col.g, accent_col.b, 0.98), 14, 3)
	_btn_interact.add_theme_stylebox_override("normal", sb)
	_btn_interact.add_theme_stylebox_override("hover", sb)
	_btn_interact.add_theme_stylebox_override("pressed", sb)
	_btn_interact.visible = not _dialog_open


func set_interact_suppressed(suppressed: bool) -> void:
	if _btn_interact == null:
		return
	_btn_interact.visible = _interact_visible and (not suppressed) and (not _dialog_open)


func is_interact_visible() -> bool:
	return _btn_interact != null and _btn_interact.visible


func is_point_on_interact_button(pos: Vector2) -> bool:
	if _btn_interact == null or not _btn_interact.visible:
		return false
	return _btn_interact.get_global_rect().grow(8.0).has_point(pos)


# ==============================================================================
# 3. CHAPTER / BOSS / TURF CONQUEST CELEBRATION BANNER
# ==============================================================================
func _build_banner() -> void:
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "StoryBannerPanel"
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.anchor_top = 0.0
	_banner_panel.anchor_bottom = 0.0
	_banner_panel.offset_left = -310.0
	_banner_panel.offset_right = 310.0
	_banner_panel.offset_top = 86.0
	_banner_panel.offset_bottom = 164.0
	_banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner_panel.add_theme_stylebox_override("panel", _make_style(
		Color(0.05, 0.09, 0.16, 0.94),
		Color(1.0, 0.78, 0.18, 0.96),
		14,
		2
	))
	add_child(_banner_panel)

	var mg := MarginContainer.new()
	mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg.add_theme_constant_override("margin_left", 20)
	mg.add_theme_constant_override("margin_top", 10)
	mg.add_theme_constant_override("margin_right", 20)
	mg.add_theme_constant_override("margin_bottom", 10)
	_banner_panel.add_child(mg)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 3)
	mg.add_child(vb)

	_lbl_banner_title = Label.new()
	_lbl_banner_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_banner_title.add_theme_font_size_override("font_size", 21)
	_lbl_banner_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	vb.add_child(_lbl_banner_title)

	_lbl_banner_sub = Label.new()
	_lbl_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_banner_sub.add_theme_font_size_override("font_size", 14)
	_lbl_banner_sub.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	vb.add_child(_lbl_banner_sub)


func show_banner(title_txt: String, sub_txt: String, accent_col: Color = Color(1.0, 0.78, 0.18), duration_sec: float = 4.2) -> void:
	if _banner_panel == null:
		return
	_banner_panel.add_theme_stylebox_override("panel", _make_style(
		Color(0.04, 0.08, 0.15, 0.95),
		Color(accent_col.r, accent_col.g, accent_col.b, 0.96),
		14,
		2
	))
	_lbl_banner_title.text = title_txt
	_lbl_banner_title.add_theme_color_override("font_color", accent_col)
	_lbl_banner_sub.text = sub_txt
	_banner_total = maxf(duration_sec, 1.5)
	_banner_timer = _banner_total
	_banner_panel.modulate.a = 1.0
	_banner_panel.visible = true


# ==============================================================================
# 4. TAB STORY & 48-ZONE TURF CONTROL BUILDER (INSIDE MISSION MENU)
# ==============================================================================
func populate_story_tab(
	container: VBoxContainer,
	story_mgr: Node,
	player_xz: Vector2,
	on_set_gps: Callable,
	on_start_story: Callable,
	on_start_contract: Callable,
	on_preview_dialog: Callable
) -> void:
	var cur_ch: int = GameData.get_story_chapter()
	var meta: Dictionary = get_chapter_meta(cur_ch)
	var accent: Color = meta["color"]
	var ch_zones: Array[String] = get_chapter_zone_ids(cur_ch)
	var turf_sum: Dictionary = GameData.get_chapter_turf_summary(ch_zones)
	var conq_ch: int = int(turf_sum.get("conquered", 0))
	var tot_ch: int = int(turf_sum.get("total", 4))
	var avg_pct: int = int(turf_sum.get("avg_pct", 0))
	var total_48: int = GameData.get_total_conquered_zones()

	# A. Active Chapter & Turf Summary Card
	var header_card := PanelContainer.new()
	header_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_card.add_theme_stylebox_override("panel", _make_style(
		Color(0.07, 0.11, 0.20, 0.96),
		Color(accent.r, accent.g, accent.b, 0.92),
		12,
		2
	))
	container.add_child(header_card)

	var h_mg := MarginContainer.new()
	h_mg.add_theme_constant_override("margin_left", 14)
	h_mg.add_theme_constant_override("margin_top", 10)
	h_mg.add_theme_constant_override("margin_right", 14)
	h_mg.add_theme_constant_override("margin_bottom", 10)
	header_card.add_child(h_mg)

	var h_vb := VBoxContainer.new()
	h_vb.add_theme_constant_override("separation", 6)
	h_mg.add_child(h_vb)

	var top_line := HBoxContainer.new()
	h_vb.add_child(top_line)

	var lbl_ch := Label.new()
	lbl_ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_ch.text = Loc.t("story_ch_header") % [int(meta["act"]), cur_ch, str(meta["crew"])]
	lbl_ch.add_theme_font_size_override("font_size", 17)
	lbl_ch.add_theme_color_override("font_color", accent)
	top_line.add_child(lbl_ch)

	var lbl_world_prog := Label.new()
	lbl_world_prog.text = Loc.t("story_world_turf_badge") % [total_48, 48]
	lbl_world_prog.add_theme_font_size_override("font_size", 13)
	lbl_world_prog.add_theme_color_override("font_color", Color(0.98, 0.84, 0.36))
	top_line.add_child(lbl_world_prog)

	var lbl_boss := Label.new()
	var boss_state: String = Loc.t("story_boss_defeated") if GameData.is_boss_defeated("boss_ch%d" % cur_ch) else (Loc.t("story_boss_ready") if bool(turf_sum.get("ready", false)) else Loc.t("story_boss_locked"))
	lbl_boss.text = Loc.t("story_ch_boss_line") % [str(meta["boss"]), str(meta["car_name"]), boss_state]
	lbl_boss.add_theme_font_size_override("font_size", 13)
	lbl_boss.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	h_vb.add_child(lbl_boss)

	# Chapter Turf Progress Bar
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 10)
	h_vb.add_child(bar_row)

	var turf_bar := ProgressBar.new()
	turf_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	turf_bar.custom_minimum_size = Vector2(0, 18)
	turf_bar.min_value = 0.0
	turf_bar.max_value = 100.0
	turf_bar.value = float(avg_pct)
	turf_bar.show_percentage = false
	turf_bar.modulate = Color(0.22, 0.96, 0.56) if avg_pct >= 100 else accent
	bar_row.add_child(turf_bar)

	var lbl_bar := Label.new()
	lbl_bar.text = Loc.t("story_ch_turf_bar") % [conq_ch, tot_ch, avg_pct]
	lbl_bar.add_theme_font_size_override("font_size", 13)
	lbl_bar.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	bar_row.add_child(lbl_bar)

	# B. 2x2 Grid of Current Chapter's 4 Zones (Live Turf %)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	h_vb.add_child(grid)

	for zid: String in ch_zones:
		var pct: int = GameData.get_zone_turf(zid)
		var done_z: bool = pct >= 100
		var z_chip := PanelContainer.new()
		z_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var z_bd: Color = Color(0.20, 0.92, 0.52, 0.90) if done_z else Color(0.32, 0.42, 0.56, 0.75)
		z_chip.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.14, 0.92), z_bd, 8, 1))
		grid.add_child(z_chip)

		var z_mg := MarginContainer.new()
		z_mg.add_theme_constant_override("margin_left", 10)
		z_mg.add_theme_constant_override("margin_top", 5)
		z_mg.add_theme_constant_override("margin_right", 10)
		z_mg.add_theme_constant_override("margin_bottom", 5)
		z_chip.add_child(z_mg)

		var z_hb := HBoxContainer.new()
		z_hb.add_theme_constant_override("separation", 6)
		z_mg.add_child(z_hb)

		var z_name_key: String = "zone_%s" % zid.to_lower()
		var z_lbl := Label.new()
		z_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		z_lbl.clip_text = true
		z_lbl.text = "[%s] %s" % [zid, Loc.t(z_name_key)]
		z_lbl.add_theme_font_size_override("font_size", 12)
		z_lbl.add_theme_color_override("font_color", Color(0.38, 0.98, 0.66) if done_z else Color(0.84, 0.90, 0.96))
		z_hb.add_child(z_lbl)

		var z_pct := Label.new()
		z_pct.text = "100%" if done_z else ("%d%%" % pct)
		z_pct.add_theme_font_size_override("font_size", 12)
		z_pct.add_theme_color_override("font_color", Color(0.26, 0.98, 0.58) if done_z else Color(0.98, 0.78, 0.24))
		z_hb.add_child(z_pct)

	# C. Active Story Missions & Turf Contracts (from StoryManager in S1c+, or S1b Preview Card)
	var has_mgr_entries: bool = (story_mgr != null and story_mgr.has_method("get_story_tab_entries"))
	if has_mgr_entries:
		var entries_var: Variant = story_mgr.call("get_story_tab_entries")
		if typeof(entries_var) == TYPE_ARRAY:
			var entries: Array = entries_var as Array
			for item_v: Variant in entries:
				if typeof(item_v) == TYPE_DICTIONARY:
					_add_story_entry_row(container, item_v as Dictionary, player_xz, on_set_gps, on_start_story, on_start_contract)
	else:
		_add_s1b_preview_card(container, on_preview_dialog)

	# D. 12-Chapter Campaign Roadmap Overview (shows player's 72-hour progression ladder)
	var road_lbl := Label.new()
	road_lbl.text = Loc.t("story_roadmap_heading")
	road_lbl.add_theme_font_size_override("font_size", 14)
	road_lbl.add_theme_color_override("font_color", Color(0.70, 0.80, 0.92))
	container.add_child(road_lbl)

	for ch_d: Dictionary in CHAPTER_META:
		var c_num: int = int(ch_d["chapter"])
		var c_acc: Color = ch_d["color"]
		var is_cur: bool = (c_num == cur_ch)
		var is_done: bool = (c_num < cur_ch) or (c_num == 12 and GameData.story_completed_campaign)
		var c_row := PanelContainer.new()
		c_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bd_c: Color = c_acc if is_cur else (Color(0.20, 0.78, 0.44, 0.72) if is_done else Color(0.24, 0.30, 0.40, 0.55))
		c_row.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.15, 0.88), bd_c, 8, 2 if is_cur else 1))
		container.add_child(c_row)

		var cmg := MarginContainer.new()
		cmg.add_theme_constant_override("margin_left", 12)
		cmg.add_theme_constant_override("margin_top", 6)
		cmg.add_theme_constant_override("margin_right", 12)
		cmg.add_theme_constant_override("margin_bottom", 6)
		c_row.add_child(cmg)

		var chb := HBoxContainer.new()
		chb.add_theme_constant_override("separation", 8)
		cmg.add_child(chb)

		var st_tag: String = Loc.t("story_tag_done") if is_done else (Loc.t("story_tag_active") if is_cur else Loc.t("story_tag_locked"))
		var lbl_l := Label.new()
		lbl_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_l.text = "CH %02d  |  %s  —  %s (%s)" % [c_num, str(ch_d["crew"]), str(ch_d["boss"]), str(ch_d["car_name"])]
		lbl_l.add_theme_font_size_override("font_size", 13)
		lbl_l.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0) if (is_cur or is_done) else Color(0.58, 0.65, 0.74))
		chb.add_child(lbl_l)

		var lbl_r := Label.new()
		lbl_r.text = st_tag
		lbl_r.add_theme_font_size_override("font_size", 12)
		lbl_r.add_theme_color_override("font_color", Color(0.26, 0.98, 0.56) if is_done else (c_acc if is_cur else Color(0.54, 0.60, 0.68)))
		chb.add_child(lbl_r)


func _add_s1b_preview_card(container: VBoxContainer, on_preview_dialog: Callable) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_style(
		Color(0.10, 0.14, 0.22, 0.94),
		Color(0.98, 0.64, 0.16, 0.85),
		10,
		2
	))
	container.add_child(card)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 14)
	mg.add_theme_constant_override("margin_top", 10)
	mg.add_theme_constant_override("margin_right", 14)
	mg.add_theme_constant_override("margin_bottom", 10)
	card.add_child(mg)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	mg.add_child(hb)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	var lt := Label.new()
	lt.text = Loc.t("story_s1b_ready_title")
	lt.add_theme_font_size_override("font_size", 15)
	lt.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
	vb.add_child(lt)

	var ls := Label.new()
	ls.text = Loc.t("story_s1b_ready_desc")
	ls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ls.add_theme_font_size_override("font_size", 13)
	ls.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95))
	vb.add_child(ls)

	var btn := Button.new()
	btn.text = Loc.t("story_btn_test_dialog")
	btn.custom_minimum_size = Vector2(158, 42)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 14)
	var bsb: StyleBoxFlat = _make_style(Color(0.12, 0.46, 0.74, 0.95), Color(0.40, 0.84, 1.0, 0.95), 9, 2)
	btn.add_theme_stylebox_override("normal", bsb)
	btn.add_theme_stylebox_override("hover", bsb)
	btn.add_theme_stylebox_override("pressed", bsb)
	btn.pressed.connect(func():
		if on_preview_dialog.is_valid():
			on_preview_dialog.call()
	)
	hb.add_child(btn)


func _add_story_entry_row(
	container: VBoxContainer,
	entry: Dictionary,
	player_xz: Vector2,
	on_set_gps: Callable,
	on_start_story: Callable,
	on_start_contract: Callable
) -> void:
	var entry_id: String = str(entry.get("id", ""))
	var is_contract: bool = bool(entry.get("is_contract", false))
	var is_done: bool = bool(entry.get("completed", false))
	var is_locked: bool = bool(entry.get("locked", false))
	var title_str: String = str(entry.get("title", entry_id))
	var sub_str: String = str(entry.get("subtitle", ""))
	var raw_start: Variant = entry.get("start", Vector2.ZERO)
	var start_pos: Vector2 = raw_start if raw_start is Vector2 else Vector2.ZERO
	var raw_acc: Variant = entry.get("color", Color(0.98, 0.64, 0.16))
	var accent_c: Color = raw_acc if raw_acc is Color else Color(0.98, 0.64, 0.16)
	var dist_m: float = player_xz.distance_to(start_pos)
	var dist_txt: String = ("%dm" % int(round(dist_m))) if dist_m < 1000.0 else ("%.1f km" % (dist_m / 1000.0))

	var row_panel := PanelContainer.new()
	row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bd_col: Color = Color(0.24, 0.88, 0.52, 0.78) if is_done else (Color(0.45, 0.30, 0.34, 0.65) if is_locked else Color(accent_c.r, accent_c.g, accent_c.b, 0.85))
	row_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.12, 0.20, 0.94), bd_col, 10, 2))
	container.add_child(row_panel)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 12)
	mg.add_theme_constant_override("margin_top", 8)
	mg.add_theme_constant_override("margin_right", 12)
	mg.add_theme_constant_override("margin_bottom", 8)
	row_panel.add_child(mg)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	mg.add_child(hb)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var lt := Label.new()
	lt.text = title_str
	lt.add_theme_font_size_override("font_size", 15)
	lt.add_theme_color_override("font_color", Color(0.68, 0.96, 0.78) if is_done else (Color(0.64, 0.66, 0.72) if is_locked else Color(0.96, 0.98, 1.0)))
	vb.add_child(lt)

	var ls := Label.new()
	ls.text = "%s  |  %s" % [sub_str, dist_txt]
	ls.add_theme_font_size_override("font_size", 12)
	ls.add_theme_color_override("font_color", Color(0.96, 0.46, 0.44) if is_locked else Color(0.84, 0.90, 0.96))
	vb.add_child(ls)

	if not is_locked:
		var btn_gps := Button.new()
		btn_gps.text = Loc.t("ui_mis_btn_gps")
		btn_gps.custom_minimum_size = Vector2(88, 38)
		btn_gps.focus_mode = Control.FOCUS_NONE
		btn_gps.add_theme_font_size_override("font_size", 13)
		btn_gps.pressed.connect(func():
			if on_set_gps.is_valid():
				on_set_gps.call(start_pos, title_str, int(round(dist_m)))
		)
		hb.add_child(btn_gps)

		var btn_go := Button.new()
		btn_go.text = Loc.t("story_btn_replay") if is_done else Loc.t("ui_mis_btn_start")
		btn_go.custom_minimum_size = Vector2(106, 38)
		btn_go.focus_mode = Control.FOCUS_NONE
		btn_go.add_theme_font_size_override("font_size", 13)
		var gsb: StyleBoxFlat = _make_style(Color(0.10, 0.54, 0.30, 0.94), Color(0.45, 0.96, 0.65, 0.88), 8, 1)
		btn_go.add_theme_stylebox_override("normal", gsb)
		btn_go.add_theme_stylebox_override("hover", gsb)
		btn_go.add_theme_stylebox_override("pressed", gsb)
		btn_go.pressed.connect(func():
			if is_contract:
				if on_start_contract.is_valid():
					on_start_contract.call(entry_id)
			else:
				if on_start_story.is_valid():
					on_start_story.call(entry_id)
		)
		hb.add_child(btn_go)


# ==============================================================================
# 5. PHASE P2 — FIRST-TIME STORY INTRO CARD (NEW SLOT ONBOARDING)
# ==============================================================================
func _build_intro_overlay() -> void:
	_intro_overlay = ColorRect.new()
	_intro_overlay.name = "StoryIntroOverlay"
	_intro_overlay.visible = false
	_intro_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_overlay.offset_left = 0.0
	_intro_overlay.offset_top = 0.0
	_intro_overlay.offset_right = 0.0
	_intro_overlay.offset_bottom = 0.0
	_intro_overlay.color = Color(0.02, 0.03, 0.07, 0.78)
	_intro_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_intro_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 0)
	panel.add_theme_stylebox_override("panel", _make_style(
		Color(0.05, 0.08, 0.14, 0.97),
		Color(0.98, 0.54, 0.14, 0.96),
		16,
		3
	))
	center.add_child(panel)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 26)
	mg.add_theme_constant_override("margin_top", 20)
	mg.add_theme_constant_override("margin_right", 26)
	mg.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(mg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	mg.add_child(vb)

	_lbl_intro_badge = Label.new()
	_lbl_intro_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_intro_badge.add_theme_font_size_override("font_size", 13)
	_lbl_intro_badge.add_theme_color_override("font_color", Color(0.24, 0.90, 1.0))
	vb.add_child(_lbl_intro_badge)

	_lbl_intro_title = Label.new()
	_lbl_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_intro_title.add_theme_font_size_override("font_size", 26)
	_lbl_intro_title.add_theme_color_override("font_color", Color(0.98, 0.62, 0.16))
	_lbl_intro_title.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 1.0))
	_lbl_intro_title.add_theme_constant_override("outline_size", 3)
	vb.add_child(_lbl_intro_title)

	var info_box := PanelContainer.new()
	info_box.add_theme_stylebox_override("panel", _make_style(
		Color(0.08, 0.12, 0.21, 0.92),
		Color(0.30, 0.44, 0.64, 0.72),
		12,
		1
	))
	vb.add_child(info_box)

	var img := MarginContainer.new()
	img.add_theme_constant_override("margin_left", 16)
	img.add_theme_constant_override("margin_top", 12)
	img.add_theme_constant_override("margin_right", 16)
	img.add_theme_constant_override("margin_bottom", 12)
	info_box.add_child(img)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 9)
	img.add_child(ivb)

	_lbl_intro_b1 = Label.new()
	_lbl_intro_b1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_intro_b1.add_theme_font_size_override("font_size", 15)
	_lbl_intro_b1.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	ivb.add_child(_lbl_intro_b1)

	_lbl_intro_b2 = Label.new()
	_lbl_intro_b2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_intro_b2.add_theme_font_size_override("font_size", 15)
	_lbl_intro_b2.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	ivb.add_child(_lbl_intro_b2)

	_lbl_intro_b3 = Label.new()
	_lbl_intro_b3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_intro_b3.add_theme_font_size_override("font_size", 15)
	_lbl_intro_b3.add_theme_color_override("font_color", Color(0.42, 0.96, 0.72))
	ivb.add_child(_lbl_intro_b3)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	_btn_intro_roam = Button.new()
	_btn_intro_roam.custom_minimum_size = Vector2(210, 52)
	_btn_intro_roam.focus_mode = Control.FOCUS_NONE
	_btn_intro_roam.add_theme_font_size_override("font_size", 16)
	var rsb: StyleBoxFlat = _make_style(Color(0.14, 0.18, 0.28, 0.96), Color(0.44, 0.56, 0.72, 0.85), 12, 2)
	_btn_intro_roam.add_theme_stylebox_override("normal", rsb)
	_btn_intro_roam.add_theme_stylebox_override("hover", rsb)
	_btn_intro_roam.add_theme_stylebox_override("pressed", rsb)
	_btn_intro_roam.pressed.connect(func(): _on_intro_choice(false))
	btn_row.add_child(_btn_intro_roam)

	_btn_intro_start = Button.new()
	_btn_intro_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_intro_start.custom_minimum_size = Vector2(0, 52)
	_btn_intro_start.focus_mode = Control.FOCUS_NONE
	_btn_intro_start.add_theme_font_size_override("font_size", 19)
	_btn_intro_start.add_theme_color_override("font_color", Color(1.0, 0.99, 0.96))
	var ssb: StyleBoxFlat = _make_style(Color(0.92, 0.38, 0.08, 0.98), Color(1.0, 0.82, 0.40, 0.98), 12, 2)
	_btn_intro_start.add_theme_stylebox_override("normal", ssb)
	_btn_intro_start.add_theme_stylebox_override("hover", ssb)
	_btn_intro_start.add_theme_stylebox_override("pressed", ssb)
	_btn_intro_start.pressed.connect(func(): _on_intro_choice(true))
	btn_row.add_child(_btn_intro_start)

	_refresh_intro_texts()


func _refresh_intro_texts() -> void:
	if _lbl_intro_title == null:
		return
	_lbl_intro_badge.text = Loc.t("intro_card_badge")
	_lbl_intro_title.text = Loc.t("intro_card_title")
	_lbl_intro_b1.text = Loc.t("intro_card_b1")
	_lbl_intro_b2.text = Loc.t("intro_card_b2")
	_lbl_intro_b3.text = Loc.t("intro_card_b3")
	_btn_intro_start.text = Loc.t("intro_btn_start")
	_btn_intro_roam.text = Loc.t("intro_btn_roam")


func show_intro_card() -> void:
	if _intro_overlay == null:
		return
	_refresh_intro_texts()
	_intro_overlay.visible = true


func hide_intro_card() -> void:
	if _intro_overlay != null:
		_intro_overlay.visible = false


func _on_intro_choice(start_campaign: bool) -> void:
	hide_intro_card()
	emit_signal("intro_action_selected", start_campaign)
