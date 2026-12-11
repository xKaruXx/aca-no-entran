class_name InteractiveRug
extends InteractableBase
## Alfombra corrediza del living: los chicos la arrugan y la dejan floja; el chorro que la pisa
## sale patinando (usa la trampa "alfombra", con la misma reacción que el detergente).
## Una vez por acto.

@export var rug_mesh_path: NodePath = NodePath("..")
@export var trap_local_offset: Vector3 = Vector3.ZERO

var _used: bool = false
var _rug: Node3D = null
var _rest_scale: Vector3 = Vector3.ONE
var _rest_pos: Vector3 = Vector3.ZERO
var _rest_rot: Vector3 = Vector3.ZERO


func _ready() -> void:
	super._ready()
	_rug = get_node_or_null(rug_mesh_path) as Node3D
	if _rug != null:
		_rest_scale = _rug.scale
		_rest_pos = _rug.position
		_rest_rot = _rug.rotation
	reset_interactable()


func can_interact(actor: BaseCharacter) -> bool:
	if _used or actor.is_captured or actor.is_hidden or actor.is_carrying_chair:
		return false
	return GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_RUG_BUNCH")


func get_use_seconds(_actor: BaseCharacter) -> float:
	return float(ConfigLoader.get_trap_config("alfombra").get("place_seconds", 1.8)) if ConfigLoader.is_valid else 1.8


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	var director: Node = get_tree().root.find_child("WaveDirector", true, false)
	if director == null or not director.has_method("place_pocket_trap"):
		return false
	var trap_pos: Vector3 = global_transform * trap_local_offset
	if not bool(director.call("place_pocket_trap", "alfombra", trap_pos, actor.character_id)):
		return false
	_used = true
	if _rug != null:
		# Queda arrugada: más corta, con lomo y un poco torcida.
		var tw: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_rug, "scale", Vector3(_rest_scale.x * 0.92, _rest_scale.y * 5.0, _rest_scale.z * 0.62), 0.35)
		tw.parallel().tween_property(_rug, "rotation", _rest_rot + Vector3(0.0, deg_to_rad(9.0), 0.0), 0.35)
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_RUG_PULL", actor.global_position + Vector3(0.0, 1.5, 0.0), Color("#f59e0b"))
		EventBus.interactable_used.emit("rug", name, global_position)
	return true


func reset_interactable() -> void:
	_used = false
	if _rug != null:
		_rug.scale = _rest_scale
		_rug.position = _rest_pos
		_rug.rotation = _rest_rot
