class_name InteractiveRug
extends InteractableBase
## Alfombra corrediza del living: los chicos la arrugan y la dejan floja; el chorro que la pisa
## sale patinando (usa la trampa "alfombra", con la misma reacción que el detergente).
## Una vez por acto.

@export var rug_mesh_path: NodePath = NodePath("..")
@export var trap_local_offset: Vector3 = Vector3.ZERO

var _used: bool = false
var _compression := 0.
var _desired := 0.
var _height := PackedFloat32Array()
var _velocity := PackedFloat32Array()
var _settling := 0.
var _rug: Node3D = null
var _rest_scale: Vector3 = Vector3.ONE
var _rest_pos: Vector3 = Vector3.ZERO
var _rest_rot: Vector3 = Vector3.ZERO


func _ready() -> void:
	super._ready()
	_height.resize(33)
	_velocity.resize(33)
	add_to_group("folding_rug")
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


func get_use_seconds(actor: BaseCharacter) -> float:
	return actor.trap_place_seconds("alfombra")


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
	_desired = 1.
	_settling = 1.4
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_RUG_PULL", actor.global_position + Vector3(0.0, 1.5, 0.0), Color("#f59e0b"))
		EventBus.interactable_used.emit("rug", name, global_position)
	return true


func update_use(_actor: BaseCharacter, progress: float) -> void:
	_desired = smoothstep(.23,.94,progress)
	_settling = 1.2


func cancel_use(_actor: BaseCharacter) -> void:
	if not _used:
		_desired = 0.
		_settling = 1.2


func step_on(world: Vector3, last: bool) -> void:
	var index := clampi(roundi(16.+_rug.to_local(world).z*8.89),2,30)
	_velocity[index] = -3.9
	_velocity[index-2] = 1.9
	_velocity[index+2] = 2.2
	if last:
		_desired = .0
	_settling = 1.4


func _physics_process(delta: float) -> void:
	if _settling<=0. or GameState.is_notebook_open:
		return
	_settling -= delta
	var dt := minf(.025,delta)
	_compression = lerpf(_compression,_desired,1.-exp(-dt*13.))
	for i in range(1,32):
		var z := i-16.
		var ridge := .218*exp(-z*z*.18)+.103*exp(-pow(z+6.,2.)*.34)+.082*exp(-pow(z-5.,2.)*.29)
		var tension := _height[i-1]+_height[i+1]-2.*_height[i]
		_velocity[i] += (525.*tension+344.*(_compression*ridge-_height[i])-12.*_velocity[i])*dt
	for i in range(1,32):
		_height[i] = clampf(_height[i]+dt*_velocity[i],0.,.26)
	_rug.scale = _rest_scale * Vector3(1.,1.,1.-.12*_compression)
	_rug.rotation.y = _rest_rot.y+.034*_compression
	var mat := (_rug as MeshInstance3D).material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter("flexible",true)
		mat.set_shader_parameter("folds",_height)


func reset_interactable() -> void:
	_used = false
	_desired = 0.
	_compression = 0.
	_height.fill(0.)
	_velocity.fill(0.)
	_settling = .12
	if _rug != null:
		_rug.scale = _rest_scale
		_rug.position = _rest_pos
		_rug.rotation = _rest_rot
