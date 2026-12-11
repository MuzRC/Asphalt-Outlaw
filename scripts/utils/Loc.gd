extends RefCounted

# Centralized Bilingual Localization Helper (Phase 1: Core, Boot, Garage, Updater)
# Default language: "en" (English). Secondary: "ms" (Bahasa Melayu Malaysia).
# Kept intentionally without class_name so pck_patch hot-loads cleanly via preload().

static var _lang: String = "en"

const DICT_EN: Dictionary = {
	# Language switcher
	"lang_btn": "LANG: EN",
	"lang_toast": "Language: English",

	# Boot screen
	"boot_ver_plain": "v%s  |  By %s",
	"boot_ver_patch": "v%s (Patch #%d)  |  By %s",
	"boot_checking": "Checking for update pack (.pck)...",
	"boot_patch_active": "Patch active! Opening Garage...",
	"boot_apk_cleaned": "New APK detected (old patch cleared)...",
	"boot_loading_garage": "Loading Asphalt Outlaw Garage...",

	# Weather modes (8 modes)
	"weather_0": "1. Morning",
	"weather_1": "2. Scorching Noon",
	"weather_2": "3. Afternoon",
	"weather_3": "4. Night",
	"weather_4": "5. Midnight",
	"weather_5": "6. Heavy Fog",
	"weather_6": "7. Light Rain",
	"weather_7": "8. Heavy Rain",

	# Garage static UI & headers
	"garage_title": "ASPHALT OUTLAW  |  GARAGE",
	"garage_credit": "Asphalt Outlaw v%s  |  By %s  |  Drag screen to rotate 360",
	"garage_stat_power": "POWER",
	"garage_stat_speed": "SPEED",
	"garage_stat_grip": "GRIP",
	"garage_stat_brake": "BRAKES",
	"garage_btn_equipped": "EQUIPPED",
	"garage_btn_select": "SELECT VEHICLE",
	"garage_btn_buy": "BUY (RM %d)",
	"garage_progress": "Missions: %d  |  Crates: %d/40",
	"garage_tab_paint": "PAINT & FINISH",
	"garage_tab_upg": "UPGRADES",
	"garage_paint_stock_btn": "STOCK",
	"garage_paint_orig": "Paint: Original Livery",
	"garage_paint_custom": "Paint: %s (%s)",
	"garage_btn_drive": "DRIVE NOW  >>",

	# Upgrades
	"upg_engine": "Engine & Turbo",
	"upg_tire": "Tires & Grip",
	"upg_brake": "Brake System",
	"upg_weight": "Weight Reduction",
	"upg_short_engine": "Engine",
	"upg_short_tire": "Tires",
	"upg_short_brake": "Brakes",
	"upg_short_weight": "Weight Reduction",
	"upg_btn_max": "%s  [MAX]",
	"upg_btn_step": "%s  Lv.%d->%d  (RM %d)",

	# Car taglines
	"car_tagline_galant": "Agile classic JDM sedan, well-balanced for city driving & corners.",
	"car_tagline_hiace": "Versatile commercial van with steady diesel torque and easy handling.",
	"car_tagline_f150": "Rugged high-power pickup truck with strong city & highway acceleration.",
	"car_tagline_kenworth": "Classic heavy rig with monstrous torque and a rugged highway chassis.",

	# Paint swatch names
	"paint_marine_blue": "Marine Blue",
	"paint_outlaw_red": "Outlaw Red",
	"paint_stealth_black": "Stealth Black",
	"paint_sunset_orange": "Sunset Orange",
	"paint_drift_green": "Drift Green",
	"paint_pearl_white": "Pearl White",
	"paint_titan_silver": "Titan Silver",
	"paint_cyber_gold": "Cyber Gold",

	# Garage toasts
	"toast_car_switched": "Active vehicle changed!",
	"toast_car_bought": "Congrats! %s purchased!",
	"toast_need_cash": "Not enough cash! Need RM %d more.",
	"toast_buy_first": "Buy this vehicle first.",
	"toast_buy_first_paint": "Buy this vehicle first to change paint.",
	"toast_buy_first_finish": "Buy this vehicle first to change finish.",
	"toast_upg_ok": "%s upgraded!",
	"toast_upg_fail": "Not enough cash or already MAX level.",
	"toast_up_to_date": "Game is already up to date!",
	"toast_upd_fail": "Failed to check for updates.",

	# Update modal & UpdateManager
	"upd_btn_check": "UPDATE",
	"upd_btn_checking": "CHECKING...",
	"upd_btn_close": "CLOSE",
	"upd_btn_dl_default": "DOWNLOAD",
	"upd_btn_dl_pck": "DOWNLOAD PATCH (.PCK)",
	"upd_btn_dl_apk": "DOWNLOAD APK",
	"upd_btn_apply": "CLOSE & APPLY",
	"upd_title_default": "UPDATE AVAILABLE",
	"upd_title_pck": "SMALL PATCH AVAILABLE (v%s)",
	"upd_title_apk": "APK UPDATE AVAILABLE (v%s)",
	"upd_notes_default": "- Game improvements.",
	"upd_status_ready": "Ready to download.",
	"upd_size_pck": "Patch .pck size: %.2f MB",
	"upd_size_apk": "APK size: %.1f MB",
	"upd_dl_progress": "Downloading: %.2f / %.2f MB (%d%%)",
	"upd_dl_progress_unk": "Downloading: %.2f MB...",
	"upd_no_patch": "APK v%s  |  No Patch",
	"upd_err_connect": "Failed to connect to GitHub (Code %d).",
	"upd_err_http": "No internet connection or GitHub unreachable (HTTP %d).",
	"upd_err_json": "Invalid version.json format.",
	"upd_err_no_pck_url": "Missing .pck link in version.json.",
	"upd_err_start_pck": "Failed to start patch download (Code %d).",
	"upd_err_no_apk_url": "APK download link not found.",
	"upd_apk_bg_started": "Background download started via Android DownloadManager.",
	"upd_apk_dm_sent": "APK download sent to Android DownloadManager (continues with screen off). Tap notification when done to install.",
	"upd_err_open_apk": "Unable to open APK download link.",
	"upd_err_dl_http": "Download failed (HTTP %d).",
	"upd_err_pck_corrupt": "Patch file is too small or corrupted.",
	"upd_err_save_pck": "Failed to save patch file (Code %d).",
	"upd_pck_ready": "Patch ready (%.2f MB)! Tap below to close the game, then reopen to activate all changes."
}

