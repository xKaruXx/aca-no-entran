extends Control
## Página del cuaderno de Máximo. Comparte las reglas de foco y el mando
## de la pausa, sin cambiar la pestaña de habilidades que abrió cada jugador.
const Album := preload("res://scripts/core/comic_album.gd")
const Sticker := preload("res://scripts/ui/album_stickers.gd")
const INK := Color("#20304e")
const BLUE := Color("#1d5592")
const RED := Color("#bd342c")
const GREEN := Color("#176146")
const FACES := ["ENEMY_NOVATO","ENEMY_FIAMBRE","ENEMY_FUERTE","ENEMY_ACROBAT","ENEMY_BRAIN","ENEMY_BOSS"]
const ANGLES := [-5.,4.,-2.,3.,-4.,5.,-4.,3.,-2.,4.]
signal back
signal zoom_changed
var cursor := 0
var zoomed := false
var _large: Sticker
var _buttons: Array[Button] = []
var _stickers: Array[Sticker] = []
var _title: Label
var _tip: Label
var _detail: Label
var _number: Label
var _total: Label
var _locale := ""
var _return: Button
var _font: Font
var _bounce: Tween


func build(hud) -> void:
	name = "StickerBook"
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -640
	offset_top = -360
	offset_right = 640
	offset_bottom = 360
	_font = hud._menu_font
	var header: Label = hud._menu_label(self,Rect2(178,74,412,55),31,INK,HORIZONTAL_ALIGNMENT_CENTER)
	header.text = "ALBUM_TITLE"
	header.rotation_degrees = -1.5
	_number = hud._menu_label(self,Rect2(186,140,89,33),17,Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER)
	_number.rotation_degrees = -4.
	_large = Sticker.new()
	add_child(_large)
	_large.rotation_degrees = -4.
	_title = hud._menu_label(self,Rect2(168,387,427,52),26,INK,HORIZONTAL_ALIGNMENT_CENTER)
	_title.rotation_degrees = -.7
	_tip = hud._menu_label(self,Rect2(183,452,395,96),18,INK,HORIZONTAL_ALIGNMENT_CENTER)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.add_theme_constant_override("line_spacing",0)
	_detail = hud._menu_label(self,Rect2(180,563,403,50),17,BLUE,HORIZONTAL_ALIGNMENT_CENTER)
	var caption: Label = hud._menu_label(self,Rect2(689,79,286,49),27,INK,HORIZONTAL_ALIGNMENT_LEFT)
	caption.text = "ALBUM_BTN"
	_total = hud._menu_label(self,Rect2(982,82,110,42),22,Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER)
	for i in Album.IDS.size():
		var rect := _rect(i)
		var btn: Button = hud._menu_button(self,"Sticker%d"%i,rect,0.,15)
		btn.focus_entered.connect(_select.bind(i))
		btn.mouse_entered.connect(_hover.bind(i))
		btn.pressed.connect(_inspect.bind(i))
		var art := Sticker.new()
		btn.add_child(art)
		art.size = Vector2(96,96)
		art.position = (rect.size-art.size)*.5
		art.pivot_offset = art.size*.5
		art.rotation_degrees = ANGLES[i]
		_buttons.append(btn)
		_stickers.append(art)
	_return = hud._menu_button(self,"BackToSkills",Rect2(840,552,242,50),-.9,18)
	_return.text = "NB_SKILLS"
	_return.pressed.connect(back.emit)
	_return.focus_entered.connect(hud._update_menu_controls)
	_return.focus_exited.connect(hud._update_menu_controls)
	_navigation()


func _rect(i: int) -> Rect2:
	return Rect2(685+140*(i%3),163+119*floori(i/3.),124,106)


