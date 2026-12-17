extends Node
## Godot --headless --path game --max-fps 60 res://scenes/tests/slots_check.tscn
## Prueba del almacenamiento sin HUD y con una ruta temporal exclusiva.

var checks := 0
var errors := 0
var base := ""
var snapshots := {}
const DIFFICULTIES := ["chorros_novatos","banda_del_barrio","los_pesados","caos_total"]


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",label)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	var marker := FileAccess.create_temp(FileAccess.READ_WRITE,"aca-slots-","tmp")
	if not marker:
		push_error("No se pudo aislar la prueba de partidas.")
		get_tree().quit(1)
		return
	base = marker.get_path_absolute()+".cfg"
	var paths := [base,base+".selected"]
	for slot in range(2,5):
		paths.append(base.get_basename()+"_%d.cfg"%slot)
	for path: String in paths:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path+".tmp"):
			push_error("La ruta de prueba no está libre.")
			get_tree().quit(1)
			return
	_reopen()
	_check_empty()
	_check_legacy()
	for slot in range(2,5):
		_create_slot(slot)
	_check_switching()
	_check_replacement()
	_check_invalid("version",GameState.SAVE_VERSION+1)
	_check_invalid("version",0)
	_check_invalid("exp","dañado")
	_check_invalid("unlocked",false)
	_check_invalid("unlocked",null)
	GameState.progress_file = ""
	for path: String in paths:
		for suffix: String in ["",".tmp"]:
			if FileAccess.file_exists(path+suffix):
				check(DirAccess.remove_absolute(path+suffix)==OK,"borrar el archivo temporal")
	marker.close()
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)


func _reopen() -> void:
	GameState.progress_file = ""
	GameState.progress_file = base


func _snapshot() -> Dictionary:
	return {
		"act":GameState.unlocked_act,"xp":GameState.session_exp,
		"difficulty":GameState.selected_difficulty,"notebook":ProgressionManager.notebook_data(),
		"tutorial":ConfigLoader.game_config.tutorial.enabled,"done":GameState.tutorial_completed_once,
		"bond":GameState.tiimo_bond_points,"level":GameState.tiimo_bond_level,
		"polea":GameState.knows_bucket_control
	}


func _check_empty() -> void:
	check(GameState.SLOT_COUNT==4 and GameState.active_slot==1 and not GameState.has_campaign,"cuatro espacios sin partidas")
	for slot in range(1,5):
		var info := GameState.slot_summary(slot)
		check(info.valid and not info.occupied,"espacio vacío %d"%slot)
	check(not GameState.select_slot(0) and not GameState.select_slot(5),"índices fuera del menú")
	check(not GameState.slot_summary(0).valid and not GameState.slot_summary(5).valid,"ignorar resúmenes fuera de rango")
	GameState.in_prologue = true
	check(not GameState.select_slot(2),"no cambiar en prólogo")
	GameState.in_prologue = false
	GameState.set_notebook_open(true)
	check(not GameState.select_slot(2),"no cambiar con el cuaderno abierto")
	GameState.set_notebook_open(false)
	GameState.set_phase(GameState.PHASE_PREP)
	check(not GameState.select_slot(2),"no cambiar en pleno acto")
	GameState.set_phase(GameState.PHASE_MENU)
	check(not FileAccess.file_exists(base+".selected") and not GameState.slot_summary(2).occupied,"intentos sin escrituras")
	var selected := ConfigFile.new()
	for value in [3,9,"2"]:
		selected.set_value("menu","slot",value)
		check(selected.save(base+".selected")==OK,"preparar selección inválida")
		_reopen()
		check(GameState.active_slot==1,"ignorar selección inválida o sin archivo")


func _check_legacy() -> void:
	var old := ConfigFile.new()
	old.set_value("campaign","unlocked",4)
	check(old.save(base)==OK,"guardar formato original")
	_reopen()
	check(GameState.progress_file==base and GameState.has_campaign,"archivo original en el espacio uno")
	check(GameState.select_slot(1) and GameState.act==4 and GameState.session_exp==0,"continuar formato original")
	check(GameState.tiimo_bond_level==2 and ProgressionManager.get_available_points("maximo")==2,"recuperar hitos originales")
	check(not GameState.knows_bucket_control,"partida anterior al manual")
	snapshots[1] = _snapshot()


