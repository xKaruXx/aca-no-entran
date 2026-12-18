extends AudioStreamPlayer
## Al bajarse de la van, el primer paso se solapa con la resonancia del portazo.
enum Sound { RELEASE, SHUT }
var last_step := -1
var _feet := AudioStreamPlayer.new()


func _ready() -> void:
	bus = "SFX"
	_feet.bus = "SFX"
	add_child(_feet)


func trigger(kind: Sound, van: bool, driver: bool) -> void:
	stream = Sfx.clip("car_open" if kind == Sound.RELEASE else "car_shut")
	volume_db = -13. if kind == Sound.RELEASE else -10.
	pitch_scale = (.87 if van else 1.03)*(.96 if driver else 1.04)
	if Sfx.enabled():
		play()


func step(cycles: float, van: bool, driver: bool) -> void:
	var index := floori(2.*cycles)
	if index == last_step:
		return
	last_step = index
	_feet.stream = Sfx.clip("tile0" if index%2==0 else "tile1")
	_feet.volume_db = -18.
	_feet.pitch_scale = (.91 if van else 1.03)*(.96 if driver else 1.04)
	if Sfx.enabled():
		_feet.play()
