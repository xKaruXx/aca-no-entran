extends Node3D
## Godot --headless --fixed-fps 60 --path game res://scenes/tests/acting_check.tscn
const TWIN := preload("res://scenes/characters/twin_character.tscn")
const THIEF := preload("res://scenes/enemies/thief_novato.tscn")
const State := ThiefNovato.State
const DT := 1./60.
var checks := 0
var errors := 0
var head_axis := Vector3.ZERO


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",label)
		errors += 1


func _twin(id: String, at: Vector3) -> BaseCharacter:
	var actor: BaseCharacter = TWIN.instantiate()
	actor.character_id = id
	add_child(actor)
	actor.set_physics_process(false)
	actor.global_position = at
	actor.visual_root.rotation.y = 0.
	return actor


func _thief(at: Vector3, variant: int) -> ThiefNovato:
	var actor: ThiefNovato = THIEF.instantiate()
	actor.model_variant_index = variant
	add_child(actor)
	actor.set_physics_process(false)
	actor.global_position = at
	actor.state = State.PATROL
	actor.visual_root.rotation.y = 0.
	return actor


func _wall(at: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.,2.,.08)
	collision.shape = box
	wall.add_child(collision)
	add_child(wall)
	wall.global_position = at
	return wall


func _record_head(sk: Skeleton3D) -> void:
	var bone := sk.find_bone("Head")
	head_axis = (sk.global_basis*sk.get_bone_global_pose(bone).basis).z.normalized()


func _ready() -> void:
	await get_tree().physics_frame
	GameState.progress_file = ""
	GameState.phase = GameState.PHASE_SIEGE
	GameState.power_on = true
	var m := _twin("maximo",Vector3.ZERO)
	var c := _twin("constantino",Vector3(1.,0.,-1.))
	var a := _thief(Vector3(-1.5,0.,-2.),0)
	var b := _thief(Vector3(1.,0.,8.),1)
	m._skeleton.skeleton_updated.connect(_record_head.bind(m._skeleton))
	await get_tree().physics_frame
	await _attention(m,c,a)
	await _signals(m,c,a,b)
	_recoveries(a)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(errors)


func _attention(m: BaseCharacter, c: BaseCharacter, a: ThiefNovato) -> void:
	var overlay := m._retarget_animator.overlay
	m._look_in = 0.
	m._update_procedural_skeleton_anim(DT)
	check(m._face.gaze_target.x>.21 and absf(overlay.head_yaw)<.04,"los ojos llegan antes que la cabeza")
	for i in 32:
		m._update_procedural_skeleton_anim(DT)
		await get_tree().physics_frame
	check(overlay.head_yaw>.19 and head_axis.x<-.18,"el hueso mira al ladrón de la izquierda")
	check(overlay.chest_turn>.04 and overlay.chest_turn<overlay.head_yaw,"el torso acompaña sin girar la cápsula")
	var wall := _wall(Vector3(-.75,1.,-1.))
	await get_tree().physics_frame
	check(not m._nearby_focus().is_finite(),"sin pistas a través del tabique")
	wall.queue_free()
	await get_tree().physics_frame
	GameState.power_on = false
	a.flashlight_remaining = 0.
	m._set_flashlight_enabled(false)
	c._set_flashlight_enabled(false)
	m.dark_adaptation = 0.
	check(not m._nearby_focus().is_finite(),"sin revelar a un ladrón a oscuras")
	a.global_position = Vector3(-.6,0.,-1.1)
	m.dark_adaptation = 1.
	check(m._nearby_focus().is_finite(),"la vista adaptada recupera al ladrón cercano")
	a.global_position = Vector3(0.,0.,6.)
	c.speak_line("ONOM_PARALYZED",1.)
	check(m._nearby_focus().x>.8,"atiende al hermano que habla")
	m.apply_fear_paralysis(1.)
	var lo := INF
	var hi := -INF
	for i in 58:
		m._update_procedural_skeleton_anim(DT)
		lo = minf(lo,overlay.chest_lift)
		hi = maxf(hi,overlay.chest_lift)
	check(hi-lo>.064 and overlay.shoulder_lift>.03,"respiración y hombros al asustarse")
	m.reset_for_act(Vector3.ZERO)
	check(m._attention.tension==0. and m._attention.eyes.is_zero_approx(),"el reinicio limpia los gestos")
	var cfg := {"contacts":{"Left":{"target":Vector3.LEFT,"weight":.4},"Right":{"target":Vector3.RIGHT,"weight":.8}}}
	var at := m._attention.hands_target(cfg)
	check(is_equal_approx(at.x,1./3.),"el contacto principal guía la mirada")
	m._attention.update(DT,m.visual_root,1.,Vector3(0.,.45,-.42),.65,cfg,true)
	check(cfg.chest_turn==0. and cfg.chest_lift==0. and cfg.shoulder_lift==0. and m._attention.eyes.y<0.,"al agarrar mantiene los apoyos")


