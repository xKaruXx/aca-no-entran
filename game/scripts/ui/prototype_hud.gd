extends CanvasLayer
const Glyph := preload("res://scripts/ui/control_glyph.gd")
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
var _comic: Control
var _reunion: Control
var _menu_play_btn: Button = null
var _menu_new_btn: Button
var _display := preload("res://scripts/ui/display_menu.gd").new()
var _slots := preload("res://scripts/ui/campaign_slots.gd").new()
var _slot_pending := 1
var _new_prompt: ColorRect
var _keep_save: Button
var _replace_save: Button
var _reset_warning: Label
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
var _menu_act_labels: Array[Button] = []
var _selected_act := 1
var _menu_tab_buttons: Array[Button] = []

var _notebook_overlay: PanelContainer = null
var _book
var _album := preload("res://scripts/ui/sticker_book.gd").new()
var _nb_char_buttons: Dictionary = {}
var _menu_controls: Label
var _menu_pad := false
var _menu_sticks := {}
var _return_focus: Control
var _nb_selected_char: String = "maximo"

var _results_overlay: PanelContainer = null
var _res_title_label: Label = null
var _res_rank_label: Label = null
var _res_comment_label: Label = null
var _res_summary_label: Label = null
var _awards := preload("res://scripts/ui/sticker_awards.gd").new()
var _res_thefts: PanelContainer
var _res_theft_grid: GridContainer
var _interlude := preload("res://scripts/ui/act_interlude.gd").new()
var _res_notebook_btn: Button = null
var _res_retry_btn: Button = null
var _res_menu_btn: Button = null

var _escape_panels := {}
var _fear_p2: ColorRect
@onready var _rig = get_node_or_null("../CameraRig")
@onready var _dog_label := get_node_or_null("../Tiimo/StatusLabel") as Label3D

const EXIT_CONFIRM_WINDOW_MSEC: int = 2500
var _exit_confirm_panel: PanelContainer = null
var _exit_confirm_label: Label = null
var _exit_confirm_deadline_msec: int = 0
var _showing_save_error := false

## HUD de juego con el diseño de design/HUB.jpeg (reemplaza los paneles de texto viejos).
var _design_layer: HudDesignLayer = null


func _ready() -> void:
	if DisplayServer.get_name()!="headless":
		preload("res://scripts/ui/comic_prologue.gd").prepare_resources()
	_selected_act = GameState.unlocked_act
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
	_fear_p2 = fear_overlay.duplicate() as ColorRect
	_fear_p2.name = "FearP2"
	add_child(_fear_p2)
	move_child(_fear_p2,1)
	_fear_p2.anchor_left = .5
	for cid in InputRouter.PLAYABLE_IDS:
		_build_escape_qte_panel(cid)
	_build_exit_confirm_panel()
	GameState.save_failed.connect(_show_save_error)
	if GameState.save_problem:
		_show_save_error()
	_build_design_layer()
	add_child(preload("res://scripts/ui/window_view.gd").new())

	if center_banner != null:
		center_banner.visible = false

	_connect_signals()
	_refresh_hud()


