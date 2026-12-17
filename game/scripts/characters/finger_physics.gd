extends RefCounted
## Contactos cinemáticos en metros. Una cápsula por falange. Jolt devuelve
## los puntos de las dos superficies incluso al girar la pieza en este cuadro.
const Space := preload("res://scripts/characters/grip_space.gd")
const Solid := preload("res://scripts/characters/grip_solid.gd")
# Inflar sólo la consulta permite medir las separaciones pequeñas con la
# misma precisión que las penetraciones. Se descuenta el margen al resolver.
const PROBE := .012
const SKIN := .0006
var capsules: Array[CapsuleShape3D] = []
const Glove := preload("res://scripts/characters/glove_surface.gd")
var glove: Glove
var gap := INF
var depth := 0.
var touching := 0
var _space: Space
var _tips: Array[Vector3] = []
var _pads := PackedFloat32Array()
var _distance := PackedFloat32Array()
var _hit := PackedVector3Array()
var _normal := PackedVector3Array()
var _segment := PackedInt32Array()
var _points := PackedVector3Array()
var _root := Transform3D.IDENTITY
var _shift := Vector3.ZERO
var _pole := Vector3.ZERO
var _movable := false
var _weight := .0
# Una linterna no cambia de diámetro entre pasos. Conservar su agarre en
# el marco de la muñeca y volver a validarlo en Jolt al mover el brazo.
var _cached_axis := Vector3.ZERO
var _cached_shift := Vector3.ZERO
var _cached_pose: Array[Quaternion] = []


func _build(sk: Skeleton3D, hand) -> void:
	_space = Space.acquire()
	_distance.resize(5)
	_normal.resize(5)
	_hit.resize(5)
	_segment.resize(5)
	_points.resize(20)
	var scale_m := sk.global_basis.get_scale().abs().y
	var width := sk.get_bone_global_rest(hand.joints[3]).origin.distance_to(sk.get_bone_global_rest(hand.joints[12]).origin)
	var radius := clampf(width*.147,.006,.014)
	for i in 15:
		var joint := sk.get_bone_global_rest(hand.joints[i])
		var end: Vector3
		if i%3==2:
			# Los GLB no traen un hueso posterior a la yema.
			var previous := sk.get_bone_global_rest(hand.joints[i-1])
			var v := (joint.origin-previous.origin)*.78
			_tips.append(joint.basis.inverse()*v)
			end = joint.origin+v
		else:
			end = sk.get_bone_global_rest(hand.joints[i+1]).origin
		var pad: float = radius*scale_m*[1.12,1.,1.,.93,.82][i/3]*[1.,.93,.82][i%3]
		var shape := CapsuleShape3D.new()
		shape.radius = pad+PROBE
		shape.height = 2.*shape.radius+joint.origin.distance_to(end)*scale_m
		capsules.append(shape)
		_pads.append(pad)


func clear() -> void:
	_cached_pose.clear()
	gap = INF
	depth = 0.
	touching = 0
	_shift = Vector3.ZERO


