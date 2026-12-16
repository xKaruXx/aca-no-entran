extends Node3D
## Un figurante de la cuadra. Rig adulto, ropa y utilería propias. No es un
## enemigo ni entra en la casa, tampoco participa de la IA ni de las colisiones.
const Art := preload("res://scripts/world/home_furniture.gd")
const Face := preload("res://scripts/characters/facial_performance.gd")
const Sound := preload("res://scripts/world/street_sounds.gd")
const RING := 4.5
const WAIT := 7.
const LEAVE := 16.5
const END := LEAVE + 4.2
var kind := ""
var elapsed := 0.
var identified := false
var _rang := false
var _spoke := false
var _voice := AudioStreamPlayer.new()
var _player: AnimationPlayer
var _pose := Greeting.new()
var _face := Face.new()
var _walk := false


class Greeting extends "res://scripts/characters/farewell_pose.gd":
	var delivery := false
	var parcel: Node3D

	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		var listen := smoothstep(5.9, 7.3, time) * (1. - smoothstep(15.6, 16.4, time))
		var nod := -.063 * sin(time*4.3) * listen
		_rotate_global(sk, _bones.Head, Quaternion(axis_up, .24*listen) * Quaternion(axis_left, nod))
		_fingers(sk, "Left", 1.)
		_fingers(sk, "Right", 1.)
		var effort := smoothstep(4.08, 4.53, time) * (1. - smoothstep(5.31, 5.69, time))
		if effort > 0.:
			var pulse := 0.
			for tap: float in [.06, .245, .58]:
				pulse += exp(-pow((time - 4.5 - tap) * 21., 2.))
			_aim(sk, "RightUpperArm", axis_front - axis_up * .57, effort)
			_aim(sk, "RightLowerArm", axis_up + axis_front * (.48 + pulse * .67), effort)
			hands.Right.pose(sk, "grip", effort)
		if delivery:
			# Bandeja horizontal sobre el antebrazo, con el codo junto al torso.
			_aim(sk, "LeftUpperArm", -axis_up + axis_left * .28 + axis_front * .25, 1.)
			_aim(sk, "LeftLowerArm", axis_front - axis_left * .52 + axis_up * .08, 1.)
			var wrist := sk.to_global(sk.get_bone_global_pose(_bones.LeftHand).origin)
			parcel.global_position = wrist + sk.global_basis.orthonormalized() * (axis_up*.048 + axis_front*.062)
		var wave := smoothstep(7.1, 7.62, time) * (1. - smoothstep(9.74, 10.3, time))
		if wave > 0.:
			_wave(sk, "Right", sin(time*6.7), wave)


func _ready() -> void:
	var courier := kind == "delivery"
	var model_id := "papa" if courier else "mama"
	var model: Node3D = load("res://assets/models/characters/" + model_id + ".glb").instantiate()
	model.scale = Vector3(1.72, 1.79, 1.72) if courier else Vector3(1.75, 1.58, 1.75)
	add_child(model)
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_player = model.find_child("*AnimationPlayer*", true, false) as AnimationPlayer
	if not _player:
		_player = AnimationPlayer.new()
		model.add_child(_player)
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.add_animation_library("cast", HumanoidAnimator._load_library())
	_player.play("cast/Idle")
	_player.advance(.41)
	_face.bind(sk, model, model_id, true)
	_costume(sk, courier)
	_pose.delivery = courier
	sk.add_child(_pose)
	_pose.setup_from_skeleton(sk)
	Art.contact(self, Vector3.ZERO, Vector2(.68, .49))
	_voice.stream = Sound.make(kind)
	_voice.volume_db = -10.
	add_child(_voice)
	var accent := OmniLight3D.new()
	accent.light_energy = .87
	accent.light_color = Color("#ffdfae")
	accent.omni_range = 2.25
	accent.position = Vector3(.4, 1.95, .85)
	add_child(accent)
	position = Vector3(-3.97, .02, -11.83)


func _piece(at: Vector3, size: Vector3, color: String, parent: Node3D, round_shape := true) -> void:
	var part := MeshInstance3D.new()
	part.mesh = SphereMesh.new() if round_shape else BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = .81
	part.material_override = mat
	part.position = at
	part.scale = Vector3(size.x, size.y * (.5 if round_shape else 1.), size.z)
	parent.add_child(part)


