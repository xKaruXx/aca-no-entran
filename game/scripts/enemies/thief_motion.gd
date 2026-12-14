extends RefCounted
## Los contactos se calculan en el mundo a partir de la pose actual del objeto.
const Net := preload("res://scripts/traps/elastic_net.gd")
const SACK_START := Vector3(-.064,.58,-.395)


static func _contact(point: Vector3, weight: float, grip: String, axis: Vector3, normal: Vector3) -> Dictionary:
	return {"target":point,"weight":weight,"grip":grip,"axis":axis,"normal":normal}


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
	_hands(t,cfg,gate.hand_contacts(t,p,"breach"))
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
	var target := twin.global_position + Vector3.UP*.61
	if twin._skeleton and twin._bone_indices.has("Spine2"):
		target = twin._skeleton.to_global(twin._skeleton.get_bone_global_pose(twin._bone_indices.Spine2).origin)
	var reach := smoothstep(.01,.16,t._lift_elapsed)
	var scoop := 1.-smoothstep(.15,.49,t._lift_elapsed)
	cfg.spine_lean_add = .09 + .17*scoop
	cfg.head_pitch_add = .10 + .17*scoop
	# Tomar por los costados debajo de los brazos, con los pulgares hacia arriba.
	var grips := {}
	for arm in ["Left","Right"]:
		var out := side if arm == "Left" else -side
		var at := target+normal*.083+out*.15-Vector3.UP*.037
		grips[arm] = _contact(at,reach,"box",Vector3.UP,-out)
	if t._seating and is_instance_valid(twin._seat):
		var p := t._seat_progress
		var bind := smoothstep(.29,.51,p)
		var wrap := smoothstep(.43,.98,p)*3.
		cfg.spine_lean_add = .17+.04*bind*sin(wrap*TAU)
		cfg.head_pitch_add = .22
		# Cada vuelta sube desde el suelo. Las manos ajustan el último lazo que
		# llegó al asiento y pasan al siguiente sólo cuando éste alcanza el torso.
		var loops := twin._seat._loops
		var ring := loops[0]
		for loop in loops:
			if loop.position.y > ring.position.y:
				ring = loop
		var radius := ((ring.mesh as TorusMesh).inner_radius+(ring.mesh as TorusMesh).outer_radius)*.5
		var plane := twin._seat.global_basis.orthonormalized().transposed()
		for arm in grips:
			var s := 1. if arm == "Left" else -1.
			var angle := s*(.65-.30*sin(wrap*TAU+s*.42))
			var radial := normal*cos(angle)+side*sin(angle)
			var tangent := side*cos(angle)-normal*sin(angle)
			var at := ring.to_global(plane*radial*radius)
			at.y = maxf(at.y,twin._seat.global_position.y+.405)
			var hand: Dictionary = grips[arm]
			hand.target = hand.target.lerp(at,bind)
			hand.weight *= 1.-smoothstep(.90,1.,p)
			if bind > .5:
				hand.grip = "rope"
				hand.axis = ring.global_basis*(plane*tangent)
				hand.normal = -radial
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
			"Herramientas","Camping","Bici": return .42
			"Consola","Canasto","AutoRC": return .475
	return .565


static func pack_crouch(t: ThiefNovato) -> float:
	var prop := _prop(t)
	var target := prop.to_global(prop.get_aabb().get_center()) if prop else t.loot.global_position
	var low := 1.-smoothstep(.24,.78,target.y-t.global_position.y)
	return lerpf(.61+.39*low,.44,smoothstep(.8,1.,t._stealing/t.PACK_SECONDS))


static func restore_loot(t: ThiefNovato) -> void:
	if is_instance_valid(t._lifted_prop):
		t._lifted_prop.transform = t._prop_rest
	t._lifted_prop = null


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
	var into_bag := t.visual_root.to_global(SACK_START+Vector3.UP*.045)
	var path := (start*center).lerp(into_bag,lift)+Vector3.UP*(.16*sin(PI*lift))
	var size := bounds.size*start.basis.get_scale()
	var width := size[size.max_axis_index()]
	var fold := lerpf(1.,minf(1.,.28/maxf(.01,width)),smoothstep(.68,1.,lift))
	var orient := start.basis.rotated(t.visual_root.global_basis.x.normalized(),-.18*sin(PI*lift))*fold
	prop.global_transform = Transform3D(orient,path-orient*center)


