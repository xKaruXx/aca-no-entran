extends "res://scripts/ui/prologue_stage.gd"
## Plano 1. Despedida a la altura de los ojos de los gemelos.
const Pose := preload("res://scripts/characters/farewell_pose.gd")
const Hall := preload("res://scripts/world/farewell_hall.gd")
const DAD_CUE := 3.65

var poses: Array[Pose] = []


func build() -> void:
	name = "Despedida"
	_dialogue(Vector2(.12,DAD_CUE),Vector2(3.45,6.73))
	add_child(Hall.new())
	_sun(Vector3(-33.,-38.,0.),Color("#ffdfb6"),.94,true)
	_sun(Vector3(-22.,139.,0.),Color("#91bbff"),.98,false)
	_cast("mama",Vector3(-.43,0,.02),1.70,.20,"agree")
	_cast("papa",Vector3(.43,0,-.06),1.83,-.22)
	_cast("maximo",Vector3(-.57,0,1.08),1.28,PI-.22)
	_cast("constantino",Vector3(.54,0,1.02),1.31,PI+.23)
	for id in actors:
		var sk := actors[id].find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		var pose := Pose.new()
		pose.actor = id
		sk.add_child(pose)
		pose.setup_from_skeleton(sk)
		poses.append(pose)


func present(t: float) -> void:
	# El tiempo de la viñeta también gobierna los clips y la cámara.
	if t >= DAD_CUE-.25 and last < DAD_CUE-.25:
		players.papa.play("familia/Idle_Talking",.38)
	if t >= 3.72 and last < 3.72:
		players.mama.play("familia/Idle",.38)
	if t >= 6.18 and last < 6.18:
		players.papa.play("familia/Idle",.4)
	for pose in poses:
		pose.time = t
		players[pose.actor].advance(t-last)
	var goodbye := smoothstep(6.05,6.8,t)
	# Papá se pone serio al pedir que no abran la puerta y se relaja al saludar.
	var warning := smoothstep(4.15,4.58,t)*(1.-smoothstep(5.24,5.79,t))
	var exchange := smoothstep(3.06,3.51,t)*(1.-smoothstep(4.05,4.47,t))
	faces.mama.gaze_target = Vector2(.68*exchange,-.37+.36*exchange)
	faces.papa.gaze_target = Vector2(-.62*(1.-smoothstep(3.11,3.56,t)),-.39+.23*exchange)
	_say("mama",t,t-last,0,Vector3.ZERO,.36+.34*goodbye)
	_say("papa",t,t-last,1,Vector3(0.,0.,.31*warning),.22*(1.-warning)+.41*goodbye)
	_say("maximo",t,t-last,-1,Vector3(.15*warning,0.,0.),.14+.43*goodbye)
	_say("constantino",t,t-last,-1,Vector3(0.,.26*(1.-warning),0.),.31+.37*goodbye)
	last = t
	# Desde los ojos de los gemelos. Retroceder al levantar las manos.
	var talking := smoothstep(.0,1.46,t)*(1.-smoothstep(5.75,7.78,t))
	var focus := lerpf(-.13,.14,smoothstep(2.75,4.21,t))*talking
	lens.position = Vector3(-focus*.5,1.34+.045*talking,3.23-.34*talking)
	lens.fov = 32.-10.1*talking
	lens.look_at(Vector3(focus,1.22+.19*talking,0.))
