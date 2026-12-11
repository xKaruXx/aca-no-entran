extends Node
## Autoload que enruta entradas de teclado, mouse y gamepads para 1P y 2P Local.

const MODE_1P: String = "1p"
const MODE_2P_LOCAL: String = "2p_local"
const PARTNER_FOLLOW: String = "follow"
const PARTNER_STAY: String = "stay"
const CHAR_MAXIMO: String = "maximo"
const CHAR_CONSTANTINO: String = "constantino"
const PLAYABLE_IDS: Array[String] = [CHAR_MAXIMO, CHAR_CONSTANTINO]
const TRACKED_JOY_BUTTONS: Array[int] = [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y]

var coop_mode: String = MODE_1P
var partner_mode: String = PARTNER_FOLLOW
var is_tactical_slowmo: bool = false
var tactical_slowmo_scale: float = 0.15
var active_character_id: String = CHAR_MAXIMO
var joypad_deadzone: float = 0.22
var joypad_trigger_threshold: float = 0.55
var sneak_is_toggle: bool = false
var is_ready: bool = false

var _prev_joy_trigger_pressed: Dictionary = {}
var _joy_trigger_just_pressed: Dictionary = {}
var _prev_joy_button_pressed: Dictionary = {}
var _joy_button_just_pressed: Dictionary = {}
var _mouse_wheel_cycle_pending: bool = false
var _sneak_toggle_states: Dictionary = {
	CHAR_MAXIMO: false,
	CHAR_CONSTANTINO: false,
}
var _prev_sneak_raw: Dictionary = {
	CHAR_MAXIMO: false,
	CHAR_CONSTANTINO: false,
}


func _ready() -> void:
	process_physics_priority = -10
	if not ConfigLoader.is_valid:
		push_error("[InputRouter] FAIL FAST: ConfigLoader no es valido.")
		return

	var controls_cfg: Dictionary = ConfigLoader.get_controls_config()
	if controls_cfg.is_empty():
		return

	var configured_mode: String = str(controls_cfg.get("default_coop_mode", MODE_1P)).to_lower()
	if configured_mode in [MODE_1P, MODE_2P_LOCAL]:
		coop_mode = configured_mode
	else:
		push_error("[InputRouter] Modo coop invalido en config: %s" % configured_mode)
		return

	joypad_deadzone = float(controls_cfg.get("joypad_deadzone", 0.22))
	joypad_trigger_threshold = float(controls_cfg.get("joypad_trigger_threshold", 0.55))
	sneak_is_toggle = bool(controls_cfg.get("sneak_is_toggle", false))
	tactical_slowmo_scale = float(controls_cfg.get("tactical_slowmo_scale", 0.15))
	if EventBus != null:
		EventBus.twin_captured.connect(_on_twin_captured)
		EventBus.twin_carry_started.connect(_on_twin_carry_started)
		EventBus.restart_act_requested.connect(_on_reset_slowmo_requested)
		EventBus.act_finished.connect(_on_act_finished)
	is_ready = true


func _physics_process(_delta: float) -> void:
	if not is_ready:
		return

	if Input.is_action_just_pressed("toggle_notebook"):
		EventBus.notebook_toggle_requested.emit()
	if Input.is_action_just_pressed("toggle_menu"):
		EventBus.menu_toggle_requested.emit()

	if GameState != null and GameState.is_ready and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open):
		return

	if Input.is_action_just_pressed("start_wave_now"):
		EventBus.start_wave_requested.emit()
	if Input.is_action_just_pressed("restart_act"):
		EventBus.restart_act_requested.emit()
	if Input.is_action_just_pressed("toggle_coop_mode"):
		var next_mode: String = MODE_2P_LOCAL if coop_mode == MODE_1P else MODE_1P
		set_coop_mode(next_mode)
	if Input.is_action_just_pressed("tiimo_command"):
		EventBus.tiimo_command_requested.emit(active_character_id)
	if coop_mode == MODE_1P:
		if Input.is_action_just_pressed("ping_quick"):
			var next_partner: String = PARTNER_STAY if partner_mode == PARTNER_FOLLOW else PARTNER_FOLLOW
			set_partner_mode(next_partner)
		if Input.is_action_just_pressed("tactical_pause"):
			set_tactical_slowmo(not is_tactical_slowmo)
		if Input.is_action_just_pressed("switch_next"):
			var next_char: String = CHAR_CONSTANTINO if active_character_id == CHAR_MAXIMO else CHAR_MAXIMO
			set_active_character(next_char)
		elif Input.is_action_just_pressed("select_maximo"):
			set_active_character(CHAR_MAXIMO)
		elif Input.is_action_just_pressed("select_constantino"):
			set_active_character(CHAR_CONSTANTINO)

	var connected: Array[int] = Input.get_connected_joypads()
	for device_id: int in connected:
		var trigger_val: float = Input.get_joy_axis(device_id, JOY_AXIS_TRIGGER_RIGHT)
		var is_pressed: bool = trigger_val >= joypad_trigger_threshold
		var was_pressed: bool = bool(_prev_joy_trigger_pressed.get(device_id, false))
		_joy_trigger_just_pressed[device_id] = is_pressed and not was_pressed
		_prev_joy_trigger_pressed[device_id] = is_pressed

		for btn_idx: int in TRACKED_JOY_BUTTONS:
			var edge_key: String = "%d:%d" % [device_id, btn_idx]
			var btn_down: bool = Input.is_joy_button_pressed(device_id, btn_idx)
			var btn_prev: bool = bool(_prev_joy_button_pressed.get(edge_key, false))
			_joy_button_just_pressed[edge_key] = btn_down and not btn_prev
			_prev_joy_button_pressed[edge_key] = btn_down


