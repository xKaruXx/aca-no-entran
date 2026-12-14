@tool
extends Node3D
const HOME_ART := preload("res://scripts/world/home_furniture.gd")
## Decora proceduralmente el escenario del Acto 1 con materiales cel-shaded y mobiliario estilizado manteniendo intactas colisiones e interactuables.

const ART_CONFIG_PATH: String = "res://config/art_style_config.json"

const SHADER_WOOD_FLOOR: Shader = preload("res://shaders/stylized_wood_floor.gdshader")
const SHADER_PLASTER_WALL: Shader = preload("res://shaders/stylized_plaster_wall.gdshader")
const SHADER_BRICK_EXT: Shader = preload("res://shaders/stylized_brick_exterior.gdshader")
const SHADER_RUG: Shader = preload("res://shaders/stylized_rug.gdshader")
const SHADER_TOON_PROP: Shader = preload("res://shaders/stylized_toon_prop.gdshader")
const SHADER_LAWN: Shader = preload("res://shaders/stylized_lawn.gdshader")

var _cfg: Dictionary = {}
var _palette: Dictionary = {}
var _shader_params: Dictionary = {}
var _lamps_cfg: Dictionary = {}
var _mat_cache: Dictionary = {}
var _cushion_meshes: Dictionary[Vector3, ArrayMesh] = {}
var _lamp_lights: Array[OmniLight3D] = []
var _lamp_shade_mats: Array[ShaderMaterial] = []
var _curtain: MeshInstance3D
var _pendant: Node3D
var _pane: Node3D
var _door: Node3D
var _draft := 0.
var _gust := 0.
var _angle := 0.
var _angular_speed := 0.
var _opening := 0.


func _ready() -> void:
	_load_art_config()
	if _cfg.is_empty():
		return

	_build_stylized_scene()

	if not Engine.is_editor_hint() and EventBus != null:
		if not EventBus.power_restored_changed.is_connected(_on_power_restored_changed):
			EventBus.power_restored_changed.connect(_on_power_restored_changed)
		var initial_power: bool = GameState != null and GameState.phase == GameState.PHASE_CLEANUP
		_set_lamps_enabled(initial_power)
	else:
		_set_lamps_enabled(Engine.is_editor_hint())


func _load_art_config() -> void:
	if not Engine.is_editor_hint() and ConfigLoader != null and ConfigLoader.is_valid:
		_cfg = ConfigLoader.get_art_style_config()
	else:
		if not FileAccess.file_exists(ART_CONFIG_PATH):
			return
		var raw: String = FileAccess.get_file_as_string(ART_CONFIG_PATH)
		var parser: JSON = JSON.new()
		if parser.parse(raw) == OK and parser.data is Dictionary:
			_cfg = parser.data

	_palette = _cfg.get("palette", {})
	_shader_params = _cfg.get("shader_params", {})
	_lamps_cfg = _cfg.get("interior_lamps", {})
	_mat_cache.clear()


func _col(key: String, fallback: String = "#cccccc") -> Color:
	return Color(str(_palette.get(key, fallback)))


func _param(key: String, fallback: float) -> float:
	return float(_shader_params.get(key, fallback))


func _make_prop_mat(color_val: Color, roughness_val: float = 0.78, variation: float = 0.04, emission_strength: float = 0.0, emission_col: Color = Color.WHITE, use_cache: bool = true) -> ShaderMaterial:
	var cache_key: String = "%s|%.2f|%.2f|%.2f" % [color_val.to_html(false), roughness_val, variation, emission_strength]
	if use_cache and emission_strength <= 0.001 and _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as ShaderMaterial

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER_TOON_PROP
	mat.set_shader_parameter("albedo_color", color_val)
	var finish := 0
	if color_val.to_html(false) in ["96643c", "563723", "6c4a32", "422b1e", "784435", "684036", "986448", "b97f50", "885037", "663e30", "734025", "b7896c", "9f6b4e", "824d38", "955734", "ac7343", "a66b4d"]:
		finish = 1
	elif color_val.to_html(false) in ["bbaa92", "c95d4a", "467380", "ddd4c2"]:
		finish = 2
	elif color_val.g > color_val.r * 1.13 and color_val.g > color_val.b:
		finish = 3
	mat.set_shader_parameter("finish", finish)
	mat.set_shader_parameter("roughness_val", roughness_val)
	mat.set_shader_parameter("variation_strength", variation)
	mat.set_shader_parameter("emission_color", emission_col)
	mat.set_shader_parameter("emission_strength", emission_strength)
	mat.set_shader_parameter("toon_bands", _param("toon_bands", 3.0))
	mat.set_shader_parameter("rim_strength", _param("rim_strength", 0.14))

	if use_cache and emission_strength <= 0.001:
		_mat_cache[cache_key] = mat
	return mat


func _make_wood_floor_mat() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER_WOOD_FLOOR
	mat.set_shader_parameter("color_a", _col("wood_plank_a", "#9e6f47"))
	mat.set_shader_parameter("color_b", _col("wood_plank_b", "#855a36"))
	mat.set_shader_parameter("grout_color", _col("wood_grout", "#4a311e"))
	mat.set_shader_parameter("plank_length", _param("plank_length", 1.6))
	mat.set_shader_parameter("plank_width", _param("plank_width", 0.26))
	mat.set_shader_parameter("toon_bands", _param("toon_bands", 3.0))
	mat.set_shader_parameter("rim_strength", _param("rim_strength", 0.14))
	return mat


