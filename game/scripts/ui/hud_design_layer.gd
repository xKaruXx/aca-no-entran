class_name HudDesignLayer
extends Control
## HUD de juego según design/HUB.jpeg: tarjetas de personaje (retrato + coraje + estado),
## banner central de acto/oleada, racha de travesuras, barra de ítems, pausa táctica y panel de habilidades.
## Lee el estado directamente de GameState / InputRouter / personajes; lo refresca prototype_hud.gd.

const Glyph := preload("res://scripts/ui/control_glyph.gd")
const PLAYER_COLORS := [Color("#71d1ff"), Color("#ff9988")]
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
var _arrival: Panel
var _arrival_caption: Label
var _arrival_clock: Label
var _arrival_bar: ProgressBar
var _arrival_style: StyleBoxFlat
var _streak_root: Control = null
var _streak_mult: Label = null
var _streak_bar: ProgressBar = null
var _exp_label: Label = null
var _slots: Dictionary = {}
var _pause_panel: PanelContainer = null
var _cycle_hint: Label
var _dog_bar: Label
var _rc_bar: Label
var _courier_tip_shown := false
var _tips: Dictionary = {}
var _belts: Dictionary = {}
var _guide_keys := {}
var _map := preload("res://scripts/ui/floor_map.gd").new()
var _note := preload("res://scripts/ui/twin_note.gd").new()
var _compact_coop := false
var _map_open := false
var _help_time := 9.
var _bond_time := 0.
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


var _tunnel := ColorRect.new()
var _focus_material := ShaderMaterial.new()
var _focus_strength := 0.0
var _noise := ""
var _noise_time := 0.0
var _hose_hint := 0.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Detrás de las tarjetas. La cámara compartida siempre conserva la periferia.
	_focus_material.shader = preload("res://shaders/hyperfocus.gdshader")
	_tunnel.material = _focus_material
	_tunnel.mouse_filter = MOUSE_FILTER_IGNORE
	_tunnel.hide()
	add_child(_tunnel)
	_tunnel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_font = _make_font()
	EventBus.approach_heard.connect(func(room: String):
		_noise = tr("HOUSE_SOUND") % room
		_noise_time = 3.1)
	EventBus.phase_changed.connect(func(_phase: String):
		_noise_time = 0.
		_hose_hint = 0.)
	EventBus.interactable_used.connect(func(kind: String,_id: String,_at: Vector3):
		if kind == "workshop_manual":
			_hose_hint = 8.
		elif kind == "manguera":
			_hose_hint = 0.)
	_build_character_cards()
	_build_center_banner()
	_build_streak()
	add_child(_map)
	_build_hotbar()
	_build_belts()
	_dog_bar = _label("",15,COL_TEXT,2)
	_dog_bar.name = "TiimoActions"
	_dog_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dog_bar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dog_bar.add_theme_stylebox_override("normal",_box(Color("#122135d7"),COL_GOLD,1,9))
	add_child(_dog_bar)
	Glyph.attach(_dog_bar,20)
	_rc_bar = _label("",15,COL_TEXT,2)
	_rc_bar.name = "RCControls"
	_rc_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rc_bar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rc_bar.add_theme_stylebox_override("normal",_box(Color("#122135e3"),Color("#ff9351"),1,9))
	_rc_bar.hide()
	add_child(_rc_bar)
	Glyph.attach(_rc_bar,20)
	_build_pause_tab()
	_build_skills_panel()
	add_child(_note)
	_layout(false)
	EventBus.phase_changed.connect(_reset_guide)
	EventBus.coop_mode_changed.connect(_reset_guide)
	EventBus.tiimo_bond_changed.connect(func(points: int,_level: int,_threshold: int): _bond_time = 4. if points > 0 else 0.)
	Input.joy_connection_changed.connect(_remove_pad)
	get_window().focus_exited.connect(func(): _guide_keys.clear())
	refresh()


func _remove_pad(device: int, connected: bool) -> void:
	if not connected:
		_guide_keys.erase(device)
	_help_time = 9.


func _reset_guide(_value: String) -> void:
	_guide_keys.clear()
	_help_time = 9.


