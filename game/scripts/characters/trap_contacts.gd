extends RefCounted
## Sólo existe durante el montaje. El origen del objeto terminado queda fijo.
const ART := preload("res://scripts/world/home_furniture.gd")
const Solid := preload("res://scripts/characters/grip_solid.gd")
const ARMS := ["Left","Right"]
var contacts := {}
var vessel: Node3D
var stream: MultiMesh
var stock: MeshInstance3D
var kind: String
var precise: bool
var origins: Array[Vector3] = []
var rest := Transform3D.IDENTITY


func _init(parent: Node3D, id: String, careful: bool, crafting: bool) -> void:
	kind = id
	precise = careful
	if crafting:
		stock = ART.spawn(parent,"Piezas")
		stock.get_node("Contacto").hide()
	if kind=="detergente":
		_bottle(parent)
	elif kind in ["bolitas","bloques"]:
		vessel = ART.spawn(parent,"Bolsa")
		origins.resize(parent.toy.positions.size() if parent.toy else parent.destinations.size())
		origins.fill(Vector3.INF)
	elif parent.toy:
		rest = parent.toy.transform
		parent.toy.hide()


static func _contact(point: Vector3, grip: String, weight: float, axis: Vector3, normal: Vector3, solid: Solid) -> Dictionary:
	return {"target":point,"weight":weight,"grip":grip,"axis":axis.normalized(),"normal":normal.normalized(),"solid":solid}


static func _bar(model: Node3D, start: Vector3, end: Vector3, radius: float) -> Solid:
	# Los modelos de mano se despliegan con escala uniforme durante el montaje.
	return Solid.capsule(model.to_global(start),model.to_global(end),radius*model.global_basis.x.length())


static func _workbench(actor: Node3D) -> Transform3D:
	# Apoyar la tarea en el marco real del pecho mientras termina de agacharse.
	var view: Node3D = actor.visual_root
	var center := Vector3(0,.52,-.08)
	var sk: Skeleton3D = actor._skeleton
	if sk:
		var left := sk.find_bone("LeftUpperArm")
		var right := sk.find_bone("RightUpperArm")
		if left>=0 and right>=0:
			var shoulder := sk.get_bone_global_pose(left).origin.lerp(sk.get_bone_global_pose(right).origin,.5)
			center = view.to_local(sk.to_global(shoulder))
	center.x *= .43
	center.y -= .213
	center.z -= .262
	return Transform3D(view.global_basis.orthonormalized(),view.to_global(center))


func advance(scene: Node3D, actor: Node3D, progress: float) -> void:
	var frame := _workbench(actor)
	var t := progress
	contacts = {}
	if stock:
		# Primer tramo reservado al ensamble de piezas recuperadas por Máximo.
		var fraction: float = .52/actor._busy_total
		var p := clampf(progress/fraction,0.,1.)
		stock.visible = p<1.
		if stock.visible:
			var amount := smoothstep(.0,.36,p)*(1.-smoothstep(.79,1.,p))
			var turn := Basis(Vector3.UP,-.67+.21*sin(TAU*p))
			stock.global_transform = frame*Transform3D(turn.scaled(Vector3.ONE*maxf(.01,amount)),Vector3(0,-.066,.043))
			contacts = _parts(stock,amount)
		t = maxf(0.,(progress-fraction)/(1.-fraction))
	if kind=="detergente":
		# El charco sólo crece después de que el chorro llega al suelo.
		scene.set_progress(clampf((t-.263)/.737,0.,1.))
	match kind:
		"bolitas","bloques","detergente":
			_pour(scene,frame,t)
		"alarma","harina","red":
			_lower(scene,frame,t)