func _make_plaster_wall_mat(wall_top_y: float = 3.2) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER_PLASTER_WALL
	mat.set_shader_parameter("wall_color", _col("wall_cream", "#e8dcc6"))
	mat.set_shader_parameter("baseboard_color", _col("wall_baseboard", "#6e4930"))
	mat.set_shader_parameter("trim_color", _col("wood_trim", "#d9cdb8"))
	mat.set_shader_parameter("baseboard_height", _param("baseboard_height", 0.24))
	mat.set_shader_parameter("wall_top_y", wall_top_y)
	mat.set_shader_parameter("toon_bands", _param("toon_bands", 3.0))
	mat.set_shader_parameter("rim_strength", _param("rim_strength", 0.10))
	return mat


func _make_brick_mat() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER_BRICK_EXT
	mat.set_shader_parameter("brick_a", _col("brick_a", "#8d4d3c"))
	mat.set_shader_parameter("brick_b", _col("brick_b", "#733c2e"))
	mat.set_shader_parameter("mortar_color", _col("brick_mortar", "#b8a998"))
	mat.set_shader_parameter("brick_width", _param("brick_width", 0.42))
	mat.set_shader_parameter("brick_height", _param("brick_height", 0.18))
	mat.set_shader_parameter("toon_bands", _param("toon_bands", 3.0))
	mat.set_shader_parameter("rim_strength", _param("rim_strength", 0.12))
	return mat


func _make_rug_mat(rug: MeshInstance3D) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER_RUG
	var size := rug.get_aabb().size
	mat.set_shader_parameter("rug_size", Vector2(size.x, size.z))
	mat.set_shader_parameter("rug_base", _col("rug_base", "#d8ccb4"))
	mat.set_shader_parameter("rug_border", _col("rug_border", "#9e8d74"))
	mat.set_shader_parameter("rug_accent", _col("wood_trim", "#d9cdb8"))
	mat.set_shader_parameter("border_width", _param("rug_border_width", 0.08))
	mat.set_shader_parameter("toon_bands", _param("toon_bands", 3.0))
	return mat


func _make_lawn_mat() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER_LAWN
	mat.set_shader_parameter("color_a", _col("lawn_a", "#25402a"))
	mat.set_shader_parameter("color_b", _col("lawn_b", "#1c3220"))
	mat.set_shader_parameter("toon_bands", _param("toon_bands", 3.0))
	return mat


func _clear_generated(root: Node) -> void:
	for child: Node in root.get_children():
		if child.name == "ArtDressing" or child.name == "StyledVisual":
			child.queue_free()
			root.remove_child(child)
		else:
			_clear_generated(child)


func _build_stylized_scene() -> void:
	_lamp_lights.clear()
	_lamp_shade_mats.clear()
	_clear_generated(self)

	_style_structure()
	_style_furniture()
	_style_pickups()
	_style_exterior()

	var dressing: Node3D = Node3D.new()
	dressing.name = "ArtDressing"
	add_child(dressing)
	_build_wall_art_and_plants(dressing)
	_build_lamps(dressing)
	if not Engine.is_editor_hint():
		var neighborhood := preload("res://scripts/world/neighborhood.gd").new()
		neighborhood.name = "Neighborhood"
		add_child(neighborhood)


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


## Redondea sólo el tapizado. La estructura y la colisión conservan sus medidas.
func _add_cushion(parent: Node3D, label: String, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> void:
	if not _cushion_meshes.has(size):
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		box.subdivide_width = 4
		box.subdivide_height = 4
		box.subdivide_depth = 4
		var arrays := box.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var radius := minf(0.075, size[size.min_axis_index()] * 0.42)
		var inner := size * 0.5 - Vector3.ONE * radius
		# Dos bandas por arista y un tramo plano en el centro de cada cara.
		for i in range(vertices.size()):
			var unit := vertices[i] * 2.0
			var normal := (unit - unit.clampf(-0.2, 0.2)).normalized()
			vertices[i] = unit.sign() * inner + normal * radius
			normals[i] = normal
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_cushion_meshes[size] = mesh
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = _cushion_meshes[size]
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)


func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, mat: Material, scale_v: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
	return mi


func _get_styled_container(parent: Node3D) -> Node3D:
	var existing: Node3D = parent.get_node_or_null("StyledVisual") as Node3D
	if existing != null:
		return existing
	var holder: Node3D = Node3D.new()
	holder.name = "StyledVisual"
	parent.add_child(holder)
	return holder


