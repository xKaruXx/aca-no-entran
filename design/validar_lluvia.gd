extends SceneTree
## godot --path game --audio-driver Dummy --script "$PWD/design/validar_lluvia.gd"
## Con --headless se comprueban sólo los volúmenes de emisión y los techos.
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)


func run() -> void:
	var state = root.get_node("GameState")
	state.act = 6
	var storm = load("res://scripts/world/night_storm.gd").new()
	root.add_child(storm)
	storm.set_process(false)
	storm.hide()
	for i in 4:
		await process_frame
	var roofs: PackedVector4Array = storm._rain.get_shader_parameter("shelter")
	var count: int = storm._rain.get_shader_parameter("shelter_count")
	var emitters: Array[Rect2] = []
	for child in storm.get_children():
		if child is MultiMeshInstance3D and child.material_override == storm._rain:
			var box: AABB = child.multimesh.custom_aabb
			emitters.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	check(emitters.size() == 3, "calle, patio y galería")
	for room in state.plan.rooms:
		if room.floor != 0:
			continue
		var area := Rect2(room.x, room.z, room.width, room.depth)
		var exterior: bool = room.id in ["patio", "lateral"]
		var covered := false
		for i in count:
			var span := roofs[i]
			var rect := Rect2(span.x, span.y, span.z - span.x, span.w - span.y)
			covered = covered or (rect.has_point(area.get_center()) if exterior else rect.encloses(area))
		check(covered != exterior, "techo de " + room.id)
		if not exterior:
			for emitter in emitters:
				check(not emitter.intersects(area), "viento fuera de " + room.id)
	if DisplayServer.get_name() != "headless":
		await render_probe(storm._rain)
	storm.queue_free()
	for i in 10:
		await process_frame
	print("CHECKS ", checks, " ERRORS ", failures)
	quit(failures)


func render_probe(material: ShaderMaterial) -> void:
	# Una gota a media altura. El fondo transparente permite comprobar el
	# recorte del shader con píxeles reales, sin usar el color de la escena.
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(256, 256)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.current = true
	var drop := MultiMeshInstance3D.new()
	drop.material_override = material
	drop.multimesh = MultiMesh.new()
	drop.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	drop.multimesh.use_custom_data = true
	drop.multimesh.mesh = QuadMesh.new()
	drop.multimesh.instance_count = 1
	drop.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	drop.multimesh.set_instance_custom_data(0, Color(.5, 1., 1.))
	drop.extra_cull_margin = 8.
	view.add_child(drop)
	material.set_shader_parameter("weather", Vector3.ZERO)
	for test in [["cocina", 7., 18., false], ["garaje", 14., 8., false],
			["patio", 7., 23., true], ["galería", 14., 14., true],
			["calle", 0., -10., true], ["perspectiva", 7., 18., true], ["seco", 7., 23., false]]:
		material.set_shader_parameter("rainfall", 0. if test[0] == "seco" else 1.)
		if test[0] == "perspectiva":
			camera.set_perspective(6., .05, 24.)
		else:
			camera.set_orthogonal(1., .05, 24.)
		drop.position = Vector3(test[1], 0., test[2])
		var target := drop.position + Vector3.UP * 3.75
		camera.look_at_from_position(target + Vector3.ONE * 6., target)
		for i in 4:
			await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		check(image.get_used_rect().has_area() == test[3], "proyección " + test[0])
	view.free()
