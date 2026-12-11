class_name HumanoidAnimator
extends Node
## Animación de humanoides con AnimationTree sobre esqueletos retargeteados en la importación
## (BoneMap + SkeletonProfileHumanoid → todos comparten "%GeneralSkeleton" y nombres de hueso del perfil).
##
## Árbol:  [Loco BlendSpace1D → TimeScale] ─┐
##         [Crouch BlendSpace1D → TimeScale]┴ Blend2 (agachado) → Transition(loco | poseA | poseB) → OneShot(acción) → salida
## Las poses (sentado, en brazos, etc.) entran por dos ranuras que se alternan para hacer crossfade.
## Encima corre HumanoidOverlayModifier (linterna, cargar, cuaderno, pánico, cabeza).

const LOOP_CLIPS: Array[String] = [
	"Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Fwd", "Crouch_Idle", "Sitting_Idle", "Jump", "Push",
]
const DEFAULT_SPEEDS: Dictionary = {"walk": 0.8, "jog": 2.9, "sprint": 4.4, "crouch": 0.5}
## Velocidad natural (m/s, con la escala del modelo) de cada clip por modelo, medida sobre los
## frames de apoyo del pie. La caminata se midió mal (contacto muy corto), se toma ~42 % del trote.
const MODEL_SPEEDS: Dictionary = {
	"maximo": {"walk": 1.1, "jog": 2.63, "sprint": 3.25, "crouch": 0.55},
	"constantino": {"walk": 1.2, "jog": 2.95, "sprint": 4.4, "crouch": 0.6},
	"ladron_novato_1": {"walk": 1.55, "jog": 3.76, "sprint": 4.92, "crouch": 0.5},
	"ladron_novato_2": {"walk": 1.55, "jog": 3.76, "sprint": 4.92, "crouch": 0.5},
	"ladron_salame_1": {"walk": 1.55, "jog": 3.76, "sprint": 4.92, "crouch": 0.5},
	"ladron_fuerte_1": {"walk": 1.8, "jog": 4.37, "sprint": 5.52, "crouch": 0.7},
}

static var _cached_library: AnimationLibrary = null
static var _cached_library_path: String = ""

var is_valid: bool = false
var overlay: HumanoidOverlayModifier = null

var _tree: AnimationTree = null
var _skeleton: Skeleton3D = null
var _speeds: Dictionary = DEFAULT_SPEEDS.duplicate()
var _pose_nodes: Array[AnimationNodeAnimation] = []
var _pose_slot: int = -1
var _pose_clip: String = ""
var _action_node: AnimationNodeAnimation = null
var _oneshot: AnimationNodeOneShot = null
var _transition: AnimationNodeTransition = null
var _crouch_blend: float = 0.0
var _loco_pos: float = 0.0


## `model_key`: nombre del archivo del modelo sin extensión (elige las velocidades de MODEL_SPEEDS).
func setup(skeleton: Skeleton3D, model_key: String = "") -> bool:
	var speeds: Dictionary = MODEL_SPEEDS.get(model_key, {})
	if skeleton == null or skeleton.find_bone("Hips") < 0:
		return false
	_skeleton = skeleton
	var model_root: Node = skeleton.owner if skeleton.owner != null else skeleton.get_parent()
	var lib: AnimationLibrary = _load_library()
	if lib == null or model_root == null:
		return false
	for key: String in speeds.keys():
		_speeds[key] = maxf(0.05, float(speeds[key]))

	_tree = AnimationTree.new()
	_tree.name = "AnimTree"
	_tree.add_animation_library("", lib)
	_tree.tree_root = _build_tree()
	add_child(_tree)
	_tree.root_node = _tree.get_path_to(model_root)
	_tree.active = true

	overlay = HumanoidOverlayModifier.new()
	overlay.name = "OverlayModifier"
	skeleton.add_child(overlay)
	overlay.setup_from_skeleton(skeleton)

	set_locomotion(0.0, 0.0)
	is_valid = true
	return true