func _unhandled_input(event: InputEvent) -> void:
	if not is_ready:
		return

	if event is InputEventMouseButton:
		var mb_event: InputEventMouseButton = event as InputEventMouseButton
		if mb_event.pressed and (mb_event.button_index == MOUSE_BUTTON_WHEEL_UP or mb_event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_mouse_wheel_cycle_pending = true
			get_viewport().set_input_as_handled()
			return

	if coop_mode != MODE_1P:
		return

	if event is InputEventJoypadButton:
		var joy_event: InputEventJoypadButton = event as InputEventJoypadButton
		if joy_event.pressed and not joy_event.is_echo() and joy_event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			var prev_char: String = CHAR_CONSTANTINO if active_character_id == CHAR_MAXIMO else CHAR_MAXIMO
			set_active_character(prev_char)
			get_viewport().set_input_as_handled()


func set_coop_mode(mode: String) -> void:
	if not (mode in [MODE_1P, MODE_2P_LOCAL]):
		push_error("[InputRouter] Modo coop invalido: %s" % mode)
		return
	if coop_mode == mode:
		return
	coop_mode = mode
	if coop_mode != MODE_1P:
		set_tactical_slowmo(false)
	EventBus.coop_mode_changed.emit(coop_mode)


func set_partner_mode(mode: String) -> void:
	if not (mode in [PARTNER_FOLLOW, PARTNER_STAY]):
		return
	if partner_mode == mode:
		return
	partner_mode = mode
	EventBus.partner_mode_changed.emit(partner_mode)


func set_tactical_slowmo(active: bool) -> void:
	if is_tactical_slowmo == active and is_equal_approx(Engine.time_scale, tactical_slowmo_scale if active else 1.0):
		return
	is_tactical_slowmo = active
	Engine.time_scale = tactical_slowmo_scale if is_tactical_slowmo else 1.0
	EventBus.tactical_slowmo_changed.emit(is_tactical_slowmo)


func set_active_character(char_id: String) -> void:
	if not (char_id in PLAYABLE_IDS):
		push_error("[InputRouter] Personaje invalido: %s" % char_id)
		return
	if active_character_id == char_id:
		return
	active_character_id = char_id
	EventBus.active_character_changed.emit(active_character_id)


func is_character_controlled(char_id: String) -> bool:
	if not is_ready:
		return false
	if GameState != null and GameState.is_ready and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open):
		return false
	if coop_mode == MODE_2P_LOCAL:
		return char_id in PLAYABLE_IDS
	return char_id == active_character_id


func _get_network_manager() -> Node:
	return get_tree().root.get_node_or_null("NetworkManager")


