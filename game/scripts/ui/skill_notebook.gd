extends Control
## Dos páginas fijas, sin desplazar la hoja ni destruir el foco al cambiar de mando.
const Glyph := preload("res://scripts/ui/control_glyph.gd")
const INK := NotebookTheme.COLOR_INK
const BLUE := Color("#24579a")
const TABS := [Color("#9ddaff"),Color("#ffab8c"),Color("#ffe27e")]
const IDS := ProgressionManager.CHAR_IDS
var tabs := {}
var selected := "maximo"
var _title: Label
var _shortcut: Label
var _points: Label
var _xp: Label
var _call: Label
var _jump: Button
var _jump_label: Label
var _attributes: Array[Dictionary] = []
var _headers: Array[Label] = []
var _tiers: Array[Dictionary] = []
var _close: Button
var album_button: Button
signal character_selected(id: String)


func _body(parent: Control, rect: Rect2, px := 14) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",INK)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _picture(at: Vector2, extent: Vector2) -> TextureRect:
	var pic := TextureRect.new()
	pic.position = at
	pic.size = extent
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(pic)
	return pic


func _wash(btn: Button, color: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(6)
	for state in ["normal","disabled","hover","pressed"]:
		btn.add_theme_stylebox_override(state,box)


func build(hud) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -640
	offset_right = 640
	offset_top = -360
	offset_bottom = 360
	_title = hud._menu_label(self,Rect2(163,56,740,47),26,INK,HORIZONTAL_ALIGNMENT_LEFT)
	_title.rotation_degrees = -.45
	_shortcut = _body(self,Rect2(730,61,176,36),18)
	_shortcut.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Glyph.attach(_shortcut,25)
	_close = hud._menu_button(self,"CloseNotebookButton",Rect2(933,65,178,31),0,17)
	_close.text = "NB_EXIT"
	_close.pressed.connect(hud._on_notebook_toggle_requested)
	album_button = hud._menu_button(self,"OpenStickers",Rect2(874,154,229,36),1.,16)
	_wash(album_button,Color("#ffdd81"))
	hud._add_shortcut(album_button,23)
	album_button.pressed.connect(hud._open_album)
	for i in IDS.size():
		var cid := IDS[i]
		var tab: Button = hud._menu_button(self,"Tab_"+cid,Rect2(172+318*i,109,297,34),-.3,19)
		tab.pressed.connect(character_selected.emit.bind(cid))
		tabs[cid] = tab
		_picture(Vector2(208+318*i,106),Vector2(33,38)).texture = load(HudDesignLayer.HUD_DIR+"portrait_"+cid+".png")
	_points = hud._menu_label(self,Rect2(450,147,362,33),16,INK,HORIZONTAL_ALIGNMENT_CENTER)
	_xp = _body(self,Rect2(166,147,232,46),13)
	_xp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var attr: Label = hud._menu_label(self,Rect2(172,181,904,31),17,INK,HORIZONTAL_ALIGNMENT_CENTER)
	attr.text = "NB_ATTRIBUTES"
	for i in 3:
		var x := 171+317*i
		var title: Label = hud._menu_label(self,Rect2(x+7,213,236,25),16,INK,HORIZONTAL_ALIGNMENT_LEFT)
		var detail := _body(self,Rect2(x+7,236,283,29),12)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_theme_constant_override("line_spacing",0)
		var plus: Button = hud._menu_button(self,"Improve%d"%i,Rect2(x+4,269,279,27),0,14)
		plus.pressed.connect(_upgrade.bind(i))
		var icon := _picture(Vector2(x+239,214),Vector2(46,28))
		_attributes.append({"title":title,"detail":detail,"icon":icon,"button":plus})
	_jump = hud._menu_button(self,"LearnJump",Rect2(169,310,422,32),-.15,15)
	_jump.pressed.connect(_learn_jump)
	_jump_label = _body(_jump,Rect2(4,0,414,31),13)
	_jump_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glyph.attach(_jump_label,22,"jump")
	_call = _body(self,Rect2(173,309,412,32),14)
	_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glyph.attach(_call,23)
	for b in 2:
		var x := 175+505*b
		var header: Label = hud._menu_label(self,Rect2(x+4,348,426,31),17,INK,HORIZONTAL_ALIGNMENT_LEFT)
		_headers.append(header)
		for i in 3:
			var y := 386+99*i
			var title: Label = hud._menu_label(self,Rect2(x+11,y,330,26),16,INK,HORIZONTAL_ALIGNMENT_LEFT)
			var detail := _body(self,Rect2(x+11,y+20,353,30),12)
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail.add_theme_constant_override("line_spacing",0)
			Glyph.attach(detail,17)
			var buy: Button = hud._menu_button(self,"Tier%d%d"%[b,i],Rect2(x+10,y+51,399,27 if i<2 else 22),0,14)
			buy.pressed.connect(_unlock.bind(b,i+1))
			var icon := _picture(Vector2(x+356,y+6),Vector2(54,41))
			_tiers.append({"title":title,"detail":detail,"button":buy,"icon":icon})
	var rule := _body(self,Rect2(669,310,400,32),12)
	rule.text = "NB_RULE"


func album_caption(pad: bool) -> void:
	var text := "[%s]  %s   %d / %d" % ["Y" if pad else "F3",tr("ALBUM_BTN"),GameState.album.count(),GameState.album.IDS.size()]
	album_button.accessibility_name = text
	album_button.get_node("Shortcut").text = text


func refresh(cid: String) -> void:
	selected = cid
	var prog := ProgressionManager
	var owner := InputRouter.notebook_owner
	_shortcut.visible = not owner.is_empty()
	if _shortcut.visible:
		var p := 1 if owner == InputRouter.CHAR_MAXIMO else 2
		_title.text = "%s   ·   P%d   %s" % [tr("NB_SKILLS"),p,tr("CHAR_"+owner.to_upper())]
		_shortcut.text = "[Start] / [View]" if InputRouter.notebook_device >= 0 else ("[N]" if p == 1 else "[P]")
	else:
		_title.text = tr("MENU_NOTEBOOK").trim_suffix(" [N]")
	for id in IDS:
		var tab: Button = tabs[id]
		tab.text = ("★ " if id == cid else "") + tr("CHAR_"+id.to_upper())
		tab.disabled = not InputRouter.can_edit_notebook(id)
		tab.focus_mode = FOCUS_NONE if tab.disabled else FOCUS_ALL
		tab.modulate.a = .45 if tab.disabled else 1.
		_wash(tab,Color(TABS[IDS.find(id)],.59) if id==cid else Color("#fff8e1bd"))
	var spent := prog.get_spent_points(cid)
	var avail := prog.get_available_points(cid)
	_points.text = tr("NB_BALANCE") % [avail,spent,prog.max_points_per_character]
	_xp.text = "%d EXP" % GameState.session_exp
	for threshold in prog.exp_point_thresholds:
		if threshold > GameState.session_exp and prog.get_earned_points(cid) < prog.max_points_per_character:
			_xp.text = "%d / %d EXP" % [GameState.session_exp,threshold]
			break
	if GameState.twin_exp.has(cid):
		_xp.text += "\n"+tr("NB_CONTRIBUTION").trim_prefix(" · ") % GameState.twin_exp[cid]
	var defs := prog.get_attribute_defs(cid)
	for i in _attributes.size():
		var row := _attributes[i]
		var level := prog.get_attribute_level(cid,defs[i].id)
		row.title.text = tr(defs[i].name_key)+"  %d/%d" % [level,prog.max_attribute_level]
		row.detail.text = tr(defs[i].desc_key)
		row.icon.texture = _badge(cid,"attr_%d" % (i+1),i)
		row.button.disabled = not prog.can_upgrade_attribute(cid,defs[i].id)
		_wash(row.button,Color("#82cf968c") if not row.button.disabled else Color("#fff7e365"))
		row.button.text = tr("NB_MAXED" if level >= prog.max_attribute_level else "NB_UPGRADE_BTN")
	_jump.visible = cid in InputRouter.PLAYABLE_IDS
	_call.visible = not _jump.visible
	if _call.visible:
		if GameState.tiimo_bond_level >= 1:
			var key := InputRouter.shared_hint("V", "V", tr("DPAD_UP"))
			_call.text = tr("HUD_TIIMO_BOND_%d" % GameState.tiimo_bond_level).replace("[V]", "[" + key + "]")
		else:
			_call.text = tr("HUD_TIIMO_BOND_0") % [GameState.tiimo_bond_points,GameState.tiimo_bond_threshold]
	if _jump.visible:
		var learned := prog.knows_jump(cid)
		_jump.disabled = learned or avail < 1
		_wash(_jump,Color("#8ac99c75") if learned else Color("#ffe58c9a"))
		_jump_label.text = tr("JUMP_KNOWN" if learned else "JUMP_BUY") % InputRouter.key_hint(cid,"X","U","LS")
		_jump.accessibility_name = _jump_label.text
	for b in 2:
		var branch := ProgressionManager.BRANCH_KEYS[b]
		var definition := prog.get_branch_def(cid,branch)
		_headers[b].text = tr(definition.name_key)
		for i in 3:
			var tier: Dictionary = definition.tiers[i]
			var row := _tiers[3*b+i]
			var owned: bool = prog.get_branch_tier(cid,branch) >= tier.tier
			var locked: bool = tier.tier == 3 and prog.is_branch_tier3_locked(cid,branch)
			row.title.text = tr(tier.name_key)
			row.detail.text = tr(tier.desc_key).replace("[Q]","["+InputRouter.key_hint("maximo","Q","I","Y")+"]").replace("[V]","["+InputRouter.shared_hint("V","V",tr("DPAD_UP"))+"]")
			row.button.disabled = not prog.can_unlock_branch_tier(cid,branch,tier.tier)
			row.button.text = tr("NB_UNLOCKED") if owned else (tr("NB_EXCLUSIVE") if locked else tr("NB_UNLOCK_BTN") % tier.cost)
			row.icon.texture = _badge(cid,"%s%d"%[branch,i+1],3+3*b+i)
			_wash(row.button,Color("#91d88db6") if owned else (Color("#ee967eaa") if locked else (Color("#ffe078bd") if not row.button.disabled else Color.TRANSPARENT)))
	_update_navigation()
	# Un botón recién comprado ya no es un destino válido. Volver a la ficha
	# impide que una segunda pulsación termine gastando puntos en otra rama.
	var focus := get_viewport().gui_get_focus_owner()
	for row in _attributes + _tiers:
		var btn: Button = row.button
		btn.focus_mode = FOCUS_NONE if btn.disabled else FOCUS_ALL
	_jump.focus_mode = FOCUS_NONE if _jump.disabled else FOCUS_ALL
	if focus is Button and focus.disabled and is_ancestor_of(focus):
		tabs[cid].grab_focus()


func _update_navigation() -> void:
	var attrs: Array[Button] = []
	var tiers: Array[Button] = []
	for row in _attributes:
		if not row.button.disabled:
			attrs.append(row.button)
	for row in _tiers:
		if not row.button.disabled:
			tiers.append(row.button)
	var jumpable := _jump.visible and not _jump.disabled
	var first: Button = tiers[0] if tiers else _close
	var below: Button = _jump if jumpable else first
	var enabled: Array[Button] = []
	for cid in IDS:
		if not tabs[cid].disabled:
			enabled.append(tabs[cid])
	for i in enabled.size():
		var tab := enabled[i]
		tab.focus_neighbor_left = tab.get_path_to(enabled[maxi(0,i-1)])
		tab.focus_neighbor_right = tab.get_path_to(enabled[i+1] if i+1 < enabled.size() else _close)
		tab.focus_neighbor_bottom = tab.get_path_to(attrs[mini(i,attrs.size()-1)] if attrs else below)
		tab.focus_neighbor_top = tab.get_path_to(album_button)
	album_button.focus_neighbor_top = album_button.get_path_to(tabs[IDS.back()])
	album_button.focus_neighbor_left = album_button.get_path_to(tabs[selected])
	album_button.focus_neighbor_right = album_button.get_path_to(_close)
	album_button.focus_neighbor_bottom = album_button.get_path_to(attrs.back() if attrs else below)
	_close.focus_neighbor_left = _close.get_path_to(tabs[selected])
	_close.focus_neighbor_bottom = _close.get_path_to(tabs[IDS.back()])
	for i in attrs.size():
		var btn := attrs[i]
		btn.focus_neighbor_left = btn.get_path_to(attrs[maxi(i-1,0)])
		btn.focus_neighbor_right = btn.get_path_to(attrs[mini(i+1,attrs.size()-1)])
		btn.focus_neighbor_top = btn.get_path_to(tabs[selected])
		btn.focus_neighbor_bottom = btn.get_path_to(below)
	_jump.focus_neighbor_top = _jump.get_path_to(attrs[0] if attrs else tabs[selected])
	_jump.focus_neighbor_bottom = _jump.get_path_to(first if tiers else _jump)
	for i in tiers.size():
		var btn := tiers[i]
		btn.focus_neighbor_top = btn.get_path_to(_jump if jumpable else (attrs[0] if attrs else tabs[selected]))
		btn.focus_neighbor_bottom = btn.get_path_to(btn)
		btn.focus_neighbor_left = btn.get_path_to(tiers.front())
		btn.focus_neighbor_right = btn.get_path_to(tiers.back())


func _upgrade(index: int) -> void:
	if not InputRouter.can_edit_notebook(selected):
		return
	var id: String = ProgressionManager.get_attribute_defs(selected)[index].id
	ProgressionManager.upgrade_attribute(selected,id)


func _unlock(branch: int, tier: int) -> void:
	if not InputRouter.can_edit_notebook(selected):
		return
	ProgressionManager.unlock_branch_tier(selected,ProgressionManager.BRANCH_KEYS[branch],tier)


func _learn_jump() -> void:
	if not InputRouter.can_edit_notebook(selected):
		return
	ProgressionManager.learn_jump(selected)


func _badge(cid: String, key: String, index: int) -> Texture2D:
	if cid=="maximo":
		var img: Texture2D = load("res://assets/ui/menu/icons/maximo_"+key+".png")
		if key=="b1":
			var crop := AtlasTexture.new()
			crop.atlas = img
			crop.region = Rect2(Vector2.ZERO,img.get_size()*Vector2(.77,1.))
			return crop
		return img
	var dog := ["bone.png","pizza.png","bone.png","alarma.svg","bone.png","silla.png","flashlight.png","bone.png","bolitas.png"]
	var con := ["bolitas.png","pizza.png","alarma.svg","alarma.svg","pizza.png","pilas.png","bloques.svg","flashlight.png","red.svg"]
	return load(HudDesignLayer.HUD_DIR+"icon_"+(dog if cid=="tiimo" else con)[index])
