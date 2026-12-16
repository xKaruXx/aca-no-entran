extends InteractableBase
## Caballito. Uno se planta en cuatro patas de costado al mueble. El otro
## sube por la espalda, toma el objeto y baja antes de que se incorpore.
## La cruceta de los gemelos deja libre la acción normal del mueble de abajo.
const Home := preload("res://scripts/world/home_furniture.gd")
const Solid := preload("res://scripts/characters/grip_solid.gd")
const SHELF := Vector3(0,1.294,.063)
const TRAY_SIZE := Vector3(.58,.042,.246)
const TRAY_CENTER := SHELF-Vector3(0,TRAY_SIZE.y*.5,.031)
const DURATION := 4.18
const INVITE_TIME := 8.
const GRAB := .493
const APPROACH := .126
const CLEARANCE := .458
var _rim: OmniLight3D
var _from_top := Vector3.ZERO
var _from_base := Vector3.ZERO
const BACK_Z := .443
const START_Z := .89
var _bag_rest := Transform3D.IDENTITY
var clock := true
var caller: BaseCharacter
var wait_time := 0.
var climber: BaseCharacter
var supporter: BaseCharacter
var collected := false
var returning := false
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
	_frame_twins()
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
	if caller==actor:
		_clear_invitation()
	elif caller==other:
		if in_reach(other):
			_start(other,actor)
		else:
			_clear_invitation()
	elif InputRouter.coop_mode==InputRouter.MODE_1P and in_reach(other):
		_start(actor,other)
	else:
		caller = actor
		wait_time = INVITE_TIME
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
	return to_global(Vector3(-.11*_side(),0.,BACK_Z))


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
	_from_top = top.global_position
	_from_base = base.global_position
	if is_instance_valid(base._backpack_prop):
		_bag_rest = base._backpack_prop.transform
	sparkle.hide()
	for twin: BaseCharacter in [top,base]:
		twin.begin_timed_action(DURATION,"Idle","LIFT_BUSY",Callable())
		twin._busy_item = self


func _frame_twins() -> void:
	# Las manos están ocupadas y ambas linternas se apagan. Sólo reciben
	# el reflejo los gemelos y el premio, nunca el cuarto o los enemigos.
	for mesh: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		mesh.set_layer_mask_value(BaseCharacter.DUO_LAYER,true)
	_rim = OmniLight3D.new()
	_rim.name = "ReflejoNocturno"
	_rim.light_color = Color("#b2d6ff")
	_rim.light_cull_mask = 1 << (BaseCharacter.DUO_LAYER-1)
	_rim.light_indirect_energy = 0.
	_rim.light_specular = .12
	_rim.light_energy = 0.
	_rim.omni_range = 3.1
	_rim.omni_attenuation = 1.
	_rim.position = Vector3(1.02,1.77,1.48)
	_rim.hide()
	add_child(_rim)


func can_back_out() -> bool:
	if not climber or returning:
		return false
	var p := climber.get_busy_progress()
	return p>=.104 and p<GRAB


func advance(delta: float) -> float:
	# Una sola lectura por paso de física, independientemente de quién trepa.
	if can_back_out():
		for twin: BaseCharacter in [climber,supporter]:
			var id := twin.character_id
			if twin.is_controlled and not InputRouter.is_qte_input_reserved(id) and InputRouter.is_request_just_pressed(id):
				returning = true
				break
	return -1.32*delta if returning else delta


func approach_weight() -> float:
	return 0. if returning else 1.-smoothstep(APPROACH*.56,APPROACH,climber.get_busy_progress())


func _side() -> float:
	return -1. if clock else 1.


func facing(actor: BaseCharacter) -> Vector3:
	return Vector3.RIGHT*_side() if actor==supporter else Vector3.FORWARD


# Los gemelos no chocan entre sí durante el juego. Si las rutas se
# cruzan, repartir el desvío a ambos lados del punto de cruce.
func _approach(actor: BaseCharacter,p: float) -> Vector3:
	var u := clampf(p/APPROACH,0.,1.)
	var t := lerpf(u,smoothstep(0.,1.,u),.45)
	var top := _from_top.lerp(to_global(Vector3(0,0,START_Z)),t)
	var base := _from_base.lerp(helper_target(),t)
	var relative := (top-base)*Vector3(1,0,1)
	var travel := to_global(Vector3(0,0,START_Z))-helper_target()-(_from_top-_from_base)
	travel.y = 0.
	var along := travel.normalized()
	var across := Vector3.UP.cross(along)
	if across.dot(_from_top-_from_base)<0.:
		across = -across
	var offset := maxf(0.,CLEARANCE-pow(relative.dot(along),2.)/CLEARANCE-absf(relative.dot(across)))
	var detour := across*offset*.5*smoothstep(0.,.16,u)
	top += detour
	base -= detour
	# Mantener las dos cápsulas fuera del frente del mueble.
	var margin := maxf(0.,global_position.z+.314-minf(top.z,base.z))
	return (top if actor==climber else base)+Vector3.BACK*margin