func _input(event: InputEvent) -> void:
	# En solitario LB y Tab siguen reservados para cambiar de hermano.
	if InputRouter.coop_mode != InputRouter.MODE_2P_LOCAL:
		return
	var source := -1
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_LEFT_SHOULDER:
		source = event.device
		if source not in [InputRouter.pad_for("maximo"), InputRouter.pad_for("constantino")]:
			return
	elif not (event is InputEventKey and event.keycode == KEY_TAB and not event.is_echo()):
		return
	if not event.is_pressed():
		_guide_keys.erase(source)
		_help_time = 2.
	elif is_visible_in_tree() and GameState.phase in [GameState.PHASE_PREP, GameState.PHASE_SIEGE, GameState.PHASE_CLEANUP]:
		_guide_keys[source] = true
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		_guide_keys.clear()
		return
	_noise_time = maxf(0.0, _noise_time-delta)
	if not GameState.is_notebook_open:
		_hose_hint = maxf(0.,_hose_hint-delta)
	_bond_time = maxf(0.,_bond_time-delta)
	_help_time = maxf(0.,_help_time-delta)
	_update_tips(delta)
	_refresh_dynamic()
	var solo := InputRouter.coop_mode == InputRouter.MODE_1P
	var twin := _find_twin(InputRouter.CHAR_MAXIMO) if solo else null
	var focused := twin != null and twin.is_controlled and twin.tunnel_vision()
	_focus_strength = move_toward(_focus_strength, 0.82 if focused else 0.0, delta * 3.6) if solo else 0.0
	var camera := get_viewport().get_camera_3d()
	_tunnel.visible = _focus_strength > 0 and twin != null and camera != null and size.y > 0
	if _tunnel.visible:
		var point := camera.unproject_position(twin.global_position + Vector3.UP)
		_focus_material.set_shader_parameter("center", point / size)
		_focus_material.set_shader_parameter("aspect", size.aspect())
		_focus_material.set_shader_parameter("strength", _focus_strength)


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
	for d: Dictionary in defs:
		var card: Control = Control.new()
		card.name = "Card_" + str(d["id"])
		card.size = Vector2(254, 68)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)

		var panel: Panel = Panel.new()
		panel.position = Vector2(20, 0)
		panel.size = Vector2(234, 68)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", _box(COL_PANEL, COL_BORDER))
		card.add_child(panel)

		var pic := _polaroid(_tex(str(d["portrait"])), Rect2(0, 2, 52, 64))
		card.add_child(pic)

		var name_l: Label = _label("", 15)
		name_l.position = Vector2(59, 3)
		card.add_child(name_l)
		Glyph.attach(name_l)

		var stat_l: Label = _label("", 12, COL_TEXT_MUTED, 2)
		stat_l.position = Vector2(59, 20)
		card.add_child(stat_l)

		var pct_l: Label = _label("", 12, COL_TEXT_MUTED, 2)
		pct_l.position = Vector2(136, 20)
		pct_l.size = Vector2(62.0, 16.0)
		pct_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.add_child(pct_l)

		var is_dog: bool = str(d["id"]) == "tiimo"
		var bar: ProgressBar = _gradient_bar(139, 6, COL_BOND_A if is_dog else COL_COURAGE_A, COL_BOND_B if is_dog else COL_COURAGE_B)
		bar.position = Vector2(59, 36)
		card.add_child(bar)

		var status_l: Label = _label("", 14, COL_TEXT, 2)
		status_l.position = Vector2(59, 44)
		status_l.size = Vector2(189, 20)
		status_l.clip_text = true
		card.add_child(status_l)
		Glyph.attach(status_l,19)

		var icon_box: Panel = Panel.new()
		icon_box.position = Vector2(205, 4)
		icon_box.size = Vector2(42, 38)
		icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_box.add_theme_stylebox_override("panel", _box(COL_PANEL_DARK, COL_BORDER, 2, 6))
		card.add_child(icon_box)
		var icon: TextureRect = _texture_rect(_tex(str(d["icon"])))
		icon.position = Vector2(6, 1)
		icon.size = Vector2(30, 30)
		icon_box.add_child(icon)
		var icon_badge: Label = _label("", 11, COL_TEXT, 3)
		icon_badge.position = Vector2(-3, 22)
		icon_badge.size = Vector2(42.0, 14.0)
		icon_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		icon_box.add_child(icon_badge)

		_cards[str(d["id"])] = {
			"root": card,
			"def": d, "panel": panel, "name": name_l, "stat": stat_l, "pct": pct_l,
			"bar": bar, "status": status_l, "icon": icon, "badge": icon_badge,
		}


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

	_arrival = Panel.new()
	_arrival.name = "ArrivalCountdown"
	_arrival.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrival.position = Vector2(-150, 71)
	_arrival.size = Vector2(300, 49)
	_arrival_style = _box(COL_PANEL_DARK, COL_GOLD, 2, 9)
	_arrival.add_theme_stylebox_override("panel", _arrival_style)
	root.add_child(_arrival)
	_arrival_caption = _label("", 16, COL_TEXT, 1)
	_arrival_caption.position = Vector2(10, 8)
	_arrival_caption.size = Vector2(188, 23)
	_arrival_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_arrival_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrival.add_child(_arrival_caption)
	_arrival_clock = _label("", 27, COL_TEXT, 1)
	_arrival_clock.position = Vector2(201, 3)
	_arrival_clock.size = Vector2(88, 34)
	_arrival_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrival.add_child(_arrival_clock)
	_arrival_bar = _gradient_bar(272., 5., Color.WHITE, Color.WHITE)
	_arrival_bar.position = Vector2(14, 36)
	_arrival_bar.step = .01
	_arrival.add_child(_arrival_bar)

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
	for id in GameState.TRAP_ORDER:
		var cfg := ConfigLoader.get_trap_config(id)
		if cfg.has("act"):
			defs.append({"id":id, "icon":"icon_"+id+".svg", "name":cfg.display_name_key, "act":cfg.act})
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
		_slots[str(d["id"])] = {"def": d, "slot": slot, "icon": icon, "count": count_l, "name": name_l, "marker": _selection_mark(slot,COL_GOLD)}
		x += 66.0

	_cycle_hint = _label("", 14, COL_TEXT_MUTED, 3)
	_cycle_hint.name = "CycleHint"
	_cycle_hint.position = Vector2(0.0, -22.0)
	add_child(_cycle_hint)
	Glyph.attach(_cycle_hint)
	for i in 2:
		var label := _label("",16,PLAYER_COLORS[i],2)
		label.position = Vector2(0,-82+i*29)
		label.add_theme_stylebox_override("normal",_box(COL_PANEL_DARK,PLAYER_COLORS[i],1,5))
		add_child(label)
		Glyph.attach(label)
		label.hide()
		_tips[InputRouter.PLAYABLE_IDS[i]] = {"label":label, "left":0., "id":"", "index":i}
	EventBus.trap_selected_changed.connect(_hint_trap)
	EventBus.phase_changed.connect(_reset_tips)


func _selection_mark(slot: Panel, color: Color) -> Label:
	var mark := _label("▶",13,color,4)
	mark.position = Vector2(-2,-4)
	slot.add_child(mark)
	return mark


# Una fila por hermano. El nombre y el botón siempre quedan del lado exterior.
func _build_belts() -> void:
	for i in 2:
		var cid := InputRouter.PLAYABLE_IDS[i]
		var belt := HBoxContainer.new()
		belt.name = "Belt_" + cid
		belt.mouse_filter = MOUSE_FILTER_IGNORE
		belt.add_theme_constant_override("separation",4)
		belt.alignment = BoxContainer.ALIGNMENT_BEGIN if i == 0 else BoxContainer.ALIGNMENT_END
		add_child(belt)
		_anchor(belt, PRESET_BOTTOM_LEFT if i == 0 else PRESET_BOTTOM_RIGHT, Vector2(12 if i==0 else -452,-49), Vector2(440,39))
		var info := _label("",15,PLAYER_COLORS[i],2)
		info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_stylebox_override("normal", _box(Color("#122135bb"),PLAYER_COLORS[i],1,6))
		Glyph.attach(info)
		belt.add_child(info)
		var icons := {}
		var items := GameState.TRAP_ORDER.duplicate()
		items.append("silla")
		if i == 1:
			items.append("pizza")
			items.reverse()
		for id in items:
			var tile := Panel.new()
			tile.name = id
			tile.custom_minimum_size = Vector2(39,39)
			tile.mouse_filter = MOUSE_FILTER_IGNORE
			tile.add_theme_stylebox_override("panel",_box(Color("#122135ab"),COL_BORDER_SOFT,1,6))
			var art := _texture_rect(_slots[id].icon.texture)
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art.position = Vector2(3,2)
			art.size = Vector2(33,33)
			tile.add_child(art)
			var amount := _label("",14,COL_TEXT,4)
			amount.position = Vector2(0,20)
			amount.size = Vector2(36,18)
			amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tile.add_child(amount)
			belt.add_child(tile)
			icons[id] = {"tile":tile,"amount":amount,"marker":_selection_mark(tile,PLAYER_COLORS[i])}
		if i == 1:
			belt.move_child(info,-1)
		_belts[cid] = {"root":belt,"info":info,"icons":icons}


