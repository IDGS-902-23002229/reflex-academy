extends CanvasLayer
## HUD: nivel, rango, experiencia y créditos; objetivo con marcador en pantalla; arma y energía;
## vidas y daño; mira telescópica; panel de la prueba (tiempo, puntos, combo), cuenta regresiva,
## resultados y certificado.

signal certificate_closed

const UI := preload("res://scripts/ui/ui_style.gd")
const THREAT_RING := preload("res://scripts/ui/threat_ring.gd")
const VITALS := preload("res://scripts/ui/vitals.gd")
const WEAPON_CARD := preload("res://scripts/ui/weapon_card.gd")
const MINIMAP := preload("res://scripts/omega/radar.gd")
const VISOR_SHADER := preload("res://shaders/helmet_visor.gdshader")

@onready var rank_label: Label = $TopLeft/Rank
@onready var objective_label: Label = $Objective
@onready var stats: Label = $Stats
@onready var prompt: Label = $Prompt
@onready var ammo_label: Label = $Ammo
@onready var ammo_fill: ColorRect = $AmmoBarBg/AmmoBarFill
@onready var ammo_bg: ColorRect = $AmmoBarBg
@onready var ammo_hint: Label = $AmmoHint
@onready var room_panel: Control = $RoomPanel
@onready var room_time: Label = $RoomPanel/Time
@onready var room_score: Label = $RoomPanel/Score
@onready var room_goal: Label = $RoomPanel/Goal
@onready var combo_label: Label = $Combo
@onready var big_label: Label = $Big
@onready var toast_label: Label = $Toast
@onready var results: Control = $Results
@onready var results_title: Label = $Results/Panel/Margin/VBox/Title
@onready var results_stars: Label = $Results/Panel/Margin/VBox/Stars
@onready var results_body: Label = $Results/Panel/Margin/VBox/Body
@onready var results_footer: Label = $Results/Panel/Margin/VBox/Footer
@onready var certificate: Control = $Certificate
@onready var certificate_body: Label = $Certificate/Panel/Margin/VBox/Body
@onready var marker: Control = $Marker
@onready var marker_label: Label = $Marker/Text
@onready var click_to_play: Label = $ClickToPlay
@onready var xp_fill: ColorRect = $TopLeft/XpBar/Fill
@onready var xp_bg: ColorRect = $TopLeft/XpBar/Bg
@onready var credits_label: Label = $TopLeft/Credits
@onready var gain_label: Label = $Gain
@onready var lives_label: Label = $Lives
@onready var weapon_label: Label = $WeaponName
@onready var slots_label: Label = $Slots
@onready var damage_flash: ColorRect = $DamageFlash
@onready var scope: ColorRect = $Scope

## Nodo 3D al que apunta el marcador de objetivo (null = sin marcador).
var marker_target: Node3D = null
var marker_text := ""
var marker_height := 2.6

var player = null
var _big_tween: Tween
var _toast_tween: Tween
var _combo_shown := 1
var _gain_tween: Tween
var _gain_credits := 0
var _gain_xp := 0
var _flash_tween: Tween
var _shown_credits := 0.0
# v1.4: visor del casco, indicadores de daño/amenazas, barra de vidas y minimapa
var visor: ColorRect
var _visor_mat: ShaderMaterial
var threat: Control
var vitals: Control
var weapon_card: Control   ## selector de armas con imagen y flechas (abajo a la izquierda)
const WEAPON_CARD_SCALE := 0.78   ## tamaño del selector de armas (1.0 = el de la v1.4)
var _hurt := 0.0
var _shield := 0.0
var _lives := Vector2i.ZERO
var _connected_player = null
var _prompt_raw := ""        ## v1.5: texto original del aviso (para cambiar teclas por botones)
var _hint_raw := ""
var _pad_shown := false


func _ready() -> void:
	add_to_group("hud")
	Game.prompt_changed.connect(_on_prompt_changed)
	Game.progress_changed.connect(refresh_story)
	Game.economy_changed.connect(refresh_economy)
	Game.rewarded.connect(_on_rewarded)
	Game.leveled_up.connect(_on_leveled_up)
	Pad.pad_connected.connect(_on_pad_connected)
	prompt.visible = false
	room_panel.visible = false
	results.visible = false
	certificate.visible = false
	big_label.visible = false
	combo_label.visible = false
	marker.visible = false
	toast_label.modulate.a = 0.0
	gain_label.modulate.a = 0.0
	lives_label.visible = false
	scope.visible = false
	_shown_credits = Game.credits
	_build_v14()
	refresh_story()