## Ejes del personaje en espacio del esqueleto (left / up / front), calculados desde el rest.
func get_char_axes() -> Dictionary:
	if overlay == null:
		return {}
	return {"left": overlay.axis_left, "up": overlay.axis_up, "front": overlay.axis_front}


## Locomoción continua: elige y mezcla Idle/Walk/Jog/Sprint según la velocidad real y ajusta
## el ritmo para que la zancada coincida con el desplazamiento (sin patinar).
func set_locomotion(speed: float, crouch_amount: float, blend_time: float = 0.18) -> void:
	if _tree == null:
		return
	speed = maxf(0.0, speed)
	var vs: float = float(_speeds["sprint"])
	_loco_pos = minf(speed, vs)
	_tree.set("parameters/Loco/blend_position", _loco_pos)
	var loco_scale: float = 1.0
	if speed > vs:
		loco_scale = speed / vs
	_tree.set("parameters/LocoSpeed/scale", clampf(loco_scale, 0.6, 1.8))

	var vc: float = float(_speeds["crouch"])
	_tree.set("parameters/Crouch/blend_position", clampf(speed / vc, 0.0, 1.0))
	_tree.set("parameters/CrouchSpeed/scale", clampf(speed / vc, 1.0, 2.2) if speed > vc else 1.0)

	_crouch_blend = clampf(crouch_amount, 0.0, 1.0)
	_tree.set("parameters/CrouchMix/blend_amount", _crouch_blend)
	if _pose_slot != -1:
		_pose_slot = -1
		_pose_clip = ""
		_transition.xfade_time = blend_time
		_tree.set("parameters/State/transition_request", "loco")


## Pose o ciclo especial (sentado, en brazos, empujar...). Hace crossfade desde lo que esté sonando.
func play_clip(clip_name: String, blend: float = 0.16, speed: float = 1.0) -> void:
	if _tree == null or not _tree.has_animation(clip_name):
		return
	_tree.set("parameters/PoseSpeed%d/scale" % maxi(_pose_slot, 0), speed)
	if clip_name == _pose_clip and _pose_slot != -1:
		return
	var next_slot: int = 0 if _pose_slot != 0 else 1
	_pose_nodes[next_slot].animation = StringName(clip_name)
	_tree.set("parameters/PoseSpeed%d/scale" % next_slot, speed)
	_tree.set("parameters/PoseSeek%d/seek_request" % next_slot, 0.0)
	_transition.xfade_time = maxf(0.0, blend)
	_tree.set("parameters/State/transition_request", "pose%d" % next_slot)
	_pose_slot = next_slot
	_pose_clip = clip_name


