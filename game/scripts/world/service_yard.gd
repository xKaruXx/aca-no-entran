extends Node3D
## Exterior del lavadero y de la galería. +Z entra en la casa.
## Sólo ambientación: el acceso conserva su suelo y su recorrido físicos.
const HOME := preload("res://scripts/world/home_furniture.gd")
const FENCE_Z := -3.92
var gallery := false


func _ready() -> void:
	name = "JardinLateral" if gallery else "PatioServicio"
	_ground()
	# El lado este queda delante de la cámara de juego. El naranjo
	# es más bajo y se aleja del eje de la puerta y de la luz del farol.
	var tree := HOME.spawn(self,"Naranjo",Vector3(3.74,-.02,-5.1) if gallery else Vector3(-2.46,-.02,-4.59))
	tree.scale = Vector3.ONE*(.68 if gallery else .91)
	tree.rotation.y = -1.2 if gallery else .86
	tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bed := HOME.spawn(self,"Jardinera",Vector3(3.87 if gallery else -1.48,-.018,-3.24))
	bed.rotation.y = .23
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fence()
	_lantern()
	_skyline()


func _ground() -> void:
	var lawn := ShaderMaterial.new()
	lawn.shader = preload("res://shaders/stylized_lawn.gdshader")
	lawn.set_shader_parameter("garden",true)
	lawn.set_shader_parameter("color_a",Color("#638453"))
	lawn.set_shader_parameter("color_b",Color("#395e51"))
	_plane("Pasto",Vector3(1. if gallery else -.7,-.019,-3.48),Vector2(10.3 if gallery else 8.2,6.8),lawn)
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://shaders/house_tile.gdshader")
	stone.set_shader_parameter("stone",true)
	stone.set_shader_parameter("terrace",true)
	stone.set_shader_parameter("size",1.31)
	stone.set_shader_parameter("ceramic",Color("#a89583"))
	_plane("Sendero",Vector3(0.,-.009,-1.68),Vector2(1.8,3.22),stone)


func _plane(label: String, at: Vector3, span: Vector2, mat: Material) -> void:
	var field := PlaneMesh.new()
	field.size = span
	field.material = mat
	var surface := MeshInstance3D.new()
	surface.name = label
	surface.position = at
	surface.mesh = field
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)


func _batch(label: String, mesh: Mesh, count: int) -> MultiMesh:
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.mesh = mesh
	pieces.instance_count = count
	var group := MultiMeshInstance3D.new()
	group.name = label
	group.multimesh = pieces
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)
	return pieces


func _fence() -> void:
	var boards := _batch("Cerco",HOME.meshes.Piquete,48 if gallery else 38)
	var mid := 1. if gallery else -.7
	var width := boards.instance_count*.21
	for i in boards.instance_count:
		var height := 1.06+.043*cos(i*.49)
		var p := Vector3(mid-width*.5+.21*(i+.5),height*.5-.021,FENCE_Z)
		boards.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(1.,height,1.)),p))
	var rail := BoxMesh.new()
	rail.size = Vector3(width,.076,.084)
	rail.material = boards.mesh.surface_get_material(0)
	var beams := _batch("Travesaños",rail,2)
	for i in 2:
		beams.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(mid,.23+i*.51,FENCE_Z-.067)))
	var plants := _batch("Canteros",HOME.meshes.Matas,12)
	for i in plants.instance_count:
		var side := -1. if i%2 else 1.
		var p := Vector3(side*(1.42+.078*sin(i*2.)), -.016, -.59-.425*floorf(i*.5))
		var leaves := Basis(Vector3.UP,side*1.46+.26*cos(i)).scaled(Vector3.ONE*(.85+.21*sin(i)))
		plants.set_instance_transform(i,Transform3D(leaves,p))


func _lantern() -> void:
	# El farolito solar sólo baña el borde del jardín. No alcanza el umbral.
	var at := Vector3(1.62 if gallery else .28,-.018,-3.51)
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://shaders/stylized_toon_prop.gdshader")
	shade.set_shader_parameter("albedo_color",Color("#ffd789"))
	shade.set_shader_parameter("emission_color",Color("#ffbc68"))
	shade.set_shader_parameter("emission_strength",1.06)
	HOME.lamp(self,"Farol",at,shade)
	$Farol.scale = Vector3.ONE*.43
	var glow := OmniLight3D.new()
	glow.position = at+Vector3(0,1.421,.02)
	glow.light_color = Color("#ffcb89")
	glow.light_energy = .67
	glow.omni_range = 2.59
	glow.shadow_enabled = false
	add_child(glow)


func _skyline() -> void:
	# El mismo barrio del prólogo detrás de los árboles. En la cámara
	# ortográfica, a 24 m de la casa, se descarta este fondo de perspectiva.
	var night := ShaderMaterial.new()
	night.shader = preload("res://shaders/farewell_neighborhood.gdshader")
	night.set_shader_parameter("power",.19)
	# Prolongar el cielo por encima de la moldura y a ambos lados del
	# encuadre sin agrandar las casas ni subir la línea del horizonte.
	var tile := Vector2(9.4,6.1)
	var panel := QuadMesh.new()
	panel.size = Vector2(28.,9.)
	var arrays := panel.get_mesh_arrays()
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var base := Vector2(.5,1.)
	for i in uv.size():
		uv[i] = (uv[i]-base)*panel.size/tile+base
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var sky := ArrayMesh.new()
	sky.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var backdrop := MeshInstance3D.new()
	backdrop.name = "Barrio"
	backdrop.position = Vector3(-2.04,1.67+(panel.size.y-tile.y)*.5,-7.28)
	backdrop.mesh = sky
	backdrop.material_override = night
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.visibility_range_end = 16.
	add_child(backdrop)
