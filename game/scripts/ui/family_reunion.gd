extends "res://scripts/ui/prologue_stage.gd"
## Medianoche. Los restos de la limpieza y la respuesta de papá dependen de la partida.
const Street := preload("res://scripts/world/prologue_street.gd")
const Art := preload("res://scripts/world/home_furniture.gd")
const Pet := preload("res://scripts/characters/prologue_tiimo.gd")
var street: Street
var dog: Pet
var poses: Array[ReunionPose] = []
var tidy := false


func line_key(index: int) -> String:
	if panel==1:
		if index==0:
			return "EPI_MOM"
		return "EPI_NEAT" if tidy else "EPI_MESS"
	return "EPI_M" if index==0 else "EPI_C"


func build() -> void:
	tidy = GameState.final_rank in ["S","A"]
	env.tonemap_exposure = .91
	if panel==0:
		size = Vector2i(1440,610)
		street = Street.new()
		street.panel = 1
		add_child(street)
		# En la despedida el barrio se inclina para la toma desde la ventana.
		# Ahora la cámara está a la altura del cordón.
		street.transform = Transform3D.IDENTITY
		# Contraplano. Extender la vereda y las casas detrás del auto.
		var y := Street.ROAD_Y
		street._bed(Vector3(0,y-.12,10.),Vector3(32,.24,20.1),"#33445b")
		for side: float in [-1.,1.]:
			street._bed(Vector3(6.3*side,y-.024,10.),Vector3(5.6,.221,20.1),"#8188a1")
			for i in 2:
				var z := 2.72+8.4*i
				street._house(Vector3(7.23*side,y+.09,z)).rotation.y = -side*1.42
				var pole := Vector3(3.82*side,y+.09,z-.5)
				Art.spawn(street,"Farol",pole)
				street._light(street,pole+Vector3.UP*3.29,"#ffcf82",2.,6.6)
			street._light(street.chassis,Vector3(side*.71,.69,-2.45),"#ffda94",1.75,3.5)
			street._glow(street.chassis,Vector3(side*.71,.66,-2.22),.75,Color(1.,.84,.57,.54))
		street._house(Vector3(.6,y,17.7)).rotation.y = PI
		return
	if panel==1:
		_dialogue(Vector2(.18,2.72),Vector2(2.44,5.48))
	else:
		_dialogue(Vector2(.18,3.26),Vector2(2.88,5.68))
	var hall := preload("res://scripts/world/farewell_hall.gd").new()
	add_child(hall)
	_sun(Vector3(-38,-28,0),Color("#ffdfbc"),1.05,true)
	_sun(Vector3(-21,143,0),Color("#9dc6ff"),.89,false)
	if panel==1:
		_cast("mama",Vector3(-.32,0,.04),1.70,.19,"familia/Idle_Talking")
		_cast("papa",Vector3(.51,0,-.06),1.83,-.18)
		if not tidy:
			for i in 5:
				var brick := Art.spawn(hall,"Bloque"+str(i%3),Vector3(-.72+.32*i,.055,.66+.15*cos(i*2.)))
				brick.rotation.y = 1.8*i
			Art.spawn(hall,"Pantufla",Vector3(.69,.012,.81)).rotation.y = -.62
	else:
		var seat := Art.spawn(hall,"Sofa",Vector3(0,0,.46))
		seat.rotation.y = PI
		_cast("maximo",Vector3(-.46,.206,.74),1.28,.31,"familia/Sitting_Idle")
		_cast("constantino",Vector3(.46,.21,.74),1.31,-.31,"familia/Sitting_Idle")
		players.constantino.advance(.81)
		dog = Pet.new()
		add_child(dog)
		dog.setup(Vector3(0,.493,.73),0.,.48)
	for id in actors:
		var sk := actors[id].find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		var pose := ReunionPose.new()
		pose.actor = id
		pose.mess = not tidy
		pose.pet = dog
		sk.add_child(pose)
		pose.setup_from_skeleton(sk)
		poses.append(pose)


