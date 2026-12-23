extends Node
## v1.5: PANTALLA PARA TABLET (Autoload "Companion").
## El juego abre un mini servidor web en la red local (Wi-Fi o hotspot del celular). Cualquier tablet,
## celular o la Alexa con pantalla abre la dirección que sale en el menú de pausa y ve la partida en
## vivo: rango y nivel, la prueba o la oleada en curso, la sesión, récords y mensajes de ARIA.
## No usa internet ni servicios de pago: todo pasa dentro de la red.
##   GET /          -> la página (scripts/web/companion_page.gd)
##   GET /state     -> JSON con el estado del juego (la página lo pide ~3 veces por segundo)
##   GET /icon.png  -> ícono para "Agregar a inicio" en iPad/iPhone
## Si Windows pregunta por el firewall la primera vez, hay que dar "Permitir" (redes privadas).

const PAGE := preload("res://scripts/web/companion_page.gd")
const PRESENTATION := preload("res://scripts/web/presentation_page.gd")
const PORTS := [8765, 8766, 8767, 8768, 8769]
const MAX_EVENTS := 14
const CLIENT_TIMEOUT := 3.0
const MAX_CLIENTS := 24

var port := 0                    ## puerto en el que quedó escuchando (0 = apagado)
var enabled := true
var last_poll_ms := 0            ## última vez que una pantalla pidió el estado
var _server := TCPServer.new()
var _clients: Array = []         ## {peer, buf, t}
var _events: Array = []          ## {id, kind, title, detail, t}
var _event_id := 0
var _aria := ""
var _aria_id := 0
var _session := {"shots": 0, "hits": 0, "kills": 0, "started": 0}
var _player: Node = null
var _icon_png := PackedByteArray()
var _page_bytes := PackedByteArray()
var _pres_bytes := PackedByteArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_session["started"] = Time.get_ticks_msec()
	_page_bytes = PAGE.HTML.to_utf8_buffer()
	Game.leveled_up.connect(_on_leveled_up)
	Ranking.entry_added.connect(func(e: Dictionary, place: int):
		push_event("rank", "%s entró al ranking" % e["name"], "#%d  ·  %d pts" % [place, int(e["score"])]))
	Ranking.remote_entry.connect(func(e: Dictionary, place: int):
		push_event("rank", "%s entró al ranking" % e["name"], "#%d  ·  %d pts  ·  en %s" % [place, int(e["score"]), e["pc"]]))
	Dialogue.line_started.connect(_on_line)
	get_tree().node_added.connect(_on_node_added)
	_start()


func _start() -> void:
	if not enabled or port != 0:
		return
	for p in PORTS:
		if _server.listen(p, "*") == OK:
			port = p
			return
	push_warning("Pantalla para tablet: no se pudo abrir ningún puerto (%s)" % str(PORTS))


func _exit_tree() -> void:
	if _server.is_listening():
		_server.stop()


## Dirección para escribir en la tablet (la primera IP privada de esta compu).
func url() -> String:
	if port == 0:
		return ""
	var ip := local_ip()
	return "http://%s:%d" % [ip, port] if ip != "" else ""


## Todas las direcciones posibles (por si la compu tiene Wi-Fi y cable a la vez).
func urls() -> PackedStringArray:
	var out := PackedStringArray()
	if port == 0:
		return out
	for ip in _private_ips():
		out.append("http://%s:%d" % [ip, port])
	return out


func local_ip() -> String:
	var ips := _private_ips()
	return ips[0] if not ips.is_empty() else ""


## IPv4 de esta compu, primero las de hotspot de celular y Wi-Fi de casa (las privadas).
func _private_ips() -> PackedStringArray:
	var scored: Array = []
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		var score := 9
		if a.begins_with("172.20.10."):
			score = 0          # hotspot de iPhone
		elif a.begins_with("192.168.43.") or a.begins_with("10.0.0.") or a.begins_with("192.168.137."):
			score = 1          # hotspot de Android / Windows
		elif a.begins_with("192.168."):
			score = 2
		elif a.begins_with("10."):
			score = 3
		elif a.begins_with("172."):
			var second := int(a.split(".")[1])
			score = 4 if second >= 16 and second <= 31 else 8
		else:
			score = 8   # IP pública o de operador: se ofrece al final, por si es la única
		scored.append([score, a])
	scored.sort_custom(func(x, y): return x[0] < y[0])
	var out := PackedStringArray()
	for s in scored:
		out.append(s[1])
	return out


