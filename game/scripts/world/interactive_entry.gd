class_name InteractiveEntry
extends InteractableBase
## Entrada interactiva (Puerta Principal o Ventanal) que puede trabarse y ser forzada desde afuera.

@export var entry_id: String = "front_door"
@export var is_door: bool = true
@export var outside_offset: Vector3 = Vector3(0.0, 0.0, -1.05)
@export var inside_offset: Vector3 = Vector3(0.0, 0.0, 1.15)
@export var door_leaf_path: NodePath
@export var collision_shape_path: NodePath
@export var barricade_visual_path: NodePath
@export var entry_marker_path: NodePath
@export var glass_mesh_path: NodePath
@export var glass_right_path: NodePath

var is_barricaded: bool = false
var is_latched: bool = false
var is_open: bool = false
var barricade_remaining: float = 0.0
var latch_remaining: float = 0.0
var open_progress: float = 0.0

var _entry_open_seconds: float = 2.4
var _barricade_block_seconds: float = 7.5
var _barricade_moral_damage: float = 40.0
var _window_latch_seconds: float = 4.5
var _knock_timer: float = 0.0
var _shake_phase: float = 0.0
var _pulse_phase: float = 0.0

var _door_leaf: MeshInstance3D = null
var _collision_shape: CollisionShape3D = null
var _barricade_visual: Node3D = null
var _entry_marker: MeshInstance3D = null
var _glass_mesh: MeshInstance3D = null
var _glass_right: MeshInstance3D
var _user: BaseCharacter
var _closing := false
var _sliding := false
var _approach: Array[Vector3] = []
var _swing_start := .28
var _cranks: Array[Node3D] = []
var _grips: Array[Node3D] = []
var _passenger: ThiefNovato
var _marker_mat: ShaderMaterial = null


func _ready() -> void:
	super._ready()
	add_to_group("entries")

	if ConfigLoader.is_valid:
		var cfg: Dictionary = ConfigLoader.get_act1_wave_config()
		_entry_open_seconds = float(cfg.get("entry_open_seconds", 2.4))
		_barricade_block_seconds = float(cfg.get("barricade_block_seconds", 7.5))
		_barricade_moral_damage = float(cfg.get("barricade_moral_damage", 40.0))
		_window_latch_seconds = float(cfg.get("window_latch_seconds", 4.5))

	_door_leaf = get_node_or_null(door_leaf_path) as MeshInstance3D
	# Liberar el arco del auto, del chorro de la galería y del mueble
	# del balcón. En estos vanos la hoja se guarda hacia la derecha.
	_sliding = entry_id in ["access_4","access_5","access_6"]
	if _sliding:
		_door_leaf.get_node("Puerta").rotation.y = PI
	_collision_shape = get_node_or_null(collision_shape_path) as CollisionShape3D
	_barricade_visual = get_node_or_null(barricade_visual_path) as Node3D
	_entry_marker = get_node_or_null(entry_marker_path) as MeshInstance3D
	_glass_mesh = get_node_or_null(glass_mesh_path) as MeshInstance3D

	_glass_right = get_node_or_null(glass_right_path) as MeshInstance3D
	if _glass_mesh and _glass_right:
		_build_cranks()

	if _entry_marker != null:
		_marker_mat = ShaderMaterial.new()
		_marker_mat.shader = preload("res://shaders/chalk_mark.gdshader")
		_marker_mat.set_shader_parameter("kind",2)
		var plane := PlaneMesh.new()
		plane.size = Vector2(.99,.84)
		_entry_marker.mesh = plane
		_entry_marker.position.y = .046
		_entry_marker.material_override = _marker_mat

	reset_interactable()


func _process(delta: float) -> void:
	if _entry_marker == null:
		return
	var show_marker: bool = GameState.is_ready and GameState.phase == GameState.PHASE_PREP
	_entry_marker.visible = show_marker
	if show_marker and _marker_mat != null:
		_pulse_phase += delta * 4.0
		var alpha: float = 0.35 + 0.3 * (0.5 + 0.5 * sin(_pulse_phase))
		_marker_mat.set_shader_parameter("opacity",alpha+.2)


func get_outside_position() -> Vector3:
	return global_position + outside_offset


func get_inside_position() -> Vector3:
	return global_position + inside_offset


func _sill() -> float:
	return .95 if entry_id=="front_window" else .805


