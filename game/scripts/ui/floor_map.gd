extends Control
## Plano isométrico en el sentido de la cámara. Sin radar de ladrones.
const COLORS := [Color("#74d5ff"), Color("#ff9883")]
const GOLD := Color("#ffd274")
const INK := Color("#081a2b")
const SMALL := Vector2(161, 139)
const LARGE := Vector2(440, 369)
const FLOORS := ["FLOOR_BASEMENT","FLOOR_GROUND","FLOOR_UPPER","FLOOR_ATTIC"]
var expanded := 0:
	set(value):
		if expanded != value:
			expanded = value
			if not expanded:
				_clear_route()
			_cooldown = 0.
var _cooldown := 0.0
var _projection := Transform2D.IDENTITY
var _unit := 1.
var _font: Font
var warning_index := -1
var warning_left := 0.
var warning_incoming := false
var _warning_floor := 0
var cover_player := ""
var _warning_total := 0.
const ALERT := Color("#ff916d")
var _route := PackedVector3Array()
var _from := Vector3.INF
var _goal := Vector3.INF
var _cells := {}
var _rustles := {}
const LOOT_COLOR := Color("#ffb196")
const Request := preload("res://scripts/core/twin_request.gd")
var _order: Request


func _ready() -> void:
	name = "FloorMap"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_font = get_parent()._font
	EventBus.entry_warning.connect(_warn)
	EventBus.loot_rustle.connect(_rustle)
	EventBus.phase_changed.connect(func(_phase: String): _rustles.clear())
	EventBus.phase_changed.connect(_forget_warning)
	EventBus.phase_changed.connect(_clear_route.unbind(1))
	EventBus.twin_captured.connect(_clear_route.unbind(2))
	EventBus.twin_rescued.connect(_clear_route.unbind(2))
	InputRouter.tiimo_control_changed.connect(_clear_cells.unbind(1))
	EventBus.active_character_changed.connect(_clear_cells.unbind(1))
	EventBus.coop_mode_changed.connect(_clear_cells.unbind(1))


func _clear_route() -> void:
	_route.clear()
	_from = Vector3.INF
	_goal = Vector3.INF
	_clear_cells()


func _clear_cells() -> void:
	_cells.clear()
	_cooldown = 0.


# El HUD y el plano usan la misma recomendación. No buscar muebles ni calcular
# caminos desde la actualización de los textos.
func battery_room(character_id: String) -> String:
	var who := InputRouter.tiimo_owner if character_id=="tiimo" else character_id
	return _cells.get(who,{}).get("room","")


func remote_available(character_id: String) -> bool:
	var who := InputRouter.tiimo_owner if character_id=="tiimo" else character_id
	for source in _cells.get(who,{}).get("stock",[]):
		if is_instance_valid(source) and source is InteractiveBattery and not source.is_queued_for_deletion():
			return source.has_charge()
	return false


func _stock() -> Array:
	var sources := []
	for item in get_tree().get_nodes_in_group("interactables"):
		if item.is_queued_for_deletion():
			continue
		if item is InteractiveBattery and item.has_charge():
			sources.append(item)
		elif item is InteractiveContainer and item.reward_trap_id==InteractiveContainer.BATTERY:
			if not item.is_searched and item.reward_amount>0 and not is_instance_valid(item._searcher):
				sources.append(item)
	return sources


func _update_cells() -> void:
	if GameState.phase!=GameState.PHASE_SIEGE or GameState.act<=1 or GameState.is_notebook_open:
		_cells.clear()
		return
	var director = get_tree().get_first_node_in_group("wave_director")
	if not director or not is_instance_valid(director.house):
		_cells.clear()
		return
	var twins := [get_parent()._find_twin("maximo"),get_parent()._find_twin("constantino")]
	if not twins[0] or not twins[1] or twins[0].is_captured or twins[1].is_captured:
		_cells.clear()
		return
	var stock: Array
	for twin: BaseCharacter in twins:
		var id := twin.character_id
		var sources := []
		if id==InputRouter.tiimo_owner:
			var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
			if dog and dog.play.courier.carrying():
				_cells[id] = _delivery(director.house, twins, dog)
				continue
			var remote: InteractiveBattery = dog.play.cell_source() if dog else null
			if remote:
				sources.append(remote)
		elif twin.is_controlled and not twin.is_being_carried and twin.battery_level<=twin._battery_low_threshold:
			if stock.is_empty():
				stock = _stock()
			sources = stock
		if sources.is_empty():
			_cells.erase(id)
			continue
		# Una reserva, cambio de piso o desplazamiento real invalida la elección.
		var start := _focus(twin)
		var old: Dictionary = _cells.get(id,{})
		if old.has("stock") and old.stock==sources and start.distance_squared_to(old.start)<1.:
			continue
		_cells[id] = _choose_cells(director.house,start,sources)