## v1.4: piezas nuevas del HUD (se crean por código para no tocar la escena).
func _build_v14() -> void:
	visor = ColorRect.new()
	visor.name = "HelmetVisor"
	visor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visor_mat = ShaderMaterial.new()
	_visor_mat.shader = VISOR_SHADER
	visor.material = _visor_mat
	add_child(visor)
	move_child(visor, 0)
	threat = THREAT_RING.new()
	threat.name = "ThreatRing"
	add_child(threat)
	move_child(threat, crosshair_node().get_index() + 1)
	vitals = VITALS.new()
	vitals.name = "Vitals"
	add_child(vitals)
	# Selector de armas: imagen del arma actual con flechas; reemplaza los números 1-7
	weapon_card = WEAPON_CARD.new()
	weapon_card.name = "WeaponCard"
	# v1.5: a la izquierda (encima de la barra de vidas) y un poco más pequeño
	weapon_card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	weapon_card.offset_left = 18
	weapon_card.offset_right = 318
	weapon_card.offset_top = -218
	weapon_card.offset_bottom = -104
	weapon_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	weapon_card.pivot_offset = Vector2(0, 114)
	weapon_card.scale = Vector2.ONE * WEAPON_CARD_SCALE
	add_child(weapon_card)
	slots_label.visible = false
	# Paneles de fondo para que el objetivo y los avisos se lean sobre cualquier fondo
	objective_label.add_theme_stylebox_override("normal", UI.panel(6, 0.9))
	objective_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	objective_label.offset_left = -330
	objective_label.offset_right = 330
	objective_label.offset_top = 16
	objective_label.offset_bottom = 46
	objective_label.clip_text = true
	objective_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	prompt.add_theme_stylebox_override("normal", UI.panel(6, 1.0))
	toast_label.add_theme_stylebox_override("normal", UI.panel(6, 0.0, false))
	marker_label.label_settings = UI.label(UI.XS, UI.TEXT)
	_ensure_minimap.call_deferred()


func _on_pad_connected(pad: String) -> void:
	toast("Control de %s conectado  ·  listo para jugar" % pad, Color(0.5, 0.9, 1.0))
	_pad_shown = not Pad.using_pad   # fuerza a redibujar los textos con los botones nuevos
	_refresh_pad_texts()


## v1.5: cuando cambias entre teclado y control, los textos de ayuda cambian de teclas a botones.
func _refresh_pad_texts() -> void:
	if _pad_shown == Pad.using_pad:
		return
	_pad_shown = Pad.using_pad
	var hint_node: Label = get_node_or_null("Hint")
	if hint_node:
		if _hint_raw == "":
			_hint_raw = hint_node.text
		hint_node.text = Pad.controls_hint() if Pad.using_pad else _hint_raw
	weapon_card.hint = Pad.glyph("weapons") if Pad.using_pad else weapon_card.HINT
	weapon_card.queue_redraw()
	if prompt.visible:
		prompt.text = Pad.fix_text(_prompt_raw)


## Minimapa arriba a la derecha (en Omega ya lo crea la escena: se usa ese).
func _ensure_minimap() -> void:
	await get_tree().process_frame
	if not is_inside_tree() or not get_tree().get_nodes_in_group("minimap").is_empty():
		return
	var mm = MINIMAP.new()
	mm.name = "Minimap"
	mm.range_m = 38.0
	mm.show_sweep = false
	add_child(mm)


func _connect_player() -> void:
	if _connected_player == player:
		return
	_connected_player = player
	threat.player = player
	if player.has_signal("damaged_from"):
		player.damaged_from.connect(func(from: Vector3, power: int):
			threat.add_hit(from, power >= 99)
			_hurt = 1.0)
		player.hit_blocked.connect(func(): _shield = 1.0)
	for mm in get_tree().get_nodes_in_group("minimap"):
		if mm.player == null:
			mm.player = player
			mm.yaw_node = player.cam_yaw


