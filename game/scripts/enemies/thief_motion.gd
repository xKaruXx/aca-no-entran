extends RefCounted
## Los contactos se calculan en el mundo a partir de la pose actual del objeto.
const Net := preload("res://scripts/traps/elastic_net.gd")
const Foam := preload("res://scripts/traps/rc_foam.gd")
const Solid := preload("res://scripts/characters/grip_solid.gd")
const SACK_START := Vector3(-.064,.58,-.395)
# Semiancho a la altura de los ojos, medido en cada malla en reposo.
const HEAD_RADIUS := {
	"ladron_novato_1":.073, "ladron_novato_2":.076, "ladron_salame_1":.084,
	"ladron_fuerte_1":.068, "ladron_acrobata":.055, "ladron_cerebro":.061, "ladron_jefe":.070,
}
# Inclinación de la palma en la sien según la apertura del pulgar de cada guante.
const EAR_TILT := {
	"ladron_novato_1":-.40, "ladron_novato_2":-.14, "ladron_salame_1":-.52,
	"ladron_fuerte_1":.54, "ladron_acrobata":-.40, "ladron_cerebro":-.52, "ladron_jefe":.168,
}


static func _contact(point: Vector3, weight: float, grip: String, axis: Vector3, normal: Vector3, solid: Solid = null) -> Dictionary:
	var result := {"target":point,"weight":weight,"grip":grip,"axis":axis,"normal":normal}
	if solid:
		result.solid = solid
	return result


static func _tube(node: Node3D, start: Vector3, end: Vector3, radius: float) -> Solid:
	return Solid.capsule(node.to_global(start),node.to_global(end),radius*node.global_basis.y.length())


static func _box_edge(box: Solid, direction: Vector3) -> Vector3:
	var local := box.pose.basis.transposed()*direction
	var ratio := local.abs()/box.half
	return box.pose*(local/maxf(.001,ratio[ratio.max_axis_index()]))


static func _hands(t: ThiefNovato, cfg: Dictionary, grips: Dictionary) -> void:
	if not cfg.has("contacts"):
		cfg.contacts = {}
	cfg.contacts.merge(grips,true)
	# La marcha y la linterna aún usan estos pesos para ceder el brazo ocupado.
	for arm in grips:
		var contact: Dictionary = grips[arm]
		if not contact.has("target"):
			continue
		if arm == "Left":
			cfg.lid_grip = t._skeleton.to_local(contact.target)
			cfg.lid_reach = contact.weight
		else:
			cfg.take_grip = t._skeleton.to_local(contact.target)
			cfg.take_reach = contact.weight


static func entry(t: ThiefNovato, cfg: Dictionary) -> void:
	var gate := t._assigned_entry
	if t._crossing:
		if not gate.is_door:
			_hands(t,cfg,gate.hand_contacts(t,t._cross_progress,"vault"))
			cfg.spine_lean_add = .13*sin(t._cross_progress*PI)
			cfg.head_pitch_add = -.08
		return
	var p := gate.opening_fraction()
	var grips := gate.hand_contacts(t,p,"breach")
	if gate.is_door and not gate.is_barricaded and not gate.is_latched and grips.Right.grip=="push":
		# El guante ancho necesita sitio para la palma antes de cerrar los dedos.
		# El primer novato pasa los dedos más allá del centro del picaporte.
		if t.enemy_id in ["chorro_fuerte","chorro_jefe"]:
			grips.Right.target -= grips.Right.normal*.020
		elif t.enemy_id=="chorro_novato" and t.model_variant_index%2==0:
			grips.Left.target = grips.Left.solid.pose.origin
	_hands(t,cfg,grips)
	var push := sin(t._work_phase)
	if gate.is_barricaded or gate.is_latched:
		var draw := pow(.5+.5*push,2.)
		cfg.spine_lean_add = .24-.22*draw
		cfg.head_pitch_add = -.12
	elif gate.is_door:
		cfg.spine_lean_add = .24 + .06*push
		cfg.head_pitch_add = .12
	else:
		cfg.spine_lean_add = .19-.27*smoothstep(.43,.56,p)
		cfg.head_pitch_add = .05


