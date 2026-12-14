extends RefCounted
## Las posiciones se resuelven en el mundo y se pasan al esqueleto de cada modelo.

static func hands(t: ThiefNovato, cfg: Dictionary, left: Vector3, right: Vector3, l: float, r: float) -> void:
	cfg.lid_grip = t._skeleton.to_local(left)
	cfg.take_grip = t._skeleton.to_local(right)
	cfg.lid_reach = l
	cfg.take_reach = r


static func entry(t: ThiefNovato, cfg: Dictionary) -> void:
	var gate := t._assigned_entry
	var normal := t.visual_root.global_basis.z
	var side := -t.visual_root.global_basis.x
	if t._crossing:
		if gate.is_door:
			return
		# Carga el peso sobre las palmas y suelta primero la mano del lado que entra.
		var p := t._cross_progress
		var sill := gate.global_position + Vector3.UP * (.95 if gate.entry_id == "front_window" else .86)
		hands(t,cfg,sill+side*.23,sill-side*.23,
			1.-smoothstep(.22,.48,p),1.-smoothstep(.16,.38,p))
		cfg.spine_lean_add = .13*sin(p*PI)
		cfg.head_pitch_add = -.08
		return

	var p := gate.opening_fraction()
	var press := smoothstep(0.,1.9,t._work_phase)
	var push := sin(t._work_phase)
	var near := normal * .13
	var contact := gate.global_position + near
	var left := contact + side*.18 + Vector3.UP*1.12
	var right := contact - side*.18 + Vector3.UP*1.12
	var release := 1. - smoothstep(.52,.71,p)
	if gate.is_barricaded or gate.is_latched:
		# Una mano se apoya, la otra toma impulso. La espalda acompaña el golpe.
		var draw := pow(.5+.5*push,2.)
		right += normal*.19*draw + Vector3.UP*(.13*draw)
		cfg.spine_lean_add = .24-.22*draw
		cfg.head_pitch_add = -.12
	elif gate.is_door and gate._door_leaf:
		var front := -1. if t.state==ThiefNovato.State.BREACHING else 1.
		var handle := gate._door_leaf.to_global(Vector3(.48,-.1+.016*push,.14*front))
		# El cuerpo se desplaza hacia el picaporte. La mano de apoyo queda
		# cerca del centro de la hoja y acompaña el comienzo del giro.
		var brace := gate._door_leaf.to_global(Vector3(.02,.02,.14*front))
		if front<0.:
			left = handle
			right = brace
		else:
			right = handle
			left = brace
		cfg.spine_lean_add = .24 + .06*push
		cfg.head_pitch_add = .12
	else:
		# Las hojas se separan y giran en sentidos opuestos. Desde dentro cambia la mano.
		var brace := smoothstep(.43,.56,p)
		var sill := gate.global_position+Vector3.UP*(.95 if gate.entry_id == "front_window" else .86)
		for pane in [gate._glass_mesh,gate._glass_right]:
			if not pane:
				continue
			var sign_x := -1. if pane == gate._glass_mesh else 1.
			var edge: float = pane.mesh.get_aabb().size.x * .5 - .105
			var grip: Vector3 = pane.to_global(Vector3(-sign_x*edge,0,0)) + near
			grip.y = gate.global_position.y + 1.08 + .033*push*sign_x
			if (sign_x>0.) == (t.state==ThiefNovato.State.BREACHING):
				left = grip.lerp(sill+side*.23,brace)
			else:
				right = grip.lerp(sill-side*.23,brace)
		release = 1.
		cfg.spine_lean_add = .19-.27*brace
		cfg.head_pitch_add = .05
	hands(t,cfg,left,right,press*release,press*release)


