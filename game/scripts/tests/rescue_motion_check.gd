extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/rescue_motion_check.tscn
const PATIO := Vector3(2, 0, 20)
var checks := 0
var errors := 0
var rescued: Array[String] = []


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ", label)


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode("2p_local")
	InputRouter.joypad_deadzone = 2.
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.get_node("WaveDirector").set_process(false)
	GameState.act = 3
	GameState.unlocked_act = 3
	EventBus.start_game_requested.emit()
	await frames(10)
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	GameState.set_phase(GameState.PHASE_SIEGE)
	EventBus.twin_rescued.connect(func(_twin: String, who: String): rescued.append(who))
	var dog := main.get_node("Tiimo") as TiimoDog
	dog.set_physics_process(false)
	dog.global_position = PATIO + Vector3.LEFT * 3.
	c.set_captured(PATIO, 48.)
	await _interrupt(m, c)
	for bound: BaseCharacter in [c, m]:
		var helper := m if bound == c else c
		for axis: Vector3 in [Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
			if not bound.is_captured:
				bound.set_captured(PATIO, 32.)
			helper._branch_b = 3 if helper == c and axis == Vector3.FORWARD else 0
			await _approach(helper, bound, axis)
	check(rescued.size() == 8, "una liberación por rescate")
	main.queue_free()
	await frames(8)
	print("CHECKS ", checks, " ERRORS ", errors)
	get_tree().quit(1 if errors else 0)


func _interrupt(helper: BaseCharacter, bound: BaseCharacter) -> void:
	var seat := bound._seat
	helper.global_position = bound.global_position + Vector3.BACK * 1.9
	check(not helper._find_captured_sibling_in_range(), "fuera de alcance")
	helper.global_position = bound.global_position + Vector3(.5, .7, 0)
	check(not helper._find_captured_sibling_in_range(), "en altura")
	helper.global_position = bound.global_position + Vector3.BACK * 1.5
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.8, .06)
	block.shape = box
	wall.add_child(block)
	add_child(wall)
	wall.global_position = bound.global_position + Vector3(0, .9, .7)
	await frames(4)
	check(not helper._find_captured_sibling_in_range(), "el muro tapa la silla")
	wall.global_position += Vector3.RIGHT * 4.
	await frames(3)
	helper._handle_interact_action()
	await frames(64)
	check(helper._rescue_target == bound and not seat._loops[2].visible, "comienza a soltar")
	check(seat._rim.visible and seat._rim.light_cull_mask == 1 << (BaseCharacter.DUO_LAYER - 1), "sólo se ilumina el rescate")
	check(seat._end.visible and seat._end.mesh.get_surface_count() == 1, "cabo en los dedos")
	GameState.set_notebook_open(true)
	var paused := seat.rescue_progress
	await frames(15)
	check(is_equal_approx(paused, seat.rescue_progress), "el cuaderno detiene el rescate")
	GameState.set_notebook_open(false)
	wall.global_position = bound.global_position + Vector3(0, .9, .18)
	await frames(3)
	check(not helper.is_busy and bound.is_captured and rescued.is_empty(), "si se cierra el paso no hay premio")
	check(not seat._rim.visible and not seat._end.visible and seat.rescue_progress == 0., "se limpian las señales")
	for loop in seat._loops:
		check(loop.visible and loop.position.y > .4 and is_zero_approx(loop.material_override.get_shader_parameter("unwind")), "se restituye la cuerda")
	wall.queue_free()
	await frames(3)


func _approach(helper: BaseCharacter, bound: BaseCharacter, axis: Vector3) -> void:
	var seat := bound._seat
	var tag := helper.character_id + str(axis)
	var previous := rescued.size()
	helper.global_position = bound.global_position + axis * 1.58
	helper.velocity = Vector3.ZERO
	await frames(10)
	helper._handle_interact_action()
	check(helper._rescue_target == bound, tag + " puede comenzar")
	var samples := 0
	var touches := 0
	var clearance := INF
	var separation := INF
	var near_knot := true
	for tick in 195:
		await frames(1)
		if not helper.is_busy:
			break
		var local := seat.to_local(helper.global_position)
		clearance = minf(clearance, local.distance_to(seat.CENTER))
		var p := seat.rescue_progress
		if p < .36 or p > .74:
			continue
		near_knot = near_knot and seat.in_place(helper.global_position) and local.z < .1
		var sk := helper._skeleton
		var head := sk.to_global(sk.get_bone_global_pose(sk.find_bone("Head")).origin)
		separation = minf(separation, head.distance_to(seat.to_global(Vector3(0, .69, .13))))
		for side in ["Left", "Right"]:
			var ph = helper._retarget_animator.overlay.hands[side].physics
			samples += 1
			if ph.touching > 0 and ph.gap < .004 and ph.depth < .003:
				touches += 1
	check(clearance > .46 and near_knot, tag + " rodea el respaldo y trabaja al alcance")
	check(separation > .36, tag + " cabezas separadas")
	check(samples > 36 and touches >= .90 * samples, tag + " dedos sobre las vueltas %d/%d" % [touches, samples])
	check(not bound.is_captured and not helper.is_busy and rescued.size() == previous + 1 and rescued.back() == helper.character_id, tag + " liberación")
	check(is_instance_valid(seat) and not seat._rim.visible and seat.scale == Vector3.ONE, tag + " se incorpora sin encoger la silla")
	await frames(34)
	check(not is_instance_valid(seat), tag + " se retira el asiento temporal")
