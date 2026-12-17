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
const TWINS_DIALOGUE := ["Habla","Parpadeo","Susto","Burla","Enojo","Sonrisa"]
# Elevación de cejas, apertura de párpados, lado dominante y velocidad de reacción.
const ACTING := {
	"maximo": Vector4(1.14,1.05,-.31,15.),
	"constantino": Vector4(.93,.92,1.,22.),
	"ladron_novato_1": Vector4(1.,1.18,-.37,18.),
	"ladron_novato_2": Vector4(1.1,.86,.82,20.),
	"ladron_fuerte_1": Vector4(.64,.55,-.22,11.),
	"ladron_salame_1": Vector4(.91,1.19,-1.,14.),
	"ladron_acrobata": Vector4(.74,.83,.68,24.),
	"ladron_cerebro": Vector4(.66,.72,-.49,16.),
	"ladron_jefe": Vector4(.65,.57,-.47,12.),
}
static var cache := {}
var skin: MeshInstance3D
var lips: Node3D
var blink_time := 0.
var clock := 0.
var id: String
var style := Vector4(1.,1.,0.,16.)
var weights := [0.,0.,0.,0.,0.,0.]

# Todas las caras comparten el mismo orden de claves en el GLB generado por Blender.
# Los índices se resuelven por nombre al importar para tolerar otra exportación.
const MORPHS := ["Abre","Redondea","Estira","Pronuncia","Susto","Burla","Enojo","Impacto","Sonrisa",
	"Parpadeo","Entrecierra","Asombro","Guino","Mira","MiraArriba"]
static var heads := {}
var face: MeshInstance3D
var indices := PackedInt32Array()
# En una viñeta se indica a quién mira. Fuera del diálogo conserva
# pequeños movimientos espontáneos sincronizados con los parpadeos.
var gaze_target := Vector2.INF
var opening := 0.
var viseme := Vector4.ZERO
var _speech := preload("res://scripts/characters/speech_track.gd").new()
var _time := 0.
var _duration := 0.
var _chewing := Vector4.ZERO


static func _load_heads() -> void:
	if heads.is_empty():
		var source: Node3D = preload("res://assets/models/faces/humanos.glb").instantiate()
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.roughness = .77
		paint.metallic_specular = .21
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		for item in source.find_children("*","MeshInstance3D",true,false):
			item.mesh.surface_set_material(0,paint)
			heads[String(item.name)] = [item.mesh,item.get_meta("extras")["boca"]]
		source.free()


func _attach(sk: Skeleton3D, model: Node3D, head: int, rest: Transform3D) -> void:
	_load_heads()
	if not heads.has(id):
		push_error("Falta el rostro de "+id)
		return
	var socket := BoneAttachment3D.new()
	socket.name = "Expresion"
	sk.add_child(socket)
	socket.bone_idx = head
	face = MeshInstance3D.new()
	face.name = "Rostro"
	face.mesh = heads[id][0]
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	socket.add_child(face)
	face.transform = rest.affine_inverse()*sk.global_transform.affine_inverse()*model.global_transform
	for key in MORPHS:
		indices.append(face.find_blend_shape_by_name(key))
	lips = Node3D.new()
	lips.name = "Boca"
	face.add_child(lips)
	var center: Array = heads[id][1]
	lips.position = Vector3(center[0],center[1],center[2]) * .001


func mouth_position() -> Vector3:
	return lips.global_position if is_instance_valid(lips) else Vector3.ZERO


func reset() -> void:
	say("")
	_chewing = Vector4.ZERO
	viseme = Vector4.ZERO
	opening = 0.
	gaze_target = Vector2.INF
	weights.fill(0.)
	for mesh in [skin,face]:
		if is_instance_valid(mesh):
			for i in mesh.get_blend_shape_count():
				mesh.set_blend_shape_value(i,0.)


