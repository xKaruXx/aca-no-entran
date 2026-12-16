extends Node
## godot --headless --path game --fixed-fps 60 res://scenes/tests/album_check.tscn
const Request := preload("res://scripts/core/twin_request.gd")
const SLOT_AWARDS := ["wind","delivery","taunt","skating"]
var checks := 0
var errors := 0
var notices: Array[String] = []
var album := GameState.album
var maxi: BaseCharacter
var tino: BaseCharacter
var dog: TiimoDog
var order := Request.new()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func _ready() -> void:
	await get_tree().process_frame
	album.unlocked.connect(func(id: String): notices.append(id))
	var path := "user://album_check_%d.cfg" % Time.get_ticks_usec()
	slots(path)
	invalid_data(path.get_basename()+"_invalido.cfg")
	var night := path.get_basename()+"_noche.cfg"
	GameState.progress_file = night
	GameState.reset_for_act1(true)
	ConfigLoader.game_config.tutorial.enabled = false
	InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
	InputRouter._pad_source = func(): return [] as Array[int]
	maxi = twin("maximo",Vector3.ZERO)
	tino = twin("constantino",Vector3.RIGHT*1.5)
	dog = preload("res://scenes/characters/tiimo_dog.tscn").instantiate()
	dog.position = Vector3.RIGHT*4.
	add_child(dog)
	dog.set_physics_process(false)
	add_child(order)
	order.set_physics_process(false)
	await get_tree().physics_frame
	acts()
	connections()
	await portraits()
	reopen_night(night)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func twin(id: String, at: Vector3) -> BaseCharacter:
	var actor: BaseCharacter = preload("res://scenes/characters/twin_character.tscn").instantiate()
	actor.character_id = id
	actor.position = at
	add_child(actor)
	actor.set_physics_process(false)
	return actor


func slots(path: String) -> void:
	# Antes de las ranuras el archivo sólo indicaba el acto desbloqueado.
	var legacy := ConfigFile.new()
	legacy.set_value("campaign","unlocked",4)
	check(legacy.save(path)==OK,"crear partida anterior al álbum")
	GameState.progress_file = path
	check(GameState.unlocked_act==4 and album.count()==0 and GameState.active_slot==1,"migración sin logros inventados")
	check(GameState.slot_file(1)==path and ProgressionManager.get_earned_points("maximo")==2,"conservar ruta original e hitos")
	for i in 4:
		check(GameState.select_slot(i+1),"abrir ranura %d"%(i+1))
		check(album.count()==0 and album.marks("portraits").is_empty(),"colección independiente")
		GameState.set_phase(GameState.PHASE_PREP)
		var key: String = SLOT_AWARDS[i]
		album.unlock(key)
		album.unlock(key)
		album.portrait(album.FACES[i])
		album.portrait(album.FACES[i])
		check(notices.count(key)==1 and album.count()==1 and album.recent()==[key],"una sola señal por logro")
		check(album.marks("portraits")==[i],"no duplicar retratos")
		album.begin_act()
		check(album.recent().is_empty() and album.has(key),"sólo se borran las novedades")
		GameState.set_phase(GameState.PHASE_MENU)
	GameState.progress_file = ""
	check(album.count()==0,"el modo en memoria arranca limpio")
	GameState.set_phase(GameState.PHASE_SIEGE)
	album.unlock("cleanup")
	check(album.has("cleanup") and GameState.save_campaign() and not GameState.save_problem,"conservar logros sin archivo en memoria")
	GameState.set_phase(GameState.PHASE_MENU)
	notices.erase("cleanup")
	GameState.progress_file = path
	check(GameState.active_slot==4 and album.has("skating"),"recordar última ranura")
	for i in 4:
		check(GameState.select_slot(i+1),"volver a la ranura %d"%(i+1))
		check(album.count()==1 and album.has(SLOT_AWARDS[i]) and album.marks("portraits")==[i],"restaurar sólo el progreso propio")
		check(album.recent().is_empty() and notices.size()==4,"cargar no vuelve a anunciar logros")
	check(GameState.select_slot(3,true) and album.count()==0 and album.marks("portraits").is_empty(),"reemplazar limpia también las marcas parciales")
	check(GameState.select_slot(1) and album.has("wind") and GameState.unlocked_act==4,"las otras partidas no se borran")
	legacy.load(path)
	check(legacy.get_value("campaign","version")==GameState.SAVE_VERSION and legacy.has_section_key("campaign","album"),"migración escrita al desbloquear")