## Acción de una sola vez encima de lo que esté sonando (trampa, interactuar, golpe...).
func play_oneshot(clip_name: String, fade: float = 0.08, speed: float = 1.0) -> void:
	if _tree == null or not _tree.has_animation(clip_name):
		return
	_action_node.animation = StringName(clip_name)
	_oneshot.fadein_time = fade
	_oneshot.fadeout_time = maxf(0.1, fade * 1.5)
	_tree.set("parameters/ActionSpeed/scale", speed)
	_tree.set("parameters/Action/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func is_oneshot_active() -> bool:
	return _tree != null and bool(_tree.get("parameters/Action/active"))


## Pasa los valores de capas procedurales al modificador (se aplican después de la animación).
func apply_overlay(delta: float, cfg: Dictionary) -> void:
	if overlay != null:
		overlay.apply_config(delta, cfg)


func _build_tree() -> AnimationNodeBlendTree:
	var bt: AnimationNodeBlendTree = AnimationNodeBlendTree.new()

	var loco: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = float(_speeds["sprint"])
	loco.sync = true
	loco.add_blend_point(_anim("Idle"), 0.0, -1, &"idle")
	loco.add_blend_point(_anim("Walk"), float(_speeds["walk"]), -1, &"walk")
	loco.add_blend_point(_anim("Jog_Fwd"), float(_speeds["jog"]), -1, &"jog")
	loco.add_blend_point(_anim("Sprint"), float(_speeds["sprint"]), -1, &"sprint")
	bt.add_node("Loco", loco, Vector2(0, 0))
	bt.add_node("LocoSpeed", AnimationNodeTimeScale.new(), Vector2(200, 0))
	bt.connect_node("LocoSpeed", 0, "Loco")

	var crouch: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
	crouch.min_space = 0.0
	crouch.max_space = 1.0
	crouch.sync = true
	crouch.add_blend_point(_anim("Crouch_Idle"), 0.0, -1, &"idle")
	crouch.add_blend_point(_anim("Crouch_Fwd"), 1.0, -1, &"move")
	bt.add_node("Crouch", crouch, Vector2(0, 150))
	bt.add_node("CrouchSpeed", AnimationNodeTimeScale.new(), Vector2(200, 150))
	bt.connect_node("CrouchSpeed", 0, "Crouch")

	bt.add_node("CrouchMix", AnimationNodeBlend2.new(), Vector2(400, 50))
	bt.connect_node("CrouchMix", 0, "LocoSpeed")
	bt.connect_node("CrouchMix", 1, "CrouchSpeed")

	_transition = AnimationNodeTransition.new()
	_transition.add_input("loco")
	_transition.add_input("pose0")
	_transition.add_input("pose1")
	_transition.xfade_time = 0.16
	bt.add_node("State", _transition, Vector2(800, 50))
	bt.connect_node("State", 0, "CrouchMix")
	_pose_nodes.clear()
	for i: int in range(2):
		var pose: AnimationNodeAnimation = _anim("Idle")
		_pose_nodes.append(pose)
		bt.add_node("Pose%d" % i, pose, Vector2(200, 300 + i * 120))
		bt.add_node("PoseSeek%d" % i, AnimationNodeTimeSeek.new(), Vector2(400, 300 + i * 120))
		bt.add_node("PoseSpeed%d" % i, AnimationNodeTimeScale.new(), Vector2(600, 300 + i * 120))
		bt.connect_node("PoseSeek%d" % i, 0, "Pose%d" % i)
		bt.connect_node("PoseSpeed%d" % i, 0, "PoseSeek%d" % i)
		bt.connect_node("State", i + 1, "PoseSpeed%d" % i)

	_action_node = _anim("Interact")
	bt.add_node("ActionAnim", _action_node, Vector2(800, 300))
	bt.add_node("ActionSpeed", AnimationNodeTimeScale.new(), Vector2(1000, 300))
	bt.connect_node("ActionSpeed", 0, "ActionAnim")
	_oneshot = AnimationNodeOneShot.new()
	_oneshot.fadein_time = 0.08
	_oneshot.fadeout_time = 0.15
	bt.add_node("Action", _oneshot, Vector2(1200, 50))
	bt.connect_node("Action", 0, "State")
	bt.connect_node("Action", 1, "ActionSpeed")
	bt.connect_node("output", 0, "Action")
	return bt


func _anim(clip: String) -> AnimationNodeAnimation:
	var n: AnimationNodeAnimation = AnimationNodeAnimation.new()
	n.animation = StringName(clip)
	return n


static func _load_library() -> AnimationLibrary:
	var lib_path: String = ""
	if ConfigLoader.is_valid:
		lib_path = str(ConfigLoader.get_animations_config().get("humanoid_library_path", ""))
	if lib_path.is_empty() or not ResourceLoader.exists(lib_path):
		return null
	if _cached_library != null and _cached_library_path == lib_path:
		return _cached_library
	var scene: PackedScene = load(lib_path) as PackedScene
	if scene == null:
		return null
	var inst: Node = scene.instantiate()
	var players: Array[Node] = inst.find_children("*", "AnimationPlayer", true, false)
	var lib: AnimationLibrary = null
	if not players.is_empty():
		lib = (players[0] as AnimationPlayer).get_animation_library("")
	inst.free()
	if lib == null:
		return null
	for clip: String in LOOP_CLIPS:
		if lib.has_animation(clip):
			lib.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_cached_library = lib
	_cached_library_path = lib_path
	return lib
