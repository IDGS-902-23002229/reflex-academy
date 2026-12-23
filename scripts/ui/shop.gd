extends CanvasLayer
## Armería de la academia (se abre con la consola del patio).
## Pestañas: ARMAS (comprar, equipar y subir de nivel), MEJORAS (cargador, cadencia, recarga,
## jetpack y escudo), TRAJES (colores y mejoras de movimiento) y COLORES (energía de las armas).
## Toda la interfaz se arma por código a partir de los datos de Game.

signal closed

const THEME := preload("res://ui/theme.tres")

var _panel: PanelContainer
var _tabs: TabContainer
var _credits: Label
var _level: Label
var _note: Label
var _lists := {}


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false
	Game.inventory_changed.connect(_refresh)
	Game.economy_changed.connect(_refresh_header)


func open() -> void:
	visible = true
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	_note.text = Pad.fix_text("Clic en un botón para comprar o equipar   ·   ESC para salir")
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2.ONE * 0.92
	create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	Sfx.play("ui_select")


func close() -> void:
	if not visible:
		return
	visible = false
	Game.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play("ui_select", -4.0)
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		close()


# ------------------------------------------------------------------ CONSTRUCCIÓN
func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = THEME
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.03, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(1120, 620)
	_panel.offset_left = -560
	_panel.offset_right = 560
	_panel.offset_top = -310
	_panel.offset_bottom = 310
	root.add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	_panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)

	var header := HBoxContainer.new()
	v.add_child(header)
	var title := Label.new()
	title.text = "ARMERÍA DE LA ACADEMIA"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.65, 1.0, 1.0))
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_level = Label.new()
	_level.add_theme_font_size_override("font_size", 17)
	_level.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	header.add_child(_level)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(24, 0)
	header.add_child(gap)
	_credits = Label.new()
	_credits.add_theme_font_size_override("font_size", 26)
	_credits.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	header.add_child(_credits)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_tabs)
	for tab in ["ARMAS", "MEJORAS", "TRAJES", "COLORES"]:
		var scroll := ScrollContainer.new()
		scroll.name = tab
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_tabs.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 8)
		scroll.add_child(list)
		_lists[tab] = list
	_tabs.tab_changed.connect(func(_i): Sfx.play("ui_hover", -6.0, 0.0))

	var footer := HBoxContainer.new()
	v.add_child(footer)
	_note = Label.new()
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.add_theme_font_size_override("font_size", 14)
	_note.add_theme_color_override("font_color", Color(0.8, 0.88, 0.95, 0.85))
	footer.add_child(_note)
	var close_btn := Button.new()
	close_btn.text = "CERRAR  [ESC]"
	close_btn.custom_minimum_size = Vector2(200, 42)
	close_btn.pressed.connect(close)
	footer.add_child(close_btn)


func _refresh_header() -> void:
	_credits.text = "◈ ∞" if Game.dev_mode else "◈ %s" % _fmt(Game.credits)
	var prog := Game.level_progress()
	_level.text = "NIVEL %d · %s   (%d / %d XP)" % [Game.level(), Game.rank(), prog.x, prog.y] \
			if Game.level() < Game.MAX_LEVEL else "NIVEL %d · %s   (MÁXIMO)" % [Game.level(), Game.rank()]


func _refresh() -> void:
	if not is_inside_tree():
		return
	_refresh_header()
	for tab in _lists:
		for child in _lists[tab].get_children():
			child.queue_free()
	_fill_weapons(_lists["ARMAS"])
	_fill_upgrades(_lists["MEJORAS"])
	_fill_skins(_lists["TRAJES"])
	_fill_colors(_lists["COLORES"])


