extends "res://scripts/characters/farewell_pose.gd"
const Solid := preload("res://scripts/characters/grip_solid.gd")
## Una puerta y un pasajero. El reloj de la viñeta controla la bisagra, el apoyo y la pose.
const DEPART := 5.55
const EXIT := 6.23
const WALK := 3.86
const END := 15.65
const LEAD := .42
const Foley := preload("res://scripts/ui/vehicle_foley.gd")

var van := false
var driver := false
var wheel := Transform3D.IDENTITY
var facing := .0
var sign_x := 1.
var door: Node3D
var outside: Node3D
var inside: Node3D
var body: Node3D
var chassis: Node3D
var player: AnimationPlayer
var seat: Vector3
var local_time := 0.
var open := 0.
var standing := 0.
var reach := 0.
var pull := 0.
var walking := false
var cycle_length := 1.
var distance := 0.
var travel := 0.
var sounds := Foley.new()


func bind_vehicle(model: Node3D, clip: AnimationPlayer, hinge: Node3D) -> void:
	body = model
	model.add_child(sounds)
	chassis = model.get_parent_node_3d()
	player = clip
	door = hinge
	outside = door.find_child("Tirador*",false,false)
	inside = door.find_child("Agarre*",false,false)
	seat = body.position
	sign_x = signf(seat.x)
	# Distancia recorrida por ciclo del clip Walk, según la longitud de pierna del rig.
	cycle_length = {"mama":1.18,"papa":1.07,"ladron_novato_1":1.02,"ladron_novato_2":1.16}[actor]


func _phase(a: float, b: float) -> float:
	return smoothstep(a,b,local_time)


func _swing(start: float, stop: float, close: float, latch: float) -> void:
	# Desaceleración al llegar al tope y leve recuperación de la junta al cerrar.
	var previous := open
	var kick := _phase(stop-.16,stop)*(1.-_phase(stop,stop+.18))
	open = (_phase(start,stop)+.028*kick)*(1.-pow(_phase(close,latch),1.56))
	open += .017*_phase(latch,latch+.038)*(1.-_phase(latch+.038,latch+.126))
	door.rotation.y = sign_x*deg_to_rad(-73. if van else 64.)*open
	if previous<=.001 and open>.001 and local_time<stop:
		sounds.trigger(Foley.Sound.RELEASE,van,driver)
	elif previous>.034 and open<=.034 and local_time>close:
		sounds.trigger(Foley.Sound.SHUT,van,driver)


func _clip(moving: bool, dt: float) -> void:
	if moving!=walking:
		player.play("cast/Walk" if moving else "cast/Idle",.15)
		walking = moving
	if walking:
		player.advance(maxf(0.,distance-travel)*player.current_animation_length/cycle_length)
		if distance>travel:
			sounds.step(distance/cycle_length,van,driver)
	else:
		player.advance(dt)
	travel = distance


func present(t: float, dt: float) -> void:
	time = t if van else maxf(0.,t-DEPART)
	local_time = (t-EXIT if van else t)-(LEAD if driver else 0.)
	wheel = chassis.global_transform.translated_local(Vector3(.418,1.455,1.185) if van else Vector3(-.389,1.016,-.511))
	if van:
		_leave()
	else:
		_board(t)
	_clip(local_time>=WALK and local_time<WALK+4.81 if van else local_time<1.34,dt)


