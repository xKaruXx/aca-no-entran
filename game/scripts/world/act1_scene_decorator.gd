@tool
extends Node3D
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
var _lamp_lights: Array[OmniLight3D] = []
var _lamp_shade_mats: Array[ShaderMaterial] = []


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


func _make_rug_mat() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER_RUG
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
	var dark_wood_mat: ShaderMaterial = _make_prop_mat(_col("wood_dark", "#563723"), 0.68)
	var warm_wood_mat: ShaderMaterial = _make_prop_mat(_col("wood_warm", "#96643c"), 0.72)
	var cutaway_mat: ShaderMaterial = _make_prop_mat(_col("wall_cutaway_top", "#5a514c"), 0.85, 0.02)
	var brass_mat: ShaderMaterial = _make_prop_mat(_col("brass", "#d8b25c"), 0.35, 0.02)
	var curtain_mat: ShaderMaterial = _make_prop_mat(_col("curtain", "#ddd4c2"), 0.92, 0.04)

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
		_add_box(d_holder, "BrickLintel", Vector3(1.4, 0.9, 0.05), Vector3(0.0, 2.75, -0.15), brick_mat)
		_add_box(d_holder, "FrameLeft", Vector3(0.10, 2.30, 0.30), Vector3(-0.68, 1.15, 0.0), dark_wood_mat)
		_add_box(d_holder, "FrameRight", Vector3(0.10, 2.30, 0.30), Vector3(0.68, 1.15, 0.0), dark_wood_mat)
		_add_box(d_holder, "FrameTop", Vector3(1.48, 0.12, 0.30), Vector3(0.0, 2.28, 0.0), dark_wood_mat)
		_add_box(d_holder, "PorchStep", Vector3(1.5, 0.08, 0.75), Vector3(0.0, 0.03, -0.55), _make_prop_mat(_col("pathway_stone", "#8c857b"), 0.85))

		var door_leaf: MeshInstance3D = front_door.get_node_or_null("DoorLeaf") as MeshInstance3D
		if door_leaf != null:
			door_leaf.material_override = dark_wood_mat
			var leaf_styled: Node3D = _get_styled_container(door_leaf)
			for side_sign: float in [-1.0, 1.0]:
				for row_y: float in [-0.46, 0.40]:
					_add_box(leaf_styled, "Panel_%.0f_%.0f" % [side_sign, row_y * 10.0], Vector3(0.42, 0.65, 0.15), Vector3(side_sign * 0.28, row_y, 0.0), warm_wood_mat)
			_add_sphere(leaf_styled, "KnobIn", 0.045, 0.09, Vector3(0.48, -0.10, 0.09), brass_mat)
			_add_sphere(leaf_styled, "KnobOut", 0.045, 0.09, Vector3(0.48, -0.10, -0.09), brass_mat)
			_add_cyl(leaf_styled, "Peephole", 0.025, 0.025, 0.15, Vector3(0.0, 0.45, 0.0), brass_mat, Vector3(90.0, 0.0, 0.0))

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
		_add_box(w_holder, "MullionL", Vector3(0.07, 1.50, 0.16), Vector3(-0.55, 1.65, 0.0), trim_mat)
		_add_box(w_holder, "MullionR", Vector3(0.07, 1.50, 0.16), Vector3(0.55, 1.65, 0.0), trim_mat)
		_add_box(w_holder, "Transom", Vector3(3.30, 0.06, 0.14), Vector3(0.0, 1.88, 0.0), trim_mat)
		_add_cyl(w_holder, "CurtainRod", 0.025, 0.025, 3.85, Vector3(0.0, 2.52, 0.20), dark_wood_mat, Vector3(0.0, 0.0, 90.0))
		_add_box(w_holder, "CurtainL1", Vector3(0.36, 1.72, 0.12), Vector3(-1.55, 1.66, 0.18), curtain_mat)
		_add_box(w_holder, "CurtainL2", Vector3(0.24, 1.72, 0.14), Vector3(-1.32, 1.66, 0.19), curtain_mat)
		_add_box(w_holder, "CurtainR1", Vector3(0.36, 1.72, 0.12), Vector3(1.55, 1.66, 0.18), curtain_mat)
		_add_box(w_holder, "CurtainR2", Vector3(0.24, 1.72, 0.14), Vector3(1.32, 1.66, 0.19), curtain_mat)