func refresh_story() -> void:
	refresh_economy()
	set_objective(Game.objective_text())


func refresh_economy() -> void:
	var rank := Game.rank()
	var lvl := Game.level()
	rank_label.text = "NV %d · %s%s" % [lvl, rank, "   ·   MODO DESARROLLADOR" if Game.dev_mode else ""]
	rank_label.modulate = Game.RANK_COLORS.get(rank, Color.WHITE).lightened(0.25)
	var prog := Game.level_progress()
	xp_fill.size.x = xp_bg.size.x * clampf(float(prog.x) / float(maxi(prog.y, 1)), 0.0, 1.0)


func _on_rewarded(credit_amount: int, xp_amount: int) -> void:
	# Las recompensas seguidas (galería de tiro) se suman en el mismo texto
	if gain_label.modulate.a < 0.05:
		_gain_credits = 0
		_gain_xp = 0
	_gain_credits += credit_amount
	_gain_xp += xp_amount
	var parts := PackedStringArray()
	if _gain_credits != 0:
		parts.append("+%s ◈" % _fmt(_gain_credits))
	if _gain_xp != 0:
		parts.append("+%s XP" % _fmt(_gain_xp))
	gain_label.text = "   ".join(parts)
	gain_label.modulate.a = 1.0
	if _gain_tween:
		_gain_tween.kill()
	_gain_tween = create_tween()
	_gain_tween.tween_interval(1.4)
	_gain_tween.tween_property(gain_label, "modulate:a", 0.0, 0.6)


func _on_leveled_up(level: int, rank_name: String, rank_changed: bool) -> void:
	Sfx.play("levelup")
	if rank_changed:
		big("NIVEL %d  ·  %s" % [level, rank_name], Game.RANK_COLORS.get(rank_name, Color(1.0, 0.85, 0.3)), 1.8)
		toast("¡NUEVO RANGO: %s!" % rank_name, Game.RANK_COLORS.get(rank_name, Color(1.0, 0.85, 0.3)))
	else:
		big("NIVEL %d" % level, Color(0.5, 1.0, 0.65), 1.0)
	refresh_economy()


static func _fmt(value: int) -> String:
	var txt := str(absi(value))
	var out := ""
	while txt.length() > 3:
		out = "," + txt.right(3) + out
		txt = txt.left(txt.length() - 3)
	return ("-" if value < 0 else "") + txt + out


# ------------------------------------------------------------------ VIDAS Y DAÑO
func set_lives(value: int, max_value: int) -> void:
	_lives = Vector2i(value, max_value)
	if vitals:
		vitals.set_lives(value, max_value)
	lives_label.visible = false   # v1.4: la barra de vidas (abajo a la izquierda) reemplaza los corazones
	if max_value <= 0:
		return
	lives_label.text = "♥ ".repeat(value).strip_edges() + ("  " if value > 0 and value < max_value else "") \
			+ "♡ ".repeat(max_value - value).strip_edges()
	lives_label.pivot_offset = lives_label.size * 0.5
	lives_label.scale = Vector2.ONE * 1.3
	create_tween().tween_property(lives_label, "scale", Vector2.ONE, 0.2)


func flash_damage(lethal: bool) -> void:
	damage_flash.color = Color(1.0, 0.75, 0.1, 0.0) if lethal else Color(1.0, 0.05, 0.05, 0.0)
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(damage_flash, "color:a", 0.42 if lethal else 0.3, 0.05)
	_flash_tween.tween_property(damage_flash, "color:a", 0.0, 0.45)


func set_objective(text: String) -> void:
	objective_label.text = "◆  " + text if text != "" else ""


func _on_prompt_changed(text: String) -> void:
	_prompt_raw = text
	prompt.text = Pad.fix_text(text)
	prompt.visible = text != ""


# ------------------------------------------------------------------ PRUEBAS
func show_room_panel(value: bool) -> void:
	room_panel.visible = value
	objective_label.visible = not value


