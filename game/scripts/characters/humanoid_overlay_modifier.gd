class_name HumanoidOverlayModifier
extends SkeletonModifier3D
## Capas procedurales que corren DESPUÉS de la animación: apunta brazos (linterna, cargar con dos
## manos, cuaderno del hiperfoco, pánico) y gira la cabeza. Trabaja con direcciones en el marco del
## personaje (izquierda / arriba / frente) calculado del rest, así sirve para cualquier modelo
## retargeteado al perfil humanoide.

var axis_left: Vector3 = Vector3.RIGHT
var axis_up: Vector3 = Vector3.UP
var axis_front: Vector3 = Vector3.BACK

var flashlight: float = 0.0
var carry: float = 0.0
var hyperfocus: float = 0.0
var panic: float = 0.0
var sketch_osc: float = 0.0
var panic_wave: float = 0.0
var head_yaw: float = 0.0
var head_pitch: float = 0.0
var spine_lean: float = 0.0
## Inclinación lateral (rad) hacia adentro de la curva; la pone HumanoidAnimator.
var turn_lean: float = 0.0

var _bones: Dictionary = {}
## Eje del hueso (hacia su hijo) en espacio local del hueso.
var _bone_axis: Dictionary = {}


func setup_from_skeleton(skel: Skeleton3D) -> void:
	for b: String in ["Hips", "Spine", "Chest", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
			"RightUpperArm", "RightLowerArm", "RightHand"]:
		var idx: int = skel.find_bone(b)
		if idx >= 0:
			_bones[b] = idx
	var child_of: Dictionary = {"LeftUpperArm": "LeftLowerArm", "LeftLowerArm": "LeftHand",
		"RightUpperArm": "RightLowerArm", "RightLowerArm": "RightHand"}
	for b: String in child_of.keys():
		if _bones.has(b) and _bones.has(child_of[b]):
			var off: Vector3 = skel.get_bone_global_rest(int(_bones[child_of[b]])).origin - skel.get_bone_global_rest(int(_bones[b])).origin
			var rest_basis: Basis = skel.get_bone_global_rest(int(_bones[b])).basis.orthonormalized()
			_bone_axis[b] = (rest_basis.inverse() * off).normalized()
	if _bones.has("Hips") and _bones.has("Head"):
		axis_up = (skel.get_bone_global_rest(int(_bones["Head"])).origin - skel.get_bone_global_rest(int(_bones["Hips"])).origin).normalized()
	if _bones.has("LeftUpperArm") and _bones.has("RightUpperArm"):
		axis_left = (skel.get_bone_global_rest(int(_bones["LeftUpperArm"])).origin - skel.get_bone_global_rest(int(_bones["RightUpperArm"])).origin).normalized()
	axis_front = axis_left.cross(axis_up).normalized()
	axis_left = axis_up.cross(axis_front).normalized()


func apply_config(delta: float, cfg: Dictionary) -> void:
	var a: float = clampf(12.0 * delta, 0.0, 1.0)
	flashlight = lerpf(flashlight, float(cfg.get("flashlight_blend", 0.0)), a)
	carry = lerpf(carry, maxf(float(cfg.get("carry_chair_blend", 0.0)), float(cfg.get("carry_twin_blend", 0.0))), a)
	hyperfocus = lerpf(hyperfocus, float(cfg.get("hyperfocus_blend", 0.0)), a)
	panic = lerpf(panic, float(cfg.get("panic_arms_blend", 0.0)), a)
	sketch_osc = float(cfg.get("sketch_osc", 0.0))
	panic_wave = float(cfg.get("panic_wave", 0.0))
	head_yaw = lerpf(head_yaw, float(cfg.get("head_yaw_add", 0.0)), a)
	head_pitch = lerpf(head_pitch, float(cfg.get("head_pitch_add", 0.0)), a)
	spine_lean = lerpf(spine_lean, float(cfg.get("spine_lean_add", 0.0)), a)


