class_name InteractiveSnack
extends InteractableBase
## Comida de la mesa (pizza que dejaron los papás o gaseosa): recarga los pedos.
## Cada porción suma una carga al Pedo a Voluntad de Constantino; si come Máximo, además
## se le reinicia la recarga de su Pedo de Nervios. Arma su propio modelo (caja con porciones / botella).

@export_enum("pizza", "soda") var snack_kind: String = "pizza"
@export var max_uses: int = 4

var _uses_left: int = 4
var _portions: Array[Node3D] = []
var _liquid: MeshInstance3D = null
var _max_charges: int = 5
var _cup: Node3D
var _held: Node3D
var _rest := Transform3D.IDENTITY
var _owner_twin: BaseCharacter
var grip: Vector3
const CUP_CENTER := Vector3(.466,.137,-.391)
const CRUST := Vector3(.117,.017,.158)
const SLICE_TIP := Vector3(.004,.017,.003)
var _straw_tip: Vector3


func approach_position() -> Vector3:
	# Un puesto a cada lado del comedor. El borde de la mesa deja 40 cm
	# entre el hombro y la porción o el vaso.
	return to_global(Vector3(-.31,0.,.954) if snack_kind=="pizza" else Vector3(.52,0.,-.805))


func _ready() -> void:
	super._ready()
	if ConfigLoader.is_valid:
		_max_charges = int(ConfigLoader.get_abilities_config().get("constantino_fart_max_charges", 5))
	_build_visual()
	reset_interactable()


func can_interact(actor: BaseCharacter) -> bool:
	if is_instance_valid(_owner_twin) and actor != _owner_twin:
		return false
	if _uses_left <= 0 or actor.is_captured or actor.is_hidden or actor.is_carrying_chair:
		return false
	var con: BaseCharacter = _find_constantino()
	var con_needs: bool = con != null and con.fart_charges < _max_charges
	var max_needs: bool = actor.character_id == InputRouter.CHAR_MAXIMO and actor._ability2_cd > 0.5
	return con_needs or max_needs


# La silla ocupa el centro. El hueco opuesto queda libre para esconderse.
func approach_distance(actor: BaseCharacter) -> float:
	var delta := actor.global_position - global_position
	var side := 1. if snack_kind=="pizza" else -1.
	if side*delta.z<.51 or side*delta.z>1.39 or absf(delta.x)>.61:
		return INF
	if (actor.global_position.x-get_parent_node_3d().global_position.x)*side>-.44:
		return INF
	return .31


func get_prompt_text(_actor: BaseCharacter) -> String:
	var key: String = "PROMPT_EAT_PIZZA" if snack_kind == "pizza" else "PROMPT_DRINK_SODA"
	return tr(key) % _uses_left


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	_uses_left -= 1
	var con: BaseCharacter = _find_constantino()
	if con != null:
		con.fart_charges = mini(_max_charges, con.fart_charges + 1)
	if actor.character_id == InputRouter.CHAR_MAXIMO:
		actor._ability2_cd = 0.0
	_refresh_visual()
	if EventBus != null:
		var onom: String = "ONOM_NOM" if snack_kind == "pizza" else "ONOM_BURP"
		EventBus.onomatopoeia_requested.emit(onom, actor.global_position + Vector3(0.0, 1.6, 0.0), Color("#fb923c"))
		EventBus.interactable_used.emit("snack_" + snack_kind, name, global_position)
		if con != null:
			EventBus.ability_state_changed.emit(con.character_id)
		EventBus.ability_state_changed.emit(actor.character_id)
	return true


func reset_interactable() -> void:
	_put_back()
	_uses_left = max_uses
	_refresh_visual()


func _find_constantino() -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter and (node as BaseCharacter).character_id == InputRouter.CHAR_CONSTANTINO:
			return node as BaseCharacter
	return null


func _refresh_visual() -> void:
	for i: int in range(_portions.size()):
		_portions[i].visible = i < _uses_left
	if _liquid != null:
		_liquid.visible = _uses_left > 0
		var fill: float = float(_uses_left) / float(maxi(1, max_uses))
		_liquid.scale.y = maxf(0.05, fill)
		_liquid.position.y = 0.029 + 0.1035 * fill