func _signals(m: BaseCharacter, c: BaseCharacter, a: ThiefNovato, b: ThiefNovato) -> void:
	GameState.power_on = true
	a.flashlight_remaining = 12.
	m.global_position = Vector3(0.,0.,-2.)
	c.global_position = Vector3(9.,0.,9.)
	a.global_position = Vector3.ZERO
	b.global_position = Vector3(0.,0.,2.6)
	await get_tree().physics_frame
	GameState.act = 1
	check(a._scan_for_twins(DT) and a._signal_left==0.,"sin coordinación en el tutorial")
	GameState.act = 3
	a.state = State.PATROL
	var wall := _wall(Vector3(0.,1.,1.))
	await get_tree().physics_frame
	check(a._scan_for_twins(DT) and a._signal_left==0.,"la seña no cruza una pared")
	wall.queue_free()
	await get_tree().physics_frame
	a.state = State.PATROL
	b.visual_root.rotation.y = PI
	check(a._scan_for_twins(DT) and a._signal_left==0.,"no responde de espaldas")
	b.visual_root.rotation.y = 0.
	a.state = State.PATROL
	check(a._scan_for_twins(DT) and a._signal_left>0.,"elige al compañero que puede ver")
	var seen := m.global_position
	m.global_position = Vector3(-.5,0.,-2.5)
	a._scan_for_twins(DT)
	a._advance_signal(.23)
	a._update_thief_skeleton_anim(DT)
	check(a._retarget_animator.overlay.beckon>.86 and a.torch_lit() and b.state==State.PATROL,"levanta la izquierda antes de dar el aviso")
	a._advance_signal(.21)
	check(b.state==State.INVESTIGATE and b._signal_reply>0. and b._target_twin==null,"el compañero asiente e investiga sin perseguir")
	check(b._investigate_target==seen and b._investigate_target!=a._last_seen,"el aviso no sigue al jugador")
	check(b.can_follow_decoy(),"el señuelo sigue teniendo prioridad")
	a._advance_signal(1.)
	a.state = State.PATROL
	b.state = State.PATROL
	a._scan_for_twins(DT)
	check(a._signal_left==0.,"enfriamiento entre señas")
	a._advance_signal(13.)
	b._advance_signal(13.)
	a.state = State.PATROL
	a._scan_for_twins(DT)
	b._on_decoy_noise_emitted(Vector3(1.,0.,2.),5.,"constantino")
	a._advance_signal(.45)
	check(b._investigate_target==Vector3(1.,0.,2.) and b._lured_by=="constantino","una seña tardía no pisa el cebo")


func _recoveries(t: ThiefNovato) -> void:
	var overlay := t._retarget_animator.overlay
	for kind in ["detergente","bolitas","alfombra","bloques","silla","tiimo"]:
		t.current_moral = t.max_moral
		t.state = State.PATROL
		if kind=="tiimo":
			t.stumble_over_tiimo(true)
		else:
			t.apply_trap_hit(kind,ConfigLoader.get_trap_config(kind),t.global_position)
		var peak := 0.
		var count := 0
		while t.state!=State.PATROL and count<600:
			t._process_trapped(DT)
			t._update_thief_skeleton_anim(DT)
			peak = maxf(peak,overlay.regain)
			count += 1
		check(peak>.78 and overlay.regain==0. and count<600,"apoya y recupera el equilibrio con "+kind)
