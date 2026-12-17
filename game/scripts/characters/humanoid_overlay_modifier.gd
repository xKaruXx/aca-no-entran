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
var held: float = 0.0
var struggle: float = 0.0
var held_time: float = 0.0
var slip_progress: float = 0.0
var working := 0.0
var work_wave := 0.0
var reach_height := 0.0
var pack_progress := 0.0
var jump_bend := 0.
var jump_lift := 0.
var vault := 0.0
var precise := false
var hyperfocus: float = 0.0
var panic: float = 0.0
var sketch_osc: float = 0.0
var show_page := 0.
var panic_wave: float = 0.0
var head_yaw: float = 0.0
var head_pitch: float = 0.0
var head_roll := 0.
var chest_lift := 0.
var chest_turn := 0.
var shoulder_lift := 0.
var beckon := 0.
var point := 0.
var regain := 0.
var footing_side := 1.
var crawl := 0.0
var kneel := 0.0
var hop := 0.0
var chair_weight := 0.
var pickup := 0.
var pickup_height := 0.
var lid_reach := 0.
var lid_grip := Vector3.ZERO
var take_reach := 0.
var take_grip := Vector3.ZERO
var reaction := ""
var reaction_strength := 0.
var reaction_time := 0.
var shrug := 0.
var beat := 0.
var guarding := 0.
var look_ahead := 0.
var gait: RefCounted
var taunt := 0.

var stride := 0.0
var spine_lean: float = 0.0
var brace_lid := 0.
## Inclinación lateral (rad) hacia adentro de la curva; la pone HumanoidAnimator.
var turn_lean: float = 0.0

var _bones: Dictionary = {}
const Hand := preload("res://scripts/characters/articulated_hand.gd")
var hands: Dictionary[String,Hand] = {}
var contacts: Dictionary = {}
var holding_torch := false
var hand_light: Node3D
var body_contacts := preload("res://scripts/characters/body_contacts.gd").new()
var footing: Dictionary = {}
var treads: Dictionary = {}
## Eje del hueso (hacia su hijo) en espacio local del hueso.
var _bone_axis: Dictionary = {}


