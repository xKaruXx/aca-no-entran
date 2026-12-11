class_name GasCloud
extends Node3D
## Nube verde temporal generada por Pedo de Nervios o Pedo a Voluntad (gas cómico).

var radius: float = 2.5
var duration: float = 4.0
var moral_damage: float = 20.0
var stun_seconds: float = 2.0

var _elapsed: float = 0.0
var _hit_thieves: Dictionary = {}
var _mesh: MeshInstance3D = null
var _mat: StandardMaterial3D = null


func setup(p_radius: float, p_duration: float, p_moral_damage: float, p_stun_seconds: float) -> void:
	radius = p_radius
	duration = maxf(0.5, p_duration)
	moral_damage = p_moral_damage
	stun_seconds = p_stun_seconds


func _ready() -> void:
	add_to_group("gas_clouds")
	_mesh = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = radius * 0.62
	sphere.height = radius * 0.9
	_mesh.mesh = sphere
	_mesh.position.y = 0.65
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.32, 0.85, 0.34, 0.36)
	_mat.emission_enabled = true
	_mat.emission = Color(0.28, 0.82, 0.30, 1.0)
	_mat.emission_energy_multiplier = 0.85
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh.material_override = _mat
	add_child(_mesh)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= duration:
		queue_free()
		return

	var t: float = _elapsed / duration
	if _mesh != null:
		var pulse: float = 1.0 + sin(_elapsed * 7.5) * 0.08
		_mesh.scale = Vector3(pulse, 0.85 + sin(_elapsed * 5.0) * 0.06, pulse)
	if _mat != null:
		_mat.albedo_color.a = clampf((1.0 - t) * 0.42, 0.05, 0.42)

	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is ThiefNovato):
			continue
		var thief: ThiefNovato = node as ThiefNovato
		if thief.is_fleeing():
			continue
		var id: int = thief.get_instance_id()
		if _hit_thieves.has(id):
			continue
		var dist_xz: float = Vector2(thief.global_position.x - global_position.x, thief.global_position.z - global_position.z).length()
		if dist_xz <= radius:
			_hit_thieves[id] = true
			thief.apply_gas_hit(moral_damage, stun_seconds)
