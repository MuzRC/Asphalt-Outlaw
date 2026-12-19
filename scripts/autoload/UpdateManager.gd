extends Node

const Loc = preload("res://scripts/utils/Loc.gd")

signal check_started
signal check_completed(status: String, info: Dictionary)
signal download_progress(percent: float, downloaded_bytes: int, total_bytes: int)
signal download_finished(success: bool, mode: String, message: String)

const PATCH_META_PATH: String = "user://updates/patch_meta.json"
const PATCH_TMP_PATH: String = "user://updates/patch_download.tmp"

var is_checking: bool = false
var is_downloading: bool = false
var active_download_mode: String = "" # "pck", "apk" or "windows"
var local_apk_code: int = 1
var local_patch_version: int = 0
var last_remote_info: Dictionary = {}
var last_status: String = "idle"

var _meta_http: HTTPRequest
var _dl_http: HTTPRequest


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(GameConfig.PATCH_DIR)
	local_apk_code = GameConfig.parse_version_to_code(GameConfig.apk_version)
	_load_patch_meta()

	_meta_http = HTTPRequest.new()
	_meta_http.timeout = 18.0
	add_child(_meta_http)
	_meta_http.request_completed.connect(_on_meta_completed)

	_dl_http = HTTPRequest.new()
	_dl_http.timeout = 120.0
	_dl_http.use_threads = true
	add_child(_dl_http)
	_dl_http.request_completed.connect(_on_download_completed)


static func _get_user_agent() -> String:
	return "User-Agent: AsphaltOutlaw-Windows" if OS.has_feature("windows") else "User-Agent: AsphaltOutlaw-Android"


static func _parse_semver(ver_str: String) -> Vector3i:
	var clean: String = ver_str.strip_edges()
	if clean.begins_with("win-v"):
		clean = clean.substr(5)
	elif clean.begins_with("v"):
		clean = clean.substr(1)
	var dash_idx: int = clean.find("-")
	if dash_idx >= 0:
		clean = clean.substr(0, dash_idx)
	var parts: PackedStringArray = clean.split(".")
	var maj: int = int(parts[0]) if parts.size() >= 1 else 0
	var min_v: int = int(parts[1]) if parts.size() >= 2 else 0
	var pat: int = int(parts[2]) if parts.size() >= 3 else 0
	return Vector3i(maj, min_v, pat)


static func _is_semver_newer(remote_ver: String, local_ver: String) -> bool:
	var r: Vector3i = _parse_semver(remote_ver)
	var l: Vector3i = _parse_semver(local_ver)
	if r.x != l.x:
		return r.x > l.x
	if r.y != l.y:
		return r.y > l.y
	return r.z > l.z


func _load_patch_meta() -> void:
	local_patch_version = 0
	if not FileAccess.file_exists(GameConfig.PATCH_FILE_PATH):
		return
	if not FileAccess.file_exists(PATCH_META_PATH):
		return
	var f: FileAccess = FileAccess.open(PATCH_META_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed as Dictionary
		local_patch_version = int(d.get("patchVersion", 0))


func _save_patch_meta(patch_ver: int, latest_ver: String) -> void:
	var payload: Dictionary = {
		"patchVersion": patch_ver,
		"latestVersion": latest_ver,
		"installedAtUnix": int(Time.get_unix_time_from_system())
	}
	var f: FileAccess = FileAccess.open(PATCH_META_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "	"))
		f.close()
	local_patch_version = patch_ver


func get_version_summary() -> String:
	if OS.has_feature("windows"):
		return "Windows Beta win-v%s" % GameConfig.apk_version
	if GameConfig.loaded_patch and local_patch_version > 0:
		return "APK v%s  |  Patch v%s (#%d)" % [GameConfig.apk_version, GameConfig.app_version, local_patch_version]
	return Loc.t("upd_no_patch") % GameConfig.apk_version


