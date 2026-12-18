class_name InteractiveContainer
extends InteractableBase
## Mueble revisable (aparador/biblioteca) que otorga trampas extra al buscar con E.

@export var reward_trap_id: String = "bolitas"
@export var reward_amount: int = 2
@export var prompt_key: String = "PROMPT_SEARCH_SIDEBOARD"
@export var onom_key: String = "ONOM_FOUND_BOLITAS"
@export var glow_mesh_path: NodePath

var is_searched: bool = false
var lid: Node3D
var slider: Node3D
var drawer := false
var _rest: Vector3
var _open := 0.
var _resume := 0.
const PULL := .269
const BATTERY := "pilas"
const CLOSED := .232
const TRAVEL := .441
var stash: Node3D
const SampleCase := preload("res://scripts/world/sample_case.gd")
var _case: SampleCase
var _sample_light: OmniLight3D
var _searcher: BaseCharacter
var _sample_owner: BaseCharacter
var _closing: Tween
var _glow_mesh: MeshInstance3D = null


func _ready() -> void:
	super._ready()
	_glow_mesh = get_node_or_null(glow_mesh_path) as MeshInstance3D
	reset_interactable()


func bind_drawer(furniture: Node3D, item: Node3D) -> void:
	drawer = true
	lid = furniture.get_node("Cajon")
	stash = item
	stash.visible = false
	_rest = lid.position
	var front := lid.global_position
	front.y = furniture.global_position.y
	global_position = front
	global_rotation.y = lid.global_rotation.y
	interact_radius = 1.33
	if _glow_mesh:
		_glow_mesh.global_position = lid.to_global(Vector3(0,.045,.119))


# El papelito usa una muestra aparte. No repone el botín de un cajón
# ya revisado, ni consume los lugares de la mochila.
func can_sample(actor: BaseCharacter) -> bool:
	if (slider or drawer) and to_local(actor.global_position).z < .08:
		return false
	return not actor.is_captured and not actor.is_hidden and (not is_instance_valid(_searcher) or _searcher == actor)


func begin_sample(actor: BaseCharacter) -> void:
	_sample_owner = actor
	_searcher = actor
	if lid and not _case:
		_case = SampleCase.new()
		add_child(_case)
		_case.select_sample(reward_trap_id)
		_case.hide()
		_sample_light = BaseCharacter.duo_light(Vector3.ZERO)
		_sample_light.omni_range = 2.15
		add_child(_sample_light)
	update_use(actor, 0.)


func can_interact(actor: BaseCharacter) -> bool:
	if _sample_owner == actor:
		return can_sample(actor)
	if reward_trap_id == BATTERY and actor.battery_level >= 98.:
		return false
	return not is_searched and can_sample(actor)


func get_prompt_text(actor: BaseCharacter) -> String:
	if reward_trap_id == BATTERY:
		return tr("PROMPT_SPARE_CELLS") % reward_amount
	if actor and actor.get_free_pocket_slots()==0:
		return tr("ONOM_POCKETS_FULL")
	if prompt_key == "HOUSE_REFILL":
		return "[E] +%d %s" % [reward_amount, tr(ConfigLoader.get_trap_config(reward_trap_id).display_name_key)]
	return tr(prompt_key)


func interact(actor: BaseCharacter) -> bool:
	if is_searched or (is_instance_valid(_searcher) and actor!=_searcher):
		return false
	if reward_trap_id == BATTERY:
		if not can_interact(actor): return false
		actor.restore_battery(reward_amount)
	elif actor.add_pocket_item(reward_trap_id, reward_amount) <= 0:
		return false
	is_searched = true
	if lid:
		stash.visible = false
	if _glow_mesh != null:
		_glow_mesh.visible = false
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit(onom_key, get_prompt_world_pos(), Color("#38bdf8"))
		EventBus.interactable_used.emit("container", name, global_position)
	return true


func _pull(amount: float) -> void:
	_open = amount
	lid.position = _rest + lid.basis.z*(PULL*amount)


func handle_weight(progress: float) -> float:
	var let_go := smoothstep(.85,.99,progress) if drawer else smoothstep(.46,.67,progress)
	return smoothstep(.05,.26,progress)*(1.-let_go)


