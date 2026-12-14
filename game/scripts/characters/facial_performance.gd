extends RefCounted
## Coords en el espacio frontal del modelo en reposo (antes de su escala de juego).
## centro, ancho hasta pupila, ojos, cejas, boca, semiancho de boca, profundidad, giro.
const PROFILE := {
	"mama": [.002,.025,.890,.904,.845,.021,.071,0.],
	"papa": [0.,.023,.877,.897,.826,.023,.072,0.],
	"maximo": [0.,.042,.818,.854,.750,.029,.117,0.],
	"constantino": [.026,.035,.797,.840,.731,.038,.116,.17],
	"ladron_novato_1": [0.,.030,.858,.878,.799,.026,.097,0.],
	"ladron_novato_2": [0.,.030,.858,.884,.806,.028,.092,0.],
	"ladron_fuerte_1": [0.,.027,.891,.903,.845,.034,.096,-.10],
	"ladron_salame_1": [0.,.030,.863,.887,.807,.031,.103,-.12],
	"ladron_acrobata": [0.,.022,.893,.903,.851,.020,.085,0.],
	"ladron_cerebro": [0.,.026,.870,.892,.818,.021,.072,0.],
	"ladron_jefe": [0.,.027,.803,.815,.756,.030,.086,0.],
}
const NAMES := ["Susto","Burla","Enojo","Impacto","Parpadeo"]
const DIALOGUE := ["Habla","Parpadeo"]
const TWINS_DIALOGUE := ["Habla","Parpadeo","Susto","Burla","Enojo"]
static var cache := {}
var skin: MeshInstance3D
var lips: Node3D
var tongue: MeshInstance3D
var teeth: MeshInstance3D
var blink_time := 0.
var clock := 0.
var id: String
var weights := [0.,0.,0.,0.,0.]


func bind(sk: Skeleton3D, model: Node3D, key: String, dialogue := false) -> void:
	preload("res://scripts/characters/wardrobe.gd").bind(sk, model, key)
	id = key
	if not PROFILE.has(id):
		return
	var head := sk.find_bone("Head")
	if head < 0:
		return
	var rest := sk.get_bone_global_rest(head)
	for candidate in model.find_children("*","MeshInstance3D",true,false):
		if candidate.skin != null:
			skin = candidate
			break
	if not skin:
		return
	var cache_key := id+"_dialogue" if dialogue else id
	if not cache.has(cache_key):
		for i in skin.skin.get_bind_count():
			if skin.skin.get_bind_name(i) == "Head" or skin.skin.get_bind_bone(i) == head:
				var shapes := NAMES
				if dialogue:
					shapes = DIALOGUE if id in ["mama","papa"] else TWINS_DIALOGUE
				cache[cache_key] = _make_shapes(skin.mesh,rest*skin.skin.get_bind_pose(i),PROFILE[id],shapes)
				break
	if not cache.has(cache_key):
		skin = null
		return
	skin.mesh = cache[cache_key]
	blink_time = 1.2+fposmod(float(skin.get_instance_id()),2.6)
	if dialogue or id in ["ladron_acrobata","ladron_cerebro","ladron_jefe"]:
		# Conservar la boca o la máscara de la textura.
		return
	var p: Array = PROFILE[id]
	var socket := BoneAttachment3D.new()
	socket.name = "Expresion"
	sk.add_child(socket)
	socket.bone_idx = head
	var pivot := Node3D.new()
	socket.add_child(pivot)
	pivot.transform = rest.affine_inverse()*Transform3D(Basis(Vector3.UP,p[7]),Vector3(p[0],p[4],p[6]+.002))
	lips = Node3D.new()
	pivot.add_child(lips)
	_oval(Color("#491f29"),Vector3(1.,1.,.23),Vector3.ZERO)
	teeth = _oval(Color("#fff3d6"),Vector3(.88,.32,.136),Vector3(0,.44,.169))
	tongue = _oval(Color("#ee6973"),Vector3(.64,.49,.18),Vector3(0,-.48,.19))
	lips.hide()


func _oval(tint: Color, size: Vector3, pos: Vector3) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 16
	shape.rings = 8
	shape.radius = 1.
	shape.height = 2.
	var m := MeshInstance3D.new()
	m.mesh = shape
	m.scale = size
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = .9
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lips.add_child(m)
	return m