static func carry(t: ThiefNovato, cfg: Dictionary) -> void:
	var twin := t._carried_twin
	var side := -t.visual_root.global_basis.x
	var normal := t.visual_root.global_basis.z
	var target := twin.global_position + Vector3.UP*.61
	if twin._skeleton and twin._bone_indices.has("Spine2"):
		target = twin._skeleton.to_global(twin._skeleton.get_bone_global_pose(twin._bone_indices.Spine2).origin)
	var separation := .164
	var reach := smoothstep(.01,.16,t._lift_elapsed)
	var scoop := 1.-smoothstep(.15,.49,t._lift_elapsed)
	cfg.spine_lean_add = .09 + .17*scoop
	cfg.head_pitch_add = .10 + .17*scoop
	# La muñeca queda antes del hombro del gemelo, la palma completa el apoyo.
	target += normal*.136
	if t._seating:
		# Acompañar el descenso, juntar las manos delante y ajustar los tres lazos.
		var p := t._seat_progress
		var bind := smoothstep(.24,.5,p)
		var wrap := (p-.43)/.55
		var tighten := sin(wrap*TAU*3.)
		var loops := twin.global_position + Vector3(0,.4+.105*wrap,-.2)
		target = target.lerp(loops+normal*(.16+.026*tighten),bind)
		separation = lerpf(separation,.123-.063*tighten,bind)
		cfg.spine_lean_add = .17+.04*bind*tighten
		cfg.head_pitch_add = .22
		reach *= 1.-smoothstep(.90,1.,p)
	hands(t,cfg,target+side*separation,target-side*separation,reach,reach)


static func _loot_point(t: ThiefNovato) -> Vector3:
	var target := t.loot.global_position + Vector3.UP*.23
	if t.loot.get_child_count() and t.loot.get_child(0) is MeshInstance3D:
		var prop := t.loot.get_child(0) as MeshInstance3D
		var bounds := prop.get_aabb()
		target = prop.to_global(bounds.get_center())
		target += t.visual_root.global_basis.z*minf(.27,bounds.size.z*.43)
	return target


static func pack_crouch(t: ThiefNovato) -> float:
	var low := 1.-smoothstep(.24,.78,_loot_point(t).y-t.global_position.y)
	return lerpf(.61+.36*low,.44,smoothstep(.8,1.,t._stealing/t.PACK_SECONDS))


static func pack(t: ThiefNovato, cfg: Dictionary) -> void:
	var p := t._stealing/t.PACK_SECONDS
	var side := -t.visual_root.global_basis.x
	var normal := t.visual_root.global_basis.z
	var lift := smoothstep(.8,1.,p)
	var target := _loot_point(t)
	var scoot := t.visual_root.to_global(Vector3(0,.71,-.37))
	target = target.lerp(scoot,lift)
	var reach := smoothstep(.01,.08,p)
	var pull := .12*sin(t._work_phase*.66)*(1.-lift)
	cfg.look_ahead = 1.
	cfg.head_pitch_add = .39-.16*lift
	cfg.spine_lean_add = .08-.07*lift
	hands(t,cfg,target+side*.145+normal*pull,target-side*.145-normal*pull,reach,reach)


static func sack(t: ThiefNovato, cfg: Dictionary, delta: float, walking: bool) -> void:
	# Delante del cuerpo, por el costado y finalmente sobre el hombro. El nudo queda en la mano.
	t._sack_lift = minf(1.,t._sack_lift+delta/.69)
	var p := smoothstep(.0,1.,t._sack_lift)
	var sway := sin(t._step_phase)*.043
	var height: float = t.collision_shape.shape.height
	var start := Vector3(-.064,.58,-.395)
	var rest := Vector3(-.285+sway,height*.62+.019*absf(sway/.043),.31)
	t._bag.position = start.lerp(rest,p)+Vector3(-.383,.22,0)*sin(PI*p)
	t._bag.rotation = Vector3(-1.01*p,sway,(.12+sway)*p)
	t._bag.scale = Vector3.ONE*lerpf(.47,1.,smoothstep(0.,.36,p))
	if walking:
		var knot := t._bag.to_global(Vector3(0,.31,0))
		var behind := t.visual_root.global_basis.z
		var side := -t.visual_root.global_basis.x
		hands(t,cfg,knot+side*.06-behind*.08*p,knot-side*.094,1.,1.-smoothstep(.04,.31,p))
		cfg.spine_lean_add = .132


