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


func _ready() -> void:
	name = "FloorMap"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_font = get_parent()._font
	EventBus.entry_warning.connect(_warn)
	EventBus.phase_changed.connect(_forget_warning)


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


func _process(delta: float) -> void:
	if warning_index>=0 and not GameState.is_notebook_open:
		warning_left = maxf(0.,warning_left-delta)
		if warning_left<=0.:
			_forget_warning(GameState.phase)
	_cooldown -= delta
	if _cooldown > 0:
		return
	_cooldown = 0.075
	visible = (GameState.act > 1 or expanded != 0) and GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE,GameState.PHASE_CLEANUP]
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
		_floor(house,twins,player,Rect2(corner,frame),large)


func _focus(actor: BaseCharacter) -> Vector3:
	if actor.character_id == InputRouter.tiimo_owner:
		var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
		if dog:
			return dog.global_position
	return actor.global_position


func _floor(house, twins: Array, player: int, frame: Rect2, large: bool) -> void:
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
		if large and r.id not in ["hall","pa","ss","aa"]:
			var room_name := tr("ROOM_"+str(r.id).to_upper())
			_text(_projection*box.get_center(),room_name,13 if room_name.length()>8 else 15,Color.WHITE)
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
	if GameState.act >= 4:
		var at := _projection*Vector2(GameState.plan.stairsXZ[0],GameState.plan.stairsXZ[1])
		var k := 1.5 if large else 1.
		var steps := PackedVector2Array([Vector2(-5,3),Vector2(-2,3),Vector2(-2,0),Vector2(1,0),Vector2(1,-3),Vector2(5,-3)])
		steps = Transform2D(0,Vector2(k,k),0,at)*steps
		draw_polyline(steps,INK,4,true)
		draw_polyline(steps,Color.WHITE,1.6,true)
	var target := warning_target(house,f)
	if target:
		var pos := target.global_position
		var focus := _projection*Vector2(pos.x-house.STRIDE*f,pos.z)
		_draw_warning(focus,_warning_floor-f,large)
	var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
	if dog and GameState.tiimo_bond_level>=2 and house.floor_number(dog.global_position)==f:
		var pos := _projection*Vector2(dog.global_position.x-house.STRIDE*f,dog.global_position.z)
		var r := 5. if dog.play.active() else 3.
		draw_circle(pos,r+2.,INK,true,-1,true)
		draw_circle(pos,r,GOLD,true,-1,true)
		for i in [-1,0,1]:
			draw_circle(pos+Vector2(i*r,-1.35*r+absf(i)*1.4),.45*r,GOLD,true,-1,true)
	# Dibujar al jugador de esta cámara al final si comparten una puerta.
	for i in [1-player,player]:
		var twin: BaseCharacter = twins[i]
		var p := twin.global_position
		if house.floor_number(p) != f:
			continue
		var point := _projection*Vector2(p.x-house.STRIDE*f,p.z)
		var front := -twin.visual_root.global_basis.z
		var dir := _projection.basis_xform(Vector2(front.x,front.z)).normalized()
		var arrow := PackedVector2Array([point+dir.orthogonal()*5,point+dir*12,point-dir.orthogonal()*5])
		draw_colored_polygon(arrow,COLORS[i])
		draw_circle(point,6.5,INK,true,-1,true)
		draw_circle(point,5.5,COLORS[i],true,-1,true)
		draw_string(_font,point+Vector2(-6,4),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,12,11,INK)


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
