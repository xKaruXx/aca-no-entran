class_name HudDesignLayer
extends Control
## HUD de juego según design/HUB.jpeg: tarjetas de personaje (retrato + coraje + estado),
## banner central de acto/oleada, racha de travesuras, barra de ítems, pausa táctica y panel de habilidades.
## Lee el estado directamente de GameState / InputRouter / personajes; lo refresca prototype_hud.gd.

const HUD_DIR: String = "res://assets/ui/hud/"
const COL_PANEL: Color = Color(0.09, 0.16, 0.25, 0.93)
const COL_PANEL_DARK: Color = Color(0.06, 0.11, 0.18, 0.95)
const COL_BORDER: Color = Color("#5b8fc4")
const COL_BORDER_SOFT: Color = Color(0.36, 0.56, 0.77, 0.55)
const COL_GOLD: Color = Color("#f2b632")
const COL_TEXT: Color = Color("#f4f7fb")
const COL_TEXT_MUTED: Color = Color("#c9d6e6")
const COL_COURAGE_A: Color = Color("#f2552c")
const COL_COURAGE_B: Color = Color("#f9d649")
const COL_BOND_A: Color = Color("#2aa9d6")
const COL_BOND_B: Color = Color("#7fe0f5")

## Segundos de preparación restantes (los informa prototype_hud desde la señal de oleada).
var prep_remaining: float = 60.0

var _font: Font = null
var _cards: Dictionary = {}
var _banner_title: Label = null
var _banner_sub: Label = null
var _banner_pill: Label = null
var _banner_pill_panel: PanelContainer = null
var _banner_objective: Label = null
var _streak_root: Control = null
var _streak_mult: Label = null
var _streak_bar: ProgressBar = null
var _exp_label: Label = null
var _slots: Dictionary = {}
var _pause_panel: PanelContainer = null
var _pause_label: Label = null
var _skills_header: Label = null
var _skill_rows: Array[Dictionary] = []
var _partner_portraits: Array[TextureRect] = []
var _partner_label: Label = null
var _streak_window: float = 8.0


class Burst extends Control:
	## Estallido de cómic dibujado detrás del texto de la racha.
	var intensity: float = 0.0

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var spikes: int = 18
		var outer: PackedVector2Array = PackedVector2Array()
		var inner: PackedVector2Array = PackedVector2Array()
		var grow: float = 0.82 + 0.18 * intensity
		for i: int in range(spikes * 2):
			var ang: float = TAU * float(i) / float(spikes * 2) - PI * 0.5
			var long: bool = i % 2 == 0
			var jitter: float = 1.0 + 0.12 * sin(float(i) * 2.7)
			var rx: float = c.x * (1.0 if long else 0.70) * jitter * grow
			var ry: float = c.y * (1.0 if long else 0.62) * jitter * grow
			outer.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
			inner.append(c + Vector2(cos(ang) * rx * 0.80, sin(ang) * ry * 0.76))
		draw_colored_polygon(outer, Color("#c2410c").lerp(Color("#f97316"), intensity))
		draw_colored_polygon(inner, Color("#f59e0b").lerp(Color("#fde047"), intensity * 0.7))
		var outline: PackedVector2Array = outer.duplicate()
		outline.append(outer[0])
		draw_polyline(outline, Color("#1f2937"), 2.0, true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = _make_font()
	_build_character_cards()
	_build_center_banner()
	_build_streak()
	_build_hotbar()
	_build_pause_tab()
	_build_skills_panel()
	refresh()


func _process(_delta: float) -> void:
	if not visible:
		return
	_refresh_dynamic()


# --------------------------------------------------------------------------- estilos

func _make_font() -> Font:
	var sf: SystemFont = SystemFont.new()
	sf.font_names = PackedStringArray(["Bahnschrift", "Arial Narrow", "Roboto Condensed", "DejaVu Sans Condensed"])
	sf.font_weight = 700
	sf.font_stretch = 85
	return sf


## Ancla `ctrl` al punto del preset y lo ubica con un desplazamiento fijo (offsets explícitos).
func _anchor(ctrl: Control, preset: int, offset: Vector2, size_px: Vector2) -> void:
	ctrl.set_anchors_preset(preset)
	ctrl.offset_left = offset.x
	ctrl.offset_top = offset.y
	ctrl.offset_right = offset.x + size_px.x
	ctrl.offset_bottom = offset.y + size_px.y


func _box(bg: Color, border: Color, border_w: int = 2, radius: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 4
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	return sb


func _label(text: String, font_size: int, color: Color = COL_TEXT, outline: int = 3) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.11, 0.95))
	l.add_theme_constant_override("outline_size", outline)
	return l


