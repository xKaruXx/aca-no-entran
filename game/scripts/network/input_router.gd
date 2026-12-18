extends Node
## Autoload que enruta entradas de teclado, mouse y gamepads para 1P y 2P Local.

const MODE_1P: String = "1p"
const MODE_2P_LOCAL: String = "2p_local"
const PARTNER_FOLLOW: String = "follow"
const PARTNER_STAY: String = "stay"
const CHAR_MAXIMO: String = "maximo"
const CHAR_CONSTANTINO: String = "constantino"
const PLAYABLE_IDS: Array[String] = [CHAR_MAXIMO, CHAR_CONSTANTINO]
const TRACKED_JOY_BUTTONS: Array[int] = [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER]
const P2_KEYS := ["p2_move_up", "p2_move_down", "p2_move_left", "p2_move_right", "p2_sneak",
	"p2_interact", "p2_tool_use", "p2_cycle_trap", "p2_ability_1", "p2_ability_2", "p2_peek", "p2_jump", "p2_toggle_notebook", "p2_request"]
signal hints_changed
# El test sustituye sólo el inventario de dispositivos. Los eventos los procesa Godot.
var _pad_source: Callable = Input.get_connected_joypads
var _pad_hints: Dictionary = {}
var _hint_player := CHAR_MAXIMO
var _stick_active: Dictionary = {}

var coop_mode: String = MODE_1P
var partner_mode: String = PARTNER_FOLLOW
var is_tactical_slowmo: bool = false
var tactical_slowmo_scale: float = 0.15
var active_character_id: String = CHAR_MAXIMO
# Se presta el puesto del jugador. El cuaderno, los puntos y el escape siguen
# perteneciendo al gemelo, incluso si su compañero está en otra planta.
var tiimo_owner := ""
signal tiimo_control_changed(owner: String)
var joypad_deadzone: float = 0.22
var joypad_trigger_threshold: float = 0.55
var sneak_is_toggle: bool = false
var is_ready: bool = false

var _prev_joy_trigger_pressed: Dictionary = {}
var _joy_trigger_just_pressed: Dictionary = {}
var _prev_joy_button_pressed: Dictionary = {}
var _joy_button_just_pressed: Dictionary = {}
var _mouse_wheel_cycle_pending: bool = false
var _tiimo_shortcut_frame := -1
var _notebook_frame := -1
# Sólo se reserva el cuaderno en una partida local en curso. El menú y 1P
# conservan acceso libre a las tres fichas.
var notebook_owner := ""
var notebook_device := -1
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
	# Algunas configuraciones de Godot sólo incluyen teclas para confirmar.
	var accept := InputEventJoypadButton.new()
	accept.device = -1
	accept.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept",accept):
		InputMap.action_add_event("ui_accept",accept)
	Input.joy_connection_changed.connect(_on_pad_changed)
	tactical_slowmo_scale = float(controls_cfg.get("tactical_slowmo_scale", 0.15))
	if EventBus != null:
		EventBus.twin_captured.connect(_on_twin_captured)
		EventBus.twin_carry_started.connect(_on_twin_carry_started)
		EventBus.restart_act_requested.connect(_on_reset_slowmo_requested)
		EventBus.act_finished.connect(_on_act_finished)
		EventBus.return_to_menu_requested.connect(release_tiimo)
	is_ready = true


func _on_pad_changed(device: int, connected: bool) -> void:
	if not connected:
		release_tiimo()
	_pad_hints.clear()
	if not connected and device == notebook_device:
		# Si se desconecta el mando, el teclado puede terminar la misma pausa.
		notebook_device = -1
		_pad_hints[notebook_owner] = false
	_stick_active.clear()
	_prev_joy_button_pressed.clear()
	_prev_joy_trigger_pressed.clear()
	hints_changed.emit()


func pad_for(char_id: String) -> int:
	if char_id == "tiimo":
		char_id = tiimo_owner
	var pads: Array[int] = _pad_source.call()
	if pads.is_empty():
		return -1
	if coop_mode == MODE_1P:
		return pads[0]
	if char_id == CHAR_MAXIMO:
		return pads[0] if pads.size() >= 2 else -1
	return pads[1] if pads.size() >= 2 else pads[0]


func hint_player() -> String:
	return active_character_id if coop_mode == MODE_1P else _hint_player


func uses_pad(char_id: String) -> bool:
	if char_id == "tiimo":
		char_id = tiimo_owner
	var slot := CHAR_MAXIMO if coop_mode == MODE_1P else char_id
	return pad_for(char_id) >= 0 and _pad_hints.get(slot, true)


