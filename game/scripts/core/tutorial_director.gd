class_name TutorialDirector
extends Node3D
## Orquesta el tutorial guiado obligatorio del Acto 1 leyendo sus pasos desde act1_tutorial.json.

var _enabled: bool = false
var _steps: Array = []
var _beacon_cfg: Dictionary = {}
var _current_index: int = 0
var _current_step: Dictionary = {}
var _completed_actions: Dictionary = {}

var _move_anchors: Dictionary = {}
var _moved_distance: float = 0.0
var _anim_time: float = 0.0

var _beacon_root: Node3D = null
var _beacon_ring: MeshInstance3D = null
var _beacon_arrow: MeshInstance3D = null
var _bob_height: float = 0.25
var _bob_speed: float = 4.0
var _arrow_base_y: float = 1.9


func _ready() -> void:
	if not ConfigLoader.is_valid or not GameState.is_ready:
		return

	_enabled = ConfigLoader.is_tutorial_enabled()
	var cfg: Dictionary = ConfigLoader.get_act1_tutorial_config()
	_beacon_cfg = cfg.get("beacon", {})
	_steps = cfg.get("steps", [])

	_build_beacon_visuals()

	if EventBus != null:
		EventBus.interactable_used.connect(_on_interactable_used)
		EventBus.practiced.connect(_on_practiced)
		EventBus.trap_placed.connect(_on_trap_placed)
		EventBus.restart_act_requested.connect(_on_restart_act_requested)
		EventBus.phase_changed.connect(_on_phase_changed)

	call_deferred("_start_or_skip_tutorial")


func _process(delta: float) -> void:
	if not GameState.is_ready or not GameState.tutorial_active:
		return
	if GameState.phase != GameState.PHASE_PREP or GameState.is_notebook_open:
		return

	_anim_time += delta
	if _beacon_root != null and _beacon_root.visible:
		_refresh_beacon_position()
		if _beacon_arrow != null:
			_beacon_arrow.position.y = _arrow_base_y + sin(_anim_time * _bob_speed) * _bob_height
			_beacon_arrow.rotation.y += delta * 1.6

	var action_type: String = str(_current_step.get("action_type", ""))
	if action_type == "bond" and GameState.tiimo_bond_level >= 1:
		_advance_step()
		return
	if action_type in ["sneak", "peek"]:
		for twin in get_tree().get_nodes_in_group("twins"):
			if not twin.is_controlled or twin.is_hidden:
				continue
			if action_type == "sneak" and twin.is_sneaking and twin.velocity.length() > 0.1:
				_advance_step()
				return
			if action_type == "peek" and twin.nearby_window() != null and InputRouter.is_peeking(twin.character_id):
				EventBus.practiced.emit("peek")
				return
	if action_type == "move":
		for node in get_tree().get_nodes_in_group("twins"):
			if not node is BaseCharacter or not node.is_controlled:
				continue
			var pos := Vector2(node.global_position.x, node.global_position.z)
			var previous: Vector2 = _move_anchors.get(node.character_id, pos)
			_move_anchors[node.character_id] = pos
			var step_dist := pos.distance_to(previous)
			if step_dist <= 1.2:
				_moved_distance += step_dist
		if _moved_distance >= float(_current_step.get("required_distance", 2.2)):
			_completed_actions["move"] = true
			_advance_step()


