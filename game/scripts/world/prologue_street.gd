extends Node3D
## La calle de la ventana y el contraplano de la camioneta usan la misma cuadra.
const HOME := preload("res://scripts/world/home_furniture.gd")
const Car := preload("res://scripts/world/neighborhood_car.gd")
const STREET := preload("res://assets/models/props/prologue_street.glb")
const Face := preload("res://scripts/characters/facial_performance.gd")
const CAST := {
	"mama": preload("res://assets/models/characters/mama.glb"),
	"papa": preload("res://assets/models/characters/papa.glb"),
	"ladron_novato_1": preload("res://assets/models/characters/ladron_novato_1.glb"),
	"ladron_novato_2": preload("res://assets/models/characters/ladron_novato_2.glb"),
}
var panel := 1
var van := false
var vehicle := Node3D.new()
var chassis := Node3D.new()
var wheels: Array[Node3D] = []
var meshes := {}
var players: Array[AnimationPlayer] = []
var faces: Array[Face] = []
var poses: Array[Passenger] = []
var actors: Array[Node3D] = []
var last := 0.


class Passenger extends "res://scripts/characters/farewell_pose.gd":
	var van := false
	var driver := false
	var wheel := Vector3.ZERO
	var facing := .0

	func _process_modification_with_delta(_dt: float) -> void:
		var sk := get_skeleton()
		var t := time
		var turn := smoothstep(2.45,3.14,t)*(1.-smoothstep(4.26,4.88,t))
		var glance := smoothstep(3.2,3.83,t)*(1.-smoothstep(5.22,5.82,t))
		var nod := .062*sin(4.9*t)
		var yaw := (.62*turn-.11) if not driver else -.52*glance
		if not van:
			yaw = (.13 if driver else -.12)*sin(t*1.88)-facing*.69
			_rotate_global(sk,sk.find_bone("Chest"),Quaternion(axis_up,-facing*.31))
		var pitch := -.104+nod*(1. if not driver else .46)
		_rotate_global(sk,sk.find_bone("Head"),Quaternion(axis_up,yaw)*Quaternion(axis_left,pitch))
		for side in ["Left","Right"]:
			var s := 1. if side=="Left" else -1.
			_aim(sk,side+"UpperLeg",axis_front-axis_up*.12,1.)
			_aim(sk,side+"LowerLeg",-axis_up+axis_front*.21,1.)
			if driver and van:
				var grip := sk.to_local(wheel+Vector3(s*.174,.124,.058))
				_grip(sk,side,grip,axis_left*s-axis_up,1.)
			elif van and side=="Left":
				# El acompañante señala la casa por encima del tablero.
				var point := smoothstep(3.44,4.16,t)*(1.-smoothstep(5.41,6.02,t))
				_aim(sk,"LeftUpperArm",axis_front*(.23+.63*point)-axis_up,1.)
				_aim(sk,"LeftLowerArm",axis_front+axis_up*(1.42*point-.38)-axis_left*(.19+.24*point),1.)
				_fingers(sk,"Left",.49*(1.-point))
				for joint in ["Proximal","Intermediate","Distal"]:
					var i := sk.find_bone("LeftIndex"+joint)
					if i>=0:
						var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
						sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(rest,point))
				var tip := sk.find_bone("LeftIndexDistal")
				var base := sk.find_bone("LeftIndexProximal")
				if point>0. and tip>=0 and base>=0:
					var current := sk.get_bone_global_pose(base).origin.direction_to(sk.get_bone_global_pose(tip).origin)
					var toward := (axis_front-axis_left*.85+axis_up*.51).normalized()
					_rotate_global(sk,sk.find_bone("LeftHand"),Quaternion.IDENTITY.slerp(Quaternion(current,toward),point))
			else:
				_aim(sk,side+"UpperArm",axis_front*.34-axis_up,1.)
				_aim(sk,side+"LowerArm",axis_front-axis_left*s*.46-axis_up*.28,1.)
				_fingers(sk,side,.54)
		if not van:
			var beat := sin(7.15*t+(0. if driver else 1.2))
			_wave(sk,"Right" if driver else "Left",beat,1.-smoothstep(1.5,2.5,t))


func _ready() -> void:
	van = panel == 4
	var source := STREET.instantiate()
	for obj in source.find_children("*","MeshInstance3D",true,false):
		meshes[obj.name] = obj.mesh
	source.free()
	_build_street()
	_build_vehicle()


