extends RefCounted
## Puntos de contacto en el mundo después de animar los objetos en update_use.
## Cada apoyo tiene entrada y salida propias, independientes del clip de piernas.

static func _touch(point: Vector3, grip: String, weight: float, axis: Vector3, normal := Vector3.ZERO) -> Dictionary:
	return {"target":point,"grip":grip,"weight":weight,"axis":axis,"normal":normal}


static func apply(actor: BaseCharacter, cfg: Dictionary, p: float, chair: Node3D) -> void:
	var item := actor._busy_item
	if not (actor.is_busy or actor.is_carrying_chair or actor._seat or actor.hide_motion or actor.is_hyperfocused):
		return
	var facing := actor.visual_root.global_basis.orthonormalized()
	if actor.is_hyperfocused and actor._notebook_prop:
		_sketch(actor,cfg)
	elif actor.hide_motion and actor.hide_motion.crawl>.01:
		var motion: Variant = actor.hide_motion
		var contacts := {}
		var step := clampf(actor.velocity.length()/1.0,0.,1.) if motion.moving else 0.
		for side in ["Left","Right"]:
			var s := 1. if side=="Right" else -1.
			var phase: float = motion.stride+(PI if s<0. else 0.)
			var lift := pow(maxf(0.,sin(phase)),2.)*.076*step
			var advance := -.154*cos(phase)*step*(1. if motion.entering else -1.)
			var at := actor.visual_root.to_global(Vector3(.157*s,.025+lift,-.367-advance))
			contacts[side] = _touch(at,"support",smoothstep(.31,1.,motion.crawl),facing.x,Vector3.DOWN)
		cfg.contacts = contacts
	elif actor._seat and actor._sitting_down:
		var seat := actor._seat
		var tied := smoothstep(.0,.4,seat._loops[0].position.y)
		cfg.contacts = {
			"Left":_touch(seat.to_global(Vector3(-.061,.363,.014)),"hold",tied,facing.y),
			"Right":_touch(seat.to_global(Vector3(.062,.343,-.008)),"hold",tied,facing.y)
		}
	elif chair and cfg.chair_weight>.001:
		# Elegir las dos esquinas cercanas del asiento incluso si se levanta de costado.
		var contacts := {}
		for side in ["Left","Right"]:
			var s := 1. if side=="Right" else -1.
			var radial := chair.global_basis.inverse()*(facing.x*s+facing.z*.873)
			radial *= .245/maxf(absf(radial.x),absf(radial.z))
			radial.y = -.023
			var at := chair.to_global(radial)
			contacts[side] = _touch(at,"ledge",cfg.chair_weight,facing.z,-facing.x*s)
		cfg.contacts = contacts
	elif actor._rescue_target and actor._rescue_target._seat:
		var seat := actor._rescue_target._seat
		# Una mano sujeta la vuelta todavía tensa, la otra afloja y tira.
		var left := smoothstep(.04,.22,p)*(1.-smoothstep(.76,.94,p))
		var right := smoothstep(.08,.26,p)*(1.-smoothstep(.84,.99,p))
		var t := smoothstep(.22,.96,p)*3.
		var radius := .206+.039*absf(sin(PI*t))
		var center := seat.to_global(Vector3(0,.406+.043*maxf(2.-t,0.),.2))
		var near := center.direction_to(Vector3(actor.global_position.x,center.y,actor.global_position.z))
		var pull := sin(PI*t)*sin(PI*t)
		cfg.contacts = {
			"Left":_touch(center+near*.18-facing.x*.083,"rope",left,facing.x),
			"Right":_touch(center+near*(radius+.076*pull)+facing.x*(.046+.047*pull)+Vector3.UP*.027*pull,"pinch",right,facing.x)
		}
	elif item is InteractiveBackpack and item._visual:
		var bag: Node3D = item._visual
		var mesh := bag.get_node_or_null("StyledVisual/Mochila") as Node3D
		if mesh:
			bag = mesh
		var arc := smoothstep(.59,.81,p)
		var strap := actor.visual_root.to_global(Vector3(.153,.766,-.113))
		var handle := bag.to_global(Vector3(.045,.256,.003)).lerp(strap,arc)
		cfg.contacts = {
			"Right":_touch(handle,"handle",smoothstep(.035,.241,p)*(1.-smoothstep(.873,.995,p)),bag.global_basis.x.lerp(facing.y,arc)),
			"Left":_touch(bag.to_global(Vector3(-.181,-.055,.05)),"box",smoothstep(.13,.32,p)*(1.-smoothstep(.51,.68,p)),facing.y,facing.x)
		}
	elif item is InteractiveRadio:
		var bar: Vector3 = item.dial.global_basis.y if item.dial else facing.y
		cfg.contacts = {"Right":_touch(item.grip_position(),"pinch",cfg.take_reach,bar)}
	elif item is InteractiveContainer and item.lid:
		var bar: Vector3 = item.lid.global_basis.y if item.slider else item.lid.global_basis.x
		cfg.contacts = {
			"Left":_touch(item.grip_position(),"handle",cfg.lid_reach,bar),
			"Right":_touch(item.stash.global_position+Vector3.UP*.096,"pinch",cfg.take_reach,facing.y)
		}
	elif item is InteractiveSnack:
		var pizza: bool = item.snack_kind=="pizza"
		cfg.contacts = {"Right":_touch(item.grip,"pinch" if pizza else "hold",cfg.take_reach,facing.x if pizza else facing.y)}
	elif item is InteractiveBattery or item is InteractiveTiimoItem:
		var visual := item.get_node_or_null("../Mesh") as Node3D
		if not visual or not item.pieces._held:
			return
		var battery := item is InteractiveBattery
		var biscuit: bool = not battery and item.item_type=="biscuit"
		var grasp := smoothstep(.09,.423,p)*(1.-smoothstep(.82,1.,p))
		cfg.contacts = {"Right":_touch(item.pieces.grip,"pinch" if battery or biscuit else "ledge",grasp,item.pieces.axis,Vector3.DOWN)}
		if battery:
			cfg.contacts.Left = _touch(visual.to_global(Vector3(0,.012,.052)),"support",smoothstep(.07,.37,p)*(1.-smoothstep(.57,.78,p)),facing.x,Vector3.DOWN)


