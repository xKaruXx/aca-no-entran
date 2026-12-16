extends Control
## Figuritas recortadas del cuaderno de Máximo. La ilustración ocupa un cuadrado
## de 128 unidades y se redibuja sólo al cambiar la ficha o el tamaño.
const INK := Color("#242445")
const SNOW := Color("#fffdf2")
const CREAM := Color("#ffedbc")
const SUN := Color("#ffca37")
const ORANGE := Color("#ee812c")
const RED := Color("#f64c41")
const BERRY := Color("#b32849")
const PINK := Color("#ff8593")
const SKY := Color("#6fe3ff")
const BLUE := Color("#287bc9")
const TEAL := Color("#1fbaa8")
const PINE := Color("#147578")
const LIME := Color("#acdf4d")
const SKIN := Color("#ffbf81")
const CHEEK := Color("#f38b59")
const HAIR := Color("#7a402d")
const SHADE := Color("#502c32")
const PENCIL := Color("#62677a")
const PAGE := Color("#f6f2e8")
var _id := ""
var _earned := false
var _scale := 1.
var _top := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func setup(id: String, earned: bool) -> void:
	_id = id
	_earned = earned
	queue_redraw()


func _draw() -> void:
	_scale = minf(size.x,size.y)/132.
	if _scale<=0.:
		return
	_top = size*.5 - Vector2(64,64)*_scale
	_plane()
	match _id:
		"pristine": _pristine()
		"portraits": _portraits()
		"loyal": _loyal()
		"wind": _wind()
		"delivery": _delivery()
		"pizza": _pizza()
		"skating": _skating()
		"twins": _twins()
		"taunt": _taunt()
		"cleanup": _cleanup()


func _plane(x:=0.,y:=0.,zoom:=1.,angle:=0.) -> void:
	draw_set_transform(_top+Vector2(x,y)*_scale,angle,Vector2.ONE*zoom*_scale)


func _paint(c: Color) -> Color:
	if _earned:
		return c
	if c==INK:
		return PENCIL
	return PENCIL.lerp(PAGE,.26+.74*c.get_luminance())


# Bisel corto en cada esquina. Conserva la silueta de los dientes y mechones.
func _path(xy: Array, roundness: float, closed: bool) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in range(0,xy.size(),2):
		var p := Vector2(xy[i],xy[i+1])
		if roundness==0. or (not closed and (i==0 or i==xy.size()-2)):
			path.append(p)
		else:
			var j := (i+2)%xy.size()
			path.append(p.lerp(Vector2(xy[i-2],xy[i-1]),roundness))
			path.append(p.lerp(Vector2(xy[j],xy[j+1]),roundness))
	return path


func _cut(xy: Array) -> void:
	var path := Geometry2D.offset_polygon(_path(xy,.12,true),3.2,Geometry2D.JOIN_ROUND)[0]
	var shadow := Transform2D(0.,Vector2(1.5,3.2))*path
	draw_colored_polygon(shadow,Color("#35254348"))
	draw_colored_polygon(path,Color.WHITE if _earned else PAGE)
	path.append(path[0])
	draw_polyline(path,Color("#36294230"),1.,true)


func _fill(path: PackedVector2Array, color: Color, edge: float) -> void:
	draw_colored_polygon(path,_paint(color))
	if not _earned and edge>=2.4 and color.get_luminance()<.74:
		_hatch(path)
	if edge>0.:
		path.append(path[0])
		draw_polyline(path,_paint(INK),edge,true)
		if not _earned and edge>=2.5:
			# Segunda pasada de lápiz, sin ruido que cambie entre cuadros.
			for i in path.size():
				path[i] += Vector2(sin(i*1.82),cos(i*2.31))*1.35
			draw_polyline(path,Color("#58627771"),1.,true)


