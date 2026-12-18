extends InteractableBase
## Cada puesto tiene su propia postura. El montaje, la reserva y el único
## gasto de detergente pertenecen a la manguera que comparten los dos.
var is_tap := false
var _hose: Node3D


func _ready() -> void:
	super._ready()
	_hose = get_parent()
	name = "Canilla" if is_tap else "Lanza"
	add_to_group("hose_controls")
	interact_radius = 1.12
	prompt_offset = Vector3.UP * 1.24


func reset_interactable() -> void:
	if not is_tap:
		_hose.reset_hose()


func can_interact(actor: BaseCharacter) -> bool:
	if GameState.phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]:
		return false
	if actor.is_captured or actor.is_being_carried or actor.is_hidden or actor.is_paralyzed or actor.is_carrying_chair:
		return false
	var at := to_local(actor.global_position)
	if at.x < .10 or absf(at.y) > .14 or at.length_squared() > interact_radius * interact_radius:
		return false
	return _hose.available(self,actor)


func get_prompt_text(actor: BaseCharacter) -> String:
	return tr(_hose.prompt(self,actor))


func get_busy_label() -> String:
	return "BUSY_HOSE_TAP" if is_tap else "BUSY_HOSE_TIE"


func get_use_seconds(actor: BaseCharacter) -> float:
	if not _hose.can_work(self,actor):
		return 0.
	var careful := actor.character_id == InputRouter.CHAR_MAXIMO
	if is_tap:
		return 1.56 if careful else 1.32
	return 1.84 if careful else 1.48


func use_stance() -> Vector3:
	return to_global(Vector3(.54,0,0))


func grip_position() -> Vector3:
	return _hose.art.grip_position(is_tap)


func brace_position() -> Vector3:
	return _hose.art.brace_position(is_tap)


func update_use(actor: BaseCharacter, progress: float) -> void:
	_hose.adjust(self,actor,progress)


func cancel_use(actor: BaseCharacter) -> void:
	_hose.release(actor)


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor) or actor.global_position.distance_to(use_stance()) > .18:
		return false
	return _hose.finish(self,actor)
