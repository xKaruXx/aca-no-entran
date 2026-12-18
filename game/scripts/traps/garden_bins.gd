extends Node3D
## Chapa acanalada. La caída usa el reloj de la trampa y sólo afecta al
## decorado, sin agregar cuerpos que puedan bloquear el portón.
const Casting := preload("res://scripts/traps/hose_art.gd").Casting
const SITES := [Vector3(2.27,0,.58),Vector3(2.96,0,.79)]
const H := .36
const R := .25
const LIP := .275
const GRAVITY := 9.81
const STEEL := Color("#98afbd")
const EDGE := Color("#e3ece9")
const DARK := Color("#42556c")
const PAINT := [Color("#f75b46"),Color("#2bb6a1")]
static var _shell: ArrayMesh
static var _covers: Array[ArrayMesh] = []
var _bins: Array[Bin] = []
var _elapsed := -1.
var _power := 0.


class Bin:
	var shell := MeshInstance3D.new()
	var cover := MeshInstance3D.new()
	var delay := 0.
	var tilt := 0.
	var speed := 0.
	var velocity := Vector3.ZERO
	var lean := 0.
	var lean_speed := 0.
	var heading := 0.
	var spin := 0.
	var bounces := 0


func _ready() -> void:
	if not _shell:
		_shell = _can()
		for paint: Color in PAINT:
			_covers.append(_lid(paint))
	for i in SITES.size():
		var bin := Bin.new()
		bin.shell.mesh = _shell
		bin.cover.mesh = _covers[i]
		bin.shell.name = "Tacho"+str(i)
		bin.cover.name = "Tapa"+str(i)
		for part: MeshInstance3D in [bin.shell,bin.cover]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(part)
		_bins.append(bin)
	reset_bins()


func reset_bins() -> void:
	_elapsed = -1.
	for i in _bins.size():
		var bin := _bins[i]
		bin.shell.transform = Transform3D(Basis(Vector3.UP,.02+.12*i),SITES[i]+Vector3.UP*H)
		bin.cover.transform = Transform3D(Basis.IDENTITY,SITES[i]+Vector3.UP*H*2.)
		bin.tilt = 0.
		bin.lean = 0.
		bin.spin = 0.
		bin.bounces = 0


func knock(velocity: Vector3) -> void:
	if _elapsed>=0.:
		return
	_elapsed = 0.
	_power = clampf(velocity.x/2.6,.76,1.15)
	for i in _bins.size():
		var bin := _bins[i]
		bin.delay = .082*i/_power
		bin.speed = 5.2*_power-.42*i
		# Una sale hacia el costado libre y la otra queda entre tacho y
		# pared, sin rodar por debajo de la mesa de jardín.
		bin.velocity = Vector3(-.86,0,.69) if i==0 else Vector3(.18,0,-.22)
		bin.heading = atan2(bin.velocity.x,bin.velocity.z)
		bin.spin = -bin.heading
		bin.velocity.y = 2.44+.84*_power-.25*i
		bin.lean_speed = 1.54+.1*i


func advance(delta: float) -> void:
	if _elapsed<0. or _elapsed>=2.6:
		return
	var remaining := minf(delta,2.6-_elapsed)
	while remaining>0.:
		var step := minf(remaining,1./120.)
		for i in _bins.size():
			var bin := _bins[i]
			var t := _elapsed-bin.delay
			if t+step<=0.:
				continue
			if t<=0.:
				_strike(i,-8.)
			# El labio de la tapa se despega antes de que pivote el cuerpo.
			var roll := t+step-.022
			if roll>0.:
				_tip(i,bin,roll,minf(roll,step))
			_fly(i,bin,minf(step,t+step))
		_elapsed += step
		remaining -= step


func _tip(i: int, bin: Bin, t: float, dt: float) -> void:
	if bin.speed==0.:
		return
	# Péndulo sobre la arista del pie. El centro sube al pasar el borde y
	# luego cae por su propio peso hasta que el costado toca las baldosas.
	var lever := H*sin(bin.tilt)-R*cos(bin.tilt)
	var inertia := 4.*H*H/3.+1.5*R*R
	bin.speed += GRAVITY*lever/inertia*dt
	bin.tilt += bin.speed*dt
	if bin.tilt>=PI*.5:
		bin.tilt = PI*.5
		if bin.speed>3.:
			_strike(i,-10.)
		bin.speed = -bin.speed*.24 if bin.speed>1. else 0.
	var yaw := Basis(Vector3.UP,.02+.12*i)
	var floor_height := H*cos(bin.tilt)+R*sin(bin.tilt)
	var forward := H*sin(bin.tilt)+R*(1.-cos(bin.tilt))
	var slide := .09*_power*(1.-exp(-9.*t))
	bin.shell.basis = yaw*Basis(Vector3.RIGHT,bin.tilt)
	bin.shell.position = SITES[i]+yaw.z*forward+Vector3(slide,floor_height,0.)


