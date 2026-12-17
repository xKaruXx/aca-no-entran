extends RefCounted
## Una malla por objeto y un acabado común por material. El vidrio conserva su brillo.
# Frente del cajón en coordenadas locales, incluida la orientación del riel.
const DRAWERS := {
	"Lavamanos":["CajonBano",Vector3(0,.693,.336),0.],
	"Biblioteca":["CajonTela",Vector3(0,.814,.246),0.],
	"Aparador":["CajonComedor",Vector3(-.412,.534,0),-PI*.5],
	"MesaLuz":["CajonNoche",Vector3(0,.475,.331),0.],
	"CarroTaller":["CajonCarro",Vector3(0,.703,.319),0.],
	"Cajonera":["CajonPino",Vector3(-.435,.511,0),-PI*.5],
	"ConsolaPasillo":["CajonCartas",Vector3(0,.311,.251),0.]
}
static var meshes := {}
static var _finishes := {}
static var _shadow: PlaneMesh
const WOODS := ["Oak","Honey","Walnut","Mocha"]
const FABRICS := ["Granate","Linen","Piping","Damask","Teal","Sky","Coral","Flannel","Cotton","Denim","Suede","LampSilk"]
const LEAVES := ["Jade","Sprout","Pine"]
const INDOOR_PLANTS := ["Ficus","ColganteVerde","Aromaticas"]
const WIND_MODE := {"Tendedero":1,"Banderas":2,"Naranjo":3,"Jardinera":3,"Ficus":4,"Cortinas":5,"ColganteVerde":6,"Aromaticas":7}
const FITTINGS := ["LlaveCuerda","Volante","Gramofono","Vinilo","CajitaMusical","Cisne","Despertador","Campanas","Minutero","TapaTomate","RobotTambor","BrazoIzq","BrazoDer","AgujaPresion","Carillon","Viga","Botiquin","Aromaticas","Sombrero","Balaustrada"]
const FLOATING := ["Galletita","PilaControl","DialRadio","PilasRepuesto","TapaJardin","TapaRopas","TapaViaje","Corrediza","BarandaHueco","Escalera","EscaleraBajada","Umbral","Aplique","Flexo","LuzTaller","Guarda","Ducha","Guirnalda","Matas","Pava","Palangana","Espuma","Griferia","Tambor","Banderas","TapaCaja","TapaConducto","Pendulo","Globo","EjeGlobo","Telescopio","Piquete","Espejo","RopaLimpia","Toallero","ColganteVerde","Pelota","Pinturas","Especiero","Silla","Merienda","Cortinas","Control","Mochila","Pato","Aspas","Colgante","Velador","VajillaMesa","Peluche","Tendedero","Cortina","Llaves","Marco","Puerta","Panel","Rodapie","Porcion","Gaseosa","CajaPizza","Bloque0","Bloque1","Bloque2","Bloque3","Bolsa","Ventana","Camping","Vajilla","Cafetera","Joyero","Album","Portatil","Herramientas"]


static func _load_meshes() -> void:
	if not meshes.is_empty():
		return
	# El catálogo es el único consumidor del GLB. Usar sus mallas directamente
	# evita copiar todos los vértices y niveles de detalle al abrir la casa.
	# Los acabados específicos de una instancia se aplican con overrides.
	var library := preload("res://assets/models/props/hogar.glb").instantiate()
	for source in library.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = source.mesh
		for i in mesh.get_surface_count():
			var base := mesh.surface_get_material(i) as StandardMaterial3D
			if not base:
				continue
			var key := base.resource_name
			if not _finishes.has(key):
				if key in WOODS or key in FABRICS or key in LEAVES:
					var mat := ShaderMaterial.new()
					mat.shader = preload("res://shaders/stylized_toon_prop.gdshader")
					mat.resource_name = key
					mat.set_shader_parameter("albedo_color", base.albedo_color)
					mat.set_shader_parameter("roughness_val",.49 if key in WOODS else .88)
					if key in ["Teal","Denim","Coral","Flannel"]:
						mat.set_shader_parameter("textile",1.)
					mat.set_shader_parameter("finish", 1 if key in WOODS else (2 if key in FABRICS else 3))
					_finishes[key] = mat
				else:
					var pbr := base.duplicate() as StandardMaterial3D
					pbr.roughness = .23 if key in ["Glass","Screen","Metal","Brass","Copper"] else .48
					if key in ["Metal","Brass","Copper"]:
						pbr.metallic = .53 if key=="Metal" else .46
						pbr.roughness = .32 if key=="Metal" else .24
					elif key in ["Glass","Screen"]:
						pbr.clearcoat_enabled = true
						pbr.clearcoat = .67
						pbr.clearcoat_roughness = .16
						pbr.roughness = .14
					_finishes[key] = pbr
			mesh.surface_set_material(i,_finishes[key])
		meshes[str(source.name)] = mesh
	library.free()


static func contact(parent: Node3D, at: Vector3, size: Vector2) -> void:
	if not _shadow:
		_shadow = PlaneMesh.new()
		_shadow.size = Vector2.ONE
		var shadow_mat := ShaderMaterial.new()
		shadow_mat.shader = preload("res://shaders/contacto.gdshader")
		_shadow.material = shadow_mat
	var patch := MeshInstance3D.new()
	patch.name = "Contacto"
	patch.mesh = _shadow
	patch.position = at + Vector3.UP*.027
	patch.scale = Vector3(size.x,1.,size.y)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(patch)


static func spawn(parent: Node3D, id: String, at:=Vector3.ZERO) -> MeshInstance3D:
	if meshes.is_empty():
		_load_meshes()
	var part := MeshInstance3D.new()
	part.mesh = meshes[id]
	part.name = id
	part.position = at
	parent.add_child(part)
	if id in INDOOR_PLANTS or id in ["Sofa","Butaca","CamaMaximo","CamaConstantino","CamaDoble","Llaves","Especiero","Pava","VajillaMesa","Peluche","Sombrero","RopaLimpia"]:
		part.set_meta("home_piece",id)
		part.add_to_group("reactive_props")
	if WIND_MODE.has(id):
		part.add_to_group("wind_exposed")
		part.set_instance_shader_parameter("wind_mode",WIND_MODE[id])
		part.extra_cull_margin = .34
	if DRAWERS.has(id):
		var spec: Array = DRAWERS[id]
		var drawer := MeshInstance3D.new()
		drawer.name = "Cajon"
		drawer.mesh = meshes[spec[0]]
		drawer.position = spec[1]
		drawer.rotation.y = spec[2]
		part.add_child(drawer)
	if id not in FLOATING and id not in FITTINGS:
		var bounds := part.mesh.get_aabb()
		var extent := Vector2(bounds.size.x,bounds.size.z)
		if id in ["Comedor","Ratona"]: extent *= .67
		if id == "Ficus": extent = Vector2(.61,.61)
		if id == "Perchero": extent = Vector2(.59,.59)
		if id == "Naranjo": extent = Vector2(1.63,1.63)
		if id == "Pergola": extent = Vector2(3.24,.64)
		contact(part,Vector3.ZERO,extent*1.41)
	return part


static func lamp(parent: Node3D, id: String, at: Vector3, silk: ShaderMaterial) -> void:
	var obj := spawn(parent,id,at)
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in obj.mesh.get_surface_count():
		if obj.mesh.surface_get_material(i).resource_name == "LampSilk":
			obj.set_surface_override_material(i,silk)