func _style_furniture() -> void:
	var warm_wood: ShaderMaterial = _make_prop_mat(_col("wood_warm", "#96643c"), 0.74)
	var dark_wood: ShaderMaterial = _make_prop_mat(_col("wood_dark", "#563723"), 0.70)
	var trim_cream: ShaderMaterial = _make_prop_mat(_col("wood_trim", "#d9cdb8"), 0.78)
	var sofa_fabric: ShaderMaterial = _make_prop_mat(_col("sofa_fabric", "#cdc3b0"), 0.90, 0.04)
	var cushion_a: ShaderMaterial = _make_prop_mat(_col("sofa_cushion_a", "#c95d4a"), 0.88, 0.04)
	var cushion_b: ShaderMaterial = _make_prop_mat(_col("sofa_cushion_b", "#467380"), 0.88, 0.04)
	var brass_mat: ShaderMaterial = _make_prop_mat(_col("brass", "#d8b25c"), 0.35, 0.02)

	var rug: MeshInstance3D = get_node_or_null("Furniture/LivingRug") as MeshInstance3D
	if rug != null:
		rug.material_override = _make_rug_mat()

	var doormat: MeshInstance3D = get_node_or_null("Furniture/Doormat") as MeshInstance3D
	if doormat != null:
		var mat_door: ShaderMaterial = _make_rug_mat()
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
		_add_box(s_vis, "BasePlinth", Vector3(2.76, 0.14, 0.94), Vector3(0.0, -0.26, 0.02), dark_wood)
		for lx: float in [-1.26, 1.26]:
			for lz: float in [-0.36, 0.38]:
				_add_cyl(s_vis, "Leg_%.0f_%.0f" % [lx * 10.0, lz * 10.0], 0.045, 0.03, 0.14, Vector3(lx, -0.38, lz), dark_wood)
		for cx: float in [-0.78, 0.0, 0.78]:
			_add_box(s_vis, "SeatCushion_%.0f" % (cx * 10.0), Vector3(0.75, 0.18, 0.80), Vector3(cx, -0.10, -0.06), sofa_fabric)
			_add_box(s_vis, "BackCushion_%.0f" % (cx * 10.0), Vector3(0.75, 0.42, 0.22), Vector3(cx, 0.16, 0.28), sofa_fabric, Vector3(-8.0, 0.0, 0.0))
		_add_box(s_vis, "BackFrame", Vector3(2.80, 0.56, 0.14), Vector3(0.0, 0.09, 0.42), sofa_fabric)
		for ax: float in [-1.29, 1.29]:
			_add_box(s_vis, "Armrest_%.0f" % (ax * 10.0), Vector3(0.22, 0.42, 0.96), Vector3(ax, 0.02, 0.0), sofa_fabric)
		_add_box(s_vis, "PillowL", Vector3(0.28, 0.28, 0.12), Vector3(-1.02, 0.10, 0.06), cushion_a, Vector3(-14.0, 25.0, -8.0))
		_add_box(s_vis, "PillowR", Vector3(0.28, 0.28, 0.12), Vector3(1.02, 0.10, 0.06), cushion_b, Vector3(-14.0, -25.0, 8.0))

	# Armchair (-1.2, 0.375, 3.6)
	var armchair: Node3D = get_node_or_null("Furniture/Armchair") as Node3D
	if armchair != null:
		var a_old: MeshInstance3D = armchair.get_node_or_null("Mesh") as MeshInstance3D
		if a_old != null:
			a_old.visible = false
		var a_vis: Node3D = _get_styled_container(armchair)
		a_vis.rotation_degrees.y = 22.0
		_add_box(a_vis, "Base", Vector3(0.96, 0.14, 0.94), Vector3(0.0, -0.18, 0.0), dark_wood)
		for lx: float in [-0.38, 0.38]:
			for lz: float in [-0.36, 0.36]:
				_add_cyl(a_vis, "Leg_%.0f_%.0f" % [lx * 10.0, lz * 10.0], 0.04, 0.025, 0.14, Vector3(lx, -0.30, lz), dark_wood)
		_add_box(a_vis, "Seat", Vector3(0.68, 0.18, 0.74), Vector3(0.0, -0.02, -0.06), sofa_fabric)
		_add_box(a_vis, "Back", Vector3(0.92, 0.54, 0.20), Vector3(0.0, 0.16, 0.36), sofa_fabric, Vector3(-8.0, 0.0, 0.0))
		for ax: float in [-0.42, 0.42]:
			_add_box(a_vis, "Arm_%.0f" % (ax * 10.0), Vector3(0.18, 0.38, 0.90), Vector3(ax, 0.06, 0.0), sofa_fabric)
		_add_box(a_vis, "Pillow", Vector3(0.24, 0.24, 0.10), Vector3(0.12, 0.14, 0.16), cushion_a, Vector3(-16.0, -18.0, 0.0))

	# CoffeeTable (-3.8, 0.225, -0.8) — keep center (0, 0) clear for RemoteBatteries!
	var coffee: Node3D = get_node_or_null("Furniture/CoffeeTable") as Node3D
	if coffee != null:
		var c_old: MeshInstance3D = coffee.get_node_or_null("Mesh") as MeshInstance3D
		if c_old != null:
			c_old.visible = false
		var c_vis: Node3D = _get_styled_container(coffee)
		_add_box(c_vis, "Top", Vector3(1.62, 0.07, 0.92), Vector3(0.0, 0.19, 0.0), warm_wood)
		_add_box(c_vis, "Shelf", Vector3(1.36, 0.04, 0.68), Vector3(0.0, -0.06, 0.0), dark_wood)
		for lx: float in [-0.68, 0.68]:
			for lz: float in [-0.36, 0.36]:
				_add_cyl(c_vis, "Leg_%.0f_%.0f" % [lx * 10.0, lz * 10.0], 0.04, 0.028, 0.40, Vector3(lx, -0.025, lz), dark_wood)
		_add_box(c_vis, "Sketchbook", Vector3(0.34, 0.03, 0.26), Vector3(-0.46, 0.24, 0.08), trim_cream, Vector3(0.0, 14.0, 0.0))
		_add_cyl(c_vis, "Mug", 0.055, 0.048, 0.11, Vector3(0.50, 0.28, -0.14), cushion_b)

	# TvStand (-7.1, 0.325, -0.6) + flanking speakers
	var tv_stand: Node3D = get_node_or_null("Furniture/TvStand") as Node3D
	if tv_stand != null:
		var cab: MeshInstance3D = tv_stand.get_node_or_null("Cabinet") as MeshInstance3D
		if cab != null:
			cab.material_override = warm_wood
		var tvs: MeshInstance3D = tv_stand.get_node_or_null("TvScreen") as MeshInstance3D
		if tvs != null:
			tvs.material_override = _make_prop_mat(_col("tv_screen", "#10151c"), 0.25, 0.01)
		var con: MeshInstance3D = tv_stand.get_node_or_null("Console") as MeshInstance3D
		if con != null:
			con.material_override = _make_prop_mat(_col("tv_frame", "#1c2026"), 0.45, 0.02)
		var rad: MeshInstance3D = tv_stand.get_node_or_null("BatteryRadio") as MeshInstance3D
		if rad != null:
			rad.material_override = _make_prop_mat(_col("radio_body", "#b34232"), 0.55, 0.03)

		var tv_vis: Node3D = _get_styled_container(tv_stand)
		var bezel_mat: ShaderMaterial = _make_prop_mat(_col("tv_frame", "#1c2026"), 0.42, 0.02)
		var spk_body: ShaderMaterial = _make_prop_mat(_col("speaker_body", "#422b1e"), 0.68, 0.03)
		var spk_cone: ShaderMaterial = _make_prop_mat(_col("speaker_cone", "#1e2128"), 0.55, 0.02)

		for dz: float in [-0.64, 0.0, 0.64]:
			_add_box(tv_vis, "DoorPanel_%.0f" % (dz * 10.0), Vector3(0.04, 0.48, 0.56), Vector3(0.36, 0.0, dz), dark_wood)
			_add_sphere(tv_vis, "Knob_%.0f" % (dz * 10.0), 0.025, 0.05, Vector3(0.39, 0.06, dz + 0.18), brass_mat)
		_add_box(tv_vis, "TopLip", Vector3(0.76, 0.05, 2.06), Vector3(0.0, 0.32, 0.0), dark_wood)
		_add_box(tv_vis, "TvFrame", Vector3(0.10, 0.84, 1.42), Vector3(-0.08, 0.72, 0.0), bezel_mat)
		_add_box(tv_vis, "TvStandNeck", Vector3(0.12, 0.14, 0.24), Vector3(-0.07, 0.38, 0.0), bezel_mat)
		for sz: float in [-1.26, 1.26]:
			_add_box(tv_vis, "Speaker_%.0f" % (sz * 10.0), Vector3(0.34, 1.12, 0.34), Vector3(-0.06, 0.24, sz), spk_body)
			_add_cyl(tv_vis, "Woofer_%.0f" % (sz * 10.0), 0.11, 0.11, 0.04, Vector3(0.11, 0.10, sz), spk_cone, Vector3(0.0, 0.0, 90.0))
			_add_cyl(tv_vis, "Tweeter_%.0f" % (sz * 10.0), 0.06, 0.06, 0.04, Vector3(0.11, 0.46, sz), spk_cone, Vector3(0.0, 0.0, 90.0))
		_add_box(tv_vis, "RadioDial", Vector3(0.03, 0.08, 0.18), Vector3(0.26, 0.44, -0.62), trim_cream)
		_add_cyl(tv_vis, "RadioAntenna", 0.008, 0.012, 0.32, Vector3(0.10, 0.68, -0.74), brass_mat, Vector3(-12.0, 0.0, 0.0))

	# Bookshelf (-7.2, 0.625, 3.0)
	var bookshelf: Node3D = get_node_or_null("Furniture/Bookshelf") as Node3D
	if bookshelf != null:
		var b_old: MeshInstance3D = bookshelf.get_node_or_null("Mesh") as MeshInstance3D
		if b_old != null:
			b_old.visible = false
		var b_vis: Node3D = _get_styled_container(bookshelf)
		_add_box(b_vis, "BackBoard", Vector3(0.06, 1.24, 2.18), Vector3(-0.29, 0.0, 0.0), dark_wood)
		for end_z: float in [-1.06, 1.06]:
			_add_box(b_vis, "Side_%.0f" % (end_z * 10.0), Vector3(0.64, 1.24, 0.08), Vector3(0.0, 0.0, end_z), warm_wood)
		for sy: float in [-0.56, -0.14, 0.26, 0.60]:
			_add_box(b_vis, "Shelf_%.0f" % ((sy + 1.0) * 10.0), Vector3(0.64, 0.05, 2.16), Vector3(0.0, sy, 0.0), warm_wood)
		var book_hexes: Array = _palette.get("book_colors", ["#b84238", "#35638c", "#3b754e", "#d49e39", "#6c4b7a"])
		for row_idx: int in range(3):
			var base_y: float = [-0.42, -0.02, 0.38][row_idx]
			for bi: int in range(9):
				var bz: float = -0.88 + float(bi) * 0.21
				var hex_col: String = str(book_hexes[(row_idx * 3 + bi) % book_hexes.size()])
				var b_mat: ShaderMaterial = _make_prop_mat(Color(hex_col), 0.72, 0.04)
				var h: float = 0.24 + float((bi + row_idx) % 3) * 0.04
				_add_box(b_vis, "Book_%d_%d" % [row_idx, bi], Vector3(0.24, h, 0.09), Vector3(0.05, base_y + (h - 0.24) * 0.5, bz), b_mat)
		_add_cyl(b_vis, "TopPot", 0.11, 0.08, 0.14, Vector3(0.06, 0.70, 0.55), _make_prop_mat(_col("terracotta", "#ba5d3b"), 0.85))
		_add_sphere(b_vis, "TopPlant", 0.14, 0.20, Vector3(0.06, 0.82, 0.55), _make_prop_mat(_col("bush_b", "#3f6b3e"), 0.88))

	# CoatRack (-7.1, 0.9, -4.8)
	var coat_rack: Node3D = get_node_or_null("Furniture/CoatRack") as Node3D
	if coat_rack != null:
		var cr_old: MeshInstance3D = coat_rack.get_node_or_null("Mesh") as MeshInstance3D
		if cr_old != null:
			cr_old.visible = false
		var cr_vis: Node3D = _get_styled_container(coat_rack)
		_add_box(cr_vis, "BaseA", Vector3(0.56, 0.08, 0.10), Vector3(0.0, -0.86, 0.0), dark_wood)
		_add_box(cr_vis, "BaseB", Vector3(0.10, 0.08, 0.56), Vector3(0.0, -0.86, 0.0), dark_wood)
		_add_cyl(cr_vis, "Pole", 0.045, 0.06, 1.72, Vector3(0.0, -0.02, 0.0), warm_wood)
		_add_sphere(cr_vis, "Finial", 0.07, 0.14, Vector3(0.0, 0.86, 0.0), brass_mat)
		for ang_deg: float in [0.0, 90.0, 180.0, 270.0]:
			var rad: float = deg_to_rad(ang_deg)
			_add_cyl(cr_vis, "Hook_%.0f" % ang_deg, 0.015, 0.022, 0.22, Vector3(cos(rad) * 0.11, 0.72, sin(rad) * 0.11), brass_mat, Vector3(sin(rad) * 45.0, 0.0, -cos(rad) * 45.0))
		_add_box(cr_vis, "HungCoat", Vector3(0.24, 0.62, 0.26), Vector3(0.14, 0.34, 0.0), cushion_b, Vector3(0.0, 0.0, -8.0))

	# DiningTable (4.6, 0.39, 0.8)
	var dining_table: Node3D = get_node_or_null("Furniture/DiningTable") as Node3D
	if dining_table != null:
		var dt_old: MeshInstance3D = dining_table.get_node_or_null("Mesh") as MeshInstance3D
		if dt_old != null:
			dt_old.visible = false
		var dt_vis: Node3D = _get_styled_container(dining_table)
		_add_box(dt_vis, "TableTop", Vector3(2.44, 0.08, 1.44), Vector3(0.0, 0.35, 0.0), warm_wood)
		_add_box(dt_vis, "Apron", Vector3(2.14, 0.10, 1.14), Vector3(0.0, 0.26, 0.0), dark_wood)
		for lx: float in [-1.02, 1.02]:
			for lz: float in [-0.52, 0.52]:
				_add_cyl(dt_vis, "Leg_%.0f_%.0f" % [lx * 10.0, lz * 10.0], 0.055, 0.036, 0.72, Vector3(lx, -0.03, lz), dark_wood)
		_add_box(dt_vis, "Runner", Vector3(1.90, 0.015, 0.38), Vector3(0.0, 0.398, 0.0), trim_cream)
		_add_cyl(dt_vis, "FruitBowl", 0.22, 0.12, 0.11, Vector3(0.0, 0.455, 0.0), _make_prop_mat(_col("plate_ceramic", "#8fa5b8"), 0.42))
		_add_sphere(dt_vis, "Orange1", 0.055, 0.11, Vector3(-0.06, 0.51, 0.03), _make_prop_mat(_col("fruit_orange", "#e8842c"), 0.55))
		_add_sphere(dt_vis, "Orange2", 0.052, 0.10, Vector3(0.06, 0.505, 0.04), _make_prop_mat(_col("fruit_orange", "#e8842c"), 0.55))
		_add_sphere(dt_vis, "AppleGreen", 0.052, 0.10, Vector3(0.0, 0.52, -0.05), _make_prop_mat(_col("fruit_green", "#7cb342"), 0.50))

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

	# Sideboard (6.9, 0.5, -3.6)
	var sideboard: Node3D = get_node_or_null("Furniture/Sideboard") as Node3D
	if sideboard != null:
		var sb_old: MeshInstance3D = sideboard.get_node_or_null("Mesh") as MeshInstance3D
		if sb_old != null:
			sb_old.visible = false
		var sb_vis: Node3D = _get_styled_container(sideboard)
		_add_box(sb_vis, "Body", Vector3(0.76, 0.78, 2.16), Vector3(0.0, -0.02, 0.0), dark_wood)
		_add_box(sb_vis, "TopSlab", Vector3(0.84, 0.07, 2.26), Vector3(0.0, 0.40, 0.0), warm_wood)
		for lx: float in [-0.30, 0.30]:
			for lz: float in [-0.94, 0.94]:
				_add_cyl(sb_vis, "Leg_%.0f_%.0f" % [lx * 10.0, lz * 10.0], 0.04, 0.028, 0.14, Vector3(lx, -0.43, lz), dark_wood)
		for dz: float in [-0.68, 0.0, 0.68]:
			_add_box(sb_vis, "Door_%.0f" % (dz * 10.0), Vector3(0.04, 0.64, 0.60), Vector3(-0.39, -0.02, dz), warm_wood)
			_add_sphere(sb_vis, "Pull_%.0f" % (dz * 10.0), 0.025, 0.05, Vector3(-0.42, 0.08, dz + 0.18), brass_mat)
		_add_cyl(sb_vis, "VaseTall", 0.09, 0.11, 0.28, Vector3(-0.08, 0.58, -0.52), cushion_b)
		_add_cyl(sb_vis, "VaseShort", 0.07, 0.09, 0.18, Vector3(0.08, 0.53, -0.32), trim_cream)

	# EmptyFlowerPot (4.6, 0.275, -4.8)
	var pot: Node3D = get_node_or_null("Furniture/EmptyFlowerPot") as Node3D
	if pot != null:
		var terra_mat: ShaderMaterial = _make_prop_mat(_col("terracotta", "#ba5d3b"), 0.84)
		var pot_m: MeshInstance3D = pot.get_node_or_null("Mesh") as MeshInstance3D
		if pot_m != null:
			pot_m.material_override = terra_mat
		var p_vis: Node3D = _get_styled_container(pot)
		_add_cyl(p_vis, "Rim", 0.32, 0.30, 0.09, Vector3(0.0, 0.24, 0.0), terra_mat)
		_add_cyl(p_vis, "Soil", 0.25, 0.25, 0.04, Vector3(0.0, 0.25, 0.0), _make_prop_mat(_col("soil", "#3d281c"), 0.96))


