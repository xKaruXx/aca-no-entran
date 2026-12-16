extends RefCounted
## Cápsulas en el espacio del esqueleto para los brazos. Desviar el codo
## alrededor del eje hombro-muñeca conserva la mano que ya toca una pieza.
var corrections := 0
var _bias := {"Left":0.,"Right":0.}
var _support := {}
var _last_floor := INF


func arms(sk: Skeleton3D, rig, dt: float) -> void:
	var bones: Dictionary = rig._bones
	if not bones.has_all(["Chest","Head","Hips","LeftUpperLeg","RightUpperLeg"]):
		return
	var chest := sk.get_bone_global_pose(bones.Chest).origin
	var pelvis := sk.get_bone_global_pose(bones.Hips).origin
	var head := sk.get_bone_global_pose(bones.Head).origin
	var span := sk.get_bone_global_rest(bones.LeftUpperArm).origin.distance_to(sk.get_bone_global_rest(bones.RightUpperArm).origin)
	var head_size := minf(span*.83,head.distance_to(chest)*.8)
	var up: Vector3 = rig.axis_up
	var face: Vector3 = rig.axis_front
	var skull := head+up*head_size*.48+face*head_size*.12
	for side in ["Left","Right"]:
		var leg := sk.get_bone_global_pose(bones[side+"UpperLeg"]).origin
		var knee := sk.get_bone_global_pose(bones[side+"LowerLeg"]).origin
		var upper: int = bones[side+"UpperArm"]
		var lower: int = bones[side+"LowerArm"]
		var hand: int = bones[side+"Hand"]
		var shoulder := sk.get_bone_global_pose(upper).origin
		var elbow := sk.get_bone_global_pose(lower).origin
		var wrist := sk.get_bone_global_pose(hand)
		var outward: Vector3 = rig.axis_left*(1. if side=="Left" else -1.)
		var offset := _separate(elbow,wrist.origin,skull,skull,head_size*.87,outward)
		offset += _separate(elbow,wrist.origin,pelvis,chest,span*.54,outward)
		offset += _separate(elbow,wrist.origin,leg,knee,span*.39,outward)
		var axis := shoulder.direction_to(wrist.origin)
		var lever := (elbow-shoulder).slide(axis)
		if lever.length_squared()<.0001 or axis.is_zero_approx():
			_bias[side] = 0.
			continue
		var angle := 0.
		if offset.length_squared()>.000001:
			var swing := lever+offset.slide(axis)
			if not swing.is_zero_approx():
				angle = clampf(lever.signed_angle_to(swing,axis),-.54,.54)
		_bias[side] = lerpf(_bias[side],angle,1.-exp(-dt*27.))
		if absf(_bias[side])<.002:
			continue
		rig._rotate_global(sk,upper,Quaternion(axis,_bias[side]))
		sk.set_bone_global_pose(hand,wrist)
		corrections += 1


func _separate(a: Vector3, b: Vector3, c: Vector3, d: Vector3, radius: float, out: Vector3) -> Vector3:
	var pair := Geometry3D.get_closest_points_between_segments(a,a.lerp(b,.78),c,d)
	var away := pair[0]-pair[1]
	if away.length_squared()>=radius*radius:
		return Vector3.ZERO
	return (away.normalized()+out*.55).normalized()*(radius-away.length())


func kneel(sk: Skeleton3D,rig,weight: float) -> void:
	# Nivelar la pelvis para apoyar las dos rodillas aunque el clip de
	# reposo cargue el peso sobre una sola pierna.
	var bones: Dictionary = rig._bones
	var front: Vector3 = rig.axis_front
	var left: Vector3 = rig.axis_left
	var up: Vector3 = rig.axis_up
	var a := sk.get_bone_global_pose(bones.LeftLowerLeg).origin
	var b := sk.get_bone_global_pose(bones.RightLowerLeg).origin
	var tilt := (a-b).slide(front).signed_angle_to(left,front)*weight
	rig._rotate_global(sk,bones.Hips,Quaternion(front,tilt))
	var hip := sk.get_bone_global_pose(bones.Hips)
	var scale_m := sk.global_basis.y.length()
	var knee := sk.get_bone_global_pose(bones.LeftLowerLeg).origin
	hip.origin += up*(.042/scale_m-knee.dot(up))*smoothstep(.63,1.,weight)
	sk.set_bone_global_pose(bones.Hips,hip)
	for side in ["Left","Right"]:
		# Empeine hacia el suelo, puntera detrás del tobillo.
		var id: int = bones[side+"Foot"]
		var foot := sk.get_bone_global_pose(id)
		var flat := Basis(left,2.621)*sk.get_bone_global_rest(id).basis.orthonormalized()
		foot.basis = foot.basis.orthonormalized().slerp(flat,weight)
		sk.set_bone_global_pose(id,foot)


