extends ColorRect
## El índice del archivo sólo cambia al aceptar. Explorar o volver nunca guarda.
signal picked(slot: int)
signal replace_requested(slot: int)
signal dismissed

const Glyph := preload("res://scripts/ui/control_glyph.gd")
const INK := Color("#332737")
const PALETTE := [Color("#6cc8bb"),Color("#ff907b"),Color("#f3bc51"),Color("#9ba8ed")]
var rows: Array[Button] = []
var pages: Array[Dictionary] = []
var cursor := 0
var sheet: Control
var font: Font
var reset: Button
var caption: Label
var back: Button
var title: Label
var pad := false


func build(face: Font) -> void:
	font = face
	name = "Partidas"
	color = Color("#131125bb")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet = Control.new()
	add_child(sheet)
	sheet.size = Vector2(732,554)
	sheet.pivot_offset = sheet.size*.5
	sheet.set_anchors_and_offsets_preset(PRESET_CENTER,PRESET_MODE_KEEP_SIZE)
	sheet.draw.connect(_draw_paper)
	resized.connect(_layout)
	title = _label(sheet,Rect2(100,13,532,59),34)
	back = _button(Rect2(648,12,55,53))
	back.text = "×"
	back.add_theme_font_size_override("font_size",33)
	back.focus_mode = FOCUS_NONE
	back.pressed.connect(func(): dismissed.emit())
	for i in GameState.SLOT_COUNT:
		var row := _button(Rect2(40,86+i*94,652,82))
		row.name = "Slot%d"%(i+1)
		rows.append(row)
		row.draw.connect(_draw_entry.bind(i))
		row.focus_entered.connect(_select.bind(i))
		row.pressed.connect(func(): picked.emit(i+1))
	for i in rows.size():
		var row := rows[i]
		row.focus_neighbor_top = row.get_path_to(rows[posmod(i-1,rows.size())])
		row.focus_neighbor_bottom = row.get_path_to(rows[(i+1)%rows.size()])
	reset = _button(Rect2(153,472,426,55))
	reset.focus_mode = FOCUS_NONE
	reset.pressed.connect(_replace)
	caption = _label(reset,Rect2(0,0,426,55),19)
	Glyph.attach(caption,22)
	hide()


func _button(rect: Rect2) -> Button:
	var button := Button.new()
	sheet.add_child(button)
	button.position = rect.position
	button.size = rect.size
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color",INK)
	button.add_theme_color_override("font_hover_color",Color("#b5342f"))
	for key in ["normal","pressed","hover","focus","disabled","hover_pressed"]:
		button.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	return button


func _label(parent: Control, rect: Rect2, size_px: int) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",size_px)
	label.add_theme_color_override("font_color",INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _layout() -> void:
	sheet.scale = Vector2.ONE*minf(1.,minf(size.x/765.,size.y/652.))


func open(use_pad: bool) -> void:
	title.text = tr("SLOTS_TITLE").to_upper()
	back.accessibility_name = tr("CTRL_BACK")
	pages.clear()
	for i in rows.size():
		var detail := GameState.slot_summary(i+1)
		pages.append(detail)
		rows[i].accessibility_name = "%d. "%(i+1)+_headline(detail)
		rows[i].queue_redraw()
	show()
	_layout()
	pad = use_pad
	focus_slot(GameState.active_slot-1)


func focus_slot(i: int) -> void:
	_select(i)
	rows[i].grab_focus()


func _select(i: int) -> void:
	cursor = i
	for row in rows:
		row.queue_redraw()
	var detail := pages[i]
	reset.visible = detail.occupied and detail.valid
	if reset.visible:
		reset.accessibility_name = tr("SLOT_RESET")%(i+1)
		caption.text = "[%s]  "%("X" if pad else "R")+reset.accessibility_name


func _replace() -> void:
	if reset.visible:
		replace_requested.emit(cursor+1)


func shortcut(event: InputEvent, use_pad: bool) -> bool:
	if pad!=use_pad:
		pad = use_pad
		_select(cursor)
	if (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X) or (event is InputEventKey and event.keycode==KEY_R):
		_replace()
		return true
	return false


func _draw_paper() -> void:
	sheet.draw_rect(Rect2(7,9,732,554),Color("#10092184"))
	sheet.draw_rect(Rect2(0,0,732,554),Color("#fff3d0"))
	sheet.draw_rect(Rect2(0,0,732,554),INK,false,4.)
	for n in 18:
		sheet.draw_line(Vector2(2,57+27*n),Vector2(730,57+27*n),Color("#88a5a450"),1.)
	sheet.draw_line(Vector2(28,2),Vector2(28,552),Color("#de716b9e"),1.6)
	for i in 8:
		sheet.draw_circle(Vector2(13,34+i*69),5.5,Color("#695751"))
	sheet.draw_line(Vector2(229,67),Vector2(504,64),Color("#ac4031"),3.,true)
	sheet.draw_line(Vector2(253,71),Vector2(484,67),Color("#ac4031"),1.6,true)


func _headline(data: Dictionary) -> String:
	if not data.valid:
		return tr("SLOT_UNAVAILABLE")
	if not data.occupied:
		return tr("MENU_NEW_GAME")
	return tr("MENU_ACT_%d"%data.act)


func _draw_entry(i: int) -> void:
	if pages.size()!=rows.size():
		return
	var row := rows[i]
	var data := pages[i]
	var focused := cursor==i or row.is_hovered()
	var r := Rect2(Vector2.ZERO,row.size)
	var color: Color = PALETTE[i]
	row.draw_rect(Rect2(3,4,r.size.x,r.size.y),Color("#533e362a"))
	row.draw_rect(r,Color("#fff0ac") if focused else Color("#fffbeb"))
	row.draw_rect(Rect2(0,0,66,r.size.y),color)
	row.draw_rect(r,INK if focused else Color("#967753"),false,3. if focused else 1.5)
	row.draw_string(font,Vector2(0,52),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,66,28,INK)
	row.draw_string(font,Vector2(85,34),_headline(data),HORIZONTAL_ALIGNMENT_LEFT,374,21,INK)
	var detail := tr("SLOT_EMPTY") if data.valid else tr("MENU_KEEP_SAVE")
	if data.valid and data.occupied:
		var diff := ConfigLoader.get_difficulty(data.difficulty)
		detail = tr(diff.label_key)+"    ·    %d EXP"%data.xp
		row.draw_string(font,Vector2(460,62),data.date,HORIZONTAL_ALIGNMENT_RIGHT,172,15,Color("#675449"))
		for n in 6:
			var at := Vector2(493+n*23,26)
			row.draw_circle(at,7.,INK)
			row.draw_circle(at,5.5,color if n<data.act else Color("#f8f0d6"))
	row.draw_string(font,Vector2(85,62),detail,HORIZONTAL_ALIGNMENT_LEFT,370,16,Color("#644533"))
	if i+1==GameState.active_slot:
		row.draw_colored_polygon(PackedVector2Array([Vector2(-19,26),Vector2(-2,41),Vector2(-19,56)]),Color("#bf382c"))
