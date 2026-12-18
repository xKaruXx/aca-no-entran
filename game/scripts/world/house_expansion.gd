extends Node3D
const HOME_ART := preload("res://scripts/world/home_furniture.gd")
## Cada planta tiene su propia superficie física. Se conserva la planta baja original.
const STRIDE := 72
const LINK := preload("res://scripts/world/floor_link.gd")
const TILE := preload("res://shaders/house_tile.gdshader")
const WOOD := preload("res://shaders/stylized_wood_floor.gdshader")
const TURF := preload("res://shaders/stylized_lawn.gdshader")
var details := preload("res://scripts/world/room_details.gd").new()
var art: Node
var rooms := {}
var gateways := {}
var stairways := {}
var items := {}
var layers := {}
var grids := {}
var outlines := {}
var solids: Array[Rect2] = []
var plan: Dictionary
var _labels: Array[Label3D] = []
var _fixed_labels: Array[Label3D] = []
var _label_sizes := PackedVector2Array()
var _last_layout: Array = []
@onready var _rig = get_node_or_null("../../CameraRig")
@onready var _hud = get_node_or_null("../../PrototypeHUD/DesignLayer")
var response := preload("res://scripts/world/home_response.gd").new()


func build(level: Node, act: int) -> void:
	art = level
	add_child(response)
	response.collect.call_deferred(art,self)
	details.setup(self)
	plan = GameState.plan
	for id in ["WallSouthCutaway", "WallEastCutaway"]:
		var original: StaticBody3D = art.get_node("Structure/" + id)
		var open := act >= (2 if id == "WallSouthCutaway" else 3)
		original.visible = not open
		original.get_node("Collision").disabled = open
	art.get_node("Exterior/ExteriorBounds/BoundSouthEast").disabled = act >= 3
	gateways[0] = art.get_node("Structure/FrontDoor/DoorInteractable")
	gateways[1] = art.get_node("Structure/FrontBayWindow/WindowInteractable")
	for r in plan.rooms:
		if r.act > act:
			continue
		rooms[r.id] = r
		var f := int(r.floor)
		if not layers.has(f):
			layers[f] = _group(self, "Floor_" + str(f), Vector3(f * STRIDE,0,0))
		if r.act > 1:
			_room(r, layers[f])
	if act == 1:
		_build_grids()
		return
	# El tutorial mantiene sólo su radio. El resto de los actos suma el
	# gramófono del living y el minutero del comedor.
	details.primary_rooms(layers[0])
	if act >= 6:
		var shadow := preload("res://scripts/traps/father_shadow.gd").new()
		layers[0].add_child(shadow)
		shadow.setup(art.get_node("Furniture/CoatRack").position,art.get_node("Structure/FrontBayWindow").transform)
	for d in plan.doors:
		if rooms.has(d.a) and rooms.has(d.b):
			_gap(rooms[d.a], d, 1.6)
			var r: Dictionary = rooms[d.a]
			var threshold := HOME_ART.spawn(layers[int(r.floor)],"Umbral",Vector3(d.x,0,d.z))
			if d.x==r.x or d.x==r.x+r.width: threshold.rotation.y = PI*.5
	for i in plan.entries.size():
		var e: Dictionary = plan.entries[i]
		if e.act <= act:
			var r: Dictionary = rooms[e.room]
			if i > 1:
				_gap(r, e, 1.64)
				_entry(r, e, i)
			_loot(r, i)
	_walls()
	for pair in plan.stairs:
		if not rooms.has(pair[0]) or not rooms.has(pair[1]):
			continue
		var a := int(rooms[pair[0]].floor)
		var b := int(rooms[pair[1]].floor)
		_connect_floors(a,b)
		_connect_floors(b,a)
	if act == 5:
		var mitten := preload("res://scripts/world/basement_courage.gd").new()
		mitten.position = stairways[0].position + Vector3(-.54,.006,-.25)
		layers[0].add_child(mitten)
	if act >= 5:
		var radio := preload("res://scripts/traps/rc_station.gd").new()
		radio.car.house = self
		radio.position = Vector3(-2.82,0.,9.64)
		radio.rotation.y = PI*.5
		layers[0].add_child(radio)
	for s in plan.shortcuts:
		if s.act <= act:
			var p := Vector3(s.xz[0],0,s.xz[1])
			var layer: Node3D = layers[int(rooms[s.via].floor)]
			var link := LINK.new()
			link.position = p
			link.chute = true
			link.destination = p + Vector3.BACK
			link.title = tr("HOUSE_CHUTE")
			link.interact_radius = 1.36
			layer.add_child(link)
			HOME_ART.spawn(layer,"Conducto",p)
			link.lid = HOME_ART.spawn(layer,"TapaConducto",p+Vector3(0,.384,-.334))
			_label(layer,p+Vector3.UP*.62,link.title,true)
	_build_grids()


