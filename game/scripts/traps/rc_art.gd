extends Node3D
## Versión equipada del AutoRC de la casa. El conductor lleva el reloj de
## todas las piezas, incluso al frenar, parar la partida o agotar las pilas.
const Casting := preload("res://scripts/traps/tool_mesh.gd")
const MUZZLE := Vector3(0.,.456,-.26)
const RADIUS := .111
const RUBY := Color("#eb4034")
const DARK_RED := Color("#a71f32")
const GOLD := Color("#ffb633")
const CREAM := Color("#ffedb9")
const INK := Color("#272336")
const TEAL := Color("#13b5bd")
const GLASS := Color("#31506b")
const STEEL := Color("#abbdc9")
static var _parts := {}
var _shell: MeshInstance3D
var _wheels: Array[MeshInstance3D] = []
var _antenna: MeshInstance3D
var _bell: MeshInstance3D
var _barrel: MeshInstance3D
var _lamps: MeshInstance3D
var _beam := SpotLight3D.new()
var _spin := 0.
var _steering := 0.
var _lag_speed := 0.
var _clock := 0.
var _blast := 0.
var _beep := 0.


func _ready() -> void:
	prepare_materials()
	_shell = _piece(self,"Chasis",Vector3.ZERO)
	_barrel = _piece(_shell,"Lanza",MUZZLE)
	_bell = _piece(_shell,"Bocina",Vector3(.108,.322,-.216))
	_antenna = _piece(_shell,"Antena",Vector3(-.106,.248,.289))
	for z in [-.228,.228]:
		for x in [-.21,.21]:
			_wheels.append(_piece(self,"Rueda",Vector3(x,RADIUS,z)))
	_lamps = _piece(_shell,"Faros",Vector3.ZERO)
	# Los dos cristales comparten un haz corto recortado por las paredes.
	_beam.name = "Haz"
	# Origen dentro de la esfera del parachoques para no atravesar un tabique.
	_beam.position = Vector3(0,.187,-.249)
	_beam.rotation.x = -.24
	_beam.light_color = Color("#ffe19d")
	_beam.spot_range = 2.65
	_beam.spot_angle = 33.
	_beam.spot_attenuation = .83
	_beam.shadow_enabled = true
	_shell.add_child(_beam)
	preload("res://scripts/world/home_furniture.gd").contact(self,Vector3.ZERO,Vector2(.66,.92))
	animate(0.,0.,0.,false,0.)


func _piece(parent: Node3D, label: String, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.position = at
	part.mesh = _parts[label]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part,true)
	return part


func horn() -> void:
	_beep = .38


func fire() -> void:
	_blast = .32


func animate(delta: float, speed: float, steer: float, powered: bool, charge: float) -> void:
	if not _shell:
		return
	# Al soltar la emisora puede ser el último cuadro antes de estacionar.
	if not powered:
		_blast = 0.
		_beep = 0.
		_lag_speed = 0.
		_steering = 0.
	_clock = fmod(_clock+delta,TAU)
	_blast = maxf(0.,_blast-delta)
	_beep = maxf(0.,_beep-delta)
	_steering = lerpf(_steering,clampf(steer,-1.,1.),1.-exp(-14.*delta))
	_spin = fmod(_spin-speed*delta/RADIUS,TAU)
	for wheel in _wheels:
		var yaw := -.38*_steering if wheel.position.z<0. else 0.
		wheel.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,_spin)
		if wheel.position.x < 0.:
			wheel.basis *= Basis(Vector3.UP,PI)
	_lag_speed = lerpf(_lag_speed,speed,1.-exp(-8.*delta))
	var accel := clampf((speed-_lag_speed)*.35,-1.,1.)
	var turn := _steering*speed*.25
	var roll := sin(_spin*2.)*absf(speed)*.25
	# Primero retrocede la lanza, después se comprime la suspensión trasera.
	var recoil := smoothstep(.0,.29,_blast)*(1.-smoothstep(.267,.32,_blast))
	_barrel.position.z = MUZZLE.z+.075*recoil
	_shell.rotation.x = .048*accel + .003*roll + .052*recoil
	_shell.rotation.z = .046*turn
	_shell.position.y = .003*roll - .009*recoil
	var pulse := absf(sin(_beep*TAU/.38))*smoothstep(0.,.17,_beep)
	_bell.scale = Vector3(1.+.29*pulse,1.+.29*pulse,1.-.18*pulse)
	_bell.rotation.x = .19*pulse
	_antenna.rotation.x = .14+.31*accel+.04*roll+.08*pulse
	_antenna.rotation.z = .33*turn+.031*sin(_clock*13.)*absf(speed)
	var on := powered and charge > 0.
	var dim := 1. if charge > .18 else .65+.32*sin(_clock*15.)
	var energy := dim*(1.+.42*pulse) if on else 0.
	_beam.visible = on
	_beam.light_energy = 2.1*energy
	_lamps.set_instance_shader_parameter("light",1.06*energy)


