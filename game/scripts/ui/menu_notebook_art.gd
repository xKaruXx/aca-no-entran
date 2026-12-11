class_name MenuNotebookArt
extends Control
## Fondo dibujado del menú principal: escritorio de madera con el cuaderno de Máximo abierto
## (hoja cuadriculada a la izquierda, hoja rayada con margen rojo a la derecha, espiral, mancha de café,
## bolitas, ladrillitos y un lápiz). Coordenadas pensadas para un lienzo de 1280x720 centrado.

const CANVAS: Vector2 = Vector2(1280.0, 720.0)
const COL_PAPER_L: Color = Color("#f3ead3")
const COL_PAPER_R: Color = Color("#f7f0dd")
const COL_GRID: Color = Color(0.38, 0.55, 0.78, 0.22)
const COL_RULE: Color = Color(0.38, 0.55, 0.78, 0.30)
const COL_MARGIN: Color = Color(0.86, 0.15, 0.15, 0.55)
const COL_COVER: Color = Color("#2c4a72")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _origin() -> Vector2:
	return ((size - CANVAS) * 0.5).floor()


func _draw() -> void:
	_draw_desk()
	var o: Vector2 = _origin()
	draw_set_transform(o)
	_draw_notebook()
	_draw_props()
	draw_set_transform(Vector2.ZERO)


func _draw_desk() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#8a5a33"))
	var y: float = 0.0
	var i: int = 0
	while y < size.y + 40.0:
		var pts: PackedVector2Array = PackedVector2Array()
		var x: float = -20.0
		while x < size.x + 40.0:
			pts.append(Vector2(x, y + sin(x * 0.006 + float(i) * 1.7) * 7.0 + sin(x * 0.021 + float(i)) * 2.0))
			x += 24.0
		var shade: float = 0.06 + 0.05 * float(i % 3)
		draw_polyline(pts, Color(0.25, 0.13, 0.05, shade), 2.0 + float(i % 2), true)
		y += 26.0 + float((i * 7) % 11)
		i += 1


func _draw_notebook() -> void:
	# Tapa y sombra
	draw_rect(Rect2(72.0, 40.0, 1124.0, 668.0), Color(0.0, 0.0, 0.0, 0.30))
	draw_rect(Rect2(60.0, 28.0, 1124.0, 668.0), COL_COVER)
	# Hojas sueltas de abajo (efecto de varias páginas)
	for k: int in range(3):
		draw_rect(Rect2(76.0 + float(k), 44.0 + float(k) * 2.0, 1094.0, 640.0), Color("#e2d6b8").darkened(0.04 * float(k)))
	# Hoja izquierda cuadriculada
	var left: Rect2 = Rect2(78.0, 42.0, 542.0, 636.0)
	draw_rect(left, COL_PAPER_L)
	var gx: float = left.position.x + 11.0
	while gx < left.end.x:
		draw_line(Vector2(gx, left.position.y), Vector2(gx, left.end.y), COL_GRID, 1.0)
		gx += 22.0
	var gy: float = left.position.y + 11.0
	while gy < left.end.y:
		draw_line(Vector2(left.position.x, gy), Vector2(left.end.x, gy), COL_GRID, 1.0)
		gy += 22.0
	# Hoja derecha rayada
	var right: Rect2 = Rect2(634.0, 42.0, 536.0, 636.0)
	draw_rect(right, COL_PAPER_R)
	var ry: float = right.position.y + 64.0
	while ry < right.end.y - 8.0:
		draw_line(Vector2(right.position.x, ry), Vector2(right.end.x, ry), COL_RULE, 1.0)
		ry += 26.0
	draw_line(Vector2(right.position.x + 56.0, right.position.y), Vector2(right.position.x + 56.0, right.end.y), COL_MARGIN, 2.0)
	# Sombra del lomo
	for s: int in range(10):
		var a: float = 0.16 * (1.0 - float(s) / 10.0)
		draw_line(Vector2(620.0 - float(s), 42.0), Vector2(620.0 - float(s), 678.0), Color(0.0, 0.0, 0.0, a), 1.0)
		draw_line(Vector2(634.0 + float(s), 42.0), Vector2(634.0 + float(s), 678.0), Color(0.0, 0.0, 0.0, a), 1.0)
	# Espiral
	var ring_y: float = 70.0
	while ring_y < 670.0:
		draw_circle(Vector2(612.0, ring_y + 3.0), 4.0, Color(0.15, 0.12, 0.1, 0.55))
		draw_circle(Vector2(642.0, ring_y + 3.0), 4.0, Color(0.15, 0.12, 0.1, 0.55))
		draw_line(Vector2(606.0, ring_y), Vector2(648.0, ring_y), Color("#5f6672"), 7.0, true)
		draw_line(Vector2(608.0, ring_y - 2.0), Vector2(646.0, ring_y - 2.0), Color("#c9ced6"), 2.0, true)
		ring_y += 40.0
	# Mancha de café en la hoja derecha
	draw_arc(Vector2(1080.0, 560.0), 52.0, 0.3, TAU - 0.6, 48, Color(0.55, 0.36, 0.16, 0.20), 7.0, true)
	draw_arc(Vector2(1084.0, 562.0), 46.0, 0.9, TAU - 0.2, 48, Color(0.55, 0.36, 0.16, 0.10), 3.0, true)


