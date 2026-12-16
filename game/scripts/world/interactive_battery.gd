class_name InteractiveBattery
extends InteractableBase
## Pilas de emergencia sacadas del control remoto de la tele para recargar la linterna.

@export var glow_mesh_path: NodePath = NodePath("../Glow")

var _courier: TiimoDog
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


# La recarga que viaja en el estuche se descuenta del control al retirarla.
# El otro hermano todavía puede usar la que queda sobre la mesa.
func has_charge() -> bool:
	return _uses_remaining > 0 and pieces.available(null)


func reserve_for(dog: TiimoDog) -> bool:
	if not is_instance_valid(dog) or is_instance_valid(_courier) or not has_charge():
		return false
	_courier = dog
	_uses_remaining -= 1
	_sync_stock()
	return true


func is_reserved_for(dog: TiimoDog) -> bool:
	return is_instance_valid(dog) and dog == _courier


func release_for(dog: TiimoDog) -> void:
	if not is_reserved_for(dog):
		return
	_courier = null
	_uses_remaining += 1
	_sync_stock()


func deliver_to(dog: TiimoDog, receiver: BaseCharacter) -> bool:
	if not is_reserved_for(dog) or not is_instance_valid(receiver):
		return false
	var pouch := dog.play.courier.pouch
	if not receiver.is_receiving_cell(pouch) or not receiver.can_receive_cell(dog, pouch):
		return false
	_courier = null
	receiver.restore_battery(_restore_amount)
	EventBus.interactable_used.emit("battery", name, global_position)
	return true


func _sync_stock() -> void:
	# No soltar la pieza que otro jugador está levantando al devolver el estuche.
	if pieces.available(null):
		pieces.release(null, _uses_remaining)
	if _glow:
		_glow.visible = _uses_remaining > 0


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
	_courier = null
	_uses_remaining = _max_uses
	pieces.release(null,_uses_remaining)
	if _glow != null:
		_glow.visible = true


func get_use_seconds(_actor: BaseCharacter) -> float:
	return .76
