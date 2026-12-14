extends RefCounted
## Reproduce la guía con los dispositivos virtuales que el ensayo le pasa a
## InputRouter. El reloj de preparación y el cambio a asedio corren en el juego.
var _tree: SceneTree
var _players: Array[BaseCharacter] = []
var _solo := false
var _start := 0


func run(main: Node) -> bool:
	_tree = main.get_tree()
	_players.assign([main.get_node("Characters/Maximo"),main.get_node("Characters/Constantino")])
	_solo = InputRouter.coop_mode == InputRouter.MODE_1P
	_start = Time.get_ticks_msec()
	for actor in _players:
		if InputRouter.pad_for(actor.character_id)<0:
			print("GUIDE missing pad ",actor.character_id)
			return false
	var director = main.get_node("WaveDirector")
	await _frames(6)
	if not GameState.tutorial_active or GameState.phase!=GameState.PHASE_PREP:
		return false
	# Cada hermano se ocupa de un lado. En 1P, C pide que el otro espere y LB cambia de gemelo.
	var hold := _solo and InputRouter.partner_mode==InputRouter.PARTNER_FOLLOW
	if hold:
		await _wait_here()
	var success := await _route()
	if hold and InputRouter.partner_mode==InputRouter.PARTNER_STAY:
		await _wait_here()
	if not success or GameState.preparation_locked():
		return false
	var left: float = director._prep_remaining
	await _frames(8)
	return director._prep_remaining<left


func _route() -> bool:
	var previous := 0
	while GameState.tutorial_active:
		var step := GameState.tutorial_step_index
		var action := GameState.tutorial_action
		if step!=previous+1:
			print("GUIDE blocked ",step," ",action," ",_players[0].global_position," ",_players[1].global_position)
			return false
		previous = step
		print("GUIDE ",step," ",action," ",(Time.get_ticks_msec()-_start)*.001)
		var p := 0 if action in ["move","container","plan","hide_enter","radio_decoy","backpack","book"] else 1
		if _solo and InputRouter.active_character_id!=_players[p].character_id:
			await _tap(p,JOY_BUTTON_LEFT_SHOULDER)
		match action:
			"move":
				await _walk(p,-5.25,.65)
			"sneak":
				_button(p,JOY_BUTTON_B,true)
				await _walk(p,1.5,.35)
				_button(p,JOY_BUTTON_B,false)
			"light":
				await _trigger(p,JOY_AXIS_TRIGGER_RIGHT)
			"container":
				await _walk(p,-6.07,1.)
				await _walk(p,-6.08,2.92)
				await _tap(p,JOY_BUTTON_A)
			"chair":
				await _walk(p,2.58,-.04)
				await _tap(p,JOY_BUTTON_A)
			"door_barricade":
				await _walk(p,2.45,-2.84)
				await _walk(p,-4.45,-3.18)
				await _walk(p,-4.5,-4.96)
				await _tap(p,JOY_BUTTON_A)
			"peek":
				await _walk(p,-3.6,-2.24)
				await _walk(p,2.47,-2.24)
				await _walk(p,2.47,-4.78)
				await _trigger(p,JOY_AXIS_TRIGGER_LEFT)
				await _walk(p,2.5,-3.05)
			"cycle":
				await _tap(p,JOY_BUTTON_X)
			"trap_placed":
				await _tap(p,JOY_BUTTON_A)
			"plan","lure":
				await _tap(p,JOY_BUTTON_Y)
			"comic":
				await _tap(p,JOY_BUTTON_RIGHT_SHOULDER)
			"hide_enter":
				await _walk(p,-6.12,1.46)
				await _walk(p,-5.31,1.49)
				await _tap(p,JOY_BUTTON_A)
				if not _players[p].is_hidden:
					return false
				await _tap(p,JOY_BUTTON_A)
			"radio_decoy":
				await _walk(p,-5.94,-.54)
				await _tap(p,JOY_BUTTON_A)
			"backpack":
				await _walk(p,-5.85,-3.82)
				await _tap(p,JOY_BUTTON_A)
			"bond":
				await _walk(p,1.57,1.11)
				for i in 3:
					await _tap(p,JOY_BUTTON_A)
					if GameState.tiimo_bond_level>=1:
						break
			"call":
				await _tap(p,JOY_BUTTON_DPAD_UP)
			"book":
				await _tap(p,JOY_BUTTON_BACK)
				if not GameState.is_notebook_open:
					return false
				await _frames(38)
				await _tap(p,JOY_BUTTON_BACK)
			"start_wave":
				# No pulsar la cruceta, la entrada se dispara únicamente al agotarse el reloj.
				return step==19 and not GameState.is_notebook_open
			_:
				return false
		for i in 75:
			if GameState.tutorial_step_index!=step:
				break
			await _tree.physics_frame
	return false


func _frames(n: int) -> void:
	for i in n:
		await _tree.physics_frame


func _wait_here() -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_C
		key.physical_keycode = KEY_C
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await _frames(4)


func _button(p: int, code: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = InputRouter.pad_for(_players[p].character_id)
	event.button_index = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(p: int, code: JoyButton) -> void:
	_button(p,code,true)
	await _frames(5)
	_button(p,code,false)
	await _frames(10)
	var actor := _players[p]
	for i in 300:
		if not (actor.is_busy or actor.is_hyperfocused or (actor.hide_motion and actor.hide_motion.moving)):
			break
		await _tree.physics_frame
	await _frames(10)


func _axis(p: int, code: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = InputRouter.pad_for(_players[p].character_id)
	event.axis = code
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _trigger(p: int, code: JoyAxis) -> void:
	_axis(p,code,1.)
	await _frames(20)
	_axis(p,code,0.)
	await _frames(7)


func _walk(p: int, x: float, z: float) -> void:
	var actor := _players[p]
	var target := Vector3(x,0,z)
	for i in 225:
		var offset := (target-actor.global_position)*Vector3(1,0,1)
		if offset.length()<.14:
			break
		var dir := offset.normalized()*clampf(offset.length()*1.18,.35,1.)
		var camera := _tree.root.get_camera_3d()
		var back := (camera.global_basis.z*Vector3(1,0,1)).normalized()
		_axis(p,JOY_AXIS_LEFT_X,dir.dot(camera.global_basis.x))
		_axis(p,JOY_AXIS_LEFT_Y,dir.dot(back))
		await _frames(2)
	_axis(p,JOY_AXIS_LEFT_X,0.)
	_axis(p,JOY_AXIS_LEFT_Y,0.)
	await _frames(9)
	if actor.global_position.distance_to(target)>.36:
		print("GUIDE walk ",target," actual ",actor.global_position)
