extends MultiMeshInstance3D
## Dos pasadas de cada guante. Las burbujas se desprenden al llegar la
## palma y se achican hasta reventar. Todo sigue el reloj de la reacción.
const HIT := {"moral_damage":20., "block_seconds":2.1, "onomatopoeia_key":"ONOM_RC_FOAM"}
var _beads := PackedVector4Array()
var _release := PackedFloat32Array()


static func hand_time(t: float, side: float) -> float:
	return t + .085 * side


static func sweep(t: float) -> float:
	return smoothstep(.49,.86,t) - smoothstep(.86,1.12,t) + smoothstep(1.12,1.49,t)


func bind(profile: Array, radius: float) -> void:
	name = "Espuma"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position = Vector3(profile[0],profile[2],profile[6]-radius)
	scale = Vector3.ONE*radius
	var soap := StandardMaterial3D.new()
	soap.albedo_color = Color("#d6f8ff")
	soap.roughness = .27
	soap.rim_enabled = true
	soap.rim = .65
	var pearl := SphereMesh.new()
	pearl.radius = 1.
	pearl.height = 2.
	pearl.radial_segments = 10
	pearl.rings = 5
	pearl.material = soap
	# Coordenadas relativas al radio del cráneo, igual que las palmas.
	# La primera pasada despeja las cejas y la segunda el bigote de espuma.
	var mouth := (float(profile[4])-float(profile[2]))/radius
	var brow := (float(profile[3])-float(profile[2]))/radius
	for s in [-1.,1.]:
		for row in 2:
			for j in 6:
				var fraction := j/5.
				var angle: float = s*(.08+.98*fraction)
				var x := sin(angle)
				var y := maxf(.22,brow)+.055*sin(4.*absf(angle))-.29*smoothstep(.54,1.12,absf(angle))
				if row==1:
					y = mouth*.78+.145*cos(3.1*angle)
				var z := cos(angle)+.024+.047*cos(angle*5.)-.039*row
				var r := (.146 if row==0 else .209)+.044*cos(angle*13.+row)
				var release := .49+.63*row+.37*fraction-hand_time(0.,s)
				_beads.append(Vector4(x,y,z,r))
				_beads.append(Vector4(x,y+.84*r*cos(11.*angle),z+.104,r*.64))
				_release.append(release)
				_release.append(release+.035)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = pearl
	multimesh.instance_count = _beads.size()
	advance(0.)


func advance(elapsed: float) -> void:
	var count := 0
	for i in _beads.size():
		var p := _beads[i]
		var life := maxf(0.,elapsed-_release[i])/(.31+.065*sin(2.3*i))
		if life >= 1.:
			continue
		var size := p.w*smoothstep(-.05,.08+.07*absf(p.x),elapsed)*(1.-smoothstep(.2,1.,life))
		var fly := Vector3(signf(p.x)*(.42+.21*sin(i)), .63+.58*cos(i*3.7)-.54*life, .37)
		var at := Vector3(p.x,p.y,p.z)+fly*life
		multimesh.set_instance_transform(count,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),at))
		count += 1
	multimesh.visible_instance_count = count
