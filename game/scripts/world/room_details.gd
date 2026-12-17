extends RefCounted
const HOME_ART := preload("res://scripts/world/home_furniture.gd")
const WIND_UP := preload("res://scripts/world/clockwork_decoy.gd")
## Decoración sobre las superficies y en los márgenes libres del plano.
const INK := "#392c34"
const WOOD := "#96643c"
const GOLD := "#edba62"
const IVORY := "#f4ddae"
const BLUE := "#467380"
const RED := "#c95d4a"
const BOOKS := [RED, "#6d8193", GOLD, "#508474", "#e1ab7b", "#9d5960"]
var house: Node
var art: Node
var lamps: Array[OmniLight3D] = []
var shades: Array[ShaderMaterial] = []
var wall_finishes := {}
var ducks: Array[Node3D] = []
var clothesline: MeshInstance3D
var drum: Node3D
var pendulum: Node3D
var globe: Node3D
var horse: Node3D
var _t := 0.
var _spin := 0.
var _power_on := false
var _rock := 0.
var _rock_speed := 0.
var _near_horse := false


func animate(delta: float) -> void:
	if not drum: return # El lavadero abre con el acto 2.
	_t += delta
	if clothesline:
		var fade := false
		for twin in house.get_tree().get_nodes_in_group("twins"):
			var p: Vector3 = clothesline.to_local(twin.global_position)
			if p.x > .05 and p.x < 5.47 and absf(p.z-4.34)<2.46:
				fade = true
				break
		clothesline.transparency = move_toward(clothesline.transparency,.77 if fade else 0.,delta*4.)
	# Los cambios de sentido del tambor pasan por reposo. Sin luz se frena por inercia.
	var target := 3.9*tanh(sin(_t*1.19)*3.) if _power_on else 0.
	_spin = move_toward(_spin,target,delta*(5.4 if _power_on else 3.3))
	drum.rotation.z += delta*_spin
	for duck in ducks:
		var t := _t*2.12+duck.global_position.x
		duck.position.y = .012*sin(t)
		duck.rotation = Vector3(.027*sin(t*.78),.18*sin(t*.57),.064*sin(t+.6))
	if pendulum:
		pendulum.rotation.z = .16*sin(3.61*_t)
	if globe:
		globe.basis = Basis(Vector3.BACK,.37)*Basis(Vector3.UP,.16*_t)
	if horse:
		var near := false
		for twin in house.get_tree().get_nodes_in_group("twins"):
			if twin.global_position.distance_squared_to(horse.global_position) < 2.8:
				near = true
		if near and not _near_horse:
			_rock_speed = .83
		_near_horse = near
		_rock_speed -= (_rock*36.+_rock_speed*1.7)*minf(.05,delta)
		_rock += _rock_speed*minf(.05,delta)
		horse.rotation.z = _rock
		horse.position.y = 1.66*_rock*_rock


func setup(owner: Node) -> void:
	house = owner
	art = owner.art
	EventBus.power_restored_changed.connect(_power)


func disconnect_power() -> void:
	if EventBus.power_restored_changed.is_connected(_power):
		EventBus.power_restored_changed.disconnect(_power)


func _power(on: bool) -> void:
	_power_on = on
	for lamp in lamps:
		lamp.visible = on
	for shade in shades:
		shade.set_shader_parameter("emission_strength",1.2 if on else 0.)


const WALL_PAINT := {
	"cocina":"#d1d9b9","lavadero":"#b4d2d6","aseo":"#bfd6d0","baño":"#a9c8c7",
	"garage":"#afaca0","gemelos":"#9fbdcd","padres":"#b8c6ad","estudio":"#9eb6a8"
}


func wall(floor_id: int,room: String) -> Material:
	var key := room if WALL_PAINT.has(room) else str(floor_id)
	if wall_finishes.has(key):
		return wall_finishes[key]
	if floor_id == -1:
		wall_finishes[key] = art._make_brick_mat()
	else:
		var mat: ShaderMaterial = art._make_plaster_wall_mat(2.58)
		var base: String = {0:"#d8ccad",1:"#a9bfb5",2:"#deb47f"}[floor_id]
		mat.set_shader_parameter("wall_color",Color(WALL_PAINT.get(room,base)))
		if room in ["cocina","lavadero","aseo","baño"]:
			mat.set_shader_parameter("ceramic",true)
			mat.set_shader_parameter("trim_color",Color("#759989" if room=="cocina" else "#487984"))
		elif room=="gemelos":
			mat.set_shader_parameter("stars",true)
		elif room=="garage":
			mat.set_shader_parameter("workbay",true)
		wall_finishes[key] = mat
	return wall_finishes[key]


