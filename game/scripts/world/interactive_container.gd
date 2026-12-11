class_name InteractiveContainer
extends InteractableBase
## Mueble revisable (aparador/biblioteca) que otorga trampas extra al buscar con E.

@export var reward_trap_id: String = "bolitas"
@export var reward_amount: int = 2
@export var prompt_key: String = "PROMPT_SEARCH_SIDEBOARD"
@export var onom_key: String = "ONOM_FOUND_BOLITAS"
@export var glow_mesh_path: NodePath

var is_searched: bool = false
var _glow_mesh: MeshInstance3D = null


func _ready() -> void:
	super._ready()
	_glow_mesh = get_node_or_null(glow_mesh_path) as MeshInstance3D
	reset_interactable()


func can_interact(actor: BaseCharacter) -> bool:
	return not is_searched and not actor.is_captured and not actor.is_hidden


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr(prompt_key)


func interact(actor: BaseCharacter) -> bool:
	if is_searched:
		return false
	var added: int = actor.add_pocket_item(reward_trap_id, reward_amount)
	if added <= 0:
		return false
	is_searched = true
	if _glow_mesh != null:
		_glow_mesh.visible = false
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit(onom_key, get_prompt_world_pos(), Color("#38bdf8"))
		EventBus.interactable_used.emit("container", name, global_position)
	return true


func reset_interactable() -> void:
	is_searched = false
	if _glow_mesh != null:
		_glow_mesh.visible = true