func invalid_data(path: String) -> void:
	var data := ConfigFile.new()
	data.set_value("campaign","version",GameState.SAVE_VERSION+1)
	data.set_value("campaign","unlocked",5)
	check(data.save(path)==OK,"crear archivo de versión incompatible")
	var initial := FileAccess.get_sha256(path)
	GameState.progress_file = path
	check(GameState.save_problem and not GameState.slot_summary(1).valid and album.count()==0,"no heredar el álbum anterior al fallar la lectura")
	GameState.set_phase(GameState.PHASE_SIEGE)
	album.unlock("wind")
	check(not GameState.save_campaign() and FileAccess.get_sha256(path)==initial,"un logro no sobrescribe un formato futuro")
	GameState.set_phase(GameState.PHASE_MENU)
	data.set_value("campaign","version",GameState.SAVE_VERSION)
	data.set_value("campaign","album","dañado")
	data.save(path)
	GameState.load_campaign()
	check(not GameState.save_problem and GameState.unlocked_act==5 and album.count()==0,"un álbum ilegible conserva la campaña")
	var before := notices.size()
	data.set_value("campaign","album",{
		"earned":["delivery","delivery","inventado",42],
		"pristine":[0,1,1,7,"2"],"loyal":[false,3,7],"twins":[3,4,13,14,6.5],
		"portraits":[0,1,2,3,4,4,5,6,-1]
	})
	data.save(path)
	GameState.load_campaign()
	check(album.marks("pristine")==[1] and album.marks("loyal")==[3] and album.marks("twins")==[4,13],"filtrar repeticiones y datos ajenos al rango")
	check(album.has("portraits") and album.has("delivery") and album.count()==2,"reconciliar marcas completas y descartar ids desconocidos")
	check(notices.size()==before and album.recent().is_empty(),"reparar sin anunciar logros viejos")
	var snapshot := album.data()
	snapshot.earned.clear()
	snapshot.portraits.clear()
	check(album.count()==2 and album.marks("portraits").size()==6,"la copia para guardar no altera el álbum")


func begin(act: int) -> void:
	GameState.act = act
	GameState.reset_for_act1()
	GameState.set_phase(GameState.PHASE_SIEGE)


func win(total := 0, cleaned := 0) -> void:
	GameState.set_phase(GameState.PHASE_CLEANUP)
	GameState.begin_express_cleanup(total,15.)
	for i in cleaned:
		GameState.register_cleanup_cleaned()
	GameState.finish_express_cleanup()
	check(GameState.phase==GameState.PHASE_VICTORY,"fin de limpieza del acto %d"%GameState.act)


func eat(kind: String) -> bool:
	var snack := InteractiveSnack.new()
	snack.snack_kind = kind
	add_child(snack)
	tino.fart_charges = 1
	var used := snack.interact(tino)
	snack.queue_free()
	return used and tino.fart_charges==2


func acts() -> void:
	notices.clear()
	album.unlock("wind")
	check(not album.count(),"no ganar en el menú")
	begin(1)
	GameState.tutorial_active = true
	album.unlock("wind")
	album.portrait("chorro_novato")
	GameState.tutorial_active = false
	check(not album.count() and album.marks("portraits").is_empty(),"la práctica no da logros")
	GameState.finish_act(false,"HUD_REASON_BOTH_CAPTURED")
	check(album.marks("pristine").is_empty(),"perder sin robos no cuenta")
	begin(1)
	win()
	check(not album.has("cleanup") and album.marks("pristine")==[1],"cero de cero no otorga limpieza")
	begin(2)
	check(eat("pizza"),"se consume una porción real")
	EventBus.tiimo_bribed_by_fiambre.emit(Vector3.ZERO,4.)
	check(dog._fiambre_distract_timer>0.,"Tiimo aceptó el fiambre")
	GameState.stolen = 1
	win(2,1)
	check(not album.has("pizza") and not album.has("cleanup"),"pizza y limpieza parcial sin premio")
	check(album.marks("pristine")==[1] and album.marks("loyal").is_empty(),"robo y soborno invalidan el acto")
	begin(2)
	check(eat("soda"),"la gaseosa también se consume")
	win(2,2)
	check(album.has("pizza") and album.has("cleanup") and album.marks("loyal")==[2],"reintento limpio sin comer pizza")
	begin(2)
	win(1,1)
	check(album.marks("pristine")==[1,2] and album.marks("loyal")==[2] and album.recent().is_empty(),"repetir el acto no infla las marcas")
	begin(3)
	dog._on_restart_act_requested()
	ProgressionManager.grant_milestone_point("tiimo",6)
	for tier in [1,2,3]:
		check(ProgressionManager.unlock_branch_tier("tiimo","a",tier),"habilitar guardián %d"%tier)
	EventBus.tiimo_bribed_by_fiambre.emit(Vector3.ZERO,4.)
	check(GameState.tiimo_bond_level==2 and dog._fiambre_distract_timer==0.,"inmunidad del guardián al fiambre")
	win()
	check(album.marks("loyal")==[2,3] and not album.has("loyal"),"el intento de soborno rechazado no penaliza")
	begin(4)
	win()
	check(GameState.tiimo_bond_level==3 and album.has("loyal"),"el tercer vínculo se gana con el acto 4")
	begin(5)
	# Nivel 3 protege incluso con un cuaderno sin habilidades de guardián.
	ProgressionManager.restore_notebook({},GameState.session_exp,GameState.unlocked_act)
	EventBus.tiimo_bribed_by_fiambre.emit(Vector3.ZERO,4.)
	check(dog._guardian==0 and dog._fiambre_distract_timer==0.,"inmunidad por vínculo máximo sin guardián")
	win()
	check(not album.has("pristine"),"todavía falta el último acto")
	begin(6)
	win()
	check(album.marks("pristine").size()==6 and album.has("pristine"),"seis actos diferentes sin robos")
	for id in ["pristine","pizza","loyal","cleanup"]:
		check(notices.count(id)==1,"anuncio único de "+id)


