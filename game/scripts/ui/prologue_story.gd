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


func build() -> void:
	env.tonemap_exposure = .84
	env.ambient_light_color = Color("#afcafa")
	env.ambient_light_energy = .26
	if panel in [1,4]:
		street = Street.new()
		street.panel = panel
		add_child(street)
		if panel == 4:
			return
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
	match panel:
		1:
			room.farewell_window()
			actors.maximo.position = Vector3(-.65,0,.94)
			actors.constantino.position = Vector3(.64,0,.97)
			actors.maximo.rotation.y = PI-.18
			actors.constantino.rotation.y = PI+.19
			dog.setup(Vector3(0,.78,.61),PI,.46)
		2:
			room.blackout()
			actors.maximo.position = Vector3(-1.07,.199,.32)
			actors.constantino.position = Vector3(-.47,.206,.075)
			actors.maximo.rotation.y = .59
			actors.constantino.rotation.y = .5
			dog.setup(Vector3(1.07,0,.14),2.03,.5)
			_sun(Vector3(-37,-28,0),Color("#759bdc"),.16,true)
			_sun(Vector3(-22,137,0),Color("#68a3ff"),.7,false)
		3:
			room.phones()
			env.ambient_light_energy = .13
			env.tonemap_exposure = .67
			_sun(Vector3(-27,-37,0),Color("#85afff"),.17,true)
			_sun(Vector3(-17,144,0),Color("#75adff"),1.06,false)
			closeup = Phones.new()
		5:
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
		street.present(clock,lens)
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
	_expressions(t)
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


func _expressions(t: float) -> void:
	var m := Vector3.ZERO
	var c := Vector3.ZERO
	var start := .11
	var cue: float = ANSWER[panel]
	var end := 4.91
	match panel:
		1:
			m.y = .29
			c.y = .43
		2:
			start = Room.CUT+.13
			c.x = .69*smoothstep(.65,.89,t)
			m.x = c.x*.9
		3:
			m.x = .36
			c.x = .43+.27*smoothstep(4.86,5.31,t)
		5:
			m.z = .39
			c.y = .31+.38*smoothstep(2.46,2.93,t)
			end = 4.17
	var first := _speech(t,start,(start+cue)*.5,cue-.14)
	var reply := _speech(t,cue,cue+.95,end)
	faces.maximo.speak(t-last,0. if panel==2 else first,m)
	faces.constantino.speak(t-last,first if panel==2 else reply,c)