static func _loot_contact(prop: MeshInstance3D, out: Vector3, near: Vector3, weight: float, search: float) -> Dictionary:
	# Anclas locales en las piezas de muebles_blender.py. Elegir el extremo
	# hacia cada hombro también cuando la aproximación es desde un costado.
	var basis := prop.global_basis.orthonormalized()
	var lateral := basis.transposed()*out
	var front := basis.transposed()*near
	var direction := lateral+front*(.87+search)
	var bounds := prop.get_aabb()
	var half := bounds.size*.5
	var axis := Vector3.UP
	var grip := "box"
	var normal := -direction.normalized()
	var point := bounds.get_center()
	var s := 1. if lateral.x>=0. else -1.
	match String(prop.name):
		"Herramientas","Camping":
			var tools := prop.name == &"Herramientas"
			point = Vector3(s*(.091 if tools else .153),.486 if tools else .241,0)
			axis = Vector3.RIGHT
			normal = Vector3.DOWN
			grip = "handle" if tools else "hold"
		"Bici":
			grip = "handle"
			normal = Vector3.DOWN
			if absf(lateral.x) < .5:
				point = Vector3(.303,.846,signf(lateral.z)*.202)
				axis = Vector3.BACK
			else:
				point = Vector3(.064+s*.183,.636+s*.027,0)
				axis = Vector3(1.,.146,0)
		"Vajilla","Canasto":
			var rim := prop.name == &"Canasto"
			point = direction.normalized()*Vector3(.345 if rim else .232,0,.243 if rim else .232)
			point.y = .343 if rim else .092
			axis = Vector3.UP.cross(normal)
			grip = "ledge" if rim else "support"
		_:
			# Buscar el borde próximo de la caja, no el centro del volumen.
			match String(prop.name):
				"Joyero":
					point = Vector3(0,.132,0)
					half.z = .162
				"AutoRC":
					point = Vector3(0,.292,-.021)
					half = Vector3(.141,0,.168)
				"Cafetera": point.y = .405
				"Album": half = Vector3(.312,0,.218)
				"Consola": point.y = .204
			point += direction*minf(half.x/maxf(.001,absf(direction.x)),half.z/maxf(.001,absf(direction.z)))
	return _contact(prop.to_global(point),weight,grip,basis*axis,basis*normal)


static func pack(t: ThiefNovato, cfg: Dictionary) -> void:
	var p := t._stealing/t.PACK_SECONDS
	var side := -t.visual_root.global_basis.x
	var normal := t.visual_root.global_basis.z
	var lift := smoothstep(.8,1.,p)
	var prop := _prop(t)
	if prop and lift>0.:
		_lift_loot(t,prop,lift)
	var grips := {}
	for arm in ["Left","Right"]:
		var s := 1. if arm=="Left" else -1.
		var offset := .018 if s<0. else 0.
		var reach := smoothstep(.01+offset,.08+offset,p)
		if prop:
			var search := .21*s*sin(t._work_phase*.66)*(1.-lift)
			grips[arm] = _loot_contact(prop,side*s,normal,reach,search)
		else:
			var point := t.loot.global_position+Vector3.UP*.23+side*s*.145
			grips[arm] = _contact(point,reach,"box",Vector3.UP,-side*s)
	cfg.look_ahead = 1.
	cfg.head_pitch_add = .39-.16*lift
	var low := 1.-smoothstep(.24,.73,float(grips.Left.target.y)-t.global_position.y)
	cfg.spine_lean_add = lerpf(.24+.45*low,.01,lift)
	_hands(t,cfg,grips)


