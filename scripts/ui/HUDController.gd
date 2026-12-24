extends CanvasLayer
class_name HUDController

const Loc = preload("res://scripts/utils/Loc.gd")
const StoryUIScript = preload("res://scripts/story/StoryUI.gd")

enum SteerMode { BUTTONS, WHEEL, JOYSTICK, GYRO }

class U1VectorIcon extends Control:
	var icon_kind: String = "pause"
	var icon_color: Color = Color(0.95, 0.97, 1.0, 0.96)
	var show_dot: bool = false

	func set_show_dot(enabled: bool) -> void:
		if show_dot != enabled:
			show_dot = enabled
			queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		if icon_kind == "pause":
			draw_rect(Rect2(c.x - 7.5, c.y - 9.0, 5.0, 18.0), icon_color, true)
			draw_rect(Rect2(c.x + 2.5, c.y - 9.0, 5.0, 18.0), icon_color, true)
		elif icon_kind == "cam":
			draw_rect(Rect2(c.x - 11.0, c.y - 7.0, 15.0, 14.0), icon_color, true)
			var lens := PackedVector2Array([
				Vector2(c.x + 4.0, c.y - 2.5),
				Vector2(c.x + 11.5, c.y - 6.5),
				Vector2(c.x + 11.5, c.y + 6.5),
				Vector2(c.x + 4.0, c.y + 2.5)
			])
			draw_colored_polygon(lens, icon_color)
		elif icon_kind == "bell":
			draw_arc(Vector2(c.x, c.y - 2.0), 7.5, PI, TAU, 20, icon_color, 2.2, true)
			draw_line(Vector2(c.x - 7.5, c.y - 2.0), Vector2(c.x - 9.5, c.y + 5.5), icon_color, 2.2, true)
			draw_line(Vector2(c.x + 7.5, c.y - 2.0), Vector2(c.x + 9.5, c.y + 5.5), icon_color, 2.2, true)
			draw_line(Vector2(c.x - 10.5, c.y + 5.5), Vector2(c.x + 10.5, c.y + 5.5), icon_color, 2.2, true)
			draw_circle(Vector2(c.x, c.y - 10.5), 1.8, icon_color)
			draw_arc(Vector2(c.x, c.y + 6.2), 3.0, 0.0, PI, 12, icon_color, 2.0, true)
			if show_dot:
				draw_circle(Vector2(size.x - 9.0, 9.0), 5.5, Color(0.96, 0.24, 0.26, 1.0))
				draw_arc(Vector2(size.x - 9.0, 9.0), 5.5, 0.0, TAU, 18, Color(0.08, 0.11, 0.16, 0.95), 1.4, true)
		elif icon_kind == "more":
			draw_circle(Vector2(c.x - 8.5, c.y), 2.6, icon_color)
			draw_circle(Vector2(c.x, c.y), 2.6, icon_color)
			draw_circle(Vector2(c.x + 8.5, c.y), 2.6, icon_color)
		elif icon_kind == "headlight":
			# Headlight bulb D-housing (right) + 3 slanted beam rays (left)
			draw_arc(Vector2(c.x + 1.0, c.y), 8.5, -PI * 0.5, PI * 0.5, 18, icon_color, 2.2, true)
			draw_line(Vector2(c.x + 1.0, c.y - 8.5), Vector2(c.x + 1.0, c.y + 8.5), icon_color, 2.2, true)
			draw_line(Vector2(c.x - 3.5, c.y - 5.5), Vector2(c.x - 11.5, c.y - 3.5), icon_color, 2.0, true)
			draw_line(Vector2(c.x - 3.5, c.y), Vector2(c.x - 11.5, c.y + 1.5), icon_color, 2.0, true)
			draw_line(Vector2(c.x - 3.5, c.y + 5.5), Vector2(c.x - 11.5, c.y + 6.8), icon_color, 2.0, true)
		elif icon_kind == "wrench":
			# Angled wrench tool
			draw_line(Vector2(c.x - 8.5, c.y + 8.5), Vector2(c.x + 4.0, c.y - 4.0), icon_color, 3.6, true)
			draw_arc(Vector2(c.x + 6.5, c.y - 6.5), 5.6, 0.35, TAU - 1.15, 16, icon_color, 2.6, true)
			draw_circle(Vector2(c.x - 8.5, c.y + 8.5), 2.4, icon_color)
		elif icon_kind == "wheel_badge":
			var r: float = minf(size.x, size.y) * 0.36
			draw_arc(c, r, 0.0, TAU, 32, icon_color, 3.2, true)
			draw_circle(c, r * 0.24, icon_color)
			draw_line(c + Vector2(-r * 0.92, 0.0), c + Vector2(r * 0.92, 0.0), icon_color, 3.0, true)
			draw_line(c, c + Vector2(0.0, r * 0.92), icon_color, 3.0, true)
		elif icon_kind == "arrow_left":
			var tri_l := PackedVector2Array([
				Vector2(c.x - 10.0, c.y),
				Vector2(c.x + 8.0, c.y - 12.0),
				Vector2(c.x + 8.0, c.y + 12.0)
			])
			draw_colored_polygon(tri_l, icon_color)
		elif icon_kind == "arrow_right":
			var tri_r := PackedVector2Array([
				Vector2(c.x + 10.0, c.y),
				Vector2(c.x - 8.0, c.y - 12.0),
				Vector2(c.x - 8.0, c.y + 12.0)
			])
			draw_colored_polygon(tri_r, icon_color)
		elif icon_kind == "pedal_gas":
			# Clean vertical grip slats directly inside translucent pedal (no double box)
			var pw: float = minf(size.x * 0.64, 64.0)
			var ph: float = minf(size.y * 0.76, 138.0)
			var rx: float = c.x - pw * 0.5
			var ry: float = c.y - ph * 0.5
			var slat_col := Color(icon_color.r, icon_color.g, icon_color.b, 0.78)
			for i: int in range(4):
				var sx: float = rx + pw * (0.14 + float(i) * 0.24)
				draw_line(Vector2(sx, ry + 8.0), Vector2(sx, ry + ph * 0.41), slat_col, 3.6, true)
				draw_line(Vector2(sx, ry + ph * 0.59), Vector2(sx, ry + ph - 8.0), slat_col, 3.6, true)
			# Subtle center pedal emblem
			draw_line(Vector2(c.x - 10.0, c.y), Vector2(c.x + 10.0, c.y), Color(icon_color.r, icon_color.g, icon_color.b, 0.55), 2.2, true)
		elif icon_kind == "pedal_brake":
			# Angled brake shoe silhouette with side bracket lines
			draw_line(Vector2(c.x - 24.0, c.y - 16.0), Vector2(c.x - 24.0, c.y + 16.0), icon_color, 2.4, true)
			draw_line(Vector2(c.x + 24.0, c.y - 16.0), Vector2(c.x + 24.0, c.y + 16.0), icon_color, 2.4, true)
			var shoe := PackedVector2Array([
				Vector2(c.x - 14.0, c.y + 14.0),
				Vector2(c.x + 14.0, c.y + 14.0),
				Vector2(c.x + 14.0, c.y - 12.0),
				Vector2(c.x + 6.0, c.y - 12.0),
				Vector2(c.x + 2.0, c.y + 2.0),
				Vector2(c.x - 14.0, c.y + 6.0)
			])
			draw_colored_polygon(shoe, Color(icon_color.r, icon_color.g, icon_color.b, 0.82))
		elif icon_kind == "pedal_hb":
			# Angled handbrake lever / drift brake triangle
			var hb_poly := PackedVector2Array([
				Vector2(c.x - 16.0, c.y + 10.0),
				Vector2(c.x + 16.0, c.y + 10.0),
				Vector2(c.x + 10.0, c.y - 12.0)
			])
			draw_polyline(PackedVector2Array([hb_poly[0], hb_poly[1], hb_poly[2], hb_poly[0]]), icon_color, 2.6, true)
			draw_line(Vector2(c.x - 18.0, c.y + 15.0), Vector2(c.x + 18.0, c.y + 15.0), icon_color, 2.2, true)


class U2CarWireframe extends Control:
	var health_pct: float = 100.0
	var headlights_on: bool = false
	var braking_on: bool = false
	var pulse_t: float = 0.0

	func set_state(hp: float, lights_on: bool, is_braking: bool, delta: float) -> void:
		var changed: bool = absf(hp - health_pct) > 0.4 or lights_on != headlights_on or is_braking != braking_on
		health_pct = hp
		headlights_on = lights_on
		braking_on = is_braking
		if hp <= 25.0:
			pulse_t += delta * 6.0
			changed = true
		if changed:
			queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var body_col := Color(0.34, 0.90, 1.0, 0.95)
		if health_pct <= 0.0:
			body_col = Color(1.0, 0.24, 0.22, 0.98)
		elif health_pct <= 25.0:
			var a: float = 0.72 + 0.28 * absf(sin(pulse_t))
			body_col = Color(1.0, 0.50, 0.16, a)
		elif health_pct <= 59.0:
			body_col = Color(0.98, 0.82, 0.24, 0.96)

		var tire_col: Color = Color(0.98, 0.78, 0.34, 0.92) if health_pct > 25.0 else body_col
		var half_l: float = 46.0
		var half_w: float = 17.5

		# 4 Tires (top-down horizontal orientation: front = right, rear = left)
		var wheel_rects: Array[Rect2] = [
			Rect2(c.x + 16.0, c.y - half_w - 4.0, 16.0, 5.0),
			Rect2(c.x + 16.0, c.y + half_w - 1.0, 16.0, 5.0),
			Rect2(c.x - 32.0, c.y - half_w - 4.0, 16.0, 5.0),
			Rect2(c.x - 32.0, c.y + half_w - 1.0, 16.0, 5.0)
		]
		for wr: Rect2 in wheel_rects:
			draw_rect(wr, Color(tire_col.r, tire_col.g, tire_col.b, 0.28), true)
			draw_rect(wr, tire_col, false, 1.6)

		# Outer Sedan Body Contour
		var hull := PackedVector2Array([
			Vector2(c.x - half_l + 4.0, c.y - half_w + 3.0),
			Vector2(c.x + half_l - 8.0, c.y - half_w + 2.0),
			Vector2(c.x + half_l, c.y - half_w + 7.0),
			Vector2(c.x + half_l, c.y + half_w - 7.0),
			Vector2(c.x + half_l - 8.0, c.y + half_w - 2.0),
			Vector2(c.x - half_l + 4.0, c.y + half_w - 3.0),
			Vector2(c.x - half_l, c.y + half_w - 7.0),
			Vector2(c.x - half_l, c.y - half_w + 7.0),
			Vector2(c.x - half_l + 4.0, c.y - half_w + 3.0)
		])
		draw_colored_polygon(hull, Color(body_col.r, body_col.g, body_col.b, 0.10))
		draw_polyline(hull, body_col, 2.0, true)

		# Cabin / Roof & Windshields
		var cabin := PackedVector2Array([
			Vector2(c.x - 22.0, c.y - 11.5),
			Vector2(c.x + 14.0, c.y - 11.5),
			Vector2(c.x + 24.0, c.y - 9.0),
			Vector2(c.x + 24.0, c.y + 9.0),
			Vector2(c.x + 14.0, c.y + 11.5),
			Vector2(c.x - 22.0, c.y + 11.5),
			Vector2(c.x - 30.0, c.y + 9.0),
			Vector2(c.x - 30.0, c.y - 9.0),
			Vector2(c.x - 22.0, c.y - 11.5)
		])
		draw_polyline(cabin, Color(body_col.r, body_col.g, body_col.b, 0.80), 1.5, true)
		draw_line(Vector2(c.x + 12.0, c.y - 11.0), Vector2(c.x + 12.0, c.y + 11.0), Color(body_col.r, body_col.g, body_col.b, 0.55), 1.3, true)
		draw_line(Vector2(c.x - 16.0, c.y - 11.0), Vector2(c.x - 16.0, c.y + 11.0), Color(body_col.r, body_col.g, body_col.b, 0.55), 1.3, true)

		# Headlight Glow (front = right)
		if headlights_on:
			var hl_col := Color(0.98, 0.94, 0.56, 0.95)
			draw_line(Vector2(c.x + half_l, c.y - 10.0), Vector2(c.x + half_l + 7.0, c.y - 12.0), hl_col, 2.4, true)
			draw_line(Vector2(c.x + half_l, c.y + 10.0), Vector2(c.x + half_l + 7.0, c.y + 12.0), hl_col, 2.4, true)

		# Brake Light Glow (rear = left)
		if braking_on:
			var br_col := Color(1.0, 0.22, 0.18, 0.95)
			draw_line(Vector2(c.x - half_l, c.y - 11.0), Vector2(c.x - half_l, c.y - 5.0), br_col, 3.0, true)
			draw_line(Vector2(c.x - half_l, c.y + 5.0), Vector2(c.x - half_l, c.y + 11.0), br_col, 3.0, true)

const JOY_RING_DIAMETER: float = 190.0
const JOY_RING_RADIUS: float = 95.0
const JOY_MAX_TRAVEL: float = 74.0
const JOY_KNOB_DIAMETER: float = 68.0
const JOY_KNOB_RADIUS: float = 34.0
const JOY_CENTER_DOT_DIAMETER: float = 14.0
const JOY_DEADZONE_RATIO: float = 0.08
const JOY_REST_ALPHA: float = 0.42
const JOY_ACTIVE_ALPHA: float = 0.96
const JOY_REV_PULL_RATIO: float = 0.52
const JOY_REV_RELEASE_RATIO: float = 0.38
const JOY_REV_MAX_ENTER_KMH: float = 28.0
const JOY_REV_VISUAL_DEADZONE_PX: float = 18.0
const MIN_JOY_SAFE_LEFT: float = 76.0
const JOY_REST_PAD_X: float = 22.0

const HOTFIX_LOC_EN: Dictionary = {
	"hud_ctrl_joy": "CTRL: JOYSTICK",
	"set_title": "GAME SETTINGS",
	"set_tab_controls": "CONTROLS",
	"set_tab_world": "GRAPHICS & WORLD",
	"set_ctrl_label": "Control Mode",
	"set_ctrl_btn": "BUTTONS",
	"set_ctrl_wheel": "WHEEL",
	"set_ctrl_joy": "JOYSTICK",
	"set_ctrl_gyro": "GYRO",
	"set_accel_label": "Acceleration",
	"set_accel_manual": "MANUAL",
	"set_accel_auto": "AUTO",
	"hud_pedal_gas_auto": "GAS\nAUTO",
	"hud_btn_exit_car": "EXIT",
	"hud_btn_enter_car": "ENTER",
	"hud_btn_jump": "JUMP",
	"hud_btn_sprint": "RUN",
	"hud_toast_on_foot": "On Foot — Drag right screen to look 360",
	"hud_toast_in_car": "Entered vehicle",
	"hud_toast_exit_slow": "Slow down below 22 km/h to exit vehicle.",
	"hud_toast_exit_race": "Cannot exit vehicle during a race!",
	"hud_toast_too_far_car": "Move closer to your vehicle to enter.",
	"hud_toast_char_reset": "Returned beside your vehicle."
}

const HOTFIX_LOC_MS: Dictionary = {
	"hud_ctrl_joy": "KAWAL: JOYSTICK",
	"set_title": "TETAPAN PERMAINAN",
	"set_tab_controls": "KAWALAN",
	"set_tab_world": "GRAFIK & DUNIA",
	"set_ctrl_label": "Mod Kawalan",
	"set_ctrl_btn": "BUTANG",
	"set_ctrl_wheel": "STERENG",
	"set_ctrl_joy": "JOYSTICK",
	"set_ctrl_gyro": "GYRO",
	"set_accel_label": "Pecutan",
	"set_accel_manual": "MANUAL",
	"set_accel_auto": "AUTO",
	"hud_pedal_gas_auto": "GAS\nAUTO",
	"hud_btn_exit_car": "KELUAR",
	"hud_btn_enter_car": "MASUK",
	"hud_btn_jump": "LOMPAT",
	"hud_btn_sprint": "LARI",
	"hud_toast_on_foot": "Jalan Kaki — Seret skrin kanan untuk pusing kamera 360",
	"hud_toast_in_car": "Masuk semula ke dalam kenderaan",
	"hud_toast_exit_slow": "Perlahankan kenderaan bawah 22 km/j untuk keluar.",
	"hud_toast_exit_race": "Tidak boleh keluar kereta semasa perlumbaan!",
	"hud_toast_too_far_car": "Dekati kenderaan anda untuk masuk semula.",
	"hud_toast_char_reset": "Kembali ke sebelah kenderaan anda."
}

const DRIVE_EARN_METERS: float = 1000.0
const DRIVE_EARN_CASH: int = 10
const MILESTONE_5KM_BONUS: int = 250
const NEAR_MISS_BASE_CASH: int = 45
const CLEAN_STREAK_BASE_CASH: int = 120
const CLEAN_STREAK_INTERVAL: float = 15.0
const DIAG_ENTRY_TAPS: int = 7
const DIAG_KEY_SALT: String = "AO_632_K9x#7mQ2"
const DIAG_HASH_ROUNDS: int = 64
const DIAG_KEY_DIGEST: String = "4dc54a2c2143dfbddd774e02dfb22c44f9cd66f87a277ee2812c91d948d0bd29"
const DIAG_MAX_ATTEMPTS: int = 3
const DIAG_LOCKOUT_MS: int = 60000

var car: CarPhysics
var car_visuals: CarVisuals
var car_audio: CarAudio
var follow_cam: FollowCamera
var player_char: CharacterBody3D = null
var is_on_foot: bool = false
var wanted_sys: WantedSystem
var mission_mgr: MissionManager
var story_mgr: Node = null
var _story_ui: Control = null
var steer_mode: int = SteerMode.BUTTONS
var auto_accel_enabled: bool = false

var _active_touches: Dictionary = {}
var _mouse_action: String = ""
var _wheel_touch_id: int = -1
var _wheel_steer_val: float = 0.0
var _joy_touch_id: int = -1
var _joy_steer_val: float = 0.0
var _joy_active: bool = false
var _joy_in_center: bool = true
var _joy_reverse_active: bool = false
var _joy_visual_state: int = 0 # 0=idle/center, 1=steer, 2=reverse
var _joy_layout_ready: bool = false
var _joy_touch_origin_x: float = 0.0
var _joy_touch_origin_y: float = 0.0
var _joy_knob_offset_x: float = 0.0
var _joy_knob_offset_y: float = 0.0
var _joy_ring_center_local: Vector2 = Vector2(117.0, 220.0)
var _safe_left_vp: float = 0.0
var _safe_right_vp: float = 0.0
var _joy_move_vec: Vector2 = Vector2.ZERO
var _cam_drag_touch_id: int = -1
var _cam_drag_last_pos: Vector2 = Vector2.ZERO
var _cam_mouse_dragging: bool = false
var _foot_sprint_active: bool = false
var _foot_jump_queued: bool = false
var _btn_exit_car: Button
var _on_foot_box: Control
var _pad_foot_jump: Panel
var _lbl_foot_jump: Label
var _pad_foot_sprint: Panel
var _lbl_foot_sprint: Label
var _btn_enter_car: Button
var _joy_track_rail: Panel
var _joy_lbl_l: Label
var _joy_lbl_r: Label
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

# Patch 6.32: Silent Diagnostics Entry, Layered Digest Auth & Session-Only Panel
static var _diag_failed_attempts: int = 0
static var _diag_lockout_until_msec: int = 0

var _diag_tap_count: int = 0
var _diag_tap_reset_timer: float = 0.0
var _diag_tap_debounce: float = 0.0
var _diag_last_lock_sec: int = -1

var _diag_auth_overlay: ColorRect
var _lbl_diag_auth_title: Label
var _lbl_diag_auth_prompt: Label
var _txt_diag_key: LineEdit
var _lbl_diag_auth_status: Label
var _btn_diag_cancel: Button
var _btn_diag_verify: Button

var _diag_overlay: ColorRect
var _lbl_diag_title: Label
var _btn_diag_credit: Button
var _btn_diag_add_lvl: Button
var _btn_diag_max_lvl: Button
var _btn_diag_story_next: Button
var _btn_diag_story_reset: Button
var _btn_diag_story_demo: Button
var _btn_diag_chassis: Button
var _btn_diag_patrol: Button
var _btn_diag_boost: Button
var _btn_diag_restore: Button
var _btn_diag_reset_save: Button
var _btn_diag_close: Button
var _lbl_diag_status: Label
var _diag_reset_confirm_timer: float = 0.0
var _diag_style_add_lvl: StyleBoxFlat
var _diag_style_max_lvl: StyleBoxFlat
var _diag_style_story: StyleBoxFlat
var _diag_style_reset_idle: StyleBoxFlat
var _diag_style_reset_confirm: StyleBoxFlat

var btn_pay_fine: Button
var lbl_lang_row: Label
var btn_lang_en: Button
var btn_lang_ms: Button
var lbl_ctrl_row: Label
var _btn_ctrl_modes: Array[Button] = []
var lbl_accel_row: Label
var btn_accel_manual: Button
var btn_accel_auto: Button
var _settings_active_tab: int = 0 # 0 = Controls, 1 = Graphics & World
var _btn_set_tab_ctrl: Button
var _btn_set_tab_world: Button

# Patch 6.33: Floating MLBB-Style Horizontal Steering Joystick
var _joy_zone: Control
var _joy_ring: Panel
var _joy_center_dot: Panel
var _joy_knob: Panel
var _joy_lbl_rev: Label
var _joy_dot_style_center: StyleBoxFlat
var _joy_dot_style_active: StyleBoxFlat
var _joy_dot_style_reverse: StyleBoxFlat
var _joy_knob_style_idle: StyleBoxFlat
var _joy_knob_style_active: StyleBoxFlat
var _joy_knob_style_reverse: StyleBoxFlat

# Patch 6.27b: AI Race HUD, Difficulty Setup Modal & Full Mission Menu
var _gps_preview_target: Vector2 = Vector2.INF
var _race_badge_panel: PanelContainer
var _lbl_race_badge: Label
var _lbl_race_countdown: Label
var _race_go_flash_timer: float = 0.0
var _last_countdown_shown: int = 0

var _race_setup_overlay: ColorRect
var _lbl_rs_title: Label
var _lbl_rs_name: Label
var _lbl_rs_cat: Label
var _lbl_rs_rule: Label
var _btn_rs_diffs: Array[Button] = []
var _btn_rs_start: Button
var _btn_rs_cancel: Button
var _pending_race_def: Dictionary = {}
var _selected_race_diff: int = 1

var _mission_menu_overlay: ColorRect
var _lbl_mm_title: Label
var _btn_mm_close: Button
var _btn_mm_tabs: Array[Button] = []
var _mm_list_vbox: VBoxContainer
var _mm_active_tab: int = 0 # 0=All, 1=Official, 2=Illegal, 3=Contracts

# Patch 6.28a: Coastal Safehouse Garage Shortcut & Night Rest Modal
var _left_safehouse_pad: bool = false
var _safehouse_prompt_cd: float = 0.0
var _safehouse_overlay: ColorRect
var _lbl_home_title: Label
var _lbl_home_sub: Label
var _btn_home_garage: Button
var _btn_home_night: Button
var _btn_home_close: Button
var _btn_home_save: Button
var _lbl_set_save_row: Label
var _btn_set_save_now: Button
var _btn_set_quick_resume: Button
var _intro_checked_this_load: bool = false
var _mission_btn_pulse_t: float = 0.0

# Patch 6.28b: Spontaneous Highway Race Challenge Pop-up Button
var _btn_spont_challenge: Button
var _spont_available: bool = false
var _spont_info: Dictionary = {}
var _spont_pulse_t: float = 0.0

# Fasa D2: Vehicle Totalled (0% HP) Emergency Repair & Anti-Softlock Free Tow Overlay
var _totalled_overlay: ColorRect
var _lbl_tot_title: Label
var _lbl_tot_sub: Label
var _lbl_tot_warn: Label
var _lbl_tot_cash: Label
var _btn_tot_repair: Button
var _btn_tot_tow: Button
var _totalled_coast_timer: float = 0.0
var _totalled_wait_ready: bool = false

# Fasa W2: Windows Desktop Compact NOS Pill & Keybind Hint Strip
var _desk_nos_panel: PanelContainer
var _desk_nos_lbl: Label
var _desk_nos_bar: ProgressBar
var _desk_hint_panel: PanelContainer
var _desk_hint_lbl: Label

# Fasa U1: Modern Top HUD (Circular Minimap, RM Pill, 4 Circular Icons, Dropdown, Speed Pill & GPS Bar)
var _u1_cash_pill: PanelContainer
var _u1_cash_lbl: Label
var _u1_top_row: HBoxContainer
var _u1_btn_pause: Button
var _u1_btn_cam: Button
var _u1_btn_bell: Button
var _u1_bell_icon: U1VectorIcon
var _u1_btn_more: Button
var _u1_speed_pill: PanelContainer
var _u1_speed_lbl: Label
var _u1_gear_lbl: Label
var _u1_unit_lbl: Label
var _u1_rpm_bar: ProgressBar
var _u1_gps_bar: PanelContainer
var _u1_gps_badge_lbl: Label
var _u1_gps_zone_lbl: Label
var _u1_gps_dist_lbl: Label
var _u1_status_pill: PanelContainer
var _u1_status_lbl: Label
var _u1_dropdown_backdrop: Control
var _u1_dropdown_panel: PanelContainer
var _u1_dd_map: Button
var _u1_dd_garage: Button
var _u1_dd_trans: Button
var _u1_dd_ctrl: Button
var _u1_dd_reset: Button
var _active_mission_target: Vector2 = Vector2.INF
var _u1_zone_code_timer: float = 0.0

# Fasa U2: Modern Bottom HUD (Headlight, Wrench, Wireframe HP, Teal Auto Pill & Translucent Pedals)
var _u2_left_utils: Control
var _u2_btn_headlight: Button
var _u2_headlight_icon: U1VectorIcon
var _u2_btn_wrench: Button
var _u2_car_wireframe: U2CarWireframe
var _u2_btn_auto: Button
var _u2_steer_center_badge: Panel
var _u2_wheel_icon: U1VectorIcon
var _u2_gas_icon: U1VectorIcon
var _u2_brake_icon: U1VectorIcon
var _u2_hb_icon: U1VectorIcon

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
	_left_safehouse_pad = false
	_safehouse_prompt_cd = 1.5
	_totalled_coast_timer = 0.0
	_totalled_wait_ready = false
	if _totalled_overlay != null:
		_totalled_overlay.visible = false
	if car != null:
		follow_cam = car.get_node_or_null("CameraPivot") as FollowCamera
		car_visuals = car.get_node_or_null("VisualRoot") as CarVisuals
		car_audio = car.get_node_or_null("CarAudio") as CarAudio
		if car_audio == null:
			for ch: Node in car.get_children():
				if ch is CarAudio:
					car_audio = ch as CarAudio
					break
		minimap.bind_vehicle(car)
		world_map_canvas.target_car = car
		car.gear_changed.connect(_on_gear_changed)
		car.drift_updated.connect(_on_drift_updated)
		car.airtime_landed.connect(_on_airtime_landed)
		car.vehicle_impacted.connect(_on_vehicle_impacted)
		if car.has_signal("vehicle_totalled") and not car.is_connected("vehicle_totalled", _on_vehicle_totalled):
			car.connect("vehicle_totalled", _on_vehicle_totalled)
		if car.has_signal("vehicle_repaired") and not car.is_connected("vehicle_repaired", _on_vehicle_repaired):
			car.connect("vehicle_repaired", _on_vehicle_repaired)
		_refresh_transmission_ui()
		if follow_cam != null:
			var c_lbl: String = follow_cam.get_mode_label()
			btn_cam.text = ("%s [C]" % c_lbl) if _is_desktop_mode() else c_lbl
		_refresh_u2_headlight_ui()


func bind_player_character(target_char: CharacterBody3D) -> void:
	player_char = target_char
	if player_char != null and player_char.has_signal("knocked_down"):
		if not player_char.is_connected("knocked_down", _on_player_char_knocked_down):
			player_char.connect("knocked_down", _on_player_char_knocked_down)
	is_on_foot = false
	_refresh_on_foot_ui_visibility()


func _on_player_char_knocked_down(impact_kmh: float) -> void:
	_foot_jump_queued = false
	if follow_cam != null:
		follow_cam.add_camera_shake(clampf(impact_kmh / 55.0, 0.45, 1.0))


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
		mission_mgr.race_setup_requested.connect(_on_race_setup_requested)
		mission_mgr.race_hud_updated.connect(_on_race_hud_updated)
		mission_mgr.spontaneous_challenge_changed.connect(_on_spontaneous_challenge_changed)


func bind_story_manager(target_story: Node) -> void:
	story_mgr = target_story
	if story_mgr == null:
		return
	if story_mgr.has_signal("story_state_changed") and not story_mgr.is_connected("story_state_changed", _on_mission_state_changed):
		story_mgr.connect("story_state_changed", _on_mission_state_changed)
	if story_mgr.has_signal("story_announcement") and not story_mgr.is_connected("story_announcement", _show_toast):
		story_mgr.connect("story_announcement", _show_toast)
	if story_mgr.has_signal("race_hud_updated") and not story_mgr.is_connected("race_hud_updated", _on_race_hud_updated):
		story_mgr.connect("race_hud_updated", _on_race_hud_updated)
	if story_mgr.has_signal("dialog_requested") and not story_mgr.is_connected("dialog_requested", _on_story_dialog_requested):
		story_mgr.connect("dialog_requested", _on_story_dialog_requested)
	if story_mgr.has_signal("interact_prompt_changed") and not story_mgr.is_connected("interact_prompt_changed", _on_story_interact_prompt_changed):
		story_mgr.connect("interact_prompt_changed", _on_story_interact_prompt_changed)
	if story_mgr.has_signal("banner_requested") and not story_mgr.is_connected("banner_requested", _on_story_banner_requested):
		story_mgr.connect("banner_requested", _on_story_banner_requested)
	call_deferred("_check_first_time_story_intro")


func _on_story_dialog_requested(lines: Array[Dictionary], dialog_id: String) -> void:
	if _story_ui == null:
		return
	_clear_inputs()
	_story_ui.call("show_dialog", lines, dialog_id, Callable())


func _on_story_interact_prompt_changed(show_btn: bool, label_text: String, accent_col: Color) -> void:
	if _story_ui != null:
		_story_ui.call("set_interact_prompt", show_btn, label_text, accent_col)


func _on_story_banner_requested(title_txt: String, sub_txt: String, accent_col: Color) -> void:
	if _story_ui != null:
		_story_ui.call("show_banner", title_txt, sub_txt, accent_col, 4.2)


func _on_story_ui_interact_pressed() -> void:
	if story_mgr != null and story_mgr.has_method("trigger_npc_interaction"):
		story_mgr.call("trigger_npc_interaction")


func _check_first_time_story_intro() -> void:
	if _intro_checked_this_load or _story_ui == null or story_mgr == null:
		return
	_intro_checked_this_load = true
	if GameData.get_story_chapter() != 1 or not GameData.story_completed_missions.is_empty():
		return
	if _is_story_busy() or (mission_mgr != null and mission_mgr.active_mission_id != ""):
		return
	_clear_inputs()
	_story_ui.call("show_intro_card")


