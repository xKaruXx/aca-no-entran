extends Node3D
## La calle de la ventana y el contraplano de la camioneta usan la misma cuadra.
const HOME := preload("res://scripts/world/home_furniture.gd")
const Car := preload("res://scripts/world/neighborhood_car.gd")
const STREET := preload("res://assets/models/props/prologue_street.glb")
const FAMILY := preload("res://assets/models/props/auto_familia.glb")
const VAN := preload("res://assets/models/props/furgon_novatos.glb")
const GLASS := preload("res://shaders/vehicle_glass.gdshader")
const Face := preload("res://scripts/characters/facial_performance.gd")
const Passenger := preload("res://scripts/characters/vehicle_passenger.gd")
const Entrance := preload("res://scripts/world/prologue_entrance.gd")
const ROAD_Y := -.27
const CAST := {
	"mama": preload("res://assets/models/characters/mama.glb"),
	"papa": preload("res://assets/models/characters/papa.glb"),
	"ladron_novato_1": preload("res://assets/models/characters/ladron_novato_1.glb"),
	"ladron_novato_2": preload("res://assets/models/characters/ladron_novato_2.glb"),
}
static var _halos := {}
var staged := false
var panel := 1
var van := false
var vehicle := Node3D.new()
var chassis := Node3D.new()
var wheels: Array[Node3D] = []
var facade: Mesh
var _window_paint: StandardMaterial3D
var players: Array[AnimationPlayer] = []
var faces: Array[Face] = []
var poses: Array[Passenger] = []
var actors: Array[Node3D] = []
var last := 0.
var entrance: Entrance
var model: Node3D
var contacts: Array[Node3D] = []


static func prepare_materials() -> void:
	# Solicitar los programas de los materiales durante la carga de la casa.
	for shader: Shader in [GLASS, preload("res://shaders/prologue_street_road.gdshader"),
			preload("res://shaders/car_paint.gdshader"),preload("res://shaders/farewell_neighborhood.gdshader"),
			preload("res://shaders/prologue_pact_sky.gdshader")]:
		shader.get_rid()
	_halo(Color(1.,.57,.2,.45)).get_rid()
	_halo(Color(1.,.14,.08,.39)).get_rid()


func _ready() -> void:
	van = panel == 4
	var source := STREET.instantiate()
	facade = source.find_child("Vecino",true,false).mesh
	source.free()
	if not staged:
		for step in build_steps():
			step.call()


func build_steps() -> Array[Callable]:
	var steps: Array[Callable] = [_build_street, _build_vehicle]
	steps.append(_passenger.bind("ladron_novato_1" if van else "mama",false))
	steps.append(_passenger.bind("ladron_novato_2" if van else "papa",true))
	if van:
		steps.append(_porch)
	return steps


func _porch() -> void:
	entrance = Entrance.new()
	add_child(entrance)
	entrance.hide()