func _connect_signals() -> void:
	if EventBus == null:
		return
	EventBus.active_character_changed.connect(_on_simple_refresh)
	InputRouter.hints_changed.connect(_refresh_hud)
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
	if is_split_screen() != _fear_p2.visible:
		_refresh_fear_overlay()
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
		Glyph.attach(tutorial_desc_label,23)
		_build_guide_chips()
		tutorial_panel.offset_left = -270.0
		tutorial_panel.offset_right = 270.0
		tutorial_panel.offset_top = -176.0
		tutorial_panel.offset_bottom = -64.0
		tutorial_panel.add_theme_stylebox_override("panel", _design_box(Color("#f2b632")))
	if interact_prompt_panel != null:
		Glyph.attach(interact_prompt_label,22)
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

	# Posiciones sobre las tiras y las pestañas de la ilustración.
	var ink := Color("#231b18")
	_menu_title_label = _menu_label(canvas,Rect2(710,59,425,73),48,ink,HORIZONTAL_ALIGNMENT_CENTER)
	_menu_title_label.name = "MenuTitleLabel"
	_menu_title_label.rotation_degrees = -1.4
	_menu_title_label.add_theme_constant_override("outline_size",2)
	_menu_title_label.add_theme_color_override("font_outline_color",ink)
	_menu_tagline_label = _menu_label(canvas,Rect2(714,130,411,29),17,ink,HORIZONTAL_ALIGNMENT_CENTER)
	_menu_subtitle_label = _menu_label(canvas,Rect2(704,161,430,23),13,ink,HORIZONTAL_ALIGNMENT_CENTER)
	_menu_play_btn = _menu_button(canvas,"PlayAct1Button",Rect2(753,200,345,72),-1.5,34)
	_menu_play_btn.pressed.connect(_on_menu_play_pressed)
	_menu_play_btn.add_theme_constant_override("outline_size",5)
	_menu_play_btn.add_theme_color_override("font_outline_color",Color("#391d16"))
	_menu_play_btn.add_theme_constant_override("shadow_offset_y",2)
	for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		_menu_play_btn.add_theme_color_override(state,Color("#ffcf59") if state=="font_color" else Color("#fff6a1"))
	_menu_notebook_btn = _menu_button(canvas,"OpenNotebookButton",Rect2(740,299,311,41),1,18)
	_menu_notebook_btn.pressed.connect(_on_notebook_toggle_requested)
	_add_shortcut(_menu_notebook_btn,23)
	_menu_diff_btn = _menu_button(canvas,"DifficultyButton",Rect2(740,359,320,42),-.9,15)
	_menu_diff_btn.pressed.connect(_on_menu_cycle_difficulty_pressed)
	_menu_diff_info_label = _menu_label(canvas,Rect2(723,402,349,27),14,ink,HORIZONTAL_ALIGNMENT_CENTER)
	_menu_mode_btn = _menu_button(canvas,"ModeButton",Rect2(725,435,178,41),1,15)
	_menu_mode_btn.pressed.connect(_on_menu_toggle_mode_pressed)
	_menu_locale_btn = _menu_button(canvas,"LocaleButton",Rect2(946,435,110,41),-1,15)
	_menu_locale_btn.pressed.connect(_on_menu_cycle_locale_pressed)
	_menu_tutorial_btn = _menu_button(canvas,"TutorialToggleButton",Rect2(759,492,288,40),-.6,17)
	_menu_tutorial_btn.pressed.connect(_on_menu_toggle_tutorial_pressed)
	_menu_new_btn = _menu_button(canvas,"CampaignsButton",Rect2(742,543,305,38),-.6,17)
	_menu_new_btn.pressed.connect(_open_slots)
	_add_shortcut(_menu_new_btn,20)
	root.add_child(_display)
	_display.build(self,_menu_button(canvas,"DisplayButton",Rect2(749,592,290,40),-1.3,16))
	root.add_child(_slots)
	_slots.build(_menu_font)
	_slots.picked.connect(_pick_campaign)
	_slots.dismissed.connect(_close_slots)
	_slots.replace_requested.connect(_ask_new_campaign)
	_build_campaign_prompt(root)
	var tab_defs := [
		["MENU_TAB_PLAY",_on_menu_play_pressed],
		["MENU_TAB_NOTEBOOK",_on_notebook_toggle_requested],
		["MENU_TAB_DIFF",_on_menu_cycle_difficulty_pressed],
		["MENU_TAB_MODE",_on_menu_toggle_mode_pressed],
		["MENU_TAB_LANG",_on_menu_cycle_locale_pressed],
	]
	for i in tab_defs.size():
		var tab := _menu_button(canvas,"Tab%d"%i,Rect2(1150,154+65*i,111,42),3 if i%2==0 else -3,15)
		tab.set_meta("label_key",tab_defs[i][0])
		tab.pressed.connect(tab_defs[i][1])
		_menu_tab_buttons.append(tab)
	_menu_photo_caption_label = _menu_label(canvas,Rect2(142,229,230,32),18,ink,HORIZONTAL_ALIGNMENT_CENTER)
	_menu_photo_caption_label.rotation_degrees = -4
	_menu_no_entry_label = _menu_label(canvas,Rect2(394,108,165,76),21,Color("#ae281b"),HORIZONTAL_ALIGNMENT_CENTER)
	_menu_no_entry_label.rotation_degrees = 6
	_menu_no_entry_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_map_title_label = _menu_label(canvas,Rect2(108,284,398,42),21,ink,HORIZONTAL_ALIGNMENT_LEFT)
	for i in 6:
		var option := _menu_button(canvas,"Act%d"%(i+1),Rect2(140,328+33.5*i,293,31),-.35,16)
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option.pressed.connect(_select_act.bind(i+1))
		_menu_act_labels.append(option)
	_menu_lan_title_label = _menu_label(canvas,Rect2(119,550,380,32),15,ink,HORIZONTAL_ALIGNMENT_LEFT)
	_menu_lan_ip_edit = LineEdit.new()
	_menu_lan_ip_edit.name = "LanHostInput"
	_menu_lan_ip_edit.position = Vector2(122,584)
	_menu_lan_ip_edit.size = Vector2(98,35)
	_menu_lan_ip_edit.text = str(ConfigLoader.get_network_config().get("default_lan_host","127.0.0.1"))
	_menu_lan_ip_edit.add_theme_font_size_override("font_size",13)
	_menu_lan_ip_edit.add_theme_color_override("font_color",ink)
	_menu_lan_ip_edit.add_theme_color_override("caret_color",ink)
	_menu_lan_ip_edit.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	_menu_lan_ip_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	canvas.add_child(_menu_lan_ip_edit)
	_menu_lan_host_btn = _menu_button(canvas,"LanHostButton",Rect2(235,581,130,37),-.8,13)
	_menu_lan_host_btn.pressed.connect(_on_menu_lan_host_pressed)
	_menu_lan_join_btn = _menu_button(canvas,"LanJoinButton",Rect2(378,580,112,37),-1,13)
	_menu_lan_join_btn.pressed.connect(_on_menu_lan_join_pressed)
	_menu_lan_status_label = _menu_label(canvas,Rect2(117,620,385,26),12,Color("#554437"),HORIZONTAL_ALIGNMENT_LEFT)
	_menu_lan_status_label.clip_text = true


func _build_campaign_prompt(root: Control) -> void:
	_new_prompt = ColorRect.new()
	_new_prompt.name = "ConfirmNewCampaign"
	_new_prompt.color = Color(0.08,0.045,0.02,.66)
	_new_prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_new_prompt.hide()
	root.add_child(_new_prompt)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",NotebookTheme.make_paper_box(Color("#aa3829")))
	card.size = Vector2(520,210)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_new_prompt.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",20)
	card.add_child(box)
	_reset_warning = _menu_label(box,Rect2(),19,NotebookTheme.COLOR_INK,HORIZONTAL_ALIGNMENT_CENTER)
	_reset_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	_keep_save = _menu_button(row,"KeepCampaign",Rect2(),0.,17)
	_replace_save = _menu_button(row,"ReplaceCampaign",Rect2(),0.,17)
	for btn in [_keep_save,_replace_save]:
		btn.custom_minimum_size = Vector2(210,44)
		var color := Color("#f8c18c") if btn==_replace_save else Color("#cce3b7")
		NotebookTheme.style_button(btn,color,NotebookTheme.COLOR_INK)
	_keep_save.pressed.connect(_cancel_new_campaign)
	_replace_save.pressed.connect(_begin_new_campaign)


func _open_slots() -> void:
	_hide_exit_confirm()
	_menu_play_btn.get_parent().focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_slots.open(_menu_pad)


func _close_slots() -> void:
	_slots.hide()
	_menu_play_btn.get_parent().focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_menu_new_btn.grab_focus()


func _pick_campaign(slot: int) -> void:
	var fresh := not bool(GameState.slot_summary(slot).occupied)
	if not GameState.select_slot(slot):
		_show_save_error()
		return
	_close_slots()
	_select_act(GameState.unlocked_act)
	_refresh_hud()
	if fresh:
		_on_menu_play_pressed(true)


func _ask_new_campaign(slot: int) -> void:
	_slot_pending = slot
	_slots.hide()
	_reset_warning.text = tr("SLOT_RESET")%slot+"\n"+tr("MENU_NEW_CONFIRM")
	_keep_save.text = tr("MENU_KEEP_SAVE")
	_replace_save.text = tr("MENU_NEW_GAME")
	_new_prompt.show()
	_menu_play_btn.get_parent().focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_keep_save.grab_focus()


func _cancel_new_campaign() -> void:
	_new_prompt.hide()
	_open_slots()
	_slots.focus_slot(_slot_pending-1)


func _begin_new_campaign() -> void:
	if not GameState.select_slot(_slot_pending,true):
		_cancel_new_campaign()
		_show_save_error()
		return
	_new_prompt.hide()
	_close_slots()
	_select_act(1)
	_on_menu_play_pressed(true)


