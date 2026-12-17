extends Node3D
const ART := preload("res://scripts/world/home_furniture.gd")
const Car := preload("res://scripts/world/neighborhood_car.gd")
const Storm := preload("res://scripts/world/night_storm.gd")
const Visitor := preload("res://scripts/world/street_visitor.gd")
const SURPRISES := ["neighbor", "delivery", "power", "car", "battery"]
## La cámara del ventanal comparte la calle con la partida. La escenografía no bloquea el paso.
var _art: Node3D
var _car := Node3D.new()
var _passing := Car.new()
var _sweep := SpotLight3D.new()
var _time := 0.0
var _car_at := INF
var _flash_at := INF
var _duration := 0.0
var _power_end := INF
var _car_done := false
var _rng := RandomNumberGenerator.new()
var _materials := {}
var _engine := AudioStreamPlayer.new()
var _relay := AudioStreamPlayer.new()
var storm: Storm
var _wet_night := false
var visitor: Visitor
var _draw := RandomNumberGenerator.new()
var _bag: Array[String] = []
var _previous := ""
var _surprise := ""
var _event_at := INF


func _ready() -> void:
	_art = get_parent()
	add_to_group("neighborhood")
	_draw.randomize()
	_rng.seed = 9227
	Car.park(self,Vector3(-6.3,-.04,-18.4),PI*.5,true,Color("#c38b47"))
	Car.park(self,Vector3(7.8,-.04,-18.4),-PI*.5,false,Color("#589194"))
	_block(self, Vector3(0,-0.19,-26), Vector3(62,0.30,12), "#43524e")
	_block(self, Vector3(0,-0.11,-21.4), Vector3(62,0.18,2.0), "#75818b")
	for i in range(-3, 3):
		_house(float(i)*8.8+1.1, -25.2 - abs(i%2)*1.4, i+3)
		_tree(i*8.8+5.0, -22.8, 0.76 + _rng.randf()*.23 + .12*cos(float(i)*2.47))
	# Se ven los extremos de la cuadra cuando se mira en diagonal.
	for side in [-1.,1.]:
		_block(self,Vector3(side*24.,-.13,-17.),Vector3(16.,.20,8.),"#262930")
		_block(self,Vector3(side*24.,-.1,-11.8),Vector3(16.,.20,2.4),"#7a7d82")
		_tree(side*16.65,-18.96,1.06)
	for x in [-7.5, -2.6, -0.35, 5.75, 7.35]:
		_bed(x, -9.65)
	_bed(-0.1, -7.3)
	_bed(5.65, -7.4)
	for i in range(-8,9):
		_block(self, Vector3(i*1.57, 0.003, -11.77),Vector3(.014,.006,2.47),"#393d49")
	# Buzón, frente del jardín y camino de la ventana.
	ART.spawn(self,"Buzon",Vector3(1.,0.,-10.13))
	for i in 6:
		_block(self,Vector3(2.5+sin(i*3.4)*.10,.009,-10.24+i*.67),Vector3(1.18,.021,.57),"#888776",Vector3(0,sin(i*3.1)*9,0))
	_build_car()
	for player: AudioStreamPlayer in [_engine, _relay]:
		add_child(player)
		player.stream = _make_sound(player == _engine)
		player.volume_db = -13.0
	EventBus.phase_changed.connect(_phase)
	EventBus.practiced.connect(_practice)


func _exit_tree() -> void:
	for player: AudioStreamPlayer in [_engine, _relay]:
		player.stop()
		player.stream = null


func _practice(action: String) -> void:
	# Falsa alarma durante la práctica, antes de que exista ningún novato.
	if action == "peek" and GameState.act == 1 and GameState.phase == GameState.PHASE_PREP and _car_at == INF:
		_car_at = _time


