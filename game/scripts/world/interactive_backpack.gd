class_name InteractiveBackpack
extends InteractableBase
## Mochila escolar que amplía los 2 bolsillos iniciales hasta 5 espacios.

@export var visual_path: NodePath = NodePath("../Mesh")
@export var glow_mesh_path: NodePath = NodePath("../Glow")

var is_available: bool = true
var _visual: MeshInstance3D = null
var _glow: MeshInstance3D = null


func _ready() -> void:
	super._ready()
	_visual = get_node_or_null(visual_path) as MeshInstance3D
	_glow = get_node_or_null(glow_mesh_path) as MeshInstance3D
	reset_interactable()


func can_interact(actor: BaseCharacter) -> bool:
	return is_available and not actor.has_backpack and not actor.is_captured and not actor.is_hidden


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_PICKUP_BACKPACK")


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	if not actor.equip_backpack():
		return false
	is_available = false
	if _visual != null:
		_visual.visible = false
	if _glow != null:
		_glow.visible = false
	if EventBus != null:
		EventBus.interactable_used.emit("backpack", name, global_position)
	return true


func reset_interactable() -> void:
	is_available = true
	if _visual != null:
		_visual.visible = true
	if _glow != null:
		_glow.visible = true
