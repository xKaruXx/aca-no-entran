extends Node3D
## El sonido y las partículas sobreviven al objeto consumido.
const BURST := preload("res://shaders/trap_burst.gdshader")
var elapsed := 0.0
var duration := 0.8
var burst: MeshInstance3D
# Nombre, atlas, ancho, altura, segundos, color base, reflejo y brillo propio.
# Los dos primeros parámetros geométricos de la nube escalan con su radio.
const EFFECTS := {
	"harina": ["Harina",preload("res://assets/fx/harina.png"),2.48,.52,1.7,"dadbe0","fff9ee",0.],
	"alarma": ["Ondas",preload("res://assets/fx/alarma.png"),3.45,.83,1.16,"fa572c","ffdf79",.36],
	"bolitas": ["Reflejos",preload("res://assets/fx/bolitas.png"),3.45,.39,.72,"69a8d5","e0fbff",.18],
	"detergente": ["Burbujas",preload("res://assets/fx/detergente.png"),3.58,.43,1.11,"48bdbe","c6fff7",.09],
	"red": ["Tension",preload("res://assets/fx/red.png"),3.88,.77,.86,"b27447","ffe2a3",.08],
	"bloques": ["Estrellas",preload("res://assets/fx/bloques.png"),3.74,.49,.72,"ef5332","ffdb42",.21],
	"silla": ["Golpe",preload("res://assets/fx/silla.png"),3.85,.64,.76,"c57045","ffe09a",.12],
	"alfombra": ["Pelusa",preload("res://assets/fx/alfombra.png"),4.16,.43,.99,"bd8254","f3d7a9",.025],
	"pelota": ["Rebote",preload("res://assets/fx/pelota.png"),1.88,.14,.46,"e28d30","ffed82",.17],
}


static func prepare_materials() -> void:
	BURST.get_rid()


func start(kind: String, at: Vector3, reach: float) -> void:
	global_position = at
	var effect: Array = EFFECTS.get(kind,[])
	if not effect.is_empty(): duration = effect[4]
	var gain := -18. if kind == "paso_suave" else (-12. if kind in ["paso","pelota"] else -8.)
	Sfx.play_at(kind,at,gain)
	if effect.is_empty():
		return
	var size := reach if kind == "harina" else 1.
	burst = MeshInstance3D.new()
	burst.name = effect[0]
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*size*float(effect[2])
	burst.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = BURST
	mat.set_shader_parameter("sheet",effect[1])
	mat.set_shader_parameter("low",Color(effect[5]))
	mat.set_shader_parameter("high",Color(effect[6]))
	mat.set_shader_parameter("glow",effect[7])
	mat.set_shader_parameter("cloud",kind=="harina")
	burst.material_override = mat
	burst.position.y = size*float(effect[3])
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.extra_cull_margin = quad.size.x*.5
	add_child(burst)


func _process(delta: float) -> void:
	if GameState.is_notebook_open:
		return
	elapsed += delta
	var f := elapsed/duration
	if f >= 1:
		queue_free()
		return
	if burst:
		burst.set_instance_shader_parameter("phase",f)