func _build_beacon_visuals() -> void:
	var color_hex: String = str(_beacon_cfg.get("color_hex", "#fbbf24"))
	var ring_radius: float = float(_beacon_cfg.get("ring_radius", 0.95))
	_bob_height = float(_beacon_cfg.get("bob_height", 0.25))
	_bob_speed = float(_beacon_cfg.get("bob_speed", 4.0))
	_arrow_base_y = float(_beacon_cfg.get("arrow_base_y", 1.9))

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var c: Color = Color(color_hex)
	mat.albedo_color = Color(c.r, c.g, c.b, 0.85)
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_beacon_root = Node3D.new()
	_beacon_root.name = "TutorialBeacon"
	_beacon_root.visible = false
	add_child(_beacon_root)

	_beacon_ring = MeshInstance3D.new()
	_beacon_ring.name = "Ring"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = maxf(0.15, ring_radius * 0.82)
	torus.outer_radius = ring_radius
	_beacon_ring.mesh = torus
	_beacon_ring.position.y = 0.05
	_beacon_ring.material_override = mat
	_beacon_root.add_child(_beacon_ring)

	_beacon_arrow = MeshInstance3D.new()
	_beacon_arrow.name = "Arrow"
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.26
	cone.bottom_radius = 0.0
	cone.height = 0.56
	_beacon_arrow.mesh = cone
	_beacon_arrow.position.y = _arrow_base_y
	_beacon_arrow.material_override = mat
	_beacon_root.add_child(_beacon_arrow)


func _start_or_skip_tutorial() -> void:
	_enabled = ConfigLoader.is_tutorial_enabled()
	if GameState.phase == GameState.PHASE_MENU:
		GameState.set_tutorial_state(false, true, 0, _steps.size())
		if _beacon_root != null:
			_beacon_root.visible = false
		if EventBus != null:
			EventBus.tutorial_step_changed.emit(0, _steps.size(), "", "", false)
		return
	if GameState.act != 1 or not _enabled or GameState.tutorial_completed_once or _steps.is_empty():
		GameState.set_tutorial_state(false, true, 0, _steps.size())
		if _beacon_root != null:
			_beacon_root.visible = false
		if EventBus != null:
			EventBus.tutorial_step_changed.emit(0, _steps.size(), "", "", false)
		return

	_completed_actions.clear()
	_move_anchors.clear()
	_moved_distance = 0.0
	_current_index = 0
	_activate_step(0)


func _activate_step(start_index: int) -> void:
	var idx: int = start_index
	while idx < _steps.size():
		var candidate: Dictionary = _steps[idx]
		if _is_step_already_satisfied(candidate):
			_completed_actions[str(candidate.get("action_type", ""))] = true
			idx += 1
			continue
		break

	if idx >= _steps.size():
		_finish_tutorial()
		return

	_current_index = idx
	_current_step = _steps[idx]
	var can_start: bool = bool(_current_step.get("allows_start_wave", false))
	GameState.set_tutorial_state(true, can_start, _current_index + 1, _steps.size(), str(_current_step.action_type))

	if str(_current_step.get("action_type", "")) == "move":
		_move_anchors.clear()
		_moved_distance = 0.0

	_refresh_beacon_position()

	if EventBus != null:
		EventBus.tutorial_step_changed.emit(
			_current_index + 1,
			_steps.size(),
			str(_current_step.get("title_key", "")),
			str(_current_step.get("desc_key", "")),
			true
		)


func _is_step_already_satisfied(step_cfg: Dictionary) -> bool:
	var action_type: String = str(step_cfg.get("action_type", ""))
	if _completed_actions.has(action_type):
		return true

	if action_type == "bond":
		return GameState.tiimo_bond_level >= 1

	if action_type == "chair":
		for node: Node in get_tree().get_nodes_in_group("twins"):
			if node is BaseCharacter and (node as BaseCharacter).is_carrying_chair:
				return true

	if action_type == "door_barricade":
		for node: Node in get_tree().get_nodes_in_group("entries"):
			if node is InteractiveEntry and (node as InteractiveEntry).is_door and (node as InteractiveEntry).is_barricaded:
				return true

	if action_type == "container":
		var container_count: int = 0
		var searched_count: int = 0
		for node: Node in get_tree().get_nodes_in_group("interactables"):
			if node is InteractiveContainer:
				container_count += 1
				if (node as InteractiveContainer).is_searched:
					searched_count += 1
		if container_count > 0 and searched_count >= container_count:
			return true

	return false


