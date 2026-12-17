extends SceneTree
## Godot --main-pack juego.pck --audio-driver Dummy --fixed-fps 60 --script <ruta>/design/validar_descarga.gd
## La cámara de control mide en píxeles el quad tras aplicar el shader de la cara.
const MODELS := ["chorro_novato","chorro_novato","chorro_fiambre","chorro_fuerte","chorro_acrobata","chorro_cerebro","chorro_jefe"]
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",label)


func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("La prueba de escala requiere render activo")
		quit(1)
		return
	root.get_node("GameState").progress_file = ""
	root.get_node("ConfigLoader").game_config.tutorial.enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.get_node("WaveDirector").set_process(false)
	root.get_node("EventBus").start_game_requested.emit()
	var view := SubViewport.new()
	view.size = Vector2i(256,256)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var eye := Camera3D.new()
	view.add_child(eye)
	eye.set_orthogonal(1.,.05,10.)
	eye.position.z = 3.
	var probe := MeshInstance3D.new()
	view.add_child(probe)
	var scene = load("res://scenes/enemies/thief_novato.tscn")
	var puddle = load("res://scripts/traps/rain_puddle.gd")
	for i in MODELS.size():
		var thief = scene.instantiate()
		thief.enemy_id = MODELS[i]
		thief.model_variant_index = i%2
		main.get_node("EnemiesContainer").add_child(thief)
		var route: Array[Vector3] = []
		thief.setup_route(Vector3.ZERO,route,Vector3.ZERO,28.)
		thief.global_position = Vector3(-2.5,0,-3.65)
		thief.current_moral = 150.
		var id: String = thief._face.id
		var previous = thief._face.skin.material_override
		thief.apply_trap_hit("chispa",puddle.HIT,thief.global_position)
		for j in 16:
			await physics_frame
		var shock = thief._shock
		check(shock and shock.visible and shock._count>=40,"pose completa "+id)
		if shock:
			var skull: MeshInstance3D = shock._skull
			probe.mesh = skull.mesh
			probe.basis = skull.global_basis
			for j in 3:
				await RenderingServer.frame_post_draw
			var pixels := view.get_texture().get_image().get_used_rect().size
			var span: float = 2.*thief.Motion.HEAD_RADIUS[id]*thief._skeleton.global_basis.x.length()*view.size.x
			print("CALAVERA ",id," textura ",pixels," cara ",snappedf(span,.1))
			check(pixels.x>=span*.85 and pixels.x<=span*1.12,"ancho acorde al rostro "+id)
			check(pixels.y>=span*.95 and pixels.y<=span*1.32,"alto acorde al rostro "+id)
			check(thief._face.skin.material_override!=previous,"silueta "+id)
		for j in 100:
			await physics_frame
		check(not thief._shock and thief._face.skin.material_override==previous,"restaurar piel "+id)
		thief.queue_free()
		await physics_frame
	main.queue_free()
	view.queue_free()
	for j in 6:
		await process_frame
	print("CHECKS ",checks," ERRORS ",failures)
	quit(failures)