func update_room(time_left: float, score: int, accuracy: float, goal: String, warn := false) -> void:
	room_time.text = "%02d:%02d" % [int(time_left) / 60, int(time_left) % 60]
	room_time.modulate = Color(1.0, 0.35, 0.3) if warn else Color.WHITE
	room_score.text = "PUNTOS %d   ·   PRECISIÓN %d%%" % [score, roundi(accuracy * 100.0)]
	room_goal.text = goal


func update_combo(streak: int, multiplier: int) -> void:
	combo_label.visible = streak >= 2
	combo_label.text = "x%d   COMBO %d" % [multiplier, streak]
	if multiplier != _combo_shown:
		_combo_shown = multiplier
		combo_label.pivot_offset = combo_label.size * 0.5
		combo_label.scale = Vector2.ONE * 1.4
		create_tween().tween_property(combo_label, "scale", Vector2.ONE, 0.2)
	var colors := [Color.WHITE, Color(0.6, 1.0, 1.0), Color(1.0, 0.85, 0.35), Color(1.0, 0.45, 0.3)]
	combo_label.modulate = colors[clampi(multiplier - 1, 0, 3)]


func big(text: String, color := Color(0.6, 1.0, 1.0), duration := 0.8) -> void:
	big_label.text = text
	big_label.modulate = color
	big_label.visible = true
	big_label.pivot_offset = big_label.size * 0.5
	big_label.scale = Vector2.ONE * 1.6
	if _big_tween:
		_big_tween.kill()
	_big_tween = create_tween()
	_big_tween.tween_property(big_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	_big_tween.tween_interval(duration)
	_big_tween.tween_property(big_label, "modulate:a", 0.0, 0.25)
	_big_tween.tween_callback(func(): big_label.visible = false)


func toast(text: String, color := Color(1.0, 0.8, 0.35)) -> void:
	toast_label.text = text
	toast_label.modulate = color
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)


func show_results(passed: bool, body: String, footer: String, star_count := 0) -> void:
	results.visible = true
	results_title.text = "PRUEBA APROBADA" if passed else "PRUEBA NO APROBADA"
	results_title.modulate = Color(0.45, 1.0, 0.6) if passed else Color(1.0, 0.45, 0.4)
	results_stars.text = Game.stars_text(star_count)
	results_stars.visible = passed
	results_body.text = body
	results_footer.text = Pad.fix_text(footer)
	var panel: Control = $Results/Panel
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * 0.85
	panel.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	tween.tween_property(panel, "modulate:a", 1.0, 0.2)


func hide_results() -> void:
	results.visible = false


# ------------------------------------------------------------------ CERTIFICADO
func show_certificate() -> void:
	var lines := PackedStringArray()
	for id in Game.ROOM_ORDER:
		var rec: Dictionary = Game.best.get(id, {})
		lines.append("%s     %s     %d pts" % [Game.ROOMS[id]["short"], Game.stars_text(Game.stars(id)),
				int(rec.get("score", 0))])
	certificate_body.text = "Agente de la División Vanguardia\nNivel %d  ·  Rango: %s\n\n%s\n\nPuntuación total: %d" % [
		Game.level(), Game.rank(), "\n".join(lines), Game.total_score()]
	certificate.visible = true
	big_label.visible = false
	Game.input_locked = true
	var panel: Control = $Certificate/Panel
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * 0.8
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)


func _unhandled_input(event: InputEvent) -> void:
	if certificate.visible and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		certificate.visible = false
		Game.input_locked = false
		Sfx.play("ui_select")
		certificate_closed.emit()