func _build_chair_geometry(parent: Node3D, wood_mat: Material, cushion_mat: Material, yaw_deg: float) -> void:
	parent.rotation_degrees.y = yaw_deg
	_add_box(parent, "SeatFrame", Vector3(0.48, 0.06, 0.48), Vector3(0.0, -0.02, 0.0), wood_mat)
	_add_box(parent, "SeatCushion", Vector3(0.44, 0.05, 0.44), Vector3(0.0, 0.035, 0.0), cushion_mat)
	for lx: float in [-0.19, 0.19]:
		for lz: float in [-0.19, 0.19]:
			_add_cyl(parent, "Leg_%.0f_%.0f" % [lx * 100.0, lz * 100.0], 0.028, 0.020, 0.40, Vector3(lx, -0.225, lz), wood_mat)
	for bx: float in [-0.19, 0.19]:
		_add_box(parent, "Stile_%.0f" % (bx * 100.0), Vector3(0.05, 0.46, 0.05), Vector3(bx, 0.20, -0.20), wood_mat)
	_add_box(parent, "TopRail", Vector3(0.44, 0.12, 0.05), Vector3(0.0, 0.36, -0.20), wood_mat)
	_add_box(parent, "MidRail", Vector3(0.36, 0.06, 0.04), Vector3(0.0, 0.20, -0.20), wood_mat)


