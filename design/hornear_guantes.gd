extends SceneTree
## Desde el repo con el proyecto ya importado por Godot.
## godot --headless --path game --script "$PWD/design/hornear_guantes.gd"
## Las muestras de colisión incluyen los pesos de la falange contigua.
## Las costuras UV no añaden puntos y los materiales no intervienen.
const DIR := "res://assets/models/characters/"
const Hand := preload("res://scripts/characters/articulated_hand.gd")


func _initialize() -> void:
	var models := {}
	for file in DirAccess.get_files_at(DIR):
		if not file.begins_with("ladron_") or not file.ends_with(".glb"):
			continue
		var actor: Node3D = load(DIR+file).instantiate()
		var sk: Skeleton3D = actor.find_children("*","Skeleton3D",true,false)[0]
		var model: MeshInstance3D = actor.find_children("*","MeshInstance3D",true,false)[0]
		var hands := {}
		for side in ["Left","Right"]:
			var samples := _sample(model,sk,Hand.new(sk,side))
			if samples.points.is_empty():
				push_error("No hay muestras en "+file+" "+side)
				actor.free()
				quit(1)
				return
			hands[side] = samples
			print(file," ",side," ",samples.points.size())
		models[file.get_basename()] = hands
		actor.free()
	if models.size()<7:
		push_error("Faltan ladrones")
		quit(1)
		return
	var profiles := Resource.new()
	profiles.set_meta("models",models)
	quit(ResourceSaver.save(profiles,DIR+"guantes.res",ResourceSaver.FLAG_COMPRESS))


func _sample(model: MeshInstance3D, sk: Skeleton3D, hand: Hand) -> Dictionary:
	var mesh := model.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
	var links: PackedInt32Array = mesh[Mesh.ARRAY_BONES]
	var influence: PackedFloat32Array = mesh[Mesh.ARRAY_WEIGHTS]
	@warning_ignore("integer_division")
	var stride := links.size()/vertices.size()
	var skin := model.skin
	var bone := PackedInt32Array()
	for i in skin.get_bind_count():
		var index := sk.find_bone(skin.get_bind_name(i))
		bone.append(index if index>=0 else skin.get_bind_bone(i))
	var seen := {}
	var names := PackedStringArray()
	var bind: Array[Transform3D] = []
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	var weights := PackedFloat32Array()
	var ends := PackedInt32Array()
	for i in vertices.size():
		var base := i*stride
		var amount := 0.
		for k in range(base,base+stride):
			if bone[links[k]] in hand.joints:
				amount += influence[k]
		if amount<.5:
			continue
		var cell := vertices[i].snapped(Vector3.ONE*.0001)
		if seen.has(cell):
			continue
		seen[cell] = true
		points.append(vertices[i])
		var total := .0
		for k in range(base,base+stride):
			if influence[k]<=.00001:
				continue
			var slot := links[k]
			var label := sk.get_bone_name(bone[slot])
			var index := names.find(label)
			if index<0:
				index = names.size()
				bind.append(skin.get_bind_pose(slot))
				names.append(label)
			total += influence[k]
			indices.append(index)
			weights.append(influence[k])
		for k in range(ends[-1] if not ends.is_empty() else 0,weights.size()):
			weights[k] /= total
		ends.append(indices.size())
	return {"names":names,"bind":bind,"points":points,"indices":indices,"weights":weights,"ends":ends}