func _pour(scene: Node3D, frame: Transform3D, t: float) -> void:
	var soap := kind=="detergente"
	var weight := smoothstep(.04,.22,t)*(1.-smoothstep(.79,.99,t))
	vessel.visible = weight>.01
	if not vessel.visible:
		if stream:
			stream.visible_instance_count = 0
		else:
			scene.set_progress(t)
		return
	var tip := smoothstep(.12,.36,t)*(1.-smoothstep(.72,.94,t))
	var sweep := sin(TAU*t*(2. if precise else 1.))*(.042 if precise else .105)
	var offset := Vector3(sweep*tip,-.013*tip,.05*(1.-tip))
	var turn := Basis(Vector3.RIGHT,-tip*(2.12 if soap else 2.46))
	var size := (.9 if soap else .29)*maxf(.05,smoothstep(.0,.55,weight))
	vessel.global_transform = frame*Transform3D(turn.scaled(Vector3.ONE*size),offset)
	# La zona ancha de la bolsa llega a 29 cm en la malla sin escalar.
	var body := _bar(vessel,Vector3.DOWN*.014,Vector3.UP*.05,.062) if soap else _bar(vessel,Vector3.DOWN*.073,Vector3.DOWN*.006,.287)
	var neck := _bar(vessel,Vector3.UP*.111,Vector3.UP*.159,.024) if soap else null
	# La tela cede al volcar la bolsa. El frasco rígido acompaña todo el giro.
	var axis := vessel.global_basis.y.normalized()
	if not soap:
		axis = frame.basis.y.slerp(axis,.48)
	for i in 2:
		var sign_x := -1. if i==0 else 1.
		var at := Vector3(sign_x*(.06 if soap else .287),-.037*sign_x if soap else 0.,0.)
		var grip := ("pour" if i else "support") if soap else "hold"
		var w := weight if i or precise else weight*(1.-.65*tip)
		var hand := _contact(vessel.to_global(at),grip,w,axis,-frame.basis.x*sign_x,body)
		if neck:
			hand.obstacles = [neck]
		contacts[ARMS[i]] = hand
	var outlet := scene.to_local(vessel.to_global(Vector3.UP*(.176 if soap else .384)))
	if soap:
		_jet(outlet,t)
		return
	# Cada pieza conserva el punto de suelta aunque la bolsa siga oscilando.
	var visible_count := 0
	for i in origins.size():
		var age := (t-.254-.426*i/origins.size())/.296
		var piece: Node3D = scene.toy.get_child(i) if scene.toy else null
		if piece:
			piece.visible = age>=0.
		if age<0.:
			if not piece:
				break
			continue
		if origins[i]==Vector3.INF:
			origins[i] = outlet
		var dst: Vector3 = scene.toy.positions[i] if piece else scene.destinations[i]
		var u := clampf(age,0.,1.)
		var pos := origins[i].lerp(dst,1.-(1.-u)*(1.-u))
		pos.y = lerpf(origins[i].y,dst.y,smoothstep(.0,.66,u))
		pos.y += (.058 if precise else .126)*absf(sin(PI*3.*u))*(1.-u)
		if piece:
			piece.position = pos
			piece.rotation.x = (1.-u)*PI*(1. if precise else 2.)
		else:
			scene.batch.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*dst.y),pos))
			visible_count += 1
	if scene.batch:
		scene.batch.visible_instance_count = visible_count