func stance(actor: BaseCharacter) -> Vector3:
	var p := climber.get_busy_progress()
	if p<APPROACH and not returning:
		return _approach(actor,p)
	if actor==supporter:
		return helper_target()
	var near := .37*smoothstep(.206,.349,p)+.63*smoothstep(.349,.467,p)
	var retreat := .48*smoothstep(.555,.672,p)+.52*smoothstep(.672,.797,p)
	return to_global(Vector3(0.,0.,lerpf(START_Z,BACK_Z,near-retreat)))


# Altura medida con cada gemelo arrodillado. La capucha de Tino
# deja el apoyo del lado de los hombros algo más alto que el de la cintura.
func back_height(side := 0.) -> float:
	var shoulder := side*_side()
	if supporter.character_id==InputRouter.CHAR_MAXIMO:
		return .407+.008*shoulder
	return .433+.016*shoulder


func _rise(p: float) -> float:
	return smoothstep(.351,.462,p)*(1.-smoothstep(.661,.77,p))


func _land(p: float) -> float:
	return smoothstep(.759,.813,p)*(1.-smoothstep(.813,.94,p))


func bend(actor: BaseCharacter,p: float) -> float:
	if actor==supporter:
		# Flexiona las piernas antes de llevar las rodillas al suelo.
		return .73*(smoothstep(.084,.156,p)*(1.-smoothstep(.154,.217,p))+
			smoothstep(.85,.904,p)*(1.-smoothstep(.91,.99,p)))
	return .25*smoothstep(.177,.288,p)*(1.-smoothstep(.327,.43,p))+.42*_land(p)


func _lead() -> float:
	return -1. if climber.character_id==InputRouter.CHAR_MAXIMO else 1.


func _foot(p: float,s: float) -> Vector3:
	# Levantar primero la rodilla y pasar la punta por encima del buzo.
	# El último pie en subir es el primero en bajar.
	var lead := s==_lead()
	var height := smoothstep(.218,.311,p)*(1.-smoothstep(.778,.851,p)) if lead else smoothstep(.35,.444,p)*(1.-smoothstep(.663,.769,p))
	var travel := smoothstep(.259,.346,p)*(1.-smoothstep(.745,.833,p)) if lead else smoothstep(.385,.477,p)*(1.-smoothstep(.561,.698,p))
	var ground := Vector3(.116*s,0.,START_Z+(-.088 if lead else .035))
	var back := Vector3(.073*s,back_height(s),BACK_Z+.032)
	var foot := ground.lerp(back,travel)
	foot.y = back.y*height+.041*sin(PI*travel)
	return to_global(foot)


func _brace(p: float,cfg: Dictionary) -> void:
	var down := smoothstep(.122,.227,p)*(1.-smoothstep(.853,.969,p))
	cfg.erase("floor")
	cfg.kneel = down
	cfg.stride = 0.
	cfg.head_pitch_add -= .325*down
	var bag := supporter._backpack_prop
	if is_instance_valid(bag) and bag.visible:
		# Correr la mochila alrededor del torso hacia el lado del mueble.
		var slip := smoothstep(.095,.214,p)*(1.-smoothstep(.858,.979,p))
		var swing := Basis(Vector3.UP,-_side()*1.53*slip)
		bag.transform = Transform3D(swing*_bag_rest.basis,swing*(_bag_rest.origin+Vector3(0,-.082,-.081)*slip))
	var floor_solid := Solid.box(Transform3D(Basis.IDENTITY,global_position+Vector3.DOWN*.04),Vector3(1.6,.08,1.6))
	var hands := {}
	var front := facing(supporter)
	var across := front.cross(Vector3.UP)
	for side in ["Left","Right"]:
		var s := 1. if side=="Right" else -1.
		var at := helper_target()+front*.371+across*.16*s+Vector3.UP*.025
		hands[side] = {"weight":smoothstep(.36,.99,down),"target":at,"normal":Vector3.DOWN,"axis":across,"grip":"support","solid":floor_solid}
	cfg.contacts = hands