func _gradient_bar(w: float, h: float, col_a: Color, col_b: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(w, h)
	bar.size = Vector2(w, h)
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sin texto de porcentaje: fuente mínima para que la barra no reserve alto de línea.
	bar.add_theme_font_size_override("font_size", 1)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.08, 0.13, 0.95)
	bg.border_color = COL_BORDER_SOFT
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(int(h * 0.5))
	var grad: Gradient = Gradient.new()
	grad.set_color(0, col_a)
	grad.set_color(1, col_b)
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 4
	var fg: StyleBoxTexture = StyleBoxTexture.new()
	fg.texture = tex
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	# Al entrar al árbol el tamaño se infla con el alto de fuente por defecto; se fija de nuevo.
	bar.ready.connect(func() -> void: bar.size = Vector2(w, h))
	return bar


func _tex(file_name: String) -> Texture2D:
	var path: String = HUD_DIR + file_name
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _texture_rect(tex: Texture2D) -> TextureRect:
	var tr_node: TextureRect = TextureRect.new()
	tr_node.texture = tex
	tr_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr_node


func _polaroid(tex: Texture2D, rect: Rect2) -> Panel:
	var frame: Panel = Panel.new()
	frame.position = rect.position
	frame.size = rect.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#f3efe6")
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 5
	frame.add_theme_stylebox_override("panel", sb)
	var pic: TextureRect = _texture_rect(tex)
	pic.position = Vector2(3.0, 3.0)
	pic.size = rect.size - Vector2(6.0, 6.0)
	frame.add_child(pic)
	return frame


# --------------------------------------------------------------------------- construcción

func _build_character_cards() -> void:
	var defs: Array[Dictionary] = [
		{"id": InputRouter.CHAR_MAXIMO, "key": "1", "name": "CHAR_MAXIMO", "portrait": "portrait_maximo.png", "icon": "icon_flashlight.png"},
		{"id": InputRouter.CHAR_CONSTANTINO, "key": "2", "name": "CHAR_CONSTANTINO", "portrait": "portrait_constantino.png", "icon": "icon_flashlight.png"},
		{"id": "tiimo", "key": "V", "name": "CHAR_TIIMO", "portrait": "portrait_tiimo.png", "icon": "icon_bone.png"},
	]
	var y: float = 12.0
	for d: Dictionary in defs:
		var card: Control = Control.new()
		card.name = "Card_" + str(d["id"])
		card.position = Vector2(12.0, y)
		card.size = Vector2(318.0, 92.0)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)

		var panel: Panel = Panel.new()
		panel.position = Vector2(48.0, 6.0)
		panel.size = Vector2(270.0, 82.0)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_BORDER))
		card.add_child(panel)

		card.add_child(_polaroid(_tex(str(d["portrait"])), Rect2(0.0, 0.0, 74.0, 90.0)))

		var name_l: Label = _label("", 17)
		name_l.position = Vector2(84.0, 8.0)
		card.add_child(name_l)

		var stat_l: Label = _label("", 12, COL_TEXT_MUTED, 2)
		stat_l.position = Vector2(84.0, 31.0)
		card.add_child(stat_l)

		var pct_l: Label = _label("", 12, COL_TEXT_MUTED, 2)
		pct_l.position = Vector2(196.0, 31.0)
		pct_l.size = Vector2(62.0, 16.0)
		pct_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.add_child(pct_l)

		var is_dog: bool = str(d["id"]) == "tiimo"
		var bar: ProgressBar = _gradient_bar(174.0, 9.0, COL_BOND_A if is_dog else COL_COURAGE_A, COL_BOND_B if is_dog else COL_COURAGE_B)
		bar.position = Vector2(84.0, 50.0)
		card.add_child(bar)

		var status_l: Label = _label("", 14, COL_TEXT, 2)
		status_l.position = Vector2(84.0, 62.0)
		status_l.size = Vector2(178.0, 20.0)
		status_l.clip_text = true
		card.add_child(status_l)

		var icon_box: Panel = Panel.new()
		icon_box.position = Vector2(266.0, 22.0)
		icon_box.size = Vector2(44.0, 44.0)
		icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_box.add_theme_stylebox_override("panel", _box(COL_PANEL_DARK, COL_BORDER, 2, 6))
		card.add_child(icon_box)
		var icon: TextureRect = _texture_rect(_tex(str(d["icon"])))
		icon.position = Vector2(3.0, 3.0)
		icon.size = Vector2(38.0, 38.0)
		icon_box.add_child(icon)
		var icon_badge: Label = _label("", 11, COL_TEXT, 3)
		icon_badge.position = Vector2(0.0, 28.0)
		icon_badge.size = Vector2(42.0, 14.0)
		icon_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		icon_box.add_child(icon_badge)

		_cards[str(d["id"])] = {
			"def": d, "panel": panel, "name": name_l, "stat": stat_l, "pct": pct_l,
			"bar": bar, "status": status_l, "icon": icon, "badge": icon_badge,
		}
		y += 98.0


