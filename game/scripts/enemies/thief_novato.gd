class_name ThiefNovato
extends CharacterBody3D
## IA del Chorro Novato: fuerza entrada desde afuera, patrulla, investiga señuelos, captura y huye al llegar a Moral 0.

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
var _vision_half_angle_rad: float = deg_to_rad(32.0)
var _vision_sneak_range_multiplier: float = 0.65
var _lose_sight_seconds: float = 2.4
var _capture_range: float = 1.15
var _gravity: float = 9.8

var _cone_color_patrol: Color = Color("#4ade80")
var _cone_color_alert: Color = Color("#facc15")
var _cone_color_chase: Color = Color("#ef4444")
var _cone_mat: StandardMaterial3D = null

var _assigned_entry: InteractiveEntry = null
var _penitence_spot: Vector3 = Vector3(-5.0, 0.0, 4.4)
var _rescue_seconds: float = 28.0
var _wp_idx: int = 0
var _target_twin: BaseCharacter = null
var _lose_sight_timer: float = 0.0
var _state_timer: float = 0.0
var _investigate_target: Vector3 = Vector3.ZERO
var _investigate_wait: float = 0.0
var _slide_velocity: Vector3 = Vector3.ZERO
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
var _can_bribe_tiimo: bool = false
var _fiambre_bribe_radius: float = 5.5
var _fiambre_bribe_cooldown: float = 12.0
var _fiambre_distract_seconds: float = 6.0
var _fiambre_cd: float = 0.0
var _moral_label_mode: String = "lit_only"
var _moral_label_lit_half_angle_rad: float = deg_to_rad(34.0)
var _display_name_key: String = "ENEMY_NOVATO"
var _resists_bolitas_stun: bool = false
var _bolitas_damage_mult: float = 1.0
var _taunt_moral_mult: float = 1.0
var _shrug_anim_timer: float = 0.0
var _is_at_entry_breaching: bool = false
var _model_root: Node3D = null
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
var _flashlight_hand_pivot: Node3D = null
var _flashlight_hand_prop: Node3D = null
var _flashlight_lens_mat: StandardMaterial3D = null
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
	_fall_recovery_y = float(wave_cfg.get("fall_recovery_y", -2.0))
	_street_flee_z = float(wave_cfg.get("street_flee_z", -14.2))
	_divider_x = float(wave_cfg.get("divider_x", 1.0))
	_divider_pass_z = float(wave_cfg.get("divider_pass_z", -1.8))
	_north_wall_z = float(wave_cfg.get("north_wall_z", -5.9))
	_breach_arrive_radius = float(wave_cfg.get("breach_arrive_radius", 0.65))
	_breach_approach_timeout = float(wave_cfg.get("breach_approach_timeout", 5.5))
	_patrol_stuck_skip_seconds = float(wave_cfg.get("patrol_stuck_skip_seconds", 2.2))
	_investigate_stuck_abort_seconds = float(wave_cfg.get("investigate_stuck_abort_seconds", 2.4))

	_load_stats(cfg)
	_setup_visuals(cfg)
	_build_vision_cone_mesh()
	_update_moral_label()
	_update_moral_label_visibility()
	if EventBus != null:
		EventBus.decoy_noise_emitted.connect(_on_decoy_noise_emitted)
	_last_check_pos = global_position
	_apply_outside_stealth_mode(state == State.BREACHING)
	call_deferred("_register_enemy_collision_exceptions")
	_is_initialized = true


func setup_entry(entry: InteractiveEntry, p_patrol_waypoints: Array[Vector3], p_penitence_spot: Vector3, p_rescue_seconds: float, p_start_wp_idx: int = 0) -> void:
	_assigned_entry = entry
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


