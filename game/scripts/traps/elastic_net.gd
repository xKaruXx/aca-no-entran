extends Node3D
## Malla de rombos. Integración Verlet, límites de longitud y contacto con los brazos.
const N := 14
const ROWS := 6
const COUNT := N*ROWS
const HEIGHT := 1.34
const DT := 1./60.
var points := PackedVector3Array()
var previous := PackedVector3Array()
var axis := PackedVector3Array()
var edges := PackedVector2Array()
var cords: MultiMesh
var knots: MultiMesh
var shoulder := -1
var hip := -1
var chest_pos := Vector3.ZERO
var hips_pos := Vector3.ZERO
var body: Skeleton3D
var joints := PackedInt32Array()
var origin: Vector3
var elapsed := 0.
var accumulator := 0.
var height := HEIGHT
var dropped := false
var fall_time := 0.


# Las posiciones Verlet y sus lotes son propios de cada red. Sólo se
# comparten las dos mallas que nunca cambian al estirarse las cuerdas.
static var _pieces := _make_pieces()


static func _make_pieces() -> Array[PrimitiveMesh]:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = .86
	var thread := CylinderMesh.new()
	thread.height = 1.
	thread.top_radius = 1.
	thread.bottom_radius = 1.
	thread.radial_segments = 6
	thread.rings = 0
	thread.material = material
	var bead := SphereMesh.new()
	bead.height = 2.
	bead.radius = 1.
	bead.radial_segments = 8
	bead.rings = 4
	bead.material = material
	return [thread,bead]


func _batch(mesh: PrimitiveMesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = count
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = batch
	add_child(inst)
	return batch


func cast_from(center: Vector3, skeleton: Skeleton3D, stature: float) -> void:
	body = skeleton
	height = clampf(stature*.76,1.16,1.53)
	origin = to_local(center)
	origin.y = 0.
	if body:
		shoulder = body.find_bone("UpperChest")
		hip = body.find_bone("Hips")
		for name_id in ["LeftLowerArm","RightLowerArm","LeftHand","RightHand"]:
			var index := body.find_bone(name_id)
			if index >= 0:
				joints.append(index)
	for row in ROWS:
		for j in N:
			var a := (j+.5*(row%2))*TAU/N
			var dir := Vector3(cos(a),0,sin(a))
			axis.append(dir)
			var u := float(row)/(ROWS-1)
			var start := origin + dir*(.16+.72*u) + Vector3.UP*(.029+.011*sin(a*3.))
			points.append(start)
			previous.append(start)
			var i := row*N+j
			if row < ROWS-1:
				edges.append(Vector2(i,i+N))
				edges.append(Vector2(i,(row+1)*N+posmod(j+(-1 if row%2==0 else 1),N)))
			if row==0 or row==ROWS-1:
				edges.append(Vector2(i,row*N+(j+1)%N))
	cords = _batch(_pieces[0],edges.size())
	knots = _batch(_pieces[1],COUNT)
	for i in edges.size():
		var rim := int(edges[i].x/N)==int(edges[i].y/N)
		cords.set_instance_color(i, Color("#e49745") if rim else Color("#8ccbb9" if i%2 else "#d0e5be"))
	for i in COUNT:
		knots.set_instance_color(i, Color("#f9b84d") if i<N or i>=COUNT-N else Color("#558986"))
	_draw_mesh()


func release() -> void:
	if dropped:
		return
	dropped = true
	body = null
	for i in COUNT:
		previous[i] = points[i]-axis[i]*.012


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	accumulator += minf(delta,4.*DT)
	while accumulator >= DT:
		_step()
		accumulator -= DT
	_draw_mesh()
	if fall_time > 1.15:
		queue_free()


func _step() -> void:
	elapsed += DT
	if dropped:
		fall_time += DT
	var contacts := PackedVector3Array()
	if is_instance_valid(body):
		var transform_to_net := global_transform.affine_inverse()*body.global_transform
		if shoulder>=0 and hip>=0:
			chest_pos = transform_to_net*body.get_bone_global_pose(shoulder).origin
			hips_pos = transform_to_net*body.get_bone_global_pose(hip).origin
			height = lerpf(height,clampf(chest_pos.y+.058,.69,1.36),.28)
		for joint in joints:
			contacts.append(transform_to_net*body.get_bone_global_pose(joint).origin)
	var lift := smoothstep(0.,.41,elapsed)
	var wave := sin(elapsed*7.1)+.62*sin(elapsed*13.)
	for i in COUNT:
		var p := points[i]
		var v := (p-previous[i])*(.82 if dropped and p.y<.04 else .944)
		previous[i] = p
		p += v+Vector3.DOWN*(9.8*DT*DT)
		if not dropped:
			var u := float(floori(float(i)/N))/(ROWS-1)
			var radius := .263+.123*sin(PI*u)+.043*wave*axis[i].x
			var center := hips_pos.lerp(chest_pos,smoothstep(.47,1.,u))*smoothstep(.02,.64,u)
			center.y = 0.
			var hem := (.076*axis[i].z*wave+.041*sin(3.*TAU*i/N+wave))*u
			for joint in contacts:
				var stretch := joint-center
				stretch.y -= height*u
				var depth := stretch.dot(axis[i])
				var gap := (stretch-axis[i]*depth).length_squared()
				if depth>0 and gap<.06:
					radius = maxf(radius,depth+.117-2.2*gap)
			var target := center+axis[i]*radius+Vector3.UP*(.045+(height+.027*wave)*u+hem)
			target.x += u*wave*.045
			var launch := origin+axis[i]*(.16+.72*u)+Vector3.UP*.03
			var pull := .32 if i>=COUNT-N or i<N else .084
			p += (launch.lerp(target,lift)-p)*pull
		points[i] = p
	# Tensar sólo los hilos estirados para que los flojos puedan doblarse.
	for iteration in 4:
		for edge in edges:
			var a := int(edge.x)
			var b := int(edge.y)
			var d := points[b]-points[a]
			var length := d.length()
			var rest := .205 if a/N==b/N else sqrt(pow(height/(ROWS-1),2.)+.009)
			if length > rest:
				var correction := d*(.44*(length-rest)/length)
				points[a] += correction
				points[b] -= correction
		for i in COUNT:
			var p := points[i]
			if not dropped and lift>.36:
				var center := hips_pos.lerp(chest_pos,smoothstep(.45,.85,p.y))*smoothstep(.02,.51,p.y)
				var flat := Vector3(p.x-center.x,0,p.z-center.z)
				var radius := (.222+.066*smoothstep(.42,.93,p.y))*lift
				if flat.length_squared() < radius*radius:
					p += flat.normalized()*radius-flat
				if p.y>.42:
					for q in contacts:
						var d := p-q
						if d.length_squared()<.0225:
							p = q + d.normalized()*.15
			points[i] = Vector3(p.x,maxf(.026,p.y),p.z)


func _draw_mesh() -> void:
	var fade := 1.-smoothstep(.72,1.14,fall_time)
	for i in edges.size():
		var a := points[int(edges[i].x)]
		var b := points[int(edges[i].y)]
		var diff := b-a
		var len := maxf(.0001,diff.length())
		var width := (.018 if int(edges[i].x/N)==int(edges[i].y/N) else .011)*fade
		var rot := Basis(Quaternion(Vector3.UP,diff/len)) if len > .0001 else Basis.IDENTITY
		cords.set_instance_transform(i,Transform3D(rot.scaled_local(Vector3(width,len+.007,width)),(a+b)*.5))
	for i in COUNT:
		var r := (.031 if i<N or i>=COUNT-N else .016)*fade
		knots.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r),points[i]))
