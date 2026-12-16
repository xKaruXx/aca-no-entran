extends RefCounted
## Los ejes de flexión se miden en el reposo del modelo. Cada falange tiene su
## propio eje local, incluso entre las dos manos de una misma persona.
const DIGITS := ["Thumb","Index","Middle","Ring","Little"]
var physics := preload("res://scripts/characters/finger_physics.gd").new()
# Cierre por dedo desde extensión a puño, y separación lateral.
const SHAPES := {
	"relax":[.26,.21,.27,.32,.37,.055],
	"open":[.11,.03,.045,.058,.084,.17],
	"wave":[.09,.03,.05,.064,.10,.21],
	"push":[.23,.055,.091,.11,.15,.15],
	"carry":[.51,.21,.29,.34,.4,.096],
	"support":[.27,.11,.16,.19,.21,.12],
	"ledge":[.57,.54,.67,.72,.66,.045],
	"handle":[.81,.63,.77,.8,.82,.008],
	"hold":[.61,.48,.56,.61,.65,.025],
	"box":[.49,.24,.32,.38,.44,.09],
	"torch":[.83,.64,.83,.87,.91,.012],
	"tool":[.81,.51,.83,.86,.91,.018],
	"pinch":[.77,.61,.35,.44,.53,.045],
	"precision":[.67,.39,.68,.74,.78,.047],
	"pen":[.83,.66,.62,.78,.84,.012],
	"phone":[.49,.52,.58,.6,.61,.035],
	"pour":[.74,.44,.65,.74,.8,.018],
	"rope":[.86,.69,.85,.92,.94,.007],
	"point":[.68,.035,.87,.92,.94,.014],
	"wheel":[.81,.66,.78,.84,.87,.018],
	"fist":[.96,.92,.97,.99,1.,.005],
}

var wrist: int
var middle: int
var side: String
var sign_x: float
var length: float
var palm: Basis
var joints: Array[int] = []
var _rest: Array[Quaternion] = []
var _fold: Array[Vector3] = []
var _spread: Array[Vector3] = []
var _poses := {}
var _last_basis := Basis.IDENTITY
var _following := false
var _twist := .0


func _init(sk: Skeleton3D, which: String) -> void:
	side = which
	sign_x = 1. if side=="Left" else -1.
	wrist = sk.find_bone(side+"Hand")
	middle = sk.find_bone(side+"MiddleProximal")
	var index := sk.find_bone(side+"IndexProximal")
	var little := sk.find_bone(side+"LittleProximal")
	if mini(mini(wrist,middle),mini(index,little))<0:
		return
	var hand := sk.get_bone_global_rest(wrist)
	var center := sk.get_bone_global_rest(middle).origin
	length = hand.origin.distance_to(center)
	var forward := hand.origin.direction_to(center)
	var edge := sk.get_bone_global_rest(index).origin-sk.get_bone_global_rest(little).origin
	var across := edge.slide(forward).normalized()
	if across.is_zero_approx() or length<.001:
		return
	var normal := across.cross(forward)
	palm = hand.basis.orthonormalized().inverse()*Basis(across,forward,normal)
	var inward := -sign_x*normal
	for digit in DIGITS:
		var thumb: bool = digit=="Thumb"
		var names := ["Metacarpal","Proximal","Distal"] if thumb else ["Proximal","Intermediate","Distal"]
		for k in 3:
			var id := sk.find_bone(side+digit+names[k])
			joints.append(id)
			if id<0:
				_rest.append(Quaternion.IDENTITY)
				_fold.append(Vector3.RIGHT)
				_spread.append(Vector3.UP)
				continue
			var bind := sk.get_bone_global_rest(id)
			var inv := bind.basis.orthonormalized().inverse()
			var bone_dir := forward
			if thumb:
				var base := sk.find_bone(side+"ThumbProximal")
				var tip := sk.find_bone(side+"ThumbDistal")
				if mini(base,tip)>=0:
					bone_dir = sk.get_bone_global_rest(base).origin.direction_to(sk.get_bone_global_rest(tip).origin)
			var bend := bone_dir.cross(inward)
			if thumb and k>0:
				# El pulgar se opone al índice, no se pliega en su mismo plano.
				bend = bone_dir.cross(-across+inward*.32)
			_rest.append(sk.get_bone_rest(id).basis.orthonormalized().get_rotation_quaternion())
			_fold.append((inv*bend).normalized() if bend.length_squared()>.001 else Vector3.RIGHT)
			_spread.append((inv*normal).normalized())


