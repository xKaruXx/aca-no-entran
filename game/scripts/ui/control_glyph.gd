extends Control
## Conserva el texto de la etiqueta para accesibilidad. TextParagraph reserva
## el espacio de cada dibujo y se ocupa de los saltos de línea y los idiomas.
const INK := Color("#101b30")
const FACE := {"A":Color("#65e46b"),"B":Color("#ff6464"),"X":Color("#58b6ff"),"Y":Color("#ffda47")}
var source: Label
var height: int
var mode: String
var previous := ""
var paragraph := TextParagraph.new()
var icons: Array[String] = []
var pattern := RegEx.create_from_string("\\[([^\\]]+)\\]")


static func attach(label: Label, pixels := 21, kind := "inline") -> void:
	var art := new()
	art.name = "ControlGlyphs"
	art.source = label
	art.height = pixels
	art.mode = kind
	art.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.resized.connect(art._resize_text)
	art._process(0.)


func _resize_text() -> void:
	if source.autowrap_mode != TextServer.AUTOWRAP_OFF and paragraph.width != source.size.x and visible:
		paragraph.width = source.size.x
		source.custom_minimum_size.y = ceilf(paragraph.get_size().y)
	queue_redraw()


func _process(_delta: float) -> void:
	if not source.is_visible_in_tree() or previous == source.text:
		return
	previous = source.text
	var caption := previous.replace("［","[").replace("］","]")
	if mode == "chip":
		caption = caption.left(2)+"  ["+caption.substr(5)+"]"
	elif mode == "key":
		# En el panel X es la tecla de salto. La X del mando aparece en la barra de trampas.
		caption = "["+caption+"]"
	visible = "[" in caption and "]" in caption
	source.self_modulate.a = 0. if visible else 1.
	if not visible:
		source.custom_minimum_size = Vector2.ZERO
		return
	paragraph.clear()
	icons.clear()
	var font := source.get_theme_font("font")
	var px := source.get_theme_font_size("font_size")
	var start := 0
	for hit in pattern.search_all(caption):
		paragraph.add_string(caption.substr(start,hit.get_start()-start),font,px)
		for value in hit.get_string(1).split(" / "):
			var key := value
			if key == tr("DPAD_UP"):
				key = "Up"
			elif key == tr("DPAD_DOWN"):
				key = "Down"
			elif key == tr("DPAD_LEFT"):
				key = "Left"
			elif key == tr("DPAD_RIGHT"):
				key = "Right"
			elif key == "X" and mode in ["key","jump"]:
				key = "KeyX"
			var w := glyph_width(key,height)
			paragraph.add_object(icons.size(),Vector2(w+2,height),INLINE_ALIGNMENT_CENTER)
			icons.append(key)
		start = hit.get_end()
	paragraph.add_string(caption.substr(start),font,px)
	var wrap := source.autowrap_mode != TextServer.AUTOWRAP_OFF
	paragraph.width = source.size.x if wrap else -1.
	var required := paragraph.get_size().ceil()
	if mode == "key" or mode == "chip":
		source.clip_text = true
		source.custom_minimum_size = required + (Vector2(16,5) if mode == "chip" else Vector2.ZERO)
	elif wrap:
		source.custom_minimum_size.y = required.y
	elif not source.clip_text:
		source.custom_minimum_size = required
	queue_redraw()


func _draw() -> void:
	var box := source.get_theme_stylebox("normal")
	if box is StyleBoxFlat:
		draw_style_box(box,Rect2(Vector2.ZERO,size))
	var outline := source.get_theme_constant("outline_size")
	var y := maxf(0.,(size.y-paragraph.get_size().y)*.5)
	for i in paragraph.get_line_count():
		var x := 0.
		if source.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			x = (size.x-paragraph.get_line_width(i))*.5
		elif source.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			x = size.x-paragraph.get_line_width(i)
		var origin := Vector2(x,y).round()
		if outline > 0:
			paragraph.draw_line_outline(get_canvas_item(),origin,i,outline,source.get_theme_color("font_outline_color"))
		paragraph.draw_line(get_canvas_item(),origin,i,source.get_theme_color("font_color"))
		for index in paragraph.get_line_objects(i):
			var rect := paragraph.get_line_object_rect(i,index)
			var center := origin+Vector2(rect.get_center().x,paragraph.get_line_size(i).y*.5)
			paint(self,center.round(),icons[index],height)
		y += paragraph.get_line_size(i).y


