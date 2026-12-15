extends RefCounted
## Visemas a partir del texto localizado. El reloj lo controla la animación
## del personaje o la viñeta. Se puede saltar en el tiempo sin acumular deriva.
## Los canales son apertura de mandíbula, redondeo, extensión y lengua.
const OPEN := Vector4(.83,.04,.17,.18)
const MID := Vector4(.48,.04,.63,.27)
const WIDE := Vector4(.26,.02,.92,.22)
const ROUND := Vector4(.62,.83,.01,.16)
const PURSE := Vector4(.31,.97,.01,.08)
const TIP := Vector4(.32,.04,.32,.85)
const REST := Vector4(.13,.06,.15,.06)
const CLOSED := Vector4.ZERO
const VOWELS := [OPEN,MID,WIDE,ROUND,PURSE]
const RHYTHM := [OPEN,MID,ROUND,MID]
const KOREAN := [OPEN,MID,OPEN,MID,ROUND,MID,ROUND,MID,ROUND,OPEN,MID,MID,ROUND,
	PURSE,ROUND,MID,WIDE,PURSE,WIDE,WIDE,WIDE]
const KANA := ["ぁあかがさざただなはばぱまゃやらゎわ","ぇえけげせぜてでねへべぺめれ",
	"ぃいきぎしじちぢにひびぴみり","ぉおこごそぞとどのほぼぽもょよろを","ぅうくぐすずつづぬふぶぷむゅゆる"]

const BEAT := .16
const PAUSE := 4
const ACCENT := 3
const VOWEL := 2

var _poses := PackedVector4Array()
var _times := PackedFloat32Array()
var _stress := PackedByteArray()
var _units := 0.
var _duration := 0.


func prepare(text: String, duration: float) -> void:
	_poses.clear()
	_times.clear()
	_stress.clear()
	_units = 0.
	_duration = duration
	var line := text.strip_edges().to_lower()
	if duration <= 0. or line.is_empty():
		return
	_key(CLOSED,.28)
	var stressed := false
	for i in line.length():
		var c := line[i]
		if c in "¡¿":
			stressed = true
		elif c in ".!?。！？…":
			# El silencio ocupa su propio tramo, incluso al cambiar
			# de oración dentro del mismo globo.
			_key(CLOSED,1.45 if c=="…" else .97,PAUSE)
			_key(CLOSED,.47)
			stressed = false
		elif c in ",，、:;\n":
			_key(CLOSED,.84,PAUSE)
			_key(CLOSED,.24)
		elif c in " \t-":
			_key(REST,.25)
		elif c in "mpb":
			_key(CLOSED,.54)
		elif c in "lrtdn":
			_key(TIP,.46)
		elif c in "fv":
			_key(Vector4(.09,0.,.46,.01),.52)
		elif c in "szxç":
			_key(Vector4(.14,.02,.61,.19),.53)
		elif c == "u" and i>0 and i+1<line.length() and line[i-1] in "qg" and line[i+1] in "eiéí":
			continue
		elif c in "aeiouyáàâãéêíóôõúü":
			var vowel := _latin(c)
			var accent := c not in "aeiouyü"
			if accent or stressed:
				vowel.x = minf(1.,vowel.x*1.18)
			_key(vowel,1.24 if accent else 1.,ACCENT if accent else VOWEL)
			stressed = false
		elif c in "cgjkqwñ":
			_key(REST,.37)
		elif c.unicode_at(0)>=0x3040:
			_syllable(c.unicode_at(0),i)
	_key(CLOSED,.47)
	_phrase()
	_stress.clear()


func _latin(c: String) -> Vector4:
	if c in "aáàâã": return OPEN
	if c in "eéê": return MID
	if c in "iíy": return WIDE
	if c in "oóôõ": return ROUND
	return PURSE


func _syllable(code: int, index: int) -> void:
	if code>=0xac00 and code<=0xd7a3:
		var onset := floori((code-0xac00)/588.)
		_key(CLOSED if onset in [6,7,8,17] else REST,.36)
		_key(KOREAN[floori((code-0xac00)/28.)%21],1.,VOWEL)
		return
	if code>=0x30a1 and code<=0x30f3:
		code -= 0x60
	var kana := String.chr(code)
	if kana in "んっ":
		_key(CLOSED,.76)
		return
	for i in KANA.size():
		if kana in KANA[i]:
			_key(CLOSED if kana in "まみむめもぱぴぷぺぽばびぶべぼ" else REST,.37)
			_key(VOWELS[i],1.,VOWEL)
			return
	# Sin transcripción de los ideogramas sólo aproximamos su cadencia.
	if code>=0x3400 and code<=0x9fff:
		_key(REST,.43)
		_key(RHYTHM[index%RHYTHM.size()],1.,VOWEL)


func _key(pose: Vector4, weight: float, stress := 0) -> void:
	_times.append(_units+weight*.5)
	_poses.append(pose)
	_stress.append(stress)
	_units += weight


# Elegir una forma dominante por gesto en los parlamentos densos.
# Si la frase es corta o hay suficiente tiempo se conserva el detalle.
func _phrase() -> void:
	var count := maxi(2,roundi(_duration/BEAT))
	if _poses.size()<=count+1:
		return
	var poses := PackedVector4Array([CLOSED])
	var times := PackedFloat32Array([0.])
	var cursor := 1
	for beat in range(1,count):
		var first := cursor
		var winner := -1
		var score := -INF
		var mean := Vector4.ZERO
		while cursor<_poses.size()-1:
			var at := _times[cursor]*count/_units
			if at>beat+.5 and beat<count-1:
				break
			var p := _poses[cursor]
			var focus := _priority(p,poses[-1],_stress[cursor])-absf(at-beat)
			if focus>score:
				winner = cursor
				score = focus
			mean += p
			cursor += 1
		if winner<0:
			continue
		var shape := _poses[winner]
		# La postura de los sonidos vecinos se anticipa en cada vocal.
		# M, P, B y las pausas mantienen el contacto de los labios.
		if shape!=CLOSED:
			shape = shape.lerp(mean/(cursor-first),.35)
			shape.x *= .87
		var center := _units*beat/count
		if _stress[winner]==PAUSE:
			# Sostener el silencio al menos dos cuadros a 30 fps.
			var half := minf(.034,_duration/count*.22)*_units/_duration
			poses.append(CLOSED)
			times.append(center-half)
			center += half
		poses.append(shape)
		times.append(center)
	poses.append(CLOSED)
	times.append(_units)
	_poses = poses
	_times = times


func _priority(p: Vector4, previous: Vector4, stress: int) -> float:
	# Evitar gastar toda una exclamación corta en su cierre final.
	if p==CLOSED:
		if previous==CLOSED:
			return 1.
		return 10. if stress==PAUSE else 9.
	# El movimiento entre vocales muy abiertas pasa por una consonante.
	if previous.x>.52 and p.x<.34:
		return 8.
	return 4.+stress


func weight(seconds: float) -> float:
	# La boca pasa del gesto a la dicción una décima antes de hablar.
	# Conserva prioridad al cerrar los labios en una pausa o en M, P y B.
	if _times.is_empty():
		return 0.
	return smoothstep(-.1,0.,seconds)*(1.-smoothstep(_duration,_duration+.1,seconds))


func sample(seconds: float) -> Vector4:
	if seconds<=0. or seconds>=_duration or _times.is_empty():
		return CLOSED
	var t := seconds/_duration*_units
	var i := _times.bsearch(t)
	if i==0 or i==_times.size():
		return CLOSED
	var fraction := smoothstep(_times[i-1],_times[i],t)
	return _poses[i-1].lerp(_poses[i],fraction)