func _build_center_banner() -> void:
	var root: Control = Control.new()
	root.name = "CenterBanner"
	_anchor(root, Control.PRESET_CENTER_TOP, Vector2(0.0, 0.0), Vector2.ZERO)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var title_panel: PanelContainer = _centered_panel(root, 360.0, 6.0, 36.0)
	_banner_title = _label("", 19)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_panel.add_child(_banner_title)

	var sub_panel: PanelContainer = _centered_panel(root, 270.0, 40.0, 28.0)
	_banner_sub = _label("", 15)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_panel.add_child(_banner_sub)

	_banner_pill_panel = _centered_panel(root, 230.0, 70.0, 26.0)
	_banner_pill = _label("", 14)
	_banner_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_pill_panel.add_child(_banner_pill)

	_banner_objective = _label("", 14, COL_TEXT, 4)
	_banner_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_objective.position = Vector2(-260.0, 99.0)
	_banner_objective.size = Vector2(520.0, 20.0)
	root.add_child(_banner_objective)


func _centered_panel(parent: Control, w: float, top: float, h: float) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.position = Vector2(-w * 0.5, top)
	p.size = Vector2(w, h)
	p.custom_minimum_size = Vector2(w, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = _box(COL_PANEL, COL_BORDER)
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func _build_streak() -> void:
	_streak_root = Control.new()
	_streak_root.name = "Streak"
	_anchor(_streak_root, Control.PRESET_TOP_RIGHT, Vector2(-300.0, 4.0), Vector2(290.0, 140.0))
	_streak_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_streak_root)

	var burst: Burst = Burst.new()
	burst.name = "Burst"
	burst.position = Vector2(4.0, 0.0)
	burst.size = Vector2(270.0, 96.0)
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak_root.add_child(burst)

	var title: Label = _label(tr("HUD_STREAK_TITLE"), 19, COL_TEXT, 5)
	title.name = "Title"
	title.position = Vector2(46.0, 22.0)
	title.size = Vector2(140.0, 50.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("line_spacing", -6)
	title.rotation = deg_to_rad(-6.0)
	_streak_root.add_child(title)

	_streak_mult = _label("x1.0", 36, Color("#fde047"), 7)
	_streak_mult.position = Vector2(180.0, 18.0)
	_streak_mult.rotation = deg_to_rad(-6.0)
	_streak_root.add_child(_streak_mult)

	_streak_bar = _gradient_bar(222.0, 11.0, COL_COURAGE_A, COL_COURAGE_B)
	_streak_bar.position = Vector2(50.0, 96.0)
	_streak_root.add_child(_streak_bar)

	_exp_label = _label("", 15, COL_TEXT, 4)
	_exp_label.position = Vector2(50.0, 110.0)
	_exp_label.size = Vector2(222.0, 20.0)
	_exp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_streak_root.add_child(_exp_label)


func _build_hotbar() -> void:
	var defs: Array[Dictionary] = [
		{"id": "bolitas", "icon": "icon_bolitas.png", "name": "TRAP_BOLITAS"},
		{"id": "silla", "icon": "icon_silla.png", "name": "TRAP_SILLA"},
		{"id": "detergente", "icon": "icon_detergente.png", "name": "TRAP_DETERGENTE"},
		{"id": "pilas", "icon": "icon_pilas.png", "name": "HUD_ITEM_BATTERY"},
		{"id": "pizza", "icon": "icon_pizza.png", "name": "HUD_ITEM_PIZZA"},
	]
	var root: Control = Control.new()
	root.name = "Hotbar"
	_anchor(root, Control.PRESET_BOTTOM_LEFT, Vector2(14.0, -90.0), Vector2.ZERO)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var x: float = 0.0
	for d: Dictionary in defs:
		var slot: Panel = Panel.new()
		slot.position = Vector2(x, 0.0)
		slot.size = Vector2(58.0, 58.0)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(slot)
		var icon: TextureRect = _texture_rect(_tex(str(d["icon"])))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(5.0, 4.0)
		icon.size = Vector2(48.0, 48.0)
		slot.add_child(icon)
		var count_l: Label = _label("", 14, COL_TEXT, 4)
		count_l.position = Vector2(0.0, 36.0)
		count_l.size = Vector2(54.0, 18.0)
		count_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slot.add_child(count_l)
		var name_l: Label = _label(tr(str(d["name"])), 12, COL_TEXT, 3)
		name_l.position = Vector2(x - 8.0, 60.0)
		name_l.size = Vector2(74.0, 16.0)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(name_l)
		_slots[str(d["id"])] = {"def": d, "slot": slot, "icon": icon, "count": count_l, "name": name_l}
		x += 66.0

	var hint: Label = _label("[Z]", 12, COL_TEXT_MUTED, 3)
	hint.name = "CycleHint"
	hint.position = Vector2(0.0, -18.0)
	root.add_child(hint)


func _build_pause_tab() -> void:
	_pause_panel = PanelContainer.new()
	_pause_panel.name = "PauseTab"
	_pause_panel.custom_minimum_size = Vector2(270.0, 30.0)
	_anchor(_pause_panel, Control.PRESET_CENTER_BOTTOM, Vector2(-135.0, -30.0), Vector2(270.0, 30.0))
	_pause_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pause_panel)
	_pause_label = _label("", 15)
	_pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_panel.add_child(_pause_label)


