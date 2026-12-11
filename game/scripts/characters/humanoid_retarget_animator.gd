class_name HumanoidRetargetAnimator
extends Node
## Retargeter procedural liviano para mapear clips de animación humanoide (Quaternius CC0 GLTF)
## sobre cualquier esqueleto Mixamo/Tripo sin importar escala o rest pose (A-pose / T-pose).

const BONE_MAP: Array[Dictionary] = [
	{"dst": "Hips", "src": "DEF-hips", "child_dst": "Spine", "child_src": "DEF-spine.001", "align": false},
	{"dst": "Spine", "src": "DEF-spine.001", "child_dst": "Spine1", "child_src": "DEF-spine.002", "align": false},
	{"dst": "Spine1", "src": "DEF-spine.002", "child_dst": "Spine2", "child_src": "DEF-spine.003", "align": false},
	{"dst": "Spine2", "src": "DEF-spine.003", "child_dst": "Neck", "child_src": "DEF-neck", "align": false},
	{"dst": "Neck", "src": "DEF-neck", "child_dst": "Head", "child_src": "DEF-head", "align": false},
	{"dst": "Head", "src": "DEF-head", "child_dst": "", "child_src": "", "align": false},
	{"dst": "LeftShoulder", "src": "DEF-shoulder.L", "child_dst": "LeftArm", "child_src": "DEF-upper_arm.L", "align": false},
	{"dst": "LeftArm", "src": "DEF-upper_arm.L", "child_dst": "LeftForeArm", "child_src": "DEF-forearm.L", "align": true},
	{"dst": "LeftForeArm", "src": "DEF-forearm.L", "child_dst": "LeftHand", "child_src": "DEF-hand.L", "align": true},
	{"dst": "LeftHand", "src": "DEF-hand.L", "inherit_align": "LeftForeArm", "align": false},
	{"dst": "RightShoulder", "src": "DEF-shoulder.R", "child_dst": "RightArm", "child_src": "DEF-upper_arm.R", "align": false},
	{"dst": "RightArm", "src": "DEF-upper_arm.R", "child_dst": "RightForeArm", "child_src": "DEF-forearm.R", "align": true},
	{"dst": "RightForeArm", "src": "DEF-forearm.R", "child_dst": "RightHand", "child_src": "DEF-hand.R", "align": true},
	{"dst": "RightHand", "src": "DEF-hand.R", "inherit_align": "RightForeArm", "align": false},
	{"dst": "LeftUpLeg", "src": "DEF-thigh.L", "child_dst": "LeftLeg", "child_src": "DEF-shin.L", "align": true},
	{"dst": "LeftLeg", "src": "DEF-shin.L", "child_dst": "LeftFoot", "child_src": "DEF-foot.L", "align": true},
	{"dst": "LeftFoot", "src": "DEF-foot.L", "child_dst": "", "child_src": "", "align": false},
	{"dst": "RightUpLeg", "src": "DEF-thigh.R", "child_dst": "RightLeg", "child_src": "DEF-shin.R", "align": true},
	{"dst": "RightLeg", "src": "DEF-shin.R", "child_dst": "RightFoot", "child_src": "DEF-foot.R", "align": true},
	{"dst": "RightFoot", "src": "DEF-foot.R", "child_dst": "", "child_src": "", "align": false},
]

static var _cached_lib_path: String = ""
static var _cached_lib_scene: PackedScene = null

var is_valid: bool = false
var _dst_skel: Skeleton3D = null
var _src_root: Node = null
var _src_skel: Skeleton3D = null
var _src_anim: AnimationPlayer = null

var _dst_idx_by_key: Dictionary = {}
var _src_idx_by_key: Dictionary = {}
var _dst_key_by_idx: Dictionary = {}
var _dst_rest_local_rot: Array[Quaternion] = []
var _dst_global_rest_rot: Array[Quaternion] = []
var _src_global_rest_rot: Dictionary = {}
var _align_rot_canon: Dictionary = {}

var _c_src_q: Quaternion = Quaternion.IDENTITY
var _c_dst_q: Quaternion = Quaternion.IDENTITY
var _dst_left_axis: Vector3 = Vector3.RIGHT
var _dst_up_axis: Vector3 = Vector3.UP
var _dst_front_axis: Vector3 = Vector3.BACK

