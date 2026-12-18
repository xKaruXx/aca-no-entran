extends SceneTree
## Se ejecuta con --main-pack para comprobar los recursos que recibe el jugador.
## Las pruebas usan un perfil temporal y no graban una partida.
var failures := 0
var checks := 0
var render := OS.get_environment("VISTA_LIGERA") == "1"


func _initialize() -> void:
	call_deferred("verify")


func test(is_ok: bool, what: String) -> void:
	checks += 1
	if not is_ok:
		print("FAIL ",what)
		failures += 1


func get_tex(file: String) -> Texture2D:
	var packed = load("res://assets/models/"+file+".glb")
	if not packed:
		return null
	var actor = packed.instantiate()
	var tex: Texture2D
	for piece in actor.find_children("*", "MeshInstance3D",true,false):
		for k in piece.mesh.get_surface_count():
			var mat = piece.mesh.surface_get_material(k)
			if mat is BaseMaterial3D and mat.albedo_texture != null:
				tex = mat.albedo_texture
	actor.free()
	if tex:
		print("ATLAS ",file, " ",tex.resource_path, " ",tex.get_size())
	return tex


# Comprobar la tabla contra los esqueletos del paquete que se va a jugar.
# Una reexportación de Blender puede cambiar los nombres de las articulaciones.
func verify_gloves() -> void:
	var resource := load("res://assets/models/characters/guantes.res")
	var profiles: Dictionary = resource.get_meta("models",{}) if resource else {}
	test(profiles.size()>=7, "perfiles de guantes de los siete ladrones")
	for id in profiles:
		var scene := load("res://assets/models/characters/"+id+".glb") as PackedScene
		test(scene!=null,"modelo para "+id)
		if not scene:
			continue
		var actor := scene.instantiate()
		var skeleton := actor.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		for side in ["Left","Right"]:
			var data: Dictionary = profiles[id].get(side,{})
			var glove = load("res://scripts/characters/glove_surface.gd").new()
			test(not data.is_empty() and not data.points.is_empty() and glove.bind_to(skeleton,data),
					"guante "+id+" "+side)
		actor.free()


func verify() -> void:
	seed(15)
	var state = root.get_node("GameState")
	var sounds = root.get_node("Sfx")
	for id in sounds.BANK.CLIPS:
		var clip: AudioStream = sounds.clip(id)
		test(clip != null and clip.get_length()>0.,"audio exportado "+id)
	test(sounds.clip("rain").loop,"bucle de lluvia en el paquete")
	var motor := sounds.clip("rc_motor") as AudioStreamWAV
	test(motor!=null and motor.loop_mode==AudioStreamWAV.LOOP_FORWARD,"bucle del auto en el paquete")
	var loc = root.get_node("LocalizationManager")
	var config = root.get_node("ConfigLoader")
	var bus = root.get_node("EventBus")
	var input = root.get_node("InputRouter")
	state.progress_file = ""
	test(config.is_valid, "config")
	test(loc.is_ready and loc.supported_locales.size()==6, "localization")
	var initial = TranslationServer.get_locale()
	for code in loc.supported_locales:
		TranslationServer.set_locale(code)
		test(tr("GAME_TITLE")!="GAME_TITLE" and tr("DIFF_EASY")!="DIFF_EASY",code)
		test(tr("RC_ARM")!="RC_ARM" and tr("TWINS_LENSES")!="TWINS_LENSES","auto y muestras "+code)
	TranslationServer.set_locale(initial)
	verify_gloves()
	var dog = get_tex("faces/tiimo")
	var pencil = get_tex("props/maximo_pencil")
	var maxi = get_tex("characters/maximo")
	test(dog != null and dog.get_width()>=2048, "Tiimo")
	test(maxi != null and maxi.get_width()>=2048, "Maximo")
	test(pencil != null and pencil == maxi, "Atlas del lápiz")
	test(not root.has_node("_mcp_game_helper"), "sin herramientas del editor")
	test(not ResourceLoader.exists("res://assets/models/characters/tiimo.glb"), "sin Tiimo duplicado")
	test(not ResourceLoader.exists("res://scenes/tests/house_check.tscn"), "sin escenas de prueba")
	for model in ["constantino", "mama", "papa", "ladron_novato_1", "ladron_novato_2",
			"ladron_fuerte_1", "ladron_salame_1", "ladron_acrobata", "ladron_cerebro", "ladron_jefe"]:
		test(get_tex("characters/"+model)!=null,model)
	config.game_config.tutorial.enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 9: await process_frame
	var waves = main.get_node("WaveDirector")
	for mode in ["1p", "2p_local"]:
		input.set_coop_mode(mode)
		for act in range(1,7):
			state.unlocked_act = 6
			state.act = act
			bus.start_game_requested.emit()
			for i in 6: await process_frame
			test(state.act == act and state.phase == state.PHASE_PREP, "preparación %d"%act)
			test(waves.house.rooms.size()==[2,6,9,15,18,21][act-1], "habitaciones %d"%act)
			test(waves.house.gateways.size()==mini(2*act,11), "accesos %d"%act)
			test(state.total_thieves == act+1, "ladrones %d"%act)
			test(get_node_count_in_group("shadow_controls")== (2 if act==6 else 0), "puestos de la sombra %d"%act)
			test(get_node_count_in_group("rc_station")==int(act>=5),"emisora por acto %d"%act)
			if act>=5:
				var radio = get_first_node_in_group("rc_station")
				test(radio and not radio.armed and radio.car.shots==3 and waves.house.items.has(9),"auto, espuma y botín independientes")
			if act==6:
				var shadow = get_first_node_in_group("father_shadow")
				test(shadow != null and shadow.next_post() == shadow.rack and not shadow.art.visible, "proyector listo")
			print("INICIO ",mode, " ",act, " ",waves.house.rooms.size(), " espacios")
			if render and (act == 1 or act == 6):
				bus.power_restored_changed.emit(true)
				for i in 10:await RenderingServer.frame_post_draw
				var img = root.get_texture().get_image()
				img.save_png(OS.get_environment("APPDATA").path_join(mode+str(act)+".png"))
				print("RENDER ",mode, " ",act,
						" TEXTURAS ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
						" BUFFERS ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
						" DRAWS ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	main.queue_free()
	for i in 5: await process_frame
	print("CHECKS ",checks, " ERRORS ",failures)
	quit(0 if failures == 0 else 1)