# En el viaje de vuelta el destino es móvil. Sólo marcar el descanso de
# esta planta y, al llegar, el hermano al que se puede entregar el estuche.
func _delivery(house, twins: Array, dog: TiimoDog) -> Dictionary:
	var f: int = house.floor_number(dog.global_position)
	var best := INF
	var hint := {}
	for twin: BaseCharacter in twins:
		var goal := twin.global_position
		if twin.battery_level > twin._battery_low_threshold or not dog.may_enter(goal):
			continue
		if twin.is_hidden or twin.is_being_carried or twin.is_captured:
			continue
		var floors: int = house.floor_number(goal) - f
		var pin := goal
		if floors:
			var link = house.stairways.get(f)
			if not link or not link.exits.has(f+signi(floors)):
				continue
			pin = link.global_position
		var distance := dog.global_position.distance_to(goal)
		if distance <= 1.55 and twin.can_receive_cell(dog,dog.play.courier.pouch):
			distance -= 2.
		if distance >= best:
			continue
		best = distance
		hint = {"recipient": twin.character_id, "pin": pin, "direction": signi(floors),
			"destination": house.room_at(goal).get("id","")}
	return hint


func delivery_caption() -> String:
	var hint: Dictionary = _cells.get(InputRouter.tiimo_owner,{})
	if not hint.has("recipient"):
		return tr("DOG_CELL_BRING")
	var arrow := "↑" if hint.direction>0 else ("↓" if hint.direction<0 else "→")
	var room := "" if hint.destination.is_empty() else " · "+tr("ROOM_"+hint.destination.to_upper())
	return arrow+" "+tr("CHAR_"+hint.recipient.to_upper())+room


func _choose_cells(house, start: Vector3, sources: Array) -> Dictionary:
	var f: int = house.floor_number(start)
	var hint := {"start":start,"stock":sources}
	var best_floor := 99
	var best_walk := INF
	for item: InteractableBase in sources:
		var goal := item.global_position
		var floor_id: int = house.floor_number(goal)
		var levels := absi(floor_id-f)
		if levels>best_floor:
			continue
		var direction := signi(floor_id-f)
		var origin := start
		var pin := goal
		if direction:
			var link = house.stairways.get(f)
			if not link or not link.exits.has(f+direction) or not house.stairways.has(floor_id):
				continue
			pin = link.global_position
			origin = house.stairways[floor_id].global_position+Vector3.FORWARD*.55
		# Llegar al lado del tirador, no al dorso de la mesa de luz a través
		# de una pared. La distancia se usa para elegir, nunca se dibuja.
		var drawer: bool = item is InteractiveContainer and item.drawer
		var reach := item.to_global(Vector3.BACK*.75) if drawer else goal
		var path: PackedVector3Array = house.path(origin,reach)
		if path.is_empty() or path[-1].distance_to(goal)>item.interact_radius:
			continue
		if drawer and item.to_local(path[-1]).z<.08:
			continue
		var walk := origin.distance_to(path[0])
		for i in range(1,path.size()):
			walk += path[i-1].distance_to(path[i])
		if levels==best_floor and walk>=best_walk:
			continue
		var room: Dictionary = house.room_at(goal)
		if room.is_empty():
			continue
		best_floor = levels
		best_walk = walk
		hint.room = room.id
		hint.pin = pin
		hint.direction = direction
	return hint


# Sólo importa la ubicación de los gemelos. La ruta termina en el descanso
# accesible de esta planta y se vuelve a trazar al salir del otro lado.
func _rescue_hint(house, twins: Array, f: int, large: bool) -> Dictionary:
	if GameState.act<=1 or GameState.phase!=GameState.PHASE_SIEGE or twins[0].is_captured==twins[1].is_captured:
		return {}
	var index := int(twins[1].is_captured)
	var helper: BaseCharacter = twins[1-index]
	var start := helper.global_position
	if helper.is_being_carried or helper.character_id==InputRouter.tiimo_owner or house.floor_number(start)!=f:
		return {}
	var goal: Vector3 = twins[index].global_position
	var direction := signi(house.floor_number(goal)-f)
	if direction:
		var link = house.stairways.get(f)
		if not is_instance_valid(link) or not link.exits.has(f+direction):
			return {}
		goal = link.global_position + Vector3.FORWARD*.55
	# En 1P el plano siempre es chico. En 2P el camino aparece al ampliarlo.
	# Reutilizarlo al girar la cámara o moverse menos de medio metro.
	var trace := large or InputRouter.coop_mode==InputRouter.MODE_1P
	if trace and (_goal!=goal or _from.distance_squared_to(start)>=.25):
		_route = house.path(start,goal)
		_from = start
		_goal = goal
	return {"index":index,"direction":direction,"path":_route if trace else PackedVector3Array()}


func _forget_warning(_phase: String) -> void:
	cover_player = ""
	warning_index = -1
	warning_left = 0.
	warning_incoming = false
	_cooldown = 0.


func _warn(index: int, seconds: float) -> void:
	if GameState.phase!=GameState.PHASE_SIEGE or GameState.act<=1:
		return
	var director = get_tree().get_first_node_in_group("wave_director")
	if not director or not is_instance_valid(director.house):
		return
	var house = director.house
	var entry: Node3D = house.gateways.get(index)
	if not is_instance_valid(entry) or index<0 or index>=GameState.plan.entries.size():
		return
	var same := warning_index == index and warning_left>0.
	warning_index = index
	_warning_floor = house.floor_number(entry.global_position)
	if not same:
		cover_player = _choose_cover(house)
	warning_incoming = seconds>0.
	_warning_total = seconds if warning_incoming else 3.1
	warning_left = _warning_total
	_cooldown = 0.