func _style_pickups() -> void:
	var slipper_mat: ShaderMaterial = _make_prop_mat(_col("slipper_leather", "#9c663d"), 0.80)
	var sole_mat: ShaderMaterial = _make_prop_mat(_col("wood_dark", "#563723"), 0.88)
	var plate_mat: ShaderMaterial = _make_prop_mat(_col("plate_ceramic", "#8fa5b8"), 0.42)
	var biscuit_mat: ShaderMaterial = _make_prop_mat(_col("biscuit_tan", "#c9985b"), 0.86)
	var bag_mat: ShaderMaterial = _make_prop_mat(_col("backpack_blue", "#2f5fa8"), 0.75)
	var strap_mat: ShaderMaterial = _make_prop_mat(_col("tv_frame", "#1c2026"), 0.65)
	var battery_mat: ShaderMaterial = _make_prop_mat(_col("brass", "#d8b25c"), 0.38)

	var slipper: Node3D = get_node_or_null("Furniture/DadSlipper") as Node3D
	if slipper != null:
		var sl_old: MeshInstance3D = slipper.get_node_or_null("Mesh") as MeshInstance3D
		if sl_old != null:
			sl_old.visible = false
		var sl_vis: Node3D = _get_styled_container(slipper)
		_add_box(sl_vis, "Sole", Vector3(0.22, 0.03, 0.36), Vector3(0.0, -0.025, 0.0), sole_mat)
		_add_sphere(sl_vis, "Upper", 0.12, 0.16, Vector3(0.0, 0.02, -0.04), slipper_mat, Vector3(0.95, 0.65, 1.45))

	var biscuit_plate: Node3D = get_node_or_null("Furniture/DogBiscuitPlate") as Node3D
	if biscuit_plate != null:
		var bp_old: MeshInstance3D = biscuit_plate.get_node_or_null("Mesh") as MeshInstance3D
		if bp_old != null:
			bp_old.visible = false
		var bp_vis: Node3D = _get_styled_container(biscuit_plate)
		_add_cyl(bp_vis, "Bowl", 0.22, 0.18, 0.09, Vector3(0.0, 0.01, 0.0), plate_mat)
		_add_box(bp_vis, "BiscuitA", Vector3(0.14, 0.03, 0.06), Vector3(-0.03, 0.055, 0.03), biscuit_mat, Vector3(0.0, 22.0, 0.0))
		_add_box(bp_vis, "BiscuitB", Vector3(0.13, 0.03, 0.06), Vector3(0.04, 0.065, -0.04), biscuit_mat, Vector3(0.0, -35.0, 8.0))

	# Keep SchoolBackpack/Mesh visible (InteractiveBackpack toggles Mesh.visible directly)
	var backpack_mesh: MeshInstance3D = get_node_or_null("Furniture/SchoolBackpack/Mesh") as MeshInstance3D
	if backpack_mesh != null:
		backpack_mesh.material_override = bag_mat
		var bp_child: Node3D = _get_styled_container(backpack_mesh)
		_add_box(bp_child, "FrontPocket", Vector3(0.30, 0.20, 0.08), Vector3(0.0, -0.08, 0.14), _make_prop_mat(_col("sofa_cushion_b", "#467380"), 0.72))
		_add_box(bp_child, "TopHandle", Vector3(0.14, 0.07, 0.05), Vector3(0.0, 0.25, -0.02), strap_mat)
		for sx: float in [-0.11, 0.11]:
			_add_box(bp_child, "Strap_%.0f" % (sx * 100.0), Vector3(0.05, 0.34, 0.04), Vector3(sx, 0.0, -0.13), strap_mat)

	var remote_mesh: MeshInstance3D = get_node_or_null("Furniture/RemoteBatteries/Mesh") as MeshInstance3D
	if remote_mesh != null:
		remote_mesh.material_override = strap_mat
		var rb_vis: Node3D = _get_styled_container(remote_mesh)
		_add_sphere(rb_vis, "PowerBtn", 0.012, 0.024, Vector3(-0.02, 0.022, -0.08), _make_prop_mat(_col("radio_body", "#b34232"), 0.50))
		_add_cyl(rb_vis, "Bat1", 0.014, 0.014, 0.06, Vector3(0.08, 0.0, -0.03), battery_mat, Vector3(90.0, 12.0, 0.0))
		_add_cyl(rb_vis, "Bat2", 0.014, 0.014, 0.06, Vector3(0.115, 0.0, 0.02), battery_mat, Vector3(90.0, -8.0, 0.0))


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

	var fence_wood_mat: ShaderMaterial = _make_prop_mat(_col("fence_wood", "#6c4a32"), 0.82, 0.06)
	var fence_post_mat: ShaderMaterial = _make_prop_mat(_col("wood_dark", "#563723"), 0.80, 0.04)

	_dress_horizontal_fence("Exterior/FenceWest", 2.2, 0.9, fence_wood_mat, fence_post_mat)
	_dress_horizontal_fence("Exterior/FenceCenter", 3.8, 0.9, fence_wood_mat, fence_post_mat)
	_dress_horizontal_fence("Exterior/FenceEast", 4.2, 0.9, fence_wood_mat, fence_post_mat)
	_dress_side_fence("Exterior/SideFenceWest", 4.5, 1.1, fence_wood_mat, fence_post_mat)
	_dress_side_fence("Exterior/SideFenceEast", 4.5, 1.1, fence_wood_mat, fence_post_mat)

	var bush_a: ShaderMaterial = _make_prop_mat(_col("bush_a", "#2d5432"), 0.90, 0.06)
	var bush_b: ShaderMaterial = _make_prop_mat(_col("bush_b", "#3f6b3e"), 0.88, 0.06)
	var flower_mat: ShaderMaterial = _make_prop_mat(_col("flower_accent", "#e68a5c"), 0.75, 0.04)

	for b_name: String in ["FrontBushLeft", "FrontBushRight"]:
		var b_node: MeshInstance3D = get_node_or_null("Exterior/%s" % b_name) as MeshInstance3D
		if b_node != null:
			b_node.material_override = bush_a
			var b_vis: Node3D = _get_styled_container(b_node)
			_add_sphere(b_vis, "LobeL", 0.42, 0.65, Vector3(-0.42, -0.05, 0.10), bush_b)
			_add_sphere(b_vis, "LobeR", 0.38, 0.58, Vector3(0.40, -0.08, -0.08), bush_b)
			_add_sphere(b_vis, "FlowerA", 0.07, 0.14, Vector3(-0.22, 0.30, 0.25), flower_mat)
			_add_sphere(b_vis, "FlowerB", 0.06, 0.12, Vector3(0.24, 0.26, 0.16), flower_mat)

	var street_lamp: Node3D = get_node_or_null("Exterior/StreetLampOff") as Node3D
	if street_lamp != null:
		var metal_mat: ShaderMaterial = _make_prop_mat(_col("tv_frame", "#1c2026"), 0.50, 0.02)
		var pole: MeshInstance3D = street_lamp.get_node_or_null("Pole") as MeshInstance3D
		if pole != null:
			pole.material_override = metal_mat
		var head: MeshInstance3D = street_lamp.get_node_or_null("Head") as MeshInstance3D
		if head != null:
			head.material_override = metal_mat
		var sl_vis: Node3D = _get_styled_container(street_lamp)
		_add_cyl(sl_vis, "BasePlinth", 0.16, 0.20, 0.28, Vector3(0.0, 0.14, 0.0), metal_mat)
		var lantern_shade_mat: ShaderMaterial = _make_prop_mat(_col("lamp_shade", "#f6e8c8"), 0.45, 0.02, 0.0, _col("lamp_glow", "#ffcf7a"), false)
		_add_box(sl_vis, "LanternLens", Vector3(0.32, 0.08, 0.18), Vector3(0.0, 3.31, -0.15), lantern_shade_mat)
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


