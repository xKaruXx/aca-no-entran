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
var _door_default_pos: Vector3 = Vector3.ZERO
var _door_default_rot: Vector3 = Vector3.ZERO
var _marker_mat: StandardMaterial3D = null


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

	if _door_leaf != null:
		_door_default_pos = _door_leaf.position
		_door_default_rot = _door_leaf.rotation

	if _entry_marker != null:
		_marker_mat = StandardMaterial3D.new()
		_marker_mat.albedo_color = Color(0.96, 0.62, 0.12, 0.55)
		_marker_mat.emission_enabled = true
		_marker_mat.emission = Color(0.96, 0.62, 0.12, 1.0)
		_marker_mat.emission_energy_multiplier = 1.2
		_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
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
		_marker_mat.albedo_color.a = alpha


func get_outside_position() -> Vector3:
	return global_position + outside_offset


func get_inside_position() -> Vector3:
	return global_position + inside_offset


func can_interact(actor: BaseCharacter) -> bool:
	if actor.is_captured or actor.is_hidden:
		return false
	if is_door:
		return not is_open and not is_barricaded and actor.is_carrying_chair
	return not is_open and not is_latched


func get_prompt_text(_actor: BaseCharacter) -> String:
	if is_door:
		return tr("PROMPT_BARRICADE_DOOR")
	return tr("PROMPT_LATCH_WINDOW")


func get_use_seconds(_actor: BaseCharacter) -> float:
	var timings: Dictionary = ConfigLoader.get_gameplay_timings_config() if ConfigLoader.is_valid else {}
	if is_door:
		return float(timings.get("door_barricade_seconds", 1.6))
	return float(timings.get("window_latch_seconds", 1.0))


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false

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


func advance_breach(thief: ThiefNovato, delta: float) -> bool:
	if is_open:
		return true

	var b_mult: float = thief.breach_speed_mult if thief != null else 1.0
	var m_mult: float = thief.barricade_moral_mult if thief != null else 1.0
	_shake_phase += delta * 28.0 * clampf(b_mult, 1.0, 2.2)
	_knock_timer += delta * clampf(b_mult, 1.0, 2.0)

	if is_barricaded:
		barricade_remaining = maxf(0.0, barricade_remaining - delta * b_mult)
		if _door_leaf != null:
			_door_leaf.position.x = _door_default_pos.x + sin(_shake_phase) * 0.04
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
			if _door_leaf != null:
				_door_leaf.position = _door_default_pos
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_CRACK", get_prompt_world_pos(), Color("#ef4444"))
		return false

	if is_latched:
		latch_remaining = maxf(0.0, latch_remaining - delta * b_mult)
		if _glass_mesh != null:
			_glass_mesh.position.x = sin(_shake_phase) * 0.03
		if _knock_timer >= 1.35:
			_knock_timer = 0.0
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_KNOCK", get_prompt_world_pos(), Color("#93c5fd"))
		if latch_remaining <= 0.0:
			is_latched = false
			if _glass_mesh != null:
				_glass_mesh.position.x = 0.0
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_CRACK", get_prompt_world_pos(), Color("#ef4444"))
		return false

	open_progress += delta * b_mult
	if _door_leaf != null:
		_door_leaf.position.x = _door_default_pos.x + sin(_shake_phase * 0.8) * 0.025
	if _glass_mesh != null:
		_glass_mesh.position.x = sin(_shake_phase * 0.8) * 0.02

	if open_progress >= _entry_open_seconds:
		is_open = true
		if _door_leaf != null:
			_door_leaf.position = _door_default_pos + Vector3(-0.55, 0.0, 0.58)
			_door_leaf.rotation.y = deg_to_rad(82.0)
		if _glass_mesh != null:
			_glass_mesh.visible = false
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

	if _door_leaf != null:
		_door_leaf.position = _door_default_pos
		_door_leaf.rotation = _door_default_rot
	if _glass_mesh != null:
		_glass_mesh.visible = true
		_glass_mesh.position.x = 0.0
	if _barricade_visual != null:
		_barricade_visual.visible = false
	if _collision_shape != null:
		_collision_shape.disabled = false
