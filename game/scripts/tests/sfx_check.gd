extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/sfx_check.tscn
const BANK := preload("res://scripts/core/sfx_bank.gd").CLIPS
const TWIN := preload("res://scenes/characters/twin_character.tscn")
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ", label)


func _bank() -> void:
	check(BANK.size() > 50, "banco completo")
	for table in [Sfx.INTERACTIONS,Sfx.ACTIONS]:
		for key in table:
			check(Sfx.clip(table[key][0]) != null,"acción "+key)
	for trap in Sfx.PLACEMENT:
		check(Sfx.clip(Sfx.PLACEMENT[trap]) != null,"colocar "+trap)
	var paths := {}
	for id: String in BANK:
		var clip := Sfx.clip(id)
		check(clip != null and clip.get_length() > 0., "duración de " + id)
		if not clip:
			continue
		check(not paths.has(clip.resource_path), "muestra propia para " + id)
		paths[clip.resource_path] = true
		if clip is AudioStreamWAV:
			var mode := AudioStreamWAV.LOOP_FORWARD if id == "rc_motor" else AudioStreamWAV.LOOP_DISABLED
			check(clip.mix_rate == 32000 and clip.loop_mode == mode, "PCM de " + id)
			if id == "rc_motor":
				check(clip.loop_begin == 3200 and clip.loop_end == 35200, "el motor repite sólo el tramo periódico")
		else:
			check(clip is AudioStreamOggVorbis and clip.loop == (id == "rain"), "bucle de " + id)
		# Decodificar con el motor también cuando el dispositivo de salida es Dummy.
		var voice := clip.instantiate_playback()
		voice.start()
		var peak := 0.
		var side := 0.
		for frame: Vector2 in voice.mix_audio(1., 32768):
			peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
			side = maxf(side, absf(frame.x - frame.y))
		check(peak > .001, "audio decodificado de " + id)
		if id == "rain":
			check(side > .001, "lluvia con dos canales diferentes")
		if id in ["rain","rc_motor"]:
			voice.seek(clip.get_length() - (.15 if id=="rc_motor" else .05))
			var frames := ceili(.2 * AudioServer.get_mix_rate())
			check(voice.mix_audio(1., frames).size() == frames, "sigue el bucle de " + id)
		voice.stop()


func _twin(id: String, at: Vector3) -> void:
	var twin: BaseCharacter = TWIN.instantiate()
	twin.character_id = id
	twin.position = at
	add_child(twin)
	twin.set_physics_process(false)


func _voices(id := "") -> Array[AudioStreamPlayer]:
	var active: Array[AudioStreamPlayer] = []
	for player: AudioStreamPlayer in Sfx.find_children("*", "AudioStreamPlayer", true, false):
		if player.playing and (id.is_empty() or player.stream == Sfx.clip(id)):
			active.append(player)
	return active


func _listeners() -> void:
	var p1 := Vector3.ZERO
	var p2 := Vector3.RIGHT * 72.
	_twin("maximo", p1)
	_twin("constantino", p2)
	var dog: TiimoDog = preload("res://scenes/characters/tiimo_dog.tscn").instantiate()
	add_child(dog)
	dog.global_position = p2
	dog.set_physics_process(false)
	InputRouter.set_coop_mode(InputRouter.MODE_1P)
	InputRouter.set_active_character("maximo")
	Sfx.play_at("open", p2, -10.)
	check(_voices("open").is_empty(), "en solitario no se oye al gemelo en otra planta")
	Sfx.play_at("open", p1, -10.)
	Sfx.play_at("close", p1 + Vector3.RIGHT * 8., -10.)
	var near := _voices("open")
	var far := _voices("close")
	check(near.size() == 1 and far.size() == 1 and near[0].volume_db > far[0].volume_db,
		"la puerta cercana suena más fuerte")
	Sfx.play_at("switch", p1 + Vector3.RIGHT * 5., -10., 1., 3.)
	check(_voices("switch").is_empty(), "radio corto del interruptor")
	GameState.tiimo_bond_level = 2
	InputRouter.toggle_tiimo("maximo")
	Sfx.play_at("bark", p2, -10.)
	Sfx.play_at("knock", p1, -10.)
	check(_voices("bark").size() == 1 and _voices("knock").is_empty(), "la escucha se traslada a Tiimo")
	InputRouter.release_tiimo()
	InputRouter.set_active_character("constantino")
	Sfx.play_at("bag", p1, -10.)
	check(_voices("bag").is_empty(), "la escucha sigue al cambiar de hermano")
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	Sfx.play_at("bag", p1, -10.)
	Sfx.play_at("shutter", p2, -10.)
	check(_voices("bag").size() == 1 and _voices("shutter").size() == 1, "se oye a ambos en cooperativo")
	var before := _voices().size()
	EventBus.trap_placed.emit("bolitas", p2, "constantino")
	check(_voices().size() == before + 1, "colocar una trampa genera un solo efecto")
	EventBus.loot_rustle.emit(6, 0.)
	check(_voices("loot").is_empty(), "el fin del saqueo es silencioso")
	EventBus.loot_rustle.emit(6, 5.5)
	EventBus.loot_rustle.emit(8, 5.5)
	var alert := _voices("loot")
	check(alert.size() == 1 and alert[0].bus == &"SFX", "un aviso central para dos plantas y dos saqueos simultáneos")
	for player in _voices():
		var index := AudioServer.get_bus_index(player.bus)
		check(player.bus == &"SFX" or (index > 0 and AudioServer.get_bus_send(index) == &"SFX"),
			"el volumen de efectos incluye " + player.stream.resource_path)


