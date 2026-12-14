extends Node
## Autoload de progresión y rachas: Hard Cap de 10 pts por personaje, atributos Nv.0-5 y bloqueo mutuo Tier 3.

const CHAR_IDS: Array[String] = ["maximo", "constantino", "tiimo"]
const BRANCH_KEYS: Array[String] = ["a", "b"]

var max_points_per_character: int = 10
var max_attribute_level: int = 5
var streak_multipliers: Array[float] = [1.0, 1.5, 2.0, 2.5, 3.0]
var streak_window_seconds: float = 8.0
var exp_point_thresholds: Array[int] = []

var streak_count: int = 0
var streak_index: int = 0
var streak_timer: float = 0.0
var is_ready: bool = false

var _attributes_cfg: Dictionary = {}
var _branches_cfg: Dictionary = {}
var _char_data: Dictionary = {}
var _crossed_thresholds: int = 0


func _ready() -> void:
	if not ConfigLoader.is_valid:
		push_error("[ProgressionManager] FAIL FAST: ConfigLoader no es valido.")
		return

	var cfg: Dictionary = ConfigLoader.get_progression_config()
	max_points_per_character = int(cfg.get("max_points_per_character", 10))
	max_attribute_level = int(cfg.get("max_attribute_level", 5))
	streak_window_seconds = float(cfg.get("streak_window_seconds", 8.0))

	streak_multipliers.clear()
	for v: Variant in cfg.get("streak_multipliers", [1.0, 1.5, 2.0, 2.5, 3.0]):
		streak_multipliers.append(float(v))
	if streak_multipliers.is_empty():
		streak_multipliers.append(1.0)

	exp_point_thresholds.clear()
	for t: Variant in cfg.get("exp_point_thresholds", []):
		exp_point_thresholds.append(int(t))

	_attributes_cfg = cfg.get("attributes", {})
	_branches_cfg = cfg.get("branches", {})
	_init_character_states()

	if EventBus != null:
		EventBus.trap_triggered.connect(_on_trap_triggered)
		EventBus.thief_routed.connect(_on_thief_routed)
		EventBus.twin_captured.connect(_on_twin_captured)
		EventBus.restart_act_requested.connect(_on_restart_act_requested)

	is_ready = true
	# GameState entra primero al árbol. El cuaderno necesita los costos,
	# niveles y umbrales definitivos antes de restaurar una campaña.
	GameState.load_campaign()


func _process(delta: float) -> void:
	if not is_ready or streak_index <= 0:
		return
	if GameState == null or GameState.phase != GameState.PHASE_SIEGE or GameState.is_notebook_open:
		return

	streak_timer -= delta
	if streak_timer <= 0.0:
		reset_session_streak()


func _init_character_states() -> void:
	_char_data.clear()
	_crossed_thresholds = 0
	for cid: String in CHAR_IDS:
		var attr_map: Dictionary = {}
		for a: Variant in _attributes_cfg.get(cid, []):
			if a is Dictionary:
				attr_map[str((a as Dictionary).get("id", ""))] = 0
		_char_data[cid] = {
			"earned": 0,
			"jump": false,
			"spent": 0,
			"attributes": attr_map,
			"branches": {"a": 0, "b": 0},
		}


func notebook_data() -> Dictionary:
	var data := {}
	for id in CHAR_IDS:
		var st: Dictionary = _char_data[id]
		data[id] = {"jump":st.jump,"attributes":st.attributes.duplicate(),"branches":st.branches.duplicate()}
	return data


