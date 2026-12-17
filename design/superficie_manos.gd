extends RefCounted
## Utilidades exclusivas de las pruebas sin renderizado. Evaluar los vértices
## deformados en el mismo espacio del sólido que usa la mano durante el juego.
const Hand := preload("res://scripts/characters/articulated_hand.gd")
const Solid := preload("res://scripts/characters/grip_solid.gd")


static func prepare(mesh: MeshInstance3D, sk: Skeleton3D, overlay, check: Callable) -> Dictionary:
	var skin := mesh.skin
	var arr := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var slots: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	@warning_ignore("integer_division")
	var stride := slots.size() / points.size()
	var links := PackedInt32Array()
	for k in skin.get_bind_count():
		var bone := sk.find_bone(skin.get_bind_name(k))
		if bone < 0:
			bone = skin.get_bind_bone(k)
		check.call(bone >= 0, "hueso de piel %d" % k)
		links.append(bone)
	var fingers := {}
	for side in ["Left","Right"]:
		var ids := PackedInt32Array()
		var hand: Hand = overlay.hands[side]
		for i in points.size():
			var amount := 0.
			for k in stride:
				var idx := i*stride+k
				if links[slots[idx]] in hand.joints:
					amount += weights[idx]
			if amount >= .5:
				ids.append(i)
		check.call(not ids.is_empty(), "falanges con vértices "+side)
		fingers[side] = ids
	return {"skin":skin, "points":points, "weights":weights, "slots":slots,
		"stride":stride, "links":links, "fingers":fingers}


static func distance(data: Dictionary, sk: Skeleton3D, side: String, solid: Solid) -> float:
	var matrices: Array[Transform3D] = []
	var points: PackedVector3Array = data.points
	var weights: PackedFloat32Array = data.weights
	var slots: PackedInt32Array = data.slots
	var stride: int = data.stride
	for k in data.links.size():
		matrices.append(sk.global_transform*sk.get_bone_global_pose(data.links[k])*data.skin.get_bind_pose(k))
	var distance := INF
	for i: int in data.fingers[side]:
		var position := Vector3.ZERO
		var total := 0.
		for k in stride:
			var idx := i*stride+k
			if weights[idx] > .00001:
				position += (matrices[slots[idx]]*points[i])*weights[idx]
				total += weights[idx]
		distance = minf(distance, solid.distance(position/total))
	return distance


static func contact_for(overlay, side: String, with_torch: bool) -> Dictionary:
	var contact: Dictionary = overlay.contacts.get(side,{})
	if with_torch and side=="Right" and not contact.has("solid") and is_instance_valid(overlay.hand_light):
		var torch = overlay.hand_light
		if torch.visible and torch._solved:
			var center: Vector3 = torch.global_position
			var axis: Vector3 = torch.global_basis.z
			contact = {"grip":"torch","solid":Solid.capsule(center-axis*.0515,center+axis*.0515,.017*axis.length())}
	if not contact.has("solid") or contact.get("weight",1.) < .96:
		return {}
	return contact
