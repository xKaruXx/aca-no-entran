class_name TrapBase
extends Area3D
const HOME_ART := preload("res://scripts/world/home_furniture.gd")
## Trampas de piso y objetos del entorno. El balance y los efectos se definen por tipo.

@export var trap_id: String = "bolitas"

@onready var trigger_shape: CollisionShape3D = $TriggerShape
@onready var bolitas_visual: Node3D = $BolitasVisual
@onready var silla_visual: Node3D = $SillaVisual
@onready var detergente_visual: Node3D = $DetergenteVisual
@onready var chair_blocker: StaticBody3D = $ChairBlocker
@onready var chair_blocker_shape: CollisionShape3D = $ChairBlocker/CollisionShape3D

var _trap_cfg: Dictionary = {}
var _charges_left: int = 1
var _retrigger_cooldown: float = 1.5
var _onomatopoeia_key: String = "ONOM_SLIP"
var _accent_color: Color = Color.WHITE
var _cooldown_by_thief_id: Dictionary = {}
var _is_setup: bool = false
var placer_id := ""
var notice_chance := 0.0
var _scatter: Node3D
var _chair: MeshInstance3D
var _noticed := {}
var recycled := false
var _chain_cooldown := .0
var _fan_available := false


func _ready() -> void:
	add_to_group("floor_traps")
	for original in silla_visual.get_children():
		original.hide()
	_chair = HOME_ART.spawn(silla_visual,"Silla",Vector3.UP*.425)
	setup(trap_id)


func setup(p_trap_id: String) -> void:
	trap_id = p_trap_id
	_chain_cooldown = 0.
	set_collision_mask_value(15,trap_id in ["alarma","harina"])
	if not ConfigLoader.is_valid:
		push_error("[TrapBase] FAIL FAST: ConfigLoader no es valido.")
		return

	_trap_cfg = ConfigLoader.get_trap_config(trap_id)
	if _trap_cfg.is_empty():
		return

	_charges_left = int(_trap_cfg.get("charges", 1))
	_fan_available = trap_id == "harina" and placer_id == InputRouter.CHAR_MAXIMO
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	if placer_id == "maximo" and prog != null and prog.has_method("has_skill") and bool(prog.call("has_skill", "maximo", "a", 1)):
		_charges_left += 1
	if recycled:
		_charges_left = 1
	_retrigger_cooldown = float(_trap_cfg.get("retrigger_cooldown", 1.5))
	_onomatopoeia_key = str(_trap_cfg.get("onomatopoeia_key", "ONOM_SLIP"))
	_accent_color = Color(str(_trap_cfg.get("color", "#ffffff")))

	if trigger_shape != null and trigger_shape.shape is CylinderShape3D:
		var cyl: CylinderShape3D = (trigger_shape.shape as CylinderShape3D).duplicate() as CylinderShape3D
		cyl.radius = float(_trap_cfg.get("trigger_radius", 1.0))
		trigger_shape.shape = cyl

	if _scatter:
		_scatter.queue_free()
	_notice_reset()
	if trap_id in GameState.TRAP_ORDER:
		var precise := placer_id == InputRouter.CHAR_MAXIMO
		_scatter = preload("res://scripts/traps/scatter.gd").new()
		add_child(_scatter)
		_scatter.build(trap_id, float(_trap_cfg.trigger_radius), precise)
		if recycled and trap_id == "red":
			_scatter.toy.get_child(1).hide()
	_apply_visual_variant()
	_is_setup = true


# Las pilas admiten un impulso extra por montaje, aunque la trampa
# tenga varias cargas de harina. El paquete queda armado en el piso.
func fan_gas(source: Vector3) -> bool:
	if not _fan_available or _charges_left <= 0 or is_queued_for_deletion():
		return false
	_fan_available = false
	var facing := source-global_position
	if facing.length_squared() > .01:
		_scatter.toy.rotation.y = atan2(facing.x,facing.z)
	_scatter.toy.activate(false)
	EventBus.onomatopoeia_requested.emit("ONOM_FAN_GAS",global_position+Vector3.UP*1.2,Color("#a8fca5"))
	return true


func _notice_reset() -> void:
	_noticed.clear()
	notice_chance = 0.0
	if placer_id in InputRouter.PLAYABLE_IDS and (trap_id in GameState.TRAP_ORDER or trap_id == "alfombra"):
		notice_chance = float(ConfigLoader.get_character_config(placer_id).get("trap_notice_chance", 0.0))
		if placer_id==InputRouter.CHAR_MAXIMO and ProgressionManager.has_skill(placer_id,"a",2):
			notice_chance *= .5


