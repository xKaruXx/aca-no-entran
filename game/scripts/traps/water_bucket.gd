extends InteractableBase
## Balde del lavadero. Hay una sola carga en esta puerta por defensa.
## La puerta se puede cerrar de nuevo sin recargar el balde.
const Art := preload("res://scripts/traps/bucket_art.gd")
const Pull := preload("res://scripts/traps/bucket_pull.gd")
enum Stage { REST, ARMED, POURING, EMPTY }
var stage := Stage.REST
var manual := false
var pull := 0.
var _art := Art.new()
var _control := Pull.new()
var _sound := preload("res://scripts/traps/bucket_sound.gd").new()
var _entry: InteractiveEntry
var _user: BaseCharacter
var _choose_manual := false
var _owner := ""
var _raised := 0.
var _elapsed := 0.
var _hit := false


func _ready() -> void:
	super._ready()
	name = "Balde"
	add_to_group("bucket_controls")
	_entry = get_parent() as InteractiveEntry
	position = Vector3(1.24,0.,.30)
	interact_radius = 1.16
	prompt_offset = Vector3.UP * 1.51
	add_child(_control)
	add_child(_sound)
	_art.position = Vector3(0.,2.41,.44) - position
	add_child(_art)
	reset_interactable()


func reset_interactable() -> void:
	stage = Stage.REST
	_owner = ""
	_user = null
	manual = false
	_choose_manual = false
	_hit = false
	_raised = 0.
	_elapsed = 0.
	pull = 0.
	_control.pose(0.)
	_control.light(Color("#72dff9"))
	_art.pose(0.,0.)


func has_water() -> bool:
	return stage in [Stage.REST,Stage.ARMED]


func can_choose_manual() -> bool:
	return stage == Stage.REST and GameState.act >= 3 and GameState.knows_bucket_control


func can_interact(actor: BaseCharacter) -> bool:
	if GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE]:
		return false
	if actor.is_captured or actor.is_hidden or actor.is_carrying_chair or actor.is_paralyzed or actor.is_being_carried:
		return false
	if is_instance_valid(_user) and _user != actor:
		return false
	var at := to_local(actor.global_position)
	if absf(at.y) > .12 or at.z < -.08 or at.x > .65 or at.length() > interact_radius:
		return false
	if stage == Stage.ARMED:
		return manual and GameState.phase == GameState.PHASE_SIEGE
	return stage == Stage.REST and not _entry.is_open and (_raised == 0. or _user == actor)


func get_prompt_text(_actor: BaseCharacter) -> String:
	if stage == Stage.ARMED:
		return tr("PROMPT_BUCKET_DROP")
	return tr("PROMPT_BUCKET_CHOICE" if can_choose_manual() else "PROMPT_BUCKET")


func get_busy_label() -> String:
	return "BUSY_BUCKET_DROP" if stage == Stage.ARMED else "BUSY_BUCKET"


func get_use_seconds(actor: BaseCharacter) -> float:
	if stage == Stage.ARMED:
		return .62
	return 1.82 if actor.character_id == InputRouter.CHAR_MAXIMO else 1.48


func grip_position() -> Vector3:
	return _control.grip.global_position


func brace_position() -> Vector3:
	return to_global(Pull.REST)


func use_stance() -> Vector3:
	return to_global(Vector3(-.136,0.,.346))


func start_pull(actor: BaseCharacter, secondary: bool) -> void:
	_user = actor
	_choose_manual = secondary and can_choose_manual()


func update_use(actor: BaseCharacter, p: float) -> void:
	if _user != actor:
		return
	# Dos tirones para izar y correr la cuna, uno corto para volcar.
	if stage == Stage.REST:
		var first := smoothstep(.28,.49,p)
		var second := smoothstep(.604,.821,p)
		if (first > 0. and _raised == 0.) or (second > 0. and _raised <= .63):
			_sound.tug()
		_raised = .63 * first + .37 * second
		_art.pose(_raised,0.)
		pull = first - smoothstep(.49,.604,p) + second
	else:
		pull = smoothstep(.39,.81,p)
	pull *= 1. - smoothstep(.86,1.,p)
	_control.pose(pull)


func cancel_use(actor: BaseCharacter) -> void:
	if actor == _user:
		_user = null
		_choose_manual = false


func interact(actor: BaseCharacter) -> bool:
	if _user != actor or not can_interact(actor) or actor.global_position.distance_to(use_stance()) > .21:
		return false
	if stage == Stage.ARMED:
		_owner = actor.character_id
		_pour()
	else:
		manual = _choose_manual
		_owner = actor.character_id
		stage = Stage.ARMED
		_sound.latch(manual)
		_control.light(Color("#ffb94d") if manual else Color("#6af497"))
		var key := "ONOM_BUCKET_WAIT" if manual else "ONOM_BUCKET_READY"
		EventBus.onomatopoeia_requested.emit(key,global_position+Vector3.UP*1.65,Color("#92ede4"))
	EventBus.interactable_used.emit("balde",name,global_position)
	return true


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	if not is_instance_valid(_user):
		if pull > 0.:
			pull = move_toward(pull,0.,delta*6.)
			_control.pose(pull)
		if stage == Stage.REST and _raised > 0.:
			_raised = move_toward(_raised,0.,delta*1.7)
			_art.pose(_raised,0.)
	if GameState.phase != GameState.PHASE_SIEGE:
		return
	if stage == Stage.ARMED and not manual and _entry.inbound_progress() >= .56:
		_pour()
	if stage != Stage.POURING:
		return
	_elapsed += delta
	# El chorro llega después de que el ladrón termina el cruce. Un único
	# acierto, incluso cuando dos enemigos se amontonan en la entrada.
	if not _hit and _elapsed >= .385 and _elapsed <= .62:
		_hit = _splash()
	_art.pose(1.,_elapsed/Art.DURATION)
	if _elapsed >= Art.DURATION:
		stage = Stage.EMPTY
		if not _hit:
			EventBus.onomatopoeia_requested.emit("ONOM_BUCKET_MISS",_entry.get_inside_position()+Vector3.UP,Color("#94dcff"))


func _pour() -> void:
	stage = Stage.POURING
	_sound.splash()
	_control.light(Color("#293448"))


func _splash() -> bool:
	var target: ThiefNovato
	var center := _entry.get_inside_position()
	var nearest := .79
	for node in get_tree().get_nodes_in_group("enemies"):
		if not node is ThiefNovato:
			continue
		var dist := center.distance_to(node.global_position)
		if dist < nearest and node.can_get_soaked():
			target = node
			nearest = dist
	if not target:
		return false
	var ambush := target.consume_ambush(_owner)
	if not target.get_soaked():
		return false
	var hat := target.global_position + Vector3.UP * (target.collision_shape.shape as CapsuleShape3D).height
	if target._skeleton and target._bone_indices.has("Head"):
		var head := target._skeleton.get_bone_global_pose(target._bone_indices.Head)
		hat = target._skeleton.to_global(head.origin) + Vector3.UP*.217
	_art.hit_hat(hat)
	if ambush:
		GameState.reward_twin("maximo","twin_ambush")
		GameState.reward_twin("constantino","twin_ambush")
		EventBus.onomatopoeia_requested.emit("ONOM_TWIN_AMBUSH",center+Vector3.UP*2.1,Color("#ffd778"))
	EventBus.trap_triggered.emit("balde",target.bucket_damage(),"ONOM_BUCKET",center)
	EventBus.onomatopoeia_requested.emit("ONOM_BUCKET",center+Vector3.UP*1.4,Color("#7edfff"))
	GameState.reward_twin(_owner,"trap_tier_1")
	return true
