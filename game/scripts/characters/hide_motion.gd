extends RefCounted
## La misma curva sirve para retroceder sin saltar a la posición de partida.
var spot: InteractiveHideSpot
var curve := Curve3D.new()
var distance := 0.0
var elapsed := 0.0
var crawl := 0.0
var stride := 0.0
var entering := true
var moving := true
var table := false
var restore_light := false
var ready_to_move := false
var lane := 0.0
var careful := false
var glance := 0.


func setup(actor: BaseCharacter, place: InteractiveHideSpot) -> void:
	spot = place
	careful = actor.character_id == InputRouter.CHAR_MAXIMO
	restore_light = actor.is_flashlight_on
	table = spot.under_table()
	var start := actor.global_position - spot.global_position
	var side := -1.0 if start.x < 0 else 1.0
	lane = side
	for other in actor.get_tree().get_nodes_in_group("twins"):
		if other != actor and other.get_active_hide_spot() == spot:
			lane = -other.hide_motion.lane
	var path: Array[Vector3] = [start]
	if table:
		var end := -1.0 if start.z < 0 else 1.0
		if side != lane:
			# Si el hermano ya ocupa esta esquina, rodear la silla en vez de atravesarlo.
			var outside := end*1.79
			path.append(Vector3(side*.72,0,outside))
			path.append(Vector3(lane*.72,0,outside))
			side = lane
		elif absf(start.x) > 1.23:
			path.append(Vector3(1.57 * side, 0, end * 1.07))
		path.append(Vector3(side * 0.64, 0, end * 1.04))
		path.append(Vector3(side * 0.62, 0, end * 0.39))
		path.append(Vector3(lane * 0.44, 0, 0))
	else:
		if lane != side and start.z < -.57:
			path.append(Vector3(lane * 1.49,0,-.94))
			side = lane
		if start.z < 0.78:
			if start.z < -0.57:
				path.append(Vector3(1.73 * side, 0, -0.86))
			path.append(Vector3(1.76 * side, 0, 0.59))
			path.append(Vector3(1.52 * side, 0, 0.95))
		path.append(Vector3(lane * 0.48, 0, 0.94))
	for i in path.size():
		var handle := Vector3.ZERO
		if i > 0 and i < path.size() - 1:
			var length := minf(path[i].distance_to(path[i-1]), path[i].distance_to(path[i+1]))
			handle = (path[i+1] - path[i-1]).normalized() * minf(length * 0.38, 0.26)
		curve.add_point(spot.global_position + path[i], -handle, handle)
	curve.bake_interval = 0.035


func advance(actor: BaseCharacter, delta: float) -> bool:
	elapsed += delta
	var total := curve.get_baked_length()
	var left := total - distance
	var low := (1.0 - smoothstep(0.95, 1.65, left)) if table else 0.0
	var speed := lerpf(2.55, 1.03, low)
	# Máximo mira hacia el paso libre. Constantino se agacha de una.
	var factor := smoothstep(0.01, .30 if careful else .19, elapsed)
	var look := smoothstep(0.,.13,elapsed)*(1.-smoothstep(.15,.49,elapsed))
	glance = lane*look*(.38 if careful else -.17)*smoothstep(0.,.24,left if entering else distance)
	speed *= .97 if careful else 1.12
	var remaining := left if entering else distance
	speed *= factor * lerpf(0.32, 1.0, smoothstep(0, 0.38, remaining))
	var duck := low * (smoothstep(0.0, 0.29, elapsed) if entering else 1.0)
	crawl = move_toward(crawl, duck, delta * 5.0)
	var step := minf(remaining, speed * delta)
	distance += step if entering else -step
	stride += step * (9.48 if careful else 8.57)
	var next := curve.sample_baked(distance, true)
	var dir := next - actor.global_position
	dir.y = 0
	actor.velocity = dir / maxf(delta, 0.001)
	actor.global_position = next
	if dir.length_squared() > 0.000001:
		if table and not entering:
			dir = -dir
		var yaw := atan2(-dir.x, -dir.z)
		actor.visual_root.rotation.y = lerp_angle(actor.visual_root.rotation.y, yaw, 1.0 - exp(-14.0 * delta))
	if remaining > step or elapsed < 0.32:
		return false
	moving = false
	actor.velocity = Vector3.ZERO
	return true
