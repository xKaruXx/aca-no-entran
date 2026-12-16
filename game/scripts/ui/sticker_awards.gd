extends Control
## Sólo una tarjeta breve durante la defensa. Al terminar, el informe
## reúne las figuritas del acto, incluso las obtenidas al limpiar.
const Sticker := preload("res://scripts/ui/album_stickers.gd")
var _art := Sticker.new()
var _title: Label
var _queue: Array[String] = []
var _left := 0.
var _row := HBoxContainer.new()
var _summary := Label.new()
var _shown: Array[String] = []


func build(hud, results: VBoxContainer) -> void:
	name = "NewSticker"
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)
	size = Vector2(292,54)
	set_anchors_preset(PRESET_CENTER_TOP)
	offset_left = -146
	offset_right = 146
	offset_top = 94
	offset_bottom = 148
	var paper := Panel.new()
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	paper.position = Vector2(25,0)
	paper.size = Vector2(266,54)
	paper.add_theme_stylebox_override("panel",NotebookTheme.make_card_box(Color("#fff4d4"),Color("#ce8a36")))
	add_child(paper)
	add_child(_art)
	_art.position = Vector2(-4,-7)
	_art.size = Vector2(68,68)
	_art.rotation_degrees = -5
	var heading: Label = hud._menu_label(self,Rect2(68,3,212,21),14,Color("#1b674c"),HORIZONTAL_ALIGNMENT_LEFT)
	heading.text = "ALBUM_NEW"
	_title = hud._menu_label(self,Rect2(68,21,212,28),17,NotebookTheme.COLOR_INK,HORIZONTAL_ALIGNMENT_LEFT)
	GameState.album.unlocked.connect(_add)
	EventBus.phase_changed.connect(_phase)
	_row.name = "ActStickers"
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_summary.add_theme_color_override("font_color",Color("#1b674c"))
	_summary.add_theme_font_override("font",hud._menu_font)
	_summary.add_theme_font_size_override("font_size",16)
	_row.add_child(_summary)
	results.add_child(_row)
	_row.hide()


func _add(id: String) -> void:
	if GameState.phase in [GameState.PHASE_PREP,GameState.PHASE_SIEGE]:
		_queue.append(id)
		set_process(true)


func _phase(phase: String) -> void:
	if phase == GameState.PHASE_SIEGE:
		return
	_queue.clear()
	_left = 0.
	hide()
	set_process(false)


func _process(dt: float) -> void:
	if GameState.is_notebook_open or GameState.in_prologue:
		hide()
		return
	if _left <= 0.:
		if _queue.is_empty():
			hide()
			set_process(false)
			return
		var id: String = _queue.pop_front()
		_art.setup(id,true)
		_title.text = tr("ALBUM_"+id.to_upper())
		var px := 17
		while px>12 and _title.get_theme_font("font").get_string_size(_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>210:
			px -= 1
		_title.add_theme_font_size_override("font_size",px)
		_left = 2.7
	show()
	_left -= dt
	modulate.a = smoothstep(0.,.16,2.7-_left)*smoothstep(0.,.38,_left)


func refresh_results() -> void:
	var ids := GameState.album.recent()
	_row.visible = not ids.is_empty()
	if ids.is_empty():
		return
	_summary.text = tr("ALBUM_REWARDS")+"   "
	if ids == _shown:
		return
	_shown = ids
	for child in _row.get_children():
		if child != _summary:
			_row.remove_child(child)
			child.queue_free()
	for id in ids:
		var art := Sticker.new()
		art.custom_minimum_size = Vector2(42,42)
		art.setup(id,true)
		art.accessibility_name = "ALBUM_"+id.to_upper()
		_row.add_child(art)
