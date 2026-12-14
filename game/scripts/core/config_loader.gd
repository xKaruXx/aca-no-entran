extends Node
## Autoload encargado de cargar y validar configuraciones externas (Cero Hardcodeo + Fail Fast).

const GAME_CONFIG_PATH: String = "res://config/game_config.json"
const BALANCE_CONFIG_PATH: String = "res://config/balance_config.json"

var game_config: Dictionary = {}
var balance_config: Dictionary = {}
var tutorial_config: Dictionary = {}
var art_style_config: Dictionary = {}
var is_valid: bool = false


func _ready() -> void:
	is_valid = _load_all_configs()
	if is_valid:
		print("[ConfigLoader] Configuraciones validadas correctamente (LAN port=%d, max_points=%d)." % [
			get_lan_port(),
			int(balance_config["progression"]["max_points_per_character"])
		])


func _load_all_configs() -> bool:
	var loaded_game: Variant = _read_json_dict(GAME_CONFIG_PATH)
	if loaded_game == null:
		return false
	game_config = loaded_game

	var loaded_balance: Variant = _read_json_dict(BALANCE_CONFIG_PATH)
	if loaded_balance == null:
		return false
	balance_config = loaded_balance

	if not _validate_required_sections(game_config, ["window", "camera", "blackout_lighting", "controls", "network", "gameplay_timings", "localization", "tutorial", "art", "animations"], GAME_CONFIG_PATH):
		return false
	if not _validate_required_sections(balance_config, ["progression", "difficulties", "exp_rewards", "characters", "enemies", "capture_escape", "traps", "act1_wave", "abilities", "tiimo", "survival", "express_cleanup"], BALANCE_CONFIG_PATH):
		return false

	_apply_env_overrides()

	var tut_section: Dictionary = game_config["tutorial"]
	var tut_path: String = str(tut_section.get("act1_config_path", ""))
	if tut_path.is_empty():
		push_error("[ConfigLoader] FAIL FAST: Falta tutorial.act1_config_path en game_config.json.")
		return false
	var loaded_tutorial: Variant = _read_json_dict(tut_path)
	if loaded_tutorial == null:
		return false
	tutorial_config = loaded_tutorial
	if not _validate_required_sections(tutorial_config, ["beacon", "steps"], tut_path):
		return false

	var art_section: Dictionary = game_config["art"]
	var art_path: String = str(art_section.get("art_style_config_path", ""))
	if art_path.is_empty():
		push_error("[ConfigLoader] FAIL FAST: Falta art.art_style_config_path en game_config.json.")
		return false
	var loaded_art: Variant = _read_json_dict(art_path)
	if loaded_art == null:
		return false
	art_style_config = loaded_art
	if not _validate_required_sections(art_style_config, ["palette", "shader_params", "interior_lamps"], art_path):
		return false
	return true


