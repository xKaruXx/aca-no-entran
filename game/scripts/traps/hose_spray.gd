extends Node3D
## Chorro atado a un punto fijo, con el mismo reloj que el portón y el ladrón.
const WATER := preload("res://shaders/hose_spray.gdshader")
const TIP := preload("res://scripts/traps/hose_art.gd").TIP
const POOL := Vector3(0.,.032,1.4)
const FLIGHT := .085
const DURATION := 1.1
const SPRAY := 68
const KICK := 18
static var _pipe: CylinderMesh
static var _film: PlaneMesh
static var _pearl: SphereMesh
var _stream := MeshInstance3D.new()
var _soap := MeshInstance3D.new()
var _batch := MultiMesh.new()
var _splash := MultiMeshInstance3D.new()
var _sound := preload("res://scripts/traps/bucket_sound.gd").new()
var _hit: Vector3
var _landing: Vector3
var _foot: Vector3
var _contact := -1.
var _elapsed := 0.
var _count := 0


static func _paint(layer: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.set_shader_parameter("layer",layer)
	mat.render_priority = 1 if layer==1 else 2
	return mat


static func prepare_materials() -> void:
	if _pipe:
		return
	_pipe = CylinderMesh.new()
	_pipe.top_radius = 1.
	_pipe.bottom_radius = 1.
	_pipe.height = 1.
	_pipe.radial_segments = 12
	_pipe.rings = 16
	_pipe.cap_top = false
	_pipe.cap_bottom = false
	_pipe.material = _paint(0)
	_film = PlaneMesh.new()
	_film.size = Vector2(2.2,2.59)
	_film.material = _paint(1)
	_pearl = SphereMesh.new()
	_pearl.radial_segments = 10
	_pearl.rings = 5
	_pearl.material = _paint(2)
	if DisplayServer.get_name()!="headless":
		WATER.get_rid()
		for mesh in [_pipe,_film,_pearl]:
			mesh.get_rid()


func _ready() -> void:
	prepare_materials()
	_stream.name = "Chorro"
	_stream.mesh = _pipe
	_stream.position = TIP
	_stream.extra_cull_margin = 3.
	_soap.name = "Espuma"
	_soap.mesh = _film
	_soap.position = POOL
	_splash.name = "Burbujas"
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.use_colors = true
	_batch.mesh = _pearl
	_batch.instance_count = SPRAY+KICK
	_batch.visible_instance_count = 0
	_splash.multimesh = _batch
	for node: GeometryInstance3D in [_stream,_soap,_splash]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	add_child(_sound)
	hide()


func fire(hit: Vector3) -> void:
	_hit = hit
	# Al despejarse el paso, el chorro alcanza el piso antes de la pared.
	var ray := _hit-TIP
	var extra := minf(.48,maxf(0.,_hit.z-.28)/maxf(.01,-ray.z))
	_landing = _hit+ray*extra
	_landing.y = POOL.y
	_sound.position = hit
	_sound.spray()
	_contact = -1.
	pose(0.,1.)
	show()


func splash(local_foot: Vector3) -> void:
	_contact = _elapsed
	_foot = local_foot
	_foot.y = POOL.y
	# El segundo ladrón sólo pisa espuma. El pico ya perdió la presión.
	Sfx.play_at("detergente",to_global(_foot),-10.,1.08,10.)


func _strike(t: float) -> Vector3:
	var p := _hit.lerp(_landing,smoothstep(.16,.57,t))
	return p.lerp(Vector3(-.38,POOL.y,1.26),smoothstep(.78,DURATION,t))


func pose(elapsed: float, life: float) -> void:
	_elapsed = elapsed
	_stream.visible = elapsed<DURATION
	if _stream.visible:
		var ray := _strike(elapsed)-TIP
		var axis := ray.normalized()
		var side := axis.cross(Vector3.UP).normalized()
		_stream.basis = Basis(side,axis,side.cross(axis))
		var front := minf(1.,elapsed/FLIGHT)
		var tail := smoothstep(.94,DURATION,elapsed)
		_stream.set_instance_shader_parameter("state",Vector4(elapsed,ray.length(),front,tail))
	var age := elapsed-_contact if _contact>=0. else elapsed-.34
	var center := (_foot if _contact>=0. else _hit)-POOL
	# A los 0,5 s ya se puede patinar en todo el radio. El último segundo
	# sólo se aclara la película, que sigue resbalando hasta agotarse.
	var spread := smoothstep(.23,.5,elapsed)
	_soap.visible = spread>.001 and life>0.
	if _soap.visible:
		if _soap.scale.x != spread:
			_soap.position = Vector3(_hit.x,POOL.y,_hit.z).lerp(POOL,spread)
			_soap.scale = Vector3.ONE*spread
		_soap.set_instance_shader_parameter("state",Vector4(age,life,center.x,center.z))
	var kicked := _contact>=0. and age<.61
	_splash.visible = elapsed<2. or kicked
	if not _splash.visible:
		return
	_count = 0
	if elapsed<2.:
		for i in SPRAY:
			var birth := FLIGHT+i*.014
			if elapsed>birth and elapsed<birth+.94:
				_drop(i,elapsed-birth,_strike(birth),false)
	if kicked:
		for i in KICK:
			_drop(i,age,_foot,true)
	_batch.visible_instance_count = _count


# Las gotas recuerdan el impacto al nacer. Las burbujas suben más despacio
# y revientan de a una. La segunda patinada levanta sólo la espuma del piso.
func _drop(i: int, age: float, start: Vector3, kicked: bool) -> void:
	var bubble := i%4==0
	var duration := (.58 if kicked else .94) if bubble else .46+.13*cos(i*2.1)
	var u := age/duration
	if u<=0. or u>=1.:
		return
	var a := i*2.39996
	var reach := .71+.31*sin(i*4.32)
	var offset := Vector3(cos(a),0.,sin(a))*reach
	offset.z = maxf(.17-start.z,offset.z)
	var p := start+offset*u
	if bubble:
		p.y += (.57+.66*reach)*u
		p.x += sin(u*8.+a)*.07
	else:
		p.y += 4.9*age*(duration-age)-(start.y-POOL.y)*u*u
	var diameter := (.097 if bubble else .051)*(1.+.4*cos(i*3.56))
	diameter *= smoothstep(0.,.14,u)*(1.-smoothstep(.81,1.,u))
	var size := Vector3.ONE*diameter
	if not bubble:
		size.y *= 1.+1.75*absf(2.*u-1.)
	var tilt := Basis(Vector3.BACK,(2.*u-1.)*offset.x)
	_batch.set_instance_transform(_count,Transform3D(tilt.scaled_local(size),p))
	_batch.set_instance_color(_count,Color(1. if bubble else 0.,reach,1.))
	_count += 1
