extends RefCounted
## Cada contacto sigue la pieza ya animada por update_use. Las dimensiones
## locales son las de los modelos de design/muebles_blender.py.
const Solid := preload("res://scripts/characters/grip_solid.gd")


static func _touch(point: Vector3, grip: String, weight: float, axis: Vector3, solid: Solid, normal := Vector3.ZERO, obstacles := []) -> Dictionary:
	return {"target":point,"grip":grip,"weight":weight,"axis":axis,"normal":normal,"solid":solid,"obstacles":obstacles}


static func _bar(pose: Transform3D, a: Vector3, b: Vector3, radius: float) -> Solid:
	return Solid.capsule(pose*a,pose*b,radius*pose.basis.y.length())


static func apply(actor: BaseCharacter, cfg: Dictionary, p: float, chair: Node3D) -> void:
	var item := actor._busy_item
	if not (actor.is_busy or actor.is_carrying_chair or actor._seat or actor.hide_motion or actor.is_hyperfocused):
		return
	var facing := actor.visual_root.global_basis.orthonormalized()
	if is_instance_valid(actor._cell_pouch):
		var pouch := actor._cell_pouch
		var handle: Vector3 = pouch.handle()
		var x := pouch.global_basis.x.normalized()
		var strap := Solid.capsule(handle - x * .03, handle + x * .03, .007)
		var weight := smoothstep(.105, .369, p) * (1. - smoothstep(.9, .989, p))
		var grab := _touch(handle, "pinch", weight, x, strap)
		grab.precision = true
		cfg.contacts = {"Right": grab}
	elif actor.is_hyperfocused and is_instance_valid(actor._manual):
		var reading := smoothstep(.24,.33,actor._manual.progress)*(1.-smoothstep(.82,.90,actor._manual.progress))
		cfg.look_ahead = 1.-reading
		cfg.hyperfocus_blend *= reading
		cfg.contacts = actor._manual.hand_contacts(actor)
	elif actor.is_hyperfocused and actor._notebook_prop:
		_sketch(actor,cfg)
	elif actor.hide_motion and actor.hide_motion.crawl>.01:
		var motion: Variant = actor.hide_motion
		var contacts := {}
		var step := clampf(actor.velocity.length()/1.0,0.,1.) if motion.moving else 0.
		var ground := Solid.box(Transform3D(Basis.IDENTITY,actor.global_position+Vector3.DOWN*.04),Vector3(1.6,.08,1.6))
		for side in ["Left","Right"]:
			var s := 1. if side=="Right" else -1.
			var phase: float = motion.stride+(PI if s<0. else 0.)
			var lift := pow(maxf(0.,sin(phase)),2.)*.076*step
			var advance := -.154*cos(phase)*step*(1. if motion.entering else -1.)
			var at := actor.visual_root.to_global(Vector3(.157*s,.025+lift,-.367-advance))
			contacts[side] = _touch(at,"support",smoothstep(.31,1.,motion.crawl),facing.x,ground,Vector3.DOWN)
		cfg.contacts = contacts
	elif actor._seat and actor._sitting_down:
		var seat := actor._seat
		var tied := smoothstep(.28,.4,seat._loops[0].position.y) if seat._loops[0].visible else 0.
		cfg.contacts = {
			"Left":_rope(seat,seat.to_global(Vector3(-.061,.363,.014)),"hold",tied),
			"Right":_rope(seat,seat.to_global(Vector3(.062,.343,-.008)),"hold",tied)
		}
	elif chair and cfg.chair_weight>.001:
		cfg.contacts = {
			"Left":_chair_edge(chair.global_transform,facing,-1.,cfg.chair_weight),
			"Right":_chair_edge(chair.global_transform,facing,1.,cfg.chair_weight)
		}
	elif actor._rescue_target and actor._rescue_target._seat:
		var seat := actor._rescue_target._seat
		# Una mano sujeta la vuelta todavía tensa, la otra afloja y tira.
		var left := smoothstep(.13,.31,p)*(1.-smoothstep(.74,.87,p))
		var right := smoothstep(.18,.355,p)*(1.-smoothstep(.77,.90,p))
		var t := seat.turns_loose()
		var center := seat.to_global(Vector3(0,.406+.043*maxf(2.-t,0.),.2))
		var near := center.direction_to(Vector3(actor.global_position.x,center.y,actor.global_position.z))
		var pull := sin(PI*t)*sin(PI*t)
		cfg.contacts = {
			"Left":_rope(seat,center+near*.18-facing.x*.062,"rope",left),
			"Right":_rope(seat,center+near*.21+facing.x*(.046+.047*pull)+Vector3.UP*.027*pull,"pinch",right)
		}
		seat.follow_hand(cfg.contacts.Right)
	elif item is InteractiveBackpack and item._visual:
		var bag := item._visual.get_node_or_null("StyledVisual/Mochila") as Node3D
		cfg.contacts = _bag((bag if bag else item._visual).global_transform,p)
	elif item and item.is_in_group("hose_controls"):
		# La izquierda estabiliza el poste antes de cerrar la derecha sobre el pasador.
		var axis := item.global_basis.x
		# Agarrar la parte libre del pasador, dejando el nudillo
		# fuera del aro cuando gira el volante de la canilla.
		var at: Vector3 = item.grip_position()+axis*.009
		var pin := Solid.capsule(at-axis*.037,at+axis*.037,.019)
		var rest: Vector3 = item.brace_position()
		var near := 1.-smoothstep(.08,.32,actor.global_position.distance_to(item.use_stance()))
		var steady := near*smoothstep(.08,.27,p)*(1.-smoothstep(.88,.99,p))
		var turn := near*smoothstep(.14,.33,p)*(1.-smoothstep(.84,.965,p))
		cfg.contacts = {
			"Right":_touch(at,"hold",turn,axis,pin),
			"Left":_touch(rest,"support",steady,item.global_basis.z,Solid.ball(rest,.044),-axis)
		}
		cfg.contacts.Right.precision = true
		cfg.spine_lean_add = .047*steady + .045*turn*sin(TAU*smoothstep(.33,.84,p))
	elif item and item.is_in_group("shadow_controls"):
		var at: Vector3 = item.grip_position()
		var axis: Vector3 = item._lever.global_basis.x
		var near := 1.-smoothstep(.06,.27,actor.global_position.distance_to(item.use_stance()))
		var turn := near*smoothstep(.1,.30,p)*(1.-smoothstep(.84,.985,p))
		var rest: Vector3 = item.brace_position()
		var pin := Solid.capsule(at-axis*.072,at+axis*.072,.021)
		cfg.contacts = {
			"Right":_touch(at,"hold",turn,axis,pin),
			"Left":_touch(rest,"support",turn,item.global_basis.x,Solid.ball(rest,.044),-item.global_basis.z)
		}
		cfg.contacts.Right.precision = true
		cfg.spine_lean_add = turn*(.095 if item.voice else .052)
	elif item and item.is_in_group("bucket_controls"):
		var axis := item.global_basis.x
		var at: Vector3 = item.grip_position()
		var bar := Solid.capsule(at - axis * .083, at + axis * .083, .019)
		var reach := smoothstep(.09, .33, p) * (1. - smoothstep(.81, .992, p))
		var rest: Vector3 = item.brace_position()
		cfg.contacts = {
			"Right": _touch(at, "hold", reach, axis, bar),
			"Left": _touch(rest, "support", reach, axis, Solid.ball(rest, .046), -item.global_basis.z)
		}
		cfg.contacts.Right.precision = true
	elif item is InteractiveRadio and item.dial:
		var dial: Transform3D = item.dial.global_transform
		# Perilla de 4 cm de profundidad, con el indicador girando sobre Z.
		var knob := Solid.ball(dial*Vector3(0,0,.001),.041*dial.basis.x.length())
		cfg.contacts = {"Right":_touch(item.grip_position(),"pinch",cfg.take_reach,dial.basis.y,knob,-dial.basis.z)}
		cfg.contacts.Right.precision = true
	elif item is InteractiveContainer and item.lid:
		cfg.contacts = {"Left":_lid(item,cfg.lid_reach,p)}
		if item._sample_owner and item._case.visible and cfg.take_reach>.001:
			var tin := Solid.box(item._case.global_transform,item.SampleCase.SIZE)
			var right := tin.pose.basis.x*signf(facing.x.dot(tin.pose.basis.x))
			var at := tin.pose.origin+right*tin.half.x+facing.z*tin.half.z*.33
			cfg.contacts.Right = _touch(at,"carry",cfg.take_reach,Vector3.UP,tin,right)
		elif item.stash.visible and cfg.take_reach>.001:
			cfg.contacts.Right = _stash(item,cfg.take_reach,facing)
	elif item is InteractiveSnack and item._held:
		cfg.contacts = {"Right":_snack(item,cfg.take_reach)}
	elif (item is InteractiveBattery or item is InteractiveTiimoItem) and item.pieces._held:
		cfg.contacts = _pickup(item,p,facing)


