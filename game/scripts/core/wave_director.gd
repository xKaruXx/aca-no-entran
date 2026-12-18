extends Node3D
## Orquesta el flujo del Acto 1 (PREP -> SIEGE -> VICTORY/DEFEAT), spawn afuera de entradas y trampas.

const TRAP_FEEDBACK := preload("res://scripts/traps/toy_feedback.gd")
const CLEANUP_MESS_SCRIPT := preload("res://scripts/world/interactive_cleanup_mess.gd")

@export var trap_scene: PackedScene
@export var thief_scene: PackedScene
@export var traps_container_path: NodePath
@export var enemies_container_path: NodePath
@export var characters_container_path: NodePath

var _traps_container: Node3D = null
var _enemies_container: Node3D = null
var _characters_container: Node3D = null

var _prep_duration: float = 60.0
var _prep_remaining: float = 60.0
var _thieves_to_spawn: int = 2
var _spawned_count: int = 0
var _spawn_interval: float = 3.5
var _spawn_timer: float = 0.0
var _approach_warning := 0.
var _announced := false
var _rescue_seconds: float = 28.0
var _street_spawn_z: float = -12.2
var _bounds_min: Vector2 = Vector2(-7.2, -5.2)
var _bounds_max: Vector2 = Vector2(7.2, 5.2)
var _penitence_spot: Vector3 = Vector3(-5.0, 0.0, 4.4)
var _entry_points: Array[Vector3] = []
var _exit_points: Array[Vector3] = []
var _patrol_waypoints: Array[Vector3] = []
var _entries: Array[InteractiveEntry] = []
var _initial_spawns: Dictionary = {}
var _route_markers_root: Node3D = null
var _route_reveal_remaining: float = 0.0
var _wave_roster: Array[String] = []
var _type_spawn_counts: Dictionary = {}
var _pending_model := ""
var house: Node3D
var _approaches: Array = []
var _is_ready: bool = false


func _ready() -> void:
	add_to_group("wave_director")
	add_child(preload("res://scripts/core/twin_request.gd").new())
	if not ConfigLoader.is_valid or not GameState.is_ready:
		push_error("[WaveDirector] FAIL FAST: Autoloads de configuracion/estado no validos.")
		return

	_traps_container = get_node_or_null(traps_container_path) as Node3D
	_enemies_container = get_node_or_null(enemies_container_path) as Node3D
	_characters_container = get_node_or_null(characters_container_path) as Node3D

	if _traps_container == null or _enemies_container == null or _characters_container == null:
		push_error("[WaveDirector] FAIL FAST: Faltan referencias a contenedores en escena.")
		return

	if DisplayServer.get_name() != "headless":
		preload("res://scripts/traps/scatter.gd").prepare_materials()
		TRAP_FEEDBACK.prepare_materials()
	_rebuild_house()
	_load_wave_config()
	_cache_initial_spawns()
	_cache_entries()
	_build_route_markers()

	if EventBus != null:
		EventBus.start_wave_requested.connect(_on_start_wave_requested)
		EventBus.restart_act_requested.connect(_on_restart_act_requested)
		EventBus.thief_routed.connect(_on_thief_routed)
		EventBus.route_reveal_requested.connect(_on_route_reveal_requested)
		EventBus.start_game_requested.connect(_on_start_game_requested)
		EventBus.return_to_menu_requested.connect(_on_return_to_menu_requested)
		EventBus.difficulty_changed.connect(_on_difficulty_changed)
		EventBus.phase_changed.connect(_on_phase_changed)

	_prep_remaining = _prep_duration
	EventBus.wave_progress_changed.emit(0, _thieves_to_spawn, _prep_remaining)
	_is_ready = true