# Cubrir el resultado real del pase sin repetir las pruebas de locomoción
# y de contacto de twin_handoff_check.
func submit(sample: String, completed := true) -> void:
	order.step = Request.Step.HANDOFF
	order.sample = sample
	order.handoff.finished.emit(completed)


func connections() -> void:
	begin(2)
	submit("bolitas")
	submit(order.material)
	check(order.delivered==1 and album.marks("twins").is_empty(),"corregir el primer dibujo no equivale a acertar de entrada")
	order.material = Request.EXTRA[2]
	submit(order.material)
	check(order.delivered==2 and album.marks("twins")==[5],"el segundo dibujo sí vale al acertar")
	begin(2)
	submit(order.material,false)
	check(album.marks("twins")==[5],"interrumpir el pase no adelanta el logro")
	submit(order.material)
	order.material = Request.EXTRA[2]
	submit(order.material)
	check(album.marks("twins")==[5,4] and not album.has("twins"),"por acto sólo cuentan los dos dibujos diferentes")
	begin(3)
	order.step = Request.Step.SEARCH
	order.seconds = .01
	order._physics_process(.02)
	submit(order.material)
	check(album.marks("twins")==[5,4],"vencer el reloj invalida el primer intento")
	begin(3)
	submit(order.material)
	check(album.has("twins") and notices.count("twins")==1,"el tercer acierto desbloquea una vez")


func portraits() -> void:
	begin(6)
	GameState.power_on = true
	album.portrait("desconocido")
	check(album.marks("portraits").is_empty(),"no contar modelos desconocidos")
	var models := album.FACES.duplicate()
	models.push_front("chorro_novato")
	for i in models.size():
		var thief: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
		thief.enemy_id = models[i]
		thief.model_variant_index = i%2 if i<2 else 0
		thief.position = Vector3.FORWARD*2.
		add_child(thief)
		thief.set_physics_process(false)
		thief.state = ThiefNovato.State.PATROL
		await get_tree().physics_frame
		maxi._ability1_cd = 0.
		maxi._trigger_ability_1()
		check(maxi._channel_target==thief,"retrato iniciado de "+models[i])
		maxi._process_hyperfocus(maxi._channel_timer+.01)
		check(thief.is_sketched and album.marks("portraits").size()==maxi(1,i),"contar el arquetipo una vez "+models[i])
		check(album.has("portraits")== (i==models.size()-1),"desbloquear únicamente el sexto tipo")
		thief.queue_free()
		await get_tree().physics_frame
	check(notices.count("portraits")==1,"las dos variantes novatas comparten figurita")


func reopen_night(path: String) -> void:
	var earned := notices.duplicate()
	check(earned.size()==6 and album.count()==6,"seis logros diferentes en la campaña de prueba")
	GameState.set_phase(GameState.PHASE_MENU)
	GameState.progress_file = ""
	check(not album.count() and album.marks("twins").is_empty(),"descargar el perfil quita marcas y logros")
	GameState.progress_file = path
	for id: String in earned:
		check(album.has(id),"persiste el logro "+id)
	check(notices==earned and album.recent().is_empty(),"abrir la noche no repite notificaciones")
	check(album.marks("twins")==[5,4,6] and album.marks("portraits").size()==6,"persisten aciertos por dibujo y retrato")
