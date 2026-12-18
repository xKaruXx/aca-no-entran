extends InteractableBase
## La emisora queda colgada del hall. El auto y la batería conservan su estado
## si Tino suelta el mando o un ladrón lo alcanza.
const Solid := preload("res://scripts/characters/grip_solid.gd")
const Casting := preload("res://scripts/traps/tool_mesh.gd")
const COST := 15.
const RUNTIME := 30.
const PICKUP := .76
const RETURN := .41
const REST := Vector3(.32,.81,.103)
const POWER := Vector3(-.32,.81,.103)
# Del lado del living, a la vista y con una salida recta por el umbral.
const PARK := Vector3(3.11,.015,1.82)
var car := preload("res://scripts/traps/rc_car.gd").new()
var armed := false
var charge := RUNTIME
var reach := 0.
var _user: BaseCharacter
var _pad := MeshInstance3D.new()
var _pack := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _stopping := false


func _ready() -> void:
	super._ready()
	name = "Emisora"
	add_to_group("rc_station")
	interact_radius = 1.17
	prompt_offset = Vector3.UP*1.32
	add_child(car)
	_build()
	reset_interactable()


func reset_interactable() -> void:
	armed = false
	charge = RUNTIME
	_user = null
	_rest()
	car.reset_car(to_global(PARK))


func _rest() -> void:
	reach = 0.
	_stopping = false
	_pad.position = REST
	_pad.rotation = Vector3.ZERO
	_pack.position = POWER
	_pack.rotation = Vector3.ZERO
	_light.visible = charge > 0.
	_light.light_color = Color("#ffd467") if armed else Color("#73d7ff")


func driving() -> bool:
	return car.is_in_group("rc_driven")


func use_stance() -> Vector3:
	return to_global(Vector3(REST.x if armed else POWER.x,0.,.49))


func can_interact(actor: BaseCharacter) -> bool:
	if GameState.phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]:
		return false
	if actor.is_captured or actor.is_being_carried or actor.is_hidden or actor.is_paralyzed or actor.is_carrying_chair:
		return false
	if is_instance_valid(_user):
		if actor!=_user or not actor.is_controlled:
			return false
	elif charge<=0.:
		return false
	var p := to_local(actor.global_position)
	return p.z>.085 and absf(p.y)<.14 and p.length()<=interact_radius


func get_prompt_text(actor: BaseCharacter) -> String:
	if armed:
		return tr("RC_TAKE" if actor.character_id=="constantino" else "RC_TINO")
	if actor.character_id!="maximo":
		return tr("RC_MAX")
	return tr("RC_ARM" if actor.battery_level>=COST else "RC_LOW")


func get_use_seconds(actor: BaseCharacter) -> float:
	if armed:
		return PICKUP + charge + RETURN if actor.character_id=="constantino" else 0.
	return 1.78 if actor.character_id=="maximo" and actor.battery_level>=COST else 0.


func get_busy_label() -> String:
	return "RC_PILOT" if armed else "RC_WIRING"


func advance(actor: BaseCharacter, dt: float) -> void:
	if not armed or not actor.is_controlled:
		return
	if not _stopping and InputRouter.is_back_just_pressed(actor.character_id):
		_stopping = true
		actor._busy_timer = minf(actor._busy_timer,RETURN)
	if _stopping or actor._busy_timer<=RETURN:
		car.stop()
		return
	if actor._busy_total-actor._busy_timer < PICKUP:
		return
	charge = maxf(0.,charge-dt)
	car.drive(actor,dt,charge/RUNTIME)


func update_use(actor: BaseCharacter, p: float) -> void:
	_user = actor
	var elapsed := actor._busy_total-actor._busy_timer
	reach = smoothstep(.31,.61,elapsed)*smoothstep(0.,.28,actor._busy_timer)
	var lift := smoothstep(.55,PICKUP,elapsed)*smoothstep(.14,RETURN,actor._busy_timer)
	if armed:
		# Primero desenganchar, después bajar la emisora al pecho.
		var carry := smoothstep(.45,1.,lift)
		_pad.position = REST+Vector3(0.,.055*lift-.18*carry,.142*lift)
		_pad.rotation = Vector3(-.38*lift,0.,-.15*car.turn*lift)
	else:
		var pull := lift*(1.-smoothstep(.62,.8,p))
		_pack.position = POWER+Vector3(0.,.02,.079)*pull
		_pack.rotation.x = -.2*pull


