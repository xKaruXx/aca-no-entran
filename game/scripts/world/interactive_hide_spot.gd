class_name InteractiveHideSpot
extends InteractableBase
## Escondite interactivo (detrás del sillón o debajo de la mesa) que vuelve invisible al gemelo.

@export var hide_offset: Vector3 = Vector3(0.0, 0.0, 0.95)
@export var prompt_key: String = "PROMPT_HIDE_SOFA"


func can_interact(actor: BaseCharacter) -> bool:
	if actor.is_captured:
		return false
	if actor.is_hidden:
		return actor.get_active_hide_spot() == self
	return not actor.is_carrying_chair


func get_prompt_text(actor: BaseCharacter) -> String:
	if actor.is_hidden:
		return tr("PROMPT_EXIT_HIDE")
	return tr(prompt_key)


func get_hide_position_for(actor: BaseCharacter) -> Vector3:
	var offset_x: float = -0.42 if actor.character_id == InputRouter.CHAR_MAXIMO else 0.42
	return global_position + hide_offset + Vector3(offset_x, 0.0, 0.0)


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	if actor.is_hidden:
		actor.exit_hide_spot()
	else:
		actor.enter_hide_spot(self, get_hide_position_for(actor))
		if EventBus != null:
			EventBus.interactable_used.emit("hide_enter", name, global_position)
	return true