# ------------------------------------------------------------------ FILAS
func _row(list: VBoxContainer, title: String, desc: String, stats: String, swatch = null) -> HBoxContainer:
	var card := PanelContainer.new()
	list.add_child(card)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 8)
	card.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	m.add_child(h)
	if swatch is Color:
		var sw := ColorRect.new()
		sw.color = swatch
		sw.custom_minimum_size = Vector2(44, 44)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(sw)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	h.add_child(info)
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 19)
	info.add_child(name_label)
	var d := Label.new()
	d.text = desc
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_font_size_override("font_size", 14)
	d.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95, 0.9))
	info.add_child(d)
	if stats != "":
		var st := Label.new()
		st.text = stats
		st.add_theme_font_size_override("font_size", 13)
		st.add_theme_color_override("font_color", Color(0.5, 0.95, 1.0))
		info.add_child(st)
	return h


func _button(row: HBoxContainer, text: String, enabled: bool, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(210, 44)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not enabled
	b.pressed.connect(func():
		action.call()
	)
	b.mouse_entered.connect(Sfx.play.bind("ui_hover", -10.0, 0.0))
	row.add_child(b)
	return b


func _price_text(prefix: String, price: int) -> String:
	return "%s  ·  %s ◈" % [prefix, _fmt(price)] if price > 0 else prefix


func _buy_result(ok: bool, what: String) -> void:
	if ok:
		_note.text = "Listo: %s" % what
	else:
		Sfx.play("deny")
		_note.text = "No te alcanzan los créditos. Gana más en las salas, la galería y los drones del patio."


func _fill_weapons(list: VBoxContainer) -> void:
	var specials_open := Game.specials_unlocked()
	for i in Game.WEAPON_ORDER.size():
		var id: String = Game.WEAPON_ORDER[i]
		var w: Dictionary = Game.WEAPONS[id]
		var lvl := Game.weapon_level(id)
		var special: bool = w.get("special", false)
		var stats := _weapon_stats(id)
		var title := "[%d]  %s%s" % [i + 1, w["name"], "   ★ ESPECIAL" if special else ""]
		if lvl > 0:
			title += "   ·   NV %d / %d" % [lvl, Game.MAX_WEAPON_LEVEL]
		var row := _row(list, title, w["desc"], stats)
		if lvl <= 0:
			if special and not specials_open:
				_button(row, "BLOQUEADA", false, func(): pass)
				(row.get_child(row.get_child_count() - 2).get_child(1) as Label).text = \
						"%s\nSe desbloquea con las armas normales al nivel 5 y todas las mejoras al máximo." % w["desc"]
				continue
			var price := int(w["price"])
			_button(row, _price_text("COMPRAR", price), Game.can_afford(price), func():
				_buy_result(Game.buy_weapon(id), "compraste %s" % w["name"])
				_equip_on_player(id)
			)
		else:
			var equipped := _player_weapon() == id
			_button(row, "EQUIPADA" if equipped else "EQUIPAR", not equipped, func():
				_equip_on_player(id)
				_refresh()
			)
			var up := Game.weapon_upgrade_price(id)
			if up > 0:
				_button(row, _price_text("NV %d: +DAÑO +BALAS" % (lvl + 1), up), Game.can_afford(up), func():
					_buy_result(Game.upgrade_weapon(id), "%s ahora es nivel %d" % [w["name"], lvl + 1])
				)
			else:
				_button(row, "NIVEL MÁXIMO", false, func(): pass)


func _weapon_stats(id: String) -> String:
	var w: Dictionary = Game.WEAPONS[id]
	var dmg := Game.weapon_damage(id)
	if w.get("melee", false):
		return "Daño %.1f  ·  Alcance %.1f m  ·  %.1f golpes/s" % [dmg, float(w["range"]), 1.0 / Game.fire_interval(id)]
	var pellets := int(w.get("pellets", 1))
	var dmg_text := "%.1f x%d" % [dmg, pellets] if pellets > 1 else "%.1f" % dmg
	var extra := ""
	if w.get("projectile", false):
		extra = "  ·  Área %.1f m" % float(w["radius"])
	return "Daño %s  ·  Cargador %d  ·  %.1f disparos/s  ·  Recarga %.1f s%s" % [dmg_text, Game.magazine(id),
			1.0 / Game.fire_interval(id), Game.reload_time(id), extra]


func _fill_upgrades(list: VBoxContainer) -> void:
	for id in Game.UPGRADE_ORDER:
		var u: Dictionary = Game.UPGRADES[id]
		var lvl := Game.upgrade_level(id)
		var top := Game.max_upgrade(id)
		var pips := "●".repeat(lvl) + "○".repeat(top - lvl)
		var row := _row(list, "%s   %s" % [u["name"], pips], u["desc"], _upgrade_stats(id))
		var price := Game.upgrade_price(id)
		if price > 0:
			_button(row, _price_text("MEJORAR A NV %d" % (lvl + 1), price), Game.can_afford(price), func():
				_buy_result(Game.buy_upgrade(id), "%s nivel %d" % [u["name"], lvl + 1])
			)
		else:
			_button(row, "NIVEL MÁXIMO", false, func(): pass)
	var c := Game.completion()
	var info := Label.new()
	info.text = "Progreso del equipo: %d / %d niveles.  Las armas especiales que compres también aparecen en la Simulación Omega." % [c.x, c.y]
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35))
	list.add_child(info)