static func prepare_materials() -> void:
	if not _parts.is_empty():
		return
	var car := Casting.new()
	var lights := Casting.new()
	# Altura, semiancho, semilargo y corrimiento hacia la cola.
	_panel(car,INK,[[.065,.13,.29,0],[.084,.156,.33,0],[.136,.154,.33,0]])
	_panel(car,RUBY,[[.092,.158,.314,0],[.108,.171,.353,0],[.149,.178,.363,0],
		[.207,.18,.358,0],[.235,.173,.341,.004],[.25,.153,.305,.008],[.253,.001,.001,.008]])
	_panel(car,CREAM,[[.133,.179,.363,0],[.15,.18,.366,0]])
	_panel(car,GLASS,[[.243,.15,.208,.038],[.262,.158,.197,.035],
		[.345,.135,.14,.043],[.357,.123,.132,.044]])
	_panel(car,RUBY,[[.338,.141,.147,.044],[.349,.149,.151,.044],
		[.366,.144,.14,.044],[.379,.105,.112,.044],[.382,.001,.001,.044]])
	for side: float in [-1.,1.]:
		var axis := Vector3.RIGHT*side
		var lamp := Vector3(side*.109,.201,-.345)
		car.turn(lamp,Vector3.FORWARD,[-.031,.046,.008,.052,.02,.049,.022,.039],GOLD)
		lights.turn(lamp,Vector3.FORWARD,[.018,.043,.028,.039,.036,.026,.039,0],Color("#ffe294"))
		var tail := Vector3(side*.107,.196,.342)
		car.turn(tail,Vector3.BACK,[-.025,.031,.011,.037,.018,.033],INK)
		lights.turn(tail,Vector3.BACK,[.011,.032,.023,.03,.029,0],Color("#ff3726"))
		# Parantes, número de carrera y centros de los ejes.
		for z in [-.128,.047,.194]:
			car.tube([Vector3(.154*side,.246,z),Vector3(.134*side,.351,.041+.7*(z-.041))],.011,RUBY)
		var badge := Vector3(.179*side,.175,0)
		car.turn(badge,axis,[-.012,.073,.003,.074,.008,.067,.008,0],CREAM,22)
		car.turn(badge,axis,[.004,.059,.01,.059,.012,0],TEAL,21)
		var two := PackedVector3Array()
		for p: Vector2 in [Vector2(21,15),Vector2(17,28),Vector2(0,34),Vector2(-19,28),
				Vector2(-23,11),Vector2(-14,-3),Vector2(22,-31),Vector2(-25,-31)]:
			two.append(badge+Vector3(side*.014,p.y*.001,side*p.x*.001))
		car.tube(two,.009,CREAM)
		for z in [-.228,.228]:
			car.turn(Vector3(0,RADIUS,z),axis,[.11,.035,.202,.032],INK,8)
	for z in [-1.,1.]:
		car.tube([Vector3(-.161,.116,.32*z),Vector3(-.133,.117,.363*z),
			Vector3(0,.119,.38*z),Vector3(.133,.117,.363*z),Vector3(.161,.116,.32*z)],.022,STEEL)
	car.tube([Vector3(-.066,.209,-.36),Vector3(-.044,.19,-.36),Vector3(0,.182,-.36),
		Vector3(.044,.19,-.36),Vector3(.066,.209,-.36)],.01,INK)
	car.turn(Vector3.ZERO,Vector3.UP,[.365,.086,.401,.088,.43,.063],INK)
	car.turn(Vector3.ZERO,Vector3.UP,[.388,.091,.405,.091],GOLD)
	_parts.Chasis = car.finish()
	_parts.Faros = lights.finish()
	_parts.Rueda = _wheel()
	_accessories()
	_paint()


