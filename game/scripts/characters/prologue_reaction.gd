extends "res://scripts/characters/farewell_pose.gd"
## El saludo mira hacia la calle. El susto nace en el torso y llega a los brazos.
var seated := false


func _process_modification_with_delta(_dt: float) -> void:
	var sk := get_skeleton()
	var m := actor == "maximo"
	var t := time
	if not seated:
		var side := "Right" if m else "Left"
		var beat := sin(6.8*t+(.0 if m else 1.7))
		# Primero se despiden y luego buscan la mirada del hermano.
		# El torso acompaña el giro para evitar que el cuello tire del mentón.
		var turn := smoothstep(1.05 if m else 1.96,2.18 if m else 3.08,t)
		var back := smoothstep(4.26,5.41,t)
		var side_sign := -1. if m else 1.
		var body := smoothstep(1.17 if m else 2.14,2.41 if m else 3.32,t)
		var nod := sin(PI*smoothstep(2.62 if m else 3.46,3.29 if m else 4.11,t))
		_rotate_global(sk,_bones.Chest,Quaternion(axis_up,side_sign*body*(.63-.18*back)))
		_rotate_global(sk,_bones.Head,Quaternion(axis_up,side_sign*turn*(.82-.32*back))*Quaternion(axis_left,-.14+turn*.11-.09*back+.054*nod))
		_wave(sk,side,beat,1.-turn)
		_fingers(sk,"Left" if m else "Right",.69)
		return
	var delay := .055 if m else .155
	var s := t-delay
	var shock := smoothstep(.59,.77,s)*(1.-smoothstep(.83,1.64,s))
	var listen := smoothstep(1.3,2.25,s)
	var scan := smoothstep(.65,1.19,s)*(1.-smoothstep(1.25,2.09,s))
	var look := .45*listen-.17*scan
	_rotate_global(sk,_bones.Chest,Quaternion(axis_up,.18*listen)*Quaternion(axis_left,-.24*shock+.09*listen))
	_rotate_global(sk,_bones.Head,Quaternion(axis_up,look)*Quaternion(axis_left,.09-.51*scan+.19*listen+.035*sin(s*4.))*Quaternion(axis_front,.09*shock))
	for side in ["Left","Right"]:
		var spread := 1. if side=="Left" else -1.
		var lift := shock*(1. if (side=="Left")==m else .65)
		_aim(sk,side+"UpperArm",Vector3(spread*(.37+.24*lift),-.81+.33*lift,.41),.85)
		_aim(sk,side+"LowerArm",Vector3(-spread*.14,-.53+1.49*lift,.79),.91)
		_fingers(sk,side,1.)
		hands[side].pose(sk,"open",lift)
