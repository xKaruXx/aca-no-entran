extends Node3D
## El origen y el eje X siguen el centro y el ancho del asa de lona.
## Medidas del hocico en reposo en design/tiimo_blender.py.
const BITE := Vector3(0.,.538,.455)
const CANVAS := Color("#246392")
const EDGE := Color("#123758")
const WEBBING := Color("#e18733")
const THREAD := Color("#ffe9ac")
const GOLD := Color("#ffbe39")
static var _model: ArrayMesh
var _loom: SurfaceTool
var _swing := Vector2.ZERO
var _speed := Vector2.ZERO
var _previous := Vector3.ZERO
var _mount := Transform3D.IDENTITY
var _head := -1


func _ready() -> void:
	if not _model:
		_model = _sew()
	var bag := MeshInstance3D.new()
	bag.name = "Cartuchera"
	bag.mesh = _model
	bag.set_layer_mask_value(BaseCharacter.DUO_LAYER,true)
	add_child(bag)
	hide()


# La cartuchera se cose en mm una sola vez. Las secciones de superelipse
# aplanan las caras de la lona y dejan los bordes redondeados.
func _sew() -> ArrayMesh:
	_loom = SurfaceTool.new()
	_loom.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = .77
	# Dos hilos cruzados. Los mipmaps quitan el tramado al alejarse.
	var weave := Image.create(8,8,false,Image.FORMAT_RGB8)
	for x in 8:
		for y in 8:
			var across := (x < 4) == (y < 4)
			var level := .90 if (x if across else y)%4==0 else 1.
			weave.set_pixel(x,y,Color(level,level,level))
	weave.generate_mipmaps()
	paint.albedo_texture = ImageTexture.create_from_image(weave)
	_loom.set_material(paint)
	var last := PackedVector3Array()
	for band in [
		[-148,0,0,EDGE],[-148,59,18,EDGE],[-145,72,24,EDGE],[-141,76,26,EDGE],
		[-138,77,26,GOLD],[-136,77,26,GOLD],[-133,77,26,CANVAS],
		[-107,79,28,CANVAS],[-83,76,24,CANVAS],[-80,77,24,EDGE],[-76,77,24,EDGE],
		[-74,76,23,GOLD],[-71,74,22,GOLD],[-68,73,21,CANVAS],[-63,69,12,CANVAS],
		[-61,64,6,EDGE],[-61,0,0,EDGE]
	]:
		var ring := PackedVector3Array()
		for j in 40:
			var a := TAU*j/40.
			var x := cos(a)
			var z := sin(a)
			ring.append(Vector3(signf(x)*pow(absf(x),.48)*band[1],band[0],signf(z)*pow(absf(z),.48)*band[2]))
		if not last.is_empty():
			_band(last,ring,band[3])
		last = ring
	# Asa de cinta doblada, con refuerzo blando en la mordida.
	var strap := PackedVector3Array()
	for i in 27:
		var t := float(i-13)/13.
		strap.append(Vector3(54.*t,-66.*pow(absf(t),3.7),7.*t*t))
	_cord(strap,6.6,WEBBING)
	_cord(strap.slice(7,20),7.,GOLD)
	# Pespunte y cremallera con tirador lateral.
	for side in [-1,1]:
		for x in range(-59,58,9):
			for h in [-129,-86]:
				var start := Vector3(x,h,side*(26.9 if h==-129 else 24.65))
				_cord([start,start+Vector3.RIGHT*5],1.04,THREAD,4)
	_cord([Vector3(-61,-60,0),Vector3(61,-60,0)],2.4,GOLD)
	_cord([Vector3(59,-61,0),Vector3(72,-65,6),Vector3(81,-78,8),Vector3(81,-91,8)],3.2,WEBBING)
	# Insignia cosida en la cara delantera.
	var mid := Vector3(0,-107,26)
	_cord([mid,mid+Vector3.BACK*3.6],23.,GOLD,32)
	_cord([mid+Vector3.BACK*3.,mid+Vector3.BACK*4.5],20.6,EDGE,32)
	var badge := PackedVector2Array([Vector2(1,17),Vector2(10,17),Vector2(2,4),Vector2(11,4),
		Vector2(-6,-17),Vector2(-2,-2),Vector2(-11,-2)])
	_loom.set_color(GOLD)
	for idx in Geometry2D.triangulate_polygon(badge):
		_stitch(mid+Vector3(-badge[idx].x,badge[idx].y,5.))
	_loom.generate_normals()
	_loom.index()
	var mesh := _loom.commit()
	_loom = null
	return mesh