func _exit_tree() -> void:
	details.disconnect_power()


func _group(parent: Node, id: String, at: Vector3) -> Node3D:
	var group := Node3D.new()
	group.name = id
	group.position = at
	parent.add_child(group)
	return group


func _box(root: Node3D, at: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	return art._add_box(root,"Detail",size,at,art._make_prop_mat(Color(color)))


func _solid(root: Node3D, at: Vector3, size: Vector3, floor_piece := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	root.add_child(body)
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	if not floor_piece:
		# Las entradas laterales giran un cuarto de vuelta con su marco.
		var bounds := body.global_transform * AABB(-size*.5,size)
		solids.append(Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z))
	return body


func _label(root: Node3D, at: Vector3, caption: String, fixed := false) -> void:
	var sign := Label3D.new()
	sign.position = at
	sign.text = caption
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 34
	sign.pixel_size = 0.006
	sign.modulate = Color("#ffdc94")
	sign.outline_size = 9
	sign.no_depth_test = true
	sign.visible = fixed
	root.add_child(sign)
	_labels.append(sign)
	if fixed:
		_fixed_labels.append(sign)
	var extent := ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,sign.font_size)
	_label_sizes.append((extent + Vector2.ONE * (2 * sign.outline_size)) * sign.pixel_size)


func _process(delta: float) -> void:
	details.animate(delta)
	if _labels.is_empty():
		return
	if GameState.phase != GameState.PHASE_PREP:
		if not _last_layout.is_empty():
			_last_layout.clear()
			for sign in _labels:
				sign.visible = sign in _fixed_labels
		return
	_layout_labels()


func _layout_labels() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var other: Camera3D = _rig._other_camera if _rig and _rig._split else null
	var screen := get_viewport().get_visible_rect().size
	var coop := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	var note := Rect2()
	if _hud and _hud._note.visible:
		note = _hud._note.get_global_rect()
	var expanded: bool = _hud and _hud._map_open
	var layout := [cam.global_transform,cam.size,other.global_transform if other else null,screen,coop,note,expanded]
	if layout == _last_layout:
		return
	_last_layout = layout
	# La cámara principal proyecta las etiquetas de P1 en la mitad izquierda.
	var pane := Rect2(Vector2.ZERO,Vector2(screen.x*.5 if other else screen.x,screen.y))
	var right := Rect2(Vector2(pane.size.x,0),pane.size)
	var blocked: Array[Rect2] = [Rect2(0,0,screen.x,86 if coop else 145),
		Rect2(0,screen.y-(112 if coop else 145),screen.x,145),note]
	if coop:
		blocked.append(Rect2(0,86,178,144))
		if other:
			blocked.append(Rect2(screen.x-178,86,178,144))
	else:
		blocked.append(Rect2(0,0,272,232))
		blocked.append(Rect2(screen.x-178,140,178,288))
		blocked.append(Rect2(screen.x-220,screen.y-202,220,202))
	# Los objetos y accesos tienen prioridad sobre el nombre de la habitación.
	# Ambos visores comparten el mundo: evitar recortes en cualquiera de ellos.
	for i in range(_labels.size()-1,-1,-1):
		var sign := _labels[i]
		var extent := _label_sizes[i] * (screen.y / cam.size)
		var a := Rect2(cam.unproject_position(sign.global_position)-extent*.5,extent)
		var b := Rect2()
		if other:
			b = Rect2(right.position+other.unproject_position(sign.global_position)-extent*.5,extent)
		sign.visible = not expanded and _fits_label(a,pane,blocked) and (not other or _fits_label(b,right,blocked))
		if sign.visible:
			if pane.intersects(a):
				blocked.append(a)
			if other and right.intersects(b):
				blocked.append(b)


func _fits_label(bounds: Rect2, pane: Rect2, blocked: Array[Rect2]) -> bool:
	if not pane.intersects(bounds):
		return true
	if not pane.grow(-8).encloses(bounds):
		return false
	for rect in blocked:
		if bounds.intersects(rect):
			return false
	return true


func _floor_strip(room: Node3D, mat: Material, x: float, z: float, w: float, d: float) -> void:
	var strip := _box(room,Vector3(x+w*.5,-.1,z+d*.5),Vector3(w,.2,d),"#af8265")
	strip.material_override = mat


