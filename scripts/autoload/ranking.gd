extends Node
## v1.5: RANKING GLOBAL DE OMEGA (Autoload "Ranking").
## Cada compu guarda su ranking y lo comparte en la red local; las compus del equipo se encuentran
## solas (aviso UDP en el puerto 8764) y cada pocos segundos se piden el ranking (GET /ranking.json
## del servidor de Companion) y lo juntan. Así las dos compus terminan con la misma lista y, si una se
## apaga, la otra conserva todo.
## Puerta trasera: si no se encuentran solas (algunas redes bloquean los avisos), se escribe la IP de
## la otra compu en la tarjeta del menú de pausa. Y si no hay red, cada compu sigue con su ranking.
## Borrar el ranking: botón BORRAR RANKING en la pausa, dos toques (se borra en las dos compus).

signal changed
signal entry_added(entry: Dictionary, place: int)    ## una partida de esta compu
signal remote_entry(entry: Dictionary, place: int)   ## una partida que llegó de la otra compu
signal status_changed

const FILE := "user://ranking_omega.json"
const UDP_PORT := 8764
const BEACON_EVERY := 2.0
const SYNC_EVERY := 2.5
const PEER_TIMEOUT := 10.0
const MAX_ENTRIES := 300
const NAME_MAX := 14

## Groserías (se comparan sin acentos y con 4→a, 3→e, 1→i, 0→o, 5→s, 7→t). Las cortas solo cuentan
## como palabra completa para no bloquear nombres como ALVARO o CULIACAN.
const BAD_LONG := ["puto", "puta", "pendej", "verga", "vergas", "chinga", "chingue", "culero", "culera",
	"mamon", "mamona", "panocha", "joto", "marica", "maricon", "cabron", "mierda", "pinche", "zorra",
	"perra", "nazi", "hitler", "fuck", "shit", "bitch", "pussy", "nigg", "negro", "fag", "porno", "sexo",
	"vagina", "pene", "tetas", "nalgas", "mamada", "ojete", "putito", "putita", "estupid", "idiota",
	"imbecil", "violad", "kkk", "cogid", "cogia", "follar", "polla", "coño", "cono", "chupa", "huevon"]
const BAD_SHORT := ["ptm", "alv", "vrg", "culo", "pito", "pta", "pto", "mmg", "csm", "hdp", "sex", "ass",
	"wtf", "stfu", "cum", "coger", "puta", "puto", "ano", "teta", "nalga", "gay"]

var instance_id := ""
var pc_name := "PC"
var epoch := 0                 ## momento del último borrado (las entradas más viejas no cuentan)
var entries: Array = []        ## {id, name, score, wave, kills, won, heat, pc, t}
var manual_peer := ""          ## IP escrita a mano (puerta trasera)
var peers := {}                ## "ip:puerto" -> {name, seen, ok, fails}
var last_new_id := ""          ## la entrada más reciente (para resaltarla en la presentación)

var _udp_in := PacketPeerUDP.new()
var _udp_out := PacketPeerUDP.new()
var _listening := false
var _beacon_t := 0.0
var _sync_t := 1.0
var _http := {}                ## "ip:puerto" -> HTTPRequest
var _counter := 0
var _announced := {}
var _was_connected := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	instance_id = "%08x" % rng.randi()
	var n := OS.get_environment("COMPUTERNAME")
	if n == "":
		n = OS.get_environment("HOSTNAME")
	pc_name = n.capitalize() if n != "" else "PC"
	_load()
	_udp_out.set_broadcast_enabled(true)
	_listening = _udp_in.bind(UDP_PORT, "*") == OK


func _exit_tree() -> void:
	_udp_in.close()
	_udp_out.close()


# ------------------------------------------------------------------ DATOS
func _load() -> void:
	if not FileAccess.file_exists(FILE):
		return
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		epoch = int(d.get("epoch", 0))
		manual_peer = String(d.get("manual_peer", ""))
		var list = d.get("entries", [])
		if list is Array:
			for e in list:
				if e is Dictionary and _valid(e):
					entries.append(_clean(e))
	_sort()


func _save() -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"epoch": epoch, "manual_peer": manual_peer, "entries": entries}))


func _valid(e: Dictionary) -> bool:
	return e.has("id") and e.has("name") and e.has("score")


func _clean(e: Dictionary) -> Dictionary:
	return {"id": String(e["id"]), "name": clean_name(String(e["name"])), "score": int(e["score"]),
		"wave": int(e.get("wave", 0)), "kills": int(e.get("kills", 0)), "won": bool(e.get("won", false)),
		"heat": int(e.get("heat", 0)), "pc": String(e.get("pc", "")), "t": int(e.get("t", 0))}