func _build_skills_panel() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SkillsPanel"
	panel.custom_minimum_size = Vector2(202.0, 172.0)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_anchor(panel, Control.PRESET_BOTTOM_RIGHT, Vector2(-214.0, -186.0), Vector2(202.0, 172.0))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = _box(COL_PANEL, COL_BORDER)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)
	_skills_header = _label("", 17)
	vb.add_child(_skills_header)

	for i: int in range(5):
		var row: PanelContainer = PanelContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rsb: StyleBoxFlat = _box(COL_PANEL_DARK, COL_BORDER_SOFT, 1, 5)
		rsb.shadow_size = 0
		rsb.content_margin_left = 4.0
		rsb.content_margin_top = 1.0
		rsb.content_margin_bottom = 1.0
		row.add_theme_stylebox_override("panel", rsb)
		vb.add_child(row)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(hb)
		var key_panel: PanelContainer = PanelContainer.new()
		key_panel.custom_minimum_size = Vector2(22.0, 20.0)
		key_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ksb: StyleBoxFlat = StyleBoxFlat.new()
		ksb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		ksb.border_color = COL_TEXT_MUTED
		ksb.set_border_width_all(1)
		ksb.set_corner_radius_all(3)
		ksb.content_margin_left = 3.0
		ksb.content_margin_right = 3.0
		key_panel.add_theme_stylebox_override("panel", ksb)
		hb.add_child(key_panel)
		var key_l: Label = _label("", 12, COL_TEXT, 2)
		key_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_panel.add_child(key_l)
		var text_l: Label = _label("", 14, COL_TEXT, 2)
		hb.add_child(text_l)
		_skill_rows.append({"key": key_l, "text": text_l})

	# Retratos del compañero y de Tiimo, a la izquierda del panel (como en el diseño).
	var partner_root: Control = Control.new()
	partner_root.name = "PartnerPortraits"
	_anchor(partner_root, Control.PRESET_BOTTOM_RIGHT, Vector2(-344.0, -90.0), Vector2.ZERO)
	partner_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(partner_root)
	for i: int in range(2):
		var frame: Panel = Panel.new()
		frame.position = Vector2(float(i) * 62.0, 0.0)
		frame.size = Vector2(56.0, 56.0)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fsb: StyleBoxFlat = _box(COL_GOLD if i == 0 else Color("#cbd5e1"), COL_PANEL_DARK, 2, 6)
		frame.add_theme_stylebox_override("panel", fsb)
		partner_root.add_child(frame)
		var pic: TextureRect = _texture_rect(null)
		pic.position = Vector2(3.0, 3.0)
		pic.size = Vector2(50.0, 50.0)
		frame.add_child(pic)
		_partner_portraits.append(pic)
	_partner_label = _label("", 12, COL_TEXT, 3)
	_partner_label.position = Vector2(-20.0, 58.0)
	_partner_label.size = Vector2(158.0, 16.0)
	_partner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	partner_root.add_child(_partner_label)