func _room(r: Dictionary, layer: Node3D) -> void:
	var w := float(r.width)
	var d := float(r.depth)
	var room := _group(layer,r.id,Vector3(r.x,0,r.z))
	var center := Vector3(w/2,0,d/2)
	var floor_size := Vector3(w,0.2,d)
	_solid(room,center-Vector3.UP*0.1,floor_size,true)
	var finish := ShaderMaterial.new()
	finish.shader = TURF if r.id == "patio" else WOOD
	if r.id == "patio":
		finish.set_shader_parameter("garden",true)
		finish.set_shader_parameter("color_a",Color("#60874e"))
		finish.set_shader_parameter("color_b",Color("#466d42"))
	elif r.id in ["garage","taller","deposito","lateral"]:
		finish.shader = TILE
		finish.set_shader_parameter("stone",true)
		finish.set_shader_parameter("size",1.22)
		finish.set_shader_parameter("terrace",r.id=="lateral")
		finish.set_shader_parameter("garage",r.id=="garage")
		finish.set_shader_parameter("ceramic",Color("#9d9892" if r.id != "lateral" else "#bc9979"))
		finish.set_shader_parameter("accent",Color("#505568"))
	elif r.id in ["cocina","lavadero","aseo","baño"]:
		finish.shader = TILE
		finish.set_shader_parameter("kitchen",r.id=="cocina")
		finish.set_shader_parameter("ceramic",Color("#efdcb5" if r.id == "cocina" else "#bedbdc"))
		finish.set_shader_parameter("accent",Color("#bb6543" if r.id == "cocina" else "#428185"))
	elif r.floor == 0:
		finish = art._make_wood_floor_mat()
	elif r.floor == 1:
		finish.set_shader_parameter("parquet",r.id in ["estudio","padres","gemelos"])
		finish.set_shader_parameter("color_a",Color("#b77e53" if r.id=="gemelos" else "#946143"))
		finish.set_shader_parameter("color_b",Color("#905c38" if r.id=="gemelos" else "#67412e"))
	elif r.floor == 2:
		finish.set_shader_parameter("color_a",Color("#965c40"))
		finish.set_shader_parameter("color_b",Color("#654538"))
		finish.set_shader_parameter("plank_width",.35)
	if finish.shader == TILE:
		finish.set_shader_parameter("laundry",r.id=="lavadero")
		finish.set_shader_parameter("workshop",r.id in ["taller","deposito"])
	# La colisión sigue continua bajo el bloqueo de la escalera. El entablado
	# visible deja libre la caja en las dos plantas que miran hacia abajo.
	if r.floor > 0 and r.id in ["pa","aa"]:
		var x: float = float(plan.stairsXZ[0])-r.x
		var z: float = float(plan.stairsXZ[1])-r.z
		_floor_strip(room,finish,0,0,w,z)
		_floor_strip(room,finish,0,z,x-.8,1.84)
		_floor_strip(room,finish,x+.8,z,w-x-.8,1.84)
		_floor_strip(room,finish,0,z+1.84,w,d-z-1.84)
	else:
		_floor_strip(room,finish,0,0,w,d)
	if r.id not in ["pa","ss","aa","hall","aseo","baño"]:
		_label(room,center + Vector3.UP * 0.16, r.name)
	for i in 2:
		_outline(r,true,r.x+i*w,r.z,d,i==0)
		_outline(r,false,r.z+i*d,r.x,w,i==0)
	_furnish(room,r.id,w,d)
	details.dress(room,r.id,w,d)
	if r.id == "garage":
		room.add_child(preload("res://scripts/world/workshop_manual.gd").new())
	if r.id in ["cocina","garage"]:
		var kitchen: bool = r.id == "cocina"
		var high := preload("res://scripts/world/team_lift.gd").new()
		var fixture: Node3D = room.get_node("Alacena" if kitchen else "BancoTrabajo")
		high.position = fixture.position + Vector3(.48 if kitchen else .22,0,.37 if kitchen else .42)
		high.clock = kitchen
		room.add_child(high)
	if _id_in_supplies(r.id):
		var supply := Vector3(w-1.05,0,.82)
		if r.id == "altillo": supply = Vector3(2.97,0,.79)
		if r.id == "cocina": supply = room.get_node("Alacena").position + Vector3.BACK*.37
		_supply(room,supply,r.id)


func _id_in_supplies(id: String) -> bool:
	return id in ["cocina","lavadero","garage","lateral","patio","pasillo","baño","deposito","taller","baules","altillo","padres","gemelos","estudio"]