func _board(t: float) -> void:
	_swing(1.41,2.19,3.91,4.78)
	reach = _phase(1.06,1.43)*(1.-_phase(1.76,1.99))
	pull = _phase(3.46,3.88)*(1.-_phase(4.76,5.02))
	standing = 1.-_phase(2.42,4.01)
	# Retroceder al tirar de la puerta deja libre el arco del canto trasero.
	distance = 1.54*(1.-pow(1.-clampf(local_time/1.46,0.,1.),1.22))
	var avoid := _phase(1.42,1.88)*(1.-_phase(1.98,2.55))
	var x := 1.37+.38*avoid-.088*_phase(2.09,2.48)-.075*reach
	var z := 1.86-distance-.323*_phase(1.9,2.52)-.085*reach
	var yaw := PI-.86*_phase(.8,1.47)+1.92*_phase(1.49,2.54)
	_transfer(x,z,yaw)
	# Inclinarse desde el borde de la butaca para tirar del apoyabrazos.
	var lean := _phase(3.46,3.85)*open
	body.position += Vector3(sign_x*.329,-.026,-.115)*lean
	var wave := smoothstep(DEPART-.6,DEPART+.08,t)
	var turn := smoothstep(1.49-(.22 if driver else 0.),2.69-(.36 if driver else 0.),time)
	facing = -sign_x*wave*(1.-turn)
	body.rotation.y -= facing*.61
	body.position.x -= sign_x*.123*absf(facing)


func _leave() -> void:
	_swing(.22,1.06,2.83,3.56)
	pull = _phase(-.14,.22)*(1.-_phase(.44,.65))
	reach = _phase(2.42,2.81)*(1.-_phase(3.34,3.56))
	standing = _phase(.87,2.49)
	var avoid := _phase(2.29,2.97)*(1.-_phase(3.04,3.73))
	var x := 1.365+.61*avoid+.105*_phase(3.12,3.7)
	var z := .795-.298*_phase(3.03,3.37)
	var yaw := 1.33-1.36*_phase(2.38,2.97)-.93*_phase(3.03,3.52)+.96*_phase(3.51,3.94)
	_transfer(x,z,yaw)
	body.position.x += sign_x*.117*pull
	body.position.z += .154*reach*open if driver else 0.
	if local_time>=WALK:
		# Una zancada más lenta al llegar al porche. Rodear el capó antes de converger.
		var u := clampf((local_time-WALK)/5.05,0.,1.)
		var ratio := u-.04
		if u<.08:
			ratio = u*u/.16
		elif u>.84:
			ratio = .88-(1.-u)*(1.-u)/.32
		ratio /= .88
		distance = (5.94 if driver else 6.57)*ratio
		var converge := smoothstep(1.83,4.58,distance)
		body.position = Vector3(sign_x*(1.47-.84*converge),0.,.497+distance)
		body.rotation.y = -sign_x*.413*smoothstep(1.82,2.77,distance)*(1.-smoothstep(3.65,4.61,distance))


func _transfer(x: float, z: float, yaw: float) -> void:
	# La pelvis se acerca al borde del asiento antes de que el peso pase al pie exterior.
	var u := standing
	var origin := Vector3(sign_x*x,0.,z)
	body.position = seat.lerp(origin,u)
	body.position.y = seat.y*(1.-smoothstep(.39,.95,u))-.087*sin(PI*u)
	body.rotation.y = sign_x*(yaw if van else -yaw)
	var rest_yaw := .0 if van else -sign_x*PI
	body.rotation.y = lerpf(rest_yaw,body.rotation.y,smoothstep(.04,.83,u))


func _process_modification_with_delta(_dt: float) -> void:
	var sk := get_skeleton()
	contacts.clear()
	for hand in hands.values():
		hand.pose(sk,"relax",1.)
	if standing<=0.:
		_ride(sk)
	else:
		_step(sk)
	if reach>0. or pull>0.:
		_grasp(sk)
	for hand in hands.values():
		hand.guide(sk,self,_dt,reach>0. or pull>0. or (driver and standing<=0.))
		if contacts.has(hand.side):
			hand.physics.resolve(sk,hand,self,contacts[hand.side])
		else:
			hand.physics.clear()


