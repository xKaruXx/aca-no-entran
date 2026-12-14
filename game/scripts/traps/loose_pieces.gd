extends Node3D
## Fragmentos físicos de corta vida. Sólo chocan con el escenario y entre sí.
const DEBRIS := 1 << 14
var age := 0.
var paused := false
var pieces: Array[RigidBody3D] = []
var models: Array[MeshInstance3D] = []
var velocities := PackedVector3Array()
var spins := PackedVector3Array()


func scatter(trap: Node3D, point: Vector3, motion: Vector3, charges: int) -> void:
	add_to_group("loose_toys")
	var blocks: bool = trap.toy != null
	var count: int = trap.toy.positions.size() if blocks else trap.batch.instance_count
	var left := 0
	if blocks:
		for brick in trap.toy.get_children():
			if brick.visible:
				left += 1
	else:
		left = trap.batch.visible_instance_count
	var taken := 0
	var material := PhysicsMaterial.new()
	material.friction = .62 if blocks else .19
	material.bounce = .32 if blocks else .52
	for i in count:
		var model: MeshInstance3D
		var collision: CollisionShape3D
		var pose: Transform3D
		if blocks:
			var source: MeshInstance3D = trap.toy.get_child(i)
			if not source.visible:
				continue
			taken += 1
			if taken%charges != 0:
				continue
			model = MeshInstance3D.new()
			collision = CollisionShape3D.new()
			source.hide()
			model.mesh = source.mesh
			pose = source.global_transform
			var box := BoxShape3D.new()
			box.size = Vector3(.15,.083,.093)
			collision.shape = box
		else:
			if i>=left or i<left-ceili(float(left)/charges):
				continue
			model = MeshInstance3D.new()
			collision = CollisionShape3D.new()
			pose = trap.global_transform * trap.batch.get_instance_transform(i)
			var ball := SphereShape3D.new()
			ball.radius = pose.basis.x.length()
			collision.shape = ball
			model.mesh = trap.batch.mesh
			var glass := StandardMaterial3D.new()
			glass.albedo_color = trap.batch.get_instance_color(i)
			glass.roughness = .13
			glass.clearcoat_enabled = true
			glass.clearcoat = .89
			model.material_override = glass
			model.scale = Vector3.ONE*ball.radius
			pose.basis = Basis.IDENTITY
		var body := RigidBody3D.new()
		body.collision_layer = DEBRIS
		body.collision_mask = DEBRIS | 1
		body.continuous_cd = true
		body.mass = .055 if blocks else .021
		body.physics_material_override = material
		body.linear_damp = .91 if blocks else .69
		body.angular_damp = .8
		body.add_child(collision)
		body.add_child(model)
		add_child(body)
		body.global_transform = pose
		var d := pose.origin-point
		d.y = 0.
		var force := .4+2.55*exp(-1.48*d.length_squared())
		var lift := (.61+.39*sin(i*5.2))*(1.31 if blocks else .79)
		body.linear_velocity = d.normalized()*force+Vector3.UP*lift*force+motion.limit_length(3.)*.26
		body.angular_velocity = Vector3(cos(i*3.),sin(i),cos(i*.6))*force*6.
		pieces.append(body)
		models.append(model)
	if not blocks:
		trap.batch.visible_instance_count = left-pieces.size()


# El modelo de Blender tiene el origen en el asiento. La silla deja de bloquear
# el paso al consumirse, pero asiento, patas y respaldo chocan con el escenario.
func topple(chair: MeshInstance3D, hit: Vector3) -> void:
	add_to_group("fallen_chairs")
	var body := RigidBody3D.new()
	body.mass = 3.7
	body.collision_mask = 1
	body.collision_layer = 0
	body.angular_damp = .85
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = .69
	body.physics_material_override.bounce = .18
	_chair_box(body,Vector3.ZERO,Vector3(.502,.145,.51))
	_chair_box(body,Vector3(0,.302,-.232),Vector3(.438,.501,.088))
	for x in [-.192,.192]:
		_chair_box(body,Vector3(x,-.23,0),Vector3(.045,.39,.404))
	add_child(body)
	body.global_transform = chair.global_transform
	chair.reparent(body)
	var push := body.global_position-hit
	push.y = 0.
	push = push.normalized() if push.length_squared()>.001 else Vector3.FORWARD
	body.linear_velocity = push*1.14+Vector3.UP*.46
	body.angular_velocity = Vector3.UP.cross(push)*5.56
	pieces.append(body)
	models.append(chair)


func _chair_box(body: RigidBody3D, at: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = at
	body.add_child(collider)


func _physics_process(delta: float) -> void:
	if paused != GameState.is_notebook_open:
		paused = GameState.is_notebook_open
		if paused:
			velocities.clear()
			spins.clear()
		for i in pieces.size():
			var piece := pieces[i]
			if paused:
				velocities.append(piece.linear_velocity)
				spins.append(piece.angular_velocity)
			piece.freeze = paused
			if not paused:
				piece.linear_velocity = velocities[i]
				piece.angular_velocity = spins[i]
	if paused:
		return
	age += delta
	if age > 2.75:
		queue_free()
	elif age > 2.16:
		for model in models:
			model.transparency = smoothstep(2.16,2.75,age)