func _box(root: Node3D,p: Vector3,size: Vector3,color: String) -> MeshInstance3D:
	return house._box(root,p,size,color)


func _cyl(root: Node3D,p: Vector3,r: float,h: float,color: String,rot:=Vector3.ZERO) -> MeshInstance3D:
	return art._add_cyl(root,"Rim",r,r,h,p,art._make_prop_mat(Color(color)),rot)


func _ball(root: Node3D,p: Vector3,r: float,color: String,stretch:=Vector3.ONE) -> void:
	art._add_sphere(root,"Round",r,2*r,p,art._make_prop_mat(Color(color)),stretch)


func _lamp(root: Node3D,p: Vector3, pendant:=false,model:="") -> void:
	var mat: ShaderMaterial = art._make_prop_mat(Color(IVORY),.65,.035,0.,Color("#ffc888"),false)
	shades.append(mat)
	mat.set_shader_parameter("emission_strength",1.2 if _power_on else 0.)
	HOME_ART.lamp(root,model if model!="" else ("Colgante" if pendant else "Velador"),p,mat)
	var light := OmniLight3D.new()
	light.position = p + Vector3.UP*(-.24 if pendant else .5)
	if model=="Flexo": light.position += Vector3(.23,-.058,0)
	if model=="Aplique": light.position = p+Vector3(0,-.18,.45)
	light.omni_range = 5.8 if pendant else 3.9
	light.light_energy = .94 if pendant else .53
	light.light_color = Color("#ffcd93")
	light.shadow_enabled = true
	light.light_size = .136
	light.shadow_blur = 1.72
	light.visible = _power_on
	root.add_child(light)
	lamps.append(light)


func _rug(root: Node3D,p: Vector3,size: Vector2,base: String,edge: String) -> void:
	var rug := _box(root,p+Vector3.UP*.006,Vector3(size.x,.012,size.y),base)
	var mat: ShaderMaterial = art._make_rug_mat(rug)
	mat.set_shader_parameter("rug_base",Color(base))
	mat.set_shader_parameter("rug_border",Color(edge))
	mat.set_shader_parameter("border_width",.07)
	rug.material_override = mat


func _shelf(root: Node3D,p: Vector3,books: bool) -> void:
	var rack: Node3D = house._group(root,"Shelf",p)
	house._solid(rack,Vector3(0,.83,0),Vector3(2.05,1.66,.43))
	HOME_ART.spawn(rack,"Biblioteca" if books else "Archivo")


func _frame(root: Node3D,p: Vector3,size: Vector2) -> void:
	art._add_painting(root,"Travel",p,Vector3(size.x,size.y,.075),art._make_prop_mat(Color(INK)),null)


func _bear(root: Node3D,p: Vector3,tint: String) -> void:
	var bear := HOME_ART.spawn(root,"Peluche",p)
	bear.rotation.y = .28 if tint=="#bf8145" else -.28