func is_fleeing() -> bool:
	return state == State.FLEEING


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

	var dmg: float = float(trap_cfg.get("moral_damage", 30.0)) * sketch_damage_mult * extra_mult
	if trap_id == "bolitas" and _resists_bolitas_stun:
		dmg *= _bolitas_damage_mult
	sketch_damage_mult = 1.0
	if ConfigLoader.is_valid:
		taunt_window_remaining = float(ConfigLoader.get_abilities_config().get("constantino_taunt_window_seconds", 3.0))
	else:
		taunt_window_remaining = 3.0
	taunted_this_hit = false
	current_moral = maxf(0.0, current_moral - dmg)
	_update_moral_label()

	if current_moral <= 0.0:
		_enter_fleeing()
		return

	if trap_id == "bolitas" and _resists_bolitas_stun:
		_shrug_anim_timer = 0.55
		if EventBus != null:
			EventBus.onomatopoeia_requested.emit("ONOM_RESIST_BOLITAS", global_position + Vector3(0.0, 1.9, 0.0), Color("#f59e0b"))
		return

	var away_dir: Vector3 = Vector3(global_position.x - trap_pos.x, 0.0, global_position.z - trap_pos.z)
	if away_dir.length_squared() < 0.001 and visual_root != null:
		away_dir = -visual_root.global_transform.basis.z
	away_dir.y = 0.0
	away_dir = away_dir.normalized() if away_dir.length_squared() > 0.001 else Vector3.BACK

	if not (trap_id == "bolitas" and _resists_bolitas_stun):
		_drop_carried_twin(true, "trapped")

	match trap_id:
		"bolitas":
			state = State.TRAPPED_STUN
			_state_timer = float(trap_cfg.get("stun_seconds", 2.2))
			_slide_velocity = away_dir * float(trap_cfg.get("slide_impulse", 4.2))
			if visual_root != null and _skeleton == null:
				visual_root.rotation.x = deg_to_rad(-35.0)
		"silla":
			state = State.TRAPPED_BLOCKED
			_state_timer = float(trap_cfg.get("block_seconds", 4.0))
			_slide_velocity = Vector3.ZERO
		"detergente", "alfombra":
			state = State.TRAPPED_SLIP
			_state_timer = float(trap_cfg.get("slip_seconds", 2.4))
			var heading: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
			var slip_dir: Vector3 = heading.normalized() if heading.length_squared() > 0.05 else away_dir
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
	return state != State.FLEEING and taunt_window_remaining > 0.0 and not taunted_this_hit


func apply_taunt_hit(moral_damage: float, enrage_mult: float, enrage_seconds: float, taunter: BaseCharacter) -> bool:
	if not can_be_taunted():
		return false
	taunted_this_hit = true
	taunt_window_remaining = 0.0
	apply_environmental_moral_damage(moral_damage * _taunt_moral_mult)
	if state != State.FLEEING and taunter != null and not taunter.is_hidden and not taunter.is_captured:
		_enrage_timer = enrage_seconds
		_enrage_speed_mult = enrage_mult
		state = State.CHASE
		_target_twin = taunter
		_lose_sight_timer = _lose_sight_seconds
		_set_cone_color(_cone_color_chase)
	return true


func apply_gas_hit(moral_damage: float, stun_seconds: float) -> void:
	if state == State.FLEEING:
		return
	_drop_carried_twin(true, "gas")
	apply_environmental_moral_damage(moral_damage)
	if state != State.FLEEING:
		state = State.TRAPPED_STUN
		_state_timer = maxf(_state_timer, stun_seconds)
		_slide_velocity = Vector3.ZERO


func apply_sound_confusion(moral_damage: float, stun_seconds: float) -> void:
	if state == State.FLEEING:
		return
	_drop_carried_twin(true, "sound")
	apply_environmental_moral_damage(moral_damage)
	if state != State.FLEEING:
		state = State.TRAPPED_STUN
		_state_timer = maxf(_state_timer, stun_seconds)
		_slide_velocity = Vector3.ZERO
		_target_twin = null
		_set_cone_color(_cone_color_alert)