func _supply(root: Node3D, at: Vector3, id: String) -> void:
	var stock := {"cocina":"alarma","lavadero":"detergente","garage":"harina","lateral":"bolitas","patio":"bloques","pasillo":"bloques","baño":"detergente","deposito":"red","taller":"alarma","baules":"red"}
	var furniture := {"baño":"Lavamanos","garage":"CarroTaller","taller":"CarroTaller","lavadero":"Cajonera","pasillo":"ConsolaPasillo","gemelos":"MesaLuz","padres":"MesaLuz","estudio":"MesaLuz"}
	var cabinet: Node3D
	if furniture.has(id):
		cabinet = root.get_node(furniture[id])
		at = cabinet.position
	var reward: String = stock.get(id,InteractiveContainer.BATTERY)
	var batteries := reward == InteractiveContainer.BATTERY
	var holder := _group(root,"Supplies",at)
	var station := InteractiveContainer.new()
	if id == "cocina":
		station.lid = HOME_ART.spawn(holder,"Corrediza",Vector3(-.232,.544,0))
		station.slider = HOME_ART.spawn(holder,"Corrediza",Vector3(.232,.544,0))
		station.slider.rotation.z = PI
	elif not cabinet:
		HOME_ART.spawn(holder,"CestoJardin" if id in ["patio","lateral"] else "Provisiones")
		var lids := {"deposito":"TapaRopas","patio":"TapaJardin","lateral":"TapaJardin","baules":"TapaViaje","altillo":"TapaViaje"}
		station.lid = HOME_ART.spawn(holder,lids.get(id,"TapaCaja"),Vector3(0,.47,-.265))
	var stash := HOME_ART.spawn(holder,"PilasRepuesto" if batteries else "Repuestos",Vector3(0,.415,0))
	stash.scale = Vector3.ONE*.41
	stash.visible = false
	var icon := MeshInstance3D.new()
	icon.name = "Glint"
	var quad := QuadMesh.new()
	quad.size = Vector2(.39,.39)
	icon.mesh = quad
	icon.position.y = .792
	var glint := ShaderMaterial.new()
	glint.shader = preload("res://shaders/pickup_glint.gdshader")
	glint.set_shader_parameter("tint",Color("#86ecca"))
	icon.material_override = glint
	icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(icon)
	station.stash = stash
	station.reward_trap_id = reward
	station.reward_amount = 20 if batteries else (2 if reward == "bolitas" else 1)
	station.prompt_key = "HOUSE_REFILL"
	station.onom_key = "ONOM_BATTERY_REFILL" if batteries else ConfigLoader.get_trap_config(reward).display_name_key
	station.glow_mesh_path = "../Glint"
	station.interact_radius = 1.24
	holder.add_child(station)
	if cabinet:
		station.bind_drawer(cabinet,stash)


# Compartir los tramos de medianera. Abrir únicamente las puertas de las áreas habilitadas.
func _outline(room: Dictionary, vertical: bool, line: float, start: float, length: float, facing: bool) -> void:
	var key := Vector3i(int(room.floor), int(vertical), int(line))
	if not outlines.has(key):
		outlines[key] = {}
	for i in range(int(start*10),int((start+length)*10)):
		# En una medianera se ve el acabado del ambiente orientado a cámara.
		if facing or not outlines[key].has(i):
			outlines[key][i] = room.id


func _gap(r: Dictionary, pt: Dictionary, width: float) -> void:
	var vertical: bool = pt.x == r.x or pt.x == r.x + r.width
	var key := Vector3i(int(r.floor),int(vertical),int(pt.x if vertical else pt.z))
	if not outlines.has(key):
		return
	var c := float(pt.z if vertical else pt.x)
	for i in range(roundi((c-width/2)*10),roundi((c+width/2)*10)):
		outlines[key].erase(i)