# Motor en estéreo de izquierda a derecha y chasquido corto del relé eléctrico.
func _make_sound(car: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 12000
	wav.stereo = car
	var count := int((4.2 if car else 0.32) * wav.mix_rate)
	var pcm := PackedByteArray()
	pcm.resize(count * (4 if car else 2))
	var phase := 0.0
	var road := 0.0
	for i in count:
		var t := float(i) / wav.mix_rate
		var noise := _rng.randf_range(-1.0, 1.0)
		if car:
			var p := float(i) / count
			var pan := smoothstep(0.17, 0.90, p)
			phase += TAU * lerpf(94.0, 73.0, pan) / wav.mix_rate
			road = lerpf(road, noise, 0.25)
			var motor := 0.32 * sin(phase) + 0.17 * sin(phase * 2.0) + 0.08 * sin(phase * 3.0)
			var sample := (motor + road * 0.38) * pow(sin(PI * p), 2) * 32000
			pcm.encode_s16(i * 4, int(sample * sqrt(1.0 - pan)))
			pcm.encode_s16(i * 4 + 2, int(sample * sqrt(pan)))
		else:
			var click := (noise * 0.52 + sin(t * 3100.0) * 0.4) * exp(-55.0 * t)
			pcm.encode_s16(i * 2, int((click + sin(t * 628.3) * 0.27 * exp(-13.0 * t)) * 26000))
	wav.data = pcm
	return wav


func _mat(hex: String, glow := 0.0) -> Material:
	var key := hex + str(glow)
	if not _materials.has(key):
		_materials[key] = _art._make_prop_mat(Color(hex),0.8,0.13,glow,Color(hex))
	return _materials[key]


func _block(root: Node3D, at: Vector3, size: Vector3, hex: String, angles := Vector3.ZERO, glow := 0.0) -> void:
	_art._add_box(root, "Detail",size,at,_mat(hex,glow),angles)


func _house(x: float, z: float, index: int) -> void:
	var h := Node3D.new()
	add_child(h)
	h.position = Vector3(x,0,z)
	var color: String = ["#ae7763","#8a9b99","#cdaf87","#8796b4"][index%4]
	var roof := "#3c4560" if index%2 else "#623e43"
	var height := 3.45 if index%2 else 5.72
	_block(h,Vector3(0,height/2,-2.4),Vector3(7.35,height,4.8),color)
	_block(h,Vector3(0,0.27,.03),Vector3(7.43,.54,.18),"#62545a")
	_block(h,Vector3(1.95,height+1.05,-2.4),Vector3(.61,2.6,.63),"#723e34")
	var gable := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(7.35,1.79,4.82)
	gable.mesh = prism
	gable.material_override = _mat(color)
	gable.position = Vector3(0,height+.885,-2.4)
	h.add_child(gable)
	_block(h,Vector3(1.95,height+2.32,-2.4),Vector3(.78,.17,.8),"#9d6251")
	_block(h,Vector3(0,height+1.87,-2.3),Vector3(.26,.2,5.53),roof)
	_block(h,Vector3(0,height+.42,.045),Vector3(.78,.58,.1),"#c6a689")
	for slat in 4:
		_block(h,Vector3(0,height+.24+slat*.118,.106),Vector3(.63,.069,.08),"#664e47")
	for side: float in [-1,1]:
		_block(h,Vector3(side*1.96,height+.91,-2.3),Vector3(4.66,.25,5.42),roof,Vector3(0,0,-side*26))
		_block(h,Vector3(side*1.96,height+.87,.44),Vector3(4.66,.14,.12),"#dacdb4",Vector3(0,0,-side*26))
		for row in (1 if height < 4.0 else 2):
			var pos := Vector3(side*2.2,1.7+2.65*row,.04)
			var glow := .22 if (index+row+int(side))%3==0 else 0.012
			_block(h,pos,Vector3(1.65,1.57,.14),"#d4c6a8")
			_block(h,pos+Vector3.BACK*.1,Vector3(1.42,1.37,.07),"#ffb564" if glow>.1 else "#395775", Vector3.ZERO,glow)
			_block(h,pos+Vector3.BACK*.16,Vector3(.08,1.39,.08),"#796459")
			_block(h,pos+Vector3.BACK*.16,Vector3(1.5,.085,.08),"#796459")
			_block(h,pos+Vector3(0,-.77,.14),Vector3(1.81,.10,.32),"#cdb697")
			for sign_x in [-1,1]:
				var hinge := pos + Vector3(sign_x*.988,0,.097)
				var accent := "#456563" if index%2 else "#763f34"
				_block(h,hinge,Vector3(.32,1.54,.105),accent)
				for brace in [-.51,.51]:
					_block(h,hinge+Vector3(0,brace,.07),Vector3(.32,.086,.056),"#544446")
		for j in 4:
			_art._add_sphere(h,"Hedge",.55,.92,Vector3(side*(1.45+.69*j),.41,1.2),_mat("#416254"))
	_block(h,Vector3(0,1.13,.048),Vector3(1.3,2.34,.17),"#543937")
	ART.spawn(h,"Puerta",Vector3(0,1.13,.162))
	ART.spawn(h,"MarcoPuerta",Vector3(0,0,.098)).scale = Vector3(.81,1.056,1.)
	_block(h,Vector3(0,2.42,.54),Vector3(2.27,.14,1.5),roof,Vector3(9,0,0))
	_block(h,Vector3(0,.05,1.57),Vector3(1.55,.1,3.15),"#ad9f8d")


func _tree(x: float, z: float, factor: float) -> void:
	var tree := ART.spawn(self,"Naranjo",Vector3(x,0,z))
	tree.rotation.y = _rng.randf_range(-PI,PI)
	tree.scale = Vector3.ONE*factor*1.53


func _bed(x: float, z: float) -> void:
	var flowers := ART.spawn(self,"Jardinera",Vector3(x,0,z))
	flowers.scale = Vector3(.98,.83,.94)
	flowers.rotation.y = .078*sin(x*4.)


func _build_car() -> void:
	add_child(_car)
	_car.name = "PassingCar"
	_car.hide()
	_car.add_child(_passing)
	_passing.scale = Vector3.ONE*.87
	_passing.rotation.y = -PI*.5
	_passing.setup(Color("#46778b"))
	var road := SpotLight3D.new()
	_car.add_child(road)
	road.position = Vector3(1.95,.58,0)
	road.rotation_degrees = Vector3(-9,-90,0)
	road.spot_angle = 32
	road.spot_range = 10
	road.light_energy = 5
	road.light_color = Color("#fff0ca")
	add_child(_sweep)
	_sweep.hide()
	_sweep.spot_range = 8
	_sweep.spot_angle = 24
	_sweep.shadow_enabled = true
	_sweep.light_color = Color("#ffeabc")


func comic_sound(panel: int) -> void:
	_engine.stop()
	if panel == 1 or panel == 4:
		_engine.pitch_scale = 1.0 if panel == 1 else .72
		_engine.play()
	elif panel == 2:
		_relay.play()


func _phase(phase: String) -> void:
	_engine.pitch_scale = 1.0
	_engine.stop()
	_relay.stop()
	_car.hide()
	_sweep.hide()
	_time = 0
	_car_done = false
	_car_at = INF
	_flash_at = INF
	_event_at = INF
	_surprise = ""
	if is_instance_valid(visitor):
		visitor.queue_free()
	visitor = null
	# Sortear una sola vez al entrar a la preparación. El asedio conserva el clima.
	if phase == GameState.PHASE_PREP:
		_wet_night = GameState.act == 6 or (GameState.act >= 3 and _draw.randf() < .5)
	var raining := _wet_night and phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]
	if storm and (not raining or phase == GameState.PHASE_PREP):
		remove_child(storm)
		storm.queue_free()
		storm = null
	if raining and not storm:
		storm = Storm.new()
		add_child(storm)
	if _power_end < INF and phase != GameState.PHASE_CLEANUP:
		EventBus.power_restored_changed.emit(false)
	_power_end = INF
	if phase == GameState.PHASE_SIEGE:
		var cfg: Dictionary = ConfigLoader.get_act1_wave_config().surprises
		_duration = cfg.power_seconds
		if GameState.act == 1:
			_car_at = _draw.randf_range(cfg.car_start[0],cfg.car_start[1])
			_flash_at = _draw.randf_range(cfg.power_start[0],cfg.power_start[1])
		else:
			_surprise = _next_event()
			match _surprise:
				"battery": _event_at = _draw.randf_range(30., 36.)
				"neighbor", "delivery": _event_at = _draw.randf_range(10., 16.)
				_: _event_at = _draw.randf_range(7., 16.)


