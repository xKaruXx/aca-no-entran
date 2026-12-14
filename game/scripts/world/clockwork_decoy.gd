extends InteractiveRadio
## Un juguete de cuerda sigue funcionando en el apagón. Comparte el alcance
## del brazo y la reserva de la radio. El ruido llega DESPUÉS de soltar la llave.
const ART := preload("res://scripts/world/home_furniture.gd")
const DELAY := 3.
const DURATION := 1.65
const REST := 18.
# Eje local, pieza móvil, pivote de la pieza, nombre y radio del sonido.
const SPECS := {
	"RelojPie": [Vector3(-.166,.871,.359),"Pendulo",Vector3.ZERO,"LURE_CLOCK",9.],
	"Pato": [Vector3(0,.647,.486),"Pato",Vector3.ZERO,"LURE_DUCK",6.],
	"Gramofono": [Vector3(0,.141,.276),"Vinilo",Vector3(0,.251,0),"LURE_DISC",8.],
	"CajitaMusical": [Vector3(0,.157,.202),"Cisne",Vector3(0,.271,0),"LURE_SWAN",6.],
	"Despertador": [Vector3(0,.291,.16),"Campanas",Vector3(0,.485,0),"LURE_CLOCK",9.],
	"Minutero": [Vector3(0,.102,.183),"TapaTomate",Vector3(0,.191,0),"LURE_TIMER",7.],
	"RobotTambor": [Vector3(0,.305,.344),"BrazoIzq",Vector3(-.214,.482,0),"LURE_BOT",8.],
	"Compresor": [Vector3(0,.739,.338),"AgujaPresion",Vector3(0,1.168,.011),"",9.],
	"Nido": [Vector3(0,.762,.16),"Carillon",Vector3(0,1.363,0),"LURE_CHIME",8.]
}

static var _clips := {}
var device: String
var movement: Node3D
var arm: Node3D
var _timer := 0.
var _sound := AudioStreamPlayer.new()
var _glint: MeshInstance3D
var _turn := 0.
var _wound_by := ""


func mount(base: Node3D, model: String, at:=Vector3.ZERO, existing: Node3D=null) -> void:
	device = model
	var spec: Array = SPECS[model]
	var prop := base if existing else ART.spawn(base,model,at)
	movement = existing if existing else ART.spawn(prop,spec[1],spec[2])
	if model == "RobotTambor":
		arm = ART.spawn(prop,"BrazoDer",Vector3(.214,.482,0))
	dial = ART.spawn(prop,"Volante" if model=="Compresor" else "LlaveCuerda",spec[0])
	if device == "Pato": dial.scale = Vector3.ONE*.68
	# Centro de interacción al nivel del piso, incluso si el aparato está sobre una mesa.
	position = at + spec[0]
	prompt_offset = Vector3.UP*(position.y+.46)
	position.y = 0.
	interact_radius = 1.21
	name = "Cuerda"+device
	var dot := QuadMesh.new()
	dot.size = Vector2(.196,.196)
	var glint := ShaderMaterial.new()
	glint.shader = preload("res://shaders/pickup_glint.gdshader")
	glint.set_shader_parameter("tint",Color("#ffc56c"))
	_glint = MeshInstance3D.new()
	_glint.mesh = dot
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint.material_override = glint
	_glint.position = Vector3(0,.064,.108)
	dial.add_child(_glint)
	add_child(_sound)
	base.add_child(self)
	add_to_group("clockwork")
	_decoy_radius = spec[4]


func can_interact(actor: BaseCharacter) -> bool:
	if not super.can_interact(actor) or actor.is_carrying_chair: return false
	var p := to_local(actor.global_position)
	return p.z>.07 and p.z<1.21 and absf(p.x)<.78


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_VALVE") if device=="Compresor" else tr("PROMPT_WIND") % tr(SPECS[device][3])


func grip_position() -> Vector3:
	var crank := Vector3(0,.144,.095) if device=="Compresor" else Vector3(.046,0,.068)
	return dial.to_global(crank)


func update_use(actor: BaseCharacter, progress: float) -> void:
	if not can_interact(actor): return
	var previous := dial.rotation.z
	super.update_use(actor,progress)
	if progress < .38: dial.rotation.z = move_toward(previous,0.,.18)
	_glint.hide()


func cancel_use(actor: BaseCharacter) -> void:
	if _operator != actor: return
	if _timer > 0.:
		_operator = null
	else:
		super.cancel_use(actor)
		_glint.show()


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor): return false
	_cooldown_remaining = REST
	_wound_by = actor.character_id
	_timer = DELAY
	_turn = dial.rotation.z
	_glint.hide()
	EventBus.onomatopoeia_requested.emit("ONOM_TICK",get_prompt_world_pos(),Color("#fdce75"))
	EventBus.interactable_used.emit("clockwork",name,global_position)
	return true


