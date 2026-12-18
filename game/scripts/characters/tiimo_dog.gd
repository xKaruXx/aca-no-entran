class_name TiimoDog
extends CharacterBody3D
## Tiimo vigila la puerta. Con confianza avisa, aprende qué acceso vigilar y
## finalmente calma a los gemelos cercanos, incluso a oscuras.

const GUARD_BARK := "tiimo_guardia"
const GRIP_SECONDS := 3.
const SCENT_SECONDS := 4.
const COVER_SECONDS := 5.
const LURE_SECONDS := 6.
const Face := preload("res://scripts/characters/tiimo_face.gd")
var face := Face.new()
var courage: Node3D

@onready var visual_root: Node3D = $VisualRoot
@onready var body_mesh: MeshInstance3D = $VisualRoot/Body
@onready var head_mesh: MeshInstance3D = $VisualRoot/Head
@onready var ear_l_mesh: MeshInstance3D = $VisualRoot/EarL
@onready var ear_r_mesh: MeshInstance3D = $VisualRoot/EarR
@onready var tail_mesh: MeshInstance3D = $VisualRoot/Tail
@onready var collar_mesh: MeshInstance3D = $VisualRoot/Collar
@onready var status_label: Label3D = $StatusLabel

var _walk_speed: float = 4.4
var _base_alert_radius: float = 5.5
var _base_command_bark_radius: float = 9.5
var _alert_radius: float = 5.5
var _bark_cooldown: float = 4.5
var _command_bark_radius: float = 9.5
var _home_spot: Vector3 = Vector3(-3.6, 0.0, -4.6)
var _gravity: float = 9.8

var _target_pos: Vector3 = Vector3(-3.6, 0.0, -4.6)
var _has_move_target: bool = false
var _pending_bark_on_arrival: bool = false
var _bark_cd: float = 0.0
var _cues := preload("res://scripts/enemies/house_cues.gd").new()
var _scan_in := 0.
var _attention := 0.
var _look_at := Vector3.ZERO
var _watch_post := Vector3.ZERO
var _watch_left := 0.
var _calm_in := 0.
var _guardian := 0
var _scout := 0
var _call_speed := 4.4
var _heard_outside := {}
var _feint_cd := 0.
var _feint_hop := 0.
var _marked: ThiefNovato
var _team_net: TrapBase
var _scent_left := 0.
var _scent_cd := 0.
var _chamuyo_frame := -1
var _grip_left := 0.
var _cover_left := 0.
var _cover_cd := 0.
var _untying := false
var _patrol_timer: float = 0.0
var _tail_phase: float = 0.0
var _trot_phase: float = 0.0
var _gait_weight := 0.0
var _run_weight := 0.0
var _arrival_pause := 0.0
var _path := PackedVector3Array()
var _path_goal := Vector3.INF
var _path_index := 0
var _replan := 0.
var _listening := 0.
var _stairs_time := 0.
var _caller: BaseCharacter
var _shared_call := false
var _idle_time := 0.0
var _paw_rest_height: Dictionary = {}
var _bark_anim_timer: float = 0.0
var _fiambre_distract_timer: float = 0.0
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _bone_indices: Dictionary = {}
var _bone_rest_rots: Dictionary = {}
var _bone_global_rest_quats: Dictionary = {}
var _root_rest_pos: Vector3 = Vector3.ZERO
var _dog_up_axis: Vector3 = Vector3.UP
var _dog_left_axis: Vector3 = Vector3.LEFT
var _dog_front_axis: Vector3 = Vector3.FORWARD
var _is_initialized: bool = false


var play := preload("res://scripts/characters/tiimo_control.gd").new()


func _ready() -> void:
	add_to_group("tiimo")
	if not ConfigLoader.is_valid:
		return

	var cfg: Dictionary = ConfigLoader.get_tiimo_config()
	_walk_speed = float(cfg.get("walk_speed", 4.4))
	_alert_radius = float(cfg.get("alert_radius", 5.5))
	_base_alert_radius = _alert_radius
	_bark_cooldown = float(cfg.get("bark_cooldown", 4.5))
	_command_bark_radius = float(cfg.get("command_bark_radius", 9.5))
	_base_command_bark_radius = _command_bark_radius
	var home_arr: Array = cfg.get("home_spot", [-3.6, 0.0, -4.6])
	if home_arr.size() >= 3:
		_home_spot = Vector3(float(home_arr[0]), float(home_arr[1]), float(home_arr[2]))
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))

	_apply_palette(cfg)
	_setup_tiimo_model(cfg)
	add_child(_cues)
	add_child(play)
	play.bind(self)
	call_deferred("_register_collision_exceptions")

	if EventBus != null:
		EventBus.tiimo_lured.connect(_on_tiimo_lured)
		EventBus.tiimo_command_requested.connect(_on_tiimo_command_requested)
		EventBus.tiimo_bribed_by_fiambre.connect(_on_tiimo_bribed_by_fiambre)
		EventBus.tiimo_bond_changed.connect(_on_tiimo_bond_changed)
		EventBus.restart_act_requested.connect(_on_restart_act_requested)
		EventBus.phase_changed.connect(_on_phase_changed)
		EventBus.progression_changed.connect(_on_progression_changed)
		EventBus.practiced.connect(_on_practiced)

	_apply_progression_bonuses()
	_refresh_status_label()
	_is_initialized = true


# El destino es el descanso del piso actual hasta completar cada tramo.
func may_enter(at: Vector3) -> bool:
	return at.x >= -36. or GameState.tiimo_bond_level>=3