func pose(actor: BaseCharacter,p: float,cfg: Dictionary) -> void:
	if not climber:
		return
	if actor==supporter:
		_brace(p,cfg)
		return
	var rise := _rise(p)
	var transfer := smoothstep(.271,.349,p)*(1.-smoothstep(.375,.469,p))
	var release := smoothstep(.562,.664,p)*(1.-smoothstep(.731,.824,p))
	var balance := _lead()*(transfer+release)
	cfg.treads = {
		"weight":smoothstep(.133,.21,p)*(1.-smoothstep(.896,.984,p)),
		"high_step":"Left" if _lead()<0. else "Right",
		"knee_lift":smoothstep(.209,.263,p)*(1.-smoothstep(.39,.459,p))+smoothstep(.679,.742,p)*(1.-smoothstep(.835,.899,p)),
		"balance":Vector3(.048*balance,0.,-.052*rise-.081*transfer-.019*_land(p)),
		"compression":.016+.052*transfer+.066*_land(p),
		"Left":_foot(p,-1.),"Right":_foot(p,1.),
	}
	cfg.head_pitch_add += -.21*rise+.29*smoothstep(.607,.787,p)*(1.-smoothstep(.875,.984,p))
	cfg.spine_lean_add = .19*transfer-.063*release-.092*_land(p)
	var size := Vector3(.203,.159,.138) if clock else Vector3(.394,.2,.236)
	var carry := prize.scale.x*2.
	var center := prize.global_position+Vector3.UP*(.133 if clock else .1)*carry
	var item := Solid.box(Transform3D(Basis.IDENTITY,center),size*carry)
	var hands := {}
	for side in ["Left","Right"]:
		var s := 1. if side=="Right" else -1.
		var delay := .017 if s==_lead() else 0.
		var reach := smoothstep(.189+delay,.345+delay,p)*(1.-smoothstep(.91,.988,p))
		var handle := center+Vector3(s*item.half.x,-.45*item.half.y,(.12 if clock else .37)*item.half.z)
		# Al cargar el peso, extender los brazos hasta la mesada para
		# equilibrarse. Rodear el frente de la repisa antes de cerrar la mano.
		var counter := to_global(Vector3(s*.21,.988 if clock else 1.021,.075 if clock else .042))
		var arc := smoothstep(.349+delay,.476+delay,p)
		var target := counter.lerp(handle,arc)
		target.z += .151*sin(PI*arc)
		hands[side] = {"weight":reach,"target":target,"normal":Vector3.RIGHT*s,"axis":Vector3.UP,"grip":"carry"}
		if arc>.955:
			hands[side].solid = item
			hands[side].attract = smoothstep(.955,.998,arc)
	cfg.contacts = hands


func update_use(actor: BaseCharacter,p: float) -> void:
	if actor==supporter:
		supporter._busy_timer = climber._busy_timer
		return
	# Ya de pie, recuperar el control sin desandar el camino de llegada.
	if returning and p<=.084:
		_stop()
		return
	if p>.212 and (climber.global_position.distance_to(stance(climber))>.128 or supporter.global_position.distance_to(stance(supporter))>.128):
		_stop()
		return
	var adapted := (climber.dark_adaptation+supporter.dark_adaptation)*.5
	var night := smoothstep(0.,.091,p)*(1.-smoothstep(.906,1.,p))
	_rim.visible = not GameState.power_on and night>.001
	_rim.light_energy = night*lerpf(1.32,1.79,adapted)
	climber.visual_root.position.y = _rest_y+back_height()*_rise(p)
	# Sacar la caja por encima del borde al dar el primer paso hacia atrás.
	var pull := smoothstep(.511,.648,p)
	var lower := smoothstep(.665,.787,p)
	var tuck := smoothstep(.883,.972,p)
	var chest := climber.visual_root.to_global(Vector3(.074*_lead()*tuck,.641-.134*_land(p)-.127*tuck,-.307-.043*_land(p)+.096*tuck))
	var lifted := to_global(SHELF)+Vector3.UP*.04*smoothstep(GRAB,.542,p)-Vector3.UP*back_height()*smoothstep(.661,.77,p)
	lifted.z = lerpf(lifted.z,climber.global_position.z-(.307 if clock else .276),pull)
	prize.global_position = lifted.lerp(chest,lower)
	prize.scale = Vector3.ONE*.5*maxf(.001,1.-smoothstep(.898,.971,p))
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
	returning = false
	if is_instance_valid(_rim):
		_rim.hide()
	var both := [climber,supporter]
	if is_instance_valid(climber):
		climber.visual_root.position.y = _rest_y
	if is_instance_valid(supporter) and is_instance_valid(supporter._backpack_prop):
		supporter._backpack_prop.transform = _bag_rest
	climber = null
	supporter = null
	prize.position = SHELF
	prize.scale = Vector3.ONE*.5
	prize.visible = not collected
	sparkle.visible = not collected
	for actor in both:
		if is_instance_valid(actor) and actor._busy_item==self:
			actor.cancel_timed_action()
