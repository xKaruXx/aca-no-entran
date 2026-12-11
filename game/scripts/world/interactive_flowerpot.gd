class_name InteractiveFlowerpot
extends InteractableBase
## Gag del Acto 1: si un ladrón resbala o tropieza cerca de la maceta vacía, la vuelca con ¡CRASH! y pierde Moral extra.

@export var pot_root_path: NodePath = NodePath("..")

var _tipped: bool = false
var _crash_damage: float = 35.0
var _crash_radius: float = 1.45
var _pot_root: Node3D = null


func _ready() -> void:
	super._ready()
	if ConfigLoader.is_valid:
		var cfg: Dictionary = ConfigLoader.get_act1_wave_config()
		_crash_damage = float(cfg.get("flowerpot_crash_damage", 35.0))
		_crash_radius = float(cfg.get("flowerpot_crash_radius", 1.45))
	_pot_root = get_node_or_null(pot_root_path) as Node3D
	reset_interactable()


func _physics_process(_delta: float) -> void:
	if _tipped:
		return
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is ThiefNovato):
			continue
		var thief: ThiefNovato = node as ThiefNovato
		if thief.state != ThiefNovato.State.TRAPPED_STUN and thief.state != ThiefNovato.State.TRAPPED_SLIP:
			continue
		var dist_xz: float = Vector2(thief.global_position.x - global_position.x, thief.global_position.z - global_position.z).length()
		if dist_xz <= _crash_radius:
			_trigger_crash(thief)
			break


func _trigger_crash(thief: ThiefNovato) -> void:
	_tipped = true
	if _pot_root != null:
		_pot_root.rotation_degrees.z = 78.0
	thief.apply_environmental_moral_damage(_crash_damage)
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_CRASH", get_prompt_world_pos(), Color("#fb923c"))


func reset_interactable() -> void:
	_tipped = false
	if _pot_root != null:
		_pot_root.rotation_degrees = Vector3.ZERO