func _toward(goal: Vector3, delta: float, pace: float) -> Vector3:
	if not may_enter(goal):
		_pending_bark_on_arrival = false
		_has_move_target = false
		_caller = null
		return Vector3.ZERO
	var director := get_tree().get_first_node_in_group("wave_director")
	var house = director.house if director else null
	var here := Vector3(global_position.x,0,global_position.z)
	var target := goal
	if is_instance_valid(house):
		var floor_id: int = house.floor_number(here)
		var to: int = house.floor_number(goal)
		if floor_id != to:
			var link = house.stairways.get(floor_id)
			var next := floor_id+signi(to-floor_id)
			if not is_instance_valid(link) or not link.exits.has(next):
				return Vector3.ZERO
			target = link.global_position
			if here.distance_to(target)<.52:
				_stairs_time += delta
				if _stairs_time >= .35:
					global_position = link.exits[next]
					velocity = Vector3.ZERO
					_stairs_time = 0.
					_path.clear()
					_replan = 0.
				return Vector3.ZERO
		_stairs_time = 0.
		_replan -= delta
		if _replan <= 0. or target.distance_to(_path_goal) > .7:
			_replan = .45
			_path_goal = target
			_path_index = 0
			# Un tabique puede separar dos posiciones contiguas del plano.
			var route := here.distance_to(target)>1.25 or not play._open_ray(here,target)
			_path = house.path(here,target) if route else PackedVector3Array()
		while _path_index < _path.size() and here.distance_to(_path[_path_index]) < .42:
			_path_index += 1
		if _path_index < _path.size():
			var leg := _path[_path_index]-here
			if leg.length() > .01:
				return leg.normalized()*pace
	var step := target-here
	return step.normalized()*minf(pace,step.length()*3.5)


func _physics_process(delta: float) -> void:
	if not _is_initialized:
		return

	if GameState != null and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open):
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	_tail_phase += delta * (14.0 if (GameState != null and GameState.tiimo_bond_level >= 1) else 5.0)
	if tail_mesh != null:
		tail_mesh.rotation.z = sin(_tail_phase) * 0.45

	if _bark_cd > 0.0:
		_bark_cd = maxf(0.0, _bark_cd - delta)
	if _fiambre_distract_timer > 0.0:
		_fiambre_distract_timer = maxf(0.0, _fiambre_distract_timer - delta)

	play.tick(delta)
	if play.on_stairs(delta):
		return
	if GameState.is_ready and GameState.phase == GameState.PHASE_SIEGE:
		_watch(delta)

	var desired := Vector3.ZERO
	var meeting: Vector3 = courage.approach(delta) if courage else Vector3.ZERO
	_listening = maxf(0.,_listening-delta)
	if _pending_bark_on_arrival and _has_move_target and is_instance_valid(_caller):
		# V es compartida en 2P. Si apunta al gemelo atado, ir hacia quien
		# puede desatarlo antes de evaluar la llegada y los obstáculos.
		if _shared_call and _caller.is_captured:
			for sibling: BaseCharacter in get_tree().get_nodes_in_group("twins"):
				if can_cover_for(sibling):
					_caller = sibling
					break
		_target_pos = Vector3(_caller.global_position.x,0,_caller.global_position.z)
	if play.active() and _grip_left <= 0.:
		desired = play.steer(delta)
	elif courage and courage.together:
		desired = meeting
	elif _has_move_target and _listening <= 0:
		var to_t: Vector3 = Vector3(_target_pos.x - global_position.x, 0.0, _target_pos.z - global_position.z)
		var dist: float = to_t.length()
		if dist <= 0.75 and (not _pending_bark_on_arrival or play._open_ray(global_position,_target_pos)):
			_arrival_pause = 0.65
			_has_move_target = false
			if _pending_bark_on_arrival:
				_pending_bark_on_arrival = false
				if can_cover_for(_caller):
					# En la silla evita llamar a otros ladrones sobre los gemelos.
					_cover_left = COVER_SECONDS
				else:
					_emit_bark(_command_bark_radius)
		else:
			var pace := _call_speed if _pending_bark_on_arrival else _walk_speed
			# Si tiene que rodear un muro, la distancia directa no sirve para frenar.
			if dist > .75:
				pace = minf(pace, sqrt(38.0 * (dist - 0.60)))
			desired = _toward(_target_pos,delta,pace)
	elif is_instance_valid(_marked):
		var target := _marked.global_position
		var offset := global_position-target
		offset.y = 0.
		if offset.is_zero_approx():
			offset = _marked.visual_root.global_basis.x
		var goal := _team_net.global_position if _team_net else target + offset.normalized()*.48
		if global_position.distance_to(goal) > .14:
			desired = _toward(goal, delta, _call_speed)
		else:
			visual_root.rotation.y = rotate_toward(visual_root.rotation.y,atan2(offset.x,offset.z),delta*11.)
	elif _listening > 0. or _attention>0.:
		if _attention>0.:
			var turn := global_position-_look_at
			visual_root.rotation.y = rotate_toward(visual_root.rotation.y,atan2(turn.x,turn.z),delta*11.)
		desired = Vector3.ZERO
	elif _arrival_pause > 0.0:
		_arrival_pause = maxf(0.0, _arrival_pause - delta)
	else:
		_patrol_timer += delta
		var offset: Vector3 = Vector3(sin(_patrol_timer * 1.1) * 0.65, 0.0, cos(_patrol_timer * 0.9) * 0.45)
		var idle_goal: Vector3 = _home_spot + offset
		if absf(global_position.x) > 32:
			idle_goal = Vector3(roundf(global_position.x/72.0)*72.0 - 1,0,7)+offset
		if _watch_left>0. and absf(_watch_post.x-global_position.x)<32.:
			idle_goal = _watch_post+offset*.58
		var to_idle: Vector3 = Vector3(idle_goal.x - global_position.x, 0.0, idle_goal.z - global_position.z)
		if to_idle.length() > 0.25:
			desired = _toward(idle_goal,delta,minf(_walk_speed * 0.35, to_idle.length() * 2.4))

	# Primero orienta el pecho. No sale disparado de espaldas al cambiar de objetivo.
	if not desired.is_zero_approx() and not play.courier.working():
		var yaw := atan2(-desired.x, -desired.z)
		visual_root.rotation.y = rotate_toward(visual_root.rotation.y, yaw, delta * 13.0)
		var alignment := -visual_root.basis.z.dot(desired.normalized())
		desired *= smoothstep(0.1, 0.95, alignment)
	var speed := Vector3(velocity.x, 0.0, velocity.z).move_toward(desired, 19.0 * delta)
	velocity.x = speed.x
	velocity.z = speed.z
	move_and_slide()
	var step := get_position_delta()
	if _scout>=3 and GameState.phase==GameState.PHASE_SIEGE:
		_feint_cd = maxf(0.,_feint_cd-delta)
		_feint_hop = maxf(0.,_feint_hop-delta)
		var moved := Vector2(step.x,step.z).length()
		if not _marked and play._chase<=0. and _feint_cd<=0. and _fiambre_distract_timer<=0. and moved>delta and moved<1.:
			_try_feint()
	_update_tiimo_skeleton_anim(delta, Vector2(step.x, step.z).length())


