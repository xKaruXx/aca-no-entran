extends Node3D
## Rig de cámara ortográfica isométrica ("casita de muñecas") con seguimiento 1P y encuadre dinámico 2P.

@export var target_paths: Array[NodePath] = []

@onready var camera: Camera3D = $Camera3D

var _targets: Array[BaseCharacter] = []
var _base_size: float = 14.0
var _min_size: float = 12.0
var _max_size: float = 19.0
var _coop_padding: float = 6.5
var _follow_smoothing: float = 7.0
var _size_smoothing: float = 5.0
var _is_ready: bool = false


func _ready() -> void:
	if not ConfigLoader.is_valid:
		push_error("[IsometricCameraRig] FAIL FAST: ConfigLoader no es valido.")
		return

	var cam_cfg: Dictionary = ConfigLoader.get_camera_config()
	if cam_cfg.is_empty():
		return

	_base_size = float(cam_cfg.get("size", 14.0))
	_min_size = float(cam_cfg.get("min_size", 12.0))
	_max_size = float(cam_cfg.get("max_size", 19.0))
	_coop_padding = float(cam_cfg.get("coop_padding", 6.5))
	_follow_smoothing = float(cam_cfg.get("follow_smoothing", 7.0))
	_size_smoothing = float(cam_cfg.get("size_smoothing", 5.0))

	var pitch_deg: float = float(cam_cfg.get("isometric_pitch_deg", -35.264))
	var yaw_deg: float = float(cam_cfg.get("isometric_yaw_deg", 45.0))
	var distance: float = float(cam_cfg.get("distance", 24.0))
	var proj_mode: String = str(cam_cfg.get("projection", "orthogonal")).to_lower()

	if camera == null:
		push_error("[IsometricCameraRig] FAIL FAST: Falta nodo hijo Camera3D.")
		return

	if proj_mode == "orthogonal":
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE

	camera.size = _base_size
	camera.near = 0.1
	camera.far = 120.0
	camera.current = true
	camera.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
	camera.position = camera.basis.z * distance

	_resolve_targets()
	var initial_focus: Vector3 = _compute_desired_focus()
	global_position = initial_focus
	_is_ready = true


func _physics_process(delta: float) -> void:
	if not _is_ready or camera == null:
		return
	if _targets.is_empty():
		_resolve_targets()
		if _targets.is_empty():
			return

	var desired_focus: Vector3 = _compute_desired_focus()
	var pos_alpha: float = 1.0 - exp(-_follow_smoothing * delta)
	global_position = global_position.lerp(desired_focus, pos_alpha)

	var desired_size: float = _compute_desired_size()
	var size_alpha: float = 1.0 - exp(-_size_smoothing * delta)
	camera.size = lerpf(camera.size, desired_size, size_alpha)


func _resolve_targets() -> void:
	_targets.clear()
	for path: NodePath in target_paths:
		var node: Node = get_node_or_null(path)
		if node is BaseCharacter:
			_targets.append(node as BaseCharacter)


func _compute_desired_focus() -> Vector3:
	if _targets.is_empty():
		return global_position

	if InputRouter.is_ready and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL:
		var sum_pos: Vector3 = Vector3.ZERO
		for target: BaseCharacter in _targets:
			sum_pos += target.global_position
		return sum_pos / float(_targets.size())

	var active_id: String = InputRouter.active_character_id if InputRouter.is_ready else InputRouter.CHAR_MAXIMO
	for target: BaseCharacter in _targets:
		if target.character_id == active_id:
			return target.global_position

	return _targets[0].global_position


func _compute_desired_size() -> float:
	if not InputRouter.is_ready or InputRouter.coop_mode != InputRouter.MODE_2P_LOCAL or _targets.size() < 2:
		return _base_size

	var min_pos: Vector3 = _targets[0].global_position
	var max_pos: Vector3 = _targets[0].global_position
	for i: int in range(1, _targets.size()):
		var p: Vector3 = _targets[i].global_position
		min_pos.x = minf(min_pos.x, p.x)
		min_pos.z = minf(min_pos.z, p.z)
		max_pos.x = maxf(max_pos.x, p.x)
		max_pos.z = maxf(max_pos.z, p.z)

	var span: float = min_pos.distance_to(max_pos)
	return clampf(span + _coop_padding, _min_size, _max_size)