func _make_shapes(base: ArrayMesh, bind_pose: Transform3D, p: Array, names: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for key in names:
		mesh.add_blend_shape(key)
	var inv := bind_pose.basis.inverse()
	for part in base.get_surface_count():
		var arr := base.surface_get_arrays(part)
		var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var shapes: Array[Array] = []
		for expression in names:
			var vertices := points.duplicate()
			for i in points.size():
				var v := bind_pose * points[i]
				var x: float = v.x-p[0]
				var y: float = v.y
				var half: float = p[1]
				if absf(x)>half*2.18 or y<p[4]-.062 or y>p[3]+.05 or v.z<p[6]*.34:
					continue
				var mask := smoothstep(p[6]*.34,p[6]*.78,v.z)*(1.-smoothstep(half*1.32,half*2.18,absf(x)))
				var ey: float = y-p[2]
				var my: float = y-p[4]
				var dist := absf(x)/half
				# La ropa y el rostro comparten la misma malla de Tripo.
				# Dejar quietos el pasamontañas, la montura y el ala del sombrero.
				match id:
					"ladron_acrobata":
						mask *= smoothstep(.872,.886,y)*.64
					"ladron_cerebro":
						var lens := Vector2(absf(x)-.029,ey).length()
						mask *= 1.-.88*smoothstep(.010,.017,lens)*(1.-smoothstep(.021,.029,lens))
						mask *= 1.-smoothstep(.893,.904,y)
					"ladron_jefe":
						mask *= (1.-smoothstep(.811,.820,y))*.62
				var eye := exp(-pow((dist-1.)/.67,2.)-pow(ey/(half*.54),2.))
				var brow := exp(-pow((dist-.94)/.83,2.)-pow((y-p[3])/(half*.41),2.))
				var jaw := exp(-pow(x/(p[5]*1.44),2.)-pow(my/.029,2.))
				var end := smoothstep(.08,1.2,dist)
				var delta := Vector3.ZERO
				match expression:
					"Habla":
						# La mandíbula baja desde el labio inferior. La montura queda quieta.
						delta = Vector3(-.07*x,-.007,.0007)*jaw*(1.-smoothstep(-.006,.004,my))
						delta.y += .002*brow
					"Susto":
						delta.y = .014*brow+ey*.47*eye-.014*jaw
						delta.x = -.16*x*jaw
					"Burla":
						delta.y = brow*(.014 if x<0 else -.009)-ey*.42*eye+(.013*end-.007)*jaw
						delta.x = x*.24*jaw
					"Enojo":
						delta.y = brow*lerpf(-.016,.009,end)-ey*.32*eye+(.003-.02*end)*jaw
					"Impacto":
						delta.y = -.009*brow-ey*.69*eye-.014*jaw
						delta.x = .007*jaw
					"Parpadeo":
						delta.y = -ey*.94*eye
						if id == "papa":
							delta.y *= 1.-smoothstep(.007,.012,absf(ey))
				vertices[i] += inv * (delta*mask)
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = vertices
			shape[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
			shape[Mesh.ARRAY_TANGENT] = arr[Mesh.ARRAY_TANGENT]
			shapes.append(shape)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,shapes,{},base.surface_get_format(part)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(part,base.surface_get_material(part))
	return mesh


func _blink(dt: float) -> float:
	clock += dt
	blink_time -= dt
	if blink_time < -.16:
		blink_time = 3.25+sin(clock)*.8
	return sin(-blink_time/.16*PI) if blink_time < 0. else 0.


func speak(dt: float, strength: float, mood := Vector3.ZERO) -> void:
	if not skin:
		return
	skin.set_blend_shape_value(0,strength)
	skin.set_blend_shape_value(1,_blink(dt))
	if skin.get_blend_shape_count() == TWINS_DIALOGUE.size():
		for i in 3:
			skin.set_blend_shape_value(i+2,mood[i])


func update(dt: float, pose: int, strength:=1.) -> void:
	if not skin:
		return
	var blink := _blink(dt)
	if pose >= 0:
		blink = 0.
	for i in NAMES.size():
		var value := blink if i==4 else (strength if i==pose else 0.)
		weights[i] = lerpf(weights[i],value,1.-exp(-dt*(32. if i==4 else 16.)))
		skin.set_blend_shape_value(i,weights[i])
	if not lips:
		return
	var scared: float = weights[0]
	var tease: float = weights[1]
	var angry: float = weights[2]
	var hit: float = weights[3]
	var open := scared+tease+angry+hit
	lips.visible = open > .09
	if not lips.visible:
		return
	lips.position.y = -.008*scared-.003*tease-.005*angry-.009*hit
	lips.position.x = hit*.004
	lips.rotation.z = -.055*tease+.09*hit
	lips.scale = Vector3((scared*.6+tease*.88+angry*.84+hit*.66)*PROFILE[id][5],
		.017*scared+(.014+.003*sin(clock*22.))*tease+.008*angry+.014*hit,.022*open)
	teeth.visible = tease+angry > .3
	tongue.visible = tease+scared+hit > .29
	tongue.position.y = -.57-.36*tease
