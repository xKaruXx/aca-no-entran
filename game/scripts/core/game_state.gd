extends Node
## Autoload de estado del acto actual: fase (PREP/SIEGE/VICTORY/DEFEAT), stock de trampas y capturas.

signal save_failed

const SAVE_VERSION := 2
const PHASE_MENU: String = "MENU"
const PHASE_PREP: String = "PREP"
const PHASE_SIEGE: String = "SIEGE"
const PHASE_CLEANUP: String = "EXPRESS_CLEANUP"
const PHASE_VICTORY: String = "VICTORY"
const PHASE_DEFEAT: String = "DEFEAT"
const TRAP_ORDER: Array[String] = ["bolitas", "detergente", "bloques", "alarma", "harina", "red"]
const ALL_STOCK_TRAPS: Array[String] = ["bolitas", "detergente", "silla", "bloques", "alarma", "harina", "red"]
# Mismo orden que entries y targets del plano. La etiqueta se deriva del
# modelo para que el objeto en la casa y el del informe tengan el mismo nombre.
const LOOT_MODELS := ["Consola","Vajilla","Canasto","Cafetera","Herramientas","Bici","Joyero","Consola","Camping","AutoRC","Album"]

var phase: String = PHASE_MENU
var power_on := false
var act := 1
var unlocked_act := 1
# Un bit por acto. Los reintentos permiten armar la trampa, sin duplicar EXP.
var used_drawing_bonuses := 0
var knows_bucket_control := false
var album := preload("res://scripts/core/comic_album.gd").new()
var in_prologue := false
const SLOT_COUNT := 4
var active_slot := 1
var _default_tutorial := true
var _default_difficulty := "chorros_novatos"
var _base_file := "user://house_progress.cfg"
var progress_file: String:
	get:
		return slot_file(active_slot)
	set(value):
		_base_file = value
		active_slot = _last_slot()
		if is_ready and ProgressionManager.is_ready:
			load_campaign()
var has_campaign := false
var save_problem := false
var _incompatible_save := false
var stolen := 0
var stolen_entries: Array[int] = []
var siege_remaining := 0.0
var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://config/house_plan.json"))
var selected_difficulty: String = "chorros_novatos"
var trap_stock: Dictionary = {}
var captured_twins: Dictionary = {}
var routed_thieves: int = 0
var total_thieves: int = 2
var finish_reason_key: String = ""
var is_ready: bool = false
var is_notebook_open: bool = false
var tutorial_active: bool = false
var tutorial_action := ""
var tutorial_can_start_wave: bool = true
var tutorial_completed_once: bool = false
var tutorial_step_index: int = 0
var tutorial_total_steps: int = 0
var session_exp: int = 0
var _comic_practice_paid := false
var twin_exp := {"maximo": 0, "constantino": 0}
var act_exp_earned: int = 0
var tiimo_bond_points: int = 0
var tiimo_bond_level: int = 0
var tiimo_bond_threshold: int = 100
var had_any_capture: bool = false
var max_streak_mult: float = 1.0
var cleanup_total_mess: int = 0
var cleanup_cleaned_mess: int = 0
var cleanup_remaining: float = 0.0
var final_rank: String = "C"
var final_rank_comment_key: String = "RANK_C_COMMENT"


func slot_file(slot: int) -> String:
	# El primer espacio conserva siempre el archivo de las versiones anteriores.
	if _base_file.is_empty() or slot==1:
		return _base_file
	return _base_file.get_basename()+"_%d.cfg"%slot


func _last_slot() -> int:
	if _base_file.is_empty() or not FileAccess.file_exists(_base_file+".selected"):
		return 1
	var selection := ConfigFile.new()
	if selection.load(_base_file+".selected")==OK:
		var value = selection.get_value("menu","slot",1)
		if value is int and value>=1 and value<=SLOT_COUNT and FileAccess.file_exists(slot_file(value)):
			return value
	return 1


func _readable_campaign(data: ConfigFile) -> bool:
	var version = data.get_value("campaign","version",1)
	var level = data.get_value("campaign","unlocked",false)
	var xp = data.get_value("campaign","exp",0)
	return version is int and version>=1 and version<=SAVE_VERSION and level is int and xp is int