var _hip_dst_idx: int = -1
var _hip_src_idx: int = -1
var _hip_dst_rest_pos: Vector3 = Vector3.ZERO
var _hip_src_rest_pos: Vector3 = Vector3.ZERO
var _hip_dst_parent_rest_q: Quaternion = Quaternion.IDENTITY
var _hip_scale_ratio: float = 0.48

var _current_clip: String = ""
var _oneshot_clip: String = ""
var _oneshot_remaining: float = 0.0
var _default_blend: float = 0.16


func setup(dst_skeleton: Skeleton3D, library_path: String = "") -> bool:
	if dst_skeleton == null:
		return false
	_dst_skel = dst_skeleton

	var lib_path: String = library_path
	if lib_path.is_empty() and ConfigLoader.is_valid:
		var anim_cfg: Dictionary = ConfigLoader.get_animations_config()
		lib_path = str(anim_cfg.get("humanoid_library_path", ""))
		_default_blend = float(anim_cfg.get("default_blend_seconds", 0.16))

	if lib_path.is_empty() or not ResourceLoader.exists(lib_path):
		return false

	if _cached_lib_scene == null or _cached_lib_path != lib_path:
		_cached_lib_scene = load(lib_path) as PackedScene
		_cached_lib_path = lib_path
	if _cached_lib_scene == null:
		return false

	var src_inst: Node = _cached_lib_scene.instantiate()
	if src_inst == null:
		return false
	src_inst.name = "RetargetSource"
	if src_inst is Node3D:
		(src_inst as Node3D).visible = false
	add_child(src_inst)
	_src_root = src_inst
	_strip_meshes_recursive(src_inst)

	_src_skel = _find_skeleton_recursive(src_inst)
	_src_anim = _find_anim_player_recursive(src_inst)
	if _src_skel == null or _src_anim == null:
		return false

	_configure_loop_modes()
	_src_anim.active = true
	_src_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	_index_bones()
	if not _dst_idx_by_key.has("Hips") or not _src_idx_by_key.has("Hips"):
		return false

	_compute_canonical_frames()
	_compute_rest_alignments()
	play_clip("Idle_Loop", 0.0, 1.0)
	is_valid = true
	return true


func play_clip(clip_name: String, blend: float = -1.0, speed: float = 1.0) -> void:
	if not is_valid or _src_anim == null:
		return
	if not _oneshot_clip.is_empty() and _oneshot_remaining > 0.0:
		return
	var target_clip: String = clip_name if _src_anim.has_animation(clip_name) else "Idle_Loop"
	if not _src_anim.has_animation(target_clip):
		return
	var b: float = _default_blend if blend < 0.0 else blend
	if _current_clip != target_clip:
		_current_clip = target_clip
		_src_anim.play(target_clip, b, speed)
	else:
		_src_anim.speed_scale = speed


func play_oneshot(clip_name: String, blend: float = 0.08, speed: float = 1.0) -> void:
	if not is_valid or _src_anim == null:
		return
	if not _src_anim.has_animation(clip_name):
		return
	var anim: Animation = _src_anim.get_animation(clip_name)
	var dur: float = anim.length / maxf(0.1, speed) if anim != null else 0.65
	_oneshot_clip = clip_name
	_oneshot_remaining = dur
	_current_clip = clip_name
	_src_anim.play(clip_name, blend, speed)


func get_char_axes() -> Dictionary:
	return {
		"left": _dst_left_axis,
		"up": _dst_up_axis,
		"front": _dst_front_axis,
	}


