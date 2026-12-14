class_name InteractiveChair
extends InteractableBase
## Silla física del comedor que un gemelo puede levantar y usar para trabar la puerta o bloquear pasillos.

@export var chair_root_path: NodePath = NodePath("..")
@export var collision_shape_path: NodePath = NodePath("../Collision")

var is_available: bool = true
var _picker: BaseCharacter
var _rest: Transform3D
var _visual: Node3D
var _home: Transform3D
var _fall: Tween


func get_use_seconds(_actor: BaseCharacter) -> float:
	return 1.25


func get_busy_label() -> String:
	return "PROMPT_LIFT"


func update_use(actor: BaseCharacter, progress: float) -> void:
	if _picker == null:
		_picker = actor
		_visual = _chair_root.get_node("StyledVisual")
		_rest = _visual.transform
	if actor != _picker:
		return
	var lift := smoothstep(.38,.94,progress)
	var dest := actor.visual_root.global_transform * actor.chair_hold()
	_visual.global_transform = (_chair_root.global_transform * _rest).interpolate_with(dest,lift)
	# Primero acerca la silla al cuerpo y luego endereza el asiento.
	var pull := sin(PI*lift)
	var direction := actor.visual_root.global_basis.z
	_visual.global_position += direction*(.024*pull)
	_visual.global_position.y += pull*.045
	_visual.global_basis = Basis(actor.visual_root.global_basis.x.normalized(),-.124*pull)*_visual.global_basis


func cancel_use(actor: BaseCharacter) -> void:
	if actor == _picker:
		_visual.transform = _rest
		_picker = null


var _chair_root: Node3D = null
var _collision_shape: CollisionShape3D = null


func _ready() -> void:
	super._ready()
	_chair_root = get_node_or_null(chair_root_path) as Node3D
	_home = _chair_root.transform
	_collision_shape = get_node_or_null(collision_shape_path) as CollisionShape3D
	reset_interactable()


func can_interact(actor: BaseCharacter) -> bool:
	return is_available and (_picker == null or _picker == actor) and not actor.is_carrying_chair and not actor.is_hidden and not actor.is_captured


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_PICKUP_CHAIR")


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	if not actor.pickup_chair(self):
		return false

	is_available = false
	if _chair_root != null:
		_chair_root.visible = false
	if _collision_shape != null:
		_collision_shape.disabled = true
	if EventBus != null:
		EventBus.interactable_used.emit("chair", name, global_position)
	return true


# Al atraparlo, soltar el mismo objeto para que su hermano pueda volver a tomarlo.
func drop_from(actor: BaseCharacter) -> void:
	var source := actor.carried_chair_visual.global_transform
	var target := source.origin
	target.y = .425
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = _collision_shape.shape
	shape.collision_mask = 1
	shape.exclude = [actor.get_rid(),_chair_root.get_rid()]
	var space := actor.get_world_3d().direct_space_state
	var start := actor.global_position + Vector3.UP*.425
	for angle: float in [0.,PI*.5,-PI*.5,PI,.785,-.785]:
		var offset := -actor.visual_root.global_basis.z.rotated(Vector3.UP,angle)*.73
		var candidate := start + offset
		shape.transform = Transform3D(Basis.IDENTITY,candidate)
		if not space.intersect_shape(shape,1).is_empty():
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(start,candidate,1,shape.exclude)).is_empty():
			target = candidate
			break
	_chair_root.global_position = target
	_chair_root.show()
	_visual = _chair_root.get_node("StyledVisual")
	_rest = _visual.transform
	_visual.global_transform = source
	_fall = create_tween()
	_fall.tween_property(_visual,"transform",_rest,.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_fall.tween_callback(_land)


func _land() -> void:
	is_available = true
	_collision_shape.set_deferred("disabled",false)
	_fall = null


func reset_interactable() -> void:
	if _fall:
		_fall.kill()
		_fall = null
		_visual.transform = _rest
	_chair_root.transform = _home
	if is_instance_valid(_picker):
		cancel_use(_picker)
	is_available = true
	if _chair_root != null:
		_chair_root.visible = true
	if _collision_shape != null:
		_collision_shape.disabled = false
