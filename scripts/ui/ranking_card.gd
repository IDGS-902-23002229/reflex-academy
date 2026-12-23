extends PanelContainer
## v1.5: tarjeta "RANKING DE OMEGA" del menú de pausa (a la izquierda). Muestra el top 3, la dirección
## de la presentación con ranking, si ya está conectada con la otra compu del equipo y, como puerta
## trasera, un campo para escribir la IP de la otra compu si no se encuentran solas. También borra el
## ranking de prueba antes de la demostración (hay que tocar dos veces).

const UI := preload("res://scripts/ui/ui_style.gd")

var _status: Label
var _top: Label
var _pres: Label
var _ip_edit: LineEdit
var _clear_btn: Button
var _confirm := false
var _t := 0.0


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.panel(10, 0.95))
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	m.add_child(v)
	var title := Label.new()
	title.text = "RANKING DE OMEGA"
	title.label_settings = UI.label(UI.S, UI.REWARD, true)
	v.add_child(title)
	var sub := Label.new()
	sub.text = "Al terminar Omega, cada jugador\nescribe su nombre."
	sub.label_settings = UI.label(UI.XS, UI.DIM)
	v.add_child(sub)
	_top = Label.new()
	_top.label_settings = UI.label(UI.XS, UI.TEXT)
	_top.custom_minimum_size = Vector2(0, 62)
	v.add_child(_top)
	var pl := Label.new()
	pl.text = "PRESENTACIÓN CON RANKING"
	pl.label_settings = UI.label(UI.XS, UI.INFO)
	v.add_child(pl)
	_pres = Label.new()
	_pres.label_settings = UI.label(UI.XS, UI.TEXT)
	_pres.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_pres.custom_minimum_size = Vector2(244, 0)
	v.add_child(_pres)
	var ol := Label.new()
	ol.text = "OTRA COMPU DEL EQUIPO"
	ol.label_settings = UI.label(UI.XS, UI.INFO)
	v.add_child(ol)
	_status = Label.new()
	_status.label_settings = UI.label(UI.XS, UI.DIM)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(244, 0)
	v.add_child(_status)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "IP de la otra compu"
	_ip_edit.custom_minimum_size = Vector2(0, 38)
	_ip_edit.text_submitted.connect(func(t: String):
		Ranking.set_manual_peer(t)
		_ip_edit.release_focus()
		refresh())
	_ip_edit.focus_exited.connect(func():
		if _ip_edit.text.strip_edges() != Ranking.manual_peer:
			Ranking.set_manual_peer(_ip_edit.text))
	v.add_child(_ip_edit)
	_clear_btn = Button.new()
	_clear_btn.custom_minimum_size = Vector2(0, 38)
	_clear_btn.pressed.connect(_on_clear)
	v.add_child(_clear_btn)
	UI.apply_font(self)
	Ranking.changed.connect(refresh)
	Ranking.status_changed.connect(refresh)
	refresh()


func _on_clear() -> void:
	if not _confirm:
		_confirm = true
		refresh()
		return
	_confirm = false
	Ranking.reset()
	Sfx.play("ui_select", -4.0)
	refresh()


func refresh() -> void:
	if _top == null:
		return
	var lines := PackedStringArray()
	var t: Array = Ranking.top(3)
	for i in t.size():
		lines.append("%d.  %s   ·   %s pts" % [i + 1, t[i]["name"], str(t[i]["score"])])
	if lines.is_empty():
		lines.append("Aún no hay partidas.")
	_top.text = "\n".join(lines)
	var c = get_node_or_null("/root/Companion")
	var u: String = c.url() if c != null else ""
	_pres.text = ("En esta compu:  localhost:%d/presentacion\nEn otra:  %s/presentacion" % [c.port, u.replace("http://", "")]) \
			if u != "" else "En esta compu:  localhost:%d/presentacion" % (c.port if c != null else 8765)
	_status.text = Ranking.status_text()
	_status.label_settings = UI.label(UI.XS, UI.SUCCESS if Ranking.is_connected_to_peer() else UI.REWARD)
	if not _ip_edit.has_focus():
		_ip_edit.text = Ranking.manual_peer
	_clear_btn.text = "¿SEGURO? TOCA OTRA VEZ" if _confirm else "BORRAR RANKING (%d)" % Ranking.entries.size()
	_clear_btn.disabled = Ranking.entries.is_empty() and not _confirm


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_confirm = false
		return
	_t += delta
	if _t >= 1.0:
		_t = 0.0
		refresh()
