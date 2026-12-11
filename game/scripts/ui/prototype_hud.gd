extends CanvasLayer
## HUD Cuaderno de Máximo (Hito 2.4): Menú Principal, Dificultad/Idioma, LAN ENet, Cuaderno 10pts, Racha, Limpieza Exprés y Resultados.

@onready var top_left_panel: PanelContainer = $TopLeftPanel
@onready var top_right_panel: PanelContainer = $TopRightPanel
@onready var bottom_hint_panel: PanelContainer = $BottomHintPanel
@onready var mode_label: Label = $TopLeftPanel/Margin/VBox/ModeLabel
@onready var partner_label: Label = $TopLeftPanel/Margin/VBox/PartnerLabel
@onready var maximo_label: Label = $TopLeftPanel/Margin/VBox/MaximoStatusLabel
@onready var constantino_label: Label = $TopLeftPanel/Margin/VBox/ConstantinoStatusLabel
@onready var tiimo_label: Label = $TopLeftPanel/Margin/VBox/TiimoStatusLabel
@onready var skills_label: Label = $TopLeftPanel/Margin/VBox/SkillsLabel
@onready var phase_label: Label = $TopRightPanel/Margin/VBox/PhaseLabel
@onready var wave_label: Label = $TopRightPanel/Margin/VBox/WaveLabel
@onready var stock_label: Label = $TopRightPanel/Margin/VBox/StockLabel
@onready var exp_label: Label = $TopRightPanel/Margin/VBox/ExpLabel
@onready var hint_label: Label = $BottomHintPanel/Margin/HintLabel
@onready var slowmo_banner: PanelContainer = $SlowmoBanner
@onready var slowmo_label: Label = $SlowmoBanner/Margin/SlowmoLabel
@onready var interact_prompt_panel: PanelContainer = $InteractPromptPanel
@onready var interact_prompt_label: Label = $InteractPromptPanel/Margin/PromptLabel
@onready var center_banner: PanelContainer = $CenterBanner
@onready var fear_overlay: ColorRect = $FearOverlay
@onready var onom_container: Control = $OnomatopoeiaContainer
@onready var tutorial_panel: PanelContainer = $TutorialPanel
@onready var tutorial_step_label: Label = $TutorialPanel/Margin/VBox/TutorialStepLabel
@onready var tutorial_title_label: Label = $TutorialPanel/Margin/VBox/TutorialTitleLabel
@onready var tutorial_desc_label: Label = $TutorialPanel/Margin/VBox/TutorialDescLabel

var _sneak_states: Dictionary = {
	InputRouter.CHAR_MAXIMO: false,
	InputRouter.CHAR_CONSTANTINO: false,
}
var _flashlight_states: Dictionary = {
	InputRouter.CHAR_MAXIMO: true,
	InputRouter.CHAR_CONSTANTINO: true,
}
var _selected_traps: Dictionary = {
	InputRouter.CHAR_MAXIMO: "bolitas",
	InputRouter.CHAR_CONSTANTINO: "bolitas",
}
var _rescue_timers: Dictionary = {
	InputRouter.CHAR_MAXIMO: 0.0,
	InputRouter.CHAR_CONSTANTINO: 0.0,
}
var _prep_remaining: float = 60.0
var _routed_count: int = 0
var _total_count: int = 2
var _prompt_world_pos: Vector3 = Vector3.ZERO
var _prompt_visible: bool = false
var _last_tut_title_key: String = ""
var _last_tut_desc_key: String = ""
var _last_tut_step: int = 0
var _last_tut_total: int = 0

# Controles dinámicos inyectados al HUD estilo Cuaderno
var _battery_bar: ProgressBar = null
var _fear_bar: ProgressBar = null
var _streak_label: Label = null
var _diff_badge_label: Label = null
var _notebook_hint_label: Label = null

# Banners y Overlays Hito 2.4
var _cleanup_banner: PanelContainer = null
var _cleanup_label: Label = null

var _main_menu_overlay: PanelContainer = null
var _menu_title_label: Label = null
var _menu_subtitle_label: Label = null
var _menu_play_btn: Button = null
var _menu_notebook_btn: Button = null
var _menu_diff_btn: Button = null
var _menu_diff_info_label: Label = null
var _menu_mode_btn: Button = null
var _menu_locale_btn: Button = null
var _menu_tutorial_btn: Button = null
var _menu_lan_title_label: Label = null
var _menu_lan_ip_edit: LineEdit = null
var _menu_lan_host_btn: Button = null
var _menu_lan_join_btn: Button = null
var _menu_lan_status_label: Label = null
var _menu_font: Font = null
var _menu_tagline_label: Label = null
var _menu_no_entry_label: Label = null
var _menu_photo_caption_label: Label = null
var _menu_map_title_label: Label = null
var _menu_act_labels: Array[Label] = []
var _menu_tab_buttons: Array[Button] = []

var _notebook_overlay: PanelContainer = null
var _nb_title_label: Label = null
var _nb_points_label: Label = null
var _nb_char_buttons: Dictionary = {}
var _nb_body_vbox: VBoxContainer = null
var _nb_close_btn: Button = null
var _nb_selected_char: String = "maximo"

var _results_overlay: PanelContainer = null
var _res_title_label: Label = null
var _res_rank_label: Label = null
var _res_comment_label: Label = null
var _res_summary_label: Label = null
var _res_notebook_btn: Button = null
var _res_retry_btn: Button = null
var _res_menu_btn: Button = null

var _escape_qte_panel: PanelContainer = null
var _qte_label: Label = null
var _qte_track: ColorRect = null
var _qte_sweet_spot: ColorRect = null
var _qte_cursor: ColorRect = null
var _qte_timer_bar: ProgressBar = null

const EXIT_CONFIRM_WINDOW_MSEC: int = 2500
var _exit_confirm_panel: PanelContainer = null
var _exit_confirm_label: Label = null
var _exit_confirm_deadline_msec: int = 0

## HUD de juego con el diseño de design/HUB.jpeg (reemplaza los paneles de texto viejos).
var _design_layer: HudDesignLayer = null


func _ready() -> void:
	if ConfigLoader.is_valid:
		var max_cfg: Dictionary = ConfigLoader.get_character_config(InputRouter.CHAR_MAXIMO)
		var con_cfg: Dictionary = ConfigLoader.get_character_config(InputRouter.CHAR_CONSTANTINO)
		_flashlight_states[InputRouter.CHAR_MAXIMO] = bool(max_cfg.get("starts_with_flashlight_on", true))
		_flashlight_states[InputRouter.CHAR_CONSTANTINO] = bool(con_cfg.get("starts_with_flashlight_on", true))
		var wave_cfg: Dictionary = ConfigLoader.get_act1_wave_config()
		_prep_remaining = float(wave_cfg.get("prep_seconds", 60.0))
		_total_count = int(wave_cfg.get("thieves_count", 2))

	_apply_hud_notebook_styles()
	_build_hud_extra_widgets()
	_build_cleanup_banner()
	_build_main_menu_overlay()
	_build_notebook_overlay()
	_build_results_overlay()
	_build_escape_qte_panel()
	_build_exit_confirm_panel()
	_build_design_layer()

	if center_banner != null:
		center_banner.visible = false

	_connect_signals()
	_refresh_hud()


func _connect_signals() -> void:
	if EventBus == null:
		return
	EventBus.active_character_changed.connect(_on_simple_refresh)
	EventBus.coop_mode_changed.connect(_on_simple_refresh)
	EventBus.partner_mode_changed.connect(_on_simple_refresh)
	EventBus.tactical_slowmo_changed.connect(_on_slowmo_changed)
	EventBus.character_sneak_changed.connect(_on_character_sneak_changed)
	EventBus.character_flashlight_changed.connect(_on_character_flashlight_changed)
	EventBus.trap_selected_changed.connect(_on_trap_selected_changed)
	EventBus.trap_stock_changed.connect(_on_trap_stock_changed)
	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.wave_progress_changed.connect(_on_wave_progress_changed)
	EventBus.twin_captured.connect(_on_twin_captured)
	EventBus.twin_rescued.connect(_on_twin_rescued)
	EventBus.twin_carry_started.connect(_on_twin_carry_changed)
	EventBus.twin_carry_freed.connect(_on_twin_carry_changed)
	EventBus.escape_qte_updated.connect(_on_escape_qte_updated)
	EventBus.rescue_timer_updated.connect(_on_rescue_timer_updated)
	EventBus.act_finished.connect(_on_act_finished)
	EventBus.onomatopoeia_requested.connect(_on_onomatopoeia_requested)
	EventBus.interact_prompt_changed.connect(_on_interact_prompt_changed)
	EventBus.tutorial_step_changed.connect(_on_tutorial_step_changed)
	EventBus.tutorial_completed.connect(_on_tutorial_completed)
	EventBus.exp_changed.connect(_on_exp_changed)
	EventBus.tiimo_bond_changed.connect(_on_tiimo_bond_changed)
	EventBus.ability_state_changed.connect(_on_simple_refresh)
	EventBus.survival_state_changed.connect(_on_survival_state_changed)
	EventBus.inventory_changed.connect(_on_simple_refresh)
	EventBus.difficulty_changed.connect(_on_simple_refresh)
	EventBus.streak_changed.connect(_on_streak_changed)
	EventBus.progression_changed.connect(_on_simple_refresh)
	EventBus.notebook_toggle_requested.connect(_on_notebook_toggle_requested)
	EventBus.menu_toggle_requested.connect(_on_menu_toggle_requested)
	EventBus.cleanup_progress_changed.connect(_on_cleanup_progress_changed)
	EventBus.network_state_changed.connect(_on_network_state_changed)
	EventBus.locale_changed.connect(_on_simple_refresh)