# Los cortes de cada diagonal vienen de la propia silueta. Al ordenar los
# cruces se pueden rayar caras cóncavas sin dibujar sobre el papel de afuera.
func _hatch(path: PackedVector2Array) -> void:
	var direction := Vector2(1,.62)
	var start := INF
	var end := -INF
	for p in path:
		start = minf(start,p.dot(direction))
		end = maxf(end,p.dot(direction))
	for k in range(ceili(start),floori(end),5):
		var hits := PackedFloat32Array()
		for i in path.size():
			var a := path[i-1]
			var b := path[i]
			var lo := a.dot(direction)
			var hi := b.dot(direction)
			if (lo<=k)!=(hi<=k):
				hits.append(lerpf(a.y,b.y,(k-lo)/(hi-lo)))
		hits.sort()
		for i in range(1,hits.size(),2):
			var a := hits[i-1]
			var b := hits[i]
			if b-a>3.:
				draw_line(Vector2(k-.62*a,a),Vector2(k-.62*b,b),Color("#565b724a"),.87,true)


func _shape(xy: Array, color: Color, edge:=2.8, softness:=.1) -> void:
	_fill(_path(xy,softness,true),color,edge)


func _oval(x:float,y:float,rx:float,ry:float,color:Color,edge:=2.8,rotation:=0.) -> void:
	var path := PackedVector2Array()
	var steps := 28 if rx+ry>18. else 16
	for i in steps:
		path.append(Vector2(x,y)+(Vector2.from_angle(TAU*i/steps)*Vector2(rx,ry)).rotated(rotation))
	_fill(path,color,edge)


func _dot(x:float,y:float,r:float,c:=INK) -> void:
	draw_circle(Vector2(x,y),r,_paint(c),true,-1.,true)


func _line(xy:Array,c:=INK,w:=2.7,softness:=.19) -> void:
	var pts := _path(xy,softness,false)
	draw_polyline(pts,_paint(c),w,true)
	_dot(pts[0].x,pts[0].y,w*.49,c)
	_dot(pts[-1].x,pts[-1].y,w*.49,c)


func _spark(x:float,y:float,r:float,c:=SUN) -> void:
	_shape([x,y-r*1.23,x+r*.29,y-r*.29,x+r,y,x+r*.29,y+r*.28,x,y+r*1.23,
		x-r*.26,y+r*.29,x-r,y,x-r*.26,y-r*.27],c,1.9,.05)


func _heart(x:float,y:float,r:float) -> void:
	_shape([x,y+r,x-r,y,x-r,y-r*.66,x-r*.55,y-r,x,y-r*.61,x+r*.58,y-r,
		x+r,y-r*.57,x+r,y],RED,2.45,.23)
	_line([x-r*.68,y-r*.36,x-r*.51,y-r*.53],SNOW,2.2)


func _eye(x:float,y:float,r:float) -> void:
	_oval(x,y,r,r*1.2,SNOW,1.75)
	_oval(x+.35,y+.45,r*.71,r*.88,INK,0.)
	_dot(x-r*.21,y-r*.38,r*.31,SNOW)


func _pristine() -> void:
	_cut([7,59,10,46,19,38,15,16,40,14,42,24,61,7,83,23,95,8,107,23,
		120,28,115,45,121,61,116,98,97,113,83,120,22,109,17,71])
	_shape([24,54,63,19,105,50,106,102,25,106],CREAM,3.2)
	_shape([25,58,62,27,103,54,102,66,62,40,26,72],Color("#e6aa69"),0.)
	_shape([23,47,22,25,35,23,36,37],BERRY)
	_shape([19,19,38,18,39,28,20,30],RED,2.5)
	_shape([12,54,60,14,66,14,111,49,103,60,63,29,21,65],RED,3.6,.045)
	_line([20,52,62,19,79,32],Color("#ff9671"),3.)
	_oval(62,48,7,7,SKY,2.4)
	_line([58,49,64,44],SNOW,2.)
	_shape([32,70,49,67,50,86,32,88],SKY,2.3)
	_line([41,70,41,86],INK,2.)
	_line([33,79,48,77],INK,2.)
	_shape([55,66,73,65,75,106,55,106],TEAL,2.4)
	_dot(61,87,2.4,CREAM)
	_line([25,105,66,104],PINE,4.)
	# El escudo se apoya sobre la esquina de la casa.
	_shape([68,72,90,59,114,67,113,91,105,104,89,115,73,100],SUN,3.5)
	_shape([74,76,91,66,108,71,106,91,90,106,79,95],TEAL,2.25)
	_line([81,84,89,91,102,76],PINE,7.)
	_line([81,82,89,89,102,74],SNOW,5.3)
	_spark(97,29,11)
	_spark(108,43,5,SKY)


