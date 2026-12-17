extends InteractableBase
## Un solo libro. Se desliza por el borde del banco y vuelve al mismo
## lugar al terminar la lectura o si Máximo tiene que salir corriendo.
const Book := preload("res://scripts/world/manual_art.gd")
const Solid := preload("res://scripts/characters/grip_solid.gd")
const STANCE := Vector3(0.,0.,.29)
var book := Book.new()
var reader: BaseCharacter
var progress := 0.
var _seconds := 0.
var _rest := Transform3D(Basis(Vector3.UP,-.08),Vector3(-.089,1.017,-.149))
var _spark := MeshInstance3D.new()
var _returning := 0.
var _from: Transform3D
var _cover := 0.
var _turn := 0.


func _ready() -> void:
	super._ready()
	name = "ManualTaller"
	add_to_group("workshop_manual")
	var bench: Node3D = get_parent().get_node("BancoTrabajo")
	# Entre la morsa y los tarros. El origen queda fuera de la colisión
	# del banco para poder medir el acceso hasta el canto delantero.
	position = bench.position+Vector3(-.14,0.,.45)
	interact_radius = 1.32
	prompt_offset = Vector3.UP*1.37
	add_child(book)
	var glint := QuadMesh.new()
	glint.size = Vector2(.167,.205)
	_spark.mesh = glint
	var tint := ShaderMaterial.new()
	tint.shader = preload("res://shaders/pickup_glint.gdshader")
	_spark.material_override = tint
	_spark.position = Vector3(.06,1.107,-.082)
	_spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spark)
	reset_interactable()


func reset_interactable() -> void:
	reader = null
	_returning = 0.
	progress = 0.
	book.transform = _rest
	book.pose(0.,0.)
	_spark.visible = not GameState.knows_bucket_control
	set_physics_process(false)


func can_interact(actor: BaseCharacter) -> bool:
	if actor.character_id!=InputRouter.CHAR_MAXIMO or GameState.act<3 or GameState.knows_bucket_control:
		return false
	if GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE] or _returning>0.:
		return false
	if actor.is_busy or actor.is_hidden or actor.hide_motion or actor.is_captured or actor.is_being_carried or actor.is_paralyzed or actor.is_carrying_chair or actor.jump.flight:
		return false
	var local := to_local(actor.global_position)
	if local.z<.12 or absf(local.y)>.12 or local.length()>interact_radius:
		return false
	var skip: Array[RID] = []
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		skip.append(twin.get_rid())
	var query := PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP*.78,to_global(Vector3(0,.78,.11)),1,skip)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_READ_MANUAL")


func interact(actor: BaseCharacter) -> bool:
	if reader or not actor.is_controlled or actor.is_hyperfocused or not can_interact(actor):
		return false
	reader = actor
	_seconds = 2.+actor._base_sketch_duration
	_spark.hide()
	actor._set_sneaking_state(false)
	actor._start_hyperfocus("workshop_manual",_seconds,null,self)
	actor._sync_hand_flashlight()
	set_physics_process(true)
	return true


func advance(actor: BaseCharacter, delta: float) -> bool:
	if actor!=reader or not can_interact(actor):
		return false
	progress = clampf(1.-(actor._channel_timer-delta)/_seconds,0.,1.)
	# Una vez agarrado, dar medio paso atrás antes de bajarlo. De otro
	# modo el borde superior del libro queda metido en el cajón del banco.
	var lift := smoothstep(.15,.32,progress)*(1.-smoothstep(.84,.985,progress))
	var step_back := smoothstep(.13,.28,progress)*(1.-smoothstep(.88,1.,progress))
	var to_bench := to_global(STANCE+Vector3.BACK*.30*step_back)-actor.global_position
	to_bench.y = 0.
	actor.velocity = (to_bench*minf(32.,1./delta)).limit_length(actor._walk_speed)
	actor.move_and_slide()
	actor.visual_root.rotation.y = rotate_toward(actor.visual_root.rotation.y,0.,delta*14.)
	if progress>.14 and to_bench.length()>.082:
		return false
	_read_pose(actor,lift)
	var text := tr("MANUAL_READING") % roundi(progress*100.)
	actor.coop_prompt = text
	if actor._is_prompt_owner():
		EventBus.interact_prompt_changed.emit(text,get_prompt_world_pos(),true)
	return true


