extends Node

signal check_started
signal check_completed(status: String, info: Dictionary)
signal download_progress(percent: float, downloaded_bytes: int, total_bytes: int)
signal download_finished(success: bool, mode: String, message: String)

const PATCH_META_PATH := "user://updates/patch_meta.json"
const PATCH_TMP_PATH := "user://updates/patch_download.tmp"

var is_checking: bool = false
var is_downloading: bool = false
var active_download_mode: String = "" # "pck" or "apk"
var local_apk_code: int = 1
var local_patch_version: int = 0
var last_remote_info: Dictionary = {}
var last_status: String = "idle" # "idle", "up_to_date", "pck_available", "apk_available", "error"

var _meta_http: HTTPRequest
var _dl_http: HTTPRequest


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(GameConfig.PATCH_DIR)
	local_apk_code = _parse_version_to_code(GameConfig.app_version)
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


func _parse_version_to_code(ver_str: String) -> int:
	var clean := ver_str.strip_edges().trim_prefix("v")
	var parts := clean.split(".")
	if parts.size() >= 3:
		var major := int(parts[0])
		var minor := int(parts[1])
		var patch := int(parts[2])
		if major == 1 and minor == 0:
			return max(patch, 1)
		return max(major * 100 + minor * 10 + patch, 1)
	return 1