func warning_target(house, floor_num: int) -> Node3D:
	if warning_index<0 or not is_instance_valid(house):
		return null
	var entry: Node3D = house.gateways.get(warning_index)
	if not is_instance_valid(entry):
		return null
	if floor_num==_warning_floor:
		return entry
	return house.stairways.get(floor_num)


# Una sugerencia por aviso. No lee enemigos ni modifica los controles.
# El destino es la primera escalera si el acceso queda en otra planta.
func _choose_cover(house) -> String:
	if GameState.act<4 or InputRouter.coop_mode != InputRouter.MODE_2P_LOCAL:
		return ""
	var best := INF
	var chosen := ""
	for i in 2:
		var twin: BaseCharacter = get_parent()._find_twin(InputRouter.PLAYABLE_IDS[i])
		if not twin or twin.is_being_carried or twin.is_captured or twin.is_paralyzed:
			continue
		var actor := _focus(twin)
		var floor_id: int = house.floor_number(actor)
		var target := warning_target(house,floor_id)
		if target==null:
			continue
		var cost := actor.distance_to(target.global_position) + absf(_warning_floor-floor_id)*11.
		if twin.character_id != InputRouter.tiimo_owner:
			if twin.is_busy or twin.is_carrying_chair:
				cost += 7.
			if twin.is_hidden:
				cost += 2.
		if cost<best:
			best = cost
			chosen = "P%d" % (i+1)
	return chosen


func warning_caption() -> String:
	if warning_index<0:
		return ""
	var entry := tr("ENTRY_"+str(GameState.plan.entries[warning_index].room).to_upper())
	var where := tr(FLOORS[_warning_floor+1])+"  ·  "+entry
	if not cover_player.is_empty() and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL:
		where = cover_player+"  →  "+where
	if warning_incoming:
		return where+"  ·  %d s"%maxi(1,ceili(warning_left))
	return tr("HOUSE_SOUND")%where


func _rustle(index: int, seconds: float) -> void:
	_cooldown = 0.
	if seconds <= 0.:
		_rustles.erase(index)
		return
	if GameState.phase != GameState.PHASE_SIEGE or GameState.act < 4:
		return
	var director = get_tree().get_first_node_in_group("wave_director")
	if not director or not is_instance_valid(director.house):
		return
	# El ruido queda en el mueble, nunca sigue al ladrón con la bolsa.
	var item: Node3D = director.house.items.get(index)
	if is_instance_valid(item):
		var at := item.global_position
		var room: Dictionary = director.house.room_at(at)
		_rustles[index] = {"left":seconds, "at":at, "floor":director.house.floor_number(at),
			"room":room.get("id",GameState.plan.entries[index].room)}


func loot_caption() -> String:
	if _rustles.is_empty():
		return ""
	var first: int = _rustles.keys()[0]
	for i: int in _rustles:
		if _rustles[i].left < _rustles[first].left:
			first = i
	var hint: Dictionary = _rustles[first]
	return tr("HOUSE_PACK") % [tr(FLOORS[hint.floor+1]), tr("ROOM_"+str(hint.room).to_upper()), ceili(hint.left)]


func _process(delta: float) -> void:
	if not GameState.is_notebook_open and not _rustles.is_empty():
		for i: int in _rustles.keys():
			_rustles[i].left -= delta
			if _rustles[i].left <= 0.:
				_rustles.erase(i)
	if warning_index>=0 and not GameState.is_notebook_open:
		warning_left = maxf(0.,warning_left-delta)
		if warning_left<=0.:
			_forget_warning(GameState.phase)
	_cooldown -= delta
	if _cooldown > 0:
		return
	_cooldown = 0.075
	visible = (GameState.act > 1 or expanded != 0) and GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE,GameState.PHASE_CLEANUP]
	_update_cells()
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var director = get_tree().get_first_node_in_group("wave_director")
	if not director or not is_instance_valid(director.house):
		return
	var house = director.house
	var twins := [get_parent()._find_twin("maximo"),get_parent()._find_twin("constantino")]
	if not twins[0] or not twins[1]:
		return
	var coop := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	var split: bool = get_parent().get_parent().is_split_screen()
	var different: bool = house.floor_number(_focus(twins[0])) != house.floor_number(_focus(twins[1]))
	var active := 0 if coop or InputRouter.active_character_id == "maximo" else 1
	for i in (2 if different or split else 1):
		var player := i if different or split else active
		var large := (expanded & (1 << player)) != 0 or (not split and expanded != 0)
		var frame := LARGE if large else SMALL
		var right := i == 1 or not coop
		var corner := Vector2(size.x-frame.x-12 if right else 12, 86)
		if not coop:
			corner.y = 140 + i * (frame.y+4)
		elif large:
			corner.y = (size.y-frame.y)*.5
		_floor(house,twins,player,Rect2(corner,frame),large,coop and not split and not different)


func _focus(actor: BaseCharacter) -> Vector3:
	if actor._busy_item and actor._busy_item.is_in_group("rc_station") and actor._busy_item.driving():
		return actor._busy_item.car.global_position
	if actor.character_id == InputRouter.tiimo_owner:
		var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
		if dog:
			return dog.global_position
	return actor.global_position