func apply_retargeted_pose(delta: float, overlay: Dictionary = {}) -> void:
	if not is_valid or _dst_skel == null or _src_skel == null or _src_anim == null:
		return

	if not _oneshot_clip.is_empty():
		_oneshot_remaining = maxf(0.0, _oneshot_remaining - delta)
		if _oneshot_remaining <= 0.0:
			_oneshot_clip = ""

	_src_anim.advance(maxf(0.0, delta))

	var dst_count: int = _dst_skel.get_bone_count()
	var g_cur: Array[Quaternion] = []
	g_cur.resize(dst_count)
	for b_idx: int in range(dst_count):
		var parent_idx: int = _dst_skel.get_bone_parent(b_idx)
		var p_q: Quaternion = g_cur[parent_idx] if parent_idx >= 0 else Quaternion.IDENTITY
		if _dst_key_by_idx.has(b_idx):
			var key: String = str(_dst_key_by_idx[b_idx])
			var src_idx: int = int(_src_idx_by_key[key])
			var g_src_pose: Quaternion = _src_skel.get_bone_global_pose(src_idx).basis.orthonormalized().get_rotation_quaternion()
			var g_src_rest: Quaternion = _src_global_rest_rot[key] as Quaternion
			var delta_src_canon: Quaternion = _c_src_q.inverse() * (g_src_pose * g_src_rest.inverse()) * _c_src_q
			var align_q: Quaternion = _align_rot_canon.get(key, Quaternion.IDENTITY) as Quaternion
			var target_canon: Quaternion = (delta_src_canon * align_q).normalized()
			target_canon = _apply_canonical_overlay(key, target_canon, align_q, overlay)

			var target_world_delta: Quaternion = _c_dst_q * target_canon * _c_dst_q.inverse()
			var g_dst_rest: Quaternion = _dst_global_rest_rot[b_idx]
			var g_dst_desired: Quaternion = (target_world_delta * g_dst_rest).normalized()
			var local_rot: Quaternion = (p_q.inverse() * g_dst_desired).normalized()
			_dst_skel.set_bone_pose_rotation(b_idx, local_rot)
			g_cur[b_idx] = g_dst_desired
		else:
			g_cur[b_idx] = (p_q * _dst_rest_local_rot[b_idx]).normalized()

	if _hip_dst_idx >= 0 and _hip_src_idx >= 0:
		var src_hip_pos: Vector3 = _src_skel.get_bone_pose_position(_hip_src_idx)
		var hip_delta_src: Vector3 = src_hip_pos - _hip_src_rest_pos
		var hip_canon: Vector3 = _c_src_q.inverse() * hip_delta_src
		# Cancel forward root-motion Z drift while keeping natural vertical bob & lateral sway.
		var scaled_canon: Vector3 = Vector3(
			hip_canon.x * _hip_scale_ratio,
			hip_canon.y * _hip_scale_ratio,
			0.0
		)
		var extra_drop: float = float(overlay.get("hip_drop", 0.0))
		scaled_canon.y -= extra_drop
		var hip_delta_world: Vector3 = _c_dst_q * scaled_canon
		var hip_delta_local: Vector3 = _hip_dst_parent_rest_q.inverse() * hip_delta_world
		_dst_skel.set_bone_pose_position(_hip_dst_idx, _hip_dst_rest_pos + hip_delta_local)