func _on_story_ui_intro_action(start_campaign: bool) -> void:
	if not start_campaign:
		_show_toast(Loc.t("intro_roam_toast"))
		return
	if _story_ui == null:
		if story_mgr != null and story_mgr.has_method("start_story_mission"):
			story_mgr.call("start_story_mission", "ch01_m1_first_spark")
		return
	var pname: String = GameData.player_name
	var intro_lines: Array[Dictionary] = [
		{
			"speaker": "VEX",
			"role": "vex",
			"role_key": "story_role_vex",
			"text": Loc.t("intro_vex_radio_1") % pname
		},
		{
			"speaker": "VEX",
			"role": "vex",
			"role_key": "story_role_vex",
			"text": Loc.t("intro_vex_radio_2")
		}
	]
	_clear_inputs()
	_story_ui.call("show_dialog", intro_lines, "intro_vex_radio", Callable())


func _on_story_ui_dialog_finished(dialog_id: String) -> void:
	if dialog_id == "intro_vex_radio":
		if story_mgr != null and story_mgr.has_method("start_story_mission"):
			story_mgr.call("start_story_mission", "ch01_m1_first_spark")
		return
	if story_mgr != null and story_mgr.has_method("on_dialog_finished"):
		story_mgr.call("on_dialog_finished", dialog_id)


func _on_story_ui_dialog_state_changed(is_open: bool) -> void:
	if is_open:
		_clear_inputs()


func update_racer_minimap(positions: Array[Vector2]) -> void:
	if minimap != null:
		minimap.set_racer_markers(positions)
	if world_map_canvas != null:
		world_map_canvas.racer_positions = positions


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
	if _u1_gps_zone_lbl != null:
		_u1_gps_zone_lbl.text = zone_text
	_refresh_u1_zone_code()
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


func _tr(key: String) -> String:
	var val: String = Loc.t(key)
	if val != key:
		return val
	var use_ms: bool = (GameData.get_language() == "ms")
	if use_ms and HOTFIX_LOC_MS.has(key):
		return str(HOTFIX_LOC_MS[key])
	if HOTFIX_LOC_EN.has(key):
		return str(HOTFIX_LOC_EN[key])
	return key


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


func _ensure_ctrl_row() -> void:
	var vbox: VBoxContainer = get_node_or_null("SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox") as VBoxContainer
	if vbox == null:
		return
	var existing_row: HBoxContainer = vbox.get_node_or_null("CtrlRow") as HBoxContainer
	if existing_row != null:
		lbl_ctrl_row = existing_row.get_node_or_null("Lbl") as Label
		_btn_ctrl_modes.clear()
		for idx: int in range(4):
			var eb: Button = existing_row.get_node_or_null("BtnCtrlMode%d" % idx) as Button
			if eb != null:
				_btn_ctrl_modes.append(eb)
		return

	var row := HBoxContainer.new()
	row.name = "CtrlRow"
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	var lang_node: Node = vbox.get_node_or_null("LangRow")
	var target_idx: int = (lang_node.get_index() + 1) if lang_node != null else 1
	vbox.move_child(row, target_idx)

	lbl_ctrl_row = Label.new()
	lbl_ctrl_row.name = "Lbl"
	lbl_ctrl_row.custom_minimum_size = Vector2(230, 0)
	lbl_ctrl_row.add_theme_font_size_override("font_size", 19)
	lbl_ctrl_row.text = _tr("set_ctrl_label")
	row.add_child(lbl_ctrl_row)

	var ctrl_keys: Array[String] = ["set_ctrl_btn", "set_ctrl_wheel", "set_ctrl_joy", "set_ctrl_gyro"]
	_btn_ctrl_modes.clear()
	for idx: int in range(4):
		var b := Button.new()
		b.name = "BtnCtrlMode%d" % idx
		b.custom_minimum_size = Vector2(115, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
		b.text = _tr(ctrl_keys[idx])
		var mode_val: int = idx
		b.pressed.connect(func(): _set_steer_mode(mode_val))
		row.add_child(b)
		_btn_ctrl_modes.append(b)


func _load_auto_accel_setting() -> bool:
	if GameConfig.settings.has("auto_accel"):
		return bool(GameConfig.get_setting("auto_accel", false))
	# Fallback for pck_patch over an APK whose GameConfig.load_settings() ignored unknown keys
	if FileAccess.file_exists(GameConfig.SETTINGS_FILE_PATH):
		var f: FileAccess = FileAccess.open(GameConfig.SETTINGS_FILE_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).has("auto_accel"):
				var val: bool = bool((parsed as Dictionary)["auto_accel"])
				GameConfig.settings["auto_accel"] = val
				return val
	GameConfig.settings["auto_accel"] = false
	return false


func _ensure_accel_row() -> void:
	var vbox: VBoxContainer = get_node_or_null("SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox") as VBoxContainer
	if vbox == null:
		return
	var existing_row: HBoxContainer = vbox.get_node_or_null("AccelRow") as HBoxContainer
	if existing_row != null:
		lbl_accel_row = existing_row.get_node_or_null("Lbl") as Label
		btn_accel_manual = existing_row.get_node_or_null("BtnAccelManual") as Button
		btn_accel_auto = existing_row.get_node_or_null("BtnAccelAuto") as Button
		return

	var row := HBoxContainer.new()
	row.name = "AccelRow"
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	var ctrl_node: Node = vbox.get_node_or_null("CtrlRow")
	var target_idx: int = (ctrl_node.get_index() + 1) if ctrl_node != null else 2
	vbox.move_child(row, target_idx)

	lbl_accel_row = Label.new()
	lbl_accel_row.name = "Lbl"
	lbl_accel_row.custom_minimum_size = Vector2(230, 0)
	lbl_accel_row.add_theme_font_size_override("font_size", 19)
	lbl_accel_row.text = _tr("set_accel_label")
	row.add_child(lbl_accel_row)

	btn_accel_manual = Button.new()
	btn_accel_manual.name = "BtnAccelManual"
	btn_accel_manual.custom_minimum_size = Vector2(180, 44)
	btn_accel_manual.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_accel_manual.focus_mode = Control.FOCUS_NONE
	btn_accel_manual.add_theme_font_size_override("font_size", 17)
	btn_accel_manual.text = _tr("set_accel_manual")
	btn_accel_manual.pressed.connect(func(): _set_auto_accel(false))
	row.add_child(btn_accel_manual)

	btn_accel_auto = Button.new()
	btn_accel_auto.name = "BtnAccelAuto"
	btn_accel_auto.custom_minimum_size = Vector2(180, 44)
	btn_accel_auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_accel_auto.focus_mode = Control.FOCUS_NONE
	btn_accel_auto.add_theme_font_size_override("font_size", 17)
	btn_accel_auto.text = _tr("set_accel_auto")
	btn_accel_auto.pressed.connect(func(): _set_auto_accel(true))
	row.add_child(btn_accel_auto)


func _ensure_save_resume_row() -> void:
	var vbox: VBoxContainer = get_node_or_null("SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox") as VBoxContainer
	if vbox == null:
		return
	var existing: HBoxContainer = vbox.get_node_or_null("SaveResumeRow") as HBoxContainer
	if existing != null:
		_lbl_set_save_row = existing.get_node_or_null("Lbl") as Label
		_btn_set_save_now = existing.get_node_or_null("BtnSaveNow") as Button
		_btn_set_quick_resume = existing.get_node_or_null("BtnQuickResume") as Button
		return

	var row := HBoxContainer.new()
	row.name = "SaveResumeRow"
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)
	var upd_node: Node = vbox.get_node_or_null("UpdateRow")
	if upd_node != null:
		vbox.move_child(row, upd_node.get_index())

	_lbl_set_save_row = Label.new()
	_lbl_set_save_row.name = "Lbl"
	_lbl_set_save_row.custom_minimum_size = Vector2(230, 0)
	_lbl_set_save_row.add_theme_font_size_override("font_size", 19)
	_lbl_set_save_row.text = Loc.t("set_save_label")
	row.add_child(_lbl_set_save_row)

	_btn_set_save_now = Button.new()
	_btn_set_save_now.name = "BtnSaveNow"
	_btn_set_save_now.custom_minimum_size = Vector2(180, 44)
	_btn_set_save_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_set_save_now.focus_mode = Control.FOCUS_NONE
	_btn_set_save_now.add_theme_font_size_override("font_size", 16)
	_btn_set_save_now.text = Loc.t("set_btn_save_now")
	var save_sb: StyleBoxFlat = _make_flat_style(Color(0.08, 0.46, 0.26, 0.94), Color(0.36, 0.94, 0.60, 0.90), 10, 2)
	_btn_set_save_now.add_theme_stylebox_override("normal", save_sb)
	_btn_set_save_now.add_theme_stylebox_override("hover", save_sb)
	_btn_set_save_now.add_theme_stylebox_override("pressed", save_sb)
	_btn_set_save_now.pressed.connect(_on_manual_save_pressed)
	row.add_child(_btn_set_save_now)

	_btn_set_quick_resume = Button.new()
	_btn_set_quick_resume.name = "BtnQuickResume"
	_btn_set_quick_resume.custom_minimum_size = Vector2(200, 44)
	_btn_set_quick_resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_set_quick_resume.focus_mode = Control.FOCUS_NONE
	_btn_set_quick_resume.add_theme_font_size_override("font_size", 15)
	_btn_set_quick_resume.text = Loc.t("set_quick_resume_off")
	_btn_set_quick_resume.pressed.connect(_on_toggle_quick_resume)
	row.add_child(_btn_set_quick_resume)


func _ensure_settings_tabs() -> void:
	var vbox: VBoxContainer = get_node_or_null("SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox") as VBoxContainer
	if vbox == null:
		return
	var existing: HBoxContainer = vbox.get_node_or_null("SettingsTabRow") as HBoxContainer
	if existing != null:
		_btn_set_tab_ctrl = existing.get_node_or_null("BtnTabControls") as Button
		_btn_set_tab_world = existing.get_node_or_null("BtnTabWorld") as Button
		return

	var tab_row := HBoxContainer.new()
	tab_row.name = "SettingsTabRow"
	tab_row.add_theme_constant_override("separation", 12)
	vbox.add_child(tab_row)
	vbox.move_child(tab_row, 1)

	_btn_set_tab_ctrl = Button.new()
	_btn_set_tab_ctrl.name = "BtnTabControls"
	_btn_set_tab_ctrl.custom_minimum_size = Vector2(0, 46)
	_btn_set_tab_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_set_tab_ctrl.focus_mode = Control.FOCUS_NONE
	_btn_set_tab_ctrl.add_theme_font_size_override("font_size", 18)
	_btn_set_tab_ctrl.text = _tr("set_tab_controls")
	_btn_set_tab_ctrl.pressed.connect(func(): _select_settings_tab(0))
	tab_row.add_child(_btn_set_tab_ctrl)

	_btn_set_tab_world = Button.new()
	_btn_set_tab_world.name = "BtnTabWorld"
	_btn_set_tab_world.custom_minimum_size = Vector2(0, 46)
	_btn_set_tab_world.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_set_tab_world.focus_mode = Control.FOCUS_NONE
	_btn_set_tab_world.add_theme_font_size_override("font_size", 18)
	_btn_set_tab_world.text = _tr("set_tab_world")
	_btn_set_tab_world.pressed.connect(func(): _select_settings_tab(1))
	tab_row.add_child(_btn_set_tab_world)


func _select_settings_tab(tab_idx: int) -> void:
	_settings_active_tab = clampi(tab_idx, 0, 1)
	var vbox: VBoxContainer = get_node_or_null("SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox") as VBoxContainer
	if vbox != null:
		var ctrl_rows: Array[String] = ["LangRow", "CtrlRow", "AccelRow", "SensRow", "ReturnRow"]
		var world_rows: Array[String] = ["GfxRow", "AudioRow", "TrafficRow", "WeatherRow", "SaveResumeRow", "UpdateRow"]
		for rname: String in ctrl_rows:
			var rn: Control = vbox.get_node_or_null(rname) as Control
			if rn != null:
				rn.visible = (_settings_active_tab == 0)
		for rname: String in world_rows:
			var rn: Control = vbox.get_node_or_null(rname) as Control
			if rn != null:
				rn.visible = (_settings_active_tab == 1)

	var active_sb: StyleBoxFlat = _make_flat_style(Color(0.24, 0.14, 0.05, 0.96), Color(0.98, 0.56, 0.16, 0.96), 10, 2)
	var idle_sb: StyleBoxFlat = _make_flat_style(Color(0.08, 0.12, 0.20, 0.90), Color(0.32, 0.42, 0.56, 0.60), 10, 1)
	if _btn_set_tab_ctrl != null:
		var sb0: StyleBoxFlat = active_sb if _settings_active_tab == 0 else idle_sb
		_btn_set_tab_ctrl.add_theme_stylebox_override("normal", sb0)
		_btn_set_tab_ctrl.add_theme_stylebox_override("hover", sb0)
		_btn_set_tab_ctrl.add_theme_stylebox_override("pressed", sb0)
		_btn_set_tab_ctrl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.68) if _settings_active_tab == 0 else Color(0.74, 0.80, 0.88))
	if _btn_set_tab_world != null:
		var sb1: StyleBoxFlat = active_sb if _settings_active_tab == 1 else idle_sb
		_btn_set_tab_world.add_theme_stylebox_override("normal", sb1)
		_btn_set_tab_world.add_theme_stylebox_override("hover", sb1)
		_btn_set_tab_world.add_theme_stylebox_override("pressed", sb1)
		_btn_set_tab_world.add_theme_color_override("font_color", Color(1.0, 0.88, 0.68) if _settings_active_tab == 1 else Color(0.74, 0.80, 0.88))


func _apply_spacious_ui_theme() -> void:
	# HUD Besar: Top Left & Top Right bars, Minimap zone, Cluster & Wanted/Mission readability
	var top_left: Control = get_node_or_null("TopLeftBar") as Control
	var is_desk: bool = _is_desktop_mode()
	if top_left != null:
		top_left.offset_left = 14.0
		top_left.offset_top = 12.0
		top_left.offset_right = 436.0 if is_desk else 566.0
		top_left.offset_bottom = 72.0
	var top_right: Control = get_node_or_null("TopRightBar") as Control
	if top_right != null:
		top_right.offset_left = -820.0 if is_desk else -640.0
		top_right.offset_top = 12.0
		top_right.offset_right = -14.0
		top_right.offset_bottom = 72.0
	var map_frame: Control = get_node_or_null("MinimapFrame") as Control
	if map_frame != null:
		map_frame.offset_left = 14.0
		map_frame.offset_top = 80.0
		map_frame.offset_right = 212.0
		map_frame.offset_bottom = 296.0

	lbl_meta.add_theme_font_size_override("font_size", 16)
	lbl_cash.add_theme_font_size_override("font_size", 18)
	btn_trans.custom_minimum_size = Vector2(86 if is_desk else 56, 42)
	btn_trans.add_theme_font_size_override("font_size", 16 if is_desk else 17)
	btn_ctrl.custom_minimum_size = Vector2(162, 42)
	btn_ctrl.add_theme_font_size_override("font_size", 16)

	btn_map.custom_minimum_size = Vector2(98 if is_desk else 74, 42)
	btn_mission_quick.custom_minimum_size = Vector2(118 if is_desk else 88, 42)
	btn_garage.custom_minimum_size = Vector2(92, 42)
	btn_cam.custom_minimum_size = Vector2(154 if is_desk else 126, 42)
	btn_reset.custom_minimum_size = Vector2(112 if is_desk else 84, 42)
	btn_settings.custom_minimum_size = Vector2(148 if is_desk else 114, 42)
	var top_btns: Array[Button] = [btn_map, btn_mission_quick, btn_garage, btn_cam, btn_reset, btn_settings]
	for tb: Button in top_btns:
		tb.add_theme_font_size_override("font_size", 16)

	lbl_zone.add_theme_font_size_override("font_size", 14)
	lbl_unit.add_theme_font_size_override("font_size", 16)
	lbl_status.add_theme_font_size_override("font_size", 15)
	lbl_nos.add_theme_font_size_override("font_size", 20)
	lbl_gyro_title.add_theme_font_size_override("font_size", 16)
	lbl_wanted_stars.add_theme_font_size_override("font_size", 19)
	lbl_wanted_state.add_theme_font_size_override("font_size", 16)
	lbl_mission_title.add_theme_font_size_override("font_size", 16)
	lbl_mission_detail.add_theme_font_size_override("font_size", 15)

	# Settings Panel: Pilihan A (Wider, taller tap targets, crisp large typography)
	var set_panel: Control = get_node_or_null("SettingsOverlay/CenterBox/SettingsPanel") as Control
	if set_panel != null:
		set_panel.custom_minimum_size = Vector2(840, 0)
	var set_margin: MarginContainer = get_node_or_null("SettingsOverlay/CenterBox/SettingsPanel/Margin") as MarginContainer
	if set_margin != null:
		set_margin.add_theme_constant_override("margin_left", 28)
		set_margin.add_theme_constant_override("margin_top", 22)
		set_margin.add_theme_constant_override("margin_right", 28)
		set_margin.add_theme_constant_override("margin_bottom", 22)
	var set_vbox: VBoxContainer = get_node_or_null("SettingsOverlay/CenterBox/SettingsPanel/Margin/VBox") as VBoxContainer
	if set_vbox != null:
		set_vbox.add_theme_constant_override("separation", 14)

	lbl_set_title.add_theme_font_size_override("font_size", 24)
	var set_lbls: Array[Label] = [lbl_lang_row, lbl_ctrl_row, lbl_accel_row, lbl_set_sens, lbl_set_return, lbl_set_gfx, lbl_set_audio, lbl_set_traffic, lbl_set_weather]
	for sl: Label in set_lbls:
		if sl != null:
			sl.custom_minimum_size = Vector2(230, 0)
			sl.add_theme_font_size_override("font_size", 19)

	lbl_sens_val.custom_minimum_size = Vector2(70, 0)
	lbl_sens_val.add_theme_font_size_override("font_size", 19)
	lbl_return_val.custom_minimum_size = Vector2(70, 0)
	lbl_return_val.add_theme_font_size_override("font_size", 19)
	lbl_weather.add_theme_font_size_override("font_size", 18)
	lbl_ver_info.custom_minimum_size = Vector2(0, 44)
	lbl_ver_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_ver_info.add_theme_font_size_override("font_size", 17)

	if btn_lang_en != null:
		btn_lang_en.custom_minimum_size = Vector2(180, 44)
		btn_lang_en.add_theme_font_size_override("font_size", 17)
	if btn_lang_ms != null:
		btn_lang_ms.custom_minimum_size = Vector2(180, 44)
		btn_lang_ms.add_theme_font_size_override("font_size", 17)
	for cb: Button in _btn_ctrl_modes:
		cb.custom_minimum_size = Vector2(115, 44)
		cb.add_theme_font_size_override("font_size", 16)
	if btn_accel_manual != null:
		btn_accel_manual.custom_minimum_size = Vector2(180, 44)
		btn_accel_manual.add_theme_font_size_override("font_size", 17)
	if btn_accel_auto != null:
		btn_accel_auto.custom_minimum_size = Vector2(180, 44)
		btn_accel_auto.add_theme_font_size_override("font_size", 17)
	var gfx_btns: Array[Button] = [btn_gfx_low, btn_gfx_med, btn_gfx_high]
	for gb: Button in gfx_btns:
		gb.custom_minimum_size = Vector2(120, 44)
		gb.add_theme_font_size_override("font_size", 17)
	btn_audio_toggle.custom_minimum_size = Vector2(150, 44)
	btn_audio_toggle.add_theme_font_size_override("font_size", 17)
	btn_traffic_toggle.custom_minimum_size = Vector2(240, 44)
	btn_traffic_toggle.add_theme_font_size_override("font_size", 17)
	btn_weather_prev.custom_minimum_size = Vector2(58, 44)
	btn_weather_prev.add_theme_font_size_override("font_size", 20)
	btn_weather_next.custom_minimum_size = Vector2(58, 44)
	btn_weather_next.add_theme_font_size_override("font_size", 20)
	btn_check_update.custom_minimum_size = Vector2(230, 46)
	btn_check_update.add_theme_font_size_override("font_size", 17)
	btn_close_settings.custom_minimum_size = Vector2(0, 50)
	btn_close_settings.add_theme_font_size_override("font_size", 20)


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


func _compute_diag_digest(raw_input: String) -> String:
	var cur: String = raw_input.strip_edges()
	for _round_idx: int in range(DIAG_HASH_ROUNDS):
		cur = ("%s:%s" % [DIAG_KEY_SALT, cur]).sha256_text()
	return cur


func _diag_constant_time_eq(a: String, b: String) -> bool:
	if a.length() != b.length():
		return false
	var diff: int = 0
	for idx: int in range(a.length()):
		diff = diff | (a.unicode_at(idx) ^ b.unicode_at(idx))
	return diff == 0


func _get_diag_lockout_remaining_sec() -> int:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms >= _diag_lockout_until_msec:
		return 0
	return maxi(int(ceil(float(_diag_lockout_until_msec - now_ms) / 1000.0)), 1)


func _build_diag_auth_overlay() -> void:
	_diag_auth_overlay = ColorRect.new()
	_diag_auth_overlay.name = "DiagnosticsAuthOverlay"
	_diag_auth_overlay.visible = false
	_diag_auth_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diag_auth_overlay.color = Color(0.02, 0.03, 0.06, 0.82)
	add_child(_diag_auth_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diag_auth_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.05, 0.08, 0.14, 0.97),
		Color(0.36, 0.62, 0.92, 0.90),
		16,
		2
	))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_lbl_diag_auth_title = Label.new()
	_lbl_diag_auth_title.text = Loc.t("diag_auth_title")
	_lbl_diag_auth_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_diag_auth_title.add_theme_font_size_override("font_size", 21)
	_lbl_diag_auth_title.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0))
	vbox.add_child(_lbl_diag_auth_title)

	_lbl_diag_auth_prompt = Label.new()
	_lbl_diag_auth_prompt.text = Loc.t("diag_auth_prompt")
	_lbl_diag_auth_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_diag_auth_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_diag_auth_prompt.add_theme_font_size_override("font_size", 15)
	_lbl_diag_auth_prompt.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95))
	vbox.add_child(_lbl_diag_auth_prompt)

	_txt_diag_key = LineEdit.new()
	_txt_diag_key.custom_minimum_size = Vector2(0, 44)
	_txt_diag_key.secret = true
	_txt_diag_key.secret_character = "*"
	_txt_diag_key.clear_button_enabled = true
	_txt_diag_key.focus_mode = Control.FOCUS_ALL
	_txt_diag_key.placeholder_text = Loc.t("diag_auth_placeholder")
	_txt_diag_key.add_theme_font_size_override("font_size", 17)
	_txt_diag_key.text_submitted.connect(_on_diag_key_submitted)
	vbox.add_child(_txt_diag_key)

	_lbl_diag_auth_status = Label.new()
	_lbl_diag_auth_status.text = ""
	_lbl_diag_auth_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_diag_auth_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_diag_auth_status.add_theme_font_size_override("font_size", 14)
	_lbl_diag_auth_status.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94))
	vbox.add_child(_lbl_diag_auth_status)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	_btn_diag_cancel = Button.new()
	_btn_diag_cancel.text = Loc.t("diag_auth_btn_cancel")
	_btn_diag_cancel.custom_minimum_size = Vector2(140, 44)
	_btn_diag_cancel.focus_mode = Control.FOCUS_NONE
	_btn_diag_cancel.add_theme_font_size_override("font_size", 16)
	_btn_diag_cancel.pressed.connect(_close_diag_auth_panel)
	btn_row.add_child(_btn_diag_cancel)

	_btn_diag_verify = Button.new()
	_btn_diag_verify.text = Loc.t("diag_auth_btn_verify")
	_btn_diag_verify.custom_minimum_size = Vector2(0, 44)
	_btn_diag_verify.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diag_verify.focus_mode = Control.FOCUS_NONE
	_btn_diag_verify.add_theme_font_size_override("font_size", 16)
	var verify_sb: StyleBoxFlat = _make_flat_style(Color(0.10, 0.42, 0.68, 0.95), Color(0.42, 0.78, 1.0, 0.92), 10, 2)
	_btn_diag_verify.add_theme_stylebox_override("normal", verify_sb)
	_btn_diag_verify.add_theme_stylebox_override("hover", verify_sb)
	_btn_diag_verify.add_theme_stylebox_override("pressed", verify_sb)
	_btn_diag_verify.pressed.connect(_on_diag_verify_pressed)
	btn_row.add_child(_btn_diag_verify)


func _refresh_diag_auth_ui() -> void:
	if _lbl_diag_auth_title != null:
		_lbl_diag_auth_title.text = Loc.t("diag_auth_title")
	if _lbl_diag_auth_prompt != null:
		_lbl_diag_auth_prompt.text = Loc.t("diag_auth_prompt")
	if _txt_diag_key != null:
		_txt_diag_key.placeholder_text = Loc.t("diag_auth_placeholder")
	if _btn_diag_cancel != null:
		_btn_diag_cancel.text = Loc.t("diag_auth_btn_cancel")
	if _btn_diag_verify != null:
		_btn_diag_verify.text = Loc.t("diag_auth_btn_verify")
	var rem_lock: int = _get_diag_lockout_remaining_sec()
	_diag_last_lock_sec = rem_lock
	_apply_diag_auth_lock_state(rem_lock)


func _apply_diag_auth_lock_state(rem_sec: int) -> void:
	var locked: bool = rem_sec > 0
	if _txt_diag_key != null:
		_txt_diag_key.editable = not locked
		if locked:
			_txt_diag_key.text = ""
			_txt_diag_key.release_focus()
	if _btn_diag_verify != null:
		_btn_diag_verify.disabled = locked
	if _lbl_diag_auth_status != null:
		if locked:
			_lbl_diag_auth_status.text = Loc.t("diag_auth_locked") % rem_sec
			_lbl_diag_auth_status.add_theme_color_override("font_color", Color(0.98, 0.44, 0.36))
		else:
			_lbl_diag_auth_status.text = ""
			_lbl_diag_auth_status.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94))


func _open_diag_auth_panel() -> void:
	if _diag_auth_overlay == null:
		return
	settings_overlay.visible = false
	_clear_inputs()
	if _txt_diag_key != null:
		_txt_diag_key.text = ""
	_refresh_diag_auth_ui()
	_diag_auth_overlay.visible = true
	if _get_diag_lockout_remaining_sec() == 0 and _txt_diag_key != null:
		_txt_diag_key.grab_focus()


func _close_diag_auth_panel() -> void:
	if _txt_diag_key != null:
		_txt_diag_key.text = ""
		_txt_diag_key.release_focus()
	if _diag_auth_overlay != null:
		_diag_auth_overlay.visible = false


func _on_diag_key_submitted(_submitted_text: String) -> void:
	_on_diag_verify_pressed()


func _on_diag_verify_pressed() -> void:
	var rem_lock: int = _get_diag_lockout_remaining_sec()
	if rem_lock > 0:
		_diag_last_lock_sec = rem_lock
		_apply_diag_auth_lock_state(rem_lock)
		return

	var raw_key: String = _txt_diag_key.text.strip_edges() if _txt_diag_key != null else ""
	if _txt_diag_key != null:
		_txt_diag_key.text = ""

	if raw_key == "":
		if _lbl_diag_auth_status != null:
			_lbl_diag_auth_status.text = Loc.t("diag_auth_empty")
			_lbl_diag_auth_status.add_theme_color_override("font_color", Color(0.98, 0.78, 0.28))
		return

	var calc_digest: String = _compute_diag_digest(raw_key)
	if _diag_constant_time_eq(calc_digest, DIAG_KEY_DIGEST):
		_diag_failed_attempts = 0
		_diag_lockout_until_msec = 0
		GameData.dev_mode_unlocked = true
		_close_diag_auth_panel()
		_open_diag_panel()
		return

	_diag_failed_attempts += 1
	if _diag_failed_attempts >= DIAG_MAX_ATTEMPTS:
		_diag_failed_attempts = 0
		_diag_lockout_until_msec = Time.get_ticks_msec() + DIAG_LOCKOUT_MS
		var lock_sec: int = _get_diag_lockout_remaining_sec()
		_diag_last_lock_sec = lock_sec
		_apply_diag_auth_lock_state(lock_sec)
	else:
		var tries_left: int = DIAG_MAX_ATTEMPTS - _diag_failed_attempts
		if _lbl_diag_auth_status != null:
			_lbl_diag_auth_status.text = Loc.t("diag_auth_fail") % tries_left
			_lbl_diag_auth_status.add_theme_color_override("font_color", Color(0.98, 0.44, 0.36))
		if _txt_diag_key != null:
			_txt_diag_key.grab_focus()


