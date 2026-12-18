extends Node3D
## Noches de lluvia. El reloj corre de la preparación al asedio. Los destellos entran
## sólo por los vanos, sin fingir un regreso de la electricidad.
const Sound := preload("res://scripts/world/street_sounds.gd")
const Pool := preload("res://scripts/traps/rain_puddle.gd")
const RAIN := preload("res://shaders/storm_rain.gdshader")
const PUDDLES := preload("res://shaders/storm_puddles.gdshader")

var next_change := 0.
var raining := true
var rainfall := 1.
var _pools := {}
var elapsed := 0.
var wind := 0.
var light := 0.
var next_flash := 0.
var next_thunder := INF
var tracks := preload("res://scripts/world/wet_tracks.gd").new()
var _rng := RandomNumberGenerator.new()
var _rain := ShaderMaterial.new()
var _puddles := ShaderMaterial.new()
var _drops := AudioStreamPlayer.new()
var _rumble := AudioStreamPlayer.new()
var _windows := {}
var _street := OmniLight3D.new()
var _garden := OmniLight3D.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group("night_storm")
	Pool.Art.prepare_materials()
	preload("res://scripts/enemies/comic_shock.gd").prepare_materials()
	next_change = _rng.randf_range(26.,43.)
	next_flash = _rng.randf_range(5., 9.)
	_rain.shader = RAIN
	_puddles.shader = PUDDLES
	_cover_rooms()
	# El aire de la calle y el del patio están separados por el interior.
	_sheet(Rect2(-19., -24., 38., 17.73), 3700)
	for room in GameState.plan.rooms:
		if room.id in ["patio", "lateral"]:
			var area := Rect2(room.x, room.z, room.width, room.depth)
			tracks.outside.append(area)
			# La ráfaga desplaza 0,844 m el centro. Reservar también el trazo
			# inclinado de la gota y el espesor del muro en el borde de la galería.
			var open := area.grow_individual(-1.05, -.22, -1.05, -.18)
			_sheet(open, roundi(open.get_area() * 6.6))
			if room.id == "lateral":
				var center := open.get_center()
				_water(Vector3(center.x, .005, center.y), open.size)
	add_child(tracks)
	_water(Vector3(0., -.016, -17.), Vector2(32., 7.8))
	_water(Vector3(0., .005, -11.8), Vector2(32., 2.35))
	_water(Vector3(-4.5, .02, -9.1), Vector2(1.6, 3.))
	_water(Vector3(0., .005, -6.8), Vector2(16., 1.37))
	for lamp: OmniLight3D in [_street, _garden]:
		lamp.position = Vector3(.4, 6., -15.) if lamp == _street else Vector3(4., 5., 21.)
		lamp.light_color = Color("#bcdfff")
		lamp.light_energy = 0.
		lamp.omni_range = 12. if lamp == _street else 8.
		lamp.omni_attenuation = .62
		lamp.light_specular = .41
		lamp.hide()
		add_child(lamp)
	# El barrio mantiene los reproductores durante la salida suave de la tormenta.
	Sound.setup(get_parent(), _drops, "rain")
	Sound.setup(get_parent(), _rumble, "thunder")
	_drops.volume_db = -80.
	Sound.play(_drops)


func _cover_rooms() -> void:
	# Fusionar sólo vecinos que llenan un rectángulo. El plano actual se
	# reduce a dos tramos sin tapar el entrante de la galería junto al garaje.
	var spans: Array[Rect2] = []
	for room in GameState.plan.rooms:
		if room.floor != 0 or room.id in ["patio", "lateral"] or room.act > GameState.act:
			continue
		var area := Rect2(room.x, room.z, room.width, room.depth)
		for i in range(spans.size() - 1, -1, -1):
			var joined := area.merge(spans[i])
			if is_equal_approx(joined.get_area(), area.get_area() + spans[i].get_area()):
				area = joined
				spans.remove_at(i)
		spans.append(area)
	var bounds := PackedVector4Array()
	bounds.resize(16) # shelter en storm_rain.gdshader
	for i in spans.size():
		var box := spans[i].grow(.18) # moldura y extremo del trazo al inclinarse
		bounds[i] = Vector4(box.position.x, box.position.y, box.end.x, box.end.y)
	_rain.set_shader_parameter("shelter", bounds)
	_rain.set_shader_parameter("shelter_count", spans.size())