func _physics_process(delta: float) -> void:
	if not _is_initialized:
		return

	_update_moral_label_visibility()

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

	if GameState.is_ready and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open or GameState.phase == GameState.PHASE_VICTORY or GameState.phase == GameState.PHASE_DEFEAT):
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_update_thief_skeleton_anim(delta)
		return

	if state != State.BREACHING:
		_is_at_entry_breaching = false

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

	move_and_slide()
	_update_thief_skeleton_anim(delta)


func _process_breaching(delta: float) -> void:
	if _assigned_entry == null:
		_is_at_entry_breaching = false
		state = State.PATROL
		_apply_outside_stealth_mode(false)
		return

	var outside_pos: Vector3 = _assigned_entry.get_outside_position()
	var to_entry: Vector3 = Vector3(outside_pos.x - global_position.x, 0.0, outside_pos.z - global_position.z)
	if to_entry.length() > _breach_arrive_radius:
		_breach_approach_elapsed += delta
		if _breach_approach_elapsed >= _breach_approach_timeout:
			global_position = Vector3(outside_pos.x, 0.0, outside_pos.z)
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			_is_at_entry_breaching = false
			_steer_toward(outside_pos, _walk_speed, delta, false)
			return

	_is_at_entry_breaching = true
	velocity.x = 0.0
	velocity.z = 0.0
	if visual_root != null:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, PI, clampf(_turn_speed * delta, 0.0, 1.0))

	if _assigned_entry.advance_breach(self, delta):
		_is_at_entry_breaching = false
		var inside_pos: Vector3 = _assigned_entry.get_inside_position()
		global_position = Vector3(inside_pos.x, 0.0, inside_pos.z)
		_breach_approach_elapsed = 0.0
		_state_stuck_timer = 0.0
		_avoid_timer = 0.0
		_last_check_pos = global_position
		state = State.PATROL
		_apply_outside_stealth_mode(false)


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
	if _target_twin == null or _target_twin.is_captured or _target_twin.is_hidden:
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
	if dist_to_twin <= _capture_range:
		if not _target_twin.is_grab_immune() and not _target_twin.is_being_carried and not _target_twin.is_captured:
			_begin_grab_twin(_target_twin)
		return

	var eff_speed: float = _chase_speed * (_enrage_speed_mult if _enrage_timer > 0.0 else 1.0)
	_steer_toward(_resolve_nav_waypoint(_target_twin.global_position), eff_speed, delta)


func _begin_grab_twin(twin: BaseCharacter) -> void:
	if twin == null or twin.is_captured or twin.is_being_carried or twin.is_grab_immune():
		return
	_carried_twin = twin
	_target_twin = null
	_qte_timer = _qte_duration
	_qte_cursor = 0.0
	_qte_cursor_dir = 1.0
	state = State.GRABBING_TWIN
	twin.set_being_grabbed(self)
	if visual_root != null:
		twin.global_position = visual_root.to_global(_carry_offset)
	if EventBus != null:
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

	if visual_root != null:
		_carried_twin.global_position = visual_root.to_global(_carry_offset)
		if _carried_twin.visual_root != null:
			_carried_twin.visual_root.rotation.y = visual_root.rotation.y + PI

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
				EventBus.onomatopoeia_requested.emit("ONOM_QTE_FAIL", global_position + Vector3(0.0, 1.9, 0.0), Color("#f97316"))
			_begin_carrying_twin()
			return

	if EventBus != null:
		EventBus.escape_qte_updated.emit(_carried_twin.character_id, true, _qte_cursor, _qte_sweet_min, _qte_sweet_max, _qte_timer / maxf(0.01, _qte_duration))

	if _qte_timer <= 0.0:
		_begin_carrying_twin()