func _process(delta: float) -> void:
	if not _is_ready:
		return

	if GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open:
		return

	if _route_reveal_remaining > 0.0:
		_route_reveal_remaining = maxf(0.0, _route_reveal_remaining - delta)
		if _route_reveal_remaining <= 0.0 and _route_markers_root != null:
			_route_markers_root.visible = false

	if GameState.phase == GameState.PHASE_PREP:
		if GameState.preparation_locked():
			return
		_prep_remaining = maxf(0.0, _prep_remaining - delta)
		EventBus.wave_progress_changed.emit(GameState.routed_thieves, _thieves_to_spawn, _prep_remaining)
		if _prep_remaining <= 0.0:
			_begin_siege()
	elif GameState.phase == GameState.PHASE_SIEGE:
		GameState.siege_remaining = maxf(0, GameState.siege_remaining - delta)
		if GameState.siege_remaining <= 0:
			GameState.set_phase(GameState.PHASE_CLEANUP)
			return
		if _spawned_count < _thieves_to_spawn:
			_spawn_timer -= delta
			if GameState.act>1 and not _announced and _spawn_timer>0. and _spawn_timer<=_approach_warning:
				_announced = true
				var index: int = _approaches[_spawned_count]
				EventBus.entry_warning.emit(index,_spawn_timer)
				EventBus.approach_heard.emit(str(GameState.plan.entries[index].name))
			if _spawn_timer <= 0.0:
				_spawn_next_thief()
				_schedule_next()
	elif GameState.phase == GameState.PHASE_CLEANUP:
		GameState.cleanup_remaining = maxf(0.0, GameState.cleanup_remaining - delta)
		EventBus.cleanup_progress_changed.emit(GameState.cleanup_cleaned_mess, GameState.cleanup_total_mess, GameState.cleanup_remaining)
		if GameState.cleanup_remaining <= 0.0:
			GameState.finish_express_cleanup()


func try_place_trap(trap_id: String, world_pos: Vector3, placer_id: String) -> bool:
	if not _is_ready or trap_scene == null:
		return false
	if not (GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]):
		return false
	if not GameState.consume_trap_stock(trap_id):
		return false
	return _spawn_trap_node(trap_id, world_pos, placer_id)


func place_free_chair_trap(world_pos: Vector3, placer_id: String) -> bool:
	if not _is_ready or trap_scene == null:
		return false
	if not (GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]):
		return false
	return _spawn_trap_node("silla", world_pos, placer_id)


func place_pocket_trap(trap_id: String, world_pos: Vector3, placer_id: String, recycled := false) -> bool:
	if not _is_ready or trap_scene == null:
		return false
	if not (GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]):
		return false
	return _spawn_trap_node(trap_id, world_pos, placer_id, recycled)


func _spawn_trap_node(trap_id: String, world_pos: Vector3, placer_id: String, recycled := false) -> bool:
	var clamped_pos: Vector3 = Vector3(
		clampf(world_pos.x, _bounds_min.x, _bounds_max.x),
		0.0,
		clampf(world_pos.z, _bounds_min.y, _bounds_max.y)
	)

	if GameState.act > 1:
		clamped_pos = Vector3(world_pos.x, 0, world_pos.z)
		if house.room_at(clamped_pos).is_empty():
			return false
	var trap_node: Node = trap_scene.instantiate()
	if trap_node is TrapBase:
		trap_node.trap_id = trap_id
		trap_node.placer_id = placer_id
		trap_node.recycled = recycled
	_traps_container.add_child(trap_node)
	if trap_node is Node3D:
		(trap_node as Node3D).global_position = clamped_pos
	if not trap_node is TrapBase and trap_node.has_method("setup"):
		trap_node.call("setup", trap_id)

	EventBus.trap_placed.emit(trap_id, clamped_pos, placer_id)
	return true


func _begin_siege() -> void:
	if GameState.phase != GameState.PHASE_PREP:
		return
	GameState.set_phase(GameState.PHASE_SIEGE)
	_spawned_count = 0
	_type_spawn_counts.clear()
	_approaches = GameState.plan.waves[GameState.act-1].duplicate()
	# JSON entrega reales, las puertas de la casa se indexan por entero.
	for i in _approaches.size():
		_approaches[i] = int(_approaches[i])
	# En cada nueva ala se alternan los dos posibles puntos de ingreso.
	for i in range(2,mini(6,_approaches.size())):
		# En su debut el Grandote pasa por la manguera del portón lateral.
		if GameState.act == 3 and i == 3:
			continue
		_approaches[i] = 2*(i-1) + randi_range(0,1)
	EventBus.wave_progress_changed.emit(GameState.routed_thieves, _thieves_to_spawn, 0.0)
	_spawn_next_thief()
	_schedule_next()