func _show_save_error() -> void:
	_showing_save_error = true
	_exit_confirm_deadline_msec = Time.get_ticks_msec()+5000
	_exit_confirm_label.text = tr("MENU_SAVE_ERROR")
	_exit_confirm_panel.show()


func _make_menu_font() -> Font:
	var sf: SystemFont = SystemFont.new()
	sf.font_names = PackedStringArray(["Comic Sans MS", "Segoe Print", "Comic Neue", "Bahnschrift"])
	sf.font_italic = true
	sf.font_weight = 700
	return sf


func _menu_label(parent: Control, rect: Rect2, font_size: int, color: Color, align: HorizontalAlignment) -> Label:
	var l: Label = Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", _menu_font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if rect.size != Vector2.ZERO:
		l.position = rect.position
		l.size = rect.size
	parent.add_child(l)
	return l


func _menu_button(parent: Control, node_name: String, rect: Rect2, deg: float, font_size: int) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.pressed.connect(Sfx.ui.bind("ui_tap"))
	btn.position = rect.position
	btn.size = rect.size
	btn.pivot_offset = rect.size*.5
	btn.rotation_degrees = deg
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_override("font",_menu_font)
	btn.add_theme_font_size_override("font_size",font_size)
	btn.clip_text = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		btn.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for col in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		btn.add_theme_color_override(col,Color("#211b1b"))
	btn.add_theme_color_override("font_disabled_color",Color("#706654"))
	btn.draw.connect(MenuNotebookArt.mark.bind(btn))
	parent.add_child(btn)
	return btn


func _add_shortcut(btn: Button, pixels: int) -> void:
	var legend := Label.new()
	legend.name = "Shortcut"
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	legend.add_theme_font_override("font",btn.get_theme_font("font"))
	legend.add_theme_font_size_override("font_size",btn.get_theme_font_size("font_size"))
	legend.add_theme_color_override("font_color",NotebookTheme.COLOR_INK)
	btn.add_child(legend)
	legend.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Glyph.attach(legend,pixels)


func _shortcut(btn: Button, caption: String) -> void:
	btn.accessibility_name = caption
	var legend: Label = btn.get_node("Shortcut")
	legend.text = caption
	var w := legend.get_theme_font("font").get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,legend.get_theme_font_size("font_size")).x
	if btn != _menu_notebook_btn and btn != _menu_new_btn:
		btn.custom_minimum_size = Vector2(ceilf(w)+26,40)


func _build_notebook_overlay() -> void:
	_notebook_overlay = PanelContainer.new()
	_notebook_overlay.name = "NotebookOverlay"
	_notebook_overlay.visible = false
	_notebook_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_notebook_overlay.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	add_child(_notebook_overlay)
	var paper := MenuNotebookArt.new()
	paper.skills = true
	_notebook_overlay.add_child(paper)
	_book = preload("res://scripts/ui/skill_notebook.gd").new()
	paper.add_child(_book)
	_book.build(self)
	_book.character_selected.connect(_on_notebook_select_char)
	_nb_char_buttons = _book.tabs
	paper.add_child(_album)
	_album.build(self)
	_album.back.connect(_close_album)
	_album.zoom_changed.connect(_update_menu_controls)

	var footer := PanelContainer.new()
	footer.name = "MenuControls"
	footer.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	footer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	footer.offset_left = -334
	footer.offset_top = -57
	footer.offset_right = -31
	footer.offset_bottom = -7
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_theme_stylebox_override("panel",_design_box(Color("#f9cb68")))
	add_child(footer)
	_menu_controls = _menu_label(footer,Rect2(),18,Color.WHITE,HORIZONTAL_ALIGNMENT_CENTER)
	_menu_controls.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Glyph.attach(_menu_controls,32)
	_display.volume.focus_entered.connect(_update_menu_controls)
	_display.volume.focus_exited.connect(_update_menu_controls)
	_display.volume.value_changed.connect(_update_menu_controls.unbind(1))
	_menu_pad = InputRouter.pad_for("constantino") >= 0
	Input.joy_connection_changed.connect(_menu_device_changed)
	_update_menu_controls()


func _menu_device_changed(_device: int, connected: bool) -> void:
	_menu_sticks.clear()
	_menu_pad = connected or InputRouter.pad_for("constantino") >= 0
	if GameState.is_notebook_open and not InputRouter.notebook_owner.is_empty():
		_menu_pad = InputRouter.notebook_device >= 0
		_refresh_notebook_overlay()
	_update_menu_controls()


