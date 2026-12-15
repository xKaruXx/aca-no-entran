extends Node
## El prólogo y el reencuentro comparten tiempos y traducción con sus globos.
const Speech := preload("res://scripts/characters/speech_track.gd")
const Comic := preload("res://scripts/ui/comic_prologue.gd")
const ACTOR := {"PRO_MOM":"mama","PRO_DAD":"papa","CHAR_MAXIMO":"maximo","CHAR_CONSTANTINO":"constantino"}
var checks := 0
var errors := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FAIL ",label)
		errors += 1


func _peak(text: String) -> Vector4:
	var track := Speech.new()
	track.prepare(text,1.)
	var peak := Vector4.ZERO
	for i in 180:
		peak = peak.max(track.sample(i/180.))
	return peak


func _phonemes() -> void:
	check(_peak("a").x > _peak("i").x+.4,"apertura de vocal")
	check(_peak("Á").x > _peak("a").x,"vocal acentuada")
	check(_peak("u").y > .9 and _peak("i").z > .85,"redondeo y extensión")
	check(_peak("Mpb").is_zero_approx(),"cierre bilabial")
	check(_peak("l").w > .8,"contacto de la lengua")
	check(_peak("que").y < .1 and _peak("güi").y > .8,"u muda y diéresis")
	var track := Speech.new()
	track.prepare("¡A! ¿O?",2.)
	check(track.sample(-.1).is_zero_approx() and track.sample(2.).is_zero_approx(),"fuera de turno")
	var pause := 0
	for i in range(25,85):
		if track.sample(i/100.).is_zero_approx():
			pause += 1
	check(pause>=9 and track.weight(.68)>.99,"pausa entre frases")
	check(track.weight(-.1)==0. and track.weight(-.05)>.4 and track.weight(2.11)==0.,"entrada y salida del gesto")
	var sample := track.sample(.4)
	track.sample(1.2)
	check(track.sample(.4).is_equal_approx(sample),"reloj independiente de fotogramas anteriores")
	track.prepare("",2.)
	check(track.sample(.4).is_zero_approx() and track.weight(.4)==0.,"vaciar un parlamento")
	for locale in LocalizationManager.supported_locales:
		TranslationServer.set_locale(locale)
		for line in 12:
			var key := "PRO_LINE_%02d" % line
			check(tr(key)!=key and _peak(tr(key)).x>.15,"%s %s"%[locale,key])
	TranslationServer.set_locale(LocalizationManager.active_locale)


func _rhythm(turns: Dictionary) -> void:
	var track := Speech.new()
	track.prepare("¡Paf!",.25)
	check(track.sample(.125).x>.4,"la exclamación breve conserva la vocal")
	track.prepare("¡Ay, mamá! ¡Ay, mamá!",1.6)
	var rest := 0
	for i in range(65,97):
		if track.sample(i/100.).is_zero_approx():
			rest += 1
	check(rest>=5,"el silencio entre oraciones dura varios cuadros")
	var hold := track.sample(.31)
	track.sample(1.33)
	check(track.sample(.31).is_equal_approx(hold),"saltar y volver conserva el gesto")
	# Medir los canales antes de mezclarlos con la emoción del personaje.
	check(turns.size()==10,"diez turnos humanos en cámara")
	if turns.is_empty():
		return
	for locale in LocalizationManager.supported_locales:
		TranslationServer.set_locale(locale)
		var max_jump := 0.
		var travel := 0.
		var elapsed := 0.
		for key in turns:
			var duration: float = turns[key]
			var previous := Vector4.ZERO
			track.prepare(tr(key),duration)
			for frame in ceili(duration*60.)+1:
				var voice := track.sample(frame/60.)
				max_jump = maxf(max_jump,absf(voice.x-previous.x))
				travel += voice.distance_to(previous)
				previous = voice
			elapsed += duration
		check(max_jump<=.21,"cambio máximo de mandíbula %s %.3f por cuadro a 60 Hz" % [locale,max_jump])
		check(travel/elapsed<6.,"recorrido de los visemas %s %.2f/s" % [locale,travel/elapsed])
	TranslationServer.set_locale(LocalizationManager.active_locale)


func _check_cast(stage: Comic.Stage) -> void:
	for face in stage.faces.values():
		var skin_ok := is_instance_valid(face.skin) and is_instance_valid(face.skin.mesh)
		var attached: bool = is_instance_valid(face.face) and face.face.is_inside_tree()
		check(skin_ok and face.skin.get_blend_shape_count()>=2,"malla de "+face.id)
		check(attached,"rostro de "+face.id)
		check(attached and face.face.find_blend_shape_by_name("Parpadeo")>=0,"párpados de "+face.id)


