extends InteractableBase
## Dos puestos con sus propios apoyos. Sólo está habilitado el paso actual.
const Casting := preload("res://scripts/traps/tool_mesh.gd")
const TEAL := Color("#308c91")
const RED := Color("#e64b36")
const INK := Color("#21324b")
const GOLD := Color("#efa73e")
const IVORY := Color("#ffedb7")
const REST := Vector3(-.119,.805,.076)
const PIVOT := Vector3(.103,.882,.059)
const PIN := Vector3(.008,.055,.054)
var voice := false
var _lever := MeshInstance3D.new()
var _indicator := StandardMaterial3D.new()
var _pilot := OmniLight3D.new()
var _owner_id: String
var _actor: BaseCharacter
var _progress := 0.


func _ready() -> void:
	super._ready()
	add_to_group("shadow_controls")
	name = "Walkie" if voice else "Foco"
	_owner_id = InputRouter.CHAR_CONSTANTINO if voice else InputRouter.CHAR_MAXIMO
	interact_radius = 1.08
	prompt_offset = Vector3.UP*1.29
	_build()


func reset_interactable() -> void:
	if not voice:
		get_parent().reset_shadow()


func show_state(active: bool, done: bool) -> void:
	_actor = null
	_progress = 0.
	_indicator.emission = (GOLD if voice else Color("#69e7ff")) if active else Color("#71db9c")
	_indicator.emission_energy_multiplier = 2.1 if active else (.66 if done else .025)
	_pilot.visible = active
	_pilot.light_color = Color("#ffd391") if voice else Color("#9fdaff")
	_pose(1. if done else 0.)


func can_interact(actor: BaseCharacter) -> bool:
	if GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE] or get_parent().next_post() != self:
		return false
	if actor.is_hidden or actor.is_captured or actor.is_being_carried or actor.is_carrying_chair or actor.is_paralyzed:
		return false
	var p := to_local(actor.global_position)
	return p.z > .06 and absf(p.y)<.16 and p.length()<=interact_radius and (not is_instance_valid(_actor) or _actor==actor)


func _eligible(actor: BaseCharacter) -> bool:
	return actor.character_id==_owner_id and (voice or actor.battery_level >= get_parent().COST)


func get_prompt_text(actor: BaseCharacter) -> String:
	if actor.character_id != _owner_id:
		return tr("SHADOW_NEED_TINO" if voice else "SHADOW_NEED_MAX")
	if not _eligible(actor):
		return tr("SHADOW_LOW_CELL")
	return tr("SHADOW_RECORD" if voice else "SHADOW_MOUNT")


func get_busy_label() -> String:
	return "SHADOW_RECORDING" if voice else "SHADOW_MOUNTING"


func get_use_seconds(actor: BaseCharacter) -> float:
	if not _eligible(actor):
		return 0.
	return 1.64 if voice else 2.05


func use_stance() -> Vector3:
	return to_global(Vector3(0.,0.,.46))


func approach_distance(actor: BaseCharacter) -> float:
	# Desde la izquierda de la mochila se alcanza primero el aro del foco.
	return actor.global_position.distance_to(use_stance())


func grip_position() -> Vector3:
	return _lever.to_global(PIN)


func brace_position() -> Vector3:
	return to_global(REST)


func update_use(actor: BaseCharacter, p: float) -> void:
	if not can_interact(actor) or not _eligible(actor):
		return
	_actor = actor
	if voice and _progress < .34 and p >= .34:
		actor.speak_line("SHADOW_CALL",.77)
		Sfx.play_at("switch",global_position,-16.,.86)
	_progress = p
	_pose(p)


func cancel_use(actor: BaseCharacter) -> void:
	if _actor == actor:
		_actor = null
		_progress = 0.
		_pose(0.)


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor) or _actor != actor or _progress < .99 or not _eligible(actor):
		return false
	if actor.global_position.distance_to(use_stance()) > .14:
		return false
	get_parent().complete_step(actor)
	return true


