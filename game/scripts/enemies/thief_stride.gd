extends RefCounted
## Ciclo único de apoyo y balanceo. Los clips de marcha y trote tienen zancadas
## muy distintas. Comparten fase y pies aunque se mezclen los torsos.

var phase := .03
var cadence := 0.
var weight := 0.
var settled := 0.
var brace := 0.
var backpedal := 0.
var speed := 0.
var model_scale := 1.
var legs: Array[Dictionary] = []
var hips: int
var hip_rest := Vector3.ZERO
var shoulder_clearance := .35
var elbow_bend := .25
var arm_arc := .37
var fingers: Array[Dictionary] = []
var wrist: int
var forearm: int
var knuckle: int
var index: int
var little: int


func _init(sk: Skeleton3D, model_key: String) -> void:
	model_scale = sk.global_basis.y.length()
	hips = sk.find_bone("Hips")
	hip_rest = sk.get_bone_global_rest(hips).origin
	# Dar espacio a los bolsillos, al tapado y a las mangas según cada silueta.
	match model_key:
		"ladron_acrobata":
			shoulder_clearance = .51
			elbow_bend = .36
			arm_arc = .45
		"ladron_cerebro":
			shoulder_clearance = .47
			elbow_bend = .31
			arm_arc = .29
		"ladron_jefe","ladron_fuerte_1":
			shoulder_clearance = .72
			elbow_bend = .19
			arm_arc = .31
		"ladron_salame_1":
			shoulder_clearance = .61
	wrist = sk.find_bone("LeftHand")
	forearm = sk.find_bone("LeftLowerArm")
	knuckle = sk.find_bone("LeftMiddleProximal")
	index = sk.find_bone("LeftIndexProximal")
	little = sk.find_bone("LeftLittleProximal")
	var flex := {"Thumb":.11,"Index":.12,"Middle":.18,"Ring":.22,"Little":.26}
	for digit in flex:
		for joint in ["Metacarpal","Proximal","Intermediate","Distal"]:
			var bone := sk.find_bone("Left"+digit+joint)
			if bone >= 0:
				fingers.append({"id":bone,"flex":flex[digit],"rest":sk.get_bone_rest(bone).basis.get_rotation_quaternion()})
	for side in ["Left","Right"]:
		var thigh := sk.find_bone(side+"UpperLeg")
		var knee := sk.find_bone(side+"LowerLeg")
		var ankle := sk.find_bone(side+"Foot")
		if mini(thigh,mini(knee,ankle)) < 0:
			legs.clear()
			return
		var joint := sk.get_bone_global_rest(thigh).origin
		var shin := sk.get_bone_global_rest(knee).origin
		var foot := sk.get_bone_global_rest(ankle)
		legs.append({
			"side":side, "sign":1. if side=="Left" else -1.,
			"upper":thigh,"lower":knee,"ankle":ankle,"foot":foot,
			"a":joint.distance_to(shin),"b":shin.distance_to(foot.origin),
		})


func advance(delta: float, meters_per_second: float, upright: float) -> void:
	if legs.is_empty():
		return
	# Los actores de piernas largas dan menos pasos para recorrer la misma distancia.
	var target := meters_per_second/model_scale
	speed = move_toward(speed,target,delta*9.)
	cadence = clampf(1.62+speed*.95,1.62,4.45)
	phase = fposmod(phase + .5*delta*cadence*smoothstep(.0,.22,speed),1.)
	weight = move_toward(weight,upright*smoothstep(.04,.39,speed),delta*8.)
	var idle := upright>.98 and speed<.04
	settled = move_toward(settled,1. if idle else 0.,delta*(3.5 if idle else 10.))


func pose_torch(sk: Skeleton3D, overlay: SkeletonModifier3D, held: float, time: float) -> void:
	# El codo acompaña la zancada. La muñeca amortigua la subida de la linterna
	# para que la luz siga apuntando al frente aunque se apure la marcha.
	var run := smoothstep(1.19,2.23,speed)
	var stride := weight*cos(TAU*phase)
	var breath := .022*sin(time*2.7)
	var upper := .35+.09*run+breath+stride*(.11+.17*run)
	var lower := .09+.085*run-breath-stride*.075
	overlay._aim(sk,"RightUpperArm",Vector3(-shoulder_clearance*.86,-cos(upper),sin(upper)),held)
	overlay._aim(sk,"RightLowerArm",Vector3(.105,lower,1.),held)


