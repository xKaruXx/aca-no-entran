extends Control
## Viñeta entre el informe y los botones. La partida nunca espera al diálogo.
const INK := Color("#101325")
const PAPER := Color("#fff7df")
const FRAME := Vector2(612,196)


class Stage extends "res://scripts/ui/prologue_stage.gd":
	var thief: String
	var twin: String
	var speakers: Array[String]
	var poses: Dictionary[String,HumanoidOverlayModifier] = {}
	var duration: float


	func line_key(index: int) -> String:
		return "INTER_%d_%s" % [panel,"A" if index==0 else "B"]


	func translate_lines() -> void:
		var reply: float = [0.,2.61,1.89,1.94,2.42,1.73][panel]
		duration = reply + 2.68
		_dialogue(Vector2(.13,reply),Vector2(reply-.25,duration-.47))


	func build() -> void:
		# El reparto de cada ola suma un intruso al final de la anterior.
		var cfg := ConfigLoader.get_enemy_config(GameState.plan.roster[panel+1])
		var path: String = cfg.model_variants[0].model_scene_path
		thief = path.get_file().get_basename()
		twin = "constantino" if panel%2 else "maximo"
		speakers = [cfg.display_name_key,"CHAR_"+twin.to_upper()]
		translate_lines()
		size = Vector2i(1224,392)
		transparent_bg = true
		render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		lens.projection = Camera3D.PROJECTION_ORTHOGONAL
		lens.size = .49
		lens.position = Vector3(0.,.758,2.)
		_sun(Vector3(-27,-33,0),Color("#ffe5c9"),1.36,false)
		_sun(Vector3(-18,151,0),Color("#a4cfff"),1.85,false)
		# Cada retrato se encuadra desde los ojos, incluido el sombrero del Jefe.
		var zoom: float = [0.,1.08,1.17,1.23,1.19,1.12][panel]
		var lift := .87*(1.-zoom) + (.04 if panel==5 else 0.)
		_cast(thief,Vector3(-.59,lift,0),zoom,.25,"familia/Idle_Talking",load(path))
		_cast(twin,Vector3(.59,0,0),1.,-.29)
		for id in actors:
			var sk := actors[id].find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
			var pose := HumanoidOverlayModifier.new()
			sk.add_child(pose)
			pose.setup_from_skeleton(sk)
			poses[id] = pose


	func present(t: float) -> void:
		var dt := t-last
		if last<cues.y-.19 and t>=cues.y-.19:
			players[thief].play("familia/Idle",.32)
			players[twin].play("familia/Idle_Talking",.28)
		for player in players.values():
			player.advance(dt)
		var answer := smoothstep(cues.y-.26,cues.y+.15,t)
		var beat := smoothstep(.14,.49,t)*(1.-smoothstep(cues.y-.65,cues.y-.16,t))
		var nod := smoothstep(.06,.29,t-cues.y)*(1.-smoothstep(.29,.55,t-cues.y))
		var burglar := poses[thief]
		var kid := poses[twin]
		burglar.head_yaw = -.13*answer
		burglar.head_pitch = -.15*beat-.05*answer
		kid.head_pitch = -.10+.16*nod
		kid.head_roll = -.09*(1.-answer)
		faces[thief].gaze_target = Vector2(.37+.29*answer,-.12)
		faces[twin].gaze_target = Vector2(-.56+.21*answer,.12)
		match panel:
			1: # El del Salame se hace el distraído.
				burglar.shoulder_lift = .25*beat
				burglar.head_roll = -.18*beat
			2: # El Grandote saca pecho.
				burglar.chest_lift = -.12*beat
			3: # La mirada descubre el balcón antes de la advertencia.
				faces[twin].gaze_target.y += .63*answer
				kid.head_pitch -= .23*answer
			4: # Máximo repasa las dos entradas.
				var second := smoothstep(.73,1.04,t-cues.y)
				faces[twin].gaze_target = Vector2(-.52+.98*second,-.55*answer)
				kid.head_yaw = .14*answer-.28*second
			5: # El Jefe da la señal.
				burglar.beckon = beat
		_say(thief,t,dt,0,Vector3(.27*answer,0.,.38*beat),.23*(1.-answer))
		_say(twin,t,dt,1,Vector3(.22*beat,0.,.14*answer),.53*answer)
		last = t


var stage: Stage
var font := SystemFont.new()
var bubble := NotebookTheme.make_card_box(PAPER,INK)


