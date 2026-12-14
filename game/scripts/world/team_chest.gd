extends InteractableBase
## Un tirón conjunto libera provisiones y cambia el paso del cuarto.
const Solid := preload("res://scripts/characters/grip_solid.gd")
const DURATION := 2.35
const TRAVEL := 1.36
const RAIL := Vector3(0,.678,-.546)
const RADIUS := .019
static var _pull: ArrayMesh
var house: Node3D
var slot: int
var helpers: Dictionary = {}
var caller: BaseCharacter
var wait_time := 0.
var moved := false
var rewarded := false
var rest: Vector3
var body: StaticBody3D
var start: Vector3
var end: Vector3
var noise := false


func _ready() -> void:
	super._ready()
	body = get_parent()
	rest = body.global_position
	var rail := MeshInstance3D.new()
	if not _pull:
		_pull = _brass_handle()
	rail.name = "Tirador"
	rail.mesh = _pull
	rail.position = RAIL
	add_child(rail)
	interact_radius = 1.44
	add_to_group("team_chests")
	set_physics_process(false)


static func _brass_handle() -> ArrayMesh:
	# Una sola malla para la barra, las dos bases y los aros torneados.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x_axis := Basis(Vector3.BACK,PI*.5)
	var z_axis := Basis(Vector3.RIGHT,PI*.5)
	_rod(surface,x_axis,Vector3.ZERO,RADIUS,.748)
	for side: float in [-1.,1.]:
		_rod(surface,z_axis,Vector3(.356*side,0,.049),.021,.113)
		_rod(surface,z_axis,Vector3(.356*side,0,.086),.036,.02)
		_rod(surface,x_axis,Vector3(.354*side,0,0),.025,.045)
		for x in [.038,.069,.323]:
			_rod(surface,x_axis,Vector3(side*x,0,0),.0215,.008)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#d79853")
	brass.metallic = .58
	brass.roughness = .32
	surface.set_material(brass)
	return surface.commit()


static func _rod(surface: SurfaceTool, basis: Basis, at: Vector3, radius: float, length: float) -> void:
	var tube := CylinderMesh.new()
	tube.radial_segments = 14
	tube.rings = 0
	tube.height = length
	tube.top_radius = radius
	tube.bottom_radius = radius
	surface.append_from(tube,0,Transform3D(basis,at))


func _free(actor: BaseCharacter) -> bool:
	return is_instance_valid(actor) and not (actor.is_busy or actor.is_hidden or actor.is_captured or
		actor.is_being_carried or actor.is_paralyzed or actor.jump.flight or actor.jump.windup>0. or
		actor.is_carrying_chair or actor.is_hyperfocused or actor.hide_motion)


func _near(actor: BaseCharacter) -> bool:
	var p := to_local(actor.global_position)
	return p.z<-.38 and absf(p.x)<.91 and p.length()<interact_radius


func can_interact(actor: BaseCharacter) -> bool:
	if GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE]:
		return false
	if helpers.has(actor):
		return true
	return helpers.is_empty() and _free(actor) and _near(actor)


func get_prompt_text(actor: BaseCharacter) -> String:
	if wait_time>0. and caller==actor:
		return tr("CHEST_WAIT")
	return tr("CHEST_MOVE")


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	wait_time -= delta
	if wait_time<=0. or not is_instance_valid(caller) or not can_interact(caller):
		caller = null
		wait_time = 0.
		set_physics_process(false)
	elif InputRouter.coop_mode==InputRouter.MODE_1P and InputRouter.partner_mode==InputRouter.PARTNER_FOLLOW:
		for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
			if twin!=caller and _free(twin) and _near(twin):
				interact(caller)
				break