func check_for_updates() -> void:
	if is_checking or is_downloading:
		return
	is_checking = true
	emit_signal("check_started")

	var bust: String = str(int(Time.get_unix_time_from_system()))
	var url: String = "%s?t=%s" % [GameConfig.VERSION_JSON_URL, bust]
	var headers: PackedStringArray = PackedStringArray([_get_user_agent()])
	var err: Error = _meta_http.request(url, headers)
	if err != OK:
		is_checking = false
		last_status = "error"
		emit_signal("check_completed", "error", {"error": Loc.t("upd_err_connect") % err})


func _on_meta_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	is_checking = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		last_status = "error"
		emit_signal("check_completed", "error", {"error": Loc.t("upd_err_http") % response_code})
		return

	var text: String = body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		last_status = "error"
		emit_signal("check_completed", "error", {"error": Loc.t("upd_err_json")})
		return

	var info: Dictionary = parsed as Dictionary
	last_remote_info = info

	# Phase W1: Keep Windows updates strictly isolated from Android APK/.pck releases.
	if OS.has_feature("windows"):
		var remote_win_ver: String = str(info.get("windowsVersion", "")).strip_edges()
		var remote_win_url: String = str(info.get("windowsUrl", "")).strip_edges()
		if remote_win_ver != "" and remote_win_url != "" and _is_semver_newer(remote_win_ver, GameConfig.apk_version):
			last_status = "windows_available"
			emit_signal("check_completed", "windows_available", info)
		else:
			last_status = "up_to_date"
			emit_signal("check_completed", "up_to_date", info)
		return
	var remote_apk_code: int = int(info.get("apkVersionCode", info.get("versionCode", 0)))
	var remote_patch_ver: int = int(info.get("patchVersion", 0))
	var remote_apk_url: String = str(info.get("apkUrl", info.get("downloadUrl", ""))).strip_edges()
	var remote_pck_url: String = str(info.get("pckUrl", "")).strip_edges()
	var effective_local_patch: int = maxi(local_apk_code, local_patch_version)

	if remote_apk_code > local_apk_code and remote_apk_url != "":
		last_status = "apk_available"
		emit_signal("check_completed", "apk_available", info)
	elif remote_patch_ver > effective_local_patch and remote_pck_url != "":
		last_status = "pck_available"
		emit_signal("check_completed", "pck_available", info)
	else:
		last_status = "up_to_date"
		emit_signal("check_completed", "up_to_date", info)


func start_pck_download() -> void:
	if OS.has_feature("windows"):
		var is_ms: bool = (GameData.get_language() == "ms")
		emit_signal("download_finished", false, "pck", "Patch .pck hanya untuk Android." if is_ms else "PCK patches are for Android only.")
		return
	if is_downloading:
		return
	var pck_url: String = str(last_remote_info.get("pckUrl", "")).strip_edges()
	if pck_url == "":
		emit_signal("download_finished", false, "pck", Loc.t("upd_err_no_pck_url"))
		return

	is_downloading = true
	active_download_mode = "pck"
	DisplayServer.screen_set_keep_on(true)

	if FileAccess.file_exists(PATCH_TMP_PATH):
		DirAccess.remove_absolute(PATCH_TMP_PATH)

	_dl_http.download_file = PATCH_TMP_PATH
	var headers: PackedStringArray = PackedStringArray([_get_user_agent()])
	var err: Error = _dl_http.request(pck_url, headers)
	if err != OK:
		is_downloading = false
		active_download_mode = ""
		DisplayServer.screen_set_keep_on(false)
		emit_signal("download_finished", false, "pck", Loc.t("upd_err_start_pck") % err)