static func glyph_width(key: String, h: float) -> float:
	if key in FACE or key in ["Up","Down","Left","Right","LS","KeyX"]:
		return h
	if key in ["View","Start","LT","RT","LB","RB"]:
		return ceilf(h*1.42)
	return ceilf(h*maxf(1.05,.42+key.length()*.34))


static func tile(canvas: Control, rect: Rect2, color: Color, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	canvas.draw_style_box(style,rect)


static func paint(canvas: Control, c: Vector2, key: String, h: float) -> void:
	var w := glyph_width(key,h)
	var r := h*.5
	var face := c-Vector2(0,h*.05)
	var ink := INK
	var px := roundi(h*.55)
	var bounds := Rect2(c-Vector2(w,h)*.5,Vector2(w,h))
	if key in FACE:
		var color: Color = FACE[key]
		canvas.draw_circle(c,r,INK,true,-1,true)
		canvas.draw_circle(c,r*.89,color.darkened(.44),true,-1,true)
		canvas.draw_circle(face,r*.82,color,true,-1,true)
		canvas.draw_arc(face,r*.69,3.75,5.1,12,Color(1,1,1,.68),h*.052,true)
		px = roundi(h*.66)
	elif key in ["Up","Down","Left","Right"]:
		for direction in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			var active: bool = direction == (Vector2.UP if key == "Up" else Vector2.DOWN if key == "Down" else Vector2.LEFT if key == "Left" else Vector2.RIGHT)
			var edge: Vector2 = c+direction*r*.61
			var arm: Vector2 = Vector2(.39,.40)
			tile(canvas,Rect2(edge-arm*r,arm*h),INK,2)
			tile(canvas,Rect2(edge-arm*r,arm*h).grow(-1),Color("#ffcf43") if active else Color("#74859d"),2)
			if active:
				var side: Vector2 = direction.orthogonal()*h*.126
				var base: Vector2 = edge-direction*h*.055
				canvas.draw_colored_polygon(PackedVector2Array([base+side,base-side,edge+direction*h*.115]),INK)
		canvas.draw_circle(c,h*.14,INK)
		return
	elif key == "LS":
		canvas.draw_circle(c,r,INK,true,-1,true)
		canvas.draw_circle(c,r*.87,Color("#9bc6de"),true,-1,true)
		canvas.draw_circle(c,r*.72,Color("#283c58"),true,-1,true)
		canvas.draw_arc(face,r*.63,3.4,5.9,16,Color("#ecfaff"),1.4,true)
		ink = Color.WHITE
		px = roundi(h*.43)
	elif key in ["LT","RT","LB","RB","View","Start"]:
		var roundness := int(h*.25) if key in ["LT","RT"] else int(r)
		tile(canvas,bounds,INK,roundness)
		tile(canvas,bounds.grow(-1),Color("#afc1da"),roundness)
		tile(canvas,bounds.grow(-2),Color("#293950"),roundness)
		ink = Color.WHITE
		face = c
		if key == "View":
			for offset in [Vector2(-.13,-.09),Vector2(.13,.09)]:
				var box := Rect2(c+h*(offset-Vector2(.26,.18)),h*Vector2(.52,.36))
				canvas.draw_rect(box,INK)
				canvas.draw_rect(box,ink,false,h*.068)
			return
		if key == "Start":
			for n in [-1,0,1]:
				canvas.draw_line(c+Vector2(-.29,.17*n)*h,c+Vector2(.29,.17*n)*h,ink,h*.08)
			return
	else:
		key = key.trim_prefix("Key")
		tile(canvas,bounds,INK,4)
		tile(canvas,bounds.grow(-1),Color("#96a7bb"),3)
		tile(canvas,bounds.grow_individual(-2,-1,-2,-h*.18),Color("#fffaf0"),3)
		face.y -= .5
		if key.length()==1:
			px = roundi(h*.62)
	var font := ThemeDB.fallback_font
	while px > 8 and font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w-3:
		px -= 1
	var pos := Vector2(c.x-w*.5,face.y+.5*(font.get_ascent(px)-font.get_descent(px))).round()
	canvas.draw_string_outline(font,pos,key,HORIZONTAL_ALIGNMENT_CENTER,w,px,1,Color(ink,.48))
	canvas.draw_string(font,pos,key,HORIZONTAL_ALIGNMENT_CENTER,w,px,ink)