func setup_from_skeleton(skel: Skeleton3D) -> void:
	for side in ["Left","Right"]:
		hands[side] = Hand.new(skel,side)
	for b: String in ["Hips", "Spine", "Chest", "Neck", "Head", "LeftShoulder", "RightShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
			"RightUpperArm", "RightLowerArm", "RightHand", "RightMiddleProximal",
			"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]:
		var idx: int = skel.find_bone(b)
		if idx >= 0:
			_bones[b] = idx
	var child_of: Dictionary = {"LeftUpperArm": "LeftLowerArm", "LeftLowerArm": "LeftHand",
		"RightUpperArm": "RightLowerArm", "RightLowerArm": "RightHand",
		"LeftUpperLeg": "LeftLowerLeg", "LeftLowerLeg": "LeftFoot",
		"RightUpperLeg": "RightLowerLeg", "RightLowerLeg": "RightFoot"}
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
	footing = cfg.get("floor",{})
	treads = cfg.get("treads",{})
	contacts = cfg.get("contacts",{})
	holding_torch = cfg.get("holding_torch",false)
	var a: float = clampf(12.0 * delta, 0.0, 1.0)
	brace_lid = cfg.get("brace_lid",move_toward(brace_lid,0.,delta*6.))
	flashlight = lerpf(flashlight, float(cfg.get("flashlight_blend", 0.0)), a)
	carry = lerpf(carry, maxf(float(cfg.get("carry_chair_blend", 0.0)), float(cfg.get("carry_twin_blend", 0.0))), a)
	held = lerpf(held, 1.0 if cfg.get("held", false) else 0.0, a)
	struggle = lerpf(struggle, 1.0 if cfg.get("struggling", false) else 0.0, a)
	held_time = held_time + delta if held > 0.01 else 0.0
	slip_progress = float(cfg.get("slip_progress", 0.0))
	working = lerpf(working, 1.0 if cfg.get("working", false) else 0.0, a)
	work_wave = float(cfg.get("work_wave", 0.0))
	reach_height = float(cfg.get("reach_height", 0.0))
	pack_progress = float(cfg.get("pack_progress", 0.0))
	jump_bend = cfg.get("jump_bend",0.)
	jump_lift = cfg.get("jump_lift",0.)
	vault = float(cfg.get("vault", 0.0))
	precise = cfg.get("precise", false)
	hyperfocus = lerpf(hyperfocus, float(cfg.get("hyperfocus_blend", 0.0)), a)
	panic = lerpf(panic, float(cfg.get("panic_arms_blend", 0.0)), a)
	sketch_osc = float(cfg.get("sketch_osc", 0.0))
	show_page = lerpf(show_page,float(cfg.get("show_page",0.)),a)
	panic_wave = float(cfg.get("panic_wave", 0.0))
	chair_weight = cfg.get("chair_weight",0.)
	pickup = cfg.get("pickup",0.)
	pickup_height = cfg.get("pickup_height",0.)
	lid_reach = cfg.get("lid_reach",0.)
	lid_grip = cfg.get("lid_grip",Vector3.ZERO)
	take_reach = cfg.get("take_reach",0.)
	take_grip = cfg.get("take_grip",Vector3.ZERO)
	var new_id: String = cfg.get("reaction","")
	if new_id != "":
		reaction = new_id
		reaction_time = cfg.get("reaction_time",0.)
	reaction_strength = lerpf(reaction_strength,0. if new_id.is_empty() else float(cfg.get("reaction_weight",1.)),a)
	shrug = cfg.get("shrug",0.)
	beat += delta
	guarding = lerpf(guarding,float(cfg.get("guarding",0.)),a)
	look_ahead = lerpf(look_ahead,float(cfg.get("look_ahead",0.)),a)
	taunt = lerpf(taunt,float(cfg.get("taunt",0.)),a)
	hop = lerpf(hop, float(cfg.get("hop",0)), a)
	crawl = lerpf(crawl, float(cfg.get("crawl", 0.0)), a)
	kneel = cfg.get("kneel",0.)
	stride = lerpf(stride, float(cfg.get("stride", 0.0)), a)
	head_yaw = lerpf(head_yaw, float(cfg.get("head_yaw_add", 0.0)), a)
	head_pitch = lerpf(head_pitch, float(cfg.get("head_pitch_add", 0.0)), a)
	head_roll = cfg.get("head_roll",0.)
	chest_lift = cfg.get("chest_lift",0.)
	chest_turn = cfg.get("chest_turn",0.)
	shoulder_lift = cfg.get("shoulder_lift",0.)
	beckon = cfg.get("beckon",0.)
	point = cfg.get("point",0.)
	regain = cfg.get("regain",0.)
	footing_side = cfg.get("footing_side",1.)
	spine_lean = lerpf(spine_lean, float(cfg.get("spine_lean_add", 0.0)), a)


func _process_modification_with_delta(delta: float) -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return
	var L: Vector3 = axis_left
	var U: Vector3 = axis_up
	var F: Vector3 = axis_front
	if gait:
		gait.pose(skel,self)

	if absf(turn_lean) > 0.001 and _bones.has("Spine"):
		_rotate_global(skel, int(_bones["Spine"]), Quaternion(F, turn_lean))
		if _bones.has("Head"):
			_rotate_global(skel, int(_bones["Head"]), Quaternion(F, -turn_lean * 0.6))
	if absf(spine_lean) > 0.001 and _bones.has("Chest"):
		_rotate_global(skel, int(_bones["Chest"]), Quaternion(L, spine_lean))
	if gait and gait.weight > .01 and _bones.has("Chest"):
		# Los hombros contrarrotan el paso aun en el cruce entre dos clips.
		var chest := skel.get_bone_global_pose(_bones.Chest).basis.orthonormalized()
		var slope := asin(clampf(-chest.z.y,-1.,1.))
		var run := smoothstep(1.2,2.1,gait.speed)
		var balance: float = gait.weight
		var lean := .094+.139*run+.42*spine_lean
		var counter := .105*cos(TAU*gait.phase)
		_rotate_global(skel,_bones.Chest,Quaternion(L,(lean-slope)*.8*balance))
		# El clip de trote gira también las clavículas, por eso la referencia son
		# los dos hombros reales, en lugar de la orientación del hueso del pecho.
		var shoulders := skel.get_bone_global_pose(_bones.RightUpperArm).origin.direction_to(skel.get_bone_global_pose(_bones.LeftUpperArm).origin)
		var aligned := Vector3(cos(counter),0.,-sin(counter))
		var untwist := Quaternion.IDENTITY.slerp(Quaternion(shoulders,aligned),.79*balance)
		_rotate_global(skel,_bones.Chest,untwist)
		_rotate_global(skel,_bones.Head,untwist.inverse())

	# El cuello compensa parte del vaivén de la caja torácica. Esta capa
	# va antes de los apoyos y las manos, para no arrastrar los contactos.
	if _bones.has("Chest") and (absf(chest_lift)+absf(chest_turn)>.001):
		_rotate_global(skel,_bones.Chest,Quaternion(U,chest_turn)*Quaternion(L,chest_lift))
		if _bones.has("Head"):
			_rotate_global(skel,_bones.Head,Quaternion(L,-.66*chest_lift))
	if absf(shoulder_lift)>.001 and _bones.has("LeftShoulder") and _bones.has("RightShoulder"):
		_rotate_global(skel,_bones.LeftShoulder,Quaternion(F,shoulder_lift))
		_rotate_global(skel,_bones.RightShoulder,Quaternion(F,-shoulder_lift))
	if hop > .005 and _bones.has("Hips") and _bones.has("LeftUpperLeg") and _bones.has("LeftLowerLeg"):
		var lift := skel.get_bone_global_pose(_bones.Hips)
		lift.origin += U * (.069 * hop)
		skel.set_bone_global_pose(_bones.Hips, lift)
		var sore_foot := maxf(hop,.65*reaction_strength)
		_rotate_global(skel,_bones.LeftUpperLeg,Quaternion(L,-.85*sore_foot))
		_rotate_global(skel,_bones.LeftLowerLeg,Quaternion(L,1.4*sore_foot))
	var low := maxf(kneel,crawl)
	if low > 0.01 and _bones.has("Hips"):
		# Rodillas al piso, manos alternadas y mirada hacia la salida.
		var hips: int = _bones.Hips
		var hip := skel.get_bone_global_pose(hips)
		var height := skel.get_bone_global_rest(hips).origin.dot(U)
		hip.origin += U * (height * 0.53 - hip.origin.dot(U)) * low
		skel.set_bone_global_pose(hips, hip)
		var back := skel.get_bone_global_pose(_bones.Head).origin - hip.origin
		var angle := atan2(back.dot(F), back.dot(U))
		_rotate_global(skel, hips, Quaternion(L, (1.49 - angle) * low))
		_rotate_global(skel, _bones.Head, Quaternion(L, -0.72 * low))
		for side in ["Left", "Right"]:
			var s := 1.0 if side == "Left" else -1.0
			var step := s * stride * 0.38
			_aim(skel, side + "UpperLeg", -U + F * (0.2 - step) + L * s * 0.24, low)
			_aim(skel, side + "LowerLeg", -F + U * 0.06, low)
			_aim(skel, side + "UpperArm", -U + F * (step - 0.24), low)
			_aim(skel, side + "LowerArm", -U + F * (step + 0.45), low)

		if kneel>.01:
			body_contacts.kneel(skel,self,kneel)

	if gait and guarding > .01:
		gait.pose_arms(skel,self,guarding)
	if shrug > .001:
		_aim(skel,"LeftUpperArm",-U*.28+L+F*.18,shrug)
		_aim(skel,"LeftLowerArm",U+F*.65-L*.12,shrug)
		if _bones.has("Head"):
			_rotate_global(skel,_bones.Head,Quaternion(F,-.23*shrug))
	if carry > 0.01:
		_aim(skel, "LeftUpperArm", F * 0.75 - U * 0.6 + L * 0.12, carry)
		_aim(skel, "LeftLowerArm", F + U * 0.25 - L * 0.3, carry)
		_aim(skel, "RightUpperArm", F * 0.75 - U * 0.6 - L * 0.12, carry)
		_aim(skel, "RightLowerArm", F + U * 0.25 + L * 0.3, carry)
	if hyperfocus > 0.01:
		_aim(skel, "LeftUpperArm", F * (0.45 + show_page * .43) - U * (.85 - show_page * .53) + L * 0.15, hyperfocus)
		_aim(skel, "LeftLowerArm", F * 0.9 + U * (0.15 + show_page * .48) - L * (0.5 - show_page * .31), hyperfocus)
		_aim(skel, "RightUpperArm", F * 0.45 - U * 0.85 - L * 0.15, hyperfocus)
		_aim(skel, "RightLowerArm", F * 0.8 + U * 0.1 + L * (0.45 + sketch_osc * 0.18 - show_page * .72), hyperfocus)
	if panic > 0.01:
		_aim(skel, "LeftUpperArm", U * 0.75 + L * (0.65 + panic_wave * 0.2) + F * 0.1, panic)
		_aim(skel, "LeftLowerArm", U + L * 0.15, panic)
		_aim(skel, "RightUpperArm", U * 0.75 - L * (0.65 + panic_wave * 0.2) + F * 0.1, panic)
		_aim(skel, "RightLowerArm", U - L * 0.15, panic)
	if held > 0.01:
		# Los pies quedan libres. El forcejeo se calma al terminar el intento de escape.
		var kick := sin(held_time * 12.0) * (0.08 + 0.32 * struggle)
		_aim(skel, "LeftUpperLeg", F * (0.55 + kick) - U * 0.70 + L * 0.43, held)
		_aim(skel, "RightUpperLeg", F * (0.55 - kick) - U * 0.70 - L * 0.43, held)
		_aim(skel, "LeftLowerLeg", -U - F * (0.6 - kick), held)
		_aim(skel, "RightLowerLeg", -U - F * (0.6 + kick), held)
		_aim(skel, "LeftUpperArm", F * 0.8 + L * 0.65 + U * kick, held)
		_aim(skel, "RightUpperArm", F * 0.8 - L * 0.65 - U * kick, held)
		_aim(skel, "LeftLowerArm", F + U * 0.6 - L * 0.2, held)
		_aim(skel, "RightLowerArm", F + U * 0.6 + L * 0.2, held)

	if working > 0.01:
		for side in ["Left", "Right"]:
			var sign_side := 1.0 if side == "Left" else -1.0
			var reach := sign_side * work_wave
			_aim(skel, side + "UpperArm", F * (0.78 + 0.21 * reach) + U * (reach_height - 0.32 + reach * 0.28), working)
			_aim(skel, side + "LowerArm", F + U * (reach_height + 0.26 - reach * 0.32) - L * sign_side * 0.4, working)
	if pack_progress > 0.0:
		var lift := smoothstep(0.22, 0.57, pack_progress)
		var swing := smoothstep(0.48, 0.91, pack_progress)
		var grip := smoothstep(0.11, 0.27, pack_progress) * (1.0 - smoothstep(0.85, 1.0, pack_progress))
		var release := smoothstep(.74,.86,pack_progress)
		var upper := F*(1.-1.6*swing)-L*sin(PI*swing)+U*(lift-1.08)
		var lower := F*(1.-swing)+U*(lift*1.24-.5)+L*.23
		_aim(skel,"RightUpperArm",upper.lerp(-U-L*.68+F*.22,release),grip)
		_aim(skel,"RightLowerArm",lower.lerp(F+U*.37-L*.12,release),grip)
		_aim(skel, "LeftUpperArm", F - U * (1.1 - lift * 0.6), grip)
		_aim(skel, "LeftLowerArm", F + U * (lift - 0.45) - L * 0.45, grip)
	if jump_bend>.001 or jump_lift>.001:
		var weight := maxf(jump_lift,jump_bend)
		if _bones.has("Hips"):
			var hips: int = _bones.Hips
			var hip := skel.get_bone_global_pose(hips)
			hip.origin -= U*skel.get_bone_global_rest(hips).origin.dot(U)*.15*jump_bend
			skel.set_bone_global_pose(hips,hip)
		if _bones.has("Chest"):
			_rotate_global(skel,_bones.Chest,Quaternion(L,.29*jump_bend+.14*jump_lift))
		for leg in ["Left","Right"]:
			var s := 1. if leg=="Left" else -1.
			var lead := s if precise else -s
			var reach := (.93+.82*lead) if jump_lift>0. else .63
			_aim(skel,leg+"UpperLeg",F*reach-U*(.79-.59*jump_lift)+L*.13*s,weight)
			_aim(skel,leg+"LowerLeg",-U*(1.-jump_lift*.49)-F*(.64+jump_lift*(.42-.61*lead)),weight)
			var arm_weight := weight if s>0 else weight*(1.-flashlight)
			var spread := .32 if precise else .79
			_aim(skel,leg+"UpperArm",L*s*spread-F*(.74*jump_bend+lead*.71*jump_lift)-U*.54,arm_weight)
			_aim(skel,leg+"LowerArm",F*.78+U*(jump_lift-.72*jump_bend),arm_weight)

	if vault > 0.0:
		var support := smoothstep(0.0, 0.26, vault) * (1.0 - smoothstep(0.62, 0.9, vault))
		_aim(skel, "LeftUpperArm", F * 0.28 - U, support)
		_aim(skel, "RightUpperArm", F * 0.28 - U, support)
		_aim(skel, "LeftLowerArm", -U + L * 0.35, support)
		_aim(skel, "RightLowerArm", -U - L * 0.35, support)
		_aim(skel, "LeftUpperLeg", F + U * 0.56 + L * 0.3, support)
		_aim(skel, "RightUpperLeg", F * 0.75 + U * 0.24 - L * 0.35, support)
		_aim(skel, "LeftLowerLeg", -U - F * 0.45, support)
		_aim(skel, "RightLowerLeg", -U - F, support)

	if slip_progress > 0.0:
		# Patina sobre el pie izquierdo, compensa con los brazos y recupera el apoyo.
		var p := slip_progress
		var sway := sin(p * TAU * 2.0)
		var spread := smoothstep(0.0, 0.10, p) * (1.0 - smoothstep(0.56, 0.98, p))
		var kick := smoothstep(0.0, 0.14, p) * (1.0 - smoothstep(0.28, 0.60, p))
		if _bones.has("Spine"):
			_rotate_global(skel, _bones["Spine"], Quaternion(F, sway * spread * 0.23) * Quaternion(L, -0.42 * kick))
		_aim(skel, "RightUpperLeg", F - U * 0.15 - L * 0.18, kick)
		_aim(skel, "RightLowerLeg", F * 0.9 - U * 0.7, kick)
		_aim(skel, "LeftUpperArm", L + U * sway * 0.68, spread)
		_aim(skel, "RightUpperArm", -L - U * sway * 0.68, spread)
		_aim(skel, "LeftLowerArm", L * 0.65 + F * 0.4 + U * (0.4 + sway), spread)
		_aim(skel, "RightLowerArm", -L * 0.65 + F * 0.4 + U * (0.4 - sway), spread)

	if pickup > .01:
		_aim(skel,"RightUpperArm",F*.84+U*(pickup_height-.37)-L*.16,pickup)
		_aim(skel,"RightLowerArm",F+U*(pickup_height+.12)+L*.27,pickup)
		_aim(skel,"LeftUpperArm",-U+L*.24-F*.25,pickup)
	if lid_reach > .01 and not contacts.has("Left"):
		_grip(skel,"Left",lid_grip,L-U*.86,lid_reach)
	if take_reach > .01 and not contacts.has("Right"):
		_grip(skel,"Right",take_grip,-L-U*.62,take_reach)
	if taunt > .01:
		_aim(skel,"LeftUpperArm",L*.71+F*.56+U*.18,taunt)
		_aim(skel,"LeftLowerArm",U+F*.2-L*(.32+.34*sin(beat*22)),taunt)
		_rotate_global(skel,_bones.Head,Quaternion(F,.2*taunt))
	if reaction_strength > .01:
		_react(skel,U,F,L)
	if regain>.001:
		# Apoyo de emergencia del pie que quedó libre. La pelvis se mantiene
		# sobre la pierna de carga y el brazo opuesto frena el giro.
		var leg := "Left" if footing_side>0. else "Right"
		var arm := "Right" if footing_side>0. else "Left"
		_aim(skel,leg+"UpperLeg",-U+F*.64+L*.45*footing_side,regain)
		_aim(skel,leg+"LowerLeg",-U-F*.49,regain)
		_aim(skel,arm+"UpperArm",-L*footing_side+F*.62-U*.34,regain)
		_aim(skel,arm+"LowerArm",F-U*.41,regain)
		if _bones.has("Spine"):
			_rotate_global(skel,_bones.Spine,Quaternion(F,.17*regain*footing_side)*Quaternion(L,.20*regain))
	if beckon>.001 and not contacts.has("Left"):
		# Levanta la mano libre y después extiende el brazo hacia el hallazgo.
		_aim(skel,"LeftUpperArm",L*(.58-.32*point)+F*(.36+.57*point)-U*(.44-.39*point),beckon)
		_aim(skel,"LeftLowerArm",U*(1.-1.14*point)+F*(.16+.82*point)-L*.17,beckon)
	var fl: float = flashlight * (1.0 - clampf(carry + held + hyperfocus + panic + chair_weight + pickup + take_reach + working + reaction_strength, 0.0, 1.0))
	if fl > 0.01:
		# Codo bajo y algo separado del cuerpo. El antebrazo sostiene el peso.
		if gait:
			gait.pose_torch(skel,self,fl,beat)
		else:
			var rise := .028*sin(beat*3.1)
			_aim(skel, "RightUpperArm", F * (.48+rise) - U * .85 - L * .33, fl)
			_aim(skel, "RightLowerArm", F + U * (.27-rise) + L * .07, fl)
		# Alinear el puño con el antebrazo. La línea índice–meñique es transversal y
		# usarla como dirección del mango doblaba la muñeca más de 100 grados.
		if _bones.has("RightMiddleProximal") and _bones.has("RightHand") and _bones.has("RightLowerArm"):
			var wrist := skel.get_bone_global_pose(_bones.RightHand).origin
			var elbow := skel.get_bone_global_pose(_bones.RightLowerArm).origin
			var knuckle := skel.get_bone_global_pose(_bones.RightMiddleProximal).origin
			var forearm := elbow.direction_to(wrist)
			var desired := forearm.slerp((F-U*.16).normalized(),.44).normalized()
			var turn := Quaternion(wrist.direction_to(knuckle),desired)
			_rotate_global(skel,_bones.RightHand,Quaternion.IDENTITY.slerp(turn,fl))

	# Con las dos manos en un objeto abierto, acompañar el alcance con las
	# clavículas sin empujar la cabeza hacia la tapa.
	if brace_lid>.001 and _bones.has("Neck"):
		_rotate_global(skel,_bones.Neck,Quaternion(L,-.72*brace_lid))
		for side in ["Left","Right"]:
			if not _bones.has(side+"Shoulder") or not contacts.has(side) or contacts[side].get("grip")!="box":
				continue
			var origin := skel.get_bone_global_pose(_bones[side+"Shoulder"]).origin
			var arm := skel.get_bone_global_pose(_bones[side+"UpperArm"]).origin
			var reach := origin.direction_to(skel.to_local(contacts[side].target))
			var turn := Quaternion(origin.direction_to(arm),reach)
			_rotate_global(skel,_bones[side+"Shoulder"],Quaternion.IDENTITY.slerp(turn,.56*brace_lid))
	var pitch: float = head_pitch + hyperfocus * 0.32 * (1.-show_page)
	if look_ahead > .01 and _bones.has("Head"):
		# Compensar la inclinación que ya traen la carrera y el agachado del clip.
		var facing := skel.get_bone_global_pose(_bones.Head).basis.orthonormalized().z
		var tilt := asin(clampf(-facing.y,-1.,1.))
		pitch += (.075-.88*tilt)*look_ahead
	if _bones.has("Head") and (absf(head_yaw) > 0.001 or absf(pitch) > 0.001 or absf(head_roll)>.001):
		_rotate_global(skel, int(_bones["Head"]), Quaternion(U, head_yaw) * Quaternion(L, pitch) * Quaternion(F,head_roll))
	if not gait:
		body_contacts.feet(skel,self,footing,treads)
	_pose_hands(skel,1. if holding_torch else fl,delta)
	if not gait or not contacts.is_empty():
		body_contacts.arms(skel,self,delta)


# La palma mira hacia la oreja y los dedos apuntan hacia la sien. Resolver
# en el marco de la cabeza ya animada para acompañar sus sacudidas.
func _cover_ear(sk: Skeleton3D, hand: Hand, c: Dictionary) -> void:
	if c.weight<=.001 or hand.joints.is_empty():
		return
	var idx: int = _bones.Head
	var pose := sk.get_bone_global_pose(idx)
	var basis := (pose*sk.get_bone_global_rest(idx).affine_inverse()).basis.orthonormalized()
	var outward := basis.x*hand.sign_x
	var up := (basis.y-basis.z*.62).normalized()
	var skull := sk.to_global(pose*Vector3(c.ear_center))
	c.solid.pose.origin = skull
	c.normal = -(sk.global_basis.orthonormalized()*outward)
	c.target = skull-c.normal*c.solid.radius
	var wrist := sk.to_local(c.target)+(outward*.26-up*.69)*hand.length
	c.pole = outward*.29-up
	_grip(sk,hand.side,wrist,c.pole,c.weight)
	var across := (hand.sign_x*up.cross(outward)+outward*float(c.ear_tilt)).normalized()
	var wanted := Basis(across,up,across.cross(up))
	var turn := (wanted*hand.frame(sk).transposed()).orthonormalized().get_rotation_quaternion()
	_rotate_global(sk,hand.wrist,Quaternion.IDENTITY.slerp(turn,c.weight))
	hand.pose(sk,"open",c.weight)
	# Algunos guantes traen el pulgar opuesto en reposo. Abrirlo para que
	# no sea lo único que toque la cabeza cuando se apoya la palma.
	if mini(hand.joints[0],hand.joints[2])<0:
		return
	var base := sk.get_bone_global_pose(hand.joints[0]).origin
	var tip := sk.get_bone_global_pose(hand.joints[2]).origin
	var open := Quaternion(base.direction_to(tip),(across+up*.87-outward*.14).normalized())
	_rotate_global(sk,hand.joints[0],Quaternion.IDENTITY.slerp(open,c.weight))


func _pose_hands(sk: Skeleton3D, light: float, delta: float) -> void:
	# El alcance se reparte entre ambas clavículas antes de resolver los brazos.
	# Inclinar el torso sólo si la mano y el brazo no alcanzan por sí solos.
	var reach := Vector3.ZERO
	var total := .0
	var pinching := ""
	for arm in contacts:
		var c: Dictionary = contacts[arm]
		if c.has("ear_center"):
			continue
		if c.has("follow_bone") and _bones.has(c.follow_bone):
			# Un apoyo en la cara acompaña el último giro de cabeza. Evitar
			# que la compensación de alcance mueva su propio objetivo.
			var point: Vector3 = sk.to_global(sk.get_bone_global_pose(_bones[c.follow_bone]).origin) + c.get("follow_offset",Vector3.ZERO)
			if c.has("solid"):
				c.solid.pose.origin += point-c.target
			c.target = point
			continue
		if not c.has("target") or not hands.has(arm):
			continue
		var hand := hands[arm]
		if c.get("precision",false):
			pinching = arm
		var start := sk.get_bone_global_pose(_bones[arm+"UpperArm"]).origin
		var elbow := sk.get_bone_global_pose(_bones[arm+"LowerArm"]).origin
		var wrist := sk.get_bone_global_pose(hand.wrist).origin
		var toward := sk.to_local(c.target)-start
		var gap := toward.length()-start.distance_to(elbow)-elbow.distance_to(wrist)-hand.length*.72
		if gap>0.:
			var w := clampf(c.get("weight",1.),0.,1.)
			reach += toward.normalized()*minf(gap,.109)*w
			total += w
	if total>.01 and _bones.has("Spine"):
		reach /= maxf(total,1.)
		var lean := clampf((reach.dot(axis_front)-reach.dot(axis_up)*.64)*3.3,-.23,.36)
		var tilt := clampf(-reach.dot(axis_left)*3.,-.26,.26)
		_rotate_global(sk,_bones.Spine,Quaternion(axis_left,lean)*Quaternion(axis_front,tilt))
		if _bones.has("Head"):
			_rotate_global(sk,_bones.Head,Quaternion(axis_left,-lean*.48))
	if pinching!="" and _bones.has("Spine"):
		# Dejar el objeto dentro del arco de las dos yemas. El índice solo
		# llega más lejos que una pinza con oposición del pulgar.
		var c: Dictionary = contacts[pinching]
		var start := sk.get_bone_global_pose(_bones[pinching+"UpperArm"]).origin
		var elbow := sk.get_bone_global_pose(_bones[pinching+"LowerArm"]).origin
		var wrist := sk.get_bone_global_pose(hands[pinching].wrist).origin
		var span := start.distance_to(elbow)+elbow.distance_to(wrist)+hands[pinching].length*.92
		var goal := sk.to_local(c.solid.pose.origin)
		var hip := sk.get_bone_global_pose(_bones.Spine).origin
		var from := start-hip
		var to := goal-hip
		var angle := from.angle_to(to)
		var max_angle := acos(clampf((from.length_squared()+to.length_squared()-span*span)/maxf(.0001,2.*to.length()*from.length()),-1.,1.))
		if angle>max_angle+.001:
			var turn := Quaternion(from.normalized(),to.normalized())
			var amount := minf(.5,angle-max_angle)*smoothstep(.18,.88,c.weight)/angle
			_rotate_global(sk,_bones.Spine,Quaternion.IDENTITY.slerp(turn,amount))
			if _bones.has("Head"):
				_rotate_global(sk,_bones.Head,Quaternion.IDENTITY.slerp(turn.inverse(),amount*.6))
	for side in hands:
		var hand := hands[side]
		var right := side=="Right"
		if not gait or contacts.has(side):
			hand.pose(sk,"relax",1.)
		if right and light>.01:
			hand.pose(sk,"torch",light)
		if hyperfocus>.01:
			hand.pose(sk,"pen" if right else "hold",hyperfocus)
		if not right and taunt>.01:
			hand.pose(sk,"wave",taunt)
		if not right and beckon>.01 and not contacts.has(side):
			hand.pose(sk,"open",beckon)
		if maxf(panic,crawl)>.01:
			hand.pose(sk,"open",maxf(panic,crawl))
		if held>.01:
			hand.pose(sk,"fist",held*(.75+.22*sin(held_time*7.)))
		if contacts.has(side):
			if contacts[side].has("ear_center"):
				_cover_ear(sk,hand,contacts[side])
			else:
				hand.contact(sk,self,contacts[side])
		hand.guide(sk,self,delta,contacts.has(side) and contacts[side].has("target") and contacts[side].get("weight",1.)>.01)
		if contacts.has(side) and contacts[side].has("solid"):
			hand.physics.resolve(sk,hand,self,contacts[side])
		elif right and is_instance_valid(hand_light) and hand_light.visible:
			hand_light.fit_handle(hand,self)
		else:
			hand.physics.clear()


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


# Resolver hombro y codo sin alterar las longitudes del esqueleto importado.
func _grip(sk: Skeleton3D, side: String, target: Vector3, pole: Vector3, weight: float) -> void:
	_solve_limb(sk,side+"UpperArm",side+"LowerArm",side+"Hand",target,pole,weight)


func _solve_limb(sk: Skeleton3D, upper: String, lower: String, tip: String, target: Vector3, pole: Vector3, weight: float) -> void:
	if weight<=0. or not (_bones.has(upper) and _bones.has(lower) and _bones.has(tip)):
		return
	var origin := sk.get_bone_global_pose(_bones[upper]).origin
	var joint := sk.get_bone_global_pose(_bones[lower]).origin
	var end := sk.get_bone_global_pose(_bones[tip]).origin
	var a := origin.distance_to(joint)
	var b := joint.distance_to(end)
	var dir := origin.direction_to(target)
	if dir.is_zero_approx() or minf(a,b)<.001:
		return
	var dist := clampf(origin.distance_to(target),absf(a-b)+.001,a+b-.0001)
	var reach := (a*a+dist*dist-b*b)/(2.*dist)
	var bend := (pole-dir*dir.dot(pole)).normalized()*sqrt(maxf(0.,a*a-reach*reach))
	_aim(sk,upper,dir*reach+bend,weight)
	joint = sk.get_bone_global_pose(_bones[lower]).origin
	_aim(sk,lower,target-joint,weight)


func _react(sk: Skeleton3D, up: Vector3, front: Vector3, left: Vector3) -> void:
	var w := reaction_strength
	var t := reaction_time
	var shock := 1.-smoothstep(.08,.61,t)
	var pulse := sin(t*13.)*(.5+.5*shock)
	var pitch := .1
	var roll := 0.
	for side in ["Left","Right"]:
		var s := 1. if side=="Left" else -1.
		var out := left*s
		var upper := front*.62-up*.64+out*.35
		var fore := front+up*.32-out*.27
		match reaction:
			"chispa":
				var jerk := sin(33.*t+s*.45)*(1.-smoothstep(.65,1.25,t))
				var snap := 1.-smoothstep(.58,1.16,t)
				upper = out+front*.22+up*(snap-.67+s*.31*jerk)
				fore = out*.43+up*(.88+.23*jerk)+front*.23
				pitch = .31-.58*snap+.055*jerk
				roll = .086*jerk
				var kick := smoothstep(.04,.17,t)*(1.-smoothstep(.31,.52,t))
				if kick>0.:
					_aim(sk,side+"UpperLeg",-up+out*.47+front*(.36+s*.31),w*kick)
					_aim(sk,side+"LowerLeg",-up-front*(.54+s*.32),w*kick)
			"red":
				# Tira de los hilos entre pausas, con los codos desfasados.
				var pull := sin(t*7.4+s*.85)*smoothstep(-.75,.63,sin(t*3.35))
				upper = front*(.41-.48*pull)+out*(.56+.38*pull)-up*(.56+pull*.32)
				fore = up*(.53+.37*pull)+front*.61-out*(.41-.33*pull)
				pitch = .24+.09*pulse
				roll = .14*sin(t*7.4)
			"alarma":
				upper = out*.72+front*.2+up*(.12+.22*shock)
				fore = -out*.74+up*.87-front*.14
				pitch = -.18
			"harina":
				var wipe := sin(t*7.8+s)
				upper = front*.6+out*.3-up*(.23+.26*wipe)
				fore = up-out*(.69+.48*wipe)-front*.19
				pitch = .16+pulse*.19
			"bloques":
				upper = out+up*(s*pulse*.48)+front*.25
				fore = up*.63+front*.72+out*.25
				pitch = .33
				roll = -.18*hop
			"tiimo":
				# Una pierna retenida: pivota sobre el otro pie, baja la mano
				# del mismo lado y tira del tobillo dos veces.
				var tug := pow(maxf(0.,sin(t*7.8)),2.)
				upper = out*.45+front*.22-up if s>0. else out+front*.32+up*(.31+tug*.24)
				fore = front*.63-up if s>0. else front+.44*up
				pitch = .42-.21*tug
				roll = -.12+.19*tug
				if s>0.:
					_aim(sk,"LeftUpperLeg",-up+front*(.29+.62*tug)+out*.18,w)
					_aim(sk,"LeftLowerLeg",-up-front*(.23+.48*tug),w)
			"bolitas":
				var balance := sin(t*9.)*(.3+.7*shock)
				upper = out+up*(.92*shock-.62+s*balance*.57)
				fore = up*(shock+.33)+front*.47+out*.29
				pitch = .19-.62*shock
				roll = balance*.29
				if s<0.:
					_aim(sk,"RightUpperLeg",front-up*.48-out*.15,w*shock)
					_aim(sk,"RightLowerLeg",front*.47-up,w*shock)
			"silla":
				upper = front*(.31+.53*shock)-up*(.93-.72*shock)+out*.29
				fore = front*(.12+.62*shock)-up*(.63-.71*shock)-out*.31
				pitch = .29-.51*shock
				roll = .11*sin(t*5.)
			"alfombra":
				var stumble := 1.-smoothstep(.34,.9,t)
				upper = front+out*.47-up*(.91-.71*stumble)
				fore = front+up*(.25-.66*stumble)+out*.24
				pitch = .49*stumble
				if s>0.:
					_aim(sk,"LeftUpperLeg",-up-front*.46,w*stumble)
					_aim(sk,"LeftLowerLeg",-front+up*.2,w*stumble)
			"gas":
				upper = front*.53+out*.23-up*.48
				fore = up-out*.83 if s>0. else front+up*pulse+out*.39
				pitch = .32+.13*pulse
			"ruido":
				upper = out+front*.13-up*.45
				fore = up-out*.59 if s>0. else front+out*.35
				roll = .21*sin(t*6.)
			"escape":
				upper = out*.48+front*.32-up*.36
				fore = front*.53+up*.24+out*.14
				pitch = -.31*shock
		_aim(sk,side+"UpperArm",upper,w)
		_aim(sk,side+"LowerArm",fore,w)
	if _bones.has("Chest"):
		_rotate_global(sk,_bones.Chest,Quaternion(left,pitch*w)*Quaternion(front,roll*w))
	if _bones.has("Head"):
		_rotate_global(sk,_bones.Head,Quaternion(left,pitch*w*.5)*Quaternion(front,pulse*.087*w))