func _costume(sk: Skeleton3D, courier: bool) -> void:
	# Los accesorios se anclan al cráneo. El material de la familia no se modifica.
	var crown := BoneAttachment3D.new()
	sk.add_child(crown)
	crown.bone_name = "Head"
	var hat := Node3D.new()
	crown.add_child(hat)
	var rest := sk.global_transform * sk.get_bone_global_rest(sk.find_bone("Head"))
	hat.transform = rest.affine_inverse() * Transform3D(global_basis, rest.origin)
	var h := .218 if courier else .221
	var cloth := "#b7232f" if courier else "#269589"
	_piece(Vector3(0,h,0), Vector3(.345,.362,.382), cloth, hat)
	if courier:
		_piece(Vector3(0,h-.043,.175), Vector3(.32,.036,.24), "#99252b", hat)
		_piece(Vector3(0,h+.024,.182), Vector3(.1,.098,.022), "#ffe5a7", hat)
		_pose.parcel = Node3D.new()
		add_child(_pose.parcel)
		for i in 2:
			_piece(Vector3(0,i*.052,0), Vector3(.421,.05,.425), "#f4c17a", _pose.parcel, false)
			_piece(Vector3(0,.013+i*.052,0), Vector3(.426,.016,.431), cloth, _pose.parcel, false)
		_piece(Vector3(0,.08,0), Vector3(.26,.008,.26), "#b62d26", _pose.parcel)
		for pos in [Vector3(.061,.084,.042),Vector3(-.052,.084,.028),Vector3(.025,.084,-.059)]:
			_piece(pos, Vector3(.05,.007,.05), "#ffe4a2", _pose.parcel)
	else:
		_piece(Vector3(0,h-.038,.02), Vector3(.482,.038,.46), cloth, hat)
		_piece(Vector3(.163,h+.024,.093), Vector3(.081,.083,.073), "#ffbc6e", hat)
		_piece(Vector3(.158,h+.059,.046), Vector3(.06,.069,.056), "#ffd29c", hat)


func caption() -> String:
	return "EVENT_DELIVERY" if kind == "delivery" else "EVENT_NEIGHBOR"


func identify() -> void:
	if identified or elapsed < WAIT or elapsed >= LEAVE:
		return
	identified = true
	# Los gemelos reconocen la entrega por el ventanal durante la espera.
	# Ni el timbre ni una visita que se retira sola cuentan como acierto.
	if kind=="delivery" and GameState.phase==GameState.PHASE_SIEGE:
		GameState.album.unlock("delivery")
	# Reconocer una falsa alarma tranquiliza a los dos sin frenar la oleada.
	for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
		twin.relieve_fear(13.)


func _cue(key: String) -> void:
	EventBus.onomatopoeia_requested.emit(key, Vector3(-4.39, 1.42, -5.15), Color("#ffde9e"))


func _process(delta: float) -> void:
	if _voice.stream_paused != GameState.is_notebook_open:
		_voice.stream_paused = GameState.is_notebook_open
	if GameState.is_notebook_open:
		return
	elapsed += delta
	var t := elapsed
	if not _rang and t >= RING:
		_rang = true
		_voice.play()
		_cue("EVENT_BUZZ" if kind == "delivery" else "EVENT_KNOCK")
	if not _spoke and t >= WAIT:
		_spoke = true
		_face.say(tr(caption()), 2.38)
	if t >= END:
		_cue("EVENT_PIZZA" if kind == "delivery" else "EVENT_RELIEF")
		queue_free()
		return

	var prev_z := position.z
	var advance := minf(t/4.18, 1.)
	var retreat := smoothstep(5.68, 7.07, t)
	position.z = lerpf(-11.83, -6.495, advance) - 1.68*retreat - 4.95*smoothstep(LEAVE+.23, END, t)
	position.y = .022 if position.z > -10.6 else .006
	rotation.y = 1.18*smoothstep(6.2, 7.45, t) + (PI - 1.18)*smoothstep(LEAVE-.22, LEAVE+.68, t)
	var travel := position.z - prev_z
	var moving := absf(travel) > .0006
	if moving != _walk:
		_walk = moving
		_player.play("cast/Walk" if moving else "cast/Idle", .16)
	var step := absf(travel) * _player.current_animation_length / (1.19 if kind == "delivery" else 1.12)
	_player.advance((-step if t > 5.6 and t < WAIT else step) if moving else delta)
	_pose.time = elapsed
	_face.update(delta, 5, .43)


func _exit_tree() -> void:
	_voice.stop()
	_voice.stream = null
