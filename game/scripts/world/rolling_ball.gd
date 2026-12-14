extends CharacterBody3D
## La pelota es liviana y no bloquea a los personajes. Su sonido sólo
## distrae al rebotar con fuerza, igual que el ruido de las otras acciones.
const RADIUS := .189
const ART := preload("res://scripts/world/home_furniture.gd")
var goal: Node3D
var model: Node3D
var spawn: Vector3
var touch_delay := 0.
var noise_delay := 0.
var rolling := false
var net_force := 0.
const GoalNet := preload("res://scripts/world/goal_net.gd")
var net: GoalNet


func _ready() -> void:
	spawn = position
	add_to_group("yard_ball")
	collision_layer = 0
	collision_mask = 1
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	var shape := CollisionShape3D.new()
	shape.shape = sphere
	add_child(shape)
	model = ART.spawn(self,"Pelota")
	ART.contact(self,Vector3.DOWN*RADIUS,Vector2(.39,.39))


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open or GameState.phase not in [GameState.PHASE_SIEGE,GameState.PHASE_PREP]:
		return
	touch_delay = maxf(0.,touch_delay-delta)
	noise_delay = maxf(0.,noise_delay-delta)
	for actor in get_tree().get_nodes_in_group("twins") + get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(actor) or not actor is CharacterBody3D:
			continue
		if global_position.distance_squared_to(actor.global_position)>2.:
			continue
		if not actor.has_meta("ignores_ball") or actor.get_meta("ignores_ball")!=get_instance_id():
			add_collision_exception_with(actor)
			actor.set_meta("ignores_ball",get_instance_id())
		if touch_delay>0. or actor.global_position.y>position.y+.04:
			continue
		var offset: Vector3 = (global_position-actor.global_position)*Vector3(1,0,1)
		var move: Vector3 = actor.velocity*Vector3(1,0,1)
		if offset.length()>.55 or move.dot(offset.normalized())<.38:
			continue
		var strength := clampf(move.length()*1.38,1.55,7.4)
		velocity = move.normalized().lerp(offset.normalized(),.4).normalized()*strength
		velocity.y = strength*.35
		touch_delay = .29
		rolling = true
	if net_force>0.:
		net_force = maxf(0.,net_force-1.64*delta)
	if not rolling:
		return
	velocity.y -= 9.8*delta
	var start := position
	var remaining := delta
	var motion := velocity*remaining
	for i in 3:
		var hit := move_and_collide(motion)
		if not hit:
			break
		var n := hit.get_normal()
		var speed := -velocity.dot(n)
		if speed < .001:
			break
		velocity += n*speed*(1.57 if n.y>.7 else 1.72)
		if n.y>.7 and velocity.y<.36:
			velocity.y = 0.
		if speed>2.6:
			_noise()
		remaining *= clampf(hit.get_remainder().length()/maxf(.0001,motion.length()),0.,1.)
		motion = velocity*remaining
	# La red cede desde la línea del arco hasta el fondo.
	var contact := goal.position.z+.89-position.y*.657-RADIUS
	if absf(position.x-goal.position.x)<1.1 and position.y<1.36 and start.z<=goal.position.z+.89-start.y*.657-RADIUS and position.z>contact and velocity.z>0.:
		net_force = minf(1.,velocity.z*.22)
		net.strike(position-goal.position,net_force)
		position.z = contact
		velocity.z *= -.34
		_noise()
	var offset := position-start
	offset.y = 0.
	if offset.length_squared()>.000001:
		model.rotate(Vector3.UP.cross(offset).normalized(),offset.length()/RADIUS)
	get_node("Contacto").position.y = .028-position.y
	if position.y<RADIUS+.014:
		velocity = velocity.move_toward(Vector3.ZERO,2.14*delta)
		if velocity.length()<.036:
			rolling = false
			velocity = Vector3.ZERO
	if position.y<-.8:
		position = spawn
		velocity = Vector3.ZERO
		rolling = false


func _noise() -> void:
	if noise_delay>0.:
		return
	noise_delay = 1.25
	var impact := preload("res://scripts/traps/toy_feedback.gd").new()
	add_child(impact)
	impact.start("pelota",global_position,1.)
	if GameState.phase != GameState.PHASE_SIEGE:
		return
	EventBus.decoy_noise_emitted.emit(global_position,4.5,"")
	EventBus.onomatopoeia_requested.emit("BALL_BOUNCE",global_position+Vector3.UP*.32,Color("#ffde82"))
