extends RefCounted
## Campana anti-hiperfoco. Vive tanto como el armado de una trampa compleja.
## No cambia la orden de seguimiento ni le quita el control a P2.
const REACH := 3.65
const SIGHT := 5.2
var alerted_by := ""
var guarding := false
var _announced := false
var _sample := 0.


func advance(maxi: BaseCharacter,delta: float) -> float:
	if GameState.phase!=GameState.PHASE_SIEGE:
		return delta
	_sample -= delta
	if alerted_by.is_empty() and _sample<=0.:
		_sample = .075
		var tino := maxi._find_other_twin()
		guarding = _can_watch(maxi,tino)
		if guarding:
			if _sees_danger(maxi,tino):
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


func _can_watch(maxi: BaseCharacter,tino: BaseCharacter) -> bool:
	if not is_instance_valid(tino) or tino.is_busy or tino.is_captured or tino.is_being_carried or tino.is_paralyzed or tino.is_hidden or tino.hide_motion or tino.is_carrying_chair or tino.jump.flight or tino.jump.windup>0.:
		return false
	if InputRouter.tiimo_owner==tino.character_id or maxi.global_position.distance_to(tino.global_position)>REACH:
		return false
	var ray := PhysicsRayQueryParameters3D.create(tino.global_position+Vector3.UP,maxi.global_position+Vector3.UP,1,[maxi.get_rid(),tino.get_rid()])
	return tino.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _sees_danger(maxi: BaseCharacter,tino: BaseCharacter) -> bool:
	var eyes := tino.global_position+Vector3.UP
	var night := lerpf(1.05,float(tino._lighting_cfg.get("dark_vision_fill_range",2.65)),tino.dark_adaptation)
	for thief: ThiefNovato in maxi.get_tree().get_nodes_in_group("enemies"):
		if thief.is_queued_for_deletion() or thief.state not in [ThiefNovato.State.PATROL,ThiefNovato.State.INVESTIGATE,ThiefNovato.State.CHASE,ThiefNovato.State.ENTERING]:
			continue
		if maxi.global_position.distance_to(thief.global_position)>maxi._partner_danger_radius:
			continue
		var d := tino.global_position.distance_to(thief.global_position)
		if d>SIGHT or (d>night and not GameState.power_on and not thief.torch_lit() and not thief.illuminated_by_twins()):
			continue
		var ray := PhysicsRayQueryParameters3D.create(eyes,thief.global_position+Vector3.UP,1,[maxi.get_rid(),tino.get_rid(),thief.get_rid()])
		if tino.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return true
	return false
