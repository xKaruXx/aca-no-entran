extends InteractableBase
## El pedido es dueño del resultado. Esta acción sólo acerca los cuerpos, anima
## una única muestra y comunica si los dos terminaron de pasársela.
signal finished(completed: bool)
const Case := preload("res://scripts/world/sample_case.gd")
const Solid := preload("res://scripts/characters/grip_solid.gd")
const DURATION := 1.78
const HALF_SPAN := .374
var giver: BaseCharacter
var receiver: BaseCharacter
var parcel := Case.new()
var correct := false
var _front := Vector3.FORWARD
var _rest := Vector3.ZERO
var _rim: OmniLight3D


func _ready() -> void:
	# La cruceta se resuelve en TwinRequest. No competir con los muebles.
	add_to_group("twin_handoffs")
	add_child(parcel)
	_rim = BaseCharacter.duo_light(Vector3(.55,1.57,1.06))
	add_child(_rim)
	hide()


func start(tino: BaseCharacter,maxi: BaseCharacter,id: String,match_found: bool) -> bool:
	if giver or tino.is_busy or maxi.is_busy:
		return false
	giver = tino
	receiver = maxi
	correct = match_found
	_rest = (tino.global_position+maxi.global_position)*.5
	global_position = _rest
	_front = ((maxi.global_position-tino.global_position)*Vector3(1,0,1)).normalized()
	if _front.is_zero_approx():
		_front = -tino.visual_root.global_basis.z.normalized()
	parcel.select_sample(id)
	parcel.hide()
	show()
	for twin: BaseCharacter in [giver,receiver]:
		twin.begin_timed_action(DURATION,"Idle","TWINS_PASS",Callable())
		twin._busy_item = self
	return true


func can_interact(actor: BaseCharacter) -> bool:
	return actor==giver or actor==receiver


func face(actor: BaseCharacter) -> Vector3:
	return _front if actor==giver else -_front


func motion(actor: BaseCharacter,p: float) -> Vector3:
	var aim := _rest-face(actor)*HALF_SPAN
	# Frenar antes de extender los brazos. Nunca atravesar la pared para reunirlos.
	return ((aim-actor.global_position)*Vector3(1,0,1)*13.).limit_length(2.06)*(1.-smoothstep(.29,.38,p))


func update_use(actor: BaseCharacter,p: float) -> void:
	if actor==receiver:
		receiver._busy_timer = giver._busy_timer
		return
	if p>.33 and (giver.global_position.distance_to(_rest-_front*HALF_SPAN)>.081 or receiver.global_position.distance_to(_rest+_front*HALF_SPAN)>.081):
		_end(false)
		return
	var side := _front.cross(Vector3.UP)
	var take := smoothstep(.195,.467,p)
	var draw := smoothstep(.57,.766,p)
	var store := smoothstep(.79,.956,p)
	var amount := smoothstep(.159,.293,p)*(1.-smoothstep(.853,.948,p))
	var offer := (_rest+Vector3.UP*.682)+_front*(.018*(take-.5))
	var pocket := giver.global_position+side*.171+_front*.126+Vector3.UP*.47
	var inspect := receiver.global_position-_front*.279+Vector3.UP*.674
	var away := receiver.global_position-side*.151-_front*.136+Vector3.UP*.47
	var pos := pocket.lerp(offer,take).lerp(inspect,draw).lerp(away,store)
	pos.y += .05*sin(PI*take)+.035*sin(PI*draw)
	var tilt := -.14*sin(PI*take)+.32*draw*(1.-store)
	var basis := Basis.looking_at(_front,Vector3.UP)*Basis(Vector3.RIGHT,tilt)
	parcel.global_transform = Transform3D(basis.scaled(Vector3.ONE*maxf(.005,amount)),pos)
	parcel.visible = amount>.01
	var light := smoothstep(0.,.2,p)*(1.-smoothstep(.815,1.,p))
	_rim.visible = not GameState.power_on and light>.001
	_rim.light_energy = light*1.18
	if p>=1.:
		_end(true)


func pose(actor: BaseCharacter,p: float,cfg: Dictionary) -> void:
	var giving := actor==giver
	var pass_weight := smoothstep(.22,.435,p)*(1.-smoothstep(.58,.76,p))
	cfg.spine_lean_add = -.105*pass_weight
	var check := smoothstep(.58,.72,p)*(1.-smoothstep(.76,.96,p))
	cfg.head_pitch_add += .125*pass_weight+(.03 if giving else .16)*check
	if not giving:
		if correct:
			cfg.head_pitch_add += .117*sin(PI*smoothstep(.744,.881,p))
		else:
			cfg.head_yaw_add = .31*sin(TAU*smoothstep(.688,.966,p))
	if not parcel.visible:
		return
	# Derechas en extremos opuestos. La izquierda de Tino se retira antes
	# de que llegue Máximo. La de Maxi se suma recién cuando Tino suelta.
	var solid := Solid.box(parcel.global_transform,Case.SIZE)
	var right := smoothstep(.104,.269,p)*(1.-smoothstep(.571,.705,p)) if giving else smoothstep(.296,.491,p)*(1.-smoothstep(.879,.986,p))
	var left := smoothstep(.19,.324,p)*(1.-smoothstep(.337,.438,p)) if giving else smoothstep(.66,.765,p)*(1.-smoothstep(.798,.917,p))
	var contacts := {}
	for hand in ["Left","Right"]:
		var weight := right if hand=="Right" else left
		if weight<.001:
			continue
		var s := 1. if giving==(hand=="Right") else -1.
		var normal := solid.pose.basis.x*s
		var hit := solid.pose.origin+normal*solid.half.x
		hit -= solid.pose.basis.y*.012
		hit -= face(actor)*(.042+.081*(1.-weight))
		var grip := {"target":hit,"weight":weight,"normal":normal,"axis":solid.pose.basis.y,"grip":"carry"}
		if weight>.86:
			grip.solid = solid
			grip.attract = smoothstep(.86,.993,weight)
		contacts[hand] = grip
	cfg.contacts = contacts


func cancel_use(actor: BaseCharacter) -> void:
	if actor==giver or actor==receiver:
		_end(false)


func _end(ok: bool) -> void:
	if not giver:
		return
	var pair := [giver,receiver]
	giver = null
	receiver = null
	_rim.hide()
	parcel.hide()
	hide()
	for actor in pair:
		if is_instance_valid(actor) and actor._busy_item==self:
			actor.cancel_timed_action()
	finished.emit(ok)