func _succeed_escape_qte() -> void:
	var freed_twin: BaseCharacter = _carried_twin
	_carried_twin = null
	var push_dir: Vector3 = -visual_root.global_transform.basis.z if visual_root != null else Vector3.FORWARD
	push_dir.y = 0.0
	push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.FORWARD
	if freed_twin != null:
		freed_twin.escape_from_grab(global_position + push_dir * _escape_push_distance, _escape_immunity_seconds)
		if EventBus != null:
			EventBus.escape_qte_updated.emit(freed_twin.character_id, false, 0.0, 0.0, 0.0, 0.0)
			EventBus.twin_carry_freed.emit(freed_twin.character_id, "qte_escaped")
			EventBus.onomatopoeia_requested.emit("ONOM_ESCAPED", freed_twin.global_position + Vector3(0.0, 1.7, 0.0), Color("#22c55e"))

	_enrage_timer = _escape_enrage_seconds
	_enrage_speed_mult = _escape_enrage_speed_mult
	_update_moral_label()
	_target_twin = freed_twin
	_lose_sight_timer = _lose_sight_seconds
	_state_timer = _escape_stagger_seconds
	_slide_velocity = -push_dir * 2.2
	state = State.TRAPPED_STUN
	_set_cone_color(_cone_color_chase)
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_ENRAGED", global_position + Vector3(0.0, 2.0, 0.0), Color("#ef4444"))


func _begin_carrying_twin() -> void:
	if _carried_twin == null or not is_instance_valid(_carried_twin):
		state = State.PATROL
		return
	_carried_twin.set_being_carried(self)
	if EventBus != null:
		EventBus.escape_qte_updated.emit(_carried_twin.character_id, false, 0.0, 0.0, 0.0, 0.0)
	state = State.CARRYING_TWIN
	_set_cone_color(_cone_color_alert)


func _process_carrying_twin(delta: float) -> void:
	if _carried_twin == null or not is_instance_valid(_carried_twin) or _carried_twin.is_captured:
		_carried_twin = null
		state = State.PATROL
		_set_cone_color(_cone_color_patrol)
		return

	if visual_root != null:
		_carried_twin.global_position = visual_root.to_global(_carry_offset)
		if _carried_twin.visual_root != null:
			_carried_twin.visual_root.rotation.y = visual_root.rotation.y + PI

	var dist_penitence: float = Vector2(_penitence_spot.x - global_position.x, _penitence_spot.z - global_position.z).length()
	if dist_penitence <= _carry_deliver_radius:
		var victim: BaseCharacter = _carried_twin
		_carried_twin = null
		_capture_twin(victim)
		return

	var carry_speed: float = _walk_speed * _carry_speed_mult * (_enrage_speed_mult if _enrage_timer > 0.0 else 1.0)
	_steer_toward(_resolve_nav_waypoint(_penitence_spot), carry_speed, delta)


func _drop_carried_twin(freed: bool, reason: String) -> void:
	if _carried_twin == null or not is_instance_valid(_carried_twin):
		_carried_twin = null
		return
	var twin: BaseCharacter = _carried_twin
	_carried_twin = null
	if EventBus != null:
		EventBus.escape_qte_updated.emit(twin.character_id, false, 0.0, 0.0, 0.0, 0.0)
	if freed:
		var side: Vector3 = visual_root.global_transform.basis.x if visual_root != null else Vector3.RIGHT
		side.y = 0.0
		side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
		twin.release_from_carry(global_position + side * 0.9, _escape_immunity_seconds)
		if EventBus != null:
			EventBus.twin_carry_freed.emit(twin.character_id, reason)
			EventBus.onomatopoeia_requested.emit("ONOM_RESCUED", twin.global_position + Vector3(0.0, 1.6, 0.0), Color("#22c55e"))


