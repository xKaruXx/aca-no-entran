extends Node3D
## Encuentro opcional del acto 5. La pieza pertenece al hall y se destruye
## al reconstruir la casa. No cambia el vínculo que la campaña ya otorgó.
const REACH := 2.75
const DURATION := 2.65
var elapsed := 0.
var timid := 0.
var sniff := 0.
var joy := 0.
var together := false
var complete := false
var hint := ""
var _thanks := 0.
var _talked := false
var _dog: TiimoDog


func _ready() -> void:
	add_to_group("basement_courage")
	var glove := preload("res://scripts/world/mitten_art.gd").new()
	glove.rotation.y = -.45
	add_child(glove)
	_dog = get_tree().get_first_node_in_group("tiimo")
	if _dog:
		_dog.courage = self


func _exit_tree() -> void:
	if is_instance_valid(_dog) and _dog.courage == self:
		_dog.courage = null


func _near(twin: BaseCharacter) -> bool:
	if not twin or twin.is_busy or twin.is_hidden or twin.is_carrying_chair or twin.is_being_carried or twin.is_captured:
		return false
	var pos := twin.global_position
	return pos.distance_squared_to(global_position)<REACH*REACH and _dog.play._open_ray(pos,global_position,.68)


func _break_off(dt: float) -> void:
	elapsed = 0.
	timid = move_toward(timid,0.,dt*4.)
	sniff = move_toward(sniff,0.,dt*5.)
	joy = move_toward(joy,0.,dt*2.)


# Devuelve la velocidad deseada sólo mientras los dos hermanos lo esperan.
# El control directo, los encargos y el inicio de la defensa tienen prioridad.
func approach(dt: float) -> Vector3:
	hint = ""
	together = false
	if complete:
		_thanks = maxf(0.,_thanks-dt)
		if _thanks > 0.:
			hint = "COURAGE_READY"
		_break_off(dt)
		return Vector3.ZERO
	if GameState.phase != GameState.PHASE_PREP or GameState.tiimo_bond_level<3:
		_break_off(dt)
		return Vector3.ZERO
	var maxi := _dog._find_twin("maximo")
	var tino := _dog._find_twin("constantino")
	var m := _near(maxi)
	var c := _near(tino)
	if m or c:
		hint = "COURAGE_WAIT"
	var busy := _dog.play.active() or _dog.play._carrying or _dog.play.courier.carrying() or _dog.play.courier.working()
	if not (m and c) or busy:
		if busy:
			hint = ""
		_break_off(dt)
		return Vector3.ZERO
	hint = "COURAGE_STAY"
	together = true
	var goal := global_position + Vector3.FORWARD*.21
	var offset := goal-_dog.global_position
	offset.y = 0.
	if offset.length()>.045:
		_break_off(dt)
		return _dog._toward(goal,dt,minf(_dog._call_speed,offset.length()*5.))
	_dog.visual_root.rotation.y = rotate_toward(_dog.visual_root.rotation.y,PI,dt*9.)
	for twin: BaseCharacter in [maxi,tino]:
		if twin.velocity.length_squared()<.05:
			var gaze := twin.global_position - _dog.global_position
			var body := twin.visual_root
			body.rotation.y = rotate_toward(body.rotation.y,atan2(gaze.x,gaze.z),dt*3.6)
	var prev := elapsed
	elapsed += dt
	timid = smoothstep(.0,.35,elapsed)*(1.-smoothstep(.7,1.32,elapsed))
	sniff = smoothstep(.72,1.26,elapsed)*(1.-smoothstep(1.78,2.18,elapsed))
	joy = smoothstep(1.85,2.45,elapsed)
	if prev<.26 and elapsed>=.26 and not _talked:
		_talked = true
		_dog.play._say("COURAGE_WHINE")
	if prev<1.06 and elapsed>=1.06:
		maxi.speak_line("COURAGE_MOM",.92)
		EventBus.onomatopoeia_requested.emit("COURAGE_MOM",maxi.global_position+Vector3.UP*1.54,Color("#94e4ff"))
	if elapsed>=DURATION:
		complete = true
		together = false
		_thanks = 4.
		_dog._has_move_target = false
		_dog._pending_bark_on_arrival = false
		_dog._watch_post = _dog.global_position
		_dog._watch_left = 16.
		_dog._arrival_pause = 1.2
		_dog._bark_anim_timer = .45
		_dog.play._say("COURAGE_WOOF")
		maxi.relieve_fear(30.)
		tino.relieve_fear(30.)
	return Vector3.ZERO


func boosted() -> bool:
	return complete and _dog.global_position.x < -36.