func pose_arms(sk: Skeleton3D, overlay: SkeletonModifier3D, guard: float) -> void:
	# El brazo va en oposición a su pierna. El antebrazo llega un poco después
	# y el codo sólo se cierra a medida que el cuerpo pasa al trote.
	var run := smoothstep(1.19,2.23,speed)
	var swing := weight*smoothstep(.05,.89,speed)*lerpf(arm_arc,.69,run)
	var cycle := TAU*phase
	var upper := -.12-.19*run-swing*cos(cycle)
	var lower := elbow_bend-.12+.65*run-swing*cos(cycle-.24)
	var open := shoulder_clearance+.05*weight*absf(sin(cycle))
	overlay._aim(sk,"LeftUpperArm",Vector3(open,-cos(upper),sin(upper)),guard)
	overlay._aim(sk,"LeftLowerArm",Vector3(.18-.22*run,-cos(lower),sin(lower)),guard)
	# Sin batería la linterna sigue en la mano, a 55° hacia abajo. Dejar el
	# antebrazo cerca de ese eje, sin atravesar la cartuchera al volver atrás.
	if overlay.flashlight < .995:
		var down := .61+swing*.45*cos(cycle-.24)
		var back := -.11+swing*.65*cos(cycle)
		overlay._aim(sk,"RightUpperArm",Vector3(-open,-cos(back),sin(back)),guard)
		overlay._aim(sk,"RightLowerArm",Vector3(-.18,-cos(down),sin(down)),guard)
		var bones: Dictionary = overlay._bones
		if bones.has("RightHand") and bones.has("RightMiddleProximal"):
			var grip := sk.get_bone_global_pose(bones.RightHand).origin
			var curl := grip.direction_to(sk.get_bone_global_pose(bones.RightMiddleProximal).origin)
			var tilt := deg_to_rad(55.)
			var turn := Quaternion(curl,Vector3(0.,-sin(tilt),cos(tilt)))
			overlay._rotate_global(sk,bones.RightHand,Quaternion.IDENTITY.slerp(turn,guard))
	var free := guard*(1.-maxf(overlay.lid_reach,overlay.shrug))
	if free < .01 or mini(mini(wrist,forearm),mini(knuckle,mini(index,little))) < 0:
		return
	# El clip original mantiene un puño cerrado incluso de pie. Dejar caer los
	# dedos, conservar un leve arco y dar espacio al pulgar delante de la pierna.
	for finger in fingers:
		var pose := sk.get_bone_pose_rotation(finger.id)
		var loose: Quaternion = finger.rest.slerp(pose,finger.flex+.26*run)
		sk.set_bone_pose_rotation(finger.id,pose.slerp(loose,free))
	var palm := sk.get_bone_global_pose(wrist).origin
	var hand := palm.direction_to(sk.get_bone_global_pose(knuckle).origin)
	var arm := sk.get_bone_global_pose(forearm).origin.direction_to(palm)
	var target := (arm-Vector3.RIGHT*.09).normalized()
	var align := Quaternion(hand,target)
	var across := sk.get_bone_global_pose(little).origin.direction_to(sk.get_bone_global_pose(index).origin)
	var edge := (align*across).slide(target).normalized()
	var toward := target.cross(Vector3.RIGHT).normalized()
	if edge.length_squared()>.5 and toward.length_squared()>.5:
		var twist := edge.signed_angle_to(toward,target)
		align = Quaternion(target,twist*.87)*align
	overlay._rotate_global(sk,wrist,Quaternion.IDENTITY.slerp(align,free))


