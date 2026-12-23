extends CanvasLayer
## v1.5: "¡ENTRA AL RANKING!" al terminar una partida de Omega en Modo Feria.
## Se escribe con el teclado o con el teclado en pantalla (cruceta + A/Cruz con el control).
## Con control: B/Círculo borra una letra y Menú/Options guarda. ESC = sin nombre.

signal finished(entry: Dictionary)

const UI := preload("res://scripts/ui/ui_style.gd")
const THEME := preload("res://ui/theme.tres")
const ROWS := ["1234567890", "QWERTYUIOP", "ASDFGHJKLÑ", "ZXCVBNM"]

var _data := {}
var _root: Control
var _edit: LineEdit
var _summary: Label
var _msg: Label
var _keys: GridContainer
var _save_btn: Button
var _skip_btn: Button
var _first_key: Button
var _done := false


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = THEME
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.05, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	var sb := UI.panel(12, 1.0)
	sb.bg_color = Color(sb.bg_color, 1.0)   # opaco: que no se vea la ventana de resultados detrás
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 24
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 26 if side in ["left", "right"] else 20)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	var title := Label.new()
	title.text = "¡ENTRA AL RANKING!"
	title.label_settings = UI.label(UI.L, UI.REWARD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	_summary = Label.new()
	_summary.label_settings = UI.label(UI.S, UI.INFO)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_summary)
	_edit = LineEdit.new()
	_edit.max_length = Ranking.NAME_MAX
	_edit.placeholder_text = "ESCRIBE TU NOMBRE"
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.custom_minimum_size = Vector2(460, 58)
	_edit.add_theme_font_size_override("font_size", UI.L)
	_edit.add_theme_font_override("font", UI.TITLE_FONT)
	_edit.context_menu_enabled = false
	_edit.virtual_keyboard_enabled = false
	_edit.text_submitted.connect(func(_t): _submit())
	_edit.text_changed.connect(func(t: String):
		var up := t.to_upper()
		if up != t:
			var col := _edit.caret_column
			_edit.text = up
			_edit.caret_column = col)
	v.add_child(_edit)
	_keys = GridContainer.new()
	_keys.columns = 10
	_keys.add_theme_constant_override("h_separation", 5)
	_keys.add_theme_constant_override("v_separation", 5)
	v.add_child(_keys)
	for row in ROWS:
		var letters: String = row
		for i in 10:
			if i < letters.length():
				var k := _key(letters[i])
				if _first_key == null and letters[i] == "Q":
					_first_key = k
			else:
				var spacer := Control.new()
				spacer.custom_minimum_size = Vector2(44, 44)
				_keys.add_child(spacer)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row2)
	var space := _wide("ESPACIO", func(): _type(" "))
	var back := _wide("BORRAR", _backspace)
	row2.add_child(space)
	row2.add_child(back)
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 12)
	row3.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row3)
	_save_btn = _wide("GUARDAR", _submit, 210)
	_skip_btn = _wide("SIN NOMBRE", _skip, 210)
	row3.add_child(_save_btn)
	row3.add_child(_skip_btn)
	_msg = Label.new()
	_msg.label_settings = UI.label(UI.XS, UI.DIM)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size = Vector2(460, 0)
	v.add_child(_msg)
	UI.apply_font(panel)
	_edit.add_theme_font_override("font", UI.TITLE_FONT)
	visible = false


func _key(ch: String) -> Button:
	var b := Button.new()
	b.text = ch
	b.custom_minimum_size = Vector2(44, 44)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func(): _type(ch))
	_keys.add_child(b)
	return b


func _wide(text: String, cb: Callable, w := 150) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 46)
	b.pressed.connect(cb)
	b.pressed.connect(Sfx.play.bind("ui_select", -4.0, 0.0))
	return b


func open(data: Dictionary) -> void:
	_data = data
	_done = false
	_edit.text = ""
	_edit.editable = true
	_save_btn.disabled = false
	_skip_btn.disabled = false
	_summary.text = "%s PUNTOS   ·   SECTOR %d   ·   %d ENEMIGOS%s" % [
		_fmt(int(data.get("score", 0))), int(data.get("sector", 1)), int(data.get("kills", 0)),
		"   ·   ¡GANASTE!" if data.get("won", false) else ""]
	var pos := Ranking.place_for(int(data.get("score", 0)))
	_msg.text = "Quedarías en el lugar #%d. Tu nombre sale en la presentación y en la tablet." % pos
	_msg.label_settings = UI.label(UI.XS, UI.DIM)
	visible = true
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("rank_up", -6.0)
	if Pad.using_pad:
		_first_key.grab_focus()
	else:
		_edit.grab_focus()


func is_open() -> bool:
	return visible and not _done


func _would_place(score: int) -> int:
	var n := 1
	for e in Ranking.entries:
		if int(e["score"]) >= score:
			n += 1
	return n


func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func _type(ch: String) -> void:
	if _done or _edit.text.length() >= Ranking.NAME_MAX:
		return
	_edit.text += ch
	_edit.caret_column = _edit.text.length()
	Sfx.play("ui_hover", -10.0, 0.0)


func _backspace() -> void:
	if _done or _edit.text.is_empty():
		return
	_edit.text = _edit.text.substr(0, _edit.text.length() - 1)
	_edit.caret_column = _edit.text.length()


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_B:
				_backspace()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_START:
				_submit()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_Y:
				_type(" ")
				get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		_skip()
		get_viewport().set_input_as_handled()


func _submit() -> void:
	if _done:
		return
	_finish(_edit.text)


func _skip() -> void:
	if _done:
		return
	_finish("")


func _finish(typed: String) -> void:
	var nm := Ranking.clean_name(typed)
	if nm == "":
		nm = "ANONIMO"
	elif not Ranking.name_allowed(nm):
		_msg.text = "Ese nombre no se puede usar. Escribe otro, por favor."
		_msg.label_settings = UI.label(UI.S, UI.DANGER)
		Sfx.play("deny", -4.0)
		_edit.text = ""
		return
	_done = true
	_edit.editable = false
	_save_btn.disabled = true
	_skip_btn.disabled = true
	var e := Ranking.add(nm, int(_data.get("score", 0)), int(_data.get("wave", 0)), int(_data.get("kills", 0)),
			bool(_data.get("won", false)), int(_data.get("heat", 0)))
	if e.is_empty():
		_done = false
		_edit.editable = true
		_save_btn.disabled = false
		_skip_btn.disabled = false
		return
	var place := int(e["place"])
	var where := "  Ya sale en la presentación."
	_msg.text = "¡Listo, %s! Quedaste en el lugar #%d de %d.%s" % [e["name"], place, Ranking.entries.size(), where]
	_msg.label_settings = UI.label(UI.M, UI.SUCCESS)
	Sfx.play("success", -4.0)
	if place <= 3:
		Sfx.play("rank_up", -3.0)
	await get_tree().create_timer(2.6, true, false, true).timeout
	close()
	finished.emit(e)


func _exit_tree() -> void:
	if visible:
		Game.ui_open = false   # si se sale de la escena con la ventana abierta


func close() -> void:
	visible = false
	Game.ui_open = false
	if get_tree().current_scene != null and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
