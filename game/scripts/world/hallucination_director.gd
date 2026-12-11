class_name HallucinationDirector
extends Node3D
## Genera sombras imaginarias inofensivas cuando el gemelo activo pasa mucho tiempo a oscuras y sube su miedo.

var _fear_threshold: float = 55.0
var _spawn_interval: float = 6.5
var _duration: float = 5.0
var _fear_relief: float = 12.0
var _paralyze_seconds: float = 2.2
var _spawn_min_dist: float = 2.4
var _spawn_max_dist: float = 3.6
var _bounds_min: Vector2 = Vector2(-6.8, -4.8)
var _bounds_max: Vector2 = Vector2(6.8, 4.8)

var _spawn_timer: float = 2.0
var _shadows: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if ConfigLoader.is_valid:
		var surv: Dictionary = ConfigLoader.get_survival_config()
		_fear_threshold = float(surv.get("hallucination_fear_threshold", 55.0))
		_spawn_interval = float(surv.get("hallucination_spawn_interval", 6.5))
		_duration = float(surv.get("hallucination_duration", 5.0))
		_fear_relief = float(surv.get("hallucination_fear_relief_on_light", 12.0))
		_paralyze_seconds = float(surv.get("hallucination_paralyze_seconds", 2.2))
		_spawn_min_dist = float(surv.get("hallucination_spawn_min_dist", 2.4))
		_spawn_max_dist = float(surv.get("hallucination_spawn_max_dist", 3.6))
		var wave_cfg: Dictionary = ConfigLoader.get_act1_wave_config()
		var min_arr: Array = wave_cfg.get("room_bounds_min", [-7.2, -5.2])
		var max_arr: Array = wave_cfg.get("room_bounds_max", [7.2, 5.2])
		if min_arr.size() >= 2:
			_bounds_min = Vector2(float(min_arr[0]) + 0.5, float(min_arr[1]) + 0.5)
		if max_arr.size() >= 2:
			_bounds_max = Vector2(float(max_arr[0]) - 0.5, float(max_arr[1]) - 0.5)

	if EventBus != null:
		EventBus.restart_act_requested.connect(_on_restart_act_requested)


func _process(delta: float) -> void:
	if GameState != null and (GameState.phase == GameState.PHASE_MENU or GameState.phase == GameState.PHASE_CLEANUP or GameState.phase == GameState.PHASE_VICTORY or GameState.phase == GameState.PHASE_DEFEAT):
		if not _shadows.is_empty():
			_on_restart_act_requested()
		return
	if GameState != null and GameState.is_notebook_open:
		return

	var active_twin: BaseCharacter = _get_active_twin()
	if active_twin == null:
		return

	if active_twin.fear_level >= _fear_threshold and not active_twin.is_flashlight_on and not active_twin.is_captured:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = _spawn_interval
			_spawn_shadow_near(active_twin)
	else:
		_spawn_timer = minf(_spawn_timer, 2.0)

	var remaining_list: Array[Dictionary] = []
	for entry: Dictionary in _shadows:
		var node: Node3D = entry.get("node", null) as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var rem: float = float(entry.get("remaining", 0.0)) - delta
		entry["remaining"] = rem
		if rem <= 0.0:
			node.queue_free()
			continue

		var phase: float = float(entry.get("phase", 0.0)) + delta * 3.5
		entry["phase"] = phase
		node.position.y = sin(phase) * 0.08
		node.rotation.y += delta * 0.7

		if active_twin.is_flashlight_on and _is_lit_by_twin(active_twin, node.global_position):
			active_twin.relieve_fear(_fear_relief)
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_HALLUCINATION_RELIEF", node.global_position + Vector3(0.0, 1.5, 0.0), Color("#38bdf8"))
			node.queue_free()
			continue

		remaining_list.append(entry)
	_shadows = remaining_list


func _spawn_shadow_near(twin: BaseCharacter) -> void:
	var angle: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(_spawn_min_dist, _spawn_max_dist)
	var pos: Vector3 = Vector3(
		clampf(twin.global_position.x + cos(angle) * dist, _bounds_min.x, _bounds_max.x),
		0.0,
		clampf(twin.global_position.z + sin(angle) * dist, _bounds_min.y, _bounds_max.y)
	)

	var root: Node3D = Node3D.new()
	root.name = "ShadowHallucination"
	root.add_to_group("hallucinations")

	var body: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.65
	body.mesh = cap
	body.position.y = 0.85
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.03, 0.04, 0.08, 0.78)
	body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body.material_override = body_mat
	root.add_child(body)

	var eye_mat: StandardMaterial3D = StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.98, 0.84, 0.28, 0.95)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.98, 0.84, 0.28, 1.0)
	eye_mat.emission_energy_multiplier = 2.0
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for sx: float in [-0.09, 0.09]:
		var eye: MeshInstance3D = MeshInstance3D.new()
		var sp: SphereMesh = SphereMesh.new()
		sp.radius = 0.038
		sp.height = 0.076
		eye.mesh = sp
		eye.position = Vector3(sx, 1.32, 0.24)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.material_override = eye_mat
		root.add_child(eye)

	add_child(root)
	root.global_position = pos
	root.look_at(Vector3(twin.global_position.x, 0.0, twin.global_position.z), Vector3.UP, true)

	_shadows.append({
		"node": root,
		"remaining": _duration,
		"phase": _rng.randf_range(0.0, TAU),
	})

	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_HALLUCINATION_SPOOK", pos + Vector3(0.0, 1.7, 0.0), Color("#c084fc"))
	twin.apply_fear_paralysis(_paralyze_seconds)


func _is_lit_by_twin(twin: BaseCharacter, target_pos: Vector3) -> bool:
	var to_target: Vector3 = Vector3(target_pos.x - twin.global_position.x, 0.0, target_pos.z - twin.global_position.z)
	var dist: float = to_target.length()
	if dist < 2.0:
		return true
	if dist > 8.2 or twin.visual_root == null:
		return false
	var forward: Vector3 = -twin.visual_root.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		return false
	return forward.normalized().dot(to_target.normalized()) > 0.55


func _get_active_twin() -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter and (node as BaseCharacter).is_controlled:
			return node as BaseCharacter
	return null


func _on_restart_act_requested() -> void:
	for entry: Dictionary in _shadows:
		var node: Node3D = entry.get("node", null) as Node3D
		if node != null and is_instance_valid(node):
			node.queue_free()
	_shadows.clear()
	_spawn_timer = 2.0