func _asset(parent: Node3D, id: String, pos: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = id
	item.mesh = meshes[id]
	item.position = pos
	parent.add_child(item)
	for i in item.mesh.get_surface_count():
		var mat := item.mesh.surface_get_material(i) as StandardMaterial3D
		match mat.resource_name:
			"Glass":
				var paint := mat.duplicate() as StandardMaterial3D
				paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				paint.albedo_color = Color(.28,.48,.65,.047)
				paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				item.set_surface_override_material(i,paint)
			"Tail","Window":
				var paint := mat.duplicate() as StandardMaterial3D
				if not van:
					paint.emission_enabled = true
					paint.emission = paint.albedo_color
					paint.emission_energy_multiplier = 4.7 if id=="Familiar" else 1.14
				else:
					paint.albedo_color = Color("#2b4562")
				item.set_surface_override_material(i,paint)
			"Enamel":
				var worn := ShaderMaterial.new()
				worn.shader = preload("res://shaders/prologue_street.gdshader")
				item.set_surface_override_material(i,worn)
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
	var y := 0. if van else .937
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
	sky.position = Vector3(-1.43,.65 if van else -2.04,-29.9)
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
			var home := _asset(self,"Vecino",Vector3(7.23*s,y+.09,z))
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
		var home := _asset(self,"Vecino",Vector3(2.92,0,-7.35))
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
	halo.material_override = glow
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(halo)


func _build_vehicle() -> void:
	add_child(vehicle)
	vehicle.add_child(chassis)
	_asset(chassis,"Furgon" if van else "Familiar",Vector3.ZERO)
	HOME.contact(vehicle,Vector3.ZERO,Vector2(3.19,6.85))
	for s: float in [-1.,1.]:
		for z: float in ([-1.702,1.454] if van else [-1.414,1.418]):
			var tire := _asset(vehicle,"Rueda",Vector3(s*1.03,.383,z))
			tire.rotation.y = PI if s<0 else .0
			wheels.append(tire)
		if not van:
			_light(chassis,Vector3(.81*s,.467,2.463),"#ff3c32",.39,1.86)
			_glow(chassis,Vector3(.816*s,.782,2.15),.739,Color(1.,.14,.08,.44))
	if van:
		_light(chassis,Vector3(-.74,2.64,3.7),"#b5daff",2.24,5.24)
		_light(chassis,Vector3(-.12,1.49,1.48),"#ffb472",.36,1.45)
		_passenger("ladron_novato_1",false)
		_passenger("ladron_novato_2",true)
	else:
		_light(chassis,Vector3(-.08,1.61,1.88),"#ffd597",.82,1.71)
		_light(chassis,Vector3(.23,1.28,3.51),"#fff1d4",1.17,2.9)
		_passenger("mama",false)
		_passenger("papa",true)


func _passenger(id: String, driver: bool) -> void:
	var actor: Node3D = CAST[id].instantiate()
	var side := 1. if driver else -1.
	actor.position = Vector3(.415*side,.259,1.026 if driver else .877) if van else Vector3(.394*side,.107,1.037)
	actor.scale = Vector3.ONE*(1.792 if van else 1.561)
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
	poses.append(pose)
	var face := Face.new()
	face.bind(sk,actor,id,true)
	face.blink_time = 1.46 if driver else 2.41
	faces.append(face)


func present(t: float, lens: Camera3D) -> void:
	var distance := .0
	if van:
		# La suspensión cede al frenar y vuelve al reposo antes del diálogo.
		distance = -3.84*pow(1.-clampf(t/2.21,0.,1.),2.)
		vehicle.position = Vector3(0,0,distance)
		chassis.rotation.x = .036*exp(-pow((t-2.13)*4.4,2.))-.012*exp(-pow((t-2.49)*5.6,2.))
		var dolly := smoothstep(1.53,4.72,t)
		lens.position = Vector3(-3.6+.96*t/6.5+2.23*dolly,1.19+.59*dolly,7.-2.67*dolly)
		lens.look_at(Vector3(-.01,1.286+.4*dolly,.683+distance*.61))
		lens.fov = 28.4+4.91*dolly
	else:
		# El auto parte despacio y acelera cuando los dos vuelven a mirar la calle.
		distance = -.12*t-.571*pow(maxf(.0,t-1.72),2.)
		# Mantener los dos espejos dentro del carril al pasar entre los estacionados.
		var correction := exp(.41*distance)
		vehicle.position = Vector3(.072*(1.-correction),.937,-5.56+distance)
		vehicle.rotation.y = atan(-.02952*correction)
		lens.position = Vector3(0,1.3,3.3)
		lens.look_at(Vector3(0,1.3,0))
		lens.fov = 34.
	for tire in wheels:
		tire.rotation.x = distance/.385*signf(tire.position.x)
	for i in players.size():
		var dt := t-last
		poses[i].time = t
		poses[i].wheel = chassis.to_global(Vector3(.419,1.411,1.296))
		players[i].advance(dt)
		if van:
			var speaks := smoothstep(2.89,3.08,t)*(1.-smoothstep(5.89,6.12,t))
			var phrase := (.52+.31*sin(19.*t)+.15*sin(11.1*t))*smoothstep(.016,.141,absf(t-4.197))
			var mood := Vector3(0.,0.,.57) if i==0 else Vector3(0.,.26,.37)
			faces[i].speak(dt,speaks*phrase if i==0 else 0.,mood)
		else:
			var turn := smoothstep(1.91-i*.17,3.22-i*.17,t)
			var side := 1. if i==0 else -1.
			poses[i].facing = side*.58*(1.-turn)
			actors[i].rotation.y = poses[i].facing+side*PI*turn
			faces[i].speak(dt,0.)
	last = t
