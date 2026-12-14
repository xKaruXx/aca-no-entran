extends HumanoidOverlayModifier
## Gesto de despedida después de los clips. La mano que queda libre sigue el clip.
var actor := ""
var time := 0.


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	var t := time
	var mother := actor=="mama"
	var adult := mother or actor=="papa"
	var look := .0
	var pitch := .0
	var roll := .0
	var weight := .0
	var side := "Left"
	if adult:
		var speaking := smoothstep(3.,3.7,t)*(1.-smoothstep(6.,6.5,t))
		look = .25*speaking if mother else -.24*(1.-speaking)
		pitch = (.082 if mother else .012)+.032*sin(t*2.3+(.3 if mother else 2.1))
		roll = (.06 if mother else -.04)+.037*sin(t*1.8)
		weight = smoothstep(5.95,6.57,t) if mother else smoothstep(6.4,7.01,t)
		weight *= 1.-smoothstep(8.,8.7,t)
		side = "Right" if mother else "Left"
		_rotate_global(sk,sk.find_bone("Chest"),Quaternion(axis_left,.07+.032*sin(t*2.)))
		# El reposo compartido con los actores del juego cierra los puños.
		var relaxed := smoothstep(3.68,4.08,t) if mother else 1.-speaking
		_fingers(sk,"Left",relaxed*.57)
		_fingers(sk,"Right",relaxed*.57)
	else:
		var response := smoothstep(3.1,4.2,t)
		look = lerpf(.18,-.28,response)
		pitch = -.19-.055*cos(4.4*t)
		if actor=="constantino":
			weight = smoothstep(6.75,7.32,t)
			side = "Right"
	_rotate_global(sk,sk.find_bone("Head"),Quaternion(axis_up,look)*Quaternion(axis_left,pitch)*Quaternion(axis_front,roll))
	if weight>.001:
		var wave := sin((t-6.28)*(7.6 if mother else 6.94)+(.0 if adult else 1.8))
		_wave(sk,side,wave,weight)


func _fingers(sk: Skeleton3D, side: String, amount: float) -> void:
	for finger in ["Thumb","Index","Middle","Ring","Little"]:
		for joint in ["Metacarpal","Proximal","Intermediate","Distal"]:
			var i := sk.find_bone(side+finger+joint)
			if i>=0:
				var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
				sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(rest,amount))


func _wave(sk: Skeleton3D, side: String, wave: float, amount: float, yaw := 0., lift := 0.) -> void:
	var outward := (axis_left if side=="Left" else -axis_left).rotated(axis_up,yaw)
	var toward := axis_front.rotated(axis_up,yaw)
	_aim(sk,side+"UpperArm",outward*.74+axis_up*(lift-.43)+toward*.42,amount)
	_aim(sk,side+"LowerArm",axis_up+toward*.26+outward*(.14*wave-.06),amount)
	_fingers(sk,side,.92*amount)
	var wrist := sk.find_bone(side+"Hand")
	var palm := sk.get_bone_global_pose(wrist).origin
	var y := palm.direction_to(sk.get_bone_global_pose(sk.find_bone(side+"MiddleProximal")).origin)
	var index := sk.get_bone_global_pose(sk.find_bone(side+"IndexProximal")).origin
	var little := sk.get_bone_global_pose(sk.find_bone(side+"LittleProximal")).origin
	var x := (index-little).slide(y).normalized()
	var target_y := (axis_up+outward*(.34*wave)+toward*.1).normalized()
	var target_x := (-outward).slide(target_y).normalized()
	var rotation := Basis(target_x,target_y,target_x.cross(target_y))*Basis(x,y,x.cross(y)).inverse()
	_rotate_global(sk,wrist,Quaternion.IDENTITY.slerp(rotation.orthonormalized().get_rotation_quaternion(),amount))