func say(text: String, duration := 0.) -> void:
	_time = 0.
	_duration = (duration if duration>0. else clampf(text.length()*.072,.48,3.8)) if not text.is_empty() else 0.
	_speech.prepare(text,_duration)


func talking() -> bool:
	return _time < _duration


func chew(amount: float, rounded := 0.) -> void:
	_chewing = Vector4(clampf(amount,0.,1.),clampf(rounded,0.,1.),0.,0.)


func bind(sk: Skeleton3D, model: Node3D, key: String, dialogue := false) -> void:
	preload("res://scripts/characters/wardrobe.gd").bind(sk, model, key)
	id = key
	style = ACTING.get(id,style)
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
	_attach(sk,model,head,rest)
	if not face:
		skin = null
		return
	_prepare_shapes(head,rest,dialogue)
	blink_time = 1.2+fposmod(float(skin.get_instance_id()),2.6) if skin else 0.


# La generación de gestos recorre todos los vértices. Hacerla durante la
# carga inicial en vez de detener un plano al entrar el primer pasajero.
func prepare_dialogue(key: String, source: PackedScene) -> void:
	if cache.has(key+"_dialogue"):
		return
	_load_heads()
	id = key
	style = ACTING.get(id,style)
	var model := source.instantiate()
	var sk := model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	for candidate in model.find_children("*","MeshInstance3D",true,false):
		if candidate.skin != null:
			skin = candidate
			var head := sk.find_bone("Head")
			_prepare_shapes(head,sk.get_bone_global_rest(head),true)
			break
	model.free()


func _prepare_shapes(head: int, rest: Transform3D, dialogue: bool) -> void:
	var cache_key := id+"_dialogue" if dialogue else id
	if not cache.has(cache_key):
		for i in skin.skin.get_bind_count():
			if skin.skin.get_bind_name(i) == "Head" or skin.skin.get_bind_bone(i) == head:
				var shapes := NAMES
				if dialogue:
					shapes = DIALOGUE if id in ["mama","papa"] else TWINS_DIALOGUE
				cache[cache_key] = _make_shapes(skin.mesh,rest*skin.skin.get_bind_pose(i),PROFILE[id],shapes,i)
				break
	if not cache.has(cache_key):
		skin = null
		return
	skin.mesh = cache[cache_key]


