class_name ThiefNovato
extends CharacterBody3D
## IA del Chorro Novato: fuerza entrada desde afuera, patrulla, investiga señuelos, captura y huye al llegar a Moral 0.

const HandFlashlight := preload("res://scripts/characters/hand_flashlight.gd")
const Motion := preload("res://scripts/enemies/thief_motion.gd")
const Shock := preload("res://scripts/enemies/comic_shock.gd")
var _shock: Shock
const WetCoat := preload("res://scripts/enemies/wet_coat.gd")
const Foam := preload("res://scripts/traps/rc_foam.gd")
const PACK_SECONDS := 5.5
const SHRUG_SECONDS := .55

enum State {
	BREACHING,
	ENTERING,
	PATROL,
	INVESTIGATE,
	CHASE,
	GRABBING_TWIN,
	CARRYING_TWIN,
	TRAPPED_STUN,
	TRAPPED_BLOCKED,
	TRAPPED_SLIP,
	FLEEING,
}

@export var enemy_id: String = "chorro_novato"
var model_variant_index: int = 0
var prepared_model: PackedScene
var breach_speed_mult: float = 1.0
var barricade_moral_mult: float = 1.0

var state: State = State.BREACHING
var current_moral: float = 100.0
var max_moral: float = 100.0
var exit_point: Vector3 = Vector3.ZERO
var patrol_waypoints: Array[Vector3] = []

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual_root: Node3D = $VisualRoot
@onready var coat_mesh: MeshInstance3D = $VisualRoot/Coat
@onready var head_mesh: MeshInstance3D = $VisualRoot/Head
@onready var beanie_mesh: MeshInstance3D = $VisualRoot/Beanie
@onready var flashlight_mesh: MeshInstance3D = $VisualRoot/FlashlightMesh
@onready var flashlight_spot: SpotLight3D = $VisualRoot/FlashlightSpot
@onready var vision_cone_mesh: MeshInstance3D = $VisualRoot/VisionConeMesh
@onready var moral_label: Label3D = $MoralLabel

var _walk_speed: float = 2.3
var _chase_speed: float = 3.4
var _flee_speed: float = 5.2
var _turn_speed: float = 8.0
var _vision_range: float = 6.2
var flashlight_remaining := 0.0
var _lamp_base_energy := 0.0
var _unlit_range := 2.1
var trap_awareness := 1.0
var _instinct := preload("res://scripts/enemies/thief_instinct.gd").new()
var _attention := preload("res://scripts/characters/stage_attention.gd").new()
var _witness_at := Vector3.INF
var _signal_partner: ThiefNovato
var _signal_cd := 0.
var _signal_left := 0.
var _signal_reply := 0.
var _signal_at := Vector3.INF
const SIGNAL_SECONDS := .92
const SIGNAL_COOLDOWN := 12.
var _cues := preload("res://scripts/enemies/house_cues.gd").new()
var _listen_in := 0.
var _ambient_cd := 0.
var _following_noise := false
var _taunter: BaseCharacter
var _taunt_escape: BaseCharacter
var _last_seen := Vector3.ZERO
var house: Node3D
var loot: Node3D
var _stealing := 0.0
var _rustle_index := -1
var _frustration_left := 0.
var _failed_grabs := 0
var _toy_reaction := ""
var _shadow_source := Vector3.ZERO
var _net: Node3D
var _wet_coat: WetCoat
var _foam: Foam
var _hop_elapsed := 0.0
var _distraction_cd := 0.0
var _packing_bark_used := false
var _has_loot := false
var _bag: MeshInstance3D
var _lifted_prop: MeshInstance3D
var _prop_rest := Transform3D.IDENTITY
var _path := PackedVector3Array()
var _path_goal := Vector3.INF
var _repath := 0.0
var _vision_half_angle_rad: float = deg_to_rad(32.0)
var _vision_sneak_range_multiplier: float = 0.65
var _lose_sight_seconds: float = 2.4
var _capture_range: float = 1.15
var _gravity: float = 9.8

var _cone_color_patrol: Color = Color("#4ade80")
var _cone_color_alert: Color = Color("#facc15")
var _cone_color_chase: Color = Color("#ef4444")
var _cone_mat: StandardMaterial3D = null
var _cone_surface := ImmediateMesh.new()
var _cone_directions := PackedVector3Array()
var _cone_query: PhysicsRayQueryParameters3D
var _cone_refresh: float = 0.0
var _cone_last_pose: Transform3D
var _in_view: VisibleOnScreenNotifier3D

var _assigned_entry: InteractiveEntry = null
var _crossing := false
var _cross_start := Vector3.ZERO
var _cross_end := Vector3.ZERO
var _cross_progress := 0.0
var _seating := false
var _seat_seconds := 1.45
var _seat_progress := 0.0
var _seat_start := Vector3.ZERO
var _seat_anchor := Vector3.ZERO
var _seat_yaw := 0.0
var _work_phase := 0.0
var _gesture_time := 0.0
var _step_phase := 0.0
var _sack_lift := 0.0
var _penitence_spot: Vector3 = Vector3(-5.0, 0.0, 4.4)
var _rescue_seconds: float = 28.0
var _wp_idx: int = 0
var _target_twin: BaseCharacter = null
var _lose_sight_timer: float = 0.0
var _state_timer: float = 0.0
var _investigate_target: Vector3 = Vector3.ZERO
var _lured_by := ""
var _lure_frame := -1
var _investigate_wait: float = 0.0
var _slide_velocity: Vector3 = Vector3.ZERO
var _slip_duration: float = 0.0
var _avoid_timer: float = 0.0
var _avoid_sign: float = 1.0
var _stuck_check_timer: float = 0.0
var _last_check_pos: Vector3 = Vector3.ZERO
var _flee_elapsed: float = 0.0
var _routed_emitted: bool = false
var _fall_recovery_y: float = -2.0
var _street_flee_z: float = -14.2
var _divider_x: float = 1.0
var _divider_pass_z: float = -1.8
var _north_wall_z: float = -5.9
var _breach_arrive_radius: float = 0.65
var _breach_approach_timeout: float = 5.5
var _patrol_stuck_skip_seconds: float = 2.2
var _investigate_stuck_abort_seconds: float = 2.4
var _breach_approach_elapsed: float = 0.0
var _state_stuck_timer: float = 0.0
var is_sketched: bool = false
var sketch_damage_mult: float = 1.0
var taunt_window_remaining: float = 0.0
var taunted_this_hit: bool = false
var _enrage_timer: float = 0.0
var _enrage_speed_mult: float = 1.0
var _carried_twin: BaseCharacter = null
var _qte_timer: float = 0.0
var _qte_duration: float = 2.2
var _qte_cursor: float = 0.0
var _qte_cursor_dir: float = 1.0
var _qte_cursor_speed: float = 1.15
var _qte_sweet_min: float = 0.36
var _qte_sweet_max: float = 0.64
var _escape_immunity_seconds: float = 2.2
var _escape_push_distance: float = 1.45
var _escape_enrage_speed_mult: float = 1.32
var _escape_enrage_seconds: float = 5.5
var _escape_stagger_seconds: float = 0.65
var _carry_speed_mult: float = 0.72
var _carry_deliver_radius: float = 0.95
var _carry_offset: Vector3 = Vector3(0.0, 0.42, -0.52)
var _lift_elapsed: float = 0.0
var _grab_start: Vector3
var _grab_facing: float
var _carry_waypoints: Array[Vector3] = []
var _carry_path := PackedVector3Array()
var _carry_step: int = 0
var _can_bribe_tiimo: bool = false
var _fiambre_bribe_radius: float = 5.5
var _fiambre_bribe_cooldown: float = 12.0
var _fiambre_distract_seconds: float = 6.0
var _fiambre_cd: float = 0.0
var _slice: Node3D
var _bait_point := Vector3.ZERO
var _release_point := Vector3.ZERO
var _toss_time := 0.
var _moral_label_mode: String = "lit_only"
var _moral_label_lit_half_angle_rad: float = deg_to_rad(34.0)
var _display_name_key: String = "ENEMY_NOVATO"
var _resists_bolitas_stun: bool = false
var _bolitas_damage_mult: float = 1.0
var _taunt_moral_mult: float = 1.0
var _shrug_anim_timer: float = 0.0
var _is_at_entry_breaching: bool = false
var _model_root: Node3D = null
var _face := preload("res://scripts/characters/facial_performance.gd").new()
var _skeleton: Skeleton3D = null
var _retarget_animator: HumanoidAnimator = null
const PROFILE_BONE_ALIAS: Dictionary = {
	"Spine1": "Chest", "Spine2": "UpperChest",
	"LeftArm": "LeftUpperArm", "LeftForeArm": "LeftLowerArm", "RightArm": "RightUpperArm", "RightForeArm": "RightLowerArm",
	"LeftUpLeg": "LeftUpperLeg", "LeftLeg": "LeftLowerLeg", "RightUpLeg": "RightUpperLeg", "RightLeg": "RightLowerLeg",
}
var _bone_indices: Dictionary = {}
var _bone_rest_rots: Dictionary = {}
var _bone_global_rest_bases: Dictionary = {}
var _bone_global_rest_quats: Dictionary = {}
var _hips_rest_pos: Vector3 = Vector3.ZERO
var _anim_up_axis: Vector3 = Vector3.UP
var _anim_left_axis: Vector3 = Vector3.LEFT
var _anim_front_axis: Vector3 = Vector3.BACK
var _l_arm_down_axis: Vector3 = Vector3.BACK
var _r_arm_down_axis: Vector3 = Vector3.FORWARD
var _model_arm_down_deg: float = 18.0
var _anim_phase: float = 0.0
var _hand_flashlight: HandFlashlight
var _is_initialized: bool = false


func _ready() -> void:
	add_to_group("enemies")
	if not ConfigLoader.is_valid:
		push_error("[ThiefNovato] FAIL FAST: ConfigLoader no es valido.")
		return

	var cfg: Dictionary = ConfigLoader.get_enemy_config(enemy_id)
	if cfg.is_empty():
		return

	var wave_cfg: Dictionary = ConfigLoader.get_act1_wave_config()
	for point in wave_cfg.get("carry_waypoints", []):
		if point is Array and point.size() == 3:
			_carry_waypoints.append(Vector3(point[0], point[1], point[2]))
	_fall_recovery_y = float(wave_cfg.get("fall_recovery_y", -2.0))
	_street_flee_z = float(wave_cfg.get("street_flee_z", -14.2))
	_divider_x = float(wave_cfg.get("divider_x", 1.0))
	_divider_pass_z = float(wave_cfg.get("divider_pass_z", -1.8))
	_north_wall_z = float(wave_cfg.get("north_wall_z", -5.9))
	_breach_arrive_radius = float(wave_cfg.get("breach_arrive_radius", 0.65))
	_breach_approach_timeout = float(wave_cfg.get("breach_approach_timeout", 5.5))
	_patrol_stuck_skip_seconds = float(wave_cfg.get("patrol_stuck_skip_seconds", 2.2))
	_investigate_stuck_abort_seconds = float(wave_cfg.get("investigate_stuck_abort_seconds", 2.4))

	_seat_seconds = maxf(0.5, float(ConfigLoader.get_gameplay_timings_config().get("capture_seat_seconds", 1.45)))
	_load_stats(cfg)
	_setup_visuals(cfg)
	trap_awareness = float(cfg.get("trap_awareness", 1.0))
	_instinct.configure(enemy_id,model_variant_index)
	_attention.reset(enemy_id,model_variant_index)
	add_child(_cues)
	_build_vision_cone_mesh()
	if GameState.act > 1 and DisplayServer.get_name() != "headless":
		_in_view = VisibleOnScreenNotifier3D.new()
		# Incluye el alcance de la luz y las dos cámaras de cooperativo.
		_in_view.aabb = AABB(Vector3(-8.,-2.,-8.), Vector3(16.,6.,16.))
		add_child(_in_view)
	_update_moral_label()
	_update_moral_label_visibility()
	if EventBus != null:
		EventBus.decoy_noise_emitted.connect(_on_decoy_noise_emitted)
		EventBus.trap_triggered.connect(_witness_accident)
		if enemy_id=="chorro_jefe":
			EventBus.twin_carry_started.connect(_cancel_taunt_escape)
			EventBus.phase_changed.connect(func(_phase: String): _taunt_escape = null)
	_last_check_pos = global_position
	_apply_outside_stealth_mode(state == State.BREACHING)
	call_deferred("_register_enemy_collision_exceptions")
	_is_initialized = true


func setup_entry(entry: InteractiveEntry, p_patrol_waypoints: Array[Vector3], p_penitence_spot: Vector3, p_rescue_seconds: float, p_start_wp_idx: int = 0) -> void:
	_assigned_entry = entry
	_packing_bark_used = false
	exit_point = entry.get_outside_position()
	patrol_waypoints = p_patrol_waypoints
	_penitence_spot = p_penitence_spot
	_rescue_seconds = p_rescue_seconds
	_breach_approach_elapsed = 0.0
	_state_stuck_timer = 0.0
	_avoid_timer = 0.0
	if not patrol_waypoints.is_empty():
		_wp_idx = posmod(p_start_wp_idx, patrol_waypoints.size())
	state = State.BREACHING
	_apply_outside_stealth_mode(true)
	call_deferred("_register_enemy_collision_exceptions")


func setup_route(p_exit_point: Vector3, p_patrol_waypoints: Array[Vector3], p_penitence_spot: Vector3, p_rescue_seconds: float, p_start_wp_idx: int = 0) -> void:
	exit_point = p_exit_point
	patrol_waypoints = p_patrol_waypoints
	_penitence_spot = p_penitence_spot
	_rescue_seconds = p_rescue_seconds
	_breach_approach_elapsed = 0.0
	_state_stuck_timer = 0.0
	_avoid_timer = 0.0
	if not patrol_waypoints.is_empty():
		_wp_idx = posmod(p_start_wp_idx, patrol_waypoints.size())
	state = State.ENTERING
	_apply_outside_stealth_mode(false)
	call_deferred("_register_enemy_collision_exceptions")


func _register_enemy_collision_exceptions() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node != self and node is PhysicsBody3D:
			var other: PhysicsBody3D = node as PhysicsBody3D
			add_collision_exception_with(other)
			other.add_collision_exception_with(self)


func notice_chance(kind: String, at: Vector3, chance: float) -> float:
	return _instinct.chance(kind,at,chance,trap_awareness,_enrage_timer>0.)


func can_trigger_trap() -> bool:
	return not _crossing and state not in [State.BREACHING, State.FLEEING] and not (state == State.TRAPPED_BLOCKED and _toy_reaction == "red")


func is_fleeing() -> bool:
	return state == State.FLEEING


func _exposed_inside() -> bool:
	if not _is_initialized or is_queued_for_deletion() or GameState.phase != GameState.PHASE_SIEGE or GameState.is_notebook_open:
		return false
	# La hoja reserva el cruce hasta que ambos pies se apoyan del lado interior.
	# Esperar también si lo detuvo otra trampa o si está abriendo para salir.
	if _crossing or _is_at_entry_breaching or _net:
		return false
	return is_instance_valid(house) and not house.room_at(global_position).is_empty()