func _bedrooms(root: Node3D,kids: bool,w: float) -> void:
	var center := w*.5 if kids else 4.6
	_rug(root,Vector3(center,0,4.88),Vector2(3.45 if kids else 5.1,1.69), "#bc8453" if kids else "#7a9791", "#753d36" if kids else "#354f5e")
	for s in [-1,1]:
		var x: float = (1.48 if s<0 else w-1.48) if kids else 2.5+s*1.87
		if kids:
			_bear(root,Vector3(x,.8,1.46),"#bf8145" if s<0 else "#d4c6b5")
			_frame(root,Vector3(x,1.91,.115),Vector2(1.21,.83))
		else:
			HOME_ART.spawn(root,"MesaLuz",Vector3(x,0,1.02))
			_lamp(root,Vector3(x,.686,1.02))
			house._solid(root,Vector3(x,.32,1.02),Vector3(.65,.64,.68))
	if kids:
		HOME_ART.spawn(root,"MesaLuz",Vector3(.52,0,4.56))
		house._solid(root,Vector3(.52,.27,4.56),Vector3(.63,.54,.65))
		_lamp(root,Vector3(.52,.686,4.56))
		HOME_ART.spawn(root,"Cuadernos",Vector3(2.88,0,3.6))
		HOME_ART.spawn(root,"ConsolaPasillo",Vector3(5.45,0,.37))
		house._solid(root,Vector3(5.45,.24,.37),Vector3(1.6,.49,.53))
	else:
		_frame(root,Vector3(2.48,1.93,.11),Vector2(1.8,.86))
		_shelf(root,Vector3(8.56,0,.37),true)
		art._add_potted_plant(root,"Fern",Vector3(7.96,1.6,.42),.64)


func _garage(root: Node3D) -> void:
	_shelf(root,Vector3(1.25,0,.35),false)
	HOME_ART.spawn(root,"Pinturas",Vector3(1.25,1.68,.35))
	for s in [-1,1]:
		_box(root,Vector3(1.84+s*1.37,.014,3.81),Vector3(.075,.022,5.14),IVORY)

func _backyard(root: Node3D,w: float,d: float) -> void:
	# El último tronco queda en el hueco entre los dos bancos.
	var trees := [1.33,10.05,20.17]
	for i in trees.size():
		var p := Vector3(trees[i],0,d-1.65)
		HOME_ART.spawn(root,"Naranjo",p).rotation.y = i*1.23
		house._solid(root,p+Vector3.UP*.84,Vector3(.42,1.68,.42))
	var goal: Node3D = house._group(root,"Goal",Vector3(14,0,d-1.6))
	for s in [-1,1]:
		_cyl(goal,Vector3(1.16*s,.69,0),.052,1.38,IVORY)
		_box(goal,Vector3(1.16*s,.04,.47),Vector3(.075,.08,.96),IVORY)
		house._solid(goal,Vector3(s*1.16,.69,0),Vector3(.11,1.38,.11))
	_cyl(goal,Vector3(0,1.38,0),.056,2.4,IVORY,Vector3(0,0,90))
	var net := preload("res://scripts/world/goal_net.gd").new()
	goal.add_child(net)
	var ball := preload("res://scripts/world/rolling_ball.gd").new()
	ball.position = Vector3(13.4,.195,5.31)
	ball.goal = goal
	ball.net = net
	root.add_child(ball)
	var grill := Vector3(6.,0,d-1.6)
	HOME_ART.spawn(root,"Parrilla",grill)
	house._solid(root,grill+Vector3.UP*.51,Vector3(.78,1,.78))


# Las huellas se declaran en coordenadas del cuarto. El mismo volumen sirve
# para los cuerpos físicos y para la cuadrícula de los ladrones y Tiimo.
func _place(root: Node3D, model: String, x: float, z: float, size: Vector3, yaw:=0.) -> Node3D:
	var p := Vector3(x,0,z)
	var mesh := HOME_ART.spawn(root,model,p)
	mesh.rotation.y = yaw
	house._solid(root,p+Vector3.UP*size.y*.5,size)
	return mesh


func wind_up(support: Node3D, device: String, at:=Vector3.ZERO, moving: Node3D=null) -> void:
	var mechanism := WIND_UP.new()
	mechanism.mount(support,device,at,moving)


func _music_table(root: Node3D, device: String, x: float, z: float, yaw:=0.) -> void:
	var footprint := Vector3(.63,.62,.94) if absf(sin(yaw))>.7 else Vector3(.94,.62,.63)
	var table := _place(root,"Discoteca",x,z,footprint,yaw)
	var front: float = {"Despertador":.157,"CajitaMusical":.106,"Minutero":.11,"Gramofono":.038}.get(device,0.)
	wind_up(table,device,Vector3(0,.618,front))


func _machine(root: Node3D, device: String, x: float, z: float) -> void:
	var tall := device=="Nido"
	var support: Node3D = house._group(root,"Soporte"+device,Vector3(x,0,z))
	house._solid(support,Vector3(0,.68,0),Vector3(.56,1.36,.45) if tall else Vector3(.77,1.36,.52))
	wind_up(support,device)


