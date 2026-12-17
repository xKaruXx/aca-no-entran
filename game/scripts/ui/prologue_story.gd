extends "res://scripts/ui/prologue_stage.gd"
## Planos 2 a 6. Todos los tiempos son locales al plano.
const Room := preload("res://scripts/world/prologue_room.gd")
const Street := preload("res://scripts/world/prologue_street.gd")
const Passenger := preload("res://scripts/characters/vehicle_passenger.gd")
const Reaction := preload("res://scripts/characters/prologue_reaction.gd")
const Pet := preload("res://scripts/characters/prologue_tiimo.gd")
const Phones := preload("res://scripts/characters/prologue_phones.gd")
const Pact := preload("res://scripts/characters/prologue_pact.gd")
const Sound := preload("res://scripts/ui/prologue_sound.gd")
const ANSWER := [0.,2.63,2.05,2.55,2.9,2.6]

var room: Room
var street: Street
var dog: Pet
var poses: Array[Reaction] = []
var closeup: Node3D
var sound: Sound
var _steps: Array[Callable] = []


func build() -> void:
	_steps.append(_script_dialogue)
	if panel in [1,4]:
		_steps.append(_start_street)
	if panel!=4:
		_steps.append(_interior)
		_steps.append(_dress)
	if not preparing:
		finish_build()


func prepare_step() -> void:
	if not _steps.is_empty():
		var task: Callable = _steps.pop_front()
		task.call()
		return
	present(0.)
	render_target_update_mode = SubViewport.UPDATE_ONCE
	preparing = false


func finish_build() -> void:
	while not _steps.is_empty():
		prepare_step()
	if preparing:
		prepare_step()


func _script_dialogue() -> void:
	var delay := Vector2.ONE*Passenger.DEPART if panel==1 else Vector2.ZERO
	var cue: float = ANSWER[panel]
	var reply_end: float = [0.,4.91,3.61,5.3,Passenger.EXIT-.11,4.17][panel]
	_dialogue(delay+Vector2(Room.CUT+.15 if panel==2 else .12,cue),
			delay+Vector2(cue-.14,reply_end))
	env.tonemap_exposure = .84
	env.ambient_light_color = Color("#afcafa")
	env.ambient_light_energy = .26


func _start_street() -> void:
	street = Street.new()
	street.panel = panel
	street.staged = true
	add_child(street)
	_steps = street.build_steps() + _steps


func _interior() -> void:
	room = Room.new()
	add_child(room)
	var clip := "familia/Sitting_Idle" if panel==2 else "familia/Idle"
	_cast("maximo",Vector3.ZERO,1.28,0.,clip)
	_cast("constantino",Vector3.ZERO,1.31,0.,clip)
	players.constantino.advance(.71)
	if panel in [1,2]:
		for id in actors:
			var sk := actors[id].find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
			var pose := Reaction.new()
			pose.actor = id
			pose.seated = panel == 2
			sk.add_child(pose)
			pose.setup_from_skeleton(sk)
			poses.append(pose)
	if panel != 3:
		dog = Pet.new()
		add_child(dog)


func _dress() -> void:
	match panel:
		1:
			faces.maximo.blink_time = 1.26
			faces.constantino.blink_time = 2.18
			room.farewell_window()
			actors.maximo.position = Vector3(-.65,0,.94)
			actors.constantino.position = Vector3(.64,0,.97)
			actors.maximo.rotation.y = PI-.18
			actors.constantino.rotation.y = PI+.19
			dog.setup(Vector3(0,.78,.61),PI,.46)
		2:
			# El reflejo del apagón ya cierra los ojos de ambos a los 0,66 s.
			faces.maximo.blink_time = 2.83
			faces.constantino.blink_time = 3.49
			room.blackout()
			actors.maximo.position = Vector3(-1.07,.199,.32)
			actors.constantino.position = Vector3(-.47,.206,.075)
			actors.maximo.rotation.y = .59
			actors.constantino.rotation.y = .5
			dog.setup(Vector3(1.07,0,.14),2.03,.5)
			_sun(Vector3(-37,-28,0),Color("#759bdc"),.16,true)
			_sun(Vector3(-22,137,0),Color("#68a3ff"),.7,false)
		3:
			faces.maximo.blink_time = 1.67
			faces.constantino.blink_time = 1.86
			room.phones()
			env.ambient_light_energy = .13
			env.tonemap_exposure = .67
			_sun(Vector3(-27,-37,0),Color("#85afff"),.17,true)
			_sun(Vector3(-17,144,0),Color("#75adff"),1.06,false)
			closeup = Phones.new()
		5:
			faces.maximo.blink_time = 1.56
			room.pact()
			_sun(Vector3(-22,-24,0),Color("#ffe3be"),.92,true)
			_sun(Vector3(-14,172,0),Color("#ffc16b"),1.78,false)
			closeup = Pact.new()
			dog.setup(Vector3(0,.40,.51),0.,.5)
	if closeup:
		add_child(closeup)
		closeup.setup(actors.maximo,actors.constantino)
	if panel in [2,3,5]:
		sound = Sound.new()
		add_child(sound)
		sound.setup(panel,1.86 if panel==3 else ANSWER[panel])