func _create_slot(slot: int) -> void:
	check(GameState.select_slot(slot),"crear partida %d"%slot)
	check(GameState.active_slot==slot and GameState.act==1 and GameState.session_exp==0 and
		not GameState.tutorial_completed_once and ProgressionManager.get_spent_points("maximo")==0,"cuaderno nuevo %d"%slot)
	GameState.set_difficulty(DIFFICULTIES[slot-1])
	ConfigLoader.game_config.tutorial.enabled = slot!=4
	GameState.tutorial_completed_once = slot==3
	GameState.add_raw_exp(1200+slot*150,"slots_check")
	GameState.add_tiimo_bond(10*slot)
	match slot:
		2: check(ProgressionManager.learn_jump("maximo"),"salto en la segunda")
		3: check(ProgressionManager.upgrade_attribute("tiimo","mordida"),"atributo en la tercera")
		4: check(ProgressionManager.unlock_branch_tier("constantino","b",1),"habilidad en la cuarta")
	# Sólo el autoload de estado, sin escena de juego ni temporizadores.
	for act in range(1,slot):
		GameState.act = act
		GameState.reset_for_act1()
		if act == 3:
			check(GameState.learn_bucket_control() and not GameState.learn_bucket_control(),"lectura única en la cuarta partida")
		GameState.finish_act(true,"slots_check")
	GameState.reset_for_act1(true)
	check(GameState.save_campaign() and GameState.unlocked_act==slot,"guardar nivel %d"%slot)
	snapshots[slot] = _snapshot()


func _check_switching() -> void:
	_reopen()
	check(GameState.active_slot==4 and _snapshot()==snapshots[4],"última partida al volver a abrir")
	var hashes := {}
	for slot in range(1,5):
		var path := GameState.slot_file(slot)
		var expected: Dictionary = snapshots[slot]
		var info := GameState.slot_summary(slot)
		hashes[slot] = FileAccess.get_sha256(path)
		check(not hashes[slot].is_empty() and info.valid and info.occupied and not info.date.is_empty(),"archivo y fecha %d"%slot)
		check(info.act==expected.act and info.difficulty==expected.difficulty and info.xp==expected.xp,"resumen %d"%slot)
		check(GameState.select_slot(slot) and GameState.progress_file==path and GameState.act==expected.act,"selección %d"%slot)
		check(GameState.selected_difficulty==info.difficulty,"la dificultad coincide con el resumen %d"%slot)
		check(_snapshot()==expected,"restaurar EXP, dificultad, tutorial, vínculo y habilidades %d"%slot)
		_reopen()
		check(GameState.active_slot==slot and _snapshot()==expected,"persistir selección %d"%slot)
	for slot in hashes:
		check(FileAccess.get_sha256(GameState.slot_file(slot))==hashes[slot],"consultar sin reescribir %d"%slot)


func _check_replacement() -> void:
	var untouched := {}
	for slot in [1,2,4]:
		untouched[slot] = FileAccess.get_sha256(GameState.slot_file(slot))
	check(GameState.select_slot(3,true),"reemplazar sólo la tercera partida")
	_reopen()
	check(GameState.active_slot==3 and GameState.unlocked_act==1 and GameState.session_exp==0,"reemplazo y selección en disco")
	check(not GameState.tutorial_completed_once and GameState.tiimo_bond_points==0 and
		ProgressionManager.get_attribute_level("tiimo","mordida")==0,"limpiar tutorial, vínculo y habilidades")
	for slot in untouched:
		check(FileAccess.get_sha256(GameState.slot_file(slot))==untouched[slot],"reemplazar sin alterar %d"%slot)


func _check_invalid(key: String, value: Variant) -> void:
	# El archivo dañado era la última partida seleccionada antes de cerrar.
	check(GameState.select_slot(4),"selección previa a daño de "+key)
	var path := GameState.slot_file(4)
	var backup := FileAccess.get_file_as_bytes(path)
	var invalid := ConfigFile.new()
	check(invalid.load(path)==OK,"leer partida a dañar")
	# El caso null elimina la clave del archivo, como en una escritura truncada.
	invalid.set_value("campaign",key,value)
	check(invalid.save(path)==OK,"preparar daño de "+key)
	var digest := FileAccess.get_sha256(path)
	_reopen()
	var info := GameState.slot_summary(4)
	check(info.occupied and not info.valid,"distinguir archivo inválido de espacio libre "+key)
	if GameState.active_slot==4:
		check(GameState.save_problem and not GameState.save_campaign(),"proteger el último archivo dañado "+key)
		check(not GameState.start_new_campaign(),"no reemplazar desde acceso directo "+key)
	check(FileAccess.get_sha256(path)==digest,"preservar datos al reiniciar "+key)
	check(GameState.select_slot(2) and _snapshot()==snapshots[2],"poder abrir otra partida sana")
	check(not GameState.select_slot(4) and not GameState.select_slot(4,true),"bloquear carga y reemplazo "+key)
	check(GameState.active_slot==2 and _snapshot()==snapshots[2],"intento fallido conserva la partida activa")
	_reopen()
	check(GameState.active_slot==2 and FileAccess.get_sha256(path)==digest,"no cambiar selección ni datos ante fallo "+key)
	var restore := FileAccess.open(path,FileAccess.WRITE)
	restore.store_buffer(backup)
	restore.close()