func _grasp(sk: Skeleton3D) -> void:
	var external := reach>0.
	var handle := outside if external else inside
	var side := sign_x*(1. if van else -1.)
	if external and van:
		side *= -1.
	var arm := "Left" if side>0. else "Right"
	var amount := maxf(reach,pull)
	var target := sk.to_local(handle.global_position)
	if external and van:
		# El novato empuja el canto de la puerta con la palma al pasar.
		# Borde trasero de la chapa en vestir_furgon.py (z = .507).
		target = sk.to_local(handle.global_position+door.global_basis*Vector3(-sign_x*.138,-.104,-.152))
	var shoulder := sk.get_bone_global_pose(_bones[arm+"UpperArm"]).origin
	var toward := shoulder.direction_to(target)
	var lean := (target-shoulder).dot(axis_left)
	var bend := clampf(lean*1.4,-.32,.32)*amount
	if not external and not van:
		var tilt := open*amount
		_rotate_global(sk,_bones.Spine,Quaternion(axis_front,-side*.41*tilt)*Quaternion(axis_left,.34*tilt))
		bend += side*.18*tilt
	_rotate_global(sk,_bones.Chest,Quaternion(axis_front,-bend))
	if van and external:
		# Apoyar la palma plana en la chapa. Los dedos acompañan el giro
		# hacia arriba, con el pulgar libre y la muñeca debajo del apoyo.
		var center := sk.to_global(target)
		var face := -door.global_basis.z.normalized()
		var panel := Transform3D(door.global_basis,center+door.global_basis.z*.19)
		var normal := (sk.global_basis.inverse()*face).normalized()
		var up := axis_up.slide(normal).normalized()
		var hand := hands[arm]
		var at := target+(normal*.32-up)*hand.length
		_grip(sk,arm,at,axis_left*side*.53-axis_up,amount)
		var flat := Basis(up.cross(normal)*side,up,normal*side)
		var turn := (flat*hand.frame(sk).transposed()).orthonormalized().get_rotation_quaternion()
		_rotate_global(sk,hand.wrist,Quaternion.IDENTITY.slerp(turn,amount))
		hand.pose(sk,"push",amount)
		contacts[arm] = {"weight":amount,"solid":Solid.box(panel,Vector3(.184,.42,.38)),"normal":-face}
		return
	_grip(sk,arm,target-toward*.055,axis_left*side*.53-axis_up,amount)
	var wrist := int(_bones[arm+"Hand"])
	var finger := sk.find_bone(arm+"MiddleProximal")
	if finger<0:
		return
	var palm := sk.get_bone_global_pose(wrist).origin
	var aim := palm.direction_to(sk.get_bone_global_pose(finger).origin)
	var grip := (toward-axis_up*.19).normalized()
	_rotate_global(sk,wrist,Quaternion.IDENTITY.slerp(Quaternion(aim,grip),amount))
	# Alinear la línea de nudillos con la manija y cerrar las falanges al hacer contacto.
	var hinge_axis := sk.global_basis.inverse()*door.global_basis.z
	var bar := hinge_axis.slide(grip).normalized()
	var current := hands[arm].frame(sk).x.slide(grip).normalized()
	if not bar.is_zero_approx() and not current.is_zero_approx():
		if bar.dot(current)<0.:
			bar = -bar
		_rotate_global(sk,wrist,Quaternion.IDENTITY.slerp(Quaternion(current,bar),amount*.82))
	hands[arm].pose(sk,"handle",amount)
	var center := sk.to_global(target)
	var half := door.global_basis.z*(.049 if external else .085)
	var radius := (.023 if external else .022)*door.global_basis.x.length()
	contacts[arm] = {"weight":amount,"solid":Solid.capsule(center-half,center+half,radius)}


