class_name InteractiveEntry
extends InteractableBase
## Entrada interactiva (Puerta Principal o Ventanal) que puede trabarse y ser forzada desde afuera.

@export var entry_id: String = "front_door"
@export var is_door: bool = true
@export var outside_offset: Vector3 = Vector3(0.0, 0.0, -1.05)
@export var inside_offset: Vector3 = Vector3(0.0, 0.0, 1.15)
@export var door_leaf_path: NodePath
@export var collision_shape_path: NodePath
@export var barricade_visual_path: NodePath
@export var entry_marker_path: NodePath
@export var glass_mesh_path: NodePath
@export var glass_right_path: NodePath

var is_barricaded: bool = false
var is_latched: bool = false
var is_open: bool = false
var barricade_remaining: float = 0.0
var latch_remaining: float = 0.0
var open_progress: float = 0.0

var _entry_open_seconds: float = 2.4
var _barricade_block_seconds: float = 7.5
var _barricade_moral_damage: float = 40.0
var _window_latch_seconds: float = 4.5
var _knock_timer: float = 0.0
var _shake_phase: float = 0.0
var _pulse_phase: float = 0.0

var _door_leaf: MeshInstance3D = null
var _collision_shape: CollisionShape3D = null
var _barricade_visual: Node3D = null
var _entry_marker: MeshInstance3D = null
var _glass_mesh: MeshInstance3D = null
var _glass_right: MeshInstance3D
var _user: BaseCharacter
var _closing := false
var _passenger: ThiefNovato
var _marker_mat: ShaderMaterial = null


func _ready() -> void:
	super._ready()
	add_to_group("entries")

	if ConfigLoader.is_valid:
		var cfg: Dictionary = ConfigLoader.get_act1_wave_config()
		_entry_open_seconds = float(cfg.get("entry_open_seconds", 2.4))
		_barricade_block_seconds = float(cfg.get("barricade_block_seconds", 7.5))
		_barricade_moral_damage = float(cfg.get("barricade_moral_damage", 40.0))
		_window_latch_seconds = float(cfg.get("window_latch_seconds", 4.5))

	_door_leaf = get_node_or_null(door_leaf_path) as MeshInstance3D
	_collision_shape = get_node_or_null(collision_shape_path) as CollisionShape3D
	_barricade_visual = get_node_or_null(barricade_visual_path) as Node3D
	_entry_marker = get_node_or_null(entry_marker_path) as MeshInstance3D
	_glass_mesh = get_node_or_null(glass_mesh_path) as MeshInstance3D

	_glass_right = get_node_or_null(glass_right_path) as MeshInstance3D

	if _entry_marker != null:
		_marker_mat = ShaderMaterial.new()
		_marker_mat.shader = preload("res://shaders/chalk_mark.gdshader")
		_marker_mat.set_shader_parameter("kind",2)
		var plane := PlaneMesh.new()
		plane.size = Vector2(.99,.84)
		_entry_marker.mesh = plane
		_entry_marker.position.y = .046
		_entry_marker.material_override = _marker_mat

	reset_interactable()


func _process(delta: float) -> void:
	if _entry_marker == null:
		return
	var show_marker: bool = GameState.is_ready and GameState.phase == GameState.PHASE_PREP
	_entry_marker.visible = show_marker
	if show_marker and _marker_mat != null:
		_pulse_phase += delta * 4.0
		var alpha: float = 0.35 + 0.3 * (0.5 + 0.5 * sin(_pulse_phase))
		_marker_mat.set_shader_parameter("opacity",alpha+.2)


func get_outside_position() -> Vector3:
	return global_position + outside_offset


func get_inside_position() -> Vector3:
	return global_position + inside_offset


func _swing(leaf: MeshInstance3D, hinge: float, angle: float) -> void:
	var radius := leaf.mesh.get_aabb().size.x * 0.5 * hinge
	leaf.rotation.y = angle
	leaf.position.x = (0.0 if is_door else radius) + radius * (1.0 - cos(angle))
	leaf.position.z = radius * sin(angle)


func _pose(amount: float) -> void:
	if _door_leaf != null:
		_swing(_door_leaf, -1.0, -PI * 0.5 * amount)
	if _glass_mesh != null and _glass_right != null:
		_swing(_glass_mesh, -1.0, 1.46 * amount)
		_swing(_glass_right, 1.0, -1.46 * amount)


func start_passage(thief: ThiefNovato) -> bool:
	if not is_open or _closing or is_instance_valid(_passenger):
		return false
	_passenger = thief
	return true


func end_passage(thief: ThiefNovato) -> void:
	if _passenger == thief:
		_passenger = null


func _threshold_clear(actor: BaseCharacter) -> bool:
	if is_instance_valid(_passenger):
		return false
	for body in get_tree().get_nodes_in_group("twins") + get_tree().get_nodes_in_group("enemies"):
		# El que cierra se aparta del barrido antes de tirar de la hoja.
		if body == actor and (not is_door or absf(to_local(actor.global_position).z) > 0.32):
			continue
		var pos := to_local((body as Node3D).global_position)
		if absf(pos.z) < 0.51 and absf(pos.x) < (0.94 if is_door else 1.94):
			return false
	return true


func get_busy_label() -> String:
	return "PROMPT_BUSY_CLOSE" if is_open else super.get_busy_label()