func _process(delta: float) -> void:
	if _cooldown_remaining <= 0. or GameState.is_notebook_open: return
	_cooldown_remaining = maxf(0.,_cooldown_remaining-delta)
	if _cooldown_remaining <= 0.: _glint.show()
	if _timer>0.:
		_timer = maxf(0.,_timer-delta)
		dial.rotation.z = _turn*_timer/DELAY
		if device=="Compresor": movement.rotation.z = lerpf(1.12,-1.12,1.-_timer/DELAY)
		if device=="Minutero": movement.rotation.y = _timer*1.5
		if _timer<=0.:
			_active_remaining = DURATION
			_ring()
	elif _active_remaining>0.:
		_active_remaining = maxf(0.,_active_remaining-delta)
		_animate(1.-_active_remaining/DURATION)


func _animate(f: float) -> void:
	var spin := TAU*smoothstep(0.,1.,f)
	var fade := 1.-smoothstep(.63,1.,f)
	match device:
		"Pato": movement.position.x = .131*sin(14.*f)*fade
		"RelojPie": movement.rotation.z = .31*sin(24.*f)*fade
		"Compresor": movement.rotation.z = lerpf(-1.12,1.12,smoothstep(0.,.72,f))+.19*sin(75.*f)*fade
		"Gramofono": movement.rotation.y = -2.*spin
		"CajitaMusical": movement.rotation.y = spin
		"Minutero","Nido": movement.rotation.y = sin(32.*f)*fade*(.69 if device=="Nido" else .18)
		"RobotTambor":
			movement.rotation.x = -.59*absf(sin(PI*6.*f))*fade
			arm.rotation.x = -.59*absf(cos(PI*6.*f))*smoothstep(0.,.06,f)*fade
		"Despertador": movement.rotation.z = sin(82.*f)*.116*fade


func reset_interactable() -> void:
	super.reset_interactable()
	_wound_by = ""
	_timer = 0.
	_animate(1.)
	_sound.stop()
	_glint.show()


func _ring() -> void:
	# El punto de investigación queda por delante del mueble, en la zona transitable.
	EventBus.decoy_noise_emitted.emit(to_global(Vector3.BACK*.55),_decoy_radius,_wound_by)
	var key: String = {"Pato":"ONOM_DUCK","Compresor":"ONOM_STEAM","RobotTambor":"ONOM_DRUM","Gramofono":"ONOM_MUSIC","CajitaMusical":"ONOM_MUSIC"}.get(device,"ONOM_CHIME")
	EventBus.onomatopoeia_requested.emit(key,get_prompt_world_pos(),Color("#fdce75"))
	var distance := INF
	for twin in get_tree().get_nodes_in_group("twins"):
		distance = minf(distance,global_position.distance_to(twin.global_position))
	if distance>17.: return
	if not _clips.has(device): _clips[device] = _voice()
	_sound.volume_db = -8.-.85*distance
	_sound.stream = _clips[device]
	if DisplayServer.get_name() != "headless":
		_sound.play()


# Muestra mono corta por instrumento, compartida por todas sus instancias.
func _voice() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 16000
	var pcm := PackedByteArray()
	var count := int(clip.mix_rate*DURATION)
	pcm.resize(count*2)
	var notes := [392.,494.,587.,784.,659.,587.]
	var rng := RandomNumberGenerator.new()
	rng.seed = 502
	var step := DURATION/6.
	if device in ["Despertador","Minutero"]: step *= .36
	if device == "RobotTambor": step *= .5
	var hiss := 0.
	for i in count:
		var t := float(i)/clip.mix_rate
		var age := fmod(t,step)
		var k := int(t/step)%notes.size()
		var v := 0.
		match device:
			"Pato":
				var a := age*(2230.+1310.*sin(12.*age))
				v = (.48*sin(a)+.26*sin(2.*a)+.19*sin(5.*a))*exp(-9.*age)
			"Compresor":
				hiss = lerpf(hiss,rng.randf_range(-1.,1.),.48)
				v = (.86*hiss+.28*sin(4310.*t+26.*sin(t*23.)))*exp(-1.47*t)
			"RobotTambor":
				v = (.63*sin(age*(1060.-2230.*age))+.24*rng.randf_range(-1.,1.))*exp(-27.*age)
			_:
				var note: float = notes[k]
				if device=="Gramofono": note *= .5
				if device=="RelojPie": note = 292.+123.*(k%2)
				if device=="Nido": note *= 2.
				if device in ["Despertador","Minutero"]: note = (812. if device=="Despertador" else 1160.)+128.*(k%2)
				var a := age*note*TAU
				v = .44*(sin(a)+.39*sin(a*2.03)+.22*sin(a*3.91))*exp(-4.*age/step)
		pcm.encode_s16(i*2,int(26700.*v*smoothstep(0.,.003,age)*(1.-smoothstep(1.27,DURATION,t))))
	clip.data = pcm
	return clip