func _navigation() -> void:
	for i in _buttons.size():
		var btn := _buttons[i]
		btn.focus_neighbor_top = btn.get_path_to(_buttons[i-3] if i>=3 else btn)
		btn.focus_neighbor_bottom = btn.get_path_to(_buttons[i+3] if i<7 else _return)
		btn.focus_neighbor_left = btn.get_path_to(_buttons[i-1] if i>0 else btn)
		btn.focus_neighbor_right = btn.get_path_to(_buttons[i+1] if i<9 else _return)
	_return.focus_neighbor_left = _return.get_path_to(_buttons.back())
	_return.focus_neighbor_top = _return.get_path_to(_buttons[8])
	_return.focus_neighbor_bottom = _return.get_path_to(_return)
	_return.focus_neighbor_right = _return.get_path_to(_return)


func open() -> void:
	var last := GameState.album.recent()
	cursor = Album.IDS.find(last.back()) if last else 0
	zoomed = false
	show()
	_locale = ""
	focus_selected()
	refresh()


func focus_selected() -> void:
	_buttons[cursor].grab_focus()


func refresh() -> void:
	# La simulación está pausada. Sólo cambia el texto si se cambia de idioma.
	if _locale==TranslationServer.get_locale():
		return
	_locale = TranslationServer.get_locale()
	_total.text = "%d / %d" % [GameState.album.count(),Album.IDS.size()]
	for i in Album.IDS.size():
		var id: String = Album.IDS[i]
		_stickers[i].setup(id,GameState.album.has(id))
		_buttons[i].accessibility_name = tr("ALBUM_"+id.to_upper())
		_buttons[i].accessibility_description = tr("ALBUM_"+id.to_upper()+"_HINT")
	_select(cursor, false)


func accept_caption() -> String:
	if _return.has_focus():
		return "CTRL_ACCEPT"
	return "ALBUM_SMALL" if zoomed else "ALBUM_ZOOM"


func _hover(i: int) -> void:
	if visible and not zoomed and InputRouter.notebook_device<0:
		_buttons[i].grab_focus()


func _inspect(i: int) -> void:
	zoomed = not zoomed
	_select(i)
	zoom_changed.emit()


func shrink() -> bool:
	if not zoomed:
		return false
	_inspect(cursor)
	return true