func _process(_delta: float) -> void:
	if _exit_confirm_deadline_msec > 0 and Time.get_ticks_msec() >= _exit_confirm_deadline_msec:
		_hide_exit_confirm()
	if _prompt_visible and interact_prompt_panel != null:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			var screen_pos: Vector2 = cam.unproject_position(_prompt_world_pos)
			var panel_size: Vector2 = interact_prompt_panel.size
			interact_prompt_panel.position = Vector2(
				clampf(screen_pos.x - panel_size.x * 0.5, 16.0, get_viewport().get_visible_rect().size.x - panel_size.x - 16.0),
				clampf(screen_pos.y - panel_size.y - 12.0, 16.0, get_viewport().get_visible_rect().size.y - panel_size.y - 60.0)
			)


func _build_design_layer() -> void:
	_design_layer = HudDesignLayer.new()
	_design_layer.name = "DesignLayer"
	_design_layer.prep_remaining = _prep_remaining
	add_child(_design_layer)
	# Debajo de onomatopeyas, prompts y overlays: justo después del contenedor de onomatopeyas.
	if onom_container != null:
		move_child(_design_layer, onom_container.get_index())
	for old_panel: Control in [top_left_panel, top_right_panel, bottom_hint_panel, slowmo_banner]:
		if old_panel != null:
			old_panel.visible = false
	if tutorial_panel != null:
		tutorial_panel.offset_left = -270.0
		tutorial_panel.offset_right = 270.0
		tutorial_panel.offset_top = -156.0
		tutorial_panel.offset_bottom = -64.0
		tutorial_panel.add_theme_stylebox_override("panel", _design_box(Color("#f2b632")))
	if interact_prompt_panel != null:
		interact_prompt_panel.add_theme_stylebox_override("panel", _design_box(Color("#7fb3e6")))
	if _cleanup_banner != null:
		_cleanup_banner.offset_top = 150.0
		_cleanup_banner.offset_bottom = 202.0


func _design_box(border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.16, 0.25, 0.93)
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 4
	return sb


func _apply_hud_notebook_styles() -> void:
	if top_left_panel != null:
		top_left_panel.add_theme_stylebox_override("panel", NotebookTheme.make_hud_box())
	if top_right_panel != null:
		top_right_panel.add_theme_stylebox_override("panel", NotebookTheme.make_hud_box())
	if bottom_hint_panel != null:
		bottom_hint_panel.add_theme_stylebox_override("panel", NotebookTheme.make_hud_box())
	if tutorial_panel != null:
		tutorial_panel.add_theme_stylebox_override("panel", NotebookTheme.make_hud_box(Color("#fbbf24")))
	if slowmo_banner != null:
		slowmo_banner.add_theme_stylebox_override("panel", NotebookTheme.make_hud_box(Color("#38bdf8")))
	if interact_prompt_panel != null:
		interact_prompt_panel.add_theme_stylebox_override("panel", NotebookTheme.make_hud_box(Color("#facc15")))


func _build_hud_extra_widgets() -> void:
	var tl_vbox: VBoxContainer = $TopLeftPanel/Margin/VBox as VBoxContainer
	if tl_vbox != null:
		var bars_row: HBoxContainer = HBoxContainer.new()
		bars_row.add_theme_constant_override("separation", 10)
		_battery_bar = ProgressBar.new()
		_battery_bar.custom_minimum_size = Vector2(180.0, 14.0)
		_battery_bar.max_value = 100.0
		_battery_bar.value = 100.0
		_battery_bar.show_percentage = false
		NotebookTheme.style_progress_bar(_battery_bar, Color("#38bdf8"))
		bars_row.add_child(_battery_bar)

		_fear_bar = ProgressBar.new()
		_fear_bar.custom_minimum_size = Vector2(180.0, 14.0)
		_fear_bar.max_value = 100.0
		_fear_bar.value = 0.0
		_fear_bar.show_percentage = false
		NotebookTheme.style_progress_bar(_fear_bar, Color("#a855f7"))
		bars_row.add_child(_fear_bar)
		tl_vbox.add_child(bars_row)

	var tr_vbox: VBoxContainer = $TopRightPanel/Margin/VBox as VBoxContainer
	if tr_vbox != null:
		_streak_label = Label.new()
		_streak_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_streak_label.add_theme_color_override("font_color", Color("#fbbf24"))
		tr_vbox.add_child(_streak_label)

		_diff_badge_label = Label.new()
		_diff_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_diff_badge_label.add_theme_color_override("font_color", Color("#cbd5e1"))
		_diff_badge_label.add_theme_font_size_override("font_size", 12)
		tr_vbox.add_child(_diff_badge_label)

		_notebook_hint_label = Label.new()
		_notebook_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_notebook_hint_label.add_theme_color_override("font_color", Color("#93c5fd"))
		_notebook_hint_label.add_theme_font_size_override("font_size", 12)
		tr_vbox.add_child(_notebook_hint_label)


func _build_cleanup_banner() -> void:
	_cleanup_banner = PanelContainer.new()
	_cleanup_banner.name = "CleanupBanner"
	_cleanup_banner.visible = false
	_cleanup_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cleanup_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_cleanup_banner.offset_left = -330.0
	_cleanup_banner.offset_right = 330.0
	_cleanup_banner.offset_top = 18.0
	_cleanup_banner.offset_bottom = 70.0
	_cleanup_banner.add_theme_stylebox_override("panel", NotebookTheme.make_paper_box(NotebookTheme.COLOR_CLEANUP_BORDER))
	add_child(_cleanup_banner)

	_cleanup_label = Label.new()
	_cleanup_label.name = "CleanupLabel"
	_cleanup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cleanup_label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	_cleanup_label.add_theme_font_size_override("font_size", 16)
	_cleanup_banner.add_child(_cleanup_label)


