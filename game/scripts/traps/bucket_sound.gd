extends Node3D
## Polea de juguete, traba y agua. Las muestras se comparten entre partidas.
enum Cue { TUG, LATCH, SPLASH }
const HZ := 16000
const DURATION := [.29,.39,1.39]
# Sintetizar una vez al cargar el script. El primer vuelco tampoco paga el
# costo de generar las 22 240 muestras de agua en medio de la partida.
static var _clips := [_render(Cue.TUG),_render(Cue.LATCH),_render(Cue.SPLASH)]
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
	_play(Cue.TUG,1.08 if _second else .96,6.,-12.)
	_second = not _second


func latch(manual: bool) -> void:
	_second = false
	_play(Cue.LATCH,.82 if manual else 1.08,7.,-11.)


func splash() -> void:
	# Sin variar el tono: la salpicadura coincide con el paso bajo el chorro.
	_play(Cue.SPLASH,1.,13.,-7.)


func _play(cue: Cue, pitch: float, radius: float, gain: float) -> void:
	_radius = radius
	_gain = gain
	if not _audible():
		return
	_voice.stream = _clips[cue]
	_voice.pitch_scale = pitch
	if AudioServer.get_driver_name() != "Dummy":
		_voice.play()
		set_physics_process(true)


func _audible() -> bool:
	# La cámara está sobre el techo. Tomar la distancia al personaje más
	# cercano que controla alguien, incluso si es Tiimo en pantalla partida.
	var distance := _radius
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if InputRouter.is_character_controlled(twin.character_id):
			distance = minf(distance,global_position.distance_to(twin.global_position+Vector3.UP))
	if InputRouter.is_character_controlled("tiimo"):
		var dog := get_tree().get_first_node_in_group("tiimo") as Node3D
		if dog:
			distance = minf(distance,global_position.distance_to(dog.global_position+Vector3.UP*.5))
	if distance >= _radius:
		return false
	_voice.volume_db = _gain+linear_to_db(maxf(.0001,1.-smoothstep(0.,_radius,distance)))
	return true


func _physics_process(_delta: float) -> void:
	_voice.stream_paused = GameState.is_notebook_open
	if _voice.stream_paused:
		return
	if GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE] or not _audible():
		_voice.stop()
		set_physics_process(false)


static func _render(cue: Cue) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = HZ
	var duration: float = DURATION[cue]
	var count := int(HZ*duration)
	var data := PackedByteArray()
	data.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7441
	var low := 0.
	for i in count:
		var t := float(i)/HZ
		var noise := rng.randf_range(-1.,1.)
		low = lerpf(low,noise,.28)
		var sound := 0.
		match cue:
			Cue.TUG:
				# Cuatro dientes de la rueda y una cuerda que se tensa.
				var tick := fmod(t,.073)
				sound = (.48*sin(TAU*763.*tick)+.52*noise)*exp(-90.*tick)*smoothstep(0.,.001,tick)
				sound += (.15*sin(TAU*t*(274.+612.*t))+.29*low)*sin(PI*t/duration)
			Cue.LATCH:
				# Chasquido y dos láminas de xilófono.
				sound = (.68*noise+.41*sin(TAU*191.*t))*exp(-69.*t)
				var tap := maxf(0.,t-.091)
				sound += .39*sin(TAU*659.*t)*exp(-20.*t)+.46*sin(TAU*988.*tap)*exp(-15.*tap)
			Cue.SPLASH:
				# Giro de la cuna, borbotón, golpe blando y agua en el piso.
				sound = (.45*low+.29*sin(TAU*361.*t))*exp(-34.*t)
				sound += .13*sin(TAU*t*(378.-377.*t))*sin(PI*minf(1.,t/.35))
				sound += .53*low*smoothstep(.15,.39,t)*(1.-smoothstep(.65,1.,t))
				var hit := maxf(0.,t-.4)
				sound += (.5*sin(TAU*hit*(187.-150.*hit))+.73*noise)*smoothstep(.4,.406,t)*exp(-15.*hit)
				var floor_hit := maxf(0.,t-.64)
				sound += (.49*noise+.16*sin(TAU*103.*floor_hit))*smoothstep(.64,.649,t)*exp(-7.*floor_hit)
				if t > .43 and t < .94:
					# El gorgoteo se vuelve más agudo al romperse el chorro.
					var bubble := fmod(t-.43,.064)
					var note := 738.+297.*sin(62.*(t-bubble))
					sound += .18*sin(TAU*bubble*(note+3250.*bubble))*exp(-56.*bubble)
				if t > .94:
					var drop := fmod(t-.94,.17)
					sound += .21*sin(TAU*drop*(823.*t+1600.*drop))*exp(-41.*drop)
		var fade := smoothstep(0.,.002,t)*(1.-smoothstep(duration-.044,duration,t))
		data.encode_s16(i*2,int(30000.*tanh(sound)*fade))
	clip.data = data
	return clip