func _shape(key: String) -> Array[Quaternion]:
	if _poses.has(key):
		return _poses[key]
	var settings: Array = SHAPES.get(key,SHAPES.hold)
	var angles: Array[Quaternion] = []
	for i in joints.size():
		var d := floori(i/3.)
		var k := i%3
		var flex: float = settings[d]
		var spread := .0
		var angle: float
		if d==0:
			angle = flex*[.73,.64,.81][k]
			if k==0:
				spread = .42*flex-.19
		else:
			var pinch := d==1 and key in ["pinch","precision","pen","tool"]
			angle = flex*([.81,1.62,1.13][k] if pinch else [1.12,1.42,.93][k])
			if k==0:
				spread = settings[5]*[-.0,-.91,-.22,.42,1.][d]
		angles.append((_rest[i]*Quaternion(_spread[i],spread)*Quaternion(_fold[i],angle)).normalized())
	_poses[key] = angles
	return angles


func pose(sk: Skeleton3D, key: String, amount: float) -> void:
	if amount<=.001 or joints.is_empty():
		return
	var rotations := _shape(key)
	for i in joints.size():
		var id := joints[i]
		if id<0:
			continue
		# Los nudillos arrancan antes que las puntas. En el cierre, meñique
		# y anular empiezan a envolver el mango antes de oponer el pulgar.
		var late := .055*(i%3)+(.1 if i<3 else .018*(4-floori(i/3.)))
		var w := smoothstep(late,1.,amount)
		var q := rotations[i]
		if w<.999:
			q = sk.get_bone_pose_rotation(id).slerp(q,w)
		sk.set_bone_pose_rotation(id,q.normalized())


func frame(sk: Skeleton3D) -> Basis:
	return sk.get_bone_global_pose(wrist).basis.orthonormalized()*palm


# La barra de una manija tiene dos sentidos posibles. Conservar el que sigue
# la mano en el cuadro anterior, también al girar una perilla más de 90°.
func guide(sk: Skeleton3D, solver, delta: float, active_grip: bool) -> void:
	if joints.is_empty():
		return
	var wanted := sk.get_bone_global_pose(wrist).basis.orthonormalized()
	var max_turn := 15.*maxf(delta,0.)
	var settling := false
	if _following and max_turn>0.:
		var angle := _last_basis.get_rotation_quaternion().angle_to(wanted.get_rotation_quaternion())
		if angle>max_turn:
			wanted = _last_basis.slerp(wanted,max_turn/angle).orthonormalized()
			settling = true
	_last_basis = wanted
	_following = active_grip or settling
	if not _following and is_zero_approx(_twist):
		return
	# La pronación ocurre sobre el eje codo-muñeca. Compensar en la
	# muñeca conserva la posición de los nudillos al repartir el giro.
	var forearm := sk.get_bone_parent(wrist)
	var elbow := sk.get_bone_global_pose(forearm).origin
	var tip := sk.get_bone_global_pose(wrist)
	var arm := elbow.direction_to(tip.origin)
	var bind := sk.get_bone_global_pose(forearm).basis*sk.get_bone_rest(wrist).basis
	var from := (bind*palm).x.slide(arm)
	var to := (wanted*palm).x.slide(arm)
	var turn := .0
	if active_grip and from.length_squared()>.04 and to.length_squared()>.04:
		turn = clampf(from.normalized().signed_angle_to(to.normalized(),arm)*.62,-1.21,1.21)
	_twist = move_toward(_twist,turn,max_turn*.72)
	if not arm.is_zero_approx():
		solver._rotate_global(sk,forearm,Quaternion(arm,_twist))
	tip.basis = wanted.scaled_local(tip.basis.get_scale())
	sk.set_bone_global_pose(wrist,tip)