func _house(pos: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = "Vecino"
	item.mesh = facade
	item.position = pos
	add_child(item)
	for i in facade.get_surface_count():
		var mat := facade.surface_get_material(i) as StandardMaterial3D
		if mat.resource_name=="Window":
			# Las ventanas comparten un acabado por calle. Mantenerlo vivo
			# hasta liberar la última instancia de la fachada.
			if not _window_paint:
				_window_paint = mat.duplicate() as StandardMaterial3D
				if not van:
					_window_paint.emission_enabled = true
					_window_paint.emission = _window_paint.albedo_color
					_window_paint.emission_energy_multiplier = 1.14
				else:
					_window_paint.albedo_color = Color("#2b4562")
			item.set_surface_override_material(i,_window_paint)
	return item


func _light(parent: Node3D, pos: Vector3, tint: String, power: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = Color(tint)
	light.light_energy = power
	light.omni_range = reach
	light.light_specular = .013
	light.light_size = .12
	parent.add_child(light)


func _bed(at: Vector3, size: Vector3, tint: String) -> void:
	var ground := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	if not van:
		cube.subdivide_depth = 34
	ground.mesh = cube
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/prologue_street_road.gdshader")
	surface.set_shader_parameter("base",Color(tint))
	surface.set_shader_parameter("curb",size.x<10.)
	if not van:
		surface.set_shader_parameter("sill",size.z*.5)
	ground.material_override = surface
	ground.position = at
	add_child(ground)


func _build_street() -> void:
	var y := 0. if van else ROAD_Y
	if not van:
		# Plano desde la ventana. Girar la calle alrededor del lente deja ver
		# la primera fila de asientos por encima de la banqueta trasera.
		var eye := Vector3(0,1.3,3.3)
		rotation.x = .132
		position = eye-basis*eye
	# El plano visto por la ventana termina fuera de la casa, detrás del alféizar.
	var length := 37. if van else 30.45
	var middle := -30.5 + length*.5
	_bed(Vector3(0,y-.12,middle),Vector3(38.,.24,length),"#33445b")
	Car.park(self,Vector3(2.52,y,-10.72),PI,false,Color("#5b8e93"))
	Car.park(self,Vector3(-2.46,y,-13.69),0.,true,Color("#cd9450"))
	var sky := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(46,36)
	sky.mesh = card
	sky.position = Vector3(-1.43,.65 if van else 1.23,-29.9)
	var night := ShaderMaterial.new()
	night.shader = preload("res://shaders/farewell_neighborhood.gdshader")
	night.set_shader_parameter("power",0. if van else 1.)
	sky.material_override = night
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	for s: float in [-1.,1.]:
		_bed(Vector3(6.3*s,y-.024,middle),Vector3(5.6,.221,length),"#8188a1")
		for i in 3:
			var z := -5.68-i*8.4
			var home := _house(Vector3(7.23*s,y+.09,z))
			home.rotation.y = -s*1.35
			var tree := HOME.spawn(self,"Naranjo",Vector3(4.46*s,y+.09,z+1.68))
			tree.scale = Vector3.ONE*(1.65 if i%2 else 1.88)
			tree.rotation.y = s*i*2.63
			var pos := Vector3(s*3.82,y+.09,z-3.65)
			var lamp := HOME.spawn(self,"Farol",pos)
			if not van:
				for j in lamp.mesh.get_surface_count():
					if lamp.mesh.surface_get_material(j).resource_name=="LampSilk":
						var glow := StandardMaterial3D.new()
						glow.emission_enabled = true
						glow.emission_energy_multiplier = 2.75
						glow.emission = Color("#ffbf75")
						lamp.set_surface_override_material(j,glow)
				_light(self,pos+Vector3.UP*3.29,"#ffbd6c",1.67,6.2)
				_glow(self,pos+Vector3.UP*3.29,2.,Color(1.,.57,.2,.45))
	if van:
		var home := _house(Vector3(2.92,0,-7.35))
		home.rotation.y = -.25
		HOME.spawn(self,"Naranjo",Vector3(-1.46,0,-5.7)).scale = Vector3.ONE*2.
		HOME.spawn(self,"Jardinera",Vector3(-2.645,.04,2.87)).scale = Vector3.ONE*.93
		_light(self,Vector3(1.6,3.52,-3.62),"#b7dcff",1.07,7.24)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-32,-129,0)
	moon.light_color = Color("#9abfff")
	moon.light_energy = 1.07
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 24.
	moon.shadow_blur = 2.1
	add_child(moon)


func _glow(parent: Node3D, pos: Vector3, diameter: float, tint: Color) -> void:
	var halo := MeshInstance3D.new()
	var sprite := QuadMesh.new()
	sprite.size = Vector2.ONE*diameter
	halo.position = pos+Vector3.BACK*.225
	halo.mesh = sprite
	halo.material_override = _halo(tint)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(halo)


static func _halo(tint: Color) -> StandardMaterial3D:
	if _halos.has(tint):
		return _halos[tint]
	var glow := StandardMaterial3D.new()
	var disk := GradientTexture2D.new()
	disk.gradient = Gradient.new()
	disk.gradient.colors = PackedColorArray([tint,Color(tint,tint.a*.19),Color(tint,0.)])
	disk.gradient.offsets = PackedFloat32Array([.0,.49,1.])
	disk.fill = GradientTexture2D.FILL_RADIAL
	disk.fill_from = Vector2(.5,.5)
	disk.fill_to = Vector2(.5,.0)
	glow.albedo_texture = disk
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halos[tint] = glow
	return glow


func _build_vehicle() -> void:
	add_child(vehicle)
	vehicle.add_child(chassis)
	model = (VAN if van else FAMILY).instantiate() as Node3D
	chassis.add_child(model)
	var glass := ShaderMaterial.new()
	glass.shader = GLASS
	glass.set_shader_parameter("tint",.036 if van else .082)
	for node in model.find_children("*","MeshInstance3D",true,false):
		var part := node as MeshInstance3D
		if part.name.begins_with("Rueda"):
			# El origen de cada rueda está en su eje. La suspensión sólo inclina la carrocería.
			part.reparent(vehicle,false)
			wheels.append(part)
			continue
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i) as StandardMaterial3D
			match mat.resource_name:
				"Cristal":
					part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					part.set_surface_override_material(i,glass)
				"Piloto":
					var lens := mat.duplicate() as StandardMaterial3D
					lens.emission_enabled = true
					lens.emission = Color("#ff3524")
					lens.emission_energy_multiplier = 4.2
					part.set_surface_override_material(i,lens)
	HOME.contact(vehicle,Vector3.ZERO,Vector2(3.19,6.85))
	if not van:
		for s: float in [-1.,1.]:
			_light(chassis,Vector3(.914*s,.467,2.39),"#ff3c32",.39,1.86)
			_glow(chassis,Vector3(.914*s,.845,2.04),.572,Color(1.,.14,.08,.39))
	if van:
		_light(chassis,Vector3(-.74,2.64,3.7),"#b5daff",2.24,5.24)
		_light(chassis,Vector3(-.12,1.55,1.44),"#ffb472",.36,1.45)
		for s: float in [-1.,1.]:
			_light(chassis,Vector3(s*2.76,2.61,.07),"#a8d4ff",.89,3.14)
	else:
		_light(chassis,Vector3(-.03,1.53,.66),"#ffdfb6",1.09,1.55)
		_light(chassis,Vector3(.23,1.28,3.51),"#fff1d4",1.17,2.9)