func _build_main_menu_overlay() -> void:
	# Menú estilo "Cuaderno de Máximo" (concepto de design/menu.jpeg y menu 2.jpeg).
	_main_menu_overlay = PanelContainer.new()
	_main_menu_overlay.name = "MainMenuOverlay"
	_main_menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_menu_overlay.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_main_menu_overlay)

	var root: Control = Control.new()
	root.name = "MenuRoot"
	_main_menu_overlay.add_child(root)

	var art: MenuNotebookArt = MenuNotebookArt.new()
	art.name = "NotebookArt"
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(art)

	var canvas: Control = Control.new()
	canvas.name = "MenuCanvas"
	canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.set_anchors_preset(Control.PRESET_CENTER)
	canvas.offset_left = -640.0
	canvas.offset_right = 640.0
	canvas.offset_top = -360.0
	canvas.offset_bottom = 360.0
	root.add_child(canvas)
	_menu_font = _make_menu_font()

	# ---- Hoja derecha: título, ¡JUGAR! de cartón y papelitos ----
	_menu_title_label = _menu_label(canvas, Rect2(690.0, 58.0, 470.0, 64.0), 46, NotebookTheme.COLOR_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_menu_title_label.name = "MenuTitleLabel"
	_menu_title_label.rotation = deg_to_rad(-1.5)
	var underline: ColorRect = ColorRect.new()
	underline.color = Color("#dc2626")
	underline.position = Vector2(745.0, 122.0)
	underline.size = Vector2(360.0, 4.0)
	underline.rotation = deg_to_rad(-1.2)
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(underline)
	_menu_tagline_label = _menu_label(canvas, Rect2(700.0, 130.0, 450.0, 26.0), 17, NotebookTheme.COLOR_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_menu_subtitle_label = _menu_label(canvas, Rect2(712.0, 156.0, 430.0, 22.0), 13, NotebookTheme.COLOR_INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_menu_subtitle_label.name = "MenuSubtitleLabel"

	_menu_play_btn = _menu_button(canvas, "PlayAct1Button", Rect2(745.0, 190.0, 360.0, 82.0), -1.5, Color("#c99a5f"), Color("#b91c1c"), 4, 34)
	_menu_play_btn.pressed.connect(_on_menu_play_pressed)
	_add_tape(canvas, Vector2(732.0, 180.0), -28.0)
	_add_tape(canvas, Vector2(1062.0, 254.0), -28.0)

	_menu_notebook_btn = _menu_button(canvas, "OpenNotebookButton", Rect2(735.0, 294.0, 320.0, 46.0), 1.2, Color("#fffdf6"), NotebookTheme.COLOR_INK, 2, 20)
	_menu_notebook_btn.pressed.connect(_on_notebook_toggle_requested)

	_menu_diff_btn = _menu_button(canvas, "DifficultyButton", Rect2(735.0, 356.0, 320.0, 44.0), -1.0, Color("#fffdf6"), NotebookTheme.COLOR_INK, 2, 19)
	_menu_diff_btn.pressed.connect(_on_menu_cycle_difficulty_pressed)
	_menu_diff_info_label = _menu_label(canvas, Rect2(735.0, 402.0, 320.0, 20.0), 13, NotebookTheme.COLOR_INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_menu_diff_info_label.name = "DifficultyInfoLabel"

	_menu_mode_btn = _menu_button(canvas, "ModeButton", Rect2(722.0, 432.0, 210.0, 42.0), 1.5, Color("#fffdf6"), NotebookTheme.COLOR_INK, 2, 17)
	_menu_mode_btn.pressed.connect(_on_menu_toggle_mode_pressed)
	_menu_locale_btn = _menu_button(canvas, "LocaleButton", Rect2(944.0, 432.0, 150.0, 42.0), -1.5, Color("#fffdf6"), NotebookTheme.COLOR_INK, 2, 17)
	_menu_locale_btn.pressed.connect(_on_menu_cycle_locale_pressed)
	_menu_tutorial_btn = _menu_button(canvas, "TutorialToggleButton", Rect2(755.0, 490.0, 300.0, 40.0), -0.6, Color("#eef2f7"), NotebookTheme.COLOR_INK_MUTED, 2, 16)
	_menu_tutorial_btn.pressed.connect(_on_menu_toggle_tutorial_pressed)

	# Pestañas de colores en el borde del cuaderno (atajos).
	var tab_defs: Array = [
		["MENU_TAB_PLAY", Color("#4ade80"), _on_menu_play_pressed],
		["MENU_TAB_NOTEBOOK", Color("#60a5fa"), _on_notebook_toggle_requested],
		["MENU_TAB_DIFF", Color("#fde047"), _on_menu_cycle_difficulty_pressed],
		["MENU_TAB_MODE", Color("#f87171"), _on_menu_toggle_mode_pressed],
		["MENU_TAB_LANG", Color("#fb923c"), _on_menu_cycle_locale_pressed],
	]
	_menu_tab_buttons.clear()
	for i: int in range(tab_defs.size()):
		var td: Array = tab_defs[i]
		var tab: Button = _menu_button(canvas, "Tab%d" % i, Rect2(1150.0, 150.0 + float(i) * 66.0, 120.0, 44.0), 3.0 if i % 2 == 0 else -2.5, td[1], (td[1] as Color).darkened(0.35), 0, 16)
		tab.set_meta("label_key", td[0])
		tab.pressed.connect(td[2])
		_menu_tab_buttons.append(tab)

	# ---- Hoja izquierda: foto del equipo, cartel, mapa de la casa y LAN ----
	_build_menu_polaroid(canvas)
	var sticky: PanelContainer = PanelContainer.new()
	var st_sb: StyleBoxFlat = StyleBoxFlat.new()
	st_sb.bg_color = Color("#fde68a")
	st_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.3)
	st_sb.shadow_size = 5
	st_sb.content_margin_left = 10.0
	st_sb.content_margin_right = 10.0
	sticky.add_theme_stylebox_override("panel", st_sb)
	sticky.position = Vector2(392.0, 88.0)
	sticky.size = Vector2(176.0, 104.0)
	sticky.rotation = deg_to_rad(6.0)
	sticky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(sticky)
	_menu_no_entry_label = _menu_label(sticky, Rect2(), 22, Color("#b91c1c"), HORIZONTAL_ALIGNMENT_CENTER)
	_menu_no_entry_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_menu_no_entry_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_menu_map_title_label = _menu_label(canvas, Rect2(112.0, 286.0, 440.0, 34.0), 24, NotebookTheme.COLOR_INK, HORIZONTAL_ALIGNMENT_LEFT)
	_menu_act_labels.clear()
	for act_i: int in range(6):
		var row_y: float = 326.0 + float(act_i) * 34.0
		if act_i == 0:
			var marker: ColorRect = ColorRect.new()
			marker.color = Color(0.99, 0.87, 0.28, 0.6)
			marker.position = Vector2(106.0, row_y + 4.0)
			marker.size = Vector2(450.0, 26.0)
			marker.rotation = deg_to_rad(-0.8)
			marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
			canvas.add_child(marker)
		var col: Color = NotebookTheme.COLOR_INK if act_i == 0 else Color(0.35, 0.38, 0.44, 0.75)
		var act_l: Label = _menu_label(canvas, Rect2(114.0, row_y, 450.0, 30.0), 17 if act_i == 0 else 15, col, HORIZONTAL_ALIGNMENT_LEFT)
		_menu_act_labels.append(act_l)

	var lan_card: PanelContainer = PanelContainer.new()
	var lan_sb: StyleBoxFlat = StyleBoxFlat.new()
	lan_sb.bg_color = Color("#fffdf6")
	lan_sb.border_color = Color("#60a5fa")
	lan_sb.border_width_top = 4
	lan_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	lan_sb.shadow_size = 4
	lan_sb.content_margin_left = 10.0
	lan_sb.content_margin_right = 10.0
	lan_sb.content_margin_top = 6.0
	lan_sb.content_margin_bottom = 6.0
	lan_card.add_theme_stylebox_override("panel", lan_sb)
	lan_card.position = Vector2(104.0, 548.0)
	lan_card.custom_minimum_size = Vector2(400.0, 0.0)
	lan_card.rotation = deg_to_rad(-1.0)
	canvas.add_child(lan_card)

	var lan_vbox: VBoxContainer = VBoxContainer.new()
	lan_vbox.add_theme_constant_override("separation", 4)
	lan_card.add_child(lan_vbox)
	_menu_lan_title_label = Label.new()
	_menu_lan_title_label.add_theme_font_override("font", _menu_font)
	_menu_lan_title_label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	_menu_lan_title_label.add_theme_font_size_override("font_size", 15)
	lan_vbox.add_child(_menu_lan_title_label)
	var lan_row: HBoxContainer = HBoxContainer.new()
	lan_row.add_theme_constant_override("separation", 6)
	lan_vbox.add_child(lan_row)
	_menu_lan_ip_edit = LineEdit.new()
	_menu_lan_ip_edit.name = "LanHostInput"
	_menu_lan_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var net_cfg: Dictionary = ConfigLoader.get_network_config() if ConfigLoader.is_valid else {}
	_menu_lan_ip_edit.text = str(net_cfg.get("default_lan_host", "127.0.0.1"))
	_menu_lan_ip_edit.add_theme_stylebox_override("normal", NotebookTheme.make_button_box(Color("#ffffff"), Color("#94a3b8")))
	_menu_lan_ip_edit.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	lan_row.add_child(_menu_lan_ip_edit)
	_menu_lan_host_btn = Button.new()
	_menu_lan_host_btn.name = "LanHostButton"
	NotebookTheme.style_button(_menu_lan_host_btn, Color("#fed7aa"), Color("#ea580c"))
	_menu_lan_host_btn.pressed.connect(_on_menu_lan_host_pressed)
	lan_row.add_child(_menu_lan_host_btn)
	_menu_lan_join_btn = Button.new()
	_menu_lan_join_btn.name = "LanJoinButton"
	NotebookTheme.style_button(_menu_lan_join_btn, Color("#dbeafe"), Color("#2563eb"))
	_menu_lan_join_btn.pressed.connect(_on_menu_lan_join_pressed)
	lan_row.add_child(_menu_lan_join_btn)
	_menu_lan_status_label = Label.new()
	_menu_lan_status_label.name = "LanStatusLabel"
	_menu_lan_status_label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK_MUTED)
	_menu_lan_status_label.add_theme_font_size_override("font_size", 12)
	lan_vbox.add_child(_menu_lan_status_label)


func _make_menu_font() -> Font:
	var sf: SystemFont = SystemFont.new()
	sf.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Comic Sans MS", "Comic Neue", "Bahnschrift"])
	sf.font_weight = 700
	return sf


func _menu_label(parent: Control, rect: Rect2, font_size: int, color: Color, align: HorizontalAlignment) -> Label:
	var l: Label = Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", _menu_font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	if rect.size != Vector2.ZERO:
		l.position = rect.position
		l.size = rect.size
	parent.add_child(l)
	return l


func _menu_button(parent: Control, node_name: String, rect: Rect2, deg: float, bg: Color, border: Color, border_w: int, font_size: int) -> Button:
	var btn: Button = Button.new()
	btn.name = node_name
	btn.position = rect.position
	btn.size = rect.size
	btn.pivot_offset = rect.size * 0.5
	btn.rotation = deg_to_rad(deg)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_override("font", _menu_font)
	btn.add_theme_font_size_override("font_size", font_size)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		var c: Color = bg
		if state == "hover" or state == "focus":
			c = bg.lightened(0.12)
		elif state == "pressed":
			c = bg.darkened(0.1)
		sb.bg_color = c
		sb.border_color = border if state != "focus" else Color("#f59e0b")
		sb.set_border_width_all(border_w if state != "focus" else maxi(border_w, 3))
		sb.set_corner_radius_all(3)
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(2.0, 3.0)
		btn.add_theme_stylebox_override(state, sb)
	for c_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(c_name, NotebookTheme.COLOR_INK)
	btn.add_theme_color_override("font_disabled_color", Color("#64748b"))
	parent.add_child(btn)
	return btn


func _add_tape(parent: Control, pos: Vector2, deg: float) -> void:
	var tape: ColorRect = ColorRect.new()
	tape.color = Color(0.96, 0.93, 0.82, 0.72)
	tape.position = pos
	tape.size = Vector2(62.0, 20.0)
	tape.rotation = deg_to_rad(deg)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tape)


func _build_menu_polaroid(parent: Control) -> void:
	var frame: Panel = Panel.new()
	frame.position = Vector2(118.0, 70.0)
	frame.size = Vector2(250.0, 196.0)
	frame.rotation = deg_to_rad(-4.0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#fbfaf6")
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(3.0, 4.0)
	frame.add_theme_stylebox_override("panel", sb)
	parent.add_child(frame)
	var x: float = 12.0
	for file_name: String in ["portrait_maximo.png", "portrait_constantino.png", "portrait_tiimo.png"]:
		var pic: TextureRect = TextureRect.new()
		var path: String = "res://assets/ui/hud/" + file_name
		pic.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(x, 12.0)
		pic.size = Vector2(72.0, 142.0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(pic)
		x += 76.0
	_menu_photo_caption_label = _menu_label(frame, Rect2(8.0, 158.0, 234.0, 30.0), 17, NotebookTheme.COLOR_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_add_tape(parent, Vector2(206.0, 58.0), -6.0)


func _build_notebook_overlay() -> void:
	_notebook_overlay = PanelContainer.new()
	_notebook_overlay.name = "NotebookOverlay"
	_notebook_overlay.visible = false
	_notebook_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_notebook_overlay.offset_left = -490.0
	_notebook_overlay.offset_right = 490.0
	_notebook_overlay.offset_top = -310.0
	_notebook_overlay.offset_bottom = 310.0
	_notebook_overlay.add_theme_stylebox_override("panel", NotebookTheme.make_paper_box())
	add_child(_notebook_overlay)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	_notebook_overlay.add_child(root_vbox)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header_row)

	_nb_title_label = Label.new()
	_nb_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nb_title_label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	_nb_title_label.add_theme_font_size_override("font_size", 20)
	header_row.add_child(_nb_title_label)

	_nb_close_btn = Button.new()
	_nb_close_btn.name = "CloseNotebookButton"
	NotebookTheme.style_button(_nb_close_btn, Color("#fecaca"), Color("#dc2626"))
	_nb_close_btn.pressed.connect(_on_notebook_toggle_requested)
	header_row.add_child(_nb_close_btn)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(tab_row)

	for cid: String in ["maximo", "constantino", "tiimo"]:
		var tab_btn: Button = Button.new()
		tab_btn.name = "Tab_%s" % cid
		tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_btn.pressed.connect(_on_notebook_select_char.bind(cid))
		tab_row.add_child(tab_btn)
		_nb_char_buttons[cid] = tab_btn

	_nb_points_label = Label.new()
	_nb_points_label.name = "NotebookPointsLabel"
	_nb_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nb_points_label.add_theme_color_override("font_color", Color("#1d4ed8"))
	_nb_points_label.add_theme_font_size_override("font_size", 15)
	root_vbox.add_child(_nb_points_label)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	_nb_body_vbox = VBoxContainer.new()
	_nb_body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nb_body_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_nb_body_vbox)


func _build_results_overlay() -> void:
	_results_overlay = PanelContainer.new()
	_results_overlay.name = "ResultsOverlay"
	_results_overlay.visible = false
	_results_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_results_overlay.offset_left = -320.0
	_results_overlay.offset_right = 320.0
	_results_overlay.offset_top = -140.0
	_results_overlay.offset_bottom = 140.0
	_results_overlay.add_theme_stylebox_override("panel", NotebookTheme.make_paper_box())
	add_child(_results_overlay)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_results_overlay.add_child(vbox)

	_res_title_label = Label.new()
	_res_title_label.name = "ResultsTitleLabel"
	_res_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_title_label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	_res_title_label.add_theme_font_size_override("font_size", 26)
	vbox.add_child(_res_title_label)

	_res_rank_label = Label.new()
	_res_rank_label.name = "ResultsRankLabel"
	_res_rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_rank_label.add_theme_color_override("font_color", Color("#b45309"))
	_res_rank_label.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_res_rank_label)

	_res_comment_label = Label.new()
	_res_comment_label.name = "ResultsCommentLabel"
	_res_comment_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_comment_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_res_comment_label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	_res_comment_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_res_comment_label)

	_res_summary_label = Label.new()
	_res_summary_label.name = "ResultsSummaryLabel"
	_res_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_res_summary_label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK_MUTED)
	_res_summary_label.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_res_summary_label)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	_res_notebook_btn = Button.new()
	_res_notebook_btn.name = "ResultsNotebookButton"
	_res_notebook_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	NotebookTheme.style_button(_res_notebook_btn, Color("#fef08a"), Color("#ca8a04"))
	_res_notebook_btn.pressed.connect(_on_notebook_toggle_requested)
	btn_row.add_child(_res_notebook_btn)

	_res_retry_btn = Button.new()
	_res_retry_btn.name = "ResultsRetryButton"
	_res_retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	NotebookTheme.style_button(_res_retry_btn, Color("#bbf7d0"), Color("#16a34a"))
	_res_retry_btn.pressed.connect(_on_results_retry_pressed)
	btn_row.add_child(_res_retry_btn)

	_res_menu_btn = Button.new()
	_res_menu_btn.name = "ResultsMenuButton"
	_res_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	NotebookTheme.style_button(_res_menu_btn)
	_res_menu_btn.pressed.connect(_on_results_menu_pressed)
	btn_row.add_child(_res_menu_btn)


