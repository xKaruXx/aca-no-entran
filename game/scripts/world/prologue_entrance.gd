extends Node3D
## Fachada para el contraplano del apagón. La vereda mira a -Z.
const HOME := preload("res://scripts/world/home_furniture.gd")
const FINISH := preload("res://shaders/stylized_toon_prop.gdshader")
const WALK := 1.68
const PORCH := .33
const FACADE := 9.18
const SIDING := "#b58b74"
const TRIM := "#dbbe98"
const OAK := "#995e39"
const WALNUT := "#59393b"
const SHUTTER := "#396064"
const ROOF := "#643d4c"
const FLASHING := "#44343e"
const INK := "#14233a"
const MOON := Color(.47,.596,.755)

var _batches := {}
var _finishes := {}
var _night_materials := {}


func _ready() -> void:
	name = "Entrada"
	_path()
	_front()
	_porch()
	_garden()
	_bake_boxes()
	# Rebote de luna sobre el umbral. No se prenden las lámparas de la casa.
	var bounce := OmniLight3D.new()
	bounce.position = Vector3(-.87,2.84,6.31)
	bounce.light_color = Color("#aacbff")
	bounce.light_specular = .14
	bounce.light_energy = .69
	bounce.omni_range = 5.35
	add_child(bounce)


func _material(tint: String) -> ShaderMaterial:
	if not _finishes.has(tint):
		var mat := ShaderMaterial.new()
		mat.shader = FINISH
		mat.set_shader_parameter("albedo_color",Color(tint)*MOON)
		mat.set_shader_parameter("finish",1 if tint in [OAK,WALNUT,TRIM,SIDING,SHUTTER] else 0)
		mat.set_shader_parameter("variation_strength",.122)
		_finishes[tint] = mat
	return _finishes[tint]


func _box(at: Vector3, size: Vector3, tint: String, angles := Vector3.ZERO) -> void:
	if not _batches.has(tint):
		_batches[tint] = []
	var basis := Basis.from_euler(angles)*Basis.from_scale(size)
	_batches[tint].append(Transform3D(basis,at))


func _bake_boxes() -> void:
	# Los listones, adoquines y tejuelas comparten una sola llamada por acabado.
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	for tint in _batches:
		var blocks: Array = _batches[tint]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = cube
		multi.instance_count = blocks.size()
		for i in blocks.size():
			multi.set_instance_transform(i,blocks[i])
		var part := MultiMeshInstance3D.new()
		part.multimesh = multi
		part.material_override = _material(tint)
		add_child(part)
	_batches.clear()


func _prop(id: String, at: Vector3, size := Vector3.ONE, angle := PI) -> MeshInstance3D:
	var prop := HOME.spawn(self,id,at)
	prop.scale = size
	prop.rotation.y = angle
	# La biblioteca es compartida con la casa jugable. Aplicar el tono sólo a esta fachada.
	for i in prop.mesh.get_surface_count():
		var source := prop.mesh.surface_get_material(i)
		if not _night_materials.has(source):
			var mat := source.duplicate()
			if mat is StandardMaterial3D:
				mat.albedo_color *= MOON
			elif mat is ShaderMaterial:
				var color: Color = mat.get_shader_parameter("albedo_color")
				mat.set_shader_parameter("albedo_color",color*MOON)
			_night_materials[source] = mat
		prop.set_surface_override_material(i,_night_materials[source])
	return prop


func _path() -> void:
	# La calzada existente termina en 6.50. El acceso central sigue al ras.
	_box(Vector3(0,-.081,7.62),Vector3(13.6,.15,4.74),"#354d43")
	for s: float in [-1.,1.]:
		_box(Vector3(3.865*s,-.018,6.945),Vector3(4.014,.065,3.39),"#334e3f")
		_box(Vector3(2.672*s,.022,5.303),Vector3(1.656,.087,.102),"#724b49")
	_box(Vector3(0,-.033,6.51),Vector3(WALK*2.,.07,2.54),"#434455")
	for row in 6:
		var z := 5.46+row*.42
		var edge := -WALK
		while edge<WALK-.01:
			var width := minf(WALK-edge,.42 if row%2 and edge == -WALK else .84)
			var stone: String = ["#847f84","#948887","#897e82"][int(row*2+roundi(edge*3.))%3]
			_box(Vector3(edge+width*.5,-.023,z),Vector3(width-.018,.064,.405),stone)
			edge += width
		for s: float in [-1.,1.]:
			_box(Vector3(s*1.773,.019,z),Vector3(.164,.098,.411),"#724b49")
	# Tres huellas con nariz clara. La primera empieza en z = 7.76.
	for i in 3:
		var top := (i+1)*PORCH/3.
		var z := 7.895+i*.27
		_box(Vector3(0,top*.5,z),Vector3(3.66,top,.27),"#725653")
		_box(Vector3(0,top-.021,z-.018),Vector3(3.747,.048,.292),"#c4a485")
	_box(Vector3(0,PORCH*.5,8.879),Vector3(5.483,PORCH,.62),"#725653")
	for i in 5:
		_box(Vector3(0,PORCH-.009,8.625+i*.118),Vector3(5.488,.031,.112),OAK)
	_box(Vector3(0,PORCH+.02,8.75),Vector3(1.337,.027,.436),"#742f37")
	_box(Vector3(0,PORCH+.036,8.75),Vector3(1.27,.009,.389),"#ba8356")
	for x: float in [-.37,.0,.37]:
		_pad(x,8.813,.089)
		for j in 4:
			var a := (j-1.5)*.713
			_pad(x+.117*sin(a),8.796-.122*cos(a),.033)