func _floor(house, twins: Array, player: int, frame: Rect2, large: bool, shared := false) -> void:
	var actor := _focus(twins[player])
	var f: int = house.floor_number(actor)
	var here: Dictionary = house.room_at(actor)
	# Un eje de la casa apunta a la derecha y el otro a la izquierda.
	# Respetar el giro de cámara, comprimir menos que en 3D para leer las puertas.
	var cam := get_viewport().get_camera_3d()
	var yaw := cam.global_rotation.y if cam else PI * .25
	var basis := Transform2D(Vector2(cos(yaw), .74*sin(yaw)), Vector2(-sin(yaw), .74*cos(yaw)), Vector2.ZERO)
	var bounds := Rect2()
	var rooms := []
	for r in house.rooms.values():
		if r.floor != f:
			continue
		rooms.append(r)
		var rect := basis * Rect2(r.x,r.z,r.width,r.depth)
		bounds = rect if not bounds.has_area() else bounds.merge(rect)
	if not bounds.has_area():
		return
	var pad := 20. if large else 7.
	var area := frame.grow_individual(-pad,-pad-22,-pad,-pad)
	_unit = minf(area.size.x/bounds.size.x, area.size.y/bounds.size.y)
	_projection = basis.scaled(Vector2.ONE*_unit)
	_projection.origin = area.get_center() - bounds.get_center()*_unit
	var color: Color = COLORS[player]
	if large:
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color(INK,.83)
		paper.set_corner_radius_all(14)
		paper.border_color = Color(color,.74)
		paper.set_border_width_all(2)
		draw_style_box(paper,frame)
	var title := tr(FLOORS[f+1])
	if not here.is_empty():
		title += "  ·  " + tr("ROOM_"+str(here.id).to_upper())
	_text(Vector2(frame.get_center().x,frame.position.y+(26 if large else 13)),title,20 if large else 14,color)
	for r in rooms:
		var box := Rect2(r.x,r.z,r.width,r.depth)
		var corners := PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)])
		var fill := Color("#2c7060a0") if r.id in ["patio","lateral"] else Color("#1c3b5b74")
		if r.id == here.get("id",""):
			fill = Color(color.darkened(.25),.57)
		draw_colored_polygon(_projection*corners,fill)
		for i in 4:
			_wall(corners[i],corners[(i+1)%4],r.id,house)
	var rescue := _rescue_hint(house,twins,f,large)
	if not rescue.is_empty() and not rescue.path.is_empty():
		_draw_route(rescue.path,house.STRIDE*f,COLORS[rescue.index],large)
	elif rescue.is_empty() and warning_index<0 and _rustles.is_empty() and (player==1 or shared):
		_draw_order(house,f,large)
	if large:
		for r in rooms:
			if r.id in ["hall","pa","ss","aa"]:
				continue
			var box := Rect2(r.x,r.z,r.width,r.depth)
			var room_name := tr("ROOM_"+str(r.id).to_upper())
			_text(_projection*box.get_center(),room_name,13 if room_name.length()>8 else 15,Color.WHITE)
	if large and f == 0 and rescue.is_empty() and warning_index < 0:
		_draw_workshop(twins)
	for entry in house.gateways.values():
		var p: Vector3 = entry.global_position
		if house.floor_number(p) != f:
			continue
		var pt := _projection*Vector2(p.x-house.STRIDE*f,p.z)
		var radius := 5. if large else 3.3
		draw_circle(pt,radius+1.5,INK,true,-1,true)
		if entry.is_open:
			draw_arc(pt,radius,0,TAU,16,Color("#ff937e"),2,true)
		elif entry.is_barricaded or entry.is_latched:
			draw_rect(Rect2(pt-Vector2.ONE*radius,Vector2.ONE*2*radius),Color("#70efd6"))
		else:
			draw_circle(pt,radius,GOLD,true,-1,true)
	if f==0 and GameState.act==6 and rescue.is_empty() and warning_index < 0:
		_shadow_pin(twins,large,frame)
	if GameState.act >= 4:
		var at := _projection*Vector2(GameState.plan.stairsXZ[0],GameState.plan.stairsXZ[1])
		var k := 1.5 if large else 1.
		var steps := PackedVector2Array([Vector2(-5,3),Vector2(-2,3),Vector2(-2,0),Vector2(1,0),Vector2(1,-3),Vector2(5,-3)])
		steps = Transform2D(0,Vector2(k,k),0,at)*steps
		draw_polyline(steps,INK,4,true)
		draw_polyline(steps,Color.WHITE,1.6,true)
		if GameState.act == 5 and f == 0 and GameState.phase == GameState.PHASE_PREP:
			var story := get_tree().get_first_node_in_group("basement_courage")
			if story and not story.complete:
				var paw := _projection*Vector2(story.global_position.x,story.global_position.z)
				var badge := at+Vector2(1.,1.)*(24. if large else 16.)
				draw_line(paw,badge,INK,4.,true)
				draw_line(paw,badge,GOLD,1.5,true)
				draw_circle(badge,11.,INK,true,-1,true)
				draw_circle(badge+Vector2(0,2),4.8,GOLD,true,-1,true)
				for toe in [-1,0,1]:
					draw_circle(badge+Vector2(toe*5,-5+absi(toe)*2),2.,GOLD,true,-1,true)
				if story.elapsed>0.:
					draw_arc(badge,10.,-PI*.5,TAU*story.elapsed/story.DURATION-PI*.5,32,Color.WHITE,2.,true)
		if not rescue.is_empty() and rescue.direction:
			var helper: Vector3 = twins[1-rescue.index].global_position
			var helper_at := _projection*Vector2(helper.x-house.STRIDE*f,helper.z)
			var ringing := warning_index>=0 and _warning_floor!=f
			_draw_lock(_beside_stairs(at,helper_at,large,ringing),rescue.index,rescue.direction)
	var target := warning_target(house,f)
	var focus := Vector2.INF
	if target:
		var pos := target.global_position
		focus = _projection*Vector2(pos.x-house.STRIDE*f,pos.z)
		_draw_warning(focus,_warning_floor-f,large)
	if not _cells.is_empty() and not twins[0].is_captured and not twins[1].is_captured:
		_draw_cells(_cell_pins(player,shared),twins,house.STRIDE*f,focus,large)
	if not _rustles.is_empty() and rescue.is_empty():
		_draw_rustles(house,f,actor,focus,large)
	var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
	if dog and GameState.tiimo_bond_level>=2 and house.floor_number(dog.global_position)==f:
		var pos := _projection*Vector2(dog.global_position.x-house.STRIDE*f,dog.global_position.z)
		var r := 5. if dog.play.active() else 3.
		draw_circle(pos,r+2.,INK,true,-1,true)
		draw_circle(pos,r,GOLD,true,-1,true)
		for i in [-1,0,1]:
			draw_circle(pos+Vector2(i*r,-1.35*r+absf(i)*1.4),.45*r,GOLD,true,-1,true)
	if f==0 and GameState.act>=5:
		var radio := get_tree().get_first_node_in_group("rc_station")
		if radio and radio.charge>0. and (radio.driving() or large or GameState.phase==GameState.PHASE_PREP):
			_rc_pin(radio,large,twins,focus)
	# Dibujar al jugador de esta cámara al final si comparten una puerta.
	for i in [1-player,player]:
		var twin: BaseCharacter = twins[i]
		var p := twin.global_position
		if house.floor_number(p) != f:
			continue
		var point := _projection*Vector2(p.x-house.STRIDE*f,p.z)
		if twin.is_captured:
			var other: Vector3 = twins[1-i].global_position
			var partner := _projection*Vector2(other.x-house.STRIDE*f,other.z)
			_draw_lock(_clear_position(point,partner,focus,large),i)
			continue
		var front := -twin.visual_root.global_basis.z
		var dir := _projection.basis_xform(Vector2(front.x,front.z)).normalized()
		var arrow := PackedVector2Array([point+dir.orthogonal()*5,point+dir*12,point-dir.orthogonal()*5])
		draw_colored_polygon(arrow,COLORS[i])
		draw_circle(point,6.5,INK,true,-1,true)
		draw_circle(point,5.5,COLORS[i],true,-1,true)
		draw_string(_font,point+Vector2(-6,4),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,12,11,INK)