static func _sketch(actor: BaseCharacter, cfg: Dictionary) -> void:
	# Usar la página como referencia común evita que la punta persiga la
	# muñeca del cuadro anterior. El extremo afilado está en +Z en el GLB.
	var blend := actor._hyperfocus_blend
	var t := actor._retarget_animator.overlay.beat
	var page := Transform3D(Basis.from_euler(Vector3(.59,-.19,.06)),Vector3(-.026,.633+.012*sin(t*3.),-.245))
	page.origin += Vector3(-.09,-.168,.093)*(1.-blend)
	actor._notebook_prop.transform = page
	var tip := page*Vector3(.024+.028*sin(14.*t),.018+.006*maxf(0.,sin(7.*t)),.021*cos(21.*t))
	var axis := (page.basis.y+page.basis.x*.72+page.basis.z*.45).normalized()
	if actor._pencil_prop and actor._pencil_prop.get_parent()==actor.visual_root:
		var nib := Vector3(-.03174,.04077,.09131)
		var basis := Basis(Quaternion(nib.normalized(),-axis)).scaled(Vector3.ONE*actor._pencil_scale)
		actor._pencil_prop.transform = Transform3D(basis,tip-basis*nib)
	var root := actor.visual_root.global_transform
	cfg.contacts = {
		"Left":_touch(root*(page*Vector3(-.084,0,.015)),"box",blend,root.basis*page.basis.z,root.basis*page.basis.y),
		"Right":_touch(root*(tip+axis*.055),"pen",blend,root.basis*axis,-root.basis.x)
	}
