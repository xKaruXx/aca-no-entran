extends HumanoidOverlayModifier
const Solid := preload("res://scripts/characters/grip_solid.gd")
## Las dos manos se dirigen al mismo plano de escritura. Los dedos se adaptan
## al espesor de la tapa, al lápiz o al mango de la linterna.
var time := 0.
var draws := false
var book: Node3D
var pencil: Node3D
var torch: Node3D


func setup_from_skeleton(sk: Skeleton3D) -> void:
	super.setup_from_skeleton(sk)
	if draws:
		book = Node3D.new()
		pencil = Node3D.new()
	else:
		torch = Node3D.new()


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	var agreement := smoothstep(1.53, 2.47, time)
	var turn := smoothstep(2.15, 2.93, time)
	var nod := sin(PI * smoothstep(2.48, 2.95, time))
	var focus := smoothstep(.46, .95, time) * (1. - smoothstep(1.5, 1.98, time))
	var angle := (-.16 if draws else .18) + (.13 if draws else -.33) * (1.-agreement)
	var lean := .07 * focus + .04 * nod - .064 * turn
	_rotate_global(sk, _bones.Chest, Quaternion(axis_up, angle) * Quaternion(axis_left, lean))
	var gaze := (lerpf(1.08, .49, turn) if draws else lerpf(-1.38, -.71, turn)) - angle
	gaze += .075 * sin(4.2*time) * (1.-turn) + .026*sin(3.*time)
	var pitch := .03 + .27 * agreement + .14 * nod - .315 * turn
	if draws:
		gaze -= 1.03 * focus
		pitch += .35 * focus
	else:
		pitch += .14 * focus
	var tilt := (.07 if draws else -.085) * cos(time * 2.1)
	_rotate_global(sk, _bones.Head, Quaternion(axis_up, gaze) * Quaternion(axis_left, pitch) * Quaternion(axis_front, tilt))
	if draws:
		_write(sk, focus, turn)
		var cover := Solid.box(book.global_transform,Vector3(.155,.18,.018))
		var lead := Solid.capsule(pencil.to_global(Vector3.UP*.02),pencil.to_global(Vector3.UP*.136),.007*pencil.global_basis.x.length())
		hands.Left.physics.resolve(sk,hands.Left,self,{"solid":cover})
		hands.Right.physics.resolve(sk,hands.Right,self,{"solid":lead,"obstacles":[cover]})
	else:
		_light(sk, turn)
		var grip := Solid.capsule(torch.to_global(Vector3.UP*.035),torch.to_global(Vector3.DOWN*.046),.017*torch.global_basis.x.length())
		torch.global_position += hands.Right.physics.resolve(sk,hands.Right,self,{"solid":grip},true)


# El eje de agarre atraviesa los nudillos desde el meñique hasta el índice.
func _hold(sk: Skeleton3D, side: String, center: Vector3, axis: Vector3, forward: Vector3) -> Vector3:
	var x := axis.normalized()
	var y := forward.slide(x).normalized()
	var z := x.cross(y)
	var left := side == "Left"
	var curl := -z if left else z
	var wrist := center - y * (.051 if draws else .06) - curl * .013
	_grip(sk, side, wrist, Vector3(.59 if left else -.59,-1.,-.31), 1.)
	var hand := sk.find_bone(side+"Hand")
	var hand_pos := sk.get_bone_global_pose(hand).origin
	var middle := hand_pos.direction_to(sk.get_bone_global_pose(sk.find_bone(side+"MiddleProximal")).origin)
	var index := sk.get_bone_global_pose(sk.find_bone(side+"IndexProximal")).origin
	var little := sk.get_bone_global_pose(sk.find_bone(side+"LittleProximal")).origin
	var across := (index-little).slide(middle).normalized()
	var q := Basis(x,y,z) * Basis(across,middle,across.cross(middle)).inverse()
	_rotate_global(sk, hand, q.orthonormalized().get_rotation_quaternion())
	hands[side].pose(sk,("box" if left else "pen") if draws else "torch",1.)
	return hand_pos + y * (.051 if draws else .06) + curl * .013


func _write(sk: Skeleton3D, focus: float, turn: float) -> void:
	var at := Vector3(0., .548 + .017*focus + .022*turn + .003*sin(time*3.), .169 - .013*focus)
	var b := Basis(Vector3.UP, .37) * Basis(Vector3.RIGHT, .57 + .26*focus - .19*turn) * Basis(Vector3.BACK, .11)
	book.transform = Transform3D(b, at)
	_hold(sk, "Left", book.transform * Vector3(.055,-.025,.007), b.y, -b.x+b.z*.45)
	var line := Vector3(-.03+.03*sin(15.*time),.017+.011*sin(27.*time),-.01)
	var raise := .013 * sin(PI * smoothstep(1.72, 2.49, time))
	var tip := book.transform * Vector3(-.054,.052+raise,-.073).lerp(line, focus)
	var axis := (b.y*.8 - b.x*.35 - b.z*(.54+.29*focus)).normalized()
	pencil.transform = Transform3D(Basis(Quaternion(Vector3.UP,axis)), tip)
	_hold(sk, "Right", tip + axis*.045, axis, Vector3(.39,.18,1.))


func _light(sk: Skeleton3D, turn: float) -> void:
	hands.Left.pose(sk,"relax",1.)
	var up := smoothstep(1.95, 2.64, time)
	var sweep := sin(PI * smoothstep(2.39, 3.44, time))
	var angle := 1.16 - .37 * up + .19*sweep + .035*sin(time*4.)
	var axis := (Basis(Vector3.UP, .012 + .17*turn - .39*sweep) * Basis(Vector3.RIGHT,-angle)).z
	var grip := Vector3(-.045 + .054*up, .508 + .077*up + .033*sweep + .003*cos(3.*time), .105 + .045*up)
	var actual := _hold(sk, "Right", grip, axis, Vector3(.72,.06,.91))
	torch.transform = Transform3D(Basis(Quaternion(Vector3.UP,axis)),actual)
	_aim(sk, "LeftUpperArm", Vector3(.38,-1.,-.34), .87)
	_aim(sk, "LeftLowerArm", Vector3(-.25,-.7,.69), .69)