func slot_summary(slot: int) -> Dictionary:
	if slot<1 or slot>SLOT_COUNT:
		return {"occupied":false,"valid":false}
	var path := slot_file(slot)
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"occupied":false,"valid":true}
	var data := ConfigFile.new()
	if data.load(path)!=OK or not _readable_campaign(data):
		return {"occupied":true,"valid":false}
	var level = data.get_value("campaign","unlocked")
	var xp = data.get_value("campaign","exp",0)
	var diff = data.get_value("campaign","difficulty",_default_difficulty)
	if not diff is String or diff not in ConfigLoader.get_difficulty_keys():
		diff = _default_difficulty
	var stamp := Time.get_datetime_dict_from_unix_time(FileAccess.get_modified_time(path)+Time.get_time_zone_from_system().bias*60)
	return {"occupied":true,"valid":true,"act":clampi(level,1,plan.acts.size()),"xp":maxi(xp,0),
		"difficulty":diff,"date":"%02d/%02d/%04d  %02d:%02d"%[stamp.day,stamp.month,stamp.year,stamp.hour,stamp.minute]}


func select_slot(slot: int, replace := false) -> bool:
	if not is_ready or phase!=PHASE_MENU or in_prologue or is_notebook_open or slot<1 or slot>SLOT_COUNT or _base_file.is_empty():
		return false
	var info := slot_summary(slot)
	if not info.valid:
		return _save_error()
	var old_slot := active_slot
	active_slot = slot
	if replace or not info.occupied:
		if not start_new_campaign():
			active_slot = old_slot
			return false
	else:
		load_campaign()
		if save_problem:
			active_slot = old_slot
			load_campaign()
			return false
	# El archivo de selección sólo recuerda qué cuaderno se usó por última vez.
	var selection := ConfigFile.new()
	selection.set_value("menu","slot",slot)
	if selection.save(_base_file+".selected")!=OK:
		_save_error()
	act = unlocked_act
	total_thieves = wave_roster().size()
	EventBus.difficulty_changed.emit(selected_difficulty)
	return true


func load_campaign() -> void:
	var data := ConfigFile.new()
	_incompatible_save = false
	save_problem = false
	if not progress_file.is_empty() and FileAccess.file_exists(progress_file):
		var result := data.load(progress_file)
		# No sobrescribir una partida de una versión posterior ni un archivo ilegible.
		if result != OK or not _readable_campaign(data):
			_incompatible_save = true
			_save_error()
			data.clear()
	_restore_campaign(data)


func _restore_campaign(data: ConfigFile) -> void:
	var unlocked = data.get_value("campaign","unlocked",1)
	has_campaign = data.has_section_key("campaign","unlocked")
	unlocked_act = clampi(unlocked,1,plan.acts.size()) if unlocked is int else 1
	var xp = data.get_value("campaign","exp",0)
	session_exp = maxi(xp,0) if xp is int else 0
	var bond = data.get_value("campaign","tiimo",0)
	tiimo_bond_points = clampi(bond,0,tiimo_bond_threshold) if bond is int else 0
	_update_bond_level()
	var completed = data.get_value("campaign","tutorial_complete",false)
	tutorial_completed_once = completed is bool and completed
	var practice = data.get_value("campaign","comic_practice",tutorial_completed_once)
	_comic_practice_paid = practice is bool and practice
	var tutorial = data.get_value("campaign","tutorial_enabled",_default_tutorial)
	ConfigLoader.game_config.tutorial.enabled = tutorial if tutorial is bool else _default_tutorial
	var used = data.get_value("campaign","drawing_bonuses",0)
	used_drawing_bonuses = used if used is int else 0
	var manual = data.get_value("campaign","bucket_control",false)
	knows_bucket_control = manual is bool and manual
	var difficulty = data.get_value("campaign","difficulty",_default_difficulty)
	selected_difficulty = difficulty if difficulty is String and difficulty in ConfigLoader.get_difficulty_keys() else _default_difficulty
	# El formato original sólo guardaba el acto. Cada acto abierto acredita
	# exactamente los hitos anteriores, también al migrar ese formato.
	album.restore(data.get_value("campaign","album",{}))
	var notebook = data.get_value("campaign","notebook",{})
	ProgressionManager.restore_notebook(notebook if notebook is Dictionary else {},session_exp,unlocked_act)
	EventBus.exp_changed.emit(session_exp,0,"")
	EventBus.tiimo_bond_changed.emit(tiimo_bond_points,tiimo_bond_level,tiimo_bond_threshold)