# Una sola oportunidad de reaccionar por ladrón. El charco sigue ahí para el siguiente.
func _spots_trap(thief: ThiefNovato, id: int) -> bool:
	if _noticed.has(id):
		return _noticed[id]
	var toward := (global_position - thief.global_position).normalized()
	var looking := -thief.visual_root.global_basis.z.dot(toward) > 0.55
	var chance := notice_chance if GameState.power_on or thief.torch_lit() else notice_chance * 0.12
	_noticed[id] = looking and randf() < thief.notice_chance(trap_id,global_position,chance)
	if _noticed[id]:
		EventBus.onomatopoeia_requested.emit("ONOM_SPOTTED_TRAP", thief.global_position + Vector3.UP * 1.7, Color("#ffc84a"))
	return _noticed[id]


func _physics_process(delta: float) -> void:
	if not _is_setup or _charges_left <= 0 or GameState.phase != GameState.PHASE_SIEGE or GameState.is_notebook_open:
		return

	var expired_ids: Array[int] = []
	for key: Variant in _cooldown_by_thief_id.keys():
		var thief_id: int = int(key)
		var rem: float = float(_cooldown_by_thief_id[thief_id]) - delta
		if rem <= 0.0:
			expired_ids.append(thief_id)
		else:
			_cooldown_by_thief_id[thief_id] = rem
	for eid: int in expired_ids:
		_cooldown_by_thief_id.erase(eid)

	_chain_cooldown = maxf(0.,_chain_cooldown-delta)
	for body: Node3D in get_overlapping_bodies():
		if body is RigidBody3D and _chain_cooldown<=0. and _piece_hits(body):
			_trigger_on_thief(null)
			return
		if not (body is ThiefNovato):
			continue
		var thief: ThiefNovato = body as ThiefNovato
		if not thief.can_trigger_trap():
			continue
		# Los pies deben alcanzar el dibujo de la trampa. El cuerpo detecta antes por el radio de su cápsula.
		if thief.global_position.distance_to(global_position)>_reach():
			continue
		var id: int = thief.get_instance_id()
		if _cooldown_by_thief_id.has(id) or _spots_trap(thief, id):
			continue

		_trigger_on_thief(thief)
		if _charges_left <= 0:
			break


func _reach() -> float:
	if trap_id in ["red","alarma","harina"]:
		return .72
	return float(_trap_cfg.trigger_radius)+(.35 if trap_id=="silla" else 0.)


func _piece_hits(body: RigidBody3D) -> bool:
	# El cascabel y el paquete sólo reaccionan al impacto de una pieza
	# despedida por otra trampa, no a objetos quietos en su área de aviso.
	if trap_id not in ["alarma","harina"] or not body.get_parent().is_in_group("loose_toys"):
		return false
	if body.get_meta("chain_used",false) or body.linear_velocity.length_squared()<.49:
		return false
	var to_toy := global_position+Vector3.UP*.09-body.global_position
	if to_toy.length_squared()>.27*.27 or to_toy.dot(body.linear_velocity)<=0.:
		return false
	var ray := PhysicsRayQueryParameters3D.create(body.global_position,body.global_position+to_toy,1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return false
	body.set_meta("chain_used",true)
	return true


func _linked_target() -> ThiefNovato:
	for actor in get_overlapping_bodies():
		if actor is ThiefNovato and actor.can_trigger_trap() and not _cooldown_by_thief_id.has(actor.get_instance_id()):
			if actor.global_position.distance_to(global_position)<=_reach():
				return actor
	return null


func _chain_neighbor() -> void:
	# Una sola pieza vecina. Una superficie sin nadie encima no gasta
	# su carga ni golpea a distancia. La alarma y la nube son autónomas.
	var at := global_position+Vector3.UP*.12
	var best := 2.
	var linked: TrapBase
	var target: ThiefNovato
	for other: TrapBase in get_tree().get_nodes_in_group("floor_traps"):
		if other==self or other._charges_left<=0 or other._chain_cooldown>0. or other.is_queued_for_deletion():
			continue
		var d := other.global_position.distance_to(global_position)
		if d>best:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,other.global_position+Vector3.UP*.12,1)
		if get_world_3d().direct_space_state.intersect_ray(ray):
			continue
		var victim := other._linked_target()
		if not victim and other.trap_id not in ["alarma","harina"]:
			continue
		linked = other
		best = d
		target = victim
	if linked:
		linked._trigger_on_thief(target,true)