func _make_shapes(base: ArrayMesh, bind_pose: Transform3D, p: Array, names: Array, head_bind: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for key in names:
		mesh.add_blend_shape(key)
	var inv := bind_pose.basis.inverse()
	for part in base.get_surface_count():
		var arr := base.surface_get_arrays(part)
		var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		# La cara de Blender sigue Head. Parte del mentón de los modelos
		# originales seguía Neck, de modo que al girar se cruzaban dos caras.
		# Transferimos gradualmente los pesos hacia Head sin afectar el cuello,
		# la nuca ni vértices de ropa. Los índices son de enlace de la piel.
		var links: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights_in_skin: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		@warning_ignore("integer_division")
		var stride := links.size()/points.size()
		var mouth: Array = heads[id][1]
		for i in points.size():
			var v := bind_pose * points[i] * 1000.
			var dy: float = (v.y-mouth[1])/mouth[4]
			if dy <= -58. or v.z <= 0.:
				continue
			var lift := smoothstep(-58.,-30.,dy)
			var forward := smoothstep(.12,.48,v.z/mouth[2])
			var rigid := lift*forward
			if rigid>0.:
				var offset := i*stride
				for j in range(offset,offset+stride):
					if links[j]!=head_bind or weights_in_skin[j]<=0.:
						continue
					if weights_in_skin[j]<1.:
						for k in range(offset,offset+stride):
							weights_in_skin[k] *= 1.-rigid
						weights_in_skin[j] += rigid
					break
			# Reservar espacio bajo ojos y labios para las piezas móviles.
			# El original de Constantino tiene las pestañas pintadas
			# sobre una arista elevada que atraviesa el párpado al guiñar.
			if id=="constantino" and v.z>54. and absf(v.y-799.)<27.:
				var eye_x := (-11. if v.x<25. else 63.)
				var radius := Vector2((v.x-eye_x)/22.,(v.y-799.)/20.).length()
				points[i] -= inv * Vector3(0.,0.,.008*(1.-smoothstep(.96,1.29,radius)))
			elif id=="maximo" and v.z>65. and absf(v.y-819.)<24.:
				var radius := Vector2((absf(v.x+1.)-44.)/23.,(v.y-819.)/17.).length()
				points[i] -= inv * Vector3(0.,0.,.0054*(1.-smoothstep(.96,1.29,radius)))
			if dy < -22. or dy > 11. or v.z < mouth[2]*.48:
				continue
			var dx: float = (v.x-mouth[0])/mouth[3]
			var distance := Vector2(dx,dy/(11. if dy>0. else 23.)).length()
			var recess: float = .009*mouth[4]*(1.-smoothstep(.66,1.14,distance))
			points[i] -= inv * Vector3(0.,0.,recess)
		arr[Mesh.ARRAY_VERTEX] = points
		arr[Mesh.ARRAY_WEIGHTS] = weights_in_skin
		var shapes: Array[Array] = []
		# Las distancias a cejas, ojos y mandíbula son comunes a los gestos.
		# Recorrer la malla una sola vez al crear la cara de este personaje.
		var poses: Array[PackedVector3Array] = []
		for k in names.size():
			poses.append(points.duplicate())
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
			var corner := smoothstep(.08,1.,absf(x)/p[5])
			var bias := clampf(x/half,-1.,1.)*style.z
			var cheek := exp(-pow((dist-1.2)/.68,2.)-pow((my-.018)/.022,2.))
			for k in names.size():
				var expression: String = names[k]
				var delta := Vector3.ZERO
				match expression:
					"Habla":
						# La mandíbula baja desde el labio inferior. La montura queda quieta.
						delta = Vector3(-.07*x,-.007,.0007)*jaw*(1.-smoothstep(-.006,.004,my))
						delta.y += .0004*brow
					"Susto":
						delta.y = style.x*(.01-.003*end+.002*bias)*brow+ey*.24*style.y*eye
						delta.y -= (.009+.003*corner)*jaw
						delta.x = -.13*x*jaw
					"Burla","Sonrisa":
						# Sonrisa suave para la familia y media sonrisa desafiante al provocar.
						var tease: bool = expression=="Burla"
						delta.y = brow*(.002-.009*bias if tease else .0015)
						delta.y -= ey*(.24+.16*bias if tease else .16)*eye
						delta.y += (.011*corner-.002+.005*bias)*jaw+.004*cheek
						delta.x = x*(.17 if tease else .12)*jaw
						delta.z = .002*cheek
					"Enojo":
						delta.y = brow*style.x*lerpf(-.012,.004,end)-ey*.23*eye
						delta.y += (.002-.012*corner)*jaw
						delta.x = -.05*x*brow
					"Impacto":
						delta.y = -.004*brow-ey*(.72-.15*bias)*eye-(.006+.003*bias)*jaw
						delta.x = .004*style.z*jaw
					"Parpadeo":
						delta.y = -.001*brow
				# Labios y ojos se articulan en Blender. Aquí sólo acompañan cejas,
				# mejillas y mentón para evitar duplicar el desplazamiento.
				var falloff := 1.-.94*maxf(eye,jaw)
				poses[k][i] += inv * (delta*mask*falloff)
		for vertices in poses:
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = vertices
			shape[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
			shape[Mesh.ARRAY_TANGENT] = arr[Mesh.ARRAY_TANGENT]
			shapes.append(shape)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,shapes,{},base.surface_get_format(part)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		var mat := base.surface_get_material(part)
		if mat is StandardMaterial3D:
			# Las texturas de rugosidad siguen definiendo el brillo local.
			# Suavizar los reflejos de piel, sobre todo en mamá y papá.
			mat = mat.duplicate()
			mat.metallic_specular = .18
			mat.metallic = minf(mat.metallic,.22)
		mesh.surface_set_material(part,mat)
	return mesh


func _blink(dt: float) -> float:
	clock += dt
	blink_time -= dt
	if blink_time < -.195:
		blink_time = 3.25+sin(clock)*.8
	# Cierre veloz, contacto y reapertura suave.
	return smoothstep(0.,.064,-blink_time)*(1.-smoothstep(.098,.195,-blink_time))


func speak(dt: float, strength: float, mood := Vector3.ZERO, smile := 0., squint := 0.,
		rounding := 0., spread := 0., tongue := 0., articulating := 0.) -> void:
	if not skin:
		return
	weights = [mood.x,mood.y,mood.z,0.,maxf(_blink(dt),squint),smile]
	viseme = Vector4(strength,rounding,spread,tongue).clampf(0.,1.)
	_perform(articulating)


func update(dt: float, pose: int, strength:=1.) -> void:
	if not skin:
		return
	for i in weights.size():
		if i==4:
			weights[i] = _blink(dt)
		else:
			var value := clampf(strength,0.,1.) if pose==i else 0.
			weights[i] = lerpf(weights[i],value,1.-exp(-dt*style.w))
	_time += dt
	viseme = _speech.sample(_time) if _time<_duration else _chewing
	_perform(_speech.weight(_time))


func _perform(articulating := 0.) -> void:
	# Mezclas convexas por zona. Un parpadeo llega a cerrar los párpados
	# incluso al sonreír o gritar. La dicción tiene prioridad sobre la mueca.
	var fright: float = weights[0]
	var tease: float = weights[1]
	var anger: float = weights[2]
	var hit: float = weights[3]
	var blink: float = weights[4]
	var smile: float = weights[5]
	var total := maxf(1.,fright+tease+anger+hit+smile)
	var vowel := viseme.x
	var roundness := viseme.y
	var wide := viseme.z
	var tip := smoothstep(.28,.85,viseme.w)
	var voice := clampf(maxf(vowel*1.12,maxf(roundness,maxf(wide,tip))),0.,1.)
	var accent := maxf(1.,roundness+wide+tip)
	var acting := (1.-voice)*(1.-clampf(articulating,0.,1.))/total
	opening = voice*(1.-.32*roundness-.6*wide-.56*tip) + acting*(fright+.72*tease+.3*anger+.62*hit+.31*smile)
	opening = clampf(opening,0.,1.)
	if skin.get_blend_shape_count()==NAMES.size():
		for i in range(4):
			skin.set_blend_shape_value(i,weights[i]/total)
		skin.set_blend_shape_value(4,blink)
	else:
		skin.set_blend_shape_value(0,vowel)
		skin.set_blend_shape_value(1,blink)
		if skin.get_blend_shape_count()==TWINS_DIALOGUE.size():
			for i in 3:
				skin.set_blend_shape_value(i+2,weights[i]/total)
			skin.set_blend_shape_value(5,smile/total)
	if not face:
		return
	var free := (1.-blink)/total
	var gaze := gaze_target
	if not gaze.is_finite():
		gaze = Vector2(.37*sin(clock*1.63+style.x*6.)+.11*sin(clock*3.2),.08*sin(clock*1.14))
	gaze = gaze.limit_length()*(1.-blink)
	var controls := [
		voice*maxf(0.,1.-roundness-wide-tip),voice*roundness/accent,voice*wide/accent,voice*tip/accent,
		fright*acting,tease*acting,anger*acting,hit*acting,smile*acting,
		blink+free*hit,(.82*anger+.52*smile)*free,fright*free,tease*free,gaze.x,gaze.y]
	for i in indices.size():
		face.set_blend_shape_value(indices[i],controls[i])
