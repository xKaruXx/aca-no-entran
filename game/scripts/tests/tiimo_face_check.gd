extends Node
## Ejecutar con godot --headless --path game res://scenes/tests/tiimo_face_check.tscn
const Pet := preload("res://scripts/characters/prologue_tiimo.gd")
var errors := 0
var checks := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ", message)
		errors += 1


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	var pet := Pet.new()
	add_child(pet)
	pet.setup(Vector3.ZERO, 0., .48)
	var dog: TiimoDog = preload("res://scenes/characters/tiimo_dog.tscn").instantiate()
	add_child(dog)
	dog.set_physics_process(false)
	await get_tree().process_frame
	check(dog._skeleton != null and dog.face._mouth != null, "modelo de partida")
	check(pet.sk != null and pet.face._mouth != null, "modelo del prólogo")
	if errors == 0:
		check(not pet.sk.has_node("Vestuario_Spine_4") and not dog._skeleton.has_node("Vestuario_Spine_4"), "Tiimo sin pañuelo en las dos escenas")
		var clothes := preload("res://assets/models/characters/vestuario.glb").instantiate()
		check(not clothes.find_child("tiimo__*", true, false), "la biblioteca de ropa ya no incluye el pañuelo")
		for part: MeshInstance3D in clothes.find_children("*", "MeshInstance3D", true, false):
			var mat := part.mesh.surface_get_material(0) as StandardMaterial3D
			check(mat != null and mat.vertex_color_use_as_albedo, "color de vestuario "+part.name)
		clothes.free()
		_rig(pet)
		_panels(pet)
		_live(dog)
		check(pet.face._mouth != dog.face._mouth, "instancias independientes")
	print("TIIMO FACE CHECKS ", checks, " ERRORS ", errors)
	get_tree().quit(int(errors != 0))


func _rig(pet: Pet) -> void:
	var source := preload("res://assets/models/characters/tiimo.glb").instantiate()
	var original := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	check(original.get_bone_count()==pet.sk.get_bone_count(), "cantidad de huesos")
	for i in original.get_bone_count():
		var bone := original.get_bone_name(i)
		var idx := pet.sk.find_bone(bone)
		check(idx>=0 and pet.sk.get_bone_global_rest(idx).origin.distance_to(original.get_bone_global_rest(i).origin)<.0001, str(bone))
	source.free()
	for part in [pet.face._body,pet.face._lids,pet.face._mouth]:
		check(part.skin != null and part.get_blend_shape_count()>=3, "pesos y claves de " + part.name)
		for i in part.get_blend_shape_count():
			check(part.get_blend_shape_value(i)==0., "reposo de " + str(part.mesh.get_blend_shape_name(i)))
	pet.face.pose(1., .5, 1., 1., -.8)
	check(pet.face._body.get("blend_shapes/Mandibula")==1., "apertura de mandíbula")
	check(pet.face._mouth.get("blend_shapes/Lengua")==1., "jadeo")
	check(pet.face._lids.get("blend_shapes/Curva")==1., "corrección a mitad del parpadeo")
	pet.face.pose(0., 1., 1., 0., 0.)
	check(pet.face._mouth.get("blend_shapes/Lengua")==0., "boca cerrada oculta la lengua")
	check(pet.face._lids.get("blend_shapes/Cierre")==1., "cierre completo")


func _panels(pet: Pet) -> void:
	var mouth := pet.face._mouth
	pet.present(1, 1.13)
	check(pet.face._lids.get("blend_shapes/Cierre")==1., "parpadeo espontáneo")
	pet.present(1, 2.54)
	check(mouth.get("blend_shapes/Mandibula")==0., "escucha su nombre")
	pet.present(2, 2.72)
	check(mouth.get("blend_shapes/Mandibula")>.8 and pet.face._lids.get("blend_shapes/Cierre")==1., "aullido")
	pet.present(5, 3.845)
	check(mouth.get("blend_shapes/Mandibula")>.99, "ladrido del prólogo")
	for twin in [true, false]:
		var beat := 2.94 if twin else 5.78
		pet.present(6, beat)
		var bone := int(pet.bones.Head_1)
		var head := pet.sk.global_transform*pet.sk.get_bone_global_pose(bone)*pet.sk.get_bone_global_rest(bone).affine_inverse()
		var cheek := Vector3(.03 if twin else -.03,.56,.53)
		pet.lick(beat,twin,head*(pet._model.affine_inverse()*(cheek*.48)))
		check(mouth.get("blend_shapes/LamidaZ")>.4 and signf(mouth.get("blend_shapes/LamidaX"))==signf(cheek.x), "alcanza la mejilla correspondiente")
		pet.present(6, beat+.56)
		check(mouth.get("blend_shapes/LamidaZ")==0., "vuelve al hocico")


func _live(dog: TiimoDog) -> void:
	var mouth := dog.face._mouth
	dog._bark_anim_timer = .45
	dog._update_tiimo_skeleton_anim(.225)
	check(mouth.get("blend_shapes/Mandibula")>.99 and mouth.get("blend_shapes/Lengua")==0., "ladra sin sacar la lengua")
	for i in 40:
		dog._update_tiimo_skeleton_anim(.016, .069)
	check(mouth.get("blend_shapes/Lengua")>.5, "jadea al correr")
	for i in 95:
		dog._update_tiimo_skeleton_anim(.016)
	check(mouth.get("blend_shapes/Mandibula")==0., "recupera el aliento")
	dog._grip_left = 1.
	dog._update_tiimo_skeleton_anim(.016)
	check(mouth.get("blend_shapes/Mandibula")>.3 and mouth.get("blend_shapes/Lengua")==0., "presa firme")
	dog._grip_left = 0.
	dog._fiambre_distract_timer = 1.
	dog._has_move_target = false
	dog._update_tiimo_skeleton_anim(.016)
	check(mouth.get("blend_shapes/Mandibula")>0. and mouth.get("blend_shapes/Lengua")==0., "mastica el fiambre")
	dog._on_restart_act_requested()
	check(mouth.get("blend_shapes/Mandibula")==0. and dog.face._pant==0., "reinicia en reposo")