func _trigger_on_thief(thief: ThiefNovato, linked := false) -> void:
	if _charges_left<=0 or (not thief and trap_id not in ["alarma","harina"]):
		return
	if trap_id=="detergente" and not _scatter.can_slip(thief):
		return
	_chain_cooldown = _retrigger_cooldown
	var bonus_mult: float = 1.0
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	if placer_id == "maximo" and prog != null and prog.has_method("get_attribute_bonus"):
		bonus_mult += float(prog.call("get_attribute_bonus", "maximo", "ingenio"))
	var level = get_tree().get_first_node_in_group("wave_director").house
	if trap_id == "silla" and _charges_left == 1:
		var fallen := preload("res://scripts/traps/loose_pieces.gd").new()
		level.add_child(fallen)
		fallen.topple(_chair,thief.global_position)
	elif trap_id in ["bolitas","bloques"]:
		var pieces := preload("res://scripts/traps/loose_pieces.gd").new()
		level.add_child(pieces)
		pieces.scatter(_scatter,thief.global_position,thief.velocity,_charges_left)
	elif trap_id in ["harina","alarma"]:
		if _charges_left == 1:
			_scatter.reparent(level)
		_scatter.toy.activate(_charges_left == 1)
	elif trap_id == "red" and _charges_left == 2:
		_scatter.toy.unfold()
	elif trap_id == "alfombra":
		var rug := get_tree().get_first_node_in_group("folding_rug")
		if rug:
			rug.step_on(thief.global_position,_charges_left==1)
	elif trap_id == "detergente":
		_scatter.splash(thief.global_position,thief.velocity)
		if _charges_left==1:
			_scatter.reparent(level)
			_scatter.drying = true
	var victims: Array[ThiefNovato] = []
	if thief:
		victims.append(thief)
	if linked or not thief:
		EventBus.onomatopoeia_requested.emit("ONOM_CHAIN",global_position+Vector3.UP*1.85,Color("#90e5bd"))
	if trap_id == "harina":
		for other: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
			if other == thief or _cooldown_by_thief_id.has(other.get_instance_id()) or not other.can_trigger_trap() or global_position.distance_to(other.global_position) > float(_trap_cfg.cloud_radius):
				continue
			var query := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP, other.global_position+Vector3.UP, 1)
			if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				victims.append(other)
	var ambush := false
	var trio := false
	if trap_id=="red" and placer_id==InputRouter.CHAR_MAXIMO and not linked:
		var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
		if dog and dog.try_grip_at_net(thief,self):
			trio = true
			bonus_mult *= 2.
	for victim in victims:
		_cooldown_by_thief_id[victim.get_instance_id()] = _retrigger_cooldown
		if victim.consume_ambush(placer_id):
			ambush = true
		victim.apply_trap_hit(trap_id, _trap_cfg, global_position, bonus_mult)
		if trap_id=="detergente":
			_scatter.register_slip(victim)
		_noticed.erase(victim.get_instance_id())
	# Un solo premio por activación, aunque la nube de harina alcance a varios.
	if trio:
		GameState.add_exp("combo_trio")
		EventBus.onomatopoeia_requested.emit("ONOM_FULL_TEAM",global_position+Vector3.UP*2.1,Color("#ffd778"))
	elif ambush:
		GameState.reward_twin("maximo", "twin_ambush")
		GameState.reward_twin("constantino", "twin_ambush")
		EventBus.onomatopoeia_requested.emit("ONOM_TWIN_AMBUSH",global_position+Vector3.UP*2.1,Color("#ffd778"))
	if trap_id == "alarma":
		EventBus.decoy_noise_emitted.emit(global_position, float(_trap_cfg.sound_radius), "")
	if trap_id in preload("res://scripts/traps/toy_feedback.gd").EFFECTS:
		var fx := preload("res://scripts/traps/toy_feedback.gd").new()
		level.add_child(fx)
		var point := global_position
		if trap_id not in ["alarma","harina","silla"]:
			point = Vector3(thief.global_position.x,global_position.y,thief.global_position.z)
		fx.start(trap_id,point,float(_trap_cfg.get("cloud_radius",1.0)))

	var moral_damage: float = float(_trap_cfg.get("moral_damage", 30.0)) * bonus_mult
	if EventBus != null:
		EventBus.trap_triggered.emit(trap_id, moral_damage if not victims.is_empty() else 0., _onomatopoeia_key, global_position)
		EventBus.onomatopoeia_requested.emit(_onomatopoeia_key, global_position + Vector3(0.0, 1.4, 0.0), _accent_color)

	if placer_id == InputRouter.CHAR_MAXIMO and not victims.is_empty():
		GameState.reward_twin(placer_id, "trap_tier_1")
	_charges_left -= 1
	if thief and not linked and placer_id==InputRouter.CHAR_MAXIMO and ProgressionManager.has_skill(placer_id,"a",3):
		_chain_neighbor()
	if _charges_left <= 0:
		if not recycled and trap_id in GameState.TRAP_ORDER:
			var scraps := preload("res://scripts/traps/remnants.gd").new()
			scraps.source_id = trap_id
			get_parent().add_child(scraps)
			scraps.global_position = global_position
		queue_free()


func _apply_visual_variant() -> void:
	var is_bolitas: bool = trap_id == "bolitas"
	var is_silla: bool = trap_id == "silla"
	var is_detergente: bool = trap_id == "detergente"

	if bolitas_visual != null:
		bolitas_visual.visible = is_bolitas
	if silla_visual != null:
		silla_visual.visible = is_silla
	if detergente_visual != null:
		detergente_visual.visible = is_detergente

	if chair_blocker_shape != null:
		chair_blocker_shape.disabled = not is_silla
	if chair_blocker != null:
		chair_blocker.collision_layer = 1 if is_silla else 0
		chair_blocker.collision_mask = 1 if is_silla else 0