func _try_bribe_tiimo() -> void:
	if not _can_bribe_tiimo or _fiambre_cd > 0.0:
		return
	if GameState != null and GameState.tiimo_bond_level >= 2:
		return
	for node: Node in get_tree().get_nodes_in_group("tiimo"):
		if not (node is Node3D):
			continue
		var tiimo_pos: Vector3 = (node as Node3D).global_position
		var dist: float = Vector2(tiimo_pos.x - global_position.x, tiimo_pos.z - global_position.z).length()
		if dist <= _fiambre_bribe_radius:
			_fiambre_cd = _fiambre_bribe_cooldown
			if _retarget_animator != null and _retarget_animator.is_valid:
				_retarget_animator.play_oneshot("Spell_Simple_Shoot", 0.08, 1.25)
			var drop_dir: Vector3 = Vector3(tiimo_pos.x - global_position.x, 0.0, tiimo_pos.z - global_position.z)
			drop_dir = drop_dir.normalized() if drop_dir.length_squared() > 0.01 else Vector3.FORWARD
			var bait_pos: Vector3 = global_position + drop_dir * minf(dist, 2.2)
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_FIAMBRE", global_position + Vector3(0.0, 1.9, 0.0), Color("#f97316"))
				EventBus.tiimo_bribed_by_fiambre.emit(bait_pos, _fiambre_distract_seconds)
			break


func _process_trapped(delta: float) -> void:
	_state_timer -= delta
	if state == State.TRAPPED_STUN or state == State.TRAPPED_SLIP:
		velocity.x = _slide_velocity.x
		velocity.z = _slide_velocity.z
		_slide_velocity = _slide_velocity.move_toward(Vector3.ZERO, 3.2 * delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if _state_timer <= 0.0:
		if visual_root != null:
			visual_root.rotation.x = 0.0
			visual_root.rotation.z = 0.0
		_state_stuck_timer = 0.0
		_avoid_timer = 0.0
		state = State.PATROL
		_target_twin = null


func _process_fleeing(delta: float) -> void:
	_flee_elapsed += delta
	var flee_target: Vector3 = Vector3(exit_point.x, 0.0, _street_flee_z)
	if _assigned_entry != null:
		flee_target = Vector3(_assigned_entry.get_outside_position().x, 0.0, _street_flee_z)
	var nav_target: Vector3 = _resolve_nav_waypoint(flee_target) if global_position.z > _north_wall_z else flee_target
	_steer_toward(nav_target, _flee_speed, delta)
	var dist_exit: float = Vector2(flee_target.x - global_position.x, flee_target.z - global_position.z).length()
	if dist_exit <= 1.1 or _flee_elapsed >= 12.0:
		_finish_flee()


func _enter_fleeing() -> void:
	_drop_carried_twin(true, "fleeing")
	state = State.FLEEING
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
		EventBus.onomatopoeia_requested.emit("ONOM_FLEE", global_position + Vector3(0.0, 1.8, 0.0), Color("#facc15"))


func _exit_tree() -> void:
	_drop_carried_twin(true, "removed")


func _finish_flee() -> void:
	if _routed_emitted:
		return
	_routed_emitted = true
	if GameState != null:
		GameState.register_thief_routed(name)
	queue_free()


func _capture_twin(twin: BaseCharacter) -> void:
	twin.set_captured(_penitence_spot, _rescue_seconds)
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_CAUGHT", twin.global_position + Vector3(0.0, 1.5, 0.0), Color("#ef4444"))
	_target_twin = null
	_state_timer = 1.1
	state = State.PATROL
	_set_cone_color(_cone_color_patrol)


func _on_decoy_noise_emitted(world_pos: Vector3, radius: float) -> void:
	if state != State.PATROL and state != State.ENTERING and state != State.INVESTIGATE:
		return
	var dist: float = Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z).length()
	if dist <= radius:
		_investigate_target = Vector3(world_pos.x, 0.0, world_pos.z)
		_investigate_wait = 2.5
		state = State.INVESTIGATE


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
		var effective_range: float = _vision_range * (_vision_sneak_range_multiplier if twin.is_sneaking else 1.0)
		if dist > effective_range or dist < 0.01:
			continue

		var angle: float = forward_xz.angle_to(to_twin.normalized())
		if angle > _vision_half_angle_rad:
			continue

		var ray_from: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
		var ray_to: Vector3 = twin.global_position + Vector3(0.0, 0.45 if twin.is_sneaking else 0.95, 0.0)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1, [get_rid()])
		var hit: Dictionary = space_state.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") == twin:
			if dist < best_dist:
				best_dist = dist
				best_twin = twin

	if best_twin != null:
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


