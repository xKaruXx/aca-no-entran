extends Control
## La página del cuaderno 3D y el recordatorio del HUD usan el mismo trazo.
const INK := Color("#26375a")
const RED := Color("#e05242")
const BLUE := Color("#297bc0")
const GREEN := Color("#21897b")
const GOLD := Color("#ea9b1f")
var sketch := ""
var progress := 0.


func render(id: String, fraction: float) -> void:
	visible = not id.is_empty()
	if sketch != id or progress != fraction:
		sketch = id
		progress = fraction
		queue_redraw()


func _draw() -> void:
	var paper := PackedVector2Array([Vector2(0,0),Vector2(68,1),Vector2(68,60),Vector2(60,67),Vector2(0,66)])
	draw_colored_polygon(paper,Color("#fff0c4"))
	for i in 7:
		draw_line(Vector2(1,10+i*9),Vector2(67,10+i*9),Color("#82a3ca70"))
	for i in 5:
		draw_circle(Vector2(8+13*i,4),2.,INK)
		draw_line(Vector2(8+13*i,-2),Vector2(8+13*i,4),Color("#de9668"),2.)
	draw_colored_polygon(PackedVector2Array([Vector2(60,59),Vector2(68,60),Vector2(60,67)]),Color("#dbb668"))
	draw_line(Vector2(7,7),Vector2(7,65),Color("#ef818782"))
	_doodle()



# Repaso irregular determinista. El dibujo nunca consume azar de las oleadas.
func _line(points: Array, color: Color, start := 0., weight := 2.6) -> void:
	if progress <= start: return
	var path := PackedVector2Array()
	var count := mini(points.size(),1+ceili((points.size()-1)*minf(1.,(progress-start)*3.)))
	for i in count:
		path.append(Vector2(points[i][0],points[i][1]))
	draw_polyline(path,color,weight,true)
	for i in path.size():
		path[i] += Vector2(cos(i*3.1),sin(i*1.8)) * 1.45
	draw_polyline(path,Color(color,.52),1.3,true)


func _doodle() -> void:
	match sketch:
		"bolitas":
			# El remolino de color y el reflejo se leen incluso en el papel 3D.
			for i in 4:
				var center: Vector2 = [Vector2(24,43),Vector2(47,46),Vector2(39,24),Vector2(18,21)][i]
				var radius: float = [11.,9.,11.,7.][i]
				var color: Color = [RED,BLUE,GREEN,GOLD][i]
				var ink := clampf((progress-i*.177)*3.,0.,1.)
				if ink<=0.: continue
				draw_arc(center,radius,-.2,TAU*ink-.2,24,INK,2.2,true)
				if ink>.48:
					draw_arc(center+Vector2(2,-1),radius*.72,.38,3.56,14,color,3.6,true)
					draw_circle(center+Vector2(-3,-4),1.9,Color.WHITE)
		"pilas":
			for i in 2:
				var x := 15+21*i
				var y := 17+5*i
				var offset := .26*i
				_line([[x,y],[x+17,y],[x+17,y+34],[x,y+34],[x,y]],INK,offset)
				_line([[x+5,y-3],[x+12,y-3]],GOLD,offset+.096,4.)
				_line([[x+1,y+13],[x+16,y+13]],RED,offset+.15,3.)
				_line([[x+4,y+7],[x+12,y+7]],BLUE,offset+.22)
				_line([[x+8,y+3],[x+8,y+11]],BLUE,offset+.263)
				_line([[x+5,y+27],[x+12,y+27]],BLUE,offset+.364)
		"alarma":
			if progress > 0.: draw_arc(Vector2(35,37),18.,0.,TAU*progress,30,INK,3.,true)
			_line([[17,26],[12,20],[15,15],[21,12],[26,15],[17,26]],RED,.18,4.)
			_line([[44,15],[51,12],[57,15],[60,20],[54,25],[44,15]],RED,.27,4.)
			_line([[35,23],[35,38],[44,41]],BLUE,.42)
			_line([[25,52],[20,58]],INK,.57)
			_line([[45,52],[50,58]],INK,.57)
			_line([[32,14],[39,14]],GOLD,.65,4.)
		"harina":
			_line([[28,21],[21,13],[33,15],[46,12],[42,22],[51,34],[55,53],[42,57],[15,55],[19,34],[28,21]],INK)
			_line([[25,21],[44,20]],RED,.23,4.)
			_line([[22,45],[31,49],[27,42],[36,45],[32,38],[42,42],[38,35],[45,34],[42,28],[35,33],[32,40],[26,39],[23,45]],GOLD,.38)
			_line([[20,52],[40,34]],INK,.65,1.6)
		"bloques":
			for i in 3:
				var x: int = [12,36,23][i]
				var y: int = [39,39,16][i]
				var col: Color = [RED,BLUE,GREEN][i]
				_line([[x,y],[x+20,y],[x+20,y+16],[x,y+16],[x,y]],col,.23*i,3.5)
				_line([[x+3,y-3],[x+7,y-3]],col,.23*i+.1,4.)
				_line([[x+13,y-3],[x+17,y-3]],col,.23*i+.1,4.)
		"red":
			_line([[11,19],[57,16],[61,51],[17,56],[11,19]],GREEN,0.,3.7)
			for i in 4:
				_line([[19+i*10,19],[24+i*10,54]],BLUE,.12+.06*i,1.8)
				_line([[13,24+i*9],[58,22+i*9]],BLUE,.34+.06*i,1.8)
			_line([[12,18],[15,11],[22,14],[12,18]],RED,.57)
			_line([[59,51],[53,58],[62,60],[59,51]],RED,.62)
		"detergente":
			_line([[22,21],[35,21],[37,27],[52,30],[55,54],[47,58],[20,57],[17,43],[23,32],[22,21]],BLUE)
			_line([[22,17],[35,17],[34,13],[24,13],[22,16]],RED,.2,4.)
			_line([[38,33],[48,35],[49,43],[43,44],[38,33]],BLUE,.39)
			_line([[29,34],[23,46],[25,51],[32,51],[35,46],[29,34]],GREEN,.54,3.5)
			if progress > .78:
				draw_arc(Vector2(47,21),4.,0.,TAU,12,BLUE,2.,true)
				draw_arc(Vector2(56,13),3.,0.,TAU,12,BLUE,1.5,true)
