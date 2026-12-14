class_name InteractiveBattery
extends InteractableBase
## Pilas de emergencia sacadas del control remoto de la tele para recargar la linterna.

@export var glow_mesh_path: NodePath = NodePath("../Glow")

var _uses_remaining: int = 2
var _max_uses: int = 2
var _restore_amount: float = 65.0
var _glow: MeshInstance3D = null
var pieces := preload("res://scripts/world/pickup_pieces.gd").new()


func _ready() -> void:
	super._ready()
	if ConfigLoader.is_valid:
		var surv: Dictionary = ConfigLoader.get_survival_config()
		_restore_amount = float(surv.get("battery_pickup_restore", 65.0))
		_max_uses = int(surv.get("battery_pickup_max_uses", 2))
	_glow = get_node_or_null(glow_mesh_path) as MeshInstance3D
	reset_interactable()


func can_interact(actor: BaseCharacter) -> bool:
	return pieces.available(actor) and _uses_remaining > 0 and actor.battery_level < 98.0 and not actor.is_captured and not actor.is_hidden


func update_use(actor: BaseCharacter, progress: float) -> void:
	pieces.update(actor,_uses_remaining,progress)


func cancel_use(actor: BaseCharacter) -> void:
	pieces.release(actor,_uses_remaining)


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_TAKE_BATTERY")


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	_uses_remaining -= 1
	pieces.release(null,_uses_remaining)
	actor.restore_battery(_restore_amount)
	if _uses_remaining <= 0 and _glow != null:
		_glow.visible = false
	if EventBus != null:
		EventBus.interactable_used.emit("battery", name, global_position)
	return true


func reset_interactable() -> void:
	_uses_remaining = _max_uses
	pieces.release(null,_uses_remaining)
	if _glow != null:
		_glow.visible = true


func get_use_seconds(_actor: BaseCharacter) -> float:
	return .76