func _try_feint() -> void:
	# Sólo al cruzarle por delante, nunca a través de un mueble ni a un ladrón en la puerta.
	for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		var offset := global_position-thief.global_position
		if offset.length_squared()>.85*.85 or -thief.visual_root.global_basis.z.dot(offset)<.08:
			continue
		var query := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.29,thief.global_position+Vector3.UP*.29,1,[get_rid(),thief.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty() and thief.stumble_over_tiimo():
			_feint_cd = 10.
			_feint_hop = .32
			return


func _emit_bark(radius: float, automatic := false) -> void:
	_bark_cd = _bark_cooldown
	_bark_anim_timer = 0.45
	_cues.bark(self,automatic)
	if EventBus != null:
		# En guardia no atraer al ladrón sobre el escondite de un hermano.
		# La orden explícita sí permite usar a Tiimo como señuelo.
		if not automatic or GameState.tiimo_bond_level<2 or not _near_hideout():
			EventBus.decoy_noise_emitted.emit(global_position, radius, GUARD_BARK if automatic else "tiimo")
		EventBus.tiimo_barked.emit(global_position, radius)
		EventBus.onomatopoeia_requested.emit("ONOM_TIIMO_BARK", global_position + Vector3(0.0, 1.1, 0.0), Color("#fbbf24"))


func _near_hideout() -> bool:
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if twin.is_hidden and global_position.distance_to(twin.global_position)<2.8:
			return true
	return false


func _forget_scent() -> void:
	if _grip_left>0. and is_instance_valid(_marked) and _marked._toy_reaction=="tiimo":
		_marked._state_timer = 0.
	_cover_left = 0.
	_untying = false
	_marked = null
	_team_net = null
	_scent_left = 0.
	_chamuyo_frame = -1
	_grip_left = 0.


func _mark_for_net(thief: ThiefNovato) -> bool:
	var nearest := _alert_radius
	for net: TrapBase in get_tree().get_nodes_in_group("floor_traps"):
		if net.trap_id!="red" or net.placer_id!=InputRouter.CHAR_MAXIMO or net._charges_left<=0 or net.is_queued_for_deletion():
			continue
		var distance := global_position.distance_to(net.global_position)
		if distance < nearest:
			nearest = distance
			_team_net = net
	if not _team_net:
		return false
	_marked = thief
	_scent_left = SCENT_SECONDS
	_scent_cd = 9.
	_replan = 0.
	EventBus.onomatopoeia_requested.emit("ONOM_TIIMO_SCENT", global_position+Vector3.UP, Color("#97e2ce"))
	return true


func _on_practiced(action: String) -> void:
	# El reloj y la radio también hacen ruido a nombre de Constantino.
	# Sólo su Chamuyo produce la señal de práctica al emitir el señuelo.
	if action!="lure" or _scent_left<=0. or not is_instance_valid(_marked) or GameState.is_notebook_open:
		return
	var frame := Engine.get_physics_frames()
	# Si el reloj sonó primero en este mismo cuadro, el ladrón sigue al
	# reloj aunque Constantino haya usado Chamuyo en otro punto de la casa.
	var tino := _find_twin(InputRouter.CHAR_CONSTANTINO)
	if tino and _marked.follows_chamuyo(frame) and _marked._investigate_target.is_equal_approx(tino._last_chamuyo_origin):
		_chamuyo_frame = frame
		_scent_left = LURE_SECONDS


func _tracking(delta: float) -> bool:
	_scent_cd = maxf(0.,_scent_cd-delta)
	if _scent_left<=0. and _grip_left<=0.:
		return false
	if not is_instance_valid(_marked) or _marked.is_queued_for_deletion():
		_forget_scent()
		return false
	if _grip_left>0.:
		_grip_left = maxf(0.,_grip_left-delta)
		if _grip_left>0. and _marked.state==ThiefNovato.State.TRAPPED_BLOCKED:
			if _marked._toy_reaction=="red" or (_marked._toy_reaction=="tiimo" and _within_reach(_marked)):
				return true
	else:
		_scent_left -= delta
		if _scent_left>0. and is_instance_valid(_team_net) and not _team_net.is_queued_for_deletion():
			if _chamuyo_frame>=0 and _marked.follows_chamuyo(_chamuyo_frame):
				return true
			if _chamuyo_frame<0 and _marked.can_follow_decoy():
				return true
	_forget_scent()
	return false


func _within_reach(thief: ThiefNovato) -> bool:
	if global_position.distance_to(thief.global_position)>1.05:
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.29,thief.global_position+Vector3.UP*.29,1,[get_rid(),thief.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _start_grip() -> void:
	_team_net = null
	_scent_left = 0.
	_chamuyo_frame = -1
	_cover_left = 0.
	_untying = false
	_grip_left = GRIP_SECONDS
	_replan = 0.


func try_grip_at_net(thief: ThiefNovato, net: TrapBase) -> bool:
	if _marked!=thief or _team_net!=net or _chamuyo_frame<0 or not thief.follows_chamuyo(_chamuyo_frame):
		return false
	if not _within_reach(thief):
		return false
	# El agarre y la red se superponen. Nunca sumar tres segundos a los ocho.
	_start_grip()
	if thief._has_loot:
		thief.drop_loot()
	return true


func can_cover_for(twin: BaseCharacter) -> bool:
	if GameState.phase!=GameState.PHASE_SIEGE or GameState.tutorial_active or GameState.tiimo_bond_level<2:
		return false
	if _cover_cd>0. or _fiambre_distract_timer>0. or play.active() or not is_instance_valid(twin):
		return false
	return not twin.is_captured and not twin.is_being_carried and may_enter(twin.global_position) and twin._find_captured_sibling_in_range()!=null


func _cover_rescue(delta: float) -> bool:
	if _cover_left<=0.:
		return false
	_cover_left -= delta
	if _cover_left<=0. or not can_cover_for(_caller):
		_forget_scent()
		return false
	if not _caller.is_busy or not is_instance_valid(_caller._rescue_target):
		if _untying:
			_forget_scent()
			return false
		_attention = .18
		_look_at = _caller.global_position
		return true
	_untying = true
	# Sólo sale al cruce mientras el gemelo trabaja en las cuerdas.
	_marked = null
	var nearest := INF
	var clear_path := false
	for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if thief.is_queued_for_deletion() or not thief.can_stumble_over_tiimo():
			continue
		var toward := _caller.global_position-thief.global_position
		var distance := toward.length()
		if distance>=3.6 or (distance>1.8 and toward.dot(thief.velocity)<=0. and thief._target_twin!=_caller):
			continue
		# Si otro llega sin obstáculos, no perder el rescate persiguiendo
		# al más cercano de la habitación vecina.
		var direct := play._open_ray(_caller.global_position,thief.global_position)
		if (clear_path and not direct) or (clear_path==direct and distance>=nearest):
			continue
		nearest = distance
		clear_path = direct
		_marked = thief
	if not _marked:
		_attention = .18
		_look_at = _caller.global_position
	elif _within_reach(_marked) and _marked.stumble_over_tiimo(true):
		_start_grip()
		_cover_cd = 9.
		EventBus.onomatopoeia_requested.emit("ONOM_TIIMO_COVER",global_position+Vector3.UP,Color("#97e2ce"))
	return true


func _watch(delta: float) -> void:
	_attention = maxf(0.,_attention-delta)
	_watch_left = maxf(0.,_watch_left-delta)
	var bond := GameState.tiimo_bond_level
	if bond>=3 or _guardian>=3:
		_calm_in -= delta
		if _calm_in<=0.:
			_calm_in = .25
			var radius := 4.2 if _guardian>=3 else 3.2
			if courage and courage.boosted():
				radius += 1.8
			var relief := (2.6 if bond>=3 else 0.)+(1.35 if _guardian>=3 else 0.)
			for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
				if twin.fear_level>0. and global_position.distance_to(twin.global_position)<radius:
					twin.relieve_fear(relief)
	_cover_cd = maxf(0.,_cover_cd-delta)
	if _tracking(delta) or play.active() or _cover_rescue(delta):
		return
	_scan_in -= delta
	if _fiambre_distract_timer>0. or _scan_in>0.:
		return
	_scan_in = .18
	if _scout>=1:
		_listen_outside()
	if _has_move_target or (_bark_cd>0. and not GameState.knows_trap("red")):
		return
	var best: ThiefNovato
	var range_m := _alert_radius*(1.+bond*.08)
	var nearest := range_m
	var lure_target: ThiefNovato
	var lure_range := range_m if _scent_cd<=0. and bond>=2 and GameState.knows_trap("red") else 0.
	for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if thief.is_queued_for_deletion() or thief.is_fleeing():
			continue
		var distance := global_position.distance_to(thief.global_position)
		if distance<nearest:
			nearest = distance
			best = thief
		# El ladrón que aún fuerza una entrada puede provocar un ladrido,
		# pero no debe tapar el rastro de otro que sí escucha el señuelo.
		if distance<lure_range and thief.can_follow_decoy():
			lure_range = distance
			lure_target = thief
	if not best:
		return
	var marked := lure_target != null and _mark_for_net(lure_target)
	if marked:
		best = lure_target
	if not marked and _bark_cd>0.:
		return
	_look_at = best.global_position
	_attention = .65
	if bond>=1:
		var director := get_tree().get_first_node_in_group("wave_director")
		var house = director.house if director else null
		var at := best.global_position
		if best.state==ThiefNovato.State.BREACHING and is_instance_valid(best._assigned_entry):
			at = best._assigned_entry.get_inside_position()
		if is_instance_valid(house):
			var room: Dictionary = house.room_at(at)
			if not room.is_empty() and not _heard_outside.has(best.get_instance_id()):
				EventBus.approach_heard.emit(room.name)
		if bond>=2:
			# Seguir haciendo rondas por el acceso recién utilizado. No
			# rastrear la posición del intruso después de perder el rastro.
			_watch_post = best._assigned_entry.get_inside_position() if is_instance_valid(best._assigned_entry) else at
			_watch_post.y = 0.
			_watch_left = 9. if bond==2 else 15.
	if not marked:
		_emit_bark(range_m,true)


func _listen_outside() -> void:
	# Oído canino identifica al recién llegado sin iluminarlo ni hacer ruido.
	for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if thief.state!=ThiefNovato.State.BREACHING:
			_heard_outside.erase(thief.get_instance_id())
			continue
		if thief._is_at_entry_breaching or thief._crossing or thief.is_queued_for_deletion():
			continue
		var entrance := thief._assigned_entry
		if not is_instance_valid(entrance) or _heard_outside.has(thief.get_instance_id()):
			continue
		if global_position.distance_to(thief.global_position)>_alert_radius*1.9:
			continue
		var director := get_tree().get_first_node_in_group("wave_director")
		if not director or not is_instance_valid(director.house):
			continue
		var room: Dictionary = director.house.room_at(entrance.get_inside_position())
		if room.is_empty():
			continue
		_heard_outside[thief.get_instance_id()] = true
		_look_at = entrance.global_position
		_attention = .65
		EventBus.approach_heard.emit("%s · %s" % [room.name,tr(thief._display_name_key)])


func _on_tiimo_lured(world_pos: Vector3, bond_gain: int, _item_type: String) -> void:
	_forget_scent()
	_target_pos = Vector3(world_pos.x, 0.0, world_pos.z)
	_has_move_target = true
	_pending_bark_on_arrival = false
	var bonus := ProgressionManager.get_attribute_bonus("tiimo","vinculo")
	var final_gain := roundi(bond_gain*(1.+bonus))
	if GameState != null:
		var leveled_up: bool = GameState.add_tiimo_bond(final_gain)
		if EventBus != null:
			EventBus.onomatopoeia_requested.emit("ONOM_TIIMO_HAPPY", global_position + Vector3(0.0, 1.0, 0.0), Color("#f472b6"))
			if leveled_up:
				EventBus.onomatopoeia_requested.emit("ONOM_TIIMO_LEVEL_UP", global_position + Vector3(0.0, 1.45, 0.0), Color("#4ade80"))


func _on_tiimo_command_requested(caller_id: String) -> void:
	if play.active():
		return
	if GameState == null or GameState.tiimo_bond_level < 1:
		return
	if GameState.is_notebook_open or GameState.in_prologue or GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE,GameState.PHASE_CLEANUP]:
		return
	var caller_node: BaseCharacter = _find_twin(caller_id)
	if caller_node == null:
		return
	if not may_enter(caller_node.global_position):
		play._say("DOG_BASEMENT")
		return
	_forget_scent()
	_caller = caller_node
	_shared_call = InputRouter.coop_mode==InputRouter.MODE_2P_LOCAL and Input.is_action_just_pressed("tiimo_command")
	_attention = 0.
	_watch_left = 0.
	_listening = .29
	_replan = 0.
	_target_pos = Vector3(caller_node.global_position.x, 0.0, caller_node.global_position.z)
	_has_move_target = true
	_pending_bark_on_arrival = true
	_bark_cd = 0.0
	EventBus.practiced.emit("call")


func _on_tiimo_bribed_by_fiambre(world_pos: Vector3, distract_seconds: float) -> void:
	if GameState.tiimo_bond_level >= 3 or (_guardian>=3 and GameState.tiimo_bond_level>=2):
		return
	GameState.album.bribed()
	InputRouter.release_tiimo()
	_forget_scent()
	var duration := distract_seconds*(.55 if GameState.tiimo_bond_level==2 else 1.)
	_fiambre_distract_timer = maxf(_fiambre_distract_timer,duration)
	_attention = 0.
	_target_pos = Vector3(world_pos.x, 0.0, world_pos.z)
	_has_move_target = true
	_pending_bark_on_arrival = false
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_TIIMO_SALAME", global_position + Vector3(0.0, 1.0, 0.0), Color("#f97316"))


func _on_tiimo_bond_changed(_bond_points: int, _bond_level: int, _threshold: int) -> void:
	_refresh_status_label()


func _on_progression_changed(_char_id: String) -> void:
	_apply_progression_bonuses()


func _apply_progression_bonuses() -> void:
	var olfato_bonus := ProgressionManager.get_attribute_bonus("tiimo","olfato")
	_guardian = ProgressionManager.get_branch_tier("tiimo","a")
	_scout = ProgressionManager.get_branch_tier("tiimo","b")
	_alert_radius = _base_alert_radius * (1.0 + olfato_bonus)
	_command_bark_radius = _base_command_bark_radius * (1.0 + olfato_bonus) * (1.2 if _guardian>=1 else 1.)
	_call_speed = _walk_speed * (1.25 if _scout>=2 else 1.)


func _on_phase_changed(phase: String) -> void:
	if phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE,GameState.PHASE_CLEANUP]:
		InputRouter.release_tiimo()
		play.reset()
	if phase!=GameState.PHASE_SIEGE:
		_forget_scent()
		_cover_cd = 0.
		_scent_cd = 0.
		_attention = 0.
		_watch_left = 0.
		_scan_in = 0.
		_calm_in = 0.
		_heard_outside.clear()
		_feint_cd = 0.
		_feint_hop = 0.