func _build_visual() -> void:
	const ART := preload("res://scripts/world/home_furniture.gd")
	if snack_kind == "pizza":
		ART.spawn(self,"CajaPizza",Vector3.UP*.023)
		_portions.clear()
		# Servir las porciones sobre el plato de VajillaMesa, con la masa
		# hacia el comensal. La caja queda abierta en el centro de la mesa.
		for i in max_uses:
			var slice := ART.spawn(self,"Porcion",Vector3(-.221,.033+.032*i,.353))
			slice.rotation.y = -.785+(.095 if i%2 else -.095)
			_portions.append(slice)
	else:
		ART.spawn(self,"Gaseosa",Vector3.UP*.02)
		_liquid = MeshInstance3D.new()
		var drink := CylinderMesh.new()
		drink.top_radius = .059
		drink.bottom_radius = .052
		drink.height = .207
		var syrup := StandardMaterial3D.new()
		syrup.albedo_color = Color("#bc5728")
		syrup.roughness = .29
		drink.material = syrup
		_liquid.mesh = drink
		_liquid.position = CUP_CENTER
		_cup = Node3D.new()
		_cup.name = "Vaso"
		add_child(_cup)
		_cup.add_child(_liquid)
		var glass := MeshInstance3D.new()
		var vessel := CylinderMesh.new()
		vessel.top_radius = .069
		vessel.cap_top = false
		vessel.bottom_radius = .057
		vessel.height = .226
		var clear := StandardMaterial3D.new()
		clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		clear.albedo_color = Color(.58,.91,1.,.22)
		clear.cull_mode = BaseMaterial3D.CULL_DISABLED
		clear.roughness = .14
		vessel.material = clear
		glass.mesh = vessel
		glass.position = CUP_CENTER
		_cup.add_child(glass)
		_finish_glass(glass)


func _finish_glass(glass: MeshInstance3D) -> void:
	var rim := TorusMesh.new()
	rim.inner_radius = .062
	rim.outer_radius = .071
	rim.rings = 24
	rim.ring_segments = 6
	var sheen := StandardMaterial3D.new()
	sheen.albedo_color = Color("#b2d9d5")
	sheen.roughness = .19
	rim.material = sheen
	for side in [-1,1]:
		var edge := MeshInstance3D.new()
		edge.mesh = rim
		edge.position.y = .111*side
		edge.scale = Vector3.ONE if side>0 else Vector3(.85,1.6,.85)
		glass.add_child(edge)
	var straw := Node3D.new()
	glass.add_child(straw)
	straw.rotation.z = -.28
	for i in 7:
		var strip := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.height = .042
		tube.top_radius = .008
		tube.bottom_radius = .008
		tube.radial_segments = 8
		var color := StandardMaterial3D.new()
		color.albedo_color = Color("#f44236") if i%2==0 else Color("#fff5d4")
		tube.material = color
		strip.mesh = tube
		strip.position.y = -.056+.042*i
		straw.add_child(strip)
		if i == 6:
			_straw_tip = CUP_CENTER + straw.transform * (strip.position + Vector3.UP * tube.height * .5)


func _put_back() -> void:
	if is_instance_valid(_held):
		_held.transform = _rest
	_held = null
	_owner_twin = null


func cancel_use(actor: BaseCharacter) -> void:
	if actor == _owner_twin:
		_put_back()
		_refresh_visual()


func update_use(actor: BaseCharacter, progress: float) -> void:
	if not can_interact(actor):
		return
	var pizza := snack_kind=="pizza"
	if _held == null:
		_owner_twin = actor
		_held = _portions[_uses_left-1] if pizza else _cup
		_rest = _held.transform
	var origin := global_transform*_rest
	var lift := smoothstep(.266,.534,progress)
	var sip := smoothstep(.49,.645,progress)
	var back := 0. if pizza else smoothstep(.69,.959,progress)
	var amount := lift*(1.-back)
	var facing := actor.visual_root.global_basis.orthonormalized()
	var mouth := actor.mouth_position()
	var size := 1. - .94 * smoothstep(.667, .872, progress) if pizza else 1.
	var take := Transform3D.IDENTITY
	if pizza:
		# Anclar la punta a la boca aunque la porción se achique al morder.
		take.basis = facing * Basis(Vector3.UP, PI * .62) * Basis(Vector3.RIGHT, -.09)
		take.origin = mouth + facing * Vector3(.022 * (1. - sip), -.007, -.026 + .037 * sip) - take.basis * SLICE_TIP * size
	else:
		# Orientar la pajita hacia el personaje para dejar el vaso por delante del pecho.
		take.basis = facing * Basis(Vector3.RIGHT, .22 * sip) * Basis(Vector3.UP, -1.)
		take.origin = mouth + facing * Vector3(0., -.004, -.059 + .066 * sip) - take.basis * _straw_tip
	# El pivote del vaso está fuera de la malla. Interpolar directamente el
	# origen lo haría describir un arco que atraviesa toda la mesa.
	var pivot := CRUST if pizza else CUP_CENTER
	var pose := origin.interpolate_with(take,amount)
	pose.origin = (origin*pivot).lerp(take*pivot,amount)-pose.basis*pivot
	pose.origin.y += (.049 if pizza else .12)*sin(PI*amount)
	pose.origin += facing.z*.054*sin(PI*amount)
	_held.global_transform = pose
	if pizza:
		_held.scale = Vector3.ONE * size
		_held.visible = progress<.866
	grip = _held.to_global(CRUST if pizza else CUP_CENTER+Vector3(.062,.003,.002))


func get_use_seconds(actor: BaseCharacter) -> float:
	return 1.18 if actor.character_id==InputRouter.CHAR_CONSTANTINO else 1.41