func _next_event() -> String:
	# Al terminar la bolsa, no repetir la última sorpresa en el primer sorteo.
	if _bag.is_empty():
		_bag.assign(SURPRISES)
	var index := _draw.randi_range(0, _bag.size()-1)
	if _bag[index] == _previous and _bag.size() > 1:
		index = (index + 1) % _bag.size()
	_previous = _bag.pop_at(index)
	return _previous


func _low_cells() -> bool:
	# Sólo una linterna en uso y ya gastada. Si no quedan repuestos en el
	# control remoto, el evento se reemplaza sin quitarle luz a nadie.
	var remote := _art.get_node("Furniture/RemoteBatteries/BatteryInteractable") as InteractiveBattery
	if not remote.has_charge():
		return false
	var target: BaseCharacter
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		if not twin.is_controlled or twin.is_captured or not twin.is_flashlight_on:
			continue
		if twin.battery_level <= 5. or twin.battery_level > 46.:
			continue
		if not target or twin.battery_level < target.battery_level:
			target = twin
	if not target:
		return false
	# Todavía hay margen para apagarla o buscar pilas antes de quedarse a oscuras.
	target.battery_level = minf(target.battery_level, 12.)
	EventBus.survival_state_changed.emit(target.character_id, target.battery_level, target.fear_level)
	EventBus.onomatopoeia_requested.emit("EVENT_CELLS", target.global_position + Vector3.UP*1.52, Color("#ffc85f"))
	return true


