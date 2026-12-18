extends Node3D
## Todo está en coordenadas del portón. El pico, las manijas y los apoyos
## comparten sus centros con el chorro y los contactos de los dedos.
const NOZZLE := Vector3(-1.90,0,2.84)
const TAP := Vector3(-1.90,0,4.69)
const TIP := NOZZLE+Vector3(.33,.82,-.06)
const TARGET := Vector3(0,.72,1.08)
const AXLE := Vector3(.073,.818,-.035)
# El puño necesita espacio para girar al lado de la boca de la lanza.
const LEVER_AXLE := AXLE + Vector3.FORWARD*.036
const PEG := Vector3(.079,0,-.13)
const REST := Vector3(.133,.76,.164)
const LENS := Vector3(-.064,1.002,.054)
const SEA := Color("#1c9591")
const INK := Color("#203956")
const GOLD := Color("#ffb33a")
const CREAM := Color("#ffedbb")
const CORAL := Color("#f84c40")
const RUBBER := Color("#67bd42")
const READY := Color("#68ff98")
const OFF := Color("#263754")
static var _models := {}
var _barrel: MeshInstance3D
var _lever: MeshInstance3D
var _wheel: MeshInstance3D
var _aim_light: StandardMaterial3D
var _tap_light: StandardMaterial3D
var _guide := OmniLight3D.new()


func _ready() -> void:
	prepare_materials()
	_part("Carretel",Vector3.ZERO)
	_barrel = _part("Lanza",TIP - TIP.direction_to(TARGET)*.31)
	_lever = _part("Palanca",NOZZLE+LEVER_AXLE)
	_wheel = _part("Volante",TAP+AXLE)
	_aim_light = _lens(NOZZLE)
	_tap_light = _lens(TAP)
	# El piloto alcanza las manos aun al dejar la linterna. El umbral
	# y la ruta del ladrón quedan fuera de ese pequeño círculo de luz.
	_guide.omni_range = 1.34
	_guide.light_energy = .42
	_guide.shadow_enabled = false
	add_child(_guide)
	pose(0.,0.,-1.)


