extends Node3D
## La carcasa y la luz comparten el mismo eje (-Z) y el mismo punto de salida.
## Se instancia bajo VisualRoot, fuera de la escala y la rotación de la muñeca.

const LENS_Z := -0.129
const Solid := preload("res://scripts/characters/grip_solid.gd")
var _solved := false
var _skeleton: Skeleton3D
var _wrist: int
var _knuckle: int
var _finger: int
var _light_root: Node3D
var _pitch: float
var _lens := StandardMaterial3D.new()
var _lit := false


func setup(skeleton: Skeleton3D, wrist: int, light_root: Node3D, pitch: float, size: float) -> void:
	name = "HandFlashlight"
	_skeleton = skeleton
	_wrist = wrist
	_knuckle = skeleton.find_bone("RightMiddleProximal")
	_finger = skeleton.find_bone("RightMiddleIntermediate")
	_light_root = light_root
	_pitch = pitch
	scale = Vector3.ONE * size

	var body := StandardMaterial3D.new()
	body.albedo_color = Color("#273950")
	body.roughness = 0.58
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color("#f4b84b")
	trim.metallic = 0.2
	var rim := StandardMaterial3D.new()
	rim.albedo_color = Color("#92a6b9")
	rim.metallic = 0.55
	_lens.emission = Color("#fff1aa")
	_lens.emission_energy_multiplier = 1.4
	_lens.albedo_color = Color("#475569")
	_part("Grip", 0.0, 0.137, 0.017, 0.017, body)
	_part("Cap", 0.065, 0.014, 0.020, 0.020, rim)
	_part("Band", -0.058, 0.013, 0.021, 0.021, trim)
	_part("Head", -0.087, 0.046, 0.035, 0.020, body)
	_part("Bezel", -0.118, 0.016, 0.036, 0.036, trim)
	_part("Lens", LENS_Z + 0.002, 0.005, 0.030, 0.030, _lens)
	var overlay := skeleton.get_node_or_null("OverlayModifier")
	if overlay:
		overlay.hand_light = self
	skeleton.skeleton_updated.connect(_sync_grip)


func _part(label: String, z: float, length: float, front: float, back: float, mat: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	var shape := CylinderMesh.new()
	shape.radial_segments = 16
	shape.rings = 1
	shape.top_radius = front
	shape.bottom_radius = back
	shape.height = length
	part.mesh = shape
	part.material_override = mat
	part.position.z = z
	part.rotation.x = -PI / 2.0
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)


func set_held(held: bool, lit: bool) -> void:
	visible = held
	_solved = false
	_light_root.visible = held and lit
	if _lit != lit:
		_lit = lit
		_lens.emission_enabled = lit
		_lens.albedo_color = Color("#fff3b0") if lit else Color("#475569")


# El brazo manda el haz. Ajustar la carcasa a su palma evita una dependencia
# circular entre el centro del mango y la flexión del dedo mayor.
func fit_handle(hand, solver) -> void:
	var wrist := _skeleton.get_bone_global_pose(_wrist).origin
	var palm: Basis = hand.frame(_skeleton)
	var center := _skeleton.to_global(wrist+(palm.y*.86+palm.z*.99+palm.x*.045)*hand.length)
	rotation.x = _pitch if _lit else deg_to_rad(-55.0)
	var axis := global_basis.z
	var grip := Solid.capsule(center-axis*.0515,center+axis*.0515,.017*axis.length())
	var bezel := Solid.capsule(center-axis*.088,center-axis*.098,.033*axis.length())
	var offset: Vector3 = hand.physics.resolve(_skeleton,hand,solver,{"solid":grip,"obstacles":[bezel],"wrap":true},true)
	global_position = center+offset
	_solved = true


func _sync_grip() -> void:
	if not visible or not is_inside_tree():
		return
	if _solved:
		_light_root.position = transform * Vector3(0.0, 0.0, LENS_Z)
		return
	var wrist := _skeleton.get_bone_global_pose(_wrist).origin
	var grip := wrist
	if _knuckle >= 0:
		var knuckle := _skeleton.get_bone_global_pose(_knuckle).origin
		if _finger >= 0:
			knuckle = knuckle.lerp(_skeleton.get_bone_global_pose(_finger).origin, 0.55)
		grip = wrist.lerp(knuckle, 0.78)
	else:
		var elbow := _skeleton.get_bone_parent(_wrist)
		if elbow >= 0:
			grip += (wrist - _skeleton.get_bone_global_pose(elbow).origin) * 0.32
	global_position = _skeleton.to_global(grip)
	rotation.x = _pitch if _lit else deg_to_rad(-55.0)
	_light_root.position = transform * Vector3(0.0, 0.0, LENS_Z)