func _hands_busy(actor: BaseCharacter) -> bool:
	if not actor:
		return false
	if is_instance_valid(actor._manual):
		return true
	var item := actor._busy_item
	return item and (item.is_in_group("team_lifts") or item.is_in_group("twin_handoffs") or item.is_in_group("bucket_controls") or item.is_in_group("hose_controls") or item.is_in_group("shadow_controls") or item.is_in_group("rc_station"))


func _lift_hint(actor: BaseCharacter) -> String:
	if not actor or not actor.is_controlled:
		return ""
	var action := ""
	if actor._busy_item and actor._busy_item.is_in_group("team_lifts"):
		if actor._busy_item.can_back_out():
			action = "LIFT_STOP"
	elif is_instance_valid(_note.request):
		var shelf := _note.request.lift
		if is_instance_valid(shelf) and shelf.caller==actor:
			action = "LIFT_CANCEL"
	if not action:
		return ""
	return "[%s]  %s" % [InputRouter.key_hint(actor.character_id,"T","9",tr("DPAD_LEFT")),tr(action)]


func _refresh_belts() -> void:
	for cid: String in _belts:
		var actor := _find_twin(cid)
		if not actor:
			continue
		var belt: Dictionary = _belts[cid]
		var hint := _lift_hint(actor)
		var lifting := _hands_busy(actor)
		belt.info.visible = not (lifting or actor.contextual_cycle) or not hint.is_empty()
		var selected := "silla" if actor.is_carrying_chair else actor.selected_trap_id
		var caption := tr("HUD_TRAP_LABEL")
		var index := 0 if cid == InputRouter.CHAR_MAXIMO else 1
		for id: String in belt.icons:
			var tile: Panel = belt.icons[id].tile
			var count := actor.get_pocket_count(id)
			if id == "pizza":
				count = actor.fart_charges
			elif id == "silla":
				count = int(actor.is_carrying_chair)
			var recipe := count == 0 and id in GameState.TRAP_ORDER and actor.can_craft(id)
			tile.visible = not lifting and (count > 0 or recipe)
			if not tile.visible:
				continue
			var chosen := id == selected
			belt.icons[id].marker.visible = chosen
			var border: StyleBoxFlat = tile.get_theme_stylebox("panel")
			var accent: Color = PLAYER_COLORS[index] if chosen else COL_BORDER_SOFT
			if border.border_color != accent:
				border.border_color = accent
				border.set_border_width_all(2 if chosen else 1)
			belt.icons[id].amount.text = "−2" if recipe else ("×%d" % count if id != "silla" else "")
			if chosen:
				caption = _slots[id].name.text
		var key := InputRouter.key_hint(cid,"Z","K","X")
		belt.info.text = caption if actor.is_carrying_chair else "[%s]  %s" % [key,caption]
		if hint:
			belt.info.text = hint


func _layout(coop: bool) -> void:
	_compact_coop = coop
	for i in 2:
		var cid := InputRouter.PLAYABLE_IDS[i]
		var right := coop and i == 1
		var card: Control = _cards[cid].root
		_anchor(card,PRESET_TOP_RIGHT if right else PRESET_TOP_LEFT,Vector2(-266 if right else 12,10 if coop else 10+i*74),Vector2(254,68))
		_belts[cid].root.visible = coop
		var hint: Label = _tips[cid].label
		_anchor(hint,PRESET_BOTTOM_RIGHT if right else PRESET_BOTTOM_LEFT,Vector2(-12 if right else 12,-82 if coop else -198+i*29),Vector2.ZERO)
	var dog: Control = _cards["tiimo"].root
	_anchor(dog,PRESET_CENTER_BOTTOM if coop else PRESET_TOP_LEFT,Vector2(-99,-89) if coop else Vector2(12,158),Vector2(254,68))
	dog.scale = Vector2.ONE * (.78 if coop else 1.)
	get_node("Hotbar").visible = not coop
	_anchor(_cycle_hint,PRESET_BOTTOM_LEFT,Vector2(12,-108),Vector2.ZERO)
	_anchor(_streak_root,PRESET_CENTER_TOP if coop else PRESET_TOP_RIGHT,Vector2(-93,90) if coop else Vector2(-300,4),Vector2(290,140))
	_streak_root.scale = Vector2.ONE * (.66 if coop else 1.)
	var skills := get_node("SkillsPanel") as PanelContainer
	_anchor(skills,PRESET_CENTER if coop else PRESET_BOTTOM_RIGHT,Vector2(-125,-156) if coop else Vector2(-214,-186),Vector2(250,312) if coop else Vector2(202,174))
	skills.grow_vertical = GROW_DIRECTION_BOTH if coop else GROW_DIRECTION_BEGIN
	_banner_title.get_parent().visible = not coop
	_banner_sub.get_parent().position.y = 6 if coop else 40
	_banner_pill_panel.position.y = 36 if coop else 70
	_arrival.position.y = 6 if coop else 71
	_pause_panel.grow_horizontal = GROW_DIRECTION_BOTH


func _reset_tips(phase: String) -> void:
	_courier_tip_shown = false
	for cid in _tips:
		_tips[cid].left = 0.
		if phase == GameState.PHASE_PREP and GameState.act > 1:
			var twin := _find_twin(cid)
			if twin and not twin.pocket_items.is_empty():
				_hint_trap(cid,twin.selected_trap_id)


func _hint_trap(cid: String,id: String) -> void:
	if GameState.act == 1 or cid not in _tips or id not in GameState.TRAP_ORDER:
		return
	_tips[cid].left = 4.5
	_tips[cid].id = id


# Una pista en el espacio de las trampas, sin abrir otra tarjeta durante el asedio.
func _offer_courier() -> void:
	if _courier_tip_shown or GameState.phase != GameState.PHASE_SIEGE or GameState.tiimo_bond_level < 2:
		return
	if GameState.is_notebook_open or _map_open or not InputRouter.tiimo_owner.is_empty():
		return
	for cid in _tips:
		if _tips[cid].left > 0. or not _map.remote_available(cid):
			continue
		var actor := _find_twin(cid)
		var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
		if not actor or not dog or not actor.is_controlled or actor.is_busy or actor.is_carrying_chair or actor.is_paralyzed or actor.is_hidden or actor.is_captured or actor.is_being_carried:
			continue
		if dog._grip_left > 0. or dog._fiambre_distract_timer > 0. or dog.play._carrying or not dog.may_enter(actor.global_position) or not dog.may_enter(dog.global_position):
			continue
		_tips[cid].id = "courier"
		_tips[cid].left = 5.
		_courier_tip_shown = true
		return


