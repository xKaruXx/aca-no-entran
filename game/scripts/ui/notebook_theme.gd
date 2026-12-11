class_name NotebookTheme
extends RefCounted
## Utilidad de estilos visuales estilo "Cuaderno de Máximo" (papel/crayón y tarjetas oscuras legibles en apagón).

const COLOR_PAPER: Color = Color("#f6eed9")
const COLOR_PAPER_ALT: Color = Color("#ede0be")
const COLOR_INK: Color = Color("#1e293b")
const COLOR_INK_MUTED: Color = Color("#475569")
const COLOR_BLUE_MARGIN: Color = Color("#3b82f6")
const COLOR_HUD_BG: Color = Color(0.06, 0.08, 0.14, 0.86)
const COLOR_HUD_BORDER: Color = Color("#e7d8b1")
const COLOR_CLEANUP_BG: Color = Color("#fef3c7")
const COLOR_CLEANUP_BORDER: Color = Color("#d97706")


static func make_paper_box(border_color: Color = COLOR_BLUE_MARGIN) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_PAPER
	sb.border_color = border_color
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 8
	return sb


static func make_card_box(bg_col: Color = COLOR_PAPER_ALT, border_col: Color = COLOR_INK_MUTED) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


static func make_hud_box(border_col: Color = COLOR_HUD_BORDER) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = COLOR_HUD_BG
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	return sb


static func make_button_box(bg_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	return sb


static func style_button(btn: Button, bg_col: Color = Color("#dbeafe"), border_col: Color = COLOR_BLUE_MARGIN, text_col: Color = COLOR_INK) -> void:
	btn.add_theme_stylebox_override("normal", make_button_box(bg_col, border_col))
	btn.add_theme_stylebox_override("hover", make_button_box(bg_col.lightened(0.08), border_col))
	btn.add_theme_stylebox_override("pressed", make_button_box(bg_col.darkened(0.1), border_col))
	btn.add_theme_stylebox_override("disabled", make_button_box(Color("#cbd5e1"), Color("#94a3b8")))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color("#64748b"))


static func style_progress_bar(bar: ProgressBar, fill_col: Color) -> void:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.1, 0.16, 0.9)
	bg.border_color = Color(0.7, 0.75, 0.85, 0.45)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	var fg: StyleBoxFlat = StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
