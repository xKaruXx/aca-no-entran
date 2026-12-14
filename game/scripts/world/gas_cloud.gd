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
	for i in PUFF_COUNT:
		var puff := MeshInstance3D.new()
		puff.mesh = quad
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.extra_cull_margin = 0.8
		add_child(puff)
		_puffs.append(puff)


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


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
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
		if dist_xz <= radius and _clear_path(thief):
			_hit_thieves[id] = true
			if thief.apply_gas_hit(moral_damage, stun_seconds) and not _awarded and GameState.phase==GameState.PHASE_SIEGE:
				_awarded = true
				GameState.reward_twin(_author,"comedic_skill")


func _clear_path(thief: ThiefNovato) -> bool:
	# Un gemelo entre la nube y el ladrón no tapa el paso. Un muro sí.
	var skip: Array[RID] = [thief.get_rid()]
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		skip.append(twin.get_rid())
	var height := Vector3.UP*.84
	var ray := PhysicsRayQueryParameters3D.create(global_position+height,thief.global_position+height,1,skip)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