func _process_modification_with_delta(_delta: float) -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return
	var L: Vector3 = axis_left
	var U: Vector3 = axis_up
	var F: Vector3 = axis_front

	if absf(turn_lean) > 0.001 and _bones.has("Spine"):
		_rotate_global(skel, int(_bones["Spine"]), Quaternion(F, turn_lean))
		if _bones.has("Head"):
			_rotate_global(skel, int(_bones["Head"]), Quaternion(F, -turn_lean * 0.6))
	if absf(spine_lean) > 0.001 and _bones.has("Chest"):
		_rotate_global(skel, int(_bones["Chest"]), Quaternion(L, spine_lean))

	if carry > 0.01:
		_aim(skel, "LeftUpperArm", F * 0.75 - U * 0.6 + L * 0.12, carry)
		_aim(skel, "LeftLowerArm", F + U * 0.25 - L * 0.3, carry)
		_aim(skel, "RightUpperArm", F * 0.75 - U * 0.6 - L * 0.12, carry)
		_aim(skel, "RightLowerArm", F + U * 0.25 + L * 0.3, carry)
	if hyperfocus > 0.01:
		_aim(skel, "LeftUpperArm", F * 0.45 - U * 0.85 + L * 0.15, hyperfocus)
		_aim(skel, "LeftLowerArm", F * 0.9 + U * 0.15 - L * 0.5, hyperfocus)
		_aim(skel, "RightUpperArm", F * 0.45 - U * 0.85 - L * 0.15, hyperfocus)
		_aim(skel, "RightLowerArm", F * 0.8 + U * 0.1 + L * (0.45 + sketch_osc * 0.18), hyperfocus)
	if panic > 0.01:
		_aim(skel, "LeftUpperArm", U * 0.75 + L * (0.65 + panic_wave * 0.2) + F * 0.1, panic)
		_aim(skel, "LeftLowerArm", U + L * 0.15, panic)
		_aim(skel, "RightUpperArm", U * 0.75 - L * (0.65 + panic_wave * 0.2) + F * 0.1, panic)
		_aim(skel, "RightLowerArm", U - L * 0.15, panic)
	var fl: float = flashlight * (1.0 - clampf(carry + hyperfocus + panic, 0.0, 1.0))
	if fl > 0.01:
		_aim(skel, "RightUpperArm", F * 0.7 - U * 0.55 - L * 0.12, fl)
		_aim(skel, "RightLowerArm", F - U * 0.08 + L * 0.12, fl)

	var pitch: float = head_pitch + hyperfocus * 0.32
	if _bones.has("Head") and (absf(head_yaw) > 0.001 or absf(pitch) > 0.001):
		_rotate_global(skel, int(_bones["Head"]), Quaternion(U, head_yaw) * Quaternion(L, pitch))


## Gira el hueso (en espacio del esqueleto) para que su eje apunte a `dir`, mezclado por `weight`.
func _aim(skel: Skeleton3D, bone: String, dir: Vector3, weight: float) -> void:
	if not _bones.has(bone) or not _bone_axis.has(bone) or dir.length_squared() < 0.0001:
		return
	var idx: int = int(_bones[bone])
	var gp: Basis = skel.get_bone_global_pose(idx).basis.orthonormalized()
	var cur: Vector3 = (gp * (_bone_axis[bone] as Vector3)).normalized()
	var target: Vector3 = dir.normalized()
	if cur.dot(target) > 0.9999:
		return
	var q: Quaternion = Quaternion(cur, target)
	_rotate_global(skel, idx, Quaternion.IDENTITY.slerp(q, clampf(weight, 0.0, 1.0)))


func _rotate_global(skel: Skeleton3D, idx: int, q: Quaternion) -> void:
	var gp: Basis = skel.get_bone_global_pose(idx).basis.orthonormalized()
	var new_global: Basis = Basis(q) * gp
	var parent: int = skel.get_bone_parent(idx)
	var pg: Basis = skel.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	skel.set_bone_pose_rotation(idx, (pg.inverse() * new_global).get_rotation_quaternion())