func _dialogues(ending: bool) -> void:
	var turns := {}
	var comic := Comic.new()
	comic.ending = ending
	add_child(comic)
	comic.set_process(false)
	for i in comic.hours.size():
		if i>0:
			comic._advance()
		if ending and i==0:
			continue
		var stage := comic.stage
		_check_cast(stage)
		# Este muestreo salta entre sílabas. El sonido corre a tiempo real en prologue_check.
		if stage is Comic.Story and stage.sound:
			stage.sound.cue = INF
		if not ending and i==0:
			check(stage.faces.size()==4,"padres y gemelos en la despedida")
		if not ending and i==1:
			check(stage.cues.x>Comic.Story.Passenger.DEPART,"esperar al plano de la ventana")
		for turn in 2:
			var key := stage.line_key(turn)
			check(stage.lines[turn]==tr(key) and tr(key)!=key,"texto de "+key)
			var peak := 0.
			var at := 0.
			for frame in ceili(comic.durations[i]*60.):
				var clock := frame/60.
				var voice := stage._voice(turn,clock)
				if voice.x>peak:
					peak = voice.x
					at = clock
				if not voice.is_zero_approx() and (clock<stage.cues[turn] or (turn==0 and clock>=stage.cues.y)):
					check(false,"fuera de turno en "+key)
					break
			check(peak>.15 and stage._voice(turn,comic.durations[i]).is_zero_approx(),"habla y cierre de "+key)
			stage.present(at)
			var voice := stage._voice(turn,at)
			var speaker: String = comic.speakers[i][turn]
			if not ending and speaker!="CHAR_TIIMO" and not (i==4 and turn==0):
				turns[key] = stage.tracks[turn]._duration
			if not ending and i==4:
				var van := (stage as Comic.Story).street
				check(van.faces[1].viseme.is_zero_approx(),"el conductor escucha")
				check(van.faces[0].viseme.is_equal_approx(voice if turn==1 else Vector4.ZERO),"voz del acompañante")
			elif speaker=="CHAR_TIIMO":
				for face in stage.faces.values():
					check(face.viseme.is_zero_approx(),"los gemelos escuchan a Tiimo")
			else:
				var face := stage.faces[ACTOR[speaker]]
				check(face.viseme.is_equal_approx(voice) and face.opening>0.,"voz de "+face.id)
	comic.free()
	if not ending:
		_rhythm(turns)


func _audio() -> void:
	var previous := TranslationServer.get_locale()
	TranslationServer.set_locale("es")
	var voice := preload("res://scripts/ui/comic_voice.gd").new()
	add_child(voice)
	var keys := PackedStringArray(["EPI_MOM","EPI_MESS","EPI_NEAT","EPI_M","EPI_C"])
	for i in 12:
		if i!=5:
			keys.append("PRO_LINE_%02d" % i)
	for i in range(1,6):
		keys.append("INTER_%d_A" % i)
		keys.append("INTER_%d_B" % i)
	for key in keys:
		voice.bind(PackedStringArray([key,"PRO_LINE_05"]),Vector2(.2,1.4),Vector2(1.,1.9))
		check(voice.clips[0]!=null and voice.clips[1]==null,"audio de "+key+" y aullido aparte")
		var levels := voice.levels[0]
		check(levels.size()>25 and levels.to_byte_array().size()>0 and levels[levels.size()-1]<.3,"silencio final de "+key)
		if voice.clips[0]:
			var clock := 0.
			var dt := 1./60.
			var real_time := 0.
			while clock<1. and real_time<12.:
				clock = voice.advance(clock,dt)
				real_time += dt
			check(absf(real_time-.2-maxf(.8,voice.clips[0].get_length()))<.035,"el globo abarca la frase "+key)
	TranslationServer.set_locale("en")
	voice.bind(PackedStringArray(["PRO_LINE_00","PRO_LINE_01"]),Vector2(.2,1.4),Vector2(1.,1.9))
	check(voice.clips[0]==null and voice.clips[1]==null and is_equal_approx(voice.advance(0.,.5),.5),"sonido según el idioma")
	voice.free()
	TranslationServer.set_locale(previous)


func _ready() -> void:
	await get_tree().process_frame
	GameState.progress_file = ""
	_audio()
	_phonemes()
	_dialogues(false)
	_dialogues(true)
	print("CHECKS ",checks," ERRORS ",errors)
	get_tree().quit(1 if errors else 0)
