class_name InteractiveRadio
extends InteractableBase
## Radio a pilas sobre el mueble de la tele (apagada por el corte de luz) usable como señuelo sonoro.

@export var decoy_light_path: NodePath
@export var radio_led_path: NodePath

var _speaker := AudioStreamPlayer.new()
var dial: Node3D
var _operator: BaseCharacter
var _spring: Tween
var _cooldown_remaining: float = 0.0
var _active_remaining: float = 0.0
var _decoy_duration: float = 5.5
var _decoy_cooldown: float = 10.0
var _decoy_radius: float = 11.0
var _decoy_light: OmniLight3D = null
var _radio_led: MeshInstance3D = null


func _ready() -> void:
	super._ready()
	add_child(_speaker)
	_speaker.stream = Sfx.clip("radio")
	if ConfigLoader.is_valid:
		var cfg: Dictionary = ConfigLoader.get_act1_wave_config()
		_decoy_duration = float(cfg.get("radio_decoy_duration", 5.5))
		_decoy_cooldown = float(cfg.get("radio_decoy_cooldown", 10.0))
		_decoy_radius = float(cfg.get("radio_decoy_radius", 11.0))
	_decoy_light = get_node_or_null(decoy_light_path) as OmniLight3D
	_radio_led = get_node_or_null(radio_led_path) as MeshInstance3D
	reset_interactable()


func _process(delta: float) -> void:
	if _cooldown_remaining <= 0.0:
		return
	if _speaker.stream_paused != GameState.is_notebook_open:
		_speaker.stream_paused = GameState.is_notebook_open
	if GameState.is_notebook_open:
		return
	_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)
	if _active_remaining > 0.0:
		if _speaker.playing:
			Sfx.localize(_speaker,global_position,-13.,_decoy_radius)
		_active_remaining = maxf(0.0, _active_remaining - delta)
		if _decoy_light != null:
			_decoy_light.light_energy = 2.0 + sin(Time.get_ticks_msec() * 0.03) * 0.8
		if _active_remaining <= 0.0:
			_speaker.stop()
			if _decoy_light != null:
				_decoy_light.visible = false
			if _radio_led != null:
				_radio_led.visible = false
			if dial: _return_dial()


func can_interact(actor: BaseCharacter) -> bool:
	return (not is_instance_valid(_operator) or _operator==actor) and _cooldown_remaining <= 0.0 and not actor.is_captured and not actor.is_hidden


func get_use_seconds(actor: BaseCharacter) -> float:
	return .82 if actor.character_id == InputRouter.CHAR_CONSTANTINO else .94


func grip_position() -> Vector3:
	return dial.to_global(Vector3(0,0,.04)) if dial else global_position+Vector3.UP*.85


func update_use(actor: BaseCharacter, f: float) -> void:
	if not dial or not can_interact(actor): return
	if _spring:
		_spring.kill()
		_spring = null
	_operator = actor
	var quick := actor.character_id == InputRouter.CHAR_CONSTANTINO
	dial.rotation.z = -1.44*smoothstep(.38,.61 if quick else .72,f)
	dial.rotation.z += .18*smoothstep(.66,.80,f)


func cancel_use(actor: BaseCharacter) -> void:
	if _operator != actor: return
	_operator = null
	if dial and _active_remaining <= 0.:
		_return_dial()


func _return_dial() -> void:
	if _spring: _spring.kill()
	_spring = create_tween()
	_spring.tween_property(dial,"rotation:z",0.,.24).set_trans(Tween.TRANS_SINE)


func get_prompt_text(_actor: BaseCharacter) -> String:
	return tr("PROMPT_RADIO_DECOY")


func interact(actor: BaseCharacter) -> bool:
	if _cooldown_remaining > 0.0:
		return false
	_cooldown_remaining = _decoy_cooldown
	_active_remaining = _decoy_duration
	if Sfx.enabled() and _decoy_duration > 0.:
		Sfx.localize(_speaker,global_position,-13.,_decoy_radius)
		_speaker.pitch_scale = _speaker.stream.get_length() / _decoy_duration
		_speaker.stream_paused = false
		_speaker.play()
	if _decoy_light != null:
		_decoy_light.visible = true
	if _radio_led != null:
		_radio_led.visible = true
	if EventBus != null:
		EventBus.decoy_noise_emitted.emit(global_position, _decoy_radius, actor.character_id if actor else "")
		EventBus.onomatopoeia_requested.emit("ONOM_RADIO_DECOY", get_prompt_world_pos(), Color("#fbbf24"))
		EventBus.interactable_used.emit("radio_decoy", name, global_position)
	return true


func reset_interactable() -> void:
	_speaker.stop()
	_operator = null
	if _spring: _spring.kill()
	if dial: dial.rotation.z = 0.
	_cooldown_remaining = 0.0
	_active_remaining = 0.0
	if _decoy_light != null:
		_decoy_light.visible = false
	if _radio_led != null:
		_radio_led.visible = false
