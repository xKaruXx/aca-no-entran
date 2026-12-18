extends Node
## La cámara está sobre el techo. Se escucha desde los personajes controlados,
## tomando el oído más cercano para no duplicar el audio en pantalla dividida.
const BANK := preload("res://scripts/core/sfx_bank.gd")
const LIMIT := 16
const PAN := [&"SFX L2", &"SFX L1", &"SFX", &"SFX R1", &"SFX R2"]
const INTERACTIONS := {
	"door_close": ["close",-9.], "window_close": ["window",-12.],
	"door_barricade": ["scrape",-11.], "window_latch": ["latch",-12.],
	"backpack": ["bag",-13.], "battery": ["pickup",-14.],
	"chair": ["scrape",-14.], "container": ["open",-14.],
	"hide_enter": ["bag",-19.], "clockwork": ["wind",-15.],
	"workshop_manual": ["page",-13.], "rug": ["alfombra",-15.]
}
const PLACEMENT := {
	"alarma": "latch", "harina": "bag", "red": "tug", "bolitas": "bolitas",
	"bloques": "bloques", "detergente": "detergente", "chispa": "switch"
}
# Las llamadas de cómic acompañan la acción. No emiten nuevas señales
# de distracción ni activan por segunda vez una trampa.
const ACTIONS := {
	"ONOM_KNOCK": ["knock",-9.], "ONOM_CRACK": ["crack",-9.],
	"ONOM_SKETCH_START": ["sketch",-15.], "ONOM_SKETCH_DONE": ["team",-17.],
	"ONOM_NOTEBOOK_SCAN": ["page",-15.], "ONOM_TIIMO_SCENT": ["sniff",-15.],
	"COURAGE_MOM": ["sniff",-14.], "COURAGE_WOOF": ["bark",-14.],
	"ONOM_CELLS_LOW": ["cells",-15.], "ONOM_NO_BATTERY": ["switch",-17.],
	"ONOM_TAUNT": ["tease",-15.], "ONOM_CHAMUYO": ["tease",-15.],
	"ONOM_FART_CLOUD": ["cloud",-13.], "ONOM_FART_NERVOUS": ["puff",-13.],
	"ONOM_FART_SOUND": ["rasp",-11.], "ONOM_FULL_TEAM": ["team",-13.],
	"ONOM_TWIN_AMBUSH": ["team",-15.], "ONOM_GRABBED": ["grab",-10.],
	"ONOM_ESCAPED": ["grab",-13.], "GOT_PART": ["pickup",-16.],
	"DOG_FETCH": ["pickup",-16.], "DOG_BITE": ["tug",-14.], "DOG_DROP": ["bag",-15.]
}
var _voices: Array[AudioStreamPlayer] = []
var _interface := AudioStreamPlayer.new()
var _variation := RandomNumberGenerator.new()
var _paused := false
var _motor: AudioStreamPlayer
var _rpm := 0.
var _target_rpm := 0.


func _ready() -> void:
	var effects := _bus(&"SFX", &"Master")
	_bus(&"Ambiente", &"SFX")
	_bus(&"Voces", &"Master")
	for i in PAN.size():
		if i == 2:
			continue
		var panner := AudioEffectPanner.new()
		panner.pan = (i-2)*.32
		AudioServer.add_bus_effect(_bus(PAN[i], &"SFX"),panner)
	var compressor := AudioEffectCompressor.new()
	compressor.threshold = -13.
	compressor.ratio = 2.5
	compressor.gain = 0.
	compressor.attack_us = 4000
	compressor.release_ms = 135.
	AudioServer.add_bus_effect(effects, compressor)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -2.
	AudioServer.add_bus_effect(effects, limiter)
	add_child(_interface)
	_interface.bus = &"SFX"
	_variation.randomize()
	EventBus.interactable_used.connect(_used)
	EventBus.trap_placed.connect(_placed)
	EventBus.onomatopoeia_requested.connect(_action)
	EventBus.twin_captured.connect(_captured)
	EventBus.twin_rescued.connect(_rescued)
	EventBus.loot_rustle.connect(_rustle)
	EventBus.restart_act_requested.connect(_reset)
	EventBus.return_to_menu_requested.connect(_reset)


func _bus(bus_name: StringName, send: StringName) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count-1
		AudioServer.set_bus_name(index,bus_name)
	AudioServer.set_bus_send(index,send)
	return index


func enabled() -> bool:
	return AudioServer.get_driver_name() != "Dummy" or OS.get_environment("ANE_TEST_AUDIO") == "1"


func clip(id: String) -> AudioStream:
	return BANK.CLIPS.get(id)


func ui(id: String) -> void:
	if not enabled():
		return
	_interface.stream = clip(id)
	_interface.volume_db = -18. if id == "ui_tap" else -13.
	_interface.play()


func _process(delta: float) -> void:
	if GameState.is_notebook_open != _paused:
		_paused = GameState.is_notebook_open
		for voice in _voices:
			voice.stream_paused = _paused
		if is_instance_valid(_motor):
			_motor.stream_paused = _paused
	if not _paused and is_instance_valid(_motor) and (_rpm > 0. or _target_rpm > 0.):
		_mix_motor(delta)


func _reset() -> void:
	for voice in _voices:
		voice.stop()
		voice.stream_paused = false
	if is_instance_valid(_motor):
		_motor.stop()
		_motor.stream_paused = false
	_target_rpm = 0.
	_rpm = 0.
	_paused = false