func helper_target() -> Vector3:
	return global_position+Vector3(-.35 if caller.global_position.x>global_position.x else .35,0,-.91)


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor) or not helpers.is_empty():
		return false
	var sibling: BaseCharacter
	for twin in get_tree().get_nodes_in_group("twins"):
		if twin!=actor and _free(twin) and _near(twin):
			sibling = twin
	if not sibling or (InputRouter.coop_mode==InputRouter.MODE_2P_LOCAL and caller!=sibling):
		caller = actor
		wait_time = 4.
		set_physics_process(true)
		EventBus.onomatopoeia_requested.emit("CHEST_WAIT",global_position+Vector3.UP,Color("#ffce65"))
		return false
	caller = null
	set_physics_process(false)
	wait_time = 0.
	start = body.global_position
	end = rest if moved else rest+Vector3.FORWARD*TRAVEL
	noise = false
	var side := 1. if actor.global_position.x>sibling.global_position.x else -1.
	for twin: BaseCharacter in [actor,sibling]:
		helpers[twin] = side
		twin.begin_timed_action(DURATION,"Idle","CHEST_BUSY",Callable())
		twin._busy_item = self
		side *= -1.
	return true


func stance(actor: BaseCharacter) -> Vector3:
	var p := actor.get_busy_progress()
	var lead := (end-start)*(smoothstep(.33,.84,p+.024)-smoothstep(.33,.84,p))
	return global_position+Vector3(.292*helpers[actor],0,-.895)+lead


func supports(actor: BaseCharacter, p: float) -> Dictionary:
	if not helpers.has(actor):
		return {}
	var force := smoothstep(.09,.31,p)*(1.-smoothstep(.84,.98,p))
	var wood := Solid.box(body.global_transform,Vector3(.798,.849,.916))
	var handle := global_position+RAIL
	var bar := Solid.capsule(handle-Vector3.RIGHT*.355,handle+Vector3.RIGHT*.355,RADIUS)
	var grips := {}
	for side in ["Left","Right"]:
		# Al mirar hacia +Z, la derecha anatómica apunta hacia -X.
		var x: float = helpers[actor]*.207+(-.109 if side=="Right" else .109)
		var target := handle+Vector3.RIGHT*x
		grips[side] = {"weight":force,"target":target,"normal":Vector3.DOWN,"axis":Vector3.RIGHT,
			"grip":"handle","solid":bar,"obstacles":[wood]}
	return grips


func update_use(actor: BaseCharacter, progress: float) -> void:
	if not helpers.has(actor):
		return
	var travel := smoothstep(.33,.84,progress)
	if progress<.33:
		return
	var goal := start.lerp(end,travel)
	for twin: BaseCharacter in helpers:
		if not is_instance_valid(twin) or twin.global_position.distance_to(stance(twin))>.205:
			_stop(false)
			return
	if progress<.85 and not goal.is_equal_approx(body.global_position):
		var motion := goal-body.global_position
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = body.get_node("Collision").shape
		query.transform = Transform3D(Basis.IDENTITY,goal+Vector3.UP*.03)
		var skip: Array[RID] = [body.get_rid()]
		for twin: BaseCharacter in helpers:
			skip.append(twin.get_rid())
		query.exclude = skip
		query.collision_mask = 1
		if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			_stop(false)
			return
		body.global_position += motion
		if not noise:
			noise = true
			house.response.audio.scrape(self)
			get_tree().call_group("enemies","hear_ambient",global_position,6.)
			EventBus.onomatopoeia_requested.emit("CHEST_SOUND",global_position+Vector3.UP,Color("#ffdeb2"))
	if progress>=.999:
		_stop(true)


func _stop(done: bool) -> void:
	var both := helpers.keys()
	helpers.clear()
	if done:
		moved = not moved
		body.global_position = end
		if not rewarded and moved:
			rewarded = true
			for twin: BaseCharacter in both:
				if twin.get_free_pocket_slots()>0:
					twin.add_pocket_item("bolitas" if twin.character_id=="maximo" else "detergente",1)
			EventBus.onomatopoeia_requested.emit("ONOM_TWIN_AMBUSH",global_position+Vector3.UP,Color("#ffdc77"))
	else:
		# Si los separan, el baúl queda donde se soltó, sin retroceder sobre un actor.
		moved = body.global_position.distance_to(rest)>TRAVEL*.5
	if is_instance_valid(house) and house.is_inside_tree():
		house.move_obstacle(slot,body.global_position)
	for twin in both:
		if is_instance_valid(twin) and twin._busy_item==self:
			twin.cancel_timed_action()


func cancel_use(actor: BaseCharacter) -> void:
	if helpers.has(actor):
		_stop(false)