# ------------------------------------------------------------------ CADA FRAME
func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	_connect_player()
	_update_visor(delta)
	# Créditos: el número sube o baja poco a poco
	_shown_credits = lerpf(_shown_credits, float(Game.credits), 1.0 - exp(-10.0 * delta))
	if absf(_shown_credits - Game.credits) < 1.0:
		_shown_credits = Game.credits
	credits_label.text = "◈ ∞" if Game.dev_mode else "◈ " + _fmt(int(round(_shown_credits)))

	var cam := "1ª PERSONA" if player.first_person else "3ª PERSONA"
	var jet := "%d / %d" % [player.air_jumps_left, player.max_air_jumps]
	var text := "CÁMARA %s  [V]   ·   JETPACK %s" % [cam, jet]
	if Game.god_mode:
		text += "\nMODO INMORTAL"
	stats.text = text

	var info: Dictionary = player.weapon_info()
	weapon_label.text = "%s  ·  NV %d" % [String(info["name"]).to_upper(), Game.weapon_level(player.weapon)]
	var owned: Array = []
	for id in Game.WEAPON_ORDER:
		if Game.owns_weapon(id):
			owned.append(id)
	weapon_card.set_weapon(player.weapon, owned, Game.energy_color())

	var melee: bool = info.get("melee", false)
	var ammo: int = player.ammo
	var max_ammo: int = player.magazine_size
	var infinite := Game.infinite_ammo()
	ammo_label.text = "∞" if (melee or infinite) else "%d / %d" % [ammo, max_ammo]
	var ratio := 1.0 if melee else float(ammo) / float(maxi(max_ammo, 1))
	ammo_fill.size.x = ammo_bg.size.x * ratio
	var low := ratio <= 0.25
	ammo_fill.color = Color(1.0, 0.35, 0.25, 0.95) if low else Game.energy_color().lightened(0.15)
	if melee:
		ammo_hint.text = "CLIC DER  BLOQUEAR DISPAROS" if not player.blocking else "BLOQUEANDO"
	elif infinite:
		ammo_hint.text = "MUNICIÓN INFINITA  ·  F INSPECCIONAR"
	elif player.reloading:
		ammo_hint.text = "RECARGANDO…"
	elif ammo == 0:
		ammo_hint.text = "SIN ENERGÍA  ·  R PARA RECARGAR"
	elif low:
		ammo_hint.text = "R  RECARGAR"
	elif info.has("spinup") and player.spin < 1.0 and player.spin > 0.0:
		ammo_hint.text = "GIRANDO CAÑÓN…"
	else:
		ammo_hint.text = ""
	ammo_hint.text = Pad.fix_text(ammo_hint.text)
	_refresh_pad_texts()
	scope.visible = player.scoped
	crosshair_node().visible = not player.scoped
	click_to_play.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused \
			and not Game.ui_open
	_update_marker()


## Visor del casco: solo en 1ª persona y sin la mira telescópica.
func _update_visor(delta: float) -> void:
	_hurt = move_toward(_hurt, 0.0, delta * 1.6)
	_shield = move_toward(_shield, 0.0, delta * 3.0)
	var fp: bool = player.first_person and player._hidden_mode == 1 and not player.scoped
	visor.visible = fp
	if fp:
		var vs := get_viewport().get_visible_rect().size
		_visor_mat.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))
		_visor_mat.set_shader_parameter("hurt", _hurt)
		_visor_mat.set_shader_parameter("shield", _shield)
		_visor_mat.set_shader_parameter("low_life", 1.0 if (_lives.y > 1 and _lives.x == 1) else 0.0)
		_visor_mat.set_shader_parameter("tint", Vector3(Game.energy_color().r, Game.energy_color().g,
				Game.energy_color().b))


func crosshair_node() -> Control:
	return $Crosshair


## Marcador del objetivo: un rombo sobre la puerta/consola, con la distancia.
func _update_marker() -> void:
	if marker_target == null or not is_instance_valid(marker_target) or results.visible:
		marker.visible = false
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		marker.visible = false
		return
	var world: Vector3 = marker_target.global_position + Vector3(0, marker_height, 0)
	var dist: float = player.global_position.distance_to(marker_target.global_position)
	if dist < 4.0:
		marker.visible = false
		return
	marker.visible = true
	marker_label.text = "%s  ·  %d m" % [marker_text, roundi(dist)]
	var view := get_viewport().get_visible_rect().size
	var pos: Vector2
	if cam.is_position_behind(world):
		pos = cam.unproject_position(world)
		pos = Vector2(view.x - pos.x, view.y - 40.0)
	else:
		pos = cam.unproject_position(world)
	var margin := Vector2(120, 70)
	pos.x = clampf(pos.x, margin.x, view.x - margin.x)
	pos.y = clampf(pos.y, margin.y + 40.0, view.y - 210.0)  # no se encima con el arma y la energía
	marker.position = pos - marker.size * 0.5