func _apply_canonical_overlay(key: String, base_q: Quaternion, align_q: Quaternion, overlay: Dictionary) -> Quaternion:
	var out_q: Quaternion = base_q

	var fl_blend: float = float(overlay.get("flashlight_blend", 0.0))
	if fl_blend > 0.01:
		if key == "RightArm":
			var target_r: Quaternion = (Quaternion(Vector3.RIGHT, -0.42) * Quaternion(Vector3.BACK, 1.32) * align_q).normalized()
			out_q = out_q.slerp(target_r, clampf(fl_blend, 0.0, 1.0))
		elif key == "RightForeArm":
			var target_rf: Quaternion = (Quaternion(Vector3.RIGHT, -1.48) * Quaternion(Vector3.BACK, 1.32) * align_q).normalized()
			out_q = out_q.slerp(target_rf, clampf(fl_blend, 0.0, 1.0))

	var carry_chair: float = float(overlay.get("carry_chair_blend", 0.0))
	var carry_twin: float = float(overlay.get("carry_twin_blend", 0.0))
	var two_hand: float = maxf(carry_chair, carry_twin)
	if two_hand > 0.01:
		if key == "LeftArm":
			var tl: Quaternion = (Quaternion(Vector3.UP, -0.25) * Quaternion(Vector3.RIGHT, -0.95) * Quaternion(Vector3.BACK, -1.24) * align_q).normalized()
			out_q = out_q.slerp(tl, clampf(two_hand, 0.0, 1.0))
		elif key == "LeftForeArm":
			var tlf: Quaternion = (Quaternion(Vector3.UP, -0.18) * Quaternion(Vector3.RIGHT, -1.78) * Quaternion(Vector3.BACK, -1.24) * align_q).normalized()
			out_q = out_q.slerp(tlf, clampf(two_hand, 0.0, 1.0))
		elif key == "RightArm":
			var tr_q: Quaternion = (Quaternion(Vector3.UP, 0.25) * Quaternion(Vector3.RIGHT, -0.95) * Quaternion(Vector3.BACK, 1.24) * align_q).normalized()
			out_q = out_q.slerp(tr_q, clampf(two_hand, 0.0, 1.0))
		elif key == "RightForeArm":
			var trf: Quaternion = (Quaternion(Vector3.UP, 0.18) * Quaternion(Vector3.RIGHT, -1.78) * Quaternion(Vector3.BACK, 1.24) * align_q).normalized()
			out_q = out_q.slerp(trf, clampf(two_hand, 0.0, 1.0))

	var hf: float = float(overlay.get("hyperfocus_blend", 0.0))
	if hf > 0.01:
		var osc: float = float(overlay.get("sketch_osc", 0.0))
		if key == "LeftArm":
			var hl: Quaternion = (Quaternion(Vector3.UP, -0.32) * Quaternion(Vector3.RIGHT, -0.82) * Quaternion(Vector3.BACK, -1.28) * align_q).normalized()
			out_q = out_q.slerp(hl, clampf(hf, 0.0, 1.0))
		elif key == "LeftForeArm":
			var hlf: Quaternion = (Quaternion(Vector3.UP, -0.38) * Quaternion(Vector3.RIGHT, -1.75) * Quaternion(Vector3.BACK, -1.28) * align_q).normalized()
			out_q = out_q.slerp(hlf, clampf(hf, 0.0, 1.0))
		elif key == "RightArm":
			var hr: Quaternion = (Quaternion(Vector3.UP, 0.28 + osc * 0.10) * Quaternion(Vector3.RIGHT, -0.88) * Quaternion(Vector3.BACK, 1.28) * align_q).normalized()
			out_q = out_q.slerp(hr, clampf(hf, 0.0, 1.0))
		elif key == "RightForeArm":
			var hrf: Quaternion = (Quaternion(Vector3.UP, 0.42 + osc * 0.22) * Quaternion(Vector3.RIGHT, -1.72 + osc * 0.12) * Quaternion(Vector3.BACK, 1.28) * align_q).normalized()
			out_q = out_q.slerp(hrf, clampf(hf, 0.0, 1.0))
		elif key == "Head":
			var h_tilt: Quaternion = (Quaternion(Vector3.RIGHT, 0.34) * out_q).normalized()
			out_q = out_q.slerp(h_tilt, clampf(hf, 0.0, 1.0))

	var panic: float = float(overlay.get("panic_arms_blend", 0.0))
	if panic > 0.01:
		var wave: float = float(overlay.get("panic_wave", 0.0))
		if key == "LeftArm":
			var pl: Quaternion = (Quaternion(Vector3.BACK, 0.95 + wave * 0.22) * align_q).normalized()
			out_q = out_q.slerp(pl, clampf(panic, 0.0, 1.0))
		elif key == "LeftForeArm":
			var plf: Quaternion = (Quaternion(Vector3.BACK, 1.15) * align_q).normalized()
			out_q = out_q.slerp(plf, clampf(panic, 0.0, 1.0))
		elif key == "RightArm":
			var pr: Quaternion = (Quaternion(Vector3.BACK, -0.95 - wave * 0.22) * align_q).normalized()
			out_q = out_q.slerp(pr, clampf(panic, 0.0, 1.0))
		elif key == "RightForeArm":
			var prf: Quaternion = (Quaternion(Vector3.BACK, -1.15) * align_q).normalized()
			out_q = out_q.slerp(prf, clampf(panic, 0.0, 1.0))

	if key == "Head":
		var h_yaw: float = float(overlay.get("head_yaw_add", 0.0))
		var h_pitch: float = float(overlay.get("head_pitch_add", 0.0))
		if absf(h_yaw) > 0.001 or absf(h_pitch) > 0.001:
			out_q = (Quaternion(Vector3.UP, h_yaw) * Quaternion(Vector3.RIGHT, h_pitch) * out_q).normalized()

	return out_q