func _sort() -> void:
	entries.sort_custom(func(a, b):
		if a["score"] != b["score"]:
			return a["score"] > b["score"]
		return a["t"] < b["t"])
	if entries.size() > MAX_ENTRIES:
		entries.resize(MAX_ENTRIES)


func top(n := 10) -> Array:
	return entries.slice(0, n)


## Lugar que tendría este puntaje (1 = primero).
func place_for(score: int) -> int:
	var p := 1
	for e in entries:
		if int(e["score"]) >= score:
			p += 1
	return p


func position_of(id: String) -> int:
	return place_of(id)


func place_of(id: String) -> int:
	for i in entries.size():
		if entries[i]["id"] == id:
			return i + 1
	return 0


## Guarda una partida. Regresa la entrada (con "place") o {} si el nombre no es válido.
func add(player_name: String, score: int, wave: int, kills: int, won: bool, heat := 0) -> Dictionary:
	var nm := clean_name(player_name)
	if nm == "" or not name_allowed(nm):
		return {}
	_counter += 1
	var e := {"id": "%s-%d-%d" % [instance_id, Time.get_unix_time_from_system(), _counter], "name": nm,
		"score": score, "wave": wave, "kills": kills, "won": won, "heat": heat, "pc": pc_name,
		"t": int(Time.get_unix_time_from_system())}
	entries.append(e)
	_sort()
	_save()
	last_new_id = e["id"]
	var place := place_of(e["id"])
	var out := e.duplicate()
	out["place"] = place
	changed.emit()
	entry_added.emit(out, place)
	_sync_t = 0.0   # avisar ya a la otra compu
	return out


## Borra el ranking en esta compu y, al sincronizar, en las demás.
func reset() -> void:
	epoch = int(Time.get_unix_time_from_system()) + 1
	entries.clear()
	last_new_id = ""
	_save()
	changed.emit()


func set_manual_peer(ip: String) -> void:
	manual_peer = ip.strip_edges()
	_save()
	_sync_t = 0.0


# ------------------------------------------------------------------ NOMBRES
static func clean_name(s: String) -> String:
	var out := ""
	for ch in s.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch in ["Ñ", " ", "-", "_", "."]:
			out += ch
		elif ch in ["Á", "É", "Í", "Ó", "Ú", "Ü"]:
			out += {"Á": "A", "É": "E", "Í": "I", "Ó": "O", "Ú": "U", "Ü": "U"}[ch]
	out = out.strip_edges()
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.substr(0, NAME_MAX)


static func _normalize(s: String) -> String:
	var t := s.to_lower()
	for pair in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["4", "a"],
			["@", "a"], ["3", "e"], ["1", "i"], ["!", "i"], ["0", "o"], ["5", "s"], ["$", "s"], ["7", "t"]]:
		t = t.replace(pair[0], pair[1])
	return t


static func name_allowed(s: String) -> bool:
	var t := _normalize(s)
	var squashed := ""
	for ch in t:
		if ch >= "a" and ch <= "z" or ch == "ñ":
			squashed += ch
	for w in BAD_LONG:
		if w.length() >= 4 and squashed.contains(w):
			return false
	var tokens := t.replace("-", " ").replace("_", " ").replace(".", " ").split(" ", false)
	for tok in tokens:
		if tok in BAD_SHORT or tok in BAD_LONG:
			return false
	return true


# ------------------------------------------------------------------ RED
func _process(delta: float) -> void:
	_beacon_t -= delta
	if _beacon_t <= 0.0:
		_beacon_t = BEACON_EVERY
		_send_beacon()
	_read_beacons()
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = SYNC_EVERY
		_sync_all()
		var c := is_connected_to_peer()
		if c != _was_connected:
			_was_connected = c
			status_changed.emit()


func _http_port() -> int:
	var c = get_node_or_null("/root/Companion")
	return int(c.port) if c != null and int(c.port) > 0 else 0


func _send_beacon() -> void:
	var port := _http_port()
	if port == 0:
		return
	var msg := ("REFLEXRANK|%s|%d|%s" % [instance_id, port, pc_name]).to_utf8_buffer()
	var targets := PackedStringArray(["255.255.255.255"])
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		var p := a.split(".")
		if p.size() != 4:
			continue
		if a.begins_with("172.20.10."):
			targets.append("172.20.10.15")   # hotspot de iPhone (/28)
		else:
			targets.append("%s.%s.%s.255" % [p[0], p[1], p[2]])
	for t in targets:
		_udp_out.set_dest_address(t, UDP_PORT)
		_udp_out.put_packet(msg)


func _read_beacons() -> void:
	if not _listening:
		return
	while _udp_in.get_available_packet_count() > 0:
		var pkt := _udp_in.get_packet()
		var ip := _udp_in.get_packet_ip()
		var parts := pkt.get_string_from_utf8().split("|")
		if parts.size() < 4 or parts[0] != "REFLEXRANK" or parts[1] == instance_id or ip == "":
			continue
		var key := "%s:%s" % [ip, parts[2]]
		if not peers.has(key):
			peers[key] = {"name": parts[3], "seen": 0.0, "ok": 0.0, "fails": 0}
		peers[key]["name"] = parts[3]
		peers[key]["seen"] = Time.get_ticks_msec() / 1000.0


