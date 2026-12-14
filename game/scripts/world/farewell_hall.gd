extends Node3D
## Recibidor de la despedida. Todo queda en el mundo de la viñeta.
const HOME := preload("res://scripts/world/home_furniture.gd")
const CENTER := .13
const HALF_OPENING := .74
const WALL := -.70


func _ready() -> void:
	_entry()
	_furnish()
	_neighborhood()


func _panel(at: Vector3, size: Vector3, finish: Material, parent: Node3D = self) -> void:
	var panel := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	panel.mesh = box
	panel.material_override = finish
	panel.position = at
	parent.add_child(panel)


func _entry() -> void:
	var floorboards := ShaderMaterial.new()
	floorboards.shader = preload("res://shaders/stylized_wood_floor.gdshader")
	_panel(Vector3(0,-.045,1.23),Vector3(6,.09,4.),floorboards)
	var plaster := ShaderMaterial.new()
	plaster.shader = preload("res://shaders/stylized_plaster_wall.gdshader")
	plaster.set_shader_parameter("wall_color",Color("#c29068"))
	plaster.set_shader_parameter("wall_top_y",2.65)
	var oak := ShaderMaterial.new()
	oak.shader = preload("res://shaders/stylized_toon_prop.gdshader")
	oak.set_shader_parameter("albedo_color",Color("#925432"))
	oak.set_shader_parameter("finish",1)
	for sign_x in [-1.,1.]:
		var x := CENTER + float(sign_x)*(HALF_OPENING+1.)
		_panel(Vector3(x,1.33,WALL),Vector3(2.,2.66,.18),plaster)
		_panel(Vector3(x,.104,WALL+.098),Vector3(2.,.208,.045),oak)
		_panel(Vector3(x,.213,WALL+.111),Vector3(2.,.037,.053),oak)
		_panel(Vector3(x,.944,WALL+.11),Vector3(2.,.042,.062),oak)
	_panel(Vector3(CENTER,2.41,WALL),Vector3(2.*HALF_OPENING,.5,.18),plaster)
	HOME.spawn(self,"MarcoPuerta",Vector3(CENTER,0,WALL)).scale.x = HALF_OPENING/.773
	# Gira hacia el porche sobre la bisagra derecha. Deja libre el centro entre los padres.
	var hinge := Node3D.new()
	hinge.position = Vector3(CENTER+HALF_OPENING,1.085,WALL-.035)
	hinge.rotation.y = deg_to_rad(106.)
	add_child(hinge)
	var door := HOME.spawn(hinge,"Puerta",Vector3(HALF_OPENING,0,0))
	door.scale = Vector3(HALF_OPENING/.624,1.045,1.)
	_panel(Vector3.ZERO,Vector3(1.246,1.96,.116),oak,door)


func _furnish() -> void:
	var table := HOME.spawn(self,"ConsolaPasillo",Vector3(-1.257,0,-.312))
	table.scale = Vector3(1.08,1.22,1.)
	# El velador descansa sobre los libros de la consola.
	_lamp("Velador",Vector3(-1.215,.676*table.scale.y,-.31),Vector3(0,.39,.025),1.25)
	_lamp("Aplique",Vector3(1.273,1.887,WALL+.095),Vector3(0,-.127,.34),1.05)
	var plant := HOME.spawn(self,"Ficus",Vector3(1.284,0,-.239))
	plant.rotation.y = -.48
	plant.scale = Vector3(1.05,1.12,1.05)
	var art := ShaderMaterial.new()
	art.shader = preload("res://shaders/landscape.gdshader")
	art.set_shader_parameter("variant",.81)
	var frame := HOME.spawn(self,"Marco",Vector3(-1.233,1.838,WALL+.095))
	frame.scale = Vector3(.623,.472,.72)
	var picture := MeshInstance3D.new()
	var canvas := QuadMesh.new()
	canvas.size = Vector2(.553,.419)
	picture.mesh = canvas
	picture.position = frame.position+Vector3.BACK*.036
	picture.material_override = art
	add_child(picture)


func _lamp(model: String, at: Vector3, offset: Vector3, reach: float) -> void:
	var fabric := ShaderMaterial.new()
	fabric.shader = preload("res://shaders/stylized_toon_prop.gdshader")
	fabric.set_shader_parameter("albedo_color",Color("#ffe0a4"))
	fabric.set_shader_parameter("emission_color",Color("#ffbd6a"))
	fabric.set_shader_parameter("emission_strength",.46)
	fabric.set_shader_parameter("finish",2)
	HOME.lamp(self,model,at,fabric)
	var bulb := OmniLight3D.new()
	bulb.position = at+offset
	bulb.light_color = Color("#ffbf75")
	bulb.light_energy = .29
	bulb.omni_range = reach
	bulb.light_size = .11
	bulb.light_specular = .15
	add_child(bulb)


func _neighborhood() -> void:
	# Los tejados, ventanas encendidas y cielo comparten un telón lejano.
	# Las dos copas más cercanas sí tienen profundidad en el movimiento de cámara.
	var backdrop := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(10.,8.)
	backdrop.mesh = card
	backdrop.position = Vector3(0,1.36,-12.8)
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var night := ShaderMaterial.new()
	night.shader = preload("res://shaders/farewell_neighborhood.gdshader")
	backdrop.material_override = night
	add_child(backdrop)
	var lawn := StandardMaterial3D.new()
	lawn.albedo_color = Color("#173847")
	_panel(Vector3(0,-.076,-6.),Vector3(12.,.11,11.),lawn)
	var path := StandardMaterial3D.new()
	path.albedo_color = Color("#616781")
	for i in 7:
		_panel(Vector3(.12,-.02,-1.-i*.62),Vector3(1.47,.042,.59),path)
	var fence := StandardMaterial3D.new()
	fence.albedo_color = Color("#3a526e")
	for i in range(-11,12):
		var slat := HOME.spawn(self,"Piquete",Vector3(.21*i,0,-5.15))
		slat.material_override = fence
	_panel(Vector3(0,.54,-5.22),Vector3(5.,.085,.08),fence)
	var leaves := StandardMaterial3D.new()
	leaves.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	leaves.albedo_color = Color("#102942")
	for at in [Vector3(-1.39,0,-4.7),Vector3(1.51,0,-6.3)]:
		var tree := HOME.spawn(self,"Naranjo",at)
		tree.rotation.y = at.x
		tree.scale = Vector3.ONE*.79
		tree.material_override = leaves
		tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
