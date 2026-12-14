class_name InteractableBase
extends Node3D
## Clase base para objetos interactivos del entorno (puertas, sillas, muebles, escondites, TV).

@export var interact_radius: float = 1.85
@export var prompt_offset: Vector3 = Vector3(0.0, 1.5, 0.0)


func _ready() -> void:
	add_to_group("interactables")
	if ConfigLoader.is_valid:
		var wave_cfg: Dictionary = ConfigLoader.get_act1_wave_config()
		if interact_radius <= 0.0:
			interact_radius = float(wave_cfg.get("interact_range", 1.85))


func can_interact(_actor: BaseCharacter) -> bool:
	return false


func get_prompt_text(_actor: BaseCharacter) -> String:
	return ""


func interact(_actor: BaseCharacter) -> bool:
	return false


## Segundos que el personaje queda quieto haciendo la acción antes de que se ejecute interact().
## 0 = instantáneo.
func get_use_seconds(_actor: BaseCharacter) -> float:
	return 0.0


func get_busy_label() -> String:
	return "PROMPT_BUSY_ACTION"


func update_use(_actor: BaseCharacter, _progress: float) -> void:
	pass


func cancel_use(_actor: BaseCharacter) -> void:
	pass


func get_prompt_world_pos() -> Vector3:
	return global_position + prompt_offset


func reset_interactable() -> void:
	pass