# --------------------------------------------------------------------------- refresco

## Refresca textos que dependen del idioma o del modo (llamado por prototype_hud en cada cambio).
func refresh() -> void:
	if _streak_root != null:
		var title: Label = _streak_root.get_node_or_null("Title") as Label
		if title != null:
			title.text = tr("HUD_STREAK_TITLE")
	for sid: String in _slots:
		var s: Dictionary = _slots[sid]
		(s["name"] as Label).text = tr(str((s["def"] as Dictionary)["name"]))
	_refresh_dynamic()


func _refresh_dynamic() -> void:
	var active_id: String = InputRouter.active_character_id if InputRouter.is_ready else InputRouter.CHAR_MAXIMO
	_refresh_cards(active_id)
	_refresh_banner()
	_refresh_streak()
	_refresh_hotbar(active_id)
	_refresh_pause()
	_refresh_skills(active_id)


func _find_twin(char_id: String) -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter and (node as BaseCharacter).character_id == char_id:
			return node as BaseCharacter
	return null


func _twin_status(twin: BaseCharacter, char_id: String) -> String:
	if GameState.is_ready and bool(GameState.captured_twins.get(char_id, false)):
		return tr("HUD_CAPTURED")
	if twin == null:
		return ""
	if twin.is_being_carried:
		return tr("HUD_BEING_CARRIED")
	if twin.is_paralyzed:
		return tr("HUD_PARALYZED")
	if twin.is_hyperfocused:
		return tr("HUD_HYPERFOCUS")
	if twin.is_carrying_chair:
		return tr("HUD_CARRYING_CHAIR")
	if twin.is_hidden:
		return tr("HUD_HIDDEN")
	if twin.is_sneaking:
		return tr("HUD_STATE_SNEAKING")
	var controlled: bool = InputRouter.is_character_controlled(char_id) if InputRouter.is_ready else char_id == InputRouter.CHAR_MAXIMO
	return tr("HUD_ACTIVE") if controlled else tr("HUD_STANDBY")


func _refresh_cards(active_id: String) -> void:
	for cid: String in _cards:
		var c: Dictionary = _cards[cid]
		var d: Dictionary = c["def"]
		(c["name"] as Label).text = "[%s] %s" % [str(d["key"]), tr(str(d["name"])).to_upper()]
		var panel: Panel = c["panel"]
		var is_active: bool = cid == active_id
		if InputRouter.is_ready and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL and cid != "tiimo":
			is_active = true
		var sb: StyleBoxFlat = _box(COL_PANEL, COL_GOLD if is_active else COL_BORDER, 3 if is_active else 2)
		if is_active:
			sb.shadow_color = Color(0.95, 0.71, 0.2, 0.45)
			sb.shadow_size = 7
		panel.add_theme_stylebox_override("panel", sb)

		if cid == "tiimo":
			var lvl: int = GameState.tiimo_bond_level if GameState.is_ready else 0
			var pts: int = GameState.tiimo_bond_points if GameState.is_ready else 0
			var thr: int = maxi(1, GameState.tiimo_bond_threshold if GameState.is_ready else 100)
			(c["stat"] as Label).text = tr("HUD_BOND_LEVEL") % lvl
			(c["pct"] as Label).text = "" if lvl >= 1 else "%d/%d" % [pts, thr]
			(c["bar"] as ProgressBar).value = 100.0 if lvl >= 1 else clampf(100.0 * float(pts) / float(thr), 0.0, 100.0)
			(c["status"] as Label).text = tr("HUD_TIIMO_TRUCE") if lvl >= 1 else tr("HUD_TIIMO_JEALOUS")
			(c["badge"] as Label).text = ""
			continue

		var twin: BaseCharacter = _find_twin(cid)
		var courage: float = 100.0 - (twin.fear_level if twin != null else 0.0)
		(c["stat"] as Label).text = tr("HUD_COURAGE")
		(c["pct"] as Label).text = "%d%%" % int(round(courage))
		(c["bar"] as ProgressBar).value = courage
		var status: String = _twin_status(twin, cid)
		if GameState.is_ready and bool(GameState.captured_twins.get(cid, false)):
			var hud: Node = get_parent()
			var timers: Dictionary = hud.get("_rescue_timers") if hud != null and hud.get("_rescue_timers") != null else {}
			status = "%s %ds" % [status, int(ceil(float(timers.get(cid, 0.0))))]
		(c["status"] as Label).text = status
		var fl_on: bool = twin.is_flashlight_on if twin != null else true
		var icon: TextureRect = c["icon"]
		icon.modulate = Color.WHITE if fl_on else Color(0.45, 0.48, 0.55, 1.0)
		(c["badge"] as Label).text = "%d%%" % int(ceil(twin.battery_level)) if twin != null else ""


