class_name HumanoidAnimator
extends Node
## Animación de humanoides con AnimationTree sobre esqueletos retargeteados en la importación
## (BoneMap + SkeletonProfileHumanoid → todos comparten "%GeneralSkeleton" y nombres de hueso del perfil).
##
## Árbol:  Idle ─────────────────────────────┐
##         Walk→TS ┐                          │
##         Jog→TS  ┴ Blend2 ┐                 ├ Blend2 (moverse) ┐
##         Sprint→TS ───────┴ Blend2 ─────────┘                  ├ Blend2 (agachado) → Transition(loco | poseA | poseB) → OneShot(acción)
##         Crouch_Idle ┐                                         │
##         Crouch_Fwd→TS ┴ Blend2 ───────────────────────────────┘
## Cada paso (caminar / trotar / correr / agachado) tiene su propio TimeScale = velocidad real ÷
## velocidad natural del clip, así el pie apoyado no patina; las mezclas entre pasos ocurren en
## franjas cortas de velocidad. Las poses entran por dos ranuras que se alternan para hacer crossfade.
## Encima corre HumanoidOverlayModifier (linterna, cargar, cuaderno, pánico, cabeza, inclinación).

const LOOP_CLIPS: Array[String] = [
	"Idle", "Walk", "Jog_Fwd", "Sprint", "Crouch_Fwd", "Crouch_Idle", "Sitting_Idle", "Push",
]
const DEFAULT_SPEEDS: Dictionary = {"walk": 0.7, "jog": 3.9, "sprint": 5.8, "crouch": 0.4}
## Velocidad natural (m/s, con la escala del modelo) a la que avanza cada clip. Se midió simulando
## el avance y buscando la velocidad que deja quieto el pie apoyado; trote y carrera escalan con la
## altura de cadera (≈ 5.6× y 8.3×), lo que permite completar los modelos con medición ruidosa.
## Agachado y carrera de Máximo se calibraron además en el juego (mínimo deslizamiento del pie).
const MODEL_SPEEDS: Dictionary = {
	"maximo": {"walk": 0.55, "jog": 3.0, "sprint": 4.4, "crouch": 0.38},
	"constantino": {"walk": 0.6, "jog": 3.15, "sprint": 4.6, "crouch": 0.40},
	"ladron_novato_1": {"walk": 0.74, "jog": 3.9, "sprint": 5.8, "crouch": 0.50},
	"ladron_novato_2": {"walk": 0.82, "jog": 4.25, "sprint": 6.3, "crouch": 0.55},
	"ladron_salame_1": {"walk": 0.76, "jog": 4.1, "sprint": 6.1, "crouch": 0.55},
	"ladron_fuerte_1": {"walk": 0.93, "jog": 5.0, "sprint": 7.4, "crouch": 0.66},
	"ladron_acrobata": {"walk": 0.82, "jog": 4.25, "sprint": 6.3, "crouch": 0.55},
	"ladron_cerebro": {"walk": 0.86, "jog": 4.46, "sprint": 6.61, "crouch": 0.58},
	"ladron_jefe": {"walk": 0.93, "jog": 5.0, "sprint": 7.4, "crouch": 0.66},
}
## Cuánto se puede acelerar/frenar cada clip antes de pasar a otro paso.
const WALK_MAX_SCALE: float = 3.2
const JOG_MIN_SCALE: float = 0.55
const JOG_MAX_SCALE: float = 1.12
const SPRINT_MAX_SCALE: float = 1.6
const CROUCH_MAX_SCALE: float = 3.5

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
var _speed_smooth: float = 0.0
var _speed_target: float = 0.0
var _crouch_target: float = 0.0
var _prev_yaw: float = 0.0
var _turn_lean: float = 0.0
var _cycle_lengths := Vector3.ZERO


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
	if model_key.begins_with("ladron_"):
		overlay.gait = preload("res://scripts/enemies/thief_stride.gd").new(skeleton,model_key)
		_cycle_lengths = Vector3(lib.get_animation("Walk").length,lib.get_animation("Jog_Fwd").length,lib.get_animation("Sprint").length)

	# La Transition arranca sin estado (índice -1) y entonces no sale nada: se fija "loco".
	_transition.xfade_time = 0.0
	_tree.set("parameters/State/transition_request", "loco")
	set_locomotion(0.0, 0.0)
	is_valid = true
	return true


## Ejes del personaje en espacio del esqueleto (left / up / front), calculados desde el rest.
func get_char_axes() -> Dictionary:
	if overlay == null:
		return {}
	return {"left": overlay.axis_left, "up": overlay.axis_up, "front": overlay.axis_front}


## Locomoción continua. Guarda la velocidad real y el agachado; el árbol se actualiza en
## `_process` con valores suavizados (sin saltos si la IA varía la velocidad cuadro a cuadro).
func set_locomotion(speed: float, crouch_amount: float, blend_time: float = 0.18) -> void:
	if _tree == null:
		return
	_speed_target = maxf(0.0, speed)
	_crouch_target = clampf(crouch_amount, 0.0, 1.0)
	if _pose_slot != -1:
		_pose_slot = -1
		_pose_clip = ""
		_transition.xfade_time = blend_time
		_tree.set("parameters/State/transition_request", "loco")


func _process(delta: float) -> void:
	if _tree == null:
		return
	# Acelerar rápido, frenar un poco más suave (el último paso no se corta en seco).
	var rate: float = 14.0 if _speed_target > _speed_smooth else 9.0
	_speed_smooth = lerpf(_speed_smooth, _speed_target, clampf(rate * delta, 0.0, 1.0))
	_crouch_blend = lerpf(_crouch_blend, _crouch_target, clampf(10.0 * delta, 0.0, 1.0))
	if overlay.gait:
		overlay.gait.advance(delta,_speed_target,0. if _pose_slot!=-1 else 1.-_crouch_blend)
	_update_gait(_speed_smooth)
	_update_turn_lean(delta)