func primary_rooms(root: Node3D) -> void:
	_music_table(root,"Gramofono",-1.53,-5.49)
	_music_table(root,"Minutero",7.46,-1.78,-PI*.5)


func _string_lights(root: Node3D, p: Vector3) -> void:
	var mat: ShaderMaterial = art._make_prop_mat(Color("#ffe3a4"),.41,.02,0.,Color("#ffca80"),false)
	shades.append(mat)
	HOME_ART.lamp(root,"Guirnalda",p,mat)
	for s in [-1,1]:
		var light := OmniLight3D.new()
		light.position = p + Vector3(s*1.59,1.92,-.43)
		light.light_color = Color("#ffb66f")
		light.light_energy = .91
		light.omni_range = 4.57
		light.visible = _power_on
		root.add_child(light)
		lamps.append(light)


func window_light(root: Node3D) -> void:
	# La fuente queda fuera de la casa. El marco recorta la luz de luna.
	var moon := SpotLight3D.new()
	root.add_child(moon)
	moon.position = Vector3(-.81,2.97,-3.4)
	moon.look_at(root.to_global(Vector3(.72,0,2.61)),Vector3.UP)
	moon.spot_range = 8.85
	moon.spot_angle = 22.
	moon.spot_attenuation = .71
	moon.light_color = Color("#97baff")
	moon.light_energy = 1.5
	moon.light_size = .081
	moon.shadow_enabled = true
	moon.shadow_blur = 1.46
	moon.add_to_group("window_moonlight")


# Macizos bajos en grupos cortos para que el frustum de cada cámara descarte
# los que quedan fuera de su vista. Las puertas y el arco conservan su espacio.
func _flowerbeds(root: Node3D) -> void:
	for bed in [Vector3(.24,0,7.94),Vector3(6.7,0,7.97),Vector3(15.5,0,7.91),Vector3(21.12,0,7.94),Vector3(7.32,0,.29),Vector3(20.65,0,.32)]:
		var group := MultiMeshInstance3D.new()
		var flowers := MultiMesh.new()
		flowers.transform_format = MultiMesh.TRANSFORM_3D
		flowers.mesh = HOME_ART.meshes["Matas"]
		flowers.instance_count = 9
		for i in flowers.instance_count:
			var s := .48+.34*(.5+.5*sin(i*31.44+bed.x+i*1.42))
			var axis := Basis(Vector3.UP,i*1.729+bed.x).scaled(Vector3.ONE*s)
			var offset := Vector3(.394*i,0,.11*sin(i*1.31))
			flowers.set_instance_transform(i,Transform3D(axis,offset))
		group.name = "Cantero"
		group.position = bed
		group.multimesh = flowers
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(group)
		group.set_instance_shader_parameter("wind_mode",3)
		group.add_to_group("wind_exposed")


func _outdoors(root: Node3D,id: String) -> void:
	if id == "patio":
		for x in [4.12,12.29,21.69]:
			_string_lights(root,Vector3(x,0,8.31))
		_flowerbeds(root)
		_place(root,"Picnic",4.1,3.74,Vector3(2.32,.86,1.96))
		# Un metro libre hasta el muro para la cápsula de 84 cm del Grandote.
		for x in [17.8,22.54]:
			_place(root,"BancoJardin",x,7.53,Vector3(2.27,.92,.77),PI)
		for x in [1.48,6.7,17.4,22.1]:
			art._add_potted_plant(root,"Malvon",Vector3(x,0,.6),.82)
	else:
		_place(root,"BancoJardin",5.81,.71,Vector3(2.27,1.05,.79))
		_place(root,"Picnic",5.83,6.57,Vector3(2.32,.86,1.96))
		art._add_potted_plant(root,"Malvon",Vector3(4.28,0,.63),1.25)
		HOME_ART.spawn(root,"Pergola",Vector3(3,0,9.12))
		for x in [1.52,4.48]:
			house._solid(root,Vector3(x,1.,9.12),Vector3(.26,2.,.77))
		_rug(root,Vector3(3,0,8.52),Vector2(1.92,.99),"#bd8860","#80453a")


