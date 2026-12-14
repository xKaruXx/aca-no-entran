extends Node
## Godot --headless --fixed-fps 60 --path game res://scenes/tests/hand_contacts_check.tscn
const Hand := preload("res://scripts/characters/articulated_hand.gd")
const MODELS := ["maximo","constantino","mama","papa","ladron_novato_1","ladron_novato_2",
	"ladron_fuerte_1","ladron_acrobata","ladron_cerebro","ladron_jefe","ladron_salame_1"]
var errors := 0
var checks := 0
var previous := {}
var turns := {}
var gaps := {}


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func _fingers() -> void:
	for id in MODELS:
		var model := (load("res://assets/models/characters/"+id+".glb") as PackedScene).instantiate()
		var sk := model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		for side in ["Left","Right"]:
			var hand := Hand.new(sk,side)
			var label: String = id+"/"+side
			check(hand.joints.size()==15 and not hand.joints.has(-1),label+" falanges completas")
			check(hand.length>.02 and hand.palm.is_conformal(),label+" plano de la palma")
			hand.pose(sk,"open",1.)
			var open: Array[Quaternion] = []
			for joint in hand.joints:
				open.append(sk.get_bone_pose_rotation(joint))
			hand.pose(sk,"rope",1.)
			var flex := true
			for i in hand.joints.size():
				var q := sk.get_bone_pose_rotation(hand.joints[i])
				flex = flex and q.is_normalized() and q.angle_to(open[i])>.18 and q.angle_to(open[i])<1.6
			check(flex,label+" cierre de todos los dedos")
			hand.pose(sk,"point",1.)
			var index := sk.get_bone_pose_rotation(hand.joints[4]).angle_to(open[4])
			var middle := sk.get_bone_pose_rotation(hand.joints[7]).angle_to(open[7])
			check(index<.12 and middle>.9,label+" índice independiente")
		model.free()


func _sample(actor: BaseCharacter) -> void:
	var sk := actor._skeleton
	var overlay := actor._retarget_animator.overlay
	for side in overlay.contacts:
		var contact: Dictionary = overlay.contacts[side]
		if not contact.has("target") or contact.weight<.35:
			continue
		var hand := overlay.hands[side]
		var wrist := sk.get_bone_global_pose(hand.wrist)
		var q := wrist.basis.orthonormalized().get_rotation_quaternion()
		var last: Quaternion = previous.get(side,q)
		turns[side] = maxf(turns.get(side,0.),q.angle_to(last))
		previous[side] = q
		if contact.weight<.96:
			continue
		var palm := wrist.origin.lerp(sk.get_bone_global_pose(hand.middle).origin,.81)
		if contact.grip=="pinch":
			var thumb := sk.get_bone_global_pose(hand.joints[2]).origin
			palm = thumb.lerp(sk.get_bone_global_pose(hand.joints[5]).origin,.5)
		var gap := sk.to_global(palm).distance_to(contact.target)
		gaps[side] = minf(gaps.get(side,INF),gap)


func _test_item(actor: BaseCharacter, other: BaseCharacter, item: InteractableBase) -> void:
	var label := actor.character_id+"/"+str(item.get_parent().name)
	var start := item.global_position+Vector3.BACK*.58
	if item is InteractiveRadio:
		start = item.dial.global_position+item.dial.global_basis.z.normalized()*.7
	actor.global_position = Vector3(start.x,0.,start.z)
	actor.visual_root.rotation.y = item.dial.global_rotation.y if item is InteractiveRadio else 0.
	for i in 10:
		actor._update_procedural_skeleton_anim(1./60.)
		await get_tree().process_frame
	var time := item.get_use_seconds(actor)
	var restore := Transform3D.IDENTITY
	var small := item is InteractiveTiimoItem or item is InteractiveBattery
	if small:
		restore = item.pieces._pieces.back().transform
	check(actor.begin_timed_action(time,actor._busy_clip_for(item),item.get_busy_label(),func(): pass),label+" inicio")
	actor._busy_item = item
	item.update_use(actor,0.)
	if small:
		check(not item.can_interact(other),label+" reserva cooperativa")
	previous.clear()
	turns.clear()
	gaps.clear()
	for i in range(int(time*60.)-1):
		actor._process_timed_action(1./60.)
		await get_tree().process_frame
		if small and i==int(time*39.):
			check(not item.pieces._held.transform.is_equal_approx(restore),label+" se levanta")
	var both := item is InteractiveChair or item is InteractiveBackpack or item is InteractiveBattery
	for side in (["Right","Left"] if both else ["Right"]):
		var gap: float = gaps.get(side,INF)
		var turn: float = turns.get(side,INF)
		check(gap<.075,"%s %s distancia %.3f m"%[label,side,gap])
		check(turn<.51,"%s %s giro %.1f grados"%[label,side,rad_to_deg(turn)])
	actor.cancel_timed_action()
	if small:
		check(item.pieces._pieces.back().transform.is_equal_approx(restore) and item.can_interact(other),label+" cancelar sin consumir")