func _save_error() -> bool:
	save_problem = true
	save_failed.emit()
	return false


func _write_campaign(data: ConfigFile) -> bool:
	if progress_file.is_empty():
		return true
	# Escribir junto al destino. Si se interrumpe la escritura, la última
	# partida completa sigue en su sitio.
	var path := ProjectSettings.globalize_path(progress_file)
	var tmp := path+".tmp"
	if data.save(tmp) != OK or DirAccess.rename_absolute(tmp,path) != OK:
		return _save_error()
	save_problem = false
	return true


func save_campaign() -> bool:
	if _incompatible_save:
		return false
	var data := ConfigFile.new()
	data.set_value("campaign","version",SAVE_VERSION)
	data.set_value("campaign","unlocked",unlocked_act)
	data.set_value("campaign","drawing_bonuses",used_drawing_bonuses)
	data.set_value("campaign","bucket_control",knows_bucket_control)
	data.set_value("campaign","exp",session_exp)
	data.set_value("campaign","comic_practice",_comic_practice_paid)
	data.set_value("campaign","tiimo",tiimo_bond_points)
	data.set_value("campaign","tutorial_complete",tutorial_completed_once)
	data.set_value("campaign","tutorial_enabled",ConfigLoader.game_config.tutorial.enabled)
	data.set_value("campaign","difficulty",selected_difficulty)
	data.set_value("campaign","notebook",ProgressionManager.notebook_data())
	data.set_value("campaign","album",album.data())
	if not _write_campaign(data):
		return false
	has_campaign = true
	return true


func start_new_campaign() -> bool:
	# Sólo después de confirmar en el menú. Si falla el reemplazo, conservar
	# también el cuaderno y el vínculo que están en memoria.
	if phase != PHASE_MENU or in_prologue:
		return false
	if not slot_summary(active_slot).valid:
		return _save_error()
	var data := ConfigFile.new()
	data.set_value("campaign","version",SAVE_VERSION)
	data.set_value("campaign","unlocked",1)
	data.set_value("campaign","difficulty",selected_difficulty)
	data.set_value("campaign","tutorial_enabled",ConfigLoader.game_config.tutorial.enabled)
	if not _write_campaign(data):
		return false
	_incompatible_save = false
	act = 1
	_restore_campaign(data)
	return true


func _update_bond_level() -> void:
	if unlocked_act >= 3:
		tiimo_bond_points = tiimo_bond_threshold
		tiimo_bond_level = 3 if unlocked_act >= 5 else 2
	else:
		tiimo_bond_level = int(tiimo_bond_points >= tiimo_bond_threshold)


func _unlock_next() -> void:
	var next := mini(act+1,plan.acts.size())
	if act != unlocked_act or next <= unlocked_act:
		return
	unlocked_act = next
	if act in [2,3,4,5]:
		for id in ProgressionManager.CHAR_IDS:
			ProgressionManager.grant_milestone_point(id)
	_update_bond_level()
	EventBus.tiimo_bond_changed.emit(tiimo_bond_points,tiimo_bond_level,tiimo_bond_threshold)
	save_campaign()


func wave_roster() -> Array[String]:
	if act == 1:
		return ConfigLoader.get_act1_wave_roster(selected_difficulty)
	var list: Array[String] = []
	list.assign(plan.roster.slice(0, act + 1))
	return list


func can_advance() -> bool:
	return phase == PHASE_VICTORY and act < plan.acts.size()


func theft_limit() -> int:
	var difficulty := ConfigLoader.get_difficulty(selected_difficulty)
	return clampi(int(difficulty.get("max_lost_loot",total_thieves)),1,ceili(total_thieves*.5))