func resolve(sk: Skeleton3D, hand, solver, data: Dictionary, movable := false) -> Vector3:
	var solid := data.get("solid") as Solid
	_weight = clampf(data.get("weight",1.),0.,1.)
	if not solid or _weight<.04 or hand.joints.size()!=15 or hand.joints.has(-1):
		clear()
		return Vector3.ZERO
	if not _space:
		_build(sk,hand)
	var obstacles: Array = data.get("obstacles",[])
	_space.prepare(solid,obstacles)
	if not _space.state:
		clear()
		return Vector3.ZERO
	_root = sk.global_transform
	# Las iteraciones mantienen el plano de flexión elegido para el codo.
	_pole = data.get("pole",solver.axis_left*hand.sign_x*.63-solver.axis_up)
	var wrist := sk.get_bone_global_pose(hand.wrist)
	var start := _root*wrist.origin
	_movable = movable
	_shift = Vector3.ZERO
	# Separar el conjunto al primer choque. Después, cada dedo puede
	# detenerse o flexionar más sin obligar a sus vecinos a cerrar igual.
	var toward := -Vector3(data.get("normal",Vector3.ZERO))
	var length_m: float = hand.length*_root.basis.y.length()
	# La pinza se centra entre las yemas, no en el centro de la palma.
	var precision: bool = data.get("precision",false)
	var wrap: bool = data.get("wrap",false)
	var fit := smoothstep(.61,.92,_weight)
	if precision and fit>0.:
		var thumb := _root*(sk.get_bone_global_pose(hand.joints[2])*_tips[0])
		var index := _root*(sk.get_bone_global_pose(hand.joints[5])*_tips[1])
		var pinch := (index+thumb)*.5
		var target := solid.pose.origin
		if solid.kind==Solid.Kind.CAPSULE:
			var u := solid.pose.basis.y
			target += u*clampf(u.dot(pinch-target),-solid.half.y*.72,solid.half.y*.72)
		var shift := (target-pinch).limit_length(length_m*.96)*fit
		_shift = _adjust(sk,hand,solver,wrist,start,shift)
	var frame := (_root.basis*wrist.basis).orthonormalized()
	var cache := wrap and movable
	if cache and _reuse(sk,hand,solid,obstacles,frame):
		return -_shift
	# En objetos con tapa, sujetar el lateral sin atraer los nudillos
	# contra la tapa. Los rollos grandes necesitan la mano más abierta.
	var broad := solid.radius>length_m*.58 or not obstacles.is_empty()
	var clamped: bool = precision or (wrap and (movable or not broad or data.get("rim",false)))
	var first := 0 if precision or movable else 1
	var attempts := 12 if clamped else 6
	for iteration in attempts:
		var worst := _measure(sk,hand,solid,obstacles)
		if iteration==attempts-1:
			break
		var attract: float = data.get("attract",1.)
		if clamped and fit>.05 and iteration<6 and not (iteration==0 and wrap and not movable and gap<-.003):
			var correction := Vector3.ZERO
			var influence := 0.
			for d in 5:
				var dist := SKIN-_distance[d]
				if d!=first and d!=first+1 and dist<=0.:
					continue
				var importance := 1. if d==first or d==first+1 else .56
				correction += _normal[d]*clampf(dist,-.04,.04)*importance
				influence += importance
			var move := correction*(1.36*fit/influence)
			if movable:
				move = move.slide(solid.pose.basis.y)
			if move.length_squared()<.0000001 and depth<.001 and absf(_distance[first])<.001 and absf(_distance[first+1])<.001:
				break
			_bend(sk,hand,1.,first,move)
			_shift = _adjust(sk,hand,solver,wrist,start,(_shift+move).limit_length(length_m*1.2))
			continue
		if iteration==1:
			if _bend(sk,hand,attract):
				continue
		var error := _distance[worst]-SKIN
		if absf(error)<.0005:
			if iteration==0:
				continue
			break
		if error>0. and (_weight<.6 or attract<=.001):
			break
		var strength := smoothstep(.04,.47,_weight) if error<0. else smoothstep(.6,.94,_weight)*attract
		var delta := -_normal[worst]*error*strength
		# Con el mango entre varios dedos las normales pueden ser opuestas.
		# Buscar un plano que separe el conjunto antes de volver a cerrar.
		if gap<-.003 and (iteration in [0,2] or (wrap and not movable and iteration==6)):
			var outside := _separate(solid,start+_shift,toward)
			if outside.length_squared()>.000001:
				delta = outside*strength
		var offset := (_shift+delta).limit_length(minf(.124,length_m*1.18)*_weight)
		if offset.distance_squared_to(_shift)<.00000001 and iteration>1:
			break
		_shift = _adjust(sk,hand,solver,wrist,start,offset)
	if wrap and fit>.01 and touching<5:
		_enclose(sk,hand,solid,obstacles,fit)
	if glove and _weight>.94:
		_fit_glove(sk,hand,solver,solid,obstacles,wrist,start)
	if cache and touching>=2 and depth<.0015:
		_cached_axis = frame.transposed()*solid.pose.basis.y
		_cached_shift = frame.transposed()*_shift
		_cached_pose.resize(15)
		for i in 15:
			_cached_pose[i] = sk.get_bone_pose_rotation(hand.joints[i])
	# Con la linterna se mueve el mango libre en vez del brazo que apunta.
	return -_shift if movable else Vector3.ZERO


