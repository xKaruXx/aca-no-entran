class_name BaseCharacter
extends CharacterBody3D
const HOME_ART := preload("res://scripts/world/home_furniture.gd")
## Controlador de gemelos: movimiento directo, compañero IA en 1P, escondites, silla física, trampas y rescate.

# Luz de lectura del caballito. Esta capa se asigna una sola vez para
# no cambiar las listas de geometría del render durante una interacción.
const DUO_LAYER := 19
const HandFlashlight := preload("res://scripts/characters/hand_flashlight.gd")
const GAS_CLOUD_SCRIPT := preload("res://scripts/world/gas_cloud.gd")
const FLASHLIGHT_BEAM_SHADER: Shader = preload("res://shaders/flashlight_beam.gdshader")

static var _shared_projector_tex: ImageTexture = null

@export var character_id: String = ""

var is_sneaking: bool = false
## El interruptor se conserva cuando hacen falta las dos manos.
var _flashlight_requested: bool = true
var is_flashlight_on: bool = true
var is_controlled: bool = false
var is_captured: bool = false
var is_being_carried: bool = false
var is_in_escape_qte: bool = false
var is_hidden: bool = false
var is_carrying_chair: bool = false
var _chair_source: InteractiveChair
## Haciendo una acción que lleva tiempo (colocar trampa, barricar...): no se puede mover.
var is_busy: bool = false
var coop_prompt := ""
var contextual_cycle := false
var is_hyperfocused: bool = false
var is_paralyzed: bool = false
var fart_charges: int = 3
var battery_level: float = 100.0
var dark_adaptation: float = 0.0
var together := false
var fear_level: float = 0.0
var jump := preload("res://scripts/characters/twin_jump.gd").new()
var spare_parts := 0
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
@onready var _ring_floor_y: float = selection_ring.position.y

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
var _ring_mat: ShaderMaterial = null
var _preview_mat: ShaderMaterial = null
var _active_hide_spot: Node = null
var hide_motion: Variant
var _fall_recovery_y: float = -2.0
var _safe_recovery_pos: Vector3 = Vector3(-2.4, 0.0, 0.6)
var _abilities_cfg: Dictionary = {}
var _survival_cfg: Dictionary = {}
var _lighting_cfg: Dictionary = {}
var _ability1_cd: float = 0.0
var _can_finish_lure := false
var _ability2_cd: float = 0.0
var _channel_timer: float = 0.0
var _channel_type: String = ""
var _channel_target: ThiefNovato = null
var _manual: InteractableBase
var _base_flashlight_energy: float = 5.5
var _max_battery: float = 100.0
var _battery_drain_rate: float = 1.6
var _prep_drain_rate := 0.
var _efficient_light := false
var _focus_warned := false
var _branch_a := 0
var _branch_b := 0
var _battery_low_threshold: float = 20.0
var _low_cycle := 0.
var _dark_adaptation_seconds: float = 6.5
var _dark_adaptation_reset_rate: float = 4.5
var _dark_fill_max_energy: float = 0.52
var _fear_max: float = 100.0
var _fear_gain_rate: float = 7.5
var _fear_decay_lit: float = 16.0
var _fear_decay_sibling: float = 9.0
var _fear_sibling_radius: float = 3.2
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
var _last_chamuyo_origin := Vector3.ZERO
var _base_chamuyo_radius: float = 10.5
var _cooldown_mult: float = 1.0
var _hud_sync_timer: float = 0.0
var _beam_mat: ShaderMaterial = null
var _model_root: Node3D = null
var _face := preload("res://scripts/characters/facial_performance.gd").new()
var _attention := preload("res://scripts/characters/stage_attention.gd").new()
var _look_in := 0.
var _noticed := Vector3.INF
var _taunt_time := 0.
var _smile_time := 0.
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
var _busy_item: InteractableBase
var _putting_down := false
var _place_chair := Transform3D.IDENTITY
var _load_phase := 0.
var _load_lean := Vector2.ZERO
var _load_step := 0.
const LOAD_SPEED := .54