func _portraits() -> void:
	_cut([10,22,29,19,31,13,92,9,106,18,110,36,119,49,120,65,89,112,
		68,117,13,112,9,94,8,91,8,73,9,50,6,43])
	_shape([28,16,101,20,93,105,23,102],RED,3.)
	_shape([19,20,88,13,100,95,28,108],BLUE,3.)
	_shape([16,28,88,20,95,100,21,108],CREAM,3.)
	_shape([24,30,84,24,91,95,29,104],SNOW,0.)
	for y in [40,54,68,82,96]:
		_dot(25+(y-40)*.06,y,3.2)
		_line([14,y+2,24+(y-40)*.06,y],INK,5.)
		_line([14,y+1,24+(y-40)*.06,y-1],SKY,2.2)
	# Boceto del novato con gorro de lana y antifaz.
	_shape([38,56,37,46,42,37,59,31,74,37,79,49],BLUE,2.6,.22)
	_shape([33,51,76,41,81,52,35,61],SKY,2.8)
	_line([39,53,41,58],BLUE,2.)
	_line([46,51,48,56],BLUE,2.)
	_shape([38,61,77,52,79,68,71,81,54,84,41,76],SKIN,2.5,.18)
	_shape([39,61,77,53,76,65,66,70,60,66,51,73,42,70],INK,1.5)
	_oval(49,65,4.5,3.1,SNOW,0.,.18)
	_oval(68,61,4.6,3.2,SNOW,0.,-.48)
	_dot(51,65,1.9)
	_dot(67,61,1.9)
	_line([54,78,61,75,67,76],INK,2.2)
	_line([36,92,51,88,66,89],BLUE,2.1)
	_line([38,97,54,94],BLUE,1.9)
	_shape([66,111,74,89,102,48,114,56,85,100],SUN,3.3)
	_shape([66,111,74,89,85,100],CREAM,2.)
	_shape([66,111,69,102,74,106],INK,1.2)
	_line([82,91,107,55],ORANGE,3.)
	_shape([96,55,104,44,116,53,109,64],PINK,2.3)
	_line([97,55,108,63],INK,3.4)
	_spark(100,31,7)


func _loyal() -> void:
	_cut([8,53,18,40,12,27,26,19,41,25,56,10,68,15,83,8,89,20,102,16,
		115,28,105,42,121,65,114,87,96,92,83,115,54,119,35,106,34,94,15,92,7,81])
	_shape([34,78,94,78,86,104,73,112,48,107,36,95],RED,3.1,.2)
	_oval(62,107,8.5,8.5,SUN,2.5)
	_dot(61,105,3.,CREAM)
	# Mechones claros y orejas más cálidas que el hocico.
	for x in [29,99]:
		var s: int = 1 if x<60 else -1
		_shape([x+s*9,35,x-s*5,42,x-s*16,64,x-s*11,65,x-s*17,75,x-s*12,84,
			x-s*4,88,x+s*9,85,x+s*16,65],Color("#e3bc94"),3.1,.16)
		_line([x-s*7,61,x-s*10,71,x-s*8,78],CREAM,3.6)
	_shape([24,57,31,38,48,29,38,23,55,25,56,16,67,24,80,14,77,24,93,22,88,30,
		101,42,101,55,106,67,97,66,100,80,89,90,78,94,66,99,49,94,35,91,28,80,32,68,22,70],SNOW,3.,.11)
	_shape([29,69,38,82,51,87,68,93,86,83,97,65,97,80,82,92,63,97,37,90],CREAM,0.)
	_line([38,49,43,44,50,44],SHADE,2.3)
	_line([76,42,83,42,88,47],SHADE,2.3)
	_eye(46,56,6.3)
	_eye(81,54,6.3)
	_shape([43,74,82,72,80,82,72,91,59,91,47,84],SHADE,2.6,.22)
	_shape([55,83,69,79,75,84,72,97,64,101,57,97],PINK,2.5,.27)
	_line([64,85,64,92],BERRY,1.7)
	_oval(51,70,15,11,SNOW,0.)
	_oval(76,69,15,11,SNOW,0.)
	_shape([53,64,60,61,70,61,75,65,72,71,64,75,56,71],INK,1.8,.26)
	_oval(60,65,3.6,1.7,SNOW,0.,-.22)
	_line([44,76,53,79,64,74,75,78,83,74],INK,2.4)
	_heart(99,28,11)
	_heart(25,31,7.2)