func _upgrade_stats(id: String) -> String:
	match id:
		"cargador":
			return "Blaster: %d disparos por celda" % Game.magazine("blaster")
		"cadencia":
			return "Blaster: %.1f disparos por segundo" % (1.0 / Game.fire_interval("blaster"))
		"recarga":
			return "Blaster: recarga en %.2f s" % Game.reload_time("blaster")
		"jetpack":
			return "Impulsos en el aire: %d  ·  fuerza x%.2f" % [Game.air_jumps(), Game.jet_multiplier()]
		"escudo":
			return "Vidas en las pruebas: %d" % Game.max_lives()
	return ""


func _fill_skins(list: VBoxContainer) -> void:
	for id in Game.SKIN_ORDER:
		var sk: Dictionary = Game.SKINS[id]
		var col: Color = sk.get("color", Game.RANK_COLORS.get(Game.rank(), Color.WHITE))
		var omega_desc: String = preload("res://scripts/omega/suits.gd").passive(id)["desc"]
		var row := _row(list, sk["name"], "%s  En Omega: %s" % [sk["desc"], omega_desc], "", col)
		if Game.owned_skins.has(id):
			var on: bool = Game.equipped_skin == id
			_button(row, "EQUIPADO" if on else "EQUIPAR", not on, func(): Game.equip_skin(id))
		elif Game.skin_locked_by_level(id):
			_button(row, "REQUIERE NIVEL %d" % int(sk["level"]), false, func(): pass)
		else:
			var price := int(sk["price"])
			_button(row, _price_text("COMPRAR", price), Game.can_afford(price), func():
				_buy_result(Game.buy_skin(id), "nuevo traje: %s" % sk["name"])
			)


func _fill_colors(list: VBoxContainer) -> void:
	for id in Game.COLOR_ORDER:
		var c: Dictionary = Game.GUN_COLORS[id]
		var el: Dictionary = preload("res://scripts/omega/elements.gd").element_for(id)
		var row := _row(list, c["name"], "Color de la energía de todas tus armas.  En Omega: %s — %s" % [el["name"], el["desc"]],
				"", c["color"])
		if Game.owned_colors.has(id):
			var on: bool = Game.gun_color == id
			_button(row, "EQUIPADO" if on else "EQUIPAR", not on, func(): Game.equip_color(id))
		else:
			var price := int(c["price"])
			_button(row, _price_text("COMPRAR", price), Game.can_afford(price), func():
				_buy_result(Game.buy_color(id), "color %s" % c["name"])
			)


# ------------------------------------------------------------------ AYUDAS
func _player_weapon() -> String:
	var p = get_tree().get_first_node_in_group("player")
	return p.weapon if p != null else Game.equipped_weapon


func _equip_on_player(id: String) -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p != null:
		p.equip(id)


static func _fmt(value: int) -> String:
	var txt := str(absi(value))
	var out := ""
	while txt.length() > 3:
		out = "," + txt.right(3) + out
		txt = txt.left(txt.length() - 3)
	return ("-" if value < 0 else "") + txt + out
