extends MultiMeshInstance3D
## Los nudos exteriores están sujetos al marco. Sólo se simula el desplazamiento
## perpendicular de la red, con tensión hacia los cuatro vecinos y amortiguación.
const COLS := 15
const ROWS := 10
const COUNT := ROWS*COLS
var rest := PackedVector3Array()
var depth := PackedFloat32Array()
var speed := PackedFloat32Array()
var links := PackedVector2Array()
var active := false
var elapsed := 0.


func _ready() -> void:
	var thread := CylinderMesh.new()
	thread.height = 1.
	thread.top_radius = .008
	thread.bottom_radius = .008
	thread.radial_segments = 6
	thread.rings = 0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#d4decd")
	thread.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = thread
	for row in ROWS:
		for col in COLS:
			var i := row*COLS+col
			var y := .032+1.34*row/(ROWS-1)
			rest.append(Vector3(-1.16+2.32*col/(COLS-1),y,.9-.655*y))
			if row>0:
				links.append(Vector2(i-COLS,i))
			if col>0:
				links.append(Vector2(i-1,i))
	depth.resize(COUNT)
	speed.resize(COUNT)
	multimesh.instance_count = links.size()
	_draw_cords()


func strike(point: Vector3, force: float) -> void:
	active = true
	elapsed = 0.
	for row in range(1,ROWS-1):
		for col in range(1,COLS-1):
			var k := row*COLS+col
			var d := Vector2(rest[k].x-point.x,rest[k].y-point.y)
			speed[k] = clampf(speed[k]+force*7.*exp(-6.5*d.length_squared()),-7.,7.)


func _physics_process(delta: float) -> void:
	if not active or GameState.is_notebook_open:
		return
	elapsed += delta
	var steps := maxi(1,ceili(delta*90.))
	var dt := delta/steps
	for step in steps:
		for row in range(1,ROWS-1):
			for col in range(1,COLS-1):
				var k := row*COLS+col
				var tension := depth[k-1]+depth[k+1]+depth[k-COLS]+depth[k+COLS]-4.*depth[k]
				speed[k] += (440.*tension-87.*depth[k]-10.*speed[k])*dt
		for i in COUNT:
			depth[i] += speed[i]*dt
	if elapsed>1.18:
		active = false
		speed.fill(0.)
		depth.fill(0.)
	_draw_cords()


func _draw_cords() -> void:
	for i in links.size():
		var j := int(links[i].x)
		var k := int(links[i].y)
		var a := rest[j]+Vector3.BACK*depth[j]
		var b := rest[k]+Vector3.BACK*depth[k]
		var axis := b-a
		var basis := Basis(Quaternion(Vector3.UP,axis.normalized()))
		basis.y *= axis.length()+.006
		multimesh.set_instance_transform(i,Transform3D(basis,(a+b)*.5))