func _update_tips(delta: float) -> void:
	_offer_courier()
	for cid in _tips:
		var tip: Dictionary = _tips[cid]
		var label: Label = tip.label
		tip.left = maxf(0.,tip.left-delta)
		var courier: bool = tip.id == "courier"
		if courier and (not InputRouter.tiimo_owner.is_empty() or not _map.remote_available(cid)):
			tip.left = 0.
		label.visible = cid != InputRouter.tiimo_owner and tip.left > 0 and GameState.act > 1 and not GameState.is_notebook_open and not _map_open
		if not label.visible:
			continue
		var actor := _find_twin(cid)
		if _hands_busy(actor) or (actor and actor.contextual_cycle and not courier) or (not _compact_coop and get_tree().has_group("rc_driven")):
			label.hide()
			continue
		var owner_name := "P%d" % (int(tip.index)+1) if InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL else tr("CHAR_"+str(cid).to_upper())
		var hint := InputRouter.key_hint(cid,"3","0",tr("DPAD_DOWN")) if courier else InputRouter.key_hint(cid,"Z","K","X")
		label.text = " %s   [%s]   %s " % [owner_name, hint, tr("HINT_"+str(tip.id).to_upper())]
		label.reset_size()
		if _compact_coop and tip.index == 1:
			label.position.x = size.x - 12 - label.size.x
		label.modulate.a = smoothstep(0.,.45,tip.left)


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
	Glyph.attach(_pause_label)
	_pause_panel.minimum_size_changed.connect(_align_pause)


func _align_pause() -> void:
	_pause_panel.reset_size()
	_pause_panel.position = Vector2((size.x-_pause_panel.size.x)*.5,size.y-_pause_panel.size.y)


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

	for i: int in range(13):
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
		key_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		hb.add_child(key_panel)
		var key_l: Label = _label("", 12, COL_TEXT, 2)
		key_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_panel.add_child(key_l)
		Glyph.attach(key_l,21,"key")
		var text_l: Label = _label("", 14, COL_TEXT, 2)
		text_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_l.clip_text = true
		text_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	var coop := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	if coop != _compact_coop:
		_layout(coop)
	_map_open = coop and not _guide_keys.is_empty()
	var mask := 0
	if _map_open:
		for i in 2:
			if _guide_keys.has(-1) or _guide_keys.has(InputRouter.pad_for(InputRouter.PLAYABLE_IDS[i])):
				mask |= 1 << i
	_map.expanded = mask
	var active_id := InputRouter.CHAR_MAXIMO if coop else InputRouter.active_character_id
	var normal_hint := "[%s] %s" % [InputRouter.key_hint(active_id,"Z","K","X"),tr("HUD_TRAP_LABEL")]
	_cycle_hint.text = normal_hint
	var maximo := _find_twin(InputRouter.CHAR_MAXIMO)
	if maximo and maximo.is_controlled:
		if maximo.spare_parts:
			_cycle_hint.text += "    " + tr("SPARE_COUNT") % maximo.spare_parts
		if maximo.can_craft(maximo.selected_trap_id) and maximo.get_pocket_count(maximo.selected_trap_id)==0:
			_cycle_hint.text += "    " + tr("CRAFT_TRAP").replace("[E]", "["+InputRouter.key_hint("maximo","E","L","A")+"]") % tr("TRAP_"+maximo.selected_trap_id.to_upper()) + " (−2)"
		if not maximo.is_busy and get_tree().has_group("remnants"):
			var scraps := maximo._find_nearest_interactable()
			if scraps and scraps.is_in_group("remnants"):
				_cycle_hint.text = tr("WORKBENCH_HINT") % [InputRouter.key_hint("maximo","Z","K","X"), InputRouter.key_hint("maximo","E","L","A"), scraps.get_prompt_text(maximo).trim_prefix("[E] "), maximo.spare_parts]
	_cycle_hint.visible = not coop or _cycle_hint.text != normal_hint
	var active := maximo if active_id == InputRouter.CHAR_MAXIMO else _find_twin(active_id)
	if _hands_busy(active) or (active and active.contextual_cycle):
		_cycle_hint.hide()
	if not coop:
		var hint := _lift_hint(active)
		if hint:
			_cycle_hint.text = hint
			_cycle_hint.show()
	_cycle_hint.position.y = size.y - (107. if coop else (138. if GameState.act > 1 else 112.))
	_refresh_cards(active_id)
	_refresh_banner()
	_refresh_streak()
	if coop:
		_refresh_belts()
	else:
		_refresh_hotbar(active_id)
	_refresh_dog(coop)
	_refresh_pause()
	get_node("PartnerPortraits").visible = not coop
	get_node("SkillsPanel").visible = not coop or _map_open
	_refresh_rc(coop)
	if not coop or _map_open:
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
	if twin.is_busy:
		if twin._busy_item and twin._busy_item.is_in_group("rc_station") and twin._busy_item.armed:
			return tr("RC_PILOT") % ceili(twin._busy_item.charge)
		if twin._busy_item and twin._busy_item.is_in_group("team_lifts") and twin._busy_item.returning:
			return tr("LIFT_DOWN")
		return tr(twin._busy_label_key) % int(twin.get_busy_progress() * 100.0)
	if twin.is_hyperfocused:
		return tr("HUD_HYPERFOCUS")
	if twin.is_carrying_chair:
		return tr("HUD_CARRYING_CHAIR")
	if twin.is_hidden:
		return tr("HUD_HIDDEN")
	if twin.is_sneaking:
		return tr("HUD_STATE_SNEAKING")
	var room := _map.battery_room(char_id)
	if not room.is_empty() and twin.battery_level <= twin._battery_low_threshold:
		return tr("HUD_ITEM_BATTERY") + "  →  " + tr("ROOM_" + room.to_upper())
	var controlled: bool = InputRouter.is_character_controlled(char_id) if InputRouter.is_ready else char_id == InputRouter.CHAR_MAXIMO
	return tr("HUD_ACTIVE") if controlled else tr("HUD_STANDBY")


func _dog_button(keys: Array, action: String, cd := 0.) -> String:
	var key := InputRouter.key_hint("tiimo",keys[0],keys[1],keys[2])
	return "[%s] %s" % [key, "%ds" % ceili(cd) if cd>0. else tr(action)]