func restore_notebook(data: Dictionary, xp: int, unlocked: int) -> void:
	_init_character_states()
	reset_session_streak()
	for threshold in exp_point_thresholds:
		if xp >= threshold:
			_crossed_thresholds += 1
	# El saldo se deduce de la EXP y los hitos. Recalcular los gastos evita
	# volver a entregar puntos o cargar dos especialidades incompatibles.
	var earned := mini(max_points_per_character,_crossed_thresholds+clampi(unlocked-2,0,4))
	for id in CHAR_IDS:
		var state: Dictionary = _char_data[id]
		state.earned = earned
		var saved = data.get(id,{})
		if not saved is Dictionary:
			continue
		var jump = saved.get("jump",false)
		if id != "tiimo" and jump is bool and jump and earned > 0:
			state.jump = true
			state.spent += 1
		var attributes = saved.get("attributes",{})
		if attributes is Dictionary:
			for attr in state.attributes:
				var amount = attributes.get(attr,0)
				if amount is int:
					var level := clampi(amount,0,mini(earned-state.spent,max_attribute_level))
					state.attributes[attr] = level
					state.spent += level
		var branches = saved.get("branches",{})
		if branches is Dictionary:
			for branch in BRANCH_KEYS:
				var level = branches.get(branch,0)
				if not level is int:
					continue
				for tier in range(1,mini(level,3)+1):
					if not can_unlock_branch_tier(id,branch,tier):
						break
					state.branches[branch] = tier
					state.spent += _get_tier_cost(id,branch,tier)
	EventBus.progression_changed.emit("all")


func get_current_multiplier() -> float:
	if streak_multipliers.is_empty():
		return 1.0
	return streak_multipliers[clampi(streak_index, 0, streak_multipliers.size() - 1)]


func register_streak_action() -> void:
	if GameState == null or GameState.phase != GameState.PHASE_SIEGE:
		return
	streak_count += 1
	if streak_count == 1:
		streak_index = 0
	else:
		streak_index = mini(streak_index + 1, streak_multipliers.size() - 1)
	streak_timer = streak_window_seconds
	var mult: float = get_current_multiplier()
	if GameState != null:
		GameState.max_streak_mult = maxf(GameState.max_streak_mult, mult)
	if EventBus != null:
		EventBus.streak_changed.emit(streak_count, mult, streak_timer)


func reset_session_streak() -> void:
	streak_count = 0
	streak_index = 0
	streak_timer = 0.0
	if EventBus != null:
		EventBus.streak_changed.emit(0, get_current_multiplier(), 0.0)


func on_exp_changed(total_exp: int) -> void:
	var new_crossed: int = 0
	for thr: int in exp_point_thresholds:
		if total_exp >= thr:
			new_crossed += 1
	if new_crossed <= _crossed_thresholds:
		return
	var gained: int = new_crossed - _crossed_thresholds
	_crossed_thresholds = new_crossed
	for cid: String in CHAR_IDS:
		var st: Dictionary = _char_data[cid]
		st["earned"] = mini(max_points_per_character, int(st["earned"]) + gained)
	if EventBus != null:
		EventBus.progression_changed.emit("all")


func grant_milestone_point(char_id: String, amount: int = 1) -> void:
	if not _char_data.has(char_id) or amount <= 0:
		return
	var st: Dictionary = _char_data[char_id]
	var prev: int = int(st["earned"])
	var next_val: int = mini(max_points_per_character, prev + amount)
	if next_val == prev:
		return
	st["earned"] = next_val
	if EventBus != null:
		EventBus.progression_changed.emit(char_id)


func get_earned_points(char_id: String) -> int:
	if not _char_data.has(char_id):
		return 0
	return int(_char_data[char_id]["earned"])


func get_spent_points(char_id: String) -> int:
	if not _char_data.has(char_id):
		return 0
	return int(_char_data[char_id]["spent"])


func get_available_points(char_id: String) -> int:
	return maxi(0, get_earned_points(char_id) - get_spent_points(char_id))


func knows_jump(char_id: String) -> bool:
	return _char_data.has(char_id) and _char_data[char_id].jump


func learn_jump(char_id: String) -> bool:
	if char_id not in ["maximo", "constantino"] or knows_jump(char_id) or get_available_points(char_id)<1:
		return false
	var state: Dictionary = _char_data[char_id]
	state.spent += 1
	state.jump = true
	GameState.save_campaign()
	EventBus.progression_changed.emit(char_id)
	return true


func get_attribute_defs(char_id: String) -> Array:
	return _attributes_cfg.get(char_id, [])


func get_attribute_level(char_id: String, attr_id: String) -> int:
	if not _char_data.has(char_id):
		return 0
	var attrs: Dictionary = _char_data[char_id]["attributes"]
	return int(attrs.get(attr_id, 0))