func _draw_order(house, f: int, large: bool) -> void:
	if not is_instance_valid(_order):
		_order = get_tree().get_first_node_in_group("twin_request")
	if not _order or not _order.enabled() or not _order.tino.is_controlled or _order.maxi.is_captured or get_tree().has_group("rc_driven"):
		return
	var first := GameState.act==2 and _order.delivered==0
	if _order.step==Request.Step.SEARCH and first:
		# Todas las muestras usan la misma lupa. El dibujo sigue siendo
		# la única pista que distingue la correcta de las demás.
		for box in get_tree().get_nodes_in_group("interactables"):
			if not box is InteractiveContainer or house.floor_number(box.global_position)!=f:
				continue
			var point := _projection*Vector2(box.global_position.x-house.STRIDE*f,box.global_position.z)
			var scale_px := 1.36 if large else 1.
			draw_circle(point,7.*scale_px,INK,true,-1,true)
			var center := point-Vector2.ONE*scale_px
			draw_arc(center,3.15*scale_px,0.,TAU,16,GOLD,1.6*scale_px,true)
			draw_line(point+Vector2.ONE*scale_px,point+Vector2.ONE*4.*scale_px,GOLD,2.*scale_px,true)
	elif _order.step==Request.Step.RETURN and not _order.together and (first or large or InputRouter.coop_mode==InputRouter.MODE_1P):
		var start := _order.tino.global_position
		var goal := _order.maxi.global_position
		var direction := signi(house.floor_number(goal)-f)
		if direction:
			if not house.stairways.has(f):
				return
			goal = house.stairways[f].global_position+Vector3.FORWARD*.55
			_draw_direction(_projection*Vector2(goal.x-house.STRIDE*f,goal.z),direction,GOLD)
		if _goal.distance_squared_to(goal)>=.25 or _from.distance_squared_to(start)>=.25:
			_route = house.path(start,goal)
			_from = start
			_goal = goal
		_draw_route(_route,house.STRIDE*f,GOLD,large)