func _build_cranks() -> void:
	# Al abrir hacia la calle los tiradores altos se alejan hasta 1,6 m del alféizar.
	# Las dos manivelas de los herrajes inferiores quedan al alcance de los chicos.
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#d09751")
	brass.metallic = .46
	brass.roughness = .32
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#663623")
	for s: float in [-1.,1.]:
		var hub := Node3D.new()
		hub.position = Vector3(s*.139,_sill()+.035,.17)
		add_child(hub)
		_cranks.append(hub)
		for piece in 3:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 12
			cylinder.rings = 1
			cylinder.height = [.145,.087,.127][piece]
			cylinder.top_radius = [.046,.014,.021][piece]
			cylinder.bottom_radius = cylinder.top_radius
			cylinder.material = wood if piece==2 else brass
			var part := MeshInstance3D.new()
			part.mesh = cylinder
			hub.add_child(part)
			if piece!=1:
				part.rotation.x = PI*.5
			part.position = [Vector3(0,0,-.03),Vector3(0,.041,.045),Vector3(0,.081,.099)][piece]
			if piece==2:
				_grips.append(part)


func _turn_cranks(amount: float) -> void:
	for i in _cranks.size():
		_cranks[i].rotation.z = (-1. if i==0 else 1.) * lerpf(.85,-1.32,amount)


func _swing(leaf: MeshInstance3D, hinge: float, angle: float) -> void:
	var radius := leaf.mesh.get_aabb().size.x * 0.5 * hinge
	leaf.rotation.y = angle
	leaf.position.x = (0.0 if is_door else radius) + radius * (1.0 - cos(angle))
	leaf.position.z = radius * sin(angle)


func _pose(amount: float) -> void:
	if _sliding:
		_door_leaf.position.x = (1.25 if entry_id=="access_5" else 1.18)*amount
	elif _door_leaf != null:
		_swing(_door_leaf, -1.0, -PI * 0.5 * amount)
	if _glass_mesh != null and _glass_right != null:
		_swing(_glass_mesh, -1.0, 1.46 * amount)
		_swing(_glass_right, 1.0, -1.46 * amount)
		_turn_cranks(-.24 if is_latched else amount)


func start_passage(thief: ThiefNovato) -> bool:
	if not is_open or _closing or is_instance_valid(_passenger):
		return false
	_passenger = thief
	return true


func inbound_progress() -> float:
	if is_instance_valid(_passenger) and _passenger.state == ThiefNovato.State.BREACHING and _passenger._crossing:
		return _passenger._cross_progress
	return 0.


func end_passage(thief: ThiefNovato) -> void:
	if _passenger == thief:
		_passenger = null


func _threshold_clear(actor: BaseCharacter) -> bool:
	if is_instance_valid(_passenger):
		return false
	for body in get_tree().get_nodes_in_group("twins") + get_tree().get_nodes_in_group("enemies"):
		# El que cierra se aparta del barrido antes de tirar de la hoja.
		if body == actor and (not is_door or absf(to_local(actor.global_position).z) > 0.32):
			continue
		var pos := to_local((body as Node3D).global_position)
		if absf(pos.z) < 0.51 and absf(pos.x) < (0.94 if is_door else 1.94):
			return false
	return true


func get_busy_label() -> String:
	return "PROMPT_BUSY_CLOSE" if is_open else super.get_busy_label()


func _knob(side: float) -> Vector3:
	# Centro del pomo de Puerta de muebles_blender.py. Los accesos de la ampliación
	# escalan el adorno, pero conservan el origen y las bisagras en la hoja.
	var point := Vector3(.512,-.048,.151*side)
	if entry_id!="front_door":
		point *= Vector3(1.19,.927,1.)
	if _sliding:
		point.x *= -1.
	return _door_leaf.to_global(point)


func thief_stance_offset() -> Vector3:
	return global_basis.x*(-.22 if _sliding else .22)


func handle_position() -> Vector3:
	if is_door:
		return _knob(1.)
	return _grips[0].global_position.lerp(_grips[1].global_position,.5)


func focus_position() -> Vector3:
	if not _approach.is_empty():
		return _approach[0]
	if _sliding:
		return to_global(Vector3(clampf(_door_leaf.position.x-.48,-.08,.46),1.,.135))
	return handle_position()-_door_leaf.global_basis.x*.146 if is_door else handle_position()


func _stance() -> Vector3:
	if not is_door:
		return to_global(Vector3(0.,0.,.426))
	if _sliding:
		return to_global(Vector3(clampf(_door_leaf.position.x-.475,.035,.355),0.,.392))
	# Al soltar, retirar el cuerpo antes de volver a activar el colisionador.
	var offset := .218+.085*(1.-smoothstep(.0,.05,absf(_door_leaf.rotation.y)))
	var pos := handle_position()-_door_leaf.global_basis.x*.146+_door_leaf.global_basis.z*offset
	pos.y = global_position.y
	return pos


