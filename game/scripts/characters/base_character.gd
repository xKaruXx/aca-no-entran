class_name BaseCharacter
extends CharacterBody3D
## Controlador de gemelos: movimiento directo, compañero IA en 1P, escondites, silla física, trampas y rescate.

const GAS_CLOUD_SCRIPT := preload("res://scripts/world/gas_cloud.gd")
const FLASHLIGHT_BEAM_SHADER: Shader = preload("res://shaders/flashlight_beam.gdshader")

static var _shared_projector_tex: ImageTexture = null

@export var character_id: String = ""

var is_sneaking: bool = false
var is_flashlight_on: bool = true
var is_controlled: bool = false
var is_captured: bool = false
var is_being_carried: bool = false
var is_in_escape_qte: bool = false
var is_hidden: bool = false
var is_carrying_chair: bool = false
## Haciendo una acción que lleva tiempo (colocar trampa, barricar...): no se puede mover.
var is_busy: bool = false
var is_hyperfocused: bool = false
var is_paralyzed: bool = false
var fart_charges: int = 3
var battery_level: float = 100.0
var dark_adaptation: float = 0.0
var fear_level: float = 0.0
var pocket_items: Array[String] = []
var max_pocket_slots: int = 2
var has_backpack: bool = false
var rescue_time_remaining: float = 0.0
var selected_trap_id: String = "bolitas"

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual_root: Node3D = $VisualRoot
@onready var body_pivot: Node3D = $VisualRoot/BodyPivot
@onready var torso_mesh: MeshInstance3D = $VisualRoot/BodyPivot/Torso
@onready var head_mesh: MeshInstance3D = $VisualRoot/BodyPivot/Head
@onready var hair_mesh: MeshInstance3D = $VisualRoot/BodyPivot/HairOrCap
@onready var accessory_mesh: MeshInstance3D = $VisualRoot/BodyPivot/Accessory
@onready var flashlight_mesh: MeshInstance3D = $VisualRoot/BodyPivot/FlashlightMesh
@onready var flashlight_rig: Node3D = $VisualRoot/FlashlightRig
@onready var flashlight_spot: SpotLight3D = $VisualRoot/FlashlightRig/FlashlightSpot
@onready var flashlight_fill: OmniLight3D = $VisualRoot/FlashlightRig/FlashlightFill
@onready var flashlight_cone_visual: MeshInstance3D = $VisualRoot/FlashlightRig/FlashlightConeVisual
@onready var dark_vision_fill: OmniLight3D = $VisualRoot/DarkVisionFill
@onready var backpack_visual: MeshInstance3D = $VisualRoot/BodyPivot/BackpackVisual
@onready var carried_chair_visual: Node3D = $VisualRoot/CarriedChairVisual
@onready var trap_preview_mesh: MeshInstance3D = $VisualRoot/TrapPreviewMesh
@onready var hyperfocus_visual: MeshInstance3D = $VisualRoot/HyperfocusVisual
@onready var selection_ring: MeshInstance3D = $SelectionRing

var _walk_speed: float = 4.2
var _sneak_speed_multiplier: float = 0.55
var _acceleration: float = 26.0
var _friction: float = 22.0
var _turn_speed: float = 12.0
var _stand_height: float = 1.35
var _crouch_height: float = 0.85
var _crouch_visual_scale_y: float = 0.64
var _body_radius: float = 0.30
var _stand_flashlight_y: float = 0.82
var _crouch_flashlight_y: float = 0.52
var _capsule: CapsuleShape3D = null
var _gravity: float = 9.8
var _trap_place_distance: float = 0.9
var _rescue_interact_range: float = 1.8
var _partner_follow_distance: float = 1.65
var _partner_stop_distance: float = 1.15
var _partner_danger_radius: float = 4.8
var _accent_color: Color = Color("#3b82f6")
var _ring_mat: StandardMaterial3D = null
var _preview_mat: StandardMaterial3D = null
var _active_hide_spot: Node = null
var _pre_hide_pos: Vector3 = Vector3.ZERO
var _pre_hide_flashlight_on: bool = true
var _fall_recovery_y: float = -2.0
var _safe_recovery_pos: Vector3 = Vector3(-2.4, 0.0, 0.6)
var _abilities_cfg: Dictionary = {}
var _survival_cfg: Dictionary = {}
var _lighting_cfg: Dictionary = {}
var _ability1_cd: float = 0.0
var _ability2_cd: float = 0.0
var _channel_timer: float = 0.0
var _channel_type: String = ""
var _channel_target: ThiefNovato = null
var _base_flashlight_energy: float = 5.5
var _max_battery: float = 100.0
var _battery_drain_rate: float = 1.6
var _battery_low_threshold: float = 20.0
var _dark_adaptation_seconds: float = 6.5
var _dark_adaptation_reset_rate: float = 4.5
var _dark_fill_max_energy: float = 0.52
var _fear_max: float = 100.0
var _fear_gain_rate: float = 7.5
var _fear_decay_lit: float = 16.0
var _fear_decay_sibling: float = 9.0
var _fear_sibling_radius: float = 3.2
var _fear_sibling_dark_mult: float = 0.65
var _co_hide_fear_cap: float = 40.0
var _co_hide_fear_calm_rate: float = 4.0
var _paralyze_timer: float = 0.0
var _paralyze_shake_phase: float = 0.0
var _base_pocket_slots: int = 2
var _backpack_slots: int = 5
var _starting_pockets: Array[String] = []
var _base_fear_gain_rate: float = 7.5
var _base_walk_speed: float = 4.2
var _base_sketch_duration: float = 2.2
var _base_notebook_duration: float = 1.1
var _base_chamuyo_radius: float = 10.5
var _cooldown_mult: float = 1.0
var _hud_sync_timer: float = 0.0
var _beam_mat: ShaderMaterial = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _retarget_animator: HumanoidAnimator = null
var _bone_indices: Dictionary = {}
var _anim_crouch_target: float = 0.0
## Claves de hueso estilo Mixamo que usa este script → nombre en SkeletonProfileHumanoid (retarget de importación).
const PROFILE_BONE_ALIAS: Dictionary = {
	"Spine1": "Chest", "Spine2": "UpperChest",
	"LeftArm": "LeftUpperArm", "LeftForeArm": "LeftLowerArm", "RightArm": "RightUpperArm", "RightForeArm": "RightLowerArm",
	"LeftUpLeg": "LeftUpperLeg", "LeftLeg": "LeftLowerLeg", "RightUpLeg": "RightUpperLeg", "RightLeg": "RightLowerLeg",
}
var _bone_rest_rots: Dictionary = {}
var _bone_global_rest_bases: Dictionary = {}
var _bone_global_rest_quats: Dictionary = {}
var _hips_rest_pos: Vector3 = Vector3.ZERO
var _anim_up_axis: Vector3 = Vector3.UP
var _anim_left_axis: Vector3 = Vector3.LEFT
var _anim_front_axis: Vector3 = Vector3.FORWARD
var _l_arm_down_axis: Vector3 = Vector3.FORWARD
var _r_arm_down_axis: Vector3 = Vector3.FORWARD
var _model_arm_down_deg: float = 62.0
var _anim_phase: float = 0.0
var _crouch_blend: float = 0.0
var _flashlight_pose_blend: float = 0.0
var _carry_blend: float = 0.0
var _hyperfocus_blend: float = 0.0
var _action_anim_type: String = ""
var _action_anim_timer: float = 0.0
var _action_anim_duration: float = 0.4
var _busy_timer: float = 0.0
var _busy_total: float = 0.0
var _busy_clip: String = ""
var _busy_label_key: String = ""
var _busy_on_done: Callable = Callable()
var _pencil_ear_pivot: Node3D = null
var _pencil_hand_pivot: Node3D = null
var _pencil_prop: Node3D = null
var _pencil_scale: float = 0.78
var _pencil_ear_offset: Vector3 = Vector3.ZERO
var _pencil_ear_rot_deg: Vector3 = Vector3.ZERO
var _pencil_hand_offset: Vector3 = Vector3.ZERO
var _pencil_hand_rot_deg: Vector3 = Vector3.ZERO
var _flashlight_hand_pivot: Node3D = null
var _flashlight_hand_prop: Node3D = null
var _flashlight_lens_mat: StandardMaterial3D = null
var _backpack_spine_pivot: Node3D = null
var _backpack_prop: Node3D = null
var _notebook_hand_pivot: Node3D = null
var _notebook_prop: Node3D = null
var _grab_immunity_timer: float = 0.0
var _carrier_thief: Node3D = null
var _room_bounds_min: Vector2 = Vector2(-7.2, -5.2)
var _room_bounds_max: Vector2 = Vector2(7.2, 5.2)
var _is_initialized: bool = false


func _ready() -> void:
	add_to_group("twins")
	if character_id.is_empty():
		push_error("[BaseCharacter] FAIL FAST: character_id vacio en %s" % name)
		return
	if not ConfigLoader.is_valid:
		push_error("[BaseCharacter] FAIL FAST: ConfigLoader no es valido.")
		return

	var cfg: Dictionary = ConfigLoader.get_character_config(character_id)
	if cfg.is_empty():
		return

	var wave_cfg: Dictionary = ConfigLoader.get_act1_wave_config()
	_trap_place_distance = float(wave_cfg.get("trap_place_distance", 0.9))
	_rescue_interact_range = float(wave_cfg.get("rescue_interact_range", 1.8))
	_fall_recovery_y = float(wave_cfg.get("fall_recovery_y", -2.0))
	var safe_arr: Array = wave_cfg.get("safe_recovery_pos", [-2.4, 0.0, 0.6])
	if safe_arr.size() >= 3:
		_safe_recovery_pos = Vector3(float(safe_arr[0]), float(safe_arr[1]), float(safe_arr[2]))
	var bmin_arr: Array = wave_cfg.get("room_bounds_min", [-7.2, -5.2])
	var bmax_arr: Array = wave_cfg.get("room_bounds_max", [7.2, 5.2])
	if bmin_arr.size() >= 2:
		_room_bounds_min = Vector2(float(bmin_arr[0]), float(bmin_arr[1]))
	if bmax_arr.size() >= 2:
		_room_bounds_max = Vector2(float(bmax_arr[0]), float(bmax_arr[1]))

	var controls_cfg: Dictionary = ConfigLoader.get_controls_config()
	_partner_follow_distance = float(controls_cfg.get("partner_follow_distance", 1.65))
	_partner_stop_distance = float(controls_cfg.get("partner_stop_distance", 1.15))
	_partner_danger_radius = float(controls_cfg.get("partner_danger_radius", 4.8))

	_abilities_cfg = ConfigLoader.get_abilities_config()
	fart_charges = int(_abilities_cfg.get("constantino_fart_starting_charges", 3))

	_survival_cfg = ConfigLoader.get_survival_config()
	_lighting_cfg = ConfigLoader.get_lighting_config()
	_load_survival_config(cfg)

	_load_character_stats(cfg)
	_setup_collision_capsule()
	_apply_visual_palette(cfg)
	_setup_character_model(cfg)
	_setup_flashlight(cfg)
	_setup_trap_preview()

	if GameState != null and not GameState.TRAP_ORDER.is_empty():
		selected_trap_id = GameState.TRAP_ORDER[0]

	if EventBus != null:
		EventBus.active_character_changed.connect(_on_control_state_changed)
		EventBus.coop_mode_changed.connect(_on_control_state_changed)
		EventBus.tiimo_barked.connect(_on_tiimo_barked)
		EventBus.progression_changed.connect(_on_progression_changed)
		EventBus.phase_changed.connect(_on_phase_changed)

	_apply_progression_bonuses()
	_refresh_control_indicator()
	call_deferred("_register_twin_collision_exceptions")
	_is_initialized = true


func _register_twin_collision_exceptions() -> void:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node != self and node is PhysicsBody3D:
			add_collision_exception_with(node as PhysicsBody3D)