func _pad(x: float, z: float, radius: float) -> void:
	var disk := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 4
	disk.mesh = mesh
	disk.scale = Vector3(2.*radius,.009,1.46*radius)
	disk.position = Vector3(x,PORCH+.04,z)
	disk.material_override = _material("#742f37")
	disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disk)


func _front() -> void:
	_box(Vector3(0,3.02,FACADE+2.38),Vector3(11.68,6.04,4.76),WALNUT)
	for j in 28:
		_box(Vector3(0,.694+j*.194,FACADE-.048),Vector3(11.68,.199,.095),SIDING,Vector3(.117,0,0))
	_box(Vector3(0,.284,FACADE-.104),Vector3(11.824,.569,.224),"#7d5b57")
	for y in [.569,3.24,5.954]:
		_box(Vector3(0,y,FACADE-.145),Vector3(11.888,.119,.233),TRIM)
		_box(Vector3(0,y-.097,FACADE-.098),Vector3(11.808,.064,.147),OAK)
	for s: float in [-1.,1.]:
		_box(Vector3(5.726*s,3.241,FACADE-.11),Vector3(.193,5.421,.192),TRIM)
		_window(3.827*s,1.87)
		_window(3.827*s,4.617)
	_window(0.,4.617)
	_roof(6.21,6.037,11.33,5.94,2.16)
	_box(Vector3(-3.36,6.666,11.047),Vector3(.668,2.764,.81),"#8d5346")
	_box(Vector3(-3.36,8.045,11.047),Vector3(.882,.22,1.041),TRIM)


func _window(x: float, y: float) -> void:
	_box(Vector3(x,y,9.032),Vector3(1.901,1.706,.16),WALNUT)
	_box(Vector3(x,y,8.936),Vector3(1.718,1.523,.071),INK)
	_prop("Cortinas",Vector3(x,y-1.16,8.957),Vector3(.441,.719,.308))
	for s: float in [-1.,1.]:
		_prop("Ventana",Vector3(x+s*.427,y,8.826),Vector3(1.099,1.274,.876))
		var sx := x+s*1.118
		_box(Vector3(sx,y,8.937),Vector3(.42,1.649,.129),SHUTTER)
		for i in 11:
			_box(Vector3(sx,y-.686+.137*i,8.851),Vector3(.342,.089,.049),"#5a8580",Vector3(-.37,0,0))
		for j in [-1.,1.]:
			_box(Vector3(sx,y+.647*j,8.807),Vector3(.451,.054,.036),WALNUT)
	_box(Vector3(x,y+.865,8.924),Vector3(2.048,.104,.291),TRIM)
	_box(Vector3(x,y-.861,8.942),Vector3(2.095,.115,.429),TRIM)
	if y<3.:
		_prop("Aromaticas",Vector3(x,y-.625,8.777),Vector3(1.31,.76,.87))


func _roof(half_width: float, eaves: float, z: float, depth: float, rise: float) -> void:
	var front := z-depth*.5
	var angle := atan(rise/half_width)
	var span := Vector2(half_width,rise).length()
	var infill := MeshInstance3D.new()
	var triangle := PrismMesh.new()
	triangle.size = Vector3(half_width*1.91,rise,depth-.164)
	infill.mesh = triangle
	infill.material_override = _material(SIDING)
	infill.position = Vector3(0,eaves+rise*.5,z)
	add_child(infill)
	for s: float in [-1.,1.]:
		var slope := Vector3(0,0,-s*angle)
		var mid := Vector3(half_width*s*.5,eaves+rise*.5,z)
		_box(mid,Vector3(span+.14,.126,depth),ROOF,slope)
		_box(Vector3(mid.x,mid.y,front),Vector3(span+.15,.146,.102),TRIM,slope)
		_box(Vector3(mid.x,mid.y+.088,front),Vector3(span+.189,.053,.131),FLASHING,slope)
		var rows := ceili(span/.267)
		for i in rows:
			var t := (i+.5)/rows
			var point := Vector3(s*half_width*t,eaves+rise*(1.-t)+.085,z)
			_box(point,Vector3(span/rows+.034,.045,depth-.017),ROOF,Vector3(0,0,-s*(angle-.103)))
		_box(Vector3(half_width*s,eaves-.082,z),Vector3(.118,.091,depth-.045),WALNUT)
	_box(Vector3(0,eaves-.069,front+.074),Vector3(half_width*1.94,.148,.129),TRIM)
	_box(Vector3(0,eaves+rise+.079,z),Vector3(.189,.174,depth+.036),FLASHING)
	# Rejilla redonda del frontón.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	var radius := minf(.429,rise*.274)
	torus.outer_radius = radius
	torus.inner_radius = radius*.746
	ring.mesh = torus
	ring.rotation.x = PI*.5
	ring.position = Vector3(0,eaves+rise*.389,front+.029)
	ring.material_override = _material(TRIM)
	add_child(ring)
	for i in range(-3,4):
		var width := radius*1.64*sqrt(1.-pow(i*.24,2.))
		_box(Vector3(0,ring.position.y+i*.177*radius,front+.064),Vector3(width,.184*radius,.04),SHUTTER)


