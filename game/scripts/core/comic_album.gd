extends RefCounted
## Una colección por campaña. Las marcas de cada defensa se pueden recuperar
## al repetir ese acto. Una derrota no borra resultados anteriores.
signal unlocked(id: String)
signal changed

const IDS := ["pristine","portraits","loyal","wind","delivery","pizza","skating","twins","taunt","cleanup"]
const FACES := ["chorro_novato","chorro_fiambre","chorro_fuerte","chorro_acrobata","chorro_cerebro","chorro_jefe"]
const GOALS := {"pristine":6,"portraits":6,"loyal":3,"twins":3}
var _earned: Array[String] = []
var _marks := {}
var _bribed := false
var _ate_pizza := false
var _last: Array[String] = []


func restore(data: Variant) -> void:
	_earned.clear()
	_marks.clear()
	begin_act()
	if not data is Dictionary:
		return
	var saved = data.get("earned")
	if saved is Array:
		for id in IDS:
			if saved.has(id):
				_earned.append(id)
	for id: String in GOALS:
		var values = data.get(id)
		if not values is Array:
			continue
		for item in values:
			if item is int and _valid_mark(id,item):
				_mark(id,item)
		if _marks.get(id,[]).size()==GOALS[id] and id not in _earned:
			_earned.append(id)


func _valid_mark(id: String, item: int) -> bool:
	match id:
		"portraits": return item >= 0 and item < FACES.size()
		"pristine": return item >= 1 and item <= 6
		"loyal": return item in [2,3,4]
		"twins": return item >= 4 and item <= 13
	return false


func data() -> Dictionary:
	var result := _marks.duplicate(true)
	result.earned = _earned.duplicate()
	return result


func begin_act() -> void:
	_last.clear()
	_ate_pizza = false
	_bribed = false


func has(id: String) -> bool:
	return id in _earned


func count() -> int:
	return _earned.size()


func recent() -> Array[String]:
	return _last.duplicate()


func marks(id: String) -> Array:
	return _marks.get(id,[]).duplicate()


func _mark(id: String, item: int) -> bool:
	if not _marks.has(id):
		_marks[id] = []
	if _marks[id].has(item) or _marks[id].size() >= GOALS[id]:
		return false
	_marks[id].append(item)
	return true


func _award(id: String) -> bool:
	if id not in IDS or has(id):
		return false
	_earned.append(id)
	_last.append(id)
	unlocked.emit(id)
	return true


func unlock(id: String) -> void:
	if GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE] and not GameState.tutorial_active and _award(id):
		changed.emit()


func _progress(id: String, item: int) -> void:
	if GameState.phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE] or GameState.tutorial_active:
		return
	if _valid_mark(id,item) and _mark(id,item):
		if _marks[id].size() == GOALS[id]:
			_award(id)
		changed.emit()


func portrait(enemy_id: String) -> void:
	_progress("portraits", FACES.find(enemy_id))


func connection(order: int) -> void:
	# Dos dibujos distintos por acto. Repetir el mismo dibujo no suma.
	if order in [0,1]:
		_progress("twins", 2 * GameState.act + order)


func bribed() -> void:
	if GameState.phase == GameState.PHASE_SIEGE:
		_bribed = true


func used(kind: String, _item: String, _at: Vector3) -> void:
	if kind == "snack_pizza" and GameState.phase in [GameState.PHASE_PREP,GameState.PHASE_SIEGE]:
		_ate_pizza = true


func finish_cleanup() -> void:
	var act := GameState.act
	var dirty := false
	if GameState.stolen == 0 and _mark("pristine",act):
		dirty = true
		if _marks.pristine.size() == GOALS.pristine:
			_award("pristine")
	if act in [2,3,4] and not _bribed and _mark("loyal",act):
		dirty = true
		# Ganar el acto 4 desbloquea el vínculo 3 en esta misma victoria.
		if _marks.loyal.size() == GOALS.loyal:
			_award("loyal")
	if act == 2 and not _ate_pizza and _award("pizza"):
		dirty = true
	if GameState.cleanup_total_mess > 0 and GameState.cleanup_cleaned_mess == GameState.cleanup_total_mess and _award("cleanup"):
		dirty = true
	if dirty:
		changed.emit()