func start_windows_download() -> void:
	var is_ms: bool = (GameData.get_language() == "ms")
	var win_url: String = str(last_remote_info.get("windowsUrl", "")).strip_edges()
	if win_url == "":
		emit_signal("download_finished", false, "windows", "Pautan muat turun Windows tiada." if is_ms else "Windows download URL missing.")
		return
	var err: Error = OS.shell_open(win_url)
	if err == OK:
		emit_signal("download_finished", true, "windows", "Pautan muat turun .exe dibuka dalam pelayar." if is_ms else "Download link for .exe opened in browser.")
	else:
		emit_signal("download_finished", false, "windows", "Gagal membuka pautan muat turun (.exe)." if is_ms else "Failed to open .exe download link.")


func start_apk_download() -> void:
	var apk_url: String = str(last_remote_info.get("apkUrl", last_remote_info.get("downloadUrl", ""))).strip_edges()
	if apk_url == "":
		emit_signal("download_finished", false, "apk", Loc.t("upd_err_no_apk_url"))
		return

	if Engine.has_singleton("AsphaltUpdaterPlugin"):
		var plugin: Object = Engine.get_singleton("AsphaltUpdaterPlugin")
		if plugin.has_method("downloadAndInstallApk"):
			plugin.call("downloadAndInstallApk", apk_url, "Asphalt Outlaw v" + str(last_remote_info.get("apkVersionName", "")))
			emit_signal("download_finished", true, "apk", Loc.t("upd_apk_bg_started"))
			return

	var err: Error = OS.shell_open(apk_url)
	if err == OK:
		emit_signal("download_finished", true, "apk", Loc.t("upd_apk_dm_sent"))
	else:
		emit_signal("download_finished", false, "apk", Loc.t("upd_err_open_apk"))


# Clean exit so next launch runs GameConfig._init() and loads the new patch.pck
# before any Autoload (GameData/CarDatabase) or cached scripts are instantiated.
func apply_downloaded_patch_and_reload() -> void:
	GameConfig.save_settings()
	GameData.save_game()
	get_tree().quit()


func _process(_delta: float) -> void:
	if not is_downloading or _dl_http == null:
		return
	var got: int = _dl_http.get_downloaded_bytes()
	var total: int = _dl_http.get_body_size()
	if total <= 0:
		total = int(last_remote_info.get("pckSize", 0))
	var pct: float = 0.0
	if total > 0:
		pct = clampf((float(got) / float(total)) * 100.0, 0.0, 100.0)
	emit_signal("download_progress", pct, got, total)


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var mode: String = active_download_mode
	is_downloading = false
	active_download_mode = ""
	DisplayServer.screen_set_keep_on(false)

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		if FileAccess.file_exists(PATCH_TMP_PATH):
			DirAccess.remove_absolute(PATCH_TMP_PATH)
		emit_signal("download_finished", false, mode, Loc.t("upd_err_dl_http") % response_code)
		return

	if mode == "pck":
		var f: FileAccess = FileAccess.open(PATCH_TMP_PATH, FileAccess.READ)
		var fsize: int = f.get_length() if f != null else 0
		if f != null:
			f.close()
		if fsize < 1024:
			DirAccess.remove_absolute(PATCH_TMP_PATH)
			emit_signal("download_finished", false, "pck", Loc.t("upd_err_pck_corrupt"))
			return

		if FileAccess.file_exists(GameConfig.PATCH_FILE_PATH):
			DirAccess.remove_absolute(GameConfig.PATCH_FILE_PATH)
		var ren_err: Error = DirAccess.rename_absolute(PATCH_TMP_PATH, GameConfig.PATCH_FILE_PATH)
		if ren_err != OK:
			emit_signal("download_finished", false, "pck", Loc.t("upd_err_save_pck") % ren_err)
			return

		var pver: int = int(last_remote_info.get("patchVersion", local_patch_version + 1))
		var lver: String = str(last_remote_info.get("latestVersion", GameConfig.apk_version))
		_save_patch_meta(pver, lver)
		emit_signal("download_progress", 100.0, fsize, fsize)
		emit_signal("download_finished", true, "pck", Loc.t("upd_pck_ready") % (float(fsize) / 1048576.0))
