class_name HallucinationDirector
extends Node3D
## Genera sombras imaginarias inofensivas cuando cada gemelo pasa mucho tiempo a oscuras y sube su miedo.

var _fear_threshold: float = 55.0
var _spawn_interval: float = 6.5
var _duration: float = 5.0
var _fear_relief: float = 12.0
var _paralyze_seconds: float = 1.0
var _spawn_min_dist: float = 2.4
var _spawn_max_dist: float = 3.6
var _timers := {}
var _shadows: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if ConfigLoader.is_valid:
		var surv: Dictionary = ConfigLoader.get_survival_config()
		_fear_threshold = float(surv.get("hallucination_fear_threshold", 55.0))
		_spawn_interval = float(surv.get("hallucination_spawn_interval", 6.5))
		_duration = float(surv.get("hallucination_duration", 5.0))
		_fear_relief = float(surv.get("hallucination_fear_relief_on_light", 12.0))
		_paralyze_seconds = float(surv.get("hallucination_paralyze_seconds", 1.0))
		_spawn_min_dist = float(surv.get("hallucination_spawn_min_dist", 2.4))
		_spawn_max_dist = float(surv.get("hallucination_spawn_max_dist", 3.6))

	EventBus.restart_act_requested.connect(_on_restart_act_requested)


func _physics_process(delta: float) -> void:
	if GameState.phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE] or GameState.power_on:
		if not _shadows.is_empty() or not _timers.is_empty():
			_on_restart_act_requested()
		return
	if GameState.is_notebook_open:
		return
	var twins := get_tree().get_nodes_in_group("twins")
	for twin: BaseCharacter in twins:
		var cid := twin.character_id
		if not twin.is_controlled or twin.together or twin.is_flashlight_on or twin.is_hidden or twin.hide_motion or twin.fear_level < _fear_threshold:
			_timers.erase(cid)
			continue
		_timers[cid] = float(_timers.get(cid,2.)) - delta
		if _timers[cid] <= 0.:
			_timers[cid] = _spawn_interval if _spawn_shadow_near(twin) else 1.

	for i in range(_shadows.size()-1,-1,-1):
		var entry := _shadows[i]
		var twin: BaseCharacter = entry.twin
		var node: MeshInstance3D = entry.node
		entry.remaining -= delta
		var gone := twin.together or not twin.is_controlled or twin.is_hidden or twin.global_position.distance_to(node.global_position) > 11.
		if not gone:
			for helper: BaseCharacter in twins:
				if helper.is_flashlight_on and _is_lit_by_twin(helper,node.global_position):
					twin.relieve_fear(_fear_relief)
					twin.clear_fear_paralysis()
					EventBus.onomatopoeia_requested.emit("ONOM_HALLUCINATION_RELIEF",node.global_position+Vector3.UP*.64,Color("#38bdf8"))
					gone = true
					break
		if gone or entry.remaining <= 0.:
			node.queue_free()
			_shadows.remove_at(i)
		else:
			node.material_override.set_shader_parameter("age",_duration-entry.remaining)
			node.material_override.set_shader_parameter("fade",smoothstep(0.,.65,entry.remaining))


func _spawn_shadow_near(twin: BaseCharacter) -> bool:
	var director := get_tree().get_first_node_in_group("wave_director")
	if not director or not director.house:
		return false
	var eye := twin.global_position + Vector3.UP
	for attempt in 14:
		var angle := _rng.randf_range(0.,TAU)
		var pos := eye + Vector3(cos(angle),0,sin(angle))*_rng.randf_range(_spawn_min_dist,_spawn_max_dist)
		pos.y = 1.02
		if director.house.room_at(pos).is_empty():
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye,pos,1,[twin.get_rid()])
		var space := get_world_3d().direct_space_state
		if not space.intersect_ray(ray).is_empty():
			continue
		ray.from = pos
		ray.to = Vector3(pos.x,.06,pos.z)
		if not space.intersect_ray(ray).is_empty():
			continue
		var shade := MeshInstance3D.new()
		shade.name = "ShadowHallucination"
		shade.add_to_group("hallucinations")
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var quad := QuadMesh.new()
		quad.size = Vector2(1.64,2.04)
		shade.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/susto.gdshader")
		shade.material_override = mat
		add_child(shade)
		shade.global_position = pos
		_shadows.append({"node":shade,"twin":twin,"remaining":_duration})
		EventBus.onomatopoeia_requested.emit("ONOM_HALLUCINATION_SPOOK",pos+Vector3.UP*.72,Color("#c084fc"))
		# En la práctica se ve el susto sin cancelar una acción a mitad de la animación.
		if not GameState.preparation_locked():
			twin.apply_fear_paralysis(_paralyze_seconds)
		return true
	return false


func _is_lit_by_twin(twin: BaseCharacter, target: Vector3) -> bool:
	var light := twin.flashlight_spot
	var offset := target-light.global_position
	if offset.length() > light.spot_range or -light.global_basis.z.dot(offset.normalized()) < cos(deg_to_rad(light.spot_angle)):
		return false
	var ray := PhysicsRayQueryParameters3D.create(light.global_position,target,1,[twin.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _on_restart_act_requested() -> void:
	for entry in _shadows:
		entry.node.queue_free()
	_shadows.clear()
	_timers.clear()