func _walls() -> void:
	for key: Vector3i in outlines:
		var units: Array = outlines[key].keys()
		units.sort()
		var i := 0
		while i < units.size():
			var start := int(units[i])
			i += 1
			while i < units.size() and units[i] == units[i-1]+1:
				i += 1
			var stop := int(units[i-1])+1
			var length := (stop-start)*0.1
			if length < 0.09:
				continue
			var mid := (start+stop)*0.05
			var v := bool(key.y)
			var at := Vector3(key.z,0,mid) if v else Vector3(mid,0,key.z)
			var span := Vector3(0.16,0,length) if v else Vector3(length,0,0.16)
			var tall := (key.z == -8 if v else key.z == -6 or (key.x in [-1,2] and key.z == 2))
			var h := 2.58 if tall else 0.53
			var layer: Node3D = layers[key.x]
			_solid(layer,at+Vector3.UP*1.35,span+Vector3.UP*2.7)
			# Sólo el revestimiento cambia al pasar de cuarto. Se mantienen
			# una colisión y una moldura continuas hasta la próxima puerta.
			var along := Vector3.BACK if v else Vector3.RIGHT
			var first := start
			while first < stop:
				var id: String = outlines[key][first]
				var end := first+1
				while end < stop and outlines[key][end]==id:
					end += 1
				var center := at+along*((first+end)*.05-mid)+Vector3.UP*h*.5
				var size := span+along*((end-first)*.1-length)+Vector3.UP*h
				art._add_box(layer,"Pared_"+id,size,center,details.wall(key.x,id))
				first = end
			if tall:
				_box(layer,at+Vector3.UP*.92,span+Vector3(.055,.068,.055),"#96643c")
			_box(layer,at+Vector3.UP*(h-.061),span+Vector3(.034,.057,.034),"#b47a4d")
			_box(layer,at+Vector3.UP*h,span+Vector3(.06,.077,.06),"#71493a")
			_box(layer,at+Vector3.UP*.09,span+Vector3(.032,.18,.032),"#764634")


func _entry(r: Dictionary, e: Dictionary, i: int) -> void:
	var normal := Vector3.FORWARD
	if e.x == r.x:
		normal = Vector3.LEFT
	elif e.x == r.x + r.width:
		normal = Vector3.RIGHT
	elif e.z == r.z+r.depth:
		normal = Vector3.BACK
	var root := _group(layers[int(r.floor)],"Entrance_"+str(i),Vector3(e.x,0,e.z))
	root.rotation.y = atan2(-normal.x,-normal.z)
	var door := i in [2,4,5,6,8]
	var entry := InteractiveEntry.new()
	entry.entry_id = "access_" + str(i)
	entry.is_door = door
	entry.outside_offset = normal * 1.1
	entry.inside_offset = -normal * 1.12
	entry.interact_radius = 1.65
	var body := _solid(root,Vector3(0,1.2,0),Vector3(1.6,2.4,.13),true)
	body.name = "Frame"
	entry.collision_shape_path = "../Frame/Collision"
	# Un umbral de paso animado mantiene al jugador dentro del mapa aunque la hoja esté abierta.
	# El camino a pie entre la cocina y el patio pasa por la puerta interior.
	# El umbral de la ventana permanece sólido también cuando se abre.
	_solid(root,Vector3(0,.55,-.12),Vector3(1.61,1.1,.14))
	_solid(root,Vector3(0,-.12,-1.65),Vector3(2.25,.2,3.45),true)
	_box(root,Vector3(0,-.12,-1.65),Vector3(2.25,.19,3.45),"#656976")
	for side in [-1,1]:
		_box(root,Vector3(side*.82,1.08,0),Vector3(.112,2.16,.23),"#603e31")
	HOME_ART.spawn(root,"MarcoPuerta" if door else "MarcoVentana")
	if door:
		var leaf := _box(root,Vector3(0,1.05,0),Vector3(1.56,2.1,.12),"#885037")
		leaf.name = "Leaf"
		HOME_ART.spawn(leaf,"Puerta").scale = Vector3(1.19,.927,1.)
		entry.door_leaf_path = "../Leaf"
		var brace := HOME_ART.spawn(root,"Silla",Vector3(0,.48,.42))
		brace.rotation.x = -.19
		brace.name = "Brace"
		entry.barricade_visual_path = "../Brace"
	else:
		_box(root,Vector3(0,.4,0),Vector3(1.64,.8,.21),"#936757")
		for side in [-1,1]:
			var pane := _box(root,Vector3(side*.39,1.45,0),Vector3(.78,1.25,.08),"#496888")
			pane.name = "First" if side == -1 else "Second"
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			HOME_ART.spawn(pane,"Ventana")
		details.window_light(root)
		entry.glass_mesh_path = "../First"
		entry.glass_right_path = "../Second"
	_label(root,Vector3(0,3.23 if i == 2 else 2.32,0),e.name)
	root.add_child(entry)
	gateways[i] = entry
	if e.room in ["lateral","lavadero"]:
		var yard := preload("res://scripts/world/service_yard.gd").new()
		yard.gallery = e.room == "lateral"
		entry.add_child(yard)
	if i == 2:
		entry.add_child(preload("res://scripts/traps/water_bucket.gd").new())
	elif e.room == "lateral":
		var hose := preload("res://scripts/traps/soap_hose.gd").new()
		entry.add_child(hose)
		for post in [hose.nozzle,hose.tap]:
			_solid(hose,post.position+Vector3.UP*.4,Vector3(.28,.8,.28))