func _porch() -> void:
	_prop("MarcoPuerta",Vector3(0,PORCH,8.969),Vector3(.977,1.011,.905))
	_box(Vector3(0,1.421,8.961),Vector3(1.493,2.162,.089),OAK)
	_prop("Puerta",Vector3(0,1.42,8.956),Vector3(1.19,1.082,1.))
	_roof(2.686,3.003,8.404,1.622,.743)
	for s: float in [-1.,1.]:
		_prop("Aplique",Vector3(1.237*s,2.169,9.014))
		var post := 2.186*s
		_box(Vector3(s*2.347,.154,8.315),Vector3(.807,.308,1.161),"#725653")
		_box(Vector3(s*2.347,.308,8.315),Vector3(.86,.067,1.19),TRIM)
		_prop("Viga",Vector3(post,PORCH,7.955),Vector3(1.114,1.076,1.268))
		_prop("Balaustrada",Vector3(post,.339,8.507),Vector3(.931,1.225,1.),PI*.5)
		_prop("ColganteVerde",Vector3(1.721*s,1.84,7.978),Vector3.ONE*.676)
		_box(Vector3(post,2.933,8.371),Vector3(.168,.19,1.494),WALNUT)
		_box(Vector3(post,2.413,8.241),Vector3(.114,.14,.94),OAK,Vector3(-.963,0,0))
	_prop("Ficus",Vector3(-1.512,PORCH,8.662),Vector3.ONE*.807)
	_prop("Bici",Vector3(3.523,.003,8.119),Vector3.ONE*1.141,PI+.15)


func _garden() -> void:
	_prop("Buzon",Vector3(-2.385,.006,5.967),Vector3.ONE*.91,PI+.198)
	for s: float in [-1.,1.]:
		_horizon(s)
		var tree := _prop("Naranjo",Vector3(5.107*s,.006,7.631),Vector3.ONE*1.495,s*.83)
		tree.set_instance_shader_parameter("breeze",.31)
		var bed := _prop("Jardinera",Vector3(2.604*s,.009,7.316),Vector3(.891,.826,.781),PI+s*.085)
		bed.set_instance_shader_parameter("breeze",.23)
		for i in 4:
			var matas := Vector3(s*(2.17+i*.832),.02,6.371+.105*sin(i*3.7))
			if i>=2:
				matas.y = .09
			_prop("Matas",matas,Vector3.ONE*(.773+.12*sin(i*1.3)),s*i)
		for i in 11:
			_prop("Piquete",Vector3(s*(3.932+i*.207),.478,8.491),Vector3.ONE*.938)
		for h in [.236,.712]:
			_box(Vector3(4.97*s,h,8.551),Vector3(2.284,.09,.084),OAK)


func _horizon(s: float) -> void:
	var sky := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(35.,24.)
	sky.mesh = card
	sky.rotation.y = -s*PI*.5
	sky.position = Vector3(s*18.,1.46,7.15)
	var night := ShaderMaterial.new()
	night.shader = preload("res://shaders/farewell_neighborhood.gdshader")
	night.set_shader_parameter("power",0.)
	sky.material_override = night
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	_box(Vector3(10.832*s,-.131,8.321),Vector3(10.,.25,6.7),"#243847")
	_prop("Naranjo",Vector3(8.073*s,0.,6.576),Vector3.ONE*1.177,s*2.47)
	for i in range(33):
		_box(Vector3(s*(3.891+i*.205),.704,5.898),Vector3(.19,1.228,.065),SHUTTER)
	for i in range(5):
		var x := s*(3.82+i*1.674)
		_box(Vector3(x,.754,5.844),Vector3(.138,1.341,.147),WALNUT)
		_box(Vector3(x,1.426,5.844),Vector3(.198,.088,.207),TRIM)
	for h in [.322,.885]:
		_box(Vector3(s*7.165,h,5.838),Vector3(6.72,.102,.092),OAK)
