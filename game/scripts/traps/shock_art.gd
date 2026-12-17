extends Node3D
## El charco y la pila comparten geometría. Cada montaje tiene su propio reloj.
const WATER := preload("res://shaders/shock_pool.gdshader")
const ENAMEL := preload("res://shaders/shock_cell.gdshader")
static var _disk: PlaneMesh
static var _toy: ArrayMesh
static var _chime: AudioStreamWAV
var _water: MeshInstance3D
var _cell: MeshInstance3D
var _age := 0.
var _voice: AudioStreamPlayer


static func prepare_materials() -> void:
	if _disk:
		return
	_disk = PlaneMesh.new()
	_disk.size = Vector2(1.66,1.66)
	var film := ShaderMaterial.new()
	film.shader = WATER
	_disk.material = film
	_toy = _turn_cell()
	_chime = _jingle()
	if DisplayServer.get_name()!="headless":
		WATER.get_rid()
		ENAMEL.get_rid()
		_disk.get_rid()
		_toy.get_rid()


func _ready() -> void:
	prepare_materials()
	_water = MeshInstance3D.new()
	_water.name = "Ondas"
	_water.mesh = _disk
	_water.position.y = .023
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)
	set_process(false)


func show_state(age: float, remaining: float, armed: bool, charge: float) -> void:
	_age = age
	var amount := 1. if armed else clampf(charge,0.,1.)
	var moisture := smoothstep(0.,.9,remaining)*smoothstep(0.,.33,age)
	_water.set_instance_shader_parameter("state",Vector4(age,amount,-1.,moisture))
	if amount>0. and not _cell:
		_cell = MeshInstance3D.new()
		_cell.name = "Pila"
		_cell.mesh = _toy
		_cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_cell)
	if _cell:
		# La etiqueta mira a la cámara después del último rebote.
		var fall := smoothstep(.18,.82,amount)
		var bounce := maxf(0.,sin(PI*(amount-.82)/.18)) if amount>.82 else 0.
		_place_cell(smoothstep(.0,.25,amount)*smoothstep(0.,.48,remaining),
				.48*(1.-fall)+.047*bounce, 2.8*(fall-1.)+.26*bounce)


func _place_cell(size: float, lift: float, roll: float) -> void:
	_cell.visible = size>.01
	if not _cell.visible:
		return
	var orientation := Basis(Vector3.UP,.56)*Basis(Vector3.RIGHT,-.61+roll)
	_cell.transform = Transform3D(orientation.scaled(Vector3.ONE*size),
			Vector3(.32,.023+.084*size+lift,-.12))


func discharge() -> void:
	fade_hit(0.)
	if AudioServer.get_driver_name()=="Dummy":
		return
	var distance := 11.
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if InputRouter.is_character_controlled(twin.character_id):
			distance = minf(distance,global_position.distance_to(twin.global_position))
	if InputRouter.is_character_controlled("tiimo"):
		var dog := get_tree().get_first_node_in_group("tiimo") as Node3D
		if dog:
			distance = minf(distance,global_position.distance_to(dog.global_position))
	if distance>=11.:
		return
	_voice = AudioStreamPlayer.new()
	if AudioServer.get_bus_index("SFX")>=0:
		_voice.bus = "SFX"
	_voice.stream = _chime
	_voice.volume_db = -7. + linear_to_db(maxf(.0001,1.-smoothstep(1.,11.,distance)))
	add_child(_voice)
	_voice.finished.connect(set_process.bind(false))
	_voice.play()
	set_process(true)


func _process(_delta: float) -> void:
	_voice.stream_paused = GameState.is_notebook_open


func fade_hit(seconds: float) -> void:
	var fade := 1.-smoothstep(.23,.97,seconds)
	_water.set_instance_shader_parameter("state",Vector4(_age+seconds,1.-smoothstep(.0,.48,seconds),seconds,fade))
	if _cell:
		var arc := clampf(seconds/.47,0.,1.)
		_place_cell(1.-smoothstep(.31,.65,seconds),1.1*arc*(1.-arc),TAU*arc)


# Perfil de revolución de una única pieza con aros, bordes redondeados y botón.
static func _turn_cell() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for ring in [Vector2(-.167,0), Vector2(-.167,.055), Vector2(-.161,.074),
			Vector2(-.15,.082), Vector2(-.141,.082), Vector2(-.133,.078),
			Vector2(.094,.078), Vector2(.104,.084), Vector2(.138,.084),
			Vector2(.15,.079), Vector2(.155,.067), Vector2(.155,.036),
			Vector2(.168,.036), Vector2(.174,.027), Vector2(.174,0)]:
		var row := PackedVector3Array()
		for i in 24:
			var a := TAU*i/24.
			row.append(Vector3(ring.x,ring.y*sin(a),ring.y*cos(a)))
		if not previous.is_empty():
			for i in 24:
				var j := (i+1)%24
				if previous[i]!=previous[j]:
					for v in [previous[i],previous[j],row[i]]:
						st.add_vertex(v)
				if row[i]!=row[j]:
					for v in [row[i],previous[j],row[j]]:
						st.add_vertex(v)
		previous = row
	st.generate_normals()
	st.index()
	var paint := ShaderMaterial.new()
	paint.shader = ENAMEL
	st.set_material(paint)
	return st.commit()


# Chasquido de resorte y dos notas de campanita. Sin tocar el azar de la partida.
static func _jingle() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 16000
	var pcm := PackedByteArray()
	var samples := int(clip.mix_rate*.59)
	pcm.resize(samples*2)
	for i in samples:
		var t := float(i)/clip.mix_rate
		var ping := maxf(0.,t-.105)
		var pop := maxf(0.,t-.178)
		var spring := TAU*(170.*t+34.*(1.-exp(-28.*t)))
		var sound := sin(spring+2.2*sin(3.*spring))*exp(-14.*t)*.71
		sound += .47*sin(TAU*659.*ping)*exp(-13.*ping)
		sound += .54*sin(TAU*988.*pop)*exp(-10.*pop)
		var envelope := smoothstep(0.,.002,t)*(1.-smoothstep(.48,.59,t))
		pcm.encode_s16(i*2,int(28000.*tanh(sound)*envelope))
	clip.data = pcm
	return clip