func _cord(points: PackedVector3Array, radius: float, tint: Color, sides := 10) -> void:
	var last := PackedVector3Array()
	for i in points.size():
		var along := points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]
		along = along.normalized()
		var axis := Vector3.UP if absf(along.z)>.95 else Vector3.BACK
		var x := axis.cross(along).normalized()
		var z := x.cross(along)
		var ring := PackedVector3Array()
		var center := PackedVector3Array()
		for k in sides:
			var angle := TAU*k/sides
			ring.append(points[i]+(x*cos(angle)+z*sin(angle))*radius)
			center.append(points[i])
		_band(center if i==0 else last,ring,tint)
		if i==points.size()-1:
			_band(ring,center,tint)
		last = ring


func _band(a: PackedVector3Array, b: PackedVector3Array, tint: Color) -> void:
	_loom.set_color(tint)
	for i in a.size():
		var j := (i+1)%a.size()
		if a[i]!=a[j]:
			for p in [a[i],a[j],b[i]]:
				_stitch(p)
		if b[i]!=b[j]:
			for p in [b[i],a[j],b[j]]:
				_stitch(p)


func _stitch(p: Vector3) -> void:
	_loom.set_uv(Vector2(p.x+.49*p.z,p.y-.32*p.z)/3.6)
	_loom.add_vertex(p*.001)


func handle() -> Vector3:
	return global_position


func _muzzle(dog: TiimoDog) -> Transform3D:
	var sk := dog._skeleton
	if sk == null or not dog._bone_indices.has("Head_1"):
		return Transform3D(dog.visual_root.global_basis * Basis(Vector3.UP, PI),
			dog.visual_root.to_global(Vector3(0.,.25,-.21)))
	if _head < 0:
		_head = dog._bone_indices.Head_1
		var rest := sk.global_transform * sk.get_bone_global_rest(_head)
		_mount = rest.affine_inverse() * dog._model_root.global_transform.translated_local(BITE)
	return (sk.global_transform * sk.get_bone_global_pose(_head) * _mount).orthonormalized()


func pose(dog: TiimoDog, delta: float, pickup: float, delivery: float, source: Vector3, receiver: BaseCharacter) -> void:
	var bite := _muzzle(dog)
	var snout := bite.basis.z.slide(Vector3.UP).normalized()
	var forward := (-dog.visual_root.global_basis.z).slerp(snout,smoothstep(.38,.60,pickup))
	var frame := Basis.looking_at(-forward,Vector3.UP)
	var take := smoothstep(.32,.46,pickup)
	var give := smoothstep(.38,.88,delivery) if is_instance_valid(receiver) else 0.
	var amount := smoothstep(0.,.15,pickup) * (1.-smoothstep(.853,.933,delivery))
	# Apoyado de plano junto al control. Sale con el asa por delante y
	# bascula cuando el fondo ya pasó el canto de la mesa ratona.
	var edge := source - forward * .292
	var point := edge.lerp(bite.origin,take)
	if give > 0.:
		# La mano baja hacia el bolsillo cuando los dedos se relajan.
		var store := smoothstep(.838,.972,delivery)
		var grip := Vector3(.146,.598,-.22).lerp(Vector3(.151,.512,-.122),store)
		point = point.lerp(receiver.visual_root.to_global(grip),give)
		point.y += .044 * sin(PI*give)
	# Péndulo corto amortiguado. El impulso del cuerpo arrastra el estuche
	# al frenar o girar, pero el asa nunca pierde su punto de contacto.
	var change := frame.inverse() * (dog.velocity - _previous).limit_length(1.4)
	_previous = dog.velocity
	var gait := dog._gait_weight
	var phase := dog._trot_phase
	var target := Vector2(-.13+.131*gait*cos(2.*phase),.092*gait*sin(phase))
	var dt := clampf(delta,0.,.05)
	_speed += Vector2(change.z,-change.x) * 1.5 * take
	_speed += ((target-_swing)*330. - _speed*17.) * dt
	_swing = (_swing+_speed*dt).limit_length(.38)
	var tilt := _swing*take*(1.-give)
	var roll := asin(clampf(bite.basis.x.y,-.55,.55))*take*(1.-give)
	var flat := 1.-smoothstep(.388,.565,pickup)
	frame *= Basis.from_euler(Vector3(tilt.x-flat*PI*.5,0.,tilt.y+roll))
	global_transform = Transform3D(frame.scaled(Vector3.ONE*maxf(.001,amount)),point)
	visible = amount > .01