## ¿Hay una pantalla conectada ahora mismo?
func has_viewer() -> bool:
	return last_poll_ms > 0 and Time.get_ticks_msec() - last_poll_ms < 3000


# ------------------------------------------------------------------ EVENTOS (los usan room y omega)
func push_event(kind: String, title: String, detail := "") -> void:
	_event_id += 1
	_events.push_front({"id": _event_id, "kind": kind, "title": title, "detail": detail,
		"t": Time.get_unix_time_from_system()})
	if _events.size() > MAX_EVENTS:
		_events.resize(MAX_EVENTS)


func _on_leveled_up(lvl: int, rank_name: String, rank_changed: bool) -> void:
	if rank_changed:
		push_event("rank", "Nuevo rango: %s" % rank_name.capitalize(), "Nivel %d" % lvl)
	else:
		push_event("level", "Subiste a nivel %d" % lvl, rank_name.capitalize())


func _on_line(text: String) -> void:
	_aria = text
	_aria_id += 1


func _on_node_added(node: Node) -> void:
	if node.is_in_group("player") or (node is CharacterBody3D and node.has_signal("shot_fired")):
		_watch_player.call_deferred(node)


func _watch_player(node: Node) -> void:
	if not is_instance_valid(node) or node == _player or not node.has_signal("shot_fired"):
		return
	_player = node
	node.shot_fired.connect(func(result: int):
		_session["shots"] += 1
		if result != 0:
			_session["hits"] += 1)
	node.target_hit.connect(func(_c, _p, killed: bool):
		if killed:
			_session["kills"] += 1)


# ------------------------------------------------------------------ SERVIDOR
func _process(delta: float) -> void:
	if port == 0:
		return
	while _server.is_connection_available() and _clients.size() < MAX_CLIENTS:
		var peer := _server.take_connection()
		if peer:
			peer.set_no_delay(true)
			_clients.append({"peer": peer, "buf": PackedByteArray(), "t": 0.0})
	for i in range(_clients.size() - 1, -1, -1):
		var c: Dictionary = _clients[i]
		var peer: StreamPeerTCP = c["peer"]
		peer.poll()
		c["t"] += delta
		var st := peer.get_status()
		if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE or c["t"] > CLIENT_TIMEOUT:
			peer.disconnect_from_host()
			_clients.remove_at(i)
			continue
		var avail := peer.get_available_bytes()
		if avail > 0:
			var got: Array = peer.get_partial_data(mini(avail, 8192))
			if got[0] == OK:
				c["buf"].append_array(got[1])
		var buf: PackedByteArray = c["buf"]
		if buf.size() > 16384:
			peer.disconnect_from_host()
			_clients.remove_at(i)
			continue
		var head_end := _find_head_end(buf)
		if head_end >= 0:
			var head := buf.slice(0, head_end).get_string_from_utf8()
			var need := head_end + _content_length(head)
			if buf.size() >= need:
				_respond(peer, head, buf.slice(head_end, need).get_string_from_utf8())
				peer.disconnect_from_host()
				_clients.remove_at(i)


## Posición donde termina la cabecera HTTP (después de la línea en blanco); -1 si aún no llega.
func _find_head_end(buf: PackedByteArray) -> int:
	for i in range(3, buf.size()):
		if buf[i] == 10 and buf[i - 1] == 13 and buf[i - 2] == 10 and buf[i - 3] == 13:
			return i + 1
	return -1


func _content_length(head: String) -> int:
	for line in head.split("\n"):
		if line.to_lower().begins_with("content-length:"):
			return clampi(int(line.split(":")[1].strip_edges()), 0, 8192)
	return 0