func _on_restart_act_requested() -> void:
	play.reset()
	_on_phase_changed(GameState.PHASE_PREP)
	global_position = _home_spot
	velocity = Vector3.ZERO
	_target_pos = _home_spot
	_caller = null
	_replan = 0.
	_stairs_time = 0.
	_listening = 0.
	_path.clear()
	_has_move_target = false
	_pending_bark_on_arrival = false
	_bark_cd = 0.0
	_bark_anim_timer = 0.0
	_arrival_pause = 0.0
	_patrol_timer = 0.0
	_trot_phase = 0.0
	_gait_weight = 0.0
	_run_weight = 0.0
	_tail_phase = 0.0
	_idle_time = 0.0
	face.reset()
	visual_root.rotation.y = 0.0
	_fiambre_distract_timer = 0.0
	_refresh_status_label()


func _find_twin(char_id: String) -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter and (node as BaseCharacter).character_id == char_id:
			return node as BaseCharacter
	return null


func _refresh_status_label() -> void:
	if status_label == null:
		return
	var lvl: int = GameState.tiimo_bond_level if GameState.is_ready else 0
	var pts: int = GameState.tiimo_bond_points if GameState.is_ready else 0
	var thr: int = GameState.tiimo_bond_threshold if GameState.is_ready else 100
	status_label.text = "%s (Nv.%d %d/%d)" % [tr("CHAR_TIIMO"), lvl, pts, thr]
	status_label.visible = lvl < 2