func can_get_soaked() -> bool:
	return state in [State.ENTERING,State.PATROL,State.INVESTIGATE,State.CHASE,State.GRABBING_TWIN,State.CARRYING_TWIN] and _exposed_inside()


func can_rc_foam() -> bool:
	return can_get_soaked() and not get_tree().paused


func apply_rc_foam() -> bool:
	if not can_rc_foam():
		return false
	# La espuma interrumpe tanto el embalaje como el traslado. Aún con
	# moral suficiente, tiene que dejar la bolsa para limpiarse la cara.
	drop_loot()
	_stop_rustle()
	_target_twin = null
	apply_trap_hit("auto_rc",Foam.HIT,global_position)
	if is_instance_valid(_face.face) and Motion.HEAD_RADIUS.has(_face.id):
		_foam = Foam.new()
		_face.face.add_child(_foam)
		_foam.layers = _face.face.layers
		_foam.bind(_face.PROFILE[_face.id],Motion.HEAD_RADIUS[_face.id])
	_set_cone_color(_cone_color_alert)
	return true


func bucket_damage() -> float:
	return 48. if enemy_id == "chorro_fuerte" else 38.


func _drench() -> void:
	if not is_instance_valid(_wet_coat):
		_wet_coat = WetCoat.new()
		add_child(_wet_coat)
	_wet_coat.soak(self)
	Motion.restore_loot(self)


func get_soaked() -> bool:
	if not can_get_soaked():
		return false
	_drench()
	apply_trap_hit("balde", {
		"moral_damage": bucket_damage(),
		"block_seconds": 4. if enemy_id == "chorro_fuerte" else 3.5,
		"onomatopoeia_key": "ONOM_BUCKET",
	}, global_position)
	if state != State.FLEEING:
		_target_twin = null
		_set_cone_color(_cone_color_alert)
	return true


func fear_shadow(source: Vector3) -> bool:
	# Como el baldazo, el susto necesita los dos pies del lado interior.
	# Un gemelo en brazos, su QTE y la transición de salida siguen intactos.
	if state not in [State.ENTERING,State.PATROL,State.INVESTIGATE,State.CHASE]:
		return false
	if not _exposed_inside() or is_instance_valid(_carried_twin) or _seating:
		return false
	if house.floor_number(source) != house.floor_number(global_position):
		return false
	_shadow_source = source
	_target_twin = null
	_taunter = null
	_enrage_timer = 0.
	_enrage_speed_mult = 1.
	_lured_by = ""
	_path_goal = Vector3.INF
	drop_loot()
	apply_trap_hit("sombra",{"moral_damage":26.,"block_seconds":2.65},source)
	_set_cone_color(_cone_color_alert)
	return true


func apply_environmental_moral_damage(amount: float) -> void:
	if state == State.FLEEING or amount <= 0.0:
		return
	current_moral = maxf(0.0, current_moral - amount)
	_update_moral_label()
	if current_moral <= 0.0:
		_enter_fleeing()


func apply_trap_hit(trap_id: String, trap_cfg: Dictionary, trap_pos: Vector3, extra_mult: float = 1.0) -> void:
	if state == State.FLEEING:
		return
	_instinct.remember(trap_id,trap_pos)

	var resisted := trap_id == "bolitas" and _resists_bolitas_stun
	var drop_bag := _has_loot and trap_id in ["chispa","manguera"]
	if drop_bag:
		drop_loot()
	elif _has_loot and not resisted:
		_enter_fleeing()
		return

	var dmg: float = float(trap_cfg.get("moral_damage", 30.0)) * sketch_damage_mult * extra_mult
	var shout: String = trap_cfg.get("onomatopoeia_key", "")
	if trap_id == "harina" and state == State.TRAPPED_SLIP:
		shout = "ONOM_GHOST"
		dmg *= 1.75
		EventBus.onomatopoeia_requested.emit("ONOM_GHOST",global_position+Vector3.UP*2.15,Color("#fff6cd"))
	_stealing = 0
	if resisted:
		dmg *= _bolitas_damage_mult
	sketch_damage_mult = 1.0
	if ConfigLoader.is_valid:
		taunt_window_remaining = float(ConfigLoader.get_abilities_config().get("constantino_taunt_window_seconds", 3.0))
	else:
		taunt_window_remaining = 3.0
	taunted_this_hit = false
	current_moral = maxf(0.0, current_moral - dmg)
	_update_moral_label()

	if current_moral <= 0.0 and trap_id not in ["chispa","manguera","sombra","auto_rc"]:
		_enter_fleeing()
		return

	if resisted:
		# Las bolitas no cortan el gesto de otra trampa ni sueltan lo que lleva.
		if not _toy_reaction.is_empty():
			return
		_shrug_anim_timer = SHRUG_SECONDS
		_face.say(tr("ONOM_RESIST_BOLITAS"), .82)
		if EventBus != null:
			EventBus.onomatopoeia_requested.emit("ONOM_RESIST_BOLITAS", global_position + Vector3(0.0, 1.9, 0.0), Color("#f59e0b"))
		return

	_clear_toy()
	# La campana y las caídas hacen ruido, sólo algunas trampas provocan un grito.
	match shout:
		"ONOM_GHOST", "ONOM_NET": _face.say(tr(shout), .76)
		"ONOM_BLOCKS", "ONOM_FLOUR", "ONOM_BUCKET", "ONOM_HOSE", "ONOM_RC_FOAM": _face.say(tr(shout), .56)
		_: _face.say("")

	var away_dir: Vector3 = Vector3(global_position.x - trap_pos.x, 0.0, global_position.z - trap_pos.z)
	if away_dir.length_squared() < 0.001 and visual_root != null:
		away_dir = -visual_root.global_transform.basis.z
	away_dir.y = 0.0
	away_dir = away_dir.normalized() if away_dir.length_squared() > 0.001 else Vector3.BACK

	_drop_carried_twin(true, "trapped")

	match trap_id:
		"bolitas":
			_toy_reaction = trap_id
			state = State.TRAPPED_STUN
			_state_timer = float(trap_cfg.get("stun_seconds", 2.2))
			_slide_velocity = away_dir * float(trap_cfg.get("slide_impulse", 4.2))
			if visual_root != null and _skeleton == null:
				visual_root.rotation.x = deg_to_rad(-35.0)
		"bloques", "red", "alarma", "harina", "balde", "chispa", "sombra", "auto_rc":
			if trap_id == "chispa":
				_shock = Shock.new()
				add_child(_shock)
				_shock.bind(self,drop_bag or current_moral<=0.)
			_toy_reaction = trap_id
			_state_timer = float(trap_cfg.block_seconds)
			state = State.TRAPPED_BLOCKED
			_slide_velocity = Vector3.ZERO
			velocity = Vector3.ZERO
			if trap_id == "red":
				_net = preload("res://scripts/traps/elastic_net.gd").new()
				add_child(_net)
				_net.cast_from(trap_pos,_skeleton,collision_shape.shape.height)
		"silla":
			_toy_reaction = trap_id
			state = State.TRAPPED_BLOCKED
			_state_timer = float(trap_cfg.get("block_seconds", 4.0))
			_slide_velocity = Vector3.ZERO
		"detergente", "alfombra", "manguera":
			# El primer golpe sigue el chorro, no la carrera del ladrón.
			if trap_id == "manguera":
				_drench()
				_target_twin = null
			_toy_reaction = trap_id
			state = State.TRAPPED_SLIP
			_state_timer = float(trap_cfg.get("slip_seconds", 2.4))
			_slip_duration = maxf(_state_timer, 0.001)
			var heading: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
			var slip_dir: Vector3 = heading.normalized() if heading.length_squared() > 0.05 else away_dir
			if trap_id == "manguera":
				slip_dir = away_dir
			_slide_velocity = slip_dir * float(trap_cfg.get("slide_speed", 4.6))
			if visual_root != null and _skeleton == null:
				visual_root.rotation.z = deg_to_rad(18.0)


func apply_sketch_mark(bonus_mult: float) -> bool:
	if state == State.FLEEING or is_sketched:
		return false
	is_sketched = true
	sketch_damage_mult = bonus_mult
	_update_moral_label()
	return true


func can_be_taunted() -> bool:
	return not _crossing and state != State.FLEEING and taunt_window_remaining > 0.0 and not taunted_this_hit


func _cancel_taunt_escape(id: String, _carrier: String) -> void:
	# También pierde el intento si lo agarra otro ladrón y se zafa enseguida.
	if id==InputRouter.CHAR_CONSTANTINO:
		_taunt_escape = null


func _check_taunt_escape() -> void:
	if not is_instance_valid(_taunt_escape) or _taunt_escape.is_captured or _taunt_escape.is_being_carried:
		_taunt_escape = null
		return
	# Perder la furia no basta si el Jefe todavía lo está persiguiendo.
	if state!=State.FLEEING and (_enrage_timer>0. or (state==State.CHASE and _target_twin==_taunt_escape)):
		return
	_taunt_escape = null
	GameState.album.unlock("taunt")


func apply_taunt_hit(moral_damage: float, enrage_mult: float, enrage_seconds: float, taunter: BaseCharacter) -> bool:
	if not can_be_taunted():
		return false
	taunted_this_hit = true
	taunt_window_remaining = 0.0
	if enemy_id=="chorro_jefe" and GameState.phase==GameState.PHASE_SIEGE and is_instance_valid(taunter):
		if taunter.character_id==InputRouter.CHAR_CONSTANTINO and not (taunter.is_hidden or taunter.is_captured or taunter.is_being_carried):
			_taunt_escape = taunter
	# Con las manos ocupadas sólo hay un instante para recuperar la bolsa.
	# La nube por sí sola lo demora. Constantino tiene que rematar a tiempo.
	if _has_loot and is_instance_valid(taunter) and not taunter.is_hidden and not taunter.is_captured:
		_enter_fleeing()
		return true
	apply_environmental_moral_damage(moral_damage * _taunt_moral_mult)
	if state != State.FLEEING and taunter != null and not taunter.is_hidden and not taunter.is_captured:
		_enrage_timer = enrage_seconds*_instinct.temper
		_enrage_speed_mult = enrage_mult
		_taunter = taunter
		_last_seen = taunter.global_position
		_drop_carried_twin(true, "taunt")
		if state in [State.TRAPPED_BLOCKED, State.TRAPPED_STUN, State.TRAPPED_SLIP]:
			# El tiempo de persecución empieza cuando vuelve a ponerse de pie.
			_enrage_timer += _state_timer
			return true
		state = State.CHASE
		_target_twin = taunter
		_lose_sight_timer = _lose_sight_seconds
		_set_cone_color(_cone_color_chase)
	return true


func apply_gas_hit(moral_damage: float, stun_seconds: float) -> bool:
	# Durante la entrada, BREACHING distingue el ingreso de una retirada.
	# Una interrupción antes de apoyar los pies adentro falsearía la salida.
	if not can_trigger_trap() or _net:
		return false
	_clear_toy()
	_drop_carried_twin(true, "gas")
	apply_environmental_moral_damage(moral_damage)
	if state != State.FLEEING:
		if _has_loot and not can_be_taunted():
			taunt_window_remaining = float(ConfigLoader.get_abilities_config().get("constantino_taunt_window_seconds",3.))
			taunted_this_hit = false
			_face.say(tr("ONOM_SACK_TAUNT"), 1.12)
			EventBus.onomatopoeia_requested.emit("ONOM_SACK_TAUNT",global_position+Vector3.UP*2.15,Color("#ffde73"))
		elif not _has_loot:
			_stealing = 0.
			Motion.restore_loot(self)
		_toy_reaction = "gas"
		state = State.TRAPPED_STUN
		_state_timer = maxf(_state_timer, stun_seconds)
		_slide_velocity = Vector3.ZERO
	return true


func apply_sound_confusion(moral_damage: float, stun_seconds: float) -> bool:
	if not can_trigger_trap() or _net:
		return false
	_clear_toy()
	_drop_carried_twin(true, "sound")
	apply_environmental_moral_damage(moral_damage)
	if state != State.FLEEING:
		_toy_reaction = "ruido"
		state = State.TRAPPED_STUN
		_state_timer = maxf(_state_timer, stun_seconds)
		_slide_velocity = Vector3.ZERO
		_target_twin = null
		_set_cone_color(_cone_color_alert)
	return true


func _physics_process(delta: float) -> void:
	# Al reiniciar, no volver a colocar al gemelo en brazos antes de queue_free.
	if not _is_initialized or is_queued_for_deletion():
		return

	_update_moral_label_visibility()
	if GameState.is_ready and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open or GameState.phase == GameState.PHASE_VICTORY or GameState.phase == GameState.PHASE_DEFEAT):
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		if not GameState.is_notebook_open:
			_update_thief_skeleton_anim(delta)
		return
	_repath -= delta
	_frustration_left = maxf(0.,_frustration_left-delta)
	_distraction_cd -= delta
	_ambient_cd -= delta
	_instinct.advance(delta,global_position,-visual_root.global_basis.z,current_moral/maxf(1.,max_moral),_enrage_timer>0.)
	_advance_signal(delta)

	if taunt_window_remaining > 0.0:
		taunt_window_remaining = maxf(0.0, taunt_window_remaining - delta)
	if _shrug_anim_timer > 0.0:
		_shrug_anim_timer = maxf(0.0, _shrug_anim_timer - delta)
	if _fiambre_cd > 0.0:
		_fiambre_cd = maxf(0.0, _fiambre_cd - delta)
	if _enrage_timer > 0.0:
		_enrage_timer = maxf(0.0, _enrage_timer - delta)
		if _enrage_timer <= 0.0:
			_enrage_speed_mult = 1.0
			_taunter = null
			_update_moral_label()

	if global_position.y < _fall_recovery_y:
		if state == State.FLEEING:
			_finish_flee()
		else:
			global_position = Vector3(exit_point.x, 0.0, exit_point.z)
			velocity = Vector3.ZERO
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if _crossing:
		_process_passage(delta)
		_update_vision_cone()
		_update_thief_skeleton_anim(delta)
		return

	if _holds_torch():
		flashlight_remaining = maxf(0.0, flashlight_remaining - delta)
		var level := smoothstep(0.0, 4.0, flashlight_remaining)
		flashlight_spot.light_energy = _lamp_base_energy * level
	_is_at_entry_breaching = false
	if state!=State.INVESTIGATE:
		_following_noise = false
	match state:
		State.BREACHING:
			_process_breaching(delta)
		State.ENTERING, State.PATROL:
			_process_patrol_or_enter(delta)
			_try_bribe_tiimo()
		State.INVESTIGATE:
			_process_investigate(delta)
			_try_bribe_tiimo()
		State.CHASE:
			_process_chase(delta)
			_try_bribe_tiimo()
		State.GRABBING_TWIN:
			_process_grabbing_twin(delta)
		State.CARRYING_TWIN:
			_process_carrying_twin(delta)
		State.TRAPPED_STUN, State.TRAPPED_BLOCKED, State.TRAPPED_SLIP:
			_process_trapped(delta)
		State.FLEEING:
			_process_fleeing(delta)

	if _rustle_index >= 0 and not _packing():
		_stop_rustle()
	if _taunt_escape:
		_check_taunt_escape()
	move_and_slide()
	if not _seating and state in [State.GRABBING_TWIN, State.CARRYING_TWIN] and is_instance_valid(_carried_twin):
		# Seguir el giro y el desplazamiento de este paso de física, sin un cuadro de retraso.
		_lift_elapsed += delta
		# Primero se acerca al cuerpo y recién después se eleva, con el peso en los brazos.
		var reach := smoothstep(.06, .35, _lift_elapsed)
		var lift := smoothstep(.15, .51, _lift_elapsed)
		var offset := _carry_offset
		offset.y += .018 * absf(sin(_step_phase)) + .012 * sin(_gesture_time * 5.0)
		offset.x += .014 * sin(_step_phase)
		var pos := _grab_start.lerp(visual_root.to_global(offset), reach)
		pos.y = lerpf(_grab_start.y, global_position.y + offset.y, lift)
		var facing := lerp_angle(_grab_facing, visual_root.rotation.y + PI, reach)
		_carried_twin.follow_carrier(pos, facing, pos.y - global_position.y)
	_cone_refresh -= delta
	var detailed := _needs_detail()
	_update_vision_cone(detailed)
	_update_thief_skeleton_anim(delta, detailed)