func key_hint(char_id: String, p1: String, p2: String, pad: String) -> String:
	if char_id == "tiimo":
		char_id = tiimo_owner
	if uses_pad(char_id):
		return pad
	return p2 if coop_mode == MODE_2P_LOCAL and char_id == CHAR_CONSTANTINO else p1


func shared_hint(p1: String, p2: String, pad: String) -> String:
	var first := key_hint(CHAR_MAXIMO, p1, p2, pad)
	if coop_mode == MODE_1P:
		return first
	var second := key_hint(CHAR_CONSTANTINO, p1, p2, pad)
	return first if first == second else first + " / " + second


func is_peeking(char_id: String) -> bool:
	if not is_character_controlled(char_id):
		return false
	var pad := pad_for(char_id)
	if pad >= 0 and Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) >= joypad_trigger_threshold:
		return true
	var p2 := coop_mode == MODE_2P_LOCAL and char_id == CHAR_CONSTANTINO
	return Input.is_action_pressed("p2_peek" if p2 else "peek")


func _local_play() -> bool:
	return coop_mode == MODE_2P_LOCAL and GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE, GameState.PHASE_CLEANUP]


func blocks_notebook_input(event: InputEvent) -> bool:
	if not GameState.is_notebook_open or notebook_owner.is_empty():
		return false
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return event.device != notebook_device
	if event is InputEventKey or event is InputEventMouse:
		return notebook_device >= 0
	return false


func can_edit_notebook(cid: String) -> bool:
	return notebook_owner.is_empty() or cid == notebook_owner or cid == "tiimo"


func _toggle_notebook(player: String, device := -1) -> void:
	if _notebook_frame == Engine.get_physics_frames():
		return
	if GameState.is_notebook_open:
		if not notebook_owner.is_empty() and (player != notebook_owner or device != notebook_device):
			return
	elif _local_play():
		notebook_owner = player
		notebook_device = device
	_notebook_frame = Engine.get_physics_frames()
	EventBus.notebook_toggle_requested.emit()


func release_notebook() -> void:
	# El HUD puede cerrar el cuaderno antes de que el enrutador reciba B.
	# Para bajar del auto hay que soltar ese botón y pulsarlo otra vez.
	for pad: int in _pad_source.call():
		if Input.is_joy_button_pressed(pad,JOY_BUTTON_B):
			_prev_joy_button_pressed["%d:%d" % [pad,JOY_BUTTON_B]] = true
	notebook_owner = ""
	notebook_device = -1


func _input(event: InputEvent) -> void:
	if not is_ready or GameState.in_prologue:
		return
	if blocks_notebook_input(event):
		get_viewport().set_input_as_handled()
		return
	var player := CHAR_MAXIMO
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if pad:
		if event.device != pad_for(CHAR_MAXIMO):
			if coop_mode == MODE_2P_LOCAL and event.device == pad_for(CHAR_CONSTANTINO):
				player = CHAR_CONSTANTINO
			elif not GameState.is_notebook_open and GameState.phase not in [GameState.PHASE_MENU, GameState.PHASE_DEFEAT, GameState.PHASE_VICTORY]:
				return
		if event is InputEventJoypadMotion:
			var axis := (event as InputEventJoypadMotion).axis
			if axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
				return
			var value := absf((event as InputEventJoypadMotion).axis_value)
			var key := Vector2i(event.device, axis)
			if value < joypad_deadzone:
				_stick_active.erase(key)
			if value <= joypad_deadzone or _stick_active.has(key):
				return
			_stick_active[key] = true
		elif not event.is_pressed():
			return
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		if coop_mode == MODE_2P_LOCAL:
			if event.keycode == KEY_0 or event.physical_keycode == KEY_0:
				player = CHAR_CONSTANTINO
			for action in P2_KEYS:
				if event.is_action(action):
					player = CHAR_CONSTANTINO
					break
	elif not (event is InputEventMouseButton and event.is_pressed()):
		return
	if GameState.is_notebook_open and not notebook_owner.is_empty():
		# El teclado comparte flechas y Enter. Navegar no reasigna la ficha.
		player = notebook_owner
	var moving: bool = event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]
	if event is InputEventKey:
		for direction in ["move_left", "move_right", "move_up", "move_down", "p2_move_left", "p2_move_right", "p2_move_up", "p2_move_down"]:
			if event.is_action(direction):
				moving = true
				break
	if (not moving and _hint_player != player) or _pad_hints.get(player) != pad:
		if not moving:
			_hint_player = player
		_pad_hints[player] = pad
		hints_changed.emit()
	if event is InputEventKey and not GameState.is_notebook_open:
		if event.is_action_pressed("select_tiimo") or (_local_play() and (event.keycode == KEY_0 or event.physical_keycode == KEY_0)):
			toggle_tiimo(player)
			return
	if event is InputEventJoypadButton:
		var button := (event as InputEventJoypadButton).button_index
		if button == JOY_BUTTON_BACK or (button == JOY_BUTTON_START and _local_play()):
			get_viewport().set_input_as_handled()
			_toggle_notebook(player, event.device)
			return
		if not GameState.is_notebook_open and GameState.phase in [GameState.PHASE_DEFEAT, GameState.PHASE_VICTORY]:
			if button == JOY_BUTTON_B:
				EventBus.return_to_menu_requested.emit()
				return
			if button == JOY_BUTTON_Y:
				EventBus.restart_act_requested.emit()
				return
		if GameState.is_notebook_open:
			if button == JOY_BUTTON_B:
				EventBus.notebook_toggle_requested.emit()
				get_viewport().set_input_as_handled()
			return
		if GameState.phase == GameState.PHASE_MENU:
			return
		match button:
			JOY_BUTTON_DPAD_DOWN:
				toggle_tiimo(player)
			JOY_BUTTON_DPAD_UP:
				if is_character_controlled(hint_player()):
					EventBus.tiimo_command_requested.emit(hint_player())
			JOY_BUTTON_DPAD_RIGHT:
				if is_character_controlled(hint_player()) or tiimo_owner == hint_player():
					EventBus.start_wave_requested.emit()


