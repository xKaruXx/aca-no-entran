extends MultiMeshInstance3D
## El agua se desprende del gorro y de los puños al sacudirse.
## Cada gota conserva su trayectoria aunque el ladrón salga corriendo.

const DRY_SECONDS := 6.
const BATCH := 10
const BURSTS := [0.,.08,.39,.62,2.15,2.36,2.57]
var _clock := 0.
var _starts := PackedVector3Array()
var _skin: MeshInstance3D
var _previous: Material
var _damp := ShaderMaterial.new()


func _ready() -> void:
	name = "Gotas"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bead := SphereMesh.new()
	bead.radial_segments = 6
	bead.rings = 3
	var gloss := StandardMaterial3D.new()
	gloss.albedo_color = Color("#94d6ef")
	gloss.roughness = .13
	bead.material = gloss
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = bead
	# Como máximo se superponen cuatro ráfagas durante la primera sacudida.
	multimesh.instance_count = BATCH * 4
	_starts.resize(BATCH * BURSTS.size())
	_damp.shader = preload("res://scripts/enemies/wet_coat.gdshader")


func soak(thief: ThiefNovato) -> void:
	_clock = 0.
	global_transform = Transform3D(Basis.IDENTITY,thief.global_position)
	_starts.fill(Vector3.INF)
	_skin = thief._face.skin
	if is_instance_valid(_skin) and _skin.material_overlay != _damp:
		_previous = _skin.material_overlay
		_skin.material_overlay = _damp
		_damp.set_shader_parameter("height",thief.collision_shape.shape.height)
	_damp.set_shader_parameter("wet",1.)
	_drops(thief)


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	_clock += delta
	if _clock >= DRY_SECONDS or GameState.phase != GameState.PHASE_SIEGE:
		queue_free()
		return
	_damp.set_shader_parameter("wet",1.-smoothstep(2.8,DRY_SECONDS,_clock))
	if _clock < 3.6 or multimesh.visible_instance_count > 0:
		_drops(get_parent())


func _drops(thief: ThiefNovato) -> void:
	var count := 0
	for batch in BURSTS.size():
		var age: float = _clock - BURSTS[batch]
		if age < 0. or age > .98:
			continue
		for j in BATCH:
			var i := BATCH * batch + j
			var axis := Vector3.RIGHT.rotated(Vector3.UP,2.4*i)
			if _starts[i] == Vector3.INF:
				if batch >= 2 and thief._toy_reaction not in ["balde","manguera"]:
					continue
				var bone := "Head" if batch < 4 else ("RightHand" if j%2 else "LeftHand")
				var from := thief.global_position+Vector3.UP*1.52
				if thief._skeleton and thief._bone_indices.has(bone):
					from = thief._skeleton.to_global(thief._skeleton.get_bone_global_pose(thief._bone_indices[bone]).origin)
				_starts[i] = to_local(from) + axis*(.15 if batch < 4 else .05)
			var v := axis*(.68+.47*sin(i*1.3)) + Vector3.UP*(.76+sin(i*4.1))
			var pos := _starts[i]+v*age+Vector3.DOWN*(4.9*age*age)
			if pos.y < .04:
				continue
			var r := .018+.008*cos(i*2.3)
			var shape := Basis.IDENTITY.scaled(Vector3(r,r*(.8+age*1.9),r))
			multimesh.set_instance_transform(count,Transform3D(shape,pos))
			count += 1
	multimesh.visible_instance_count = count


func _exit_tree() -> void:
	if is_instance_valid(_skin) and _skin.material_overlay == _damp:
		_skin.material_overlay = _previous
