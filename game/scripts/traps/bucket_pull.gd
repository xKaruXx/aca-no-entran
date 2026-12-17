extends Node3D
## Tirador de juguete. Los puntos que siguen las manos también son los
## centros de las piezas visibles. La luz se apaga al gastar el agua.
const REST := Vector3(-.269,.872,-.043)
const HANDLE := Vector3(0.,1.014,.037)
var grip := Node3D.new()
var line: MeshInstance3D
var indicator := StandardMaterial3D.new()


func _ready() -> void:
	var sea := _paint("#246da2")
	var mint := _paint("#52e4d2")
	var lemon := _paint("#ffbf22")
	var coral := _paint("#ef493d")
	var cream := _paint("#fff2ca")
	var navy := _paint("#1c365e")
	_capsule(self,REST+Vector3.FORWARD*.114,.066,.26,sea,Vector3.BACK)
	_capsule(self,REST,.049,.224,mint,Vector3.UP)
	_capsule(self,Vector3(0.,1.214,-.138),.108,.35,navy,Vector3.BACK)
	_capsule(self,Vector3(0.,1.214,-.008),.09,.236,sea)
	indicator.albedo_color = Color("#80edff")
	indicator.emission_enabled = true
	_capsule(self,Vector3(0.,1.214,.074),.055,.13,indicator)
	_capsule(self,Vector3(-.015,1.235,.124),.011,.027,cream)
	_capsule(self,Vector3(0.,1.879,-.075),.011,1.32,cream,Vector3.UP)
	line = _capsule(self,Vector3.ZERO,.012,1.,lemon,Vector3.UP)
	add_child(grip)
	_capsule(grip,Vector3.ZERO,.019,.21,lemon)
	for side in [-1.,1.]:
		_capsule(grip,Vector3(.091*side,0.,0.),.031,.071,coral)
		var arm := _capsule(grip,Vector3(.046*side,.051,0.),.013,.161,cream,Vector3.UP)
		arm.rotation.z = .72*side
	_capsule(grip,Vector3.UP*.103,.026,.065,coral)
	pose(0.)


func pose(t: float) -> void:
	grip.position = HANDLE + Vector3(0.,-.262,.036)*t
	var a := grip.position + Vector3.UP*.103
	var b := Vector3(0.,1.163,.037)
	line.position = (a+b)*.5
	line.rotation.x = atan2(b.z-a.z,b.y-a.y)
	line.scale.y = a.distance_to(b)


func light(color: Color) -> void:
	indicator.albedo_color = color
	indicator.emission = color
	indicator.emission_energy_multiplier = 1.22


func _paint(tint: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.roughness = .38
	return mat


func _capsule(parent: Node3D, at: Vector3, radius: float, height: float, paint: Material, axis := Vector3.RIGHT) -> MeshInstance3D:
	var shape := CapsuleMesh.new()
	shape.radius = radius
	shape.height = height
	shape.radial_segments = 12
	shape.rings = 4
	shape.material = paint
	var part := MeshInstance3D.new()
	part.mesh = shape
	parent.add_child(part)
	part.position = at
	if axis == Vector3.RIGHT:
		part.rotation.z = PI*.5
	elif axis == Vector3.BACK:
		part.rotation.x = PI*.5
	return part