func _build_diag_overlay() -> void:
	_diag_overlay = ColorRect.new()
	_diag_overlay.name = "DiagnosticsOverlay"
	_diag_overlay.visible = false
	_diag_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diag_overlay.color = Color(0.02, 0.03, 0.06, 0.80)
	add_child(_diag_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diag_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.97)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.36, 0.68, 0.96, 0.90)
	sb.corner_radius_top_left = 16
	sb.corner_radius_top_right = 16
	sb.corner_radius_bottom_right = 16
	sb.corner_radius_bottom_left = 16
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	_diag_style_add_lvl = _make_flat_style(
		Color(0.36, 0.24, 0.05, 0.96),
		Color(1.0, 0.78, 0.24, 0.94),
		10,
		2
	)
	_diag_style_max_lvl = _make_flat_style(
		Color(0.46, 0.20, 0.04, 0.97),
		Color(1.0, 0.62, 0.16, 0.96),
		10,
		2
	)
	_diag_style_story = _make_flat_style(
		Color(0.08, 0.24, 0.38, 0.96),
		Color(0.28, 0.84, 1.0, 0.92),
		10,
		2
	)
	_diag_style_reset_idle = _make_flat_style(
		Color(0.42, 0.10, 0.12, 0.95),
		Color(0.92, 0.34, 0.34, 0.88),
		10,
		2
	)
	_diag_style_reset_confirm = _make_flat_style(
		Color(0.78, 0.12, 0.12, 0.98),
		Color(1.0, 0.78, 0.28, 0.98),
		10,
		2
	)

	_lbl_diag_title = Label.new()
	_lbl_diag_title.text = Loc.t("diag_title")
	_lbl_diag_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_diag_title.add_theme_font_size_override("font_size", 21)
	_lbl_diag_title.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0))
	vbox.add_child(_lbl_diag_title)

	_btn_diag_credit = Button.new()
	_btn_diag_credit.text = Loc.t("diag_btn_credit")
	_btn_diag_credit.custom_minimum_size = Vector2(0, 36)
	_btn_diag_credit.focus_mode = Control.FOCUS_NONE
	_btn_diag_credit.add_theme_font_size_override("font_size", 15)
	_btn_diag_credit.pressed.connect(_on_diag_add_credit)
	vbox.add_child(_btn_diag_credit)

	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 8)
	vbox.add_child(lvl_row)

	_btn_diag_add_lvl = Button.new()
	_btn_diag_add_lvl.text = Loc.t("diag_btn_add_lvl")
	_btn_diag_add_lvl.custom_minimum_size = Vector2(0, 36)
	_btn_diag_add_lvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diag_add_lvl.focus_mode = Control.FOCUS_NONE
	_btn_diag_add_lvl.add_theme_font_size_override("font_size", 14)
	_btn_diag_add_lvl.add_theme_stylebox_override("normal", _diag_style_add_lvl)
	_btn_diag_add_lvl.add_theme_stylebox_override("hover", _diag_style_add_lvl)
	_btn_diag_add_lvl.add_theme_stylebox_override("pressed", _diag_style_add_lvl)
	_btn_diag_add_lvl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.74))
	_btn_diag_add_lvl.pressed.connect(_on_diag_add_level)
	lvl_row.add_child(_btn_diag_add_lvl)

	_btn_diag_max_lvl = Button.new()
	_btn_diag_max_lvl.text = Loc.t("diag_btn_max_lvl")
	_btn_diag_max_lvl.custom_minimum_size = Vector2(0, 36)
	_btn_diag_max_lvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diag_max_lvl.focus_mode = Control.FOCUS_NONE
	_btn_diag_max_lvl.add_theme_font_size_override("font_size", 14)
	_btn_diag_max_lvl.add_theme_stylebox_override("normal", _diag_style_max_lvl)
	_btn_diag_max_lvl.add_theme_stylebox_override("hover", _diag_style_max_lvl)
	_btn_diag_max_lvl.add_theme_stylebox_override("pressed", _diag_style_max_lvl)
	_btn_diag_max_lvl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
	_btn_diag_max_lvl.pressed.connect(_on_diag_set_max_level)
	lvl_row.add_child(_btn_diag_max_lvl)

	var story_dev_row := HBoxContainer.new()
	story_dev_row.add_theme_constant_override("separation", 6)
	vbox.add_child(story_dev_row)

	_btn_diag_story_next = Button.new()
	_btn_diag_story_next.text = Loc.t("diag_btn_story_next")
	_btn_diag_story_next.custom_minimum_size = Vector2(0, 36)
	_btn_diag_story_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diag_story_next.focus_mode = Control.FOCUS_NONE
	_btn_diag_story_next.add_theme_font_size_override("font_size", 13)
	_btn_diag_story_next.add_theme_stylebox_override("normal", _diag_style_story)
	_btn_diag_story_next.add_theme_stylebox_override("hover", _diag_style_story)
	_btn_diag_story_next.add_theme_stylebox_override("pressed", _diag_style_story)
	_btn_diag_story_next.pressed.connect(_on_diag_story_next)
	story_dev_row.add_child(_btn_diag_story_next)

	_btn_diag_story_reset = Button.new()
	_btn_diag_story_reset.text = Loc.t("diag_btn_story_reset")
	_btn_diag_story_reset.custom_minimum_size = Vector2(0, 36)
	_btn_diag_story_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diag_story_reset.focus_mode = Control.FOCUS_NONE
	_btn_diag_story_reset.add_theme_font_size_override("font_size", 13)
	_btn_diag_story_reset.add_theme_stylebox_override("normal", _diag_style_story)
	_btn_diag_story_reset.add_theme_stylebox_override("hover", _diag_style_story)
	_btn_diag_story_reset.add_theme_stylebox_override("pressed", _diag_style_story)
	_btn_diag_story_reset.pressed.connect(_on_diag_story_reset)
	story_dev_row.add_child(_btn_diag_story_reset)

	_btn_diag_story_demo = Button.new()
	_btn_diag_story_demo.text = Loc.t("diag_btn_story_demo")
	_btn_diag_story_demo.custom_minimum_size = Vector2(0, 36)
	_btn_diag_story_demo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diag_story_demo.focus_mode = Control.FOCUS_NONE
	_btn_diag_story_demo.add_theme_font_size_override("font_size", 13)
	_btn_diag_story_demo.add_theme_stylebox_override("normal", _diag_style_story)
	_btn_diag_story_demo.add_theme_stylebox_override("hover", _diag_style_story)
	_btn_diag_story_demo.add_theme_stylebox_override("pressed", _diag_style_story)
	_btn_diag_story_demo.pressed.connect(_on_diag_story_demo)
	story_dev_row.add_child(_btn_diag_story_demo)

	_btn_diag_chassis = Button.new()
	_btn_diag_chassis.custom_minimum_size = Vector2(0, 36)
	_btn_diag_chassis.focus_mode = Control.FOCUS_NONE
	_btn_diag_chassis.add_theme_font_size_override("font_size", 15)
	_btn_diag_chassis.pressed.connect(_on_diag_toggle_chassis)
	vbox.add_child(_btn_diag_chassis)

	_btn_diag_patrol = Button.new()
	_btn_diag_patrol.custom_minimum_size = Vector2(0, 36)
	_btn_diag_patrol.focus_mode = Control.FOCUS_NONE
	_btn_diag_patrol.add_theme_font_size_override("font_size", 15)
	_btn_diag_patrol.pressed.connect(_on_diag_toggle_patrol)
	vbox.add_child(_btn_diag_patrol)

	_btn_diag_boost = Button.new()
	_btn_diag_boost.custom_minimum_size = Vector2(0, 36)
	_btn_diag_boost.focus_mode = Control.FOCUS_NONE
	_btn_diag_boost.add_theme_font_size_override("font_size", 15)
	_btn_diag_boost.pressed.connect(_on_diag_toggle_boost)
	vbox.add_child(_btn_diag_boost)

	_btn_diag_restore = Button.new()
	_btn_diag_restore.text = Loc.t("diag_btn_restore")
	_btn_diag_restore.custom_minimum_size = Vector2(0, 36)
	_btn_diag_restore.focus_mode = Control.FOCUS_NONE
	_btn_diag_restore.add_theme_font_size_override("font_size", 15)
	_btn_diag_restore.pressed.connect(_on_diag_restore_now)
	vbox.add_child(_btn_diag_restore)

	_btn_diag_reset_save = Button.new()
	_btn_diag_reset_save.text = Loc.t("diag_btn_reset_save")
	_btn_diag_reset_save.custom_minimum_size = Vector2(0, 36)
	_btn_diag_reset_save.focus_mode = Control.FOCUS_NONE
	_btn_diag_reset_save.add_theme_font_size_override("font_size", 15)
	_btn_diag_reset_save.add_theme_color_override("font_color", Color(1.0, 0.92, 0.90))
	_btn_diag_reset_save.pressed.connect(_on_diag_reset_save_pressed)
	vbox.add_child(_btn_diag_reset_save)

	_lbl_diag_status = Label.new()
	_lbl_diag_status.text = Loc.t("diag_status_session")
	_lbl_diag_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_diag_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_diag_status.add_theme_font_size_override("font_size", 14)
	_lbl_diag_status.add_theme_color_override("font_color", Color(0.74, 0.84, 0.94))
	vbox.add_child(_lbl_diag_status)

	_btn_diag_close = Button.new()
	_btn_diag_close.text = Loc.t("diag_btn_close")
	_btn_diag_close.custom_minimum_size = Vector2(0, 36)
	_btn_diag_close.focus_mode = Control.FOCUS_NONE
	_btn_diag_close.add_theme_font_size_override("font_size", 15)
	_btn_diag_close.pressed.connect(_close_diag_panel)
	vbox.add_child(_btn_diag_close)

	_refresh_diag_ui()


func _refresh_diag_ui() -> void:
	if _lbl_diag_title != null:
		_lbl_diag_title.text = Loc.t("diag_title")
	if _btn_diag_credit != null:
		_btn_diag_credit.text = Loc.t("diag_btn_credit")
	if _btn_diag_add_lvl != null:
		if GameData.is_max_level():
			_btn_diag_add_lvl.text = "%s  [MAX]" % Loc.t("diag_btn_add_lvl")
			_btn_diag_add_lvl.modulate = Color(0.74, 0.78, 0.84)
		else:
			_btn_diag_add_lvl.text = "%s  (LVL %d -> %d)" % [Loc.t("diag_btn_add_lvl"), GameData.get_level(), GameData.get_level() + 1]
			_btn_diag_add_lvl.modulate = Color(1.0, 1.0, 1.0)
	if _btn_diag_max_lvl != null:
		if GameData.is_max_level():
			_btn_diag_max_lvl.text = "%s  [MAX]" % Loc.t("diag_btn_max_lvl")
			_btn_diag_max_lvl.modulate = Color(0.74, 0.78, 0.84)
		else:
			_btn_diag_max_lvl.text = Loc.t("diag_btn_max_lvl")
			_btn_diag_max_lvl.modulate = Color(1.0, 1.0, 1.0)
	if _btn_diag_story_next != null:
		_btn_diag_story_next.text = "%s (CH %d)" % [Loc.t("diag_btn_story_next"), GameData.get_story_chapter()]
	if _btn_diag_story_reset != null:
		_btn_diag_story_reset.text = Loc.t("diag_btn_story_reset")
	if _btn_diag_story_demo != null:
		_btn_diag_story_demo.text = Loc.t("diag_btn_story_demo")
	if _btn_diag_chassis != null:
		_btn_diag_chassis.text = Loc.t("diag_btn_chassis_on") if GameData.cheat_god_mode else Loc.t("diag_btn_chassis_off")
		_btn_diag_chassis.modulate = Color(0.32, 0.98, 0.56) if GameData.cheat_god_mode else Color(0.84, 0.88, 0.94)
	if _btn_diag_patrol != null:
		_btn_diag_patrol.text = Loc.t("diag_btn_patrol_on") if GameData.cheat_never_wanted else Loc.t("diag_btn_patrol_off")
		_btn_diag_patrol.modulate = Color(0.32, 0.98, 0.56) if GameData.cheat_never_wanted else Color(0.84, 0.88, 0.94)
	if _btn_diag_boost != null:
		_btn_diag_boost.text = Loc.t("diag_btn_boost_on") if GameData.cheat_unlimited_nos else Loc.t("diag_btn_boost_off")
		_btn_diag_boost.modulate = Color(0.32, 0.98, 0.56) if GameData.cheat_unlimited_nos else Color(0.84, 0.88, 0.94)
	if _btn_diag_restore != null:
		_btn_diag_restore.text = Loc.t("diag_btn_restore")
	if _btn_diag_reset_save != null:
		var confirming: bool = _diag_reset_confirm_timer > 0.0
		_btn_diag_reset_save.text = Loc.t("diag_btn_reset_confirm") if confirming else Loc.t("diag_btn_reset_save")
		var rsb: StyleBoxFlat = _diag_style_reset_confirm if confirming else _diag_style_reset_idle
		if rsb != null:
			_btn_diag_reset_save.add_theme_stylebox_override("normal", rsb)
			_btn_diag_reset_save.add_theme_stylebox_override("hover", rsb)
			_btn_diag_reset_save.add_theme_stylebox_override("pressed", rsb)
	if _btn_diag_close != null:
		_btn_diag_close.text = Loc.t("diag_btn_close")


func _on_ver_info_gui_input(event: InputEvent) -> void:
	var pressed_now: bool = false
	if event is InputEventScreenTouch:
		pressed_now = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		pressed_now = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if not pressed_now or _diag_tap_debounce > 0.0:
		return

	_diag_tap_debounce = 0.14
	_diag_tap_reset_timer = 3.0

	if GameData.dev_mode_unlocked:
		_diag_tap_count = 0
		_open_diag_panel()
		return

	_diag_tap_count += 1
	if _diag_tap_count >= DIAG_ENTRY_TAPS:
		_diag_tap_count = 0
		_open_diag_auth_panel()


func _open_diag_panel() -> void:
	if _diag_overlay == null:
		return
	settings_overlay.visible = false
	_clear_inputs()
	_diag_reset_confirm_timer = 0.0
	if _lbl_diag_status != null:
		_lbl_diag_status.text = Loc.t("diag_status_session")
	_refresh_diag_ui()
	_diag_overlay.visible = true


func _close_diag_panel() -> void:
	_diag_reset_confirm_timer = 0.0
	if _diag_overlay != null:
		_diag_overlay.visible = false
	_refresh_diag_ui()


func _on_diag_add_credit() -> void:
	_diag_reset_confirm_timer = 0.0
	GameData.add_cash(1000000)
	_refresh_diag_ui()
	if _lbl_diag_status != null:
		_lbl_diag_status.text = Loc.t("diag_credit_added") % GameData.cash
	_show_toast(Loc.t("diag_toast_credit"))


func _on_diag_add_level() -> void:
	_diag_reset_confirm_timer = 0.0
	var res: Dictionary = GameData.add_one_level_xp()
	_refresh_diag_ui()
	if bool(res.get("ok", false)):
		var new_lvl: int = int(res.get("level", GameData.get_level()))
		var xp_added: int = int(res.get("xp_added", 0))
		if _lbl_diag_status != null:
			_lbl_diag_status.text = Loc.t("diag_status_lvl_added") % [new_lvl, xp_added]
		_show_toast(Loc.t("diag_toast_lvl_added") % new_lvl)
	else:
		if _lbl_diag_status != null:
			_lbl_diag_status.text = Loc.t("diag_status_lvl_max")
		_show_toast(Loc.t("diag_status_lvl_max"))


func _on_diag_set_max_level() -> void:
	_diag_reset_confirm_timer = 0.0
	var res: Dictionary = GameData.set_max_level_xp()
	_refresh_diag_ui()
	if bool(res.get("ok", false)):
		var xp_added: int = int(res.get("xp_added", 0))
		if _lbl_diag_status != null:
			_lbl_diag_status.text = Loc.t("diag_status_lvl_set_max") % xp_added
		_show_toast(Loc.t("diag_toast_lvl_set_max"))
	else:
		if _lbl_diag_status != null:
			_lbl_diag_status.text = Loc.t("diag_status_lvl_max")
		_show_toast(Loc.t("diag_status_lvl_max"))


func _on_diag_story_next() -> void:
	_diag_reset_confirm_timer = 0.0
	var cur_ch: int = GameData.get_story_chapter()
	var zones: Array[String] = StoryUIScript.get_chapter_zone_ids(cur_ch)
	var new_ch: int = GameData.dev_advance_story_chapter(zones)
	_refresh_diag_ui()
	if _lbl_diag_status != null:
		_lbl_diag_status.text = Loc.t("diag_status_story_next") % new_ch
	_show_toast(Loc.t("diag_toast_story_next") % new_ch)
	if _story_ui != null:
		var meta: Dictionary = StoryUIScript.get_chapter_meta(new_ch)
		_story_ui.call(
			"show_banner",
			Loc.t("story_banner_chapter_fmt") % [int(meta["act"]), new_ch, str(meta["crew"])],
			Loc.t("story_banner_boss_fmt") % [str(meta["boss"]), str(meta["car_name"])],
			meta["color"],
			3.8
		)


func _on_diag_story_reset() -> void:
	_diag_reset_confirm_timer = 0.0
	if story_mgr != null and story_mgr.has_method("cancel_active_story"):
		story_mgr.call("cancel_active_story")
	GameData.dev_reset_story_only()
	_refresh_diag_ui()
	if _lbl_diag_status != null:
		_lbl_diag_status.text = Loc.t("diag_status_story_reset")
	_show_toast(Loc.t("diag_toast_story_reset"))


func _on_diag_story_demo() -> void:
	_close_diag_panel()
	if _story_ui != null:
		_story_ui.call("show_preview_dialog")


func _on_diag_toggle_chassis() -> void:
	_diag_reset_confirm_timer = 0.0
	GameData.cheat_god_mode = not GameData.cheat_god_mode
	if GameData.cheat_god_mode and car != null:
		car.repair_vehicle()
	_refresh_diag_ui()
	if _lbl_diag_status != null:
		var st: String = Loc.t("diag_state_on") if GameData.cheat_god_mode else Loc.t("diag_state_off")
		_lbl_diag_status.text = Loc.t("diag_status_chassis") % st


func _on_diag_toggle_patrol() -> void:
	_diag_reset_confirm_timer = 0.0
	GameData.cheat_never_wanted = not GameData.cheat_never_wanted
	if GameData.cheat_never_wanted and wanted_sys != null and wanted_sys.wanted_level > 0:
		wanted_sys.clear_wanted(false)
	_refresh_diag_ui()
	if _lbl_diag_status != null:
		var st: String = Loc.t("diag_state_on") if GameData.cheat_never_wanted else Loc.t("diag_state_off")
		_lbl_diag_status.text = Loc.t("diag_status_patrol") % st


func _on_diag_toggle_boost() -> void:
	_diag_reset_confirm_timer = 0.0
	GameData.cheat_unlimited_nos = not GameData.cheat_unlimited_nos
	if GameData.cheat_unlimited_nos and car != null:
		car.nos_charge = 100.0
	_refresh_diag_ui()
	if _lbl_diag_status != null:
		var st: String = Loc.t("diag_state_on") if GameData.cheat_unlimited_nos else Loc.t("diag_state_off")
		_lbl_diag_status.text = Loc.t("diag_status_boost") % st


func _on_diag_restore_now() -> void:
	_diag_reset_confirm_timer = 0.0
	if car != null:
		car.repair_vehicle()
	_refresh_diag_ui()
	if _lbl_diag_status != null:
		_lbl_diag_status.text = Loc.t("diag_status_restored")
	_show_toast(Loc.t("diag_toast_restored"))


func _on_diag_reset_save_pressed() -> void:
	if _diag_reset_confirm_timer <= 0.0:
		_diag_reset_confirm_timer = 3.0
		_refresh_diag_ui()
		if _lbl_diag_status != null:
			_lbl_diag_status.text = Loc.t("diag_status_reset_confirm")
		return

	_diag_reset_confirm_timer = 0.0
	if mission_mgr != null and mission_mgr.active_mission_id != "":
		mission_mgr.cancel_active_mission()
	if wanted_sys != null and wanted_sys.wanted_level > 0:
		wanted_sys.clear_wanted(false)
	GameData.reset_save_keep_language()
	_close_diag_panel()
	_show_toast(Loc.t("diag_toast_reset_done"))
	get_tree().change_scene_to_file("res://scenes/main/MainMenu.tscn")


static func _is_desktop_mode() -> bool:
	return OS.has_feature("windows")


func _disable_focus_on_hud_buttons(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).focus_mode = Control.FOCUS_NONE
	elif node is LineEdit or node is TextEdit:
		return
	for ch: Node in node.get_children():
		_disable_focus_on_hud_buttons(ch)


func _toggle_fullscreen_window() -> void:
	if not _is_desktop_mode():
		return
	var cur_mode: int = DisplayServer.window_get_mode()
	var going_full: bool = (cur_mode != DisplayServer.WINDOW_MODE_FULLSCREEN and cur_mode != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	if going_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_show_toast(Loc.t("hud_toast_fullscreen_on"))
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		_show_toast(Loc.t("hud_toast_fullscreen_off"))


func _ready() -> void:
	Loc.set_lang(GameData.get_language())
	steer_mode = clampi(int(GameConfig.get_setting("steer_mode", SteerMode.BUTTONS)), 0, 3)
	auto_accel_enabled = _load_auto_accel_setting()
	_ensure_lang_row()
	_ensure_ctrl_row()
	_ensure_accel_row()
	_ensure_save_resume_row()
	_ensure_settings_tabs()
	_apply_spacious_ui_theme()
	_build_u1_modern_top_hud()
	_build_u2_modern_bottom_hud()
	_select_settings_tab(0)
	_build_floating_joystick()
	_build_on_foot_controls()
	_apply_display_safe_area_margins()
	_refresh_joystick_reverse_indicator()
	_ensure_pay_fine_button()
	_build_diag_auth_overlay()
	_build_diag_overlay()
	_build_race_hud_widgets()
	_build_race_setup_overlay()
	_build_mission_menu_overlay()
	_build_safehouse_overlay()
	_build_spontaneous_challenge_button()
	_story_ui = StoryUIScript.new()
	_story_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_story_ui)
	_story_ui.connect("interact_pressed", _on_story_ui_interact_pressed)
	_story_ui.connect("dialog_finished", _on_story_ui_dialog_finished)
	_story_ui.connect("dialog_state_changed", _on_story_ui_dialog_state_changed)
	_story_ui.connect("intro_action_selected", _on_story_ui_intro_action)
	_build_totalled_overlay()
	if _is_desktop_mode():
		_build_desktop_hud_widgets()
		_disable_focus_on_hud_buttons(self)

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
	btn_mission_cancel.pressed.connect(_on_cancel_mission_pressed)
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

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)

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
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.disconnect(_on_viewport_size_changed)


func _apply_static_texts() -> void:
	var is_desk: bool = _is_desktop_mode()
	btn_map.text = ("%s [P]" % Loc.t("hud_btn_map")) if is_desk else Loc.t("hud_btn_map")
	btn_mission_quick.text = ("%s [M]" % Loc.t("hud_btn_mission")) if is_desk else Loc.t("hud_btn_mission")
	btn_garage.text = Loc.t("hud_btn_garage")
	btn_reset.text = ("%s [Q]" % Loc.t("hud_btn_reset")) if is_desk else Loc.t("hud_btn_reset")
	btn_settings.text = ("%s [ESC]" % Loc.t("hud_btn_settings")) if is_desk else Loc.t("hud_btn_settings")
	var cam_base: String = follow_cam.get_mode_label() if follow_cam != null else Loc.t("cam_far")
	btn_cam.text = ("%s [C]" % cam_base) if is_desk else cam_base
	_refresh_desktop_hints()

	lbl_gyro_title.text = Loc.t("hud_gyro_label")
	lbl_unit.text = Loc.t("hud_unit_kmh")
	lbl_brake.text = Loc.t("hud_pedal_brake")
	_refresh_gas_pedal_ui()

	lbl_set_title.text = _tr("set_title")
	if _btn_set_tab_ctrl != null:
		_btn_set_tab_ctrl.text = _tr("set_tab_controls")
	if _btn_set_tab_world != null:
		_btn_set_tab_world.text = _tr("set_tab_world")
	if lbl_lang_row != null:
		lbl_lang_row.text = Loc.t("set_lang_label")
	if btn_lang_en != null:
		btn_lang_en.text = Loc.t("set_lang_en")
	if btn_lang_ms != null:
		btn_lang_ms.text = Loc.t("set_lang_ms")
	if lbl_ctrl_row != null:
		lbl_ctrl_row.text = _tr("set_ctrl_label")
	var ctrl_keys: Array[String] = ["set_ctrl_btn", "set_ctrl_wheel", "set_ctrl_joy", "set_ctrl_gyro"]
	for idx: int in range(mini(_btn_ctrl_modes.size(), ctrl_keys.size())):
		_btn_ctrl_modes[idx].text = _tr(ctrl_keys[idx])
	if lbl_accel_row != null:
		lbl_accel_row.text = _tr("set_accel_label")
	if btn_accel_manual != null:
		btn_accel_manual.text = _tr("set_accel_manual")
	if btn_accel_auto != null:
		btn_accel_auto.text = _tr("set_accel_auto")
	lbl_set_sens.text = Loc.t("set_sens_label")
	lbl_set_return.text = Loc.t("set_return_label")
	lbl_set_gfx.text = Loc.t("set_gfx_label")
	btn_gfx_low.text = Loc.t("set_gfx_low")
	btn_gfx_med.text = Loc.t("set_gfx_med")
	btn_gfx_high.text = Loc.t("set_gfx_high")
	lbl_set_audio.text = Loc.t("set_audio_label")
	lbl_set_traffic.text = Loc.t("set_traffic_label")
	lbl_set_weather.text = Loc.t("set_weather_label")
	if _lbl_set_save_row != null:
		_lbl_set_save_row.text = Loc.t("set_save_label")
	if _btn_set_save_now != null:
		_btn_set_save_now.text = Loc.t("set_btn_save_now")
	if not btn_check_update.disabled:
		btn_check_update.text = Loc.t("set_btn_check_upd")
	btn_close_settings.text = Loc.t("set_btn_save_close")

	btn_upd_close.text = Loc.t("upd_btn_later")
	lbl_map_title.text = Loc.t("map_title")
	btn_close_map.text = Loc.t("map_btn_close")
	lbl_map_legend.text = Loc.t("map_legend_628")
	_refresh_race_and_menu_texts()
	_refresh_on_foot_texts()
	_refresh_u1_dropdown_texts()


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
	_refresh_diag_auth_ui()
	_refresh_diag_ui()
	if _story_ui != null:
		_story_ui.call("refresh_texts")
	_refresh_totalled_overlay_ui()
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
	var fine_txt: String = Loc.t("pol_btn_pay_fine") % cost
	btn_pay_fine.text = ("%s [B]" % fine_txt) if _is_desktop_mode() else fine_txt
	if GameData.cash >= cost:
		btn_pay_fine.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		btn_pay_fine.modulate = Color(0.85, 0.55, 0.55, 0.85)


func _layout_top_center_panels() -> void:
	var center_anchor: float = 0.41
	var half_w: float = 168.0
	if wanted_panel != null:
		wanted_panel.anchor_left = center_anchor
		wanted_panel.anchor_right = center_anchor
		wanted_panel.offset_left = -half_w
		wanted_panel.offset_right = half_w
		wanted_panel.offset_top = 14.0
	if _race_badge_panel != null:
		_race_badge_panel.anchor_left = center_anchor
		_race_badge_panel.anchor_right = center_anchor
		_race_badge_panel.offset_left = -half_w
		_race_badge_panel.offset_right = half_w
	if mission_panel != null:
		mission_panel.anchor_left = center_anchor
		mission_panel.anchor_right = center_anchor
		mission_panel.offset_left = -half_w
		mission_panel.offset_right = half_w

	var next_y: float = 14.0
	if wanted_panel.visible:
		next_y = 126.0

	if _race_badge_panel != null and _race_badge_panel.visible:
		_race_badge_panel.offset_top = next_y
		_race_badge_panel.offset_bottom = next_y + 40.0
		next_y += 46.0

	mission_panel.offset_top = next_y
	mission_panel.offset_bottom = next_y + 56.0
	if mission_panel.visible:
		next_y += 62.0
	elif wanted_panel.visible:
		next_y += 8.0

	lbl_toast.offset_top = maxf(next_y, 132.0)
	lbl_toast.offset_bottom = lbl_toast.offset_top + 46.0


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
	if car.vehicle_health <= 0.0:
		_show_toast(Loc.t("hud_dmg_totalled"))
	elif car.vehicle_health <= 25.0:
		var shop_cost: int = car.get_repair_cost(false)
		_show_toast(Loc.t("hud_dmg_limp") % [int(round(car.vehicle_health)), shop_cost])
	elif impact_kmh >= 42.0:
		_show_toast(Loc.t("hud_dmg_impact") % int(round(car.vehicle_health)))


func _on_vehicle_totalled() -> void:
	_totalled_coast_timer = 0.0
	_totalled_wait_ready = true
	_show_toast(Loc.t("hud_dmg_totalled"))


func _on_vehicle_repaired() -> void:
	_totalled_coast_timer = 0.0
	_totalled_wait_ready = false
	if _totalled_overlay != null:
		_totalled_overlay.visible = false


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
	var cash_str: String = _format_rm(GameData.cash)
	if lbl_cash != null:
		lbl_cash.text = cash_str
	if _u1_cash_lbl != null:
		_u1_cash_lbl.text = cash_str
	_refresh_pay_fine_button()
	if _totalled_overlay != null and _totalled_overlay.visible:
		_refresh_totalled_overlay_ui()


func _on_open_world_map() -> void:
	_close_u1_dropdown()
	_clear_inputs()
	world_map_overlay.visible = true


func _is_story_busy() -> bool:
	return story_mgr != null and story_mgr.has_method("has_active_story") and bool(story_mgr.call("has_active_story"))


func _on_cancel_mission_pressed() -> void:
	if _is_story_busy():
		if story_mgr.has_method("cancel_active_story"):
			story_mgr.call("cancel_active_story")
		return
	if mission_mgr != null:
		mission_mgr.cancel_active_mission()


func _update_mission_button_pulse(delta: float) -> void:
	var busy: bool = _is_story_busy() or (mission_mgr != null and mission_mgr.active_mission_id != "")
	var show_alert: bool = (not busy) and (not GameData.story_completed_campaign)
	if _u1_bell_icon != null:
		_u1_bell_icon.set_show_dot(show_alert)
	if btn_mission_quick == null:
		return
	if not show_alert:
		btn_mission_quick.modulate = Color(1.0, 1.0, 1.0, 1.0)
		return
	_mission_btn_pulse_t += delta * 3.8
	var t: float = 0.5 + 0.5 * sin(_mission_btn_pulse_t)
	btn_mission_quick.modulate = Color(1.0, lerpf(0.76, 1.0, t), lerpf(0.28, 1.0, t), 1.0)


func _on_quick_mission() -> void:
	if mission_mgr == null:
		return
	if mission_mgr.active_mission_id != "" or _is_story_busy():
		_show_toast(Loc.t("hud_mission_busy"))
	else:
		_open_mission_menu()


func _on_go_garage() -> void:
	if wanted_sys != null and wanted_sys.wanted_level > 0 and not GameData.cheat_never_wanted:
		_show_toast(Loc.t("hud_garage_locked"))
		return
	var in_job: bool = (mission_mgr != null and mission_mgr.active_mission_id != "") or _is_story_busy()
	if car != null:
		if not in_job:
			GameData.save_world_resume_state(
				car.global_position,
				car.global_rotation.y,
				GameConfig.get_weather_mode(),
				car.vehicle_health,
				true
			)
		else:
			GameData.set_car_health(GameData.selected_car_id, car.vehicle_health, false)
			GameData.save_game()
	else:
		GameData.save_game()
	GameData.open_garage_directly = true
	get_tree().change_scene_to_file("res://scenes/main/MainMenu.tscn")


func _on_mission_state_changed(active: bool, title: String, detail: String, target_xz: Vector2) -> void:
	mission_panel.visible = active
	_active_mission_target = target_xz if active else Vector2.INF
	if active:
		_gps_preview_target = Vector2.INF
		lbl_mission_title.text = title
		lbl_mission_detail.text = detail
	var map_target: Vector2 = target_xz if active else _gps_preview_target
	if minimap != null:
		minimap.set_mission_marker(map_target)
	if world_map_canvas != null:
		world_map_canvas.active_target = map_target
	_layout_top_center_panels()


func _on_pursuit_escaped(stars_cleared: int, bonus_points: int) -> void:
	_total_style_points += bonus_points
	var w_mult: float = _get_weather_bonus_mult()
	var cash_bonus: int = int(round(float(stars_cleared * 250) * w_mult))
	GameData.add_cash(cash_bonus)
	GameData.add_xp(stars_cleared * 60)
	_show_toast(Loc.t("pol_escaped_toast") % [stars_cleared, cash_bonus, _get_weather_bonus_suffix(w_mult)])