func _style_structure() -> void:
	var wood_floor_mat: ShaderMaterial = _make_wood_floor_mat()
	var plaster_mat: ShaderMaterial = _make_plaster_wall_mat(3.2)
	var divider_plaster_mat: ShaderMaterial = _make_plaster_wall_mat(2.8)
	var brick_mat: ShaderMaterial = _make_brick_mat()
	var trim_mat: ShaderMaterial = _make_prop_mat(_col("wood_trim", "#d9cdb8"), 0.72)
	var warm_wood_mat: ShaderMaterial = _make_prop_mat(_col("wood_warm", "#96643c"), 0.74)
	var dark_wood_mat: ShaderMaterial = _make_prop_mat(_col("wood_dark", "#563723"), 0.68)
	var cutaway_mat: ShaderMaterial = _make_prop_mat(_col("wall_cutaway_top", "#5a514c"), 0.85, 0.02)

	var floor_living: MeshInstance3D = get_node_or_null("Structure/FloorLiving/Mesh") as MeshInstance3D
	if floor_living != null:
		floor_living.material_override = wood_floor_mat
	var floor_dining: MeshInstance3D = get_node_or_null("Structure/FloorDining/Mesh") as MeshInstance3D
	if floor_dining != null:
		floor_dining.material_override = wood_floor_mat

	var front_porch: MeshInstance3D = get_node_or_null("Structure/FrontPorch/Mesh") as MeshInstance3D
	if front_porch != null:
		front_porch.material_override = _make_prop_mat(_col("sidewalk", "#7a7d82"), 0.86, 0.06)

	for wall_name: String in ["WallNorthLeft", "WallNorthCenter", "WallNorthRight", "WallWest"]:
		var wall_mesh: MeshInstance3D = get_node_or_null("Structure/%s/Mesh" % wall_name) as MeshInstance3D
		if wall_mesh != null:
			wall_mesh.material_override = plaster_mat

	var wall_n_left: Node3D = get_node_or_null("Structure/WallNorthLeft") as Node3D
	if wall_n_left != null:
		_add_box(_get_styled_container(wall_n_left), "ExtBrick", Vector3(2.8, 3.2, 0.05), Vector3(0.0, 0.0, -0.15), brick_mat)
		_add_box(_get_styled_container(wall_n_left), "TopCap", Vector3(2.8, 0.06, 0.27), Vector3(0.0, 1.62, -0.01), cutaway_mat)

	var wall_n_center: Node3D = get_node_or_null("Structure/WallNorthCenter") as Node3D
	if wall_n_center != null:
		_add_box(_get_styled_container(wall_n_center), "ExtBrick", Vector3(4.6, 3.2, 0.05), Vector3(0.0, 0.0, -0.15), brick_mat)
		_add_box(_get_styled_container(wall_n_center), "TopCap", Vector3(4.6, 0.06, 0.27), Vector3(0.0, 1.62, -0.01), cutaway_mat)

	var wall_n_right: Node3D = get_node_or_null("Structure/WallNorthRight") as Node3D
	if wall_n_right != null:
		_add_box(_get_styled_container(wall_n_right), "ExtBrick", Vector3(3.8, 3.2, 0.05), Vector3(0.0, 0.0, -0.15), brick_mat)
		_add_box(_get_styled_container(wall_n_right), "TopCap", Vector3(3.8, 0.06, 0.27), Vector3(0.0, 1.62, -0.01), cutaway_mat)

	var wall_west: Node3D = get_node_or_null("Structure/WallWest") as Node3D
	if wall_west != null:
		_add_box(_get_styled_container(wall_west), "ExtBrick", Vector3(0.05, 3.2, 12.25), Vector3(-0.15, 0.0, 0.0), brick_mat)
		_add_box(_get_styled_container(wall_west), "TopCap", Vector3(0.27, 0.06, 12.25), Vector3(-0.01, 1.62, 0.0), cutaway_mat)

	var div_n: Node3D = get_node_or_null("Structure/DividerNorth") as Node3D
	if div_n != null:
		var div_mesh: MeshInstance3D = div_n.get_node_or_null("Mesh") as MeshInstance3D
		if div_mesh != null:
			div_mesh.material_override = divider_plaster_mat
		var ds: Node3D = _get_styled_container(div_n)
		_add_box(ds, "TopCap", Vector3(0.26, 0.06, 2.8), Vector3(0.0, 1.42, 0.0), cutaway_mat)
		_add_box(ds, "ArchTrim", Vector3(0.28, 0.14, 0.08), Vector3(0.0, 1.05, 1.42), trim_mat)

	for cut_name: String in ["WallSouthCutaway", "WallEastCutaway", "DividerSouthCutaway"]:
		var cut_mesh: MeshInstance3D = get_node_or_null("Structure/%s/Mesh" % cut_name) as MeshInstance3D
		if cut_mesh != null:
			cut_mesh.material_override = cutaway_mat

	var wall_south: Node3D = get_node_or_null("Structure/WallSouthCutaway") as Node3D
	if wall_south != null:
		_add_box(_get_styled_container(wall_south), "SouthExtBrick", Vector3(16.25, 0.44, 0.05), Vector3(0.0, 0.225, 0.14), brick_mat)
	var wall_east: Node3D = get_node_or_null("Structure/WallEastCutaway") as Node3D
	if wall_east != null:
		_add_box(_get_styled_container(wall_east), "EastExtBrick", Vector3(0.05, 0.44, 12.25), Vector3(0.14, 0.225, 0.0), brick_mat)

	var front_door: Node3D = get_node_or_null("Structure/FrontDoor") as Node3D
	if front_door != null:
		var lintel: MeshInstance3D = front_door.get_node_or_null("DoorLintel") as MeshInstance3D
		if lintel != null:
			lintel.material_override = plaster_mat
		var d_holder: Node3D = _get_styled_container(front_door)
		HOME_ART.spawn(d_holder,"MarcoPuerta").scale = Vector3(.81,1.062,1.)
		_add_box(d_holder, "BrickLintel", Vector3(1.4, 0.9, 0.05), Vector3(0.0, 2.75, -0.15), brick_mat)
		_add_box(d_holder, "FrameLeft", Vector3(0.10, 2.30, 0.30), Vector3(-0.68, 1.15, 0.0), dark_wood_mat)
		_add_box(d_holder, "FrameRight", Vector3(0.10, 2.30, 0.30), Vector3(0.68, 1.15, 0.0), dark_wood_mat)
		_add_box(d_holder, "FrameTop", Vector3(1.48, 0.12, 0.30), Vector3(0.0, 2.28, 0.0), dark_wood_mat)
		# El piso físico del porche está a nivel de la entrada.
		_add_box(d_holder, "PorchStep", Vector3(1.5, 0.08, 0.75), Vector3(0.0, -0.037, -0.55), _make_prop_mat(_col("pathway_stone", "#8c857b"), 0.85))

		var door_leaf: MeshInstance3D = front_door.get_node_or_null("DoorLeaf") as MeshInstance3D
		if door_leaf != null:
			door_leaf.material_override = dark_wood_mat
			var leaf_styled: Node3D = _get_styled_container(door_leaf)
			HOME_ART.spawn(leaf_styled,"Puerta")

		var barricade_chair: Node3D = front_door.get_node_or_null("BarricadeChairVisual") as Node3D
		if barricade_chair != null:
			for old_n: String in ["Seat", "Back"]:
				var old_m: MeshInstance3D = barricade_chair.get_node_or_null(old_n) as MeshInstance3D
				if old_m != null:
					old_m.visible = false
			_build_chair_geometry(_get_styled_container(barricade_chair), warm_wood_mat, _make_prop_mat(_col("sofa_fabric", "#cdc3b0"), 0.90), 0.0)

	var bay_window: Node3D = get_node_or_null("Structure/FrontBayWindow") as Node3D
	if bay_window != null:
		var sill: MeshInstance3D = bay_window.get_node_or_null("Sill") as MeshInstance3D
		if sill != null:
			sill.material_override = plaster_mat
		var w_lintel: MeshInstance3D = bay_window.get_node_or_null("Lintel") as MeshInstance3D
		if w_lintel != null:
			w_lintel.material_override = plaster_mat
		var w_holder: Node3D = _get_styled_container(bay_window)
		_add_box(w_holder, "BrickSill", Vector3(3.4, 0.9, 0.05), Vector3(0.0, 0.45, -0.15), brick_mat)
		_add_box(w_holder, "BrickLintel", Vector3(3.4, 0.8, 0.05), Vector3(0.0, 2.8, -0.15), brick_mat)
		_add_box(w_holder, "SillShelf", Vector3(3.52, 0.08, 0.34), Vector3(0.0, 0.91, 0.02), warm_wood_mat)
		_add_box(w_holder, "FrameTop", Vector3(3.46, 0.10, 0.28), Vector3(0.0, 2.38, 0.0), trim_mat)
		_add_box(w_holder, "FrameLeft", Vector3(0.10, 1.54, 0.28), Vector3(-1.65, 1.65, 0.0), trim_mat)
		_add_box(w_holder, "FrameRight", Vector3(0.10, 1.54, 0.28), Vector3(1.65, 1.65, 0.0), trim_mat)
		for pane_name in ["Glass", "GlassRight"]:
			var pane := _get_styled_container(bay_window.get_node(pane_name))
			var side := 1.0 if pane_name == "Glass" else -1.0
			_add_box(pane, "Stile", Vector3(0.065, 1.48, 0.11), Vector3(side * 0.792, 0, 0), trim_mat)
			_add_box(pane, "Mullion", Vector3(0.045, 1.44, 0.09), Vector3.ZERO, trim_mat)
			for y: float in [-0.69, 0.23, 0.69]:
				_add_box(pane, "Rail", Vector3(1.64, 0.055, 0.10), Vector3(0, y, 0), trim_mat)
			_add_box(pane, "Handle", Vector3(0.046, 0.18, 0.055), Vector3(side * 0.76, -0.24, 0.08), dark_wood_mat)
		_curtain = HOME_ART.spawn(w_holder,"Cortinas")
		_curtain.extra_cull_margin = .43
		_pane = bay_window.get_node("Glass")
		_door = get_node("Structure/FrontDoor/DoorLeaf")


