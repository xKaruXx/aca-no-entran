extends Node
## Los adornos conservan su apoyo. Sólo el golpe de un personaje en movimiento
## los hace oscilar y un paso sigiloso no avisa a los ladrones.
const SOFT := ["Sofa","Butaca","CamaMaximo","CamaConstantino","CamaDoble"]
const HOME := preload("res://scripts/world/home_furniture.gd")
const PITCH := {"Pava":.76,"Llaves":1.31,"Especiero":1.08,"VajillaMesa":.95}
var audio := preload("res://scripts/enemies/house_cues.gd").new()
var props: Array[Piece] = []


class Piece:
	var node: MeshInstance3D
	var id: String
	var soft: bool
	var foliage: bool
	var bounds: AABB
	var rest: Transform3D
	var pressure := Vector2.ZERO
	var contact := Vector2.ZERO
	var offset := 0.
	var rate := 0.
	var occupied := false
	var live := false


func _ready() -> void:
	add_child(audio)


func collect(art: Node3D, house: Node3D) -> void:
	if not is_inside_tree():
		return
	for prop: MeshInstance3D in get_tree().get_nodes_in_group("reactive_props"):
		if not (art.is_ancestor_of(prop) or house.is_ancestor_of(prop)):
			continue
		var piece := Piece.new()
		piece.id = prop.get_meta("home_piece")
		piece.soft = piece.id in SOFT
		piece.foliage = piece.id in HOME.INDOOR_PLANTS
		piece.node = prop
		piece.bounds = prop.get_aabb()
		piece.rest = prop.transform
		props.append(piece)


func _exit_tree() -> void:
	# Los objetos del living sobreviven al cambio de acto.
	for p in props:
		if is_instance_valid(p.node) and p.live:
			_reset(p)


func _reset(p: Piece) -> void:
	p.live = false
	p.offset = 0.
	p.rate = 0.
	if p.foliage:
		p.node.set_instance_shader_parameter("brush",Vector2.ZERO)
	elif p.soft:
		p.node.set_instance_shader_parameter("cushion",Vector4.ZERO)
	else:
		p.node.transform = p.rest


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open or GameState.in_prologue or GameState.phase==GameState.PHASE_MENU:
		return
	var walkers := get_tree().get_nodes_in_group("twins")
	walkers.append_array(get_tree().get_nodes_in_group("enemies"))
	for piece in props:
		if not is_instance_valid(piece.node):
			continue
		var force := contact_force(piece,walkers)
		if force>0.:
			piece.live = true
		if piece.live:
			_respond(piece,force,delta)


func contact_force(p: Piece, walkers: Array) -> float:
	var best := 0.
	var occupied := false
	var hitter: CharacterBody3D
	var origin := p.node.global_position
	for actor: CharacterBody3D in walkers:
		var pos := actor.global_position
		if origin.distance_squared_to(pos)>14. or pos.y>1.35:
			continue
		if p.foliage and origin.y+maxf(p.bounds.position.y,0.)>pos.y+1.26:
			continue
		var local := p.node.to_local(pos)
		var surface := local.clamp(p.bounds.position,p.bounds.end)
		var dist := Vector2(surface.x-local.x,surface.z-local.z).length()
		var proximity := 1.-smoothstep(.24,.55 if p.soft else .48,dist)
		if proximity<=0.:
			continue
		var speed := Vector2(actor.velocity.x,actor.velocity.z).length()
		var force := proximity*(.59+.41*smoothstep(0.,3.8,speed)) if p.soft else proximity*smoothstep(1.,3.7,speed)
		occupied = occupied or p.occupied or force>.24
		if force>best:
			hitter = actor
			best = force
			p.contact = Vector2(surface.x,surface.z)
	if not p.soft and not p.occupied and best>.24:
		if p.foliage:
			var direction := p.node.global_basis.inverse()*hitter.velocity
			p.pressure = Vector2(direction.x,direction.z).normalized()
			p.rate = 2.3*best
		else:
			p.rate = 2.8*best*(1. if hitter.velocity.x+hitter.velocity.z>0. else -1.)
		if PITCH.has(p.id) and hitter is BaseCharacter and not hitter.is_sneaking:
			audio.rattle(p.node,PITCH[p.id])
			get_tree().call_group("enemies","hear_ambient",origin,3.85)
	p.occupied = occupied
	return best if p.soft else absf(p.rate)


func _respond(p: Piece, force: float, delta: float) -> void:
	var dt := minf(delta,.033)
	var goal := force if p.soft else 0.
	var spring := 158. if p.soft else (116. if p.foliage else 560.)
	var drag := 19. if p.soft else (6. if p.foliage else 9.)
	p.rate += ((goal-p.offset)*spring-p.rate*drag)*dt
	p.offset += p.rate*dt
	if goal==0. and absf(p.offset)<.0005 and absf(p.rate)<.009:
		_reset(p)
	elif p.foliage:
		# Dejar el soporte quieto. Sólo se desplazan las puntas de las hojas.
		p.node.set_instance_shader_parameter("brush",p.pressure*p.offset)
	elif p.soft:
		if p.offset<.02:
			p.pressure = p.contact
		p.pressure = p.pressure.lerp(p.contact,1.-exp(-16.*dt))
		p.node.set_instance_shader_parameter("cushion",Vector4(p.pressure.x,p.pressure.y,.58,maxf(0.,p.offset)*.064))
	else:
		var basis := Basis(Vector3.BACK,p.offset*.53)*Basis(Vector3.RIGHT,p.offset*.29)
		var pivot := p.bounds.get_center()
		pivot.y = p.bounds.position.y
		p.node.transform = p.rest*Transform3D(basis,pivot-basis*pivot+Vector3.UP*absf(p.offset)*.059)