func _passenger(id: String, driver: bool) -> void:
	var actor: Node3D = CAST[id].instantiate()
	var side := 1. if driver else -1.
	actor.position = Vector3(.417*side,.345,.85 if driver else .75) if van else Vector3(-.362*side,.058,-.177)
	actor.scale = Vector3.ONE*(1.736 if van else 1.597)
	chassis.add_child(actor)
	actors.append(actor)
	var sk := actor.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var player := actor.find_child("*AnimationPlayer*",true,false) as AnimationPlayer
	if not player:
		player = AnimationPlayer.new()
		actor.add_child(player)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.add_animation_library("cast",HumanoidAnimator._load_library())
	player.play("cast/Idle")
	player.advance(.71 if driver else .17)
	players.append(player)
	var pose := Passenger.new()
	pose.actor = id
	pose.van = van
	pose.driver = driver
	sk.add_child(pose)
	pose.setup_from_skeleton(sk)
	var hinge := model.find_child("PuertaPosX" if actor.position.x>0. else "PuertaNegX",true,false)
	pose.bind_vehicle(actor,player,hinge)
	poses.append(pose)
	var contact := Node3D.new()
	vehicle.add_child(contact)
	HOME.contact(contact,Vector3.ZERO,Vector2(.68,.47))
	contacts.append(contact)
	var face := Face.new()
	face.bind(sk,actor,id,true)
	face.blink_time = 1.46 if driver else 2.41
	faces.append(face)


