extends Node3D
## Asiento temporal de la zona de captura. No consume las sillas de las trampas.

var _loops: Array[MeshInstance3D] = []


func _ready() -> void:
	top_level = true
	rotation.y = PI
	var wood := Color("#874626")
	for x: float in [-0.19, 0.19]:
		_piece(Vector3(x, 0.10, 0.065), Vector3(0.05, 0.20, 0.05), wood)
		_piece(Vector3(x, 0.34, 0.36), Vector3(0.05, 0.68, 0.05), wood)
	_piece(Vector3(0, 0.188, 0.205), Vector3(0.46, 0.06, 0.39), Color("#b46a34"))
	_piece(Vector3(0, 0.219, 0.195), Vector3(0.42, 0.04, 0.36), Color("#a33328"))
	_piece(Vector3(0, 0.59, 0.36), Vector3(0.43, 0.13, 0.055), Color("#b46a34"))
	for i in 3:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.202
		ring.outer_radius = 0.242
		ring.rings = 32
		ring.ring_segments = 8
		var loop := _mesh(ring, Color("#ffcf70") if i != 1 else Color("#db9136"))
		loop.rotation.z = 0.075 if i == 1 else -0.06
		_loops.append(loop)


func _piece(at: Vector3, size: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh(box, color).position = at


func _mesh(mesh: Mesh, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.86
	part.mesh = mesh
	part.material_override = mat
	add_child(part)
	return part


func set_loops(amount: float) -> void:
	for i in _loops.size():
		var loop := _loops[i]
		var tight := smoothstep(0.0, 1.0, amount * 3.0 - i)
		loop.visible = tight > 0.01
		loop.position = Vector3(0, (0.406 + i * 0.043) * tight, 0.20)
		loop.scale = Vector3(1.28 - 0.28 * tight, 1, 1.15 - 0.32 * tight)