static func _paint() -> void:
	# La luz residual sigue el color de cada vértice. Así se distingue la
	# trompa de la cola aun en el apagón, con un único material por pieza.
	var shader := Shader.new()
	shader.code = """shader_type spatial;
	instance uniform float light = 0.;
	uniform float roughness = .39;
	void vertex() {
		if (!OUTPUT_IS_SRGB) COLOR.rgb = pow(COLOR.rgb,vec3(2.2));
	}
	void fragment() {
		float facing = clamp(dot(VIEW,NORMAL),0.,1.);
		float shade = mix(.69,1.,sqrt(facing));
		ALBEDO = COLOR.rgb * shade;
		ROUGHNESS = roughness;
		EMISSION = ALBEDO * (.083 + light);
	}"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	var rubber := paint.duplicate() as ShaderMaterial
	rubber.set_shader_parameter("roughness",.67)
	for part in _parts:
		_parts[part].surface_set_material(0,rubber if part=="Rueda" else paint)


# Secciones superelípticas con bordes redondeados para la carrocería y el vidrio.
static func _panel(frame: Casting, tint: Color, profile: Array) -> void:
	const N := 24
	var rings: Array[PackedVector3Array] = []
	for row in profile:
		var ring := PackedVector3Array()
		for i in N:
			var a := TAU*i/N
			var x := signf(sin(a))*pow(absf(sin(a)),.44)
			var z := signf(cos(a))*pow(absf(cos(a)),.44)
			ring.append(Vector3(x*row[1],row[0],z*row[2]+row[3]))
		rings.append(ring)
	for j in rings.size():
		var ring := rings[j]
		var first := frame.vertex_count
		for i in N:
			var along := rings[mini(j+1,rings.size()-1)][i]-rings[maxi(0,j-1)][i]
			var across := ring[(i+1)%N]-ring[i-1]
			frame.st.set_normal(across.cross(along).normalized())
			frame.st.set_color(tint)
			frame.st.add_vertex(ring[i])
			if j>0:
				var a := first+i
				var b := first+(i+1)%N
				for index in [a-N,a,b-N,b-N,a,b]:
					frame.st.add_index(index)
		frame.vertex_count += N


static func _wheel() -> ArrayMesh:
	var wheel := Casting.new()
	wheel.turn(Vector3.ZERO,Vector3.RIGHT,[-.045,0,-.045,.084,-.038,.102,-.024,.109,
		0.,.11,.029,.109,.044,.099,.049,.083,.047,.066],INK,24)
	for i in 14:
		var axis := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/14.)
		var at := axis*.104
		wheel.turn(at,Vector3.RIGHT,[-.038,.004,-.023,.007,.024,.007,.038,.004],Color("#3c384a"),6)
	wheel.turn(Vector3.ZERO,Vector3.RIGHT,[.032,.069,.047,.075,.052,.071,.05,.057,.041,.054],GOLD,20)
	wheel.turn(Vector3.ZERO,Vector3.RIGHT,[.037,.06,.039,0],DARK_RED,16)
	for i in 5:
		var axis := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/5.)
		wheel.turn(Vector3(.045,0,0),axis,[.01,.012,.061,.008],GOLD,7)
	wheel.turn(Vector3.ZERO,Vector3.RIGHT,[.033,.027,.053,.029,.06,.022,.062,0],CREAM)
	return wheel.finish()


static func _accessories() -> void:
	var aerial := Casting.new()
	aerial.turn(Vector3.ZERO,Vector3.UP,[-.027,.019,.015,.023,.034,.014,.34,.006],INK,9)
	aerial.turn(Vector3.ZERO,Vector3.UP,[.25,.009,.354,.008],STEEL,8)
	aerial.ball(Vector3.UP*.363,.032,GOLD)
	_parts.Antena = aerial.finish()
	var bell := Casting.new()
	bell.turn(Vector3.ZERO,Vector3.FORWARD,[-.069,0,-.063,.026,-.032,.034,0,.02,.028,.014],DARK_RED)
	bell.turn(Vector3.ZERO,Vector3.FORWARD,[0,.022,.047,.013,.071,.021,.096,.05,.109,.057,
		.115,.051,.088,.026,.065,.012],GOLD)
	bell.turn(Vector3.ZERO,Vector3.FORWARD,[.07,.018,.072,0],INK)
	bell.turn(Vector3.ZERO,Vector3.DOWN,[0,.012,.09,.017],GOLD,9)
	_parts.Bocina = bell.finish()
	var nozzle := Casting.new()
	nozzle.turn(Vector3.ZERO,Vector3.FORWARD,[-.46,0,-.447,.041,-.412,.071,-.39,.078,-.18,.078,-.145,.06,-.1,.047],TEAL,18)
	for z in [.19,.225,.39]:
		nozzle.turn(Vector3.BACK*z,Vector3.FORWARD,[-.009,.076,0,.085,.012,.076],CREAM)
	nozzle.turn(Vector3.ZERO,Vector3.FORWARD,[-.156,.062,-.114,.067,-.06,.061,-.035,.074,-.009,.073,0,.061,0,.045],GOLD,18)
	nozzle.turn(Vector3.ZERO,Vector3.FORWARD,[-.075,.063,-.04,.072],RUBY,18)
	nozzle.turn(Vector3.ZERO,Vector3.FORWARD,[0,.045,-.041,.038,-.046,0],INK,18)
	for side in [-1.,1.]:
		for p: Vector3 in [Vector3(.073,-.012,.33),Vector3(.074,.015,.296),Vector3(.065,.041,.351)]:
			nozzle.ball(Vector3(p.x*side,p.y,p.z),.019,CREAM)
	_parts.Lanza = nozzle.finish()