func _on_player_busted(_stars_cleared: int) -> void:
	if _totalled_overlay != null:
		_totalled_overlay.visible = false
	_totalled_coast_timer = 0.0
	if is_on_foot:
		_force_return_to_car()
	_clean_drive_timer = 0.0
	_clean_streak_tier = 0
	_near_miss_combo = 0
	var fine_paid: int = wanted_sys.last_busted_fine_paid if wanted_sys != null else 0
	if fine_paid > 0:
		_show_toast(Loc.t("pol_busted_station_fine") % fine_paid)
	else:
		_show_toast(Loc.t("pol_busted_station_recover"))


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
	elif status == "windows_available":
		var wsize_mb: float = float(info.get("windowsSize", 0)) / 1048576.0
		var wver_txt: String = str(info.get("windowsVersion", ""))
		var wnotes: String = str(info.get("windowsReleaseNotes", notes))
		lbl_upd_title.text = Loc.t("upd_title_win") % wver_txt
		lbl_upd_notes.text = wnotes
		lbl_upd_status.text = Loc.t("upd_size_win") % maxf(wsize_mb, 0.1)
		btn_upd_action.text = Loc.t("upd_btn_dl_win")
		_pending_update_mode = "windows"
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
	elif _pending_update_mode == "windows":
		UpdateManager.start_windows_download()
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
	elif success and mode == "windows":
		btn_upd_action.text = Loc.t("upd_btn_reopen_win")


func _clear_inputs() -> void:
	_active_touches.clear()
	_mouse_action = ""
	_wheel_touch_id = -1
	_wheel_steer_val = 0.0
	_cam_drag_touch_id = -1
	_cam_mouse_dragging = false
	_foot_sprint_active = false
	_foot_jump_queued = false
	_reset_joystick_touch(true)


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
	_sync_ctrl_settings_buttons()
	_sync_accel_settings_buttons()

	sld_sens.value = sens
	lbl_sens_val.text = "%d%%" % int(round(sens * 100.0))
	sld_return.value = ret
	lbl_return_val.text = "%d%%" % int(round(ret * 100.0))
	sld_vol.value = vol
	btn_audio_toggle.text = Loc.t("set_audio_on") if aud else Loc.t("set_audio_off")
	btn_traffic_toggle.text = Loc.t("set_traffic_on") if traf else Loc.t("set_traffic_off")
	var qr_on: bool = GameData.is_quick_resume_enabled()
	if _btn_set_quick_resume != null:
		_btn_set_quick_resume.text = Loc.t("set_quick_resume_on") if qr_on else Loc.t("set_quick_resume_off")
		_btn_set_quick_resume.modulate = Color(0.32, 0.98, 0.56) if qr_on else Color(0.84, 0.88, 0.94)

	btn_gfx_low.modulate = Color(0.98, 0.58, 0.16) if gfx == 0 else Color(0.75, 0.80, 0.88)
	btn_gfx_med.modulate = Color(0.98, 0.58, 0.16) if gfx == 1 else Color(0.75, 0.80, 0.88)
	btn_gfx_high.modulate = Color(0.98, 0.58, 0.16) if gfx == 2 else Color(0.75, 0.80, 0.88)

	_refresh_weather_label(w_mode)
	lbl_ver_info.text = UpdateManager.get_version_summary()
	_syncing_ui = false


func _on_open_settings() -> void:
	_close_u1_dropdown()
	_clear_inputs()
	_sync_settings_ui()
	_select_settings_tab(_settings_active_tab)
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


func _on_toggle_quick_resume() -> void:
	var cur: bool = GameData.is_quick_resume_enabled()
	GameConfig.set_setting("quick_resume", not cur, true)
	_sync_settings_ui()
	_show_toast(Loc.t("toast_quick_resume_on") if not cur else Loc.t("toast_quick_resume_off"))


func _perform_manual_save() -> bool:
	if wanted_sys != null and wanted_sys.wanted_level > 0 and not GameData.cheat_never_wanted:
		_show_toast(Loc.t("save_blocked_wanted"))
		return false
	if (mission_mgr != null and mission_mgr.active_mission_id != "") or _is_story_busy():
		_show_toast(Loc.t("save_blocked_mission"))
		return false
	if car != null:
		GameData.save_world_resume_state(
			car.global_position,
			car.global_rotation.y,
			GameConfig.get_weather_mode(),
			car.vehicle_health,
			true
		)
	else:
		GameData.save_game()
	_show_toast(Loc.t("save_success_toast") % [GameData.active_slot, GameData.player_name])
	return true


func _on_manual_save_pressed() -> void:
	_perform_manual_save()


func _on_home_save_game() -> void:
	_close_safehouse_overlay()
	_perform_manual_save()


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
	if car == null or is_on_foot:
		manual_box.visible = false
		return
	var is_manual: bool = car.transmission_mode == CarPhysics.TransmissionMode.MANUAL
	var tr_base: String = "MT" if is_manual else "AT"
	btn_trans.text = ("%s [G]" % tr_base) if _is_desktop_mode() else tr_base
	manual_box.visible = is_manual and (not _is_desktop_mode())
	lbl_gear.text = car.get_gear_label()
	_refresh_u1_dropdown_texts()


func _set_steer_mode(mode_idx: int) -> void:
	steer_mode = clampi(mode_idx, 0, 3)
	_clear_inputs()
	GameConfig.set_setting("steer_mode", steer_mode, true)
	_apply_steer_mode_ui()


func _sync_ctrl_settings_buttons() -> void:
	for idx: int in range(_btn_ctrl_modes.size()):
		_btn_ctrl_modes[idx].modulate = Color(0.98, 0.58, 0.16) if idx == steer_mode else Color(0.75, 0.80, 0.88)


func _set_auto_accel(enabled: bool) -> void:
	auto_accel_enabled = enabled
	if not auto_accel_enabled:
		_joy_reverse_active = false
		_joy_knob_offset_y = 0.0
	GameConfig.set_setting("auto_accel", auto_accel_enabled, true)
	_sync_accel_settings_buttons()
	_refresh_gas_pedal_ui()
	_refresh_joystick_reverse_indicator()


func _sync_accel_settings_buttons() -> void:
	if btn_accel_manual != null:
		btn_accel_manual.modulate = Color(0.98, 0.58, 0.16) if not auto_accel_enabled else Color(0.75, 0.80, 0.88)
	if btn_accel_auto != null:
		btn_accel_auto.modulate = Color(0.98, 0.58, 0.16) if auto_accel_enabled else Color(0.75, 0.80, 0.88)


func _refresh_gas_pedal_ui() -> void:
	if lbl_gas != null:
		if auto_accel_enabled:
			lbl_gas.text = _tr("hud_pedal_gas_auto")
			lbl_gas.add_theme_font_size_override("font_size", 21)
		else:
			lbl_gas.text = Loc.t("hud_pedal_gas")
			lbl_gas.add_theme_font_size_override("font_size", 26)
	_refresh_u2_auto_pill_ui()


func _on_cycle_steer_mode() -> void:
	_set_steer_mode((steer_mode + 1) % 4)


func _apply_steer_mode_ui() -> void:
	var is_desk: bool = _is_desktop_mode()
	left_btn_box.visible = (not is_desk) and (not is_on_foot) and (steer_mode == SteerMode.BUTTONS)
	wheel_pad.visible = (not is_desk) and (not is_on_foot) and (steer_mode == SteerMode.WHEEL)
	if _joy_zone != null:
		_joy_zone.visible = (not is_desk) and (is_on_foot or (steer_mode == SteerMode.JOYSTICK))
		if _joy_zone.visible:
			_joy_layout_ready = false
			_reset_joystick_touch(true)
		_refresh_joystick_mode_decor()
	gyro_panel.visible = (not is_desk) and (not is_on_foot) and (steer_mode == SteerMode.GYRO)
	if btn_ctrl != null and is_desk:
		btn_ctrl.visible = false
	match steer_mode:
		SteerMode.BUTTONS:
			btn_ctrl.text = Loc.t("hud_ctrl_btn")
		SteerMode.WHEEL:
			btn_ctrl.text = Loc.t("hud_ctrl_wheel")
		SteerMode.JOYSTICK:
			btn_ctrl.text = _tr("hud_ctrl_joy")
		SteerMode.GYRO:
			btn_ctrl.text = Loc.t("hud_ctrl_gyro")
	_sync_ctrl_settings_buttons()
	_refresh_u1_dropdown_texts()
	_layout_u2_safe_areas(_safe_left_vp, _safe_right_vp)


func _on_cycle_camera() -> void:
	if follow_cam != null:
		var c_lbl: String = follow_cam.cycle_view_mode()
		btn_cam.text = ("%s [C]" % c_lbl) if _is_desktop_mode() else c_lbl


func _on_reset_car() -> void:
	if car == null:
		return
	if is_on_foot and player_char != null:
		var safe_pos: Vector3 = _find_safe_exit_pos()
		player_char.global_position = safe_pos
		player_char.velocity = Vector3.ZERO
		_show_toast(_tr("hud_toast_char_reset"))
		return
	if car.vehicle_health <= 0.0:
		_open_totalled_overlay()
		return
	_has_prev_car_pos = false
	# Unstick safety: if car got clipped inside Central Roundabout monument (0, 0), push onto ring road
	var c_xz := Vector2(car.global_position.x, car.global_position.z)
	if c_xz.length() < 34.0:
		var out_dir: Vector2 = c_xz.normalized() if c_xz.length_squared() > 0.25 else Vector2(0.0, 1.0)
		var ring_p := Vector3(out_dir.x * 39.0, 0.48, out_dir.y * 39.0)
		var tangent_yaw: float = atan2(-out_dir.y, out_dir.x)
		car.place_on_race_grid(ring_p, tangent_yaw)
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
	var diag_auth_open: bool = (_diag_auth_overlay != null and _diag_auth_overlay.visible)
	var diag_open: bool = (_diag_overlay != null and _diag_overlay.visible)
	var rs_open: bool = (_race_setup_overlay != null and _race_setup_overlay.visible)
	var mm_open: bool = (_mission_menu_overlay != null and _mission_menu_overlay.visible)
	var home_open: bool = (_safehouse_overlay != null and _safehouse_overlay.visible)
	var tot_open: bool = (_totalled_overlay != null and _totalled_overlay.visible)
	var story_dlg_open: bool = (_story_ui != null and bool(_story_ui.call("is_dialog_open")))
	var story_intro_open: bool = (_story_ui != null and bool(_story_ui.call("is_intro_open")))
	return settings_overlay.visible or update_overlay.visible or world_map_overlay.visible or diag_auth_open or diag_open or rs_open or mm_open or home_open or tot_open or story_dlg_open or story_intro_open


func _input(event: InputEvent) -> void:
	var vp: Viewport = get_viewport()
	var is_desk: bool = _is_desktop_mode()
	if is_desk and event is InputEventKey:
		var gke: InputEventKey = event as InputEventKey
		if gke.keycode == KEY_F11 and gke.pressed and not gke.echo:
			_toggle_fullscreen_window()
			if vp != null:
				vp.set_input_as_handled()
			return
		# Absorb TAB so Godot ui_focus_next never moves focus away from driving controls
		if gke.keycode == KEY_TAB:
			var auth_typing: bool = (_diag_auth_overlay != null and _diag_auth_overlay.visible)
			if not auth_typing and vp != null:
				vp.set_input_as_handled()
				return

	if _modal_open():
		var focus_ctrl: Control = vp.gui_get_focus_owner() if vp != null else null
		var typing_text: bool = (focus_ctrl is LineEdit or focus_ctrl is TextEdit)
		if _story_ui != null and bool(_story_ui.call("is_dialog_open")):
			if event is InputEventKey and event.pressed and not event.echo:
				var dkey: int = (event as InputEventKey).keycode
				if dkey == KEY_SPACE or dkey == KEY_ENTER or dkey == KEY_KP_ENTER:
					_story_ui.call("advance_dialog")
					if vp != null:
						vp.set_input_as_handled()
				elif dkey == KEY_ESCAPE:
					_story_ui.call("skip_dialog")
					if vp != null:
						vp.set_input_as_handled()
			return
		if _story_ui != null and bool(_story_ui.call("is_intro_open")):
			if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
				_story_ui.call("hide_intro_card")
				_on_story_ui_intro_action(false)
				if vp != null:
					vp.set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var mkey: int = (event as InputEventKey).keycode
			if (not typing_text) and is_desk and mkey == KEY_P and world_map_overlay.visible:
				world_map_overlay.visible = false
				if vp != null:
					vp.set_input_as_handled()
				return
			if (not typing_text) and is_desk and mkey == KEY_M and _mission_menu_overlay != null and _mission_menu_overlay.visible:
				_mission_menu_overlay.visible = false
				if vp != null:
					vp.set_input_as_handled()
				return
			if mkey == KEY_ESCAPE:
				if _safehouse_overlay != null and _safehouse_overlay.visible:
					_close_safehouse_overlay()
				elif _race_setup_overlay != null and _race_setup_overlay.visible:
					_race_setup_overlay.visible = false
				elif _mission_menu_overlay != null and _mission_menu_overlay.visible:
					_mission_menu_overlay.visible = false
				elif _diag_auth_overlay != null and _diag_auth_overlay.visible:
					_close_diag_auth_panel()
				elif _diag_overlay != null and _diag_overlay.visible:
					_close_diag_panel()
				elif update_overlay.visible:
					update_overlay.visible = false
				elif world_map_overlay.visible:
					world_map_overlay.visible = false
				elif settings_overlay.visible:
					_on_close_settings()
				if vp != null:
					vp.set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		var ev: InputEventScreenTouch = event as InputEventScreenTouch
		if ev.pressed:
			var act: String = _hit_test_pad(ev.position)
			if act == "wheel":
				_wheel_touch_id = ev.index
				_update_wheel_from_pos(ev.position)
			elif act == "joystick":
				if _joy_touch_id == -1:
					_joy_touch_id = ev.index
					_start_joystick_touch(ev.position)
			elif act == "foot_jump":
				_foot_jump_queued = true
				_active_touches[ev.index] = act
			elif act == "foot_sprint":
				_active_touches[ev.index] = act
			elif act != "":
				_active_touches[ev.index] = act
			elif is_on_foot and _is_point_in_camera_orbit_area(ev.position) and _cam_drag_touch_id == -1:
				_cam_drag_touch_id = ev.index
				_cam_drag_last_pos = ev.position
		else:
			if ev.index == _wheel_touch_id:
				_wheel_touch_id = -1
				_wheel_steer_val = 0.0
			if ev.index == _joy_touch_id:
				_reset_joystick_touch(false)
			if ev.index == _cam_drag_touch_id:
				_cam_drag_touch_id = -1
			_active_touches.erase(ev.index)
	elif event is InputEventScreenDrag:
		var ev: InputEventScreenDrag = event as InputEventScreenDrag
		if ev.index == _joy_touch_id:
			_update_joystick_from_pos(ev.position)
		elif ev.index == _wheel_touch_id:
			_update_wheel_from_pos(ev.position)
		elif ev.index == _cam_drag_touch_id and is_on_foot:
			var d_pos: Vector2 = ev.position - _cam_drag_last_pos
			_cam_drag_last_pos = ev.position
			if follow_cam != null:
				follow_cam.add_orbit_delta(d_pos.x, d_pos.y)
		elif _active_touches.has(ev.index):
			var new_act: String = _hit_test_pad(ev.position)
			if new_act != "" and new_act != "wheel" and new_act != "joystick":
				_active_touches[ev.index] = new_act
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or (is_desk and is_on_foot and mb.button_index == MOUSE_BUTTON_RIGHT):
			if mb.pressed:
				var act: String = "" if mb.button_index == MOUSE_BUTTON_RIGHT else _hit_test_pad(mb.position)
				if act == "wheel":
					_mouse_action = "wheel"
					_update_wheel_from_pos(mb.position)
				elif act == "joystick":
					_mouse_action = "joystick"
					_start_joystick_touch(mb.position)
				elif act == "foot_jump":
					_mouse_action = "foot_jump"
					_foot_jump_queued = true
				elif act != "":
					_mouse_action = act
				elif is_on_foot and _is_point_in_camera_orbit_area(mb.position):
					_cam_mouse_dragging = true
					_cam_drag_last_pos = mb.position
			else:
				if _mouse_action == "wheel":
					_wheel_steer_val = 0.0
				elif _mouse_action == "joystick":
					_reset_joystick_touch(false)
				_cam_mouse_dragging = false
				_mouse_action = ""
	elif event is InputEventMouseMotion:
		var mm_ev: InputEventMouseMotion = event as InputEventMouseMotion
		if _mouse_action == "wheel":
			_update_wheel_from_pos(mm_ev.position)
		elif _mouse_action == "joystick":
			_update_joystick_from_pos(mm_ev.position)
		elif _cam_mouse_dragging and is_on_foot:
			var md: Vector2 = mm_ev.position - _cam_drag_last_pos
			_cam_drag_last_pos = mm_ev.position
			if follow_cam != null:
				follow_cam.add_orbit_delta(md.x, md.y)
	elif event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event as InputEventKey
		if is_desk:
			# Confirmed Fasa W2 Windows Desktop Keymap (zero conflicts with UI focus / on-foot)
			if ke.keycode == KEY_E or ke.keycode == KEY_F:
				if is_on_foot:
					_try_enter_car()
				else:
					_try_exit_car()
				if vp != null:
					vp.set_input_as_handled()
			elif (ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_T) and _story_ui != null and bool(_story_ui.call("is_interact_visible")):
				_on_story_ui_interact_pressed()
				if vp != null:
					vp.set_input_as_handled()
			elif ke.keycode == KEY_SPACE and is_on_foot:
				_foot_jump_queued = true
				if vp != null:
					vp.set_input_as_handled()
			elif ke.keycode == KEY_Q or ke.keycode == KEY_R:
				_on_reset_car()
				if vp != null:
					vp.set_input_as_handled()
			elif ke.keycode == KEY_P:
				_on_open_world_map()
				if vp != null:
					vp.set_input_as_handled()
			elif ke.keycode == KEY_M:
				_on_quick_mission()
				if vp != null:
					vp.set_input_as_handled()
			elif ke.keycode == KEY_C and not is_on_foot:
				_on_cycle_camera()
			elif ke.keycode == KEY_G and not is_on_foot:
				_on_toggle_trans()
			elif ke.keycode == KEY_X and car != null and not is_on_foot:
				car.shift_up()
			elif ke.keycode == KEY_Z and car != null and not is_on_foot:
				car.shift_down()
			elif ke.keycode == KEY_B and _wanted_stars > 0:
				_on_pay_fine_pressed()
			elif ke.keycode == KEY_H and _spont_available and not is_on_foot:
				_on_spontaneous_challenge_pressed()
			elif ke.keycode == KEY_ESCAPE:
				_on_open_settings()
				if vp != null:
					vp.set_input_as_handled()
		else:
			if ke.keycode == KEY_F:
				if is_on_foot:
					_try_enter_car()
				else:
					_try_exit_car()
			elif ke.keycode == KEY_SPACE and is_on_foot:
				_foot_jump_queued = true
			elif ke.keycode == KEY_C and not is_on_foot:
				_on_cycle_camera()
			elif ke.keycode == KEY_R:
				_on_reset_car()
			elif ke.keycode == KEY_M and not is_on_foot:
				_on_toggle_trans()
			elif ke.keycode == KEY_ESCAPE:
				_on_open_settings()
			elif ke.keycode == KEY_E and car != null and not is_on_foot:
				car.shift_up()
			elif ke.keycode == KEY_Q and car != null and not is_on_foot:
				car.shift_down()
			elif ke.keycode == KEY_P and _wanted_stars > 0:
				_on_pay_fine_pressed()
			elif ke.keycode == KEY_H and _spont_available and not is_on_foot:
				_on_spontaneous_challenge_pressed()
			elif (ke.keycode == KEY_T or (ke.keycode == KEY_E and is_on_foot)) and _story_ui != null and bool(_story_ui.call("is_interact_visible")):
				_on_story_ui_interact_pressed()


func _hit_test_pad(pos: Vector2) -> String:
	if _story_ui != null and bool(_story_ui.call("is_point_on_interact_button", pos)):
		return ""
	if is_on_foot:
		if _pad_foot_jump != null and _pad_foot_jump.visible and _pad_foot_jump.get_global_rect().has_point(pos):
			return "foot_jump"
		if _pad_foot_sprint != null and _pad_foot_sprint.visible and _pad_foot_sprint.get_global_rect().has_point(pos):
			return "foot_sprint"
		if _btn_enter_car != null and _btn_enter_car.visible and _btn_enter_car.get_global_rect().has_point(pos):
			return ""
		if _is_point_in_joystick_zone(pos):
			return "joystick"
		return ""
	if _btn_exit_car != null and _btn_exit_car.visible and _btn_exit_car.get_global_rect().has_point(pos):
		return ""
	if _u2_btn_auto != null and _u2_btn_auto.visible and _u2_btn_auto.get_global_rect().has_point(pos):
		return ""
	if _u2_btn_headlight != null and _u2_btn_headlight.visible and _u2_btn_headlight.get_global_rect().has_point(pos):
		return ""
	if _u2_btn_wrench != null and _u2_btn_wrench.visible and _u2_btn_wrench.get_global_rect().has_point(pos):
		return ""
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
	elif steer_mode == SteerMode.JOYSTICK:
		if _is_point_in_joystick_zone(pos):
			return "joystick"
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
			GameData.record_world_session_stats(0.0, step_m / 1000.0, car.speed_kmh)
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
	if _diag_tap_debounce > 0.0:
		_diag_tap_debounce = maxf(0.0, _diag_tap_debounce - delta)
	if _diag_tap_reset_timer > 0.0:
		_diag_tap_reset_timer -= delta
		if _diag_tap_reset_timer <= 0.0:
			_diag_tap_count = 0
	if _diag_reset_confirm_timer > 0.0:
		_diag_reset_confirm_timer -= delta
		if _diag_reset_confirm_timer <= 0.0:
			_diag_reset_confirm_timer = 0.0
			_refresh_diag_ui()
			if _diag_overlay != null and _diag_overlay.visible and _lbl_diag_status != null:
				_lbl_diag_status.text = Loc.t("diag_status_session")
	if _diag_auth_overlay != null and _diag_auth_overlay.visible:
		var rem_lock: int = _get_diag_lockout_remaining_sec()
		if rem_lock != _diag_last_lock_sec:
			_diag_last_lock_sec = rem_lock
			_apply_diag_auth_lock_state(rem_lock)

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			lbl_toast.visible = false

	if _race_go_flash_timer > 0.0:
		_race_go_flash_timer -= delta
		if _race_go_flash_timer <= 0.0 and _lbl_race_countdown != null:
			_lbl_race_countdown.visible = false

	if _gps_preview_target != Vector2.INF and car != null:
		var active_p3: Vector3 = player_char.global_position if (is_on_foot and player_char != null) else car.global_position
		var p_xz := Vector2(active_p3.x, active_p3.z)
		if p_xz.distance_to(_gps_preview_target) < 18.0:
			_gps_preview_target = Vector2.INF
			if mission_mgr != null:
				mission_mgr.clear_gps_preview()
			if mission_mgr == null or mission_mgr.active_mission_id == "":
				if minimap != null:
					minimap.set_mission_marker(Vector2.INF)
				if world_map_canvas != null:
					world_map_canvas.active_target = Vector2.INF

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
		car.ui_hold_brake = true
		if _story_ui != null:
			_story_ui.call("set_interact_suppressed", true)
		if _btn_spont_challenge != null:
			_btn_spont_challenge.visible = false
		if _btn_exit_car != null:
			_btn_exit_car.visible = false
		if is_on_foot and player_char != null:
			player_char.set("move_input", Vector2.ZERO)
			player_char.set("sprint_held", false)
		car.analog_steer_direct = false
		car.input_throttle = 0.0
		car.input_brake = 0.0
		car.input_steer = 0.0
		car.input_handbrake = true
		car.input_nos = false
		_prev_car_pos = car.global_position
		_has_prev_car_pos = true
		lbl_meta.text = "v%s  |  %d FPS" % [GameConfig.app_version, Engine.get_frames_per_second()]
		return

	if is_on_foot and player_char != null:
		_process_on_foot(delta)
		return

	car.ui_hold_brake = false
	if _story_ui != null:
		_story_ui.call("set_interact_suppressed", false)
	_update_exit_car_button()
	_update_safehouse_pad_check(delta)
	if car.vehicle_health <= 0.0:
		_totalled_coast_timer += delta
		if (car.speed_kmh <= 6.0 and _totalled_coast_timer >= 0.45) or _totalled_coast_timer >= 3.2:
			_open_totalled_overlay()
			return
	else:
		_totalled_coast_timer = 0.0
		_totalled_wait_ready = false
	if _btn_spont_challenge != null:
		_btn_spont_challenge.visible = _spont_available
		if _spont_available:
			_spont_pulse_t += delta * 6.0
			var glow: float = 0.86 + 0.14 * absf(sin(_spont_pulse_t))
			_btn_spont_challenge.modulate = Color(1.0, glow, glow, 1.0)

	GameData.record_world_session_stats(delta, 0.0, car.speed_kmh)
	_update_drive_distance_earnings()
	_update_bonus_income_trackers(delta)
	_update_mission_button_pulse(delta)

	var manual_gas: float = 1.0 if (_has_action("gas") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0
	var manual_brake: float = 1.0 if (_has_action("brake") or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0
	var hb: bool = _has_action("handbrake") or Input.is_key_pressed(KEY_SPACE)
	var nos_pressed: bool = _has_action("nos") or (Input.is_key_pressed(KEY_TAB) if _is_desktop_mode() else (Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_N)))

	# Patch 6.35: Low-Speed Joystick Pull-Down Reverse (active in AUTO Acceleration mode)
	var joy_rev_brake: bool = auto_accel_enabled and (steer_mode == SteerMode.JOYSTICK) and _joy_active and _joy_reverse_active
	var brake: float = 1.0 if (manual_brake > 0.1 or joy_rev_brake) else 0.0

	# Patch 6.34: Smart Auto Acceleration (Touch-to-Go on Joystick/Wheel; Full Auto on Buttons/Gyro)
	var auto_gas_active: bool = false
	if auto_accel_enabled and brake < 0.1:
		if steer_mode == SteerMode.JOYSTICK:
			auto_gas_active = _joy_active
		elif steer_mode == SteerMode.WHEEL:
			auto_gas_active = (_wheel_touch_id != -1) or (_mouse_action == "wheel")
		else:
			auto_gas_active = not hb
	var gas: float = 1.0 if (manual_gas > 0.1 or auto_gas_active) else 0.0

	var steer: float = 0.0
	if steer_mode == SteerMode.BUTTONS:
		if _has_action("left"):
			steer += 1.0
		if _has_action("right"):
			steer -= 1.0
	elif steer_mode == SteerMode.WHEEL:
		steer = _wheel_steer_val
		wheel_visual.rotation = -_wheel_steer_val * 1.45
		if _u2_wheel_icon != null:
			_u2_wheel_icon.rotation = -_wheel_steer_val * 1.45
	elif steer_mode == SteerMode.JOYSTICK:
		steer = _joy_steer_val
		_update_joystick_visual(delta)
	elif steer_mode == SteerMode.GYRO:
		var accel: Vector3 = Input.get_accelerometer()
		var tilt: float = clampf(-accel.y / 5.2, -1.0, 1.0)
		if absf(tilt) < 0.07:
			tilt = 0.0
		steer = tilt
		gyro_bar.value = 50.0 - steer * 50.0

	var key_left: bool = Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var key_right: bool = Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	if key_left:
		steer = clampf(steer + 1.0, -1.0, 1.0)
	if key_right:
		steer = clampf(steer - 1.0, -1.0, 1.0)

	car.analog_steer_direct = (not _is_desktop_mode()) and (steer_mode != SteerMode.BUTTONS) and (not key_left) and (not key_right)
	car.input_throttle = gas
	car.input_brake = brake
	car.input_handbrake = hb
	car.input_nos = nos_pressed
	car.input_steer = steer

	if auto_accel_enabled:
		if manual_gas > 0.1:
			pad_gas.modulate.a = 1.0
		elif auto_gas_active:
			pad_gas.modulate.a = 0.62
		else:
			pad_gas.modulate.a = 0.36
	else:
		pad_gas.modulate.a = 1.0 if gas > 0.1 else 0.72
	var eng_dead: bool = (car.vehicle_health <= 0.0)
	var nos_locked_dmg: bool = (car.vehicle_health <= 25.0)
	if eng_dead:
		pad_gas.modulate.a = 0.28
		pad_nos.modulate = Color(0.65, 0.28, 0.28, 0.55)
		lbl_nos.text = Loc.t("hud_nos_dead")
	elif nos_locked_dmg:
		pad_nos.modulate = Color(1.0, 0.42, 0.30, 0.68)
		lbl_nos.text = Loc.t("hud_nos_locked")
	else:
		pad_nos.modulate = Color(1.0, 1.0, 1.0, 1.0 if car.is_nos_active else 0.78)
		lbl_nos.text = "NOS %d%%" % int(round(car.nos_charge))
	_refresh_desktop_nos_pill(eng_dead, nos_locked_dmg)
	pad_brake.modulate.a = 1.0 if brake > 0.1 else 0.72
	pad_handbrake.modulate.a = 1.0 if hb else 0.72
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

	var state_tag: String = Loc.t("hud_state_dead") if eng_dead else (Loc.t("hud_state_limp") if nos_locked_dmg else ("NOS!" if car.is_nos_active else ("DRIFT" if car.is_drifting else ("HB" if hb else ("LIMITER" if car.rev_limiter_active else "RPM %d" % int(car.current_rpm))))))
	if eng_dead:
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.30, 0.26))
	elif nos_locked_dmg:
		lbl_status.add_theme_color_override("font_color", Color(1.0, 0.64, 0.22))
	else:
		lbl_status.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	var total_km_f: float = float(_session_km) + (_drive_dist_m / DRIVE_EARN_METERS)
	if car.vehicle_health < 99.5:
		lbl_status.text = Loc.t("hud_status_hp") % [state_tag, int(round(car.vehicle_health)), total_km_f]
	else:
		lbl_status.text = Loc.t("hud_status_style") % [state_tag, total_km_f, _total_style_points]

	_update_u1_live_hud(delta, rpm_pct, eng_dead, nos_locked_dmg, state_tag)
	_update_u2_live_hud(delta)
	lbl_meta.text = "v%s  |  %d FPS" % [GameConfig.app_version, Engine.get_frames_per_second()]


# ==============================================================================
# PATCH 6.27b — AI RACE HUD, DIFFICULTY SETUP MODAL & FULL MISSION MENU
# ==============================================================================
func _make_flat_style(bg_col: Color, border_col: Color, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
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


func _build_race_hud_widgets() -> void:
	# 1. Live Race Position & Lap Pill Banner
	_race_badge_panel = PanelContainer.new()
	_race_badge_panel.name = "RaceBadgePanel"
	_race_badge_panel.visible = false
	_race_badge_panel.anchors_preset = Control.PRESET_CENTER_TOP
	_race_badge_panel.anchor_left = 0.5
	_race_badge_panel.anchor_right = 0.5
	_race_badge_panel.offset_left = -215.0
	_race_badge_panel.offset_top = 74.0
	_race_badge_panel.offset_right = 215.0
	_race_badge_panel.offset_bottom = 116.0
	_race_badge_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_race_badge_panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.05, 0.10, 0.18, 0.88),
		Color(0.14, 0.92, 0.96, 0.88),
		12,
		2
	))
	add_child(_race_badge_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_bottom", 4)
	_race_badge_panel.add_child(m)

	_lbl_race_badge = Label.new()
	_lbl_race_badge.text = "POS 1/4  |  LAP 1/2"
	_lbl_race_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_race_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_race_badge.add_theme_font_size_override("font_size", 18)
	_lbl_race_badge.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	m.add_child(_lbl_race_badge)

	# 2. Big Center Countdown Overlay (3 - 2 - 1 - GO!)
	_lbl_race_countdown = Label.new()
	_lbl_race_countdown.name = "LblRaceCountdown"
	_lbl_race_countdown.visible = false
	_lbl_race_countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_race_countdown.set_anchors_preset(Control.PRESET_CENTER)
	_lbl_race_countdown.offset_left = -220.0
	_lbl_race_countdown.offset_top = -90.0
	_lbl_race_countdown.offset_right = 220.0
	_lbl_race_countdown.offset_bottom = 60.0
	_lbl_race_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_race_countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_race_countdown.add_theme_font_size_override("font_size", 92)
	_lbl_race_countdown.add_theme_color_override("font_color", Color(1.0, 0.84, 0.16))
	_lbl_race_countdown.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12, 1.0))
	_lbl_race_countdown.add_theme_constant_override("outline_size", 12)
	add_child(_lbl_race_countdown)