func _lower(scene: Node3D, frame: Transform3D, t: float) -> void:
	var toy: Node3D = scene.toy
	var net := kind=="red"
	var clock := kind=="alarma"
	var lift := smoothstep(.04,.23,t)
	toy.visible = lift>.001
	if not toy.visible:
		return
	# El radio de la red crece entre ambas manos antes de soltar el borde.
	var spread := smoothstep(.24,.61,t)
	var release := smoothstep(.54 if precise else .46,.945,t)
	var reach := lift*(1.-smoothstep(.5 if precise else .42,.67 if precise else .59,t))
	var size := .098+.165*spread if net else (.59 if clock else .51)
	# Sostener el reloj y el aro del ventilador inclinados, lejos de la cara.
	var rot := Basis(Vector3.RIGHT,-.17*(1.-spread) if net else -.67+.16*spread)
	var pivot := Vector3.ZERO if net else (Vector3(0,.26,.05) if clock else Vector3(-.086,.4,.04))
	var start := frame*Transform3D(rot,Vector3(0,.0,-.021*spread)-rot*pivot*size*lift)
	var pose := start.interpolate_with(scene.global_transform*rest,release)
	pose.origin.y += (.02 if precise else .092)*sin(PI*release)
	pose.basis = pose.basis.scaled(Vector3.ONE*lerpf(size*lift,1.,release))
	toy.global_transform = pose
	if not net:
		toy.get_child(0).get_node("Contacto").visible = release>.96
	var dial := Solid.box(toy.global_transform.translated_local(Vector3(0,.239,.0065)),Vector3(.404,.22,.185)) if clock else null
	for i in 2:
		var sign_x := -1. if i==0 else 1.
		# El reloj se asegura con la derecha y descansa un poco más abajo sobre la izquierda.
		var at := Vector3(.202,.239,.014) if i else Vector3(-.202,.222,.026)
		var solid := dial
		if net:
			# Dos aros concéntricos. Sólo el tramo próximo a cada mano hace contacto.
			at = Vector3(.8865*sign_x,.047,0)
			solid = _bar(toy,at-Vector3.BACK*.13,at+Vector3.BACK*.13,.0195)
		elif not clock:
			# El ventilador tiene el eje 13 cm a la izquierda del centro de la trampa.
			at = Vector3(-.13+.26*sign_x,.401,0)
			solid = _bar(toy,at-Vector3.UP*.054,at+Vector3.UP*.054,.021)
		# En la red, el pulgar sujeta el aro superior y los dedos rodean ambos.
		var grip := "hold" if net and not precise else "handle"
		if clock:
			grip = "box" if i else "support"
		var hand := _contact(toy.to_global(at),grip,reach,toy.global_basis.y,-frame.basis.x*sign_x,solid)
		if net:
			var lower := at-Vector3.UP*.018
			hand.obstacles = [_bar(toy,lower-Vector3.BACK*.13,lower+Vector3.BACK*.13,.0195)]
		contacts[ARMS[i]] = hand


static func _parts(parts: Node3D, weight: float) -> Dictionary:
	var turns := parts.global_basis.orthonormalized()
	# La izquierda sostiene el carrete, la derecha pinza el resorte.
	var spool := _bar(parts,Vector3(-.065,.059,0),Vector3(-.065,.132,0),.067)
	var spring := _bar(parts,Vector3(.047,.044,-.026),Vector3(.047,.044,-.168),.034)
	return {
		"Left":_contact(parts.to_global(Vector3(-.132,.09,.0)),"hold",weight,turns.y,turns.x,spool),
		"Right":_contact(parts.to_global(Vector3(.069,.068,-.072)),"pinch",weight,turns.z,-turns.y,spring)
	}


static func recover(actor: Node3D, parts: Node3D, p: float) -> Dictionary:
	var frame := _workbench(actor)
	var take := smoothstep(.16,.49,p)
	var stow := smoothstep(.69,1.,p)
	var rest := parts.get_parent_node_3d().global_transform
	var into := frame*Transform3D(Basis(Vector3.UP,-.67+.26*sin(2.*TAU*p)),Vector3(.1*stow,-.066,.043+.165*stow))
	parts.global_transform = rest.interpolate_with(into,take)
	parts.scale = Vector3.ONE*lerpf(1.38,.91,take)*maxf(.01,1.-stow)
	parts.visible = stow<1.
	return _parts(parts,smoothstep(.16,.42,p)*(1.-stow))


static func _fold(item: InteractiveRug, at: Vector3, half: Vector3) -> Vector3:
	# Misma interpolación que stylized_rug.gdshader para seguir cada pliegue.
	var t := clampf((at.z/half.z+1.)*16.+.37*sin(at.x*3.1),0.,31.999)
	var index := int(t)
	var h := lerpf(item._height[index],item._height[index+1],t-index)
	at.y = half.y+.009+h*(.69+.22*cos(at.x*1.48)+.071*sin(at.x*4.7))
	return at