static func patrol(t: ThiefNovato, cfg: Dictionary, hs: float) -> void:
	var time := t._gesture_time
	var check_side := sin(time*2.25) * smoothstep(.1,.8,sin(time*1.2))
	var step := sin(t._step_phase)*smoothstep(.05,1.7,hs)
	cfg.guarding = 1.
	cfg.head_yaw_add = .16*check_side
	cfg.spine_lean_add = .064
	match t.enemy_id:
		"chorro_novato":
			if t.model_variant_index % 2 == 0:
				cfg.head_yaw_add = .44*check_side+.07*step
				cfg.head_pitch_add = .05+.075*absf(step)
			else:
				cfg.head_pitch_add = -.095
				cfg.spine_lean_add = .18
		"chorro_acrobata":
			cfg.spine_lean_add = .23
			cfg.head_pitch_add = -.08
		"chorro_cerebro":
			cfg.head_pitch_add = .116+.08*sin(time*2.6)
			cfg.head_yaw_add = .36*sin(time*2.1)
		"chorro_fiambre":
			cfg.head_pitch_add = .20
			cfg.head_yaw_add = .34*check_side
		"chorro_fuerte":
			cfg.spine_lean_add = .115
			cfg.head_pitch_add = -.08
		"chorro_jefe":
			cfg.spine_lean_add = -.04
			cfg.head_pitch_add = -.08
			cfg.head_yaw_add = .19*signf(check_side)*smoothstep(.01,.25,absf(check_side))
	if t.state == ThiefNovato.State.INVESTIGATE and hs < .15:
		cfg.head_yaw_add = .55*sin(time*3.1)
		cfg.head_pitch_add = .12


static func slice_prop() -> Node3D:
	var slice := Node3D.new()
	slice.name = "Fiambre"
	for i in 2:
		var disk := CylinderMesh.new()
		disk.top_radius = .087-.009*i
		disk.bottom_radius = disk.top_radius
		disk.height = .014+.002*i
		disk.radial_segments = 16
		disk.rings = 1
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#e6a983") if i == 0 else Color("#b93731")
		disk.material = mat
		var piece := MeshInstance3D.new()
		piece.mesh = disk
		slice.add_child(piece)
	return slice


static func toss(t: ThiefNovato, cfg: Dictionary, delta: float) -> void:
	# Saca la feta con la mano libre. El brazo no interrumpe el paso ni mueve la luz.
	t._toss_time += delta
	var time := t._toss_time
	if time < .26:
		if not t._holds_torch() or t._has_loot:
			t._slice.queue_free()
			return
		var sweep := smoothstep(.07,.26,time)
		var hand := Vector3(-.31,.77,.035).lerp(Vector3(-.34,1.02,-.49),sweep)
		cfg.lid_grip = t._skeleton.to_local(t.visual_root.to_global(hand))
		cfg.lid_reach = smoothstep(0.,.11,time)
		t._slice.scale = Vector3.ONE*maxf(.01,smoothstep(.07,.19,time))
		t._slice.rotation.x = PI*.45
		t._release_point = t.visual_root.to_global(hand)
		t._slice.global_position = t._release_point
	elif time < 2.6:
		var p := clampf((time-.26)/.63,0.,1.)
		if p < .34 and t._holds_torch() and not t._has_loot:
			cfg.lid_grip = t._skeleton.to_local(t.visual_root.to_global(Vector3(-.34,1.02,-.49)))
			cfg.lid_reach = 1.-smoothstep(.0,.34,p)
		var pos := t._release_point.lerp(t._bait_point+Vector3.UP*.022,p)
		pos.y += .5*9.8*.63*.63*p*(1.-p)
		t._slice.global_position = pos
		t._slice.rotation.x = PI*lerpf(.45,2.,p)
		t._slice.scale = Vector3.ONE*maxf(.01,1.-smoothstep(2.23,2.6,time))
	else:
		t._slice.queue_free()