func _update_menu_controls() -> void:
	_menu_controls.get_parent().visible = _notebook_overlay.visible or _main_menu_overlay.visible or (_results_overlay != null and _results_overlay.visible)
	if not _menu_controls.get_parent().visible:
		_menu_sticks.clear()
		return
	if _main_menu_overlay.visible:
		_shortcut(_menu_new_btn,("[%s]  %s   ·   %d/%d"%["Y" if _menu_pad else "F2",tr("SLOTS_TITLE"),GameState.active_slot,GameState.SLOT_COUNT]))
		_shortcut(_menu_notebook_btn,tr("MENU_NOTEBOOK").replace("[N]","[View]") if _menu_pad else tr("MENU_NOTEBOOK"))
	if _results_overlay != null and _results_overlay.visible:
		_shortcut(_res_notebook_btn,tr("MENU_NOTEBOOK").replace("[N]","[View]") if _menu_pad else tr("MENU_NOTEBOOK"))
		var label_key := "HOUSE_NEXT" if GameState.can_advance() else ("HOUSE_REPLAY" if GameState.phase == GameState.PHASE_VICTORY else "HOUSE_RETRY")
		_shortcut(_res_retry_btn,tr(label_key) + (" [Y]" if _menu_pad else " [F4]"))
		_shortcut(_res_menu_btn,tr("MENU_BACK").replace("[Esc]", "[B]") if _menu_pad else tr("MENU_BACK"))
	var accept := "CTRL_ACCEPT"
	if _display.visible and _display.volume.has_focus():
		accept = _display._speaker.tooltip_text
	if _notebook_overlay.visible:
		_book.album_caption(_menu_pad)
		if _album.visible:
			accept = _album.accept_caption()
	_menu_controls.text = "   [%s] %s     [%s] %s   " % ["A" if _menu_pad else "Enter",tr(accept),"B" if _menu_pad else "Esc",tr("CTRL_BACK")]


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F11 and not GameState.in_prologue:
		_display.toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if GameState.in_prologue or _menu_controls == null or not _menu_controls.is_visible_in_tree():
		return
	# Filtrar antes de la navegación por stick, de B y del foco nativo de Godot.
	if InputRouter.blocks_notebook_input(event):
		get_viewport().set_input_as_handled()
		return
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
			return
		# Una opción por inclinación, incluso si el mando envía varios eventos por cuadro.
		get_viewport().set_input_as_handled()
		if absf(event.axis_value) < .32 and _menu_sticks.get(event.device) == event.axis:
			_menu_sticks.erase(event.device)
		if absf(event.axis_value) < .63 or _menu_sticks.has(event.device):
			return
		_menu_sticks[event.device] = event.axis
	elif not event.is_pressed() or event.is_echo():
		return
	elif not pad and not (event is InputEventKey or event is InputEventMouseButton):
		return
	if _menu_pad != pad:
		_menu_pad = pad
		_update_menu_controls()
	if GameState.is_notebook_open and ((event is InputEventKey and event.keycode==KEY_F3) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y)):
		if _album.visible:
			_close_album()
		else:
			_open_album()
		get_viewport().set_input_as_handled()
		return
	if _main_menu_overlay.visible and not _new_prompt.visible and not _display.visible and not GameState.is_notebook_open:
		if _slots.visible:
			if _slots.shortcut(event,pad):
				get_viewport().set_input_as_handled()
				return
		elif (event is InputEventKey and event.keycode==KEY_F2) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y):
			_open_slots()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		_on_menu_toggle_requested()
		return
	if (pad or event is InputEventKey) and get_viewport().gui_get_focus_owner() == null:
		if _new_prompt.visible:
			_keep_save.grab_focus()
		elif _display.visible:
			_display.focus_selected()
		elif _slots.visible:
			_slots.focus_slot(_slots.cursor)
		elif GameState.is_notebook_open:
			_focus_notebook()
		elif _main_menu_overlay.visible:
			_menu_play_btn.grab_focus()
		elif _results_overlay.visible:
			_res_retry_btn.grab_focus()
	if event is InputEventJoypadMotion:
		var focus := get_viewport().gui_get_focus_owner()
		if focus == null:
			return
		var side := SIDE_LEFT if event.axis_value < 0 else SIDE_RIGHT
		if event.axis == JOY_AXIS_LEFT_Y:
			side = SIDE_TOP if event.axis_value < 0 else SIDE_BOTTOM
		var neighbor := focus.find_valid_focus_neighbor(side)
		if neighbor != null:
			neighbor.grab_focus()


func _build_results_overlay() -> void:
	var center := CenterContainer.new()
	center.name = "ResultsCenter"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results_overlay = PanelContainer.new()
	_results_overlay.name = "ResultsOverlay"
	_results_overlay.visible = false
	_results_overlay.custom_minimum_size = Vector2(640,0)
	_results_overlay.add_theme_stylebox_override("panel", NotebookTheme.make_paper_box())
	center.add_child(_results_overlay)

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
	add_child(_awards)
	_awards.build(self,vbox)

	_res_thefts = PanelContainer.new()
	_res_thefts.name = "TheftReport"
	_res_thefts.add_theme_stylebox_override("panel",NotebookTheme.make_card_box(Color("#fff7e1"),Color("#d6b273")))
	_res_thefts.hide()
	vbox.add_child(_res_thefts)
	_res_theft_grid = GridContainer.new()
	_res_theft_grid.columns = 3
	_res_theft_grid.add_theme_constant_override("h_separation",12)
	_res_theft_grid.add_theme_constant_override("v_separation",4)
	_res_thefts.add_child(_res_theft_grid)
	for i in 6:
		var column := Label.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_stretch_ratio = 1.25 if i%3==2 else 1.
		column.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_theme_color_override("font_color",Color("#97441f") if i<3 else NotebookTheme.COLOR_INK)
		column.add_theme_font_size_override("font_size",14 if i<3 else 15)
		column.add_theme_constant_override("line_spacing",4)
		_res_theft_grid.add_child(column)

	vbox.add_child(_interlude)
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
	for btn: Button in [_res_retry_btn,_res_menu_btn,_res_notebook_btn]:
		_add_shortcut(btn,23)


func _build_escape_qte_panel(cid: String) -> void:
	var panel := PanelContainer.new()
	panel.name = "EscapeQtePanel_" + cid
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -210.0
	panel.offset_right = 210.0
	panel.offset_top = -175.0
	panel.offset_bottom = -68.0
	panel.add_theme_stylebox_override("panel", NotebookTheme.make_paper_box(Color("#dc2626")))
	add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", NotebookTheme.COLOR_INK)
	label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(label)
	Glyph.attach(label,23)

	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(360.0, 26.0)
	track.color = Color("#1e293b")
	vbox.add_child(track)

	var sweet := ColorRect.new()
	sweet.color = Color("#22c55e")
	sweet.position = Vector2(130.0, 2.0)
	sweet.size = Vector2(100.0, 22.0)
	track.add_child(sweet)

	var cursor := ColorRect.new()
	cursor.color = Color("#facc15")
	cursor.position = Vector2(0.0, 0.0)
	cursor.size = Vector2(10.0, 26.0)
	track.add_child(cursor)

	var timer := ProgressBar.new()
	timer.custom_minimum_size = Vector2(360.0, 10.0)
	timer.max_value = 100.0
	timer.value = 100.0
	timer.show_percentage = false
	NotebookTheme.style_progress_bar(timer, Color("#ef4444"))
	vbox.add_child(timer)
	_escape_panels[cid] = {"panel":panel, "label":label, "track":track, "sweet":sweet, "cursor":cursor, "timer":timer}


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


var _street_caption: Label