func _select(i: int, animate := true) -> void:
	cursor = i
	var id: String = Album.IDS[i]
	var earned := GameState.album.has(id)
	var key := "ALBUM_"+id.to_upper()
	_number.text = "N° %02d" % [i+1]
	_title.text = tr(key)
	var title_size := 27
	while title_size>16 and _font.get_string_size(_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x > 390:
		title_size -= 1
	_title.add_theme_font_size_override("font_size",title_size)
	_tip.text = tr(key+"_HINT")
	_tip.visible = not zoomed
	_detail.text = _progress(id)
	_detail.add_theme_color_override("font_color",GREEN if earned else BLUE)
	_large.setup(id,earned)
	var extent := 365. if zoomed else 243.
	_large.size = Vector2.ONE*extent
	_large.pivot_offset = _large.size*.5
	_large.position = Vector2(383.,313. if zoomed else 257.) - _large.pivot_offset
	_title.position.y = 500. if zoomed else 387.
	queue_redraw()
	if not animate:
		return
	if _bounce:
		_bounce.kill()
	_large.scale = Vector2(.92,.92)
	_bounce = create_tween().set_ignore_time_scale(true)
	_bounce.tween_property(_large,"scale",Vector2.ONE,.19).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _progress(id: String) -> String:
	if GameState.album.has(id):
		return "✓  "+tr("ALBUM_COMPLETE")
	if not Album.GOALS.has(id):
		return ""
	var done := GameState.album.marks(id)
	var progress := "%d / %d" % [done.size(),Album.GOALS[id]]
	if id=="portraits":
		for j in FACES.size():
			if j not in done:
				return progress+"    ·    "+tr("ALBUM_MISSING") % tr(FACES[j])
	return progress


func _card(rect: Rect2, color: Color, radius := 8) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	draw_style_box(box,rect)


func _tape(at: Vector2, w: float, tilt: float, color: Color) -> void:
	draw_set_transform(at,tilt)
	var pts := PackedVector2Array()
	for side in [-1,1]:
		for i in 9:
			pts.append(Vector2((w*.5-3*(i%2))*side,(12-3*i)*side))
	draw_colored_polygon(pts,color)
	for x in range(6,int(w)-3,13):
		var v := Vector2(x-w*.5,0)
		draw_line(v+Vector2(4,-11),v+Vector2(-4,11),Color(1,1,1,.18),4,true)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	# Dos recortes sobre el mismo escritorio del cuaderno. Lomo metálico en el medio.
	_card(Rect2(146,61,990,598),Color("#77533565"),16)
	for i in 2:
		var x := 143+i*493
		_card(Rect2(x,55,497,598),Color("#d6ba92"),17)
		_card(Rect2(x+1,55,494,595),Color("#fff8df" if i==0 else "#f9f3d9"),16)
		for j in range(x+12,x+487,18):
			draw_line(Vector2(j,64),Vector2(j,643),Color("#5c888c23"),1.)
		for j in range(70,644,18):
			draw_line(Vector2(x+9,j),Vector2(x+487,j),Color("#4e91a025"),1.)
	for i in 22:
		draw_line(Vector2(637-i,61),Vector2(637-i,644),Color(.32,.20,.10,(22-i)*.006),2.)
		draw_line(Vector2(637+i,61),Vector2(637+i,644),Color(.32,.20,.10,(22-i)*.004),2.)
	for j in range(92,632,44):
		for x in [617,657]:
			draw_circle(Vector2(x,j),7,Color("#543621"),true,-1,true)
		_card(Rect2(611,j-5,52,12),Color("#372834"),6)
		_card(Rect2(613,j-4,48,7),Color("#a39f99"),4)
		draw_line(Vector2(616,j-2),Vector2(655,j-2),Color("#fff8ef"),2,true)
	_tape(Vector2(204,60),95,-.12,Color("#87c8dbc4"))
	_tape(Vector2(1071,61),102,.17,Color("#ea8774c7"))
	_tape(Vector2(961,579),254,-.015,Color("#eebd54cc"))
	draw_line(Vector2(205,120),Vector2(550,111),Color("#ffbd34ac"),13,true)
	draw_line(Vector2(257,125),Vector2(513,117),RED,2.4,true)
	_card(Rect2(186,137,91,32),BLUE)
	_card(Rect2(982,83,110,40),GREEN,12)
	var y := 527 if zoomed else 412
	draw_line(Vector2(190,y+2),Vector2(575,y-3),Color("#ffcf58c9"),36,true)
	var id: String = Album.IDS[cursor]
	if GameState.album.has(id):
		draw_line(Vector2(268,592),Vector2(493,585),Color("#74c69477"),32,true)
	elif id in ["pristine","loyal"]:
		var completed := GameState.album.marks(id)
		var n: int = Album.GOALS[id]
		for j in n:
			var act := j+(2 if id=="loyal" else 1)
			var pos := Vector2(383+40*(j-(n-1)*.5),633)
			draw_circle(pos,13,GREEN if act in completed else Color("#ddcdaa"),true,-1,true)
			draw_string(_font,pos+Vector2(-12,6),str(act),HORIZONTAL_ALIGNMENT_CENTER,24,16,Color.WHITE if act in completed else INK)
	for i in Album.IDS.size():
		var earned := GameState.album.has(Album.IDS[i])
		var p := Vector2(688+40*i,143)
		draw_line(p,p+Vector2(35,0),GREEN if i<GameState.album.count() else Color("#dac9ab"),7,true)
		var rect := _rect(i)
		_card(rect,Color("#fffefa97") if i!=cursor else Color("#ffe194c7"),14)
		var pin := rect.position+Vector2(111,14)
		draw_circle(pin,11,GREEN if earned else Color("#6c7372"),true,-1,true)
		if earned:
			draw_polyline(PackedVector2Array([pin+Vector2(-6,0),pin+Vector2(-2,4),pin+Vector2(6,-5)]),Color.WHITE,3,true)
		else:
			draw_arc(pin-Vector2(0,1),4,PI,TAU,9,Color.WHITE,1.8,true)
			_card(Rect2(pin+Vector2(-5,-2),Vector2(10,8)),Color.WHITE,2)
		draw_string(_font,rect.position+Vector2(5,18),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_LEFT,22,12,BLUE)