# La cápsula aproxima una falange desnuda. Comparar la superficie exterior
# del guante con la pieza real antes de aceptar el apoyo. Reducir juntos
# el error de la piel y el de las cápsulas, incluida la tapa o la ropa.
func _fit_glove(sk: Skeleton3D, hand, solver, solid: Solid, obstacles: Array, wrist: Transform3D, start: Vector3) -> void:
	var frame := _root
	if _movable:
		frame.origin += _shift
	var visible := glove.distance(sk,solid,frame)
	var cost := _cost(visible)
	if cost<=.0:
		return
	var best := _shift
	var palm := sk.get_bone_pose_rotation(hand.wrist)
	for step in 22:
		var normal := solid.normal(glove.closest)
		var previous := glove.closest
		var point := previous
		var move := -visible
		var worst := 0
		for i in range(1,5):
			if _distance[i]<_distance[worst]:
				worst = i
		if depth>.0045 or (gap>.0028 and _distance[worst]>.0):
			normal = _normal[worst]
			point = _hit[worst]
			move = SKIN-_distance[worst]
		var joint := int(hand.wrist)
		if step<3:
			var correction := normal*clampf(move,-.020,.008)
			if step==1:
				correction = correction.slide(_normal[worst])
			elif step==2:
				correction *= .29
			_shift = _adjust(sk,hand,solver,wrist,start,best+correction)
		else:
			# Un cambio pequeño de ángulo permite apoyar un dedo sin
			# atravesar el sólido con otro que ya estaba en contacto.
			if step%2==1 and step<7:
				var nearest := INF
				for d in 5:
					for k in 3:
						var dist := point.distance_squared_to(_points[d*4+k+1])
						if dist<nearest:
							joint = hand.joints[d*3]
							nearest = dist
			palm = sk.get_bone_pose_rotation(joint)
			var lever := point-frame*sk.get_bone_global_pose(joint).origin
			var axis := lever.cross(normal)
			var angle := clampf(move/maxf(.015,axis.length()),-.16,.16)
			if step==5 or step==6:
				angle *= .4
			elif step>=7 and step<10:
				var constrained := axis.slide((_hit[worst]-frame*sk.get_bone_global_pose(joint).origin).cross(_normal[worst]).normalized())
				axis = constrained
				angle = clampf(move/maxf(.012,axis.length()),-.17,.17)
				if step==8:
					angle *= .44
				elif step==9:
					angle *= -.55
			elif step>=10:
				# En una arista el apoyo puede cambiar de cara. Buscar una
				# pequeña rotación de la muñeca sobre sus tres ejes locales.
				axis = (frame.basis*wrist.basis)[((step-10)/2)%3].normalized()
				angle = (.065 if step<16 else .018)*(1. if step%2==0 else -1.)
			if axis.length()<.001:
				continue
			solver._rotate_global(sk,joint,Quaternion((frame.basis.inverse()*axis).normalized(),angle))
		_measure(sk,hand,solid,obstacles)
		if _movable:
			frame.origin = _root.origin+_shift
		var candidate := glove.distance(sk,solid,frame)
		var score := _cost(candidate)
		if score<cost:
			if score<=.0:
				return
			cost = score
			visible = candidate
			best = _shift
		else:
			if step<3:
				_shift = _adjust(sk,hand,solver,wrist,start,best)
				if _movable:
					frame.origin = _root.origin+_shift
			else:
				sk.set_bone_pose_rotation(joint,palm)
			_measure(sk,hand,solid,obstacles)
			glove.closest = previous


func _cost(skin: float) -> float:
	return maxf(0.,absf(skin)-.0034)+maxf(0.,maxf(gap-.00265,depth-.0045))*12.


func _reuse(sk: Skeleton3D, hand, solid: Solid, obstacles: Array, frame: Basis) -> bool:
	if _cached_pose.is_empty() or (frame*_cached_axis).distance_squared_to(solid.pose.basis.y)>.0002:
		return false
	var original: Array[Quaternion] = []
	for i in 15:
		var id: int = hand.joints[i]
		original.append(sk.get_bone_pose_rotation(id))
		sk.set_bone_pose_rotation(id,_cached_pose[i])
	_shift = frame*_cached_shift
	_measure(sk,hand,solid,obstacles)
	if touching>=2 and absf(gap)<.0015 and depth<.0015:
		return true
	for i in 15:
		sk.set_bone_pose_rotation(hand.joints[i],original[i])
	_shift = Vector3.ZERO
	return false