func _physics_process(delta: float) -> void:
	if not _is_initialized:
		return

	if GameState != null and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open):
		_set_trap_preview_visible(false)
		if _is_prompt_owner() and EventBus != null:
			EventBus.interact_prompt_changed.emit("", Vector3.ZERO, false)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if global_position.y < _fall_recovery_y:
		global_position = _safe_recovery_pos
		velocity = Vector3.ZERO
		return

	if _ability1_cd > 0.0:
		_ability1_cd = maxf(0.0, _ability1_cd - delta)
	if _ability2_cd > 0.0:
		_ability2_cd = maxf(0.0, _ability2_cd - delta)
	if _grab_immunity_timer > 0.0:
		_grab_immunity_timer = maxf(0.0, _grab_immunity_timer - delta)

	_process_survival(delta)

	if is_busy and (is_being_carried or is_captured or is_paralyzed or is_hidden
			or not (GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE])):
		cancel_timed_action()

	if is_being_carried:
		_set_trap_preview_visible(false)
		_update_procedural_skeleton_anim(delta)
		velocity = Vector3.ZERO
		return

	if not is_hidden:
		if not is_on_floor():
			velocity.y -= _gravity * delta
		elif velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y = 0.0

	if is_captured:
		_set_trap_preview_visible(false)
		_update_procedural_skeleton_anim(delta)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		if GameState != null and GameState.phase == GameState.PHASE_SIEGE:
			rescue_time_remaining = maxf(0.0, rescue_time_remaining - delta)
			if EventBus != null:
				EventBus.rescue_timer_updated.emit(character_id, rescue_time_remaining)
			if rescue_time_remaining <= 0.0:
				GameState.notify_rescue_timeout(character_id)
		return

	if GameState != null and (GameState.phase == GameState.PHASE_VICTORY or GameState.phase == GameState.PHASE_DEFEAT):
		_set_trap_preview_visible(false)
		if _is_prompt_owner() and EventBus != null:
			EventBus.interact_prompt_changed.emit("", Vector3.ZERO, false)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if is_paralyzed:
		_set_trap_preview_visible(false)
		_paralyze_timer -= delta
		_paralyze_shake_phase += delta * 42.0
		if body_pivot != null:
			body_pivot.position.x = sin(_paralyze_shake_phase) * 0.045
		_update_procedural_skeleton_anim(delta)
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_hidden:
			move_and_slide()
		if _paralyze_timer <= 0.0:
			clear_fear_paralysis()
		return

	if is_busy:
		_process_timed_action(delta)
		return

	if is_hidden:
		_set_trap_preview_visible(false)
		_update_crouch_visual_and_capsule(delta)
		_update_procedural_skeleton_anim(delta)
		if is_controlled:
			if InputRouter.is_ability_2_just_pressed(character_id):
				_trigger_ability_2()
			elif InputRouter.is_interact_just_pressed(character_id) or InputRouter.get_move_vector(character_id).length_squared() > 0.08:
				exit_hide_spot()
			elif _is_prompt_owner() and EventBus != null:
				EventBus.interact_prompt_changed.emit(tr("PROMPT_EXIT_HIDE"), global_position + Vector3(0.0, 1.35, 0.0), true)
		elif InputRouter.is_ready and InputRouter.coop_mode == InputRouter.MODE_1P and InputRouter.partner_mode == InputRouter.PARTNER_FOLLOW:
			var follow_leader: BaseCharacter = _find_active_sibling()
			if follow_leader == null or not follow_leader.is_hidden:
				exit_hide_spot()
		return

	if not is_controlled:
		_set_trap_preview_visible(false)
		if InputRouter.is_ready and InputRouter.coop_mode == InputRouter.MODE_1P:
			_process_partner_ai(delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
			velocity.z = move_toward(velocity.z, 0.0, _friction * delta)
			move_and_slide()
		_update_procedural_skeleton_anim(delta)
		return

	if InputRouter.is_flashlight_just_pressed(character_id):
		_set_flashlight_enabled(not is_flashlight_on)

	var qte_reserved: bool = InputRouter.is_qte_input_reserved(character_id)
	if InputRouter.is_cycle_trap_just_pressed(character_id) and not qte_reserved:
		_cycle_selected_trap()

	if InputRouter.is_interact_just_pressed(character_id) and not qte_reserved:
		_handle_interact_action()

	if InputRouter.is_ability_1_just_pressed(character_id):
		_trigger_ability_1()

	if InputRouter.is_ability_2_just_pressed(character_id):
		_trigger_ability_2()

	if is_hyperfocused:
		_process_hyperfocus(delta)
		_update_procedural_skeleton_anim(delta)
		return

	var wants_sneak: bool = InputRouter.is_sneaking_input(character_id)
	_set_sneaking_state(wants_sneak)
	_update_crouch_visual_and_capsule(delta)

	var move_input: Vector2 = InputRouter.get_move_vector(character_id)
	var move_dir: Vector3 = _project_input_to_camera_xz(move_input)
	var target_speed: float = _walk_speed * (_sneak_speed_multiplier if is_sneaking else 1.0)
	var target_vx: float = move_dir.x * target_speed
	var target_vz: float = move_dir.z * target_speed

	var rate: float = _acceleration if move_dir.length_squared() > 0.001 else _friction
	velocity.x = move_toward(velocity.x, target_vx, rate * delta)
	velocity.z = move_toward(velocity.z, target_vz, rate * delta)

	move_and_slide()

	if move_dir.length_squared() > 0.01 and visual_root != null:
		var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(_turn_speed * delta, 0.0, 1.0))

	_update_procedural_skeleton_anim(delta)
	_update_prompt_and_preview()


func pickup_chair() -> bool:
	if is_carrying_chair or is_hidden or is_captured:
		return false
	is_carrying_chair = true
	if carried_chair_visual != null:
		carried_chair_visual.visible = true
	if EventBus != null:
		EventBus.trap_selected_changed.emit(character_id, selected_trap_id)
	return true


func consume_carried_chair() -> bool:
	if not is_carrying_chair:
		return false
	is_carrying_chair = false
	if carried_chair_visual != null:
		carried_chair_visual.visible = false
	if EventBus != null:
		EventBus.trap_selected_changed.emit(character_id, selected_trap_id)
	return true


func enter_hide_spot(spot: Node, hide_pos: Vector3) -> void:
	if is_hidden or is_captured or is_carrying_chair:
		return
	_pre_hide_pos = global_position
	_pre_hide_flashlight_on = is_flashlight_on
	_active_hide_spot = spot
	is_hidden = true
	_set_sneaking_state(true)
	_set_flashlight_enabled(false)
	if collision_shape != null:
		collision_shape.disabled = true
	global_position = Vector3(hide_pos.x, 0.0, hide_pos.z)
	velocity = Vector3.ZERO
	if EventBus != null:
		EventBus.character_sneak_changed.emit(character_id, true)


func exit_hide_spot() -> void:
	if not is_hidden:
		return
	is_hidden = false
	_active_hide_spot = null
	if collision_shape != null:
		collision_shape.disabled = false
	global_position = Vector3(_pre_hide_pos.x, 0.0, _pre_hide_pos.z)
	velocity = Vector3.ZERO
	_set_flashlight_enabled(_pre_hide_flashlight_on)
	_set_sneaking_state(false)


func apply_fear_paralysis(seconds: float) -> void:
	if is_captured or seconds <= 0.0:
		return
	_cancel_hyperfocus()
	is_paralyzed = true
	_paralyze_timer = maxf(_paralyze_timer, seconds)
	_paralyze_shake_phase = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_PARALYZED", global_position + Vector3(0.0, 1.65, 0.0), Color("#c084fc"))
		EventBus.survival_state_changed.emit(character_id, battery_level, fear_level)


func clear_fear_paralysis() -> void:
	if not is_paralyzed and _paralyze_timer <= 0.0:
		return
	is_paralyzed = false
	_paralyze_timer = 0.0
	if body_pivot != null:
		body_pivot.position.x = 0.0
	if EventBus != null:
		EventBus.survival_state_changed.emit(character_id, battery_level, fear_level)


func get_active_hide_spot() -> Node:
	return _active_hide_spot


func is_grab_immune() -> bool:
	return _grab_immunity_timer > 0.0


func set_being_grabbed(carrier: Node3D) -> void:
	if is_captured or is_being_carried:
		return
	if is_hidden:
		is_hidden = false
		_active_hide_spot = null
	if collision_shape != null:
		collision_shape.disabled = true
	consume_carried_chair()
	_cancel_hyperfocus()
	clear_fear_paralysis()
	_set_trap_preview_visible(false)
	_set_sneaking_state(false)
	is_being_carried = true
	is_in_escape_qte = true
	_carrier_thief = carrier
	velocity = Vector3.ZERO
	_refresh_control_indicator()


func set_being_carried(carrier: Node3D) -> void:
	is_being_carried = true
	is_in_escape_qte = false
	_carrier_thief = carrier
	if collision_shape != null:
		collision_shape.disabled = true
	_refresh_control_indicator()


func escape_from_grab(push_pos: Vector3, immunity_seconds: float) -> void:
	_release_carry_state(push_pos, immunity_seconds)
	_play_action_anim("escape", 0.55)


func release_from_carry(drop_pos: Vector3, immunity_seconds: float) -> void:
	_release_carry_state(drop_pos, immunity_seconds)
	_play_action_anim("escape", 0.45)


func _release_carry_state(target_pos: Vector3, immunity_seconds: float) -> void:
	is_being_carried = false
	is_in_escape_qte = false
	_carrier_thief = null
	_grab_immunity_timer = maxf(0.1, immunity_seconds)
	if collision_shape != null:
		collision_shape.disabled = false
	global_position = Vector3(
		clampf(target_pos.x, _room_bounds_min.x, _room_bounds_max.x),
		0.0,
		clampf(target_pos.z, _room_bounds_min.y, _room_bounds_max.y)
	)
	velocity = Vector3.ZERO
	_refresh_control_indicator()


func set_captured(penitence_pos: Vector3, rescue_seconds: float) -> void:
	if is_captured:
		return
	is_being_carried = false
	is_in_escape_qte = false
	_carrier_thief = null
	_grab_immunity_timer = 0.0
	if is_hidden:
		is_hidden = false
		_active_hide_spot = null
	if collision_shape != null:
		collision_shape.disabled = false
	consume_carried_chair()
	_cancel_hyperfocus()
	clear_fear_paralysis()
	_set_trap_preview_visible(false)

	is_captured = true
	_set_sneaking_state(false)
	rescue_time_remaining = rescue_seconds
	var slot_offset_x: float = -0.55 if character_id == InputRouter.CHAR_MAXIMO else 0.55
	global_position = penitence_pos + Vector3(slot_offset_x, 0.0, 0.0)
	velocity = Vector3.ZERO
	if body_pivot != null and _skeleton == null:
		body_pivot.scale.y = _crouch_visual_scale_y
	if GameState != null:
		GameState.set_twin_captured(character_id, true)
	if EventBus != null:
		EventBus.twin_captured.emit(character_id, rescue_seconds)
	_refresh_control_indicator()


func rescue(rescuer_id: String) -> void:
	if not is_captured:
		return
	is_captured = false
	rescue_time_remaining = 0.0
	if body_pivot != null:
		body_pivot.scale.y = 1.0
	if GameState != null:
		GameState.set_twin_captured(character_id, false)
		GameState.add_exp("twin_rescued")
		var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
		if prog != null and prog.has_method("has_skill") and bool(prog.call("has_skill", InputRouter.CHAR_CONSTANTINO, "b", 3)):
			GameState.add_exp("twin_rescued")
	if EventBus != null:
		EventBus.twin_rescued.emit(character_id, rescuer_id)
		EventBus.onomatopoeia_requested.emit("ONOM_RESCUED", global_position + Vector3(0.0, 1.5, 0.0), Color("#22c55e"))
	_refresh_control_indicator()