func _physics_process(_delta: float) -> void:
	if not is_ready:
		return
	# Recordar los botones sostenidos durante el cómic evita que el último A
	# se interprete de nuevo al entrar al living.
	_poll_joy_edges()
	if GameState.in_prologue:
		return
	if not GameState.is_notebook_open and not notebook_owner.is_empty():
		release_notebook()
	if Input.is_action_just_pressed("toggle_notebook"):
		_toggle_notebook(CHAR_MAXIMO)
	if _local_play() and Input.is_action_just_pressed("p2_toggle_notebook"):
		_toggle_notebook(CHAR_CONSTANTINO)
	if Input.is_action_just_pressed("toggle_menu") and notebook_device < 0:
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
	# En la lección de llamada también aceptamos I. El evento cambia el paso
	# en este mismo cuadro, antes de que los gemelos consulten la habilidad.
	var shortcut := GameState.tutorial_action == "call" and Input.is_action_just_pressed("p2_ability_1")
	if shortcut:
		_tiimo_shortcut_frame = Engine.get_physics_frames()
	if tiimo_owner.is_empty() and (shortcut or Input.is_action_just_pressed("tiimo_command")):
		var caller := CHAR_CONSTANTINO if shortcut and coop_mode == MODE_2P_LOCAL else active_character_id
		EventBus.tiimo_command_requested.emit(caller)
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


func _poll_joy_edges() -> void:
	var connected: Array[int] = _pad_source.call()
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

	if coop_mode != MODE_1P or GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open:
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
	release_tiimo()
	coop_mode = mode
	_pad_hints.clear()
	_hint_player = CHAR_CONSTANTINO if mode == MODE_2P_LOCAL and _pad_source.call().size() == 1 else CHAR_MAXIMO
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


func toggle_tiimo(player: String) -> void:
	if coop_mode == MODE_1P:
		player = active_character_id
	if not tiimo_owner.is_empty():
		if tiimo_owner == player:
			release_tiimo()
		return
	if GameState.in_prologue or GameState.is_notebook_open or GameState.tiimo_bond_level < 2:
		return
	if GameState.phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE, GameState.PHASE_CLEANUP]:
		return
	var net := _get_network_manager()
	if net and net.has_method("has_remote_p2") and net.has_remote_p2():
		return
	var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
	if not dog or not dog.may_enter(dog.global_position) or dog._fiambre_distract_timer > 0. or dog._grip_left > 0.:
		return
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if player != twin.character_id:
			continue
		if twin.is_being_carried or twin.is_captured or twin.is_busy or twin.is_carrying_chair or twin.is_paralyzed or is_qte_input_reserved(player):
			return
		_set_tiimo_owner(player)
		return


func release_tiimo() -> void:
	if not tiimo_owner.is_empty():
		_set_tiimo_owner("")


func _set_tiimo_owner(player: String) -> void:
	tiimo_owner = player
	_mouse_wheel_cycle_pending = false
	if not player.is_empty():
		EventBus.interact_prompt_changed.emit("",Vector3.ZERO,false)
	tiimo_control_changed.emit(player)
	EventBus.active_character_changed.emit(active_character_id)
	hints_changed.emit()