static func carry(t: ThiefNovato, cfg: Dictionary) -> void:
	var twin := t._carried_twin
	var side := -t.visual_root.global_basis.x
	var normal := t.visual_root.global_basis.z
	# La sección del torso de ambos gemelos mide .232 x .158 en reposo.
	# Seguir también la torsión del pecho mientras el gemelo se resiste.
	var chest := Transform3D(twin.visual_root.global_basis,twin.global_position+Vector3.UP*.61)
	if twin._skeleton and twin._bone_indices.has("Spine2"):
		var bone: int = twin._bone_indices.Spine2
		chest = twin._skeleton.global_transform*twin._skeleton.get_bone_global_pose(bone)
		chest.basis *= twin._skeleton.get_bone_global_rest(bone).basis.inverse()
	var torso := Solid.box(chest.translated_local(Vector3.DOWN*.03),Vector3(.232,.156,.158))
	var reach := smoothstep(.01,.16,t._lift_elapsed)
	var scoop := 1.-smoothstep(.15,.49,t._lift_elapsed)
	cfg.spine_lean_add = .09 + .34*scoop
	cfg.head_pitch_add = .10 + .17*scoop
	# Tomar por los costados debajo de los brazos, con los pulgares hacia arriba.
	var grips := {}
	for arm in ["Left","Right"]:
		var out := side if arm == "Left" else -side
		# Desplazar el pulgar de Fiambre hacia el costado de la ropa.
		var inset := .065 if arm=="Left" and t.enemy_id=="chorro_fiambre" else .55
		var at := _box_edge(torso,out+normal*inset)
		grips[arm] = _contact(at,reach,"box",torso.pose.basis.y,-torso.normal(at),torso)
	if t._seating and is_instance_valid(twin._seat):
		var p := t._seat_progress
		var bind := smoothstep(.29,.51,p)
		var wrap := smoothstep(.43,.98,p)*3.
		cfg.spine_lean_add = .17+.04*bind*sin(wrap*TAU)+.19*(1.-smoothstep(.12,.32,p))
		if t.enemy_id in ["chorro_acrobata","chorro_fuerte"]:
			cfg.spine_lean_add += .11*bind
		cfg.head_pitch_add = .22
		# Cada vuelta sube desde el suelo. Las manos ajustan el último lazo que
		# llegó al asiento y pasan al siguiente sólo cuando éste alcanza el torso.
		var loops := twin._seat._loops
		var ring := loops[0]
		for loop in loops:
			if loop.position.y > ring.position.y:
				ring = loop
		var torus := ring.mesh as TorusMesh
		var radius := (torus.inner_radius+torus.outer_radius)*.5
		var cord := (torus.outer_radius-torus.inner_radius)*.5
		var plane := twin._seat.global_basis.orthonormalized().transposed()
		for arm in grips:
			var s := 1. if arm == "Left" else -1.
			var sweep := .23 if t.enemy_id=="chorro_novato" and s<0. else .30
			var angle := s*(.65-sweep*sin(wrap*TAU+s*.42))
			var radial := normal*cos(angle)+side*sin(angle)
			var tangent := side*cos(angle)-normal*sin(angle)
			var center := plane*radial*radius
			var at := ring.to_global(center)+radial*cord
			if ring.position.y<=.37:
				at.y = twin._seat.global_position.y+.405
			var hand: Dictionary = grips[arm]
			hand.target = hand.target.lerp(at,bind)
			hand.weight *= 1.-smoothstep(.90,1.,p)
			if bind > .5 and ring.visible and ring.position.y>.37:
				# Sólo el tramo de cuerda que rodean los dedos, no el hueco del aro.
				var span := plane*tangent*.046
				hand.grip = "rope"
				hand.wrap = true
				# Rodear la cuerda por debajo con las yemas y dejar el pulgar
				# arriba al cambiar de vuelta, sin meter la mano en el torso.
				hand.rim = true
				hand.axis = ring.global_basis*(plane*tangent)
				hand.normal = (-radial+Vector3.UP*.33).normalized()
				hand.solid = _tube(ring,center-span,center+span,cord)
				hand.obstacles = [torso]
	_hands(t,cfg,grips)


static func _prop(t: ThiefNovato) -> MeshInstance3D:
	if t.loot.get_child_count():
		return t.loot.get_child(0) as MeshInstance3D
	return null