func loot_key(index: int) -> String:
	return "LOOT_"+str(LOOT_MODELS[index]).to_upper()


func record_theft(entry_index := -1) -> void:
	# La última salida puede disparar el resultado en este mismo fotograma.
	if entry_index>=0 and entry_index<LOOT_MODELS.size() and entry_index<plan.entries.size():
		stolen_entries.append(entry_index)
	stolen += 1
	if stolen >= theft_limit():
		finish_act(false, "RESULTS_LOOT_LOST")



func _ready() -> void:
	EventBus.power_restored_changed.connect(func(on: bool): power_on = on)
	EventBus.tutorial_completed.connect(save_campaign)
	EventBus.interactable_used.connect(album.used)
	album.changed.connect(save_campaign)
	if not ConfigLoader.is_valid:
		push_error("[GameState] FAIL FAST: ConfigLoader no es valido.")
		return
	var timings_cfg: Dictionary = ConfigLoader.get_gameplay_timings_config()
	_default_difficulty = str(timings_cfg.get("default_difficulty", "chorros_novatos"))
	_default_tutorial = ConfigLoader.is_tutorial_enabled()
	selected_difficulty = _default_difficulty
	active_slot = _last_slot()
	reset_for_act1(true)
	is_ready = true


func reset_for_act1(start_in_menu: bool = false) -> void:
	var wave_cfg: Dictionary = ConfigLoader.get_act1_wave_config()
	if wave_cfg.is_empty():
		return

	album.begin_act()
	trap_stock.clear()
	for trap_id: String in ALL_STOCK_TRAPS:
		var trap_cfg: Dictionary = ConfigLoader.get_trap_config(trap_id)
		var start_stock: int = int(trap_cfg.get("starting_stock", 0))
		trap_stock[trap_id] = start_stock
		EventBus.trap_stock_changed.emit(trap_id, start_stock)

	captured_twins = {
		"maximo": false,
		"constantino": false,
	}
	routed_thieves = 0
	stolen = 0
	stolen_entries.clear()
	siege_remaining = float(plan.siegeSeconds[act - 1])
	var roster := wave_roster()
	total_thieves = maxi(2, roster.size())
	finish_reason_key = ""
	is_notebook_open = false
	had_any_capture = false
	max_streak_mult = 1.0
	for cid in twin_exp:
		twin_exp[cid] = 0
	act_exp_earned = 0
	cleanup_total_mess = 0
	cleanup_cleaned_mess = 0
	cleanup_remaining = 0.0
	final_rank = "C"
	final_rank_comment_key = "RANK_C_COMMENT"

	var tiimo_cfg: Dictionary = ConfigLoader.get_tiimo_config()
	tiimo_bond_threshold = int(tiimo_cfg.get("bond_level_1_threshold", 100))
	if not start_in_menu:
		ProgressionManager.reset_session_streak()
		save_campaign()
	if EventBus != null:
		EventBus.exp_changed.emit(session_exp, 0, "")
		EventBus.tiimo_bond_changed.emit(tiimo_bond_points, tiimo_bond_level, tiimo_bond_threshold)
	set_phase(PHASE_MENU if start_in_menu else PHASE_PREP)


func set_difficulty(diff_key: String) -> void:
	var diff_cfg: Dictionary = ConfigLoader.get_difficulty(diff_key)
	if diff_cfg.is_empty():
		return
	selected_difficulty = diff_key
	if has_campaign:
		save_campaign()
	total_thieves = maxi(2, wave_roster().size())
	if EventBus != null:
		EventBus.difficulty_changed.emit(selected_difficulty)


func set_notebook_open(open: bool) -> void:
	is_notebook_open = open


func set_phase(new_phase: String) -> void:
	if phase == new_phase and not finish_reason_key.is_empty():
		return
	phase = new_phase
	EventBus.phase_changed.emit(phase)


func learn_bucket_control() -> bool:
	if knows_bucket_control or act < 3 or phase not in [PHASE_PREP,PHASE_SIEGE]:
		return false
	knows_bucket_control = true
	save_campaign()
	return true


