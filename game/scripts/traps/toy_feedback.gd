extends Node3D
## El sonido y las partículas sobreviven al objeto consumido.
const BURST := preload("res://shaders/trap_burst.gdshader")
static var sounds := {}
static var _worker: Thread
var elapsed := 0.0
var duration := 0.8
var burst: MeshInstance3D
# Nombre, atlas, ancho, altura, segundos, color base, reflejo y brillo propio.
# Los dos primeros parámetros geométricos de la nube escalan con su radio.
const EFFECTS := {
	"harina": ["Harina",preload("res://assets/fx/harina.png"),2.48,.52,1.7,"dadbe0","fff9ee",0.],
	"alarma": ["Ondas",preload("res://assets/fx/alarma.png"),3.45,.83,1.16,"fa572c","ffdf79",.36],
	"bolitas": ["Reflejos",preload("res://assets/fx/bolitas.png"),3.45,.39,.72,"69a8d5","e0fbff",.18],
	"detergente": ["Burbujas",preload("res://assets/fx/detergente.png"),3.58,.43,1.11,"48bdbe","c6fff7",.09],
	"red": ["Tension",preload("res://assets/fx/red.png"),3.88,.77,.86,"b27447","ffe2a3",.08],
	"bloques": ["Estrellas",preload("res://assets/fx/bloques.png"),3.74,.49,.72,"ef5332","ffdb42",.21],
	"silla": ["Golpe",preload("res://assets/fx/silla.png"),3.85,.64,.76,"c57045","ffe09a",.12],
	"alfombra": ["Pelusa",preload("res://assets/fx/alfombra.png"),4.16,.43,.99,"bd8254","f3d7a9",.025],
	"pelota": ["Rebote",preload("res://assets/fx/pelota.png"),1.88,.14,.46,"e28d30","ffed82",.17],
}


# Construir una sola vez, sin nodos y sin tocar la caché del hilo principal.
static func _make_bank() -> Dictionary:
	var bank := {}
	for id in EFFECTS:
		bank[id] = _sound(id,EFFECTS[id][4])
	for id in ["paso","paso_suave"]:
		bank[id] = _sound(id,.8)
	return bank


static func prepare_materials() -> void:
	BURST.get_rid()


static func prepare_audio() -> void:
	if _worker or sounds.size() >= EFFECTS.size() + 2:
		return
	_worker = Thread.new()
	if _worker.start(_make_bank,Thread.PRIORITY_LOW) != OK:
		_worker = null


static func collect_audio(leaving := false) -> void:
	if _worker and (leaving or not _worker.is_alive()):
		var bank: Dictionary = _worker.wait_to_finish()
		_worker = null
		sounds.merge(bank)


func start(kind: String, at: Vector3, reach: float) -> void:
	global_position = at
	var effect: Array = EFFECTS.get(kind,[])
	if not effect.is_empty(): duration = effect[4]
	collect_audio()
	# Una escena independiente o una activación inmediata no espera al banco.
	if not sounds.has(kind):
		sounds[kind] = _sound(kind,duration)
	if AudioServer.get_driver_name() != "Dummy":
		var player := AudioStreamPlayer.new()
		add_child(player)
		player.stream = sounds[kind]
		var impact := kind in ["pelota","paso","paso_suave"]
		player.volume_db = -16. if kind == "paso_suave" else (-10. if impact else -7.)
		player.play()
	if effect.is_empty():
		return
	var size := reach if kind == "harina" else 1.
	burst = MeshInstance3D.new()
	burst.name = effect[0]
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*size*float(effect[2])
	burst.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = BURST
	mat.set_shader_parameter("sheet",effect[1])
	mat.set_shader_parameter("low",Color(effect[5]))
	mat.set_shader_parameter("high",Color(effect[6]))
	mat.set_shader_parameter("glow",effect[7])
	mat.set_shader_parameter("cloud",kind=="harina")
	burst.material_override = mat
	burst.position.y = size*float(effect[3])
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.extra_cull_margin = quad.size.x*.5
	add_child(burst)


func _process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	elapsed += delta
	var f := elapsed/duration
	if f >= 1:
		queue_free()
		return
	if burst:
		burst.set_instance_shader_parameter("phase",f)


static func _sound(id: String, seconds: float) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 16000
	var pcm := PackedByteArray()
	var n := int(clip.mix_rate*(seconds-.09))
	pcm.resize(n*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 173
	var air := 0.
	for i in n:
		var t := float(i)/clip.mix_rate
		var f := float(i)/n
		var v := 0.
		var noise := rng.randf_range(-1.,1.)
		air = lerpf(air,noise,.35)
		match id:
			"pelota":
				v = (sin(t*(1190.-370.*t))+.4*sin(t*1572.)+.6*air)*exp(-21.*t)
			"paso", "paso_suave":
				var heel := maxf(0.,t-.061)
				v = (.78*sin(t*672.)+air)*exp(-32.*t)
				v += .83*(sin(heel*558.)+air)*exp(-28.*heel)*smoothstep(0.,.006,heel)
			"alarma":
				v = (sin(6530*t)+.6*sin(8572*t)+.25*sin(17610*t))*exp(-19.*fmod(t,.113))
			"silla":
				v = (.63*sin(930.*t)+.19*sin(1803.*t)+.8*air)*exp(-21.*t)+.37*sin(572.*t)*exp(-31.*absf(t-.115))
			"bloques":
				var note := fmod(t,.149)
				v = (sin(note*(2210.+floor(t/.149)*657.))+noise*.34)*exp(-24.*note)
			"harina":
				v = (air*2.2+.14*sin(611.*t))*sin(PI*pow(f,.38))*exp(-1.2*f)
			"bolitas":
				var tick := fmod(t,.048)
				var freq := 8400.+2600.*sin(floor(t/.048)*4.32)
				v = (.85*sin(freq*tick)+.26*sin(1.47*freq*tick)+noise*.38)*exp(-85.*tick-3.4*t)
			"detergente":
				var bubble := fmod(t,.085)
				v = (air*1.4+.43*sin(bubble*(1930.+39600.*bubble)))*exp(-4.7*t)*smoothstep(0.,.025,t)
			"alfombra":
				v = (.57*sin(t*(900.-418.*t))+air*1.36)*sin(PI*f)*exp(-2.4*t)
			"red":
				v = (sin(2120*t-1020*t*t)+air)*exp(-4.1*t)
		pcm.encode_s16(i*2,int(v*13600*(1.-smoothstep(.88,1.,f))))
	clip.data = pcm
	return clip