static func pack_distance(t: ThiefNovato) -> float:
	var prop := _prop(t)
	# Dar un último paso hasta el asa. Ante el banquito dejar lugar para
	# las rodillas, sobre el suelo hay que agacharse más cerca del objeto.
	if prop:
		match String(prop.name):
			"Joyero": return .50
			"Herramientas","Camping","Bici": return .42
			"Consola","Canasto","AutoRC": return .475
	return .565


static func pack_crouch(t: ThiefNovato) -> float:
	var prop := _prop(t)
	if prop and prop.name==&"Joyero":
		# Los modelos altos necesitan mantener las rodillas flexionadas
		# hasta transferir el peso a la bolsa, en especial el Fuerte.
		match t.enemy_id:
			"chorro_novato": return .49
			"chorro_cerebro": return .58
			"chorro_acrobata": return .67
			"chorro_jefe": return .76
			"chorro_fuerte": return .78
		return .65
	var target := prop.to_global(prop.get_aabb().get_center()) if prop else t.loot.global_position
	var low := 1.-smoothstep(.24,.78,target.y-t.global_position.y)
	return lerpf(.61+.39*low,.44,smoothstep(.8,1.,t._stealing/t.PACK_SECONDS))


static func restore_loot(t: ThiefNovato) -> void:
	if is_instance_valid(t._lifted_prop):
		t._lifted_prop.transform = t._prop_rest
	t._lifted_prop = null


# Altura de entrega del objeto a la bolsa. Los brazos más cortos necesitan
# el relevo más arriba para no perder el apoyo con la mano derecha.
static func sack_start(t: ThiefNovato) -> Vector3:
	match t.enemy_id:
		"chorro_novato":
			return SACK_START+Vector3(0.,.045,.055) if t.model_variant_index%2==1 else SACK_START+Vector3(0.,.018,.02)
		"chorro_fuerte": return SACK_START+Vector3(0.,.16,.04)
		"chorro_acrobata": return SACK_START+Vector3(0.,.095,.06)
	return SACK_START


static func _lift_loot(t: ThiefNovato, prop: MeshInstance3D, lift: float) -> void:
	# El marcador del escenario no se mueve. Se anima sólo la malla hasta
	# el relevo con la bolsa y se repone si lo distraen a mitad del gesto.
	if t._lifted_prop != prop:
		restore_loot(t)
		t._lifted_prop = prop
		t._prop_rest = prop.transform
	var start := t.loot.global_transform*t._prop_rest
	var bounds := prop.get_aabb()
	var center := bounds.get_center()
	var into_bag := t.visual_root.to_global(sack_start(t)+Vector3.UP*.045)
	var arc := .09 if prop.name==&"Joyero" else .16
	var path := (start*center).lerp(into_bag,lift)+Vector3.UP*(arc*sin(PI*lift))
	var size := bounds.size*start.basis.get_scale()
	var width := size[size.max_axis_index()]
	var fold := lerpf(1.,minf(1.,.28/maxf(.01,width)),smoothstep(.68,1.,lift))
	var orient := start.basis.rotated(t.visual_root.global_basis.x.normalized(),-.18*sin(PI*lift))*fold
	prop.global_transform = Transform3D(orient,path-orient*center)


