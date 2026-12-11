extends Node
## Autoload de estado del acto actual: fase (PREP/SIEGE/VICTORY/DEFEAT), stock de trampas y capturas.

const PHASE_MENU: String = "MENU"
const PHASE_PREP: String = "PREP"
const PHASE_SIEGE: String = "SIEGE"
const PHASE_CLEANUP: String = "EXPRESS_CLEANUP"
const PHASE_VICTORY: String = "VICTORY"
const PHASE_DEFEAT: String = "DEFEAT"
const TRAP_ORDER: Array[String] = ["bolitas", "detergente"]
const ALL_STOCK_TRAPS: Array[String] = ["bolitas", "detergente", "silla"]

var phase: String = PHASE_MENU
var selected_difficulty: String = "chorros_novatos"
var trap_stock: Dictionary = {}
var captured_twins: Dictionary = {}
var routed_thieves: int = 0
var total_thieves: int = 2
var finish_reason_key: String = ""
var is_ready: bool = false
var is_notebook_open: bool = false
var tutorial_active: bool = false
var tutorial_can_start_wave: bool = true
var tutorial_completed_once: bool = false
var tutorial_step_index: int = 0
var tutorial_total_steps: int = 0
var session_exp: int = 0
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


func _ready() -> void:
	if not ConfigLoader.is_valid:
		push_error("[GameState] FAIL FAST: ConfigLoader no es valido.")
		return
	var timings_cfg: Dictionary = ConfigLoader.get_gameplay_timings_config()
	selected_difficulty = str(timings_cfg.get("default_difficulty", "chorros_novatos"))
	reset_for_act1(true)
	is_ready = true


func reset_for_act1(start_in_menu: bool = false) -> void:
	var wave_cfg: Dictionary = ConfigLoader.get_act1_wave_config()
	if wave_cfg.is_empty():
		return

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
	var roster: Array[String] = ConfigLoader.get_difficulty_wave_roster(selected_difficulty)
	total_thieves = maxi(2, roster.size())
	finish_reason_key = ""
	is_notebook_open = false
	had_any_capture = false
	max_streak_mult = 1.0
	act_exp_earned = 0
	cleanup_total_mess = 0
	cleanup_cleaned_mess = 0
	cleanup_remaining = 0.0
	final_rank = "C"
	final_rank_comment_key = "RANK_C_COMMENT"

	var tiimo_cfg: Dictionary = ConfigLoader.get_tiimo_config()
	tiimo_bond_threshold = int(tiimo_cfg.get("bond_level_1_threshold", 100))
	tiimo_bond_points = 0
	tiimo_bond_level = 0
	if EventBus != null:
		EventBus.exp_changed.emit(session_exp, 0, "")
		EventBus.tiimo_bond_changed.emit(tiimo_bond_points, tiimo_bond_level, tiimo_bond_threshold)
	set_phase(PHASE_MENU if start_in_menu else PHASE_PREP)


func set_difficulty(diff_key: String) -> void:
	var diff_cfg: Dictionary = ConfigLoader.get_difficulty(diff_key)
	if diff_cfg.is_empty():
		return
	selected_difficulty = diff_key
	total_thieves = maxi(2, ConfigLoader.get_difficulty_wave_roster(selected_difficulty).size())
	if EventBus != null:
		EventBus.difficulty_changed.emit(selected_difficulty)


func set_notebook_open(open: bool) -> void:
	is_notebook_open = open


func set_phase(new_phase: String) -> void:
	if phase == new_phase and not finish_reason_key.is_empty():
		return
	phase = new_phase
	EventBus.phase_changed.emit(phase)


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


func register_thief_routed(thief_name: String) -> void:
	if phase != PHASE_SIEGE:
		return
	add_exp("thief_routed")
	routed_thieves += 1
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
	if not had_any_capture:
		add_exp("perfect_act_no_capture")
	_compute_final_rank()
	finish_act(true, "HUD_REASON_ALL_ROUTED")


func _compute_final_rank() -> void:
	var cleanup_cfg: Dictionary = ConfigLoader.get_express_cleanup_config()
	var ratio: float = float(cleanup_cleaned_mess) / float(maxi(1, cleanup_total_mess))
	var s_thr: float = float(cleanup_cfg.get("rank_s_cleanup_ratio", 0.85))
	var a_thr: float = float(cleanup_cfg.get("rank_a_cleanup_ratio", 0.6))
	var b_thr: float = float(cleanup_cfg.get("rank_b_cleanup_ratio", 0.3))

	if ratio >= s_thr and not had_any_capture:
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
	finish_reason_key = reason_key
	if not victory:
		final_rank = "C"
		final_rank_comment_key = "RANK_C_COMMENT"
	set_phase(PHASE_VICTORY if victory else PHASE_DEFEAT)
	EventBus.act_finished.emit(victory, reason_key)


func set_tutorial_state(active: bool, can_start_wave: bool, step_index: int, total_steps: int) -> void:
	tutorial_active = active
	tutorial_can_start_wave = can_start_wave
	tutorial_step_index = step_index
	tutorial_total_steps = total_steps


func add_exp(reward_key: String) -> int:
	if not ConfigLoader.is_valid:
		return 0
	var base_exp: int = ConfigLoader.get_exp_reward(reward_key)
	return add_raw_exp(base_exp, reward_key)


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
	return delta_exp


func add_tiimo_bond(points: int) -> bool:
	if points <= 0:
		return false
	var prev_level: int = tiimo_bond_level
	tiimo_bond_points = mini(tiimo_bond_threshold, tiimo_bond_points + points)
	if tiimo_bond_points >= tiimo_bond_threshold:
		tiimo_bond_level = 1
	add_exp("tiimo_bond_gesture")
	if EventBus != null:
		EventBus.tiimo_bond_changed.emit(tiimo_bond_points, tiimo_bond_level, tiimo_bond_threshold)
	return tiimo_bond_level > prev_level
