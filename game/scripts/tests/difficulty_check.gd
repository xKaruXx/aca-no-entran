extends Node
## Contratos del menú y de cada dificultad. Las defensas completas están en live_run.
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",GameState.selected_difficulty," ",GameState.act," ",label)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var director = main.get_node("WaveDirector")
	var enemy: ThiefNovato = preload("res://scenes/enemies/thief_novato.tscn").instantiate()
	add_child(enemy)
	var cfg := ConfigLoader.get_enemy_config(enemy.enemy_id)
	var levels := ConfigLoader.get_difficulty_keys()
	check(levels.size()==4,"cuatro dificultades")
	for level in levels:
		var diff := ConfigLoader.get_difficulty(level)
		for act in range(1,7):
			GameState.act = act
			InputRouter.set_coop_mode(InputRouter.MODE_2P_LOCAL)
			GameState.set_difficulty(level)
			enemy._load_stats(cfg)
			var base := float(diff.prep_seconds)+10.*(act-1)
			var window := enemy._qte_sweet_max-enemy._qte_sweet_min
			var immunity := enemy._escape_immunity_seconds
			var roster := GameState.wave_roster()
			var limit := GameState.theft_limit()
			check(director._prep_duration == base and director._rescue_seconds == 28.,"2P preparación y rescate")
			check(roster.size()==act+1 and (act!=1 or roster==["chorro_novato","chorro_novato"]),"reparto por acto")
			check(is_equal_approx(window,.40 if level=="chorros_novatos" else .28),"ventana 2P")
			InputRouter.set_coop_mode(InputRouter.MODE_1P)
			director._refresh_difficulty_numbers()
			enemy._load_stats(cfg)
			check(director._prep_duration == roundf(base*1.1) and director._rescue_seconds==32.,"1P preparación y rescate")
			check(is_equal_approx(enemy._qte_sweet_max-enemy._qte_sweet_min,window+.05),"ventana 1P")
			check(is_equal_approx(enemy._escape_immunity_seconds,immunity+.55),"margen tras soltarse")
			check(GameState.wave_roster()==roster and GameState.theft_limit()==limit,"misma amenaza y objetivo")
			print(level," ",act," 2P ",base," 1P ",director._prep_duration," límite ",limit)
	enemy.queue_free()
	main.queue_free()
	await get_tree().create_timer(.15).timeout
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)