func _read_json_dict(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("[ConfigLoader] FAIL FAST: Falta archivo obligatorio: %s" % path)
		return null

	var raw_text: String = FileAccess.get_file_as_string(path)
	var parser: JSON = JSON.new()
	var err: Error = parser.parse(raw_text)
	if err != OK:
		push_error("[ConfigLoader] FAIL FAST: JSON invalido en %s (linea %d: %s)" % [
			path,
			parser.get_error_line(),
			parser.get_error_message()
		])
		return null

	if not (parser.data is Dictionary):
		push_error("[ConfigLoader] FAIL FAST: El JSON raiz en %s debe ser un Dictionary." % path)
		return null

	return parser.data


func _validate_required_sections(data: Dictionary, required_keys: Array[String], path: String) -> bool:
	for key: String in required_keys:
		if not data.has(key):
			push_error("[ConfigLoader] FAIL FAST: Falta seccion obligatoria '%s' en %s" % [key, path])
			return false
	return true


func _apply_env_overrides() -> void:
	var net: Dictionary = game_config["network"]
	var env_name: String = str(net.get("lan_port_env_var", ""))
	if not env_name.is_empty():
		var env_val: String = OS.get_environment(env_name).strip_edges()
		if env_val.is_valid_int():
			var port: int = env_val.to_int()
			if port > 0 and port <= 65535:
				net["default_lan_port"] = port

	var controls: Dictionary = game_config["controls"]
	var coop_env_name: String = str(controls.get("coop_mode_env_var", ""))
	if not coop_env_name.is_empty():
		var coop_val: String = OS.get_environment(coop_env_name).strip_edges().to_lower()
		if coop_val in ["1p", "2p_local"]:
			controls["default_coop_mode"] = coop_val

	var tut: Dictionary = game_config["tutorial"]
	var tut_env_name: String = str(tut.get("enabled_env_var", ""))
	if not tut_env_name.is_empty():
		var tut_val: String = OS.get_environment(tut_env_name).strip_edges().to_lower()
		if tut_val in ["0", "false", "no"]:
			tut["enabled"] = false
		elif tut_val in ["1", "true", "yes"]:
			tut["enabled"] = true


func get_lan_port() -> int:
	if not is_valid:
		return 0
	return int(game_config["network"]["default_lan_port"])


func get_camera_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir camera.")
		return {}
	return game_config["camera"]


func get_lighting_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir blackout_lighting.")
		return {}
	return game_config["blackout_lighting"]


func get_controls_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir controls.")
		return {}
	return game_config["controls"]


func get_character_config(char_id: String) -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir personaje '%s'." % char_id)
		return {}
	var chars: Dictionary = balance_config["characters"]
	if not chars.has(char_id):
		push_error("[ConfigLoader] FAIL FAST: Personaje desconocido en balance_config.json: %s" % char_id)
		return {}
	return chars[char_id]


func get_enemy_config(enemy_id: String) -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir enemigo '%s'." % enemy_id)
		return {}
	var enemies: Dictionary = balance_config["enemies"]
	if not enemies.has(enemy_id):
		push_error("[ConfigLoader] FAIL FAST: Enemigo desconocido en balance_config.json: %s" % enemy_id)
		return {}
	var profile: Dictionary = enemies[enemy_id]
	if not profile.has("base"):
		return profile
	var stats: Dictionary = enemies[profile.base].duplicate(true)
	stats.merge(profile, true)
	var variant: Dictionary = stats.model_variants[int(profile.model_variant)]
	for key in ["model_scene_path","model_scale"]:
		if profile.has(key):
			variant[key] = profile[key]
	variant.display_name_key = profile.display_name_key
	variant.flashlight_seconds = profile.flashlight_seconds
	stats.model_variants = [variant]
	return stats


func get_trap_config(trap_id: String) -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir trampa '%s'." % trap_id)
		return {}
	var traps: Dictionary = balance_config["traps"]
	if not traps.has(trap_id):
		push_error("[ConfigLoader] FAIL FAST: Trampa desconocida en balance_config.json: %s" % trap_id)
		return {}
	return traps[trap_id]


func get_act1_wave_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir act1_wave.")
		return {}
	return balance_config["act1_wave"]


func get_difficulty(diff_key: String) -> Dictionary:
	if not is_valid:
		return {}
	var diffs: Dictionary = balance_config["difficulties"]
	if not diffs.has(diff_key):
		push_error("[ConfigLoader] Dificultad desconocida: %s" % diff_key)
		return {}
	return diffs[diff_key]


# En el tutorial la dificultad modifica la preparación, el reparto lo fija el acto.
func get_act1_wave_roster(diff_key: String) -> Array[String]:
	var roster: Array[String] = []
	if not is_valid:
		return roster
	var diff_cfg: Dictionary = get_difficulty(diff_key)
	var raw_roster: Variant = get_act1_wave_config().get("wave_roster", diff_cfg.get("wave_roster", []))
	if raw_roster is Array:
		for item: Variant in (raw_roster as Array):
			var eid: String = str(item).strip_edges()
			if not eid.is_empty():
				roster.append(eid)
	if roster.is_empty():
		var fallback_count: int = maxi(2, int(diff_cfg.get("simultaneous_thieves_min", 2)))
		for _i: int in range(fallback_count):
			roster.append("chorro_novato")
	return roster


func is_tutorial_enabled() -> bool:
	if not is_valid:
		return false
	return bool(game_config["tutorial"].get("enabled", true))


func get_act1_tutorial_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir act1_tutorial.")
		return {}
	return tutorial_config


func get_abilities_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir abilities.")
		return {}
	return balance_config["abilities"]


func get_tiimo_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir tiimo.")
		return {}
	return balance_config["tiimo"]


func get_exp_reward(reward_key: String) -> int:
	if not is_valid:
		return 0
	var rewards: Dictionary = balance_config["exp_rewards"]
	return int(rewards.get(reward_key, 0))


func get_survival_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir survival.")
		return {}
	return balance_config["survival"]


func get_progression_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir progression.")
		return {}
	return balance_config["progression"]


func get_express_cleanup_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir express_cleanup.")
		return {}
	return balance_config["express_cleanup"]


func get_network_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir network.")
		return {}
	return game_config["network"]


func get_gameplay_timings_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir gameplay_timings.")
		return {}
	return game_config["gameplay_timings"]


func get_difficulty_keys() -> Array[String]:
	var keys: Array[String] = []
	if not is_valid:
		return keys
	var diffs: Dictionary = balance_config["difficulties"]
	for k: Variant in diffs.keys():
		keys.append(str(k))
	return keys


func get_art_style_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir art_style.")
		return {}
	return art_style_config


func get_animations_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir animations.")
		return {}
	return game_config["animations"]


func get_capture_escape_config() -> Dictionary:
	if not is_valid:
		push_error("[ConfigLoader] FAIL FAST: ConfigLoader no es valido al pedir capture_escape.")
		return {}
	return balance_config["capture_escape"]