func _steer_toward(target_pos: Vector3, speed: float, delta: float, allow_avoid: bool = true) -> void:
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
		var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(_turn_speed * delta, 0.0, 1.0))


func _apply_outside_stealth_mode(outside: bool) -> void:
	if vision_cone_mesh != null:
		vision_cone_mesh.visible = not outside
	if flashlight_spot != null:
		flashlight_spot.visible = not outside
	if _flashlight_lens_mat != null:
		_flashlight_lens_mat.emission_enabled = not outside


func _load_stats(cfg: Dictionary) -> void:
	_display_name_key = str(cfg.get("display_name_key", "ENEMY_NOVATO"))
	max_moral = float(cfg.get("max_moral", 100.0))
	current_moral = max_moral
	_walk_speed = float(cfg.get("walk_speed", 2.3))
	_chase_speed = float(cfg.get("chase_speed", 3.4))
	_flee_speed = float(cfg.get("flee_speed", 5.2))
	_turn_speed = float(cfg.get("turn_speed", 8.0))
	_vision_range = float(cfg.get("vision_range", 6.2))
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
		_escape_immunity_seconds = float(ce.get("escape_immunity_seconds", 2.2))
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


func _setup_thief_model(cfg: Dictionary) -> void:
	var raw_variants: Variant = cfg.get("model_variants", [])
	var variant_cfg: Dictionary = {}
	if raw_variants is Array and not (raw_variants as Array).is_empty():
		var variants: Array = raw_variants as Array
		var v_idx: int = posmod(model_variant_index, variants.size())
		if variants[v_idx] is Dictionary:
			variant_cfg = variants[v_idx] as Dictionary

	var model_path: String = str(variant_cfg.get("model_scene_path", cfg.get("model_scene_path", "")))
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		return
	var packed: PackedScene = load(model_path) as PackedScene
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
	_retarget_animator = HumanoidAnimator.new()
	_retarget_animator.name = "HumanoidAnimator"
	add_child(_retarget_animator)
	if _retarget_animator.setup(_skeleton, model_path.get_file().get_basename()):
		var axes: Dictionary = _retarget_animator.get_char_axes()
		_anim_left_axis = axes.get("left", _anim_left_axis)
		_anim_up_axis = axes.get("up", _anim_up_axis)
		_anim_front_axis = axes.get("front", _anim_front_axis)

	_setup_hand_flashlight_prop(variant_cfg)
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


func _create_aligned_bone_socket(bone_key: String, socket_name: String) -> Node3D:
	if not _bone_indices.has(bone_key) or _skeleton == null:
		return null
	var sock: BoneAttachment3D = BoneAttachment3D.new()
	sock.name = socket_name
	sock.bone_name = _skeleton.get_bone_name(int(_bone_indices[bone_key]))
	_skeleton.add_child(sock)

	var char_basis: Basis = Basis(_anim_left_axis, _anim_up_axis, _anim_front_axis).orthonormalized()
	var bone_g: Basis = (_bone_global_rest_bases[bone_key] as Basis).orthonormalized()
	var frame: Node3D = Node3D.new()
	frame.name = socket_name + "_AlignedFrame"
	frame.transform = Transform3D(bone_g.inverse() * char_basis, Vector3.ZERO)
	sock.add_child(frame)
	return frame