func _on_race_hud_updated(active: bool, info: Dictionary) -> void:
	if _race_badge_panel == null or _lbl_race_badge == null:
		return
	if not active:
		_race_badge_panel.visible = false
		_last_countdown_shown = 0
		if _race_go_flash_timer <= 0.0 and _lbl_race_countdown != null:
			_lbl_race_countdown.visible = false
		_layout_top_center_panels()
		return

	_race_badge_panel.visible = true
	var pos_v: int = int(info.get("pos", 1))
	var tot_v: int = int(info.get("total", 2))
	var lap_v: int = int(info.get("lap", 1))
	var tot_laps: int = int(info.get("total_laps", 1))
	var cd_v: int = int(info.get("countdown", 0))
	var is_leg: bool = bool(info.get("is_legal", true))
	var diff_v: int = int(info.get("difficulty", 1))
	var diff_lbl: String = MissionManager.get_difficulty_label(diff_v)

	var border_col: Color = Color(0.14, 0.94, 0.84, 0.92) if is_leg else Color(0.98, 0.22, 0.72, 0.92)
	_race_badge_panel.add_theme_stylebox_override("panel", _make_flat_style(Color(0.05, 0.09, 0.16, 0.90), border_col, 12, 2))

	var pos_col: Color = Color(0.99, 0.84, 0.18) if pos_v == 1 else (Color(0.84, 0.92, 1.0) if pos_v == 2 else Color(0.96, 0.56, 0.34))
	_lbl_race_badge.add_theme_color_override("font_color", pos_col)
	if tot_laps > 1:
		_lbl_race_badge.text = "POS %d/%d  |  LAP %d/%d  |  %s" % [pos_v, tot_v, lap_v, tot_laps, diff_lbl]
	else:
		_lbl_race_badge.text = "POS %d/%d  |  %s" % [pos_v, tot_v, diff_lbl]

	if _lbl_race_countdown != null:
		if cd_v > 0:
			_last_countdown_shown = cd_v
			_race_go_flash_timer = 0.0
			_lbl_race_countdown.visible = true
			_lbl_race_countdown.text = str(cd_v)
			if cd_v == 3:
				_lbl_race_countdown.add_theme_color_override("font_color", Color(1.0, 0.32, 0.22))
			elif cd_v == 2:
				_lbl_race_countdown.add_theme_color_override("font_color", Color(1.0, 0.72, 0.16))
			else:
				_lbl_race_countdown.add_theme_color_override("font_color", Color(0.98, 0.96, 0.24))
		elif _last_countdown_shown > 0:
			_last_countdown_shown = 0
			_race_go_flash_timer = 0.95
			_lbl_race_countdown.visible = true
			_lbl_race_countdown.text = "GO!"
			_lbl_race_countdown.add_theme_color_override("font_color", Color(0.22, 0.98, 0.52))

	_layout_top_center_panels()


func _build_race_setup_overlay() -> void:
	_race_setup_overlay = ColorRect.new()
	_race_setup_overlay.name = "RaceSetupOverlay"
	_race_setup_overlay.visible = false
	_race_setup_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_race_setup_overlay.color = Color(0.02, 0.03, 0.06, 0.80)
	add_child(_race_setup_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_race_setup_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.05, 0.08, 0.14, 0.97),
		Color(0.98, 0.54, 0.16, 0.90),
		16,
		2
	))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_lbl_rs_title = Label.new()
	_lbl_rs_title.text = Loc.t("ui_race_setup_title")
	_lbl_rs_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_rs_title.add_theme_font_size_override("font_size", 22)
	_lbl_rs_title.add_theme_color_override("font_color", Color(0.98, 0.56, 0.16))
	vbox.add_child(_lbl_rs_title)

	_lbl_rs_name = Label.new()
	_lbl_rs_name.text = ""
	_lbl_rs_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_rs_name.add_theme_font_size_override("font_size", 20)
	_lbl_rs_name.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	vbox.add_child(_lbl_rs_name)

	_lbl_rs_cat = Label.new()
	_lbl_rs_cat.text = ""
	_lbl_rs_cat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_rs_cat.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_lbl_rs_cat)

	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 10)
	vbox.add_child(diff_row)

	_btn_rs_diffs.clear()
	for i in range(3):
		var b := Button.new()
		b.custom_minimum_size = Vector2(195, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		var diff_idx: int = i
		b.pressed.connect(func(): _select_race_difficulty(diff_idx))
		diff_row.add_child(b)
		_btn_rs_diffs.append(b)

	_lbl_rs_rule = Label.new()
	_lbl_rs_rule.text = ""
	_lbl_rs_rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_rs_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_rs_rule.add_theme_font_size_override("font_size", 14)
	_lbl_rs_rule.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94))
	vbox.add_child(_lbl_rs_rule)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	_btn_rs_cancel = Button.new()
	_btn_rs_cancel.text = Loc.t("ui_race_btn_cancel")
	_btn_rs_cancel.custom_minimum_size = Vector2(150, 46)
	_btn_rs_cancel.focus_mode = Control.FOCUS_NONE
	_btn_rs_cancel.add_theme_font_size_override("font_size", 16)
	_btn_rs_cancel.pressed.connect(func(): _race_setup_overlay.visible = false)
	btn_row.add_child(_btn_rs_cancel)

	_btn_rs_start = Button.new()
	_btn_rs_start.text = Loc.t("ui_race_btn_start")
	_btn_rs_start.custom_minimum_size = Vector2(0, 46)
	_btn_rs_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_rs_start.focus_mode = Control.FOCUS_NONE
	_btn_rs_start.add_theme_font_size_override("font_size", 18)
	var start_sb: StyleBoxFlat = _make_flat_style(Color(0.10, 0.56, 0.30, 0.95), Color(0.42, 0.98, 0.64, 0.95), 10, 2)
	_btn_rs_start.add_theme_stylebox_override("normal", start_sb)
	_btn_rs_start.add_theme_stylebox_override("hover", start_sb)
	_btn_rs_start.add_theme_stylebox_override("pressed", start_sb)
	_btn_rs_start.pressed.connect(_on_confirm_start_race)
	btn_row.add_child(_btn_rs_start)


func _on_race_setup_requested(race_def: Dictionary) -> void:
	if race_def.is_empty() or _race_setup_overlay == null:
		return
	_pending_race_def = race_def
	_selected_race_diff = 1
	_clear_inputs()
	if _mission_menu_overlay != null:
		_mission_menu_overlay.visible = false
	_refresh_race_setup_ui()
	_race_setup_overlay.visible = true


func _select_race_difficulty(diff_idx: int) -> void:
	_selected_race_diff = clampi(diff_idx, 0, 2)
	_refresh_race_setup_ui()


func _refresh_race_setup_ui() -> void:
	if _pending_race_def.is_empty() or _lbl_rs_title == null:
		return
	_lbl_rs_title.text = Loc.t("ui_race_setup_title")
	_lbl_rs_name.text = Loc.t(str(_pending_race_def.get("title_key", "")))
	var is_leg: bool = bool(_pending_race_def.get("is_legal", true))
	_lbl_rs_cat.text = Loc.t("race_cat_legal") if is_leg else Loc.t("race_cat_illegal")
	_lbl_rs_cat.add_theme_color_override("font_color", Color(0.24, 0.94, 0.78) if is_leg else Color(0.98, 0.34, 0.62))

	var prizes: Array = _pending_race_def.get("prizes", [4500, 8500, 15000])
	var xps: Array = _pending_race_def.get("xps", [300, 550, 950])
	var rivals_arr: Array = _pending_race_def.get("rival_grids", [])
	var is_1v1: bool = rivals_arr.size() <= 1
	_lbl_rs_rule.text = Loc.t("ui_race_1v1_info") if is_1v1 else Loc.t("ui_race_podium_info")

	var diff_keys: Array[String] = ["diff_easy", "diff_med", "diff_hard"]
	var desc_keys: Array[String] = ["diff_easy_desc", "diff_med_desc", "diff_hard_desc"]
	var accent_cols: Array[Color] = [
		Color(0.28, 0.92, 0.52),
		Color(0.98, 0.76, 0.18),
		Color(0.98, 0.30, 0.24)
	]

	for i in range(3):
		if i >= _btn_rs_diffs.size():
			break
		var b: Button = _btn_rs_diffs[i]
		var p_rm: int = int(prizes[mini(i, prizes.size() - 1)])
		var p_xp: int = int(xps[mini(i, xps.size() - 1)])
		b.text = "%s
%s
%s" % [
			Loc.t(diff_keys[i]),
			Loc.t(desc_keys[i]),
			Loc.t("ui_race_prize_1st") % [p_rm, p_xp]
		]
		var is_sel: bool = (i == _selected_race_diff)
		var bg_c: Color = Color(0.14, 0.20, 0.30, 0.98) if is_sel else Color(0.08, 0.11, 0.18, 0.90)
		var bd_c: Color = accent_cols[i] if is_sel else Color(0.32, 0.38, 0.48, 0.65)
		var sb: StyleBoxFlat = _make_flat_style(bg_c, bd_c, 12, 3 if is_sel else 1)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.modulate = Color(1.0, 1.0, 1.0, 1.0) if is_sel else Color(0.82, 0.86, 0.92, 0.92)

	_btn_rs_cancel.text = Loc.t("ui_race_btn_cancel")
	_btn_rs_start.text = "%s (%s)" % [Loc.t("ui_race_btn_start"), Loc.t(diff_keys[_selected_race_diff])]


func _on_confirm_start_race() -> void:
	if _race_setup_overlay != null:
		_race_setup_overlay.visible = false
	if mission_mgr == null or _pending_race_def.is_empty():
		return
	var rid: String = str(_pending_race_def.get("id", ""))
	_pending_race_def = {}
	mission_mgr.start_race_by_id(rid, _selected_race_diff)


func _build_mission_menu_overlay() -> void:
	_mission_menu_overlay = ColorRect.new()
	_mission_menu_overlay.name = "MissionMenuOverlay"
	_mission_menu_overlay.visible = false
	_mission_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mission_menu_overlay.color = Color(0.02, 0.03, 0.06, 0.82)
	add_child(_mission_menu_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mission_menu_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 520)
	panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.05, 0.08, 0.14, 0.97),
		Color(0.98, 0.54, 0.16, 0.88),
		16,
		2
	))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_lbl_mm_title = Label.new()
	_lbl_mm_title.text = Loc.t("ui_mis_menu_title")
	_lbl_mm_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_mm_title.add_theme_font_size_override("font_size", 21)
	_lbl_mm_title.add_theme_color_override("font_color", Color(0.98, 0.58, 0.16))
	top_row.add_child(_lbl_mm_title)

	_btn_mm_close = Button.new()
	_btn_mm_close.text = Loc.t("ui_mis_btn_close")
	_btn_mm_close.custom_minimum_size = Vector2(96, 36)
	_btn_mm_close.focus_mode = Control.FOCUS_NONE
	_btn_mm_close.add_theme_font_size_override("font_size", 15)
	_btn_mm_close.pressed.connect(func(): _mission_menu_overlay.visible = false)
	top_row.add_child(_btn_mm_close)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tab_row)

	var tab_keys: Array[String] = ["ui_mis_tab_story", "ui_mis_tab_all", "ui_mis_tab_legal", "ui_mis_tab_illegal", "ui_mis_tab_jobs"]
	_btn_mm_tabs.clear()
	for i in range(tab_keys.size()):
		var tb := Button.new()
		tb.text = Loc.t(tab_keys[i])
		tb.custom_minimum_size = Vector2(0, 36)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", 14)
		var t_idx: int = i
		tb.pressed.connect(func(): _select_mission_tab(t_idx))
		tab_row.add_child(tb)
		_btn_mm_tabs.append(tb)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 390)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_mm_list_vbox = VBoxContainer.new()
	_mm_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mm_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_mm_list_vbox)


func _open_mission_menu() -> void:
	if _mission_menu_overlay == null or mission_mgr == null:
		return
	_close_u1_dropdown()
	_clear_inputs()
	_refresh_mission_menu_ui()
	_mission_menu_overlay.visible = true


func _select_mission_tab(tab_idx: int) -> void:
	_mm_active_tab = clampi(tab_idx, 0, 4)
	_refresh_mission_menu_ui()


func _refresh_race_and_menu_texts() -> void:
	if _lbl_mm_title != null:
		_lbl_mm_title.text = Loc.t("ui_mis_menu_title")
	if _btn_mm_close != null:
		_btn_mm_close.text = Loc.t("ui_mis_btn_close")
	var tab_keys: Array[String] = ["ui_mis_tab_story", "ui_mis_tab_all", "ui_mis_tab_legal", "ui_mis_tab_illegal", "ui_mis_tab_jobs"]
	for i in range(mini(_btn_mm_tabs.size(), tab_keys.size())):
		_btn_mm_tabs[i].text = Loc.t(tab_keys[i])
	if _race_setup_overlay != null and _race_setup_overlay.visible:
		_refresh_race_setup_ui()
	if _mission_menu_overlay != null and _mission_menu_overlay.visible:
		_refresh_mission_menu_ui()
	_refresh_safehouse_texts()
	_refresh_spontaneous_button_text()


func _refresh_mission_menu_ui() -> void:
	if _mm_list_vbox == null or mission_mgr == null:
		return
	for i in range(_btn_mm_tabs.size()):
		_btn_mm_tabs[i].modulate = Color(0.98, 0.58, 0.16) if i == _mm_active_tab else Color(0.76, 0.82, 0.90)

	for child: Node in _mm_list_vbox.get_children():
		child.queue_free()

	var p_xz := Vector2.ZERO
	if is_on_foot and player_char != null:
		p_xz = Vector2(player_char.global_position.x, player_char.global_position.z)
	elif car != null:
		p_xz = Vector2(car.global_position.x, car.global_position.z)

	# Tab 0: STORY & 48-Zone Turf Control
	if _mm_active_tab == 0 and _story_ui != null:
		_story_ui.call(
			"populate_story_tab",
			_mm_list_vbox,
			story_mgr,
			p_xz,
			Callable(self, "_on_menu_set_gps"),
			Callable(self, "_on_menu_start_story_mission"),
			Callable(self, "_on_menu_start_turf_contract"),
			Callable(self, "_on_menu_preview_story_dialog")
		)
		return

	var catalog: Array[Dictionary] = mission_mgr.get_all_mission_catalog()
	var filtered: Array[Dictionary] = []
	for item: Dictionary in catalog:
		var is_race: bool = bool(item.get("is_race", false))
		var is_leg: bool = bool(item.get("is_legal", false))
		if _mm_active_tab == 2 and not (is_race and is_leg):
			continue
		if _mm_active_tab == 3 and not (is_race and not is_leg):
			continue
		if _mm_active_tab == 4 and is_race:
			continue
		var st_pos: Vector2 = item["start"]
		item["dist"] = p_xz.distance_to(st_pos)
		filtered.append(item)

	# Simple sort: races first when on ALL tab, then nearest distance
	var n: int = filtered.size()
	for i in range(n):
		for j in range(i + 1, n):
			var a: Dictionary = filtered[i]
			var b: Dictionary = filtered[j]
			var a_rank: int = 0 if bool(a["is_race"]) else 1
			var b_rank: int = 0 if bool(b["is_race"]) else 1
			var swap_it: bool = false
			if _mm_active_tab == 1 and a_rank != b_rank:
				swap_it = b_rank < a_rank
			else:
				swap_it = float(b["dist"]) < float(a["dist"])
			if swap_it:
				filtered[i] = b
				filtered[j] = a

	for entry: Dictionary in filtered:
		_add_mission_menu_row(entry)


func _add_mission_menu_row(entry: Dictionary) -> void:
	var is_race: bool = bool(entry["is_race"])
	var is_leg: bool = bool(entry["is_legal"])
	var weather_ok: bool = bool(entry["weather_open"])
	var dist_m: float = float(entry.get("dist", 0.0))
	var start_pos: Vector2 = entry["start"]
	var entry_id: String = str(entry["id"])
	var title_str: String = str(entry["title"])
	var accent_c: Color = entry["color"]

	var row_panel := PanelContainer.new()
	row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bd_col: Color = Color(accent_c.r, accent_c.g, accent_c.b, 0.72) if weather_ok else Color(0.55, 0.25, 0.30, 0.65)
	row_panel.add_theme_stylebox_override("panel", _make_flat_style(Color(0.08, 0.12, 0.20, 0.92), bd_col, 10, 2))
	_mm_list_vbox.add_child(row_panel)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 12)
	mg.add_theme_constant_override("margin_top", 8)
	mg.add_theme_constant_override("margin_right", 12)
	mg.add_theme_constant_override("margin_bottom", 8)
	row_panel.add_child(mg)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	mg.add_child(hbox)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 2)
	hbox.add_child(info_vb)

	var lbl_t := Label.new()
	lbl_t.text = title_str
	lbl_t.add_theme_font_size_override("font_size", 15)
	lbl_t.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0) if weather_ok else Color(0.75, 0.72, 0.76))
	info_vb.add_child(lbl_t)

	var dist_txt: String = ("%dm" % int(round(dist_m))) if dist_m < 1000.0 else ("%.1f km" % (dist_m / 1000.0))
	var prizes: Array = entry["prizes"]
	var prize_txt: String = ""
	if is_race and prizes.size() >= 3:
		prize_txt = "RM %d - %d" % [int(prizes[0]), int(prizes[2])]
	else:
		prize_txt = "RM %d" % int(prizes[0])

	var cat_txt: String = Loc.t("race_cat_mission")
	if is_race:
		cat_txt = Loc.t("race_cat_legal") if is_leg else Loc.t("race_cat_illegal")
	var lock_suffix: String = "" if weather_ok else ("  " + Loc.t("ui_mis_locked_tag"))

	var lbl_sub := Label.new()
	lbl_sub.text = "%s  |  %s  |  %s%s" % [cat_txt, prize_txt, dist_txt, lock_suffix]
	lbl_sub.add_theme_font_size_override("font_size", 12)
	if not weather_ok:
		lbl_sub.add_theme_color_override("font_color", Color(0.98, 0.42, 0.42))
	elif is_race and is_leg:
		lbl_sub.add_theme_color_override("font_color", Color(0.32, 0.94, 0.80))
	elif is_race:
		lbl_sub.add_theme_color_override("font_color", Color(0.98, 0.48, 0.78))
	else:
		lbl_sub.add_theme_color_override("font_color", Color(0.94, 0.82, 0.42))
	info_vb.add_child(lbl_sub)

	var btn_gps := Button.new()
	btn_gps.text = Loc.t("ui_mis_btn_gps")
	btn_gps.custom_minimum_size = Vector2(92, 38)
	btn_gps.focus_mode = Control.FOCUS_NONE
	btn_gps.add_theme_font_size_override("font_size", 13)
	btn_gps.pressed.connect(func(): _on_menu_set_gps(start_pos, title_str, int(round(dist_m))))
	hbox.add_child(btn_gps)

	if dist_m <= 140.0:
		var btn_go := Button.new()
		btn_go.text = Loc.t("ui_mis_btn_start")
		btn_go.custom_minimum_size = Vector2(108, 38)
		btn_go.focus_mode = Control.FOCUS_NONE
		btn_go.add_theme_font_size_override("font_size", 13)
		var go_col: Color = Color(0.10, 0.54, 0.30, 0.94) if weather_ok else Color(0.38, 0.20, 0.24, 0.88)
		var go_sb: StyleBoxFlat = _make_flat_style(go_col, Color(0.45, 0.96, 0.65, 0.85) if weather_ok else Color(0.75, 0.35, 0.40, 0.75), 8, 1)
		btn_go.add_theme_stylebox_override("normal", go_sb)
		btn_go.add_theme_stylebox_override("hover", go_sb)
		btn_go.add_theme_stylebox_override("pressed", go_sb)
		btn_go.pressed.connect(func(): _on_menu_start_entry(entry_id, is_race))
		hbox.add_child(btn_go)


func _on_menu_set_gps(target_xz: Vector2, title_str: String, dist_m: int) -> void:
	_gps_preview_target = target_xz
	if mission_mgr != null:
		mission_mgr.set_gps_preview(target_xz)
	if minimap != null:
		minimap.set_mission_marker(target_xz)
	if world_map_canvas != null:
		world_map_canvas.active_target = target_xz
	if _mission_menu_overlay != null:
		_mission_menu_overlay.visible = false
	_show_toast(Loc.t("ui_mis_gps_set") % [title_str, dist_m])


func _on_menu_start_entry(entry_id: String, is_race: bool) -> void:
	if _mission_menu_overlay != null:
		_mission_menu_overlay.visible = false
	if mission_mgr == null:
		return
	if is_race:
		var r_def: Dictionary = mission_mgr.get_race_def_by_id(entry_id)
		mission_mgr.request_race_entry(r_def)
	else:
		mission_mgr.start_mission_by_id(entry_id)


func _on_menu_start_story_mission(mission_id: String) -> void:
	if _mission_menu_overlay != null:
		_mission_menu_overlay.visible = false
	if story_mgr != null and story_mgr.has_method("start_story_mission"):
		story_mgr.call("start_story_mission", mission_id)


func _on_menu_start_turf_contract(contract_id: String) -> void:
	if _mission_menu_overlay != null:
		_mission_menu_overlay.visible = false
	if story_mgr != null and story_mgr.has_method("start_turf_contract"):
		story_mgr.call("start_turf_contract", contract_id)


func _on_menu_preview_story_dialog() -> void:
	if _mission_menu_overlay != null:
		_mission_menu_overlay.visible = false
	if _story_ui != null:
		_story_ui.call("show_preview_dialog")


# ==============================================================================
# PATCH 6.28a — COASTAL SAFEHOUSE GARAGE SHORTCUT & NIGHT REST OVERLAY
# ==============================================================================
func _build_safehouse_overlay() -> void:
	_safehouse_overlay = ColorRect.new()
	_safehouse_overlay.name = "SafehouseOverlay"
	_safehouse_overlay.visible = false
	_safehouse_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safehouse_overlay.color = Color(0.02, 0.03, 0.06, 0.76)
	add_child(_safehouse_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safehouse_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.05, 0.09, 0.16, 0.97),
		Color(0.22, 0.86, 0.98, 0.90),
		16,
		2
	))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_lbl_home_title = Label.new()
	_lbl_home_title.text = Loc.t("home_title")
	_lbl_home_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_home_title.add_theme_font_size_override("font_size", 22)
	_lbl_home_title.add_theme_color_override("font_color", Color(0.28, 0.92, 1.0))
	vbox.add_child(_lbl_home_title)

	_lbl_home_sub = Label.new()
	_lbl_home_sub.text = Loc.t("home_subtitle")
	_lbl_home_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_home_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_home_sub.add_theme_font_size_override("font_size", 15)
	_lbl_home_sub.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	vbox.add_child(_lbl_home_sub)

	_btn_home_garage = Button.new()
	_btn_home_garage.text = Loc.t("home_btn_garage")
	_btn_home_garage.custom_minimum_size = Vector2(0, 48)
	_btn_home_garage.focus_mode = Control.FOCUS_NONE
	_btn_home_garage.add_theme_font_size_override("font_size", 17)
	var gar_sb: StyleBoxFlat = _make_flat_style(Color(0.10, 0.54, 0.30, 0.95), Color(0.42, 0.98, 0.64, 0.92), 10, 2)
	_btn_home_garage.add_theme_stylebox_override("normal", gar_sb)
	_btn_home_garage.add_theme_stylebox_override("hover", gar_sb)
	_btn_home_garage.add_theme_stylebox_override("pressed", gar_sb)
	_btn_home_garage.pressed.connect(_on_home_enter_garage)
	vbox.add_child(_btn_home_garage)

	_btn_home_night = Button.new()
	_btn_home_night.text = Loc.t("home_btn_night")
	_btn_home_night.custom_minimum_size = Vector2(0, 46)
	_btn_home_night.focus_mode = Control.FOCUS_NONE
	_btn_home_night.add_theme_font_size_override("font_size", 16)
	var night_sb: StyleBoxFlat = _make_flat_style(Color(0.18, 0.14, 0.42, 0.95), Color(0.82, 0.36, 0.98, 0.90), 10, 2)
	_btn_home_night.add_theme_stylebox_override("normal", night_sb)
	_btn_home_night.add_theme_stylebox_override("hover", night_sb)
	_btn_home_night.add_theme_stylebox_override("pressed", night_sb)
	_btn_home_night.pressed.connect(_on_home_rest_night)
	vbox.add_child(_btn_home_night)

	_btn_home_save = Button.new()
	_btn_home_save.text = Loc.t("home_btn_save")
	_btn_home_save.custom_minimum_size = Vector2(0, 46)
	_btn_home_save.focus_mode = Control.FOCUS_NONE
	_btn_home_save.add_theme_font_size_override("font_size", 16)
	var hsave_sb: StyleBoxFlat = _make_flat_style(Color(0.08, 0.36, 0.56, 0.95), Color(0.32, 0.86, 1.0, 0.92), 10, 2)
	_btn_home_save.add_theme_stylebox_override("normal", hsave_sb)
	_btn_home_save.add_theme_stylebox_override("hover", hsave_sb)
	_btn_home_save.add_theme_stylebox_override("pressed", hsave_sb)
	_btn_home_save.pressed.connect(_on_home_save_game)
	vbox.add_child(_btn_home_save)

	_btn_home_close = Button.new()
	_btn_home_close.text = Loc.t("home_btn_close")
	_btn_home_close.custom_minimum_size = Vector2(0, 44)
	_btn_home_close.focus_mode = Control.FOCUS_NONE
	_btn_home_close.add_theme_font_size_override("font_size", 16)
	_btn_home_close.pressed.connect(_close_safehouse_overlay)
	vbox.add_child(_btn_home_close)


func _refresh_safehouse_texts() -> void:
	if _lbl_home_title != null:
		_lbl_home_title.text = Loc.t("home_title")
	if _lbl_home_sub != null:
		_lbl_home_sub.text = Loc.t("home_subtitle")
	if _btn_home_garage != null:
		_btn_home_garage.text = Loc.t("home_btn_garage")
	if _btn_home_night != null:
		_btn_home_night.text = Loc.t("home_btn_night")
	if _btn_home_save != null:
		_btn_home_save.text = Loc.t("home_btn_save")
	if _btn_home_close != null:
		_btn_home_close.text = Loc.t("home_btn_close")


func _update_safehouse_pad_check(delta: float) -> void:
	if car == null or _safehouse_overlay == null:
		return
	_safehouse_prompt_cd = maxf(0.0, _safehouse_prompt_cd - delta)
	var ref_p3: Vector3 = player_char.global_position if (is_on_foot and player_char != null) else car.global_position
	var ref_xz := Vector2(ref_p3.x, ref_p3.z)
	var dist_home: float = ref_xz.distance_to(WorldMapData.PLAYER_GARAGE_PAD_XZ)

	if dist_home > 18.0:
		_left_safehouse_pad = true
		return

	if not _left_safehouse_pad or _safehouse_prompt_cd > 0.0:
		return

	if mission_mgr != null and mission_mgr.active_mission_id != "":
		return

	var slow_ok: bool = is_on_foot or (car.speed_kmh < 22.0)
	if dist_home < 7.8 and slow_ok:
		_clear_inputs()
		_refresh_safehouse_texts()
		_safehouse_overlay.visible = true


func _close_safehouse_overlay() -> void:
	if _safehouse_overlay != null:
		_safehouse_overlay.visible = false
	_left_safehouse_pad = false
	_safehouse_prompt_cd = 5.0


func _on_home_enter_garage() -> void:
	if wanted_sys != null and wanted_sys.wanted_level > 0 and not GameData.cheat_never_wanted:
		_close_safehouse_overlay()
		_show_toast(Loc.t("hud_garage_locked"))
		return
	_close_safehouse_overlay()
	_on_go_garage()


func _on_home_rest_night() -> void:
	var w_mode: int = GameConfig.get_weather_mode()
	var already_open: bool = (
		w_mode == GameConfig.WeatherMode.MALAM
		or w_mode == GameConfig.WeatherMode.TENGAH_MALAM
		or w_mode == GameConfig.WeatherMode.HUJAN_RENYAI
		or w_mode == GameConfig.WeatherMode.HUJAN_LEBAT
	)
	_close_safehouse_overlay()
	if already_open:
		_show_toast(Loc.t("home_already_night"))
	else:
		GameConfig.set_setting("weather_mode", GameConfig.WeatherMode.MALAM, true)
		_sync_settings_ui()
		_show_toast(Loc.t("home_night_toast"))


# ==============================================================================
# PATCH 6.28b — SPONTANEOUS HIGHWAY CHALLENGE BUTTON (CABAR LUMBA!)
# ==============================================================================
func _build_spontaneous_challenge_button() -> void:
	_btn_spont_challenge = Button.new()
	_btn_spont_challenge.name = "BtnSpontaneousChallenge"
	_btn_spont_challenge.visible = false
	_btn_spont_challenge.focus_mode = Control.FOCUS_NONE
	_btn_spont_challenge.anchors_preset = Control.PRESET_CENTER_BOTTOM
	_btn_spont_challenge.anchor_left = 0.5
	_btn_spont_challenge.anchor_top = 1.0
	_btn_spont_challenge.anchor_right = 0.5
	_btn_spont_challenge.anchor_bottom = 1.0
	_btn_spont_challenge.offset_left = -210.0
	_btn_spont_challenge.offset_top = -132.0
	_btn_spont_challenge.offset_right = 210.0
	_btn_spont_challenge.offset_bottom = -68.0
	_btn_spont_challenge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_btn_spont_challenge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_btn_spont_challenge.add_theme_font_size_override("font_size", 19)
	_btn_spont_challenge.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	var sb: StyleBoxFlat = _make_flat_style(
		Color(0.74, 0.10, 0.36, 0.95),
		Color(1.0, 0.78, 0.22, 0.96),
		14,
		3
	)
	_btn_spont_challenge.add_theme_stylebox_override("normal", sb)
	_btn_spont_challenge.add_theme_stylebox_override("hover", sb)
	_btn_spont_challenge.add_theme_stylebox_override("pressed", sb)
	_btn_spont_challenge.pressed.connect(_on_spontaneous_challenge_pressed)
	add_child(_btn_spont_challenge)


