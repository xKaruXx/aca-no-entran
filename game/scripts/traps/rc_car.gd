extends CharacterBody3D
## Recorre la planta baja sin empujar a los personajes ni disparar las trampas.
## La emisora conserva el control y la carga. Las recargas corren al estacionar.
const Art := preload("res://scripts/traps/rc_art.gd")
const REACH := 3.65
const SHOTS := 3
const RIDE := 4.
const JET_TIME := .18
var house: Node3D
var art := Art.new()
var turn := 0.
var shots := SHOTS
var horn_cd := 0.
var spray_cd := 0.
var _speed := 0.
var _rewarded := false
var _jet := Node3D.new()
var _drops: Array[MeshInstance3D] = []
var _target: ThiefNovato
var _origin := Vector3.ZERO
var _end := Vector3.ZERO
var _time := 0.
var _exclude: Array[RID] = []


func _ready() -> void:
	name = "Rayo"
	collision_layer = 0
	collision_mask = 1
	motion_mode = MOTION_MODE_FLOATING
	var collider := CollisionShape3D.new()
	var bumper := SphereShape3D.new()
	bumper.radius = .32
	collider.shape = bumper
	collider.position.y = .34
	add_child(collider)
	add_child(art)
	# El jugador no tiene que despejar el pasillo para poder dirigirlo.
	for group in ["twins","tiimo"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is PhysicsBody3D:
				add_collision_exception_with(node)
				_exclude.append(node.get_rid())
	_build_jet()


func reset_car(spot: Vector3) -> void:
	stop()
	global_position = spot
	global_rotation = Vector3.ZERO
	shots = SHOTS
	_rewarded = false
	horn_cd = 0.
	spray_cd = 0.
	_jet.hide()
	_target = null
	set_physics_process(false)


func stop() -> void:
	if is_in_group("rc_driven"):
		remove_from_group("rc_driven")
		Sfx.rc_motor(self,0.)
	_speed = 0.
	turn = 0.
	art.animate(.1,0.,0.,false,0.)


func drive(actor: BaseCharacter, dt: float, charge: float) -> void:
	if not is_in_group("rc_driven"):
		add_to_group("rc_driven")
	var cid := actor.character_id
	var wish := actor._project_input_to_camera_xz(InputRouter.get_move_vector(cid))
	var desired := RIDE*wish.length()
	turn = 0.
	if desired>.01:
		var angle := (-global_basis.z).signed_angle_to(wish.normalized(),Vector3.UP)
		turn = clampf(-angle*1.38,-1.,1.)
		global_rotation.y += clampf(angle,-dt*7.9,dt*7.9)
		desired *= smoothstep(-.15,.84,cos(angle))
	_speed = move_toward(_speed,desired,(8.8 if desired>_speed else 19.)*dt)
	var before := global_position
	var motion := -global_basis.z * _speed * dt
	if motion.length_squared()>0.:
		var wall := move_and_collide(motion)
		if wall:
			move_and_collide(wall.get_remainder().slide(wall.get_normal()).slide(Vector3.UP))
		# Las aberturas de las entradas no tienen siempre una hoja cerrada.
		if house.room_at(global_position).is_empty():
			global_position = before
		global_position.y = before.y
	var actual := global_position.distance_to(before)/maxf(.0001,dt)
	_speed = minf(actual+.3,_speed)
	Sfx.rc_motor(self,actual)
	art.animate(dt,actual,turn,true,charge)
	if horn_cd<=0. and InputRouter.is_ability_1_just_pressed(cid):
		horn_cd = 7.
		set_physics_process(true)
		art.horn()
		Sfx.play_at("rc_horn",global_position,-13.,1.,20.)
		EventBus.decoy_noise_emitted.emit(global_position,7.5,"auto_rc")
		EventBus.onomatopoeia_requested.emit("ONOM_RC_HORN",global_position+Vector3.UP*.9,Color("#ffdb65"))
	if shots>0 and spray_cd<=0. and not InputRouter.is_qte_input_reserved(cid) and InputRouter.is_interact_just_pressed(cid):
		_fire()


func _physics_process(dt: float) -> void:
	if GameState.is_notebook_open:
		return
	if GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE]:
		_jet.hide()
		stop()
		set_physics_process(false)
		return
	horn_cd = maxf(0.,horn_cd-dt)
	spray_cd = maxf(0.,spray_cd-dt)
	if _jet.visible:
		_advance_jet(dt)
	if horn_cd==0. and spray_cd==0. and not _jet.visible:
		set_physics_process(false)


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,_exclude))