func _respond(peer: StreamPeerTCP, request: String, _body := "") -> void:
	var first := request.split("\n")[0].strip_edges()
	var parts := first.split(" ")
	if parts.size() < 2:
		_send(peer, 405, "text/plain; charset=utf-8", "?".to_utf8_buffer())
		return
	var path := parts[1].split("?")[0]
	if parts[0] == "OPTIONS":
		_send(peer, 200, "text/plain; charset=utf-8", PackedByteArray())
		return
	if parts[0] != "GET":
		_send(peer, 405, "text/plain; charset=utf-8", "Solo GET".to_utf8_buffer())
		return
	match path:
		"/", "/index.html":
			_send(peer, 200, "text/html; charset=utf-8", _page_bytes)
		"/state":
			last_poll_ms = Time.get_ticks_msec()
			_send(peer, 200, "application/json; charset=utf-8", JSON.stringify(snapshot()).to_utf8_buffer())
		"/presentacion", "/presentacion/", "/ranking/ver":
			_send(peer, 200, "text/html; charset=utf-8", _presentation_bytes())
		"/ranking":
			_send(peer, 200, "application/json; charset=utf-8", JSON.stringify(Ranking.public_data(10)).to_utf8_buffer())
		"/ranking.json":   # lo piden las otras compus del equipo para juntar el ranking
			_send(peer, 200, "application/json; charset=utf-8", JSON.stringify(Ranking.export_data()).to_utf8_buffer())
		"/manifest.json":
			_send(peer, 200, "application/manifest+json", JSON.stringify({
				"name": "Reflex Academy · En vivo", "short_name": "Reflex", "start_url": "/",
				"display": "fullscreen", "orientation": "landscape", "background_color": "#0b1022",
				"theme_color": "#0b1022", "icons": [{"src": "/icon.png", "sizes": "180x180", "type": "image/png"}],
			}).to_utf8_buffer())
		"/icon.png", "/apple-touch-icon.png", "/apple-touch-icon-precomposed.png", "/favicon.ico":
			_send(peer, 200, "image/png", _icon())
		_:
			_send(peer, 404, "text/plain; charset=utf-8", "No existe".to_utf8_buffer())


func _presentation_bytes() -> PackedByteArray:
	if _pres_bytes.is_empty():
		_pres_bytes = PRESENTATION.HTML.to_utf8_buffer()
	return _pres_bytes


func _send(peer: StreamPeerTCP, code: int, ctype: String, body: PackedByteArray) -> void:
	var reason: String = {200: "OK", 400: "Bad Request", 404: "Not Found", 405: "Method Not Allowed",
		409: "Conflict"}.get(code, "OK")
	var head := "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\n" % [
		code, reason, ctype, body.size()]
	head += "Access-Control-Allow-Origin: *\r\nAccess-Control-Allow-Headers: Content-Type\r\nConnection: close\r\n\r\n"
	peer.set_no_delay(true)
	var data := head.to_utf8_buffer()
	data.append_array(body)
	# blocking corto: las respuestas son chicas (la página pesa unos 40 KB)
	var sent := 0
	var tries := 0
	while sent < data.size() and tries < 200:
		var r: Array = peer.put_partial_data(data.slice(sent))
		if r[0] != OK:
			break
		sent += int(r[1])
		if sent < data.size():
			tries += 1
			OS.delay_usec(500)
			peer.poll()


func _icon() -> PackedByteArray:
	if _icon_png.is_empty():
		var tex: Texture2D = load("res://icon.svg") if ResourceLoader.exists("res://icon.svg") else null
		if tex:
			var img := tex.get_image()
			if img:
				if img.is_compressed():
					img.decompress()
				img.resize(180, 180, Image.INTERPOLATE_LANCZOS)
				_icon_png = img.save_png_to_buffer()
	return _icon_png


# ------------------------------------------------------------------ ESTADO
func _hex(c: Color) -> String:
	return "#" + c.to_html(false)


func snapshot() -> Dictionary:
	var scene := get_tree().current_scene
	var kind := "other"
	var scene_title := ""
	if scene != null:
		var path := scene.scene_file_path
		if path == Game.MENU_SCENE:
			kind = "menu"
			scene_title = "Menú principal"
		elif path == Game.HUB_SCENE:
			kind = "hub"
			scene_title = "Patio de la academia"
		elif "sector" in scene and "wave" in scene:
			kind = "omega"
			scene_title = "Simulación Omega"
		elif scene.is_in_group("room") and "room_id" in scene:
			kind = "room"
			scene_title = String(Game.ROOMS.get(scene.room_id, {}).get("short", "Prueba"))
	var rank_name := Game.rank()
	var prog := Game.level_progress()
	var data := {
		"ok": true,
		"t": Time.get_ticks_msec(),
		"scene": kind,
		"scene_title": scene_title,
		"paused": get_tree().paused,
		"action": Sfx.action_level() if Sfx.has_method("action_level") else 0.0,
		"player": _player_data(rank_name, prog),
		"session": _session_data(),
		"records": _records(),
		"events": _events,
		"aria": {"id": _aria_id, "text": _aria},
		"objective": Game.objective_text() if Game.has_method("objective_text") else "",
		"exhibition": Game.exhibition,
		"ranking": Ranking.public_data(10),
	}
	if kind == "room":
		data["room"] = _room_data(scene)
	elif kind == "omega":
		data["omega"] = _omega_data(scene)
	return data