static func _chair_edge(pose: Transform3D, facing: Basis, side: float, weight: float) -> Dictionary:
	# El borde de Silla es una superelipse (potencia .58). Buscar la tangente
	# en la esquina más próxima a la mano, incluso con la silla girada.
	var v := pose.basis.inverse()*(facing.x*side+facing.z*.873)
	var n := 2./.58
	v /= pow(pow(absf(v.x),n)+pow(absf(v.z),n),1./n)
	var out := Vector3(signf(v.x)*pow(absf(v.x),n-1.),0.,signf(v.z)*pow(absf(v.z),n-1.)).normalized()
	var along := out.cross(Vector3.UP)
	var edge := Vector3(v.x*.25,-.023,v.z*.252)
	var center := edge-out*.033
	var wood := _bar(pose,center-along*.047,center+along*.047,.033)
	var cushion := Solid.box(pose.translated_local(Vector3.UP*.031),Vector3(.411,.098,.403))
	var grab := _touch(pose*edge,"ledge",weight,pose.basis*along,wood,-(pose.basis*out),[cushion])
	grab.wrap = true
	grab.rim = true
	return grab


static func _rope(seat: Node3D, point: Vector3, grip: String, weight: float) -> Dictionary:
	# La escala de los aros varía al desatar. Proyectar sobre la vuelta
	# visible más próxima en su espacio local, conservando su inclinación.
	var best := INF
	var hand := {"weight":0.}
	for loop: MeshInstance3D in seat._loops:
		if not loop.visible:
			continue
		var ring := loop.mesh as TorusMesh
		var local := loop.to_local(point)
		local.y = 0.
		var radial := local.normalized()
		var at := radial*((ring.inner_radius+ring.outer_radius)*.5)
		var center := loop.to_global(at)
		var d := point.distance_squared_to(center)
		if d>=best:
			continue
		best = d
		var along := radial.cross(Vector3.UP)*.044
		var cord := _bar(loop.global_transform,at-along,at+along,(ring.outer_radius-ring.inner_radius)*.5)
		hand = _touch(center,grip,weight,loop.global_basis*along.normalized(),cord)
	return hand