func _schedule_next() -> void:
	if _spawned_count>=_thieves_to_spawn:
		return
	_request_next_model()
	_announced = false
	var diff := ConfigLoader.get_difficulty(GameState.selected_difficulty)
	var gap := float(diff.get("entry_gap_seconds",15.))
	var solo := InputRouter.coop_mode==InputRouter.MODE_1P
	_approach_warning = float(diff.get("approach_warning_seconds",4.))
	# El par del frente sigue siendo una amenaza conjunta. Las demás
	# llegadas dejan tiempo de reacción y, en 1P, de cruzar la casa.
	if _spawned_count==1:
		_spawn_timer = maxf(_spawn_interval,gap*(.49 if solo else .39))
		return
	var from: Node3D = house.gateways[_approaches[_spawned_count-1]]
	var to: Node3D = house.gateways[_approaches[_spawned_count]]
	var floors := absi(house.floor_number(from.global_position)-house.floor_number(to.global_position))
	var travel := minf(5.,floors*2.5) if solo else minf(4.,floors*2.)
	var spacing := 1. if solo else .86
	# En la final, el relevo va del portón al balcón, al sótano y al
	# altillo. Dar margen para terminar una defensa antes de tomar la escalera.
	if GameState.act == 6 and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL and GameState.selected_difficulty == "banda_del_barrio" and _spawned_count >= 3:
		spacing = .96
		travel = minf(5.,floors*2.5)
		_approach_warning += minf(2.,float(floors))
	_approach_warning += travel
	_spawn_timer = gap*spacing+travel
	# Mantener una ventana para que el último ladrón pueda llegar al botín.
	var pending := _thieves_to_spawn-_spawned_count
	_spawn_timer = clampf(_spawn_timer,_spawn_interval,maxf(_spawn_interval,(GameState.siege_remaining-24.)/pending))


# Leer sólo el próximo modelo durante la preparación o entre dos entradas.
# Todavía no se instancia ningún ladrón ni se inicia su IA o su linterna.
func _request_next_model() -> void:
	if _spawned_count >= _wave_roster.size() or not _pending_model.is_empty():
		return
	var id := _wave_roster[_spawned_count]
	var path := ThiefNovato.model_path_for(ConfigLoader.get_enemy_config(id), _type_spawn_counts.get(id, 0))
	if not path.is_empty() and ResourceLoader.exists(path):
		if ResourceLoader.load_threaded_request(path,"PackedScene") == OK:
			_pending_model = path


func _take_model() -> PackedScene:
	if _pending_model.is_empty():
		return null
	var path := _pending_model
	_pending_model = ""
	return ResourceLoader.load_threaded_get(path) as PackedScene


func _exit_tree() -> void:
	_take_model()