static func _loot_box(prop: MeshInstance3D, out: Vector3, near: Vector3, weight: float, search: float) -> Dictionary:
	# Cada medida corresponde al cuerpo que se sujeta en muebles_blender.py.
	# La tapa vertical del joyero y la antena del autito no agrandan el agarre.
	var bounds := prop.get_aabb()
	var center := bounds.get_center()
	var size := bounds.size
	var y := center.y
	var rotation := Basis.IDENTITY
	var obstacle: Solid
	match String(prop.name):
		"Joyero":
			center = Vector3(0,.092,0)
			size = Vector3(.487,.184,.325)
			y = .096
			obstacle = Solid.box(prop.global_transform*Transform3D(Basis(Vector3.RIGHT,deg_to_rad(-16.)),Vector3(0,.342,-.191)),Vector3(.483,.309,.060))
		"AutoRC":
			center = Vector3(0,.237,-.021)
			size = Vector3(.282,.157,.337)
			y = .282
		"Cafetera":
			center = Vector3(0,.442,.013)
			size = Vector3(.397,.184,.389)
			y = .405
		"Album":
			center = Vector3(0,.173,0)
			size = Vector3(.598,.108,.415)
			y = .17
			rotation = Basis(Vector3.UP,deg_to_rad(-4.))
			obstacle = Solid.box(prop.global_transform*Transform3D(Basis(Vector3.UP,deg_to_rad(9.)),Vector3(0,.060,0)),Vector3(.641,.106,.467))
		"Consola":
			center = Vector3(0,.197,0)
			size = Vector3(.62,.052,.449)
			y = .204
			obstacle = Solid.box(prop.global_transform.translated_local(Vector3.UP*.103),Vector3(.589,.16,.421))
	var box := Solid.box(prop.global_transform*Transform3D(rotation,center),size)
	# Las palmas se enfrentan en los laterales. La cara frontal deja libre
	# el recorrido de los dedos y los dos pulgares asoman por encima.
	var local := box.pose.basis.transposed()*out
	var front := box.pose.basis.transposed()*near
	var edge := 0 if absf(local.x)>=absf(local.z) else 2
	var normal := Vector3.ZERO
	normal[edge] = signf(local[edge])
	var at := normal*box.half
	# Si la tapa se inclina hacia el ladrón durante el alzado, deslizar el
	# pulgar hacia el centro del lateral para librar la bisagra.
	var inset := .65
	if prop.name==&"Joyero" and edge==0 and front.z<0.:
		var tilt := smoothstep(.0,.16,absf(front.y))
		inset -= .25*tilt
		search *= 1.-tilt
	at[2-edge] = signf(front[2-edge])*(inset+search*.54)*box.half[2-edge]
	at.y = (y-center.y)*prop.global_basis.y.length()
	var hand := _contact(box.pose*at,weight,"box",box.pose.basis.y,-(box.pose.basis*normal),box)
	if obstacle:
		hand.obstacles = [obstacle]
	return hand


static func _loot_contact(prop: MeshInstance3D, out: Vector3, near: Vector3, weight: float, search: float) -> Dictionary:
	var basis := prop.global_basis.orthonormalized()
	var lateral := basis.transposed()*out
	var direction := lateral+basis.transposed()*near*(.87+search)
	direction.y = 0.
	direction = direction.normalized()
	var s := 1. if lateral.x>=0. else -1.
	match String(prop.name):
		"Herramientas":
			var crossbar := Vector3.RIGHT*.139
			var center := Vector3.UP*.486
			var handle := _tube(prop,center-crossbar,center+crossbar,.031)
			var at := prop.to_global(center+Vector3.RIGHT*s*.091+Vector3.UP*.031)
			var hand := _contact(at,weight,"handle",basis.x,-basis.y,handle)
			hand.obstacles = [Solid.box(prop.global_transform.translated_local(Vector3.UP*.3555),Vector3(.788,.0711,.459))]
			return hand
		"Camping":
			# Los dedos se apoyan sobre la colchoneta enrollada, por fuera de las dos correas.
			var roll := _tube(prop,Vector3(-.162,.241,0),Vector3(.177,.241,0),.091)
			var at := prop.to_global(Vector3(s*.153,.332,0))
			return _contact(at,weight,"hold",basis.x,-basis.y,roll)
		"Bici":
			var a := Vector3(-.151,.605,0)
			var b := Vector3(.309,.672,0)
			var t := .47+s*.39
			if absf(lateral.x)<.5:
				# De frente se toman los puños, de costado el caño superior.
				a = Vector3(.316,.84,signf(lateral.z)*.156)
				b = Vector3(.286,.857,signf(lateral.z)*.249)
				t = .5
			return _contact(prop.to_global(a.lerp(b,t)),weight,"handle",basis*(b-a),-basis.y,_tube(prop,a,b,.022))
		"Canasto":
			var center := direction*Vector3(.345,0,.243)+Vector3.UP*.343
			var tangent := Vector3(.345*direction.z,0,-.243*direction.x).normalized()
			var rim := _tube(prop,center-tangent*.054,center+tangent*.054,.026)
			return _contact(prop.to_global(center),weight,"ledge",basis*tangent,basis*Vector3.UP.cross(tangent),rim)
		"Vajilla":
			# Sección de la pila de platos en el borde que toca cada mano.
			var tangent := Vector3.UP.cross(direction)
			var edge := Transform3D(Basis(tangent,Vector3.UP,direction),direction*.184+Vector3.UP*.09)
			var plates := Solid.box(prop.global_transform*edge,Vector3(.147,.105,.086))
			var at := prop.to_global(direction*.227+Vector3.UP*.089)
			return _contact(at,weight,"support",basis*tangent,-(basis*direction),plates)
	return _loot_box(prop,out,near,weight,search)