func interact(actor: BaseCharacter) -> bool:
	if _user!=actor or actor.global_position.distance_to(use_stance())>.14:
		return false
	if armed:
		if not _stopping:
			charge = 0.
			EventBus.onomatopoeia_requested.emit("RC_FLAT",get_prompt_world_pos(),Color("#ffc278"))
		return true
	if actor.character_id!="maximo" or actor.battery_level<COST:
		return false
	actor.battery_level -= COST
	if actor.battery_level<=0.:
		actor._set_flashlight_enabled(false)
	EventBus.survival_state_changed.emit(actor.character_id,actor.battery_level,actor.fear_level)
	armed = true
	Sfx.play_at("switch",global_position,-14.,1.21)
	EventBus.trap_placed.emit("auto_rc",car.global_position,actor.character_id)
	EventBus.onomatopoeia_requested.emit("RC_TINO",get_prompt_world_pos(),Color("#ffde7d"))
	if GameState.phase==GameState.PHASE_PREP and InputRouter.coop_mode==InputRouter.MODE_1P and actor.is_controlled:
		InputRouter.set_active_character("constantino")
	return true


func cancel_use(actor: BaseCharacter) -> void:
	if _user==actor:
		car.stop()
		_user = null
		_rest()


func pose(_actor: BaseCharacter, p: float, cfg: Dictionary) -> void:
	var grips := {}
	var device := _pad if armed else _pack
	for side in ["Right","Left"]:
		var sign_x := 1. if side=="Right" else -1.
		var center := device.to_global(Vector3(sign_x*.111,-.014,.006))
		var y := device.global_basis.y
		var grip := Solid.capsule(center-y*.048,center+y*.047,.022)
		grips[side] = {"target":center,"axis":y,"grip":"hold","weight":reach,"solid":grip}
	if not armed:
		grips.Right.target += _pad.global_basis.y*.024*sin(3.*TAU*p)*reach
	cfg.contacts = grips
	cfg.head_pitch_add = (-.025 if armed else .085)*reach
	cfg.spine_lean_add = (.016 if armed else .05)*reach


func _build() -> void:
	var ink := Color("#223653")
	var gold := Color("#ffc056")
	var red := Color("#f05635")
	var shell := Casting.new()
	shell.turn(Vector3.ZERO,Vector3.RIGHT,[-.107,0.,-.096,.054,.096,.054,.107,0.],red)
	shell.turn(Vector3(0.,.051,0.),Vector3.UP,[0.,.025,.012,.024,.159,.006,.17,0.],ink)
	shell.ball(Vector3(0.,.22,0.),.017,gold)
	for x in [-.11,.11]:
		shell.turn(Vector3(x,0,.006),Vector3.UP,[-.093,0.,-.085,.021,.04,.026,.052,0.],ink)
		shell.ball(Vector3(x*.58,.035,.042),.021,gold)
		shell.turn(Vector3(x*.58,.035,.042),Vector3.BACK,[.01,.012,.026,.013,.03,0.],ink)
	_pad.mesh = shell.finish()
	add_child(_pad)
	var cells := Casting.new()
	for x in [-.11,-.054,0.,.054,.11]:
		var at := Vector3(x,0.,0.)
		cells.turn(at,Vector3.UP,[-.085,0.,-.078,.024,.035,.024,.036,0.],ink)
		cells.turn(at,Vector3.UP,[.034,0.,.034,.024,.063,.024,.064,.011,.073,.01,.073,0.],gold)
		cells.tube(PackedVector3Array([at+Vector3(0.,.003,.024),at+Vector3(0.,.024,.024)]),.004,gold)
		cells.tube(PackedVector3Array([at+Vector3(-.01,.014,.024),at+Vector3(.01,.014,.024)]),.004,gold)
	_pack.mesh = cells.finish()
	add_child(_pack)
	var mount := Casting.new()
	mount.tube(PackedVector3Array([POWER,Vector3(0.,.73,.074),REST]),.011,red)
	for at in [POWER,REST]:
		mount.turn(at+Vector3.FORWARD*.114,Vector3.BACK,[-.045,0.,-.044,.17,.018,.18,.042,.155,.042,0.],ink)
		for x in [-.076,.076]:
			mount.tube(PackedVector3Array([Vector3(at.x+x,.784,0.),Vector3(at.x+x,.721,.104),Vector3(at.x+x,.752,.146)]),.013,gold)
	var hook := MeshInstance3D.new()
	hook.mesh = mount.finish()
	add_child(hook)
	_light.position = Vector3(0.,1.24,.19)
	_light.light_specular = .16
	_light.omni_range = 1.6
	_light.light_energy = .28
	add_child(_light)
