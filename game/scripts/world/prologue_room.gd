extends Node3D
## Tres ángulos del living. La caída de tensión sólo afecta al decorado del cómic.
const HOME := preload("res://scripts/world/home_furniture.gd")
const CUT := .59
var warm: OmniLight3D
var silk: ShaderMaterial
var sky: ShaderMaterial
var oak := ShaderMaterial.new()
var plaster := ShaderMaterial.new()


func _ready() -> void:
	oak.shader = preload("res://shaders/stylized_toon_prop.gdshader")
	oak.set_shader_parameter("albedo_color",Color("#8d5534"))
	oak.set_shader_parameter("finish",1)
	plaster.shader = preload("res://shaders/stylized_plaster_wall.gdshader")
	plaster.set_shader_parameter("wall_color",Color("#9a8883"))
	plaster.set_shader_parameter("wall_top_y",3.)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/stylized_wood_floor.gdshader")
	_slab(Vector3(0,-.051,0),Vector3(10,.1,8),floor_mat)


func _slab(at: Vector3, extent: Vector3, mat: Material) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = extent
	node.mesh = box
	node.position = at
	node.material_override = mat
	add_child(node)


func fill(at: Vector3, tint: Color, energy: float, distance: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = distance
	light.light_specular = .24
	light.light_size = .19
	add_child(light)
	return light


func _window(x: float, z: float, span: float, street: bool) -> void:
	var frame := HOME.spawn(self,"MarcoVentana",Vector3(x,0,z))
	frame.scale.x = span/.83
	_slab(Vector3(x,.36,z),Vector3(span*2.,.72,.13),plaster)
	_slab(Vector3(x,2.69,z),Vector3(span*2.,.99,.13),plaster)
	for d in [-1.,1.]:
		var at := x+(span+2.5)*float(d)
		_slab(Vector3(at,1.56,z),Vector3(5,3.12,.13),plaster)
		_slab(Vector3(at,.09,z+.08),Vector3(5,.18,.06),oak)
		_slab(Vector3(at,.98,z+.08),Vector3(5,.04,.04),oak)
	if street:
		return
	for i in [-1,0,1]:
		_slab(Vector3(x+i*span*.45,1.45,z+.04),Vector3(.037,1.39,.05),oak)
	_slab(Vector3(x,1.48,z+.04),Vector3(span*2.,.037,.05),oak)
	sky = ShaderMaterial.new()
	sky.shader = preload("res://shaders/farewell_neighborhood.gdshader")
	var card := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(4.6,3.3)
	card.mesh = plane
	card.material_override = sky
	card.position = Vector3(x+.22,1.24,z-.33)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(card)


func farewell_window() -> void:
	_window(0.,.12,1.36,true)
	HOME.spawn(self,"Ficus",Vector3(-1.48,0,.47))
	fill(Vector3(-.56,1.81,1.55),Color("#ffcb87"),.61,2.1)
	# Rebote cálido del living al girarse los chicos frente a la ventana.
	fill(Vector3(-.04,1.14,1.39),Color("#ffe2c4"),.22,1.18)
	fill(Vector3(.84,1.27,-.22),Color("#9bc7ff"),.92,1.9)
	HOME.spawn(self,"Banquito",Vector3(0,0,.63)).scale = Vector3(1.05,1.38,1.5)


func blackout() -> void:
	_window(.26,-2.68,1.35,false)
	var sofa := HOME.spawn(self,"Sofa",Vector3(-1.19,0,-.31))
	sofa.rotation.y = PI+.38
	sofa.scale = Vector3(.86,.83,.87)
	HOME.spawn(self,"Comedor",Vector3(-.19,0,-1.76)).scale = Vector3(.82,.83,.83)
	HOME.spawn(self,"VajillaMesa",Vector3(-.19,.646,-1.76)).scale = Vector3.ONE*.81
	for i in [-1,1]:
		var chair := HOME.spawn(self,"Silla",Vector3(i*.47,.38,-2.27))
		chair.rotation.y = PI+.19*i
		chair.scale = Vector3.ONE*.88
	HOME.spawn(self,"Biblioteca",Vector3(-2.34,0,-2.19))
	HOME.spawn(self,"Ficus",Vector3(1.51,0,-1.8)).scale = Vector3.ONE*1.13
	HOME.spawn(self,"ColganteVerde",Vector3(-1.46,2.35,-1.71))
	var jamb := Node3D.new()
	add_child(jamb)
	jamb.position = Vector3(1.55,0,-.13)
	jamb.rotation.y = -1.09
	HOME.spawn(jamb,"MarcoPuerta")
	var door := HOME.spawn(jamb,"Puerta",Vector3(0,1.09,0))
	door.scale = Vector3(1.33,1.1,1.)
	var oak_panel := MeshInstance3D.new()
	var panel := BoxMesh.new()
	panel.size = Vector3(1.23,1.95,.114)
	oak_panel.mesh = panel
	oak_panel.material_override = oak
	door.add_child(oak_panel)
	_slab(Vector3(2.24,1.46,-.32),Vector3(.14,3.,4.92),plaster)
	_slab(Vector3(1.82,1.46,-1.82),Vector3(.83,3.,.12),plaster)
	silk = ShaderMaterial.new()
	silk.shader = preload("res://shaders/stylized_toon_prop.gdshader")
	silk.set_shader_parameter("albedo_color",Color("#eab27d"))
	silk.set_shader_parameter("finish",2)
	HOME.lamp(self,"Colgante",Vector3(-.33,1.89,-1.64),silk)
	warm = fill(Vector3(-.2,1.68,.85),Color("#ffcf8e"),1.75,5.)
	fill(Vector3(.22,1.74,-1.09),Color("#658af4"),.48,2.9)
	fill(Vector3(-.43,1.22,.77),Color("#afdaff"),.56,1.32)
	fill(Vector3(.89,.82,.65),Color("#acd9ff"),.43,1.24)
	HOME.contact(self,Vector3(.96,0,.19),Vector2(.64,.54))


func outage(t: float) -> void:
	var power := 1.-smoothstep(CUT-.025,CUT+.036,t)
	power += .44*smoothstep(.68,.71,t)*(1.-smoothstep(.74,.79,t))
	warm.light_energy = 1.75*power
	silk.set_shader_parameter("emission_strength",power*.69)
	sky.set_shader_parameter("power",power)


func phones() -> void:
	_window(.17,-1.92,1.34,false)
	sky.set_shader_parameter("power",0.)
	HOME.spawn(self,"Ficus",Vector3(-1.33,0,-1.48)).scale = Vector3.ONE*1.32
	HOME.spawn(self,"ConsolaPasillo",Vector3(.16,0,-1.51))
	fill(Vector3(-.31,1.34,.62),Color("#ffe4cd"),.49,1.64)
	fill(Vector3(.45,1.43,-.71),Color("#8ecbff"),.89,1.54)


func pact() -> void:
	# La mesa ratona del living hace de plataforma para Tiimo.
	HOME.spawn(self,"Ratona",Vector3(.05,0,.74)).scale = Vector3(.85,.88,.78)
	fill(Vector3(-.14,1.41,-.62),Color("#ffbd5f"),2.89,2.1)
	var sky_card := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(6.,4.)
	sky_card.mesh = mesh
	var backdrop := ShaderMaterial.new()
	backdrop.shader = preload("res://shaders/prologue_pact_sky.gdshader")
	sky_card.position = Vector3(0,1.17,-1.98)
	sky_card.material_override = backdrop
	sky_card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky_card)
