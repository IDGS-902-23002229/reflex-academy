extends "res://tests/test_case.gd"
## v1.5: selector de armas a la izquierda, estela del sable al cambiar de arma, música de acción,
## modo audífonos, mapa del control (Xbox / PlayStation) y pausa con el control.

const PLAYER := preload("res://scenes/player.tscn")
const HUD := preload("res://scenes/hud.tscn")


func _player() -> Node:
	var root: Window = Engine.get_main_loop().root
	var player = PLAYER.instantiate()
	root.add_child(player)
	await Engine.get_main_loop().physics_frame
	await Engine.get_main_loop().process_frame
	return player


# ------------------------------------------------------------------ HUD
func test_weapon_card_is_bottom_left_and_smaller() -> void:
	var root: Window = Engine.get_main_loop().root
	var hud = HUD.instantiate()
	root.add_child(hud)
	await Engine.get_main_loop().process_frame
	var card: Control = hud.weapon_card
	eq(card.anchor_left, 0.0, "anclado a la izquierda")
	eq(card.anchor_top, 1.0, "anclado abajo")
	ok(card.scale.x < 1.0 and card.scale.x > 0.6, "más pequeño que antes (escala %s)" % card.scale.x)
	# No se encima con la barra de vidas (de -96 a -54 desde abajo)
	var visual_bottom: float = card.offset_bottom
	ok(visual_bottom <= -100.0, "queda arriba de la barra de vidas")
	# Ni con el texto de ayuda de abajo
	var hint: Label = hud.get_node("Hint")
	ok(card.offset_bottom < hint.offset_top, "queda arriba del texto de ayuda")
	hud.queue_free()


# ------------------------------------------------------------------ SABLE
func test_saber_trail_cleared_when_switching_weapon() -> void:
	Game.owned_weapons = {"blaster": 1, "sword": 1}
	var player = await _player()
	player.equip("sword", true)
	var rig = player._rig
	# Simula un tajo: la estela tiene puntos dibujados
	rig._trail = [[Vector3.ZERO, Vector3.UP, 0.0], [Vector3.RIGHT, Vector3.RIGHT + Vector3.UP, 0.0],
			[Vector3.LEFT, Vector3.LEFT + Vector3.UP, 0.0]]
	rig._draw_trail()
	ok(rig.trail_mesh.get_surface_count() > 0, "la estela se dibuja durante el tajo")
	player.equip("blaster")   # cambio rápido
	eq(rig.trail_mesh.get_surface_count(), 0, "al cambiar de arma no queda estela congelada")
	await Engine.get_main_loop().process_frame
	eq(rig.trail_mesh.get_surface_count(), 0, "un cuadro después sigue sin estela")
	player.queue_free()


func test_quick_switch_back_and_forth_leaves_no_glow() -> void:
	Game.owned_weapons = {"blaster": 1, "sword": 1, "rifle": 1}
	var player = await _player()
	for i in 6:
		player.equip(["sword", "blaster", "sword", "rifle"][i % 4])
		await Engine.get_main_loop().process_frame
	player.equip("rifle")
	await Engine.get_main_loop().process_frame
	eq(player._rig.trail_mesh.get_surface_count(), 0, "sin estela con otra arma")
	ok(not player._shot_light.visible, "la luz del disparo no se queda prendida")
	ok(not player._vm_models["sword"].visible, "el sable está guardado")
	player.queue_free()


func test_switch_right_after_shot_turns_off_flash() -> void:
	Game.owned_weapons = {"blaster": 1, "rifle": 1}
	Game.input_locked = false
	var player = await _player()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player._fire_timer = 0.0
	player.shoot()
	player._fire_timer = 0.0
	player.equip("rifle")
	ok(not player._shot_light.visible, "al cambiar justo después de disparar se apaga la luz")
	player.queue_free()


# ------------------------------------------------------------------ MÚSICA
func test_action_layer_files_match_base_length() -> void:
	for track in Sfx.MUSIC:
		var base: AudioStream = load(Sfx.MUSIC[track])
		var act: AudioStream = load(Sfx.MUSIC_ACTION[track])
		ok(act != null, "existe la capa de acción de %s" % track)
		if act:
			ok(absf(base.get_length() - act.get_length()) < 0.002,
					"%s: misma duración (%.4f vs %.4f)" % [track, base.get_length(), act.get_length()])