func _dress_horizontal_fence(path: String, length_x: float, height_y: float, wood_mat: Material, post_mat: Material) -> void:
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
		_add_box(f_vis, "Picket_%d" % i, Vector3(0.14, height_y, 0.045), Vector3(px, 0.0, 0.04), wood_mat)
	for post_x: float in [-length_x * 0.48, length_x * 0.48]:
		_add_box(f_vis, "Post_%.0f" % (post_x * 10.0), Vector3(0.13, height_y + 0.14, 0.13), Vector3(post_x, 0.06, 0.0), post_mat)


func _dress_side_fence(path: String, length_z: float, height_y: float, wood_mat: Material, post_mat: Material) -> void:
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
		_add_box(f_vis, "Picket_%d" % i, Vector3(0.05, height_y, 0.15), Vector3(0.0, 0.0, pz), wood_mat)
	for post_z: float in [-length_z * 0.47, 0.0, length_z * 0.47]:
		_add_box(f_vis, "Post_%.0f" % (post_z * 10.0), Vector3(0.14, height_y + 0.12, 0.14), Vector3(0.0, 0.05, post_z), post_mat)


func _build_wall_art_and_plants(dressing: Node3D) -> void:
	var dark_wood: ShaderMaterial = _make_prop_mat(_col("wood_dark", "#563723"), 0.70)
	var warm_wood: ShaderMaterial = _make_prop_mat(_col("wood_warm", "#96643c"), 0.72)
	var canvas_a: ShaderMaterial = _make_prop_mat(_col("sofa_cushion_b", "#467380"), 0.85, 0.06)
	var canvas_b: ShaderMaterial = _make_prop_mat(_col("sofa_cushion_a", "#c95d4a"), 0.85, 0.06)
	var canvas_c: ShaderMaterial = _make_prop_mat(_col("wood_trim", "#d9cdb8"), 0.85, 0.04)
	var brass_mat: ShaderMaterial = _make_prop_mat(_col("brass", "#d8b25c"), 0.35, 0.02)

	# Framed wall paintings on back/left walls
	_add_painting(dressing, "PaintingWestMain", Vector3(-7.85, 1.95, -0.6), Vector3(0.06, 0.76, 1.12), dark_wood, canvas_a)
	_add_painting(dressing, "PaintingWestSouth", Vector3(-7.85, 1.85, 2.2), Vector3(0.05, 0.56, 0.46), dark_wood, canvas_b)
	_add_painting(dressing, "PaintingNorthLiving", Vector3(-1.5, 1.90, -5.85), Vector3(1.10, 0.72, 0.06), dark_wood, canvas_c)
	_add_painting(dressing, "PaintingNorthDining", Vector3(6.1, 1.90, -5.85), Vector3(0.84, 0.62, 0.06), dark_wood, canvas_a)

	# Key rack on DividerNorth living side
	_add_box(dressing, "KeyRackBoard", Vector3(0.06, 0.14, 0.42), Vector3(0.86, 1.38, -3.9), warm_wood)
	for kz: float in [-4.02, -3.9, -3.78]:
		_add_sphere(dressing, "KeyHook_%.0f" % (absf(kz) * 100.0), 0.018, 0.036, Vector3(0.83, 1.36, kz), brass_mat)

	# Indoor corner potted plants (clear of walkways)
	_add_potted_plant(dressing, "LivingCornerPlant", Vector3(-7.15, 0.0, 4.95), 1.0)
	_add_potted_plant(dressing, "DiningCornerPlant", Vector3(7.15, 0.0, 4.95), 0.92)

	# Exterior border bushes hugging wall edges (never blocking FrontDoor -4.5 or FrontBayWindow 2.5)
	var ext_bush_a: ShaderMaterial = _make_prop_mat(_col("bush_a", "#2d5432"), 0.90, 0.06)
	var ext_bush_b: ShaderMaterial = _make_prop_mat(_col("bush_b", "#3f6b3e"), 0.88, 0.06)
	for pos: Vector3 in [Vector3(-1.5, 0.28, -6.55), Vector3(5.8, 0.28, -6.55), Vector3(0.4, 0.26, -9.85)]:
		var idx: String = "%.0f" % (absf(pos.x) * 10.0)
		_add_sphere(dressing, "BorderBush_%s" % idx, 0.42, 0.56, pos, ext_bush_a)
		_add_sphere(dressing, "BorderBushTop_%s" % idx, 0.28, 0.40, pos + Vector3(0.24, -0.05, 0.12), ext_bush_b)


