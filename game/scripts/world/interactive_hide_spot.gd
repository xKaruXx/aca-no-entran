class_name InteractiveHideSpot
extends InteractableBase
## Las esquinas de la mesa permiten esconderse aunque estén las cuatro sillas.

@export var table := false
@export var prompt_key: String = "PROMPT_HIDE_SOFA"


func can_interact(actor: BaseCharacter) -> bool:
	if actor.is_captured:
		return false
	if actor.is_hidden:
		return actor.get_active_hide_spot() == self
	return not actor.is_carrying_chair


func table_snack(actor: BaseCharacter) -> InteractiveSnack:
	if not table or actor.is_hidden: return null
	for child in get_parent().get_children():
		if child is InteractiveSnack and child.can_interact(actor) and child.approach_distance(actor) < child.interact_radius:
			return child
	return null


func get_prompt_text(actor: BaseCharacter) -> String:
	if actor.is_hidden:
		return tr("PROMPT_EXIT_HIDE")
	var snack := table_snack(actor)
	if snack:
		return tr("TABLE_PIZZA" if snack.snack_kind=="pizza" else "TABLE_SODA")
	return tr(prompt_key)


func under_table() -> bool:
	return table


func approach_distance(actor: BaseCharacter) -> float:
	var p := actor.global_position - global_position
	if not under_table():
		return Vector2(p.x, p.z).length()
	# Dejar el centro de cada lado disponible para tomar la silla.
	if absf(p.x) > 0.38 and absf(p.x) < 1.32 and absf(p.z) >= 0.74 and absf(p.z) <= 1.58:
		return 0.12
	return INF


func _process(delta: float) -> void:
	if not under_table():
		return
	var amount := 0.0
	for twin in get_tree().get_nodes_in_group("twins"):
		if twin.get_active_hide_spot() == self:
			amount = maxf(amount, twin.hide_motion.crawl)
	var top := get_parent().get_node_or_null("StyledVisual")
	if top != null:
		for mesh in top.get_children():
			if mesh is MeshInstance3D and not mesh.name.begins_with("Leg"):
				mesh.transparency = move_toward(mesh.transparency, amount * 0.72, delta * 3.0)


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	if actor.is_hidden:
		actor.exit_hide_spot()
	else:
		actor.enter_hide_spot(self)
	return true
