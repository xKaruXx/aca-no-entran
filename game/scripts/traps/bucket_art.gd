extends Node3D
## Balde de juguete. El tiempo viene de la acción, incluso al pausar o reiniciar.
const MODEL := preload("res://assets/models/props/balde.glb")
const DURATION := 1.4
const RIM := Vector3(0.,.219,.181)
const FLOOR := Vector3(0.,-2.394,.73)
const SKY := Color("#54c9fe")
const FOAM := Color("#ddfcff")
var _cup: Node3D
var _handle: Node3D
var _ribbon: MeshInstance3D
var _glint: MeshInstance3D
var _lake: MeshInstance3D
var _jet := ImmediateMesh.new()
var _current := ShaderMaterial.new()
var _drops := MultiMesh.new()
var _count := 0
var _water := StandardMaterial3D.new()
var _raised := 0.
var _spill := 0.
var _impact := Vector3.INF


func _piece(label: String, mesh: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece


func _ready() -> void:
	var art := MODEL.instantiate()
	add_child(art)
	_cup = art.get_node("Cubo")
	_handle = art.get_node("Cuna")
	var quad := QuadMesh.new()
	quad.size = Vector2(.33,.33)
	var glint := ShaderMaterial.new()
	glint.shader = preload("res://shaders/pickup_glint.gdshader")
	glint.set_shader_parameter("tint",Color("#63e2ff"))
	quad.material = glint
	_glint = _piece("Reflejo",quad)
	var tape := BoxMesh.new()
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("#e95241")
	tape.material = cloth
	_ribbon = _piece("Cinta",tape)
	_water.vertex_color_use_as_albedo = true
	_water.vertex_color_is_srgb = true
	_water.roughness = .21
	_water.cull_mode = BaseMaterial3D.CULL_DISABLED
	_water.emission_enabled = true
	_water.emission = Color("#104165")
	_water.emission_energy_multiplier = .55
	var surface := SphereMesh.new()
	var liquid := _water.duplicate() as StandardMaterial3D
	liquid.vertex_color_use_as_albedo = false
	liquid.albedo_color = SKY
	surface.material = liquid
	_lake = _piece("Agua",surface)
	_current.shader = preload("res://shaders/bucket_water.gdshader")
	_piece("Chorro",_jet)
	var bead := SphereMesh.new()
	bead.radial_segments = 10
	bead.rings = 5
	bead.material = _water
	_drops.transform_format = MultiMesh.TRANSFORM_3D
	_drops.use_colors = true
	_drops.mesh = bead
	_drops.instance_count = 60
	var splash := MultiMeshInstance3D.new()
	splash.name = "Gotas"
	splash.multimesh = _drops
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(splash)
	pose(_raised,_spill)


func hit_hat(world: Vector3) -> void:
	# Conservar el punto de choque. Las gotas siguen su arco cuando la
	# cabeza se mueve y el chorro se abre sobre el gorro.
	_impact = to_local(world)
	_impact.y = clampf(_impact.y, -1.035, -.33)


func pose(raised: float, spill: float) -> void:
	_raised = clampf(raised,0.,1.)
	_spill = clampf(spill,0.,1.)
	if _spill == 0.:
		_impact = Vector3.INF
	if not _cup:
		return
	# El tirador ya suavizó cada tramo. Primero sube, después cruza el vano.
	var p := Vector3(-1.38 * minf((1.-_raised)/.37,1.),
		-2.09 * maxf(1.-_raised/.63,0.),0.)
	var t := _spill*DURATION
	_glint.visible = _raised == 0.
	_glint.position = p + Vector3(.139,.182,.185)
	_cup.position = p
	_cup.rotation.x = _angle(t)
	_handle.position = p
	_ribbon.position = Vector3(p.x,.39+p.y*.5,-.022)
	_ribbon.scale = Vector3(.047,.04-p.y,.012)
	_ribbon.visible = p.y < -.004
	# La superficie se curva hacia el borde y acompaña el extremo del chorro.
	var shift := smoothstep(.12,.31,t)
	var draining := smoothstep(.38,.56,t)
	_lake.visible = draining < 1.
	_lake.position = p + _cup.basis * Vector3(0.,.167-.13*shift+.16*draining,.127*shift+.05*draining)
	_lake.rotation.x = _cup.rotation.x - PI*.5*shift
	_lake.scale = Vector3(.415-.145*shift,.035+.087*shift,.415-.05*shift)*maxf(.001,1.-draining)
	_stream(t,p)
	_count = 0
	_splash(t,p)
	_drops.visible_instance_count = _count


func _angle(t: float) -> float:
	return -.1*smoothstep(0.,.085,t) + 2.1*smoothstep(.085,.395,t) \
		- .2*smoothstep(.395,.55,t) - 1.93*smoothstep(.665,1.12,t) \
		+ .16*smoothstep(1.12,1.28,t) - .03*smoothstep(1.28,DURATION,t)


# Cada sección recuerda dónde estaba el labio al salir. El frente alcanza
# la altura de la cara a los .40 s y el piso a los .64 s.
func _flow(birth: float, age: float) -> Vector3:
	var point := RIM.rotated(Vector3.RIGHT,_angle(birth))
	point.y = point.y*(1.-smoothstep(0.,.25,age)) - 2.7*age - 4.5*age*age
	point.z = lerpf(point.z,.66,1.-pow(maxf(1.-4.*age,0.),2.)) + .07*smoothstep(.25,.49,age)
	return point


func _stream(t: float, p: Vector3) -> void:
	if _jet.get_surface_count() > 0:
		_jet.clear_surfaces()
	var start := maxf(0.,t-.56)
	var end := minf(.49,t-.15)
	if _impact.is_finite():
		# Invertir el descenso de _flow. La columna continua termina acá,
		# el resto se separa en gotas hacia ambos costados.
		var duration := (sqrt(2.7*2.7 - 18.*_impact.y)-2.7)/9.
		end = minf(end, maxf(.132,duration))
	if end <= start:
		return
	var rings := PackedVector3Array()
	var normals := PackedVector3Array()
	var shades := PackedColorArray()
	var samples := PackedVector2Array()
	const N := 14
	const SEGMENTS := 18
	for i in SEGMENTS+1:
		var age := lerpf(start,end,float(i)/SEGMENTS)
		var birth := t-age
		var center := _flow(birth,age)
		var spread := 0.
		if _impact.is_finite():
			spread = 1. - smoothstep(0.,.15,center.y - _impact.y)
			center.y = maxf(center.y,_impact.y)
			center.x += clampf(_impact.x,-.14,.14)*spread
			center.z += clampf(_impact.z-center.z,-.12,.12)*spread
		var along := (_flow(birth,age+.002)-center).normalized()
		var outward := along.cross(Vector3.RIGHT)
		var width := (.086+.036*smoothstep(.05,.39,age)) * \
			pow(smoothstep(.15,.19,birth)*(1.-smoothstep(.42,.56,birth)),.3)
		width = (width + .088 * spread) * (1.-.36*smoothstep(.3,.49,age))
		for j in N:
			var a := TAU*j/N + .13*sin(i*.55-t*12.)
			var r := width*(1.+.14*cos(3.*a+birth*30.)+.08*sin(age*55.-t*22.))
			rings.append(p + center + r*(Vector3.RIGHT*sin(a)+outward*cos(a)*.72))
			normals.append(Vector3.RIGHT*sin(a)+outward*cos(a))
			shades.append(Color(spread,0.,0.))
			samples.append(Vector2(a,birth))
	_jet.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_current)
	for row in SEGMENTS:
		for j in N:
			var a := row*N+j
			var b := row*N+(j+1)%N
			for k: int in [a,b,a+N,b,b+N,a+N]:
				var uv := samples[k]
				if j == N-1 and k%N == 0:
					uv.x += TAU
				_jet.surface_set_uv(uv)
				_jet.surface_set_color(shades[k])
				_jet.surface_set_normal(normals[k])
				_jet.surface_add_vertex(rings[k])
	_jet.surface_end()