func panoramic(t: float) -> bool:
	return (panel==1 and t<Passenger.DEPART) or (panel==4 and t>=Passenger.EXIT)


func present(clock: float) -> void:
	var t := clock
	if street:
		var wide := panoramic(clock)
		size = Vector2i(1475,624) if wide else Vector2i(1120,748)
		# En la camioneta se oye a Máximo fuera de campo. Sólo responde el acompañante.
		var turn := 1 if panel==4 else -1
		street.present(clock,lens,_voice(turn,clock),_articulation(turn,clock))
		if panel==4 or wide:
			return
		t = clock-Passenger.DEPART
	for pose in poses:
		pose.time = t
	for actor in players:
		players[actor].advance(t-last)
	if dog:
		dog.present(panel,t)
	if closeup:
		closeup.present(t,lens)
	if panel == 2:
		_blackout(t)
	if sound:
		sound.advance(last,t)
	_expressions(t,clock)
	last = t


func _blackout(t: float) -> void:
	room.outage(t)
	var shock := smoothstep(.61,.71,t)*(1.-smoothstep(.72,1.18,t))
	var adapt := smoothstep(.71,2.27,t)
	var daylight := 1.-smoothstep(.57,.64,t)
	env.ambient_light_energy = .09+.21*daylight
	env.tonemap_exposure = .26+.29*adapt+.54*daylight
	var pan := smoothstep(1.08,3.49,t)
	lens.position = Vector3(.38-.32*pan,.85+.04*pan,3.61-.28*pan)
	lens.fov = 34.+1.85*shock
	lens.look_at(Vector3(-.038+.092*pan,.837-.2*pan+.032*shock,0.))


func _expressions(t: float, clock: float) -> void:
	var dt := t-last
	match panel:
		1:
			var grin := smoothstep(2.67,3.55,t)*(1.-smoothstep(4.51,5.22,t))
			var find_dog := smoothstep(.92,1.14,t)
			var exchange := smoothstep(2.47,2.72,t)*(1.-smoothstep(4.12,4.49,t))
			faces.maximo.gaze_target = Vector2(.66*find_dog-.58*exchange,-.23*find_dog+.26*exchange)
			faces.constantino.gaze_target = Vector2(-.64*smoothstep(1.85,2.14,t)+.44*exchange,-.25+.29*exchange)
			_say("maximo",clock,dt,0,Vector3.ZERO,.21+.51*grin)
			_say("constantino",clock,dt,1,Vector3.ZERO,.29+.44*grin)
		2:
			# Los dos reaccionan al corte. Constantino habla y Tiimo le contesta.
			var flinch := smoothstep(Room.CUT,Room.CUT+.07,t)*(1.-smoothstep(.7,.85,t))
			var howl := smoothstep(2.07,2.28,t)*(1.-smoothstep(2.41,3.62,t))
			var shock := smoothstep(.65,.89,t)*(1.-.77*smoothstep(1.39,2.36,t))
			var listen := smoothstep(1.35,1.74,t)
			faces.maximo.gaze_target = Vector2(-.23*shock+.72*listen,.72*shock-.52*listen)
			faces.constantino.gaze_target = Vector2(.66*listen,.53*shock-.63*listen)
			_say("maximo",clock,dt,-1,Vector3(.79*shock+.26*howl,0.,0.),0.,flinch)
			_say("constantino",clock,dt,0,Vector3(.87*shock+.32*howl,0.,0.),0.,.86*flinch)
		3:
			var lost := smoothstep(1.86,2.42,t)
			var concern := smoothstep(3.71,4.9,t)
			var reply := smoothstep(2.24,2.53,t)
			var glance := smoothstep(3.17,3.52,t)*(1.-smoothstep(4.4,4.84,t))
			faces.maximo.gaze_target = Vector2(-.42+.94*reply,-.24+.27*reply)
			faces.constantino.gaze_target = Vector2(-.11-.59*glance,-.84+.98*glance)
			_say("maximo",clock,dt,0,Vector3(.1+.21*concern,0.,.25*lost))
			_say("constantino",clock,dt,1,Vector3(.09+.24*lost+.22*concern,0.,0.))
		5:
			var pact := smoothstep(2.46,2.93,t)
			var note := smoothstep(.28,.63,t)*(1.-smoothstep(1.33,1.81,t))
			faces.maximo.gaze_target = Vector2(.54*(1.-pact)-.4*note,-.88*note+.09*pact)
			faces.constantino.gaze_target = Vector2(-.58*(1.-pact),-.36*note+.14*pact)
			_say("maximo",clock,dt,0,Vector3(0.,0.,.31+.22*note-.22*pact),.52*pact)
			# Rematar la frase con un guiño breve antes de posar para la viñeta.
			var wink := smoothstep(4.1,4.22,t)*(1.-smoothstep(4.3,4.49,t))
			_say("constantino",clock,dt,1,Vector3(0.,wink,0.),.58*pact*(1.-wink))
