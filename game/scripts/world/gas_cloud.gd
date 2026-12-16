class_name GasCloud
extends Node3D
## Nube verde temporal generada por Pedo de Nervios o Pedo a Voluntad (gas cómico).

var radius: float = 2.5
var duration: float = 4.0
var moral_damage: float = 20.0
var stun_seconds: float = 2.0

var _elapsed: float = 0.0
var _hit_thieves: Dictionary = {}
var _awarded := false
var _author := ""
const FAN_DISTANCE := 1.85
const FAN_RADIUS := 6.5
const FAN_SPREAD_SECONDS := 1.6
var _fan_room := Rect2()
var _fan_awarded := false
var _wind_retreats := 0
var _drift: Array[Vector3] = []
const PUFF_SHADER := preload("res://shaders/comic_puff.gdshader")
const PUFF_COUNT := 11
var _puffs: Array[MeshInstance3D] = []
var _mat := ShaderMaterial.new()


func setup(p_radius: float, p_duration: float, p_moral_damage: float, p_stun_seconds: float, creator := "") -> void:
	_author = creator
	radius = p_radius
	duration = maxf(0.5, p_duration)
	moral_damage = p_moral_damage
	stun_seconds = p_stun_seconds


func _ready() -> void:
	add_to_group("gas_clouds")
	_mat.shader = PUFF_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _mat
	_add_puffs(quad,PUFF_COUNT)


func _add_puffs(quad: QuadMesh, count: int) -> void:
	for i in count:
		var puff := MeshInstance3D.new()
		puff.mesh = quad
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.extra_cull_margin = 0.8
		add_child(puff)
		_puffs.append(puff)


func _try_fan() -> void:
	var director = get_tree().get_first_node_in_group("wave_director")
	if not director or not is_instance_valid(director.house):
		return
	var house = director.house
	var room: Dictionary = house.room_at(global_position)
	if room.is_empty():
		return
	var bounds := Rect2(room.x + int(room.floor)*house.STRIDE,room.z,room.width,room.depth)
	var nearest: TrapBase
	var reach := FAN_DISTANCE
	for trap: TrapBase in get_tree().get_nodes_in_group("floor_traps"):
		if not trap._fan_available or trap.is_queued_for_deletion():
			continue
		var p := trap.global_position
		var distance := global_position.distance_to(p)
		if distance > reach or not bounds.has_point(Vector2(p.x,p.z)) or not _clear_path(p,.42):
			continue
		nearest = trap
		reach = distance
	if not nearest or not nearest.fan_gas(global_position):
		return
	_fan_room = bounds
	# El borde del humo sigue la habitación. Se recortan las trayectorias una
	# sola vez contra paredes y muebles. Los impactos comprueban el paso en vivo.
	var origin := Vector2(global_position.x,global_position.z)
	var start := global_position + Vector3.UP*.84
	for i in 24:
		var end := origin + Vector2.from_angle(i*TAU/24.)*FAN_RADIUS
		end = end.clamp(bounds.position,bounds.end)
		var offset := Vector3(end.x-origin.x,0.,end.y-origin.y)
		if offset.length() <= radius:
			continue
		var path := _ray(start,start+offset)
		if not path.is_empty():
			offset = path.position-start
		if offset.length()>radius:
			_drift.append(offset.limit_length(offset.length()-.35))
	_add_puffs(_puffs[0].mesh,_drift.size())


func _wind_radius() -> float:
	return lerpf(radius,FAN_RADIUS,smoothstep(0.,FAN_SPREAD_SECONDS,_elapsed))


func _animate_puffs(t: float) -> void:
	var spread := smoothstep(0.0, 0.32, _elapsed)
	var fade := 1.0 - smoothstep(0.72, 1.0, t)
	_mat.set_shader_parameter("opacity", spread * fade * 0.90)
	for i in PUFF_COUNT:
		var phase := TAU * i / PUFF_COUNT
		var bob := sin(phase * 3.0 + _elapsed * 3.6)
		var angle := phase + 0.11 * _elapsed
		var distance := radius * (0.40 + 0.34 * spread + 0.065 * bob)
		var height := 0.43 + 0.13 * bob + 0.40 * (1.0 - fade)
		var puff := _puffs[i]
		puff.position = Vector3(cos(angle) * distance, height, sin(angle) * distance)
		var size := radius * (0.34 + 0.07 * cos(phase * 5.0) + 0.03 * bob)
		puff.scale = Vector3.ONE * size * lerpf(0.45, 1.0, spread)
	for i in _drift.size():
		var puff := _puffs[PUFF_COUNT+i]
		var bob := sin(i*2.3 + _elapsed*3.6)
		puff.position = _drift[i].limit_length(_wind_radius()) + Vector3.UP*(.55 + bob*.17)
		puff.scale = Vector3.ONE * spread * (1.15 + bob*.19)


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	# La posición final se asigna después de añadir la nube a la escena.
	if _elapsed == 0. and _author == InputRouter.CHAR_CONSTANTINO and GameState.phase == GameState.PHASE_SIEGE:
		_try_fan()
	_elapsed += delta
	if _elapsed >= duration:
		queue_free()
		return

	_animate_puffs(_elapsed / duration)

	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is ThiefNovato):
			continue
		var thief: ThiefNovato = node as ThiefNovato
		if not thief.can_trigger_trap():
			continue
		var id: int = thief.get_instance_id()
		if _hit_thieves.has(id):
			continue
		var dist_xz: float = Vector2(thief.global_position.x - global_position.x, thief.global_position.z - global_position.z).length()
		var carried := dist_xz > radius
		if carried and (not _fan_room.has_point(Vector2(thief.global_position.x,thief.global_position.z)) or dist_xz > _wind_radius()):
			continue
		if not _clear_path(thief.global_position,.84):
			continue
		_hit_thieves[id] = true
		var strength := .65 if carried else 1.
		if not thief.apply_gas_hit(moral_damage*strength,stun_seconds*strength) or GameState.phase != GameState.PHASE_SIEGE:
			continue
		# Sólo esta nube y sólo retiradas provocadas por el impacto. El radio
		# ampliado existe si la habilidad de Constantino activó el ventilador.
		if _fan_room.has_area() and thief.is_fleeing():
			_wind_retreats += 1
			if _wind_retreats == 3:
				GameState.album.unlock("wind")
		if not _awarded:
			_awarded = true
			GameState.reward_twin(_author,"comedic_skill")
		if carried and not _fan_awarded:
			_fan_awarded = true
			GameState.reward_twin(InputRouter.CHAR_MAXIMO,"twin_ambush")


func _clear_path(point: Vector3, height: float) -> bool:
	var up := Vector3.UP*height
	return _ray(global_position+up,point+up).is_empty()


func _ray(start: Vector3, end: Vector3) -> Dictionary:
	# Un gemelo entre la nube y el ladrón no tapa el paso. Un muro sí.
	var skip: Array[RID] = []
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		skip.append(twin.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(start,end,1,skip)
	return get_world_3d().direct_space_state.intersect_ray(ray)