const DICT_MS: Dictionary = {
	# Suis bahasa
	"lang_btn": "BAHASA: MY",
	"lang_toast": "Bahasa: Bahasa Melayu",

	# Skrin Boot
	"boot_ver_plain": "v%s  |  Oleh %s",
	"boot_ver_patch": "v%s (Patch #%d)  |  Oleh %s",
	"boot_checking": "Menyemak pakej kemas kini (.pck)...",
	"boot_patch_active": "Patch aktif! Membuka Garaj...",
	"boot_apk_cleaned": "APK baharu dikesan (patch lama dibersihkan)...",
	"boot_loading_garage": "Memuatkan Garaj Asphalt Outlaw...",

	# 8 Mode Cuaca
	"weather_0": "1. Pagi",
	"weather_1": "2. Tengah Hari Panas Terik",
	"weather_2": "3. Petang",
	"weather_3": "4. Malam",
	"weather_4": "5. Tengah Malam",
	"weather_5": "6. Kabus Tebal",
	"weather_6": "7. Hujan Renyai",
	"weather_7": "8. Hujan Lebat",

	# UI Garaj
	"garage_title": "ASPHALT OUTLAW  |  GARAJ",
	"garage_credit": "Asphalt Outlaw v%s  |  Oleh %s  |  Seret skrin untuk pusing 360",
	"garage_stat_power": "KUASA",
	"garage_stat_speed": "KELAJUAN",
	"garage_stat_grip": "CENGKAMAN",
	"garage_stat_brake": "BREK",
	"garage_btn_equipped": "KENDERAAN DIPILIH",
	"garage_btn_select": "GUNA KENDERAAN INI",
	"garage_btn_buy": "BELI (RM %d)",
	"garage_progress": "Misi Siap: %d  |  Peti: %d/40",
	"garage_tab_paint": "CAT & KEMASAN",
	"garage_tab_upg": "NAIK TARAF",
	"garage_paint_stock_btn": "ASAL",
	"garage_paint_orig": "Cat: Warna Asal",
	"garage_paint_custom": "Cat: %s (%s)",
	"garage_btn_drive": "PANDU SEKARANG  >>",

	# Naik Taraf
	"upg_engine": "Enjin & Turbo",
	"upg_tire": "Tayar & Cengkaman",
	"upg_brake": "Sistem Brek",
	"upg_weight": "Ringan Casis",
	"upg_short_engine": "Enjin",
	"upg_short_tire": "Tayar",
	"upg_short_brake": "Brek",
	"upg_short_weight": "Ringan Casis",
	"upg_btn_max": "%s  [MAX]",
	"upg_btn_step": "%s  Lv.%d->%d  (RM %d)",

	# Deskripsi Kereta
	"car_tagline_galant": "Sedan JDM klasik lincah yang seimbang untuk pemanduan bandar & selekoh.",
	"car_tagline_hiace": "Van komersial serba boleh dengan tork diesel stabil dan pengendalian mudah.",
	"car_tagline_f150": "Trak pikap lasak bertenaga tinggi dengan pecutan padu di bandar & lebuh raya.",
	"car_tagline_kenworth": "Kepala treler berat klasik bertork raksasa dan casis kebal di lebuh raya.",

	# Nama Warna Cat
	"paint_marine_blue": "Biru Marin",
	"paint_outlaw_red": "Merah Outlaw",
	"paint_stealth_black": "Hitam Stealth",
	"paint_sunset_orange": "Jingga Senja",
	"paint_drift_green": "Hijau Drift",
	"paint_pearl_white": "Putih Mutiara",
	"paint_titan_silver": "Perak Titan",
	"paint_cyber_gold": "Emas Siber",

	# Notifikasi Garaj
	"toast_car_switched": "Kenderaan aktif ditukar!",
	"toast_car_bought": "Tahniah! %s berjaya dibeli!",
	"toast_need_cash": "Duit tidak cukup! Perlukan RM %d lagi.",
	"toast_buy_first": "Beli kenderaan ini dahulu.",
	"toast_buy_first_paint": "Beli kenderaan ini dahulu untuk tukar cat.",
	"toast_buy_first_finish": "Beli kenderaan ini dahulu untuk tukar kemasan.",
	"toast_upg_ok": "Naik taraf %s berjaya!",
	"toast_upg_fail": "Duit tidak cukup atau sudah tahap MAX.",
	"toast_up_to_date": "Game sudah versi terkini!",
	"toast_upd_fail": "Gagal semak kemas kini.",

	# Modal Kemas Kini & UpdateManager
	"upd_btn_check": "KEMAS KINI",
	"upd_btn_checking": "MENYEMAK...",
	"upd_btn_close": "TUTUP",
	"upd_btn_dl_default": "MUAT TURUN",
	"upd_btn_dl_pck": "MUAT TURUN PATCH (.PCK)",
	"upd_btn_dl_apk": "MUAT TURUN APK",
	"upd_btn_apply": "TUTUP GAME & AKTIFKAN",
	"upd_title_default": "KEMAS KINI TERSEDIA",
	"upd_title_pck": "PATCH KECIL TERSEDIA (v%s)",
	"upd_title_apk": "KEMAS KINI APK TERSEDIA (v%s)",
	"upd_notes_default": "- Penambahbaikan permainan.",
	"upd_status_ready": "Sedia untuk dimuat turun.",
	"upd_size_pck": "Saiz patch .pck: %.2f MB",
	"upd_size_apk": "Saiz APK: %.1f MB",
	"upd_dl_progress": "Memuat turun: %.2f / %.2f MB (%d%%)",
	"upd_dl_progress_unk": "Memuat turun: %.2f MB...",
	"upd_no_patch": "APK v%s  |  Tiada Patch",
	"upd_err_connect": "Gagal sambung ke GitHub (Kod %d).",
	"upd_err_http": "Tiada sambungan internet atau GitHub tidak dapat dicapai (HTTP %d).",
	"upd_err_json": "Format version.json tidak sah.",
	"upd_err_no_pck_url": "Pautan fail .pck tiada dalam version.json.",
	"upd_err_start_pck": "Gagal mulakan muat turun patch (Kod %d).",
	"upd_err_no_apk_url": "Pautan muat turun APK tiada.",
	"upd_apk_bg_started": "Muat turun latar belakang dimulakan melalui Android DownloadManager.",
	"upd_apk_dm_sent": "Muat turun APK dihantar ke Android DownloadManager (terus berjalan walau skrin padam). Tekan notifikasi bila siap untuk pasang.",
	"upd_err_open_apk": "Tidak dapat membuka pautan muat turun APK.",
	"upd_err_dl_http": "Muat turun gagal (HTTP %d).",
	"upd_err_pck_corrupt": "Fail patch terlalu kecil atau rosak.",
	"upd_err_save_pck": "Gagal menyimpan fail patch (Kod %d).",
	"upd_pck_ready": "Patch siap (%.2f MB)! Tekan butang di bawah untuk tutup game, kemudian buka semula supaya semua perubahan aktif sepenuhnya."
}


static func set_lang(lang: String) -> void:
	_lang = "ms" if lang == "ms" else "en"


static func get_lang() -> String:
	return _lang


static func is_ms() -> bool:
	return _lang == "ms"


static func t(key: String) -> String:
	if _lang == "ms" and DICT_MS.has(key):
		return str(DICT_MS[key])
	if DICT_EN.has(key):
		return str(DICT_EN[key])
	return key


static func weather_label(mode: int) -> String:
	var m: int = posmod(mode, 8)
	return t("weather_%d" % m)