func _path_to_handle(actor: BaseCharacter) -> Array[Vector3]:
	var path: Array[Vector3] = []
	if not is_door or not is_open or _sliding:
		return path
	# Pasar por delante del canto y rodearlo antes de volver hacia la hoja.
	# Ir en línea recta cortaría la puerta cuando está abierta a 90 grados.
	var p := to_local(actor.global_position)
	var radius := _door_leaf.mesh.get_aabb().size.x*.5
	if p.x > -radius:
		if p.z < radius*2.+.33:
			path.append(to_global(Vector3(-radius+.33,0.,radius*2.+.39)))
		path.append(to_global(Vector3(-radius-.33,0.,radius*2.+.39)))
	return path


func use_stance(actor: BaseCharacter) -> Vector3:
	if not _approach.is_empty() and actor.global_position.distance_to(_approach[0])<.065:
		_approach.pop_front()
	return _approach[0] if not _approach.is_empty() else _stance()


func _approach_extra(actor: BaseCharacter) -> float:
	if not actor:
		return 0.
	var from := actor.global_position
	var length := 0.
	for point in _path_to_handle(actor):
		length += from.distance_to(point)
		from = point
	length += from.distance_to(_stance())
	return maxf(0.,length/maxf(.1,actor._walk_speed)-.275)


const Solid := preload("res://scripts/characters/grip_solid.gd")


func _contact(target: Vector3, weight: float, grip: String, axis: Vector3, normal: Vector3, solid: Solid = null) -> Dictionary:
	var obstacles := []
	if is_door:
		var size := _door_leaf.mesh.get_aabb().size
		size.z = .223
		var panel := Solid.box(_door_leaf.global_transform,size)
		if grip=="handle":
			var face := signf(_door_leaf.to_local(target).z)
			solid = Solid.ball(_knob(face),.043 if entry_id=="front_door" else .046)
			obstacles.append(panel)
		else:
			solid = panel
	elif not solid:
		var ledge := global_transform.translated_local(Vector3(0,_sill()-.04,.02))
		solid = Solid.box(ledge,Vector3(3.52 if entry_id=="front_window" else 1.64,.08,.34))
	return {"target":target,"weight":weight,"grip":grip,"axis":axis,"normal":normal,"solid":solid,"obstacles":obstacles}


func _crank(part: MeshInstance3D, grip: float, z: Vector3, normal: Vector3) -> Dictionary:
	var mesh := part.mesh as CylinderMesh
	var at := part.global_position
	var half := z*(mesh.height*.5-mesh.top_radius)
	var handle := Solid.capsule(at-half,at+half,mesh.top_radius)
	return _contact(at-z*.017,grip,"handle",z,normal,handle)