static func pack(t: ThiefNovato, cfg: Dictionary) -> void:
	var p := t._stealing/t.PACK_SECONDS
	var side := -t.visual_root.global_basis.x
	var normal := t.visual_root.global_basis.z
	var lift := smoothstep(.8,1.,p)
	var prop := _prop(t)
	var jewel := prop != null and prop.name==&"Joyero"
	# Si retoma la tarea a mitad de movimiento, apoyar ambas manos
	# en los laterales antes de despegar el joyero del banco.
	if jewel:
		lift *= smoothstep(2.85,3.65,t._work_phase)
	if prop and lift>0.:
		_lift_loot(t,prop,lift)
	var grips := {}
	for arm in ["Left","Right"]:
		var s := 1. if arm=="Left" else -1.
		var offset := .018 if s<0. and not (jewel and t.enemy_id=="chorro_fuerte") else 0.
		var reach := smoothstep(.01+offset,.08+offset,p)
		if prop:
			var search := .21*s*sin(t._work_phase*.66)*(1.-lift)
			if jewel:
				reach *= smoothstep(.40,2.85,t._work_phase)
				search *= .16
			grips[arm] = _loot_contact(prop,side*s,normal,reach,search)
			grips[arm].wrap = true
		else:
			var point := t.loot.global_position+Vector3.UP*.23+side*s*.145
			grips[arm] = _contact(point,reach,"box",Vector3.UP,-side*s)
	cfg.look_ahead = 1.
	cfg.head_pitch_add = .39-.16*lift
	var low := 1.-smoothstep(.24,.73,float(grips.Left.target.y)-t.global_position.y)
	cfg.spine_lean_add = lerpf(.24+.45*low,.01,lift)
	if jewel:
		# El clip agachado ya curva la espalda. Enderezar el pecho antes del
		# alzado y dejar el espejo libre incluso con visera o sombrero.
		cfg.brace_lid = smoothstep(0.,1.2,t._work_phase)
		cfg.spine_lean_add = lerpf(-.62,-.68,smoothstep(.05,.50,lift))
		cfg.head_pitch_add = lerpf(.25,.18,lift)
		# La derecha queda en el lateral más alejado para esta orientación.
		# Ajustar el apoyo en el espacio de la caja, no en ejes del escenario.
		match t.enemy_id:
			"chorro_fuerte":
				cfg.spine_lean_add -= .075
				grips.Right.target += prop.global_basis*Vector3(0.,-.010,-.006)
			"chorro_acrobata":
				var transfer := smoothstep(.56,.9,lift)
				cfg.spine_lean_add += .16*transfer
				grips.Right.target -= prop.global_basis.y*(.033*transfer)
			"chorro_jefe":
				grips.Right.target += prop.global_basis.y*.022
	_hands(t,cfg,grips)