var _laying: Node3D
const TrapContacts := preload("res://scripts/characters/trap_contacts.gd")
var _assembly: TrapContacts
const Watch := preload("res://scripts/characters/twin_watch.gd")
var _watch: Watch
var _lit_work := 0.
var _rescue_target: BaseCharacter
var _cell_pouch: Node3D
var _cell_dog: TiimoDog
const CaptureSeat := preload("res://scripts/characters/capture_seat.gd")
const ObjectContacts := preload("res://scripts/characters/object_contacts.gd")
var _seat: CaptureSeat
var _sitting_down := false
var _pencil_ear_pivot: Node3D = null
var _pencil_prop: Node3D = null
var _pencil_scale: float = 0.78
var _pencil_ear_offset: Vector3 = Vector3.ZERO
var _pencil_ear_rot_deg: Vector3 = Vector3.ZERO
var _pencil_hand_offset: Vector3 = Vector3.ZERO
var _pencil_hand_rot_deg: Vector3 = Vector3.ZERO
var _hand_flashlight: HandFlashlight
var _backpack_spine_pivot: Node3D = null
var _backpack_prop: Node3D = null
var _notebook_prop: Node3D = null
var _grab_immunity_timer: float = 0.0
var _recent_escape := 0.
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
	_attention.reset(character_id)
	_setup_flashlight(cfg)
	_setup_trap_preview()
	for mesh: MeshInstance3D in visual_root.find_children("*","MeshInstance3D",true,false):
		mesh.set_layer_mask_value(DUO_LAYER,true)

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
	coop_prompt = ""
	contextual_cycle = false
	if not _is_initialized:
		return

	if GameState.is_notebook_open:
		_set_trap_preview_visible(false)
		return
	if GameState.phase == GameState.PHASE_MENU:
		_set_trap_preview_visible(false)
		if _is_prompt_owner() and EventBus != null:
			EventBus.interact_prompt_changed.emit("", Vector3.ZERO, false)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	jump.tick(delta)
	if global_position.y < _fall_recovery_y:
		jump.reset(self)
		global_position = _safe_recovery_pos
		velocity = Vector3.ZERO
		return

	if _ability1_cd > 0.0:
		_ability1_cd = maxf(0.0, _ability1_cd - delta)
	if _ability2_cd > 0.0:
		_ability2_cd = maxf(0.0, _ability2_cd - delta)
	_recent_escape = maxf(0.,_recent_escape-delta)
	if _grab_immunity_timer > 0.0:
		_grab_immunity_timer = maxf(0.0, _grab_immunity_timer - delta)

	_sync_hand_flashlight()
	_process_survival(delta)

	var finishing := GameState.phase==GameState.PHASE_CLEANUP and (
		is_instance_valid(_rescue_target) or (is_instance_valid(_busy_item) and _busy_item.has_method("start_trip")))
	if is_busy and (is_being_carried or is_captured or is_paralyzed or is_hidden
			or (not finishing and GameState.phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE])):
		cancel_timed_action()

	if is_being_carried:
		_set_trap_preview_visible(false)
		_update_procedural_skeleton_anim(delta)
		velocity = Vector3.ZERO
		return

	if jump.flight or jump.windup>0.:
		if not is_paralyzed and GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]:
			jump.advance(self,delta)
			_update_procedural_skeleton_anim(delta)
			return
		jump.reset(self)
		velocity.y = minf(0.,velocity.y)

	if not is_hidden and not hide_motion:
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
			body_pivot.position.x = sin(_paralyze_shake_phase) * 0.007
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

	if hide_motion and hide_motion.moving:
		_step_hiding(delta)
		return

	if is_hidden:
		coop_prompt = tr("PROMPT_EXIT_HIDE") if InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL else ""
		_set_trap_preview_visible(false)
		_update_crouch_visual_and_capsule(delta)
		_update_procedural_skeleton_anim(delta)
		if is_controlled:
			var move_away := InputRouter.get_move_vector(character_id).length_squared() > 0.08
			if not move_away:
				hide_motion.ready_to_move = true
			if InputRouter.is_ability_2_just_pressed(character_id):
				_trigger_ability_2()
			elif InputRouter.is_interact_just_pressed(character_id) or (move_away and hide_motion.ready_to_move):
				exit_hide_spot()
			elif _is_prompt_owner() and EventBus != null:
				EventBus.interact_prompt_changed.emit(tr("PROMPT_EXIT_HIDE"), global_position + Vector3(0.0, 1.35, 0.0), true)
		elif InputRouter.is_ready and InputRouter.tiimo_owner.is_empty() and InputRouter.coop_mode == InputRouter.MODE_1P and InputRouter.partner_mode == InputRouter.PARTNER_FOLLOW:
			var follow_leader: BaseCharacter = _find_active_sibling()
			if follow_leader == null or not follow_leader.is_hidden:
				exit_hide_spot()
		return

	if not is_controlled:
		if is_hyperfocused:
			_cancel_hyperfocus()
		_set_trap_preview_visible(false)
		if InputRouter.is_ready and InputRouter.coop_mode == InputRouter.MODE_1P and InputRouter.tiimo_owner.is_empty():
			_process_partner_ai(delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
			velocity.z = move_toward(velocity.z, 0.0, _friction * delta)
			move_and_slide()
		_update_procedural_skeleton_anim(delta)
		return

	if not is_carrying_chair and InputRouter.is_flashlight_just_pressed(character_id):
		_set_flashlight_enabled(not _flashlight_requested)
		if battery_level > 0.:
			Sfx.play_at("switch",global_position,-18.,1.08 if _flashlight_requested else .91,6.)
		EventBus.practiced.emit("light")

	var qte_reserved: bool = InputRouter.is_qte_input_reserved(character_id)
	if not qte_reserved and InputRouter.is_request_just_pressed(character_id):
		var request := get_tree().get_first_node_in_group("twin_request")
		if request and request.handle(self):
			return
	if not qte_reserved and GameState.phase in [GameState.PHASE_PREP,GameState.PHASE_SIEGE] and InputRouter.is_jump_just_pressed(character_id):
		jump.request(self)
		if jump.windup>0.:
			jump.advance(self,delta)
			_update_procedural_skeleton_anim(delta)
			return
	if InputRouter.is_cycle_trap_just_pressed(character_id) and not qte_reserved:
		var target := _find_nearest_interactable()
		var second: bool = target != null and target.is_in_group("stairs") and target.has_lower_exit()
		if target is InteractiveHideSpot:
			second = target.table_snack(self) != null
		elif target and target.is_in_group("bucket_controls"):
			second = target.can_choose_manual()
		if second and _find_captured_sibling_in_range()==null:
			_cancel_hyperfocus()
			_handle_interact_action(true)
			if is_busy:
				_process_timed_action(delta)
				return
		elif target and target.has_method("cycle_recovery"):
			target.cycle_recovery(self)
		else:
			_cycle_selected_trap()

	if InputRouter.is_interact_just_pressed(character_id) and not qte_reserved:
		if is_instance_valid(_manual):
			_cancel_hyperfocus()
			return
		_cancel_hyperfocus()
		_handle_interact_action()
		if hide_motion:
			return
		if is_busy:
			_process_timed_action(delta)
			return

	if not is_carrying_chair and InputRouter.is_ability_1_just_pressed(character_id):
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
	var target_speed := _movement_speed()
	if is_carrying_chair and not move_dir.is_zero_approx():
		var alignment := -visual_root.global_basis.z.dot(move_dir.normalized())
		target_speed *= lerpf(.27,1.,smoothstep(-.5,.76,alignment))
	var target_vx: float = move_dir.x * target_speed
	var target_vz: float = move_dir.z * target_speed

	var rate: float = _acceleration if move_dir.length_squared() > 0.001 else _friction
	if is_carrying_chair:
		rate *= .52
	velocity.x = move_toward(velocity.x, target_vx, rate * delta)
	velocity.z = move_toward(velocity.z, target_vz, rate * delta)

	move_and_slide()

	var facing := move_dir
	if facing.is_zero_approx() and InputRouter.is_peeking(character_id):
		var window := nearby_window()
		if window != null:
			facing = window.outside_offset
	if facing.length_squared() > 0.01 and visual_root != null:
		var target_yaw: float = atan2(-facing.x, -facing.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf((5.4 if is_carrying_chair else _turn_speed) * delta, 0.0, 1.0))

	_update_procedural_skeleton_anim(delta)
	_update_prompt_and_preview()


func _movement_speed() -> float:
	var speed := _walk_speed * (_sneak_speed_multiplier if is_sneaking else 1.) * (LOAD_SPEED if is_carrying_chair else 1.)
	if character_id==InputRouter.CHAR_CONSTANTINO and not is_carrying_chair:
		if is_sneaking and _branch_b>=2:
			speed *= 1.45
		elif not is_sneaking and _branch_b>=1 and _is_enemy_nearby(3.5):
			speed *= 1.08
	return speed


func chair_hold() -> Transform3D:
	var bounce := sin(_load_phase*2.)*.017*_load_step
	var sway := sin(_load_phase)*_load_step
	var tilt := Vector3(.06+_load_lean.y*.046,-_load_lean.x*.075,.033*sway+_load_lean.x*.054)
	var grip := Vector3(.014*sway-_load_lean.x*.027,.623+bounce-.092*_crouch_blend,-.428+_load_lean.y*.018)
	return Transform3D(Basis.from_euler(tilt),grip)


func pickup_chair(source: InteractiveChair = null) -> bool:
	if is_carrying_chair or is_hidden or is_captured:
		return false
	_chair_source = source
	_load_lean = Vector2.ZERO
	_load_step = 0.
	is_carrying_chair = true
	_sync_hand_flashlight()
	carried_chair_visual.transform = chair_hold()
	if carried_chair_visual != null:
		carried_chair_visual.visible = true
	if EventBus != null:
		EventBus.trap_selected_changed.emit(character_id, selected_trap_id)
	return true


func consume_carried_chair() -> bool:
	if not is_carrying_chair:
		return false
	_chair_source = null
	is_carrying_chair = false
	_sync_hand_flashlight()
	if carried_chair_visual != null:
		carried_chair_visual.visible = false
	if EventBus != null:
		EventBus.trap_selected_changed.emit(character_id, selected_trap_id)
	return true


func enter_hide_spot(spot: InteractiveHideSpot) -> void:
	if hide_motion or is_captured or is_carrying_chair or is_busy:
		return
	hide_motion = preload("res://scripts/characters/hide_motion.gd").new()
	hide_motion.setup(self, spot)
	_active_hide_spot = spot
	_set_sneaking_state(true)
	_set_flashlight_enabled(false)
	velocity = Vector3.ZERO
	_set_trap_preview_visible(false)
	# Sólo se ignora la caja maciza del mueble durante el recorrido guiado.
	collision_shape.disabled = true
	if _is_prompt_owner():
		EventBus.interact_prompt_changed.emit("", Vector3.ZERO, false)


func exit_hide_spot() -> void:
	if not hide_motion or not hide_motion.entering:
		return
	hide_motion.entering = false
	hide_motion.moving = true
	hide_motion.elapsed = 0.0
	is_hidden = false


func _step_hiding(delta: float) -> void:
	var reached: bool = hide_motion.advance(self, delta)
	_update_crouch_visual_and_capsule(delta)
	_update_procedural_skeleton_anim(delta)
	if not reached:
		return
	if hide_motion.entering:
		is_hidden = true
		EventBus.interactable_used.emit("hide_enter", _active_hide_spot.name, global_position)
	else:
		var restore: bool = hide_motion.restore_light
		hide_motion = null
		_active_hide_spot = null
		collision_shape.disabled = false
		_set_sneaking_state(false)
		_set_flashlight_enabled(restore)


func apply_fear_paralysis(seconds: float) -> void:
	if is_captured or hide_motion or seconds <= 0.0:
		return
	_cancel_hyperfocus()
	_taunt_time = 0.
	_smile_time = 0.
	speak_line("ONOM_PARALYZED", 1.3)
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


func _drop_chair() -> void:
	if is_instance_valid(_chair_source):
		_chair_source.drop_from(self)
	consume_carried_chair()


func set_being_grabbed(carrier: Node3D) -> void:
	if is_captured or is_being_carried:
		return
	cancel_timed_action()
	jump.reset(self)
	if hide_motion:
		hide_motion = null
		is_hidden = false
		_active_hide_spot = null
	if collision_shape != null:
		collision_shape.disabled = true
	_taunt_time = 0.
	_face.say("")
	is_being_carried = true
	_drop_chair()
	_cancel_hyperfocus()
	clear_fear_paralysis()
	_set_trap_preview_visible(false)
	_set_sneaking_state(false)
	is_in_escape_qte = true
	_carrier_thief = carrier
	velocity = Vector3.ZERO
	_refresh_control_indicator()


func follow_carrier(pos: Vector3, facing: float, lift: float) -> void:
	global_position = pos
	visual_root.rotation.y = facing
	selection_ring.position.y = _ring_floor_y - lift


func set_being_carried(carrier: Node3D) -> void:
	is_being_carried = true
	is_in_escape_qte = false
	_carrier_thief = carrier
	if collision_shape != null:
		collision_shape.disabled = true
	_refresh_control_indicator()


func escape_from_grab(push_pos: Vector3, immunity_seconds: float) -> void:
	# Dos escapes consecutivos dan espacio para salir de una esquina.
	# La protección no se acumula ni altera el siguiente intento de rescate.
	var extra := 1.25 if _recent_escape > 0. else 0.
	_recent_escape = 7.
	_release_carry_state(push_pos, immunity_seconds+extra)
	speak_line("ONOM_ESCAPED", .52)
	_play_action_anim("escape", 0.55)


func release_from_carry(drop_pos: Vector3, immunity_seconds: float) -> void:
	_release_carry_state(drop_pos, immunity_seconds)
	speak_line("ONOM_RESCUED", .52)
	_play_action_anim("escape", 0.45)


func _release_carry_state(target_pos: Vector3, immunity_seconds: float) -> void:
	_clear_seat()
	_smile_time = .9
	is_being_carried = false
	is_in_escape_qte = false
	_carrier_thief = null
	_grab_immunity_timer = maxf(0.1, immunity_seconds)
	if collision_shape != null:
		collision_shape.disabled = false
	global_position = Vector3(target_pos.x,0,target_pos.z) if GameState.act > 1 else Vector3(
		clampf(target_pos.x, _room_bounds_min.x, _room_bounds_max.x),
		0.0,
		clampf(target_pos.z, _room_bounds_min.y, _room_bounds_max.y)
	)
	velocity = Vector3.ZERO
	_refresh_control_indicator()


func seat_position(penitence_pos: Vector3) -> Vector3:
	return penitence_pos + Vector3.RIGHT * (-0.55 if character_id == InputRouter.CHAR_MAXIMO else 0.55)


func lower_to_seat(at: Vector3, progress: float) -> void:
	if _seat == null:
		_seat = CaptureSeat.new()
		add_child(_seat)
	_seat.global_position = at
	_seat.scale = Vector3.ONE * lerpf(0.01, 1.0, smoothstep(0.0, 0.22, progress))
	_sitting_down = progress >= 0.21
	_seat.set_loops(smoothstep(0.43, 0.98, progress))


func _clear_seat(stand_up := false) -> void:
	_sitting_down = false
	if _seat == null:
		return
	if stand_up:
		_seat.stand_up()
	else:
		_seat.queue_free()
	_seat = null


func set_captured(penitence_pos: Vector3, rescue_seconds: float) -> void:
	if is_captured:
		return
	jump.reset(self)
	is_being_carried = false
	is_in_escape_qte = false
	_carrier_thief = null
	_grab_immunity_timer = 0.0
	if hide_motion:
		hide_motion = null
		is_hidden = false
		_active_hide_spot = null
	if collision_shape != null:
		collision_shape.disabled = false
	_taunt_time = 0.
	_face.say("")
	is_captured = true
	_drop_chair()
	_cancel_hyperfocus()
	clear_fear_paralysis()
	_set_trap_preview_visible(false)
	_set_sneaking_state(false)
	rescue_time_remaining = rescue_seconds
	cancel_timed_action()
	global_position = seat_position(penitence_pos)
	visual_root.rotation.y = PI
	lower_to_seat(global_position, 1.0)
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
	_clear_seat(true)
	_smile_time = 1.1
	speak_line("ONOM_RESCUED", .52)
	rescue_time_remaining = 0.0
	if body_pivot != null:
		body_pivot.scale.y = 1.0
	if GameState != null:
		GameState.set_twin_captured(character_id, false)
		var expert := rescuer_id==InputRouter.CHAR_CONSTANTINO and ProgressionManager.has_skill(rescuer_id,"b",3)
		if expert:
			_grab_immunity_timer = maxf(_grab_immunity_timer,1.5)
		GameState.reward_twin(rescuer_id,"twin_rescued",2 if expert else 1)
	if EventBus != null:
		EventBus.twin_rescued.emit(character_id, rescuer_id)
		EventBus.onomatopoeia_requested.emit("ONOM_RESCUED", global_position + Vector3(0.0, 1.5, 0.0), Color("#22c55e"))
	_refresh_control_indicator()


func reset_for_act(spawn_pos: Vector3) -> void:
	_recent_escape = 0.
	_taunt_time = 0.
	_smile_time = 0.
	_face.reset()
	_attention.reset(character_id)
	_look_in = 0.
	_noticed = Vector3.INF
	jump.reset(self)
	_clear_seat()
	_action_anim_timer = 0.
	cancel_timed_action()
	is_captured = false
	is_being_carried = false
	is_in_escape_qte = false
	_carrier_thief = null
	_grab_immunity_timer = 0.0
	hide_motion = null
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
	_can_finish_lure = false
	_ability2_cd = 0.0
	fart_charges = int(_abilities_cfg.get("constantino_fart_starting_charges", 3))
	spare_parts = 0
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
	var follow := not stay_mode and leader != null and not leader.is_captured and not leader.is_being_carried
	var director := get_tree().get_first_node_in_group("wave_director") if follow and GameState.act > 1 else null
	var house: Node3D = director.house if director else null
	var stair: InteractableBase
	var down := false
	if house and house.floor_number(global_position) != house.floor_number(leader.global_position):
		# Esperar a que el líder termine el cruce. Si usó el conducto o el
		# compañero estaba ocupado, reunirse por los descansos habilitados.
		if leader.is_busy and leader._busy_item and leader._busy_item.is_in_group("stairs"):
			velocity = Vector3.ZERO
			return
		var here: int = house.floor_number(global_position)
		var there: int = house.floor_number(leader.global_position)
		stair = house.stairways.get(here)
		if not stair or stair.chute or not stair.exits.has(here+signi(there-here)):
			velocity = Vector3.ZERO
			return
		down = there < here

	if follow and not stair and leader.is_hidden and not is_carrying_chair:
		var spot: InteractiveHideSpot = leader.get_active_hide_spot() as InteractiveHideSpot
		if spot != null:
			var to_spot: Vector3 = Vector3(spot.global_position.x - global_position.x, 0.0, spot.global_position.z - global_position.z)
			if to_spot.length() <= 2.4:
				enter_hide_spot(spot)
				return
			_set_sneaking_state(true)
			_update_crouch_visual_and_capsule(delta)
			var spot_dir: Vector3 = to_spot.normalized()
			if house:
				var path: PackedVector3Array = house.path(global_position,spot.global_position)
				if path.is_empty():
					velocity = Vector3.ZERO
					return
				for waypoint in path:
					if global_position.distance_to(waypoint) > .42:
						spot_dir = (waypoint-global_position).normalized()
						break
			var sneak_speed: float = _walk_speed * _sneak_speed_multiplier
			velocity.x = move_toward(velocity.x, spot_dir.x * sneak_speed, _acceleration * delta)
			velocity.z = move_toward(velocity.z, spot_dir.z * sneak_speed, _acceleration * delta)
			if visual_root != null:
				var spot_yaw: float = atan2(-spot_dir.x, -spot_dir.z)
				visual_root.rotation.y = lerp_angle(visual_root.rotation.y, spot_yaw, clampf((5.4 if is_carrying_chair else _turn_speed) * delta, 0.0, 1.0))
			move_and_slide()
			return

	if not follow or (leader.is_hidden and not stair):
		_set_sneaking_state(true if (stay_mode or enemy_near) else false)
		_update_crouch_visual_and_capsule(delta)
		velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, _friction * delta)
		move_and_slide()
		return

	var rendezvous := leader.global_position
	var assisting := false
	var tap: InteractableBase
	if stair:
		rendezvous = stair.global_position + Vector3.FORWARD*.55
		if global_position.distance_to(rendezvous) < .64:
			velocity = Vector3.ZERO
			_follow_stair(stair, down)
			return
	else:
		for box in get_tree().get_nodes_in_group("team_chests")+get_tree().get_nodes_in_group("team_lifts"):
			if box.caller==leader and box.wait_time>0.:
				rendezvous = box.helper_target()
				assisting = true
				break
		if not assisting and not is_carrying_chair and GameState.act >= 3:
			var hose := get_tree().get_first_node_in_group("soap_hose")
			if hose:
				tap = hose.requested_tap(self,leader)
			if tap:
				rendezvous = tap.use_stance()
				assisting = true
				# Usar la misma acción que con el mando. Nunca activar otro
				# objeto por llegar cerca de la canilla desde un costado.
				if global_position.distance_to(rendezvous) < .66 and _find_nearest_interactable() == tap:
					_handle_interact_action()
					return
	var to_leader := (rendezvous-global_position)*Vector3(1,0,1)
	var dist: float = to_leader.length()
	var wants_sneak: bool = leader.is_sneaking or enemy_near
	_set_sneaking_state(wants_sneak)
	_update_crouch_visual_and_capsule(delta)

	if dist > (.12 if assisting or stair else _partner_follow_distance):
		var move_dir: Vector3 = to_leader.normalized()
		if house and (dist > 2 or tap):
			var route: PackedVector3Array = house.path(global_position, rendezvous)
			for waypoint in route:
				if global_position.distance_to(waypoint) > .42:
					move_dir = global_position.direction_to(waypoint)
					break
		if tap:
			# La grilla rodea los postes, pero el gemelo que acaba de
			# atar la lanza no figura en ella. Pasar por su espalda.
			var relative := tap.to_local(global_position)-tap.to_local(leader.global_position)
			if relative.z < 0. and relative.z > -1.35 and relative.x > -.22 and relative.x < .67:
				move_dir = tap.global_basis*Vector3(.85-relative.x,0.,.06-relative.z).normalized()
		var speed := _movement_speed()
		velocity.x = move_toward(velocity.x, move_dir.x * speed, _acceleration * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * speed, _acceleration * delta)
		if visual_root != null:
			var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf((5.4 if is_carrying_chair else _turn_speed) * delta, 0.0, 1.0))
	elif dist <= _partner_stop_distance:
		velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, _friction * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, _friction * delta)

	# En solitario el acompañante apunta al montaje si ya llevaba luz.
	# Quedarse quieto por orden del jugador conserva la orientación elegida.
	if not stair and leader._assembly and is_flashlight_on and character_id == InputRouter.CHAR_MAXIMO and dist <= 3.5:
		var aim := leader._laying.global_position - global_position
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y,atan2(-aim.x,-aim.z),minf(1.,delta*_turn_speed))
	move_and_slide()


