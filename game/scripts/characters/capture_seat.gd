extends Node3D
## Asiento temporal. Comparte madera y tapizado con el comedor, sin consumir una silla.
const Home := preload("res://scripts/world/home_furniture.gd")
const CENTER := Vector3(0, 0, .20)
const SIDE_ANGLE := 1.20
static var _short_chair: ArrayMesh
var _loops: Array[MeshInstance3D] = []
var _chair: MeshInstance3D
var _rim: OmniLight3D
var _stance: Vector3
var _angle := 0.
var _approach_time := 0.
var rescue_progress := 0.
var _end := MeshInstance3D.new()
var _line := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	rotation.y = PI
	_chair = Home.spawn(self, "Silla", Vector3(0, .174, .17))
	_chair.rotation.y = PI
	_chair.scale = Vector3(.91, 1., .79)
	_chair.set_layer_mask_value(BaseCharacter.DUO_LAYER, true)
	if not _short_chair:
		_short_chair = _fit_chair(_chair.mesh)
	_chair.mesh = _short_chair
	_rim = BaseCharacter.duo_light(Vector3(-.61, 1.24, -.65))
	add_child(_rim)
	for i in 3:
		var ring := TorusMesh.new()
		ring.inner_radius = .203
		ring.outer_radius = .241
		ring.rings = 48
		ring.ring_segments = 12
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/braided_cord.gdshader")
		mat.set_shader_parameter("flax", Color("#e9ac59") if i == 1 else Color("#ffd58a"))
		var loop := MeshInstance3D.new()
		loop.mesh = ring
		loop.material_override = mat
		loop.set_layer_mask_value(BaseCharacter.DUO_LAYER, true)
		loop.rotation.z = .075 if i == 1 else -.06
		add_child(loop)
		_loops.append(loop)
	_end.mesh = _line
	_end.material_override = _loops[0].material_override.duplicate()
	_end.set_layer_mask_value(BaseCharacter.DUO_LAYER, true)
	add_child(_end)


# Acortar las patas bajo el faldón sin aplastar el respaldo ni modificar la malla compartida.
static func _fit_chair(original: Mesh) -> ArrayMesh:
	var fitted := ArrayMesh.new()
	for i in original.get_surface_count():
		var arrays := original.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for j in points.size():
			var scale_y := .34 if points[j].y < -.066 else .78
			points[j].y = (points[j].y + .066) * scale_y - .05148
			var n := normals[j]
			normals[j] = Vector3(n.x, n.y / scale_y, n.z).normalized()
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		fitted.surface_set_material(i, original.surface_get_material(i))
	return fitted


func begin_rescue(helper: BaseCharacter) -> void:
	_approach_time = 0.
	var start := to_local(helper.global_position) - CENTER
	_angle = clampf(atan2(start.x, -start.z), -SIDE_ANGLE, SIDE_ANGLE)
	_stance = CENTER + Vector3(sin(_angle), 0, -cos(_angle)) * .587


func approach(from: Vector3, speed: float, delta: float) -> Vector3:
	# Desde atrás, rodear el respaldo por el lado elegido sin cortar por el cuerpo.
	var local := to_local(from) - CENTER
	var angle := atan2(local.x, -local.z)
	var target := _stance
	var remaining := wrapf(angle - _angle, -PI, PI)
	if absf(remaining) > .64:
		var step := angle - signf(remaining) * .64
		target = CENTER + Vector3(sin(step), 0, -cos(step)) * .665
	var travel := to_global(target) - from
	travel.y = 0.
	_approach_time += delta
	return (travel * minf(18., 1. / maxf(.001, delta))).limit_length(speed)


func in_place(from: Vector3) -> bool:
	return to_local(from).distance_to(_stance) < .085


func release_loops(helper: BaseCharacter, p: float) -> void:
	rescue_progress = p
	var night := smoothstep(0., .13, p) * (1. - smoothstep(.89, 1., p))
	_rim.visible = not GameState.power_on and night > .001
	_rim.light_energy = night * lerpf(1.26, 1.73, helper.dark_adaptation)
	var toward := (_stance - CENTER).normalized()
	var turns := turns_loose()
	for i in 3:
		var loose := clampf(turns - (2 - i), 0., 1.)
		var loop := _loops[i]
		var pull := smoothstep(.0, .65, loose)
		var fall := smoothstep(.62, 1., loose)
		loop.visible = loose < 1.
		loop.position = Vector3(0, .406 + i * .043, .20) + toward * (.024 * pull + .012 * fall)
		loop.position.y += .017 * sin(PI * pull) - .021 * fall
		loop.scale = Vector3(1. + .10 * pull, 1., .83 + .12 * pull)
		loop.material_override.set_shader_parameter("near_side", Vector2(toward.x, toward.z))
		loop.material_override.set_shader_parameter("unwind", smoothstep(.26, 1., loose))


func turns_loose() -> float:
	return smoothstep(.24, .925, rescue_progress) * 3.


# El extremo libre sigue la pinza. La gravedad curva el tramo que cuelga,
# la punta responde al tirón con un pequeño retraso.
func follow_hand(grip: Dictionary) -> void:
	_end.visible = grip.has("target") and grip.weight > .06
	if not _end.visible:
		return
	var t := turns_loose()
	var near := (_stance - CENTER).normalized()
	var across := Vector3.UP.cross(near)
	var root := to_local(grip.target)
	var weight := float(grip.weight)
	var length := (.06 + .095 * t) * weight
	var swing := (.011 + .025 * sin(TAU * t - 1.04)) * weight
	var last := root + Vector3.DOWN * length + across * swing
	var control := root + (near * .081 + across * .063 + Vector3.DOWN * length * .31) * weight
	_line.clear_surfaces()
	_line.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	# Cada par de tramos comparte exactamente la misma sección en la curva.
	var prev := Transform3D.IDENTITY
	for j in 9:
		var u := j / 8.
		var a := root.lerp(control, u)
		var b := control.lerp(last, u)
		var tangent := a.direction_to(b)
		var x := tangent.cross(across).normalized()
		var current := Transform3D(Basis(x, tangent.cross(x), tangent), a.lerp(b, u))
		if j:
			for k in 9:
				var phi := TAU * k / 8.
				var radial := Vector3(cos(phi), sin(phi), 0)
				_outline(prev, radial, u - .125, k / 8., length)
				_outline(current, radial, u, k / 8., length)
		prev = current
	_line.surface_end()


func _outline(section: Transform3D, radial: Vector3, u: float, v: float, length: float) -> void:
	var normal := section.basis * radial
	_line.surface_set_normal(normal)
	_line.surface_set_uv(Vector2(u * length * .81, v))
	_line.surface_add_vertex(section.origin + normal * (.014 - .005 * u))


func set_loops(amount: float) -> void:
	rescue_progress = 0.
	_end.hide()
	_rim.hide()
	for i in _loops.size():
		var loop := _loops[i]
		var tight := smoothstep(0., 1., amount * 3. - i)
		loop.visible = tight > .01
		loop.position = Vector3(0, (.406 + i * .043) * tight, .20)
		loop.scale = Vector3(1.28 - .28 * tight, 1., 1.15 - .32 * tight)
		loop.material_override.set_shader_parameter("unwind", 0.)


func stand_up() -> void:
	set_loops(0.)
	var fade := create_tween()
	fade.tween_property(_chair, "transparency", 1., .28).set_delay(.19)
	fade.tween_callback(queue_free)
