extends Node3D
## Rig de cámara ortográfica isométrica ("casita de muñecas") con seguimiento 1P y encuadre dinámico 2P.

@export var target_paths: Array[NodePath] = []

@onready var camera: Camera3D = $Camera3D

var _targets: Array[BaseCharacter] = []
var _panes: Array[TextureRect] = []
var _left_camera: Camera3D
var _other_camera: Camera3D
var _split := false
var _covered := false
var _was_disabled := false
var _base_size: float = 14.0
var _min_size: float = 12.0
var _max_size: float = 19.0
var _coop_padding: float = 6.5
var _follow_smoothing: float = 7.0
var _size_smoothing: float = 5.0
var _is_ready: bool = false


func _focus_for(twin: BaseCharacter) -> Vector3:
	if twin._busy_item and twin._busy_item.is_in_group("rc_station") and twin._busy_item.driving():
		return twin._busy_item.car.global_position
	if InputRouter.tiimo_owner == twin.character_id:
		var dog := get_tree().get_first_node_in_group("tiimo") as Node3D
		if dog:
			return dog.global_position
	return twin.global_position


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
	camera.far = distance + 31.0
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

	if _update_coop_view():
		return
	var desired_focus: Vector3 = _compute_desired_focus()
	desired_focus.y = 0.
	var desired_size := _compute_desired_size()
	# Ambos están comprometidos con el mismo mueble. Al volver el control
	# o comenzar el asedio, recuperar el encuadre normal de la casa.
	if GameState.phase==GameState.PHASE_PREP and InputRouter.tiimo_owner.is_empty():
		var shelf := _targets[0]._busy_item
		if shelf and shelf.is_in_group("team_lifts") and shelf.climber:
			var p: float = shelf.climber.get_busy_progress()
			var amount := smoothstep(.015,.26,p)*(1.-smoothstep(.745,.99,p))
			desired_focus = desired_focus.lerp(shelf.to_global(Vector3(0,.79,.52)),amount)
			desired_size = lerpf(desired_size,minf(desired_size,5.35),amount)
		elif shelf and shelf.is_in_group("twin_handoffs"):
			var p := _targets[0].get_busy_progress()
			var amount := smoothstep(.0,.32,p)*(1.-smoothstep(.68,1.,p))
			desired_focus = desired_focus.lerp(shelf.global_position+Vector3.UP*.64,amount)
			desired_size = lerpf(desired_size,minf(desired_size,5.65),amount)
	if absf(desired_focus.x-global_position.x) > 32:
		global_position = desired_focus
	var pos_alpha: float = 1.0 - exp(-_follow_smoothing * delta)
	global_position = global_position.lerp(desired_focus, pos_alpha)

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
			sum_pos += _focus_for(target)
		return sum_pos / float(_targets.size())

	var active_id: String = InputRouter.active_character_id if InputRouter.is_ready else InputRouter.CHAR_MAXIMO
	for target: BaseCharacter in _targets:
		if target.character_id == active_id:
			return _focus_for(target)

	return _focus_for(_targets[0])


func _compute_desired_size() -> float:
	if not InputRouter.is_ready or InputRouter.coop_mode != InputRouter.MODE_2P_LOCAL or _targets.size() < 2:
		return _base_size

	var min_pos: Vector3 = _focus_for(_targets[0])
	var max_pos: Vector3 = _focus_for(_targets[0])
	for i: int in range(1, _targets.size()):
		var p: Vector3 = _focus_for(_targets[i])
		min_pos.x = minf(min_pos.x, p.x)
		min_pos.z = minf(min_pos.z, p.z)
		max_pos.x = maxf(max_pos.x, p.x)
		max_pos.z = maxf(max_pos.z, p.z)

	var span: float = min_pos.distance_to(max_pos)
	return clampf(span + _coop_padding, _min_size, _max_size)


func _make_half(right: bool) -> Camera3D:
	# Con canvas_items, un SubViewportContainer estirado hereda los puntos
	# del HUD. Mostrar la textura en su mitad sin imponerle esa resolución.
	var panel := TextureRect.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(panel)
	_panes.append(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if right:
		panel.anchor_left = .5
	else:
		panel.anchor_right = .5
	var half := SubViewport.new()
	half.world_3d = get_viewport().world_3d
	half.msaa_3d = get_viewport().msaa_3d
	half.size_2d_override_stretch = true
	panel.add_child(half)
	panel.texture = half.get_texture()
	var eye := Camera3D.new()
	eye.projection = camera.projection
	eye.near = camera.near
	eye.far = camera.far
	eye.size = 10.5
	half.add_child(eye)
	eye.current = true
	if right:
		var seam := ColorRect.new()
		seam.color = Color("#162536")
		seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(seam)
		seam.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		seam.offset_right = 4.0
	return eye


func _resize_halves() -> void:
	# Las cámaras dibujan píxeles reales. La proyección de rótulos y
	# onomatopeyas sigue en el mismo espacio lógico que la cámara principal.
	var pixels: Vector2i = get_viewport().size
	var left := roundi(pixels.x*.5)
	var canvas := get_viewport().get_visible_rect().size * Vector2(.5,1.)
	for eye in [_left_camera,_other_camera]:
		var half: SubViewport = eye.get_viewport()
		var width := left if eye==_left_camera else pixels.x-left
		half.size = Vector2i(maxi(2,width),maxi(2,pixels.y))
		half.size_2d_override = Vector2i(canvas.round())


func _exit_tree() -> void:
	if _covered:
		get_viewport().disable_3d = _was_disabled


# Conservar la proyección de la cámara principal para controles y etiquetas.
# Sólo las mitades visibles dibujan el mundo 3D. El HUD sigue a ancho completo.
func _update_coop_view() -> bool:
	var separate := false
	if not GameState.in_prologue and GameState.phase!=GameState.PHASE_MENU and _targets.size() == 2 and GameState.act > 1 and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL:
		var distance := _focus_for(_targets[0]).distance_to(_focus_for(_targets[1]))
		separate = distance > (10.0 if _split else 12.5)
	if separate and _panes.is_empty():
		_left_camera = _make_half(false)
		_other_camera = _make_half(true)
		get_viewport().size_changed.connect(_resize_halves)
		_resize_halves()
	if separate != _split:
		_split = separate
		for panel in _panes:
			panel.visible = separate
	# La historieta del prólogo y el reencuentro tienen mundo y cámara propios.
	# Coordinar ambos casos aquí evita volver a dibujar la casa al pasar
	# directamente de la pantalla dividida a la última viñeta.
	var covered := separate or GameState.in_prologue
	if covered != _covered:
		_covered = covered
		if covered:
			_was_disabled = get_viewport().disable_3d
		get_viewport().disable_3d = covered or _was_disabled
	if not separate:
		return false
	camera.size = _left_camera.size
	var rect := get_viewport().get_visible_rect().size
	var focus := _focus_for(_targets[0]) * Vector3(1,0,1)
	global_position = focus + camera.basis.x * camera.size * rect.aspect() * 0.25
	_left_camera.global_transform = Transform3D(camera.basis, focus + camera.position)
	_other_camera.global_transform = Transform3D(camera.basis, _focus_for(_targets[1]) * Vector3(1,0,1) + camera.position)
	return true