func _register_collision_exceptions() -> void:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is PhysicsBody3D:
			add_collision_exception_with(node as PhysicsBody3D)


func _apply_palette(cfg: Dictionary) -> void:
	var body_col: Color = Color(str(cfg.get("body_color", "#f5f0e6")))
	var ear_col: Color = Color(str(cfg.get("ear_color", "#d6cab8")))
	var collar_col: Color = Color(str(cfg.get("collar_color", "#f59e0b")))
	_set_mesh_mat(body_mesh, body_col, 0.88)
	_set_mesh_mat(head_mesh, body_col, 0.85)
	_set_mesh_mat(tail_mesh, body_col, 0.88)
	_set_mesh_mat(ear_l_mesh, ear_col, 0.85)
	_set_mesh_mat(ear_r_mesh, ear_col, 0.85)
	_set_mesh_mat(collar_mesh, collar_col, 0.5)


func _set_mesh_mat(mesh_node: MeshInstance3D, col: Color, rough: float) -> void:
	if mesh_node == null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mesh_node.material_override = mat


func _setup_tiimo_model(cfg: Dictionary) -> void:
	var model_path: String = str(cfg.get("model_scene_path", ""))
	if model_path == "res://assets/models/characters/tiimo.glb":
		model_path = Face.MODEL.resource_path
	if model_path.is_empty() or not ResourceLoader.exists(model_path) or visual_root == null:
		return
	var packed: PackedScene = load(model_path) as PackedScene
	if packed == null:
		return

	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		return
	instance.name = "ModelRig"
	var m_scale: float = float(cfg.get("model_scale", 0.46))
	var m_yaw: float = float(cfg.get("model_yaw_deg", 180.0))
	instance.scale = Vector3.ONE * m_scale
	instance.rotation_degrees = Vector3(0.0, m_yaw, 0.0)
	visual_root.add_child(instance)
	_model_root = instance

	for ph: Node3D in [body_mesh, head_mesh, ear_l_mesh, ear_r_mesh, tail_mesh, collar_mesh]:
		if ph != null:
			ph.visible = false
	if status_label != null:
		status_label.position.y = float(cfg.get("status_label_height", 0.72))

	_skeleton = _find_skeleton_recursive(instance)
	if _skeleton == null:
		return

	var wanted_bones: Array[String] = [
		"Root", "Spine_0", "Spine_2", "Spine_3", "Spine_4",
		"Head_0", "Head_1", "bone_17", "bone_19",
		"Tail_0", "Tail_1", "Tail_2",
		"0_Left_Limb_0", "0_Left_Limb_1", "0_Left_Limb_2", "0_Left_Limb_3",
		"0_Right_Limb_0", "0_Right_Limb_1", "0_Right_Limb_2", "0_Right_Limb_3",
		"1_Left_Limb_0", "1_Left_Limb_1", "1_Left_Limb_2", "1_Left_Limb_3",
		"1_Right_Limb_0", "1_Right_Limb_1", "1_Right_Limb_2", "1_Right_Limb_3"
	]
	for b_idx: int in range(_skeleton.get_bone_count()):
		var b_name: String = _skeleton.get_bone_name(b_idx)
		for key: String in wanted_bones:
			if b_name.ends_with(":" + key) or b_name.ends_with("_" + key) or b_name == key:
				_bone_indices[key] = b_idx
				_bone_rest_rots[key] = _skeleton.get_bone_rest(b_idx).basis.get_rotation_quaternion()
				var gb: Basis = _skeleton.get_bone_global_rest(b_idx).basis.orthonormalized()
				_bone_global_rest_quats[key] = gb.get_rotation_quaternion()

	if _bone_indices.has("Root"):
		_root_rest_pos = _skeleton.get_bone_rest(int(_bone_indices["Root"])).origin

	_compute_dog_orientation_axes()
	face.bind(_skeleton)
	for key: String in _bone_indices:
		if key.ends_with("_Limb_3"):
			var idx: int = _bone_indices[key]
			_paw_rest_height[idx] = _skeleton.get_bone_global_rest(idx).origin.dot(_dog_up_axis)
	_update_tiimo_skeleton_anim(0.016)