func _wind() -> void:
	_cut([4,51,10,25,26,10,51,8,67,19,81,25,105,24,113,35,121,47,122,65,112,81,96,88,88,100,70,96,68,115,13,115,9,102,21,89,17,76,7,70])
	_shape([31,64,50,62,55,102,27,102],BLUE,3.)
	_shape([18,97,58,94,65,109,14,110],SKY,3.1)
	_line([20,105,59,104],BLUE,2.2)
	_dot(49,100,2.35,RED)
	_oval(40,49,33,34,TEAL,3.1)
	_oval(40,49,27,28,PINE,2.4)
	for j in 3:
		_plane(40,49,1.,TAU*j/3.-.34)
		_shape([-4,0,-10,-11,-8,-21,1,-26,13,-22,15,-13,7,-11,4,0],SUN,2.2,.23)
		_line([-4,-15,0,-20,6,-20],CREAM,2.4)
	_plane()
	_oval(40,49,7.8,7.8,ORANGE,2.3)
	_dot(38,47,2.2,CREAM)
	_line([10,41,13,31,20,24],SNOW,2.35)
	# Tres remolinos arrastrados por el ventilador.
	_shape([66,39,77,39,81,32,93,29,100,33,104,43,113,42,119,53,115,63,105,68,
		105,77,100,82,90,81,86,91,75,91,68,85,67,76,58,72,54,65,60,60,74,57],LIME,2.9,.24)
	_line([60,45,81,46,89,44,92,38,87,37],PINE,3.)
	_line([58,55,85,55,97,58,106,56,108,51],PINE,3.2)
	_line([55,66,76,66,84,71,82,79,76,78],PINE,2.8)
	_line([81,36,85,34,92,33],CREAM,2.)
	_dot(108,74,3.1,TEAL)
	_dot(100,68,2.,PINE)
	_line([69,31,64,24],INK,2.5)


func _delivery() -> void:
	_cut([13,33,26,16,59,9,77,15,87,27,102,30,98,44,107,47,113,58,109,68,120,80,
		119,97,60,119,20,106,12,94,14,81,23,68,12,59])
	_shape([19,91,25,73,49,65,77,68,91,89,77,109,30,103],TEAL,3.1,.18)
	_shape([27,70,42,74,48,90,31,84],PINE,1.9)
	_oval(55,51,28,26,SKIN,3.)
	_oval(28,55,8,9,CHEEK,2.2)
	_shape([23,41,77,31,62,42,48,48,38,46,34,58,29,47],HAIR,2.)
	_eye(51,51,4.1)
	_eye(72,48,4.)
	_line([61,52,65,55,62,56],CHEEK,2.4)
	_shape([50,61,74,58,70,66,63,69,55,67],SNOW,2.1,.18)
	_shape([21,48,19,34,27,22,43,16,64,16,74,22,81,35],RED,3.1,.21)
	_shape([21,46,21,33,26,25,34,22,31,32,33,44],BERRY,0.)
	_line([39,18,45,23,51,40],BERRY,2.)
	_dot(64,28,7.,CREAM)
	_shape([60,26,67,23,66,33],ORANGE,1.3)
	_shape([33,43,64,33,94,31,90,37,72,40,38,46],RED,2.6)
	# Caja cerrada, faja a cuadros y manos a los lados.
	_shape([30,79,94,66,114,80,53,97],CREAM,3.)
	_shape([53,97,114,80,114,94,53,113],RED,2.9)
	_shape([30,79,53,97,53,113,29,96],ORANGE,2.7)
	for i in 4:
		var x := 57+i*14
		var y := 97-i*4
		_shape([x,y,x+6,y-2,x+6,y+10,x,y+12],CREAM,0.)
	_oval(71,80,15,6.6,ORANGE,2.1,-.17)
	_dot(64,81,2.5,RED)
	_dot(75,78,2.3,RED)
	_dot(76,83,1.8,RED)
	_shape([17,89,23,81,31,80,32,85,42,90,43,95,38,102,29,101],SKIN,2.6,.24)
	_line([32,90,39,94],CHEEK,2.1)
	_spark(102,58,7.7,SKY)