func _part(label: String, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _models[label]
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func _lens(at: Vector3) -> StandardMaterial3D:
	var light := StandardMaterial3D.new()
	light.emission_enabled = true
	light.roughness = .19
	var pilot := _part("Piloto",at+LENS)
	pilot.name = "PilotoLanza" if at == NOZZLE else "PilotoCanilla"
	pilot.material_override = light
	return light


func _signal(lens: StandardMaterial3D, color: Color) -> void:
	if lens.albedo_color.is_equal_approx(color):
		return
	lens.albedo_color = color
	lens.emission = Color.BLACK if color == OFF else color


func grip_position(tap: bool) -> Vector3:
	return (_wheel if tap else _lever).to_global(PEG)


func brace_position(tap: bool) -> Vector3:
	return to_global((TAP if tap else NOZZLE)+REST)


func pose(aim: float, pressure: float, elapsed: float) -> void:
	if not _barrel:
		return
	# El soporte mantiene la puntería hasta que termina el chorro.
	var angle := aim*(1.-smoothstep(1.1,1.48,elapsed))
	var shake := .048*sin(elapsed*42.)*smoothstep(0.,.10,elapsed)*(1.-smoothstep(.15,.95,elapsed))
	_barrel.basis = Basis.looking_at(TARGET-TIP)*Basis(Vector3.RIGHT,-.51*(1.-angle))
	_lever.rotation.x = lerpf(-.64,.64,angle)
	_wheel.rotation.x = lerpf(-.64,.64,pressure)+shake
	_guide.visible = elapsed < 0. and pressure < 1.
	if _guide.visible:
		_guide.position = (NOZZLE if aim < 1. else TAP)+Vector3(.21,1.18,.12)
		_guide.light_color = Color("#82e4ff") if aim < 1. else Color("#ffd288")
	_signal(_aim_light,OFF if elapsed>=0. else (READY if aim>=1. else Color("#65deff")))
	_signal(_tap_light,OFF if elapsed>=0. or aim<1. else (READY if pressure>=1. else GOLD))


# El montaje fijo se dibuja de una vez. Separamos sólo las tres piezas que
# se mueven y los dos cristales. No hay nodos por vuelta, tornillo ni aro.
static func prepare_materials() -> void:
	if not _models.is_empty():
		return
	var frame := Casting.new()
	for at: Vector3 in [TAP,NOZZLE]:
		frame.turn(at,Vector3.UP,[0,.153,.023,.172,.048,.169,.071,.119,.098,.081,.18,.067,.64,.054,.71,.072,.84,.075,.889,.034,.89,0],SEA)
		frame.turn(at,Vector3.UP,[.064,.136,.082,.129,.09,.115],GOLD)
		frame.turn(at,Vector3.UP,[.64,.068,.67,.081,.713,.081,.72,.07],GOLD)
		for i in 5:
			var p := at+Vector3(.146,.05,0).rotated(Vector3.UP,TAU*i/5.)
			frame.ball(p,.015,INK)
		var axle := LEVER_AXLE if at == NOZZLE else AXLE
		frame.turn(at+axle,Vector3.RIGHT,[-.074,.049,.002,.045,.014,.032],GOLD)
		frame.tube([at+Vector3(0,.732,.02),at+Vector3(.015,.745,.139),at+REST],.024,INK)
		frame.ball(at+REST,.044,GOLD)
		frame.turn(at+LENS,Vector3.UP,[-.187,.034,-.087,.029,-.072,.066,-.023,.077,-.014,.074],INK)
		frame.turn(at+LENS,Vector3.UP,[-.046,.075,-.02,.081,-.013,.062],GOLD)
	_reel(frame)
	_soap(frame)
	_models.Carretel = frame.finish()
	var lance := Casting.new()
	lance.turn(Vector3.ZERO,Vector3.FORWARD,[-.087,0,-.08,.058,-.048,.074,.065,.074,.152,.047,.21,.052],CORAL)
	for band in [.026,.046,.066]:
		lance.turn(Vector3.FORWARD*band,Vector3.FORWARD,[-.012,.072,0,.083,.012,.072],CREAM)
	lance.ball(Vector3(.068,.035,-.046),.021,CREAM)
	lance.turn(Vector3.ZERO,Vector3.FORWARD,[.12,.062,.163,.058,.187,.065,.203,.087,.28,.092,.31,.083,.31,.054],GOLD)
	lance.turn(Vector3.ZERO,Vector3.FORWARD,[.213,.088,.224,.099,.26,.099,.271,.088],INK)
	lance.turn(Vector3.ZERO,Vector3.FORWARD,[.195,0,.21,.052,.31,.054,.304,0],INK)
	_models.Lanza = lance.finish()
	for wheel in [false,true]:
		var handle := Casting.new()
		if wheel:
			handle.hoop(Vector3.ZERO,.13,.022,CORAL)
		for i in (4 if wheel else 1):
			handle.turn(Vector3.ZERO,Vector3.FORWARD.rotated(Vector3.RIGHT,i*PI*.5),[0,.022,.129,.016],CORAL)
		handle.ball(Vector3.ZERO,.036,GOLD)
		handle.turn(PEG,Vector3.RIGHT,[-.088,.017,-.055,.024,-.046,.019,.046,.019,.052,.025,.064,.02,.067,0],CREAM)
		_models["Volante" if wheel else "Palanca"] = handle.finish()
	var glass := Casting.new()
	glass.turn(Vector3.ZERO,Vector3.UP,[-.024,.065,0,.068,.034,.059,.059,.034,.068,0],Color.WHITE)
	_models.Piloto = glass.finish()


static func _reel(frame: Casting) -> void:
	var hub := TAP+Vector3(0,.363,0)
	frame.turn(hub,Vector3.RIGHT,[0,.138,.227,.138,.238,.113,.244,.069,.255,.062,.255,0],INK)
	for x in [.03,.244]:
		frame.hoop(hub+Vector3.RIGHT*x,.206,.014,GOLD)
		for i in 5:
			frame.turn(hub+Vector3.RIGHT*x,Vector3.UP.rotated(Vector3.RIGHT,TAU*i/5.),[0,.024,.208,.013],SEA)
	frame.ball(hub+Vector3.RIGHT*.26,.04,CORAL)
	# Una misma manguera continua desde la canilla, con tres vueltas y
	# holgura en el piso antes del acople inferior de la lanza.
	var line := PackedVector3Array([TAP+Vector3(0,.681,0),TAP+Vector3(.046,.658,-.139),TAP+Vector3(.058,.534,-.175)])
	for i in 61:
		var a := TAU*i/20.
		line.append(hub+Vector3(.063+.00245*i,-.17*sin(a),-.17*cos(a)))
	line.append_array([TAP+Vector3(.225,.148,-.205),TAP+Vector3(.201,.041,-.319),
		TAP+Vector3(.02,.031,-.464),TAP+Vector3(-.204,.031,-.72),TAP+Vector3(-.183,.031,-.954),
		NOZZLE+Vector3(.046,.031,.591),NOZZLE+Vector3(-.017,.037,.391),NOZZLE+Vector3(-.142,.12,.242),
		NOZZLE+Vector3(-.171,.438,.136),NOZZLE+Vector3(-.117,.612,.034),NOZZLE+Vector3(0,.676,0)])
	frame.tube(line,.023,RUBBER,true)


static func _soap(frame: Casting) -> void:
	var bottle := NOZZLE+Vector3(.135,.229,-.06)
	frame.turn(NOZZLE,Vector3.UP,[.193,.062,.204,.126,.225,.143,.243,.12],INK)
	frame.turn(bottle,Vector3.UP,[0,0,0,.078,.02,.094,.122,.096,.189,.08,.213,.089,.24,.076,.269,.044,.288,.032],GOLD)
	frame.turn(bottle,Vector3.UP,[.065,.097,.12,.098,.182,.085],CREAM)
	frame.turn(bottle,Vector3.UP,[.266,.047,.303,.047,.311,.034,.312,0],CORAL)
	frame.tube([bottle+Vector3.UP*.305,bottle+Vector3(.007,.389,0),NOZZLE+Vector3(.04,.68,0)],.014,SEA)
	var badge := bottle+Vector3(.062,.12,-.064)
	frame.turn(badge,Vector3(1,0,-1).normalized(),[-.016,.058,.011,.054,.014,0],SEA)
	for p in [Vector3(.004,-.013,-.021),Vector3(.027,.018,.002),Vector3(.002,.023,-.022)]:
		frame.ball(badge+p,.019,CREAM)


class Casting:
	var st := SurfaceTool.new()
	var vertex_count := 0
	var last_ring := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func finish() -> ArrayMesh:
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = .37
		paint.emission_enabled = true
		paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		paint.emission = Color.WHITE
		paint.emission_energy_multiplier = .15
		st.set_material(paint)
		return st.commit()

	func ball(at: Vector3, radius: float, tint: Color) -> void:
		turn(at,Vector3.UP,[-radius,0,-.7*radius,.71*radius,0,radius,.7*radius,.71*radius,radius,0],tint,10)

	# Perfil de revolución por pares de altura y radio.
	func turn(at: Vector3, axis: Vector3, profile: Array, tint: Color, sides := 14) -> void:
		var u := axis.cross(Vector3.BACK if absf(axis.z)<.95 else Vector3.UP).normalized()
		for i in range(0,profile.size(),2):
			var a := maxi(i-2,0)
			var b := mini(i+2,profile.size()-2)
			var slope := Vector2(profile[b]-profile[a],profile[a+1]-profile[b+1]).normalized()
			_ring(at+axis*profile[i],axis,u,profile[i+1],sides,tint,i>0,slope)

	func hoop(at: Vector3, radius: float, width: float, tint: Color) -> void:
		var path := PackedVector3Array()
		for i in 25:
			path.append(at+Vector3(0,sin(TAU*i/24.),cos(TAU*i/24.))*radius)
		tube(path,width,tint)

	func tube(path: PackedVector3Array, radius: float, tint: Color, stripe := false) -> void:
		var points := PackedVector3Array()
		for i in path.size()-1:
			points.append(path[i])
			if path[i].distance_squared_to(path[i+1])>.009:
				for j in range(1,4):
					points.append(path[i].cubic_interpolate(path[i+1],path[maxi(0,i-1)],path[mini(i+2,path.size()-1)],.25*j))
		points.append(path[-1])
		var u := Vector3.RIGHT
		for i in points.size():
			var axis := points[maxi(i-1,0)].direction_to(points[mini(i+1,points.size()-1)])
			u = u.slide(axis).normalized()
			_ring(points[i],axis,u,radius,8,tint,i>0,Vector2.RIGHT,stripe)

	func _ring(at: Vector3, axis: Vector3, u: Vector3, radius: float, sides: int, tint: Color, connect_ring: bool, slope: Vector2, stripe := false) -> void:
		var start := vertex_count
		var count := 1 if radius==0. else sides
		vertex_count += count
		var v := axis.cross(u)
		for i in count:
			var a := TAU*i/sides
			var normal := u*cos(a)+v*sin(a)
			st.set_color(Color("#daf264") if stripe and i%4==0 else tint)
			st.set_normal(axis*signf(slope.y) if count==1 else normal*slope.x+axis*slope.y)
			st.add_vertex(at+normal*radius)
		if connect_ring:
			for i in sides:
				var p := start-last_ring
				if last_ring>1:
					st.add_index(p+i)
					st.add_index(start+i%count)
					st.add_index(p+(i+1)%last_ring)
				if count>1:
					st.add_index(p+(i+1)%last_ring)
					st.add_index(start+i)
					st.add_index(start+(i+1)%count)
		last_ring = count
