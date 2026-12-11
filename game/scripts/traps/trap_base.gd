class_name TrapBase
extends Area3D
## Trampa Tier 1 data-driven (Bolitas, Silla, Detergente) configurable desde balance_config.json.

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


func _ready() -> void:
	setup(trap_id)


func setup(p_trap_id: String) -> void:
	trap_id = p_trap_id
	if not ConfigLoader.is_valid:
		push_error("[TrapBase] FAIL FAST: ConfigLoader no es valido.")
		return

	_trap_cfg = ConfigLoader.get_trap_config(trap_id)
	if _trap_cfg.is_empty():
		return

	_charges_left = int(_trap_cfg.get("charges", 1))
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	if prog != null and prog.has_method("has_skill") and bool(prog.call("has_skill", "maximo", "a", 1)):
		_charges_left += 1
	_retrigger_cooldown = float(_trap_cfg.get("retrigger_cooldown", 1.5))
	_onomatopoeia_key = str(_trap_cfg.get("onomatopoeia_key", "ONOM_SLIP"))
	_accent_color = Color(str(_trap_cfg.get("color", "#ffffff")))

	if trigger_shape != null and trigger_shape.shape is CylinderShape3D:
		var cyl: CylinderShape3D = (trigger_shape.shape as CylinderShape3D).duplicate() as CylinderShape3D
		cyl.radius = float(_trap_cfg.get("trigger_radius", 1.0))
		trigger_shape.shape = cyl

	_apply_visual_variant()
	_is_setup = true


func _physics_process(delta: float) -> void:
	if not _is_setup or _charges_left <= 0:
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

	for body: Node3D in get_overlapping_bodies():
		if not (body is ThiefNovato):
			continue
		var thief: ThiefNovato = body as ThiefNovato
		if thief.is_fleeing():
			continue
		var id: int = thief.get_instance_id()
		if _cooldown_by_thief_id.has(id):
			continue

		_trigger_on_thief(thief, id)
		if _charges_left <= 0:
			break


func _trigger_on_thief(thief: ThiefNovato, thief_instance_id: int) -> void:
	_cooldown_by_thief_id[thief_instance_id] = _retrigger_cooldown
	var bonus_mult: float = 1.0
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	if prog != null and prog.has_method("get_attribute_bonus"):
		bonus_mult += float(prog.call("get_attribute_bonus", "maximo", "ingenio"))
	thief.apply_trap_hit(trap_id, _trap_cfg, global_position, bonus_mult)

	var moral_damage: float = float(_trap_cfg.get("moral_damage", 30.0)) * bonus_mult
	if EventBus != null:
		EventBus.trap_triggered.emit(trap_id, moral_damage, _onomatopoeia_key, global_position)
		EventBus.onomatopoeia_requested.emit(_onomatopoeia_key, global_position + Vector3(0.0, 1.4, 0.0), _accent_color)

	_charges_left -= 1
	if _charges_left <= 0:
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