func _details(root: Node3D,id: String,d: float) -> void:
	match id:
		"cocina":
			_place(root,"Alacena",4.93,.61,Vector3(2.11,2.11,.75))
			var unit := _place(root,"MesaLuz",.61,3.14,Vector3(.73,.68,.71),PI*.5)
			wind_up(unit,"Minutero",Vector3(0,.685,.157))
			_lamp(root,Vector3(5.3,2.54,4.24),true)
		"lavadero":
			# Dejar libre el rincón del tirador de la puerta de servicio.
			_machine(root,"Compresor",2.51,.56)
			_lamp(root,Vector3(3.64,2.47,4.83),true)
		"baño","aseo":
			_lamp(root,Vector3(1.61,2.49,.84),true)
			HOME_ART.spawn(root,"Ducha",Vector3(.147,0,d*.5-.96))
			# El muro de corte mide 53 cm. Respaldo propio para el botiquín.
			_box(root,Vector3(4.,.973,.133),Vector3(1.13,1.944,.106),WOOD)
			_box(root,Vector3(2.96,.838,.133),Vector3(.962,1.676,.102),WOOD)
			HOME_ART.spawn(root,"Botiquin",Vector3(2.96,.917,.291))
		"garage":
			_machine(root,"Compresor",7.83,.61)
			_place(root,"BancoTrabajo",5.86,.58,Vector3(2.48,2.17,.84))
			_place(root,"CarroTaller",8.38,5.26,Vector3(.73,1.08,1.32),-PI*.5)
			_place(root,"Cubiertas",8.19,9.98,Vector3(.86,.81,.86))
			_place(root,"Cubiertas",7.33,10.34,Vector3(.86,.81,.86))
			_place(root,"Archivo",5.87,11.56,Vector3(2.06,1.58,.49),PI)
			_lamp(root,Vector3(5.46,2.69,2.18),true,"LuzTaller")
		"patio","lateral":
			_outdoors(root,id)
			if id=="patio":
				_machine(root,"Nido",7.84,1.09)
				_place(root,"Reposera",20.37,4.52,Vector3(.82,.86,1.61),-.14)
				_place(root,"Reposera",21.69,4.27,Vector3(.82,.86,1.61),.11)
			else:
				_machine(root,"Nido",1.21,.77)
				_place(root,"Reposera",1.13,6.68,Vector3(.82,.86,1.61),.07)
		"hall":
			_place(root,"Paraguero",3.52,1.32,Vector3(.44,.84,.46))
			HOME_ART.spawn(root,"Zapatillas",Vector3(3.54,0,2.05)).rotation.y = -1.18
			var clock := _place(root,"RelojPie",.52,7.53,Vector3(.62,2.15,.84),PI*.5)
			pendulum = HOME_ART.spawn(clock,"Pendulo",Vector3(0,1.332,.376))
			wind_up(clock,"RelojPie",Vector3.ZERO,pendulum)
			_place(root,"BancoJardin",3.48,7.96,Vector3(.78,1.,2.29),-PI*.5)
		"pasillo":
			_music_table(root,"Despertador",1.68,.52)
			_place(root,"ConsolaPasillo",9.48,.44,Vector3(.94,.65,.58))
			_place(root,"BancoJardin",15.87,.57,Vector3(2.31,1.,.8))
			_lamp(root,Vector3(10.45,2.53,1.27),true)
		"padres":
			_lamp(root,Vector3(6.82,1.77,.114),false,"Aplique")
			HOME_ART.spawn(root,"Sombrero",Vector3(6.69,1.32,.122))
			_music_table(root,"CajitaMusical",6.62,.56)
			_place(root,"Ropero",.58,5.31,Vector3(.91,2.25,2.21),PI*.5)
			_place(root,"Butaca",8.71,5.84,Vector3(1.12,1.,1.04),-2.42)
			_place(root,"MesaLuz",7.58,5.97,Vector3(.67,.68,.67))
			HOME_ART.spawn(root,"Cuadernos",Vector3(7.58,.691,5.97)).scale = Vector3.ONE*.72
		"gemelos":
			HOME_ART.spawn(root,"Aromaticas",Vector3(4.49,1.12,.262))
			HOME_ART.spawn(root,"Banderas",Vector3(5.38,0,.025)).scale.x = .84
			_place(root,"Cohete",8.29,5.63,Vector3(.66,1.34,.42),-.53)
			HOME_ART.spawn(root,"Zapatillas",Vector3(6.94,0,4.36)).rotation.y = -.42
			_lamp(root,Vector3(6.21,2.46,3.09),true)
		"estudio":
			_music_table(root,"Gramofono",.56,2.39,PI*.5)
			_place(root,"Pizarra",5.46,.32,Vector3(1.83,1.78,.27))
			_place(root,"MesaLuz",6.93,.67,Vector3(.67,.67,.67))
			var base := HOME_ART.spawn(root,"EjeGlobo",Vector3(6.93,.691,.67))
			globe = HOME_ART.spawn(base,"Globo",Vector3(0,.597,0))
			HOME_ART.spawn(root,"Cuadernos",Vector3(9.28,.997,1.97)).scale = Vector3.ONE*.78
		"taller":
			_machine(root,"Compresor",8.61,.61)
			_place(root,"CarroTaller",9.35,6.64,Vector3(.73,1.08,1.32),-PI*.5)
			_place(root,"BancoTrabajo",6.01,.62,Vector3(2.49,2.13,.86))
			_place(root,"Cubiertas",8.83,8.95,Vector3(.86,.81,.86))
			_place(root,"Barrica",7.82,9.28,Vector3(.8,.96,.8))
			_lamp(root,Vector3(5.64,2.62,1.89),true,"LuzTaller")
		"deposito":
			_machine(root,"Compresor",2.97,.6)
			for z in [5.86,6.82,7.78]:
				_place(root,"Barrica",.66,z,Vector3(.81,.96,.81))
			_lamp(root,Vector3(2.02,2.49,3.47),true,"LuzTaller")
		"baules":
			_music_table(root,"RobotTambor",4.42,.52)
			horse = _place(root,"Caballito",5.26,4.23,Vector3(1.48,1.,.51))
			_lamp(root,Vector3(4.52,1.84,.153),false,"Aplique")
			_place(root,"Ropero",6.42,.67,Vector3(2.21,2.25,.95))
			_place(root,"Tripode",7.76,7.12,Vector3(.99,1.29,.96))
			HOME_ART.spawn(root,"Telescopio",Vector3(7.76,1.31,7.12)).rotation = Vector3(0,.56,.39)
			HOME_ART.spawn(root,"Banderas",Vector3(2.27,0,.12))
		"altillo":
			_rug(root,Vector3(1.88,0,5.85),Vector2(2.34,2.97),"#689995","#355361")
			_place(root,"Butaca",.87,2.47,Vector3(1.08,1.,1.08),.61)
			var pedestal := _place(root,"Pedestal",.66,4.,Vector3(.59,.55,.59),PI*.5)
			wind_up(pedestal,"Despertador",Vector3(0,.587,.143))
		"pa","ss","aa":
			# El rellano se mantiene despejado, con la baranda pegada al tabique.
			for x in [.17,3.83]:
				HOME_ART.spawn(root,"Balaustrada",Vector3(x,0,d-.86)).rotation.y = PI*.5
			if id=="aa": HOME_ART.spawn(root,"Aromaticas",Vector3(2.,1.136,.255))
			if id=="ss": HOME_ART.spawn(root,"Sombrero",Vector3(2.,1.531,.125))


