extends RefCounted
## Se conserva una copia de cada accesorio. La pose de referencia de Blender se
## deshace en el hueso correspondiente para que el broche o la tela lo acompañen.
static var pieces := {}


static func bind(sk: Skeleton3D, model: Node3D, id: String) -> void:
	if pieces.is_empty():
		var source := preload("res://assets/models/characters/vestuario.glb").instantiate()
		for item in source.find_children("*", "MeshInstance3D", true, false):
			var names := String(item.name).split("__")
			if names.size() != 2:
				continue
			if not pieces.has(names[0]):
				pieces[names[0]] = {}
			pieces[names[0]][names[1]] = item.mesh
		source.free()
	if not pieces.has(id):
		return
	var to_skeleton := sk.global_transform.affine_inverse() * model.global_transform
	for target in pieces[id]:
		var idx := sk.find_bone(target)
		if idx < 0 and id == "tiimo":
			for i in sk.get_bone_count():
				if sk.get_bone_name(i).ends_with(target):
					idx = i
					break
		if idx < 0:
			push_warning("Vestuario sin anclaje %s %s" % [id, target])
			continue
		var attachment := BoneAttachment3D.new()
		attachment.name = "Vestuario_" + target
		sk.add_child(attachment)
		attachment.bone_idx = idx
		var item := MeshInstance3D.new()
		item.mesh = pieces[id][target]
		attachment.add_child(item)
		item.transform = sk.get_bone_global_rest(idx).affine_inverse() * to_skeleton