static func _bag(pose: Transform3D, p: float) -> Dictionary:
	# Del arco superior a la correa de la espalda. Soltar entre ambos para
	# que los dedos no atraviesen la tela al cambiar de agarre.
	var arc := smoothstep(.596,.753,p)
	var upper := arc<.5
	var a := Vector3(-.03,.274,0) if upper else Vector3(.152,.08,-.16)
	var b := Vector3(.03,.274,0) if upper else Vector3(.15,-.111,-.157)
	var strap := _bar(pose,a,b,.016 if upper else .022)
	# A medida que sube, los nudillos ruedan hacia el lado exterior del asa.
	var top := Vector3(.009,.284,.006).lerp(Vector3(.009,.291,.018),smoothstep(.36,.5,p))
	var handle := pose*top.lerp(Vector3(.152,.054,-.16),arc)
	var body := Solid.box(pose,Vector3(.367,.444,.222))
	# Al entrar el hombro en la correa, soltar antes de que la tira
	# pase a la espalda. Seguirla por detrás llevaría la mano al pecho.
	var right := smoothstep(.035,.241,p)*(1.-smoothstep(.792,.849,p))*(1.-sin(PI*arc))
	return {
		"Right":_touch(handle,"handle",right,pose.basis*(b-a).normalized(),strap,-pose.basis.y if upper else pose.basis.z,[body]),
		"Left":_touch(pose*Vector3(-.181,-.055,.05),"box",smoothstep(.13,.32,p)*(1.-smoothstep(.51,.68,p)),pose.basis.y,body,pose.basis.x)
	}


