extends RefCounted
## Las tres mallas llevan pesos de la cabeza. Las claves se mezclan después
## de armar la expresión y no dependen del orden de huesos en el GLB.
const MODEL := preload("res://assets/models/faces/tiimo.glb")

var _body: MeshInstance3D
var _mouth: MeshInstance3D
var _lids: MeshInstance3D
var _pant := 0.


func bind(sk: Skeleton3D) -> void:
	_body = sk.get_node_or_null("Tiimo")
	_mouth = sk.get_node_or_null("Fauces")
	_lids = sk.get_node_or_null("Parpados")


func reset() -> void:
	_pant = 0.
	pose(0., 0., 0., 0., 0.)


static func blink_at(t: float) -> float:
	# Dos intervalos distintos. Baja rápido y vuelve a abrir con más calma.
	var phase := fposmod(t, 6.47)
	var dt := phase-(1.13 if phase<3.02 else 4.91)
	return 1.-smoothstep(.018, .082 if dt<0. else .14, absf(dt))


func live(delta: float, time: float, pace: float, bark: float, alert: float, grip: float, food: bool) -> void:
	# Al parar continúa jadeando unos instantes. Para atender agacha la lengua.
	_pant = move_toward(_pant, pace, delta*(3.2 if pace>_pant else .83))
	var breath := (.79+.14*sin(12.*time))*_pant*(1.-alert)
	var open := maxf(bark, breath)
	var tongue := _pant*(.82+.14*sin(12.*time-.52))*(1.-bark)*(1.-grip)
	var mood := .65*_pant + .62*alert - bark - grip
	if food:
		open = .24+.21*sin(17.*time)
		tongue = 0.
		mood = .44
	open = lerpf(open, .39+.037*sin(14.*time), grip)
	var blink := maxf(blink_at(time), .35*bark)
	pose(open, blink, tongue, mood, sin(time*2.3+.32)*.58*(1.-pace)*(1.-grip))


func pose(opening: float, blink: float, tongue: float, expression: float, gaze: float) -> void:
	if not (_body and _mouth and _lids):
		return
	var jaw := clampf(opening, 0., 1.)
	var lid := clampf(blink, 0., 1.)
	var mood := clampf(expression, -1., 1.)
	var out := clampf(tongue, 0., 1.) * smoothstep(.25, .72, jaw)
	_body.set(&"blend_shapes/Mandibula", jaw)
	_body.set(&"blend_shapes/Mirada", clampf(gaze, -1., 1.))
	_body.set(&"blend_shapes/Gesto", mood)
	_mouth.set(&"blend_shapes/Mandibula", jaw)
	_mouth.set(&"blend_shapes/Lengua", out)
	_mouth.set(&"blend_shapes/Alzar", 4.*out*(1.-out))
	_mouth.set(&"blend_shapes/LamidaX", 0.)
	_mouth.set(&"blend_shapes/LamidaY", 0.)
	_mouth.set(&"blend_shapes/LamidaZ", 0.)
	_lids.set(&"blend_shapes/Cierre", lid)
	_lids.set(&"blend_shapes/Curva", 4.*lid*(1.-lid))
	_lids.set(&"blend_shapes/Gesto", mood)
	_lids.set(&"blend_shapes/Alerta", maxf(0., -mood)*(1.-lid))


func lick(goal: Vector3, extension: float) -> void:
	# Punta en reposo y recorrido en metros definidos en tiimo_blender.py.
	var jaw := float(_mouth.get(&"blend_shapes/Mandibula"))
	var tip := Vector3(0., .543-.046*jaw, .44)
	var offset := ((goal-tip)/.16).limit_length(1.)*extension
	_mouth.set(&"blend_shapes/LamidaX", offset.x)
	_mouth.set(&"blend_shapes/LamidaY", offset.y)
	_mouth.set(&"blend_shapes/LamidaZ", maxf(0., offset.z))
