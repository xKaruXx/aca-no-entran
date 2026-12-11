class_name InteractiveCleanupMess
extends InteractableBase
## Objeto desordenado que debe limpiarse durante los 15s de Limpieza Exprés antes de que vuelvan Papá y Mamá.

var _is_cleaned: bool = false
var _clean_exp_reward: int = 60
var _beacon_mesh: MeshInstance3D = null
var _pulse_phase: float = 0.0


func _ready() -> void:
	super._ready()
	add_to_group("cleanup_mess")
	interact_radius = 2.0
	if ConfigLoader.is_valid:
		var cfg: Dictionary = ConfigLoader.get_express_cleanup_config()
		_clean_exp_reward = int(cfg.get("clean_exp_reward", 60))
	_build_visual()


func _process(delta: float) -> void:
	if _is_cleaned or _beacon_mesh == null:
		return
	_pulse_phase += delta * 6.0
	_beacon_mesh.position.y = 0.55 + sin(_pulse_phase) * 0.1


func can_interact(actor: BaseCharacter) -> bool:
	if _is_cleaned or actor.is_captured or actor.is_hidden:
		return false
	return GameState != null and GameState.phase == GameState.PHASE_CLEANUP


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_CLEAN_MESS")


func interact(_actor: BaseCharacter) -> bool:
	if _is_cleaned:
		return false
	if GameState == null or GameState.phase != GameState.PHASE_CLEANUP:
		return false

	_is_cleaned = true
	if GameState != null:
		GameState.add_raw_exp(_clean_exp_reward, "cleanup")
		GameState.register_cleanup_cleaned()
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_CLEANED", get_prompt_world_pos(), Color("#22c55e"))
	queue_free()
	return true


func _build_visual() -> void:
	var box: MeshInstance3D = MeshInstance3D.new()
	var mesh_box: BoxMesh = BoxMesh.new()
	mesh_box.size = Vector3(0.55, 0.24, 0.45)
	box.mesh = mesh_box
	box.position.y = 0.12
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color("#d97706")
	mat.roughness = 0.78
	box.material_override = mat
	add_child(box)

	_beacon_mesh = MeshInstance3D.new()
	var sp: SphereMesh = SphereMesh.new()
	sp.radius = 0.14
	sp.height = 0.28
	_beacon_mesh.mesh = sp
	_beacon_mesh.position.y = 0.55
	_beacon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow_mat: StandardMaterial3D = StandardMaterial3D.new()
	glow_mat.albedo_color = Color("#fde047")
	glow_mat.emission_enabled = true
	glow_mat.emission = Color("#facc15")
	glow_mat.emission_energy_multiplier = 1.8
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mesh.material_override = glow_mat
	add_child(_beacon_mesh)