func _on_phase_changed(new_phase: String) -> void:
	if new_phase==GameState.PHASE_VICTORY and GameState.act==GameState.plan.acts.size():
		if not is_instance_valid(_reunion):
			GameState.in_prologue = true
			get_viewport().gui_release_focus()
			var comic := preload("res://scripts/ui/comic_prologue.gd").new()
			_reunion = comic
			comic.ending = true
			comic.finished.connect(_end_reunion,CONNECT_ONE_SHOT)
			add_child(comic)
	elif is_instance_valid(_reunion):
		_end_reunion()
	if is_instance_valid(_street_caption):
		_street_caption.queue_free()
	if not _showing_save_error:
		_hide_exit_confirm()
	if new_phase != GameState.PHASE_SIEGE:
		for qte in _escape_panels.values():
			qte.panel.hide()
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
	if character_id not in _escape_panels:
		return
	var qte: Dictionary = _escape_panels[character_id]
	var panel: PanelContainer = qte.panel
	panel.visible = active and GameState.phase == GameState.PHASE_SIEGE and not GameState.is_notebook_open
	if not panel.visible:
		return
	var coop := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	var first := character_id == InputRouter.CHAR_MAXIMO
	var key := InputRouter.key_hint(character_id, "E", "L", "A")
	var side := .25 if first else .75
	var center := get_viewport().get_visible_rect().size.x * (side if coop else .5)
	panel.position.x = center - panel.size.x*.5
	panel.position.y = get_viewport().get_visible_rect().size.y - (208 if coop else 175)
	qte.label.text = (("P1 · " if first else "P2 · ") if coop else "") + tr("HUD_QTE_ESCAPE") % key
	var width := maxf(qte.track.size.x, qte.track.custom_minimum_size.x)
	qte.sweet.position.x = clampf(sweet_min, 0., 1.) * width
	qte.sweet.size.x = maxf(8., clampf(sweet_max - sweet_min, 0., 1.) * width)
	qte.cursor.position.x = clampf(cursor_pos, 0., 1.) * (width - qte.cursor.size.x)
	qte.timer.value = clampf(time_ratio, 0., 1.) * 100.


func _on_rescue_timer_updated(character_id: String, remaining_seconds: float) -> void:
	_rescue_timers[character_id] = remaining_seconds
	_refresh_character_lines()


func _on_act_finished(_victory: bool, _reason_key: String) -> void:
	_selected_act = GameState.act + 1 if GameState.can_advance() else GameState.act
	_refresh_hud()


func _on_interact_prompt_changed(prompt_text: String, world_pos: Vector3, prompt_visible: bool) -> void:
	var hide_in_ui: bool = GameState != null and (GameState.phase in [GameState.PHASE_MENU,GameState.PHASE_VICTORY,GameState.PHASE_DEFEAT] or GameState.is_notebook_open)
	_prompt_visible = GameState.tutorial_action != "call" and prompt_visible and not prompt_text.is_empty() and not hide_in_ui and InputRouter.coop_mode == InputRouter.MODE_1P
	_prompt_world_pos = world_pos
	if interact_prompt_panel != null:
		interact_prompt_panel.visible = _prompt_visible
	if interact_prompt_label != null and _prompt_visible:
		var player := InputRouter.hint_player()
		var prefix := ""
		if InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL:
			prefix = "P1 · " if player == InputRouter.CHAR_MAXIMO else "P2 · "
		interact_prompt_label.text = prefix + _control_text(prompt_text)


func _control_text(value: String) -> String:
	var player := InputRouter.hint_player()
	return value.replace("[E]", "[" + InputRouter.key_hint(player, "E", "L", "A") + "]") \
		.replace("[Z]", "[" + InputRouter.key_hint(player, "Z", "K", "X") + "]") \
		.replace("[N]", "[" + InputRouter.key_hint(player, "N", "P", "View") + "]")


# Las dos fichas permanecen en orden P1/P2 aunque cambie el último mando usado.
const GUIDE_KEYS := {
	"move": ["WASD","↑↓←→","LS"],
	"sneak": ["Shift","M","B"],
	"light": ["F","Enter","RT"],
	"peek": ["H","J","LT"],
	"cycle": ["Z","K","X"],
	"plan": ["Q","I","Y"],
	"lure": ["Q","I","Y"],
	"comic": ["R","O","RB"],
	"book": ["N","P","View"],
	"call": ["V","V","DPAD_UP"],
	"start_wave": ["G","G","DPAD_RIGHT"],
}
var _guide_chips: Array[Label] = []


func _build_guide_chips() -> void:
	var box := tutorial_step_label.get_parent()
	var row := HBoxContainer.new()
	row.name = "StepControls"
	box.add_child(row)
	box.move_child(row,0)
	tutorial_step_label.reparent(row,false)
	tutorial_step_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutorial_step_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i in 2:
		var chip := Label.new()
		chip.name = "ControlP%d" % (i+1)
		var color: Color = HudDesignLayer.PLAYER_COLORS[i]
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(5)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		chip.add_theme_stylebox_override("normal",style)
		chip.add_theme_font_size_override("font_size",13)
		chip.add_theme_color_override("font_color",Color("#102039"))
		chip.add_theme_constant_override("outline_size",0)
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(chip)
		Glyph.attach(chip,25,"chip")
		_guide_chips.append(chip)


func _refresh_guide_chips() -> void:
	var action := GameState.tutorial_action
	var binding: Array = GUIDE_KEYS.get(action,["E","L","A"])
	var pad: String = tr(binding[2]) if action in ["call","start_wave"] else binding[2]
	for i in _guide_chips.size():
		var chip := _guide_chips[i]
		var cid := InputRouter.PLAYABLE_IDS[i]
		var allowed := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
		if action == "plan" or action == "lure":
			allowed = allowed and i == (0 if action == "plan" else 1)
		elif action == "door_barricade":
			var twin := _find_twin_node(cid)
			allowed = allowed and twin != null and twin.is_carrying_chair
		chip.visible = allowed
		if allowed:
			var key := InputRouter.key_hint(cid,binding[0],binding[1],pad)
			chip.text = "P%d   %s" % [i+1,key]


func _tutorial_description(key: String) -> String:
	var coop := InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL
	if key == "TUT_1_DESC":
		if coop:
			if InputRouter.uses_pad("maximo") and InputRouter.uses_pad("constantino"):
				return tr("TUT_WALK_TWO")
			return "P1  [%s]     P2  [%s]" % [InputRouter.key_hint("maximo","WASD","↑↓←→","LS"), InputRouter.key_hint("constantino","WASD","↑↓←→","LS")]
		return "[LS] "+tr("PAD_WALK") if InputRouter.uses_pad("maximo") else tr(key)
	if key == "TUT_8_DESC":
		return tr("TUT_8_DESC") % InputRouter.shared_hint("G", "G", tr("DPAD_RIGHT"))
	if key == "TIP_CALL":
		var control := InputRouter.shared_hint("V", "V", tr("DPAD_UP"))
		return tr("TIP_CALL_PAD" if control == tr("DPAD_UP") else key) % control
	if key == "TIP_BOND":
		return tr(key) % [InputRouter.shared_hint("E","L","A"), GameState.tiimo_bond_points, GameState.tiimo_bond_threshold]
	var actor := InputRouter.CHAR_CONSTANTINO if key == "TIP_LURE" else InputRouter.CHAR_MAXIMO
	var prefix := ""
	if coop:
		prefix = "P2  " if actor == InputRouter.CHAR_CONSTANTINO else "P1  "
	elif InputRouter.active_character_id != actor:
		prefix = "[" + InputRouter.key_hint(actor, "Tab", "Tab", "LB") + "] → "
	var result := tr(key).replace("[SW]", prefix).replace("[Y]", "[" + InputRouter.key_hint(actor, "Q", "I", "Y") + "]")
	result = result.replace("[X]", "[Z]")
	for binding in [["E","L","A"], ["Z","K","X"], ["Shift","M","B"], ["H","J","LT"], ["F","Enter","RT"], ["R","O","RB"], ["N","P","View"]]:
		var token: String = binding[0] if binding[0] in ["E","N","Z"] else binding[2]
		result = result.replace("[" + token + "]", "[" + InputRouter.shared_hint(binding[0],binding[1],binding[2]) + "]")
	return result


