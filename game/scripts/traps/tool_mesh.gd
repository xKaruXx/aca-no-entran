extends RefCounted
## Superficies de revolución y tubos para los mecanismos de la casa.

var st := SurfaceTool.new()
var vertex_count := 0
var last_ring := 0

func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish() -> ArrayMesh:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = .37
	paint.emission_enabled = true
	paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	paint.emission = Color.WHITE
	paint.emission_energy_multiplier = .15
	st.set_material(paint)
	return st.commit()

func ball(at: Vector3, radius: float, tint: Color) -> void:
	turn(at,Vector3.UP,[-radius,0,-.7*radius,.71*radius,0,radius,.7*radius,.71*radius,radius,0],tint,10)

# Perfil de revolución por pares de altura y radio.
func turn(at: Vector3, axis: Vector3, profile: Array, tint: Color, sides := 14) -> void:
	var u := axis.cross(Vector3.BACK if absf(axis.z)<.95 else Vector3.UP).normalized()
	for i in range(0,profile.size(),2):
		var a := maxi(i-2,0)
		var b := mini(i+2,profile.size()-2)
		var slope := Vector2(profile[b]-profile[a],profile[a+1]-profile[b+1]).normalized()
		_ring(at+axis*profile[i],axis,u,profile[i+1],sides,tint,i>0,slope)

func hoop(at: Vector3, radius: float, width: float, tint: Color) -> void:
	var path := PackedVector3Array()
	for i in 25:
		path.append(at+Vector3(0,sin(TAU*i/24.),cos(TAU*i/24.))*radius)
	tube(path,width,tint)

func tube(path: PackedVector3Array, radius: float, tint: Color, stripe := false) -> void:
	var points := PackedVector3Array()
	for i in path.size()-1:
		points.append(path[i])
		if path[i].distance_squared_to(path[i+1])>.009:
			for j in range(1,4):
				points.append(path[i].cubic_interpolate(path[i+1],path[maxi(0,i-1)],path[mini(i+2,path.size()-1)],.25*j))
	points.append(path[-1])
	var u := Vector3.RIGHT
	for i in points.size():
		var axis := points[maxi(i-1,0)].direction_to(points[mini(i+1,points.size()-1)])
		u = u.slide(axis).normalized()
		if u.is_zero_approx():
			u = axis.cross(Vector3.UP if absf(axis.y)<.95 else Vector3.BACK).normalized()
		_ring(points[i],axis,u,radius,8,tint,i>0,Vector2.RIGHT,stripe)

func _ring(at: Vector3, axis: Vector3, u: Vector3, radius: float, sides: int, tint: Color, connect_ring: bool, slope: Vector2, stripe := false) -> void:
	var start := vertex_count
	var count := 1 if radius==0. else sides
	vertex_count += count
	var v := axis.cross(u)
	for i in count:
		var a := TAU*i/sides
		var normal := u*cos(a)+v*sin(a)
		st.set_color(Color("#daf264") if stripe and i%4==0 else tint)
		st.set_normal(axis*signf(slope.y) if count==1 else normal*slope.x+axis*slope.y)
		st.add_vertex(at+normal*radius)
	if connect_ring:
		for i in sides:
			var p := start-last_ring
			if last_ring>1:
				st.add_index(p+i)
				st.add_index(start+i%count)
				st.add_index(p+(i+1)%last_ring)
			if count>1:
				st.add_index(p+(i+1)%last_ring)
				st.add_index(start+i)
				st.add_index(start+(i+1)%count)
	last_ring = count
