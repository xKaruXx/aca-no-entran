extends Node3D
## El balde y la manguera comparten tiradores y cierres. La distancia al
## agua se sigue actualizando durante el recorrido del chorro y de las gotas.
var _voice := AudioStreamPlayer.new()
var _second := false
var _radius := 0.
var _gain := 0.


func _init() -> void:
	position = Vector3.UP


func _ready() -> void:
	add_child(_voice)
	if AudioServer.get_bus_index("SFX") >= 0:
		_voice.bus = "SFX"
	_voice.finished.connect(set_physics_process.bind(false))
	set_physics_process(false)


func tug() -> void:
	_play("tug",1.06 if _second else .96,6.,-11.)
	_second = not _second


func latch(manual: bool) -> void:
	_second = false
	_play("latch",.90 if manual else 1.04,7.,-9.)


func splash() -> void:
	# El golpe del balde está grabado a los 385 ms.
	_play("splash",1.,13.,-6.)


func spray() -> void:
	# El chorro de la lanza llega mucho antes, a los 85 ms.
	_play("spray",1.,13.,-8.)


func _play(id: String, pitch: float, radius: float, gain: float) -> void:
	_radius = radius
	_gain = gain
	if not Sfx.enabled() or not _audible():
		return
	_voice.stream = Sfx.clip(id)
	if _voice.stream:
		_voice.pitch_scale = pitch
		_voice.play()
		set_physics_process(true)


func _audible() -> bool:
	return Sfx.localize(_voice,global_position,_gain,_radius)


func _physics_process(_delta: float) -> void:
	_voice.stream_paused = GameState.is_notebook_open
	if _voice.stream_paused:
		return
	if GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE] or not _audible():
		_voice.stop()
		set_physics_process(false)
