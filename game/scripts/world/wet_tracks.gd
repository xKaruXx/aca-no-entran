extends MultiMeshInstance3D
## Las marcas quedan en el piso aunque el visitante o el ladrón se haya ido.
## Compartir una malla acota el costo incluso con las dos cámaras del cooperativo.
const LIMIT := 192
const LIFE := 7.5
var _time := 0.
var _last_print := -INF
var _cursor := 0
var _finish := ShaderMaterial.new()
var outside: Array[Rect2] = []
var raining := true
var _thieves := {}


class Walker:
	var previous := Vector3.INF
	var water := 0.
	var sampled := 0.
	var soles := {}
	var grounded := {}
	var last := {}
	var forward: Vector3
	var size: Vector2


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_finish.shader = preload("res://shaders/storm_tracks.gdshader")
	_finish.set_shader_parameter("lifetime", LIFE)
	material_override = _finish
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	var tile := PlaneMesh.new()
	tile.size = Vector2.ONE
	multimesh.mesh = tile
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if twin._retarget_animator:
			watch(twin, twin._retarget_animator.overlay)
	for dog: TiimoDog in get_tree().get_nodes_in_group("tiimo"):
		if not dog._skeleton:
			continue
		var walker := Walker.new()
		walker.size = Vector2(.145, .156)
		for idx: int in dog._paw_rest_height:
			var rest := dog._skeleton.get_bone_global_rest(idx).origin
			walker.soles[idx] = dog._skeleton.to_global(rest).y - dog.global_position.y
		dog._skeleton.skeleton_updated.connect(_sample.bind(dog, dog._skeleton, walker))


func watch(actor: Node3D, pose: HumanoidOverlayModifier) -> void:
	if not pose or not pose._bones.has_all(["LeftFoot", "RightFoot"]):
		return
	var rig := pose.get_skeleton()
	var walker := Walker.new()
	walker.size = Vector2(.173, .265) if actor is BaseCharacter else Vector2(.218, .355)
	walker.forward = pose.axis_front
	for foot in ["LeftFoot", "RightFoot"]:
		var idx: int = pose._bones[foot]
		walker.soles[idx] = absf(rig.get_bone_global_rest(idx).origin.dot(pose.axis_up)) * rig.global_basis.y.length()
	# Godot restaura la pose base al terminar el cuadro. Tomar la posición
	# después de las correcciones de apoyo, mientras sigue aplicada la pose.
	rig.skeleton_updated.connect(_sample.bind(actor, rig, walker))


func advance(time: float, flash: float) -> void:
	_time = time
	for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if not _thieves.has(thief) and thief._retarget_animator:
			watch(thief, thief._retarget_animator.overlay)
			_thieves[thief] = true
	if _time - _last_print >= LIFE:
		multimesh.visible_instance_count = 0
		_cursor = 0
	_finish.set_shader_parameter("weather", Vector2(time, flash))


func _sample(actor: Node3D, rig: Skeleton3D, walker: Walker) -> void:
	if not is_inside_tree() or GameState.is_notebook_open or actor.is_queued_for_deletion():
		return
	var pos := actor.global_position
	var distance := pos.distance_to(walker.previous)
	walker.previous = pos
	var dt := _time - walker.sampled
	walker.sampled = _time
	# Cambiar de planta o reiniciar nunca dibuja una línea entre dos escenarios.
	if distance > 1.5:
		walker.grounded.clear()
		walker.last.clear()
		walker.water = 0.
		return
	var paw := actor is TiimoDog
	var exterior: bool = not actor is CharacterBody3D or (actor is ThiefNovato and actor.state == ThiefNovato.State.BREACHING)
	for area in outside:
		if area.has_point(Vector2(pos.x, pos.z)):
			exterior = true
			break
	walker.water = 1. if exterior and raining else maxf(0., walker.water - dt / 10. - distance / 8.)
	if walker.water <= .02 or distance < .0005 or absf(pos.y) > .056:
		return
	if actor is BaseCharacter and (not actor.is_on_floor() or actor.is_hidden or actor.is_captured or actor.is_being_carried or actor.jump.flight):
		return
	if paw and (not actor.is_on_floor() or actor._stairs_time > 0.):
		return
	var forward: Vector3 = -actor.visual_root.global_basis.z if paw else rig.global_basis * walker.forward
	forward = forward.slide(Vector3.UP).normalized()
	var side := 1.
	for idx: int in walker.soles:
		var ankle := rig.to_global(rig.get_bone_global_pose(idx).origin)
		var gap: float = ankle.y - pos.y - walker.soles[idx]
		var was_down: bool = walker.grounded.get(idx, false)
		var down := gap < (.013 if paw else .034) + (.009 if was_down else 0.)
		walker.grounded[idx] = down
		if down and not was_down and _fresh_step(walker, idx, ankle, paw):
			walker.last[idx] = ankle
			var at := ankle if paw else ankle + forward * (.17 * walker.size.y)
			at.y = .027 if at.z < -6. and at.z > -10.6 and absf(at.x) < 8. else pos.y + .012
			_stamp(at, forward, walker.size, walker.water, 0. if paw else side)
		side = -side


func _fresh_step(walker: Walker, idx: int, ankle: Vector3, paw: bool) -> bool:
	var previous: Vector3 = walker.last.get(idx, Vector3.INF)
	if previous.distance_to(ankle) < (.28 if paw else .19):
		return false
	# Al galopar, una pata trasera puede pisar sobre la marca de la delantera.
	if paw:
		for at: Vector3 in walker.last.values():
			if at.distance_squared_to(ankle) < .011:
				return false
	return true


func _stamp(at: Vector3, forward: Vector3, size: Vector2, water: float, sole: float) -> void:
	var basis := Basis.looking_at(forward, Vector3.UP, true).scaled_local(Vector3(size.x, 1., size.y))
	multimesh.set_instance_transform(_cursor, global_transform.affine_inverse() * Transform3D(basis, at))
	multimesh.set_instance_custom_data(_cursor, Color(_time, water, sole, 1.))
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _cursor + 1)
	_cursor = (_cursor + 1) % LIMIT
	_last_print = _time
