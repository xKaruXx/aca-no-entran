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


func _ready() -> void:
	super._ready()
	if ConfigLoader.is_valid:
		_max_charges = int(ConfigLoader.get_abilities_config().get("constantino_fart_max_charges", 5))
	_build_visual()
	reset_interactable()


func can_interact(actor: BaseCharacter) -> bool:
	if _uses_left <= 0 or actor.is_captured or actor.is_hidden or actor.is_carrying_chair:
		return false
	var con: BaseCharacter = _find_constantino()
	var con_needs: bool = con != null and con.fart_charges < _max_charges
	var max_needs: bool = actor.character_id == InputRouter.CHAR_MAXIMO and actor._ability2_cd > 0.5
	return con_needs or max_needs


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
		_liquid.position.y = 0.012 + 0.11 * fill


func _mat(col: Color, rough: float = 0.7, emissive: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emissive
	return m


func _build_visual() -> void:
	if snack_kind == "pizza":
		var box: MeshInstance3D = MeshInstance3D.new()
		var box_mesh: BoxMesh = BoxMesh.new()
		box_mesh.size = Vector3(0.46, 0.03, 0.46)
		box.mesh = box_mesh
		box.material_override = _mat(Color("#c49a6c"), 0.95)
		box.position = Vector3(0.0, 0.015, 0.0)
		add_child(box)
		var lid: MeshInstance3D = MeshInstance3D.new()
		var lid_mesh: BoxMesh = BoxMesh.new()
		lid_mesh.size = Vector3(0.46, 0.46, 0.02)
		lid.mesh = lid_mesh
		lid.material_override = box.material_override
		lid.position = Vector3(0.0, 0.2, -0.24)
		lid.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
		add_child(lid)
		var crust: StandardMaterial3D = _mat(Color("#d99a4e"), 0.8)
		var cheese: StandardMaterial3D = _mat(Color("#f6c445"), 0.55, 0.15)
		var pepperoni: StandardMaterial3D = _mat(Color("#b91c1c"), 0.6)
		_portions.clear()
		for i: int in range(max_uses):
			var slice: Node3D = Node3D.new()
			slice.position = Vector3(0.0, 0.035, 0.0)
			slice.rotation.y = TAU * float(i) / float(max_uses)
			var wedge: MeshInstance3D = MeshInstance3D.new()
			wedge.mesh = _wedge_mesh(0.19, TAU / float(max_uses) * 0.96, 0.018)
			wedge.material_override = cheese
			slice.add_child(wedge)
			var rim: MeshInstance3D = MeshInstance3D.new()
			rim.mesh = _wedge_mesh(0.205, TAU / float(max_uses) * 0.96, 0.012, 0.175)
			rim.material_override = crust
			slice.add_child(rim)
			for k: int in range(2):
				var pep: MeshInstance3D = MeshInstance3D.new()
				var pep_mesh: CylinderMesh = CylinderMesh.new()
				pep_mesh.top_radius = 0.022
				pep_mesh.bottom_radius = 0.022
				pep_mesh.height = 0.006
				pep.mesh = pep_mesh
				pep.material_override = pepperoni
				var ang: float = TAU / float(max_uses) * (0.3 + 0.4 * float(k))
				var r: float = 0.07 + 0.05 * float(k)
				pep.position = Vector3(sin(ang) * r, 0.012, cos(ang) * r)
				slice.add_child(pep)
			add_child(slice)
			_portions.append(slice)
	else:
		var glass: MeshInstance3D = MeshInstance3D.new()
		var glass_mesh: CylinderMesh = CylinderMesh.new()
		glass_mesh.top_radius = 0.045
		glass_mesh.bottom_radius = 0.05
		glass_mesh.height = 0.26
		glass.mesh = glass_mesh
		var glass_mat: StandardMaterial3D = _mat(Color(0.75, 0.95, 0.8, 0.35), 0.1)
		glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.material_override = glass_mat
		glass.position = Vector3(0.0, 0.13, 0.0)
		add_child(glass)
		_liquid = MeshInstance3D.new()
		var liq_mesh: CylinderMesh = CylinderMesh.new()
		liq_mesh.top_radius = 0.04
		liq_mesh.bottom_radius = 0.045
		liq_mesh.height = 0.22
		_liquid.mesh = liq_mesh
		_liquid.material_override = _mat(Color("#3b1d0e"), 0.2)
		add_child(_liquid)
		var cap: MeshInstance3D = MeshInstance3D.new()
		var cap_mesh: CylinderMesh = CylinderMesh.new()
		cap_mesh.top_radius = 0.022
		cap_mesh.bottom_radius = 0.022
		cap_mesh.height = 0.03
		cap.mesh = cap_mesh
		cap.material_override = _mat(Color("#dc2626"), 0.5)
		cap.position = Vector3(0.0, 0.275, 0.0)
		add_child(cap)
		var label: MeshInstance3D = MeshInstance3D.new()
		var label_mesh: CylinderMesh = CylinderMesh.new()
		label_mesh.top_radius = 0.052
		label_mesh.bottom_radius = 0.052
		label_mesh.height = 0.07
		label.mesh = label_mesh
		label.material_override = _mat(Color("#ef4444"), 0.6)
		label.position = Vector3(0.0, 0.12, 0.0)
		add_child(label)


## Porción de pizza: sector de círculo extruido (o anillo si `inner` > 0, para el borde).
func _wedge_mesh(radius: float, angle: float, height: float, inner: float = 0.0) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 8
	for s: int in range(steps):
		var a0: float = angle * float(s) / float(steps)
		var a1: float = angle * float(s + 1) / float(steps)
		var o0: Vector3 = Vector3(sin(a0), 0.0, cos(a0))
		var o1: Vector3 = Vector3(sin(a1), 0.0, cos(a1))
		var top: Vector3 = Vector3(0.0, height, 0.0)
		var i0: Vector3 = o0 * inner
		var i1: Vector3 = o1 * inner
		var e0: Vector3 = o0 * radius
		var e1: Vector3 = o1 * radius
		st.set_normal(Vector3.UP)
		for v: Vector3 in [i0 + top, e1 + top, e0 + top, i0 + top, i1 + top, e1 + top]:
			st.add_vertex(v)
		var n: Vector3 = ((o0 + o1) * 0.5).normalized()
		st.set_normal(n)
		for v: Vector3 in [e0, e0 + top, e1 + top, e0, e1 + top, e1]:
			st.add_vertex(v)
	return st.commit()