func _process_breaching(delta: float) -> void:
	if _assigned_entry == null:
		_is_at_entry_breaching = false
		state = State.PATROL
		_apply_outside_stealth_mode(false)
		return

	var outward := _assigned_entry.outside_offset.normalized()
	var outside_pos := _entry_stance(outward)
	var to_entry: Vector3 = Vector3(outside_pos.x - global_position.x, 0.0, outside_pos.z - global_position.z)
	if to_entry.length() > _breach_arrive_radius:
		_breach_approach_elapsed += delta
		if _breach_approach_elapsed >= _breach_approach_timeout:
			global_position = Vector3(outside_pos.x, 0.0, outside_pos.z)
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			_is_at_entry_breaching = false
			_steer_toward(outside_pos, _walk_speed, delta, false, -outward)
			return

	_open_entry(outward, _assigned_entry.get_inside_position(), delta)


func _entry_stance(normal: Vector3) -> Vector3:
	var stance := _assigned_entry.global_position + normal * ((collision_shape.shape as CapsuleShape3D).radius + .13)
	if _assigned_entry.is_door:
		# Dejar lugar para el antebrazo entre el pecho y el pomo saliente.
		stance += _assigned_entry.thief_stance_offset()+normal*.082
	return stance


func _open_entry(normal: Vector3, destination: Vector3, delta: float) -> void:
	_is_at_entry_breaching = true
	_face_yaw(atan2(normal.x,normal.z),delta)
	# Alcanzar la hoja con pasos cortos y respetar la cápsula durante el forcejeo.
	var step := ((_entry_stance(normal) - global_position) * 10.).limit_length(_walk_speed)
	velocity.x = step.x
	velocity.z = step.z
	if _assigned_entry.advance_breach(self, delta):
		_start_passage(destination)


func _start_passage(destination: Vector3) -> void:
	if not _assigned_entry.start_passage(self):
		return
	_is_at_entry_breaching = false
	_crossing = true
	_cross_progress = 0.0
	_cross_start = global_position
	_cross_end = destination
	velocity = Vector3.ZERO


func _process_passage(delta: float) -> void:
	var vault := not _assigned_entry.is_door
	_cross_progress = minf(1.0, _cross_progress + delta / (1.18 if vault else 0.86))
	var p := _cross_progress
	var travel := smoothstep(0.1, 0.95, p) if vault else p
	global_position = _cross_start.lerp(_cross_end, travel)
	if vault:
		# Apoyo sobre el alféizar antes de adelantar la segunda pierna.
		global_position.y += 0.98 * smoothstep(0.0, 0.34, p) * (1.0 - smoothstep(0.64, 0.95, p))
	_face_yaw(atan2(_cross_start.x-_cross_end.x,_cross_start.z-_cross_end.z),delta)
	if p < 1.0:
		return
	_crossing = false
	_assigned_entry.end_passage(self)
	if house and state != State.BREACHING:
		if _has_loot:
			var index = house.gateways.find_key(_assigned_entry)
			GameState.record_theft(index if index is int else -1)
		_finish_flee()
		return
	if state == State.BREACHING:
		_breach_approach_elapsed = 0.0
		_state_stuck_timer = 0.0
		_avoid_timer = 0.0
		_last_check_pos = global_position
		state = State.PATROL
		_apply_outside_stealth_mode(false)
		get_tree().call_group("night_storm","wet_entry",_assigned_entry)


func _process_patrol_or_enter(delta: float) -> void:
	if _state_timer > 0.0:
		_state_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		_scan_for_twins(delta)
		return

	_set_cone_color(_cone_color_patrol)
	_scan_for_twins(delta)
	if state == State.CHASE:
		return

	_listen_in -= delta
	if _listen_in<=0. and _ambient_cd<=0. and GameState.phase==GameState.PHASE_SIEGE and not _packing() and not _has_loot:
		_listen_in = .2
		for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
			if twin.is_hidden or twin.is_captured or twin.is_being_carried or twin.is_sneaking or not twin.is_on_floor():
				continue
			var speed := twin.get_real_velocity().length()
			if speed>2.3:
				hear_ambient(twin.global_position,minf(3.9,speed*.83))
				if state==State.INVESTIGATE:
					return

	if house:
		_seek_loot(delta)
		return
	if patrol_waypoints.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		return

	if _state_stuck_timer >= _patrol_stuck_skip_seconds:
		_wp_idx = (_wp_idx + 1) % patrol_waypoints.size()
		_state_stuck_timer = 0.0
		_avoid_timer = 0.0

	var target_wp: Vector3 = patrol_waypoints[_wp_idx]
	var dist_xz: float = Vector2(target_wp.x - global_position.x, target_wp.z - global_position.z).length()
	if dist_xz <= 0.7:
		_wp_idx = (_wp_idx + 1) % patrol_waypoints.size()
		_state_stuck_timer = 0.0
		_avoid_timer = 0.0
		state = State.PATROL
		target_wp = patrol_waypoints[_wp_idx]

	_steer_toward(_resolve_nav_waypoint(target_wp), _walk_speed, delta)


func _seek_loot(delta: float) -> void:
	if _has_loot:
		if _sack_lift < .64 and _retarget_animator and _retarget_animator.is_valid:
			velocity = Vector3.ZERO
			if _sack_lift > .25:
				var to_exit := global_position-_assigned_entry.global_position
				_face_yaw(atan2(to_exit.x,to_exit.z),delta)
			return
		_leave_house(delta, _walk_speed * 0.85)
		return
	var dist := global_position.distance_to(loot.global_position)
	if dist > 0.91:
		_stealing = 0.0
		_steer_toward(_resolve_nav_waypoint(loot.global_position), _walk_speed, delta)
		return
	var look := loot.global_position - global_position
	_face_yaw(atan2(-look.x,-look.z),delta)
	look.y = .0
	velocity = look.normalized()*clampf((look.length()-Motion.pack_distance(self))*10.,.0,_walk_speed)
	if _rustle_index < 0 and GameState.act >= 4 and GameState.phase == GameState.PHASE_SIEGE and _stealing < PACK_SECONDS and is_instance_valid(house):
		var index = house.gateways.find_key(_assigned_entry)
		if index is int:
			_rustle_index = index
			EventBus.loot_rustle.emit(index, PACK_SECONDS - _stealing)
	_stealing += delta
	if _stealing >= PACK_SECONDS:
		_has_loot = true
		loot.hide()
		_sack_lift = 0.
		_bag = preload("res://scripts/world/home_furniture.gd").spawn(visual_root,"Bolsa")


func _stop_rustle() -> void:
	if _rustle_index >= 0:
		EventBus.loot_rustle.emit(_rustle_index, 0.)
		_rustle_index = -1


func _leave_house(delta: float, speed: float) -> void:
	var inward := _assigned_entry.inside_offset.normalized()
	var threshold := _assigned_entry.global_position + inward * 0.72
	if global_position.distance_to(threshold) > 0.62:
		_steer_toward(_resolve_nav_waypoint(threshold),speed,delta)
		return
	_open_entry(inward, _assigned_entry.get_outside_position(), delta)


func _process_investigate(delta: float) -> void:
	_set_cone_color(_cone_color_alert)
	_scan_for_twins(delta)
	if state == State.CHASE:
		return

	if _state_stuck_timer >= _investigate_stuck_abort_seconds:
		_state_stuck_timer = 0.0
		_avoid_timer = 0.0
		state = State.PATROL
		_set_cone_color(_cone_color_patrol)
		return

	var dist_xz: float = Vector2(_investigate_target.x - global_position.x, _investigate_target.z - global_position.z).length()
	if dist_xz <= 1.35:
		velocity.x = 0.0
		velocity.z = 0.0
		_investigate_wait -= delta
		if _investigate_wait <= 0.0:
			_state_stuck_timer = 0.0
			state = State.PATROL
			_set_cone_color(_cone_color_patrol)
		return

	_steer_toward(_resolve_nav_waypoint(_investigate_target), _walk_speed * 1.15, delta)


func _process_chase(delta: float) -> void:
	var saw_twin: bool = _scan_for_twins(delta)
	if _target_twin == null or _target_twin.is_captured or _target_twin.is_hidden or absf(_target_twin.global_position.x-global_position.x)>34:
		_target_twin = null
		state = State.PATROL
		_set_cone_color(_cone_color_patrol)
		return

	if saw_twin:
		_lose_sight_timer = _lose_sight_seconds
		_set_cone_color(_cone_color_chase)
	else:
		_lose_sight_timer -= delta
		_set_cone_color(_cone_color_alert)
		if _lose_sight_timer <= 0.0:
			_target_twin = null
			state = State.PATROL
			_set_cone_color(_cone_color_patrol)
			return

	var dist_to_twin: float = Vector2(
		_target_twin.global_position.x - global_position.x,
		_target_twin.global_position.z - global_position.z
	).length()
	if dist_to_twin <= _capture_range and saw_twin:
		if not _target_twin.is_grab_immune() and not _target_twin.is_being_carried and not _target_twin.is_captured:
			_begin_grab_twin(_target_twin)
		return

	var eff_speed: float = _chase_speed * (_enrage_speed_mult if _enrage_timer > 0.0 else 1.0)
	# Tras perder el contacto, buscar la última posición observada. Esto
	# permite doblar una esquina a oscuras sin regalar el nuevo escondite.
	_steer_toward(_resolve_nav_waypoint(_last_seen), eff_speed, delta)


func _begin_grab_twin(twin: BaseCharacter) -> void:
	if twin == null or twin.is_captured or twin.is_being_carried or twin.is_grab_immune():
		return
	# El agarre usa los dos brazos. Una persecución fallida no basta para
	# recuperar el objeto, hay que dejar que alcance al gemelo.
	if _has_loot:
		drop_loot()
	_carried_twin = twin
	_seating = false
	_seat_progress = 0.0
	_target_twin = null
	_qte_timer = _qte_duration
	_qte_cursor = 0.0
	_qte_cursor_dir = 1.0
	state = State.GRABBING_TWIN
	_grab_start = twin.global_position
	# El radio de captura puede superar el alcance de los brazos. Completar
	# primero el último paso de la persecución, sin alargar el tiempo del QTE.
	_lift_elapsed = -clampf((global_position.distance_to(_grab_start)-.81)/maxf(.1,_chase_speed),0.,.16)
	_grab_facing = twin.visual_root.rotation.y
	twin.set_being_grabbed(self)
	if EventBus != null:
		_face.say(tr("ONOM_GRABBED"), .72)
		EventBus.onomatopoeia_requested.emit("ONOM_GRABBED", global_position + Vector3(0.0, 1.9, 0.0), Color("#ef4444"))
		EventBus.twin_carry_started.emit(twin.character_id, name)
		EventBus.escape_qte_updated.emit(twin.character_id, true, _qte_cursor, _qte_sweet_min, _qte_sweet_max, 1.0)


