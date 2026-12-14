extends RefCounted
## Espacio de consultas cinemáticas. Sólo contiene la pieza que está
## resolviendo la mano actual. Nunca empuja la cápsula de juego ni interviene
## en la detección de trampas. Las consultas son síncronas y sin paso de tiempo.
const Self := preload("res://scripts/characters/grip_space.gd")
const Solid := preload("res://scripts/characters/grip_solid.gd")
static var _shared: WeakRef
var _space := PhysicsServer3D.space_create()
var _bodies: Array[RID] = []
var _shapes: Array[Shape3D] = []
var query := PhysicsShapeQueryParameters3D.new()
var state: PhysicsDirectSpaceState3D


static func acquire() -> Self:
	var live: Self = _shared.get_ref() if _shared else null
	if not live:
		live = Self.new()
		_shared = weakref(live)
	return live


func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE:
		for body in _bodies:
			PhysicsServer3D.free_rid(body)
		PhysicsServer3D.free_rid(_space)


func prepare(solid: Solid, obstacles: Array) -> void:
	state = PhysicsServer3D.space_get_direct_state(_space)
	if not state:
		return
	_set_piece(0,solid)
	for i in obstacles.size():
		_set_piece(1+i,obstacles[i])
	for i in range(1+obstacles.size(),_bodies.size()):
		PhysicsServer3D.body_set_collision_layer(_bodies[i],0)


func _set_piece(i: int, solid: Solid) -> void:
	if i==_bodies.size():
		var id := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(id,PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_collision_mask(id,0)
		PhysicsServer3D.body_set_space(id,_space)
		_bodies.append(id)
		_shapes.append(null)
	var shape := _shapes[i]
	match solid.kind:
		Solid.Kind.BALL:
			var ball := shape as SphereShape3D
			if not ball:
				ball = SphereShape3D.new()
			if not is_equal_approx(ball.radius,solid.radius):
				ball.radius = solid.radius
			shape = ball
		Solid.Kind.CAPSULE:
			var bar := shape as CapsuleShape3D
			if not bar:
				bar = CapsuleShape3D.new()
			var height := 2.*(solid.radius+solid.half.y)
			if not is_equal_approx(bar.radius,solid.radius):
				bar.radius = solid.radius
			if not is_equal_approx(bar.height,height):
				bar.height = height
			shape = bar
		Solid.Kind.BOX:
			var box := shape as BoxShape3D
			if not box:
				box = BoxShape3D.new()
				box.margin = .0001
			if not box.size.is_equal_approx(2.*solid.half):
				box.size = 2.*solid.half
			shape = box
	var body := _bodies[i]
	if shape!=_shapes[i]:
		PhysicsServer3D.body_clear_shapes(body)
		PhysicsServer3D.body_add_shape(body,shape.get_rid())
		_shapes[i] = shape
	PhysicsServer3D.body_set_collision_layer(body,1 if i==0 else 2)
	PhysicsServer3D.body_set_state(body,PhysicsServer3D.BODY_STATE_TRANSFORM,solid.pose)


func collide(capsule: CapsuleShape3D, a: Vector3, b: Vector3, mask: int) -> PackedVector3Array:
	query.shape = capsule
	query.collision_mask = mask
	query.transform = Transform3D(Basis(Quaternion(Vector3.UP,a.direction_to(b))),(a+b)*.5)
	# Una falange casi paralela a la cara puede apoyar los dos extremos.
	# El primer par que entrega Jolt no es necesariamente el más profundo.
	var pairs := state.collide_shape(query,6)
	if pairs.size()>2:
		var worst := pairs[0].distance_squared_to(pairs[1])
		for i in range(2,pairs.size(),2):
			var depth := pairs[i].distance_squared_to(pairs[i+1])
			if depth>worst:
				worst = depth
				pairs[0] = pairs[i]
				pairs[1] = pairs[i+1]
	return pairs
