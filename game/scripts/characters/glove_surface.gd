extends RefCounted
## Contorno de las yemas en espacio de cada falange. Ver design/hornear_guantes.gd.
## Sólo se carga la tabla de contactos. El juego no lee la malla en cada gesto.
const Solid := preload("res://scripts/characters/grip_solid.gd")
var bones := PackedInt32Array()
var bind: Array[Transform3D]
var points: PackedVector3Array
var indices: PackedInt32Array
var ends: PackedInt32Array
var weights: PackedFloat32Array
var matrices: Array[Transform3D] = []
var closest := Vector3.ZERO


func bind_to(sk: Skeleton3D, samples: Dictionary) -> bool:
	for label in samples.names:
		var index := sk.find_bone(label)
		if index<0:
			return false
		bones.append(index)
	bind.assign(samples.bind)
	points = samples.points
	indices = samples.indices
	ends = samples.ends
	weights = samples.weights
	matrices.resize(bones.size())
	return true


func distance(sk: Skeleton3D, solid: Solid, frame: Transform3D) -> float:
	for i in bones.size():
		matrices[i] = frame*sk.get_bone_global_pose(bones[i])*bind[i]
	var gap := INF
	var k := 0
	for i in points.size():
		var point := Vector3.ZERO
		while k<ends[i]:
			point += (matrices[indices[k]]*points[i])*weights[k]
			k += 1
		var d := solid.distance(point)
		if d<gap:
			gap = d
			closest = point
	return gap