static func sack(t: ThiefNovato, cfg: Dictionary, delta: float, walking: bool) -> void:
	# Mantener la lazada dentro del alcance de cada brazo al pasar la bolsa al hombro.
	t._sack_lift = minf(1.,t._sack_lift+delta/.69)
	var p := smoothstep(.0,1.,t._sack_lift)
	var sway := sin(t._step_phase)*.043
	var height: float = t.collision_shape.shape.height
	var arc := Vector3(-.185,.31,-.035)
	var turn := PI
	var short_reach := t.enemy_id=="chorro_novato" and t.model_variant_index%2==1
	if short_reach:
		arc = Vector3(-.115,.275,.02)
		turn -= .23
	elif t.enemy_id=="chorro_fiambre":
		arc.x = -.115
		turn -= .30
	elif t.enemy_id=="chorro_fuerte":
		arc = Vector3(-.185,.25,.025)
		turn += .12
	var rest := Vector3(-.27+sway,height*.62+.019*absf(sway/.043),.31)
	t._bag.position = sack_start(t).lerp(rest,p)+arc*sin(PI*p)
	t._bag.rotation = Vector3(-1.01*p,sway,(.12+sway)*p)
	t._bag.rotate_object_local(Vector3.UP,turn)
	t._bag.scale = Vector3.ONE*lerpf(.47,1.,smoothstep(0.,.36,p))
	if walking:
		# La derecha acompaña el fondo sólo al alzar. La izquierda conserva el nudo.
		var axis := t._bag.global_basis.orthonormalized()
		# Tramo exterior de la lazada elíptica de Bolsa en muebles_blender.py.
		# El cuello ancho y las tres vueltas de cuerda bloquean la mano.
		var knot := t._bag.to_global(Vector3(.195,.279,.036))
		var loop := _tube(t._bag,Vector3(.194,.257,.036),Vector3(.194,.301,.036),.011)
		var neck := _tube(t._bag,Vector3.UP*.269,Vector3.UP*.314,.115)
		var grips := {"Left":_contact(knot,1.,"rope",axis.y,-axis.x,loop)}
		grips.Left.wrap = true
		grips.Left.obstacles = [neck]
		var brace := 1.-smoothstep(.04,.31,p)
		if brace > .0:
			var body := Solid.ball(t._bag.to_global(Vector3.DOWN*.088),t._bag.global_basis.y.length()*.284)
			var at := t._bag.to_global(Vector3(-.242,-.051,-.145) if short_reach or t.enemy_id=="chorro_fuerte" else Vector3(-.264,-.13,-.096))
			grips.Right = _contact(at,brace,"support",axis.y,-body.normal(at),body)
		_hands(t,cfg,grips)
		cfg.spine_lean_add = .132


static func patrol(t: ThiefNovato, cfg: Dictionary, hs: float) -> void:
	var time := t._gesture_time
	var check_side := sin(time*2.25) * smoothstep(.1,.8,sin(time*1.2))
	var step := sin(t._step_phase)*smoothstep(.05,1.7,hs)
	cfg.guarding = 1.
	cfg.head_yaw_add = .16*check_side
	cfg.spine_lean_add = .064
	match t.enemy_id:
		"chorro_novato":
			if t.model_variant_index % 2 == 0:
				cfg.head_yaw_add = .44*check_side+.07*step
				cfg.head_pitch_add = .05+.075*absf(step)
			else:
				cfg.head_pitch_add = -.095
				cfg.spine_lean_add = .18
		"chorro_acrobata":
			cfg.spine_lean_add = .23
			cfg.head_pitch_add = -.08
		"chorro_cerebro":
			cfg.head_pitch_add = .116+.08*sin(time*2.6)
			cfg.head_yaw_add = .36*sin(time*2.1)
		"chorro_fiambre":
			cfg.head_pitch_add = .20
			cfg.head_yaw_add = .34*check_side
		"chorro_fuerte":
			cfg.spine_lean_add = .115
			cfg.head_pitch_add = -.08
		"chorro_jefe":
			cfg.spine_lean_add = -.04
			cfg.head_pitch_add = -.08
			cfg.head_yaw_add = .19*signf(check_side)*smoothstep(.01,.25,absf(check_side))
	if t.state == ThiefNovato.State.INVESTIGATE and hs < .15:
		cfg.head_yaw_add = .55*sin(time*3.1)
		cfg.head_pitch_add = .12


static func _net_grip(net: Net, dir: Vector3, pull: float, weight: float) -> Dictionary:
	# Seguir siempre la misma cuerda de la red simulada. Buscar la más
	# cercana a la mano cada cuadro haría saltar los dedos de nudo en nudo.
	var local := net.global_basis.orthonormalized().transposed()*dir
	# Los nudos de las filas impares están corridos medio paso angular.
	var j := roundi(atan2(local.z,local.x)*Net.N/TAU-.25)
	var i := Net.N*(Net.ROWS-3)+posmod(j,Net.N)
	var low := net.to_global(net.points[i])
	var high := net.to_global(net.points[i+Net.N])
	var at := low.lerp(high,.71+.13*pull)-dir*.011
	return _contact(at,weight,"rope",high-low,dir,Solid.capsule(low,high,.011))


static func skull_for(t: ThiefNovato, frame: Transform3D) -> Solid:
	# Usar los ojos y la boca de las propias muecas como referencia. El hueso
	# de la cabeza nace cerca de la mandíbula y no en el centro de la cara.
	var profile: Array = t._face.PROFILE[t._face.id]
	var radius: float = HEAD_RADIUS[t._face.id]
	var y := lerpf(profile[2],profile[4],.31)
	var center := frame*Vector3(profile[0],y,profile[6]-radius)
	return Solid.ball(center,radius*frame.basis.x.length())