func _pizza() -> void:
	_cut([12,27,22,11,34,17,72,9,91,13,106,17,115,27,121,43,118,61,106,68,105,91,88,100,75,119,59,115,51,104,30,108,15,96,14,72,7,60])
	_oval(64,24,30,9,SUN,2.9,-.16)
	_oval(64,24,22.5,3.4,SNOW,1.8,-.16)
	_line([40,23,48,19,62,17],SNOW,2.3)
	_shape([22,52,99,47,109,61,81,97,73,111,61,109,46,92,20,66],ORANGE,3.3)
	# La muzzarella cae en hilos desde el borde de la porción.
	_shape([20,56,62,35,101,41,107,52,98,68,96,85,92,91,87,88,87,81,79,88,72,107,
		73,111,68,115,64,111,61,98,54,93,42,79,41,94,35,97,31,94,31,73],SUN,2.7,.12)
	_shape([28,57,41,48,77,44,55,53,34,62],CREAM,0.)
	for p in [Vector2(49,62),Vector2(81,55),Vector2(66,81)]:
		_oval(p.x,p.y,9.3,7.9,RED,2.15,-.22)
		_dot(p.x+3,p.y+2,2.2,BERRY)
		_line([p.x-5,p.y-1,p.x-2,p.y-4],PINK,1.9)
	_oval(94,65,3.7,2.6,SUN,2.1,-.7)
	_oval(53,79,3.5,2.7,SUN,2.1,.34)
	_dot(74,70,2.5,PINE)
	_dot(66,60,1.9,PINE)
	_line([34,76,35,87],CREAM,2.6)
	_shape([15,59,13,50,23,41,39,35,52,36,68,31,89,32,110,40,115,48,110,55,
		101,55,91,49,72,46,48,49,34,54,24,64],ORANGE,3.3,.22)
	_line([20,53,28,45,45,41,55,42,72,37,87,38,105,45],CREAM,3.4)
	_dot(28,54,2.2,Color("#b75831"))
	_dot(81,42,1.7,Color("#b75831"))
	_dot(96,45,2.2,Color("#b75831"))
	_spark(23,24,7.8,SKY)
	_spark(105,28,5.5)