func _refresh_rc(coop: bool) -> void:
	var car := get_tree().get_first_node_in_group("rc_driven")
	_rc_bar.visible = car!=null and not _map_open
	if not _rc_bar.visible:
		return
	var cid := InputRouter.CHAR_CONSTANTINO
	if coop:
		_belts[cid].root.hide()
	else:
		get_node("Hotbar").hide()
		get_node("SkillsPanel").hide()
		_cycle_hint.hide()
	var width := minf(size.x*.5-151.,424.) if coop else 424.
	_anchor(_rc_bar,PRESET_BOTTOM_RIGHT if coop else PRESET_BOTTOM_LEFT,Vector2(-width-12 if coop else 12,-70),Vector2(width,60))
	var top := tr("RC_PILOT") % ceili(car.get_parent().charge)
	var spray := tr("RC_SPRAY") % car.shots
	if car.shots>0 and car.spray_cd>0.:
		spray += " · %.1fs"%car.spray_cd
	var horn := tr("RC_HORN") if car.horn_cd<=0. else "%ds"%ceili(car.horn_cd)
	var keys := [InputRouter.key_hint(cid,"E","L","A"),spray,InputRouter.key_hint(cid,"Q","I","Y"),horn,InputRouter.key_hint(cid,"Shift","M","B"),tr("DOG_BACK")]
	_rc_bar.text = top+"\n"+"[%s] %s     [%s] %s     [%s] %s"%keys


func _refresh_dog(coop: bool) -> void:
	var owner := InputRouter.tiimo_owner
	var dog := get_tree().get_first_node_in_group("tiimo") as TiimoDog
	var playing := not owner.is_empty() and dog != null
	_dog_bar.visible = playing and not _map_open
	get_node("Hotbar").visible = not coop and not playing
	for cid: String in _belts:
		_belts[cid].root.visible = coop and cid!=owner
	if not playing:
		return
	_cycle_hint.hide()
	var right := coop and owner == InputRouter.CHAR_CONSTANTINO
	var width := minf(size.x*.5-151.,476.) if coop else 476.
	_anchor(_dog_bar,PRESET_BOTTOM_RIGHT if right else PRESET_BOTTOM_LEFT,Vector2(-width-12 if right else 12,-70),Vector2(width,60))
	var p := dog.play
	var link := p.nearby_link()
	var action := "DOG_STAIRS"
	var cell := p.cell_hint()
	var tino := _find_twin("constantino")
	if link:
		if link.chute:
			action = "DOG_TUNNEL"
	elif not cell.is_empty():
		action = cell
	elif p._carrying:
		action = "DOG_DROP"
	elif (p.has_radio() and p._radio.global_position.distance_to(dog.global_position)<1.25) or (tino and tino._branch_a>=3 and tino.global_position.distance_to(dog.global_position)<1.65):
		action = "DOG_FETCH"
	elif tino and tino._branch_a>=3:
		action = "DOG_NEAR_TINO"
	var top := ("P2   " if right else "P1   ") if coop else ""
	top += tr("CHAR_TIIMO").to_upper()+"    "+_dog_button(["Q","I","Y"],"DOG_BARK",dog._bark_cd)
	top += "    "+_dog_button(["F","Enter","RT"],"DOG_NOSE",p.nose_cd)
	if p.courier.working():
		var title := tr("DOG_CELL_TAKE" if p.courier.collecting() else "DOG_CELL_GIVE")
		top += "    %s %d%%" % [title, roundi(100. * p.courier.progress())]
	elif action == "DOG_CELL_BRING":
		top += "    " + _map.delivery_caption()
	else:
		top += "    " + _dog_button(["E","L","A"],action)
	var bottom := _dog_button(["3","0",tr("DPAD_DOWN")],"DOG_BACK")
	if link and link.has_lower_exit():
		bottom += "    [%s] + %s" % [InputRouter.key_hint(owner,"Shift","M","B"),_dog_button(["E","L","A"],"DOG_DOWN")]
	else:
		bottom += "    "+_dog_button(["Shift","M","B"],"DOG_STAY")
	if GameState.phase == GameState.PHASE_SIEGE:
		bottom += "    "+_dog_button(["R","O","RB"],"DOG_GRIP",p.grip_cd)
		bottom += "    "+_dog_button(["Z","K","X"],"DOG_MARK",p.mark_cd)
	_dog_bar.text = top+"\n"+bottom