func _pose(p: float) -> void:
	_pilot.light_energy = .046 + .152*smoothstep(.015,.18,p)*(1.-smoothstep(.9,1.,p))
	if voice:
		_lever.position.z = PIVOT.z-.022*smoothstep(.30,.38,p)*(1.-smoothstep(.79,.86,p))
	else:
		_lever.rotation.z = -.99*smoothstep(.31,.80,p)


func _build() -> void:
	var base := Casting.new()
	# Apoyo izquierdo y pie de la abrazadera a la altura de la mano.
	base.turn(REST,Vector3.BACK,[-.153,.021,0,.02],INK)
	base.ball(REST,.044,TEAL)
	base.turn(PIVOT,Vector3.BACK,[-.137,.063,-.022,.062,0.,.042,0.,0.],GOLD)
	if voice:
		# Micrófono redondeado con antena, parrilla y cable en espiral.
		for x in [-.068,.068]:
			base.tube([Vector3(x,.762,-.286),Vector3(x,.725,-.221),Vector3(x,.719,-.066)],.019,GOLD)
		base.turn(Vector3(0.,.714,-.072),Vector3.UP,[0.,0.,.001,.124,.022,.126,.035,.107,.035,0.],RED)
		base.turn(Vector3(0,.74,-.072),Vector3.UP,[0.,0.,.005,.096,.037,.114,.245,.108,.28,.093,.283,0.],INK)
		base.turn(Vector3(0,.74,-.072),Vector3.UP,[.041,.115,.052,.117,.231,.112,.244,.107],TEAL)
		for i in 5:
			var y := .815+i*.023
			base.tube([Vector3(-.061,y,.03),Vector3(0,y,.046),Vector3(.058,y,.03)],.007,INK)
		base.turn(Vector3(-.055,1.,-.073),Vector3.UP,[0.,.027,.055,.024,.077,.012,.257,.008,.26,0.],INK)
		base.ball(Vector3(-.055,1.26,-.073),.018,RED)
		var cable := PackedVector3Array([Vector3(.035,.76,-.076)])
		for i in 62:
			var f := i/61.
			cable.append(Vector3(.035+.18*f+.015*cos(i),.739-.14*sin(f*PI)+.015*sin(i),-.08-.113*f))
		base.tube(cable,.009,INK)
	else:
		# Linterna de camping con reflector, cantoneras y dos flejes al perchero.
		var center := Vector3(0.,.982,-.087)
		var beam := Vector3(.49,.37,.79).normalized()
		base.turn(center,beam,[-.155,0.,-.151,.069,-.116,.078,.03,.081,.086,.119,.13,.122,.135,0.],TEAL)
		base.turn(center,beam,[.086,.12,.116,.127,.136,.124,.139,.088],GOLD)
		base.turn(center,beam,[.131,.089,.145,.086,.164,.055,.17,0.],IVORY)
		for y in [.772,.895]:
			base.tube([Vector3(-.04,y,-.41),Vector3(0,y,-.11),Vector3(.107,y,-.045)],.025,INK)
		base.tube([Vector3(-.132,.804,-.063),center,Vector3(.103,.882,-.047)],.018,GOLD)
	var mount := MeshInstance3D.new()
	mount.mesh = base.finish()
	add_child(mount)
	var lever := Casting.new()
	lever.tube([Vector3.ZERO,Vector3(0.,0.,.028),PIN],.017,INK)
	lever.turn(PIN,Vector3.RIGHT,[-.073,0.,-.072,.021,.072,.021,.073,0.],RED)
	lever.ball(PIN+Vector3.RIGHT*.071,.022,IVORY)
	_lever.mesh = lever.finish()
	_lever.position = PIVOT
	add_child(_lever)
	var diode := Casting.new()
	diode.ball(Vector3(0.,1.011,.034) if voice else Vector3(.081,1.044,.031),.032,IVORY)
	var bulb := MeshInstance3D.new()
	bulb.mesh = diode.finish()
	_indicator.emission_enabled = true
	_indicator.albedo_color = Color("#c4c698")
	bulb.material_override = _indicator
	add_child(bulb)
	_pilot.position = Vector3(-.23,1.16,.315)
	_pilot.omni_range = 1.18
	_pilot.omni_attenuation = 1.47
	_pilot.light_specular = .29
	add_child(_pilot)
