extends "res://scripts/tests/hand_contacts_check.gd"
## Los contactos de las cápsulas pueden ser correctos aun si la piel queda afuera.
## Para cada mano en contacto, reconstruir sus vértices con el esqueleto final.
var surface = load(get_script().resource_path.get_base_dir().path_join("superficie_manos.gd"))
const LIMIT := .004
const EXPECTED := {"maximo": 417, "constantino": 297, "mama": 82, "papa": 266}
var meshes := {}
var last_sample := {}
var captured := {}
var maximum := {}


func _measure(id: String, sk: Skeleton3D, mesh: MeshInstance3D, overlay, adult: bool) -> void:
	var frame := Engine.get_process_frames()
	if last_sample.get(id,-1) == frame:
		return
	last_sample[id] = frame
	if not meshes.has(id):
		meshes[id] = surface.prepare(mesh,sk,overlay,check)
	for side in ["Left","Right"]:
		var contact: Dictionary = surface.contact_for(overlay,side,not adult)
		if contact.is_empty():
			continue
		var gap: float = surface.distance(meshes[id],sk,side,contact.solid)
		captured[id] = captured.get(id,0)+1
		maximum[id] = maxf(maximum.get(id,0.),absf(gap))
		check(is_finite(gap) and absf(gap) <= LIMIT,
			"%s %s %s cuadro %d, %.2f mm" % [id,side,contact.get("grip","manija"),frame,gap*1000.])


func _sample(actor: BaseCharacter) -> void:
	super._sample(actor)
	_measure(actor._face.id,actor._skeleton,actor._face.skin,actor._retarget_animator.overlay,false)


func _passenger(pose, mesh: MeshInstance3D) -> void:
	_measure(pose.actor,pose.get_skeleton(),mesh,pose,true)


func _sketch_and_rescue(m: BaseCharacter, c: BaseCharacter) -> void:
	await super._sketch_and_rescue(m,c)
	var stage = load("res://scripts/ui/prologue_story.gd").new()
	stage.panel = 1
	add_child(stage)
	for i in 2:
		var pose = stage.street.poses[i]
		pose.modification_processed.connect(_passenger.bind(pose,stage.street.faces[i].skin))
	for i in range(1,557):
		stage.present(i/60.)
		await get_tree().process_frame
	stage.queue_free()
	await get_tree().process_frame
	for id in EXPECTED:
		check(captured.get(id,0) >= EXPECTED[id], id+" cobertura")
		print("SUPERFICIE %s %d muestras, máximo %.3f mm" % [id,captured.get(id,0),maximum.get(id,INF)*1000.])
