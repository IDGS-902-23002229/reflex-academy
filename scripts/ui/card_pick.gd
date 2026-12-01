extends CanvasLayer
## Pantalla de cartas de la Simulación Omega: muestra 1 a 3 cartas y el jugador elige una
## (clic en ELEGIR o teclas 1, 2, 3). Se arma por código, como la armería (shop.gd).

signal picked(card: Dictionary)
signal reroll_requested

const THEME := preload("res://ui/theme.tres")
const CARDS := preload("res://scripts/omega/cards.gd")
const RARITY_COLORS := {
	"comun": Color(0.75, 0.8, 0.85),
	"rara": Color(0.25, 0.6, 1.0),
	"epica": Color(0.75, 0.3, 1.0),
	"maldita": Color(0.75, 0.1, 0.15),
	"calor": Color(1.0, 0.55, 0.15),
}
const FUSION_COLOR := Color(1.0, 0.75, 0.2)
const SYNERGY_COLOR := Color(0.2, 0.9, 0.8)
const TYPE_NAMES := {"weapon_new": "ARMA NUEVA", "weapon_level": "MEJORA DE ARMA", "module": "MÓDULO",
	"perk": "AGENTE", "ability": "HABILIDAD", "fusion": "FUSIÓN", "start": "ARMA INICIAL",
	"replace": "REEMPLAZAR", "element": "ELEMENTO", "cursed": "PACTO", "synergy": "SINERGIA", "suit": "TRAJE", "heat": "NIVEL"}

var current: Array = []          ## cartas que se están mostrando
var _title: Label
var _row: GridContainer
var _reroll: Button


func _ready() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func show_cards(title: String, cards: Array, rerolls_left := 0) -> void:
	current = cards.duplicate()
	_title.text = title
	for child in _row.get_children():
		child.queue_free()
		_row.remove_child(child)
	# Con muchas cartas (arma inicial con 7 armas) se hacen más angostas para caber en 1280 px
	# Hasta 4 cartas en una fila; más (7 armas, 8 trajes en el modo feria) en dos filas más bajas
	var count := maxi(current.size(), 1)
	var cols := count if count <= 4 else ceili(count / 2.0)
	_row.columns = cols
	var width := minf(300.0, (1180.0 - 22.0 * (cols - 1)) / cols)
	var height := 340.0 if count <= 4 else 220.0
	for i in current.size():
		_row.add_child(_make_card(current[i], i, width, height))
	_reroll.visible = rerolls_left > 0
	_reroll.text = "CAMBIAR CARTAS (%d)" % rerolls_left
	visible = true
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("ui_select")


func hide_cards() -> void:
	visible = false
	current = []
	Game.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Elige la carta número "index" (también la usan las pruebas).
func choose(index: int) -> void:
	if not visible or index < 0 or index >= current.size():
		return
	var card: Dictionary = current[index]
	Sfx.play("buy")
	hide_cards()
	picked.emit(card)


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = (event as InputEventKey).physical_keycode
		if key >= KEY_1 and key <= KEY_9:
			get_viewport().set_input_as_handled()
			choose(key - KEY_1)


func _process(_delta: float) -> void:
	# Si se abrió y cerró la pausa, el mouse vuelve a quedar libre para elegir
	if visible and not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ------------------------------------------------------------------ CONSTRUCCIÓN
func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = THEME
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.0, 0.05, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	center.add_child(v)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_color", Color(1.0, 0.55, 0.9))
	v.add_child(_title)
	_row = GridContainer.new()
	_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_row.add_theme_constant_override("h_separation", 22)
	_row.add_theme_constant_override("v_separation", 16)
	v.add_child(_row)
	_reroll = Button.new()
	_reroll.custom_minimum_size = Vector2(280, 42)
	_reroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reroll.pressed.connect(func(): reroll_requested.emit())
	v.add_child(_reroll)
	var hint := Label.new()
	hint.text = "Clic en ELEGIR o teclas 1, 2, 3…"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95, 0.8))
	v.add_child(hint)


func _make_card(card: Dictionary, index: int, width: float, height := 340.0) -> Control:
	var color: Color = RARITY_COLORS.get(card.get("rarity"), Color.WHITE)
	if card.get("type") == "fusion":
		color = FUSION_COLOR
	elif card.get("type") == "synergy":
		color = SYNERGY_COLOR
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, height)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.1, 0.95)
	style.border_color = color
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var kind := Label.new()
	kind.text = card["kind"] if card.has("kind") else "%s  ·  %s" % [TYPE_NAMES.get(card.get("type"), ""),
			CARDS.RARITY_NAMES.get(card.get("rarity"), "")]
	kind.add_theme_font_size_override("font_size", 13)
	kind.add_theme_color_override("font_color", color)
	v.add_child(kind)
	var name_label := Label.new()
	name_label.text = card.get("name", "")
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_font_size_override("font_size", 22)
	v.add_child(name_label)
	var desc := Label.new()
	desc.text = card.get("desc", "")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("font_size", 15)
	desc.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95))
	v.add_child(desc)
	var button := Button.new()
	button.name = "Pick%d" % index
	button.text = "ELEGIR  [%d]" % (index + 1)
	button.custom_minimum_size = Vector2(0, 44)
	button.pressed.connect(choose.bind(index))
	button.mouse_entered.connect(Sfx.play.bind("ui_hover", -10.0, 0.0))
	v.add_child(button)
	return panel