func knows_trap(id: String) -> bool:
	return id in TRAP_ORDER and act >= int(ConfigLoader.get_trap_config(id).get("act",1))


func get_trap_stock(trap_id: String) -> int:
	return int(trap_stock.get(trap_id, 0))


func has_trap_stock(trap_id: String) -> bool:
	return get_trap_stock(trap_id) > 0


func consume_trap_stock(trap_id: String) -> bool:
	var current: int = get_trap_stock(trap_id)
	if current <= 0:
		return false
	var next_val: int = current - 1
	trap_stock[trap_id] = next_val
	EventBus.trap_stock_changed.emit(trap_id, next_val)
	return true


func add_trap_stock(trap_id: String, amount: int) -> void:
	if amount <= 0:
		return
	var next_val: int = get_trap_stock(trap_id) + amount
	trap_stock[trap_id] = next_val
	EventBus.trap_stock_changed.emit(trap_id, next_val)


func register_thief_routed(thief_name: String, escaped_with_loot := false) -> void:
	if phase != PHASE_SIEGE:
		return
	routed_thieves += 1
	if escaped_with_loot:
		EventBus.wave_progress_changed.emit(routed_thieves,total_thieves,0.)
	else:
		add_exp("thief_routed")
		EventBus.thief_routed.emit(thief_name)
	if routed_thieves >= total_thieves:
		set_phase(PHASE_CLEANUP)


func set_twin_captured(char_id: String, captured: bool) -> void:
	captured_twins[char_id] = captured
	if captured:
		had_any_capture = true
	if phase != PHASE_SIEGE:
		return
	if bool(captured_twins.get("maximo", false)) and bool(captured_twins.get("constantino", false)):
		finish_act(false, "HUD_REASON_BOTH_CAPTURED")


func begin_express_cleanup(total_mess: int, duration_seconds: float) -> void:
	cleanup_total_mess = maxi(0, total_mess)
	cleanup_cleaned_mess = 0
	cleanup_remaining = maxf(1.0, duration_seconds)
	if EventBus != null:
		EventBus.cleanup_progress_changed.emit(cleanup_cleaned_mess, cleanup_total_mess, cleanup_remaining)


func register_cleanup_cleaned() -> void:
	if phase != PHASE_CLEANUP:
		return
	cleanup_cleaned_mess = mini(cleanup_total_mess, cleanup_cleaned_mess + 1)
	if EventBus != null:
		EventBus.cleanup_progress_changed.emit(cleanup_cleaned_mess, cleanup_total_mess, cleanup_remaining)
	if cleanup_cleaned_mess >= cleanup_total_mess:
		finish_express_cleanup()


func finish_express_cleanup() -> void:
	if phase != PHASE_CLEANUP:
		return
	var cleared := routed_thieves>=total_thieves and stolen==0
	if not had_any_capture and cleared:
		add_exp("perfect_act_no_capture")
	_compute_final_rank()
	album.finish_cleanup()
	finish_act(true,"HUD_REASON_ALL_ROUTED" if cleared else "HUD_REASON_SURVIVED")


func _compute_final_rank() -> void:
	var cleanup_cfg: Dictionary = ConfigLoader.get_express_cleanup_config()
	var ratio: float = float(cleanup_cleaned_mess) / float(maxi(1, cleanup_total_mess))
	var s_thr: float = float(cleanup_cfg.get("rank_s_cleanup_ratio", 0.85))
	var a_thr: float = float(cleanup_cfg.get("rank_a_cleanup_ratio", 0.6))
	var b_thr: float = float(cleanup_cfg.get("rank_b_cleanup_ratio", 0.3))

	if ratio >= s_thr and not had_any_capture and stolen == 0 and routed_thieves>=total_thieves:
		final_rank = "S"
		final_rank_comment_key = "RANK_S_COMMENT"
	elif ratio >= a_thr:
		final_rank = "A"
		final_rank_comment_key = "RANK_A_COMMENT"
	elif ratio >= b_thr:
		final_rank = "B"
		final_rank_comment_key = "RANK_B_COMMENT"
	else:
		final_rank = "C"
		final_rank_comment_key = "RANK_C_COMMENT"