func _face_at(thief: ThiefNovato) -> Vector3:
	if is_instance_valid(thief._face.lips):
		return thief._face.mouth_position()+Vector3.UP*.04
	return thief.global_position+Vector3.UP*1.46


func _fire() -> void:
	shots -= 1
	spray_cd = 2.45
	art.fire()
	Sfx.play_at("rc_foam",global_position,-12.,1.,14.)
	# Probar desde el centro evita sacar el cañón a través de un tabique.
	var start := global_position+Vector3.UP*Art.MUZZLE.y
	_origin = to_global(Art.MUZZLE)
	var forward := -global_basis.z
	_end = _origin+forward*REACH+Vector3.UP*.54
	var hit := _ray(start,_end)
	if not hit.is_empty():
		_end = hit.position
	var best := INF
	_target = null
	for thief in get_tree().get_nodes_in_group("enemies"):
		if not thief is ThiefNovato or not thief.can_rc_foam():
			continue
		var offset: Vector3 = (thief.global_position-global_position).slide(Vector3.UP)
		var d := offset.length()
		var aim := forward.dot(offset.normalized())
		if d>REACH or aim<.84 or d+(1.-aim)*7.>=best:
			continue
		var point := _face_at(thief)
		if not _ray(start,point).is_empty() or not _ray(_origin,point).is_empty():
			continue
		best = d+(1.-aim)*7.
		_target = thief
		_end = point
	_time = 0.
	_jet.show()
	_advance_jet(0.)
	set_physics_process(true)


func _advance_jet(dt: float) -> void:
	var previous := _time
	_time += dt
	if previous<JET_TIME and _time>=JET_TIME and is_instance_valid(_target):
		var now := _face_at(_target)
		if now.distance_to(_end)<.85 and _ray(_origin,now).is_empty() and _target.apply_rc_foam():
			var hit := ThiefNovato.Foam.HIT
			EventBus.trap_triggered.emit("auto_rc",hit.moral_damage,hit.onomatopoeia_key,_target.global_position)
			EventBus.onomatopoeia_requested.emit("ONOM_RC_FOAM",now+Vector3.UP*.8,Color("#c3f6ff"))
			if not _rewarded:
				_rewarded = true
				GameState.reward_twin("constantino","trap_tier_3")
				GameState.reward_twin("maximo","trap_assembled")
		_target = null
	for i in _drops.size():
		var p := (_time-.009*i)/JET_TIME
		var blob := _drops[i]
		blob.visible = p>=0. and p<=1.
		if blob.visible:
			var scatter := Vector3(sin(i*4.11),.85+cos(i*2.35),cos(i*3.7))*.11
			blob.global_position = _origin.lerp(_end,p)+scatter*sin(PI*p)
			blob.scale = Vector3.ONE*(.35+.65*sin(p*PI))*(.085+.035*cos(i*1.69))
	if _time>=JET_TIME+.009*_drops.size():
		_jet.hide()


func _build_jet() -> void:
	add_child(_jet)
	var ball := SphereMesh.new()
	ball.radial_segments = 8
	ball.rings = 4
	ball.radius = 1.
	ball.height = 2.
	var suds := StandardMaterial3D.new()
	suds.albedo_color = Color("#d4faff")
	suds.emission_enabled = true
	suds.emission = Color("#9ed6ff")
	suds.emission_energy_multiplier = .54
	ball.material = suds
	for i in 24:
		var drop := MeshInstance3D.new()
		drop.mesh = ball
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_jet.add_child(drop)
		_drops.append(drop)