func _build_escape_qte_panel() -> void:
	_escape_qte_panel = PanelContainer.new()
	_escape_qte_panel.name = "EscapeQtePanel"
	_escape_qte_panel.visible = false
	_escape_qte_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_escape_qte_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_escape_qte_panel.offset_left = -210.0
	_escape_qte_panel.offset_right = 210.0
	_escape_qte_panel.offset_top = -175.0
	_escape_qte_panel.offset_bottom = -68.0
	_escape_qte_panel.add_theme_stylebox_override("panel", NotebookTheme.make_paper_box(Color("#dc2626")))
	add_child(_escape_qte_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_escape_qte_panel.add_child(vbox)

	_qte_label = Label.new()
	_qte_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qte_label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	_qte_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_qte_label)

	_qte_track = ColorRect.new()
	_qte_track.custom_minimum_size = Vector2(360.0, 26.0)
	_qte_track.color = Color("#1e293b")
	vbox.add_child(_qte_track)

	_qte_sweet_spot = ColorRect.new()
	_qte_sweet_spot.color = Color("#22c55e")
	_qte_sweet_spot.position = Vector2(130.0, 2.0)
	_qte_sweet_spot.size = Vector2(100.0, 22.0)
	_qte_track.add_child(_qte_sweet_spot)

	_qte_cursor = ColorRect.new()
	_qte_cursor.color = Color("#facc15")
	_qte_cursor.position = Vector2(0.0, 0.0)
	_qte_cursor.size = Vector2(10.0, 26.0)
	_qte_track.add_child(_qte_cursor)

	_qte_timer_bar = ProgressBar.new()
	_qte_timer_bar.custom_minimum_size = Vector2(360.0, 10.0)
	_qte_timer_bar.max_value = 100.0
	_qte_timer_bar.value = 100.0
	_qte_timer_bar.show_percentage = false
	NotebookTheme.style_progress_bar(_qte_timer_bar, Color("#ef4444"))
	vbox.add_child(_qte_timer_bar)


func _on_simple_refresh(_arg: String) -> void:
	_refresh_hud()


func _on_slowmo_changed(_active: bool) -> void:
	_refresh_slowmo()


func _on_character_sneak_changed(character_id: String, is_sneaking: bool) -> void:
	_sneak_states[character_id] = is_sneaking
	_refresh_hud()


func _on_character_flashlight_changed(character_id: String, is_on: bool) -> void:
	_flashlight_states[character_id] = is_on
	_refresh_hud()


func _on_trap_selected_changed(character_id: String, trap_id: String) -> void:
	_selected_traps[character_id] = trap_id
	_refresh_hud()


func _on_trap_stock_changed(_trap_id: String, _remaining: int) -> void:
	_refresh_hud()


func _on_phase_changed(new_phase: String) -> void:
	_hide_exit_confirm()
	if _escape_qte_panel != null and new_phase != GameState.PHASE_SIEGE:
		_escape_qte_panel.visible = false
	_refresh_hud()


