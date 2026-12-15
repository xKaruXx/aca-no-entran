extends InteractableBase
## Caballito. El que pide ayuda trepa, el otro le da pie con ambas manos.
## La cruceta de los gemelos deja libre la acción normal del mueble de abajo.
const Home := preload("res://scripts/world/home_furniture.gd")
const Solid := preload("res://scripts/characters/grip_solid.gd")
const SHELF := Vector3(0,1.57,.063)
const TRAY_SIZE := Vector3(.58,.042,.246)
const TRAY_CENTER := SHELF-Vector3(0,TRAY_SIZE.y*.5,.031)
const DURATION := 2.84
const HEIGHT := .714
var clock := true
var caller: BaseCharacter
var wait_time := 0.
var climber: BaseCharacter
var supporter: BaseCharacter
var collected := false
var prize: MeshInstance3D
var sparkle: MeshInstance3D
var _rest_y := 0.


func _ready() -> void:
	super._ready()
	name = "RepisaAlta"
	add_to_group("team_lifts")
	set_physics_process(false)
	interact_radius = 1.57
	# Repisa colgante fijada al copete de la alacena o del tablero.
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#a36b43")
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#edb653")
	brass.metallic = .48
	brass.roughness = .38
	var tray := BoxMesh.new()
	tray.size = TRAY_SIZE
	var board := MeshInstance3D.new()
	board.mesh = tray
	board.material_override = wood
	board.position = TRAY_CENTER
	add_child(board)
	var y := 2.04 if clock else 2.182
	var z := -.21 if clock else -.46
	for side in [-.263,.263]:
		var joint := Vector3(side,y-.073,SHELF.z)
		_rod(Vector3(side,y,z),joint,.017,brass)
		_rod(joint,Vector3(side,SHELF.y-.018,SHELF.z),.013,brass)
	_rod(SHELF+Vector3(-.286,-.013,.092),SHELF+Vector3(.286,-.013,.092),.013,brass)
	prize = Home.spawn(self,"Despertador" if clock else "Herramientas",SHELF)
	if clock:
		Home.spawn(prize,"Campanas",Vector3(0,.485,0))
	var image := QuadMesh.new()
	image.size = Vector2(.37,.37)
	var glint := ShaderMaterial.new()
	glint.shader = preload("res://shaders/pickup_glint.gdshader")
	glint.set_shader_parameter("tint",Color("#ffd783"))
	sparkle = MeshInstance3D.new()
	sparkle.mesh = image
	sparkle.material_override = glint
	sparkle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparkle.position = SHELF + Vector3(.088,.22,.112)
	add_child(sparkle)
	reset_interactable()


func _rod(a: Vector3,b: Vector3,r: float,finish: Material) -> void:
	var rod := CapsuleMesh.new()
	rod.radius = r
	rod.height = a.distance_to(b)+r*2.
	rod.radial_segments = 10
	rod.rings = 2
	var part := MeshInstance3D.new()
	part.mesh = rod
	part.material_override = finish
	part.transform = Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*.5)
	add_child(part)


func reset_interactable() -> void:
	collected = false
	_stop()


func _exit_tree() -> void:
	_stop()


func _available(actor: BaseCharacter) -> bool:
	return is_instance_valid(actor) and not (actor.is_busy or actor.is_hidden or actor.is_captured or
		actor.is_being_carried or actor.is_paralyzed or actor.jump.flight or actor.jump.windup>0. or
		actor.is_carrying_chair or actor.is_hyperfocused or actor.hide_motion)


func in_reach(actor: BaseCharacter) -> bool:
	if collected or climber or not _available(actor):
		return false
	var here := to_local(actor.global_position)
	if here.z<.14 or absf(here.x)>1.17 or here.length()>interact_radius:
		return false
	var twins: Array[RID] = []
	for other: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		twins.append(other.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP,to_global(Vector3(0,1,.22)),1,twins)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func can_interact(actor: BaseCharacter) -> bool:
	# Sólo mantiene la acción ya coordinada. No toma el botón de abrir cajones.
	return actor==climber or actor==supporter


func invite(actor: BaseCharacter, other: BaseCharacter) -> void:
	if not in_reach(actor):
		return
	if caller==other and in_reach(other):
		_start(other,actor)
	elif InputRouter.coop_mode==InputRouter.MODE_1P and in_reach(other):
		_start(actor,other)
	else:
		caller = actor
		wait_time = 6.
		set_physics_process(true)
		EventBus.onomatopoeia_requested.emit("LIFT_CALL",actor.global_position+Vector3.UP*1.37,Color("#ffce65"))


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	wait_time -= delta
	if wait_time<=0. or not in_reach(caller) or GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE]:
		_clear_invitation()
	elif InputRouter.coop_mode==InputRouter.MODE_1P and InputRouter.partner_mode==InputRouter.PARTNER_FOLLOW:
		for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
			if twin!=caller and in_reach(twin):
				_start(caller,twin)
				break


func helper_target() -> Vector3:
	return to_global(Vector3(0.,0.,.785))


func _clear_invitation() -> void:
	caller = null
	wait_time = 0.
	set_physics_process(false)


func _start(top: BaseCharacter,base: BaseCharacter) -> void:
	_clear_invitation()
	if clock and top.get_free_pocket_slots()+base.get_free_pocket_slots()==0:
		EventBus.onomatopoeia_requested.emit("ONOM_POCKETS_FULL",global_position+SHELF,Color("#ffa64a"))
		return
	climber = top
	supporter = base
	_rest_y = top.visual_root.position.y
	sparkle.hide()
	for twin: BaseCharacter in [top,base]:
		twin.begin_timed_action(DURATION,"Idle","LIFT_BUSY",Callable())
		twin._busy_item = self