func feet(sk: Skeleton3D, rig, plane: Dictionary, stair: Dictionary) -> void:
	if plane.is_empty() and stair.is_empty():
		_support.clear()
		return
	var bones: Dictionary = rig._bones
	var model := sk.global_transform
	var height := model.basis.y.length()
	var level: float = plane.get("height",0.)
	if absf(level-_last_floor)>.15:
		_support.clear()
	_last_floor = level
	var hip := sk.get_bone_global_pose(bones.Hips)
	if not stair.is_empty():
		# Repartir el peso entre los dos pies antes de soltar el peldaño de atrás.
		# Las zancadas de los clips tienen distintas longitudes en cada gemelo.
		var center: Vector3 = (stair.Left+stair.Right)*.5
		var center_shift := (center-model.origin)*Vector3(1,0,1)
		var shift := center_shift.limit_length(.13)*.74
		shift += Vector3(stair.get("balance",Vector3.ZERO))
		var step: float = stair.get("step",0.)
		var down: float = stair.get("compression",.066+.017*absf(sin(step*PI)))
		for side in ["Left","Right"]:
			var upper := model*sk.get_bone_global_pose(bones[side+"UpperLeg"]).origin
			var knee := model*sk.get_bone_global_pose(bones[side+"LowerLeg"]).origin
			var ankle := model*sk.get_bone_global_pose(bones[side+"Foot"]).origin
			var sole := absf(sk.get_bone_global_rest(bones[side+"Foot"]).origin.dot(rig.axis_up))*height
			var reach := upper.distance_to(knee)+knee.distance_to(ankle)-.006
			var vector: Vector3 = upper+shift-stair[side]-Vector3.UP*sole
			var drop := vector.y-sqrt(maxf(0.,reach*reach-vector.x*vector.x-vector.z*vector.z))
			down = maxf(down,drop)
		hip.origin += model.basis.inverse()*(shift-Vector3.UP*minf(.212,down))*stair.weight
		sk.set_bone_global_pose(bones.Hips,hip)
	for side in ["Left","Right"]:
		var id: int = bones[side+"Foot"]
		var ankle := sk.get_bone_global_pose(id)
		var rest := sk.get_bone_global_rest(id)
		var sole := absf(rest.origin.dot(rig.axis_up))*height
		var at := model*ankle.origin
		var target := at
		var weight := 1.
		var normal := Vector3.UP
		if not stair.is_empty():
			_support.erase(side)
			target = stair[side]+Vector3.UP*sole
			weight = stair.weight
		else:
			normal = plane.normal
			var p: Vector3 = plane.at
			target.y = level+sole-Vector3(at.x-p.x,0,at.z-p.z).dot(normal)/maxf(.5,normal.y)
			# Ceder el apoyo cuando empieza a despegar la suela del clip.
			var clearance := at.y-target.y
			weight = 1.-smoothstep(.009,.047,clearance)
			if weight<.05:
				_support.erase(side)
				continue
			if not _support.has(side) or target.distance_to(_support[side])>.086:
				_support[side] = target
			target = target.lerp(_support[side],weight*.72)
		var outside: Vector3 = rig.axis_left*(1. if side=="Left" else -1.)
		var base: Vector3 = rig.axis_front+outside*.11
		if stair.get("high_step","")==side:
			# Si el tobillo supera la cadera, el polo frontal solo invierte
			# la rodilla. Mantenerla levantada y abierta durante el paso.
			base += (rig.axis_up*1.45+outside*.47)*float(stair.knee_lift)
		rig._solve_limb(sk,side+"UpperLeg",side+"LowerLeg",side+"Foot",sk.to_local(target),base,weight)
		var foot := sk.get_bone_global_pose(id)
		var local_normal := (model.basis.inverse()*normal).normalized()
		var flat := Basis(Quaternion(rig.axis_up,local_normal))*rest.basis.orthonormalized()
		foot.basis = ankle.basis.orthonormalized().slerp(flat,weight*(.95 if not stair.is_empty() else .64))
		sk.set_bone_global_pose(id,foot)