func _peer_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	var now := Time.get_ticks_msec() / 1000.0
	for k in peers:
		var p: Dictionary = peers[k]
		if now - float(p["seen"]) < PEER_TIMEOUT or now - float(p["ok"]) < PEER_TIMEOUT:
			keys.append(k)
	if manual_peer != "":
		var k := manual_peer if manual_peer.contains(":") else "%s:8765" % manual_peer
		if not keys.has(k):
			keys.append(k)
		if not peers.has(k):
			peers[k] = {"name": "", "seen": 0.0, "ok": 0.0, "fails": 0}
	return keys


func _sync_all() -> void:
	for k in _peer_keys():
		var req: HTTPRequest = _http.get(k)
		if req == null:
			req = HTTPRequest.new()
			req.timeout = 2.0
			add_child(req)
			req.request_completed.connect(_on_sync.bind(k))
			_http[k] = req
		if req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			continue
		req.request("http://%s/ranking.json" % k)


func _on_sync(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, key: String) -> void:
	var p: Dictionary = peers.get(key, {})
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		if not p.is_empty():
			p["fails"] = int(p["fails"]) + 1
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	if not (d is Dictionary):
		return
	if String(d.get("id", "")) == instance_id:
		return   # me encontré a mí mismo
	if not p.is_empty():
		p["ok"] = Time.get_ticks_msec() / 1000.0
		p["fails"] = 0
		p["name"] = String(d.get("pc", p["name"]))
	merge(int(d.get("epoch", 0)), d.get("entries", []))


## Junta el ranking de otra compu con el de esta. Regresa cuántas entradas nuevas llegaron.
func merge(remote_epoch: int, remote_entries) -> int:
	var dirty := false
	if remote_epoch > epoch:
		epoch = remote_epoch   # en la otra compu borraron el ranking: se borra aquí también
		var keep: Array = []
		for e in entries:
			if int(e["t"]) >= epoch:
				keep.append(e)
		dirty = keep.size() != entries.size()
		entries = keep
	var have := {}
	for e in entries:
		have[e["id"]] = true
	var added := 0
	if remote_entries is Array:
		for e in remote_entries:
			if e is Dictionary and _valid(e) and not have.has(String(e["id"])):
				var c := _clean(e)
				if c["t"] < epoch or c["name"] == "" or not name_allowed(c["name"]):
					continue
				entries.append(c)
				have[c["id"]] = true
				added += 1
				if int(c["t"]) >= int(Time.get_unix_time_from_system()) - 30:
					last_new_id = c["id"]
	if added > 0 or dirty:
		_sort()
		_save()
		changed.emit()
		var now := int(Time.get_unix_time_from_system())
		for e in entries:
			if int(e["t"]) >= now - 30 and String(e["id"]).begins_with(instance_id) == false and _announced.get(e["id"]) == null:
				_announced[e["id"]] = true
				remote_entry.emit(e, place_of(e["id"]))
	return added


## Para /ranking.json (lo que se comparte con las otras compus y las pantallas).
func export_data() -> Dictionary:
	return {"id": instance_id, "pc": pc_name, "epoch": epoch, "entries": entries}


## Para la presentación y la tablet: top + estado de la conexión.
func public_data(n := 10) -> Dictionary:
	var list: Array = []
	var i := 0
	for e in top(n):
		i += 1
		var c: Dictionary = (e as Dictionary).duplicate()
		c["place"] = i
		list.append(c)
	return {"top": list, "total": entries.size(), "new_id": last_new_id, "pc": pc_name,
		"peers": connected_peers()}


## Texto para la tarjeta del menú de pausa.
func status_text() -> String:
	var ps := connected_peers()
	if not ps.is_empty():
		return "Conectada con %s  ·  ranking compartido" % ", ".join(ps)
	if manual_peer != "":
		return "Buscando a %s…  (revisa que esté abierto el juego allá)" % manual_peer
	return "Buscando la otra compu en la red…  Si no aparece, escribe su IP aquí abajo."


func is_connected_to_peer() -> bool:
	return not connected_peers().is_empty()


## Nombres de las compus con las que se sincronizó hace poco.
func connected_peers() -> PackedStringArray:
	var out := PackedStringArray()
	var now := Time.get_ticks_msec() / 1000.0
	for k in peers:
		var p: Dictionary = peers[k]
		if now - float(p["ok"]) < PEER_TIMEOUT:
			out.append(String(p["name"]) if String(p["name"]) != "" else k.split(":")[0])
	return out