# El objetivo es la superficie donde cierran los dedos, no la muñeca.
func contact(sk: Skeleton3D, solver, data: Dictionary) -> void:
	var amount := clampf(data.get("weight",1.),0.,1.)
	if amount<=.001 or joints.is_empty():
		return
	var key: String = data.get("grip","hold")
	if data.has("target"):
		var inverse := sk.global_basis.orthonormalized().transposed()
		var bar: Vector3 = inverse*Vector3(data.get("axis",Vector3.ZERO))
		var normal: Vector3 = inverse*Vector3(data.get("normal",Vector3.ZERO))
		var at := sk.to_local(data.target)
		if key=="box" and data.has("solid"):
			at -= normal.normalized()*length*.3
		reach(sk,solver,at,bar,normal,key,amount,data.get("rim",false))
	pose(sk,"precision" if data.get("precision",false) else key,amount)
	if amount>.7 and data.has("target") and key in ["pinch","pen"] and mini(joints[2],joints[5])>=0:
		# Centrar la pieza entre las falanges distales reales del pulgar y el
		# índice. La longitud de esos dedos varía mucho entre los dos gemelos.
		var thumb := sk.get_bone_global_pose(joints[2]).origin
		var index := sk.get_bone_global_pose(joints[5]).origin
		var grip := thumb.lerp(index,.5)
		var correction := (sk.to_local(data.target)-grip).limit_length(.64*length)
		var origin := sk.get_bone_global_pose(wrist).origin
		solver._grip(sk,side,origin+correction,solver.axis_left*sign_x*.63-solver.axis_up,smoothstep(.7,1.,amount))


func reach(sk: Skeleton3D, solver, target: Vector3, bar: Vector3, normal: Vector3, key: String, weight: float, rim := false) -> void:
	if joints.is_empty() or weight<=.001 or not target.is_finite():
		return
	var up: Vector3 = solver.axis_up
	var lateral: Vector3 = solver.axis_left*sign_x
	var shoulder := sk.get_bone_global_pose(solver._bones[side+"UpperArm"]).origin
	var forward := shoulder.direction_to(target)
	if forward.is_zero_approx():
		return
	var carrying := key=="carry"
	var flat := carrying or key in ["push","open","support","box"]
	var palm_normal := normal.normalized()
	if palm_normal.is_zero_approx():
		palm_normal = forward if flat else (-lateral-forward*.08).normalized()
	if bar.is_zero_approx():
		bar = up if absf(up.dot(forward))<.86 else -lateral
	bar = bar.normalized()
	# Resolver el signo del eje para mantener el pulgar del lado libre del objeto.
	var thumb := up-lateral*.78
	var reference := (_last_basis*palm).x if _following and weight>.2 else thumb
	var floor_support := key=="support" and palm_normal.dot(up)<-.92 and forward.dot(up)<-.78
	if floor_support:
		reference = -lateral
	if bar.dot(reference)<0.:
		bar = -bar
	var fore := forward
	if carrying:
		fore = solver.axis_front
	elif floor_support:
		fore = (solver.axis_front-up*.16).normalized()
	elif flat:
		fore = (forward+bar.cross(palm_normal)*sign_x*.85).normalized()
	elif key!="pinch" and key!="pen":
		fore = (forward-bar*forward.dot(bar)*.65).normalized()
	if fore.is_zero_approx():
		fore = forward
	var depth := .12 if flat else .27
	if carrying:
		depth = -.12
	var span := 1.16 if key in ["point","pinch","pen"] else .81
	var center := target-fore*length*span-palm_normal*length*depth
	var pole := lateral*.63-up
	if floor_support:
		pole = lateral*.5-solver.axis_front
	solver._grip(sk,side,center,pole,weight)
	var elbow := sk.get_bone_global_pose(solver._bones[side+"LowerArm"]).origin
	var hand := sk.get_bone_global_pose(wrist).origin
	var arm := elbow.direction_to(hand)
	var aim := hand.direction_to(target-palm_normal*length*depth)
	if aim.is_zero_approx() or arm.is_zero_approx():
		return
	# Limitar la dorsiflexión en vez de doblar la mano sobre el antebrazo.
	var bend := arm.angle_to(aim)
	var limit := 1.28 if floor_support else (.99 if flat else .78)
	if bend>limit:
		aim = arm.slerp(aim,limit/bend).normalized()
	var across := bar.slide(aim)
	var hint := reference.slide(aim)
	if across.dot(hint)<0.:
		across = -across
	var strength := smoothstep(.05,.49,across.length())
	across = hint.normalized().lerp(across.normalized(),strength)
	if carrying:
		# Al cruzar la altura del hombro los dedos siguen hacia delante,
		# con la palma contra el costado de la caja.
		across = sign_x*aim.cross(palm_normal)
	elif rim and not palm_normal.is_zero_approx():
		# El pulgar queda arriba y las otras falanges rodean la madera desde abajo.
		across = -sign_x*aim.cross(palm_normal)
	if across.length_squared()<.001:
		return
	across = across.normalized()
	var wanted := Basis(across,aim,across.cross(aim))
	var rot := (wanted*frame(sk).transposed()).orthonormalized().get_rotation_quaternion()
	solver._rotate_global(sk,wrist,Quaternion.IDENTITY.slerp(rot,weight))
