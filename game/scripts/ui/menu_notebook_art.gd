class_name MenuNotebookArt
extends Control
## Las dos ilustraciones originales sin rótulos. La tinta interactiva se dibuja
## en el mismo lienzo de 1280 x 720 que las zonas de clic.
const COVER := preload("res://assets/ui/menu/main_menu_plate.png")
const SKILLS := preload("res://assets/ui/menu/notebook_plate.png")
const CANVAS := Vector2(1280,720)
const RED := Color("#c03525")
var skills := false
var selected := 1
var unlocked := 1


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)


func _draw() -> void:
	var origin := ((size-CANVAS)*.5).floor()
	var art := SKILLS if skills else COVER
	draw_rect(Rect2(Vector2.ZERO,size),Color("#744526"))
	draw_set_transform(origin)
	draw_texture_rect(art,Rect2(Vector2.ZERO,CANVAS),false)
	if skills:
		return
	# El marcador amarillo y los candados impresos sólo valen para la primera noche.
	if unlocked > 1:
		for i in unlocked:
			var y := 344.+33.5*i
			var w := 423 if i==0 else 31
			draw_rect(Rect2(106,y-15,w,31),Color("#f8f1db"))
			for j in range(109,106+w,22):
				draw_line(Vector2(j,y-15),Vector2(j,y+16),Color("#dacfb4"),.6)
			if selected == i+1:
				draw_line(Vector2(114,y),Vector2(425,y-2),Color(1,.76,.03,.45),23,true)
			draw_string(ThemeDB.fallback_font,Vector2(116,y+6),"★" if selected==i+1 else "✓",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("#3c4934"))
	# Doble trazo del título, subrayado del chico y rayos alrededor del cartel.
	draw_polyline(PackedVector2Array([Vector2(756,129),Vector2(850,125),Vector2(1066,122),Vector2(985,126),Vector2(873,128)]),RED,3,true)
	for i in 3:
		var v := Vector2.from_angle(-1.15+i*.41)
		draw_line(Vector2(1101,85)+v*10,Vector2(1101,85)+v*25,RED,3,true)


static func mark(btn: Button) -> void:
	# Trazo irregular sobre la textura de papel. No ocupa espacio de layout.
	var rect := Rect2(Vector2.ZERO,btn.size)
	if btn.has_meta("checked"):
		var checked: bool = btn.get_meta("checked")
		var center := Vector2(btn.size.x-28,btn.size.y*.5)
		var fill := Color("#54905b") if checked else Color("#bb745c")
		btn.draw_line(center-Vector2(10,0),center+Vector2(10,0),fill,19,true)
		for side in [-1,1]:
			btn.draw_circle(center+Vector2(side*10,0),9.5,fill,true,-1,true)
		btn.draw_circle(center+Vector2(10 if checked else -10,0),7.5,Color.FLORAL_WHITE,true,-1,true)
		if checked:
			btn.draw_polyline(PackedVector2Array([center+Vector2(-14,-1),center+Vector2(-11,3),center+Vector2(-6,-4)]),Color.WHITE,2,true)
	if btn.disabled or not (btn.has_focus() or btn.is_hovered()):
		return
	var color := RED if btn.has_focus() else Color("#935c23")
	var pts := PackedVector2Array()
	var ext := rect.size*.5+Vector2(2,2)
	for i in 75:
		var a := i*TAU/70.-.42
		var p := Vector2(cos(a),sin(a))
		var v := Vector2(signf(p.x)*pow(absf(p.x),.38),signf(p.y)*pow(absf(p.y),.49))
		pts.append(ext*v+rect.get_center()+Vector2(sin(3*a)*2.6,cos(a*5)*1.5-sin(a*2)*2.))
	btn.draw_polyline(pts,color,2.6,true)
	btn.draw_polyline(pts.slice(15,43),Color(color,.54),1.2,true)
	var x := -11.
	var y := rect.size.y*.5
	btn.draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x-15,y-7),Vector2(x-12,y),Vector2(x-15,y+7)]),color)