func _skating() -> void:
	_cut([9,35,21,19,49,9,63,11,75,27,96,42,113,45,119,72,109,86,119,96,110,111,
		53,118,17,113,6,100,15,84,8,70,13,55])
	_shape([10,100,19,92,41,94,57,85,79,85,88,91,108,89,117,98,107,103,91,103,
		84,111,60,113,48,107,18,109],SKY,2.9,.27)
	_line([22,101,39,99,54,103,75,104],SNOW,2.6)
	_line([47,95,63,91,78,92],BLUE,2.1)
	_plane(63,53,1.,-.32)
	_shape([-27,-43,5,-42,4,-6,-27,-6],BLUE,3.)
	_line([-24,-38,3,-37],SKY,3.)
	_line([-16,-37,-13,-18],SKY,3.)
	_shape([-37,-24,-15,-17,0,-24,11,-21,26,4,44,5,48,18,44,26,-41,24,-42,9],RED,3.,.18)
	_shape([-41,7,-37,-12,-26,-7,-22,17,-39,14],BERRY,0.)
	_shape([17,21,20,7,31,1,43,3,52,13,51,24],SNOW,2.5,.23)
	_shape([-43,14,-20,17,50,16,52,25,44,31,-43,27],CREAM,3.,.19)
	_line([-39,20,-20,22,44,22],ORANGE,2.1)
	_line([-32,-7,-19,5,-6,-2],SNOW,4.9)
	for i in 3:
		_line([-3+5*i,-13+7*i,9+5*i,-17+7*i],INK,6.)
		_line([-3+5*i,-13+7*i,9+5*i,-17+7*i],SNOW,3.6)
	_plane()
	_line([16,83,28,87,42,88],BLUE,3.2)
	_line([12,77,25,80],BLUE,2.2)
	for p in [Vector3(20,41,7),Vector3(30,27,4.4),Vector3(102,79,6.8)]:
		_oval(p.x,p.y,p.z,p.z,SKY,2.1)
		_dot(p.x-p.z*.3,p.y-p.z*.27,p.z*.24,SNOW)

# Las dos caras comparten proporciones. El flequillo, el lápiz, el buzo
# y la expresión los distinguen incluso en el boceto monocromo.
func _boy(tino: bool, tease: bool) -> void:
	_shape([-30,40,-27,27,-13,20,13,20,27,28,30,41,4,45,-15,44],RED if tino else PINE,3.)
	if tino:
		_shape([-24,27,-17,22,-6,27,2,44,-17,37],BERRY,2.)
		_shape([24,27,17,22,6,27,0,44,17,37],BERRY,2.)
		_line([-10,32,-8,40],CREAM,2.5)
		_line([11,32,9,40],CREAM,2.5)
	else:
		_line([-23,33,23,33],INK,4.)
		_line([-22,40,21,40],INK,3.4)
		_shape([-18,25,0,29,-9,36],CREAM,1.8)
		_shape([18,25,0,29,9,36],CREAM,1.8)
	_oval(-29,6,7,9,CHEEK,2.7,-.34)
	_oval(29,6,7,9,CHEEK,2.7,.34)
	_shape([-30,5,-29,-23,-12,-31,13,-31,30,-22,30,6,23,20,9,28,-7,29,-21,22],SKIN,3.1,.27)
	_shape([-27,-5,-22,11,-12,21,6,27,-7,27,-20,21,-27,10],CHEEK,0.)
	_oval(-17,10,5.6,2.8,CHEEK,0.)
	_oval(19,9,5.4,2.9,CHEEK,0.)
	if tino:
		_shape([-29,2,-36,-12,-32,-22,-38,-24,-26,-28,-27,-38,-16,-34,-7,-43,-1,-36,18,-38,
			31,-43,26,-34,38,-27,31,-23,36,-14,30,-2,25,-17,17,-11,10,-20,12,-10,-6,-18,-3,-10,-21,-18,-26,-3],HAIR,3.1,.095)
		_line([-27,-22,-15,-28,-2,-26,11,-30,23,-31],Color("#b96737"),4.1)
	else:
		_shape([-30,2,-35,-16,-31,-23,-36,-25,-22,-30,-23,-38,-14,-34,-3,-39,16,-37,32,-28,
			37,-30,34,-21,31,2,23,-15,10,-6,13,-19,1,-10,-15,-8,-21,-11,-25,2],HAIR,3.,.13)
		_line([-28,-19,-21,-24,-11,-26,1,-31,14,-30],Color("#ba7044"),3.9)
		_line([-32,-11,-19,-2],INK,6.4)
		_line([-33,-12,-19,-3],SUN,3.3)
	_line([-2,6,2,8,5,6],Color("#a84e35"),2.1)
	_line([-19,-6,-12,-8,-6,-5],SHADE,2.8)
	_line([7,-6,15,-9,21,-7],SHADE,2.8)
	if tease:
		_line([-20,3,-13,0,-7,4],INK,3.4)
		_eye(14,1,5.9)
		_shape([-14,13,0,15,15,10,11,20,4,23,-8,21],INK,2.1)
		_shape([-5,18,1,17,9,17,9,26,4,30,-2,29],PINK,2.3,.25)
		_line([2,18,3,24],RED,1.7)
	else:
		_eye(-12,1,5.4)
		_eye(14,1,5.4)
		if tino:
			_shape([-10,13,1,15,14,10,10,18,2,21,-6,19],SNOW,2.1,.17)
		else:
			_line([-8,14,-1,17,6,16,11,13],INK,2.25)