func _step(sk: Skeleton3D) -> void:
	var u := standing
	var duck := sin(PI*u)
	var settle := 1.-smoothstep(.71,1.,u)
	var sneak := smoothstep(WALK-.08,WALK+.34,local_time) if van else .0
	_rotate_global(sk,_bones.Spine,Quaternion(axis_left,.42*duck+.12*sneak))
	_rotate_global(sk,_bones.Chest,Quaternion(axis_left,.32*duck+.18*reach))
	var look := -sign_x*.38*reach
	if van and sneak>0.:
		look += sign_x*sneak*(.32*sin(distance*1.85)-.27)*(1.-smoothstep(4.,5.,distance))
		look -= sign_x*.46*smoothstep(5.1,6.4,distance)
	_rotate_global(sk,_bones.Head,Quaternion(axis_left,.12*duck-.18*sneak)*Quaternion(axis_up,look))
	for limb in ["Left","Right"]:
		var side := 1. if limb=="Left" else -1.
		if settle>0.:
			_aim(sk,limb+"UpperArm",axis_front*(.34+.33*duck)-axis_up,settle)
			_aim(sk,limb+"LowerArm",axis_front-axis_left*side*.46-axis_up*.28,settle)
			_foot(sk,limb,side,settle)
		if settle<1.:
			_sidestep(sk,limb,side,1.-settle)


func _sidestep(sk: Skeleton3D, limb: String, side: float, weight: float) -> void:
	# Anclar un pie en la calle mientras el otro se aparta del barrido de la puerta.
	# La calle es plana en el espacio del chasis de esta toma.
	var lead := side*sign_x
	var delay := .16 if lead>0. else 0.
	var out: float
	var back: float
	var ankle: Vector3
	if van:
		weight *= _phase(2.23,2.47)*(1.-_phase(3.65,3.95))
		out = _phase(2.33+delay,2.88+delay)
		back = _phase(3.04+delay,3.57+delay)
		ankle = Vector3(1.37,.105,.795-lead*.137)
		ankle = ankle.lerp(Vector3(1.86+lead*.122,.105,.787),out)
		ankle = ankle.lerp(Vector3(1.47+lead*.11,.105,.55),back)
	else:
		weight *= _phase(1.17,1.46)*(1.-_phase(2.52,2.92))
		out = _phase(1.37+delay,1.77+delay)
		back = _phase(1.93+delay,2.38+delay)
		ankle = Vector3(1.33-lead*.12,.086,.27+lead*.074)
		ankle = ankle.lerp(Vector3(1.7-lead*.12,.086,.26),out)
		ankle = ankle.lerp(Vector3(1.29,.086,lead*.137),back)
	if weight>0.:
		ankle.x *= sign_x
		ankle.y += .075*sin(PI*out)+.08*sin(PI*back)
		_place_foot(sk,limb,ankle,axis_front+axis_left*side*.12,weight)


func _foot(sk: Skeleton3D, limb: String, side: float, weight: float) -> void:
	# Primero sale el pie junto a la puerta. Para entrar se recorre el arco a la inversa.
	var dir := 1. if van else -1.
	var leading := side*sign_x*dir>0.
	var phase := smoothstep(.035 if leading else .21,.61 if leading else .94,standing)
	var start := seat+Vector3(dir*side*.118,.384,.412*dir)
	var ground := Vector3(sign_x*(1.37 if van else 1.29),.093,(.795 if van else .0)-dir*sign_x*side*.137)
	var ankle := start.lerp(ground,phase)
	ankle.y += (.142 if van else .17)*sin(PI*phase)
	var normal := axis_front+axis_up*(1.-phase)*.43+axis_left*side*.15
	_place_foot(sk,limb,ankle,normal,weight)


func _place_foot(sk: Skeleton3D, limb: String, ankle: Vector3, normal: Vector3, weight: float) -> void:
	_solve_limb(sk,limb+"UpperLeg",limb+"LowerLeg",limb+"Foot",sk.to_local(chassis.to_global(ankle)),normal,weight)
	var foot := int(_bones[limb+"Foot"])
	var toe := sk.find_bone(limb+"Toes")
	if toe>=0:
		var pointing := sk.get_bone_global_pose(foot).origin.direction_to(sk.get_bone_global_pose(toe).origin)
		var flat := (axis_front-axis_up*.48).normalized()
		_rotate_global(sk,foot,Quaternion.IDENTITY.slerp(Quaternion(pointing,flat),weight))