func _refresh_spontaneous_button_text() -> void:
	if _btn_spont_challenge == null or not _spont_available:
		return
	var diff_v: int = int(_spont_info.get("difficulty", 1))
	var diff_lbl: String = MissionManager.get_difficulty_label(diff_v)
	var prize_v: int = int(_spont_info.get("prize", 16000))
	var sp_txt: String = Loc.t("spont_btn_challenge") % [diff_lbl, prize_v]
	_btn_spont_challenge.text = ("%s [H]" % sp_txt) if _is_desktop_mode() else sp_txt


func _on_spontaneous_challenge_changed(available: bool, info: Dictionary) -> void:
	_spont_available = available
	_spont_info = info
	if _btn_spont_challenge == null:
		return
	if not available:
		_btn_spont_challenge.visible = false
		return
	_refresh_spontaneous_button_text()
	_btn_spont_challenge.visible = not _modal_open()


func _on_spontaneous_challenge_pressed() -> void:
	if not _spont_available or mission_mgr == null:
		return
	_spont_available = false
	if _btn_spont_challenge != null:
		_btn_spont_challenge.visible = false
	mission_mgr.accept_spontaneous_challenge()

# ==============================================================================
# PATCH 6.33 / 6.35 — FLOATING MLBB JOYSTICK + LOW-SPEED REVERSE + SAFE AREA
# ==============================================================================
func _on_viewport_size_changed() -> void:
	_apply_display_safe_area_margins()


func _apply_display_safe_area_margins() -> void:
	var win_sz: Vector2i = DisplayServer.window_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	var vp: Viewport = get_viewport()
	var vp_sz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)

	var safe_l: float = 0.0
	var safe_r: float = 0.0
	if (not _is_desktop_mode()) and win_sz.x > 0 and vp_sz.x > 0.0:
		var sx: float = vp_sz.x / float(win_sz.x)
		var left_px: int = maxi(safe_rect.position.x, 0)
		var right_px: int = maxi(win_sz.x - (safe_rect.position.x + safe_rect.size.x), 0)
		safe_l = clampf(float(left_px) * sx, 0.0, 180.0)
		safe_r = clampf(float(right_px) * sx, 0.0, 180.0)

	_safe_left_vp = safe_l
	_safe_right_vp = safe_r

	# Option 1: Automatic Display Safe Area + Minimum Cutout Margin for Joystick & Lower Controls
	var joy_left: float = maxf(safe_l + 10.0, MIN_JOY_SAFE_LEFT)
	if _joy_zone != null:
		_joy_zone.anchor_left = 0.0
		_joy_zone.anchor_right = 0.50
		_joy_zone.offset_left = joy_left
		_joy_zone.offset_top = 232.0
		_joy_zone.offset_right = 0.0
		_joy_zone.offset_bottom = 0.0
		_joy_layout_ready = false
		if not _joy_active and _joy_zone.size.x >= 10.0:
			_joy_ring_center_local = _get_joy_rest_local_center()
			_joy_layout_ready = true
			_apply_joystick_nodes_now()

	var ctrl_left: float = maxf(24.0, safe_l + 16.0)
	if left_btn_box != null:
		left_btn_box.offset_left = ctrl_left
		left_btn_box.offset_right = ctrl_left + 312.0
	if wheel_pad != null:
		wheel_pad.offset_left = ctrl_left + 10.0
		wheel_pad.offset_right = ctrl_left + 210.0
	if gyro_panel != null:
		gyro_panel.offset_left = ctrl_left
		gyro_panel.offset_right = ctrl_left + 240.0

	# Protect Right Pedals & Cluster if phone is rotated with front camera on the right side
	var right_in: float = maxf(24.0, safe_r + 14.0)
	var right_pedals: Control = get_node_or_null("RightPedals") as Control
	if right_pedals != null:
		right_pedals.offset_right = -right_in
		right_pedals.offset_left = -(right_in + 294.0)
	var cluster_panel: Control = get_node_or_null("ClusterPanel") as Control
	if cluster_panel != null:
		cluster_panel.offset_right = -right_in
		cluster_panel.offset_left = -(right_in + 294.0)
	if manual_box != null:
		manual_box.offset_right = -(right_in + 304.0)
		manual_box.offset_left = -(right_in + 368.0)
	if _btn_exit_car != null:
		_btn_exit_car.offset_right = -right_in
		_btn_exit_car.offset_left = -(right_in + (166.0 if _is_desktop_mode() else 126.0))
	if _on_foot_box != null:
		_on_foot_box.offset_right = -right_in
		_on_foot_box.offset_left = -(right_in + 320.0)
	_layout_u1_safe_areas(safe_l, safe_r)
	_layout_u2_safe_areas(safe_l, safe_r)


func _build_floating_joystick() -> void:
	_joy_zone = Control.new()
	_joy_zone.name = "FloatingJoystickZone"
	_joy_zone.visible = false
	_joy_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_zone.anchor_left = 0.0
	_joy_zone.anchor_top = 0.0
	_joy_zone.anchor_right = 0.50
	_joy_zone.anchor_bottom = 1.0
	_joy_zone.offset_left = MIN_JOY_SAFE_LEFT
	_joy_zone.offset_top = 302.0
	_joy_zone.offset_right = 0.0
	_joy_zone.offset_bottom = 0.0
	add_child(_joy_zone)
	if gyro_panel != null:
		move_child(_joy_zone, gyro_panel.get_index() + 1)

	_joy_dot_style_center = _make_flat_style(
		Color(0.98, 0.99, 1.0, 0.96),
		Color(0.98, 0.99, 1.0, 0.96),
		7,
		0
	)
	_joy_dot_style_active = _make_flat_style(
		Color(0.98, 0.58, 0.16, 1.0),
		Color(1.0, 0.86, 0.56, 0.96),
		7,
		1
	)
	_joy_dot_style_reverse = _make_flat_style(
		Color(0.98, 0.24, 0.20, 1.0),
		Color(1.0, 0.72, 0.68, 0.98),
		7,
		1
	)
	_joy_knob_style_idle = _make_flat_style(
		Color(0.16, 0.23, 0.34, 0.90),
		Color(0.92, 0.96, 1.0, 0.88),
		34,
		3
	)
	_joy_knob_style_active = _make_flat_style(
		Color(0.94, 0.50, 0.14, 0.94),
		Color(1.0, 0.88, 0.62, 0.98),
		34,
		3
	)
	_joy_knob_style_reverse = _make_flat_style(
		Color(0.84, 0.14, 0.14, 0.95),
		Color(1.0, 0.64, 0.58, 0.98),
		34,
		3
	)

	# Outer Ring (190 px diameter)
	_joy_ring = Panel.new()
	_joy_ring.name = "JoyOuterRing"
	_joy_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_ring.size = Vector2(JOY_RING_DIAMETER, JOY_RING_DIAMETER)
	_joy_ring.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.06, 0.10, 0.18, 0.52),
		Color(0.84, 0.90, 0.98, 0.72),
		95,
		3
	))
	_joy_zone.add_child(_joy_ring)

	# Subtle Horizontal Axis Guide Rail (driving mode only)
	_joy_track_rail = Panel.new()
	_joy_track_rail.name = "JoyHorizTrack"
	_joy_track_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rail_w: float = JOY_MAX_TRAVEL * 2.0
	_joy_track_rail.position = Vector2(JOY_RING_RADIUS - JOY_MAX_TRAVEL, JOY_RING_RADIUS - 2.0)
	_joy_track_rail.size = Vector2(rail_w, 4.0)
	_joy_track_rail.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.80, 0.88, 0.98, 0.30),
		Color(0.80, 0.88, 0.98, 0.0),
		2,
		0
	))
	_joy_ring.add_child(_joy_track_rail)

	_joy_lbl_l = Label.new()
	_joy_lbl_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_lbl_l.text = "<"
	_joy_lbl_l.position = Vector2(12.0, JOY_RING_RADIUS - 14.0)
	_joy_lbl_l.size = Vector2(20.0, 28.0)
	_joy_lbl_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_joy_lbl_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_joy_lbl_l.add_theme_font_size_override("font_size", 16)
	_joy_lbl_l.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0, 0.48))
	_joy_ring.add_child(_joy_lbl_l)

	_joy_lbl_r = Label.new()
	_joy_lbl_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_lbl_r.text = ">"
	_joy_lbl_r.position = Vector2(JOY_RING_DIAMETER - 32.0, JOY_RING_RADIUS - 14.0)
	_joy_lbl_r.size = Vector2(20.0, 28.0)
	_joy_lbl_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_joy_lbl_r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_joy_lbl_r.add_theme_font_size_override("font_size", 16)
	_joy_lbl_r.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0, 0.48))
	_joy_ring.add_child(_joy_lbl_r)

	# Bottom "R" Reverse Zone Indicator (visible when AUTO Acceleration is enabled)
	_joy_lbl_rev = Label.new()
	_joy_lbl_rev.name = "JoyRevIndicator"
	_joy_lbl_rev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_lbl_rev.text = "R"
	_joy_lbl_rev.visible = auto_accel_enabled
	_joy_lbl_rev.position = Vector2(JOY_RING_RADIUS - 18.0, JOY_RING_DIAMETER - 34.0)
	_joy_lbl_rev.size = Vector2(36.0, 26.0)
	_joy_lbl_rev.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_joy_lbl_rev.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_joy_lbl_rev.add_theme_font_size_override("font_size", 16)
	_joy_lbl_rev.add_theme_color_override("font_color", Color(0.96, 0.72, 0.70, 0.56))
	_joy_ring.add_child(_joy_lbl_rev)

	# Single Center Zone Indicator Dot (14 px)
	_joy_center_dot = Panel.new()
	_joy_center_dot.name = "JoyCenterDot"
	_joy_center_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_half: float = JOY_CENTER_DOT_DIAMETER * 0.5
	_joy_center_dot.position = Vector2(JOY_RING_RADIUS - dot_half, JOY_RING_RADIUS - dot_half)
	_joy_center_dot.size = Vector2(JOY_CENTER_DOT_DIAMETER, JOY_CENTER_DOT_DIAMETER)
	_joy_center_dot.add_theme_stylebox_override("panel", _joy_dot_style_center)
	_joy_ring.add_child(_joy_center_dot)

	# Thumb Knob (68 px)
	_joy_knob = Panel.new()
	_joy_knob.name = "JoyThumbKnob"
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.size = Vector2(JOY_KNOB_DIAMETER, JOY_KNOB_DIAMETER)
	_joy_knob.position = Vector2(JOY_RING_RADIUS - JOY_KNOB_RADIUS, JOY_RING_RADIUS - JOY_KNOB_RADIUS)
	_joy_knob.add_theme_stylebox_override("panel", _joy_knob_style_idle)
	_joy_ring.add_child(_joy_knob)

	_joy_ring.modulate.a = JOY_REST_ALPHA


func _refresh_joystick_mode_decor() -> void:
	var driving_joy: bool = not is_on_foot
	if _joy_track_rail != null:
		_joy_track_rail.visible = driving_joy
	if _joy_lbl_l != null:
		_joy_lbl_l.visible = driving_joy
	if _joy_lbl_r != null:
		_joy_lbl_r.visible = driving_joy
	_refresh_joystick_reverse_indicator()


func _refresh_joystick_reverse_indicator() -> void:
	if _joy_lbl_rev == null:
		return
	_joy_lbl_rev.visible = (not is_on_foot) and auto_accel_enabled
	if _joy_active and _joy_reverse_active:
		_joy_lbl_rev.add_theme_color_override("font_color", Color(1.0, 0.28, 0.24, 1.0))
	else:
		_joy_lbl_rev.add_theme_color_override("font_color", Color(0.96, 0.72, 0.70, 0.56))


func _is_point_in_joystick_zone(pos: Vector2) -> bool:
	if _joy_zone == null or not _joy_zone.visible:
		return false
	if _btn_spont_challenge != null and _btn_spont_challenge.visible:
		if _btn_spont_challenge.get_global_rect().has_point(pos):
			return false
	if _story_ui != null and bool(_story_ui.call("is_point_on_interact_button", pos)):
		return false
	if _u2_btn_headlight != null and _u2_btn_headlight.visible and _u2_btn_headlight.get_global_rect().has_point(pos):
		return false
	if _u2_btn_wrench != null and _u2_btn_wrench.visible and _u2_btn_wrench.get_global_rect().has_point(pos):
		return false
	return _joy_zone.get_global_rect().has_point(pos)


func _get_joy_clamped_local_center(local_pt: Vector2) -> Vector2:
	var z_sz: Vector2 = _joy_zone.size
	if z_sz.x < 10.0 or z_sz.y < 10.0:
		return Vector2(JOY_RING_RADIUS + JOY_REST_PAD_X, 220.0)
	var pad_m: float = JOY_RING_RADIUS + 8.0
	var min_x: float = minf(pad_m, z_sz.x * 0.5)
	var max_x: float = maxf(z_sz.x - pad_m, z_sz.x * 0.5)
	var min_y: float = minf(pad_m, z_sz.y * 0.5)
	var max_y: float = maxf(z_sz.y - pad_m, z_sz.y * 0.5)
	return Vector2(
		clampf(local_pt.x, min_x, max_x),
		clampf(local_pt.y, min_y, max_y)
	)


func _get_joy_rest_local_center() -> Vector2:
	var z_sz: Vector2 = _joy_zone.size
	if z_sz.x < 10.0 or z_sz.y < 10.0:
		return Vector2(JOY_RING_RADIUS + JOY_REST_PAD_X, 220.0)
	return _get_joy_clamped_local_center(Vector2(JOY_RING_RADIUS + JOY_REST_PAD_X, z_sz.y - 118.0))


func _start_joystick_touch(global_pos: Vector2) -> void:
	if _joy_zone == null or _joy_ring == null:
		return
	var zone_rect: Rect2 = _joy_zone.get_global_rect()
	var local_pt: Vector2 = global_pos - zone_rect.position
	_joy_ring_center_local = _get_joy_clamped_local_center(local_pt)
	_joy_layout_ready = true
	_joy_touch_origin_x = global_pos.x
	_joy_touch_origin_y = global_pos.y
	_joy_knob_offset_x = 0.0
	_joy_knob_offset_y = 0.0
	_joy_steer_val = 0.0
	_joy_move_vec = Vector2.ZERO
	_joy_active = true
	_joy_in_center = true
	_joy_reverse_active = false
	_apply_joystick_nodes_now()


func _update_joystick_from_pos(global_pos: Vector2) -> void:
	if not _joy_active:
		return
	if is_on_foot:
		var delta_v := Vector2(global_pos.x - _joy_touch_origin_x, global_pos.y - _joy_touch_origin_y)
		var d_len: float = delta_v.length()
		if d_len > JOY_MAX_TRAVEL:
			delta_v = delta_v * (JOY_MAX_TRAVEL / d_len)
			d_len = JOY_MAX_TRAVEL
		_joy_knob_offset_x = delta_v.x
		_joy_knob_offset_y = delta_v.y
		var norm_r: float = d_len / JOY_MAX_TRAVEL
		if norm_r <= JOY_DEADZONE_RATIO:
			_joy_move_vec = Vector2.ZERO
			_joy_in_center = true
		else:
			var sc_r: float = clampf((norm_r - JOY_DEADZONE_RATIO) / (1.0 - JOY_DEADZONE_RATIO), 0.0, 1.0)
			_joy_move_vec = (delta_v / maxf(d_len, 0.001)) * sc_r
			_joy_in_center = false
		_joy_reverse_active = false
		_joy_steer_val = 0.0
		_apply_joystick_nodes_now()
		return
	var raw_dx: float = clampf(global_pos.x - _joy_touch_origin_x, -JOY_MAX_TRAVEL, JOY_MAX_TRAVEL)
	var norm_x: float = raw_dx / JOY_MAX_TRAVEL
	var abs_norm: float = absf(norm_x)
	if abs_norm <= JOY_DEADZONE_RATIO:
		_joy_steer_val = 0.0
		_joy_in_center = true
	else:
		var scaled: float = clampf((abs_norm - JOY_DEADZONE_RATIO) / (1.0 - JOY_DEADZONE_RATIO), 0.0, 1.0)
		_joy_steer_val = -signf(norm_x) * scaled
		_joy_in_center = false

	# Low-Speed Pull-Down Reverse Zone (AUTO Acceleration mode only; ignored at high speed)
	var vis_y: float = 0.0
	if auto_accel_enabled:
		var raw_dy: float = global_pos.y - _joy_touch_origin_y
		var can_enter_rev: bool = (car == null) or (car.speed_kmh <= JOY_REV_MAX_ENTER_KMH) or car.is_reversing_visual or _joy_reverse_active
		if can_enter_rev and raw_dy > 0.0:
			var enter_px: float = JOY_MAX_TRAVEL * JOY_REV_PULL_RATIO
			var exit_px: float = JOY_MAX_TRAVEL * JOY_REV_RELEASE_RATIO
			if _joy_reverse_active:
				if raw_dy < exit_px:
					_joy_reverse_active = false
			elif raw_dy >= enter_px:
				_joy_reverse_active = true

			if raw_dy > JOY_REV_VISUAL_DEADZONE_PX:
				vis_y = clampf(raw_dy - JOY_REV_VISUAL_DEADZONE_PX, 0.0, JOY_MAX_TRAVEL * 0.74)
		else:
			_joy_reverse_active = false
	else:
		_joy_reverse_active = false

	# Keep thumb knob inside the 190 px outer ring even when steering sharply while reversing
	var knob_vec := Vector2(raw_dx, vis_y)
	if knob_vec.length() > JOY_MAX_TRAVEL:
		knob_vec = knob_vec.normalized() * JOY_MAX_TRAVEL
	_joy_knob_offset_x = knob_vec.x
	_joy_knob_offset_y = knob_vec.y
	_apply_joystick_nodes_now()


func _reset_joystick_touch(instant: bool = false) -> void:
	_joy_touch_id = -1
	_joy_steer_val = 0.0
	_joy_move_vec = Vector2.ZERO
	_joy_active = false
	_joy_in_center = true
	_joy_reverse_active = false
	if instant:
		_joy_knob_offset_x = 0.0
		_joy_knob_offset_y = 0.0
		if _joy_zone != null and _joy_zone.size.x >= 10.0:
			_joy_ring_center_local = _get_joy_rest_local_center()
			_joy_layout_ready = true
		_apply_joystick_nodes_now()
		if _joy_ring != null:
			_joy_ring.modulate.a = JOY_REST_ALPHA


func _apply_joystick_nodes_now() -> void:
	if _joy_ring == null or _joy_knob == null or _joy_center_dot == null:
		return
	_joy_ring.position = _joy_ring_center_local - Vector2(JOY_RING_RADIUS, JOY_RING_RADIUS)
	_joy_knob.position = Vector2(
		JOY_RING_RADIUS - JOY_KNOB_RADIUS + _joy_knob_offset_x,
		JOY_RING_RADIUS - JOY_KNOB_RADIUS + _joy_knob_offset_y
	)
	var next_state: int = 0
	if _joy_active and _joy_reverse_active:
		next_state = 2
	elif _joy_active and (not _joy_in_center):
		next_state = 1

	if next_state != _joy_visual_state:
		_joy_visual_state = next_state
		if next_state == 2:
			_joy_center_dot.add_theme_stylebox_override("panel", _joy_dot_style_reverse)
			_joy_knob.add_theme_stylebox_override("panel", _joy_knob_style_reverse)
		elif next_state == 1:
			_joy_center_dot.add_theme_stylebox_override("panel", _joy_dot_style_active)
			_joy_knob.add_theme_stylebox_override("panel", _joy_knob_style_active)
		else:
			_joy_center_dot.add_theme_stylebox_override("panel", _joy_dot_style_center)
			_joy_knob.add_theme_stylebox_override("panel", _joy_knob_style_idle)
		_refresh_joystick_reverse_indicator()


func _update_joystick_visual(delta: float) -> void:
	if _joy_zone == null or _joy_ring == null:
		return
	if not _joy_layout_ready and _joy_zone.size.x >= 10.0:
		_joy_ring_center_local = _get_joy_rest_local_center()
		_joy_layout_ready = true
		_apply_joystick_nodes_now()

	var target_alpha: float = JOY_ACTIVE_ALPHA if _joy_active else JOY_REST_ALPHA
	_joy_ring.modulate.a = move_toward(_joy_ring.modulate.a, target_alpha, delta * 5.0)

	if not _joy_active:
		var rest_pt: Vector2 = _get_joy_rest_local_center()
		var blend: float = clampf(delta * 14.0, 0.0, 1.0)
		_joy_ring_center_local = _joy_ring_center_local.lerp(rest_pt, blend)
		_joy_knob_offset_x = move_toward(_joy_knob_offset_x, 0.0, delta * 780.0)
		_joy_knob_offset_y = move_toward(_joy_knob_offset_y, 0.0, delta * 780.0)
		_apply_joystick_nodes_now()

# ==============================================================================
# PATCH 6.36 — PHASE 1 GTA ON-FOOT CHARACTER MODE (IN_CAR <-> ON_FOOT)
# ==============================================================================
func _build_on_foot_controls() -> void:
	# 1. Exit Vehicle Button (shown when driving slowly <= 22 km/h)
	_btn_exit_car = Button.new()
	_btn_exit_car.name = "BtnExitCar"
	_btn_exit_car.visible = false
	_btn_exit_car.focus_mode = Control.FOCUS_NONE
	_btn_exit_car.anchor_left = 1.0
	_btn_exit_car.anchor_top = 1.0
	_btn_exit_car.anchor_right = 1.0
	_btn_exit_car.anchor_bottom = 1.0
	_btn_exit_car.offset_left = -150.0
	_btn_exit_car.offset_top = -346.0
	_btn_exit_car.offset_right = -24.0
	_btn_exit_car.offset_bottom = -296.0
	_btn_exit_car.add_theme_font_size_override("font_size", 18)
	_btn_exit_car.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
	var exit_sb: StyleBoxFlat = _make_flat_style(
		Color(0.08, 0.24, 0.42, 0.92),
		Color(0.28, 0.88, 1.0, 0.92),
		14,
		2
	)
	_btn_exit_car.add_theme_stylebox_override("normal", exit_sb)
	_btn_exit_car.add_theme_stylebox_override("hover", exit_sb)
	_btn_exit_car.add_theme_stylebox_override("pressed", exit_sb)
	_btn_exit_car.text = _tr("hud_btn_exit_car")
	_btn_exit_car.pressed.connect(_try_exit_car)
	add_child(_btn_exit_car)

	# 2. On-Foot Right Action Container (Jump, Sprint, Enter Car)
	_on_foot_box = Control.new()
	_on_foot_box.name = "OnFootActionBox"
	_on_foot_box.visible = false
	_on_foot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_on_foot_box.anchor_left = 1.0
	_on_foot_box.anchor_top = 1.0
	_on_foot_box.anchor_right = 1.0
	_on_foot_box.anchor_bottom = 1.0
	_on_foot_box.offset_left = -344.0
	_on_foot_box.offset_top = -280.0
	_on_foot_box.offset_right = -24.0
	_on_foot_box.offset_bottom = -22.0
	add_child(_on_foot_box)

	# Enter Car Button (Green highlight when near parked vehicle)
	_btn_enter_car = Button.new()
	_btn_enter_car.name = "BtnEnterCar"
	_btn_enter_car.visible = false
	_btn_enter_car.focus_mode = Control.FOCUS_NONE
	_btn_enter_car.position = Vector2(118.0, 10.0)
	_btn_enter_car.size = Vector2(182.0, 62.0)
	_btn_enter_car.add_theme_font_size_override("font_size", 20)
	_btn_enter_car.add_theme_color_override("font_color", Color(0.98, 1.0, 0.98))
	var enter_sb: StyleBoxFlat = _make_flat_style(
		Color(0.08, 0.56, 0.28, 0.95),
		Color(0.42, 0.98, 0.64, 0.96),
		16,
		3
	)
	_btn_enter_car.add_theme_stylebox_override("normal", enter_sb)
	_btn_enter_car.add_theme_stylebox_override("hover", enter_sb)
	_btn_enter_car.add_theme_stylebox_override("pressed", enter_sb)
	_btn_enter_car.text = _tr("hud_btn_enter_car")
	_btn_enter_car.pressed.connect(_try_enter_car)
	_on_foot_box.add_child(_btn_enter_car)

	# Sprint Pad (Hold to Run)
	_pad_foot_sprint = Panel.new()
	_pad_foot_sprint.name = "PadFootSprint"
	_pad_foot_sprint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad_foot_sprint.position = Vector2(44.0, 118.0)
	_pad_foot_sprint.size = Vector2(118.0, 118.0)
	_pad_foot_sprint.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.76, 0.40, 0.08, 0.88),
		Color(1.0, 0.80, 0.36, 0.90),
		59,
		3
	))
	_on_foot_box.add_child(_pad_foot_sprint)

	_lbl_foot_sprint = Label.new()
	_lbl_foot_sprint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_foot_sprint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_foot_sprint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_foot_sprint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_foot_sprint.add_theme_font_size_override("font_size", 22)
	_lbl_foot_sprint.text = _tr("hud_btn_sprint")
	_pad_foot_sprint.add_child(_lbl_foot_sprint)

	# Jump Pad
	_pad_foot_jump = Panel.new()
	_pad_foot_jump.name = "PadFootJump"
	_pad_foot_jump.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad_foot_jump.position = Vector2(182.0, 102.0)
	_pad_foot_jump.size = Vector2(126.0, 126.0)
	_pad_foot_jump.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.10, 0.42, 0.78, 0.90),
		Color(0.48, 0.86, 1.0, 0.92),
		63,
		3
	))
	_on_foot_box.add_child(_pad_foot_jump)

	_lbl_foot_jump = Label.new()
	_lbl_foot_jump.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_foot_jump.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_foot_jump.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_foot_jump.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_foot_jump.add_theme_font_size_override("font_size", 21)
	_lbl_foot_jump.text = _tr("hud_btn_jump")
	_pad_foot_jump.add_child(_lbl_foot_jump)


func _refresh_on_foot_texts() -> void:
	var is_desk: bool = _is_desktop_mode()
	if _btn_exit_car != null:
		_btn_exit_car.text = ("%s [E/F]" % _tr("hud_btn_exit_car")) if is_desk else _tr("hud_btn_exit_car")
	if _btn_enter_car != null:
		_btn_enter_car.text = ("%s [E/F]" % _tr("hud_btn_enter_car")) if is_desk else _tr("hud_btn_enter_car")
		if is_desk:
			_btn_enter_car.position = Vector2(74.0, 160.0)
			_btn_enter_car.size = Vector2(226.0, 62.0)
	if _lbl_foot_jump != null:
		_lbl_foot_jump.text = _tr("hud_btn_jump")
	if _lbl_foot_sprint != null:
		_lbl_foot_sprint.text = _tr("hud_btn_sprint")


func _is_point_in_camera_orbit_area(pos: Vector2) -> bool:
	var vp: Viewport = get_viewport()
	var vp_sz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	# Right half of screen below TopRightBar is dedicated to 360-degree camera orbit drag
	if pos.y < 82.0 or ((not _is_desktop_mode()) and pos.x < vp_sz.x * 0.46):
		return false
	if _btn_enter_car != null and _btn_enter_car.visible and _btn_enter_car.get_global_rect().has_point(pos):
		return false
	if _pad_foot_jump != null and _pad_foot_jump.visible and _pad_foot_jump.get_global_rect().has_point(pos):
		return false
	if _pad_foot_sprint != null and _pad_foot_sprint.visible and _pad_foot_sprint.get_global_rect().has_point(pos):
		return false
	if _story_ui != null and bool(_story_ui.call("is_point_on_interact_button", pos)):
		return false
	return true


func _update_exit_car_button() -> void:
	if _btn_exit_car == null:
		return
	if is_on_foot or car == null or player_char == null:
		_btn_exit_car.visible = false
		return
	var in_race: bool = (mission_mgr != null and mission_mgr.is_race_active())
	_btn_exit_car.visible = (not in_race) and (car.speed_kmh <= 22.0)


func _find_safe_exit_pos() -> Vector3:
	if car == null:
		return WorldMapData.PLAYER_HOUSE_SPAWN
	var car_pos: Vector3 = car.global_position
	var right_v: Vector3 = car.global_transform.basis.x
	right_v.y = 0.0
	if right_v.length_squared() < 0.01:
		right_v = Vector3.RIGHT
	else:
		right_v = right_v.normalized()
	var fwd_v: Vector3 = -car.global_transform.basis.z
	fwd_v.y = 0.0
	if fwd_v.length_squared() < 0.01:
		fwd_v = Vector3.FORWARD
	else:
		fwd_v = fwd_v.normalized()

	var candidates: Array[Vector3] = [
		car_pos - right_v * 2.25,
		car_pos + right_v * 2.25,
		car_pos - fwd_v * 3.10,
		car_pos + fwd_v * 3.10
	]
	var space_state: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	var start_pt: Vector3 = car_pos + Vector3(0.0, 0.9, 0.0)
	for cand: Vector3 in candidates:
		var end_pt: Vector3 = cand + Vector3(0.0, 0.9, 0.0)
		var q := PhysicsRayQueryParameters3D.create(start_pt, end_pt)
		var excl: Array[RID] = [car.get_rid()]
		q.exclude = excl
		var hit: Dictionary = space_state.intersect_ray(q)
		if hit.is_empty():
			return Vector3(cand.x, maxf(car_pos.y + 0.15, 0.12), cand.z)
	return Vector3(candidates[0].x, maxf(car_pos.y + 0.25, 0.15), candidates[0].z)


func _refresh_on_foot_ui_visibility() -> void:
	var is_desk: bool = _is_desktop_mode()
	var right_pedals: Control = get_node_or_null("RightPedals") as Control
	var cluster_panel: Control = get_node_or_null("ClusterPanel") as Control
	if right_pedals != null:
		right_pedals.visible = (not is_desk) and (not is_on_foot)
	if cluster_panel != null:
		cluster_panel.visible = false
	if _u1_speed_pill != null:
		_u1_speed_pill.visible = not is_on_foot
	if _u1_btn_cam != null:
		_u1_btn_cam.visible = not is_on_foot
	if _u1_status_pill != null and is_on_foot:
		_u1_status_pill.visible = false
	if _u2_left_utils != null:
		_u2_left_utils.visible = (not is_desk) and (not is_on_foot)
	if _u2_btn_auto != null:
		_u2_btn_auto.visible = (not is_desk) and (not is_on_foot)
	if _desk_nos_panel != null:
		_desk_nos_panel.visible = is_desk and (not is_on_foot)
	if _on_foot_box != null:
		_on_foot_box.visible = is_on_foot
	if _pad_foot_sprint != null:
		_pad_foot_sprint.visible = is_on_foot and (not is_desk)
	if _pad_foot_jump != null:
		_pad_foot_jump.visible = is_on_foot and (not is_desk)
	if _btn_exit_car != null and is_on_foot:
		_btn_exit_car.visible = false
	if btn_trans != null:
		btn_trans.visible = not is_on_foot
	if btn_ctrl != null:
		btn_ctrl.visible = (not is_desk) and (not is_on_foot)
	if btn_cam != null:
		btn_cam.visible = not is_on_foot
	_refresh_desktop_hints()
	_refresh_transmission_ui()
	_apply_steer_mode_ui()