func _configure_loop_modes() -> void:
	for anim_name: StringName in _src_anim.get_animation_list():
		var name_str: String = String(anim_name)
		var anim: Animation = _src_anim.get_animation(anim_name)
		if anim == null:
			continue
		if name_str.ends_with("_Loop"):
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE


func _index_bones() -> void:
	_dst_idx_by_key.clear()
	_src_idx_by_key.clear()
	_dst_key_by_idx.clear()
	_src_global_rest_rot.clear()

	var dst_count: int = _dst_skel.get_bone_count()
	_dst_rest_local_rot.resize(dst_count)
	_dst_global_rest_rot.resize(dst_count)
	for i: int in range(dst_count):
		_dst_rest_local_rot[i] = _dst_skel.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
		_dst_global_rest_rot[i] = _dst_skel.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()

	for entry: Dictionary in BONE_MAP:
		var dst_key: String = str(entry["dst"])
		var src_name: String = str(entry["src"])
		var s_idx: int = _src_skel.find_bone(src_name)
		if s_idx >= 0:
			_src_idx_by_key[dst_key] = s_idx
			_src_global_rest_rot[dst_key] = _src_skel.get_bone_global_rest(s_idx).basis.orthonormalized().get_rotation_quaternion()

		for d_i: int in range(dst_count):
			var b_name: String = _dst_skel.get_bone_name(d_i)
			if b_name.ends_with(":" + dst_key) or b_name.ends_with("_" + dst_key) or b_name == dst_key:
				_dst_idx_by_key[dst_key] = d_i
				if _src_idx_by_key.has(dst_key):
					_dst_key_by_idx[d_i] = dst_key
				break

	if _dst_idx_by_key.has("Hips"):
		_hip_dst_idx = int(_dst_idx_by_key["Hips"])
		_hip_dst_rest_pos = _dst_skel.get_bone_rest(_hip_dst_idx).origin
		var hp: int = _dst_skel.get_bone_parent(_hip_dst_idx)
		_hip_dst_parent_rest_q = _dst_global_rest_rot[hp] if hp >= 0 else Quaternion.IDENTITY
	if _src_idx_by_key.has("Hips"):
		_hip_src_idx = int(_src_idx_by_key["Hips"])
		_hip_src_rest_pos = _src_skel.get_bone_rest(_hip_src_idx).origin


