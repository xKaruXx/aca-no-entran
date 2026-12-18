extends Node3D
## El portón lateral tiene dos puestos. Atar la lanza consume una sola
## dosis de jabón. El otro hermano da presión, incluso en modo Seguir.
const Art := preload("res://scripts/traps/hose_art.gd")
const Spray := preload("res://scripts/traps/hose_spray.gd")
const Bins := preload("res://scripts/traps/garden_bins.gd")
const Post := preload("res://scripts/traps/hose_control.gd")
const DURATION := 18.
const BLAST := {"moral_damage":52., "slip_seconds":3.3, "slide_speed":5.0, "onomatopoeia_key":"ONOM_HOSE"}
const FOAM := {"moral_damage":16., "slip_seconds":1.85, "slide_speed":3.1, "onomatopoeia_key":"ONOM_SLIP"}
enum Stage { LOOSE, TIED, ARMED, SPENT }

var stage := Stage.LOOSE
var nozzle := Post.new()
var tap := Post.new()
var art := Art.new()
var bins := Bins.new()
var _sliding: ThiefNovato
var _catch := preload("res://scripts/traps/bucket_sound.gd").new()
var spray: Spray
var elapsed := -1.
var _helper_time := 0.
var _user: BaseCharacter
var _tied_by := ""
var _progress := 0.
var _soaked := {}


func _ready() -> void:
	name = "Manguera"
	add_to_group("soap_hose")
	add_child(art)
	add_child(bins)
	nozzle.position = Art.NOZZLE
	tap.position = Art.TAP
	tap.is_tap = true
	add_child(nozzle)
	add_child(tap)
	add_child(_catch)
	Spray.prepare_materials()
	reset_hose()


func reset_hose() -> void:
	stage = Stage.LOOSE
	_user = null
	_progress = 0.
	_helper_time = 0.
	_tied_by = ""
	_soaked.clear()
	_sliding = null
	bins.reset_bins()
	elapsed = -1.
	if is_instance_valid(spray):
		spray.queue_free()
		spray = null
	art.pose(0.,0.,elapsed)


func next_post() -> InteractableBase:
	if not GameState.knows_bucket_control or stage >= Stage.ARMED:
		return null
	return nozzle if stage == Stage.LOOSE else tap


func requested_tap(helper: BaseCharacter, leader: BaseCharacter) -> InteractableBase:
	if GameState.phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]:
		return null
	if stage != Stage.TIED or _helper_time <= 0. or _tied_by != leader.character_id:
		return null
	if leader.global_position.distance_squared_to(nozzle.global_position) > 9. or helper.global_position.distance_squared_to(tap.global_position) > 16.:
		return null
	return tap if can_work(tap,helper) else null


func available(post: Post, actor: BaseCharacter) -> bool:
	if stage >= Stage.ARMED or (is_instance_valid(_user) and actor != _user):
		return false
	if stage == Stage.TIED:
		return post == tap
	return true


func can_work(post: Post, actor: BaseCharacter) -> bool:
	if not available(post,actor) or post != next_post():
		return false
	return actor.character_id != _tied_by if post == tap else actor.get_pocket_count("detergente") > 0


func prompt(post: Post, actor: BaseCharacter) -> String:
	if not GameState.knows_bucket_control:
		return "HINT_WORKSHOP_MANUAL"
	if stage == Stage.LOOSE and post == tap:
		return "PROMPT_HOSE_FIRST"
	if post == nozzle:
		if can_work(post,actor):
			return "PROMPT_HOSE_TIE"
		for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
			if twin.character_id == InputRouter.CHAR_CONSTANTINO and twin.get_pocket_count("detergente") > 0:
				return "PROMPT_HOSE_TINO"
		return "PROMPT_HOSE_SOAP"
	return "PROMPT_HOSE_TAP" if can_work(post,actor) else "PROMPT_HOSE_OTHER"


func adjust(post: Post, actor: BaseCharacter, progress: float) -> void:
	if not can_work(post,actor):
		return
	_user = actor
	if progress >= .35 and _progress < .35:
		_catch.position = post.position+Vector3.UP*.8
		_catch.tug()
	_progress = progress
	var turn := smoothstep(.33,.84,progress)
	art.pose(1. if post == tap else turn,turn if post == tap else 0.,elapsed)


func release(actor: BaseCharacter) -> void:
	if _user == actor:
		_user = null


