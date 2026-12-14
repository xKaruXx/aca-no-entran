extends RefCounted
## El impulso sólo se puede iniciar desde el piso de la casa. Las colisiones
## del CharacterBody deciden si pasa, choca o aterriza sobre un mueble bajo.
const GRAVITY := 16.8
const IMPULSE := 5.02
const ANTICIPATION := .10
const RECOVERY := .19
var windup := 0.
var flight := false
var recovery := 0.
var cooldown := 0.
var _hint_delay := 0.
var lift := 0.
var bend := 0.


func reset(actor: CharacterBody3D) -> void:
	windup = 0.
	flight = false
	recovery = 0.
	cooldown = 0.
	_hint_delay = 0.
	lift = 0.
	bend = 0.
	actor.selection_ring.position.y = actor._ring_floor_y


func request(actor: CharacterBody3D) -> void:
	if cooldown>0. or windup>0. or flight or actor.is_carrying_chair or actor.is_hyperfocused:
		return
	if not actor.is_on_floor() or actor.global_position.y > .07:
		return
	if not ProgressionManager.knows_jump(actor.character_id):
		if _hint_delay>0.:
			return
		EventBus.onomatopoeia_requested.emit("JUMP_LOCKED",actor.global_position+Vector3.UP*1.65,Color("#ffdc86"))
		_hint_delay = 1.8
		return
	actor._set_sneaking_state(false)
	windup = ANTICIPATION
	actor._set_trap_preview_visible(false)
	if actor._is_prompt_owner():
		EventBus.interact_prompt_changed.emit("",Vector3.ZERO,false)


func tick(delta: float) -> void:
	_hint_delay = maxf(0.,_hint_delay-delta)
	cooldown = maxf(0.,cooldown-delta)
	recovery = maxf(0.,recovery-delta)
	bend = sin(PI*recovery/RECOVERY)*.77


func advance(actor: CharacterBody3D, delta: float) -> void:
	var dir := Vector3.ZERO
	if actor.is_controlled:
		dir = actor._project_input_to_camera_xz(InputRouter.get_move_vector(actor.character_id))
	if windup>0.:
		windup = maxf(0.,windup-delta)
		bend = sin(PI*(1.-windup/ANTICIPATION))
		if windup<=.0001:
			windup = 0.
			flight = true
			actor.velocity.y = IMPULSE
			if dir.length_squared()>.05:
				actor.velocity.x = dir.x*actor._walk_speed
				actor.velocity.z = dir.z*actor._walk_speed
	elif flight:
		actor.velocity.y -= GRAVITY*delta
	# Mantener la inercia en el aire y permitir pequeñas correcciones con la palanca.
	var turn: float = delta*(6.4 if flight else actor._acceleration)
	if dir.length_squared()>.01 or not flight:
		actor.velocity.x = move_toward(actor.velocity.x,dir.x*actor._walk_speed,turn)
		actor.velocity.z = move_toward(actor.velocity.z,dir.z*actor._walk_speed,turn)
	if dir.length_squared()>.01:
		actor.visual_root.rotation.y = lerp_angle(actor.visual_root.rotation.y,atan2(-dir.x,-dir.z),minf(delta*14.,1.))
	actor._update_crouch_visual_and_capsule(delta)
	actor.move_and_slide()
	if not flight:
		return
	var origin := actor.global_position+Vector3.UP*.09
	var ray := PhysicsRayQueryParameters3D.create(origin,origin-Vector3.UP*1.2,1,[actor.get_rid()])
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
	var ground: Vector3 = hit.get("position",Vector3.ZERO)
	var height := maxf(0.,actor.global_position.y-ground.y)
	actor.selection_ring.position.y = actor._ring_floor_y-height
	lift = smoothstep(.0,.38,actor.global_position.y)
	if actor.is_on_floor() and actor.velocity.y<=0.:
		flight = false
		lift = 0.
		recovery = RECOVERY
		cooldown = .42
		actor.selection_ring.position.y = actor._ring_floor_y
		var quiet: bool = actor.character_id == InputRouter.CHAR_MAXIMO
		var impact := preload("res://scripts/traps/toy_feedback.gd").new()
		actor.get_parent().add_child(impact)
		impact.start("paso_suave" if quiet else "paso",actor.global_position,1.)
		if GameState.phase == GameState.PHASE_SIEGE:
			EventBus.decoy_noise_emitted.emit(actor.global_position, 2.25 if quiet else 3.6, "")
			EventBus.onomatopoeia_requested.emit("JUMP_LAND",actor.global_position+Vector3.UP*.24,Color("#ffe1a8"))