func _rc_pin(radio: Node3D, large: bool, twins: Array, alert: Vector2) -> void:
	# Al bajar el mando hay que volver a la emisora, no al auto.
	var point: Node3D = radio.car if radio.driving() else radio
	var at := _projection*Vector2(point.global_position.x,point.global_position.z)
	var nose := -point.global_basis.z if radio.driving() else Vector3.FORWARD
	var front := _projection.basis_xform(Vector2(nose.x,nose.z)).normalized()
	var right := front.orthogonal()
	var k := 1.48 if large else 1.
	var color := Color("#ff9044") if radio.armed else Color("#85dcff")
	var closest := Vector2.INF
	for twin: BaseCharacter in twins:
		var p := _projection*Vector2(twin.global_position.x,twin.global_position.z)
		if p.distance_to(at)<closest.distance_to(at):
			closest = p
	var pin := _clear_position(at,closest,alert,large)
	if pin!=at:
		draw_line(at,pin,INK,3.,true)
		draw_line(at,pin,color,1.,true)
		at = pin
	draw_circle(at,7.*k,INK,true,-1,true)
	draw_line(at-front*4.*k,at+front*3.*k,color,5.*k,true)
	for side in [-1.,1.]:
		for end in [-1.,1.]:
			draw_circle(at+(right*4.2*side+front*2.6*end)*k,1.55*k,color,true,-1,true)
	draw_line(at-front*k,at+front*k,Color.WHITE,4.*k,true)
	if radio.driving():
		draw_colored_polygon(PackedVector2Array([at+(front*6.+right*3.)*k,at+front*11.*k,at+(front*6.-right*3.)*k]),color)


func _draw_rustles(house, f: int, actor: Vector3, focus: Vector2, large: bool) -> void:
	var player := _projection*Vector2(actor.x-house.STRIDE*f,actor.z)
	var directions := {}
	for hint: Dictionary in _rustles.values():
		var dir := signi(hint.floor-f)
		var at: Vector3 = hint.at
		if dir:
			if not house.stairways.has(f) or directions.has(dir):
				continue
			directions[dir] = true
			at = house.stairways[f].global_position
		var point := _projection*Vector2(at.x-house.STRIDE*f,at.z)
		if dir:
			point += Vector2((30. if large else 21.)*dir,0)
		var p := _clear_position(point,player,focus,large)
		var k := 1.35 if large else 1.
		draw_circle(p,10.*k,INK,true,-1,true)
		draw_arc(p,9.*k,-PI*.5,TAU*clampf(hint.left/ThiefNovato.PACK_SECONDS,0.,1.)-PI*.5,24,LOOT_COLOR,2.,true)
		var sack := PackedVector2Array([Vector2(-4,-6),Vector2(4,-6),Vector2(2,-2),Vector2(5,2),Vector2(4,5),Vector2(-4,5),Vector2(-5,2),Vector2(-2,-2)])
		draw_colored_polygon(Transform2D(0.,Vector2.ONE*k,0.,p)*sack,LOOT_COLOR)
		draw_line(p+Vector2(-3,-2)*k,p+Vector2(3,-2)*k,INK,1.7*k,true)
		if dir:
			_draw_direction(p,dir,LOOT_COLOR)


func _shadow_pin(twins: Array, large: bool, frame: Rect2) -> void:
	if GameState.phase != GameState.PHASE_PREP and not (large and GameState.phase == GameState.PHASE_SIEGE):
		return
	var shadow := get_tree().get_first_node_in_group("father_shadow")
	if not shadow or not shadow.next_post():
		return
	var station: Node3D = shadow.next_post()
	var pos := station.global_position
	var origin := _projection*Vector2(pos.x,pos.z)
	var first := _focus(twins[0])
	var second := _focus(twins[1])
	var a := _projection*Vector2(first.x,first.z)
	var b := _projection*Vector2(second.x,second.z)
	var size := 1. if large else .77
	# Apartar la insignia de la entrada y conservar el extremo de la línea
	# sobre el puesto aunque el jugador esté parado en el mismo lugar.
	var step := Vector2(20.,-12.) if large else Vector2(22. if station.voice else -22.,3.)
	var p := _clear_position(origin+step,a,b,large)
	# La primera punta del plano en diagonal queda junto al título.
	p.y = maxf(p.y,frame.position.y+(50. if large else 34.))
	var tint := GOLD if station.voice else Color("#77e0ff")
	draw_line(origin,p,INK,3.5,true)
	draw_line(origin,p,tint,1.5,true)
	draw_set_transform(p,0.,Vector2.ONE*size)
	draw_circle(Vector2.ZERO,11.,INK,true,-1,true)
	if station.voice:
		draw_rect(Rect2(-5,-5,10,12),tint)
		draw_line(Vector2(-3,-4),Vector2(-3,-9),tint,2.,true)
		for i in [-2,1,4]:
			draw_line(Vector2(-3,i),Vector2(3,i),INK,1.5,true)
	else:
		draw_arc(Vector2(0,-4),2.5,PI,TAU*1.25,15,tint,1.9,true)
		draw_polyline(PackedVector2Array([Vector2(0,-2),Vector2(-7,4),Vector2(7,4),Vector2(0,-2)]),tint,2.,true)
	draw_set_transform(Vector2.ZERO)