func _style_furniture() -> void:
	var warm_wood: ShaderMaterial = _make_prop_mat(_col("wood_warm", "#96643c"), 0.74)
	var sofa_fabric: ShaderMaterial = _make_prop_mat(_col("sofa_fabric", "#cdc3b0"), 0.90, 0.04)

	var rug: MeshInstance3D = get_node_or_null("Furniture/LivingRug") as MeshInstance3D
	if rug != null:
		var fabric := PlaneMesh.new()
		fabric.size = Vector2(4.4,3.6)
		fabric.subdivide_depth = 63
		fabric.subdivide_width = 34
		rug.mesh = fabric
		rug.extra_cull_margin = .27
		rug.material_override = _make_rug_mat(rug)

	var doormat: MeshInstance3D = get_node_or_null("Furniture/Doormat") as MeshInstance3D
	if doormat != null:
		var mat_door: ShaderMaterial = _make_rug_mat(doormat)
		mat_door.set_shader_parameter("rug_base", _col("wood_plank_a", "#9e6f47"))
		mat_door.set_shader_parameter("rug_border", _col("wood_grout", "#4a311e"))
		mat_door.set_shader_parameter("rug_accent", _col("wood_warm", "#96643c"))
		doormat.material_override = mat_door

	# BigSofa (-3.8, 0.45, 2.5): cushions facing north (-Z)
	var sofa: Node3D = get_node_or_null("Furniture/BigSofa") as Node3D
	if sofa != null:
		for old_part: String in ["Seat", "Backrest"]:
			var old_m: MeshInstance3D = sofa.get_node_or_null(old_part) as MeshInstance3D
			if old_m != null:
				old_m.visible = false
		var s_vis: Node3D = _get_styled_container(sofa)
		HOME_ART.spawn(s_vis,"Sofa",Vector3.DOWN*.45)

	# Armchair (-1.2, 0.375, 3.6)
	var armchair: Node3D = get_node_or_null("Furniture/Armchair") as Node3D
	if armchair != null:
		var a_old: MeshInstance3D = armchair.get_node_or_null("Mesh") as MeshInstance3D
		if a_old != null:
			a_old.visible = false
		var a_vis: Node3D = _get_styled_container(armchair)
		a_vis.rotation_degrees.y = 22.0
		HOME_ART.spawn(a_vis,"Butaca",Vector3.DOWN*.375)

	# Dejar libre el borde de la mesa para alcanzar las pilas.
	var coffee: Node3D = get_node_or_null("Furniture/CoffeeTable") as Node3D
	if coffee != null:
		var c_old: MeshInstance3D = coffee.get_node_or_null("Mesh") as MeshInstance3D
		if c_old != null:
			c_old.visible = false
		var c_vis: Node3D = _get_styled_container(coffee)
		HOME_ART.spawn(c_vis,"Ratona",Vector3.DOWN*.225)
		HOME_ART.spawn(c_vis,"Merienda",Vector3.UP*.225)

	var tv: Node3D = get_node("Furniture/TvStand")
	for piece in ["Cabinet","TvScreen","Console","BatteryRadio"]:
		tv.get_node(piece).hide()
	var console := HOME_ART.spawn(_get_styled_container(tv),"Televisor",Vector3.DOWN*.325)
	console.rotation.y = PI*.5
	var dial := HOME_ART.spawn(console,"DialRadio",Vector3(.511,.852,.269))
	if not Engine.is_editor_hint():
		tv.get_node("RadioInteractable").dial = dial
	tv.get_node("RadioLed").position = Vector3(.281,.56,-.637)
	var shelf: Node3D = get_node("Furniture/Bookshelf")
	shelf.get_node("Mesh").hide()
	var vis := _get_styled_container(shelf)
	var rack := HOME_ART.spawn(vis,"Biblioteca",Vector3.DOWN*.625)
	rack.rotation.y = PI*.5
	rack.scale = Vector3(1.056,.817,1.12)
	if not Engine.is_editor_hint():
		shelf.get_node("ContainerInteractable").bind_drawer(rack,HOME_ART.spawn(vis,"Repuestos"))
	_add_potted_plant(vis,"Pothos",Vector3(0,.724,.571),.486)
	var coat: Node3D = get_node("Furniture/CoatRack")
	coat.get_node("Mesh").hide()
	HOME_ART.spawn(_get_styled_container(coat),"Perchero",Vector3.DOWN*.9)

	# DiningTable (4.6, 0.39, 0.8)
	var dining_table: Node3D = get_node_or_null("Furniture/DiningTable") as Node3D
	if dining_table != null:
		var dt_old: MeshInstance3D = dining_table.get_node_or_null("Mesh") as MeshInstance3D
		if dt_old != null:
			dt_old.visible = false
		var dt_vis: Node3D = _get_styled_container(dining_table)
		HOME_ART.spawn(dt_vis,"Comedor",Vector3.DOWN*.39)
		HOME_ART.spawn(dt_vis,"VajillaMesa",Vector3.UP*.39)

	var chair_yaws: Dictionary = {
		"ChairNorth": 0.0,
		"ChairSouth": 180.0,
		"ChairWest": 90.0,
		"ChairEast": -90.0
	}
	for ch_name: String in chair_yaws.keys():
		var ch: Node3D = get_node_or_null("Furniture/%s" % ch_name) as Node3D
		if ch == null:
			continue
		var ch_old: MeshInstance3D = ch.get_node_or_null("Mesh") as MeshInstance3D
		if ch_old != null:
			ch_old.visible = false
		_build_chair_geometry(_get_styled_container(ch), warm_wood, sofa_fabric, float(chair_yaws[ch_name]))

	# El aparador deja libre la ruta de regreso junto al muro del garaje.
	var sideboard: Node3D = get_node_or_null("Furniture/Sideboard") as Node3D
	if sideboard != null:
		var sb_old: MeshInstance3D = sideboard.get_node_or_null("Mesh") as MeshInstance3D
		if sb_old != null:
			sb_old.visible = false
		var sb_vis: Node3D = _get_styled_container(sideboard)
		var cabinet := HOME_ART.spawn(sb_vis,"Aparador",Vector3.DOWN*.5)
		if not Engine.is_editor_hint():
			sideboard.get_node("ContainerInteractable").bind_drawer(cabinet,HOME_ART.spawn(sb_vis,"Repuestos"))

	# EmptyFlowerPot (4.6, 0.275, -4.8)
	var pot: Node3D = get_node_or_null("Furniture/EmptyFlowerPot") as Node3D
	if pot != null:
		pot.get_node("Mesh").hide()
		_add_potted_plant(_get_styled_container(pot),"Ficus",Vector3.DOWN*.275,1.09)