func hand_contacts(actor: Node3D, progress: float, mode: String) -> Dictionary:
	var x := global_basis.x.normalized()
	var z := global_basis.z.normalized()
	if mode=="player":
		if is_door and not _closing:
			return {} # La silla mantiene su propio agarre durante la barricada.
		var p := (progress-_swing_start)/(1.-_swing_start)
		var grip := smoothstep(-.28,.01,p)*(1.-smoothstep(.85,1.,p))
		if not _approach.is_empty() or grip<=0.:
			return {}
		grip *= 1.-smoothstep(.13,.47,actor.global_position.distance_to(_stance()))
		if is_door:
			var normal := -_door_leaf.global_basis.z.normalized()
			var brace := _door_leaf.to_global(Vector3(.217,-.195,.11))
			var hold := _knob(1.)-normal*.032-Vector3.UP*.012
			if _sliding:
				# Corre la hoja de izquierda a derecha al abrir. Al cerrarla con
				# la derecha, la otra mano recoge el pomo al pasar por el centro.
				var swap := smoothstep(.37,.61,p)
				var left := grip*smoothstep(.36,.48,p)*(1.-smoothstep(.6,.74,p))
				var push := _door_leaf.to_global(Vector3(.105,-.155,.11))
				return {"Right":_contact(hold.lerp(push,swap),grip*(1.-sin(PI*swap)),"handle" if swap<.5 else "push",Vector3.UP,normal),
					"Left":_contact(hold,left,"handle",Vector3.UP,normal)}
			var twist := .42*smoothstep(-.07,.12,p)*(1.-smoothstep(.67,.91,p))
			return {"Right":_contact(hold,grip,"handle",Vector3.UP.rotated(normal,twist),normal),
				"Left":_contact(brace,grip,"push",Vector3.UP,normal)}
		return {"Left":_crank(_grips[0],grip,z,x),"Right":_crank(_grips[1],grip,z,-x)}

	var thief := actor as ThiefNovato
	var outside := thief.state==ThiefNovato.State.BREACHING
	var front := -1. if outside else 1.
	var side := -x*front
	var sill := global_position+Vector3.UP*_sill()+z*front*.09
	if mode=="vault":
		return {"Left":_contact(sill+side*.23,1.-smoothstep(.17,.43,progress),"ledge",x,Vector3.DOWN),
			"Right":_contact(sill-side*.23,1.-smoothstep(.13,.35,progress),"ledge",x,Vector3.DOWN)}
	var press := smoothstep(0.,1.9,thief._work_phase)
	if is_barricaded or is_latched:
		var center := global_position+z*front*.11+Vector3.UP*1.12
		var recoil := pow(.5+.5*sin(thief._work_phase),2.)
		var closed := Solid.box(global_transform.translated_local(Vector3.UP*1.12),Vector3(1.5,.46,.18))
		var push := _contact(center-side*.18+(z*front*.19+Vector3.UP*.13)*recoil,press,"push",Vector3.UP,-z*front,closed)
		push.attract = 1.-smoothstep(.0,.2,recoil)
		return {"Left":_contact(center+side*.18,press,"push",Vector3.UP,-z*front,closed),"Right":push}
	if is_door:
		var normal := -_door_leaf.global_basis.z.normalized()*front
		var grip := press*(1.-smoothstep(.52,.71,progress))
		var brace := _door_leaf.to_global(Vector3(.02,.02,.11*front))
		var turn := .36*smoothstep(.03,.27,progress)*(1.-smoothstep(.42,.68,progress))
		var pull := _contact(_knob(front)-normal*.013,grip,"handle",Vector3.UP.rotated(normal,turn),normal)
		var hold := _contact(brace,grip,"push",Vector3.UP,normal)
		return {"Left":pull if outside!=_sliding else hold,"Right":hold if outside!=_sliding else pull}
	var rest := smoothstep(.43,.56,progress)
	var hands := {}
	for pane: MeshInstance3D in [_glass_mesh,_glass_right]:
		var direction := -1. if pane==_glass_mesh else 1.
		var arm := "Left" if (direction>0.)==outside else "Right"
		var edge := pane.mesh.get_aabb().size.x*.5-.123
		var width := pane.mesh.get_aabb().size.x
		var bottom := -pane.mesh.get_aabb().size.y*.5+.052
		var rail := Solid.box(pane.global_transform.translated_local(Vector3.UP*bottom),Vector3(width,.10,.182))
		var point := pane.to_global(Vector3(-direction*edge,bottom,.095*front))
		point = point.lerp(sill+x*.23*direction,rest)
		hands[arm] = _contact(point,press,"ledge",x,(-z*front).slerp(Vector3.DOWN,rest),rail if rest<.5 else null)
	return hands


func update_use(actor: BaseCharacter, progress: float) -> void:
	if _user == null:
		_user = actor
		_closing = is_open
		_approach = _path_to_handle(actor)
		if _closing or not is_door:
			var extra := _approach_extra(actor)
			_swing_start = .32+.68*extra/get_use_seconds(actor)
	if _closing:
		_pose(1.0 - smoothstep(_swing_start, .97, progress))
	elif not is_door:
		_turn_cranks(-.24*smoothstep(_swing_start,.87,progress))


func cancel_use(actor: BaseCharacter) -> void:
	if _user == actor:
		_user = null
		_approach.clear()
		if _closing or not is_door:
			_pose(1.0 if is_open else 0.0)
		_closing = false


func can_interact(actor: BaseCharacter) -> bool:
	if actor.is_captured or actor.is_hidden or (_user != null and _user != actor):
		return false
	if _user == actor and _closing != is_open:
		return false
	if is_open:
		return _threshold_clear(actor)
	if open_progress > _entry_open_seconds * 0.5:
		return false
	if is_door:
		return not is_open and not is_barricaded and actor.is_carrying_chair
	return not is_open and not is_latched


func get_prompt_text(_actor: BaseCharacter) -> String:
	if is_open:
		return tr("PROMPT_CLOSE_DOOR" if is_door else "PROMPT_CLOSE_WINDOW")
	if is_door:
		return tr("PROMPT_BARRICADE_DOOR")
	return tr("PROMPT_LATCH_WINDOW")