func set_active_character(char_id: String) -> void:
	if not (char_id in PLAYABLE_IDS):
		push_error("[InputRouter] Personaje invalido: %s" % char_id)
		return
	if coop_mode == MODE_1P:
		release_tiimo()
	if active_character_id == char_id:
		return
	if coop_mode==MODE_1P:
		# El agarre empieza antes de sentarlo. El botón de escape sigue
		# disponible para el cautivo sin quitar el control al hermano libre.
		if GameState.captured_twins.get(char_id,false):
			return
		for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
			if twin.character_id==char_id and (twin.is_being_carried or twin.is_captured):
				return
	active_character_id = char_id
	EventBus.active_character_changed.emit(active_character_id)


func is_character_controlled(char_id: String) -> bool:
	if not is_ready:
		return false
	if GameState != null and GameState.is_ready and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open):
		return false
	if char_id == "tiimo":
		return not tiimo_owner.is_empty()
	if char_id == tiimo_owner:
		return false
	if coop_mode == MODE_2P_LOCAL:
		return char_id in PLAYABLE_IDS
	return char_id == active_character_id


func _get_network_manager() -> Node:
	return get_tree().root.get_node_or_null("NetworkManager")


func get_move_vector(char_id: String) -> Vector2:
	if not is_character_controlled(char_id):
		return Vector2.ZERO

	if char_id == "tiimo":
		char_id = tiimo_owner
	var move_vec: Vector2 = Vector2.ZERO
	var joypads: Array[int] = _pad_source.call()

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

	if char_id == "tiimo":
		char_id = tiimo_owner
	var raw_pressed: bool = false
	var joypads: Array[int] = _pad_source.call()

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


func is_request_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "twin_request", "p2_request", JOY_BUTTON_DPAD_LEFT, false)


func is_jump_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "jump", "p2_jump", JOY_BUTTON_LEFT_STICK, false)


func is_flashlight_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "tool_use", "p2_tool_use", -1, true)


func is_interact_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "interact", "p2_interact", JOY_BUTTON_A, false)


func is_back_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "sneak", "p2_sneak", JOY_BUTTON_B, false)


func is_cycle_trap_just_pressed(char_id: String) -> bool:
	if _mouse_wheel_cycle_pending and is_character_controlled(char_id):
		if (coop_mode == MODE_1P and char_id == active_character_id) or (coop_mode == MODE_2P_LOCAL and char_id == CHAR_MAXIMO):
			_mouse_wheel_cycle_pending = false
			return true
	return _check_routed_just_pressed(char_id, "cycle_trap", "p2_cycle_trap", JOY_BUTTON_X, false)


func is_ability_1_just_pressed(char_id: String) -> bool:
	if _tiimo_shortcut_frame == Engine.get_physics_frames() and (coop_mode == MODE_1P or char_id == CHAR_CONSTANTINO):
		return false
	return _check_routed_just_pressed(char_id, "ability_1", "p2_ability_1", JOY_BUTTON_Y, false)


func is_ability_2_just_pressed(char_id: String) -> bool:
	return _check_routed_just_pressed(char_id, "ability_2", "p2_ability_2", JOY_BUTTON_RIGHT_SHOULDER, false)


func is_escape_qte_just_pressed(char_id: String) -> bool:
	if not is_ready:
		return false
	if GameState != null and GameState.is_ready and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open):
		return false
	var joypads: Array[int] = _pad_source.call()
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

	if char_id == "tiimo":
		char_id = tiimo_owner
	var joypads: Array[int] = _pad_source.call()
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
		"jump":
			return "jump_pressed"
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
	if tiimo_owner == character_id:
		release_tiimo()
	if coop_mode != MODE_1P or active_character_id != character_id:
		return
	var other_id: String = CHAR_CONSTANTINO if character_id == CHAR_MAXIMO else CHAR_MAXIMO
	if not bool(GameState.captured_twins.get(other_id, false)):
		set_active_character(other_id)


func _on_twin_carry_started(character_id: String, _carrier_name: String) -> void:
	if tiimo_owner == character_id:
		release_tiimo()
	if coop_mode != MODE_1P or active_character_id != character_id:
		return
	var other_id: String = CHAR_CONSTANTINO if character_id == CHAR_MAXIMO else CHAR_MAXIMO
	if not bool(GameState.captured_twins.get(other_id, false)):
		set_active_character(other_id)


func _on_reset_slowmo_requested() -> void:
	release_tiimo()
	set_tactical_slowmo(false)


func _on_act_finished(_victory: bool, _reason_key: String) -> void:
	release_tiimo()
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