func finish(post: Post, actor: BaseCharacter) -> bool:
	if actor != _user or _progress < .99 or not can_work(post,actor):
		return false
	if post == nozzle:
		if not actor.consume_pocket_item("detergente"):
			return false
		stage = Stage.TIED
		_tied_by = actor.character_id
		_helper_time = 5.
		art.pose(1.,0.,elapsed)
		EventBus.onomatopoeia_requested.emit("ONOM_HOSE_HELP",tap.get_prompt_world_pos(),Color("#ffdd80"))
	else:
		stage = Stage.ARMED
		_catch.latch(false)
		art.pose(1.,1.,elapsed)
		EventBus.trap_placed.emit("manguera",nozzle.global_position,actor.character_id)
		EventBus.onomatopoeia_requested.emit("ONOM_HOSE_READY",nozzle.get_prompt_world_pos(),Color("#a4ffc2"))
	_progress = 0.
	_user = null
	EventBus.interactable_used.emit("manguera",post.name,post.global_position)
	return true


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open or GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE]:
		return
	if stage < Stage.ARMED:
		_helper_time = maxf(0.,_helper_time-delta)
		if not is_instance_valid(_user) and _progress > 0.:
			_progress = move_toward(_progress,0.,delta*2.7)
			var turn := smoothstep(.33,.84,_progress)
			art.pose(1. if stage == Stage.TIED else turn,turn if stage == Stage.TIED else 0.,elapsed)
		return
	if GameState.phase != GameState.PHASE_SIEGE:
		return
	if stage == Stage.SPENT:
		if not spray:
			return
		elapsed += delta
		if elapsed < 2.:
			art.pose(1.,1.,elapsed)
			if is_instance_valid(_sliding):
				_check_bins()
		bins.advance(delta)
		spray.pose(elapsed,clampf(DURATION-elapsed,0.,1.))
		if elapsed >= DURATION:
			spray.queue_free()
			spray = null
			return
		if elapsed < .5:
			return
	elif not get_parent().is_open:
		return

	for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		var p := to_local(thief.global_position)
		if absf(p.y) > .24 or p.z < .34 or _soaked.has(thief.get_instance_id()):
			continue
		# Sólo los pies del lado interior. Ni la pasada por el exterior
		# ni una animación de cruce o de otra trampa gastan la carga.
		var jet := stage == Stage.ARMED
		var offset := Vector2(p.x,p.z-1.12) if jet else Vector2(p.x,(p.z-1.4)/1.18)
		if offset.length_squared() > (.75*.75 if jet else 1.) or not thief.can_get_soaked():
			continue
		_soaked[thief.get_instance_id()] = true
		if jet:
			_fire(thief,p)
			break
		spray.splash(p)
		thief.apply_trap_hit("detergente",FOAM,nozzle.global_position)
		EventBus.trap_triggered.emit("detergente",FOAM.moral_damage,"ONOM_SLIP",thief.global_position)
		EventBus.onomatopoeia_requested.emit("ONOM_SLIP",thief.global_position+Vector3.UP*1.92,Color("#b6edff"))


func _check_bins() -> void:
	# Un ladrón desviado por otra trampa o por un gemelo puede errarle.
	if _sliding.state != ThiefNovato.State.TRAPPED_SLIP or _sliding._toy_reaction != "manguera":
		_sliding = null
		return
	var local_speed := global_basis.inverse()*_sliding.velocity
	var radius := (_sliding.collision_shape.shape as CapsuleShape3D).radius + Bins.R
	if local_speed.x <= .2 or to_local(_sliding.global_position).distance_squared_to(Bins.SITES[0]) > radius*radius:
		return
	bins.knock(local_speed)
	_sliding.bump_bins()
	_sliding = null
	EventBus.onomatopoeia_requested.emit("ONOM_CRASH",to_global(Bins.SITES[1]+Vector3.UP*1.68),Color("#ffdc7a"))


func _fire(thief: ThiefNovato, foot: Vector3) -> void:
	stage = Stage.SPENT
	elapsed = 0.
	spray = Spray.new()
	add_child(spray)
	spray.fire(foot+Vector3.UP*.72)
	art.pose(1.,1.,elapsed)
	_sliding = thief
	thief.apply_trap_hit("manguera",BLAST,to_global(Art.TIP))
	var hit := thief.global_position
	EventBus.trap_triggered.emit("manguera",BLAST.moral_damage,"ONOM_HOSE",hit)
	EventBus.onomatopoeia_requested.emit("ONOM_HOSE",hit+Vector3.UP*2.12,Color("#9df6ff"))
	# Se reparte un solo premio con los multiplicadores reales de esta partida.
	var total := GameState.add_exp("trap_tier_2")
	var half := total >> 1
	GameState.twin_exp.maximo += half
	GameState.twin_exp.constantino += total-half