func get_use_seconds(actor: BaseCharacter) -> float:
	var timings: Dictionary = ConfigLoader.get_gameplay_timings_config() if ConfigLoader.is_valid else {}
	if is_open:
		return float(timings.get("entry_close_seconds", 1.1))+_approach_extra(actor)
	if is_door:
		return float(timings.get("door_barricade_seconds", 1.6))
	return float(timings.get("window_latch_seconds", 1.0))+_approach_extra(actor)


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false

	if is_open:
		reset_interactable()
		EventBus.interactable_used.emit("door_close" if is_door else "window_close", entry_id, global_position)
		return true

	_pose(0.0)
	if is_door:
		if not actor.consume_carried_chair():
			return false
		is_barricaded = true
		barricade_remaining = _barricade_block_seconds
		open_progress = 0.0
		if _barricade_visual != null:
			_barricade_visual.visible = true
		if EventBus != null:
			EventBus.onomatopoeia_requested.emit("ONOM_BOING", get_prompt_world_pos(), Color("#f59e0b"))
			EventBus.interactable_used.emit("door_barricade", entry_id, global_position)
		return true

	is_latched = true
	_turn_cranks(-.24)
	latch_remaining = _window_latch_seconds
	open_progress = 0.0
	if EventBus != null:
		EventBus.onomatopoeia_requested.emit("ONOM_BOING", get_prompt_world_pos(), Color("#38bdf8"))
		EventBus.interactable_used.emit("window_latch", entry_id, global_position)
	return true


func opening_fraction() -> float:
	return clampf(open_progress / maxf(0.01, _entry_open_seconds), 0.0, 1.0)


func advance_breach(thief: ThiefNovato, delta: float) -> bool:
	if is_open:
		return not _closing

	var b_mult: float = thief.breach_speed_mult if thief != null else 1.0
	var m_mult: float = thief.barricade_moral_mult if thief != null else 1.0
	_shake_phase += delta * 28.0 * clampf(b_mult, 1.0, 2.2)
	_knock_timer += delta * clampf(b_mult, 1.0, 2.0)

	if is_barricaded:
		barricade_remaining = maxf(0.0, barricade_remaining - delta * b_mult)
		_pose(absf(sin(_shake_phase)) * 0.018)
		if _knock_timer >= 1.35:
			_knock_timer = 0.0
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_KNOCK", get_prompt_world_pos(), Color("#fbbf24"))

		var dps: float = _barricade_moral_damage / maxf(0.1, _barricade_block_seconds)
		thief.apply_environmental_moral_damage(dps * delta * m_mult)

		if barricade_remaining <= 0.0:
			is_barricaded = false
			if _barricade_visual != null:
				_barricade_visual.visible = false
			_pose(0.0)
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_CRACK", get_prompt_world_pos(), Color("#ef4444"))
		return false

	if is_latched:
		latch_remaining = maxf(0.0, latch_remaining - delta * b_mult)
		_pose(absf(sin(_shake_phase)) * 0.015)
		if _knock_timer >= 1.35:
			_knock_timer = 0.0
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_KNOCK", get_prompt_world_pos(), Color("#93c5fd"))
		if latch_remaining <= 0.0:
			is_latched = false
			_pose(0.0)
			if EventBus != null:
				EventBus.onomatopoeia_requested.emit("ONOM_CRACK", get_prompt_world_pos(), Color("#ef4444"))
		return false

	var half := .5*_entry_open_seconds
	var latched := open_progress < half
	open_progress += delta * b_mult
	if latched and open_progress >= half:
		Sfx.play_at("shutter" if _sliding else ("open" if is_door else "window"),global_position,-10.)
	var swing := smoothstep(0.5 * _entry_open_seconds, _entry_open_seconds, open_progress)
	_pose(swing + (1.0 - swing) * absf(sin(_shake_phase * 0.6)) * 0.012)
	if open_progress >= _entry_open_seconds:
		is_open = true
		if _collision_shape != null:
			_collision_shape.disabled = true
		return true

	return false


func reset_interactable() -> void:
	is_barricaded = false
	is_latched = false
	is_open = false
	barricade_remaining = 0.0
	latch_remaining = 0.0
	open_progress = 0.0
	_knock_timer = 0.0

	_user = null
	_passenger = null
	_approach.clear()
	_closing = false
	_pose(0.0)
	if _barricade_visual != null:
		_barricade_visual.visible = false
	if _collision_shape != null:
		_collision_shape.disabled = false
