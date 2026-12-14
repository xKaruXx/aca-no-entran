extends SceneTree
## Ejecutar en el proyecto de efectos con EffekseerForGodot4 y 60 FPS fijos.
## ANE_DEMO indica la carpeta de salida. La cuadrícula se lee en trap_burst.gdshader.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := OS.get_environment("ANE_DEMO")
	if path.is_empty() or not DirAccess.dir_exists_absolute(path) or not ClassDB.class_exists("EffekseerEmitter3D"):
		push_error("Indicá una carpeta de salida existente e instalá EffekseerForGodot4 en el laboratorio.")
		quit(1)
		return
	root.transparent_bg = true
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.8
	root.add_child(camera)
	for id in ["harina","alarma","bolitas","detergente","red","bloques","silla","alfombra","pelota"]:
		camera.position = Vector3(0.,1. if id=="harina" else .36,10.)
		var fx = ClassDB.instantiate("EffekseerEmitter3D")
		fx.effect = load("res://"+id+".efkefc")
		fx.autoplay = false
		root.add_child(fx)
		for i in 6:
			await RenderingServer.frame_post_draw
		fx.play()
		var sheet := Image.create(1536,1536,false,Image.FORMAT_RGBA8)
		for frame in 36:
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			im.resize(256,256,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im,Rect2i(0,0,256,256),Vector2i((frame%6)*256,int(frame/6)*256))
		fx.queue_free()
		if sheet.get_used_rect().size.x < 256 or sheet.save_png(path.path_join(id+".png")) != OK:
			push_error("No se generó el atlas de "+id)
			quit(1)
			return
		print("Atlas guardado ",id)
	quit()