func _spawn_next_thief() -> void:
	if thief_scene == null:
		return

	if _entries.is_empty():
		_cache_entries()

	var idx: int = _spawned_count
	var enemy_type: String = _wave_roster[idx] if idx < _wave_roster.size() else "chorro_novato"
	var variant_idx: int = int(_type_spawn_counts.get(enemy_type, 0))
	_type_spawn_counts[enemy_type] = variant_idx + 1

	var thief_node: Node = thief_scene.instantiate()
	thief_node.name = "%s_%d" % [enemy_type, idx + 1]
	if thief_node is ThiefNovato:
		var thief_typed: ThiefNovato = thief_node as ThiefNovato
		thief_typed.enemy_id = enemy_type
		thief_typed.model_variant_index = variant_idx
		thief_typed.prepared_model = _take_model()
	_enemies_container.add_child(thief_node)

	var wp_start: int = (idx * 2) % max(1, _patrol_waypoints.size())
	if GameState.act > 1:
		var index := int(_approaches[idx])
		var access: InteractiveEntry = house.gateways[index]
		var obj: Node3D = house.items[index]
		var start := access.global_position + access.outside_offset.normalized() * (4.9 if index < 2 else 2.55)
		var intruder := thief_node as ThiefNovato
		intruder.global_position = start
		intruder.house = house
		intruder.loot = obj
		intruder.setup_entry(access, [], obj.global_position, _rescue_seconds)
		EventBus.entry_warning.emit(index,0.)
		EventBus.approach_heard.emit(str(GameState.plan.entries[index].name))
	elif not _entries.is_empty():
		var entry: InteractiveEntry = _entries[idx % _entries.size()]
		var spawn_pos: Vector3 = Vector3(entry.get_outside_position().x, 0.0, _street_spawn_z)
		if thief_node is Node3D:
			(thief_node as Node3D).global_position = spawn_pos
		if thief_node is ThiefNovato:
			(thief_node as ThiefNovato).setup_entry(entry, _patrol_waypoints, _penitence_spot, _rescue_seconds, wp_start)
	elif not _entry_points.is_empty():
		var fallback_entry: Vector3 = _entry_points[idx % _entry_points.size()]
		var fallback_exit: Vector3 = _exit_points[idx % _exit_points.size()] if not _exit_points.is_empty() else fallback_entry
		if thief_node is Node3D:
			(thief_node as Node3D).global_position = fallback_entry
		if thief_node is ThiefNovato:
			(thief_node as ThiefNovato).setup_route(fallback_exit, _patrol_waypoints, _penitence_spot, _rescue_seconds, wp_start)

	_spawned_count += 1


func _on_start_wave_requested() -> void:
	if GameState.phase != GameState.PHASE_PREP:
		return
	if GameState.preparation_locked():
		var prompt_pos: Vector3 = Vector3.ZERO
		for node: Node in get_tree().get_nodes_in_group("twins"):
			if node is BaseCharacter and (node as BaseCharacter).is_controlled:
				prompt_pos = (node as Node3D).global_position + Vector3(0.0, 1.4, 0.0)
				break
		if EventBus != null:
			EventBus.onomatopoeia_requested.emit("TUT_LOCKED_START", prompt_pos, Color("#fbbf24"))
		return
	_prep_remaining = 0.0
	_begin_siege()


func _on_restart_act_requested() -> void:
	if GameState.in_prologue:
		return
	if GameState.can_advance():
		GameState.act += 1
	elif GameState.phase == GameState.PHASE_VICTORY:
		GameState.act = 1
	GameState.act = clampi(GameState.act,1,GameState.unlocked_act)
	_reset_world_actors(false)


func _on_start_game_requested() -> void:
	GameState.act = clampi(GameState.act,1,GameState.unlocked_act)
	_reset_world_actors(false)


func _on_return_to_menu_requested() -> void:
	GameState.act = 1
	_reset_world_actors(true)


func _on_difficulty_changed(_diff_key: String) -> void:
	_refresh_difficulty_numbers()


func _on_phase_changed(new_phase: String) -> void:
	# Abandonar/reiniciar un acto también debe soltar su solicitud de carga.
	if new_phase != GameState.PHASE_SIEGE:
		_take_model()
	if new_phase == GameState.PHASE_PREP:
		_request_next_model()
	if new_phase == GameState.PHASE_CLEANUP:
		_start_express_cleanup()


func _rebuild_house() -> void:
	if house != null:
		remove_child(house)
		house.queue_free()
	house = preload("res://scripts/world/house_expansion.gd").new()
	house.name = "House"
	add_child(house)
	house.build(get_node("../Act1LivingDining"), GameState.act)


