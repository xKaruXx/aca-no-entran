extends Node
## Partida de duración real. Los controles se inyectan como mandos locales.
## Las selecciones de acto y dificultad se aplican antes de empezar.
const ONE: Array[int] = [9]
const TWO: Array[int] = [9,13]
var solo := OS.get_environment("ANE_PLAYERS")!="2"
var policy := OS.get_environment("ANE_POLICY")
var guide := OS.get_environment("ANE_GUIDE")=="1"
var first := clampi(OS.get_environment("ANE_ACT").to_int(),1,6)
var last := clampi(OS.get_environment("ANE_END").to_int(),first,6)
var difficulty := OS.get_environment("ANE_DIFF")
var run_seed := OS.get_environment("ANE_SEED").to_int()
var main: Node
var director
var players: Array[BaseCharacter] = []
var player
var started := 0
var phase_start := 0
var phase := ""
var last_log := 0
var last_spawn := 0
var last_loot := 0
var report := {}
var active := false
var frames
var retries := clampi(OS.get_environment("ANE_RETRIES").to_int(), 0, 3)
var attempt := 1


func _ready() -> void:
	await get_tree().process_frame
	if OS.get_cmdline_args().has("--fixed-fps") or not is_equal_approx(Engine.time_scale,1.):
		push_error("La prueba requiere el reloj normal.")
		get_tree().quit(1)
		return
	seed(run_seed)
	GameState.progress_file = ""
	var saved := ConfigFile.new()
	saved.set_value("campaign","unlocked",first)
	saved.set_value("campaign","tutorial_enabled",guide)
	GameState._restore_campaign(saved)
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	if OS.get_environment("ANE_FPS") == "1":
		if DisplayServer.get_name() == "headless" or OS.get_cmdline_args().has("--disable-render-loop"):
			_abort("Para medir FPS hace falta renderizar.")
			return
		frames = preload("res://scripts/tests/live_frames.gd").new()
		if not await frames.watch(main.get_node("CameraRig"),main.get_node("PrototypeHUD")):
			_abort("No se pudo confirmar la resolución de render pedida.")
			return
	director = main.get_node("WaveDirector")
	players.assign([main.get_node("Characters/Maximo"),main.get_node("Characters/Constantino")])
	InputRouter._pad_source = func(): return ONE if solo else TWO
	InputRouter.set_coop_mode("1p" if solo else "2p_local")
	if not difficulty.is_empty():
		GameState.set_difficulty(difficulty)
	GameState.act = first
	if policy!="idle":
		player = load("res://scripts/tests/live_defender.gd").new()
		player.setup(main,players,solo)
	EventBus.trap_placed.connect(func(id,at,who): _record("placed",[id,who,at]))
	EventBus.trap_triggered.connect(func(id,damage,_key,at): _record("triggers",[id,damage,at]))
	EventBus.interactable_used.connect(func(id,_label,at):
		if id in ["balde","workshop_manual","manguera"]:
			_log("USE %s %s"%[id,at]))
	EventBus.twin_captured.connect(func(id,_seconds): _record("captures",[id]))
	EventBus.twin_rescued.connect(func(id,by): _record("rescues",[id,by]))
	EventBus.twin_carry_freed.connect(func(id,why): _record("escapes",[id,why]))
	EventBus.thief_routed.connect(func(id): _record("fled",[id]))
	EventBus.approach_heard.connect(func(place): _log("SOUND "+place))
	EventBus.loot_rustle.connect(func(index,seconds):
		_log("PACK %d %.2f s"%[index,seconds]))
	EventBus.entry_warning.connect(func(index,seconds):
		_log("ENTRY %d %.2f s"%[index,seconds]))
	EventBus.onomatopoeia_requested.connect(func(key,_pos,_color):
		if key in ["ONOM_SACK_TAUNT","ONOM_TAUNT","ONOM_FRUSTRATED","SHADOW_CLICK","SHADOW_TAPE","SHADOW_CALL","ONOM_RC_HORN","ONOM_RC_FOAM","RC_FLAT"]: _log(key))
	EventBus.power_restored_changed.connect(func(on): _log("POWER "+str(on)))
	EventBus.phase_changed.connect(_enter)
	print("LIVE ",Time.get_datetime_string_from_system()," ",difficulty," ",policy," ",Engine.time_scale," seed ",run_seed)
	_new_act()
	if guide and first==1:
		var hud = main.get_node("PrototypeHUD")
		hud._select_act(first)
		hud._on_menu_play_pressed(true)
		while GameState.phase==GameState.PHASE_MENU:
			await get_tree().physics_frame
		var tutorial = load("res://scripts/tests/live_tutorial.gd").new()
		if not (await tutorial.run(main)):
			_abort("tutorial")
			return
	else:
		EventBus.start_game_requested.emit()
	active = true