func _on_wave_progress_changed(routed_count: int, total_count: int, prep_remaining: float) -> void:
	_routed_count = routed_count
	_total_count = total_count
	_prep_remaining = prep_remaining
	if _design_layer != null:
		_design_layer.prep_remaining = prep_remaining
	_refresh_wave_panel()


func _on_twin_captured(character_id: String, rescue_seconds: float) -> void:
	_rescue_timers[character_id] = rescue_seconds
	_refresh_hud()


func _on_twin_rescued(character_id: String, _rescuer_id: String) -> void:
	_rescue_timers[character_id] = 0.0
	_refresh_hud()


func _on_twin_carry_changed(_character_id: String, _arg: String) -> void:
	_refresh_hud()


func _on_escape_qte_updated(character_id: String, active: bool, cursor_pos: float, sweet_min: float, sweet_max: float, time_ratio: float) -> void:
	if _escape_qte_panel == null:
		return
	var hide_ui: bool = GameState != null and (GameState.phase != GameState.PHASE_SIEGE or GameState.is_notebook_open)
	if not active or hide_ui:
		_escape_qte_panel.visible = false
		return
	_escape_qte_panel.visible = true
	if _qte_label != null:
		var key_name: String = "L / E" if (InputRouter.is_ready and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL and character_id == InputRouter.CHAR_CONSTANTINO) else "E"
		_qte_label.text = tr("HUD_QTE_ESCAPE") % key_name
	if _qte_track != null:
		var track_w: float = maxf(200.0, _qte_track.size.x if _qte_track.size.x > 10.0 else _qte_track.custom_minimum_size.x)
		if _qte_sweet_spot != null:
			_qte_sweet_spot.position = Vector2(clampf(sweet_min, 0.0, 1.0) * track_w, 2.0)
			_qte_sweet_spot.size = Vector2(maxf(8.0, (clampf(sweet_max, 0.0, 1.0) - clampf(sweet_min, 0.0, 1.0)) * track_w), 22.0)
		if _qte_cursor != null:
			_qte_cursor.position = Vector2(clampf(cursor_pos, 0.0, 1.0) * (track_w - _qte_cursor.size.x), 0.0)
	if _qte_timer_bar != null:
		_qte_timer_bar.value = clampf(time_ratio, 0.0, 1.0) * 100.0


func _on_rescue_timer_updated(character_id: String, remaining_seconds: float) -> void:
	_rescue_timers[character_id] = remaining_seconds
	_refresh_character_lines()


func _on_act_finished(_victory: bool, _reason_key: String) -> void:
	_refresh_hud()


func _on_interact_prompt_changed(prompt_text: String, world_pos: Vector3, prompt_visible: bool) -> void:
	var hide_in_ui: bool = GameState != null and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open)
	_prompt_visible = prompt_visible and not prompt_text.is_empty() and not hide_in_ui
	_prompt_world_pos = world_pos
	if interact_prompt_panel != null:
		interact_prompt_panel.visible = _prompt_visible
	if interact_prompt_label != null and _prompt_visible:
		interact_prompt_label.text = prompt_text


func _on_tutorial_step_changed(step_index: int, total_steps: int, title_key: String, desc_key: String, active: bool) -> void:
	_last_tut_step = step_index
	_last_tut_total = total_steps
	_last_tut_title_key = title_key
	_last_tut_desc_key = desc_key
	var in_menu_or_nb: bool = GameState != null and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open)
	if tutorial_panel != null:
		tutorial_panel.visible = active and not in_menu_or_nb
	if active:
		if tutorial_step_label != null:
			tutorial_step_label.text = tr("TUT_STEP_HEADER") % [step_index, total_steps]
		if tutorial_title_label != null:
			tutorial_title_label.text = tr(title_key)
		if tutorial_desc_label != null:
			tutorial_desc_label.text = tr(desc_key)
	_refresh_wave_panel()


func _on_tutorial_completed() -> void:
	if tutorial_panel != null:
		tutorial_panel.visible = false
	_refresh_wave_panel()


func _on_exp_changed(_total_exp: int, _delta_exp: int, _reason_key: String) -> void:
	_refresh_wave_panel()
	if GameState != null and GameState.is_notebook_open:
		_refresh_notebook_overlay()


func _on_tiimo_bond_changed(_bond_points: int, _bond_level: int, _threshold: int) -> void:
	_refresh_character_lines()


func _on_survival_state_changed(_character_id: String, _battery_pct: float, _fear_pct: float) -> void:
	_refresh_character_lines()
	_refresh_fear_overlay()


func _on_streak_changed(_count: int, _mult: float, _remaining: float) -> void:
	_refresh_wave_panel()


func _on_cleanup_progress_changed(_cleaned: int, _total: int, _remaining: float) -> void:
	_refresh_cleanup_banner()
	_refresh_wave_panel()


func _on_network_state_changed(_state: String, _detail: String, _peers: int) -> void:
	_refresh_main_menu()


func _on_notebook_toggle_requested() -> void:
	if GameState == null or not GameState.is_ready:
		return
	GameState.set_notebook_open(not GameState.is_notebook_open)
	_refresh_hud()


func _on_menu_toggle_requested() -> void:
	if GameState == null or not GameState.is_ready:
		return
	if GameState.is_notebook_open:
		GameState.set_notebook_open(false)
		_refresh_hud()
		return
	if GameState.phase == GameState.PHASE_MENU:
		return
	# Con el acto terminado no hay nada que perder: volver directo.
	var act_over: bool = GameState.phase == GameState.PHASE_VICTORY or GameState.phase == GameState.PHASE_DEFEAT
	if act_over or Time.get_ticks_msec() < _exit_confirm_deadline_msec:
		_hide_exit_confirm()
		if EventBus != null:
			EventBus.return_to_menu_requested.emit()
		return
	# Primer Esc en pleno acto: pedir confirmación (tiempo real, ignora la cámara lenta).
	_exit_confirm_deadline_msec = Time.get_ticks_msec() + EXIT_CONFIRM_WINDOW_MSEC
	if _exit_confirm_label != null:
		_exit_confirm_label.text = tr("HUD_EXIT_CONFIRM")
	if _exit_confirm_panel != null:
		_exit_confirm_panel.visible = true


func _hide_exit_confirm() -> void:
	_exit_confirm_deadline_msec = 0
	if _exit_confirm_panel != null:
		_exit_confirm_panel.visible = false


func _build_exit_confirm_panel() -> void:
	_exit_confirm_panel = PanelContainer.new()
	_exit_confirm_panel.name = "ExitConfirmPanel"
	_exit_confirm_panel.visible = false
	_exit_confirm_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exit_confirm_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_exit_confirm_panel.offset_left = -260.0
	_exit_confirm_panel.offset_right = 260.0
	_exit_confirm_panel.offset_top = 230.0
	_exit_confirm_panel.offset_bottom = 276.0
	_exit_confirm_panel.add_theme_stylebox_override("panel", NotebookTheme.make_paper_box(Color("#dc2626")))
	add_child(_exit_confirm_panel)

	_exit_confirm_label = Label.new()
	_exit_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exit_confirm_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_exit_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_exit_confirm_label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	_exit_confirm_label.add_theme_font_size_override("font_size", 16)
	_exit_confirm_panel.add_child(_exit_confirm_label)


func _on_onomatopoeia_requested(text_key: String, world_pos: Vector3, accent_color: Color) -> void:
	if onom_container == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return

	var screen_pos: Vector2 = cam.unproject_position(world_pos)
	var lbl: Label = Label.new()
	lbl.text = tr(text_key)
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", accent_color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.position = screen_pos - Vector2(45.0, 20.0)
	onom_container.add_child(lbl)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 48.0, 0.95)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.95)
	tween.chain().tween_callback(lbl.queue_free)


func _refresh_hud() -> void:
	var current_phase: String = GameState.phase if GameState.is_ready else GameState.PHASE_MENU
	var in_menu: bool = current_phase == GameState.PHASE_MENU
	var nb_open: bool = GameState.is_ready and GameState.is_notebook_open
	var show_gameplay_hud: bool = not in_menu and not nb_open

	if _design_layer != null:
		_design_layer.visible = show_gameplay_hud
		if show_gameplay_hud:
			_design_layer.refresh()
	if tutorial_panel != null:
		var tut_on: bool = GameState.is_ready and GameState.tutorial_active
		tutorial_panel.visible = show_gameplay_hud and tut_on
		if tut_on and not _last_tut_title_key.is_empty():
			if tutorial_step_label != null:
				tutorial_step_label.text = tr("TUT_STEP_HEADER") % [_last_tut_step, _last_tut_total]
			if tutorial_title_label != null:
				tutorial_title_label.text = tr(_last_tut_title_key)
			if tutorial_desc_label != null:
				tutorial_desc_label.text = tr(_last_tut_desc_key)

	var is_2p: bool = InputRouter.is_ready and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	if mode_label != null:
		mode_label.text = tr("HUD_MODE_2P_LOCAL") if is_2p else tr("HUD_MODE_1P")
	if partner_label != null:
		partner_label.visible = not is_2p
		if not is_2p:
			var is_follow: bool = not InputRouter.is_ready or InputRouter.partner_mode == InputRouter.PARTNER_FOLLOW
			partner_label.text = tr("HUD_PARTNER_FOLLOW") if is_follow else tr("HUD_PARTNER_STAY")
	if hint_label != null:
		hint_label.text = tr("HUD_HINT_2P") if is_2p else tr("HUD_HINT_1P")

	_refresh_character_lines()
	_refresh_wave_panel()
	_refresh_slowmo()
	_refresh_fear_overlay()
	_refresh_cleanup_banner()
	_refresh_main_menu()
	_refresh_notebook_overlay()
	_refresh_results_overlay()