static func _lid(item: InteractiveContainer, weight: float, p: float) -> Dictionary:
	var pose := item.lid.global_transform
	var axis := pose.basis.x
	var bar: Solid
	var panel: Solid
	var point := item.grip_position()
	if item.drawer:
		var size := (item.lid as MeshInstance3D).get_aabb().size
		panel = Solid.box(pose,Vector3(size.x,size.y,.079))
		if size.x>1.:
			# Cajón del carro de herramientas, barra recta de acero.
			bar = Solid.box(pose.translated_local(Vector3(0,.014,.059)),Vector3(.886,.034,.061))
		else:
			# Segmento izquierdo del asa curva de latón.
			bar = _bar(pose,Vector3(-.079,.008,.069),Vector3(-.014,-.018,.086),.012)
			point = pose*Vector3(-.052,-.009,.08)
	elif item.slider:
		axis = pose.basis.y
		bar = _bar(pose,Vector3(.141,.065,.103),Vector3(.141,-.065,.103),.017)
		panel = Solid.box(pose,Vector3(.456,.614,.074))
	else:
		# Empujar por debajo del labio y dejar que la tapa termine el giro.
		# El asa central se aleja más de 80 cm al levantarla.
		panel = Solid.box(pose.translated_local(Vector3(0,0,.265)),Vector3(.76,.092,.535))
		var press := smoothstep(.01,.175,p)*(1.-smoothstep(.35,.99,absf(item.lid.rotation.x)))
		return _touch(pose*Vector3(-.126,-.038,.53),"ledge",press,axis,panel,pose.basis.y)
	return _touch(point,"handle",weight,axis,bar,Vector3.ZERO,[panel])


static func _stash(item: InteractiveContainer, weight: float, facing: Basis) -> Dictionary:
	var pose := item.stash.global_transform
	if item.reward_trap_id==InteractiveContainer.BATTERY:
		var cell := _bar(pose,Vector3(.049,.046,0),Vector3(.049,.129,0),.047)
		var other := _bar(pose,Vector3(-.049,.046,0),Vector3(-.049,.129,0),.047)
		return _touch(pose*Vector3(.049,.122,0),"hold",weight,pose.basis.y,cell,-facing.x,[other])
	# Levantar el cajón de botellas del borde más próximo al jugador. Hay
	# muebles orientados a los cuatro lados de la casa.
	var near := pose.basis.inverse()*facing.z
	var face := Vector3.RIGHT*signf(near.x) if absf(near.x)>absf(near.z) else Vector3.BACK*signf(near.z)
	var edge := Vector3(.335,0.,.248)*face+Vector3.UP*.288
	var box := Solid.box(pose.translated_local(Vector3.UP*.16),Vector3(.67,.32,.496))
	return _touch(pose*edge,"ledge",weight,pose.basis*face.cross(Vector3.UP),box,pose.basis*(-face))


static func _snack(item: InteractiveSnack, weight: float) -> Dictionary:
	var pose := item._held.global_transform
	if item.snack_kind=="pizza":
		# La porción se achica al morder. Seguir el borde enrollado.
		var a := Vector3(.068,.017,.185)
		var b := Vector3(.16,.017,.115)
		var crust := _bar(pose,a,b,.019)
		return _touch(item.grip,"pinch",weight,pose.basis*(b-a).normalized(),crust)
	var cup := _bar(pose,item.CUP_CENTER-Vector3.UP*.052,item.CUP_CENTER+Vector3.UP*.05,.063)
	return _touch(item.grip,"hold",weight,pose.basis.y,cup,-pose.basis.x)