func _build_chair_geometry(parent: Node3D, _wood_mat: Material, _cushion_mat: Material, yaw_deg: float) -> void:
	parent.rotation_degrees.y = yaw_deg
	HOME_ART.spawn(parent,"Silla")


func _style_pickups() -> void:
	# Los interactuables conservan la visibilidad de su propio indicador.
	for node in get_node("Furniture").find_children("*Glow", "MeshInstance3D", true, false):
		if node.name not in ["SearchGlow", "Glow"] or not node.mesh is SphereMesh:
			continue
		var glint := ShaderMaterial.new()
		glint.shader = preload("res://shaders/pickup_glint.gdshader")
		if node.material_override is StandardMaterial3D:
			glint.set_shader_parameter("tint", node.material_override.albedo_color)
		var quad := QuadMesh.new()
		quad.size = Vector2(0.38, 0.38)
		node.mesh = quad
		node.material_override = glint
	for key in ["DadSlipper","DogBiscuitPlate","SchoolBackpack","RemoteBatteries"]:
		var original: MeshInstance3D = get_node("Furniture/"+key+"/Mesh")
		var model: String = {"DadSlipper":"Pantufla","DogBiscuitPlate":"Comedero","SchoolBackpack":"Mochila","RemoteBatteries":"Control"}[key]
		# El nodo original sigue controlando el brillo y la visibilidad al recogerlo.
		original.mesh = null
		original.material_override = null
		var at: Vector3 = {"DadSlipper":Vector3.DOWN*.05,"DogBiscuitPlate":Vector3.DOWN*.04,"SchoolBackpack":Vector3.UP*.019,"RemoteBatteries":Vector3.DOWN*.03}[key]
		var part := HOME_ART.spawn(_get_styled_container(original),model,at)
		if key == "SchoolBackpack":
			part.rotation.y = .39
		elif not Engine.is_editor_hint():
			var item := original.get_node("../BatteryInteractable" if key=="RemoteBatteries" else "../TiimoItemInteractable")
			item.pieces.build(part,item._max_uses)