func get_attribute_bonus(char_id: String, attr_id: String) -> float:
	var lvl: int = get_attribute_level(char_id, attr_id)
	if lvl <= 0:
		return 0.0
	for raw_def: Variant in get_attribute_defs(char_id):
		if raw_def is Dictionary and str((raw_def as Dictionary).get("id", "")) == attr_id:
			return float((raw_def as Dictionary).get("bonus_per_level", 0.0)) * float(lvl)
	return 0.0


func can_upgrade_attribute(char_id: String, attr_id: String) -> bool:
	if not _char_data.has(char_id) or not _char_data[char_id].attributes.has(attr_id):
		return false
	if get_available_points(char_id) < 1:
		return false
	if get_spent_points(char_id) + 1 > max_points_per_character:
		return false
	return get_attribute_level(char_id, attr_id) < max_attribute_level


func upgrade_attribute(char_id: String, attr_id: String) -> bool:
	if not can_upgrade_attribute(char_id, attr_id):
		return false
	var st: Dictionary = _char_data[char_id]
	var attrs: Dictionary = st["attributes"]
	attrs[attr_id] = int(attrs.get(attr_id, 0)) + 1
	st["spent"] = int(st["spent"]) + 1
	GameState.save_campaign()
	if EventBus != null:
		EventBus.progression_changed.emit(char_id)
	return true


func get_branch_def(char_id: String, branch_key: String) -> Dictionary:
	var char_branches: Dictionary = _branches_cfg.get(char_id, {})
	return char_branches.get(branch_key, {})


func get_branch_tier(char_id: String, branch_key: String) -> int:
	if not _char_data.has(char_id):
		return 0
	var branches: Dictionary = _char_data[char_id]["branches"]
	return int(branches.get(branch_key, 0))


func is_branch_tier3_locked(char_id: String, branch_key: String) -> bool:
	var other_key: String = "b" if branch_key == "a" else "a"
	return get_branch_tier(char_id, other_key) >= 3


func has_skill(char_id: String, branch_key: String, min_tier: int) -> bool:
	return get_branch_tier(char_id, branch_key) >= min_tier


func can_unlock_branch_tier(char_id: String, branch_key: String, tier: int) -> bool:
	if not _char_data.has(char_id) or not (branch_key in BRANCH_KEYS) or tier<1 or tier>3:
		return false
	var cur_tier: int = get_branch_tier(char_id, branch_key)
	if cur_tier != tier - 1:
		return false
	if tier >= 3 and is_branch_tier3_locked(char_id, branch_key):
		return false
	var cost: int = _get_tier_cost(char_id, branch_key, tier)
	if cost <= 0:
		return false
	if get_available_points(char_id) < cost:
		return false
	if get_spent_points(char_id) + cost > max_points_per_character:
		return false
	return true


func unlock_branch_tier(char_id: String, branch_key: String, tier: int) -> bool:
	if not can_unlock_branch_tier(char_id, branch_key, tier):
		return false
	var cost: int = _get_tier_cost(char_id, branch_key, tier)
	var st: Dictionary = _char_data[char_id]
	var branches: Dictionary = st["branches"]
	branches[branch_key] = tier
	st["spent"] = int(st["spent"]) + cost
	GameState.save_campaign()
	if EventBus != null:
		EventBus.progression_changed.emit(char_id)
	return true


func _get_tier_cost(char_id: String, branch_key: String, tier: int) -> int:
	var bdef: Dictionary = get_branch_def(char_id, branch_key)
	for raw_t: Variant in bdef.get("tiers", []):
		if raw_t is Dictionary and int((raw_t as Dictionary).get("tier", 0)) == tier:
			return int((raw_t as Dictionary).get("cost", tier))
	return tier


func _on_trap_triggered(_trap_id: String, _moral_damage: float, _onom_key: String, _world_pos: Vector3) -> void:
	register_streak_action()


func _on_thief_routed(_thief_name: String) -> void:
	register_streak_action()


func _on_twin_captured(_character_id: String, _rescue_seconds: float) -> void:
	reset_session_streak()


func _on_restart_act_requested() -> void:
	reset_session_streak()