func _refresh_character_lines() -> void:
	if maximo_label != null:
		maximo_label.text = _format_character_line(InputRouter.CHAR_MAXIMO, "CHAR_MAXIMO")
	if constantino_label != null:
		constantino_label.text = _format_character_line(InputRouter.CHAR_CONSTANTINO, "CHAR_CONSTANTINO")
	if tiimo_label != null:
		var lvl: int = GameState.tiimo_bond_level if GameState.is_ready else 0
		if lvl >= 1:
			tiimo_label.text = tr("HUD_TIIMO_BOND_1")
		else:
			var pts: int = GameState.tiimo_bond_points if GameState.is_ready else 0
			var thr: int = GameState.tiimo_bond_threshold if GameState.is_ready else 100
			tiimo_label.text = tr("HUD_TIIMO_BOND_0") % [pts, thr]
	if skills_label != null:
		var active_id: String = InputRouter.active_character_id if InputRouter.is_ready else InputRouter.CHAR_MAXIMO
		if active_id == InputRouter.CHAR_CONSTANTINO:
			var con: BaseCharacter = _find_twin_node(InputRouter.CHAR_CONSTANTINO)
			var charges: int = con.fart_charges if con != null else 3
			skills_label.text = tr("HUD_SKILLS_CONSTANTINO") % charges
		else:
			skills_label.text = tr("HUD_SKILLS_MAXIMO")

	var active_twin: BaseCharacter = _find_twin_node(InputRouter.active_character_id if InputRouter.is_ready else InputRouter.CHAR_MAXIMO)
	if active_twin != null:
		if _battery_bar != null:
			_battery_bar.value = active_twin.battery_level
		if _fear_bar != null:
			_fear_bar.value = active_twin.fear_level


func _find_twin_node(char_id: String) -> BaseCharacter:
	for node: Node in get_tree().get_nodes_in_group("twins"):
		if node is BaseCharacter and (node as BaseCharacter).character_id == char_id:
			return node as BaseCharacter
	return null


func _format_character_line(char_id: String, name_key: String) -> String:
	var is_cap: bool = GameState.is_ready and bool(GameState.captured_twins.get(char_id, false))
	if is_cap:
		var rem: int = int(ceil(float(_rescue_timers.get(char_id, 0.0))))
		return "%s [%s: %ds]" % [tr(name_key), tr("HUD_CAPTURED"), rem]

	var twin: BaseCharacter = _find_twin_node(char_id)
	var controlled: bool = InputRouter.is_character_controlled(char_id) if InputRouter.is_ready else (char_id == InputRouter.CHAR_MAXIMO)
	var control_text: String = tr("HUD_ACTIVE") if controlled else tr("HUD_STANDBY")

	var posture_text: String = tr("HUD_STATE_STANDING")
	if twin != null and twin.is_being_carried:
		posture_text = tr("HUD_BEING_CARRIED")
	elif twin != null and twin.is_paralyzed:
		posture_text = tr("HUD_PARALYZED")
	elif twin != null and twin.is_hyperfocused:
		posture_text = tr("HUD_HYPERFOCUS")
	elif twin != null and twin.is_hidden:
		posture_text = tr("HUD_HIDDEN")
	elif bool(_sneak_states.get(char_id, false)):
		posture_text = tr("HUD_STATE_SNEAKING")

	var item_text: String = ""
	if twin != null and twin.is_carrying_chair:
		item_text = tr("HUD_CARRYING_CHAIR")
	else:
		var trap_id: String = str(_selected_traps.get(char_id, "bolitas"))
		var trap_key: String = str(ConfigLoader.get_trap_config(trap_id).get("display_name_key", "TRAP_BOLITAS"))
		item_text = "%s: %s" % [tr("HUD_TRAP_LABEL"), tr(trap_key)]

	var fl_text: String = tr("HUD_FLASHLIGHT_ON") if bool(_flashlight_states.get(char_id, true)) else tr("HUD_FLASHLIGHT_OFF")
	var bat_val: int = int(ceil(twin.battery_level)) if twin != null else 100
	var fear_val: int = int(ceil(twin.fear_level)) if twin != null else 0
	var pkt_count: int = twin.pocket_items.size() if twin != null else 1
	var pkt_max: int = twin.max_pocket_slots if twin != null else 2
	var cap_key: String = "HUD_BACKPACK_SHORT" if (twin != null and twin.has_backpack) else "HUD_POCKETS_SHORT"
	var bat_str: String = tr("HUD_BATTERY_SHORT") % bat_val
	var fear_str: String = tr("HUD_FEAR_SHORT") % fear_val
	var cap_str: String = tr(cap_key) % [pkt_count, pkt_max]
	return "%s [%s] | %s | %s (%s) | %s | %s | %s" % [tr(name_key), control_text, posture_text, fl_text, bat_str, fear_str, cap_str, item_text]


func _refresh_wave_panel() -> void:
	var current_phase: String = GameState.phase if GameState.is_ready else GameState.PHASE_MENU
	if phase_label != null:
		match current_phase:
			GameState.PHASE_PREP:
				if GameState.is_ready and GameState.tutorial_active:
					phase_label.text = tr("HUD_PHASE_TUTORIAL") % [GameState.tutorial_step_index, GameState.tutorial_total_steps]
				else:
					phase_label.text = "%s (%ds)" % [tr("HUD_PHASE_PREP"), int(ceil(_prep_remaining))]
			GameState.PHASE_SIEGE:
				phase_label.text = tr("HUD_PHASE_SIEGE")
			GameState.PHASE_CLEANUP:
				var rem_c: int = int(ceil(GameState.cleanup_remaining)) if GameState.is_ready else 15
				phase_label.text = tr("HUD_PHASE_CLEANUP") % rem_c
			GameState.PHASE_VICTORY:
				phase_label.text = tr("HUD_PHASE_VICTORY")
			GameState.PHASE_DEFEAT:
				phase_label.text = tr("HUD_PHASE_DEFEAT")

	if wave_label != null:
		var total_th: int = GameState.total_thieves if GameState.is_ready else _total_count
		var routed_th: int = GameState.routed_thieves if GameState.is_ready else _routed_count
		var remaining_thieves: int = maxi(0, total_th - routed_th)
		wave_label.text = "%s: %d/%d" % [tr("HUD_THIEVES_LEFT"), remaining_thieves, total_th]

	if stock_label != null and GameState.is_ready:
		var active_id: String = InputRouter.active_character_id if InputRouter.is_ready else InputRouter.CHAR_MAXIMO
		var active_twin: BaseCharacter = _find_twin_node(active_id)
		var bolitas_cnt: int = active_twin.get_pocket_count("bolitas") if active_twin != null else 0
		var det_cnt: int = active_twin.get_pocket_count("detergente") if active_twin != null else 0
		var owner_key: String = "CHAR_CONSTANTINO" if active_id == InputRouter.CHAR_CONSTANTINO else "CHAR_MAXIMO"
		stock_label.text = "%s: %s %d | %s %d" % [
			tr("HUD_POCKETS_OF") % tr(owner_key),
			tr("TRAP_BOLITAS"), bolitas_cnt,
			tr("TRAP_DETERGENTE"), det_cnt
		]
	if exp_label != null and GameState.is_ready:
		exp_label.text = tr("HUD_EXP_LABEL") % GameState.session_exp

	if _streak_label != null:
		var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
		var mult: float = float(prog.call("get_current_multiplier")) if prog != null and prog.has_method("get_current_multiplier") else 1.0
		var cnt: int = int(prog.get("streak_count")) if prog != null else 0
		_streak_label.text = tr("HUD_STREAK") % [mult, cnt]

	if _diff_badge_label != null and ConfigLoader.is_valid and GameState.is_ready:
		var diff_cfg: Dictionary = ConfigLoader.get_difficulty(GameState.selected_difficulty)
		_diff_badge_label.text = tr("HUD_DIFF_SHORT") % tr(str(diff_cfg.get("label_key", "DIFF_EASY")))

	if _notebook_hint_label != null:
		_notebook_hint_label.text = tr("HUD_NOTEBOOK_HINT")


func _refresh_slowmo() -> void:
	var active: bool = InputRouter.is_ready and InputRouter.is_tactical_slowmo
	if slowmo_banner != null:
		slowmo_banner.visible = active and _design_layer == null
	if slowmo_label != null and active:
		slowmo_label.text = tr("HUD_SLOWMO_ACTIVE")