func _pause_and_limit() -> void:
	var radio := InteractiveRadio.new()
	add_child(radio)
	check(radio.interact(null) and radio._speaker.playing,"la radio suena al girar el dial")
	var remaining := radio._active_remaining
	Sfx.play_at("harina", Vector3.ZERO, -10.)
	var world := _voices("harina")
	var alert := _voices("loot")
	GameState.set_notebook_open(true)
	await get_tree().process_frame
	await get_tree().process_frame
	check(world.size() == 1 and world[0].stream_paused, "el cuaderno pausa el mundo")
	check(alert.size() == 1 and alert[0].stream_paused, "el cuaderno pausa también el cierre de la bolsa")
	check(radio._speaker.stream_paused and radio._active_remaining == remaining,"se pausan la radio y su distracción")
	Sfx.ui("page")
	var pages := _voices("page")
	check(pages.size() == 1 and not pages[0].stream_paused, "las páginas suenan en pausa")
	GameState.set_notebook_open(false)
	await get_tree().process_frame
	await get_tree().process_frame
	check(world.size() == 1 and world[0].playing and not world[0].stream_paused, "se reanuda el sonido")
	check(radio._active_remaining < remaining and not radio._speaker.stream_paused,"se reanuda la radio")
	radio.position = Vector3.RIGHT*36.
	radio._process(.01)
	check(radio._speaker.volume_db <= -70.,"la radio no se oye en otra planta")
	radio.reset_interactable()
	check(not radio._speaker.playing,"la radio se detiene al reiniciar")
	for i in 32:
		Sfx.play_at(GameState.TRAP_ORDER[i % GameState.TRAP_ORDER.size()], Vector3.RIGHT * (i % 6), -16.)
	Sfx.ui("ui_tap")
	check(_voices("ui_tap").size() == 1, "la interfaz tiene un canal reservado")
	check(Sfx.find_children("*", "AudioStreamPlayer", true, false).size() <= 17,
		"las ráfagas no multiplican los reproductores")


func _rc() -> void:
	var car := Node3D.new()
	add_child(car)
	car.position = Vector3.RIGHT*36.
	check(Sfx.listener(car.position,15.) == null, "a distancia no se oye el autito estacionado")
	car.add_to_group("rc_driven")
	check(Sfx.listener(car.position,15.) == car, "la cámara oye los alrededores del autito")
	var at := car.position + Vector3.RIGHT
	Sfx.play_at("rc_horn", at, -13.)
	Sfx.play_at("rc_foam", at, -12.)
	check(_voices("rc_horn").size() == 1 and _voices("rc_foam").size() == 1, "una sola bocina y un rociador")
	Sfx.rc_motor(car, -1.)
	Sfx._process(.2)
	var motor := car.get_child(0) as AudioStreamPlayer
	check(motor.playing and motor.stream == Sfx.clip("rc_motor") and motor.bus == &"SFX", "el motor admite reversa")
	var slow := motor.pitch_scale
	var quiet := motor.volume_db
	Sfx.rc_motor(car,4.)
	Sfx._process(.2)
	check(motor.pitch_scale > slow and motor.volume_db > quiet and car.get_child_count()==1,"acelera la misma voz")
	GameState.set_notebook_open(true)
	Sfx._process(.1)
	check(motor.stream_paused,"el cuaderno pausa el motor")
	GameState.set_notebook_open(false)
	Sfx._process(.1)
	check(not motor.stream_paused and motor.playing,"continúa el motor")
	Sfx.rc_motor(car,0.)
	Sfx._process(.04)
	check(motor.playing and motor.volume_db < -21.,"el motor decae al frenar")
	Sfx._process(.2)
	check(not motor.playing,"en reposo queda en silencio")
	Sfx.rc_motor(car,3.)
	Sfx._process(.2)
	car.remove_from_group("rc_driven")
	Sfx._process(.02)
	check(not motor.playing and Sfx.listener(at,15.) == null, "al devolver el mando se recupera la distancia")
	car.position = Vector3.ZERO
	Sfx._process(.02)
	check(motor.playing, "se oye cerca de los gemelos")
	Sfx._reset()
	check(not motor.playing, "reiniciar corta el bucle")
	car.free()
	Sfx._process(.02)
	check(not is_instance_valid(motor),"el bucle se libera junto al auto")


func _ready() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		push_error("Usar --headless para la prueba de efectos simultáneos.")
		get_tree().quit(1)
		return
	OS.set_environment("ANE_TEST_AUDIO", "1")
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.set_phase(GameState.PHASE_SIEGE)
	check(Sfx.enabled(), "prueba sin dispositivo de salida")
	for bus: String in ["SFX", "Voces", "Ambiente"]:
		var index := AudioServer.get_bus_index(bus)
		var target := "SFX" if bus == "Ambiente" else "Master"
		check(index > 0 and AudioServer.get_bus_send(index) == target, "destino de " + bus)
	_bank()
	_listeners()
	await _pause_and_limit()
	_rc()
	for player in _voices():
		player.stop()
	# El mezclador de Dummy usa tiempo real aunque la prueba corra con FPS fijos.
	for i in 12:
		OS.delay_msec(10)
		await get_tree().process_frame
	print("CHECKS ", checks, " ERRORS ", errors)
	get_tree().quit(1 if errors else 0)