func _style_exterior() -> void:
	var lawn_mesh: MeshInstance3D = get_node_or_null("Exterior/FrontLawn/Mesh") as MeshInstance3D
	if lawn_mesh != null:
		lawn_mesh.material_override = _make_lawn_mat()

	var sidewalk_mesh: MeshInstance3D = get_node_or_null("Exterior/Sidewalk/Mesh") as MeshInstance3D
	if sidewalk_mesh != null:
		sidewalk_mesh.material_override = _make_prop_mat(_col("sidewalk", "#7a7d82"), 0.88, 0.05)

	var curb_mesh: MeshInstance3D = get_node_or_null("Exterior/StreetCurb") as MeshInstance3D
	if curb_mesh != null:
		curb_mesh.material_override = _make_prop_mat(_col("pathway_stone", "#8c857b"), 0.86, 0.04)

	var asphalt_mesh: MeshInstance3D = get_node_or_null("Exterior/StreetAsphalt/Mesh") as MeshInstance3D
	if asphalt_mesh != null:
		asphalt_mesh.material_override = _make_prop_mat(_col("asphalt", "#262930"), 0.94, 0.05)

	for stripe_idx: int in range(1, 5):
		var stripe: MeshInstance3D = get_node_or_null("Exterior/RoadStripe%d" % stripe_idx) as MeshInstance3D
		if stripe != null:
			stripe.material_override = _make_prop_mat(Color("#b5a858"), 0.85, 0.02)

	var path_mesh: MeshInstance3D = get_node_or_null("Exterior/EntryPathway") as MeshInstance3D
	if path_mesh != null:
		path_mesh.material_override = _make_prop_mat(_col("pathway_stone", "#8c857b"), 0.86, 0.04)
		var p_vis: Node3D = _get_styled_container(path_mesh)
		var stone_mat: ShaderMaterial = _make_prop_mat(_col("rug_border", "#9e8d74"), 0.85, 0.05)
		for si: int in range(4):
			_add_box(p_vis, "SteppingStone_%d" % si, Vector3(1.42, 0.025, 0.62), Vector3(0.0, 0.015, -1.1 + float(si) * 0.72), stone_mat)

	var fence_post_mat: ShaderMaterial = _make_prop_mat(_col("wood_dark", "#563723"), 0.80, 0.04)

	_dress_horizontal_fence("Exterior/FenceWest", 2.2, 0.9, fence_post_mat)
	_dress_horizontal_fence("Exterior/FenceCenter", 3.8, 0.9, fence_post_mat)
	_dress_horizontal_fence("Exterior/FenceEast", 4.2, 0.9, fence_post_mat)
	_dress_side_fence("Exterior/SideFenceWest", 4.5, 1.1, fence_post_mat)
	_dress_side_fence("Exterior/SideFenceEast", 4.5, 1.1, fence_post_mat)

	# Las jardineras de la calle ya ocupan estos canteros.
	for bush in ["FrontBushLeft","FrontBushRight"]:
		var proxy := get_node_or_null("Exterior/"+bush) as MeshInstance3D
		if proxy:
			proxy.hide()

	var street_lamp: Node3D = get_node_or_null("Exterior/StreetLampOff") as Node3D
	if street_lamp != null:
		street_lamp.get_node("Pole").hide()
		street_lamp.get_node("Head").hide()
		var sl_vis := _get_styled_container(street_lamp)
		var lantern_shade_mat: ShaderMaterial = _make_prop_mat(_col("lamp_shade", "#f6e8c8"), 0.45, 0.02, 0.0, _col("lamp_glow", "#ffcf7a"), false)
		HOME_ART.lamp(sl_vis,"Farol",Vector3.ZERO,lantern_shade_mat)
		_lamp_shade_mats.append(lantern_shade_mat)

		var street_cfg: Dictionary = _lamps_cfg.get("street_lamp", {})
		var st_light: OmniLight3D = OmniLight3D.new()
		st_light.name = "StyledStreetOmni"
		st_light.position = Vector3(0.0, 3.22, -0.15)
		st_light.light_color = Color(str(street_cfg.get("color", "#ffd996")))
		st_light.light_energy = float(street_cfg.get("energy", 2.4))
		st_light.omni_range = float(street_cfg.get("range", 9.0))
		st_light.omni_attenuation = 1.4
		st_light.shadow_enabled = false
		sl_vis.add_child(st_light)
		_lamp_lights.append(st_light)


func _dress_horizontal_fence(path: String, length_x: float, height_y: float, post_mat: Material) -> void:
	var node: Node3D = get_node_or_null(path) as Node3D
	if node == null:
		return
	var old_mesh: MeshInstance3D = node.get_node_or_null("Mesh") as MeshInstance3D
	if old_mesh != null:
		old_mesh.visible = false
	var f_vis: Node3D = _get_styled_container(node)
	_add_box(f_vis, "RailTop", Vector3(length_x, 0.07, 0.08), Vector3(0.0, height_y * 0.24, 0.0), post_mat)
	_add_box(f_vis, "RailBot", Vector3(length_x, 0.07, 0.08), Vector3(0.0, -height_y * 0.24, 0.0), post_mat)
	var picket_count: int = maxi(4, int(round(length_x / 0.24)))
	var step: float = (length_x - 0.18) / float(maxi(1, picket_count - 1))
	for i: int in range(picket_count):
		var px: float = -0.5 * (length_x - 0.18) + float(i) * step
		var board := HOME_ART.spawn(f_vis,"Piquete",Vector3(px,0,.04))
		board.scale.y = height_y*(1.+.045*cos(TAU*i/(picket_count-1)))
	for post_x: float in [-length_x * 0.48, length_x * 0.48]:
		_add_box(f_vis, "Post_%.0f" % (post_x * 10.0), Vector3(0.13, height_y + 0.14, 0.13), Vector3(post_x, 0.06, 0.0), post_mat)