func _follow_stair(stair: InteractableBase, down: bool) -> void:
	# La interacción genérica podría elegir una silla o suciedad junto al descanso.
	if is_carrying_chair:
		_drop_chair()
	if not stair.can_interact(self):
		return
	if begin_timed_action(stair.get_use_seconds(self), _busy_clip_for(stair), stair.get_busy_label(), func() -> void:
		if is_instance_valid(stair) and stair.can_interact(self):
			stair.interact(self)):
		_busy_item = stair
		stair.start_trip(self, down)
		stair.update_use(self, 0.)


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


func can_craft(id: String) -> bool:
	return character_id == InputRouter.CHAR_MAXIMO and spare_parts >= 2 and GameState.knows_trap(id)


func _cycle_selected_trap() -> void:
	var order: Array[String] = GameState.TRAP_ORDER
	if order.is_empty():
		return
	var idx: int = order.find(selected_trap_id)
	for offset in range(1, order.size() + 1):
		var candidate := order[(idx + offset) % order.size()]
		if get_pocket_count(candidate) > 0 or can_craft(candidate):
			selected_trap_id = candidate
			break
	EventBus.practiced.emit("cycle")
	if EventBus != null:
		EventBus.trap_selected_changed.emit(character_id, selected_trap_id)


func _handle_interact_action(secondary := false) -> void:
	var captured_sibling: BaseCharacter = null if is_carrying_chair else _find_captured_sibling_in_range()
	if captured_sibling != null and not is_carrying_chair:
		var seconds := float(ConfigLoader.get_gameplay_timings_config().get("rescue_action_seconds", 2.0))
		if character_id==InputRouter.CHAR_CONSTANTINO and _branch_b>=3:
			seconds *= .5
		if begin_timed_action(seconds, "Fixing_Kneeling", "PROMPT_BUSY_RESCUE", func() -> void:
			if is_instance_valid(captured_sibling) and captured_sibling.is_captured:
				captured_sibling.rescue(character_id)
				_smile_time = .85):
			_rescue_target = captured_sibling
			captured_sibling._seat.begin_rescue(self)
		return

	var nearest_interactable: InteractableBase = _find_nearest_interactable()
	if secondary and nearest_interactable is InteractiveHideSpot:
		nearest_interactable = nearest_interactable.table_snack(self)
	if nearest_interactable != null:
		var use_seconds: float = nearest_interactable.get_use_seconds(self)
		if use_seconds > 0.0:
			var target: InteractableBase = nearest_interactable
			if begin_timed_action(use_seconds, _busy_clip_for(target), target.get_busy_label(), func() -> void:
				if is_instance_valid(target) and target.can_interact(self):
					var used := target.interact(self)
					if used and target is InteractiveSnack:
						_smile_time = .72
						if target.snack_kind == "soda":
							speak_line("ONOM_BURP", .46)):
				_busy_item = target
				if target is InteractiveSnack:
					_face.say("")
					_taunt_time = 0.
				if target.is_in_group("stairs"):
					target.start_trip(self,secondary)
				elif target.is_in_group("bucket_controls"):
					target.start_pull(self,secondary)
				target.update_use(self, 0.0)
		elif nearest_interactable.interact(self) and not hide_motion and not is_busy and not is_hyperfocused:
			_play_action_anim("interact", 0.38)
		return

	var director: Node = get_tree().get_first_node_in_group("wave_director")
	if director == null:
		return

	if not (GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]):
		return
	# La posición se fija al empezar: mientras la arma no se mueve, así que es donde va a quedar.
	if global_position.y > .08 or not is_on_floor():
		return
	var place_pos: Vector3 = _get_trap_place_world_pos()
	if is_carrying_chair and GameState.tutorial_action == "door_barricade":
		# Evitar gastar la silla si se pulsa A antes de llegar a la puerta.
		EventBus.onomatopoeia_requested.emit("GUIDE_CHAIR_NEAR",global_position+Vector3.UP*1.45,Color("#ffd580"))
		return
	if is_carrying_chair and director.has_method("place_free_chair_trap"):
		_putting_down = true
		_place_chair = Transform3D(Basis.IDENTITY,Vector3(place_pos.x,.425,place_pos.z))
		begin_timed_action(trap_place_seconds("silla"), "Fixing_Kneeling", "PROMPT_BUSY_TRAP", func() -> void:
			if is_carrying_chair and bool(director.call("place_free_chair_trap", place_pos, character_id)):
				consume_carried_chair())
		return

	var trap_id: String = selected_trap_id
	var crafting := get_pocket_count(trap_id)==0 and can_craft(trap_id)
	if crafting or get_pocket_count(trap_id) > 0:
		var precise := character_id == InputRouter.CHAR_MAXIMO
		var seconds := trap_place_seconds(trap_id) + (.52 if crafting else 0.)
		if begin_timed_action(seconds, "Fixing_Kneeling" if precise else "Crouch_Idle", "PROMPT_BUSY_TRAP", func() -> void:
			if crafting:
				if can_craft(trap_id) and director.place_pocket_trap(trap_id,place_pos,character_id,true):
					spare_parts -= 2
					EventBus.inventory_changed.emit(character_id)
			elif get_pocket_count(trap_id) > 0 and director.place_pocket_trap(trap_id,place_pos,character_id):
				consume_pocket_item(trap_id)
				if character_id == InputRouter.CHAR_CONSTANTINO:
					GameState.reward_twin(character_id, "trap_assembled")
					if _lit_work >= _busy_total*.5:
						GameState.reward_twin(InputRouter.CHAR_MAXIMO,"trap_assembled")):
			_laying = preload("res://scripts/traps/scatter.gd").new()
			add_child(_laying)
			_laying.top_level = true
			_laying.global_position = place_pos
			_laying.build(trap_id, float(ConfigLoader.get_trap_config(trap_id).trigger_radius), precise)
			_assembly = TrapContacts.new(_laying,trap_id,precise,crafting)
			if precise and GameState.act>=2 and int(ConfigLoader.get_trap_config(trap_id).get("tier",1))>=2:
				_watch = Watch.new()
			_assembly.advance(_laying,self,0.)


func trap_place_seconds(trap_id: String) -> float:
	var base := float(ConfigLoader.get_trap_config(trap_id).get("place_seconds", 1.0))
	if character_id==InputRouter.CHAR_CONSTANTINO and _branch_b>=1 and _is_enemy_nearby(3.5):
		base *= .8
	return base * float(ConfigLoader.get_character_config(character_id).get("trap_time_multiplier", 1.0))


func mouth_position() -> Vector3:
	if is_instance_valid(_face.lips):
		return _face.mouth_position()
	var center := visual_root.to_global(Vector3(0,.994,0))
	if _skeleton and _bone_indices.has("Head"):
		center = _skeleton.to_global(_skeleton.get_bone_global_pose(_bone_indices["Head"]).origin)
	return center+visual_root.global_basis.orthonormalized()*Vector3(0,.043,-.136)


func _small_pickup() -> bool:
	return _busy_item is InteractiveBattery or _busy_item is InteractiveContainer or _busy_item is InteractiveTiimoItem or _busy_item is InteractiveSnack


func _busy_clip_for(target: InteractableBase) -> String:
	if target is InteractiveEntry or target.is_in_group("bucket_controls") or target.is_in_group("hose_controls") or target.is_in_group("shadow_controls"):
		return "Idle"
	if (target is InteractiveRug or target.is_in_group("rain_puddles")) and character_id == InputRouter.CHAR_CONSTANTINO:
		return "Crouch_Idle"
	return "Fixing_Kneeling"


func can_receive_cell(dog: TiimoDog, pouch: Node3D = null) -> bool:
	if not is_instance_valid(dog) or is_queued_for_deletion() or battery_level > _battery_low_threshold:
		return false
	if is_busy and not is_receiving_cell(pouch):
		return false
	if is_carrying_chair or is_hyperfocused or is_captured or is_being_carried or is_in_escape_qte or is_paralyzed or is_hidden or hide_motion or jump.flight or jump.windup > 0.:
		return false
	return global_position.distance_to(dog.global_position) <= 1.55 and dog.play._open_ray(dog.global_position, global_position)


func receive_cell(dog: TiimoDog, pouch: Node3D, seconds: float) -> bool:
	if not is_instance_valid(pouch) or not can_receive_cell(dog, pouch):
		return false
	if not begin_timed_action(seconds, "Idle", "DOG_CELL_RECEIVE", Callable()):
		return false
	_cell_pouch = pouch
	_cell_dog = dog
	return true


func is_receiving_cell(pouch: Node3D) -> bool:
	return is_busy and is_instance_valid(pouch) and pouch == _cell_pouch


## El personaje frena, hace la animación y al terminar se llama a on_done.
## Si lo interrumpen se cancela sin gastar nada.
func begin_timed_action(seconds: float, clip: String, label_key: String, on_done: Callable) -> bool:
	if is_busy or seconds <= 0.0:
		return false
	is_busy = true
	_busy_total = seconds
	_busy_timer = seconds
	_busy_clip = clip
	_busy_label_key = label_key
	_busy_on_done = on_done
	_sync_hand_flashlight()
	_set_sneaking_state(false)
	return true