func _try_exit_car() -> void:
	if is_on_foot or car == null or player_char == null:
		return
	if mission_mgr != null and mission_mgr.is_race_active():
		_show_toast(_tr("hud_toast_exit_race"))
		return
	if car.speed_kmh > 22.0:
		_show_toast(_tr("hud_toast_exit_slow"))
		return

	_clear_inputs()
	is_on_foot = true
	car.ui_hold_brake = true
	car.analog_steer_direct = false
	car.input_throttle = 0.0
	car.input_brake = 1.0
	car.input_steer = 0.0
	car.input_handbrake = true
	car.input_nos = false
	if car_audio != null:
		car_audio.set_driver_occupied(false)

	var spawn_pos: Vector3 = _find_safe_exit_pos()
	var start_yaw: float = car.global_rotation.y
	player_char.call("enter_on_foot", spawn_pos, start_yaw)
	if follow_cam != null:
		follow_cam.set_on_foot_target(player_char, start_yaw)
	if minimap != null:
		minimap.set_tracking_node(player_char, true)
	if world_map_canvas != null:
		world_map_canvas.set_tracking_node(player_char, true)

	_refresh_on_foot_ui_visibility()
	_show_toast(Loc.t("hud_toast_on_foot_pc") if _is_desktop_mode() else _tr("hud_toast_on_foot"))


func _try_enter_car() -> void:
	if not is_on_foot or car == null or player_char == null:
		return
	if player_char.has_method("is_knocked_down") and bool(player_char.call("is_knocked_down")):
		return
	var d_car: float = player_char.global_position.distance_to(car.global_position)
	if d_car > 5.5:
		_show_toast(_tr("hud_toast_too_far_car"))
		return
	_force_return_to_car()
	_show_toast(_tr("hud_toast_in_car"))


func _force_return_to_car() -> void:
	_clear_inputs()
	is_on_foot = false
	if player_char != null:
		player_char.call("exit_on_foot")
	if car != null:
		car.ui_hold_brake = false
		car.input_handbrake = false
		car.input_brake = 0.0
	if car_audio != null:
		car_audio.set_driver_occupied(true)
	if follow_cam != null:
		follow_cam.clear_on_foot_target()
	if minimap != null:
		minimap.set_tracking_node(car, false)
	if world_map_canvas != null:
		world_map_canvas.set_tracking_node(car, false)
	_refresh_on_foot_ui_visibility()


func _process_on_foot(delta: float) -> void:
	# Keep parked car braked & stationary while player explores on foot
	car.ui_hold_brake = true
	car.analog_steer_direct = false
	car.input_throttle = 0.0
	car.input_brake = 1.0
	car.input_steer = 0.0
	car.input_handbrake = true
	car.input_nos = false
	_prev_car_pos = car.global_position
	_has_prev_car_pos = true

	if _btn_spont_challenge != null:
		_btn_spont_challenge.visible = false
	if _story_ui != null:
		_story_ui.call("set_interact_suppressed", false)
	GameData.record_world_session_stats(delta, 0.0, 0.0)
	_update_safehouse_pad_check(delta)
	_update_joystick_visual(delta)
	_update_mission_button_pulse(delta)

	# Fasa W2: On Windows Desktop, WASD + Arrow Keys both move character; mouse drag looks 360
	var is_desk: bool = _is_desktop_mode()
	var mv: Vector2 = _joy_move_vec
	if Input.is_key_pressed(KEY_W) or (is_desk and Input.is_key_pressed(KEY_UP)):
		mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or (is_desk and Input.is_key_pressed(KEY_DOWN)):
		mv.y += 1.0
	if Input.is_key_pressed(KEY_A) or (is_desk and Input.is_key_pressed(KEY_LEFT)):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or (is_desk and Input.is_key_pressed(KEY_RIGHT)):
		mv.x += 1.0
	if mv.length() > 1.0:
		mv = mv.normalized()

	if (not is_desk) and follow_cam != null:
		if Input.is_key_pressed(KEY_LEFT):
			follow_cam.add_orbit_delta(-260.0 * delta, 0.0)
		if Input.is_key_pressed(KEY_RIGHT):
			follow_cam.add_orbit_delta(260.0 * delta, 0.0)
		if Input.is_key_pressed(KEY_UP):
			follow_cam.add_orbit_delta(0.0, -180.0 * delta)
		if Input.is_key_pressed(KEY_DOWN):
			follow_cam.add_orbit_delta(0.0, 180.0 * delta)

	var sprint_now: bool = _has_action("foot_sprint") or Input.is_key_pressed(KEY_SHIFT)
	_foot_sprint_active = sprint_now
	var cam_yaw: float = follow_cam.get_active_yaw() if follow_cam != null else 0.0

	player_char.set("move_input", mv)
	player_char.set("camera_yaw", cam_yaw)
	player_char.set("sprint_held", sprint_now)
	if _foot_jump_queued:
		player_char.set("jump_requested", true)
		_foot_jump_queued = false

	if _pad_foot_sprint != null:
		_pad_foot_sprint.modulate.a = 1.0 if sprint_now else 0.78
	if _pad_foot_jump != null:
		_pad_foot_jump.modulate.a = 1.0 if _has_action("foot_jump") else 0.78
	if _btn_enter_car != null:
		var kd_now: bool = player_char.has_method("is_knocked_down") and bool(player_char.call("is_knocked_down"))
		var dist_to_car: float = player_char.global_position.distance_to(car.global_position)
		_btn_enter_car.visible = (not kd_now) and (dist_to_car <= 5.2)

	_update_u1_gps_and_zone(delta)
	lbl_meta.text = "v%s  |  %d FPS" % [GameConfig.app_version, Engine.get_frames_per_second()]
# ==============================================================================
# FASA D2 — VEHICLE TOTALLED (0% HP) EMERGENCY REPAIR & ANTI-SOFTLOCK TOW MODAL
# ==============================================================================
func _build_totalled_overlay() -> void:
	_totalled_overlay = ColorRect.new()
	_totalled_overlay.name = "TotalledOverlay"
	_totalled_overlay.visible = false
	_totalled_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_totalled_overlay.color = Color(0.04, 0.02, 0.03, 0.84)
	add_child(_totalled_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_totalled_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.08, 0.05, 0.07, 0.97),
		Color(0.98, 0.28, 0.22, 0.94),
		16,
		2
	))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_lbl_tot_title = Label.new()
	_lbl_tot_title.text = Loc.t("tot_title")
	_lbl_tot_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_tot_title.add_theme_font_size_override("font_size", 24)
	_lbl_tot_title.add_theme_color_override("font_color", Color(1.0, 0.34, 0.26))
	vbox.add_child(_lbl_tot_title)

	_lbl_tot_sub = Label.new()
	_lbl_tot_sub.text = Loc.t("tot_subtitle")
	_lbl_tot_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_tot_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_tot_sub.add_theme_font_size_override("font_size", 16)
	_lbl_tot_sub.add_theme_color_override("font_color", Color(0.90, 0.92, 0.96))
	vbox.add_child(_lbl_tot_sub)

	_lbl_tot_cash = Label.new()
	_lbl_tot_cash.text = Loc.t("tot_cash_line") % GameData.cash
	_lbl_tot_cash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_tot_cash.add_theme_font_size_override("font_size", 16)
	_lbl_tot_cash.add_theme_color_override("font_color", Color(0.42, 0.96, 0.64))
	vbox.add_child(_lbl_tot_cash)

	_lbl_tot_warn = Label.new()
	_lbl_tot_warn.text = Loc.t("tot_mission_warn")
	_lbl_tot_warn.visible = false
	_lbl_tot_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_tot_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_tot_warn.add_theme_font_size_override("font_size", 14)
	_lbl_tot_warn.add_theme_color_override("font_color", Color(1.0, 0.78, 0.26))
	vbox.add_child(_lbl_tot_warn)

	_btn_tot_repair = Button.new()
	_btn_tot_repair.custom_minimum_size = Vector2(0, 52)
	_btn_tot_repair.focus_mode = Control.FOCUS_NONE
	_btn_tot_repair.add_theme_font_size_override("font_size", 17)
	_btn_tot_repair.pressed.connect(_on_totalled_repair_pressed)
	vbox.add_child(_btn_tot_repair)

	_btn_tot_tow = Button.new()
	_btn_tot_tow.text = Loc.t("tot_btn_tow_free")
	_btn_tot_tow.custom_minimum_size = Vector2(0, 50)
	_btn_tot_tow.focus_mode = Control.FOCUS_NONE
	_btn_tot_tow.add_theme_font_size_override("font_size", 17)
	var tow_sb: StyleBoxFlat = _make_flat_style(Color(0.08, 0.34, 0.56, 0.95), Color(0.32, 0.86, 1.0, 0.92), 10, 2)
	_btn_tot_tow.add_theme_stylebox_override("normal", tow_sb)
	_btn_tot_tow.add_theme_stylebox_override("hover", tow_sb)
	_btn_tot_tow.add_theme_stylebox_override("pressed", tow_sb)
	_btn_tot_tow.pressed.connect(_on_totalled_free_tow_pressed)
	vbox.add_child(_btn_tot_tow)


func _open_totalled_overlay() -> void:
	if _totalled_overlay == null or car == null:
		return
	_clear_inputs()
	_refresh_totalled_overlay_ui()
	_totalled_overlay.visible = true


func _refresh_totalled_overlay_ui() -> void:
	if _totalled_overlay == null:
		return
	if _lbl_tot_title != null:
		_lbl_tot_title.text = Loc.t("tot_title")
	if _lbl_tot_sub != null:
		_lbl_tot_sub.text = Loc.t("tot_subtitle")
	if _lbl_tot_cash != null:
		_lbl_tot_cash.text = Loc.t("tot_cash_line") % GameData.cash
	if _lbl_tot_warn != null:
		var has_active_job: bool = (mission_mgr != null and mission_mgr.active_mission_id != "") or _is_story_busy()
		_lbl_tot_warn.visible = has_active_job
		_lbl_tot_warn.text = Loc.t("tot_mission_warn")
	if _btn_tot_tow != null:
		_btn_tot_tow.text = Loc.t("tot_btn_tow_free")
	if _btn_tot_repair != null:
		var repair_cost: int = maxi(car.get_repair_cost(true), 50) if car != null else 450
		var can_afford: bool = GameData.cash >= repair_cost
		if can_afford:
			_btn_tot_repair.text = Loc.t("tot_btn_repair") % repair_cost
			var rep_sb: StyleBoxFlat = _make_flat_style(Color(0.10, 0.54, 0.30, 0.96), Color(0.42, 0.98, 0.64, 0.95), 10, 2)
			_btn_tot_repair.add_theme_stylebox_override("normal", rep_sb)
			_btn_tot_repair.add_theme_stylebox_override("hover", rep_sb)
			_btn_tot_repair.add_theme_stylebox_override("pressed", rep_sb)
			_btn_tot_repair.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			_btn_tot_repair.text = Loc.t("tot_btn_repair_short") % repair_cost
			var dim_sb: StyleBoxFlat = _make_flat_style(Color(0.28, 0.14, 0.16, 0.88), Color(0.72, 0.32, 0.34, 0.72), 10, 1)
			_btn_tot_repair.add_theme_stylebox_override("normal", dim_sb)
			_btn_tot_repair.add_theme_stylebox_override("hover", dim_sb)
			_btn_tot_repair.add_theme_stylebox_override("pressed", dim_sb)
			_btn_tot_repair.modulate = Color(0.86, 0.76, 0.78, 0.92)


func _on_totalled_repair_pressed() -> void:
	if car == null:
		return
	var repair_cost: int = maxi(car.get_repair_cost(true), 50)
	if not GameData.spend_cash(repair_cost):
		_refresh_totalled_overlay_ui()
		_show_toast(Loc.t("tot_toast_need_cash") % repair_cost)
		return

	_has_prev_car_pos = false
	_totalled_coast_timer = 0.0
	_totalled_wait_ready = false
	if _totalled_overlay != null:
		_totalled_overlay.visible = false

	# Unstick safety if wrecked inside Central Roundabout monument (0, 0)
	var c_xz := Vector2(car.global_position.x, car.global_position.z)
	if c_xz.length() < 34.0:
		var out_dir: Vector2 = c_xz.normalized() if c_xz.length_squared() > 0.25 else Vector2(0.0, 1.0)
		var ring_p := Vector3(out_dir.x * 39.0, 0.48, out_dir.y * 39.0)
		var tangent_yaw: float = atan2(-out_dir.y, out_dir.x)
		car.place_on_race_grid(ring_p, tangent_yaw)

	if car.global_transform.basis.y.y < 0.55 or car.global_position.y < -1.0 or WorldMapData.is_out_of_bounds(car.global_position):
		car.recover_vehicle(true)
	else:
		car.repair_vehicle()
	_show_toast(Loc.t("tot_toast_repaired") % repair_cost)


func _on_totalled_free_tow_pressed() -> void:
	if car == null:
		return
	if mission_mgr != null and mission_mgr.active_mission_id != "":
		mission_mgr.cancel_active_mission()
	if _is_story_busy() and story_mgr.has_method("cancel_active_story"):
		story_mgr.call("cancel_active_story")
	if is_on_foot:
		_force_return_to_car()

	_has_prev_car_pos = false
	_left_safehouse_pad = false
	_safehouse_prompt_cd = 4.0
	_totalled_coast_timer = 0.0
	_totalled_wait_ready = false
	if _totalled_overlay != null:
		_totalled_overlay.visible = false

	var world_root: Node = get_tree().current_scene
	if world_root != null and world_root.has_method("_prime_initial_chunks"):
		world_root.call("_prime_initial_chunks", WorldMapData.PLAYER_HOUSE_SPAWN)

	car.ui_hold_brake = false
	car.input_throttle = 0.0
	car.input_brake = 0.0
	car.input_handbrake = false
	car.input_nos = false
	car.place_on_race_grid(WorldMapData.PLAYER_HOUSE_SPAWN, WorldMapData.PLAYER_HOUSE_YAW)
	car.repair_vehicle()
	_prev_car_pos = WorldMapData.PLAYER_HOUSE_SPAWN
	set_zone_name(WorldMapData.get_zone_name(WorldMapData.PLAYER_HOUSE_SPAWN), false)
	_show_toast(Loc.t("tot_toast_tow_done"))


# ==============================================================================
# FASA W2 — WINDOWS DESKTOP COMPACT NOS READOUT & KEYBIND HINT STRIP
# ==============================================================================
func _build_desktop_hud_widgets() -> void:
	# 1. Compact NOS bar pill positioned cleanly above ClusterPanel (since RightPedals is hidden on Windows)
	var nos_top: float = -56.0
	var nos_bot: float = -14.0
	var nos_left: float = -318.0
	var nos_right: float = -24.0

	_desk_nos_panel = PanelContainer.new()
	_desk_nos_panel.name = "DesktopNosPanel"
	_desk_nos_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk_nos_panel.anchor_left = 1.0
	_desk_nos_panel.anchor_right = 1.0
	_desk_nos_panel.anchor_top = 1.0
	_desk_nos_panel.anchor_bottom = 1.0
	_desk_nos_panel.offset_left = nos_left
	_desk_nos_panel.offset_right = nos_right
	_desk_nos_panel.offset_top = nos_top
	_desk_nos_panel.offset_bottom = nos_bot
	_desk_nos_panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.05, 0.09, 0.16, 0.88),
		Color(0.24, 0.78, 1.0, 0.84),
		10,
		2
	))
	add_child(_desk_nos_panel)

	var nmg := MarginContainer.new()
	nmg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nmg.add_theme_constant_override("margin_left", 12)
	nmg.add_theme_constant_override("margin_top", 5)
	nmg.add_theme_constant_override("margin_right", 12)
	nmg.add_theme_constant_override("margin_bottom", 5)
	_desk_nos_panel.add_child(nmg)

	var nhb := HBoxContainer.new()
	nhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nhb.add_theme_constant_override("separation", 10)
	nmg.add_child(nhb)

	_desk_nos_lbl = Label.new()
	_desk_nos_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk_nos_lbl.custom_minimum_size = Vector2(126, 0)
	_desk_nos_lbl.text = "NOS 100% [TAB]"
	_desk_nos_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desk_nos_lbl.add_theme_font_size_override("font_size", 13)
	_desk_nos_lbl.add_theme_color_override("font_color", Color(0.54, 0.92, 1.0))
	nhb.add_child(_desk_nos_lbl)

	_desk_nos_bar = ProgressBar.new()
	_desk_nos_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk_nos_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desk_nos_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_desk_nos_bar.custom_minimum_size = Vector2(0, 14)
	_desk_nos_bar.min_value = 0.0
	_desk_nos_bar.max_value = 100.0
	_desk_nos_bar.value = 100.0
	_desk_nos_bar.show_percentage = false
	_desk_nos_bar.add_theme_stylebox_override("background", _make_flat_style(Color(0.08, 0.12, 0.20, 0.95), Color(0.28, 0.40, 0.56, 0.65), 6, 1))
	_desk_nos_bar.add_theme_stylebox_override("fill", _make_flat_style(Color(0.18, 0.80, 1.0, 0.96), Color(0.66, 0.94, 1.0, 0.95), 6, 1))
	nhb.add_child(_desk_nos_bar)

	# 2. Bottom-left compact keyboard hint strip (switches Drive vs On-Foot & EN/MS)
	_desk_hint_panel = PanelContainer.new()
	_desk_hint_panel.name = "DesktopHintPanel"
	_desk_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk_hint_panel.anchor_left = 0.0
	_desk_hint_panel.anchor_right = 0.0
	_desk_hint_panel.anchor_top = 1.0
	_desk_hint_panel.anchor_bottom = 1.0
	_desk_hint_panel.offset_left = 14.0
	_desk_hint_panel.offset_right = 928.0
	_desk_hint_panel.offset_top = -42.0
	_desk_hint_panel.offset_bottom = -12.0
	_desk_hint_panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.04, 0.07, 0.13, 0.72),
		Color(0.32, 0.46, 0.64, 0.55),
		8,
		1
	))
	add_child(_desk_hint_panel)

	var hmg := MarginContainer.new()
	hmg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hmg.add_theme_constant_override("margin_left", 10)
	hmg.add_theme_constant_override("margin_top", 4)
	hmg.add_theme_constant_override("margin_right", 10)
	hmg.add_theme_constant_override("margin_bottom", 4)
	_desk_hint_panel.add_child(hmg)

	_desk_hint_lbl = Label.new()
	_desk_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desk_hint_lbl.clip_text = true
	_desk_hint_lbl.add_theme_font_size_override("font_size", 11)
	_desk_hint_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98, 0.92))
	hmg.add_child(_desk_hint_lbl)

	# Keep overlays above desktop HUD widgets
	if settings_overlay != null:
		move_child(_desk_nos_panel, settings_overlay.get_index())
		move_child(_desk_hint_panel, settings_overlay.get_index())
	_refresh_desktop_hints()


func _refresh_desktop_hints() -> void:
	if not _is_desktop_mode() or _desk_hint_lbl == null:
		return
	_desk_hint_lbl.text = Loc.t("hud_keys_foot") if is_on_foot else Loc.t("hud_keys_drive")


func _refresh_desktop_nos_pill(eng_dead: bool, nos_locked_dmg: bool) -> void:
	if not _is_desktop_mode() or _desk_nos_panel == null or car == null:
		return
	if eng_dead:
		_desk_nos_lbl.text = Loc.t("hud_nos_dead").replace("\n", " ")
		_desk_nos_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.28))
		_desk_nos_bar.value = 0.0
		_desk_nos_bar.modulate = Color(0.65, 0.24, 0.24, 0.75)
	elif nos_locked_dmg:
		_desk_nos_lbl.text = Loc.t("hud_nos_locked").replace("\n", " ")
		_desk_nos_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.24))
		_desk_nos_bar.value = clampf(car.nos_charge, 0.0, 100.0)
		_desk_nos_bar.modulate = Color(1.0, 0.42, 0.26, 0.85)
	else:
		_desk_nos_lbl.text = "NOS %d%% [TAB]" % int(round(car.nos_charge))
		_desk_nos_lbl.add_theme_color_override("font_color", Color(1.0, 0.76, 0.22) if car.is_nos_active else Color(0.54, 0.92, 1.0))
		_desk_nos_bar.value = clampf(car.nos_charge, 0.0, 100.0)
		_desk_nos_bar.modulate = Color(1.0, 0.72, 0.18, 1.0) if car.is_nos_active else Color(1.0, 1.0, 1.0, 1.0)


# ==============================================================================
# FASA U1 — MODERN TOP HUD (CIRCULAR MINIMAP, RM PILL, 4 ICONS, DROPDOWN, SPEED & GPS)
# ==============================================================================
static func _format_rm(amount: int) -> String:
	var neg: bool = amount < 0
	var s: String = str(absi(amount))
	var out: String = ""
	var cnt: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		if cnt > 0 and cnt % 3 == 0:
			out = "," + out
		out = s[i] + out
		cnt += 1
	return ("-RM " + out) if neg else ("RM " + out)


func _build_u1_modern_top_hud() -> void:
	# 1. Hide legacy top bars & old bottom-right cluster (keep nodes alive for existing refs)
	var top_left: Control = get_node_or_null("TopLeftBar") as Control
	if top_left != null:
		top_left.visible = false
	var top_right: Control = get_node_or_null("TopRightBar") as Control
	if top_right != null:
		top_right.visible = false
	var cluster_panel: Control = get_node_or_null("ClusterPanel") as Control
	if cluster_panel != null:
		cluster_panel.visible = false

	# 2. Circular Minimap (164 x 164)
	var map_frame: PanelContainer = get_node_or_null("MinimapFrame") as PanelContainer
	if map_frame != null:
		map_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		map_frame.add_theme_stylebox_override("panel", _make_flat_style(
			Color(0.05, 0.09, 0.15, 0.92),
			Color(0.74, 0.82, 0.90, 0.0),
			82,
			0
		))
		map_frame.offset_left = 16.0
		map_frame.offset_top = 14.0
		map_frame.offset_right = 180.0
		map_frame.offset_bottom = 178.0
	if lbl_zone != null:
		lbl_zone.visible = false
	if minimap != null:
		minimap.custom_minimum_size = Vector2(164, 164)
		minimap.set_circular_mode(true)
		minimap.mouse_filter = Control.MOUSE_FILTER_STOP
		if not minimap.gui_input.is_connected(_on_u1_minimap_gui_input):
			minimap.gui_input.connect(_on_u1_minimap_gui_input)

	# 3. Sleek RM Cash Pill right below Circular Minimap
	_u1_cash_pill = PanelContainer.new()
	_u1_cash_pill.name = "U1CashPill"
	_u1_cash_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_cash_pill.offset_left = 16.0
	_u1_cash_pill.offset_top = 186.0
	_u1_cash_pill.offset_right = 180.0
	_u1_cash_pill.offset_bottom = 220.0
	_u1_cash_pill.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.06, 0.10, 0.15, 0.84),
		Color(0.54, 0.66, 0.78, 0.34),
		17,
		1
	))
	add_child(_u1_cash_pill)

	var cash_mg := MarginContainer.new()
	cash_mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cash_mg.add_theme_constant_override("margin_left", 10)
	cash_mg.add_theme_constant_override("margin_top", 2)
	cash_mg.add_theme_constant_override("margin_right", 10)
	cash_mg.add_theme_constant_override("margin_bottom", 2)
	_u1_cash_pill.add_child(cash_mg)

	_u1_cash_lbl = Label.new()
	_u1_cash_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_cash_lbl.text = _format_rm(GameData.cash)
	_u1_cash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_u1_cash_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_u1_cash_lbl.clip_text = true
	_u1_cash_lbl.add_theme_font_size_override("font_size", 16)
	_u1_cash_lbl.add_theme_color_override("font_color", Color(0.30, 0.96, 0.64))
	cash_mg.add_child(_u1_cash_lbl)

	# 4. Top-Right Action Row: 4 Circular Icon Buttons + Speedometer Pill
	_u1_top_row = HBoxContainer.new()
	_u1_top_row.name = "U1TopActionRow"
	_u1_top_row.anchor_left = 1.0
	_u1_top_row.anchor_right = 1.0
	_u1_top_row.offset_left = -464.0
	_u1_top_row.offset_top = 14.0
	_u1_top_row.offset_right = -16.0
	_u1_top_row.offset_bottom = 68.0
	_u1_top_row.alignment = BoxContainer.ALIGNMENT_END
	_u1_top_row.add_theme_constant_override("separation", 10)
	add_child(_u1_top_row)

	_u1_btn_pause = _make_u1_circle_button("U1BtnPause", "pause")
	_u1_btn_pause.pressed.connect(_on_open_settings)
	_u1_top_row.add_child(_u1_btn_pause)

	_u1_btn_cam = _make_u1_circle_button("U1BtnCam", "cam")
	_u1_btn_cam.pressed.connect(_on_cycle_camera)
	_u1_top_row.add_child(_u1_btn_cam)

	_u1_btn_bell = _make_u1_circle_button("U1BtnBell", "bell")
	_u1_bell_icon = _u1_btn_bell.get_node_or_null("Icon") as U1VectorIcon
	_u1_btn_bell.pressed.connect(_on_quick_mission)
	_u1_top_row.add_child(_u1_btn_bell)

	_u1_btn_more = _make_u1_circle_button("U1BtnMore", "more")
	_u1_btn_more.pressed.connect(_toggle_u1_dropdown)
	_u1_top_row.add_child(_u1_btn_more)

	# Speedometer Pill (Top-Right)
	_u1_speed_pill = PanelContainer.new()
	_u1_speed_pill.name = "U1SpeedPill"
	_u1_speed_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_speed_pill.custom_minimum_size = Vector2(184, 54)
	_u1_speed_pill.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.06, 0.10, 0.15, 0.86),
		Color(0.56, 0.66, 0.78, 0.30),
		27,
		1
	))
	_u1_top_row.add_child(_u1_speed_pill)

	var sp_mg := MarginContainer.new()
	sp_mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp_mg.add_theme_constant_override("margin_left", 16)
	sp_mg.add_theme_constant_override("margin_top", 4)
	sp_mg.add_theme_constant_override("margin_right", 16)
	sp_mg.add_theme_constant_override("margin_bottom", 4)
	_u1_speed_pill.add_child(sp_mg)

	var sp_vb := VBoxContainer.new()
	sp_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp_vb.add_theme_constant_override("separation", 1)
	sp_mg.add_child(sp_vb)

	var sp_hb := HBoxContainer.new()
	sp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sp_hb.add_theme_constant_override("separation", 8)
	sp_vb.add_child(sp_hb)

	_u1_speed_lbl = Label.new()
	_u1_speed_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_speed_lbl.text = "0"
	_u1_speed_lbl.custom_minimum_size = Vector2(76, 0)
	_u1_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_u1_speed_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_u1_speed_lbl.add_theme_font_size_override("font_size", 32)
	_u1_speed_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	sp_hb.add_child(_u1_speed_lbl)

	var gear_vb := VBoxContainer.new()
	gear_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	gear_vb.add_theme_constant_override("separation", -2)
	sp_hb.add_child(gear_vb)

	_u1_gear_lbl = Label.new()
	_u1_gear_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_gear_lbl.text = "D1"
	_u1_gear_lbl.add_theme_font_size_override("font_size", 16)
	_u1_gear_lbl.add_theme_color_override("font_color", Color(0.24, 0.88, 0.94))
	gear_vb.add_child(_u1_gear_lbl)

	_u1_unit_lbl = Label.new()
	_u1_unit_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_unit_lbl.text = "km/h"
	_u1_unit_lbl.add_theme_font_size_override("font_size", 11)
	_u1_unit_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92, 0.92))
	gear_vb.add_child(_u1_unit_lbl)

	_u1_rpm_bar = ProgressBar.new()
	_u1_rpm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_rpm_bar.custom_minimum_size = Vector2(0, 4)
	_u1_rpm_bar.min_value = 0.0
	_u1_rpm_bar.max_value = 100.0
	_u1_rpm_bar.value = 15.0
	_u1_rpm_bar.show_percentage = false
	_u1_rpm_bar.add_theme_stylebox_override("background", _make_flat_style(Color(0.14, 0.20, 0.28, 0.80), Color(0, 0, 0, 0), 2, 0))
	_u1_rpm_bar.add_theme_stylebox_override("fill", _make_flat_style(Color(0.26, 0.88, 0.96, 0.96), Color(0, 0, 0, 0), 2, 0))
	sp_vb.add_child(_u1_rpm_bar)

	# 5. Sleek Zone & GPS Bar right below the Top Action Row
	_u1_gps_bar = PanelContainer.new()
	_u1_gps_bar.name = "U1GpsZoneBar"
	_u1_gps_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_gps_bar.anchor_left = 1.0
	_u1_gps_bar.anchor_right = 1.0
	_u1_gps_bar.offset_left = -464.0
	_u1_gps_bar.offset_top = 74.0
	_u1_gps_bar.offset_right = -16.0
	_u1_gps_bar.offset_bottom = 116.0
	_u1_gps_bar.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.06, 0.10, 0.15, 0.84),
		Color(0.54, 0.64, 0.76, 0.28),
		14,
		1
	))
	add_child(_u1_gps_bar)

	var gps_mg := MarginContainer.new()
	gps_mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gps_mg.add_theme_constant_override("margin_left", 10)
	gps_mg.add_theme_constant_override("margin_top", 5)
	gps_mg.add_theme_constant_override("margin_right", 12)
	gps_mg.add_theme_constant_override("margin_bottom", 5)
	_u1_gps_bar.add_child(gps_mg)

	var gps_hb := HBoxContainer.new()
	gps_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gps_hb.add_theme_constant_override("separation", 10)
	gps_mg.add_child(gps_hb)

	var badge_panel := PanelContainer.new()
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.custom_minimum_size = Vector2(44, 28)
	badge_panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.98, 0.82, 0.24, 1.0),
		Color(1.0, 0.90, 0.45, 0.90),
		7,
		1
	))
	gps_hb.add_child(badge_panel)

	_u1_gps_badge_lbl = Label.new()
	_u1_gps_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_gps_badge_lbl.text = "S4"
	_u1_gps_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_u1_gps_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_u1_gps_badge_lbl.add_theme_font_size_override("font_size", 14)
	_u1_gps_badge_lbl.add_theme_color_override("font_color", Color(0.07, 0.09, 0.13))
	badge_panel.add_child(_u1_gps_badge_lbl)

	_u1_gps_zone_lbl = Label.new()
	_u1_gps_zone_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_gps_zone_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_u1_gps_zone_lbl.text = lbl_zone.text if lbl_zone != null else ""
	_u1_gps_zone_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_u1_gps_zone_lbl.clip_text = true
	_u1_gps_zone_lbl.add_theme_font_size_override("font_size", 16)
	_u1_gps_zone_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	gps_hb.add_child(_u1_gps_zone_lbl)

	_u1_gps_dist_lbl = Label.new()
	_u1_gps_dist_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_gps_dist_lbl.text = ""
	_u1_gps_dist_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_u1_gps_dist_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_u1_gps_dist_lbl.add_theme_font_size_override("font_size", 15)
	_u1_gps_dist_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94))
	gps_hb.add_child(_u1_gps_dist_lbl)

	# 6. Compact Vehicle Damage / Status Pill (only visible when HP < 99.5% or Limp/Dead)
	_u1_status_pill = PanelContainer.new()
	_u1_status_pill.name = "U1StatusPill"
	_u1_status_pill.visible = false
	_u1_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_status_pill.anchor_left = 1.0
	_u1_status_pill.anchor_right = 1.0
	_u1_status_pill.offset_left = -256.0
	_u1_status_pill.offset_top = 122.0
	_u1_status_pill.offset_right = -16.0
	_u1_status_pill.offset_bottom = 150.0
	_u1_status_pill.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.06, 0.10, 0.15, 0.82),
		Color(0.54, 0.64, 0.76, 0.28),
		12,
		1
	))
	add_child(_u1_status_pill)

	var st_mg := MarginContainer.new()
	st_mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_mg.add_theme_constant_override("margin_left", 10)
	st_mg.add_theme_constant_override("margin_top", 2)
	st_mg.add_theme_constant_override("margin_right", 10)
	st_mg.add_theme_constant_override("margin_bottom", 2)
	_u1_status_pill.add_child(st_mg)

	_u1_status_lbl = Label.new()
	_u1_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u1_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_u1_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_u1_status_lbl.add_theme_font_size_override("font_size", 13)
	_u1_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	st_mg.add_child(_u1_status_lbl)

	# 7. Dropdown Menu for '...' Button (MAP, GARAGE, AT/MT, CTRL, RESET)
	_u1_dropdown_backdrop = Control.new()
	_u1_dropdown_backdrop.name = "U1DropdownBackdrop"
	_u1_dropdown_backdrop.visible = false
	_u1_dropdown_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_u1_dropdown_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_u1_dropdown_backdrop.gui_input.connect(_on_u1_dropdown_backdrop_input)
	add_child(_u1_dropdown_backdrop)

	_u1_dropdown_panel = PanelContainer.new()
	_u1_dropdown_panel.name = "U1DropdownPanel"
	_u1_dropdown_panel.visible = false
	_u1_dropdown_panel.anchor_left = 1.0
	_u1_dropdown_panel.anchor_right = 1.0
	_u1_dropdown_panel.offset_left = -418.0
	_u1_dropdown_panel.offset_top = 74.0
	_u1_dropdown_panel.offset_right = -202.0
	_u1_dropdown_panel.offset_bottom = 324.0
	_u1_dropdown_panel.add_theme_stylebox_override("panel", _make_flat_style(
		Color(0.05, 0.08, 0.14, 0.95),
		Color(0.42, 0.72, 0.92, 0.65),
		14,
		2
	))
	add_child(_u1_dropdown_panel)

	var dd_mg := MarginContainer.new()
	dd_mg.add_theme_constant_override("margin_left", 10)
	dd_mg.add_theme_constant_override("margin_top", 10)
	dd_mg.add_theme_constant_override("margin_right", 10)
	dd_mg.add_theme_constant_override("margin_bottom", 10)
	_u1_dropdown_panel.add_child(dd_mg)

	var dd_vb := VBoxContainer.new()
	dd_vb.add_theme_constant_override("separation", 6)
	dd_mg.add_child(dd_vb)

	_u1_dd_map = _make_u1_dropdown_button("U1DdMap")
	_u1_dd_map.pressed.connect(func():
		_close_u1_dropdown()
		_on_open_world_map()
	)
	dd_vb.add_child(_u1_dd_map)

	_u1_dd_garage = _make_u1_dropdown_button("U1DdGarage")
	_u1_dd_garage.pressed.connect(func():
		_close_u1_dropdown()
		_on_go_garage()
	)
	dd_vb.add_child(_u1_dd_garage)

	_u1_dd_trans = _make_u1_dropdown_button("U1DdTrans")
	_u1_dd_trans.pressed.connect(_on_toggle_trans)
	dd_vb.add_child(_u1_dd_trans)

	_u1_dd_ctrl = _make_u1_dropdown_button("U1DdCtrl")
	_u1_dd_ctrl.pressed.connect(_on_cycle_steer_mode)
	dd_vb.add_child(_u1_dd_ctrl)

	_u1_dd_reset = _make_u1_dropdown_button("U1DdReset")
	_u1_dd_reset.pressed.connect(func():
		_close_u1_dropdown()
		_on_reset_car()
	)
	dd_vb.add_child(_u1_dd_reset)

	# Keep modal overlays above U1 widgets
	if settings_overlay != null:
		var ov_idx: int = settings_overlay.get_index()
		for u1_n: Node in [_u1_cash_pill, _u1_top_row, _u1_gps_bar, _u1_status_pill, _u1_dropdown_backdrop, _u1_dropdown_panel]:
			if u1_n != null:
				move_child(u1_n, ov_idx)
				ov_idx = settings_overlay.get_index()

	_refresh_u1_dropdown_texts()


