extends Node3D
## Una cinta de voz y una luz para el frente de la casa. El paso del primer
## intruso pone en marcha el walkie aunque los chicos ya estén en otro piso.
const Post := preload("res://scripts/traps/shadow_control.gd")
const Art := preload("res://scripts/traps/father_shadow_art.gd")
const COST := 20.
const DURATION := 4.
enum Stage { MOUNT, RECORD, READY, PLAYING, SPENT }
var stage := Stage.MOUNT
var rack := Post.new()
var mic := Post.new()
var art := Art.new()
var elapsed := 0.
var _startled := {}
var _playback := AudioStreamPlayer.new()
var _hint_left := 0.


func setup(coat: Vector3, window: Transform3D) -> void:
	name = "SiluetaPapa"
	add_to_group("father_shadow")
	rack.position = Vector3(coat.x+.32,0.,coat.z-.18)
	rack.rotation.y = PI*.5
	mic.voice = true
	mic.position = window * Vector3(1.074,0.,.306)
	art.transform = window
	add_child(art)
	add_child(rack)
	add_child(mic)
	_playback.stream = Sfx.clip("papa")
	add_child(_playback)
	reset_shadow()


func reset_shadow() -> void:
	stage = Stage.MOUNT
	elapsed = 0.
	_hint_left = 0.
	_startled.clear()
	_playback.stop()
	art.pose(0.,0.,0.)
	rack.show_state(true,false)
	mic.show_state(false,false)


func next_post() -> InteractableBase:
	if stage == Stage.MOUNT:
		return rack
	if stage == Stage.RECORD:
		return mic
	return null


func hint() -> String:
	if _hint_left <= 0.:
		return ""
	if stage == Stage.PLAYING or stage == Stage.SPENT:
		return tr("SHADOW_SCORE") % _startled.size()
	return tr("SHADOW_NEXT" if stage == Stage.RECORD else "SHADOW_READY")


func complete_step(actor: BaseCharacter) -> void:
	if stage == Stage.MOUNT:
		actor.battery_level -= COST
		if actor.battery_level<=0.:
			actor._set_flashlight_enabled(false)
		EventBus.survival_state_changed.emit(actor.character_id,actor.battery_level,actor.fear_level)
		stage = Stage.RECORD
		_hint_left = 8.
		rack.show_state(false,true)
		mic.show_state(true,false)
		Sfx.play_at("perchero",rack.global_position,-13.)
		EventBus.onomatopoeia_requested.emit("SHADOW_CLICK",rack.get_prompt_world_pos(),Color("#ffe187"))
		# En pleno asedio no cambiar de personaje en mitad de una persecución.
		if GameState.phase == GameState.PHASE_PREP and InputRouter.coop_mode == InputRouter.MODE_1P and actor.is_controlled:
			InputRouter.set_active_character(InputRouter.CHAR_CONSTANTINO)
	elif stage == Stage.RECORD:
		stage = Stage.READY
		_hint_left = 5.
		mic.show_state(false,true)
		Sfx.play_at("wind",mic.global_position,-13.)
		EventBus.trap_placed.emit("sombra",art.global_position,actor.character_id)
		EventBus.onomatopoeia_requested.emit("SHADOW_TAPE",mic.get_prompt_world_pos(),Color("#99ffb9"))


func _physics_process(dt: float) -> void:
	if GameState.is_notebook_open:
		if _playback.playing and not _playback.stream_paused:
			_playback.stream_paused = true
		return
	if _playback.stream_paused:
		_playback.stream_paused = false
	_hint_left = maxf(0.,_hint_left-dt)
	if GameState.phase != GameState.PHASE_SIEGE:
		if stage == Stage.PLAYING:
			_finish()
		return
	if stage == Stage.PLAYING:
		elapsed += dt
		if elapsed >= DURATION:
			_finish()
			return
		art.pose(smoothstep(0.,.36,elapsed)*(1.-smoothstep(3.45,4.,elapsed)),
			smoothstep(.10,.44,elapsed)*(1.-smoothstep(3.02,3.53,elapsed)),elapsed)
		if _playback.playing:
			Sfx.localize(_playback,art.global_position,-9.,17.)
	if stage not in [Stage.READY,Stage.PLAYING] or elapsed > 2.75:
		return
	# Sólo el corredor del frente de la planta baja. El sonido también llega
	# a la puerta, del otro lado del tabique que separa living y comedor.
	for thief: ThiefNovato in get_tree().get_nodes_in_group("enemies"):
		var at := thief.global_position
		if absf(at.y) > .25 or absf(at.x)>7.85 or at.z < -5.7 or at.z > -2.:
			continue
		var id := thief.get_instance_id()
		if _startled.has(id) or not thief.fear_shadow(art.global_position):
			continue
		_startled[id] = true
		_hint_left = 4.
		if stage == Stage.READY:
			_fire(at)


func _fire(at: Vector3) -> void:
	stage = Stage.PLAYING
	elapsed = 0.
	if Sfx.enabled():
		Sfx.localize(_playback,art.global_position,-9.,17.)
		_playback.play()
	EventBus.onomatopoeia_requested.emit("SHADOW_CALL",at+Vector3.UP*2.1,Color("#ffe695"))
	EventBus.trap_triggered.emit("sombra",26.,"SHADOW_CALL",at)
	# Un solo premio de nivel 3 por proyección aunque retrocedan varios.
	var points := GameState.add_exp("trap_tier_3")
	var half := points >> 1
	GameState.twin_exp.maximo += half
	GameState.twin_exp.constantino += points-half


func _finish() -> void:
	stage = Stage.SPENT
	_playback.stop()
	art.pose(0.,0.,0.)
	rack.show_state(false,false)
	mic.show_state(false,false)
