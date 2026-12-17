extends Control
## Se dibuja sobre el menú. La preparación empieza una sola vez al salir del cómic.
signal finished

const Glyph := preload("res://scripts/ui/control_glyph.gd")
const Family := preload("res://scripts/ui/family_farewell.gd")
const Stage := preload("res://scripts/ui/prologue_stage.gd")
const Story := preload("res://scripts/ui/prologue_story.gd")
const INK := Color("#101325")
const PAPER := Color("#fff7df")
const GOLD := Color("#ffbe45")
const HOURS := ["20:30","20:31","20:36","20:38","20:42","20:45"]
const SECONDS := [8.5,Story.Passenger.DEPART+5.5,4.8,5.5,Story.Passenger.END,5.0]
const CAST := [
	["PRO_MOM","PRO_DAD"], ["CHAR_MAXIMO","CHAR_CONSTANTINO"],
	["CHAR_CONSTANTINO","CHAR_TIIMO"], ["CHAR_MAXIMO","CHAR_CONSTANTINO"],
	["CHAR_MAXIMO","PRO_ROOKIE"], ["CHAR_MAXIMO","CHAR_CONSTANTINO"]
]
const COLORS := {"CHAR_MAXIMO":Color("#68dbbc"),"CHAR_CONSTANTINO":Color("#ff8565"),
	"PRO_MOM":Color("#ff9fb5"),"PRO_DAD":Color("#9ccfff"),"PRO_ROOKIE":Color("#b9adef")}

static var _paper_dots: ArrayMesh
var panel := 0
var elapsed := 0.0
var closed := false
var font := SystemFont.new()
var pad := false
var _street: Node
var stage: Stage
var _next: Story
var shade := GradientTexture2D.new()
var ending := false
var hours := HOURS
var durations := SECONDS
var speakers := CAST


static func prepare_resources() -> void:
	Story.Street.prepare_materials()
	for index in [2,3,5]:
		Story.Sound.prepare(index)
	for id in Stage.ACTORS:
		Stage.Face.new().prepare_dialogue(id,Stage.ACTORS[id])
	for id in ["ladron_novato_1","ladron_novato_2"]:
		Stage.Face.new().prepare_dialogue(id,Story.Street.CAST[id])
	_dots()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	font.font_names = PackedStringArray(["Bahnschrift","Segoe UI","Noto Sans"])
	font.font_weight = 700
	shade.fill = GradientTexture2D.FILL_RADIAL
	shade.fill_from = Vector2(.5,.46)
	shade.fill_to = Vector2(1.,1.)
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("#0a143400"),Color("#0a143400"),Color("#080c2d72")])
	shade.gradient.offsets = PackedFloat32Array([0.,.42,1.])
	pad = InputRouter.uses_pad(InputRouter.hint_player())
	_street = get_parent().get_parent().find_child("Neighborhood",true,false)
	if ending:
		hours = ["00:00","00:01","00:02"]
		durations = [4.2,5.8,6.8]
		speakers = [[],["PRO_MOM","PRO_DAD"],["CHAR_MAXIMO","CHAR_CONSTANTINO"]]
	_show_panel()


func _show_panel() -> void:
	if stage:
		stage.queue_free()
	if _next:
		# Avanzar manualmente también funciona durante la preparación.
		_next.finish_build()
		stage = _next
		_next = null
		stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	elif ending:
		stage = preload("res://scripts/ui/family_reunion.gd").new()
	else:
		stage = Family.new() if panel==0 else Story.new()
	if not stage.is_inside_tree():
		stage.panel = panel
		add_child(stage)
	if ending and is_instance_valid(_street):
		_street.comic_sound(1 if panel==0 else -1)
	elif panel > 0 and is_instance_valid(_street):
		_street.comic_sound(-1 if panel in [1,2] else panel)


func _process(delta: float) -> void:
	if closed:
		return
	# Mantener como máximo una viñeta futura, sin reproducir sus voces ni
	# avanzar su reloj. Al omitir el prólogo se libera junto con el cómic.
	if not ending and panel+1<hours.size() and elapsed>.55:
		if not _next:
			_next = Story.new()
			_next.panel = panel+1
			_next.preparing = true
			add_child(_next)
		elif _next.preparing:
			_next.prepare_step()
	delta = stage.dialogue_audio.advance(elapsed,delta)-elapsed
	if not ending and panel==1 and elapsed<Story.Passenger.DEPART and elapsed+delta>=Story.Passenger.DEPART and is_instance_valid(_street):
		_street.comic_sound(panel)
	if not ending and panel==2 and elapsed<Story.Room.CUT and elapsed+delta>=Story.Room.CUT and is_instance_valid(_street):
		_street.comic_sound(panel)
	elapsed += delta
	if elapsed >= durations[panel]:
		_advance()
		if closed:
			return
	stage.present(elapsed)
	queue_redraw()


func _advance() -> void:
	if panel == hours.size()-1:
		_finish()
		return
	elapsed = 0
	panel += 1
	_show_panel()


func _finish() -> void:
	if closed:
		return
	closed = true
	stage.dialogue_audio.stop()
	if ending and is_instance_valid(_street):
		_street.comic_sound(-1)
	set_process(false)
	# Dejar que el botón de avanzar se suelte antes de habilitar las interacciones.
	await get_tree().physics_frame
	await get_tree().physics_frame
	finished.emit()


func _scale_factor() -> float:
	return minf(size.x / 1280.0, size.y / 720.0)


