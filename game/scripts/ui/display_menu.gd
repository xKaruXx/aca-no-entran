extends ColorRect
## El tamaño es de esta sesión. El volumen se guarda junto al idioma,
## separado de las partidas de cada jugador.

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
var settings_path := LocalizationManager.SETTINGS_PATH
var volume := HSlider.new()
var _audio_row := Panel.new()
var _speaker := Button.new()
var _percent: Label
var _unmuted := 100
var _last_preview := -100
var _tilted := {}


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
	_build_audio(hud)
	get_window().size_changed.connect(refresh)
	refresh()


func _build_audio(hud) -> void:
	sheet.add_child(_audio_row)
	_audio_row.size = Vector2(486,52)
	_audio_row.add_theme_stylebox_override("panel",NotebookTheme.make_card_box(Color("#bde4eb"),INK))
	_audio_row.add_child(_speaker)
	_speaker.flat = true
	_speaker.size = Vector2(46,46)
	_speaker.position = Vector2(4,3)
	_speaker.focus_mode = FOCUS_NONE
	_speaker.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_speaker.draw.connect(_draw_speaker)
	_speaker.pressed.connect(_toggle_mute)
	hud._menu_label(_audio_row,Rect2(52,0,102,52),20,INK,HORIZONTAL_ALIGNMENT_LEFT).text = "MENU_SFX_LEVEL"
	_percent = hud._menu_label(_audio_row,Rect2(399,0,75,52),20,INK,HORIZONTAL_ALIGNMENT_RIGHT)
	_audio_row.add_child(volume)
	volume.name = "Effects"
	volume.position = Vector2(152,5)
	volume.size = Vector2(248,42)
	volume.step = 5
	volume.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var rail := NotebookTheme.make_card_box(Color("#fffbec"),INK)
	rail.set_content_margin_all(6)
	volume.add_theme_stylebox_override("slider",rail)
	var fill := rail.duplicate() as StyleBoxFlat
	fill.bg_color = Color("#168874")
	volume.add_theme_stylebox_override("grabber_area",fill)
	volume.add_theme_stylebox_override("grabber_area_highlight",fill)
	volume.focus_entered.connect(_highlight_audio)
	volume.focus_exited.connect(_highlight_audio)
	set_process_input(false)
	_load_volume()
	volume.value_changed.connect(_volume_changed)


func _highlight_audio() -> void:
	set_process_input(volume.has_focus())
	_tilted.clear()
	var bg := Color("#ffe492") if volume.has_focus() else Color("#bde4eb")
	_audio_row.add_theme_stylebox_override("panel",NotebookTheme.make_card_box(bg,INK))


func _draw_speaker() -> void:
	_speaker.draw_colored_polygon(PackedVector2Array([
		Vector2(7,18),Vector2(13,18),Vector2(22,11),Vector2(22,35),Vector2(13,28),Vector2(7,28)
	]),INK)
	if volume.value == 0:
		_speaker.draw_line(Vector2(27,18),Vector2(37,28),Color("#ae3731"),3.,true)
		_speaker.draw_line(Vector2(37,18),Vector2(27,28),Color("#ae3731"),3.,true)
	else:
		for i in ceili(volume.value * .03):
			_speaker.draw_arc(Vector2(21,23),6.+i*5.,-.75,.75,16,INK,2.5,true)


func _toggle_mute() -> void:
	volume.value = 0 if volume.value else _unmuted


func _input(event: InputEvent) -> void:
	# El HUD captura las inclinaciones para mover el foco antes de la fase GUI.
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X:
		if absf(event.axis_value) < .32:
			_tilted.erase(event.device)
		elif absf(event.axis_value) >= .63:
			if not _tilted.has(event.device):
				_tilted[event.device] = true
				volume.value += signf(event.axis_value)*volume.step
	elif event.is_action_pressed("ui_left",true):
		volume.value -= volume.step
	elif event.is_action_pressed("ui_right",true):
		volume.value += volume.step
	elif event.is_action_pressed("ui_accept"):
		_toggle_mute()
	else:
		return
	get_viewport().set_input_as_handled()


func _load_volume() -> void:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	var saved = cfg.get_value("audio","sfx_percent",100)
	var previous = cfg.get_value("audio","sfx_unmuted",100)
	_unmuted = clampi(previous,5,100) if previous is int else 100
	volume.set_value_no_signal(saved if saved is int else 100)
	_apply_volume()


func _apply_volume() -> void:
	if volume.value > 0:
		_unmuted = int(volume.value)
	_percent.text = "%d%%" % int(volume.value)
	_speaker.tooltip_text = "MENU_SFX_MUTE" if volume.value else "MENU_SFX_UNMUTE"
	_speaker.queue_redraw()
	var bus := AudioServer.get_bus_index("SFX")
	if bus >= 0:
		AudioServer.set_bus_mute(bus,volume.value == 0)
		AudioServer.set_bus_volume_db(bus,linear_to_db(volume.ratio ** 2) if volume.value else -80.)


func _volume_changed(_value: float) -> void:
	_apply_volume()
	var cfg := ConfigFile.new()
	var err := cfg.load(settings_path)
	if err in [OK,ERR_FILE_NOT_FOUND]:
		cfg.set_value("audio","sfx_percent",int(volume.value))
		cfg.set_value("audio","sfx_unmuted",_unmuted)
		err = cfg.save(settings_path)
	if err != OK:
		push_warning("No se pudo guardar el volumen de efectos: "+error_string(err))
	var now := Time.get_ticks_msec()
	if is_visible_in_tree() and volume.value > 0 and now-_last_preview >= 100:
		_last_preview = now
		Sfx.ui("ui_tap")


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
	launcher.text = tr("MENU_SETTINGS")+" · "+(tr("MENU_FULLSCREEN") if _full() else _pixels(window.size))
	launcher.add_theme_font_size_override("font_size",14 if _full() else 16)
	if not visible:
		return
	volume.accessibility_name = tr("MENU_SFX_LEVEL")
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
	_audio_row.position = Vector2(24,152+54*ceili(row/3.) if row>0 else 114)
	sheet.size = Vector2(534,_audio_row.position.y+72)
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