func get_move_vector(char_id: String) -> Vector2:
	if not is_character_controlled(char_id):
		return Vector2.ZERO

	var move_vec: Vector2 = Vector2.ZERO
	var joypads: Array[int] = Input.get_connected_joypads()

	if coop_mode == MODE_1P:
		move_vec += Input.get_vector("move_left", "move_right", "move_up", "move_down")
		move_vec += Input.get_vector("p2_move_left", "p2_move_right", "p2_move_up", "p2_move_down")
		if not joypads.is_empty():
			move_vec += _get_joy_left_stick(joypads[0])
	else:
		if char_id == CHAR_MAXIMO:
			move_vec += Input.get_vector("move_left", "move_right", "move_up", "move_down")
			if joypads.size() >= 2:
				move_vec += _get_joy_left_stick(joypads[0])
		elif char_id == CHAR_CONSTANTINO:
			move_vec += Input.get_vector("p2_move_left", "p2_move_right", "p2_move_up", "p2_move_down")
			var net: Node = _get_network_manager()
			if net != null and net.has_method("has_remote_p2") and bool(net.call("has_remote_p2")):
				var r_in: Dictionary = net.call("get_remote_p2_input")
				move_vec += Vector2(float(r_in.get("move_x", 0.0)), float(r_in.get("move_y", 0.0)))
			if joypads.size() == 1:
				move_vec += _get_joy_left_stick(joypads[0])
			elif joypads.size() >= 2:
				move_vec += _get_joy_left_stick(joypads[1])

	if move_vec.length_squared() > 1.0:
		move_vec = move_vec.normalized()
	return move_vec


func is_sneaking_input(char_id: String) -> bool:
	if not is_character_controlled(char_id):
		return false

	var raw_pressed: bool = false
	var joypads: Array[int] = Input.get_connected_joypads()

	if coop_mode == MODE_1P:
		raw_pressed = Input.is_action_pressed("sneak") or Input.is_action_pressed("p2_sneak")
		if not joypads.is_empty():
			raw_pressed = raw_pressed or Input.is_joy_button_pressed(joypads[0], JOY_BUTTON_B)
	else:
		if char_id == CHAR_MAXIMO:
			raw_pressed = Input.is_action_pressed("sneak")
			if joypads.size() >= 2:
				raw_pressed = raw_pressed or Input.is_joy_button_pressed(joypads[0], JOY_BUTTON_B)
		elif char_id == CHAR_CONSTANTINO:
			raw_pressed = Input.is_action_pressed("p2_sneak")
			var net: Node = _get_network_manager()
			if net != null and net.has_method("has_remote_p2") and bool(net.call("has_remote_p2")):
				var r_in: Dictionary = net.call("get_remote_p2_input")
				raw_pressed = raw_pressed or bool(r_in.get("sneak", false))
			if joypads.size() == 1:
				raw_pressed = raw_pressed or Input.is_joy_button_pressed(joypads[0], JOY_BUTTON_B)
			elif joypads.size() >= 2:
				raw_pressed = raw_pressed or Input.is_joy_button_pressed(joypads[1], JOY_BUTTON_B)

	if not sneak_is_toggle:
		return raw_pressed

	var was_raw: bool = bool(_prev_sneak_raw.get(char_id, false))
	_prev_sneak_raw[char_id] = raw_pressed
	if raw_pressed and not was_raw:
		_sneak_toggle_states[char_id] = not bool(_sneak_toggle_states.get(char_id, false))
	return bool(_sneak_toggle_states.get(char_id, false))


func is_flashlight_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "tool_use", "p2_tool_use", -1, true)


func is_interact_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "interact", "p2_interact", JOY_BUTTON_A, false)


func is_cycle_trap_just_pressed(char_id: String) -> bool:
	if _mouse_wheel_cycle_pending:
		if (coop_mode == MODE_1P and char_id == active_character_id) or (coop_mode == MODE_2P_LOCAL and char_id == CHAR_MAXIMO):
			_mouse_wheel_cycle_pending = false
			return true
	return _check_routed_just_pressed(char_id, "cycle_trap", "p2_cycle_trap", JOY_BUTTON_X, false)


func is_ability_1_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "ability_1", "p2_ability_1", JOY_BUTTON_Y, false)


func is_ability_2_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "ability_2", "p2_ability_2", -1, false)


func is_escape_qte_just_pressed(char_id: String) -> bool:
	if not is_ready:
		return false
	if GameState != null and GameState.is_ready and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open):
		return false
	var joypads: Array[int] = Input.get_connected_joypads()
	if coop_mode == MODE_1P:
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("p2_interact"):
			return true
		if not joypads.is_empty():
			return _is_joy_edge_pressed(joypads[0], JOY_BUTTON_A, false) or _is_joy_edge_pressed(joypads[0], JOY_BUTTON_X, false)
		return false
	if char_id == CHAR_MAXIMO:
		if Input.is_action_just_pressed("interact"):
			return true
		if joypads.size() >= 2:
			return _is_joy_edge_pressed(joypads[0], JOY_BUTTON_A, false)
	elif char_id == CHAR_CONSTANTINO:
		if Input.is_action_just_pressed("p2_interact"):
			return true
		var net: Node = _get_network_manager()
		if net != null and net.has_method("has_remote_p2") and bool(net.call("has_remote_p2")):
			if bool(net.call("consume_remote_p2_edge", "interact_pressed")):
				return true
		if joypads.size() == 1:
			return _is_joy_edge_pressed(joypads[0], JOY_BUTTON_A, false)
		if joypads.size() >= 2:
			return _is_joy_edge_pressed(joypads[1], JOY_BUTTON_A, false)
	return false


