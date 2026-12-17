extends ColorRect
## La elección es de esta sesión. No modificar el tamaño que pidió el lanzador
## al iniciar Godot, ni escribir en los perfiles de las partidas.

const PRESETS := [
	Vector2i(960,540), Vector2i(1024,768), Vector2i(1280,720),
	Vector2i(1280,800), Vector2i(1366,768), Vector2i(1600,900),
	Vector2i(1680,1050), Vector2i(1920,1080), Vector2i(1920,1200),
	Vector2i(2560,1080), Vector2i(2560,1440), Vector2i(2560,1600),
	Vector2i(3440,1440), Vector2i(3840,2160),
]
const INK := NotebookTheme.COLOR_INK
var launcher: Button
var sheet := Panel.new()
var fullscreen: Button
var heading: Label
var sizes: Array[Button] = []
var _last_window := Vector2i(1280,720)


func build(hud, button: Button) -> void:
	launcher = button
	NotebookTheme.style_button(launcher,Color("#bde4eb"),Color("#456268"))
	launcher.draw.connect(_draw_monitor)
	launcher.pressed.connect(open)
	name = "DisplayMenu"
	color = Color("#131125bb")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	sheet.add_theme_stylebox_override("panel",NotebookTheme.make_paper_box(INK))
	add_child(sheet)
	var back: Button = hud._menu_button(sheet,"Close",Rect2(480,8,44,41),0.,29)
	back.text = "×"
	back.focus_mode = FOCUS_NONE
	back.pressed.connect(close)
	fullscreen = hud._menu_button(sheet,"Fullscreen",Rect2(24,55,486,46),0.,20)
	fullscreen.pressed.connect(_select.bind(Vector2i.ZERO))
	heading = hud._menu_label(sheet,Rect2(48,110,438,39),21,INK,HORIZONTAL_ALIGNMENT_CENTER)
	for preset: Vector2i in PRESETS:
		var item: Button = hud._menu_button(sheet,"Window"+str(preset.x)+"x"+str(preset.y),Rect2(0,0,154,41),0.,17)
		item.text = _pixels(preset)
		item.pressed.connect(_select.bind(preset))
		sizes.append(item)
	hud._menu_label(sheet,Rect2(52,8,430,42),25,INK,HORIZONTAL_ALIGNMENT_CENTER).text = "MENU_DISPLAY"
	var key: Label = hud._menu_label(fullscreen,Rect2(421,0,56,46),15,INK,HORIZONTAL_ALIGNMENT_CENTER)
	key.text = "[F11]"
	preload("res://scripts/ui/control_glyph.gd").attach(key,25)
	get_window().size_changed.connect(refresh)
	refresh()


func _draw_monitor() -> void:
	launcher.draw_rect(Rect2(17,10,23,15),INK,false,2.,true)
	launcher.draw_line(Vector2(28,25),Vector2(28,30),INK,2.,true)
	launcher.draw_line(Vector2(21,30),Vector2(36,30),INK,2.,true)
	launcher.draw_polyline(PackedVector2Array([Vector2(262,15),Vector2(268,21),Vector2(262,27)]),INK,2.,true)


func _pixels(dims: Vector2i) -> String:
	return "%d × %d"%[dims.x,dims.y]


func _full() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]


func _available() -> Rect2i:
	# El área útil excluye la barra de tareas. Descontar también el marco.
	var w := get_window()
	var work := DisplayServer.screen_get_usable_rect(w.current_screen)
	if work.size == Vector2i.ZERO:
		return Rect2i(Vector2i.ZERO,w.size)
	if w.mode == Window.MODE_WINDOWED:
		work.position += w.position-w.get_position_with_decorations()
		work.size -= w.get_size_with_decorations()-w.size
	else:
		work.size -= Vector2i(24,48)
	return work


func refresh() -> void:
	var window := get_window()
	launcher.text = tr("MENU_FULLSCREEN") if _full() else tr("MENU_DISPLAY")+" · "+_pixels(window.size)
	if not visible:
		return
	sheet.get_node("Close").accessibility_name = tr("CTRL_BACK")
	var native := DisplayServer.screen_get_size(window.current_screen)
	fullscreen.text = tr("MENU_FULLSCREEN")+"    "+_pixels(native if native.x>0 else window.size)
	NotebookTheme.style_button(fullscreen,Color("#9fe2bf") if _full() else Color("#bde4eb"),INK)
	heading.text = tr("MENU_WINDOW")
	var limit := _available().size
	var row := 0
	for i in sizes.size():
		var item := sizes[i]
		var dims: Vector2i = PRESETS[i]
		item.visible = dims.x<=limit.x and dims.y<=limit.y
		if item.visible:
			item.position = Vector2(24+166*(row%3),152+54*floori(row/3.))
			NotebookTheme.style_button(item,Color("#9fe2bf") if not _full() and window.size==dims else Color("#fffbec"),INK)
			row += 1
	heading.visible = row>0
	sheet.size = Vector2(534,152+54*ceili(row/3.)+11 if row>0 else 123)
	sheet.set_anchors_and_offsets_preset(PRESET_CENTER,PRESET_MODE_KEEP_SIZE)


func open() -> void:
	launcher.get_parent().focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	show()
	refresh()
	focus_selected()


func focus_selected() -> void:
	var index := PRESETS.find(get_window().size)
	if not _full() and index>=0 and sizes[index].visible:
		sizes[index].grab_focus()
	else:
		fullscreen.grab_focus()


func close() -> void:
	hide()
	launcher.get_parent().focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	launcher.grab_focus()


func toggle_fullscreen() -> void:
	_select(_last_window if _full() else Vector2i.ZERO)


func _select(dims: Vector2i) -> void:
	if visible:
		close()
	var window := get_window()
	if dims == Vector2i.ZERO:
		if window.mode==Window.MODE_WINDOWED:
			_last_window = window.size
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		var area := _available()
		window.size = dims.min(area.size)
		window.position = area.position + Vector2i((Vector2(area.size-window.size)*.5).round())
	refresh()