func _refresh_cards(active_id: String) -> void:
	for cid: String in _cards:
		var c: Dictionary = _cards[cid]
		var d: Dictionary = c["def"]
		var key := str(d["key"])
		if cid == "tiimo":
			key = InputRouter.shared_hint("V", "V", tr("DPAD_UP"))
		elif InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL:
			key = "P1" if cid == InputRouter.CHAR_MAXIMO else "P2"
		elif InputRouter.uses_pad(active_id):
			key = "LB" if cid != active_id else "P1"
		(c["name"] as Label).text = (("%s  " if key in ["P1","P2"] else "[%s] ") % key if cid != "tiimo" else "") + tr(str(d["name"])).to_upper()
		var panel: Panel = c["panel"]
		var is_active: bool = cid == active_id or (cid == "tiimo" and GameState.tutorial_action in ["call","bond"])
		if InputRouter.is_ready and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL and cid != "tiimo":
			is_active = true
		if not InputRouter.tiimo_owner.is_empty():
			is_active = cid=="tiimo" or (_compact_coop and cid!=InputRouter.tiimo_owner)
		var edge := COL_GOLD if is_active else COL_BORDER
		if is_active and cid != "tiimo" and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL:
			edge = PLAYER_COLORS[0 if cid == InputRouter.CHAR_MAXIMO else 1]
		var sb := panel.get_theme_stylebox("panel") as StyleBoxFlat
		var bg := Color(COL_PANEL,.75 if _compact_coop else .88)
		if sb.bg_color != bg or sb.border_color != edge:
			sb.bg_color = bg
			sb.border_color = edge
			sb.set_border_width_all(2 if is_active else 1)
			sb.shadow_color = Color(edge,.23) if is_active else Color(0,0,0,.2)
			sb.shadow_size = 4
		(c.name as Label).add_theme_color_override("font_color", edge if _compact_coop and cid != "tiimo" else COL_TEXT)

		if cid == "tiimo":
			if _compact_coop:
				var tutorial := GameState.tutorial_action in ["bond","call"] or (GameState.tiimo_bond_level>=2 and _help_time>0. and InputRouter.tiimo_owner.is_empty())
				c.root.visible = _map_open or (InputRouter.tiimo_owner.is_empty() and (tutorial or _bond_time>0.))
				c.root.modulate.a = 1. if tutorial or _map_open else smoothstep(0.,.5,_bond_time)
				c.root.position.y = size.y - (250. if GameState.tutorial_active else 89.)
			else:
				c.root.show()
				c.root.modulate.a = 1.
			var lvl: int = GameState.tiimo_bond_level if GameState.is_ready else 0
			var pts: int = GameState.tiimo_bond_points if GameState.is_ready else 0
			var thr: int = maxi(1, GameState.tiimo_bond_threshold if GameState.is_ready else 100)
			(c["stat"] as Label).text = tr("HUD_BOND_LEVEL") % lvl
			(c["pct"] as Label).text = "" if lvl >= 1 else "%d/%d" % [pts, thr]
			(c["bar"] as ProgressBar).value = 100.0 if lvl >= 1 else clampf(100.0 * float(pts) / float(thr), 0.0, 100.0)
			const BOND_LABELS := ["HUD_TIIMO_JEALOUS", "HUD_TIIMO_TRUCE", "HUD_TIIMO_COMPANION", "HUD_TIIMO_BEST_FRIEND"]
			(c["status"] as Label).text = tr(BOND_LABELS[lvl]).replace("[V]", "[" + key + "]")
			(c["badge"] as Label).text = ""
			if lvl>=2:
				var selector := InputRouter.shared_hint("3","0",tr("DPAD_DOWN"))
				if not InputRouter.tiimo_owner.is_empty():
					selector = InputRouter.key_hint("tiimo","3","0",tr("DPAD_DOWN"))
				(c.status as Label).text = "[%s] %s" % [selector,tr("DOG_PLAY" if InputRouter.tiimo_owner.is_empty() else "DOG_BACK")]
			continue

		var twin: BaseCharacter = _find_twin(cid)
		var fear := twin.fear_level if twin != null else 0.0
		var safe := twin != null and twin.together
		var stat := c["stat"] as Label
		stat.text = tr("HUD_TOGETHER" if safe else "HUD_FEAR")
		stat.add_theme_color_override("font_color", Color("#6ff1cb") if safe else (Color("#ff9481") if fear >= 55. else COL_TEXT_MUTED))
		(c["pct"] as Label).text = "%d%%" % roundi(fear)
		(c["bar"] as ProgressBar).value = fear
		var status: String = _twin_status(twin, cid)
		if GameState.is_ready and bool(GameState.captured_twins.get(cid, false)):
			var hud: Node = get_parent()
			var timers: Dictionary = hud.get("_rescue_timers") if hud != null and hud.get("_rescue_timers") != null else {}
			status = "%s %ds" % [status, int(ceil(float(timers.get(cid, 0.0))))]
		if GameState.tutorial_action != "call" and twin != null and not twin.is_busy and not twin.coop_prompt.is_empty():
			status = twin.coop_prompt.replace("[E]", "[" + InputRouter.key_hint(cid, "E", "L", "A") + "]").replace("[Z]", "[" + InputRouter.key_hint(cid,"Z","K","X") + "]")
		if GameState.phase==GameState.PHASE_SIEGE and twin and twin.can_recover_with_taunt():
			var switch := ""
			if InputRouter.coop_mode==InputRouter.MODE_1P and active_id!=cid:
				switch = "[%s] "%InputRouter.key_hint(cid,"Tab","Tab","LB")
			status = switch+"[%s] "%InputRouter.key_hint(cid,"Q","I","Y")+tr("HUD_RECOVER_BAG")
		if cid == InputRouter.tiimo_owner:
			status = "[%s] %s" % [InputRouter.key_hint(cid,"3","0",tr("DPAD_DOWN")),tr("DOG_BACK")]
		(c["status"] as Label).text = status
		var fl_on: bool = twin.is_flashlight_on if twin != null else true
		var icon: TextureRect = c["icon"]
		icon.modulate = Color.WHITE if fl_on else Color(0.45, 0.48, 0.55, 1.0)
		var badge := c["badge"] as Label
		badge.text = "%d%%" % int(ceil(twin.battery_level)) if twin != null else ""
		badge.modulate = Color.WHITE
		if twin and twin.battery_level <= twin._battery_low_threshold:
			badge.modulate = Color("#ff9481") if twin.battery_level <= 0. else COL_GOLD


func _fmt_time(seconds: float) -> String:
	var s: int = maxi(0, int(ceil(seconds)))
	return "%02d:%02d" % [s / 60, s % 60]


func _refresh_arrival() -> void:
	_arrival.visible = GameState.phase == GameState.PHASE_PREP
	if not _arrival.visible:
		return
	var locked := GameState.preparation_locked()
	var urgent := not locked and prep_remaining <= 10.
	var accent := Color("#98d8f6") if locked else (Color("#ff8877") if urgent else COL_GOLD)
	_arrival_caption.text = tr("ARRIVAL_PAUSED" if locked else ("ARRIVAL_SOON" if urgent else "ARRIVAL_IN"))
	_arrival_clock.text = _fmt_time(prep_remaining)
	if _arrival_bar.modulate != accent:
		_arrival_bar.modulate = accent
		_arrival_clock.add_theme_color_override("font_color", accent)
		_arrival_style.border_color = accent
	_arrival_bar.value = 100. * prep_remaining / maxf(1., GameState.preparation_seconds(GameState.act))


