class_name InteractiveRadio
extends InteractableBase
## Radio a pilas sobre el mueble de la tele (apagada por el corte de luz) usable como señuelo sonoro.

@export var decoy_light_path: NodePath
@export var radio_led_path: NodePath

var _cooldown_remaining: float = 0.0
var _active_remaining: float = 0.0
var _decoy_duration: float = 5.5
var _decoy_cooldown: float = 10.0
var _decoy_radius: float = 11.0
var _decoy_light: OmniLight3D = null
var _radio_led: MeshInstance3D = null


func _ready() -> void:
	super._ready()
	if ConfigLoader.is_valid:
		var cfg: Dictionary = ConfigLoader.get_act1_wave_config()
		_decoy_duration = float(cfg.get("radio_decoy_duration", 5.5))
		_decoy_cooldown = float(cfg.get("radio_decoy_cooldown", 10.0))
		_decoy_radius = float(cfg.get("radio_decoy_radius", 11.0))
	_decoy_light = get_node_or_null(decoy_light_path) as OmniLight3D
	_radio_led = get_node_or_null(radio_led_path) as MeshInstance3D
	reset_interactable()


func _process(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)
	if _active_remaining > 0.0:
		_active_remaining = maxf(0.0, _active_remaining - delta)
		if _decoy_light != null:
			_decoy_light.light_energy = 2.0 + sin(Time.get_ticks_msec() * 0.03) * 0.8
		if _active_remaining <= 0.0:
			if _decoy_light != null:
				_decoy_light.visible = false
			if _radio_led != null:
				_radio_led.visible = false


func can_interact(actor: BaseCharacter) -> bool:
	return _cooldown_remaining <= 0.0 and not actor.is_captured and not actor.is_hidden


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_RADIO_DECOY")


func interact(_actor: BaseCharacter) -> bool:
	if _cooldown_remaining > 0.0:
		return false
	_cooldown_remaining = _decoy_cooldown
	_active_remaining = _decoy_duration
	if _decoy_light != null:
		_decoy_light.visible = true
	if _radio_led != null:
		_radio_led.visible = true
	if EventBus != null:
		EventBus.decoy_noise_emitted.emit(global_position, _decoy_radius)
		EventBus.onomatopoeia_requested.emit("ONOM_RADIO_DECOY", get_prompt_world_pos(), Color("#fbbf24"))
		EventBus.interactable_used.emit("radio_decoy", name, global_position)
	return true


func reset_interactable() -> void:
	_cooldown_remaining = 0.0
	_active_remaining = 0.0
	if _decoy_light != null:
		_decoy_light.visible = false
	if _radio_led != null:
		_radio_led.visible = false
