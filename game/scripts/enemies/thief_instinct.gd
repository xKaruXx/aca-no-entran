extends RefCounted
## Memoria local de una incursión. Sólo aprende de accidentes que le pasan
## o que alcanza a ver. Nunca consulta el listado de trampas de la casa.

const MAX_SPOTS := 4
var _spots: Array[Dictionary] = []
var _lifetime := 24.
var _learning := .43
var _nerves := .75
var _strong := false
var hearing := 1.
var temper := 1.
var caution := 0.
var fear := 0.
var glance := 0.
var _startle := 0.
var _side := 1.


func configure(id: String, variant: int) -> void:
	_strong = id == "chorro_fuerte"
	# El segundo novato mira más el piso. El primero se sobresalta y
	# olvida antes. La burla desconcentra en particular al jefe y al fuerte.
	match id:
		"chorro_novato":
			_lifetime = 21. if variant%2 else 15.
			_learning = .37 if variant%2 else .25
			_nerves = .96 if variant%2 else 1.2
		"chorro_fuerte":
			_nerves = .36
			temper = 1.28
			hearing = .88
		"chorro_cerebro":
			_lifetime = 55.
			_learning = .86
			_nerves = .53
			temper = .62
			hearing = 1.26
		"chorro_acrobata":
			_learning = .63
			_nerves = .55
			hearing = 1.1
		"chorro_fiambre":
			_learning = .32
			hearing = 1.14
		"chorro_jefe":
			_nerves = .32
			temper = 1.45
			_learning = .62


func remember(kind: String, at: Vector3, witnessed := false) -> void:
	# Cada lugar ocupa un único recuerdo por tipo. Ver un segundo
	# accidente no reemplaza la experiencia directa por una más débil.
	var strength := .55 if witnessed else 1.
	for i in range(_spots.size()-1,-1,-1):
		var spot := _spots[i]
		if spot.kind == kind and at.distance_squared_to(spot.at)<.81:
			strength = maxf(strength,spot.strength)
			_spots.remove_at(i)
			break
	if _spots.size()>=MAX_SPOTS:
		_spots.pop_front()
	_spots.append({"at":at,"kind":kind,"time":_lifetime,"strength":strength})


func recall(kind: String, at: Vector3) -> float:
	var best := 0.
	for spot in _spots:
		var overlap := 1.-smoothstep(.3,1.75,at.distance_to(spot.at))
		var similarity := 1. if kind == spot.kind else .33
		best = maxf(best,overlap*similarity*spot.strength*smoothstep(0.,_lifetime,spot.time))
	return best


func chance(kind: String, at: Vector3, base: float, awareness: float, enraged: bool) -> float:
	# Sin oportunidad de ver el objeto no hay detección automática. La
	# oscuridad y el camuflaje ya redujeron la probabilidad de base.
	if base<=0.:
		return 0.
	var focus := 1.-clampf(.38*temper,.18,.7) if enraged else 1.
	var learned := _learning * recall(kind,at) * smoothstep(.0,.2,base)
	return clampf((base*awareness + learned*(1.-base*awareness))*focus,0.,.96)


func startle(direction: float) -> void:
	_side = signf(direction) if absf(direction)>.01 else 1.
	_startle = .8


func advance(dt: float, here: Vector3, forward: Vector3, morale: float, enraged: bool) -> void:
	var worry := 0.
	for i in range(_spots.size()-1,-1,-1):
		var spot := _spots[i]
		spot.time -= dt
		if spot.time<=0.:
			_spots.remove_at(i)
			continue
		var to: Vector3 = spot.at-here
		if not enraged and forward.dot(to)>-.22 and to.length_squared()<7.29:
			var close := 1.-smoothstep(.48,2.7,to.length())
			worry = maxf(worry,spot.strength*close*smoothstep(0.,_lifetime,spot.time))
	caution = move_toward(caution,worry,dt*4.)
	_startle = maxf(0.,_startle-dt)
	glance = _side*sin(PI*_startle/.8)
	var shaken := _nerves*(1.-smoothstep(.04,.61,morale)) if not enraged else 0.
	fear = move_toward(fear,clampf(shaken,0.,1.),dt*2.5)


