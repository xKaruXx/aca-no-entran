extends Node3D
## Lata de muestras con tapa esmaltada y una calcomanía de lo que encontró Tino.
const SIZE := Vector3(.208,.115,.153)
const COLORS := {"bloques":"#1776ae","red":"#268472","alarma":"#b64435","harina":"#bd7340",
	"pilas":"#305391","bolitas":"#6756ad","detergente":"#199283"}
var _paint := StandardMaterial3D.new()
var _label := StandardMaterial3D.new()


func _ready() -> void:
	_paint.roughness = .39
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("#ffbd55")
	brass.metallic = .39
	brass.roughness = .32
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("#fff1bc")
	_shell(-.057,.024,.005,_paint)
	_shell(-.053,-.044,.003,brass)
	_shell(.022,.035,0.,brass)
	_shell(.034,.057,.002,enamel)
	var face := PlaneMesh.new()
	face.size = Vector2(.132,.132)
	_label.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_label.alpha_scissor_threshold = .39
	_label.roughness = .84
	var sticker := MeshInstance3D.new()
	sticker.mesh = face
	sticker.material_override = _label
	sticker.position.y = .0576
	sticker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sticker)
	for part: MeshInstance3D in get_children():
		part.set_layer_mask_value(BaseCharacter.DUO_LAYER,true)


func select_sample(id: String) -> void:
	_paint.albedo_color = Color(COLORS.get(id,"#31568e"))
	var ext := "png" if id in ["pilas","bolitas","detergente"] else "svg"
	_label.albedo_texture = load("res://assets/ui/hud/icon_"+id+"."+ext)


# Cuatro anillos redondeados para que el borde reciba luz al girar.
func _shell(low: float, high: float, inset: float, finish: Material) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := SIZE*.5
	var rounds: Array[PackedVector3Array] = []
	for y in [low,low+.003,high-.003,high]:
		var row := PackedVector3Array()
		var bevel := .003 if y==low or y==high else 0.
		for i in 4:
			var x := (half.x-.022-inset)*(1. if i in [0,3] else -1.)
			var z := (half.z-.022-inset)*(1. if i<2 else -1.)
			for corner in 6:
				var a := (i+corner/5.)*PI*.5
				row.append(Vector3(x,y,z)+Vector3(cos(a),0,sin(a))*(.022-bevel))
		rounds.append(row)
	for i in rounds[0].size():
		var j := (i+1)%rounds[0].size()
		for k in 3:
			for v in [rounds[k][i],rounds[k][j],rounds[k+1][i],rounds[k+1][i],rounds[k][j],rounds[k+1][j]]:
				mesh.add_vertex(v)
		for v in [Vector3.UP*high,rounds[3][i],rounds[3][j],Vector3.UP*low,rounds[0][j],rounds[0][i]]:
			mesh.add_vertex(v)
	mesh.generate_normals()
	mesh.index()
	var part := MeshInstance3D.new()
	part.mesh = mesh.commit()
	part.material_override = finish
	add_child(part)
