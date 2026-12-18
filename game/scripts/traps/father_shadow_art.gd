extends Node3D
## Teatro de sombras sobre dos paños interiores del ventanal. El mecanismo
## lleva el reloj, así también se congela el gesto al abrir el cuaderno.
const CURTAIN := preload("res://shaders/father_shadow.gdshader")
const CUTOUT := preload("res://assets/fx/father_shadow.svg")
var _fabric := ShaderMaterial.new()
var _glow := OmniLight3D.new()


func _init() -> void:
	_fabric.shader = CURTAIN
	_fabric.set_shader_parameter("cutout",CUTOUT)
	var mesh := QuadMesh.new()
	mesh.subdivide_width = 51
	mesh.subdivide_depth = 13
	for side in [-1.,1.]:
		var panel := MeshInstance3D.new()
		panel.name = "Izquierda" if side < 0. else "Derecha"
		panel.mesh = mesh
		panel.material_override = _fabric
		panel.custom_aabb = AABB(Vector3(-1.42,.5,.08),Vector3(2.84,2.12,.46))
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(panel)
		panel.set_instance_shader_parameter("side",side)
	_glow.name = "Reflejo"
	_glow.position = Vector3(0.,1.52,.76)
	_glow.light_color = Color("#ffba6b")
	_glow.omni_range = 2.8
	_glow.light_specular = .18
	add_child(_glow)
	pose(0.,0.,0.)


func pose(cloth: float, light: float, time: float) -> void:
	visible = cloth > .002
	_glow.visible = visible and light > .003
	if not visible:
		return
	var t := clampf(time,0.,4.)
	var power := clampf(light,0.,1.) * (.975 + .025*sin(10.*t))
	_fabric.set_shader_parameter("state",Vector3(clampf(cloth,0.,1.),power,t))
	_glow.light_energy = 1.36*power
	if power <= 0.:
		return
	# Asoma detrás de la tela. La muñeca se adelanta al codo y tras la
	# segunda advertencia la figura vuelve a bajar el brazo.
	var rise := smoothstep(.0,.48,t)*(1.-smoothstep(3.45,4.,t))
	var warn := smoothstep(.25,.56,t)*(1.-smoothstep(1.23,1.55,t))
	warn += smoothstep(1.63,1.97,t)*(1.-smoothstep(2.92,3.32,t))
	var wag := warn*sin(13.6*t)
	var shoulder := Vector2(-.092 + .033*sin(3.6*t),1.21 + .228*rise + .018*sin(5.*t))
	var neck := -.096 + .128*sin(3.8*t) + .05*wag
	var arm := .08 + .66*(1.-rise) + .092*warn*sin(13.6*t-.74)
	var wrist := .063 + .254*wag
	_fabric.set_shader_parameter("joints",Vector4(neck,arm,wrist,.042*sin(3.6*t-.45)))
	_fabric.set_shader_parameter("origin",Vector3(shoulder.x,shoulder.y,.83 + .17*rise))
