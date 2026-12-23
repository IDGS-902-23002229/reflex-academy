extends CanvasLayer
## Laboratorio Omega: compra mejoras permanentes con Núcleos Ω. Se abre con su consola
## en la entrada de la Simulación Omega. Se arma por código, como la armería (shop.gd).

signal closed

const THEME := preload("res://ui/theme.tres")
const LAB_DATA := preload("res://scripts/omega/lab.gd")

var _cores: Label
var _list: VBoxContainer
var _note: Label


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false
	Game.inventory_changed.connect(_refresh)


func open() -> void:
	visible = true
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_note.text = Pad.fix_text("Los Núcleos Ω se ganan al terminar cada partida   ·   ESC para salir")
	_refresh()
	Sfx.play("ui_select")


func close() -> void:
	if not visible:
		return
	visible = false
	Game.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		close()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = THEME
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.0, 0.05, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)
	var header := HBoxContainer.new()
	v.add_child(header)
	var title := Label.new()
	title.text = "LABORATORIO OMEGA"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.55, 0.9))
	header.add_child(title)
	_cores = Label.new()
	_cores.add_theme_font_size_override("font_size", 24)
	_cores.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	header.add_child(_cores)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	v.add_child(_list)
	var footer := HBoxContainer.new()
	v.add_child(footer)
	_note = Label.new()
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.add_theme_font_size_override("font_size", 14)
	footer.add_child(_note)
	var close_btn := Button.new()
	close_btn.text = "CERRAR  [ESC]"
	close_btn.custom_minimum_size = Vector2(200, 42)
	close_btn.pressed.connect(close)
	footer.add_child(close_btn)


func _refresh() -> void:
	if not is_inside_tree():
		return
	_cores.text = "Ω ∞" if Game.dev_mode else "Ω %d" % Game.omega_cores
	for child in _list.get_children():
		child.queue_free()
	for id in LAB_DATA.LAB_ORDER:
		var info: Dictionary = LAB_DATA.LAB[id]
		var lvl := Game.lab_level(id)
		var top: int = (info["prices"] as Array).size()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_list.add_child(row)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var name_label := Label.new()
		name_label.text = "%s   %s" % [info["name"], "●".repeat(lvl) + "○".repeat(top - lvl)]
		name_label.add_theme_font_size_override("font_size", 19)
		text.add_child(name_label)
		var desc := Label.new()
		desc.text = info["desc"]
		desc.add_theme_font_size_override("font_size", 14)
		desc.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95, 0.9))
		text.add_child(desc)
		var price := Game.lab_price(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(220, 44)
		b.text = "MÁXIMO" if price <= 0 else "MEJORAR  ·  %d Ω" % price
		b.disabled = price <= 0 or (not Game.dev_mode and Game.omega_cores < price)
		b.pressed.connect(func():
			if Game.buy_lab(id):
				_note.text = "Listo: %s nivel %d" % [info["name"], Game.lab_level(id)]
			else:
				Sfx.play("deny")
		)
		row.add_child(b)
