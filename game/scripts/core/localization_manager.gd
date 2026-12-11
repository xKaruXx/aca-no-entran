extends Node
## Autoload encargado de la localizacion (es, en, pt_BR, ko, zh_CN, ja) sin hardcodeo.

const SETTINGS_PATH: String = "user://settings.cfg"
const SETTINGS_SECTION: String = "localization"
const SETTINGS_KEY: String = "locale"

var supported_locales: Array[String] = []
var fallback_locale: String = "en"
var active_locale: String = ""
var is_ready: bool = false


func _ready() -> void:
	if not ConfigLoader.is_valid:
		push_error("[LocalizationManager] FAIL FAST: ConfigLoader no es valido.")
		return

	var loc_cfg: Dictionary = ConfigLoader.game_config["localization"]
	fallback_locale = str(loc_cfg.get("fallback_locale", "en"))
	for loc: Variant in loc_cfg.get("supported_locales", []):
		supported_locales.append(str(loc))

	if supported_locales.is_empty():
		push_error("[LocalizationManager] FAIL FAST: supported_locales esta vacio en game_config.json.")
		return

	var csv_path: String = str(loc_cfg.get("translations_path", ""))
	if not _load_csv_translations(csv_path):
		return

	var resolved: String = _resolve_startup_locale(loc_cfg)
	active_locale = resolved
	TranslationServer.set_locale(active_locale)
	is_ready = true

	var diff_easy: Dictionary = ConfigLoader.get_difficulty("chorros_novatos")
	var diff_key: String = str(diff_easy.get("label_key", "DIFF_EASY"))
	print("[LocalizationManager] Idioma activo=%s | GAME_TITLE=%s | DIFF_EASY=%s" % [
		active_locale,
		tr("GAME_TITLE"),
		tr(diff_key)
	])


func _load_csv_translations(csv_path: String) -> bool:
	if csv_path.is_empty() or not FileAccess.file_exists(csv_path):
		push_error("[LocalizationManager] FAIL FAST: No existe el archivo de traducciones: %s" % csv_path)
		return false

	var file: FileAccess = FileAccess.open(csv_path, FileAccess.READ)
	if file == null:
		push_error("[LocalizationManager] FAIL FAST: No se pudo abrir %s (err=%d)" % [csv_path, FileAccess.get_open_error()])
		return false

	var headers: PackedStringArray = file.get_csv_line(",")
	if headers.size() < 2:
		push_error("[LocalizationManager] FAIL FAST: Header CSV invalido en %s" % csv_path)
		return false

	var locale_col_map: Dictionary = {}
	var translations_by_locale: Dictionary = {}
	for loc: String in supported_locales:
		var col_idx: int = headers.find(loc)
		if col_idx == -1:
			push_error("[LocalizationManager] FAIL FAST: Falta columna de idioma '%s' en %s" % [loc, csv_path])
			return false
		locale_col_map[loc] = col_idx
		var t: Translation = Translation.new()
		t.locale = loc
		translations_by_locale[loc] = t

	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line(",")
		if row.is_empty():
			continue
		var key: String = row[0].strip_edges()
		if key.is_empty():
			continue
		for loc: String in supported_locales:
			var col_idx: int = int(locale_col_map[loc])
			var value: String = row[col_idx] if col_idx < row.size() else ""
			var tr_res: Translation = translations_by_locale[loc]
			tr_res.add_message(key, value)

	for loc: String in supported_locales:
		TranslationServer.add_translation(translations_by_locale[loc])

	return true


func _resolve_startup_locale(loc_cfg: Dictionary) -> String:
	var env_var: String = str(loc_cfg.get("locale_env_var", ""))
	if not env_var.is_empty():
		var env_loc: String = _normalize_locale(OS.get_environment(env_var).strip_edges())
		if env_loc in supported_locales:
			return env_loc

	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved: String = _normalize_locale(str(cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY, "")))
		if saved in supported_locales:
			return saved

	var os_loc: String = _normalize_locale(OS.get_locale())
	if os_loc in supported_locales:
		return os_loc

	var def_loc: String = str(loc_cfg.get("default_locale", fallback_locale))
	if def_loc in supported_locales:
		return def_loc

	return fallback_locale


func _normalize_locale(raw: String) -> String:
	if raw.is_empty():
		return ""
	var clean: String = raw.replace("-", "_")
	if clean in supported_locales:
		return clean
	var lower: String = clean.to_lower()
	if lower.begins_with("pt"):
		return "pt_BR"
	if lower.begins_with("zh"):
		return "zh_CN"
	if lower.begins_with("ja"):
		return "ja"
	if lower.begins_with("ko"):
		return "ko"
	if lower.begins_with("es"):
		return "es"
	if lower.begins_with("en"):
		return "en"
	return clean


func set_locale(locale: String) -> bool:
	var norm: String = _normalize_locale(locale)
	if not (norm in supported_locales):
		push_error("[LocalizationManager] Idioma no soportado: %s" % locale)
		return false

	active_locale = norm
	TranslationServer.set_locale(active_locale)

	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY, active_locale)
	cfg.save(SETTINGS_PATH)
	if EventBus != null:
		EventBus.locale_changed.emit(active_locale)
	return true