static func sack(t: ThiefNovato, cfg: Dictionary, delta: float, walking: bool) -> void:
	# Delante del cuerpo, por el costado y finalmente sobre el hombro.
	t._sack_lift = minf(1.,t._sack_lift+delta/.69)
	var p := smoothstep(.0,1.,t._sack_lift)
	var sway := sin(t._step_phase)*.043
	var height: float = t.collision_shape.shape.height
	var rest := Vector3(-.285+sway,height*.62+.019*absf(sway/.043),.31)
	t._bag.position = SACK_START.lerp(rest,p)+Vector3(-.383,.22,0)*sin(PI*p)
	t._bag.rotation = Vector3(-1.01*p,sway,(.12+sway)*p)
	t._bag.scale = Vector3.ONE*lerpf(.47,1.,smoothstep(0.,.36,p))
	if walking:
		# La derecha acompaña el fondo sólo al alzar. La izquierda conserva el nudo.
		var axis := t._bag.global_basis.orthonormalized()
		var knot := t._bag.to_global(Vector3(-.063,.295,.012))
		var grips := {"Left":_contact(knot,1.,"rope",axis.y,axis.x)}
		var brace := 1.-smoothstep(.04,.31,p)
		if brace > .0:
			var at := t._bag.to_global(Vector3(.246,-.13,.096))
			grips.Right = _contact(at,brace,"support",axis.y,-axis.x)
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
	var at := low.lerp(high,.71+.13*pull)
	return _contact(at,weight,"rope",high-low,dir)


static func react(t: ThiefNovato, cfg: Dictionary) -> void:
	var time := t._hop_elapsed
	var weight := smoothstep(0.,.12,time)*float(cfg.reaction_weight)
	var front := -t.visual_root.global_basis.z
	var grips := {}
	for arm in ["Left","Right"]:
		var s := 1. if arm=="Left" else -1.
		var out := -t.visual_root.global_basis.x*s
		var grip := {"grip":"open","weight":weight}
		match t._toy_reaction:
			"red":
				var net := t._net as Net
				var caught := smoothstep(.23,.46,time)*smoothstep(.38,.54,t._state_timer)
				if net and not net.dropped and caught>0.:
					var pull := sin(time*7.4+s*.85)
					grip = _net_grip(net,(front+out*.56).normalized(),pull,weight*caught)
			"alarma","ruido","harina","gas":
				# La alarma tapa ambos oídos, el ruido sólo uno. La otra
				# mano aparta el humo mientras se cubre la boca.
				if s < 0. and t._toy_reaction in ["ruido","gas"]:
					grips[arm] = grip
					continue
				var offset := out*.164+Vector3.UP*.096
				var normal := -out
				if t._toy_reaction == "harina":
					var wipe := sin(time*7.8+s)
					offset = front*.182+out*(.089+.043*wipe)+Vector3.UP*(.115+.038*wipe)
					normal = -front
				elif t._toy_reaction == "gas":
					offset = front*.172+Vector3.UP*.012
					normal = -front
				var height: float = t.collision_shape.shape.height
				offset *= height/1.72
				var head := t._skeleton.get_bone_global_pose(t._bone_indices.Head).origin
				grip = _contact(t._skeleton.to_global(head)+offset,weight,"support",Vector3.UP,normal)
				grip.follow_bone = "Head"
				grip.follow_offset = offset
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
		t._slice.scale = Vector3.ONE*maxf(.01,smoothstep(.07,.19,time))
		t._slice.rotation = Vector3(PI*.45,t.visual_root.rotation.y,0.)
		t._release_point = t.visual_root.to_global(hand)
		t._slice.global_position = t._release_point
		var edge := t._slice.to_global(Vector3(-.064,0,0))
		var axis := t._slice.global_basis.orthonormalized()
		_hands(t,cfg,{"Left":_contact(edge,smoothstep(0.,.11,time),"pinch",axis.z,axis.y)})
	elif time < 2.6:
		var p := clampf((time-.26)/.63,0.,1.)
		if p < .34 and t._holds_torch() and not t._has_loot:
			var at := t.visual_root.to_global(Vector3(-.404,1.02,-.49-.18*p))
			_hands(t,cfg,{"Left":_contact(at,1.-smoothstep(.0,.34,p),"open",Vector3.UP,-t.visual_root.global_basis.z)})
		var pos := t._release_point.lerp(t._bait_point+Vector3.UP*.022,p)
		pos.y += .5*9.8*.63*.63*p*(1.-p)
		t._slice.global_position = pos
		t._slice.rotation.x = PI*lerpf(.45,2.,p)
		t._slice.scale = Vector3.ONE*maxf(.01,1.-smoothstep(2.23,2.6,time))
	else:
		t._slice.queue_free()