# En el plano grande sólo se marcan objetos disponibles. Los avisos
# de llegada y rescate conservan prioridad sobre las pistas del taller.
func _draw_workshop(twins: Array) -> void:
	if GameState.phase not in [GameState.PHASE_PREP,GameState.PHASE_SIEGE]:
		return
	var first := _focus(twins[0])
	var second := _focus(twins[1])
	var a := _projection * Vector2(first.x,first.z)
	var b := _projection * Vector2(second.x,second.z)
	var manual := get_tree().get_first_node_in_group("workshop_manual") as Node3D
	if manual and not GameState.knows_bucket_control:
		var pos := manual.global_position
		var p := _clear_position(_projection*Vector2(pos.x,pos.z),a,b,true)
		draw_circle(p,11.,INK,true,-1,true)
		for side in [-1.,1.]:
			var edge := p + Vector2(7.*side,-1.5)
			var page := PackedVector2Array([p+Vector2(0,-4),edge+Vector2(0,-4),edge+Vector2(0,5),p+Vector2(0,5)])
			draw_colored_polygon(page,Color("#fff1c7"))
		draw_line(p+Vector2(0,-5),p+Vector2(0,5),Color("#965a37"),1.7,true)
		draw_line(p+Vector2(4,-5),p+Vector2(4,1),Color("#db4746"),2.,true)
	var hose := get_tree().get_first_node_in_group("soap_hose")
	var post: InteractableBase = hose.next_post() if hose else null
	if post:
		var pos := post.global_position
		var p := _clear_position(_projection*Vector2(pos.x,pos.z),a,b,true)
		draw_circle(p,10.,INK,true,-1,true)
		if post.is_tap:
			draw_arc(p,6.,0.,TAU,20,GOLD,2.,true)
			for i in 4:
				draw_line(p,p+Vector2.RIGHT.rotated(PI*.5*i)*6.,GOLD,1.6,true)
		else:
			draw_arc(p,5.,-.5,TAU-.7,20,Color("#a7ed6e"),2.3,true)
			draw_line(p+Vector2(4,-3),p+Vector2(1,-7),GOLD,3.,true)
			draw_circle(p+Vector2(-3,-7),1.2,Color("#73e4ff"))
	var bucket := get_tree().get_first_node_in_group("bucket_controls") as Node3D
	if bucket and bucket.has_water():
		var pos := bucket.global_position
		var p := _projection*Vector2(pos.x,pos.z) + _projection.basis_xform(Vector2.LEFT).normalized()*14.
		p = _clear_position(p,a,b,true)
		draw_circle(p,10.,INK,true,-1,true)
		var color := GOLD if bucket.manual else Color("#5ee1fb")
		draw_arc(p,5.,PI,TAU,12,color,1.6,true)
		var rim := PackedVector2Array([Vector2(-6,-1),Vector2(6,-1),Vector2(4,6),Vector2(-4,6)])
		draw_colored_polygon(Transform2D(0.,p)*rim,color)
		draw_line(p+Vector2(-6,-1),p+Vector2(6,-1),Color.WHITE,1.8,true)


func _cell_pins(player: int, shared: bool) -> Array:
	var pins := []
	for i in 2:
		if not shared and i!=player:
			continue
		var hint: Dictionary = _cells.get(InputRouter.PLAYABLE_IDS[i],{})
		if not hint.has("pin"):
			continue
		if not pins.is_empty() and pins[0].pin==hint.pin and pins[0].direction==hint.direction:
			continue
		var recipient := InputRouter.PLAYABLE_IDS.find(hint.get("recipient",""))
		pins.append({"pin":hint.pin,"direction":hint.direction,"player":i,"recipient":recipient})
	return pins


func _draw_cells(pins: Array, twins: Array, origin: float, alert: Vector2, large: bool) -> void:
	for hint in pins:
		var p: Vector3 = hint.pin
		var at := _projection*Vector2(p.x-origin,p.z)
		var nearest := Vector2.INF
		for twin: BaseCharacter in twins:
			var t := _focus(twin)
			var pos := _projection*Vector2(t.x-origin,t.z)
			if pos.distance_squared_to(at)<nearest.distance_squared_to(at):
				nearest = pos
		if hint.recipient>=0 and not hint.direction:
			nearest = at
		if hint.direction:
			at = _beside_stairs(at,nearest,large,at.distance_to(alert)<10.)
		at = _clear_position(at,nearest,alert,large).round()
		var tint: Color = COLORS[hint.player] if pins.size()>1 else Color("#96efc9")
		if hint.recipient>=0:
			tint = COLORS[hint.recipient]
		var k := 1.25 if large else 1.
		var body := Rect2(at-Vector2(7,4)*k,Vector2(13,8)*k)
		draw_rect(body.grow(2.),INK)
		draw_rect(Rect2(at+Vector2(6,-2)*k,Vector2(3,4)*k).grow(1.5),INK)
		draw_rect(body,tint)
		draw_rect(Rect2(at+Vector2(6,-2)*k,Vector2(2,4)*k),tint)
		draw_rect(body.grow(-1.5*k),INK)
		draw_rect(Rect2(at-Vector2(5,2)*k,Vector2(6,4)*k),tint)
		if hint.direction:
			_draw_direction(at,hint.direction,tint)


func _beside_stairs(at: Vector2, helper: Vector2, large: bool, ringing: bool) -> Vector2:
	# Reservar el centro para los escalones y el aviso. El candado va del
	# lado opuesto al gemelo para no esconderlo cuando llega al descanso.
	var gap := 26. if large else 20.
	if ringing:
		gap += 10.
	return at+Vector2.RIGHT*(gap if helper.x<at.x else -gap)


