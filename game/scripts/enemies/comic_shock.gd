extends Node3D
## La silueta y el dibujo usan la pose final de cada rig, incluso en 2P.
const INK := preload("res://shaders/comic_shock.gdshader")
static var _shadow: ShaderMaterial
static var _bone: SphereMesh
static var _face: QuadMesh
var _rig: Skeleton3D
var _joints: Dictionary
var _previous := {}
var _bones := MultiMeshInstance3D.new()
var _skull := MeshInstance3D.new()
var _count := 0
var _size := 1.
var _model: Node3D
var _origin: Vector3
var _head_rest: Transform3D
var retreat := false


static func _paint(layer: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = INK
	mat.set_shader_parameter("layer",layer)
	return mat


static func prepare_materials() -> void:
	if _bone:
		return
	_shadow = _paint(0)
	_bone = SphereMesh.new()
	_bone.radial_segments = 8
	_bone.rings = 4
	_bone.material = _paint(1)
	_face = QuadMesh.new()
	_face.material = _paint(2)
	if DisplayServer.get_name()!="headless":
		INK.get_rid()
		_shadow.get_rid()
		_bone.get_rid()
		_face.get_rid()


func bind(actor, flee: bool) -> void:
	retreat = flee
	prepare_materials()
	_model = actor._model_root
	_rig = actor._skeleton
	if not _rig or not _model:
		return
	_origin = _model.position
	_head_rest = _rig.get_bone_global_rest(actor._bone_indices.Head).affine_inverse()
	_size = clampf(actor.collision_shape.shape.height/1.8,.78,1.22)
	_joints = actor._retarget_animator.overlay._bones
	for mesh: MeshInstance3D in _model.find_children("*","MeshInstance3D",true,false):
		_previous[mesh] = mesh.material_override
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _bone
	batch.instance_count = 64
	batch.visible_instance_count = 0
	_bones.multimesh = batch
	_skull.mesh = _face
	for part: GeometryInstance3D in [_bones,_skull]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	hide()
	_rig.skeleton_updated.connect(_draw_pose)


func advance(t: float) -> void:
	if not _rig:
		return
	# Impulso corto y caída parabólica. El cuerpo físico sigue en el suelo.
	var air := clampf((t-.055)/.47,0.,1.)
	_model.position = _origin + Vector3.UP*(4.*.265*air*(1.-air))
	var lit := t>=.085 and t<.85
	if lit!=visible:
		visible = lit
		for mesh in _previous:
			if is_instance_valid(mesh):
				mesh.material_override = _shadow if lit else _previous[mesh]
	if lit:
		_skull.set_instance_shader_parameter("grin",.5+.5*sin(24.*t))


func finish() -> void:
	if is_instance_valid(_rig):
		_rig.skeleton_updated.disconnect(_draw_pose)
		advance(1.)
	queue_free()


func _joint(key: String) -> Vector3:
	return to_local(_rig.to_global(_rig.get_bone_global_pose(_joints[key]).origin))


func _link(a: Vector3, b: Vector3, width: float, joints := false) -> void:
	var diff := b-a
	var length := diff.length()
	if length<.002:
		return
	var r := width*_size
	var axis := Basis(Quaternion(Vector3.UP,diff/length))
	var shape := axis.scaled_local(Vector3(r,length+.012,r))
	_bones.multimesh.set_instance_transform(_count,Transform3D(shape,(a+b)*.5))
	_count += 1
	if joints:
		for p in [a,b]:
			_bones.multimesh.set_instance_transform(_count,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r*1.28),p))
			_count += 1


func _draw_pose() -> void:
	if not visible:
		return
	_count = 0
	var hips := _joint("Hips")
	var neck := _joint("Neck")
	var up := hips.direction_to(neck)
	var span := _joint("LeftUpperArm")-_joint("RightUpperArm")
	var head := _joint("Head")
	# El mismo centro y radio que usan las palmas al taparse los oídos.
	var frame := _rig.global_transform*_rig.get_bone_global_pose(_joints.Head)*_head_rest
	var thief = get_parent()
	var cranium = thief.Motion.skull_for(thief,frame)
	_skull.position = to_local(cranium.pose.origin)
	_skull.scale = Vector3(2.21,2.52,1.)*cranium.radius
	_link(hips,head,.064)
	_link(_joint("LeftUpperLeg"),_joint("RightUpperLeg"),.09,true)
	_link(_joint("LeftUpperArm"),_joint("RightUpperArm"),.054)
	for side in ["Left","Right"]:
		var s := 1. if side=="Left" else -1.
		for pair in [["UpperArm","LowerArm"],["LowerArm","Hand"],["UpperLeg","LowerLeg"],["LowerLeg","Foot"]]:
			_link(_joint(side+pair[0]),_joint(side+pair[1]),.059,true)
		var hand := _joint(side+"Hand")
		var wrist := _joint(side+"LowerArm").direction_to(hand)
		for i in [-1.,0.,1.]:
			_link(hand,hand+(.104*wrist+span*(i*.105))*_size,.034)
		var foot := _joint(side+"Foot")
		_link(foot,foot+(span.cross(up).normalized()*.145+span*s*.07)*_size,.072)
		for j in 3:
			var base := hips.lerp(neck,.42+.16*j)
			var rib := span*s*(.32+.033*j)
			var tip := base+rib
			_link(base,tip+up*.034,.039)
			_link(tip+up*.034,tip+rib*.095-up*.043,.038)
	_bones.multimesh.visible_instance_count = _count
