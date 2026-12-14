extends Node3D
## El pacto. Las manos acompañan los útiles en el espacio de cada esqueleto.
const Pose := preload("res://scripts/characters/prologue_pact_pose.gd")
var planner: Pose
var scout: Pose
var lens_glass: StandardMaterial3D
var glow := Node3D.new()


func setup(maximo: Node3D, constantino: Node3D) -> void:
	planner = _actor(maximo, true)
	scout = _actor(constantino, false)
	_notebook(planner.book)
	_pencil(planner.pencil)
	_torch(scout.torch)


func _actor(model: Node3D, draws: bool) -> Pose:
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var pose := Pose.new()
	pose.draws = draws
	sk.add_child(pose)
	pose.setup_from_skeleton(sk)
	if draws:
		sk.add_child(pose.book)
		sk.add_child(pose.pencil)
	else:
		sk.add_child(pose.torch)
	model.position = Vector3(-.203 if draws else .203, 0, 0)
	model.rotation.y = -.73 if draws else .87
	return pose


func present(t: float, lens: Camera3D) -> void:
	planner.time = t
	scout.time = t
	glow.visible = t >= 2.6
	lens_glass.emission_enabled = glow.visible
	# De la mirada de Máximo al golpe de luz, y un remate conjunto en contrapicado.
	var move := smoothstep(1.37, 2.74, t)
	var finish := smoothstep(2.7, 4.8, t)
	var beat := smoothstep(2.49, 2.79, t) * (1. - smoothstep(2.79, 3.36, t))
	lens.position = Vector3(-.36 + .48 * move - .12 * finish, .81 - .25 * move, 2.36 + .15 * move - .09 * finish)
	lens.fov = 19.1 + 1.6 * move + 1.1 * beat - .7 * finish
	lens.look_at(Vector3(-.074 + .112 * move - .038 * finish, .951 - .021 * move, 0))


func _paint(color: Color, metal := 0.) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = .65 - metal * .45
	return mat


func _part(node: Node3D, mesh: Mesh, at: Vector3, paint: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(part)
	return part


func _slab(node: Node3D, at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	var slab := BoxMesh.new()
	slab.size = size
	return _part(node, slab, at, paint)


func _tube(node: Node3D, y: float, length: float, bottom: float, top: float, paint: Material, facets := 24) -> MeshInstance3D:
	var tube := CylinderMesh.new()
	tube.radial_segments = facets
	tube.height = length
	tube.bottom_radius = bottom
	tube.top_radius = top
	return _part(node, tube, Vector3.UP * y, paint)


func _notebook(node: Node3D) -> void:
	node.name = "Cuaderno"
	var paper := _paint(Color("#f5dda7"))
	var leather := _paint(Color("#195457"))
	var gilt := _paint(Color("#ffc153"), .28)
	var copper := _paint(Color("#e69e53"), .55)
	_slab(node, Vector3.ZERO, Vector3(.148,.173,.013), paper)
	for sign_z in [-1., 1.]:
		_slab(node, Vector3(0.,0.,.0076 * sign_z), Vector3(.155,.18,.0022), leather)
	_slab(node, Vector3(0,0,-.009), Vector3(.145,.17,.001), paper)
	_slab(node, Vector3(-.057,0,.009), Vector3(.007,.178,.001), gilt)
	for side in [-1., 1.]:
		_slab(node, Vector3(0,.079 * side,.009), Vector3(.145,.002,.001), gilt)
	# Insignia estampada y espiral de cobre a lo largo del canto superior.
	var seal := _tube(node, 0, .0015, .027, .027, gilt, 6)
	seal.position = Vector3(-.012,.01,.0095)
	seal.rotation.x = PI/2.
	for side in [-1.,1.]:
		_slab(node, Vector3(-.012+.012*side,.01,.011), Vector3(.005,.028,.001), leather)
		_slab(node, Vector3(-.012+.006*side,.016,.0111), Vector3(.005,.018,.001), leather).rotation.z = -.73 * side
	var coil := TorusMesh.new()
	coil.rings = 20
	coil.ring_segments = 8
	coil.inner_radius = .011
	coil.outer_radius = .014
	for i in range(-4,5):
		var loop := _part(node, coil, Vector3(i*.016,.084,0.), copper)
		loop.rotation.z = 1.43


func _pencil(node: Node3D) -> void:
	node.name = "Lapiz"
	var band := _paint(Color("#a4afbc"), .53)
	_tube(node,.004,.008,.0003,.0028,_paint(Color("#283145")),8)
	_tube(node,.014,.012,.0028,.007,_paint(Color("#fbdb97")),8)
	_tube(node,.078,.116,.007,.007,_paint(Color("#ffae24")),8)
	_tube(node,.142,.012,.0071,.0071,band)
	_tube(node,.154,.012,.0069,.006,_paint(Color("#ff7156")))


func _torch(node: Node3D) -> void:
	node.name = "Linterna"
	var grip := _paint(Color("#26354b"))
	var gold := _paint(Color("#fbb53a"), .24)
	var steel := _paint(Color("#a5baca"), .52)
	lens_glass = _paint(Color("#8795ac"), .2)
	lens_glass.emission = Color("#ffe693")
	lens_glass.emission_energy_multiplier = 4.
	_tube(node,0,.125,.017,.017,grip)
	_tube(node,-.064,.012,.019,.02,steel)
	_tube(node,-.055,.005,.018,.018,gold)
	_tube(node,.048,.01,.021,.021,gold)
	_tube(node,.071,.036,.021,.036,grip)
	_tube(node,.092,.009,.036,.036,steel)
	_tube(node,.101,.009,.037,.037,gold)
	_tube(node,.107,.005,.032,.032,lens_glass)
	glow.position = Vector3.UP*.109
	node.add_child(glow)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("#ffbd58")
	bulb.light_energy = .68
	bulb.omni_range = .57
	bulb.light_specular = .25
	bulb.omni_attenuation = .68
	glow.add_child(bulb)
	var beam := ShaderMaterial.new()
	beam.shader = preload("res://shaders/flashlight_beam.gdshader")
	beam.set_shader_parameter("beam_color",Color("#ffda80"))
	beam.set_shader_parameter("opacity",1.)
	beam.set_shader_parameter("edge_softness",1.15)
	beam.set_shader_parameter("depth_fade_dist",.08)
	beam.set_shader_parameter("length_fade_power",.87)
	_tube(glow,.58,1.16,.315,.034,beam).rotation.x = PI
	# Resplandor local de la lente, independiente del efecto de bloom de la casa.
	var halo := _paint(Color.WHITE)
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var radial := GradientTexture2D.new()
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(.5,.5)
	radial.fill_to = Vector2(.5,1.)
	radial.gradient = Gradient.new()
	radial.gradient.offsets = PackedFloat32Array([0., .22, .49, 1.])
	radial.gradient.colors = PackedColorArray([Color("#fff3b5"), Color("#ffcc6ba4"), Color("#ffb23d21"),Color("#ffb23d00")])
	halo.albedo_texture = radial
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*.211
	_part(glow,quad,Vector3.UP*.007,halo)