func _update_gait(speed: float) -> void:
	var vw: float = float(_speeds["walk"])
	var vj: float = float(_speeds["jog"])
	var vs: float = float(_speeds["sprint"])
	var vc: float = float(_speeds["crouch"])

	# Quieto → moverse: entra caminando aunque la velocidad sea baja.
	var move: float = smoothstep(0.04, 0.3, speed)
	# Caminar hasta ~3.2× su ritmo (caminata apurada); después trote. Trote hasta ~1.1×; después
	# carrera. Así la patrulla de los ladrones (≈2–2.3 m/s) es caminar y la persecución, trotar, y
	# ninguna velocidad habitual cae en la franja de mezcla (dos ciclos con distinta fase patinan).
	var walk_top: float = minf(vw * WALK_MAX_SCALE, vj * 0.7)
	var w2j: float = smoothstep(walk_top, walk_top * 1.12, speed)
	var jog_top: float = minf(vj * JOG_MAX_SCALE, vs * 0.85)
	# Franja corta: mezclar dos ciclos con distinta fase hace que ningún pie quede apoyado.
	var j2s: float = smoothstep(jog_top, jog_top * 1.08, speed)

	_tree.set("parameters/Move/blend_amount", move)
	_tree.set("parameters/WalkJog/blend_amount", w2j)
	_tree.set("parameters/RunMix/blend_amount", j2s)
	if overlay.gait:
		# Un ciclo de dos pasos por clip. Evitar que el trote ralentice los hombros.
		var cycles: float = overlay.gait.cadence*.5
		_tree.set("parameters/WalkSpeed/scale",cycles*_cycle_lengths.x)
		_tree.set("parameters/JogSpeed/scale",cycles*_cycle_lengths.y)
		_tree.set("parameters/SprintSpeed/scale",cycles*_cycle_lengths.z)
	else:
		_tree.set("parameters/WalkSpeed/scale", clampf(speed / vw, 0.75, WALK_MAX_SCALE * 1.3))
		_tree.set("parameters/JogSpeed/scale", clampf(speed / vj, JOG_MIN_SCALE * 0.9, JOG_MAX_SCALE * 1.08))
		_tree.set("parameters/SprintSpeed/scale", clampf(speed / vs, 0.7, SPRINT_MAX_SCALE))

	_tree.set("parameters/CrouchMove/blend_amount", smoothstep(0.04, 0.25, speed))
	_tree.set("parameters/CrouchSpeed/scale", clampf(speed / vc, 0.8, CROUCH_MAX_SCALE))
	_tree.set("parameters/CrouchMix/blend_amount", _crouch_blend)


## Se inclina hacia adentro de la curva al girar en movimiento.
func _update_turn_lean(delta: float) -> void:
	if overlay == null or _skeleton == null or delta <= 0.0:
		return
	var yaw: float = _skeleton.global_basis.get_euler().y
	var rate: float = angle_difference(_prev_yaw, yaw) / delta
	_prev_yaw = yaw
	var moving: float = clampf(_speed_smooth / 2.0, 0.0, 1.0) * (1.0 - _crouch_blend * 0.6)
	var target: float = clampf(-rate * 0.05 * moving, -0.22, 0.22)
	_turn_lean = lerpf(_turn_lean, target, clampf(8.0 * delta, 0.0, 1.0))
	overlay.turn_lean = _turn_lean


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

	var x: int = 0
	for gait: Array in [["Walk", "WalkSpeed"], ["Jog_Fwd", "JogSpeed"], ["Sprint", "SprintSpeed"], ["Crouch_Fwd", "CrouchSpeed"]]:
		bt.add_node(str(gait[0]) + "Anim", _anim(str(gait[0])), Vector2(0, x * 120))
		bt.add_node(str(gait[1]), AnimationNodeTimeScale.new(), Vector2(200, x * 120))
		bt.connect_node(str(gait[1]), 0, str(gait[0]) + "Anim")
		x += 1
	bt.add_node("IdleAnim", _anim("Idle"), Vector2(0, -150))
	bt.add_node("CrouchIdleAnim", _anim("Crouch_Idle"), Vector2(0, 520))

	bt.add_node("WalkJog", AnimationNodeBlend2.new(), Vector2(400, 60))
	bt.connect_node("WalkJog", 0, "WalkSpeed")
	bt.connect_node("WalkJog", 1, "JogSpeed")
	bt.add_node("RunMix", AnimationNodeBlend2.new(), Vector2(560, 120))
	bt.connect_node("RunMix", 0, "WalkJog")
	bt.connect_node("RunMix", 1, "SprintSpeed")
	bt.add_node("Move", AnimationNodeBlend2.new(), Vector2(720, 0))
	bt.connect_node("Move", 0, "IdleAnim")
	bt.connect_node("Move", 1, "RunMix")

	bt.add_node("CrouchMove", AnimationNodeBlend2.new(), Vector2(400, 480))
	bt.connect_node("CrouchMove", 0, "CrouchIdleAnim")
	bt.connect_node("CrouchMove", 1, "CrouchSpeed")

	bt.add_node("CrouchMix", AnimationNodeBlend2.new(), Vector2(880, 200))
	bt.connect_node("CrouchMix", 0, "Move")
	bt.connect_node("CrouchMix", 1, "CrouchMove")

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
