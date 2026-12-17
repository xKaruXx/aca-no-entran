extends InteractableBase
## Una mancha por umbral. La reserva de montaje impide gastar dos pilas en 2P.
const Art := preload("res://scripts/traps/shock_art.gd")
const COST := 20.
const LIFE := 28.
const HIT := {"moral_damage":36., "block_seconds":1.8, "onomatopoeia_key":"ONOM_ZAP"}
var age := 0.
var remaining := LIFE
var armed := false
var charge := 0.
var spent := -1.
var _user: BaseCharacter
var _art := Art.new()


func _ready() -> void:
	super._ready()
	add_to_group("rain_puddles")
	interact_radius = 1.25
	prompt_offset = Vector3.UP*.76
	add_child(_art)
	_art.show_state(age,remaining,armed,charge)


func can_interact(actor: BaseCharacter) -> bool:
	if armed or spent>=0. or GameState.phase!=GameState.PHASE_SIEGE or remaining<=0.:
		return false
	if actor.is_captured or actor.is_hidden or actor.is_carrying_chair or actor.is_being_carried:
		return false
	if not is_instance_valid(_user):
		return remaining>get_use_seconds(actor)+.1
	return _user==actor and actor.battery_level>=COST


func get_prompt_text(actor: BaseCharacter) -> String:
	return tr("PROMPT_CHARGE_PUDDLE" if actor.battery_level>=COST else "PROMPT_LOW_CELL")


func get_use_seconds(actor: BaseCharacter) -> float:
	if actor.battery_level<COST:
		return 0.
	return 1.12 if actor.character_id=="maximo" else .74


func get_busy_label() -> String:
	return "PROMPT_BUSY_TRAP"


func update_use(actor: BaseCharacter, progress: float) -> void:
	if can_interact(actor) and actor.battery_level>=COST:
		_user = actor
		charge = progress


func cancel_use(actor: BaseCharacter) -> void:
	if actor == _user:
		_user = null
		charge = 0.


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor) or actor!=_user or actor.battery_level<COST or charge<.99:
		return false
	armed = true
	remaining = LIFE
	actor.battery_level -= COST
	if actor.battery_level<=0.:
		actor._set_flashlight_enabled(false)
	EventBus.survival_state_changed.emit(actor.character_id,actor.battery_level,actor.fear_level)
	EventBus.trap_placed.emit("chispa",global_position,actor.character_id)
	return true


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open or GameState.phase!=GameState.PHASE_SIEGE:
		return
	if spent>=0.:
		spent += delta
		_art.fade_hit(spent)
		if spent>=1.:
			queue_free()
		return
	age += delta
	remaining -= delta
	if remaining<=0.:
		queue_free()
		return
	_art.show_state(age,remaining,armed,charge)
	if not armed:
		return
	for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_squared_to(thief.global_position)>.83*.83 or not thief.can_get_soaked():
			continue
		spent = 0.
		_art.discharge()
		thief.apply_trap_hit("chispa",HIT,global_position)
		EventBus.trap_triggered.emit("chispa",HIT.moral_damage,"ONOM_ZAP",global_position)
		EventBus.onomatopoeia_requested.emit("ONOM_ZAP",global_position+Vector3.UP*2.25,Color("#ffe974"))
		break
