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
var dog: TiimoDog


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
	if request.step==Request.Step.HANDOFF or request.maxi._busy_item is Lift or request.tino._busy_item is Lift or get_tree().has_group("rc_driven"):
		_dismiss()
		return
	var coop := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	var shelf := request.lift if request.step in [Request.Step.IDLE,Request.Step.DONE] else null
	# Una sola hoja. Respetar el dibujo y la invitación de la repisa en curso.
	if request.step!=Request.Step.DRAWING and not (is_instance_valid(shelf) and shelf.caller) and _team_notice(coop):
		return
	# En un rescate no pedir que cambien al cautivo ni que se junten a dibujar.
	if request.maxi.is_captured or request.tino.is_captured:
		_dismiss()
		return
	var searching := request.step in [Request.Step.SEARCH,Request.Step.RETURN]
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
			headline = "%s    %02d s" % ["P2" if coop else tr("CHAR_CONSTANTINO"),ceili(request.seconds)]
			if request.step==Request.Step.SEARCH and request.tino._busy_item is InteractiveContainer and request.tino._busy_item._sample_owner==request.tino:
				detail = tr("TWINS_CHECK")%int(request.tino.get_busy_progress()*100.)
			elif request.message=="TWINS_MISS" and request.message_time>0.:
				var answer := request.message_time<=2.1
				headline = tr("CHAR_CONSTANTINO" if answer else "CHAR_MAXIMO")+"    %02d s"%ceili(request.seconds)
				detail = tr("TWINS_MISS").get_slice(" / ",int(answer))
			elif request.message_time > 0.:
				detail = tr(request.message)
			elif not request.tino.is_controlled:
				detail = ("[LB] " if InputRouter.uses_pad(who) else "[Tab] ") + tr("TWINS_SWITCH")
			elif request.step == Request.Step.RETURN:
				detail = key + tr("TWINS_GIVE") if request.together else tr("TWINS_RETURN")
			elif GameState.act==2 and request.delivered==0:
				detail = _first_sample(key)
			else:
				detail = key + tr("TWINS_TAKE") if request.nearby else tr("TWINS_SEARCH")
	_present(headline,detail,right,shelf.wait_time if invited else 0.,Lift.INVITE_TIME if invited else 0.,drawing,fraction,searching)


func _first_sample(key: String) -> String:
	var box := request.nearby
	if not is_instance_valid(box):
		return tr("TWINS_LENSES")
	var caption := key+tr("TWINS_TAKE")
	# El mismo mueble puede dar una muestra aunque esté vacío o la mochila
	# esté llena. Mostrar A sólo si es la acción que ejecutaría ese botón.
	var tino := request.tino
	if box.reward_trap_id!="pilas" and tino.get_free_pocket_slots()>0 and box.can_interact(tino) and tino._find_nearest_interactable()==box:
		return caption+"\n["+InputRouter.key_hint("constantino","E","L","A")+"] "+tr("TWINS_PACK")
	return caption+"\n"+tr("TWINS_NO_SLOT")


func _team_notice(coop: bool) -> bool:
	if GameState.phase!=GameState.PHASE_SIEGE or GameState.tiimo_bond_level<2 or not InputRouter.tiimo_owner.is_empty():
		return false
	if not is_instance_valid(dog):
		dog = get_tree().get_first_node_in_group("tiimo")
	if not is_instance_valid(dog) or dog._grip_left>0.:
		return false
	var tino := request.tino
	if request.maxi.is_captured or tino.is_captured:
		var helper := tino if request.maxi.is_captured else request.maxi
		if not helper.is_controlled or not request._free(helper) or not dog.can_cover_for(helper):
			return false
		var who := helper.character_id
		var right := coop and helper==tino
		var player := ("P2 · " if right else "P1 · ") if coop else ""
		if dog._cover_left>0. and dog._caller==helper:
			var interact := InputRouter.key_hint(who,"E","L","A")
			_present(player+tr("TEAM_COVER"),tr("PROMPT_RESCUE_TWIN").replace("[E]","["+interact+"]"),right,dog._cover_left,TiimoDog.COVER_SECONDS)
		elif dog._pending_bark_on_arrival and (dog._caller==helper or dog._shared_call):
			_present(player+tr("CHAR_"+who.to_upper()),tr("TEAM_ON_WAY"),right)
		else:
			var call_key := InputRouter.key_hint(who,"V","V",tr("DPAD_UP"))
			_present(player+tr("CHAR_"+who.to_upper()),"["+call_key+"] "+tr("TEAM_CALL"),right)
		return true
	# Mostrar sólo el rastro que Tiimo ya anunció. El HUD no consulta enemigos.
	if dog._scent_left<=0. or not is_instance_valid(dog._team_net) or dog._team_net.is_queued_for_deletion():
		return false
	var headline := ("P2 · " if coop else "")+tr("TEAM_SCENT")
	if dog._chamuyo_frame>=0:
		_present(headline,tr("TEAM_NET"),coop,dog._scent_left,TiimoDog.LURE_SECONDS)
	elif not request._free(tino) or tino._ability1_cd>0.:
		return false
	elif not tino.is_controlled:
		var switch_key := "[LB] " if InputRouter.uses_pad(tino.character_id) else "[Tab] "
		_present(headline,switch_key+tr("TWINS_SWITCH"),coop,dog._scent_left,TiimoDog.SCENT_SECONDS)
	else:
		var lure_key := InputRouter.key_hint(tino.character_id,"Q","I","Y")
		_present(headline,"["+lure_key+"] "+tr("TEAM_LURE"),coop,dog._scent_left,TiimoDog.SCENT_SECONDS)
	return true


func _present(headline: String, detail: String, right: bool, seconds := 0., duration := 0., drawing := "", fraction := 1., searching := false) -> void:
	if detail.is_empty():
		_dismiss()
		return
	show()
	var timed := duration>0.
	var w := 254 if drawing else (236 if timed else 216)
	var h := 82 if drawing else (68 if timed else (62 if headline else 45))
	var x := 89 if drawing else 13
	countdown.visible = timed
	if timed:
		# Usar el reloj de la interacción. El cambio de mando nunca reinicia el plazo.
		accent = get_parent().PLAYER_COLORS[int(right)]
		time_left = clampf(seconds/duration,0.,1.)
		countdown.text = "%d s" % ceili(seconds)
		countdown.position = Vector2(w-56,5)
		countdown.add_theme_color_override("font_color",Color("#ff9179") if seconds<=2. else GOLD)
		queue_redraw()
	else:
		accent = GOLD
	position = Vector2(get_parent().size.x-12-w if right else 12,236)
	title.position = Vector2(x,10 if drawing else 6)
	title.text = headline
	var title_color := Color("#ff9179") if searching and request.seconds < 11. else Color("#ffde8c")
	title.add_theme_color_override("font_color",accent if timed else title_color)
	prompt.position = Vector2(x,30 if drawing else 26 if headline else 0)
	prompt.size = Vector2(w-x-7,h-prompt.position.y-(7 if timed else 2))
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
