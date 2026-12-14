extends Node3D
## Autos del barrio. Los dos modelos estacionados de Tripo conservan las texturas originales.
const MODELS := preload("res://assets/models/props/prologue_street.glb")
const COMPACT := preload("res://assets/models/props/barrio_compacto.glb")
const MINIVAN := preload("res://assets/models/props/barrio_minivan.glb")
const HOME := preload("res://scripts/world/home_furniture.gd")
const TIRE_RADIUS := .385

var wheels: Array[MeshInstance3D] = []


static func park(parent: Node3D, at: Vector3, heading: float, minivan: bool, paint: Color) -> void:
	var model := (MINIVAN if minivan else COMPACT).instantiate() as Node3D
	parent.add_child(model)
	model.position = at
	model.rotation.y = heading+(PI*.5 if minivan else 0.)
	model.scale = Vector3.ONE*(3.49 if minivan else 4.45)
	var shell := model.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var original := shell.mesh.surface_get_material(0) as StandardMaterial3D
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/car_paint.gdshader")
	finish.set_shader_parameter("base",original.albedo_texture)
	finish.set_shader_parameter("paint",paint)
	shell.material_override = finish
	var shadow := Node3D.new()
	parent.add_child(shadow)
	shadow.position = at
	shadow.rotation.y = heading
	HOME.contact(shadow,Vector3.ZERO,Vector2(3.,4.85 if minivan else 6.))


func setup(color: Color) -> void:
	var source := MODELS.instantiate()
	var body := MeshInstance3D.new()
	body.mesh = source.find_child("Familiar",true,false).mesh
	body.name = "Carroceria"
	add_child(body)
	for i in body.mesh.get_surface_count():
		var mat := body.mesh.surface_get_material(i) as StandardMaterial3D
		var finish := mat.duplicate() as StandardMaterial3D
		match mat.resource_name:
			"Cherry":
				finish.albedo_color = color
			"Maroon":
				finish.albedo_color = color.darkened(.29)
			"Glass":
				finish.albedo_color = Color("#1f344a")
				finish.roughness = .18
			"Headlamp","Tail":
				finish.emission_enabled = true
				finish.emission = Color("#ffeabb") if mat.resource_name=="Headlamp" else Color("#ff3235")
				finish.emission_energy_multiplier = 3.4 if mat.resource_name=="Headlamp" else 1.41
			_:
				continue
		body.set_surface_override_material(i,finish)
	var tire: Mesh = source.find_child("Rueda",true,false).mesh
	for side in [-1.,1.]:
		for z in [-1.414,1.418]:
			var wheel := MeshInstance3D.new()
			wheel.mesh = tire
			wheel.position = Vector3(side*1.03,.383,z)
			add_child(wheel)
			wheels.append(wheel)
	source.free()
	HOME.contact(self,Vector3.ZERO,Vector2(3.19,5.88))
	travel(0.)


func travel(meters: float) -> void:
	var roll := Basis(Vector3.RIGHT,-meters/(TIRE_RADIUS*scale.x))
	for tire in wheels:
		tire.basis = roll*Basis(Vector3.UP,PI if tire.position.x<0 else 0.)
