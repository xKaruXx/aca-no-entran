extends Node3D
## Manopla de lana olvidada en el descanso. La boca mira hacia +Z.
## Una sola superficie compartida, sin luces ni trabajo por fotograma.
static var _wool: ArrayMesh


func _ready() -> void:
	if not _wool:
		_wool = _knit()
	var glove := MeshInstance3D.new()
	glove.name = "Lana"
	glove.mesh = _wool
	add_child(glove)


func _knit() -> ArrayMesh:
	var fabric := SurfaceTool.new()
	fabric.begin(Mesh.PRIMITIVE_TRIANGLES)
	fabric.set_material(_yarn())
	# Z, centro X, semiancho y espesor desde el centro, en milímetros.
	# Los dedos quedan algo doblados y el pulgar se abre hacia la derecha.
	_loft(fabric, [
		[-155,-30,0,0],[-153,-30,16,8],[-148,-29,30,13],[-139,-28,44,17],
		[-125,-27,55,20],[-103,-26,62,21],[-77,-26,64,22],[-49,-25,64,21],
		[-16,-24,63,22],[10,-21,64,22],[33,-19,65,22],[54,-20,61,21],
		[73,-22,56,18],[86,-23,53,20],[100,-23,50,18],[102,-23,0,0]
	], 28)
	_loft(fabric, [
		[-39,76,0,0],[-35,75,10,8],[-28,73,16,13],[-16,70,20,16],
		[0,67,23,18],[16,61,25,19],[32,53,28,20],[53,36,30,20],
		[73,16,26,16],[84,4,0,0]
	], 20)
	# El puño vuelve sobre sí mismo. La última columna controla la sombra
	# del interior y la parte donde se pliega contra la muñeca.
	_loft(fabric, [
		[83,-23,45,14,.68],[81,-23,56,21,.82],[85,-23,59,24,1.],
		[92,-23,60,25,1.],[116,-23,58,25,1.],[144,-23,60,25,1.],
		[151,-23,59,24,1.],[155,-23,55,20,.94],[154,-23,50,15,.72],
		[148,-23,47,13,.48],[117,-23,45,12,.24],[114,-23,0,0,.19]
	], 80, true)
	fabric.generate_normals()
	fabric.index()
	return fabric.commit()


func _loft(fabric: SurfaceTool, profile: Array, sides: int, cuff := false) -> void:
	var last := PackedVector3Array()
	var last_light := PackedFloat32Array()
	for row in profile:
		var ring := PackedVector3Array()
		var light := PackedFloat32Array()
		for i in sides:
			var a := TAU*i/sides
			var x := cos(a)
			var y := sin(a)
			var rib := cos(a*20.) if cuff and row[2]>0 else 0.
			var px: float = row[1]+x*(row[2]+rib)
			var py: float = (26. if cuff else 22.)+signf(y)*pow(absf(y),.73)*(row[3]+rib)
			ring.append(Vector3(px,py,row[0]))
			var shade: float = row[4] if cuff else 1.
			var weave := .91+.09*rib if cuff else 1.
			light.append(shade*weave*lerpf(.60,1.,smoothstep(-.43,.62,y)))
		if not last.is_empty():
			for i in sides:
				var j := (i+1)%sides
				if last[i]!=last[j]:
					_stitch(fabric,last[i],last_light[i])
					_stitch(fabric,ring[i],light[i])
					_stitch(fabric,last[j],last_light[j])
				if ring[i]!=ring[j]:
					_stitch(fabric,last[j],last_light[j])
					_stitch(fabric,ring[i],light[i])
					_stitch(fabric,ring[j],light[j])
		last = ring
		last_light = light


func _stitch(fabric: SurfaceTool, p: Vector3, shade: float) -> void:
	fabric.set_uv(Vector2((p.x+90.)/180.,(p.z+155.)/310.))
	fabric.set_color(Color(shade,shade,shade))
	fabric.add_vertex(p*.001)


func _yarn() -> StandardMaterial3D:
	# El bordado sigue la curvatura de la malla. Los puntos en V se funden
	# al alejar la cámara, sin dibujar un cilindro por cada hebra.
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="360" height="620" viewBox="0 0 180 310">
	<rect width="180" height="310" fill="#ffb327"/>
	<g stroke-linejoin="round" stroke-linecap="round">
	<path d="M0 250H180M0 295H180" stroke="#fff0be" stroke-width="7"/>
	<path d="M0 259H180M0 286H180" stroke="#244e53" stroke-width="11"/>
	<path d="M0 271H180" stroke="#cc532b" stroke-width="9"/>
	<path fill="none" stroke="#ac4d14" stroke-width="3" d="M119 167Q121 208 102 225"/>
	<path fill="none" stroke="#fff2bc" stroke-width="2.5" stroke-dasharray="4 5"
	d="M19 224Q2 163 10 76Q11 5 61 7Q116 5 119 83L119 159Q124 198 103 224
	M143 151Q154 106 171 136Q180 162 150 194"/>
	<path fill="#d93434" stroke="#963121" stroke-width="12"
	d="M65 157C51 142 20 127 24 100C27 80 51 74 65 92C79 74 102 80 105 100C109 124 82 144 65 157Z"/>
	<path fill="#e93f39" stroke="#fff1ba" stroke-width="7"
	d="M65 155C51 140 20 125 24 98C27 78 51 72 65 90C79 72 102 78 105 98C109 122 82 142 65 155Z"/>
	<path fill="none" stroke="#ffdc99" stroke-width="2.2" stroke-dasharray="3 4"
	d="M65 145C51 131 29 119 31 99C33 84 53 83 65 102C77 83 96 84 98 99C100 119 78 133 65 145Z"/>
	</g></svg>"""
	var tex := Image.new()
	var error := tex.load_svg_from_string(svg)
	assert(error==OK)
	var point := Image.new()
	error = point.load_svg_from_string("""<svg xmlns="http://www.w3.org/2000/svg" width="16" height="14">
	<g fill="none" stroke-linecap="round" stroke-linejoin="round">
	<path stroke="#6b290c" opacity=".21" stroke-width="4" d="M2 4Q3 9 8 12Q13 9 14 4"/>
	<path stroke="#fff0ce" opacity=".27" stroke-width="3" d="M2 2Q3 6 8 9Q13 6 14 2"/>
	</g></svg>""")
	assert(error==OK)
	for x in range(0,tex.get_width(),point.get_width()):
		for y in range(0,tex.get_height(),point.get_height()):
			tex.blend_rect(point,Rect2i(Vector2i.ZERO,point.get_size()),Vector2i(x,y))
	tex.generate_mipmaps()
	var yarn := StandardMaterial3D.new()
	yarn.vertex_color_use_as_albedo = true
	yarn.vertex_color_is_srgb = true
	yarn.albedo_texture = ImageTexture.create_from_image(tex)
	yarn.texture_repeat = false
	yarn.roughness = .92
	# Reutilizar el bordado para que el corazón se distinga en el apagón.
	yarn.emission_enabled = true
	yarn.emission_texture = yarn.albedo_texture
	yarn.emission_energy_multiplier = .10
	return yarn
