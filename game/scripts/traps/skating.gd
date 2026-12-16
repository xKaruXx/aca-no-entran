extends RefCounted
## Cada mancha tiene su propio reloj y sus propias pisadas. Una marca de
## Tiimo empieza al mojar el piso, el detergente en el primer resbalón.
const WINDOW := 11.
const SLIDE := {"moral_damage":0., "slip_seconds":.85, "slide_speed":2.6}
var left := WINDOW
var _feet := {}


func has(thief: ThiefNovato) -> bool:
	return _feet.has(thief.get_instance_id())


func count() -> int:
	return _feet.size()


func record(thief: ThiefNovato) -> void:
	# El botín o quedarse sin moral pueden provocar una fuga en lugar de
	# una caída. Tres nodos distintos, aunque los tres sean del mismo modelo.
	if thief.state!=ThiefNovato.State.TRAPPED_SLIP or thief._toy_reaction!="detergente" or has(thief):
		return
	_feet[thief.get_instance_id()] = true
	if count()==3:
		GameState.album.unlock("skating")


func tick(dt: float) -> bool:
	left = maxf(0.,left-dt)
	return left>0. and GameState.phase==GameState.PHASE_SIEGE


func can_linger() -> bool:
	# El tutorial conserva el consumo normal de sus dos novatos.
	return GameState.act>=2 and not GameState.tutorial_active and count()>0 and count()<3


func spread() -> float:
	# El borde se retira junto con el área resbaladiza.
	return maxf(.001,lerpf(.45,1.,left/WINDOW)*smoothstep(0.,.6,left))


static func clear_path(puddle: Node3D, thief: ThiefNovato) -> bool:
	var lift := Vector3.UP*.13
	var skip: Array[RID] = [thief.get_rid()]
	for twin: BaseCharacter in puddle.get_tree().get_nodes_in_group("twins"):
		skip.append(twin.get_rid())
	var dog := puddle.get_tree().get_first_node_in_group("tiimo") as TiimoDog
	if dog:
		skip.append(dog.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(puddle.global_position+lift,thief.global_position+lift,1,skip)
	return puddle.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func slide_next(puddle: Node3D, radius: float) -> ThiefNovato:
	# Sólo queda una película de agua. No volver a dar daño, recompensas,
	# botín ni tiempo extra para rematar la burla.
	for thief: ThiefNovato in puddle.get_tree().get_nodes_in_group("enemies"):
		if thief.is_queued_for_deletion() or has(thief) or not thief.can_stumble_over_tiimo():
			continue
		if puddle.global_position.distance_to(thief.global_position)>radius*spread() or not clear_path(puddle,thief):
			continue
		var mark := thief.sketch_damage_mult
		var taunt := thief.taunt_window_remaining
		var used := thief.taunted_this_hit
		thief.apply_trap_hit("detergente",SLIDE,puddle.global_position)
		thief.sketch_damage_mult = mark
		thief.taunt_window_remaining = taunt
		thief.taunted_this_hit = used
		record(thief)
		return thief
	return null