func _input(event: InputEvent) -> void:
	var skip := false
	var advance := false
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if closed or not event.is_pressed() or event.is_echo() or elapsed < .18:
			return
		pad = event is InputEventJoypadButton
		if event is InputEventKey:
			skip = event.keycode == KEY_ESCAPE
			advance = event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]
		elif event is InputEventJoypadButton:
			skip = event.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]
			advance = event.button_index == JOY_BUTTON_A
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var pos: Vector2 = (event.position-size*.5)/_scale_factor()+Vector2(640,360)
			skip = Rect2(1020,634,233,75).has_point(pos)
			advance = true
		if skip:
			_finish()
		elif advance:
			_advance()


func _box(rect: Rect2, color: Color, radius: int, border := 4) -> void:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border)
	style.border_color = INK
	style.bg_color = color
	style.shadow_size = 2
	style.shadow_color = INK
	style.shadow_offset = Vector2(4,5)
	draw_style_box(style,rect)


func _text(at: Vector2, value: String, pixels: int, color: Color) -> void:
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)


func _speech(index: int) -> void:
	var t := clampf((elapsed-stage.cues[index])/.24,0,1)
	if t <= 0:
		return
	var who: String = speakers[panel][index]
	var y := 137.0 + index * 265.0 + 36.0 * pow(1.0-t,3)
	var color: Color = COLORS.get(who,GOLD)
	_box(Rect2(842,y,393,202),PAPER,37)
	var tail := PackedVector2Array([Vector2(844,y+82),Vector2(786,y+129),Vector2(846,y+117)])
	draw_colored_polygon(tail,PAPER)
	draw_polyline(tail,INK,4,true)
	var speaker := tr(who).to_upper()
	var width := font.get_string_size(speaker,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x + 40
	_box(Rect2(867,y-24,width,46),color,10,3)
	_text(Vector2(887,y+6),speaker,21,INK)
	var line := stage.lines[index]
	var px := 31 if panel == 5 and index == 1 else 26
	while font.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,336,px).y > 142 and px > 16:
		px -= 1
	var height := font.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,336,px).y
	draw_multiline_string(font,Vector2(872,y+114-height*.5+font.get_ascent(px)),line,HORIZONTAL_ALIGNMENT_LEFT,336,px,-1,INK)


# Una sola malla para la trama impresa de todas las viñetas. Las coordenadas
# locales del papel conservan el centrado y la escala al cambiar la ventana.
static func _dots() -> ArrayMesh:
	if _paper_dots:
		return _paper_dots
	var points := PackedVector2Array()
	var indices := PackedInt32Array()
	var rim := PackedVector2Array()
	for j in 12:
		rim.append(Vector2(2,0).rotated(TAU*j/12.))
	for x in range(0,1280,16):
		for y in range(0,720,16):
			if y < 105 or y > 613 or x < 50 or x > 802:
				var first := points.size()
				for offset in rim:
					points.append(Vector2(x,y)+offset)
				for j in range(1,rim.size()-1):
					indices.append(first)
					indices.append(first+j)
					indices.append(first+j+1)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	_paper_dots = ArrayMesh.new()
	_paper_dots.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return _paper_dots


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var k := _scale_factor()
	draw_set_transform(size*.5-Vector2(640,360)*k,0,Vector2.ONE*k)
	draw_rect(Rect2(0,0,1280,720),Color("#1c223b"))
	draw_mesh(_dots(),null,Transform2D.IDENTITY,Color("#303958"))
	_box(Rect2(39,26,311,57),GOLD,6)
	_text(Vector2(64,64),tr("EPI_DAY" if ending else "PRO_FRIDAY").to_upper()+"    /    "+hours[panel],27,INK)
	_text(Vector2(860,67),tr("GAME_TITLE").to_upper(),33,PAPER)
	var wide := stage is Story and (stage as Story).panoramic(elapsed)
	if ending:
		wide = panel==0
	var frame := Rect2(50,109,1180 if wide else 747,499)
	_box(frame.grow(13),PAPER,8)
	var night := 1. if panel in [3,4] else 0.
	if panel == 2 and not ending:
		night = smoothstep(Story.Room.CUT-.02,Story.Room.CUT+.05,elapsed)
	var tint := Color("#aacbff") if panel==2 else Color("#d4e6ff")
	draw_texture_rect(stage.get_texture(),frame,false,Color.WHITE.lerp(tint,night))
	draw_texture_rect(shade,frame,false,Color(1.,1.,1.,.63+night*.37))
	if not wide:
		_speech(0)
		_speech(1)
	var span := 480./hours.size()
	for i in hours.size():
		var rect := Rect2(45+i*span,666,span-10.,9)
		draw_rect(rect,Color("#515e7f"))
		rect.size.x *= 1.0 if i < panel else (minf(1.0,elapsed/durations[panel]) if i == panel else 0.0)
		draw_rect(rect,GOLD)
	_text(Vector2(549,679),"%02d / %02d" % [panel+1,hours.size()],23,PAPER)
	_box(Rect2(747,643,254,52),GOLD,12,3)
	_box(Rect2(1024,643,209,52),PAPER,12,3)
	Glyph.paint(self,Vector2(796,669),"A" if pad else "Enter",32.)
	Glyph.paint(self,Vector2(1069,669),"B" if pad else "Esc",32.)
	_text(Vector2(838,677),tr("PRO_NEXT"),22,INK)
	_text(Vector2(1104,677),tr("PRO_SKIP"),22,INK)
