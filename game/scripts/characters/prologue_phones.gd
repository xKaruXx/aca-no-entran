extends Node3D
## Cuarto plano. El auricular sigue la cabeza y el celular guía las dos manos.
const Phone := preload("res://scripts/characters/prologue_phone_props.gd")
var poses: Array[PhonePose] = []


func setup(maximo: Node3D, constantino: Node3D) -> void:
	maximo.position = Vector3(-.214,0,0)
	constantino.position = Vector3(.203,0,-.018)
	maximo.rotation.y = .22
	constantino.rotation.y = -.14
	for model in [maximo,constantino]:
		var sk := model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		var pose := PhonePose.new()
		pose.mobile = model==constantino
		sk.add_child(pose)
		pose.setup_from_skeleton(sk)
		sk.add_child(pose.phone)
		if pose.mobile:
			pose.phone.mobile()
		else:
			pose.phone.landline()
		poses.append(pose)


func present(t: float, lens: Camera3D) -> void:
	for pose in poses:
		pose.time = t
	var response := smoothstep(1.71,3.04,t)
	var noise := smoothstep(4.88,5.45,t)
	var center := lerpf(-.043,.027,response)*(1.-noise)
	lens.position = Vector3(-.06+response*.115,1.083,1.73-.042*response+.085*noise)
	lens.fov = 25.-1.1*smoothstep(0.,2.3,t)+1.8*noise
	lens.look_at(Vector3(center,.949+.014*noise,.01))


class PhonePose extends HumanoidOverlayModifier:
	const Solid := preload("res://scripts/characters/grip_solid.gd")
	var time := 0.
	var mobile := false
	var phone := Phone.new()


	func _process_modification_with_delta(_dt: float) -> void:
		var sk := get_skeleton()
		var t := time
		var listen := smoothstep(4.88,5.24,t)
		var glance := smoothstep(3.63,4.17,t)
		var pitch: float
		var yaw: float
		var roll: float
		if mobile:
			pitch = .50-.082*smoothstep(2.08,2.71,t)-.32*glance-.22*listen+.024*sin(7.*t)
			yaw = -.15-.61*glance+1.28*listen
			roll = -.047-.053*glance
		else:
			var lower := smoothstep(1.98,2.72,t)
			pitch = .08+.23*lower-.23*glance-.18*listen+.034*sin(9.*t)
			yaw = .04+.41*smoothstep(.92,1.69,t)+.17*lower+.25*listen
			roll = .115*(1.-lower)-.033*glance
		_rotate_global(sk,_bones.Chest,Quaternion(Vector3.UP,.27+.12*yaw)*Quaternion(Vector3.RIGHT,.048+.018*sin(3.*t)))
		var head: int = _bones.Head
		var look := Basis.from_euler(Vector3(pitch,yaw,roll))
		var rest := sk.get_bone_global_rest(head)
		var current := sk.get_bone_global_pose(head)
		_rotate_global(sk,head,(look*rest.basis*current.basis.inverse()).orthonormalized().get_rotation_quaternion())
		if mobile:
			_cell(sk,t,glance,listen)
			var surface := Solid.box(phone.global_transform,Vector3(.078,.143,.013))
			for hand in hands.values():
				hand.physics.resolve(sk,hand,self,{"solid":surface})
		else:
			_receiver(sk,t,sk.get_bone_global_pose(head)*rest.affine_inverse())
			var grip := Solid.capsule(phone.to_global(Vector3.UP*.059),phone.to_global(Vector3.DOWN*.059),.018*phone.global_basis.x.length())
			hands.Right.physics.resolve(sk,hands.Right,self,{"solid":grip})


	func _receiver(sk: Skeleton3D, t: float, face: Transform3D) -> void:
		var lower := smoothstep(1.98,2.72,t)
		var raise := 1.-smoothstep(.0,.42,t)
		var y := Vector3(-.31,.63,-.705).normalized()
		var x := Vector3(.926,.04,-.35).slide(y).normalized()
		var angle := Basis(x,y,x.cross(y))
		var ear := Vector3(-.112,.806,.015)
		var contact := face*Transform3D(angle,ear-x*.027-y*.074)
		var sink := smoothstep(2.67,4.64,t)+.76*smoothstep(4.87,5.49,t)
		var tilt := Vector3(-.40-.096*sink,.21+.035*sin(t*4.),-.13-.21*sink)
		var away := Transform3D(Basis.from_euler(tilt),Vector3(-.086,.633-.036*sink,.16+.006*cos(t*3.3)))
		phone.transform = contact.interpolate_with(away,lower+.45*raise)
		phone.position.x -= .038*sin(PI*lower)
		_hand(sk,"Right",Vector3(-.031,.004,.019),Vector3(.12,.23,1.),Vector3(-.67,-1.,.55))
		phone.hang(t)


	func _cell(sk: Skeleton3D, t: float, glance: float, listen: float) -> void:
		var raise := smoothstep(1.87,2.53,t)
		var tap := pow(maxf(0.,sin(t*10.)),4.)*(1.-raise)
		var lift := .024*raise-.012*glance-.014*listen+.005*cos(t*3.5)
		phone.position = Vector3(.014-.038*glance,.568+lift,.169+.012*glance)
		phone.rotation = Vector3(.47-.13*raise+.21*glance,-.07-.23*glance,-.04+.043*sin(3.*t)+.03*tap)
		phone.glow.light_energy = .058+.015*tap+.014*raise
		for side in ["Right","Left"]:
			var s := -1. if side=="Right" else 1.
			var offset := Vector3(s*.042,-.022-s*.004,.014)
			_hand(sk,side,offset,Vector3(-s*.36,.48,.86),Vector3(s*.51,-1.,-.12))
			if s<0.:
				_rotate_global(sk,sk.find_bone("RightThumbMetacarpal"),Quaternion(phone.basis.x,.3*tap))


	func _hand(sk: Skeleton3D, side: String, offset: Vector3, aim: Vector3, pole: Vector3) -> void:
		# La dirección del metacarpo y el eje meñique-índice fijan la muñeca.
		# La solución del codo mantiene el largo de los dos segmentos del brazo.
		var palm: int = _bones[side+"Hand"]
		var middle := sk.find_bone(side+"MiddleProximal")
		var index := sk.find_bone(side+"IndexProximal")
		var little := sk.find_bone(side+"LittleProximal")
		var target_y := phone.basis*aim.normalized()
		var target_x := phone.basis.y.slide(target_y).normalized()
		var reach := sk.get_bone_global_rest(palm).origin.distance_to(sk.get_bone_global_rest(middle).origin)
		var wrist := phone.transform*offset-target_y*reach
		_grip(sk,side,wrist,pole,1.)
		var y := sk.get_bone_global_pose(palm).origin.direction_to(sk.get_bone_global_pose(middle).origin)
		var x := (sk.get_bone_global_pose(index).origin-sk.get_bone_global_pose(little).origin).slide(y).normalized()
		var turn := Basis(target_x,target_y,target_x.cross(target_y))*Basis(x,y,x.cross(y)).inverse()
		_rotate_global(sk,palm,turn.orthonormalized().get_rotation_quaternion())
		hands[side].pose(sk,"phone" if mobile else "hold",1.)