func _compute_canonical_frames() -> void:
	var src_hips: Vector3 = _src_skel.get_bone_global_rest(int(_src_idx_by_key["Hips"])).origin
	var src_head: Vector3 = _src_skel.get_bone_global_rest(int(_src_idx_by_key["Head"])).origin if _src_idx_by_key.has("Head") else src_hips + Vector3.UP * 0.6
	var src_up: Vector3 = (src_head - src_hips).normalized()
	var src_la: Vector3 = _src_skel.get_bone_global_rest(int(_src_idx_by_key["LeftArm"])).origin if _src_idx_by_key.has("LeftArm") else Vector3.RIGHT
	var src_ra: Vector3 = _src_skel.get_bone_global_rest(int(_src_idx_by_key["RightArm"])).origin if _src_idx_by_key.has("RightArm") else Vector3.LEFT
	var src_left: Vector3 = (src_la - src_ra).normalized()
	var src_front: Vector3 = src_left.cross(src_up).normalized()
	var c_src: Basis = Basis(src_left, src_up, src_front).orthonormalized()
	_c_src_q = c_src.get_rotation_quaternion()

	var dst_hips: Vector3 = _dst_skel.get_bone_global_rest(int(_dst_idx_by_key["Hips"])).origin
	var dst_head: Vector3 = _dst_skel.get_bone_global_rest(int(_dst_idx_by_key["Head"])).origin if _dst_idx_by_key.has("Head") else dst_hips + Vector3.UP * 0.3
	_dst_up_axis = (dst_head - dst_hips).normalized()
	if _dst_up_axis.length_squared() < 0.01:
		_dst_up_axis = Vector3.UP
	var dst_la: Vector3 = _dst_skel.get_bone_global_rest(int(_dst_idx_by_key["LeftArm"])).origin if _dst_idx_by_key.has("LeftArm") else Vector3.LEFT
	var dst_ra: Vector3 = _dst_skel.get_bone_global_rest(int(_dst_idx_by_key["RightArm"])).origin if _dst_idx_by_key.has("RightArm") else Vector3.RIGHT
	_dst_left_axis = (dst_la - dst_ra).normalized()
	if _dst_left_axis.length_squared() < 0.01:
		_dst_left_axis = Vector3.LEFT
	_dst_front_axis = _dst_left_axis.cross(_dst_up_axis).normalized()
	var c_dst: Basis = Basis(_dst_left_axis, _dst_up_axis, _dst_front_axis).orthonormalized()
	_c_dst_q = c_dst.get_rotation_quaternion()

	if _dst_idx_by_key.has("LeftFoot") and _src_idx_by_key.has("LeftFoot"):
		var dst_lf: Vector3 = _dst_skel.get_bone_global_rest(int(_dst_idx_by_key["LeftFoot"])).origin
		var src_lf: Vector3 = _src_skel.get_bone_global_rest(int(_src_idx_by_key["LeftFoot"])).origin
		var dst_leg_h: float = absf((dst_hips - dst_lf).dot(_dst_up_axis))
		var src_leg_h: float = absf((src_hips - src_lf).dot(src_up))
		if src_leg_h > 0.1 and dst_leg_h > 0.05:
			_hip_scale_ratio = dst_leg_h / src_leg_h


func _compute_rest_alignments() -> void:
	_align_rot_canon.clear()
	for entry: Dictionary in BONE_MAP:
		var key: String = str(entry["dst"])
		if not bool(entry.get("align", false)):
			continue
		var child_key: String = str(entry.get("child_dst", ""))
		if child_key.is_empty():
			continue
		if not _dst_idx_by_key.has(key) or not _dst_idx_by_key.has(child_key):
			continue
		if not _src_idx_by_key.has(key) or not _src_idx_by_key.has(child_key):
			continue

		var dst_p0: Vector3 = _dst_skel.get_bone_global_rest(int(_dst_idx_by_key[key])).origin
		var dst_p1: Vector3 = _dst_skel.get_bone_global_rest(int(_dst_idx_by_key[child_key])).origin
		var src_p0: Vector3 = _src_skel.get_bone_global_rest(int(_src_idx_by_key[key])).origin
		var src_p1: Vector3 = _src_skel.get_bone_global_rest(int(_src_idx_by_key[child_key])).origin

		var d_dst_c: Vector3 = (_c_dst_q.inverse() * (dst_p1 - dst_p0)).normalized()
		var d_src_c: Vector3 = (_c_src_q.inverse() * (src_p1 - src_p0)).normalized()
		if d_dst_c.length_squared() > 0.01 and d_src_c.length_squared() > 0.01:
			_align_rot_canon[key] = Quaternion(d_dst_c, d_src_c).normalized()

	for entry: Dictionary in BONE_MAP:
		var key: String = str(entry["dst"])
		var inh: String = str(entry.get("inherit_align", ""))
		if not inh.is_empty() and _align_rot_canon.has(inh):
			_align_rot_canon[key] = _align_rot_canon[inh]


func _strip_meshes_recursive(node: Node) -> void:
	for ch: Node in node.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).visible = false
			ch.queue_free()
		else:
			_strip_meshes_recursive(ch)


func _find_skeleton_recursive(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton_recursive(ch)
		if found != null:
			return found
	return null


func _find_anim_player_recursive(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch: Node in node.get_children():
		var found: AnimationPlayer = _find_anim_player_recursive(ch)
		if found != null:
			return found
	return null