func present(clock: float, lens: Camera3D, voice := Vector4.ZERO, articulating := 0.) -> void:
	var t := clock if van else maxf(clock-Passenger.DEPART,0.)
	var dt := clock-last
	var distance := .0
	if van:
		# La suspensión cede al frenar y vuelve al reposo antes del diálogo.
		distance = -3.84*pow(1.-clampf(t/2.21,0.,1.),2.)
		vehicle.position = Vector3(0,0,distance)
		chassis.rotation.x = .036*exp(-pow((t-2.13)*4.4,2.))-.012*exp(-pow((t-2.49)*5.6,2.))
		entrance.visible = t>=Passenger.EXIT
		if entrance.visible:
			_van_camera(lens,t-Passenger.EXIT)
		else:
			var dolly := smoothstep(1.53,4.72,t)
			lens.position = Vector3(-3.6+.96*t/6.5+2.23*dolly,1.19+.59*dolly,7.-2.67*dolly)
			lens.look_at(Vector3(-.01,1.286+.4*dolly,.683+distance*.61))
			lens.fov = 28.4-4.9*dolly
	else:
		# El conductor termina de saludar antes de arrancar.
		distance = -.12*t-.571*pow(maxf(.0,t-1.72),2.)
		var correction := exp(.41*distance)
		vehicle.position = Vector3(.072*(1.-correction),ROAD_Y,-6.0+distance)
		vehicle.rotation.y = atan(-.02952*correction)
		if clock<Passenger.DEPART:
			_family_camera(lens,clock)
		else:
			# Cuando el auto se aleja, bajar a la altura de los ojos de los chicos.
			var follow := smoothstep(1.44,4.11,t)
			lens.position = Vector3(0,1.3-.16*follow,3.3)
			lens.look_at(Vector3(0,1.3-.31*follow,0.))
			lens.fov = 34.-2.3*follow
	for tire in wheels:
		tire.rotation.x = distance/(.382 if van else .354)
	for i in poses.size():
		poses[i].present(clock,dt)
		var pos := actors[i].position
		contacts[i].position = Vector3(pos.x,0.,pos.z)
		contacts[i].visible = poses[i].standing>.63
		if van:
			if i==0:
				var question := smoothstep(5.08,5.49,t)*(1.-smoothstep(6.02,6.42,t))
				var mood := Vector3(.35*question,.23*question,.49*(1.-question))
				faces[i].speak(dt,voice.x,mood,0.,0.,voice.y,voice.z,voice.w,articulating)
			else:
				var glance := smoothstep(3.15,3.86,t)*(1.-smoothstep(5.78,6.48,t))
				var grin := smoothstep(5.68,6.08,t)*(1.-smoothstep(6.34,6.75,t))
				faces[i].speak(dt,0.,Vector3(0.,.18*glance,.37-.23*grin),.23*glance+.39*grin)
		else:
			var wave := 1.-smoothstep(1.25,2.,clock)
			faces[i].speak(dt,0.,Vector3.ZERO,.16+.44*wave)
	last = clock


func _shot(lens: Camera3D, eye: Vector3, focus: Vector3, fov: float) -> void:
	lens.global_position = vehicle.to_global(eye)
	lens.look_at(vehicle.to_global(focus),vehicle.global_basis.y)
	lens.fov = fov


func _family_camera(lens: Camera3D, t: float) -> void:
	if t<1.65:
		_shot(lens,Vector3(.22,1.79,6.17-.32*t),Vector3(0,1.11,.86),34.)
	elif t<3.27:
		var glide := (t-1.65)/1.62
		_shot(lens,Vector3(3.82,1.42,2.39-.72*glide),Vector3(1.21,.84,.01),37.)
	else:
		var glide := smoothstep(3.27,5.6,t)
		_shot(lens,Vector3(-3.48,1.35,1.71-1.64*glide),Vector3(-.89,.83+.35*glide,-.2),37.-12.*glide)


func _van_camera(lens: Camera3D, t: float) -> void:
	if t<1.93:
		_shot(lens,Vector3(-3.83,1.59,-1.22+.53*t),Vector3(-1.05,1.05,.87),40.)
	elif t<3.76:
		_shot(lens,Vector3(3.92,1.34,-1.87+.6*(t-1.93)),Vector3(1.24,.9,.83),37.)
	elif t<6.69:
		var u := t-3.76
		_shot(lens,Vector3(-.23,1.13,5.67+.72*u),Vector3(.0,1.09-.07*u,.97+1.24*u),34.)
	else:
		var u := smoothstep(6.69,9.47,t)
		_shot(lens,Vector3(.27+.48*u,1.78+.17*u,1.64+1.58*u),Vector3(.0,.85+.58*u,5.03+2.69*u),51.-4.*u)