func cancel_timed_action() -> void:
	if not is_busy:
		return
	if is_instance_valid(_rescue_target) and is_instance_valid(_rescue_target._seat):
		_rescue_target._seat.set_loops(1.0)
	_release_busy_target()
	is_busy = false
	_busy_timer = 0.0
	_sync_hand_flashlight()
	_busy_on_done = Callable()


func _release_busy_target() -> void:
	_putting_down = false
	if is_carrying_chair:
		carried_chair_visual.transform = chair_hold()
	if _laying:
		_laying.queue_free()
		_laying = null
		_assembly = null
		_watch = null
		_lit_work = 0.
	if is_instance_valid(_busy_item):
		_busy_item.cancel_use(self)
	_busy_item = null
	_rescue_target = null
	_cell_pouch = null
	_cell_dog = null


func get_busy_progress() -> float:
	if is_busy and _busy_item and _busy_item.is_in_group("twin_handoffs") and self==_busy_item.receiver:
		return _busy_item.giver.get_busy_progress()
	if is_busy and _busy_item and _busy_item.is_in_group("team_lifts") and self==_busy_item.supporter:
		return _busy_item.climber.get_busy_progress()
	return 0.0 if not is_busy or _busy_total <= 0.0 else clampf(1.0 - _busy_timer / _busy_total, 0.0, 1.0)


func _process_timed_action(delta: float) -> void:
	_set_trap_preview_visible(false)
	var work := _watch.advance(self,delta) if _watch else delta
	if _assembly and character_id == InputRouter.CHAR_CONSTANTINO:
		# A plena luz tarda un 20 % menos. Sólo cuenta el tiempo durante el
		# cual el haz alcanza las manos, sin acelerar el resto de la simulación.
		if GameState.power_on:
			work *= 1.25
		elif _has_assembly_light():
			work *= 1.25
			if _lit_work == 0.:
				EventBus.onomatopoeia_requested.emit("ONOM_LIGHT_BUILD",_laying.global_position+Vector3.UP*.86,Color("#ffe193"))
			_lit_work += work
	if _busy_item and _busy_item.is_in_group("team_lifts") and self==_busy_item.climber:
		work = _busy_item.advance(delta)
	elif _busy_item and _busy_item.is_in_group("rc_station"):
		_busy_item.advance(self,delta)
	_busy_timer -= work
	var progress := get_busy_progress()
	var focus: Node3D = _rescue_target if _rescue_target != null else _busy_item
	if is_instance_valid(_cell_dog):
		focus = _cell_dog
	if _assembly:
		_assembly.advance(_laying,self,progress)
	if _rescue_target != null and _find_captured_sibling_in_range() != _rescue_target:
		cancel_timed_action()
		return
	if _busy_item != null and not _busy_item.can_interact(self):
		cancel_timed_action()
		return
	velocity.x = 0.0
	velocity.z = 0.0
	var on_stair := focus != null and focus.is_in_group("stairs")
	var using_hose := focus != null and focus.is_in_group("hose_controls")
	var using_shadow := focus != null and focus.is_in_group("shadow_controls")
	var using_rc := focus != null and focus.is_in_group("rc_station")
	var using_leaf: bool = focus is InteractiveEntry and (not focus.is_door or focus.is_open)
	if focus != null and not on_stair:
		var to_target := focus.global_position - global_position
		if using_leaf:
			focus.update_use(self,progress)
			var move: Vector3 = focus.use_stance(self) - global_position
			move.y = 0.
			move = move.limit_length(_walk_speed*delta)
			velocity.x = move.x / maxf(delta,.001)
			velocity.z = move.z / maxf(delta,.001)
			to_target = focus.focus_position() - global_position - move
		if _rescue_target:
			var seat := _rescue_target._seat
			velocity = seat.approach(global_position, _walk_speed, delta)
			to_target = seat.to_global(CaptureSeat.CENTER) - global_position
		elif focus.is_in_group("twin_handoffs"):
			to_target = focus.face(self)
			velocity = focus.motion(self,progress)
		elif focus.is_in_group("team_chests") or focus.is_in_group("team_lifts"):
			var to_grip: Vector3 = focus.stance(self)-global_position
			to_target = Vector3.BACK
			var rate := 18.
			if focus.is_in_group("team_lifts"):
				var approach: float = focus.approach_weight()
				to_target = focus.facing(self)
				rate = lerpf(rate,1./maxf(delta,.001),approach)
				if approach>0. and to_grip.length()>.005:
					var yaw := to_target.signed_angle_to(to_grip.normalized(),Vector3.UP)
					to_target = to_target.rotated(Vector3.UP,yaw*approach)
			velocity = (to_grip*rate).limit_length(_walk_speed)
		if using_hose or using_shadow or using_rc or focus.is_in_group("bucket_controls"):
			to_target = -focus.global_basis.x if using_hose else -focus.global_basis.z
			var offset: Vector3 = focus.use_stance() - global_position
			velocity = (offset.slide(Vector3.UP) * 19.).limit_length(_walk_speed)
			if (using_hose or using_shadow or using_rc) and offset.length() > .08:
				var yaw := to_target.signed_angle_to(offset.slide(Vector3.UP).normalized(),Vector3.UP)
				to_target = to_target.rotated(Vector3.UP,yaw*smoothstep(.08,.53,offset.length()))
		if focus is InteractiveRadio: to_target = focus.grip_position()-global_position
		if focus is InteractiveSnack:
			to_target = -focus.global_basis.z*(1. if focus.snack_kind=="pizza" else -1.)
		to_target.y = 0.0
		var distance := to_target.length()
		if distance > 0.01:
			var turn := 26. if using_leaf else 16.
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-to_target.x, -to_target.z), minf(1.0, delta * turn))
		if focus is InteractiveRadio and focus.dial:
			# El eje permanece quieto mientras la mano sigue la manivela.
			var to_dial: Vector3 = focus.dial.global_position+focus.dial.global_basis.z.normalized()*.278-global_position
			to_dial.y = 0.
			velocity = (to_dial*17.).limit_length(_walk_speed) if progress < .58 else Vector3.ZERO
		elif focus is InteractiveSnack:
			var to_table: Vector3 = focus.approach_position()-global_position
			to_table.y = 0.
			velocity = (to_table*18.).limit_length(_walk_speed) if progress < .33 else Vector3.ZERO
		elif focus is InteractiveContainer and (focus.slider or focus.drawer):
			# Acercarse de frente para que la mano alcance el tirador.
			var follow: float = -.145*sin(PI*smoothstep(.12,.62,progress)) if focus.slider else 0.
			var approach := focus.to_global(Vector3(follow,0.,.56 if focus.drawer else .468))-global_position
			approach.y = 0.
			velocity = (approach*15.).limit_length(_walk_speed) if progress < .64 else Vector3.ZERO
		elif not using_leaf and progress < 0.38 and (focus is InteractiveBackpack or focus is InteractiveEntry or focus is InteractiveChair or focus.is_in_group("remnants") or focus.is_in_group("rain_puddles") or _small_pickup()):
			var stop := .88 if is_carrying_chair else (.59 if focus is InteractiveEntry else .48)
			if focus is InteractiveTiimoItem:
				stop = .306
			elif focus is InteractiveBackpack or focus is InteractiveBattery:
				stop = .383
			var step := to_target.normalized() * clampf((distance - stop) * 9.0, 0.0, _walk_speed)
			velocity.x = step.x
			velocity.z = step.z
	if not is_hidden and not on_stair:
		move_and_slide()
	# Si le bloquearon el paso, soltar antes de mover la lanza o la llave.
	if ((using_hose or using_shadow) and progress >= .32 or using_rc and _busy_total-_busy_timer >= .53) and global_position.distance_to(focus.use_stance()) > .14:
		cancel_timed_action()
		return
	if _busy_item is InteractiveChair and progress > .36 and global_position.distance_to(_busy_item.global_position) > .88:
		cancel_timed_action()
		return
	if _rescue_target != null:
		var seat := _rescue_target._seat
		# No avanzar el nudo a distancia, incluso con el rescate rápido.
		if not seat.in_place(global_position):
			if seat._approach_time > .85 or progress > .24:
				cancel_timed_action()
				return
			if progress > .18:
				_busy_timer = _busy_total * .82
				progress = get_busy_progress()
		seat.release_loops(self, progress)
	elif _busy_item != null and not using_leaf:
		_busy_item.update_use(self, progress)
	if _is_prompt_owner() and EventBus != null:
		var pct: int = int(round(get_busy_progress() * 100.0))
		if using_rc and focus.armed:
			EventBus.interact_prompt_changed.emit("",Vector3.ZERO,false)
		else:
			EventBus.interact_prompt_changed.emit(tr(_busy_label_key) % pct, global_position + Vector3(0.0, 1.6, 0.0), true)
	_update_procedural_skeleton_anim(delta)
	if _busy_timer <= 0.0:
		var done: Callable = _busy_on_done
		is_busy = false
		_busy_on_done = Callable()
		if done.is_valid():
			done.call()
		_release_busy_target()
		_sync_hand_flashlight()


func _find_captured_sibling_in_range() -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if not (node is BaseCharacter) or node == self:
			continue
		var sibling: BaseCharacter = node as BaseCharacter
		if not sibling.is_captured:
			continue
		var offset := sibling.global_position - global_position
		if absf(offset.y) > .36 or Vector2(offset.x, offset.z).length() > _rescue_interact_range or not sibling._seat:
			continue
		var knot := sibling._seat.to_global(CaptureSeat.CENTER + Vector3.UP * .45)
		var exclude: Array[RID] = [get_rid(), sibling.get_rid()]
		var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
		if dog:
			exclude.append(dog.get_rid())
		var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * .56, knot, 1, exclude)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return sibling
	return null


func _find_nearest_interactable() -> InteractableBase:
	var best: InteractableBase = null
	var best_dist: float = INF
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if not (node is InteractableBase):
			continue
		var item: InteractableBase = node as InteractableBase
		if GameState.phase==GameState.PHASE_CLEANUP and not (item is InteractiveCleanupMess or item.has_method("start_trip")):
			continue
		if is_carrying_chair and not (item is InteractiveEntry and item.is_door and not item.is_open):
			continue
		if not item.can_interact(self):
			continue
		var dist_xz: float = Vector2(item.global_position.x - global_position.x, item.global_position.z - global_position.z).length()
		if item is InteractiveHideSpot or item is InteractiveSnack or item.is_in_group("shadow_controls"):
			dist_xz = item.approach_distance(self)
		if GameState.phase==GameState.PHASE_CLEANUP and item is InteractiveCleanupMess and dist_xz<=item.interact_radius:
			return item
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


func nearby_window() -> InteractiveEntry:
	if not is_controlled or is_hidden or is_busy or is_paralyzed or is_hyperfocused:
		return null
	for entry in get_tree().get_nodes_in_group("entries"):
		if entry is InteractiveEntry and entry.entry_id == "front_window" and global_position.distance_to(entry.global_position) <= entry.interact_radius:
			return entry
	return null


func _is_prompt_owner() -> bool:
	if not InputRouter.is_ready:
		return character_id == InputRouter.CHAR_MAXIMO
	return character_id == InputRouter.hint_player()


func _update_prompt_and_preview() -> void:
	var captured_sibling: BaseCharacter = null if is_carrying_chair else _find_captured_sibling_in_range()
	var nearest_interactable: InteractableBase = _find_nearest_interactable()
	var prompt := ""
	if captured_sibling != null:
		prompt = tr("PROMPT_RESCUE_TWIN")
	elif nearest_interactable != null:
		prompt = nearest_interactable.get_prompt_text(self)
	# X/Z/K deja de cambiar de trampa al ofrecer una segunda acción.
	contextual_cycle = "[Z]" in prompt
	if InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL:
		coop_prompt = prompt
	if _is_prompt_owner() and EventBus != null:
		if captured_sibling != null:
			EventBus.interact_prompt_changed.emit(prompt, captured_sibling.global_position + Vector3(0.0, 1.5, 0.0), true)
		elif nearest_interactable != null:
			EventBus.interact_prompt_changed.emit(prompt, nearest_interactable.get_prompt_world_pos(), true)
		else:
			EventBus.interact_prompt_changed.emit("", Vector3.ZERO, false)

	var can_show_preview: bool = (
		is_on_floor() and global_position.y <= .08
		and not (is_carrying_chair and GameState.tutorial_action == "door_barricade")
		and captured_sibling == null
		and nearest_interactable == null
		and (is_carrying_chair or get_pocket_count(selected_trap_id) > 0 or can_craft(selected_trap_id))
	)
	_set_trap_preview_visible(can_show_preview)
	if can_show_preview and _preview_mat != null:
		var col: Color = Color("#a16207") if is_carrying_chair else Color(str(ConfigLoader.get_trap_config(selected_trap_id).get("color", "#38bdf8")))
		_preview_mat.set_shader_parameter("tint", col)


