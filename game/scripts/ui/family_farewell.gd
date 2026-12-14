extends "res://scripts/ui/prologue_stage.gd"
## Plano 1. Despedida a la altura de los ojos de los gemelos.
const Pose := preload("res://scripts/characters/farewell_pose.gd")
const Hall := preload("res://scripts/world/farewell_hall.gd")
const DAD_CUE := 3.65

var poses: Array[Pose] = []


func build() -> void:
	name = "Despedida"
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
	faces.mama.speak(t-last,_speech(t,.14,1.98,3.45))
	faces.papa.speak(t-last,_speech(t,DAD_CUE,4.62,6.73))
	last = t
	# Desde los ojos de los gemelos. Retroceder al levantar las manos.
	var talking := smoothstep(.0,1.46,t)*(1.-smoothstep(5.75,7.78,t))
	var focus := lerpf(-.17,.18,smoothstep(2.75,4.21,t))*talking
	lens.position = Vector3(-focus*.5,1.34+.045*talking,3.23-.34*talking)
	lens.fov = 32.-5.4*talking
	lens.look_at(Vector3(focus,1.22+.15*talking,0.))