func _sheet(region: Rect2, count: int) -> void:
	var sheet := MultiMeshInstance3D.new()
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.use_custom_data = true
	drops.mesh = QuadMesh.new()
	drops.instance_count = count
	for i in count:
		var at := region.position + region.size * Vector2(_rng.randf(), _rng.randf())
		drops.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(at.x, 0., at.y)))
		drops.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	drops.custom_aabb = AABB(Vector3(region.position.x - 1., -.2, region.position.y - .02),
			Vector3(region.size.x + 2., 8., region.size.y + .04))
	sheet.multimesh = drops
	sheet.material_override = _rain
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


func _water(at: Vector3, size: Vector2) -> void:
	var surface := MeshInstance3D.new()
	var area := PlaneMesh.new()
	area.size = size
	surface.mesh = area
	surface.material_override = _puddles
	surface.position = at
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)


func _flash(strength: float) -> void:
	if light == strength:
		return
	if light == 0.:
		for spot: SpotLight3D in get_tree().get_nodes_in_group("window_moonlight"):
			_windows[spot] = spot.light_energy
	light = strength
	for spot in _windows:
		if is_instance_valid(spot):
			spot.light_energy = _windows[spot] * (1. + 8.5 * light)
	if light == 0.:
		_windows.clear()
	for lamp: OmniLight3D in [_street, _garden]:
		lamp.visible = light > 0.
		lamp.light_energy = 9.5 * light


# La lluvia exterior nunca se dibuja dentro. El rastro se crea sólo al
# terminar un cruce de entrada, en el piso correspondiente a ese acceso.
func wet_entry(entry: InteractiveEntry) -> void:
	if not raining or rainfall<.5 or not entry or GameState.phase!=GameState.PHASE_SIEGE:
		return
	var pool = _pools.get(entry)
	if is_instance_valid(pool):
		if pool.spent<0. and not pool.armed:
			pool.remaining = Pool.LIFE
		return
	pool = Pool.new()
	add_child(pool)
	pool.global_position = entry.get_inside_position()
	_pools[entry] = pool
	EventBus.onomatopoeia_requested.emit("ONOM_PUDDLE",pool.global_position+Vector3.UP*.91,Color("#81dbed"))


func _rain_cycle(delta: float) -> void:
	if elapsed>=next_change:
		raining = not raining
		next_change = elapsed + (_rng.randf_range(24.,42.) if raining else _rng.randf_range(10.,21.))
		if raining:
			next_flash = elapsed+_rng.randf_range(4.,9.)
		else:
			next_flash = INF
			_flash(0.)
	var level := move_toward(rainfall,1. if raining else 0.,delta*.65)
	if level != rainfall or elapsed - delta <= .32:
		var intensity := level * smoothstep(0., .32, elapsed)
		_drops.volume_db = Sound.RAIN_DB + linear_to_db(maxf(.001, intensity))
	if level!=rainfall:
		rainfall = level
		_rain.set_shader_parameter("rainfall",rainfall)
		_puddles.set_shader_parameter("rainfall",rainfall)
		tracks.raining = rainfall>=.5


func _process(delta: float) -> void:
	if _drops.stream_paused != GameState.is_notebook_open:
		_drops.stream_paused = GameState.is_notebook_open
		_rumble.stream_paused = GameState.is_notebook_open
	if GameState.is_notebook_open:
		return
	elapsed += delta
	_rain_cycle(delta)
	var age := elapsed - next_flash
	# Un solo pulso de un segundo. Si justo volvió la luz se espera al corte.
	if age >= 0. and GameState.power_on and light == 0.:
		next_flash = elapsed + 2.5
	elif age >= 0.:
		if next_thunder == INF:
			next_thunder = next_flash + _rng.randf_range(1.23, 2.96)
		_flash(smoothstep(0., .13, age) * (1. - smoothstep(.13, 1., age)))
		if age >= 1.:
			next_flash = elapsed + _rng.randf_range(12.5, 24.)
	if elapsed >= next_thunder:
		next_thunder = INF
		_rumble.pitch_scale = _rng.randf_range(.89, 1.07)
		Sound.play(_rumble)
		EventBus.onomatopoeia_requested.emit("EVENT_THUNDER", Vector3(2.44, 1.95, -5.25), Color("#b4d8ff"))
	wind = .51 + .31 * sin(.81 * elapsed) + .18 * sin(2.1 * elapsed)
	var weather := Vector3(elapsed, wind, light)
	tracks.advance(elapsed, light)
	_rain.set_shader_parameter("weather", weather)
	_puddles.set_shader_parameter("weather", weather)
	get_tree().call_group("wind_exposed", "set_instance_shader_parameter", "storm", Vector2(elapsed, wind))


func _exit_tree() -> void:
	_flash(0.)
	get_tree().call_group("wind_exposed", "set_instance_shader_parameter", "storm", Vector2.ZERO)
	Sound.release(_drops)
	Sound.release(_rumble)