## En 1P la misma tecla/botón que interactúa también resuelve el QTE de escape del hermano
## (ver is_escape_qte_just_pressed). Mientras haya un QTE en curso, esas teclas quedan
## reservadas para el QTE y el personaje activo no debe interactuar ni ciclar trampa con ellas.
func is_qte_input_reserved(char_id: String) -> bool:
	if not is_ready or coop_mode != MODE_1P:
		return false
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if str(node.get("character_id")) == char_id:
			continue
		if bool(node.get("is_in_escape_qte")):
			return true
	return false


func _check_routed_just_pressed(char_id: String, p1_action: String, p2_action: String, joy_btn: int, use_rt_trigger: bool) -> bool:
	if not is_character_controlled(char_id):
		return false

	var joypads: Array[int] = Input.get_connected_joypads()
	if coop_mode == MODE_1P:
		if Input.is_action_just_pressed(p1_action) or Input.is_action_just_pressed(p2_action):
			return true
		if not joypads.is_empty():
			return _is_joy_edge_pressed(joypads[0], joy_btn, use_rt_trigger)
		return false

	if char_id == CHAR_MAXIMO:
		if Input.is_action_just_pressed(p1_action):
			return true
		if joypads.size() >= 2:
			return _is_joy_edge_pressed(joypads[0], joy_btn, use_rt_trigger)
	elif char_id == CHAR_CONSTANTINO:
		if Input.is_action_just_pressed(p2_action):
			return true
		var net: Node = _get_network_manager()
		if net != null and net.has_method("has_remote_p2") and bool(net.call("has_remote_p2")):
			var edge_key: String = _remote_edge_key_for_action(p1_action)
			if not edge_key.is_empty() and bool(net.call("consume_remote_p2_edge", edge_key)):
				return true
		if joypads.size() == 1:
			return _is_joy_edge_pressed(joypads[0], joy_btn, use_rt_trigger)
		if joypads.size() >= 2:
			return _is_joy_edge_pressed(joypads[1], joy_btn, use_rt_trigger)
	return false


func _remote_edge_key_for_action(p1_action: String) -> String:
	match p1_action:
		"tool_use":
			return "flashlight_pressed"
		"interact":
			return "interact_pressed"
		"cycle_trap":
			return "cycle_trap_pressed"
		"ability_1":
			return "ability_1_pressed"
		"ability_2":
			return "ability_2_pressed"
	return ""


func _is_joy_edge_pressed(device_id: int, joy_btn: int, use_rt_trigger: bool) -> bool:
	if use_rt_trigger:
		return bool(_joy_trigger_just_pressed.get(device_id, false))
	if joy_btn < 0:
		return false
	return bool(_joy_button_just_pressed.get("%d:%d" % [device_id, joy_btn], false))


func _on_twin_captured(character_id: String, _rescue_seconds: float) -> void:
	if coop_mode != MODE_1P or active_character_id != character_id:
		return
	var other_id: String = CHAR_CONSTANTINO if character_id == CHAR_MAXIMO else CHAR_MAXIMO
	if not bool(GameState.captured_twins.get(other_id, false)):
		set_active_character(other_id)


func _on_twin_carry_started(character_id: String, _carrier_name: String) -> void:
	if coop_mode != MODE_1P or active_character_id != character_id:
		return
	var other_id: String = CHAR_CONSTANTINO if character_id == CHAR_MAXIMO else CHAR_MAXIMO
	if not bool(GameState.captured_twins.get(other_id, false)):
		set_active_character(other_id)


func _on_reset_slowmo_requested() -> void:
	set_tactical_slowmo(false)


func _on_act_finished(_victory: bool, _reason_key: String) -> void:
	set_tactical_slowmo(false)


func _get_joy_left_stick(device_id: int) -> Vector2:
	var raw: Vector2 = Vector2(
		Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(device_id, JOY_AXIS_LEFT_Y)
	)
	var len_val: float = raw.length()
	if len_val < joypad_deadzone:
		return Vector2.ZERO
	var scaled: float = clampf((len_val - joypad_deadzone) / (1.0 - joypad_deadzone), 0.0, 1.0)
	return raw.normalized() * scaled