func _fly(i: int, bin: Bin, dt: float) -> void:
	if bin.bounces>=2 and bin.lean_speed==0.:
		return
	# Vuelo libre, dos rebotes con pérdida de energía y bamboleo del aro.
	if bin.bounces>=2:
		bin.lean_speed -= signf(bin.lean)*GRAVITY*cos(bin.lean)/LIP*dt
	var pitch := bin.lean+bin.lean_speed*dt
	if pitch*bin.lean<0.:
		bin.lean_speed *= .46
		if absf(bin.lean_speed)<.51:
			bin.lean_speed = 0.
			pitch = 0.
	bin.lean = pitch
	var speed := Vector2(bin.velocity.x,bin.velocity.z).length()
	bin.spin += (speed/LIP if bin.bounces>0 else 8.6-1.1*i)*dt
	bin.cover.basis = Basis(Vector3.UP,bin.heading)*Basis(Vector3.BACK,-pitch)*Basis(Vector3.UP,bin.spin)
	var height := LIP*absf(sin(pitch))+.034*cos(pitch)
	var point := bin.cover.position
	point += bin.velocity*dt
	if bin.bounces<2:
		bin.velocity.y -= GRAVITY*dt
		if point.y<=height:
			_strike(i,-13.-5.*bin.bounces,true)
			bin.bounces += 1
			bin.lean_speed = -.91
			bin.velocity.y *= -.31
			point.y = height
	if bin.bounces>0:
		bin.velocity.z *= exp(-4.7*dt)
		bin.velocity.x *= exp(-4.7*dt)
	if bin.bounces>=2:
		point.y = height
	bin.cover.position = point


func _strike(i: int, gain: float, lid := false) -> void:
	# El borde de la tapa suena más agudo y, al rodar, se aleja del cuerpo.
	var part := _bins[i].cover if lid else _bins[i].shell
	var pitch := (.88+.27*i) * (1.17 if lid else 1.)
	Sfx.play_at("bin",part.global_position,gain,pitch,11.)


static func _metal(model: Casting) -> ArrayMesh:
	var mesh := model.finish()
	var mat := mesh.surface_get_material(0) as StandardMaterial3D
	mat.metallic = .39
	mat.roughness = .32
	mat.emission_energy_multiplier = .085
	return mesh


static func _can() -> ArrayMesh:
	var model := Casting.new()
	model.turn(Vector3.ZERO,Vector3.UP,[-H,0,-H,.233,-.35,R,-.325,R,-.31,.228,.31,.228,.33,R,.35,R,H,.233,H,.216],STEEL,24)
	model.turn(Vector3.ZERO,Vector3.UP,[H,.216,.34,.212,-.328,.212,-.328,0],DARK,24)
	for i in 12:
		var p := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/12.)*.224
		model.turn(p,Vector3.UP,[-.258,0,-.239,.012,.173,.012,.193,0],EDGE,6)
	for h in [-.284,.233,.291]:
		model.turn(Vector3.UP*h,Vector3.UP,[-.012,.227,0,.242,.012,.227],EDGE,24)
	for side in [-1.,1.]:
		var hand := Vector3(.229*side,.207,0.)
		model.tube([hand+Vector3(0,0,.086),hand+Vector3(.049*side,-.052,.08),
			hand+Vector3(.057*side,-.089,.051),hand+Vector3(.057*side,-.089,-.051),
			hand+Vector3(.049*side,-.052,-.08),hand+Vector3(0,0,-.086)],.013,DARK)
	return _metal(model)


static func _lid(paint: Color) -> ArrayMesh:
	var model := Casting.new()
	model.turn(Vector3.ZERO,Vector3.UP,[.02,0,.02,.194,.009,.254,-.034,.257,-.034,.272,.019,.272,.039,.248,.048,.207,.073,.183,.078,.128,.069,.107,.07,0],STEEL,24)
	model.turn(Vector3.ZERO,Vector3.UP,[-.032,LIP,.013,LIP,.032,.255],paint,24)
	model.tube([Vector3(-.09,.06,0),Vector3(-.084,.129,0),Vector3(-.058,.14,0),
		Vector3(.058,.14,0),Vector3(.084,.129,0),Vector3(.09,.06,0)],.017,DARK)
	model.turn(Vector3.UP*.14,Vector3.RIGHT,[-.058,.018,-.05,.023,.05,.023,.058,.018],paint)
	return _metal(model)