func finish_reading(actor: BaseCharacter) -> void:
	if actor!=reader or progress<1. or not can_interact(actor):
		return
	if GameState.learn_bucket_control():
		actor.speak_line("ONOM_BUCKET_LEARNED",1.35)
		actor._smile_time = 1.15
		EventBus.onomatopoeia_requested.emit("ONOM_BUCKET_LEARNED",actor.global_position+Vector3.UP*1.54,Color("#92ede4"))
		EventBus.interactable_used.emit("workshop_manual",name,global_position)


func cancel_use(actor: BaseCharacter) -> void:
	if actor!=reader:
		return
	reader = null
	actor.coop_prompt = ""
	if actor._is_prompt_owner():
		EventBus.interact_prompt_changed.emit("",Vector3.ZERO,false)
	if progress<.15 or progress>=.99:
		reset_interactable()
	else:
		_from = book.transform
		_cover = book.cover.rotation.z/PI
		_turn = book.turn
		_returning = .38


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	if reader:
		if GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE]:
			reader._cancel_hyperfocus()
		return
	_returning = maxf(0.,_returning-delta)
	if _returning<=0.:
		reset_interactable()
		return
	var p := 1.-_returning/.38
	var close := 1.-smoothstep(0.,.6,p)
	book.pose(_cover*close,_turn*close)
	book.transform = _from.interpolate_with(_rest,smoothstep(.19,1.,p))
	book.position.y += maxf(0.,_rest.origin.y-_from.origin.y)*(smoothstep(0.,.66,p)-smoothstep(.19,1.,p))+.037*sin(PI*p)


func page_center() -> Vector3:
	return book.to_global(Vector3(.056,.014,0.))


func _read_pose(actor: BaseCharacter, lift: float) -> void:
	var open := smoothstep(.32,.46,progress)*(1.-smoothstep(.71,.84,progress))
	var turn := smoothstep(.49,.69,progress)
	var view := Transform3D(Basis(Vector3.RIGHT,.59),Vector3(-.088*(1.-open),.66+.011*sin(progress*19.),-.27))
	view = global_transform.affine_inverse()*actor.visual_root.global_transform*view
	book.transform = _rest.interpolate_with(view,smoothstep(.58,1.,lift))
	# Se acerca al pecho recién al bajar de la altura de la cara.
	book.position.z = lerpf(_rest.origin.z,.106,minf(1.,lift/.62))+.214*smoothstep(.62,1.,lift)
	book.position.y += .045*sin(PI*lift)
	book.pose(open,turn)


func hand_contacts(actor: BaseCharacter) -> Dictionary:
	if reader!=actor:
		return {}
	var grip := smoothstep(.065,.15,progress)*(1.-smoothstep(.979,1.,progress))
	var pose := book.global_transform
	var base := Solid.box(pose.translated_local(Vector3(.089,-.003,0)),Vector3(.18,.028,.24))
	var hinge := book.cover.global_transform
	var lid := Solid.box(hinge.translated_local(Vector3(.089,0,0)),Vector3(.18,.006,.24))
	var left := {"grip":"support","weight":grip,"solid":base,"axis":pose.basis.z,"normal":pose.basis.y,
		"target":pose*Vector3(.024,-.017,.077)}
	var right := {"grip":"support","weight":grip,"solid":base,"axis":pose.basis.z,"normal":pose.basis.y,
		"target":pose*Vector3(.154,-.017,.077)}
	if progress>.30 and progress<.86:
		var reach := smoothstep(.30,.36,progress)*(1.-smoothstep(.79,.86,progress))
		left.target = hinge*Vector3(lerpf(.024,.154,reach),.003,.077)
		left.solid = lid
		left.normal = -hinge.basis.y
		left.axis = hinge.basis.z
	if progress>.455 and progress<.72:
		var phase := minf(.56,book.turn/.85)
		var corner := pose*book.page_point(phase,.92,.365,0)
		var edge := pose.basis.z*.024
		right.target = corner
		right.solid = Solid.capsule(corner-edge,corner+edge,.003)
		right.grip = "pinch"
		right.precision = true
		right.weight = grip*(1.-smoothstep(.48,.58,book.turn))
	elif progress>=.72:
		right.weight *= smoothstep(.72,.78,progress)
	return {"Left":left,"Right":right}