func _refresh_banner() -> void:
	if _banner_title == null:
		return
	var phase: String = GameState.phase if GameState.is_ready else GameState.PHASE_MENU
	var total_th: int = GameState.total_thieves if GameState.is_ready else 2
	var routed_th: int = GameState.routed_thieves if GameState.is_ready else 0
	var remaining: int = maxi(0, total_th - routed_th)
	_banner_title.text = tr("HUD_ACT1_TITLE") if GameState.act == 1 else tr("MENU_ACT_%d" % GameState.act).to_upper()
	_refresh_arrival()
	var pill_text: String = ""
	var objective: String = ""
	var shadow := get_tree().get_first_node_in_group("father_shadow") if GameState.act==6 else null
	var message: String = shadow.hint() if shadow else ""
	match phase:
		GameState.PHASE_PREP:
			if GameState.tutorial_active:
				_banner_sub.text = tr("HUD_PHASE_TUTORIAL") % [GameState.tutorial_step_index, GameState.tutorial_total_steps]
			else:
				_banner_sub.text = tr("HUD_PHASE_PREP").to_upper()
			objective = tr("ARRIVAL_WAIT") if GameState.preparation_locked() else tr("HUD_OBJECTIVE_PREP")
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
	if GameState.act==1 and phase==GameState.PHASE_SIEGE:
		pill_text = _fmt_time(GameState.siege_remaining)
	elif GameState.act > 1 and phase == GameState.PHASE_SIEGE:
		pill_text = _fmt_time(GameState.siege_remaining) + "   ·   " + tr("HOUSE_LOOT") % [GameState.stolen,GameState.theft_limit()]
		objective = _noise if _noise_time > 0 else tr("HOUSE_SAVE")
		if not _map._rustles.is_empty() and _map.warning_index<0:
			objective = _map.loot_caption()
		elif _map.warning_index>=0:
			objective = _map.warning_caption()
		elif not message.is_empty() and _noise_time <= 0.:
			objective = message
	var alert := _map.warning_index>=0 and phase==GameState.PHASE_SIEGE
	_banner_objective.modulate = (_map.GOLD if _map.warning_incoming else _map.ALERT) if alert else Color.WHITE
	if not alert and not _map._rustles.is_empty():
		_banner_objective.modulate = _map.LOOT_COLOR
	_banner_pill.text = pill_text
	_banner_pill_panel.visible = not pill_text.is_empty()
	_banner_sub.get_parent().visible = not _compact_coop or not _arrival.visible
	if phase == GameState.PHASE_PREP and not GameState.preparation_locked():
		if _compact_coop:
			objective = _banner_title.text
		var elapsed := GameState.preparation_seconds(GameState.act) - prep_remaining
		var courage := get_tree().get_first_node_in_group("basement_courage") if GameState.act==5 else null
		if prep_remaining>6. and not message.is_empty():
			objective = message
		elif courage and prep_remaining>4. and not courage.hint.is_empty():
			objective = tr(courage.hint)
		elif courage and not courage.complete and elapsed>=10. and elapsed<17.:
			objective = tr("COURAGE_WAIT")
		elif shadow and elapsed >= 1.5 and elapsed<10. and shadow.next_post():
			objective = tr("SHADOW_NEXT" if shadow.next_post().voice else "HINT_SHADOW")
		elif GameState.act>=5 and elapsed>=17. and elapsed<24.:
			var station := get_tree().get_first_node_in_group("rc_station")
			if station and not station.driving() and station.charge>0.:
				objective = tr("RC_TINO" if station.armed else "RC_HINT")
		elif _hose_hint > 0. and prep_remaining > 10.:
			objective = tr("HINT_HOSE")
		elif elapsed >= 1.5 and elapsed < 10.:
			if GameState.act == 2:
				objective = tr("HINT_SERVICE_DOOR")
			elif GameState.act >= 3 and not GameState.knows_bucket_control:
				objective = tr("HINT_WORKSHOP_MANUAL")
			elif GameState.act == 3:
				objective = tr("HINT_HOSE") if elapsed < 6.5 else tr("HINT_TIMED_BUCKET")
	if _compact_coop:
		_banner_objective.position.y = 63. if _banner_pill_panel.visible else (56. if _arrival.visible else 36.)
		_banner_objective.text = objective
		return
	_banner_objective.text = objective
	_banner_objective.position.y = 122. if _arrival.visible else (99. if _banner_pill_panel.visible else 72.)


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
	_streak_root.visible = not _compact_coop or (timer > 0.0 and not _map_open)
	_streak_root.modulate.a = 1.0 if timer > 0.0 else 0.82
	_exp_label.text = tr("HUD_EXP_LABEL") % (GameState.session_exp if GameState.is_ready else 0)


func _refresh_hotbar(active_id: String) -> void:
	var hotbar: Control = get_node("Hotbar")
	hotbar.offset_top = -116.0 if GameState.act > 1 else -90.0
	var twin: BaseCharacter = _find_twin(active_id)
	for sid: String in _slots:
		var s: Dictionary = _slots[sid]
		var unlocked := GameState.act >= int(s.def.get("act", 1))
		s.slot.visible = unlocked
		s.name.visible = unlocked
		if not unlocked:
			continue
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
				var recipe := n==0 and twin!=null and twin.can_craft(sid)
				count_text = "−2" if recipe else "x%d" % n
				available = n > 0 or recipe
				selected = available and twin != null and twin.selected_trap_id == sid and not twin.is_carrying_chair
		(s["count"] as Label).text = count_text
		s.marker.visible = selected
		(s["icon"] as TextureRect).modulate = Color.WHITE if available else Color(0.5, 0.53, 0.6, 0.75)
		var sb: StyleBoxFlat = _box(COL_PANEL, COL_GOLD if selected else COL_BORDER, 3 if selected else 2, 7)
		(s["slot"] as Panel).add_theme_stylebox_override("panel", sb)


func _refresh_pause() -> void:
	var active: bool = InputRouter.is_ready and InputRouter.is_tactical_slowmo
	var player := InputRouter.hint_player()
	var coop := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	var can_start := GameState.phase == GameState.PHASE_PREP and GameState.tutorial_can_start_wave
	var help := coop and (_map_open or _help_time > 0.)
	_pause_panel.visible = not coop or can_start or help
	if not _pause_panel.visible:
		return
	_pause_panel.modulate.a = smoothstep(0.,.55,_help_time) if coop and not _map_open and not can_start else 1.
	var caption := ""
	if coop:
		if help:
			caption = tr("HUD_MAP_HELP") % InputRouter.shared_hint("Tab","Tab","LB")
	elif InputRouter.uses_pad(player):
		caption = tr("PAD_SLOWMO")
	else:
		caption = tr("HUD_SLOWMO_ACTIVE") if active else tr("HUD_TACTICAL_PAUSE")
	if can_start:
		caption = (caption + "     ·     " if help else "") + tr("PAD_WAVE") % InputRouter.shared_hint("G", "G", tr("DPAD_RIGHT"))
	var border := Color("#38bdf8") if active else COL_BORDER
	var current := _pause_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if coop and not InputRouter.tiimo_owner.is_empty() and not _map_open:
		if can_start:
			caption = tr("PAD_WAVE") % InputRouter.shared_hint("G","G",tr("DPAD_RIGHT"))
		else:
			_pause_panel.hide()
			return
	if _pause_label.text == caption and current and current.border_color == border:
		return
	_pause_label.text = caption
	var sb: StyleBoxFlat = _box(Color(0.05, 0.35, 0.5, 0.95) if active else COL_PANEL, border)
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	_pause_panel.add_theme_stylebox_override("panel", sb)


