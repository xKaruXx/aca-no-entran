extends Node3D
## Teléfonos en el espacio del esqueleto. El receptor mira a +X y la pantalla a -Z.
var cord: MeshInstance3D
var glow: OmniLight3D


func _paint(code: String, shine := .42, metal := .0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(code)
	material.roughness = shine
	material.metallic = metal
	return material


func _part(shape: Mesh, at: Vector3, finish: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = finish
	item.position = at
	add_child(item)
	return item


func _disc(at: Vector3, radius: float, depth: float, finish: Material, normal := Vector3.BACK) -> void:
	var drum := CylinderMesh.new()
	drum.top_radius = radius*.96
	drum.bottom_radius = radius
	drum.height = depth
	drum.radial_segments = 24
	_part(drum,at,finish).quaternion = Quaternion(Vector3.UP,normal)


# Perfil con los cuatro cantos redondeados. Las capas de la carcasa y el módulo
# de cámaras usan la misma malla paramétrica, con un bisel iluminado en el borde.
func _case(at: Vector3, size: Vector3, r: float, finish: Material) -> MeshInstance3D:
	var edge := minf(.0016,minf(size.z*.4,r*.35))
	var inner := Vector2(size.x,size.y)*.5 - Vector2.ONE*r
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for p in [Vector2(r-edge,-size.z*.5),Vector2(r,-size.z*.5+edge),
			  Vector2(r,size.z*.5-edge),Vector2(r-edge,size.z*.5)]:
		var ring := PackedVector3Array()
		for i in 4:
			var center := Vector2(1. if i in [0,3] else -1.,1. if i<2 else -1.)*inner
			for j in 7:
				var point: Vector2 = center+Vector2.from_angle((i+j/6.)*PI*.5)*p.x
				ring.append(Vector3(point.x,point.y,p.y))
		rings.append(ring)
	for i in 28:
		var j := (i+1)%28
		for v in [rings[0][i],rings[0][j],Vector3(0,0,-size.z*.5),
				  rings[3][j],rings[3][i],Vector3(0,0,size.z*.5)]:
			mesh.add_vertex(v)
		for k in 3:
			var a: PackedVector3Array = rings[k]
			var b: PackedVector3Array = rings[k+1]
			for v in [a[i],b[i],b[j],b[j],a[j],a[i]]:
				mesh.add_vertex(v)
	mesh.generate_normals()
	return _part(mesh.commit(),at,finish)


func mobile() -> void:
	name = "Celular"
	var rim := _paint("#7590ac",.27,.58)
	var glass := _paint("#0e1b2b",.17,.12)
	_case(Vector3.ZERO,Vector3(.078,.143,.011),.011,rim)
	_case(Vector3(0,0,.005),Vector3(.075,.14,.003),.009,_paint("#28374c"))
	_case(Vector3(-.017,.049,.007),Vector3(.034,.034,.004),.007,_paint("#162231"))
	for p in [Vector3(-.024,.056,.01),Vector3(-.024,.042,.01),Vector3(-.010,.049,.01)]:
		_disc(p,.0065,.003,rim)
		_disc(p+Vector3.BACK*.0016,.0053,.0015,glass)
		_disc(p+Vector3(-.0011,.0012,.0022),.0028,.001,_paint("#365479",.22))
	_disc(Vector3(-.01,.06,.01),.0027,.003,_paint("#fae2aa"))
	_case(Vector3(.039,.027,0),Vector3(.002,.019,.005),.0008,rim)
	_case(Vector3(-.039,.016,0),Vector3(.002,.012,.005),.0008,rim)
	var screen := _paint("#9ccffa")
	screen.emission_enabled = true
	screen.emission = Color("#99cfff")
	screen.emission_energy_multiplier = 1.55
	_case(Vector3(0,0,-.0055),Vector3(.073,.138,.002),.009,screen)
	glow = OmniLight3D.new()
	glow.position = Vector3(0,.04,-.044)
	glow.light_color = Color("#92cfff")
	glow.light_energy = .048
	glow.light_size = .038
	glow.omni_range = .55
	glow.omni_attenuation = 1.
	glow.light_specular = .28
	add_child(glow)


func landline() -> void:
	name = "Auricular"
	var shell := _paint("#263548",.37)
	var trim := _paint("#546178",.35,.23)
	var rubber := _paint("#0f1827",.64)
	_case(Vector3.ZERO,Vector3(.042,.193,.031),.018,shell).rotation.y = PI*.5
	for s in [-1.,1.]:
		var origin := Vector3(.003,.074*s,0)
		var pad := SphereMesh.new()
		pad.radius = .029
		pad.height = .067
		pad.radial_segments = 26
		pad.rings = 14
		_part(pad,origin,shell).scale = Vector3(.8,1.,1.)
		_disc(origin+Vector3.RIGHT*.014,.0275,.014,trim,Vector3.RIGHT)
		_disc(origin+Vector3.RIGHT*.021,.026,.009,rubber,Vector3.RIGHT)
		_disc(origin+Vector3.RIGHT*.026,.022,.003,shell,Vector3.RIGHT)
		for hole in 12:
			var phi := hole*TAU/12.
			_disc(origin+Vector3(.028,.015*cos(phi),.015*sin(phi)),.0019,.001,rubber,Vector3.RIGHT)
	_disc(Vector3(0,-.11,0),.006,.015,rubber,Vector3.DOWN)
	cord = _part(_spiral(),Vector3(0,-.115,0),rubber)
	cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _spiral() -> Mesh:
	# Tubo de goma alrededor de una hélice, con un tramo recto junto a la ficha.
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for i in 206:
		var radial := Vector3(cos(i*.46),0,sin(i*.46))
		var center := radial*.008*smoothstep(4.,19.,i)+Vector3.DOWN*.00156*i
		var axis := radial.cross(Vector3.UP)*.4+Vector3.UP
		var ring := PackedVector3Array()
		for j in 6:
			var angle := j*TAU/6.
			ring.append(center+.00174*(radial*cos(angle)+axis*sin(angle)))
		if i>0:
			for j in 6:
				var k := (j+1)%6
				for point in [ring[j],ring[k],previous[k],previous[k],previous[j],ring[j]]:
					mesh.add_vertex(point)
		previous = ring
	mesh.generate_normals()
	return mesh.commit()


func hang(t: float) -> void:
	var down := Vector3(-.13+.084*sin(5.*t),-1.,.03)
	cord.quaternion = Quaternion(Vector3.DOWN,(basis.inverse()*down).normalized())