func _reset_world_actors(start_in_menu: bool) -> void:
	_refresh_difficulty_numbers()
	for child: Node in _traps_container.get_children():
		child.queue_free()
	for child: Node in _enemies_container.get_children():
		child.queue_free()
	for node: Node in get_tree().get_nodes_in_group("gas_clouds"):
		node.queue_free()
	_route_reveal_remaining = 0.0
	if _route_markers_root != null:
		_route_markers_root.visible = false

	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if node is InteractableBase:
			(node as InteractableBase).reset_interactable()

	for child: Node in _characters_container.get_children():
		if child is BaseCharacter:
			var twin: BaseCharacter = child as BaseCharacter
			var spawn_pos: Vector3 = _initial_spawns.get(twin.character_id, twin.global_position)
			twin.reset_for_act(spawn_pos)
			if GameState.act > 1:
				var extra := [["bloques","alarma"],["harina","bloques"],["alarma","harina"],["red","alarma"],["harina","red"]]
				twin.add_pocket_item(extra[GameState.act-2][int(twin.character_id == "constantino")],1)

	_rebuild_house()
	_cache_entries()
	_route_markers_root.queue_free()
	_build_route_markers()
	get_node("../Tiimo")._on_restart_act_requested()
	_spawned_count = 0
	_type_spawn_counts.clear()
	_spawn_timer = 0.0
	_prep_remaining = _prep_duration
	if EventBus != null:
		EventBus.power_restored_changed.emit(false)
	GameState.reset_for_act1(start_in_menu)
	EventBus.wave_progress_changed.emit(0, _thieves_to_spawn, _prep_remaining)


func _start_express_cleanup() -> void:
	for child: Node in _enemies_container.get_children():
		child.queue_free()
	for node: Node in get_tree().get_nodes_in_group("gas_clouds"):
		node.queue_free()

	var cleanup_cfg: Dictionary = ConfigLoader.get_express_cleanup_config()
	var timings_cfg: Dictionary = ConfigLoader.get_gameplay_timings_config()
	var min_mess: int = int(cleanup_cfg.get("min_mess_count", 3))
	var max_mess: int = int(cleanup_cfg.get("max_mess_count", 6))
	var duration_sec: float = float(timings_cfg.get("express_cleanup_seconds", 15.0))

	var mess_positions: Array[Vector3] = []
	for child: Node in _traps_container.get_children():
		if child is TrapBase:
			mess_positions.append((child as Node3D).global_position)
		child.queue_free()

	for raw_pos: Variant in cleanup_cfg.get("default_mess_spots", []):
		if mess_positions.size() >= min_mess:
			break
		if raw_pos is Array:
			var spot: Vector3 = _vec3_from_array(raw_pos as Array)
			mess_positions.append(spot)

	var target_count: int = clampi(mess_positions.size(), min_mess, max_mess)
	# En el living siguen siendo 15 s. Contar el traslado al piso de la
	# limpieza y los tramos adicionales entre los extremos del recorrido.
	var bottom: int = house.floor_number(mess_positions[0])
	var top := bottom
	for i: int in range(target_count):
		var level: int = house.floor_number(mess_positions[i])
		bottom = mini(bottom,level)
		top = maxi(top,level)
		var mess: InteractiveCleanupMess = CLEANUP_MESS_SCRIPT.new()
		mess.name = "CleanupMess_%d" % (i + 1)
		_traps_container.add_child(mess)
		mess.global_position = Vector3(mess_positions[i].x, 0.0, mess_positions[i].z)

	if EventBus != null:
		EventBus.power_restored_changed.emit(true)
		var active_twin: Node3D = _get_active_twin_node()
		if active_twin != null:
			EventBus.onomatopoeia_requested.emit("ONOM_POWER_BACK", active_twin.global_position + Vector3(0.0, 1.8, 0.0), Color("#facc15"))
	var approach := 4
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if twin.is_captured:
			duration_sec += 5.
			continue
		var floor_id: int = house.floor_number(twin.global_position)
		approach = mini(approach,mini(absi(floor_id-bottom),absi(floor_id-top)))
	duration_sec += 5.*(top-bottom+approach)
	GameState.begin_express_cleanup(target_count, duration_sec)


func _get_active_twin_node() -> Node3D:
	for child: Node in _characters_container.get_children():
		if child is BaseCharacter and (child as BaseCharacter).is_controlled:
			return child as Node3D
	return null


