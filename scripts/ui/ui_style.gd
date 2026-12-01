extends RefCounted
## v1.4: estilo único de los textos del HUD y de las ventanas.
## Una sola familia (Rajdhani; Orbitron para títulos y números grandes), 6 tamaños fijos y una paleta
## con significado: blanco = información normal, cian = sistema/arma, dorado = recompensas y
## acciones (E), rojo = peligro, verde = logro, gris azulado = texto secundario.
## Todos los textos llevan contorno oscuro y una sombra suave para leerse sobre cualquier fondo.

const FONT := preload("res://ui/fonts/hud_font.tres")
const TITLE_FONT := preload("res://ui/fonts/title_font.tres")

# Tamaños (px a 1280×720)
const XS := 15
const S := 18
const M := 22
const L := 30
const XL := 48
const XXL := 84

# Paleta
const TEXT := Color(0.93, 0.97, 1.0)
const DIM := Color(0.66, 0.77, 0.85)
const INFO := Color(0.38, 0.9, 1.0)
const REWARD := Color(1.0, 0.8, 0.32)
const DANGER := Color(1.0, 0.34, 0.3)
const SUCCESS := Color(0.46, 1.0, 0.64)
const OUTLINE := Color(0.0, 0.03, 0.06, 0.88)
const PANEL_BG := Color(0.02, 0.06, 0.1, 0.62)
const PANEL_LINE := Color(0.38, 0.9, 1.0, 0.35)


static func label(size: int, color := TEXT, title := false) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font = TITLE_FONT if title else FONT
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = clampi(int(size / 5.0), 3, 10)
	ls.outline_color = OUTLINE
	ls.shadow_size = clampi(int(size / 6.0), 2, 10)
	ls.shadow_color = Color(0, 0, 0, 0.45)
	ls.shadow_offset = Vector2(0, 2)
	return ls


## Panel translúcido con línea fina (para objetivo, aviso de interacción y ventanas).
static func panel(radius := 6, alpha := 1.0, line := true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(PANEL_BG, PANEL_BG.a * alpha)
	if line:
		sb.border_color = Color(PANEL_LINE, PANEL_LINE.a * alpha)
		sb.border_width_bottom = 2
		sb.border_width_left = 1
		sb.border_width_right = 1
		sb.border_width_top = 1
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


## Aplica la fuente del HUD a un Control y todo lo que tenga dentro (ventanas hechas por código).
static func apply_font(control: Control) -> void:
	control.add_theme_font_override("font", FONT)
	for c in control.find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl is Label and (ctl as Label).label_settings != null:
			(ctl as Label).label_settings.font = FONT
		ctl.add_theme_font_override("font", FONT)


## Marca un nodo como punto importante del minimapa (icono + color).
static func poi(node: Node, icon: String, color: Color) -> void:
	if node == null:
		return
	node.add_to_group("map_poi")
	node.set_meta("poi", {"icon": icon, "color": color})