func _on_tutorial_step_changed(step_index: int, total_steps: int, title_key: String, desc_key: String, active: bool) -> void:
	_last_tut_step = step_index
	_last_tut_total = total_steps
	_last_tut_title_key = title_key
	_last_tut_desc_key = desc_key
	if desc_key == "TIP_CALL":
		_prompt_visible = false
		interact_prompt_panel.hide()
	var in_menu_or_nb: bool = GameState != null and (GameState.phase == GameState.PHASE_MENU or GameState.is_notebook_open)
	if tutorial_panel != null:
		tutorial_panel.visible = active and not in_menu_or_nb
	if active:
		_refresh_guide_chips()
		if tutorial_step_label != null:
			tutorial_step_label.text = tr("TUT_STEP_HEADER") % [step_index, total_steps]
		if tutorial_title_label != null:
			tutorial_title_label.text = tr(title_key)
		if tutorial_desc_label != null:
			tutorial_desc_label.text = _tutorial_description(desc_key)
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
	if GameState.tutorial_action == "bond":
		tutorial_desc_label.text = _tutorial_description("TIP_BOND")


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


func _open_album() -> void:
	if not GameState.is_notebook_open:
		return
	_book.hide()
	_album.open()
	_update_menu_controls()


func _close_album() -> void:
	_album.hide()
	_book.show()
	_book.album_button.grab_focus()
	_update_menu_controls()


func _focus_notebook() -> void:
	if _album.visible:
		_album.focus_selected()
	else:
		_nb_char_buttons[_nb_selected_char].grab_focus()


func _on_notebook_toggle_requested() -> void:
	if GameState == null or not GameState.is_ready or _new_prompt.visible or _slots.visible or _display.visible:
		return
	if not GameState.is_notebook_open:
		_return_focus = get_viewport().gui_get_focus_owner()
		_nb_selected_char = InputRouter.hint_player()
		if not InputRouter.notebook_owner.is_empty():
			_nb_selected_char = InputRouter.notebook_owner
			_menu_pad = InputRouter.notebook_device >= 0
	GameState.set_notebook_open(not GameState.is_notebook_open)
	Sfx.ui("page" if GameState.is_notebook_open else "book")
	if not GameState.is_notebook_open:
		InputRouter.release_notebook()
		EventBus.practiced.emit("book")
	_refresh_hud()
	if not GameState.is_notebook_open and is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()


func _on_menu_toggle_requested() -> void:
	if GameState == null or not GameState.is_ready:
		return
	if _display.visible:
		_display.close()
		return
	if _slots.visible:
		_close_slots()
		return
	if _new_prompt.visible:
		_cancel_new_campaign()
		return
	if GameState.is_notebook_open:
		if _album.visible:
			if not _album.shrink():
				_close_album()
		else:
			_on_notebook_toggle_requested()
		return
	if GameState.phase == GameState.PHASE_MENU:
		_menu_play_btn.grab_focus()
		return
	# Con el acto terminado no hay nada que perder: volver directo.
	var act_over: bool = GameState.phase == GameState.PHASE_VICTORY or GameState.phase == GameState.PHASE_DEFEAT
	if act_over or (not _showing_save_error and Time.get_ticks_msec() < _exit_confirm_deadline_msec):
		_hide_exit_confirm()
		if EventBus != null:
			EventBus.return_to_menu_requested.emit()
		return
	# Primer Esc en pleno acto: pedir confirmación (tiempo real, ignora la cámara lenta).
	_showing_save_error = false
	_exit_confirm_deadline_msec = Time.get_ticks_msec() + EXIT_CONFIRM_WINDOW_MSEC
	if _exit_confirm_label != null:
		_exit_confirm_label.text = tr("HUD_EXIT_CONFIRM").replace("Esc","[Esc]")
	if _exit_confirm_panel != null:
		_exit_confirm_panel.visible = true


func _hide_exit_confirm() -> void:
	_showing_save_error = false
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
	Glyph.attach(_exit_confirm_label,22)