func _refresh_skills(active_id: String) -> void:
	var is_con: bool = active_id == InputRouter.CHAR_CONSTANTINO
	var twin: BaseCharacter = _find_twin(active_id)
	var coop := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	_skills_header.text = (("P2  " if is_con else "P1  ") if coop else "") + tr("CHAR_CONSTANTINO" if is_con else "CHAR_MAXIMO").to_upper()
	var charges: int = twin.fart_charges if twin != null else 3
	var rows: Array = [
		[InputRouter.key_hint(active_id, "E", "L", "A"), tr("HUD_SKILL_E")],
		[InputRouter.key_hint(active_id, "Shift", "M", "B"), tr("HUD_STATE_SNEAKING")],
		[InputRouter.key_hint(active_id, "Q", "I", "Y"), tr("HUD_SKILL_Q_CON") if is_con else tr("HUD_SKILL_Q_MAX")],
		[InputRouter.key_hint(active_id, "R", "O", "RB"), tr("HUD_SKILL_R_CON") % charges if is_con else tr("HUD_SKILL_R_MAX")],
		[InputRouter.key_hint(active_id, "F", "Enter", "RT"), tr("HUD_SKILL_F")],
		[InputRouter.key_hint(active_id, "N", "P", "View"), tr("HUD_SKILL_N")],
	]
	if coop:
		_skills_header.text = "P1  /  P2      " + tr("HUD_EXP_LABEL") % GameState.session_exp
		var con := _find_twin(InputRouter.CHAR_CONSTANTINO)
		rows = [
			[InputRouter.shared_hint("E", "L", "A"), tr("HUD_SKILL_E")],
			[InputRouter.shared_hint("Shift", "M", "B"), tr("HUD_STATE_SNEAKING")],
			[InputRouter.shared_hint("F", "Enter", "RT"), tr("HUD_SKILL_F")],
			[InputRouter.shared_hint("H", "J", "LT"), tr("PEEK_STREET")],
			[InputRouter.shared_hint("N", "P", "View / Start"), tr("HUD_SKILL_N")],
			[InputRouter.key_hint(active_id, "Q", "I", "Y"), "P1  " + tr("HUD_SKILL_Q_MAX")],
			[InputRouter.key_hint(active_id, "R", "O", "RB"), "P1  " + tr("HUD_SKILL_R_MAX")],
			[InputRouter.key_hint(InputRouter.CHAR_CONSTANTINO, "Q", "I", "Y"), "P2  " + tr("HUD_SKILL_Q_CON")],
			[InputRouter.key_hint(InputRouter.CHAR_CONSTANTINO, "R", "O", "RB"), "P2  " + tr("HUD_SKILL_R_CON") % (con.fart_charges if con else 0)],
			[InputRouter.shared_hint("V","V",tr("DPAD_UP")),tr("TUT_CALL")]
		]
	if GameState.tutorial_action == "call":
		if coop and not InputRouter.uses_pad(InputRouter.CHAR_CONSTANTINO):
			rows[7] = ["I", tr("TUT_CALL")]
		elif not coop and not InputRouter.uses_pad(active_id):
			rows.append(["V / I", tr("TUT_CALL")])
	if GameState.act >= 2:
		rows.append([InputRouter.shared_hint("T","9",tr("DPAD_LEFT")),tr("TWINS_ACTION")])
	var p1_jump := ProgressionManager.knows_jump(active_id)
	var p2_jump := coop and ProgressionManager.knows_jump(InputRouter.CHAR_CONSTANTINO)
	if p1_jump or p2_jump:
		var which := InputRouter.CHAR_CONSTANTINO if p2_jump else active_id
		var key := InputRouter.key_hint(which,"X","U","LS")
		var title := tr("JUMP")
		if coop and p1_jump and p2_jump:
			key = InputRouter.shared_hint("X","U","LS")
		elif coop:
			title = ("P2  " if p2_jump else "P1  ") + title
		rows.append([key,title])
	if GameState.tiimo_bond_level >= 2:
		if not InputRouter.tiimo_owner.is_empty() and not coop:
			_skills_header.text = tr("CHAR_TIIMO").to_upper()
			rows = [
				[InputRouter.key_hint("tiimo","Q","I","Y"),tr("DOG_BARK")],
				[InputRouter.key_hint("tiimo","F","Enter","RT"),tr("DOG_NOSE")],
				[InputRouter.key_hint("tiimo","R","O","RB"),tr("DOG_GRIP")],
				[InputRouter.key_hint("tiimo","Z","K","X"),tr("DOG_MARK")],
				[InputRouter.key_hint("tiimo","Shift","M","B"),tr("DOG_STAY")],
				[InputRouter.key_hint("tiimo","3","0",tr("DPAD_DOWN")),tr("DOG_BACK")],
			]
		else:
			rows.append([InputRouter.shared_hint("3","0",tr("DPAD_DOWN")),tr("DOG_PLAY")])
	for i in _skill_rows.size():
		var label: Label = _skill_rows[i].text
		label.get_parent().get_parent().visible = i < rows.size()
		label.add_theme_color_override("font_color", PLAYER_COLORS[int(i >= 7)] if coop and i >= 5 and i < 9 else COL_TEXT)
	for i: int in range(mini(rows.size(), _skill_rows.size())):
		var key_label: Label = _skill_rows[i]["key"]
		if key_label.text != str(rows[i][0]):
			key_label.text = str(rows[i][0])
		(_skill_rows[i]["text"] as Label).text = str(rows[i][1])

	var partner_id: String = InputRouter.CHAR_MAXIMO if is_con else InputRouter.CHAR_CONSTANTINO
	if _partner_portraits.size() >= 2:
		_partner_portraits[0].texture = _tex("portrait_maximo.png" if partner_id == InputRouter.CHAR_MAXIMO else "portrait_constantino.png")
		_partner_portraits[1].texture = _tex("portrait_tiimo.png")
	if _partner_label != null:
		var follow: bool = not InputRouter.is_ready or InputRouter.partner_mode == InputRouter.PARTNER_FOLLOW
		var partner_key: String = "CHAR_MAXIMO" if partner_id == InputRouter.CHAR_MAXIMO else "CHAR_CONSTANTINO"
		_partner_label.text = "%s / %s" % [tr(partner_key).to_upper(), tr("CHAR_TIIMO").to_upper()]
		_partner_label.tooltip_text = tr("HUD_PARTNER_FOLLOW" if follow else "HUD_PARTNER_STAY").replace("[C]", "[" + InputRouter.key_hint(active_id, "C", "C", "RS") + "]")