func present(t: float) -> void:
	var dt := t-last
	if street:
		# La calle tiene el frente del auto sobre -Z. Frenar sin invertir los clips.
		var roll := -3.88*pow(1.-clampf(t/3.57,0.,1.),2.)
		street.present(8.2+t,lens)
		street.vehicle.position = Vector3(0,Street.ROAD_Y,-6.5-roll)
		street.vehicle.rotation.y = 0.
		street.chassis.rotation.x = -.018*exp(-pow((t-3.47)*5.,2.))
		for tire in street.wheels:
			tire.rotation.x = roll/.354
		lens.position = Vector3(-2.99,1.44,-11.82+.24*t)
		lens.look_at(street.vehicle.global_position+Vector3(0,1.,-.64))
		lens.fov = 33.
	elif dog:
		var close := smoothstep(.16,4.94,t)
		dog.present(6,t)
		lens.position = Vector3(-.21+.34*close,1.09,3.81-.49*close)
		lens.look_at(Vector3(.0,.87,.78))
		lens.fov = 26.
		var laugh_m := smoothstep(2.79,3.1,t)
		var laugh_c := smoothstep(5.62,5.94,t)
		# Cierran los ojos al recibir el lametón y se ríen en dos tiempos.
		_say("maximo",t,dt,0,Vector3.ZERO,.21+.73*laugh_m,
				1.-smoothstep(.07,.29,absf(t-2.98)),_laugh(t-2.94))
		_say("constantino",t,dt,1,Vector3(0,.13*(1.-laugh_c),0),.31+.69*laugh_c,
				1.-smoothstep(.12,.34,absf(t-5.87)),_laugh(t-5.78))
	else:
		if t>=2.55 and last<2.55:
			players.papa.play("familia/Idle_Talking",.28)
			players.mama.play("familia/Idle",.28)
		# Mostrar el piso al seguir la mirada y volver a la reacción del padre.
		var look := smoothstep(1.32,3.11,t)
		var floor_view := look*(1.-smoothstep(4.42,5.77,t))
		lens.position = Vector3(-.39+.5*look,1.31,3.28+.67*floor_view)
		lens.look_at(Vector3(-.08+.26*look,1.31-.47*floor_view,0))
		lens.fov = 28.+6.*floor_view
		var surprise := smoothstep(1.78,2.73,t)*(1.-smoothstep(4.54,5.56,t))
		_say("mama",t,dt,0,Vector3(.34*surprise,0.,0.),.44-.21*surprise)
		var reaction := Vector3(.27,.32,0.) if tidy else Vector3(.41,0.,.28)
		_say("papa",t,dt,1,reaction*surprise,.48 if tidy else .24*(1.-surprise))
	for pose in poses:
		pose.time = t
		players[pose.actor].advance(dt)
	last = t


func _laugh(beat: float) -> float:
	return .71*(1.-smoothstep(.046,.2,absf(beat-.17))) + .51*(1.-smoothstep(.025,.21,absf(beat-.49)))


class ReunionPose extends "res://scripts/characters/farewell_pose.gd":
	var mess := false
	var pet: Pet

	func _process_modification_with_delta(_dt: float) -> void:
		var sk := get_skeleton()
		var dir := 1. if actor in ["mama","maximo"] else -1.
		var kid := actor in ["maximo","constantino"]
		var turn := smoothstep(.58,1.77,time)*(1.-smoothstep(4.88,6.3,time))
		var nod := .048*sin(5.*time+dir)
		var lean := .0
		if kid:
			lean = smoothstep(.5,2.,time)*(.19+.032*sin(4.*time))
			var beat := time-(2.94 if dir>0. else 5.78)
			var hello := smoothstep(-1.24,-.31,beat)*(1.-smoothstep(.02,.58,beat))
			var laugh := smoothstep(.02,.34,beat)*(1.-smoothstep(.41,.93,beat))
			lean += (.071 if dir>0. else .02)*hello-.11*laugh
			nod -= (.09 if dir>0. else .16)*laugh
			turn = maxf(turn,hello)
			var side := "Left" if dir>0. else "Right"
			_aim(sk,side+"UpperArm",axis_front*.49+axis_left*dir*.74-axis_up,turn)
			_aim(sk,side+"LowerArm",axis_front+axis_left*dir*.82+axis_up*.16,turn)
			hands[side].pose(sk,"open",turn)
			_rotate_global(sk,_bones.Chest,Quaternion(axis_front,-dir*lean))
			if pet:
				_support(sk,side,dir,smoothstep(-.83,-.34,beat)*(1.-smoothstep(.26,.71,beat)))
		else:
			_fingers(sk,"Left",1.)
			_fingers(sk,"Right",1.)
			lean = (.48 if mess else .16)*smoothstep(1.69,2.73,time)*(1.-smoothstep(4.55,5.65,time))
		_rotate_global(sk,_bones.Head,Quaternion(axis_up,dir*.28*turn)*Quaternion(axis_left,nod+lean)*Quaternion(axis_front,dir*.073*turn))
		if pet:
			var head := sk.global_transform*sk.get_bone_global_pose(_bones.Head)*sk.get_bone_global_rest(_bones.Head).affine_inverse()
			var cheek := Vector3(.054,.788,.094) if dir>0. else Vector3(-.061,.773,.086)
			pet.lick(time,dir>0.,head*cheek)

	func _support(sk: Skeleton3D, side: String, dir: float, weight: float) -> void:
		if weight<=.001:
			return
		# La mano sube con Tiimo y se retira antes de que aterrice en el almohadón.
		var goal := sk.to_local(pet.paw(dir>0.))
		var hand := hands[side]
		var toward := sk.global_basis.orthonormalized().inverse()*Vector3(dir*.59,0.,.807)
		var across := -dir*toward.cross(axis_up).normalized()
		var palm := Basis(across,toward,across.cross(toward)).orthonormalized()
		var wrist := goal-(toward*1.03+axis_up*.21)*hand.length
		_grip(sk,side,wrist,axis_left*dir*.46-axis_up,weight)
		var rotation := (palm*hand.frame(sk).transposed()).orthonormalized().get_rotation_quaternion()
		_rotate_global(sk,hand.wrist,Quaternion.IDENTITY.slerp(rotation,weight))