func _ready() -> void:
	name = "ActInterlude"
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = FRAME
	font.font_names = PackedStringArray(["Bahnschrift","Segoe UI","Noto Sans"])
	font.font_weight = 700
	bubble.set_corner_radius_all(17)
	bubble.shadow_offset = Vector2(2,3)
	bubble.shadow_color = INK
	bubble.shadow_size = 1
	hide()
	set_process(false)


func show_act(act: int) -> void:
	if stage and stage.panel==act:
		return
	if stage:
		stage.queue_free()
		stage = null
	visible = act>0
	set_process(visible)
	if visible:
		stage = Stage.new()
		stage.panel = act
		add_child(stage)
		queue_redraw()


func _notification(what: int) -> void:
	if what==NOTIFICATION_TRANSLATION_CHANGED and stage:
		stage.translate_lines()
		queue_redraw()


func _process(delta: float) -> void:
	var paused := not is_visible_in_tree() or GameState.is_notebook_open
	stage.dialogue_audio.stream_paused = paused
	if paused:
		return
	delta = stage.dialogue_audio.advance(stage.last,delta)-stage.last
	# La textura se actualiza sola. Sólo cambian los dibujos al entrar cada globo.
	for cue in [stage.cues.x,stage.cues.y]:
		if stage.last+delta>=cue and stage.last<cue+.20:
			queue_redraw()
	stage.present(minf(stage.last+delta,stage.duration))
	if stage.last>=stage.duration:
		stage.render_target_update_mode = SubViewport.UPDATE_ONCE
		set_process(false)


func _bubble_rect(index: int) -> Rect2:
	# Dar lugar a la mano del Jefe al llamar a los demás.
	var inset := 52 if stage.panel==5 and index==0 else 0
	return Rect2(142+inset if index==0 else 159,37+77*index,311-inset,69)


func _line_size(line: String, width: float) -> int:
	var px := 18
	while px>13 and font.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_CENTER,width,px).y>43:
		px -= 1
	return px


func _speech(index: int) -> void:
	var reveal := smoothstep(0.,.20,stage.last-stage.cues[index])
	if reveal<=0.:
		return
	var left := index==0
	var rect := _bubble_rect(index)
	rect.position.y += 8.*(1.-reveal)
	draw_style_box(bubble,rect)
	var side := Vector2(rect.position.x if left else rect.end.x,rect.get_center().y)
	var dx := 1. if left else -1.
	var tail := PackedVector2Array([side+Vector2(dx,-9),side+Vector2(-dx*20,dx*17),side+Vector2(dx,9)])
	draw_colored_polygon(tail,PAPER)
	draw_polyline(tail,INK,2.,true)
	var line := stage.lines[index]
	var width := rect.size.x-26
	var px := _line_size(line,width)
	var height := font.get_multiline_string_size(line,HORIZONTAL_ALIGNMENT_CENTER,width,px).y
	var start := rect.position+Vector2(13,roundf(38.-height*.5))
	draw_string(font,start,tr(stage.speakers[index]).to_upper(),HORIZONTAL_ALIGNMENT_CENTER,width,14,
			Color("#62377c") if left else Color("#005c62"))
	draw_multiline_string(font,start+Vector2(0,21),line,HORIZONTAL_ALIGNMENT_CENTER,width,px,-1,INK)


func _draw() -> void:
	if not stage:
		return
	var rect := Rect2(Vector2.ZERO,FRAME)
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	draw_set_transform((size-FRAME)*.5)
	draw_rect(rect,Color("#684786"))
	draw_colored_polygon(PackedVector2Array([Vector2(340,0),Vector2(612,0),FRAME,Vector2(272,196)]),
			Color("#247874") if stage.twin=="maximo" else Color("#b14b42"))
	draw_line(Vector2(340,0),Vector2(272,196),INK,6.,true)
	for y in range(5,196,11):
		for x in range(5,612,11):
			draw_circle(Vector2(x,y),1.8,Color(1,1,1,.13))
	draw_texture_rect(stage.get_texture(),rect,false)
	draw_rect(rect,INK,false,4.)
	var title := tr("MENU_ACT_%d"%(stage.panel+1)).to_upper()
	var width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	draw_rect(Rect2((612-width)*.5-15,0,width+30,30),INK)
	draw_string(font,Vector2((612-width)*.5,21),title,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#ffcf68"))
	_speech(0)
	_speech(1)