func notify_rescue_timeout(_char_id: String) -> void:
	if phase != PHASE_SIEGE:
		return
	finish_act(false, "HUD_REASON_RESCUE_TIMEOUT")


func finish_act(victory: bool, reason_key: String) -> void:
	if phase == PHASE_VICTORY or phase == PHASE_DEFEAT:
		return
	if victory:
		_unlock_next()
	finish_reason_key = reason_key
	if not victory:
		final_rank = "C"
		final_rank_comment_key = "RANK_C_COMMENT"
	set_phase(PHASE_VICTORY if victory else PHASE_DEFEAT)
	EventBus.act_finished.emit(victory, reason_key)


func preparation_seconds(for_act: int) -> float:
	var difficulty := ConfigLoader.get_difficulty(selected_difficulty)
	var base := float(difficulty.get("prep_seconds", ConfigLoader.get_act1_wave_config().get("prep_seconds", 60.)))
	var seconds := base + (for_act - 1) * 10.
	if InputRouter.coop_mode == InputRouter.MODE_1P:
		seconds = roundf(seconds * float(ConfigLoader.get_act1_wave_config().get("solo_prep_multiplier",1.)))
	return seconds


func preparation_locked() -> bool:
	return tutorial_active and not tutorial_can_start_wave


func set_tutorial_state(active: bool, can_start_wave: bool, step_index: int, total_steps: int, action := "") -> void:
	tutorial_action = action if active else ""
	tutorial_active = active
	tutorial_can_start_wave = can_start_wave
	tutorial_step_index = step_index
	tutorial_total_steps = total_steps


# Aporte del acto al total compartido que financia el cuaderno.
func reward_twin(cid: String, reward_key: String, times := 1) -> void:
	if twin_exp.has(cid):
		var points := add_exp(reward_key,times)
		twin_exp[cid] += points


func practice_comedy(cid: String) -> void:
	# Una única práctica guiada por campaña. En el asedio se cobra por acertar.
	if phase==PHASE_PREP and tutorial_active and tutorial_action=="comic" and not _comic_practice_paid:
		_comic_practice_paid = true
		reward_twin(cid,"comedic_skill")


func add_exp(reward_key: String, times := 1) -> int:
	if not ConfigLoader.is_valid:
		return 0
	var base_exp: int = ConfigLoader.get_exp_reward(reward_key)
	return add_raw_exp(base_exp*times, reward_key)


func add_raw_exp(base_amount: int, reason_key: String) -> int:
	if base_amount <= 0 or not ConfigLoader.is_valid:
		return 0
	var diff_cfg: Dictionary = ConfigLoader.get_difficulty(selected_difficulty)
	var diff_mult: float = float(diff_cfg.get("exp_multiplier", 1.0))
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	var streak_mult: float = float(prog.call("get_current_multiplier")) if prog != null and prog.has_method("get_current_multiplier") else 1.0
	var delta_exp: int = int(round(float(base_amount) * diff_mult * streak_mult))
	if delta_exp <= 0:
		return 0
	session_exp += delta_exp
	act_exp_earned += delta_exp
	if prog != null and prog.has_method("on_exp_changed"):
		prog.call("on_exp_changed", session_exp)
	if EventBus != null:
		EventBus.exp_changed.emit(session_exp, delta_exp, reason_key)
	save_campaign()
	return delta_exp


func add_tiimo_bond(points: int) -> bool:
	# La pantufla sigue llamando a Tiimo, pero sólo se premia subir el vínculo.
	if points <= 0 or tiimo_bond_points>=tiimo_bond_threshold:
		return false
	var prev_level: int = tiimo_bond_level
	tiimo_bond_points = mini(tiimo_bond_threshold, tiimo_bond_points + points)
	_update_bond_level()
	if add_exp("tiimo_bond_gesture") == 0:
		save_campaign()
	if EventBus != null:
		EventBus.tiimo_bond_changed.emit(tiimo_bond_points, tiimo_bond_level, tiimo_bond_threshold)
	return tiimo_bond_level > prev_level