func _dress_side_fence(path: String, length_z: float, height_y: float, post_mat: Material) -> void:
	var node: Node3D = get_node_or_null(path) as Node3D
	if node == null:
		return
	var old_mesh: MeshInstance3D = node.get_node_or_null("Mesh") as MeshInstance3D
	if old_mesh != null:
		old_mesh.visible = false
	var f_vis: Node3D = _get_styled_container(node)
	_add_box(f_vis, "RailTop", Vector3(0.08, 0.08, length_z), Vector3(0.0, height_y * 0.25, 0.0), post_mat)
	_add_box(f_vis, "RailBot", Vector3(0.08, 0.08, length_z), Vector3(0.0, -height_y * 0.25, 0.0), post_mat)
	var picket_count: int = maxi(5, int(round(length_z / 0.26)))
	var step: float = (length_z - 0.18) / float(maxi(1, picket_count - 1))
	for i: int in range(picket_count):
		var pz: float = -0.5 * (length_z - 0.18) + float(i) * step
		var board := HOME_ART.spawn(f_vis,"Piquete",Vector3(.04,0,pz))
		board.rotation.y = PI*.5
		board.scale.y = height_y*(1.+.04*cos(2.*TAU*i/(picket_count-1)))
	for post_z: float in [-length_z * 0.47, 0.0, length_z * 0.47]:
		_add_box(f_vis, "Post_%.0f" % (post_z * 10.0), Vector3(0.14, height_y + 0.12, 0.14), Vector3(0.0, 0.05, post_z), post_mat)


func _build_wall_art_and_plants(dressing: Node3D) -> void:
	var dark_wood: ShaderMaterial = _make_prop_mat(_col("wood_dark", "#563723"), 0.70)
	var canvas_a: ShaderMaterial = _make_prop_mat(_col("sofa_cushion_b", "#467380"), 0.85, 0.06)
	var canvas_b: ShaderMaterial = _make_prop_mat(_col("sofa_cushion_a", "#c95d4a"), 0.85, 0.06)
	var canvas_c: ShaderMaterial = _make_prop_mat(_col("wood_trim", "#d9cdb8"), 0.85, 0.04)

	# Framed wall paintings on back/left walls
	_add_painting(dressing, "PaintingWestMain", Vector3(-7.85, 1.95, -0.6), Vector3(0.06, 0.76, 1.12), dark_wood, canvas_a)
	_add_painting(dressing, "PaintingWestSouth", Vector3(-7.85, 1.85, 2.2), Vector3(0.05, 0.56, 0.46), dark_wood, canvas_b)
	_add_painting(dressing, "PaintingNorthLiving", Vector3(-1.5, 1.90, -5.85), Vector3(1.10, 0.72, 0.06), dark_wood, canvas_c)
	_add_painting(dressing, "PaintingNorthDining", Vector3(6.1, 1.90, -5.85), Vector3(0.84, 0.62, 0.06), dark_wood, canvas_a)

	HOME_ART.spawn(dressing,"Llaves",Vector3(.79,1.38,-3.9)).rotation.y = -PI*.5

	# Indoor corner potted plants (clear of walkways)
	HOME_ART.spawn(dressing,"Zapatillas",Vector3(-5.82,.005,-5.51)).rotation.y = .57
	HOME_ART.spawn(dressing,"ColganteVerde",Vector3(4.93,1.58,-5.59))
	_add_potted_plant(dressing, "LivingCornerPlant", Vector3(-7.15, 0.0, 4.95), 1.0)
	_add_potted_plant(dressing, "DiningCornerPlant", Vector3(7.15, 0.0, 4.95), 0.92)

	# Macetas bajas junto a la pared, fuera del recorrido de las entradas.
	for pos: Vector3 in [Vector3(-1.5,0,-6.61),Vector3(5.8,0,-6.61)]:
		HOME_ART.spawn(dressing,"Ficus",pos).scale = Vector3.ONE*.69


func _add_painting(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, frame_mat: Material, canvas_mat: Material) -> void:
	var frame: MeshInstance3D = _add_box(parent, node_name, size, pos, frame_mat)
	var inner_size: Vector3 = Vector3(
		size.x + 0.01 if size.x <= 0.1 else size.x - 0.10,
		size.y - 0.10,
		size.z + 0.01 if size.z <= 0.1 else size.z - 0.10
	)
	var trim := HOME_ART.spawn(frame,"Marco")
	trim.scale = Vector3(maxf(size.x,size.z),size.y,1.)
	if size.x < .1:
		trim.rotation.y = PI*.5
	var painting := ShaderMaterial.new()
	painting.shader = preload("res://shaders/landscape.gdshader")
	painting.set_shader_parameter("variant", absf(pos.x+pos.z) * 0.17)
	_add_box(frame, "Canvas", inner_size, Vector3.ZERO, painting)


func _add_potted_plant(parent: Node3D, node_name: String, pos: Vector3, scale_factor: float) -> void:
	var plant := HOME_ART.spawn(parent,"Ficus",pos)
	plant.name = node_name
	plant.scale = Vector3.ONE * scale_factor
	plant.rotation.y = fmod(pos.z*1.68,TAU)