func _add_painting(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, frame_mat: Material, canvas_mat: Material) -> void:
	var frame: MeshInstance3D = _add_box(parent, node_name, size, pos, frame_mat)
	var inner_size: Vector3 = Vector3(
		size.x + 0.01 if size.x <= 0.1 else size.x - 0.10,
		size.y - 0.10,
		size.z + 0.01 if size.z <= 0.1 else size.z - 0.10
	)
	_add_box(frame, "Canvas", inner_size, Vector3.ZERO, canvas_mat)


func _add_potted_plant(parent: Node3D, node_name: String, pos: Vector3, scale_factor: float) -> void:
	var plant_root: Node3D = Node3D.new()
	plant_root.name = node_name
	plant_root.position = pos
	plant_root.scale = Vector3.ONE * scale_factor
	parent.add_child(plant_root)

	var pot_mat: ShaderMaterial = _make_prop_mat(_col("terracotta", "#ba5d3b"), 0.84)
	var leaf_a: ShaderMaterial = _make_prop_mat(_col("bush_a", "#2d5432"), 0.88, 0.05)
	var leaf_b: ShaderMaterial = _make_prop_mat(_col("bush_b", "#3f6b3e"), 0.86, 0.05)

	_add_cyl(plant_root, "Pot", 0.24, 0.16, 0.36, Vector3(0.0, 0.18, 0.0), pot_mat)
	_add_cyl(plant_root, "Rim", 0.26, 0.24, 0.06, Vector3(0.0, 0.36, 0.0), pot_mat)
	_add_sphere(plant_root, "FoliageCore", 0.30, 0.44, Vector3(0.0, 0.56, 0.0), leaf_a)
	_add_sphere(plant_root, "FoliageTop", 0.22, 0.34, Vector3(0.10, 0.72, -0.06), leaf_b)
	_add_sphere(plant_root, "FoliageSide", 0.20, 0.30, Vector3(-0.14, 0.54, 0.10), leaf_b)


