extends Node3D
## Pose de cine sobre el esqueleto de Tiimo, sin IA, colisiones ni eventos del nivel.
const Model := preload("res://assets/models/characters/tiimo.glb")
var sk: Skeleton3D
var bones := {}
var anchor := Vector3.ZERO
var yaw := 0.
var _model := Transform3D.IDENTITY
var _height := 1.
var _on_sofa := false
var _tongue: MeshInstance3D


func setup(at: Vector3, heading: float, height: float) -> void:
	anchor = at
	yaw = heading
	var dog := Model.instantiate() as Node3D
	add_child(dog)
	dog.scale = Vector3.ONE * height
	sk = dog.find_children("*","Skeleton3D",true,false)[0]
	_height = height
	_model = global_transform.affine_inverse()*sk.global_transform
	for i in sk.get_bone_count():
		bones[String(sk.get_bone_name(i)).trim_prefix("tripo__")] = i
	preload("res://scripts/characters/wardrobe.gd").bind(sk,dog,"tiimo")


func _turn(key: String, angles: Vector3) -> void:
	var i: int = bones[key]
	var rest := sk.get_bone_rest(i).basis.orthonormalized()
	var rig := _model.basis if _on_sofa else sk.transform.basis
	var axes := (rig*sk.get_bone_global_rest(i).basis).orthonormalized()
	var spin := axes.inverse()*Basis.from_euler(angles)*axes
	sk.set_bone_pose_rotation(i,(rest*spin).orthonormalized().get_rotation_quaternion())


func present(panel: int, t: float) -> void:
	_on_sofa = panel==6
	if _tongue:
		_tongue.hide()
	if _on_sofa:
		_reunion(t)
		return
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


func _reunion(t: float) -> void:
	# El apoyo trasero se queda en el almohadón mientras el pecho sube.
	var first := smoothstep(1.38,2.77,t)*(1.-smoothstep(3.18,4.12,t))
	var second := smoothstep(4.12,5.61,t)*(1.-smoothstep(6.02,6.78,t))
	var side := second-first
	var lift := first+second
	var greet := smoothstep(2.47,2.94,t)*(1.-smoothstep(3.1,3.43,t))
	greet += smoothstep(5.32,5.78,t)*(1.-smoothstep(5.96,6.29,t))
	var pivot := Vector3(0.,0.,-.357)*_height
	var yaw_shift := side*.94
	var rise := .38*lift+.075*greet
	basis = Basis(Vector3.UP,yaw+yaw_shift)*Basis(Vector3.RIGHT,-rise)
	position = anchor+pivot-basis*pivot+Vector3(.085*second-.048*first,-.009,.054*second+.022*first)
	var look := side*.56+.25*sin(3.1*t)*(1.-lift)
	var pitch := -.09*lift-.055*greet+.041*sin(5.*t)
	var cock := .12*sin(4.*t)
	_turn("Head_0",Vector3(pitch*.45,look*.46,0))
	_turn("Head_1",Vector3(pitch*.55,look*.54,cock))
	_turn("bone_17",Vector3(0,0,.43*cock))
	_turn("bone_19",Vector3(0,0,-.43*cock))
	for i in 3:
		_turn("Tail_"+str(i),Vector3(.09*cos(10.*t),(.27+.12*lift)*sin(12.*t-.6*i),0))
	for leg in ["Left","Right"]:
		var step := .093*sin(14.*t+(0. if leg=="Left" else PI))*4.*lift*(1.-lift)
		_turn("0_"+leg+"_Limb_0",Vector3(-.29*lift+step,0,0))
		_turn("0_"+leg+"_Limb_1",Vector3(.24*lift-.5*step,0,0))
		_turn("1_"+leg+"_Limb_0",Vector3(.1*lift,0,0))
		_turn("1_"+leg+"_Limb_1",Vector3(-.09*lift,0,0))


func paw(maximo: bool) -> Vector3:
	var bone := int(bones["0_Left_Limb_3" if maximo else "0_Right_Limb_3"])
	var foot := sk.global_transform*sk.get_bone_global_pose(bone)*sk.get_bone_global_rest(bone).affine_inverse()
	var pad := Vector3(.113 if maximo else -.113,.003,.16)
	return foot*(_model.affine_inverse()*(pad*_height))


func lick(t: float, maximo: bool, cheek: Vector3) -> void:
	# La mejilla llega desde el modificador del gemelo, después de girar su cabeza.
	var beat := t-(2.94 if maximo else 5.78)
	if not _on_sofa or absf(beat)>.27:
		return
	if not _tongue:
		_tongue = _make_tongue()
		add_child(_tongue)
	var bone := int(bones.Head_1)
	var head := sk.global_transform*sk.get_bone_global_pose(bone)*sk.get_bone_global_rest(bone).affine_inverse()
	var mouth := head*(_model.affine_inverse()*(Vector3(0,.551,.453)*_height))
	var sweep := smoothstep(-.17,.12,beat)
	var extension := 1.-smoothstep(.087,.26,absf(beat))
	var goal := cheek+Vector3.UP*lerpf(-.014,.015,sweep)
	var axis := (goal-mouth).normalized()
	var length := minf(.077,mouth.distance_to(goal))*extension
	if length<.002:
		_tongue.hide()
		return
	var side := Vector3.UP.cross(axis).normalized()
	var normal := axis.cross(side)
	_tongue.global_transform = Transform3D(Basis(side,normal,axis*(length/.07)),mouth)
	_tongue.show()


func _make_tongue() -> MeshInstance3D:
	# Una sola superficie curva, de sección elíptica y punta redondeada.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var u := i/9.
		var taper := sqrt(1.-pow(u,6.))
		for j in 12:
			var a := TAU*j/12.
			tool.set_normal(Vector3(.5*cos(a),sin(a),.44*pow(u,5.)).normalized())
			tool.add_vertex(Vector3(.014*taper*cos(a),.006*taper*sin(a)-.009*sin(PI*u),.07*u))
			if i==0:
				continue
			var v := i*12+j
			var w := i*12+(j+1)%12
			for index in [v-12,v,w,w,w-12,v-12]:
				tool.add_index(index)
	var tip := MeshInstance3D.new()
	tip.mesh = tool.commit()
	var tint := StandardMaterial3D.new()
	tint.albedo_color = Color("#e35f74")
	tint.roughness = .55
	tip.material_override = tint
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return tip