func reset_for_act(spawn_pos: Vector3) -> void:
	is_captured = false
	is_being_carried = false
	is_in_escape_qte = false
	_carrier_thief = null
	_grab_immunity_timer = 0.0
	is_hidden = false
	_active_hide_spot = null
	if collision_shape != null:
		collision_shape.disabled = false
	consume_carried_chair()
	_cancel_hyperfocus()
	clear_fear_paralysis()
	_set_trap_preview_visible(false)

	_set_sneaking_state(false)
	rescue_time_remaining = 0.0
	_ability1_cd = 0.0
	_ability2_cd = 0.0
	fart_charges = int(_abilities_cfg.get("constantino_fart_starting_charges", 3))
	_reset_survival_and_inventory()
	selected_trap_id = _starting_pockets[0] if not _starting_pockets.is_empty() else GameState.TRAP_ORDER[0]
	global_position = spawn_pos
	velocity = Vector3.ZERO
	if body_pivot != null:
		body_pivot.scale.y = 1.0
	if visual_root != null:
		visual_root.rotation = Vector3.ZERO
	var cfg: Dictionary = ConfigLoader.get_character_config(character_id)
	_set_flashlight_enabled(bool(cfg.get("starts_with_flashlight_on", true)))
	if EventBus != null:
		EventBus.trap_selected_changed.emit(character_id, selected_trap_id)
		EventBus.interact_prompt_changed.emit("", Vector3.ZERO, false)
		EventBus.ability_state_changed.emit(character_id)
		EventBus.inventory_changed.emit(character_id)
		EventBus.survival_state_changed.emit(character_id, battery_level, fear_level)
	_refresh_control_indicator()


func _process_partner_ai(delta: float) -> void:
	var leader: BaseCharacter = _find_active_sibling()
	var enemy_near: bool = _is_enemy_nearby(_partner_danger_radius)
	var stay_mode: bool = InputRouter.partner_mode == InputRouter.PARTNER_STAY

	if not stay_mode and leader != null and leader.is_hidden and not leader.is_captured and not is_hidden and not is_carrying_chair:
		var spot: InteractiveHideSpot = leader.get_active_hide_spot() as InteractiveHideSpot
		if spot != null:
			var to_spot: Vector3 = Vector3(spot.global_position.x - global_position.x, 0.0, spot.global_position.z - global_position.z)
			if to_spot.length() <= 2.4:
				enter_hide_spot(spot, spot.get_hide_position_for(self))
				return
			_set_sneaking_state(true)
			_update_crouch_visual_and_capsule(delta)
			var spot_dir: Vector3 = to_spot.normalized()
			var sneak_speed: float = _walk_speed * _sneak_speed_multiplier
			velocity.x = move_toward(velocity.x, spot_dir.x * sneak_speed, _acceleration * delta)
			velocity.z = move_toward(velocity.z, spot_dir.z * sneak_speed, _acceleration * delta)
			if visual_root != null:
				var spot_yaw: float = atan2(-spot_dir.x, -spot_dir.z)
				visual_root.rotation.y = lerp_angle(visual_root.rotation.y, spot_yaw, clampf(_turn_speed * delta, 0.0, 1.0))
			move_and_slide()
			return

	if stay_mode or leader == null or leader.is_hidden or leader.is_captured or leader.is_being_carried:
		_set_sneaking_state(true if (stay_mode or enemy_near) else false)
		_update_crouch_visual_and_capsule(delta)
		velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, _friction * delta)
		move_and_slide()
		return

	var to_leader: Vector3 = Vector3(leader.global_position.x - global_position.x, 0.0, leader.global_position.z - global_position.z)
	var dist: float = to_leader.length()
	var wants_sneak: bool = leader.is_sneaking or enemy_near
	_set_sneaking_state(wants_sneak)
	_update_crouch_visual_and_capsule(delta)

	if dist > _partner_follow_distance:
		var move_dir: Vector3 = to_leader.normalized()
		var speed: float = _walk_speed * (_sneak_speed_multiplier if is_sneaking else 1.0)
		velocity.x = move_toward(velocity.x, move_dir.x * speed, _acceleration * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * speed, _acceleration * delta)
		if visual_root != null:
			var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(_turn_speed * delta, 0.0, 1.0))
	elif dist <= _partner_stop_distance:
		velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, _friction * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, _friction * delta)

	move_and_slide()


func _find_active_sibling() -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if not (node is BaseCharacter) or node == self:
			continue
		var sibling: BaseCharacter = node as BaseCharacter
		if sibling.character_id == InputRouter.active_character_id:
			return sibling
	return null


func _is_enemy_nearby(radius: float) -> bool:
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is ThiefNovato):
			continue
		var thief: ThiefNovato = node as ThiefNovato
		if thief.is_fleeing():
			continue
		var dist: float = Vector2(thief.global_position.x - global_position.x, thief.global_position.z - global_position.z).length()
		if dist <= radius:
			return true
	return false


func _set_sneaking_state(wants_sneak: bool) -> void:
	if wants_sneak == is_sneaking:
		return
	is_sneaking = wants_sneak
	if EventBus != null:
		EventBus.character_sneak_changed.emit(character_id, is_sneaking)


func _cycle_selected_trap() -> void:
	var order: Array[String] = GameState.TRAP_ORDER
	if order.is_empty():
		return
	var idx: int = order.find(selected_trap_id)
	var next_idx: int = (idx + 1) % order.size()
	selected_trap_id = order[next_idx]
	if EventBus != null:
		EventBus.trap_selected_changed.emit(character_id, selected_trap_id)


func _handle_interact_action() -> void:
	var captured_sibling: BaseCharacter = _find_captured_sibling_in_range()
	if captured_sibling != null:
		captured_sibling.rescue(character_id)
		return

	var nearest_interactable: InteractableBase = _find_nearest_interactable()
	if nearest_interactable != null:
		var use_seconds: float = nearest_interactable.get_use_seconds(self)
		if use_seconds > 0.0:
			var target: InteractableBase = nearest_interactable
			begin_timed_action(use_seconds, _busy_clip_for(target), "PROMPT_BUSY_ACTION", func() -> void:
				if is_instance_valid(target) and target.can_interact(self):
					target.interact(self))
		elif nearest_interactable.interact(self):
			_play_action_anim("interact", 0.38)
		return

	var director: Node = get_tree().get_first_node_in_group("wave_director")
	if director == null:
		return

	if not (GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]):
		return
	# La posición se fija al empezar: mientras la arma no se mueve, así que es donde va a quedar.
	var place_pos: Vector3 = _get_trap_place_world_pos()
	if is_carrying_chair and director.has_method("place_free_chair_trap"):
		begin_timed_action(_trap_place_seconds("silla"), "Fixing_Kneeling", "PROMPT_BUSY_TRAP", func() -> void:
			if is_carrying_chair and bool(director.call("place_free_chair_trap", place_pos, character_id)):
				consume_carried_chair())
		return

	var trap_id: String = selected_trap_id
	if get_pocket_count(trap_id) > 0 and director.has_method("place_pocket_trap"):
		begin_timed_action(_trap_place_seconds(trap_id), "Fixing_Kneeling", "PROMPT_BUSY_TRAP", func() -> void:
			if get_pocket_count(trap_id) > 0 and bool(director.call("place_pocket_trap", trap_id, place_pos, character_id)):
				consume_pocket_item(trap_id))


func _trap_place_seconds(trap_id: String) -> float:
	return float(ConfigLoader.get_trap_config(trap_id).get("place_seconds", 1.0))


func _busy_clip_for(target: InteractableBase) -> String:
	if target is InteractiveEntry:
		return "Push" if (target as InteractiveEntry).is_door else "Interact"
	return "Fixing_Kneeling"


## Empieza una acción con duración: el personaje frena, hace la animación y al terminar se llama
## on_done. Si lo interrumpen (lo agarran, se asusta...) se cancela sin gastar nada.
func begin_timed_action(seconds: float, clip: String, label_key: String, on_done: Callable) -> bool:
	if is_busy or seconds <= 0.0:
		return false
	is_busy = true
	_busy_total = seconds
	_busy_timer = seconds
	_busy_clip = clip
	_busy_label_key = label_key
	_busy_on_done = on_done
	_set_sneaking_state(false)
	return true


func cancel_timed_action() -> void:
	if not is_busy:
		return
	is_busy = false
	_busy_timer = 0.0
	_busy_on_done = Callable()


func get_busy_progress() -> float:
	return 0.0 if not is_busy or _busy_total <= 0.0 else clampf(1.0 - _busy_timer / _busy_total, 0.0, 1.0)


func _process_timed_action(delta: float) -> void:
	_set_trap_preview_visible(false)
	velocity.x = move_toward(velocity.x, 0.0, _friction * 2.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, _friction * 2.0 * delta)
	if not is_hidden:
		move_and_slide()
	_busy_timer -= delta
	if _is_prompt_owner() and EventBus != null:
		var pct: int = int(round(get_busy_progress() * 100.0))
		EventBus.interact_prompt_changed.emit(tr(_busy_label_key) % pct, global_position + Vector3(0.0, 1.6, 0.0), true)
	_update_procedural_skeleton_anim(delta)
	if _busy_timer <= 0.0:
		var done: Callable = _busy_on_done
		is_busy = false
		_busy_on_done = Callable()
		if done.is_valid():
			done.call()


func _find_captured_sibling_in_range() -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if not (node is BaseCharacter) or node == self:
			continue
		var sibling: BaseCharacter = node as BaseCharacter
		if not sibling.is_captured:
			continue
		var dist_xz: float = Vector2(sibling.global_position.x - global_position.x, sibling.global_position.z - global_position.z).length()
		if dist_xz <= _rescue_interact_range:
			return sibling
	return null


func _find_nearest_interactable() -> InteractableBase:
	var best: InteractableBase = null
	var best_dist: float = INF
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if not (node is InteractableBase):
			continue
		var item: InteractableBase = node as InteractableBase
		if not item.can_interact(self):
			continue
		var dist_xz: float = Vector2(item.global_position.x - global_position.x, item.global_position.z - global_position.z).length()
		if dist_xz <= item.interact_radius and dist_xz < best_dist:
			best_dist = dist_xz
			best = item
	return best


func _get_trap_place_world_pos() -> Vector3:
	var forward_xz: Vector3 = Vector3.FORWARD
	if visual_root != null:
		var f: Vector3 = -visual_root.global_transform.basis.z
		f.y = 0.0
		if f.length_squared() > 0.001:
			forward_xz = f.normalized()
	return global_position + forward_xz * _trap_place_distance


func _is_prompt_owner() -> bool:
	if not InputRouter.is_ready:
		return character_id == InputRouter.CHAR_MAXIMO
	if InputRouter.coop_mode == InputRouter.MODE_1P:
		return character_id == InputRouter.active_character_id
	return character_id == InputRouter.CHAR_MAXIMO


func _update_prompt_and_preview() -> void:
	var captured_sibling: BaseCharacter = _find_captured_sibling_in_range()
	var nearest_interactable: InteractableBase = _find_nearest_interactable()

	if _is_prompt_owner() and EventBus != null:
		if captured_sibling != null:
			EventBus.interact_prompt_changed.emit(tr("PROMPT_RESCUE_TWIN"), captured_sibling.global_position + Vector3(0.0, 1.5, 0.0), true)
		elif nearest_interactable != null:
			EventBus.interact_prompt_changed.emit(nearest_interactable.get_prompt_text(self), nearest_interactable.get_prompt_world_pos(), true)
		else:
			EventBus.interact_prompt_changed.emit("", Vector3.ZERO, false)

	var can_show_preview: bool = (
		captured_sibling == null
		and nearest_interactable == null
		and (is_carrying_chair or get_pocket_count(selected_trap_id) > 0)
	)
	_set_trap_preview_visible(can_show_preview)
	if can_show_preview and _preview_mat != null:
		var col: Color = Color("#a16207") if is_carrying_chair else Color(str(ConfigLoader.get_trap_config(selected_trap_id).get("color", "#38bdf8")))
		_preview_mat.albedo_color = Color(col.r, col.g, col.b, 0.58)
		_preview_mat.emission = col


func _set_trap_preview_visible(vis: bool) -> void:
	if trap_preview_mesh != null:
		trap_preview_mesh.visible = vis


func _setup_trap_preview() -> void:
	if trap_preview_mesh == null:
		return
	_preview_mat = StandardMaterial3D.new()
	_preview_mat.albedo_color = Color(0.22, 0.74, 0.97, 0.55)
	_preview_mat.emission_enabled = true
	_preview_mat.emission = Color(0.22, 0.74, 0.97, 1.0)
	_preview_mat.emission_energy_multiplier = 1.1
	_preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trap_preview_mesh.material_override = _preview_mat
	trap_preview_mesh.visible = false


