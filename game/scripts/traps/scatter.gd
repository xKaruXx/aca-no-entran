extends Node3D
## La misma distribución sirve para el montaje y la trampa terminada.
const Skating := preload("res://scripts/traps/skating.gd")
const SOAP := preload("res://shaders/soap.gdshader")
var batch: MultiMesh
var destinations: Array[Vector3] = []
var pool: MeshInstance3D
var drying := false
var age := 9.
var drops := PackedVector3Array()
var speeds := PackedVector3Array()
var careful := false
var toy: Node3D
var trail: Skating
var _dry_scale := 1.


# Geometría y vidrio comunes. Color, movimiento y tamaño son por instancia.
static var _sphere := _make_sphere()


static func prepare_materials() -> void:
	# Sólo se comparte el programa. Cada charco conserva su contacto y su edad.
	SOAP.get_rid()
	_sphere.material.get_rid()


static func _make_sphere() -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 6
	sphere.radius = 1
	sphere.height = 2
	var glass := StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo = true
	glass.roughness = 0.16
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.7
	sphere.material = glass
	return sphere


func build(kind: String, radius: float, precise: bool) -> void:
	careful = precise
	if kind in ["bloques","alarma","harina","red"]:
		toy = preload("res://scripts/traps/toy_trap.gd").new()
		add_child(toy)
		toy.build(kind, radius, precise)
		return
	var soap := kind == "detergente"
	if soap:
		pool = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(2.18, 1.86) * radius
		pool.mesh = plane
		var gel := ShaderMaterial.new()
		gel.shader = SOAP
		gel.set_shader_parameter("visibility", 0.56 if careful else 0.95)
		pool.material_override = gel
		pool.position.y = 0.019
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pool)
	batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _sphere
	batch.instance_count = 42 if soap else 32
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = batch
	add_child(inst)
	var palette := ["#30c2ec","#fde16f","#c25273","#64d69c","#9480dc"]
	for i in batch.instance_count:
		var t := (i + 0.5) / batch.instance_count
		var a := i * 2.39996 + (0.0 if careful else 0.65 * sin(i * 4.9))
		var r := radius * (lerpf(0.54, 0.86, t) if soap else sqrt(t) * 0.92)
		var size := lerpf(0.009, 0.038, fract_pos(i)) if soap else lerpf(0.026, 0.038, fract_pos(i))
		destinations.append(Vector3(cos(a)*r, size, sin(a)*r*(0.82 if soap else 1.0)))
		var tint := Color("#adf0ef") if soap else Color(palette[i % palette.size()])
		batch.set_instance_color(i, tint.darkened(0.28) if careful else tint)
	set_progress(1.0)


func fract_pos(i: int) -> float:
	return fposmod(0.618 * i, 1.0)


func set_progress(progress: float) -> void:
	var spread := smoothstep(0.20, 0.96, progress)
	if toy:
		toy.deploy(spread)
		return
	if pool:
		pool.scale = Vector3.ONE * maxf(0.001, spread)
	batch.visible_instance_count = ceili(spread * batch.instance_count)
	for i in batch.visible_instance_count:
		var dst := destinations[i]
		var t := smoothstep(0.0, 1.0, spread * 2.0 - float(i) / batch.instance_count)
		var pos := Vector3(0, dst.y, 0).lerp(dst, t)
		pos.y += 0.02 if pool else (0.045 if careful else 0.135) * absf(sin(2.0 * PI * t)) * (1.0 - t)
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * dst.y), pos))


func splash(world: Vector3, motion: Vector3) -> void:
	age = 0.
	var point := to_local(world)
	point.y = .049
	var size: Vector2 = pool.mesh.size
	var center := Vector2(point.x,point.z)*2./size
	pool.material_override.set_shader_parameter("contact",center)
	drops.clear()
	speeds.clear()
	for i in batch.instance_count:
		var angle := i*2.4
		var impulse := Vector3(cos(angle),.47+fract_pos(i),sin(angle))*(.85+fract_pos(i*5)*1.46)
		drops.append(point)
		speeds.append(impulse+motion.limit_length(3.)*.35)


func can_slip(thief: ThiefNovato) -> bool:
	return (not trail or not trail.has(thief)) and Skating.clear_path(self,thief)


func register_slip(thief: ThiefNovato) -> void:
	if not trail:
		trail = Skating.new()
	trail.record(thief)


func _physics_process(delta: float) -> void:
	if drying and GameState.phase!=GameState.PHASE_SIEGE:
		queue_free()
		return
	if GameState.is_notebook_open:
		return
	var lingering := drying and trail!=null and trail.count()==2 and trail.can_linger()
	if trail and not trail.tick(delta):
		trail = null
		if lingering:
			queue_free()
			return
	if lingering:
		_dry_scale = trail.spread()
		scale = Vector3.ONE*_dry_scale
		var next := trail.slide_next(self,.96)
		if next:
			splash(next.global_position,next.velocity)
			lingering = false
	if age>1.25:
		return
	age += delta
	pool.material_override.set_shader_parameter("age",age)
	for i in drops.size():
		speeds[i] += Vector3.DOWN*delta*9.8
		drops[i] += speeds[i]*delta
		if drops[i].y<.035:
			drops[i].y = .035
			speeds[i] = Vector3.ZERO
		var rest := destinations[i]
		var amount := smoothstep(.55,1.19,age)
		var pos := drops[i].lerp(rest+Vector3.UP*.02,amount)
		var scale := Vector3.ONE*rest.y
		scale.y *= 1.+absf(speeds[i].y)*.49
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(scale),pos))
	if drying and not lingering:
		scale = Vector3.ONE*_dry_scale*maxf(.001,1.-smoothstep(.33,1.22,age))
		if age>=1.22:
			queue_free()