func _ride(sk: Skeleton3D) -> void:
	var t := time
	var turn := smoothstep(2.45,3.14,t)*(1.-smoothstep(4.26,4.88,t))
	var glance := smoothstep(3.2,3.83,t)*(1.-smoothstep(5.22,5.82,t))
	var nod := .062*sin(4.9*t)
	var yaw := (.62*turn-.11) if not driver else -.52*glance
	if not van:
		yaw = (.13 if driver else -.12)*sin(t*1.88)-facing*1.22
		_rotate_global(sk,sk.find_bone("Spine"),Quaternion(axis_up,-facing*.43))
		_rotate_global(sk,sk.find_bone("Chest"),Quaternion(axis_up,-facing*.59))
	var take_wheel := (1.-absf(facing))*(1.-pull)
	if driver and not van:
		# Cuando papá vuelve a tomar el volante después del saludo, el
		# hombro derecho queda corto. Acercar el tronco sin estirar el brazo.
		var lean := .075*smoothstep(.65,1.,take_wheel)
		_rotate_global(sk,_bones.Spine,Quaternion(axis_left,lean))
		_rotate_global(sk,_bones.Head,Quaternion(axis_left,-lean*.74))
	var pitch := -.104+nod*(1. if not driver else .46)
	_rotate_global(sk,sk.find_bone("Head"),Quaternion(axis_up,yaw)*Quaternion(axis_left,pitch))
	var forward := axis_front.rotated(axis_up,facing*.61)
	for side in ["Left","Right"]:
		var s := 1. if side=="Left" else -1.
		_aim(sk,side+"UpperLeg",forward-axis_up*.12,1.)
		_aim(sk,side+"LowerLeg",-axis_up+forward*.21,1.)
		if van and not driver and side=="Left":
			# El acompañante señala la casa por encima del tablero.
			var point := smoothstep(3.44,4.16,t)*(1.-smoothstep(5.41,6.02,t))
			_aim(sk,"LeftUpperArm",axis_front*(.23+.63*point)-axis_up*(1.-1.04*point),1.)
			_aim(sk,"LeftLowerArm",axis_front+axis_up*(1.13*point-.38)+axis_left*(.19+.21*point),1.)
			hands.Left.pose(sk,"point",point)
			var tip := sk.find_bone("LeftIndexDistal")
			var base := sk.find_bone("LeftIndexProximal")
			if point>0. and tip>=0 and base>=0:
				var current := sk.get_bone_global_pose(base).origin.direction_to(sk.get_bone_global_pose(tip).origin)
				var toward := (axis_front+axis_left*.72+axis_up*.4).normalized()
				_rotate_global(sk,sk.find_bone("LeftHand"),Quaternion.IDENTITY.slerp(Quaternion(current,toward),point))
		else:
			_aim(sk,side+"UpperArm",axis_front*.34-axis_up,1.)
			_aim(sk,side+"LowerArm",axis_front-axis_left*s*.46-axis_up*.28,1.)
		if driver:
			var offset := Vector3(s*.154,.104,.037) if van else Vector3(-s*.163,.112,-.035)
			var tangent := Vector3(-s*.104,.154,.055) if van else Vector3(s*.112,.163,-.051)
			var center := wheel*offset
			var bar := wheel.basis*tangent.normalized()*.056
			var rim := Solid.capsule(center-bar,center+bar,(.026 if van else .022)*wheel.basis.x.length())
			contacts[side] = {"target":center,"weight":take_wheel,"grip":"wheel","axis":bar,"solid":rim}
			hands[side].contact(sk,self,contacts[side])
	if not van and local_time>=DEPART-LEAD-.55:
		var beat := sin(7.15*t+(0. if driver else 1.2))
		_wave(sk,"Right" if driver else "Left",beat,minf(1.,absf(facing)*1.25)*(1.-smoothstep(1.25,1.96,t)),-facing*2.5,.53)
