extends RefCounted
## La vista se fija antes de que giren la nuca y los hombros. Sólo modifica
## la pose, nunca la dirección real de la linterna, del cono o del personaje.

var eyes := Vector2.ZERO
var head := Vector2.ZERO
var tension := 0.
var breath := 0.
var _phase := 0.
var _clock := 0.
var _startle := 0.
var _rate := 1.


func reset(id: String, variant := 0) -> void:
	# No consumir el generador de azar de la partida ni sincronizar a los gemelos.
	var offset := float((id.hash()+variant*47)%103)/103.
	_rate = .89+.22*offset
	_phase = offset*TAU
	_clock = 0.
	_startle = 0.
	eyes = Vector2.ZERO
	head = Vector2.ZERO
	tension = 0.
	breath = 0.


static func hands_target(cfg: Dictionary) -> Vector3:
	# Se mira el contacto efectivo, no el origen de una puerta o de un mueble.
	var point := Vector3.ZERO
	var total := 0.
	for c: Dictionary in cfg.get("contacts",{}).values():
		if c.has("target") and not c.has("follow_bone"):
			var w := float(c.get("weight",1.))
			point += c.target*w
			total += w
	return point/total if total>.08 else Vector3.INF


func update(dt: float, root: Node3D, height: float, target: Vector3, danger: float,
		cfg: Dictionary, busy := false, exertion := 0.) -> void:
	_clock += dt
	var startled := danger > .78 and tension < .45
	if startled and _startle<=0.:
		_startle = .6
	_startle = maxf(0.,_startle-dt)
	tension = lerpf(tension,danger,1.-exp(-dt*(8. if danger>tension else 2.9)))
	var pace := maxf(tension,clampf(exertion,0.,1.)*.76)
	_phase = fmod(_phase+dt*_rate*lerpf(1.95,5.6,pace),TAU)
	# Inspiración corta, espiración más lenta y una pausa antes de repetir.
	var inhale := .5-.5*cos(_phase+.26*sin(_phase))
	breath = (.5-inhale)*(.035+.059*pace)
	var flinch := smoothstep(.0,.1,.6-_startle)*smoothstep(.0,.48,_startle)
	var shake := tension*tension*(sin(_clock*23.)+.36*sin(_clock*36.))
	var freedom := 0. if busy else 1.
	cfg.chest_lift = (breath-.074*tension+.091*flinch)*freedom
	cfg.shoulder_lift = (.066*tension+.096*flinch-.32*breath+.011*shake)*freedom
	cfg.head_roll = (.012*shake+.058*flinch)*freedom

	var goal := Vector2.ZERO
	var idle := Vector2(.29*sin(_phase+.26)+.078*sin(_clock*3.2),.08*cos(_phase))
	var fixating := false
	if target.is_finite():
		# VisualRoot mira hacia -Z. La izquierda anatómica del GLB es +X.
		var offset := root.global_basis.transposed()*(target-root.global_position-Vector3.UP*height)
		var horizontal := Vector2(offset.x,offset.z).length()
		if offset.z<=.05 and horizontal>.05:
			goal.x = clampf(atan2(-offset.x,-offset.z),-1.15,1.15)
			goal.y = clampf(atan2(offset.y,horizontal),-.94,.82)
			fixating = true
	var desired_head := goal*Vector2(.61,.48)
	if busy:
		# Los clips de trabajo ya inclinan el torso sobre el objeto.
		desired_head *= Vector2(.54,.28)
	head = head.lerp(desired_head,1.-exp(-dt*8.4))
	var desired_eyes := ((goal-head)*1.93).limit_length(.94) if fixating else idle
	eyes = eyes.lerp(desired_eyes,1.-exp(-dt*29.))
	var side := head.x*.19*freedom
	cfg.chest_turn = side
	var original := float(cfg.get("head_yaw_add",0.))
	cfg.head_yaw_add = clampf(original*(.33 if fixating else 1.)+head.x-side,-.76,.76)
	var pitch := float(cfg.get("head_pitch_add",0.))
	cfg.head_pitch_add = clampf(pitch-head.y+(.021*shake-.07*flinch)*freedom,-.55,.55)
