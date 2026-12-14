extends Node3D
## Pose de cine sobre el esqueleto de Tiimo, sin IA, colisiones ni eventos del nivel.
const Model := preload("res://assets/models/characters/tiimo.glb")
var sk: Skeleton3D
var bones := {}
var anchor := Vector3.ZERO
var yaw := 0.


func setup(at: Vector3, heading: float, height: float) -> void:
	anchor = at
	yaw = heading
	var dog := Model.instantiate() as Node3D
	add_child(dog)
	dog.scale = Vector3.ONE * height
	sk = dog.find_children("*","Skeleton3D",true,false)[0]
	for i in sk.get_bone_count():
		bones[String(sk.get_bone_name(i)).trim_prefix("tripo__")] = i
	preload("res://scripts/characters/wardrobe.gd").bind(sk,dog,"tiimo")


func _turn(key: String, angles: Vector3) -> void:
	var i: int = bones[key]
	var rest := sk.get_bone_rest(i).basis.orthonormalized()
	var axes := (sk.transform.basis*sk.get_bone_global_rest(i).basis).orthonormalized()
	var spin := axes.inverse()*Basis.from_euler(angles)*axes
	sk.set_bone_pose_rotation(i,(rest*spin).orthonormalized().get_rotation_quaternion())


func present(panel: int, t: float) -> void:
	var turn := 0.
	var tilt := 0.
	var cock := .05*sin(t*3.)
	var rise := 0.
	var wag := sin(10.*t)
	var step := 0.
	match panel:
		1:
			# Cuando se oye su nombre se vuelve hacia los chicos.
			var answer := smoothstep(1.46,2.54,t)
			step = .74*answer
			turn = .99*answer+.08*sin(t*2.)
			tilt = -.19*answer
			cock += .31*smoothstep(2.54,3.02,t)-.52*smoothstep(3.9,4.57,t)
		2:
			var jump := smoothstep(1.23,1.78,t)
			var howl := smoothstep(1.98,2.45,t)*(1.-smoothstep(3.23,4.44,t))
			rise = .96*jump
			tilt = -.32*smoothstep(.66,1.06,t)+.45*jump-.44*howl
			turn = -.64*(1.-smoothstep(.73,1.27,t))-.45*smoothstep(3.58,4.52,t)
			cock += .07*sin(11.*t)*howl
			wag *= .37
		5:
			turn = -.47+.92*smoothstep(1.51,2.53,t)-.44*smoothstep(2.88,3.51,t)
			tilt = -.23+.18*smoothstep(2.79,3.54,t)-.22*sin(PI*smoothstep(3.66,4.03,t))
			cock += .19*cos(4.4*t)
	# El giro del cuerpo usa como pivote las patas traseras.
	var pivot := Vector3(0,.008,-.342)*sk.get_parent_node_3d().scale.x
	var facing := Basis(Vector3.UP,yaw+step)
	basis = facing*Basis(Vector3.RIGHT,-rise)
	position = anchor+facing*pivot-basis*pivot
	_turn("Head_0",Vector3(tilt*.39,turn*.56,0))
	_turn("Head_1",Vector3(tilt*.61,turn*.44,cock))
	_turn("bone_17",Vector3(0,0,.45*cock))
	_turn("bone_19",Vector3(0,0,-.45*cock))
	for i in 3:
		_turn("Tail_"+str(i),Vector3(.07*wag,.27*sin(10.*t-.6*i)*(.33 if panel==2 else 1.),0))
	for side in ["Left","Right"]:
		var reach := .12*sin(16.*t+(0. if side=="Left" else PI))*rise
		var stride := sin(PI*step/.74)*sin(4.*PI*step/.74+(0. if side=="Left" else PI))
		_turn("0_"+side+"_Limb_0",Vector3(-.46*rise+reach+.41*stride,0,0))
		_turn("0_"+side+"_Limb_1",Vector3(-.22*rise-.55*maxf(stride,0.),0,0))
		_turn("1_"+side+"_Limb_0",Vector3(-.37*stride,0,0))
		_turn("1_"+side+"_Limb_1",Vector3(.57*maxf(-stride,0.),0,0))