func _setup_hand_flashlight_prop(variant_cfg: Dictionary) -> void:
	_flashlight_hand_pivot = _create_aligned_bone_socket("RightHand", "HandFlashlightSocket")
	if _flashlight_hand_pivot == null:
		return

	var fl_holder: Node3D = Node3D.new()
	fl_holder.name = "HandFlashlightProp"
	var fl_off: Array = variant_cfg.get("flashlight_hand_offset", [0.0, 0.025, 0.04])
	var fl_rot: Array = variant_cfg.get("flashlight_hand_rot_deg", [0.0, 0.0, 0.0])
	fl_holder.position = Vector3(float(fl_off[0]), float(fl_off[1]), float(fl_off[2]))
	fl_holder.rotation_degrees = Vector3(float(fl_rot[0]), float(fl_rot[1]), float(fl_rot[2]))

	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = Color("#1e293b")
	body_mat.roughness = 0.45
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color("#64748b")
	ring_mat.metallic = 0.6
	ring_mat.roughness = 0.35
	_flashlight_lens_mat = StandardMaterial3D.new()
	_flashlight_lens_mat.albedo_color = Color("#fff3b0")
	_flashlight_lens_mat.emission_enabled = state != State.BREACHING and state != State.FLEEING
	_flashlight_lens_mat.emission = Color("#fde047")
	_flashlight_lens_mat.emission_energy_multiplier = 2.0

	var handle: MeshInstance3D = MeshInstance3D.new()
	var handle_mesh: CylinderMesh = CylinderMesh.new()
	handle_mesh.top_radius = 0.022
	handle_mesh.bottom_radius = 0.020
	handle_mesh.height = 0.14
	handle.mesh = handle_mesh
	handle.material_override = body_mat
	handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	fl_holder.add_child(handle)

	var head: MeshInstance3D = MeshInstance3D.new()
	var fl_head_mesh: CylinderMesh = CylinderMesh.new()
	fl_head_mesh.top_radius = 0.036
	fl_head_mesh.bottom_radius = 0.024
	fl_head_mesh.height = 0.045
	head.mesh = fl_head_mesh
	head.material_override = ring_mat
	head.position = Vector3(0.0, 0.0, 0.085)
	head.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	fl_holder.add_child(head)

	var lens: MeshInstance3D = MeshInstance3D.new()
	var lens_mesh: CylinderMesh = CylinderMesh.new()
	lens_mesh.top_radius = 0.031
	lens_mesh.bottom_radius = 0.031
	lens_mesh.height = 0.008
	lens.mesh = lens_mesh
	lens.material_override = _flashlight_lens_mat
	lens.position = Vector3(0.0, 0.0, 0.109)
	lens.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	fl_holder.add_child(lens)

	_flashlight_hand_pivot.add_child(fl_holder)
	_flashlight_hand_prop = fl_holder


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