func pose(sk: Skeleton3D, overlay: SkeletonModifier3D) -> void:
	var plant: float = maxf(settled*overlay.guarding,brace)*(1.-weight)
	if plant > .002:
		# Los clips de reposo y agachado provienen de otra talla. Conservar
		# la separación y el giro al parar o hacer fuerza sobre una hoja.
		for leg in legs:
			var ankle := sk.get_bone_global_pose(leg.ankle)
			var hip := sk.get_bone_global_pose(leg.upper).origin
			var knee := sk.get_bone_global_pose(leg.lower).origin
			var pole := (knee-hip).slide(hip.direction_to(ankle.origin))
			var h: float = leg.foot.origin.y
			var contact := 1.-smoothstep(.014,.035,maxf(0.,ankle.origin.y-h))
			if contact < .002 or pole.is_zero_approx():
				continue
			leg.target = Vector3(ankle.origin.x,h,ankle.origin.z)
			var relative: Basis = ankle.basis*leg.foot.basis.inverse()
			var flat: Basis = Basis(Vector3.UP,atan2(relative.z.x,relative.z.z))*leg.foot.basis
			leg.basis = ankle.basis.slerp(flat,brace)
			_place(sk,leg,overlay,plant*contact,pole)
	if weight < .002:
		return
	var run := smoothstep(1.15,2.12,speed)
	var hip := sk.get_bone_global_pose(hips)
	var cycle := TAU*phase
	var base := hip_rest
	base.x += cos(cycle)*.012
	base.y -= .031+.021*run+cos(cycle*2.)*(.015-.035*run)
	# La cadera baja si la distancia al talón exigiría estirar la rodilla más de la cuenta.
	for leg in legs:
		_step(leg,run)
		var joint := sk.get_bone_global_pose(leg.upper).origin - hip.origin
		var offset: Vector3 = leg.target - base - joint
		var reach: float = (leg.a+leg.b)*.996
		var available := sqrt(maxf(0.,reach*reach - offset.x*offset.x - offset.z*offset.z))
		base.y = minf(base.y,leg.target.y-joint.y+available)
	hip.origin = hip.origin.lerp(base,weight)
	sk.set_bone_global_pose(hips,hip)
	for leg in legs:
		_place(sk,leg,overlay,weight,Vector3(.13*leg.sign,0.,1.))


func _step(leg: Dictionary, run: float) -> void:
	var p := fposmod(phase + (.5 if leg.sign < 0 else 0.),1.)
	var distance := 2.*speed/cadence
	var span: float = minf(.525*distance,(leg.a+leg.b)*.91)
	var stance := span/maxf(distance,.001)
	var forward := .5*span - p*distance
	var lift := 0.
	var pitch := 0.
	if p > stance:
		# La pendiente de la curva coincide con la velocidad del piso al despegar y apoyar.
		var f := (p-stance)/(1.-stance)
		var arc := sin(PI*f)
		forward += smoothstep(0.,1.,f)*distance
		lift = arc*lerpf(.064,.158,run)*(1.22-.57*f)
		pitch = arc*(.32+.63*run)*(1.25-f)
	var ankle: Transform3D = leg.foot
	# Al retroceder, el pie plantado viaja hacia delante respecto de la cadera.
	forward *= 1.-2.*backpedal
	pitch *= 1.-1.32*backpedal
	leg.target = Vector3(ankle.origin.x*.87,ankle.origin.y+lift,hip_rest.z+forward)
	leg.basis = Basis(Vector3.RIGHT,pitch)*ankle.basis


func _place(sk: Skeleton3D, leg: Dictionary, overlay: SkeletonModifier3D, influence: float, pole: Vector3) -> void:
	var hip := sk.get_bone_global_pose(leg.upper).origin
	var dest: Vector3 = leg.target
	var dir := hip.direction_to(dest)
	var dist := clampf(hip.distance_to(dest),absf(leg.a-leg.b)+.001,leg.a+leg.b-.0001)
	var toward: float = (leg.a*leg.a-leg.b*leg.b+dist*dist)/(2.*dist)
	var bend := pole.slide(dir).normalized()*sqrt(maxf(0.,leg.a*leg.a-toward*toward))
	overlay._aim(sk,leg.side+"UpperLeg",dir*toward+bend,influence)
	var knee := sk.get_bone_global_pose(leg.lower).origin
	overlay._aim(sk,leg.side+"LowerLeg",dest-knee,influence)
	var foot := sk.get_bone_global_pose(leg.ankle)
	foot.basis = foot.basis.slerp(leg.basis,influence)
	sk.set_bone_global_pose(leg.ankle,foot)