func _new_act() -> void:
	if frames:
		frames.reset()
	started = Time.get_ticks_msec()
	last_log = started
	last_spawn = 0
	last_loot = 0
	phase = ""
	report = {"players":1 if solo else 2,"profile":policy,"seed":run_seed,"difficulty":GameState.selected_difficulty,
		"placed":0,"triggers":0,"fled":0,"captures":0,"rescues":0,"escapes":0,"spawns":[]}
	if player:
		player.reset()


func _record(key: String, args: Array) -> void:
	report[key] += 1
	_log(key+" "+str(args))


func _log(message: String) -> void:
	print("%6.2f "%((Time.get_ticks_msec()-started)*.001),message)


func _enter(next: String) -> void:
	var now := Time.get_ticks_msec()
	if not phase.is_empty():
		report[phase] = snappedf((now-phase_start)*.001,.01)
	phase = next
	phase_start = now
	_log("PHASE %s act %d"%[next,GameState.act])
	if phase==GameState.PHASE_SIEGE:
		report["prep_target"] = director._prep_duration
		report["tutorial"] = GameState.tutorial_completed_once
		report["charge"] = [roundi(players[0].battery_level),roundi(players[1].battery_level)]


func _physics_process(_delta: float) -> void:
	if not active:
		return
	var now := Time.get_ticks_msec()
	if Engine.time_scale>1.0001 or now-started>540000:
		_abort("velocidad o tiempo excedido")
		return
	if GameState.phase in [GameState.PHASE_VICTORY,GameState.PHASE_DEFEAT]:
		active = false
		_finish()
		return
	if director._spawned_count>last_spawn:
		last_spawn = director._spawned_count
		report.spawns.append(snappedf((now-phase_start)*.001,.01))
		_log("SPAWN "+str(last_spawn))
	if last_loot!=GameState.stolen:
		last_loot = GameState.stolen
		_log("THEFT %d entries %s"%[last_loot,GameState.stolen_entries])
	if now-last_log>6000:
		last_log = now
		var status := []
		for twin in players:
			status.append("%s %s %s %d%%"%[twin.character_id,_xy(twin),twin.pocket_items,twin.battery_level])
		for t in get_tree().get_nodes_in_group("enemies"):
			status.append("%s %s %s %d%s"%[t.name,ThiefNovato.State.keys()[t.state],_xy(t),t.current_moral," $" if t._has_loot else ""])
		_log(phase+" "+str(status))
	if player:
		player.tick(_delta)


func _xy(actor: Node3D) -> String:
	return "%.1f,%.1f"%[actor.global_position.x,actor.global_position.z]


func _finish() -> void:
	if player:
		player.release()
	report.merge({"act":GameState.act,"attempt":attempt,"end":phase,"reason":GameState.finish_reason_key,
		"stolen":GameState.stolen,"stolen_entries":GameState.stolen_entries,"limit":GameState.theft_limit(),"spawned":director._spawned_count,
		"resolved":GameState.routed_thieves,"cleaned":GameState.cleanup_cleaned_mess,
		"mess":GameState.cleanup_total_mess,"rank":GameState.final_rank,"xp":GameState.session_exp,
		"pockets":[str(players[0].pocket_items),str(players[1].pocket_items)],
		"batteries":[roundi(players[0].battery_level),roundi(players[1].battery_level)]})
	if frames:
		report.resolution = frames.resolution
		report.render = frames.results()
		if not report.render.has("SIEGE"):
			_abort("No se registraron fotogramas de la defensa.")
			return
	print("SUMMARY ",JSON.stringify(report))
	while GameState.in_prologue:
		await get_tree().process_frame
	await get_tree().create_timer(1.2).timeout
	var retry := GameState.phase == GameState.PHASE_DEFEAT and attempt <= retries
	if retry or (GameState.can_advance() and GameState.act<last):
		attempt = attempt + 1 if retry else 1
		_new_act()
		EventBus.restart_act_requested.emit()
		active = true
	else:
		main.queue_free()
		for i in 12:
			await get_tree().process_frame
		get_tree().quit(0)


func _abort(msg: String) -> void:
	print("ABORT ",msg)
	get_tree().quit(1)
