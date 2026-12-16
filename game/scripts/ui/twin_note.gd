extends Control
## Una hoja de crayón en la mitad del jugador al que le toca actuar.
const Glyph := preload("res://scripts/ui/control_glyph.gd")
const Request := preload("res://scripts/core/twin_request.gd")
const Lift := preload("res://scripts/world/team_lift.gd")
const GOLD := Color("#ffce72")
var sheet := preload("res://scripts/ui/twin_doodle.gd").new()
var title: Label
var prompt: Label
var countdown: Label
var time_left := 0.
var accent := GOLD
var sketch := ""
var intro := 0.
var request: Request


func _ready() -> void:
	name = "TwinNote"
	mouse_filter = MOUSE_FILTER_IGNORE
	title = get_parent()._label("",14,Color("#ffde8c"),1)
	prompt = get_parent()._label("",15,Color.WHITE,1)
	countdown = get_parent()._label("",15,GOLD,1)
	countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	countdown.size = Vector2(44,22)
	countdown.hide()
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	sheet.position = Vector2(9,10)
	sheet.rotation = -.067
	add_child(sheet)
	add_child(title)
	add_child(prompt)
	add_child(countdown)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Glyph.attach(prompt,20)
	EventBus.phase_changed.connect(func(phase: String):
		if phase == GameState.PHASE_PREP: intro = 8.)
	hide()


func _process(delta: float) -> void:
	if not is_instance_valid(request):
		request = get_tree().get_first_node_in_group("twin_request")
	if not is_instance_valid(request) or not request.enabled() or get_parent()._map_open or (not InputRouter.tiimo_owner.is_empty() and request.step==Request.Step.IDLE):
		_dismiss()
		return
	intro = maxf(0.,intro-delta)
	# El aviso inicial de reunirse tampoco corresponde mientras ya trepan.
	if request.maxi._busy_item is Lift or request.tino._busy_item is Lift:
		_dismiss()
		return
	var coop := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	var searching := request.step in [Request.Step.SEARCH,Request.Step.RETURN]
	var shelf := request.lift if request.step in [Request.Step.IDLE,Request.Step.DONE] else null
	var who := "constantino" if searching else "maximo"
	if is_instance_valid(shelf):
		who = request.lift_actor.character_id
	var right := coop and who=="constantino"
	var key := "[" + InputRouter.key_hint(who,"T","9",tr("DPAD_LEFT")) + "] "
	var headline := ""
	var detail := ""
	var drawing := ""
	var fraction := 1.
	var invited := false
	match request.step:
		Request.Step.IDLE, Request.Step.DONE:
			if is_instance_valid(shelf):
				if not shelf.caller:
					detail = key + tr("LIFT_TRY")
				elif coop:
					invited = true
					headline = "P%d  ·  %s" % [2 if right else 1,tr("CHAR_"+who.to_upper())]
					detail = key + tr("LIFT_JOIN") if request.lift_ready else tr("LIFT_KITCHEN" if shelf.clock else "LIFT_GARAGE")
				elif InputRouter.partner_mode==InputRouter.PARTNER_STAY:
					detail = tr("LIFT_FOLLOW")
				else:
					detail = tr("LIFT_WAIT")
			elif request.step==Request.Step.DONE and request.message_time>0.:
				if request.earned > 0: headline = tr("TWINS_WIN") % request.earned
				detail = tr("TWINS_PARTS" if request.delivered==1 else "TWINS_EXTRA")
			elif request.message_time > 0.:
				detail = tr(request.message)
			elif request.delivered<2 and request.together and request.maxi.is_controlled and (GameState.phase == GameState.PHASE_PREP or request.maxi.is_sneaking):
				detail = key + tr("TWINS_SHARE" if request.delivered==0 else "TWINS_AGAIN")
			elif request.delivered==0 and intro > 0. and not request.together:
				detail = tr("TWINS_JOIN")
		Request.Step.DRAWING:
			headline = tr("TWINS_SKETCH")
			var clue := "TWINS_CELLS" if request.material=="pilas" else "TRAP_"+request.material.to_upper()
			detail = tr(clue) if coop else tr("TWINS_STAY")
			drawing = request.material
			fraction = 1.-smoothstep(.5,Request.DRAW_TIME,request.maxi._channel_timer)
		Request.Step.SEARCH, Request.Step.RETURN:
			drawing = request.material
			headline = "%s    %02d s" % ["P2" if coop else "Constantino",ceili(request.seconds)]
			if request.message_time > 0.:
				detail = tr(request.message).replace(" / ","\n")
			elif not request.tino.is_controlled:
				detail = ("[LB] " if InputRouter.uses_pad(who) else "[Tab] ") + tr("TWINS_SWITCH")
			elif request.step == Request.Step.RETURN:
				detail = key + tr("TWINS_GIVE") if request.together else tr("TWINS_RETURN")
			else:
				detail = key + tr("TWINS_TAKE") if request.nearby else tr("TWINS_SEARCH")
	if detail.is_empty():
		_dismiss()
		return
	show()
	var w := 254 if drawing else (236 if invited else 216)
	var h := 82 if drawing else (68 if invited else (62 if headline else 45))
	var x := 89 if drawing else 13
	countdown.visible = invited
	if invited:
		# Usar el reloj de la repisa. Pausa, distancia y cambio de mando
		# no deben crear otro plazo ni trasladar el aviso al que invitó.
		accent = get_parent().PLAYER_COLORS[int(right)]
		time_left = shelf.wait_time / Lift.INVITE_TIME
		countdown.text = "%d s" % ceili(shelf.wait_time)
		countdown.position = Vector2(w-56,5)
		countdown.add_theme_color_override("font_color",Color("#ff9179") if shelf.wait_time<=2. else GOLD)
		queue_redraw()
	else:
		accent = GOLD
	position = Vector2(get_parent().size.x-12-w if right else 12,236)
	title.position = Vector2(x,10 if drawing else 6)
	title.text = headline
	var title_color := Color("#ff9179") if searching and request.seconds < 11. else Color("#ffde8c")
	title.add_theme_color_override("font_color",accent if invited else title_color)
	prompt.position = Vector2(x,30 if drawing else 26 if headline else 0)
	prompt.size = Vector2(w-x-7,h-prompt.position.y-(7 if invited else 2))
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.text = detail
	sketch = drawing
	sheet.render(sketch,fraction)
	if size != Vector2(w,h):
		size = Vector2(w,h)
		queue_redraw()


func _dismiss() -> void:
	hide()
	countdown.hide()


func _draw() -> void:
	Glyph.tile(self,Rect2(0,2,size.x,size.y),Color("#081526bd"),10)
	Glyph.tile(self,Rect2(Vector2.ZERO,size),Color("#182b46ee"),10)
	draw_line(Vector2(2,10),Vector2(2,size.y-10),accent,3.)
	if countdown.visible:
		var start := Vector2(13,size.y-5)
		var end := Vector2(size.x-12,start.y)
		draw_line(start,end,Color("#081526"),3.)
		draw_line(start,start.lerp(end,time_left),accent,3.)
