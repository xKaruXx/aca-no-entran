class_name InteractiveTiimoItem
extends InteractableBase
## Objeto de vínculo con Tiimo (pantufla de papá reutilizable o plato de galletitas limitado).

@export var item_type: String = "slipper"
@export var prompt_key: String = "PROMPT_TIIMO_SLIPPER"
@export var glow_mesh_path: NodePath

var _uses_remaining: int = -1
var _cooldown_remaining: float = 0.0
var _bond_gain: int = 50
var _max_uses: int = 2
var _cooldown_seconds: float = 8.0
var _glow_mesh: MeshInstance3D = null
var pieces := preload("res://scripts/world/pickup_pieces.gd").new()


func _ready() -> void:
	super._ready()
	if ConfigLoader.is_valid:
		var cfg: Dictionary = ConfigLoader.get_tiimo_config()
		if item_type == "biscuit":
			_bond_gain = int(cfg.get("biscuit_bond_gain", 60))
			_max_uses = int(cfg.get("biscuit_max_uses", 2))
		else:
			_bond_gain = int(cfg.get("slipper_bond_gain", 50))
			_cooldown_seconds = float(cfg.get("slipper_cooldown", 8.0))
	_glow_mesh = get_node_or_null(glow_mesh_path) as MeshInstance3D
	reset_interactable()


func _process(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)


func can_interact(actor: BaseCharacter) -> bool:
	if actor.is_captured or actor.is_hidden or not pieces.available(actor):
		return false
	if _cooldown_remaining > 0.0:
		return false
	if item_type == "biscuit" and _uses_remaining <= 0:
		return false
	return true


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr(prompt_key)


func update_use(actor: BaseCharacter, progress: float) -> void:
	pieces.update(actor,_uses_remaining,progress)


func cancel_use(actor: BaseCharacter) -> void:
	pieces.release(actor,_uses_remaining)


func interact(_actor: BaseCharacter) -> bool:
	if _cooldown_remaining > 0.0 or not pieces.available(_actor):
		return false
	if item_type == "biscuit":
		if _uses_remaining <= 0:
			return false
		_uses_remaining -= 1
		if _uses_remaining <= 0 and _glow_mesh != null:
			_glow_mesh.visible = false
	else:
		_cooldown_remaining = _cooldown_seconds
	pieces.release(null,_uses_remaining)

	if EventBus != null:
		EventBus.tiimo_lured.emit(global_position, _bond_gain, item_type)
	return true


func reset_interactable() -> void:
	_cooldown_remaining = 0.0
	_uses_remaining = _max_uses if item_type == "biscuit" else -1
	pieces.release(null,_uses_remaining)
	if _glow_mesh != null:
		_glow_mesh.visible = true


func get_use_seconds(_actor: BaseCharacter) -> float:
	return .76
