@tool
extends EditorScenePostImport
## Solo para vestuario.glb. Los accesorios guardan el color en COLOR_0.
func _post_import(scene: Node) -> Object:
	for obj in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = obj.mesh
		for part in mesh.get_surface_count():
			var paint := mesh.surface_get_material(part) as StandardMaterial3D
			if paint and paint.resource_name == "Gouache":
				paint.vertex_color_use_as_albedo = true
	return scene