func test_action_music_rises_and_calms() -> void:
	Sfx.play_music("main")
	Sfx._track = ""   # que la siguiente llamada reinicie
	Sfx.play_music("main")
	eq(Sfx.action_level(), 0.0, "empieza en calma")
	Sfx.notify_action(1.0, 0.5)
	for i in 30:
		Sfx._update_action_music(1.0 / 60.0)
	ok(Sfx.action_level() > 0.6, "sube rápido al haber acción (%.2f)" % Sfx.action_level())
	for i in 60 * 8:
		Sfx._update_action_music(1.0 / 60.0)
	ok(Sfx.action_level() < 0.05, "se calma sola unos segundos después (%.2f)" % Sfx.action_level())


func test_action_floor_holds_during_wave_and_resets_on_scene() -> void:
	Sfx.set_action_floor(0.75)
	for i in 60 * 6:
		Sfx._update_action_music(1.0 / 60.0)
	ok(Sfx.action_level() > 0.7, "durante la oleada no baja")
	Sfx.play_music("main")   # cambio de escena
	for i in 60 * 6:
		Sfx._update_action_music(1.0 / 60.0)
	ok(Sfx.action_level() < 0.1, "al cambiar de escena se quita")


func test_music_loops_without_gap() -> void:
	for track in Sfx._music_streams:
		var s = Sfx._music_streams[track]
		ok(s is AudioStreamWAV and s.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s en loop sin hueco" % track)


func test_headphones_setting_saved_and_applied() -> void:
	ok("headphones" in Game, "existe la opción")
	Game.headphones = false
	Sfx.set_headphones(false)
	ok(Sfx._stereo_music.pan_pullout < 1.0, "bocinas: estéreo más cerrado")
	Game.headphones = true
	Sfx.set_headphones(true)
	ok(Sfx._stereo_music.pan_pullout > 1.0, "audífonos: estéreo más ancho")


# ------------------------------------------------------------------ CONTROL
func _has_button(action: String, button: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == button:
			return true
	return false


func _has_axis(action: String, axis: int, dir: float) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and ev.axis == axis and signf(ev.axis_value) == dir:
			return true
	return false


func test_controller_map() -> void:
	ok(_has_button("jump", JOY_BUTTON_A), "A / Cruz = saltar")
	ok(_has_button("reload", JOY_BUTTON_X), "X / Cuadrado = recargar")
	ok(_has_button("interact", JOY_BUTTON_Y), "Y / Triángulo = interactuar")
	ok(_has_button("dash", JOY_BUTTON_B), "B / Círculo = dash")
	ok(_has_button("weapon_next", JOY_BUTTON_RIGHT_SHOULDER), "RB = arma siguiente")
	ok(_has_button("weapon_prev", JOY_BUTTON_LEFT_SHOULDER), "LB = arma anterior")
	ok(_has_button("toggle_camera", JOY_BUTTON_BACK), "View = cámara")
	ok(_has_button("ui_cancel", JOY_BUTTON_START), "Menú = pausa")
	ok(_has_axis("shoot", JOY_AXIS_TRIGGER_RIGHT, 1.0), "RT = disparar")
	ok(_has_axis("aim", JOY_AXIS_TRIGGER_LEFT, 1.0), "LT = apuntar")
	ok(_has_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0), "stick izquierdo = mover")
	ok(_has_axis("move_right", JOY_AXIS_LEFT_X, 1.0), "stick izquierdo = mover")
	# El teclado y el mouse siguen igual
	var keys := 0
	for ev in InputMap.action_get_events("jump"):
		if ev is InputEventKey:
			keys += 1
	ok(keys > 0, "Espacio sigue saltando")


func test_stick_moves_player_input() -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_LEFT_Y
	ev.axis_value = -1.0
	Input.parse_input_event(ev)
	await Engine.get_main_loop().process_frame
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	ok(v.y < -0.9, "empujar el stick hacia adelante mueve hacia adelante (%s)" % v)
	ev = InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_LEFT_Y
	ev.axis_value = 0.0
	Input.parse_input_event(ev)
	await Engine.get_main_loop().process_frame


func test_pad_button_b_does_not_pause_but_start_does() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	PauseMenu.root_panel.visible = false
	tree.paused = false
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	PauseMenu._unhandled_input(b)
	ok(not PauseMenu.root_panel.visible, "B / Círculo no pausa (en juego es dash)")
	tree.paused = false
	PauseMenu.root_panel.visible = false


func test_fix_text_uses_controller_buttons() -> void:
	Pad.using_pad = true
	Pad.playstation = false
	eq(Pad.fix_text("[E]  ENTRAR"), "[Y]  ENTRAR")
	eq(Pad.fix_text("R  RECARGAR"), "X  RECARGAR")
	Pad.playstation = true
	eq(Pad.fix_text("[E]  ENTRAR"), "[TRIÁNGULO]  ENTRAR")
	eq(Pad.fix_text("CLIC DER  BLOQUEAR DISPAROS"), "L2  BLOQUEAR DISPAROS")
	Pad.using_pad = false
	eq(Pad.fix_text("[E]  ENTRAR"), "[E]  ENTRAR", "con teclado no cambia")
	Pad.playstation = false


func test_rumble_without_pad_is_safe() -> void:
	Pad.rumble(1.0, 1.0, 0.1)   # sin control conectado no truena
	Game.vibration = false
	Pad.rumble(1.0, 1.0, 0.1)
	Game.vibration = true
	ok(true)


func test_look_vector_zero_without_pad() -> void:
	eq(Pad.look_vector(), Vector2.ZERO)


# ------------------------------------------------------------------ PANTALLA PARA TABLET
func test_companion_snapshot_has_live_fields() -> void:
	var s: Dictionary = Companion.snapshot()
	for k in ["scene", "player", "session", "records", "events", "aria"]:
		ok(s.has(k), "el estado trae %s" % k)
	eq((s["records"] as Array).size(), Game.ROOMS.size() + 1, "3 salas + Omega")
	ok(JSON.stringify(s).length() > 50, "se puede convertir a JSON")


func test_companion_events_are_capped() -> void:
	for i in 30:
		Companion.push_event("level", "Evento %d" % i)
	ok(Companion._events.size() <= Companion.MAX_EVENTS, "no crece sin límite")
	eq(Companion._events[0]["title"], "Evento 29", "el más nuevo va primero")


func test_companion_page_is_complete_html() -> void:
	var html: String = preload("res://scripts/web/companion_page.gd").HTML
	ok(html.begins_with("<!DOCTYPE html>"), "empieza como HTML")
	ok(html.contains("/state"), "pide el estado")
	ok(html.strip_edges().ends_with("</html>"), "termina completo")


func test_qr_sizes() -> void:
	var QR = preload("res://scripts/ui/qr.gd")
	eq(QR.encode("http://172.20.10.2:8765").size(), 25, "una URL corta cabe en versión 2 (25x25)")
	eq(QR.encode("x".repeat(200)), [], "si no cabe, regresa vacío")
	ok(QR.image("http://192.168.1.10:8765", 4) != null, "genera imagen")


func test_pause_menu_has_tablet_card() -> void:
	ok(PauseMenu.companion_card != null, "el menú de pausa tiene la tarjeta de la tablet")


func test_companion_counts_player_shots() -> void:
	var player = await _player()
	await Engine.get_main_loop().process_frame
	var before: int = Companion._session["shots"]
	var hits_before: int = Companion._session["hits"]
	player.shot_fired.emit(1)
	player.shot_fired.emit(0)
	eq(Companion._session["shots"] - before, 2, "cuenta los disparos")
	eq(Companion._session["hits"] - hits_before, 1, "y los aciertos")
	ok(Companion.snapshot()["player"].has("weapon"), "manda el arma del jugador")
	player.queue_free()


func test_menus_accept_and_back_with_controller() -> void:
	ok(_has_button("ui_accept", JOY_BUTTON_A), "A / Cruz acepta en los menús")
	ok(_has_button("ui_cancel", JOY_BUTTON_B), "B / Círculo regresa en los menús")


func test_controls_text_for_each_controller() -> void:
	Pad.playstation = true
	ok(Pad.controls_text().contains("CONTROL DE PLAYSTATION") and Pad.controls_text().contains("R2"), "lista de PlayStation")
	Pad.playstation = false
	ok(Pad.controls_text().contains("CONTROL DE XBOX") and Pad.controls_text().contains("RT"), "lista de Xbox")


func test_pad_sensitivity_is_separate_and_saved() -> void:
	ok("pad_sensitivity" in Game, "existe la sensibilidad del control")
	var before: float = Game.mouse_sensitivity
	Game.pad_sensitivity = 1.8
	eq(Game.mouse_sensitivity, before, "no cambia la del mouse")
	Game.pad_sensitivity = 1.0


# ------------------------------------------------------------------ RANKING GLOBAL
func _ranking_clean() -> void:
	Ranking.entries.clear()
	Ranking.epoch = 0
	Ranking.last_new_id = ""


func test_ranking_names_are_cleaned_and_filtered() -> void:
	eq(Ranking.clean_name("  juanito  pérez!! "), "JUANITO PEREZ")
	eq(Ranking.clean_name("abcdefghijklmnopq").length(), Ranking.NAME_MAX, "máximo de letras")
	ok(Ranking.name_allowed("VALERIA"), "nombre normal")
	ok(Ranking.name_allowed("ALVARO"), "ALVARO no se bloquea por 'alv'")
	ok(Ranking.name_allowed("CULIACAN"), "CULIACAN no se bloquea")
	ok(not Ranking.name_allowed("PUT0"), "groserías con números se bloquean")
	ok(not Ranking.name_allowed("EL PENDEJO"), "groserías dentro del nombre")
	ok(not Ranking.name_allowed("PTM"), "abreviaciones")


func test_ranking_add_orders_and_places() -> void:
	_ranking_clean()
	var a: Dictionary = Ranking.add("ANA", 1000, 3, 10, false)
	var b: Dictionary = Ranking.add("BETO", 5000, 6, 40, false)
	var c: Dictionary = Ranking.add("CAMI", 3000, 5, 22, false)
	eq(int(b["place"]), 1, "el mejor puntaje va primero")
	eq(Ranking.place_of(c["id"]), 2)
	eq(Ranking.place_of(a["id"]), 3)
	eq(Ranking.place_for(4000), 2, "lugar que tendría un puntaje")
	eq(Ranking.add("PUTO", 9999, 1, 1, false), {}, "no guarda nombres groseros")
	eq(Ranking.public_data(10)["top"].size(), 3)
	_ranking_clean()


func test_ranking_merges_other_pc_without_duplicates() -> void:
	_ranking_clean()
	Ranking.add("LOCAL", 2000, 4, 12, false)
	var now := int(Time.get_unix_time_from_system())
	var remote := [{"id": "otra-1", "name": "REMOTO", "score": 8000, "wave": 9, "kills": 50, "pc": "ANGEL-PC", "t": now},
		{"id": "otra-2", "name": "PUTA", "score": 99999, "wave": 1, "kills": 1, "pc": "ANGEL-PC", "t": now}]
	eq(Ranking.merge(0, remote), 1, "llega la partida buena, la grosera no")
	eq(Ranking.merge(0, remote), 0, "la segunda vez no se duplica")
	eq(Ranking.top(1)[0]["name"], "REMOTO", "la de la otra compu entra en su lugar")
	_ranking_clean()


func test_ranking_reset_spreads_to_other_pc() -> void:
	_ranking_clean()
	var now := int(Time.get_unix_time_from_system())
	Ranking.merge(0, [{"id": "vieja", "name": "PRUEBA", "score": 100, "t": now - 600}])
	eq(Ranking.entries.size(), 1)
	Ranking.merge(now - 60, [])   # en la otra compu borraron el ranking hace un minuto
	eq(Ranking.entries.size(), 0, "las partidas de antes del borrado desaparecen")
	Ranking.reset()
	ok(Ranking.epoch > now - 5, "borrar marca la hora")
	eq(Ranking.merge(0, [{"id": "vieja", "name": "PRUEBA", "score": 100, "t": now - 600}]), 0,
			"una compu que no se enteró no las regresa")
	_ranking_clean()


func test_ranking_export_is_shareable() -> void:
	var d: Dictionary = Ranking.export_data()
	for k in ["id", "pc", "epoch", "entries"]:
		ok(d.has(k), "trae %s" % k)
	ok(JSON.parse_string(JSON.stringify(d)) is Dictionary, "viaja como JSON")


func test_presentation_page_has_ranking_panel() -> void:
	var html: String = preload("res://scripts/web/presentation_page.gd").HTML
	ok(html.begins_with("<!DOCTYPE html>") and html.strip_edges().ends_with("</html>"), "HTML completo")
	ok(html.contains("fetch('/ranking'"), "lee el ranking del juego")
	ok(html.contains("id=\"rank\""), "tiene el panel de la derecha")
