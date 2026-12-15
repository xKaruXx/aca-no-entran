extends PanelContainer
const Neighborhood := preload("res://scripts/world/neighborhood.gd")
## Ventanal compartido. La vista de calle sólo se dibuja mientras alguien se asoma.

var _viewport: SubViewport
var _camera: Camera3D
var _caption := Label.new()
var _image := SubViewportContainer.new()
var _twins: Array[BaseCharacter] = []
var _street: Neighborhood
var _sky_material: ShaderMaterial


func _ready() -> void:
	name = "WindowView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(14, 318)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101e30")
	style.border_color = Color("#ffbf51")
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	add_child(box)
	_caption.add_theme_font_size_override("font_size", 15)
	_caption.add_theme_color_override("font_color", Color("#ffdf9d"))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_caption)
	preload("res://scripts/ui/control_glyph.gd").attach(_caption)
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.custom_minimum_size = Vector2(416, 234)
	box.add_child(_image)
	hide()
	_image.hide()
	call_deferred("_resolve_nodes")


func _resolve_nodes() -> void:
	_street = get_tree().get_first_node_in_group("neighborhood")
	for node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter:
			_twins.append(node)


func _build_camera() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(832, 468)
	_viewport.msaa_3d = Viewport.MSAA_2X
	_image.stretch = true
	_viewport.world_3d = get_viewport().world_3d
	_image.add_child(_viewport)
	_camera = Camera3D.new()
	_camera.set_cull_mask_value(2, false) # La vista de la calle no muestra etiquetas de moral.
	_camera.fov = 56.0
	_camera.near = 0.06
	_camera.far = 32.0
	_viewport.add_child(_camera)
	_camera.current = true
	# La exposición de la calle no altera la iluminación del living.
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	_sky_material = ShaderMaterial.new()
	_sky_material.shader = preload("res://shaders/street_sky.gdshader")
	env.sky.sky_material = _sky_material
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b7cdee")
	env.ambient_light_energy = 0.15
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_camera.environment = env


func _process(_delta: float) -> void:
	if GameState.is_notebook_open or get_parent()._design_layer._map_open or GameState.phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]:
		_close()
		return
	var hint := ""
	var owner := ""
	for twin in _twins:
		var entry := twin.nearby_window()
		if entry != null:
			var id := twin.character_id
			var player := tr("CHAR_MAXIMO" if id == InputRouter.CHAR_MAXIMO else "CHAR_CONSTANTINO")
			if InputRouter.is_peeking(id):
				# Dejar libre el recuadro de la lección debajo de la calle.
				if _viewport == null:
					_build_camera()
				var outward := entry.outside_offset.normalized()
				_camera.global_position = entry.global_position + Vector3(0.73, 1.72, 0) + outward * 0.16
				var facing := outward + Vector3(-.47, -.12, 0.)
				var caption := "PEEK_STREET"
				var follow := 0.
				var weather := Vector2.ZERO
				if _street:
					if _street.storm:
						weather = Vector2(_street.storm.elapsed, _street.storm.light)
					var visitor := _street.visitor
					if is_instance_valid(visitor):
						var t := visitor.elapsed
						follow = smoothstep(1., 3.9, t) * (1. - smoothstep(visitor.LEAVE, visitor.END, t))
						_camera.global_position += outward * (.22 * follow)
						var focus := visitor.global_position + Vector3.UP*1.11
						facing = facing.lerp(_camera.global_position.direction_to(focus), follow)
						visitor.identify()
						if visitor.identified:
							caption = visitor.caption()
				_sky_material.set_shader_parameter("storm", weather)
				_camera.fov = lerpf(56., 31., follow)
				_camera.look_at(_camera.global_position + facing)
				_camera.environment.ambient_light_energy = 0.35 if GameState.power_on else 0.12 + twin.dark_adaptation * 0.025
				_caption.text = player + "  ·  " + tr(caption)
				_image.show()
				_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				_align_with_player(id)
				show()
				return
			if hint.is_empty() or id == InputRouter.hint_player():
				hint = player + "  ·  " + tr("PEEK_HOLD") % InputRouter.key_hint(id, "H", "J", "LT")
				owner = id
	_stop_camera()
	visible = not hint.is_empty()
	if not hint.is_empty() and hint != _caption.text:
		_caption.text = hint
		reset_size()
	if visible:
		_align_with_player(owner)


func _align_with_player(cid: String) -> void:
	var split: bool = get_parent().is_split_screen()
	var viewport_size := get_viewport_rect().size
	scale = Vector2.ONE
	if _image.visible:
		scale *= .74 if split else (.78 if GameState.tutorial_active else 1.)
	if split:
		var x := 14. if cid == InputRouter.CHAR_MAXIMO else viewport_size.x - 14. - size.x*scale.x
		position = Vector2(x, viewport_size.y - 117. - size.y*scale.y)
	else:
		position = Vector2(14, 310)


func _close() -> void:
	_stop_camera()
	hide()


func _stop_camera() -> void:
	if _image.visible:
		_image.hide()
		scale = Vector2.ONE
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		reset_size()