func _clear_position(point: Vector2, partner: Vector2, alert: Vector2, large: bool) -> Vector2:
	var clearance := 28. if large else 23.
	var near_alert := point.distance_to(alert)<clearance
	if not near_alert and point.distance_to(partner)>=20.:
		return point
	# Mover lo mínimo el candado para conservar el número del hermano, el
	# aro y la flecha. En el mapa chico pueden coincidir los tres.
	var center := alert if near_alert else partner
	var radius := clearance if near_alert else 20.
	var best := point
	var distance := INF
	for i in 12:
		var option := center+Vector2.from_angle(TAU*i/12.)*radius
		if option.distance_to(partner)<19.9 or option.distance_to(alert)<clearance-.1:
			continue
		var offset := point.distance_squared_to(option)
		if offset<distance:
			distance = offset
			best = option
	return best


func _draw_lock(point: Vector2, index: int, direction := 0) -> void:
	var tint: Color = COLORS[index]
	point = point.round()
	var shackle := point+Vector2.UP*6
	draw_arc(shackle,4,PI,TAU,12,INK,5.,true)
	draw_arc(shackle,4,PI,TAU,12,tint,2.,true)
	draw_rect(Rect2(point-Vector2(8,6),Vector2(16,14)),INK)
	draw_rect(Rect2(point-Vector2(6,4),Vector2(12,10)),tint)
	draw_string(_font,point+Vector2(-6,5),str(index+1),HORIZONTAL_ALIGNMENT_CENTER,12,11,INK)
	if direction:
		_draw_direction(point,direction,tint)


func _draw_direction(point: Vector2, direction: int, tint: Color) -> void:
	var tip := point+Vector2.UP*direction*17.
	var base := tip+Vector2.DOWN*direction*5.
	var arrow := PackedVector2Array([base+Vector2.LEFT*5,tip,base+Vector2.RIGHT*5])
	draw_polyline(arrow,INK,5.,true)
	draw_polyline(arrow,tint,2.5,true)


func _draw_route(path: PackedVector3Array, origin: float, tint: Color, large: bool) -> void:
	if path.size()<2:
		return
	# Separar los puntos en píxeles, incluso en diagonales y al rotar la cámara.
	var previous := _projection*Vector2(path[0].x-origin,path[0].z)
	var spacing := 7. if large else 5.
	var radius := 1.7 if large else 1.25
	var next := spacing
	for i in range(1,path.size()):
		var point := _projection*Vector2(path[i].x-origin,path[i].z)
		var distance := previous.distance_to(point)
		while next<distance:
			var dot := previous.lerp(point,next/distance)
			draw_circle(dot,radius+1.,INK,true,-1,true)
			draw_circle(dot,radius,tint,true,-1,true)
			next += spacing
		next -= distance
		previous = point


func _wall(a: Vector2,b: Vector2,room: String,house) -> void:
	# Varias puertas en una misma pared (patio). Ordenarlas desde el vértice
	# de partida para que un segmento no tape la abertura anterior.
	var openings: Array[Vector2] = []
	var start := a
	for d in GameState.plan.doors:
		if room != d.a and room != d.b:
			continue
		if not house.rooms.has(d.a) or not house.rooms.has(d.b):
			continue
		var p := Vector2(d.x,d.z)
		if not p.is_equal_approx(Geometry2D.get_closest_point_to_segment(p,a,b)):
			continue
		openings.append(p)
	openings.sort_custom(func(p: Vector2,q: Vector2): return a.distance_squared_to(p)<a.distance_squared_to(q))
	for p in openings:
		var gap := a.direction_to(b)*maxf(.73,2.6/_unit)
		_stroke(_projection*start,_projection*(p-gap))
		start = p+gap
	_stroke(_projection*start,_projection*b)


# La señal marca un ruido fijo y nunca sigue al ladrón dentro de la casa.
func _draw_warning(point: Vector2, levels: int, large: bool) -> void:
	var tint := GOLD if warning_incoming else ALERT
	var radius := 14. if large else 9.
	var remaining := warning_left/_warning_total
	var pulse := fposmod(_warning_total-warning_left,1.)
	var ring := radius+(12. if large else 8.)*pulse
	draw_arc(point,ring,0,TAU,32,Color(tint,1.-pulse),2.,true)
	draw_arc(point,radius,0,TAU,32,INK,4.,true)
	draw_arc(point,radius,-PI*.5,TAU*remaining-PI*.5,32,tint,2.5,true)
	if levels==0:
		return
	# Las flechas señalan hacia arriba o abajo desde el piso de cada gemelo.
	var direction := 1. if levels>0 else -1.
	var tip := point-Vector2(0,direction*(radius+8.))
	var side := Vector2(5.,direction*5.)
	var mark := PackedVector2Array([tip+Vector2(-side.x,side.y),tip,tip+side])
	draw_polyline(mark,INK,5.,true)
	draw_polyline(mark,tint,2.5,true)


func _stroke(a: Vector2,b: Vector2) -> void:
	draw_line(a,b,Color(INK,.72),3.2,true)
	draw_line(a,b,Color("#d9edffe0"),1.6 if _unit > 9. else 1.1,true)


func _text(center: Vector2,caption: String,px: int,tint: Color) -> void:
	var at := (center+Vector2(-180,px*.35)).round()
	draw_string_outline(_font,at,caption,HORIZONTAL_ALIGNMENT_CENTER,360,px,4,INK)
	draw_string(_font,at,caption,HORIZONTAL_ALIGNMENT_CENTER,360,px,tint)