func _run_event() -> void:
	_event_at = INF
	match _surprise:
		"car":
			_car_at = _time
		"power":
			_flash_at = _time
		"battery":
			if not _low_cells():
				_car_at = _time
		"neighbor", "delivery":
			# La segunda entrada de la oleada también usa la puerta. Si el
			# ladrón todavía está afuera, dejarle libre el camino hasta que pase.
			for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
				var gate := thief._assigned_entry
				if gate and gate.entry_id == "front_door" and thief.state == ThiefNovato.State.BREACHING and not thief.is_queued_for_deletion():
					_event_at = _time + 1.
					return
			visitor = Visitor.new()
			visitor.kind = _surprise
			add_child(visitor)
			if storm:
				storm.tracks.watch(visitor, visitor._pose)


func _cue(key: String) -> void:
	EventBus.onomatopoeia_requested.emit(key,Vector3(1.7,1.4,-4.32),Color("#ffdd95"))


func _process(delta: float) -> void:
	if GameState.phase != GameState.PHASE_SIEGE and not (GameState.phase == GameState.PHASE_PREP and _car_at < INF and not _car_done):
		return
	if _engine.stream_paused != GameState.is_notebook_open:
		_engine.stream_paused = GameState.is_notebook_open
		_relay.stream_paused = GameState.is_notebook_open
	if GameState.is_notebook_open:
		return
	_time += delta
	if _time >= _event_at:
		_run_event()
	if _time >= _car_at and not _car_done:
		if not _car.visible:
			_car.show()
			_engine.play()
			_cue("EVENT_CAR")
		var t := clampf((_time-_car_at)/4.2,0,1)
		_car.position = Vector3(lerpf(-14,14,t),0,-14.85)
		_passing.travel(t*28.)
		_sweep.visible = t > .32 and t < .80
		if _sweep.visible:
			var p := inverse_lerp(.32,.8,t)
			_sweep.position = Vector3(1.5+p*2,1.12,-5.78)
			_sweep.look_at(Vector3(lerpf(-.4,6.8,p),0,-2))
			_sweep.light_energy = 6.5*sin(PI*p)
		if t >= 1.0:
			_car_done = true
			_car.hide()
			_cue("EVENT_PASS")
	if _time >= _flash_at:
		_flash_at = INF
		_power_end = _time + _duration
		_relay.pitch_scale = 1.0
		_relay.play()
		EventBus.power_restored_changed.emit(true)
		_cue("EVENT_POWER")
	if _time >= _power_end:
		_power_end = INF
		_relay.pitch_scale = 0.74
		_relay.play()
		EventBus.power_restored_changed.emit(false)