func _load_character_stats(cfg: Dictionary) -> void:
	_walk_speed = float(cfg.get("walk_speed", 4.2))
	_base_walk_speed = _walk_speed
	_sneak_speed_multiplier = float(cfg.get("sneak_speed_multiplier", 0.55))
	_acceleration = float(cfg.get("acceleration", 26.0))
	_friction = float(cfg.get("friction", 22.0))
	_turn_speed = float(cfg.get("turn_speed", 12.0))
	_stand_height = float(cfg.get("stand_height", 1.35))
	_crouch_height = float(cfg.get("crouch_height", 0.85))
	_crouch_visual_scale_y = float(cfg.get("crouch_visual_scale_y", 0.64))
	_body_radius = float(cfg.get("body_radius", 0.30))
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	if flashlight_rig != null:
		_stand_flashlight_y = flashlight_rig.position.y
		_crouch_flashlight_y = _stand_flashlight_y * _crouch_visual_scale_y


func _setup_collision_capsule() -> void:
	if collision_shape == null or collision_shape.shape == null:
		push_error("[BaseCharacter] Falta CollisionShape3D o shape en %s" % name)
		return
	var duplicated: Shape3D = collision_shape.shape.duplicate()
	if duplicated is CapsuleShape3D:
		_capsule = duplicated as CapsuleShape3D
		_capsule.radius = _body_radius
		_capsule.height = _stand_height
		collision_shape.shape = _capsule
		collision_shape.position.y = _stand_height * 0.5


func _apply_visual_palette(cfg: Dictionary) -> void:
	var accent: Color = Color(str(cfg.get("accent_color", "#3b82f6")))
	_accent_color = accent
	var secondary: Color = Color(str(cfg.get("secondary_color", "#1e3a8a")))
	var skin: Color = Color(str(cfg.get("skin_color", "#f3c6a5")))
	var hair: Color = Color(str(cfg.get("hair_color", "#3b2820")))

	_set_mesh_color(torso_mesh, accent, 0.72)
	_set_mesh_color(head_mesh, skin, 0.85)
	_set_mesh_color(hair_mesh, secondary if character_id == InputRouter.CHAR_CONSTANTINO else hair, 0.78)
	_set_mesh_color(accessory_mesh, secondary, 0.55)
	_set_mesh_color(flashlight_mesh, Color("#334155"), 0.45)

	if selection_ring != null:
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.78)
		_ring_mat.emission_enabled = true
		_ring_mat.emission = accent
		_ring_mat.emission_energy_multiplier = 1.4
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		selection_ring.material_override = _ring_mat


func _set_mesh_color(mesh_node: MeshInstance3D, color_val: Color, roughness_val: float) -> void:
	if mesh_node == null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color_val
	mat.roughness = roughness_val
	mesh_node.material_override = mat


func _setup_flashlight(cfg: Dictionary) -> void:
	var fl_color: Color = Color(str(cfg.get("flashlight_color", "#fff3cf")))
	var optics: Dictionary = _lighting_cfg.get("flashlight_optics", {})
	var pitch_deg: float = float(optics.get("pitch_deg", -10.0))

	if flashlight_spot != null:
		flashlight_spot.light_color = fl_color
		_base_flashlight_energy = float(cfg.get("flashlight_energy", 6.4))
		flashlight_spot.light_energy = _base_flashlight_energy
		flashlight_spot.spot_range = float(cfg.get("flashlight_range", 11.5))
		flashlight_spot.spot_angle = float(cfg.get("flashlight_angle_deg", 44.0))
		flashlight_spot.spot_attenuation = float(optics.get("spot_attenuation", 1.65))
		flashlight_spot.spot_angle_attenuation = float(optics.get("spot_angle_attenuation", 2.4))
		flashlight_spot.shadow_enabled = true
		flashlight_spot.shadow_blur = float(optics.get("shadow_blur", 2.2))
		flashlight_spot.light_projector = _get_or_build_flashlight_projector(optics)
		flashlight_spot.rotation_degrees.x = pitch_deg

	if flashlight_fill != null:
		flashlight_fill.light_color = fl_color
		flashlight_fill.light_energy = float(cfg.get("flashlight_fill_energy", 0.35))
		flashlight_fill.omni_range = float(cfg.get("flashlight_fill_range", 2.6))
		flashlight_fill.omni_attenuation = float(optics.get("fill_attenuation", 2.0))

	if flashlight_cone_visual != null:
		var beam_len: float = float(optics.get("beam_length", 4.2))
		var top_r: float = float(optics.get("beam_top_radius", 0.045))
		var bot_r: float = float(optics.get("beam_bottom_radius", 1.55))
		var beam_mesh: CylinderMesh = CylinderMesh.new()
		beam_mesh.top_radius = top_r
		beam_mesh.bottom_radius = bot_r
		beam_mesh.height = beam_len
		beam_mesh.radial_segments = 32
		beam_mesh.rings = 16
		beam_mesh.cap_top = false
		beam_mesh.cap_bottom = false
		flashlight_cone_visual.mesh = beam_mesh

		var pitch_rad: float = deg_to_rad(pitch_deg)
		flashlight_cone_visual.position = Vector3(0.0, sin(pitch_rad) * beam_len * 0.5, -cos(pitch_rad) * beam_len * 0.5)
		flashlight_cone_visual.rotation_degrees = Vector3(90.0 + pitch_deg, 0.0, 0.0)

		_beam_mat = ShaderMaterial.new()
		_beam_mat.shader = FLASHLIGHT_BEAM_SHADER
		_beam_mat.set_shader_parameter("beam_color", fl_color)
		_beam_mat.set_shader_parameter("opacity", float(optics.get("beam_opacity", 0.14)))
		_beam_mat.set_shader_parameter("edge_softness", float(optics.get("beam_edge_softness", 2.4)))
		_beam_mat.set_shader_parameter("length_fade_power", float(optics.get("beam_length_fade_power", 1.85)))
		_beam_mat.set_shader_parameter("depth_fade_dist", float(optics.get("beam_depth_fade", 0.55)))
		_beam_mat.set_shader_parameter("intensity_mult", 1.0)
		flashlight_cone_visual.material_override = _beam_mat
		flashlight_cone_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	is_flashlight_on = bool(cfg.get("starts_with_flashlight_on", true))
	_apply_flashlight_visibility()


func _get_or_build_flashlight_projector(optics: Dictionary) -> ImageTexture:
	if _shared_projector_tex != null:
		return _shared_projector_tex

	var tex_size: int = clampi(int(optics.get("projector_size", 128)), 32, 512)
	var core_weight: float = float(optics.get("projector_core_weight", 0.68))
	var core_sharpness: float = float(optics.get("projector_core_sharpness", 7.5))
	var spill_weight: float = float(optics.get("projector_spill_weight", 0.42))
	var spill_power: float = float(optics.get("projector_spill_power", 2.1))

	var img: Image = Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	var half: float = float(tex_size) * 0.5
	for y: int in range(tex_size):
		var dy: float = (float(y) + 0.5 - half) / half
		for x: int in range(tex_size):
			var dx: float = (float(x) + 0.5 - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r >= 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))
				continue
			var core: float = exp(-r * r * core_sharpness) * core_weight
			var spill: float = pow(clampf(1.0 - r, 0.0, 1.0), spill_power) * spill_weight
			var edge_mask: float = 1.0 - smoothstep(0.62, 0.96, r)
			var val: float = clampf((core + spill) * edge_mask, 0.0, 1.0)
			var tint: Color = Color(1.0, 0.99, 0.95).lerp(Color(1.0, 0.84, 0.60), clampf(r * 1.15, 0.0, 1.0))
			img.set_pixel(x, y, Color(tint.r * val, tint.g * val, tint.b * val, 1.0))

	img.generate_mipmaps()
	_shared_projector_tex = ImageTexture.create_from_image(img)
	return _shared_projector_tex


func _set_flashlight_enabled(enabled: bool) -> void:
	if enabled and battery_level <= 0.0:
		if is_controlled and EventBus != null:
			EventBus.onomatopoeia_requested.emit("ONOM_NO_BATTERY", global_position + Vector3(0.0, 1.5, 0.0), Color("#ef4444"))
		enabled = false
	if is_flashlight_on == enabled:
		return
	is_flashlight_on = enabled
	_apply_flashlight_visibility()
	if EventBus != null:
		EventBus.character_flashlight_changed.emit(character_id, is_flashlight_on)


func _apply_flashlight_visibility() -> void:
	if flashlight_spot != null:
		flashlight_spot.visible = is_flashlight_on
	if flashlight_fill != null:
		flashlight_fill.visible = is_flashlight_on
	if flashlight_cone_visual != null:
		flashlight_cone_visual.visible = is_flashlight_on
	if _flashlight_lens_mat != null:
		_flashlight_lens_mat.emission_enabled = is_flashlight_on
		_flashlight_lens_mat.albedo_color = Color("#fff3b0") if is_flashlight_on else Color("#475569")


func _update_crouch_visual_and_capsule(delta: float) -> void:
	var target_scale_y: float = _crouch_visual_scale_y if is_sneaking else 1.0
	var lerp_alpha: float = clampf(14.0 * delta, 0.0, 1.0)
	_crouch_blend = lerpf(_crouch_blend, 1.0 if is_sneaking else 0.0, lerp_alpha)
	if body_pivot != null:
		body_pivot.scale.y = 1.0 if _skeleton != null else lerpf(body_pivot.scale.y, target_scale_y, lerp_alpha)
	if flashlight_rig != null:
		var target_fl_y: float = _crouch_flashlight_y if is_sneaking else _stand_flashlight_y
		flashlight_rig.position.y = lerpf(flashlight_rig.position.y, target_fl_y, lerp_alpha)
	if _capsule != null and collision_shape != null:
		var target_h: float = _crouch_height if is_sneaking else _stand_height
		_capsule.height = lerpf(_capsule.height, target_h, lerp_alpha)
		collision_shape.position.y = _capsule.height * 0.5


func _setup_character_model(cfg: Dictionary) -> void:
	var model_path: String = str(cfg.get("model_scene_path", ""))
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		return
	var packed: PackedScene = load(model_path) as PackedScene
	if packed == null:
		return

	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		return
	instance.name = "ModelRig"
	var m_scale: float = float(cfg.get("model_scale", 1.28))
	var m_yaw: float = float(cfg.get("model_yaw_deg", 0.0))
	_model_arm_down_deg = float(cfg.get("model_arm_down_deg", 62.0))
	instance.scale = Vector3.ONE * m_scale
	instance.rotation_degrees = Vector3(0.0, m_yaw, 0.0)
	if body_pivot != null:
		body_pivot.add_child(instance)
	else:
		visual_root.add_child(instance)
	_model_root = instance

	if body_pivot != null:
		for placeholder_name: String in ["Legs", "Torso", "Head", "HairOrCap", "Accessory", "FlashlightMesh", "BackpackVisual"]:
			var ph: Node3D = body_pivot.get_node_or_null(placeholder_name) as Node3D
			if ph != null:
				ph.visible = false

	_upgrade_carried_chair_visual(cfg)
	if flashlight_rig != null:
		flashlight_rig.position = Vector3(0.16, 0.62, -0.32)
		_stand_flashlight_y = 0.62
		_crouch_flashlight_y = 0.44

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

	_setup_pencil_prop(cfg)
	_setup_hand_flashlight_prop(cfg)
	_setup_backpack_socket_prop(cfg)
	_setup_notebook_socket_prop()
	_update_procedural_skeleton_anim(0.016)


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
	var head_pos: Vector3 = _skeleton.get_bone_global_rest(int(_bone_indices["Head"])).origin if _bone_indices.has("Head") else hips_pos + Vector3(0.0, 0.0, 0.3)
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