static func rug(actor: Node3D, item: InteractiveRug, p: float) -> Dictionary:
	var view: Node3D = actor.visual_root
	var mesh := item._rug as MeshInstance3D
	if not mesh:
		return {}
	var half := mesh.get_aabb().size*.5
	var hands := {}
	for i in 2:
		var pull := smoothstep(.24+i*.063,.81,p)
		var at := mesh.to_local(view.to_global(Vector3(-.134 if i==0 else .125,0.,-.17+.08*pull)))
		at.x = clampf(at.x,-half.x,half.x)
		at.z = clampf(at.z,-half.z,half.z)
		at = _fold(item,at,half)
		# Medir las pendientes en coordenadas mundiales porque el tejido se comprime en Z.
		var dx := mesh.global_basis*(_fold(item,at+Vector3.RIGHT*.04,half)-_fold(item,at-Vector3.RIGHT*.04,half))
		var dz := mesh.global_basis*(_fold(item,at+Vector3.BACK*.03,half)-_fold(item,at-Vector3.BACK*.03,half))
		var normal := dz.cross(dx).normalized()
		var basis := Basis(dx.normalized(),normal,dx.normalized().cross(normal))
		var surface := mesh.to_global(at)
		# El volumen se extiende hacia el piso para no expulsar un dedo bajo la tela.
		var patch := Solid.box(Transform3D(basis,surface-normal*.045),Vector3(.24,.09,.18))
		# Primero levanta el pliegue y después lo sujeta con la palma derecha.
		var w := smoothstep(.175+i*.063,.52+i*.1,p)*(1.-smoothstep(.83,.97,p))
		hands[ARMS[i]] = _contact(surface,"open" if i else "pinch",w,view.global_basis.x,-normal,patch)
	return hands


func _bottle(parent: Node3D) -> void:
	vessel = Node3D.new()
	parent.add_child(vessel)
	for shape in [
		[.056,.062,.148,.0,"#38a5ba"],[.062,.024,.054,.101,"#49bec8"],
		[.025,.024,.033,.143,"#f7dcac"],[.026,.015,.021,.168,"#ec5188"],
		[.062,.062,.068,-.002,"#f6edd8"],[.063,.063,.013,.023,"#f2a842"]
	]:
		var part := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.bottom_radius = shape[0]
		cylinder.top_radius = shape[1]
		cylinder.height = shape[2]
		cylinder.radial_segments = 16
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(shape[4])
		part.mesh = cylinder
		part.material_override = mat
		part.position.y = shape[3]
		vessel.add_child(part)
	var drop := SphereMesh.new()
	drop.radial_segments = 8
	drop.rings = 4
	var liquid := StandardMaterial3D.new()
	liquid.albedo_color = Color("#75d9e5")
	liquid.roughness = .22
	drop.material = liquid
	stream = MultiMesh.new()
	stream.transform_format = MultiMesh.TRANSFORM_3D
	stream.mesh = drop
	stream.instance_count = 21
	var jets := MultiMeshInstance3D.new()
	jets.multimesh = stream
	jets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(jets)


func _jet(outlet: Vector3, t: float) -> void:
	var head := smoothstep(.28,.42,t)
	var tail := smoothstep(.687,.81,t)
	var n := 0
	for i in stream.instance_count:
		var u := fposmod((float(i)+t*137.)/stream.instance_count,1.)
		if u>head or u<tail:
			continue
		var pos := outlet.lerp(Vector3.ZERO,u)
		pos.y = lerpf(outlet.y,.03,u*u)
		var tangent := Vector3(-outlet.x,2.*(.03-outlet.y)*u,-outlet.z)
		if tangent.is_zero_approx():
			continue
		var r := .021+.004*sin(17.*i)
		var stretch := maxf(r,1.75*tangent.length()/stream.instance_count)
		var aligned := Basis(Quaternion(Vector3.UP,tangent.normalized()))
		stream.set_instance_transform(n,Transform3D(aligned.scaled_local(Vector3(r,stretch,r)),pos))
		n += 1
	stream.visible_instance_count = n
