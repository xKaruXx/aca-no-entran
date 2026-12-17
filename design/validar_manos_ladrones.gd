extends SceneTree
## Desde la raíz del repo, indicar la ruta absoluta de este script.
## godot --headless --fixed-fps 60 --path game --script <ruta>/design/validar_manos_ladrones.gd
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(170416)
	# Cargar la prueba una vez inicializados los autoload del proyecto.
	var path: String = get_script().resource_path.get_base_dir().path_join("medir_manos_ladrones.gd")
	var script := load(path) as GDScript
	if not script or not script.can_instantiate():
		quit(1)
		return
	root.add_child(script.new())