func _setup_pencil_prop(cfg: Dictionary) -> void:
	var pencil_path: String = str(cfg.get("pencil_scene_path", ""))
	if pencil_path.is_empty() or not ResourceLoader.exists(pencil_path) or _skeleton == null:
		return
	var packed: PackedScene = load(pencil_path) as PackedScene
	if packed == null:
		return

	_pencil_scale = float(cfg.get("pencil_scale", 0.78))
	var ear_arr: Array = cfg.get("pencil_ear_offset", [-0.115, 0.075, -0.005])
	var ear_rot_arr: Array = cfg.get("pencil_ear_rot_deg", [-16.0, 0.0, -5.0])
	var hand_arr: Array = cfg.get("pencil_hand_offset", [0.02, -0.02, 0.05])
	var hand_rot_arr: Array = cfg.get("pencil_hand_rot_deg", [48.0, 12.0, 0.0])
	_pencil_ear_offset = Vector3(float(ear_arr[0]), float(ear_arr[1]), float(ear_arr[2]))
	_pencil_ear_rot_deg = Vector3(float(ear_rot_arr[0]), float(ear_rot_arr[1]), float(ear_rot_arr[2]))
	_pencil_hand_offset = Vector3(float(hand_arr[0]), float(hand_arr[1]), float(hand_arr[2]))
	_pencil_hand_rot_deg = Vector3(float(hand_rot_arr[0]), float(hand_rot_arr[1]), float(hand_rot_arr[2]))

	_pencil_ear_pivot = _create_aligned_bone_socket("Head", "EarPencilSocket")
	_pencil_hand_pivot = _create_aligned_bone_socket("RightHand", "HandPencilSocket")

	var p_inst: Node3D = packed.instantiate() as Node3D
	if p_inst == null:
		return
	p_inst.name = "MaximoPencilProp"
	p_inst.scale = Vector3.ONE * _pencil_scale
	_pencil_prop = p_inst
	if _pencil_ear_pivot != null:
		_pencil_ear_pivot.add_child(_pencil_prop)
		_set_pencil_in_hand(false)


func _setup_hand_flashlight_prop(cfg: Dictionary) -> void:
	_flashlight_hand_pivot = _create_aligned_bone_socket("RightHand", "HandFlashlightSocket")
	if _flashlight_hand_pivot == null:
		return

	var fl_holder: Node3D = Node3D.new()
	fl_holder.name = "HandFlashlightProp"
	var fl_off: Array = cfg.get("flashlight_hand_offset", [0.0, 0.03, 0.04])
	var fl_rot: Array = cfg.get("flashlight_hand_rot_deg", [0.0, 0.0, 0.0])
	fl_holder.position = Vector3(float(fl_off[0]), float(fl_off[1]), float(fl_off[2]))
	fl_holder.rotation_degrees = Vector3(float(fl_rot[0]), float(fl_rot[1]), float(fl_rot[2]))

	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = Color("#1e293b")
	body_mat.roughness = 0.45
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color("#94a3b8")
	ring_mat.metallic = 0.65
	ring_mat.roughness = 0.35
	_flashlight_lens_mat = StandardMaterial3D.new()
	_flashlight_lens_mat.albedo_color = Color("#fff3b0")
	_flashlight_lens_mat.emission_enabled = is_flashlight_on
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


func _setup_backpack_socket_prop(cfg: Dictionary) -> void:
	_backpack_spine_pivot = _create_aligned_bone_socket("Spine2", "SpineBackpackSocket")
	if _backpack_spine_pivot == null:
		return

	var bp_root: Node3D = Node3D.new()
	bp_root.name = "SpineBackpackProp"
	var off_arr: Array = cfg.get("backpack_spine_offset", [0.0, 0.02, -0.13])
	bp_root.position = Vector3(float(off_arr[0]), float(off_arr[1]), float(off_arr[2]))

	var pack_mat: StandardMaterial3D = StandardMaterial3D.new()
	pack_mat.albedo_color = Color("#2f5fa8")
	pack_mat.roughness = 0.74
	var accent_mat: StandardMaterial3D = StandardMaterial3D.new()
	accent_mat.albedo_color = Color("#467380")
	accent_mat.roughness = 0.72
	var strap_mat: StandardMaterial3D = StandardMaterial3D.new()
	strap_mat.albedo_color = Color("#1e293b")
	strap_mat.roughness = 0.68

	var main_box: MeshInstance3D = MeshInstance3D.new()
	var m_mesh: BoxMesh = BoxMesh.new()
	m_mesh.size = Vector3(0.24, 0.30, 0.13)
	main_box.mesh = m_mesh
	main_box.material_override = pack_mat
	bp_root.add_child(main_box)

	var pocket: MeshInstance3D = MeshInstance3D.new()
	var p_mesh: BoxMesh = BoxMesh.new()
	p_mesh.size = Vector3(0.19, 0.15, 0.05)
	pocket.mesh = p_mesh
	pocket.material_override = accent_mat
	pocket.position = Vector3(0.0, -0.05, -0.075)
	bp_root.add_child(pocket)

	var top_handle: MeshInstance3D = MeshInstance3D.new()
	var h_mesh: BoxMesh = BoxMesh.new()
	h_mesh.size = Vector3(0.09, 0.05, 0.03)
	top_handle.mesh = h_mesh
	top_handle.material_override = strap_mat
	top_handle.position = Vector3(0.0, 0.17, 0.01)
	bp_root.add_child(top_handle)

	for sx: float in [-0.075, 0.075]:
		var strap: MeshInstance3D = MeshInstance3D.new()
		var s_mesh: BoxMesh = BoxMesh.new()
		s_mesh.size = Vector3(0.035, 0.25, 0.025)
		strap.mesh = s_mesh
		strap.material_override = strap_mat
		strap.position = Vector3(sx, 0.0, 0.072)
		bp_root.add_child(strap)

	bp_root.visible = has_backpack
	_backpack_spine_pivot.add_child(bp_root)
	_backpack_prop = bp_root


func _setup_notebook_socket_prop() -> void:
	if character_id != InputRouter.CHAR_MAXIMO:
		return
	_notebook_hand_pivot = _create_aligned_bone_socket("LeftHand", "HandNotebookSocket")
	if _notebook_hand_pivot == null:
		return

	var nb_root: Node3D = Node3D.new()
	nb_root.name = "SketchbookProp"
	nb_root.position = Vector3(-0.02, 0.02, 0.04)
	nb_root.rotation_degrees = Vector3(24.0, 12.0, -10.0)

	var cover_mat: StandardMaterial3D = StandardMaterial3D.new()
	cover_mat.albedo_color = Color("#563723")
	cover_mat.roughness = 0.80
	var page_mat: StandardMaterial3D = StandardMaterial3D.new()
	page_mat.albedo_color = Color("#f6eedc")
	page_mat.roughness = 0.90

	var cover: MeshInstance3D = MeshInstance3D.new()
	var c_mesh: BoxMesh = BoxMesh.new()
	c_mesh.size = Vector3(0.18, 0.015, 0.14)
	cover.mesh = c_mesh
	cover.material_override = cover_mat
	nb_root.add_child(cover)

	var pages: MeshInstance3D = MeshInstance3D.new()
	var pg_mesh: BoxMesh = BoxMesh.new()
	pg_mesh.size = Vector3(0.165, 0.012, 0.128)
	pages.mesh = pg_mesh
	pages.material_override = page_mat
	pages.position = Vector3(0.0, 0.012, 0.0)
	nb_root.add_child(pages)

	nb_root.visible = false
	_notebook_hand_pivot.add_child(nb_root)
	_notebook_prop = nb_root


func _upgrade_carried_chair_visual(cfg: Dictionary) -> void:
	if carried_chair_visual == null:
		return
	var off_arr: Array = cfg.get("chair_carry_offset", [0.0, 0.56, -0.44])
	carried_chair_visual.position = Vector3(float(off_arr[0]), float(off_arr[1]), float(off_arr[2]))

	for old_n: String in ["Seat", "Back"]:
		var old_m: Node3D = carried_chair_visual.get_node_or_null(old_n) as Node3D
		if old_m != null:
			old_m.visible = false

	var holder: Node3D = carried_chair_visual.get_node_or_null("StyledCarriedChair") as Node3D
	if holder != null:
		return
	holder = Node3D.new()
	holder.name = "StyledCarriedChair"
	carried_chair_visual.add_child(holder)

	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color("#96643c")
	wood_mat.roughness = 0.74
	var cushion_mat: StandardMaterial3D = StandardMaterial3D.new()
	cushion_mat.albedo_color = Color("#cdc3b0")
	cushion_mat.roughness = 0.88

	var seat_frame: MeshInstance3D = MeshInstance3D.new()
	var sf_m: BoxMesh = BoxMesh.new()
	sf_m.size = Vector3(0.42, 0.05, 0.42)
	seat_frame.mesh = sf_m
	seat_frame.material_override = wood_mat
	holder.add_child(seat_frame)

	var seat_pad: MeshInstance3D = MeshInstance3D.new()
	var sp_m: BoxMesh = BoxMesh.new()
	sp_m.size = Vector3(0.38, 0.04, 0.38)
	seat_pad.mesh = sp_m
	seat_pad.material_override = cushion_mat
	seat_pad.position = Vector3(0.0, 0.04, 0.0)
	holder.add_child(seat_pad)

	for lx: float in [-0.16, 0.16]:
		for lz: float in [-0.16, 0.16]:
			var leg: MeshInstance3D = MeshInstance3D.new()
			var leg_m: CylinderMesh = CylinderMesh.new()
			leg_m.top_radius = 0.022
			leg_m.bottom_radius = 0.016
			leg_m.height = 0.34
			leg.mesh = leg_m
			leg.material_override = wood_mat
			leg.position = Vector3(lx, -0.18, lz)
			holder.add_child(leg)

	for bx: float in [-0.16, 0.16]:
		var stile: MeshInstance3D = MeshInstance3D.new()
		var st_m: BoxMesh = BoxMesh.new()
		st_m.size = Vector3(0.042, 0.38, 0.042)
		stile.mesh = st_m
		stile.material_override = wood_mat
		stile.position = Vector3(bx, 0.19, 0.18)
		holder.add_child(stile)

	var rail: MeshInstance3D = MeshInstance3D.new()
	var r_m: BoxMesh = BoxMesh.new()
	r_m.size = Vector3(0.36, 0.10, 0.042)
	rail.mesh = r_m
	rail.material_override = wood_mat
	rail.position = Vector3(0.0, 0.33, 0.18)
	holder.add_child(rail)


func _set_pencil_in_hand(in_hand: bool) -> void:
	if _pencil_prop == null or not is_instance_valid(_pencil_prop):
		return
	var target_pivot: Node3D = _pencil_hand_pivot if (in_hand and _pencil_hand_pivot != null) else _pencil_ear_pivot
	if target_pivot == null:
		return
	if _pencil_prop.get_parent() != target_pivot:
		if _pencil_prop.get_parent() != null:
			_pencil_prop.get_parent().remove_child(_pencil_prop)
		target_pivot.add_child(_pencil_prop)
	_pencil_prop.position = _pencil_hand_offset if in_hand else _pencil_ear_offset
	_pencil_prop.rotation_degrees = _pencil_hand_rot_deg if in_hand else _pencil_ear_rot_deg
	if _notebook_prop != null and is_instance_valid(_notebook_prop):
		_notebook_prop.visible = in_hand


func _play_action_anim(action_type: String, duration: float) -> void:
	_action_anim_type = action_type
	_action_anim_duration = maxf(0.15, duration)
	_action_anim_timer = _action_anim_duration
	if _retarget_animator != null and _retarget_animator.is_valid:
		match action_type:
			"trap":
				_retarget_animator.play_oneshot("Fixing_Kneeling", 0.08, 1.45)
			"interact":
				_retarget_animator.play_oneshot("Interact", 0.08, 1.25)
			"taunt":
				_retarget_animator.play_oneshot("Spell_Simple_Shoot", 0.08, 1.25)
			"escape":
				_retarget_animator.play_oneshot("Roll", 0.06, 1.45)
			"fart":
				_retarget_animator.play_oneshot("Hit_Chest", 0.08, 1.35)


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