# Envolver la pieza con los dedos que todavía no la tocan. Las falanges
# que ya apoyan permanecen fijas. Trabajar en el marco de la mano evita
# arrastrar el mango con un dedo que no llega al otro lado.
func _enclose(sk: Skeleton3D, hand, solid: Solid, obstacles: Array, fit: float) -> void:
	var original := {}
	var frame := _root
	if _movable:
		frame.origin += _shift
	for d in 5:
		if _distance[d]<.002 or _distance[d]>.063:
			continue
		var start := 3*d
		var angles := Vector3.ZERO
		var spread := .0
		var old := [sk.get_bone_pose_rotation(hand.joints[start]),sk.get_bone_pose_rotation(hand.joints[start+1]),sk.get_bone_pose_rotation(hand.joints[start+2])]
		var direction: Vector3 = (frame.basis*sk.get_bone_global_pose(hand.joints[start]).basis*hand._spread[start]).normalized()
		for iteration in 4:
			var joint := frame*sk.get_bone_global_pose(hand.joints[start])
			var axis := Basis.IDENTITY
			var pos := Basis.IDENTITY
			var score := INF
			var turn := Vector3.ZERO
			var fan := .0
			for k in 3:
				var i := start+k
				axis[k] = (joint.basis*hand._fold[i]).normalized()
				pos[k] = joint.origin
				var point: Vector3
				if k<2:
					joint = frame*sk.get_bone_global_pose(hand.joints[i+1])
					point = joint.origin
				else:
					point = joint*_tips[d]
				var error := SKIN+_pads[i]-solid.distance(point)
				var normal := solid.normal(point)
				var gradient := Vector3.ZERO
				for j in k+1:
					gradient[j] = axis[j].cross(point-pos[j]).dot(normal)
				var side := direction.cross(point-pos.x).dot(normal)*(.8 if d==0 else .28)
				var norm := gradient.length_squared()+side*side+.000035
				# Entre dos yemas cercanas, preferir el movimiento más corto.
				var cost := absf(error)/sqrt(norm)
				if error>0.:
					cost = -error
				if cost<score:
					score = cost
					turn = gradient*error/norm
					fan = side*error/norm*(.8 if d==0 else .28)
			if turn.length_squared()+fan*fan<.00008:
				break
			spread = clampf(spread+fan*fit,-.37 if d==0 else -.13,.37 if d==0 else .13)
			angles += turn.limit_length(.47)*fit
			for k in 3:
				var i := start+k
				var local: Quaternion = hand._rest[i].inverse()*old[k]
				var angle := wrapf(2.*atan2(Vector3(local.x,local.y,local.z).dot(hand._fold[i]),local.w),-PI,PI)
				angles[k] = clampf(angles[k],maxf(-.61,-.06-angle),minf(.61,1.47-angle))
				var q: Quaternion = old[k]
				if k==0:
					q *= Quaternion(hand._spread[i],spread)
				sk.set_bone_pose_rotation(hand.joints[i],(q*Quaternion(hand._fold[i],angles[k])).normalized())
			original[d] = old
	if original.is_empty():
		return
	_measure(sk,hand,solid,obstacles)
	var reverted := false
	for d in original:
		if _distance[d]>=-.002 and _distance[d]<=.003:
			continue
		for k in 3:
			sk.set_bone_pose_rotation(hand.joints[3*d+k],original[d][k])
		reverted = true
	if reverted:
		_measure(sk,hand,solid,obstacles)


func _adjust(sk: Skeleton3D, hand, solver, wrist: Transform3D, start: Vector3, offset: Vector3) -> Vector3:
	if _movable:
		return offset
	solver._grip(sk,hand.side,sk.to_local(start+offset),_pole,1.)
	var adjusted := sk.get_bone_global_pose(hand.wrist)
	adjusted.basis = wrist.basis
	sk.set_bone_global_pose(hand.wrist,adjusted)
	return _root*adjusted.origin-start


func _separate(solid: Solid, wrist: Vector3, hint: Vector3) -> Vector3:
	var axes: Array[Vector3] = []
	var back := wrist-solid.pose.origin
	match solid.kind:
		Solid.Kind.CAPSULE:
			# La cápsula es convexa. Proyectar sobre su sección circular
			# evita saltar de lado cuando un dedo pasa por el eje del mango.
			var axis := solid.pose.basis.y
			var u := back.slide(axis).normalized()
			if u.is_zero_approx():
				u = solid.pose.basis.x
			for i in 8:
				axes.append(u.rotated(axis,i*TAU/8.))
			axes.append(solid.normal(wrist))
		Solid.Kind.BOX:
			for i in 3:
				var axis := solid.pose.basis[i]
				axes.append(axis if axis.dot(back)>0. else -axis)
		_:
			axes.append(back.normalized())
			axes.append(hint.normalized())
			axes.append((back.normalized()+hint.normalized()).normalized())
	var best := INF
	var shift := Vector3.ZERO
	for n in axes:
		if n.is_zero_approx() or n.dot(back)<-.01:
			continue
		var support := n.dot(solid.pose.origin)+solid.radius+SKIN
		support += (solid.pose.basis.transposed()*n).abs().dot(solid.half)
		var move := .0
		for i in 15:
			var j := i+i/3
			var lo := minf(n.dot(_points[j]),n.dot(_points[j+1]))-_pads[i]
			move = maxf(move,support-lo)
			if move>best+.01:
				break
		var cost := move-.009*n.dot(hint)
		if cost<best:
			shift = n*move
			best = cost
	return shift