func _refresh_fear_overlay() -> void:
	if fear_overlay == null:
		return
	if GameState != null and (GameState.phase == GameState.PHASE_MENU or GameState.phase == GameState.PHASE_CLEANUP):
		fear_overlay.color.a = 0.0
		return
	var active_id: String = InputRouter.active_character_id if InputRouter.is_ready else InputRouter.CHAR_MAXIMO
	var active_twin: BaseCharacter = _find_twin_node(active_id)
	var fear_val: float = active_twin.fear_level if active_twin != null else 0.0
	var alpha: float = clampf((fear_val - 45.0) / 55.0, 0.0, 1.0) * 0.32
	if active_twin != null and active_twin.is_paralyzed:
		alpha = maxf(alpha, 0.36)
	fear_overlay.color.a = alpha


func _refresh_cleanup_banner() -> void:
	if _cleanup_banner == null or _cleanup_label == null:
		return
	var is_shown: bool = GameState != null and GameState.phase == GameState.PHASE_CLEANUP and not GameState.is_notebook_open
	_cleanup_banner.visible = is_shown
	if is_shown:
		_cleanup_label.text = tr("HUD_CLEANUP_BANNER") % [
			GameState.cleanup_cleaned_mess,
			GameState.cleanup_total_mess,
			int(ceil(GameState.cleanup_remaining))
		]


func _refresh_main_menu() -> void:
	if _main_menu_overlay == null:
		return
	var is_shown: bool = GameState != null and GameState.phase == GameState.PHASE_MENU and not GameState.is_notebook_open
	_main_menu_overlay.visible = is_shown
	if not is_shown:
		return

	if _menu_title_label != null:
		_menu_title_label.text = tr("GAME_TITLE")
	if _menu_subtitle_label != null:
		_menu_subtitle_label.text = tr("MENU_SUBTITLE")
	if _menu_play_btn != null:
		_menu_play_btn.text = tr("MENU_PLAY_ACT1")
	if _menu_notebook_btn != null:
		_menu_notebook_btn.text = tr("MENU_NOTEBOOK")
	if _menu_tagline_label != null:
		_menu_tagline_label.text = tr("MENU_TAGLINE")
	if _menu_no_entry_label != null:
		_menu_no_entry_label.text = tr("MENU_NO_ENTRY")
	if _menu_photo_caption_label != null:
		_menu_photo_caption_label.text = tr("MENU_PHOTO_CAPTION")
	if _menu_map_title_label != null:
		_menu_map_title_label.text = tr("MENU_MAP_TITLE")
	for act_i: int in range(_menu_act_labels.size()):
		var status_key: String = "MENU_ACT_CURRENT" if act_i == 0 else "MENU_ACT_LOCKED"
		_menu_act_labels[act_i].text = "%s %s — %s" % ["★" if act_i == 0 else "✕", tr("MENU_ACT_%d" % (act_i + 1)), tr(status_key)]
	for tab: Button in _menu_tab_buttons:
		tab.text = tr(str(tab.get_meta("label_key", "")))

	if ConfigLoader.is_valid and GameState != null:
		var diff_cfg: Dictionary = ConfigLoader.get_difficulty(GameState.selected_difficulty)
		if _menu_diff_btn != null:
			_menu_diff_btn.text = tr("MENU_DIFFICULTY") % tr(str(diff_cfg.get("label_key", "DIFF_EASY")))
		if _menu_diff_info_label != null:
			var th: int = maxi(2, ConfigLoader.get_difficulty_wave_roster(GameState.selected_difficulty).size())
			var prep_s: int = int(diff_cfg.get("prep_seconds", 60))
			var exp_m: float = float(diff_cfg.get("exp_multiplier", 1.0))
			_menu_diff_info_label.text = tr("MENU_DIFF_INFO") % [th, prep_s, exp_m]

	var is_2p: bool = InputRouter.is_ready and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	if _menu_mode_btn != null:
		_menu_mode_btn.text = tr("MENU_MODE") % (tr("HUD_MODE_2P_LOCAL") if is_2p else tr("HUD_MODE_1P"))
	if _menu_locale_btn != null:
		var loc: String = LocalizationManager.active_locale if LocalizationManager.is_ready else "es"
		_menu_locale_btn.text = "%s: %s" % [tr("UI_LANGUAGE"), loc.to_upper()]
	if _menu_tutorial_btn != null:
		var tut_on: bool = ConfigLoader.is_tutorial_enabled()
		_menu_tutorial_btn.text = tr("MENU_TUTORIAL_ON") if tut_on else tr("MENU_TUTORIAL_OFF")

	if _menu_lan_title_label != null:
		_menu_lan_title_label.text = tr("MENU_LAN_SECTION")
	var net: Node = get_tree().root.get_node_or_null("NetworkManager")
	var net_state: String = str(net.get("net_state")) if net != null else "offline"
	var port: int = int(net.get("default_port")) if net != null else 24567
	var peers: int = int(net.call("get_peer_count")) if net != null and net.has_method("get_peer_count") else 0
	if _menu_lan_host_btn != null:
		_menu_lan_host_btn.text = tr("MENU_LAN_STOP") if net_state != "offline" else tr("MENU_LAN_HOST")
	if _menu_lan_join_btn != null:
		_menu_lan_join_btn.text = tr("MENU_LAN_JOIN")
		_menu_lan_join_btn.disabled = net_state != "offline"
	if _menu_lan_status_label != null:
		match net_state:
			"hosting":
				_menu_lan_status_label.text = tr("MENU_LAN_HOSTING") % [port, peers]
			"connecting":
				var host_ip: String = _menu_lan_ip_edit.text if _menu_lan_ip_edit != null else "127.0.0.1"
				_menu_lan_status_label.text = tr("MENU_LAN_CONNECTING") % [host_ip, port]
			"connected":
				_menu_lan_status_label.text = tr("MENU_LAN_CONNECTED") % peers
			_:
				var last_err: String = str(net.get("last_error")) if net != null else ""
				if not last_err.is_empty():
					_menu_lan_status_label.text = tr("MENU_LAN_ERROR") % last_err
				else:
					_menu_lan_status_label.text = tr("MENU_LAN_OFFLINE")