func _build_lamps(dressing: Node3D) -> void:
	var dark_wood: ShaderMaterial = _make_prop_mat(_col("wood_dark", "#563723"), 0.70)
	var brass_mat: ShaderMaterial = _make_prop_mat(_col("brass", "#d8b25c"), 0.35, 0.02)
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
	_add_cyl(floor_lamp, "Base", 0.20, 0.22, 0.05, Vector3(0.0, 0.025, 0.0), brass_mat)
	_add_cyl(floor_lamp, "Stand", 0.028, 0.032, 1.55, Vector3(0.0, 0.80, 0.0), brass_mat)
	var fl_shade_mat: ShaderMaterial = _make_prop_mat(shade_base_col, 0.65, 0.02, 0.0, glow_col, false)
	_add_cyl(floor_lamp, "Shade", 0.16, 0.28, 0.34, Vector3(0.0, 1.66, 0.0), fl_shade_mat)
	_lamp_shade_mats.append(fl_shade_mat)
	_lamp_lights.append(_create_lamp_omni(floor_lamp, Vector3(0.18, 1.58, 0.0), floor_cfg))

	# 2. Dining Pendant Lamp above DiningTable
	var din_cfg: Dictionary = _lamps_cfg.get("dining_pendant_lamp", {})
	var dn_pos_arr: Array = din_cfg.get("pos", [4.6, 2.55, 0.8])
	var dn_pos: Vector3 = Vector3(float(dn_pos_arr[0]), float(dn_pos_arr[1]), float(dn_pos_arr[2]))
	var pendant: Node3D = Node3D.new()
	pendant.name = "DiningPendantLamp"
	pendant.position = dn_pos
	dressing.add_child(pendant)
	_add_cyl(pendant, "Cord", 0.015, 0.015, 0.85, Vector3(0.0, 0.50, 0.0), dark_wood)
	var dn_shade_mat: ShaderMaterial = _make_prop_mat(shade_base_col, 0.60, 0.02, 0.0, glow_col, false)
	_add_cyl(pendant, "Shade", 0.10, 0.34, 0.24, Vector3(0.0, 0.0, 0.0), dn_shade_mat)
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
	_add_cyl(side_lamp, "TableTop", 0.32, 0.32, 0.05, Vector3(0.0, st_pos.y - 0.025, 0.0), dark_wood)
	_add_cyl(side_lamp, "TableLeg", 0.04, 0.14, st_pos.y - 0.05, Vector3(0.0, (st_pos.y - 0.05) * 0.5, 0.0), dark_wood)
	_add_cyl(side_lamp, "LampNeck", 0.05, 0.08, 0.18, Vector3(0.0, st_pos.y + 0.09, 0.0), brass_mat)
	var st_shade_mat: ShaderMaterial = _make_prop_mat(shade_base_col, 0.65, 0.02, 0.0, glow_col, false)
	_add_cyl(side_lamp, "Shade", 0.11, 0.19, 0.22, Vector3(0.0, st_pos.y + 0.26, 0.0), st_shade_mat)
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
	omni.shadow_enabled = false
	parent.add_child(omni)
	return omni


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
