extends PanelContainer
## v1.5: tarjeta "Pantalla para tablet" (menú de pausa). Muestra el QR y la dirección para abrir la
## partida en vivo en una tablet, celular o la Alexa con pantalla, y si ya hay una conectada.

const UI := preload("res://scripts/ui/ui_style.gd")
const QR := preload("res://scripts/ui/qr.gd")

var _qr: TextureRect
var _url: Label
var _status: Label
var _help: Label
var _shown_url := "-"
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UI.panel(10, 0.95))
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var title := Label.new()
	title.text = "PANTALLA PARA TABLET"
	title.label_settings = UI.label(UI.S, UI.INFO, true)
	v.add_child(title)
	var sub := Label.new()
	sub.text = "Escanea con la cámara o escribe la dirección"
	sub.label_settings = UI.label(UI.XS, UI.DIM)
	v.add_child(sub)
	_qr = TextureRect.new()
	_qr.custom_minimum_size = Vector2(176, 176)
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	v.add_child(_qr)
	_url = Label.new()
	_url.label_settings = UI.label(UI.M, UI.TEXT)
	_url.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_url)
	_status = Label.new()
	_status.label_settings = UI.label(UI.XS, UI.DIM)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status)
	_help = Label.new()
	_help.text = "La tablet y la compu en la misma red\n(Wi-Fi o hotspot del celular)."
	_help.label_settings = UI.label(UI.XS, UI.DIM)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_help)
	refresh()


func refresh() -> void:
	var c = get_node_or_null("/root/Companion")
	var u: String = c.url() if c != null else ""
	if u != _shown_url:
		_shown_url = u
		if u == "":
			_qr.texture = null
			_qr.visible = false
			_url.text = "Sin red"
		else:
			var img := QR.image(u, 6)
			_qr.texture = ImageTexture.create_from_image(img) if img != null else null
			_qr.visible = _qr.texture != null
			_url.text = u.replace("http://", "")
	if c == null or c.port == 0:
		_status.text = "No se pudo abrir el servidor"
		_status.label_settings = UI.label(UI.XS, UI.DANGER)
	elif u == "":
		_status.text = "Conecta la compu a un Wi-Fi o al hotspot"
		_status.label_settings = UI.label(UI.XS, UI.REWARD)
	elif c.has_viewer():
		_status.text = "● Tablet conectada"
		_status.label_settings = UI.label(UI.XS, UI.SUCCESS)
	else:
		_status.text = "Esperando una tablet…"
		_status.label_settings = UI.label(UI.XS, UI.DIM)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _t >= 0.5:
		_t = 0.0
		refresh()