func _connect_floors(origin: int, target: int) -> void:
	var layer: Node3D = layers[origin]
	var base := Vector3(plan.stairsXZ[0],0,plan.stairsXZ[1])
	if not stairways.has(origin):
		var stair := LINK.new()
		stair.name = "Descanso"
		stair.position = base + Vector3.FORWARD*.39
		stair.interact_radius = 1.32
		layer.add_child(stair)
		stairways[origin] = stair
		var flight := HOME_ART.spawn(layer,"EscaleraBajada" if origin>0 else "Escalera",base)
		if origin > 0:
			flight.rotation.y = PI
			flight.set_instance_shader_parameter("stairwell",true)
			flight.position += Vector3(0,-LINK.RISE*8.,LINK.RUN*7.)
			HOME_ART.spawn(layer,"BarandaHueco",base)
		_solid(layer,base+Vector3(0,.64,.94),Vector3(1.47,1.28,1.75))
		details._lamp(layer,base+Vector3(-.87,2.34,.35),true,"LuzTaller" if origin==-1 else "Colgante")
	var exit := base + Vector3(STRIDE*target,0,-.94)
	stairways[origin].connect_floor(origin,target,exit)


func _loot(r: Dictionary, index: int) -> void:
	var coords: Array = plan.targets[index]
	var item := _group(layers[int(r.floor)],"Loot_"+str(index),Vector3(coords[0],0,coords[1]))
	var model := HOME_ART.spawn(item,GameState.LOOT_MODELS[index])
	if index in [1,3,6,10]:
		var support := HOME_ART.spawn(item.get_parent(),"Banquito",item.position)
		support.rotation.y = .31
		model.position.y = .565
	model.rotation.y = -.18 if index == 5 else .31
	if index == 8:
		model.position.y = .234
		model.scale = Vector3.ONE*1.3
	_label(item,Vector3.UP*(1.26 if index in [1,3,6,10] else .95),tr(GameState.loot_key(index)))
	items[index] = item

