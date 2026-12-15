extends Node
## Contrato del GLB de Blender y de la mezcla de gestos y visemas.
const Face := preload("res://scripts/characters/facial_performance.gd")
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func value(f: Face, key: String) -> float:
	return f.face.get_blend_shape_value(f.face.find_blend_shape_by_name(key))


func _verify_weights(f: Face, sk: Skeleton3D) -> void:
	# El accesorio y su piel deben seguir al mismo hueso al girar. La malla
	# de Máximo antes retenía hasta un 47 % del cuello alrededor de la boca.
	var skin := f.skin.skin
	var head := sk.find_bone("Head")
	var link := -1
	for i in skin.get_bind_count():
		if skin.get_bind_name(i)=="Head" or skin.get_bind_bone(i)==head:
			link = i
			break
	check(link>=0,f.id+" enlace de cabeza")
	if link<0:
		return
	var xform := sk.get_bone_global_rest(head)*skin.get_bind_pose(link)
	var profile: Array = Face.PROFILE[f.id]
	var minimum := 1.
	var counts := Vector2i.ZERO
	for part in f.skin.mesh.get_surface_count():
		var arr := f.skin.mesh.surface_get_arrays(part)
		var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var links: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		@warning_ignore("integer_division")
		var stride := links.size()/points.size()
		for i in points.size():
			var v := xform*points[i]
			var dx := absf(v.x-profile[0])
			if v.z<.53*profile[6]:
				continue
			if absf(v.y-profile[4])<.018 and dx<profile[5]:
				counts.x+=1
			elif absf(v.y-profile[2])<.011 and absf(dx-profile[1])<.014:
				counts.y+=1
			else:
				continue
			var influence := 0.
			for j in range(i*stride,(i+1)*stride):
				if links[j]==link:
					influence+=weights[j]
			minimum=minf(minimum,influence)
	check(counts.x>0 and counts.y>0 and minimum>.999,f.id+" piel de boca y ojos "+str(counts)+" mínimo "+str(minimum))


func _verify(id: String) -> void:
	var model: Node3D = load("res://assets/models/characters/"+id+".glb").instantiate()
	add_child(model)
	var sk: Skeleton3D = model.find_children("*","Skeleton3D",true,false)[0]
	var f := Face.new()
	f.bind(sk,model,id,id in ["maximo","constantino","mama","papa"])
	check(f.face != null and f.skin != null and f.lips != null,id+" piezas")
	if f.face == null or f.skin == null or f.lips == null:
		model.free()
		return
	check(f.face.get_parent() is BoneAttachment3D and f.face.get_parent().bone_name=="Head",id+" anclaje")
	check(f.face.get_blend_shape_count()==Face.MORPHS.size() and not f.indices.has(-1),id+" claves")
	check(f.face.mesh.surface_get_material(0).vertex_color_use_as_albedo,id+" color")
	_verify_weights(f,sk)
	f.blink_time = 4.
	f.gaze_target = Vector2(.4,-.6)
	f.speak(.01,0.)
	check(is_equal_approx(value(f,"Mira"),.4) and is_equal_approx(value(f,"MiraArriba"),-.6),id+" mirada dirigida")
	f.speak(.01,1.)
	check(value(f,"Abre")>.99,id+" vocal abierta")
	f.speak(.01,.62,Vector3.ZERO,0.,0.,1.)
	check(value(f,"Redondea")>.99 and value(f,"Abre")<.01,id+" redondeo")
	f.speak(.01,.26,Vector3.ZERO,0.,0.,0.,1.)
	check(value(f,"Estira")>.99,id+" sonrisa vocálica")
	f.speak(.01,.32,Vector3.ZERO,0.,0.,0.,0.,.99)
	check(value(f,"Pronuncia")>.99,id+" punta de lengua")
	f.speak(.01,0.,Vector3(1.,0.,0.),0.,1.,0.,0.,0.,1.)
	check(f.opening==0. and value(f,"Susto")==0.,id+" pausa incluso con miedo")
	check(value(f,"Parpadeo")>.99 and value(f,"Asombro")<.01,id+" párpados juntos")
	f.reset()
	f.update(.6,1)
	check(value(f,"Burla")>.98 and value(f,"Guino")>.98,id+" lengua y guiño")
	f.blink_time = .01
	f.update(.09,1)
	check(value(f,"Parpadeo")>.99 and value(f,"Guino")<.01 and value(f,"Burla")>.95,id+" parpadeo durante la mueca")
	f.say("Mamá mira a Tiimo.",1.)
	var peak := 0.
	var bounded := true
	for i in 90:
		f.update(1./60.,-1)
		peak = maxf(peak,f.opening)
		var mouth := 0.
		var eyes := 0.
		for k in 13:
			var v := f.face.get_blend_shape_value(f.indices[k])
			if k<9:
				mouth+=v
			else:
				eyes+=v
		bounded = bounded and mouth<=1.001 and eyes<=1.001
	check(bounded,id+" límites de pesos")
	check(peak>.55 and f.opening<.01 and f.viseme.is_zero_approx(),id+" termina la frase")
	f.reset()
	check(f.opening==0. and value(f,"Abre")==0. and value(f,"Parpadeo")==0.,id+" reposo")
	f.say("El próximo acto.",3.)
	f.reset()
	f.update(.6,0)
	check(value(f,"Susto")>.98,id+" el reinicio libera la boca para otros gestos")
	model.free()


func _ready() -> void:
	await get_tree().process_frame
	for id in Face.PROFILE:
		_verify(id)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)