func _build_lamps(dressing: Node3D) -> void:
	var shade_base_col: Color = _col("lamp_shade", "#f6e8c8")
	var glow_col: Color = _col("lamp_glow", "#ffcf7a")

	# 1. Living Floor Lamp
	var floor_cfg: Dictionary = _lamps_cfg.get("living_floor_lamp", {})
	var fl_pos_arr: Array = floor_cfg.get("pos", [-7.1, 0.0, -2.5])
	var fl_pos: Vector3 = Vector3(float(fl_pos_arr[0]), float(fl_pos_arr[1]), float(fl_pos_arr[2]))
	var floor_lamp: Node3D = Node3D.new()
	floor_lamp.name = "LivingFloorLamp"
	floor_lamp.position = fl_pos
	dressing.add_child(floor_lamp)
	var fl_shade_mat: ShaderMaterial = _make_prop_mat(shade_base_col, 0.65, 0.02, 0.0, glow_col, false)
	HOME_ART.lamp(floor_lamp,"Lampara",Vector3.ZERO,fl_shade_mat)
	_lamp_shade_mats.append(fl_shade_mat)
	_lamp_lights.append(_create_lamp_omni(floor_lamp, Vector3(0.18, 1.58, 0.0), floor_cfg))

	# 2. Dining Pendant Lamp above DiningTable
	var din_cfg: Dictionary = _lamps_cfg.get("dining_pendant_lamp", {})
	var dn_pos_arr: Array = din_cfg.get("pos", [4.6, 2.55, 0.8])
	var dn_pos: Vector3 = Vector3(float(dn_pos_arr[0]), float(dn_pos_arr[1]), float(dn_pos_arr[2]))
	var pendant: Node3D = Node3D.new()
	pendant.name = "DiningPendantLamp"
	# Punto de suspensión real del cable. La pantalla y su luz comparten el giro.
	_pendant = Node3D.new()
	_pendant.name = "PendantHook"
	_pendant.position = dn_pos+Vector3.UP*1.29
	dressing.add_child(_pendant)
	pendant.position = Vector3.DOWN*1.29
	_pendant.add_child(pendant)
	var dn_shade_mat: ShaderMaterial = _make_prop_mat(shade_base_col, 0.60, 0.02, 0.0, glow_col, false)
	HOME_ART.lamp(pendant,"Colgante",Vector3.ZERO,dn_shade_mat)
	_lamp_shade_mats.append(dn_shade_mat)
	_lamp_lights.append(_create_lamp_omni(pendant, Vector3(0.0, -0.18, 0.0), din_cfg))

	# 3. Side Table Lamp near south-east Living corner
	var st_cfg: Dictionary = _lamps_cfg.get("side_table_lamp", {})
	var st_pos_arr: Array = st_cfg.get("pos", [-0.1, 0.58, 4.85])
	var st_pos: Vector3 = Vector3(float(st_pos_arr[0]), float(st_pos_arr[1]), float(st_pos_arr[2]))
	var side_lamp: Node3D = Node3D.new()
	side_lamp.name = "SideTableLamp"
	side_lamp.position = Vector3(st_pos.x, 0.0, st_pos.z)
	dressing.add_child(side_lamp)
	HOME_ART.spawn(side_lamp,"Pedestal").scale.y = st_pos.y/.582
	var st_shade_mat: ShaderMaterial = _make_prop_mat(shade_base_col, 0.65, 0.02, 0.0, glow_col, false)
	HOME_ART.lamp(side_lamp,"Velador",Vector3.UP*st_pos.y,st_shade_mat)
	_lamp_shade_mats.append(st_shade_mat)
	_lamp_lights.append(_create_lamp_omni(side_lamp, Vector3(0.0, st_pos.y + 0.32, 0.0), st_cfg))


func _create_lamp_omni(parent: Node3D, local_pos: Vector3, cfg: Dictionary) -> OmniLight3D:
	var omni: OmniLight3D = OmniLight3D.new()
	omni.name = "StyledLampOmni"
	omni.position = local_pos
	omni.light_color = Color(str(cfg.get("color", "#ffcf7a")))
	omni.light_energy = float(cfg.get("energy", 2.0))
	omni.omni_range = float(cfg.get("range", 7.0))
	omni.omni_attenuation = 1.35
	omni.shadow_enabled = true
	omni.shadow_blur = 2.1
	omni.light_size = .137
	omni.shadow_bias = .046
	parent.add_child(omni)
	return omni


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(_pane) or not is_instance_valid(_pendant):
		return
	if GameState.is_notebook_open or GameState.phase == GameState.PHASE_MENU:
		return
	var gap := absf(sin(_pane.rotation.y))
	var opening := gap+.38*absf(sin(_door.rotation.y))
	# Un cambio de presión da un impulso al colgante, que se amortigua por gravedad.
	_angular_speed += .29*(opening-_opening)
	_gust = minf(.7,_gust*exp(-delta*3.2)+absf(opening-_opening)*1.48)
	_opening = opening
	_angular_speed -= (7.6*sin(_angle)+1.12*_angular_speed)*delta
	_angle += _angular_speed*delta
	_pendant.rotation.x = _angle
	_pendant.rotation.z = _angle*.33
	_draft = lerpf(_draft,gap,1.-exp(-delta*(4.1 if gap>_draft else 1.9)))
	_curtain.set_instance_shader_parameter("breeze",minf(1.25,_draft+_gust))


func _on_power_restored_changed(restored: bool) -> void:
	_set_lamps_enabled(restored)


func _set_lamps_enabled(enabled: bool) -> void:
	var emission_val: float = float(_lamps_cfg.get("shade_emission_on", 1.65)) if enabled else 0.0
	for light_node: OmniLight3D in _lamp_lights:
		if is_instance_valid(light_node):
			light_node.visible = enabled
	for shade_mat: ShaderMaterial in _lamp_shade_mats:
		if is_instance_valid(shade_mat):
			shade_mat.set_shader_parameter("emission_strength", emission_val)