static func _pickup(item: InteractableBase, p: float, facing: Basis) -> Dictionary:
	var held: Node3D = item.pieces._held
	var pose := held.global_transform
	var grasp := smoothstep(.09,.423 if item is InteractiveBattery else .54,p)*(1.-smoothstep(.82,1.,p))
	var contacts := {}
	var solid: Solid
	var grip := "pinch"
	if item is InteractiveBattery:
		solid = _bar(pose,Vector3(0,0,-.039),Vector3(0,0,.039),.019)
		var remote := held.get_parent_node_3d().global_transform
		var housing := Solid.box(remote.translated_local(Vector3.UP*.024),Vector3(.091,.048,.247))
		var support := smoothstep(.07,.37,p)*(1.-smoothstep(.57,.78,p))
		contacts.Left = _touch(remote*Vector3(0,.048,.052),"support",support,facing.x,housing,Vector3.DOWN)
	elif item.item_type=="biscuit":
		solid = _bar(pose,Vector3(-.064,0,0),Vector3(.064,0,0),.018)
	else:
		grip = "ledge"
		solid = _bar(pose,Vector3(-.042,.083,.007),Vector3(.042,.083,.007),.081)
	contacts.Right = _touch(item.pieces.grip,grip,grasp,item.pieces.axis,solid,Vector3.DOWN)
	contacts.Right.precision = grip=="pinch"
	return contacts


static func _sketch(actor: BaseCharacter, cfg: Dictionary) -> void:
	# Usar la página como referencia común evita que la punta persiga la
	# muñeca del cuadro anterior. El extremo afilado está en +Z en el GLB.
	var blend := actor._hyperfocus_blend
	var t := actor._retarget_animator.overlay.beat
	var page := Transform3D(Basis.from_euler(Vector3(.59,-.19,.06)),Vector3(-.026,.633+.012*sin(t*3.),-.245))
	# Girar la hoja hacia el hermano en el último medio segundo.
	# Las dos manos siguen usando el mismo volumen para los dedos.
	var show_page: float = cfg.get("show_page",0.)
	if show_page > 0.:
		page.basis = page.basis.slerp(Basis.from_euler(Vector3(-1.25,.09,.04)),show_page)
		page.origin += Vector3(-.035,.136,-.12)*show_page
	page.origin += Vector3(-.09,-.168,.093)*(1.-blend)
	actor._notebook_prop.transform = page
	var tip := page*Vector3(.024+.028*sin(14.*t),.018+.006*maxf(0.,sin(7.*t)),.021*cos(21.*t))
	var axis := (page.basis.y+page.basis.x*.72+page.basis.z*.45).normalized()
	tip = tip.lerp(Vector3(.114,.73,-.25),show_page)
	axis = axis.lerp(Vector3(.62,.72,.31),show_page).normalized()
	if actor._pencil_prop and actor._pencil_prop.get_parent()==actor.visual_root:
		var nib := Vector3(-.03174,.04077,.09131)
		var basis := Basis(Quaternion(nib.normalized(),-axis)).scaled(Vector3.ONE*actor._pencil_scale)
		actor._pencil_prop.transform = Transform3D(basis,tip-basis*nib)
	var root := actor.visual_root.global_transform
	var book := root*page
	# Tapa y páginas son contiguas. Una sola superficie evita que una yema
	# quede atrapada en la unión al levantar el cuaderno.
	var cover := Solid.box(book.translated_local(Vector3.UP*.00525),Vector3(.18,.0255,.14))
	cfg.contacts = {"Left":_touch(book*Vector3(-.068,-.0075,.018),"support",blend,book.basis.z,cover,book.basis.y)}
	if actor._pencil_prop and actor._pencil_prop.get_parent()==actor.visual_root:
		# Centros de las dos secciones del cuerpo de maximo_pencil.glb.
		var pose := actor._pencil_prop.global_transform
		var shaft := _bar(pose,Vector3(-.02405,.03192,.06854),Vector3(.02588,-.03448,-.08816),.0081)
		# Dejar libre el extremo de la mina para que el meñique no se
		# hunda en la hoja cuando la punta recorre el borde del dibujo.
		cfg.contacts.Right = _touch(shaft.pose.origin+shaft.pose.basis.y*.029,"pen",blend,root.basis*axis,shaft,Vector3.ZERO,[cover])