func _ready() -> void:
	await get_tree().process_frame
	_fingers()
	GameState.progress_file = ""
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode("2p_local")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	EventBus.start_game_requested.emit()
	for i in 6:
		await get_tree().process_frame
	main.get_node("Tiimo").set_physics_process(false)
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	for actor in [m,c]:
		actor.set_physics_process(false)
		actor.battery_level = 10.
	for actor: BaseCharacter in [m,c]:
		var other := m if actor==c else c
		other.global_position = Vector3(1.,0.,4.)
		var overlay := actor._retarget_animator.overlay
		var sample := _sample.bind(actor)
		overlay.modification_processed.connect(sample)
		for path in ["SchoolBackpack/BackpackInteractable","ChairWest/ChairInteractable","RemoteBatteries/BatteryInteractable",
				"DadSlipper/TiimoItemInteractable","DogBiscuitPlate/TiimoItemInteractable","TvStand/RadioInteractable"]:
			var item: InteractableBase = main.find_child("Furniture",true,false).get_node(path)
			await _test_item(actor,other,item)
		overlay.modification_processed.disconnect(sample)
	await _sketch_and_rescue(m,c)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func _sketch_and_rescue(m: BaseCharacter, c: BaseCharacter) -> void:
	m.global_position = Vector3(0.,0.,3.)
	m.is_hyperfocused = true
	m._set_pencil_in_hand(true)
	var last := Vector3.ZERO
	var travel := .0
	for i in 30:
		m._update_procedural_skeleton_anim(1./60.)
		await get_tree().process_frame
		var point := m._notebook_prop.to_local(m._pencil_prop.to_global(Vector3(-.03174,.04077,.09131)))
		if i>10:
			travel += point.distance_to(last)
		last = point
		if i==29:
			check(absf(point.x)<.082 and absf(point.z)<.064 and absf(point.y-.018)<.007,"punta sobre la hoja")
			check(travel>.055,"trazo de lápiz")
	m._cancel_hyperfocus()
	check(not m._notebook_prop.visible and m._pencil_prop.get_parent()==m._pencil_ear_pivot,"guardar útiles")
	c.set_captured(Vector3(0.,0.,3.),30.)
	m.global_position = c.global_position+Vector3.BACK*.62
	m.visual_root.rotation.y = 0.
	gaps.clear()
	previous.clear()
	var sample := _sample.bind(m)
	m._retarget_animator.overlay.modification_processed.connect(sample)
	m._handle_interact_action()
	check(m._rescue_target==c,"comienza a desatar al hermano")
	for i in 80:
		m._process_timed_action(1./60.)
		c._update_procedural_skeleton_anim(1./60.)
		await get_tree().process_frame
	check(gaps.get("Left",INF)<.07 and gaps.get("Right",INF)<.07,"las dos manos siguen las cuerdas")
	check(not c._seat._loops[2].visible and c._seat._loops[0].visible,"se aflojan por pasos")
	m.cancel_timed_action()
	check(c.is_captured and c._seat._loops[2].visible,"cancelar conserva las tres vueltas")
	m._retarget_animator.overlay.modification_processed.disconnect(sample)