func _make_u1_circle_button(node_name: String, icon_kind: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.custom_minimum_size = Vector2(54, 54)
	b.focus_mode = Control.FOCUS_NONE
	b.text = ""
	var sb_norm: StyleBoxFlat = _make_flat_style(Color(0.07, 0.11, 0.17, 0.84), Color(0.62, 0.72, 0.82, 0.30), 27, 1)
	var sb_press: StyleBoxFlat = _make_flat_style(Color(0.14, 0.22, 0.32, 0.94), Color(0.32, 0.88, 0.96, 0.85), 27, 2)
	b.add_theme_stylebox_override("normal", sb_norm)
	b.add_theme_stylebox_override("hover", sb_norm)
	b.add_theme_stylebox_override("pressed", sb_press)

	var ic := U1VectorIcon.new()
	ic.name = "Icon"
	ic.icon_kind = icon_kind
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(ic)
	return b


func _make_u1_dropdown_button(node_name: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.custom_minimum_size = Vector2(0, 42)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	var sb_norm: StyleBoxFlat = _make_flat_style(Color(0.09, 0.14, 0.22, 0.90), Color(0.42, 0.54, 0.68, 0.42), 10, 1)
	var sb_press: StyleBoxFlat = _make_flat_style(Color(0.14, 0.28, 0.40, 0.96), Color(0.28, 0.88, 0.96, 0.88), 10, 2)
	b.add_theme_stylebox_override("normal", sb_norm)
	b.add_theme_stylebox_override("hover", sb_norm)
	b.add_theme_stylebox_override("pressed", sb_press)
	return b


func _on_u1_minimap_gui_input(event: InputEvent) -> void:
	var tapped: bool = false
	if event is InputEventScreenTouch:
		tapped = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		tapped = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if tapped and not _modal_open():
		_on_open_world_map()


func _toggle_u1_dropdown() -> void:
	if _u1_dropdown_panel == null:
		return
	if _u1_dropdown_panel.visible:
		_close_u1_dropdown()
	else:
		_refresh_u1_dropdown_texts()
		_u1_dropdown_backdrop.visible = true
		_u1_dropdown_panel.visible = true


func _close_u1_dropdown() -> void:
	if _u1_dropdown_backdrop != null:
		_u1_dropdown_backdrop.visible = false
	if _u1_dropdown_panel != null:
		_u1_dropdown_panel.visible = false


func _on_u1_dropdown_backdrop_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_close_u1_dropdown()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_close_u1_dropdown()


func _refresh_u1_dropdown_texts() -> void:
	var is_desk: bool = _is_desktop_mode()
	if _u1_dd_map != null:
		_u1_dd_map.text = btn_map.text if btn_map != null else Loc.t("hud_btn_map")
	if _u1_dd_garage != null:
		_u1_dd_garage.text = btn_garage.text if btn_garage != null else Loc.t("hud_btn_garage")
	if _u1_dd_trans != null:
		var is_man: bool = (car != null and car.transmission_mode == CarPhysics.TransmissionMode.MANUAL)
		var mode_name: String = Loc.t("hud_trans_manual") if is_man else Loc.t("hud_trans_auto")
		_u1_dd_trans.text = ("GEAR: %s [G]" % mode_name) if is_desk else ("GEAR: %s" % mode_name)
		_u1_dd_trans.visible = not is_on_foot
	if _u1_dd_ctrl != null:
		_u1_dd_ctrl.text = btn_ctrl.text if btn_ctrl != null else ""
		_u1_dd_ctrl.visible = (not is_desk) and (not is_on_foot)
	if _u1_dd_reset != null:
		_u1_dd_reset.text = btn_reset.text if btn_reset != null else Loc.t("hud_btn_reset")


func _layout_u1_safe_areas(safe_l: float, safe_r: float) -> void:
	var left_in: float = maxf(16.0, safe_l + 12.0)
	var right_in: float = maxf(16.0, safe_r + 12.0)
	var map_frame: Control = get_node_or_null("MinimapFrame") as Control
	if map_frame != null:
		map_frame.offset_left = left_in
		map_frame.offset_top = 14.0
		map_frame.offset_right = left_in + 164.0
		map_frame.offset_bottom = 178.0
	if _u1_cash_pill != null:
		_u1_cash_pill.offset_left = left_in
		_u1_cash_pill.offset_top = 186.0
		_u1_cash_pill.offset_right = left_in + 164.0
		_u1_cash_pill.offset_bottom = 220.0
	if _u1_top_row != null:
		_u1_top_row.offset_right = -right_in
		_u1_top_row.offset_left = -(right_in + 448.0)
		_u1_top_row.offset_top = 14.0
		_u1_top_row.offset_bottom = 68.0
	if _u1_gps_bar != null:
		_u1_gps_bar.offset_right = -right_in
		_u1_gps_bar.offset_left = -(right_in + 448.0)
		_u1_gps_bar.offset_top = 74.0
		_u1_gps_bar.offset_bottom = 116.0
	if _u1_status_pill != null:
		_u1_status_pill.offset_right = -right_in
		_u1_status_pill.offset_left = -(right_in + 240.0)
		_u1_status_pill.offset_top = 122.0
		_u1_status_pill.offset_bottom = 150.0
	if _u1_dropdown_panel != null:
		_u1_dropdown_panel.offset_right = -(right_in + 186.0)
		_u1_dropdown_panel.offset_left = -(right_in + 402.0)
		_u1_dropdown_panel.offset_top = 74.0
		_u1_dropdown_panel.offset_bottom = 324.0


func _refresh_u1_zone_code() -> void:
	if _u1_gps_badge_lbl == null:
		return
	var ref_node: Node3D = player_char if (is_on_foot and player_char != null) else car
	if ref_node != null:
		_u1_gps_badge_lbl.text = WorldMapData.get_zone_code(ref_node.global_position)


func _update_u1_gps_and_zone(delta: float) -> void:
	_u1_zone_code_timer += delta
	if _u1_zone_code_timer >= 0.35:
		_u1_zone_code_timer = 0.0
		_refresh_u1_zone_code()

	if _u1_gps_dist_lbl == null:
		return
	var target_xz: Vector2 = _active_mission_target if _active_mission_target != Vector2.INF else _gps_preview_target
	var ref_node: Node3D = player_char if (is_on_foot and player_char != null) else car
	if target_xz == Vector2.INF or ref_node == null:
		_u1_gps_dist_lbl.text = ""
		return
	var p_xz := Vector2(ref_node.global_position.x, ref_node.global_position.z)
	var dist_m: float = p_xz.distance_to(target_xz)
	if dist_m < 1000.0:
		_u1_gps_dist_lbl.text = "%d m" % int(round(dist_m))
	else:
		_u1_gps_dist_lbl.text = "%.1f km" % (dist_m / 1000.0)


func _update_u1_live_hud(delta: float, rpm_pct: float, eng_dead: bool, nos_locked_dmg: bool, state_tag: String) -> void:
	_update_u1_gps_and_zone(delta)
	if car == null:
		return
	if _u1_speed_lbl != null:
		_u1_speed_lbl.text = "%d" % int(round(car.speed_kmh))
	if _u1_gear_lbl != null:
		var raw_g: String = car.get_gear_label()
		if raw_g == "R" or raw_g == "N":
			_u1_gear_lbl.text = raw_g
		elif car.transmission_mode == CarPhysics.TransmissionMode.MANUAL:
			_u1_gear_lbl.text = "M%s" % raw_g
		else:
			_u1_gear_lbl.text = "D%s" % raw_g
		if eng_dead:
			_u1_gear_lbl.add_theme_color_override("font_color", Color(1.0, 0.32, 0.26))
		elif raw_g == "R":
			_u1_gear_lbl.add_theme_color_override("font_color", Color(1.0, 0.68, 0.24))
		else:
			_u1_gear_lbl.add_theme_color_override("font_color", Color(0.24, 0.88, 0.94))
	if _u1_rpm_bar != null:
		_u1_rpm_bar.value = rpm_pct
		if car.current_rpm >= car.redline_rpm:
			_u1_rpm_bar.modulate = Color(1.0, 0.24, 0.20)
		elif car.current_rpm >= car.redline_rpm * 0.78:
			_u1_rpm_bar.modulate = Color(1.0, 0.68, 0.16)
		else:
			_u1_rpm_bar.modulate = Color(1.0, 1.0, 1.0)
	if _u1_status_pill != null and _u1_status_lbl != null:
		var show_st: bool = eng_dead or nos_locked_dmg or (car.vehicle_health < 99.5)
		_u1_status_pill.visible = show_st
		if show_st:
			var hp_i: int = int(round(car.vehicle_health))
			if eng_dead:
				_u1_status_lbl.text = "%s  |  HP 0%%" % state_tag
				_u1_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.32, 0.26))
			elif nos_locked_dmg:
				_u1_status_lbl.text = "%s  |  HP %d%%" % [state_tag, hp_i]
				_u1_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.66, 0.22))
			else:
				_u1_status_lbl.text = "HP %d%%" % hp_i
				_u1_status_lbl.add_theme_color_override("font_color", Color(0.96, 0.86, 0.36))


# ==============================================================================
# FASA U2 — MODERN BOTTOM HUD (HEADLIGHT, WRENCH, WIREFRAME HP, AUTO PILL, PEDALS)
# ==============================================================================
func _make_u2_glass_style(bg_col: Color, border_col: Color, rad_tl: int, rad_tr: int, rad_br: int, rad_bl: int, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.border_color = border_col
	sb.corner_radius_top_left = rad_tl
	sb.corner_radius_top_right = rad_tr
	sb.corner_radius_bottom_right = rad_br
	sb.corner_radius_bottom_left = rad_bl
	return sb


func _build_u2_modern_bottom_hud() -> void:
	var is_desk: bool = _is_desktop_mode()

	# 1. Bottom-Left Utility Cluster (Headlight Circle + Wrench Circle + Car Wireframe HP)
	_u2_left_utils = Control.new()
	_u2_left_utils.name = "U2LeftUtils"
	_u2_left_utils.visible = not is_desk
	_u2_left_utils.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u2_left_utils.anchor_left = 0.0
	_u2_left_utils.anchor_top = 1.0
	_u2_left_utils.anchor_right = 0.0
	_u2_left_utils.anchor_bottom = 1.0
	_u2_left_utils.offset_left = 24.0
	_u2_left_utils.offset_top = -258.0
	_u2_left_utils.offset_right = 240.0
	_u2_left_utils.offset_bottom = -142.0
	add_child(_u2_left_utils)

	_u2_btn_headlight = _make_u1_circle_button("U2BtnHeadlight", "headlight")
	_u2_btn_headlight.position = Vector2(0.0, 0.0)
	_u2_btn_headlight.size = Vector2(52.0, 52.0)
	_u2_btn_headlight.custom_minimum_size = Vector2(52.0, 52.0)
	_u2_headlight_icon = _u2_btn_headlight.get_node_or_null("Icon") as U1VectorIcon
	_u2_btn_headlight.pressed.connect(_on_u2_headlight_pressed)
	_u2_left_utils.add_child(_u2_btn_headlight)

	_u2_btn_wrench = _make_u1_circle_button("U2BtnWrench", "wrench")
	_u2_btn_wrench.position = Vector2(0.0, 60.0)
	_u2_btn_wrench.size = Vector2(52.0, 52.0)
	_u2_btn_wrench.custom_minimum_size = Vector2(52.0, 52.0)
	var wr_sb: StyleBoxFlat = _make_flat_style(Color(0.18, 0.14, 0.09, 0.84), Color(0.98, 0.80, 0.36, 0.84), 26, 2)
	var wr_press: StyleBoxFlat = _make_flat_style(Color(0.32, 0.24, 0.12, 0.94), Color(1.0, 0.90, 0.56, 0.96), 26, 2)
	_u2_btn_wrench.add_theme_stylebox_override("normal", wr_sb)
	_u2_btn_wrench.add_theme_stylebox_override("hover", wr_sb)
	_u2_btn_wrench.add_theme_stylebox_override("pressed", wr_press)
	var wr_ic: U1VectorIcon = _u2_btn_wrench.get_node_or_null("Icon") as U1VectorIcon
	if wr_ic != null:
		wr_ic.icon_color = Color(0.98, 0.84, 0.42, 0.98)
	_u2_btn_wrench.pressed.connect(_on_reset_car)
	_u2_left_utils.add_child(_u2_btn_wrench)

	_u2_car_wireframe = U2CarWireframe.new()
	_u2_car_wireframe.name = "U2CarWireframe"
	_u2_car_wireframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_u2_car_wireframe.position = Vector2(62.0, 58.0)
	_u2_car_wireframe.size = Vector2(120.0, 56.0)
	_u2_left_utils.add_child(_u2_car_wireframe)

	# 2. Restyle LeftSteerButtons into Sleek Dark Translucent Pill Controls + Center Wheel Emblem
	if left_btn_box != null:
		left_btn_box.offset_top = -132.0
		left_btn_box.offset_bottom = -22.0
	if pad_left != null:
		pad_left.offset_left = 0.0
		pad_left.offset_top = 4.0
		pad_left.offset_right = 118.0
		pad_left.offset_bottom = 104.0
		pad_left.add_theme_stylebox_override("panel", _make_u2_glass_style(
			Color(0.08, 0.12, 0.18, 0.68),
			Color(0.82, 0.88, 0.96, 0.42),
			50, 18, 18, 50, 2
		))
		var old_ll: Label = pad_left.get_node_or_null("Lbl") as Label
		if old_ll != null:
			old_ll.visible = false
		var al := U1VectorIcon.new()
		al.name = "U2ArrowLeft"
		al.icon_kind = "arrow_left"
		al.icon_color = Color(0.92, 0.96, 1.0, 0.88)
		al.mouse_filter = Control.MOUSE_FILTER_IGNORE
		al.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad_left.add_child(al)

	if left_btn_box != null:
		_u2_steer_center_badge = Panel.new()
		_u2_steer_center_badge.name = "U2SteerCenterBadge"
		_u2_steer_center_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_u2_steer_center_badge.position = Vector2(124.0, 22.0)
		_u2_steer_center_badge.size = Vector2(64.0, 64.0)
		_u2_steer_center_badge.add_theme_stylebox_override("panel", _make_flat_style(
			Color(0.08, 0.12, 0.18, 0.72),
			Color(0.32, 0.86, 0.94, 0.50),
			32, 2
		))
		left_btn_box.add_child(_u2_steer_center_badge)
		var cb_ic := U1VectorIcon.new()
		cb_ic.icon_kind = "wheel_badge"
		cb_ic.icon_color = Color(0.86, 0.92, 0.98, 0.78)
		cb_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cb_ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_u2_steer_center_badge.add_child(cb_ic)

	if pad_right != null:
		pad_right.offset_left = 194.0
		pad_right.offset_top = 4.0
		pad_right.offset_right = 312.0
		pad_right.offset_bottom = 104.0
		pad_right.add_theme_stylebox_override("panel", _make_u2_glass_style(
			Color(0.08, 0.12, 0.18, 0.68),
			Color(0.82, 0.88, 0.96, 0.42),
			18, 50, 50, 18, 2
		))
		var old_rl: Label = pad_right.get_node_or_null("Lbl") as Label
		if old_rl != null:
			old_rl.visible = false
		var ar := U1VectorIcon.new()
		ar.name = "U2ArrowRight"
		ar.icon_kind = "arrow_right"
		ar.icon_color = Color(0.92, 0.96, 1.0, 0.88)
		ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad_right.add_child(ar)

	# 3. Restyle VirtualWheelPad into Sleek Translucent Circular Wheel
	if wheel_pad != null:
		wheel_pad.add_theme_stylebox_override("panel", _make_flat_style(
			Color(0.08, 0.12, 0.18, 0.70),
			Color(0.76, 0.86, 0.96, 0.48),
			100, 2
		))
		if wheel_visual != null:
			wheel_visual.visible = false
		_u2_wheel_icon = U1VectorIcon.new()
		_u2_wheel_icon.name = "U2WheelVector"
		_u2_wheel_icon.icon_kind = "wheel_badge"
		_u2_wheel_icon.icon_color = Color(0.90, 0.95, 1.0, 0.86)
		_u2_wheel_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_u2_wheel_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_u2_wheel_icon.pivot_offset = Vector2(100.0, 100.0)
		wheel_pad.add_child(_u2_wheel_icon)

	# 4. Bottom-Right Teal "Auto on" Pill Button (right above RightPedals)
	_u2_btn_auto = Button.new()
	_u2_btn_auto.name = "U2BtnAutoPill"
	_u2_btn_auto.visible = not is_desk
	_u2_btn_auto.focus_mode = Control.FOCUS_NONE
	_u2_btn_auto.anchor_left = 1.0
	_u2_btn_auto.anchor_top = 1.0
	_u2_btn_auto.anchor_right = 1.0
	_u2_btn_auto.anchor_bottom = 1.0
	_u2_btn_auto.offset_left = -148.0
	_u2_btn_auto.offset_top = -282.0
	_u2_btn_auto.offset_right = -24.0
	_u2_btn_auto.offset_bottom = -236.0
	_u2_btn_auto.add_theme_font_size_override("font_size", 17)
	_u2_btn_auto.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))
	_u2_btn_auto.pressed.connect(_on_u2_auto_pill_pressed)
	add_child(_u2_btn_auto)

	# 5. Restyle RightPedals into Modern Dark Translucent Pedals with Vector Icons
	var pedal_glass: StyleBoxFlat = _make_flat_style(Color(0.08, 0.12, 0.18, 0.72), Color(0.84, 0.90, 0.96, 0.42), 18, 2)
	var hb_glass: StyleBoxFlat = _make_flat_style(Color(0.14, 0.12, 0.09, 0.74), Color(0.96, 0.78, 0.42, 0.62), 16, 2)
	var nos_glass: StyleBoxFlat = _make_flat_style(Color(0.06, 0.18, 0.28, 0.80), Color(0.28, 0.86, 1.0, 0.76), 18, 2)

	if pad_gas != null:
		pad_gas.offset_left = 178.0
		pad_gas.offset_top = 10.0
		pad_gas.offset_right = 294.0
		pad_gas.offset_bottom = 198.0
		pad_gas.add_theme_stylebox_override("panel", pedal_glass)
		if lbl_gas != null:
			lbl_gas.visible = false
		_u2_gas_icon = U1VectorIcon.new()
		_u2_gas_icon.name = "U2GasIcon"
		_u2_gas_icon.icon_kind = "pedal_gas"
		_u2_gas_icon.icon_color = Color(0.90, 0.94, 0.98, 0.84)
		_u2_gas_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_u2_gas_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad_gas.add_child(_u2_gas_icon)

	if pad_brake != null:
		pad_brake.offset_left = 44.0
		pad_brake.offset_top = 106.0
		pad_brake.offset_right = 162.0
		pad_brake.offset_bottom = 198.0
		pad_brake.add_theme_stylebox_override("panel", pedal_glass)
		if lbl_brake != null:
			lbl_brake.visible = false
		_u2_brake_icon = U1VectorIcon.new()
		_u2_brake_icon.name = "U2BrakeIcon"
		_u2_brake_icon.icon_kind = "pedal_brake"
		_u2_brake_icon.icon_color = Color(0.92, 0.95, 0.98, 0.84)
		_u2_brake_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_u2_brake_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad_brake.add_child(_u2_brake_icon)

	if pad_handbrake != null:
		pad_handbrake.offset_left = 44.0
		pad_handbrake.offset_top = 10.0
		pad_handbrake.offset_right = 162.0
		pad_handbrake.offset_bottom = 92.0
		pad_handbrake.add_theme_stylebox_override("panel", hb_glass)
		var old_hbl: Label = pad_handbrake.get_node_or_null("Lbl") as Label
		if old_hbl != null:
			old_hbl.visible = false
		_u2_hb_icon = U1VectorIcon.new()
		_u2_hb_icon.name = "U2HbIcon"
		_u2_hb_icon.icon_kind = "pedal_hb"
		_u2_hb_icon.icon_color = Color(0.98, 0.82, 0.46, 0.88)
		_u2_hb_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_u2_hb_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad_handbrake.add_child(_u2_hb_icon)

	if pad_nos != null:
		pad_nos.offset_left = -74.0
		pad_nos.offset_top = 106.0
		pad_nos.offset_right = 30.0
		pad_nos.offset_bottom = 198.0
		pad_nos.add_theme_stylebox_override("panel", nos_glass)
		if lbl_nos != null:
			lbl_nos.add_theme_font_size_override("font_size", 16)
			lbl_nos.add_theme_color_override("font_color", Color(0.76, 0.96, 1.0))

	# 6. Restyle ManualShiftBox buttons in matching dark translucent circles
	var shift_sb: StyleBoxFlat = _make_flat_style(Color(0.08, 0.12, 0.18, 0.78), Color(0.42, 0.82, 0.96, 0.65), 28, 2)
	for sb_btn: Button in [btn_shift_up, btn_shift_down]:
		if sb_btn != null:
			sb_btn.custom_minimum_size = Vector2(56, 56)
			sb_btn.add_theme_stylebox_override("normal", shift_sb)
			sb_btn.add_theme_stylebox_override("hover", shift_sb)
			sb_btn.add_theme_stylebox_override("pressed", shift_sb)

	# Keep modal overlays above U2 widgets
	if settings_overlay != null:
		var ov_idx: int = settings_overlay.get_index()
		for u2_n: Node in [_u2_left_utils, _u2_btn_auto]:
			if u2_n != null:
				move_child(u2_n, ov_idx)
				ov_idx = settings_overlay.get_index()

	_refresh_u2_auto_pill_ui()
	_refresh_u2_headlight_ui()


func _on_u2_headlight_pressed() -> void:
	if car_visuals == null or not car_visuals.has_method("toggle_headlights"):
		return
	var is_on: bool = bool(car_visuals.call("toggle_headlights"))
	_refresh_u2_headlight_ui()
	var is_ms: bool = (GameData.get_language() == "ms")
	if is_on:
		_show_toast("Lampu Depan: HIDUP" if is_ms else "Headlights: ON")
	else:
		_show_toast("Lampu Depan: PADAM" if is_ms else "Headlights: OFF")


func _refresh_u2_headlight_ui() -> void:
	if _u2_btn_headlight == null:
		return
	var is_on: bool = (car_visuals != null and car_visuals.has_method("is_headlights_on") and bool(car_visuals.call("is_headlights_on")))
	if is_on:
		var on_sb: StyleBoxFlat = _make_flat_style(Color(0.10, 0.30, 0.38, 0.88), Color(0.44, 0.94, 1.0, 0.92), 26, 2)
		_u2_btn_headlight.add_theme_stylebox_override("normal", on_sb)
		_u2_btn_headlight.add_theme_stylebox_override("hover", on_sb)
		_u2_btn_headlight.add_theme_stylebox_override("pressed", on_sb)
		if _u2_headlight_icon != null:
			_u2_headlight_icon.icon_color = Color(1.0, 0.98, 0.80, 1.0)
			_u2_headlight_icon.queue_redraw()
	else:
		var off_sb: StyleBoxFlat = _make_flat_style(Color(0.08, 0.12, 0.18, 0.78), Color(0.68, 0.76, 0.86, 0.40), 26, 1)
		_u2_btn_headlight.add_theme_stylebox_override("normal", off_sb)
		_u2_btn_headlight.add_theme_stylebox_override("hover", off_sb)
		_u2_btn_headlight.add_theme_stylebox_override("pressed", off_sb)
		if _u2_headlight_icon != null:
			_u2_headlight_icon.icon_color = Color(0.86, 0.90, 0.96, 0.82)
			_u2_headlight_icon.queue_redraw()


func _on_u2_auto_pill_pressed() -> void:
	_set_auto_accel(not auto_accel_enabled)


func _refresh_u2_auto_pill_ui() -> void:
	if _u2_btn_auto == null:
		return
	if auto_accel_enabled:
		_u2_btn_auto.text = "Auto on"
		var on_sb: StyleBoxFlat = _make_flat_style(Color(0.06, 0.46, 0.50, 0.92), Color(0.38, 0.90, 0.94, 0.88), 23, 2)
		_u2_btn_auto.add_theme_stylebox_override("normal", on_sb)
		_u2_btn_auto.add_theme_stylebox_override("hover", on_sb)
		_u2_btn_auto.add_theme_stylebox_override("pressed", on_sb)
		_u2_btn_auto.add_theme_color_override("font_color", Color(0.96, 1.0, 1.0))
	else:
		_u2_btn_auto.text = "Auto off"
		var off_sb: StyleBoxFlat = _make_flat_style(Color(0.08, 0.12, 0.18, 0.80), Color(0.58, 0.68, 0.78, 0.42), 23, 1)
		_u2_btn_auto.add_theme_stylebox_override("normal", off_sb)
		_u2_btn_auto.add_theme_stylebox_override("hover", off_sb)
		_u2_btn_auto.add_theme_stylebox_override("pressed", off_sb)
		_u2_btn_auto.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))


func _layout_u2_safe_areas(safe_l: float, safe_r: float) -> void:
	var ctrl_left: float = maxf(24.0, safe_l + 16.0)
	var right_in: float = maxf(24.0, safe_r + 14.0)
	if _u2_left_utils != null:
		_u2_left_utils.offset_left = ctrl_left
		_u2_left_utils.offset_right = ctrl_left + 216.0
		if steer_mode == SteerMode.WHEEL:
			_u2_left_utils.offset_top = -352.0
			_u2_left_utils.offset_bottom = -236.0
		elif steer_mode == SteerMode.JOYSTICK:
			_u2_left_utils.offset_top = -346.0
			_u2_left_utils.offset_bottom = -230.0
		else:
			_u2_left_utils.offset_top = -258.0
			_u2_left_utils.offset_bottom = -142.0
	if _u2_btn_auto != null:
		_u2_btn_auto.offset_right = -right_in
		_u2_btn_auto.offset_left = -(right_in + 124.0)
		_u2_btn_auto.offset_top = -282.0
		_u2_btn_auto.offset_bottom = -236.0
	if manual_box != null:
		manual_box.offset_right = -(right_in + 382.0)
		manual_box.offset_left = -(right_in + 440.0)
		manual_box.offset_top = -196.0
		manual_box.offset_bottom = -64.0


func _update_u2_live_hud(delta: float) -> void:
	if car == null:
		return
	var lights_on: bool = (car_visuals != null and car_visuals.has_method("is_headlights_on") and bool(car_visuals.call("is_headlights_on")))
	if _u2_car_wireframe != null:
		_u2_car_wireframe.set_state(car.vehicle_health, lights_on, car.is_braking_visual, delta)
