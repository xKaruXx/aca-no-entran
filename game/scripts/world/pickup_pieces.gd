extends RefCounted
## La misma pieza pasa de la mesa o el plato a la mano. La reserva termina
## al confirmar o cancelar la acción, también al interrumpirla en cooperativo.
const ART := preload("res://scripts/world/home_furniture.gd")
var _pieces: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _actor: BaseCharacter
var _held: Node3D
var _origin: Transform3D
var _slipper := false
var _battery := false
var grip: Vector3
var axis: Vector3


func build(model: Node3D, count: int) -> void:
	_battery = model.name=="Control"
	_slipper = model.name=="Pantufla"
	if _slipper:
		_pieces.append(model)
	else:
		for i in count:
			var piece := ART.spawn(model,"PilaControl" if _battery else "Galletita")
			if _battery:
				piece.position = Vector3(.084+.042*i,.021,.018)
			else:
				# Apilar hacia el borde próximo del plato para que ambos gemelos
				# lleguen a la pieza superior sin pisar el comedero al agacharse.
				piece.position = Vector3(-.028,.097,.031) if i==0 else Vector3(.024,.13+.032*(i-1),.054)
				piece.rotation.y = deg_to_rad(18. if i==0 else -15.)
			_pieces.append(piece)
	for piece in _pieces:
		_rest.append(piece.transform)


func available(actor: BaseCharacter) -> bool:
	return not is_instance_valid(_actor) or actor==_actor


func update(actor: BaseCharacter, count: int, p: float) -> void:
	if _pieces.is_empty() or not available(actor):
		return
	var idx := clampi(count-1,0,_pieces.size()-1)
	_actor = actor
	_held = _pieces[idx]
	_origin = _rest[idx]
	var ground := _held.get_parent_node_3d().global_transform*_origin
	var facing := actor.visual_root.global_basis.orthonormalized()
	var lift := smoothstep(.48,.86,p)
	var pose := ground
	if _slipper:
		# Sacudir la pantufla y devolverla al piso para la próxima llamada.
		var shake := sin(PI*smoothstep(.4,.9,p))
		pose.origin += (Vector3.UP*.125+facing.z*.055)*shake
		pose.basis = Basis(facing.x,.23*shake)*Basis(Vector3.UP,.19*shake*sin(32.*p))*pose.basis
		grip = pose*Vector3(0,.135,.027)
		axis = facing.x
	else:
		var to := actor.visual_root.to_global(Vector3(.142,.55 if _battery else .39,-.143 if _battery else -.337))
		pose = ground.interpolate_with(Transform3D(facing,to),lift)
		pose.origin.y += .075*sin(PI*lift)
		axis = pose.basis.z if _battery else pose.basis.x
		grip = pose.origin
		pose.basis = pose.basis.scaled(Vector3.ONE*(1.-.99*smoothstep(.825,.98,p)))
	_held.global_transform = pose


func release(actor: BaseCharacter, left: int) -> void:
	if actor!=null and actor!=_actor:
		return
	if _held:
		_held.transform = _origin
	_held = null
	_actor = null
	for i in _pieces.size():
		_pieces[i].visible = _slipper or i<left