func _refresh_difficulty_numbers() -> void:
	_wave_roster = GameState.wave_roster()
	_thieves_to_spawn = maxi(2, _wave_roster.size())
	_prep_duration = GameState.preparation_seconds(GameState.act)
	var wave := ConfigLoader.get_act1_wave_config()
	_rescue_seconds = float(wave.get("rescue_seconds",28.))
	if InputRouter.coop_mode == InputRouter.MODE_1P:
		_rescue_seconds += float(wave.get("solo_rescue_extra",0.))


func _on_thief_routed(_thief_name: String) -> void:
	EventBus.wave_progress_changed.emit(GameState.routed_thieves, _thieves_to_spawn, 0.0)


func _on_route_reveal_requested(duration_seconds: float) -> void:
	_route_reveal_remaining = maxf(_route_reveal_remaining, duration_seconds)
	if _route_markers_root != null:
		_route_markers_root.visible = true


func _build_route_markers() -> void:
	_route_markers_root = Node3D.new()
	_route_markers_root.name = "RouteMarkers"
	_route_markers_root.visible = false
	add_child(_route_markers_root)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.74, 0.97, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(0.22, 0.74, 0.97, 1.0)
	mat.emission_energy_multiplier = 1.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var points := _patrol_waypoints.duplicate()
	if GameState.act > 1:
		points.clear()
		for index in house.gateways:
			var entry: InteractiveEntry = house.gateways[index]
			var track: PackedVector3Array = house.path(entry.get_inside_position(),house.items[index].global_position)
			for i in range(0,track.size(),3):
				points.append(track[i])
	for wp: Vector3 in points:
		var marker: MeshInstance3D = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.25
		torus.outer_radius = 0.38
		marker.mesh = torus
		marker.scale = Vector3(1.0, 0.15, 1.0)
		marker.position = Vector3(wp.x, 0.04, wp.z)
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.material_override = mat
		_route_markers_root.add_child(marker)


func _cache_initial_spawns() -> void:
	_initial_spawns.clear()
	for child: Node in _characters_container.get_children():
		if child is BaseCharacter:
			var twin: BaseCharacter = child as BaseCharacter
			_initial_spawns[twin.character_id] = twin.global_position


func _cache_entries() -> void:
	_entries.clear()
	var window_entry: InteractiveEntry = null
	var door_entry: InteractiveEntry = null
	for node: Node in get_tree().get_nodes_in_group("entries"):
		if node is InteractiveEntry:
			var entry: InteractiveEntry = node as InteractiveEntry
			if entry.entry_id == "front_window":
				window_entry = entry
			elif entry.entry_id == "front_door":
				door_entry = entry
			else:
				_entries.append(entry)
	if window_entry != null:
		_entries.insert(0, window_entry)
	if door_entry != null:
		_entries.append(door_entry)


func _load_wave_config() -> void:
	var cfg: Dictionary = ConfigLoader.get_act1_wave_config()
	_refresh_difficulty_numbers()
	_spawn_interval = float(cfg.get("spawn_interval_seconds", 3.5))
	_street_spawn_z = float(cfg.get("street_spawn_z", -12.2))

	var min_arr: Array = cfg.get("room_bounds_min", [-7.2, -5.2])
	var max_arr: Array = cfg.get("room_bounds_max", [7.2, 5.2])
	if min_arr.size() >= 2:
		_bounds_min = Vector2(float(min_arr[0]), float(min_arr[1]))
	if max_arr.size() >= 2:
		_bounds_max = Vector2(float(max_arr[0]), float(max_arr[1]))

	_penitence_spot = _vec3_from_array(cfg.get("penitence_spot", [-5.0, 0.0, 4.4]))
	_entry_points = _vec3_list(cfg.get("entry_points", []))
	_exit_points = _vec3_list(cfg.get("exit_points", []))
	_patrol_waypoints = _vec3_list(cfg.get("patrol_waypoints", []))


func _vec3_list(raw_list: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for item: Variant in raw_list:
		if item is Array:
			result.append(_vec3_from_array(item as Array))
	return result


func _vec3_from_array(arr: Array) -> Vector3:
	if arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