func _furnish(root: Node3D, id: String, w: float, d: float) -> void:
	match id:
		"cocina","lavadero","estudio","taller":
			if id == "cocina":
				details._rug(root,Vector3(3.36,0,3.65),Vector2(2.18,1.65),"#ba704e","#8d4738")
				var island := Vector3(w-1.18,0,d/2+.76)
				_solid(root,island+Vector3.UP*.48,Vector3(1.38,.96,1.6))
				var stove := HOME_ART.spawn(root,"Cocina",island)
				stove.rotation.y = PI
				HOME_ART.spawn(stove,"Pava",Vector3(-.319,1.068,-.373))
				var sink := island - Vector3.BACK*1.675
				HOME_ART.spawn(root,"Bacha",sink)
				_solid(root,sink+Vector3.UP*.48,Vector3(1.01,.96,1.58))
			var count := 3 if id in ["lavadero","cocina"] else 4
			var x := w-0.72
			if id == "taller": x = 1.18
			if id == "cocina": x = 1.52
			_solid(root,Vector3(x,.45,d-2.42),Vector3(.86,.9,count*.84))
			for i in count:
				var p := Vector3(x,0,d-2.42+(i-(count-1)*.5)*.84)
				if id == "cocina":
					if i == 1:
						HOME_ART.spawn(root,"Mesada",p)
					continue
				if id == "lavadero" and i == 1:
					var washer := HOME_ART.spawn(root,"Lavarropas",p)
					washer.rotation.y = -PI*.5
					details.drum = HOME_ART.spawn(washer,"Tambor",Vector3(0,.419,.553))
					HOME_ART.spawn(root,"RopaLimpia",p+Vector3.UP*.934)
					continue
				HOME_ART.spawn(root,"Cajonera",p)
				if i == 1:
					HOME_ART.spawn(root,"Portatil" if id=="estudio" else "Herramientas",p+Vector3.UP*.992).rotation.y = -PI*.5
				elif i==0 and id=="lavadero":
					HOME_ART.spawn(root,"Palangana",p+Vector3.UP*.993).rotation.y = -PI*.5
				elif i == 0:
					HOME_ART.spawn(root,"Merienda",p+Vector3.UP*.992).scale = Vector3.ONE*.68
				elif i==2 and id=="lavadero":
					HOME_ART.spawn(root,"Repuestos",p+Vector3.UP*.998).rotation.y = 1.56
			if id == "cocina":
				HOME_ART.spawn(root,"Heladera",Vector3(1.4,0,1))
				_solid(root,Vector3(1.4,1,1),Vector3(1,2,1.16))
		"padres","gemelos":
			for x: float in ([1.48,w-1.48] if id=="gemelos" else [2.5]):
				var width := 1.48 if id=="gemelos" else 2.85
				_solid(root,Vector3(x,.3,2.2),Vector3(width,.6,3.45))
				var bed := "CamaDoble" if id == "padres" else ("CamaMaximo" if x < 3. else "CamaConstantino")
				HOME_ART.spawn(root,bed,Vector3(x,0,2.2))
		"baño","aseo":
			HOME_ART.spawn(root,"Tina",Vector3(.72,0,d/2)).scale.z = 2.16
			var center := Vector3(.72,0,d/2)
			HOME_ART.spawn(root,"Griferia",center)
			HOME_ART.spawn(root,"Espuma",center)
			var bath := _group(root,"Patito",center)
			bath.rotation.y = PI*.5
			var duck := HOME_ART.spawn(bath,"Pato")
			details.ducks.append(duck)
			details.wind_up(bath,"Pato",Vector3.ZERO,duck)
			_solid(root,Vector3(.72,.34,d/2),Vector3(1.05,.68,2.28))
			HOME_ART.spawn(root,"Lavamanos",Vector3(w-1,0,.65))
			HOME_ART.spawn(root,"Espejo",Vector3(w-1,0,.65))
			_solid(root,Vector3(w-1,.45,.65),Vector3(.86,.9,.68))
		"garage":
			_team_chest(root,Vector3(5.45,0,4.95))
			# Mantener libre la columna x=8,5 para que el compañero pueda
			# rodear el auto sin buscar una celda del otro lado del muro.
			var car := _group(root,"Familiar",Vector3(2.08,0,3.8))
			_solid(car,Vector3(0,.58,0),Vector3(2.15,1.16,4.5))
			preload("res://scripts/world/neighborhood_car.gd").park(car,Vector3.ZERO,0.,false,Color("#b8793d"))
		"patio","lateral":
			for i in int(w/1.65):
				var p := Vector3(.8+i*1.65,0,d-.59)
				if id == "lateral":
					# Frente al portón queda libre el espacio de los tachos.
					if i in [1,2]:
						continue
					p = Vector3(w-.75,0,1.93 if i==0 else 8.27+(i-3)*1.1)
				HOME_ART.spawn(root,"Jardinera",p).rotation.y = PI*.5 if id == "lateral" else .04*sin(i)
		"deposito","altillo","baules":
			for i in 3:
				var p := Vector3(.86+i*.9,0,d-1.4)
				if i==1:
					_team_chest(root,p)
					continue
				HOME_ART.spawn(root,"Valija" if i == 2 else "Baul",p).rotation.y = .085*sin(i*2.7)
				_solid(root,p+Vector3.UP*.4,Vector3(.85,.8,1))


func _team_chest(root: Node3D, p: Vector3) -> void:
	var body := _solid(root,p+Vector3.UP*.425,Vector3(.8,.85,.91))
	HOME_ART.spawn(body,"Baul",Vector3.DOWN*.425)
	var item := preload("res://scripts/world/team_chest.gd").new()
	item.slot = solids.size()-1
	item.house = self
	item.position.y = -.425
	body.add_child(item)


func move_obstacle(slot: int, pos: Vector3) -> void:
	var old := solids[slot]
	solids[slot] = Rect2(Vector2(pos.x,pos.z)-old.size*.5,old.size)
	var region := old.merge(solids[slot]).grow(.4)
	var f := floor_number(pos)
	var grid: AStarGrid2D = grids[f]
	# Sólo vuelven a evaluarse las celdas del trayecto del baúl.
	for x in range(floori((region.position.x-f*STRIDE)*2),ceili((region.end.x-f*STRIDE)*2)+1):
		for z in range(floori(region.position.y*2),ceili(region.end.y*2)+1):
			if not grid.is_in_bounds(x,z):
				continue
			var p := Vector2(f*STRIDE+x*.5,z*.5)
			var blocked := room_at(Vector3(p.x,0,p.y)).is_empty()
			for rect in solids:
				if rect.grow(.39).has_point(p):
					blocked = true
					break
			grid.set_point_solid(Vector2i(x,z),blocked)


func capture_origin(anchor: Vector3, twin: BaseCharacter) -> Vector3:
	# Reservar sitio para la silla y el cuerpo sin perder el lado de cada gemelo.
	var seat := twin.seat_position(anchor)
	var room := room_at(anchor)
	for dz: float in [0.,-.5,.5,-1.,1.,-1.5,1.5,-2.,2.]:
		var at := seat+Vector3.BACK*dz
		if room_at(at)!=room:
			continue
		var free := true
		for solid in solids:
			if solid.grow(.41).has_point(Vector2(at.x,at.z)):
				free = false
				break
		if free:
			return anchor+Vector3.BACK*dz
	return anchor


