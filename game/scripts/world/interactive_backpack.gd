class_name InteractiveBackpack
extends InteractableBase
## Mochila escolar que amplía los 2 bolsillos iniciales hasta 5 espacios.

@export var visual_path: NodePath = NodePath("../Mesh")
@export var glow_mesh_path: NodePath = NodePath("../Glow")

var is_available: bool = true
var _visual: MeshInstance3D = null
var _glow: MeshInstance3D = null
var _wearer: BaseCharacter
var _rest: Transform3D


func _ready() -> void:
	super._ready()
	_visual = get_node_or_null(visual_path) as MeshInstance3D
	_glow = get_node_or_null(glow_mesh_path) as MeshInstance3D
	if _visual != null:
		_rest = _visual.transform
	reset_interactable()


func can_interact(actor: BaseCharacter) -> bool:
	return is_available and (_wearer == null or _wearer == actor) and not actor.has_backpack \
			and not actor.is_captured and not actor.is_hidden and not actor.is_carrying_chair


func get_busy_label() -> String:
	return "PROMPT_BUSY_BACKPACK"


func get_use_seconds(_actor: BaseCharacter) -> float:
	return float(ConfigLoader.get_gameplay_timings_config().get("backpack_equip_seconds", 1.5))


func update_use(actor: BaseCharacter, progress: float) -> void:
	_wearer = actor
	if _glow != null:
		_glow.visible = false
	if _visual == null:
		return
	var lift := smoothstep(0.24, 0.56, progress)
	var swing := smoothstep(0.50, 0.93, progress)
	var ground := _visual.get_parent_node_3d().global_transform * _rest
	var arc := Vector3(0.32 * sin(PI * swing), 0.57 + 0.19 * sin(PI * swing), lerpf(-0.34, 0.16, swing))
	var target := actor.visual_root.to_global(arc)
	if actor._backpack_prop != null:
		target = target.lerp(actor._backpack_prop.global_position, smoothstep(0.8, 1.0, progress))
	_visual.global_position = ground.origin.lerp(target, lift)
	_visual.rotation.y = lerp_angle(_rest.basis.get_euler().y, actor.visual_root.rotation.y, lift)
	_visual.rotation.z = -0.38 * sin(PI * swing)
	_visual.scale = _rest.basis.get_scale() * lerpf(1.0, 0.64, lift)


func cancel_use(actor: BaseCharacter) -> void:
	if actor == _wearer:
		_wearer = null
		if _visual != null:
			_visual.transform = _rest
		if _glow != null:
			_glow.visible = is_available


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
	cancel_use(_wearer)
	if _visual != null:
		_visual.visible = true
	if _glow != null:
		_glow.visible = true