func _set_trap_preview_visible(vis: bool) -> void:
	if trap_preview_mesh != null:
		trap_preview_mesh.visible = vis


func _setup_trap_preview() -> void:
	if trap_preview_mesh == null:
		return
	_preview_mat = _floor_mark(trap_preview_mesh,.68,1)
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
		_ring_mat = _floor_mark(selection_ring,1.,0)
		_ring_mat.set_shader_parameter("tint",accent)


func _floor_mark(node: MeshInstance3D, size: float, kind: int) -> ShaderMaterial:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*size
	node.mesh = plane
	var mark := ShaderMaterial.new()
	mark.shader = preload("res://shaders/chalk_mark.gdshader")
	mark.set_shader_parameter("kind",kind)
	node.material_override = mark
	return mark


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
		# Mantener el relleno delante de la mano para que no queme la cara.
		flashlight_fill.position = Vector3(0.0, -0.05, -0.20)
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

	if _skeleton != null and _bone_indices.has("RightHand"):
		_hand_flashlight = HandFlashlight.new()
		visual_root.add_child(_hand_flashlight)
		_hand_flashlight.setup(_skeleton, _bone_indices["RightHand"], flashlight_rig, deg_to_rad(pitch_deg), _model_root.scale.x)

	_set_flashlight_enabled(bool(cfg.get("starts_with_flashlight_on", true)))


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
	_flashlight_requested = enabled
	_sync_hand_flashlight()


# Capa permanente de las jugadas en pareja. En Vulkan cambiar la máscara
# de una malla ya iluminada durante el desmontaje puede dejar luces huérfanas.
static func duo_light(at: Vector3) -> OmniLight3D:
	var rim := OmniLight3D.new()
	rim.name = "ReflejoNocturno"
	rim.light_color = Color("#b2d6ff")
	rim.light_cull_mask = 1 << (DUO_LAYER-1)
	rim.light_indirect_energy = 0.
	rim.light_specular = .12
	rim.light_energy = 0.
	rim.omni_range = 3.1
	rim.omni_attenuation = 1.
	rim.position = at
	rim.hide()
	return rim


func _sync_hand_flashlight() -> void:
	var held := not (is_carrying_chair or is_hyperfocused or is_captured or is_being_carried or is_busy or is_hidden or hide_motion != null)
	var lit := held and _flashlight_requested
	if _hand_flashlight != null:
		_hand_flashlight.set_held(held, lit)
	elif flashlight_rig != null:
		flashlight_rig.visible = lit
	if lit != is_flashlight_on:
		is_flashlight_on = lit
		if EventBus != null:
			EventBus.character_flashlight_changed.emit(character_id, lit)


func _update_crouch_visual_and_capsule(delta: float) -> void:
	var target_scale_y: float = _crouch_visual_scale_y if is_sneaking else 1.0
	var lerp_alpha: float = clampf(14.0 * delta, 0.0, 1.0)
	_crouch_blend = lerpf(_crouch_blend, 1.0 if is_sneaking else 0.0, lerp_alpha)
	if body_pivot != null:
		body_pivot.scale.y = 1.0 if _skeleton != null else lerpf(body_pivot.scale.y, target_scale_y, lerp_alpha)
	if flashlight_rig != null and _hand_flashlight == null:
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
	_face.bind(_skeleton,instance,model_path.get_file().get_basename())
	_retarget_animator = HumanoidAnimator.new()
	_retarget_animator.name = "HumanoidAnimator"
	add_child(_retarget_animator)
	if _retarget_animator.setup(_skeleton, model_path.get_file().get_basename()):
		var axes: Dictionary = _retarget_animator.get_char_axes()
		_anim_left_axis = axes.get("left", _anim_left_axis)
		_anim_up_axis = axes.get("up", _anim_up_axis)
		_anim_front_axis = axes.get("front", _anim_front_axis)

	_setup_pencil_prop(cfg)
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

	var p_inst: Node3D = packed.instantiate() as Node3D
	if p_inst == null:
		return
	p_inst.name = "MaximoPencilProp"
	p_inst.scale = Vector3.ONE * _pencil_scale
	_pencil_prop = p_inst
	if _pencil_ear_pivot != null:
		_pencil_ear_pivot.add_child(_pencil_prop)
		_set_pencil_in_hand(false)


func _setup_backpack_socket_prop(cfg: Dictionary) -> void:
	_backpack_spine_pivot = _create_aligned_bone_socket("Spine2", "SpineBackpackSocket")
	if _backpack_spine_pivot == null:
		return

	var bp_root: Node3D = Node3D.new()
	bp_root.name = "SpineBackpackProp"
	var off_arr: Array = cfg.get("backpack_spine_offset", [0.0, 0.02, -0.13])
	bp_root.position = Vector3(float(off_arr[0]), float(off_arr[1]), float(off_arr[2]))

	var bag := HOME_ART.spawn(bp_root,"Mochila")
	bag.rotation.y = PI
	bag.scale = Vector3(.65,.635,.55)

	bp_root.visible = has_backpack
	_backpack_spine_pivot.add_child(bp_root)
	_backpack_prop = bp_root


func _setup_notebook_socket_prop() -> void:
	if character_id != InputRouter.CHAR_MAXIMO:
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
	# Espiral en el extremo opuesto al pulgar. Gira con el cuaderno entero.
	var loop := TorusMesh.new()
	loop.inner_radius = .013
	loop.outer_radius = .016
	loop.rings = 16
	loop.ring_segments = 6
	var wire := StandardMaterial3D.new()
	wire.albedo_color = Color("#bd9156")
	wire.metallic = .48
	wire.roughness = .38
	loop.material = wire
	for i in 9:
		var ring := MeshInstance3D.new()
		ring.mesh = loop
		ring.position = Vector3((i-4)*.018,.005,.064)
		ring.rotation.z = PI*.5
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nb_root.add_child(ring)

	nb_root.visible = false
	visual_root.add_child(nb_root)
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

	HOME_ART.spawn(carried_chair_visual,"Silla")


func _set_pencil_in_hand(in_hand: bool) -> void:
	if _pencil_prop == null or not is_instance_valid(_pencil_prop):
		return
	var target_pivot: Node3D = visual_root if in_hand else _pencil_ear_pivot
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


func speak_line(key: String, duration := 0.) -> void:
	# Articular sólo el diálogo del globo, sin los puntos de EXP ni efectos escritos.
	var line := tr(key).get_slice("(", 0).strip_edges()
	if key in ["ONOM_FART_NERVOUS", "ONOM_FART_SOUND"]:
		var parts := line.split(" ", false, 1)
		if parts.size() < 2:
			return
		line = parts[1]
	_face.say(line, duration)


func _update_expression(delta: float) -> void:
	_smile_time = maxf(0., _smile_time - delta)
	_taunt_time = maxf(0., _taunt_time - delta)
	if is_busy and _busy_item is InteractiveSnack:
		# La punta de la pizza y la pajita llegan en el 64,5 % de update_use.
		# Cerrar la mandíbula con el primer bocado antes de volver a masticar.
		var progress := get_busy_progress()
		var take := smoothstep(.46, .6, progress) * (1. - smoothstep(.67, .74, progress))
		if _busy_item.snack_kind == "pizza":
			var bite := sin(PI * clampf((progress - .74) / .23, 0., 1.))
			_face.chew(.93 * take + .4 * bite)
		else:
			_face.chew(.2 * take, take)
		_face.update(delta, -1)
		return
	_face.chew(0.)
	if is_paralyzed or is_in_escape_qte:
		_face.update(delta, 0)
	elif is_being_carried:
		_face.update(delta, 0, .8)
	elif is_captured:
		var relief := smoothstep(.74, .96, _seat.rescue_progress) if _seat else 0.
		if relief > 0.:
			_face.update(delta, 5, .72 * relief)
		else:
			_face.update(delta, 0, 1. - .19 * smoothstep(0., 6., rescue_time_remaining))
	elif _action_anim_type == "fart" and _action_anim_timer > 0.:
		_face.update(delta, 3 if character_id == InputRouter.CHAR_MAXIMO else 5, .68)
	elif _taunt_time > 0.:
		_face.update(delta, 1)
	elif is_instance_valid(_cell_dog):
		var p := get_busy_progress()
		_face.update(delta, 5, .76 * smoothstep(.35, .8, p))
	elif _busy_item and _busy_item.is_in_group("twin_handoffs"):
		var p := get_busy_progress()
		if p<.65:
			_face.update(delta,2,.27)
		else:
			_face.update(delta,5 if _busy_item.correct else (0 if self==_busy_item.giver else 2),.69*smoothstep(.65,.8,p))
	elif _busy_item and _busy_item.is_in_group("team_lifts"):
		var p := get_busy_progress()
		if p>.872:
			_face.update(delta,5,.68*smoothstep(.872,.946,p))
		else:
			_face.update(delta,2,smoothstep(.13,.28,p)*(.24 if self==_busy_item.climber else .52))
	elif Watch.startled(self):
		_face.update(delta,0,.76 if character_id==InputRouter.CHAR_CONSTANTINO else .54)
	elif _smile_time > 0.:
		_face.update(delta, 5, .86 * smoothstep(0., .35, _smile_time))
	elif is_hyperfocused or is_carrying_chair or _rescue_target != null or _assembly:
		_face.update(delta, 2, .32)
	elif fear_level > 55.:
		_face.update(delta, 0, smoothstep(55., 85., fear_level))
	else:
		_face.update(delta, -1)