func door_stance(progress: float) -> Vector3:
	# Acompaña el extremo libre desde el lado del living, fuera del arco de la puerta.
	var angle := lerpf(1.36, 0.32, smoothstep(0.18, 0.88, progress))
	return to_global(Vector3(-0.65 + cos(angle) * 1.58, 0, sin(angle) * 1.58))


func handle_position() -> Vector3:
	return _door_leaf.to_global(Vector3(0.48, -0.10, 0.09))


func update_use(actor: BaseCharacter, progress: float) -> void:
	if _user == null:
		_user = actor
		_closing = is_open
	if _closing:
		_pose(1.0 - smoothstep(0.28, 0.98, progress))


func cancel_use(actor: BaseCharacter) -> void:
	if _user == actor:
		_user = null
		if _closing:
			_pose(1.0 if is_open else 0.0)
		_closing = false


func can_interact(actor: BaseCharacter) -> bool:
	if actor.is_captured or actor.is_hidden or (_user != null and _user != actor):
		return false
	if _user == actor and _closing != is_open:
		return false
	if is_open:
		return _threshold_clear(actor)
	if open_progress > _entry_open_seconds * 0.5:
		return false
	if is_door:
		return not is_open and not is_barricaded and actor.is_carrying_chair
	return not is_open and not is_latched


func get_prompt_text(_actor: BaseCharacter) -> String:
	if is_open:
		return tr("PROMPT_CLOSE_DOOR" if is_door else "PROMPT_CLOSE_WINDOW")
	if is_door:
		return tr("PROMPT_BARRICADE_DOOR")
	return tr("PROMPT_LATCH_WINDOW")


func get_use_seconds(_actor: BaseCharacter) -> float:
	var timings: Dictionary = ConfigLoader.get_gameplay_timings_config() if ConfigLoader.is_valid else {}
	if is_open:
		return float(timings.get("entry_close_seconds", 1.1))
	if is_door:
		return float(timings.get("door_barricade_seconds", 1.6))
	return float(timings.get("window_latch_seconds", 1.0))


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false

	if is_open:
		reset_interactable()
		EventBus.interactable_used.emit("door_close" if is_door else "window_close", entry_id, global_position)
		return true

	_pose(0.0)
	if is_door:
		if not actor.consume_carried_chair():
			return false
		is_barricaded = true
		barricade_remaining = _barricade_block_seconds
		open_progress = 0.0
		if _barricade_visual != null:
			_barricade_visual.visible = true
		if EventBus != null:
			EventBus.onomatopoeia_requested.emit("ONOM_BOING", get_prompt_world_pos(), Color("#f59e0b"))
			EventBus.interactable_used.emit("door_barricade", entry_id, global_position)
		return true

	is_latched = true
	latch_remaining = _window_latch_seconds
	open_progress = 0.0
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_BOING", get_prompt_world_pos(), Color("#38bdf8"))
		EventBus.interactable_used.emit("window_latch", entry_id, global_position)
	return true


func opening_fraction() -> float:
	return clampf(open_progress / maxf(0.01, _entry_open_seconds), 0.0, 1.0)


func advance_breach(thief: ThiefNovato, delta: float) -> bool:
	if is_open:
		return not _closing

	var b_mult: float = thief.breach_speed_mult if thief != null else 1.0
	var m_mult: float = thief.barricade_moral_mult if thief != null else 1.0
	_shake_phase += delta * 28.0 * clampf(b_mult, 1.0, 2.2)
	_knock_timer += delta * clampf(b_mult, 1.0, 2.0)

	if is_barricaded:
		barricade_remaining = maxf(0.0, barricade_remaining - delta * b_mult)
		_pose(absf(sin(_shake_phase)) * 0.018)
		if _knock_timer >= 1.35:
			_knock_timer = 0.0
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_KNOCK", get_prompt_world_pos(), Color("#fbbf24"))

		var dps: float = _barricade_moral_damage / maxf(0.1, _barricade_block_seconds)
		thief.apply_environmental_moral_damage(dps * delta * m_mult)

		if barricade_remaining <= 0.0:
			is_barricaded = false
			if _barricade_visual != null:
				_barricade_visual.visible = false
			_pose(0.0)
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_CRACK", get_prompt_world_pos(), Color("#ef4444"))
		return false

	if is_latched:
		latch_remaining = maxf(0.0, latch_remaining - delta * b_mult)
		_pose(absf(sin(_shake_phase)) * 0.015)
		if _knock_timer >= 1.35:
			_knock_timer = 0.0
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_KNOCK", get_prompt_world_pos(), Color("#93c5fd"))
		if latch_remaining <= 0.0:
			is_latched = false
			_pose(0.0)
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_CRACK", get_prompt_world_pos(), Color("#ef4444"))
		return false

	open_progress += delta * b_mult
	var swing := smoothstep(0.5 * _entry_open_seconds, _entry_open_seconds, open_progress)
	_pose(swing + (1.0 - swing) * absf(sin(_shake_phase * 0.6)) * 0.012)
	if open_progress >= _entry_open_seconds:
		is_open = true
		if _collision_shape != null:
			_collision_shape.disabled = true
		return true

	return false


func reset_interactable() -> void:
	is_barricaded = false
	is_latched = false
	is_open = false
	barricade_remaining = 0.0
	latch_remaining = 0.0
	open_progress = 0.0
	_knock_timer = 0.0

	_user = null
	_passenger = null
	_closing = false
	_pose(0.0)
	if _barricade_visual != null:
		_barricade_visual.visible = false
	if _collision_shape != null:
		_collision_shape.disabled = false