func _twins() -> void:
	_cut([4,49,17,40,15,18,36,13,46,24,56,8,79,8,82,19,100,14,111,27,110,36,
		121,38,123,75,117,87,117,107,91,115,68,111,44,117,11,112,9,91,4,78])
	_line([30,32,24,25],BLUE,3.3)
	_line([42,30,39,19],BLUE,3.3)
	_line([89,28,94,20],RED,3.3)
	_line([97,35,104,30],RED,3.3)
	_shape([59,11,77,11,67,24,78,22,55,44,60,29,50,30],SUN,2.9,.025)
	_plane(37,74,.76,-.1)
	_boy(false,false)
	_plane(91,73,.76,.09)
	_boy(true,false)


func _taunt() -> void:
	_cut([10,30,25,24,28,12,44,14,52,7,62,15,98,6,106,23,116,34,118,54,
		121,68,114,95,104,99,103,113,54,119,25,115,22,103,5,101,7,77,15,68,8,49])
	_plane(63,63,1.14,-.077)
	_boy(true,true)
	_plane()
	_line([101,80,113,76],BERRY,3.7)
	_line([101,88,110,90],ORANGE,3.4)
	_line([19,78,11,74],RED,3.1)
	_line([18,88,11,91],ORANGE,3.2)
	_spark(107,55,7.,SKY)


func _cleanup() -> void:
	_cut([10,105,8,85,26,69,19,48,12,42,17,24,37,17,50,30,72,14,85,7,101,5,
		106,19,103,28,118,50,117,80,110,89,117,106,93,116,49,116,25,114])
	# Cronómetro detrás del mango y burbujas de jabón.
	_shape([80,18,94,13,99,31,87,35],BLUE)
	_shape([77,14,96,9,99,18,80,22],SKY,2.5)
	_oval(84,59,31,33,TEAL,3.4)
	_oval(84,59,24,25,SNOW,2.5)
	_shape([84,59,84,36,95,39,104,48,106,59],PINK,0.)
	for j in 8:
		var dir := Vector2.from_angle(TAU*j/8.)
		var point := Vector2(84,59)+dir*20.
		_dot(point.x,point.y,1.65)
	_line([73,51,84,59,96,46],INK,3.2)
	_dot(84,59,4.9)
	_dot(84,59,2.6,RED)
	_line([76,23,42,79],INK,13.)
	_line([76,23,42,79],ORANGE,7.4)
	_line([75,22,48,67],SUN,2.3)
	_shape([43,64,17,86,11,96,22,103,30,101,28,107,43,111,46,104,47,112,62,113,
		65,89,58,72],SUN,3.)
	_shape([16,96,35,84,30,97,48,87,43,101,57,89,61,106,60,111,49,110,47,104,43,109,31,106,33,99,23,100],ORANGE,0.)
	_line([37,83,24,97],Color("#a34a2c"),2.3)
	_line([45,89,38,103],Color("#a34a2c"),2.3)
	_line([53,90,52,102],Color("#a34a2c"),2.3)
	_shape([32,68,41,59,55,64,67,78,63,89,46,81],RED,3.,.14)
	_line([40,66,51,71,59,78],PINK,3.)
	_line([73,100,87,103,99,101],TEAL,3.)
	_line([70,108,86,111],BLUE,2.8)
	_spark(31,36,12)
	_spark(105,101,8,SKY)
	_oval(29,55,4,4,SKY,1.7)