func _nearby_focus() -> Vector3:
	# Muestrear a ritmo de fijaciones, sin seguir a nadie detrás de una pared.
	var best := Vector3.INF
	var distance := 5.1
	for enemy: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion() or not enemy.is_visible_in_tree() or enemy.state==ThiefNovato.State.BREACHING:
			continue
		var d := enemy.global_position.distance_to(global_position)
		if d<distance and _thief_in_view(enemy):
			distance = d
			best = enemy.global_position + Vector3.UP*(enemy.collision_shape.shape.height*.87)
	if best.is_finite():
		return best
	for other: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if other==self or other.is_hidden or not other.is_visible_in_tree():
			continue
		var showing := other._channel_type=="materials" and other._channel_timer<.77
		if not (showing or other._face.talking() or other.is_captured or is_captured or other.is_paralyzed):
			continue
		var offset := other.global_position-global_position
		if offset.length_squared()>12.25 or offset.dot(visual_root.global_basis.z)>.0:
			continue
		var at := other.global_position+Vector3.UP*(.69 if showing or other.is_captured else 1.)
		var ray := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.89,at,1,[get_rid(),other.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return at
	return Vector3.INF


func _direct_attention(delta: float, cfg: Dictionary, speed: float) -> void:
	var focus := Vector3.INF
	var busy := is_carrying_chair or is_busy or is_being_carried or is_hyperfocused or hide_motion!=null
	var h := 1.-.33*_anim_crouch_target
	if is_being_carried and is_instance_valid(_carrier_thief):
		focus = _carrier_thief.global_position+Vector3.UP*1.53
	elif is_hyperfocused:
		# Alterna entre el modelo y el cuaderno en vez de dibujar mirando al vacío.
		if is_instance_valid(_manual):
			focus = _manual.page_center()
		elif is_instance_valid(_channel_target) and fmod(_channel_timer,1.08)<.37:
			focus = _channel_target.global_position+Vector3.UP*1.41
			cfg.head_pitch_add -= .23
		else:
			focus = visual_root.to_global(Vector3(-.1,.67,-.36))
	elif is_instance_valid(_cell_dog):
		var p := get_busy_progress()
		h -= .28 * sin(PI * p)
		cfg.look_ahead = .52 * sin(PI * p)
		focus = _attention.hands_target(cfg)
		if not focus.is_finite():
			focus = _cell_dog.global_position + Vector3.UP * .46
	elif _rescue_target:
		var progress := get_busy_progress()
		var reach := smoothstep(.095, .31, progress) * (1. - smoothstep(.79, .98, progress))
		h -= .32 * reach
		cfg.look_ahead = .82 * reach
		cfg.spine_lean_add = -.065 * reach
		var hands := _attention.hands_target(cfg)
		focus = _rescue_target.global_position + Vector3.UP * .70
		if hands.is_finite():
			focus = focus.lerp(hands, reach)
	elif is_captured and _seat and _seat.rescue_progress > 0.:
		var helper := _find_other_twin()
		if helper:
			var release := smoothstep(.76, .97, _seat.rescue_progress)
			focus = helper.global_position + Vector3.UP * lerpf(.57, .94, release)
			cfg.head_pitch_add += .14 * sin(PI * _seat.rescue_progress)
	elif is_busy:
		focus = _attention.hands_target(cfg)
		if not focus.is_finite() and _laying:
			focus = _laying.global_position
	elif not (is_hidden or hide_motion or is_being_carried):
		_look_in -= delta
		if _look_in<=0.:
			_look_in = .14
			_noticed = _nearby_focus()
		focus = _noticed
	if is_captured or is_paralyzed:
		h = .71
	var fear := 1. if is_paralyzed or is_in_escape_qte else smoothstep(28.,96.,fear_level)
	if character_id==InputRouter.CHAR_CONSTANTINO and not busy and not is_hidden and not is_captured and not is_paralyzed and speed<.35 and not jump.flight and _action_anim_timer<=0.:
		var other := _find_other_twin()
		if other and other._channel_type=="materials" and other._channel_timer<.84 and is_instance_valid(other._notebook_prop):
			var page := other._notebook_prop.global_position
			if (page-global_position).dot(visual_root.global_basis.z)<-.05:
				# Tino se asoma a la página y asiente cuando reconoce la pista.
				var remaining := other._channel_timer
				var peek := (1.-smoothstep(.46,.84,remaining))*smoothstep(.015,.35,remaining)
				focus = page
				cfg.spine_lean_add = .117*peek
				cfg.head_pitch_add += .184*sin(PI*smoothstep(.04,.386,remaining))
				cfg.beckon = .79*smoothstep(.016,.17,remaining)*(1.-smoothstep(.26,.53,remaining))
	focus = Watch.pose(self,cfg,focus,speed)
	_attention.update(delta,visual_root,h,focus,fear,cfg,busy,speed/4.)
	_face.gaze_target = _attention.eyes


func _update_procedural_skeleton_anim(delta: float) -> void:
	_sync_hand_flashlight()
	if _skeleton == null:
		return

	_update_expression(delta)
	if _retarget_animator != null and _retarget_animator.is_valid:
		_action_anim_timer = maxf(0.,_action_anim_timer-delta)
		var h_speed: float = Vector2(velocity.x, velocity.z).length()
		var b_alpha: float = clampf(12.0 * delta, 0.0, 1.0)
		var fl_pose: bool = is_flashlight_on and not (is_paralyzed or is_busy or is_captured or is_being_carried)
		_flashlight_pose_blend = lerpf(_flashlight_pose_blend, 1.0 if fl_pose else 0.0, b_alpha)
		_carry_blend = lerpf(_carry_blend, 1.0 if is_carrying_chair else 0.0, b_alpha)
		_hyperfocus_blend = lerpf(_hyperfocus_blend, 1.0 if is_hyperfocused else 0.0, b_alpha)

		_anim_crouch_target = lerpf(_anim_crouch_target, 1.0 if is_sneaking else 0.0, clampf(8.0 * delta, 0.0, 1.0))
		var progress := get_busy_progress()
		var eating := _busy_item is InteractiveSnack
		var tuning: bool = _busy_item is InteractiveRadio
		var searching: bool = _busy_item is InteractiveContainer and _busy_item.lid != null
		var packing := _busy_item is InteractiveBackpack
		var lifting := _busy_item is InteractiveChair
		var setting := is_carrying_chair and (_putting_down or _busy_item is InteractiveEntry)
		var grasp := smoothstep(.21,.42,progress) if lifting else (1. if is_carrying_chair else 0.)
		var chair: Node3D = _busy_item._visual if lifting else carried_chair_visual
		if is_carrying_chair:
			# La carga sigue al torso con inercia. Las manos usan esta misma pose.
			var travel := visual_root.global_basis.inverse()*velocity
			var lean := Vector2(travel.x,-travel.z)/maxf(_walk_speed*LOAD_SPEED,.1)
			_load_lean = _load_lean.lerp(lean.limit_length(),1.-exp(-delta*6.))
			_load_step = lerpf(_load_step,clampf(h_speed*1.24,0.,1.),1.-exp(-delta*9.))
			_load_phase += delta * h_speed * 5.7
			carried_chair_visual.transform = chair_hold()
			if setting:
				var dest: Transform3D = _place_chair if _putting_down else _busy_item._barricade_visual.global_transform
				var lower := smoothstep(.27,.89,progress)
				chair.global_transform = chair.global_transform.interpolate_with(dest,lower)
				chair.global_position.y += .087*sin(PI*lower)
				grasp *= 1.-smoothstep(.87,1.,progress)
		if is_captured or _sitting_down:
			_retarget_animator.play_clip("Sitting_Idle", 0.28)
		elif is_being_carried:
			_retarget_animator.play_clip("Idle", 0.12)
		elif is_paralyzed:
			_retarget_animator.play_clip("Crouch_Idle", 0.15, 1.0)
		elif jump.flight or jump.windup>0.:
			_retarget_animator.set_locomotion(0.,0.)
		elif is_hyperfocused:
			_retarget_animator.set_locomotion(h_speed if _manual else 0., 0.)
		elif is_busy:
			if _busy_item != null and _busy_item.is_in_group("stairs"):
				_retarget_animator.set_locomotion(1.72,.07,.08)
			elif is_instance_valid(_cell_dog):
				var bend := smoothstep(.01, .241, progress) * (1. - smoothstep(.45, .926, progress))
				_retarget_animator.set_locomotion(0., .96 * bend, .075)
			elif _rescue_target:
				var bend := smoothstep(.075, .295, progress) * (1. - smoothstep(.81, .99, progress))
				_retarget_animator.set_locomotion(h_speed, .712 * bend, .09)
			elif _busy_item and _busy_item.is_in_group("twin_handoffs"):
				_retarget_animator.set_locomotion(h_speed,.054*sin(progress*PI),.1)
			elif _busy_item and _busy_item.is_in_group("team_chests"):
				_retarget_animator.set_locomotion(minf(h_speed,1.25),.135,.1)
			elif _busy_item and _busy_item.is_in_group("team_lifts"):
				_retarget_animator.set_locomotion(minf(h_speed,1.85)*(1.-smoothstep(.112,.207,progress)),_busy_item.bend(self,progress),.085)
			elif _busy_item is InteractiveEntry and not is_carrying_chair:
				_retarget_animator.set_locomotion(minf(h_speed,1.45),0.,.1)
			elif _busy_item is InteractiveTiimoItem:
				_retarget_animator.play_clip("Fixing_Kneeling",.09,1.35)
			elif _busy_item and _busy_item.is_in_group("rc_station"):
				_retarget_animator.set_locomotion(h_speed,(.025 if _busy_item.armed else .08)*_busy_item.reach,.09)
			elif _busy_item and _busy_item.is_in_group("shadow_controls"):
				var reach := smoothstep(.08,.28,progress)*(1.-smoothstep(.86,.99,progress))
				_retarget_animator.set_locomotion(h_speed,.08*reach,.09)
			elif _busy_item and _busy_item.is_in_group("hose_controls"):
				var reach := smoothstep(.08,.34,progress)*(1.-smoothstep(.82,.99,progress))
				_retarget_animator.set_locomotion(h_speed,(.115 if _busy_item.is_tap else .16)*reach,.09)
			elif h_speed > 0.5:
				_retarget_animator.set_locomotion(h_speed, 0.0)
			elif eating:
				# Flexiona al alcanzar la mesa y se endereza antes de morder.
				var reach := smoothstep(.04, .2, progress) * (1. - smoothstep(.24, .45, progress))
				_retarget_animator.set_locomotion(0., .052 * reach, .09)
			elif tuning:
				_retarget_animator.set_locomotion(0.,.14*sin(progress*PI))
			elif lifting or setting or _small_pickup():
				var bend := smoothstep(.1,.38,progress)*(1.-smoothstep(.47,.9,progress))
				if lifting:
					bend = .76*smoothstep(.08,.31,progress)*(1.-smoothstep(.32,.68,progress))
				if setting:
					bend = smoothstep(.3,.77,progress)*(1.-smoothstep(.80,1.,progress))
				if _busy_item is InteractiveBattery:
					bend *= .64
				if searching:
					bend = smoothstep(.04,.31,progress)*(1.-smoothstep(.504,.834,progress))
					if _busy_item.drawer:
						bend = smoothstep(.04,.31,progress)*(1.-smoothstep(.78,1.,progress))*clampf(1.45-_busy_item.grip_position().y,.52,1.12)
				_retarget_animator.set_locomotion(0.,bend*(.35 if _busy_item is InteractiveContainer and not searching else .88))
			elif _busy_item and _busy_item.is_in_group("bucket_controls"):
				_retarget_animator.set_locomotion(h_speed, .19 * _busy_item.pull)
			elif packing:
				_retarget_animator.set_locomotion(0.0, 1.0 - smoothstep(0.26, 0.56, progress))
			else:
				_retarget_animator.play_clip(_busy_clip, 0.14, 1.0)
		else:
			_retarget_animator.set_locomotion((minf(h_speed,1.72) if is_carrying_chair else h_speed) if h_speed > 0.15 else 0.0, _anim_crouch_target)

		var snack_weight := 0.
		if eating:
			snack_weight = smoothstep(.04,.266,progress)*(1.-smoothstep(.754 if _busy_item.snack_kind=="pizza" else .905,1.,progress))
		var overlay_cfg: Dictionary = {
			"jump_lift": jump.lift,
			"jump_bend": jump.bend if not is_busy else 0.,
			"crawl": hide_motion.crawl if hide_motion else 0.0,
			"stride": sin(hide_motion.stride) if hide_motion and hide_motion.moving else 0.0,
			"flashlight_blend": _flashlight_pose_blend,
			"holding_torch": _hand_flashlight != null and _hand_flashlight.visible,
			"held": is_being_carried and not _sitting_down,
			"working": _rescue_target != null and h_speed <= 0.5 and progress < .87,
			"work_wave": sin(progress * TAU * 3.0),
			"reach_height": -.08,
			"look_ahead": .61 if _laying or (_busy_item and _busy_item.is_in_group("remnants")) else 0.,
			"taunt": 1. if _action_anim_type == "taunt" and _action_anim_timer > 0. else 0.,
			"precise": character_id == InputRouter.CHAR_MAXIMO,
			"pack_progress": progress if packing else 0.0,
			"struggling": is_in_escape_qte,
			"carry_chair_blend": _carry_blend,
			"chair_weight": grasp,
			"head_pitch_add": .18*grasp*(1.-smoothstep(.36,.73,progress)) if lifting else (.1*sin(progress*PI) if searching else .0),
			"pickup": sin(progress*PI) if _small_pickup() and not eating else 0.,
			"pickup_height": (-.27+.48*smoothstep(.49,.88,progress)) if searching else (clampf(_busy_item.global_position.y-.65,-.6,.3) if _small_pickup() else 0.),
			"lid_reach": _busy_item.handle_weight(progress) if searching else 0.,
			"take_reach": smoothstep(.12,.42,progress)*(1.-smoothstep(.77,.98,progress)) if tuning else (smoothstep(.273,.522,progress)*(1.-smoothstep(.852,1.,progress)) if searching else snack_weight),
			"hyperfocus_blend": _hyperfocus_blend,
			"sketch_osc": sin(Time.get_ticks_msec() * 0.016),
			"show_page": 1.-smoothstep(.22,.68,_channel_timer) if _channel_type == "materials" else 0.,
			"head_yaw_add": .035*sin(_paralyze_shake_phase*.46) if is_paralyzed else (hide_motion.glance if hide_motion else 0.0),
			# Con mucho miedo (poco coraje) agita los brazos al correr.
			"panic_arms_blend": clampf((fear_level - 70.0) / 25.0, 0.0, 1.0) if (not is_carrying_chair and not is_hyperfocused and not is_captured and Vector2(velocity.x, velocity.z).length() > 1.0) else 0.0,
			"panic_wave": sin(Time.get_ticks_msec() * 0.02),
		}
		if _busy_item and _busy_item.is_in_group("stairs"):
			overlay_cfg.treads = _busy_item.foot_targets(self)
		elif is_on_floor() and not (jump.flight or hide_motion or is_captured or is_being_carried or _sitting_down):
			overlay_cfg.floor = {"at":global_position,"height":global_position.y,"normal":get_floor_normal()}
		if is_carrying_chair:
			# El torso compensa la carga al frenar y al cambiar de dirección.
			overlay_cfg.spine_lean_add = -.075*_carry_blend+.047*_load_lean.y
			overlay_cfg.head_pitch_add += .087*_carry_blend
		elif eating:
			var reach := smoothstep(.03, .19, progress) * (1. - smoothstep(.31, .48, progress))
			var straighten := smoothstep(.24, .49, progress) * (1. - smoothstep(.77, .98, progress))
			overlay_cfg.spine_lean_add = .23 * reach - .09 * straighten
			overlay_cfg.look_ahead = .86 * straighten
		if _busy_item is InteractiveEntry and not is_carrying_chair:
			overlay_cfg.contacts = _busy_item.hand_contacts(self,progress,"player")
		elif _busy_item and (_busy_item.is_in_group("team_lifts") or _busy_item.is_in_group("twin_handoffs") or _busy_item.is_in_group("rc_station")):
			_busy_item.pose(self,progress,overlay_cfg)
		elif _busy_item and _busy_item.is_in_group("team_chests"):
			overlay_cfg.contacts = _busy_item.supports(self,progress)
			var effort := sin(PI*progress)
			var pulling: bool = _busy_item.end.z<_busy_item.start.z
			overlay_cfg.spine_lean_add = (-.088 if pulling else .054)*effort
			overlay_cfg.head_pitch_add -= .096*effort
		elif _assembly:
			overlay_cfg.contacts = _assembly.contacts
		elif _busy_item is InteractiveRug:
			overlay_cfg.contacts = TrapContacts.rug(self,_busy_item,progress)
		elif _busy_item and _busy_item.is_in_group("remnants"):
			overlay_cfg.contacts = _busy_item.get("contacts")
		else:
			ObjectContacts.apply(self,overlay_cfg,progress,chair)
		_direct_attention(delta,overlay_cfg,h_speed)
		_retarget_animator.apply_overlay(delta, overlay_cfg)
		if _notebook_prop != null and is_instance_valid(_notebook_prop):
			_notebook_prop.visible = is_hyperfocused and not _manual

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
	var show_fl_pose: bool = is_flashlight_on and not is_paralyzed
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

	if _notebook_prop != null and is_instance_valid(_notebook_prop):
		_notebook_prop.visible = is_hyperfocused and not _manual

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
		if not is_being_carried:
			selection_ring.position.y = _ring_floor_y
	if _ring_mat != null:
		var ring_col: Color = Color("#f59e0b") if (is_captured or is_being_carried) else _accent_color
		_ring_mat.set_shader_parameter("tint",ring_col)


func _trigger_ability_1() -> void:
	if is_captured or is_hidden or (_ability1_cd > 0.0 and not _can_finish_lure) or is_hyperfocused:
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
			if _branch_a>=2:
				dmg *= 1.25
			var enrage_mult: float = float(_abilities_cfg.get("constantino_taunt_enrage_speed_mult", 1.2))
			var enrage_sec: float = float(_abilities_cfg.get("constantino_taunt_enrage_seconds", 4.0))
			if taunt_thief.apply_taunt_hit(dmg, enrage_mult, enrage_sec, self):
				_can_finish_lure = false
				_ability1_cd = float(_abilities_cfg.get("constantino_chamuyo_cooldown", 6.0)) * _cooldown_mult
				_set_sneaking_state(false)
				_play_taunt("ONOM_TAUNT", 1.32)
				if GameState != null:
					GameState.reward_twin(character_id, "burla_de_remate")
				if EventBus != null:
					EventBus.onomatopoeia_requested.emit("ONOM_TAUNT", global_position + Vector3(0.0, 1.5, 0.0), Color("#facc15"))
					EventBus.ability_state_changed.emit(character_id)
				return

		# El tropiezo dura menos que la recarga. Se puede rematar la
		# emboscada una vez, pero no volver a emitir el señuelo.
		if _ability1_cd > 0.:
			return
		_can_finish_lure = true
		_ability1_cd = float(_abilities_cfg.get("constantino_chamuyo_cooldown", 6.0)) * _cooldown_mult
		_play_taunt("ONOM_CHAMUYO", 1.05)
		if EventBus != null:
			var source := _walkie_target() if _branch_a>=3 else global_position
			_last_chamuyo_origin = Vector3(source.x, 0, source.z)
			EventBus.decoy_noise_emitted.emit(source, _base_chamuyo_radius, character_id)
			EventBus.onomatopoeia_requested.emit("ONOM_CHAMUYO", source + Vector3(0.0, 1.5, 0.0), Color("#f97316"))
			EventBus.practiced.emit("lure")
			EventBus.ability_state_changed.emit(character_id)


func _play_taunt(key: String, duration: float) -> void:
	# El gesto de lengua continúa un instante después de la frase y del manotazo.
	_play_action_anim("taunt", 0.65)
	_taunt_time = duration + .34
	speak_line(key, duration)


func _walkie_target() -> Vector3:
	var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
	if dog and dog.play.has_radio():
		return dog.play.transmit()
	# Proyectar el chamuyo hacia donde mira Constantino, hasta un punto
	# transitable. Si hay una trampa en esa dirección, usarla como señuelo.
	var director := get_tree().get_first_node_in_group("wave_director")
	if not director or not is_instance_valid(director.house):
		return global_position
	var forward := -visual_root.global_basis.z.slide(Vector3.UP).normalized()
	var aim := global_position+forward*4.
	var goal := aim
	var score := INF
	for trap: TrapBase in get_tree().get_nodes_in_group("floor_traps"):
		var delta_pos := trap.global_position-global_position
		if trap.is_queued_for_deletion() or delta_pos.length()>5.5 or delta_pos.dot(forward)<1.5:
			continue
		var error := trap.global_position.distance_to(aim)
		if error<2.4 and error<score:
			score = error
			goal = trap.global_position
	var route: PackedVector3Array = director.house.path(global_position,goal)
	if route.size()<3 or route.size()>15:
		return global_position
	return route[-1]


func _trigger_ability_2() -> void:
	if is_captured or _ability2_cd > 0.0:
		return

	if character_id == InputRouter.CHAR_MAXIMO:
		if is_hidden:
			return
		_cancel_hyperfocus()
		_play_action_anim("fart", 0.48)
		GameState.practice_comedy(character_id)
		EventBus.practiced.emit("comic")
		_ability2_cd = float(_abilities_cfg.get("maximo_nervous_fart_cooldown", 14.0))
		_spawn_gas_cloud(
			float(_abilities_cfg.get("maximo_nervous_fart_radius", 2.6)),
			float(_abilities_cfg.get("maximo_nervous_fart_duration", 3.0)),
			float(_abilities_cfg.get("maximo_nervous_fart_moral_damage", 20.0)),
			float(_abilities_cfg.get("maximo_nervous_fart_stun_seconds", 2.0))
		)
		if EventBus != null:
			speak_line("ONOM_FART_NERVOUS", .82)
			EventBus.onomatopoeia_requested.emit("ONOM_FART_NERVOUS", global_position + Vector3(0.0, 1.5, 0.0), Color("#4ade80"))
			EventBus.ability_state_changed.emit(character_id)
		return

	if character_id == InputRouter.CHAR_CONSTANTINO:
		if fart_charges <= 0:
			return
		if not GameState.tutorial_active:
			fart_charges -= 1
		GameState.practice_comedy(character_id)
		EventBus.practiced.emit("comic")
		_play_action_anim("fart", 0.48)
		_ability2_cd = float(_abilities_cfg.get("constantino_fart_cooldown", 10.0))
		if is_hidden:
			var sound_r: float = float(_abilities_cfg.get("constantino_fart_sound_radius", 5.5))
			var sound_dmg: float = float(_abilities_cfg.get("constantino_fart_sound_moral_damage", 15.0))
			var sound_stun: float = float(_abilities_cfg.get("constantino_fart_sound_stun_seconds", 3.0))
			var hit := false
			for node: Node in get_tree().get_nodes_in_group("enemies"):
				if node is ThiefNovato:
					var thief: ThiefNovato = node as ThiefNovato
					if Vector2(thief.global_position.x - global_position.x, thief.global_position.z - global_position.z).length() <= sound_r:
						if thief.apply_sound_confusion(sound_dmg, sound_stun):
							hit = true
			if hit and GameState.phase==GameState.PHASE_SIEGE:
				GameState.reward_twin(character_id,"comedic_skill")
			if EventBus != null:
				speak_line("ONOM_FART_SOUND", .68)
				EventBus.onomatopoeia_requested.emit("ONOM_FART_SOUND", global_position + Vector3(0.0, 1.5, 0.0), Color("#4ade80"))
				EventBus.ability_state_changed.emit(character_id)
		else:
			_spawn_gas_cloud(
				float(_abilities_cfg.get("constantino_fart_cloud_radius", 2.5)),
				float(_abilities_cfg.get("constantino_fart_cloud_duration", 5.0)),
				float(_abilities_cfg.get("constantino_fart_moral_damage", 25.0)),
				float(_abilities_cfg.get("constantino_fart_stun_seconds", 1.8))
			)
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_FART_CLOUD", global_position + Vector3(0.0, 1.5, 0.0), Color("#4ade80"))
				EventBus.ability_state_changed.emit(character_id)


func _start_hyperfocus(channel_type: String, duration: float, target: ThiefNovato, manual: InteractableBase = null) -> void:
	if is_instance_valid(_manual):
		_cancel_hyperfocus()
	is_hyperfocused = true
	_focus_warned = false
	_channel_type = channel_type
	_channel_timer = maxf(0.2, duration)
	_channel_target = target
	_manual = manual
	_set_trap_preview_visible(false)
	if hyperfocus_visual != null:
		hyperfocus_visual.visible = true
	_set_pencil_in_hand(not _manual)
	if EventBus != null:
		EventBus.ability_state_changed.emit(character_id)


func _cancel_hyperfocus() -> void:
	if not is_hyperfocused:
		return
	if is_instance_valid(_manual):
		_manual.cancel_use(self)
	_manual = null
	is_hyperfocused = false
	_channel_type = ""
	_channel_timer = 0.0
	_channel_target = null
	if hyperfocus_visual != null:
		hyperfocus_visual.visible = false
	_set_pencil_in_hand(false)
	if EventBus != null:
		EventBus.ability_state_changed.emit(character_id)


func _can_sketch(thief: ThiefNovato) -> bool:
	if not is_instance_valid(thief) or thief.is_fleeing() or thief.is_sketched:
		return false
	return _thief_in_view(thief)


func _thief_in_view(thief: ThiefNovato) -> bool:
	var offset := thief.global_position - global_position
	var dist := offset.length()
	if dist > float(_abilities_cfg.get("maximo_sketch_range", 7.2)) or -visual_root.global_basis.z.dot(offset.normalized()) < 0.35:
		return false
	# Al sacar el cuaderno se guarda la linterna. Constantino puede sostener la luz.
	var radius := float(_lighting_cfg.get("hyperfocus_vision_range", 1.05))
	if not is_hyperfocused:
		radius = lerpf(radius, float(_lighting_cfg.get("dark_vision_fill_range", 2.65)), dark_adaptation)
	if not GameState.power_on and not thief.torch_lit() and dist > radius and not thief.illuminated_by_twins():
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.85, thief.global_position + Vector3.UP, 1, [get_rid(), thief.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _listen_in_focus() -> void:
	if _branch_b<3 or _focus_warned or GameState.phase!=GameState.PHASE_SIEGE:
		return
	var near := 5.5
	var source: ThiefNovato
	for enemy: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if enemy==_channel_target or enemy.is_fleeing() or enemy.is_queued_for_deletion():
			continue
		var dist := enemy.global_position.distance_to(global_position)
		if dist<near:
			near = dist
			source = enemy
	if not source:
		return
	var director := get_tree().get_first_node_in_group("wave_director")
	if director and is_instance_valid(director.house):
		var room: Dictionary = director.house.room_at(source.global_position)
		if not room.is_empty():
			EventBus.approach_heard.emit(room.name)
			_focus_warned = true


func _process_hyperfocus(delta: float) -> void:
	if InputRouter.get_move_vector(character_id).length_squared() > 0.15:
		_cancel_hyperfocus()
		return

	if _channel_type=="workshop_manual":
		if not is_instance_valid(_manual) or not _manual.advance(self,delta):
			_cancel_hyperfocus()
			return
	else:
		velocity.x = move_toward(velocity.x, 0.0, _friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, _friction * delta)
		move_and_slide()

	if _channel_type == "sketch" and not _can_sketch(_channel_target):
		_cancel_hyperfocus()
		return
	_listen_in_focus()
	_channel_timer -= delta
	if _channel_timer > 0.0:
		return

	var done_type: String = _channel_type
	var target: ThiefNovato = _channel_target
	if done_type=="workshop_manual":
		_manual.finish_reading(self)
		_cancel_hyperfocus()
		return
	_cancel_hyperfocus()

	if done_type == "materials":
		var request := get_tree().get_first_node_in_group("twin_request")
		if request:
			request.finish_drawing()
		return
	var reveal_sec: float = float(_abilities_cfg.get("maximo_route_reveal_seconds", 9.0))
	if _branch_b>=1:
		reveal_sec *= 1.5
	if done_type == "sketch" and is_instance_valid(target) and not target.is_fleeing():
		var mult: float = float(_abilities_cfg.get("maximo_sketch_damage_bonus_mult", 1.25))
		if target.apply_sketch_mark(mult):
			if GameState != null:
				GameState.album.portrait(target.enemy_id)
				GameState.reward_twin(character_id,"retrato_del_chorro")
			if EventBus != null:
				EventBus.route_reveal_requested.emit(reveal_sec)
				_smile_time = 1.12
				speak_line("ONOM_SKETCH_DONE", 1.2)
				EventBus.onomatopoeia_requested.emit("ONOM_SKETCH_DONE", target.global_position + Vector3(0.0, 1.8, 0.0), Color("#38bdf8"))
		_ability1_cd = float(_abilities_cfg.get("maximo_notebook_cooldown", 8.0)) * _cooldown_mult
	else:
		_ability1_cd = float(_abilities_cfg.get("maximo_notebook_cooldown", 8.0)) * _cooldown_mult
		if EventBus != null:
			EventBus.route_reveal_requested.emit(reveal_sec)
			speak_line("ONOM_NOTEBOOK_SCAN", 1.16)
			EventBus.onomatopoeia_requested.emit("ONOM_NOTEBOOK_SCAN", global_position + Vector3(0.0, 1.6, 0.0), Color("#38bdf8"))
			EventBus.practiced.emit("plan")


func _spawn_gas_cloud(p_radius: float, p_duration: float, p_dmg: float, p_stun: float) -> void:
	var cloud_node: GasCloud = GAS_CLOUD_SCRIPT.new()
	cloud_node.setup(p_radius,p_duration,p_dmg,p_stun,character_id)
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
		if not _can_sketch(thief):
			continue
		var dist: float = Vector2(thief.global_position.x - global_position.x, thief.global_position.z - global_position.z).length()
		if dist <= max_range and dist < best_dist:
			best_dist = dist
			best = thief
	return best


func can_recover_with_taunt() -> bool:
	if character_id!=InputRouter.CHAR_CONSTANTINO or is_hidden or is_captured or is_being_carried or is_paralyzed or is_busy or (_ability1_cd>0. and not _can_finish_lure):
		return false
	var thief := _find_nearest_tauntable_thief(float(_abilities_cfg.get("constantino_taunt_range",6.8)))
	return thief!=null and thief._has_loot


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
		if dist > max_range or dist >= best_dist:
			continue
		var eye := Vector3.UP*1.1
		var ray := PhysicsRayQueryParameters3D.create(global_position+eye,thief.global_position+eye,1,[get_rid(),thief.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			best_dist = dist
			best = thief
	return best


func tunnel_vision() -> bool:
	return is_hyperfocused or (_watch!=null and GameState.phase==GameState.PHASE_SIEGE and _watch.alerted_by.is_empty())


func _on_tiimo_barked(at: Vector3,radius: float) -> void:
	if character_id!=InputRouter.CHAR_MAXIMO or not tunnel_vision() or global_position.distance_to(at)>radius or not _is_enemy_nearby(_partner_danger_radius):
		return
	if _watch:
		_watch.alerted_by = "tiimo"
	elif is_hyperfocused:
		_cancel_hyperfocus()


func restore_battery(amount: float) -> void:
	if amount <= 0.0:
		return
	battery_level = minf(_max_battery, battery_level + amount)
	_low_cycle = 0.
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
	_low_cycle = 0.
	dark_adaptation = 0.0
	together = false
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
	if GameState.phase in [GameState.PHASE_VICTORY,GameState.PHASE_DEFEAT]:
		return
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
		var rate := _battery_drain_rate
		if GameState.phase==GameState.PHASE_PREP:
			rate = 0. if GameState.preparation_locked() else _prep_drain_rate
		var drain := rate*delta*(.8 if _efficient_light else 1.)
		var before := battery_level
		battery_level = maxf(0.0, battery_level - drain)
		if before > _battery_low_threshold and battery_level <= _battery_low_threshold and battery_level > 0.:
			if is_controlled and GameState.phase == GameState.PHASE_SIEGE and GameState.act > 1:
				EventBus.onomatopoeia_requested.emit("ONOM_CELLS_LOW", global_position + Vector3.UP * 1.52, Color("#ffc85f"))
		if flashlight_spot != null:
			if battery_level <= 0.0:
				flashlight_spot.light_energy = _base_flashlight_energy
				if _beam_mat != null:
					_beam_mat.set_shader_parameter("intensity_mult", 1.0)
			elif battery_level <= _battery_low_threshold:
				# Dos bajones suaves y un intervalo estable. Sólo corre al usar la linterna.
				var fraction := battery_level / maxf(_battery_low_threshold, .01)
				_low_cycle = fmod(_low_cycle + delta / lerpf(2.1, 3.8, fraction), 1.)
				var dip := sin(PI * clampf(_low_cycle / .095, 0., 1.))
				dip += .68 * sin(PI * clampf((_low_cycle - .136) / .108, 0., 1.))
				var flicker := lerpf(.56, .95, fraction) * (1. - .59 * dip * dip)
				if _efficient_light:
					flicker = lerpf(flicker,1.,.7)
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

	if is_flashlight_on or GameState.power_on or _in_direct_beam():
		dark_adaptation = maxf(0.0, dark_adaptation - _dark_adaptation_reset_rate * delta)
	else:
		dark_adaptation = minf(1.0, dark_adaptation + (1.0 / _dark_adaptation_seconds) * delta)

	if dark_vision_fill != null:
		if is_controlled and not (is_captured or is_being_carried or is_hidden or GameState.power_on):
			var radius := float(_lighting_cfg.get("dark_vision_fill_range", 2.65))
			dark_vision_fill.omni_range = float(_lighting_cfg.get("hyperfocus_vision_range", 1.05)) if tunnel_vision() else radius
			dark_vision_fill.light_energy = _dark_fill_max_energy * smoothstep(0.18, 1.0, dark_adaptation)
		else:
			dark_vision_fill.light_energy = 0.0

	together = _has_company()
	if together or GameState.power_on:
		clear_fear_paralysis()
	if is_flashlight_on or GameState.power_on or together:
		var calm := _fear_decay_lit if is_flashlight_on or GameState.power_on else _fear_decay_sibling
		if together and is_hidden:
			calm += _co_hide_fear_calm_rate
		fear_level = maxf(0.0, fear_level - calm * delta)
	elif not is_captured:
		fear_level = minf(_fear_max, fear_level + _fear_gain_rate * delta)

	_hud_sync_timer += delta
	if _hud_sync_timer >= 0.25:
		_hud_sync_timer = 0.0
		if EventBus != null:
			EventBus.survival_state_changed.emit(character_id, battery_level, fear_level)


func _has_company() -> bool:
	if is_captured or is_being_carried:
		return false
	var sibling := _find_other_twin()
	if not sibling or sibling.is_captured or sibling.is_being_carried:
		return false
	if is_hidden and _active_hide_spot and _active_hide_spot == sibling.get_active_hide_spot():
		return true
	if global_position.distance_squared_to(sibling.global_position) > _fear_sibling_radius * _fear_sibling_radius:
		return false
	var eye := Vector3.UP * 1.18
	var ray := PhysicsRayQueryParameters3D.create(global_position+eye, sibling.global_position+eye, 1, [get_rid(),sibling.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _in_direct_beam() -> bool:
	for source in get_tree().get_nodes_in_group("twins") + get_tree().get_nodes_in_group("enemies"):
		if source == self or not (source is BaseCharacter or source is ThiefNovato):
			continue
		if _beam_reaches(source.flashlight_spot,source.get_rid(),global_position+Vector3.UP*.7):
			return true
	return false


func _has_assembly_light() -> bool:
	var helper := _find_other_twin()
	if not helper or not helper.is_flashlight_on or helper.battery_level <= 0. or not _laying:
		return false
	return _beam_reaches(helper.flashlight_spot,helper.get_rid(),_laying.global_position+Vector3.UP*.24)


func _beam_reaches(spot: SpotLight3D, source: RID, target: Vector3) -> bool:
	if not spot.is_visible_in_tree() or spot.light_energy < .15:
		return false
	var offset := target - spot.global_position
	if offset.length() > spot.spot_range*.65 or -spot.global_basis.z.dot(offset.normalized()) < cos(deg_to_rad(spot.spot_angle*.68)):
		return false
	var ray := PhysicsRayQueryParameters3D.create(spot.global_position,target,1,[get_rid(),source])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _find_other_twin() -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter and node != self:
			return node as BaseCharacter
	return null


func _on_progression_changed(_char_id: String) -> void:
	_apply_progression_bonuses()


func _on_phase_changed(phase: String) -> void:
	if phase==GameState.PHASE_CLEANUP and is_carrying_chair:
		cancel_timed_action()
		_drop_chair()
	if phase==GameState.PHASE_PREP:
		# Los segundos extra de las dificultades accesibles no cuestan más pilas.
		var budget := float(_survival_cfg.get("prep_battery_budget",20.))
		_prep_drain_rate = minf(_battery_drain_rate,budget/maxf(1.,GameState.preparation_seconds(GameState.act)))
	_refresh_control_indicator()


func _apply_progression_bonuses() -> void:
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	if prog == null or not prog.has_method("get_attribute_bonus"):
		return
	_branch_a = ProgressionManager.get_branch_tier(character_id,"a")
	_branch_b = ProgressionManager.get_branch_tier(character_id,"b")
	_efficient_light = character_id==InputRouter.CHAR_MAXIMO and _branch_b>=2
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
		if _branch_a>=1:
			_base_chamuyo_radius *= 1.2
		var aim_bonus: float = clampf(float(prog.call("get_attribute_bonus", character_id, "punteria")), 0.0, 0.6)
		_cooldown_mult = 1.0 - aim_bonus