func _draw_props() -> void:
	# Ladrillitos de juguete (arriba a la derecha, sobre el escritorio)
	_draw_brick(Vector2(1206.0, 4.0), Color("#dc2626"), 18.0)
	_draw_brick(Vector2(1196.0, 60.0), Color("#2563eb"), -12.0)
	_draw_brick(Vector2(1222.0, 640.0), Color("#facc15"), 8.0)
	# Bolitas
	_draw_marble(Vector2(32.0, 660.0), Color("#38bdf8"), Color("#f97316"))
	_draw_marble(Vector2(1236.0, 150.0), Color("#22c55e"), Color("#ef4444"))
	_draw_marble(Vector2(40.0, 120.0), Color("#a855f7"), Color("#facc15"))
	# Lápiz apoyado sobre la hoja izquierda
	var a: Vector2 = Vector2(1010.0, 640.0)
	var b: Vector2 = Vector2(760.0, 590.0)
	var dir: Vector2 = (b - a).normalized()
	var n: Vector2 = Vector2(-dir.y, dir.x) * 9.0
	draw_colored_polygon(PackedVector2Array([a + n, b + n, b - n, a - n]), Color("#f2b632"))
	draw_line(a, b, Color("#d99a1e"), 3.0)
	draw_colored_polygon(PackedVector2Array([b + n, b - n, b + dir * 30.0]), Color("#e9c89a"))
	draw_colored_polygon(PackedVector2Array([b + dir * 20.0 + n * 0.35, b + dir * 20.0 - n * 0.35, b + dir * 30.0]), Color("#374151"))
	draw_colored_polygon(PackedVector2Array([a + n, a - n, a - n - dir * 18.0, a + n - dir * 18.0]), Color("#f472b6"))
	draw_colored_polygon(PackedVector2Array([a + n, a - n, a - n - dir * 6.0, a + n - dir * 6.0]), Color("#9ca3af"))


func _draw_brick(pos: Vector2, col: Color, deg: float) -> void:
	draw_set_transform(_origin() + pos, deg_to_rad(deg))
	draw_rect(Rect2(0.0, 10.0, 70.0, 36.0), col.darkened(0.25))
	draw_rect(Rect2(0.0, 8.0, 70.0, 32.0), col)
	for k: int in range(4):
		draw_circle(Vector2(10.0 + float(k) * 16.6, 8.0), 6.0, col.lightened(0.15))
	draw_set_transform(_origin())


func _draw_marble(pos: Vector2, col_a: Color, col_b: Color) -> void:
	draw_circle(pos + Vector2(3.0, 4.0), 15.0, Color(0.0, 0.0, 0.0, 0.25))
	draw_circle(pos, 15.0, col_a.darkened(0.15))
	draw_circle(pos + Vector2(-3.0, 2.0), 9.0, col_b)
	draw_circle(pos + Vector2(-5.0, -6.0), 4.0, Color(1.0, 1.0, 1.0, 0.7))