func grip_position() -> Vector3:
	if drawer:
		return lid.to_global(Vector3(-.054,.015,.078))
	return lid.to_global(Vector3(.141,0,.103) if slider else Vector3(-.075,.086,.305))


func _slide(f: float) -> void:
	lid.position.x = -CLOSED-TRAVEL*f
	slider.position.x = -lid.position.x


func reset_interactable() -> void:
	is_searched = false
	_sample_owner = null
	_searcher = null
	if _case:
		_case.hide()
		_sample_light.hide()
	if lid:
		if _closing: _closing.kill()
		if drawer:
			_pull(0.)
		elif slider:
			_slide(0.)
		else:
			lid.rotation.x = 0.
		stash.visible = false
	if _glow_mesh != null:
		_glow_mesh.visible = true


func update_use(actor: BaseCharacter, progress: float) -> void:
	if not lid or not can_interact(actor):
		return
	if _closing:
		_closing.kill()
		_closing = null
	if _searcher == null and drawer:
		_resume = _open
	_searcher = actor
	var quick := actor.character_id == InputRouter.CHAR_CONSTANTINO
	var lift := smoothstep(.17,.496 if quick else .57,progress)
	if drawer:
		_pull(lerpf(_resume,1.,lift)*(1.-smoothstep(.73,.948,progress)))
	elif slider:
		_slide(lift)
	else:
		lid.rotation.x = -1.59*lift-(.19 if quick else .075)*sin(PI*smoothstep(.53,.72,progress))
	var item: Node3D = _case if _sample_owner else stash
	item.visible = progress > .324 and progress < .96
	var take := smoothstep(.49 if quick else .54,.811 if drawer else .94,progress)
	var pocket := actor.visual_root.to_global(Vector3(.245,.474,-.117))
	var source := Vector3.UP*.416
	if slider:
		# Al quedar libre el hueco entre las hojas la caja se desliza hacia
		# el borde de la repisa antes de levantarla.
		source = Vector3(.095,.406,lerpf(-.223,.084,smoothstep(.345,.582,progress)))
	var from := to_global(source)
	if drawer:
		from = lid.to_global(Vector3(.042,-.026,-.121))
	var size := .95 if reward_trap_id == BATTERY else .41
	if _sample_owner:
		from.y += SampleCase.SIZE.y*.5
		size = 1.
		# La mano de la linterna queda en el cajón. El reflejo apenas
		# alcanza el torso y la lata, sin delatar el contenido del mueble.
		_sample_light.global_position = actor.visual_root.to_global(Vector3(.55,1.33,-.1))
		_sample_light.visible = not GameState.power_on
		_sample_light.light_energy = .86*smoothstep(.0,.169,progress)*(1.-smoothstep(.836,1.,progress))
	item.global_position = from.lerp(pocket,take)
	item.position.y += (.093 if quick else .074)*sin(PI*take)
	item.scale = Vector3.ONE*size*maxf(.001,1.-smoothstep(.833,.965,progress))
	if _glow_mesh: _glow_mesh.visible = progress < .17


func cancel_use(actor: BaseCharacter) -> void:
	if _searcher != actor:
		return
	_sample_owner = null
	_searcher = null
	if _case:
		_case.hide()
		_sample_light.hide()
	if not lid:
		return
	stash.visible = false
	if _glow_mesh: _glow_mesh.visible = not is_searched
	_closing = create_tween()
	if drawer:
		_closing.tween_method(_pull,_open,0.,.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	if slider:
		var fraction := (slider.position.x-CLOSED)/TRAVEL
		_closing.tween_method(_slide,fraction,0.,.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	_closing.tween_property(lid,"rotation:x",0.,.37).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_closing.tween_property(lid,"rotation:x",-.065,.055)
	_closing.tween_property(lid,"rotation:x",0.,.083)


func get_use_seconds(actor: BaseCharacter) -> float:
	if drawer:
		return 1.16 if actor.character_id == InputRouter.CHAR_CONSTANTINO else 1.34
	return 1.05