func _update_procedural_skeleton_anim(delta: float) -> void:
	if _skeleton == null:
		return

	if _retarget_animator != null and _retarget_animator.is_valid:
		var h_speed: float = Vector2(velocity.x, velocity.z).length()
		var b_alpha: float = clampf(12.0 * delta, 0.0, 1.0)
		var fl_pose: bool = is_flashlight_on and not is_carrying_chair and not is_hyperfocused and not is_captured and not is_paralyzed and not is_being_carried
		_flashlight_pose_blend = lerpf(_flashlight_pose_blend, 1.0 if fl_pose else 0.0, b_alpha)
		_carry_blend = lerpf(_carry_blend, 1.0 if is_carrying_chair else 0.0, b_alpha)
		_hyperfocus_blend = lerpf(_hyperfocus_blend, 1.0 if is_hyperfocused else 0.0, b_alpha)

		_anim_crouch_target = lerpf(_anim_crouch_target, 1.0 if is_sneaking else 0.0, clampf(8.0 * delta, 0.0, 1.0))
		if is_being_carried:
			_retarget_animator.play_clip("Jump", 0.15, 1.35)
		elif is_captured:
			_retarget_animator.play_clip("Sitting_Idle", 0.2, 1.0)
		elif is_paralyzed:
			_retarget_animator.play_clip("Crouch_Idle", 0.15, 1.0)
		elif is_hyperfocused:
			_retarget_animator.set_locomotion(0.0, 0.0)
		elif is_busy:
			_retarget_animator.play_clip(_busy_clip, 0.14, 1.0)
		else:
			_retarget_animator.set_locomotion(h_speed if h_speed > 0.15 else 0.0, _anim_crouch_target)

		var overlay_cfg: Dictionary = {
			"flashlight_blend": _flashlight_pose_blend,
			"carry_chair_blend": _carry_blend,
			"hyperfocus_blend": _hyperfocus_blend,
			"sketch_osc": sin(Time.get_ticks_msec() * 0.016),
			"head_yaw_add": sin(Time.get_ticks_msec() * 0.025) * 0.22 if is_paralyzed else 0.0,
			# Con mucho miedo (poco coraje) agita los brazos al correr.
			"panic_arms_blend": clampf((fear_level - 70.0) / 25.0, 0.0, 1.0) if (not is_carrying_chair and not is_hyperfocused and not is_captured and Vector2(velocity.x, velocity.z).length() > 1.0) else 0.0,
			"panic_wave": sin(Time.get_ticks_msec() * 0.02),
		}
		_retarget_animator.apply_overlay(delta, overlay_cfg)
		_aim_hand_flashlight_forward()

		if _flashlight_hand_prop != null and is_instance_valid(_flashlight_hand_prop):
			_flashlight_hand_prop.visible = (not is_carrying_chair and not is_hyperfocused and not is_captured and not is_being_carried)
			if flashlight_rig != null and visual_root != null and _flashlight_hand_prop.visible:
				var h_local: Vector3 = visual_root.to_local(_flashlight_hand_prop.global_position)
				flashlight_rig.position = flashlight_rig.position.lerp(h_local, clampf(20.0 * delta, 0.0, 1.0))

		if _notebook_prop != null and is_instance_valid(_notebook_prop):
			_notebook_prop.visible = is_hyperfocused

		if carried_chair_visual != null and is_carrying_chair:
			carried_chair_visual.position.y = lerpf(carried_chair_visual.position.y, 0.56 - _crouch_blend * 0.18, b_alpha)
		return

	if _action_anim_timer > 0.0:
		_action_anim_timer = maxf(0.0, _action_anim_timer - delta)
		if _action_anim_timer <= 0.0:
			_action_anim_type = ""

	var action_pulse: float = 0.0
	if _action_anim_timer > 0.0 and _action_anim_duration > 0.0:
		var t_norm: float = 1.0 - (_action_anim_timer / _action_anim_duration)
		action_pulse = sin(t_norm * PI)

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var walk_weight: float = clampf(horiz_speed / maxf(0.5, _walk_speed), 0.0, 1.0)
	if is_captured or is_hidden or is_paralyzed or is_hyperfocused:
		walk_weight = 0.0

	if walk_weight > 0.05:
		_anim_phase += delta * (4.2 + horiz_speed * 2.2)
	else:
		_anim_phase += delta * 2.4

	var blend_alpha: float = clampf(12.0 * delta, 0.0, 1.0)
	var show_fl_pose: bool = is_flashlight_on and not is_carrying_chair and not is_hyperfocused and not is_captured and not is_paralyzed
	_flashlight_pose_blend = lerpf(_flashlight_pose_blend, 1.0 if show_fl_pose else 0.0, blend_alpha)
	_carry_blend = lerpf(_carry_blend, 1.0 if is_carrying_chair else 0.0, blend_alpha)
	_hyperfocus_blend = lerpf(_hyperfocus_blend, 1.0 if is_hyperfocused else 0.0, blend_alpha)

	var swing: float = sin(_anim_phase) * 0.56 * walk_weight
	var step_lift: float = absf(cos(_anim_phase)) * 0.016 * walk_weight
	var breath: float = sin(_anim_phase) * 0.025 * (1.0 - walk_weight)
	var interact_reach: float = action_pulse if _action_anim_type == "interact" else 0.0
	var taunt_wave: float = action_pulse if _action_anim_type == "taunt" else 0.0
	var fart_squat: float = action_pulse if _action_anim_type == "fart" else 0.0

	var crouch_amt: float = _crouch_blend
	if is_captured:
		crouch_amt = 0.72
	elif is_paralyzed:
		crouch_amt = maxf(crouch_amt, 0.28)
	elif fart_squat > 0.01:
		crouch_amt = maxf(crouch_amt, fart_squat * 0.45)

	if _bone_indices.has("Hips"):
		var crouch_drop: float = crouch_amt * 0.135 + interact_reach * 0.04
		var hip_offset: Vector3 = _anim_up_axis * (step_lift - crouch_drop)
		_skeleton.set_bone_pose_position(int(_bone_indices["Hips"]), _hips_rest_pos + hip_offset)

	var hip_sway: float = sin(_anim_phase) * 0.045 * walk_weight
	var hips_q: Quaternion = _pose_bone_chain("Hips", Quaternion.IDENTITY, Quaternion(_anim_front_axis, hip_sway))

	var spine_lean: float = crouch_amt * 0.34 + walk_weight * 0.07 + breath + interact_reach * 0.28 - taunt_wave * 0.18 + _hyperfocus_blend * 0.16
	var spine_twist: float = -sin(_anim_phase) * 0.08 * walk_weight + taunt_wave * 0.16
	var spine_q: Quaternion = _pose_bone_chain("Spine", hips_q, Quaternion(_anim_up_axis, spine_twist * 0.4) * Quaternion(_anim_left_axis, spine_lean * 0.40))
	var spine1_q: Quaternion = _pose_bone_chain("Spine1", spine_q, Quaternion(_anim_up_axis, spine_twist * 0.4) * Quaternion(_anim_left_axis, spine_lean * 0.35))
	var spine2_q: Quaternion = _pose_bone_chain("Spine2", spine1_q, Quaternion(_anim_up_axis, spine_twist * 0.2) * Quaternion(_anim_left_axis, spine_lean * 0.25))

	var head_pitch: float = -spine_lean * 0.72 + _hyperfocus_blend * 0.32 + (0.45 if is_captured else 0.0) - taunt_wave * 0.22
	var head_yaw: float = sin(_anim_phase * 2.5) * 0.12 if is_paralyzed else 0.0
	var neck_q: Quaternion = _pose_bone_chain("Neck", spine2_q, Quaternion(_anim_left_axis, head_pitch * 0.35))
	_pose_bone_chain("Head", neck_q, Quaternion(_anim_up_axis, head_yaw) * Quaternion(_anim_left_axis, head_pitch * 0.65))

	# Legs (hips -> thigh -> knee -> ankle)
	var leg_axis: Vector3 = hips_q * _anim_left_axis
	var l_leg_pitch: float = -swing - crouch_amt * 0.65
	var r_leg_pitch: float = swing - crouch_amt * 0.65
	var l_knee: float = maxf(0.0, swing * 0.78) + crouch_amt * 1.12
	var r_knee: float = maxf(0.0, -swing * 0.78) + crouch_amt * 1.12

	var l_up_q: Quaternion = _pose_bone_chain("LeftUpLeg", hips_q, Quaternion(leg_axis, l_leg_pitch))
	var l_leg_q: Quaternion = _pose_bone_chain("LeftLeg", l_up_q, Quaternion(leg_axis, l_knee))
	_pose_bone_chain("LeftFoot", l_leg_q, Quaternion(leg_axis, -(l_leg_pitch + l_knee) * 0.85))

	var r_up_q: Quaternion = _pose_bone_chain("RightUpLeg", hips_q, Quaternion(leg_axis, r_leg_pitch))
	var r_leg_q: Quaternion = _pose_bone_chain("RightLeg", r_up_q, Quaternion(leg_axis, r_knee))
	_pose_bone_chain("RightFoot", r_leg_q, Quaternion(leg_axis, -(r_leg_pitch + r_knee) * 0.85))

	# Arms (Spine2 -> Arm -> ForeArm)
	var arm_down_rad: float = deg_to_rad(_model_arm_down_deg)
	var arm_pitch_axis: Vector3 = spine2_q * _anim_left_axis
	var arm_inward_axis: Vector3 = spine2_q * _anim_up_axis

	var l_arm_pitch: float = swing * 0.55
	var l_elbow: float = -0.26 - walk_weight * 0.22
	var l_yaw: float = 0.0

	var r_arm_pitch: float = -swing * 0.55
	var r_elbow: float = -0.26 - walk_weight * 0.22
	var r_yaw: float = 0.0

	# Flashlight forward hold
	r_arm_pitch = lerpf(r_arm_pitch, -0.44 + swing * 0.14, _flashlight_pose_blend)
	r_elbow = lerpf(r_elbow, -0.68, _flashlight_pose_blend)

	# Carrying chair with both arms forward
	if _carry_blend > 0.01:
		l_arm_pitch = lerpf(l_arm_pitch, -0.82, _carry_blend)
		r_arm_pitch = lerpf(r_arm_pitch, -0.82, _carry_blend)
		l_elbow = lerpf(l_elbow, -0.58, _carry_blend)
		r_elbow = lerpf(r_elbow, -0.58, _carry_blend)
		l_yaw = lerpf(l_yaw, -0.22, _carry_blend)
		r_yaw = lerpf(r_yaw, 0.22, _carry_blend)

	# Hyperfocus sketching with notebook (LeftHand) + pencil (RightHand)
	if _hyperfocus_blend > 0.01:
		var sketch_osc: float = sin(Time.get_ticks_msec() * 0.016)
		l_arm_pitch = lerpf(l_arm_pitch, -0.52, _hyperfocus_blend)
		l_elbow = lerpf(l_elbow, -0.95, _hyperfocus_blend)
		l_yaw = lerpf(l_yaw, -0.35, _hyperfocus_blend)
		r_arm_pitch = lerpf(r_arm_pitch, -0.62, _hyperfocus_blend)
		r_elbow = lerpf(r_elbow, -0.85 + sketch_osc * 0.14, _hyperfocus_blend)
		r_yaw = lerpf(r_yaw, 0.35 + sketch_osc * 0.18, _hyperfocus_blend)

	# Momentary action overlays
	if interact_reach > 0.01 and not is_carrying_chair:
		l_arm_pitch -= interact_reach * 0.55
		l_elbow -= interact_reach * 0.45
	if taunt_wave > 0.01:
		l_arm_pitch = lerpf(l_arm_pitch, -1.25, taunt_wave)
		l_elbow = lerpf(l_elbow, -1.35, taunt_wave)
		l_yaw -= taunt_wave * 0.45
	if is_paralyzed:
		var shiver: float = sin(Time.get_ticks_msec() * 0.045) * 0.10
		l_arm_pitch = -0.95 + shiver
		r_arm_pitch = -0.95 - shiver
		l_elbow = -1.25
		r_elbow = -1.25
	elif is_captured:
		l_arm_pitch = 0.12
		r_arm_pitch = 0.12
		l_elbow = -0.15
		r_elbow = -0.15

	var l_down_axis_cur: Vector3 = spine2_q * _l_arm_down_axis
	var r_down_axis_cur: Vector3 = spine2_q * _r_arm_down_axis
	var l_arm_world_q: Quaternion = Quaternion(arm_inward_axis, l_yaw) * Quaternion(arm_pitch_axis, l_arm_pitch) * Quaternion(l_down_axis_cur, arm_down_rad)
	var r_arm_world_q: Quaternion = Quaternion(arm_inward_axis, r_yaw) * Quaternion(arm_pitch_axis, r_arm_pitch) * Quaternion(r_down_axis_cur, arm_down_rad)

	var l_arm_q: Quaternion = _pose_bone_chain("LeftArm", spine2_q, l_arm_world_q)
	_pose_bone_chain("LeftForeArm", l_arm_q, Quaternion(spine2_q * _anim_left_axis, l_elbow))

	var r_arm_q: Quaternion = _pose_bone_chain("RightArm", spine2_q, r_arm_world_q)
	_pose_bone_chain("RightForeArm", r_arm_q, Quaternion(spine2_q * _anim_left_axis, r_elbow))

	if _flashlight_hand_prop != null and is_instance_valid(_flashlight_hand_prop):
		_flashlight_hand_prop.visible = (not is_carrying_chair and not is_hyperfocused and not is_captured)
		if flashlight_rig != null and visual_root != null and _flashlight_hand_prop.visible:
			var hand_local: Vector3 = visual_root.to_local(_flashlight_hand_prop.global_position)
			flashlight_rig.position = flashlight_rig.position.lerp(hand_local, clampf(20.0 * delta, 0.0, 1.0))

	if _notebook_prop != null and is_instance_valid(_notebook_prop):
		_notebook_prop.visible = is_hyperfocused

	if carried_chair_visual != null and is_carrying_chair:
		carried_chair_visual.position.y = lerpf(carried_chair_visual.position.y, 0.56 - crouch_amt * 0.18 + step_lift * 1.2, blend_alpha)