func _load_patch_meta() -> void:
	local_patch_version = 0
	if not FileAccess.file_exists(GameConfig.PATCH_FILE_PATH):
		return
	if not FileAccess.file_exists(PATCH_META_PATH):
		return
	var f := FileAccess.open(PATCH_META_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		local_patch_version = int(parsed.get("patchVersion", 0))


func _save_patch_meta(patch_ver: int, latest_ver: String) -> void:
	var payload := {
		"patchVersion": patch_ver,
		"latestVersion": latest_ver,
		"installedAtUnix": int(Time.get_unix_time_from_system())
	}
	var f := FileAccess.open(PATCH_META_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()
	local_patch_version = patch_ver


func get_version_summary() -> String:
	if GameConfig.loaded_patch and local_patch_version > 0:
		return "APK v%s  |  Patch #%d" % [GameConfig.app_version, local_patch_version]
	return "APK v%s  |  Tiada Patch" % GameConfig.app_version


func check_for_updates() -> void:
	if is_checking or is_downloading:
		return
	is_checking = true
	emit_signal("check_started")

	var bust := str(int(Time.get_unix_time_from_system()))
	var url := "%s?t=%s" % [GameConfig.VERSION_JSON_URL, bust]
	var err := _meta_http.request(url, ["User-Agent: AsphaltOutlaw-Android"])
	if err != OK:
		is_checking = false
		last_status = "error"
		emit_signal("check_completed", "error", {"error": "Gagal sambung ke GitHub (Kod %d)." % err})


func _on_meta_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	is_checking = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		last_status = "error"
		emit_signal("check_completed", "error", {"error": "Tiada sambungan internet atau GitHub tidak dapat dicapai (HTTP %d)." % response_code})
		return

	var text := body.get_string_from_utf8()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		last_status = "error"
		emit_signal("check_completed", "error", {"error": "Format version.json tidak sah."})
		return

	last_remote_info = parsed
	var remote_apk_code := int(parsed.get("apkVersionCode", parsed.get("versionCode", 0)))
	var remote_patch_ver := int(parsed.get("patchVersion", 0))
	var remote_apk_url := str(parsed.get("apkUrl", parsed.get("downloadUrl", ""))).strip_edges()
	var remote_pck_url := str(parsed.get("pckUrl", "")).strip_edges()
	var effective_local_patch := maxi(local_apk_code, local_patch_version)

	if remote_apk_code > local_apk_code and remote_apk_url != "":
		last_status = "apk_available"
		emit_signal("check_completed", "apk_available", parsed)
	elif remote_patch_ver > effective_local_patch and remote_pck_url != "":
		last_status = "pck_available"
		emit_signal("check_completed", "pck_available", parsed)
	else:
		last_status = "up_to_date"
		emit_signal("check_completed", "up_to_date", parsed)


func start_pck_download() -> void:
	if is_downloading:
		return
	var pck_url := str(last_remote_info.get("pckUrl", "")).strip_edges()
	if pck_url == "":
		emit_signal("download_finished", false, "pck", "Pautan fail .pck tiada dalam version.json.")
		return

	is_downloading = true
	active_download_mode = "pck"
	DisplayServer.screen_set_keep_on(true)

	if FileAccess.file_exists(PATCH_TMP_PATH):
		DirAccess.remove_absolute(PATCH_TMP_PATH)

	_dl_http.download_file = PATCH_TMP_PATH
	var err := _dl_http.request(pck_url, ["User-Agent: AsphaltOutlaw-Android"])
	if err != OK:
		is_downloading = false
		active_download_mode = ""
		DisplayServer.screen_set_keep_on(false)
		emit_signal("download_finished", false, "pck", "Gagal mulakan muat turun patch (Kod %d)." % err)


func start_apk_download() -> void:
	var apk_url := str(last_remote_info.get("apkUrl", last_remote_info.get("downloadUrl", ""))).strip_edges()
	if apk_url == "":
		emit_signal("download_finished", false, "apk", "Pautan muat turun APK tiada.")
		return

	# Hook 1: If a custom Android native DownloadManager plugin is present in future builds
	if Engine.has_singleton("AsphaltUpdaterPlugin"):
		var plugin = Engine.get_singleton("AsphaltUpdaterPlugin")
		if plugin.has_method("downloadAndInstallApk"):
			plugin.downloadAndInstallApk(apk_url, "Asphalt Outlaw v" + str(last_remote_info.get("apkVersionName", "")))
			emit_signal("download_finished", true, "apk", "Muat turun latar belakang dimulakan melalui Android DownloadManager.")
			return

	# Hook 2 (Standard Godot Android Export): Hand off directly to system browser / Android DownloadManager.
	# Continues downloading in background even when screen is off, and prompts installer from notification tray.
	var err := OS.shell_open(apk_url)
	if err == OK:
		emit_signal("download_finished", true, "apk", "Muat turun APK dihantar ke Android DownloadManager (terus berjalan walau skrin padam). Tekan notifikasi bila siap untuk pasang.")
	else:
		emit_signal("download_finished", false, "apk", "Tidak dapat membuka pautan muat turun APK.")


func apply_downloaded_patch_and_reload() -> void:
	if FileAccess.file_exists(GameConfig.PATCH_FILE_PATH):
		GameConfig.try_load_local_patch()
	get_tree().change_scene_to_file("res://scenes/main/Boot.tscn")


func _process(_delta: float) -> void:
	if not is_downloading or _dl_http == null:
		return
	var got := _dl_http.get_downloaded_bytes()
	var total := _dl_http.get_body_size()
	if total <= 0:
		total = int(last_remote_info.get("pckSize", 0))
	var pct := 0.0
	if total > 0:
		pct = clampf((float(got) / float(total)) * 100.0, 0.0, 100.0)
	emit_signal("download_progress", pct, got, total)


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var mode := active_download_mode
	is_downloading = false
	active_download_mode = ""
	DisplayServer.screen_set_keep_on(false)

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		if FileAccess.file_exists(PATCH_TMP_PATH):
			DirAccess.remove_absolute(PATCH_TMP_PATH)
		emit_signal("download_finished", false, mode, "Muat turun gagal (HTTP %d)." % response_code)
		return

	if mode == "pck":
		var f := FileAccess.open(PATCH_TMP_PATH, FileAccess.READ)
		var fsize := f.get_length() if f != null else 0
		if f != null:
			f.close()
		if fsize < 1024:
			DirAccess.remove_absolute(PATCH_TMP_PATH)
			emit_signal("download_finished", false, "pck", "Fail patch terlalu kecil atau rosak.")
			return

		if FileAccess.file_exists(GameConfig.PATCH_FILE_PATH):
			DirAccess.remove_absolute(GameConfig.PATCH_FILE_PATH)
		var ren_err := DirAccess.rename_absolute(PATCH_TMP_PATH, GameConfig.PATCH_FILE_PATH)
		if ren_err != OK:
			emit_signal("download_finished", false, "pck", "Gagal menyimpan fail patch (Kod %d)." % ren_err)
			return

		var pver := int(last_remote_info.get("patchVersion", local_patch_version + 1))
		var lver := str(last_remote_info.get("latestVersion", GameConfig.app_version))
		_save_patch_meta(pver, lver)
		emit_signal("download_progress", 100.0, fsize, fsize)
		emit_signal("download_finished", true, "pck", "Patch kecil siap dimuat turun (%.2f MB)! Tekan 'Muat Semula' untuk aktifkan." % (float(fsize) / 1048576.0))