func _fmt_time(seconds: float) -> String:
	var s: int = maxi(0, int(ceil(seconds)))
	return "%02d:%02d" % [s / 60, s % 60]


func _refresh_banner() -> void:
	if _banner_title == null:
		return
	var phase: String = GameState.phase if GameState.is_ready else GameState.PHASE_MENU
	var total_th: int = GameState.total_thieves if GameState.is_ready else 2
	var routed_th: int = GameState.routed_thieves if GameState.is_ready else 0
	var remaining: int = maxi(0, total_th - routed_th)
	_banner_title.text = tr("HUD_ACT1_TITLE")
	var pill_text: String = ""
	var objective: String = ""
	match phase:
		GameState.PHASE_PREP:
			if GameState.tutorial_active:
				_banner_sub.text = tr("HUD_PHASE_TUTORIAL") % [GameState.tutorial_step_index, GameState.tutorial_total_steps]
			else:
				_banner_sub.text = tr("HUD_PHASE_PREP").to_upper()
				pill_text = "⏱ " + tr("HUD_PREP_COUNTDOWN") % _fmt_time(prep_remaining)
			objective = tr("HUD_OBJECTIVE_PREP")
		GameState.PHASE_SIEGE:
			_banner_sub.text = "%s  •  %s %d/%d" % [tr("HUD_PHASE_SIEGE").to_upper(), tr("HUD_THIEVES_LEFT"), remaining, total_th]
			objective = tr("HUD_OBJECTIVE_SIEGE")
		GameState.PHASE_CLEANUP:
			_banner_sub.text = tr("HUD_PHASE_CLEANUP") % int(ceil(GameState.cleanup_remaining))
		GameState.PHASE_VICTORY:
			_banner_sub.text = tr("HUD_PHASE_VICTORY")
		GameState.PHASE_DEFEAT:
			_banner_sub.text = tr("HUD_PHASE_DEFEAT")
		_:
			_banner_sub.text = ""
	_banner_pill.text = pill_text
	_banner_pill_panel.visible = not pill_text.is_empty()
	_banner_objective.text = objective
	_banner_objective.position.y = 99.0 if _banner_pill_panel.visible else 72.0


func _refresh_streak() -> void:
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	var mult: float = 1.0
	var timer: float = 0.0
	if prog != null:
		if prog.has_method("get_current_multiplier"):
			mult = float(prog.call("get_current_multiplier"))
		timer = float(prog.get("streak_timer")) if prog.get("streak_timer") != null else 0.0
		if prog.get("streak_window_seconds") != null:
			_streak_window = maxf(0.1, float(prog.get("streak_window_seconds")))
		if int(prog.get("streak_count")) <= 0:
			timer = 0.0
	_streak_mult.text = "x%.1f" % mult
	_streak_bar.value = clampf(100.0 * timer / _streak_window, 0.0, 100.0)
	var burst: Burst = _streak_root.get_node_or_null("Burst") as Burst
	if burst != null:
		var target: float = clampf((mult - 1.0) / 1.5, 0.0, 1.0)
		if absf(burst.intensity - target) > 0.01:
			burst.intensity = lerpf(burst.intensity, target, 0.2)
			burst.queue_redraw()
	_streak_root.modulate.a = 1.0 if timer > 0.0 else 0.82
	_exp_label.text = tr("HUD_EXP_LABEL") % (GameState.session_exp if GameState.is_ready else 0)