func _player_data(rank_name: String, prog: Vector2i) -> Dictionary:
	var d := {
		"level": Game.level(),
		"max_level": Game.MAX_LEVEL,
		"rank": rank_name.capitalize(),
		"rank_color": _hex(Game.RANK_COLORS.get(rank_name, Color.WHITE)),
		"xp": prog.x, "xp_next": prog.y,
		"credits": Game.credits,
		"infinite_credits": Game.dev_mode,
		"energy": _hex(Game.energy_color()),
		"difficulty": Game.difficulty_name() if Game.has_method("difficulty_name") else "",
		"weapons_owned": Game.owned_weapon_list().size() if Game.has_method("owned_weapon_list") else 0,
		"weapons_total": Game.WEAPON_ORDER.size(),
	}
	var p: Node = _player if is_instance_valid(_player) and _player.is_inside_tree() else null
	if p != null:
		var info: Dictionary = p.weapon_info()
		d["weapon"] = {"id": p.weapon, "name": String(info.get("name", p.weapon)),
			"level": Game.weapon_level(p.weapon), "ammo": p.ammo, "mag": p.magazine_size,
			"melee": bool(info.get("melee", false)), "infinite": Game.infinite_ammo(),
			"reloading": bool(p.reloading)}
		d["first_person"] = bool(p.first_person)
	return d


func _session_data() -> Dictionary:
	var shots: int = _session["shots"]
	var hits: int = _session["hits"]
	return {"shots": shots, "hits": hits, "kills": _session["kills"],
		"accuracy": float(hits) / float(shots) if shots > 0 else 0.0,
		"seconds": int((Time.get_ticks_msec() - int(_session["started"])) / 1000)}


func _records() -> Array:
	var out := []
	for id in Game.ROOMS:
		var b: Dictionary = Game.best.get(id, {})
		out.append({"id": id, "name": String(Game.ROOMS[id].get("short", id)),
			"score": int(b.get("score", 0)), "accuracy": float(b.get("accuracy", 0.0)),
			"stars": int(b.get("stars", 0)), "passed": Game.passed.has(id)})
	out.append({"id": "omega", "name": "Simulación Omega", "wave": Game.omega_best_wave,
		"won": Game.omega_runs_won})
	return out


func _room_data(room: Node) -> Dictionary:
	var states := ["ready", "countdown", "running", "results"]
	var shots: int = room.shots
	var d := {
		"id": room.room_id, "mode": room.mode, "state": states[clampi(int(room.state), 0, 3)],
		"time_left": room.time_left, "duration": room.duration, "elapsed": room.elapsed,
		"score": room.score, "shots": shots, "hits": room.hits, "kills": room.kills,
		"accuracy": float(room.hits) / float(shots) if shots > 0 else 0.0,
		"streak": room.streak, "best_streak": room.best_streak,
		"multiplier": room.multiplier() if room.has_method("multiplier") else 1,
		"lives": room.lives, "max_lives": room.max_lives,
		"star2": room.star_scores.x, "star3": room.star_scores.y,
		"best": int(Game.best.get(room.room_id, {}).get("score", 0)),
		"goal": room._goal_text() if room.has_method("_goal_text") else "",
	}
	return d


func _omega_data(run: Node) -> Dictionary:
	var states := ["ready", "pick", "countdown", "running", "break", "results"]
	var boss = run.get("_boss")
	var d := {
		"state": states[clampi(int(run.state), 0, 5)],
		"sector": run.sector, "sectors": 3, "wave": run.wave, "waves_per_sector": 4,
		"global_wave": run._global_wave() if run.has_method("_global_wave") else 0,
		"score": run.score, "kills": run.kills, "lives": run.lives,
		"max_lives": Game.max_lives(), "alive": int(run.get("_alive")) if run.get("_alive") != null else 0,
		"queued": (run.get("_queue") as Array).size() if run.get("_queue") != null else 0,
		"boss": is_instance_valid(boss) and boss.has_method("health_ratio"),
		"boss_hp": boss.health_ratio() if is_instance_valid(boss) and boss.has_method("health_ratio") else 0.0,
		"heat": Run.heat if "heat" in Run else 0,
		"won": bool(run.won), "best_wave": Game.omega_best_wave,
	}
	return d