func _project_input_to_camera_xz(move_input: Vector2) -> Vector3:
	if move_input.length_squared() < 0.0001:
		return Vector3.ZERO

	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(move_input.x, 0.0, move_input.y).normalized() * move_input.length()

	var cam_basis: Basis = cam.global_transform.basis
	var cam_forward: Vector3 = Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
	var cam_right: Vector3 = Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var move_dir: Vector3 = cam_right * move_input.x + cam_forward * (-move_input.y)
	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()
	return move_dir


func _on_control_state_changed(_arg: String) -> void:
	_refresh_control_indicator()


func _refresh_control_indicator() -> void:
	is_controlled = (not is_captured and not is_being_carried) and (InputRouter.is_character_controlled(character_id) if InputRouter.is_ready else (character_id == InputRouter.CHAR_MAXIMO))
	if selection_ring != null:
		selection_ring.visible = is_controlled or is_captured or is_being_carried
	if _ring_mat != null:
		var ring_col: Color = Color("#f59e0b") if (is_captured or is_being_carried) else _accent_color
		_ring_mat.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.85)
		_ring_mat.emission = ring_col


func _trigger_ability_1() -> void:
	if is_captured or is_hidden or _ability1_cd > 0.0 or is_hyperfocused:
		return

	if character_id == InputRouter.CHAR_MAXIMO:
		var sketch_range: float = float(_abilities_cfg.get("maximo_sketch_range", 7.2))
		var target_thief: ThiefNovato = _find_nearest_sketchable_thief(sketch_range)
		if target_thief != null:
			_start_hyperfocus("sketch", _base_sketch_duration, target_thief)
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_SKETCH_START", global_position + Vector3(0.0, 1.7, 0.0), Color("#60a5fa"))
			return
		_start_hyperfocus("notebook", _base_notebook_duration, null)
		return

	if character_id == InputRouter.CHAR_CONSTANTINO:
		var taunt_range: float = float(_abilities_cfg.get("constantino_taunt_range", 6.8))
		var taunt_thief: ThiefNovato = _find_nearest_tauntable_thief(taunt_range)
		if taunt_thief != null:
			var dmg: float = float(_abilities_cfg.get("constantino_taunt_moral_damage", 25.0))
			var enrage_mult: float = float(_abilities_cfg.get("constantino_taunt_enrage_speed_mult", 1.2))
			var enrage_sec: float = float(_abilities_cfg.get("constantino_taunt_enrage_seconds", 4.0))
			if taunt_thief.apply_taunt_hit(dmg, enrage_mult, enrage_sec, self):
				_ability1_cd = float(_abilities_cfg.get("constantino_chamuyo_cooldown", 6.0)) * _cooldown_mult
				_set_sneaking_state(false)
				_play_action_anim("taunt", 0.65)
				if GameState != null:
					GameState.add_exp("burla_de_remate")
				if EventBus != null:
					EventBus.onomatopoeia_requested.emit("ONOM_TAUNT", global_position + Vector3(0.0, 1.5, 0.0), Color("#facc15"))
					EventBus.ability_state_changed.emit(character_id)
				return

		_ability1_cd = float(_abilities_cfg.get("constantino_chamuyo_cooldown", 6.0)) * _cooldown_mult
		_play_action_anim("taunt", 0.65)
		if EventBus != null:
			EventBus.decoy_noise_emitted.emit(global_position, _base_chamuyo_radius)
			EventBus.onomatopoeia_requested.emit("ONOM_CHAMUYO", global_position + Vector3(0.0, 1.5, 0.0), Color("#f97316"))
			EventBus.ability_state_changed.emit(character_id)


func _trigger_ability_2() -> void:
	if is_captured or _ability2_cd > 0.0:
		return

	if character_id == InputRouter.CHAR_MAXIMO:
		if is_hidden:
			return
		_cancel_hyperfocus()
		_play_action_anim("fart", 0.48)
		_ability2_cd = float(_abilities_cfg.get("maximo_nervous_fart_cooldown", 14.0))
		_spawn_gas_cloud(
			float(_abilities_cfg.get("maximo_nervous_fart_radius", 2.6)),
			float(_abilities_cfg.get("maximo_nervous_fart_duration", 3.0)),
			float(_abilities_cfg.get("maximo_nervous_fart_moral_damage", 20.0)),
			float(_abilities_cfg.get("maximo_nervous_fart_stun_seconds", 2.0))
		)
		if GameState != null:
			GameState.add_exp("comedic_skill")
		if EventBus != null:
			EventBus.onomatopoeia_requested.emit("ONOM_FART_NERVOUS", global_position + Vector3(0.0, 1.5, 0.0), Color("#4ade80"))
			EventBus.ability_state_changed.emit(character_id)
		return

	if character_id == InputRouter.CHAR_CONSTANTINO:
		if fart_charges <= 0:
			return
		fart_charges -= 1
		_play_action_anim("fart", 0.48)
		_ability2_cd = float(_abilities_cfg.get("constantino_fart_cooldown", 10.0))
		if is_hidden:
			var sound_r: float = float(_abilities_cfg.get("constantino_fart_sound_radius", 5.5))
			var sound_dmg: float = float(_abilities_cfg.get("constantino_fart_sound_moral_damage", 15.0))
			var sound_stun: float = float(_abilities_cfg.get("constantino_fart_sound_stun_seconds", 3.0))
			for node: Node in get_tree().get_nodes_in_group("enemies"):
				if node is ThiefNovato:
					var thief: ThiefNovato = node as ThiefNovato
					if Vector2(thief.global_position.x - global_position.x, thief.global_position.z - global_position.z).length() <= sound_r:
						thief.apply_sound_confusion(sound_dmg, sound_stun)
			if GameState != null:
				GameState.add_exp("comedic_skill")
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_FART_SOUND", global_position + Vector3(0.0, 1.5, 0.0), Color("#4ade80"))
				EventBus.ability_state_changed.emit(character_id)
		else:
			_spawn_gas_cloud(
				float(_abilities_cfg.get("constantino_fart_cloud_radius", 2.5)),
				float(_abilities_cfg.get("constantino_fart_cloud_duration", 5.0)),
				float(_abilities_cfg.get("constantino_fart_moral_damage", 25.0)),
				float(_abilities_cfg.get("constantino_fart_stun_seconds", 1.8))
			)
			if GameState != null:
				GameState.add_exp("comedic_skill")
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_FART_CLOUD", global_position + Vector3(0.0, 1.5, 0.0), Color("#4ade80"))
				EventBus.ability_state_changed.emit(character_id)


func _start_hyperfocus(channel_type: String, duration: float, target: ThiefNovato) -> void:
	is_hyperfocused = true
	_channel_type = channel_type
	_channel_timer = maxf(0.2, duration)
	_channel_target = target
	_set_trap_preview_visible(false)
	if hyperfocus_visual != null:
		hyperfocus_visual.visible = true
	_set_pencil_in_hand(true)
	if EventBus != null:
		EventBus.ability_state_changed.emit(character_id)


func _cancel_hyperfocus() -> void:
	if not is_hyperfocused:
		return
	is_hyperfocused = false
	_channel_type = ""
	_channel_timer = 0.0
	_channel_target = null
	if hyperfocus_visual != null:
		hyperfocus_visual.visible = false
	_set_pencil_in_hand(false)
	if EventBus != null:
		EventBus.ability_state_changed.emit(character_id)


func _process_hyperfocus(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
	velocity.z = move_toward(velocity.z, 0.0, _friction * delta)
	move_and_slide()

	if InputRouter.get_move_vector(character_id).length_squared() > 0.15:
		_cancel_hyperfocus()
		return

	_channel_timer -= delta
	if _channel_timer > 0.0:
		return

	var done_type: String = _channel_type
	var target: ThiefNovato = _channel_target
	_cancel_hyperfocus()

	var reveal_sec: float = float(_abilities_cfg.get("maximo_route_reveal_seconds", 9.0))
	if done_type == "sketch" and is_instance_valid(target) and not target.is_fleeing():
		var mult: float = float(_abilities_cfg.get("maximo_sketch_damage_bonus_mult", 1.25))
		if target.apply_sketch_mark(mult):
			if GameState != null:
				GameState.add_exp("retrato_del_chorro")
			if EventBus != null:
				EventBus.route_reveal_requested.emit(reveal_sec)
				EventBus.onomatopoeia_requested.emit("ONOM_SKETCH_DONE", target.global_position + Vector3(0.0, 1.8, 0.0), Color("#38bdf8"))
		_ability1_cd = float(_abilities_cfg.get("maximo_notebook_cooldown", 8.0)) * _cooldown_mult
	else:
		_ability1_cd = float(_abilities_cfg.get("maximo_notebook_cooldown", 8.0)) * _cooldown_mult
		if EventBus != null:
			EventBus.route_reveal_requested.emit(reveal_sec)
			EventBus.onomatopoeia_requested.emit("ONOM_NOTEBOOK_SCAN", global_position + Vector3(0.0, 1.6, 0.0), Color("#38bdf8"))


func _spawn_gas_cloud(p_radius: float, p_duration: float, p_dmg: float, p_stun: float) -> void:
	var cloud_node: Node3D = GAS_CLOUD_SCRIPT.new()
	cloud_node.call("setup", p_radius, p_duration, p_dmg, p_stun)
	var parent_root: Node = get_parent().get_parent() if get_parent() != null else get_tree().current_scene
	if parent_root != null:
		parent_root.add_child(cloud_node)
		cloud_node.global_position = Vector3(global_position.x, 0.0, global_position.z)


func _find_nearest_sketchable_thief(max_range: float) -> ThiefNovato:
	var best: ThiefNovato = null
	var best_dist: float = INF
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is ThiefNovato):
			continue
		var thief: ThiefNovato = node as ThiefNovato
		if thief.is_fleeing() or thief.is_sketched:
			continue
		var dist: float = Vector2(thief.global_position.x - global_position.x, thief.global_position.z - global_position.z).length()
		if dist <= max_range and dist < best_dist:
			best_dist = dist
			best = thief
	return best


func _find_nearest_tauntable_thief(max_range: float) -> ThiefNovato:
	var best: ThiefNovato = null
	var best_dist: float = INF
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is ThiefNovato):
			continue
		var thief: ThiefNovato = node as ThiefNovato
		if not thief.can_be_taunted():
			continue
		var dist: float = Vector2(thief.global_position.x - global_position.x, thief.global_position.z - global_position.z).length()
		if dist <= max_range and dist < best_dist:
			best_dist = dist
			best = thief
	return best