func _refresh_hotbar(active_id: String) -> void:
	var twin: BaseCharacter = _find_twin(active_id)
	for sid: String in _slots:
		var s: Dictionary = _slots[sid]
		var count_text: String = ""
		var available: bool = true
		var selected: bool = false
		match sid:
			"silla":
				selected = twin != null and twin.is_carrying_chair
				available = selected
			"pilas":
				count_text = "%d%%" % int(ceil(twin.battery_level)) if twin != null else ""
				available = twin != null and twin.battery_level > 0.5
			"pizza":
				# Las cargas de pedo son de Constantino (la pizza las recarga para los dos).
				var con: BaseCharacter = _find_twin(InputRouter.CHAR_CONSTANTINO)
				var charges: int = con.fart_charges if con != null else 0
				count_text = "x%d" % charges
				available = charges > 0
			_:
				var n: int = twin.get_pocket_count(sid) if twin != null else 0
				count_text = "x%d" % n
				available = n > 0
				selected = twin != null and twin.selected_trap_id == sid and not twin.is_carrying_chair
		(s["count"] as Label).text = count_text
		(s["icon"] as TextureRect).modulate = Color.WHITE if available else Color(0.5, 0.53, 0.6, 0.75)
		var sb: StyleBoxFlat = _box(COL_PANEL, COL_GOLD if selected else COL_BORDER, 3 if selected else 2, 7)
		(s["slot"] as Panel).add_theme_stylebox_override("panel", sb)


func _refresh_pause() -> void:
	var active: bool = InputRouter.is_ready and InputRouter.is_tactical_slowmo
	_pause_label.text = tr("HUD_SLOWMO_ACTIVE") if active else tr("HUD_TACTICAL_PAUSE")
	var sb: StyleBoxFlat = _box(Color(0.05, 0.35, 0.5, 0.95) if active else COL_PANEL, Color("#38bdf8") if active else COL_BORDER)
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	_pause_panel.add_theme_stylebox_override("panel", sb)


func _refresh_skills(active_id: String) -> void:
	var is_con: bool = active_id == InputRouter.CHAR_CONSTANTINO
	var twin: BaseCharacter = _find_twin(active_id)
	_skills_header.text = tr("CHAR_CONSTANTINO" if is_con else "CHAR_MAXIMO").to_upper()
	var charges: int = twin.fart_charges if twin != null else 3
	var rows: Array = [
		["Q", tr("HUD_SKILL_Q_CON") if is_con else tr("HUD_SKILL_Q_MAX")],
		["E", tr("HUD_SKILL_E")],
		["R", tr("HUD_SKILL_R_CON") % charges if is_con else tr("HUD_SKILL_R_MAX")],
		["F", tr("HUD_SKILL_F")],
		["N", tr("HUD_SKILL_N")],
	]
	for i: int in range(mini(rows.size(), _skill_rows.size())):
		(_skill_rows[i]["key"] as Label).text = str(rows[i][0])
		(_skill_rows[i]["text"] as Label).text = str(rows[i][1])

	var partner_id: String = InputRouter.CHAR_MAXIMO if is_con else InputRouter.CHAR_CONSTANTINO
	if _partner_portraits.size() >= 2:
		_partner_portraits[0].texture = _tex("portrait_maximo.png" if partner_id == InputRouter.CHAR_MAXIMO else "portrait_constantino.png")
		_partner_portraits[1].texture = _tex("portrait_tiimo.png")
	if _partner_label != null:
		var follow: bool = not InputRouter.is_ready or InputRouter.partner_mode == InputRouter.PARTNER_FOLLOW
		var partner_key: String = "CHAR_MAXIMO" if partner_id == InputRouter.CHAR_MAXIMO else "CHAR_CONSTANTINO"
		_partner_label.text = "%s / %s" % [tr(partner_key).to_upper(), tr("CHAR_TIIMO").to_upper()]
		_partner_label.tooltip_text = tr("HUD_PARTNER_FOLLOW") if follow else tr("HUD_PARTNER_STAY")