static func _face_contact(t: ThiefNovato, s: float, weight: float) -> Dictionary:
	var sk := t._skeleton
	var idx: int = t._bone_indices.Head
	var pose := sk.global_transform*sk.get_bone_global_pose(idx)
	var frame := pose*sk.get_bone_global_rest(idx).affine_inverse()
	var basis := frame.basis.orthonormalized()
	var profile: Array = t._face.PROFILE[t._face.id]
	var skull := skull_for(t,frame)
	var center := skull.pose.origin
	var radial := basis.x*s
	if t._toy_reaction == "harina":
		var wipe := sin(t._hop_elapsed*7.8+s)
		radial = (basis.z+basis.x*s*(.54+.33*wipe)+basis.y*(.44+.23*wipe)).normalized()
	elif t._toy_reaction == "auto_rc":
		var phase := Foam.hand_time(t._hop_elapsed,s)
		var inner := .52 if t.enemy_id in ["chorro_fuerte","chorro_jefe"] else .39
		var angle := lerpf(inner,1.01,Foam.sweep(phase))
		var height := .26-.59*smoothstep(.87,1.14,phase)
		radial = (basis.z*cos(angle)+basis.x*s*sin(angle)+basis.y*height).normalized()
	elif t._toy_reaction in ["balde","manguera"]:
		# De la esquina interior del ojo hacia la sien y la mejilla. Cada
		# mano barre su propio lado aun cuando se sacude la cabeza.
		var wipe := .5-.5*cos((t._hop_elapsed-.81)*8.9+s*.65)
		var eye := Vector3(profile[0]+s*profile[1]*(.98+.87*wipe),profile[2]+.006-.019*wipe,profile[6])
		radial = center.direction_to(frame*eye)
	elif t._toy_reaction == "gas":
		var mouth := frame*Vector3(profile[0],profile[4],profile[6])
		radial = center.direction_to(mouth)
	var at := center+radial*skull.radius
	var grip := _contact(at,weight,"support",basis.y,-radial,skull)
	if t._toy_reaction=="harina":
		grip.axis = (basis.y+basis.x*s*.07).normalized()
	grip.follow_bone = "Head"
	grip.follow_offset = at-pose.origin
	if t._toy_reaction in ["alarma","ruido"]:
		grip.ear_center = pose.affine_inverse()*center
		grip.ear_tilt = EAR_TILT[t._face.id]
	return grip


