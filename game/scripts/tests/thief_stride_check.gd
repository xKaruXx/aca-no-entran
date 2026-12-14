extends Node3D
## Pista plana sin obstáculos. Muestrea los huesos DESPUÉS de pose y cinemática
## en cada fotograma a 60 Hz. Verifica el ciclo completo y sus cambios de ritmo.

var errors := 0
var checks := 0
var actors: Array[ThiefNovato] = []
var samples: Array[Array] = []
var cadence: Array[float] = []


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",label)
		errors += 1


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	GameState.set_phase(GameState.PHASE_SIEGE)
	var track := StaticBody3D.new()
	var surface := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.,.4,80.)
	surface.shape = box
	surface.position.y = -.2
	track.add_child(surface)
	add_child(track)
	var ids := ["novato","novato","fiambre","fuerte","acrobata","cerebro","jefe"]
	for i in ids.size():
		var actor: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
		actor.enemy_id = "chorro_"+ids[i]
		actor.model_variant_index = i%2
		actor.position = Vector3((i-3)*2.,0.,0.)
		actor.get_node("VisualRoot").rotation.y = PI
		add_child(actor)
		actor.setup_route(Vector3.ZERO,[actor.position+Vector3.BACK*36.],Vector3.ZERO,28.)
		actor.state = ThiefNovato.State.PATROL
		actors.append(actor)
		samples.append([])
		cadence.append(0.)
		actor._skeleton.skeleton_updated.connect(record.bind(i))
	var walk_speeds: Array[float] = []
	for pace in ["reposo","patrulla","persecución","carrera","sin pilas"]:
		for i in actors.size():
			var actor := actors[i]
			if pace=="reposo":
				walk_speeds.append(actor._walk_speed)
				actor._walk_speed = 0.
			elif pace=="patrulla":
				actor._walk_speed = walk_speeds[i]
			elif pace=="persecución":
				actor._walk_speed = actor._chase_speed
			elif pace=="carrera":
				actor._walk_speed = actor._flee_speed
			elif pace=="sin pilas":
				actor.flashlight_remaining = 0.
				actor._walk_speed = walk_speeds[i]
			samples[i].clear()
		for frame in (39 if pace=="reposo" else 119):
			await get_tree().physics_frame
		for i in actors.size():
			verify(i,pace)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(errors)


func record(i: int) -> void:
	var actor := actors[i]
	var sk := actor._skeleton
	var elbow := sk.get_bone_global_pose(sk.find_bone("RightLowerArm")).origin
	var hand := sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
	var finger := sk.get_bone_global_pose(sk.find_bone("RightMiddleProximal")).origin
	var head := sk.get_bone_global_pose(sk.find_bone("Head")).basis.orthonormalized().z
	var shoulder := sk.get_bone_global_pose(sk.find_bone("LeftUpperArm")).origin
	var free_elbow := sk.get_bone_global_pose(sk.find_bone("LeftLowerArm")).origin
	var palm := sk.get_bone_global_pose(sk.find_bone("LeftHand")).origin
	var knuckle := sk.get_bone_global_pose(sk.find_bone("LeftMiddleProximal")).origin
	var tip := sk.get_bone_global_pose(sk.find_bone("LeftMiddleDistal")).origin
	var thumb := sk.get_bone_global_pose(sk.find_bone("LeftThumbDistal")).origin
	var ph := actor._retarget_animator.overlay.hands.Right.physics
	samples[i].append({
		"light":maxf(absf(ph.gap),ph.depth) if actor._hand_flashlight.visible else INF,
		"fingers":ph.touching,
		"wrist":(hand-elbow).angle_to(finger-hand),
		"free_wrist":(palm-free_elbow).angle_to(knuckle-palm),
		"curl":(knuckle-palm).angle_to(tip-knuckle),
		"drop":(palm-shoulder).angle_to(Vector3.DOWN),
		"thumb":(thumb-palm).z,
		"arm_z":palm.z-shoulder.z,
		"look":asin(clampf(-head.y,-1.,1.)),
		"left":sk.to_global(sk.get_bone_global_pose(sk.find_bone("LeftFoot")).origin),
		"right":sk.to_global(sk.get_bone_global_pose(sk.find_bone("RightFoot")).origin)
	})


func verify(i: int, pace: String) -> void:
	var actor := actors[i]
	var report := "%s %s %d" % [pace, actor.enemy_id, i]
	if samples[i].size() <= 25:
		check(false,"faltan muestras de pose "+report)
		return
	var planted := 0
	var passes := 0
	var first := -1
	var previous := -1
	var wrist := 0.
	var free_wrist := 0.
	var curl := 0.
	var drop := 0.
	var thumb := INF
	var min_z := INF
	var max_z := -INF
	var look := 0.
	var flight := 0.
	var separation := 0.
	var fingers := 5
	var sk := actor._skeleton
	var ankle := sk.get_bone_global_rest(sk.find_bone("LeftFoot")).origin.y*sk.global_basis.y.length()
	for n in range(25,samples[i].size()):
		var pose: Dictionary = samples[i][n]
		var last: Dictionary = samples[i][n-1]
		wrist = maxf(wrist,pose.wrist)
		separation = maxf(separation,pose.light)
		fingers = mini(fingers,pose.fingers)
		free_wrist = maxf(free_wrist,pose.free_wrist)
		curl = maxf(curl,pose.curl)
		drop = maxf(drop,pose.drop)
		thumb = minf(thumb,pose.thumb)
		min_z = minf(min_z,pose.arm_z)
		max_z = maxf(max_z,pose.arm_z)
		look = maxf(look,absf(pose.look))
		flight = maxf(flight,minf(pose.left.y,pose.right.y)-ankle)
		# El pie apoyado queda quieto respecto de la pista, aunque avance el cuerpo.
		if minf(pose.left.distance_to(last.left),pose.right.distance_to(last.right)) < .006:
			planted += 1
		if (pose.left.z-pose.right.z)*(last.left.z-last.right.z)<0.:
			if previous < 0:
				first = n
			else:
				passes += 1
			previous = n
	check(wrist < deg_to_rad(32.),"muñeca alineada "+report)
	check(separation<.003,"contacto con el mango de la linterna "+report)
	check(fingers>=2,"al menos dos dedos sostienen la linterna "+report)
	check(free_wrist < deg_to_rad(20.),"muñeca libre alineada "+report)
	check(curl < deg_to_rad(85.),"dedos sin apretar el puño "+report)
	if pace=="reposo":
		check(drop<deg_to_rad(33.) and thumb>.003,"brazo bajo con el pulgar al frente "+report)
		return
	check(max_z-min_z>.054,"balanceo del brazo libre "+report)
	if pace=="sin pilas":
		var light := actor._hand_flashlight
		check(light.visible and not actor.torch_lit() and light.rotation.x<deg_to_rad(-40.),"linterna baja y apagada "+report)
		return
	var measured := 60.*passes/maxi(1,previous-first)
	check(look < deg_to_rad(35.),"mirada "+report)
	check(planted>=26 and flight<.155,"apoyo de suelas "+report)
	check(measured > cadence[i] and measured<4.7,"cadencia creciente "+report)
	cadence[i] = measured