func _drop(pos: Vector3, size: Vector3, color: Color, tilt := 0.) -> void:
	var basis_drop := Basis(Vector3.BACK,tilt).scaled_local(size)
	_drops.set_instance_transform(_count,Transform3D(basis_drop,pos))
	_drops.set_instance_color(_count,color)
	_count += 1


func _splash(t: float, p: Vector3) -> void:
	if t <= .15 or t >= DURATION:
		return
	# Hebras que se desprenden del chorro, antes de las dos salpicaduras.
	for i in 14:
		var birth := .15+.029*i
		var age := t-birth
		if age <= 0. or age >= .49:
			continue
		var side := 1. if i%2 else -1.
		var offset := Vector3(side*(.1+.45*age),-.025*sin(i*5.),.095*cos(i*7.))
		var r := (.031+.016*sin(2.*i))*smoothstep(0.,.09,age)
		_drop(p+_flow(birth,age)+offset,Vector3(r,2.3*r,r),FOAM if i%4==0 else SKY,side*.18)
	for i in 36:
		var low := i >= 18
		if not low and not _impact.is_finite():
			continue
		var age := t - (.64 if low else .40) - .017*(i%10)
		var u := age/(.42 if low else .56)
		if u <= 0. or u >= 1.:
			continue
		var theta := i*2.4
		var direction := Vector3(cos(theta),0.,sin(theta))
		var start := FLOOR if low else _impact
		var arc := (.34 if low else .58) * 4.*u*(1.-u)*(.65+.35*sin(i*5.))
		if not low:
			arc -= (start.y - FLOOR.y)*u*u
		var path := start + direction*(.11+.69*u)*(.78+.22*cos(i*9.)) + Vector3.UP*arc
		var r := (.05+.024*sin(theta*6.))*sin(u*PI)
		_drop(p+path,Vector3(r,2.*r,r),SKY if i%3 else FOAM,(2.*u-1.)*direction.x)
	var wet := smoothstep(.635,.86,t)*(1.-smoothstep(1.02,DURATION,t))
	if wet > 0.:
		_drop(p+FLOOR,Vector3(1.07*wet,.014,.77*wet),SKY)
		for i in 8:
			var a := i*TAU/8.
			var location := Vector3(.415*cos(a),.006,.29*sin(a))
			var r := .24+.08*sin(5.*a)
			_drop(p+FLOOR+wet*location,Vector3(r*wet,.009,r*wet),SKY if i%3 else FOAM)
		_drop(p+FLOOR+Vector3(-.13*wet,.009,.12*wet),Vector3(.31*wet,.007,.031*wet),FOAM)