static func react(t: ThiefNovato, cfg: Dictionary) -> void:
	var time := t._hop_elapsed
	var raise_time := .22 if t._toy_reaction in ["alarma","ruido"] else .12
	# Darle espacio al ala del sombrero antes de apoyar las palmas.
	if t.enemy_id=="chorro_jefe" and t._toy_reaction in ["alarma","ruido"]:
		raise_time = .26
	var weight := smoothstep(0.,raise_time,time)*float(cfg.reaction_weight)
	var front := -t.visual_root.global_basis.z
	var grips := {}
	for arm in ["Left","Right"]:
		var s := 1. if arm=="Left" else -1.
		var out := -t.visual_root.global_basis.x*s
		var grip := {"grip":"open","weight":weight}
		match t._toy_reaction:
			"auto_rc":
				var phase := Foam.hand_time(time,s)
				var wipe := smoothstep(.13,.49,phase)*(1.-smoothstep(1.49,1.82,phase))
				if wipe > 0. and HEAD_RADIUS.has(t._face.id) and t._bone_indices.has("Head"):
					grip = _face_contact(t,s,weight*wipe)
			"manguera":
				# Primero busca el equilibrio. Sólo cuando baja el pie se
				# enjuaga la cara con una mano y luego con la otra.
				var phase := time+.18*s
				var wipe := smoothstep(1.19,1.61,phase)*(1.-smoothstep(2.19,2.61,phase))
				if wipe > 0. and HEAD_RADIUS.has(t._face.id) and t._bone_indices.has("Head"):
					grip = _face_contact(t,s,weight*wipe)
			"balde":
				var phase := time+.065*s
				var wipe := smoothstep(.49,.86,phase)*(1.-smoothstep(1.88,2.2,phase))
				if wipe > 0. and HEAD_RADIUS.has(t._face.id) and t._bone_indices.has("Head"):
					grip = _face_contact(t,s,weight*wipe)
				else:
					# Levanta los brazos del susto, después escurre los guantes.
					var flinch := 1.-smoothstep(.19,.49,phase)
					var flick := smoothstep(2.2,2.39,phase)*(1.-smoothstep(2.66,3.06,phase))
					var height: float = t.collision_shape.shape.height
					var lift := .51+.24*flinch+.067*flick*sin(phase*20.)
					var pos := t.global_position+Vector3.UP*(height*lift)+out*(.42+.13*flinch)+front*.28
					grip = _contact(pos,weight*(flinch+flick),"open",out,front)
			"red":
				var net := t._net as Net
				var caught := smoothstep(.23,.46,time)*smoothstep(.38,.54,t._state_timer)
				if net and not net.dropped and caught>0.:
					var pull := sin(time*7.4+s*.85)
					grip = _net_grip(net,(front+out*.56).normalized(),pull,weight*caught)
			"alarma","ruido","harina","gas":
				# La alarma tapa ambos oídos, el ruido sólo uno. La otra
				# mano aparta el humo mientras se cubre la boca.
				var free := s<0. and t._toy_reaction in ["ruido","gas"]
				if not free and HEAD_RADIUS.has(t._face.id) and t._bone_indices.has("Head"):
					grip = _face_contact(t,s,weight)
			"escape","silla":
				if time > .38:
					grip = {"grip":"fist","weight":weight*smoothstep(.38,.72,time)}
		grips[arm] = grip
	_hands(t,cfg,grips)


static func slice_prop() -> Node3D:
	var slice := Node3D.new()
	slice.name = "Fiambre"
	for i in 2:
		var disk := CylinderMesh.new()
		disk.top_radius = .087-.009*i
		disk.bottom_radius = disk.top_radius
		disk.height = .014+.002*i
		disk.radial_segments = 16
		disk.rings = 1
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#e6a983") if i == 0 else Color("#b93731")
		disk.material = mat
		var piece := MeshInstance3D.new()
		piece.mesh = disk
		slice.add_child(piece)
	return slice


static func toss(t: ThiefNovato, cfg: Dictionary, delta: float) -> void:
	# Saca la feta con la mano libre. El brazo no interrumpe el paso ni mueve la luz.
	t._toss_time += delta
	var time := t._toss_time
	if time < .26:
		if not t._holds_torch() or t._has_loot:
			t._slice.queue_free()
			return
		var sweep := smoothstep(.07,.26,time)
		var hand := Vector3(-.31,.77,.035).lerp(Vector3(-.34,1.02,-.49),sweep)
		t._slice.scale = Vector3.ONE*maxf(.01,smoothstep(.025,.15,time))
		t._slice.rotation = Vector3(PI*.47,t.visual_root.rotation.y,0.)
		t._release_point = t.visual_root.to_global(hand)
		t._slice.global_position = t._release_point
		var edge := t._slice.to_global(Vector3(-.050,0,0))
		var axis := t._slice.global_basis.orthonormalized()
		var disk := Solid.box(t._slice.global_transform.translated_local(Vector3.LEFT*.021),Vector3(.132,.016,.114))
		_hands(t,cfg,{"Left":_contact(edge,smoothstep(0.,.11,time),"pinch",axis.z,axis.y,disk)})
	elif time < 2.6:
		var p := clampf((time-.26)/.63,0.,1.)
		if p < .34 and t._holds_torch() and not t._has_loot:
			var at := t.visual_root.to_global(Vector3(-.404,1.02,-.49-.18*p))
			_hands(t,cfg,{"Left":_contact(at,1.-smoothstep(.0,.34,p),"open",Vector3.UP,-t.visual_root.global_basis.z)})
		var pos := t._release_point.lerp(t._bait_point+Vector3.UP*.022,p)
		pos.y += .5*9.8*.63*.63*p*(1.-p)
		t._slice.global_position = pos
		t._slice.rotation.x = PI*lerpf(.47,2.,p)
		t._slice.scale = Vector3.ONE*maxf(.01,1.-smoothstep(2.23,2.6,time))
	else:
		t._slice.queue_free()
