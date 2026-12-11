class_name InteractiveChair
extends InteractableBase
## Silla física del comedor que un gemelo puede levantar y usar para trabar la puerta o bloquear pasillos.

@export var chair_root_path: NodePath = NodePath("..")
@export var collision_shape_path: NodePath = NodePath("../Collision")

var is_available: bool = true

var _chair_root: Node3D = null
var _collision_shape: CollisionShape3D = null


func _ready() -> void:
	super._ready()
	_chair_root = get_node_or_null(chair_root_path) as Node3D
	_collision_shape = get_node_or_null(collision_shape_path) as CollisionShape3D
	reset_interactable()


func can_interact(actor: BaseCharacter) -> bool:
	return is_available and not actor.is_carrying_chair and not actor.is_hidden and not actor.is_captured


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_PICKUP_CHAIR")


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	if not actor.pickup_chair():
		return false

	is_available = false
	if _chair_root != null:
		_chair_root.visible = false
	if _collision_shape != null:
		_collision_shape.disabled = true
	if EventBus != null:
		EventBus.interactable_used.emit("chair", name, global_position)
	return true


func reset_interactable() -> void:
	is_available = true
	if _chair_root != null:
		_chair_root.visible = true
	if _collision_shape != null:
		_collision_shape.disabled = false