func dress(root: Node3D,id: String,w: float,d: float) -> void:
	_details(root,id,d)
	match id:
		"padres","gemelos":
			_bedrooms(root,id=="gemelos",w)
			if id=="gemelos":
				wind_up(root.get_node("ConsolaPasillo"),"RobotTambor",Vector3(0,.676,0))
		"patio":
			_backyard(root,w,d)
		"garage":
			_garage(root)
		"hall","pasillo":
			if id == "hall":
				_rug(root,Vector3(2,0,5.3),Vector2(1.8,4.2),"#c66d46","#603933")
			else:
				_rug(root,Vector3(8,0,2),Vector2(12.5,1.76),"#8b4b4a","#d3aa73")
				art._add_potted_plant(root,"Fern",Vector3(w-.43,0,d-.49),1.1)
			art._add_potted_plant(root,"Fern",Vector3(.46,0,d-.48),1.18)
		"lavadero":
			# Contra la pared sobre el cesto. Desde la cámara isométrica se
			# ven el balde en reposo y los pies de quien cruza la puerta.
			clothesline = HOME_ART.spawn(root,"Tendedero",Vector3(-4.,0,7.04))
			clothesline.rotation.y = PI*.5
			clothesline.scale.x = .764
			_place(root,"Cesto",.64,5.26,Vector3(.61,.81,.61))
			HOME_ART.spawn(root,"ColganteVerde",Vector3(.45,1.05,5.95))
			_rug(root,Vector3(3.31,0,4.53),Vector2(.86,2.21),BLUE,"#384f60")
		"baño","aseo":
			HOME_ART.spawn(root,"Toallero",Vector3(.014,0,d*.52)).rotation.y = PI*.5
			HOME_ART.spawn(root,"Inodoro",Vector3(w-1,0,d-.52)).rotation.y = PI
			house._solid(root,Vector3(w-1,.386,d-.52),Vector3(.672,.772,.706))
			_rug(root,Vector3(1.85,0,d*.52),Vector2(.86,1.52),BLUE,"#365569")
		"cocina":
			# Respaldo del estante. El muro de la cocina se recorta al mirar el comedor.
			_box(root,Vector3(.10,1.07,7.55),Vector3(.14,2.16,2.36),WOOD)
			art._add_box(root,"Azulejos",Vector3(.047,1.43,2.18),Vector3(.185,1.34,7.55),wall(0,id))
			_box(root,Vector3(.13,2.154,7.55),Vector3(.24,.098,2.45),INK)
			HOME_ART.spawn(root,"Guarda",Vector3(.224,1.194,7.55)).rotation.y = PI*.5
			HOME_ART.spawn(root,"Especiero",Vector3(.464,1.69,7.55)).rotation.y = PI*.5
			art._add_potted_plant(root,"Basil",Vector3(1.4,2.,.88),.53)
			_lamp(root,Vector3(1.55,.993,d-1.58))
		"estudio":
			_shelf(root,Vector3(1.62,0,.35),true)
			_rug(root,Vector3(3.66,0,2.32),Vector2(3.58,2.44),BLUE,"#315567")
			_lamp(root,Vector3(w-.72,1.,2.62),false,"Flexo")
			HOME_ART.spawn(root,"SillonEscritorio",Vector3(w-1.8,0,1.52)).rotation.y = 1.36
			house._solid(root,Vector3(w-1.8,.4,1.52),Vector3(.61,.8,.71))
		"deposito","taller","baules","altillo":
			var storage := id in ["altillo","deposito"]
			_shelf(root,Vector3(1.27 if storage else 2.65,0,.35),id=="altillo")
			if id in ["taller","deposito"]:
				for i in 2:
					_cyl(root,Vector3(w*.5,2.05+i*.2,.21),.058,w-.19,"#986448" if i else "#656576",Vector3(0,0,90))
					for j in 4:
						_cyl(root,Vector3(.36+j*(w-.72)/3.,2.05+i*.2,.21),.081,.1,INK,Vector3(0,0,90))
			else:
				for i in 3:
					HOME_ART.spawn(root,"Viga",Vector3(.44+i*(w-.88)/2.,0,.137))
				_box(root,Vector3(w*.5,2.32,.155),Vector3(w,.18,.18),"#563723")
				_bear(root,Vector3(1.75,.88,d-1.39),"#b48867")
				_lamp(root,Vector3(.83,.865,d-1.28))
			if id == "taller":
				HOME_ART.spawn(root,"Pinturas",Vector3(2.65,1.68,.35))
				_lamp(root,Vector3(1.18,1.,d-3.66))
				HOME_ART.spawn(root,"Repuestos",Vector3(1.17,.998,d-1.18))
			if id == "baules":
				_rug(root,Vector3(3,0,4.35),Vector2(3.72,2.56),"#bc785b","#724233")