func _refresh_notebook_overlay() -> void:
	if _notebook_overlay == null:
		return
	var is_shown: bool = GameState != null and GameState.is_notebook_open
	_notebook_overlay.visible = is_shown
	if not is_shown:
		return

	if _nb_title_label != null:
		_nb_title_label.text = tr("NB_TITLE")
	if _nb_close_btn != null:
		_nb_close_btn.text = tr("NB_CLOSE")

	var char_keys: Dictionary = {
		"maximo": "CHAR_MAXIMO",
		"constantino": "CHAR_CONSTANTINO",
		"tiimo": "CHAR_TIIMO",
	}
	for cid: String in _nb_char_buttons.keys():
		var btn: Button = _nb_char_buttons[cid] as Button
		btn.text = tr(str(char_keys[cid]))
		var is_sel: bool = cid == _nb_selected_char
		NotebookTheme.style_button(
			btn,
			Color("#93c5fd") if is_sel else Color("#e2e8f0"),
			Color("#1d4ed8") if is_sel else Color("#64748b")
		)

	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	if prog == null or _nb_body_vbox == null:
		return

	var avail: int = int(prog.call("get_available_points", _nb_selected_char))
	var spent: int = int(prog.call("get_spent_points", _nb_selected_char))
	var max_pts: int = int(prog.get("max_points_per_character"))
	var tot_exp: int = GameState.session_exp if GameState != null else 0
	if _nb_points_label != null:
		_nb_points_label.text = tr("NB_POINTS_FMT") % [avail, spent, max_pts, tot_exp]

	for child: Node in _nb_body_vbox.get_children():
		child.queue_free()

	var attr_header: Label = Label.new()
	attr_header.text = tr("NB_ATTRIBUTES")
	attr_header.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	attr_header.add_theme_font_size_override("font_size", 15)
	_nb_body_vbox.add_child(attr_header)

	var attr_grid: HBoxContainer = HBoxContainer.new()
	attr_grid.add_theme_constant_override("separation", 8)
	_nb_body_vbox.add_child(attr_grid)

	var max_attr: int = int(prog.get("max_attribute_level"))
	for raw_attr: Variant in prog.call("get_attribute_defs", _nb_selected_char):
		if not (raw_attr is Dictionary):
			continue
		var adef: Dictionary = raw_attr as Dictionary
		var aid: String = str(adef.get("id", ""))
		var lvl: int = int(prog.call("get_attribute_level", _nb_selected_char, aid))
		var can_up: bool = bool(prog.call("can_upgrade_attribute", _nb_selected_char, aid))

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", NotebookTheme.make_card_box())
		attr_grid.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var name_lbl: Label = Label.new()
		name_lbl.text = "%s (%d/%d)" % [tr(str(adef.get("name_key", ""))), lvl, max_attr]
		name_lbl.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
		name_lbl.add_theme_font_size_override("font_size", 14)
		cv.add_child(name_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = tr(str(adef.get("desc_key", "")))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_color_override("font_color", NotebookTheme.COLOR_INK_MUTED)
		desc_lbl.add_theme_font_size_override("font_size", 12)
		cv.add_child(desc_lbl)

		var up_btn: Button = Button.new()
		up_btn.text = tr("NB_MAXED") if lvl >= max_attr else tr("NB_UPGRADE_BTN")
		up_btn.disabled = not can_up
		NotebookTheme.style_button(up_btn, Color("#bbf7d0"), Color("#16a34a"))
		up_btn.pressed.connect(_on_upgrade_attribute_pressed.bind(aid))
		cv.add_child(up_btn)

	var br_header: Label = Label.new()
	br_header.text = tr("NB_BRANCHES")
	br_header.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	br_header.add_theme_font_size_override("font_size", 15)
	_nb_body_vbox.add_child(br_header)

	var br_row: HBoxContainer = HBoxContainer.new()
	br_row.add_theme_constant_override("separation", 10)
	_nb_body_vbox.add_child(br_row)

	for bkey: String in ["a", "b"]:
		var bdef: Dictionary = prog.call("get_branch_def", _nb_selected_char, bkey)
		var cur_tier: int = int(prog.call("get_branch_tier", _nb_selected_char, bkey))
		var t3_locked: bool = bool(prog.call("is_branch_tier3_locked", _nb_selected_char, bkey))

		var b_card: PanelContainer = PanelContainer.new()
		b_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_card.add_theme_stylebox_override("panel", NotebookTheme.make_card_box(Color("#fdf8ec"), Color("#3b82f6")))
		br_row.add_child(b_card)

		var bv: VBoxContainer = VBoxContainer.new()
		bv.add_theme_constant_override("separation", 6)
		b_card.add_child(bv)

		var b_title: Label = Label.new()
		b_title.text = tr(str(bdef.get("name_key", "")))
		b_title.add_theme_color_override("font_color", Color("#1e40af"))
		b_title.add_theme_font_size_override("font_size", 15)
		bv.add_child(b_title)

		for raw_tier: Variant in bdef.get("tiers", []):
			if not (raw_tier is Dictionary):
				continue
			var tdef: Dictionary = raw_tier as Dictionary
			var tier_num: int = int(tdef.get("tier", 1))
			var cost: int = int(tdef.get("cost", tier_num))
			var is_owned: bool = cur_tier >= tier_num
			var is_mutual_lock: bool = tier_num >= 3 and t3_locked and not is_owned
			var can_unlock: bool = bool(prog.call("can_unlock_branch_tier", _nb_selected_char, bkey, tier_num))

			var t_box: PanelContainer = PanelContainer.new()
			t_box.add_theme_stylebox_override("panel", NotebookTheme.make_card_box(
				Color("#dcfce7") if is_owned else (Color("#fee2e2") if is_mutual_lock else Color("#f1f5f9")),
				Color("#16a34a") if is_owned else (Color("#dc2626") if is_mutual_lock else Color("#94a3b8"))
			))
			bv.add_child(t_box)

			var tv: VBoxContainer = VBoxContainer.new()
			tv.add_theme_constant_override("separation", 3)
			t_box.add_child(tv)

			var t_name: Label = Label.new()
			t_name.text = tr(str(tdef.get("name_key", "")))
			t_name.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
			t_name.add_theme_font_size_override("font_size", 13)
			tv.add_child(t_name)

			var t_desc: Label = Label.new()
			t_desc.text = tr(str(tdef.get("desc_key", "")))
			t_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t_desc.add_theme_color_override("font_color", NotebookTheme.COLOR_INK_MUTED)
			t_desc.add_theme_font_size_override("font_size", 12)
			tv.add_child(t_desc)

			var t_btn: Button = Button.new()
			if is_owned:
				t_btn.text = tr("NB_UNLOCKED")
				t_btn.disabled = true
			elif is_mutual_lock:
				t_btn.text = tr("NB_LOCKED_MUTUAL")
				t_btn.disabled = true
			else:
				t_btn.text = tr("NB_UNLOCK_BTN") % cost
				t_btn.disabled = not can_unlock
			NotebookTheme.style_button(t_btn, Color("#fef08a"), Color("#ca8a04"))
			t_btn.pressed.connect(_on_unlock_branch_pressed.bind(bkey, tier_num))
			tv.add_child(t_btn)


func _refresh_results_overlay() -> void:
	if _results_overlay == null:
		return
	var current_phase: String = GameState.phase if GameState.is_ready else GameState.PHASE_MENU
	var is_shown: bool = (current_phase == GameState.PHASE_VICTORY or current_phase == GameState.PHASE_DEFEAT) and not GameState.is_notebook_open
	_results_overlay.visible = is_shown
	if not is_shown:
		return

	var is_victory: bool = current_phase == GameState.PHASE_VICTORY
	if _res_title_label != null:
		_res_title_label.text = tr("RESULTS_TITLE_VICTORY") if is_victory else tr("RESULTS_TITLE_DEFEAT")
	if _res_rank_label != null:
		_res_rank_label.visible = is_victory
		if is_victory:
			_res_rank_label.text = tr("RESULTS_RANK_LABEL") % GameState.final_rank
	if _res_comment_label != null:
		_res_comment_label.text = tr(GameState.final_rank_comment_key) if is_victory else tr(GameState.finish_reason_key)
	if _res_summary_label != null:
		var cap_text: String = tr("UI_YES") if GameState.had_any_capture else tr("UI_NO")
		_res_summary_label.text = tr("RESULTS_SUMMARY_FMT") % [
			GameState.act_exp_earned,
			GameState.session_exp,
			GameState.max_streak_mult,
			GameState.cleanup_cleaned_mess,
			GameState.cleanup_total_mess,
			cap_text,
		]
	if _res_notebook_btn != null:
		_res_notebook_btn.text = tr("MENU_NOTEBOOK")
	if _res_retry_btn != null:
		_res_retry_btn.text = tr("MENU_RETRY")
	if _res_menu_btn != null:
		_res_menu_btn.text = tr("MENU_BACK")


func _on_menu_play_pressed() -> void:
	if GameState != null:
		GameState.set_notebook_open(false)
	if EventBus != null:
		EventBus.start_game_requested.emit()


func _on_menu_cycle_difficulty_pressed() -> void:
	if not ConfigLoader.is_valid or GameState == null:
		return
	var keys: Array[String] = ConfigLoader.get_difficulty_keys()
	if keys.is_empty():
		return
	var idx: int = keys.find(GameState.selected_difficulty)
	var next_key: String = keys[(idx + 1) % keys.size()]
	GameState.set_difficulty(next_key)


func _on_menu_toggle_mode_pressed() -> void:
	if not InputRouter.is_ready:
		return
	var next_mode: String = InputRouter.MODE_2P_LOCAL if InputRouter.coop_mode == InputRouter.MODE_1P else InputRouter.MODE_1P
	InputRouter.set_coop_mode(next_mode)


func _on_menu_cycle_locale_pressed() -> void:
	if not LocalizationManager.is_ready or LocalizationManager.supported_locales.is_empty():
		return
	var locs: Array[String] = LocalizationManager.supported_locales
	var idx: int = locs.find(LocalizationManager.active_locale)
	var next_loc: String = locs[(idx + 1) % locs.size()]
	LocalizationManager.set_locale(next_loc)


func _on_menu_toggle_tutorial_pressed() -> void:
	if not ConfigLoader.is_valid:
		return
	var tut_cfg: Dictionary = ConfigLoader.game_config["tutorial"]
	var cur: bool = bool(tut_cfg.get("enabled", true))
	tut_cfg["enabled"] = not cur
	if not cur and GameState != null:
		GameState.tutorial_completed_once = false
	_refresh_main_menu()


func _on_menu_lan_host_pressed() -> void:
	var net: Node = get_tree().root.get_node_or_null("NetworkManager")
	if net == null:
		return
	if str(net.get("net_state")) != "offline":
		net.call("disconnect_lan")
	else:
		net.call("host_lan")
	_refresh_main_menu()


func _on_menu_lan_join_pressed() -> void:
	var net: Node = get_tree().root.get_node_or_null("NetworkManager")
	if net == null:
		return
	var host_addr: String = _menu_lan_ip_edit.text if _menu_lan_ip_edit != null else ""
	net.call("join_lan", host_addr)
	_refresh_main_menu()


func _on_notebook_select_char(cid: String) -> void:
	_nb_selected_char = cid
	_refresh_notebook_overlay()


func _on_upgrade_attribute_pressed(attr_id: String) -> void:
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	if prog != null:
		prog.call("upgrade_attribute", _nb_selected_char, attr_id)
		_refresh_notebook_overlay()


func _on_unlock_branch_pressed(branch_key: String, tier: int) -> void:
	var prog: Node = get_tree().root.get_node_or_null("ProgressionManager")
	if prog != null:
		prog.call("unlock_branch_tier", _nb_selected_char, branch_key, tier)
		_refresh_notebook_overlay()


func _on_results_retry_pressed() -> void:
	if EventBus != null:
		EventBus.restart_act_requested.emit()


func _on_results_menu_pressed() -> void:
	if EventBus != null:
		EventBus.return_to_menu_requested.emit()