func _measure(sk: Skeleton3D, hand, solid: Solid, obstacles: Array) -> int:
	gap = INF
	depth = 0.
	touching = 0
	var worst := 0
	var offset := _root
	# Si se está desplazando el objeto (linterna), medir en su marco original.
	if _movable:
		offset.origin += _shift
	for d in 5:
		_distance[d] = INF
		var joint := sk.get_bone_global_pose(hand.joints[d*3])
		var a := offset*joint.origin
		_points[d*4] = a
		var nearest := INF
		for k in 3:
			var i := d*3+k
			var b: Vector3
			if k<2:
				joint = sk.get_bone_global_pose(hand.joints[i+1])
				b = offset*joint.origin
			else:
				b = offset*(joint*_tips[d])
			_points[d*4+k+1] = b
			var pair := _space.collide(capsules[i],a,b,1)
			if not pair.is_empty():
				nearest = minf(nearest,_record(d,i,pair))
			elif nearest>PROBE:
				var dist := solid.distance(b)-_pads[i]
				if dist<nearest:
					nearest = dist
					if dist<_distance[d]:
						_distance[d] = dist
						_normal[d] = solid.normal(b)
						_hit[d] = b
						_segment[d] = i
			if solid.kind==Solid.Kind.BOX:
				nearest = minf(nearest,_box_ends(solid,d,i,a,b))
			if not obstacles.is_empty():
				var other := _space.collide(capsules[i],a,b,2)
				if not other.is_empty() and other[0].distance_to(other[1])>PROBE:
					_record(d,i,other)
				for obstacle: Solid in obstacles:
					if obstacle.kind==Solid.Kind.BOX:
						_box_ends(obstacle,d,i,a,b,true)
			a = b
		gap = minf(gap,nearest)
		if absf(nearest)<.003:
			touching += 1
		if _distance[d]<_distance[worst]:
			worst = d
	depth = maxf(0.,-_distance[worst])
	return worst


# El par de contacto de una cara plana puede estar desplazado hacia
# el centro de la falange. Comprobar también las dos semiesferas.
func _box_ends(solid: Solid, d: int, i: int, a: Vector3, b: Vector3, obstacle := false) -> float:
	var da := solid.distance(a)
	var db := solid.distance(b)
	var dist := minf(da,db)-_pads[i]
	if dist<_distance[d] and (not obstacle or dist<0.):
		var point := a if da<db else b
		_distance[d] = dist
		_normal[d] = solid.normal(point)
		_hit[d] = point-_normal[d]*_pads[i]
		_segment[d] = i
	return dist


func _record(d: int, index: int, pair: PackedVector3Array) -> float:
	var push := pair[1]-pair[0]
	var dist := PROBE-push.length()
	if dist<_distance[d]:
		_distance[d] = dist
		_normal[d] = push.normalized()
		_hit[d] = pair[0]+_normal[d]*PROBE
		_segment[d] = index
	return dist


func _bend(sk: Skeleton3D, hand, attract: float, first := -1, move := Vector3.ZERO) -> bool:
	var changed := false
	for d in 5:
		var delta := SKIN-_distance[d]-_normal[d].dot(move)
		if first>=0 and d!=first and d!=first+1 and delta<=0.:
			continue
		if absf(delta)<.0008 or delta<(-.066 if first>=0 else -.025) or (delta<0. and (_weight<.72 or attract<.5)):
			continue
		# Jacobiano de la distancia en la normal de colisión. Los nudillos
		# mandan cuando choca la primera falange y las puntas quedan libres.
		var gradient := Vector3.ZERO
		for i in range(d*3,_segment[d]+1):
			var joint := _root*sk.get_bone_global_pose(hand.joints[i])
			if _movable:
				joint.origin += _shift
			var axis: Vector3 = (joint.basis*hand._fold[i]).normalized()
			var lever := _hit[d]-joint.origin
			gradient[i%3] = axis.cross(lever).dot(_normal[d])
		var angles := gradient*delta/(gradient.length_squared()+.00008)
		for k in 3:
			var amount := clampf(angles[k],-.42,.32)*_weight
			if absf(amount)<.001:
				continue
			var i := d*3+k
			var q := sk.get_bone_pose_rotation(hand.joints[i])
			var local: Quaternion = hand._rest[i].inverse()*q
			var angle := wrapf(2.*atan2(Vector3(local.x,local.y,local.z).dot(hand._fold[i]),local.w),-PI,PI)
			amount = clampf(amount,-.08-angle,1.49-angle)
			sk.set_bone_pose_rotation(hand.joints[i],(q*Quaternion(hand._fold[i],amount)).normalized())
			changed = true
	return changed