func listener(at: Vector3, radius: float, footstep := false) -> Node3D:
	var nearest: Node3D
	var best := radius*radius
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if not InputRouter.is_character_controlled(twin.character_id):
			continue
		var dist := at.distance_squared_to(twin.global_position)
		if dist >= best or (footstep and twin.is_hyperfocused and dist > 1.7*1.7):
			continue
		nearest = twin
		best = dist
	if InputRouter.is_character_controlled("tiimo"):
		var dog := get_tree().get_first_node_in_group("tiimo") as Node3D
		if dog and at.distance_squared_to(dog.global_position) < best:
			nearest = dog
			best = at.distance_squared_to(dog.global_position)
	var car := get_tree().get_first_node_in_group("rc_driven") as Node3D
	if car and at.distance_squared_to(car.global_position) < best:
		nearest = car
	return nearest


## El motor pertenece al autito y se va con él. Acepta marcha atrás y
## frena al recibir cero aunque el piloto ya haya soltado el control.
func rc_motor(car: Node3D, speed: float) -> void:
	if not enabled():
		return
	var rpm := clampf(absf(speed)/4.,0.,1.) if absf(speed) > .04 else 0.
	if not is_instance_valid(_motor) or _motor.get_parent() != car:
		if rpm == 0.:
			return
		if is_instance_valid(_motor):
			_motor.stop()
			_motor.queue_free()
		_motor = AudioStreamPlayer.new()
		_motor.stream = clip("rc_motor")
		car.add_child(_motor)
		_rpm = 0.
	_target_rpm = rpm


func _mix_motor(delta: float) -> void:
	_rpm = move_toward(_rpm,_target_rpm,delta*7.)
	if _rpm <= 0.:
		_motor.stop()
		return
	var car := _motor.get_parent() as Node3D
	_motor.pitch_scale = lerpf(.58,1.48,_rpm)
	var db := -21. + linear_to_db(_rpm)
	if not localize(_motor,car.global_position,db,16.):
		_motor.stop()
	elif not _motor.playing:
		_motor.play()


func direction(offset: Vector3) -> StringName:
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera else Vector3.RIGHT
	return PAN[2 + clampi(roundi(offset.dot(right)*.75),-2,2)]


## Una señal larga puede seguir sonando mientras los jugadores se alejan.
func localize(voice: AudioStreamPlayer, at: Vector3, db: float, radius: float) -> bool:
	var ear := listener(at,radius)
	if not ear:
		voice.volume_db = -80.
		return false
	var offset := at-ear.global_position
	voice.bus = direction(offset)
	voice.volume_db = _attenuate(db,offset.length(),radius)
	return true


func _attenuate(db: float, distance: float, radius: float) -> float:
	return db + linear_to_db(maxf(.0001,1.-smoothstep(0.,radius,distance)))


func _available(db: float) -> AudioStreamPlayer:
	var quietest: AudioStreamPlayer
	for voice in _voices:
		if not voice.playing:
			return voice
		if not quietest or voice.volume_db < quietest.volume_db:
			quietest = voice
	if _voices.size() < LIMIT:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
		return voice
	return quietest if db > quietest.volume_db else null


func play_at(id: String, at: Vector3, db: float, pitch := 1., radius := 14.) -> void:
	if not enabled() or GameState.is_notebook_open:
		return
	var ear := listener(at,radius)
	if not ear:
		return
	var offset := at-ear.global_position
	var gain := _attenuate(db,offset.length(),radius)
	_play(id, direction(offset), gain, pitch)


func _play(id: String, bus: StringName, gain: float, pitch: float) -> void:
	var voice := _available(gain)
	if not voice:
		return
	voice.bus = bus
	voice.stream = clip(id)
	voice.volume_db = gain
	voice.pitch_scale = pitch * _variation.randf_range(.972,1.028)
	voice.stream_paused = false
	voice.play()


func _rustle(_index: int, seconds: float) -> void:
	if seconds <= 0. or not enabled() or GameState.is_notebook_open:
		return
	# La alerta del plano llega a ambos oídos aunque estén en plantas distintas.
	# Dos saqueos casi simultáneos comparten el golpe de cierre.
	for voice in _voices:
		if voice.playing and voice.stream == clip("loot") and voice.get_playback_position() < .15:
			return
	_play("loot", &"SFX", -12., 1.)


func _used(action: String, _node: String, at: Vector3) -> void:
	if INTERACTIONS.has(action):
		var sound: Array = INTERACTIONS[action]
		play_at(sound[0],at,sound[1])
	elif action.begins_with("snack_"):
		play_at("pickup",at,-16.)


func _placed(id: String, at: Vector3, _placer: String) -> void:
	if PLACEMENT.has(id):
		play_at(PLACEMENT[id],at,-18.,1.18,8.)


func _action(key: String, at: Vector3, _color: Color) -> void:
	if ACTIONS.has(key):
		var sound: Array = ACTIONS[key]
		play_at(sound[0],at,sound[1],.85 if key == "ONOM_CHAMUYO" else 1.)


func _captured(id: String, _seconds: float) -> void:
	_twin_sound(id,"tug",.85)


func _rescued(id: String, _rescuer: String) -> void:
	_twin_sound(id,"bag",1.15)


func _twin_sound(id: String, sound: String, pitch: float) -> void:
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if twin.character_id == id:
			play_at(sound,twin.global_position,-12.,pitch)
			return