func _on_onomatopoeia_requested(text_key: String, world_pos: Vector3, accent_color: Color) -> void:
	if onom_container == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return

	var screen_pos: Vector2 = cam.unproject_position(world_pos)
	var announcement := text_key in ["EVENT_CAR", "EVENT_PASS", "EVENT_POWER"]
	var half := get_viewport().get_visible_rect().size.x*.5
	var right := false
	# La proyección principal sólo representa a P1 en su mitad izquierda.
	# Volver a proyectar únicamente si el suceso no aparece en el encuadre de P1.
	if not announcement and is_split_screen() and (screen_pos.x >= half or screen_pos.x < 0 or not cam.is_position_in_frustum(world_pos)):
		var other: Camera3D = _rig._other_camera
		if not other or not other.is_position_in_frustum(world_pos):
			return
		right = true
		screen_pos = other.unproject_position(world_pos) + Vector2.RIGHT * half
	var lbl: Label = Label.new()
	lbl.text = tr(text_key)
	lbl.add_theme_font_size_override("font_size", 18 if is_split_screen() else 24)
	lbl.add_theme_color_override("font_color", accent_color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.position = screen_pos - Vector2(45.0, 20.0)
	onom_container.add_child(lbl)
	if announcement:
		if is_instance_valid(_street_caption):
			_street_caption.queue_free()
		_street_caption = lbl
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(0, 86 if is_split_screen() else (147 if GameState.phase == GameState.PHASE_PREP else (123 if GameState.act > 1 else 96)))
		lbl.size.x = get_viewport().get_visible_rect().size.x
		var fade := lbl.create_tween()
		fade.tween_interval(1.45)
		fade.tween_property(lbl, "modulate:a", 0.0, 0.35)
		fade.tween_callback(lbl.queue_free)
		return
	if is_split_screen():
		var edge := half if right else 0.
		var width := lbl.get_combined_minimum_size().x
		lbl.position.x = clampf(screen_pos.x-width*.5,edge+8.,edge+half-width-8.)

	# Ningún globo en el centro debe tapar el reloj durante la preparación.
	var min_y := 0.
	if GameState.phase == GameState.PHASE_PREP and absf(screen_pos.x - get_viewport().get_visible_rect().size.x*.5)<310.:
		min_y = 145.
		lbl.position.y = maxf(lbl.position.y, min_y)
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", maxf(min_y, lbl.position.y - 48.0), 0.95)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.95)
	tween.chain().tween_callback(lbl.queue_free)


func _refresh_hud() -> void:
	var current_phase: String = GameState.phase if GameState.is_ready else GameState.PHASE_MENU
	var in_menu: bool = current_phase == GameState.PHASE_MENU
	var nb_open: bool = GameState.is_ready and GameState.is_notebook_open
	var show_gameplay_hud: bool = not nb_open and current_phase in [GameState.PHASE_PREP,GameState.PHASE_SIEGE,GameState.PHASE_CLEANUP]

	if not show_gameplay_hud and interact_prompt_panel != null:
		interact_prompt_panel.hide()
		_prompt_visible = false
	if _design_layer != null:
		_design_layer.visible = show_gameplay_hud
		if show_gameplay_hud:
			_design_layer.refresh()
	if tutorial_panel != null:
		var tut_on: bool = GameState.is_ready and GameState.tutorial_active
		tutorial_panel.visible = show_gameplay_hud and tut_on
		if tut_on and not _last_tut_title_key.is_empty():
			_refresh_guide_chips()
			if tutorial_step_label != null:
				tutorial_step_label.text = tr("TUT_STEP_HEADER") % [_last_tut_step, _last_tut_total]
			if tutorial_title_label != null:
				tutorial_title_label.text = tr(_last_tut_title_key)
			if tutorial_desc_label != null:
				tutorial_desc_label.text = _tutorial_description(_last_tut_desc_key)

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
	_update_menu_controls()
	if get_viewport().gui_get_focus_owner() == null:
		if nb_open and _nb_char_buttons.has(_nb_selected_char):
			_focus_notebook()
		elif not _menu_pad:
			return
		elif in_menu and not GameState.in_prologue:
			_menu_play_btn.grab_focus()
		elif _results_overlay.visible:
			_res_retry_btn.grab_focus()


func _refresh_character_lines() -> void:
	if maximo_label != null:
		maximo_label.text = _format_character_line(InputRouter.CHAR_MAXIMO, "CHAR_MAXIMO")
	if constantino_label != null:
		constantino_label.text = _format_character_line(InputRouter.CHAR_CONSTANTINO, "CHAR_CONSTANTINO")
	if tiimo_label != null:
		var lvl: int = GameState.tiimo_bond_level if GameState.is_ready else 0
		if lvl >= 1:
			var key := InputRouter.shared_hint("V", "V", tr("DPAD_UP"))
			tiimo_label.text = tr("HUD_TIIMO_BOND_%d" % lvl).replace("[V]", "[" + key + "]")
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


func is_split_screen() -> bool:
	return _rig != null and bool(_rig._split) and InputRouter.coop_mode == InputRouter.MODE_2P_LOCAL


func _fear_amount(cid: String) -> float:
	if cid == InputRouter.tiimo_owner:
		return 0.
	var twin := _find_twin_node(cid)
	if not twin or GameState.phase not in [GameState.PHASE_PREP, GameState.PHASE_SIEGE]:
		return 0.
	if twin.is_paralyzed:
		return .36
	return clampf((twin.fear_level - 45.) / 55., 0., 1.) * .32


func _refresh_fear_overlay() -> void:
	var split := is_split_screen()
	if _dog_label:
		_dog_label.visible = GameState.tiimo_bond_level < 2 and not split and InputRouter.tiimo_owner.is_empty()
	fear_overlay.anchor_right = .5 if split else 1.
	_fear_p2.visible = split
	if split:
		_fear_p2.color.a = _fear_amount(InputRouter.CHAR_CONSTANTINO)
	fear_overlay.color.a = _fear_amount(InputRouter.CHAR_MAXIMO if split else InputRouter.active_character_id)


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


func _fit_paper_text(btn: Button, wanted: int) -> void:
	var font := btn.get_theme_font("font")
	while wanted > 11 and font.get_string_size(btn.text,HORIZONTAL_ALIGNMENT_LEFT,-1,wanted).x > btn.size.x-7:
		wanted -= 1
	btn.add_theme_font_size_override("font_size",wanted)


func _refresh_main_menu() -> void:
	if _main_menu_overlay == null:
		return
	var is_shown: bool = GameState != null and not GameState.in_prologue and GameState.phase == GameState.PHASE_MENU and not GameState.is_notebook_open
	_main_menu_overlay.visible = is_shown
	if not is_shown:
		return

	_display.refresh()
	if _menu_title_label != null:
		_menu_title_label.text = tr("GAME_TITLE")
	if _menu_subtitle_label != null:
		_menu_subtitle_label.text = tr("MENU_SUBTITLE")
	if _menu_play_btn != null:
		var resume := GameState.has_campaign and _selected_act == GameState.unlocked_act
		var play := tr("MENU_CONTINUE_ACT") % _selected_act if resume else tr("MENU_PLAY_ACT1").replace("1",str(_selected_act))
		_menu_play_btn.text = play.to_upper()+"    "
		_fit_paper_text(_menu_play_btn,24 if resume else 34)
	if _menu_tagline_label != null:
		_menu_tagline_label.text = tr("MENU_TAGLINE")
	if _menu_no_entry_label != null:
		_menu_no_entry_label.text = tr("MENU_NO_ENTRY")
	if _menu_photo_caption_label != null:
		_menu_photo_caption_label.text = tr("MENU_PHOTO_CAPTION")
	if _menu_map_title_label != null:
		_menu_map_title_label.text = tr("MENU_MAP_TITLE")
	for act_i: int in range(_menu_act_labels.size()):
		var selected := act_i+1 == _selected_act
		var row := _menu_act_labels[act_i]
		row.disabled = act_i+1 > GameState.unlocked_act
		row.focus_mode = Control.FOCUS_NONE if row.disabled else Control.FOCUS_ALL
		row.text = tr("MENU_ACT_%d" % (act_i+1)) + ("  ·  "+str(GameState.plan.acts[act_i][0]) if selected else "")
		_fit_paper_text(row,17)
	var paper: MenuNotebookArt = _main_menu_overlay.get_node("MenuRoot/NotebookArt")
	paper.unlocked = GameState.unlocked_act
	paper.selected = _selected_act
	paper.queue_redraw()
	for tab: Button in _menu_tab_buttons:
		tab.text = tr(str(tab.get_meta("label_key", "")))

	if ConfigLoader.is_valid and GameState != null:
		var diff_cfg: Dictionary = ConfigLoader.get_difficulty(GameState.selected_difficulty)
		if _menu_diff_btn != null:
			_menu_diff_btn.text = tr("MENU_DIFFICULTY") % tr(str(diff_cfg.get("label_key", "DIFF_EASY")))
			_fit_paper_text(_menu_diff_btn,18)
		if _menu_diff_info_label != null:
			var th: int = _selected_act + 1
			var prep_s: int = ceili(GameState.preparation_seconds(_selected_act))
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
		_menu_tutorial_btn.text = (tr("MENU_TUTORIAL_ON") if tut_on else tr("MENU_TUTORIAL_OFF")) + "      "
		_menu_tutorial_btn.set_meta("checked",tut_on)
		_menu_tutorial_btn.queue_redraw()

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
	_notebook_overlay.visible = GameState.is_notebook_open
	if not _notebook_overlay.visible:
		_album.hide()
		_book.show()
	elif _album.visible:
		_album.refresh()
	else:
		_book.refresh(_nb_selected_char)


func _refresh_results_overlay() -> void:
	if _results_overlay == null:
		return
	_interlude.show_act(GameState.act if GameState.can_advance() else 0)
	if is_instance_valid(_reunion):
		_results_overlay.hide()
		return
	var current_phase: String = GameState.phase if GameState.is_ready else GameState.PHASE_MENU
	var is_shown: bool = (current_phase == GameState.PHASE_VICTORY or current_phase == GameState.PHASE_DEFEAT) and not GameState.is_notebook_open
	_results_overlay.visible = is_shown
	if not is_shown:
		return

	var is_victory: bool = current_phase == GameState.PHASE_VICTORY
	if _res_title_label != null:
		if is_victory:
			_res_title_label.text = tr("HOUSE_WIN" if GameState.can_advance() else "RESULTS_TITLE_VICTORY")
		else:
			_res_title_label.text = tr("RESULTS_TITLE_THEFT" if GameState.finish_reason_key=="RESULTS_LOOT_LOST" else "RESULTS_TITLE_DEFEAT")
	if _res_rank_label != null:
		_res_rank_label.visible = is_victory
		if is_victory:
			_res_rank_label.text = tr("RESULTS_RANK_LABEL") % GameState.final_rank
	if _res_comment_label != null:
		_res_comment_label.text = tr(GameState.final_rank_comment_key) if is_victory else tr(GameState.finish_reason_key)
	if _res_summary_label != null:
		var cap_text: String = tr("UI_YES") if GameState.had_any_capture else tr("UI_NO")
		var stats := [GameState.act_exp_earned,GameState.session_exp,GameState.max_streak_mult]
		if GameState.cleanup_total_mess>0:
			stats.append_array([GameState.cleanup_cleaned_mess,GameState.cleanup_total_mess])
		stats.append(cap_text)
		_res_summary_label.text = tr("RESULTS_SUMMARY_FMT" if GameState.cleanup_total_mess>0 else "RESULTS_SIEGE_FMT") % stats
		if GameState.act > 1:
			_res_summary_label.text += "   ·   " + tr("HOUSE_LOOT") % [GameState.stolen, GameState.theft_limit()]
	_refresh_theft_report()
	_awards.refresh_results()


func _refresh_theft_report() -> void:
	_res_thefts.visible = not GameState.stolen_entries.is_empty()
	if not _res_thefts.visible:
		return
	var objects := PackedStringArray()
	var rooms := PackedStringArray()
	var entries := PackedStringArray()
	for index in GameState.stolen_entries:
		var access := str(GameState.plan.entries[index].room).to_upper()
		objects.append(tr(GameState.loot_key(index)))
		# La bicicleta está en el patio, pero se la llevan por la galería.
		rooms.append(tr("ROOM_PATIO" if access=="LATERAL" else "ROOM_"+access))
		entries.append(tr("ENTRY_"+access))
	var columns := [tr("THEFT_OBJECT"),tr("THEFT_ROOM"),tr("THEFT_ENTRY"),
		"\n".join(objects),"\n".join(rooms),"\n".join(entries)]
	for i in columns.size():
		_res_theft_grid.get_child(i).text = columns[i]


func _select_act(index: int) -> void:
	if index < 1 or index > GameState.unlocked_act:
		return
	_selected_act = index
	_refresh_main_menu()
	_menu_play_btn.grab_focus()


func _on_menu_play_pressed(fresh := false) -> void:
	if GameState.in_prologue or GameState.phase != GameState.PHASE_MENU or _new_prompt.visible or _slots.visible or _display.visible:
		return
	GameState.act = clampi(_selected_act,1,GameState.unlocked_act)
	GameState.set_notebook_open(false)
	if GameState.act == 1 and (fresh or not GameState.has_campaign or GameState.unlocked_act>1):
		GameState.in_prologue = true
		get_viewport().gui_release_focus()
		_main_menu_overlay.hide()
		_update_menu_controls()
		var comic := preload("res://scripts/ui/comic_prologue.gd").new()
		_comic = comic
		comic.finished.connect(_end_comic,CONNECT_ONE_SHOT)
		add_child(comic)
		return
	EventBus.start_game_requested.emit()


func _end_reunion() -> void:
	if not is_instance_valid(_reunion):
		return
	_reunion.queue_free()
	_reunion = null
	GameState.in_prologue = false
	_refresh_hud()


func _end_comic() -> void:
	_comic.queue_free()
	_comic = null
	GameState.in_prologue = false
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
	if GameState.has_campaign:
		GameState.save_campaign()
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
	if not InputRouter.can_edit_notebook(cid):
		return
	_nb_selected_char = cid
	_refresh_notebook_overlay()
	_nb_char_buttons[cid].grab_focus()


func _on_results_retry_pressed() -> void:
	if EventBus != null:
		EventBus.restart_act_requested.emit()


func _on_results_menu_pressed() -> void:
	if EventBus != null:
		EventBus.return_to_menu_requested.emit()