func _on_tiimo_barked(_world_pos: Vector3, _radius: float) -> void:
	if character_id == InputRouter.CHAR_MAXIMO and is_hyperfocused and _is_enemy_nearby(_partner_danger_radius):
		_cancel_hyperfocus()


func restore_battery(amount: float) -> void:
	if amount <= 0.0:
		return
	battery_level = minf(_max_battery, battery_level + amount)
	if flashlight_spot != null:
		flashlight_spot.light_energy = _base_flashlight_energy
	if _beam_mat != null:
		_beam_mat.set_shader_parameter("intensity_mult", 1.0)
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_BATTERY_REFILL", global_position + Vector3(0.0, 1.5, 0.0), Color("#38bdf8"))
		EventBus.survival_state_changed.emit(character_id, battery_level, fear_level)


func relieve_fear(amount: float) -> void:
	if amount <= 0.0:
		return
	fear_level = maxf(0.0, fear_level - amount)
	if EventBus != null:
		EventBus.survival_state_changed.emit(character_id, battery_level, fear_level)


func get_pocket_count(trap_id: String) -> int:
	var total: int = 0
	for item: String in pocket_items:
		if item == trap_id:
			total += 1
	return total


func get_free_pocket_slots() -> int:
	return maxi(0, max_pocket_slots - pocket_items.size())


func add_pocket_item(trap_id: String, amount: int) -> int:
	if amount <= 0:
		return 0
	var free_slots: int = get_free_pocket_slots()
	if free_slots <= 0:
		if EventBus != null:
			EventBus.onomatopoeia_requested.emit("ONOM_POCKETS_FULL", global_position + Vector3(0.0, 1.5, 0.0), Color("#f59e0b"))
		return 0
	var to_add: int = mini(amount, free_slots)
	for _i: int in range(to_add):
		pocket_items.append(trap_id)
	if get_pocket_count(selected_trap_id) <= 0:
		selected_trap_id = trap_id
		if EventBus != null:
			EventBus.trap_selected_changed.emit(character_id, selected_trap_id)
	if EventBus != null:
		EventBus.inventory_changed.emit(character_id)
	return to_add


func consume_pocket_item(trap_id: String) -> bool:
	var idx: int = pocket_items.find(trap_id)
	if idx < 0:
		return false
	pocket_items.remove_at(idx)
	if get_pocket_count(selected_trap_id) <= 0:
		for candidate: String in GameState.TRAP_ORDER:
			if get_pocket_count(candidate) > 0:
				selected_trap_id = candidate
				if EventBus != null:
					EventBus.trap_selected_changed.emit(character_id, selected_trap_id)
				break
	if EventBus != null:
		EventBus.inventory_changed.emit(character_id)
	return true


func equip_backpack() -> bool:
	if has_backpack:
		return false
	has_backpack = true
	max_pocket_slots = _backpack_slots
	if backpack_visual != null and _skeleton == null:
		backpack_visual.visible = true
	if _backpack_prop != null:
		_backpack_prop.visible = true
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_GOT_BACKPACK", global_position + Vector3(0.0, 1.6, 0.0), Color("#38bdf8"))
		EventBus.inventory_changed.emit(character_id)
	return true


func _load_survival_config(char_cfg: Dictionary) -> void:
	_max_battery = float(_survival_cfg.get("flashlight_max_battery", 100.0))
	_battery_drain_rate = float(_survival_cfg.get("flashlight_drain_per_second", 1.6))
	_battery_low_threshold = float(_survival_cfg.get("flashlight_low_threshold", 20.0))
	_fear_max = float(_survival_cfg.get("fear_max", 100.0))
	_fear_gain_rate = float(_survival_cfg.get("fear_gain_dark_maximo", 7.5)) if character_id == InputRouter.CHAR_MAXIMO else float(_survival_cfg.get("fear_gain_dark_constantino", 3.2))
	_base_fear_gain_rate = _fear_gain_rate
	_fear_decay_lit = float(_survival_cfg.get("fear_decay_lit", 16.0))
	_fear_decay_sibling = float(_survival_cfg.get("fear_decay_sibling_near", 9.0))
	_fear_sibling_radius = float(_survival_cfg.get("fear_sibling_radius", 3.2))
	_fear_sibling_dark_mult = float(_survival_cfg.get("fear_sibling_dark_multiplier", 0.65))
	_co_hide_fear_cap = float(_survival_cfg.get("co_hide_fear_cap", 40.0))
	_co_hide_fear_calm_rate = float(_survival_cfg.get("co_hide_fear_calm_rate", 4.0))
	_base_pocket_slots = int(_survival_cfg.get("base_pocket_slots", 2))
	_backpack_slots = int(_survival_cfg.get("backpack_slots", 5))

	_dark_adaptation_seconds = maxf(0.5, float(_lighting_cfg.get("dark_adaptation_seconds", 6.5)))
	_dark_adaptation_reset_rate = float(_lighting_cfg.get("dark_adaptation_reset_rate", 4.5))
	_dark_fill_max_energy = float(_lighting_cfg.get("dark_vision_fill_max_energy", 0.95))
	if dark_vision_fill != null:
		dark_vision_fill.omni_range = float(_lighting_cfg.get("dark_vision_fill_range", 3.2))
		dark_vision_fill.omni_attenuation = float(_lighting_cfg.get("dark_vision_fill_attenuation", 2.2))
		dark_vision_fill.shadow_enabled = true

	_starting_pockets.clear()
	var raw_pockets: Array = char_cfg.get("starting_pockets", [])
	for item: Variant in raw_pockets:
		_starting_pockets.append(str(item))
	_reset_survival_and_inventory()


func _reset_survival_and_inventory() -> void:
	battery_level = _max_battery
	dark_adaptation = 0.0
	fear_level = 0.0
	has_backpack = false
	max_pocket_slots = _base_pocket_slots
	pocket_items.clear()
	for item: String in _starting_pockets:
		if pocket_items.size() < max_pocket_slots:
			pocket_items.append(item)
	if backpack_visual != null:
		backpack_visual.visible = false
	if _backpack_prop != null:
		_backpack_prop.visible = false
	if dark_vision_fill != null:
		dark_vision_fill.light_energy = 0.0
	if flashlight_spot != null:
		flashlight_spot.light_energy = _base_flashlight_energy
	if _beam_mat != null:
		_beam_mat.set_shader_parameter("intensity_mult", 1.0)


func _process_survival(delta: float) -> void:
	if GameState != null and GameState.phase == GameState.PHASE_CLEANUP:
		fear_level = maxf(0.0, fear_level - _fear_decay_lit * 2.0 * delta)
		dark_adaptation = maxf(0.0, dark_adaptation - _dark_adaptation_reset_rate * delta)
		if dark_vision_fill != null:
			dark_vision_fill.light_energy = 0.0
		_hud_sync_timer += delta
		if _hud_sync_timer >= 0.25:
			_hud_sync_timer = 0.0
			if EventBus != null:
				EventBus.survival_state_changed.emit(character_id, battery_level, fear_level)
		return

	if is_flashlight_on and not is_captured:
		var drain: float = _battery_drain_rate * delta
		battery_level = maxf(0.0, battery_level - drain)
		if GameState != null and GameState.tutorial_active:
			battery_level = maxf(25.0, battery_level)
		if flashlight_spot != null:
			if battery_level <= 0.0:
				flashlight_spot.light_energy = _base_flashlight_energy
				if _beam_mat != null:
					_beam_mat.set_shader_parameter("intensity_mult", 1.0)
			elif battery_level <= _battery_low_threshold:
				var flicker: float = 0.68 + 0.32 * sin(Time.get_ticks_msec() * 0.032)
				flashlight_spot.light_energy = _base_flashlight_energy * flicker
				if _beam_mat != null:
					_beam_mat.set_shader_parameter("intensity_mult", flicker)
			else:
				flashlight_spot.light_energy = _base_flashlight_energy
				if _beam_mat != null:
					_beam_mat.set_shader_parameter("intensity_mult", 1.0)
		if battery_level <= 0.0:
			_set_flashlight_enabled(false)
			if is_controlled and EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_NO_BATTERY", global_position + Vector3(0.0, 1.5, 0.0), Color("#ef4444"))

	if is_flashlight_on:
		dark_adaptation = maxf(0.0, dark_adaptation - _dark_adaptation_reset_rate * delta)
	else:
		dark_adaptation = minf(1.0, dark_adaptation + (1.0 / _dark_adaptation_seconds) * delta)

	if dark_vision_fill != null:
		if is_controlled and not is_captured:
			dark_vision_fill.light_energy = _dark_fill_max_energy * smoothstep(0.18, 1.0, dark_adaptation)
		else:
			dark_vision_fill.light_energy = 0.0

	if is_flashlight_on:
		fear_level = maxf(0.0, fear_level - _fear_decay_lit * delta)
	elif not is_captured:
		var sibling: BaseCharacter = _find_other_twin()
		var sibling_alive: bool = sibling != null and not sibling.is_captured
		var dist: float = Vector2(sibling.global_position.x - global_position.x, sibling.global_position.z - global_position.z).length() if sibling_alive else INF
		var co_hiding: bool = is_hidden and sibling_alive and sibling.is_hidden and _active_hide_spot != null and _active_hide_spot == sibling.get_active_hide_spot()

		if sibling_alive and sibling.is_flashlight_on and dist <= _fear_sibling_radius:
			fear_level = maxf(0.0, fear_level - _fear_decay_sibling * delta)
		elif co_hiding:
			if fear_level > _co_hide_fear_cap:
				fear_level = maxf(_co_hide_fear_cap, fear_level - _co_hide_fear_calm_rate * delta)
			else:
				fear_level = minf(_co_hide_fear_cap, fear_level + _fear_gain_rate * _fear_sibling_dark_mult * delta)
		else:
			var dark_mult: float = _fear_sibling_dark_mult if (sibling_alive and dist <= _fear_sibling_radius) else 1.0
			fear_level = minf(_fear_max, fear_level + _fear_gain_rate * dark_mult * delta)

	if _is_prompt_owner() and EventBus != null:
		EventBus.dark_adaptation_changed.emit(dark_adaptation)

	_hud_sync_timer += delta
	if _hud_sync_timer >= 0.25:
		_hud_sync_timer = 0.0
		if EventBus != null:
			EventBus.survival_state_changed.emit(character_id, battery_level, fear_level)


func _find_other_twin() -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter and node != self:
			return node as BaseCharacter
	return null


func _on_progression_changed(_char_id: String) -> void:
	_apply_progression_bonuses()


func _on_phase_changed(_phase: String) -> void:
	_refresh_control_indicator()


func _apply_progression_bonuses() -> void:
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	if prog == null or not prog.has_method("get_attribute_bonus"):
		return
	if character_id == InputRouter.CHAR_MAXIMO:
		var courage_bonus: float = clampf(float(prog.call("get_attribute_bonus", character_id, "coraje")), 0.0, 0.75)
		_fear_gain_rate = _base_fear_gain_rate * (1.0 - courage_bonus)
		var pulso_bonus: float = clampf(float(prog.call("get_attribute_bonus", character_id, "pulso_firme")), 0.0, 0.65)
		_base_sketch_duration = float(_abilities_cfg.get("maximo_sketch_duration", 2.2)) * (1.0 - pulso_bonus)
		_base_notebook_duration = float(_abilities_cfg.get("maximo_notebook_duration", 1.1)) * (1.0 - pulso_bonus)
		_cooldown_mult = 1.0
	elif character_id == InputRouter.CHAR_CONSTANTINO:
		var agil_bonus: float = float(prog.call("get_attribute_bonus", character_id, "agilidad"))
		_walk_speed = _base_walk_speed * (1.0 + agil_bonus)
		var labia_bonus: float = float(prog.call("get_attribute_bonus", character_id, "labia"))
		_base_chamuyo_radius = float(_abilities_cfg.get("constantino_chamuyo_radius", 10.5)) * (1.0 + labia_bonus)
		var aim_bonus: float = clampf(float(prog.call("get_attribute_bonus", character_id, "punteria")), 0.0, 0.6)
		_cooldown_mult = 1.0 - aim_bonus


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
