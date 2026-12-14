extends AudioStreamPlayer
## Mezcla en relación a los hermanos. La cámara ortográfica está por encima
## del techo y en pantalla dividida hay dos puntos de escucha simultáneos.
const HZ := 22050
const STEP := 0
const BARK := 1
const CHINA := 2
const WOOD := 3
static var _sounds := {}
var foot := -1


func step(actor: Node3D, phase: float, speed: float, weight: float, heavy: bool, light: bool) -> void:
	# Los talones de ThiefStride tocan el piso en fase 0 y 0.5.
	if speed<.45 or weight<.35 or GameState.phase!=GameState.PHASE_SIEGE:
		foot = -1
		return
	var planted := floori(phase*2.)
	if planted == foot:
		return
	foot = planted
	var pitch := .79 if heavy else (1.19 if light else 1.)
	if planted==1:
		pitch *= .948
	var gain := -13. if heavy else (-21. if light else -16.)
	_cue(actor,STEP,pitch,gain+smoothstep(1.,4.,speed)*3.)


func bark(actor: Node3D, urgent: bool) -> void:
	_cue(actor,BARK,1.07 if urgent else .95,-12.)


func rattle(prop: Node3D, pitch: float) -> void:
	_cue(prop,CHINA,pitch,-18.)


func scrape(prop: Node3D) -> void:
	_cue(prop,WOOD,.89,-13.)


func _cue(actor: Node3D, kind: int, pitch: float, gain: float) -> void:
	var nearest := 10. if kind==STEP else 17.
	var listener: BaseCharacter
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if InputRouter.coop_mode==InputRouter.MODE_1P and twin.character_id!=InputRouter.active_character_id:
			continue
		var dist := actor.global_position.distance_to(twin.global_position)
		if dist>=nearest or (kind==STEP and twin.is_hyperfocused and dist>1.7):
			continue
		nearest = dist
		listener = twin
	if not listener:
		return
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera else Vector3.RIGHT
	var offset := actor.global_position-listener.global_position
	var pan := clampi(roundi(offset.dot(right)*.75),-2,2)
	var id := Vector2i(kind,pan)
	if not _sounds.has(id):
		_sounds[id] = _sample(kind,pan)
	stream = _sounds[id]
	pitch_scale = pitch
	volume_db = gain-1.95*nearest
	# El controlador sin salida no drena la cola al cerrar una prueba rápida.
	if AudioServer.get_driver_name()!="Dummy":
		play()


static func _sample(kind: int, pan: int) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = HZ
	sample.stereo = true
	var frames := int(HZ*(1.04 if kind==WOOD else (.24 if kind==STEP else .41)))
	var data := PackedByteArray()
	data.resize(frames*4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8953
	var low := 0.
	var phase := 0.
	var gains := Vector2(1.-pan*.26,1.+pan*.26).normalized()
	for i in frames:
		var t := float(i)/HZ
		low = lerpf(low,rng.randf_range(-1.,1.),.28)
		var voice := 0.
		if kind==STEP:
			# Talón, suela y resonancia breve de la madera.
			voice = (low*1.09+.42*sin(TAU*105.*t))*exp(-43.*t)
			if t>.058:
				var toe := t-.058
				voice += (low*.87+.21*sin(TAU*186.*toe))*exp(-23.*toe)
		elif kind==CHINA:
			for delay in [0.,.075,.19]:
				var u: float = t-delay
				if u>=0.:
					voice += exp(-27.*u-6.*delay)*(.56*sin(TAU*(1231.+delay*488.)*u)+.24*sin(TAU*3129.*u)+low*.64)
		elif kind==WOOD:
			var force := sin(PI*t/1.04)
			phase += TAU*(83.+force*56.+sin(27.*t)*7.+low*54.)/HZ
			voice = force*(low*.92+.32*sin(phase)+.12*sin(2.*phase))*(.74+.26*sin(t*39.))
		else:
			var p := fposmod(t,.205)
			phase += TAU*(427.+158.*sin(p*22.)+low*67.)/HZ
			var pulse := smoothstep(0.,.016,p)*(1.-smoothstep(.071,.168,p))
			voice = pulse*(.44*sin(phase)+.23*sin(phase*2.)+.11*sin(phase*3.)+low*.61)
		var v := clampf(voice,-1.,1.)*29900.
		data.encode_s16(i*4,int(v*gains.x))
		data.encode_s16(i*4+2,int(v*gains.y))
	sample.data = data
	return sample