func stance(actor: BaseCharacter) -> Vector3:
	var start := to_global(Vector3(0.,0.,.352)) if actor==climber else helper_target()
	# El que da pie retrocede un paso sin soltar al otro. Dejar espacio
	# para sacar el objeto de la repisa antes de bajarlo contra el pecho.
	return start+Vector3.BACK*.313*smoothstep(.499,.649,climber.get_busy_progress())


func _rise(p: float) -> float:
	return smoothstep(.294,.475,p)*(1.-smoothstep(.698,.91,p))


func bend(actor: BaseCharacter,p: float) -> float:
	var brace := smoothstep(.107,.266,p)*(1.-smoothstep(.86,.99,p))
	return brace*(1.-_rise(p)*.84)*(.46 if actor==climber else .98)


func pose(actor: BaseCharacter,p: float,cfg: Dictionary) -> void:
	if not climber:
		return
	var reach := smoothstep(.33,.503,p)*(1.-smoothstep(.84,.97,p))
	var palms := smoothstep(.16,.33,p)*(1.-smoothstep(.86,.98,p))
	var hands := {}
	var feet := {"weight":palms,"step":p*2.}
	var upper := actor==climber
	var center := prize.global_position+Vector3.UP*(.133 if clock else .1)
	# La zona de apoyo en el reloj termina por debajo de las campanas,
	# alrededor del marco de la esfera.
	var item: Solid
	if upper:
		var size := Vector3(.203,.159,.138) if clock else Vector3(.394,.2,.236)
		item = Solid.box(Transform3D(Basis.IDENTITY,center),size)
	for side in ["Left","Right"]:
		var s := 1. if side=="Right" else -1.
		# Un pie entra primero en la palma. El otro abandona el piso al tomar impulso.
		var step := .037 if s>0 else 0.
		var sole := smoothstep(.21+step,.305+step,p)*(1.-smoothstep(.856+step,.966+step,p))
		var foot := climber.visual_root.global_position+Vector3(.102*s,.102*sole*(1.-_rise(p)),.035*sole)
		feet[side] = foot
		if upper:
			# Abrazar las caras laterales desde abajo, con los pulgares hacia arriba.
			var handle := center+Vector3(s*item.half.x,-.45*item.half.y,.42*item.half.z)
			hands[side] = {"weight":reach,"target":handle,"normal":Vector3.RIGHT*s,"axis":Vector3.UP,"grip":"box","solid":item}
		else:
			var support := Solid.capsule(foot+Vector3(0,.04,.02),foot+Vector3(0,.04,-.09),.041)
			hands[side] = {"weight":palms,"target":foot,"normal":Vector3.DOWN,"axis":Vector3.FORWARD,"grip":"open","solid":support}
	cfg.contacts = hands
	cfg.head_pitch_add -= (.26 if upper else .13)*palms
	cfg.spine_lean_add = -.07*_rise(p) if upper else .11*palms
	if upper and palms>0.:
		cfg.treads = feet


func update_use(actor: BaseCharacter,p: float) -> void:
	if actor==supporter:
		# El jugador que confirmó puede empezar un cuadro antes. El que trepa
		# es el único que entrega el objeto y suelta las dos acciones.
		supporter._busy_timer = climber._busy_timer
		return
	if p>.255 and (climber.global_position.distance_to(stance(climber))>.128 or supporter.global_position.distance_to(stance(supporter))>.128):
		_stop()
		return
	climber.visual_root.position.y = _rest_y+HEIGHT*_rise(p)
	var pull := smoothstep(.477,.522,p)
	var lower := smoothstep(.658,.793,p)
	var down := smoothstep(.739,.94,p)
	var chest := climber.visual_root.to_global(Vector3(0,.786-.32*down,-.321+.14*down))
	var lifted := to_global(SHELF)+Vector3.UP*.032
	lifted.z = chest.z+.032
	prize.global_position = to_global(SHELF).lerp(lifted,pull).lerp(chest,lower)
	prize.scale = Vector3.ONE*.5*(1.-smoothstep(.869,.978,p))
	if p>=.999:
		_collect()
		_stop()


func _collect() -> void:
	var key := "TRAP_ALARMA"
	if clock:
		var recipient := climber if climber.get_free_pocket_slots()>0 else supporter
		if recipient.add_pocket_item("alarma",1)==0:
			return
	else:
		var maxi := climber if climber.character_id==InputRouter.CHAR_MAXIMO else supporter
		maxi.spare_parts += 2
		EventBus.inventory_changed.emit(maxi.character_id)
		key = "TWINS_PARTS"
	collected = true
	EventBus.onomatopoeia_requested.emit(key,global_position+SHELF,Color("#ffda7e"))


func cancel_use(actor: BaseCharacter) -> void:
	if actor==climber or actor==supporter:
		_stop()


func _stop() -> void:
	_clear_invitation()
	var both := [climber,supporter]
	if is_instance_valid(climber):
		climber.visual_root.position.y = _rest_y
	climber = null
	supporter = null
	prize.position = SHELF
	prize.scale = Vector3.ONE*.5
	prize.visible = not collected
	sparkle.visible = not collected
	for actor in both:
		if is_instance_valid(actor) and actor._busy_item==self:
			actor.cancel_timed_action()