func _find_skeleton_recursive(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for ch: Node in root.get_children():
		var found: Skeleton3D = _find_skeleton_recursive(ch)
		if found != null:
			return found
	return null


func _compute_dog_orientation_axes() -> void:
	var l_pos: Vector3 = _skeleton.get_bone_global_rest(int(_bone_indices["0_Left_Limb_0"])).origin if _bone_indices.has("0_Left_Limb_0") else Vector3.LEFT
	var r_pos: Vector3 = _skeleton.get_bone_global_rest(int(_bone_indices["0_Right_Limb_0"])).origin if _bone_indices.has("0_Right_Limb_0") else Vector3.RIGHT
	_dog_left_axis = (l_pos - r_pos).normalized()
	if _dog_left_axis.length_squared() < 0.01:
		_dog_left_axis = Vector3.LEFT

	_dog_up_axis = (_skeleton.global_basis.inverse() * Vector3.UP).normalized()
	_dog_left_axis = _dog_left_axis.slide(_dog_up_axis).normalized()
	_dog_front_axis = _dog_left_axis.cross(_dog_up_axis).normalized()


func _pose_dog_bone_chain(key: String, parent_world_q: Quaternion, add_world_q: Quaternion) -> Quaternion:
	if not _bone_indices.has(key) or _skeleton == null:
		return parent_world_q
	var b_idx: int = int(_bone_indices[key])
	var rest_rot: Quaternion = _bone_rest_rots[key] as Quaternion
	var g_rest_q: Quaternion = _bone_global_rest_quats[key] as Quaternion
	var q_in_rest_world: Quaternion = parent_world_q.inverse() * add_world_q * parent_world_q
	var q_local_delta: Quaternion = g_rest_q.inverse() * q_in_rest_world * g_rest_q
	_skeleton.set_bone_pose_rotation(b_idx, (rest_rot * q_local_delta).normalized())
	return (add_world_q * parent_world_q).normalized()


func _update_tiimo_skeleton_anim(delta: float, distance: float = 0.0) -> void:
	if _skeleton == null:
		play.courier.pose(delta)
		return

	if _bark_anim_timer > 0.0:
		_bark_anim_timer = maxf(0.0, _bark_anim_timer - delta)

	var horiz_speed := distance / maxf(delta, 0.0001)
	_gait_weight = move_toward(_gait_weight, clampf(horiz_speed / 1.25, 0.0, 1.0), 9.0 * delta)
	_run_weight = move_toward(_run_weight, smoothstep(1.6, _walk_speed, horiz_speed), 6.0 * delta)
	_idle_time += delta
	var trot_weight := _gait_weight
	var stride := lerpf(0.42, 0.97, smoothstep(1.25, _walk_speed, horiz_speed))
	_trot_phase = fposmod(_trot_phase + TAU * distance / stride, TAU)

	if _bone_indices.has("Root"):
		_skeleton.set_bone_pose_position(int(_bone_indices["Root"]), _root_rest_pos)

	var body_pitch := lerpf(cos(_trot_phase * 2.0) * 0.033, sin(_trot_phase) * 0.105, _run_weight) * trot_weight
	var skip := sin(PI*_feint_hop/.32)
	var reach := play.courier.reach()
	body_pitch -= .21*play.sit+.61*reach
	var root_q: Quaternion = _pose_dog_bone_chain("Root", Quaternion.IDENTITY, Quaternion(_dog_front_axis,skip*.19-.1*play.paw)*Quaternion(_dog_left_axis, body_pitch))
	var sp0_q: Quaternion = _pose_dog_bone_chain("Spine_0", root_q, Quaternion(_dog_left_axis, -body_pitch * 0.3-.20*reach))
	var grip := smoothstep(0.,.2,GRIP_SECONDS-_grip_left)*smoothstep(0.,.24,_grip_left)
	var timid: float = courage.timid if courage else 0.
	var joy: float = courage.joy if courage else 0.
	var sniff: float = courage.sniff if courage else 0.
	var sp2_q: Quaternion = _pose_dog_bone_chain("Spine_2", sp0_q, Quaternion(_dog_left_axis,.18*grip+.14*play.sniff+.31*sniff))
	var sp3_q: Quaternion = _pose_dog_bone_chain("Spine_3", sp2_q, Quaternion.IDENTITY)
	var sp4_q: Quaternion = _pose_dog_bone_chain("Spine_4", sp3_q, Quaternion.IDENTITY)

	# Head & Ears (happy bob + bark nod)
	var bark_pulse: float = sin((1.0 - _bark_anim_timer / 0.45) * PI) if _bark_anim_timer > 0.0 else 0.0
	var head_pitch := -bark_pulse * 0.38 + sin(_trot_phase) * 0.05 * trot_weight + sin(_idle_time * 3.8) * 0.035
	var glance := sin(_idle_time * 2.3) * 0.17 * (1.0 - trot_weight)
	head_pitch += .48*grip+play.sniff*(.51+.08*sin(_idle_time*16.))-.22*play.sit
	head_pitch += sniff*(.79+.07*sin(_idle_time*16.))+.18*timid-.29*joy
	glance += .35*timid*sin(_idle_time*6.)
	glance = lerpf(glance, sin(_idle_time*14.)*.07, grip)
	var carrying := play.courier.jaw()
	head_pitch -= .12*carrying-.085*reach
	glance *= 1.-maxf(carrying,reach)
	var h0_q: Quaternion = _pose_dog_bone_chain("Head_0", sp4_q, Quaternion(_dog_up_axis, glance) * Quaternion(_dog_left_axis, head_pitch * 0.45))
	var attentive := maxf(sin(PI*_listening/.29),sin(PI*_attention/.65))
	var chewing := _fiambre_distract_timer>0. and not _has_move_target
	face.live(delta, _idle_time, .54*trot_weight+.46*_run_weight, bark_pulse, attentive, maxf(grip,carrying), chewing)
	if timid>0. or joy>0.:
		face.pose(.34*joy,Face.blink_at(_idle_time),.38*joy,joy-timid,glance)
	var h1_q: Quaternion = _pose_dog_bone_chain("Head_1", h0_q, Quaternion(_dog_left_axis, head_pitch * 0.55) * Quaternion(_dog_front_axis,.32*attentive))

	var ear_flop: float = sin(_trot_phase) * 0.14 * trot_weight + bark_pulse * 0.25 - attentive*.21
	ear_flop += .39*timid-.2*joy
	_pose_dog_bone_chain("bone_17", h1_q, Quaternion(_dog_front_axis, -ear_flop))
	_pose_dog_bone_chain("bone_19", h1_q, Quaternion(_dog_front_axis, ear_flop))

	# Cascading Tail Wag
	var wag_amp: float = 0.42 if (GameState != null and GameState.tiimo_bond_level >= 1) else 0.22
	wag_amp += .29*play.sit
	wag_amp = wag_amp*(1.-.94*timid)+.35*joy
	var wag0: float = sin(_tail_phase) * wag_amp * 0.45
	var wag1: float = sin(_tail_phase - 0.6) * wag_amp * 0.65
	var wag2: float = sin(_tail_phase - 1.2) * wag_amp * 0.85
	var t0_q: Quaternion = _pose_dog_bone_chain("Tail_0", root_q, Quaternion(_dog_up_axis, wag0))
	var t1_q: Quaternion = _pose_dog_bone_chain("Tail_1", t0_q, Quaternion(_dog_up_axis, wag1))
	_pose_dog_bone_chain("Tail_2", t1_q, Quaternion(_dog_up_axis, wag2))

	# Trote en diagonales. Al correr, los pares se agrupan con un pequeño desfase.
	var lead := lerpf(PI, 0.65, _run_weight)
	_pose_leg("0_Left_Limb_", sp3_q, _trot_phase, true)
	_pose_leg("0_Right_Limb_", sp3_q, _trot_phase + lead, true)
	_pose_leg("1_Left_Limb_", root_q, _trot_phase + PI, false)
	_pose_leg("1_Right_Limb_", root_q, _trot_phase + PI + lead, false)

	# Compensar el balanceo con la pata más baja en vez de elevar todo el modelo.
	if not _paw_rest_height.is_empty() and _bone_indices.has("Root"):
		var clearance := INF
		var anchor := Vector3.ZERO
		# Fijar la pata de apoyo mientras se inclina hacia el borde de la mesa.
		if reach > 0. and _bone_indices.has("1_Left_Limb_3"):
			var heel: int = _bone_indices["1_Left_Limb_3"]
			var offset := _skeleton.get_bone_global_rest(heel).origin - _skeleton.get_bone_global_pose(heel).origin
			anchor = offset.slide(_dog_up_axis) * smoothstep(0.,.16,reach)
		for idx: int in _paw_rest_height:
			var paw := _skeleton.get_bone_global_pose(idx).origin
			clearance = minf(clearance, paw.dot(_dog_up_axis) - float(_paw_rest_height[idx]))
		var flight := 0.025 * _run_weight * maxf(0.0, -cos(_trot_phase * 2.0))+.068*skip
		_skeleton.set_bone_pose_position(_bone_indices["Root"], _root_rest_pos + anchor + _dog_up_axis * (flight - clearance))
	play.courier.pose(delta)


func _pose_leg(prefix: String, parent_q: Quaternion, phase: float, front: bool) -> void:
	var swing := sin(phase) * lerpf(0.57, 0.86, _run_weight) * _gait_weight
	var fold := maxf(0.0, cos(phase)) * _gait_weight
	var thigh := -swing + (0.40 if front else -0.40) * fold
	var knee := (-0.82 if front else 0.60) * fold
	var ankle := (0.98 if front else -0.65) * fold
	var lift := play.paw if prefix == "1_Right_Limb_" else 0.
	var reach := play.courier.reach()
	if front:
		thigh -= .23*reach
		knee += .54*reach
		ankle += .34*reach
	else:
		thigh += .57*reach
		knee -= .33*reach
		ankle += .29*reach
		thigh += .77*play.sit+.24*lift
		knee -= 1.10*play.sit+.74*lift
		ankle += .32*play.sit+.52*lift
	var upper := _pose_dog_bone_chain(prefix + "0", parent_q, Quaternion(_dog_front_axis, lift*.97)*Quaternion(_dog_left_axis, thigh))
	var lower := _pose_dog_bone_chain(prefix + "1", upper, Quaternion(_dog_left_axis, knee))
	_pose_dog_bone_chain(prefix + "2", lower, Quaternion(_dog_left_axis, ankle))