func _process_grabbing_twin(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _carried_twin == null or not is_instance_valid(_carried_twin) or _carried_twin.is_captured:
		_carried_twin = null
		state = State.PATROL
		return

	if _lift_elapsed < .33:
		var aim := global_position - _grab_start
		aim.y = 0.
		var remaining := aim.length()-absf(_carry_offset.z)
		if _lift_elapsed < .19 and remaining > 0.:
			var advance := -aim.normalized()*minf(_chase_speed,remaining*15.)
			velocity.x = advance.x
			velocity.z = advance.z
		if aim.length() > .1:
			_face_yaw(atan2(aim.x,aim.z),delta)

	_qte_timer = maxf(0.0, _qte_timer - delta)
	_qte_cursor += _qte_cursor_dir * _qte_cursor_speed * delta
	if _qte_cursor >= 1.0:
		_qte_cursor = 1.0
		_qte_cursor_dir = -1.0
	elif _qte_cursor <= 0.0:
		_qte_cursor = 0.0
		_qte_cursor_dir = 1.0

	if InputRouter.is_ready and InputRouter.is_escape_qte_just_pressed(_carried_twin.character_id):
		if _qte_cursor >= _qte_sweet_min and _qte_cursor <= _qte_sweet_max:
			_succeed_escape_qte()
			return
		else:
			if EventBus != null:
				_carried_twin.speak_line("ONOM_QTE_FAIL", .58)
				EventBus.onomatopoeia_requested.emit("ONOM_QTE_FAIL", global_position + Vector3(0.0, 1.9, 0.0), Color("#f97316"))
			_begin_carrying_twin()
			return

	if EventBus != null:
		EventBus.escape_qte_updated.emit(_carried_twin.character_id, true, _qte_cursor, _qte_sweet_min, _qte_sweet_max, _qte_timer / maxf(0.01, _qte_duration))

	if _qte_timer <= 0.0:
		_begin_carrying_twin()


func _safe_drop_position(twin: BaseCharacter, direction: Vector3, distance: float) -> Vector3:
	# Al levantarlo se desactiva la cápsula. Barrerla desde los pies del
	# ladrón impide que la caída salte un muro o termine dentro de un mueble.
	var origin := Vector3(global_position.x,0.,global_position.z)
	if not is_inside_tree() or not is_instance_valid(twin.collision_shape):
		return origin
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = twin.collision_shape.shape
	query.collision_mask = 1
	query.exclude = [get_rid(),twin.get_rid()]
	query.margin = .015
	query.transform = Transform3D(Basis(),origin+Vector3.UP*.03)*twin.collision_shape.transform
	var space := get_world_3d().direct_space_state
	var best := origin
	var longest := 0.
	for angle: float in [0.,PI*.25,-PI*.25,PI*.5,-PI*.5,PI*.75,-PI*.75,PI]:
		query.motion = direction.rotated(Vector3.UP,angle)*distance
		var reach := space.cast_motion(query)[0]
		if reach<=longest:
			continue
		var landing := origin+query.motion*reach
		if house and house.room_at(landing).is_empty():
			continue
		best = landing
		longest = reach
		if reach>=1.:
			break
	return best


func _register_escape() -> void:
	# Sólo cuentan escapes ganados contra el mismo ladrón. Un rescate,
	# un cambio de planta o perder al perseguido no suman otro fallo.
	if GameState.act != 6 or GameState.selected_difficulty not in ["chorros_novatos","banda_del_barrio"]:
		return
	_failed_grabs = _failed_grabs+1 if _frustration_left>0. else 1
	_frustration_left = 14.
	if _failed_grabs < 2:
		return
	# Conservar la animación del traspié. _process_trapped lo hace huir
	# al incorporarse si ya no le queda moral.
	current_moral = maxf(0.,current_moral-40.)
	taunt_window_remaining = float(ConfigLoader.get_abilities_config().get("constantino_taunt_window_seconds",3.))
	taunted_this_hit = false


func _succeed_escape_qte() -> void:
	var freed_twin: BaseCharacter = _carried_twin
	_carried_twin = null
	var push_dir: Vector3 = -visual_root.global_transform.basis.z if visual_root != null else Vector3.FORWARD
	push_dir.y = 0.0
	push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.FORWARD
	if freed_twin != null:
		freed_twin.escape_from_grab(_safe_drop_position(freed_twin,push_dir,_escape_push_distance), _escape_immunity_seconds)
		if EventBus != null:
			EventBus.escape_qte_updated.emit(freed_twin.character_id, false, 0.0, 0.0, 0.0, 0.0)
			EventBus.twin_carry_freed.emit(freed_twin.character_id, "qte_escaped")
			EventBus.onomatopoeia_requested.emit("ONOM_ESCAPED", freed_twin.global_position + Vector3(0.0, 1.7, 0.0), Color("#22c55e"))
		_register_escape()

	_enrage_timer = _escape_enrage_seconds
	_taunter = null
	_enrage_speed_mult = _escape_enrage_speed_mult
	_update_moral_label()
	_target_twin = freed_twin
	_lose_sight_timer = _lose_sight_seconds
	_state_timer = _escape_stagger_seconds
	_slide_velocity = -push_dir * 2.2
	_toy_reaction = "escape"
	_hop_elapsed = 0.
	state = State.TRAPPED_STUN
	_set_cone_color(_cone_color_chase)
	if EventBus != null:
		var line := "ONOM_FRUSTRATED" if _failed_grabs>=2 else "ONOM_ENRAGED"
		_face.say(tr(line), .9)
		EventBus.onomatopoeia_requested.emit(line, global_position + Vector3(0.0, 2.0, 0.0), Color("#ef4444"))


func _begin_carrying_twin() -> void:
	if _carried_twin == null or not is_instance_valid(_carried_twin):
		state = State.PATROL
		return
	_carried_twin.set_being_carried(self)
	_seat_anchor = house.capture_origin(_penitence_spot,_carried_twin) if house else _penitence_spot
	if EventBus != null:
		EventBus.escape_qte_updated.emit(_carried_twin.character_id, false, 0.0, 0.0, 0.0, 0.0)
	state = State.CARRYING_TWIN
	_plan_carry_path()
	_set_cone_color(_cone_color_alert)


## Calcula una ruta sólo al levantar al gemelo o si aparece un obstáculo nuevo.
## Prueba cada tramo con la cápsula del ladrón para dejar espacio al rodear muebles.
func _plan_carry_path() -> void:
	_state_stuck_timer = 0.0
	_avoid_timer = 0.0
	_carry_step = 1
	_carry_path.clear()
	if house:
		return
	var graph := AStar3D.new()
	graph.add_point(0, global_position)
	graph.add_point(1, _carried_twin.seat_position(_seat_anchor))
	for point in _carry_waypoints + patrol_waypoints:
		graph.add_point(graph.get_point_count(), point)
	for i in graph.get_point_count():
		var start := global_transform
		start.origin = graph.get_point_position(i) + Vector3.UP * 0.04
		for j in range(i + 1, graph.get_point_count()):
			var motion := graph.get_point_position(j) - graph.get_point_position(i)
			if not test_move(start, motion, null, 0.02):
				if i == 0 and j == 1:
					return
				graph.connect_points(i, j)
	_carry_path = graph.get_point_path(0, 1)


func _process_carrying_twin(delta: float) -> void:
	if _carried_twin == null or not is_instance_valid(_carried_twin) or _carried_twin.is_captured:
		_carried_twin = null
		state = State.PATROL
		_set_cone_color(_cone_color_patrol)
		return

	var seat := _carried_twin.seat_position(_seat_anchor)
	var offset := seat - global_position
	if _seating or offset.length() <= _carry_deliver_radius:
		if not _seating:
			_seating = true
			_seat_start = _carried_twin.global_position
			_seat_yaw = _carried_twin.visual_root.rotation.y
		velocity = Vector3.ZERO
		# Acompañar el descenso en vez de estirar los brazos desde el borde
		# del radio de entrega. Los movimientos pasan por move_and_slide.
		if _seat_progress < .38 and offset.length()>.57:
			velocity = offset.normalized()*minf(_walk_speed,(offset.length()-.57)*9.)
		_face_yaw(atan2(-offset.x,-offset.z),delta)
		_seat_progress = minf(1.0, _seat_progress + delta / _seat_seconds)
		var lower := smoothstep(0.0, 0.46, _seat_progress)
		var pos := _seat_start.lerp(seat, lower)
		_carried_twin.follow_carrier(pos, lerp_angle(_seat_yaw, PI, lower), pos.y)
		_carried_twin.lower_to_seat(seat, _seat_progress)
		if _seat_progress >= 1.0:
			var victim := _carried_twin
			_carried_twin = null
			_seating = false
			_capture_twin(victim)
		return

	var carry_speed: float = _walk_speed * _carry_speed_mult * (_enrage_speed_mult if _enrage_timer > 0.0 else 1.0)
	if _state_stuck_timer >= 0.7:
		_plan_carry_path()
	while _carry_step < _carry_path.size() and global_position.distance_to(_carry_path[_carry_step]) < 0.20:
		_carry_step += 1
	var target := _carry_path[_carry_step] if _carry_step < _carry_path.size() else _resolve_nav_waypoint(seat)
	_steer_toward(target, carry_speed, delta)


func _drop_carried_twin(freed: bool, reason: String) -> void:
	_seating = false
	if _carried_twin == null or not is_instance_valid(_carried_twin):
		_carried_twin = null
		return
	var twin: BaseCharacter = _carried_twin
	_carried_twin = null
	if EventBus != null:
		EventBus.escape_qte_updated.emit(twin.character_id, false, 0.0, 0.0, 0.0, 0.0)
	if freed:
		# Al salir del árbol VisualRoot ya no tiene transform global.
		var side: Vector3 = global_basis * visual_root.basis.x if visual_root != null else Vector3.RIGHT
		side.y = 0.0
		side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
		twin.release_from_carry(_safe_drop_position(twin,side,.9), _escape_immunity_seconds)
		if EventBus != null:
			EventBus.twin_carry_freed.emit(twin.character_id, reason)
			EventBus.onomatopoeia_requested.emit("ONOM_RESCUED", twin.global_position + Vector3(0.0, 1.6, 0.0), Color("#22c55e"))


func _try_bribe_tiimo() -> void:
	if not _can_bribe_tiimo or _fiambre_cd > 0.0 or _packing() or _has_loot or not _holds_torch():
		return
	if GameState != null and GameState.tiimo_bond_level >= 3:
		return
	for node: Node in get_tree().get_nodes_in_group("tiimo"):
		if not (node is Node3D):
			continue
		var tiimo_pos: Vector3 = (node as Node3D).global_position
		var dist: float = Vector2(tiimo_pos.x - global_position.x, tiimo_pos.z - global_position.z).length()
		if dist <= _fiambre_bribe_radius:
			_fiambre_cd = _fiambre_bribe_cooldown
			var drop_dir: Vector3 = Vector3(tiimo_pos.x - global_position.x, 0.0, tiimo_pos.z - global_position.z)
			drop_dir = drop_dir.normalized() if drop_dir.length_squared() > 0.01 else Vector3.FORWARD
			var bait_pos: Vector3 = global_position + drop_dir * minf(dist, 2.2)
			if _skeleton and _bone_indices.has("LeftHand"):
				_toss_time = 0.
				_bait_point = bait_pos
				_slice = Motion.slice_prop()
				add_child(_slice)
			if EventBus != null:
				_face.say(tr("ONOM_FIAMBRE"), 1.14)
				EventBus.onomatopoeia_requested.emit("ONOM_FIAMBRE", global_position + Vector3(0.0, 1.9, 0.0), Color("#f97316"))
				EventBus.tiimo_bribed_by_fiambre.emit(bait_pos, _fiambre_distract_seconds)
			break


func _clear_toy() -> void:
	if is_instance_valid(_foam):
		_foam.hide()
		_foam.queue_free()
		_foam = null
	if _shock:
		_shock.finish()
		_shock = null
	_shrug_anim_timer = 0.
	if is_instance_valid(_net):
		var director := get_tree().get_first_node_in_group("wave_director")
		if director and is_instance_valid(director.house) and director.house.is_inside_tree():
			_net.reparent(director.house)
			_net.release()
		else:
			_net.queue_free()
		_net = null
	_hop_elapsed = 0
	_toy_reaction = ""


func bump_bins() -> void:
	# Tras transferir parte del impulso, sigue deslizándose hasta frenar.
	_slide_velocity *= .7


func _back_away(delta: float) -> void:
	# Se gira hacia la cortina, da dos ráfagas de pasos y recupera el equilibrio.
	# La cápsula se mueve por move_and_slide y la marcha usa el recorrido real.
	var away := global_position-_shadow_source
	away.y = 0.
	away = away.normalized() if not away.is_zero_approx() else visual_root.global_basis.z
	_face_yaw(atan2(away.x,away.z),delta)
	var speed := 1.85*smoothstep(.26,.56,_hop_elapsed)*smoothstep(.56,1.06,_state_timer)
	speed *= smoothstep(.45,.96,away.dot(visual_root.global_basis.z))
	speed *= 1.-.49*exp(-pow((_hop_elapsed-1.05)*6.,2.))
	if house.room_at(global_position+away*(speed*delta+.11)).is_empty():
		speed = 0.
	velocity.x = away.x*speed
	velocity.z = away.z*speed


func _process_trapped(delta: float) -> void:
	_hop_elapsed += delta
	if _foam:
		_foam.advance(_hop_elapsed)
	if _shock:
		_shock.advance(_hop_elapsed)
	if _net and _state_timer < .38 and not _net.dropped:
		_net.release()
	_state_timer -= delta
	if _toy_reaction == "sombra":
		_back_away(delta)
	elif state == State.TRAPPED_STUN or state == State.TRAPPED_SLIP:
		velocity.x = _slide_velocity.x
		velocity.z = _slide_velocity.z
		_slide_velocity = _slide_velocity.move_toward(Vector3.ZERO, 3.2 * delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if _state_timer <= 0.0:
		if (_shock and _shock.retreat) or current_moral <= 0.:
			_enter_fleeing()
			return
		_clear_toy()
		if visual_root != null:
			visual_root.rotation.x = 0.0
			visual_root.rotation.z = 0.0
		_state_stuck_timer = 0.0
		_avoid_timer = 0.0
		state = State.PATROL
		_target_twin = null
		if _enrage_timer>0. and is_instance_valid(_taunter) and not _taunter.is_captured and not _taunter.is_hidden and not _taunter.is_being_carried:
			_target_twin = _taunter
			state = State.CHASE
			_lose_sight_timer = _lose_sight_seconds
			_set_cone_color(_cone_color_chase)


func _process_fleeing(delta: float) -> void:
	_flee_elapsed += delta
	if house:
		if _flee_elapsed >= 18.0 or (global_position-_assigned_entry.global_position).dot(_assigned_entry.outside_offset) > 0.2:
			_finish_flee()
		else:
			_leave_house(delta, _flee_speed)
		return
	var flee_target: Vector3 = Vector3(exit_point.x, 0.0, _street_flee_z)
	if _assigned_entry != null:
		flee_target = Vector3(_assigned_entry.get_outside_position().x, 0.0, _street_flee_z)
	if _assigned_entry != null and global_position.z > _north_wall_z:
		# No abandonar una hoja a medio abrir si el compañero libera la otra salida.
		if not _assigned_entry.is_open and _assigned_entry.open_progress <= 0.0:
			var alternative := _find_nearest_open_entry()
			if alternative != null:
				_assigned_entry = alternative
		var threshold := _entry_stance(Vector3.BACK)
		if global_position.distance_to(threshold) < 0.28:
			_open_entry(Vector3.BACK, _assigned_entry.get_outside_position(), delta)
			return
		_steer_toward(_resolve_nav_waypoint(threshold), _flee_speed, delta)
	else:
		_steer_toward(flee_target, _flee_speed, delta)
	var dist_exit: float = Vector2(flee_target.x - global_position.x, flee_target.z - global_position.z).length()
	if dist_exit <= 1.1 or _flee_elapsed >= 12.0:
		_finish_flee()


func drop_loot() -> void:
	Motion.restore_loot(self)
	if _has_loot:
		_has_loot = false
		_stealing = 0.
		loot.show()
		_bag.queue_free()


func _enter_fleeing() -> void:
	_clear_toy()
	drop_loot()
	_drop_carried_twin(true, "fleeing")
	state = State.FLEEING
	_repath = 0.
	if _taunt_escape:
		_check_taunt_escape()
	_target_twin = null
	_state_timer = 0.0
	_state_stuck_timer = 0.0
	_avoid_timer = 0.0
	_flee_elapsed = 0.0
	if visual_root != null:
		visual_root.rotation.x = 0.0
		visual_root.rotation.z = 0.0
	_apply_outside_stealth_mode(true)
	if EventBus != null:
		_face.say(tr("ONOM_FLEE"), .89)
		EventBus.onomatopoeia_requested.emit("ONOM_FLEE", global_position + Vector3(0.0, 1.8, 0.0), Color("#facc15"))


func _exit_tree() -> void:
	_stop_rustle()
	Motion.restore_loot(self)
	if _crossing and is_instance_valid(_assigned_entry):
		_assigned_entry.end_passage(self)
	# Un reinicio ya devolvió al gemelo a su posición inicial.
	if is_instance_valid(_carried_twin) and _carried_twin.is_inside_tree() and _carried_twin.is_being_carried:
		_drop_carried_twin(true, "removed")


func _finish_flee() -> void:
	if _routed_emitted:
		return
	_routed_emitted = true
	if GameState != null:
		GameState.register_thief_routed(name, _has_loot)
	queue_free()


func _capture_twin(twin: BaseCharacter) -> void:
	twin.set_captured(_seat_anchor, _rescue_seconds)
	if EventBus != null:
		_face.say(tr("ONOM_CAUGHT"), .64)
		EventBus.onomatopoeia_requested.emit("ONOM_CAUGHT", twin.global_position + Vector3(0.0, 1.5, 0.0), Color("#ef4444"))
	_target_twin = null
	_state_timer = 1.1
	state = State.PATROL
	_set_cone_color(_cone_color_patrol)


func consume_ambush(placer: String) -> bool:
	# Sólo cuenta el ruido que realmente cambió la ruta de este ladrón.
	if state != State.INVESTIGATE or _has_loot:
		return false
	var owner := _lured_by
	_lured_by = ""
	return owner != placer and GameState.twin_exp.has(owner) and GameState.twin_exp.has(placer)


func _witness_accident(kind: String, _damage: float, _effect: String, at: Vector3) -> void:
	if state not in [State.PATROL,State.ENTERING,State.INVESTIGATE,State.CHASE] or _crossing:
		return
	var offset := at-global_position
	if offset.length()>sight_distance() or -visual_root.global_basis.z.dot(offset.normalized())<cos(_vision_half_angle_rad):
		return
	var query := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP,at+Vector3.UP*.4,1,[get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	_instinct.remember(kind,at,true)
	_witness_at = at
	_instinct.startle(-visual_root.global_basis.x.dot(offset))


func hear_ambient(at: Vector3, radius: float) -> void:
	# Un crujido no interrumpe una captura, un robo ni un señuelo deliberado.
	if state not in [State.PATROL,State.ENTERING] or _crossing or _packing() or _has_loot:
		return
	if GameState.phase!=GameState.PHASE_SIEGE or GameState.is_notebook_open or _ambient_cd>0.:
		return
	var distance := at.distance_to(global_position)
	var reach := radius*_instinct.hearing
	if distance>reach or distance<.18:
		return
	var query := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP,at+Vector3.UP*.55,1,[get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# La cápsula del gemelo que produjo el paso también está en la capa 1.
	if not hit.is_empty() and not hit.collider is BaseCharacter and distance>reach*.4:
		return
	_ambient_cd = 4.5
	_following_noise = true
	_witness_at = Vector3.INF
	_instinct.startle(-visual_root.global_basis.x.dot(at-global_position))
	_lured_by = ""
	_investigate_target = Vector3(at.x,0.,at.z)
	_investigate_wait = 1.25
	_state_stuck_timer = 0.
	state = State.INVESTIGATE


func can_follow_decoy() -> bool:
	if _crossing or state not in [State.PATROL, State.ENTERING, State.INVESTIGATE]:
		return false
	if house and (_distraction_cd > 0 or (state == State.INVESTIGATE and not _following_noise)):
		return false
	return true


func follows_chamuyo(frame: int) -> bool:
	if _lured_by != InputRouter.CHAR_CONSTANTINO or _lure_frame != frame or _crossing:
		return false
	# Si lo ve al acercarse a la red, la persecución conserva el mismo cebo.
	return state == State.INVESTIGATE or (state == State.CHASE and is_instance_valid(_target_twin) and _target_twin.character_id == InputRouter.CHAR_CONSTANTINO)


func _on_decoy_noise_emitted(world_pos: Vector3, radius: float, lure_owner := "") -> void:
	if not can_follow_decoy():
		return
	var dist: float = Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z).length()
	if dist <= radius:
		# La guardia puede cortar el embolsado una vez por ladrón. Si vuelve
		# a intentarlo, hace falta dar la orden o preparar otro señuelo.
		var guard := lure_owner == TiimoDog.GUARD_BARK
		if guard and _packing():
			if _packing_bark_used:
				return
			_packing_bark_used = true
		var bark := guard or lure_owner == "tiimo"
		_lured_by = "" if bark else lure_owner
		_lure_frame = Engine.get_physics_frames()
		_following_noise = false
		_distraction_cd = 9.0
		_investigate_target = Vector3(world_pos.x, 0.0, world_pos.z)
		_investigate_wait = 2.5*_instinct.temper
		if bark:
			var grip := ProgressionManager.get_attribute_bonus("tiimo","mordida")
			_investigate_wait *= 1.+grip+(.3 if ProgressionManager.has_skill("tiimo","a",2) else 0.)
		state = State.INVESTIGATE


func can_stumble_over_tiimo() -> bool:
	if state not in [State.ENTERING,State.PATROL,State.INVESTIGATE,State.CHASE]:
		return false
	return not (_crossing or _packing() or _has_loot or _net)


func stumble_over_tiimo(guarding := false) -> bool:
	# Ni la finta ni la cobertura otorgan daño, premios o un rescate automático.
	if not can_stumble_over_tiimo():
		return false
	_clear_toy()
	_toy_reaction = "tiimo" if guarding else "bloques"
	_state_timer = TiimoDog.GRIP_SECONDS if guarding else .85
	_slide_velocity = Vector3.ZERO
	velocity = Vector3.ZERO
	_target_twin = null
	state = State.TRAPPED_BLOCKED
	return true


func _holds_torch() -> bool:
	if _has_loot and _sack_lift < .85:
		return false
	return not _crossing and not _is_at_entry_breaching and not _packing() and state in [State.ENTERING, State.PATROL, State.INVESTIGATE, State.CHASE, State.BREACHING]


func _packing() -> bool:
	return state == State.PATROL and _stealing > 0. and not _has_loot and is_instance_valid(loot)


func torch_lit() -> bool:
	return _holds_torch() and flashlight_remaining > 0.0


func sight_distance() -> float:
	if GameState.power_on:
		return _vision_range
	return lerpf(_unlit_range, _vision_range, smoothstep(0.0, 4.0, flashlight_remaining)) if torch_lit() else _unlit_range


func _can_see_signal(from: ThiefNovato) -> bool:
	if self==from or state!=State.PATROL or _crossing or _packing() or _has_loot or _state_timer>0. or _is_at_entry_breaching:
		return false
	if _enrage_timer>0. or _distraction_cd>0. or _instinct.fear>.55 or is_queued_for_deletion():
		return false
	var offset := from.global_position-global_position
	if offset.length()>minf(sight_distance(),4.8) or -visual_root.global_basis.z.dot(offset.normalized())<cos(_vision_half_angle_rad):
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*1.22,from.global_position+Vector3.UP*1.22,1,[get_rid(),from.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _start_signal() -> void:
	# Sólo una pareja y sólo después del tutorial. El aviso es visual: no
	# sustituye la vista del compañero ni anula los cebos de los jugadores.
	if GameState.act<2 or GameState.phase!=GameState.PHASE_SIEGE or _signal_cd>0. or _has_loot or _packing() or _enrage_timer>0. or is_instance_valid(_slice):
		return
	var distance := INF
	for peer: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if peer._signal_cd>0. or not peer._can_see_signal(self):
			continue
		var d := global_position.distance_squared_to(peer.global_position)
		if d<distance:
			distance = d
			_signal_partner = peer
	if not is_instance_valid(_signal_partner):
		return
	_signal_cd = SIGNAL_COOLDOWN
	_signal_partner._signal_cd = SIGNAL_COOLDOWN
	_signal_left = SIGNAL_SECONDS
	_signal_at = _last_seen


func _advance_signal(dt: float) -> void:
	_signal_cd = maxf(0.,_signal_cd-dt)
	_signal_reply = maxf(0.,_signal_reply-dt)
	if _signal_left<=0.:
		return
	if state!=State.CHASE or _crossing or _has_loot or is_instance_valid(_slice):
		_signal_partner = null
		_signal_left = 0.
		return
	_signal_left = maxf(0.,_signal_left-dt)
	if not is_instance_valid(_signal_partner) or _signal_left>SIGNAL_SECONDS-.38:
		return
	# Cuando el brazo se extiende, el receptor debe seguir mirando. Se
	# investiga la posición original; no se hereda el blanco de la persecución.
	var peer := _signal_partner
	_signal_partner = null
	if not peer._can_see_signal(self):
		return
	peer._signal_reply = .52
	peer._following_noise = true
	peer._lured_by = ""
	peer._investigate_target = _signal_at
	peer._investigate_wait = 1.1
	peer._state_stuck_timer = 0.
	peer.state = State.INVESTIGATE


func _scan_for_twins(_delta: float) -> bool:
	if visual_root == null:
		return false

	var forward_3d: Vector3 = -visual_root.global_transform.basis.z
	var forward_xz: Vector3 = Vector3(forward_3d.x, 0.0, forward_3d.z)
	if forward_xz.length_squared() < 0.001:
		forward_xz = Vector3.FORWARD
	else:
		forward_xz = forward_xz.normalized()

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var best_twin: BaseCharacter = null
	var best_dist: float = INF

	for node: Node in get_tree().get_nodes_in_group("twins"):
		if not (node is BaseCharacter):
			continue
		var twin: BaseCharacter = node as BaseCharacter
		if twin.is_captured or twin.is_hidden or twin.is_being_carried or twin.is_grab_immune():
			continue

		var to_twin: Vector3 = Vector3(twin.global_position.x - global_position.x, 0.0, twin.global_position.z - global_position.z)
		var dist: float = to_twin.length()
		var effective_range: float = sight_distance() * (_vision_sneak_range_multiplier if twin.is_sneaking else 1.0)
		if dist > effective_range or dist < 0.01:
			continue

		var angle: float = forward_xz.angle_to(to_twin.normalized())
		# La luz restablece el alcance de la vista, pero sigue mirando al frente.
		if angle > _vision_half_angle_rad:
			continue

		var ray_from: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
		var ray_to: Vector3 = twin.global_position + Vector3(0.0, 0.45 if twin.is_sneaking else 0.95, 0.0)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1, [get_rid()])
		var hit: Dictionary = space_state.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") == twin:
			if twin==_taunter and _enrage_timer>0.:
				best_twin = twin
				break
			if dist < best_dist:
				best_dist = dist
				best_twin = twin

	if best_twin != null:
		_last_seen = best_twin.global_position
		if state in [State.PATROL,State.ENTERING]:
			_start_signal()
		_target_twin = best_twin
		state = State.CHASE
		_lose_sight_timer = _lose_sight_seconds
		return true

	return false


func _find_nearest_open_entry() -> InteractiveEntry:
	var best: InteractiveEntry = null
	var best_dist: float = INF
	for node: Node in get_tree().get_nodes_in_group("entries"):
		if not (node is InteractiveEntry):
			continue
		var entry: InteractiveEntry = node as InteractiveEntry
		if not entry.is_open:
			continue
		var dist: float = Vector2(entry.global_position.x - global_position.x, entry.global_position.z - global_position.z).length()
		if dist < best_dist:
			best_dist = dist
			best = entry
	return best


func _needs_divider_detour(from_pos: Vector3, to_pos: Vector3) -> bool:
	if (from_pos.x - _divider_x) * (to_pos.x - _divider_x) >= 0.0:
		return false
	var dx: float = to_pos.x - from_pos.x
	if absf(dx) < 0.001:
		return false
	var t: float = (_divider_x - from_pos.x) / dx
	var cross_z: float = lerpf(from_pos.z, to_pos.z, t)
	return cross_z < -3.0 or cross_z > 3.4


func _resolve_nav_waypoint(goal: Vector3) -> Vector3:
	if house:
		if _path_goal.distance_to(goal) > 0.7 or _repath <= 0.0:
			_path_goal = goal
			_path = house.path(global_position,goal,true) if state==State.FLEEING else house.path(global_position,goal)
			_repath = 0.85
		while not _path.is_empty() and global_position.distance_to(_path[0]) < 0.32:
			_path.remove_at(0)
		return _path[0] if not _path.is_empty() else goal
	if global_position.z < _north_wall_z and goal.z > _north_wall_z:
		var entry: InteractiveEntry = _find_nearest_open_entry()
		if entry == null:
			entry = _assigned_entry
		if entry != null:
			var outside_pos: Vector3 = entry.get_outside_position()
			var dist_out: float = Vector2(outside_pos.x - global_position.x, outside_pos.z - global_position.z).length()
			return outside_pos if dist_out > 0.75 else entry.get_inside_position()

	if global_position.z >= _north_wall_z and goal.z < _north_wall_z:
		var exit_entry: InteractiveEntry = _assigned_entry if (_assigned_entry != null and _assigned_entry.is_open) else _find_nearest_open_entry()
		if exit_entry == null:
			exit_entry = _assigned_entry
		if exit_entry != null:
			var e_in: Vector3 = exit_entry.get_inside_position()
			if _needs_divider_detour(global_position, e_in):
				return Vector3(_divider_x, 0.0, _divider_pass_z)
			var dist_in: float = Vector2(e_in.x - global_position.x, e_in.z - global_position.z).length()
			if dist_in > 0.75 and global_position.z > e_in.z + 0.35:
				return e_in
			return exit_entry.get_outside_position()

	if global_position.z >= _north_wall_z and goal.z >= _north_wall_z:
		if _needs_divider_detour(global_position, goal):
			return Vector3(_divider_x, 0.0, _divider_pass_z)

	return goal


func _face_yaw(yaw: float, delta: float) -> void:
	# Cerca de un marco la diferencia puede ser de media vuelta en un solo paso.
	var angle := angle_difference(visual_root.rotation.y,yaw)
	var rate := _turn_speed * (.56 if _has_loot or _carried_twin else .82)
	visual_root.rotation.y += clampf(angle*(1.-exp(-_turn_speed*delta)),-rate*delta,rate*delta)


func _steer_toward(target_pos: Vector3, speed: float, delta: float, allow_avoid: bool = true, facing := Vector3.ZERO) -> void:
	if state in [State.PATROL,State.INVESTIGATE] and not _has_loot:
		speed *= _instinct.walk_factor()
	var desired: Vector3 = Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	var dist_to_target: float = desired.length()
	if dist_to_target < 0.03:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	desired = desired / dist_to_target
	var near_target: bool = dist_to_target < 1.1

	_stuck_check_timer += delta
	if _stuck_check_timer >= 0.35:
		var moved: float = Vector2(global_position.x - _last_check_pos.x, global_position.z - _last_check_pos.z).length()
		if moved < 0.14:
			_state_stuck_timer += 0.35
			if allow_avoid and not near_target and _avoid_timer <= 0.0:
				_avoid_timer = 0.65
				_avoid_sign = -_avoid_sign
		else:
			_state_stuck_timer = 0.0
		_last_check_pos = global_position
		_stuck_check_timer = 0.0

	var move_dir: Vector3 = desired
	if is_on_wall():
		# Al tropezar repetidamente con un gemelo, mirar hacia el contacto
		# en lugar de seguir mirando de costado al deslizarse. La detección
		# normal sigue comprobando el cono, la visibilidad y la inmunidad.
		if _state_stuck_timer >= .35 and state in [State.PATROL,State.ENTERING,State.INVESTIGATE]:
			for i in get_slide_collision_count():
				var twin := get_slide_collision(i).get_collider() as BaseCharacter
				if twin and not twin.is_hidden and not twin.is_captured and not twin.is_being_carried:
					facing = twin.global_position-global_position
					break
		var wall_n: Vector3 = get_wall_normal()
		wall_n.y = 0.0
		if wall_n.length_squared() > 0.001:
			var slide_dir: Vector3 = desired.slide(wall_n.normalized())
			if slide_dir.length_squared() > 0.01:
				move_dir = slide_dir.normalized()
	elif allow_avoid and not near_target and _avoid_timer > 0.0:
		_avoid_timer -= delta
		var perp: Vector3 = Vector3(-desired.z, 0.0, desired.x) * _avoid_sign
		move_dir = (desired * 0.55 + perp * 0.75).normalized()
	elif near_target and _avoid_timer > 0.0:
		_avoid_timer = 0.0

	velocity.x = move_toward(velocity.x, move_dir.x * speed, 18.0 * delta)
	velocity.z = move_toward(velocity.z, move_dir.z * speed, 18.0 * delta)

	if visual_root != null and move_dir.length_squared() > 0.01:
		var forward := move_dir if facing.is_zero_approx() else facing
		_face_yaw(atan2(-forward.x,-forward.z),delta)


func _apply_outside_stealth_mode(outside: bool) -> void:
	if vision_cone_mesh != null:
		vision_cone_mesh.visible = not outside
	if flashlight_spot != null:
		flashlight_spot.visible = not outside


func _load_stats(cfg: Dictionary) -> void:
	_display_name_key = str(cfg.get("display_name_key", "ENEMY_NOVATO"))
	max_moral = float(cfg.get("max_moral", 100.0))
	current_moral = max_moral
	_walk_speed = float(cfg.get("walk_speed", 2.3))
	_chase_speed = float(cfg.get("chase_speed", 3.4))
	_flee_speed = float(cfg.get("flee_speed", 5.2))
	_turn_speed = float(cfg.get("turn_speed", 8.0))
	_vision_range = float(cfg.get("vision_range", 6.2))
	_unlit_range = float(cfg.get("unlit_vision_range", 2.1))
	_lamp_base_energy = flashlight_spot.light_energy
	_vision_half_angle_rad = deg_to_rad(float(cfg.get("vision_half_angle_deg", 32.0)))
	_vision_sneak_range_multiplier = float(cfg.get("vision_sneak_range_multiplier", 0.65))
	_lose_sight_seconds = float(cfg.get("lose_sight_seconds", 2.4))
	_capture_range = float(cfg.get("capture_range", 1.15))
	breach_speed_mult = float(cfg.get("breach_speed_mult", 1.0))
	barricade_moral_mult = float(cfg.get("barricade_moral_mult", 1.0))
	_resists_bolitas_stun = bool(cfg.get("resists_bolitas_stun", false))
	_bolitas_damage_mult = float(cfg.get("bolitas_damage_mult", 1.0))
	_taunt_moral_mult = float(cfg.get("taunt_moral_mult", 1.0))
	_can_bribe_tiimo = bool(cfg.get("can_bribe_tiimo", false))
	_fiambre_bribe_radius = float(cfg.get("fiambre_bribe_radius", 5.5))
	_fiambre_bribe_cooldown = float(cfg.get("fiambre_bribe_cooldown", 12.0))
	_fiambre_distract_seconds = float(cfg.get("fiambre_distract_seconds", 6.0))
	if ConfigLoader.is_valid:
		var ce: Dictionary = ConfigLoader.get_capture_escape_config()
		_qte_duration = float(ce.get("qte_duration_seconds", 2.2))
		_qte_cursor_speed = float(ce.get("qte_cursor_speed", 1.15))
		_qte_sweet_min = float(ce.get("qte_sweet_spot_min", 0.36))
		_qte_sweet_max = float(ce.get("qte_sweet_spot_max", 0.64))
		var difficulty := ConfigLoader.get_difficulty(GameState.selected_difficulty)
		var pad := float(difficulty.get("escape_window_padding",0.))
		if InputRouter.coop_mode == InputRouter.MODE_1P:
			pad += float(ce.get("solo_window_padding",0.))
		_qte_sweet_min = maxf(0.,_qte_sweet_min-pad)
		_qte_sweet_max = minf(1.,_qte_sweet_max+pad)
		_escape_immunity_seconds = float(difficulty.get("escape_immunity_seconds",ce.get("escape_immunity_seconds",2.2)))
		if InputRouter.coop_mode == InputRouter.MODE_1P:
			_escape_immunity_seconds += float(ce.get("solo_immunity_extra",0.))
		_escape_push_distance = float(ce.get("escape_push_distance", 1.45))
		_escape_enrage_speed_mult = float(ce.get("escape_enrage_speed_mult", 1.32))
		_escape_enrage_seconds = float(ce.get("escape_enrage_seconds", 5.5))
		_escape_stagger_seconds = float(ce.get("escape_burglar_stagger_seconds", 0.65))
		_carry_speed_mult = float(ce.get("carry_speed_multiplier", 0.72))
		_carry_deliver_radius = float(ce.get("carry_deliver_radius", 0.95))
		var off_arr: Array = ce.get("carry_offset", [0.0, 0.42, -0.52])
		if off_arr.size() >= 3:
			_carry_offset = Vector3(float(off_arr[0]), float(off_arr[1]), float(off_arr[2]))
	_cone_color_patrol = Color(str(cfg.get("cone_color_patrol", "#4ade80")))
	_cone_color_alert = Color(str(cfg.get("cone_color_alert", "#facc15")))
	_cone_color_chase = Color(str(cfg.get("cone_color_chase", "#ef4444")))
	_moral_label_mode = str(cfg.get("moral_label_mode", "lit_only"))
	_moral_label_lit_half_angle_rad = deg_to_rad(float(cfg.get("moral_label_lit_angle_deg", 34.0)))
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))

	if collision_shape != null and collision_shape.shape is CapsuleShape3D:
		var cap: CapsuleShape3D = (collision_shape.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		cap.height = float(cfg.get("height", 1.65))
		cap.radius = float(cfg.get("radius", 0.34))
		collision_shape.shape = cap
		collision_shape.position.y = cap.height * 0.5
	if moral_label != null:
		moral_label.layers = 2
		moral_label.position.y = float(cfg.get("label_height", 2.05))


func _setup_visuals(cfg: Dictionary) -> void:
	_set_mesh_mat(coat_mesh, Color(str(cfg.get("coat_color", "#2f3640"))), 0.85)
	_set_mesh_mat(head_mesh, Color(str(cfg.get("skin_color", "#e8be9e"))), 0.85)
	_set_mesh_mat(beanie_mesh, Color(str(cfg.get("beanie_color", "#57606f"))), 0.88)

	if flashlight_spot != null:
		flashlight_spot.spot_range = _vision_range * 1.1
		flashlight_spot.spot_angle = rad_to_deg(_vision_half_angle_rad)
		var l_cfg: Dictionary = ConfigLoader.get_lighting_config()
		var optics: Dictionary = l_cfg.get("flashlight_optics", {})
		flashlight_spot.spot_attenuation = float(optics.get("spot_attenuation", 1.65))
		flashlight_spot.spot_angle_attenuation = float(optics.get("spot_angle_attenuation", 2.4))
		flashlight_spot.shadow_blur = float(optics.get("shadow_blur", 2.2))

	_setup_thief_model(cfg)


static func model_variant(cfg: Dictionary, index: int) -> Dictionary:
	var variants: Variant = cfg.get("model_variants", [])
	if variants is Array and not variants.is_empty():
		var item: Variant = variants[posmod(index, variants.size())]
		if item is Dictionary:
			return item
	return {}


static func model_path_for(cfg: Dictionary, index: int) -> String:
	return str(model_variant(cfg,index).get("model_scene_path",cfg.get("model_scene_path","")))


func _setup_thief_model(cfg: Dictionary) -> void:
	var variant_cfg := model_variant(cfg,model_variant_index)

	_display_name_key = str(variant_cfg.get("display_name_key", _display_name_key))
	flashlight_remaining = float(variant_cfg.get("flashlight_seconds", cfg.get("flashlight_seconds", 30.0)))
	_update_moral_label()
	var model_path := model_path_for(cfg,model_variant_index)
	var packed := prepared_model
	prepared_model = null
	if not packed or packed.resource_path != model_path:
		if model_path.is_empty() or not ResourceLoader.exists(model_path):
			return
		packed = load(model_path) as PackedScene
	if packed == null:
		return

	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		return
	instance.name = "ModelRig"
	var m_scale: float = float(variant_cfg.get("model_scale", cfg.get("model_scale", 1.65)))
	var m_yaw: float = float(variant_cfg.get("model_yaw_deg", cfg.get("model_yaw_deg", 180.0)))
	_model_arm_down_deg = float(variant_cfg.get("model_arm_down_deg", cfg.get("model_arm_down_deg", 18.0)))
	instance.scale = Vector3.ONE * m_scale
	instance.rotation_degrees = Vector3(0.0, m_yaw, 0.0)
	if visual_root != null:
		visual_root.add_child(instance)
	else:
		add_child(instance)
	_model_root = instance

	for ph_node: MeshInstance3D in [coat_mesh, head_mesh, beanie_mesh, flashlight_mesh]:
		if ph_node != null:
			ph_node.visible = false

	_skeleton = _find_skeleton_recursive(instance)
	if _skeleton == null:
		return

	var wanted_bones: Array[String] = [
		"Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
		"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
		"RightShoulder", "RightArm", "RightForeArm", "RightHand",
		"LeftUpLeg", "LeftLeg", "LeftFoot",
		"RightUpLeg", "RightLeg", "RightFoot"
	]
	for b_idx: int in range(_skeleton.get_bone_count()):
		var b_name: String = _skeleton.get_bone_name(b_idx)
		for key: String in wanted_bones:
			if b_name == key or b_name == str(PROFILE_BONE_ALIAS.get(key, key)) or b_name.ends_with(":" + key) or b_name.ends_with("_" + key):
				_bone_indices[key] = b_idx
				_bone_rest_rots[key] = _skeleton.get_bone_rest(b_idx).basis.get_rotation_quaternion()
				var gb: Basis = _skeleton.get_bone_global_rest(b_idx).basis.orthonormalized()
				_bone_global_rest_bases[key] = gb
				_bone_global_rest_quats[key] = gb.get_rotation_quaternion()

	if _bone_indices.has("Hips"):
		_hips_rest_pos = _skeleton.get_bone_rest(int(_bone_indices["Hips"])).origin

	_compute_skeleton_orientation_axes()
	_face.bind(_skeleton,instance,model_path.get_file().get_basename())
	_retarget_animator = HumanoidAnimator.new()
	_retarget_animator.name = "HumanoidAnimator"
	add_child(_retarget_animator)
	if _retarget_animator.setup(_skeleton, model_path.get_file().get_basename()):
		var profile: Dictionary = preload("res://assets/models/characters/guantes.res").get_meta("models").get(_face.id,{})
		for side in profile:
			var glove := preload("res://scripts/characters/glove_surface.gd").new()
			if glove.bind_to(_skeleton,profile[side]):
				_retarget_animator.overlay.hands[side].physics.glove = glove
		var axes: Dictionary = _retarget_animator.get_char_axes()
		_anim_left_axis = axes.get("left", _anim_left_axis)
		_anim_up_axis = axes.get("up", _anim_up_axis)
		_anim_front_axis = axes.get("front", _anim_front_axis)
		# Al aparecer ya trae la linterna en la mano. Evitar el salto desde
		# los puños del clip de reposo en los primeros cuadros visibles.
		if _holds_torch():
			_retarget_animator.overlay.guarding = 1.
			_retarget_animator.overlay.flashlight = 1. if torch_lit() else 0.

	if _bone_indices.has("RightHand") and flashlight_spot != null:
		var optics: Dictionary = ConfigLoader.get_lighting_config().get("flashlight_optics", {})
		flashlight_spot.rotation_degrees.x = float(optics.get("pitch_deg", -10.0))
		_hand_flashlight = HandFlashlight.new()
		visual_root.add_child(_hand_flashlight)
		_hand_flashlight.setup(_skeleton, _bone_indices["RightHand"], flashlight_spot, flashlight_spot.rotation.x, m_scale)
	_update_thief_skeleton_anim(0.016)


func _find_skeleton_recursive(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for ch: Node in root.get_children():
		var found: Skeleton3D = _find_skeleton_recursive(ch)
		if found != null:
			return found
	return null


func _compute_skeleton_orientation_axes() -> void:
	var hips_pos: Vector3 = _skeleton.get_bone_global_rest(int(_bone_indices["Hips"])).origin if _bone_indices.has("Hips") else Vector3.ZERO
	var head_pos: Vector3 = _skeleton.get_bone_global_rest(int(_bone_indices["Head"])).origin if _bone_indices.has("Head") else hips_pos + Vector3(0.0, 0.3, 0.0)
	_anim_up_axis = (head_pos - hips_pos).normalized()
	if _anim_up_axis.length_squared() < 0.01:
		_anim_up_axis = Vector3.UP

	var l_arm_pos: Vector3 = _skeleton.get_bone_global_rest(int(_bone_indices["LeftArm"])).origin if _bone_indices.has("LeftArm") else Vector3.LEFT
	var r_arm_pos: Vector3 = _skeleton.get_bone_global_rest(int(_bone_indices["RightArm"])).origin if _bone_indices.has("RightArm") else Vector3.RIGHT
	_anim_left_axis = (l_arm_pos - r_arm_pos).normalized()
	if _anim_left_axis.length_squared() < 0.01:
		_anim_left_axis = Vector3.LEFT
	_anim_front_axis = _anim_left_axis.cross(_anim_up_axis).normalized()

	var l_hand_pos: Vector3 = _skeleton.get_bone_global_rest(int(_bone_indices["LeftHand"])).origin if _bone_indices.has("LeftHand") else l_arm_pos + _anim_left_axis * 0.25
	var r_hand_pos: Vector3 = _skeleton.get_bone_global_rest(int(_bone_indices["RightHand"])).origin if _bone_indices.has("RightHand") else r_arm_pos - _anim_left_axis * 0.25
	var l_dir: Vector3 = (l_hand_pos - l_arm_pos).normalized()
	var r_dir: Vector3 = (r_hand_pos - r_arm_pos).normalized()
	_l_arm_down_axis = l_dir.cross(-_anim_up_axis).normalized()
	if _l_arm_down_axis.length_squared() < 0.01:
		_l_arm_down_axis = _anim_front_axis
	_r_arm_down_axis = r_dir.cross(-_anim_up_axis).normalized()
	if _r_arm_down_axis.length_squared() < 0.01:
		_r_arm_down_axis = -_anim_front_axis


func _pose_bone_chain(key: String, parent_world_q: Quaternion, add_world_q: Quaternion) -> Quaternion:
	if not _bone_indices.has(key) or _skeleton == null:
		return parent_world_q
	var b_idx: int = int(_bone_indices[key])
	var rest_rot: Quaternion = _bone_rest_rots[key] as Quaternion
	var g_rest_q: Quaternion = _bone_global_rest_quats[key] as Quaternion
	var q_in_rest_world: Quaternion = parent_world_q.inverse() * add_world_q * parent_world_q
	var q_local_delta: Quaternion = g_rest_q.inverse() * q_in_rest_world * g_rest_q
	_skeleton.set_bone_pose_rotation(b_idx, (rest_rot * q_local_delta).normalized())
	return (add_world_q * parent_world_q).normalized()


func _update_expression(delta: float) -> void:
	if state == State.FLEEING:
		_face.update(delta, 0, 1. - .38 * smoothstep(.95, 2., _flee_elapsed))
	elif state in [State.TRAPPED_SLIP, State.TRAPPED_STUN, State.TRAPPED_BLOCKED]:
		_trap_expression(delta)
	elif _shrug_anim_timer > 0.:
		_face.update(delta, 2 if enemy_id == "chorro_jefe" else 5, .75)
	elif _enrage_timer > 0. or state in [State.CHASE, State.GRABBING_TWIN] or _is_at_entry_breaching:
		_face.update(delta, 2, clampf(_instinct.temper, .68, 1.))
	elif _instinct.fear > .1 or absf(_instinct.glance) > .1:
		_face.update(delta, 0, maxf(_instinct.fear, absf(_instinct.glance) * .68))
	else:
		_face.update(delta, -1)


func _trap_expression(delta: float) -> void:
	# Compartir el reloj con las poses del cuerpo. El susto anticipa el impacto
	# y el gesto de dolor cede al incorporarse, aun en trampas largas como la red.
	var t := _hop_elapsed
	var anger := 1. if _enrage_timer > 0. else clampf(.68 * _instinct.temper, .45, 1.)
	match _toy_reaction:
		"sombra":
			_face.update(delta,0,.48+.52*smoothstep(.0,.7,_state_timer))
		"chispa":
			_face.update(delta,0 if t<1.12 else 3)
		"detergente", "alfombra", "manguera":
			var fall := 1. - _state_timer / maxf(.001, _slip_duration)
			var impact := .32 if _toy_reaction == "alfombra" else .52
			if _toy_reaction == "manguera":
				impact = .24
			if fall < impact:
				_face.update(delta, 0)
			elif fall < impact + .2:
				_face.update(delta, 3)
			else:
				_face.update(delta, 2, anger)
		"bolitas", "silla":
			var hit := .34 if _toy_reaction == "bolitas" else .19
			if t < hit + .44:
				_face.update(delta, 0 if t < hit else 3)
			else:
				_face.update(delta, 2, anger)
		"red":
			if t < .38:
				_face.update(delta, 0)
			else:
				_face.update(delta, 2, anger * (.81 + .19 * sin(t * 7.4)))
		"bloques":
			_face.update(delta, 3, .26 + .74 * absf(sin(t * 8.)))
		"harina":
			_face.update(delta, 3, .56 + .44 * sin(t * 13.))
		"auto_rc":
			if t < .24:
				_face.update(delta,0)
			elif t < 1.42:
				_face.update(delta,3)
			else:
				_face.update(delta,2,anger)
		"balde":
			if t < (.4 if enemy_id == "chorro_fuerte" else .25):
				_face.update(delta, 0)
			elif t < 2.16:
				_face.update(delta, 3, .86 + .14*cos(t*9.))
			elif t < 2.7:
				_face.update(delta, 0, .76)
			else:
				_face.update(delta, 2, anger)
		"gas":
			_face.update(delta, 3, .53 + .47 * (1. - smoothstep(.3, .84, t)))
		"alarma", "ruido":
			_face.update(delta, 0, 1. - .69 * smoothstep(.21, 1.1, t))
		"tiimo":
			_face.update(delta, 0 if t < .26 else 3)
		"escape":
			_face.update(delta, 3 if t < .19 else 2)
		_:
			_face.update(delta, 3)


func _direct_attention(dt: float, cfg: Dictionary, speed: float, working: bool, trapped: bool) -> void:
	var focus := Vector3.INF
	var eyes_height := (collision_shape.shape as CapsuleShape3D).height*.89
	var busy := working or _crossing or trapped or is_instance_valid(_carried_twin) or _has_loot
	if working or _crossing:
		focus = _attention.hands_target(cfg)
	elif is_instance_valid(_carried_twin):
		focus = _carried_twin.global_position+Vector3.UP*.9
	elif trapped:
		if _toy_reaction == "sombra":
			focus = _shadow_source+Vector3.UP*2.
		elif _toy_reaction in ["alfombra","bolitas","detergente","manguera","silla","bloques","tiimo"]:
			var fell_left := _toy_reaction in ["alfombra","bloques","tiimo"]
			var side := -1. if fell_left else 1.
			# Primero mira el suelo, luego planta el pie de apoyo y se incorpora.
			# El impulso se comprime para reacciones cortas sin cambiar su duración.
			var duration := maxf(.01,_hop_elapsed+_state_timer)
			var recover := 1.-clampf(_state_timer/minf(.66,duration*.48),0.,1.)
			cfg.regain = sin(PI*recover)*.86
			cfg.footing_side = side
			if _hop_elapsed>minf(.25,duration*.25) and recover<.74:
				focus = visual_root.to_global(Vector3(.24*side,.12,-.66))
	elif state==State.CHASE:
		focus = _last_seen+Vector3.UP*.93
		if _signal_left>0. and not busy:
			var elapsed := SIGNAL_SECONDS-_signal_left
			cfg.beckon = smoothstep(0.,.19,elapsed)*smoothstep(0.,.32,_signal_left)
			cfg.point = smoothstep(.18,.43,elapsed)
	elif _witness_at.is_finite() and absf(_instinct.glance)>.05:
		focus = _witness_at+Vector3.UP*.46
	elif state==State.INVESTIGATE:
		if global_position.distance_to(_investigate_target)>1.35:
			focus = _investigate_target+Vector3.UP*.61
		if _signal_reply>0.:
			cfg.head_pitch_add = float(cfg.get("head_pitch_add",0.))+.24*sin(TAU*(1.-_signal_reply/.52))
	var fear := 1. if state==State.FLEEING else maxf(_instinct.fear,.72*absf(_instinct.glance))
	_attention.update(dt,visual_root,eyes_height,focus,fear,cfg,busy,speed/_chase_speed)
	_face.gaze_target = _attention.eyes


func _update_thief_skeleton_anim(delta: float, detailed := true) -> void:
	if _lifted_prop and not _packing():
		Motion.restore_loot(self)
	var fl_on := torch_lit()
	_update_expression(delta)
	if _hand_flashlight != null:
		_hand_flashlight.set_held(_holds_torch(), fl_on)
	else:
		flashlight_spot.visible = fl_on
	if _skeleton == null:
		return

	if _retarget_animator != null and _retarget_animator.is_valid:
		# Sólo se omite el modificador de la pose de marcha. La animación base,
		# la fase de los pasos y cualquier interacción siguen avanzando.
		_retarget_animator.overlay.active = detailed or not _holds_torch() or _has_loot or is_instance_valid(_slice)
		var actual := get_real_velocity()
		var hs := minf(Vector2(actual.x, actual.z).length(),_flee_speed * 1.3)
		var slip := 0.0
		var packing := _packing()
		var working := _is_at_entry_breaching or packing or (_seating and _seat_progress > 0.32)
		var gait := _retarget_animator.overlay.gait
		var startled := _toy_reaction == "sombra"
		if gait:
			gait.backpedal = move_toward(gait.backpedal,1. if startled else 0.,delta*7.)
			gait.brace = move_toward(gait.brace,1. if _is_at_entry_breaching else 0.,delta*9.)
			if startled or (not working and not _crossing and state in [State.PATROL,State.ENTERING,State.BREACHING,State.CHASE,State.INVESTIGATE,State.FLEEING,State.CARRYING_TWIN]):
				_cues.step(self,gait.phase,hs,gait.weight,enemy_id in ["chorro_fuerte","chorro_jefe"],enemy_id=="chorro_acrobata")
		_gesture_time += delta
		_step_phase += delta * hs * 4.9
		_work_phase = _work_phase + delta * (8.0 if packing else 10.0) if working else 0.0
		if _crossing:
			var crouch := 0.0 if _assigned_entry.is_door else 1.-smoothstep(.68,1.,_cross_progress)
			var speed := _cross_start.distance_to(_cross_end)/(.86 if _assigned_entry.is_door else 1.18)
			_retarget_animator.set_locomotion(speed, crouch, 0.1)
		elif _seating:
			_retarget_animator.set_locomotion(0.,smoothstep(.0,.43,_seat_progress),.18)
		elif _is_at_entry_breaching or packing:
			var duck := Motion.pack_crouch(self) if packing else .17 + .065 * sin(_work_phase)
			# El Grandote necesita bajar los hombros para alcanzar el picaporte.
			# El Jefe comparte su resistencia, pero tiene los brazos más largos.
			if not packing and enemy_id == "chorro_fuerte":
				duck += .28
			if not packing and _assigned_entry != null and not _assigned_entry.is_door:
				var fraction := _assigned_entry.opening_fraction()
				duck = maxf(duck, smoothstep(.38,.53,fraction))
			_retarget_animator.set_locomotion(hs, duck)
		elif state == State.FLEEING:
			_retarget_animator.set_locomotion(hs, 0.0, 0.12)
		elif state == State.TRAPPED_STUN:
			if _toy_reaction == "bolitas":
				_retarget_animator.set_locomotion(0.,.64*smoothstep(.12,.52,_hop_elapsed)*smoothstep(0.,.43,_state_timer),.1)
			else:
				_retarget_animator.play_clip("Hit_Chest" if _toy_reaction=="escape" else "Hit_Head",.08)
		elif state == State.TRAPPED_SLIP:
			slip = 1.0 - clampf(_state_timer / _slip_duration, 0.0, 1.0)
			var crouch := smoothstep(.14,.38,slip) * (1.-smoothstep(.41,.78,slip)) if _toy_reaction == "alfombra" else smoothstep(.32,.6,slip)*(1.-smoothstep(.64,.94,slip))
			if _toy_reaction == "manguera":
				# Al chocar pliega las rodillas, pierde el equilibrio y se seca los ojos.
				crouch = smoothstep(.17,.31,slip)*(1.-smoothstep(.42,.76,slip))
				slip = minf(1.,slip*1.53)
			_retarget_animator.set_locomotion(0.0, crouch * 0.72, 0.10)
		elif state == State.TRAPPED_BLOCKED:
			match _toy_reaction:
				"sombra": _retarget_animator.set_locomotion(hs,.21*sin(PI*minf(1.,_hop_elapsed/.35)),.1)
				"bloques": _retarget_animator.set_locomotion(0.,.16,.08)
				"chispa": _retarget_animator.set_locomotion(0.,.59*smoothstep(.38,.62,_hop_elapsed)*smoothstep(.0,.68,_state_timer),.08)
				"harina": _retarget_animator.set_locomotion(0.0,.5+.26*sin(_hop_elapsed*13.),.12)
				"auto_rc":
					var bend := smoothstep(.21,.53,_hop_elapsed)*smoothstep(.18,.66,_state_timer)
					_retarget_animator.set_locomotion(0.,.24*bend,.11)
				"balde":
					var dip := smoothstep(.17,.45,_hop_elapsed)*smoothstep(.14,.86,_state_timer)
					var shiver := .08*sin(_hop_elapsed*17.)*smoothstep(1.97,2.28,_hop_elapsed)
					_retarget_animator.set_locomotion(0.,dip*((.5 if enemy_id == "chorro_fuerte" else .34)+shiver),.1)
				"alarma": _retarget_animator.play_clip("Hit_Head",.09,1.15)
				"red": _retarget_animator.set_locomotion(.0,.39+.26*sin(_hop_elapsed*7.4),.09)
				_: _retarget_animator.set_locomotion(0.,.6*smoothstep(.12,.49,_hop_elapsed)*smoothstep(0.,.68,_state_timer),.1)
		elif state == State.GRABBING_TWIN:
			_retarget_animator.set_locomotion(hs, .86 * (1.0 - smoothstep(.16,.47,_lift_elapsed)))
		elif state == State.CARRYING_TWIN or state == State.CHASE or hs > 0.15:
			_retarget_animator.set_locomotion(hs, 0.0)
		else:
			_retarget_animator.set_locomotion(0.0, 0.0)

		var panic_val: float = 1.0 if state == State.FLEEING and not working and not _crossing else 0.0
		var reacting := state in [State.TRAPPED_BLOCKED,State.TRAPPED_STUN,State.TRAPPED_SLIP] and _toy_reaction not in ["detergente","manguera"]
		var overlay_cfg: Dictionary = {
			"look_ahead": 0. if working or reacting or slip>0. else 1.,
			"flashlight_blend": 1.0 if fl_on else 0.0,
			"vault": _cross_progress if _crossing and not _assigned_entry.is_door else 0.0,
			"slip_progress": slip if _toy_reaction != "alfombra" else 0.,
			"reaction": _toy_reaction if reacting else "",
			"reaction_time": _hop_elapsed,
			"reaction_weight": smoothstep(.0,.32,_state_timer),
			"hop": absf(sin(_hop_elapsed*8.))*smoothstep(0.,.25,_state_timer) if _toy_reaction == "bloques" and reacting else 0.,
			"panic_arms_blend": panic_val,
			"panic_wave": sin(_gesture_time * 15.),
		}
		var patrolling := state in [State.PATROL,State.INVESTIGATE,State.BREACHING,State.ENTERING] and not working and not _crossing
		if _crossing or _is_at_entry_breaching:
			Motion.entry(self,overlay_cfg)
		elif startled:
			var scare := smoothstep(.04,.27,_hop_elapsed)*smoothstep(.08,.63,_state_timer)
			overlay_cfg.reaction = ""
			overlay_cfg.panic_arms_blend = scare
			overlay_cfg.spine_lean_add = -.19*scare
			overlay_cfg.head_pitch_add = -.14*scare
			overlay_cfg.chest_turn = .09*scare*sin(10.*_hop_elapsed)
		elif reacting or state == State.TRAPPED_SLIP:
			Motion.react(self,overlay_cfg)
			_instinct.react(overlay_cfg,_toy_reaction,_hop_elapsed,overlay_cfg.reaction_weight)
		elif is_instance_valid(_carried_twin):
			Motion.carry(self,overlay_cfg)
		elif packing:
			Motion.pack(self,overlay_cfg)
		elif patrolling:
			Motion.patrol(self,overlay_cfg,hs)
			_instinct.observe(overlay_cfg,_gesture_time)
		elif state == State.CHASE:
			overlay_cfg.spine_lean_add = .17 if _enrage_timer>0. else .085
			overlay_cfg.head_pitch_add = .04
			overlay_cfg.guarding = 1.
		if _has_loot and is_instance_valid(_bag):
			Motion.sack(self,overlay_cfg,delta,patrolling or state == State.CHASE)
		if is_instance_valid(_slice):
			Motion.toss(self,overlay_cfg,delta)
		if _holds_torch() and not fl_on:
			# Aun sin batería conserva la linterna, pero apuntando al suelo.
			overlay_cfg.get_or_add("contacts",{}).Right = {"grip":"torch"}
		_direct_attention(delta,overlay_cfg,hs,working,reacting or state==State.TRAPPED_SLIP)
		if _shrug_anim_timer>0. and not working and not _crossing and not is_instance_valid(_carried_twin) and not _has_loot:
			# El Fuerte se ríe y alza los hombros. El Jefe niega con la cabeza,
			# sin abandonar la marcha ni cambiar la dirección del haz de luz.
			var phase := 1.-_shrug_anim_timer/SHRUG_SECONDS
			var shrug := sin(PI*phase)
			overlay_cfg.shrug = shrug
			if enemy_id == "chorro_jefe":
				overlay_cfg.head_yaw_add += .39*sin(TAU*phase)*shrug
			else:
				overlay_cfg.shoulder_lift += .21*shrug
				overlay_cfg.chest_lift -= .11*shrug
		_retarget_animator.apply_overlay(delta, overlay_cfg)
		return

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var base_ref_speed: float = _chase_speed if (state == State.CHASE or state == State.FLEEING) else _walk_speed
	var walk_weight: float = clampf(horiz_speed / maxf(0.5, base_ref_speed), 0.0, 1.0)
	var is_trapped: bool = state in [State.TRAPPED_STUN, State.TRAPPED_BLOCKED, State.TRAPPED_SLIP]
	if is_trapped or _is_at_entry_breaching:
		walk_weight = 0.0

	if state == State.FLEEING:
		_anim_phase += delta * (8.5 + horiz_speed * 2.2)
	elif _is_at_entry_breaching:
		_anim_phase += delta * (6.2 * clampf(breach_speed_mult, 1.0, 2.2))
	elif is_trapped:
		_anim_phase += delta * 11.0
	elif walk_weight > 0.05:
		_anim_phase += delta * (4.0 + horiz_speed * 2.1)
	else:
		_anim_phase += delta * 2.2

	var swing_amp: float = 0.78 if state == State.FLEEING else (0.68 if state == State.CHASE else 0.54)
	var swing: float = sin(_anim_phase) * swing_amp * walk_weight
	var step_lift: float = absf(cos(_anim_phase)) * (0.024 if state == State.FLEEING else 0.014) * walk_weight
	var breath: float = sin(_anim_phase) * 0.025 * (1.0 - walk_weight)
	var breach_pound: float = maxf(0.0, sin(_anim_phase)) if _is_at_entry_breaching else 0.0
	var shrug_pulse: float = sin((_shrug_anim_timer / SHRUG_SECONDS) * PI) if _shrug_anim_timer > 0.0 else 0.0

	var crouch_amt: float = 0.0
	if state == State.TRAPPED_STUN:
		crouch_amt = 0.35
	elif state == State.TRAPPED_SLIP:
		crouch_amt = 0.25
	elif _is_at_entry_breaching:
		crouch_amt = 0.14 + breach_pound * 0.08

	if _bone_indices.has("Hips"):
		var crouch_drop: float = crouch_amt * 0.13
		var hip_offset: Vector3 = _anim_up_axis * (step_lift - crouch_drop)
		_skeleton.set_bone_pose_position(int(_bone_indices["Hips"]), _hips_rest_pos + hip_offset)

	var hip_sway: float = sin(_anim_phase) * 0.05 * walk_weight
	var hip_roll: float = sin(_anim_phase * 1.4) * 0.22 if state == State.TRAPPED_SLIP else 0.0
	var hips_q: Quaternion = _pose_bone_chain("Hips", Quaternion.IDENTITY, Quaternion(_anim_front_axis, hip_sway + hip_roll))

	var spine_lean: float = breath + walk_weight * (0.18 if state == State.CHASE else 0.08)
	var spine_twist: float = -sin(_anim_phase) * 0.09 * walk_weight
	if _is_at_entry_breaching:
		spine_lean = 0.28 + breach_pound * 0.24
		spine_twist = cos(_anim_phase * 0.5) * 0.10
	elif state == State.TRAPPED_STUN:
		spine_lean = -0.36 + sin(_anim_phase) * 0.12
		spine_twist = cos(_anim_phase) * 0.22
	elif state == State.TRAPPED_SLIP:
		spine_lean = -0.22
		spine_twist = sin(_anim_phase * 1.3) * 0.28
	elif state == State.TRAPPED_BLOCKED:
		spine_lean = 0.22
		spine_twist = sin(_anim_phase * 0.6) * 0.16
	elif state == State.FLEEING:
		spine_lean = 0.24
		spine_twist = -sin(_anim_phase) * 0.14

	var spine_q: Quaternion = _pose_bone_chain("Spine", hips_q, Quaternion(_anim_up_axis, spine_twist * 0.4) * Quaternion(_anim_left_axis, spine_lean * 0.40))
	var spine1_q: Quaternion = _pose_bone_chain("Spine1", spine_q, Quaternion(_anim_up_axis, spine_twist * 0.4) * Quaternion(_anim_left_axis, spine_lean * 0.35))
	var spine2_q: Quaternion = _pose_bone_chain("Spine2", spine1_q, Quaternion(_anim_up_axis, spine_twist * 0.2) * Quaternion(_anim_left_axis, spine_lean * 0.25))

	var head_pitch: float = -spine_lean * 0.65 + shrug_pulse * 0.18
	var head_yaw: float = 0.0
	if state == State.INVESTIGATE and walk_weight < 0.1:
		head_yaw = sin(_anim_phase * 0.9) * 0.45
	elif state == State.FLEEING or state == State.TRAPPED_STUN:
		head_yaw = sin(_anim_phase * 1.5) * 0.32
	elif _is_at_entry_breaching:
		head_pitch = -0.15 - breach_pound * 0.15

	var neck_q: Quaternion = _pose_bone_chain("Neck", spine2_q, Quaternion(_anim_left_axis, head_pitch * 0.35))
	_pose_bone_chain("Head", neck_q, Quaternion(_anim_up_axis, head_yaw) * Quaternion(_anim_left_axis, head_pitch * 0.65))

	# Legs (hips -> thigh -> knee -> ankle)
	var leg_axis: Vector3 = hips_q * _anim_left_axis
	var l_leg_pitch: float = -swing - crouch_amt * 0.55
	var r_leg_pitch: float = swing - crouch_amt * 0.55
	var l_knee: float = maxf(0.0, swing * 0.85) + crouch_amt * 0.95
	var r_knee: float = maxf(0.0, -swing * 0.85) + crouch_amt * 0.95
	if state == State.TRAPPED_SLIP:
		l_leg_pitch = -0.45 + sin(_anim_phase) * 0.45
		r_leg_pitch = -0.15 - sin(_anim_phase) * 0.45

	var l_up_q: Quaternion = _pose_bone_chain("LeftUpLeg", hips_q, Quaternion(leg_axis, l_leg_pitch))
	var l_leg_q: Quaternion = _pose_bone_chain("LeftLeg", l_up_q, Quaternion(leg_axis, l_knee))
	_pose_bone_chain("LeftFoot", l_leg_q, Quaternion(leg_axis, -(l_leg_pitch + l_knee) * 0.82))

	var r_up_q: Quaternion = _pose_bone_chain("RightUpLeg", hips_q, Quaternion(leg_axis, r_leg_pitch))
	var r_leg_q: Quaternion = _pose_bone_chain("RightLeg", r_up_q, Quaternion(leg_axis, r_knee))
	_pose_bone_chain("RightFoot", r_leg_q, Quaternion(leg_axis, -(r_leg_pitch + r_knee) * 0.82))

	# Arms (Spine2 -> Arm -> ForeArm)
	var arm_down_rad: float = deg_to_rad(_model_arm_down_deg)
	var arm_pitch_axis: Vector3 = spine2_q * _anim_left_axis
	var arm_inward_axis: Vector3 = spine2_q * _anim_up_axis

	var l_arm_pitch: float = swing * 0.55
	var l_elbow: float = -0.25 - walk_weight * 0.25
	var l_yaw: float = 0.0

	var r_arm_pitch: float = -0.45 + swing * 0.14
	var r_elbow: float = -0.65
	var r_yaw: float = 0.0

	if state == State.BREACHING and not _is_at_entry_breaching:
		r_arm_pitch = -swing * 0.50
		r_elbow = -0.25 - walk_weight * 0.22
	elif _is_at_entry_breaching:
		l_arm_pitch = -0.85 - breach_pound * 0.55
		r_arm_pitch = -0.85 - breach_pound * 0.55
		l_elbow = -0.75 - breach_pound * 0.35
		r_elbow = -0.75 - breach_pound * 0.35
		l_yaw = -0.22
		r_yaw = 0.22
	elif state == State.FLEEING:
		var panic_wave: float = sin(_anim_phase * 1.4)
		l_arm_pitch = -2.25 + panic_wave * 0.35
		r_arm_pitch = -2.25 - panic_wave * 0.35
		l_elbow = -0.45
		r_elbow = -0.45
	elif state == State.TRAPPED_STUN or state == State.TRAPPED_SLIP:
		var flail: float = sin(_anim_phase * 1.6)
		l_arm_pitch = -1.35 + flail * 0.55
		r_arm_pitch = -1.35 - flail * 0.55
		l_elbow = -0.55
		r_elbow = -0.55
	elif state == State.TRAPPED_BLOCKED:
		l_arm_pitch = -0.95
		r_arm_pitch = -0.95
		l_elbow = -0.75
		r_elbow = -0.75
	elif shrug_pulse > 0.01:
		l_arm_pitch -= shrug_pulse * 0.45
		l_elbow -= shrug_pulse * 0.55

	var l_down_axis_cur: Vector3 = spine2_q * _l_arm_down_axis
	var r_down_axis_cur: Vector3 = spine2_q * _r_arm_down_axis
	var l_arm_world_q: Quaternion = Quaternion(arm_inward_axis, l_yaw) * Quaternion(arm_pitch_axis, l_arm_pitch) * Quaternion(l_down_axis_cur, arm_down_rad)
	var r_arm_world_q: Quaternion = Quaternion(arm_inward_axis, r_yaw) * Quaternion(arm_pitch_axis, r_arm_pitch) * Quaternion(r_down_axis_cur, arm_down_rad)

	var l_arm_q: Quaternion = _pose_bone_chain("LeftArm", spine2_q, l_arm_world_q)
	_pose_bone_chain("LeftForeArm", l_arm_q, Quaternion(spine2_q * _anim_left_axis, l_elbow))

	var r_arm_q: Quaternion = _pose_bone_chain("RightArm", spine2_q, r_arm_world_q)
	_pose_bone_chain("RightForeArm", r_arm_q, Quaternion(spine2_q * _anim_left_axis, r_elbow))


func _set_mesh_mat(mesh_node: MeshInstance3D, col: Color, rough: float) -> void:
	if mesh_node == null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mesh_node.material_override = mat


func _build_vision_cone_mesh() -> void:
	if vision_cone_mesh == null:
		return
	vision_cone_mesh.mesh = _cone_surface
	_cone_mat = StandardMaterial3D.new()
	_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone_mat.vertex_color_use_as_albedo = true
	_set_cone_color(_cone_color_patrol)
	vision_cone_mesh.material_override = _cone_mat

	var excluded: Array[RID] = [get_rid()]
	for twin in get_tree().get_nodes_in_group("twins"):
		if twin is BaseCharacter:
			excluded.append(twin.get_rid())
	_cone_query = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.FORWARD, 1, excluded)
	const SEGMENTS := 32
	for i in range(SEGMENTS + 1):
		var angle := lerpf(-_vision_half_angle_rad, _vision_half_angle_rad, float(i) / SEGMENTS)
		_cone_directions.append(Vector3(sin(angle), 0.0, -cos(angle)))


func _needs_detail() -> bool:
	if not _in_view or GameState.phase != GameState.PHASE_SIEGE or _in_view.is_on_screen():
		return true
	# El aviso de visibilidad puede llegar un cuadro después de usar las escaleras.
	# Conservá el detalle junto a ambos gemelos, aun al unir o separar las cámaras.
	var twins := get_tree().get_nodes_in_group("twins")
	for twin: Node3D in twins:
		if global_position.distance_squared_to(twin.global_position) < 32. * 32.:
			return true
	return twins.is_empty()


func _update_vision_cone(detailed := true) -> void:
	if _cone_query == null:
		return
	vision_cone_mesh.visible = detailed and torch_lit() and state != State.BREACHING
	if not vision_cone_mesh.visible:
		_cone_refresh = 0.0
		return
	var pose := visual_root.global_transform
	# Con el ladrón quieto alcanza con comprobar si cambió algún obstáculo.
	if _cone_refresh > 0.0 and pose.is_equal_approx(_cone_last_pose) and flashlight_remaining > 4.0:
		return
	_cone_last_pose = pose
	_cone_refresh = 0.10
	var space := get_world_3d().direct_space_state
	_cone_query.from = global_position + Vector3.UP
	_cone_surface.clear_surfaces()
	_cone_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	# Misma altura y capa del barrido de visión para un gemelo de pie.
	for dir in _cone_directions:
		_cone_query.to = _cone_query.from + pose.basis * dir * sight_distance() - Vector3.UP * 0.05
		var hit := space.intersect_ray(_cone_query)
		var reach := sight_distance()
		if not hit.is_empty():
			var offset: Vector3 = hit.position - _cone_query.from
			reach = maxf(0.0, Vector2(offset.x, offset.z).length() - 0.03)
		var edge := absf(atan2(dir.x, -dir.z)) / maxf(0.001, _vision_half_angle_rad)
		var fade := (1.0 - smoothstep(0.15, 1.0, edge)) * smoothstep(0.0, 4.0, flashlight_remaining)
		_cone_surface.surface_set_color(Color(1, 1, 1, fade))
		_cone_surface.surface_add_vertex(Vector3.ZERO)
		_cone_surface.surface_set_color(Color(1, 1, 1, 0))
		_cone_surface.surface_add_vertex(dir * reach)
	_cone_surface.surface_end()


func _set_cone_color(col: Color) -> void:
	if _cone_mat != null:
		_cone_mat.albedo_color = Color(col, 0.032)


func _update_moral_label() -> void:
	if moral_label == null:
		return
	var rage_prefix: String = ("[%s] " % tr("HUD_ENRAGED")) if _enrage_timer > 0.0 else ""
	var prefix: String = "[★] " if is_sketched else ""
	moral_label.text = "%s%s%s\n%d/%d" % [rage_prefix, prefix, tr(_display_name_key), int(ceil(current_moral)), int(max_moral)]


func _update_moral_label_visibility() -> void:
	if moral_label == null:
		return
	match _moral_label_mode:
		"never":
			moral_label.visible = false
		"always":
			moral_label.visible = true
		_:
			moral_label.visible = illuminated_by_twins()


func illuminated_by_twins() -> bool:
	if not is_inside_tree():
		return false
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if not (node is BaseCharacter):
			continue
		var twin: BaseCharacter = node as BaseCharacter
		if twin.is_captured or twin.is_hidden or not twin.is_flashlight_on:
			continue
		if twin.visual_root == null or twin.flashlight_spot == null:
			continue
		var to_self: Vector3 = Vector3(global_position.x - twin.global_position.x, 0.0, global_position.z - twin.global_position.z)
		var dist: float = to_self.length()
		if dist > twin.flashlight_spot.spot_range:
			continue
		if dist < 0.01:
			return true
		var twin_forward: Vector3 = -twin.visual_root.global_transform.basis.z
		twin_forward.y = 0.0
		if twin_forward.length_squared() < 0.001:
			continue
		if twin_forward.normalized().angle_to(to_self.normalized()) > _moral_label_lit_half_angle_rad:
			continue
		var ray_from: Vector3 = twin.global_position + Vector3(0.0, 0.9, 0.0)
		var ray_to: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1, [get_rid(), twin.get_rid()])
		var hit: Dictionary = space_state.intersect_ray(query)
		if hit.is_empty():
			return true
	return false
