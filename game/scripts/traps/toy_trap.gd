extends Node3D
## El modelo que se arma al agacharse y el que queda en el piso comparten geometría.
const ART := preload("res://scripts/world/home_furniture.gd")
var spent := false
var ringing := 0.
var expanding := 0.
var kind := ""
var wheel: Node3D
var positions: Array[Vector3] = []
var precise := false


func build(id: String, radius: float, careful: bool) -> void:
	kind = id
	precise = careful
	match id:
		"bloques":
			for i in 18:
				var a := 2.4 * i
				var r := radius * sqrt((i+.3)/18.) * .91
				var p := Vector3(cos(a)*r,.042,sin(a)*r)
				positions.append(p)
				var block := ART.spawn(self,"Bloque"+str(i%4),p)
				block.rotation.y = a
		"alarma":
			rotation.y = .53
			ART.spawn(self,"Reloj")
		"harina":
			rotation.y = .56
			ART.spawn(self,"Ventilador",Vector3.LEFT*.13)
			wheel = ART.spawn(self,"Aspas",Vector3(-.13,.401,.043))
		"red":
			# Dos paños superpuestos. Cada uno tiene un borde lastrado.
			for layer in 2:
				var sheet := Node3D.new()
				add_child(sheet)
				sheet.rotation.y = layer*.21
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color("#78af94" if layer else "#d3984e").darkened(.28 if precise else 0.)
				var cable := CylinderMesh.new()
				cable.top_radius = .011
				cable.bottom_radius = .011
				cable.radial_segments = 6
				cable.height = 1.
				cable.material = mat
				var mesh := MultiMesh.new()
				mesh.transform_format = MultiMesh.TRANSFORM_3D
				mesh.mesh = cable
				mesh.instance_count = 22
				var strands := MultiMeshInstance3D.new()
				strands.multimesh = mesh
				sheet.add_child(strands)
				for i in 11:
					var x := (i-5)*.167
					var length := 2.*sqrt(.888*.888-x*x)
					for side in 2:
						var at := Vector3(x,.023+layer*.017+side*.007,0).rotated(Vector3.UP,side*PI*.5)
						var rot := Basis(Vector3.UP,side*PI*.5)*Basis(Vector3.RIGHT,PI*.5)
						mesh.set_instance_transform(i*2+side,Transform3D(rot.scaled_local(Vector3(1,length,1)),at))
				var rim := MeshInstance3D.new()
				var hoop := TorusMesh.new()
				hoop.inner_radius = .867
				hoop.outer_radius = .906
				rim.mesh = hoop
				rim.material_override = mat
				rim.position.y = .029+layer*.018
				sheet.add_child(rim)
	set_process(wheel != null)


func unfold() -> void:
	get_child(1).hide()
	expanding = .33
	set_process(true)


func activate(final: bool) -> void:
	spent = final
	ringing = 1.7
	set_process(true)


func deploy(f: float) -> void:
	if kind == "bloques":
		for i in positions.size():
			var p := smoothstep(0.,1.,2*f-float(i)/positions.size())
			var block := get_child(i) as Node3D
			block.visible = p > .001
			block.position = positions[i]*p + Vector3.UP * (.26*(1-p)+sin(PI*p)*(.04 if precise else .18))
	elif kind == "red":
		scale = Vector3(maxf(.01,f),1,maxf(.01,f))
	else:
		position.y = .34*(1-f)
		rotation.z = (1-f)*(.12 if precise else -.47)
		scale = Vector3.ONE*maxf(.001,smoothstep(0,.34,f))


func _process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	if wheel:
		wheel.rotation.z += delta*(4.6+ringing*21.)
	if expanding>0.:
		expanding -= delta
		get_child(0).scale = Vector3.ONE*(.73+.27*smoothstep(0.,.33,.33-expanding))
		if expanding<=0.:
			set_process(false)
	if ringing<=0.:
		return
	ringing = maxf(0.,ringing-delta)
	if kind=="alarma":
		rotation.z = .22*sin(ringing*49.)*ringing
		position.y = .116*absf(sin(ringing*24.5))*ringing
	if spent:
		scale = Vector3.ONE*maxf(.001,smoothstep(0.,.45,ringing))
		if ringing<=0.:
			get_parent().queue_free()
	elif ringing<=0. and not wheel:
		set_process(false)