func walk_factor() -> float:
	return 1.-caution*(.19+.27*_learning)-fear*.13


func observe(cfg: Dictionary, time: float) -> void:
	cfg.head_yaw_add = float(cfg.get("head_yaw_add",0.))+.39*glance+.18*fear*sin(time*5.2)
	cfg.head_pitch_add = float(cfg.get("head_pitch_add",0.))+.27*caution-.085*fear
	cfg.spine_lean_add = float(cfg.get("spine_lean_add",0.))+.12*caution+.07*fear


func react(cfg: Dictionary, kind: String, elapsed: float, weight: float) -> void:
	# Movimiento secundario sobre los gestos de brazos y piernas.
	# Después de perder el equilibrio busca con la mirada el punto de apoyo.
	var pulse := smoothstep(0.,.15,elapsed)*weight
	var shock := exp(-elapsed*1.8)
	var yaw := 0.
	var pitch := 0.
	var lean := 0.
	match kind:
		"bolitas":
			yaw = .36*sin(9.*elapsed)*(shock+.25)
			pitch = .31-.57*shock
		"detergente":
			yaw = .31*sin(5.8*elapsed)
			pitch = -.32*shock
		"alfombra":
			pitch = .26-.28*smoothstep(.22,.77,elapsed)
			yaw = -.34*sin(3.2*elapsed)*shock
		"bloques":
			yaw = .3
			pitch = .28-.09*absf(sin(8.*elapsed))
			lean = .16
		"silla":
			pitch = .29*cos(elapsed*4.3)*shock
			yaw = .26*sin(elapsed*3.9)
		"red":
			yaw = .3*sin(elapsed*7.4)
			pitch = .2+.08*sin(elapsed*3.7)
		"alarma","ruido":
			yaw = .15*sin(elapsed*11.)
			pitch = -.19*shock
		"harina","gas":
			pitch = .15*sin(elapsed*13.)
			lean = .09*maxf(0.,sin(elapsed*13.))
		"auto_rc":
			var flinch := 1.-smoothstep(.15,.45,elapsed)
			var shake := smoothstep(1.53,1.75,elapsed)*sin((elapsed-1.53)*19.)
			lean = -.31*flinch+.11*smoothstep(.27,.53,elapsed)
			pitch = -.38*flinch+.08*smoothstep(.78,1.12,elapsed)-.12*smoothstep(1.42,1.64,elapsed)
			yaw = .4*shake
			cfg.head_roll = .085*shake*pulse
		"balde":
			# Primero se sobresalta, deja quieta la cabeza para secarse
			# los ojos y recién después vuelve a sacudir el agua.
			var start := 1.-smoothstep(.21,.49,elapsed)
			var shake := smoothstep(.18,.37,elapsed)*(1.-smoothstep(.62,.84,elapsed))
			shake += smoothstep(2.08,2.28,elapsed)*(1.-smoothstep(2.59,2.84,elapsed))
			var turn := sin(elapsed*18.)*shake
			yaw = .48*turn+.23*sin(elapsed*6.)*smoothstep(2.66,2.94,elapsed)
			pitch = .13-.46*start-.1*smoothstep(2.17,2.5,elapsed)
			lean = .12-.39*start-.12*smoothstep(2.11,2.71,elapsed)
			cfg.head_roll = .15*turn*pulse
			cfg.chest_turn = -.1*turn*pulse
	var intensity := pulse*(.7+.3*_nerves)
	if kind == "balde" and _strong:
		intensity = pulse*1.24
	cfg.head_yaw_add = yaw*intensity
	cfg.head_pitch_add = pitch*intensity
	cfg.spine_lean_add = lean*intensity