func floor_number(p: Vector3) -> int:
	return roundi(p.x / STRIDE)


func room_at(p: Vector3) -> Dictionary:
	var f := floor_number(p)
	for r in rooms.values():
		if r.floor == f and Rect2(r.x,r.z,r.width,r.depth).has_point(Vector2(p.x-f*STRIDE,p.z)):
			return r
	return {}


func _build_grids() -> void:
	for body in art.get_node("Furniture").get_children():
		var shape := body.get_node_or_null("Collision") as CollisionShape3D
		if shape and shape.shape is BoxShape3D and not shape.disabled:
			var p := shape.global_position
			var size: Vector3 = shape.shape.size
			solids.append(Rect2(p.x-size.x/2,p.z-size.z/2,size.x,size.z))
		elif shape and shape.shape is CylinderShape3D and not shape.disabled:
			var p := shape.global_position
			var radius: float = shape.shape.radius
			solids.append(Rect2(p.x-radius,p.z-radius,2.*radius,2.*radius))
	for divider in ["DividerNorth","DividerSouthCutaway"]:
		var body: Node3D = art.get_node("Structure/"+divider)
		solids.append(Rect2(.84,body.position.z-1.56,.32,3.12))
	for f: int in layers:
		var grid := AStarGrid2D.new()
		var bounds := Rect2()
		for room in rooms.values():
			if room.floor == f:
				var box := Rect2(room.x,room.z,room.width,room.depth)
				bounds = box if not bounds.has_area() else bounds.merge(box)
		grid.region = Rect2i(Vector2i(bounds.position*2),Vector2i(bounds.size*2)+Vector2i.ONE)
		grid.cell_size = Vector2(.5,.5)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		for x in range(grid.region.position.x,grid.region.end.x):
			for z in range(grid.region.position.y,grid.region.end.y):
				var p := Vector2(f*STRIDE+x*.5,z*.5)
				var blocked := room_at(Vector3(p.x,0,p.y)).is_empty()
				if not blocked:
					for rect in solids:
						if rect.grow(.39).has_point(p):
							blocked = true
							break
				if blocked:
					grid.set_point_solid(Vector2i(x,z))
		grids[f] = grid


func _nearest(grid: AStarGrid2D, p: Vector3) -> Vector2i:
	var raw := Vector2((p.x-floor_number(p)*STRIDE)*2,p.z*2)
	var cell := Vector2i(raw.round())
	var best := cell
	var score := INF
	for dx in range(-3,4):
		for dz in range(-3,4):
			var v := cell+Vector2i(dx,dz)
			if grid.is_in_boundsv(v) and not grid.is_point_solid(v):
				var error := raw.distance_squared_to(Vector2(v))
				if error < score:
					score = error
					best = v
	return best


func path(from: Vector3, goal: Vector3, avoid_twins := false) -> PackedVector3Array:
	var f := floor_number(from)
	var points := PackedVector3Array()
	if not grids.has(f) or f != floor_number(goal):
		return points
	var grid: AStarGrid2D = grids[f]
	var occupied: Array[Vector2i] = []
	if avoid_twins:
		# Al escapar sin botín, rodear a los chicos con el mismo margen
		# que un mueble. Las reservas sólo duran esta consulta síncrona.
		for twin: BaseCharacter in get_tree().get_nodes_in_group("twins"):
			var at := twin.global_position
			if floor_number(at) != f or twin.is_hidden or twin.is_being_carried:
				continue
			var center := Vector2(at.x-STRIDE*f,at.z)
			var cell := Vector2i((center*2.).round())
			for dx in range(-2,3):
				for dz in range(-2,3):
					var p := cell+Vector2i(dx,dz)
					if grid.is_in_boundsv(p) and not grid.is_point_solid(p) and center.distance_squared_to(Vector2(p)*.5)<.95*.95:
						occupied.append(p)
						grid.set_point_solid(p)
	var a := _nearest(grid,from)
	var b := _nearest(grid,goal)
	if grid.is_in_boundsv(a) and grid.is_in_boundsv(b):
		for p in grid.get_point_path(a,b):
			points.append(Vector3(p.x + STRIDE*f,0,p.y))
	for cell in occupied:
		grid.set_point_solid(cell,false)
	if points.is_empty() and not occupied.is_empty():
		return path(from,goal)
	return points
