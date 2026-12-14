extends RefCounted
## Descripción en metros de la parte que se puede agarrar. Mantener el
## transform sin escala permite usar las mismas medidas en Jolt y en la IK.
const Self := preload("res://scripts/characters/grip_solid.gd")
enum Kind { BALL, CAPSULE, BOX }
var kind: Kind
var pose := Transform3D.IDENTITY
var radius := 0.
var half := Vector3.ZERO


static func ball(center: Vector3, r: float) -> Self:
	var solid := Self.new()
	solid.kind = Kind.BALL
	solid.pose.origin = center
	solid.radius = maxf(.0005,r)
	return solid


static func capsule(a: Vector3, b: Vector3, r: float) -> Self:
	var solid := ball((a+b)*.5,r)
	var axis := b-a
	if axis.length_squared()>.000001:
		solid.kind = Kind.CAPSULE
		solid.half.y = axis.length()*.5
		solid.pose.basis = Basis(Quaternion(Vector3.UP,axis.normalized()))
	return solid


static func box(transform: Transform3D, size: Vector3) -> Self:
	var solid := Self.new()
	solid.kind = Kind.BOX
	solid.half = (size*transform.basis.get_scale()*.5).abs().max(Vector3.ONE*.0005)
	solid.pose = transform.orthonormalized()
	if solid.pose.basis.determinant()<0.:
		solid.pose.basis.x *= -1.
	return solid


func distance(point: Vector3) -> float:
	var p := pose.basis.transposed()*(point-pose.origin)
	if kind==Kind.BOX:
		var q := p.abs()-half
		return q.max(Vector3.ZERO).length()+minf(maxf(q.x,maxf(q.y,q.z)),0.)
	if kind==Kind.CAPSULE:
		p.y -= clampf(p.y,-half.y,half.y)
	return p.length()-radius


func normal(point: Vector3) -> Vector3:
	var p := pose.basis.transposed()*(point-pose.origin)
	if kind==Kind.BOX:
		var delta := p-p.clamp(-half,half)
		if delta.length_squared()>.000000001:
			return pose.basis*delta.normalized()
		var axis := (p.abs()-half).max_axis_index()
		return pose.basis[axis]*(-1. if p[axis]<0. else 1.)
	if kind==Kind.CAPSULE:
		p.y -= clampf(p.y,-half.y,half.y)
	return pose.basis*p.normalized()
