extends "res://scripts/tests/thief_motion_check.gd"
## La prueba base cubre la interacción y las cápsulas. Este ensayo independiente
## mide también la piel ya animada, sin habilitar lecturas de malla en el juego.
const LIMIT := .004
# Cobertura mínima por modelo. El piloto también usa harina, red y fiambre
# en actores concretos. Cada contacto activo se verifica en ambos espacios.
const REQUIRED := {
	"linterna":100, "picaporte":10, "hoja":10, "ventana":100, "alarma":90,
	"joyero":80, "lazada":45, "bolsa":4, "silla":40, "traslado":140,
}
var surface = load(get_script().resource_path.get_base_dir().path_join("superficie_manos.gd"))
var measured := {}
var actor: ThiefNovato
var mesh_data := {}
var previous_frame := -1
var clearance := INF


# Verificar también la visera y el pelo. El pivote del cráneo puede quedar
# fuera de la tapa mientras media cara atraviesa el espejo.
func _head_vertices(sk: Skeleton3D) -> PackedInt32Array:
	var ids := PackedInt32Array()
	var head := sk.find_bone("Head")
	for i in mesh_data.points.size():
		for k in mesh_data.stride:
			var idx: int = i*mesh_data.stride+k
			if mesh_data.weights[idx]>=.5 and mesh_data.links[mesh_data.slots[idx]]==head:
				ids.append(i)
				break
	return ids


func _action(contact: Dictionary) -> String:
	match contact.grip:
		"torch": return "linterna"
		"pinch": return "pinza"
		"handle": return "picaporte"
		"push": return "hoja"
		"ledge": return "ventana"
		"box": return "joyero" if actor._packing() else "traslado"
		"support":
			if contact.has("ear_center"):
				return "alarma"
			return "bolsa" if actor._has_loot else "harina"
		"rope":
			if actor._has_loot:
				return "lazada"
			return "red" if actor._toy_reaction=="red" else "silla"
	return contact.grip


func record_pose(sk: Skeleton3D) -> void:
	super.record_pose(sk)
	if not is_instance_valid(actor) or actor._skeleton != sk:
		var node: Node = sk
		while node and not node is ThiefNovato:
			node = node.get_parent()
		actor = node as ThiefNovato
		if not actor:
			check(false,"El esqueleto no pertenece al ladrón de la prueba")
			return
		mesh_data = surface.prepare(actor._face.skin,sk,actor._retarget_animator.overlay,check)
		mesh_data.fingers.Head = _head_vertices(sk)
		check(not mesh_data.fingers.Head.is_empty(),"vértices de la cabeza "+actor._face.id)
		for hand in actor._retarget_animator.overlay.hands.values():
			check(hand.physics.glove!=null,"perfil del guante "+actor._face.id+" "+hand.side)
		clearance = INF
		previous_frame = -1
	if previous_frame==Engine.get_process_frames():
		return
	previous_frame = Engine.get_process_frames()
	var overlay := actor._retarget_animator.overlay
	var stats: Dictionary = measured.get_or_add(actor._face.id,{})
	for side in ["Left","Right"]:
		var contact: Dictionary = surface.contact_for(overlay,side,true)
		if contact.is_empty():
			continue
		if side=="Left" and actor._packing() and contact.has("obstacles"):
			clearance = minf(clearance,surface.distance(mesh_data,sk,"Head",contact.solid))
			for obstacle in contact.obstacles:
				clearance = minf(clearance,surface.distance(mesh_data,sk,"Head",obstacle))
		var gap: float = absf(surface.distance(mesh_data,sk,side,contact.solid))
		var physics = overlay.hands[side].physics
		var row: Dictionary = stats.get_or_add(_action(contact),{
			"samples":0,"close":0,"maximum":0.,"gap":0.,"depth":0.,
		})
		row.gap = maxf(row.gap,physics.gap)
		row.depth = maxf(row.depth,physics.depth)
		row.samples += 1
		row.close += int(gap<=LIMIT)
		row.maximum = maxf(row.maximum,gap) if is_finite(gap) else INF


func pack_test(t: ThiefNovato, house: Node3D) -> void:
	await super.pack_test(t,house)
	var id: String = t._face.id
	check(is_finite(clearance) and clearance>0.,id+" cabeza fuera del joyero")
	print("SEPARACION %s cabeza y joyero %.2f mm" % [id,clearance*1000.])
	var stats: Dictionary = measured.get(id,{})
	var coverage := REQUIRED.duplicate()
	if full_loot:
		coverage.joyero = 606
	if id=="ladron_novato_1":
		coverage.harina = 20
		coverage.red = 32
	if id=="ladron_salame_1":
		coverage.pinza = 10
	for key in coverage:
		check(stats.get(key,{}).get("samples",0)>=coverage[key],id+" "+key+" cobertura")
	for key in stats:
		var row: Dictionary = stats[key]
		var label: String = id+" "+key
		check(row.close==row.samples,label+" piel fuera del margen")
		check(row.gap<=.003,label+" falanges sin contacto")
		check(row.depth<.005,label+" falanges atravesando un sólido")
		print("SUPERFICIE %s %d/%d dentro de 4 mm, máximo %.3f mm" % [
			label,row.close,row.samples,row.maximum*1000.])
		print("FISICA %s separación %.3f mm, penetración %.3f mm" % [
			label,row.gap*1000.,row.depth*1000.])
