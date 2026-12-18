extends AudioStreamPlayer
## Mezcla en relación a los hermanos. La cámara ortográfica está por encima
## del techo y en pantalla dividida hay dos puntos de escucha simultáneos.
var foot := -1


func step(actor: Node3D, phase: float, speed: float, weight: float, heavy: bool, light: bool) -> void:
	# Los talones de ThiefStride tocan el piso en fase 0 y 0.5.
	if speed<.45 or weight<.35 or GameState.phase!=GameState.PHASE_SIEGE:
		foot = -1
		return
	var planted := floori(phase*2.)
	if planted == foot:
		return
	foot = planted
	var pitch := .79 if heavy else (1.19 if light else 1.)
	if planted==1:
		pitch *= .948
	var gain := -13. if heavy else (-21. if light else -16.)
	var surface := "wood"
	if actor is ThiefNovato and is_instance_valid(actor.house):
		var room: Dictionary = actor.house.room_at(actor.global_position)
		match room.get("id",""):
			"patio": surface = "grass"
			"garage","taller","deposito","lateral","cocina","lavadero","aseo","baño": surface = "tile"
			"gemelos","padres","estudio": surface = "soft"
	_cue(actor,surface+str(planted%2),pitch,gain+smoothstep(1.,4.,speed)*3.,true)


func bark(actor: Node3D, urgent: bool) -> void:
	_cue(actor,"warning" if urgent else "bark",1.,-11.)


func rattle(prop: Node3D, pitch: float) -> void:
	_cue(prop,"china",pitch,-18.)


func scrape(prop: Node3D) -> void:
	_cue(prop,"scrape",.96,-13.)


func _cue(actor: Node3D, id: String, pitch: float, gain: float, step_sound := false) -> void:
	var ear := Sfx.listener(actor.global_position,10. if step_sound else 17.,step_sound)
	if not ear:
		return
	var offset := actor.global_position-ear.global_position
	bus = Sfx.direction(offset)
	stream = Sfx.clip(id)
	pitch_scale = pitch
	volume_db = gain-1.65*offset.length()
	if Sfx.enabled():
		stream_paused = false
		play()
		set_process(true)


func _ready() -> void:
	set_process(false)
	finished.connect(set_process.bind(false))


func _process(_delta: float) -> void:
	if stream_paused != GameState.is_notebook_open:
		stream_paused = GameState.is_notebook_open