func _advance_step() -> void:
	if not GameState.tutorial_active:
		return
	var twin: BaseCharacter = _get_active_twin()
	if twin != null and EventBus != null:
		EventBus.onomatopoeia_requested.emit("TUT_COMPLETE_ONOM", twin.global_position + Vector3(0.0, 1.5, 0.0), Color("#4ade80"))
	_activate_step(_current_index + 1)


func _finish_tutorial() -> void:
	GameState.tutorial_completed_once = true
	GameState.set_tutorial_state(false, true, _steps.size(), _steps.size())
	_current_step = {}
	if _beacon_root != null:
		_beacon_root.visible = false
	if EventBus != null:
		EventBus.tutorial_step_changed.emit(_steps.size(), _steps.size(), "", "", false)
		EventBus.tutorial_completed.emit()


func _refresh_beacon_position() -> void:
	if _beacon_root == null:
		return

	var target_node_path: String = str(_current_step.get("target_node_path", ""))
	if not target_node_path.is_empty():
		var root_parent: Node = get_parent()
		var target_node: Node = root_parent.get_node_or_null(target_node_path) if root_parent != null else null
		if target_node is Node3D:
			var pos: Vector3 = (target_node as Node3D).global_position
			_beacon_root.global_position = Vector3(pos.x, 0.0, pos.z)
			_beacon_root.visible = true
			return

	var raw_pos: Variant = _current_step.get("target_position", null)
	if raw_pos is Array and (raw_pos as Array).size() >= 3:
		var arr: Array = raw_pos as Array
		_beacon_root.global_position = Vector3(float(arr[0]), 0.0, float(arr[2]))
		_beacon_root.visible = true
		return

	_beacon_root.visible = false


func _get_active_twin() -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter and (node as BaseCharacter).is_controlled:
			return node as BaseCharacter
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter:
			return node as BaseCharacter
	return null


func _on_practiced(action: String) -> void:
	if GameState.tutorial_active and GameState.phase == GameState.PHASE_PREP and _current_step.get("action_type") == action:
		_advance_step()


func _on_interactable_used(action_type: String, _node_name: String, _world_pos: Vector3) -> void:
	_completed_actions[action_type] = true
	if GameState.tutorial_active and str(_current_step.get("action_type", "")) == action_type:
		_advance_step()


func _on_trap_placed(_trap_id: String, _world_pos: Vector3, _placer_id: String) -> void:
	_completed_actions["trap_placed"] = true
	if GameState.tutorial_active and str(_current_step.get("action_type", "")) == "trap_placed":
		_advance_step()


func _on_phase_changed(new_phase: String) -> void:
	# Ambas vías, reloj y adelanto manual, terminan la guía al comenzar el asedio.
	if new_phase == GameState.PHASE_SIEGE and GameState.tutorial_active and GameState.tutorial_can_start_wave:
		_finish_tutorial()
		return
	if new_phase == GameState.PHASE_MENU:
		GameState.set_tutorial_state(false, true, 0, _steps.size())
		if _beacon_root != null:
			_beacon_root.visible = false
		if EventBus != null:
			EventBus.tutorial_step_changed.emit(0, _steps.size(), "", "", false)
	elif new_phase == GameState.PHASE_PREP:
		_move_anchors.clear()
		_moved_distance = 0.0
		_start_or_skip_tutorial()


func _on_restart_act_requested() -> void:
	_move_anchors.clear()
	_moved_distance = 0.0
	_enabled = ConfigLoader.is_tutorial_enabled()
	if GameState.phase == GameState.PHASE_MENU:
		return
	if GameState.act == 1 and not GameState.tutorial_completed_once and _enabled:
		GameState.set_tutorial_state(false, false, 0, _steps.size())
		call_deferred("_start_or_skip_tutorial")
	else:
		GameState.set_tutorial_state(false, true, 0, _steps.size())
		if _beacon_root != null:
			_beacon_root.visible = false