func _update_thief_skeleton_anim(delta: float) -> void:
	if _skeleton == null:
		return

	if _retarget_animator != null and _retarget_animator.is_valid:
		var hs: float = Vector2(velocity.x, velocity.z).length()
		var fl_on: bool = state != State.BREACHING and state != State.FLEEING and state != State.GRABBING_TWIN and state != State.CARRYING_TWIN and state != State.TRAPPED_STUN and state != State.TRAPPED_SLIP and state != State.TRAPPED_BLOCKED
		if _flashlight_hand_prop != null and is_instance_valid(_flashlight_hand_prop):
			_flashlight_hand_prop.visible = (state != State.GRABBING_TWIN and state != State.CARRYING_TWIN and state != State.FLEEING)

		if state == State.FLEEING:
			_retarget_animator.set_locomotion(maxf(hs, 4.0), 0.0, 0.12)
		elif state == State.TRAPPED_STUN:
			_retarget_animator.play_clip("Hit_Head", 0.08, 1.0)
		elif state == State.TRAPPED_SLIP:
			_retarget_animator.play_clip("Death01", 0.12, 1.15)
		elif state == State.TRAPPED_BLOCKED:
			_retarget_animator.play_clip("Push", 0.15, 0.9)
		elif _is_at_entry_breaching:
			if breach_speed_mult > 1.5:
				_retarget_animator.play_clip("Punch_Cross", 0.08, 1.15)
			else:
				_retarget_animator.play_clip("Push", 0.15, 1.1)
		elif state == State.GRABBING_TWIN:
			_retarget_animator.play_clip("Push", 0.15, 1.2)
		elif state == State.CARRYING_TWIN or state == State.CHASE or hs > 0.15:
			_retarget_animator.set_locomotion(hs, 0.0)
		else:
			_retarget_animator.set_locomotion(0.0, 0.0)

		var carry_blend_val: float = 1.0 if (state == State.GRABBING_TWIN or state == State.CARRYING_TWIN) else 0.0
		var panic_val: float = 1.0 if state == State.FLEEING else 0.0
		var overlay_cfg: Dictionary = {
			"flashlight_blend": 1.0 if fl_on else 0.0,
			"carry_twin_blend": carry_blend_val,
			"panic_arms_blend": panic_val,
			"panic_wave": sin(Time.get_ticks_msec() * 0.018),
			"head_yaw_add": sin(Time.get_ticks_msec() * 0.004) * 0.45 if (state == State.INVESTIGATE and hs < 0.1) else 0.0,
		}
		_retarget_animator.apply_overlay(delta, overlay_cfg)
		_aim_hand_flashlight_forward()

		if _flashlight_hand_prop != null and is_instance_valid(_flashlight_hand_prop):
			if flashlight_spot != null and visual_root != null:
				var hand_local: Vector3 = visual_root.to_local(_flashlight_hand_prop.global_position)
				flashlight_spot.position = flashlight_spot.position.lerp(hand_local, clampf(20.0 * delta, 0.0, 1.0))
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
	var shrug_pulse: float = sin((_shrug_anim_timer / 0.55) * PI) if _shrug_anim_timer > 0.0 else 0.0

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

	if _flashlight_hand_prop != null and is_instance_valid(_flashlight_hand_prop):
		if flashlight_spot != null and visual_root != null:
			var hand_local: Vector3 = visual_root.to_local(_flashlight_hand_prop.global_position)
			flashlight_spot.position = flashlight_spot.position.lerp(hand_local, clampf(20.0 * delta, 0.0, 1.0))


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

	var segments: int = 18
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()

	for i: int in range(segments):
		var t0: float = float(i) / float(segments)
		var t1: float = float(i + 1) / float(segments)
		var a0: float = lerpf(-_vision_half_angle_rad, _vision_half_angle_rad, t0)
		var a1: float = lerpf(-_vision_half_angle_rad, _vision_half_angle_rad, t1)
		var p0: Vector3 = Vector3(sin(a0) * _vision_range, 0.0, -cos(a0) * _vision_range)
		var p1: Vector3 = Vector3(sin(a1) * _vision_range, 0.0, -cos(a1) * _vision_range)
		vertices.append(Vector3.ZERO)
		vertices.append(p0)
		vertices.append(p1)
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals

	var arr_mesh: ArrayMesh = ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	vision_cone_mesh.mesh = arr_mesh

	_cone_mat = StandardMaterial3D.new()
	_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone_mat.albedo_color = Color(_cone_color_patrol.r, _cone_color_patrol.g, _cone_color_patrol.b, 0.24)
	vision_cone_mesh.material_override = _cone_mat


func _set_cone_color(col: Color) -> void:
	if _cone_mat == null:
		return
	_cone_mat.albedo_color = Color(col.r, col.g, col.b, 0.24)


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
			moral_label.visible = _is_illuminated_by_any_twin()


func _is_illuminated_by_any_twin() -> bool:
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


## La linterna de la mano mira siempre al frente del personaje (levemente hacia abajo), sin
## depender de cómo quede rotada la muñeca en cada clip. Conserva la escala heredada.
func _aim_hand_flashlight_forward() -> void:
	if _flashlight_hand_prop == null or not is_instance_valid(_flashlight_hand_prop) or not _flashlight_hand_prop.visible or _skeleton == null:
		return
	var fw: Vector3 = (_skeleton.global_basis * _anim_front_axis).normalized()
	fw = (fw - Vector3.UP * 0.18).normalized()
	if fw.length_squared() < 0.01:
		return
	var s: Vector3 = _flashlight_hand_prop.global_basis.get_scale()
	_flashlight_hand_prop.global_basis = Basis.looking_at(-fw, Vector3.UP) * Basis.from_scale(s)
