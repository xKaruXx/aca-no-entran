extends RefCounted
## Campana anti-hiperfoco. Vive tanto como el armado de una trampa compleja.
## No cambia la orden de seguimiento ni le quita el control a P2.
const REACH := 3.65
const SIGHT := 5.2
var alerted_by := ""
var guarding := false
var _announced := false
var _sample := 0.
var _scan := 0.
var _signal := 0.
var _danger := Vector3.INF


func advance(maxi: BaseCharacter,delta: float) -> float:
	if GameState.phase!=GameState.PHASE_SIEGE:
		return delta
	if guarding:
		_scan += delta
	if _danger.is_finite():
		_signal += delta
	_sample -= delta
	if alerted_by.is_empty() and _sample<=0.:
		_sample = .075
		var tino := maxi._find_other_twin()
		guarding = _can_watch(maxi,tino)
		if guarding:
			_danger = _visible_danger(maxi,tino)
			if _danger.is_finite():
				alerted_by = tino.character_id
				_say(tino,"TWINS_WARN",Color("#ff9368"))
			elif not _announced:
				_announced = true
				_say(tino,"TWINS_GUARD",Color("#a1ecd9"))
	# Apurarse sólo desde el aviso. No saltear la parte final del gesto ni
	# descontar los materiales antes de que la trampa llegue al suelo.
	return delta*1.4 if not alerted_by.is_empty() else delta


func _say(tino: BaseCharacter,key: String,color: Color) -> void:
	tino.speak_line(key,.78)
	EventBus.onomatopoeia_requested.emit(key,tino.global_position+Vector3.UP*1.48,color)


func _available(tino: BaseCharacter) -> bool:
	return is_instance_valid(tino) and InputRouter.tiimo_owner!=tino.character_id and not (
		tino.is_busy or tino.is_captured or tino.is_being_carried or tino.is_paralyzed or tino.is_hidden or
		tino.hide_motion or tino.is_carrying_chair or tino.jump.flight or tino.jump.windup>0. or
		tino.is_hyperfocused or tino.is_in_escape_qte or tino._action_anim_timer>0. or tino._taunt_time>0.)


func _can_watch(maxi: BaseCharacter,tino: BaseCharacter) -> bool:
	if not _available(tino):
		return false
	if maxi.global_position.distance_to(tino.global_position)>REACH:
		return false
	var ray := PhysicsRayQueryParameters3D.create(tino.global_position+Vector3.UP,maxi.global_position+Vector3.UP,1,[maxi.get_rid(),tino.get_rid()])
	return tino.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _visible_danger(maxi: BaseCharacter,tino: BaseCharacter) -> Vector3:
	# Señala hacia el último lugar visible, sin seguir al ladrón tras una pared.
	var nearest := maxi._partner_danger_radius
	var seen := Vector3.INF
	var eyes := tino.global_position+Vector3.UP
	var night := lerpf(1.05,float(tino._lighting_cfg.get("dark_vision_fill_range",2.65)),tino.dark_adaptation)
	for thief: ThiefNovato in maxi.get_tree().get_nodes_in_group("enemies"):
		if thief.is_queued_for_deletion() or not thief.is_visible_in_tree() or thief.state not in [ThiefNovato.State.PATROL,ThiefNovato.State.INVESTIGATE,ThiefNovato.State.CHASE,ThiefNovato.State.ENTERING]:
			continue
		var distance := maxi.global_position.distance_to(thief.global_position)
		if distance>nearest:
			continue
		var d := tino.global_position.distance_to(thief.global_position)
		if d>SIGHT or (d>night and not GameState.power_on and not thief.torch_lit() and not thief.illuminated_by_twins()):
			continue
		var ray := PhysicsRayQueryParameters3D.create(eyes,thief.global_position+Vector3.UP,1,[maxi.get_rid(),tino.get_rid(),thief.get_rid()])
		if tino.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			nearest = distance
			seen = thief.global_position+Vector3.UP*1.25
	return seen


static func _watching(actor: BaseCharacter) -> BaseCharacter:
	if GameState.phase!=GameState.PHASE_SIEGE:
		return null
	var maxi := actor if actor.character_id==InputRouter.CHAR_MAXIMO else actor._find_other_twin()
	if not maxi or not maxi._watch or not maxi._watch.guarding:
		return null
	if actor!=maxi and not maxi._watch._available(actor):
		return null
	return maxi


static func startled(actor: BaseCharacter) -> bool:
	var maxi := _watching(actor)
	return maxi and maxi._watch._danger.is_finite() and maxi._watch._signal<.49


static func pose(actor: BaseCharacter,cfg: Dictionary,focus: Vector3,speed: float) -> Vector3:
	var maxi := _watching(actor)
	if not maxi:
		return focus
	var watch := maxi._watch
	if actor==maxi:
		# Levantar la vista al oír a Tino sin soltar las piezas.
		if watch._danger.is_finite() and watch._signal<.47:
			var t := watch._signal
			var lift := smoothstep(.04,.17,t)*(1.-smoothstep(.24,.47,t))
			cfg.look_ahead = lerpf(cfg.look_ahead,1.,lift)
			cfg.head_pitch_add -= .38*lift
			return watch._danger
		return focus
	if speed>1.8 or cfg.has("contacts"):
		return focus
	var weight := smoothstep(0.,.19,maxi._busy_timer)*(1.-smoothstep(.35,1.8,speed))
	return watch._lookout(actor,cfg,focus,weight)


func _lookout(tino: BaseCharacter,cfg: Dictionary,focus: Vector3,weight: float) -> Vector3:
	var forward := -tino.visual_root.global_basis.z
	var left := -tino.visual_root.global_basis.x
	var crouch := tino._anim_crouch_target
	var eyes := tino.global_position+Vector3.UP*(1.-.33*crouch)
	if not alerted_by.is_empty() and (not _danger.is_finite() or _signal>=.73):
		return focus
	# Compensar la inclinación del clip de agachado al vigilar en solitario.
	cfg.look_ahead = crouch
	cfg.head_pitch_add -= .1*crouch
	var bearing := ((_danger-eyes)*Vector3(1,0,1)).normalized() if _danger.is_finite() else forward
	var side := bearing.dot(left)
	var ahead := bearing.dot(forward)
	# Si lo ve a mitad de «yo vigilo», prolongar el movimiento de esa mano.
	# Si el peligro queda detrás o cruzaría la linterna, mantener el índice alto.
	var ready := smoothstep(0.,.265,_scan)*(1.-smoothstep(.31,.6,_scan)) if _announced else 0.
	var warn := smoothstep(0.,.24,_signal)*(1.-smoothstep(.43,.72,_signal))
	var amount := weight*maxf(ready,warn)
	if amount>.001:
		var extend := smoothstep(.09,.28,_signal)*(1.-smoothstep(.43,.64,_signal))
		extend *= smoothstep(.05,.23,ahead)*smoothstep(-.56,-.32,side)
		var shoulder := tino.global_position+Vector3.UP*(.805-.245*crouch)+left*.123
		var raised := left*.146+forward*.169+Vector3.UP*.167
		var point := bearing*.383+Vector3.UP*.052
		cfg.contacts = {"Left":{"target":shoulder+raised.lerp(point,extend),"axis":Vector3.UP,
			"grip":"point","weight":amount}}
	if alerted_by.is_empty():
		if focus.is_finite():
			return focus
		return eyes+forward*1.4+left*sin(_scan*5.2)*1.85
	if ahead<.12:
		return eyes+forward*.25+left*(1. if side>=0. else -1.)
	return _danger
